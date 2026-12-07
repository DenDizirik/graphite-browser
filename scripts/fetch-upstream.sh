#!/usr/bin/env bash
# Prepare the approved Vanadium/Chromium pin in a persistent checkout.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

JOBS=${GRAPHITE_SYNC_JOBS:-8}
ADOPT=0
for arg in "$@"; do
    case "$arg" in
        --jobs=*) JOBS=${arg#*=} ;;
        --adopt-existing) ADOPT=1 ;;
        *) die "unknown argument: $arg" ;;
    esac
done
[[ $JOBS =~ ^[1-9][0-9]*$ ]] || die "sync jobs must be a positive integer"

need git
need python3
need gclient
lock_build

TAG=$(json_get vanadium.tag)
BASE=$(json_get chromium.commit)
CHROMIUM_TAG=$(json_get chromium.tag)
CHROMIUM_REPO=$(json_get chromium.repository)
KEY=$(source_state key)
STATE="$BUILD_DIR/state"
PATCHES="$STATE/patches.json"
READY="$STATE/sources.json"
PENDING="$STATE/pending-source-key"
mkdir -p "$STATE"
if [[ -f $PENDING && $(<"$PENDING") != "$KEY" ]]; then
    die "restore the pin and series for the interrupted update first"
fi

checkout_base() {
    if ! git -C "$CHROMIUM_DIR" cat-file -e "$BASE^{commit}" 2>/dev/null; then
        git -C "$CHROMIUM_DIR" fetch --depth 1 --no-tags "$CHROMIUM_REPO" "refs/tags/$CHROMIUM_TAG"
        [[ $(git -C "$CHROMIUM_DIR" rev-parse 'FETCH_HEAD^{commit}') == "$BASE" ]] \
            || die "Chromium tag differs from the pinned commit"
    fi
    git -C "$CHROMIUM_DIR" checkout --quiet --detach "$BASE"
}

if [[ ! -d $VANADIUM_DIR/.git ]]; then
    git clone --branch "$TAG" --depth 1 "$(json_get vanadium.repository)" "$VANADIUM_DIR"
else
    if ! git -C "$VANADIUM_DIR" show-ref --verify --quiet "refs/tags/$TAG"; then
        git -C "$VANADIUM_DIR" fetch --quiet --depth 1 "$(json_get vanadium.repository)" \
            "refs/tags/$TAG:refs/tags/$TAG"
    fi
    [[ $(git -C "$VANADIUM_DIR" rev-parse "refs/tags/$TAG^{tag}") == "$(json_get vanadium.tag_object)" ]] \
        || die "local Vanadium tag differs from the pin"
    git -C "$VANADIUM_DIR" checkout --quiet --detach "refs/tags/$TAG"
fi
"$ROOT/scripts/verify-upstream.sh" --vanadium-only

if [[ -f $READY && $(state_value "$READY" source_key) == "$KEY" ]]; then
    require_clean_tree "$CHROMIUM_DIR"
    if [[ -f $PENDING && $(<"$PENDING") == "$KEY" ]]; then
        # A previous invocation recorded the complete state before exiting.
        source_state previous
        rm -f "$PENDING" "$STATE/patch-mtimes.json"
    fi
    source_state verify
    info "pinned sources and both patch layers are already prepared"
    exit 0
fi
if (( ADOPT )); then
    [[ -f $PATCHES && ! -e $READY && ! -e $PENDING ]] \
        || die "adoption requires an existing legacy patch state"
    require_clean_tree "$CHROMIUM_DIR"
    "$ROOT/scripts/verify-upstream.sh"
    TOOLCHAIN=""
    if [[ -s $OUT_DIR/.ninja_log || -s $OUT_DIR/.siso_deps ]]; then
        TOOLCHAIN=$(toolchain_identity)
    fi
    source_state adopt
    if [[ -n $TOOLCHAIN ]]; then
        printf '%s\n' "$TOOLCHAIN" > "$OUT_DIR/.graphite-toolchain.tmp"
        mv "$OUT_DIR/.graphite-toolchain.tmp" "$OUT_DIR/.graphite-toolchain"
    fi
    info "verified and adopted the existing patched checkout"
    exit 0
