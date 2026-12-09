#!/usr/bin/env bash
# Render the signed Vanadium args.gn, build the Graphite browser APK, then
# replace its content-blocking assets with self-compiled Vanadium Config
# resources. No Config APK is built or shipped.
#
# Required environment for signing:
#   GRAPHITE_KEYSTORE       path to a PKCS#12 keystore
#   GRAPHITE_KEY_ALIAS      key alias
#   GRAPHITE_KEY_PASS_FILE  file containing the store/key passphrase
# Optional:
#   GRAPHITE_EXT_VERSION    sub-release counter 0..99 (default 0)
#   GRAPHITE_JOBS           ninja parallelism (default: 12)
#   GRAPHITE_ALLOW_DEV_KEY  must be 1 to build with the development key
#   GRAPHITE_BUILD_UNSIGNED must be 1 for an unsigned production build that is
#                            transferred to a separate signing host

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

lock_build
need python3
need gclient
need gn
need autoninja
need file
need git

PRODUCTION=1
[[ ${GRAPHITE_ALLOW_DEV_KEY:-0} == 1 ]] && PRODUCTION=0
UNSIGNED_BUILD=${GRAPHITE_BUILD_UNSIGNED:-0}
SIGNING_PENDING=0
if [[ $UNSIGNED_BUILD == 1 ]]; then
    [[ ${GRAPHITE_ALLOW_DEV_KEY:-0} != 1 ]] \
        || die "GRAPHITE_BUILD_UNSIGNED=1 cannot be combined with GRAPHITE_ALLOW_DEV_KEY=1"
    SIGNING_PENDING=1
fi

