# Graphite

**A hardened Chromium browser for Android.**

Graphite is an independent, open-source Android browser built from
[GrapheneOS Vanadium](https://github.com/GrapheneOS/Vanadium). It keeps
Vanadium's portable hardening and adds a signed config APK for native content
blocking. No extensions, telemetry, crypto or AI features.

> **Status:** production-signed `158.0.8127.107.6` is published. Renderer
> isolation, seccomp, isolated UIDs and the Graphite/Steel identity were
> verified on an Android 14 arm64 device. Content blocking, MTE and full site
> isolation remain runtime-unverified.

## Download

[Latest release](https://github.com/DenDizirik/Graphite/releases/tag/v158.0.8127.107.6)
· Android 14 (API 34) or later · arm64 only.

| APK | Package | Purpose |
|---|---|---|
| `Graphite-<version>-arm64-v8a.apk` | `io.github.dendizirik.graphite` | browser |
| `GraphiteConfig-<version>.apk` | `io.github.dendizirik.graphite.config` | content-blocking lists and configuration |

Both APKs are signed by the same production key. The browser works without the
config APK, but native content blocking requires it.

## Update delays

| Graphite | Chrome Android | Vanadium | Graphite released | vs Chrome | vs Vanadium |
|---|---|---|---|---|---|
| `158.0.8127.107.6` | `158.0.8127.107` | `158.0.8127.107.0` | 2026-12-07 | **5d 10h** | **5d 6h** |
| — | `159.0.8154.58` | pending upstream | — | — | — |

Chrome `158.0.8127.107` was released on 2026-12-01; Vanadium
`158.0.8127.107.0` was tagged on 2026-12-01 23:36 UTC. The full generated
history is in [SECURITY-UPDATE-HISTORY.md](SECURITY-UPDATE-HISTORY.md).

## Documentation

| Document | Contents |
|---|---|
| [SECURITY-MITIGATIONS.md](SECURITY-MITIGATIONS.md) | protection inventory and verification status |
| [BUILDING.md](BUILDING.md) | reproducible build instructions |
| [ARCHITECTURE.md](ARCHITECTURE.md) | source layers, config APK and signing |
| [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md) | release status and open gates |
| [DEVELOPMENT-LOG.md](DEVELOPMENT-LOG.md) | engineering log |
| [THIRD_PARTY-NOTICES.md](THIRD_PARTY-NOTICES.md) | Chromium, Vanadium and filter-list attribution |

## Licensing

Graphite-specific changes are **GPL-2.0-only**; the full text is in
[LICENSE](LICENSE). Vanadium-derived portions keep the upstream GPL-2.0-only
terms with the compatibility exceptions in [LICENSES/](LICENSES/README.md).
Chromium and third-party components retain their own licenses; see
[THIRD_PARTY-NOTICES.md](THIRD_PARTY-NOTICES.md). The copyright and attribution
notice is in [NOTICE](NOTICE).

Graphite is **not affiliated with, endorsed by, or sponsored by GrapheneOS**.
"Vanadium" and "GrapheneOS" describe the technical origin only.
