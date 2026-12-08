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

# Build-generated toolchain flags are stronger evidence than the GN source.
TOOLCHAIN="$OUT_DIR/toolchain.ninja"
[[ -f $TOOLCHAIN ]] || die "generated toolchain.ninja missing; build first"
for flag in \
    '-fsanitize=cfi-vcall' \
    '-fsanitize=cfi-derived-cast' \
    '-fsanitize=cfi-unrelated-cast' \
    '-flto=thin' \
    '-fwhole-program-vtables' \
    '-fstack-protector-strong' \
    '-fstack-clash-protection' \
    '-ftrivial-auto-var-init=zero' \
    '-fwrapv'; do
    if grep -q -- "$flag" "$TOOLCHAIN"; then
        printf 'ok: generated toolchain flag %s\n' "$flag"
    else
        printf 'FAIL: generated toolchain flag missing: %s\n' "$flag" >&2
        FAIL=1
    fi
done
if grep -q -- '-fno-sanitize=cfi' "$TOOLCHAIN"; then
    printf 'FAIL: generated toolchain disables CFI\n' >&2
    FAIL=1
else
    printf 'ok: no CFI-disabling override in generated toolchain\n'
fi

# CFI metadata in the linked binary, not just flags in a config file.
UNSTRIPPED="$OUT_DIR/lib.unstripped/libchrome.so"
if [[ -f $UNSTRIPPED ]]; then
    TYPEIDS=$(nm "$UNSTRIPPED" 2>/dev/null | grep -c '__typeid' || true)
    if (( TYPEIDS > 1000 )); then
        printf 'ok: %s CFI type metadata symbols in libchrome.so\n' "$TYPEIDS"
    else
        printf 'FAIL: only %s CFI type metadata symbols in libchrome.so\n' "$TYPEIDS" >&2
        FAIL=1
    fi
else
    printf 'FAIL: unstripped libchrome.so missing; cannot verify CFI metadata\n' >&2
    FAIL=1
fi

# V8 build definitions.
V8_DEFINES=$(find "$OUT_DIR/obj/v8" -maxdepth 1 -type f -name '*.ninja' -print0 \
    | xargs -0 grep -hoE -- '-DV8_[A-Z0-9_]+' 2>/dev/null | sort -u || true)
for define in -DV8_ENABLE_SANDBOX -DV8_COMPRESS_POINTERS_IN_SHARED_CAGE -DV8_ENABLE_DRUMBRAKE; do
    if grep -qx -- "$define" <<<"$V8_DEFINES"; then
        printf 'ok: V8 define %s\n' "$define"
    else
        printf 'FAIL: V8 define missing: %s\n' "$define" >&2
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

# Verify the Graphite patch series still reproduces the prepared tree.
"$ROOT/scripts/source-state.py" "$ROOT" "$BUILD_DIR" verify \
    || { printf 'FAIL: source tree does not match the pinned patch series\n' >&2; FAIL=1; }

"$ROOT/scripts/verify-release.sh" || FAIL=1

if (( FAIL )); then
    die "static regression checks failed"
fi
info "static regression checks passed; runtime checks are still required"
