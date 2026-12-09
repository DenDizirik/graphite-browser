# Building Graphite on CachyOS

## Container or native build

Chromium 159's `build/install-build-deps.py` supports **Debian/Ubuntu only**
(`supported_ids = ["Debian"]`). That script is a convenience installer, not a
statement that Chromium can only be built on Debian: the current release host
is **secureblue 45 (Fedora Atomic)**, and it builds this tree successfully with
the host dependencies maintained manually.

For CachyOS there are therefore two options:

- **Ubuntu 24.04 container (recommended)** — uses Chromium's supported
  dependency installer and keeps rolling-Arch libraries out of the build.
- **Native CachyOS (advanced)** — possible with manually maintained Arch
  dependencies, the same model used on the secureblue host. It is not covered
  by Chromium's installer and must be revalidated after Arch updates.

The build PC is on the local network. It builds **unsigned** APKs; the
production key stays on the Linux signing host. See
`docs/REPRODUCIBILITY.md` for the one-clean-build policy.

## Prerequisites

- CachyOS x86-64 with virtualization enabled.
- Podman or Docker, `git`, `rsync`.
- At least 150 GB free for the checkout and output.
- 16 GB RAM recommended for the default `GRAPHITE_JOBS=12`; reduce jobs if the
  host has less memory.
- Network access to `chromium.googlesource.com`/GitHub and the Chromium
  download hosts.

## Start the build container

Run rootless Podman so files created inside the container remain owned by the
host user:

```bash
mkdir -p "$HOME/graphite-workspace"
podman run --rm -it --name graphite-build \
  -v "$HOME/graphite-workspace:/workspace" \
  -w /workspace \
  ubuntu:24.04 bash
```

Inside the container:

```bash
apt update
apt install -y sudo git python3 curl xz-utils lsb-release openssh-client

git clone https://chromium.googlesource.com/chromium/tools/depot_tools.git \
  /opt/depot_tools
export PATH="/opt/depot_tools:$PATH"

git clone https://github.com/DenDizirik/graphite-browser.git
cd graphite-browser
git checkout <release-tag-or-commit>

export GRAPHITE_BUILD_DIR=/workspace/build
export GRAPHITE_JOBS=12
```

## Prepare sources and host tools

```bash
scripts/fetch-upstream.sh
sudo /workspace/build/vanadium/src/build/install-build-deps.sh --android

cd /workspace/build/vanadium/src
gn gen out/Graphite
autoninja -C out/Graphite clang_x64/ruleset_converter clang_x64/protoc \
  proto_config_generator_java
cd /workspace/graphite-browser
```

The host tools must be built explicitly: `ruleset_converter` for the Android
target is an arm64 executable, while Config generation needs the x86-64
`clang_x64/` build.

## Build Config and the unsigned APK

```bash
scripts/build-config.sh --output-dir /workspace/build/graphite-config/2026-12-09.1
scripts/verify-config-reproducibility.sh

GRAPHITE_BUILD_UNSIGNED=1 \
GRAPHITE_EXT_VERSION=14 \
scripts/build.sh
```

The build records `signing_pending: true` in
`/workspace/build/state/last-build.json` and does not read a signing key.

## Transfer to the signing host over the LAN

```bash
scripts/prepare-signing-transfer.sh /workspace/transfer
rsync -a --delete /workspace/transfer/ \
  <signing-user>@<signing-host>:/var/home/anon/Erbium-pkg/incoming/transfer/
```

On the signing host:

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

Never copy the production keystore or its passphrase to the CachyOS host or
into the container. The transfer directory contains only the unsigned APK and
public build metadata.

## Limits

- This is a clean-build procedure, not a byte-for-byte reproducibility claim.
- Keep the checkout inside the container's bind mount on the Linux filesystem;
  avoid overlay/special filesystems that break Chromium's build tools.
- The Windows 11/WSL2 procedure in `docs/BUILD-WINDOWS.md` remains available as
  an alternative, but CachyOS is the designated build host.
