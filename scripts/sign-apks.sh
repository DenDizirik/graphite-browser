#!/usr/bin/env bash
# Sign the browser and config APKs with a release identity and verify the
# signatures. This script never prints or copies the passphrase.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
lock_build

BUILD_RESULT="$RESULTS_DIR/last-build.json"
[[ -f $BUILD_RESULT ]] || die "no completed build found"
source_state verify
[[ $(state_value "$BUILD_RESULT" source_key) == "$(source_state key)" &&
   $(state_value "$BUILD_RESULT" out_dir) == "$OUT_DIR" ]] \
    || die "build result does not match the current sources and output directory"
KEYSTORE=${GRAPHITE_KEYSTORE:-}
KEY_ALIAS=${GRAPHITE_KEY_ALIAS:-}
KEY_PASS_FILE=${GRAPHITE_KEY_PASS_FILE:-}
[[ -n $KEYSTORE && -f $KEYSTORE ]] || die "GRAPHITE_KEYSTORE is not set"
[[ -n $KEY_ALIAS ]] || die "GRAPHITE_KEY_ALIAS is not set"
[[ -n $KEY_PASS_FILE && -f $KEY_PASS_FILE ]] || die "GRAPHITE_KEY_PASS_FILE is not set"

find_build_tool() {
    local name=$1
    find "$CHROMIUM_DIR/third_party/android_sdk/public/build-tools" \
        -maxdepth 2 -type f -name "$name" 2>/dev/null | sort -V | tail -1
}

APKSIGNER=$(find_build_tool apksigner)
ZIPALIGN=$(find_build_tool zipalign)
[[ -n $APKSIGNER && -x $APKSIGNER ]] || die "apksigner not found in Chromium SDK"
[[ -n $ZIPALIGN && -x $ZIPALIGN ]] || die "zipalign not found in Chromium SDK"

JAVA_HOME="$CHROMIUM_DIR/third_party/jdk/current"
export JAVA_HOME
export PATH="$JAVA_HOME/bin:$PATH"

DIST="$DIST_DIR"
mkdir -p "$DIST"

VERSION=$(state_value "$BUILD_RESULT" version_name)
EXPECTED_DIGEST=$(state_value "$BUILD_RESULT" cert_digest)

BROWSER_IN="$OUT_DIR/apks/VanadiumBrowser.apk"
CONFIG_IN="$OUT_DIR/apks/VanadiumConfig.apk"
[[ -f $BROWSER_IN && -f $CONFIG_IN ]] || die "expected browser and config APKs under $OUT_DIR/apks"

BROWSER_OUT="$DIST/Graphite-${VERSION}-arm64-v8a.apk"
CONFIG_OUT="$DIST/GraphiteConfig-${VERSION}.apk"

sign_one() {
    local input=$1 output=$2 aligned=$3
    "$ZIPALIGN" -p -f 4 "$input" "$aligned"
    "$APKSIGNER" sign \
        --ks "$KEYSTORE" \
        --ks-key-alias "$KEY_ALIAS" \
        --ks-pass "file:$KEY_PASS_FILE" \
        --in "$aligned" \
        --out "$output"
    "$APKSIGNER" verify --verbose "$output" >/dev/null \
        || die "signature verification failed for $output"
    local digest
    digest=$("$APKSIGNER" verify --print-certs "$output" \
        | awk -F': ' '/certificate SHA-256 digest/{print $NF; exit}' | tr 'A-F' 'a-f')
    [[ $digest == "$EXPECTED_DIGEST" ]] \
        || die "certificate digest mismatch for $output ($digest != $EXPECTED_DIGEST)"
    rm -f "$aligned"
}

TMP="$DIST/.align-$$"
sign_one "$BROWSER_IN" "$BROWSER_OUT" "$TMP-browser.apk"
sign_one "$CONFIG_IN" "$CONFIG_OUT" "$TMP-config.apk"

(cd "$DIST" && sha256sum "$(basename "$BROWSER_OUT")" "$(basename "$CONFIG_OUT")" > SHA256SUMS)
info "signed artifacts:"
sha256sum "$BROWSER_OUT" "$CONFIG_OUT" | sed 's/^/    /'
