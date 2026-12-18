-- Yokehorn and the Bailiffs (Round 91 lane BOSS; the boss design
-- r91/boss/yokehorn-encounter.md section 1, round91-plan.md section 4 BOSS, rulings 2.3,
-- 2.5 and 2.6; docs/technical/nether-yokehorn.md): the Nether's boss on Round 89.2's boss
-- kit (boss_kit.lua) inside the Tithe Altar's arena (nether_altar.lua, which knows no
-- boss: this file registers the hooks). The numbers and the pure rules are
-- yokehorn_rules.lua's (Y); the body and its clips are Astra's
-- (tools/r91_model/HANDOVER.md, frames inclusive at 20 a second).
--
-- THE FIGHT, ONE USE AT A TIME (the kit). At the closure the arena calls `summon`: the
-- column of demonic lava rises out of the pool behind the altar and he climbs out of it
-- onto the landing (RISE), finds the group instead of the coins (SURPRISE, he neither
-- moves nor attacks), and the fight begins. His skills, each with its warning line
-- (grug_core.warning_line to the hall's players) and its clip:
--   sweep      his axe's front arc (SWEEP_ARC, SWEEP_REACH) when a roster player is in
--              reach, at most every SWEEP_EVERY: a mote arc on the floor and the drawn
--              axe for SWEEP_WINDUP; every roster player in the arc then takes
--              SWEEP_SHARE.
--   the pour   marks players (two, then three by phase) with a ring attached
--              to each and the status "nether_pour" counting down POUR_MARK; then a lava
--              source falls at each carrier's feet: everyone in its splash
--              (POUR_RADIUS) takes POUR_SHARE, the carrier who still stands with another
--              roster player POUR_CROWD_SHARE (the ignored mark; the variants of
--              Y.POUR_VARIANTS), and its lava flows down the plateau's relief
--              (grug_nether.demonic_lava flow, with the pour's own POUR_FLOW_* numbers).
--   the yoke   (phases 1 and 2) the kit's charge toward the farthest roster player, 3
--              wide: a passed player takes YOKE_SHARE and is carried YOKE_THROW aside by
--              CAST's carrier, never off the plateau; his hooves leave a furrow of lava
--              that lives FURROW_LIFE, shown by motes along it for its life.
--   collection every roster player on the plateau pays debt x COLLECT_SHARE of the pool
--              (armour does not reduce it, a shield soaks it); the brand flickers through
--              the count.
--   the window armed by a payment of WINDOW_DEBT stacks or more (at most one in
--              WINDOW_APART): the lit brand bared for WINDOW_TIME, he does nothing and
--              takes WINDOW_FACTOR damage.
--   the dives  at 65 % and 30 % of his health: he wades in (hidden, untargetable, no
--              damage), two opposite quarters of the rim flood for FLOOD_TIME, Bailiffs
--              climb out, the lake heaves beside the most indebted player and he breaches
--              there: BREACH_SHARE within BREACH_RADIUS and a carry away, on the plateau.
--   foreclosure at FORECLOSE_AT of fight: the rim floods, then the middle ring, then the
--              crown, until the attempt ends; the pours stop.
-- His ordinary swing between the uses is mobs_redo's.
--
-- DEBT, the fight's resource: a count per roster player, the status "nether_debt" with
-- its count as the caption. +DEBT_HIT for each hit of a skill, +DEBT_SWING for each of his
-- swings and each Bailiff hit that landed (a dodge is no hit), +DEBT_LAVA (0 since Round
-- 91.1) each second in his lava. It goes by payment (a
-- roster player beside the altar, PAY_RADIUS, for PAY_TIME with no lava under him: all of
-- it, the status "nether_paying" counts down; no pour, furrow or flood writes a column
-- within PAY_RADIUS of the altar, Y.altar_keep, only the foreclosure) or by a Bailiff's
-- death (BAILIFF_PAYS
-- stacks from each roster player within BAILIFF_PAY_RADIUS); it ends with the attempt or
-- when the player leaves the roster.
--
-- THE BAILIFFS: the Wickling's body with a texture of their own, a level-65 ordinary
-- creature's health and melee, no gas, no coin. They climb out at the two Bailiff shelves
-- at each dive and every BAILIFF_EVERY after the first: one per two roster players (as
-- taken at the closure), at most BAILIFF_MAX alive (ruling 2.6.5). Each walks to the
-- roster player with the most debt. Bound to the attempt (A.attempt()): one of another
-- attempt or after the end removes itself.
--
-- THE BOUNDARY is the arena's (A.guard: only roster players in the arena are targets, a
-- hit from anyone else does nothing; his health is not scaled by the roster, ruling 2.3.2).
-- Every move of a player rides CAST's carrier (grug_mobs:nether_draw_carrier) toward an
-- end laid by nether_cast.lua C.throw_end over the plateau's own feet rows, so no move
-- leaves the plateau (a push carries a player only v^2/40 nodes on a real client).
--
-- THE END: the arena's `clear` (kill, wipe, cancel, gone) takes back the marks, the
-- statuses, the Bailiffs and the boss (at a wipe he sinks first: the clip and a line);
-- the arena drains the lava. His death settles by roster (A.boss_died). The boss lost
-- without a death (removed by the engine, his block unloaded) ends the attempt "gone".
-- Nothing is saved: the boss and the Bailiffs are unsaved entities, the marks are not
-- static, debt is a runtime status.
--
-- COST: the boss's own step (no globalstep): the marks a step, the payment four times a
-- second, the lava debt (none while DEBT_LAVA is 0) and the Bailiff clock once a second,
-- each over the roster.
local modpath = core.get_modpath("grug_mobs")
local Y = dofile(modpath .. "/yokehorn_rules.lua")
local A = grug_mobs.nether_altar
local L = grug_nether.demonic_lava
local C = grug_mobs.nether_cast
local K = grug_mobs.nether_kit

local NAME = "grug_mobs:nether_boss"
local BAILIFF = "grug_mobs:nether_bailiff"
local MARK = "grug_mobs:nether_pour_mark"
local SKIN = "grug_mobs_nether_boss.png"
local LIT = "grug_mobs_nether_boss_lit.png"
local COLLECT_TYPE = "grug_mobs:yokehorn_collection"
local ELITE = 1.4 -- the elite tier multiplies size and boxes by this (levels.lua)
local FLICKER = 0.3 -- seconds between the brand's two skins while he counts
local PAY_TICK, SLOW_TICK = 0.25, 1
local RING = "grug_map_ring.png^[colorize:#ff3020:220"

local floor, sqrt, abs, max, min = math.floor, math.sqrt, math.abs, math.max, math.min
local function now() return L.now() end

local LINES = {
	surprise = "Yokehorn expected coins, not you.",
	pour = "Yokehorn points the axe at %s.",
	yoke = "Yokehorn lowers the yoke toward %s.",
	collect = "Yokehorn counts what you owe.",
	window = "Yokehorn takes the payment and bares the brand.",
	dive = "Yokehorn wades into the lake. The rim will flood.",
	heave = "The lake heaves beside %s.",
	bailiffs = "Bailiffs climb out of the lake.",
	foreclose = "Yokehorn forecloses. The lake climbs the plateau.",
	sink = "Yokehorn sinks back into the lake, counting.",
}

-- The body's clips (the handover's frames; a hold plays its entry and runs to the end of
-- its held loop, so the next clip starts from the held pose).
local function clip(x, y, loop) return {x = x, y = y, speed = 20, loop = loop or false} end
local CLIPS = {
	rise = clip(74, 134), surprised = clip(135, 195),
	sweep_windup = clip(213, 237), sweep = clip(244, 256),
	point = clip(257, 277), pour = clip(278, 294),
	yoke_lower = clip(295, 319), yoke_run = clip(326, 342, true), yoke_stagger = clip(343, 373),
	count = clip(374, 427), collect = clip(435, 447),
	paid = clip(448, 548), wade = clip(549, 589), breach = clip(590, 620),
	foreclose = clip(621, 661), sink = clip(662, 722),
}
local function clip_time(c) return (c.y - c.x + 1) / c.speed end

