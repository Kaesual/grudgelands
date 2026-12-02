#!/usr/bin/env python3
"""Round 91 lane ALTAR: the Tithe Altar's three tiles, drawn from scratch (no outside art).

A dark basalt block with crimson veins; the front carries the coin slot, an ember-lit
groove under a small branded yoke; the top a lit bowl where the coins go. 16 x 16 each,
deterministic (a fixed linear congruential noise), CC0 1.0 like the Nether's rock.

    python3 tools/r91_altar/altar_tex.py          writes the textures
    python3 tools/r91_altar/altar_tex.py --check  exits 1 when a file differs from a rebuild
"""
import argparse
from pathlib import Path
import sys

from PIL import Image

REPO = Path(__file__).resolve().parents[2]
OUT = REPO / "mods/ITEMS/grug_nether/textures"
SIZE = 16

STONE = [(38, 30, 31), (44, 34, 34), (50, 39, 38), (33, 26, 28), (57, 44, 42)]
VEIN = (122, 26, 30)
TRIM = (92, 22, 26)
SLOT = (14, 8, 8)
EMBER = [(255, 150, 60), (240, 96, 36), (200, 52, 30)]
BRAND = (214, 160, 72)


def noise(seed):
    state = seed

    def nxt(n):
        nonlocal state
        state = (state * 1103515245 + 12345) % 2147483648
        return (state >> 8) % n

    return nxt


def stone(seed):
    rnd = noise(seed)
    px = [[STONE[rnd(len(STONE))] for _ in range(SIZE)] for _ in range(SIZE)]
    # a few crimson veins, each a short random walk
    for _ in range(3):
        x, y = rnd(SIZE), rnd(SIZE)
        for _ in range(7):
            px[y][x] = VEIN
            x = (x + rnd(3) - 1) % SIZE
            y = (y + 1) % SIZE
    return px


def side():
    px = stone(7)
    for x in range(SIZE):
        px[0][x] = TRIM      # the table's edge
        px[1][x] = TRIM
        px[SIZE - 1][x] = STONE[3]
    return px


def front():
    px = side()
    # the branded yoke: a bar with two horns
    for x in range(4, 12):
        px[4][x] = BRAND
    for y in (2, 3):
        px[y][4] = BRAND
        px[y][11] = BRAND
    # the slot, ember-lit from inside
    for x in range(4, 12):
        px[7][x] = SLOT
        px[8][x] = EMBER[0] if 6 <= x <= 9 else EMBER[1]
        px[9][x] = EMBER[2]
    return px


def top():
    px = stone(11)
    for x in range(SIZE):
        for y in (0, SIZE - 1):
            px[y][x] = TRIM
    for y in range(SIZE):
        for x in (0, SIZE - 1):
            px[y][x] = TRIM
    # the bowl: a dark rim round a lit middle
    for y in range(5, 11):
        for x in range(5, 11):
            edge = y in (5, 10) or x in (5, 10)
            px[y][x] = SLOT if edge else EMBER[1 if (x + y) % 3 else 0]
    return px


def image(px):
    im = Image.new("RGB", (SIZE, SIZE))
    im.putdata([c for row in px for c in row])
    return im


FILES = {
    "grug_nether_tithe_altar_side.png": side,
    "grug_nether_tithe_altar_front.png": front,
    "grug_nether_tithe_altar_top.png": top,
}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    bad = 0
    for name, draw in FILES.items():
        built = image(draw())
        path = OUT / name
        if args.check:
            if not path.exists():
                print("missing", path)
                bad += 1
                continue
            have = Image.open(path).convert("RGB")
            if have.size != built.size or have.tobytes() != built.tobytes():
                print("differs", path)
                bad += 1
        else:
            built.save(path, optimize=True)
            print("wrote", path)
    if args.check:
        print("check:", "ok" if bad == 0 else f"{bad} differ")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
