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

Vanadium downloads filter lists at build time and compiles them into the config
APK. The lists are third-party data and retain their own licenses; Graphite does
not relicense them.

The primary EasyList and EasyPrivacy lists are, unless otherwise noted, dual
licensed under GPL-3.0-or-later and CC-BY-SA-3.0-or-later by the EasyList
authors (https://easylist.to/). Attribution: "The EasyList authors
(https://easylist.to/)". Other regional lists have their own authors and terms;
the exact URLs are listed in `.gclient` in the Vanadium revision pinned by
`config/upstream.json`.

Graphite distributes the filter lists only as compiled data inside the
GraphiteConfig APK and includes the downloaded source lists and their notices in
the release source bundle. No filter-list code is linked into Graphite's GPL-2.0
patches. Anyone redistributing the lists must comply with the applicable list
licenses.

## Android, LLVM, and other build dependencies

Chromium's Android toolchain and third-party dependencies carry their own
licenses (Apache-2.0, BSD, MIT, LLVM, and others). They are fetched from the
pinned Chromium revision and retain their upstream license files. Graphite does
not vendor or relicense them.

## Graphite artwork

The final Graphite launcher artwork was supplied for this project as a completed
Steel-theme kit. "Steel" is only the colour-theme name; the product is
Graphite. The artwork is not a GrapheneOS, Vanadium or Chrome APK asset and
does not imply affiliation with those projects; the blue centre is a colour
value, not a Chrome logo. Unless a separate notice is supplied, the artwork is
distributed under the project's GPL-2.0-only terms.

## Reporting a licensing problem

Open a private security report if the issue involves a security-sensitive
distribution problem, or a normal GitHub issue if it is a documentation or
attribution error. Do not redistribute a release until the issue is resolved.
