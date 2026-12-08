# Graphite <version>

Status: <published|review candidate|draft>
Build commit: `<commit>`
APK SHA-256: `<sha256>`
Source SHA-256: `<sha256>`
Manifest SHA-256: `<sha256>`
VersionCode: `<code>`

## Changes

- <user-visible and security-relevant changes>

## Config

- Upstream Config schema: `<schema>`
- Graphite Config resource revision: `<revision>`
- Config reproducibility: `<22/22 identical|not checked>`

## VirusTotal

- [VirusTotal report for the arm64-v8a APK](https://www.virustotal.com/gui/file/{sha256})
- External reputation check keyed by the APK SHA-256; it does not replace
  signature, manifest, source archive or Config verification.

## Verification

- `tests/repository-checks.sh`: <pass|fail>
- `tests/static-checks.sh`: <pass|fail|not run>
- `tests/release-checks.sh`: <n/n>
- `verify-release.sh`: <pass|fail>
- GitHub Actions run: `<url or not run>`

## Known limitations

- <limitations for this release>

## Assets

- `Graphite-<version>-arm64-v8a.apk`
- `graphite-<version>-source.tar.xz`
- `release-manifest.json`
- `RELEASE-NOTES.md`
- `SHA256SUMS`

This release is signed with the production certificate. Verify the certificate
fingerprint in README.md and check `SHA256SUMS` before installing.
