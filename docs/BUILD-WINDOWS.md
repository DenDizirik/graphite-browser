# Building Graphite on Windows 11

## Supported environment

Use **WSL2 with Ubuntu 24.04** on Windows 11. Native Windows/MSYS builds of
the Android Chromium target are not supported by this repository.

The WSL2 build is a **single clean build** per release. The project does not
perform two independent clean builds and does not claim byte-for-byte APK
reproducibility. See `docs/REPRODUCIBILITY.md`.

## Prerequisites

- Windows 11 with WSL2 and virtualization enabled.
- Ubuntu 24.04 inside WSL2 with enough disk for Chromium (at least 150 GB free).
- At least 16 GB RAM recommended; close memory-heavy Windows applications.
- `git`, Python 3, `curl`, `xz`, and the Chromium build dependencies installed
  inside WSL2.
- Network access to `chromium.googlesource.com`, `github.com` and the Android
  SDK/NDK download hosts.

Do not copy the production signing keystore into Windows or WSL2 unless the
signing host itself is the approved offline signing environment.

## Bootstrap a fresh WSL2 host

The checkout must be at the exact release commit or tag; do not build from an
arbitrary `main`. `scripts/build.sh` verifies the pin and refuses a dirty tree.

```bash
sudo apt update
sudo apt install -y git python3 curl xz-utils

git clone https://chromium.googlesource.com/chromium/tools/depot_tools.git \
  "$HOME/depot_tools"
export PATH="$HOME/depot_tools:$PATH"

git clone https://github.com/DenDizirik/graphite-browser-android.git graphite-browser-android
cd graphite-browser-android
git checkout <release-tag-or-commit>

export GRAPHITE_BUILD_DIR="$HOME/graphite-build"
export GRAPHITE_JOBS=12

scripts/fetch-upstream.sh
sudo "$GRAPHITE_BUILD_DIR/vanadium/src/build/install-build-deps.sh" --android
```

Chromium's `install-build-deps.sh` is required on a clean Ubuntu image; it
installs the compilers, libraries and Android host tools that the hooks and the
Ninja build expect. Run it after `fetch-upstream.sh` has created the checkout.

## Build unsigned

From the repository root in WSL2:

```bash
export GRAPHITE_BUILD_DIR="$HOME/graphite-build"
export GRAPHITE_JOBS=12

scripts/fetch-upstream.sh
scripts/build-config.sh
scripts/verify-config-reproducibility.sh

GRAPHITE_BUILD_UNSIGNED=1 \
GRAPHITE_EXT_VERSION=14 \
scripts/build.sh
```

This produces an unsigned APK and marks `build/state/last-build.json` with
`signing_pending: true`. It does not read a signing key.

## Transfer to the signing host

```bash
scripts/prepare-signing-transfer.sh /mnt/c/graphite-signing-transfer
```

Copy that directory to the Linux signing host with the same repository commit
and patch series. On the signing host:

```bash
export GRAPHITE_SIGN_TRANSFER=1
export GRAPHITE_OUT_DIR="<transfer>/out"
export GRAPHITE_RESULTS_DIR="<transfer>/state"
export GRAPHITE_DIST_DIR="<release-dist>"
export GRAPHITE_KEYSTORE="<production-keystore>"
export GRAPHITE_KEY_ALIAS="graphite-release"
export GRAPHITE_KEY_PASS_FILE="<passfile>"

scripts/sign-apks.sh
scripts/verify-release.sh
scripts/package-release.sh
```

The production key remains on the signing host.

## If building a release entirely on Windows

Only do this on an approved signing machine. Set the production keystore
variables and run `scripts/build.sh` without `GRAPHITE_BUILD_UNSIGNED`; then run
`scripts/sign-apks.sh`. The same certificate pin and publication approval rules
apply.

## Limits

- This is a clean-build procedure, not reproducibility proof.
- WSL2 path translation and Windows filesystem mounts can make builds slower;
  keep the checkout in the WSL filesystem, not on `/mnt/c`.
- The Windows clean build is a separate verification/build from the release
  built on the Linux signing host unless it is deliberately used as the release
  build.
