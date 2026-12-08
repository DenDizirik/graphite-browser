# Safe Browsing: current policy and trade-off

## Decision

Graphite does **not** enable Safe Browsing by default and does not change the
Vanadium policy in this work. A recommendation to enable it by default is not
sufficient reason to do so.

This is an explicit security limitation on stock Android: Graphite does not
provide Chrome's Safe Browsing warnings or Google Play Protect integration. It
is a deliberate trade-off, not a claim that Safe Browsing is unnecessary.

## Current implementation

The Vanadium patch series contains:

- `disable unused safe browsing option by default` — sets the
  `kSafeBrowsingEnabled` profile preference default to `false`;
- `disable safe browsing reporting opt-in by default` — disables the extended
  reporting opt-in;
- WebView stubbed Safe Browsing callback support where configured.

The upstream Vanadium patch notes that Safe Browsing is a no-op without Play
Services and that the local database backend is not implemented. Graphite
inherits this state. It does not add Google Play Services, a Safe Browsing API
key, a local Safe Browsing database or a reporting endpoint.

## Security/privacy trade-off

Enabling Safe Browsing by default could add phishing/malware warnings on devices
with a suitable backend, but would also introduce:

- a new network path and service dependency;
- potential URL/report metadata disclosure;
- behavior differences between devices with and without Play Services;
- a larger trusted surface and a policy that is difficult to verify without a
  backend;
- possible conflicts with the project's privacy defaults.

Because Graphite cannot provide a complete, consistent Safe Browsing backend on
standard Android, enabling a partial or no-op feature would create a misleading
security claim. The current policy is therefore retained until a documented,
testable design exists.

## Review requirements if this changes

Any future change must document:

1. the backend and data flow;
2. exactly what URLs/metadata leave the device and under which user setting;
3. behavior on devices without Play Services;
4. downgrade/rollback and offline behavior;
5. how the feature is tested (positive and negative);
6. why the security benefit outweighs the added attack and privacy surface.

No such change is part of the current `.13` policy.
