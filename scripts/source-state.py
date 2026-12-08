#!/usr/bin/env python3
"""Bind a prepared checkout to its pin, patch series and patched subprojects."""

import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile


def git(repo, *args, env=None):
    return subprocess.check_output(
        ["git", "-C", str(repo), *args], env=env, text=True
    ).strip()


def downstream_patches(root):
    directory = root / "patches"
    names = [
        line.strip()
        for line in (directory / "series").read_text().splitlines()
        if line.strip() and not line.lstrip().startswith("#")
    ]
    sums = {}
    for line in (directory / "SHA256SUMS").read_text().splitlines():
        digest, name = line.split()
        sums[name] = digest
    if len(names) != len(sums) or set(names) != set(sums):
        raise ValueError("Graphite series and SHA256SUMS must list the same patches")
    for name in names:
        if Path(name).name != name or not name.endswith(".patch"):
            raise ValueError(f"invalid Graphite patch name: {name}")
        if hashlib.sha256((directory / name).read_bytes()).hexdigest() != sums[name]:
            raise ValueError(f"Graphite patch checksum mismatch: {name}")
    return [directory / name for name in names]


def tree_matches_patches(repo, base, patches):
    if not patches:
        return git(repo, "rev-parse", "HEAD") == base
    with tempfile.TemporaryDirectory(prefix="graphite-index-") as directory:
        scratch = Path(directory)
        objects = scratch / "objects"
        objects.mkdir()
        env = dict(
            os.environ,
            GIT_INDEX_FILE=str(scratch / "index"),
            GIT_OBJECT_DIRECTORY=str(objects),
            GIT_ALTERNATE_OBJECT_DIRECTORIES=git(
                repo, "rev-parse", "--path-format=absolute", "--git-path", "objects"
            ),
        )
        git(repo, "read-tree", base, env=env)
        git(repo, "apply", "--cached", "--whitespace=nowarn", *map(str, patches), env=env)
        expected = git(repo, "write-tree", env=env)
    return git(repo, "rev-parse", "HEAD^{tree}") == expected


def patched_subprojects(vanadium, chromium):
    directory = vanadium / "subprojects_patches"
    groups = {}
    for patch in sorted(directory.rglob("*.patch")):
        groups.setdefault(patch.parent.relative_to(directory), []).append(patch)
    result = {}
    for relative, patches in groups.items():
        repo = chromium / relative
        entry = git(chromium, "ls-tree", "HEAD", "--", str(relative))
        if not entry.startswith("160000 commit "):
            raise ValueError(f"missing Chromium gitlink for {relative}")
        base = entry.split()[2]
        head = git(repo, "rev-parse", "HEAD")
        # No upstream hook may report success with a partial patch series.
        if (
            git(repo, "status", "--porcelain", "--untracked-files=no")
            or git(repo, "rev-parse", f"HEAD~{len(patches)}") != base
            or not tree_matches_patches(repo, base, patches)
        ):
            raise ValueError(f"{relative} does not match the complete Vanadium patch series")
        result[str(relative)] = head
    return result


def read(path):
    return json.loads(path.read_text())


def write(path, data):
    temporary = path.with_suffix(".tmp")
    temporary.write_text(json.dumps(data, indent=2) + "\n")
    temporary.replace(path)


def changed_paths(repo, before, after):
    names = subprocess.check_output(
        ["git", "-C", str(repo), "diff", "--no-renames", "--name-only", "-z", before, after]
    )
    return [os.fsdecode(name) for name in names.split(b"\0") if name]


def patch_timestamps(chromium, state, action):
    ready = read(state / "sources.json")
    snapshot = state / "patch-mtimes.json"
    previous = ready["patched_head"]
    if action == "save-mtimes":
        paths = changed_paths(chromium, ready["chromium_base"], previous)
        write(
            snapshot,
            {
                name: (chromium / name).stat().st_mtime_ns
                for name in paths
                if not (chromium / name).is_symlink() and (chromium / name).is_file()
            },
        )
    elif snapshot.exists():
        changed = set(changed_paths(chromium, previous, "HEAD"))
        for name, mtime in read(snapshot).items():
            path = chromium / name
            if name not in changed and not path.is_symlink() and path.is_file():
                # Git proved the complete patched blob and mode are unchanged.
                os.utime(path, ns=(path.stat().st_atime_ns, mtime), follow_symlinks=False)


def main(root, build, action):
    vanadium = build / "vanadium"
    chromium = vanadium / "src"
    state = build / "state"
    ready = state / "sources.json"
    patches = state / "patches.json"
    if action in {"save-mtimes", "restore-mtimes"}:
        patch_timestamps(chromium, state, action)
        return
    if action == "check-subprojects":
        patched_subprojects(vanadium, chromium)
        return
    if action in {"previous", "verify"}:
        recorded = read(ready)
        if recorded["patched_head"] != git(chromium, "rev-parse", "HEAD"):
            raise ValueError("Chromium HEAD does not match the prepared source state")
        for relative, head in recorded["subprojects"].items():
            repo = chromium / relative
            if git(repo, "rev-parse", "HEAD") != head or git(
                repo, "status", "--porcelain", "--untracked-files=no"
            ):
                raise ValueError(f"{relative} differs from its prepared state")
        if action == "previous":
            return

    pin = read(root / "config/upstream.json")
    series = downstream_patches(root)
    identity = {name: pin[name] for name in ("chromium", "vanadium", "authenticity")}
    identity["graphite"] = [
        (patch.name, hashlib.sha256(patch.read_bytes()).hexdigest()) for patch in series
    ]
    key = hashlib.sha256(json.dumps(identity, sort_keys=True).encode()).hexdigest()
    if action == "key":
        print(key)
        return
    if action == "verify" and recorded["source_key"] != key:
        raise ValueError("prepared sources differ from the pin or Graphite series")
    if action == "verify":
        if (state / "pending-source-key").exists():
            raise ValueError("source update is incomplete; rerun fetch-upstream.sh")
        if read(patches) != {"patched_head": recorded["patched_head"], "layer": "graphite"}:
            raise ValueError("patch state differs from the prepared source state")
        all_patches = sorted((vanadium / "patches").glob("*.patch")) + series
        if not tree_matches_patches(chromium, pin["chromium"]["commit"], all_patches):
            raise ValueError("prepared Chromium tree differs from the pinned patch series")
        if git(
            chromium,
            "status",
            "--porcelain",
            "--untracked-files=no",
            "--ignore-submodules=all",
        ):
            raise ValueError("prepared Chromium tree has uncommitted changes")
        return
    if action not in {"adopt", "record"}:
        raise ValueError(f"unknown source-state action: {action}")
    head = git(chromium, "rev-parse", "HEAD")
    if read(patches) != {"patched_head": head, "layer": "graphite"}:
        raise ValueError("patch state does not match the Graphite checkout")
    if action == "adopt":
        base = pin["chromium"]["commit"]
        all_patches = sorted((vanadium / "patches").glob("*.patch")) + series
        try:
            git(chromium, "merge-base", "--is-ancestor", base, "HEAD")
        except subprocess.CalledProcessError:
            raise ValueError("pinned Chromium commit is not an ancestor of HEAD") from None
        if not tree_matches_patches(chromium, base, all_patches):
            raise ValueError("existing Chromium tree differs from the pinned patch series")
    write(
        ready,
        {
            "source_key": key,
            "chromium_base": pin["chromium"]["commit"],
            "patched_head": head,
            "subprojects": patched_subprojects(vanadium, chromium),
        },
    )


if __name__ == "__main__":
    try:
        main(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3])
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        sys.exit(f"source state: {error}")
