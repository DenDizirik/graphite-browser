# Component Updater and Android components

## Component Updater

Graphite uses Chromium's component updater unchanged. It does not operate a
Graphite component service, and the Subresource Filter component is not
registered on Android. Content-filter rules are compiled into the signed APK.

### Registered components

An earlier production build's `chrome://components` page lists 15 registered components.
The public-key hashes below were read from the pinned Chromium source and also
matched the runtime `expected_key_sha256 == actual_key_sha256` log for all 15
CRX verifications in an earlier instrumented build. The `.13` APK was launched
for controlled content-filter/OOPIF checks, but the component-updater rows below
were not re-observed on `.13`.

| Component | App ID | Purpose | Public key SHA-256 (source + runtime) |
| --- | --- | --- | --- |
| Actor Safety Lists | `ninodabcejpeglfjbkhdplaoglpcbffj` | Actor/AI safety list data | `D8DE301249F46B591A73FB0E6BF21559821B44A6A6713B5157D0ABA761B96A20` |
| Amount Extraction Heuristic Regexes | `hajigopbbjhghbfimgkfmpenfkclmohk` | Autofill payment amount extraction | `70986EF119767158C6A5CF4D5A2BCE7A374442776C2D2EA29C087A2C0F07E589` |
| Captcha Providers | `pficcddpglkpaaihklmahepgjmefdnom` | Captcha provider configuration | `F582233F6BAF0087ABC074F69C453DECBF0AB2592A9CFCB45884CB22B7B8BEBC` |
| Certificate Error Assistant | `giekcmmlnklenlaomppkphknjmnnpneh` | SSL error assistant data | `684A2CCBDAB4DB0ECFFAF7AD9CDDFD4797E4732467939CB114CD3F546625993F` |
| Commerce Heuristics | `cocncanleafgejenidihemfflagifjic` | Commerce/autofill heuristics | `2E2D20DB4056494D83874C55B0685982B60DADAFCDA849B8617A3238E0722A10` |
| CRLSet | `hfnkpimlhhgieaddgfemjhofmfblmnib` | Certificate revocation lists | `75DAF8CB77684033654C97E5C51BCD817B1EEB112CE1A4338CF5725EEDB84397` |
| Crowd Deny | `ggkkehgbnfjpeggfpleeakpidbkibbmn` | Harmful-site warning list | `66AA4761D59F4665FB440AF831A811CD5EEA32E0298B0C3AB4C95E9CA42A6D90` |
| File Type Policies | `khaoiebndkojlmppeemjhbpbandiljpe` | Download file-type handling | `A70E841D3AE9BCFF44C971F10D38B9F465923101473F1B7C11B0850FA3FDE1E5` |
| OnDeviceHeadSuggest | `obedbbhbpmojnkanicioggnmelmoomoc` | On-device omnibox suggestions | `E1431171FCE9DA0D828E66DC4BCEECE2A3B047003DB8CF8E0F4A73A1891F5F38` |
| Origin Trials | `llkgjffcdpffmhiakmfcdcblohccpfmo` | Origin-trial key/disabled-feature data | `BBA695523F55C780AC52321BE722F5CE6AFD9C9EA92A0B50602B7F6C64800904` |
| PKI Metadata | `efniojlnjndmcbiieegkicadnoecjjef` | Certificate/PKI metadata | `45D8E9BD9D3C2188446A8203DE4299456625FEB3D1F81165B46FD31B2189BE9C` |
| Privacy Sandbox Attestations | `niikhdgajlphfehepabhhblakbdgeefj` | Privacy Sandbox attestation list | `D88A73609BF75474F01771B0A1364459F62238A87CC97B7A432C72EE0401AEC0` |
| Real Time URL Checks Allowlist | `aagaghndoahmfdbmfnajfklaomcanlnh` | Allowlist for real-time URL checks | `006067D3E07C531C5D095AB0EC20DBD75B15A23C21E9EADE48117A50436CE945` |
| Safety Tips | `jflookgnkcckhobaglndicnbbgbonegd` | Safety-tips content | `95BEEA6DA22A7E106BD382D1161ED46321FE795D0230C2CF4A9C8A39CC4A00CE` |
| Trust Token Key Commitments | `kiabhabjdbkjdpjbpigfodbdjmbglcoo` | Trust-token key commitments | `A801701931A93F91F865E3139C16B2EEB4C7C28EDB04D3AFEB071815892381AD` |

Source files: `components/component_updater/installer_policies/*.cc` and
`chrome/browser/component_updater/*.cc` in the pinned Chromium tree. `GetHash()`
returns the same 32 bytes used by the component updater.

### Update service

- Update check: `https://update.googleapis.com/service/update2/json`.
- Download URL: returned by the signed update response (Google HTTPS); CRX
  signature and file hash are verified locally.
- Request metadata: registered app IDs, installed/browser versions, OS and
  architecture, language, hardware memory class, request/session UUIDs, IP/TLS
  metadata. Component updater pings are disabled by the Vanadium patch set, but
  update checks remain.
- The audit did not find a Graphite-specific installation identifier or a
  Graphite-controlled endpoint.

### Signature handling

Graphite does not modify `components/crx_file`, `components/update_client` or
the component installer signature logic. The 313 Vanadium patches change
component endpoints, disable pings, require HTTPS and configure the Config
source; no Graphite patch touches CRX verification.

A local test-only probe compiled against the pinned Chromium
`components/crx_file/crx_verifier` produced:

| Input | Result |
| --- | --- |
| Valid `valid_no_publisher.crx3` | `OK_FULL` (result 0), crx_id `ojjgnpkioondelmggbekfhllhdaimnho` |
| Tampered ZIP byte / invalid signature | `ERROR_SIGNATURE_VERIFICATION_FAILED` (result 7) |
| Truncated CRX header | `ERROR_HEADER_INVALID` (result 3) |
| Valid CRX with wrong required public-key hash | `ERROR_REQUIRED_PROOF_MISSING` (result 8) |

The probe was not shipped in the APK. Runtime `15/15 OK_FULL` records with
matching expected/actual key hashes are the production evidence.

### Persistence and failure behavior

`chrome://components` state is stored in the app profile. Component versions
were observed across browser restarts and a test-package APK update; a
production install over an earlier build preserved app data. With the update service
unavailable, the browser keeps the installed component files and shows the
normal update state; it does not block startup. Component payload hashes remain
in app-private storage and are not published.

## Exported Android components

The production APK manifest has 48 activities, 8 activity-aliases, 47
services, 27 receivers and 9 providers. 24 components are exported. They are the
normal Chromium surface: browser/launcher activities, Custom Tabs connection,
webapp launcher, widgets, search activity, payment details service,
`ChromeBrowserProvider`, autofill provider and Firebase receiver.

Access controls include `GLOBAL_SEARCH` for bookmark search,
`com.google.android.gms.permission.INTERNAL_BROADCAST` for the password receiver
and `com.google.android.c2dm.permission.SEND` for Firebase. No Graphite-specific
exported component was added. Full list: `docs/PERMISSIONS.md`.
