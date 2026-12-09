> Current source pin: Chromium `159.0.8154.58`, Vanadium `159.0.8154.58.0`
> with 313 Vanadium patches. The patch numbers, hashes and sample results below
> were captured for the earlier 158 comparison and must be re-resolved before
> being cited as current evidence; this file is retained as historical review
> material.

# Seccomp policy comparison and runtime coverage

Status: **source-equivalent to the Vanadium policy set; runtime coverage is
partial for process types not created on Android.** No exploit PoC was used.

## Effective policy source

The build uses Chromium `158.0.8127.107` at
`03768130ff041b65ae5b9ec12e4f1902756ffb44`, the 306-patch Vanadium series at
`5e0db42336624b5bd95c3f1985c9dc722c528543`, and four Graphite patches.

Graphite's three patches do not touch `sandbox/`, `seccomp/` or the sandbox
policy. Verified by the diff file list:

```
grep '^diff --git' patches/*.patch | grep -iE 'sandbox|seccomp'
# no output
```

The relevant Vanadium patches are retained byte-for-byte:

| Patch | SHA-256 |
| --- | --- |
| `0233-Support-restriction-of-dynamic-code.patch` | `f10829cb4ba8facb601b6a451a93d6bc7659a891f53c694631470b36f5df5705` |
| `0234-Restriction-of-dynamic-code-execution-via-seccomp-bp.patch` | `3e810367df5936adb5e0d5226a05df754cfba79e35b145da53d32d2721b96a03` |
| `0293-Allow-MADV_DONTNEED_LOCKED-needed-with-hardened-mall.patch` | `c9a80bd3cc887041827bf64444320371794d33e9b9e8a06e1b9514692d63c2aa` |

Vanadium adds these restrictions on top of the Chromium baseline:

- `RestrictMmapFlagsNoWX()`: anonymous mappings must be non-executable;
  writable mappings must not be executable; only the listed mapping flags are
  accepted; executable anonymous mappings and `MAP_HUGETLB`/newer flags crash
  with `SIGSYS`.
- `RestrictMprotectFlagsNoWX()`: `mprotect` may not add `PROT_EXEC`; only
  `PROT_READ | PROT_WRITE` (plus `PROT_MTE`/`PROT_BTI` on arm64) is accepted.
- `RestrictShmatFlags()`: rejects `SHM_EXEC`.
- Renderer and service policies call the normal JIT mapping restrictions only
  when JIT is enabled. When the child command line contains `--jitless`, the
  policy uses the no-WX path instead. This is a conditional narrowing, not a
  relaxation: a JITless child gets fewer mapping permissions.
- `MADV_DONTNEED_LOCKED` is allowed for hardened malloc; this does not permit
  executable mappings.

The production `args.gn` contains no seccomp disabling switch. The browser does
not add `--no-sandbox` or `--disable-seccomp-filter-sandbox` to production
children.

## Process-type matrix

Runtime sample from the installed `.10` production APK and the dev-signed test
package (`seccomp.tsv`, `processes.tsv`). `Seccomp: 2` means filter mode 2
(`SECCOMP_MODE_FILTER`); `Seccomp_filters` is the number of stacked BPF filters.

| Process | Android process | Policy source | NoNewPrivs | Seccomp | Filters |
| --- | --- | --- | ---: | ---: | ---: |
| Browser | Graphite browser (app UID) | `BaselinePolicyAndroid` | 0 | 2 | 1 |
| GPU | `:privileged_processN` (app UID) | `BaselinePolicyAndroid` | 0 | 2 | 1 |
| Zygote | `graphite_zygote` | zygote policy | 1 | 2 | 2 |
| Renderer | `:sandboxed_processN` (isolated UID `10xxx`) | `RendererProcessPolicy` | 1 | 2 | 4 |
| Sandboxed utility | `:sandboxed_processN` when present | `UtilityProcessPolicy` | 1 | 2 | 4 |
| Network service | not a separate process on this Android build | in-browser network service | — | — | — |

The GPU process is privileged because Android launches it with
`sandboxed=false`; it still receives the baseline seccomp filter and runs under
the app UID. Sandboxed renderers and utilities run under isolated UIDs, not the
app UID. No present process had `Seccomp: 0`.

## Android and GrapheneOS limits

- Android's JVM classloader and framework need file access, so the baseline
  policy cannot restrict the filesystem with seccomp. Android relies on
  SELinux, the app/isolated UID split and the zygote model instead. This is an
  Android platform limit, not a Graphite removal.
- The browser cannot prove the kernel's GrapheneOS-specific `execmem` policy
  from userspace. On the test device `CustomOSApis.isExecmemBlocked` is absent
  (`NoSuchMethodException`), so the GrapheneOS kernel restriction is not
  available; JITless is still requested by the browser command line/Config.
- The BPF bytecode is not exposed through `/proc`; the evidence is the source
  policy, the compiled binary and the observed `/proc/<pid>/status` filter
  counts. A policy-by-policy kernel disassembly was not performed.
- Utility/network process types were not present in the tested browser run, so
  their compiled policies are covered by source review, not runtime sample.
- No exploit or syscall-fuzzing test was run. The test does not prove that no
  bypass exists.

## Comparison conclusion

Graphite does not weaken the Vanadium seccomp set. It applies the same 306
Vanadium patches and adds no sandbox patch. Relative to plain Chromium at the
same revision, the Vanadium/Graphite policy adds W^X and `SHM_EXEC`
restrictions. Relative to Vanadium, the only difference is the Graphite product
identity and content-filter/About patches, none of which touch seccomp.

Residual uncertainty is runtime coverage and the Android/GrapheneOS kernel
boundary, not a downstream policy relaxation.
