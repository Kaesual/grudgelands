#!/usr/bin/env python3
"""Round 91 HALL: the plan-view page of the altar's long hall on real layouts. From
tools/r91_hall/dump.lua's JSON (three layouts: a plan in the hall's own axes, a side
section along its axis, the measures and the light), the numbers of the lane's runs
(numbers.json beside the page, written from the lane's report) and the real-client shots
(beach.png, plateau.png, altar.png beside the page, tools/r91_hall/capture.sh). Self-contained HTML
with inline SVG, the images beside it.

Usage: python3 tools/r91_hall/page.py <dump.json> <out.html> [numbers.json]
"""
import html
import json
import os
import sys

dump = json.load(open(sys.argv[1]))
out = sys.argv[2]
nums = json.load(open(sys.argv[3])) if len(sys.argv) > 3 else {}
H = dump["hall"]
PX = 6  # one node

COLORS = {
    "#": "var(--rock)", "L": "var(--lava)", "l": "var(--lava-dim)", "c": "var(--column)",
    "0": "var(--rim)", "1": "var(--middle)", "2": "var(--crown)", "p": "var(--path)",
    "s": "var(--shelf)", "a": "var(--altar)", "b": "var(--beach)", "o": "var(--other)",
    ".": "var(--air)",
}


def rects(rows, colors, skip="#"):
    out = []
    for j, row in enumerate(rows):
        i = 0
        while i < len(row):
            ch = row[i]
            k = i
            while k < len(row) and row[k] == ch:
                k += 1
            if ch != skip and ch in colors:
                out.append(f'<rect x="{i * PX}" y="{j * PX}" width="{(k - i) * PX}" height="{PX}" '
                           f'fill="{colors[ch]}"/>')
            i = k
    return "".join(out)


def plan_svg(L):
    U0, U1, V0, V1 = L["U0"], L["U1"], L["V0"], L["V1"]
    w, h = (U1 - U0 + 1) * PX, (V1 - V0 + 1) * PX

    def X(u):
        return (u - U0 + 0.5) * PX

    def Y(v):
        return (V1 - v + 0.5) * PX

    parts = [f'<rect width="{w}" height="{h}" fill="var(--rock)"/>', rects(L["plan"], COLORS)]
    # the reach: every other walking cell 34 from every plateau cell (47 from its centre)
    r = (H["REACH"] + H["R"]) * PX
    parts.append(f'<circle cx="{X(0)}" cy="{Y(0)}" r="{r}" class="reach"/>')
    parts.append(f'<text x="{X(0) - r * 0.71 - 4}" y="{Y(0) - r * 0.71 - 6}" class="lab reachlab" '
                 f'text-anchor="end">34 from the plateau</text>')
    # the path's length and the plateau's and pool's radii
    yp = Y(-6.5)
    parts.append(f'<line x1="{X(H["PATH_FROM"]) - PX / 2}" y1="{yp}" x2="{X(-13) - PX / 2}" y2="{yp}" class="dim"/>')
    parts.append(f'<text x="{(X(H["PATH_FROM"]) + X(-13)) / 2}" y="{yp - 5}" class="lab" text-anchor="middle">path 34</text>')
    parts.append(f'<line x1="{X(0)}" y1="{Y(0)}" x2="{X(0)}" y2="{Y(-H["R"])}" class="dim"/>')
    parts.append(f'<text x="{X(0) + 5}" y="{Y(-7)}" class="lab">13</text>')
    parts.append(f'<line x1="{X(0)}" y1="{Y(0)}" x2="{X(-H["POOL"] * 0.707)}" y2="{Y(H["POOL"] * 0.707)}" class="dim"/>')
    parts.append(f'<text x="{X(-9)}" y="{Y(11)}" class="lab" text-anchor="end">pool 21</text>')
    # the altar's cell, the beach's return point, the ways in
    parts.append(f'<circle cx="{X(H["ALTAR_U"])}" cy="{Y(0)}" r="{PX}" class="mark"/>')
    parts.append(f'<text x="{X(H["ALTAR_U"])}" y="{Y(0) - 10}" class="lab" text-anchor="middle">altar</text>')
    parts.append(f'<circle cx="{X(H["RETURN_U"])}" cy="{Y(0)}" r="{PX * 0.8}" class="mark ret"/>')
    parts.append(f'<text x="{X(H["RETURN_U"])}" y="{Y(0) + 18}" class="lab" text-anchor="middle">return</text>')
    # the footprint's length
    yb = Y(V0 + 1.5)
    parts.append(f'<line x1="{X(L["beach_back"]) - PX / 2}" y1="{yb}" x2="{X(H["POOL"]) + PX / 2}" y2="{yb}" class="dim"/>')
    parts.append(f'<text x="{(X(L["beach_back"]) + X(H["POOL"])) / 2}" y="{yb - 5}" class="lab" '
                 f'text-anchor="middle">{L["length"]} nodes, beach to pool wall</text>')
    return (f'<svg viewBox="0 0 {w} {h}" width="{w}" height="{h}" role="img" '
            f'aria-label="Plan of the altar\'s hall, layout {html.escape(L["case"])}">{"".join(parts)}</svg>')


