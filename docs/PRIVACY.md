# Privacy

Graphite is a browser, not a privacy service. It does not operate a Graphite
account, analytics backend, advertising network, crash collector or remote
configuration service. Privacy behavior still depends on Chromium/Vanadium,
the websites you visit and your Android/GrapheneOS device.

## What is sent by Graphite's own code

Nothing. Graphite adds no telemetry, no crash upload, no analytics SDK and no
remote Config channel.

## What remains from Chromium/Vanadium

- **Signed component updates:** security components such as CRLSet and PKI
  Metadata use Google's component service. Requests include component IDs,
  versions, browser version, OS/architecture, language, hardware memory class,
  request/session UUIDs and normal IP/TLS metadata. Component updater pings are
  disabled; update checks remain. See [Network audit](NETWORK-AUDIT.md).
- **Optional Google features:** sign-in, translation, Firebase messaging and
  similar features may contact Google only when used/enabled. Graphite does not
  configure a Google project, analytics key or advertising ID.
- **Visited sites and search engines:** these receive normal browser requests,
  cookies, DNS names and page data. They are not Graphite endpoints.
- **Android/GrapheneOS:** OS connectivity checks, Google Play services and
  carrier traffic are outside the browser process and are not controlled by
  Graphite.

## Content filtering

Filter lists are compiled into the signed APK. Graphite does not fetch rules
from a remote list server. An APK update is required to change the lists.

## Safe Browsing

Safe Browsing is disabled by default, as in Vanadium. This reduces phishing and
malware warnings; it is a deliberate trade-off, not a claim that Safe Browsing
is unnecessary. The user can review the setting but Graphite does not silently
enable reporting.

## Private mode

Private mode uses Chromium's normal ephemeral profile behavior. It does not add
a separate network path and does not promise anonymity from sites, DNS
providers or the operating system.

## Limits

Graphite cannot prevent:
- websites from receiving your IP address and normal request metadata;
- DNS resolvers, carriers or Google services from observing their own traffic;
- fingerprinting by sites beyond Chromium/Vanadium's inherited mitigations;
- operating-system or Play Services telemetry.

See [Network audit](NETWORK-AUDIT.md), [Fingerprinting](FINGERPRINTING.md) and
[Known limitations](../KNOWN-LIMITATIONS.md).
