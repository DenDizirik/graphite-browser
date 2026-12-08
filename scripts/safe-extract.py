#!/usr/bin/env python3
"""Validate a source archive before extracting it.

Rejects absolute/traversal paths, links, device nodes, duplicate entries and
oversized archives. Only regular files and directories are extracted.
"""
from __future__ import annotations

import os
import pathlib
import posixpath
import sys
import tarfile

MAX_TOTAL_SIZE = 2 * 1024 * 1024 * 1024


def validate(archive: tarfile.TarFile) -> list[tarfile.TarInfo]:
    members: list[tarfile.TarInfo] = []
    names: set[str] = set()
    total = 0
    for member in archive:
        name = member.name
        if not name or "\x00" in name or "\n" in name:
            raise ValueError(f"invalid archive member name: {name!r}")
        if name.startswith("/"):
            raise ValueError(f"absolute archive path: {name}")
        normalized = posixpath.normpath(name)
        if normalized == ".." or normalized.startswith("../"):
            raise ValueError(f"archive path escapes destination: {name}")
        if name in names:
            raise ValueError(f"duplicate archive member: {name}")
        names.add(name)
        if not (member.isfile() or member.isdir()):
            kind = (
                "symlink" if member.issym() else
                "hardlink" if member.islnk() else
                "device" if member.isdev() else "special"
            )
            raise ValueError(f"{kind} archive member is not allowed: {name}")
        total += member.size
        if member.size < 0 or total > MAX_TOTAL_SIZE:
            raise ValueError("archive exceeds the extraction size limit")
        members.append(member)
    return members


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: safe-extract.py <archive> <destination>", file=sys.stderr)
        return 2
    archive_path = pathlib.Path(sys.argv[1])
    destination = pathlib.Path(sys.argv[2])
    if not archive_path.is_file():
        raise ValueError(f"archive missing: {archive_path}")
    destination.mkdir(parents=True, exist_ok=True)
    if any(destination.iterdir()):
        raise ValueError(f"destination is not empty: {destination}")
    with tarfile.open(archive_path, "r:*") as archive:
        members = validate(archive)
        archive.extractall(destination, members=members, filter="data")
    print(f"safe extraction: {len(members)} members -> {destination}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, ValueError, tarfile.TarError) as error:
        print(f"unsafe archive: {error}", file=sys.stderr)
        raise SystemExit(1)
