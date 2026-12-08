> Historical comparison. Graphite now self-compiles its Config resources from
> fixed lists; see `docs/CONFIG-BUILD.md`. This file documents the pre-change
> comparison with the official Config 228 APK and is retained as evidence.

# Config 228 rule-asset reproduction

Status: **partial, documented honestly.** The 22 official Config 228
assets are embedded byte-for-byte by Graphite; 21 are rulesets (one main and 20
regional). Reproduction from the local text sources is exact for **11 of 21**
rulesets and differs for **10 of 21**. Exact byte correspondence for those ten
is **not claimed**.

## Upstream identity

- Vanadium repository: `https://github.com/GrapheneOS/Vanadium.git`
- Vanadium tag: `158.0.8127.107.0`
- Vanadium tag object: `43c64cfb8220ddbb6f2d4a96283dfa6b3d4a8f9e` (SSH-signed by `contact@grapheneos.org`, ED25519 key `SHA256:AhgHif0mei+9aNyKLfMZBh2yptHdw/aN7Tlh/j2eFwM`)
- Vanadium commit: `5e0db42336624b5bd95c3f1985c9dc722c528543`
- Tagged at: `2026-12-01T23:36:40Z`
- Chromium tag/commit: `158.0.8127.107` / `03768130ff041b65ae5b9ec12e4f1902756ffb44`
- `args.gn` declares `config_apk_package = "app.vanadium.config"` and `config_apk_version_code = "228"`.

## Official artifact

- Package: `app.vanadium.config`, versionCode/versionName `228`.
- APK SHA-256: `c2e3cf0c3c79bf12143111b4da83862da8f66f5eefb2231bed68da1dc85fc3b0`.
- Signer certificate SHA-256: `c6adb8b83c6d4c17d292afde56fd488a51d316ff8f2c11c5410223bff8a7dbb3`.
- Per-asset hashes: `build/vanadium-config/228/manifest.json`; the same data is pinned in the release manifest.
- No official Config 228 build attestation or source-snapshot manifest is published at the reviewed upstream locations.

## Tool and parameters

- Converter: Chromium `components/subresource_filter/tools:ruleset_converter`.
- Host binary used: `out/Graphite/clang_x64/ruleset_converter`, SHA-256 `d7df5dd698ccdb63cbae8de5cba8223dccf76956dee42156d50952468c66b41d`.
- Build recipe: `vanadium/android_config/filter_lists/generate_ruleset.gni`.
- Command shape:

```
ruleset_converter \
  --input_format=filter-list \
  --output_format=unindexed-ruleset \
  --input_files=<source-list.txt> \
  --output_file=<unindexed_ruleset_name>
```

- The main ruleset is compiled from the concatenation of `antiadblockfilters.txt`, `easylist.txt` and `easyprivacy.txt`; the regional rulesets use one source file each.
- Filter-list source URLs are pinned in `build/vanadium/.gclient`. The downloaded `filter_lists_*.txt` files are ignored by Git (`.gitignore` contains `/*.txt` and `/*.txt.sha256`). They are **not** part of the Vanadium commit.

## Reproduction table

