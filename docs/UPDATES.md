# Update distribution

## Current mechanism

Graphite has no self-updater and no in-app update check. Users discover
releases through GitHub Releases and install the selected APK with Android's
package installer. Obtainium is the supported update manager; the setup is in
`docs/OBTAINIUM.md`.

This keeps the browser free of:

- a custom update service and its signing keys;
- background update polling by the browser;
- new Android permissions for update installation;
- a second network path that would need its own privacy review.

## Why Obtainium

Obtainium is an existing, user-controlled update manager that reads public
GitHub Releases. It does not require Graphite to add a server, an account, an
API key or an update-check permission. Android still enforces the package ID
and signing certificate on every update.

The trade-off is that Obtainium, not Graphite, performs the release lookup.
That lookup necessarily exposes normal GitHub/network metadata to GitHub and
the user's network. Graphite does not receive it.

## Update rules

- A release must keep the same package ID and production signing identity.
- The APK versionCode must increase; Android rejects a downgrade.
- A different signer produces `INSTALL_FAILED_UPDATE_INCOMPATIBLE`.
- Uninstalling to bypass a signature mismatch removes app data. Graphite does
  not recommend that workaround.
- Release assets must contain exactly one `Graphite-*-arm64-v8a.apk` so an
  Obtainium filter cannot select a source archive or metadata file.

## Custom updater evaluation

A custom updater is not planned. It would add a privileged update path, key
management, background network activity and a new failure surface without
improving the Android signature check. Revisit this decision only if Obtainium
or Android's installer can no longer provide a viable update path, and only
with a separate security and privacy review.

## Verification after download

Before installing an update, verify the production certificate fingerprint and
the APK SHA-256 from the release notes. On Android, AppVerifier can check the
certificate and package name. `scripts/verify-published-release.sh` performs the
host-side checks described in `docs/VERIFICATION.md`.

## Remaining limitation

There is no automatic notification for a new release. Users must check GitHub
Releases or configure Obtainium themselves. This is a deliberate privacy
trade-off, not a claim that automatic updates are unnecessary.
