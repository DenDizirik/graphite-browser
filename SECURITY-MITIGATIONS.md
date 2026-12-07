# Security mitigation inventory

This is a living inventory of the protections Graphite intends to carry, what
upstream provides them, what they depend on, and how far they have actually
been verified. It distinguishes source inspection, build configuration,
compiled-artifact inspection and runtime testing.

## Status legend

| Status | Meaning |
|---|---|
| **Source-verified** | The implementation and/or build flag was inspected at the pinned revisions. |
| **Build-configured** | Present in Graphite's GN configuration; artifact inspection pending. |
| **Artifact-verified** | Confirmed in the built APK or native libraries. |
| **Runtime-unverified** | Cannot be confirmed without a supported physical device. |
| **Partial** | Some behaviour is preserved; some GrapheneOS/hardware-dependent part is not. |
| **Unsupported** | Cannot operate on standard Android without root/OS modification. |
| **Untested** | No evidence yet; do not assume it works. |

A successful compilation is **not** evidence that a mitigation is active at
runtime. Until a physical-device test is recorded, all runtime rows remain
unverified.

## Compiler and binary hardening

| Mitigation | Upstream source | Dependency | Portability | Status | Evidence / notes |
|---|---|---|---|---|---|
| Control Flow Integrity (CFI) | `args.gn`: `is_cfi=true`; Chromium CFI build config | Clang/LLD, arm64, LTO | Portable | Build-configured | The final Graphite build graph contains `-fsanitize=cfi-vcall`, `-fsanitize=cfi-derived-cast`, `-fsanitize=cfi-unrelated-cast` and `-fwhole-program-vtables`. The stripped `libchrome.so` no longer exposes local CFI symbols, so artifact proof is partial; runtime enforcement remains untested. |
| arm64 branch protection (BTI/PAC) | Chromium Android toolchain | arm64 hardware | Hardware-dependent | Artifact-verified | `-mbranch-protection=standard` is present in compile commands and the built `libchrome.so` GNU property note advertises `AArch64 feature: BTI`. PAC runtime support is device-dependent and not separately proven. |
| CFI cast | `args.gn`: `use_cfi_cast=true` | Same as CFI | Portable | Build-configured | Verify final build args and symbol presence. |
| Stack protector strong | Vanadium patch 0010, `build/config/compiler/BUILD.gn` | None | Portable | Artifact-verified | `-fstack-protector-strong` is present in compile commands; the built `libchrome.so` imports `__stack_chk_fail`. |
| Stack-clash protection | Vanadium patch 0009 | arm64 | Portable | Build-configured | `-fstack-clash-protection` is present in the generated baseline build graph. |
| Signed-overflow semantics | Vanadium patch 0011 | Clang, non-UBSan | Portable | Build-configured | `-fwrapv` is present in the generated baseline build graph. |
| Automatic variable initialization | Vanadium patch 0012 | Clang | Portable | Build-configured | `-ftrivial-auto-var-init=zero` is present in the generated baseline build graph. |
| Shadow call stack | Vanadium patches 0014, 0015 | arm64 | Portable but disabled by default | Not enabled | The pinned GN configuration has `enable_shadow_call_stack = false`, and the generated build graph contains no `-fsanitize=shadow-call-stack`. The upstream patches only restrict/condition it. Enabling it would be a deliberate, separately tested build change. Stack-protector-strong is active. |
| V8 heap sandbox | Chromium/V8 build config | none | Portable | Build-configured | Generated V8 compile definitions include `V8_ENABLE_SANDBOX`, `V8_COMPRESS_POINTERS_IN_SHARED_CAGE` and `V8_EXTERNAL_CODE_SPACE`. Runtime verification pending. |
| libc++ hardening | Chromium build config | none | Portable | Build-configured | Compile definitions include `_LIBCPP_HARDENING_MODE_EXTENSIVE`. |
| Branch Target Identification / pointer authentication | Chromium/Android toolchain defaults | arm64 hardware | Hardware-dependent | Untested | Must inspect GNU property notes and runtime support; do not assume. |
| PartitionAlloc | Chromium upstream | None | Portable | Source-verified | Chromium's allocator remains in use. |
| `hardened_malloc` | GrapheneOS OS, not a Vanadium patch | GrapheneOS system allocator | **Unsupported** | Unsupported | Cannot replace the system allocator in an ordinary app. Android allocator/PartitionAlloc apply. |
| Memory Tagging Extension (MTE) | Vanadium patches 0128, 0240, 0241; Chromium MTE support | arm64 MTE hardware + kernel | Hardware-dependent | Partial | The built manifest has `android:memtagMode=async` (AOSP enum value 1) and PartitionAlloc MTE feature strings are present. Actual kernel/hardware MTE operation is device-dependent and remains runtime-unverified. |
| Seccomp-BPF baseline policy | Chromium `sandbox/linux` + Vanadium patch 0293 | Linux kernel | Portable | Source-verified | `MADV_DONTNEED_LOCKED` allowance is harmless on stock Android and helps hardened-malloc environments. |