-- ---- the arena's geometry ----------------------------------------------------------

local G -- the cache for the layout's altar table
local function geo()
	local d = A.hall()
	if not d then return nil end
	if G and G.d == d then return G end
	local t = Y.terraces(d)
	local stand, cells = {}, {}
	local room = {x0 = math.huge, x1 = -math.huge, y0 = math.huge, y1 = -math.huge,
		z0 = math.huge, z1 = -math.huge}
	local key = grug_mobs.boss_floor.key
	local function add(c)
		stand[c.x .. "," .. c.z] = c.y
		cells[key(c.x, c.y, c.z)] = true
		room.x0, room.x1 = min(room.x0, c.x), max(room.x1, c.x)
		room.z0, room.z1 = min(room.z0, c.z), max(room.z1, c.z)
		room.y0, room.y1 = min(room.y0, c.y), max(room.y1, c.y + 6)
	end
	for _, c in ipairs(d.plateau) do add(c) end
	for _, c in ipairs(d.landing or {}) do add(c) end
	-- the altar's column is standing ground too (a carry may end on its table top), but not
	-- his floor: he never climbs onto it (Round 91 whole-round review M1)
	if d.node then stand[d.node.x .. "," .. d.node.z] = d.node.y + 1 end
	-- the column's foot (its middle, the lowest row) and the landing's top middle cell
	local cx, cz, cy, n = 0, 0, math.huge, 0
	for _, c in ipairs(d.column or {}) do
		cx, cz, n = cx + c.x, cz + c.z, n + 1
		cy = min(cy, c.y)
	end
	local landing
	for _, c in ipairs(d.landing or {}) do
		local u, v = Y.uv(d, c.x, c.z)
		if v == 0 and (not landing or c.y > landing.y or (c.y == landing.y and u < landing.u)) then
			landing = {x = c.x, y = c.y, z = c.z, u = u}
		end
	end
	-- the Bailiffs' shelves: each one's cell nearest the rim (the highest)
	local spots = {}
	for _, index in ipairs(d.bailiffs or {}) do
		local best
		for _, c in ipairs(d.shelves[index].cells) do
			if not best or c.y > best.y then best = c end
		end
		if best then spots[#spots + 1] = best end
	end
	G = {d = d, rim = t.rim, middle = t.middle, crown = t.crown, quarters = t.quarters, edge = t.edge,
		keep = Y.altar_keep(d), stand = stand, height = Y.height_fn(stand), cells = cells, room = room,
		foot = n > 0 and {x = cx / n, y = cy, z = cz / n} or nil,
		landing = landing or {x = d.centre.x, y = d.centre.y, z = d.centre.z}, spots = spots}
	return G
end

-- ---- the fight's state (one boss a layout: one table) ------------------------------

-- nil while no attempt runs. {attempt, boss (object), roster_n, t0 (the fight's start,
-- nil through the intro), debt {name -> n}, marks {name -> mark}, paying {name -> since},
-- touched {name -> true} (statuses to take back), last {skill -> fight time}, dives,
-- phase, hidden, window, window_at, foreclosed, bailiffs {object -> true}, next_bailiffs,
-- turn, pay_at, slow_at}
local F

local function fight_time()
	return F and F.t0 and now() - F.t0 or nil
end

local function in_roster(name)
	return A.roster()[name] == "in"
end

-- The roster players alive on the plateau (its shelves and landing included).
local function plateau_players()
	local out = {}
	for _, player in ipairs(A.players()) do
		if A.on_plateau(player:get_pos()) then out[#out + 1] = player end
	end
	return out
end

local function names_of(players)
	local out = {}
	for i, player in ipairs(players) do out[i] = player:get_player_name() end
	return out
end

-- ---- debt and statuses -------------------------------------------------------------

local function show_debt(name)
	local player = core.get_player_by_name(name)
	if not (F and player) then return end
	F.touched[name] = true
	local n = F.debt[name] or 0
	if n > 0 then
		grug_core.set_status(player, "nether_debt", {untimed = true, value = n, label = "Debt"})
	else
		grug_core.clear_status(player, "nether_debt")
	end
end

local function add_debt(name, n)
	if not (F and in_roster(name)) then return end
	F.debt[name] = max(0, (F.debt[name] or 0) + n)
	show_debt(name)
end

local function drop_mark(name)
	local m = F and F.marks[name]
	if not m then return end
	F.marks[name] = nil
	if m.object and m.object:get_pos() then
		local ent = m.object:get_luaentity()
		if ent then ent._grug_gone = true end
		m.object:remove()
	end
	local player = core.get_player_by_name(name)
	if player then grug_core.clear_status(player, "nether_pour") end
end

-- Everything the fight shows on one player goes (a roster player leaves, the end).
local function release(name)
	if not F then return end
	drop_mark(name)
	F.debt[name], F.paying[name] = nil, nil
	local player = core.get_player_by_name(name)
	if player then
		for _, id in ipairs({"nether_debt", "nether_sealed", "nether_pour", "nether_paying"}) do
			grug_core.clear_status(player, id)
		end
	end
end

-- ---- hits and moves ----------------------------------------------------------------

-- Whether a hit landed on `player` (his health or his shield went down since `hp0`,
-- `absorb0`): a dodged hit is no hit and brings no debt (the design: debt per hit).
local function absorb_of(player)
	return grug_core.get_absorb and grug_core.get_absorb(player) or 0
end
local function landed(player, hp0, absorb0)
	return player:get_hp() < hp0 or absorb_of(player) < absorb0
end

-- A skill's hit on a roster player: `share` of the level-60 pool through the traps' path
-- (armour at his level, then the central modifier's dodge and absorb), once per `use`,
-- +DEBT_HIT when it landed. False when `use` had him or he is no target.
local function hurt(self, player, share, use)
	local name = player:get_player_name()
	if use then
		if use[name] then return false end
		use[name] = true
	end
	if not A.targetable(player) then return false end
	local amount = floor(share * grug_core.base_pool(Y.POOL_LEVEL) + 0.5)
	local applied = grug_core.apply_player_armor(player, amount, Y.LEVEL)
	local hp0, absorb0 = player:get_hp(), absorb_of(player)
	if applied >= 1 then
		player:set_hp(hp0 - applied, {type = "punch",
			custom_type = grug_core.ARMOR_APPLIED_CUSTOM_TYPE})
	end
	if landed(player, hp0, absorb0) then add_debt(name, Y.DEBT_HIT) end
	if self then grug_mobs.boss_attacked(self) end
	return true
end

-- `player` carried `dist` nodes along the horizontal `dir` by CAST's carrier
-- (grug_mobs.nether_carry, nether_families.lua), bounded by the plateau's feet rows
-- (C.throw_end: cut before a column off the plateau or a step of two) and never into
-- standing demonic lava: a column whose feet cell holds a live cell (LAVA's is_live) ends
-- the carry before it, as CAST's throws end before lava. True when he was moved.
local function throw(player, dir, dist)
	local g, pp = geo(), player:get_pos()
	if not (g and pp) then return false end
	local len = sqrt(dir.x * dir.x + dir.z * dir.z)
	if len < 1e-6 then return false end
	local function height(x, z)
		local y = g.height(x, z)
		if y and L.is_live({x = x, y = y, z = z}) then return nil end
		return y
	end
	local to, hold = C.throw_end(height, {x = pp.x, y = floor(pp.y + 0.5), z = pp.z},
		{x = dir.x / len, z = dir.z / len}, dist)
	if not to then return false end
	return grug_mobs.nether_carry(player, {x = to.x, y = to.y - 0.5, z = to.z}, hold) ~= nil
end

-- Whether the player's body stands in his lava: the engine's own damage points, 0.1 and 1.1
-- over the feet (player_sao.cpp), so one on the altar's table top, whose feet lie in the
-- altar's cell, counts the lava over it.
local function in_lava(pos)
	for _, dy in ipairs({0.1, 1.1}) do
		local node = core.get_node_or_nil({x = floor(pos.x + 0.5), y = floor(pos.y + dy + 0.5),
			z = floor(pos.z + 0.5)})
		if node ~= nil and node.name == L.NODE then return true end
	end
	return false
end

local function chest(pos, dy) return {x = pos.x, y = pos.y + (dy or 1.2), z = pos.z} end

-- ---- the body ----------------------------------------------------------------------

local function skin(self, lit)
	if self.object then grug_mobs.set_base_texture(self, {lit and LIT or SKIN}) end
end

-- No gravity and no collision (the rise, the dive): mobs_redo's fall is off.
local function float(self, on)
	local o = self.object
	if on then
		self.disable_falling = true
		o:set_properties({physical = false, collide_with_objects = false})
		o:set_acceleration({x = 0, y = 0, z = 0})
		o:set_velocity({x = 0, y = 0, z = 0})
	else
		self.disable_falling = nil
		o:set_properties({physical = true, collide_with_objects = true})
	end
end

local function hide(self)
	F.hidden = true
	grug_mobs.remove_tag_carrier(self)
	self._grug_tag = nil
	self.object:set_properties({is_visible = false, pointable = false})
	float(self, true)
end

local function show(self, at)
	F.hidden = false
	if at then self.object:set_pos(at) end
	self.object:set_properties({is_visible = true, pointable = true})
	float(self, false)
	if self.update_tag then self:update_tag() end
end

local function facing(self)
	local d = core.yaw_to_dir((self.object:get_yaw() or 0) + (self.rotate or 0))
	return d.x, d.z
end

-- ---- the skills ----------------------------------------------------------------------

-- A timed skill is checked every GATE seconds of the kit's clock and answers by its own
-- clock (Y.next_at by phase), so the phases need nothing of the kit.
local GATE = 0.5
local function due(skill)
	local t = fight_time()
	if not t or F.hidden then return nil end
	local at = Y.next_at(skill, F.phase, F.last[skill])
	return at and t >= at and t or nil
end

-- The summoning's rise and surprise: a threshold at full health, so it runs first.
local intro = {
	id = "rise", at = 1, windup = 0,
	start = function(self, s)
		if not F or F.boss ~= self.object then return false end
		local g = geo()
		s.t, s.from = 0, self.object:get_pos()
		s.to = {x = g.landing.x, y = g.landing.y - 0.5, z = g.landing.z}
		s.puffs = 0
		F.intro = true
		float(self, true)
		self.object:set_yaw(core.dir_to_yaw({x = -g.d.axis.x, y = 0, z = -g.d.axis.z}))
		grug_mobs.kit_clip(self, CLIPS.rise)
	end,
	step = function(self, s, dtime)
		s.t = s.t + dtime
		local g = geo()
		if s.t < Y.RISE then
			local k = s.t / Y.RISE
			self.object:move_to({x = s.from.x + (s.to.x - s.from.x) * k,
				y = s.from.y + (s.to.y - s.from.y) * k, z = s.from.z + (s.to.z - s.from.z) * k}, true)
			if s.puffs < Y.RISE and s.t >= s.puffs and g and g.foot then
				s.puffs = s.puffs + 1
				grug_core.particles.play("yokehorn_column", {caster = g.foot})
			end
			return false
		end
		if not s.surprised then
			s.surprised = true
			self.object:move_to(s.to, true)
			float(self, false)
			grug_mobs.kit_clip(self, CLIPS.surprised)
			A.line(LINES.surprise)
		end
		if s.t < Y.RISE + Y.SURPRISE then return false end
		F.intro, F.t0 = false, now()
		return true
	end,
	undo = function(self)
		if F then F.intro = false end
		if self.object:get_pos() then float(self, false) end
	end,
}

local sweep = {
	id = "sweep", every = GATE, windup = Y.SWEEP_WINDUP, clip = CLIPS.sweep_windup,
	start = function(self, s)
		local t = due("sweep")
		local pos = t and self.object:get_pos()
		if not pos then return false end
		local fx, fz = facing(self)
		local near = false
		for _, player in ipairs(A.players()) do
			local pp = player:get_pos()
			local dx, dz = pp.x - pos.x, pp.z - pos.z
			if dx * dx + dz * dz <= Y.SWEEP_REACH * Y.SWEEP_REACH and abs(pp.y - pos.y) <= 3 and
					Y.in_front(fx, fz, dx, dz) then
				near = true
			end
		end
		if not near then return false end
		F.last.sweep = t
		s.fx, s.fz = fx, fz
		grug_core.particles.play("yokehorn_sweep_arc", {caster = pos, dir = {x = fx, y = 0, z = fz},
			reach = Y.SWEEP_REACH})
	end,
	fire = function(self, s)
		grug_mobs.kit_clip(self, CLIPS.sweep)
		local pos = self.object:get_pos()
		s.t, s.use, s.hit = 0, {}, 0
		if not pos then return end
		local eye = chest(pos, 2)
		for _, player in ipairs(A.players()) do
			local pp = player:get_pos()
			local dx, dz = pp.x - pos.x, pp.z - pos.z
			if dx * dx + dz * dz <= Y.SWEEP_REACH * Y.SWEEP_REACH and abs(pp.y - pos.y) <= 3 and
					Y.in_front(s.fx, s.fz, dx, dz) and grug_mobs.nether_sees(eye, chest(pp)) and
					hurt(self, player, Y.SWEEP_SHARE, s.use) then
				s.hit = s.hit + 1
			end
		end
	end,
	step = function(self, s, dtime)
		s.t = s.t + dtime
		return s.t >= clip_time(CLIPS.sweep)
	end,
}

-- The pour's mark on a player: a ring at his feet that he carries, and his status.
local function mark(player, use, ends_at)
	local name = player:get_player_name()
	local object = core.add_entity(player:get_pos(), MARK)
	if object then
		local size = 2 * Y.POUR_RADIUS
		object:set_properties({visual_size = {x = size, y = 0.01, z = size}})
		object:set_attach(player, "", {x = 0, y = 0.5, z = 0}, {x = 0, y = 0, z = 0})
	end
	grug_core.set_status(player, "nether_pour", {duration = ends_at - now(), label = "The Pour"})
	F.touched[name] = true
	F.marks[name] = {object = object, use = use, ends_at = ends_at}
end

-- The pour's variant this attempt (Y.POUR_VARIANTS; the default until the user rules).
local function pour_variant()
	local v = F and F.pour
	return Y.POUR_VARIANTS[v] and v or Y.POUR_DEFAULT
end

-- The lava falls at the feet of every carrier in `due` ({name, mark} each, one use's): the
-- splashes, then the flows. A player in two splashes is hit once, with the higher share.
local function land(self, due, t)
	local variant, s = pour_variant(), A.session()
	local best, order = {}, {}
	for _, d in ipairs(due) do
		local name, m = d[1], d[2]
		local player = core.get_player_by_name(name)
		drop_mark(name)
		local feet = player and player:get_pos()
		if feet then
			grug_core.particles.play("yokehorn_pour", {caster = feet})
			local splash, shared = {}, false
			for _, other in ipairs(A.players()) do
				local p = other:get_pos()
				local dx, dz = p.x - feet.x, p.z - feet.z
				if dx * dx + dz * dz <= Y.POUR_RADIUS * Y.POUR_RADIUS and abs(p.y - feet.y) <= 2 then
					splash[#splash + 1] = other
					if other ~= player then shared = true end
				end
			end
			for _, other in ipairs(splash) do
				local share = Y.pour_share(variant, other == player, shared)
				local k = other:get_player_name()
				if not best[k] then order[#order + 1] = other end
				if not best[k] or share > best[k].share then best[k] = {share = share, use = m.use} end
			end
			local g = geo()
			if s and g then
				L.flow(s, feet, t, Y.POUR_FLOW_LIFE, Y.POUR_FLOW_BUDGET, Y.POUR_FLOW_CELLS, g.keep)
			end
			F.poured = (F.poured or 0) + 1
		end
	end
	for _, other in ipairs(order) do
		local b = best[other:get_player_name()]
		hurt(self, other, b.share, b.use)
	end
end

local pour = {
	id = "pour", every = GATE, windup = Y.POUR_WINDUP, clip = CLIPS.point, hold = false,
	start = function(self, s)
		local t = due("pour")
		if not t or F.foreclosed then return false end
		local players = plateau_players()
		if #players == 0 then return false end
		F.last.pour = t
		local avoid = {}
		if self.attack and core.is_player(self.attack) then avoid[self.attack:get_player_name()] = true end
		local names = Y.pick(names_of(players), Y.pour_count(F.phase, #players), avoid, math.random)
		s.use, s.ends_at = {}, now() + Y.POUR_VARIANTS[pour_variant()].mark
		for _, name in ipairs(names) do
			local player = core.get_player_by_name(name)
			if player then mark(player, s.use, s.ends_at) end
		end
		s.names = names
		A.line(LINES.pour:format(table.concat(names, ", ")))
	end,
	-- He fights on after the point; the use waits for the lava, then plays the sluice.
	step = function(self, s, dtime)
		if not s.poured then
			if now() < s.ends_at then return false end
			s.poured, s.t = true, 0
			grug_mobs.kit_clip(self, CLIPS.pour)
		end
		s.t = s.t + dtime
		return s.t >= clip_time(CLIPS.pour)
	end,
}

-- The yoke: the kit's charge on the plateau.
local yoke = grug_mobs.kit_charge({
	id = "yoke", every = GATE, windup = Y.YOKE_WINDUP, speed = Y.YOKE_SPEED, width = Y.YOKE_WIDTH,
	height = 4.85, max = 40, daze = Y.YOKE_DAZE,
	clips = {curl = CLIPS.yoke_lower, roll = CLIPS.yoke_run, dazed = CLIPS.yoke_stagger},
	pick = function(self)
		local t = due("yoke")
		if not t then return nil end
		local far = grug_mobs.kit_farthest(self, plateau_players())
		if far then F.last.yoke = t end
		return far
	end,
	room = function() local g = geo() return g and g.room end,
	floor = function() local g = geo() return g and g.cells end,
	victims = function() return A.players() end,
	start = function(self, s)
		A.line(LINES.yoke:format(s.target or "?"))
	end,
	hit = function(self, player, s)
		s.use = s.use or {}
		hurt(self, player, Y.YOKE_SHARE, s.use)
	end,
	push = function(self, player, from)
		local pp = player:get_pos()
		if pp then throw(player, {x = pp.x - from.x, z = pp.z - from.z}, Y.YOKE_THROW) end
	end,
	-- the furrow: each stretch the body covered, as it goes (LAVA's furrow cells laid at
	-- once, as L.furrow at an infinite speed, but none in the altar's kept columns)
	trail = function(self, s, d0, d1)
		local session, g = A.session(), geo()
		if not (session and g) then return end
		local line = s.line
		local a = {x = line.start.x + line.dir.x * d0, z = line.start.z + line.dir.z * d0}
		local b = {x = line.start.x + line.dir.x * d1, z = line.start.z + line.dir.z * d1}
		local t, taken = now(), 0
		for _, cell in ipairs(L.furrow_cells(session, a, b, Y.YOKE_WIDTH)) do
			if not g.keep(cell.x, cell.z) and L.schedule(session, cell, t, t + Y.FURROW_LIFE) then
				taken = taken + 1
			end
		end
		F.furrow = (F.furrow or 0) + taken
		-- the furrow's tell, independent of its map blocks reaching a client (design 4.6
		-- point 2): motes along it for its life, played at its end and twice again
		if d1 >= line.length and line.length > 0 then
			local y = line.levels[0] - 0.4
			local frame = {from = {x = line.start.x, y = y, z = line.start.z},
				to = {x = b.x, y = line.levels[line.n] - 0.4, z = b.z}}
			local attempt = F.attempt
			for k = 0, 2 do
				core.after(k * Y.FURROW_TELL, function()
					if F and F.attempt == attempt then
						grug_core.particles.play("yokehorn_furrow", frame)
					end
				end)
			end
		end
	end,
})

local collect = {
	id = "collect", every = GATE, windup = Y.COLLECT_WINDUP, clip = CLIPS.count,
	start = function(self)
		local t = due("collect")
		if not t then return false end
		F.last.collect = t
		F.counting = true
		A.line(LINES.collect)
	end,
	fire = function(self, s)
		F.counting = false
		skin(self, false)
		grug_mobs.kit_clip(self, CLIPS.collect)
		s.t, s.paid = 0, {}
		local pool = grug_core.base_pool(Y.POOL_LEVEL)
		for _, player in ipairs(plateau_players()) do
			local name = player:get_player_name()
			local n = F.debt[name] or 0
			if n > 0 then
				local points = Y.collection(n, F.phase, pool)
				s.paid[name] = points
				player:set_hp(player:get_hp() - points, {type = "set_hp", custom_type = COLLECT_TYPE})
			end
		end
	end,
	step = function(self, s, dtime)
		s.t = s.t + dtime
		return s.t >= clip_time(CLIPS.collect)
	end,
	undo = function(self)
		if F then F.counting = false end
		skin(self, false)
	end,
}

local window = {
	id = "paid", armed = true, windup = 0, clip = CLIPS.paid,
	start = function(self, s)
		if not F or F.hidden then return false end
		s.t = 0
		F.window = true
		skin(self, true)
		A.line(LINES.window)
	end,
	step = function(self, s, dtime)
		s.t = s.t + dtime
		if s.t < Y.WINDOW_TIME then return false end
		F.window = false
		skin(self, false)
		return true
	end,
	undo = function(self)
		if F then F.window = false end
		skin(self, false)
	end,
}

-- The Bailiffs alive of this attempt.
local function bailiffs_alive()
	local n = 0
	for object in pairs(F.bailiffs) do
		local ent = object:get_luaentity()
		if ent and (ent.health or 0) > 0 and ent.state ~= "die" then n = n + 1 else F.bailiffs[object] = nil end
	end
	return n
end

local function spawn_bailiffs()
	local g = geo()
	if not (g and #g.spots > 0) then return 0 end
	local n = Y.bailiff_wave(F.roster_n, bailiffs_alive())
	local made = 0
	for _ = 1, n do
		F.turn = F.turn + 1
		local spot = g.spots[(F.turn - 1) % #g.spots + 1]
		local feet = {x = spot.x, y = spot.y - 0.5, z = spot.z}
		local object = grug_mobs.add_entity_unsaved(feet, BAILIFF)
		local ent = object and object:get_luaentity()
		if ent then
			ent._yk_attempt = F.attempt
			ent._grug_boss_summon = A.BOSS_ID
			F.bailiffs[object] = true
			made = made + 1
			grug_core.particles.play("yokehorn_bailiff_climb", {caster = feet})
		elseif object then
			object:remove()
		end
	end
	if made > 0 then A.line(LINES.bailiffs) end
	F.bailiffs_made = (F.bailiffs_made or 0) + made
	return made
end

local function dive(at)
	return {
		id = "dive" .. floor(at * 100 + 0.5), at = at, windup = Y.WADE, clip = CLIPS.wade,
		start = function(self)
			if not F or F.intro then return false end
			A.line(LINES.dive)
		end,
		fire = function(self, s)
			s.t = 0
			hide(self)
			F.dives = F.dives + 1
			F.phase = Y.phase(F.dives)
			local g, session, t = geo(), A.session(), now()
			local pair = Y.FLOODS[min(F.dives, #Y.FLOODS)]
			if g and session then
				local cells = {}
				for _, q in ipairs(pair) do
					for _, c in ipairs(g.quarters[q]) do
						if not g.keep(c.x, c.z) then cells[#cells + 1] = c end
					end
				end
				local _, report = L.fill(session, cells, t, t + Y.FLOOD_TIME)
				F.flooded = (F.flooded or 0) + report.taken
			end
			spawn_bailiffs()
			F.next_bailiffs = (fight_time() or 0) + Y.BAILIFF_EVERY
		end,
		step = function(self, s, dtime)
			s.t = s.t + dtime
			local g = geo()
			if not s.at and s.t >= Y.HEAVE_AT then
				local players = plateau_players()
				local name = Y.most_indebted(F.debt, names_of(players))
				local player = name and core.get_player_by_name(name)
				s.at = Y.breach_point(g.d, player and player:get_pos() or g.d.node)
				s.puff = 0
				A.line(LINES.heave:format(name or "the altar"))
			end
			if s.at and s.puff < 2 and s.t >= Y.HEAVE_AT + s.puff then
				s.puff = s.puff + 1
				-- over the lake beside the breach point
				local dx, dz = s.at.x - g.d.centre.x, s.at.z - g.d.centre.z
				local k = (g.d.radius + 1) / max(0.01, sqrt(dx * dx + dz * dz))
				grug_core.particles.play("yokehorn_heave", {caster = {x = g.d.centre.x + dx * k,
					y = g.d.centre.y - 1.5, z = g.d.centre.z + dz * k}})
			end
			if not s.breached and s.t >= Y.DIVE_TIME then
				s.breached = true
				show(self, s.at)
				grug_mobs.kit_clip(self, CLIPS.breach)
				grug_core.particles.play("yokehorn_breach", {caster = s.at})
				local use = {}
				local eye = chest(s.at, 2)
				for _, player in ipairs(A.players()) do
					local pp = player:get_pos()
					local dx, dz = pp.x - s.at.x, pp.z - s.at.z
					if dx * dx + dz * dz <= Y.BREACH_RADIUS * Y.BREACH_RADIUS and abs(pp.y - s.at.y) <= 4 and
							grug_mobs.nether_sees(eye, chest(pp)) and hurt(self, player, Y.BREACH_SHARE, use) then
						throw(player, {x = dx, z = dz}, Y.BREACH_THROW)
					end
				end
				s.hit = use
			end
			return s.breached and s.t >= Y.DIVE_TIME + Y.BREACH_CLIP
		end,
		undo = function(self)
			if F and F.hidden and self.object:get_pos() then show(self) end
		end,
	}
end

local foreclose = {
	id = "foreclose", every = GATE, windup = Y.FORECLOSE_WINDUP, clip = CLIPS.foreclose,
	start = function(self)
		local t = fight_time()
		if not t or F.foreclosed or F.hidden or t < Y.FORECLOSE_AT then return false end
		F.foreclosed = true
		A.line(LINES.foreclose)
	end,
	fire = function(self)
		local g, session, t = geo(), A.session(), now()
		if not (g and session) then return end
		local n = 0
		-- the last wave also takes the rest of the roster's ground (the plateau's shelves and
		-- the landing), so no stand cell stays dry (Round 91 BOSS review M1)
		local last = {}
		for _, c in ipairs(g.crown) do last[#last + 1] = c end
		for _, c in ipairs(g.edge) do last[#last + 1] = c end
		for i, ring in ipairs({g.rim, g.middle, last}) do
			n = n + L.fill(session, ring, t + (i - 1) * Y.FORECLOSE_STEP, math.huge)
		end
		F.foreclosure = n
	end,
}

-- ---- the fight's own pass (the boss's step) ----------------------------------------

local function pay(name, t)
	local stacks = F.debt[name] or 0
	F.debt[name], F.paying[name] = 0, nil
	show_debt(name)
	local player = core.get_player_by_name(name)
	if player then
		grug_core.clear_status(player, "nether_paying")
		grug_core.flash(player, ("You pay %d stacks."):format(stacks))
	end
	F.payments = (F.payments or 0) + 1
	local boss = F.boss and F.boss:get_luaentity()
	if boss and Y.window_ok(stacks, t, F.window_at) and grug_mobs.kit_arm(boss, "paid") then
		F.window_at = t
	end
end

local function payments(t)
	local g = geo()
	local altar = g.d.node
	local seen = {}
	for _, player in ipairs(plateau_players()) do
		local name = player:get_player_name()
		local pp = player:get_pos()
		local dx, dz = pp.x - altar.x, pp.z - altar.z
		if (F.debt[name] or 0) > 0 and dx * dx + dz * dz <= Y.PAY_RADIUS * Y.PAY_RADIUS and
				abs(pp.y - (altar.y - 0.5)) <= 1.5 and not in_lava(pp) then
			seen[name] = true
			if not F.paying[name] then
				F.paying[name] = t
				F.touched[name] = true
				grug_core.set_status(player, "nether_paying", {duration = Y.PAY_TIME, label = "Paying"})
			elseif t - F.paying[name] >= Y.PAY_TIME then
				pay(name, t)
			end
		end
	end
	for name in pairs(F.paying) do
		if not seen[name] then
			F.paying[name] = nil
			local player = core.get_player_by_name(name)
			if player then grug_core.clear_status(player, "nether_paying") end
		end
	end
end

local function pass(self, t)
	-- the marks: a carrier gone, dead or out of the arena drops his; the due ones land
	local due = {}
	for name, m in pairs(F.marks) do
		local player = core.get_player_by_name(name)
		if not (player and A.targetable(player)) then
			drop_mark(name)
		elseif t >= m.ends_at then
			due[#due + 1] = {name, m}
		end
	end
	if #due > 0 then
		table.sort(due, function(a, b) return a[1] < b[1] end)
		land(self, due, t)
	end
	if t >= F.pay_at then
		F.pay_at = t + PAY_TICK
		payments(t)
	end
	if t >= F.slow_at then
		F.slow_at = t + SLOW_TICK
		if Y.DEBT_LAVA > 0 then
			for _, player in ipairs(A.players()) do
				if in_lava(player:get_pos()) then add_debt(player:get_player_name(), Y.DEBT_LAVA) end
			end
		end
		local ft = fight_time()
		if ft and F.next_bailiffs and ft >= F.next_bailiffs and not F.hidden then
			F.next_bailiffs = ft + Y.BAILIFF_EVERY
			spawn_bailiffs()
		end
	end
	-- the brand flickers while he counts
	if F.counting then
		local lit = floor(t / FLICKER) % 2 == 1
		if lit ~= F.flicker then
			F.flicker = lit
			skin(self, lit)
		end
	end
end

-- The sink at a wipe: he holds, untouchable, then goes.
local function sinking(self)
	local until_t = self._yk_sink_until
	if until_t and now() < until_t then
		self.object:set_velocity({x = 0, y = 0, z = 0})
		return true
	end
	return false
end

local function remove(self)
	if self.object and self.object:get_pos() then self.object:remove() end
end

local function boss_step(self, dtime)
	if self.state == "die" then return false end
	if sinking(self) then return false end
	if not F or F.boss ~= self.object then
		-- a body of no attempt (an earlier one's, a stray): it goes
		remove(self)
		return false
	end
	if F.hidden then
		self.object:set_velocity({x = 0, y = 0, z = 0})
		self.object:set_acceleration({x = 0, y = 0, z = 0})
	end
	pass(self, now())
	if F and (F.hidden or F.intro) then return false end
end

-- ---- the end ---------------------------------------------------------------------

-- The arena's clear: everything of the attempt goes (the arena drains the lava itself).
local function clear(_, why)
	local f = F
	if not f then return end
	for name in pairs(f.marks) do drop_mark(name) end
	for name in pairs(f.touched) do release(name) end
	for name in pairs(A.roster()) do release(name) end
	F = nil
	for object in pairs(f.bailiffs) do
		if object:get_pos() then object:remove() end
	end
	local ent = f.boss and f.boss:get_luaentity()
	if ent and ent.state ~= "die" then
		if why == "wipe" and not f.hidden then
			-- he turns away satisfied and sinks
			ent._yk_sink_until = now() + clip_time(CLIPS.sink)
			skin(ent, false)
			grug_mobs.kit_clip(ent, CLIPS.sink)
			A.line(LINES.sink)
			core.after(clip_time(CLIPS.sink), function()
				if f.boss:get_pos() then f.boss:remove() end
			end)
		else
			f.boss:remove()
		end
	end
	core.log("action", ("[grug_mobs] Yokehorn's attempt %d is cleared: %s"):format(f.attempt, why))
end

-- The kit's end of an attempt (reset, evade, death, gone): a boss lost without his death
-- ends the arena's attempt ("gone": the coins go back).
local function kit_clear(self, why)
	if why == "gone" and F and F.boss == self.object then
		A.finish("gone")
	end
end

local function summon()
	local g, session = geo(), A.session()
	if not (g and session and g.foot) then return false end
	local t = now()
	-- the column: its rows come up from the lava over the rise, and fall through the surprise
	local low, high = math.huge, -math.huge
	for _, c in ipairs(g.d.column) do low, high = min(low, c.y), max(high, c.y) end
	local rows = high - low + 1
	for _, c in ipairs(g.d.column) do
		local row = c.y - low
		L.schedule(session, c, t + Y.RISE * 0.8 * row / rows,
			t + Y.RISE + Y.SURPRISE * (rows - row) / rows)
	end
	local object = grug_mobs.add_entity_unsaved({x = g.foot.x, y = g.foot.y - 0.5, z = g.foot.z}, NAME)
	local ent = object and object:get_luaentity()
	if not ent then
		if object then object:remove() end
		return false
	end
	ent._grug_boss_id = A.BOSS_ID
	local roster_n = 0
	for _ in pairs(A.roster()) do roster_n = roster_n + 1 end
	F = {attempt = A.attempt(), boss = object, roster_n = roster_n, debt = {}, marks = {},
		paying = {}, touched = {}, last = {}, dives = 0, phase = 1, bailiffs = {}, turn = 0,
		pay_at = t, slow_at = t, intro = true}
	for name, st in pairs(A.roster()) do
		local player = st == "in" and core.get_player_by_name(name)
		if player then
			F.touched[name] = true
			grug_core.set_status(player, "nether_sealed", {untimed = true, label = "Sealed"})
		end
	end
	return true
end

-- ---- the Bailiff -------------------------------------------------------------------

local function bailiff_step(self, dtime)
	if self.state == "die" then return end
	if not F or self._yk_attempt ~= F.attempt or A.state() ~= "fight" then
		remove(self)
		return false
	end
	self.temp = self.temp or {}
	local t = self.temp
	t.yk_look = (t.yk_look or 1) + dtime
	if t.yk_look < 1 then return end
	t.yk_look = 0
	-- the roster player with the most debt
	local name = Y.most_indebted(F.debt, names_of(plateau_players()))
	local player = name and core.get_player_by_name(name)
	if player and self.attack ~= player then self:do_attack(player, true) end
end

-- Its death pays: every roster player within BAILIFF_PAY_RADIUS loses BAILIFF_PAYS stacks.
local function bailiff_died(self, pos)
	if F and self._yk_attempt == F.attempt and pos then
		for _, player in ipairs(A.players()) do
			local pp = player:get_pos()
			local dx, dy, dz = pp.x - pos.x, pp.y - pos.y, pp.z - pos.z
			if dx * dx + dy * dy + dz * dz <= Y.BAILIFF_PAY_RADIUS * Y.BAILIFF_PAY_RADIUS then
				add_debt(player:get_player_name(), -Y.BAILIFF_PAYS)
			end
		end
	end
	-- (the Nether's death: its clip, then its dead pose held a while; nether_mobs.lua)
	return grug_mobs.nether_death(self)
end

-- ---- the registrations -----------------------------------------------------------

local function shrink(box)
	local out = {}
	for index = 1, 6 do out[index] = box[index] / ELITE end
	out.rotate = box.rotate
	return out
end

local def = {
	description = "Yokehorn", type = "monster", clock = "any",
	_grug_voice = false,
	_grug_tier = "elite", _grug_fixed_level = Y.LEVEL, _grug_hp_scale = Y.HP_SCALE,
	_grug_authored = true, _grug_unsaved = true, _grug_no_leash = true,
	lifetimer = 30000,
	attack_type = "dogfight", attack_players = true, attack_npcs = false, group_attack = false,
	reach = 4, pathfinding = 1, walk_velocity = 1.2, run_velocity = 2.6, walk_chance = 0,
	jump = false, stepheight = 1.1, fear_height = 3, view_range = 30, knock_back = false,
	fall_damage = false,
	visual = "mesh", mesh = "grug_mobs_nether_boss.b3d", rotate = 0, glow = 6,
	textures = {{SKIN}},
	-- the handover's final size divided by the elite tier's 1.4 (5.2 nodes to the horns)
	visual_size = {x = 1 / ELITE, y = 1 / ELITE, z = 1 / ELITE},
	collisionbox = shrink({-1.5, 0, -1.45, 1.5, 4.85, 1.45}),
	selectionbox = shrink({-2.78, 0, -1.34, 2.78, 5.2, 2.08, rotate = true}),
	makes_footstep_sound = false,
	animation = {
		frame_blend = 0.2,
		stand_start = 0, stand_end = 40, stand_speed = 20, stand_loop = true,
		walk_start = 41, walk_end = 73, walk_speed = 20, walk_loop = true,
		run_start = 41, run_end = 73, run_speed = 30, run_loop = true,
		punch_start = 196, punch_end = 212, punch_speed = 20, punch_loop = false,
		die_start = 723, die_end = 767, die_speed = 20, die_loop = false,
	},
	drops = {},
	water_damage = 0, lava_damage = 0, light_damage = 0,
	do_custom = boss_step,
	on_die = function(self)
		A.boss_died(self)
		return grug_mobs.nether_death(self)
	end,
}

grug_mobs.register_disposition(NAME, "aggressive")
grug_mobs.boss_kit(NAME, def, {
	skills = {intro, dive(Y.DIVES[1]), dive(Y.DIVES[2]), window, foreclose, sweep, pour, yoke,
		collect},
	gap = Y.GAP,
	players = function() return A.players() end,
	clear = kit_clear,
})
grug_mobs.register_mob(NAME, def)
core.registered_entities[NAME]._grug_no_tint = true
-- A boss removed by the engine (an unload, a clearobjects) while the attempt is still his
-- ends it "gone" (the roster released, the coins back), also before his first kit step,
-- when the kit has no attempt to end (kit_clear above never runs then; Round 91 MINIBOSS,
-- the follow-up of BOSS's delta review). After a kill or a wipe the attempt is no longer
-- his (clear sets F to nil first), so this does nothing.
do
	local prototype = core.registered_entities[NAME]
	-- (the prototype inherits mobs_redo's shared callback, which the kit wraps)
	local deactivate = prototype.on_deactivate
	prototype.on_deactivate = function(self, removal)
		local mine = F ~= nil and F.boss == self.object
		local base = deactivate or mobs.mob_class.on_deactivate
		if base then base(self, removal) end
		if mine and F and F.boss == self.object then A.finish("gone") end
	end
end

local bailiff = K.base({
	description = "Bailiff",
	_grug_tier = "normal",
	_grug_no_leash = true,
	attack_type = "dogfight", reach = 2, pathfinding = 1,
	walk_velocity = 1.2, run_velocity = 4.2, walk_chance = 0,
	jump = true, jump_height = 4, stepheight = 1.1, fear_height = 3,
	view_range = 30, group_attack = false, glow = 4,
	mesh = "grug_mobs_nether_imp.b3d",
	textures = {{"grug_mobs_nether_bailiff.png"}},
	visual_size = {x = 1, y = 1},
	collisionbox = {-0.34, 0, -0.325, 0.34, 0.78, 0.325},
	selectionbox = {-0.5, 0, -0.45, 0.5, 1, 0.6, rotate = true},
	animation = {
		stand_start = 0, stand_end = 40, stand_speed = 20, stand_loop = true,
		walk_start = 41, walk_end = 57, walk_speed = 20, walk_loop = true,
		run_start = 41, run_end = 57, run_speed = 32, run_loop = true,
		punch_start = 58, punch_end = 78, punch_speed = 20, punch_loop = false,
		die_start = 137, die_end = 159, die_speed = 20, die_loop = false,
	},
	drops = {},
	do_custom = bailiff_step,
	on_die = bailiff_died,
})
-- They climb out of the lake: his lava and the pool do not hurt them.
bailiff.lava_damage = 0
grug_mobs.register_disposition(BAILIFF, "aggressive")
grug_mobs.register_mob(BAILIFF, bailiff)
core.registered_entities[BAILIFF]._grug_no_tint = true

-- The pour's ring, attached to its carrier (the Expedition's mark's twin, boss_skills.lua:
-- the engine hides a child of the local player in first person, so the carrier's own cue
-- is the status).
core.register_entity(MARK, {
	initial_properties = {
		physical = false, collide_with_objects = false, pointable = false,
		collisionbox = {0, 0, 0, 0, 0, 0}, selectionbox = {0, 0, 0, 0, 0, 0},
		visual = "cube",
		textures = {RING, "blank.png", "blank.png", "blank.png", "blank.png", "blank.png"},
		use_texture_alpha = true, backface_culling = false, shaded = false, glow = 14,
		static_save = false, show_on_minimap = false, damage_texture_modifier = "",
	},
	on_punch = function() return true end,
	on_detach = function(self)
		if self._grug_gone then return end
		self._grug_gone = true
		self.object:remove()
	end,
})

-- While hidden he takes nothing; in the window he takes WINDOW_FACTOR (the fleshy armour
-- group the punch reads, set just before it resolves: a state of the whole mob, plan 3.4).
do
	local prototype = core.registered_entities[NAME]
	local resolve = prototype.on_punch
	prototype.on_punch = function(self, hitter, tflp, caps, dir, damage)
		if F and F.boss == self.object and F.hidden then return true end
		if self.object and type(self.armor) == "number" then
			local factor = (F and F.window and F.boss == self.object) and Y.WINDOW_FACTOR or 1
			self.object:set_armor_groups({fleshy = C.armor(self.armor, factor), immortal = 1})
		end
		return resolve(self, hitter, tflp, caps, dir, damage)
	end
end
-- The arena's guard: only roster players target or hit them (wraps the prototypes above).
A.guard(NAME)
A.guard(BAILIFF)

-- His swings and a Bailiff's hits on a roster player: debt.
-- (Called before the hit resolves: the debt waits a step and counts only a landed hit,
-- health or shield down; a dodge is no hit.)
core.register_on_punchplayer(function(player, hitter)
	local ent = F and hitter and not hitter:is_player() and hitter:get_luaentity()
	if ent and (ent.name == NAME or ent.name == BAILIFF) then
		local name, hp0, absorb0 = player:get_player_name(), player:get_hp(), absorb_of(player)
		core.after(0, function()
			local p = core.get_player_by_name(name)
			if p and landed(p, hp0, absorb0) then add_debt(name, Y.DEBT_SWING) end
		end)
	end
end)

A.register_on_roster(function(name)
	release(name)
end)

A.register_boss({summon = summon, clear = clear})

-- For the fixture, the probe and the documents.
grug_mobs.yokehorn = {
	Y = Y, NAME = NAME, BAILIFF = BAILIFF, MARK = MARK, LINES = LINES, CLIPS = CLIPS,
	COLLECT_TYPE = COLLECT_TYPE, fight = function() return F end, geo = geo,
	add_debt = add_debt, hurt = hurt, throw = throw,
	-- the Pour's variant for this attempt ("a", "b" or "c", Y.POUR_VARIANTS; nil: default)
	set_pour = function(variant)
		if F then F.pour = variant end
	end,
}
