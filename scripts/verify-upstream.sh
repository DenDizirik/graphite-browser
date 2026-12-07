#!/usr/bin/env bash
# Verify that the pinned upstream sources and patch series are authentic and
# unmodified. This script never repairs or replaces anything.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

ONLINE=0
VANADIUM_ONLY=0
for arg in "$@"; do
    case "$arg" in
        --online) ONLINE=1 ;;
        --vanadium-only) VANADIUM_ONLY=1 ;;
        *) die "unknown argument: $arg" ;;
    esac
done

[[ -d $VANADIUM_DIR/.git ]] || die "Vanadium checkout missing: $VANADIUM_DIR"
need git
need python3
need sha256sum
need curl
need ssh-keygen

TAG=$(json_get vanadium.tag)
TAG_OBJECT=$(json_get vanadium.tag_object)
COMMIT=$(json_get vanadium.commit)
PATCH_COUNT=$(json_get vanadium.patch_count)
PATCH_HASH=$(json_get vanadium.patch_series_sha256)
ARGS_HASH=$(json_get vanadium.args_gn_sha256)
GCLIENT_HASH=$(json_get vanadium.gclient_sha256)
SIGNERS_URL=$(json_get authenticity.grapheneos_allowed_signers_url)
SIGNERS_HASH=$(json_get authenticity.grapheneos_allowed_signers_sha256)

info "verifying Vanadium tag $TAG"

# A local tag still has to pass the pinned object and signature checks.
if ! git -C "$VANADIUM_DIR" show-ref --verify --quiet "refs/tags/$TAG"; then
    git -C "$VANADIUM_DIR" fetch --quiet --depth 1 "$(json_get vanadium.repository)" \
        "refs/tags/$TAG:refs/tags/$TAG"
fi

ACTUAL_TAG_OBJECT=$(git -C "$VANADIUM_DIR" rev-parse "$TAG^{tag}" 2>/dev/null) \
    || die "Vanadium tag $TAG is not an annotated tag"
[[ $ACTUAL_TAG_OBJECT == "$TAG_OBJECT" ]] \
    || die "Vanadium tag object is $ACTUAL_TAG_OBJECT, expected $TAG_OBJECT"

ACTUAL_COMMIT=$(git -C "$VANADIUM_DIR" rev-parse "$TAG^{commit}")
[[ $ACTUAL_COMMIT == "$COMMIT" ]] \
    || die "Vanadium tag points to $ACTUAL_COMMIT, expected $COMMIT"
require_pinned_checkout "$VANADIUM_DIR" "$COMMIT" Vanadium
git -C "$VANADIUM_DIR" diff --quiet HEAD -- \
    || die "Vanadium checkout has tracked modifications"
[[ -z $(git -C "$VANADIUM_DIR" ls-files --others -- patches subprojects_patches tools) ]] \
    || die "Vanadium patch or hook directories have untracked files"

mkdir -p "$WORK_HOME"
SIGNERS_FILE="$WORK_HOME/grapheneos_allowed_signers"
if [[ ! -f $SIGNERS_FILE ]]; then
    info "downloading GrapheneOS allowed signers"
    curl -fsSL --proto '=https' --tlsv1.2 "$SIGNERS_URL" -o "$SIGNERS_FILE.tmp"
    mv "$SIGNERS_FILE.tmp" "$SIGNERS_FILE"
fi
ACTUAL_SIGNERS_HASH=$(sha256_file "$SIGNERS_FILE")
[[ $ACTUAL_SIGNERS_HASH == "$SIGNERS_HASH" ]] \
    || die "GrapheneOS allowed-signers file changed (got $ACTUAL_SIGNERS_HASH); review and re-pin before proceeding"

git -C "$VANADIUM_DIR" -c gpg.ssh.allowedSignersFile="$SIGNERS_FILE" verify-tag "$TAG" \
    || die "Vanadium tag signature verification failed"

COUNT=$(find "$VANADIUM_DIR/patches" -maxdepth 1 -name '*.patch' -type f | wc -l)
[[ $COUNT -eq $PATCH_COUNT ]] \
    || die "Vanadium patch count is $COUNT, expected $PATCH_COUNT"

ACTUAL_PATCH_HASH=$(cd "$VANADIUM_DIR" && sha256sum patches/*.patch | sha256sum | cut -d' ' -f1)
[[ $ACTUAL_PATCH_HASH == "$PATCH_HASH" ]] \
    || die "Vanadium patch series hash mismatch; upstream tree was modified"

[[ $(sha256_file "$VANADIUM_DIR/args.gn") == "$ARGS_HASH" ]] \
    || die "Vanadium args.gn hash mismatch"
[[ $(sha256_file "$VANADIUM_DIR/.gclient") == "$GCLIENT_HASH" ]] \
    || die "Vanadium .gclient hash mismatch"

if (( ONLINE )); then
    info "checking remote tag identity"
    REMOTE=$(git ls-remote "$(json_get vanadium.repository)" "refs/tags/$TAG")
    [[ $(awk '{print $1}' <<<"$REMOTE") == "$TAG_OBJECT" ]] \
        || die "remote Vanadium tag no longer points to the pinned tag object"
fi

info "Vanadium verification passed"

(( VANADIUM_ONLY == 0 )) || exit 0

if [[ ! -d $CHROMIUM_DIR/.git ]]; then
    die "Chromium checkout missing: $CHROMIUM_DIR"
fi

CHROMIUM_COMMIT=$(json_get chromium.commit)
git -C "$CHROMIUM_DIR" cat-file -e "$CHROMIUM_COMMIT^{commit}" \
    || die "pinned Chromium commit is missing from the checkout"
# The checkout legitimately advances when patch commits are applied. Verify
# that the pinned commit is an ancestor and that no unrelated base is used.
git -C "$CHROMIUM_DIR" merge-base --is-ancestor "$CHROMIUM_COMMIT" HEAD \
    || die "pinned Chromium commit is not an ancestor of the current checkout"

if (( ONLINE )); then
    CHROMIUM_TAG=$(json_get chromium.tag)
    REMOTE=$(git ls-remote --tags "$(json_get chromium.repository)" "refs/tags/$CHROMIUM_TAG")
    [[ $(awk '{print $1}' <<<"$REMOTE") == "$CHROMIUM_COMMIT" ]] \
        || die "Chromium tag $CHROMIUM_TAG does not point to the pinned commit"
fi

info "Chromium verification passed"
