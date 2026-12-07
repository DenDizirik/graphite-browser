# Development log

This is the persistent engineering record. Append new entries; do not rewrite
history. Dates are UTC unless noted.

> **Public snapshot note:** local filesystem paths, the test-device model and
> its build fingerprint were removed before the public snapshot. Earlier
> commits remain in the private local archive and are not published.

## 2026-12-06 — Phase 1: research and environment assessment

### Environment

- Host: secureblue 45 (Fedora Atomic/Kinoite), 16 logical CPUs, 14 GiB RAM,
  8 GiB zram swap, 1.1 TiB free on the home filesystem.
- No passwordless sudo; `run0` is the root mechanism. Host container policy is
  locked down and rejects unsigned images. Do not weaken it.
- No Android device attached. KVM exists, but an x86_64 emulator build would be
  a separate build and is not representative of arm64 hardening.
- Rootless Podman container `erbium-build` created from an approved Debian 13
  image. Only the project directory is bind-mounted. SELinux requires
  `--security-opt label=disable` for that mount.
- Toolchain installed in the container: git, Python 3.13, gperf, bison, flex,
  git-lfs, 32-bit runtime, gbm/drm/dbus/etc. development packages, depot_tools.
- 14 GiB RAM is below the 32 GiB baseline recommended by Chromium/GrapheneOS.
  Builds will use reduced parallelism; no security flags may be removed.

### Upstream research

- Vanadium latest signed tag at start: `158.0.8127.107.0`, tag object
  `43c64cfb8220ddbb6f2d4a96283dfa6b3d4a8f9e`, commit
  `5e0db42336624b5bd95c3f1985c9dc722c528543`, tagged
  2026-12-01T23:36:40Z.
- Corresponding Chromium tag `158.0.8127.107`, commit
  `03768130ff041b65ae5b9ec12e4f1902756ffb44`.
- Vanadium contains 306 Chromium patches plus 7 V8/search-engine subproject
  patches; aggregate patch hash recorded in `config/upstream.json`.
- Vanadium's own cadence is strong: Chrome Android 158.0.8127.107 was published
  2026-12-01T19:49Z and Vanadium tagged at 23:36Z (~3h47m).
- However, Chrome Android Stable is already on major 159 (159.0.8154.33 on
  2026-11-24; 159.0.8154.58 on 2026-12-02) and Vanadium had not tagged a
  159-based release. Erbium cannot silently substitute raw Chromium without
  dropping the Vanadium patch stack. This upstream lag is recorded in
  `SECURITY-UPDATE-HISTORY.md`.
- Vanadium depends on GrapheneOS OS hardening (`hardened_malloc`, SELinux
  execmem/DCL policy, connectivity-check and coarse-location APIs) as well as
  hardware MTE. These are classified in `SECURITY-MITIGATIONS.md`; none are
  claimed as active on stock Android.
- Vanadium's native content blocker is Chromium's subresource filter fed by
  build-time filter lists in a separate config APK. The browser verifies the
  config APK's package and signing-certificate digest. Erbium must ship both
  APKs and must not point at Vanadium's component service.

### Decisions

- Baseline: latest Vanadium stable tag (158), not raw Chromium 159.
- Application IDs: `io.github.dendizirik.erbium` and
  `io.github.dendizirik.erbium.config`, under the confirmed maintainer GitHub
  account `DenDizirik`.
- Keep Vanadium GN target names and `app.vanadium.*` Java namespaces to
  minimize divergence; change only installed application IDs and user-visible
  branding.
- Do not ship WebView.
- Ship browser + config APK; document Obtainium filters.
- Remove `vanadium.app` component endpoints. Planned replacement: Chromium
  upstream component endpoints for security components, with Android
  subresource-filter component download disabled in favour of the config APK.
  This patch is not yet written; it is a release blocker.
- Strict patch application (`git am`, no `--skip`, no `--3way`); patch-series
  hashes and signed Vanadium tags verified.
