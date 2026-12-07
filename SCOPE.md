# Scope

## Objective

Build and maintain Graphite, an independent Android browser that uses GrapheneOS
Vanadium as its direct upstream and preserves every Vanadium security and
privacy mechanism that can operate on standard Android.

## In scope

- Chromium → Vanadium → Graphite downstream patch architecture.
- All portable Vanadium security mechanisms.
- All portable Vanadium privacy mechanisms.
- Standard Android compatibility without root, privileged permissions or OS
  modification.
- Vanadium's native content-blocking implementation and filter distribution.
- Security-preserving compatibility adaptations.
- Independent application name, icon, application ID and release identity.
- Automated update detection, build, test and release preparation.
- Security regression testing and transparent verification evidence.
- Complete documentation and licensing.

## Out of scope

- WebExtensions.
- Manifest V2 or Manifest V3 extension support.
- uBlock Origin, uBlock Origin Lite, or any third-party extension store.
- Independent ad-blocking engines (for example Eyeo or adblock-rust).
- Cryptocurrency features.
- AI features.
- Additional telemetry.
- Unnecessary background services.
- Extensive interface redesign.
- Experimental features without a clear security benefit.
- Custom domain names and a standalone project website.
- System WebView replacement.
- Root requirements.
- 32-bit architectures.
- Support for forks used as a technical foundation: Graphite does not use
  Titanium, Aerium, Palladium, Cromite or Trivalent source as its base.

## Distribution decisions

- GitHub is the only required project platform.
- Releases are GitHub Releases; Obtainium is supported through APK filters.
- Two APKs are distributed: Graphite (browser) and GraphiteConfig (config and
  content-blocking lists). The config APK is not a WebView provider.
- The WebView build target is intentionally not shipped. WebView code remains
  in the Chromium tree and the Vanadium patches remain applied; a separate
  WebView product would need a different compatibility, signing and
  distribution model.
- No production release is published without explicit maintainer approval.

## Non-claims

Graphite does not claim:

- security equivalence with Vanadium on GrapheneOS;
- that every mitigation listed in upstream code is active on every device;
- that an APK compiling is evidence of runtime security;
- a guaranteed 12-hour or 24-hour release SLA. Those are operational targets,
  not contractual promises.

## Change control

Any proposal that trades a higher-priority objective (security updates,
exploit mitigations, attack-surface reduction) for a lower-priority one
(maintainability, privacy, compatibility, user experience) requires explicit
maintainer approval and a written rationale in the development log.
