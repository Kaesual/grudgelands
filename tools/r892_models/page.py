#!/usr/bin/env python3
"""Round 89.2 MODELS: the screenshots' index page for the user.

Reads a capture's output folder (capture.sh MODE=proof: the shots, probe.txt)
and, if present, the load proof's folder, and writes one standalone page
(every picture embedded as a cropped JPEG, no external resource) beside them.

Usage: python3 tools/r892_models/page.py PROOF_DIR [LOAD_DIR] [OUT_HTML]
"""
import base64
from html import escape
from io import BytesIO
from pathlib import Path
import re
import sys

from PIL import Image

NAMES = {
    "flintback": ("Flintback", "Seam Mantle", "The Stilled Seam"),
    "auditor_nemm": ("Auditor Nemm", "Ledger Clerk", "The Second Shift"),
    "duewarden": ("Duewarden", "Walking Die", "The Last Mint"),
}
CLIP_TITLES = {
    "walk": "Walk", "attack": "Attack (the punch clip)", "die": "Death",
    "stamp": "Stamp (rockfall)", "curl": "Curl (the roll's wind-up)", "roll": "Roll",
    "dazed": "Dazed", "marked_spot": "Marked spot", "shift_change": "Shift change",
    "wage_brand": "Wage brand", "die_strike": "Die strike", "press_call": "Press call",
    "dues": "Dues",
}


def picture(path, box=(260, 40, 1340, 860), width=720):
    image = Image.open(path).convert("RGB")
    if box:
        image = image.crop(box)
    image = image.resize((width, round(width * image.height / image.width)), Image.LANCZOS)
    buffer = BytesIO()
    image.save(buffer, "JPEG", quality=84, optimize=True)
    return "data:image/jpeg;base64," + base64.b64encode(buffer.getvalue()).decode("ascii")


def figure(path, caption, **kw):
    note = path.with_suffix(".note")
    if note.is_file():
        caption += " · " + escape(note.read_text().strip())
    if not path.is_file():
        return f'<figure class="missing"><div>missing: {escape(path.name)}</div><figcaption>{caption}</figcaption></figure>'
    return (f'<figure><img src="{picture(path, **kw)}" alt="{escape(re.sub("<[^>]+>", "", caption), quote=True)}" '
            f'loading="lazy"><figcaption>{caption}</figcaption></figure>')


def read_probe(folder):
    text = (folder / "probe.txt").read_text(errors="replace") if (folder / "probe.txt").is_file() else ""
    body, clips = {}, {}
    for line in text.splitlines():
        m = re.search(r"BODY (\w+) (.*)$", line)
        if m:
            body.setdefault(m.group(1), []).append(m.group(2))
        m = re.search(r"CLIP (\w+) (\w+) (\d) frame (\d+) at ([\d.]+) s of ([\d.]+) s \((\d+) fps\)", line)
        if m:
            clips[(m.group(1), m.group(2), int(m.group(3)))] = m.groups()[3:]
    result = re.findall(r"RESULT .*", text)
    return body, clips, result


def boss_section(folder, boss, body, clips):
    title, name, room = NAMES[boss]
    rows = []
    views = "".join(figure(folder / f"{boss}_{v}.png", f"{label}")
                    for v, label in (("front", "Front"), ("quarter", "Three-quarter"), ("side", "Side")))
    tinted = figure(folder / f"{boss}_tinted.png", "With the elite tier's gold tint (today's look), for comparison")
    facts = "".join(f"<li><code>{escape(line)}</code></li>" for line in body.get(boss, []))
    rows.append(f'<h3>Standing, with the selection box</h3><div class="grid three">{views}</div>')
    rows.append(f'<div class="grid two">{tinted}<div class="facts"><h4>In the engine</h4><ul>{facts}</ul></div></div>')
    names = sorted({k[1] for k in clips if k[0] == boss},
                   key=lambda n: int(clips[(boss, n, 1)][0]))
    for clip in names:
        figs = []
        for i in (1, 2, 3):
            got = clips.get((boss, clip, i))
            cap = (f"frame {got[0]}, {got[1]} s of {got[2]} s at {got[3]} fps" if got else "")
            figs.append(figure(folder / f"{boss}_clip_{clip}_{i}.png", cap))
        rows.append(f'<h3>{escape(CLIP_TITLES.get(clip, clip))}</h3><div class="grid three">{"".join(figs)}</div>')
    if (folder / f"{boss}_heat_0.png").is_file():
        heat = "".join(figure(folder / f"{boss}_heat_{i}.png", label) for i, label in
                       enumerate(("At rest: one furnace slit lit", "One living add: two slits",
                                  "Two living adds: three slits")))
        rows.append(f'<h3>The heat states</h3><div class="grid three">{heat}</div>')
    return (f'<section id="{boss}"><header><p class="kicker">{escape(room)}</p>'
            f'<h2>{escape(title)} <span>· {escape(name)}</span></h2></header>{"".join(rows)}</section>')


