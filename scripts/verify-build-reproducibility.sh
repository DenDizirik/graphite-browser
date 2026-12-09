#!/usr/bin/env bash
# Compare two unsigned build outputs for byte-for-byte reproducibility.
# This compares native libraries and the unsigned APK; signed APKs are not
# compared because signing output is a separate concern.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

A=${1:-}
B=${2:-}
[[ -n $A && -n $B && -d $A && -d $B ]] \
    || die "usage: $0 <build-output-a> <build-output-b>"

need sha256sum
need realpath
A_REAL=$(realpath "$A")
B_REAL=$(realpath "$B")
[[ $A_REAL != "$B_REAL" ]] \
    || die "build-output paths resolve to the same directory; use two independent builds"

FILES=(
    "lib.unstripped/libchrome.so"
    "lib.unstripped/libchromium_android_linker.so"
    "apks/VanadiumBrowser.apk"
)

FAIL=0
for relative in "${FILES[@]}"; do
    left="$A/$relative"
    right="$B/$relative"
    if [[ ! -f $left || ! -f $right ]]; then
        printf 'FAIL: missing %s in one build output\n' "$relative" >&2
        FAIL=1
        continue
    fi
    left_hash=$(sha256_file "$left")
    right_hash=$(sha256_file "$right")
    if [[ $left_hash == "$right_hash" ]]; then
        printf 'ok: %s %s\n' "$relative" "$left_hash"
    else
        printf 'FAIL: %s differs (%s != %s)\n' "$relative" "$left_hash" "$right_hash" >&2
        FAIL=1
    fi
done

if (( FAIL )); then
    die "build outputs are not byte-identical"
fi
info "unsigned native/APK outputs are byte-identical"
