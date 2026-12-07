#!/usr/bin/env bash
# Prepare a release directory: signed APKs, checksums, manifest, source bundle
# and release notes. This does NOT publish anything.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[[ -f "$BUILD_DIR/state/last-build.json" ]] || die "no completed build"
"$ROOT/scripts/verify-release.sh"

VERSION=$(python3 - "$BUILD_DIR/state/last-build.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle)["version_name"])
PY
)
DIST="$ROOT/dist"
RELEASE_DIR="$DIST/graphite-$VERSION"
mkdir -p "$RELEASE_DIR"

BROWSER="$DIST/Graphite-$VERSION-arm64-v8a.apk"
CONFIG="$DIST/GraphiteConfig-$VERSION.apk"
[[ -f $BROWSER && -f $CONFIG ]] \
    || die "signed APKs for $VERSION are missing; run scripts/sign-apks.sh"

cp "$BROWSER" "$RELEASE_DIR/"
cp "$CONFIG" "$RELEASE_DIR/"
cp "$DIST/release-manifest.json" "$RELEASE_DIR/"
cp "$DIST/SHA256SUMS" "$RELEASE_DIR/"
(cd "$RELEASE_DIR" && sha256sum -c SHA256SUMS)

# Source bundle for the GPL-covered downstream modifications. The complete
# Chromium source is fetched from the exact upstream commits in
# config/upstream.json; this bundle contains every local modification plus the
# build scripts needed to reproduce the binary.
SOURCE_STAGE="$RELEASE_DIR/.source"
mkdir -p "$SOURCE_STAGE"
cp -a "$ROOT"/patches "$SOURCE_STAGE/graphite-patches"
cp -a "$ROOT"/args "$SOURCE_STAGE/args"
cp -a "$ROOT"/scripts "$SOURCE_STAGE/scripts"
cp -a "$ROOT"/tests "$SOURCE_STAGE/tests"
cp -a "$ROOT"/config "$SOURCE_STAGE/config"
cp -a "$ROOT"/branding "$SOURCE_STAGE/branding"
cp "$ROOT"/README.md "$ROOT"/LICENSE "$ROOT"/LICENSE.GPL-2.0 \
   "$ROOT"/LICENSE.Apache-2.0-note "$ROOT"/LICENSE.FTL-note \
   "$ROOT"/LICENSE.WebView-note "$ROOT"/BUILDING.md \
   "$ROOT"/RELEASE-CHECKLIST.md "$ROOT"/SECURITY-MITIGATIONS.md \
   "$ROOT"/THIRD_PARTY-NOTICES.md \
   "$SOURCE_STAGE/" 2>/dev/null || true
mkdir -p "$SOURCE_STAGE/upstream-vanadium"
cp -a "$VANADIUM_DIR"/patches "$SOURCE_STAGE/upstream-vanadium/patches"
if [[ -d "$CHROMIUM_DIR/vanadium/android_config/filter_lists" ]]; then
    cp -a "$CHROMIUM_DIR/vanadium/android_config/filter_lists" \
        "$SOURCE_STAGE/filter-lists"
fi
cp "$VANADIUM_DIR"/args.gn "$VANADIUM_DIR"/.gclient \
   "$VANADIUM_DIR"/LICENSE "$VANADIUM_DIR"/LICENSE.GPL-2.0 \
   "$VANADIUM_DIR"/LICENSE.Apache-2.0-note "$VANADIUM_DIR"/LICENSE.FTL-note \
   "$VANADIUM_DIR"/LICENSE.WebView-note "$SOURCE_STAGE/upstream-vanadium/"
cat > "$SOURCE_STAGE/SOURCE-OFFER.txt" <<EOF
Graphite $VERSION corresponding source

This archive contains all Graphite and Vanadium patches and the scripts needed to
build the released APK. It also records the exact Chromium and Vanadium commits
in config/upstream.json.

Chromium: $(json_get chromium.commit)
Vanadium: $(json_get vanadium.commit) (signed tag $(json_get vanadium.tag))

To rebuild, follow BUILDING.md and run scripts/fetch-upstream.sh with network
access to chromium.googlesource.com and github.com/GrapheneOS/Vanadium.
EOF
tar -C "$SOURCE_STAGE" -cJf "$RELEASE_DIR/graphite-$VERSION-source.tar.xz" .
rm -rf "$SOURCE_STAGE"

# Release notes are the matching CHANGELOG section if present, otherwise a
# short generated summary. Maintainers may edit the file before publishing.
NOTES="$RELEASE_DIR/RELEASE-NOTES.md"
python3 - "$ROOT/CHANGELOG.md" "$NOTES" "$VERSION" <<'PY'
import pathlib
import re
import sys

changelog = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
version = sys.argv[3]
pattern = re.compile(rf"^## \[?{re.escape(version)}\]?.*?$(.*?)(?=^## |\Z)", re.M | re.S)
match = pattern.search(changelog)
if match:
    body = match.group(1).strip()
else:
    body = "See SECURITY-UPDATE-HISTORY.md for upstream and delay details."
pathlib.Path(sys.argv[2]).write_text(body + "\n", encoding="utf-8")
PY

(cd "$RELEASE_DIR" && sha256sum *.apk *.tar.xz > SHA256SUMS && sha256sum -c SHA256SUMS)

info "release prepared at $RELEASE_DIR"
ls -lh "$RELEASE_DIR"
warn "nothing has been published; review and use scripts/publish-release.sh explicitly"
