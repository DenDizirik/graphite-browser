# Graphite

Graphite is an open-source Android browser based on [Vanadium](https://github.com/GrapheneOS/Vanadium). It brings Vanadium's browser-level security features to standard Android, including HTTPS-only browsing by default and blocking third-party cookies. Content-blocking filter lists are bundled in the browser APK.

## Download

[Get Graphite from Releases](https://github.com/DenDizirik/graphite-browser/releases/latest). It requires **Android 14 or later** on a **64-bit ARM device**.

Install **Graphite**. Built-in ad and tracker blocking is included; no separate config app is needed.

## Security update delays

| Graphite release | Matching Chrome for Android | Delay after Chrome | Matching Vanadium | Delay after Vanadium |
| --- | --- | --- | --- | --- |
| [158.0.8127.107.6](https://github.com/DenDizirik/graphite-browser/releases/tag/v158.0.8127.107.6) · Dec 7, 2026 | [158.0.8127.107](https://chromereleases.googleblog.com/2026/12/chrome-for-android-update.html?hl=en) · Dec 1 | **5d 10h 45m** | [158.0.8127.107.0](https://github.com/GrapheneOS/Vanadium/releases/tag/158.0.8127.107.0) · Dec 1 | **5d 6h 57m** |

Each delay measures the time from the matching upstream release to the public Graphite release. Chrome dates come from [Chromium Dash](https://chromiumdash.appspot.com/fetch_releases?channel=Stable&platform=Android&num=100). Vanadium and Graphite dates come from GitHub Releases. Times are UTC and delays are rounded to the nearest minute.

<details>
<summary><strong>What Graphite preserves from GrapheneOS Vanadium</strong></summary>

- CFI, stack protector, stack-clash protection, zero-initialized locals and the V8 heap sandbox.
- Android renderer sandbox and seccomp, isolated renderer UIDs, site isolation and state partitioning.
- HTTPS-only defaults, third-party cookie blocking and reduced client hints.
- Native content blocking through the bundled filter lists.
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
