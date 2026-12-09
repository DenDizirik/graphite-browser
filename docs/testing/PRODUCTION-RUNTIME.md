# Production APK runtime verification

This procedure verifies the **exact production-signed APK** that is published.
It is separate from build-time and binary-level checks. A build flag or a hash
check is not a runtime guarantee.

## Current status

The exact `159.0.8154.58.14` APK was installed in the secondary user `10` of
the TECNO LH7n (Android 14) on 2026-12-09. The pulled-back installed APK hash
matched the published APK. Controlled content filtering, OOPIF, Wasm and
renderer seccomp passed. Regional selection, the full tracker matrix, network
capture and MTE were not repeated. Runtime results from earlier builds are not
relabeled as `.14` evidence.

## Source-build fail-closed check

Development-signed variants from patches
`0002-content-filter-single-apk-self-compiled-config.patch` and
`0004-content-filter-fail-closed-config.patch` were tested on the TECNO LH7n
for the 159 source. Removing, emptying or corrupting `proto_config.pb2` caused
a fatal `IllegalStateException` during application startup. A missing locale
ruleset did not affect startup because that locale was not selected; a missing
base ruleset did not reach the page-level trigger because the freshly installed
app was on its first-run screen. Those ruleset cases are reported as not run,
not as a pass. These variants are not the published `.14` APK.

## Preconditions

- Use a disposable Android profile or a test device, not the owner's primary
  profile.
- Install the exact APK whose SHA-256 matches the release manifest.
- Record the device model, Android version, build fingerprint and test date.
- Record the APK SHA-256 and signer fingerprint before installation.
- Do not grant permissions or change device security settings for the test.

## Checks

| Area | Evidence to capture |
| --- | --- |
| Install and identity | `pm path`, package name, versionName/versionCode, `firstInstallTime`, signer certificate |
| Content filtering | Controlled ad/tracker URLs blocked with `blockedReason=subresource-filter`; control requests load |
| Regional rules | Locale-specific asset is selected; a sample rule blocks only with that ruleset |
| JITless/Wasm | JavaScript JIT default, DrumBrake execution, Wasm behavior and site exception |
| Isolation | Renderer UIDs, OOPIF/cross-site targets, site isolation, BFCache restore |
| Seccomp/sandbox | `Seccomp`, `NoNewPrivs`, process separation and sandbox status |
| Network | Expected endpoints only; no unexpected first-run or background requests |
| Permissions/components | Installed permissions, exported components and component-updater behavior |
| Update/data | Install over the previous build, data persistence, wrong-signature rejection |

Commands must be read-only inspection unless the owner explicitly approves an
install or update. Use `adb shell dumpsys`, `getprop`, `/proc` reads, logcat
reads and controlled local test pages. Do not run exploit tests.

## Pass criteria

A runtime claim requires captured commands and outputs for each claimed row.
At minimum:

- the installed APK hash and signer match the release;
- a controlled ad/tracker request is blocked while controls load;
- the expected renderer isolation and seccomp state are observed;
- no unexpected telemetry or update traffic appears in the captured evidence;
- the exact tested APK is the published APK, not a development rebuild.

If a check is not run, write **not run** rather than inferring a pass from
source or binary evidence.

## Evidence record

Store the raw logs and a short summary in the review archive. Include the date,
device, Android build, APK SHA-256, signer, package/versionCode and any test
limitations. Remove personal data, account identifiers and unrelated device
logs before publishing.
