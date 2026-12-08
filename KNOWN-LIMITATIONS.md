# Known limitations

Graphite is a browser-level hardening project, not an operating system. It does
not claim GrapheneOS-equivalent protection on standard Android.

1. **MTE** still needs runtime verification on compatible hardware.
2. **Independent clean Chromium build** and byte-for-byte reproducibility of the
   browser APK are not claimed. Config resources are reproducible separately.
3. **Safe Browsing** is disabled by default. This is a privacy/security
   trade-off, not a claim that Safe Browsing is unnecessary.
4. **Bulgarian coverage is narrower.** The original `stanev.org` list had no
   explicit distribution license and was replaced with the GPL-3.0-only AdGuard
   Bulgarian filter. AdGuard-specific syntax unsupported by Chromium's converter
   is dropped; licensing is now explicit.
5. **Component updater** necessarily contacts Google for signed security
   components. Pings are disabled, but update checks remain and expose normal
   IP/TLS metadata.
6. **Some Google endpoints** remain for optional sign-in, translation, Firebase
   messaging and Secure DNS. They are documented in `docs/NETWORK-AUDIT.md`.
7. **ARCore/XR/Impress libraries and some permissions** are inherited from
   Chromium's dependency graph even though several GN features are disabled.
8. **Fingerprinting protection** is under evaluation. Graphite is choosing a
   strategy for the wider range of Android hardware it supports. GrapheneOS
   notes that hardware-based fingerprinting will become more relevant as
   Vanadium becomes available outside GrapheneOS.
   [GrapheneOS features](https://grapheneos.org/features#vanadium)
9. **Regional ruleset switching** can use the previous ruleset for the first
   start after a language change while the asynchronous update completes.
10. **OS hardening** (kernel, SELinux, hardened allocator, MTE) is outside
    Graphite's control on standard Android.
11. **No official Chromium Hardening Guide approval** is claimed.
12. **The public repository CI** may run on a review branch rather than the
    default branch until the owner merges it; no release is published
    automatically.
13. **Only Android 14 was exercised in this cycle.** Android 15, 16 and 17,
    GrapheneOS-specific behavior and Pixel 9a installation are not claimed.
14. **The live Obtainium add/update flow did not complete** in this environment;
    Obtainium 1.7.5 reached the GitHub API but remained in a rate-limit or
    partial-download wait. Direct Android package-manager update, data
    preservation and wrong-key rejection were verified instead.
