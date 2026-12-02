#!/usr/bin/env python3
"""Round 90 lane SIZE, part B: the page for the user (r90/shots/size/final.html). The size
before and the shipped size B side by side, every floor at one scale, with every creature
the layout places (packs by size, worms, mini-bosses, places of interest) and any cavern
without one ringed; the seed check, the modelled time to the altar and the measured
performance. Self-contained: inline CSS and SVG, the shots embedded as JPEG data.

Usage: python3 tools/r90_size/final_page.py <out.html> <data dir> [shots dir]
The data dir holds draw_today.json and draw_b.json (dump.lua), seedcheck_*.json
(check.lua), route_*.json (route.lua, size B), ../r_today.json (part A's routes of the size
before), perf.json ({"rows": [[label, today, B, cave], ...], "notes": [...]}) and
text.json ({"intro": html, "outro": html, "shots": {file: caption}}).
"""
import base64
import glob
import html
import json
import pathlib
import statistics
import subprocess
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import pace  # noqa: E402

out_path, data = sys.argv[1], pathlib.Path(sys.argv[2])
shots = pathlib.Path(sys.argv[3]) if len(sys.argv) > 3 else None
text = json.loads((data / "text.json").read_text())
PX = 0.42  # pixels a node on every floor view

FILL = {"hall": "var(--hall)", "lava_lake": "var(--lava)", "poison_lake": "var(--poison)",
        "chasm": "var(--chasm)"}


def floors_view(d):
    x1, z1, x2, z2 = d["box"]
    w, h = (x2 - x1 + 1) * PX, (z2 - z1 + 1) * PX
    held = set([p[3] for p in d["packs"]] + [q[4] for q in d["lurks"]] + [b[2] for b in d["bosses"]])
    by = {s[0]: s for s in d["sites"]}

    def X(x):
        return (x - x1) * PX

    def Z(z):
        return (z2 - z) * PX

    panels, empty_total = [], 0
    for k in range(1, d["floors"] + 1):
        o = ['<figure><svg viewBox="0 0 %.0f %.0f" width="%.0f" height="%.0f" role="img" '
             'aria-label="floor %d">' % (w, h, w, h, k), '<rect width="100%" height="100%" class="ground"/>']
        for a, b, t, lava in d["ways"]:
            sa, sb = by[a], by[b]
            if sa[1] != k and sb[1] != k:
                continue
            if t == "ramp":
                s0 = sa if sa[1] == k else sb
                o.append('<circle class="rampmark" cx="%.1f" cy="%.1f" r="3"/>' % (X(s0[2]), Z(s0[3])))
                continue
            cls = "way lavaway" if lava else ("way descent" if t == "descent" else "way")
            o.append('<line class="%s" x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f"/>' % (
                cls, X(sa[2]), Z(sa[3]), X(sb[2]), Z(sb[3])))
        on = set()
        for s in d["sites"]:
            sid, kk, x, z, r, typ = s[:6]
            if kk != k or typ == "gallery":
                continue
            on.add(sid)
            fill = FILL.get(typ, "var(--cave)")
            o.append('<circle class="cav" cx="%.1f" cy="%.1f" r="%.1f" style="fill:%s"><title>%s, r %s%s</title></circle>' % (
                X(x), Z(z), max(float(r) * PX, 2), fill, typ.replace("_", " "), r,
                (", " + s[7].replace("+", " and ")) if len(s) > 7 and s[7] else ""))
            if typ != "hall" and sid not in held:
                empty_total += 1
                o.append('<circle class="empty" cx="%.1f" cy="%.1f" r="%.1f"><title>no creature</title></circle>' % (
                    X(x), Z(z), float(r) * PX + 3))
        for x, z, kind, site in d["pois"]:
            if site in on:
                o.append('<rect class="poi" x="%.1f" y="%.1f" width="5" height="5" transform="rotate(45 %.1f %.1f)"><title>%s</title></rect>' % (
                    X(x) - 2.5, Z(z) - 2.5, X(x), Z(z), kind.replace("_", " ")))
        for x, z, size, site in d["packs"]:
            if site in on:
                o.append('<circle class="pack" cx="%.1f" cy="%.1f" r="%.1f"><title>a pack of %d</title></circle>' % (
                    X(x), Z(z), 1.2 + 0.55 * size, size))
        for x, z, spot, r, site in d["lurks"]:
            if site in on:
                o.append('<path class="worm" d="M%.1f %.1fl2.6 4.4h-5.2z"><title>a worm (%s)</title></path>' % (
                    X(x), Z(z) - 3, spot))
        for x, z, site in d["bosses"]:
            if site in on:
                o.append('<rect class="boss" x="%.1f" y="%.1f" width="7" height="7"><title>a mini-boss</title></rect>' % (
                    X(x) - 3.5, Z(z) - 3.5))
        hs = by[d["hall"]]
        if hs[1] == k:
            o.append('<circle class="hallmark" cx="%.1f" cy="%.1f" r="5"><title>the arrival hall</title></circle>' % (X(hs[2]), Z(hs[3])))
        al = by.get(d["altar"])
        if al and al[1] == k:
            o.append('<rect class="altar" x="%.1f" y="%.1f" width="10" height="10"><title>Round 91&rsquo;s altar</title></rect>' % (
                X(al[2]) - 5, Z(al[3]) - 5))
        o.append("</svg><figcaption>floor %d</figcaption></figure>" % k)
        panels.append("".join(o))
    bar = ('<svg class="barsvg" width="%.0f" height="14"><line class="bar" x1="1" y1="10" x2="%.0f" '
           'y2="10"/></svg> 100 nodes' % (100 * PX + 2, 100 * PX + 1))
    return '<div class="floors">' + "".join(panels) + '</div><p class="cap">' + bar + '</p>', empty_total