- History/automation use only Python stdlib and Git/Chromium Dash sources, so
  the maintainer does not need a paid AI service.
- Production signing remains manual and offline; CI only compiles/tests.

### Work completed

- Repository scaffolding, license preservation, upstream pin, verification and
  patch-application scripts, build/sign/verify/package scripts, update-history
  automation, and initial documentation.
- Pinned Chromium sync started with `--no-history` in the build container.
- Historical Chrome/Vanadium data generated (337 entries; 40 shown in Markdown,
  complete JSON retained).

### Blockers

- Full Chromium build on 14 GiB RAM is unproven; linker may be OOM-killed.
- No physical Android device: runtime verification impossible for now.
- Erbium patch series is not yet generated; component-endpoint replacement and
  branding are pending.
- No production signing key. This is intentional until a release candidate is
  ready.
- No Git remote configured yet; repository must be created under
  `DenDizirik/Erbium` before publishing.

### Next actions

1. Complete sync, verify upstream, apply all Vanadium patches.
2. Generate and review Erbium patches on the patched tree.
3. Build baseline; inspect args, APK manifest, native libraries and config
   assets.
4. Update the mitigation inventory with artifact evidence.
5. Create original icon and user-visible branding.
6. Prepare a development release candidate; test signing/upgrade when a device
   is available.

## 2026-12-06 — Phase 2: baseline source and build start

### Completed

- Chromium 158.0.8127.107 synced without history at the pinned commit.
- Vanadium tag signature verified against the pinned GrapheneOS allowed-signers
  file; all 306 patches applied by strict `git am` without a skip.
- `gclient runhooks` completed: 21 filter lists downloaded, seven V8/search
  subproject patches applied, Siso configuration generated, PGO/AFDO profiles
  fetched for the supported targets.
- Erbium patch series created and checksummed:
  1. original Erbium launcher identity and icon;
  2. English user-visible product-name rebranding;
  3. Erbium Config APK label;
  4. removal of Chrome original-package identity and Android cloud backup;
  5. removal of Vanadium-specific component endpoints and Android
     subresource-filter component registration.
- Patches were generated from the tested Vanadium tree, the tree was reset to
  the Vanadium layer, and the patch files were committed to the Erbium
  repository. The baseline build is now running with the development key and
  Vanadium package identities.
- Development signing key created in `keys/` (ignored); certificate SHA-256
  starts `4ffcee70…`. This is not a release identity.

### Baseline build conditions

- Out directory: `build/vanadium/src/out/Erbium`.
- `ERBIUM_JOBS=4`, 16 cores, 14 GiB RAM, full zram swap. Memory is tight;
  this is below the 32 GiB baseline. If the linker is OOM-killed, retry with
  lower parallelism or a larger machine. Do not disable CFI/LTO.
- Baseline uses Vanadium's original `app.vanadium.*` package identities and
  the local dev certificate digest; it is not a release artifact.

### Baseline attempt and switch to the deliverable build

- The baseline build reached GN generation and compiled the first actions with
  4 jobs, then 2 jobs. On this 14 GiB machine the host was already using most
  of RAM and the full zram swap; compilation was progressing but would have
  required two full builds (baseline then Erbium) to finish.
- The baseline configuration was validated through GN: `is_official_build=true`,
  `is_cfi=true`, `use_cfi_cast=true`, arm64, no secondary ABI, and compile
  commands containing `-fsanitize=cfi-vcall`, `-mbranch-protection=standard`,
  `-fstack-clash-protection`, `-fwrapv` and `-ftrivial-auto-var-init=zero`.
- To avoid discarding hours of work and to produce the actual deliverable, the
  same out directory was switched to the Erbium-patched tree. The five patches
  re-applied cleanly from `patches/series` (`a054843f97`). The Erbium build has
  the correct package ID and version code. Native objects compiled under the
  same compiler flags are retained.
