-- Yokehorn's numbers and rules (Round 91 BOSS; the boss design
-- r91/boss/yokehorn-encounter.md section 1, round91-plan.md section 4 BOSS, rulings 2.3,
-- 2.5 and 2.6): PURE Lua, no `core`, so the fixture (tools/r91_boss/portable_test.lua)
-- and the balance model (tools/r91_boss/balance.lua) load the real thing. The fight is
-- yokehorn.lua's; every number here is a first number for the user's test.
--
-- A share is of grug_core.base_pool(POOL_LEVEL) (the level-60 neutral pool, 2,696).
-- Times are seconds of the fight, which starts when the surprise ends (FIGHT_AT after his
-- summoning).
local Y = {}

Y.LEVEL = 70            -- his level (an Expedition boss's at level 70)
Y.HP_SCALE = 9          -- an elite's health at his level times this: 97,308
Y.POOL_LEVEL = 60       -- the pool a share is of
Y.BAILIFF_LEVEL = 65    -- the Bailiffs: a level-65 ordinary creature (the cast's level)

-- The summoning (design 1.1): the rise out of the column, then the surprise.
Y.RISE = 3
Y.SURPRISE = 3
Y.FIGHT_AT = Y.RISE + Y.SURPRISE -- the fight from here (12 s after the offering)
Y.GAP = 1               -- seconds between two uses (the kit's gap; KIT_GAP is 2)

-- The sweep: his axe's front arc.
Y.SWEEP_EVERY = 10
Y.SWEEP_WINDUP = 1.5
Y.SWEEP_REACH = 5       -- nodes from his centre
Y.SWEEP_ARC = 120       -- degrees, in front
Y.SWEEP_SHARE = 0.45

-- The Pour: a mark on a player, then a lava source at his feet that flows. Three
-- variants until the user rules (round91-plan.md 2.5); each lands POUR_SHARE on everyone
-- in its splash (POUR_RADIUS round the carrier's feet) and differs in who takes the lethal
-- POUR_CROWD_SHARE (80 %: a Priest's whole pool; with the lava tick under the feet any
-- healthy player) when the splash is shared:
--   c (the coordinator's default, the reviewer's option): a 3 s mark; 80 % only for the
--     carrier himself while another roster player stands in his splash (he ignored the
--     answer); everyone else in it, and a carrier who moved away, takes 30 %;
--   a (the lane's first build): a 3 s mark; 80 % to everyone in a shared splash;
--   b (the design's 1.6): a 4 s mark and 30 % whoever stands in it.
Y.POUR_SHARE = 0.30
Y.POUR_CROWD_SHARE = 0.80
Y.POUR_VARIANTS = {
	a = {mark = 3, lethal = "all"},
	b = {mark = 4, lethal = "none"},
	c = {mark = 3, lethal = "carrier"},
}
Y.POUR_DEFAULT = "c"
Y.POUR_MARK = Y.POUR_VARIANTS[Y.POUR_DEFAULT].mark
Y.POUR_RADIUS = 2       -- nodes round the carrier's feet
Y.POUR_WINDUP = 1       -- the clip `point`
Y.POUR_FIRST = 8
Y.POUR_EVERY = {16, 14, 12}  -- by phase
Y.POUR_MARKS = {2, 3, 3}     -- players marked at most, by phase (Round 91.1 ruling 11)
-- The pour's own flow (Round 91.1 ruling 11; demonic_lava.lua's shared FLOW_BUDGET 3,
-- FLOW_MAX_CELLS 48 and FLOW_LIFE 12 stay for any other caller): level steps from the
-- source and from a cell reached by pouring down (2: a diamond of 13 cells, 5 across, on
-- flat ground), cells at most, seconds a cell lives. Every pool is gone before the next
-- pour lands (POUR_EVERY; tools/r911_yoke_tune).
Y.POUR_FLOW_BUDGET = 2
Y.POUR_FLOW_CELLS = 24
Y.POUR_FLOW_LIFE = 8

-- The Yoke: the kit's charge toward the farthest player, a furrow of lava behind him.
Y.YOKE_FIRST = 15
Y.YOKE_EVERY = 25       -- phases 1 and 2; phase 3 has no yoke
Y.YOKE_WINDUP = 1.5
Y.YOKE_SPEED = 10
Y.YOKE_WIDTH = 3
Y.YOKE_DAZE = 1.5
Y.YOKE_SHARE = 0.50
Y.YOKE_THROW = 3        -- nodes a passed player is carried aside, bounded by the plateau
Y.FURROW_LIFE = 8
Y.FURROW_TELL = 3       -- seconds between the furrow's mote lines (each lives 3 s)

-- Collection: every roster player on the plateau pays debt x the share.
Y.COLLECT_FIRST = 30
Y.COLLECT_EVERY = {30, 30, 20}
Y.COLLECT_WINDUP = 3
Y.COLLECT_SHARE = {0.03, 0.03, 0.04}

-- Payment and the window.
Y.PAY_TIME = 2          -- seconds beside the altar
Y.PAY_RADIUS = 2        -- nodes from the altar's node, horizontally; no pour, furrow or
                        -- flood writes a column within it (Y.altar_keep), the foreclosure does
Y.WINDOW_DEBT = 8       -- a payment of at least this many stacks opens the window
Y.WINDOW_TIME = 5
Y.WINDOW_FACTOR = 1.5   -- damage he takes in it
Y.WINDOW_APART = 20     -- at most one window in this many seconds

-- Debt.
Y.DEBT_HIT = 2          -- each hit of a skill (sweep, pour, yoke, breach)
Y.DEBT_SWING = 1        -- each of his swings and a Bailiff's hit on a player
Y.DEBT_LAVA = 0         -- each second in his lava (Round 91.1 ruling 11: none; its 20 % a
                        -- second of the pool stays)
Y.BAILIFF_PAYS = 4      -- stacks a dying Bailiff takes from each roster player near it
Y.BAILIFF_PAY_RADIUS = 4

-- Into the lake (at 65 % and at 30 %).
Y.DIVES = {0.65, 0.30}
Y.WADE = 2
Y.DIVE_TIME = 12        -- hidden from the wade's end to the breach
Y.HEAVE_AT = 10         -- the lake heaves this long after he went under
Y.FLOOD_TIME = 10
Y.BREACH_SHARE = 0.45
Y.BREACH_RADIUS = 6
Y.BREACH_THROW = 4
Y.BREACH_IN = 1.5       -- the breach point lies this far in from the plateau's edge (its rim;
                        -- d.radius less this from the centre: 14.5 at radius 16, 11.5 at 13)
Y.BREACH_CLIP = 1.5

-- The Bailiffs.
Y.BAILIFF_EVERY = 40    -- after the first dive
Y.BAILIFF_MAX = 4       -- alive at once

-- The Foreclosure, the enrage.
Y.FORECLOSE_AT = 540    -- 9:00 of fight
Y.FORECLOSE_WINDUP = 3
Y.FORECLOSE_STEP = 10   -- the middle ring this long after the rim, the crown again after

local floor, sqrt, atan2 = math.floor, math.sqrt, math.atan2

-- ---- the phases and the clocks -------------------------------------------------------

-- The phase from the dives taken: 1 before the first, 2 after it, 3 after the second.
function Y.phase(dives)
	return math.min(3, 1 + (dives or 0))
end

-- When a timed skill comes due again after a use at `last` (nil: never used), in phase
-- `phase`; nil when it has no use in that phase (the yoke in phase 3).
function Y.next_at(skill, phase, last)
	if skill == "sweep" then return last and last + Y.SWEEP_EVERY or 0 end
	if skill == "pour" then return last and last + Y.POUR_EVERY[phase] or Y.POUR_FIRST end
	if skill == "yoke" then
		if phase >= 3 then return nil end
		return last and last + Y.YOKE_EVERY or Y.YOKE_FIRST
	end
	if skill == "collect" then return last and last + Y.COLLECT_EVERY[phase] or Y.COLLECT_FIRST end
	return nil
end

-- Players marked by a pour in `phase` with `alive` roster players on the plateau.
function Y.pour_count(phase, alive)
	return math.min(alive, Y.POUR_MARKS[math.min(phase, #Y.POUR_MARKS)])
end

-- `n` names of `names` (sorted) for the marks, those in `avoid` (his target, the tank)
-- last; rand(k) -> 1..k (math.random in the game).
function Y.pick(names, n, avoid, rand)
	local front, back = {}, {}
	for _, name in ipairs(names) do
		if avoid and avoid[name] then back[#back + 1] = name else front[#front + 1] = name end
	end
	local out = {}
	for _, list in ipairs({front, back}) do
		while #out < n and #list > 0 do
			out[#out + 1] = table.remove(list, rand(#list))
		end
	end
	table.sort(out)
	return out
end

-- A player's share of a landing splash under `variant` (Y.POUR_VARIANTS): `carrier`
-- whether he carried this mark, `shared` whether another roster player stood in it.
function Y.pour_share(variant, carrier, shared)
	local lethal = (Y.POUR_VARIANTS[variant] or Y.POUR_VARIANTS[Y.POUR_DEFAULT]).lethal
	if shared and (lethal == "all" or (lethal == "carrier" and carrier)) then
		return Y.POUR_CROWD_SHARE
	end
	return Y.POUR_SHARE
end

-- A collection's points for `debt` stacks in `phase` from a `pool` (base_pool(60)).
function Y.collection(debt, phase, pool)
	return floor(debt * Y.COLLECT_SHARE[phase] * pool + 0.5)
end

-- Bailiffs a wave brings with a roster of `roster` players (taken at the closure) and
-- `alive` Bailiffs alive: one per two roster players, at least one (1 to 3 players: 1;
-- 4 and 5: 2; 6 and 7: 3; 8 and more: 4), never more than BAILIFF_MAX alive (ruling
-- 2.6.5, confirmed by the coordinator in BOSS's fix round).
function Y.bailiff_wave(roster, alive)
	local want = math.max(1, floor((roster or 0) / 2))
	return math.max(0, math.min(want, Y.BAILIFF_MAX - (alive or 0)))
end

-- Whether a payment of `stacks` at `now` opens the window, the last one at `last`.
function Y.window_ok(stacks, now, last)
	return stacks >= Y.WINDOW_DEBT and (last == nil or now - last >= Y.WINDOW_APART)
end

-- The roster player with the most debt among `names` (ties: the first by name), or nil.
function Y.most_indebted(debt, names)
	local best, most
	local sorted = {}
	for _, name in ipairs(names) do sorted[#sorted + 1] = name end
	table.sort(sorted)
	for _, name in ipairs(sorted) do
		local d = debt[name] or 0
		if not most or d > most then best, most = name, d end
	end
	return best
end

-- ---- the arena's geometry (the layout's altar table, grug_mapgen.nether.altar) --------

-- Hall coordinates (u along the axis toward the altar, v across) of world (x, z).
function Y.uv(d, x, z)
	local dx, dz = x - d.centre.x, z - d.centre.z
	return dx * d.axis.x + dz * d.axis.z, dz * d.axis.x - dx * d.axis.z
end
function Y.xz(d, u, v)
	return d.centre.x + u * d.axis.x - v * d.axis.z, d.centre.z + u * d.axis.z + v * d.axis.x
end

-- The plateau's cells by terrace (their feet row over the centre's: 0 the rim, 1 the
-- middle ring, 2 the crown), the rim's four quarters by angle in hall coordinates
-- (quarter k from k x 90 degrees, counter-clockwise from the axis toward the altar), and
-- `edge`: the rest of the roster's ground, the plateau's six shelves, the landing and the
-- altar's column (nether_altar.lua's `stand`), which the foreclosure's last wave takes too.
function Y.terraces(d)
	local t = {rim = {}, middle = {}, crown = {}, quarters = {{}, {}, {}, {}}, edge = {}}
	for _, sh in ipairs(d.shelves or {}) do
		if sh.kind == "plateau" then
			for _, c in ipairs(sh.cells) do t.edge[#t.edge + 1] = c end
		end
	end
	for _, c in ipairs(d.landing or {}) do t.edge[#t.edge + 1] = c end
	-- the cell over the altar's node: one can stand on its table top (an air cell, so LAVA
	-- writes it like any other; Round 91 whole-round review M1)
	if d.node then t.edge[#t.edge + 1] = {x = d.node.x, y = d.node.y + 1, z = d.node.z} end
	for _, c in ipairs(d.plateau) do
		local level = c.y - d.centre.y
		local list = level >= 2 and t.crown or (level == 1 and t.middle or t.rim)
		list[#list + 1] = c
		if level <= 0 then
			local u, v = Y.uv(d, c.x, c.z)
			local deg = math.deg(atan2(v, u)) % 360
			local q = t.quarters[floor(deg / 90) % 4 + 1]
			q[#q + 1] = c
		end
	end
	return t
end
-- The two opposite quarters a dive floods: the first dive 1 and 3, the second 2 and 4.
Y.FLOODS = {{1, 3}, {2, 4}}

-- The altar's kept columns (Round 91.1 ruling 11, the altar stays reachable): a function
-- (x, z) -> true for a column whose centre lies within PAY_RADIUS of the altar's node,
-- horizontally (the payment's own reach), so a player can always stand there and pay. No
-- pour's flow, furrow or dive flood writes such a column; the foreclosure takes it. Read
-- from the layout's node alone, whatever the plateau's size. Without a node: nothing kept.
function Y.altar_keep(d)
	local node = d and d.node
	local r2 = Y.PAY_RADIUS * Y.PAY_RADIUS
	return function(x, z)
		if not node then return false end
		local dx, dz = x - node.x, z - node.z
		return dx * dx + dz * dz <= r2
	end
end

-- The breach point: on the ray from the plateau's centre toward `pos`, BREACH_IN inside
-- the plateau's edge (d.radius), on
-- the rim's feet row; the axis's end beyond the altar when pos is the centre. Never on or
-- within BREACH_ALTAR of the altar's node: such a point is turned along the rim, away
-- from the altar on the side `pos` lies, until it is clear.
Y.BREACH_ALTAR = 2.5
function Y.breach_point(d, pos)
	local dx, dz = pos.x - d.centre.x, pos.z - d.centre.z
	local len = sqrt(dx * dx + dz * dz)
	if len < 0.5 then dx, dz, len = d.axis.x, d.axis.z, 1 end
	local a = atan2(dz, dx)
	local r = d.radius - Y.BREACH_IN
	local function point(angle)
		return {x = d.centre.x + math.cos(angle) * r, y = d.centre.y - 0.5,
			z = d.centre.z + math.sin(angle) * r}
	end
	local p = point(a)
	local node = d.node
	if node then
		-- away from the altar's bearing, on the side the point already lies
		local au = atan2(node.z - d.centre.z, node.x - d.centre.x)
		local diff = (a - au + math.pi) % (2 * math.pi) - math.pi
		local dir = diff < 0 and -1 or 1
		local step = math.rad(5)
		for _ = 1, 72 do
			local ex, ez = p.x - node.x, p.z - node.z
			if ex * ex + ez * ez > Y.BREACH_ALTAR * Y.BREACH_ALTAR then break end
			a = a + dir * step
			p = point(a)
		end
	end
	return p
end

-- Whether a point (dx, dz) from him lies in his front arc of `arc` degrees about the
-- facing (fx, fz), a unit vector.
function Y.in_front(fx, fz, dx, dz, arc)
	local len = sqrt(dx * dx + dz * dz)
	if len < 1e-6 then return true end
	return (dx * fx + dz * fz) / len >= math.cos(math.rad((arc or Y.SWEEP_ARC) / 2))
end

-- A column's feet row from a feet set {"x,z" -> feet y}, or nil (the lake, off the
-- plateau): the height a carrier's floor end reads (nether_cast.lua C.floor_end).
function Y.height_fn(set)
	return function(x, z)
		return set[floor(x + 0.5) .. "," .. floor(z + 0.5)]
	end
end

return Y
