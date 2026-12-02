#!/usr/bin/env python3
"""Round 90 lanes COMPACT and PACK: the page for the user. The same world seed's level
in three states at one scale: before COMPACT, after COMPACT's step 2 (the lattice
squeezed) and after PACK (the caverns placed floor by floor), three floors' plan views and
a side view of every floor, the ways' lengths and the caverns' sizes as distributions over
several layouts, and the numbers, from the JSON lines tools/r90_compact/measure.lua and
tools/r90_size/route.lua and check.lua wrote. Self-contained HTML: inline CSS and SVG,
light and dark.

Usage: python3 tools/r90_compact/page.py <out.html> <case> <before.json> <compact.json>
       <pack.json> <before_route.json> <compact_route.json> <pack_route.json>
       <seedcheck.json...>   (the seed check of PACK's code)
"""
import html
import json
import math
import statistics
import sys

out_path, case = sys.argv[1], sys.argv[2]
before = [json.loads(l) for l in open(sys.argv[3])]
step1 = [json.loads(l) for l in open(sys.argv[4])]
after = [json.loads(l) for l in open(sys.argv[5])]
routes = {"before": [json.loads(l) for l in open(sys.argv[6])],
          "step1": [json.loads(l) for l in open(sys.argv[7])],
          "after": [json.loads(l) for l in open(sys.argv[8])]}
seed = []
for p in sys.argv[9:]:
    seed += [json.loads(l) for l in open(p)]
# the costs: before and COMPACT step 2 from their seed checks and route runs (SIZE's and
# COMPACT's data, offline, LuaJIT), PACK's from the seed check given here
EXTRA = []
if seed:
    ok_ = [r for r in seed if not r.get("failed")]
    tb = sorted(r["t_build"] for r in ok_)
    tp = sorted(r["t_proofs"] for r in ok_)
    pl = sorted(r["payload"] for r in ok_)
    EXTRA = [
        ("layouts at their first attempt (seed check)", "-", "20 of 40 (one of 40 none of 8)",
         f"{sum(1 for r in ok_ if r.get('attempt', 0) == 0)} of {len(seed)}"),
        ("layout build, offline (median / worst, s)", "0.2 / 0.4", "3.5 / 49",
         f"{statistics.median(tb):.1f} / {tb[-1]:.1f}"),
        ("proofs at a record's first start, offline (median / worst, s)", "16 / 18", "16 / 64",
         f"{statistics.median(tp):.1f} / {tp[-1]:.1f}"),
        ("payload to the mapgen threads (MB)", "1.0", "1.1 - 1.2", f"{pl[0] / 1e6:.2f} - {pl[-1] / 1e6:.2f}"),
    ]

FILL = {"hall": "var(--hall)", "lava_lake": "var(--lava)", "poison_lake": "var(--poison)",
        "chasm": "var(--chasm)", "statue_gallery": "var(--statue)"}
PX = 0.42  # pixels a node, every plan view


def pick(rows):
    for r in rows:
        if r["case"] == case:
            return r
    return rows[0]


