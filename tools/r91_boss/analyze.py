#!/usr/bin/env python3
"""Round 91 BOSS: the client scan of tools/r91_boss/capture.sh (the boss design's 4.6).

Reads OUT_DIR/writes-<boot>.txt (the server's every write of demonic lava in the arena,
"[r91bo] W <us> x y z 1|0") and OUT_DIR/scan-<client>-<boot>.txt (what each client's map
held, "[r91bc] N <us> x y z <node>" and "L <us> x y z <light>"), both on the host's
monotonic clock, and prints per boot, per client and per burst of writes (writes less than
1.5 s apart): the cells written, the cells the client saw as lava while the server held them (a
sighting counts only between the cell's write and its vanish, 0.5 s of latency after the
vanish allowed; a later write at the same cell is another burst's), the delay (p50, max)
and the cells it never showed; and the map blocks in which the client saw a light
change during the boot.

    python3 tools/r91_boss/analyze.py OUT_DIR
"""
import re
import sys
from pathlib import Path

LAVA = "grug_nether:demonic_lava"
W = re.compile(r"\[r91bo\] W (\d+) (-?\d+) (-?\d+) (-?\d+) ([01])")
N = re.compile(r"\[r91bc\] N (\d+) (-?\d+) (-?\d+) (-?\d+) (\S+)")
LL = re.compile(r"\[r91bc\] L (\d+) (-?\d+) (-?\d+) (-?\d+) (-?\d+)")


def pct(values, q):
    if not values:
        return 0
    s = sorted(values)
    return s[min(len(s) - 1, int(q * len(s)))]


def main(out):
    out = Path(out)
    for boot in (1, 2):
        wfile = out / f"writes-{boot}.txt"
        if not wfile.exists():
            continue
        writes = [(int(m[1]), (int(m[2]), int(m[3]), int(m[4])), m[5] == "1")
                  for m in W.finditer(wfile.read_text(errors="replace"))]
        appear = [(t, c) for t, c, v in writes if v]
        # each write's vanish: the next vanish event at the same cell
        vanish_at = {}
        pending = {}
        for t, c, v in writes:
            if v:
                pending.setdefault(c, []).append(t)
            else:
                for w in pending.pop(c, []):
                    vanish_at[(w, c)] = t
        bursts, cur, last = [], [], None
        for t, c in appear:
            if last is not None and t - last > 1_500_000:
                bursts.append(cur)
                cur = []
            cur.append((t, c))
            last = t
        if cur:
            bursts.append(cur)
        print(f"boot {boot}: {len(appear)} lava writes in {len(bursts)} bursts, "
              f"{sum(1 for _, _, v in writes if not v)} vanishes")
        for client in ("grugcap1", "grugcap2"):
            sfile = out / f"scan-{client}-{boot}.txt"
            if not sfile.exists():
                continue
            text = sfile.read_text(errors="replace")
            seen, watched = {}, set()
            for m in N.finditer(text):
                watched.add((int(m[2]), int(m[3]), int(m[4])))
                if m[5] == LAVA:
                    seen.setdefault((int(m[2]), int(m[3]), int(m[4])), []).append(int(m[1]))
            blocks = set()
            for m in LL.finditer(text):
                blocks.add((int(m[2]) // 16, int(m[3]) // 16, int(m[4]) // 16))
            print(f"  {client}: light changed in {len(blocks)} map blocks of its sample this boot")
            for i, burst in enumerate(bursts):
                delays, never = [], []
                burst = [(t, c) for t, c in burst if c in watched or c in seen]
                if not burst:
                    continue
                for t, c in burst:
                    end = vanish_at.get((t, c), float("inf")) + 500_000
                    after = [s for s in seen.get(c, []) if t - 50_000 <= s <= end]
                    if after:
                        delays.append((min(after) - t) / 1000)
                    else:
                        never.append(c)
                t0 = (burst[0][0] - appear[0][0]) / 1e6
                print(f"    burst {i + 1} (+{t0:.0f} s, {len(burst)} watched cells): seen {len(delays)}, "
                      f"delay p50 {pct(delays, 0.5):.0f} ms, max {max(delays) if delays else 0:.0f} ms, "
                      f"never {len(never)}" + (f" e.g. {never[:3]}" if never else ""))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
