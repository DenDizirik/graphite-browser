# Production signing and key resilience

This document describes the maintainer procedure for the production signing
key. It contains no key material.

## Identity pin

The production certificate SHA-256 is pinned in `config/upstream.json` as
`project.production_signing_cert_sha256`. Build and release verification fail
closed when the APK signer does not match that value. The same fingerprint is
published in the release notes for AppVerifier and is used by the pinned
`apksigner` checks.

## Key storage

- Keep the production PKCS#12 keystore offline on encrypted storage, never in
  the repository, a release archive, a cloud-synced directory or a shell
  history.
- Keep the passphrase in a separate protected file or password manager, not
  next to the keystore.
- Restrict access to the release host and the key holder. Do not copy the key
  to a development device.
- Use a dedicated release alias. Development keys and test APKs must never
  share the production alias or certificate.

## Backup

- Maintain at least two encrypted offline backups of the keystore in separate
  physical locations.
- Store the passphrase separately from every keystore copy.
- Verify a restore on an isolated host before relying on a backup. A restore
  check should confirm the certificate SHA-256, not just that the file opens.
- Record backup dates and custody metadata without recording key material.

## Recovery

1. Restore the keystore and passphrase on the release host.
2. Run `apksigner verify --print-certs` on a known production APK and compare
   the certificate SHA-256 with the pin in `config/upstream.json`.
3. Re-run the normal build and release checks before signing a new release.
4. Do not generate a replacement key for an existing package unless a
   deliberate signing-identity migration is being planned.

## Compromise response

If the production key is suspected compromised:

1. Stop publishing releases and remove signing access from the affected host.
2. Preserve evidence and notify the maintainers through a private channel.
3. Assume previously signed APKs may be malicious until proven otherwise.
4. Publish a security advisory that identifies affected versions and the
   verification steps users should perform.
5. Plan a signing-identity migration. Android updates require the same package
   ID and signing identity (or a compatible signing lineage). A new key without
   a supported rotation path requires a new package ID; users must uninstall
   the old package and may lose app data. Do not hide that trade-off.
6. Rotate any credentials stored on the compromised host. Do not publish the
   old or new private key.

## Independent authenticity checks

Anyone can verify a release without the private key:

```sh
apksigner verify --print-certs Graphite-<version>-arm64-v8a.apk
sha256sum -c SHA256SUMS
scripts/verify-published-release.sh <release-dir> v<version>
```

AppVerifier can perform the same certificate check on Android. The release
manifest, source archive and tag binding provide provenance; they do not prove
that the binary was built from those sources bit-for-bit. See
`docs/VERIFICATION.md` and `docs/REPRODUCIBILITY.md`.

## Limits

The repository cannot attest to the physical security of the signing host or
to how backups are stored. Those are maintainer operational controls. Signing
key custody and disaster recovery should be reviewed independently of this
document.