- Job-count and scheduler experiments: Siso at 4/6 jobs caused container OOM
  kills (`oom_kill` incremented). Siso itself held ~2.3 GiB. The build was
  cleaned and switched to Ninja (`ERBIUM_USE_SISO=false`, an upstream-supported
  scheduler fallback). The maintainer capped the build at 8 workers after the
  host destabilised at higher counts.
- The host PC froze and was restarted. Podman's rootless pause state and an
  unrelated `clickhouse-retail` container were stale; with maintainer
  permission the unrelated container was stopped, and Podman recovered. The
  project directory, source tree, dev key and `out/Erbium` are on the host and
  survived.
- The build resumed incrementally with 8 Ninja workers: about 47,000 of the
  original ~90,000 edges remained, proving the object cache survived. This is
  not a from-scratch rebuild.
- This is recorded as a hardware-constrained deviation: a clean, separate
  baseline APK was not completed. A maintainer with ≥32 GiB RAM should run
  `scripts/build-baseline.sh` before a production release to close Phase 2
  completely.

### Pending at the time of this entry

- Erbium compilation completion and artifact inspection.
- Runtime testing (no physical device attached).
- Production signing key and release candidate.

## 2026-12-07 — Development build succeeded and passed static verification

### Build result

- Final compile used 14 Ninja workers, `ERBIUM_USE_SISO=false`, zram expanded
  to 28.5 GiB plus a 24 GiB disk swapfile. Ninja completed 7,001 remaining
  edges at 01:02 UTC.
- `VanadiumBrowser.apk` (328 MiB) and `VanadiumConfig.apk` (12 MiB) were
  produced. The `/tmp` out directory is about 18 GiB.
- Version: `158.0.8127.107.0`; browser version code `812710704`, config version
  code `812710700`; minSdk **34 (Android 14)**.
- The browser build was retried after two real defects were found and fixed:
  0006 removed an invalid XML comment from the `<application>` start tag, and
  0007 fixed the config APK label in the GN template (the manifest default was
  not the value used by the config target).

### Artifact verification

- Browser package `io.github.dendizirik.erbium`, label **Erbium**.
- Config package `io.github.dendizirik.erbium.config`, label **Erbium Config**.
- Both APKs signed by the development certificate
  `4ffcee70…`; browser and config signer digests match.
- Native code only `arm64-v8a`; no 32-bit libraries.
- Manifest: `android:allowBackup=false`, `android:memtagMode=async` (AOSP enum
  value 1), no `original-package`.
- Config APK contains `unindexed_ruleset` (5,639,745 bytes) and
  `proto_config.pb2` at APK root; all regional rulesets are present.
- Static checks passed: official arm64 build, CFI/cast, V8 sandbox defines,
  stack protector, stack-clash, `-fwrapv`, zero auto-var-init, seccomp
  dynamic-code restrictions.
- `libchrome.so` shows BTI in the AArch64 GNU property note, imports
  `__stack_chk_fail`, and contains PartitionAlloc MTE strings. Local CFI symbols
  are stripped, so CFI artifact evidence is partial; runtime enforcement is
  unverified.
- Release directory was prepared under `dist/erbium-158.0.8127.107.0/` with
  SHA-256 sums, manifest and source bundle. Nothing was published.

### Remaining limitations

- No physical Android 14+ arm64 device was available; runtime sandbox, MTE,
  content blocking and upgrade tests remain unverified.
- The APK uses the development key and must not be published.
- No production signing key or GitHub repository/release exists yet.
- The separate Phase 2 baseline APK was not completed on this 14 GiB machine;
  the baseline GN configuration and compile flags were inspected instead.
- The config APK still uses the inherited WebView drawable icon; its label is
  fixed. This is a branding limitation.
- Non-English translations may still contain upstream Vanadium wording.

## 2026-12-06 — Persistent incremental builds

- Adopted the existing checkout at Vanadium `158.0.8127.107.0` after
  independently matching the Chromium tree and patched subprojects against the
  signed upstream patches and the local Erbium series. Kept the build output,
  Ninja dependency logs, dependencies, and toolchain cache.
