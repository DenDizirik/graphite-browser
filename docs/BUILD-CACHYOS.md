# Building Graphite on CachyOS

## Host role

The CachyOS PC is the designated build host for large Chromium/Graphite builds.
It builds **unsigned** APKs and transfers them to the Linux signing host over
the local network. The production keystore and passphrase never leave the
signing host.

The release policy is one clean browser build per release; see
`docs/REPRODUCIBILITY.md`.

## Container or native build

Chromium 159's `build/install-build-deps.py` supports **Debian/Ubuntu only**
(`supported_ids = ["Debian"]`). That installer is a convenience, not a build
restriction: the current release host is secureblue 45 (Fedora Atomic) and
builds this tree with manually maintained dependencies.

Options on CachyOS:

- **Ubuntu 24.04 container (recommended)** — uses Chromium's supported
  dependency installer and isolates rolling-Arch libraries.
- **Native CachyOS (advanced)** — possible with manually maintained Arch
  dependencies, but not covered by Chromium's installer and must be
  revalidated after Arch updates.

## Prerequisites

- CachyOS x86-64, virtualization enabled.
- Rootless Podman (`sudo pacman -S --needed podman git rsync`) or Docker.
- At least **250 GB free** for the checkout, toolchain and output.
- 16 GB RAM minimum; 32 GB recommended. Set `GRAPHITE_JOBS` to roughly
  `min(nproc, RAM_GB)` and lower it if swap is active.
- Network access to Chromium/GitHub and the Chromium download hosts.
- SSH access to the signing host, or a local HTTP transfer route.

## Create a persistent build container

Keep the container so `apt` packages survive restarts:

```bash
mkdir -p "$HOME/graphite-workspace"
podman run -d --name graphite-build \
  -v "$HOME/graphite-workspace:/workspace" \
  -w /workspace \
  ubuntu:24.04 sleep infinity
podman exec -it graphite-build bash
```

Inside the container:

```bash
apt update
apt install -y sudo git python3 curl xz-utils lsb-release openssh-client \
  ca-certificates

git config --global user.name "Graphite Build"
git config --global user.email "graphite-build@localhost"

git clone https://chromium.googlesource.com/chromium/tools/depot_tools.git \
  /opt/depot_tools
export PATH="/opt/depot_tools:$PATH"

git clone https://github.com/DenDizirik/graphite-browser.git
cd graphite-browser
git checkout <commit-or-release-tag>
```

The git identity is required: Vanadium's subproject hook runs `git am`, which
fails without a configured author/committer.

Later sessions:

```bash
podman start graphite-build
podman exec -it graphite-build bash
export PATH="/opt/depot_tools:$PATH"
```

## Prepare sources and host dependencies

```bash
export GRAPHITE_BUILD_DIR=/workspace/build
export GRAPHITE_JOBS=12

scripts/fetch-upstream.sh
sudo /workspace/build/vanadium/src/build/install-build-deps.sh --android
```

`fetch-upstream.sh` synchronizes the pinned Chromium/Vanadium revisions and
runs hooks. Run `install-build-deps` after the checkout exists; it installs the
compilers and host libraries needed by GN/Ninja.

## Build the host tools

```bash
cd /workspace/build/vanadium/src
gn gen out/Graphite
autoninja -C out/Graphite clang_x64/ruleset_converter clang_x64/protoc \
  proto_config_generator_java
cd /workspace/graphite-browser
```

The Android `ruleset_converter` is an arm64 target; Config generation needs the
x86-64 `clang_x64/` host build.

## Build Config and the unsigned APK

For a real release, use the release tag and the release `GRAPHITE_EXT_VERSION`.
For a build-host bring-up from `main`, use a new unused extension (for example
15, because 14 is already recorded) so the versionCode check passes:

```bash
scripts/build-config.sh --output-dir /workspace/build/graphite-config/2026-12-09.1
scripts/verify-config-reproducibility.sh

GRAPHITE_BUILD_UNSIGNED=1 \
GRAPHITE_EXT_VERSION=15 \
GRAPHITE_JOBS=12 \
scripts/build.sh
```

The result marks `signing_pending: true` in
`/workspace/build/state/last-build.json` and does not read a signing key.

## Verify before transfer

```bash
bash tests/repository-checks.sh
python3 - <<'PY'
import json
print(json.load(open('/workspace/build/state/last-build.json'))['version_name'])
PY
sha256sum /workspace/build/vanadium/src/out/Graphite/apks/VanadiumBrowser.apk
```

The build script already validates the 21 rulesets, `proto_config.pb2`, the 22
injected Config assets and the APK versionCode. Do not publish or sign on this
host.

## Transfer to the signing host

```bash
scripts/prepare-signing-transfer.sh /workspace/transfer
```

Preferred, over the LAN:

```bash
rsync -a --delete /workspace/transfer/ \
  <signing-user>@<signing-host>:<incoming-directory>/transfer/
```

If SSH is not available, serve a tarball and pull it from the signing host:

```bash
tar -C /workspace -czf /workspace/transfer.tar.gz transfer
python3 -m http.server 8899 --bind 0.0.0.0 --directory /workspace
```

On the signing host:

```bash
curl -fO http://<cachyos-ip>:8899/transfer.tar.gz
tar -xzf transfer.tar.gz
```

The transfer directory contains only the unsigned APK and public build
metadata.

## Signing host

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

## Network troubleshooting

If `chromium.googlesource.com` hangs, mirror the Chromium and subproject URLs
without changing the pinned `.gclient` (its hash is verified):

```bash
git config --global url."https://github.com/chromium/chromium.git".insteadOf \
  "https://chromium.googlesource.com/chromium/src.git"
git config --global url."https://github.com/catapult-project/catapult".insteadOf \
  "https://chromium.googlesource.com/catapult"
git config --global url."https://github.com/ChromeDevTools/devtools-frontend.git".insteadOf \
  "https://chromium.googlesource.com/devtools/devtools-frontend"
git config --global url."https://github.com/WebKit/JetStream.git".insteadOf \
  "https://chromium.googlesource.com/external/github.com/WebKit/JetStream.git"
```

## Limits

- This is a clean-build procedure, not a byte-for-byte reproducibility claim.
- Keep the checkout in the container bind mount on the Linux filesystem.
- The signing host remains the only place with the production key and the only
  publisher of releases.
- Windows 11/WSL2 remains an alternative (`docs/BUILD-WINDOWS.md`), but CachyOS
  is the designated build host.
