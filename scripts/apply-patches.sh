#!/usr/bin/env bash
# Apply Vanadium patches, then Graphite patches, with strict failure handling.
# A failed patch aborts the whole series; nothing is skipped or weakened.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
lock_build

VANADIUM_ONLY=0
for arg in "$@"; do
    case "$arg" in
        --vanadium-only) VANADIUM_ONLY=1 ;;
        *) die "unknown argument: $arg" ;;
    esac
done

[[ -d $CHROMIUM_DIR/.git ]] || die "Chromium checkout missing: $CHROMIUM_DIR"
need git

STATE_DIR="$BUILD_DIR/state"
STATE_FILE="$STATE_DIR/patches.json"
mkdir -p "$STATE_DIR"

PATCHED_HEAD=""
PATCH_LAYER=""
if [[ -f $STATE_FILE ]]; then
    mapfile -t STATE < <(python3 - "$STATE_FILE" <<'PY'
import json
import sys
with open(sys.argv[1], encoding="utf-8") as handle:
    data = json.load(handle)
print(data.get("patched_head", ""))
print(data.get("layer", ""))
PY
)
    PATCHED_HEAD=${STATE[0]:-}
    PATCH_LAYER=${STATE[1]:-}
fi

CURRENT_HEAD=$(git -C "$CHROMIUM_DIR" rev-parse HEAD)
PINNED_HEAD=$(json_get chromium.commit)

if [[ -n $PATCHED_HEAD && $CURRENT_HEAD != "$PATCHED_HEAD" ]]; then
    die "recorded patch HEAD $PATCHED_HEAD does not match checkout $CURRENT_HEAD"
fi

if [[ $PATCH_LAYER == graphite ]]; then
    info "both patch layers are already applied at $CURRENT_HEAD"
    exit 0
fi

if (( VANADIUM_ONLY )) && [[ $PATCH_LAYER == vanadium ]]; then
    info "Vanadium layer already applied at $CURRENT_HEAD"
    exit 0
fi

if [[ $PATCH_LAYER == vanadium ]]; then
    info "Vanadium layer already applied; continuing with Graphite patches"
else
    require_clean_tree "$CHROMIUM_DIR"

    if [[ $CURRENT_HEAD != "$PINNED_HEAD" ]]; then
        die "Chromium HEAD is $CURRENT_HEAD, expected pinned $PINNED_HEAD; refusing to apply patches"
    fi

    VANADIUM_PATCHES=("$VANADIUM_DIR"/patches/*.patch)
    [[ ${#VANADIUM_PATCHES[@]} -eq $(json_get vanadium.patch_count) ]] \
        || die "unexpected Vanadium patch count"

    info "applying ${#VANADIUM_PATCHES[@]} Vanadium patches"
    if ! git -C "$CHROMIUM_DIR" am --whitespace=nowarn --keep-non-patch "${VANADIUM_PATCHES[@]}"; then
        git -C "$CHROMIUM_DIR" am --abort || true
        die "Vanadium patch application failed; no patch was skipped"
    fi
fi

if (( VANADIUM_ONLY )); then
    python3 - "$STATE_FILE" "$(git -C "$CHROMIUM_DIR" rev-parse HEAD)" <<'PY'
import json
import os
import sys
with open(sys.argv[1] + ".tmp", "w", encoding="utf-8") as handle:
    json.dump({"patched_head": sys.argv[2], "layer": "vanadium"}, handle, indent=2)
    handle.write("\n")
os.replace(sys.argv[1] + ".tmp", sys.argv[1])
PY
    info "Vanadium layer applied"
    exit 0
fi

SERIES="$ROOT/patches/series"
if [[ -f $SERIES ]]; then
    mapfile -t GRAPHITE_PATCHES < <(grep -vE '^[[:space:]]*(#|$)' "$SERIES")
else
    GRAPHITE_PATCHES=()
fi

if [[ -f "$ROOT/patches/SHA256SUMS" ]]; then
    (cd "$ROOT/patches" && sha256sum -c --quiet SHA256SUMS) \
        || die "Graphite patch checksums do not match"
fi

if [[ ${#GRAPHITE_PATCHES[@]} -gt 0 ]]; then
    info "applying ${#GRAPHITE_PATCHES[@]} Graphite patches"
    ABS_PATCHES=()
    for name in "${GRAPHITE_PATCHES[@]}"; do
        [[ -f "$ROOT/patches/$name" ]] || die "missing Graphite patch: $name"
        ABS_PATCHES+=("$ROOT/patches/$name")
    done
    if ! git -C "$CHROMIUM_DIR" am --whitespace=nowarn --keep-non-patch "${ABS_PATCHES[@]}"; then
        git -C "$CHROMIUM_DIR" am --abort || true
        die "Graphite patch application failed; no patch was skipped"
    fi
else
    warn "no Graphite patches listed in patches/series"
fi

python3 - "$STATE_FILE" "$(git -C "$CHROMIUM_DIR" rev-parse HEAD)" <<'PY'
import json
import os
import sys
with open(sys.argv[1] + ".tmp", "w", encoding="utf-8") as handle:
    json.dump({"patched_head": sys.argv[2], "layer": "graphite"}, handle, indent=2)
    handle.write("\n")
os.replace(sys.argv[1] + ".tmp", sys.argv[1])
PY

info "all patches applied at $(git -C "$CHROMIUM_DIR" rev-parse --short HEAD)"
