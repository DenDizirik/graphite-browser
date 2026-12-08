#!/usr/bin/env bash
# Prepare a release directory: signed APK, source archive, manifest, checksums
# and release notes. This does NOT publish anything.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[[ -f "$RESULTS_DIR/last-build.json" ]] || die "no completed build"
if [[ ${GRAPHITE_ALLOW_DEV_KEY:-0} != 1 ]]; then
    require_clean_tree "$ROOT"
fi
VERSION=$(python3 - "$RESULTS_DIR/last-build.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle)["version_name"])
PY
)
DIST="$DIST_DIR"
BROWSER="$DIST/Graphite-$VERSION-arm64-v8a.apk"
[[ -f $BROWSER ]] || die "signed browser APK for $VERSION is missing; run scripts/sign-apks.sh"
EXPECTED_BROWSER_SHA=$(python3 - "$RESULTS_DIR/last-build.json" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle).get("signed_browser_sha256") or "")
PY
)
[[ -n $EXPECTED_BROWSER_SHA ]] \
    || die "build metadata has no signed_browser_sha256; rerun scripts/sign-apks.sh"
[[ $(sha256_file "$BROWSER") == "$EXPECTED_BROWSER_SHA" ]] \
    || die "signed APK does not match the hash recorded by scripts/sign-apks.sh"
BROWSER_PACKAGE=$(state_value "$RESULTS_DIR/last-build.json" browser_package)
CERT_DIGEST=$(state_value "$RESULTS_DIR/last-build.json" cert_digest)
CERT_FINGERPRINT=$(python3 - "$CERT_DIGEST" <<'PY'
import sys
value = sys.argv[1].strip()
if len(value) != 64 or any(c not in "0123456789abcdef" for c in value):
    raise SystemExit("invalid signing certificate digest")
print(":".join(value[i:i + 2].upper() for i in range(0, len(value), 2)))
PY
)

RELEASE_DIR="$DIST/graphite-$VERSION"
[[ ! -e $RELEASE_DIR ]] || die "release directory already exists: $RELEASE_DIR"
mkdir -p "$RELEASE_DIR"
cp "$BROWSER" "$RELEASE_DIR/"

# Source bundle for the GPL-covered downstream modifications. The complete
# Chromium source is fetched from the exact upstream commits in
# config/upstream.json; this bundle contains every local modification plus the
# build scripts needed to reproduce the binary.
SOURCE_STAGE=$(mktemp -d "$RELEASE_DIR/.source.XXXXXXXX")
trap 'rm -rf "$SOURCE_STAGE"' EXIT
cp -a "$ROOT"/patches "$SOURCE_STAGE/patches"
cp -a "$ROOT"/scripts "$SOURCE_STAGE/scripts"
cp -a "$ROOT"/tests "$SOURCE_STAGE/tests"
cp -a "$ROOT"/config "$SOURCE_STAGE/config"
cp -a "$ROOT"/data "$SOURCE_STAGE/data"
for dir in docs .github; do
    [[ -d "$ROOT/$dir" ]] || die "required source directory missing: $dir"
    cp -a "$ROOT/$dir" "$SOURCE_STAGE/$dir"
done
for file in \
    README.md BUILDING.md LICENSE NOTICE icon.png \
    tests/static-checks.sh tests/repository-checks.sh \
    docs/ARCHITECTURE.md docs/HARDENING.md docs/VERIFICATION.md \
    docs/COMPONENTS.md \
    data/graphite-releases.json data/security-updates.json \
    data/upstream-latest.json; do
    [[ -f "$ROOT/$file" ]] || die "required source file missing: $file"
done
for dir in tests docs; do
    [[ -d "$ROOT/$dir" ]] || die "required source directory missing: $dir"
done
for file in README.md BUILDING.md LICENSE NOTICE icon.png; do
    cp "$ROOT/$file" "$SOURCE_STAGE/"
done
cp -a "$ROOT"/LICENSES "$SOURCE_STAGE/"
mkdir -p "$SOURCE_STAGE/upstream-vanadium"
cp -a "$VANADIUM_DIR"/patches "$SOURCE_STAGE/upstream-vanadium/patches"
cp "$VANADIUM_DIR"/args.gn "$VANADIUM_DIR"/.gclient \
   "$VANADIUM_DIR"/LICENSE "$VANADIUM_DIR"/LICENSE.GPL-2.0 \
   "$VANADIUM_DIR"/LICENSE.Apache-2.0-note "$VANADIUM_DIR"/LICENSE.FTL-note \
   "$VANADIUM_DIR"/LICENSE.WebView-note "$SOURCE_STAGE/upstream-vanadium/"
find "$SOURCE_STAGE" -type d -name __pycache__ -prune -exec rm -rf {} +
find "$SOURCE_STAGE" -type f -name '*.pyc' -delete
if find "$SOURCE_STAGE" -type l -print -quit | grep -q .; then
    die "source archive staging contains a symlink; refusing to package"
fi

REPO_COMMIT=$(state_value "$RESULTS_DIR/last-build.json" repository_commit)
[[ $(git -C "$ROOT" rev-parse HEAD) == "$REPO_COMMIT" ]] \
    || die "build result commit $REPO_COMMIT differs from repository HEAD"
python3 "$ROOT/scripts/source-archive.py" manifest \
    "$SOURCE_STAGE" "$ROOT" "$REPO_COMMIT"

python3 - "$RESULTS_DIR/last-build.json" "$SOURCE_STAGE/SOURCE-IDENTITY.json" <<'PY'
import json
import pathlib
import sys

