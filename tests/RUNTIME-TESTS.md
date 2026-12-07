# Runtime verification checklist

Runtime checks require a **physical arm64 device** running a supported stock
Android version. Do not mark a row as passed based on compilation or source
inspection. Record the exact device and APK hashes.

## Prerequisites

- Graphite browser APK and GraphiteConfig APK signed by the same development key.
- `adb` authorised; developer options enabled.
- A previous Graphite build for upgrade testing (if available).
- Network access for a public content-blocking test page.

## Collection

```sh
./tests/collect-device-info.sh
```

This is read-only apart from creating a local report directory. It records the
device fingerprint, installed package versions, and package/permission data.

## Checks

### 1. Installation and identity

```sh
adb install -r Graphite-<version>-arm64-v8a.apk
adb install -r GraphiteConfig-<version>.apk
adb shell pm list packages | grep io.github.dendizirik.graphite
adb shell dumpsys package io.github.dendizirik.graphite | grep -E 'versionCode|versionName|signatures'
```

Expected: both packages present; browser version code matches the release
manifest; both APKs have the same signer; minSdk is at least the value in the
release manifest.

### 2. Launch and version

- Launch Graphite from the launcher; confirm the label is **Graphite** and the icon
  is the Graphite mark.
- Open `chrome://version`.
- Confirm the product name and version.
- Record the command line; confirm no unexpected `--no-sandbox`,
  `--disable-site-isolation-trials`, or `--disable-web-security`.

### 3. Renderer isolation

- Open two different sites in separate tabs.
- Run `adb shell ps -A | grep io.github.dendizirik.graphite` and record the
  process list.
- Confirm separate renderer processes and sandbox process types.
- Open `chrome://process-internals` (or the platform equivalent) and record
  whether site isolation is active for the sites.
- Attempt to navigate across sites and observe process swaps.

### 4. Sandbox and dynamic code

- With JIT enabled (default), verify pages load.
- Disable JavaScript optimization/JIT for a site in Site settings, reload, and
  verify the page still works in JITless mode.
- Record whether the process uses seccomp W^X only in JITless mode. Do not
  claim system-wide dynamic-code prevention.
- On GrapheneOS, record the OS dynamic-code restriction state; on stock
  Android, record that it is unavailable.

### 5. HTTPS and certificate behaviour

- Confirm HTTPS-only mode is enabled by default.
- Navigate to a controlled HTTP-only page and confirm the upgrade/interstitial.
- Use a controlled test endpoint with an invalid certificate (never a real
  third-party site) and confirm the certificate error is shown.

### 6. Content blocking

- Install GraphiteConfig.
- Open a controlled filter test page (for example the public d3ward toolz
  ad-block test page) and record the score and any broken layout.
- Compare with GraphiteConfig uninstalled to confirm the difference is caused by
  the config APK.
- Inspect `adb logcat` for subresource-filter errors; record them.
- Do not claim filtering works from asset presence alone.

### 7. Permissions and privacy defaults

```sh
adb shell dumpsys package io.github.dendizirik.graphite | grep -A80 'requested permissions'
```

- Confirm no unexpected privileged permissions, no root, no system alert
  window, no install-packages permission.
- Confirm third-party cookies are blocked by default.
- Confirm metrics/telemetry controls are disabled and no Graphite telemetry
  endpoint exists.
- Confirm Android cloud backup is disabled.

### 8. MTE (only if hardware/kernel capable)

- Record the device model and whether the kernel exposes MTE.
- Capture `adb logcat` while launching; look for PartitionAlloc MTE messages.
- If the device does not support MTE, record **Unsupported on this device**,
  not "passed".

### 9. Upgrade

- Install the previous release, create a bookmark and change a setting.
- Install the new release with `adb install -r`.
- Confirm the version code increased, data survived, and the config APK
  updated independently.
- Confirm the browser still accepts the config APK (same signer).

### 10. Uninstall/cleanup

- Uninstalling the browser does not require root.
- Record whether config APK remains installed; document expected behaviour.

## Evidence record

Append a row to `SECURITY-MITIGATIONS.md` and this table for each test run:

| Date | Device / fingerprint | Graphite version | Browser SHA-256 | Config SHA-256 | Check | Result | Notes |
|---|---|---|---|---|---|---|---|
| | | | | | | | |

Never replace a failed result with a later pass without keeping the failure
history in the development log.
