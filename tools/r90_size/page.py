#!/usr/bin/env python3
"""Round 90 lane SIZE: the page for the user. One top view per size (the layout whose
route is the size's median), all at the same scale, with the size's numbers, from the
JSON lines tools/r90_size/route.lua wrote. Self-contained HTML: inline CSS and SVG.

Usage: python3 tools/r90_size/page.py <out.html> <sizes in order, comma-separated> <titles file> <json...>
The titles file is JSON: {size: {"title": ..., "text": ..., "numbers": [[label, value], ...]}}.
"""
import html
import json
import pathlib
import statistics
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import pace  # noqa: E402

out_path, order, titles_path = sys.argv[1], sys.argv[2].split(","), sys.argv[3]
titles = json.loads(pathlib.Path(titles_path).read_text())
rows = {}
for path in sys.argv[4:]:
    for line in open(path):
        r = json.loads(line)
        if r.get("route") and r.get("draw"):
            rows.setdefault(r["size"], []).append(r)

TYPE_FILL = {
    "hall": "var(--hall)", "lava_lake": "var(--lava)", "poison_lake": "var(--poison)",
    "chasm": "var(--chasm)", "gallery": "none",
}


def median_row(rs):
    rs = sorted(rs, key=lambda r: r["route"]["len"])
    return rs[len(rs) // 2]


# one scale for every view: the widest box of the chosen layouts
chosen = {s: median_row(rows[s]) for s in order if s in rows}
SPAN = max(max(r["box"][0], r["box"][1]) for r in chosen.values())
PXN = 0.24  # pixels a node, on every view


def view(r):
    """One small top view per floor, every size at the same scale (PXN pixels a node)."""
    d = r["draw"]
    x1, z1, x2, z2 = d["box"]
    w, h = x2 - x1 + 1, z2 - z1 + 1
    sc = PXN
    by = {s[0]: s for s in d["sites"]}
    floors = max(s[1] for s in d["sites"])
    fy = {}
    for k in range(1, floors + 1):
        ys = sorted(s[6] for s in d["sites"] if s[1] == k)
        fy[k] = ys[len(ys) // 2] if ys else None

    def X(x):
        return (x - x1) * sc

    def Z(z):
        return (z2 - z) * sc

    def floor_of(y):
        return min((k for k in fy if fy[k] is not None), key=lambda k: abs(fy[k] - y))

    route_floor = set(by[i][1] for i in d["route"])
    panels = []
    for k in range(1, floors + 1):
        parts = ['<figure class="fl%s"><svg viewBox="0 0 %.0f %.0f" width="%.0f" height="%.0f" role="img" '
                 'aria-label="floor %d">' % (" onroute" if k in route_floor else "", w * sc, h * sc, w * sc, h * sc, k)]
        parts.append('<rect width="100%" height="100%" class="ground"/>')
        for a, b, t, lava in d["ways"]:
            sa, sb = by[a], by[b]
            if sa[1] != k and sb[1] != k:
                continue
            if t == "ramp":
                s0 = sa if sa[1] == k else sb
                parts.append('<circle class="rampmark" cx="%.1f" cy="%.1f" r="2.5"/>' % (X(s0[2]), Z(s0[3])))
                continue
            if t == "descent" and sa[1] != sb[1]:
                cls = "way descent"
            else:
                cls = "way lavaway" if lava else "way"
            parts.append('<line class="%s" x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f"/>' % (
                cls, X(sa[2]), Z(sa[3]), X(sb[2]), Z(sb[3])))
        for sid, kk, x, z, rad, typ, y in d["sites"]:
            if kk != k or typ == "gallery":
                continue
            fill = TYPE_FILL.get(typ) or "var(--cave)"
            parts.append('<circle cx="%.1f" cy="%.1f" r="%.1f" class="cav" style="fill:%s"><title>%s, r %d</title></circle>' % (
                X(x), Z(z), max(rad * sc, 1.5), fill, typ.replace("_", " "), rad))
        pts = [c for c in d["route_cells"] if floor_of(c[2]) == k]
        for c in pts:
            parts.append('<circle class="routept" cx="%.1f" cy="%.1f" r="1.6"/>' % (X(c[0]), Z(c[1])))
        hs, al = by[d["hall"]], by[d["altar"]]
        if hs[1] == k:
            parts.append('<circle class="mark" cx="%.1f" cy="%.1f" r="4"/>' % (X(hs[2]), Z(hs[3])))
        if al[1] == k:
            parts.append('<rect class="mark" x="%.1f" y="%.1f" width="8" height="8"/>' % (X(al[2]) - 4, Z(al[3]) - 4))
        parts.append("</svg><figcaption>floor %d</figcaption></figure>" % k)
        panels.append("".join(parts))
    bar = '<svg class="barsvg" width="%.0f" height="14"><line class="bar" x1="1" y1="10" x2="%.0f" y2="10"/></svg> 100 nodes' % (100 * sc + 2, 100 * sc + 1)
    return '<div class="floors">' + "".join(panels) + '</div><p class="cap">' + bar + "</p>"


def stats(rs, key):
    v = [key(r) for r in rs]
    return min(v), statistics.median(v), max(v)


def fmt3(t, f="%.0f"):
    return (f + " / " + f + " / " + f) % t


cards = []
for s in order:
    if s not in rows:
        continue
    rs, r = rows[s], chosen[s]
    meta = titles.get(s, {"title": s, "text": "", "numbers": []})
    est = {}
    for players in (1, 4):
        for how in ("low", "middle", "high"):
            est[(players, how)] = stats(rs, lambda q: pace.estimate(q, players)[how])
    lines = []
    lines.append(("Route, nodes (min / median / max)", fmt3(stats(rs, lambda q: q["route"]["len"]))))
    lines.append(("Caverns on the route", fmt3(stats(rs, lambda q: q["route"]["caverns"]))))
    lines.append(("Packs on the route", fmt3(stats(rs, lambda q: q["route"]["packs"]))))
    lines.append(("Worms noticing the route", fmt3(stats(rs, lambda q: q["route"]["lurks_noticed"]))))
    lines.append(("Four players: low / middle / high, minutes (medians)", "%.0f / %.0f / %.0f" % tuple(
        est[(4, h)][1] for h in ("low", "middle", "high"))))
    lines.append(("Middle, four players (min to max over layouts)", "%.0f to %.0f min" % (est[(4, "middle")][0], est[(4, "middle")][2])))
    lines.append(("One player: low / middle / high, minutes (medians)", "%.0f / %.0f / %.0f" % tuple(
        est[(1, h)][1] for h in ("low", "middle", "high"))))
    lines.append(("Caverns in the level", fmt3(stats(rs, lambda q: q["sites"]))))
    lines.append(("Node box x &times; z &times; y", "%d &times; %d &times; %d" % tuple(r["box"])))
    lines.append(("Share of the band's height", "%.0f %%" % (100 * r["band_share"])))
    for label, value in meta.get("numbers", []):
        lines.append((label, value))
    table = "".join("<tr><th>%s</th><td>%s</td></tr>" % (a, b) for a, b in lines)
    cards.append('<section class="card"><h2>%s</h2><p>%s</p><div class="view">%s</div>'
                 '<p class="cap">Layout %s (its route is the median of %d layouts).</p>'
                 '<table>%s</table></section>' % (
                     meta["title"], meta.get("text", ""), view(r), html.escape(r["case"]), len(rs), table))

head = pathlib.Path(__file__).with_name("page_head.html").read_text()
intro = titles.get("_intro", {}).get("text", "")
pathlib.Path(out_path).write_text(head + '<main><h1>The Nether&rsquo;s size</h1>' + intro +
                                  '<div class="grid">' + "".join(cards) + "</div>" +
                                  titles.get("_outro", {}).get("text", "") + "</main>\n")
print("wrote", out_path, "scale", PXN, "px a node; largest box", SPAN)
