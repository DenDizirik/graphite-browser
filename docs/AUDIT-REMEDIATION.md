# Audit remediation status

> Historical `.9` remediation record. The current closure matrix is
> `docs/audit/G-01-G-23-CLOSURE.md`; this file is retained for the `.9` audit
> trail and is not a current status claim. Rows that mention official Config
> assets describe the historical `.9` build; current releases compile their own
> Config resources from fixed local lists. The `.13` release publishes the APK,
> source archive, release manifest, release notes and `SHA256SUMS`; GitHub also
> generates Source code archives from the tag. See `docs/VERIFICATION.md`.

Review candidate: **158.0.8127.107.9** (versionCode `812711604`). At the time
of this audit it was unpublished and the latest public release was
`158.0.8127.107.7`; later releases are recorded in `CHANGELOG.md`.

Status vocabulary:

- **Fixed** — implemented and checked in this candidate.
- **Partial** — implemented, but a named verification or upstream dependency is
  still missing.
- **Unverified** — not demonstrated; no pass is claimed.
- **Deferred** — intentionally not changed in this candidate, with a reason.
- **Accepted** — reviewed and retained as documented policy.

## P0 findings

| ID | Finding | Status | Fix and evidence | Remaining limitation |
| --- | --- | --- | --- | --- |
| P0-1 | Source archive had the wrong layout (`graphite-patches`, empty `args/`) and did not match the build instructions. | Fixed | `scripts/package-release.sh` now stages `patches/`, `scripts/`, `tests/`, `config/`, `branding/`, `docs/`, `LICENSES/`, upstream Vanadium patches and legal files under a stable layout. `scripts/verify-release.sh` extracts the archive, rejects `args/`, `graphite-patches/`, `.git`, build outputs, APKs and caches, checks the patch checksums and validates `SOURCE-IDENTITY.json`. | The archive is source-only; a full Chromium checkout is still fetched from the pinned commits. |
| P0-2 | Production builds did not require a clean repository or record the built commit. | Partial | `scripts/build.sh` refuses a dirty top-level repository for production builds, records `repository_commit`, `repository_dirty` and `source_key`, and verifies the Chromium tree against the pinned patch series. `scripts/source-state.py verify` now re-applies the full series to the pinned base and compares trees. | The `.9` build was incremental over a verified patched tree. A single clean Chromium build was later performed for 159 on 2026-12-09; a second independent build and bit-for-bit comparison were not performed. |
| P0-3 | The release pipeline published only an APK and verified a copy rather than the release directory. | Fixed | `package-release.sh` creates the APK, source archive, release manifest, release notes and `SHA256SUMS`. `publish-release.sh` verifies the exact release directory, the signed APK hash recorded at signing time, the pinned production certificate, the staged upload set, a clean repository and an explicit `GRAPHITE_PUBLISH_CONFIRM=YES`, then publishes APK + source + manifest + `SHA256SUMS` + `RELEASE-NOTES.md`. | `.9` is published. No further public release may be made without owner approval. |
| P0-4 | The production certificate was only known from local state. | Fixed | `config/upstream.json` pins `project.production_signing_cert_sha256`; `build.sh`, `sign-apks.sh` and `verify-release.sh` enforce it for non-development builds. `.9` signer: `78300c8b338df29a4f984d38af13fce1ca02bc8e3c57da633961b3a4c7253e1a`. | A development key still requires the explicit `GRAPHITE_ALLOW_DEV_KEY=1` override. |
| P0-5 | VersionCode monotonicity and source/config reuse rules were not clearly enforced. | Fixed | `verify-release.sh` compares the APK versionCode with `data/graphite-releases.json` and the build result. `build.sh` refuses to reuse a version name with different source state or Config bytes. `.9` uses `812711604`, above `.7` (`812711404`) and the unpublished `.8` (`812711504`). | The next release must bump `GRAPHITE_EXT_VERSION` (or move to a newer Chromium patch). |
| P0-6 | Content-blocking end-to-end behaviour was not demonstrated deterministically. | Partial | The APK contains 22 verified official Config assets, including the main ruleset SHA-256 `fe1f5d90b9da2fe4b60af19e49f439c3baaf12e8ae8ed10926d3303b1b13f3f6`, and ruleset content version `812711604`. A controlled loopback test on `.9` executed two control scripts, blocked `/ads/cbr.js` with CDP `blockedReason=subresource-filter`, and the server logged no ad request. The fresh-profile repeat produced the same result. A four-script tracker test (Facebook, GTM, Google Ads, Twitter) was also blocked with `subresource-filter`. | The tracker test is a sample, not full coverage. Direct observation of the selected regional ruleset asset remains unverified. |
| P0-7 | Component Updater/CRLSets state was not evidenced. | Fixed | On `.9`, CRLSet moved `10973 → 10974` and Origin Trials moved `0.0.0 → 1.0.0.20`. A local instrumented test build on a clean test profile logged 15 CRX `OK_FULL` verifications with matching expected/actual public-key SHA-256 and `app_id == crx_id`. Source keeps the standard HTTPS component path (Google endpoints), disables component-updater pings and Omaha update checks, and does not register the Subresource Filter component on Android. | Component payload hashes remain in app-private storage; the signature log covers the public key and CRX identity. Component traffic can expose the client IP to Google; see `docs/COMPONENTS.md`. |
| P0-8 | License and filter-list provenance was stale. | Partial | `LICENSES/THIRD_PARTY-NOTICES.md`, `LICENSES/FILTER-LISTS.md` and the source archive now describe the embedded official Config 228 data, its hash/certificate pins and the EasyList/EasyPrivacy terms. The pinned Vanadium revision declares `config_apk_version_code = 228` and contains the 21 filter-list source files; their combined hash is recorded in `config/upstream.json`. | The official Config 228 build attestation is not published, so exact byte correspondence between those source files and the independently built Config APK is not proven. The launcher artwork is original project artwork supplied by the project owner; see `LICENSES/ARTWORK.md`. |

