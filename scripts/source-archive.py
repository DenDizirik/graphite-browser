#!/usr/bin/env python3
"""Bind a flattened source archive to the Graphite Git commit it copied."""
from __future__ import annotations

import hashlib
import json
import pathlib
import subprocess
import sys

# Keep SECURITY.md in the Git comparison for existing source archives.
ROOT_FILES = ("README.md", "SECURITY.md", "BUILDING.md", "LICENSE", "NOTICE", "icon.png")
MANAGED_DIRS = (
    "patches", "scripts", "tests", "config", "branding", "docs",
    "LICENSES", "data", ".github",
)
GENERATED = {"SOURCE-IDENTITY.json", "SOURCE-OFFER.txt", "SOURCE-MANIFEST.json"}


def git(repo: pathlib.Path, *args: str) -> str:
    return subprocess.check_output(
        ["git", "-C", str(repo), *args], text=True
    ).strip()


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def managed_path(path: str) -> bool:
    if path in ROOT_FILES:
        return True
    return any(path == d or path.startswith(d + "/") for d in MANAGED_DIRS)


def files_in(stage: pathlib.Path) -> list[str]:
    result = []
    for path in sorted(stage.rglob("*")):
        parts = path.relative_to(stage).parts
        if "__pycache__" in parts or path.suffix == ".pyc":
            continue
        if path.is_file() and not path.is_symlink():
            result.append(path.relative_to(stage).as_posix())
    return result


def archive_files(stage: pathlib.Path) -> set[str]:
    return {
        name for name in files_in(stage)
        if managed_path(name) and name not in GENERATED
    }


def check_commit(repo: pathlib.Path, commit: str) -> None:
    if len(commit) != 40 or any(c not in "0123456789abcdef" for c in commit):
        raise ValueError(f"invalid commit: {commit!r}")
    git(repo, "cat-file", "-e", f"{commit}^{{commit}}")


def manifest(stage: pathlib.Path, repo: pathlib.Path, commit: str) -> None:
    check_commit(repo, commit)
    expected = set(
        git(repo, "ls-tree", "-r", "--name-only", commit, "--", *ROOT_FILES,
            *MANAGED_DIRS).splitlines()
    )
    actual = archive_files(stage)
    missing = sorted(expected - actual)
    extra = sorted(actual - expected)
    if missing:
        raise ValueError(f"source archive is missing tracked files: {missing[:8]}")
    if extra:
        raise ValueError(f"source archive has unmanaged files: {extra[:8]}")
    files = {}
    for name in sorted(expected):
        committed = subprocess.check_output(
            ["git", "-C", str(repo), "show", f"{commit}:{name}"]
        )
        if (stage / name).read_bytes() != committed:
            raise ValueError(f"source archive differs from commit: {name}")
        files[name] = digest(committed)
    data = {
        "repository_commit": commit,
        "managed_paths": list(ROOT_FILES) + list(MANAGED_DIRS),
        "files": files,
    }
    (stage / "SOURCE-MANIFEST.json").write_text(
        json.dumps(data, indent=2, sort_keys=True) + "\n"
    )
    print(f"source manifest: {len(files)} files at {commit}")


def verify_manifest(stage: pathlib.Path) -> dict:
    manifest_path = stage / "SOURCE-MANIFEST.json"
    identity_path = stage / "SOURCE-IDENTITY.json"
    if not manifest_path.is_file() or not identity_path.is_file():
        raise ValueError("source manifest or identity is missing")
    data = json.loads(manifest_path.read_text())
    identity = json.loads(identity_path.read_text())
    if data.get("repository_commit") != identity.get("repository_commit"):
        raise ValueError("source manifest commit differs from SOURCE-IDENTITY")
    listed = data.get("files")
    if not isinstance(listed, dict):
        raise ValueError("source manifest has no file map")
    actual = archive_files(stage)
    if set(listed) != actual:
        raise ValueError("source archive file set differs from its manifest")
    for name, expected in listed.items():
        path = stage / name
        if not path.is_file() or digest(path.read_bytes()) != expected:
            raise ValueError(f"source archive hash mismatch: {name}")
    return data


def verify_git(stage: pathlib.Path, repo: pathlib.Path, commit: str) -> None:
    """Independently compare the archive against Git objects, not its manifest."""
    check_commit(repo, commit)
    expected = set(
        git(repo, "ls-tree", "-r", "--name-only", commit, "--", *ROOT_FILES,
            *MANAGED_DIRS).splitlines()
    )
    actual = archive_files(stage)
    if expected != actual:
        raise ValueError("source archive file set differs from the Git commit")
    for name in sorted(expected):
        committed = subprocess.check_output(
            ["git", "-C", str(repo), "show", f"{commit}:{name}"]
        )
        if (stage / name).read_bytes() != committed:
            raise ValueError(f"source archive differs from Git commit: {name}")


def main() -> int:
    args = sys.argv[1:]
    if len(args) >= 2 and args[0] == "manifest" and len(args) == 4:
        manifest(pathlib.Path(args[1]), pathlib.Path(args[2]), args[3])
        return 0
    if len(args) >= 2 and args[0] == "verify":
        stage = pathlib.Path(args[1])
        data = verify_manifest(stage)
        if len(args) > 2:
            if len(args) != 6 or args[2] != "--repo" or args[4] != "--commit":
                raise ValueError("usage: source-archive.py verify <stage> [--repo <repo> --commit <sha>]")
            verify_git(stage, pathlib.Path(args[3]), args[5])
            print(
                f"source manifest and Git commit verified: {len(data['files'])} "
                f"files at {args[5]}"
            )
        else:
            print(
                f"source manifest verified: {len(data['files'])} files at "
                f"{data['repository_commit']}"
            )
        return 0
    print(
        "usage: source-archive.py manifest <stage> <repo> <commit> | "
        "verify <stage> [--repo <repo> --commit <sha>]",
        file=sys.stderr,
    )
    return 2


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, ValueError, subprocess.CalledProcessError, json.JSONDecodeError) as error:
        print(f"source archive verification failed: {error}", file=sys.stderr)
        raise SystemExit(1)
