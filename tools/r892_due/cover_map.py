#!/usr/bin/env python3
"""Round 89.2 lane DUE: draws the press's cover map (tools/r892_due/cover.lua's grid) as a
PNG for the user's look: Duewarden's hall from above, north (the press) at the top.

  luajit tools/r892_due/cover.lua . GRID && python3 tools/r892_due/cover_map.py GRID OUT.png

Heat (either eye sees the cell) in orange, cover (neither eye) in blue, the columns grey,
the press dark red with its two eyes; stairs hatched; the dues' places and his marker
marked; the hidden cells within RIM nodes of his marker (the patch under the arena's
north rim) ringed in white.
"""
import sys

from PIL import Image, ImageDraw, ImageFont

CELL = 22
MARGIN = 24
LEGEND_W = 330
RIM = 6
COLOURS = {
    "B": (232, 120, 48), "W": (244, 178, 110), "E": (244, 178, 110), ".": (60, 132, 214),
    "C": (110, 110, 110), "P": (110, 30, 30), "#": (24, 22, 26),
}


def read(path):
    rows, places, patches, counts, env = [], {}, [], None, None
    for line in open(path):
        line = line.rstrip("\n")
        word = line.split(" ", 1)[0]
        if word == "envelope":
            env = [int(v) for v in line.split()[1:]]
        elif word == "place":
            _, name, x, z = line.split()
            places[name] = (int(x), int(z))
        elif word == "patch":
            patches.append([float(v) for v in line.split()[1:]])
        elif word == "counts":
            counts = [int(v) for v in line.split()[1:]]
        else:
            rows.append(line)
    return env, rows, places, patches, counts


def main():
    grid, out = sys.argv[1], sys.argv[2]
    env, rows, places, patches, counts = read(grid)
    x0, z0 = env[0], env[1]
    width = len(rows[0])
    w = MARGIN * 2 + width * CELL + LEGEND_W
    h = MARGIN * 2 + len(rows) * CELL + 40
    image = Image.new("RGB", (w, h), (16, 16, 20))
    draw = ImageDraw.Draw(image)
    font = ImageFont.load_default()

    def box(x, z):
        px = MARGIN + (x - x0) * CELL
        pz = MARGIN + 40 + (z - z0) * CELL
        return px, pz, px + CELL - 1, pz + CELL - 1

    boss = places["boss"]
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            x, z = x0 + i, z0 + j
            b = box(x, z)
            draw.rectangle(b, fill=COLOURS[ch.upper()])
            if ch.islower():
                for k in range(0, CELL, 6):
                    draw.line((b[0] + k, b[1], b[0], b[1] + k), fill=(30, 30, 30))
            if ch == "." or ch == ",":
                pass
    # The hidden cells near his marker: the rim patch.
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            x, z = x0 + i, z0 + j
            if ch in ".," and ((x - boss[0]) ** 2 + (z - boss[1]) ** 2) ** 0.5 <= RIM:
                draw.rectangle(box(x, z), outline=(255, 255, 255), width=3)
    for name in ("press_eye_west", "press_eye_east"):
        b = box(*places[name])
        draw.ellipse((b[0] + 4, b[1] - 10, b[2] - 4, b[1] + 4), fill=(255, 80, 40), outline=(255, 230, 140))
    for name in ("dues_west", "dues_east"):
        b = box(*places[name])
        cx, cz = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
        draw.polygon([(cx, b[1] + 2), (b[2] - 2, cz), (cx, b[3] - 2), (b[0] + 2, cz)], fill=(170, 70, 220))
    b = box(*boss)
    draw.line((b[0] + 3, b[1] + 3, b[2] - 3, b[3] - 3), fill=(0, 0, 0), width=3)
    draw.line((b[0] + 3, b[3] - 3, b[2] - 3, b[1] + 3), fill=(0, 0, 0), width=3)

    draw.text((MARGIN, 10), "The Last Mint, Duewarden's hall: the press's heat and its cover "
              "(the built template, the press's own sight test)", fill=(235, 235, 235), font=font)
    lx = MARGIN * 2 + width * CELL
    ly = MARGIN + 40
    total, both, west, east, none = counts
    lines = [
        ((232, 120, 48), "heat: both eyes see it (%d)" % both),
        ((244, 178, 110), "heat: one eye sees it (%d west, %d east)" % (west, east)),
        ((60, 132, 214), "cover: neither eye (%d of %d)" % (none, total)),
        ((110, 110, 110), "a column"),
        ((110, 30, 30), "the press (north wall)"),
        (None, "hatched: a stair cell (feet on its low half)"),
        (None, "red dots: the eyes' sight points (z 12)"),
        (None, "purple: the dues' places; X: his marker"),
        (None, "white ring: cover within %d of his marker" % RIM),
        (None, "  (under the arena's north rim)"),
        (None, ""),
        (None, "hidden patches (cells, centre, from the"),
        (None, "  arena's middle / nearest to his marker):"),
    ]
    for p in patches:
        lines.append((None, "  %d cells at (%.0f, %.0f): %.1f / %.1f" % (p[1], p[2], p[3], p[4], p[5])))
    for colour, text in lines:
        if colour:
            draw.rectangle((lx, ly, lx + 14, ly + 14), fill=colour)
        draw.text((lx + 22, ly + 2), text, fill=(230, 230, 230), font=font)
        ly += 20
    image.save(out)
    print("wrote %s (%d x %d)" % (out, w, h))


main()
