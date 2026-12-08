<p align="center">
  <img src="icon.png" width="132" alt="Graphite logo">
</p>

<h1 align="center">Graphite</h1>

<p align="center">
  A security-first browser for Android with built-in privacy protections.<br>
  Based on GrapheneOS Vanadium.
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
  <a href="docs/HARDENING.md">Hardening</a> ·
  <a href="SECURITY.md">Security</a>
</p>

<p align="center">
  <a href="https://apps.obtainium.imranr.dev/redirect?r=obtainium%3A%2F%2Fapp%2F%257B%2522id%2522%253A%2522app.graphitebrowser.android%2522%252C%2522url%2522%253A%2522https%253A%252F%252Fgithub.com%252FDenDizirik%252Fgraphite-browser%2522%252C%2522author%2522%253A%2522DenDizirik%2522%252C%2522name%2522%253A%2522Graphite%2522%257D"><img src="https://raw.githubusercontent.com/ImranR98/Obtainium/c570dccb097e7d5593234c369a359b730a128d5a/assets/graphics/badge_obtainium.png" width="176" alt="Get Graphite on Obtainium"></a>
</p>

---

## What Graphite is

Graphite is [Vanadium](https://github.com/GrapheneOS/Vanadium) adapted to run
on regular Android phones. It brings over Vanadium's browser hardening and
built-in ad and tracker blocking.

## Security and privacy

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
| [158.0.8127.107.7](https://github.com/DenDizirik/graphite-browser/tree/v158.0.8127.107.7) · **First release** | 158.0.8127.107 | 5d 16h 28m | 158.0.8127.107.0 | 5d 12h 40m |
| [158.0.8127.107.9](https://github.com/DenDizirik/graphite-browser/tree/v158.0.8127.107.9) | 158.0.8127.107 | 6d 11h 24m | 158.0.8127.107.0 | 6d 7h 37m |
| [158.0.8127.107.13](https://github.com/DenDizirik/graphite-browser/releases/tag/v158.0.8127.107.13) | 158.0.8127.107 | 7d 1h 10m | 158.0.8127.107.0 | 6d 21h 23m |

The table keeps historical rows. Older release assets are no longer published;
their links point to the corresponding Git tags. The
[update history](SECURITY-UPDATE-HISTORY.md) retains the full data.

## Verify with AppVerifier

1. Install [AppVerifier from Accrescent](https://accrescent.app/app/dev.soupslurpr.appverifier).
2. Open the [latest release notes](https://github.com/DenDizirik/graphite-browser/releases/latest).
   The notes contain Graphite's package name, the release signing certificate
   SHA-256 fingerprint in a code block with a copy button, and a short
   AppVerifier instruction.
3. Copy the package name and fingerprint from the release notes.
4. In your file manager, select the downloaded Graphite APK and choose
   **Share → AppVerifier**.
5. Tap **Verify from clipboard** and look for **SUCCESS** under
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

## Known limitations

- **Filter and Config updates require a new release:** GrapheneOS Vanadium
  ships a separate `app.vanadium.config` APK, so its content-blocking lists and
  Config data can update independently of the browser. Graphite does not ship a
  separate Config APK: EasyList, EasyPrivacy, Anti-Adblock, regional rulesets
  and Config feature data are compiled into the signed browser APK. New lists
  or Config changes therefore arrive only with a new Graphite APK/release.
  Signed security components such as CRLSet and PKI metadata still use
  Chromium's Component Updater.
- **Component updates:** Graphite contacts Chromium’s HTTPS update service
  directly for signed security components. Google can see the client IP.
  See the [network audit](docs/NETWORK-AUDIT.md).
- **Fingerprinting:** The protection strategy is being evaluated for the wider
  range of Android devices supported by Graphite.
  [See discussion](https://discuss.grapheneos.org/d/11183-vanadium-on-other-os-planned/5).
- **Safe Browsing is disabled by default:** Graphite does not provide Chrome's
  Safe Browsing warnings or Google Play Protect integration. This is a
  deliberate privacy/security trade-off; see
  [docs/SAFE-BROWSING.md](docs/SAFE-BROWSING.md).
- **Permissions and dependencies:** Some are inherited from Chromium and Vanadium.

## Credits

Graphite is built on the work of the Chromium and GrapheneOS Vanadium
communities. Content-blocking data comes from the EasyList authors and regional
list maintainers. See [NOTICE](NOTICE), [LICENSES](LICENSES/) and
[LICENSES/THIRD_PARTY-NOTICES.md](LICENSES/THIRD_PARTY-NOTICES.md).

Graphite is an independent project and is not affiliated with, endorsed by, or
sponsored by GrapheneOS, Google or the Chromium project.
