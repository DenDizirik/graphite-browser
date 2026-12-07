#!/usr/bin/env bash
# Verify package identity, ABI, signature, version code and content-blocker
# assets in the signed release APKs. Produces a machine-readable manifest.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

DIST="$DIST_DIR"
[[ -d $DIST ]] || die "dist directory missing; run scripts/sign-apks.sh first"

find_build_tool() {
    local name=$1
    find "$CHROMIUM_DIR/third_party/android_sdk/public/build-tools" \
        -maxdepth 2 -type f -name "$name" 2>/dev/null | sort -V | tail -1
}
APKSIGNER=$(find_build_tool apksigner)
AAPT2=$(find_build_tool aapt2)
[[ -n $APKSIGNER && -x $APKSIGNER ]] || die "apksigner not found"
[[ -n $AAPT2 && -x $AAPT2 ]] || die "aapt2 not found"

JAVA_HOME="$CHROMIUM_DIR/third_party/jdk/current"
export JAVA_HOME
export PATH="$JAVA_HOME/bin:$PATH"

BUILD_RESULT="$RESULTS_DIR/last-build.json"
if [[ -f $BUILD_RESULT ]]; then
    VERSION=$(state_value "$BUILD_RESULT" version_name)
    BROWSER="$DIST/Graphite-${VERSION}-arm64-v8a.apk"
    CONFIG="$DIST/GraphiteConfig-${VERSION}.apk"
