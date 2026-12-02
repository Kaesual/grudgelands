#!/usr/bin/env python3
"""Round 90 lane SIZE: the time from the arrival hall to Round 91's altar plateau, from the
routes tools/r90_size/route.lua measured (one JSON line per layout) and a pace model.

NO TARGET (the user, 2026-11-30, after his first test): the time to the altar is no goal
and no measure of the level any more, so that no time target lengthens a way again; the
45 to 90 minutes are dropped. This tool stays for SIZE's record only; nothing gates on it.

MODELLED, NOT MEASURED (every number here can be disagreed with; they are on top):

* Walking: 4 nodes/s (the engine's movement_speed_walk, no override in the game; the
  player's step height 0.6 walks stairs and slabs at full speed; no mounts in the Nether).
  The measured route is the shortest cell path; people walk it PATH x longer.
* Fighting: the Expeditions' balance model (tools/r71_l20/balance.py, tools/r36_r/numbers.py
  as they are): players at the cap 60 against the cast's level 65 with the level malus, a
  player's benchmark P(60)/8 a second, UPTIME 0.85; a group of four deals four benchmarks
  times PARTY (a Warrior, two damage dealers, a Priest healing half its time); mobs hit once a
  second, the raw hit before armour, dodge and heals.
  - Wickling pack: PACK members of HP_SCALE x a normal's health, pulled whole, killed one by
    one; one gas burst per pack fight (25 % of a pool to the player in it).
  - Suturemaw: a normal's health; it takes its full damage only in its stuck window, a
    quarter outside it (nether_cast.lua), so its kill takes 1 / (share) longer; it shoots once
    a cycle, half the shots dodged (2.5 x the hit).
  - Cradleback: an elite's health x HP_SCALE through elite armour; full damage in the stuck
    window, 1.5 in the shoulder window from her side, a quarter otherwise.
* Recovery: RECOVERY_S after each fight (the balance models' constant: eat, drink, regroup);
  alone, the raw damage taken comes back by a T6 dish (10 % a tick every 5 s, 2 % a second)
  after leaving combat (COMBAT_EXIT_S), at least RECOVERY_S.
* The three estimates:
  low    knows the way, fights only the packs on it (the pack rule is a path cut), takes one
         worm shot per worm passed, passes the mini-boss;
  middle no map, a sense of direction: clears every creature it notices on the route (packs,
         worms within their notice of the route, the Cradleback when her place is on it) and
         looks into half the caverns one way off the route (there and back), clearing them;
  high   no map, lost (the level moves at every reset): at each cavern on the route it walks
         a wrong branch to its ends and back with probability one half (a random choice at
         every fork), fighting half of what stands there, at SLOW of the middle's pace.

Usage: python3 tools/r90_size/pace.py <routes.json> [more.json ...]
"""
import contextlib
import importlib.util
import io
import json
import pathlib
import re
import statistics
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]


