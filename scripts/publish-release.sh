#!/usr/bin/env bash
# Publish a prepared release to GitHub. Requires explicit confirmation and a
# clean repository. Production signing must have happened before this step.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[[ ${GRAPHITE_PUBLISH_CONFIRM:-} == YES ]] \
    || die "set GRAPHITE_PUBLISH_CONFIRM=YES to publish (maintainer approval required)"

[[ -f "$BUILD_DIR/state/last-build.json" ]] || die "no completed build"
VERSION=$(python3 - "$BUILD_DIR/state/last-build.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle)["version_name"])
PY
)
RELEASE_DIR="$ROOT/dist/graphite-$VERSION"
[[ -d $RELEASE_DIR ]] || die "release directory missing: $RELEASE_DIR"
[[ -f "$RELEASE_DIR/RELEASE-NOTES.md" ]] || die "release notes missing"

if python3 - "$BUILD_DIR/state/last-build.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as handle:
    raise SystemExit(0 if json.load(handle).get("dev_key") else 1)
PY
then
    die "this build was signed with the development key; production signing is required before publication"
fi

# Belt-and-braces check: compare the baked certificate digest directly with
# the local development key, even if the state file is incomplete.
if [[ -f "$ROOT/keys/dev.keystore" && -f "$ROOT/keys/dev.pass" ]]; then
    DEV_KEYTOOL="$CHROMIUM_DIR/third_party/jdk/current/bin/keytool"
    [[ -x $DEV_KEYTOOL ]] || DEV_KEYTOOL=$(command -v keytool || true)
    if [[ -n $DEV_KEYTOOL ]]; then
        DEV_DIGEST=$("$DEV_KEYTOOL" -exportcert \
            -keystore "$ROOT/keys/dev.keystore" -alias graphite-dev \
            -storepass:file "$ROOT/keys/dev.pass" 2>/dev/null \
            | sha256sum | cut -d' ' -f1)
        BAKED_DIGEST=$(python3 - "$BUILD_DIR/state/last-build.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle).get("cert_digest", ""))
PY
)
        if [[ -n $DEV_DIGEST && $DEV_DIGEST == "$BAKED_DIGEST" ]]; then
            die "the baked config digest belongs to the development key; refusing publication"
        fi
    fi
fi

need gh
need git
require_clean_tree "$ROOT"

if git -C "$ROOT" rev-parse -q --verify "refs/tags/v$VERSION" >/dev/null; then
    die "tag v$VERSION already exists"
fi

"$ROOT/scripts/verify-release.sh"

info "publishing Graphite $VERSION"
git -C "$ROOT" tag -a "v$VERSION" -m "Graphite $VERSION"
git -C "$ROOT" push origin "v$VERSION"

gh release create "v$VERSION" \
    "$RELEASE_DIR"/*.apk \
    "$RELEASE_DIR"/SHA256SUMS \
    "$RELEASE_DIR"/release-manifest.json \
    "$RELEASE_DIR"/graphite-"$VERSION"-source.tar.xz \
    --title "Graphite $VERSION" \
    --notes-file "$RELEASE_DIR/RELEASE-NOTES.md" \
    --latest

"$ROOT/scripts/record-release.sh" "$VERSION"
info "release published: v$VERSION"
