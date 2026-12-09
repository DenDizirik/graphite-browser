# Architecture

Graphite is a single-APK Android browser derived from GrapheneOS Vanadium. It
applies the complete Vanadium patch series and a small Graphite patch series,
then compiles the Vanadium Config resources from fixed upstream filter lists
and bundles them into the browser APK. The official Config APK is not embedded.

## Upstream

- Chromium `159.0.8154.58`
  (`dddaafb376caed960222ec039fe068737c3bb2db`)
- Vanadium `159.0.8154.58.0`
  (tag object `5351876bf5400a189c6a862cae2c4022aa52f6b2`,
  commit `f776abbd70ba23ec3f1b4943254455f288e70e02`)
- 313 Vanadium patches + 4 Graphite patches

The Graphite patches cover application identity, branding and Android
compatibility; single-APK content-filter delivery; About-page version display; and
fail-closed Config failure handling (`0002`/`0004`). See `patches/series`.

## Single APK

- Package: `app.graphitebrowser.android`
- WebView package: `app.graphitebrowser.android.webview` (not shipped)
- Test builds: `app.graphitebrowser.android.test`
- arm64-v8a only, minSdk 34
- No separate Config APK (GrapheneOS ships `app.vanadium.config` separately)
- No browser self-update
- No in-browser filter/config updater

Filter lists and Config feature data are updated only by installing a new signed
Graphite APK. Signed security components such as CRLSet and PKI metadata still
use Chromium's Component Updater.

## Self-built Config assets

At build time `scripts/build-config.sh` compiles `proto_config.pb2` with the
upstream Vanadium Config generator and all 21 `unindexed_ruleset*` files with the
upstream `ruleset_converter`. The inputs are the fixed lists in
`config/filter-lists/`, pinned by `config/filter-lists.lock.json`. The build
validates the generated assets against the current Chromium reader/schema and
injects them into the APK before signing. It does not download filter lists or
use a Config APK.

The runtime parser reads `proto_config.pb2` from the browser APK. The selected
main and regional ruleset is passed to `RulesetService`, which indexes and
publishes it to renderers. The upstream schema version (`229`) and the Graphite
resource revision (`2026-12-09.1`) are recorded separately.

## Versioning

- Android package versionCode is generated from the Chromium version and
  `GRAPHITE_EXT_VERSION` (0..99).
- The same value is used as the ruleset content version; a new APK triggers a
  reindex.
- The upstream Config schema version (`229`) and the Graphite resource revision
  are separate provenance metadata.
- The browser versionCode is also the ruleset content version used by upstream
  `RulesetService`.
- `Spec.min_version`/`max_version` gating still uses the browser/WebView package
  versionCode, not the Config version.

## Feature flags

Feature flags remain embedded in the signed APK. There is no remote flag
channel. The build injects the self-compiled `proto_config.pb2`; the parser applies
the browser/WebView spec conditions using the browser package versionCode and OS
feature information.

## Update monitoring

`scripts/history.py update` is the upstream monitor. The GitHub workflow is
configured to run it every three hours once the workflow commit is pushed. It
separates full Stable from Early Stable using the
Chrome version-history rollout fraction, tracks Chrome patch releases within a
major, and compares the upstream state with the **published** Graphite release
from the GitHub releases API, not only with the local pin.

The monitor treats these as actions:

- a newer full Stable Chrome than the public Graphite release;
- a newer Chrome patch in the same major;
- a newer Vanadium tag than the public release;
- a pin updated locally without a corresponding public release;
- inability to determine the full Stable/Early Stable split.

Early Stable is informational. A Chrome patch that only increments
`chrome/VERSION` is not automatically a security fix; the monitor does not
claim that it is. The first `.7` release is treated as the launch baseline, not
as a measured post-launch reaction. There are currently zero observed
post-launch upstream cycles, so the 24-hour objective is unproven.

## Security components

Graphite does not operate a component service. The Graphite compatibility patch
restores Chromium's HTTPS component endpoints (`update.googleapis.com` and the
original download URL) instead of Vanadium's `update.vanadium.app`/
`dl.vanadium.app` proxy. Component checks/downloads can therefore expose the
client IP and normal request metadata to Google; Graphite does not claim
Vanadium-equivalent network privacy for this path. TLS verification and normal
component signature checks remain in place.

Component Updater pings are disabled by the Vanadium patch set. CRLSet and other
security components still use the standard signed component path. The upstream
Subresource Filter component is not registered on Android; content filter data
comes only from the signed APK and updates only with a new Graphite APK.

## Limitations

Graphite relies on the Android OS for sandboxing, seccomp and MTE support.
GrapheneOS-specific kernel/SELinux hardening, verified boot and update metadata
cannot be reproduced on standard Android. See [Known limitations](../KNOWN-LIMITATIONS.md).
