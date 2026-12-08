#!/usr/bin/env bash
# COMPARISON ONLY: fetch and verify the official Vanadium Config APK and
# extract its assets for diff review. Graphite's build no longer embeds these
# bytes; scripts/build-config.sh compiles the fixed local lists instead.
#
# The APK is pinned by SHA-256, package, versionCode and signer certificate in
# config/upstream.json. A cached copy is reused only after the same checks.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

lock_build
need python3
need sha256sum
need curl

VERSION_CODE=$(json_get vanadium_config.version_code)
VERSION_NAME=$(json_get vanadium_config.version_name)
PACKAGE=$(json_get vanadium_config.package)
URL=$(json_get vanadium_config.url)
EXPECTED_SHA256=$(json_get vanadium_config.sha256)
EXPECTED_SIZE=$(json_get vanadium_config.size)
EXPECTED_CERT=$(json_get vanadium_config.cert_sha256)

find_build_tool() {
    local name=$1
    find "$CHROMIUM_DIR/third_party/android_sdk/public/build-tools" \
        -maxdepth 2 -type f -name "$name" 2>/dev/null | sort -V | tail -1
}

APKSIGNER=$(find_build_tool apksigner)
AAPT2=$(find_build_tool aapt2)
[[ -n $APKSIGNER && -x $APKSIGNER ]] || die "apksigner not found in Chromium SDK"
[[ -n $AAPT2 && -x $AAPT2 ]] || die "aapt2 not found in Chromium SDK"

JAVA_HOME="$CHROMIUM_DIR/third_party/jdk/current"
export JAVA_HOME
export PATH="$JAVA_HOME/bin:$PATH"

CACHE_DIR="$BUILD_DIR/cache/vanadium-config"
mkdir -p "$CACHE_DIR"
CACHED_APK="$CACHE_DIR/$EXPECTED_SHA256.apk"

verify_apk() {
    local apk=$1
    [[ -f $apk ]] || return 1
    [[ $(stat -c %s "$apk") == "$EXPECTED_SIZE" ]] || return 1
    [[ $(sha256_file "$apk") == "$EXPECTED_SHA256" ]] || return 1

    local badging
    badging=$("$AAPT2" dump badging "$apk" 2>/dev/null) || return 1
    grep -q "^package: name='$PACKAGE' versionCode='$VERSION_CODE'" <<<"$badging" \
        || return 1

    local cert
    cert=$("$APKSIGNER" verify --print-certs "$apk" 2>/dev/null \
        | awk -F': ' '/certificate SHA-256 digest/{print $NF; exit}' \
        | tr 'A-F' 'a-f')
    [[ $cert == "$EXPECTED_CERT" ]] || return 1

    "$APKSIGNER" verify --verbose "$apk" 2>/dev/null \
        | grep -qE 'Verified using v3(\.1)? scheme .*: true' \
        || return 1
}

APK=""
# Comparison-only override. Production build.sh does not read this variable.
if [[ -n ${GRAPHITE_VANADIUM_CONFIG_APK:-} ]]; then
    APK=$GRAPHITE_VANADIUM_CONFIG_APK
    verify_apk "$APK" \
        || die "GRAPHITE_VANADIUM_CONFIG_APK does not match the pinned Config artifact"
elif verify_apk "$CACHED_APK"; then
    APK=$CACHED_APK
    info "using cached Vanadium Config $VERSION_CODE"
else
    info "downloading Vanadium Config $VERSION_CODE"
    DOWNLOAD="$CACHE_DIR/.download.$$.apk"
    trap 'rm -f "$DOWNLOAD"' EXIT
    curl -fsSL --proto '=https' --tlsv1.2 --max-time 300 "$URL" -o "$DOWNLOAD" \
        || die "failed to download $URL"
    verify_apk "$DOWNLOAD" \
        || die "downloaded Vanadium Config does not match the pinned artifact"
    mv "$DOWNLOAD" "$CACHED_APK"
    trap - EXIT
    APK=$CACHED_APK
fi

DEST="$BUILD_DIR/vanadium-config/$VERSION_CODE"
PARENT="$BUILD_DIR/vanadium-config"
mkdir -p "$PARENT"
TMP_DIR=$(mktemp -d "$PARENT/.extract.XXXXXXXX")
trap 'rm -rf "$TMP_DIR"' EXIT

python3 - "$APK" "$TMP_DIR" "$VERSION_CODE" "$VERSION_NAME" "$PACKAGE" \
    "$EXPECTED_SHA256" "$EXPECTED_SIZE" "$EXPECTED_CERT" "$URL" <<'PY'
import hashlib
import json
import pathlib
import re
import sys
import zipfile

(
    apk_path,
    out_dir,
    version_code,
    version_name,
    package,
    apk_sha256,
    apk_size,
    cert_sha256,
    source_url,
) = sys.argv[1:]

out_dir = pathlib.Path(out_dir)
assets = {}

def allowed(name):
    return name == "proto_config.pb2" or re.fullmatch(
        r"unindexed_ruleset(?:_[a-z0-9_]+)?", name
    )

def digest(data):
    return hashlib.sha256(data).hexdigest()

with zipfile.ZipFile(apk_path) as archive:
    infos = archive.infolist()
    selected = [info for info in infos if allowed(info.filename)]
    names = [info.filename for info in selected]
    if len(names) != len(set(names)):
        raise SystemExit("duplicate asset names in Config APK")
    if "proto_config.pb2" not in names:
        raise SystemExit("Config APK is missing proto_config.pb2")
    if "unindexed_ruleset" not in names:
        raise SystemExit("Config APK is missing unindexed_ruleset")
    for info in infos:
        if info.filename.startswith("unindexed_ruleset") and not allowed(info.filename):
            raise SystemExit(f"unexpected ruleset asset name: {info.filename}")
        if info.filename.startswith("unindexed_ruleset") and info.is_dir():
            raise SystemExit(f"ruleset asset is a directory: {info.filename}")
    for info in selected:
        if info.is_dir() or "/" in info.filename or "\\" in info.filename:
            raise SystemExit(f"unsafe asset path: {info.filename}")
        data = archive.read(info)
        (out_dir / info.filename).write_bytes(data)
        assets[info.filename] = {
            "sha256": digest(data),
            "size": len(data),
        }

manifest = {
    "package": package,
    "version_code": int(version_code),
    "version_name": version_name,
    "sha256": apk_sha256,
    "size": int(apk_size),
    "cert_sha256": cert_sha256,
    "source_url": source_url,
    "assets": dict(sorted(assets.items())),
}
(out_dir / "manifest.json").write_text(
    json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
)
PY

rm -rf "$DEST"
mv "$TMP_DIR" "$DEST"
trap - EXIT

[[ -f "$DEST/manifest.json" ]] || die "Config asset manifest missing"
[[ -f "$DEST/proto_config.pb2" ]] || die "proto_config.pb2 missing"
[[ -f "$DEST/unindexed_ruleset" ]] || die "unindexed_ruleset missing"

printf '%s\n' "$DEST"
