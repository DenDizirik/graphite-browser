# CachyOS build host handoff

Use this document on the CachyOS PC. It is self-contained and does not grant
access to the production signing key or permission to publish a release.

## Task

Prepare the CachyOS PC as the native large-build host and produce one unsigned
bring-up build of:

- repository: `https://github.com/DenDizirik/graphite-browser.git`
- commit: current `main` HEAD (report the exact `git rev-parse HEAD`); use the
  exact commit/tag supplied with a future release instead
- version: `159.0.8154.58.15` (`GRAPHITE_EXT_VERSION=15`; 14 is already
  published, so 15 is only a bring-up build)
- build mode: native system build, unsigned, no production key

The build is not a release and must not be tagged, signed or published.

## Procedure

1. Follow `docs/BUILD-CACHYOS.md` to install the native host packages with
   `pacman`. Do not use a container and do not run
   `install-build-deps.sh`; it rejects Arch-based hosts.
2. Install `depot_tools` and clone the repository:

   ```bash
   git clone https://chromium.googlesource.com/chromium/tools/depot_tools.git \
     "$HOME/depot_tools"
   export PATH="$HOME/depot_tools:$PATH"

   mkdir -p "$HOME/graphite-workspace"
   cd "$HOME/graphite-workspace"
   git clone https://github.com/DenDizirik/graphite-browser.git
   cd graphite-browser
   git checkout main   # or the supplied release tag/commit

   git config --global user.name "Graphite Build"
   git config --global user.email "graphite-build@localhost"
   ```

3. Set a persistent build directory on the CachyOS filesystem:

   ```bash
   export GRAPHITE_BUILD_DIR="$HOME/graphite-workspace/build"
   export GRAPHITE_JOBS=12
   ```

4. Run the source preparation and host tools exactly as in
   `docs/BUILD-CACHYOS.md`. The git identity is mandatory for the Vanadium
   subproject patches.
5. Build Config and the unsigned APK:

   ```bash
   scripts/build-config.sh --output-dir "$GRAPHITE_BUILD_DIR/graphite-config/2026-12-09.1"
   scripts/verify-config-reproducibility.sh
   GRAPHITE_BUILD_UNSIGNED=1 GRAPHITE_EXT_VERSION=15 GRAPHITE_JOBS=12 scripts/build.sh
   ```

6. Run `bash tests/repository-checks.sh` and record the result.
7. Prepare the transfer directory:

   ```bash
   scripts/prepare-signing-transfer.sh "$HOME/graphite-workspace/transfer"
   ```

8. Report and/or transfer the contents of `$HOME/graphite-workspace/transfer`
   as described in `docs/BUILD-CACHYOS.md`. Preferred destination:

   ```text
   <signing-user>@<signing-host>:<incoming-directory>/transfer/
   ```

## Report format

Return a short report with:

```text
cachyos_build=ok|failed
host=...
nproc=...
ram_gb=...
free_gb=...
repo_commit=<git rev-parse HEAD>
version=159.0.8154.58.15
version_code=...
config_revision=2026-12-09.1
config_reproducibility=22/22|failed
repository_checks=passed|failed
last_build_signing_pending=true
unsigned_apk=$HOME/graphite-workspace/build/vanadium/src/out/Graphite/apks/VanadiumBrowser.apk
unsigned_apk_sha256=...
unsigned_apk_size=...
transfer=$HOME/graphite-workspace/transfer
notes=...
```

If a step fails, include the failing command and the last 30 log lines. Do not
retry with a modified patch series, a different commit, a development key, or
by deleting the build state without reporting it.

## Constraints

- Never copy the production keystore or passphrase to the CachyOS host.
- Do not create a Git tag, push commits, publish a GitHub release, or sign an
  APK.
- Do not modify `patches/`, `config/upstream.json`, the fixed filter lists or
  the lock manifest. Build the supplied commit as-is.
- One clean build per release. A failure may be retried from the same tree, but
  do not present two independent clean builds as reproducibility evidence.
- Keep the workspace under `$HOME/graphite-workspace` on the local filesystem.