- Source updates now use the same repositories. A completed state binds the
  approved pin, both patch layers, and patched subproject revisions. On an
  interrupted sync or hook, a retry resumes the recorded update. Git blobs
  and modes are compared before reusing patched-source timestamps. Changed
  packaged toolchain identities are built in a fresh output directory and
  the former output is retained.
- The signed Vanadium GN configuration is the source of the production flags.
  The local arm64 build used `is_official_build=true`, `is_cfi=true`,
  `use_cfi_cast=true`, `use_thin_lto=true`, `chrome_pgo_phase=2`, and the
  upstream `use_full_mte=false` setting. Runtime enforcement requires a
  device. Ninja defaults to 12 jobs. Compiler wrappers remain experimental.
- Same-pin verification with the already built APKs used **42 seconds** for
  GN and Ninja and **61 seconds** including source checks, development signing
  and static/artifact checks. The two build APK SHA-256 digests matched their
  pre-verification copies, and both signed APKs passed static verification.
  This is a reuse measurement. A future real Vanadium transition and a full
  clean timing are pending. The initial roughly ten-hour build was
  maintainer-reported across retries and is unsuitable as a clean benchmark.
- A local test used two signed fixture tags to exercise bootstrap, update,
  preserved source timestamps and Ninja metadata, hook failure, build
  rejection during the failure, and retry. The monthly self-hosted workflow
  uses a separate fresh output directory. The hosted monitor probes for newer
  Vanadium tags every two hours.
- The Toshiba backup was staged using copy-on-write copies after Ninja exited.
  Source revisions, input manifests, APKs and Ninja metadata were stable
  across staging. Rootless Podman rejected exporting the local base image
  under the host image policy. Its identifier and installed package inventory
  were recorded for recovery.
- The USB backup archive (25.9 GiB) passed
  the Zstandard integrity check. The SHA-256 manifest and restoration
  instructions are stored alongside it. Signing material was excluded.

## 2026-12-07 — Phase 4/6/7: device runtime, guarded build flow, release prep

### Device runtime evidence

- Device: Android 14 (SDK 34), arm64-v8a; device-specific model and build fingerprint withheld; verified boot green, bootloader locked.
- Installed the development-signed browser and config APKs in user 0. The
  `.2` and `.3` sub-releases upgraded in place with `adb install -r`; browser
  `firstInstallTime` remained 2026-12-07 01:13:28 while version codes increased
  to 812711004 (browser) and 812710703 (config).
- Renderer isolation: sandboxed processes run as `u0_i1`, `u0_i2`, `u0_i5`,
  with UIDs 90001/90002, `Seccomp: 2`, four seccomp filters and SELinux
  `u:r:isolated_app:s0`. Browser, zygote and privileged processes are
  distinct. This verifies process-level isolation, not every syscall rule or
  cross-site process swap.
- MTE: `/proc/cpuinfo` on this MediaTek device does not expose `mte`; no
  runtime MTE success was observed. Marked unsupported/unverified on this
  device, not a statement about MTE-capable hardware.
- Config binding: `cr_RulesetUpdater` discovered the config APK and logged that
  the previous ruleset was not from it, then treated the installed config as
  current. The compiled ruleset contains `googleadservices`.
- Content blocking: still **runtime-unverified**. Public test pages are not
  diagnostic on this network because the router blocks ads. Controlled loopback
  tests were attempted:
  - a self-signed HTTPS page reached the certificate interstitial
    (`ERR_CERT_AUTHORITY_INVALID`, -202); the official build ignored
    `--ignore-certificate-errors` and the SPKI allowlist, and installing a user
    CA required the device unlock credential;
  - `--host-resolver-rules` and `--proxy-server` appeared in logcat but netlog
    showed `proxy_chain: [direct://]` and real DNS queries, so the official
    build did not apply them to the network service;
  - on an HTTP page served from `127.0.0.1`, the direct control loaded but the
    mapped ad request entered DNS and ended with `DNS_TIMED_OUT` (-803), not
    `ERR_BLOCKED_BY_CLIENT` (-20). This may be an IP-literal-origin limitation
    of the filter; it is not proof of blocking or of failure.
