#!/usr/bin/env bash
# Verify a published GitHub release directory using only public artifacts.
# This is intentionally separate from the build-time verifier: it does not
# require the production keystore or a local build result.
#
# Usage: scripts/verify-published-release.sh <release-dir> [expected-tag]

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

DIR=${1:-}
TAG=${2:-}
[[ -n $DIR && -d $DIR ]] || die "usage: $0 <release-dir> [expected-tag]"
need python3
need sha256sum
need unzip

find_tool() {
    local name=$1
    if command -v "$name" >/dev/null 2>&1; then
        command -v "$name" | head -n 1
        return
    fi
    local root
    for root in "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}" /usr/local/lib/android/sdk /opt/android-sdk; do
        [[ -n $root && -d $root ]] || continue
        find "$root/build-tools" -maxdepth 2 -type f -name "$name" -perm -111 2>/dev/null | sort -V | tail -1
    done
}

APKSIGNER=$(find_tool apksigner | head -n 1)
AAPT2=$(find_tool aapt2 | head -n 1)
[[ -n $APKSIGNER && -x $APKSIGNER ]] || die "apksigner not found or not executable: ${APKSIGNER:-missing}"
[[ -n $AAPT2 && -x $AAPT2 ]] || die "aapt2 not found or not executable: ${AAPT2:-missing}"

