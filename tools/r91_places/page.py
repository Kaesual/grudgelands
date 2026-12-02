#!/usr/bin/env python3
"""Round 91 PLACES: the plan-view page of the places of interest on real layouts. From
tools/r91_places/dump.lua's JSON (every place of three layouts: its cavern from above on the
rasterizer's nodes, its spots and creatures), the numbers of the lane's runs (numbers.json
beside the page) and the real-client shots (shot_<kind>.png beside the page,
tools/r91_places/capture.sh). Self-contained HTML with inline SVG, the images beside it.

Usage: python3 tools/r91_places/page.py <dump.json> <out.html> [numbers.json]
"""
import html
import json
import os
import sys

dump = json.load(open(sys.argv[1]))
out = sys.argv[2]
nums = json.load(open(sys.argv[3])) if len(sys.argv) > 3 else {}
PX = 7

KINDS = [("geysers", "Sulphur Geysers"), ("counting_house", "Counting House of the Undertithe"),
         ("cathedral", "Gargoyle Cathedral"), ("voices", "Hall of Voices"), ("bone_bridge", "Bone Bridge"),
         ("camp", "Fallen Camp"), ("nest", "Worm Nest"), ("waystone", "Ember Waystone")]
GROUND = {"-": "#3a312c", "0": "#4a3f38", "1": "#5c4f45", "2": "#6e5f53", "3": "#7d6d60", "4": "#8b7a6c",
          "5": "#998878", ",": "#7a6a5e", "g": "#e0702a"}
NODE = {"v": ("#d8b838", "vent stone"), "b": ("#e9dfc8", "bone deck"), "P": ("#2a1a14", "plinth"),
        "S": ("#8a8c94", "statue"), "s": ("#6c6e74", "broken statue"), "d": ("#6a3a22", "ledger desk"),
        "C": ("#8a4a2a", "counter"), "X": ("#c09030", "strongbox"), "T": ("#b07a40", "lectern"),
        "*": ("#f0e050", "sulphur bloom"), "O": ("#a0a0c0", "speaking stone"), "c": ("#5a3a20", "crate"),
        "$": ("#c8a060", "supply pack"), "I": ("#4a2e24", "standing stone"), "|": ("#fff4dc", "bone rail"),
        "+": ("#fffaf0", "bone rib"), "=": ("#7a5a48", "bedroll"), "f": ("#b8b0a8", "banner"),
        "o": ("#e8b040", "coin heap"), "@": ("#3a2a24", "fire ring"), "~": ("#5fb04a", "poison water"),
        "L": ("#e2531f", "lava"), "A": ("#ff3d6e", "altar")}
MARK = {"latchstone": ("#9fe0ff", "Latchstone"), "bankbreaker": ("#ff8a5a", "Bankbreaker"),
        "stillvoice": ("#d6a0ff", "Stillvoice"), "pack": ("#ffd27a", "Wickling pack"),
        "worm": ("#c0ff80", "Suturemaw"), "sac": ("#f0f0b0", "sac"), "refuge": ("#7fd0c0", "refuge"),
        "audit": ("#ff5f5f", "audit spot"), "waystone": ("#ffb060", "waystone's spot"),
        "boss": ("#ff3d6e", "mini-boss's room")}


def color(ch):
    if ch in NODE:
        return NODE[ch][0]
    if ch == "#":
        return "#1b1614"
    if ch == " ":
        return "#05030a"
    return GROUND.get(ch, "#4a3f38")


