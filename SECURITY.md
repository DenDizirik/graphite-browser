# Security policy

## Project status

Graphite is pre-release software. There is no supported production version yet.
Do not use development artifacts for sensitive browsing.

## Reporting a vulnerability

Use GitHub's **private vulnerability reporting** for this repository
(Security → Report a vulnerability). Do not open a public issue for an
unfixed vulnerability.

Include:

- affected Graphite version and APK SHA-256;
- Android version, device model and build fingerprint;
- whether the GraphiteConfig APK was installed;
- reproduction steps and a proof of concept if safe to share;
- whether the issue also reproduces in upstream Chromium or Vanadium.

Reports about unmodified upstream Chromium or Vanadium code should also go to
the respective upstream projects. Graphite-specific packaging, signing, update
infrastructure and downstream patches are in scope here.

No bug bounty or guaranteed response time is offered. Best-effort
acknowledgement is targeted within 7 days.

## Supported versions

| Version | Supported |
|---|---|
| Pre-release development builds | No |
| First stable release and later | Only the latest release |

Security fixes are shipped as a new APK with a higher version code. Android
does not support downgrades, so a broken release is superseded, not withdrawn
from users' devices.

## Threat model

Graphite is intended to reduce the impact of:

- malicious or compromised web content exploiting the renderer;
- cross-site data leakage through missing process/state isolation;
- network attackers downgrading or tampering with connections;
- a malicious or substituted config APK;
- supply-chain substitution of upstream source or release artifacts;
- lost or leaked production signing material (through separation and offline
  storage).

It does **not** protect against:

- a rooted device, unlocked bootloader with a malicious OS, or an attacker with
  kernel-level access;
- a compromised operating system, firmware or hardware;
- malicious browser extensions (extensions are not supported);
- fingerprinting that does not rely on the headers or defaults Graphite changes;
- physical coercion or forensic access to an unlocked device;
- vulnerabilities in third-party code that are not fixed upstream.

## Non-claims

Graphite does not claim security equivalence with Vanadium on GrapheneOS.
GrapheneOS provides OS-level `hardened_malloc`, SELinux dynamic-code
restrictions, kernel hardening and hardware-backed features that an ordinary
Android application cannot reproduce. See
[SECURITY-MITIGATIONS.md](SECURITY-MITIGATIONS.md).

Graphite does not claim to be more secure than Google Chrome. Chrome receives
faster upstream updates and has proprietary sandboxing integrations. Graphite's
value is the portable Vanadium hardening and native content blocking, with
transparent limitations.

## Release integrity

- Release APKs are signed by a dedicated Graphite key, never by a development
  key.
- Browser and config APKs must share the same signer; the browser verifies the
  config APK's certificate digest.
- Every release includes `SHA256SUMS` and `release-manifest.json`.
- Every release includes a source bundle with all patches and build scripts.
- Production key certificate SHA-256:
  `78:30:0C:8B:33:8D:F2:9A:4F:98:4D:38:AF:13:FC:E1:CA:02:BC:8E:3C:57:DA:63:39:61:B3:A4:C7:25:3E:1A`.
  This fingerprint identifies the key. The production-signed
  `158.0.8127.107.6` release is published on GitHub; the maintainer backup is
  still pending. No key material is published.

## Supply-chain rules

- Upstream Vanadium tags are verified with the pinned GrapheneOS allowed-signers
  file.
- Upstream patch counts and hashes are checked before application.
- Patches are applied with strict `git am`; failures stop the release.
- GitHub Actions used by this repository are pinned to reviewed commit SHAs.
- The production signing key is never stored in GitHub, CI, build logs, this
  repository, or an AI conversation.
- Pull-request code is never executed on the persistent build/release machine.

## Disclosure

After a fix is available, the maintainer may publish a GitHub security
advisory describing the impact and the fixed version. Upstream-embargoed
information must not be disclosed before the upstream embargo ends.
