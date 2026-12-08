#!/usr/bin/env bash
# Compile the self-built Vanadium Config assets from the fixed local filter-list
# snapshot. Uses the upstream ruleset_converter and Config generator; does not
# fetch lists, build a Config APK, or rebuild Chromium.
#
# Usage:
#   scripts/build-config.sh [--output-dir <dir>]
#
# Environment:
#   GRAPHITE_RULESET_CONVERTER  override the host ruleset_converter path
#   GRAPHITE_CONFIG_GENERATOR   override the upstream generator wrapper path
#   GRAPHITE_PROTOC             override the host protoc path

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

need python3
need sha256sum
need file

OUTPUT_DIR=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --output-dir)
            [[ $# -ge 2 ]] || die "--output-dir requires a value"
            OUTPUT_DIR=$2
            shift 2
            ;;
        *)
            die "unknown argument: $1"
            ;;
    esac
done

SOURCES="$ROOT/config/filter-lists.sources.json"
LOCK="$ROOT/config/filter-lists.lock.json"
[[ -f $SOURCES && -f $LOCK ]] || die "filter-list sources/lock missing"

REVISION=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["resource_revision"])' "$LOCK")
if [[ -z $OUTPUT_DIR ]]; then
    OUTPUT_DIR="$BUILD_DIR/graphite-config/$REVISION"
fi
mkdir -p "$OUTPUT_DIR/logs"

find_host_tool() {
    local name=$1
    local override=${2:-}
    if [[ -n $override ]]; then
        [[ -x $override ]] || die "configured tool is not executable: $override"
        printf '%s\n' "$override"
        return
    fi
    local candidate
    for candidate in \
        "$OUT_DIR/clang_x64/$name" \
        "$OUT_DIR/$name"; do
        if [[ -x $candidate ]] && file "$candidate" | grep -q 'x86-64'; then
            printf '%s\n' "$candidate"
            return
        fi
    done
    die "host $name not found; build the pinned Chromium target first (see docs/CONFIG-BUILD.md)"
}

RULESET_CONVERTER=$(find_host_tool ruleset_converter "${GRAPHITE_RULESET_CONVERTER:-}")
CONFIG_GENERATOR=${GRAPHITE_CONFIG_GENERATOR:-"$OUT_DIR/bin/android_config_apk/config_apk_generator.py"}
[[ -x $CONFIG_GENERATOR ]] || die "Config generator wrapper missing: $CONFIG_GENERATOR"
PROTOC=${GRAPHITE_PROTOC:-}
if [[ -z $PROTOC ]]; then
    for candidate in "$OUT_DIR/clang_x64/protoc" "$OUT_DIR/protoc"; do
        if [[ -x $candidate ]] && file "$candidate" | grep -q 'x86-64'; then
            PROTOC=$candidate
            break
        fi
    done
fi
[[ -n $PROTOC && -x $PROTOC ]] || die "host protoc not found"

export JAVA_HOME="$CHROMIUM_DIR/third_party/jdk/current"
export PATH="$JAVA_HOME/bin:$PATH"

# Validate fixed inputs against the lock before doing any work.
python3 - "$ROOT" "$LOCK" "$SOURCES" <<'PY'
import hashlib
import json
import pathlib
import sys

root, lock_path, sources_path = map(pathlib.Path, sys.argv[1:])
lock = json.load(open(lock_path, encoding="utf-8"))
sources = json.load(open(sources_path, encoding="utf-8"))
if lock["resource_revision"] != sources["resource_revision"]:
    raise SystemExit("source and lock resource revisions differ")
for item in lock["lists"]:
    path = root / item["file"]
    if not path.is_file():
        raise SystemExit(f"missing fixed list: {item['file']}")
    data = path.read_bytes()
    digest = hashlib.sha256(data).hexdigest()
    if digest != item["sha256"] or len(data) != item["size"]:
        raise SystemExit(f"fixed list has changed: {item['file']}")
