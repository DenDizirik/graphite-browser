# Regional language check

This is the repeatable device check used for the fresh profile. For a dev
test build, substitute `app.graphitebrowser.android.test`.

## Change language

```bash
adb shell cmd locale set-app-locales app.graphitebrowser.android \
  --user 10 --locales de-DE
adb shell cmd locale get-app-locales app.graphitebrowser.android --user 10
adb shell am force-stop --user 10 app.graphitebrowser.android
adb shell am start --user 10 \
  -n app.graphitebrowser.android/com.google.android.apps.chrome.Main
```

Load a loopback page and inspect the request header with a small logging
server:

```bash
adb reverse tcp:8767 tcp:8767
python3 header_server.py
```

Expected after restart:

- `navigator.languages` is `["de-DE"]`;
- `Accept-Language` is `de-DE,de;q=0.9`;
- the decoded `proto_config.pb2` contains
  `unindexed_ruleset_germany` with condition `language: "de"`.

## Limits

The selected ruleset is not directly observable because
`chrome://subresource-filter-internals` is disabled in the production build.
The check proves the language input and the Config condition, not the exact
runtime-selected asset. Revert to `en-US` after the test:

```bash
adb shell cmd locale set-app-locales app.graphitebrowser.android \
  --user 10 --locales en-US
```
