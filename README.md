# Graphite

**A hardened Chromium browser for Android.**

Graphite is an independent, open-source Android browser built from
[GrapheneOS Vanadium](https://github.com/GrapheneOS/Vanadium), which is itself
a privacy- and security-hardened Chromium. Graphite exists so that the portable
parts of Vanadium's hardening can be used on standard Android devices, without
root, privileged permissions, or operating-system modifications.

> **Project status: pre-release.** A production-signed Graphite arm64 release
> candidate (`158.0.8127.107.6`) is installed alongside the earlier Erbium
> build on an Android 14 arm64 test device. Renderer isolation, seccomp,
> isolated UIDs, the Graphite label and the Steel launcher icon were verified.
> Native content blocking, MTE and full site-isolation behaviour remain
> unverified. Published as GitHub release `v158.0.8127.107.6`; the production
> key backup is a maintainer task. See
> [SECURITY-MITIGATIONS.md](SECURITY-MITIGATIONS.md) and
> [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md).

## Design

```
Chromium  →  Vanadium  →  Graphite
```

Graphite does **not** reconstruct Vanadium's hardening in a separate fork and
does **not** repackage precompiled Vanadium APKs. The build fetches the exact
pinned Chromium and Vanadium revisions, applies all 306 Vanadium patches, then
applies a small, reviewed Graphite patch series:

- independent application ID and release signing identity;
- original name and icon;
- standard-Android compatibility adjustments;
- removal of Vanadium-specific update endpoints;
- build and release infrastructure.

The pinned upstream revisions, tag object hashes and patch-series checksums are
in [`config/upstream.json`](config/upstream.json).

## What Graphite preserves

Subject to verification on real hardware, Graphite carries Vanadium's portable
hardening, including:

- Control Flow Integrity and CFI cast on arm64;
- `-fstack-protector-strong`, stack-clash protection, `-fwrapv` and zero
  automatic-variable initialization;
- Chromium's renderer sandbox and seccomp-BPF policy, plus Vanadium's
  dynamic-code restrictions in JITless processes;
- strict site isolation, origin-keyed process isolation, third-party cookie
  blocking, cache and connection partitioning;
- HTTPS-only mode, HTTPS component updates, certificate transparency and
  Local Network Access checks;
- WebGPU disabled by default, reduced user-agent and client hints, reduced
  Accept-Language, Global Privacy Control/DNT behaviour;
- Vanadium's native content-blocking implementation (Chromium's subresource
  filter), including bundled filter lists in the Graphite Config APK;
- no extensions, no extension store, no added telemetry, no crypto or AI
  features.

## What Graphite cannot preserve on standard Android

Some Vanadium protections depend on GrapheneOS or on hardware:

- GrapheneOS `hardened_malloc` is the system allocator on GrapheneOS. Graphite
  uses Android's allocator and Chromium's PartitionAlloc; it cannot replace the
  system allocator without root or OS changes.
- GrapheneOS kernel/SELinux dynamic-code restrictions and the corresponding
  OS setting are not available. Graphite retains the per-site JavaScript/JIT
  controls and the seccomp W^X enforcement that applies when a process runs
  JITless, but it does not claim system-wide JITless execution by default.
- Memory Tagging Extension depends on arm64 hardware and kernel support. The
  code is portable, but runtime operation is unverified on stock devices.
- Shadow call stacks are not enabled in the pinned Vanadium GN configuration.
  Graphite does not claim them; enabling them would require a separate build and
  test change.
- GrapheneOS-specific connectivity-check and coarse-location APIs are detected
  at runtime and are absent on stock Android; fallback behaviour applies.
- Vanadium's component-update service and signing keys are not reused. Graphite
  operates no component-update service of its own; remaining security
  components use Chromium's upstream HTTPS endpoints and Graphite does not point
  at `vanadium.app`.

**Graphite does not claim security equivalence with Vanadium running on
GrapheneOS.** See [SECURITY-MITIGATIONS.md](SECURITY-MITIGATIONS.md) for the
per-protection inventory and [SCOPE.md](SCOPE.md) for explicit non-goals.

## Installation

Graphite targets arm64 devices running **Android 14 (API 34) or later**; this is
the minimum declared by the built APK. The production-signed
`158.0.8127.107.6` release is available at
<https://github.com/DenDizirik/Graphite/releases/tag/v158.0.8127.107.6>.
Obtainium-compatible assets are attached, but Obtainium itself has not been
tested yet. Two APKs are required:

| APK | Package | Purpose |
|---|---|---|
| `Graphite-<version>-arm64-v8a.apk` | `io.github.dendizirik.graphite` | browser |
| `GraphiteConfig-<version>.apk` | `io.github.dendizirik.graphite.config` | native content-blocking lists and configuration |

The browser works without the config APK, but native content blocking requires
the config APK. Both are signed by the same release key; the browser verifies
the config APK's signing certificate digest.

Obtainium can track the same GitHub repository twice, once with an APK filter
for `Graphite-.*-arm64-v8a\.apk` and once for `GraphiteConfig-.*\.apk`. Exact
instructions will be published with the first release.

No custom domain or standalone website is required.

## Building

See [BUILDING.md](BUILDING.md). A full Chromium build needs substantially more
than a typical CI runner provides: plan for 100+ GiB of free disk and at least
16 GiB of RAM; 32 GiB is the comfortable baseline. The reference build machine
used for this project has 16 cores, 14 GiB RAM and 1.1 TiB free storage, so
builds use reduced parallelism and are documented as such.

## Documentation

| Document | Contents |
|---|---|
| [ARCHITECTURE.md](ARCHITECTURE.md) | source layers, build flow, config APK, signing |
| [SCOPE.md](SCOPE.md) | in-scope and out-of-scope work |
| [SECURITY.md](SECURITY.md) | reporting, threat model, non-claims |
| [SECURITY-MITIGATIONS.md](SECURITY-MITIGATIONS.md) | mitigation inventory and verification status |
| [SECURITY-UPDATE-HISTORY.md](SECURITY-UPDATE-HISTORY.md) | generated update-delay history |
| [BUILDING.md](BUILDING.md) | reproducible build instructions |
| [MAINTAINING.md](MAINTAINING.md) | update, test and release procedures |
| [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md) | current candidate status and release gates |
| [AGENTS.md](AGENTS.md) | instructions for future maintainers and coding agents |
| [DEVELOPMENT-LOG.md](DEVELOPMENT-LOG.md) | persistent engineering log |
| [CHANGELOG.md](CHANGELOG.md) | release notes |
| [THIRD_PARTY-NOTICES.md](THIRD_PARTY-NOTICES.md) | Chromium, Vanadium and filter-list attribution |

## Licensing

Graphite is based on GrapheneOS Vanadium. Vanadium's patches are
GPL-2.0-only; the original license files are preserved in this repository.
Chromium and third-party components retain their own licenses. Content-blocking
filter lists are third-party data under their own terms; see
[THIRD_PARTY-NOTICES.md](THIRD_PARTY-NOTICES.md). Graphite-specific changes are
GPL-2.0-only. Every distributed APK is accompanied by the exact upstream
revisions, downloaded filter lists and the patches/build scripts needed to
reproduce it.

Graphite is **not affiliated with, endorsed by, or sponsored by GrapheneOS**.
"Vanadium" and "GrapheneOS" are used only to describe the technical origin.
