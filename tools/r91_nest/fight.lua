-- Round 91 NEST: the Worm Nest's fight as a model (not a measurement), in the balance
-- documents' terms (docs/design/combat_stats.md: the level-60 neutral pool 2,696 and a
-- player's benchmark of that pool / 8 a second; tools/r91_boss/balance.lua: x0.75 against
-- level 65, uptime 0.75, a healer's damage a third of a dealer's; items_crafting.md 3.1 and
-- grug_core combat.lua armor_reduction: a metal set of item level 51, 49.8, takes 35 % off a
-- level-65 hit, the poison none) with the built numbers
-- (grug_mobs nether_cast.lua C.SUTUREMAW, C.SAC, loaded as it is): a Suturemaw's spit
-- (2.5 x a level-65 hit, the player-side pressure fit, its poison) every 8.2 s, its health
-- (a normal level-65 mob's), the sacs' health and ripening, the cap, the vents. A player at
-- level 60, no armour or a metal set, no dodge, no cover (each worm sees him all the time).
-- The sacs ripen evenly spread over their 20 to 30 s. The group: three,
-- one of them a Priest whose Heal (25 % of the pool every 5 s) is the only healing in a fight
-- (no natural regeneration, combat_stats.md); a lone player has none.
--   luajit tools/r91_nest/fight.lua [REPO]
-- "Ignore": the players fight the worms (one at a time, all on the same) and never touch a
-- sac; "burst first": every sac first, then the worms. The state at 30 s and 60 s.
-- A starting worm killed waits out its respawn and holds its vent and its place in the cap
-- (nether_places.lua nest_worms); a risen worm killed frees both.
local repo = arg and arg[1] or "."
local C = dofile(repo .. "/mods/ENTITIES/grug_mobs/nether_cast.lua")
local W, S = C.SUTUREMAW, C.SAC

local POOL = 2696                               -- grug_core.base_pool(60)
local BENCH = POOL / 8                          -- a player's damage a second
local ON_65, UPTIME = 0.75, 0.75                -- against level 65; moving, aiming
local L = C.LEVEL
local HP = math.floor(20 + 5 * L + 0.66 * L * L + 0.5)     -- a normal level-65 mob (levels.lua)
local SAC_HP = math.floor(HP * S.hp_scale + 0.5)
local RAW = math.floor((2 + 0.3 * L + 0.005 * L * L) * 10 + 0.5) / 10 * 1.5   -- its hit, x1.5
-- the player-side fit at level 60 (grug_core.mob_pressure_scale: 99 / 38)
local FIT = (math.floor(POOL / 27) - 0.000001) / (2 + 0.3 * 60 + 0.005 * 60 * 60)
local HIT = math.ceil(math.floor(RAW * W.spit_mult) * FIT)
local POISON = W.poison.ticks * W.poison.damage * 1.5
local K65 = 20 + 0.5 * 60 + 8.5 * (L - 60)         -- grug_core.armor_k(65)
local METAL = 49.8                                  -- a metal set of item level 51
local EVERY = W.spit + W.rest                   -- shot to shot
local FIRST = W.rise + W.emerge                 -- from its wake to its first shot
local HEAL = 0.25 * POOL / 5                    -- the Priest's Heal on its cooldown

-- One fight: `n` players (one of them the healer when n > 1), a nest of `sacs` sacs, `start`
-- starting worms, `cap`, `vents`; the players ignore the sacs for `T` seconds.
-- `focus`: one player takes every spit (the worms take the nearest player and keep him,
-- nether_mobs.lua; the shared pool is the other bound): his own pool, the Priest's Heal on him.
local function fight(n, sacs, start, cap, vents, T, rating, focus)
	local SPIT = math.ceil(HIT * (1 - rating / (rating + K65))) + POISON
	local heads = n > 1 and (n - 1) + 1 / 3 or 1
	local dps = BENCH * ON_65 * UPTIME * heads
	local heal = n > 1 and HEAL or 0
	local hp, pool = POOL * n, POOL * n
	if focus then hp, pool = POOL, POOL end
	if focus == "bare" then heal = 0 end
	local worms, sac_list = {}, {}
	for i = 1, start do worms[i] = {hp = HP, next = FIRST, start = true} end
	for i = 1, sacs do sac_list[i] = {hp = SAC_HP, at = S.ripen[1] + (S.ripen[2] - S.ripen[1]) * (i - 0.5) / sacs} end
	local t, dt, snap, low = 0, 0.05, {}, 1
	local held = start                           -- places not gone (the cap's count), vents held
	local function out_n()
		local k = 0
		for _, w in ipairs(worms) do if w.hp > 0 then k = k + 1 end end
		return k
	end
	local dead_at, clear_at
	while t < 300 do
		t = t + dt
		-- the sacs ripen (at the cap or with no free vent they wait)
		for _, s in ipairs(sac_list) do
			if s.hp > 0 and not s.risen and t >= s.at and held < math.min(cap, vents) then
				s.risen, held = true, held + 1
				worms[#worms + 1] = {hp = HP, next = t + S.hatch + FIRST}
			end
		end
		-- the worms shoot
		for _, w in ipairs(worms) do
			if w.hp > 0 and t >= w.next then
				hp = hp - SPIT
				w.next = w.next + EVERY
			end
		end
		hp = math.min(pool, hp + heal * dt)
		low = math.min(low, hp / pool)
		if hp <= 0 then dead_at = t break end
		-- the players' blows
		local target
		if t >= T then
			for _, s in ipairs(sac_list) do if s.hp > 0 and not s.risen then target = s break end end
		end
		if not target then
			for _, w in ipairs(worms) do if w.hp > 0 and t >= w.next - EVERY then target = w break end end
		end
		if target then
			target.hp = target.hp - dps * dt
			if target.hp <= 0 and not target.at and not target.start then held = held - 1 end
		end
		for _, mark in ipairs({30, 60}) do
			if not snap[mark] and t >= mark then
				local k = out_n()
				snap[mark] = {out = k, dps = k * SPIT / EVERY, hp = hp / pool}
			end
		end
		local left = out_n()
		for _, s in ipairs(sac_list) do if s.hp > 0 and not s.risen then left = left + 1 end end
		if left == 0 and t > FIRST then clear_at = t break end
	end
	return {dead = dead_at, clear = clear_at, snap = snap, low = low}
end

local SPIT0 = HIT + POISON
local SPIT1 = math.ceil(HIT * (1 - METAL / (METAL + K65))) + POISON
print(("A Suturemaw: %d health, a spit %d (its poison %d included) every %.1f s = %.0f a second on a " ..
	"player of level 60 (pool %d), %d = %.0f a second in a metal set; a sac %d health. A player's blows " ..
	"%.0f a second on them (x0.75 against level 65, uptime 0.75); a Priest's Heal %.0f a second."):format(
	HP, SPIT0, POISON, EVERY, SPIT0 / EVERY, POOL, SPIT1, SPIT1 / EVERY, SAC_HP, BENCH * ON_65 * UPTIME, HEAL))
print(("Bursting the sacs: one %.1f s alone, %.1f s for three (one a healer); seven %.0f s and %.0f s, " ..
	"eight %.0f s and %.0f s, against a ripening of %d to %d s."):format(
	SAC_HP / (BENCH * ON_65 * UPTIME), SAC_HP / (BENCH * ON_65 * UPTIME * 7 / 3),
	7 * SAC_HP / (BENCH * ON_65 * UPTIME), 7 * SAC_HP / (BENCH * ON_65 * UPTIME * 7 / 3),
	8 * SAC_HP / (BENCH * ON_65 * UPTIME), 8 * SAC_HP / (BENCH * ON_65 * UPTIME * 7 / 3), S.ripen[1], S.ripen[2]))
local function cell(s) return s and ("%d worms, %3.0f/s, %3.0f %%"):format(s.out, s.dps, s.hp * 100) or "-" end
print("nest                          who    armour  strategy     at 30 s                 at 60 s                 " ..
	"lowest  end")
for _, nest in ipairs({
		{"a worm field of 2 (no sacs)", 0, 2, 2, 2},
		{"a worm field of 3 (no sacs)", 0, 3, 3, 3},
		{"before: 4 sacs, cap 6, 7 v", 4, 2, 6, 7},
		{"before: 3 worms, 4 sacs, cap 6", 4, 3, 6, 7},
		{"now: 7 sacs, cap 9, 9 vents", 7, 2, S.cap, 9},
		{"now: 8 sacs, cap 9, 9 vents", 8, 2, S.cap, 9},
		{"now: 8 sacs, cap 9, 7 vents", 8, 2, S.cap, 7},
		{"now: 3 worms, 8 sacs, cap 9", 8, 3, S.cap, 9}}) do
	for _, n in ipairs({1, 3}) do
		for _, rating in ipairs({0, METAL}) do
			for _, T in ipairs(nest[2] > 0 and {math.huge, 0} or {math.huge}) do
				local r = fight(n, nest[2], nest[3], nest[4], nest[5], T, rating)
				print(("%-29s %-6s %-7s %-12s %-23s %-23s %4.0f %%  %s"):format(nest[1], n == 1 and "alone" or "three",
					rating > 0 and "metal" or "none", T == 0 and "burst first" or "ignore", cell(r.snap[30]),
					cell(r.snap[60]), math.max(0, r.low) * 100, r.dead and ("dead at %.0f s"):format(r.dead) or
					r.clear and ("cleared at %.0f s"):format(r.clear) or "-"))
			end
		end
	end
end

-- The other bound for three: one player takes every spit (his pool alone, the Heal on him).
print("one player of three takes every spit (no armour; with the Priest's Heal on him, and without)")
for _, nest in ipairs({
		{"a worm field of 2", 0, 2, 2, 2}, {"a worm field of 3", 0, 3, 3, 3},
		{"before: 2 worms, 4 sacs", 4, 2, 6, 7}, {"now: 2 worms, 8 sacs", 8, 2, S.cap, 9},
		{"now: 3 worms, 8 sacs", 8, 3, S.cap, 9}}) do
	for _, T in ipairs(nest[2] > 0 and {math.huge, 0} or {math.huge}) do
		local function what(r)
			return r.dead and ("dead at %.0f s"):format(r.dead) or ("lives, lowest %.0f %%"):format(math.max(0, r.low) * 100)
		end
		local a = fight(3, nest[2], nest[3], nest[4], nest[5], T, 0, true)
		local b = fight(3, nest[2], nest[3], nest[4], nest[5], T, 0, "bare")
		print(("%-26s %-12s healed: %-22s unhealed: %-22s"):format(nest[1], T == 0 and "burst first" or "ignore",
			what(a), what(b)))
	end
end
