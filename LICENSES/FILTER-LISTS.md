# Filter-list provenance and licensing

Graphite compiles the 22 content-blocking resources itself with the original
Vanadium tools from the fixed lists in `config/filter-lists/`. These are **not**
a byte-for-byte copy of the official Vanadium Config 229 APK.

## Resource identity

- Graphite resource revision: `2026-12-09.1`
- Upstream Config schema version: `229`
- Upstream Vanadium tag: `159.0.8154.58.0`
- Upstream Vanadium commit: `f776abbd70ba23ec3f1b4943254455f288e70e02`
- Source lock: `config/filter-lists.lock.json`
- Compile: `scripts/build-config.sh`
- Reproducibility: `scripts/verify-config-reproducibility.sh` (22/22 byte-identical)

## Fixed source lists

| Asset | List | Version / revision | License | Attribution | SHA-256 |
|---|---|---|---|---|---|
| `unindexed_ruleset_arabic` | Liste AR | `202612061351` | [CC-BY-SA-3.0](https://creativecommons.org/licenses/by-sa/3.0/) | Liste AR contributors | `a1a42e1270f8888cea6ff0fa4fb187031b8c11f8bf0a1ceb5ef203a7d2348787` |
| `unindexed_ruleset_bulgaria` | AdGuard Bulgarian filter | `8595de6319512aa300078610ddac55e205eb0716` | [GPL-3.0-only](https://github.com/AdguardTeam/AdguardFilters/blob/master/LICENSE) | AdGuard Filters authors | `9679f4e157b43f52b8497f30771be1847fa900a185341773235950950e6ca06a` |
| `unindexed_ruleset_china` | EasyList China | `202612061351` | [GPL-3.0-or-later OR CC-BY-SA-3.0-or-later](https://easylist.to/pages/licence.html) | The EasyList authors | `f547e56a1dc1251793f1ca6c2788d96ffe44394ef6fa1b7e630922a3179c5a47` |
| `unindexed_ruleset_dutch` | EasyList Dutch | `202612061351` | [GPL-3.0-or-later OR CC-BY-SA-3.0-or-later](https://easylist.to/pages/licence.html) | The EasyList authors | `4ddb1bfe4d775f0ff85af9dfaf7febc5fd326e9a43ca2c193180878432c52216` |
| `unindexed_ruleset_french` | Liste FR | `202612061351` | [CC-BY-SA-3.0](https://creativecommons.org/licenses/by-sa/3.0/) | Liste FR contributors | `ebae16d3cbd4afd867e7caf457540784a6a3c3306ec1c5fa65c03d7f8bf7687c` |
| `unindexed_ruleset_germany` | EasyList Germany | `2d65137ff2ba9192bf577cb7995db793201d2774` | [GPL-3.0-or-later OR CC-BY-SA-3.0-or-later](https://easylist.to/pages/licence.html) | The EasyList authors | `0f8744886fde9c1203917f2328ab294eeb56704abbe83d4735469ecfb6fb4c1a` |
| `unindexed_ruleset_hebrew` | EasyList Hebrew | `not stated` | [GPL-3.0-or-later OR CC-BY-SA-3.0-or-later](https://easylist.to/pages/licence.html) | The EasyList authors | `bae7e660ae7925c4c6c0642c451c6f3a94fba92b1662cc671fbf01f66b10dab9` |
| `unindexed_ruleset_indian` | IndianList | `202612061351` | [GPL-3.0-or-later OR CC-BY-SA-3.0-or-later](https://easylist.to/pages/licence.html) | The EasyList authors | `1cd899ef0f43758d9b2cb137c2b3dfdf406db24907c57e5c284d28534d3e9d46` |
| `unindexed_ruleset_indonesia` | ABPindo | `202612050311` | [GPL-3.0-or-later OR CC-BY-SA-3.0-or-later](https://raw.githubusercontent.com/ABPindo/indonesianadblockrules/master/LICENSE) | The ABPindo authors | `d58fb7095179e5f3f4b995c331f4bb361ef01c775f4c8d587f1e928469f5fa4d` |
| `unindexed_ruleset_italy` | EasyList Italy | `202612061351` | [GPL-3.0-or-later OR CC-BY-SA-3.0-or-later](https://easylist.to/pages/licence.html) | The EasyList authors | `4602cc3ee0803ee96e81d1b0eca064b96b98abccc0f2f79fc2bf1e1250ef9f51` |
| `unindexed_ruleset_korean` | KoreanList | `202612061351` | [GPL-3.0-or-later OR CC-BY-SA-3.0-or-later](https://easylist.to/pages/licence.html) | The EasyList authors | `0e26382c9f292d56cde090f956b0191f3b52ca3e9c6b7cc32905af5491b76b50` |
| `unindexed_ruleset_latvian` | Latvian List | `202612051344` | [CC-BY-SA-4.0](https://creativecommons.org/licenses/by-sa/4.0/) | Latvian List contributors | `39f859b32cb7198ff1d87bc31998da2d66338f2377df7f4237cb869d0813429b` |
| `unindexed_ruleset_lithuanian` | EasyList Lithuania | `4December2026v1` | [GPL-3.0-only](https://www.gnu.org/licenses/gpl-3.0.txt) | EasyList Lithuania contributors | `9ef4cd400537463c8e701e28790df18c0f231286616b4992657f1a13a7f15a13` |
| `unindexed_ruleset` | Adblock Warning Removal List | `41329272c303dc170809bc1dfe7ad132b2e843f1` | [GPL-3.0-or-later OR CC-BY-SA-3.0-or-later](https://easylist.to/pages/licence.html) | The EasyList authors (https://easylist.to/) | `cd3804d02ba08a9f9cf53122919583bde413d5ca92b47a788c1f5ea79d627982` |
| `unindexed_ruleset_nordic` | 🏔️ Dandelion Sprouts helnordiske filtre (Møter ABPs inkluderingsregler — Firefox ≥121, Chrom* ≥105) | `281120261` | [Dandelicence-1.4](https://github.com/DandelionSprout/adfilt/blob/master/LICENSE.md) | Dandelion Sprout | `398eabe303725d822eba0c973066b334d69768a20aeac6069f061e3480e5c85b` |
| `unindexed_ruleset_polish` | EasyList Polish | `202612061351` | [GPL-3.0-or-later OR CC-BY-SA-3.0-or-later](https://easylist.to/pages/licence.html) | The EasyList authors | `bcd2ad6ef4d92914459ee6df9354303a3592ad6f73499e0fc649aeed18c27048` |
| `unindexed_ruleset_portuguese` | EasyList Portuguese | `202612061351` | [GPL-3.0-or-later OR CC-BY-SA-3.0-or-later](https://easylist.to/pages/licence.html) | The EasyList authors | `0b8111437a9848845cee9df42aa9203bb1a0af1d2886f44d8cd8f6c472aff35f` |
| `unindexed_ruleset_romanian` | ROLIST - Romanian Adblock List | `not stated` | [CC-BY-3.0](http://creativecommons.org/licenses/by/3.0/) | ROList contributors | `d598ec375858000f7eaa3c192a5c06f449f3ffd4934e0e378a778b06044af198` |
| `unindexed_ruleset_russian` | RU, UA, UZ, KZ | `202612061352` | [CC-BY-3.0](http://creativecommons.org/licenses/by/3.0/) | RU AdList contributors | `e0f5103030954ccabb58c77268c2b269750d9c3ec08a8026ec2f354990837150` |
| `unindexed_ruleset_spanish` | EasyList Spanish | `202612061351` | [GPL-3.0-or-later OR CC-BY-SA-3.0-or-later](https://easylist.to/pages/licence.html) | The EasyList authors | `62e8e29bccc849301071d4762b2b290b34f23dadaf9896d5ae0321c411aab460` |
| `unindexed_ruleset_vietnam` | ABPVN List | `20261206090900656` | [GPL-3.0-only](https://github.com/abpvn/abpvn/blob/master/LICENSE) | ABPVN contributors | `90a0f30c0c75d85ef5456b49560ad9f18945635f1e8501e37b72fb94e512d356` |

The complete upstream URLs and retrieval timestamps are in the lock
manifest. The main ruleset is compiled from the concatenation of
`antiadblockfilters.txt`, `easylist.txt` and `easyprivacy.txt`.

## License texts and attribution

The applicable license texts are included under
`LICENSES/filter-list-texts/`: GPL-3.0, CC-BY-SA-3.0, CC-BY-SA-4.0,
CC-BY-3.0, the ABPindo dual-license notice and Dandelicence 1.4.

- EasyList/EasyPrivacy and the EasyList regional lists: GPL-3.0-or-later or
  CC-BY-SA-3.0-or-later; attribution "The EasyList authors
  (https://easylist.to/)".
- Liste AR / Liste FR: CC-BY-SA-3.0, as stated in the list headers.
- RU AdList / ROLIST: CC-BY-3.0, as stated in the list headers.
- Latvian List: CC-BY-SA-4.0, as stated in the list header.
- EasyList Lithuania: GPL-3.0-only, as stated in the list header.
- ABPVN: GPL-3.0, as stated in the list header.
- ABPindo: GPL-3.0-or-later or CC-BY-SA-3.0-or-later; full ABPindo notice included.
- Dandelion Sprout Nordic list: Dandelicence 1.4; full text included.
- Bulgarian asset: the original `stanev.org` list had no explicit license.
  Graphite replaced it with the AdGuard Bulgarian filter from the
  `AdguardTeam/AdguardFilters` repository, which is distributed under
  GPL-3.0-only. The pinned revision is recorded in the lock manifest. This is a
  licensing-driven replacement; AdGuard-specific syntax unsupported by
  Chromium's `ruleset_converter` is dropped, so Bulgarian coverage is narrower
  than the original list.

## Reproducibility

Two independent compilations from the same fixed lists produced 22/22
byte-identical assets and an identical manifest. The converter and Config
generator hashes are recorded in the compiled manifest. Normal builds do not
fetch list URLs; `scripts/update-filter-lists.sh --fetch` is the only explicit
update operation.

## Relationship to official Config 229

The official Config 229 APK remains a comparison artifact. In the pre-rebuild
comparison, `proto_config.pb2` matched exactly, 10 of 21 self-compiled rulesets
matched, and 11 differed; the differences reflect list updates. The earlier
228 comparison matched 11 of 21 before the Bulgarian list replacement. Graphite
identifies its resources by their own hashes and resource revision and does not
call them an official Config copy.

