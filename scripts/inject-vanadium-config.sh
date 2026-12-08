#!/usr/bin/env bash
# Replace the content-blocking assets inside an unsigned browser APK with the
# self-built assets from scripts/build-config.sh.
#
# The replacement entries are stored uncompressed with a fixed timestamp so
# the final artifact does not depend on the current time.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

APK=${1:-}
CONFIG_DIR=${2:-}
[[ -n $APK && -f $APK ]] || die "usage: $0 <browser.apk> <verified-config-dir>"
[[ -n $CONFIG_DIR && -f "$CONFIG_DIR/manifest.json" ]] \
    || die "self-built Config asset manifest missing: $CONFIG_DIR"

need python3
need unzip
need zip

TARGET=$APK
WORK="$APK.inject.$$"
VERSION_DIR=$(mktemp -d)
trap 'rm -f "$WORK"; rm -rf "$VERSION_DIR"' EXIT
cp "$APK" "$WORK"
APK=$WORK

VERSION_CODE=$(python3 - "$CONFIG_DIR/manifest.json" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle)["version_code"])
PY
)
RESOURCE_REVISION=$(python3 - "$CONFIG_DIR/manifest.json" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle)["resource_revision"])
PY
)
printf '%s\n' "$VERSION_CODE" > "$VERSION_DIR/vanadium_config_version"
printf '%s\n' "$RESOURCE_REVISION" > "$VERSION_DIR/graphite_config_revision"
TZ=UTC touch -t 198101010101.02 "$VERSION_DIR/vanadium_config_version" "$VERSION_DIR/graphite_config_revision"

mapfile -t ASSETS < <(python3 - "$CONFIG_DIR/manifest.json" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    manifest = json.load(handle)
for name in sorted(manifest["assets"]):
    print(name)
PY
)
[[ ${#ASSETS[@]} -gt 0 ]] || die "no Config assets to inject"
[[ " ${ASSETS[*]} " == *" proto_config.pb2 "* ]] \
    || die "Config asset manifest has no proto_config.pb2"
[[ " ${ASSETS[*]} " == *" unindexed_ruleset "* ]] \
    || die "Config asset manifest has no unindexed_ruleset"

EXISTING=$(unzip -Z1 "$APK")
mapfile -t TO_REMOVE < <(
    grep -E '^(assets/)?(proto_config\.pb2|unindexed_ruleset.*|vanadium_config_version|graphite_config_revision)$' \
        <<<"$EXISTING" || true
)
if (( ${#TO_REMOVE[@]} > 0 )); then
    TZ=UTC zip -d -q "$APK" "${TO_REMOVE[@]}"
fi

(
    cd "$CONFIG_DIR"
    TZ=UTC touch -t 198101010101.02 "${ASSETS[@]}"
    TZ=UTC zip -0 -X -q "$APK" "${ASSETS[@]}"
)
(
    cd "$VERSION_DIR"
    TZ=UTC zip -0 -X -q "$APK" vanadium_config_version graphite_config_revision
)

python3 - "$APK" "$CONFIG_DIR/manifest.json" <<'PY'
import hashlib
import json
import sys
import zipfile

apk_path, manifest_path = sys.argv[1:]
with open(manifest_path, encoding="utf-8") as handle:
    manifest = json.load(handle)
assets = manifest["assets"]

with zipfile.ZipFile(apk_path) as archive:
    names = archive.namelist()
    version_name = "vanadium_config_version"
    if names.count(version_name) != 1:
        raise SystemExit("vanadium_config_version entry is missing or duplicated")
    version_info = archive.getinfo(version_name)
    if version_info.compress_type != zipfile.ZIP_STORED:
        raise SystemExit("vanadium_config_version entry is compressed")
    if version_info.date_time[:3] != (1981, 1, 1):
        raise SystemExit("vanadium_config_version has an unexpected timestamp")
    version_data = archive.read(version_name).decode("ascii").strip()
    if version_data != str(manifest["version_code"]):
        raise SystemExit("vanadium_config_version does not match the Config manifest")
    revision_name = "graphite_config_revision"
    if names.count(revision_name) != 1:
        raise SystemExit("graphite_config_revision entry is missing or duplicated")
    revision_info = archive.getinfo(revision_name)
    if revision_info.compress_type != zipfile.ZIP_STORED:
        raise SystemExit("graphite_config_revision entry is compressed")
    if revision_info.date_time[:3] != (1981, 1, 1):
        raise SystemExit("graphite_config_revision has an unexpected timestamp")
    revision_data = archive.read(revision_name).decode("ascii").strip()
    if revision_data != manifest["resource_revision"]:
        raise SystemExit("graphite_config_revision does not match the Config manifest")
    for name, expected in assets.items():
        count = names.count(name)
        if count != 1:
            raise SystemExit(f"{name}: expected exactly one APK entry, found {count}")
        info = archive.getinfo(name)
        if info.is_dir():
            raise SystemExit(f"{name}: APK entry is a directory")
        if info.compress_type != zipfile.ZIP_STORED:
            raise SystemExit(f"{name}: APK entry is compressed")
        if info.date_time[:3] != (1981, 1, 1):
            raise SystemExit(f"{name}: unexpected APK timestamp {info.date_time}")
        digest = hashlib.sha256(archive.read(name)).hexdigest()
        if digest != expected["sha256"]:
            raise SystemExit(f"{name}: SHA-256 mismatch in APK")
        if info.file_size != expected["size"]:
            raise SystemExit(f"{name}: size mismatch in APK")

    unexpected = []
    for name in set(names):
        base = name[len("assets/"):] if name.startswith("assets/") else name
        is_filter_asset = base == "proto_config.pb2" or base.startswith(
            "unindexed_ruleset"
        )
        if is_filter_asset and (name.startswith("assets/") or base not in assets):
            unexpected.append(name)
    if unexpected:
        raise SystemExit(
            "unexpected content-blocking assets in APK: "
            + ", ".join(sorted(unexpected))
        )
PY

mv "$WORK" "$TARGET"
trap - EXIT
info "injected ${#ASSETS[@]} self-built Vanadium Config assets (schema $VERSION_CODE, revision $RESOURCE_REVISION) into $(basename "$TARGET")"
