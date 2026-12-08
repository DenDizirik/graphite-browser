> Package ID change: `.12` and earlier evidence uses
> `io.github.dendizirik.graphite`; the next build uses
> `app.graphitebrowser.android`. Historical results below are not renamed.

> Current `.12` review evidence: `docs/audit/G-01-G-23-CLOSURE.md`,
> `docs/CONFIG-BUILD.md`, `docs/NETWORK-AUDIT.md`, `docs/PERMISSIONS.md`,
> `docs/DEPENDENCIES.md`, `docs/COMPONENTS.md` and the review archive. The
> `.9`/`.10` results below are historical and are not relabeled as `.12`
> evidence.

# Verification methodology and current results

## Current `.12` candidate

- APK SHA-256: `d197c17edc781632767aec52d9770f5ebbfddf35a1fb7e520f0819e0acc7d27b`
- Source SHA-256: `fc3d03374befcb89b32d85215bf9b64b5f2b9170f553e8d34b47e6ab4f4b37f3`
- Manifest SHA-256: `202c3c103e3d6309b856cac91c7f6d4e5d565574a5cd0b81f8535fe3ceaa6e71`
- VersionCode: `812711904`
- Config: 22/22 self-built assets, resource revision `2026-12-08.2`
- Reproducibility: two independent compilations, 22/22 byte-identical and identical manifest
- Tests: `repository-checks.sh` PASS, `static-checks.sh` PASS, `release-checks.sh` 9/9, `verify-release.sh` PASS
- Release verifier: `verify-published-release.sh` PASS on `.12`; negative tag/source checks 3/3

This document separates source evidence, binary evidence and runtime evidence.
A build flag is not a runtime guarantee.

## Artifact verification

For each release the tooling verifies:

- APK package, version name/code, minSdk, arm64-v8a ABI;
- APK Signature Scheme v3 and the pinned production certificate;
- SHA-256 of the APK;
- exact self-built Config asset set and per-file SHA-256;
- bundled Config version metadata;
- list of published files and their SHA-256.

## Source and patch verification

- Vanadium tag object/signature and pinned commit;
- Vanadium patch count and patch-series hash;
- Chromium commit ancestry;
- Graphite patch series and SHA256SUMS;
- final tree identity after re-applying the patch series.

## Build verification

- GN args: official build, CFI, arm64-only, release mode;
- compiler flags for CFI, LTO, stack protector, stack-clash protection,
  zero-initialized locals and `-fwrapv`;
- V8 sandbox defines;
- no CFI-disabling override;
- fixed filter-list lock and per-file hashes, generated Config manifest, and source-archive list verification;
- `protoc` decode of `proto_config.pb2` and `ruleset_converter` parse of every
  ruleset.

## Current `.12` Android 14 checks

Tested with the package manager in a secondary Android 14 profile.

- Production `.12` (`versionCode 812711904`) installed over `.11`;
  `firstInstallTime` remained `2026-12-07 04:41:36`.
- A `localStorage` marker written through Chrome DevTools survived a
  same-version `adb install -r` and was still readable after relaunch.
- A production `.12` APK re-signed with the development key was rejected:
  `INSTALL_FAILED_UPDATE_INCOMPATIBLE: Existing package
  io.github.dendizirik.graphite signatures do not match newer version`. The
  installed production `.12` was unchanged.
- With app locale `bg-BG`, the browser selected `unindexed_ruleset_bulgaria`
  (7,433 bytes) and blocked `ads2native.com` and `hdvmyo.com` while a control
  loaded. Those domains occur only in the Bulgarian asset among the 21 fixed
  source lists. See `docs/audit/REGIONAL-FILTER-RUNTIME.md`.
- Obtainium 1.7.5 was exercised live but its GitHub add flow did not complete;
  the GitHub API itself returned the `.9` release and five assets from the
  device. No Obtainium-driven update is claimed. See `docs/OBTAINIUM.md`.

## Runtime verification

For the `.9` candidate on an Android 14 arm64 device:

- production-signed APK installed over the unpublished `.8` candidate;
- `firstInstallTime` preserved, versionCode advanced to `812711604`;
- browser launched without a fatal exception in the sampled logcat;
- sandboxed renderers ran under isolated UIDs (`90100`, `90102`) distinct from
  the app UID (`10327`);
- `NoNewPrivs: 1`, `Seccomp: 2`, four filters in each sandboxed renderer;
- `chrome://components` showed 15 components, including CRLSet 10973, all marked
  up-to-date; a manual CRLSet check changed the status `Up-to-date` → `Checking`
  → `Up-to-date` with no version change;
- the About page showed application version `158.0.8127.107.9`, official
  Vanadium Config version `228`, and content-filter rules version `812711604`;
- the APK contained `vanadium_config_version` with value `228`.

### Controlled subresource-filter test (joint audit)

The joint audit report records a loopback test on the installed `.9` APK:

