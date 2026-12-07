#!/usr/bin/env bash
# Build and verify development APKs for the maintainer-reviewed pin.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

case "${1:-}" in
    '') ;;
    --clean) ;;
    *) die "usage: $0 [--clean]" ;;
esac
(( $# <= 1 )) || die "usage: $0 [--clean]"

lock_build
export GRAPHITE_JOBS=${GRAPHITE_JOBS:-12}
export GRAPHITE_USE_SISO=${GRAPHITE_USE_SISO:-false}
START=$(date -u +%FT%TZ)
TAG=$(json_get vanadium.tag)
mkdir -p "$BUILD_DIR/state"
PHASE=fetch
trap 'status=$?; printf "%s\t%s\t%s\t%s\t%s\t%s\n" "$START" "$TAG" "${1:-incremental}" "$PHASE" "$SECONDS" "$status" >> "$BUILD_DIR/state/update-times.tsv"' EXIT
"$ROOT/scripts/fetch-upstream.sh"

if [[ ${1:-} == --clean ]]; then
    mkdir -p "$CHROMIUM_DIR/out"
    GRAPHITE_OUT_DIR=$(mktemp -d "$CHROMIUM_DIR/out/Graphite-verify.XXXXXXXX")
    export GRAPHITE_OUT_DIR
    export GRAPHITE_RESULTS_DIR="$GRAPHITE_OUT_DIR/state"
    export GRAPHITE_DIST_DIR="$GRAPHITE_OUT_DIR/dist"
    info "clean verification output: $GRAPHITE_OUT_DIR"
fi

PHASE=build
"$ROOT/scripts/dev-keystore.sh"
export GRAPHITE_KEYSTORE=${GRAPHITE_DEV_KEYSTORE:-"$ROOT/keys/dev.keystore"}
export GRAPHITE_KEY_ALIAS=${GRAPHITE_DEV_KEY_ALIAS:-graphite-dev}
export GRAPHITE_KEY_PASS_FILE="$ROOT/keys/dev.pass"
export GRAPHITE_ALLOW_DEV_KEY=1
"$ROOT/scripts/build.sh"
PHASE=sign
"$ROOT/scripts/sign-apks.sh"
PHASE=verify
"$ROOT/tests/static-checks.sh"
