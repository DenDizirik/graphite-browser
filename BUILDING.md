# Building Graphite

These instructions build the browser from source. They do not use precompiled
Vanadium APKs. Commands are run from the repository root unless stated
otherwise.

## Host requirements

- x86_64 Linux. Debian 12/13 and Ubuntu 24.04 are the tested targets; Fedora
  and other distributions work with equivalent packages but are not guaranteed.
- Git, Python 3.10+, `curl`, `xz`, `unzip`, `gperf`, `bison`, `flex`,
  `git-lfs`, 32-bit glibc/gcc runtime, and the Chromium host dependencies.
- **Disk:** 100+ GiB free for source, dependencies and one out directory.
  150 GiB is comfortable. A history-free Chromium sync is used by default.
- **RAM:** 16 GiB minimum, 32 GiB recommended. Official ThinLTO linking is
  memory-hungry. On a 14 GiB machine lower `GRAPHITE_JOBS` if there is sustained
  memory pressure, and expect long
  builds; add swap if the kernel OOM-kills the linker. Do not disable CFI,
  LTO or stack protection to make a small machine work.
- **Network:** access to `chromium.googlesource.com`, GitHub, the Chromium
  toolchain downloads and the EasyList filter-list hosts.

The reference machine is a secureblue/Fedora Atomic host with 16 cores,
14 GiB RAM and 1.1 TiB free. Because the host is immutable and its container
policy is locked down, the build runs in a rootless Debian 13 container with
only the project directory bind-mounted. The reference container was created
from an already-approved image; its Node.js userland is irrelevant to the
build and is not a project dependency. `apt` packages and the Chromium
toolchain live inside the container, not on the host.

If the container is recreated, repeat the package installation and
`install-build-deps.py` step. Keep the build container's filesystem if you
want to preserve the Chromium toolchain and object caches; the source tree
itself is reproducible from the pin.

## 1. Get the repository

```sh
git clone https://github.com/DenDizirik/Graphite.git
cd Graphite
```

If the repository does not exist yet, initialise it locally and push it under
the maintainer's account; do not invent a different owner.

## 2. Prepare the build environment

### Native Debian/Ubuntu

```sh
sudo apt-get update
sudo apt-get install -y \
  git curl ca-certificates python3 python3-venv python3-dev pkg-config \
  bison flex gperf git-lfs libc6-i386 lib32gcc-s1 lib32stdc++6 \
  unzip zip xz-utils file procps rsync patchelf binutils \
  libglib2.0-dev libnss3-dev libdbus-1-dev libpci-dev libpulse-dev \
  libudev-dev libdrm-dev libx11-xcb-dev libxcb1-dev libxcomposite-dev \
  libxdamage-dev libxrandr-dev libxtst-dev libgbm-dev libasound2-dev
```

Chromium's `build/install-build-deps.sh` can install additional packages once
the source is present. Do not run it with `--no-prompt` in an environment where
it might install unrelated packages without review.

### Rootless container (reference setup)

Use a Debian 13 image that your host policy allows. On secureblue the default
policy rejects unsigned images, so use an already-approved signed image or a
local image; do not disable the host's container signature policy.

```sh
podman run -d --name graphite-build \
  --userns=keep-id --user "$(id -u):$(id -g)" \
  --security-opt label=disable \
  -e HOME=/work/.build-home \
  -v "$PWD:/work" -w /work \
  <approved-debian-image> sleep infinity

podman exec graphite-build bash -lc 'apt-get update && apt-get install -y ...'
```

`label=disable` is needed only because the project directory is bind-mounted
from an SELinux host; the container is rootless and sees only this directory.
Do not run the build as container root.

### depot_tools

```sh
git clone --depth 1 https://chromium.googlesource.com/chromium/tools/depot_tools.git
export PATH="$PWD/depot_tools:$PATH"
export HOME="$PWD/.build-home"      # container setup
```

## 3. Fetch and patch upstream

```sh
./scripts/fetch-upstream.sh --jobs=8
```

