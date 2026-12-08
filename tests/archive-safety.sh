#!/usr/bin/env bash
# Regression checks for scripts/safe-extract.py.
set -u

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
FAIL=0

python3 - "$TMP" <<'PY'
import io
import pathlib
import sys
import tarfile

root = pathlib.Path(sys.argv[1])

def write(name, members):
    with tarfile.open(root / name, "w:gz") as archive:
        for member, data in members:
            archive.addfile(member, io.BytesIO(data) if data is not None else None)

def file(name, data=b"data"):
    info = tarfile.TarInfo(name)
    info.size = len(data)
    return info, data

def directory(name):
    info = tarfile.TarInfo(name)
    info.type = tarfile.DIRTYPE
    return info, None

def symlink(name, target):
    info = tarfile.TarInfo(name)
    info.type = tarfile.SYMTYPE
    info.linkname = target
    return info, None

def hardlink(name, target):
    info = tarfile.TarInfo(name)
    info.type = tarfile.LNKTYPE
    info.linkname = target
    return info, None

write("valid.tar.gz", [directory("ok"), file("ok/file.txt")])
write("traversal.tar.gz", [file("../escape")])
write("absolute.tar.gz", [file("/tmp/escape")])
write("symlink.tar.gz", [symlink("link", "ok/file.txt")])
write("hardlink.tar.gz", [hardlink("link", "ok/file.txt")])
write("duplicate.tar.gz", [file("same"), file("same", b"other")])
PY

for name in valid.tar.gz traversal.tar.gz absolute.tar.gz symlink.tar.gz hardlink.tar.gz duplicate.tar.gz; do
    dest="$TMP/out-$name"
    mkdir "$dest"
    if [[ $name == valid.tar.gz ]]; then
        if python3 "$ROOT/scripts/safe-extract.py" "$TMP/$name" "$dest" >/dev/null \
           && [[ -f "$dest/ok/file.txt" ]]; then
            printf 'ok: safe archive accepted\n'
        else
            printf 'FAIL: valid archive rejected\n' >&2; FAIL=1
        fi
    else
        if python3 "$ROOT/scripts/safe-extract.py" "$TMP/$name" "$dest" >/dev/null 2>&1; then
            printf 'FAIL: unsafe archive accepted: %s\n' "$name" >&2; FAIL=1
        else
            printf 'ok: unsafe archive rejected: %s\n' "$name"
        fi
    fi
done

if (( FAIL )); then
    exit 1
fi
printf 'archive safety checks passed\n'