def load(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    with contextlib.redirect_stdout(io.StringIO()):
        spec.loader.exec_module(module)
    return module


n = load(ROOT / "tools/r36_r/numbers.py", "r36_numbers")
seam = load(ROOT / "tools/r71_l20/balance.py", "r71_l20_balance")
CAST = (ROOT / "mods/ENTITIES/grug_mobs/nether_cast.lua").read_text()


def block(name):
    return CAST[CAST.index("C.%s = {" % name):]


def num(text, key):
    return float(re.search(r"\b%s\s*=\s*([\d.]+)" % key, text).group(1))


WORM, WICK, CRADLE = block("SUTUREMAW"), block("WICKLING"), block("CRADLEBACK")
LEVEL = int(re.search(r"C.LEVEL = (\d+)", CAST).group(1))
PLAYER = seam.player_level(LEVEL)
WALK_NPS = float(__import__("os").environ.get("WALK_NPS", "4"))  # 4: the engine's walking speed
PATH = {"low": 1.0, "middle": 1.1, "high": 1.1}
SLOW = 1.25
UPTIME = 0.85
PARTY = (1 + 1 + 1 + 1 / 3) / 4
RECOVERY_S = 30
COMBAT_EXIT_S = 6
DISH_POOL_S = 0.02
GAS = 0.25
DODGED = 0.5
ELITE_ARMOR = n.TIERS["elite"][2] / 100
# a factor on every fight's seconds (1: the balance model as it is), for the sensitivity
FIGHT_X = float(__import__("os").environ.get("FIGHT_X", "1"))

HIT = n.mob_hit(LEVEL, "normal")
ELITE_HIT = n.mob_hit(LEVEL, "elite")
POOL = seam.pool(LEVEL)
ONE = seam.one_dps(LEVEL)


def worm_share():
    cycle = sum(num(WORM, k) for k in ("warn", "spit", "stuck", "recover", "rest"))
    stuck = num(WORM, "stuck")
    return (stuck * num(WORM, "inside") + (cycle - stuck) * num(WORM, "outside")) / cycle, cycle


def cradle_share():
    keys = ("warn", "spit", "stuck", "recover", "clutch_warn", "release", "roll", "shoulder", "rest")
    cycle = sum(num(CRADLE, k) for k in keys)
    stuck = num(CRADLE, "stuck")
    opened = num(CRADLE, "close_at") - num(CRADLE, "open_at")
    full = stuck * num(CRADLE, "inside") + opened * num(CRADLE, "raised")
    rest = (cycle - stuck - opened) * num(CRADLE, "outside")
    return (full + rest) / cycle, cycle


def fights(players):
    """Seconds and raw damage (in one player's pools) of each fight."""
    dps = ONE * UPTIME * (1 if players == 1 else players * PARTY)
    out = {}
    each = n.mob_hp(LEVEL, "normal", num(WICK, "hp_scale")) / dps
    # a pack of m members (part B: sizes 2 to 5; "pack" the cast's own size)
    for m in range(1, 7):
        seconds = m * each
        exposure = each * m * (m + 1) / 2
        out["pack%d" % m] = (seconds, (exposure * HIT) / POOL + GAS)
    out["pack"] = out["pack%d" % int(num(WICK, "pack"))]
    share, cycle = worm_share()
    t = n.mob_hp(LEVEL, "normal") / (dps * share)
    shots = t / cycle
    out["worm"] = (t, shots * (1 - DODGED) * num(WORM, "spit_mult") * HIT / POOL)
    out["worm_pass"] = (0, num(WORM, "spit_mult") * HIT / POOL)
    share, cycle = cradle_share()
    t = n.mob_hp(LEVEL, "elite", num(CRADLE, "hp_scale")) / (dps * ELITE_ARMOR * share)
    shots = t / cycle
    # her strike plus an egg now and then; she does not melee (her cycle is her fight)
    out["cradle"] = (t, shots * (1 - DODGED) * (num(CRADLE, "spit_mult") + num(CRADLE, "egg_mult"))
                     * ELITE_HIT / POOL)
    return out


def recovery(players, pools):
    if players > 1:
        return RECOVERY_S
    return max(RECOVERY_S, COMBAT_EXIT_S + pools / DISH_POOL_S)


def estimate(r, players):
    F = fights(players)
    route = r["route"]
    walk = route["len"] / WALK_NPS
    res = {}
    for how in ("low", "middle", "high"):
        t = walk * PATH[how]
        worst = 0
        fought = []
        on_route = ["pack%d" % m for m in route["pack_sizes"]] if "pack_sizes" in route \
            else ["pack"] * route["packs"]
        if how == "low":
            fought += on_route + ["worm_pass"] * route["lurks_noticed"]
        else:
            fought += on_route + ["worm"] * route["lurks_noticed"]
            # part B: a Cradleback at every mini-boss site (part A: only the first)
            fought += ["cradle"] * (route["bosses"] if "pack_sizes" in route else int(route["cradleback"]))
        if how == "middle":
            # no map: it looks into half the caverns beside the route (there and back) and
            # clears what it finds there
            t += route.get("side_len", 0) / 2 / WALK_NPS * PATH[how]
            side = ["pack%d" % m for m in route.get("side_pack_sizes", [])] or ["pack"] * route["side_packs"]
            fought += side[::2] + ["worm"] * round(route["side_lurks"] / 2)
            fought += ["cradle"] * round(route.get("side_bosses", 0) / 2) if "pack_sizes" in route else []
        if how == "high":
            ex = r["explore"]
            t += ex["len"] / WALK_NPS * PATH[how]
            fought += ["pack"] * round(ex["packs"]) + ["worm"] * round(ex["lurks"])
            fought += ["cradle"] * round(ex.get("bosses", 0)) if "pack_sizes" in route else []
        for f in fought:
            s, d = F[f]
            worst = max(worst, d)
            t += s * FIGHT_X + (recovery(players, d) if s > 0 else 0)
        if how == "high":
            t *= SLOW
        res[how] = t / 60
    res["worst_fight_pools"] = max(F[f][1] for f in ("pack", "worm")) if players == 1 else None
    return res


def main():
    rows = []
    for path in sys.argv[1:]:
        for line in open(path):
            r = json.loads(line)
            if r.get("route"):
                rows.append(r)
    print("# The pace model's fights (players at %d against level %d)" % (PLAYER, LEVEL))
    print()
    print("Benchmark %.0f a second, normal HP %d, hit %d, pool %d (a hit is %.1f %% of a pool)." % (
        ONE, n.mob_hp(LEVEL, "normal"), HIT, POOL, 100 * HIT / POOL))
    print()
    print("| Fight | alone: s | alone: pools taken | four: s | four: pools (one player's) |")
    print("|---|---:|---:|---:|---:|")
    one, four = fights(1), fights(4)
    for f in ("pack", "worm", "worm_pass", "cradle"):
        print("| %s | %.0f | %.2f | %.0f | %.2f |" % (f, one[f][0], one[f][1], four[f][0], four[f][1]))
    print()
    sizes = {}
    for r in rows:
        sizes.setdefault(r["size"], []).append(r)
    for size, rs in sizes.items():
        print("## %s (%d layouts)" % (size, len(rs)))
        print()
        lens = [r["route"]["len"] for r in rs]
        print("route nodes: min %.0f, median %.0f, max %.0f" % (min(lens), statistics.median(lens), max(lens)))
        for players in (1, 4):
            for how in ("low", "middle", "high"):
                v = [estimate(r, players)[how] for r in rs]
                print("%d player(s) %-6s minutes: min %.1f, median %.1f, max %.1f" % (
                    players, how, min(v), statistics.median(v), max(v)))
        print()


if __name__ == "__main__":
    main()
