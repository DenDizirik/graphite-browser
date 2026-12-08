# Network audit — Graphite 158.0.8127.107.13

Status: **scoped production audit; no hidden telemetry or Vanadium/GrapheneOS
service dependency found.** Some first-run/OS scenarios are covered by source
analysis and prior captured evidence rather than a new packet capture; those are
marked explicitly.

## Scope and method

- Production APK: `2c611876…` for `.13`; the `.12` APK `d197c17e…`, `.11` APK
  `8816a2ae…` and `.10` APK `bce89d34…` use the same Chromium/Vanadium network
  code. The `.13` APK was inspected directly; network behavior is inherited.
- NetLog was captured with the dev-signed `.11` test package because the
  production package is not debuggable and `chrome://net-export` files live in
  app-private storage. The earlier `.11` test package contains the same browser code and network
  stack; only the bundled Config revision differs. The `.11` NetLog is
  inherited as network evidence.
- Component update traffic was also captured in the earlier `.9` NetLog
  (`net-export-log.json`) because it contains actual `update.googleapis.com`
  requests. The component updater code and endpoints are unchanged in `.13`.
- Wi-Fi and cellular were available for these tests. The phone and host share a
  normal home network; a router-level ad blocker may exist, so loopback tests are
  used for filter correctness and are not used to infer external endpoints.
- No proxy, host-resolver or certificate-pinning bypass was used.

## Active service endpoints

| Endpoint | Purpose | Initiator | When | Data categories | User control | Upstream comparison |
| --- | --- | --- | --- | --- | --- | --- |
| `https://update.googleapis.com/service/update2/json` | Signed component update check | Component Updater | Periodic/foreground component checks and manual `chrome://components` checks | Registered app IDs, installed versions, browser version, OS/architecture, language, hardware memory class, request/session UUIDs, IP/TLS metadata | No direct UI; component updates are a security feature. Pings are disabled; checks remain. | Vanadium routes this through `update.vanadium.app`; Graphite restores Chromium's Google endpoint. |
| CRX download URL returned by the update response (Google HTTPS) | Signed component payload download | Component Updater | Only when an update is offered | Component ID, version, IP/TLS metadata; CRX signature and hash verified locally | Same as above | Same Chromium/Google delivery path; no Graphite proxy. |
| `https://accounts.google.com` | Sign-in / account flows | Chrome sign-in UI | Only if the user opens sign-in/account features | Account credentials and account data handled by Google's flow | User-initiated; Graphite does not require sign-in | Graphite removes the sync/services promotion link; upstream account code remains. |
| `https://dns.google` (or another DoH provider) | Secure DNS / DoH | Network stack | If Secure DNS is enabled and the selected provider is Google | DNS names and resolver metadata | User/OS policy controls Secure DNS | Standard Chromium; Android Private DNS may override. |
| `https://translate.googleapis.com` | Page translation | Translate UI | User requests translation | Page text submitted for translation | User-initiated | Standard Chromium. |
| `https://fcm.googleapis.com` | Firebase Cloud Messaging | Firebase receiver/GCM | Only if a Google/Firebase messaging feature is used | FCM registration/token and message metadata | No Graphite project is configured; inherited Chromium/Firebase code only | Inherited from Chromium dependency graph. |

## Endpoints present in the binary but disabled by default

The following strings appear in `libchrome.so`, but the corresponding features
are disabled by Vanadium/Graphite defaults. Presence of a URL string is not proof
of a request.

| Endpoint | Feature | Disabling evidence |
| --- | --- | --- |
| `https://clients2.google.com/cr/report` | Crash reporting | Metrics/crash default off; Crashpad excluded from the APK build (`include_crashpad=false`) |
| `https://clientservices.googleapis.com/chrome-variations/seed` | Variations/field trials | Vanadium `0072-disable-fetching-variations.patch`; variations header disabled |
| `https://clients2.google.com/domainreliability/upload` | Domain Reliability | Config 228 `disable-domain-reliability` flag |
| `https://content-autofill.googleapis.com` | Server autofill | Vanadium `0095-disable-autofill-server-communication-by-default.patch` |
| `https://optimizationguide-pa.googleapis.com` | Optimization Guide/Hints | Vanadium `0116`–`0119` patches |
| `https://safebrowsing.googleapis.com`, `https://safebrowsing.google.com`, `https://sb-ssl.google.com` | Safe Browsing reporting/update | Safe Browsing disabled by default; explicitly excluded from this review cycle |
| `http://clients2.google.com/time/1/current` | Network time tracker | Vanadium `0120-disable-network-time-tracker-by-default.patch` |
| `https://chromereporting-pa.googleapis.com` | Chrome reporting | Metrics/reporting defaults; no Graphite endpoint configured |

