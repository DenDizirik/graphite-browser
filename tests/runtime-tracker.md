# Tracker filter check

This is the repeatable tracker-script check used on the fresh `.9` profile.

## Procedure

1. Serve a local page with these script URLs:

   ```html
   <script src="https://connect.facebook.net/en_US/fbevents.js"></script>
   <script src="https://www.googletagmanager.com/gtag/js?id=G-TEST"></script>
   <script src="https://googleads.g.doubleclick.net/pagead/id"></script>
   <script src="https://static.ads-twitter.com/uwt.js"></script>
   ```

2. Expose the local page to the device and load it in Graphite with CDP
   attached, cache disabled.
3. Collect `Network.loadingFailed` for the four script requests.

## Expected result

All four failures should carry `blockedReason: subresource-filter` with an
empty `errorText`. The local page loads, but no tracker request succeeds.

This sample is not full tracker-list coverage. The router/provider ad blocker
is still present; the CDP reason distinguishes the browser filter from a network
failure.
