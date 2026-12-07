# Maintaining Graphite

This document is written so that one maintainer can operate the project without
a paid AI coding agent and without conversation history.

## Roles and separation

| Activity | Where it happens |
|---|---|
| Update monitoring | GitHub-hosted scheduled workflow (cheap, network only) |
| Source sync and compilation | Dedicated Linux build machine / self-hosted runner |
| Runtime testing | Physical arm64 Android device |
| Production signing | Offline or maintainer-controlled machine, never CI |
| Publication | Manual `scripts/publish-release.sh` with explicit confirmation |

Compilation, testing and production signing are separate. A build machine
compromise must not expose the release key.

## Routine update procedure

1. **Detect.** The monitor checks for newer Vanadium tags every two hours.
   The daily history refresh also records Chrome Android major and patch lag
   in `SECURITY-UPDATE-HISTORY.md`.
2. **Review and pin the new revision.** Verify the upstream tag signature
   against the GrapheneOS allowed signers before reviewing the new pin.
   Update `config/upstream.json`:
   - Vanadium tag, tag object, peeled commit, tag timestamp;
   - patch count and aggregate patch hash;
   - `args.gn` and `.gclient` hashes;
   - Chromium tag/commit;
   - matching Chrome Android release timestamp.
   Never edit `SECURITY-UPDATE-HISTORY.md` by hand; run
   `python3 scripts/history.py update`.
3. **Prepare the checkout and verify the pin.**
   ```sh
   ./scripts/fetch-upstream.sh
   ./scripts/verify-upstream.sh --online
   ```
   The signed tag object, commit, allowed-signers hash, patch count,
   patch-series hash, `args.gn` and `.gclient` must match. A patch failure
   blocks the release until the series has been reviewed and ported.
4. **Review divergence.** `git -C build/vanadium/src log --oneline
   <chromium>..HEAD` must show all Vanadium commits followed by only the
   documented Graphite commits. Check `patches/series` and the reasons in
   `patches/README.md`.
5. **Build and statically verify.**
   ```sh
   ./scripts/update-build.sh
   ```
   The command reuses the prepared checkout and builds, signs and verifies
   development APKs. On a configured self-hosted runner, a push changing the
   reviewed pin on `main` starts the same build. Run `./scripts/update-build.sh
   --clean` for an isolated verification build. The monthly self-hosted run
   uses the same clean mode.
6. **Runtime test** on a physical device (see below). Record the result,
   including failures, in `SECURITY-MITIGATIONS.md` and the development log.
7. **Production sign** offline. Rebuild or reuse the exact tested APKs; do not
   change source between test and signing. Sign the browser and config APKs
   with the release key. Verify the certificate digest matches the value baked
   into the build.
8. **Prepare the release.**
   ```sh
   ./scripts/package-release.sh
   ```
   Review `dist/graphite-<version>/RELEASE-NOTES.md`, `release-manifest.json`,
   checksums and the source bundle.
9. **Publish with explicit approval.**
    ```sh
    GRAPHITE_PUBLISH_CONFIRM=YES ./scripts/publish-release.sh
    ```
10. **Record the release.**
    ```sh
    ./scripts/record-release.sh <version> \
      --chrome-version <chrome-version> \
      --vanadium-tag <vanadium-tag> \
      --build-status success \
      --test-status passed|untested \
      --notes "known limitations"
    git add data SECURITY-UPDATE-HISTORY.md
    git commit -m "record release <version>"
    git push
    ```

## Failure handling

If any of the following fails, **stop the release**:

- tag signature or hash verification;
- any Vanadium or Graphite patch application;
- GN generation or compilation;
- signature or package-identity verification;
- content-blocker asset verification;
- a security regression test;
- the production signing-key digest check.

Record the failed release in the history with `build_status=failed` or
`test_status=failed`, including the reason. Do not delete the row. Do not
publish an APK with missing hardening patches to meet a deadline. Do not lower
the security configuration to work around a build failure.

If Vanadium has not rebased to the current Chrome major, report the dependency
lag. Do not silently ship a raw Chromium build and call it Graphite.

## Production signing key

### Generation

Generate the key offline, on a machine that does not run arbitrary code and is
not connected to CI:

```sh
keytool -genkeypair \
  -keystore graphite-release.keystore \
  -storetype pkcs12 \
  -alias graphite-release \
  -keyalg RSA -keysize 4096 -sigalg SHA512withRSA -validity 10000 \
  -dname "CN=Graphite Release"
```

Use a long, unique passphrase. Do not place the passphrase in a shell command
that is logged; use an encrypted password manager and a protected pass file
when running the signing script.

### Backup

