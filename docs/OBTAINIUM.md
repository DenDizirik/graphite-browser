# Obtainium installation and updates

Graphite publishes a single ARM64 APK per GitHub release:

```text
Graphite-<version>-arm64-v8a.apk
```

The release also contains the corresponding source archive, release manifest,
release notes and `SHA256SUMS`. Obtainium should select the `.apk` asset; the
source archive and metadata are not installable APKs.

## Add Graphite to Obtainium

1. Install Obtainium from its official source.
2. Add the GitHub source:
   `https://github.com/DenDizirik/graphite-browser`
3. If Obtainium asks for an APK asset filter, use:
   `Graphite-.*-arm64-v8a\.apk`
4. Use the production certificate fingerprint from `README.md` as the expected
   signer if Obtainium supports signer verification.
5. Install the selected release. Android will update an existing Graphite
   installation only if the package ID and signing certificate match.

Do not use the source archive or `release-manifest.json` as an APK. Do not
install a `.test` APK from a review archive over the production package.

## Verified release metadata

Public release `v158.0.8127.107.9` (2026-12-08) was inspected read-only:

- tag: `v158.0.8127.107.9`
- assets: one `Graphite-158.0.8127.107.9-arm64-v8a.apk`,
  one source archive, `release-manifest.json`, `RELEASE-NOTES.md`,
  `SHA256SUMS`;
- APK package: `io.github.dendizirik.graphite`;
- versionName/versionCode: `158.0.8127.107.9` / `812711604`;
- native code: `arm64-v8a`;
- signer SHA-256:
  `78300c8b338df29a4f984d38af13fce1ca02bc8e3c57da633961b3a4c7253e1a`.

This proves the public release metadata and asset naming are suitable for
Obtainium.

## Live Obtainium check (2026-12-08)

Obtainium 1.7.5 (`dev.imranr.obtainium.fdroid`, F-Droid build) was installed in
a secondary profile on Android 14. The add form accepted
`https://github.com/DenDizirik/graphite-browser`, and the device could fetch
`https://api.github.com/repos/DenDizirik/graphite-browser/releases/latest`
(HTTP 200, tag `v158.0.8127.107.9`, five assets including the ARM64 APK).

The live Obtainium add flow did **not** complete. Its embedded Cronet first
logged `net::ERR_NAME_NOT_RESOLVED` for `api.github.com` and the app surfaced
"Too many requests (rate limited)". After a clean Obtainium reinstall, the add
flow remained in a download/wait state for a stale partial APK and did not add
the app within this cycle. No Obtainium-driven Graphite install or update was
performed. The Android package-manager update, data-preservation and
wrong-signature checks below were run directly with `adb` instead. Obtainium UI
behavior is therefore **not** claimed as tested, and G-21 remains partial.


## Update behavior and signing

- Obtainium passes the APK to Android's package installer.
- Android accepts an update only when the package ID matches and the new APK is
  signed by the same certificate (or a compatible signing lineage).
- A different key produces `INSTALL_FAILED_UPDATE_INCOMPATIBLE`; the existing
  app and data are not modified, but the update is rejected.
- If the user uninstalls to install a differently signed APK, app data is lost.
  Graphite does not ask users to do that.
- Graphite has no self-updater; Obtainium only downloads/serves the release APK.

## Update and data evidence

Tested on Android 14 in a secondary profile.

- production `.12` (versionCode `812711904`) installed over `.11` with
  `firstInstallTime` unchanged at `2026-12-07 04:41:36`;
- a `localStorage` marker survived a same-version `adb install -r`; the app
  still read it after relaunch;
- a copy of the production `.12` APK re-signed with the development key was
  rejected with
  `INSTALL_FAILED_UPDATE_INCOMPATIBLE: Existing package io.github.dendizirik.graphite signatures do not match newer version`;
  the installed production `.12` remained unchanged.

## Android compatibility

Tested installation and basic operation on Android 14. Android 15,
16 and 17, GrapheneOS-specific behavior and Pixel 9a installation are **not**
claimed as tested in this cycle. The APK declares minSdk 34 and targetSdk 36.
