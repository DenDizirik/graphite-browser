# Architecture

## Source model

```
Chromium (pinned commit)
    │
    ├── 306 GrapheneOS Vanadium patches (GPL-2.0-only)
    │
    └── Graphite downstream patches (GPL-2.0-only)
            │
            └── arm64 release APKs
```

Graphite is a downstream of the **Vanadium repository**, not a separate
reconstruction of Vanadium hardening. It does not modify precompiled APKs and
does not import patches from unrelated Chromium forks.

The pin is recorded in [`config/upstream.json`](config/upstream.json):

- Vanadium tag `158.0.8127.107.0`, signed tag object
  `43c64cfb8220ddbb6f2d4a96283dfa6b3d4a8f9e`, commit
  `5e0db42336624b5bd95c3f1985c9dc722c528543`.
- Chromium tag `158.0.8127.107`, commit
  `03768130ff041b65ae5b9ec12e4f1902756ffb44`.
- 306 Vanadium patches, aggregate SHA-256 recorded.
- GrapheneOS allowed-signers file pinned by SHA-256.

The signed Vanadium tag is verified with `ssh-keygen`/`git verify-tag` before
patches are applied. A tag or patch-hash mismatch stops the build. Chromium
release tags are not signed by Google; the commit is pinned and checked
against the remote tag when `verify-upstream.sh --online` is used.

## Build flow

1. `scripts/fetch-upstream.sh`
   - clone/fetch the signed Vanadium tag;
   - verify tag signature, tag object, commit and patch checksums;
   - fetch and check out the pinned Chromium commit in the persistent repository;
   - apply all Vanadium patches with strict `git am`;
   - synchronize dependencies and run gclient hooks (including filter-list
     downloads);
   - apply the reviewed Graphite patches in `patches/series`:
     original identity/icon; English product name; Graphite Config label;
     removal of Chrome's original-package identity and Android cloud backup;
     removal of Vanadium-specific component-update endpoints; manifest XML fix;
     config APK label fix; app-menu accessibility fix; Garnet-theme icon kit;
     Graphite rename and Steel-theme icon kit.
2. `scripts/build.sh`
   - compute the config-APK certificate digest from the signing key;
   - render the signed Vanadium `args.gn` into the out directory with Graphite
     package IDs, signing digest, version, and scheduler;
   - `gn gen`, then `autoninja` for `vanadium_browser_apk` and
     `vanadium_config_apk`.
3. `scripts/sign-apks.sh`
   - zipalign, sign with `apksigner`, verify signatures and certificate digest.
4. `scripts/verify-release.sh`
   - package IDs, versions, ABI, signature, content-blocking assets.
5. `scripts/package-release.sh`
   - release directory, SHA-256 sums, manifest, corresponding-source bundle.

The build deliberately keeps Vanadium's GN targets and directory layout.
`vanadium_browser_apk` and `vanadium_config_apk` are upstream target names;
renaming them would add divergence without a security benefit.

## Application identity

| Component | Application ID |
|---|---|
| Browser | `io.github.dendizirik.graphite` |
| Config | `io.github.dendizirik.graphite.config` |
| WebView (not shipped) | `io.github.dendizirik.graphite.webview` |

The Java/package namespaces inherited from Vanadium (`app.vanadium.*`,
`//vanadium/...`) are **not** renamed. They are compile-time names and source
paths, not installed application IDs. Renaming them would create a large,
fragile diff across more than 300 upstream patches, and would make future
rebases error-prone. User-visible branding is handled through Android resource
overlays and a small string patch. This is documented provenance, not an
attempt to impersonate GrapheneOS.

`chrome_public_manifest_package` changes the installed browser package.
`config_apk_package` changes the config APK package. The browser declares a
`<queries>` entry for the config package and verifies its signing certificate
digest, so a package-name change cannot silently bind Graphite to a foreign
config APK.

The English source strings use "Graphite"; non-English `.xtb` translations may
still contain upstream "Vanadium" wording until they are redone. Internal
identifiers such as `IDS_VANADIUM_CONFIG_VERSION_TITLE` and `app.vanadium.*`
are intentionally retained to keep the downstream diff small.

## Config APK and content blocking

Vanadium's native content blocker is Chromium's subresource filter. Vanadium
adds:

- bundled filter-list assets, downloaded at build time by gclient hooks;
- conversion of filter lists into an unindexed ruleset at build time;
- a config APK containing `assets/unindexed_ruleset` and
  `assets/proto_config.pb2`;
