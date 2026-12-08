#!/usr/bin/env bash
# Publish a prepared release to GitHub. Requires explicit confirmation and a
# clean repository. Production signing must have happened before this step.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[[ ${GRAPHITE_PUBLISH_CONFIRM:-} == YES ]] \
    || die "set GRAPHITE_PUBLISH_CONFIRM=YES to publish (maintainer approval required)"
[[ -f "$RESULTS_DIR/last-build.json" ]] || die "no completed build"
DRY_RUN=0
[[ ${GRAPHITE_PUBLISH_DRY_RUN:-0} == 1 ]] && DRY_RUN=1

VERSION=$(python3 - "$RESULTS_DIR/last-build.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle)["version_name"])
PY
)
RELEASE_DIR="$DIST_DIR/graphite-$VERSION"
[[ -d $RELEASE_DIR ]] || die "release directory missing: $RELEASE_DIR"
for required in \
    "Graphite-$VERSION-arm64-v8a.apk" \
    "graphite-$VERSION-source.tar.xz" \
    "release-manifest.json" \
    "SHA256SUMS" \
    "RELEASE-NOTES.md"; do
    [[ -f "$RELEASE_DIR/$required" ]] || die "release file missing: $required"
done
EXPECTED_BROWSER_SHA=$(python3 - "$RESULTS_DIR/last-build.json" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle).get("signed_browser_sha256") or "")
PY
)
[[ -n $EXPECTED_BROWSER_SHA ]] \
    || die "build metadata has no signed_browser_sha256; refusing publication"
[[ $(sha256_file "$RELEASE_DIR/Graphite-$VERSION-arm64-v8a.apk") == "$EXPECTED_BROWSER_SHA" ]] \
    || die "release APK does not match the hash recorded at signing time"

if python3 - "$RESULTS_DIR/last-build.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as handle:
    raise SystemExit(0 if json.load(handle).get("dev_key") else 1)
PY
then
    die "this build was signed with the development key; production signing is required before publication"
fi

PINNED_DIGEST=$(json_get project.production_signing_cert_sha256)
BUILD_DIGEST=$(state_value "$RESULTS_DIR/last-build.json" cert_digest)
[[ $BUILD_DIGEST == "$PINNED_DIGEST" ]] \
    || die "build certificate $BUILD_DIGEST does not match pinned production certificate $PINNED_DIGEST"

need gh
need git
require_clean_tree "$ROOT"

REPO_COMMIT=$(git -C "$ROOT" rev-parse HEAD)
MANIFEST_COMMIT=$(python3 - "$RELEASE_DIR/release-manifest.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle).get("repository_commit", ""))
PY
)
[[ $MANIFEST_COMMIT == "$REPO_COMMIT" ]] \
    || die "release manifest commit $MANIFEST_COMMIT does not match repository $REPO_COMMIT"

TAG_EXISTS=0
if git -C "$ROOT" rev-parse -q --verify "refs/tags/v$VERSION" >/dev/null; then
    TAG_COMMIT=$(git -C "$ROOT" rev-parse "refs/tags/v$VERSION^{commit}")
    [[ $TAG_COMMIT == "$REPO_COMMIT" ]] \
        || die "local tag v$VERSION points to $TAG_COMMIT, not the release commit $REPO_COMMIT"
    TAG_EXISTS=1
fi
if git ls-remote --exit-code --tags origin "refs/tags/v$VERSION" >/dev/null 2>&1; then
    die "remote tag v$VERSION already exists"
fi

# Stage the exact bytes that will be uploaded. Full verification runs on this
# staged directory, not merely on the release directory copied from.
STAGE=$(mktemp -d "$DIST_DIR/.publish.XXXXXXXX")
trap 'rm -rf "$STAGE"' EXIT
for file in \
    "Graphite-$VERSION-arm64-v8a.apk" \
    "graphite-$VERSION-source.tar.xz" \
    "release-manifest.json" \
    "RELEASE-NOTES.md" \
    "SHA256SUMS"; do
    cp --reflink=auto "$RELEASE_DIR/$file" "$STAGE/$file"
done

GRAPHITE_DIST_DIR="$STAGE" \
GRAPHITE_RESULTS_DIR="$RESULTS_DIR" \
GRAPHITE_SOURCE_ARCHIVE="$STAGE/graphite-$VERSION-source.tar.xz" \
    "$ROOT/scripts/verify-release.sh"

python3 - "$STAGE/release-manifest.json" "$STAGE/RELEASE-NOTES.md" <<'PY'
import json, pathlib, sys
manifest = json.load(open(sys.argv[1], encoding="utf-8"))
notes = pathlib.Path(sys.argv[2])
text = notes.read_text(encoding="utf-8")
expected = "https://www.virustotal.com/gui/file/" + manifest["browser"]["sha256"]
if expected not in text:
    raise SystemExit(f"release notes are missing the VirusTotal report link: {expected}")
metadata = {
    "schema_version": 1,
    "version_name": manifest["version_name"],
    "repository_commit": manifest["repository_commit"],
    "browser": manifest["browser"],
    "vanadium_config": manifest["vanadium_config"],
}
if "GRAPHITE-RELEASE-METADATA" not in text:
    text = text.rstrip() + "\n\n<!-- GRAPHITE-RELEASE-METADATA\n" + json.dumps(metadata, indent=2, sort_keys=True) + "\n-->\n"
    notes.write_text(text, encoding="utf-8")
print("release metadata block prepared")
PY

(
    cd "$STAGE"
    sha256sum ./*.apk ./*.tar.xz ./release-manifest.json ./RELEASE-NOTES.md \
        > SHA256SUMS
    sha256sum -c SHA256SUMS
)

if (( DRY_RUN )); then
    info "dry run: verified publication set (nothing tagged or uploaded)"
    (cd "$STAGE" && sha256sum ./*)
    exit 0
fi

info "publishing Graphite $VERSION"
if (( TAG_EXISTS == 0 )); then
    git -C "$ROOT" tag -a "v$VERSION" -m "Graphite $VERSION"
fi
git -C "$ROOT" push origin "v$VERSION"

# Publish the verified release set. GitHub additionally generates Source code
# (zip/tar.gz) assets from the tag.
gh release create "v$VERSION" \
    "$STAGE/Graphite-$VERSION-arm64-v8a.apk" \
    "$STAGE/graphite-$VERSION-source.tar.xz" \
    "$STAGE/release-manifest.json" \
    "$STAGE/RELEASE-NOTES.md" \
    "$STAGE/SHA256SUMS" \
    --title "Graphite $VERSION" \
    --notes-file "$STAGE/RELEASE-NOTES.md" \
    --latest

cp "$RELEASE_DIR/release-manifest.json" "$DIST_DIR/release-manifest.json"
"$ROOT/scripts/record-release.sh" "$VERSION" \
    --chrome-version "$(json_get chromium.tag)" \
    --vanadium-tag "$(json_get vanadium.tag)" \
    --test-status partial \
    --notes "Package ID app.graphitebrowser.android; self-compiled Config assets."
info "release published: v$VERSION"
