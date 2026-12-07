# Changelog

All notable changes to Graphite are documented here. Version names follow the
Chromium version plus a Graphite sub-release counter, for example
`158.0.8127.107.0`. Sections below `158.0.8127.107.4` were built while the
project was named Erbium and are retained as history.

## [158.0.8127.107.6] - 2026-12-07

### Production-signed release (published)

- Created the production signing key in gitignored `keys/` under explicit
  maintainer approval. Certificate SHA-256:
  `78300c8b338df29a4f984d38af13fce1ca02bc8e3c57da633961b3a4c7253e1a`.
- Rebuilt **both** APKs with the production `config_apk_certdigest` baked into
  the browser, then signed both with the production key. The browser's
  `classes.dex` contains the same digest; both APK signers match it.
- Browser versionCode `812711304`, SHA-256
  `5eb9efbc8c04555490daba5a8686a49282d0ecd20d7b2b2819887434cb8413bb`.
- Config versionCode `812710706`, SHA-256
  `7efe4aac2dd8c50c35bb93c0385237f13916a3820b49787979fae3cabb075e42`.
- Installed the production-signed RC on an Android 14 arm64 test device; label, Steel icon,
  isolated renderer UIDs/seccomp and `cr_RulesetUpdater` discovery were
  rechecked.
- Published as GitHub release `v158.0.8127.107.6`; only the production-signed
  `.6` APKs, checksums, manifest and source bundle were uploaded. No
  development-signed APK was uploaded. The key's offline backup is a
  maintainer task and was not performed by the agent.

## [158.0.8127.107.5] - 2026-12-07

### Development build (not published)

- Graphite-to-Graphite in-place upgrade tested from `.4` to `.5` with
  `adb install -r`: browser versionCode `812711104` → `812711204`, config
  `812710704` → `812710705`; both `firstInstallTime` values were preserved.
- Browser SHA-256:
  `41e127cf87f53359053b5eaa23e0890550e52961814d2ff2070ee23a9c3c9f73`.
  Config SHA-256:
  `23a7c43701aa6a82ffcb007b3816badf6f6768a30a359d3f86fe165bbb5e7595`.
- Rechecked isolated sandbox processes after the upgrade: UIDs 90200/90201,
  seccomp mode 2 with four filters, `u:r:isolated_app:s0`.
- Content blocking, MTE and full site isolation remain runtime-unverified.
  Development-signed only; not published.

## [158.0.8127.107.4] - 2026-12-07

### Development build (not published)

- Renamed the product from Erbium to **Graphite**. New application IDs:
  `io.github.dendizirik.graphite` (browser) and
  `io.github.dendizirik.graphite.config`. Browser version code `812711104`,
  config version code `812710704`. This is a new installation identity, not an
  in-place upgrade from Erbium.
- Browser SHA-256:
  `ffd679f7539b56af5f62516421eff9cc0b552ad93eb9ef12ba88f9b412c1d8a3`.
  Config SHA-256:
  `630c599e57d668558932fc8a956ec9685d671287922b6e606e5f30caa1b6c120`.
- Adopted the maintainer-supplied **Steel** icon kit: graphite-grey sectors,
  white ring and blue centre, adaptive background `#18181B`. Legacy app icons
  are composited on the same background, and overlay `ic_launcher` resources
  replace the upstream white adaptive background.
- Replaced all user-visible Erbium names in Android strings, settings,
  interstitials and the config APK. `GrapheneOS Vanadium` remains where it
  describes upstream lineage.
- Updated build scripts, environment variables, release filenames and
  documentation to the Graphite identity. The repository directory and
  historical patch files retain the old name for build-environment stability
  and provenance.
- Installed alongside the earlier Erbium build on an Android 14 arm64 test device;
  the label, launcher icon, isolated renderer UIDs and seccomp filters were
  verified. Content blocking, MTE and full site isolation remain unverified.

## [158.0.8127.107.0] - 2026-12-07

### Development build (not published)

- Built arm64 browser and config APKs from Chromium 158.0.8127.107 and
  Vanadium 158.0.8127.107.0.
- Browser package `io.github.dendizirik.erbium`, version code `812710704`,
  minSdk 34 (Android 14).
- Config package `io.github.dendizirik.erbium.config`, version code
  `812710700`.
- Browser and config APKs share the development signing certificate; the
  config APK contains the 5.6 MB compiled content-blocking ruleset and
  `proto_config.pb2`.
- Verified manifest: label Erbium / Erbium Config, arm64-v8a only,
  `android:allowBackup=false`, `android:memtagMode=async` (AOSP value 1),
  no Chrome `original-package`.
- Static build evidence: CFI vcall/cast flags, `-mbranch-protection=standard`
  (BTI property in `libchrome.so`), stack protector, stack-clash, `-fwrapv`,
  zero auto-var-init, V8 sandbox defines.
- **Not published; development-signed. Installed on an Android 14 arm64 test device; sandbox, seccomp and upgrade checks passed. Content blocking, MTE and
  full site isolation remain unverified.**

## [158.0.8127.107.3] - 2026-12-07

### Development build (not published)

- Sub-releases `.1`, `.2` and `.3` exercised in-place upgrade, the guarded
  update/build/sign/verify flow, and branding fixes on the development key.
- Replaced remaining user-visible `Vanadium` names in Android strings and
  security interstitials with `Erbium`; `GrapheneOS Vanadium` is retained where
  it describes upstream lineage.
- Confirmed the certificate warning now uses the Erbium name.
- Controlled content-blocking testing remains **runtime-unverified**; the
  netlog evidence and the reasons are in
  `tests/DEVICE-EVIDENCE-2026-12-07.md`.
- Development-signed only; not published.

## [Unreleased]

### Added

- Initial project structure based directly on GrapheneOS Vanadium
  `158.0.8127.107.0` and Chromium `158.0.8127.107`.
- Independent application ID `io.github.dendizirik.erbium`.
- Separate config APK identity `io.github.dendizirik.erbium.config`.
- Strict upstream verification: signed Vanadium tag, tag-object hash, patch
  count and patch-series checksum, GrapheneOS allowed-signers pin.
- Build, signing, release verification and packaging scripts.
- Automated Chrome Android / Vanadium release tracking and generated
  `SECURITY-UPDATE-HISTORY.md`.
- Initial security mitigation inventory with explicit verification status.
- Final Garnet-theme Erbium launcher icon and identity kit (product name remains Erbium).
- Erbium product name in the English UI, About page and settings strings.
- Erbium Config APK label.
- Removal of Chrome's original-package identity and Android cloud backup.
- Removal of Vanadium-specific component-update endpoints; Android
  subresource-filter updates come only from the signed ErbiumConfig APK.

### Security

- Preserves Vanadium's CFI, stack protections, site isolation, state
  partitioning, HTTPS-only defaults and native content-blocking mechanism,
  subject to artifact and runtime verification.
- Does not claim availability of GrapheneOS-only `hardened_malloc`, kernel
  dynamic-code restrictions, or guaranteed MTE operation on stock hardware.

### Known limitations

- Pre-release; no production signing key or published APK.
- Physical-device verification is partial: sandbox, seccomp, isolated UID and
  upgrade checks passed on an Android 14 arm64 test device; content blocking, MTE and full site
  isolation remain unverified.
- Vanadium has not rebased to Chromium 159; the 158 baseline is pinned and the
  delay is tracked publicly.
- The config APK is required for native content blocking; filter updates arrive
  with ErbiumConfig releases rather than a live update service.