MANIFEST="$DIR/release-manifest.json"
mapfile -t APKS < <(find "$DIR" -maxdepth 1 -name 'Graphite-*-arm64-v8a.apk' -print)
[[ ${#APKS[@]} -eq 1 ]] || die "expected exactly one arm64-v8a APK, found ${#APKS[@]}"
APK=${APKS[0]}
SOURCE=$(find "$DIR" -maxdepth 1 -name '*-source.tar.xz' -print -quit)

# A full release publishes the APK, source archive, manifest, release notes and
# SHA256SUMS together. A partial set must fail closed; the metadata-only path is
# only for releases that carry none of the full-release sidecars.
if [[ -f $MANIFEST || -n $SOURCE || -f $DIR/SHA256SUMS ]]; then
    [[ -f $MANIFEST && -n $SOURCE && -f $DIR/SHA256SUMS ]] \
        || die "release set is incomplete: manifest, source archive and SHA256SUMS must be published together"
fi

if [[ ! -f $MANIFEST && -z $SOURCE && ! -f $DIR/SHA256SUMS ]]; then
    [[ -n $TAG ]] || die "APK-only release verification requires expected tag"
    META_DIR=$(mktemp -d)
    trap 'rm -rf "$META_DIR"' EXIT
    META_FILE="$META_DIR/release-metadata.json"
    BODY=""
    for candidate in "$DIR/RELEASE-NOTES.md" "$DIR/release-body.md"; do
        if [[ -s $candidate ]]; then BODY=$candidate; break; fi
    done
    [[ -n $BODY ]] || die "APK-only release requires release notes with GRAPHITE-RELEASE-METADATA"
    python3 - "$BODY" "$META_FILE" <<'PY'
import json, pathlib, re, sys
text = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
match = re.search(r"<!--\s*GRAPHITE-RELEASE-METADATA\s*(\{.*?\})\s*-->", text, re.S)
if not match:
    raise SystemExit("release metadata block is missing or malformed")
data = json.loads(match.group(1))
pathlib.Path(sys.argv[2]).write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
print("release metadata block parsed")
PY
    TAG_COMMIT=$(git -C "$ROOT" rev-parse -q --verify "refs/tags/$TAG^{commit}" 2>/dev/null || true)
    if [[ -z $TAG_COMMIT ]]; then
        ORIGIN=$(git -C "$ROOT" remote get-url origin 2>/dev/null || true)
        [[ -n $ORIGIN ]] || die "tag $TAG is not local and no git origin is configured"
        TAG_COMMIT=$(git ls-remote --tags "$ORIGIN" "refs/tags/$TAG^{}" 2>/dev/null | awk '{print $1}' | head -1)
        [[ -n $TAG_COMMIT ]] || TAG_COMMIT=$(git ls-remote --tags "$ORIGIN" "refs/tags/$TAG" 2>/dev/null | awk '{print $1}' | head -1)
        [[ -n $TAG_COMMIT ]] || die "cannot resolve release tag $TAG"
        git -C "$ROOT" fetch --quiet origin "refs/tags/$TAG:refs/tags/$TAG" 2>/dev/null || true
    fi
    [[ $(git -C "$ROOT" rev-parse -q --verify "refs/tags/$TAG^{commit}" 2>/dev/null) == "$TAG_COMMIT" ]] \
        || die "cannot resolve local tag $TAG"
    CONFIG_JSON=$(git -C "$ROOT" show "$TAG:config/upstream.json" 2>/dev/null) \
        || die "cannot read config/upstream.json at $TAG"
    EXPECTED_PACKAGE=$(CONFIG_JSON="$CONFIG_JSON" python3 - <<'PY'
import json, os
print(json.loads(os.environ["CONFIG_JSON"])["project"]["browser_package"])
PY
)
    PINNED_CERT=$(CONFIG_JSON="$CONFIG_JSON" python3 - <<'PY'
import json, os
print(json.loads(os.environ["CONFIG_JSON"])["project"]["production_signing_cert_sha256"])
PY
)
    mapfile -t META < <(python3 - "$META_FILE" <<'PY'
import json, sys
m = json.load(open(sys.argv[1], encoding="utf-8"))
b = m["browser"]
v = m["vanadium_config"]
for value in (
    m["version_name"], m["repository_commit"], b["package"], b["version_code"],
    b["min_sdk"], b["abi"], b["sha256"], b["size"], b["signer_sha256"],
    v["version_code"], v["resource_revision"], v["source_lock_sha256"],
    len(v["assets"]),
):
    print(value)
PY
)
    [[ ${#META[@]} -eq 13 ]] || die "release metadata is incomplete"
    META_VERSION=${META[0]}; META_COMMIT=${META[1]}; META_PACKAGE=${META[2]}
    META_CODE=${META[3]}; META_MIN_SDK=${META[4]}; META_ABI=${META[5]}
    META_SHA=${META[6]}; META_SIZE=${META[7]}; META_SIGNER=${META[8]}
    META_SCHEMA=${META[9]}; META_REVISION=${META[10]}; META_LOCK=${META[11]}
    META_ASSETS=${META[12]}
    [[ $META_VERSION == "${TAG#v}" ]] || die "metadata version $META_VERSION does not match tag $TAG"
    [[ $TAG_COMMIT == "$META_COMMIT" ]] \
        || die "Git tag $TAG points to $TAG_COMMIT, metadata says $META_COMMIT"
    [[ $META_PACKAGE == "$EXPECTED_PACKAGE" ]] \
        || die "metadata package $META_PACKAGE != pinned $EXPECTED_PACKAGE"
    [[ $META_SIGNER == "$PINNED_CERT" ]] \
        || die "metadata signer $META_SIGNER != pinned $PINNED_CERT"
    [[ $META_ASSETS == 22 ]] || die "metadata must list exactly 22 Config assets, found $META_ASSETS"
    ACTUAL_SHA=$(sha256sum "$APK" | awk '{print $1}')
    [[ $ACTUAL_SHA == "$META_SHA" ]] || die "APK SHA-256 $ACTUAL_SHA != metadata $META_SHA"
    [[ $(stat -c%s "$APK") == "$META_SIZE" ]] || die "APK size differs from metadata"
    ACTUAL_CERT=$("$APKSIGNER" verify --print-certs "$APK" \
        | awk -F': ' '/certificate SHA-256 digest/{print $NF; exit}' | tr 'A-F' 'a-f')
    [[ $ACTUAL_CERT == "$PINNED_CERT" ]] || die "APK signer $ACTUAL_CERT is not the pinned production cert"
    "$APKSIGNER" verify "$APK" >/dev/null || die "APK signature verification failed"
    BADGING=$("$AAPT2" dump badging "$APK" 2>/dev/null)
    BADGING="$BADGING" EXPECTED_PACKAGE="$EXPECTED_PACKAGE" EXPECTED_VERSION="$META_VERSION" \
        EXPECTED_CODE="$META_CODE" EXPECTED_MIN_SDK="$META_MIN_SDK" EXPECTED_ABI="$META_ABI" \
        python3 - <<'PY'
import os, re
bad = os.environ["BADGING"]
m = re.search(r"package: name='([^']+)' versionCode='([^']+)' versionName='([^']+)'", bad)
if not m:
    raise SystemExit("cannot parse APK badging")
name, code, version = m.groups()
if name != os.environ["EXPECTED_PACKAGE"]:
    raise SystemExit(f"APK package {name} != {os.environ['EXPECTED_PACKAGE']}")
if version != os.environ["EXPECTED_VERSION"]:
    raise SystemExit(f"APK version {version} != {os.environ['EXPECTED_VERSION']}")
if code != os.environ["EXPECTED_CODE"]:
    raise SystemExit(f"APK versionCode {code} != {os.environ['EXPECTED_CODE']}")
min_sdk = re.search(r"minSdkVersion:'([^']+)'", bad)
if not min_sdk or min_sdk.group(1) != os.environ["EXPECTED_MIN_SDK"]:
    raise SystemExit(f"APK minSdk {min_sdk.group(1) if min_sdk else '?'} != {os.environ['EXPECTED_MIN_SDK']}")
if f"native-code: '{os.environ['EXPECTED_ABI']}'" not in bad:
    raise SystemExit(f"APK native-code does not declare {os.environ['EXPECTED_ABI']}")
print(f"APK identity {name} {version} ({code}), minSdk {min_sdk.group(1)}, {os.environ['EXPECTED_ABI']}")
PY
    LOCK_SHA=$(git -C "$ROOT" show "$TAG:config/filter-lists.lock.json" | sha256sum | awk '{print $1}')
    [[ $LOCK_SHA == "$META_LOCK" ]] \
        || die "Config source lock at $TAG differs from metadata ($LOCK_SHA != $META_LOCK)"
    python3 - "$APK" "$META_FILE" <<'PY'
import hashlib, json, sys, zipfile
apk, meta_path = sys.argv[1], sys.argv[2]
meta = json.load(open(meta_path, encoding="utf-8"))
config = meta["vanadium_config"]
assets = config["assets"]
if len(assets) != 22:
    raise SystemExit(f"metadata Config asset count {len(assets)} != 22")
with zipfile.ZipFile(apk) as z:
    names = set(z.namelist())
    actual_assets = {n for n in names if n == "proto_config.pb2" or n.startswith("unindexed_ruleset")}
    if actual_assets != set(assets):
        raise SystemExit("APK Config asset set differs from metadata")
    for name, expected in assets.items():
        data = z.read(name)
        if len(data) != expected["size"]:
            raise SystemExit(f"Config asset size mismatch: {name}")
        if hashlib.sha256(data).hexdigest() != expected["sha256"]:
            raise SystemExit(f"Config asset hash mismatch: {name}")
    if "graphite_config_revision" not in names:
        raise SystemExit("APK missing graphite_config_revision")
    if z.read("graphite_config_revision").decode().strip() != config["resource_revision"]:
        raise SystemExit("embedded Config revision differs from metadata")
    if "vanadium_config_version" not in names:
        raise SystemExit("APK missing vanadium_config_version")
    if z.read("vanadium_config_version").decode().strip() != str(config["version_code"]):
        raise SystemExit("embedded Config schema version differs from metadata")
    print(f"Config assets verified: {len(assets)}, revision {config['resource_revision']}")
PY
    info "APK-only published release metadata verification passed for $TAG"
    info "tag/metadata binding is not a binary reproducibility proof"
    exit 0
fi

for required in "$MANIFEST" "$SOURCE" "$DIR/SHA256SUMS" "$DIR/RELEASE-NOTES.md"; do
    [[ -f $required ]] || die "release set is incomplete: missing $(basename "$required")"
done
mapfile -t EXTRA < <(find "$DIR" -maxdepth 1 -type f \
    ! -name 'Graphite-*-arm64-v8a.apk' \
    ! -name '*-source.tar.xz' \
    ! -name 'release-manifest.json' \
    ! -name 'RELEASE-NOTES.md' \
    ! -name 'SHA256SUMS' -print)
[[ ${#EXTRA[@]} -eq 0 ]] || die "unexpected release files: ${EXTRA[*]}"

(cd "$DIR" && sha256sum -c SHA256SUMS) || die "release checksum verification failed"

MANIFEST_COMMIT=$(python3 - "$MANIFEST" <<'PY'
import json, sys
print(json.load(open(sys.argv[1], encoding="utf-8"))["repository_commit"])
PY
)
if [[ -n $TAG ]]; then
    TAG_COMMIT=$(git -C "$ROOT" rev-parse -q --verify "refs/tags/$TAG^{commit}" 2>/dev/null || true)
    if [[ -z $TAG_COMMIT ]]; then
        ORIGIN=$(git -C "$ROOT" remote get-url origin 2>/dev/null || true)
        [[ -n $ORIGIN ]] || die "tag $TAG is not local and no git origin is configured"
        mapfile -t TAG_REFS < <(git ls-remote --tags "$ORIGIN" \
            "refs/tags/$TAG" "refs/tags/$TAG^{}" 2>/dev/null)
        TAG_COMMIT=""
        for line in "${TAG_REFS[@]}"; do
            if [[ $line == *"refs/tags/$TAG^{}"* ]]; then
                TAG_COMMIT=${line%%$'\t'*}
                break
            fi
            [[ -n $TAG_COMMIT ]] || TAG_COMMIT=${line%%$'\t'*}
        done
    fi
    [[ -n $TAG_COMMIT ]] || die "cannot resolve release tag $TAG"
    [[ $TAG_COMMIT == "$MANIFEST_COMMIT" ]] \
        || die "Git tag $TAG does not match release manifest: tag $TAG_COMMIT, manifest $MANIFEST_COMMIT"
    info "release tag $TAG matches manifest commit $MANIFEST_COMMIT"
else
    warn "no release tag supplied; tag-to-commit check skipped"
fi

PINNED_CERT=$(python3 - "$ROOT/config/upstream.json" <<'PY'
import json, sys
print(json.load(open(sys.argv[1], encoding="utf-8"))["project"]["production_signing_cert_sha256"])
PY
)
ACTUAL_CERT=$("$APKSIGNER" verify --print-certs "$APK" \
    | awk -F': ' '/certificate SHA-256 digest/{print $NF; exit}' | tr 'A-F' 'a-f')
[[ $ACTUAL_CERT == "$PINNED_CERT" ]] || die "APK signer $ACTUAL_CERT is not the pinned production cert"
"$APKSIGNER" verify "$APK" >/dev/null || die "APK signature verification failed"

python3 - "$MANIFEST" "$APK" "$SOURCE" "$TAG" <<'PY'
import hashlib, json, pathlib, sys
manifest = json.load(open(sys.argv[1], encoding="utf-8"))
apk = pathlib.Path(sys.argv[2]); source = pathlib.Path(sys.argv[3])
if manifest.get("browser", {}).get("sha256") != hashlib.sha256(apk.read_bytes()).hexdigest():
    raise SystemExit("APK hash differs from release manifest")
if manifest.get("source", {}).get("sha256") != hashlib.sha256(source.read_bytes()).hexdigest():
    raise SystemExit("source hash differs from release manifest")
print(f"release {manifest.get('version_name')} commit {manifest.get('repository_commit')}")
PY

BADGING=$("$AAPT2" dump badging "$APK" 2>/dev/null)
# Parse with Python for a stable error message.
BADGING="$BADGING" python3 - "$MANIFEST" <<'PY'
import json, os, re, sys
m = json.load(open(sys.argv[1], encoding="utf-8"))
bad = os.environ["BADGING"]
pkg = re.search(r"package: name='([^']+)' versionCode='([^']+)' versionName='([^']+)'", bad)
if not pkg:
    raise SystemExit("cannot parse APK badging")
name, code, version = pkg.groups()
b = m["browser"]
if (name, int(code), version) != (b["package"], int(b["version_code"]), m["version_name"]):
    raise SystemExit(f"APK identity mismatch: {name} {code} {version}")
if "native-code: 'arm64-v8a'" not in bad:
    raise SystemExit("APK native-code does not declare arm64-v8a")
min_sdk = re.search(r"minSdkVersion:'([^']+)'", bad)
if not min_sdk or int(min_sdk.group(1)) != int(b["min_sdk"]):
    raise SystemExit(
        f"APK minSdk {min_sdk.group(1) if min_sdk else '?'} != {b['min_sdk']}"
    )
print(f"APK identity {name} {version} ({code}), minSdk {min_sdk.group(1)}, arm64-v8a")
PY

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
python3 "$ROOT/scripts/safe-extract.py" "$SOURCE" "$TMP/src"
for required in SOURCE-IDENTITY.json SOURCE-OFFER.txt README.md BUILDING.md; do
    [[ -f "$TMP/src/$required" ]] || die "source archive missing $required"
done
python3 - "$TMP/src/SOURCE-IDENTITY.json" "$MANIFEST" <<'PY'
import json, sys
ident = json.load(open(sys.argv[1], encoding="utf-8"))
manifest = json.load(open(sys.argv[2], encoding="utf-8"))
if ident.get("version_name") != manifest.get("version_name"):
    raise SystemExit("source identity version differs from release manifest")
if ident.get("repository_commit") != manifest.get("repository_commit"):
    raise SystemExit("source identity commit differs from release manifest")
print("source identity matches release manifest")
PY
python3 "$ROOT/scripts/source-archive.py" verify "$TMP/src" \
    --repo "$ROOT" --commit "$MANIFEST_COMMIT" \
    || die "source archive contents do not match the claimed Git commit"
if [[ -f "$TMP/src/config/filter-lists.lock.json" ]]; then
    python3 - "$TMP/src" <<'PY'
import hashlib, json, pathlib, sys
root = pathlib.Path(sys.argv[1])
lock = json.load(open(root / "config/filter-lists.lock.json", encoding="utf-8"))
for item in lock["lists"]:
    p = root / item["file"]
    if not p.is_file() or hashlib.sha256(p.read_bytes()).hexdigest() != item["sha256"]:
        raise SystemExit(f"fixed list mismatch: {item['file']}")
print(f"fixed filter lists verified: {len(lock['lists'])}")
PY
else
    warn "legacy release has no config/filter-lists.lock.json; fixed-list check skipped"
fi

# Verify embedded Config assets against the release manifest when present.
python3 - "$APK" "$MANIFEST" <<'PY'
import hashlib, json, sys, zipfile
apk, manifest = sys.argv[1], json.load(open(sys.argv[2], encoding="utf-8"))
config = manifest.get("vanadium_config") or {}
assets = config.get("assets") or {}
if len(assets) != 22:
    raise SystemExit(f"manifest Config asset count {len(assets)} != 22")
with zipfile.ZipFile(apk) as z:
    names = set(z.namelist())
    actual_assets = {
        n for n in names if n == "proto_config.pb2" or n.startswith("unindexed_ruleset")
    }
    if actual_assets != set(assets):
        raise SystemExit("APK Config asset set differs from the release manifest")
    for name, meta in assets.items():
        if hashlib.sha256(z.read(name)).hexdigest() != meta["sha256"]:
            raise SystemExit(f"APK Config asset hash mismatch: {name}")
    revision = config.get("resource_revision")
    if revision:
        if "graphite_config_revision" not in names:
            raise SystemExit("APK missing graphite_config_revision")
        actual = z.read("graphite_config_revision").decode().strip()
        if actual != revision:
            raise SystemExit(f"graphite_config_revision {actual} != {revision}")
    schema = config.get("version_code")
    if schema:
        if "vanadium_config_version" not in names:
            raise SystemExit("APK missing vanadium_config_version")
        actual_schema = z.read("vanadium_config_version").decode().strip()
        if actual_schema != str(schema):
            raise SystemExit(f"vanadium_config_version {actual_schema} != {schema}")
    print(f"Config assets verified: {len(assets)}, revision {revision or 'legacy'}")
PY

info "published release verification passed${TAG:+ for $TAG}"
