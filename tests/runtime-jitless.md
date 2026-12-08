# JITless/Wasm check

This is the repeatable device check used for the fresh profile.

## Default

1. Open **Settings → Site settings → Content → JavaScript JIT**.
2. Confirm **Don't allow sites to use JavaScript JIT** is selected.
3. Load `http://127.0.0.1:8765/index.html` and run:

   ```js
   (async () => {
     const bytes = Uint8Array.from([0, 97, 115, 109, 1, 0, 0, 0]);
     const result = await WebAssembly.instantiate(bytes);
     return result.instance instanceof WebAssembly.Instance;
   })()
   ```

   The expected result is `true`: Wasm is available in the default JITless
   policy.

## Site exception

1. On the JavaScript JIT page, choose **Add site exception**.
2. Enter `127.0.0.1` and confirm it appears under **Allowed (1)**.
3. Remove the exception through its overflow menu.
4. Confirm the page returns to **Add site exception** with no allowed entries.

## Limits

This verifies the default policy, the UI path and Wasm availability. It does
not identify the Wasm execution tier or prove that an exception changes the
tier. That requires deeper instrumentation than the production build exposes.