## Sandboxing, process isolation and code execution

| Mitigation | Upstream source | Dependency | Portability | Status | Evidence / notes |
|---|---|---|---|---|---|
| Renderer sandbox | Chromium Android sandbox/seccomp | Android app sandbox, kernel | Portable | Partial | On an Android 14 arm64 test device, Chromium sandboxed processes reported `isIsolatedProcess=true` and ran under separate isolated UIDs; browser, zygote and privileged processes were distinct. Full seccomp policy and cross-site process-swap behaviour still need deeper runtime testing. |
| Strict Site Isolation | Vanadium patch 0132 | None | Portable | Source-verified | Enabled by default on Android. |
| Origin-keyed process isolation | Vanadium patch 0251 | None | Portable | Source-verified | Enabled by default. |
| Sandboxed iframe isolation | Chromium upstream feature | None | Portable | Untested | Do not claim until the pinned build's feature state is confirmed. |
| Per-site JavaScript JIT controls | Vanadium patches 0209, 0211, 0221, 0242, 0261, 0277 | None for UI; GrapheneOS DCL detection optional | Portable | Source-verified | UI and per-site settings are present. On stock Android, JIT is enabled by default; users can disable it per site. |
| JITless execution by default | Vanadium does not force it globally | None | Portable but behavioural | Not enabled | Graphite preserves Vanadium's per-site control rather than silently changing performance/compatibility. |
| Dynamic-code seccomp W^X | Vanadium patches 0233, 0234 | JITless process | Portable | Source-verified | Restricts `mmap`/`mprotect`/`shmat` W+X only when V8 runs `--jitless`; it is not a system-wide restriction. |
| GrapheneOS execmem/DCL detection | Vanadium patches 0211, 0277 via `Environment.isExecmemBlocked()` etc. | GrapheneOS API | **Partial** | Source-verified | Reflection-based; absent on stock Android. Fallback is normal per-site JIT behaviour. |
| WebAssembly interpreter / DrumBrake | `args.gn`: `v8_enable_drumbrake=true`, bounds checks; V8 patches | None | Portable | Build-configured | Enables wasm in JITless mode; verify in final args and V8 binary. |
| WebGPU disabled by default | Vanadium patch 0104 | None | Portable | Source-verified | Android default disabled. |
| Media Integrity API disabled on WebView | Vanadium patch 0074 | WebView | Not shipped | N/A | WebView is outside Graphite's product scope. |
| Isolated services command line | Vanadium patch 0211 | Android | Portable | Source-verified | Propagates JIT flags to isolated child processes. |

## Networking and certificate security

| Mitigation | Upstream source | Dependency | Portability | Status | Evidence / notes |
|---|---|---|---|---|---|
| HTTPS-only mode default | Vanadium patch 0125 | None | Portable | Source-verified | Default enabled. |
| HTTPS required for component updates | Vanadium patch 0126 | None | Portable | Source-verified | `require_encryption=true`. |
| Component update endpoints | Vanadium patch 0127; Graphite patch 0005 | Network | Portable | Source-verified | Restores Chromium upstream component URLs (both HTTPS), removes the `dl.vanadium.app` rewrite, and does not register the subresource-filter component on Android. Other signed security components can still update. Graphite operates no component-update service of its own and does not use or depend on Vanadium's service or keys. |
| Certificate Transparency | Vanadium patch 0248 | None | Portable | Source-verified | Enabled by default for the browser. |
| HSTS upgrades for top-level navigation | Vanadium patch 0238 | None | Portable | Source-verified | Upstream-compatible top-level-only behaviour. |
| Local Network Access checks | Vanadium patches 0249, 0281 | Android permission on newer OS | Portable / OS-dependent | Source-verified | Permission is declared conditionally; runtime prompts depend on Android version. |
| WebRTC IP handling | Vanadium patch 0108 | None | Portable | Source-verified | Most-private policy by default. |
| DNS-over-HTTPS connectivity-check integration | Vanadium patches 0212–0216 | GrapheneOS connectivity setting | Partial | Source-verified | Falls back when the OS setting/API is absent. |
| Network prediction disabled | Vanadium patch 0077 | None | Portable | Source-verified | |
| Safe Browsing reporting opt-in disabled | Vanadium patches 0092, 0093 | None | Portable | Source-verified | Vanadium removes reporting; local safe-browsing availability varies. |
| Component updater pings disabled | Vanadium patch 0096 | None | Portable | Source-verified | Reduces network metadata; security component downloads may remain. |

