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
CHROME_VERSION_HISTORY = (
    "https://versionhistory.googleapis.com/v1/chrome/platforms/android/"
    "channels/stable/versions/all/releases?filter=endtime=none"
)
GRAPHITE_RELEASES_API = (
    "https://api.github.com/repos/DenDizirik/graphite-browser-android/releases?per_page=20"
)
CHROME_RELEASES_FEED = (
    "https://chromereleases.googleblog.com/feeds/posts/default?alt=json&max-results=100"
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


def fetch_url(url: str, headers: dict[str, str] | None = None) -> bytes:
    request_headers = {"User-Agent": "Graphite-release-monitor/2"}
    if headers:
        request_headers.update(headers)
    request = urllib.request.Request(url, headers=request_headers)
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


def fetch_chrome_android_announcements() -> dict[str, dict[str, dt.datetime]]:
    """Return Chrome for Android early/full stable announcement dates.

    Chromium Dash timestamps are build times, not stable-release dates, and the
    version-history rollout fraction stays below 1 for days after full Stable.
    The Chrome Releases blog is the authority for the early/full distinction.
    """
    payload = json.loads(fetch_url(CHROME_RELEASES_FEED).decode("utf-8"))
    result: dict[str, dict[str, dt.datetime]] = {}
    for entry in payload.get("feed", {}).get("entry", []):
        if entry.get("title", {}).get("$t") != "Chrome for Android Update":
            continue
        content = entry.get("content", {}).get("$t", "")
        match = re.search(
            r"released\s+(?:<b>)?Chrome\s+\d+\s+\((\d+\.\d+\.\d+\.\d+)\)",
            content,
        )
        if not match:
            continue
        published = parse_iso(entry.get("published", {}).get("$t"))
        if published is None:
            continue
        kind = (
            "early"
            if "early Stable" in content or "small percentage" in content
            else "stable"
        )
        result.setdefault(match.group(1), {})[kind] = published
    return result


def fetch_chrome_channel_state() -> dict[str, dict]:
    """Return currently serving Android Stable versions and rollout fractions.

    Chrome's Early Stable rollout is served from the Stable channel with a small
    fraction. A version with fraction >= 0.99 is treated as full Stable; a
    version with 0 < fraction < 0.99 is Early Stable. This avoids treating a
    small-percentage rollout as a required stable update.
    """
    payload = json.loads(fetch_url(CHROME_VERSION_HISTORY).decode("utf-8"))
    state: dict[str, dict] = {}
    for item in payload.get("releases", []):
        version = item.get("version")
        serving = item.get("serving") or {}
        start = parse_iso(serving.get("startTime"))
        try:
            fraction = float(item.get("fraction", 0))
        except (TypeError, ValueError):
            fraction = 0
        if not version or start is None or fraction <= 0:
            continue
        previous = state.get(version)
        if previous is None or start > previous["start"]:
            state[version] = {"start": start, "fraction": fraction}
        else:
            previous["fraction"] = max(previous["fraction"], fraction)
    for record in state.values():
        record["channel"] = "stable" if record["fraction"] >= 0.99 else "early"
    return state


def public_release_from_payload(payload: list[dict]) -> dict | None:
    releases = []
    for item in payload:
        if item.get("draft") or item.get("prerelease"):
            continue
        tag = item.get("tag_name") or ""
        match = re.fullmatch(r"v?(\d+\.\d+\.\d+\.\d+\.\d+)", tag)
        if not match:
            continue
        graphite_version = match.group(1)
        chrome_version = ".".join(graphite_version.split(".")[:4])
        releases.append({
            "graphite_version": graphite_version,
            "chrome_version": chrome_version,
            "released_utc": item.get("published_at"),
            "html_url": item.get("html_url"),
            "source": "github",
        })
    if not releases:
        return None
    return max(releases, key=lambda item: version_key(item["graphite_version"]))


def fetch_public_graphite_release() -> dict:
    payload = json.loads(
        fetch_url(GRAPHITE_RELEASES_API, {"Accept": "application/vnd.github+json"}).decode(
            "utf-8"
        )
    )
    if not isinstance(payload, list):
        raise ValueError("GitHub releases API did not return a list")
    release = public_release_from_payload(payload)
    if release is None:
        raise ValueError("no published Graphite release found")
    return release


def local_public_release(releases: dict) -> dict | None:
    candidates = [
        item for item in releases.get("releases", []) if item.get("graphite_version")
    ]
    if not candidates:
        return None
    latest = max(candidates, key=lambda item: version_key(item["graphite_version"]))
    return {
        "graphite_version": latest["graphite_version"],
        "chrome_version": latest.get("chrome_version")
        or ".".join(latest["graphite_version"].split(".")[:4]),
        "vanadium_tag": latest.get("vanadium_tag"),
        "released_utc": latest.get("released_utc"),
        "source": "local-data",
    }


def attach_public_release_metadata(public: dict | None, releases: dict) -> dict | None:
    if public is None:
        return None
    result = dict(public)
    if not result.get("vanadium_tag"):
        for item in releases.get("releases", []):
            if item.get("graphite_version") == result["graphite_version"]:
                result["vanadium_tag"] = item.get("vanadium_tag")
                break
    return result


def evaluate_update(
    pin: dict,
    chrome_state: dict[str, dict],
    tags: dict[str, tuple[dt.datetime, str]],
    public: dict | None,
    local_releases: dict,
) -> dict:
    """Compare upstream state, the local pin and the actually published release."""
    alerts: list[str] = []

    def add(severity: str, message: str) -> None:
        alerts.append(f"{severity.upper()}: {message}")

    pinned_chrome = pin["chromium"]["tag"]
    pinned_vanadium = pin["vanadium"]["tag"]
    stable_versions = [
        version for version, state in chrome_state.items() if state["channel"] == "stable"
    ]
    early_versions = [
        version for version, state in chrome_state.items() if state["channel"] == "early"
    ]
    latest_stable = max(stable_versions, key=version_key) if stable_versions else None
    latest_early = max(early_versions, key=version_key) if early_versions else None
    latest_tag = max(tags, key=lambda name: tags[name][0]) if tags else None
    public = attach_public_release_metadata(public, local_releases)

    public_chrome = public.get("chrome_version") if public else None
    public_vanadium = public.get("vanadium_tag") if public else None
    public_version = public.get("graphite_version") if public else None

    if public is None:
        add("action", "No published Graphite release metadata; cannot compare upstream with delivery.")
    if latest_stable is None:
        add("action", "Cannot determine full Stable Chrome Android from the version history API.")

    if public_chrome and latest_stable:
        if version_key(public_chrome) < version_key(latest_stable):
            add(
                "action",
                f"Public Graphite {public_version} uses Chrome {public_chrome}, "
                f"behind full Stable {latest_stable}.",
            )
        elif version_key(public_chrome) == version_key(latest_stable):
            add(
                "info",
                f"Public Graphite {public_version} matches full Stable Chrome {latest_stable}.",
            )
    if public_chrome and latest_early and version_key(latest_early) > version_key(public_chrome):
        if latest_stable is None or version_key(latest_early) > version_key(latest_stable):
            add(
                "info",
                f"Chrome Early Stable {latest_early} is newer than public Graphite "
                f"{public_version}; not full Stable, no action required.",
            )

    if public_chrome and version_key(pinned_chrome) > version_key(public_chrome):
        add(
            "action",
            f"Chromium pin {pinned_chrome} is newer than public Graphite "
            f"{public_chrome}; pin updated but release not published.",
        )
    if public_chrome and version_key(pinned_chrome) < version_key(public_chrome):
        add(
            "action",
            f"Chromium pin {pinned_chrome} is older than public Graphite {public_chrome}; update the pin.",
        )
    if public_vanadium and version_key(pinned_vanadium) > version_key(public_vanadium):
        add(
            "action",
            f"Vanadium pin {pinned_vanadium} is newer than public Graphite "
            f"{public_vanadium}; pin updated but release not published.",
        )
    if public_vanadium and version_key(pinned_vanadium) < version_key(public_vanadium):
        add(
            "action",
            f"Vanadium pin {pinned_vanadium} is older than public Graphite "
            f"{public_vanadium}; update the pin.",
        )
    if public and not public_vanadium:
        add("info", f"Vanadium tag for public Graphite {public_version} is unknown; compare manually.")

    if latest_stable and version_key(pinned_chrome) < version_key(latest_stable):
        add(
            "action",
            f"Chromium pin {pinned_chrome} is behind full Stable {latest_stable}; prepare an update.",
        )
    if latest_early and version_key(pinned_chrome) < version_key(latest_early):
        if latest_stable is None or version_key(latest_early) > version_key(latest_stable):
            add(
                "info",
                f"Chromium Early Stable {latest_early} is newer than the pin "
                f"{pinned_chrome}; not full Stable, no action required.",
            )
    if latest_tag and version_key(latest_tag) > version_key(pinned_vanadium):
        add("action", f"Vanadium {latest_tag} is newer than the pinned {pinned_vanadium}; prepare an update.")
    if public_vanadium and latest_tag and version_key(public_vanadium) < version_key(latest_tag):
        add(
            "action",
            f"Public Graphite uses Vanadium {public_vanadium}; newest tag is {latest_tag}.",
        )

    pin_published = False
    if public_chrome and version_key(public_chrome) >= version_key(pinned_chrome):
        pin_published = True
    if public_vanadium and version_key(public_vanadium) < version_key(pinned_vanadium):
        pin_published = False

    return {
        "alerts": alerts,
        "latest_stable": latest_stable,
        "latest_early": latest_early,
        "latest_vanadium_tag": latest_tag,
        "public": public,
        "pin_published": pin_published,
    }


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
    release_rows = {
        entry["graphite_version"]: entry
        for entry in data.get("entries", [])
        if entry.get("graphite_version")
    }

    chrome = fetch_chrome_releases()
    tags = fetch_vanadium_tags()
    monitor_notes: list[str] = []

    try:
        announcements = fetch_chrome_android_announcements()
    except Exception as error:  # noqa: BLE001 - network failures must be visible
        announcements = {}
        monitor_notes.append(
            f"INFO: Chrome release announcement lookup unavailable: {error}"
        )

    try:
        channel_state = fetch_chrome_channel_state()
    except Exception as error:  # noqa: BLE001 - network failures must be visible
        channel_state = {}
        monitor_notes.append(
            f"INFO: Chrome Early Stable/Stable classification unavailable: {error}"
        )

    # A full-Stable blog announcement is authoritative even while the rollout
    # fraction is still below 1. Early-Stable announcements must not count as
    # the required stable date.
    for version, dates in announcements.items():
        if "stable" in dates:
            chrome[version] = dates["stable"]
            channel_state[version] = {
                "start": dates["stable"],
                "fraction": 1.0,
                "channel": "stable",
            }
        elif "early" in dates and version not in channel_state:
            chrome[version] = dates["early"]
            channel_state[version] = {
                "start": dates["early"],
                "fraction": 0.1,
                "channel": "early",
            }

    try:
        public = fetch_public_graphite_release()
    except Exception as error:  # noqa: BLE001 - fall back to the local release record
        public = local_public_release(releases)
        monitor_notes.append(
            f"INFO: GitHub release lookup failed; using local release data: {error}"
        )

    # Include currently serving versions that may not be in the Dash window.
    for version, state in channel_state.items():
        chrome.setdefault(version, state["start"])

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
        if version in channel_state:
            entry["chrome_channel"] = channel_state[version]["channel"]
        else:
            entry.setdefault("chrome_channel", "unknown")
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
        graphite_version = release.get("graphite_version")
        if not graphite_version:
            continue
        row = dict(entry, graphite_version=graphite_version)
        row["graphite_released_utc"] = release.get("released_utc")
        row["build_status"] = release.get("build_status", "unknown")
        row["test_status"] = release.get("test_status", "unknown")
        row["notes"] = release.get("notes", "")
        if release.get("vanadium_tag"):
            tag = release["vanadium_tag"]
            row["vanadium_tag"] = tag
            row["vanadium_released_utc"] = iso(tags[tag][0]) if tag in tags else None
        release_rows[graphite_version] = row

    data["schema_version"] = 1
    data["generated_at_utc"] = iso(now())
    data["source"] = {
        "chrome": CHROMIUM_DASH,
        "chrome_channels": CHROME_VERSION_HISTORY,
        "graphite_releases": GRAPHITE_RELEASES_API,
        "vanadium": VANADIUM_REPO,
    }
    released_bases = {row["chrome_version"] for row in release_rows.values()}
    pending = (entry for version, entry in entries.items() if version not in released_bases)
    data["entries"] = sorted(
        [*pending, *release_rows.values()],
        key=lambda item: (version_key(item["chrome_version"]),
                          version_key(item.get("graphite_version") or "")),
        reverse=True,
    )
    save_json(HISTORY_JSON, data)

    pin = load_pin()
    pinned = pin["vanadium"]["tag"]
    result = evaluate_update(pin, channel_state, tags, public, releases)
    alerts = monitor_notes + result["alerts"]
    latest_stable = result["latest_stable"]
    latest_early = result["latest_early"]
    latest_tag = result["latest_vanadium_tag"]
    public = result["public"]
    stable_at = (
        channel_state[latest_stable]["start"]
        if latest_stable and latest_stable in channel_state
        else None
    )
    early_at = (
        channel_state[latest_early]["start"]
        if latest_early and latest_early in channel_state
        else None
    )
    stable_announced = chrome.get(latest_stable) if latest_stable else None
    early_announced = chrome.get(latest_early) if latest_early else None
    save_json(LATEST_JSON, {
        "checked_at_utc": iso(now()),
        "pinned_chromium_tag": pin["chromium"]["tag"],
        "pinned_vanadium_tag": pinned,
        "latest_chromium_full_stable": latest_stable,
        "latest_chromium_full_stable_at_utc": iso(stable_announced or stable_at),
        "latest_chromium_full_stable_rollout_at_utc": iso(stable_at),
        "latest_chromium_early_stable": latest_early,
        "latest_chromium_early_stable_at_utc": iso(early_announced or early_at),
        "latest_chromium_early_stable_rollout_at_utc": iso(early_at),
        "latest_chrome_android_stable": latest_stable,
        "latest_chrome_android_stable_at_utc": iso(stable_announced or stable_at),
        "latest_chrome_android_early_stable": latest_early,
        "latest_chrome_android_early_stable_at_utc": iso(early_announced or early_at),
        "latest_vanadium_tag": latest_tag,
        "latest_vanadium_tagged_at_utc": iso(tags[latest_tag][0]) if latest_tag else None,
        "latest_public_graphite_version": public.get("graphite_version") if public else None,
        "latest_public_graphite_chrome_version": public.get("chrome_version") if public else None,
        "latest_public_graphite_vanadium_tag": public.get("vanadium_tag") if public else None,
        "latest_public_graphite_released_utc": public.get("released_utc") if public else None,
        "latest_public_graphite_url": public.get("html_url") if public else None,
        "public_release_source": public.get("source") if public else None,
        "pin_published": result["pin_published"],
        "alerts": alerts,
    })

    render(data)

    if args.alert_file is not None:
        args.alert_file.write_text("\n".join(alerts) + ("\n" if alerts else ""), encoding="utf-8")
    for alert in alerts:
        print(alert, file=sys.stderr)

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
        "Chrome dates come from Chrome for Android release announcements; Early",
        "Stable posts are recorded separately and only full Stable counts for the delay.",
        "Vanadium",
        "dates come from signed Vanadium tags. A missing value means the information",
        "was not available, not that the release happened instantly. Early Stable is",
        "informational; only full Stable is a required update target.",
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
        chrome_at = fmt_timestamp(entry.get("chrome_released_utc"))
        if entry.get("chrome_channel") == "early":
            chrome_at += " (early)"
        elif entry.get("chrome_channel") == "unknown":
            chrome_at += " (channel unknown)"
        lines.append(
            "| {chrome} | {chrome_at} | {vanadium} | {graphite} | {vs_chrome} | {vs_vanadium} | {build} | {tests} | {notes} |".format(
                chrome=entry.get("chrome_version", "—"),
                chrome_at=chrome_at,
                vanadium=(entry.get("vanadium_tag") or "pending upstream"),
                graphite=(
                    f'{entry["graphite_version"]} · {fmt_timestamp(entry.get("graphite_released_utc"))}'
                    if entry.get("graphite_version") else "—"
                ),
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
