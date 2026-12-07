#!/usr/bin/env bash
# Inspect compiled APK/native artifacts for evidence of hardening. This is
# artifact evidence, not a runtime test.

source "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib.sh"

DIST="$ROOT/dist"
APK=${1:-$(find "$DIST" -maxdepth 1 -name 'Graphite-*-arm64-v8a.apk' | head -1)}
[[ -n $APK && -f $APK ]] || die "signed browser APK not found"

OUT="$ROOT/dist/artifact-inspection.txt"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

echo "APK: $APK" > "$OUT"
echo "SHA256: $(sha256sum "$APK" | cut -d' ' -f1)" >> "$OUT"
unzip -q "$APK" 'lib/arm64-v8a/*' -d "$TMP"
LIB=$(find "$TMP/lib/arm64-v8a" -type f -name 'libchrome.so' -o -name 'libmonochrome.so' | head -1)
[[ -n $LIB ]] || die "Chromium native library not found in APK"

{
    echo
    echo "## ELF header"
    readelf -h "$LIB"
    echo
    echo "## GNU property notes (BTI/PAC)"
    readelf -n "$LIB" 2>/dev/null | grep -A3 -i "AArch64\|properties" || true
    echo
    echo "## Dynamic hardening"
    readelf -dW "$LIB" 2>/dev/null | grep -E 'BIND_NOW|FLAGS|RELRO' || true
    echo
    echo "## Selected symbols"
    readelf -sW "$LIB" 2>/dev/null | grep -E '__cfi_check|__cfi_slowpath|__stack_chk_fail|__stack_chk_guard' | head -20 || true
    echo
    echo "## PartitionAlloc / MTE strings"
    strings "$LIB" | grep -iE 'PartitionAlloc:.*(MTE|memory tagging)|MemoryTagging' | head -10 || true
} >> "$OUT"

info "artifact inspection written to $OUT"
sed -n '1,80p' "$OUT"
