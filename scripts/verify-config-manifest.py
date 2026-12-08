#!/usr/bin/env python3
"""Validate a self-compiled Graphite Config manifest against the fixed lock.

This is a provenance check, not a replacement for compiling the assets or for
runtime verification. It deliberately fails closed on missing, extra or stale
assets.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import pathlib
import re
import sys

HEX64 = re.compile(r"^[0-9a-f]{64}$")


def fail(message: str) -> None:
    raise SystemExit(message)


def sha256(path: pathlib.Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check_manifest(manifest_path: pathlib.Path, lock_path: pathlib.Path,
                   asset_dir: pathlib.Path | None) -> None:
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    lock = json.loads(lock_path.read_text(encoding="utf-8"))

    if manifest.get("schema_version") != 1:
        fail("Config manifest schema_version is not 1")
    if manifest.get("package") != "app.vanadium.config":
        fail("Config manifest package is not app.vanadium.config")
    if manifest.get("resource_revision") != lock.get("resource_revision"):
        fail("Config manifest resource revision differs from the fixed lock")
    if manifest.get("version_code") != lock.get("config_schema_version"):
        fail("Config manifest schema version differs from the fixed lock")
    if str(manifest.get("version_name")) != str(manifest.get("version_code")):
        fail("Config manifest version_name does not match version_code")
    if manifest.get("upstream_vanadium_tag") != lock.get("upstream_vanadium_tag"):
        fail("Config manifest Vanadium tag differs from the fixed lock")
    if manifest.get("upstream_vanadium_commit") != lock.get("upstream_vanadium_commit"):
        fail("Config manifest Vanadium commit differs from the fixed lock")
    if manifest.get("source_lock_sha256") != sha256(lock_path):
        fail("Config manifest source_lock_sha256 differs from the fixed lock")

    tools = manifest.get("tools") or {}
    for name in ("ruleset_converter", "config_generator", "protoc"):
        tool = tools.get(name)
        if not isinstance(tool, dict):
            fail(f"Config manifest is missing tool metadata: {name}")
        if not HEX64.fullmatch(str(tool.get("sha256", ""))):
            fail(f"Config manifest tool sha256 is invalid: {name}")
    if not (tools.get("ruleset_converter") or {}).get("target"):
        fail("Config manifest ruleset_converter target is missing")
    if not (tools.get("config_generator") or {}).get("source"):
        fail("Config manifest config_generator source is missing")

    expected = {"proto_config.pb2"} | {
        item["asset"] for item in lock.get("lists", [])
    }
    assets = manifest.get("assets")
    if not isinstance(assets, dict):
        fail("Config manifest assets are missing")
    if len(assets) != 22 or len(expected) != 22:
        fail(f"Config manifest must contain exactly 22 assets, found {len(assets)}")
    if set(assets) != expected:
        missing = sorted(expected - set(assets))
        extra = sorted(set(assets) - expected)
        fail(f"Config manifest asset set differs from the lock; missing={missing} extra={extra}")

    for name, meta in assets.items():
        if not isinstance(meta, dict):
            fail(f"Config manifest asset metadata is invalid: {name}")
        if not HEX64.fullmatch(str(meta.get("sha256", ""))):
            fail(f"Config manifest asset sha256 is invalid: {name}")
        size = meta.get("size")
        if not isinstance(size, int) or size <= 0:
            fail(f"Config manifest asset size is invalid: {name}")

    if asset_dir is not None:
        actual = {
            path.name
            for path in asset_dir.iterdir()
            if path.is_file()
            and (path.name == "proto_config.pb2" or path.name.startswith("unindexed_ruleset"))
        }
        if actual != expected:
            missing = sorted(expected - actual)
            extra = sorted(actual - expected)
            fail(f"Config asset directory differs from the lock; missing={missing} extra={extra}")
        for name, meta in assets.items():
            path = asset_dir / name
            if sha256(path) != meta["sha256"]:
                fail(f"Config asset hash differs from the manifest: {name}")
            if path.stat().st_size != meta["size"]:
                fail(f"Config asset size differs from the manifest: {name}")

    print(
        f"Config manifest verified: {len(assets)} assets, "
        f"schema {manifest['version_code']}, revision {manifest['resource_revision']}"
    )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("manifest", type=pathlib.Path)
    parser.add_argument("--lock", type=pathlib.Path, required=True)
    parser.add_argument("--dir", type=pathlib.Path)
    args = parser.parse_args()
    check_manifest(args.manifest, args.lock, args.dir)


if __name__ == "__main__":
    main()