## State partitioning and privacy defaults

| Mitigation | Upstream source | Dependency | Portability | Status | Evidence / notes |
|---|---|---|---|---|---|
| Third-party cookies blocked | Vanadium patch 0085 | None | Portable | Source-verified | Default. |
| Split cache | Vanadium patch 0129 | None | Portable | Source-verified | Default. |
| Connection partitioning | Vanadium patch 0130 | None | Portable | Source-verified | Default. |
| Reduced Accept-Language | Vanadium patch 0134 | None | Portable | Source-verified | Default. |
| Reduced User-Agent / client hints | Vanadium patches 0167, 0239 | None | Portable | Source-verified | Verify exact headers on device; reduces but does not eliminate fingerprinting. |
| Dubious Do-Not-Track | Vanadium patch 0131 | None | Portable | Source-verified | Sends DNT; servers may ignore it. |
| Trivial subdomain hiding disabled | Vanadium patch 0098 | None | Portable | Source-verified | Shows full origin where applicable. |
| Metrics/UKM disabled | Vanadium patch 0078 | None | Portable | Source-verified | |
| Contextual search, popular sites, feeds, article suggestions disabled | Vanadium patches 0075–0082 | None | Portable | Source-verified | |
| Sensors access default off | Vanadium patch 0083 | None | Portable | Source-verified | Per-site permission UI preserved. |
| Background sync, payments, media router disabled | Vanadium patches 0086–0089 | None | Portable | Source-verified | |
| Android cloud backup disabled | Graphite patch 0004, 0006 | Android | Portable | Artifact-verified | Built manifest has `android:allowBackup=false`. Local export/import remains. |
| Chrome `original-package` removed | Graphite patch 0004, 0006 | Android package manager | Portable | Artifact-verified | Built manifest contains no `original-package`; Graphite cannot inherit Chrome's identity or data. |
| Play services dependent features reduced | Vanadium patches 0095, 0113, 0171, 0223, 0246, 0247 | Google Play services optional | Portable | Source-verified | Local password manager backend is restored; leak detection disabled. |
| No extensions | Chromium Android upstream + scope | None | Enforced by product | Source-verified | No extension infrastructure is enabled. Do not add it. |
| No added telemetry | Project policy | None | Enforced by scope | Source-verified | No Graphite analytics or crash service. |

## Content blocking

| Mitigation | Upstream source | Dependency | Portability | Status | Evidence / notes |
|---|---|---|---|---|---|
| Native subresource-filter content blocker | Vanadium patches 0186–0201, 0228–0230, 0291; Chromium `components/subresource_filter` | Config APK | Portable | Source-verified | Browser uses the config APK's ruleset when present. |
| Filter-list build pipeline | `.gclient` hooks; `vanadium/android_config/filter_lists` | Build-time network | Portable | Source-verified | Downloads EasyList-family lists at sync time. |
| Config APK signing binding | `config_apk_package`, `config_apk_certdigest`, `ConfigInfo.template`; patch 0236 `forceQueryable` | Release key | Portable | Artifact-verified | Production-signed browser and config APKs match the baked `config_apk_certdigest`; the digest is present in the browser `classes.dex`, and on-device `cr_RulesetUpdater` recognized the config APK. Actual filtering remains runtime-unverified. |
| Config APK update path | New GraphiteConfig release | GitHub Releases | Portable | Partial | No live filter service; updates arrive with app releases. |
| Runtime filtering | Browser + config APK | Device | Runtime-unverified | Untested | The 5.6 MB compiled ruleset and config proto are present; the device recognized the config APK. Runtime filtering could not be isolated: the test network has router-level ad blocking, and a local proxy test did not yield a conclusive control. Keep this unverified. |