1. A temporary local HTTP server was exposed to the device with
   `adb reverse tcp:<port> tcp:<port>`.
2. The test page loaded two control scripts and one ad-path script,
   `/ads/cbr.js`.
3. Both control scripts executed. The server received both control requests.
4. The server received no request for `/ads/cbr.js`.
5. CDP `Network.loadingFailed` for `/ads/cbr.js` reported
   `blockedReason=subresource-filter`.
6. A second test served identical JavaScript at `/control/cbr.js`,
   `/ads/cbr.js` and `/control/cbr-again.js`; both controls executed and the
   ad path was blocked.
7. A minimal WebAssembly module instantiated successfully; this does not
   identify the execution tier.

This confirms one controlled base subresource-filter case independent of the
router/provider ad blocker. It does **not** establish full tracker coverage,
regional list selection, or fresh-profile behaviour. The repeatable procedure
and fixtures are in `tests/runtime-content-filter.md`.

### Cross-site OOPIF test (joint audit)

A page on `127.0.0.1` embedded a same-origin iframe and a `localhost` iframe.
CDP `Target.setAutoAttach` reported a separate iframe target for the cross-site
frame. `Page.getFrameTree` showed the same-site child in the main target. This
confirms out-of-process behaviour for this cross-site pair. Same-site frames
remaining in the main renderer tree is expected site-isolation behaviour, not a
regression.

### Tracker filter test

A local page loaded four known tracker scripts: Facebook `fbevents.js`, Google
Tag Manager `gtag/js`, Google Ads `pagead/id` and Twitter `uwt.js`. CDP
reported `blockedReason=subresource-filter` for all four, with empty
`errorText`. The page itself loaded, so this is the browser filter rather than a
router/provider DNS failure. This is a four-URL sample, not full tracker-list
coverage.

### Fresh-profile check

A second Android user (`user2`, id 10) had Graphite `.9` installed but not yet
launched (`notLaunched=true`). The controlled content-filter test was repeated
there with two controls and `/ads/cbr.js`; both controls executed, the ad path
was absent from the server log, and CDP reported
`blockedReason=subresource-filter`.

The expanded OOPIF page used three cross-site hosts, all resolving to
`127.0.0.1`: `localhost`, `lvh.me` and `localtest.me`. CDP reported three
separate iframe targets; the same-site iframe remained in the main frame tree.

### JITless and Wasm

The default **JavaScript JIT** setting was **Don't allow sites to use
JavaScript JIT**. A minimal Wasm module instantiated successfully under that
default policy. A site exception for `127.0.0.1` was added, appeared under
**Allowed (1)**, and was removed again.

A separate local test build added `GraphiteWasm` logging. It verified:

- default JITless execution through DrumBrake, including a direct interpreter
  execution line and `wasm_bounds_checks=1`;
- Liftoff code publication and dynamic TurboFan tier-up when JIT was allowed;
- matching arithmetic results for the same Wasm fixture.

The published APK contains no instrumentation. An earlier production `.9` run
also showed the per-site exception changing the same 50M loop from seconds to a
few hundred milliseconds. A repeated exception test on the separate test
package did not persist the site rule in that package's profile; the exact tier
labels therefore come from the instrumented build, and the test-package
exception-persistence limitation is recorded separately.

### Regional language

With the app locale set to `de-DE`, `navigator.languages` became `["de-DE"]` and
the loopback request carried `Accept-Language: de-DE,de;q=0.9`. The decoded
self-built `proto_config.pb2` contains `unindexed_ruleset_germany` with
condition `language: "de"`. The `.10` review cycle later observed the selected
asset through test-only logging and controlled loopback blocking; see
`docs/audit/REGIONAL-FILTER-RUNTIME.md`.

Not verified for `.9`:

- full tracker-list coverage beyond the four-script sample;
- direct observation of the selected regional ruleset asset;
- MTE on MTE-capable hardware;
- a broader navigation/process-swap matrix beyond the recorded cases;
- complete seccomp policy coverage for process types not present in the build;
- from-scratch build reproducibility (deferred by the owner);
- component payload file hashes (the public-key signature was verified; the
  unpacked payload hashes remain in app-private storage).

The exact Wasm tier, direct DrumBrake execution and a real signed component
download are now covered by the instrumented test build and are described in
`docs/HARDENING.md`, `docs/COMPONENTS.md` and the review evidence, not by the
production APK's own logging.

## Runtime test limitations

The device test network uses a router/provider ad blocker, so the loopback test
above is important: it isolates the browser's own filter from the network
filter. The production build does not accept test-only host-resolver or proxy
switches. The loopback test used a temporary reverse port and was closed
afterwards. It does not cover regional list selection, a fresh profile, or a
tracker-specific rule set.

## Reproduce

```bash
scripts/verify-release.sh
tests/static-checks.sh
```

Release-specific evidence is recorded in the release manifest and review
bundle, not inferred from this document.
