> Current public release: `.13`. Source/build/binary checks refer to the
> current release or the pinned source tree. The exact `.13` APK was installed
> in the secondary TECNO profile and passed controlled content-filter, OOPIF,
> Wasm and seccomp checks on 2026-12-09. Other runtime evidence below comes from
> earlier builds and a dev-signed instrumented test package; historical results
> are not relabeled as `.13` evidence. The exact-APK procedure is in
> `docs/testing/PRODUCTION-RUNTIME.md`.

# Hardening verification

This document separates source/build evidence from binary and runtime evidence.

## Compiler and linker flags

The `.13` build GN args retain `is_official_build=true`, `is_cfi=true`,
`use_cfi_cast=true`, LTO and the Vanadium compiler configuration.

The generated Ninja toolchain contains:

- `-fsanitize=cfi-vcall`
- `-fsanitize=cfi-derived-cast`
- `-fsanitize=cfi-unrelated-cast`
- `-flto=thin`
- `-fwhole-program-vtables`
- `-fstack-protector-strong`
- `-fstack-clash-protection`
- `-ftrivial-auto-var-init=zero`
- `-fwrapv`

No `-fno-sanitize=cfi-*` override was found in the generated toolchain.

## CFI binary evidence

The unstripped `libchrome.so` contains CFI type metadata symbols:

```text
__typeid__ZTSN..._global_addr
__typeid__ZTSN..._byte_array
```

The `.13` build contains 15,195 `__typeid` symbols. The stripped APK library
retains the CFI-instrumented code but not the symbol names. The presence of the
CFI typeid metadata plus the active compile flags is binary evidence that CFI
instrumentation was emitted; it is not a runtime exploit test.

The joint audit also reported BTI, GNU_RELRO with BIND_NOW, a non-executable
stack and no writable+executable LOAD segments in the shipped `libchrome.so`.
Its build ID `9d225be40f8cfa3df063815e4316b58e7e9cb780` matches the unstripped
library containing the typeid symbols. Android build flags
`ENABLE_EXTENSIONS` and `ENABLE_EXTENSIONS_CORE` are both zero.

## LTO

The toolchain uses ThinLTO and whole-program vtable analysis. The final
`libchrome.so` is a single linked library with the expected CFI metadata.

## V8 sandbox and JITless

Generated V8 defines include `V8_ENABLE_SANDBOX`, pointer compression,
`V8_COMPRESS_POINTERS_IN_SHARED_CAGE`, `V8_ENABLE_CONTROL_FLOW_INTEGRITY` and
`V8_ENABLE_DRUMBRAKE`. Vanadium's JITless/site-setting patches remain in the
series.

On the earlier fresh `.9` profile, **JavaScript JIT** defaulted to **Don't allow sites
to use JavaScript JIT**. A minimal Wasm module instantiated under that default.

A separate local test build (development key, separate test package ID) added
`GraphiteWasm` logging and verified:

- default JITless Wasm initializes DrumBrake with `wasm_jitless=1` and
  `wasm_bounds_checks=1`, and executes the test function through the
  interpreter (`GRAPHITE_WASM_INTERPRETER_EXEC`);
- with the JIT site exception active, the same function is published first as
  Liftoff and dynamically tiered up to TurboFan under load;
- the Wasm return values match the expected arithmetic results.

The published APK contains none of this instrumentation. An earlier production
earlier `.9` production run also showed the per-site exception changing a 50M Wasm loop from
seconds to a few hundred milliseconds (cold 1.8 s / warm 0.29 s), but the
instrumented test build is the source of the explicit tier labels. A repeated
per-site-exception attempt on the test package did not persist the exception
rule in that package's profile; this is recorded as a test-harness limitation,
not a production claim.

## PartitionAlloc and MTE

PartitionAlloc is part of Chromium and is inherited from the Vanadium build; it
was not separately audited for this candidate. MTE operation depends on the
device and kernel. The review device used for earlier runtime checks is not claimed to be MTE-capable; MTE
runtime verification remains pending on suitable hardware.

## Runtime evidence collected

On the Android 14 arm64 review device:

- the sandboxed renderer ran under an isolated UID;
- `Seccomp: 2` was present, with four filters in the sandboxed renderer;
- browser/zygote/privileged processes were distinct;
- a controlled cross-site iframe was placed in a separate OOPIF target, while
  the same-site control iframe stayed in the main renderer tree; the fresh
  profile repeat used three cross-site hosts (`localhost`, `lvh.me`,
  `localtest.me`) and produced three separate iframe targets;
- a controlled `/ads/cbr.js` request was blocked with
  `blockedReason=subresource-filter`, while two control scripts executed,
  including in the fresh profile;
- four known tracker scripts (Facebook, Google Tag Manager, Google Ads,
  Twitter) were blocked with `blockedReason=subresource-filter`;
- BFCache restore reported `pageshow.persisted=true` with JS/DOM state intact,
  no document reload, and separate origin-keyed SiteInstances across a
  cross-site restore;
- 20 locales selected all 20 regional assets; German activation/deactivation
  and restart persistence were rechecked, and the Bulgarian sample blocked
  `ads2native.com`/`hdvmyo.com` while a control loaded.

These runtime results are historical evidence from earlier builds/test
packages. On the exact `.13` APK, controlled content filtering, OOPIF, Wasm
instantiation and renderer seccomp were repeated and passed. The full tracker
matrix, BFCache, regional selection, JIT tier labels and MTE were not repeated
on `.13`; those remain historical or unverified. See `docs/VERIFICATION.md`.

## Rebuilding the evidence

```bash
grep -oE -- '-fsanitize=[^ ]+' out/Graphite/toolchain.ninja | sort -u
grep -oE -- '-flto[^ ]*|-fwhole-program-vtables' out/Graphite/toolchain.ninja | sort -u
nm out/Graphite/lib.unstripped/libchrome.so | grep -c '__typeid'
```

The exact output depends on the build directory and toolchain revision.