def per_floor(d):
    by = {s[0]: s for s in d["sites"]}
    rows = []
    for k in range(1, d["floors"] + 1):
        cav = [s for s in d["sites"] if s[1] == k and s[5] not in ("hall", "gallery")]
        packs = [p for p in d["packs"] if by[p[3]][1] == k]
        rows.append((k, len(cav), len(packs), sum(p[2] for p in packs),
                     sum(1 for q in d["lurks"] if by[q[4]][1] == k),
                     sum(1 for b in d["bosses"] if by[b[2]][1] == k),
                     sum(1 for p in d["pois"] if by[p[3]][1] == k)))
    return rows


def table(head, rows, cls=""):
    h = "".join("<th>%s</th>" % c for c in head)
    b = "".join("<tr>" + "".join("<td>%s</td>" % c for c in r) + "</tr>" for r in rows)
    return '<div class="tw"><table class="%s"><thead><tr>%s</tr></thead><tbody>%s</tbody></table></div>' % (cls, h, b)


def mmm(v, f="%.0f"):
    return (f + " / " + f + " / " + f) % (min(v), statistics.median(v), max(v))


draws = {"today": json.loads((data / "draw_today.json").read_text()),
         "b": json.loads((data / "draw_b.json").read_text())}
cards = []
for key, title, note in (("today", "Before: 5 &times; 5 &times; 4", "The size shipped before part B "
                          "(its placements as they were)."),
                         ("b", "Now: size B, 9 &times; 9 &times; 8", "The shipped size: every cavern "
                          "but the hall holds a creature.")):
    d = draws[key]
    view, empty = floors_view(d)
    pf = per_floor(d)
    cav = sum(r[1] for r in pf)
    t = table(["Floor", "Caverns", "Packs (members)", "Worms", "Mini-boss sites", "Places of interest"],
              [(r[0], r[1], "%d (%d)" % (r[2], r[3]), r[4], r[5], r[6]) for r in pf] +
              [("all", cav, "%d (%d)" % (sum(r[2] for r in pf), sum(r[3] for r in pf)),
                sum(r[4] for r in pf), sum(r[5] for r in pf), sum(r[6] for r in pf))], "num")
    cards.append('<section class="card wide"><h2>%s</h2><p>%s Layout %s: <b>%d of %d caverns hold no creature</b>.</p>'
                 '<div class="view">%s</div>%s</section>' % (title, note, html.escape(d["case"]), empty, cav, view, t))