| Ruleset | Official bytes | Official SHA-256 | Reproduced bytes | Reproduced SHA-256 | Result | Source bytes | Source SHA-256 |
|---|---:|---|---:|---|---|---:|---|
| `arabic` | 77458 | `f6962bca4140c1e1801a0a545b323b5e68e352eb3894a9bff6468cc2856ea67a` | 77458 | `f6962bca4140c1e1801a0a545b323b5e68e352eb3894a9bff6468cc2856ea67a` | **MATCH** | 61944 | `a1a42e1270f8888cea6ff0fa4fb187031b8c11f8bf0a1ceb5ef203a7d2348787` |
| `bulgaria` | 72413 | `60b0c1af0e48f8db7a4a5e1263f2c04868c4154be1b3f858816465546298136c` | 72413 | `60b0c1af0e48f8db7a4a5e1263f2c04868c4154be1b3f858816465546298136c` | **MATCH** | 51865 | `cd001c6f13207bd6292735efb385344ee682ba7965b40acc02a32bdbe08579a4` |
| `china` | 742281 | `71078e806a4db58078454610d4afd9d3c2f25133ac3578195982d9aeb3a4529b` | 744108 | `9590caf77623270aab9fbe980fb739f14775f1d2cac21714d57a3dbc7151ae99` | **DIFF** | 497546 | `f547e56a1dc1251793f1ca6c2788d96ffe44394ef6fa1b7e630922a3179c5a47` |
| `dutch` | 97588 | `364b685644bca22a20fe94ceb22bdbd4b925dd4225a50b3f4aca4c51ec3d68c7` | 97588 | `364b685644bca22a20fe94ceb22bdbd4b925dd4225a50b3f4aca4c51ec3d68c7` | **MATCH** | 69559 | `4ddb1bfe4d775f0ff85af9dfaf7febc5fd326e9a43ca2c193180878432c52216` |
| `french` | 609349 | `874d1da29df44399fac9bc26795b8462882203c1636581c36a19cf84be42a585` | 611841 | `e203c646c61441b3e7ff23dd23c543169ccc52d6ea7d1715fa9587858e1360bf` | **DIFF** | 442879 | `ebae16d3cbd4afd867e7caf457540784a6a3c3306ec1c5fa65c03d7f8bf7687c` |
| `germany` | 377087 | `5ee0c543ca6da7934375744095f40e2cdca176ccbfbb1e8a133a81de168d6614` | 377087 | `5ee0c543ca6da7934375744095f40e2cdca176ccbfbb1e8a133a81de168d6614` | **MATCH** | 283075 | `0f8744886fde9c1203917f2328ab294eeb56704abbe83d4735469ecfb6fb4c1a` |
| `hebrew` | 99205 | `bcd34e6ae0bbd93557c1b512a8dd81a763ae45a4508dbcdb6801f3ed8c34d537` | 99205 | `bcd34e6ae0bbd93557c1b512a8dd81a763ae45a4508dbcdb6801f3ed8c34d537` | **MATCH** | 239831 | `bae7e660ae7925c4c6c0642c451c6f3a94fba92b1662cc671fbf01f66b10dab9` |
| `indian` | 871913 | `e19667d2be9e7b683cb76a62c00e94c287e0bae789b2977c151025bc3747b534` | 876356 | `592b527bfdb767df49214fbe6def5576d6fa8f9f54933f2b3df7441c23093c5c` | **DIFF** | 666929 | `1cd899ef0f43758d9b2cb137c2b3dfdf406db24907c57e5c284d28534d3e9d46` |
| `indonesia` | 233342 | `2b45852f9224bea5b713328ed6d90dcd7fb6722a8dd2e8262607925958026437` | 236951 | `6b02e3c095e51da69f5e198779822ef6ee3307d0895f09d85909db87ebb8ed80` | **DIFF** | 323991 | `d58fb7095179e5f3f4b995c331f4bb361ef01c775f4c8d587f1e928469f5fa4d` |
| `italy` | 267011 | `1a3e06160d4cbae560f913d7fe70561883ce8096febc9766e4d4a22f90c584ea` | 267011 | `1a3e06160d4cbae560f913d7fe70561883ce8096febc9766e4d4a22f90c584ea` | **MATCH** | 190554 | `4602cc3ee0803ee96e81d1b0eca064b96b98abccc0f2f79fc2bf1e1250ef9f51` |
| `korean` | 56880 | `9c930c4928958b6fd32de52888477b305e6767a1320239e6b3a2c6d1306f852b` | 56880 | `9c930c4928958b6fd32de52888477b305e6767a1320239e6b3a2c6d1306f852b` | **MATCH** | 46558 | `0e26382c9f292d56cde090f956b0191f3b52ca3e9c6b7cc32905af5491b76b50` |
| `latvian` | 21454 | `0795693cc5f5eb388af326e7066629ae0cd93556e14086ab0f01a21b646a75c6` | 21676 | `b7da66be3f05bbc4f37f0654db20ca758b1bd94745710ab2caa354212bf1cdf2` | **DIFF** | 16350 | `39f859b32cb7198ff1d87bc31998da2d66338f2377df7f4237cb869d0813429b` |
| `lithuanian` | 70897 | `53f369489df6c8e54e5273913bffa0aa669ff0814975890a1c338d0e1d3430fe` | 71092 | `dc98fccc17668b079c628e9894f8379cadcb48563c9af3756fcd85b8997ebcb5` | **DIFF** | 54474 | `9ef4cd400537463c8e701e28790df18c0f231286616b4992657f1a13a7f15a13` |
| `main` | 5575232 | `fe1f5d90b9da2fe4b60af19e49f439c3baaf12e8ae8ed10926d3303b1b13f3f6` | 5639745 | `5fe8e66acce2271e74bc14172725ecb8e15566b7136eb2107562bd73b20745ee` | **DIFF** | 3731580 | `cd3804d02ba08a9f9cf53122919583bde413d5ca92b47a788c1f5ea79d627982` |
| `nordic` | 456217 | `93e9fccca07be9f0cfa620cdd355060740b64e04247deca5ea1d072aa0c6c71e` | 456217 | `93e9fccca07be9f0cfa620cdd355060740b64e04247deca5ea1d072aa0c6c71e` | **MATCH** | 401163 | `398eabe303725d822eba0c973066b334d69768a20aeac6069f061e3480e5c85b` |
| `polish` | 255189 | `362b27ab4a5b4db00f9304f3549fe6529fd162dac53d83a1bc5bde8963575476` | 255463 | `6599f2ba78489221a042f10a76edd87632bd864cfaf11874822c7c4f44c7b20c` | **DIFF** | 198017 | `bcd2ad6ef4d92914459ee6df9354303a3592ad6f73499e0fc649aeed18c27048` |
| `portuguese` | 100991 | `fb79f9e6cdd7c462f2fd3f1d1b1b2fde00381f3dc9814338341556df2b361b3f` | 100991 | `fb79f9e6cdd7c462f2fd3f1d1b1b2fde00381f3dc9814338341556df2b361b3f` | **MATCH** | 75774 | `0b8111437a9848845cee9df42aa9203bb1a0af1d2886f44d8cd8f6c472aff35f` |
| `romanian` | 36866 | `3f578296c6f8a125b8533c5e297ffde796e8add6cb430987fea5fee513ee05c8` | 36866 | `3f578296c6f8a125b8533c5e297ffde796e8add6cb430987fea5fee513ee05c8` | **MATCH** | 26671 | `d598ec375858000f7eaa3c192a5c06f449f3ffd4934e0e378a778b06044af198` |
| `russian` | 1324789 | `c31bfc9475687ae0673290992cd1418c5e7722cae3057ba2769526fa76e29ea6` | 1324950 | `1ab4b527151bb95c0d74953cd6d71ec9ab0cc33bd52c6f440a9df2a1aa8c5243` | **DIFF** | 1113403 | `e0f5103030954ccabb58c77268c2b269750d9c3ec08a8026ec2f354990837150` |
| `spanish` | 168285 | `ac0e60a246ecb641c2a4b73be1ca77145e03ace9c472c414d262ab44a09b2e4e` | 168285 | `ac0e60a246ecb641c2a4b73be1ca77145e03ace9c472c414d262ab44a09b2e4e` | **MATCH** | 128859 | `62e8e29bccc849301071d4762b2b290b34f23dadaf9896d5ae0321c411aab460` |
| `vietnam` | 62615 | `cd96fa8fa3005fb4bf596685746d02a5947ff5853da8d9e53f94285939934fcf` | 62547 | `54c3eaf147f6ccb10e5cc356a29f408855c3df49e8a8a634bd8fd1840e0bb5fb` | **DIFF** | 46585 | `90a0f30c0c75d85ef5456b49560ad9f18945635f1e8501e37b72fb94e512d356` |

