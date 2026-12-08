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
PRODUCTION_MODE=1
if [[ ${GRAPHITE_ALLOW_DEV_KEY:-0} == 1 ]]; then
    PRODUCTION_MODE=0
fi
if (( PRODUCTION_MODE )) && [[ ! -f $BUILD_RESULT ]]; then
    die "production verification requires build metadata: $BUILD_RESULT"
fi

if [[ -f $BUILD_RESULT ]]; then
    VERSION=$(state_value "$BUILD_RESULT" version_name)
    BROWSER="$DIST/Graphite-${VERSION}-arm64-v8a.apk"
    BUILD_COMMIT=$(state_value "$BUILD_RESULT" repository_commit)
else
    shopt -s nullglob
    BROWSERS=("$DIST"/Graphite-*-arm64-v8a.apk)
    [[ ${#BROWSERS[@]} == 1 ]] || die "expected exactly one signed browser APK"
    BROWSER=${BROWSERS[0]}
    BUILD_COMMIT=$(repo_commit)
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

PINNED_DIGEST=$(json_get project.production_signing_cert_sha256)
DEV_BUILD=0
if [[ -f $BUILD_RESULT ]] && python3 - "$BUILD_RESULT" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    raise SystemExit(0 if json.load(handle).get("dev_key") is True else 1)
PY
then
    DEV_BUILD=1
fi

if (( PRODUCTION_MODE )); then
    (( DEV_BUILD == 0 )) \
        || die "this is a development-key build; set GRAPHITE_ALLOW_DEV_KEY=1 only for local test verification"
    # This check is deliberately independent of last-build.json. Missing or
    # corrupted build metadata must never turn off the production pin.
    [[ $BROWSER_CERT == "$PINNED_DIGEST" ]] \
        || die "release certificate $BROWSER_CERT does not match pinned production certificate $PINNED_DIGEST"
    if [[ -f $BUILD_RESULT ]]; then
        BUILD_DIGEST=$(state_value "$BUILD_RESULT" cert_digest)
        [[ $BROWSER_CERT == "$BUILD_DIGEST" ]] \
            || die "release certificate does not match the digest recorded by the build"
    fi
else
    (( DEV_BUILD == 1 )) \
        || die "GRAPHITE_ALLOW_DEV_KEY=1 requires a build result with dev_key=true"
fi

if [[ -f $BUILD_RESULT ]]; then
    SIGNED_SHA=$(python3 - "$BUILD_RESULT" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle).get("signed_browser_sha256") or "")
PY
)
    SIGNED_SIZE=$(python3 - "$BUILD_RESULT" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle).get("signed_browser_size") or "")
PY
)
    if [[ -n $SIGNED_SHA ]]; then
        ACTUAL_SHA=$(sha256_file "$BROWSER")
        [[ $ACTUAL_SHA == "$SIGNED_SHA" ]] \
            || die "browser APK SHA-256 $ACTUAL_SHA does not match the signed build $SIGNED_SHA"
    elif (( PRODUCTION_MODE )); then
        die "build metadata has no signed_browser_sha256; refusing to verify an unbound production APK"
    fi
    if [[ -n $SIGNED_SIZE ]]; then
        ACTUAL_SIZE=$(stat -c '%s' "$BROWSER")
        [[ $ACTUAL_SIZE == "$SIGNED_SIZE" ]] \
            || die "browser APK size $ACTUAL_SIZE does not match the signed build $SIGNED_SIZE"
    fi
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
    EXPECTED_VERSION_CODE=$(python3 - "$BUILD_RESULT" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    value = json.load(handle).get("browser_version_code")
print(value if value is not None else "")
PY
)
    if [[ -n $EXPECTED_VERSION_CODE ]]; then
        [[ $VERSION_CODE == "$EXPECTED_VERSION_CODE" ]] \
            || die "APK versionCode $VERSION_CODE differs from build result $EXPECTED_VERSION_CODE"
    fi
fi

