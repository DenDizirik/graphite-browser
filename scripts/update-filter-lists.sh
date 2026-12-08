#!/usr/bin/env bash
# Explicitly update the fixed filter-list snapshot used to compile the
# self-built Vanadium Config assets.
#
# This is the ONLY script that fetches filter-list URLs. Normal browser and
# Config builds read config/filter-lists.lock.json and the local files only.
#
# Usage:
#   scripts/update-filter-lists.sh --fetch
#   scripts/update-filter-lists.sh --from-dir <directory-with-upstream-files>
#
# --fetch downloads the pinned upstream URLs, concatenating multiple URLs for
# the main list in the order listed. --from-dir imports an existing snapshot
# without network access. Both write config/filter-lists.lock.json.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

need python3
need sha256sum
need stat

MODE=
FROM_DIR=
case ${1:-} in
    --fetch)
        MODE=fetch
        [[ $# -eq 1 ]] || die "usage: $0 --fetch"
        ;;
    --from-dir)
        MODE=from-dir
        FROM_DIR=${2:-}
        [[ $# -eq 2 && -n $FROM_DIR && -d $FROM_DIR ]] \
            || die "usage: $0 --from-dir <directory>"
        ;;
    *)
        die "usage: $0 --fetch | --from-dir <directory>"
        ;;
esac

SOURCES="$ROOT/config/filter-lists.sources.json"
LOCK="$ROOT/config/filter-lists.lock.json"
DEST="$ROOT/config/filter-lists"
[[ -f $SOURCES ]] || die "missing $SOURCES"
mkdir -p "$DEST"

if [[ $MODE == fetch ]]; then
    need curl
    TMP=$(mktemp -d "${TMPDIR:-/tmp}/graphite-filter-lists.XXXXXXXX")
    trap 'rm -rf "$TMP"' EXIT
fi

python3 - "$SOURCES" "$DEST" "$MODE" "$FROM_DIR" "$LOCK" "${TMP:-}" <<'PY'
import datetime
import hashlib
import json
import pathlib
import re
import shutil
import subprocess
import sys

sources_path, dest, mode, from_dir, lock_path, tmp = sys.argv[1:]
sources = json.load(open(sources_path, encoding="utf-8"))
dest = pathlib.Path(dest)
tmp = pathlib.Path(tmp) if tmp else None

def now_utc():
    return datetime.datetime.now(datetime.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")

def file_time_utc(path):
    ts = path.stat().st_mtime
    return datetime.datetime.fromtimestamp(ts, datetime.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")

def header(text, name):
    match = re.search(r"^!\s*" + name + r"\s*:\s*(.+)$", text, re.M | re.I)
    return match.group(1).strip() if match else None

def download(url, out):
    subprocess.run([
        "curl", "-fsSL", "--proto", "=https", "--tlsv1.2",
        "--max-time", "300", url, "-o", str(out)
    ], check=True)

entries = []
for item in sources["lists"]:
    key = item["key"]
    out_name = pathlib.Path(item["source_file"]).name
    out = dest / out_name
    if mode == "from-dir":
        src = pathlib.Path(from_dir) / out_name
        if not src.is_file():
            raise SystemExit(f"missing source snapshot: {src}")
        shutil.copyfile(src, out)
        retrieved = file_time_utc(src)
    else:
        pieces = []
        for index, url in enumerate(item["urls"]):
            piece = tmp / f"{key}.{index}.part"
            download(url, piece)
            if piece.stat().st_size == 0:
                raise SystemExit(f"empty download: {url}")
            pieces.append(piece)
        with out.open("wb") as handle:
            for piece in pieces:
                handle.write(piece.read_bytes())
        retrieved = now_utc()

    data = out.read_bytes()
    text = data.decode("utf-8", errors="replace")
    entries.append({
        "key": key,
        "asset": item["asset"],
        "file": item["source_file"],
        "urls": item["urls"],
        "retrieved_at_utc": retrieved,
        "sha256": hashlib.sha256(data).hexdigest(),
        "size": len(data),
        "title": header(text, "Title") or item.get("title"),
        "version": header(text, "Version"),
        "upstream_last_modified": header(text, "Last modified"),
        "git_revision": header(text, "Commit"),
        "license": item["license"],
        "license_url": item["license_url"],
        "attribution": item["attribution"],
        "notes": item.get("notes", ""),
    })

lock = {
    "schema_version": 1,
    "resource_revision": sources["resource_revision"],
    "config_schema_version": sources["config_schema_version"],
    "upstream_vanadium_tag": sources["upstream_vanadium_tag"],
    "upstream_vanadium_commit": sources["upstream_vanadium_commit"],
    "lock_created_at_utc": now_utc(),
    "lists": entries,
}
pathlib.Path(lock_path).write_text(json.dumps(lock, indent=2) + "\n", encoding="utf-8")
print(f"wrote {lock_path} with {len(entries)} lists")
PY

info "filter-list snapshot updated"
info "resource revision: $(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["resource_revision"])' "$LOCK")"