`https://connectivitycheck.gstatic.com/generate_204` is the Android/Chromium
captive-portal probe; it is an OS/network connectivity check, not a Graphite
telemetry endpoint.

## Prohibited/absent dependencies

- No `update.vanadium.app`, `dl.vanadium.app` or other Vanadium update host in
  the production `libchrome.so`.
- No `apps.grapheneos.org` or GrapheneOS Config fetch in the browser.
- No separate `app.vanadium.config` package is installed or required.
- No Graphite-owned analytics, crash-reporting or advertising SDK endpoint was
  added.

## Scenario matrix

| Scenario | Result | Evidence |
| --- | --- | --- |
| First launch / clean install | No Graphite-specific endpoint. The first-run flow still initializes Chromium services; component checks are the only regular background service observed in prior captures. | Source + previous clean-profile component test; production clean install was exercised for screenshots/Config load. |
| Finish initial setup | No new endpoint; metrics/crash defaults are off. | Source (`DEFAULT_METRICS_AND_CRASH_REPORTING=false`, Crashpad excluded). |
| Idle, no sites | No page traffic; component updater may check on its normal schedule. | `.11` NetLog idle window; `.9` component NetLog. |
| Background | No browser-owned telemetry; component updater and OS services may run. | Source + `.9` component capture. |
| Restart | No new endpoint; stored component state reused. | `chrome://components` state + source. |
| Component update | `update.googleapis.com/service/update2/json`, then Google CRX download if offered. | `.9` NetLog shows 15 update requests with app IDs and browser metadata; `.11` 15/15 signature test. |
| New tab | No browser-origin network request by itself. | `.11` NetLog idle/new-tab window. |
| Normal vs private | Private mode changes cookie/cache partition, not the endpoint set. | Chromium source; no Graphite-specific private-mode network code. |
| Search | User-initiated request to DuckDuckGo (the default in this build) or another chosen engine. | UI default; NetLog captured `duckduckgo.com` URL activity. |
| Secure DNS | Optional DoH to the configured provider; no Graphite endpoint. | Chromium source; `dns.google` is one possible provider. |
| Content filtering | No external list fetch; rules come from the APK. | `docs/CONFIG-BUILD.md`, controlled loopback tests. |
| App update | OS installs a new signed APK; no browser self-update check. | Manifest/source; release pipeline. |
| OS traffic | DNS, captive portal, Google Play services and carrier traffic are outside the browser process. | Separated in the endpoint table. |

## Data categories and privacy notes

- Component updater requests are not “leaks” by definition: they are the
  standard signed security-component path. They do reveal the client IP and
  normal request metadata to Google. Pings are disabled, but update checks are
  not.
- Graphite does not add an installation identifier. Chromium's update protocol
  uses request/session UUIDs and component IDs; the audit did not observe a
  Graphite-specific persistent ID.
- Search text, page URLs and page content go to visited sites/search engines as
  normal browser behavior, not to a Graphite service.
- Android OS/Play Services traffic is not controlled by Graphite and is not
  counted as a browser endpoint.

## Reproduce

```bash
# Production APK inspection
unzip -p Graphite-*-arm64-v8a.apk lib/arm64-v8a/libchrome.so > /tmp/libchrome.so
strings -a /tmp/libchrome.so | grep -E '^https?://' | sort -u

# NetLog (dev-signed test package; same browser code)
# chrome://net-export -> Start Logging to Disk
# reproduce the scenario, then Stop Logging
```

Raw `.11` NetLog and the prior `.9` component NetLog are included in the review
archive. They are stripped of cookies/credentials by `chrome://net-export`.
