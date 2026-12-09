# Building Graphite

Graphite is built from a pinned Chromium checkout with the Vanadium and
Graphite patch series applied. Full Chromium source is not stored in this
repository.

## Pinned inputs

- Chromium `159.0.8154.58`
  (`dddaafb376caed960222ec039fe068737c3bb2db`)
- Vanadium `159.0.8154.58.0`
  (tag object `5351876bf5400a189c6a862cae2c4022aa52f6b2`,
  commit `f776abbd70ba23ec3f1b4943254455f288e70e02`)
- 313 Vanadium patches followed by 4 Graphite patches
- Upstream Config schema version 229 (`proto_config`/Vanadium Config)
- Graphite Config resource revision `2026-12-09.1`, fixed in
  `config/filter-lists.lock.json`

`config/upstream.json` is the authoritative upstream source pin. The official
Config 229 APK hash is retained only for comparison; Graphite does not embed
that APK. The 21 fixed filter-list files and their metadata are under
`config/filter-lists/` and `config/filter-lists.lock.json`.

## Requirements

- Linux x86-64 build host with sufficient disk, RAM and CPU for Chromium.
- `depot_tools`, GN, Ninja or Siso, the bundled JDK and Android SDK.
- Network access to `chromium.googlesource.com` and
  `github.com/GrapheneOS/Vanadium` for the pinned source checkout.
- A signing keystore supplied outside the repository, unless the build is
  explicitly unsigned for transfer to a separate signing host
  (`GRAPHITE_BUILD_UNSIGNED=1`; see `docs/BUILD-WINDOWS.md`).
- No network access is needed to compile Config once the lists and host tools
  are present; `scripts/update-filter-lists.sh --fetch` is the explicit list
  update operation.

## Commands

```bash
scripts/fetch-upstream.sh
scripts/apply-patches.sh
scripts/verify-upstream.sh

scripts/build-config.sh
scripts/verify-config-reproducibility.sh

GRAPHITE_EXT_VERSION=14 \
GRAPHITE_KEYSTORE=/path/to/keystore \
GRAPHITE_KEY_ALIAS=graphite-release \
GRAPHITE_KEY_PASS_FILE=/path/to/passfile \
scripts/build.sh

GRAPHITE_KEYSTORE=/path/to/keystore \
GRAPHITE_KEY_ALIAS=graphite-release \
GRAPHITE_KEY_PASS_FILE=/path/to/passfile \
scripts/sign-apks.sh

scripts/verify-release.sh
tests/static-checks.sh
scripts/package-release.sh
```

`scripts/build-config.sh` compiles `proto_config.pb2` and all 21 rulesets from
the fixed local lists with the upstream Vanadium generator and
`ruleset_converter`. It does not fetch lists or build Chromium.
`scripts/build.sh` validates the generated assets against the current
Chromium schema/reader, injects them into the unsigned APK, then signs through
`scripts/sign-apks.sh`. The result is a self-compiled Config, not a byte copy of
official Config 229.

## Versioning

- Android `versionCode` is generated from the Chromium version and
  `GRAPHITE_EXT_VERSION` (0..99).
- The same numeric value is the ruleset content version, so a new APK triggers
  a ruleset reindex.
- The upstream Config schema version is 229; the Graphite resource revision is
  separate (`2026-12-09.1` in this cycle).
- The browser versionCode is also the ruleset content version used by upstream
  `RulesetUpdater`.
- Production builds must advance the versionCode and must not reuse a version
  name with different source or Config resources.

See `docs/config-versioning.md`.

## Signing and reproducibility

The designated CachyOS build-host procedure (Ubuntu 24.04 container
recommended; native Arch is possible with manually maintained dependencies) is
in `docs/BUILD-CACHYOS.md`. The Windows 11/WSL2 alternative is in
`docs/BUILD-WINDOWS.md`.

Production key storage, backup, recovery and compromise response are described
in `docs/SIGNING.md`. The current reproducibility status, including the
unfinished full-APK comparison, is in `docs/REPRODUCIBILITY.md`. Neither
document claims that the current release is bit-for-bit reproducible.

## Release

`scripts/package-release.sh` creates a local release directory containing the
APK, source archive, release manifest, checksums and notes for verification.
It does not publish. `scripts/publish-release.sh` uploads the APK, source
archive, `release-manifest.json`, `RELEASE-NOTES.md` and `SHA256SUMS`;
GitHub also generates Source code (zip/tar.gz) assets from the tag. The
release notes body carries a visible verification summary, a VirusTotal
report link keyed by the APK SHA-256 and a structured metadata block.
Publication requires the production key, a clean repository, a matching pinned
certificate and maintainer approval; publication refuses notes without the
VirusTotal report link.

## Reproducibility

Both the published source archive and GitHub's source code archives for the
tag contain the downstream patches, build scripts, fixed filter lists, lock
manifest, docs, tests and legal files. The pinned Chromium and Vanadium trees
are fetched from the exact commits in `config/upstream.json`. The source
archive produced by `scripts/package-release.sh` is published with the release
and matches the tag commit. Config compilation is checked twice in independent
directories; all 22 assets and the manifest are byte-identical
(`scripts/verify-config-reproducibility.sh`). Chromium build outputs can still
vary with host toolchain paths and timestamps; release provenance is recorded
in the release manifest and metadata block. This is not a claim of binary
reproducibility.
