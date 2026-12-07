#!/usr/bin/env bash
# Record a distributed Graphite release in the public security history.
# Called after GitHub publication, or manually with an explicit timestamp.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

VERSION=${1:-}
[[ -n $VERSION ]] || die "usage: $0 <graphite-version> [--chrome-version X] [--vanadium-tag Y] [--notes TEXT]"

CHROME_VERSION=""
VANADIUM_TAG=""
NOTES=""
BUILD_STATUS="success"
TEST_STATUS="untested"
shift
while [[ $# -gt 0 ]]; do
    case "$1" in
        --chrome-version) CHROME_VERSION=$2; shift 2 ;;
        --vanadium-tag) VANADIUM_TAG=$2; shift 2 ;;
        --notes) NOTES=$2; shift 2 ;;
        --build-status) BUILD_STATUS=$2; shift 2 ;;
        --test-status) TEST_STATUS=$2; shift 2 ;;
        *) die "unknown argument: $1" ;;
    esac
done

ARGS=(--version "$VERSION" --build-status "$BUILD_STATUS" --test-status "$TEST_STATUS")
[[ -n $CHROME_VERSION ]] && ARGS+=(--chrome-version "$CHROME_VERSION")
[[ -n $VANADIUM_TAG ]] && ARGS+=(--vanadium-tag "$VANADIUM_TAG")
[[ -n $NOTES ]] && ARGS+=(--notes "$NOTES")
[[ -f "$ROOT/dist/release-manifest.json" ]] && ARGS+=(--manifest "$ROOT/dist/release-manifest.json")

python3 "$ROOT/scripts/history.py" record "${ARGS[@]}"

info "history updated; review and commit data/ and SECURITY-UPDATE-HISTORY.md"