def svg(pl):
    w, h = pl["w"] * PX, pl["h"] * PX
    parts = [f'<rect width="{w}" height="{h}" fill="#1b1614"/>']
    for j, row in enumerate(pl["rows"]):
        i = 0
        while i < len(row):
            ch = row[i]
            k = i
            while k < len(row) and row[k] == ch:
                k += 1
            if ch != "#":
                parts.append(f'<rect x="{i * PX}" y="{j * PX}" width="{(k - i) * PX}" height="{PX}" fill="{color(ch)}"/>')
            i = k
    for m in pl["marks"]:
        c = MARK.get(m["kind"], ("#fff", m["kind"]))[0]
        x, y = (m["x"] + 0.5) * PX, (m["z"] + 0.5) * PX
        if m["kind"] == "boss":
            parts.append(f'<rect x="{x - 4.5 * PX}" y="{y - 4.5 * PX}" width="{9 * PX}" height="{9 * PX}" '
                         f'fill="none" stroke="{c}" stroke-width="1.5" stroke-dasharray="4 3"/>')
        elif m["kind"] in ("refuge", "audit", "sac"):
            parts.append(f'<circle cx="{x}" cy="{y}" r="{PX * 0.32}" fill="none" stroke="{c}" stroke-width="1.6"/>')
        else:
            parts.append(f'<circle cx="{x}" cy="{y}" r="{PX * 0.55}" fill="{c}" stroke="#000" stroke-width="1"/>')
    return (f'<svg viewBox="0 0 {w} {h}" width="{w}" height="{h}" role="img" '
            f'aria-label="plan of {html.escape(pl["kind"])} {html.escape(pl["form"])}">{"".join(parts)}</svg>')


def card(case, pl):
    facts = [f'floor {pl["floor"]}', f'{pl["site_type"].replace("_", " ")}']
    if pl["rmin"]:
        facts.append(f'narrowest radius {pl["rmin"]}')
    if pl["vents"]:
        facts.append(f'{pl["vents"]} vents' + (f', every {pl["period"]} s' if pl.get("period") else ""))
    if pl["statues"]:
        facts.append(f'{pl["statues"]} statues, {pl["living"]} living')
    who = []
    if pl["fam"]:
        who.append(f'{pl["fam"]} of the families')
    if pl["packs"]:
        who.append(f'{pl["packs"]} pack')
    if pl["worms"]:
        who.append(f'{pl["worms"]} worms')
    if who:
        facts.append(", ".join(who))
    if pl.get("boss"):
        facts.append(f'held by the {pl["boss"].replace("_", " ")}')
    return (f'<figure class="card"><div class="scroll">{svg(pl)}</div><figcaption><b>{html.escape(pl["form"].replace("_", " "))}</b> '
            f'<span class="where">{html.escape(case)} · {html.escape(pl["id"])}</span><br>{html.escape("; ".join(facts))}</figcaption></figure>')


sections = []
for kind, title in KINDS:
    cards = []
    forms = {}
    for L in dump["layouts"]:
        for pl in L["places"]:
            if pl["kind"] == kind:
                forms[pl["form"]] = forms.get(pl["form"], 0) + 1
                cards.append(card(L["case"], pl))
    shot = f"shot_{kind}.png"
    img = ""
    if os.path.exists(os.path.join(os.path.dirname(out) or ".", shot)):
        img = (f'<figure class="shot"><a href="{shot}"><img src="{shot}" alt="{html.escape(title)}, a real client" '
               f'width="640" height="360"></a><figcaption>A real client</figcaption></figure>')
    fl = ", ".join(f"{k.replace('_', ' ')} {v}" for k, v in sorted(forms.items()))
    sections.append(f'<section class="kind"><h2>{html.escape(title)} <span class="where">{len(cards)} on these '
                    f'layouts: {html.escape(fl)}</span></h2>{img}<div class="cards">{"".join(cards)}</div></section>')

# (fix round 1, the user's floor glow: two ordinary caverns with their glowing floor)
caverns = []
for i in (1, 2):
    shot = f"shot_cavern_{i}.png"
    if os.path.exists(os.path.join(os.path.dirname(out) or ".", shot)):
        caverns.append(f'<figure class="shot"><a href="{shot}"><img src="{shot}" alt="An ordinary cavern {i}, a real '
                       f'client" width="640" height="360"></a><figcaption>An ordinary cavern, a real client</figcaption></figure>')
if caverns:
    sections.append('<section class="kind"><h2>Ordinary caverns <span class="where">their glowing floor (fix round 1)'
                    f'</span></h2><div class="cards">{"".join(caverns)}</div></section>')

