# Building Graphite on CachyOS

## Native build host

The CachyOS PC builds **natively on the system**, like the current secureblue
host. No container is used. It builds unsigned APKs and transfers them to the
Linux signing host over the local network. The production keystore and
passphrase never leave the signing host.

Chromium's `build/install-build-deps.py` supports Debian/Ubuntu only, so on
CachyOS the equivalent host packages are installed explicitly with `pacman`.
This is the same model used on the current Fedora/secureblue host.

The release policy is one clean browser build per release; see
`docs/REPRODUCIBILITY.md`.

## Prerequisites

- CachyOS x86-64, fully updated.
- `base-devel`, `git`, `python`, `curl`, `xz`, `unzip`, `rsync`.
- At least **250 GB free** for the checkout, toolchain and output.
- 16 GB RAM minimum; 32 GB recommended. Set `GRAPHITE_JOBS` to roughly
  `min(nproc, RAM_GB)` and lower it if swap is active.
- Network access to Chromium/GitHub and the Chromium download hosts.
- SSH access to the signing host, or a local HTTP transfer route.

## Install host packages

```bash
sudo pacman -Syu
sudo pacman -S --needed \
  base-devel git python curl xz unzip rsync pkgconf cmake meson nasm bison \
  flex perl clang lld compiler-rt ninja gn go gperf java-runtime-headless \
  nodejs esbuild typescript rust rust-bindgen rust-src rustc-dev \
  alsa-lib at-spi2-core cairo dbus expat glib2 gtk3 hicolor-icon-theme \
  libcups libffi libgcrypt libpulse libva libx11 libxcb libxcomposite \
  libxdamage libxext libxfixes libxkbcommon libxrandr libxss mesa nspr nss \
  pango pciutils systemd-libs ttf-liberation xdg-utils zlib \
  libdrm libgbm libepoxy libsecret krb5 libxml2 libxslt sqlite re2 snappy \
  jsoncpp libnotify libcap libxinerama libxrender libxtst libxcursor libxi \
  libxau libxdmcp libbsd libmd libtirpc libnsl libaio numactl elfutils \
  wayland wayland-protocols vulkan-headers vulkan-icd-loader libvdpau \
  libxshmfence pipewire qt6-base
```

If a package name is unavailable on the current CachyOS snapshot, install the
closest equivalent and record the substitution in the build report. Do not run
`install-build-deps.sh` on Arch; it rejects non-Debian hosts.

## Install depot_tools and the repository

```bash
git clone https://chromium.googlesource.com/chromium/tools/depot_tools.git \
  "$HOME/depot_tools"
export PATH="$HOME/depot_tools:$PATH"

mkdir -p "$HOME/graphite-workspace"
cd "$HOME/graphite-workspace"
git clone https://github.com/DenDizirik/graphite-browser.git
cd graphite-browser
git checkout <commit-or-release-tag>

git config --global user.name "Graphite Build"
git config --global user.email "graphite-build@localhost"

export GRAPHITE_BUILD_DIR="$HOME/graphite-workspace/build"
export GRAPHITE_JOBS=12
```

The git identity is required: Vanadium's subproject hook runs `git am`, which
fails without a configured author/committer.

## Prepare sources and host tools

```bash
scripts/fetch-upstream.sh

cd "$GRAPHITE_BUILD_DIR/vanadium/src"
gn gen out/Graphite
autoninja -C out/Graphite clang_x64/ruleset_converter clang_x64/protoc \
  proto_config_generator_java
cd "$HOME/graphite-workspace/graphite-browser"
```

`fetch-upstream.sh` synchronizes the pinned Chromium/Vanadium revisions and
runs hooks. The Android `ruleset_converter` is an arm64 target; Config
generation needs the x86-64 `clang_x64/` host build.

## Build Config and the unsigned APK

For a real release, use the release tag and the release `GRAPHITE_EXT_VERSION`.
For a build-host bring-up from `main`, use a new unused extension (for example
15, because 14 is already recorded) so the versionCode check passes:

```bash
scripts/build-config.sh --output-dir "$GRAPHITE_BUILD_DIR/graphite-config/2026-12-09.1"
scripts/verify-config-reproducibility.sh

GRAPHITE_BUILD_UNSIGNED=1 \
GRAPHITE_EXT_VERSION=15 \
GRAPHITE_JOBS=12 \
scripts/build.sh
```

The result marks `signing_pending: true` in
`$GRAPHITE_BUILD_DIR/state/last-build.json` and does not read a signing key.

## Verify before transfer

```bash
bash tests/repository-checks.sh
python3 - <<'PY'
import json, os
print(json.load(open(os.environ['GRAPHITE_BUILD_DIR'] + '/state/last-build.json'))['version_name'])
PY
sha256sum "$GRAPHITE_BUILD_DIR/vanadium/src/out/Graphite/apks/VanadiumBrowser.apk"
```

The build script already validates the 21 rulesets, `proto_config.pb2`, the 22
injected Config assets and the APK versionCode. Do not publish or sign on this
host.

## Transfer to the signing host

```bash
scripts/prepare-signing-transfer.sh "$HOME/graphite-workspace/transfer"
```

Preferred, over the LAN:

```bash
rsync -a --delete "$HOME/graphite-workspace/transfer/" \
  <signing-user>@<signing-host>:<incoming-directory>/transfer/
```

If SSH is not available, serve a tarball and pull it from the signing host:

```bash
tar -C "$HOME/graphite-workspace" -czf "$HOME/graphite-workspace/transfer.tar.gz" transfer
python3 -m http.server 8899 --bind 0.0.0.0 --directory "$HOME/graphite-workspace"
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
- Keep the checkout under `$HOME/graphite-workspace` on the local filesystem.
- The signing host remains the only place with the production key and the only
  publisher of releases.
- Windows 11/WSL2 remains an alternative (`docs/BUILD-WINDOWS.md`), but CachyOS
  is the designated build host.
