# Dependencies and SBOM

This is a scoped inventory of the production `.11` APK. It is **not** a full
transitive Software Bill of Materials for every Chromium third-party directory.
The machine-readable subset is `docs/SBOM.cdx.json` (CycloneDX 1.5).

## Native libraries in the APK

| Library | Purpose | Origin | Version | License |
| --- | --- | --- | --- | --- |
| `libchrome.so` | Chromium browser, V8, Blink, network stack, sandbox | Chromium/Vanadium | Chromium 158.0.8127.107 | BSD-3-Clause plus third-party licenses |
| `libchromium_android_linker.so` | Chromium Android linker | Chromium | 158.0.8127.107 | BSD-3-Clause |
| `libarcore_sdk_c.so`, `libarcore_sdk_jni.so` | ARCore native bridge | Google ARCore SDK via Chromium deps | inherited | Google SDK terms |
| `libandroidx.xr.arcore.openxr.so`, `libandroidx.xr.runtime.openxr.so` | AndroidX XR/OpenXR | AndroidX | inherited | Apache-2.0 |
| `libimpress_api_jni.so` | Impress/XR API | Chromium dependency | inherited | BSD-style/Google terms |

GN args disable `enable_arcore`, `enable_vr`, `enable_openxr` and
`enable_cardboard`, but Chromium's dependency graph still pulls these libraries
into the APK. They are not Graphite additions. Removal requires a separate
target/dependency and functional audit.

## Direct Java/build dependencies

| Component | Version | Purpose | License |
| --- | --- | --- | --- |
| Chromium | 158.0.8127.107 | Browser engine | BSD-3-Clause + third-party |
| Vanadium patches | 158.0.8127.107.0 | Hardening/privacy downstream | GPL-2.0 with upstream exceptions |
| Graphite | 158.0.8127.107.11 | Identity/compat, single-APK Config, About | GPL-2.0-only |
| V8 | Chromium 158 | JavaScript/Wasm engine | BSD-3-Clause |
| BoringSSL | Chromium 158 | TLS/crypto | ISC-style |
| protobuf-javalite | 4.37.0-RC1 | Config protobuf runtime | BSD-3-Clause |
| Kotlin stdlib | 2.5.0-Beta2 | Vanadium Config generator/parser | Apache-2.0 |
| kotlinx-coroutines | 1.11.0 | Async Kotlin code | Apache-2.0 |
| AndroidX AppCompat | 1.8.0 | UI compatibility | Apache-2.0 |
| AndroidX Activity | 1.14.0-alpha03 | Activity APIs | Apache-2.0 |
| AndroidX Core | 1.20.0-SNAPSHOT | Core Android APIs | Apache-2.0 |
| AndroidX Browser | 1.11.0-SNAPSHOT | Custom Tabs | Apache-2.0 |
| AndroidX Credentials | 1.7.0-alpha03 | Credential manager | Apache-2.0 |
| Firebase Messaging | 26.0.1 | Inherited push/messaging classes | Apache-2.0/Google terms |
| Google Play Services Base | 18.11.1 | Inherited GMS integration | Google Android SDK terms |

Versions come from the pinned Chromium `third_party/android_deps/build.gradle`
and APK inspection. Some transitive dependencies are not listed individually.

## Known-vulnerability check

OSV queries were run for the directly versioned packages below. No entries were
returned at audit time (2026-12-08):

- `com.google.protobuf:protobuf-javalite` 4.37.0-RC1
- `org.jetbrains.kotlin:kotlin-stdlib` 2.5.0-Beta2
- `com.google.firebase:firebase-messaging` 26.0.1
- `com.google.android.gms:play-services-base` 18.11.1
- `androidx.appcompat:appcompat` 1.8.0

This is not a guarantee. OSV may lack entries for these versions, and the full
Chromium third-party tree is not covered by these five queries.

## Unexpected SDKs/telemetry/ad components

- No Graphite-owned analytics, advertising or crash SDK.
- Firebase/Play Services classes are inherited from Chromium dependencies; no
  Graphite Firebase project, API key or advertising ID is configured.
- ARCore/XR/Impress libraries are inherited build dependencies even though the
  features are disabled at the GN level.
- No new dependency was added by the self-built Config change; it uses the
  existing Vanadium Config generator and Chromium `ruleset_converter`.

## SBOM scope

`docs/SBOM.cdx.json` covers Graphite, Chromium, Vanadium, V8, BoringSSL,
protobuf-javalite, Kotlin, coroutines, selected AndroidX libraries, Firebase
Messaging and Play Services Base. It does **not** enumerate every Chromium
`third_party/` component, every transitive Maven artifact, or the full native
library closure. A complete SBOM would need to be generated from the Chromium
dependency graph and Android Gradle metadata as part of a future audit.
