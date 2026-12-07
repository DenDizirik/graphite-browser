# Device runtime evidence — 2026-12-07

This is a factual record of the first physical-device test. It is not a
substitute for a clean-network content-blocking test or for MTE-capable
hardware testing.

## Device

- Model: Android 14 arm64 test device (model withheld)
- Android: 14 (SDK 34)
- ABI list: `arm64-v8a,armeabi-v7a,armeabi`
- Build fingerprint: withheld (device-specific identifier)
- Verified boot state: `green`, bootloader locked
- Test user: owner (user 0)

## Artifacts

Tested development build: `158.0.8127.107.1`.

- Browser `io.github.dendizirik.erbium`, versionCode 812710804, minSdk 34,
  arm64-v8a only.
- Config `io.github.dendizirik.erbium.config`, versionCode 812710701.
- Browser SHA-256:
  `4a70ad4e5741e303f08de94816a973cf0a8536e9cc0a12a538d04a2d930800e8`
- Config SHA-256:
  `5dfe4fa1d8bcff950da20748e43ac9a21e808763a3ff770fe97b5482347f6a20`
- Both signed by the development certificate digest
  `4ffcee7074e6d0e59b8ab8e0a06a4a6a847ac8d717a6f40fe995a8d023cd291b`.

## Install and upgrade

- First install: 2026-12-07 01:13:28.
- Upgrade from versionCode 812710704 to 812710804 via `adb install -r`:
  - browser `firstInstallTime` remained 2026-12-07 01:13:28;
  - browser `lastUpdateTime` became 2026-12-07 02:17:13;
  - config upgraded from 812710700 to 812710701, firstInstallTime preserved.
- Browser and config were installed in user 0.

## Renderer isolation and seccomp

`adb shell ps -A` showed distinct browser, zygote, privileged and isolated
sandboxed processes. Relevant output:

```
u0_a321  io.github.dendizirik.erbium
u0_a321  io.github.dendizirik.erbium_zygote
u0_i1    ...:sandboxed_process0:...SandboxedProcessService0
u0_i2    ...:sandboxed_process0:...SandboxedProcessService0
u0_i5    ...:sandboxed_process0:...SandboxedProcessService0
u0_a321  ...:privileged_process0
```

For sandboxed PIDs 3120 and 3131:

```
Uid: 90001 / 90002
Seccomp: 2
Seccomp_filters: 4
SELinux: u:r:isolated_app:s0:c512,c768
```

Chromium also logged `isIsolatedProcess=true` for the sandboxed process on
startup. This verifies Android isolated-process sandboxing and seccomp mode 2
with four filters at the process level. It does not prove every seccomp
syscall rule or cross-site process-swap behaviour.

## MTE

`/proc/cpuinfo` on this MediaTek device did not expose `mte`, and no runtime
MTE success message was observed. MTE is **unsupported/unverified on this
device**; this says nothing about MTE-capable arm64 hardware.

## Config APK binding

`logcat` contained:

```
cr_RulesetUpdater: Previous version is not from config apk, treating as outdated.
```

This shows that the browser discovered the signed config APK and entered the
ruleset-update path. It does not prove that an individual ad request was
filtered.

## Build .3 addendum

Tested development build: `158.0.8127.107.3`.

- Browser versionCode 812711004; SHA-256
  `ca98bcb5815542f07b8273e9ac991b615eb7b19dc8a9747b174dfd5ce1f9437a`.
- Config versionCode 812710703; SHA-256
  `6cbbd6d651f73c08cbb055ee35b32a693a629b72b95eed0da79b065e4259c49f`.
- Upgrade from `.2` to `.3` preserved `firstInstallTime` (2026-12-07
  01:13:28) and increased both version codes.
- Branding patch 0010 was confirmed in the certificate warning: the English
  text now reads “Erbium's highest level of security” instead of “Vanadium's”.

## Content blocking test limitation

Public ad-block test pages are not acceptable evidence on this network: the
router has a built-in ad blocker and the provider has blacklists. Several
controlled loopback tests were attempted:

- HTTPS with a self-signed certificate reached the certificate interstitial
  (`net::ERR_CERT_AUTHORITY_INVALID`, -202). The official build ignored
  `--ignore-certificate-errors` and `--ignore-certificate-errors-spki-list`,
  and a user CA could not be installed without the device unlock credential.
- `--host-resolver-rules` and `--proxy-server` were present in
  `chrome-command-line` and in logcat, but netlog showed `proxy_chain:
  [direct://]` and real DNS queries for both the ad and control hosts. The
  official build did not apply these test switches to the network service.
- On an HTTP page served from `127.0.0.1`, the direct control image loaded, but
  the mapped ad and control hostnames did not reach the server. Netlog showed
  the ad request entering DNS and ending with `DNS_TIMED_OUT` (-803), not
  `ERR_BLOCKED_BY_CLIENT` (-20). This may be because the subresource filter
  does not activate for an IP-literal document origin, or because the ruleset
  did not match in that configuration; it is not proof of blocking.
