# Licensing

Graphite is a downstream of GrapheneOS Vanadium. The licensing is deliberately
split so that upstream notices are preserved:

- **Graphite original work** (Graphite-specific patches, scripts and
  documentation): **GPL-2.0-only**. The full text is in [`../LICENSE`](../LICENSE).
- **Vanadium-derived portions**: GPL-2.0-only with the three compatibility
  exceptions below. The exception texts come from Vanadium and are preserved
  verbatim.
- **Chromium and third-party components**: their own licenses. They are not
  relicensed by Graphite. See [`THIRD_PARTY-NOTICES.md`](THIRD_PARTY-NOTICES.md).
- **Filter lists**: compiled locally from fixed lists under
  `config/filter-lists/`, not embedded official Config bytes; provenance and
  the unresolved source-correspondence point are recorded in
  [`FILTER-LISTS.md`](FILTER-LISTS.md).
- **Launcher artwork**: original project artwork created by the project owner;
  details are recorded in [`ARTWORK.md`](ARTWORK.md).

## Vanadium exceptions

- [`Apache-2.0-exception.md`](Apache-2.0-exception.md) — Apache-2.0 patent
  clause compatibility.
- [`FTL-exception.md`](FTL-exception.md) — FreeType License credit clause
  compatibility.
- [`WebView-exception.md`](WebView-exception.md) — WebView boundary.

The root [`NOTICE`](../NOTICE) records copyright and attribution. The root
[`LICENSE`](../LICENSE) is the GPL-2.0 text used by GitHub's license detector.
