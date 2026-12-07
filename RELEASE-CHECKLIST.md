# Graphite release checklist

Current release: **158.0.8127.107.6**, production-signed and published as
GitHub release `v158.0.8127.107.6`. The remaining unchecked items are
post-publication or maintainer tasks.

## Candidate artifacts

| Artifact | SHA-256 |
|---|---|
| `Graphite-158.0.8127.107.6-arm64-v8a.apk` | `5eb9efbc8c04555490daba5a8686a49282d0ecd20d7b2b2819887434cb8413bb` |
| `GraphiteConfig-158.0.8127.107.6.apk` | `7efe4aac2dd8c50c35bb93c0385237f13916a3820b49787979fae3cabb075e42` |
| source bundle | recorded in `dist/graphite-158.0.8127.107.6/SHA256SUMS` |

- Browser package `io.github.dendizirik.graphite`, versionCode `812711304`.
- Config package `io.github.dendizirik.graphite.config`, versionCode
  `812710706`.
- minSdk 34, arm64-v8a only.
- Production certificate SHA-256:
  `78300c8b338df29a4f984d38af13fce1ca02bc8e3c57da633961b3a4c7253e1a`.
- Browser and config signers match the baked `config_apk_certdigest`; the
  digest is present in the browser `classes.dex`.

## Build and source

- [x] Signed Vanadium tag, tag object, commit and patch checksums verified.
- [x] All 306 Vanadium patches applied without skips.
- [x] Eleven reviewed Graphite patches applied; final tree matches the full
      patch series from the Chromium base.
- [x] `is_official_build=true`, `is_cfi=true`, `use_cfi_cast=true`.
- [x] arm64 only; no secondary ABI.
- [x] No security flag removed for the rename.
- [x] Both APKs rebuilt after creating the production key, so the browser
      contains the production config-certificate digest.
- [x] Production signing completed; `verify-release.sh` and static checks pass.
- [x] Release directory, relative checksums, manifest and source bundle
      prepared under `dist/graphite-158.0.8127.107.6/`.

## Device verification

- [x] Production-signed Graphite installed on an Android 14 arm64 test device; the earlier development-signed Graphite was removed first because
      the signer changed.
- [x] Label `Graphite` and Steel launcher icon verified.
- [x] Renderer sandbox: isolated UIDs 90200/90201, seccomp mode 2 with four
      filters, `u:r:isolated_app:s0`.
- [x] `cr_RulesetUpdater` discovered the production-signed config APK.
- [x] Development-signed Graphite `.4` → `.5` in-place upgrade preserved
      `firstInstallTime`.
- [ ] Production-signed Graphite → Graphite upgrade (needs a second
      production build).
- [ ] Content blocking against a controlled ad URL (runtime-unverified; the
      official build does not apply test host-resolver/proxy switches, and a
      local CA needs the device unlock credential).
- [ ] MTE runtime (test device does not expose MTE).
- [ ] Full site-isolation/process-swap behaviour.

## Release gates

- [x] Production key generated in gitignored `keys/`; no key material in git,
      logs or chat.
- [x] Browser and config APKs production-signed; digest and config binding
      verified.
- [ ] Maintainer confirmation of the Steel artwork license.
- [ ] Maintainer-created offline backup of the production key and passphrase;
      the agent did not back up or verify a backup.
- [x] GitHub repository `DenDizirik/Graphite` exists.
- [x] Production `.6` release published with APKs, checksums, manifest and
      source bundle; no development-signed APK was uploaded.
- [ ] Obtainium installation and upgrade tested.
- [x] Maintainer approved publication.

## Not done by design

- No development-signed APK was uploaded to the public release.
- No WebView APK, extensions, live filter-update service, telemetry, crypto or
  AI features were added.
