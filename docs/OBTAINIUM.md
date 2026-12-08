# Obtainium installation and updates

Graphite publishes a single ARM64 APK per GitHub release:

```text
Graphite-<version>-arm64-v8a.apk
```

The release page publishes the ARM64 APK. GitHub also exposes the tag's
**Source code (zip/tar.gz)**. The release notes contain the package name,
certificate fingerprint, APK SHA-256 and AppVerifier instructions. Obtainium
should select the `.apk` asset; source archives are not installable APKs.

## Add Graphite to Obtainium

1. Install Obtainium from its official source.
2. Add the GitHub source:
   `https://github.com/DenDizirik/graphite-browser`
3. If Obtainium asks for an APK asset filter, use:
   `Graphite-.*-arm64-v8a\.apk`
4. Use the production certificate fingerprint from the release notes as the
   expected signer if Obtainium supports signer verification.
5. Install the selected release. Android will update an existing Graphite
   installation only if the package ID and signing certificate match.

Do not use the source code archive or release notes as an APK. Do not
install a `.test` APK from a review archive over the production package.

## Update behavior and signing

- Obtainium passes the APK to Android's package installer.
- Android accepts an update only when the package ID matches and the new APK is
  signed by the same certificate (or a compatible signing lineage).
- A different key produces `INSTALL_FAILED_UPDATE_INCOMPATIBLE`; the existing
  app and data are not modified, but the update is rejected.
- If the user uninstalls to install a differently signed APK, app data is lost.
  Graphite does not ask users to do that.
- Graphite has no self-updater; Obtainium only downloads/serves the release APK.

## Android compatibility

Android 14 installation was exercised with earlier builds. The exact `.13` APK
was not installed or runtime-tested in this cycle, and no Obtainium-driven
install or update is claimed. Android 15, 16 and 17, GrapheneOS-specific
behavior and Pixel 9a installation are **not** claimed as tested. The APK
declares minSdk 34 and targetSdk 36.
