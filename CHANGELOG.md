# Changelog

## 159.0.8154.58.14 — published

- Publish the production-signed 159 release for Chromium `159.0.8154.58`
  and Vanadium `159.0.8154.58.0`; APK SHA-256
  `3186990794f520cf4d3aaffcb09373210c89c80302fc34e28ec311bffa0d5229`,
  versionCode `815407204`.
- Bundle self-compiled Config schema `229`, resource revision
  `2026-12-09.1`; Config compilation is 22/22 byte-identical across two
  independent directories.
- Verify the exact signed APK on the TECNO LH7n secondary user: pulled-back
  hash matched, controlled content filtering, OOPIF, Wasm and renderer
  seccomp passed.
- Fail-closed development variants: missing, empty and corrupt
  `proto_config.pb2` abort startup instead of loading an empty Config.
- Runtime-test the exact `.13` production APK in the secondary TECNO profile:
  controlled content filtering, OOPIF, Wasm and renderer seccomp passed. The
  pulled-back installed APK hash matched the published APK.
- Add a fail-closed Config parser patch: missing, unreadable or unparsable
  bundled Config resources now raise instead of returning an empty
  configuration. A local development build was verified to crash closed when
  `proto_config.pb2` was removed. The published `.13` APK still has the old
  behavior; the fix requires a new release build.
- The local development build also exposes the corrected About label
  `Config schema version`; the published `.13` APK keeps the old label.
- Add `scripts/verify-build-reproducibility.sh` and its positive/negative
  checker tests. The tool compares native libraries and unsigned APKs; no two
  clean browser builds have been compared yet.
- Add a Config manifest validator with positive and negative provenance tests;
  production builds regenerate Config assets in a fresh directory and reject
  caller-supplied assets or tools.
- Document production signing, backup/recovery/compromise response, update
  distribution, full-build reproducibility gaps and exact-APK runtime
  verification.
- Correct the About label and patch terminology from an "official Config
  version" to the bundled Config schema version. The corrected label requires
  a new browser build.
- Remove the obsolete `GRAPHITE_VANADIUM_CONFIG_APK` reference from the build
  path; the comparison-only fetch tool retains it explicitly.

## 158.0.8127.107.13 — published

- Publish the production-signed release with self-compiled Config resource
  revision `2026-12-08.2`.
- Publish the APK, source archive, release manifest, release notes and
  `SHA256SUMS`; GitHub also generates Source code (zip/tar.gz) archives for the
  tag.
- Add a structured metadata block to the release notes and verify APK, source
  archive and manifest hashes, versionCode, minSdk, ABI, all 22 Config assets,
  Config revision and the tag commit against it.
- Add full-release and APK-only negative release tests, a VirusTotal report
  link for the APK, and run the updated release checks in GitHub Actions.
- Update build, hardening, verification and Obtainium documentation for the
  current release.


## 158.0.8127.107.12 — unpublished historical

- Replace the Bulgarian filter with the GPL-3.0-only AdGuard Bulgarian list and
  verify a sample block with the Bulgarian regional ruleset active.
- Validate the staged source archive against Git and check that the published
  tag resolves to the build commit in the release manifest.
- Verify Android 14 upgrades, data persistence on reinstall and rejection of
  an APK signed with a different key. See the [test matrix](docs/testing/README.md).

## 158.0.8127.107.11 — unpublished historical

- Self-compile the 22 Vanadium Config resources from fixed local filter lists
  with the upstream Config generator and `ruleset_converter`.
- Add a 21-list source lock, explicit update script, reproducible build script
  and 22/22 reproducibility check.
- Embed `graphite_config_revision` separately from the upstream Config schema
  version.
- Update the release verifier and source archive to validate the fixed lists,
  lock manifest and generated Config assets.
- Re-run content filtering, all regional ruleset selection, German
  activation/deactivation and update persistence.
- Add network, permission, component-updater, dependency and SBOM audits.
- Refresh README, architecture, privacy, verification, components, dependencies,
  permissions, fingerprinting and limitations documentation.
- Add GitHub Actions for repository checks, release checks and upstream
  monitoring.

## 158.0.8127.107.10 — unpublished historical

- BFCache, regional-filter, seccomp and Config 228 source-correspondence
  evidence.
- Release staging/source-archive verification fixes.

## 158.0.8127.107.9 — published

- Single-APK Config bundle and review closure.