Exact matches: 11 (`arabic`, `bulgaria`, `dutch`, `germany`, `hebrew`, `italy`, `korean`, `nordic`, `portuguese`, `romanian`, `spanish`).
Mismatches: 10 (`china`, `french`, `indian`, `indonesia`, `latvian`, `lithuanian`, main, `polish`, `russian`, `vietnam`).

## Why the ten do not match

The Vanadium commit pins the conversion recipe, Config version and download URLs, but not the list bytes. `fetch_filter_lists` in `.gclient` downloads current content from mutable HTTPS endpoints at checkout/build time. The local snapshots used here were fetched on `2026-12-06 16:57` local time, five days after the Vanadium tag (`2026-12-01`). The official Config 228 APK contains no source-list version metadata, its ZIP timestamps are normalized, and no upstream build attestation or list snapshot is published. Therefore the exact source inputs for the ten mismatching assets cannot be identified from the pinned commit; the differences are consistent with list drift, but that is not proof. The embedded official bytes remain authoritative and hash-pinned.

## Consequence for licensing/provenance

The source bundle still includes the 21 text lists for review and GPL compliance, but it does **not** claim that those bytes are the exact inputs for the official Config 228 APK. `LICENSES/FILTER-LISTS.md`, `LICENSES/THIRD_PARTY-NOTICES.md`, `config/upstream.json` and `SOURCE-OFFER.txt` state this limitation. Exact correspondence would require an upstream Config build attestation or the original list snapshot.

