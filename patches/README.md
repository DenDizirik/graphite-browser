# Graphite patch series

Patches 0001–0010 were created while the product was named Erbium. Their
contents are retained as history; the filenames of 0001–0003 were later
normalized to remove the old name. Patch 0011 renames the product to Graphite
and replaces the icon kit with the Steel artwork. The final tree contains no
Erbium product name.

Graphite does **not** maintain a fork of the Chromium source tree. A build is
reproduced from three pinned layers:

1. Chromium at the exact commit in `config/upstream.json`.
2. GrapheneOS Vanadium at the exact signed tag in `config/upstream.json`,
   whose 306 patches are applied first.
3. Graphite patches in this directory, applied on top of the fully patched
   Vanadium tree.

## Ordering

`series` lists Graphite patches in application order. Every patch is a normal
`git format-patch` file with a commit message explaining:

- what changes;
- why the change is necessary;
- which requirement or upstream behaviour it preserves;
- whether it affects security, privacy, compatibility or only branding;
- how it was tested.

`scripts/apply-patches.sh` applies the list with `git am` and stops on the
first failure. It never uses `--skip`, `--3way` or `|| true`. An empty
`series` is valid only for the unmodified baseline.

## Rules

- One purpose per patch. Do not mix branding, compatibility and security
  changes in one commit.
- Prefer an upstream switch or GN argument over a source patch.
- Do not import patches from other Chromium forks.
- Do not modify a Vanadium patch in place. If an upstream patch must be
  changed, add an Graphite patch with a documented reason, or update the pin
  and port cleanly.
- Binary changes (icons) belong in their own patch.
- Never weaken a security mechanism to fix a build.

## Regenerating patches

Patches are generated from the patched tree, not hand-edited:

```sh
cd build/vanadium/src
git format-patch --no-signature --zero-commit --no-numbered <base>..<head>
```

The resulting files are copied here, added to `series`, and the build is
re-run from a clean checkout to prove that the series applies from scratch.

## Integrity

`config/upstream.json` records the aggregate SHA-256 of Vanadium's patch
series. `scripts/verify-upstream.sh` checks it before applying patches.
Individual Graphite patch hashes are checked by `scripts/apply-patches.sh`
against `patches/SHA256SUMS` when that file is present.