print(f"validated {len(lock['lists'])} fixed lists")
PY

# The generator is the upstream Vanadium Kotlin/Java config generator. Its
# output is deterministic for the pinned source.
"$CONFIG_GENERATOR" --out_file="$OUTPUT_DIR/proto_config.pb2" \
    >"$OUTPUT_DIR/logs/proto_config.log" 2>&1 \
    || { cat "$OUTPUT_DIR/logs/proto_config.log" >&2; die "proto_config generation failed"; }
[[ -s "$OUTPUT_DIR/proto_config.pb2" ]] || die "empty proto_config.pb2"
"$PROTOC" \
    --decode=app.vanadium.config.proto.Configs \
    --proto_path="$CHROMIUM_DIR/vanadium/android_config/proto" \
    "$CHROMIUM_DIR/vanadium/android_config/proto/config.proto" \
    < "$OUTPUT_DIR/proto_config.pb2" >/dev/null \
    || die "generated proto_config.pb2 is not valid for the pinned schema"

python3 - "$ROOT" "$LOCK" "$OUTPUT_DIR" "$RULESET_CONVERTER" "$CONFIG_GENERATOR" "$PROTOC" <<'PY'
import hashlib
import json
import pathlib
import subprocess
import sys

root, lock_path, out_dir, converter, generator, protoc = sys.argv[1:]
root = pathlib.Path(root)
lock = json.load(open(lock_path, encoding="utf-8"))
out_dir = pathlib.Path(out_dir)

def sha256(path):
    return hashlib.sha256(pathlib.Path(path).read_bytes()).hexdigest()

for item in lock["lists"]:
    source = root / item["file"]
    target = out_dir / item["asset"]
    log = out_dir / "logs" / (item["asset"] + ".log")
    with log.open("wb") as handle:
        result = subprocess.run([
            converter,
            "--input_format=filter-list",
            "--output_format=unindexed-ruleset",
            "--input_files=" + str(source),
            "--output_file=" + str(target),
        ], stdout=handle, stderr=handle)
    if result.returncode != 0 or not target.is_file() or target.stat().st_size == 0:
        raise SystemExit(f"ruleset compilation failed: {item['asset']} (see {log})")

assets = {}
for item in lock["lists"]:
    target = out_dir / item["asset"]
    assets[item["asset"]] = {"sha256": sha256(target), "size": target.stat().st_size}
assets["proto_config.pb2"] = {
    "sha256": sha256(out_dir / "proto_config.pb2"),
    "size": (out_dir / "proto_config.pb2").stat().st_size,
}

manifest = {
    "schema_version": 1,
    "package": "app.vanadium.config",
    "version_code": lock["config_schema_version"],
    "version_name": str(lock["config_schema_version"]),
    "resource_revision": lock["resource_revision"],
    "upstream_vanadium_tag": lock["upstream_vanadium_tag"],
    "upstream_vanadium_commit": lock["upstream_vanadium_commit"],
    "source_lock_sha256": sha256(lock_path),
    "tools": {
        "ruleset_converter": {"sha256": sha256(converter), "target": "//components/subresource_filter/tools:ruleset_converter"},
        "config_generator": {"sha256": sha256(generator), "source": "//vanadium/android_config/proto/host:proto_config_generator_java"},
        "protoc": {"sha256": sha256(protoc)},
    },
    "assets": dict(sorted(assets.items())),
}
(out_dir / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
print(f"compiled {len(assets)} assets into {out_dir}")
PY

info "Config assets: $OUTPUT_DIR"
python3 - "$OUTPUT_DIR/manifest.json" <<'PY'
import json
import sys

m = json.load(open(sys.argv[1], encoding="utf-8"))
print(f"revision={m['resource_revision']} schema={m['version_code']} assets={len(m['assets'])}")
for name, info in m["assets"].items():
    print(f"  {name}  {info['size']}  {info['sha256']}")
PY
