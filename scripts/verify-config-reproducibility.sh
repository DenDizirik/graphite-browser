#!/usr/bin/env bash
# Compile Config twice from the same fixed inputs in two independent empty
# directories and compare all generated resources byte-for-byte.
#
# Usage:
#   scripts/verify-config-reproducibility.sh [--report <json>]

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

need python3
need sha256sum

REPORT=""
if [[ ${1:-} == --report ]]; then
    [[ $# -eq 2 ]] || die "--report requires a path"
    REPORT=$2
fi

TMP_PARENT=${TMPDIR:-/tmp}
DIR_A=$(mktemp -d "$TMP_PARENT/graphite-config-repro-a.XXXXXXXX")
DIR_B=$(mktemp -d "$TMP_PARENT/graphite-config-repro-b.XXXXXXXX")
trap 'rm -rf "$DIR_A" "$DIR_B"' EXIT

info "first independent Config compilation"
"$ROOT/scripts/build-config.sh" --output-dir "$DIR_A" >"$DIR_A/compile.log" 2>&1
info "second independent Config compilation"
"$ROOT/scripts/build-config.sh" --output-dir "$DIR_B" >"$DIR_B/compile.log" 2>&1

python3 - "$DIR_A" "$DIR_B" "$ROOT/config/filter-lists.lock.json" "$REPORT" <<'PY'
import hashlib
import json
import pathlib
import sys

a, b, lock_path, report_path = sys.argv[1:]
a = pathlib.Path(a)
b = pathlib.Path(b)
lock = json.load(open(lock_path, encoding="utf-8"))

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

expected = {"proto_config.pb2"} | {item["asset"] for item in lock["lists"]}
for directory in (a, b):
    actual = {
        path.name
        for path in directory.iterdir()
        if path.is_file() and (path.name == "proto_config.pb2" or path.name.startswith("unindexed_ruleset"))
    }
    if actual != expected:
        raise SystemExit(f"{directory}: asset set mismatch: {sorted(actual ^ expected)}")

rows = []
ok = True
for name in sorted(expected):
    left = digest(a / name)
    right = digest(b / name)
    same = left == right
    ok = ok and same
    rows.append({"asset": name, "sha256": left, "identical": same})

manifest_same = (a / "manifest.json").read_bytes() == (b / "manifest.json").read_bytes()
ok = ok and manifest_same

report = {
    "status": "PASS" if ok else "FAIL",
    "resource_revision": lock["resource_revision"],
    "config_schema_version": lock["config_schema_version"],
    "assets_compared": len(rows),
    "assets_identical": sum(1 for row in rows if row["identical"]),
    "manifest_identical": manifest_same,
    "assets": rows,
}
if report_path:
    pathlib.Path(report_path).write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

print(f"assets compared: {report['assets_compared']}")
print(f"assets identical: {report['assets_identical']}")
print(f"manifest identical: {report['manifest_identical']}")
for row in rows:
    print(f"  {'OK' if row['identical'] else 'DIFF'}  {row['asset']}  {row['sha256']}")
if not ok:
    raise SystemExit("Config reproducibility check failed")
print("Config reproducibility: PASS")
PY