legend = ('<div class="legend"><span style="--c:var(--cave)">cavern</span><span style="--c:var(--lava)">lava lake</span>'
          '<span style="--c:var(--poison)">poison lake</span><span style="--c:var(--chasm)">chasm</span>'
          '<span style="--c:var(--hall)">arrival hall</span><span style="--c:var(--lavaway)">lava channel</span>'
          '<span style="--c:var(--pack)">pack (size by members)</span><span class="tri" style="--c:var(--worm)">worm</span>'
          '<span class="sq" style="--c:var(--boss)">mini-boss</span><span class="dia" style="--c:var(--poi)">place of interest</span>'
          '<span class="ring" style="--c:var(--empty)">a cavern with no creature</span>'
          '<span class="sq" style="--c:var(--mark)">Round 91&rsquo;s altar</span></div>')

# the seed check
sc = [json.loads(line) for f in sorted(glob.glob(str(data / "seedcheck_*.json"))) for line in open(f)]
ok = [r for r in sc if not r.get("failed")]
fails = sum(len(r.get("failures", [])) for r in ok) + sum(1 for r in sc if r.get("failed"))
att = [r["attempt"] for r in ok]
rows = [("Layouts (world seeds &times; records)", "%d (%d &times; 5)" % (len(sc), len(sc) // 5)),
        ("Every proof passed", "%d of %d; proof failures %d" % (len(ok), len(sc), fails)),
        ("Attempts beyond the first (layout checks; proof re-rolls)", "%s; %d" % (
            mmm(att), sum(r["proof_runs"] - 1 for r in ok))),
        ("Caverns (min / median / max)", mmm([r["counts"]["caverns"] for r in ok])),
        ("Caverns with no creature", "%d" % sum(r["empty"] for r in ok)),
        ("Packs / worms / mini-boss sites / places", "%s; %s; %s; %s" % (
            mmm([r["packs"] for r in ok]), mmm([r["lurks"] for r in ok]), mmm([r["bosses"] for r in ok]),
            mmm([r["pois"] for r in ok]))),
        ("Same arrangement on both ends of a way (with the pack's size)", "%s of %s ways" % (
            mmm([r["same_side_by_side"] for r in ok]), mmm([r["ways_between_caverns"] for r in ok]))),
        ("The lava's way: ways from the hall to the altar; forks on it", "%s; %s" % (
            mmm([r["counts"]["lava_path"] for r in ok]), mmm([r["counts"]["lava_forks"] for r in ok]))),
        ("Proofs, offline (LuaJIT), seconds", mmm([r["t_proofs"] / r["proof_runs"] for r in ok], "%.1f")),
        ("Layout build, seconds", mmm([r["t_build"] for r in ok], "%.2f")),
        ("Payload, kB", mmm([r["payload"] / 1000 for r in ok]))]
seed_card = '<section class="card"><h2>The seed check (measured)</h2>%s</section>' % table(["", ""], rows, "kv")

# the modelled time to the altar
routes_b = [json.loads(line) for f in sorted(glob.glob(str(data / "route_*.json"))) for line in open(f)]
routes_t = [json.loads(line) for line in open(data.parent / "r_today.json")]
est = []
for label, rs in (("before", routes_t), ("size B, every cavern occupied", routes_b)):
    rs = [r for r in rs if r.get("route")]
    for players in (1, 4):
        cells = [label, str(players)]
        for how in ("low", "middle", "high"):
            v = [pace.estimate(r, players)[how] for r in rs]
            cells.append("%.0f <span class=\"muted\">(%.0f&ndash;%.0f)</span>" % (statistics.median(v), min(v), max(v)))
        est.append(cells)
lava = [r["lava_route"]["len"] / r["route"]["len"] for r in routes_b if r.get("lava_route")]
est_card = ('<section class="card"><h2>Time to the altar (modelled)</h2><p class="cap">Minutes, median (min&ndash;max) '
            'over %d layouts each; the pace model of part A (walking 4 nodes/s, fights by the Expeditions&rsquo; '
            'balance model), now with each pack&rsquo;s size and a Cradleback at every mini-boss site.</p>%s'
            '<p class="cap">Following the lava down is a walkable way to the altar on every layout (proved); it is '
            '%.2f&ndash;%.2f times the shortest route, median %.2f (measured on %d layouts).</p></section>' % (
                len(routes_b), table(["Size", "Players", "low", "middle", "high"], est, "num"),
                min(lava), max(lava), statistics.median(lava), len(lava)))

# the performance
perf_card = ""
pf = data / "perf.json"
if pf.exists():
    p = json.loads(pf.read_text())
    perf_card = ('<section class="card wide"><h2>Performance (measured, numbers to compare)</h2>%s%s</section>' % (
        table(p["head"], p["rows"], "num"), "".join("<p class=\"cap\">%s</p>" % n for n in p.get("notes", []))))

# the shots
shot_html = ""
if shots and shots.exists():
    figs = []
    for name, cap in text.get("shots", {}).items():
        f = shots / name
        if not f.exists():
            continue
        jpg = subprocess.run(["convert", str(f), "-resize", "960x", "-quality", "78", "jpg:-"],
                             capture_output=True, check=True).stdout
        figs.append('<figure class="shot"><img alt="%s" src="data:image/jpeg;base64,%s"><figcaption>%s</figcaption></figure>' % (
            html.escape(cap), base64.b64encode(jpg).decode(), cap))
    if figs:
        shot_html = '<section class="card wide"><h2>In the client (size B)</h2><div class="shots">%s</div></section>' % "".join(figs)

head = pathlib.Path(__file__).with_name("page_head.html").read_text().replace("<title>Nether Size</title>",
                                                                             "<title>Nether Size B</title>")
extra = """<style>
:root { --pack: #c2187a; --worm: #2e7d32; --boss: #b71c1c; --poi: #1565c0; --empty: #d50000; }
@media (prefers-color-scheme: dark) { :root:not([data-theme="light"]) {
	--pack: #ff5fb6; --worm: #8be08f; --boss: #ff6b6b; --poi: #7fb8ff; --empty: #ff3b3b; } }
:root[data-theme="dark"] { --pack: #ff5fb6; --worm: #8be08f; --boss: #ff6b6b; --poi: #7fb8ff; --empty: #ff3b3b; }
.wide { grid-column: 1 / -1; }
.pack { fill: var(--pack); stroke: var(--card); stroke-width: 0.6; }
.worm { fill: var(--worm); stroke: var(--card); stroke-width: 0.5; }
.boss { fill: var(--boss); stroke: var(--card); stroke-width: 0.8; }
.poi { fill: var(--poi); }
.empty { fill: none; stroke: var(--empty); stroke-width: 2; stroke-dasharray: 3 2; }
.hallmark { fill: none; stroke: var(--hall); stroke-width: 2.5; }
.altar { fill: none; stroke: var(--mark); stroke-width: 2; }
.tw { overflow-x: auto; }
table.num td, table.num th { text-align: right; width: auto; }
table.num td:first-child, table.num th:first-child { text-align: left; }
table.kv th { width: 0; }
table.kv td:first-child { color: var(--muted); }
.legend span.tri::before { border-radius: 0; clip-path: polygon(50% 0, 100% 100%, 0 100%); }
.legend span.sq::before { border-radius: 1px; }
.legend span.dia::before { border-radius: 0; transform: rotate(45deg) scale(0.8); }
.legend span.ring::before { background: none; border: 2px dashed var(--c); width: 8px; height: 8px; }
.shots { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 360px), 1fr)); gap: 12px; }
.shot { margin: 0; } .shot img { width: 100%; border-radius: 6px; display: block; }
.shot figcaption { font-size: 0.85rem; color: var(--muted); }
</style>"""
page = (head + extra + '<main><h1>The Nether, size B</h1>' + text.get("intro", "") + legend +
        '<div class="grid">' + "".join(cards) + seed_card + est_card + perf_card + shot_html + "</div>" +
        text.get("outro", "") + "</main>\n")
pathlib.Path(out_path).write_text(page)
print("wrote", out_path, len(page) // 1024, "kB")