legend = "".join(f'<li><span class="sw" style="background:{c}"></span>{html.escape(t)}</li>' for c, t in NODE.values())
legend += "".join(f'<li><span class="sw round" style="background:{c}"></span>{html.escape(t)}</li>' for c, t in MARK.values())
legend += ('<li><span class="sw" style="background:#4a3f38"></span>floor (lighter: higher)</li>'
           '<li><span class="sw" style="background:#7a6a5e"></span>a stair</li>'
           '<li><span class="sw" style="background:#e0702a"></span>glowing rock in the floor</li>'
           '<li><span class="sw" style="background:#05030a"></span>open below (the chasm)</li>')
facts = "".join(f"<li>{html.escape(x)}</li>" for x in nums.get("facts", []))
facts = f'<section><h2>Numbers</h2><ul class="facts">{facts}</ul></section>' if facts else ""

page = f"""<title>Places of the Nether</title>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Space+Grotesk:wght@500;700&family=Inter:wght@400;500&display=swap">
<style>
:root {{
  color-scheme: dark;
  --basalt: #141110; --shelfbg: #1e1917; --ash: #b9ada6; --bone: #efe6df; --seam: #3a302b;
  --display: "Space Grotesk", "Segoe UI", system-ui, sans-serif;
  --body: "Inter", system-ui, -apple-system, sans-serif;
}}
body {{ background: var(--basalt); color: var(--ash); font: 15px/1.55 var(--body);
  padding-left: max(16px, env(safe-area-inset-left, 0px)); padding-right: max(16px, env(safe-area-inset-right, 0px));
  padding-block: 28px 48px; }}
main {{ max-width: 1440px; margin: 0 auto; display: grid; gap: 28px; }}
h1 {{ font: 700 1.9rem/1.15 var(--display); color: var(--bone); margin: 0; }}
h2 {{ font: 700 1.2rem/1.3 var(--display); color: var(--bone); margin: 0 0 10px; }}
.where {{ font: 400 0.8rem var(--body); color: var(--ash); margin-left: 8px; }}
.lede {{ max-width: 80ch; margin: 0; }}
.kind {{ background: var(--shelfbg); border: 1px solid var(--seam); border-radius: 6px; padding: 16px; }}
.cards {{ display: flex; flex-wrap: wrap; gap: 14px; align-items: flex-start; }}
.card {{ margin: 0; max-width: 100%; }}
.card figcaption {{ font-size: 0.8rem; max-width: 34ch; }}
.card b {{ color: var(--bone); }}
.scroll {{ overflow-x: auto; max-width: 100%; }}
svg {{ display: block; max-width: none; border-radius: 3px; }}
.shot img {{ max-width: 100%; height: auto; border-radius: 4px; border: 1px solid var(--seam); }}
.shot {{ margin: 0 0 12px; }}
.legend {{ display: flex; flex-wrap: wrap; gap: 6px 16px; list-style: none; padding: 0; margin: 0; font-size: 0.85rem; }}
.sw {{ display: inline-block; width: 12px; height: 12px; border-radius: 2px; margin-right: 6px; vertical-align: -1px; border: 1px solid #0006; }}
.sw.round {{ border-radius: 50%; }}
.facts li {{ margin-bottom: 4px; }}
</style>
<main>
<h1>Places of the Nether</h1>
<p class="lede">Round 91 lane PLACES: the eight kinds of place in the Nether's generator, four a floor, on three
real layouts at the shipped size. Each plan is the place's cavern seen from above on the generator's own nodes
(north up, one node = {PX} px): the floor by its height, the place's nodes, its creatures and spots. A place is laid
out in its cavern's own axes, its head away from the ways where it can be; the forms take turns over a layout.
Since fix round 1 each place has two to four glowing floor nodes beside its key spots, and the ordinary caverns
about one each (several in large ones): the shots are taken from the same camera spots as before.</p>
<ul class="legend">{legend}</ul>
{facts}
{"".join(sections)}
</main>
"""
open(out, "w").write(page)
print(f"wrote {out}")
