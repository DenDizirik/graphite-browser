<p align="center">
  <img src="branding/github-web/logo-1024.png" width="132" alt="Graphite logo">
</p>

<h1 align="center">Graphite</h1>

<p align="center">
  A security-first browser for Android with built-in privacy protections.<br>
  Based on GrapheneOS Vanadium and distributed as a single APK.
</p>

<p align="center">
  <a href="https://github.com/DenDizirik/graphite-browser/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/DenDizirik/graphite-browser?display_name=tag&sort=semver"></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/badge/license-GPL--2.0--only-blue"></a>
  <a href="BUILDING.md"><img alt="Android" src="https://img.shields.io/badge/Android-14%2B-green"></a>
  <a href="https://github.com/DenDizirik/graphite-browser/actions/workflows/repository-checks.yml"><img alt="CI" src="https://github.com/DenDizirik/graphite-browser/actions/workflows/repository-checks.yml/badge.svg"></a>
</p>

<p align="center">
  <a href="https://github.com/DenDizirik/graphite-browser/releases">GitHub Releases</a> ·
  <a href="docs/ARCHITECTURE.md">Architecture</a> ·
  <a href="docs/HARDENING.md">Hardening</a>
</p>

<p align="center">
  <a href="https://github.com/DenDizirik/graphite-browser/releases/download/v158.0.8127.107.9/Graphite-158.0.8127.107.9-arm64-v8a.apk"><img src="branding/github-web/download-apk.svg" height="56" alt="Download the APK (ARM64)"></a>
  <a href="https://apps.obtainium.imranr.dev/redirect?r=obtainium%3A%2F%2Fapp%2F%257B%2522id%2522%253A%2522io.github.dendizirik.graphite%2522%252C%2522url%2522%253A%2522https%253A%252F%252Fgithub.com%252FDenDizirik%252Fgraphite-browser%2522%252C%2522author%2522%253A%2522DenDizirik%2522%252C%2522name%2522%253A%2522Graphite%2522%257D"><img src="https://raw.githubusercontent.com/ImranR98/Obtainium/c570dccb097e7d5593234c369a359b730a128d5a/assets/graphics/badge_obtainium.png" width="176" alt="Get Graphite on Obtainium"></a>
</p>

---

## What Graphite is