- A deterministic content-blocking test needs a clean network with controlled
  DNS, a device where a local CA can be trusted, or a debuggable test build.
  The expected signal is `ERR_BLOCKED_BY_CLIENT` on the ad host while a control
  host loads through the same path, captured with netlog.

### Branding and builds

- Erbium patch 0010 replaced remaining user-visible `Vanadium` names in
  Android strings and security interstitials while preserving
  `GrapheneOS Vanadium` where it describes lineage and preserving upstream
  copyright notices.
- Built and signed `158.0.8127.107.3` (browser version code 812711004).
  Browser SHA-256:
  `ca98bcb5815542f07b8273e9ac991b615eb7b19dc8a9747b174dfd5ce1f9437a`;
  config SHA-256:
  `6cbbd6d651f73c08cbb055ee35b32a693a629b72b95eed0da79b065e4259c49f`.
- Confirmed on-device that the certificate warning now reads
  “Erbium's highest level of security”.

### Guarded build and release flow

- Ran `scripts/update-build.sh` end to end with `ERBIUM_EXT_VERSION=2`:
  source-state verification, incremental build, development signing,
  `verify-release.sh` and static checks passed.
- Ran `scripts/package-release.sh` for `.3`; the release directory contains
  both signed APKs, a source bundle with the ten-patch Erbium series and
  upstream Vanadium patches, checksums and a manifest.
- Fixed a packaging defect: with several sub-releases present,
  `package-release.sh` selected the first matching APK instead of the APK for
  the current version. It now uses the exact `$VERSION` filenames.
- A local dev-signed release candidate exists at
  `dist/erbium-158.0.8127.107.3/`. It is not published and
  `publish-release.sh` still refuses development-signed builds.

### Release readiness and licensing

- Reviewed `LICENSE`, `LICENSE.GPL-2.0`, the Apache/FTL/WebView notes,
  `THIRD_PARTY-NOTICES.md`, the filter-list attribution and the artwork
  licensing statement. Upstream copyright and license files are preserved and
  included in the source bundle.
- The release checklist and Obtainium instructions are present in
  `MAINTAINING.md` and `README.md`. Production key generation, production
  signing and publication remain maintainer gates and were not performed.
- The separate Phase 2 baseline build was not repeated: the current
  `out/Erbium` is needed for the working build and the 14 GiB host cannot
  safely hold another full output. The earlier baseline GN/artifact inspection
  remains the evidence, and this deviation is recorded.

### Open work

- The maintainer announced an upcoming icon and product-name change. Final
  branding, the next rebuild, and the release candidate are therefore held
  until the new name, icon assets, application-ID decision and asset license
  are confirmed.
- Content blocking, MTE, full site isolation and GitHub Actions execution on a
  self-hosted runner remain unverified.

## 2026-12-07 — Product rename: Erbium to Graphite

- The maintainer selected **Graphite** as the product name and supplied the
  `graphite-steel-final-complete.zip` icon kit. "Steel" is the icon colour
  theme, not a product name.
- New application IDs: `io.github.dendizirik.graphite` and
  `io.github.dendizirik.graphite.config`. The old Erbium install remains a
  separate package; the Graphite build is a new installation, not an upgrade.
- Chromium source commit `cba278b89824ddd55f8a76240c39f02e190fb005` renames
  the product, moves `res_erbium_base` to `res_graphite_base`, and replaces
  the Garnet icon resources with the Steel kit (legacy, adaptive, monochrome
  and ldpi variants). It is captured as patch 0011.
- Repository build scripts, environment variables (`GRAPHITE_*`), artifact
  names (`Graphite-*`, `GraphiteConfig-*`), workflows and current
  documentation use the Graphite identity. The build container was renamed to
  `graphite-build`; the development key alias was renamed to `graphite-dev`
  with the same certificate.
