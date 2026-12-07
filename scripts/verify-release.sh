#!/usr/bin/env bash
# Verify package identity, ABI, signature, version code and bundled
# content-blocking assets in the signed browser APK.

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
else
    shopt -s nullglob
    BROWSERS=("$DIST"/Graphite-*-arm64-v8a.apk)
    [[ ${#BROWSERS[@]} == 1 ]] || die "expected exactly one signed browser APK"
    BROWSER=${BROWSERS[0]}
fi
[[ -f $BROWSER ]] || die "signed browser APK is required"

BROWSER_PACKAGE=$(json_get project.browser_package)

badging() {
    "$AAPT2" dump badging "$1"
}

BROWSER_BAD=$(badging "$BROWSER")
ACTUAL_PACKAGE=$(sed -n "s/^package: name='\([^']*\)'.*/\1/p" <<<"$BROWSER_BAD" | head -1)
[[ $ACTUAL_PACKAGE == "$BROWSER_PACKAGE" ]] \
    || die "browser package is $ACTUAL_PACKAGE, expected $BROWSER_PACKAGE"

"$APKSIGNER" verify "$BROWSER" >/dev/null || die "invalid signature: $BROWSER"
BROWSER_CERT=$("$APKSIGNER" verify --print-certs "$BROWSER" \
    | awk -F': ' '/certificate SHA-256 digest/{print $NF; exit}' | tr 'A-F' 'a-f')
[[ -n $BROWSER_CERT ]] || die "cannot read browser signer certificate"

if [[ -f $BUILD_RESULT ]]; then
    BUILD_DIGEST=$(state_value "$BUILD_RESULT" cert_digest)
    [[ $BROWSER_CERT == "$BUILD_DIGEST" ]] \
        || die "release certificate does not match the digest baked into the build"
fi

mapfile -t ABI_LINES < <(grep '^native-code:' <<<"$BROWSER_BAD" || true)
[[ ${#ABI_LINES[@]} -eq 1 && ${ABI_LINES[0]} == *"arm64-v8a"* ]] \
    || die "browser APK must contain arm64-v8a only: ${ABI_LINES[*]:-none}"
if grep -qE "x86|armeabi" <<<"${ABI_LINES[0]}"; then
    die "unexpected secondary ABI in browser APK: ${ABI_LINES[0]}"
fi

BROWSER_LABEL=$(sed -n "s/^application-label:'\([^']*\)'.*/\1/p" <<<"$BROWSER_BAD" | head -1)
[[ $BROWSER_LABEL == "Graphite" ]] \
    || die "browser label is '${BROWSER_LABEL:-missing}', expected 'Graphite'"

MIN_SDK=$(sed -n "s/^\(minSdkVersion\|sdkVersion\):'\([^']*\)'.*/\2/p" <<<"$BROWSER_BAD" | head -1)
VERSION_CODE=$(sed -n "s/^package:.*versionCode='\([^']*\)'.*/\1/p" <<<"$BROWSER_BAD" | head -1)
VERSION_NAME=$(sed -n "s/^package:.*versionName='\([^']*\)'.*/\1/p" <<<"$BROWSER_BAD" | head -1)
[[ -n $VERSION_CODE && -n $VERSION_NAME ]] || die "cannot read browser version"
if [[ -f $BUILD_RESULT ]]; then
    [[ $VERSION_NAME == "$VERSION" ]] \
        || die "APK version $VERSION_NAME differs from build result $VERSION"
fi

REBUILD=0
if [[ -f $BUILD_RESULT && $(state_value "$BUILD_RESULT" build_mode) == clean &&
      $(state_value "$BUILD_RESULT" dev_key) == True ]]; then
    REBUILD=1
fi

if [[ -f "$ROOT/data/graphite-releases.json" ]]; then
    python3 - "$ROOT/data/graphite-releases.json" "$VERSION_CODE" "$REBUILD" <<'PY' \
        || die "versionCode is not greater than the latest recorded release"
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    releases = json.load(handle).get("releases", [])
codes = [r.get("browser_version_code") for r in releases if r.get("browser_version_code")]
current = int(sys.argv[2])
rebuild = int(sys.argv[3])
if codes and current < max(codes) + 1 - rebuild:
    raise SystemExit(f"browser versionCode {current} must increase from {max(codes)}")
PY
fi

# The ruleset and proto config must be inside the browser APK.
BROWSER_ENTRIES=$(unzip -Z1 "$BROWSER")
grep -qxE '(assets/)?unindexed_ruleset' <<<"$BROWSER_ENTRIES" \
    || die "browser APK is missing bundled unindexed_ruleset"
grep -qxE '(assets/)?proto_config\.pb2' <<<"$BROWSER_ENTRIES" \
    || die "browser APK is missing bundled proto_config.pb2"
grep -qE '^lib/arm64-v8a/(libchrome|libmonochrome)\.so$' <<<"$BROWSER_ENTRIES" \
    || warn "expected arm64 Chromium library not found in APK"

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

browser = pathlib.Path("$BROWSER")
data = {
    "version_name": "$VERSION_NAME",
    "browser": {
        "file": browser.name,
        "package": "$BROWSER_PACKAGE",
        "version_code": int("$VERSION_CODE"),
        "min_sdk": int("$MIN_SDK"),
        "abi": "arm64-v8a",
        "sha256": digest(browser),
        "size": browser.stat().st_size,
        "signer_sha256": "$BROWSER_CERT",
        "content_blocking_assets": True,
        "bundled_config": True,
    },
}
pathlib.Path("$MANIFEST").write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
print(json.dumps(data, indent=2))
PY

info "release verification passed"
