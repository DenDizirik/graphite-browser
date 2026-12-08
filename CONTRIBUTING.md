# Contributing

Graphite is a security-sensitive downstream. Small, reviewable changes are
preferred.

## Before a pull request

- Run `tests/repository-checks.sh`.
- Run `tests/static-checks.sh` when the build tree is available.
- Run `tests/release-checks.sh` against a signed candidate when changing the
  release verifier.
- Do not commit APKs, keystores, passphrases, device serials, cookies, tokens or
  private logs.
- Do not add telemetry, advertising, remote configuration or a second Config
  update channel.
- Do not weaken a Vanadium hardening patch.

## Patch rules

- Keep the 306 Vanadium patches intact.
- Add Graphite changes as small patches on top, with a `series` entry and
  `SHA256SUMS` update.
- Preserve license headers and attribution.
- Update documentation and tests together with behavior.

## Security reports

Report vulnerabilities through [GitHub private vulnerability reporting](https://github.com/DenDizirik/graphite-browser/security/advisories/new).
