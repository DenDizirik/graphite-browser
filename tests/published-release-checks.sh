#!/usr/bin/env bash
# Negative and positive checks for scripts/verify-published-release.sh.
# Operates on temporary reflink copies only.

source "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib.sh"

RELEASE_DIR=${GRAPHITE_TEST_RELEASE_DIR:-"$DIST_DIR/graphite-158.0.8127.107.13"}
TAG=${GRAPHITE_TEST_TAG:-"v158.0.8127.107.13"}
[[ -d $RELEASE_DIR ]] || die "release directory missing: $RELEASE_DIR"
need git sha256sum python3

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
pass=0
fail=0

run() {
    GRAPHITE_ANDROID_HOME="${ANDROID_HOME:-}" \
    "$ROOT/scripts/verify-published-release.sh" "$1" "$2"
}

expect_ok() {
    local name=$1 dir=$2 tag=$3
    if run "$dir" "$tag" >"$TMP/out" 2>"$TMP/err"; then
        printf 'ok: %s\n' "$name"; pass=$((pass + 1))
    else
        printf 'FAIL: %s unexpectedly failed\n' "$name" >&2
        tail -8 "$TMP/err" >&2; fail=$((fail + 1))
    fi
}

expect_fail() {
    local name=$1 dir=$2 tag=$3 pattern=$4
    if run "$dir" "$tag" >"$TMP/out" 2>"$TMP/err"; then
        printf 'FAIL: %s unexpectedly passed\n' "$name" >&2; fail=$((fail + 1))
    elif ! grep -q "$pattern" "$TMP/err"; then
        printf 'FAIL: %s failed without expected message %s\n' "$name" "$pattern" >&2
        tail -8 "$TMP/err" >&2; fail=$((fail + 1))
    else
        printf 'ok: %s rejected (%s)\n' "$name" "$pattern"; pass=$((pass + 1))
    fi
}

expect_ok "valid release and matching tag" "$RELEASE_DIR" "$TAG"
expect_fail "tag points to a different commit" "$RELEASE_DIR" "v158.0.8127.107.10" "does not match"

cp -a --reflink=auto "$RELEASE_DIR" "$TMP/missing-sums"
rm -f "$TMP/missing-sums/SHA256SUMS"
expect_fail "full release missing SHA256SUMS" "$TMP/missing-sums" "$TAG" "incomplete"

cp -a --reflink=auto "$RELEASE_DIR" "$TMP/extra-file"
printf 'unexpected\n' > "$TMP/extra-file/notes.txt"
expect_fail "full release with an unexpected file" "$TMP/extra-file" "$TAG" "unexpected release files"

# Source archive content mismatch with all public hashes updated: only the
# Git-object comparison can catch this.
cp -a --reflink=auto "$RELEASE_DIR" "$TMP/tampered"
SOURCE=$(find "$TMP/tampered" -maxdepth 1 -name '*-source.tar.xz' -print -quit)
[[ -n $SOURCE ]] || die "source archive missing in test fixture"
python3 "$ROOT/scripts/safe-extract.py" "$SOURCE" "$TMP/src"
printf '\ntampered source\n' >> "$TMP/src/README.md"
tar -C "$TMP/src" -cJf "$SOURCE" .
python3 - "$TMP/tampered/release-manifest.json" "$SOURCE" "$TMP/tampered/SHA256SUMS" <<'PY'
import hashlib, json, pathlib, sys
manifest_path, source_path, sums_path = map(pathlib.Path, sys.argv[1:])
manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
source_hash = hashlib.sha256(source_path.read_bytes()).hexdigest()
manifest["source"]["sha256"] = source_hash
manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
manifest_hash = hashlib.sha256(manifest_path.read_bytes()).hexdigest()
lines = []
for line in sums_path.read_text(encoding="utf-8").splitlines():
    digest, name = line.split()
    if name.endswith("-source.tar.xz"):
        digest = source_hash
    elif name == "./release-manifest.json":
        digest = manifest_hash
    lines.append(f"{digest}  {name}")
sums_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
PY
expect_fail "source archive does not match Git commit" "$TMP/tampered" "$TAG" "do not match"

# APK-only public release path: the APK plus a hidden metadata block in the
# release notes body. No release-manifest.json/source archive/SHA256SUMS asset.
APK_ONLY="$TMP/apk-only"
mkdir -p "$APK_ONLY"
APK=$(find "$RELEASE_DIR" -maxdepth 1 -name 'Graphite-*-arm64-v8a.apk' -print -quit)
[[ -n $APK ]] || die "APK missing in test fixture"

make_metadata() {
    local dir=$1 manifest=$RELEASE_DIR/release-manifest.json
    python3 - "$manifest" "$dir/RELEASE-NOTES.md" <<'PY'
import json, pathlib, sys
manifest = json.load(open(sys.argv[1], encoding="utf-8"))
metadata = {
    "schema_version": 1,
    "version_name": manifest["version_name"],
    "repository_commit": manifest["repository_commit"],
    "browser": manifest["browser"],
    "vanadium_config": manifest["vanadium_config"],
}
pathlib.Path(sys.argv[2]).write_text(
    "# test release notes\n\n<!-- GRAPHITE-RELEASE-METADATA\n"
    + json.dumps(metadata, indent=2, sort_keys=True)
    + "\n-->\n",
    encoding="utf-8",
)
PY
}