## P1 findings

| ID | Finding | Status | Fix and evidence | Remaining limitation |
| --- | --- | --- | --- | --- |
| P1-1 | Compiler/linker hardening flags were not machine-checked. | Fixed | `tests/static-checks.sh` checks generated `toolchain.ninja` for CFI vcall/derived-cast/unrelated-cast, ThinLTO, whole-program vtables, stack protector, stack-clash protection, zero-init locals and `-fwrapv`, and rejects `-fno-sanitize=cfi`. | Flags are build evidence, not a runtime exploit test. |
| P1-2 | CFI/LTO/stack/V8/PartitionAlloc claims needed stronger evidence. | Partial | The generated toolchain contains the claimed CFI/LTO/stack flags. The unstripped `libchrome.so` contains 15,195 `__typeid` CFI metadata symbols. The shipped library shows BTI, GNU_RELRO + BIND_NOW, a non-executable stack and no writable+executable LOAD segments; its build ID matches the unstripped library. V8 defines include `V8_ENABLE_SANDBOX`, `V8_COMPRESS_POINTERS_IN_SHARED_CAGE`, `V8_ENABLE_CONTROL_FLOW_INTEGRITY` and `V8_ENABLE_DRUMBRAKE`. | No CFI runtime/exploit test; PartitionAlloc is inherited and not separately audited; the stripped APK retains code but not typeid symbol names. |
| P1-3 | Build provenance was incomplete. | Partial | The build result and release manifest record the repository commit, source key, Config version/SHA-256 and per-asset hashes. | Full clean-build reproducibility (toolchain paths/timestamps) was not reproduced from scratch. |
| P1-4 | Runtime JITless/Wasm/site isolation/seccomp/MTE were not fully evidenced. | Partial | On `.9`: sandboxed renderers ran under isolated UIDs (`90100`, `90102`) distinct from the app UID (`10327`); `NoNewPrivs: 1`, `Seccomp: 2`, four seccomp filters. A controlled cross-site iframe was placed in a separate OOPIF target; the same-site control stayed in the main renderer tree. The fresh-profile repeat used `localhost`, `lvh.me` and `localtest.me` and produced three separate iframe targets. JavaScript JIT defaulted to disallowed. A local instrumented test build verified DrumBrake interpreter execution, Liftoff publication and dynamic TurboFan tier-up when JIT was allowed; the production `.9` run also showed the site-exception timing effect. | A broader navigation/process-swap matrix, complete seccomp coverage, MTE on suitable hardware, and clean-build reproducibility remain unverified. The per-site exception rule did not persist in the separate test-package profile; explicit tier labels come from the instrumented build. |
| P1-5 | A proposed change to an inherited security feature was not adopted. | Accepted | The owner decision is final; no feature change was made. | Not assessed. |
| P1-6 | Network/telemetry/Omaha behaviour was not documented. | Partial | Vanadium patches disable metrics, variations fetches, component-updater pings and Omaha update checks. `docs/COMPONENTS.md` documents the remaining Google HTTPS component endpoints, the client-IP visibility difference from Vanadium's proxy, and the filter-list-from-APK model. | No packet capture or traffic audit was performed; component fetches remain possible and can expose the client IP to Google. |
| P1-7 | Redundant native libraries and permissions were not assessed. | Deferred | `docs/DEPENDENCIES.md` inventories the ARCore/XR/Impress libraries and notable permissions, with reasons not to remove them mechanically. | No library or permission was removed in `.9`; each removal requires a target/dependency and functional audit. |
| P1-8 | Exported Android components needed review. | Deferred | `docs/COMPONENTS.md` inventories the exported components and access controls, including the `GLOBAL_SEARCH` bookmark path and GMS broadcast permission. | No exported component was removed or changed; a full manifest audit is required for each upstream update. |

