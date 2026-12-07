#!/usr/bin/env bash
# Render the signed Vanadium args.gn and build the Graphite browser and config APKs.
#
# Required environment for signing:
#   GRAPHITE_KEYSTORE       path to a PKCS#12 keystore
#   GRAPHITE_KEY_ALIAS      key alias
#   GRAPHITE_KEY_PASS_FILE  file containing the store/key passphrase
# Optional:
#   GRAPHITE_EXT_VERSION    sub-release counter 0..99 (default 0)
#   GRAPHITE_JOBS           ninja parallelism (default: 12)
#   GRAPHITE_ALLOW_DEV_KEY  must be 1 to build with the development key

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

lock_build
need python3
need gclient
need gn
need autoninja

SOURCE_KEY=$(source_state key)
source_state verify
require_clean_tree "$CHROMIUM_DIR"
"$ROOT/scripts/verify-upstream.sh"

[[ -f "$CHROMIUM_DIR/chrome/VERSION" ]] || die "Chromium VERSION file missing"
get_version_part() {
    awk -F= -v key="$1" '$1 == key {print $2}' "$CHROMIUM_DIR/chrome/VERSION"
}
MAJOR=$(get_version_part MAJOR)
MINOR=$(get_version_part MINOR)
BUILD=$(get_version_part BUILD)
PATCH=$(get_version_part PATCH)
[[ -n $MAJOR && -n $MINOR && -n $BUILD && -n $PATCH ]] || die "cannot parse Chromium version"

