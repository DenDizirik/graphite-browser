# Third-party notices

Graphite is built from Chromium and GrapheneOS Vanadium. This file records the
main third-party components that require attribution. It is not a replacement
for the license files shipped by each upstream project.

## Chromium

Chromium is Copyright The Chromium Authors and other contributors. It is
distributed primarily under the BSD 3-Clause license, with additional licenses
for third-party components. The complete license texts are present in the
Chromium source tree under `LICENSES/`, `third_party/*/LICENSE*` and component
directories. Graphite does not relicense Chromium.

## GrapheneOS Vanadium

Vanadium is Copyright © 2016-2026 GrapheneOS and its contributors. Vanadium's
patches are GPL-2.0-only, with the exceptions recorded in
`LICENSES/Apache-2.0-exception.md`, `LICENSES/FTL-exception.md` and
`LICENSES/WebView-exception.md`. Those files are preserved in this repository.
Graphite's downstream patches are also GPL-2.0-only.

## Content-blocking filter lists

Graphite compiles the 22 `proto_config.pb2` / `unindexed_ruleset*` resources
itself with the original Vanadium tools from the fixed lists under
`config/filter-lists/`. It does **not** embed the official Vanadium Config 228
APK, and the resources are not called a byte-for-byte copy of it.

Every source list is recorded in `config/filter-lists.lock.json` with its
upstream URL, retrieval date, version/revision, SHA-256, license and
attribution. The applicable license texts are under
`LICENSES/filter-list-texts/`. EasyList/EasyPrivacy and the EasyList regional
lists are GPL-3.0-or-later or CC-BY-SA-3.0-or-later; other regional lists use
the terms stated by their authors. The Bulgarian asset uses the AdGuard
Bulgarian filter from `AdguardTeam/AdguardFilters`, distributed under
GPL-3.0-only; the original `stanev.org` list was removed because it had no
explicit redistribution license. AdGuard-specific syntax unsupported by
Chromium's converter is dropped, so Bulgarian coverage is narrower. See
`LICENSES/FILTER-LISTS.md` and `docs/CONFIG-BUILD.md`.

## Android, LLVM, and other build dependencies

Chromium's Android toolchain and third-party dependencies carry their own
licenses (Apache-2.0, BSD, MIT, LLVM, and others). They are fetched from the
pinned Chromium revision and retain their upstream license files. Graphite does
not vendor or relicense them.

## Graphite artwork

The final Graphite launcher artwork is original project artwork created by the
project owner for Graphite. It is distributed under the project's
GPL-2.0-only terms as part of this repository. "Steel" is only the colour-theme
name; the product is Graphite. The artwork is not a GrapheneOS, Vanadium or
Chrome APK asset and does not imply affiliation with those projects; the blue
centre is a colour value, not a Chrome logo. No separate third-party artwork
license or attribution is required. See [`ARTWORK.md`](ARTWORK.md).

## Reporting a licensing problem

Open a private security report if the issue involves a security-sensitive
distribution problem, or a normal GitHub issue if it is a documentation or
attribution error. Do not redistribute a release until the issue is resolved.