- Historical patch files 0001–0010, historical changelog sections and this log
  retain the Erbium name because they record the state at the time. Patch 0011
  is authoritative for the final product name.
- The repository directory `the repository directory` keeps its historical name so
  the existing Podman bind mount and build cache remain valid. It is not
  user-visible branding.
- Rebuilt incrementally in `out/Graphite` after moving the 26 GiB cache from
  `out/Erbium`; the first Graphite build took 665 seconds, and the two icon
  refinements took 294 and 260 seconds. Build `158.0.8127.107.4` has browser
  version code 812711104 and config version code 812710704.
- Browser SHA-256:
  `ffd679f7539b56af5f62516421eff9cc0b552ad93eb9ef12ba88f9b412c1d8a3`;
  config SHA-256:
  `630c599e57d668558932fc8a956ec9685d671287922b6e606e5f30caa1b6c120`.
- The first icon pass exposed two real resource issues: the legacy
  `app_icon.png` was transparent, so Android's white container hid the light
  sectors, and `drawable/ic_launcher` inherited `@android:color/white` from
  `res_base`. Patch 0011 now composites legacy icons on `#18181B` and overlays
  `drawable/ic_launcher`/`ic_launcher_round` with the Graphite adaptive
  background.
- Installed Graphite alongside Erbium on an Android 14 arm64 test device (new application ID,
  so a separate install), verified the Graphite label and Steel launcher icon,
  and repeated the sandbox checks: sandboxed PIDs 20103/20163 use UIDs
  90200/90201, seccomp mode 2 with four filters, and
  `u:r:isolated_app:s0`. `cr_RulesetUpdater` discovered the Graphite config
  APK.
- A clean reinstall after the icon fix set `firstInstallTime` to
  2026-12-07 03:54:06. Content blocking, MTE and full site isolation remain
  unverified.

## 2026-12-07 — Graphite Phase 4/6/7 completion

### Guarded flow and upgrade

- Ran `scripts/update-build.sh` with `GRAPHITE_EXT_VERSION=5`. It verified the
  signed upstream pin, resumed the prepared source, built incrementally,
  signed with the development key, ran `verify-release.sh` and passed the
  static regression checks.
- Installed `.5` over `.4` with `adb install -r`: browser versionCode
  `812711104` → `812711204`, config `812710704` → `812710705`; both
  `firstInstallTime` values were preserved and only `lastUpdateTime` advanced.
  This closes the Graphite-to-Graphite upgrade check.
- Rechecked the upgraded process tree: PIDs 21612/21673 run as UIDs
  90200/90201, seccomp mode 2 with four filters and `u:r:isolated_app:s0`.
- Final development artifacts:
  - browser `Graphite-158.0.8127.107.5-arm64-v8a.apk`, SHA-256
    `41e127cf87f53359053b5eaa23e0890550e52961814d2ff2070ee23a9c3c9f73`;
  - config `GraphiteConfig-158.0.8127.107.5.apk`, SHA-256
    `23a7c43701aa6a82ffcb007b3816badf6f6768a30a359d3f86fe165bbb5e7595`.
- `scripts/package-release.sh` prepared
  `dist/graphite-158.0.8127.107.5/` with both APKs, relative checksums,
  release notes, manifest and the 17 MiB source bundle. Nothing was published;
  the build is development-signed.

### Phase 7 release readiness

- Licensing review covered `LICENSE`, the GPL/Apache/FTL/WebView notes,
  `THIRD_PARTY-NOTICES.md`, the filter-list attribution and the Steel artwork
  statement. The new kit's final license still needs maintainer confirmation;
  the documentation currently carries it under the project's GPL-2.0-only
  terms unless a separate notice is supplied.
- Added `RELEASE-CHECKLIST.md` with the current `.5` candidate hashes, checked
  build/device items and explicit open gates. Release checklist and Obtainium
  filters are updated for the Graphite filenames and package IDs. Obtainium
  cannot be tested until a repository and release exist; publication remains a
  maintainer gate.
