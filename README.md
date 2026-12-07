<div align="center">

<img src="branding/github-web/logo-256.png" width="112" height="112" alt="Graphite browser icon">

# Graphite

**A security-first Android browser with built-in privacy protections, including ad and tracker blocking.**

Open source and based on [Vanadium](https://github.com/GrapheneOS/Vanadium).

[**Download the APK**](https://github.com/DenDizirik/graphite-browser/releases/latest) · [Release history](https://github.com/DenDizirik/graphite-browser/releases)

<a href="https://apps.obtainium.imranr.dev/redirect?r=obtainium%3A%2F%2Fapp%2F%257B%2522id%2522%253A%2522io.github.dendizirik.graphite%2522%252C%2522url%2522%253A%2522https%253A%252F%252Fgithub.com%252FDenDizirik%252Fgraphite-browser%2522%252C%2522author%2522%253A%2522DenDizirik%2522%252C%2522name%2522%253A%2522Graphite%2522%257D"><img src="https://raw.githubusercontent.com/ImranR98/Obtainium/c570dccb097e7d5593234c369a359b730a128d5a/assets/graphics/badge_obtainium.png" width="176" alt="Get Graphite on Obtainium"></a>

Android 14 or later · 64-bit ARM

</div>

## About Graphite

Graphite is Vanadium adapted to run on regular Android phones.

## Security update delays

| Graphite release | Matching Chrome for Android | Delay after Chrome | Matching Vanadium | Delay after Vanadium |
| --- | --- | --- | --- | --- |
| [158.0.8127.107.7](https://github.com/DenDizirik/graphite-browser/releases/tag/v158.0.8127.107.7) · **First available release** · Dec 7, 2026 | [158.0.8127.107](https://chromereleases.googleblog.com/2026/12/chrome-for-android-update.html?hl=en) · Dec 1 | **5d 16h 28m** | [158.0.8127.107.0](https://github.com/GrapheneOS/Vanadium/releases/tag/158.0.8127.107.0) · Dec 1 | **5d 12h 40m** |

Each delay measures the time from the matching upstream release to the public Graphite release. Chrome dates come from [Chromium Dash](https://chromiumdash.appspot.com/fetch_releases?channel=Stable&platform=Android&num=100). Vanadium and Graphite dates come from GitHub Releases.

<details>
<summary><strong>What Graphite preserves from GrapheneOS Vanadium</strong></summary>

- CFI, stack protector, stack-clash protection, zero-initialized locals and the V8 heap sandbox.
- Android renderer sandbox and seccomp, isolated renderer UIDs, site isolation and state partitioning.
- HTTPS-only defaults, third-party cookie blocking and reduced client hints.
- Native content blocking through the bundled official Vanadium filter lists.
- No extensions, active telemetry, crypto or AI features.

</details>

<details>
<summary><strong>What Graphite cannot preserve on standard Android</strong></summary>

- GrapheneOS `hardened_malloc` and kernel/SELinux dynamic-code restrictions.
- Guaranteed MTE operation on hardware that does not expose it.
- GrapheneOS connectivity-check and coarse-location APIs; fallback behaviour applies where those APIs are absent.
- GrapheneOS-level operating-system hardening or security equivalence.

</details>

## License

Graphite-specific changes use [GPL-2.0-only](LICENSE). See the [upstream license exceptions](LICENSES/README.md), [third-party licenses](LICENSES/THIRD_PARTY-NOTICES.md), and [attribution](NOTICE).

Graphite is an independent project. Some Vanadium protections depend on GrapheneOS itself. The [project notice](NOTICE) explains the relationship.
