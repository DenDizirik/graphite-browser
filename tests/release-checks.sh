#!/usr/bin/env bash
# Release-verifier regression checks.
#
# These run the real verifier against a temporary copy of the final signed
# artifact and assert that production mode fails closed for missing metadata,
# tampered APKs, wrong signers, wrong hashes and incomplete source archives.
# They do not publish anything.

source "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib.sh"

BUILD_RESULT=${GRAPHITE_BUILD_RESULT:-"$RESULTS_DIR/last-build.json"}
[[ -f $BUILD_RESULT ]] || die "build result missing: $BUILD_RESULT"
VERSION=$(state_value "$BUILD_RESULT" version_name)
APK=${GRAPHITE_TEST_APK:-"$DIST_DIR/Graphite-$VERSION-arm64-v8a.apk"}
SOURCE=${GRAPHITE_TEST_SOURCE_ARCHIVE:-"$DIST_DIR/graphite-$VERSION/graphite-$VERSION-source.tar.xz"}
[[ -f $APK ]] || die "signed APK missing: $APK"
[[ -f $SOURCE ]] || die "source archive missing: $SOURCE"

find_build_tool() {
    local name=$1
    find "$CHROMIUM_DIR/third_party/android_sdk/public/build-tools" \
        -maxdepth 2 -type f -name "$name" 2>/dev/null | sort -V | tail -1
}
APKSIGNER=$(find_build_tool apksigner)
ZIPALIGN=$(find_build_tool zipalign)
[[ -x $APKSIGNER && -x $ZIPALIGN ]] || die "apksigner/zipalign not found"

JAVA_HOME="$CHROMIUM_DIR/third_party/jdk/current"
export JAVA_HOME
export PATH="$JAVA_HOME/bin:$PATH"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
DIST="$TMP/dist"
RESULTS="$TMP/results"
mkdir -p "$DIST" "$RESULTS"
cp --reflink=auto "$APK" "$DIST/Graphite-$VERSION-arm64-v8a.apk"
cp --reflink=auto "$SOURCE" "$TMP/source.tar.xz"
cp "$BUILD_RESULT" "$RESULTS/last-build.json"

run_verify() {
    GRAPHITE_DIST_DIR="$DIST" \
    GRAPHITE_RESULTS_DIR="$RESULTS" \
    GRAPHITE_SOURCE_ARCHIVE="$TMP/source.tar.xz" \
        "$ROOT/scripts/verify-release.sh" >"$TMP/verify.out" 2>"$TMP/verify.err"
}

pass=0
fail=0
expect_ok() {
    local name=$1
    if run_verify; then
        printf 'ok: %s\n' "$name"
        pass=$((pass + 1))
    else
        printf 'FAIL: %s unexpectedly failed\n' "$name" >&2
        tail -5 "$TMP/verify.err" >&2 || true
        fail=$((fail + 1))
    fi
}
expect_fail() {
    local name=$1
    if run_verify; then
        printf 'FAIL: %s unexpectedly passed\n' "$name" >&2
        fail=$((fail + 1))
    else
        printf 'ok: %s rejected\n' "$name"
        pass=$((pass + 1))
    fi
}
restore_apk() {
    cp --reflink=auto "$APK" "$DIST/Graphite-$VERSION-arm64-v8a.apk"
}
restore_state() {
    cp "$BUILD_RESULT" "$RESULTS/last-build.json"
}

expect_ok "valid release set"

mv "$RESULTS/last-build.json" "$RESULTS/last-build.json.saved"
expect_fail "missing build metadata"
mv "$RESULTS/last-build.json.saved" "$RESULTS/last-build.json"

printf '\x00' >> "$DIST/Graphite-$VERSION-arm64-v8a.apk"
expect_fail "tampered APK"
restore_apk

python3 - "$RESULTS/last-build.json" <<'PY'
import json
import sys
p = sys.argv[1]
data = json.load(open(p, encoding="utf-8"))
data["signed_browser_sha256"] = "0" * 64
json.dump(data, open(p, "w", encoding="utf-8"), indent=2)
PY
expect_fail "wrong signed-APK hash"
restore_state

cp --reflink=auto "$APK" "$TMP/dev-unsigned.apk"
"$ZIPALIGN" -p -f 4 "$TMP/dev-unsigned.apk" "$TMP/dev-aligned.apk"
"$APKSIGNER" sign \
    --ks "$ROOT/keys/dev.keystore" \
    --ks-key-alias graphite-dev \
    --ks-pass "file:$ROOT/keys/dev.pass" \
    --in "$TMP/dev-aligned.apk" \
    --out "$DIST/Graphite-$VERSION-arm64-v8a.apk"
python3 - "$RESULTS/last-build.json" "$DIST/Graphite-$VERSION-arm64-v8a.apk" <<'PY'
import hashlib
import json
import sys
p = sys.argv[1]
data = json.load(open(p, encoding="utf-8"))
data["signed_browser_sha256"] = hashlib.sha256(open(sys.argv[2], "rb").read()).hexdigest()
data["signed_browser_size"] = len(open(sys.argv[2], "rb").read())
json.dump(data, open(p, "w", encoding="utf-8"), indent=2)
PY
expect_fail "development-key APK in production mode"
restore_apk
restore_state

python3 - "$RESULTS/last-build.json" <<'PY'
import json
import sys
p = sys.argv[1]
data = json.load(open(p, encoding="utf-8"))
assets = data.get("vanadium_config", {}).get("assets", {})
if "unindexed_ruleset" not in assets:
    raise SystemExit("test fixture has no unindexed_ruleset asset")
assets["unindexed_ruleset"]["sha256"] = "0" * 64
json.dump(data, open(p, "w", encoding="utf-8"), indent=2)
PY
expect_fail "wrong bundled asset hash"
restore_state

python3 - "$RESULTS/last-build.json" <<'PY'
import json
import sys
p = sys.argv[1]
data = json.load(open(p, encoding="utf-8"))
data["vanadium_config"]["resource_revision"] = "tampered-revision"
json.dump(data, open(p, "w", encoding="utf-8"), indent=2)
PY
expect_fail "wrong Config resource revision"
restore_state

mkdir "$TMP/source-extract"
tar -C "$TMP/source-extract" -xJf "$SOURCE"
rm -f "$TMP/source-extract/README.md"
tar -C "$TMP/source-extract" -cJf "$TMP/source.tar.xz" .
expect_fail "source archive without README"
cp --reflink=auto "$SOURCE" "$TMP/source.tar.xz"

rm -rf "$TMP/source-extract"
mkdir "$TMP/source-extract"
tar -C "$TMP/source-extract" -xJf "$SOURCE"
printf 'tampered\n' >> "$TMP/source-extract/README.md"
tar -C "$TMP/source-extract" -cJf "$TMP/source.tar.xz" .
expect_fail "source archive content mismatch"
cp --reflink=auto "$SOURCE" "$TMP/source.tar.xz"

if (( fail > 0 )); then
    die "$fail release-verifier regression check(s) failed"
fi
info "$pass release-verifier regression checks passed"
