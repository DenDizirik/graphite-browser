# Security policy

## Supported versions

Graphite supports the latest public GitHub release only. Older releases and
unpublished builds are not supported. Security fixes are shipped in a new
signed APK; there is no separate update channel for the browser.

The latest release is listed at
<https://github.com/DenDizirik/graphite-browser/releases/latest>.

## Reporting a vulnerability

Use GitHub private vulnerability reporting for this repository:

<https://github.com/DenDizirik/graphite-browser/security/advisories/new>

Do not open a public issue for a suspected vulnerability, and do not include
exploit details, private data or another person's device information in a public
report.

Reports should include the affected Graphite version, Android version and
device model, reproduction steps, impact, and any relevant logs with secrets and
personal data removed.

## Scope

Graphite-specific code includes its patch series, build and release scripts,
Config bundling, application identity, documentation and packaging. Graphite
does not maintain Chromium or Vanadium. Issues that are solely in upstream
Chromium or Vanadium should be reported to the appropriate upstream project;
Graphite may not be able to fix them independently.

Graphite runs on standard Android and does not provide GrapheneOS kernel,
SELinux, verified-boot or OS-update guarantees. See `KNOWN-LIMITATIONS.md`.

## Responsible disclosure

Please allow a reasonable period for investigation and coordinated disclosure
before publishing details. Graphite does not promise a fixed response or fix
timeline. Maintainers will use GitHub's private advisory workflow where
possible and will credit reporters who request it.

Do not test against devices, accounts or data you do not own or have permission
to test. Do not use denial-of-service, social engineering or destructive tests.
