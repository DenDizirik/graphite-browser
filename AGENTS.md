# AGENTS.md — operating instructions for Graphite

This file is for the maintainer and for any future coding agent. Read
[DEVELOPMENT-LOG.md](DEVELOPMENT-LOG.md) before changing anything.

## Language and conventions

- Source code, commit messages, patches, comments and public documentation:
  **English**.
- Communication with the maintainer: **Russian**, unless asked otherwise.
- One purpose per commit. Explain security impact and test evidence.
- Never rewrite upstream copyright notices or license files.

## Absolute rules

1. Never disable or weaken a security mechanism to fix a build.
2. Never silently skip, drop or rewrite an upstream patch.
3. Never fabricate tests, verification results, device information or dates.
4. Never add extensions, MV2/MV3 support, ad-blocking engines, crypto, AI,
   telemetry or background services outside the documented scope.
5. Never commit keystores, passphrases, tokens, `.env` files or build logs that
   may contain secrets.
6. Never publish or sign a production release without explicit maintainer
   approval.
7. Never modify or delete unrelated user files or containers.
8. Keep the patch stack minimal, reviewable and reversible.
9. If blocked, document the safest option; do not bypass security.
10. Keep `DEVELOPMENT-LOG.md` current so work can continue without chat
    history.

## Current pin

See [`config/upstream.json`](config/upstream.json). At the time of writing:

- Vanadium `158.0.8127.107.0`, signed tag object
  `43c64cfb8220ddbb6f2d4a96283dfa6b3d4a8f9e`, commit
  `5e0db42336624b5bd95c3f1985c9dc722c528543`;
- Chromium `158.0.8127.107`, commit
  `03768130ff041b65ae5b9ec12e4f1902756ffb44`;
- 306 Vanadium patches; aggregate hash in the config;
- Graphite browser ID `io.github.dendizirik.graphite`;
- config APK ID `io.github.dendizirik.graphite.config`.

Do not update the pin without following `MAINTAINING.md`.

## Reference environment

The reference machine is secureblue (Fedora Atomic/Kinoite), 16 cores,
~14 GiB RAM, 1.1 TiB free on the home filesystem, no passwordless `sudo`
(`run0` is the root mechanism), an Android 14 arm64 test device attached over
USB for runtime checks, KVM available but no x86_64 Graphite build.

The build runs in a rootless Podman container named `graphite-build` because the
host is immutable and its container policy is locked down:

```sh
podman exec graphite-build bash -lc '...'
```

Container facts:

- Debian 13 userland, user uid 1000, `HOME=/work/.build-home`;
- only the repository directory is mounted at `/work`;
- started with `--security-opt label=disable` because of the host SELinux
  label on the bind mount; do not weaken the host policy further;
- do not touch unrelated user containers or files;
- packages installed inside the container do not persist if the container is
  recreated unless it is committed first. Prefer keeping a committed local
  base image, and document package changes.

## Layout

```
build/vanadium/args.gn      signed upstream GN configuration
config/upstream.json        exact pins and authenticity hashes
patches/                    Graphite patches and series
scripts/                    fetch, apply, build, sign, verify, history
tests/                      static and runtime test helpers
data/                       generated security/release data
build/vanadium/             ignored: Vanadium checkout
build/vanadium/src/         ignored: Chromium checkout + patches
.build-home/                ignored: gclient/depot_tools home, logs
dist/                       ignored release staging
keys/                       ignored signing material
```

State files:

- `build/state/patches.json` — `patched_head` and layer (`vanadium` or
  `graphite`);
- `build/state/sources.json` — verified pin, patched Chromium and subproject
  revisions;
- `build/state/last-build.json` — version, config version code, cert digest,
  out directory.

Use `scripts/fetch-upstream.sh --adopt-existing` to verify a recorded legacy
checkout at its original pin. If state is missing or inconsistent, preserve
the old checkout and recover from a verified backup or a clean checkout.

## Commands

```sh
# verify signed upstream and pins
./scripts/verify-upstream.sh --online

# fetch Chromium + apply Vanadium and Graphite patches
./scripts/fetch-upstream.sh --jobs=8

# development signing identity
./scripts/dev-keystore.sh

# build
GRAPHITE_KEYSTORE=$PWD/keys/dev.keystore \
GRAPHITE_KEY_ALIAS=graphite-dev \
GRAPHITE_KEY_PASS_FILE=$PWD/keys/dev.pass \
GRAPHITE_ALLOW_DEV_KEY=1 GRAPHITE_JOBS=12 \
./scripts/build.sh

# lower parallelism if memory pressure is observed
GRAPHITE_USE_SISO=false GRAPHITE_JOBS=8 ./scripts/build.sh

# development update and periodic isolated verification
./scripts/update-build.sh
./scripts/update-build.sh --clean

# sign + verify + prepare release (not publish)
./scripts/sign-apks.sh
./scripts/verify-release.sh
./scripts/package-release.sh

# update public history
python3 scripts/history.py update
```

## Build constraints

- Official build: `is_official_build=true`, `is_cfi=true`,
  `use_cfi_cast=true`. Do not turn these off for convenience.
- arm64 only; no secondary ABI.
- The default is 12 Ninja jobs. Lower `GRAPHITE_JOBS` if memory pressure or
  sustained swapping is observed. If the linker is OOM-killed, add swap or
  use a larger machine and retain LTO/CFI.
- A history-free Chromium sync is used. Expect 40–80 GiB for source and
  30–60 GiB for the out directory.
- gclient fetches third-party repositories over the network; transient
  "will retry after a short nap" warnings are normal. A final failure is not.

## Verification discipline

Use these statuses exactly as defined in
[SECURITY-MITIGATIONS.md](SECURITY-MITIGATIONS.md): Source-verified,
Build-configured, Artifact-verified, Runtime-unverified, Partial, Unsupported,
Untested.

- Source inspection does not prove runtime enforcement.
- Build flags do not prove the linker emitted the mitigation; inspect the
  artifact.
- Artifact inspection does not prove the sandbox or content blocker works;
  test on a device.
- If no device is available, say so explicitly and leave runtime rows
  unverified.
- Record failed releases too; never remove rows from the security history to
  improve statistics.

## Current blockers / next steps

1. Complete the Phase 2 baseline build or record the deviation explicitly.
2. Runtime-test content blocking on a controlled network, plus MTE and full
   site-isolation behaviour on suitable hardware.
3. Test Obtainium after a repository and release exist; the development-signed
   Graphite-to-Graphite upgrade is already verified.
4. Confirm the Steel artwork license and finish the production release
   checklist. Production key generation and publication require explicit
   maintainer approval.

The patch series and signed upstream pin are already committed. Do not
regenerate patches from a different Chromium/Vanadium revision without
following `MAINTAINING.md`.

## Things that are intentionally not done

- No WebView APK.
- No extensions.
- No live filter-update service.
- No runtime dependency on `vanadium.app`.
- No AI or crypto features.
- No custom domain or website.
- No claim of GrapheneOS equivalence.
