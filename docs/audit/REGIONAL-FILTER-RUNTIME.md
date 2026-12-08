# Regional filter runtime verification

Status: **runtime-selected assets and controlled blocking verified on the .10
and .12 code paths; language switching is asynchronous and has a one-start
lag.**

## Test setup

- Tested on Android 14 with production `.10` installed and network access disabled.
- Production APK: `bce89d34abadbb0bf0ec75aea1613181792218a24b4e98ded7941f9aa5e35606`.
- Test package: `io.github.dendizirik.graphite.test`, dev-key signed, same .10
  code plus test-only log lines. Production `.10` was not rebuilt or re-signed.
- Host HTTP server on `127.0.0.1:8766`; `adb reverse tcp:8766 tcp:8766` carried
  the requests over USB. A router/Wi-Fi ad blocker is present in the
  environment but cannot intercept loopback/USB requests.
- Test page: `/filter-test2.html` with `/control.js` (positive control),
  `/ad-rahmen-test.js` and `/foo.de/werbung/test.js` (both match German-list
  rules).

## Selection evidence

The test-only logs record:

- `GRAPHITE_CONFIG_ACCEPT` — the browser's user accept-language list;
- `GRAPHITE_CONFIG_CONDITION language=de accepted=...` — the Config condition
  result;
- `GRAPHITE_CONFIG_COMPONENT file=unindexed_ruleset_germany` — the component
  actually selected for the ruleset.

With `de-DE` in the accept list (`de-DE,en-US,ru,de,en`), the German condition
was `accepted=true` and the German component was selected. With `en-US` only
(`en-US,ru,en`), it was `accepted=false` and no German component was selected.

A 19-locale loop (`ar bg de es fr he hi id it ko lt lv nb nl pl pt ro ru vi zh`)
selected the expected regional asset for each language. The Lithuanian run also
selected Polish because the retained content-language list contained `pl`; this
is not a Config condition for `lt`. The loop summary is in
`regional-runtime/regional-loop-summary.tsv`.

## Controlled blocking

Host server log with the German ruleset active:

```
GET /filter-test2.html 200
GET /control.js 200
# no GET /ad-rahmen-test.js
# no GET /foo.de/werbung/test.js
```

Host server log with the English/no-German ruleset active:

```
GET /filter-test2.html 200
GET /control.js 200
GET /ad-rahmen-test.js 200
GET /foo.de/werbung/test.js 200
```

The absence/presence is measured on the host server, so DNS and the Wi-Fi ad
blocker are not variables. The German paths match rules from the German list
(`/ad-rahmen-` and `.de/werbung/`), not a generic network block.

## Persistence and update

- After the ruleset was written, a restart logged `Not updating the subresource
  filter from config apk, previous version fetched is up to date` and the German
  paths remained blocked. This is the persistence path.
- The behavior is asynchronous: the first start after a language change can
  still use the previous ruleset until the update completes. In the raw
  sequence, `en-slow1` still blocked German paths while reporting
  `language=de accepted=false`; `en-slow2` used the English ruleset and allowed
  them. The reverse occurred on `de-return-slow1`/`de-return-slow2`.
- The `.11 -> .12` test package replacement (`adb install -r`, data preserved)
  retained the German selection and German-only blocking. See
  `regional-runtime/apk-update.txt` and `apk-update-post-*.log`.


## `.12` Bulgarian recheck (2026-12-08)

The Bulgarian asset changed from the unlicensed `stanev.org` list to the
GPL-3.0-only AdGuard Bulgarian filter, so the regional check was repeated.

- Tested on Android 14 in a secondary profile (user 10).
- Package: `io.github.dendizirik.graphite.test` (dev-key signed, same `.12`
  code plus test-only `GraphiteConfig` log lines); production `.12` was not
  modified for this check.
- App locale: `bg-BG` via `cmd locale set-app-locales`.
- Config logs: `GRAPHITE_CONFIG_CONDITION language=bg accepted=true` and
  `GRAPHITE_CONFIG_COMPONENT file=unindexed_ruleset_bulgaria bytes=7433`.
  The byte count matches the compiled asset.
- Blocking page: loopback page loaded a control script from `example.com` and
  test scripts from `ads2native.com` and `hdvmyo.com` through a host HTTP proxy
  on `127.0.0.1:8888` (`adb reverse`).
- Host proxy log: `GET http://example.com/bg-control.js`; no request for
  `ads2native.com` or `hdvmyo.com`.
- Page beacon: `control=1`, `bg=0`, confirming the control executed and the
  Bulgarian-rule scripts did not.
- `ads2native.com` and `hdvmyo.com` occur only in
  `config/filter-lists/filter_lists_easylist_bulgaria.txt` among the 21 fixed
  source lists, so the block is attributable to the Bulgarian asset rather than
  EasyList/EasyPrivacy.

Limits: this is a sample of two Bulgarian rules, not full list coverage; the
AdGuard-only syntax dropped by `ruleset_converter` is not exercised; the
one-start lag for language changes still applies.

## Limits

- The test package is dev-key signed and has test-only logging; it is not the
  production APK.
- The exact internal ruleset file is not read from app-private storage; the
  evidence is the selected component names, the server-side blocking result and
  the persisted version-check log.
- The one-start lag means language switching is not instant. This is documented
  as a limitation; the explicit content-language settings path calls
  `RulesetUpdater.update(true)`, but app-locale changes can rely on the next
  start/update window.
- The 19-locale loop is not a full locale coverage matrix; it covers the
  languages present in Config 228.
