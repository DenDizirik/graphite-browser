# Production APK runtime verification

This procedure verifies the **exact production-signed APK** that is published.
It is separate from build-time and binary-level checks. A build flag or a hash
check is not a runtime guarantee.

## Current status

The exact `158.0.8127.107.13` APK was not installed or runtime-tested in the
current cycle. Runtime results below refer to earlier builds and the
dev-signed instrumented test package. They are not relabeled as `.13` evidence.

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