state = json.load(open(sys.argv[1], encoding="utf-8"))
identity = {
    "version_name": state["version_name"],
    "browser_version_code": state["browser_version_code"],
    "repository_commit": state.get("repository_commit"),
    "source_key": state.get("source_key"),
    "vanadium_config": state.get("vanadium_config"),
}
pathlib.Path(sys.argv[2]).write_text(json.dumps(identity, indent=2) + "\n")
PY

CONFIG_SCHEMA=$(python3 - "$RESULTS_DIR/last-build.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle)["vanadium_config"]["version_code"])
PY
)
CONFIG_REVISION=$(python3 - "$RESULTS_DIR/last-build.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle)["vanadium_config"]["resource_revision"])
PY
)
cat > "$SOURCE_STAGE/SOURCE-OFFER.txt" <<EOF
Graphite $VERSION corresponding source

This archive contains all Graphite and Vanadium patches and the scripts needed to
build the released APK. It also records the exact Chromium and Vanadium commits
in config/upstream.json.

Chromium: $(json_get chromium.commit)
Vanadium: $(json_get vanadium.commit) (signed tag $(json_get vanadium.tag))
Vanadium Config schema: $CONFIG_SCHEMA
Graphite Config resource revision: $CONFIG_REVISION

The 22 content-blocking resources are compiled by Graphite with the original
Vanadium tools from the fixed lists in config/filter-lists/. They are not a
byte-for-byte copy of the official Vanadium Config APK. The source lock
config/filter-lists.lock.json records every list URL, snapshot date, version,
SHA-256, license and attribution. The Bulgarian asset is the GPL-3.0-only
AdGuard Bulgarian filter; the unlicensed stanev.org list was removed. The
official Config 228 APK is retained only as a comparison artifact and is not
required to build Graphite.

To rebuild:
  scripts/fetch-upstream.sh
  scripts/build-config.sh
  scripts/verify-config-reproducibility.sh
  scripts/build.sh

Network access to chromium.googlesource.com and github.com/GrapheneOS/Vanadium
is needed for the pinned source checkout. Filter-list updates are an explicit,
separate operation (scripts/update-filter-lists.sh --fetch); normal builds do
not download mutable list URLs.
EOF

SOURCE_TAR="$RELEASE_DIR/graphite-$VERSION-source.tar.xz"
tar -C "$SOURCE_STAGE" -cJf "$SOURCE_TAR" .
rm -rf "$SOURCE_STAGE"
trap - EXIT
SOURCE_SHA=$(sha256_file "$SOURCE_TAR")
VIRUSTOTAL_URL="https://www.virustotal.com/gui/file/$EXPECTED_BROWSER_SHA"

cat > "$RELEASE_DIR/RELEASE-NOTES.md" <<EOF
# Graphite $VERSION

Status: published
Build commit: $REPO_COMMIT
APK: Graphite-$VERSION-arm64-v8a.apk
Source archive: graphite-$VERSION-source.tar.xz
GitHub source code: tag v$VERSION (zip/tar.gz)
VersionCode: $(python3 - "$RESULTS_DIR/last-build.json" <<'PY'
import json, sys
print(json.load(open(sys.argv[1], encoding="utf-8"))["browser_version_code"])
PY
)
Config schema: $CONFIG_SCHEMA
Graphite Config resource revision: $CONFIG_REVISION

## VirusTotal

[VirusTotal report for the arm64-v8a APK]($VIRUSTOTAL_URL)

VirusTotal is an external reputation check keyed by the APK SHA-256. It does
not replace the APK signature, release manifest, source archive or Config
verification.

## Verify with AppVerifier

1. Install [AppVerifier from Accrescent](https://accrescent.app/app/dev.soupslurpr.appverifier).
2. Copy the package name and certificate fingerprint below with the copy button.
3. Select the downloaded APK in your file manager and choose **Share → AppVerifier**.
4. Tap **Verify from clipboard** and check for **SUCCESS**.

Package name and certificate SHA-256 fingerprint:

\`\`\`text
$BROWSER_PACKAGE
$CERT_FINGERPRINT
\`\`\`

APK SHA-256:

\`\`\`text
$EXPECTED_BROWSER_SHA
\`\`\`

Source archive SHA-256:

\`\`\`text
$SOURCE_SHA
\`\`\`

## Assets

- \`Graphite-$VERSION-arm64-v8a.apk\`
- \`graphite-$VERSION-source.tar.xz\`
- \`release-manifest.json\`
- \`RELEASE-NOTES.md\`
- \`SHA256SUMS\`
- Source code (zip/tar.gz), generated by GitHub for tag v$VERSION

## Verification

The manifest and checksums bind the APK, source archive and release notes to
the build commit. Verify the downloaded files before installing:

\`\`\`sh
sha256sum -c SHA256SUMS
scripts/verify-published-release.sh <release-dir> v$VERSION
\`\`\`

This release is signed with the production certificate. Verify the certificate
fingerprint above before installing.
EOF

# Verify the actual files that will be published, not a copy elsewhere.
GRAPHITE_DIST_DIR="$RELEASE_DIR" \
GRAPHITE_RESULTS_DIR="$RESULTS_DIR" \
GRAPHITE_SOURCE_ARCHIVE="$SOURCE_TAR" \
    "$ROOT/scripts/verify-release.sh"

(cd "$RELEASE_DIR" && \
    sha256sum ./*.apk ./*.tar.xz ./release-manifest.json ./RELEASE-NOTES.md \
        > SHA256SUMS && \
    sha256sum -c SHA256SUMS)

info "release prepared at $RELEASE_DIR"
ls -lh "$RELEASE_DIR"
warn "nothing has been published; review and use scripts/publish-release.sh explicitly"