- browser-side parsing of the config APK, protected by package name and
  signing-certificate digest;
- `forceQueryable="true"` on the config APK so the browser can discover it on
  Android 11+;
- code that uses the config ruleset instead of the upstream component-updater
  ruleset when the config APK is available.

Graphite preserves this mechanism. Consequences:

- Both APKs are required for native content blocking. The browser remains
  usable without the config APK, but filtering is not guaranteed.
- Filter lists update when a new GraphiteConfig APK is released. Graphite does not
  operate a filter-update service. This is a deliberate choice: no new external
  service without technical necessity, and no dependency on Vanadium's signing
  keys.
- `vanadium.app` endpoints are removed by the Graphite component patch.
  Component updates that remain useful for security (for example CRLSets) use
  Chromium's upstream component-update endpoints, with both primary and
  fallback URLs on HTTPS. The subresource-filter component is not registered
  at all on Android; the signed config APK is authoritative. This prevents a
  second externally supplied ruleset from replacing the signed one and
  removes the dependency on Vanadium's service. The deviation is documented
  in the patch and in `SECURITY-MITIGATIONS.md`.
- The browser manifest no longer declares `org.chromium.chrome` as its
  original package and disables Android cloud backup. Graphite must not inherit
  Chrome's data, and browser data must not be uploaded through Android's
  backup transport by default.
- The browser and config APK must be signed by the same key. The SHA-256
  certificate digest is baked into `args.gn` at build time. A mismatch causes
  the browser to ignore the config APK rather than trust it.

The build output names come from upstream (`VanadiumBrowser.apk`,
`VanadiumConfig.apk`); release packaging renames them to `Graphite-*.apk` and
`GraphiteConfig-*.apk` without modifying the binaries.

## Signing and release separation

- Compilation never has access to the production signing key.
- Development builds use `keys/dev.keystore`, generated locally and ignored by
  Git. `build.sh` refuses it unless `GRAPHITE_ALLOW_DEV_KEY=1`.
- Production signing happens in a separate step on a maintainer-controlled
  machine. `sign-apks.sh` takes the key path and a passphrase file; the
  passphrase is never placed in argv or logs.
- `publish-release.sh` requires `GRAPHITE_PUBLISH_CONFIRM=YES`, a clean tree and
  a verified release directory. It does not build or sign.
- GitHub Actions never receive the production key. The optional self-hosted
  build workflow produces unsigned/development artifacts only.

## Update infrastructure

- `scripts/history.py` monitors Chrome for Android Stable (Chromium Dash) and
  Vanadium tags (Git). It regenerates `data/security-updates.json` and
  `SECURITY-UPDATE-HISTORY.md`, including pending upstream releases, delays
  and failures.
- `.github/workflows/monitor-upstream.yml` runs daily on a GitHub-hosted
  runner with `contents: write` only, commits history updates and opens an
  issue when an update is pending or Vanadium is lagging.
- `.github/workflows/build-check.yml` is a manual, self-hosted workflow that
  compiles and runs static artifact checks without production signing. It is
  not triggered by pull requests, so untrusted code never runs on the build
  machine.
- There is no assumption that free GitHub-hosted runners can compile Chromium.

## Reproducibility and corresponding source

The build is pinned by commit and patch hashes. Release artifacts include:

- `release-manifest.json` with package IDs, version codes, signer digest and
  SHA-256;
- `SHA256SUMS`;
- `graphite-<version>-source.tar.xz` containing all Graphite and Vanadium patches,
  build scripts, license files and the exact upstream revisions.

The full Chromium tree is not redistributed; it is fetched from the pinned
public upstream commit. This mirrors how Chromium derivatives provide
corresponding source while keeping release assets practical. The source bundle
contains every local modification needed to rebuild the binary.

## Known architectural limitations

- No WebView replacement.
- No runtime filter-list updates independent of an GraphiteConfig release.
- No GrapheneOS `hardened_malloc`; Android's allocator/PartitionAlloc apply.
- No system-wide dynamic-code restriction; per-process seccomp W^X applies only
  when the process is JITless.
- No production signing key has been generated at the time of writing.
- Physical-device testing is partial. The development build was installed on a
  an Android 14 arm64 test device, where isolated renderer UIDs, seccomp mode 2
  and an in-place upgrade were verified. Content blocking, MTE, full
  site-isolation behaviour and other runtime claims remain unverified.