if (( PRODUCTION_MODE == 1 )) && [[ -f "$ROOT/data/graphite-releases.json" ]]; then
    python3 - "$ROOT/data/graphite-releases.json" "$VERSION_CODE" "$BROWSER" <<'PY' \
        || die "versionCode does not satisfy the release registry"
import hashlib
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    releases = json.load(handle).get("releases", [])
codes = [r.get("browser_version_code") for r in releases if r.get("browser_version_code")]
current = int(sys.argv[2])
apk_sha = hashlib.sha256(open(sys.argv[3], "rb").read()).hexdigest()
if not codes:
    raise SystemExit(0)
latest = max(codes)
if current < latest:
    raise SystemExit(f"browser versionCode {current} is older than recorded {latest}")
if current == latest:
    matching = [
        r for r in releases
        if r.get("browser_version_code") == current
        and r.get("browser_sha256") == apk_sha
    ]
    if not matching:
        raise SystemExit(
            f"browser versionCode {current} is already recorded with different APK bytes"
        )
PY
fi

if [[ -f $BUILD_RESULT ]]; then
    python3 - "$BUILD_RESULT" "$ROOT/config/filter-lists.lock.json" "$UPSTREAM_CONFIG" <<'PY'
import hashlib
import json
import sys

state = json.load(open(sys.argv[1], encoding="utf-8"))
config = state.get("vanadium_config")
if not config:
    raise SystemExit("build metadata has no self-built Config manifest")
lock_path = sys.argv[2]
lock = json.load(open(lock_path, encoding="utf-8"))
upstream = json.load(open(sys.argv[3], encoding="utf-8"))
if config.get("resource_revision") != lock["resource_revision"]:
    raise SystemExit("build Config resource revision differs from the fixed source lock")
if config.get("version_code") != lock["config_schema_version"]:
    raise SystemExit("build Config schema version differs from the fixed source lock")
actual_lock = hashlib.sha256(open(lock_path, "rb").read()).hexdigest()
if config.get("source_lock_sha256") != actual_lock:
    raise SystemExit("build Config was compiled from a different source lock")
if len(config.get("assets", {})) != 22:
    raise SystemExit("build Config does not contain 22 assets")
if int(config["version_code"]) != int(upstream["vanadium_config"]["version_code"]):
    raise SystemExit("build Config schema version differs from config/upstream.json")
PY
fi

# The self-built ruleset and proto config must be inside the browser APK with
# exactly the hashes recorded by the build.
BROWSER_ENTRIES=$(unzip -Z1 "$BROWSER")
grep -qE '^lib/arm64-v8a/(libchrome|libmonochrome)\.so$' <<<"$BROWSER_ENTRIES" \
    || warn "expected arm64 Chromium library not found in APK"
if grep -qE '^assets/(proto_config\.pb2|unindexed_ruleset.*)$' <<<"$BROWSER_ENTRIES"; then
    die "browser APK contains duplicate content-blocking assets under assets/"
fi

if [[ -f $BUILD_RESULT ]] && python3 - "$BUILD_RESULT" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    config = json.load(handle).get("vanadium_config") or {}
raise SystemExit(0 if config.get("assets") else 1)
PY
then
    mapfile -t ASSET_FILES < <(python3 - "$BUILD_RESULT" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    config = json.load(handle)["vanadium_config"]
for name, info in sorted(config["assets"].items()):
    print(f'{name}\t{info["sha256"]}')
PY
)
    (( ${#ASSET_FILES[@]} > 0 )) || die "build metadata has no Vanadium Config assets"

    ACTUAL_ASSETS=$(grep -E '^(proto_config\.pb2|unindexed_ruleset.*)$' <<<"$BROWSER_ENTRIES" \
        | LC_ALL=C sort || true)
    EXPECTED_ASSETS=$(printf '%s\n' "${ASSET_FILES[@]}" | cut -f1 | LC_ALL=C sort)
    [[ $ACTUAL_ASSETS == "$EXPECTED_ASSETS" ]] \
        || die "browser APK content-blocking assets differ from build metadata"

    while IFS=$'\t' read -r name expected; do
        [[ -n $name && -n $expected ]] || die "invalid asset metadata"
        actual=$(unzip -p "$BROWSER" "$name" | sha256sum | cut -d' ' -f1)
        [[ $actual == "$expected" ]] \
            || die "$name SHA-256 in APK ($actual) differs from the self-built Config manifest ($expected)"
    done < <(printf '%s\n' "${ASSET_FILES[@]}")
    EXPECTED_BUNDLED_CONFIG=$(python3 - "$BUILD_RESULT" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle)["vanadium_config"]["version_code"])
PY
)
    ACTUAL_BUNDLED_CONFIG=$(unzip -p "$BROWSER" vanadium_config_version | tr -d '\r\n')
    [[ $ACTUAL_BUNDLED_CONFIG == "$EXPECTED_BUNDLED_CONFIG" ]] \
        || die "bundled Config version metadata is $ACTUAL_BUNDLED_CONFIG, expected $EXPECTED_BUNDLED_CONFIG"
    EXPECTED_REVISION=$(python3 - "$BUILD_RESULT" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle)["vanadium_config"]["resource_revision"])
