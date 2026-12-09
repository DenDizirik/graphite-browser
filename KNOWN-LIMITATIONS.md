# Known limitations

Graphite is a browser-level hardening project, not an operating system. It does
not claim GrapheneOS-equivalent protection on standard Android.


1. **Independent clean Chromium build** and byte-for-byte reproducibility of the
   browser APK are not claimed. Config resources are reproducible separately.
2. **Filter and Config updates are release-bound.** GrapheneOS Vanadium ships a
   separate `app.vanadium.config` APK; Graphite does not. The 22 Config assets
   (EasyList, EasyPrivacy, Anti-Adblock, regional rulesets and Config feature
   data) are compiled into the signed browser APK. New filters or Config
   changes therefore require a new Graphite APK/release and cannot be updated
   independently. CRLSet/PKI security components still use Chromium's signed
   Component Updater.
3. **Component updater** contacts Google for signed security
   components. Pings are disabled, but update checks remain and expose normal
   IP/TLS metadata.
4. **Some Google endpoints** remain for optional sign-in, translation, Firebase
   messaging and Secure DNS. They are documented in `docs/NETWORK-AUDIT.md`.
5. **Fingerprinting protection** is still being developed. Graphite and
   Vanadium will have different fingerprints because Vanadium targets Pixel
   devices only, while Graphite supports a wider range of Android hardware.
   GrapheneOS notes that hardware-based fingerprinting will become more
   relevant as Vanadium becomes available outside GrapheneOS.
   [GrapheneOS features](https://grapheneos.org/features#vanadium)
6. **Regional ruleset switching** can use the previous ruleset for the first
   start after a language change while the asynchronous update completes.
7. **Exact production-APK runtime verification** is partial. The exact `.14`
   APK passed controlled content filtering, OOPIF, Wasm and seccomp checks in
   the secondary TECNO profile; regional selection, the full tracker matrix,
   network capture and MTE were not repeated. See
   `docs/testing/PRODUCTION-RUNTIME.md`.
8. **Update discovery is manual.** Graphite has no self-updater or in-app
   update check; Obtainium or GitHub Releases must be checked by the user. See
   `docs/UPDATES.md`.
9. **Signing-key custody** is an operational control. The repository can pin
   the certificate and verify signatures, but cannot prove how backups are
   stored or who can access the signing host. See `docs/SIGNING.md`.
10. **No Sigstore or GitHub artifact attestation is published.** Provenance is
    the release manifest, tag, `SHA256SUMS` and this repository. Adding a
    transparency-log attestation requires a GitHub Actions run or equivalent
    signing infrastructure.
