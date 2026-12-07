#!/usr/bin/env bash
# Report Ninja build progress, actions/minute and estimated remaining time.
# State is kept per log file so repeated invocations can compute a rate.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

LOG=${1:-"$WORK_HOME/graphite-build.log"}
[[ -f $LOG ]] || die "build log not found: $LOG"

python3 - "$LOG" <<'PY'
import json
import os
import pathlib
import re
import subprocess
import sys
import time

log = pathlib.Path(sys.argv[1])
text = log.read_text(encoding="utf-8", errors="replace")
matches = re.findall(r"\[(\d+)/(\d+)\]", text)
if not matches:
    print("no Ninja progress line found yet")
    raise SystemExit(0)
done, total = map(int, matches[-1])
remaining = max(0, total - done)

state_path = pathlib.Path(os.environ.get("GRAPHITE_WORK_HOME", ".build-home")) / (
    "progress-" + re.sub(r"[^A-Za-z0-9_.-]", "_", log.name) + ".json"
)
now = time.time()
rate = None
if state_path.exists():
    try:
        state = json.loads(state_path.read_text(encoding="utf-8"))
        prev_done = int(state["done"])
        prev_time = float(state["time"])
        dt = now - prev_time
        if dt >= 5 and done >= prev_done:
            rate = (done - prev_done) / (dt / 60.0)
    except (ValueError, KeyError, json.JSONDecodeError):
        pass
state_path.write_text(json.dumps({"done": done, "time": now}), encoding="utf-8")

def fmt_minutes(value):
    if value is None:
        return "n/a"
    minutes = int(round(value))
    hours, minutes = divmod(minutes, 60)
    if hours:
        return f"{hours}h {minutes:02d}m"
    return f"{minutes}m"

eta = (remaining / rate) if rate and rate > 0 else None
print(f"progress: {done:,}/{total:,} ({100.0 * done / total:.1f}%), remaining {remaining:,}")
print(f"rate: {('%.1f actions/min' % rate) if rate else 'calculating (first sample)'}")
print(f"ETA: {fmt_minutes(eta)}")

mem = subprocess.run(["free", "-h"], text=True, capture_output=True).stdout.splitlines()
for line in mem:
    if line.startswith(("Mem:", "Swap:")):
        print(line)
try:
    events = pathlib.Path("/sys/fs/cgroup/memory.events").read_text(encoding="utf-8")
    oom = [line for line in events.splitlines() if line.startswith("oom")]
    print(" ".join(oom))
except OSError:
    print("oom counters: unavailable")
PY