The first run initializes a shallow Chromium checkout. Later runs use the
same Git repositories and synchronize pinned dependencies in place. The
script verifies the signed Vanadium tag, applies the patch layers, runs the
Vanadium and Chromium hooks, and checks that every signed subproject patch
landed. A patch failure stops the build. See the [GrapheneOS build instructions](https://grapheneos.org/build#browser-and-webview)
for the upstream patch and dependency sync order.

For a checkout prepared by older scripts, run
`./scripts/fetch-upstream.sh --adopt-existing` with the exact pin and Graphite
series used to build it. Adoption checks the recorded HEAD and independently
compares the Chromium and patched subproject trees against the supplied
patches. It preserves the checkout, timestamps, and Ninja metadata. Adopt
the current build before editing its pin.

## 4. Create a development key

Production keys are not used for development builds.

```sh
./scripts/dev-keystore.sh
```

This writes `keys/dev.keystore` and `keys/dev.pass` with mode 600. Both are
ignored by Git. The key is clearly marked as non-release. Never publish an APK
signed with it.

## 5. Build

```sh
GRAPHITE_KEYSTORE="$PWD/keys/dev.keystore" \
GRAPHITE_KEY_ALIAS=graphite-dev \
GRAPHITE_KEY_PASS_FILE="$PWD/keys/dev.pass" \
GRAPHITE_ALLOW_DEV_KEY=1 \
GRAPHITE_JOBS=12 \
./scripts/build.sh
```

The out directory is `build/vanadium/src/out/Graphite`. The build uses the
signed upstream `args.gn` with Graphite package IDs, certificate digest, version
and scheduler substituted. The upstream arm64 and hardening settings are
inherited. Ninja runs 12 jobs by default. Set `GRAPHITE_JOBS` lower if the host
shows memory pressure or sustained swapping.

Outputs (names inherited from Vanadium):

```
build/vanadium/src/out/Graphite/apks/VanadiumBrowser.apk
build/vanadium/src/out/Graphite/apks/VanadiumConfig.apk
```

### Incremental builds and caching

```sh
podman exec graphite-build bash -lc 'cd /work && ./scripts/update-build.sh'
```

The update command prepares the reviewed pin, builds both APKs, signs them
with the development key, and runs static and artifact checks. Keep
`build/vanadium`, `depot_tools`, and `.build-home` at their usual paths.
GN regenerates the graph and Ninja uses command hashes, dependency data,
and timestamps to rebuild changed inputs. The update preserves a patched
file's mtime when its final Git blob and mode match the previous release.
Keep `.ninja_log`, `.ninja_deps`,
and `thinlto-cache` together with the objects. Chromium declares its PGO
profile as a build input. When the bundled compiler, Rust toolchain, JDK, or
tracked Android SDK package identity changes, the build archives the old
output and starts a compatible graph from empty output.

```sh
podman exec graphite-build bash -lc 'cd /work && ./scripts/update-build.sh --clean'
```

Clean verification uses a separate empty `out/Graphite-verify.*` directory and
its own development artifacts. The self-hosted workflow runs this check
monthly when the runner is configured. Keep a verified output for comparison
and account for the additional disk space before the next clean run.
`build/state/build-times.tsv` records UTC start, tag, mode, jobs, GN plus build
seconds, and exit status. `update-times.tsv` records UTC start, tag, mode, last
phase, total seconds, and exit status, including fetch, signing, and checks.
Compare different pins separately from no-op rebuilds.

Chromium exposes GN's `cc_wrapper` for native compilation. A compiler
wrapper changes Ninja commands on first use and does not cache Java actions,
APK assembly, or full linking. Keep compiler caching out of release builds
until an isolated test measures hit rate, wall time and identical compiler
outputs with Chromium's CFI, ThinLTO and profiles. Start with local ccache
using content-based compiler checks, strict hashing, and explicit profile
inputs. See the [Chromium Android build guide](https://chromium.googlesource.com/chromium/src/+/main/docs/android_build_instructions.md)
and [ccache manual](https://ccache.dev/manual/latest.html).

### Build-state backup

Archive the project between builds, including Chromium and dependency Git
repositories, GN/Ninja output, locally downloaded tools, and supported cache
directories. Use a tar archive on filesystems such as NTFS so symlinks,
hardlinks, permissions and mtimes survive. Keep signing keys and passwords
in their separate encrypted backup. Keep the container path at `/work` when
restoring. Check the archive checksum before restoring, then verify the
prepared source state and run the incremental build again.

## 6. Sign and verify

```sh
GRAPHITE_KEYSTORE="$PWD/keys/dev.keystore" \
GRAPHITE_KEY_ALIAS=graphite-dev \
GRAPHITE_KEY_PASS_FILE="$PWD/keys/dev.pass" \
./scripts/sign-apks.sh

./scripts/verify-release.sh
```

`verify-release.sh` checks package IDs, same signer for browser and config,
arm64-only native code, version fields, and the presence of
`assets/unindexed_ruleset` and `assets/proto_config.pb2` in the config APK. It
does not prove that filtering works at runtime.

## 7. Prepare (not publish) a release

```sh
./scripts/package-release.sh
```

Artifacts are written to `dist/graphite-<version>/`. Publication is a separate
manual step; see [MAINTAINING.md](MAINTAINING.md).

## Troubleshooting

### `gclient: command not found`

Add `depot_tools` to `PATH`; do not install a distribution `gn` or `ninja` and
expect it to match Chromium. Chromium's own toolchain is downloaded by hooks.

### `gclient sync` fails midway

Re-run the same command. `gclient` and `git` resume safely; do not delete the
checkout unless the error specifically requires it.

### Patch failure

```sh
git -C build/vanadium/src am --show-current-patch
git -C build/vanadium/src status
```

Do not run `git am --skip`. Inspect whether the upstream pin changed, whether a
previous patch was applied twice, or whether the Graphite series needs porting.
Record the failure in [DEVELOPMENT-LOG.md](DEVELOPMENT-LOG.md).

### Linker killed / out of memory

- Reduce `GRAPHITE_JOBS` (for example `-j2`).
- Close other large applications.
- Add swap on the build machine if permitted; encrypted/ephemeral swap is
  preferable.
- Do not disable ThinLTO, CFI, stack protection or `is_official_build` to make
  the link fit. That would change the security properties of the artifact.

### `apksigner` or `keytool` not found

The Chromium SDK is under
`build/vanadium/src/third_party/android_sdk/public/build-tools/`; the JDK is
under `third_party/jdk/current`. The scripts set `JAVA_HOME` automatically.
On a partially synced tree these directories may be absent; finish the gclient
sync first.

### Disk full

A history-free sync still needs substantial space for dependencies and build
objects. Remove only `build/vanadium/src/out/Graphite` if you intentionally want a
clean build; keep the source and `.build-home` caches when possible.

## Minimum Android version

The built APK declares `minSdkVersion 34` (Android 14). This was read from
the APK manifest with `aapt2`; installation on a physical Android 14+ arm64
device is still required before a release claims support. Graphite targets
arm64 only and does not support 32-bit devices.