fi

if [[ ! -f $PENDING ]]; then
    if [[ -f $READY ]]; then
        require_clean_tree "$CHROMIUM_DIR"
        source_state previous
        [[ $(state_value "$PATCHES" patched_head) == "$(state_value "$READY" patched_head)" ]] \
            || die "patch state differs from the previous prepared checkout"
        source_state save-mtimes
    elif [[ -f $PATCHES || -d $CHROMIUM_DIR/.git ]]; then
        die "existing checkout requires --adopt-existing with its original pin and series"
    fi
    printf '%s\n' "$KEY" > "$PENDING.tmp"
    mv "$PENDING.tmp" "$PENDING"
fi

if [[ ! -d $CHROMIUM_DIR/.git ]]; then
    git init --quiet "$CHROMIUM_DIR"
    git -C "$CHROMIUM_DIR" remote add origin "$CHROMIUM_REPO"
fi
HEAD_COMMIT=$(git -C "$CHROMIUM_DIR" rev-parse --verify HEAD 2>/dev/null || true)
require_clean_tree "$CHROMIUM_DIR"
if [[ -f $PATCHES && -f $READY &&
      $(state_value "$PATCHES" patched_head) == "$(state_value "$READY" patched_head)" ]]; then
    PREVIOUS_HEAD=$(state_value "$READY" patched_head)
    [[ $HEAD_COMMIT == "$PREVIOUS_HEAD" || $HEAD_COMMIT == "$BASE" ]] \
        || die "Chromium HEAD differs from the recorded previous and target revisions"
    git -C "$CHROMIUM_DIR" update-ref "refs/graphite/builds/$PREVIOUS_HEAD" "$PREVIOUS_HEAD"
    checkout_base
    rm "$PATCHES"
elif [[ ! -f $PATCHES ]]; then
    [[ -z $HEAD_COMMIT || $HEAD_COMMIT == "$BASE" ]] \
        || die "unrecorded Chromium HEAD; inspect the interrupted patch application"
    checkout_base
fi

"$ROOT/scripts/apply-patches.sh" --vanadium-only
if [[ $(state_value "$PATCHES" layer) == vanadium ]]; then
    info "synchronizing pinned dependencies in the existing checkout"
    # The signed .gclient file makes src unmanaged, so gclient reads DEPS
    # from the patched checkout and synchronizes its dependencies in place.
    (cd "$VANADIUM_DIR" && gclient sync --no-history --nohooks --delete_unversioned_trees -j "$JOBS")
    "$ROOT/scripts/verify-upstream.sh"
    info "running Chromium and Vanadium hooks"
    (cd "$VANADIUM_DIR" && gclient runhooks)
    source_state check-subprojects
    "$ROOT/scripts/apply-patches.sh"
fi
"$ROOT/scripts/verify-upstream.sh"
require_clean_tree "$CHROMIUM_DIR"
# Archive extractors can restore an input with an old mtime. Mark inputs
# replaced during this update as changed even if their archive mtime predates it.
find "$CHROMIUM_DIR" \( -name .git -o -path "$CHROMIUM_DIR/out" -o -path "$OUT_DIR" \) -prune -o \
    \( -type f -o -type l \) -cnewer "$PENDING" ! -newer "$PENDING" \
    -exec touch -ch -- {} +
if [[ -f $READY ]]; then
    source_state restore-mtimes
fi
[[ $(source_state key) == "$KEY" ]] || die "pin or patch series changed during source preparation"
source_state record
rm -f "$PENDING" "$STATE/patch-mtimes.json"
info "upstream sources are ready at $CHROMIUM_DIR"
