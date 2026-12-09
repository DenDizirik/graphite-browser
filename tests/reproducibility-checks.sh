#!/usr/bin/env bash
# Positive/negative tests for verify-build-reproducibility.sh using dummy
# outputs. These do not replace a real clean-build comparison.
source "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib.sh"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
A="$TMP/a"
B="$TMP/b"
for dir in "$A" "$B"; do
    mkdir -p "$dir/lib.unstripped" "$dir/apks"
    printf 'chrome\n' > "$dir/lib.unstripped/libchrome.so"
    printf 'linker\n' > "$dir/lib.unstripped/libchromium_android_linker.so"
    printf 'apk\n' > "$dir/apks/VanadiumBrowser.apk"
done

"$ROOT/scripts/verify-build-reproducibility.sh" "$A" "$B" >"$TMP/ok.log" 2>&1 \
    || die "identical dummy outputs were rejected"
grep -q 'byte-identical' "$TMP/ok.log" \
    || die "identical output did not report success"

if "$ROOT/scripts/verify-build-reproducibility.sh" "$A" "$A" >"$TMP/same.log" 2>&1; then
    die "same canonical build path was accepted"
fi
grep -q 'same directory' "$TMP/same.log" \
    || die "same canonical build path was not identified"

printf 'different\n' > "$B/lib.unstripped/libchrome.so"
if "$ROOT/scripts/verify-build-reproducibility.sh" "$A" "$B" >"$TMP/fail.log" 2>&1; then
    die "different native library was accepted"
fi
grep -q 'libchrome.so differs' "$TMP/fail.log" \
    || die "different native library was not identified"

rm -f "$B/lib.unstripped/libchrome.so"
if "$ROOT/scripts/verify-build-reproducibility.sh" "$A" "$B" >"$TMP/missing.log" 2>&1; then
    die "missing native library was accepted"
fi
grep -q 'missing lib.unstripped/libchrome.so' "$TMP/missing.log" \
    || die "missing native library was not identified"

info "build reproducibility checker cases passed"