else
    shopt -s nullglob
    BROWSERS=("$DIST"/Graphite-*-arm64-v8a.apk)
    CONFIGS=("$DIST"/GraphiteConfig-*.apk)
    [[ ${#BROWSERS[@]} == 1 && ${#CONFIGS[@]} == 1 ]] || die "expected one signed APK pair"
    BROWSER=${BROWSERS[0]}
    CONFIG=${CONFIGS[0]}
fi
[[ -f $BROWSER && -f $CONFIG ]] || die "signed browser and config APKs are required"

BROWSER_PACKAGE=$(json_get project.browser_package)
CONFIG_PACKAGE=$(json_get project.config_package)

badging() {
    "$AAPT2" dump badging "$1"
}

check_package() {
    local apk=$1 expected=$2 label=$3
    local bad actual
    bad=$(badging "$apk")
    actual=$(sed -n "s/^package: name='\([^']*\)'.*/\1/p" <<<"$bad" | head -1)
    [[ $actual == "$expected" ]] \
        || die "$label package is $actual, expected $expected"
}

check_package "$BROWSER" "$BROWSER_PACKAGE" browser
check_package "$CONFIG" "$CONFIG_PACKAGE" config

for apk in "$BROWSER" "$CONFIG"; do
    "$APKSIGNER" verify "$apk" >/dev/null || die "invalid signature: $apk"
done

BROWSER_CERT=$("$APKSIGNER" verify --print-certs "$BROWSER" | awk -F': ' '/certificate SHA-256 digest/{print $NF; exit}' | tr 'A-F' 'a-f')
CONFIG_CERT=$("$APKSIGNER" verify --print-certs "$CONFIG" | awk -F': ' '/certificate SHA-256 digest/{print $NF; exit}' | tr 'A-F' 'a-f')
[[ -n $BROWSER_CERT && $BROWSER_CERT == "$CONFIG_CERT" ]] \
    || die "browser and config APKs are not signed by the same certificate"

if [[ -f $BUILD_RESULT ]]; then
    BUILD_DIGEST=$(state_value "$BUILD_RESULT" cert_digest)
    [[ $BROWSER_CERT == "$BUILD_DIGEST" ]] \
        || die "release certificate does not match the digest baked into the build"
fi

BROWSER_BAD=$(badging "$BROWSER")
CONFIG_BAD=$(badging "$CONFIG")

mapfile -t ABI_LINES < <(grep '^native-code:' <<<"$BROWSER_BAD" || true)
[[ ${#ABI_LINES[@]} -eq 1 && ${ABI_LINES[0]} == *"arm64-v8a"* ]] \
    || die "browser APK must contain arm64-v8a only: ${ABI_LINES[*]:-none}"
if grep -qE "x86|armeabi" <<<"${ABI_LINES[0]}"; then
    die "unexpected secondary ABI in browser APK: ${ABI_LINES[0]}"
fi

BROWSER_LABEL=$(sed -n "s/^application-label:'\([^']*\)'.*/\1/p" <<<"$BROWSER_BAD" | head -1)
CONFIG_LABEL=$(sed -n "s/^application-label:'\([^']*\)'.*/\1/p" <<<"$CONFIG_BAD" | head -1)
[[ $BROWSER_LABEL == "Graphite" ]] \
    || die "browser label is '${BROWSER_LABEL:-missing}', expected 'Graphite'"
[[ $CONFIG_LABEL == "Graphite Config" ]] \
    || die "config label is '${CONFIG_LABEL:-missing}', expected 'Graphite Config'"

MIN_SDK=$(sed -n "s/^\(minSdkVersion\|sdkVersion\):'\([^']*\)'.*/\2/p" <<<"$BROWSER_BAD" | head -1)
VERSION_CODE=$(sed -n "s/^package:.*versionCode='\([^']*\)'.*/\1/p" <<<"$BROWSER_BAD" | head -1)
VERSION_NAME=$(sed -n "s/^package:.*versionName='\([^']*\)'.*/\1/p" <<<"$BROWSER_BAD" | head -1)
CONFIG_VERSION_CODE=$(sed -n "s/^package:.*versionCode='\([^']*\)'.*/\1/p" <<<"$CONFIG_BAD" | head -1)
CONFIG_VERSION_NAME=$(sed -n "s/^package:.*versionName='\([^']*\)'.*/\1/p" <<<"$CONFIG_BAD" | head -1)
[[ -n $VERSION_CODE && -n $VERSION_NAME ]] || die "cannot read browser version"
[[ -n $CONFIG_VERSION_CODE && -n $CONFIG_VERSION_NAME ]] || die "cannot read config version"
if [[ -f $BUILD_RESULT ]]; then
    [[ $VERSION_NAME == "$VERSION" && $CONFIG_VERSION_NAME == "$VERSION" &&
       $CONFIG_VERSION_CODE == "$(state_value "$BUILD_RESULT" config_version_code)" ]] \
        || die "APK versions differ from the build result"
fi

REBUILD=0
if [[ -f $BUILD_RESULT && $(state_value "$BUILD_RESULT" build_mode) == clean &&
      $(state_value "$BUILD_RESULT" dev_key) == True ]]; then
    REBUILD=1
fi

# A clean development rebuild may verify the already released version.
if [[ -f "$ROOT/data/graphite-releases.json" ]]; then
    python3 - "$ROOT/data/graphite-releases.json" "$VERSION_CODE" "$CONFIG_VERSION_CODE" "$REBUILD" <<'PY' \
        || die "versionCode is not greater than the latest recorded release"
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    releases = json.load(handle).get("releases", [])
browser_codes = [r.get("browser_version_code") for r in releases if r.get("browser_version_code")]
config_codes = [r.get("config_version_code") for r in releases if r.get("config_version_code")]
browser = int(sys.argv[2])
config = int(sys.argv[3])
rebuild = int(sys.argv[4])
if browser_codes and browser < max(browser_codes) + 1 - rebuild:
    raise SystemExit(f"browser versionCode {browser} must increase from {max(browser_codes)}")
if config_codes and config < max(config_codes) + 1 - rebuild:
    raise SystemExit(f"config versionCode {config} must increase from {max(config_codes)}")
PY
fi

# Content blocking assets live in the config APK.
CONFIG_ENTRIES=$(unzip -Z1 "$CONFIG")
grep -qxE '(assets/)?unindexed_ruleset' <<<"$CONFIG_ENTRIES" \
    || die "config APK is missing unindexed_ruleset"
grep -qxE '(assets/)?proto_config\.pb2' <<<"$CONFIG_ENTRIES" \
    || die "config APK is missing proto_config.pb2"

BROWSER_ENTRIES=$(unzip -Z1 "$BROWSER")
grep -qE '^lib/arm64-v8a/(libchrome|libmonochrome)\.so$' <<<"$BROWSER_ENTRIES" \
    || warn "expected arm64 Chromium library not found in APK (check the build target)"

MANIFEST="$DIST/release-manifest.json"
python3 - "$MANIFEST" <<PY
import hashlib
import json
import pathlib

def digest(path):
    h = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()

def size(path):
    return pathlib.Path(path).stat().st_size

browser = pathlib.Path("$BROWSER")
config = pathlib.Path("$CONFIG")
data = {
    "version_name": "$VERSION_NAME",
    "browser": {
        "file": browser.name,
        "package": "$BROWSER_PACKAGE",
        "version_code": int("$VERSION_CODE"),
        "min_sdk": int("$MIN_SDK"),
        "abi": "arm64-v8a",
        "sha256": digest(browser),
        "size": size(browser),
        "signer_sha256": "$BROWSER_CERT",
    },
    "config": {
        "file": config.name,
        "package": "$CONFIG_PACKAGE",
        "version_name": "$CONFIG_VERSION_NAME",
        "version_code": int("$CONFIG_VERSION_CODE"),
        "sha256": digest(config),
        "size": size(config),
        "signer_sha256": "$CONFIG_CERT",
        "content_blocking_assets": True,
    },
}
pathlib.Path("$MANIFEST").write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
print(json.dumps(data, indent=2))
PY

info "release verification passed"
