#!/usr/bin/env bash
# Lightweight repository checks. These run without a Chromium checkout and are
# not a substitute for the build, release or runtime verification.

source "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib.sh"

FAIL=0
ok() { printf 'ok: %s\n' "$*"; }
fail() { printf 'FAIL: %s\n' "$*" >&2; FAIL=1; }

for script in "$ROOT"/scripts/*.sh "$ROOT"/tests/*.sh; do
    if bash -n "$script"; then
        ok "shell syntax $(basename "$script")"
    else
        fail "shell syntax $(basename "$script")"
    fi
done

for script in "$ROOT"/scripts/*.py; do
    if python3 -m py_compile "$script" 2>/dev/null; then
        ok "python syntax $(basename "$script")"
    else
        fail "python syntax $(basename "$script")"
    fi
done
find "$ROOT/scripts" "$ROOT/tests" -type d -name __pycache__ -prune -exec rm -rf {} +

for json in "$ROOT"/config/*.json "$ROOT"/data/*.json; do
    if python3 -m json.tool "$json" >/dev/null; then
        ok "JSON $(basename "$json")"
    else
        fail "JSON $(basename "$json")"
    fi
done

if python3 "$ROOT/tests/monitor-checks.py"; then
    ok "monitor comparison cases"
else
    fail "monitor comparison cases"
fi

if python3 "$ROOT/tests/config-integrity-checks.py"; then
    ok "Config manifest integrity cases"
else
    fail "Config manifest integrity cases"
fi

if python3 "$ROOT/tests/terminology-checks.py"; then
    ok "terminology and Config failure-path cases"
else
    fail "terminology and Config failure-path cases"
fi

if bash "$ROOT/tests/reproducibility-checks.sh"; then
    ok "build reproducibility checker cases"
else
    fail "build reproducibility checker cases"
fi

python3 - "$ROOT" <<'PY' || FAIL=1
import hashlib
import json
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
patch_dir = root / "patches"
names = [
    line.strip()
    for line in (patch_dir / "series").read_text(encoding="utf-8").splitlines()
    if line.strip() and not line.lstrip().startswith("#")
]
sums = {}
for line in (patch_dir / "SHA256SUMS").read_text(encoding="utf-8").splitlines():
    digest, name = line.split()
    sums[name] = digest
problems = []
if len(names) != len(set(names)):
    problems.append("series lists a patch more than once")
if set(names) != set(sums):
    problems.append("series and SHA256SUMS list different patches")
actual = {path.name for path in patch_dir.glob("*.patch")}
if actual != set(names):
    problems.append("patches/ contains files that are not in the series")
for name in names:
    if pathlib.Path(name).name != name or not name.endswith(".patch"):
        problems.append(f"invalid patch name: {name}")
        continue
    if hashlib.sha256((patch_dir / name).read_bytes()).hexdigest() != sums.get(name):
        problems.append(f"patch checksum mismatch: {name}")

config = json.loads((root / "config/upstream.json").read_text(encoding="utf-8"))
project = config.get("project", {})
browser_package = project.get("browser_package", "")
webview_package = project.get("webview_package", "")
test_package = project.get("test_package", "")
package_re = re.compile(r"^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$")
if not package_re.fullmatch(browser_package):
    problems.append("project.browser_package is not a valid Android application ID")
if webview_package != f"{browser_package}.webview":
    problems.append("project.webview_package is not the browser package plus .webview")
if test_package != f"{browser_package}.test":
    problems.append("project.test_package is not the browser package plus .test")
cert = project.get("production_signing_cert_sha256", "")
if not re.fullmatch(r"[0-9a-f]{64}", cert):
    problems.append("production signing certificate pin is not a lowercase SHA-256")
config_apk = config.get("vanadium_config", {})
for key in ("sha256", "cert_sha256", "source_lists_sha256"):
    if not re.fullmatch(r"[0-9a-f]{64}", config_apk.get(key, "")):
        problems.append(f"Vanadium Config {key} is not a lowercase SHA-256")
if not isinstance(config_apk.get("version_code"), int):
    problems.append("Vanadium Config version_code is missing")
if not isinstance(config_apk.get("source_lists_count"), int):
    problems.append("Vanadium Config source_lists_count is missing")
if not config_apk.get("source_revision"):
    problems.append("Vanadium Config source_revision is missing")

graphite_config = config.get("graphite_config", {})
if not isinstance(graphite_config.get("config_schema_version"), int):
    problems.append("Graphite Config schema version is missing")
if not re.fullmatch(r"[0-9a-f]{64}", graphite_config.get("source_lock_sha256", "")):
    problems.append("Graphite Config source lock hash is missing")
if graphite_config.get("assets_count") != 22:
    problems.append("Graphite Config assets_count is not 22")
if not (root / "config/filter-lists.sources.json").is_file():
    problems.append("missing config/filter-lists.sources.json")
lock_path = root / "config/filter-lists.lock.json"
if not lock_path.is_file():
    problems.append("missing config/filter-lists.lock.json")
else:
    lock = json.loads(lock_path.read_text(encoding="utf-8"))
    if len(lock.get("lists", [])) != 21:
        problems.append("filter-list lock does not contain 21 lists")
    for item in lock.get("lists", []):
        path = root / item.get("file", "")
        if not path.is_file():
            problems.append(f"missing fixed filter list: {item.get('file')}")
            continue
        data = path.read_bytes()
        if hashlib.sha256(data).hexdigest() != item.get("sha256"):
            problems.append(f"fixed filter list hash mismatch: {item.get('file')}")
        if len(data) != item.get("size"):
            problems.append(f"fixed filter list size mismatch: {item.get('file')}")

for required in (
    "README.md",
    "BUILDING.md",
    "config/filter-lists.lock.json",
    "config/filter-lists.sources.json",
    "scripts/build-config.sh",
    "scripts/update-filter-lists.sh",
    "scripts/verify-config-reproducibility.sh",
    "scripts/verify-published-release.sh",
    "tests/published-release-checks.sh",
    "docs/CONFIG-BUILD.md",
    "docs/ARCHITECTURE.md",
    "docs/HARDENING.md",
    "docs/VERIFICATION.md",
    "docs/DEPENDENCIES.md",
    "docs/COMPONENTS.md",
    "docs/FINGERPRINTING.md",
    "docs/SIGNING.md",
    "docs/UPDATES.md",
    "docs/REPRODUCIBILITY.md",
    "docs/BUILD-WINDOWS.md",
    "docs/testing/PRODUCTION-RUNTIME.md",
    "LICENSES/THIRD_PARTY-NOTICES.md",
    "LICENSES/FILTER-LISTS.md",
    "LICENSES/ARTWORK.md",
):
    if not (root / required).is_file():
        problems.append(f"missing required file: {required}")

stale = re.compile(r"GraphiteConfig|\bErbium\b")
for path in list((root / "docs").glob("*.md")) + list((root / "scripts").glob("*.sh")):
    if path.name == "AUDIT-REMEDIATION.md":
        continue
    if stale.search(path.read_text(encoding="utf-8")):
        problems.append(f"stale name in {path.relative_to(root)}")

if problems:
    for problem in problems:
        print(f"FAIL: {problem}", file=sys.stderr)
    raise SystemExit(1)
print(f"ok: {len(names)} Graphite patches, checksums and provenance pins")
PY

# The README must not claim a newer public release than the recorded data.
python3 - "$ROOT" <<'PY' || FAIL=1
import json
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
readme = (root / "README.md").read_text(encoding="utf-8")
releases = json.loads((root / "data/graphite-releases.json").read_text(encoding="utf-8"))["releases"]
public = [release["graphite_version"] for release in releases]
if public and not any(version in readme for version in public):
    raise SystemExit("README does not mention a recorded Graphite release")
print("ok: README references a recorded release")
PY

if bash "$ROOT/tests/archive-safety.sh"; then
    ok "archive structure safety"
else
    fail "archive structure safety"
fi

if (( FAIL )); then
    die "repository checks failed"
fi
info "repository checks passed"