def plan(r, k, box):
    d = r["draw"]
    x1, z1, x2, z2 = box
    w, h = (x2 - x1) * PX, (z2 - z1) * PX
    X = lambda x: (x - x1) * PX
    Z = lambda z: (z - z1) * PX
    by = {s[0]: s for s in d["sites"]}
    o = [f'<svg viewBox="0 0 {w:.0f} {h:.0f}" width="{w:.0f}" height="{h:.0f}" role="img" '
         f'aria-label="floor {k}"><rect class="ground" width="{w:.0f}" height="{h:.0f}"/>']
    for wy in d["ways"]:
        a, b = by[wy[0]], by[wy[1]]
        if wy[2] == "ramp" or (a[1] != k and b[1] != k):
            continue
        cls = "lavaway" if wy[3] else ("way descent" if wy[2] == "descent" else "way")
        if wy[2] == "descent" and a[1] != b[1]:
            # a descent drawn on both its floors
            pass
        mx = (a[2] + b[2]) / 2
        if a[2] == b[2] or a[3] == b[3]:
            o.append(f'<line class="{cls}" x1="{X(a[2]):.1f}" y1="{Z(a[3]):.1f}" x2="{X(b[2]):.1f}" y2="{Z(b[3]):.1f}"/>')
        else:
            horiz = abs(a[2] - b[2]) > abs(a[3] - b[3])
            if horiz:
                pts = [(a[2], a[3]), (mx, a[3]), (mx, b[3]), (b[2], b[3])]
            else:
                mz = (a[3] + b[3]) / 2
                pts = [(a[2], a[3]), (a[2], mz), (b[2], mz), (b[2], b[3])]
            o.append(f'<polyline class="{cls}" fill="none" points="' +
                     " ".join(f"{X(x):.1f},{Z(z):.1f}" for x, z in pts) + '"/>')
    for s in d["sites"]:
        if s[1] != k or not s[7]:
            continue
        n = len(s[7])
        pts = []
        for i, rr in enumerate(s[7]):
            a = i * 2 * math.pi / n
            pts.append(f"{X(s[2] + math.cos(a) * (rr + 0.5)):.1f},{Z(s[3] + math.sin(a) * (rr + 0.5)):.1f}")
        fill = FILL.get(s[5], "var(--cave)")
        o.append(f'<polygon class="cav" fill="{fill}" points="{" ".join(pts)}"><title>{html.escape(s[5])} r {s[4]}</title></polygon>')
    for q in d.get("ramps", []):
        if q[3] <= d["floors"][k - 1] <= q[4] + 1:
            o.append(f'<circle class="rampmark" cx="{X(q[0]):.1f}" cy="{Z(q[1]):.1f}" r="{q[2] * PX:.1f}"/>')
    # a stairwell (COMPACT step 2, PACK): a square at its middle, on both its floors
    for wy in d["ways"]:
        a, b = by[wy[0]], by[wy[1]]
        if wy[2] == "ramp" and wy[4] and k in (a[1], b[1]):
            o.append(f'<rect class="rampmark" x="{X(wy[4][0]) - 5:.1f}" y="{Z(wy[4][1]) - 5:.1f}" width="10" height="10"/>')
    fy = d["floors"][k - 1]
    for q in d["packs"]:
        if abs(q[2] - fy) < 12:
            o.append(f'<circle class="pack" cx="{X(q[0]):.1f}" cy="{Z(q[1]):.1f}" r="2.6"/>')
    for q in d["lurks"]:
        if abs(q[2] - fy) < 12:
            o.append(f'<circle class="worm" cx="{X(q[0]):.1f}" cy="{Z(q[1]):.1f}" r="2"/>')
    for q in d["bosses"]:
        if abs(q[2] - fy) < 12:
            o.append(f'<rect class="boss" x="{X(q[0]) - 3:.1f}" y="{Z(q[1]) - 3:.1f}" width="6" height="6"/>')
    # a scale bar of 50 nodes
    o.append(f'<line class="bar" x1="8" y1="{h - 10:.0f}" x2="{8 + 50 * PX:.1f}" y2="{h - 10:.0f}"/>'
             f'<text class="bartext" x="8" y="{h - 14:.0f}">50 nodes</text>')
    o.append("</svg>")
    return "".join(o)


def side(r, box):
    d = r["draw"]
    x1, x2 = box[0], box[2]
    ys = [s[6] for s in d["sites"]]
    top, bot = max(ys) + 30, min(ys) - 12
    sc = 0.9
    w, h = (x2 - x1) * sc, (top - bot) * sc * 1.6
    o = [f'<svg viewBox="0 0 {w:.0f} {h:.0f}" width="{w:.0f}" height="{h:.0f}" role="img" aria-label="side view">'
         f'<rect class="ground" width="{w:.0f}" height="{h:.0f}"/>']
    for s in d["sites"]:
        if s[5] == "gallery":
            continue
        x = (s[2] - x1) * sc
        y = (top - s[6]) * sc * 1.6
        rx = s[4] * sc
        fill = FILL.get(s[5], "var(--cave)")
        o.append(f'<ellipse class="cav" fill="{fill}" opacity="0.55" cx="{x:.1f}" cy="{y:.1f}" rx="{rx:.1f}" ry="{6 * sc * 1.6:.1f}"/>')
    o.append("</svg>")
    return "".join(o)