cp --reflink=auto "$APK" "$APK_ONLY/Graphite-158.0.8127.107.13-arm64-v8a.apk"
make_metadata "$APK_ONLY"
expect_ok "APK-only release with structured metadata" "$APK_ONLY" "$TAG"

cp -a --reflink=auto "$APK_ONLY" "$TMP/apk-no-metadata"
rm -f "$TMP/apk-no-metadata/RELEASE-NOTES.md"
expect_fail "APK-only release without metadata" "$TMP/apk-no-metadata" "$TAG" "release notes"

cp -a --reflink=auto "$APK_ONLY" "$TMP/apk-bad-sha"
printf '\0' >> "$TMP/apk-bad-sha/Graphite-158.0.8127.107.13-arm64-v8a.apk"
expect_fail "APK hash differs from metadata" "$TMP/apk-bad-sha" "$TAG" "SHA-256"

cp -a --reflink=auto "$APK_ONLY" "$TMP/apk-bad-code"
python3 - "$TMP/apk-bad-code/RELEASE-NOTES.md" <<'PY'
import json, pathlib, re, sys
p = pathlib.Path(sys.argv[1]); text = p.read_text()
m = re.search(r"<!--\s*GRAPHITE-RELEASE-METADATA\s*(\{.*?\})\s*-->", text, re.S)
data = json.loads(m.group(1)); data["browser"]["version_code"] += 1
p.write_text("# test\n\n<!-- GRAPHITE-RELEASE-METADATA\n" + json.dumps(data, indent=2, sort_keys=True) + "\n-->\n")
PY
expect_fail "metadata versionCode mismatch" "$TMP/apk-bad-code" "$TAG" "versionCode"

cp -a --reflink=auto "$APK_ONLY" "$TMP/apk-bad-asset"
python3 - "$TMP/apk-bad-asset/RELEASE-NOTES.md" <<'PY'
import json, pathlib, re, sys
p = pathlib.Path(sys.argv[1]); text = p.read_text()
m = re.search(r"<!--\s*GRAPHITE-RELEASE-METADATA\s*(\{.*?\})\s*-->", text, re.S)
data = json.loads(m.group(1)); name = sorted(data["vanadium_config"]["assets"])[0]
data["vanadium_config"]["assets"][name]["sha256"] = "0" * 64
p.write_text("# test\n\n<!-- GRAPHITE-RELEASE-METADATA\n" + json.dumps(data, indent=2, sort_keys=True) + "\n-->\n")
PY
expect_fail "metadata Config asset hash mismatch" "$TMP/apk-bad-asset" "$TAG" "Config asset hash mismatch"

cp -a --reflink=auto "$APK_ONLY" "$TMP/apk-bad-revision"
python3 - "$TMP/apk-bad-revision/RELEASE-NOTES.md" <<'PY'
import json, pathlib, re, sys
p = pathlib.Path(sys.argv[1]); text = p.read_text()
m = re.search(r"<!--\s*GRAPHITE-RELEASE-METADATA\s*(\{.*?\})\s*-->", text, re.S)
data = json.loads(m.group(1)); data["vanadium_config"]["resource_revision"] = "bad"
p.write_text("# test\n\n<!-- GRAPHITE-RELEASE-METADATA\n" + json.dumps(data, indent=2, sort_keys=True) + "\n-->\n")
PY
expect_fail "metadata Config revision mismatch" "$TMP/apk-bad-revision" "$TAG" "Config revision"

cp -a --reflink=auto "$APK_ONLY" "$TMP/apk-bad-minsdk"
python3 - "$TMP/apk-bad-minsdk/RELEASE-NOTES.md" <<'PY'
import json, pathlib, re, sys
p = pathlib.Path(sys.argv[1]); text = p.read_text()
m = re.search(r"<!--\s*GRAPHITE-RELEASE-METADATA\s*(\{.*?\})\s*-->", text, re.S)
data = json.loads(m.group(1)); data["browser"]["min_sdk"] = 33
p.write_text("# test\n\n<!-- GRAPHITE-RELEASE-METADATA\n" + json.dumps(data, indent=2, sort_keys=True) + "\n-->\n")
PY
expect_fail "metadata minSdk mismatch" "$TMP/apk-bad-minsdk" "$TAG" "minSdk"

cp -a --reflink=auto "$APK_ONLY" "$TMP/apk-missing-asset"
python3 - "$TMP/apk-missing-asset/RELEASE-NOTES.md" <<'PY'
import json, pathlib, re, sys
p = pathlib.Path(sys.argv[1]); text = p.read_text()
m = re.search(r"<!--\s*GRAPHITE-RELEASE-METADATA\s*(\{.*?\})\s*-->", text, re.S)
data = json.loads(m.group(1)); data["vanadium_config"]["assets"].pop(sorted(data["vanadium_config"]["assets"])[0])
p.write_text("# test\n\n<!-- GRAPHITE-RELEASE-METADATA\n" + json.dumps(data, indent=2, sort_keys=True) + "\n-->\n")
PY
expect_fail "metadata missing a Config asset" "$TMP/apk-missing-asset" "$TAG" "exactly 22"

expect_fail "APK-only tag does not match metadata commit" "$APK_ONLY" "v158.0.8127.107.12" "does not match tag"

if (( fail > 0 )); then
    die "$fail published-release check(s) failed"
fi
info "$pass published-release checks passed"