- The content-blocking test remains runtime-unverified. The official
  development build ignores `--host-resolver-rules` and `--proxy-server` in the
  network service, and the device requires its unlock credential to install a
  local CA. The reproducible method and the netlog findings are recorded in
  `tests/DEVICE-EVIDENCE-2026-12-07.md`.
- The separate Phase 2 baseline build remains deferred to protect the working
  `out/Graphite` cache on the 14 GiB host. This is recorded as a deliberate
  deviation, not a passed test.
- No external SSD was mounted, so the Graphite release directory has not been
  copied to the backup drive yet.
- No PC power-profile, governor or sleep setting was changed during this work.

### Remaining gates

- Maintainer confirmation of the Steel artwork license.
- A published GitHub repository/release and Obtainium installation test.
- Graphite-to-Graphite upgrade from a production-signed release (only the
  development-signed path is tested).
- Publication remains explicitly forbidden. Production key generation was
  later approved and completed in the separate ceremony below.

## 2026-12-07 — Production key and production-signed RC

- The maintainer explicitly approved creating a production signing key and
  signing a release candidate, while keeping publication forbidden.
- Generated `keys/graphite-release.keystore` (alias `graphite-release`) and
  `keys/production.pass` under mode 0600. Both are gitignored. The password was
  generated into the file without being printed or placed in a command line.
  Certificate SHA-256:
  `78300c8b338df29a4f984d38af13fce1ca02bc8e3c57da633961b3a4c7253e1a`.
- This was an explicit exception to the general offline-key recommendation.
  The agent did not create, verify or claim an offline backup; that remains a
  maintainer task. If the stricter separation is required, the key should be
  rotated after an offline copy is made.
- Rebuilt both APKs with `GRAPHITE_EXT_VERSION=6` and the production
  `config_apk_certdigest`, then signed both with the production key. The
  browser `classes.dex`, `args.gn` and both APK signers all contain
  `78300c8b338df29a4f984d38af13fce1ca02bc8e3c57da633961b3a4c7253e1a`.
- Browser versionCode 812711304, SHA-256
  `5eb9efbc8c04555490daba5a8686a49282d0ecd20d7b2b2819887434cb8413bb`;
  config versionCode 812710706, SHA-256
  `7efe4aac2dd8c50c35bb93c0385237f13916a3820b49787979fae3cabb075e42`.
- Uninstalled the development-signed Graphite build (signer change cannot be
  installed in place) and installed the production RC on an Android 14 arm64 test device.
  Verified the Graphite label, Steel icon, isolated sandbox UIDs 90200/90201,
  seccomp mode 2 with four filters, and `cr_RulesetUpdater` discovery of the
  production config APK.
- A production-signed Graphite-to-Graphite upgrade still needs a second
  production build.
- Published the sanitized source snapshot as `DenDizirik/Graphite` and the
  production-signed `.6` assets as GitHub release `v158.0.8127.107.6`; no
  development-signed APK was uploaded. The public history is a single clean
  root commit; the older local history remains private. Obtainium testing was
  not performed.

## 2026-12-07 — Public presentation and licensing cleanup

- Reduced the public README to the product summary, download links, a compact
  update-delay table and documentation links. Full technical details remain in
  the dedicated documents.
- Recorded the published `.6` release in `data/graphite-releases.json` and the
  generated update history. The README table reports 5d 10h versus Chrome
  Android 158 and 5d 6h versus Vanadium 158; Chrome 159 remains pending
  upstream.
- Consolidated licensing without changing upstream texts: root `LICENSE` is
  the GPL-2.0 text, `NOTICE` carries copyright and attribution, and the three
  Vanadium compatibility exceptions are under `LICENSES/`. This removes the
  misleading pile of similarly named license files at the repository root and
  lets GitHub detect the GPL-2.0 license.