PY
)
    ACTUAL_REVISION=$(unzip -p "$BROWSER" graphite_config_revision | tr -d '\r\n')
    [[ $ACTUAL_REVISION == "$EXPECTED_REVISION" ]] \
        || die "graphite_config_revision is $ACTUAL_REVISION, expected $EXPECTED_REVISION"
    info "verified ${#ASSET_FILES[@]} self-built Vanadium Config assets, schema $EXPECTED_BUNDLED_CONFIG, revision $EXPECTED_REVISION"
else
    (( PRODUCTION_MODE == 0 )) \
        || die "build metadata has no Vanadium Config asset hashes; refusing a production release"
    warn "no Vanadium Config asset metadata; using legacy presence checks (development mode only)"
    grep -qxE '(assets/)?unindexed_ruleset' <<<"$BROWSER_ENTRIES" \
        || die "browser APK is missing bundled unindexed_ruleset"
    grep -qxE '(assets/)?proto_config\.pb2' <<<"$BROWSER_ENTRIES" \
        || die "browser APK is missing bundled proto_config.pb2"
fi

MANIFEST="$DIST/release-manifest.json"
SOURCE_ARCHIVE=${GRAPHITE_SOURCE_ARCHIVE:-}
if [[ -n $SOURCE_ARCHIVE ]]; then
    [[ -f $SOURCE_ARCHIVE ]] || die "source archive missing: $SOURCE_ARCHIVE"
    SOURCE_CHECK_DIR=$(mktemp -d)
    trap 'rm -rf "$SOURCE_CHECK_DIR"' EXIT
    python3 "$ROOT/scripts/safe-extract.py" "$SOURCE_ARCHIVE" "$SOURCE_CHECK_DIR" \
        || die "source archive failed the safe-extraction check"
    for required in \
        README.md BUILDING.md \
        patches/series patches/SHA256SUMS config/upstream.json \
        config/filter-lists.lock.json config/filter-lists.sources.json \
        scripts/build.sh scripts/build-config.sh scripts/apply-patches.sh \
        scripts/update-filter-lists.sh scripts/verify-config-reproducibility.sh \
        tests/static-checks.sh tests/repository-checks.sh \
        docs/ARCHITECTURE.md docs/HARDENING.md docs/VERIFICATION.md \
        docs/COMPONENTS.md docs/SAFE-BROWSING.md docs/CONFIG-BUILD.md \
        data/graphite-releases.json data/security-updates.json \
        data/upstream-latest.json \
        SOURCE-IDENTITY.json SOURCE-OFFER.txt SOURCE-MANIFEST.json \
        LICENSES/FILTER-LISTS.md; do
        [[ -f "$SOURCE_CHECK_DIR/$required" ]] \
            || die "source archive is missing $required"
    done
    [[ ! -e "$SOURCE_CHECK_DIR/args" ]] || die "source archive contains the legacy empty args/ directory"
    [[ ! -e "$SOURCE_CHECK_DIR/graphite-patches" ]] \
        || die "source archive contains the legacy graphite-patches/ directory"
    [[ ! -e "$SOURCE_CHECK_DIR/.git" ]] || die "source archive contains repository internals"
    [[ ! -e "$SOURCE_CHECK_DIR/build" && ! -e "$SOURCE_CHECK_DIR/dist" ]] \
        || die "source archive contains build outputs"
    if find "$SOURCE_CHECK_DIR" \( -name '*.apk' -o -name 'libchrome.so' \
        -o -name '*.pyc' -o -name __pycache__ \) -print -quit | grep -q .; then
        die "source archive contains generated binaries or caches"
    fi
    (cd "$SOURCE_CHECK_DIR/patches" && sha256sum -c --quiet SHA256SUMS) \
        || die "source archive patch checksums do not match"
    python3 - "$SOURCE_CHECK_DIR" <<'PY' \
        || die "source archive fixed filter lists do not match their lock manifest"
