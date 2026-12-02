#!/usr/bin/env python3
"""Round 90 GEN2: the page for the user's pick of the glowing rock's density. The same
three places (a large cavern, a way's mouth, a stairwell) without and with one torch, in
four states (before: lava the only light; thin, middle, dense), and at the middle density
with the node's light at 4, 6 and 8 (`LIGHT=` of the capture), from the screenshots
tools/r90_gen/glow/capture.sh writes (<place>[_torch]_<state>[_l<light>].png beside the
page) and the numbers in numbers.json (written by hand from the lane's report: the nodes a
layout gets at each density, the dark walking cells at each light, the generation cost). Self-contained HTML, the images beside it.

Usage: python3 tools/r90_gen/glow/page.py <out.html> [numbers.json]
"""
import html
import json
import sys

out = sys.argv[1]
nums = json.load(open(sys.argv[2])) if len(sys.argv) > 2 else {}
STATES = [("off", "Before", "lava only"), ("thin", "Thin", "k 0.5"),
          ("middle", "Middle", "k 1"), ("dense", "Dense", "k 2, picked")]
PLACES = [("cavern", "A large cavern", "seen from its rim across its middle"),
          ("way", "A way's mouth", "from inside the cavern, six nodes back"),
          ("stairwell", "A stairwell", "its entrance from the upper cavern")]

LIGHTS = [("middle", "Light 4", "before the pick"), ("middle_l6", "Light 6", "capture only"),
          ("middle_l8", "Light 8", "picked")]


def table(states, head_extra):
    rows = []
    for key, name, how in PLACES:
        for torch in (False, True):
            cells = []
            for st, label, _ in states:
                f = f"{key}{'_torch' if torch else ''}_{st}.png"
                cells.append(f'<td><a href="{f}"><img src="{f}" alt="{html.escape(name)}, '
                             f'{label.lower()}{", one torch" if torch else ", dark"}" '
                             f'width="320" height="180"></a></td>')
            head = (f'<th scope="row"><span class="place">{html.escape(name)}</span>'
                    f'<span class="how">{html.escape(how)}</span></th>') if not torch else \
                '<th scope="row"><span class="torch">+ one torch</span></th>'
            rows.append(f'<tr class="{"t" if torch else "d"}">{head}{"".join(cells)}</tr>')
    cols = "".join(f'<th scope="col"><span class="st">{l}</span><span class="k">{html.escape(k)}</span>'
                   f'{head_extra(s)}</th>' for s, l, k in states)
    return f'<div class="wrap"><table><thead><tr><th></th>{cols}</tr></thead><tbody>{"".join(rows)}</tbody></table></div>'


def nodes_of(s):
    n = nums.get("nodes", {}).get(s)
    return f"<span class=nodes>{n} nodes</span>" if n else ""


def dark_of(s):
    d = nums.get("dark", {}).get(s)
    return f"<span class=nodes>{d} of walking cells dark</span>" if d else ""


facts = "".join(f"<li>{html.escape(x)}</li>" for x in nums.get("facts", []))

page = f"""<title>Nether Glow Densities</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Space+Grotesk:wght@500;700&family=Inter:wght@400;500&display=swap">
<style>
/* Layout: one wide comparison grid, the four states as columns, the dark shot over the torch shot per place */
:root {{
  color-scheme: dark;
  --basalt: #141110;      /* the page: the Nether's dark, warm-biased */
  --shelf: #1e1917;       /* the grid's ground */
  --ash: #b9ada6;         /* body text */
  --bone: #efe6df;        /* headings */
  --ember: #ff8a3d;       /* the glow, used once per column head */
  --seam: #3a302b;        /* rules */
  --display: "Space Grotesk", "Segoe UI", system-ui, sans-serif;
  --body: "Inter", system-ui, -apple-system, sans-serif;
}}
body {{ background: var(--basalt); color: var(--ash); font: 15px/1.55 var(--body);
  padding-left: max(16px, env(safe-area-inset-left, 0px));
  padding-right: max(16px, env(safe-area-inset-right, 0px)); padding-block: 28px 48px; }}
main {{ max-width: 1440px; margin: 0 auto; display: grid; gap: 24px; }}
h1 {{ font: 700 1.9rem/1.15 var(--display); color: var(--bone); margin: 0; text-wrap: balance; }}
.lede {{ max-width: 68ch; margin: 0; }}
.lede b {{ color: var(--bone); font-weight: 500; }}
.wrap {{ overflow-x: auto; background: var(--shelf); border: 1px solid var(--seam); border-radius: 6px; }}
table {{ border-collapse: collapse; min-width: 1100px; }}
th, td {{ padding: 8px; vertical-align: top; text-align: left; }}
thead th {{ border-bottom: 1px solid var(--seam); padding-block: 12px; }}
.st {{ display: block; font: 700 1.05rem var(--display); color: var(--bone); }}
.k {{ display: block; font-size: .78rem; letter-spacing: .06em; text-transform: uppercase; color: var(--ember); }}
.nodes {{ display: block; font-size: .8rem; font-variant-numeric: tabular-nums; }}
tbody th {{ width: 150px; }}
.place {{ display: block; font: 500 .98rem var(--display); color: var(--bone); }}
.how, .torch {{ display: block; font-size: .8rem; }}
tr.t td, tr.t th {{ border-bottom: 1px solid var(--seam); padding-bottom: 14px; }}
img {{ display: block; width: 320px; max-width: 100%; height: auto; aspect-ratio: 16 / 9;
  background: #000; border-radius: 3px; }}
a:focus-visible {{ outline: 2px solid var(--ember); outline-offset: 2px; }}
ul {{ margin: 0; padding-left: 1.2em; max-width: 80ch; display: grid; gap: 4px; }}
h2 {{ font: 700 1.1rem var(--display); color: var(--bone); margin: 0; }}
</style>
<main>
  <h1>The glowing rock: pick a density</h1>
  <p class="lede">The same three places of seed 12345 in four states. <b>Before</b> the lava was the
  only light; the glowing brimstone (a torch gives 12, the lava 13) lies in walls, roofs and
  floors, a little more beside the ways out and in the stairwells. A glowing node in a floor hurts a
  player 5 % of the pool a second, never a creature. <b>Picked (2026-12-01): dense, light 8</b>; the code ships it.
  Click a picture for full size.</p>
  <h2>Density</h2>
  {table(STATES, nodes_of)}
  <h2>Brightness</h2>
  <p class="lede">The same places at the middle density with the glowing node's light at 4, 6
  and 8. Only the light changes; the nodes stand where they stood.</p>
  {table(LIGHTS, dark_of)}
  {"<h2>Numbers</h2><ul>" + facts + "</ul>" if facts else ""}
</main>
"""
open(out, "w").write(page)
print("wrote", out)
