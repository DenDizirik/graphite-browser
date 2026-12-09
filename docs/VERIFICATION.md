# Verification methodology and current results

> Current public release: `159.0.8154.58.14`, published 2026-12-09. The exact
> signed APK was installed in the secondary profile of the TECNO LH7n and
> runtime-tested for content filtering, OOPIF, Wasm and process sandboxing on
> 2026-12-09. The `.13` section below is retained as historical evidence and
> is not relabeled as a 159 result.

## Current `159.0.8154.58.14` public release

- APK SHA-256:
  `3186990794f520cf4d3aaffcb09373210c89c80302fc34e28ec311bffa0d5229`
- APK size: `356790453` bytes
- Package: `app.graphitebrowser.android`
- versionName/versionCode: `159.0.8154.58.14` / `815407204`
- minSdk/targetSdk: `34` / `37`; ABI: `arm64-v8a`
- Production signer SHA-256:
  `78300c8b338df29a4f984d38af13fce1ca02bc8e3c57da633961b3a4c7253e1a`
- Config: schema `229`, resource revision `2026-12-09.1`, 22 assets
- VirusTotal:
  <https://www.virustotal.com/gui/file/3186990794f520cf4d3aaffcb09373210c89c80302fc34e28ec311bffa0d5229>.
  External reputation check keyed by the APK SHA-256; it is not part of the
  signed artifact.
- Build commit/tag, source archive hash and manifest hash are recorded in
  `release-manifest.json`, `SHA256SUMS` and the Git tag; they are not copied
  here where they could drift.
- Runtime: exact APK hash matched after pull-back; controlled content filter,
  OOPIF, Wasm and renderer seccomp passed on the TECNO LH7n secondary user.
- Fail-closed development-signed variants: missing, empty and corrupt
  `proto_config.pb2` aborted startup with `IllegalStateException`; missing
  locale/base rulesets did not produce a page-level failure in the reachable
  first-run state and are reported as not run, not as a pass.
- Reproducibility: Config is 22/22 byte-identical in independent directories;
  a full browser APK has not been proven bit-for-bit reproducible.

## Previous `.13` release (historical)

- APK SHA-256: `2c611876b671ca6cd7cb4996611e6c1c459d2fb208703a6ac6188704e70cbdac`
- APK size: `355478110` bytes
- Package: `app.graphitebrowser.android`
- versionName/versionCode: `158.0.8127.107.13` / `812712004`
- minSdk/targetSdk: `34` / `36`; ABI: `arm64-v8a`
- Production signer SHA-256:
  `78300c8b338df29a4f984d38af13fce1ca02bc8e3c57da633961b3a4c7253e1a`
- Config: schema `228`, resource revision `2026-12-08.2`, 22 assets (published `.13`)

- Build commit/tag: `e04907925e42de3e31bf8dbacd3e73cc1657fbd9` /
  `v158.0.8127.107.13`
- Source archive SHA-256:
  `8ea5651539c4f1d85e0af015209de0e7453cc7182b2ca6a0064e1dea7d9b6f73`
- Manifest SHA-256:
  `8344fcb434fe42be2b93ebffe37dafba1f61829031862e0e231cd7c8ded269d3`
- Public release assets: the APK, source archive, `release-manifest.json`,
  `RELEASE-NOTES.md` and `SHA256SUMS`. GitHub also provides the tag's
  **Source code (zip/tar.gz)** archives.
- VirusTotal report:
  <https://www.virustotal.com/gui/file/2c611876b671ca6cd7cb4996611e6c1c459d2fb208703a6ac6188704e70cbdac>.
  This is an external reputation check keyed by the APK SHA-256. Results can
  change over time and are not part of the signed artifact; VirusTotal does not
  replace signature, manifest, source archive or Config verification.
- Authoritative metadata: `release-manifest.json` plus a visible **Release
  verification** summary and a hidden `GRAPHITE-RELEASE-METADATA` block in the
  release notes. The manifest records the build commit, APK/source hashes,
  package, versionCode, minSdk, ABI, signer, Config schema/revision and all 22
  Config asset hashes.
- Release verifier: `scripts/verify-published-release.sh` verifies the
  `SHA256SUMS` set, manifest, source archive against the tag commit, APK
  signature/identity, Config assets and the pinned package/certificate. It
  fails closed if part of the full release set is missing. The metadata-only
  path remains for older releases that do not carry the sidecar files.
- Negative tests: `tests/published-release-checks.sh` passes 14 checks across
  full-release and APK-only metadata paths, including a partial full-release
  set, unexpected files, missing metadata, wrong APK hash, versionCode, Config
  asset hash, Config revision, minSdk, missing asset and tag mismatch.
