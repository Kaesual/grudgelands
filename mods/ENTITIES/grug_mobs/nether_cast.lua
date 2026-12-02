-- The Nether's first cast (Round 90 lane MOBS, round90-plan.md §2.2, §3.4, §4 MOBS;
-- docs/design/biomes_mobs.md "Round 90 the Nether's cast"): the numbers, the state machines and the placement
-- and reward rules of the Suturemaw (a worm at its vent), the Wickling (a small
-- runner that sets off gas) and the Cradleback (the worms' brood mother, an elite).
-- Pure: no engine call, so tools/r90_mobs/portable_test.lua loads it as it is;
-- nether_mobs.lua is the engine side.
--
-- The numbers are a first version the user tunes after playing: one table per
-- creature, here and nowhere else. Times are seconds; a clip's time is its frames
-- (tools/r90_model/HANDOVER.md, inclusive, 20 frames a second).
--
-- ONE HIT BOX (plan §3.4). A window is a state of the whole mob: inside it a hit
-- deals `inside` (or `raised`) of its damage, outside it `outside`. A side is a test
-- of where the attacker stands against the mob's facing (local_x below).
local C = {}

local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local sqrt, cos, sin, atan2 = math.sqrt, math.cos, math.sin, math.atan2

-- Every creature of the cast is this level (the concept's §1: mobs 65).
C.LEVEL = 65

-- The Suturemaw: a rooted worm at a cavern's worm spot (Round 90 FIGHT, the user's
-- ruling 5 after the first test): it turns to its target all the time it has one and
-- spits a homing shot (the surface mobs' homing lock, grug_core.actor_projectile_lock)
-- without any warning, then rests until the next shot. It is always normally
-- vulnerable: no window. It never moves.
-- An ambush (Round 90 LURK, the user's ruling 16 after the second test): it lies buried
-- under its rim until a player in its reach comes within `wake`, in sight; then the
-- worms of its whole field (its cavern, the placement's `site`) that would take a player
-- break out together (`emerge`, no shot before the clip's end) and fight; without a
-- target it goes back under (`sink`). Buried and rising, it is no creature at all, only
-- its rim (nether_mobs.lua).
C.SUTUREMAW = {
	notice = 24,       -- nodes: out of the ground it takes a player this close, in sight (its
	                   -- whole reach: a field that broke out fights whoever stands in it)
	wake = 11,         -- nodes: buried, it breaks out when a player it may reach comes this
	                   -- close (feet to feet), in sight: well inside its range (ruling 16)
	emerge = 1.4,      -- emerge (66-94): out of the ground, no look and no shot before its end
	rise = 0.7,        -- the body rises out of the rim over this long from the wake, under
	                   -- the clip's first frames (frame 80 then); only then is it a creature
	                   -- (its name tag, health, box: no time it can be hurt but not seen)
	sink = 0.6,        -- back under: the body slides down, then the rim takes its place
	sunk = 2,          -- nodes the body lies under its rim (the model's Haunch bone moved down)
	stagger = 0.3,     -- seconds between two worms of a field breaking out (the nearest first)
	spit = 0.65,       -- attack (126-138): the shot leaves at its start
	rest = 7.55,       -- stand until the next shot (shot to shot 8.2 s, as before)
	spit_speed = 12,   -- nodes a second (the lock's flight time: distance / speed)
	spit_range = 24,   -- nodes: its reach, the farthest player it shoots or keeps
	-- the mouth of the rooted body (sunk 0.55 under the tread) at the shot clip's first
	-- frame (126), where the shot leaves: object-local nodes, the model's handover
	crown = {x = -0.083, y = 0.732, z = 0.897},
	lift = 0.28,       -- the shot leaves this far over the mouth: 1.01 over the tread, the
	                   -- height the first version measured to clear a stair's lip (a lock's
	                   -- line from lower is stopped by a step in front of it far more often)
	spit_mult = 2.5,   -- the shot's hit, times the level's damage
	poison = {ticks = 3, interval = 1, damage = 6}, -- after the hit (grug_mobs.poison_player)
	respawn = 300,     -- after its death
}

-- The Wickling: a pack of small runners at a pack's place. Outside gas it scratches
-- like any melee mob; in a fight, standing in a ready gas cloud, it lights its fuse
-- (the warning) and the cloud bursts through the hazards' own gas (grug_nether.gas),
-- hurting every player inside; no creature, itself and its pack included (the user's
-- ruling 13: gas is for players to dodge).
C.WICKLING = {
	pack = 3,          -- members of a pack
	spread = 4,        -- nodes round the pack's place they stand on
	gas_margin = 1,    -- an idle member's spot keeps this far outside every cloud
	hp_scale = 0.6,    -- of a level-65 mob's health: small fodder
	fuse = 2.05,       -- fuse_warn (79-119): crouched, the fuse burns down
	flash = 0.85,      -- flash (120-136): the cloud bursts at its start
	rest = 8,          -- after a flash before it may light again
	reach_dy = 12,     -- rows up or down from its feet it reaches: a cavern's relief (-5 to
	                   -- +5) and a player's height and jump above it; no player on a
	                   -- bridge or ledge a floor up (24 rows and more) hurts it
	respawn = 600,     -- after the pack's last member died
}

-- The Cradleback: the worms' brood mother at every mini-boss site of the layout, an
-- elite. Her strike is the worm's (the user's ruling 12): a homing shot without any
-- warning. Then her clutch (Round 90 FIGHT, the user's ruling 7): the needle
-- stands and the two grooves it will fill are marked, the groove her target stands in
-- and a neighbouring one, with a warning line to the players of her fight (the three
-- grooves laid toward her target where it stands at the warning's start, C.aim_grooves:
-- Round 90 LURK, the user's ruling 19; the grooves are no shape in the terrain); the eggs
-- leave in the release and sweep each lit groove across its whole width, then crack
-- into poison that lies over the grooves' far part for some seconds; the third groove
-- stays dry. Then she lays her shoulder open (the second window, raised damage from
-- her exposed side only).
C.CRADLEBACK = {
	hp_scale = 2,      -- of a level-65 elite's health
	notice = 16,
	spit = 0.65,        -- attack (126-138): the shot leaves at its start
	recover = 5.55,     -- stand, turned to her target, until the clutch (the first
	                    -- version's warning, stuck window and recovery: the clutch keeps
	                    -- its place in the cycle)
	clutch_warn = 1.25, -- clutch_warn (200-224): the needle stands, two grooves marked
	release = 0.95,     -- clutch_release (225-243)
	release_at = 0.4,   -- the eggs leave at its frame 8 (the eggs' "released" key)
	shoulder = 2.85,    -- shoulder_open (244-300)
	open_at = 0.25,     -- the shoulder is open from frame 5 ...
	close_at = 2.25,    -- ... to frame 45 of its clip: THE SECOND WINDOW
	rest = 4.5,         -- (the first version's roll, 3 s, went into it: the cycle stays 15.75 s)
	spit_speed = 12, spit_range = 20, spit_mult = 2.5,
	-- her mouth at the shot clip's first frame (the rooted body, 0.42 under the tread);
	-- 1.52 over the tread, above any stair's lip already: no lift
	crown = {x = -0.143, y = 1.522, z = 1.437}, lift = 0,
	poison = {ticks = 3, interval = 1, damage = 8},
	raised = 1.5,       -- in the shoulder window, from her exposed side
	outside = 0.4,      -- everywhere else (0.25 with the first version's 3 s stuck window
	                    -- at full damage: a cycle's mean stays 0.54 from her side, 0.40 not)
	side = 0.5,         -- nodes past her middle that count as her exposed side
	lane_gap = 3,       -- nodes between the grooves (local x -3, 0, 3)
	lane_half = 1.5,    -- a groove's half width: the three tile the 9 nodes in front of her
	lane_start = 3,     -- a groove's head, nodes in front of her
	lane_len = 8,       -- its length in nodes
	lane_min = 4,       -- a shorter groove is reported (the site is too small)
	egg_speed = 10,     -- nodes a second down the groove
	egg_mult = 3,       -- its hit, times the level's damage (once a clutch per player)
	egg_poison = {ticks = 2, interval = 1, damage = 8},
	pool_len = 5,       -- the poison covers the last nodes of a lit groove, its whole width,
	pool_time = 6,      -- for this long,
	pool_mult = 1,      -- a second in it, times the level's damage (once a second per player)
	line = "The Cradleback raises her needle at %s.", -- the clutch's warning line
	coins = 10,         -- branded coins to every player her kill credits
	loot_ilvl = 65,     -- the item of the boss-drop band, once per player and reset
	loot_gold = 50,     -- percent gold, else blue
	respawn = 1800,     -- after her death
}

-- The worm's and the Cradleback's phases, in order. A phase list is {name, seconds}.
C.WORM_PHASES = {{"spit", C.SUTUREMAW.spit}, {"rest", C.SUTUREMAW.rest}}
do
	local B = C.CRADLEBACK
	C.BROOD_PHASES = {
		{"spit", B.spit}, {"recover", B.recover},
		{"clutch_warn", B.clutch_warn}, {"release", B.release},
		{"shoulder", B.shoulder}, {"rest", B.rest},
	}
	-- Her strike alone, for a body without grooves (never placed so; a guard).
	C.BROOD_STRIKE = {{"spit", B.spit}, {"rest", B.recover}}
end

-- ---- the cycle ----------------------------------------------------------------------

-- One step of a phase list. `st` is the mob's runtime state (a plain table in
-- self.temp: a cycle never outlives its entity); `engaged` whether it has a target.
-- Idle (st.phase nil) it starts the first phase when engaged; at a list's end it
-- starts over while engaged and goes idle otherwise. Returns the phase it entered this
-- step ("idle" for the return to idle), or nil. st.t is the time spent in the phase.
function C.cycle_step(st, dtime, phases, engaged)
	if not st.phase then
		if not engaged then return nil end
		st.i, st.phase, st.left, st.t = 1, phases[1][1], phases[1][2], 0
		return st.phase
	end
	st.left = st.left - dtime
	st.t = st.t + dtime
	if st.left > 0 then return nil end
	local i = st.i + 1
	if i > #phases then
		if not engaged then
			st.i, st.phase, st.left, st.t = nil, nil, nil, nil
			return "idle"
		end
		i = 1
	end
	-- A phase starts whole: no overrun (a long server step, a stun) carries into it,
	-- so a warning always lasts its clip.
	st.i, st.phase, st.left, st.t = i, phases[i][1], phases[i][2], 0
	return st.phase
end

-- Back to idle at once (a warning whose target is gone, a shot that cannot fly).
function C.cycle_abort(st)
	st.i, st.phase, st.left, st.t = nil, nil, nil, nil
end

-- The phases that warn: a stun in one of them cancels it (no strike without a
-- fresh, complete warning). The Cradleback's release is the end of her clutch's tell;
-- the worm warns no more (ruling 5).
C.WORM_WARNINGS = {}
C.BROOD_WARNINGS = {clutch_warn = true, release = true}

-- The first step after a stun of `gap` seconds (the steps it skipped): a warning
-- goes to the list's rest ("rest" returned; idle when the list has none), any
-- other phase runs on by the time that passed, at most to its end: it ends on this
-- step and the next phase starts whole (a window ends by its own clock).
function C.after_stun(st, gap, phases, warnings)
	if not st.phase then return nil end
	if warnings[st.phase] then
		for i, ph in ipairs(phases) do
			if ph[1] == "rest" then
				st.i, st.phase, st.left, st.t = i, "rest", ph[2], 0
				return "rest"
			end
		end
		C.cycle_abort(st)
		return "idle"
	end
	st.left = max(0.01, st.left - gap)
	return nil
end

-- ---- windows and sides --------------------------------------------------------------

-- The attacker's offset along the mob's local +X axis (its right at yaw 0; the
-- meshes face +Z). Luanti turns an object by yaw about +Y: local (1, 0, 0) is
-- (cos yaw, 0, sin yaw) in the world, local (0, 0, 1) is yaw_to_dir.
function C.local_x(yaw, from, to)
	return (to.x - from.x) * cos(yaw) + (to.z - from.z) * sin(yaw)
end

-- The Cradleback's exposed side: shoulder_open turns her neck to local +X and lays
-- the -X shoulder open (the handover).
function C.exposed(yaw, from, to)
	return C.local_x(yaw, from, to) < -C.CRADLEBACK.side
end

-- A window runs on the clock, never on the mob's steps: `now` (seconds) against
-- st.since, the time its phase began (the engine side sets it), so a stun, which
-- skips the mob's steps, neither stretches nor holds one open. Without `now` the
-- phase's own step time (st.t) counts.
local function in_phase(st, phase, from, to, now)
	if st.phase ~= phase then return false end
	local t = (now and st.since) and (now - st.since) or st.t or 0
	return t >= from and t < to
end

-- "shoulder" or nil (her only window since ruling 12).
function C.brood_window(st, now)
	local B = C.CRADLEBACK
	if in_phase(st, "shoulder", B.open_at, B.close_at, now) then return "shoulder" end
	return nil
end

function C.brood_factor(st, exposed, now)
	local B = C.CRADLEBACK
	local window = C.brood_window(st, now)
	if window == "shoulder" then return exposed and B.raised or B.outside end
	return B.outside
end

-- The fleshy armour group that turns a hit into `factor` of what the mob's base
-- armour lets through (mobs_redo scales a hit by armour / 100).
function C.armor(base, factor)
	return max(1, floor(base * factor + 0.5))
end

-- ---- the Wickling's fuse ------------------------------------------------------------

-- One step. `fight`: it fights a player; `in_gas`: it stands in a ready cloud.
-- Returns "fuse" (the warning starts), "burst" (light the cloud now), "free" (the
-- recoil is over) or nil. While st.phase is set the fuse owns the mob.
function C.imp_step(st, dtime, fight, in_gas)
	local I = C.WICKLING
	st.rest = max(0, (st.rest or 0) - dtime)
	if st.phase then
		st.left = st.left - dtime
		if st.left > 0 then return nil end
		if st.phase == "fuse" then
			st.phase, st.left = "flash", max(0.01, st.left + I.flash)
			return "burst"
		end
		st.phase, st.left, st.rest = nil, nil, I.rest
		return "free"
	end
	if fight and in_gas and st.rest <= 0 then
		st.phase, st.left = "fuse", I.fuse
		return "fuse"
	end
	return nil
end

-- The fuse put out (a stun, or a reset home, while it burns): no burst, and it rests
-- as after one. True when a fuse was burning.
function C.imp_out(st)
	if not st.phase then return false end
	st.phase, st.left, st.rest = nil, nil, C.WICKLING.rest
	return true
end

-- A ready cloud of the hazards' gas holding `pos`, or nil (`chain` gas_chain.lua,
-- `state` grug_nether.gas.state, `now` the gas module's clock in seconds).
function C.ready_gas_at(chain, state, pos, now)
	for _, cloud in ipairs(chain.clouds_at(state, pos, 0)) do
		if chain.ready(cloud, now) then return cloud end
	end
	return nil
end

-- The burst's reach on the floor as it is, for the fuse's warning: `n` points round the
-- cloud ({x, y, z, r}), each the farthest point along its direction where a body standing
-- on the floor is inside the sphere the burst hurts (gas.lua burst: the objects whose
-- position, a body's feet, lies within r of the centre). `floor_at(x, z)` is the floor's
-- surface there (nil: none); the search steps in from the radius by `step`. A point
-- {x, y, z} is the surface, nil for a direction with no such floor.
function C.ring_points(cloud, n, floor_at, step)
	step = step or 0.25
	local out = {}
	for i = 1, n do
		local a = 2 * math.pi * (i - 1) / n
		local ca, sa = cos(a), sin(a)
		local d, found = cloud.r, nil
		while d >= 0 and not found do
			local x, z = cloud.x + ca * d, cloud.z + sa * d
			local y = floor_at(x, z)
			if y and d * d + (y - cloud.y) * (y - cloud.y) <= cloud.r * cloud.r then
				found = {x = x, y = y, z = z}
			end
			d = d - step
		end
		out[i] = found
	end
	return out
end

-- ---- the Cradleback's grooves -------------------------------------------------------

-- The four facings (a horizontal unit step) in the order they are tried.
C.FACINGS = {{0, 1}, {1, 0}, {0, -1}, {-1, 0}}

function C.yaw_of(fx, fz)
	return atan2(-fx, fz)
end

-- The three grooves in front of `home` (feet position) facing (fx, fz): each a list of
-- feet points, from its head (lane_start in front) for at most lane_len nodes, cut at
-- the first column `height_at(x, z)` has no feet row for or whose row is more than one
-- off the last (a wall, a pit, a stair up or down more than a step). The floor is read,
-- never assumed flat. (fx, fz) is any horizontal unit vector: an aimed facing's points
-- lie between columns, and `height_at` rounds them to one.
function C.lanes(height_at, home, fx, fz)
	local B = C.CRADLEBACK
	local rx, rz = fz, -fx -- local +X for this facing
	local out = {}
	for index, lx in ipairs({-B.lane_gap, 0, B.lane_gap}) do
		local points, last = {}, nil
		for k = B.lane_start, B.lane_start + B.lane_len - 1 do
			local x, z = home.x + fx * k + rx * lx, home.z + fz * k + rz * lx
			local y = height_at(x, z)
			if not y or (last and abs(y - last) > 1) then break end
			points[#points + 1] = {x = x, y = y, z = z}
			last = y
		end
		out[index] = {x = lx, points = points}
	end
	return out
end

-- The facing whose shortest groove is longest (the first of equals): {fx, fz, yaw,
-- lanes, shortest}.
function C.pick_grooves(height_at, home)
	local best
	for _, f in ipairs(C.FACINGS) do
		local lanes = C.lanes(height_at, home, f[1], f[2])
		local shortest = math.huge
		for _, lane in ipairs(lanes) do shortest = min(shortest, #lane.points) end
		if not best or shortest > best.shortest then
			best = {fx = f[1], fz = f[2], yaw = C.yaw_of(f[1], f[2]), lanes = lanes,
				shortest = shortest}
		end
	end
	return best
end

-- The clutch's grooves aimed at her target (the user's ruling 19): facing the target's
-- position `foe` from `home`, any bearing, the three grooves of C.lanes on the floor as
-- `height_at` reads it (it takes any x, z and rounds to its columns), so the target
-- stands in the middle one. A target on her own column: the facing C.pick_grooves
-- picks. {fx, fz, yaw, lanes, shortest}.
function C.aim_grooves(height_at, home, foe)
	local dx, dz = foe.x - home.x, foe.z - home.z
	local d = sqrt(dx * dx + dz * dz)
	if d < 0.5 then return C.pick_grooves(height_at, home) end
	local fx, fz = dx / d, dz / d
	local lanes = C.lanes(height_at, home, fx, fz)
	local shortest = math.huge
	for _, lane in ipairs(lanes) do shortest = min(shortest, #lane.points) end
	return {fx = fx, fz = fz, yaw = C.yaw_of(fx, fz), lanes = lanes, shortest = shortest}
end

-- A position in the frame of a facing (fx, fz) round `home`: how far in front of her
-- (`along`) and how far to her side (`lateral`, the grooves' local x of C.lanes).
function C.lane_frame(home, fx, fz, pos)
	local dx, dz = pos.x - home.x, pos.z - home.z
	return dx * fx + dz * fz, dx * fz - dz * fx
end

-- Which grooves the clutch fills (ruling 7): the one whose band holds the target's side
-- offset `lateral` (an outer one when it stands beside them all) and a neighbour of it,
-- the middle one beside an outer groove, either outer one (`roll(2)`) beside the middle;
-- the third stays dry. Without a target (nil) the first groove is `roll(3)`. `roll(n)` is
-- a whole number 1..n (math.random). Returns {[lane] = true} and the dry lane.
function C.pick_lit(lateral, roll)
	local half = C.CRADLEBACK.lane_half
	local lane
	if lateral then
		lane = lateral < -half and 1 or (lateral > half and 3 or 2)
	else
		lane = roll(3)
	end
	local other = lane ~= 2 and 2 or (roll(2) == 1 and 1 or 3)
	local lit = {[lane] = true, [other] = true}
	for dry = 1, 3 do
		if not lit[dry] then return lit, dry end
	end
end

-- Whether a body at (along, lateral) (C.lane_frame) is in the band of the groove at local
-- x `lane_x`, across its whole width, between `from` and `to` nodes in front of her.
function C.in_band(lane_x, along, lateral, from, to)
	return abs(lateral - lane_x) <= C.CRADLEBACK.lane_half and along >= from and along <= to
end

-- How far in front of her an egg is `t` seconds after it left down a groove of `n`
-- points (its head lane_start in front), and whether it is at the groove's end.
function C.egg_along(n, t)
	local B = C.CRADLEBACK
	local last = max(0, n - 1)
	local d = t * B.egg_speed
	if d >= last then return B.lane_start + last, true end
	return B.lane_start + d, false
end

-- The part of a lit groove of `n` points the poison covers, nodes in front of her: its
-- last pool_len points, half a node past each.
function C.pool_span(n)
	local B = C.CRADLEBACK
	return B.lane_start + max(0, n - B.pool_len) - 0.5, B.lane_start + n - 0.5
end

-- An egg's position `frac` (0..1) of the way down its groove's points, or nil for a
-- groove with no points.
function C.egg_at(points, frac)
	local n = #points
	if n == 0 then return nil end
	if n == 1 then return points[1] end
	local f = max(0, min(1, frac)) * (n - 1)
	local i = min(n - 1, floor(f))
	local a, b, s = points[i + 1], points[i + 2], f - i
	return {x = a.x + (b.x - a.x) * s, y = a.y + (b.y - a.y) * s, z = a.z + (b.z - a.z) * s}
end

-- ---- placement ----------------------------------------------------------------------

local function copy(p)
	return {x = p.x, y = p.y, z = p.z}
end

-- The places of the cast from the layout's placements (grug_mapgen.nether.placements):
-- the mini-boss at every `bosses` site, a Wickling pack of the place's `size` (else
-- C.WICKLING.pack) at every `packs` place, a Suturemaw at every `lurks` spot outside a
-- mini-boss's cavern (her nest is hers alone). {id, kind = "boss" | "pack" | "lurk",
-- site, pos (feet), notice, size}. A place is where its creatures stand and come back;
-- how far they act is their reach (C.may_reach), not the place's bounds.
function C.places(placements)
	local out = {}
	local function add(kind, id, pl, notice, size)
		out[#out + 1] = {id = id, kind = kind, site = pl.site, pos = copy(pl.pos),
			notice = notice, size = size}
	end
	local nest = {}
	for _, boss in ipairs(placements.bosses or {}) do
		add("boss", "brood:" .. boss.id, boss, C.CRADLEBACK.notice, 1)
		nest[boss.site] = true
	end
	for _, pack in ipairs(placements.packs or {}) do
		add("pack", "pack:" .. pack.id, pack, pack.notice, pack.size or C.WICKLING.pack)
	end
	for index, lurk in ipairs(placements.lurks or {}) do
		if not nest[lurk.site] then
			add("lurk", "lurk:" .. index, lurk, C.SUTUREMAW.notice, 1)
		end
	end
	return out
end

-- The worms' fields (ruling 16): the lurk places by their cavern (`site`), each list in
-- the places' order. A field breaks out together.
function C.fields(places)
	local out = {}
	for _, pl in ipairs(places) do
		if pl.kind == "lurk" then
			local list = out[pl.site]
			if not list then
				list = {}
				out[pl.site] = list
			end
			list[#list + 1] = pl
		end
	end
	return out
end

-- A place's respawn time after its last member died.
function C.respawn_of(kind)
	if kind == "boss" then return C.CRADLEBACK.respawn end
	if kind == "pack" then return C.WICKLING.respawn end
	return C.SUTUREMAW.respawn
end

-- The places by cell of `cell` nodes in x and z, for a lookup that costs a few cells.
function C.index(places, cell)
	local idx = {cell = cell, cells = {}}
	for _, pl in ipairs(places) do
		local key = floor(pl.pos.x / cell) .. "," .. floor(pl.pos.z / cell)
		local list = idx.cells[key]
		if not list then
			list = {}
			idx.cells[key] = list
		end
		list[#list + 1] = pl
	end
	return idx
end

-- The places within `range` nodes of pos horizontally (each axis) and `dy` vertically.
function C.near(idx, pos, range, dy)
	local out = {}
	local c = idx.cell
	for cx = floor((pos.x - range) / c), floor((pos.x + range) / c) do
		for cz = floor((pos.z - range) / c), floor((pos.z + range) / c) do
			for _, pl in ipairs(idx.cells[cx .. "," .. cz] or {}) do
				if abs(pl.pos.x - pos.x) <= range and abs(pl.pos.z - pos.z) <= range and
						abs(pl.pos.y - pos.y) <= dy then
					out[#out + 1] = pl
				end
			end
		end
	end
	return out
end

-- REACH (ruling 4 after the first test): a creature acts on a player wherever it can
-- reach them, across its cavern's bounds into ways and neighbouring caverns: in the
-- Nether proper (never in the arrival hall, never above the band) and, for a shooter,
-- within its shot's range (`range` nodes from where it stands to the player's feet),
-- for the Wickling within `dy` rows up or down (its chase leash, aggro.lua, bounds the
-- rest). nil: no such bound.
function C.may_reach(zone, from, to, range, dy)
	if zone ~= "nether" then return false end
	local ex, ey, ez = to.x - from.x, to.y - from.y, to.z - from.z
	if dy and abs(ey) > dy then return false end
	return not range or ex * ex + ey * ey + ez * ez <= range * range
end

-- ---- the give-up ---------------------------------------------------------------------

-- The players a scripted creature gave up because rock stopped every strike at them
-- (nether_mobs.lua aim_failed): a set per creature, by name, each for the game's
-- give-up time or until that player moves its distance (aggro.lua GAVE_UP_SECONDS,
-- GAVE_UP_NODES), so any number of players are given up at once.
C.GIVE_UP = {seconds = 15, nodes = 8}

-- Records `name` at pos in `set` at time `now` (seconds).
function C.give_up(set, name, pos, now)
	set[name] = {until_t = now + C.GIVE_UP.seconds, x = pos.x, y = pos.y, z = pos.z}
end

-- Whether `name` at pos is still given up in `set` (nil: none); an entry that ran out
-- (its time, or the player moved its distance) is dropped.
function C.given_up(set, name, pos, now)
	local g = set and set[name]
	if not g then return false end
	local dx, dy, dz = pos.x - g.x, pos.y - g.y, pos.z - g.z
	local n = C.GIVE_UP.nodes
	if now < g.until_t and dx * dx + dy * dy + dz * dz < n * n then return true end
	set[name] = nil
	return false
end

-- ---- the walk data ------------------------------------------------------------------

-- Column (x, z) of a floor's walk grid (grug_mapgen.nether.floor(k); the Expeditions'
-- four planes): its feet row and clearance, or nil off the grid or without a walking
-- cell.
function C.grid_feet(f, x, z)
	local gx, gz = x - f.x0, z - f.z0
	if gx < 0 or gz < 0 or gx >= f.sx or gz >= f.sz then return nil end
	local i = gz * f.sx + gx + 1
	local h = f.grid:byte(i)
	if not h or h == 255 then return nil end
	return f.base_y + h, f.grid:byte(2 * f.sx * f.sz + i)
end

-- Up to `n` spots for a pack round `pos` (feet): walking cells within `spread`, their
-- feet within three rows of pos's (a floor with relief), room round them (clearance 2), none `avoid(p)` refuses,
-- the nearest first and two nodes apart. Deterministic.
function C.spawn_cells(f, pos, n, spread, avoid)
	local cells = {}
	for dz = -spread, spread do
		for dx = -spread, spread do
			local x, z = pos.x + dx, pos.z + dz
			local y, clear = C.grid_feet(f, x, z)
			if y and clear and clear >= 2 and abs(y - pos.y) <= 3 then
				local p = {x = x, y = y, z = z}
				if not (avoid and avoid(p)) then
					cells[#cells + 1] = {p = p, d = dx * dx + dz * dz}
				end
			end
		end
	end
	table.sort(cells, function(a, b)
		if a.d ~= b.d then return a.d < b.d end
		if a.p.x ~= b.p.x then return a.p.x < b.p.x end
		return a.p.z < b.p.z
	end)
	local out = {}
	for _, c in ipairs(cells) do
		local apart = true
		for _, q in ipairs(out) do
			if abs(q.x - c.p.x) < 2 and abs(q.z - c.p.z) < 2 then apart = false end
		end
		if apart then out[#out + 1] = c.p end
		if #out >= n then break end
	end
	return out
end

-- The walking cell for one body at pos (feet): its own column, else the nearest within
-- two nodes, or nil.
function C.snap(f, pos)
	local best, best_d
	for dz = -2, 2 do
		for dx = -2, 2 do
			local y = C.grid_feet(f, pos.x + dx, pos.z + dz)
			local d = dx * dx + dz * dz
			if y and abs(y - pos.y) <= 4 and (not best_d or d < best_d) then
				best, best_d = {x = pos.x + dx, y = y, z = pos.z + dz}, d
			end
		end
	end
	return best
end

-- Whether a pos keeps `margin` outside every cloud of the list ({x, y, z, r}).
function C.outside_clouds(clouds, p, margin)
	for _, c in ipairs(clouds) do
		local dx, dy, dz = p.x - c.x, p.y - c.y, p.z - c.z
		local r = c.r + margin
		if dx * dx + dy * dy + dz * dz <= r * r then return false end
	end
	return true
end

-- ---- the reward and the reset -------------------------------------------------------

C.COIN = "grug_mobs:branded_coin"
-- Player meta: the Nether's number at which this character took the Cradleback's item.
C.LOOT_KEY = "grug_mobs:nether_brood_loot"
-- grug_mobs' mod storage: the places' respawn times (os.time seconds), by place id.
C.DUE_KEY = "nether_due"

-- Whether a character whose meta holds `stored` takes the item at Nether number
-- `applied` (grug_core.nether_reset.applied).
function C.loot_due(stored, applied)
	return stored ~= tostring(applied)
end

-- The clears (upgrade contract §6.2-§6.4): the respawn times with the world part of a
-- Nether reset (a full map reset raises the same number), the item's record with a
-- character that catches up (moved out of the band or where it stands).
function C.install_reset(nether_reset, storage)
	nether_reset.clear("grug_mobs:nether", function()
		storage:set_string(C.DUE_KEY, "")
	end)
	nether_reset.register_on_relocate(function(player)
		local meta = player:get_meta()
		if meta:get_string(C.LOOT_KEY) ~= "" then
			meta:set_string(C.LOOT_KEY, "")
		end
	end)
end

-- The Cradleback's ledger id at a site of the current record; her credit id (the
-- boss-kill callbacks', one for every record and site).
function C.boss_id(record, site)
	return ("nether:%d:%s"):format(record or 0, tostring(site))
end
C.CREDIT_ID = "nether:cradleback"

return C