CSS = """
:root{--bg:#f6f4ef;--panel:#fff;--ink:#1f2328;--muted:#5d6670;--line:#dcd8cf;--accent:#8a5a12;color-scheme:light}
@media (prefers-color-scheme:dark){:root:not([data-theme="light"]){--bg:#16181b;--panel:#1f2226;--ink:#e7e5e0;--muted:#a3a9b0;--line:#33373c;--accent:#e0b060;color-scheme:dark}}
:root[data-theme="dark"]{--bg:#16181b;--panel:#1f2226;--ink:#e7e5e0;--muted:#a3a9b0;--line:#33373c;--accent:#e0b060;color-scheme:dark}
body{background:var(--bg);color:var(--ink);font:15px/1.5 system-ui,sans-serif;padding:0 16px 48px}
main{max-width:1180px;margin:0 auto}
h1{font-size:1.7rem;margin:28px 0 4px}h2{font-size:1.35rem;margin:0}h2 span{color:var(--muted);font-weight:400}
h3{font-size:1rem;margin:22px 0 8px}h4{margin:0 0 6px}
.kicker{color:var(--accent);text-transform:uppercase;letter-spacing:.06em;font-size:.75rem;margin:0}
.lead{color:var(--muted);max-width:72ch}
nav{display:flex;flex-wrap:wrap;gap:8px;margin:14px 0 4px}nav a{color:var(--ink);border:1px solid var(--line);border-radius:999px;padding:3px 12px;text-decoration:none;background:var(--panel)}
section{background:var(--panel);border:1px solid var(--line);border-radius:10px;padding:18px;margin:24px 0}
.grid{display:grid;gap:12px}.three{grid-template-columns:repeat(auto-fit,minmax(260px,1fr))}.two{grid-template-columns:repeat(auto-fit,minmax(320px,1fr))}
figure{margin:0}img{width:100%;height:auto;border-radius:6px;display:block;border:1px solid var(--line)}
figcaption{color:var(--muted);font-size:.85rem;margin-top:4px}
.facts ul{padding-left:18px;margin:0}.facts code{font-size:.78rem;word-break:break-word}
.missing div{border:1px dashed var(--line);border-radius:6px;padding:40px 8px;text-align:center;color:var(--muted)}
"""


def main():
    folder = Path(sys.argv[1]).resolve()
    load = Path(sys.argv[2]).resolve() if len(sys.argv) > 2 and sys.argv[2] else None
    out = Path(sys.argv[3]) if len(sys.argv) > 3 else folder.parent / "index.html"
    body, clips, result = read_probe(folder)
    parts = [f"<title>Boss Bodies In Game</title><style>{CSS}</style><main>",
             '<p class="kicker">Round 89.2 · lane MODELS</p><h1>The three boss bodies in the game</h1>',
             '<p class="lead">Taken in the real client (the desktop build, software rendering, no shadows). '
             "Each boss is the game's registered mob with his new body applied, made an elite by the game's own "
             "tier code (so at the draft page's size), standing at his marker in his own Expedition room's light, "
             "beside a player figure (a level 69 Human Warrior without gear). The thin dark frame is the selection box the "
             "client draws where the crosshair points (a client setting, off by default in the engine). Every clip is shown at three held moments at the speed "
             "the body table gives it.</p>",
             '<nav>' + "".join(f'<a href="#{b}">{escape(NAMES[b][0])}</a>' for b in NAMES) +
             ('<a href="#load">Load proof</a>' if load else "") + "</nav>"]
    for boss in NAMES:
        parts.append(boss_section(folder, boss, body, clips))
    if load:
        shots = [("load_frame_0", "Frame 0 (stand)"), ("load_frame_97", "Frame 97 (stamp, held warning)"),
                 ("load_frame_136", "Frame 136 (roll, half a turn)"),
                 ("load_stamp_playing_a", "Stamp playing, first moment"),
                 ("load_stamp_playing_b", "Stamp playing, 0.45 s later")]
        figs = "".join(figure(load / f"{n}.png", c) for n, c in shots)
        parts.append('<section id="load"><header><p class="kicker">First step</p><h2>The load proof</h2></header>'
                     '<p class="lead">The draft\'s own Seam Mantle file, unchanged, on a throwaway entity at '
                     'size 1 in the open sky: the engine loads it and plays its keyed frames.</p>'
                     f'<div class="grid three">{figs}</div></section>')
    parts.append(f'<p class="lead">{escape(" / ".join(result))}</p></main>')
    out.write_text("".join(parts))
    print(f"wrote {out} ({out.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