- GitHub Actions: the
  [repository checks](https://github.com/DenDizirik/graphite-browser-android/actions/workflows/repository-checks.yml)
  and
  [release checks](https://github.com/DenDizirik/graphite-browser-android/actions/workflows/release-checks.yml)
  workflows run for the current release commit.
- Runtime: exact `.13` checks passed for controlled content filtering, OOPIF,
  Wasm instantiation and renderer seccomp on the TECNO LH7n secondary profile;
  regional selection, tracker-matrix, network capture and MTE were not
  repeated. See the section below and
  `docs/testing/PRODUCTION-RUNTIME.md`.
- Reproducibility: Config is 22/22 reproducible; a full browser APK has not
  been proven bit-for-bit reproducible. See `docs/REPRODUCIBILITY.md`.
- Signing: key custody and independent authenticity checks are described in
  `docs/SIGNING.md`.

### Exact `.13` runtime check (2026-12-09)

Device: TECNO LH7n, Android 14 (API 34), secondary user `10`. The installed APK
was pulled back and its SHA-256 matched the published APK exactly
(`2c611876...`); the signer matched the production certificate.

- Controlled content filter: both control scripts executed, `/ads/cbr.js` did
  not execute, and CDP reported `blockedReason=subresource-filter`.
- OOPIF: the same-site iframe stayed in the main frame tree; `localhost`,
  `lvh.me` and `localtest.me` cross-site iframes were separate targets.
- Wasm: a minimal module instantiated successfully under the default policy.
- Sandbox: renderer UIDs were distinct (`1090300`–`1090306`), with
  `NoNewPrivs: 1` and `Seccomp: 2`.

Not repeated: regional ruleset selection, the full tracker matrix, JIT tier
labels, network capture and MTE. These are not claimed as `.13` results.

A separate local development build from the fail-closed patch was also tested:
removing `proto_config.pb2` from a test APK produced a fatal
`IllegalStateException: missing bundled proto_config.pb2` at startup, and the
About resource string was `Config schema version`. That build is not the
published `.13` APK and is not a release artifact.

The 159 runtime checks above cover the exact signed APK; regional ruleset
selection, the full tracker matrix, network capture and MTE were not repeated.

## Automated release verification

- `scripts/publish-release.sh` stages the exact upload set, runs
  `scripts/verify-release.sh` on that directory, checks `SHA256SUMS`, and
  refuses publication unless the signed APK hash, signer, tag commit and
  release metadata agree.
- `.github/workflows/release-checks.yml` downloads every published asset and
  the release body, checks that the body names the manifest APK hash and the
  VirusTotal report, then runs `scripts/verify-published-release.sh` against
  the downloaded files.
- The tested APK is the distributed APK: the verifier hashes the downloaded
  APK and compares it with `release-manifest.json`, the body metadata and the
  tag commit. A local build or a copy elsewhere is not accepted as evidence.
- Provenance is recorded in `release-manifest.json` and the hidden
  `GRAPHITE-RELEASE-METADATA` block: build commit, source-lock hash, Config
  schema/revision, APK/source hashes and signer.
- No separate Sigstore or GitHub artifact attestation is published. The
  release manifest and Git tag are the current provenance record; adding a
  second attestation service is not claimed.

## Evidence levels

- **Source evidence:** Git tag contents, pinned Chromium/Vanadium commits,
  downstream patch series, fixed filter lists and lock manifest.
- **Build evidence:** GN args, generated toolchain flags, build logs, Config
  reproducibility report and release metadata generation.
- **Binary evidence:** APK signature, package/version identity, hashes, ABI,
  minSdk and embedded Config resources.
- **Runtime evidence:** device observations from earlier builds/test packages;
  these are not attributed to `.13` unless explicitly stated.

Tag/metadata agreement and APK hashes do not prove that the binary is
bit-for-bit reproducible from source. No such claim is made.

## Artifact verification

For the public release the tooling verifies:

- APK package, version name/code, minSdk and arm64-v8a ABI;
- APK Signature Scheme v3 and the pinned production certificate;
- APK SHA-256 and size against the release metadata block;
- all 22 self-built Config assets, their SHA-256 and sizes;
- embedded Config revision and schema version;
- tag commit against the metadata build commit;
- source-lock SHA-256 against the lock file at that tag.

The metadata is authoritative for the release identity. It does not prove
binary reproducibility.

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

## Historical `.12` Android 14 checks (not `.13`)

These checks used the earlier `.12` build in a secondary Android 14 profile;
they were not repeated on `.13`.

- Production `.12` (`versionCode 812711904`) installed over `.11`;
  `firstInstallTime` remained `2026-12-07 04:41:36`.
- A `localStorage` marker written through Chrome DevTools survived a
  same-version `adb install -r` and was still readable after relaunch.
- A production `.12` APK re-signed with the development key was rejected:
  `INSTALL_FAILED_UPDATE_INCOMPATIBLE: Existing package signatures do not
  match newer version`. The installed production package was unchanged.
- With app locale `bg-BG`, the browser selected `unindexed_ruleset_bulgaria`
  (7,433 bytes) and blocked `ads2native.com` and `hdvmyo.com` while a control
  loaded. Those domains occur only in the Bulgarian asset among the 21 fixed
  source lists. See `docs/audit/REGIONAL-FILTER-RUNTIME.md`.
- Obtainium 1.7.5 was exercised live but its GitHub add flow did not complete;
  the GitHub API itself returned the `.9` release and five assets from the
  device. No Obtainium-driven update is claimed. See `docs/OBTAINIUM.md`.

## Historical `.9` runtime evidence

These results are from the earlier `.9` build on an Android 14 arm64 device;
they are not `.13` runtime evidence.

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
- a second independent clean build and bit-for-bit build reproducibility (one clean 159 build was performed);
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

Release-specific evidence is recorded in the public release metadata block
and the local review bundle, not inferred from this document.
