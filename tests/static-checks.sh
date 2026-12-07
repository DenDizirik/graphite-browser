#!/usr/bin/env bash
# Static regression checks that do not require a device.
# These checks supplement, and never replace, runtime verification.

source "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib.sh"

[[ -f "$OUT_DIR/args.gn" ]] || die "args.gn missing; build first"
FAIL=0

check_args() {
    local expected=$1
    if ! grep -qE "^${expected}$" "$OUT_DIR/args.gn"; then
        printf 'FAIL: args.gn missing: %s\n' "$expected" >&2
        FAIL=1
    else
        printf 'ok: args.gn %s\n' "$expected"
    fi
}

check_args 'is_official_build = true'
check_args 'is_cfi = true'
check_args 'use_cfi_cast = true'
check_args 'target_cpu = "arm64"'
check_args 'enable_android_secondary_abi = false'
check_args 'is_debug = false'
check_args 'v8_enable_drumbrake = true'

# The compiler config must still contain Vanadium's hardening flags.
COMPILER_GN="$CHROMIUM_DIR/vanadium/chromium_src/build/config/BUILD.gn"
UPSTREAM_COMPILER_GN="$CHROMIUM_DIR/build/config/compiler/BUILD.gn"
[[ -f $COMPILER_GN ]] || die "Vanadium compiler config missing"
[[ -f $UPSTREAM_COMPILER_GN ]] || die "upstream compiler config missing"
for flag in \
    '-fstack-clash-protection' \
    '-fwrapv' \
    '-ftrivial-auto-var-init=zero' \
    '-fstack-protector-strong'; do
    if grep -q -- "$flag" "$COMPILER_GN" "$UPSTREAM_COMPILER_GN"; then
        printf 'ok: compiler flag %s\n' "$flag"
    else
        printf 'FAIL: compiler flag missing: %s\n' "$flag" >&2
        FAIL=1
    fi
done

# The dynamic-code seccomp patch must be present in source.
if grep -q 'RestrictMmapFlagsNoWX' "$CHROMIUM_DIR/sandbox/linux/seccomp-bpf-helpers/syscall_parameters_restrictions.cc"; then
    printf 'ok: dynamic-code seccomp restrictions present\n'
else
    printf 'FAIL: dynamic-code seccomp restrictions missing\n' >&2
    FAIL=1
fi

"$ROOT/scripts/verify-release.sh" || FAIL=1

if (( FAIL )); then
    die "static regression checks failed"
fi
info "static regression checks passed; runtime checks are still required"
