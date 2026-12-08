#!/usr/bin/env python3
"""Unit checks for the upstream monitor comparison logic.

These use synthetic data only. They do not replace the live monitor; they pin
down the distinction between full Stable, Early Stable, the local pin and the
actually published Graphite release.
"""

from __future__ import annotations

import datetime as dt
import importlib.util
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SPEC = importlib.util.spec_from_file_location("graphite_history", ROOT / "scripts/history.py")
history = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(history)

UTC = dt.timezone.utc
T0 = dt.datetime(2026, 12, 1, 19, 49, tzinfo=UTC)
T1 = dt.datetime(2026, 12, 2, 19, 16, tzinfo=UTC)
T2 = dt.datetime(2026, 12, 7, 12, 16, tzinfo=UTC)

PIN = {
    "chromium": {"tag": "158.0.8127.107"},
    "vanadium": {"tag": "158.0.8127.107.0"},
}
PUBLIC = {
    "graphite_version": "158.0.8127.107.7",
    "chrome_version": "158.0.8127.107",
    "vanadium_tag": "158.0.8127.107.0",
    "released_utc": "2026-12-07T12:16:37Z",
    "source": "github",
}
LOCAL = {
    "releases": [{
        "graphite_version": "158.0.8127.107.7",
        "chrome_version": "158.0.8127.107",
        "vanadium_tag": "158.0.8127.107.0",
        "released_utc": "2026-12-07T12:16:37Z",
    }]
}


def state(version: str, start: dt.datetime, fraction: float) -> dict:
    return {
        "start": start,
        "fraction": fraction,
        "channel": "stable" if fraction >= 0.99 else "early",
    }


def run(
    chrome_state: dict,
    tags: dict | None = None,
    pin: dict | None = None,
    public: dict | None = None,
) -> dict:
    return history.evaluate_update(
        pin or PIN,
        chrome_state,
        tags or {"158.0.8127.107.0": (T0, "tag")},
        public or PUBLIC,
        LOCAL,
    )


def expect(condition: bool, message: str) -> None:
    if not condition:
        raise SystemExit(f"FAIL: {message}")


def actions(result: dict) -> list[str]:
    return [line for line in result["alerts"] if line.startswith("ACTION:")]


def infos(result: dict) -> list[str]:
    return [line for line in result["alerts"] if line.startswith("INFO:")]


def test_current_state() -> None:
    result = run({
        "158.0.8127.107": state("158.0.8127.107", T0, 0.995),
        "159.0.8154.58": state("159.0.8154.58", T1, 0.0025),
    })
    expect(not actions(result), f"current state should not require action: {result['alerts']}")
    expect(result["latest_stable"] == "158.0.8127.107", "full stable should be .107")
    expect(result["latest_early"] == "159.0.8154.58", "early stable should be 159.0.8154.58")
    expect(result["pin_published"] is True, "pin should be published")
    expect(any("Early Stable" in line for line in infos(result)), "early stable should be informational")


def test_pin_updated_not_published() -> None:
    pin = {
        "chromium": {"tag": "159.0.8154.58"},
        "vanadium": {"tag": "159.0.8154.58.0"},
    }
    tags = {
        "158.0.8127.107.0": (T0, "tag"),
        "159.0.8154.58.0": (T1, "tag"),
    }
    result = run(
        {
            "158.0.8127.107": state("158.0.8127.107", T0, 0.995),
            "159.0.8154.58": state("159.0.8154.58", T1, 0.0025),
        },
        tags=tags,
        pin=pin,
    )
    expect(result["pin_published"] is False, "updated pin must not count as published")
    expect(any("pin updated but release not published" in line for line in actions(result)),
           "pin-not-published case must be an action")


def test_public_behind_full_stable_patch() -> None:
    result = run({
        "158.0.8127.107": state("158.0.8127.107", T0, 0.995),
        "158.0.8127.108": state("158.0.8127.108", T1, 0.995),
    })
    expect(any("behind full Stable 158.0.8127.108" in line for line in actions(result)),
           "public patch lag must be an action")


def test_public_behind_full_stable_major() -> None:
    result = run({
        "158.0.8127.107": state("158.0.8127.107", T0, 0.995),
        "159.0.8154.58": state("159.0.8154.58", T1, 0.995),
    }, pin={
        "chromium": {"tag": "159.0.8154.58"},
        "vanadium": {"tag": "159.0.8154.58.0"},
    }, tags={
        "158.0.8127.107.0": (T0, "tag"),
        "159.0.8154.58.0": (T1, "tag"),
    })
    expect(any("behind full Stable 159.0.8154.58" in line for line in actions(result)),
           "public major lag must be an action")


def test_early_stable_only_is_not_action() -> None:
    result = run({
        "158.0.8127.107": state("158.0.8127.107", T0, 0.995),
        "159.0.8154.58": state("159.0.8154.58", T1, 0.0025),
    })
    expect(not actions(result), f"early stable alone must not require action: {result['alerts']}")
    expect(any("not full Stable" in line for line in infos(result)),
           "early stable must be reported as informational")


def test_vanadium_newer() -> None:
    tags = {
        "158.0.8127.107.0": (T0, "tag"),
        "159.0.8154.58.0": (T1, "tag"),
    }
    result = run(
        {"158.0.8127.107": state("158.0.8127.107", T0, 0.995)},
        tags=tags,
    )
    expect(any("Vanadium 159.0.8154.58.0 is newer" in line for line in actions(result)),
           "new Vanadium tag must be an action")


def test_pin_behind_public_and_stable() -> None:
    pin = {
        "chromium": {"tag": "158.0.8127.92"},
        "vanadium": {"tag": "158.0.8127.92.0"},
    }
    result = run(
        {"158.0.8127.107": state("158.0.8127.107", T0, 0.995)},
        pin=pin,
    )
    expect(any("pin 158.0.8127.92 is older than public Graphite" in line for line in actions(result)),
           "pin behind public must be an action")
    expect(any("pin 158.0.8127.92 is behind full Stable" in line for line in actions(result)),
           "pin behind stable must be an action")


def main() -> int:
    tests = [
        test_current_state,
        test_pin_updated_not_published,
        test_public_behind_full_stable_patch,
        test_public_behind_full_stable_major,
        test_early_stable_only_is_not_action,
        test_vanadium_newer,
        test_pin_behind_public_and_stable,
    ]
    for test in tests:
        test()
        print(f"ok: {test.__name__}")
    print(f"ok: {len(tests)} monitor cases")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except AssertionError as error:
        print(f"FAIL: {error}", file=sys.stderr)
        raise SystemExit(1)
