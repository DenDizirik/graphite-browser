#!/usr/bin/env bash
# Phase 2 baseline: build the pinned Vanadium tree with its original package
# identities and GN configuration, changing only the config-APK certificate
# digest to match the locally generated development key.
#
# This artifact is for validation only. It is not an Graphite release.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
lock_build

need python3
need gn
need autoninja

STATE_FILE="$BUILD_DIR/state/patches.json"
[[ -f $STATE_FILE ]] || die "Vanadium patches are not applied; run scripts/fetch-upstream.sh first"
LAYER=$(python3 - "$STATE_FILE" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle).get("layer", ""))
PY
)
[[ $LAYER == vanadium || $LAYER == graphite ]] \
    || die "unexpected patch layer: $LAYER"

KEYSTORE=${GRAPHITE_KEYSTORE:-}
KEY_ALIAS=${GRAPHITE_KEY_ALIAS:-}
KEY_PASS_FILE=${GRAPHITE_KEY_PASS_FILE:-}
[[ -n $KEYSTORE && -f $KEYSTORE ]] || die "GRAPHITE_KEYSTORE is not set"
[[ -n $KEY_ALIAS ]] || die "GRAPHITE_KEY_ALIAS is not set"
[[ -n $KEY_PASS_FILE && -f $KEY_PASS_FILE ]] || die "GRAPHITE_KEY_PASS_FILE is not set"

KEYTOOL="$CHROMIUM_DIR/third_party/jdk/current/bin/keytool"
[[ -x $KEYTOOL ]] || KEYTOOL=$(command -v keytool || true)
[[ -n $KEYTOOL ]] || die "keytool not found"

CERT_DIGEST=$(
    "$KEYTOOL" -exportcert \
        -keystore "$KEYSTORE" \
        -alias "$KEY_ALIAS" \
        -storepass:file "$KEY_PASS_FILE" 2>/dev/null \
        | sha256sum | cut -d' ' -f1
)
[[ ${#CERT_DIGEST} -eq 64 ]] || die "failed to compute certificate digest"

mkdir -p "$OUT_DIR"
ARGS_FILE="$OUT_DIR/args.gn"
cp "$VANADIUM_DIR/args.gn" "$OUT_DIR/args.baseline.gn"

python3 - "$VANADIUM_DIR/args.gn" "$ARGS_FILE" "$CERT_DIGEST" <<'PY'
import pathlib
import re
import sys

text = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
text, count = re.subn(
    r'^config_apk_certdigest\s*=\s*"[0-9a-f]*"$',
    f'config_apk_certdigest = "{sys.argv[3]}"',
    text,
    flags=re.MULTILINE,
)
if count != 1:
    raise SystemExit("expected exactly one config_apk_certdigest assignment")
pathlib.Path(sys.argv[2]).write_text(text, encoding="utf-8")
PY

cd "$CHROMIUM_DIR"
gn gen "$OUT_DIR"
JOBS=${GRAPHITE_JOBS:-4}
info "baseline build with $JOBS jobs (upstream package IDs)"
autoninja -C "$OUT_DIR" -j "$JOBS" \
    vanadium_browser_apk \
    vanadium_config_apk \
    2>&1 | tee "$OUT_DIR/graphite-baseline-build.log"

info "baseline APKs: $OUT_DIR/apks"
