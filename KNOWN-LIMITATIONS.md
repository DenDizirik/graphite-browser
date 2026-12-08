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
