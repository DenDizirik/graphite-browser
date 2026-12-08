# Controlled content-filter and site-isolation test

This is the reproducible procedure used for the `.9` joint audit. It is a
manual device test; it is not part of the build and does not change the APK.

## Scope

- Base subresource-filter blocking of a local `/ads/cbr.js` path.
- Two successful control scripts, so a missing ad request is not just a broken
  page.
- Cross-site iframe OOPIF, with a same-site iframe as the control.

It does not test regional lists, tracker-specific rules, fresh profiles,
JITless/Wasm policy, broader process-swap coverage or MTE.

## Fixtures

The files under `tests/runtime-fixtures/` are intentionally local and
non-network:

- `content-filter/index.html` loads two controls and `/ads/cbr.js`.
- `content-filter/control/cbr.js` sets `window.control1`.
- `content-filter/control/cbr-again.js` sets `window.control2`.
- `content-filter/ads/cbr.js` sets `window.adScriptLoaded`; it should not run.
- `oopif/index.html` embeds a same-origin iframe and a `localhost` iframe.
- `oopif/same.html` and `oopif/cross.html` are marker pages.

## Procedure

1. Start two logging HTTP servers from the repository root, one for the
   content-filter page and one for the OOPIF page:

   ```bash
   python3 -m http.server 8765 --bind 127.0.0.1 \
     --directory tests/runtime-fixtures/content-filter
   python3 -m http.server 8766 --bind 127.0.0.1 \
     --directory tests/runtime-fixtures
   ```

2. Expose both ports to the device and install/open `.9`:

   ```bash
   adb reverse tcp:8765 tcp:8765
   adb reverse tcp:8766 tcp:8766
   ```

3. Load `http://127.0.0.1:8765/index.html` in Graphite.

4. Confirm both controls executed and the ad script did not. The server log must
   contain both control requests and no `/ads/cbr.js` request. With CDP
   attached, `Network.loadingFailed` for `/ads/cbr.js` should report
   `blockedReason=subresource-filter`.

5. Load `http://127.0.0.1:8766/oopif/index.html`. With CDP
   `Target.setDiscoverTargets` + `Target.getTargets`, the `localhost`,
   `lvh.me` and `localtest.me` iframes should appear as separate iframe
   targets. `Page.getFrameTree` for the main target should still contain the
   same-site iframe.

6. Remove the reverse mappings and stop the servers:

   ```bash
   adb reverse --remove tcp:8765
   adb reverse --remove tcp:8766
   ```

## Expected evidence

- Two control requests in the server log.
- No `/ads/cbr.js` request in the server log.
- CDP `blockedReason=subresource-filter` for `/ads/cbr.js`.
- Separate iframe targets for the three cross-site hosts.
- The same-site iframe in the main target's frame tree.

The joint audit observed the first pair on the Android 14 `.9` device. The
expanded fixture adds `lvh.me` and `localtest.me`; all three resolve to
`127.0.0.1` but are different sites. Same-site frames remaining in the main
renderer tree is expected.
