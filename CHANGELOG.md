# Changelog

## 158.0.8127.107.12 — review candidate

- Replace the Bulgarian filter with the GPL-3.0-only AdGuard Bulgarian list and
  verify a sample block with the Bulgarian regional ruleset active.
- Validate the staged source archive against Git and check that the published
  tag resolves to the build commit in the release manifest.
- Verify Android 14 upgrades, data persistence on reinstall and rejection of
  an APK signed with a different key. See the [test matrix](docs/testing/README.md).

## 158.0.8127.107.11 — review candidate, unpublished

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

## 158.0.8127.107.10 — review candidate, unpublished

- BFCache, regional-filter, seccomp and Config 228 source-correspondence
  evidence.
- Release staging/source-archive verification fixes.

## 158.0.8127.107.9 — published

- Single-APK Config bundle and review closure.
