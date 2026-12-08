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
        command -v "$name"
        return
    fi
    local root
    for root in "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}" /usr/local/lib/android/sdk /opt/android-sdk; do
        [[ -n $root && -d $root ]] || continue
        find "$root/build-tools" -maxdepth 2 -type f -name "$name" 2>/dev/null | sort -V | tail -1
    done
}

APKSIGNER=$(find_tool apksigner)
AAPT2=$(find_tool aapt2)
[[ -n $APKSIGNER ]] || die "apksigner not found; install Android build-tools"
[[ -n $AAPT2 ]] || die "aapt2 not found; install Android build-tools"

MANIFEST="$DIR/release-manifest.json"
mapfile -t APKS < <(find "$DIR" -maxdepth 1 -name 'Graphite-*-arm64-v8a.apk' -print)
[[ ${#APKS[@]} -eq 1 ]] || die "expected exactly one arm64-v8a APK, found ${#APKS[@]}"
APK=${APKS[0]}
SOURCE=$(find "$DIR" -maxdepth 1 -name '*-source.tar.xz' -print -quit)
[[ -f $MANIFEST && -n $APK && -n $SOURCE ]] || die "release set is incomplete"
[[ -f $DIR/SHA256SUMS ]] || die "SHA256SUMS missing"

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
print(f"APK identity {name} {version} ({code}), arm64-v8a")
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
with zipfile.ZipFile(apk) as z:
    names = set(z.namelist())
    for name, meta in assets.items():
        if name not in names:
            raise SystemExit(f"APK missing Config asset {name}")
        if hashlib.sha256(z.read(name)).hexdigest() != meta["sha256"]:
            raise SystemExit(f"APK Config asset hash mismatch: {name}")
    revision = config.get("resource_revision")
    if revision:
        if "graphite_config_revision" not in names:
            raise SystemExit("APK missing graphite_config_revision")
        actual = z.read("graphite_config_revision").decode().strip()
        if actual != revision:
            raise SystemExit(f"graphite_config_revision {actual} != {revision}")
        print(f"Config assets verified: {len(assets)}, revision {revision}")
    else:
        print(f"Config assets verified (legacy): {len(assets)}")
PY

info "published release verification passed${TAG:+ for $TAG}"
