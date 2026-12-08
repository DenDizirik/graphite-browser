#!/usr/bin/env bash
# Negative and positive checks for scripts/verify-published-release.sh.
# Operates on temporary reflink copies only.

source "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib.sh"

RELEASE_DIR=${GRAPHITE_TEST_RELEASE_DIR:-"$DIST_DIR/graphite-158.0.8127.107.12"}
TAG=${GRAPHITE_TEST_TAG:-"v158.0.8127.107.12"}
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

if (( fail > 0 )); then
    die "$fail published-release check(s) failed"
fi
info "$pass published-release checks passed"
