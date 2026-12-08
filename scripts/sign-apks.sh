#!/usr/bin/env bash
# Sign the browser APK with a release identity and verify the signature.
# This script never prints or copies the passphrase.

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
PINNED_DIGEST=$(json_get project.production_signing_cert_sha256)
BUILD_DEV_KEY=$(python3 - "$BUILD_RESULT" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    print("true" if json.load(handle).get("dev_key") is True else "false")
PY
)
if [[ $BUILD_DEV_KEY == true ]]; then
    [[ ${GRAPHITE_ALLOW_DEV_KEY:-0} == 1 ]] \
        || die "development-key build; set GRAPHITE_ALLOW_DEV_KEY=1 for explicit local test signing"
else
    [[ ${GRAPHITE_ALLOW_DEV_KEY:-0} != 1 ]] \
        || die "GRAPHITE_ALLOW_DEV_KEY=1 was set for a production build; refusing ambiguous signing mode"
    [[ $EXPECTED_DIGEST == "$PINNED_DIGEST" ]] \
        || die "build certificate $EXPECTED_DIGEST does not match pinned production certificate $PINNED_DIGEST"
fi

BROWSER_IN="$OUT_DIR/apks/VanadiumBrowser.apk"
[[ -f $BROWSER_IN ]] || die "expected browser APK under $OUT_DIR/apks"

BROWSER_OUT="$DIST/Graphite-${VERSION}-arm64-v8a.apk"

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

BROWSER_SHA=$(sha256_file "$BROWSER_OUT")
BROWSER_SIZE=$(stat -c '%s' "$BROWSER_OUT")
python3 - "$BUILD_RESULT" "$BROWSER_OUT" "$BROWSER_SHA" "$BROWSER_SIZE" <<'PY'
import json
import pathlib
import sys
import time

path = pathlib.Path(sys.argv[1])
state = json.loads(path.read_text(encoding="utf-8"))
state["signed_browser_file"] = sys.argv[2]
state["signed_browser_sha256"] = sys.argv[3]
state["signed_browser_size"] = int(sys.argv[4])
state["signed_at_unix"] = int(time.time())
temporary = path.with_suffix(".tmp")
temporary.write_text(json.dumps(state, indent=2) + "\n", encoding="utf-8")
temporary.replace(path)
PY

(cd "$DIST" && sha256sum "$(basename "$BROWSER_OUT")" > SHA256SUMS)
info "signed artifact:"
sha256sum "$BROWSER_OUT" | sed 's/^/    /'