import hashlib
import json
import pathlib
import sys

root = pathlib.Path(sys.argv[1])
lock = json.load(open(root / "config/filter-lists.lock.json", encoding="utf-8"))
for item in lock["lists"]:
    path = root / item["file"]
    if not path.is_file():
        raise SystemExit(f"missing fixed list: {item['file']}")
    data = path.read_bytes()
    if hashlib.sha256(data).hexdigest() != item["sha256"] or len(data) != item["size"]:
        raise SystemExit(f"fixed list mismatch: {item['file']}")
if len(lock["lists"]) != 21:
    raise SystemExit("fixed filter-list lock does not contain 21 lists")
PY
    SOURCE_VERIFY_ARGS=(verify "$SOURCE_CHECK_DIR")
    if [[ -d "$ROOT/.git" ]]; then
        SOURCE_VERIFY_ARGS+=(--repo "$ROOT" --commit "$BUILD_COMMIT")
    fi
    python3 "$ROOT/scripts/source-archive.py" "${SOURCE_VERIFY_ARGS[@]}" \
        || die "source archive contents do not match their Git manifest/commit"
    python3 - "$SOURCE_CHECK_DIR/SOURCE-IDENTITY.json" "$VERSION_NAME" \
        "$BUILD_COMMIT" "$BUILD_RESULT" <<'PY' \
        || die "source archive identity does not match the build"
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    identity = json.load(handle)
if identity.get("version_name") != sys.argv[2]:
    raise SystemExit(1)
if sys.argv[3] != "unknown" and identity.get("repository_commit") != sys.argv[3]:
    raise SystemExit(1)
try:
    with open(sys.argv[4], encoding="utf-8") as handle:
        state = json.load(handle)
except FileNotFoundError:
    state = {}
if state and identity.get("source_key") != state.get("source_key"):
    raise SystemExit(1)
PY
    info "verified source archive layout, patches and identity"
fi
python3 - "$MANIFEST" "$BUILD_RESULT" "$SOURCE_ARCHIVE" <<PY
import hashlib
import json
import pathlib
import sys

def digest(path):
    h = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()

browser = pathlib.Path("$BROWSER")
data = {
    "version_name": "$VERSION_NAME",
    "repository_commit": "$BUILD_COMMIT",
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
        "ruleset_content_version": int("$VERSION_CODE"),
    },
}
build_result = pathlib.Path(sys.argv[2])
if build_result.exists():
    state = json.loads(build_result.read_text(encoding="utf-8"))
    data["source_key"] = state.get("source_key")
    if state.get("repository_commit") and state["repository_commit"] != data["repository_commit"]:
        raise SystemExit(
            "build repository commit differs from the checked-out repository"
        )
    config = state.get("vanadium_config")
    if config:
        data["vanadium_config"] = config
source_archive = pathlib.Path(sys.argv[3]) if sys.argv[3] else None
if source_archive:
    data["source"] = {
        "file": source_archive.name,
        "sha256": digest(source_archive),
        "size": source_archive.stat().st_size,
    }
pathlib.Path(sys.argv[1]).write_text(
    json.dumps(data, indent=2) + "\n", encoding="utf-8"
)
print(json.dumps(data, indent=2))
PY

info "release verification passed"
