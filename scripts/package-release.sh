#!/usr/bin/env bash
# Prepare a release directory: signed APKs, checksums, manifest, source bundle
# and release notes. This does NOT publish anything.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[[ -f "$RESULTS_DIR/last-build.json" ]] || die "no completed build"
"$ROOT/scripts/verify-release.sh"

VERSION=$(python3 - "$RESULTS_DIR/last-build.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle)["version_name"])
PY
)
DIST="$DIST_DIR"
RELEASE_DIR="$DIST/graphite-$VERSION"
mkdir -p "$RELEASE_DIR"

BROWSER="$DIST/Graphite-$VERSION-arm64-v8a.apk"
[[ -f $BROWSER ]] \
    || die "signed browser APK for $VERSION is missing; run scripts/sign-apks.sh"

cp "$BROWSER" "$RELEASE_DIR/"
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
if [[ -d "$ROOT/docs" ]]; then
    cp -a "$ROOT"/docs "$SOURCE_STAGE/docs"
fi
cp "$ROOT"/README.md "$ROOT"/LICENSE "$ROOT"/NOTICE "$SOURCE_STAGE/"
cp -a "$ROOT"/LICENSES "$SOURCE_STAGE/"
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
Vanadium Config: $(json_get vanadium_config.version_code), SHA-256 $(json_get vanadium_config.sha256)
  $(json_get vanadium_config.url)
  APK signer certificate SHA-256: $(json_get vanadium_config.cert_sha256)

To rebuild, run scripts/fetch-upstream.sh and scripts/build.sh with network
access to chromium.googlesource.com, github.com/GrapheneOS/Vanadium and
apps.grapheneos.org.
EOF
tar -C "$SOURCE_STAGE" -cJf "$RELEASE_DIR/graphite-$VERSION-source.tar.xz" .
rm -rf "$SOURCE_STAGE"

# Release notes are intentionally short; edit before publishing if needed.
NOTES="$RELEASE_DIR/RELEASE-NOTES.md"
cat > "$NOTES" <<EOF
Graphite $VERSION

Production-signed single-APK release. See README.md for download and update-delay details.
EOF

(cd "$RELEASE_DIR" && sha256sum *.apk *.tar.xz > SHA256SUMS && sha256sum -c SHA256SUMS)

info "release prepared at $RELEASE_DIR"
ls -lh "$RELEASE_DIR"
warn "nothing has been published; review and use scripts/publish-release.sh explicitly"
