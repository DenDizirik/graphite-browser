#!/usr/bin/env python3
"""Maintain Graphite's upstream release and security-update history.

The script uses only the Python standard library. It fetches Chrome for Android
Stable release metadata from Chromium Dash and Vanadium tag metadata from Git.
It never guesses a release date: unknown values stay unknown in the output.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
DATA = ROOT / "data"
HISTORY_JSON = DATA / "security-updates.json"
RELEASES_JSON = DATA / "graphite-releases.json"
LATEST_JSON = DATA / "upstream-latest.json"
HISTORY_MD = ROOT / "SECURITY-UPDATE-HISTORY.md"
CHROMIUM_DASH = (
    "https://chromiumdash.appspot.com/fetch_releases"
    "?channel=Stable&platform=Android&num=100"
)
VANADIUM_REPO = "https://github.com/GrapheneOS/Vanadium.git"
UTC = dt.timezone.utc


def now() -> dt.datetime:
    return dt.datetime.now(UTC).replace(microsecond=0)


def iso(value: dt.datetime | None) -> str | None:
    if value is None:
        return None
    return value.astimezone(UTC).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def parse_iso(value: str | None) -> dt.datetime | None:
    if not value:
        return None
    return dt.datetime.fromisoformat(value.replace("Z", "+00:00"))


def version_key(version: str) -> tuple[int, ...]:
    parts = re.findall(r"\d+", version)
    return tuple(int(part) for part in parts)


def load_json(path: pathlib.Path, default):
    if not path.exists():
        return default
    with path.open(encoding="utf-8") as handle:
        return json.load(handle)


def save_json(path: pathlib.Path, value) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as handle:
        json.dump(value, handle, indent=2, ensure_ascii=False)
        handle.write("\n")


def fetch_url(url: str) -> bytes:
    request = urllib.request.Request(url, headers={"User-Agent": "Graphite-release-monitor/1"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read()


def fetch_chrome_releases() -> dict[str, dt.datetime]:
    payload = json.loads(fetch_url(CHROMIUM_DASH).decode("utf-8"))
    releases: dict[str, dt.datetime] = {}
    for item in payload:
        version = item.get("version")
        timestamp = item.get("time")
        if not version or not timestamp:
            continue
        released = dt.datetime.fromtimestamp(timestamp / 1000, UTC)
        if version not in releases or released < releases[version]:
            releases[version] = released
    return releases


def fetch_vanadium_tags() -> dict[str, tuple[dt.datetime, str]]:
    tempdir = pathlib.Path(tempfile.mkdtemp(prefix="graphite-vanadium-"))
    try:
        subprocess.run(
            ["git", "clone", "--quiet", "--bare", "--filter=blob:none",
             VANADIUM_REPO, str(tempdir / "vanadium.git")],
            check=True,
        )
        output = subprocess.run(
            ["git", "-C", str(tempdir / "vanadium.git"), "for-each-ref",
             "--sort=creatordate", "--format=%(refname:short)\t%(creatordate:iso-strict)\t%(objectname)",
             "refs/tags"],
            check=True, text=True, capture_output=True,
        ).stdout
    finally:
        shutil.rmtree(tempdir, ignore_errors=True)

    tags: dict[str, tuple[dt.datetime, str]] = {}
    for line in output.splitlines():
        name, date, object_name = line.split("\t")
        if not re.fullmatch(r"\d+\.\d+\.\d+\.\d+(?:\.\d+)?", name):
            continue
        moment = parse_iso(date)
        if moment is None:
            continue
        if name not in tags or moment > tags[name][0]:
            tags[name] = (moment, object_name)
    return tags


def matching_vanadium_tag(chrome_version: str, tags: dict[str, tuple[dt.datetime, str]]):
    candidates = [name for name in tags if name.startswith(chrome_version + ".")]
    if not candidates:
        return None
    return max(candidates, key=version_key)


def load_pin() -> dict:
    with (ROOT / "config" / "upstream.json").open(encoding="utf-8") as handle:
        return json.load(handle)


def update(args: argparse.Namespace) -> int:
    data = load_json(HISTORY_JSON, {"schema_version": 1, "entries": []})
    releases = load_json(RELEASES_JSON, {"schema_version": 1, "releases": []})
    entries = {entry["chrome_version"]: entry for entry in data.get("entries", [])}

    chrome = fetch_chrome_releases()
    tags = fetch_vanadium_tags()

    for version, released in chrome.items():
        entry = entries.setdefault(version, {
            "chrome_version": version,
            "chrome_released_utc": None,
            "vanadium_tag": None,
            "vanadium_released_utc": None,
            "graphite_version": None,
            "graphite_released_utc": None,
            "build_status": "not-built",
            "test_status": "untested",
            "notes": "",
        })
        entry["chrome_released_utc"] = iso(released)
        tag = matching_vanadium_tag(version, tags)
        if tag:
            entry["vanadium_tag"] = tag
            entry["vanadium_released_utc"] = iso(tags[tag][0])

    # Include Vanadium tags that do not correspond to a Chrome version still
    # present in the Chromium Dash window.
    known_tags = {entry.get("vanadium_tag") for entry in entries.values()}
    for tag, (released, _object) in tags.items():
        if tag in known_tags:
            continue
        base = re.sub(r"\.0$", "", tag)
        entry = entries.setdefault(base, {
            "chrome_version": base,
            "chrome_released_utc": None,
            "vanadium_tag": tag,
            "vanadium_released_utc": iso(released),
            "graphite_version": None,
            "graphite_released_utc": None,
            "build_status": "not-built",
            "test_status": "untested",
            "notes": "Chrome timestamp outside the fetched window.",
        })

    # Attach Graphite release records.
    for release in releases.get("releases", []):
        version = release.get("chrome_version") or release.get("graphite_base")
        if not version:
            continue
        entry = entries.get(version)
        if not entry:
            continue
        entry["graphite_version"] = release.get("graphite_version")
        entry["graphite_released_utc"] = release.get("released_utc")
        entry["build_status"] = release.get("build_status", "unknown")
        entry["test_status"] = release.get("test_status", "unknown")
        if release.get("notes"):
            entry["notes"] = release["notes"]

    data["schema_version"] = 1
    data["generated_at_utc"] = iso(now())
    data["source"] = {
        "chrome": CHROMIUM_DASH,
        "vanadium": VANADIUM_REPO,
    }
    data["entries"] = sorted(entries.values(), key=lambda item: version_key(item["chrome_version"]), reverse=True)
    save_json(HISTORY_JSON, data)

    pin = load_pin()
    pinned = pin["vanadium"]["tag"]
    latest_tag = max(tags, key=lambda name: tags[name][0]) if tags else None
    latest_chrome = max(chrome, key=version_key) if chrome else None
    save_json(LATEST_JSON, {
        "checked_at_utc": iso(now()),
        "pinned_vanadium_tag": pinned,
        "latest_vanadium_tag": latest_tag,
        "latest_vanadium_tagged_at_utc": iso(tags[latest_tag][0]) if latest_tag else None,
        "latest_chrome_android_stable": latest_chrome,
        "latest_chrome_android_stable_at_utc": iso(chrome[latest_chrome]) if latest_chrome else None,
    })

    alerts: list[str] = []
    if latest_tag and version_key(latest_tag) > version_key(pinned):
        alerts.append(
            f"Vanadium {latest_tag} is newer than the pinned {pinned}; prepare an update."
        )
    if latest_chrome and latest_tag:
        if version_key(latest_chrome.split(".")[0]) > version_key(latest_tag.split(".")[0]):
            latest_date = chrome.get(latest_chrome)
            if latest_date and (now() - latest_date) > dt.timedelta(hours=72):
                alerts.append(
                    f"Chrome Android {latest_chrome} has been stable since {iso(latest_date)} "
                    f"while the newest Vanadium tag is {latest_tag}."
                )

    render(data)

    if args.alert_file is not None:
        args.alert_file.write_text("\n".join(alerts) + ("\n" if alerts else ""), encoding="utf-8")
    for alert in alerts:
        print(f"ALERT: {alert}", file=sys.stderr)

    print(f"updated {HISTORY_JSON.relative_to(ROOT)} ({len(data['entries'])} entries)")
    return 0


def record(args: argparse.Namespace) -> int:
    data = load_json(HISTORY_JSON, None)
    if data is None:
        print("history data missing; run update first", file=sys.stderr)
        return 1
    releases = load_json(RELEASES_JSON, {"schema_version": 1, "releases": []})

    manifest = None
    if args.manifest:
        manifest_path = pathlib.Path(args.manifest)
        if manifest_path.exists():
            with manifest_path.open(encoding="utf-8") as handle:
                manifest = json.load(handle)

    match = None
    for entry in data["entries"]:
        if entry.get("graphite_version") == args.version:
            match = entry
            break
    if match is None and args.chrome_version:
        # Reuse only a pending row. A Chrome version may have more than one
        # Graphite mini-release; each completed release keeps its own row.
        for entry in data["entries"]:
            if (
                entry.get("chrome_version") == args.chrome_version
                and not entry.get("graphite_version")
            ):
                match = entry
                break
    if match is None:
        match = {
            "chrome_version": args.chrome_version or args.version,
            "chrome_released_utc": None,
            "vanadium_tag": args.vanadium_tag,
            "vanadium_released_utc": None,
            "graphite_version": args.version,
            "graphite_released_utc": None,
            "build_status": args.build_status,
            "test_status": args.test_status,
            "notes": args.notes,
        }
        data["entries"].append(match)

    match["graphite_version"] = args.version
    match["graphite_released_utc"] = args.timestamp or iso(now())
    match["build_status"] = args.build_status
    match["test_status"] = args.test_status
    clean_notes = args.notes.strip()
    if clean_notes:
        match["notes"] = clean_notes
    if args.vanadium_tag:
        match["vanadium_tag"] = args.vanadium_tag

    existing = [release for release in releases["releases"]
                if release.get("graphite_version") != args.version]
    record = {
        "graphite_version": args.version,
        "chrome_version": match["chrome_version"],
        "vanadium_tag": match.get("vanadium_tag"),
        "released_utc": match["graphite_released_utc"],
        "build_status": args.build_status,
        "test_status": args.test_status,
        "notes": clean_notes,
    }
    if manifest:
        record["browser_version_code"] = manifest.get("browser", {}).get("version_code")
        record["browser_sha256"] = manifest.get("browser", {}).get("sha256")
        config = manifest.get("vanadium_config") or {}
        record["vanadium_config_version"] = config.get("version_code")
        record["vanadium_config_sha256"] = config.get("sha256")
    existing.append(record)
    releases["releases"] = sorted(existing, key=lambda item: version_key(item["graphite_version"]))
    save_json(RELEASES_JSON, releases)

    data["entries"].sort(key=lambda item: version_key(item["chrome_version"]), reverse=True)
    save_json(HISTORY_JSON, data)
    render(data)
    print(f"recorded Graphite {args.version} ({args.build_status}/{args.test_status})")
    return 0


def fmt_delta(later: str | None, earlier: str | None) -> str:
    later_dt = parse_iso(later)
    earlier_dt = parse_iso(earlier)
    if later_dt is None or earlier_dt is None:
        return "—"
    delta = later_dt - earlier_dt
    if delta.total_seconds() < 0:
        return "clock-skew"
    hours, remainder = divmod(int(delta.total_seconds()), 3600)
    days, hours = divmod(hours, 24)
    minutes = remainder // 60
    if days:
        return f"{days}d {hours}h"
    if hours:
        return f"{hours}h {minutes}m"
    return f"{minutes}m"


def fmt_timestamp(value: str | None) -> str:
    moment = parse_iso(value)
    if moment is None:
        return "—"
    return moment.strftime("%Y-%m-%d %H:%M UTC")


def render(data: dict) -> None:
    entries = data.get("entries", [])
    completed = [entry for entry in entries if entry.get("graphite_released_utc")]

    chrome_delays = []
    vanadium_delays = []
    for entry in completed:
        chrome_dt = parse_iso(entry.get("chrome_released_utc"))
        vanadium_dt = parse_iso(entry.get("vanadium_released_utc"))
        graphite_dt = parse_iso(entry.get("graphite_released_utc"))
        if chrome_dt and graphite_dt:
            chrome_delays.append((graphite_dt - chrome_dt).total_seconds())
        if vanadium_dt and graphite_dt:
            vanadium_delays.append((graphite_dt - vanadium_dt).total_seconds())

    def median(values: list[float]) -> float | None:
        if not values:
            return None
        values = sorted(values)
        middle = len(values) // 2
        if len(values) % 2:
            return values[middle]
        return (values[middle - 1] + values[middle]) / 2

    def fmt_seconds(seconds: float | None) -> str:
        if seconds is None:
            return "n/a"
        seconds = int(seconds)
        hours, remainder = divmod(seconds, 3600)
        days, hours = divmod(hours, 24)
        minutes = remainder // 60
        if days:
            return f"{days}d {hours}h"
        if hours:
            return f"{hours}h {minutes}m"
        return f"{minutes}m"

    lines = [
        "# Security update history",
        "",
        "This file is generated by `scripts/history.py`. Do not edit the table by hand.",
        "",
        "Graphite tracks **Chrome for Android Stable** and **GrapheneOS Vanadium**.",
        "Chrome dates come from the Chromium Dash release service; Vanadium dates",
        "come from signed Vanadium tags. A missing value means the information was",
        "not available, not that the release happened instantly.",
        "",
        "Operational targets are best-effort: publish within 12 hours of a matching",
        "Vanadium release and within 24 hours of Chrome Android Stable. When Vanadium",
        "has not rebased, Graphite cannot ship the newer Chromium security fixes without",
        "abandoning the Vanadium patch stack; the delay is reported below.",
        "",
        "| Chromium | Chrome Stable | Vanadium | Graphite | vs Chrome | vs Vanadium | Build | Tests | Notes |",
        "|---|---|---|---|---|---|---|---|---|",
    ]

    for entry in entries[:40]:
        notes = entry.get("notes") or ""
        lines.append(
            "| {chrome} | {chrome_at} | {vanadium} | {graphite} | {vs_chrome} | {vs_vanadium} | {build} | {tests} | {notes} |".format(
                chrome=entry.get("chrome_version", "—"),
                chrome_at=fmt_timestamp(entry.get("chrome_released_utc")),
                vanadium=(entry.get("vanadium_tag") or "pending upstream"),
                graphite=fmt_timestamp(entry.get("graphite_released_utc")),
                vs_chrome=fmt_delta(entry.get("graphite_released_utc"), entry.get("chrome_released_utc")),
                vs_vanadium=fmt_delta(entry.get("graphite_released_utc"), entry.get("vanadium_released_utc")),
                build=entry.get("build_status", "unknown"),
                tests=entry.get("test_status", "unknown"),
                notes=notes.replace("|", "\\|"),
            )
        )

    lines += [
        "",
        f"Entries shown: {min(len(entries), 40)} of {len(entries)}. Full data: `data/security-updates.json`.",
        "",
        "## Delay summary",
        "",
        f"- Completed Graphite releases: {len(completed)}",
        f"- Median delay vs Chrome: {fmt_seconds(median(chrome_delays))}",
        f"- Maximum delay vs Chrome: {fmt_seconds(max(chrome_delays) if chrome_delays else None)}",
        f"- Median delay vs Vanadium: {fmt_seconds(median(vanadium_delays))}",
        f"- Maximum delay vs Vanadium: {fmt_seconds(max(vanadium_delays) if vanadium_delays else None)}",
        "",
        "Failed or delayed releases remain in the table. Entries are never removed to",
        "improve the published statistics.",
        "",
        "## Upstream dependency note",
        "",
        "The selected baseline is pinned in `config/upstream.json`. Vanadium is the",
        "limiting factor whenever Chrome Android advances to a Chromium major release",
        "before Vanadium publishes a rebased tag. Graphite does not silently substitute",
        "a raw Chromium build for the Vanadium patch stack: doing so would drop",
        "privacy and hardening changes and would misrepresent the result as Graphite.",
        "",
    ]
    HISTORY_MD.write_text("\n".join(lines), encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)

    p_update = sub.add_parser("update")
    p_update.add_argument("--alert-file", type=pathlib.Path)
    p_update.set_defaults(func=update)

    p_record = sub.add_parser("record")
    p_record.add_argument("--version", required=True)
    p_record.add_argument("--chrome-version")
    p_record.add_argument("--vanadium-tag")
    p_record.add_argument("--timestamp")
    p_record.add_argument("--build-status", default="success",
                          choices=["success", "failed", "partial", "unknown"])
    p_record.add_argument("--test-status", default="untested",
                          choices=["passed", "failed", "partial", "untested"])
    p_record.add_argument("--notes", default="")
    p_record.add_argument("--manifest", type=pathlib.Path)
    p_record.set_defaults(func=record)

    p_render = sub.add_parser("render")
    p_render.set_defaults(func=lambda _args: (render(load_json(HISTORY_JSON, {"entries": []})) or 0))

    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
