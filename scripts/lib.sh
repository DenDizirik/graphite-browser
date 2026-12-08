#!/usr/bin/env bash
# Shared helpers for Graphite build and release scripts.
# This file is sourced, not executed.

set -o errexit
set -o nounset
set -o pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
BUILD_DIR=${GRAPHITE_BUILD_DIR:-"$ROOT/build"}
VANADIUM_DIR="$BUILD_DIR/vanadium"
CHROMIUM_DIR="$VANADIUM_DIR/src"
OUT_DIR=${GRAPHITE_OUT_DIR:-"$CHROMIUM_DIR/out/Graphite"}
RESULTS_DIR=${GRAPHITE_RESULTS_DIR:-"$BUILD_DIR/state"}
DIST_DIR=${GRAPHITE_DIST_DIR:-"$ROOT/dist"}
WORK_HOME=${GRAPHITE_WORK_HOME:-"$ROOT/.build-home"}
UPSTREAM_CONFIG="$ROOT/config/upstream.json"
DEPOT_TOOLS_DIR=${DEPOT_TOOLS_DIR:-"$ROOT/depot_tools"}

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

info() {
    printf '==> %s\n' "$*" >&2
}

warn() {
    printf 'warning: %s\n' "$*" >&2
}

need() {
    command -v "$1" >/dev/null 2>&1 || die "required command not found: $1"
}

json_get() {
    # json_get <dotted.path>; prints a scalar from config/upstream.json
    python3 - "$UPSTREAM_CONFIG" "$1" <<'PY'
import json
import sys

path = sys.argv[2].split(".")
with open(sys.argv[1], encoding="utf-8") as handle:
    value = json.load(handle)
for part in path:
    value = value[part]
if value is None:
    raise SystemExit(f"unset value: {sys.argv[2]}")
print(value)
PY
}

sha256_file() {
    sha256sum "$1" | cut -d' ' -f1
}

state_value() {
    python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' "$@"
}

repo_is_git() {
    git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1
}

repo_commit() {
    if repo_is_git; then
        git -C "$ROOT" rev-parse HEAD
    elif [[ -f "$ROOT/SOURCE-IDENTITY.json" ]]; then
        python3 - "$ROOT/SOURCE-IDENTITY.json" <<'PY'
import json
import sys
with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle).get("repository_commit", "unknown"))
PY
    else
        printf 'unknown\n'
    fi
}

require_clean_tree() {
    local dir=$1
    local status
    status=$(git -C "$dir" status --porcelain --ignore-submodules=all) \
        || die "could not inspect $dir"
    if [[ -n $status ]]; then
        die "$dir has uncommitted changes; refusing to continue"
    fi
}

lock_build() {
    need flock
    mkdir -p "$BUILD_DIR"
    local lock
    lock="$(realpath "$BUILD_DIR")/.build.lock"
    if [[ -n ${GRAPHITE_LOCK_FD:-} && $(readlink "/proc/$$/fd/$GRAPHITE_LOCK_FD") == "$lock" ]]; then
        return
    fi
    exec {GRAPHITE_LOCK_FD}>>"$lock"
    flock -n "$GRAPHITE_LOCK_FD" || die "another Graphite operation holds $lock"
    export GRAPHITE_LOCK_FD
}

source_state() {
    python3 "$ROOT/scripts/source-state.py" "$ROOT" "$BUILD_DIR" "$@"
}

toolchain_identity() {
    (
        cd "$CHROMIUM_DIR"
        sha256sum third_party/llvm-build/Release+Asserts/cr_build_revision \
            third_party/rust-toolchain/VERSION third_party/jdk/current/release \
            third_party/android_sdk/public/build-tools/*/source.properties \
            third_party/android_sdk/public/platforms/*/source.properties
    )
}

require_pinned_checkout() {
    local dir=$1 expected=$2 label=$3 actual
    actual=$(git -C "$dir" rev-parse HEAD)
    [[ $actual == "$expected" ]] || die "$label is at $actual, expected $expected"
}

path_inside_build() {
    local path=$1
    case "$path" in
        "$BUILD_DIR"/*) return 0 ;;
        *) return 1 ;;
    esac
}

if [[ -d $DEPOT_TOOLS_DIR ]]; then
    export PATH="$DEPOT_TOOLS_DIR:$PATH"
fi

export GRAPHITE_BUILD_DIR="$BUILD_DIR"
export GRAPHITE_OUT_DIR="$OUT_DIR"
