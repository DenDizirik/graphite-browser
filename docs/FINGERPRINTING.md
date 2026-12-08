# Fingerprinting

Graphite inherits Chromium/Vanadium's fingerprinting policy. It does not add
random noise, a custom user-agent or a separate anti-fingerprinting engine.

## What is reduced

- Third-party cookie blocking and state partitioning.
- Reduced client hints where upstream/Vanadium defaults allow.
- No Graphite analytics or advertising identifiers.
- No remote experiment/variation fetch by default.

## What remains observable

Websites can still observe IP address, TLS/HTTP behavior, user agent, screen and
device characteristics, installed fonts, canvas/WebGL behavior and other
browser surfaces. These are not eliminated by Graphite.

## Strategy for Android devices

Graphite supports a broader range of Android devices than Vanadium, which
targets Pixel devices only. Because the hardware and OS surfaces differ,
Graphite and Vanadium will have different fingerprints. The
project is still developing a fingerprinting-protection strategy for this wider
device population.

GrapheneOS notes that hardware-based fingerprinting will become more relevant
when Vanadium becomes available outside GrapheneOS.
[GrapheneOS features](https://grapheneos.org/features#vanadium)

## Evaluation plan

The remaining work is measurement and compatibility, not adding arbitrary
spoofing:

1. Define the passive and active fingerprinting surfaces in scope.
2. Measure the same device and network against Chrome, Vanadium and Graphite.
3. Prefer coherent upstream-compatible reductions over per-site or per-value
   spoofing.
4. Test site compatibility for any change that alters a browser surface.
5. Document what remains observable and any increase in distinguishability.

## Status

A comparative, same-environment fingerprinting measurement against Chrome and
Vanadium was **not** completed in this cycle. Do not claim that Graphite has
lower entropy than Vanadium or Chrome without that measurement. No
anti-fingerprinting feature is claimed as complete.

See `docs/NETWORK-AUDIT.md`, `docs/PRIVACY.md` and
`KNOWN-LIMITATIONS.md`.