def side_svg(L):
    U0, U1 = L["U0"], L["U1"]
    rows = L["side"]
    w, h = (U1 - U0 + 1) * PX, len(rows) * PX
    Y1 = L["Y1"]
    cy = L["centre"]["y"]

    def X(u):
        return (u - U0 + 0.5) * PX

    def Y(y):
        return (Y1 - y + 0.5) * PX

    colors = {"#": "var(--rock)", "L": "var(--lava)", "s": "var(--shelf)", ".": "var(--air)"}
    parts = [f'<rect width="{w}" height="{h}" fill="var(--rock)"/>', rects(rows, colors)]
    parts.append(f'<line x1="{X(-5)}" y1="{Y(cy + 2) + PX / 2}" x2="{X(-5)}" y2="{Y(cy + 14) - PX / 2}" class="dim"/>')
    parts.append(f'<text x="{X(-5) - 5}" y="{Y(cy + 9)}" class="lab" text-anchor="end">12 rows over the crown</text>')
    parts.append(f'<text x="{X(-30)}" y="{Y(cy - 3) + 18}" class="lab" text-anchor="middle">'
                 f'the path two over the lava</text>')
    return (f'<svg viewBox="0 0 {w} {h + 14}" width="{w}" height="{h + 14}" role="img" '
            f'aria-label="Side section along the hall\'s axis, layout {html.escape(L["case"])}">{"".join(parts)}</svg>')


def fmt(v, nd=1):
    if v is None:
        return "none within 47"
    return f"{v:.{nd}f}" if isinstance(v, float) else str(v)


def panel(L):
    ways = ", ".join(("the lava's channel" if w["lava"] else "a way") + f" ({w['side']}, {w['type'].replace('_', ' ')})"
                     for w in L["ways"])
    lt = L["light"]
    rows = [
        ("Floor", f"{L['floor']} (the last), attempt {L['attempt']}"),
        ("Footprint", f"{L['length']} × {L['width']} nodes (beach {L['beach_width']} wide)"),
        ("Ways in", f"{len(L['ways'])}: {ways}"),
        ("Nearest other walking cell", f"{fmt(L['reach_min'])} from the plateau (at least 34)"),
        ("Creatures' margin", f"{fmt(L['creature_margin'])} past their reach (worm 25, pack 17, mini-boss 21)"),
        ("Plateau, path, shelves", f"{L['plateau']} cells, {L['path']} cells, {L['shelves']}"),
        ("Lava, ways out", f"{L['lava']} surface cells, {L['exits']} beside a way out (all within 12)"),
        ("Light (0 to 14)", f"path {lt['path']['median']} (min {lt['path']['min']}), plateau median "
                            f"{lt['plateau']['median']} (rim up to {lt['plateau']['max']}), crown {lt['crown']['max']}"),
    ]
    dl = "".join(f"<dt>{html.escape(a)}</dt><dd>{html.escape(b)}</dd>" for a, b in rows)
    c = L["centre"]
    return f"""<section class="layout">
<h2>Layout {html.escape(L['case'])} <span class="where">plateau centre {c['x']}, {c['y']}, {c['z']}; axis {L['axis']['x']}, {L['axis']['z']}</span></h2>
<div class="figs"><figure><figcaption>Plan, the hall's own axes (beach left, 1 node = {PX} px)</figcaption><div class="scroll">{plan_svg(L)}</div></figure>
<figure><figcaption>Side section along the axis (v 0)</figcaption><div class="scroll">{side_svg(L)}</div></figure></div>
<dl>{dl}</dl></section>"""


LEGEND = [("var(--beach)", "beach floor"), ("var(--path)", "path"), ("var(--rim)", "rim (0)"),
          ("var(--middle)", "middle ring (+1)"), ("var(--crown)", "crown (+2)"),
          ("var(--shelf)", "shelves, landing"), ("var(--altar)", "altar's cell"), ("var(--lava)", "the hall's lava"),
          ("var(--column)", "the column's spot"), ("var(--lava-dim)", "the beach's pool"),
          ("var(--other)", "another cavern or way")]
legend = "".join(f'<li><span class="sw" style="background:{c}"></span>{html.escape(t)}</li>' for c, t in LEGEND)

