# Reproducibility status

## Release policy: one clean build

The Graphite release process uses exactly **one clean browser build** per
release. Two independent full Chromium builds are not performed. This means the
project does not claim byte-for-byte APK reproducibility, even when the
checker tooling is available. The checker is for optional review and for
preparing future evidence, not a mandatory release gate.

## Current result

- Config resources: **22/22 byte-identical** across two independent
  compilations in empty directories.
- Full browser APK: **not demonstrated** as bit-for-bit reproducible.
- Single clean browser build: **performed** for 159 on 2026-12-09 after the
  bundled toolchain change forced a fresh output directory; build time
  15,397 s.
- Second independent clean Chromium build: **not performed** in this cycle.

The project does not claim binary reproducibility from the current evidence.
Config reproducibility and release provenance have different scopes.

## Deterministic inputs that are pinned

- Chromium commit and Vanadium tag/commit in `config/upstream.json`.
- Vanadium patch series and Graphite patch series with SHA-256 checksums.
- Fixed filter-list bytes in `config/filter-lists/` and their lock manifest.
- Config schema version and Graphite resource revision.
- Config injection uses uncompressed entries with a fixed timestamp.

## Known nondeterministic or unverified inputs

- Host toolchain paths, compiler version, linker and LTO scheduling.
- Build IDs, debug paths and timestamp-bearing metadata in native binaries.
- Zip entry ordering and metadata not normalized by the Config injector.
- Signing output and certificate chain details.
- Full Chromium dependency downloads and toolchain bootstrap.

These are not merely cosmetic: a different `libchrome.so` can change the APK
hash even when source inputs match.

## How to test a future claim

Build twice from the same pins in separate clean directories, with the same
host toolchain, locale and timezone. Compare at least:

```sh
sha256sum out1/lib.unstripped/libchrome.so out2/lib.unstripped/libchrome.so
sha256sum out1/lib.unstripped/libchromium_android_linker.so out2/lib.unstripped/libchromium_android_linker.so
sha256sum the-unsigned-apk-from-build-1 the-unsigned-apk-from-build-2
```

The repository provides a checker for native libraries and the unsigned APK:

```sh
scripts/verify-build-reproducibility.sh out1 out2
```

It compares `lib.unstripped/libchrome.so`,
`lib.unstripped/libchromium_android_linker.so` and the unsigned
`apks/VanadiumBrowser.apk`. Also compare the embedded assets and
`vanadium_config_version` / `graphite_config_revision` entries. A matching APK
hash is required before claiming binary reproducibility. A matching source
tree alone is not enough. The checker itself is covered by
`tests/reproducibility-checks.sh`; no two clean browser builds have been
compared yet.

## Required work before a reproducibility claim

1. Normalize build paths and timestamps.
2. Record the complete compiler/linker/JDK/SDK toolchain by hash.
3. Reproduce the native libraries and unsigned APK in independent clean build
   directories.
4. Compare the signed APK separately; do not assume signing is deterministic.
5. Document any remaining differences and their security impact.

Until those steps are completed, the release process reports provenance and
Config reproducibility, not binary reproducibility.
