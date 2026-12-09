# Testing Graphite

The table records the latest evidence for each area. Results from older
builds are identified so reviewers can assess which checks were repeated
after the Config changes in the current release line. The exact production-APK
procedure is in [Production runtime verification](PRODUCTION-RUNTIME.md); a
build or hash check is not a runtime result.

| Area | Evidence | Result and scope |
| --- | --- | --- |
| APK and release assets | [Artifact verification](../VERIFICATION.md), [release regressions](../../tests/release-checks.sh), [published-release regressions](../../tests/published-release-checks.sh), [archive safety](../../tests/archive-safety.sh) | `.13` APK identity and signature verified. The published-release verifier checks the manifest/checksums, source archive against the tag, APK hash, versionCode, minSdk, ABI and all 22 Config assets; 14 checks pass, including 12 negative cases for a partial full-release set, unexpected files and tampered metadata. |
| Build hardening | [Compiler and binary evidence](../HARDENING.md), [static checks](../../tests/static-checks.sh), [artifact inspection](../../tests/inspect-artifacts.sh) | CFI, ThinLTO and ELF hardening were inspected. A single clean 159 Chromium build was performed; a second independent build remains deferred. |
| Config reproducibility | [Config build](../CONFIG-BUILD.md), [verification script](../../scripts/verify-config-reproducibility.sh) | Two separate Config builds produced byte-identical copies of all 22 embedded resources. |
| Ad and tracker blocking | [Content filter](../../tests/runtime-content-filter.md), [tracker test](../../tests/runtime-tracker.md) | Earlier controlled runs tested basic ad blocking, fresh-profile behavior and four tracker scripts. The exact `.13` APK passed a controlled `/ads/cbr.js` block with two controls and `blockedReason=subresource-filter`; the full tracker matrix was not repeated. |
| Regional filtering | [Regional evidence](../audit/REGIONAL-FILTER-RUNTIME.md) | .11 exercised selection across the regional rulesets and German activation/deactivation. .12 rechecked the replacement Bulgarian ruleset and a sample block. |
| JITless and WebAssembly | [Runtime procedure](../../tests/runtime-jitless.md), [hardening evidence](../HARDENING.md) | Earlier production and instrumented builds exercised the default and site exception. Explicit WebAssembly tier labels came from the instrumented build. |
| Isolation, BFCache and seccomp | [Runtime verification](../VERIFICATION.md), [seccomp comparison](../audit/SECCOMP-COMPARISON.md) | Earlier builds exercised cross-site iframes, separate renderer UIDs, cross-site BFCache restore and active seccomp filters. Full policy coverage and MTE runtime verification remain open. |
| Network and components | [Network audit](../NETWORK-AUDIT.md), [component checks](../COMPONENTS.md) | Earlier builds exercised documented network scenarios, component checks and offline behavior. The CRLSet version stayed the same during the observed check. |
| Installation and updates | [Obtainium and Android update checks](../OBTAINIUM.md), [update distribution](../UPDATES.md) | On Android 14, .12 upgraded over .11, retained data on reinstall and rejected an APK signed with a different key. Live Obtainium add/update remained incomplete. |
| Update monitor and CI | [Monitor regression cases](../../tests/monitor-checks.py), [repository checks](../../tests/repository-checks.sh) | Local checks exercise same-milestone updates, Early Stable classification and a pin update awaiting public delivery. GitHub Actions [repository checks](https://github.com/DenDizirik/graphite-browser-android/actions/workflows/repository-checks.yml) and [release checks](https://github.com/DenDizirik/graphite-browser-android/actions/workflows/release-checks.yml) run for `.13`. |
| Permissions and dependencies | [Permissions](../PERMISSIONS.md), [dependency audit and SBOM](../DEPENDENCIES.md) | The APK manifest, exported components and native dependencies were inventoried. |

The scripts and synthetic pages are in [tests/](../../tests/). The
[review matrix](../audit/G-01-G-23-CLOSURE.md) links individual findings to
evidence and records the remaining limits.