SOURCE_KEY=$(source_state key)
source_state verify
require_clean_tree "$CHROMIUM_DIR"
if [[ ${GRAPHITE_ALLOW_DEV_KEY:-0} != 1 ]]; then
    if repo_is_git; then
        require_clean_tree "$ROOT"
    else
        # A verified source archive intentionally has no top-level .git.
        # It carries SOURCE-IDENTITY.json, which binds the build to the commit.
        [[ -f "$ROOT/SOURCE-IDENTITY.json" ]] \
            || die "production builds require a git checkout or SOURCE-IDENTITY.json"
        [[ -n $(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("repository_commit",""))' "$ROOT/SOURCE-IDENTITY.json") ]] \
            || die "SOURCE-IDENTITY.json has no repository_commit"
    fi
fi
REPO_COMMIT=$(repo_commit)
if repo_is_git; then
    REPO_DIRTY=$(git -C "$ROOT" status --porcelain --ignore-submodules=all | wc -l)
else
    REPO_DIRTY=0
fi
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

# The Android package versionCode is intentionally not the Vanadium Config
# versionCode. It remains the monotonic package identity and the content
# version of the bundled ruleset; Vanadium Config version/SHA-256 are recorded
# separately in build metadata.
EXPECTED_VERSION_CODE=$(python3 "$CHROMIUM_DIR/build/util/android_chrome_version.py" \
    --version-name "$VERSION_NAME" --arch arm64 \
    | awk -F= '$1 == "CHROME_HIGH_VERSION_CODE" {print $2}')
[[ $EXPECTED_VERSION_CODE =~ ^[0-9]+$ ]] \
    || die "cannot compute browser versionCode for $VERSION_NAME"

# A production build must advance the Android versionCode. Development builds
# are allowed to reuse a version for local verification only.
if [[ ${GRAPHITE_ALLOW_DEV_KEY:-0} != 1 && -f "$ROOT/data/graphite-releases.json" ]]; then
    LATEST_VERSION_CODE=$(python3 - "$ROOT/data/graphite-releases.json" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    releases = json.load(handle).get("releases", [])
codes = [
    int(release["browser_version_code"])
    for release in releases
    if release.get("browser_version_code") is not None
]
print(max(codes) if codes else 0)
PY
)
    if (( EXPECTED_VERSION_CODE <= LATEST_VERSION_CODE )); then
        die "browser versionCode $EXPECTED_VERSION_CODE does not increase from $LATEST_VERSION_CODE; bump GRAPHITE_EXT_VERSION (0..99)"
    fi
fi

CERT_DIGEST=""
if (( UNSIGNED_BUILD )); then
    info "unsigned build requested; no signing key is read on this host"
else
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

    PINNED_CERT_DIGEST=$(json_get project.production_signing_cert_sha256)
    if [[ ${GRAPHITE_ALLOW_DEV_KEY:-0} != 1 && $CERT_DIGEST != "$PINNED_CERT_DIGEST" ]]; then
        die "signing certificate $CERT_DIGEST does not match pinned production certificate $PINNED_CERT_DIGEST"
    fi
fi

BROWSER_PACKAGE=$(json_get project.browser_package)
WEBVIEW_PACKAGE=$(json_get project.webview_package)

[[ -z ${GRAPHITE_EXTRA_GN_ARGS:-} ]] \
    || die "review configuration changes against the signed Vanadium args.gn"

mkdir -p "$OUT_DIR" "$RESULTS_DIR"
ARGS_FILE="$OUT_DIR/args.gn"

info "compiling self-built Vanadium Config assets"
CONFIG_REVISION=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["resource_revision"])' "$ROOT/config/filter-lists.lock.json")
if (( PRODUCTION )); then
    # Production releases must be generated from the fixed lists into a fresh
    # directory. Do not allow cached assets or caller-supplied tools to enter
    # the release provenance.
    [[ -z ${GRAPHITE_CONFIG_ASSETS_DIR:-} ]] \
        || die "production builds must generate Config assets; unset GRAPHITE_CONFIG_ASSETS_DIR"
    for override in GRAPHITE_RULESET_CONVERTER GRAPHITE_CONFIG_GENERATOR GRAPHITE_PROTOC; do
        [[ -z ${!override:-} ]] \
            || die "production builds must use pinned Config tools; unset $override"
    done
    CONFIG_ASSETS_DIR=$(mktemp -d "$BUILD_DIR/graphite-config-prod.XXXXXXXX")
    "$ROOT/scripts/build-config.sh" --output-dir "$CONFIG_ASSETS_DIR"
else
    CONFIG_ASSETS_DIR=${GRAPHITE_CONFIG_ASSETS_DIR:-"$BUILD_DIR/graphite-config/$CONFIG_REVISION"}
    if [[ ${GRAPHITE_REBUILD_CONFIG:-0} == 1 || ! -f "$CONFIG_ASSETS_DIR/manifest.json" ]]; then
        "$ROOT/scripts/build-config.sh" --output-dir "$CONFIG_ASSETS_DIR"
    fi
fi
CONFIG_MANIFEST="$CONFIG_ASSETS_DIR/manifest.json"
[[ -f $CONFIG_MANIFEST ]] || die "self-built Config asset manifest missing"
python3 "$ROOT/scripts/verify-config-manifest.py" "$CONFIG_MANIFEST" \
    --lock "$ROOT/config/filter-lists.lock.json" --dir "$CONFIG_ASSETS_DIR"

# A production version must identify exactly one set of Config bytes. A
# deliberate Config change requires a new Android versionCode.
if [[ ${GRAPHITE_ALLOW_DEV_KEY:-0} != 1 && -f "$RESULTS_DIR/last-build.json" ]]; then
    python3 - "$RESULTS_DIR/last-build.json" "$CONFIG_MANIFEST" "$VERSION_NAME" \
        "$SOURCE_KEY" <<'PY'
import json
import sys

previous = json.load(open(sys.argv[1], encoding="utf-8"))
config = json.load(open(sys.argv[2], encoding="utf-8"))
if previous.get("version_name") == sys.argv[3]:
    previous_config = previous.get("vanadium_config") or {}
    if (
        previous_config.get("resource_revision") != config.get("resource_revision")
        or previous_config.get("source_lock_sha256") != config.get("source_lock_sha256")
    ):
        raise SystemExit(
            "same Graphite version has different Config resources; "
            "bump GRAPHITE_EXT_VERSION"
        )
    if previous.get("source_key") and previous["source_key"] != sys.argv[4]:
        raise SystemExit(
            "same Graphite version has different source state; "
            "bump GRAPHITE_EXT_VERSION"
        )
PY
fi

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
    "$EXT_VERSION" "$USE_SISO" <<'PYTHON'
import json
from pathlib import Path
import re
import sys

source, output = map(Path, sys.argv[1:3])
# config_apk_* stay at the upstream Vanadium values. No Config APK is built;
# the values are retained for schema/version compatibility in the single-APK
# layout.
keys = (
    "chrome_public_manifest_package",
    "system_webview_package_name",
    "ext_version_increment",
)
args = source.read_text()
for key, value in zip(keys, sys.argv[3:6], strict=True):
    args, count = re.subn(
        rf"(?m)^{key}[ \t]*=.*$", lambda _: f"{key} = {json.dumps(value)}", args
    )
    if count != 1:
        sys.exit(f"expected exactly one upstream assignment of {key}")
args, count = re.subn(r"(?m)^use_siso[ \t]*=.*$", f"use_siso = {sys.argv[6]}", args)
if count != 1:
    sys.exit("expected exactly one upstream assignment of use_siso")
if not output.exists() or output.read_text() != args:
    temporary = output.with_suffix(".tmp")
    temporary.write_text(args)
    temporary.replace(output)
PYTHON

info "version $VERSION_NAME, browser versionCode $EXPECTED_VERSION_CODE"
info "browser package $BROWSER_PACKAGE"
info "Vanadium Config schema $(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version_code"])' "$CONFIG_MANIFEST") / resource revision $CONFIG_REVISION"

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
info "building vanadium_browser_apk with $JOBS jobs ($MODE)"
# Keep the command status across tee, including GN failures.
if gn gen "$OUT_DIR"; then
    autoninja -C "$OUT_DIR" -j "$JOBS" vanadium_browser_apk ruleset_converter protoc \
        2>&1 | tee "$OUT_DIR/graphite-build.log" || STATUS=$?