EXT_VERSION=${GRAPHITE_EXT_VERSION:-0}
[[ $EXT_VERSION =~ ^[0-9]+$ ]] || die "GRAPHITE_EXT_VERSION must be an integer"
[[ ${#EXT_VERSION} -le 2 ]] || die "GRAPHITE_EXT_VERSION must be 0..99 to keep versionCode ordering safe"

EXT_VERSION=$((10#$EXT_VERSION))

USE_SISO=${GRAPHITE_USE_SISO:-false}
case "$USE_SISO" in
    true|false) ;;
    *) die "GRAPHITE_USE_SISO must be true or false" ;;
esac

VERSION_NAME="$MAJOR.$MINOR.$BUILD.$PATCH.$EXT_VERSION"
CONFIG_VERSION_CODE=$(( (BUILD * 1000 + PATCH) * 100 + EXT_VERSION ))
CONFIG_VERSION_NAME="$VERSION_NAME"

KEYSTORE=${GRAPHITE_KEYSTORE:-}
KEY_ALIAS=${GRAPHITE_KEY_ALIAS:-}
KEY_PASS_FILE=${GRAPHITE_KEY_PASS_FILE:-}
[[ -n $KEYSTORE && -f $KEYSTORE ]] || die "GRAPHITE_KEYSTORE is not set or does not exist"
[[ -n $KEY_ALIAS ]] || die "GRAPHITE_KEY_ALIAS is not set"
[[ -n $KEY_PASS_FILE && -f $KEY_PASS_FILE ]] || die "GRAPHITE_KEY_PASS_FILE is not set or does not exist"

if [[ ${GRAPHITE_ALLOW_DEV_KEY:-0} != 1 && $KEYSTORE == "$ROOT"/keys/dev.keystore ]]; then
    die "refusing to build with the development key; set GRAPHITE_ALLOW_DEV_KEY=1 for a non-release build"
fi

KEYTOOL=""
for candidate in "$CHROMIUM_DIR/third_party/jdk/current/bin/keytool"; do
    if [[ -x $candidate ]]; then
        KEYTOOL=$candidate
        break
    fi
done
if [[ -z $KEYTOOL ]]; then
    KEYTOOL=$(command -v keytool || true)
fi
[[ -n $KEYTOOL ]] || die "keytool not found"

CERT_DIGEST=$(
    "$KEYTOOL" -exportcert \
        -keystore "$KEYSTORE" \
        -alias "$KEY_ALIAS" \
        -storepass:file "$KEY_PASS_FILE" 2>/dev/null \
        | sha256sum | cut -d' ' -f1
)
[[ ${#CERT_DIGEST} -eq 64 ]] || die "failed to compute signing certificate digest"

BROWSER_PACKAGE=$(json_get project.browser_package)
CONFIG_PACKAGE=$(json_get project.config_package)
WEBVIEW_PACKAGE=$(json_get project.webview_package)

[[ -z ${GRAPHITE_EXTRA_GN_ARGS:-} ]] \
    || die "review configuration changes against the signed Vanadium args.gn"

mkdir -p "$OUT_DIR" "$RESULTS_DIR"
ARGS_FILE="$OUT_DIR/args.gn"

# A different bundled compiler can keep the same executable path. Preserve
# the previous output separately if its compiler or JDK identity changed.
TOOLCHAIN=$(toolchain_identity)
if [[ -f $OUT_DIR/.graphite-toolchain && $(<"$OUT_DIR/.graphite-toolchain") != "$TOOLCHAIN" ]]; then
    SAVED_OUT=$(mktemp -d "$OUT_DIR.incompatible.XXXXXXXX")
    mv "$OUT_DIR" "$SAVED_OUT/"
    mkdir "$OUT_DIR"
    info "bundled toolchain changed; previous outputs are in $SAVED_OUT"
fi
printf '%s\n' "$TOOLCHAIN" > "$OUT_DIR/.graphite-toolchain"

python3 - "$VANADIUM_DIR/args.gn" "$ARGS_FILE" "$BROWSER_PACKAGE" "$WEBVIEW_PACKAGE" \
    "$CONFIG_PACKAGE" "$CERT_DIGEST" "$CONFIG_VERSION_NAME" "$CONFIG_VERSION_CODE" \
    "$EXT_VERSION" "$USE_SISO" <<'PYTHON'
import json
from pathlib import Path
import re
import sys

source, output = map(Path, sys.argv[1:3])
keys = (
    "chrome_public_manifest_package",
    "system_webview_package_name",
    "config_apk_package",
    "config_apk_certdigest",
    "config_apk_version_name",
    "config_apk_version_code",
    "ext_version_increment",
)
args = source.read_text()
for key, value in zip(keys, sys.argv[3:10], strict=True):
    args, count = re.subn(
        rf"(?m)^{key}[ \t]*=.*$", lambda _: f"{key} = {json.dumps(value)}", args
    )
    if count != 1:
        sys.exit(f"expected exactly one upstream assignment of {key}")
args, count = re.subn(r"(?m)^use_siso[ \t]*=.*$", f"use_siso = {sys.argv[10]}", args)
if count != 1:
    sys.exit("expected exactly one upstream assignment of use_siso")
if not output.exists() or output.read_text() != args:
    temporary = output.with_suffix(".tmp")
    temporary.write_text(args)
    temporary.replace(output)
PYTHON

info "version $VERSION_NAME, config version code $CONFIG_VERSION_CODE"
info "browser package $BROWSER_PACKAGE"

cd "$CHROMIUM_DIR"
JOBS=${GRAPHITE_JOBS:-12}
[[ $JOBS =~ ^[1-9][0-9]*$ ]] || die "build jobs must be a positive integer"
MODE=incremental
if [[ ! -s $OUT_DIR/.ninja_log && ! -s $OUT_DIR/.siso_deps ]]; then
    MODE=clean
fi
rm -f "$RESULTS_DIR/last-build.json"
START=$(date -u +%FT%TZ)
BUILD_START=$SECONDS
STATUS=0
info "building vanadium_browser_apk vanadium_config_apk with $JOBS jobs ($MODE)"
# Keep the command status across tee, including GN failures.
if gn gen "$OUT_DIR"; then
    autoninja -C "$OUT_DIR" -j "$JOBS" vanadium_browser_apk vanadium_config_apk \
        2>&1 | tee "$OUT_DIR/graphite-build.log" || STATUS=$?
else
    STATUS=$?
fi
ELAPSED=$((SECONDS - BUILD_START))
printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$START" "$(json_get vanadium.tag)" \
    "$MODE" "$JOBS" "$ELAPSED" "$STATUS" >> "$BUILD_DIR/state/build-times.tsv"
info "$MODE build finished in ${ELAPSED}s (exit $STATUS)"
(( STATUS == 0 )) || exit "$STATUS"
[[ $(source_state key) == "$SOURCE_KEY" ]] || die "pin or patch series changed during compilation"
source_state verify

python3 - "$RESULTS_DIR/last-build.json" <<PY
import json
import pathlib
import sys
import time

output = pathlib.Path(sys.argv[1])
temporary = output.with_suffix(".tmp")
temporary.write_text(json.dumps({
    "version_name": "$VERSION_NAME",
    "config_version_code": $CONFIG_VERSION_CODE,
    "cert_digest": "$CERT_DIGEST",
    "dev_key": bool(int("${GRAPHITE_ALLOW_DEV_KEY:-0}")),
    "browser_package": "$BROWSER_PACKAGE",
    "config_package": "$CONFIG_PACKAGE",
    "out_dir": "$OUT_DIR",
    "source_key": "$SOURCE_KEY",
    "build_mode": "$MODE",
    "elapsed_seconds": $ELAPSED,
    "built_at_unix": int(time.time()),
}, indent=2) + "\n", encoding="utf-8")
temporary.replace(output)
PY

info "build finished; APKs are under $OUT_DIR/apks"