## Platform-specific classifications

| Mechanism | Classification | Consequence on stock Android |
|---|---|---|
| GrapheneOS `hardened_malloc` | Exclusive to GrapheneOS | Not available; Android allocator/PartitionAlloc used. |
| GrapheneOS execmem/SELinux DCL policy | Exclusive / detected via reflection | No system-wide W^X; per-site JITless and seccomp W^X when JITless remain. |
| GrapheneOS connectivity-check setting | Portable with adaptation | Reflection returns null; upstream connectivity checks used. |
| GrapheneOS coarse-location API | Portable with adaptation | Standard Android approximate-location permission path applies. |
| MTE | Hardware-dependent | Works only on capable arm64 devices/kernels; verify at runtime. |
| `ACCESS_LOCAL_NETWORK` permission | OS-version-dependent | Declared when supported; older Android ignores it. |
| Config APK discovery | Fully portable | `forceQueryable` plus `queries`; signed-certificate digest check. |
| Vanadium component service | Not portable / not reused | Graphite must use upstream Chromium component endpoints or ship components itself. |
| WebView provider role | Out of scope | Graphite is not a WebView replacement. |

## Verification methods still required

1. Build the pinned tree and inspect `out/Graphite/args.gn` for every security
   argument.
2. Inspect `libchrome.so`/`libmonochrome.so` for CFI symbols, stack-protector
   references, and arm64 GNU property notes (BTI).
3. Inspect the APK manifest for `memtagMode`, package IDs, permissions, and
   `extractNativeLibs`/ABI set.
4. Install on a physical arm64 device running a supported stock Android
   version; verify renderer processes are isolated, site isolation is active,
   and no unexpected privileged permissions are requested.
5. Verify content blocking with a controlled test page and config APK present.
6. Verify upgrade from the previous release without data loss and increasing
   version codes.
7. Record exact commands, device build fingerprint, app version and results in
   this file and in the development log. Never replace a failed result with a
   successful one.

## Current limitations (honest summary)

- A production-signed Graphite arm64 RC (`158.0.8127.107.6`) was installed on a
  an Android 14 arm64 test device after removing the development-signed Graphite
  build. It launches; the label is Graphite and the Steel launcher icon
  renders. Sandboxed renderer processes use isolated UIDs 90200/90201,
  `u:r:isolated_app:s0`, seccomp mode 2 and four filters.
- A development-signed `.4` → `.5` Graphite-to-Graphite in-place upgrade
  preserved both `firstInstallTime` values while the version codes increased.
  A production-signed Graphite-to-Graphite upgrade still needs a second
  production build. Graphite uses a new application ID, so Erbium-to-Graphite
  remains a separate installation, not an upgrade.
- Content blocking, MTE and full site-isolation behaviour remain unverified.
  The test network has router-level ad blocking, so public ad-block test pages
  are not diagnostic.
- A production signing key exists in gitignored `keys/`; the production RC is
  signed with it and published as GitHub release `v158.0.8127.107.6`. The
  offline key backup is a maintainer task; the agent did not back up or verify
  a backup.
- The APK declares `minSdkVersion 34` (Android 14); installation on API 34 is
  confirmed, but there is no support for Android 10/12 in this Chromium/Vanadium
  baseline.
- The baseline is Chromium 158/Vanadium 158 while Chrome Android Stable is on
  159; the upstream lag is tracked in
  [SECURITY-UPDATE-HISTORY.md](SECURITY-UPDATE-HISTORY.md).
- CFI is present in compile flags, but local CFI symbols are stripped from the
  final library; runtime CFI enforcement is unverified.
- Patch 0005 restores Chromium's upstream component-update endpoints and
  removes the Vanadium rewrite; Graphite operates no component service of its
  own. Runtime component-update behaviour has not been tested on a device.
- MTE, hardened_malloc and GrapheneOS kernel policy are not available in the
  same form as on GrapheneOS; MTE operation depends on the device.
- Non-English translations may still contain upstream Vanadium wording.
- The config APK still uses the inherited WebView drawable icon; its label is
  Graphite Config. This is a branding limitation, not a security issue.
