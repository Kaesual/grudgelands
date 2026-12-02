#!/usr/bin/env python3
"""Round 90 SIZE part B: the performance runs' numbers (tools/r90_size/perf.sh), per phase:
the server's steps (count, max, over 100 ms) and the emerge wait from the probe's PHASE
lines; the client's frames from its profiler blocks (every 2 s: the frames drawn and the
mean frame update in ms, the map blocks drawn) inside the phase's wall-clock window; the
start's lines (layout, proofs, walk grids, places, heap) of both starts.

Usage: python3 tools/r90_size/perf_parse.py <perf out dir> [--json]
"""
import json
import re
import statistics
import sys

out = sys.argv[1]


def lines(name):
    try:
        return open("%s/%s" % (out, name), errors="replace").read().splitlines()
    except OSError:
        return []


def hms(t):
    h, m, s = (int(x) for x in t.split(":"))
    return h * 3600 + m * 60 + s


phases = {}
for ln in lines("server.log"):
    m = re.search(r"PHASE (\w+) start at (\d+:\d+:\d+)", ln)
    if m:
        phases[m.group(1)] = {"start": hms(m.group(2))}
    m = re.search(r"PHASE (\w+) end at (\d+:\d+:\d+): steps (\d+), mean ([\d.]+) ms, max (\d+) ms, over 100 ms (\d+)(.*)", ln)
    if m:
        p = phases.setdefault(m.group(1), {})
        p.update(end=hms(m.group(2)), steps=int(m.group(3)), step_max=int(m.group(5)),
                 over100=int(m.group(6)), extra=m.group(7).strip(", "))

blocks, cur = [], None
for ln in lines("client.log"):
    m = re.match(r"\d+-\d+-\d+ (\d+:\d+:\d+): INFO\[Main\]: Profiler:", ln)
    if m:
        cur = {"t": hms(m.group(1))}
        blocks.append(cur)
        continue
    if cur is None:
        continue
    m = re.search(r"Game::updateFrame\(\): update frame \[ms\] _+\s+(\d+)x\s+([\d.]+)", ln)
    if m:
        cur["frames"], cur["update_ms"] = int(m.group(1)), float(m.group(2))
    m = re.search(r"MapBlocks drawn \[#\] _+\s+(\d+)x\s+([\d.]+)", ln)
    if m:
        cur["drawn"] = float(m.group(2))

for name, p in phases.items():
    if "start" not in p or "end" not in p:
        continue
    # a block covers the 2 s before its stamp
    inside = [b for b in blocks if "frames" in b and p["start"] + 2 <= b["t"] <= p["end"]]
    if inside:
        fr = [b["frames"] for b in inside]
        up = [b["update_ms"] for b in inside]
        p["client"] = {"windows": len(inside), "fps_min": min(fr) / 2, "fps_median": statistics.median(fr) / 2,
                       "update_ms_mean": statistics.mean(up), "update_ms_max": max(up),
                       "drawn_median": statistics.median([b.get("drawn", 0) for b in inside])}

starts = []
for name in ("server.log", "server2.log"):
    st = {}
    for ln in lines(name):
        m = re.search(r"built (\d+) ms \(proofs ([^)]*)\)", ln)
        if m:
            st["layout_ms"], st["proofs"] = int(m.group(1)), m.group(2)
        m = re.search(r"walk grid of floor (\d+): .* (\d+) ms", ln)
        if m:
            st.setdefault("grids_ms", []).append(int(m.group(2)))
        m = re.search(r"nether: (\d+) places .* read in (\d+) ms", ln)
        if m:
            st["places"], st["places_ms"] = int(m.group(1)), int(m.group(2))
        m = re.search(r"heap after loading (\d+) MiB, after a collection (\d+) MiB", ln)
        if m:
            st["heap_loaded"], st["heap_collected"] = int(m.group(1)), int(m.group(2))
        m = re.search(r"heap at the first step (\d+) MiB", ln)
        if m:
            st["heap_first_step"] = int(m.group(1))
    if "grids_ms" in st:
        st["grids_total_ms"] = sum(st["grids_ms"])
    starts.append(st)

res = {"phases": phases, "starts": starts}
if "--json" in sys.argv:
    print(json.dumps(res))
else:
    for i, st in enumerate(starts):
        print("start %d:" % (i + 1), {k: v for k, v in st.items() if k != "grids_ms"})
    for name, p in phases.items():
        print(name, {k: v for k, v in p.items() if k not in ("start", "end")})