- A later test served the page from `http://localtest.me:8888`, which resolves
  to 127.0.0.1 but is not an IP-literal origin. The page loaded after manually
  continuing past the HTTPS-only warning, and the local control image loaded.
  The ad request did not reach the local server. However, after the Graphite
  reinstall the official build wrote a zero-byte netlog file, so this absence
  cannot be distinguished from DNS failure. It is recorded as suggestive only,
  not as proof.
- The config APK ruleset does contain `googleadservices` and the browser logged
  `cr_RulesetUpdater` activity, so the assets and discovery path are present.

The result is therefore **runtime-unverified**, not passed and not failed.

A deterministic test requires one of: a clean network with controlled DNS, a
device where a local test CA can be trusted, or a debuggable test build. The
strongest expected signal is `net::ERR_BLOCKED_BY_CLIENT (-20)` on the ad host
while a control host loads through the same path, captured with netlog.

## Graphite build addendum

Tested development build: `158.0.8127.107.4`.

- Browser package `io.github.dendizirik.graphite`, versionCode 812711104,
  versionName `158.0.8127.107.4`, minSdk 34, arm64-v8a only.
- Config package `io.github.dendizirik.graphite.config`, versionCode 812710704.
- Browser SHA-256:
  `ffd679f7539b56af5f62516421eff9cc0b552ad93eb9ef12ba88f9b412c1d8a3`.
- Config SHA-256:
  `630c599e57d668558932fc8a956ec9685d671287922b6e606e5f30caa1b6c120`.
- Graphite was installed alongside the earlier Erbium packages. Because the
  application ID changed, this is a separate installation, not an upgrade.
  A clean reinstall was performed after the icon overlay change; the final
  `firstInstallTime` was 2026-12-07 03:54:06.
- The label is **Graphite** and the launcher search result renders the Steel
  three-sector mark on the dark adaptive background. On this OEM build,
  Settings wraps the icon in a white container, so App Info is not a reliable
  background check; the launcher result is the visual evidence.
- Launch log confirms the Graphite product name in first-run UI.
- After a clean launch, `ps -A` showed distinct browser, zygote, privileged and
  isolated sandboxed processes. For PIDs 20103 and 20163:

```
Uid: 90200 / 90201
Seccomp: 2
Seccomp_filters: 4
SELinux: u:r:isolated_app:s0:c512,c768
```

  `cr_SplitCompatApp` logged `isIsolatedProcess=true` for both sandboxed
  processes.
- `cr_RulesetUpdater` logged that the previous ruleset was not from the config
  APK and treated it as outdated, so Graphite discovered the new signed config
  package. This still does not prove an individual ad request was filtered.
- Content blocking remains **runtime-unverified** for the reasons above.

### Graphite-to-Graphite upgrade

- Installed `158.0.8127.107.5` over `.4` with `adb install -r`.
- Browser versionCode `812711104` → `812711204`; config
  `812710704` → `812710705`.
- Browser and config `firstInstallTime` remained `2026-12-07 03:54:06` and
  `2026-12-07 03:54:07`; `lastUpdateTime` advanced to 04:18.
- Rechecked the upgraded process tree: sandboxed PIDs 21612/21673 still use
  UIDs 90200/90201, seccomp mode 2 with four filters and
  `u:r:isolated_app:s0`.
- `158.0.8127.107.5` browser SHA-256:
  `41e127cf87f53359053b5eaa23e0890550e52961814d2ff2070ee23a9c3c9f73`;
  config SHA-256:
  `23a7c43701aa6a82ffcb007b3816badf6f6768a30a359d3f86fe165bbb5e7595`.

## Production-signed release candidate `.6`

- Production certificate SHA-256:
  `78300c8b338df29a4f984d38af13fce1ca02bc8e3c57da633961b3a4c7253e1a`.
- Browser package `io.github.dendizirik.graphite`, versionCode 812711304,
  versionName `158.0.8127.107.6`, SHA-256
  `5eb9efbc8c04555490daba5a8686a49282d0ecd20d7b2b2819887434cb8413bb`.
- Config package `io.github.dendizirik.graphite.config`, versionCode 812710706,
  SHA-256
  `7efe4aac2dd8c50c35bb93c0385237f13916a3820b49787979fae3cabb075e42`.
- Both APK signers match the production digest. The same digest is baked into
  `out/Graphite/args.gn` and found in the browser `classes.dex`, so the config
  APK binding is consistent.
- The development-signed Graphite package was uninstalled first because a
  signer change cannot be installed in place. The production RC was then
  installed cleanly; `firstInstallTime` is 2026-12-07 04:41:36 (browser) and
  04:41:37 (config).
- Rechecked after installation: label Graphite, Steel launcher icon, isolated
  sandbox UIDs 90200/90201, seccomp mode 2 with four filters and
  `u:r:isolated_app:s0`. `cr_RulesetUpdater` logged that the previous ruleset
  was not from the config APK, so the production-signed config was discovered.
- A production-signed Graphite-to-Graphite upgrade has not been tested; it
  requires a second production build.

## Not tested

- Content blocking against a controlled ad URL.
- MTE on capable hardware.
- Full seccomp policy coverage.
- Cross-site renderer swapping / site-isolation UI.
- Production-signed Graphite-to-Graphite in-place upgrade.
- Obtainium installation/upgrade.
- Release publication.
