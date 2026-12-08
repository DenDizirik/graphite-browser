> Package ID change: the next build uses `app.graphitebrowser.android`
> (WebView `app.graphitebrowser.android.webview`, test
> `app.graphitebrowser.android.test`). The `.12` audit below describes the
> previous `io.github.dendizirik.graphite` package and is retained as historical
> evidence. Permissions and exported components are generated from the same
> Chromium manifest; a new APK audit is required after the next production build.

# Android permissions and components

This audit is based on the **production `.12` APK manifest**, not only the source
manifest. Raw evidence: `verification/current-0.12/apk-audit/`; the full
exported-component list is inherited from the `.11` audit because the manifest
is unchanged.

## Identity and SDK

- Package: `io.github.dendizirik.graphite`
- versionName/versionCode: `158.0.8127.107.12` / `812711904`
- minSdk 34, targetSdk 36, compileSdk 37
- `allowBackup=false`
- `debuggable` absent; `testOnly` absent
- `networkSecurityConfig`: cleartext permitted (upstream Chromium), trust anchors
  user + system
- `memtagMode=1` in the manifest. Runtime MTE depends on hardware and OS support.

## Permissions

The APK requests 60 `uses-permission`/`uses-permission-sdk-23` entries plus five
app-defined permissions. They are inherited from Chromium/Vanadium; Graphite
does not add a permission in its three patches. The complete generated list is
in the review archive.

| Permission group | Examples | Why it exists | Runtime? |
| --- | --- | --- | --- |
| Network | `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE` | Browser networking and connectivity state | Normal |
| Camera/microphone | `CAMERA`, `RECORD_AUDIO`, foreground-service camera/microphone | WebRTC, media capture, QR/AR features | Dangerous; requested when a site uses the feature |
| Location | `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` | Website geolocation | Dangerous; site prompt |
| Contacts/accounts | `READ_CONTACTS`, `GET_ACCOUNTS`, `MANAGE_ACCOUNTS`, `USE_CREDENTIALS` | Autofill, account and contact pickers | Dangerous/normal mix; user-triggered |
| Notifications | `POST_NOTIFICATIONS`, `POST_PROMOTED_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED` | Download/media/notification features | Runtime for notifications |
| Bluetooth/NFC | `BLUETOOTH_*`, `NFC` | Web Bluetooth/NFC features | Runtime for nearby devices |
| Storage/downloads | `READ/WRITE_EXTERNAL_STORAGE`, `DOWNLOAD_WITHOUT_NOTIFICATION`, `REQUEST_INSTALL_PACKAGES` | Download and file flows | Legacy/runtime; user action |
| Credentials | `CREDENTIAL_MANAGER_*`, `USE_BIOMETRIC`, `USE_FINGERPRINT` | Password/credential manager and biometric unlock | Runtime/user action |
| Local network/HID | `ACCESS_LOCAL_NETWORK`, `ACCESS_HID`, `USE_LOOPBACK_INTERFACE` | Local-network access, HID, loopback testing | Special/normal; site or user action |
| Google/AI | `com.google.android.apps.aicore.service.BIND_SERVICE`, `com.google.android.c2dm.permission.RECEIVE` | Inherited ML Kit/AI Core and Firebase/GCM components | Normal; no Graphite project configured |
| App-specific | `READ_WRITE_BOOKMARK_FOLDERS`, `C2D_MESSAGE`, `TOS_ACKED`, `DEBUG` | Chromium bookmarks, messaging, first-run and debug-page controls | App-defined; protected |

Removing a permission can break a browser feature. No permission was removed in
this cycle. Each future removal needs a feature/dependency audit.

## Exported components

The APK has 48 activities, 8 activity-aliases, 47 services, 27 receivers and 9
providers. **24 components are exported**; the rest are not. Exported components
are the normal Chromium surface: browser/launcher activities, Custom Tabs
connection, webapp launcher, widgets, search activity, payment details service,
`ChromeBrowserProvider`, autofill provider and Firebase receiver.

Access controls observed:

- `ChromeBrowserProvider` bookmark search is protected by
  `android.permission.GLOBAL_SEARCH`.
- Password-protection receiver is protected by
  `com.google.android.gms.permission.INTERNAL_BROADCAST`.
- Firebase receiver is protected by `com.google.android.c2dm.permission.SEND`.
- No Graphite-specific exported component was added.

Full exported-component list and intent filters: inherited review evidence
`verification/inherited-0.11/apk-audit/` (manifest unchanged in `.12`).

## Differences from Chromium/Vanadium

Graphite changes the package name, app label, icon, Config bundling and About
page. It does not add a permission, exported component, provider, service or
network security exception. Vanadium's manifest changes (including
`ACCESS_LOCAL_NETWORK`) are retained.