shots = ""
for f, cap in (("beach.png", "From the beach's return point along the path"),
               ("plateau.png", "From the crown back along the path to the beach"),
               ("altar.png", "From the crown toward the altar and the landing: the plateau's middle reads light 0")):
    if os.path.exists(os.path.join(os.path.dirname(out) or ".", f)):
        shots += (f'<figure><a href="{f}"><img src="{f}" alt="{html.escape(cap)}" width="640" height="360"></a>'
                  f'<figcaption>{html.escape(cap)}</figcaption></figure>')
shots = f'<section><h2>A real client</h2><div class="shots">{shots}</div></section>' if shots else ""

facts = "".join(f"<li>{html.escape(x)}</li>" for x in nums.get("facts", []))
facts = f'<section><h2>Numbers</h2><ul class="facts">{facts}</ul></section>' if facts else ""

page = f"""<title>Altar's Long Hall</title>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Space+Grotesk:wght@500;700&family=Inter:wght@400;500&display=swap">
<style>
:root {{
  color-scheme: dark;
  --basalt: #141110; --shelfbg: #1e1917; --ash: #b9ada6; --bone: #efe6df; --seam: #3a302b;
  --rock: #241e1b; --air: #3b322d; --lava: #e2531f; --lava-dim: #9c3a18; --column: #ffd27a;
  --rim: #8c7f74; --middle: #b3a597; --crown: #ded2c4; --path: #c9a36b; --shelf: #6f8f8a;
  --altar: #ff3d6e; --beach: #6e5d50; --other: #4f5560;
  --display: "Space Grotesk", "Segoe UI", system-ui, sans-serif;
  --body: "Inter", system-ui, -apple-system, sans-serif;
}}
body {{ background: var(--basalt); color: var(--ash); font: 15px/1.55 var(--body);
  padding-left: max(16px, env(safe-area-inset-left, 0px)); padding-right: max(16px, env(safe-area-inset-right, 0px));
  padding-block: 28px 48px; }}
main {{ max-width: 1440px; margin: 0 auto; display: grid; gap: 28px; }}
h1 {{ font: 700 1.9rem/1.15 var(--display); color: var(--bone); margin: 0; }}
h2 {{ font: 700 1.2rem/1.3 var(--display); color: var(--bone); margin: 0 0 10px; }}
h2 .where {{ font: 400 0.8rem var(--body); color: var(--ash); margin-left: 10px; }}
.lede {{ max-width: 76ch; margin: 0; }}
.layout {{ background: var(--shelfbg); border: 1px solid var(--seam); border-radius: 6px; padding: 16px; }}
.figs {{ display: grid; gap: 14px; }}
figure {{ margin: 0; }}
figcaption {{ font-size: 0.82rem; margin-bottom: 4px; }}
.scroll {{ overflow-x: auto; }}
svg {{ display: block; max-width: none; }}
.lab {{ fill: var(--bone); font: 500 11px var(--body); paint-order: stroke; stroke: #000a; stroke-width: 3px; }}
.reachlab {{ fill: #ffd27a; }}
.reach {{ fill: none; stroke: #ffd27a; stroke-width: 1.5; stroke-dasharray: 6 5; }}
.dim {{ stroke: var(--bone); stroke-width: 1.2; }}
.mark {{ fill: var(--altar); stroke: #000; }}
.mark.ret {{ fill: #9fe0ff; }}
dl {{ display: grid; grid-template-columns: max-content 1fr; gap: 4px 14px; margin: 14px 0 0; font-size: 0.9rem; }}
dt {{ color: var(--bone); }} dd {{ margin: 0; }}
.legend {{ display: flex; flex-wrap: wrap; gap: 6px 16px; list-style: none; padding: 0; margin: 0; font-size: 0.85rem; }}
.sw {{ display: inline-block; width: 12px; height: 12px; border-radius: 2px; margin-right: 6px; vertical-align: -1px; border: 1px solid #0006; }}
.shots {{ display: flex; flex-wrap: wrap; gap: 14px; }}
.shots img {{ max-width: 100%; height: auto; border-radius: 4px; border: 1px solid var(--seam); }}
.facts li {{ margin-bottom: 4px; }}
</style>
<main>
<h1>The altar's long hall</h1>
<p class="lede">Round 91 lane HALL: the boss design's long hall (section 2) in the Nether's generator, on three real
layouts at the shipped size, each on its last floor at the end of the lava's course. Every way in arrives at the
beach; the path, three wide, runs 34 nodes two over the lava to a plateau of radius 13 on three terraces in a pool of 21;
the altar's cell stands on the far rim. No other walking cell lies within 34 of a plateau cell (the dashed circle: 47
from its centre, on the floor and through the floors above), no creature stands in the hall or within its reach of
the plateau or the path. The plan shows what a player meets from above, the section the nodes along the axis.</p>
<ul class="legend">{legend}</ul>
{shots}
{"".join(panel(L) for L in dump["layouts"])}
{facts}
</main>
"""
open(out, "w").write(page)
print(f"wrote {out}")
