#!/usr/bin/env python3
"""Targeted positive/negative tests for scripts/verify-config-manifest.py."""
from __future__ import annotations

import copy
import hashlib
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
VERIFY = ROOT / "scripts/verify-config-manifest.py"
LOCK = ROOT / "config/filter-lists.lock.json"
lock = json.loads(LOCK.read_text(encoding="utf-8"))
lock_sha = hashlib.sha256(LOCK.read_bytes()).hexdigest()
asset_names = sorted({"proto_config.pb2"} | {item["asset"] for item in lock["lists"]})


def digest(path: pathlib.Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def make_fixture(base: pathlib.Path) -> tuple[pathlib.Path, pathlib.Path]:
    base.mkdir(parents=True)
    assets = base / "assets"
    assets.mkdir()
    entries = {}
    for name in asset_names:
        path = assets / name
        path.write_text(name + "\n", encoding="utf-8")
        entries[name] = {"sha256": digest(path), "size": path.stat().st_size}
    manifest = {
        "schema_version": 1,
        "package": "app.vanadium.config",
        "version_code": lock["config_schema_version"],
        "version_name": str(lock["config_schema_version"]),
        "resource_revision": lock["resource_revision"],
        "upstream_vanadium_tag": lock["upstream_vanadium_tag"],
        "upstream_vanadium_commit": lock["upstream_vanadium_commit"],
        "source_lock_sha256": lock_sha,
        "tools": {
            "ruleset_converter": {
                "sha256": "a" * 64,
                "target": "//components/subresource_filter/tools:ruleset_converter",
            },
            "config_generator": {
                "sha256": "b" * 64,
                "source": "//vanadium/android_config/proto/host:proto_config_generator_java",
            },
            "protoc": {"sha256": "c" * 64},
        },
        "assets": entries,
    }
    manifest_path = base / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest_path, assets


def run(manifest: pathlib.Path, assets: pathlib.Path) -> tuple[bool, str]:
    result = subprocess.run(
        [sys.executable, str(VERIFY), str(manifest), "--lock", str(LOCK), "--dir", str(assets)],
        text=True,
        capture_output=True,
    )
    return result.returncode == 0, (result.stdout + result.stderr).strip()


def main() -> int:
    failures = 0
    checks = 0

    def ok(name: str, passed: bool, detail: str = "") -> None:
        nonlocal failures, checks
        checks += 1
        if passed:
            print(f"ok: {name}")
        else:
            failures += 1
            print(f"FAIL: {name}: {detail}", file=sys.stderr)

    with tempfile.TemporaryDirectory(prefix="graphite-config-integrity-") as temporary:
        base = pathlib.Path(temporary)

        valid_manifest, valid_assets = make_fixture(base / "valid")
        passed, detail = run(valid_manifest, valid_assets)
        ok("valid Config manifest and assets accepted", passed, detail)

        cases = [
            ("missing asset in manifest", lambda m, a: m["assets"].pop(asset_names[0]), None),
            ("extra asset in manifest", lambda m, a: m["assets"].__setitem__("unindexed_ruleset_extra", {"sha256": "d" * 64, "size": 1}), None),
            ("wrong resource revision", lambda m, a: m.__setitem__("resource_revision", "wrong"), None),
            ("wrong source lock hash", lambda m, a: m.__setitem__("source_lock_sha256", "0" * 64), None),
            ("wrong schema version", lambda m, a: m.__setitem__("version_code", 1), None),
            ("wrong asset hash", lambda m, a: m["assets"][asset_names[0]].__setitem__("sha256", "0" * 64), None),
            ("wrong asset size", lambda m, a: m["assets"][asset_names[0]].__setitem__("size", 1), None),
            ("missing tool metadata", lambda m, a: m["tools"].pop("protoc"), None),
        ]
        for name, mutate, _ in cases:
            case = base / name.replace(" ", "-")
            shutil.copytree(valid_assets.parent, case)
            manifest_path = case / "manifest.json"
            assets_path = case / "assets"
            manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
            mutate(manifest, assets_path)
            manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
            passed, detail = run(manifest_path, assets_path)
            ok(name + " rejected", not passed, detail or "unexpectedly passed")

        for name, action in (
            ("missing asset file", lambda assets: (assets / asset_names[0]).unlink()),
            ("extra asset file", lambda assets: (assets / "unindexed_ruleset_extra").write_text("extra\n")),
            ("tampered asset file", lambda assets: (assets / asset_names[0]).write_text("tampered\n")),
        ):
            case = base / name.replace(" ", "-")
            shutil.copytree(valid_assets.parent, case)
            manifest_path = case / "manifest.json"
            assets_path = case / "assets"
            action(assets_path)
            passed, detail = run(manifest_path, assets_path)
            ok(name + " rejected", not passed, detail or "unexpectedly passed")

        # No asset directory: manifest-only validation must still accept the
        # fixture and reject a bad tool hash.
        case = base / "manifest-only"
        shutil.copytree(valid_assets.parent, case)
        manifest_path = case / "manifest.json"
        result = subprocess.run(
            [sys.executable, str(VERIFY), str(manifest_path), "--lock", str(LOCK)],
            text=True,
            capture_output=True,
        )
        ok("manifest-only validation accepted", result.returncode == 0,
           (result.stdout + result.stderr).strip())
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        manifest["tools"]["protoc"]["sha256"] = "bad"
        manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        result = subprocess.run(
            [sys.executable, str(VERIFY), str(manifest_path), "--lock", str(LOCK)],
            text=True,
            capture_output=True,
        )
        ok("invalid tool hash rejected", result.returncode != 0,
           (result.stdout + result.stderr).strip() or "unexpectedly passed")

    if failures:
        print(f"{failures} Config integrity check(s) failed", file=sys.stderr)
        return 1
    print(f"{checks} Config integrity checks passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