else
    STATUS=$?
fi
ELAPSED=$((SECONDS - BUILD_START))
printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$START" "$(json_get vanadium.tag)" \
    "$MODE" "$JOBS" "$ELAPSED" "$STATUS" >> "$BUILD_DIR/state/build-times.tsv"
LOG_DIR="$RESULTS_DIR/build-logs"
mkdir -p "$LOG_DIR"
if [[ -f "$OUT_DIR/graphite-build.log" ]]; then
    cp "$OUT_DIR/graphite-build.log" "$LOG_DIR/${START//[:]/}-$MODE.log"
fi
info "$MODE build finished in ${ELAPSED}s (exit $STATUS)"
(( STATUS == 0 )) || exit "$STATUS"
[[ $(source_state key) == "$SOURCE_KEY" ]] || die "pin or patch series changed during compilation"
source_state verify

# The self-built rulesets must be structurally readable by the RulesetIndexer
# revision in this build. The converter uses the same unindexed-ruleset reader.
RULESET_CONVERTER=""
for candidate in "$OUT_DIR/clang_x64/ruleset_converter" "$OUT_DIR/ruleset_converter"; do
    if [[ -x $candidate ]] && file "$candidate" | grep -q 'x86-64'; then
        RULESET_CONVERTER=$candidate
        break
    fi