def hist(series, lo, hi, step, label):
    """Two distributions side by side per bin (before, after), counts as shares."""
    bins = list(range(lo, hi + step, step))
    W, H, pad = 640, 200, 34
    bw = (W - pad - 8) / (len(bins) - 1)
    shares = []
    for vals in series:
        n = max(1, len(vals))
        c = [0] * (len(bins) - 1)
        for v in vals:
            i = min(len(c) - 1, max(0, int((v - lo) // step)))
            c[i] += 1
        shares.append([x / n for x in c])
    top = max(max(s) for s in shares) or 1
    o = [f'<svg viewBox="0 0 {W} {H + 30}" width="100%" role="img" aria-label="{html.escape(label)}">']
    for t in (0.25, 0.5, 0.75, 1.0):
        y = H - t * (H - 10)
        o.append(f'<line class="grid" x1="{pad}" x2="{W - 8}" y1="{y:.1f}" y2="{y:.1f}"/>'
                 f'<text class="tick" x="{pad - 4}" y="{y + 3:.1f}" text-anchor="end">{t * top * 100:.0f}%</text>')
    for i in range(len(bins) - 1):
        for j, s in enumerate(shares):
            v = s[i]
            if v <= 0:
                continue
            hh = v / top * (H - 10)
            x = pad + i * bw + 2 + j * (bw - 4) / len(shares)
            o.append(f'<rect class="s{j}" x="{x:.1f}" y="{H - hh:.1f}" width="{(bw - 4) / len(shares) - 1:.1f}" '
                     f'height="{hh:.1f}" rx="2"><title>{NAMES[j]}: '
                     f'{bins[i]}-{bins[i + 1]} nodes, {v * 100:.0f}%</title></rect>')
        if i % 2 == 0:
            o.append(f'<text class="tick" x="{pad + i * bw:.1f}" y="{H + 14}">{bins[i]}</text>')
    o.append(f'<line class="axis" x1="{pad}" x2="{W - 8}" y1="{H}" y2="{H}"/>')
    o.append(f'<text class="tick" x="{W - 8}" y="{H + 26}" text-anchor="end">{html.escape(label)}</text></svg>')
    return "".join(o)


def pool(rows, key):
    out = []
    for r in rows:
        if r.get("ways"):
            out += r["ways"][key]
    return out


def sizes(rows, idx):
    out = []
    for r in rows:
        for s in r.get("sizes", []):
            if s[0] != "hall":
                out.append(s[idx])
    return out


def med(v):
    return statistics.median(v) if v else 0


def q(v):
    v = sorted(v)
    return f"{v[len(v) // 4]:.0f} / {statistics.median(v):.0f} / {v[3 * len(v) // 4]:.0f}"


NAMES = ("before", "COMPACT step 2", "PACK")
B, C, A = pick(before), pick(step1), pick(after)
box = []
for r in (B, C, A):
    xs = [s[2] for s in r["draw"]["sites"]]
    zs = [s[3] for s in r["draw"]["sites"]]
    box.append((min(xs) - 40, min(zs) - 40, max(xs) + 40, max(zs) + 40))

DATA = (("before", before), ("step1", step1), ("after", after))
# the floors' own size: the side of a square as large as the hull round a floor's caverns,
# and the share of it the caverns fill (their outlines)


def floor_fill(r):
    out = []
    for k in range(1, len(r["draw"]["floors"]) + 1):
        pts, area = [], 0.0
        for s in r["draw"]["sites"]:
            if s[1] != k or not s[7]:
                continue
            o = s[7]
            n = len(o)
            area += sum(0.5 * o[i] * o[(i + 1) % n] * math.sin(2 * math.pi / n) for i in range(n))
            pts += [(s[2] + math.cos(i * 2 * math.pi / n) * o[i], s[3] + math.sin(i * 2 * math.pi / n) * o[i])
                    for i in range(n)]
        pts = sorted(set(pts))
        if len(pts) < 3:
            continue

        def cr(o_, a, b):
            return (a[0] - o_[0]) * (b[1] - o_[1]) - (a[1] - o_[1]) * (b[0] - o_[0])
        lo, up = [], []
        for q_ in pts:
            while len(lo) >= 2 and cr(lo[-2], lo[-1], q_) <= 0:
                lo.pop()
            lo.append(q_)
        for q_ in reversed(pts):
            while len(up) >= 2 and cr(up[-2], up[-1], q_) <= 0:
                up.pop()
            up.append(q_)
        h = lo[:-1] + up[:-1]
        ha = abs(sum(h[i][0] * h[(i + 1) % len(h)][1] - h[(i + 1) % len(h)][0] * h[i][1] for i in range(len(h)))) / 2
        out.append((ha ** 0.5, area / ha))
    return out
holds = {}
for tag, rows_ in DATA:
    t = {}
    for r in rows_:
        for typ, h in r.get("holds", {}).items():
            c = t.setdefault(typ, {"worms": 0, "pack": 0, "both": 0, "boss": 0, "none": 0})
            for k, v in h.items():
                c[k] += v
    holds[tag] = t


def share_worms(t):
    tot = sum(sum(c.values()) for c in t.values())
    return sum(c["worms"] for c in t.values()) / max(1, tot)


def foot(rs):
    xs = [s[2] for r in rs[:1] for s in r["draw"]["sites"]]
    zs = [s[3] for r in rs[:1] for s in r["draw"]["sites"]]
    return f"{max(xs) - min(xs)} x {max(zs) - min(zs)}"


def col(tag, rs):
    rr = [r for r in routes[tag] if r.get("route")]
    between = pool(rs, "between") if rs and "between" in rs[0]["ways"] else []
    fl = pool(rs, "floor")
    ff = [f for r in rs for f in floor_fill(r)]
    return [q(fl), f"{sum(1 for v in fl if v <= 10) / max(1, len(fl)) * 100:.0f} %",
            f"{max(fl):.0f}",
            q(pool(rs, "descent")), q(pool(rs, "ramp")),
            f"{len(pool(rs, 'ramp')) / len(rs):.0f}",
            f"{(len(pool(rs, 'ramp')) + len(pool(rs, 'descent'))) / len(rs) / (len(rs[0]['draw']['floors']) - 1):.0f}",
            f"{med([f[0] for f in ff]):.0f} / {med([f[1] for f in ff]) * 100:.0f} %",
            (f"{med(between):.0f} / {max(between):.0f}" if between else "-"),
            f"{med([r['route']['len'] for r in rr]):.0f}",
            f"{med([r['route'].get('ways_len', 0) / r['route']['len'] for r in rr]) * 100:.0f} %",
            f"{med([r['route']['caverns'] for r in rr]):.0f}",
            foot(rs), q(sizes(rs, 1)), f"{min(sizes(rs, 1))} / {max(sizes(rs, 1))}",
            f"{med([s[4] / max(1, s[3]) for r in rs for s in r['sizes']]):.2f}",
            f"{share_worms(holds[tag]) * 100:.0f} %",
            f"{max(r['dense']['max'] for r in rs)} / {med([r['dense']['median'] for r in rs]):.0f}",
            f"{max(r['open'] for r in rs)}",
            f"{min(r['calm']['worm'] for r in rs):.1f} / {min(r['calm']['pack'] for r in rs):.1f}"]


LABELS = ["floor ways, rim to rim (quartiles, nodes)", "floor ways of 10 nodes or less (an opening)",
          "floor ways, the longest", "descents, rim to rim", "ramps, walked (both connectors included)",
          "ramps per layout", "links between two floors (ramps and descents per floor pair)",
          "a floor's size: side of its hull's square (nodes) / share the caverns fill (median)",
          "between two fights: way walked (median / worst)",
          "hall to altar: route (median nodes)", "hall to altar: share walked in ways",
          "hall to altar: caverns on the route", "level's footprint, cavern centres (x by z)",
          "cavern radius (quartiles)", "cavern radius, smallest / largest",
          "outline: widest over narrowest radius (median)", "caverns that hold only worms",
          "creatures within 48 nodes of a cavern's centre (most / median)",
          "air within 32 nodes of the largest caverns (most)",
          "nearest creature to the hall's doorways, feet (worm / pack)"]
cols = [col(t, rs) for t, rs in DATA]
rows = [(LABELS[i], cols[0][i], cols[1][i], cols[2][i]) for i in range(len(LABELS))]
rows += [(a_, b_, c_, d_) for a_, b_, c_, d_ in EXTRA]

seed_line = ""
if seed:
    att = [s.get("attempt", 0) for s in seed if "attempt" in s]
    failed = [s for s in seed if s.get("failed")]
    seed_line = (f"<p>PACK's seed check: {len(seed)} layouts (8 world seeds by records 0 to 4), {len(failed)} without a "
                 f"layout; the derived seed each one took (0: the first): " +
                 ", ".join(f"{k}: {att.count(k)} layouts" for k in sorted(set(att))) + ".</p>")

hold_tab = ["<table><tr><th>cavern</th><th>before: worms / pack / both / mini-boss</th>"
            "<th>COMPACT step 2</th><th>PACK</th></tr>"]
for typ in sorted(set(holds["before"]) | set(holds["after"]) | set(holds["step1"])):
    def cell(t):
        c = t.get(typ)
        if not c:
            return "-"
        return f'{c["worms"]} / {c["pack"]} / {c["both"]} / {c["boss"]}' + (f' (empty {c["none"]})' if c["none"] else "")
    hold_tab.append(f"<tr><td>{html.escape(typ)}</td><td>{cell(holds['before'])}</td><td>{cell(holds['step1'])}</td><td>{cell(holds['after'])}</td></tr>")
hold_tab.append("</table>")

num = ["<table><tr><th></th><th>before</th><th>COMPACT step 2</th><th>PACK</th></tr>"]
for a, b, c, d in rows:
    num.append(f"<tr><td>{html.escape(a)}</td><td>{b}</td><td>{c}</td><td>{d}</td></tr>")
num.append("</table>")

STYLE = """
:root { --bg:#f7f5f2; --fg:#1f1d1a; --muted:#5c5750; --card:#ffffff; --line:#d9d4cc;
 --ground:#ece7df; --cave:#8a6a50; --hall:#2f6fb0; --lava:#d2521f; --poison:#4f8f3a; --chasm:#7a6aa8;
 --statue:#a08c3c; --way:#8a8070; --lavaway:#e07a3a; --mark:#111111; --s0:#257de0; --s1:#f47230; --s2:#00b894;
 --pack:#111111; --worm:#c2187a; }
@media (prefers-color-scheme: dark) { :root:not([data-theme="light"]) { color-scheme: dark;
 --bg:#16140f; --fg:#ece7df; --muted:#b3ab9f; --card:#201d18; --line:#3a352d; --ground:#2a2620;
 --cave:#c9a684; --hall:#6fa8e0; --lava:#ff7a45; --poison:#7fc46a; --chasm:#b0a2e0; --statue:#d8c46a;
 --way:#8d8474; --lavaway:#ff9a5a; --mark:#ffffff; --s0:#338ced; --s1:#e76624; --s2:#00a888; --pack:#ffffff; --worm:#ff5fb6; } }
:root[data-theme="dark"] { color-scheme: dark;
 --bg:#16140f; --fg:#ece7df; --muted:#b3ab9f; --card:#201d18; --line:#3a352d; --ground:#2a2620;
 --cave:#c9a684; --hall:#6fa8e0; --lava:#ff7a45; --poison:#7fc46a; --chasm:#b0a2e0; --statue:#d8c46a;
 --way:#8d8474; --lavaway:#ff9a5a; --mark:#ffffff; --s0:#338ced; --s1:#e76624; --s2:#00a888; --pack:#ffffff; --worm:#ff5fb6; }
body { background:var(--bg); color:var(--fg); font:15px/1.5 system-ui, sans-serif; margin:0; padding:0 16px; }
main { max-width:1300px; margin:0 auto; padding-block:24px 48px; }
h1 { font-size:1.6rem; margin:0 0 8px; } h2 { font-size:1.15rem; margin:18px 0 4px; }
.muted { color:var(--muted); } .card { background:var(--card); border:1px solid var(--line); border-radius:10px; padding:16px; margin-top:16px; min-width:0; }
.pair { display:grid; grid-template-columns:repeat(auto-fit, minmax(min(100%, 420px), 1fr)); gap:16px; }
.view { overflow-x:auto; } .view svg { display:block; border-radius:4px; }
table { border-collapse:collapse; width:100%; font-size:0.9rem; } th, td { text-align:left; padding:4px 6px; border-top:1px solid var(--line); }
th { font-weight:500; color:var(--muted); }
.ground { fill:var(--ground); } .way { stroke:var(--way); stroke-width:1.6; } .descent { stroke-dasharray:4 3; }
.lavaway { stroke:var(--lavaway); stroke-width:2.2; fill:none; } .rampmark { fill:none; stroke:var(--fg); stroke-width:1; }
.pack { fill:var(--pack); } .worm { fill:var(--worm); } .boss { fill:var(--worm); stroke:var(--fg); }
.bar { stroke:var(--mark); stroke-width:2; } .bartext, .tick { fill:var(--muted); font-size:10px; }
.grid { stroke:var(--line); stroke-width:1; } .axis { stroke:var(--muted); stroke-width:1; }
.s0 { fill:var(--s0); } .s1 { fill:var(--s2); } .s2 { fill:var(--s1); }
.legend { display:flex; flex-wrap:wrap; gap:6px 16px; font-size:0.85rem; color:var(--muted); margin:8px 0; }
.legend span::before { content:""; display:inline-block; width:10px; height:10px; border-radius:50%; margin-right:5px; vertical-align:-1px; background:var(--c); }
"""

parts = [f"<title>Packed Nether</title><style>{STYLE}</style><main>",
         "<h1>The Nether, packed</h1>",
         '<p class="muted">Round 90 lane PACK (the user\'s ruling 14). COMPACT squeezed the lattice the caverns stood on and '
         'reached floor ways of about 55 nodes; all eight floors shared that lattice, so the caverns over one another held each '
         'other apart. PACK drops the lattice: each floor is grown for itself, a cavern placed beside one already there as close '
         'as the way between them allows (most ways are an opening of a few nodes of rock), the lava\'s course laid first through '
         'every floor, a stairwell at a cavern\'s port where both floors leave room (about 24 a floor pair), the cavern below placed under the one above. '
         f'The same world seed and record ({html.escape(case)}) in three states, at one scale; squares mark the stairwells.</p>',
         '<div class="legend">'
         '<span style="--c:var(--hall)">arrival hall</span><span style="--c:var(--lava)">lava lake</span>'
         '<span style="--c:var(--poison)">poison lake</span><span style="--c:var(--statue)">statue gallery</span>'
         '<span style="--c:var(--chasm)">chasm</span><span style="--c:var(--cave)">worm field, grotto, plain</span>'
         '<span style="--c:var(--pack)">Wickling pack</span><span style="--c:var(--worm)">worm (square: mini-boss)</span>'
         '<span style="--c:var(--way)">way (dashed: descent)</span><span style="--c:var(--lavaway)">lava channel</span>'
         "<span>outlined square or circle: a stairwell or ramp</span></div>"]
for k in (1, 4, 8):
    parts.append(f'<div class="card"><h2>Floor {k}</h2>'
                 + "".join(f'<p class="muted">{NAMES[i]}</p><div class="view">{plan(r_, k, box[i])}</div>'
                           for i, r_ in enumerate((B, C, A))) + "</div>")
parts.append('<div class="card"><h2>Side view: every floor</h2><p class="muted">x across, height up (stretched 1.6 times); '
             'floors stay 36 apart (a cavern is 31 rows tall).</p>'
             + "".join(f'<p class="muted">{NAMES[i]}</p><div class="view">{side(r_, box[i])}</div>'
                       for i, r_ in enumerate((B, C, A))) + "</div>")
parts.append('<div class="card"><h2>The ways\' lengths</h2><p class="muted">Share of the ways in each length band, '
             f'over {len(before)} layouts each. Rim to rim along the way (a dogleg\'s cross leg added); a ramp walked at its '
             'middle radius plus both connectors from the caverns\' rims.</p>'
             '<div class="legend"><span style="--c:var(--s0)">before</span><span style="--c:var(--s2)">COMPACT step 2</span><span style="--c:var(--s1)">PACK</span></div>'
             + hist([pool(before, "floor"), pool(step1, "floor"), pool(after, "floor")], 0, 160, 5, "floor ways, nodes rim to rim")
             + hist([pool(before, "descent"), pool(step1, "descent"), pool(after, "descent")], 20, 160, 10, "descents, nodes rim to rim")
             + hist([pool(before, "ramp"), pool(step1, "ramp"), pool(after, "ramp")], 60, 190, 10, "ramps and stairwells, nodes walked") + "</div>")
parts.append('<div class="card"><h2>The caverns\' sizes and outlines</h2>'
             '<div class="legend"><span style="--c:var(--s0)">before</span><span style="--c:var(--s2)">COMPACT step 2</span><span style="--c:var(--s1)">PACK</span></div>'
             + hist([sizes(before, 1), sizes(step1, 1), sizes(after, 1)], 6, 28, 2, "cavern radius, nodes (the hall left out)")
             + hist([[round(10 * s[4] / max(1, s[3])) for r in rs_ for s in r["sizes"]] for rs_ in (before, step1, after)], 10, 30, 2,
                    "widest over narrowest radius of an outline, times 10")
             + "</div>")
parts.append('<div class="card"><h2>The numbers</h2>' + "".join(num) + seed_line + "</div>")
parts.append('<div class="card"><h2>What each cavern holds</h2><p class="muted">Summed over the layouts above. A poison lake\'s '
             "own guards are Wicklings now (the user's ruling 8); worms of the caverns next to it may still reach in.</p>"
             + "".join(hold_tab) + "</div></main>")
open(out_path, "w").write("".join(parts))
print("wrote", out_path)