- Keep at least two encrypted offline backups in separate physical locations.
- Verify each backup by restoring it and exporting the certificate.
- Record the certificate SHA-256 fingerprint in `SECURITY.md` before the first
  release.
- Never commit the keystore, passphrase, or unencrypted backup.
- Never send the key or passphrase to an AI agent, GitHub Actions, a build log,
  or a public artifact.

### Recorded ceremony (2026-12-07)

- Under explicit maintainer approval, a production key was generated on the
  reference host inside the build container:
  `keys/graphite-release.keystore`, alias `graphite-release`, with a separate
  `keys/production.pass`. Both files are mode 0600 and covered by `.gitignore`.
- Certificate SHA-256 fingerprint:
  `78:30:0C:8B:33:8D:F2:9A:4F:98:4D:38:AF:13:FC:E1:CA:02:BC:8E:3C:57:DA:63:39:61:B3:A4:C7:25:3E:1A`.
- The general guidance above still prefers offline generation on a machine
  that does not run arbitrary code. This ceremony was an explicit exception;
  the maintainer should decide whether to rotate the key after creating an
  offline copy if the stricter separation is required.
- The agent did **not** make or verify an offline backup. Creating at least two
  encrypted offline backups, storing the passphrase in a password manager and
  verifying restore are maintainer tasks.
- Creating the key changes `config_apk_certdigest`, so both the browser and
  config APKs must be rebuilt and signed with the production digest; signing
  only the config APK would break the binding.

### Rotation

Changing the signing key normally prevents upgrades because Android verifies
the signer. Android supports APK signature-scheme key rotation with a lineage;
adopting it requires planning and testing before the first release. Until a
rotation procedure is implemented and tested, treat the release key as
long-lived and protect it accordingly. If the key is lost, users must uninstall
and reinstall, losing app data; document the incident publicly.

## Runtime verification checklist

Record the device model, Android build fingerprint, APK SHA-256 and Graphite
version for every test. At minimum:

- install browser and config APK; confirm both package IDs and signer;
- open a controlled ad/tracker test page and confirm subresource filtering;
- confirm renderer processes are isolated (`adb shell ps -A` and process
  names; `chrome://sandbox`/`chrome://process-internals` where available);
- inspect `chrome://version` for the Graphite version and command line;
- verify HTTPS-only mode and a certificate warning on a controlled bad cert;
- verify JIT can be disabled per site and that JITless pages still work;
- verify upgrade over the previous version preserves data;
- check `dumpsys package` permissions for unexpected privileged permissions;
- test on an MTE-capable device if available; otherwise mark MTE unverified.

## Release checklist

- [ ] signed Vanadium tag verified, all hashes updated;
- [ ] all 306 Vanadium patches applied without skips;
- [ ] Graphite series reviewed and documented;
- [ ] build uses `is_official_build=true`, `is_cfi=true`, `use_cfi_cast=true`;
- [ ] no security flag removed;
- [ ] build and static verification pass;
- [ ] runtime tests recorded (or explicitly marked unverified with hardware
      reason);
- [ ] production signature and digest verified;
- [ ] version code greater than every previous release;
- [ ] config APK version code greater than previous config APK;
- [ ] SHA-256 sums and source bundle present;
- [ ] license review complete;
- [ ] `SECURITY-UPDATE-HISTORY.md` updated with delays and known limitations;
- [ ] maintainer approval recorded;
- [ ] release published, then history commit pushed.

## Update-delay policy

Targets, not guarantees:

- within 12 hours of a matching Vanadium release;
- within 24 hours of Chrome Android Stable when upstream availability permits;
- actively exploited vulnerabilities take priority;
- delays caused by Vanadium are reported, not hidden.

`scripts/history.py` computes median and maximum delays and retains failed
releases. Statistics must not exclude unsuccessful releases.

## Incident response

1. Stop publication and signing.
2. Preserve build logs and artifact hashes.
3. Determine whether the issue is in Graphite patches, upstream Vanadium,
   Chromium, packaging/signing, or the update service.
4. If the signing key may be compromised, assume all future releases are
   untrusted until a new identity and migration plan are announced.
5. Publish a GitHub security advisory and a fixed higher-versionCode release.
6. Record the incident in the security history without removing earlier rows.

## Obtainium compatibility

Each release should install cleanly through Obtainium:

- browser entry: repository URL + APK filter `Graphite-.*-arm64-v8a\.apk`;
- config entry: same repository + APK filter `GraphiteConfig-.*\.apk`;
- both must use the same signer for updates;
- version codes must increase monotonically.

Test Obtainium installation and upgrade before advertising compatibility.