done
[[ -n $RULESET_CONVERTER ]] || die "host ruleset_converter not found"
VALIDATION_DIR=$(mktemp -d "$OUT_DIR/ruleset-validation.XXXXXXXX")
mapfile -t RULESETS < <(python3 - "$CONFIG_MANIFEST" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    assets = json.load(handle)["assets"]
for name in sorted(assets):
    if name.startswith("unindexed_ruleset"):
        print(name)
PY
)
[[ ${#RULESETS[@]} -gt 0 ]] || die "no self-built rulesets to validate"
info "validating ${#RULESETS[@]} self-built rulesets with the current reader"
for name in "${RULESETS[@]}"; do
    if ! "$RULESET_CONVERTER" \
        --input_format=unindexed-ruleset \
        --input_files="$CONFIG_ASSETS_DIR/$name" \
        --output_format=proto \
        --output_file="$VALIDATION_DIR/$name.pb" \
        >"$VALIDATION_DIR/$name.log" 2>&1; then
        cat "$VALIDATION_DIR/$name.log" >&2
        rm -rf "$VALIDATION_DIR"
        die "self-built ruleset is incompatible with this Chromium revision: $name"
    fi
done
rm -rf "$VALIDATION_DIR"

PROTOC=""
for candidate in "$OUT_DIR/clang_x64/protoc" "$OUT_DIR/protoc"; do
    if [[ -x $candidate ]] && file "$candidate" | grep -q 'x86-64'; then
        PROTOC=$candidate
        break
    fi
done
[[ -n $PROTOC ]] || die "host protoc not found"
"$PROTOC" \
    --decode=app.vanadium.config.proto.Configs \
    --proto_path="$CHROMIUM_DIR/vanadium/android_config/proto" \
    "$CHROMIUM_DIR/vanadium/android_config/proto/config.proto" \
    < "$CONFIG_ASSETS_DIR/proto_config.pb2" >/dev/null \
    || die "self-built proto_config.pb2 is incompatible with the current schema"
info "validated self-built proto_config.pb2 against the current schema"

info "injecting self-built Vanadium Config assets"
"$ROOT/scripts/inject-vanadium-config.sh" \
    "$OUT_DIR/apks/VanadiumBrowser.apk" "$CONFIG_ASSETS_DIR"

find_build_tool() {
    local name=$1
    find "$CHROMIUM_DIR/third_party/android_sdk/public/build-tools" \
        -maxdepth 2 -type f -name "$name" 2>/dev/null | sort -V | tail -1
}
AAPT2=$(find_build_tool aapt2)
[[ -n $AAPT2 && -x $AAPT2 ]] || die "aapt2 not found in Chromium SDK"
BROWSER_VERSION_CODE=$(
    "$AAPT2" dump badging "$OUT_DIR/apks/VanadiumBrowser.apk" 2>/dev/null \
        | sed -n "s/^package:.*versionCode='\([^']*\)'.*/\1/p" | head -1
)
[[ $BROWSER_VERSION_CODE == "$EXPECTED_VERSION_CODE" ]] \
    || die "built APK versionCode is $BROWSER_VERSION_CODE, expected $EXPECTED_VERSION_CODE"

python3 - "$RESULTS_DIR/last-build.json" "$CONFIG_MANIFEST" \
    "$BROWSER_VERSION_CODE" "$EXPECTED_VERSION_CODE" <<PY
import json
import pathlib
import sys
import time

output = pathlib.Path(sys.argv[1])
config = json.load(open(sys.argv[2], encoding="utf-8"))
temporary = output.with_suffix(".tmp")
temporary.write_text(json.dumps({
    "version_name": "$VERSION_NAME",
    "browser_version_code": int(sys.argv[3]),
    "expected_browser_version_code": int(sys.argv[4]),
    "cert_digest": "$CERT_DIGEST",
    "dev_key": bool(int("${GRAPHITE_ALLOW_DEV_KEY:-0}")),
    "signing_pending": bool(int("$SIGNING_PENDING")),
    "browser_package": "$BROWSER_PACKAGE",
    "repository_commit": "$REPO_COMMIT",
    "repository_dirty": bool($REPO_DIRTY),
    "out_dir": "$OUT_DIR",
    "source_key": "$SOURCE_KEY",
    "build_mode": "$MODE",
    "elapsed_seconds": $ELAPSED,
    "built_at_unix": int(time.time()),
    "vanadium_config": config,
}, indent=2) + "\n", encoding="utf-8")
temporary.replace(output)
PY

if (( SIGNING_PENDING )); then
    info "unsigned build finished; transfer the APK/state to the signing host"
else
    info "build finished; APKs are under $OUT_DIR/apks"
fi
