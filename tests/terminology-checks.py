#!/usr/bin/env python3
"""Static terminology and configuration-failure regression checks."""
from __future__ import annotations

import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
checks = 0
failures = 0


def check(name: str, condition: bool, detail: str = "") -> None:
    global checks, failures
    checks += 1
    if condition:
        print(f"ok: {name}")
    else:
        failures += 1
        print(f"FAIL: {name}{': ' + detail if detail else ''}", file=sys.stderr)


patch2 = (ROOT / "patches/0002-content-filter-single-apk-self-compiled-config.patch").read_text(encoding="utf-8")
patch3 = (ROOT / "patches/0003-about-config-and-ruleset-versions.patch").read_text(encoding="utf-8")
patch4 = (ROOT / "patches/0004-content-filter-fail-closed-config.patch").read_text(encoding="utf-8")
build = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
versioning = (ROOT / "docs/config-versioning.md").read_text(encoding="utf-8")
config_build = (ROOT / "docs/CONFIG-BUILD.md").read_text(encoding="utf-8")

check("patch 0002 describes self-compiled config", "self-compiled config" in patch2.lower())
check("patch 0002 has no official-Config subject", "bundle official Config" not in patch2)
check("patch 0003 labels the Config schema version", "Config schema version" in patch3)
check("patch 0003 has no official-Config label", "Official Vanadium Config version" not in patch3)
check("patch 0002 makes parser failures fatal", "IllegalStateException" in patch2 and "refusing to run without it" in patch2)
check("patch 0002 adds no ParsedConfigs.EMPTY fallback", not any(line.lstrip().startswith("+") and "return ParsedConfigs.EMPTY" in line for line in patch2.splitlines()))
check("patch 0004 makes ruleset failures fatal", "IllegalStateException" in patch4 and "bundled content-filter ruleset is unavailable" in patch4)
check("build.sh does not mention the obsolete Config APK override", "GRAPHITE_VANADIUM_CONFIG_APK" not in build)
check("build.sh describes self-compiled resources", "self-compiled Vanadium Config" in build)
check("build.sh rejects prebuilt Config assets in production", "unset GRAPHITE_CONFIG_ASSETS_DIR" in build)
check("build.sh rejects Config tool overrides in production", "unset $override" in build)
check("build.sh regenerates Config in a fresh directory", "mktemp -d \"$BUILD_DIR/graphite-config-prod" in build)
check("build.sh validates the generated Config manifest", "verify-config-manifest.py" in build)
check("versioning docs use Config schema version", "Config schema version" in versioning)
check("versioning docs do not claim an official Config version", "official Vanadium Config version" not in versioning)
check("Config-BUILD documents the fail-closed patch", "0004-content-filter-fail-closed-config.patch" in config_build)
check("Config-BUILD records the 159 fail-closed fix", "old fail-open behavior" in config_build and "159 release includes" in config_build)

if failures:
    print(f"{failures} terminology check(s) failed", file=sys.stderr)
    raise SystemExit(1)
print(f"{checks} terminology checks passed")