Graphite is [Vanadium](https://github.com/GrapheneOS/Vanadium) adapted to run
on regular Android phones. It brings over Vanadium's browser hardening and
ships built-in ad and tracker blocking in a single APK.

## Security and privacy

Graphite ships one APK with built-in ad and tracker blocking. It compiles
EasyList, EasyPrivacy, Anti-Adblock and 20 regional rulesets using Vanadium's
tools. The rules ship with browser updates.

**Planned:** Memory Tagging Extension (MTE) on compatible Android devices.
Runtime verification is pending.

<details>
<summary><strong>What’s ported from Vanadium</strong></summary>

- **Compiler hardening:** CFI, ThinLTO, stack protector, stack-clash protection,
  zero-initialized locals, V8 sandbox and BTI.
- **JITless by default:** JavaScript runs without a JIT. WebAssembly uses the
  DrumBrake interpreter with bounds checks. Sites can be granted a JIT exception.
- **Site isolation:** Origin-keyed SiteInstances, out-of-process frames,
  isolated renderer UIDs, `NoNewPrivs` and seccomp. Back/forward cache (BFCache)
  preserves isolation when restoring a page.
- **Telemetry off by default:** Metrics, crash uploads, variations, domain
  reliability, Omaha update checks and component-updater pings are disabled.
  Signed security components use Chromium's Google endpoints in Graphite.
  See the [network audit](docs/NETWORK-AUDIT.md).

</details>

<details>
<summary><strong>What can’t be ported</strong></summary>

- The GrapheneOS system allocator (`hardened_malloc`) and its kernel and SELinux
  hardening, including system-level restrictions on dynamic code execution.
- GrapheneOS integration with verified boot and its OS and app update system.
- GrapheneOS APIs for connectivity checks and coarse location. Graphite uses
  Android fallbacks where available.

</details>

## Security update delays

| Public release | Chrome for Android | Delay after Chrome | Vanadium | Delay after Vanadium |
| --- | --- | --- | --- | --- |
| [158.0.8127.107.7](https://github.com/DenDizirik/graphite-browser/releases/tag/v158.0.8127.107.7) · **First release** | 158.0.8127.107 | 5d 16h 28m | 158.0.8127.107.0 | 5d 12h 40m |
| [158.0.8127.107.9](https://github.com/DenDizirik/graphite-browser/releases/tag/v158.0.8127.107.9) | 158.0.8127.107 | 6d 11h 24m | 158.0.8127.107.0 | 6d 7h 37m |

Both releases use the same upstream versions. The first row records the
project launch. The [update history](SECURITY-UPDATE-HISTORY.md) describes how
upstream releases are tracked.

## Verify with AppVerifier

1. Install [AppVerifier from Accrescent](https://accrescent.app/app/dev.soupslurpr.appverifier).
2. Copy both lines below. They contain Graphite's package name and the SHA-256
   fingerprint of its release signing certificate.

```text
io.github.dendizirik.graphite
78:30:0C:8B:33:8D:F2:9A:4F:98:4D:38:AF:13:FC:E1:CA:02:BC:8E:3C:57:DA:63:39:61:B3:A4:C7:25:3E:1A
```

3. In your file manager, select the downloaded Graphite APK and choose
   **Share → AppVerifier**.
4. Tap **Verify from clipboard** and look for **SUCCESS** under
   **Verification Status**.

## Self-built Config

Graphite does not embed the official Vanadium Config APK. It compiles the 22
`proto_config.pb2` / `unindexed_ruleset*` resources itself from fixed lists:

```bash
scripts/update-filter-lists.sh --from-dir <snapshot>   # explicit update only
scripts/build-config.sh
scripts/verify-config-reproducibility.sh --report /tmp/config-report.json
```

Two independent builds produce **22/22 byte-identical** resources and an
identical manifest. The source lock records every URL, retrieval date, version,
SHA-256, license and attribution. See [docs/CONFIG-BUILD.md](docs/CONFIG-BUILD.md).

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Hardening](docs/HARDENING.md)
- [Privacy and network audit](docs/NETWORK-AUDIT.md)
- [Components](docs/COMPONENTS.md)
- [Permissions](docs/PERMISSIONS.md)
- [Dependencies and SBOM](docs/DEPENDENCIES.md)
- [Tests and results](docs/testing/README.md)
- [Verification](docs/VERIFICATION.md)
- [Config build](docs/CONFIG-BUILD.md)
- [Config versioning](docs/config-versioning.md)
- [Obtainium setup](docs/OBTAINIUM.md)
- [Fingerprinting](docs/FINGERPRINTING.md)
- [Known limitations](KNOWN-LIMITATIONS.md)
- [Building](BUILDING.md)
- [Contributing](CONTRIBUTING.md)
- [Changelog](CHANGELOG.md)

## Known limitations

- **Independent clean Chromium build** is not claimed.
- **Safe Browsing is disabled by default**; this is a deliberate privacy
  trade-off, not a claim that Safe Browsing is unnecessary.
- **Component updates:** Graphite contacts Chromium’s HTTPS update service
  directly for signed security components. Google can see the client IP.
  See the [network audit](docs/NETWORK-AUDIT.md).
- **Fingerprinting and some upstream permissions/dependencies** are inherited
  from Chromium/Vanadium and are not fully eliminated.
- **Bulgarian coverage is narrower than the original list.** The unlicensed
  `stanev.org` list was replaced with the GPL-3.0-only AdGuard Bulgarian filter;
  AdGuard-specific syntax unsupported by Chromium's converter is dropped. See
  [LICENSES/FILTER-LISTS.md](LICENSES/FILTER-LISTS.md).

## Credits

Graphite is built on the work of the Chromium and GrapheneOS Vanadium
communities. Content-blocking data comes from the EasyList authors and regional
list maintainers. See [NOTICE](NOTICE), [LICENSES](LICENSES/) and
[LICENSES/THIRD_PARTY-NOTICES.md](LICENSES/THIRD_PARTY-NOTICES.md).

Graphite is an independent project and is not affiliated with, endorsed by, or
sponsored by GrapheneOS, Google or the Chromium project.