## P2 findings

| ID | Finding | Status | Fix and evidence | Remaining limitation |
| --- | --- | --- | --- | --- |
| P2-1 | The Graphite patchset was fragmented. | Fixed | The 13 Graphite patches were consolidated to three logical patches (identity/branding/compatibility, single-APK content filtering, and About-page versions), then a fourth fail-closed Config patch was added. `scripts/source-state.py` re-applies the series to the pinned base and compares trees. | The patch set will need re-basing for each Chromium/Vanadium update. |
| P2-2 | About showed the Config version instead of the application version and conflated Config/ruleset values. | Fixed | The APK carries `vanadium_config_version` (verified `228`); the parser exposes it separately; the About page shows application version, Config schema version and content-filter rules version. Runtime check on `.9` confirmed `228` and `812711604`; the label was corrected for future builds. | The page still uses inherited Chromium legal text. |
| P2-3 | Stale legacy product/GraphiteConfig text and patch counts remained. | Fixed | The legacy product name/GraphiteConfig no longer occur in the final Chromium tree or the Graphite patch series. Documentation states 306 Vanadium + 4 Graphite patches. | Some inherited component strings still use the upstream Vanadium name; a full product-name sweep was not attempted. |
| P2-4 | Security, build, architecture and verification documentation was missing. | Fixed | Added `BUILDING.md`, `docs/ARCHITECTURE.md`, `docs/HARDENING.md`, `docs/VERIFICATION.md`, `docs/DEPENDENCIES.md`, `docs/COMPONENTS.md`, `docs/FINGERPRINTING.md` and `LICENSES/FILTER-LISTS.md`. | Documentation must be updated with each release. |
| P2-5 | Release monitoring and lightweight CI were absent. | Fixed | Added `.github/workflows/repository-checks.yml`, `.github/workflows/upstream-monitor.yml` and `tests/repository-checks.sh`. The monitor runs every three hours, separates full Stable from Early Stable using Chrome rollout fractions, compares the upstream state with the actually published GitHub release, and treats a pin updated without a public release as an action. | The GitHub workflows have not yet run on GitHub because the local commits are not pushed; the monitor depends on external services. A 24-hour target still needs a real post-launch upstream cycle to measure. |
| P2-6 | README was not concise or fully honest about documentation and releases. | Fixed | README now links the security/build/architecture/verification docs and states that releases include source, manifest and checksums, with no self-updater or remote config. | Public release table lists the published `.7` and `.9`; no further release is made without owner approval. |

## Evidence summary

| Check | Result |
| --- | --- |
| Repository checks (`tests/repository-checks.sh`) | Passed: shell/Python syntax, JSON, 3 patch checksums, cert/config pins, required docs |
| Static hardening checks (`tests/static-checks.sh`) | Passed: generated CFI/LTO/stack flags, no CFI override, 15,195 typeids, V8 sandbox/CFI/DrumBrake defines, seccomp source |
| APK signature | Production certificate pinned in `config/upstream.json`; `.9` matches |
| APK identity | `158.0.8127.107.9`, versionCode `812711604`, arm64-v8a, minSdk 34 |
| Config assets | 22 assets; historical `.9` used official Config 228; current releases self-compile from fixed lists; per-asset SHA-256 verified; schema version `228` |
| Install | `.9` installed over `.8`; `firstInstallTime` preserved |
| About page | Historical `.9`: application `158.0.8127.107.9`, Config schema `228`, rules version `812711604` |
| Renderer sandbox | Isolated UIDs, `NoNewPrivs: 1`, `Seccomp: 2`, four filters; three cross-site OOPIF targets on the fresh profile, same-site control stayed in the main renderer |
| Components | 15 components; CRLSet 10973 → 10974; Origin Trials 0.0.0 → 1.0.0.20; 15 CRX `OK_FULL` signature logs with matching key hashes in the instrumented test build |
| Content blocking | Base `/ads/cbr.js` block verified in a controlled loopback test with two controls, including on a fresh profile; four tracker scripts blocked with `subresource-filter`; full tracker coverage **not verified** |
| JITless/Wasm | JavaScript JIT default disallowed; minimal Wasm instantiated; instrumented test build verified DrumBrake execution, Liftoff publication and TurboFan tier-up; production `.9` showed the site-exception timing effect |
| Regional language | `de-DE` locale produced `navigator.languages=["de-DE"]` and `Accept-Language: de-DE,de;q=0.9`; Config has German condition; exact selected asset **not verified** |

## Deliberately unchanged

- Fingerprinting policy is unchanged and remains a joint future audit item.
- No extensions, MV2, AI features, extra services or remote config updater were
  added.
- The 306 Vanadium patches are retained; only the Graphite layer was
  consolidated.
- No redundant native library, permission or exported component was removed
  without a functional audit.
- `.9` is published at `v158.0.8127.107.9`; no further release is made without owner approval.
