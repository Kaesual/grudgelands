-- The Nether's first cast (Round 90 lane MOBS, round90-plan.md §2.2, §3.4, §4 MOBS;
-- docs/design/biomes_mobs.md "Round 90 the Nether's cast"): the numbers, the state machines and the placement
-- and reward rules of the Suturemaw (a worm at its vent), the Wickling (a small
-- runner that sets off gas) and the Cradleback (the worms' brood mother, an elite);
-- since Round 91 CAST (at the end of this file) also the Latchstone, the Bankbreaker
-- and the Stillvoice, and which family a place holds. Pure: no engine call, so
-- tools/r90_mobs and tools/r91_cast load it as it is; nether_mobs.lua and
-- nether_families.lua are the engine side.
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

-- Seconds a dead creature lies in its death clip's last pose before it is removed
-- (nether_mobs.lua nether_death; Round 91 DEATH, the user's findings 3 and 8 after the
-- joint test: mobs_redo removed a body at its clip's last frame, so a death read as
-- "simply gone").
C.DEATH_HOLD = 2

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
	lips = 0.16,       -- nodes the rim's heel and torn lips lie lower than the model draws them
	                   -- (its Heel bone moved down; Round 91 VENT, the user: "the spikes stick
	                   -- out of the ground"): of the seven lips' tips, 0.11 to 0.20 over the
	                   -- floor before, only the tallest three still reach it, the highest 0.04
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
	lane_start = 3,     -- an outer groove's head, nodes in front of her
	mid_start = 1,      -- the middle groove reaches back toward her to this column where the
	                    -- floor connects (Round 91 DEATH, the user's finding 2 after the joint
	                    -- test: from 3 nodes out a melee player was never in one) ...
	mid_front = 1.3,    -- ... and sweeps and is marked from her collision front: a player at her
	                    -- body in front (1.6 and more) stands in it, one hugging her flank does
	                    -- not (the review's finding 1); beside her (the outer grooves) nothing new;
	                    -- nearer on a bearing where a player stands flush nearer (C.near_front)
	flush_x = 1.25,     -- a player's middle flush against her body along world x (her box's 0.95,
	flush_z = 1.575,    -- the engine never turns a collision box, and his 0.3) and along z (1.275)
	lane_len = 8,       -- an outer groove's length in nodes (all three end lane_start +
	                    -- lane_len - 1 in front of her: the middle one is 11 long)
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
-- feet points from lane_start in front for at most lane_len nodes, cut at the first
-- column `height_at(x, z)` has no feet row for or whose row is more than one off the last
-- (a wall, a pit, a stair up or down more than a step); the middle one then reaches back
-- toward her, column by column down to mid_start, while the floor connects (a step of two,
-- a pillar or a pit in front of her ends that part only: it never cuts the groove short of
-- lane_start). `head` is a groove's first point, nodes in front of her. The floor is read,
-- never assumed flat. (fx, fz) is any horizontal unit vector: an aimed facing's points
-- lie between columns, and `height_at` rounds them to one.
function C.lanes(height_at, home, fx, fz)
	local B = C.CRADLEBACK
	local rx, rz = fz, -fx -- local +X for this facing
	local out = {}
	for index, lx in ipairs({-B.lane_gap, 0, B.lane_gap}) do
		local function at(k)
			local x, z = home.x + fx * k + rx * lx, home.z + fz * k + rz * lx
			return x, height_at(x, z), z
		end
		local points, last = {}, nil
		for k = B.lane_start, B.lane_start + B.lane_len - 1 do
			local x, y, z = at(k)
			if not y or (last and abs(y - last) > 1) then break end
			points[#points + 1] = {x = x, y = y, z = z}
			last = y
		end
		local head = B.lane_start
		if index == 2 and #points > 0 then
			local next_y = points[1].y
			for k = B.lane_start - 1, B.mid_start, -1 do
				local x, y, z = at(k)
				if not y or abs(y - next_y) > 1 then break end
				table.insert(points, 1, {x = x, y = y, z = z})
				head, next_y = k, y
			end
		end
		out[index] = {x = lx, head = head, points = points}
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

-- Where the middle groove's sweep and marks begin for a clutch aimed along (fx, fz): her
-- collision front (mid_front), or nearer where a player pushing into her along that line
-- stops nearer (her box is not turned with her: on an east or west bearing he stands flush
-- at 1.25), 0.05 inside it (Round 91 DEATH fix step 2).
function C.near_front(fx, fz)
	local B = C.CRADLEBACK
	local ax, az, d = abs(fx), abs(fz), math.huge
	if ax > 1e-9 then d = min(d, B.flush_x / ax) end
	if az > 1e-9 then d = min(d, B.flush_z / az) end
	return min(B.mid_front, d - 0.05)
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
-- points (its head `head` in front, lane_start when nil), and whether it is at the
-- groove's end.
function C.egg_along(n, t, head)
	local B = C.CRADLEBACK
	head = head or B.lane_start
	local last = max(0, n - 1)
	local d = t * B.egg_speed
	if d >= last then return head + last, true end
	return head + d, false
end

-- The part of a lit groove of `n` points from `head` (lane_start when nil) the poison
-- covers, nodes in front of her: its last pool_len points, half a node past each, never
-- nearer her than an outer groove's head (the middle groove's part at her body is swept,
-- never poisoned: where the poison lies stays as before Round 91 DEATH).
function C.pool_span(n, head)
	local B = C.CRADLEBACK
	head = head or B.lane_start
	return max(B.lane_start, head + max(0, n - B.pool_len)) - 0.5, head + n - 0.5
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
--
-- Round 91 CAST: with `site_of` (the layout's site by id: grug_mapgen.nether.site) a
-- pack place may hold one of the new families instead of Wicklings (C.pack_family, by
-- its cavern's type and a roll of its site and the Nether record), and a place of
-- interest that carries `creatures` (round91-plan.md §3: the POI design's record, written
-- by PLACES) replaces its cavern's packs and worms with its own (C.poi_places). Without
-- `site_of` the places are Round 90's. A family's place is {kind = "latch" | "brute" |
-- "voice", size, pos, yaw (its facing at rest, or nil)}. Round 91 MINIBOSS: such a place
-- of interest also holds the mini-boss its record names (C.held_place: kind "wardens",
-- "widow", "plumb", or "boss" for a Cradleback holding a nest) and a Worm Nest its brood
-- sacs (C.sac_places, kind "sac").
function C.places(placements, record, site_of)
	local out = {}
	local function add(kind, id, pl, notice, size)
		out[#out + 1] = {id = id, kind = kind, site = pl.site, pos = copy(pl.pos),
			notice = notice, size = size}
		return out[#out]
	end
	local nest, held = {}, {}
	for _, boss in ipairs(placements.bosses or {}) do
		add("boss", "brood:" .. boss.id, boss, C.CRADLEBACK.notice, 1)
		nest[boss.site] = true
	end
	if site_of then
		for _, poi in ipairs(placements.pois or {}) do
			if type(poi.creatures) == "table" and not nest[poi.site] then
				held[poi.site] = true
				for _, pl in ipairs(C.poi_places(poi)) do out[#out + 1] = pl end
				-- (Round 91 MINIBOSS) the mini-boss that holds it (C.held_place) and a Worm
				-- Nest's brood sacs (C.sac_places)
				local boss = C.held_place(poi)
				if boss then out[#out + 1] = boss end
				for _, pl in ipairs(C.sac_places(poi, record)) do out[#out + 1] = pl end
			end
		end
	end
	for _, pack in ipairs(placements.packs or {}) do
		if not held[pack.site] then
			local site = site_of and site_of(pack.site)
			local kind = site and C.pack_family(site.type, pack.site, record) or "pack"
			if kind == "pack" then
				add("pack", "pack:" .. pack.id, pack, pack.notice, pack.size or C.WICKLING.pack)
			else
				local size = kind == "voice" and ((pack.size or 0) >= C.STILLVOICE.pair and 2 or 1) or 1
				add(kind, kind .. ":" .. pack.id, pack, pack.notice, size)
			end
		end
	end
	for index, lurk in ipairs(placements.lurks or {}) do
		if not nest[lurk.site] and not held[lurk.site] then
			add("lurk", "lurk:" .. index, lurk, C.SUTUREMAW.notice, 1)
		end
	end
	return out, held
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
	-- (Round 91 MINIBOSS: the three new mini-bosses, the Worm Nest's sacs)
	if kind == "wardens" then return C.WARDENS.respawn end
	if kind == "widow" then return C.WIDOW.respawn end
	if kind == "plumb" then return C.PLUMB.respawn end
	if kind == "sac" then return C.SAC.respawn end
	if kind == "pack" then return C.WICKLING.respawn end
	if kind == "latch" then return C.LATCHSTONE.respawn end
	if kind == "brute" then return C.BANKBREAKER.respawn end
	if kind == "voice" then return C.STILLVOICE.respawn end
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
		-- (Round 91 MINIBOSS: each mini-boss's item has a key of its own, C.REWARDS)
		for _, key in ipairs(C.LOOT_KEYS) do
			if meta:get_string(key) ~= "" then
				meta:set_string(key, "")
			end
		end
	end)
end

-- The Cradleback's ledger id at a site of the current record; her credit id (the
-- boss-kill callbacks', one for every record and site).
function C.boss_id(record, site)
	return ("nether:%d:%s"):format(record or 0, tostring(site))
end
C.CREDIT_ID = "nether:cradleback"

-- ==== Round 91 CAST: the Latchstone, the Bankbreaker and the Stillvoice ===============
-- (round91-plan.md §4 CAST; the POI design's §3 to §5; the creature draft's mechanics;
-- the bodies and clips of tools/r91_model/HANDOVER.md, frames inclusive at 20 a second).
-- Level C.LEVEL, normal tier, one branded coin each, silent. The engine side is
-- nether_families.lua; where they stand is nether_places.lua's.

-- The timed boons the places give (PLACES owns them, round91-plan.md §3 "Boons"; these
-- are the status ids the cast reads, grug_core.get_status): Stone Ward halves the
-- Bankbreaker's gust, the Hall of Voices' boon breaks a Stillvoice's first draw.
C.STONE_WARD = "grug_nether:stone_ward"
C.VOICE_WARD = "grug_nether:voice_ward"

-- The Latchstone: a gargoyle perched as stone among the statues. Perched it is no
-- creature but its stone (nether_families.lua): no name tag, no health bar, nothing a
-- player can tell from the statue node at 3 nodes. A hit on the stone takes a quarter
-- and wakes it; so does a player who passed its plinth (came within `near`, in sight,
-- and walked on past `past`). Its warning: the wake (its slit lit, "!!" in its tag)
-- for `wake` seconds on its plinth, still stone; then it leaps and lands one body
-- length behind the player it woke for, its nape open for its landing; then it fights.
-- Without a target it walks home and turns to stone again.
C.LATCHSTONE = {
	hp_scale = 1,
	near = 5,          -- nodes (horizontal, feet within near_dy rows): at its plinth
	near_dy = 3,
	past = 6.5,        -- a player noted at its plinth who then stands this far off has passed
	forget = 16,       -- a noted player farther than this, or out of its sight, is forgotten
	watch = 0.25,      -- seconds between two looks of the stone
	ember = 4,         -- a player wielding a torch this close lights its slit (the torch tell)
	ember_every = 1,   -- checked once a second
	stone = 0.25,      -- perched and through its wake: a quarter of a hit
	wake = 1.5,        -- the warning: wake (90-96) and the stand loop on its plinth
	wake_clip = 0.3,
	leap = 0.4,        -- leap (97-105): off the plinth along an arc
	arc = 1.5,         -- the arc's top over the straight line, nodes
	behind = 1.5,      -- one body length behind the player
	land = 0.65,       -- land (106-119): the nape exposed
	nape = 1.5,        -- a hit's factor through its landing, from any side
	home = 5,          -- nodes from its perch where it walks the rest itself (the evade
	                   -- run ends within 4)
	perched = 0.6,     -- on its perch within this
	settle = 2,        -- seconds still there before it turns to stone again
	petrify = 0.6,     -- petrify (120-132), then the stone at its perch
	reach_dy = 12,     -- rows up or down it reaches (the Wickling's)
	respawn = 600,
}

-- The Bankbreaker: a winged demon that charges down a lane and gusts a strip in front of
-- him sideways. Between two moves `fight` seconds of ordinary blows; each move has its
-- warning (turned to his target where it stands, the lane or the strip marked on the
-- floor, "!!"), then his recovery (land: both knuckles down, a window of raised damage).
C.BANKBREAKER = {
	hp_scale = 1.5,
	fight = 6,
	charge_warn = 1.2,  -- the charge's warning; its last charge_start seconds the clip
	charge_start = 0.3, -- charge_start (99-105)
	charge_speed = 10,  -- nodes a second down the lane (the charge loop, 106-122)
	charge_from = 1, charge_len = 10, -- the lane: 1 to 10 nodes in front, read from the floor
	charge_past = 3,    -- the lane ends this far past his target (at most charge_len out)
	charge_half = 1.3,  -- the band a charge hits (his body 1.65 wide, a player's 0.6)
	charge_mult = 2,    -- its hit, times the level's damage, once a charge per player
	charge_throw = 2,   -- nodes he throws a player on down the lane (C.throw_end)
	charge_ward = 1,    -- under Stone Ward: half
	recover = 0.75,     -- land (139-154)
	raised = 1.5,       -- a hit's factor through a recovery, from any side
	gust_warn = 1.5,    -- the gust's warning
	gust = 0.8,         -- gust (123-138): the push at its frame 127
	gust_at = 0.2,
	strip_from = 0.5, strip_to = 5.5, strip_half = 2.5, -- the strip in front of him
	gust_mult = 1,
	gust_throw = 4,     -- nodes the gust throws a player toward his left (local -X)
	gust_ward = 2,      -- under Stone Ward: half
	-- A throw is a ride on the draw's carrier (C.throw), not a push: the real client
	-- brakes a push within half a node (Round 91 CAST's engine run: grug_core.push_player
	-- at 4.6 m/s moved a player 0.53 nodes, at 3.2 m/s 0.27), as the Round 90 prototype
	-- found for impulses; a carrier goes where it is sent, over a step of half a node, off
	-- an edge (it falls), and stops at a wall.
	throw_speed = 10,   -- nodes a second
	throw_arrive = 0.25,
	reach_dy = 12,
	respawn = 600,
}

-- The Stillvoice: a grave woman who draws a player to her and drains him. Between two
-- draws `rest` seconds of ordinary blows. She reaches for a player of her fight who keeps
-- off (`reach_min` to `range`; her target first, else the farthest). Her warning: her
-- palm pales (motes at it), "!!", a warning line naming him, for `warn` seconds; then,
-- while she still sees him,
-- she draws him up to `pull` nodes toward her through a carrier he is attached to
-- (Round 90 §2 item 3, the prototype's carrier), for at most `hold` seconds. A hit on
-- her by a companion (any other player) during the warning or the draw breaks it, and
-- so does her sight line; a draw that ran out (its time, or he arrived) ends in her
-- drain: a pulse of `drain_mult` of her hit on him, healing her by `drain_mult` of her
-- hit.
C.STILLVOICE = {
	hp_scale = 0.8,
	pair = 4,           -- an ordinary cavern's pack of this many or more becomes two of her
	rest = 6,
	range = 12,         -- she reaches for a player this close, in sight, riding nothing,
	reach_min = 3,      -- who keeps at least this far off (one at her side gets her blows)
	warn = 1.5,
	draw_clip = 0.3,    -- draw (105-110), then draw_hold (111-135) while he is drawn
	pull = 3,           -- nodes at most
	speed = 3,          -- nodes a second
	settle = 1,         -- the carrier slows within this of the draw's end
	arrive = 0.3,       -- and has arrived within this
	near = 1.5,         -- never drawn closer to her than this
	hold = 1.5,         -- the draw lasts at most this long
	release = 0.55,     -- release (136-147)
	drain = 0.65,       -- drain (148-161): the pulse at its frame 152
	drain_at = 0.2,
	drain_mult = 2,
	reach_dy = 12,
	respawn = 600,
}

-- The Bankbreaker's cycle (C.cycle_step; the charge's time is set at its entry from its
-- lane's length).
do
	local K = C.BANKBREAKER
	C.BRUTE_PHASES = {
		{"fight", K.fight}, {"charge_warn", K.charge_warn}, {"charge", 1}, {"recover", K.recover},
		{"fight", K.fight}, {"gust_warn", K.gust_warn}, {"gust", K.gust}, {"recover", K.recover},
	}
	C.BRUTE_WARNINGS = {charge_warn = true, gust_warn = true}
end

-- A hit's factor (ONE HIT BOX, plan §3.4): the Latchstone's stone and nape, the
-- Bankbreaker's recovery. `phase` the creature's phase, nil for none.
function C.latch_factor(phase)
	local L = C.LATCHSTONE
	if phase == "wake" then return L.stone end
	if phase == "land" then return L.nape end
	return 1
end
function C.brute_factor(phase)
	return phase == "recover" and C.BANKBREAKER.raised or 1
end

-- One look of a perched Latchstone at a player: `noted` its set of players at its plinth
-- (by name), `d` the player's horizontal distance from its perch, `dy` the rows between
-- their feet, `sight` whether it sees him. True when he passed it: it wakes for him.
function C.latch_look(noted, name, d, dy, sight)
	local L = C.LATCHSTONE
	if not sight or d > L.forget then
		noted[name] = nil
		return false
	end
	if d <= L.near and abs(dy) <= L.near_dy then
		noted[name] = true
		return false
	end
	if noted[name] and d >= L.past then
		noted[name] = nil
		return true
	end
	return false
end

-- The point one body length behind a player at `pp` looking along `look` (his
-- horizontal look, radians: 0 is +Z, core.yaw_to_dir).
function C.behind(pp, look)
	local d = C.LATCHSTONE.behind
	return {x = pp.x + sin(look) * d, y = pp.y, z = pp.z - cos(look) * d}
end

-- Where a leap toward the point `b` behind a player at `pp` (feet row `fy`) may land: the
-- walking cell of floor grid `f` nearest `b` within two nodes, its feet within one row of
-- his, two rows clear (the body 1.65 high), and not his own column (at least 0.8 from
-- him). nil: no standing cell, no leap.
function C.landing_cell(f, b, pp, fy)
	local bx, bz = floor(b.x + 0.5), floor(b.z + 0.5)
	local best, best_d
	for dz = -2, 2 do
		for dx = -2, 2 do
			local x, z = bx + dx, bz + dz
			local y, clear = C.grid_feet(f, x, z)
			local px, pz = x - pp.x, z - pp.z
			if y and clear and clear >= 2 and abs(y - fy) <= 1 and px * px + pz * pz >= 0.64 then
				local d = (x - b.x) * (x - b.x) + (z - b.z) * (z - b.z)
				if not best_d or d < best_d then best, best_d = {x = x, y = y, z = z}, d end
			end
		end
	end
	return best
end

-- A point `frac` (0..1) along the leap from `a` to `b`: the straight line and an arc of
-- `arc` nodes over it.
function C.arc(a, b, frac)
	local f = max(0, min(1, frac))
	local up = 4 * C.LATCHSTONE.arc * f * (1 - f)
	return {x = a.x + (b.x - a.x) * f, y = a.y + (b.y - a.y) * f + up, z = a.z + (b.z - a.z) * f}
end

-- The lane of a charge (or any straight run) in front of `home` facing (fx, fz): feet
-- points one node apart from `from` to `from + len - 1` nodes out, cut at the first column
-- `height_at(x, z)` has no feet row for or whose row is more than one off the last (as
-- C.lanes reads the floor).
function C.lane(height_at, home, fx, fz, from, len)
	local points, last = {}, nil
	for k = from, from + len - 1 do
		local x, z = home.x + fx * k, home.z + fz * k
		local y = height_at(x, z)
		if not y or (last and abs(y - last) > 1) then break end
		points[#points + 1] = {x = x, y = y, z = z}
		last = y
	end
	return points
end

-- How many nodes of lane a charge at a target `d` nodes off runs: through him and
-- charge_past beyond, at least 3, at most charge_len.
function C.charge_len(d)
	local K = C.BANKBREAKER
	return max(3, min(K.charge_len, floor(d + K.charge_past + 0.5) - K.charge_from + 1))
end

-- Whether a body at (along, lateral) (C.lane_frame) is in the gust's strip.
function C.in_strip(along, lateral)
	local K = C.BANKBREAKER
	return along >= K.strip_from and along <= K.strip_to and abs(lateral) <= K.strip_half
end

-- The gust's throw for a Bankbreaker facing (fx, fz): the direction toward his left
-- (local -X; his raised wrist is on his right) and how far (`warded`: under Stone Ward,
-- half).
function C.gust_throw(fx, fz, warded)
	local K = C.BANKBREAKER
	return {x = -fz, z = fx}, warded and K.gust_ward or K.gust_throw
end

-- How far along the floor a body at `from` may be carried in the direction (ux, uz), at
-- most `travel` nodes: the floor (`height_at`, the walk data: a column with no walking
-- cell is lava, a liquid, a hole, a chasm, a wall or the air beside a bridge or gallery)
-- sampled every half node from the body's own column, cut half a node before the first
-- column with no feet row or a row more than one off the last (a step of two, a drop off
-- a deck), so the body stays whole on the last good ground. The end {x, y, z} (y its feet
-- row) and the distance, or nil when less than half a node is left (or the body stands
-- on no walking cell).
function C.floor_end(height_at, from, ux, uz, travel)
	if travel < 0.5 then return nil end
	local last = height_at(from.x, from.z)
	if not last then return nil end
	local best, best_d, prev, prev_d
	local s = 0.5
	while s <= travel + 1e-9 do
		local x, z = from.x + ux * s, from.z + uz * s
		local y = height_at(x, z)
		if not y or abs(y - last) > 1 then
			-- cut: half a node back, so his body stays whole on the last good column
			best, best_d = prev, prev_d
			break
		end
		prev, prev_d = best, best_d
		best, best_d, last = {x = x, y = y, z = z}, s, y
		s = s + 0.5
	end
	if not best then return nil end
	return best, best_d
end

-- Where a throw of `dist` nodes along `dir` (a horizontal unit vector) takes a player at
-- `pp` (feet row in `pp.y`), bounded by the floor (C.floor_end), and how long its carrier
-- may take (the distance at throw_speed, and a margin); nil when he cannot be thrown at
-- least half a node.
function C.throw_end(height_at, pp, dir, dist)
	local K = C.BANKBREAKER
	local to, d = C.floor_end(height_at, pp, dir.x, dir.z, dist)
	if not to then return nil end
	return to, d / K.throw_speed + 0.4, d
end

-- Where a draw takes a player at `from` toward a Stillvoice at `her`: along the floor
-- (C.floor_end: never over a hole, lava, water, a chasm or through a wall) for at most
-- `pull` nodes and never closer to her than `near`. The end and the distance, or nil when
-- he cannot be drawn at all.
function C.draw_end(height_at, from, her)
	local S = C.STILLVOICE
	local dx, dz = her.x - from.x, her.z - from.z
	local d = sqrt(dx * dx + dz * dz)
	if d < 1e-6 then return nil end
	return C.floor_end(height_at, from, dx / d, dz / d, min(S.pull, d - S.near))
end

-- The carrier's velocity toward the draw's end (the prototype's: `speed`, slowing within
-- `settle`, nothing inside `arrive`; the draw's by default), its vertical speed kept
-- (gravity), and the distance.
function C.pull_velocity(pos, vy, to, speed, settle, arrive)
	local S = C.STILLVOICE
	speed, settle, arrive = speed or S.speed, settle or S.settle, arrive or S.arrive
	local dx, dz = to.x - pos.x, to.z - pos.z
	local d = sqrt(dx * dx + dz * dz)
	if d <= arrive then return {x = 0, y = vy, z = 0}, d end
	local s = speed
	if d < settle then s = s * d / settle end
	return {x = dx / d * s, y = vy, z = dz / d * s}, d
end

-- Why a draw ends now, or nil: a companion's hit (`broken`), her sight line, the end
-- reached (`d` from it), its time (`t` since it began). "arrived" and "timer" end in her
-- drain, the others do not.
function C.draw_released(t, d, sight, broken)
	if broken then return "broken" end
	if sight == false then return "sight" end
	if d <= C.STILLVOICE.arrive then return "arrived" end
	if t >= C.STILLVOICE.hold then return "timer" end
	return nil
end
function C.drains(reason)
	return reason == "arrived" or reason == "timer"
end

-- ---- where the families stand -------------------------------------------------------

-- A whole number's roll in [0, 1) from a site, the Nether record and a salt: the same on
-- every start of one layout (the places are read again at each start).
function C.roll(site, record, salt)
	local h = ((tonumber(site) or 0) * 7919 + (record or 0) * 104729 + (salt or 0) * 613) % 1000003
	h = (h * 48271 + 11) % 2147483647
	h = (h * 48271 + 11) % 2147483647
	return (h % 10007) / 10007
end

-- What an ordinary cavern's pack place holds, by its cavern's type: {kind, share} in
-- order, the first whose running share passes the cavern's roll. Proposals (the user
-- tunes after playing): Wicklings stay the most common company of the worms (ruling 16);
-- the grottos are theirs (gas); no Bankbreaker in a chasm cavern (a gust beside a chasm's
-- edge could throw a player to his death) and none at a statue gallery's centre (the
-- Latchstones' place); a lake's shore holds no shooter (the user's answer of 2026-12-01,
-- round91-plan.md §2.6 item 6): none of the three shoots.
C.PACK_FAMILIES = {
	plain = {{"pack", 0.4}, {"voice", 0.3}, {"brute", 0.3}},
	worm_field = {{"pack", 0.6}, {"brute", 0.4}},
	chasm = {{"pack", 0.6}, {"voice", 0.4}},
	poison_lake = {{"pack", 0.7}, {"brute", 0.3}},
}

function C.pack_family(site_type, site, record)
	local list = C.PACK_FAMILIES[site_type]
	if not list then return "pack" end
	local r, run = C.roll(site, record, 1), 0
	for _, e in ipairs(list) do
		run = run + e[2]
		if r < run then return e[1] end
	end
	return list[#list][1]
end

-- A place of interest's own creatures (the POI design's record, `creatures`: `packs` and
-- `lurks` in the layout's shapes, and `families`, each entry one creature {family =
-- "latchstone" | "bankbreaker" | "stillvoice", pos = {x, y, z} (feet, on a walking cell),
-- facing = {x, z} (optional: the direction it faces at rest)}). Each family entry is a
-- place of its own (size 1). Unknown families are skipped.
C.FAMILY_KIND = {latchstone = "latch", bankbreaker = "brute", stillvoice = "voice"}
function C.poi_places(poi)
	local out, cr = {}, poi.creatures
	local tag = "poi:" .. tostring(poi.id or poi.site) .. ":"
	for i, pack in ipairs(cr.packs or {}) do
		out[#out + 1] = {id = tag .. "pack:" .. i, kind = "pack", site = poi.site, pos = copy(pack.pos),
			notice = pack.notice or 16, size = pack.size or C.WICKLING.pack}
	end
	for i, lurk in ipairs(cr.lurks or {}) do
		out[#out + 1] = {id = tag .. "lurk:" .. i, kind = "lurk", site = poi.site, pos = copy(lurk.pos),
			notice = C.SUTUREMAW.notice, size = 1}
	end
	for i, e in ipairs(cr.families or {}) do
		local kind = C.FAMILY_KIND[e.family]
		if kind and type(e.pos) == "table" then
			local f = e.facing
			out[#out + 1] = {id = tag .. kind .. ":" .. i, kind = kind, site = poi.site,
				pos = copy(e.pos), size = 1, notice = 16,
				yaw = type(f) == "table" and (f.x ~= 0 or f.z ~= 0) and C.yaw_of(f.x, f.z) or nil}
		end
	end
	return out
end

-- The distance from feet at (x, y, z) to the hall's calm zone (layout.calm.zone; the
-- generator's N.calm_dist, feet to feet).
function C.calm_dist(zone, x, y, z)
	local dx = max(zone.x1 - x, 0, x - zone.x2)
	local dz = max(zone.z1 - z, 0, z - zone.z2)
	local dy = max(zone.y1 - y, 0, y - zone.y2)
	return sqrt(dx * dx + dy * dy + dz * dz)
end

-- An ordinary statue gallery's Latchstones: `n` perches beside its statues (`pillars`:
-- the 2 x 2 brimstone pillars the cavern owns, {x1, x2, z1, z2}), each on the walking
-- cell round its pillar nearest the cavern's centre (feet within one row of the centre's,
-- three rows clear), facing the centre; none within 2 nodes of `avoid` spots (its worms)
-- or within `calm` of the hall's calm zone. The pillars are taken in the order of a roll
-- of the site (deterministic). {x, y, z, yaw}.
C.GALLERY_PERCHES = 2
function C.gallery_perches(site, pillars, f, avoid, zone, calm, record)
	local order = {}
	for i, p in ipairs(pillars) do
		order[#order + 1] = {p = p, r = C.roll(site.id, record, 10 + i)}
	end
	table.sort(order, function(a, b) return a.r < b.r end)
	local out = {}
	for _, o in ipairs(order) do
		if #out >= C.GALLERY_PERCHES then break end
		local p, best, best_d = o.p, nil, nil
		for z = p.z1 - 1, p.z2 + 1 do
			for x = p.x1 - 1, p.x2 + 1 do
				if x < p.x1 or x > p.x2 or z < p.z1 or z > p.z2 then
					local y, clear = C.grid_feet(f, x, z)
					local dx, dz = x - site.x, z - site.z
					local d = dx * dx + dz * dz
					local ok = y and clear and clear >= 3 and abs(y - site.y) <= 1
					for _, a in ipairs(avoid or {}) do
						if ok and abs(a.x - x) <= 2 and abs(a.z - z) <= 2 then ok = false end
					end
					for _, q in ipairs(out) do
						if ok and abs(q.x - x) <= 2 and abs(q.z - z) <= 2 then ok = false end
					end
					if ok and zone and C.calm_dist(zone, x, y, z) < calm then ok = false end
					if ok and (not best_d or d < best_d) then best, best_d = {x = x, y = y, z = z}, d end
				end
			end
		end
		if best then
			best.yaw = atan2(-(site.x - best.x), site.z - best.z)
			out[#out + 1] = best
		end
	end
	return out
end

-- ==== Round 91 MINIBOSS: the Lintel Wardens, the Widow of Echoes, the Plumb Collector ====
-- (round91-plan.md §4 MINIBOSS; the creature draft's mechanics, tools/r90_nether_draft;
-- the bodies and clips of tools/r91_model/HANDOVER.md, frames inclusive at 20 a second).
-- Elite encounters of level C.LEVEL like the Cradleback: her reward (ten branded coins to
-- each credited player, an item once per character and Nether reset), her respawn (30
-- minutes). Each holds the one place of its family a layout gives it (the user's Q6: the
-- layout's `pois[i].boss` and `spots.boss`, Round 91 PLACES); the Cradleback holds a Worm
-- Nest the same way and keeps her ordinary sites. The engine side is
-- nether_minibosses.lua; where they stand and their reward nether_places.lua.

-- The Lintel Wardens: a pair of gargoyles facing each other across the room's aisle, one
-- encounter. Their seam: the sender's keystone lights and an amber seam joins the two
-- across the aisle (`warn`, marked on the floor along both edges of its band, "!!" in the
-- sender's tag, a warning line), then hardens into a damaging lintel for `hard` seconds:
-- every `tick` it hits every player whose feet stand in its band (a body does not stop
-- it: a third player in the line is hit too), then breaks. Rock between them: no seam.
-- Only the sender's throat is soft through it (`soft`), the receiver's keystone covered
-- (`covered`); the next seam the other one sends. When either falls the seam ends at
-- once and the survivor fights on alone, no seam. Both go home together, and a fallen
-- twin comes back with the survivor's reset (no reward was paid: the pair pays when the
-- second falls).
C.WARDENS = {
	hp_scale = 1.1,     -- each (of a level-65 elite's health): the pair 2.2, the Cradleback 2
	apart = 3,          -- nodes either side of the room's middle, across its aisle
	first = 6,          -- seconds of fight before the first seam
	every = 12,         -- seconds from one seam's start to the next
	warn = 2,           -- the seam's warning (seam_send / seam_receive loops)
	hard = 3,           -- the lintel's life
	tick = 0.5,         -- a hit every half second on every player in its band,
	tick_mult = 1,      -- times the level's damage (an elite's)
	half = 0.9,         -- the band's half width at the feet (a player's 0.3 and the seam's 0.6)
	eye = 2.2,          -- the seam's height over their feet (the arch tips at 2.6)
	min_len = 2, max_len = 14, -- nodes between them for a seam
	soft = 1.5,         -- the sender's soft throat through the seam
	covered = 0.5,      -- the receiver's keystone covered
	seam_break = 0.6,   -- seam_break (171-183): the arch kicks back
	reach_dy = 12,
	leash = 20,
	respawn = 1800,
	line = "The Lintel Wardens join their seam. Step out of the line between them.",
}

-- The Widow of Echoes: a Stillvoice's matron. Her draw is the Stillvoice's (C.STILLVOICE:
-- warning, the carrier, `pull` nodes along the floor, the releases); then her trick, the
-- echo: one side mask turns toward a second aisle and glows (`echo_warn`, "!!", a warning
-- line naming the player), then casts the same brief draw from its own eye (the mask's
-- socket, `masks`), so a pillar between that mask and the player breaks it as it breaks
-- her own line; a companion's hit on her (the lit face: one hit box) breaks it too. At
-- most one draw lives at a time. Then she folds the ruff (`fold`): a hit deals `raised`.
-- A draw that ran out drains as the Stillvoice's; the echo ends in the fold, no drain.
C.WIDOW = {
	hp_scale = 2,
	rest = 7,           -- seconds of blows between two cycles
	warn = 1.5, draw_clip = 0.3, release = 0.55, drain = 0.65, drain_at = 0.2, drain_mult = 2,
	echo_warn = 2,      -- the mask turned and lit
	fold = 1,           -- fold (200-220): the ruff folds, her recovery
	raised = 1.5,       -- a hit's factor through the fold
	-- the echo masks' eyes, object-local nodes at the final size (the handover's sockets)
	masks = {r = {x = 1.26, y = 1.83, z = -0.56}, l = {x = -1.26, y = 1.83, z = -0.56}},
	reach_dy = 12,
	respawn = 1800,
	line = "The Widow of Echoes reaches for %s.",
	echo_line = "A mask of the Widow turns toward %s.",
}

-- The Plumb Collector: the Bankbreaker's elder with a brass weight. His gust is the
-- Bankbreaker's (C.BANKBREAKER's strip and throw: never off a deck or into a hazard, half
-- under Stone Ward). His weight: he lowers it over a player of his fight (the farthest in
-- his sight within `reach` who stands within `room` of his home): its shadow marks the floor (`shadow` nodes round the cell,
-- a warning line naming the player) while he rises on his wings (`lift`, the model's
-- fixed 2.89-node drop, less where the room's rows do not allow it) and hangs the weight
-- over the mark for `mark` seconds; then it drops (the beat `drop_at` into plumb_drop) and
-- strikes every player in the shadow once (`drop_mult`); he hauls it back (`haul`, a hit
-- deals `raised`) and comes down (`land`). The weight never moves a player. On a Bone
-- Bridge he holds its islet (the generator built no stand: the drop falls from his own
-- height onto the islet's floor, nether-generator.md).
C.PLUMB = {
	hp_scale = 2.2,
	gust_first = 5, gust_every = 16,
	plumb_first = 12, plumb_every = 16,
	gap = 4,            -- the kit's gap: a drop and a gust at least 4 s apart (the draft)
	mark = 2,           -- plumb_mark (155-175): the weight held still over the shadow
	rise = 0.5,         -- he lifts over the mark's first half second
	lift = 2.89,        -- the weight tip hangs this far under his feet at the drop's beat
	body = 3.05,        -- his height (the rows he needs over the lift)
	rows = 7,           -- the rows of air read over his spot (7 give the whole lift)
	drop = 0.4,         -- plumb_drop (176-184)
	drop_at = 0.25,     -- the weight lands at its frame 181
	haul = 1.1,         -- plumb_haul (185-207)
	land = 0.75,        -- land (139-154): down again
	shadow = 1.5,       -- nodes round the marked cell (one body width out of it is safe)
	drop_mult = 4,      -- the weight's hit, times the level's damage (an elite's)
	raised = 1.5,       -- a hit's factor through the haul
	reach = 16,         -- he marks a player of his fight this far at most,
	room = 9,           -- who stands within this of his home (his islet's 6 and its level spans)
	weight = {x = 2.112, z = 0.6}, -- the weight tip, object-local at the drop's beat
	reach_dy = 12,
	respawn = 1800,
	line = "The Plumb Collector lowers his weight over %s.",
}

-- The Worm Nest's brood sacs (the POI design §7; PLACES left them, `spots.sacs`): a sac is
-- a small creature that never attacks or moves, a third of a Wickling's health, and pays
-- nothing (the user after Round 91 WIRE: "a danger, not a reward"; nether_places.lua: no
-- drop, no coin, no experience, no credit, nor does the worm it becomes).
-- From a player's arrival at the nest (within `arrive` nodes, `arrive_dy` rows) each sac
-- ripens in its own time (`ripen`, drawn per sac); its last `warn` seconds it pulses fast
-- and shows "!!"; then it sinks into the nest's nearest free vent and a new Suturemaw lies
-- buried there (a worm like every other: its field breaks out when a player wakes one), at
-- most `cap` worms a nest; at the cap a ripe sac waits. Nobody at the nest for `forget`
-- seconds: its clock stops, and the next arrival starts it again. A sac comes back
-- `respawn` seconds after it burst or ripened; a risen worm never comes back. (Round 91 WIRE,
-- the user's words of 2026-12-01: "the eggs should ripen faster while players are near", the
-- coordinator's default 20 to 30 s, was 45 to 75, the user's "good" after WIRE; a killed sac
-- back after five minutes, was 30; the stages scale with the span: C.sac_state. Round 91 NEST,
-- the user: "raise the number of sacs and the number of worms allowed at most a little, so
-- that players get real problems if they do not destroy the sacs": the coordinator's default,
-- about half more, the cap 9, was 6; the sacs a nest are the generator's, layout.lua N.NEST,
-- seven or eight, was three to five, and its vents grow with the cap.)
C.SAC = {
	hp_scale = 0.2,     -- a third of the Wickling's 0.6
	ripen = {20, 30},   -- seconds from the arrival (or the sac's own filling, if later)
	warn = 6,
	hatch = 1.05,       -- ripe, it opens this long before it sinks into the vent: the mesh's
	                    -- `hatch` clip, frames 75 to 95 at 20 fps (its open husk shown at the end)
	arrive = 16, arrive_dy = 6,
	forget = 5,
	cap = 9,            -- worms a nest at most (its field's places not gone; layout.lua N.NEST.vents)
	respawn = 300,
}

-- THE SAC'S STATES (Round 91 DEATH, the user's finding 1 after the joint test: a player
-- must see at a glance that a sac lives and how near it is to ripening). Each state names
-- the clip of the sac's mesh it plays (the art lane's brood sac, wired by Round 91 WIRE:
-- `idle` a slow breath, loops; `ripe` a quick pulse, loops; `hatch` it opens, ends open; `die`
-- it collapses, ends collapsed; tools/r91_art/HANDOVER.md), its skin (`ripe`: the amber
-- warning skin, from the warning on; `base` the brood sac's own; nil: as it was, a killed sac
-- keeps the skin it died in) and the clip's frames a second (`fps`: the breath quickens toward
-- its time, 6 s a breath dormant, 3 s young as drawn, 2 s swollen; the other clips as drawn).
-- nether_minibosses.lua shows a state only when it changes.
--   dormant  nobody at the nest: its clock stands (it starts again at the next arrival)
--   young    the clock runs, its first two thirds
--   swollen  its last third before its warning
--   ripe     its last `warn` seconds (also while it waits at the cap or for a free vent)
--   hatch    ripe: it opens, then sinks into its vent (NP.ripen)
--   die      killed: it collapses and lies C.DEATH_HOLD seconds
C.SAC_LOOK = {
	dormant = {clip = "idle", skin = "base", fps = 10},
	young = {clip = "idle", skin = "base", fps = 20},
	swollen = {clip = "idle", skin = "base", fps = 30},
	ripe = {clip = "ripe", skin = "ripe", fps = 20},
	hatch = {clip = "hatch", skin = "ripe", fps = 20},
	die = {clip = "die", fps = 20},
}

-- The state of a living sac (its look) at `now` (seconds): `at` when it ripens (C.ripe_at,
-- nil while the clock stands), `ripen` its whole time, `hatching` whether it opens now.
function C.sac_state(at, now, ripen, hatching)
	if hatching then return "hatch" end
	if not at then return "dormant" end
	local left = at - now
	if left <= C.SAC.warn then return "ripe" end
	if left <= C.SAC.warn + (ripen - C.SAC.warn) / 3 then return "swollen" end
	return "young"
end

-- The mini-bosses' credit ids and rewards (grug_mobs.register_on_boss_kill): ten coins to
-- each credited player, and an item of the boss-drop band once per character and Nether
-- reset, under a key of each family's own (so each mini-boss gives its own item).
C.CREDIT_OF = {boss = C.CREDIT_ID, wardens = "nether:lintel_wardens",
	widow = "nether:widow_of_echoes", plumb = "nether:plumb_collector"}
C.REWARDS = {
	[C.CREDIT_ID] = {key = C.LOOT_KEY},
	["nether:lintel_wardens"] = {key = "grug_mobs:nether_wardens_loot"},
	["nether:widow_of_echoes"] = {key = "grug_mobs:nether_widow_loot"},
	["nether:plumb_collector"] = {key = "grug_mobs:nether_plumb_loot"},
}
C.LOOT_KEYS = {}
for _, r in pairs(C.REWARDS) do
	r.coins, r.ilvl, r.gold = C.CRADLEBACK.coins, C.CRADLEBACK.loot_ilvl, C.CRADLEBACK.loot_gold
	C.LOOT_KEYS[#C.LOOT_KEYS + 1] = r.key
end
table.sort(C.LOOT_KEYS)

-- A held place's mini-boss by its family (the layout's `boss`) and the place kinds that
-- are mini-bosses.
C.HELD_KIND = {cradleback = "boss", lintel_wardens = "wardens", widow_of_echoes = "widow",
	plumb_collector = "plumb"}
C.MINIBOSS = {boss = true, wardens = true, widow = true, plumb = true}

-- The mini-boss that holds a place of interest (`poi.boss`, `poi.spots.boss`), or nil: its
-- place {id, kind, site, pos (feet: the room's middle), size (the Wardens two), yaw and
-- facing (the room's), held = the place of interest's id}.
function C.held_place(poi)
	local kind = C.HELD_KIND[poi.boss]
	local sp = poi.spots and poi.spots.boss
	if not (kind and type(sp) == "table" and sp.x) then return nil end
	local f = type(sp.facing) == "table" and sp.facing or {x = 0, z = 1}
	return {id = "poi:" .. tostring(poi.id or poi.site) .. ":" .. kind, kind = kind, site = poi.site,
		pos = {x = sp.x, y = sp.y, z = sp.z}, size = kind == "wardens" and 2 or 1,
		notice = C.CRADLEBACK.notice, yaw = C.yaw_of(f.x, f.z), facing = {x = f.x, z = f.z},
		held = poi.id}
end

-- The Wardens' two spots round the room's middle `pos` facing (fx, fz): `apart` nodes to
-- either side across the aisle (local +X and -X).
function C.pair_spots(pos, facing, apart)
	local rx, rz = facing.z, -facing.x
	apart = apart or C.WARDENS.apart
	return {x = pos.x - rx * apart, y = pos.y, z = pos.z - rz * apart},
		{x = pos.x + rx * apart, y = pos.y, z = pos.z + rz * apart}
end

-- Whether feet at `p` stand in the seam's band between the Wardens' feet `a` and `b`
-- (horizontally within `half` of the segment, its ends included; the feet between a row
-- under the lower one and the seam's height over the higher).
function C.on_seam(a, b, p, half)
	half = half or C.WARDENS.half
	local lo, hi = min(a.y, b.y) - 1, max(a.y, b.y) + C.WARDENS.eye
	if p.y < lo or p.y > hi then return false end
	local dx, dz = b.x - a.x, b.z - a.z
	local len2 = dx * dx + dz * dz
	if len2 < 1e-9 then return false end
	local t = ((p.x - a.x) * dx + (p.z - a.z) * dz) / len2
	if t < 0 or t > 1 then return false end
	local ex, ez = p.x - (a.x + t * dx), p.z - (a.z + t * dz)
	return ex * ex + ez * ez <= half * half
end

-- A hit's factor on a Warden (ONE HIT BOX): its role in the seam running now ("send",
-- "receive" or nil).
function C.warden_factor(role)
	if role == "send" then return C.WARDENS.soft end
	if role == "receive" then return C.WARDENS.covered end
	return 1
end

-- An object-local offset `o` of a body at `pos` turned by `yaw`, in the world (the
-- meshes face +Z; local +X is (cos yaw, sin yaw)).
function C.at_offset(pos, yaw, o)
	local c, s = cos(yaw), sin(yaw)
	return {x = pos.x + o.x * c - o.z * s, y = pos.y + (o.y or 0), z = pos.z + o.x * s + o.z * c}
end

-- Which of the Widow's masks looks toward a player at pp: the one on his side ("r" for
-- local +X).
function C.echo_side(yaw, pos, pp)
	return C.local_x(yaw, pos, pp) >= 0 and "r" or "l"
end

-- A hit's factor on the Widow: her fold, else whole.
function C.widow_factor(phase)
	return phase == "fold" and C.WIDOW.raised or 1
end

-- Where the Plumb Collector stands (feet, before his lift) so that his weight hangs over
-- `mark` when he faces along `yaw`.
function C.plumb_stand(mark, yaw)
	local w = C.PLUMB.weight
	local o = C.at_offset({x = 0, y = 0, z = 0}, yaw, {x = w.x, y = 0, z = w.z})
	return {x = mark.x - o.x, y = mark.y, z = mark.z - o.z}
end

-- How far he lifts over feet with `rows` rows of air over them: the model's drop where his
-- body fits over it, less where it does not, never below 0.
function C.plumb_lift(rows)
	local P = C.PLUMB
	if not rows then return 0 end
	return max(0, min(P.lift, rows - P.body - 0.2))
end

-- Whether feet at `p` stand in the weight's shadow round `mark` (feet within a row and a
-- half of it).
function C.in_shadow(mark, p)
	local dx, dz = p.x - mark.x, p.z - mark.z
	local r = C.PLUMB.shadow
	return dx * dx + dz * dz <= r * r and abs(p.y - mark.y) <= 1.5
end

function C.plumb_factor(phase)
	return phase == "haul" and C.PLUMB.raised or 1
end

-- ---- the Worm Nest's sacs (pure) -------------------------------------------------------

-- A sac's ripening time (seconds), the same at every start of one layout.
function C.sac_ripen(site, record, index)
	local R = C.SAC.ripen
	return R[1] + floor((R[2] - R[1]) * C.roll(site, record, 40 + index) + 0.5)
end

-- A Worm Nest's sacs as places (kind "sac", size 1), each with the nest they share
-- {id, site, pos, vents} and its ripening time; none for another kind.
function C.sac_places(poi, record)
	local out = {}
	if poi.kind ~= "nest" then return out end
	local sp = poi.spots or {}
	local centre = poi.pos or (sp.sacs and sp.sacs[1])
	if not centre then return out end
	local nest = {id = tostring(poi.id or poi.site), site = poi.site, pos = copy(centre), vents = {}}
	for i, v in ipairs(sp.vents or {}) do nest.vents[i] = copy(v) end
	for i, s in ipairs(sp.sacs or {}) do
		out[#out + 1] = {id = "poi:" .. nest.id .. ":sac:" .. i, kind = "sac", site = poi.site,
			pos = copy(s), size = 1, notice = 0, nest = nest, ripen = C.sac_ripen(poi.site, record, i)}
	end
	return out
end

-- A player at the nest at `now` (seconds): the clock runs from the first arrival, and
-- starts again at an arrival after `forget` seconds with nobody there.
function C.nest_seen(nest, now)
	if not nest.arrival or now - (nest.seen or -math.huge) > C.SAC.forget then nest.arrival = now end
	nest.seen = now
end

-- When the sac of `place` ripens (seconds), or nil while the nest's clock does not run.
function C.ripe_at(nest, place, now)
	if not nest.arrival or now - (nest.seen or -math.huge) > C.SAC.forget then return nil end
	return max(nest.arrival, place.filled or nest.arrival) + place.ripen
end

-- Whether a player at pp has arrived at the nest.
function C.at_nest(nest, pp)
	local dx, dz = pp.x - nest.pos.x, pp.z - nest.pos.z
	local S = C.SAC
	return dx * dx + dz * dz <= S.arrive * S.arrive and abs(pp.y - nest.pos.y) <= S.arrive_dy
end

-- The vent of `vents` nearest `from` that no worm's place in `worms` ({pos}) stands on, or
-- nil (every vent taken).
function C.free_vent(vents, from, worms)
	local best, best_d
	for _, v in ipairs(vents) do
		local taken = false
		for _, w in ipairs(worms) do
			if abs(w.pos.x - v.x) < 0.5 and abs(w.pos.z - v.z) < 0.5 and abs(w.pos.y - v.y) < 1.5 then
				taken = true
				break
			end
		end
		if not taken then
			local dx, dz = v.x - from.x, v.z - from.z
			local d = dx * dx + dz * dz
			if not best_d or d < best_d then best, best_d = v, d end
		end
	end
	return best
end

return C
