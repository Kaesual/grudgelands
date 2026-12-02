-- Round 90 lane MOBS fixture (LuaJIT, plain 5.1): the Nether's cast. Loads the REAL
-- grug_mobs nether_cast.lua, nether_mobs.lua and nether_places.lua, the REAL
-- grug_nether gas (gas_chain.lua, gas.lua), the REAL grug_core nether.lua, homing.lua,
-- map_reset.lua and nether_reset.lua, grug_mobs env_damage.lua, and GEN's REAL
-- generator (layout, raster, walk) for generated layouts, on a small fake engine.
-- (Round 90 FIGHT, after the user's first test: the worm's homing shot, the reach across
-- caverns, the Cradleback's clutch, no hop, no frozen pose.)
--   A  the clips: every phase lasts its clip's frames at 20 a second
--   W  the Suturemaw's cycle: the shot, then the rest until the next (8.2 s shot to
--      shot); through its real step: it takes a player in sight, shoots at once without
--      a warning (no line, no "!!"), a shot locked on the target (the surface mobs'
--      homing lock) from over its mouth, the shoot clip and then the stand loop, always
--      normally vulnerable, turned to its target at every step; never a player in the
--      arrival hall
--   K  no hop and no frozen pose: the worms' jump height 0 (mobs_redo's do_jump), and over
--      whole cycles no one-shot clip of the worm or the Cradleback holds its last frame
--   B  the Cradleback's cycle and windows: stuck from anywhere, the shoulder only from
--      her exposed side and only frames 5 to 45, little elsewhere; the side test; the
--      grooves read from the floor (cut at a wall and at a step of two); the clutch fills
--      the target's groove and a neighbour, the third dry; through her real step: the
--      lit grooves marked along both edges with a warning line, the eggs leave at the
--      release's frame 8 and sweep their grooves across the whole width (a player at a
--      groove's edge is hit, one in the dry groove never, nobody twice), then crack into
--      poison over the grooves' far part that hurts once a second for its time; the
--      shoulder; the armour group a punch reads
--   I  the Wickling's fuse, and the gas burst through the real grug_nether.gas: a
--      fight in a ready cloud lights the fuse (two seconds, the warning), the burst hurts
--      every player in the cloud by 25 % and no creature, the Wickling and its pack
--      included (ruling 13), nobody outside it; a spent cloud lights no second fuse;
--      outside gas and outside a fight nothing
--   L  the reach: the Nether proper, never the hall or above the band, a shooter's range;
--      the veto every prototype carries; a Wickling whose target steps into the hall
--      resets home, one far off in the band stays its target (its chase leash decides)
--   P  the places from generated layouts over several world seeds and Nether records:
--      the mini-boss at the first site, a pack at every pack place, a worm at every
--      lurk outside her nest; every spot a walking cell of the walk data; a pack's
--      spots outside every gas cloud; the mini-boss site holds a dry floor of 9 x 9 with
--      four free rows and her three grooves (the handover's figure; GEN's guarantee is
--      measured here); the index finds them
--   W3/U/U2/V/H/S  the worm on the height field, the give-up, the punch from beyond its
--      reach, the hints, stuns
--   R  respawn: a place fills only when a player in the Nether is near and its block is
--      active; a cleared pack stays empty for its time, saved, then fills whole; members
--      lost to an unload come back, the dead do not
--   Z  (Round 90 LURK, the user's rulings 16 and 19 after the second test) the buried
--      worm: its place fills with its rim only, which no hit, shot, area, effect, gas or
--      lava reaches and nothing targets; a player within its wake in sight brings it
--      out (never from the hall, behind rock, beyond the wake, a player it gave up),
--      its whole field with it (two and three), no shot before the emerge's end; without
--      a target it sinks and its rim comes back; a dead one's place comes back buried
--      while its field fights; an unload or a restart leaves it buried; the coin and the
--      time unchanged; a player dead or gone mid-emerge
--   CL the Cradleback's clutch goes at the named player on four sides and a diagonal:
--      her mouth, the lit grooves and the sweep's hit follow the target; a clutch with
--      nobody to aim at shows no marks
--   G  the reward: ten coins every kill, the item of the boss-drop band once per
--      character and Nether reset (the real nether_reset.lua: a reset between, the
--      character catching up where it stands through register_on_relocate), the
--      respawn times cleared by the reset's world part
-- Usage: luajit tools/r90_mobs/portable_test.lua <repo>
local repo = arg and arg[1] or "."
local failures, checks = 0, 0
-- R90_MOBS_VERBOSE=1 prints the passing checks too (their labels carry the measurements).
local VERBOSE = os.getenv("R90_MOBS_VERBOSE") == "1"
local function check(ok, label)
	checks = checks + 1
	if not ok then
		failures = failures + 1
		print("FAIL " .. label)
	elseif VERBOSE then
		print("ok " .. label)
	end
	return ok
end
local function eq(a, b, label)
	return check(a == b, label .. " (got " .. tostring(a) .. ", expected " .. tostring(b) .. ")")
end
local function near(a, b, eps) return math.abs(a - b) <= (eps or 1e-6) end
local function read(path)
	local f = assert(io.open(repo .. "/" .. path, "rb"))
	local text = f:read("*a")
	f:close()
	return text
end
local function deep_copy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = deep_copy(x) end
	return out
end
table.copy = deep_copy

-- ---- the fake engine ------------------------------------------------------------------

vector = {
	new = function(x, y, z)
		if type(x) == "table" then return {x = x.x, y = x.y, z = x.z} end
		return {x = x, y = y, z = z}
	end,
	add = function(a, b) return {x = a.x + b.x, y = a.y + b.y, z = a.z + b.z} end,
	subtract = function(a, b) return {x = a.x - b.x, y = a.y - b.y, z = a.z - b.z} end,
	multiply = function(a, s) return {x = a.x * s, y = a.y * s, z = a.z * s} end,
	offset = function(a, x, y, z) return {x = a.x + x, y = a.y + y, z = a.z + z} end,
	length = function(a) return math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z) end,
	distance = function(a, b)
		local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
		return math.sqrt(dx * dx + dy * dy + dz * dz)
	end,
}

local function new_store(t)
	t = t or {}
	local s = {data = t}
	function s.get_string(_, k) return t[k] or "" end
	function s.set_string(_, k, v) if v == "" then t[k] = nil else t[k] = v end end
	function s.get_int(_, k) return math.floor(tonumber(t[k]) or 0) end
	function s.set_int(_, k, v) t[k] = tostring(v) end
	return s
end

local function serialize(v)
	local t = type(v)
	if t == "number" then return ("%.17g"):format(v) end
	if t == "string" then return ("%q"):format(v) end
	if t == "boolean" then return tostring(v) end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	local out = {}
	for _, k in ipairs(keys) do out[#out + 1] = "[" .. serialize(k) .. "]=" .. serialize(v[k]) end
	return "{" .. table.concat(out, ",") .. "}"
end
local function deserialize(text)
	local fn = loadstring("return " .. text)
	if not fn then return nil end
	setfenv(fn, {})
	local ok, v = pcall(fn)
	return ok and v or nil
end

-- ItemStack: "name [count]".
function ItemStack(text)
	if type(text) == "table" then return text end
	local name, count = tostring(text or ""):match("^(%S*)%s*(%d*)$")
	count = tonumber(count) or (name ~= "" and 1 or 0)
	local s = {name = name, count = count}
	function s.get_name() return s.name end
	function s.get_count() return s.count end
	function s.is_empty() return s.count == 0 or s.name == "" end
	function s.get_stack_max() return 99 end
	return s
end

local clock_us = 5000000
local now_s = 1000000
local real_time = os.time
os.time = function() return now_s end

local objects = {}      -- live fake objects
local particles_played = {}
local added_items = {}
local active_blocks = true
local entities = {}     -- name -> prototype (registered_entities)

local function player_of(name, pos, hp_max)
	local meta = new_store()
	local p = {name = name, pos = pos, hp = hp_max or 2000, hp_max = hp_max or 2000,
		punches = {}, inv = {}}
	function p:is_player() return true end
	function p:get_player_name() return self.name end
	function p:get_pos() return self.pos and {x = self.pos.x, y = self.pos.y, z = self.pos.z} end
	function p:get_hp() return self.hp end
	function p:set_hp(v, reason)
		-- a hit without a push (a punch reason naming its source): recorded apart
		if reason and reason.type == "punch" then
			self.still = self.still or {}
			self.still[#self.still + 1] = {amount = self.hp - v, object = reason.object}
		end
		self.hp = v
	end
	function p:get_properties() return {hp_max = self.hp_max} end
	function p:get_meta() return meta end
	function p:get_velocity() return {x = 0, y = 0, z = 0} end
	function p:get_attach() return nil end
	function p:punch(from, _, caps)
		local dmg = caps.damage_groups.fleshy
		self.punches[#self.punches + 1] = dmg
		self.hp = self.hp - math.floor(dmg)
	end
	objects[#objects + 1] = p
	return p
end

local function player_by_name(name)
	for _, o in ipairs(objects) do
		if o.name == name and o.is_player and o:is_player() and o.pos then return o end
	end
end

local function object_of(pos, ent)
	local o = {pos = pos, yaw = 0, vel = {x = 0, y = 0, z = 0}, ent = ent, armor = {},
		removed = false}
	function o:get_pos() return (not self.removed) and {x = self.pos.x, y = self.pos.y, z = self.pos.z} or nil end
	function o:set_pos(p) self.pos = {x = p.x, y = p.y, z = p.z} end
	function o:get_yaw() return self.yaw end
	function o:set_yaw(y) self.yaw = y end
	function o:set_velocity(v) self.vel = v end
	function o:get_velocity() return self.vel end
	function o:get_luaentity() return (not self.removed) and self.ent or nil end
	function o:is_player() return false end
	function o:set_armor_groups(g) self.armor = g end
	function o:get_armor_groups() return self.armor end
	function o:get_properties() return {hp_max = self.ent and self.ent.hp_max or 1,
		collisionbox = {0, 0, 0, 0, 0, 0}} end
	function o:set_properties() end
	function o:set_animation(range, speed) self.anim = {range = range, speed = speed} end
	function o:set_bone_override(bone, override)
		self.bones = self.bones or {}
		self.bones[bone] = override
	end
	function o:remove() self.removed = true end
	if ent then ent.object = o end
	objects[#objects + 1] = o
	return o
end

local function is_player(o) return type(o) == "table" and o.is_player ~= nil and o:is_player() end

core = {
	settings = {
		get = function() return nil end,
		get_bool = function(_, _, d) return d end,
	},
	registered_entities = entities,
	registered_nodes = {},
	register_node = function() end,
	get_item_group = function() return 0 end,
	get_modpath = function(mod)
		if mod == "grug_nether" then return repo .. "/mods/ITEMS/grug_nether" end
		if mod == "grug_mobs" then return repo .. "/mods/ENTITIES/grug_mobs" end
		return repo
	end,
	get_current_modname = function() return "grug_mobs" end,
	get_us_time = function() return clock_us end,
	log = function() end,
	chat_send_all = function() end,
	serialize = serialize,
	deserialize = deserialize,
	is_player = is_player,
	register_craftitem = function(name, def) entities["item:" .. name] = def end,
	add_item = function(pos, stack) added_items[#added_items + 1] = stack end,
	compare_block_status = function() return active_blocks end,
	-- (the cast asks its own sight since the Round 90 follow-up, grug_mobs.nether_sees; this
	-- stub says what the engine says with a torch on the line, so a call shows)
	line_of_sight = function() return false end,
	get_objects_inside_radius = function(pos, r)
		local out = {}
		for _, o in ipairs(objects) do
			local p = o:get_pos()
			if p and vector.distance(p, pos) <= r and not o.removed then out[#out + 1] = o end
		end
		return out
	end,
	add_entity = function(pos, name)
		local proto = entities[name]
		if not proto then return nil end
		local ent = setmetatable({name = name, temp = {}, health = 1000}, {__index = proto})
		local o = object_of({x = pos.x, y = pos.y, z = pos.z}, ent)
		if proto.on_activate then proto.on_activate(ent, "", 0) end
		return o
	end,
	register_entity = function(name, def)
		local proto = {}
		for k, v in pairs(def) do proto[k] = v end
		entities[name] = proto
	end,
	get_player_by_name = function(name) return player_by_name(name) end,
	find_nodes_in_area = function() return {} end,
	find_node_near = function() return nil end,
	add_particle = function() end,
	add_particlespawner = function() end,
}
local hooks = {}
local function on(kind)
	return function(fn)
		hooks[kind] = hooks[kind] or {}
		table.insert(hooks[kind], fn)
	end
end
core.register_globalstep = on("step")
core.register_on_mods_loaded = on("mods_loaded")
core.register_on_placenode = on("place")
core.register_on_joinplayer = on("join")
core.register_on_newplayer = on("newplayer")
core.register_on_leaveplayer = on("leave")
core.register_on_shutdown = on("shutdown")
core.register_on_dieplayer = on("die")
core.register_on_respawnplayer = on("respawn")
local function fire(kind, ...)
	for _, fn in ipairs(hooks[kind] or {}) do fn(...) end
end
local function step(dtime)
	clock_us = clock_us + math.floor(dtime * 1e6 + 0.5)
	fire("step", dtime)
end

-- grug_core: the real zone and reset files, the particle registry recorded.
grug_core = {}
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
grug_core.nether = Z
local registry = {}
grug_core.particles = {
	register = function(id, emitters, sample)
		assert(not registry[id], "particle id twice: " .. id)
		local list = type(emitters) == "function" and emitters(sample or {}) or emitters
		for _, e in ipairs(list) do
			assert(e.n >= 1 and e.n <= 128, id .. ": n")
			assert(e.exp[2] <= 3, id .. ": exp")
			assert(e.kind == "single" or (e.time and e.time <= 1), id .. ": spawner time")
		end
		registry[id] = emitters
	end,
	play = function(id, frame)
		particles_played[#particles_played + 1] = {id = id, frame = frame}
	end,
}
local passes = {}
grug_core.register_player_pass = function(_, fn) passes[#passes + 1] = fn end
grug_core.register_hazard_damage = function() end
grug_core.register_death_cause = function() end
grug_core.register_world_exception = function() end
grug_core.feed_item = function() end
local flashes = {}
local pushes = {}
grug_core.push_player = function(player, from, speed)
	pushes[#pushes + 1] = {name = player:get_player_name(), from = from, speed = speed,
		at = player:get_pos()}
end
grug_core.flash = function(player, text)
	flashes[#flashes + 1] = {name = player:get_player_name(), text = text, us = clock_us}
end
grug_core.feed = function() end
grug_core.player_body = function() return {collisionbox = {-0.3, 0, -0.3, 0.3, 1.8, 0.3}} end
-- The real target lock the surface mobs' homing shots take (the worm's since ruling 5).
dofile(repo .. "/mods/CORE/grug_core/homing.lua")
local warning_lines = {}
grug_core.warning_line = function(players, text)
	local names = {}
	for _, p in ipairs(players) do names[#names + 1] = p:get_player_name() end
	warning_lines[#warning_lines + 1] = {names = names, text = text}
	return #names
end

-- grug_mobs: the seams the three files call, recorded.
local registered = {}
local resets, evades, homes = {}, {}, {}
local ledger_calls, boss_kill_callbacks = {}, {}
grug_mobs = {
	storage = nil, -- per boot
	register_disposition = function() end,
	register_mob = function(name, def)
		registered[name] = def
		local proto = {}
		for k, v in pairs(def) do proto[k] = v end
		proto.armor = proto.armor or 100
		proto.on_punch = function(self) self.resolved_armor = self.object.armor.fleshy end
		proto.set_animation = function(self, clip)
			self.clip = clip
			self.animation_current = clip
			self.clip_log = self.clip_log or {}
			self.clip_log[#self.clip_log + 1] = {clip = clip, us = clock_us}
		end
		proto.update_tag = function() end
		proto.do_attack = function(self, player) self.attack = player; self.state = "attack" end
		proto.stop_attack = function(self) self.attack = nil; self.state = "stand" end
		proto.set_velocity = function() end
		entities[name] = proto
	end,
	register_homing_arrow = function(name, def)
		local proto = {}
		for k, v in pairs(def) do proto[k] = v end
		entities[name] = proto
	end,
	stamp_straight_arrow = function(ent, mob)
		ent._grug_straight = true
		ent._grug_skip = mob.attack
		ent._grug_source = mob.object
	end,
	poison_player = function(player, ticks)
		player.poisoned = (player.poisoned or 0) + ticks
	end,
	root = function(ent, d) ent.rooted = d end,
	reset_home = function(self)
		resets[#resets + 1] = self; self.attack = nil; self.state = "stand"
		if self.hp_max then self.health = self.hp_max end
	end,

	evade_home = function(self) evades[#evades + 1] = self end,
	place_on_ground = function(object, pos) object:set_pos(pos) end,
	add_entity_unsaved = function(pos, name) return core.add_entity(pos, name) end,
	boss_attempt_reset = function() end,
	boss_settle = function(id, self, race, credit_as)
		ledger_calls[#ledger_calls + 1] = {id = id, credit_as = credit_as}
	end,
	register_on_boss_kill = function(fn) boss_kill_callbacks[#boss_kill_callbacks + 1] = fn end,
	settle_mob_death = function() return true end,
	-- (Round 91 MINIBOSS: nether_mobs.lua loads the mini-bosses, which declare their boss kit;
	-- the kit is not loaded here, its declaration a no-op)
	boss_kit = function() end,
	kit_clip = function() end,
}
mobs = {has_priv = function() return false end}
function mobs:is_invisible() return false end
dofile(repo .. "/mods/ENTITIES/grug_mobs/env_damage.lua")

-- The real gas (grug_nether).
grug_nether = {}
dofile(repo .. "/mods/ITEMS/grug_nether/gas.lua")
local gas, chain = grug_nether.gas, grug_nether.gas_chain

local C = dofile(repo .. "/mods/ENTITIES/grug_mobs/nether_cast.lua")
local W, I, B = C.SUTUREMAW, C.WICKLING, C.CRADLEBACK

-- ---- A. the clips ---------------------------------------------------------------------

local mobs_text = read("mods/ENTITIES/grug_mobs/nether_mobs.lua")
local function frames(mob_marker, clip)
	local from = mobs_text:find(mob_marker, 1, true)
	local s, e = mobs_text:match(clip .. "_start = (%d+), " .. clip .. "_end = (%d+)", from)
	return s and (tonumber(e) - tonumber(s) + 1) / 20 or nil
end
for _, case in ipairs({
	{"Suturemaw", "shoot", W.spit},
	{"Wickling", "fuse", I.fuse}, {"Wickling", "flash", I.flash},
	{"Cradleback", "shoot", B.spit},
	{"Cradleback", "clutch", B.clutch_warn}, {"Cradleback", "release", B.release},
	{"Cradleback", "shoulder", B.shoulder}}) do
	local t = frames('"' .. case[1] .. '"', case[2])
	check(t and near(t, case[3]), "A " .. case[1] .. " " .. case[2] .. " lasts its clip (" ..
		tostring(t) .. " s)")
end
check(near(B.open_at, 5 / 20) and near(B.close_at, 45 / 20),
	"A the shoulder window is frames 5 to 45 of its clip")
check(near(B.release_at, 8 / 20) and B.release_at < B.release,
	"A the eggs leave at the release's frame 8 (the eggs' \"released\" key)")
do
	local from = mobs_text:find('"Suturemaw"', 1, true)
	local worm_def = mobs_text:sub(from, mobs_text:find('"Wickling"', from, true))
	check(not worm_def:find("warn_start", 1, true) and not worm_def:find("stuck_start", 1, true),
		"A the worm plays no warning clip and no stuck clip any more (ruling 5)")
end

-- ---- W. the Suturemaw's cycle ------------------------------------------------------------

local function run(st, phases, engaged, seconds, dt)
	local seen = {}
	local t = 0
	while t < seconds - 1e-9 do
		local entered = C.cycle_step(st, dt or 0.05, phases, engaged)
		if entered then seen[#seen + 1] = entered end
		t = t + (dt or 0.05)
	end
	return seen
end
do
	local st = {}
	-- (a phase starts whole on the step after the last one ends: up to a step a phase)
	local seen = run(st, C.WORM_PHASES, true, W.spit + W.rest + 0.15)
	eq(table.concat(seen, ","), "spit,rest,spit", "W the worm's cycle: the shot at once, the rest, the next")
	check(near(W.spit + W.rest, 8.2), "W shot to shot 8.2 s, the first version's cycle (ruling 9)")
	eq(C.WORM_PHASES[1][1], "spit", "W no warning before the shot (ruling 5)")
	st = {}
	run(st, C.WORM_PHASES, false, W.spit + W.rest + 0.2)
	eq(st.phase, nil, "W no target, no cycle")
	st = {}
	C.cycle_step(st, 0.05, C.WORM_PHASES, true)
	C.cycle_abort(st)
	eq(st.phase, nil, "W a shot that cannot fly aborts to idle")
	check(next(C.WORM_WARNINGS) == nil, "W nothing of its cycle is a warning")
	check(C.worm_factor == nil and W.inside == nil and W.outside == nil and W.stuck == nil,
		"W no window: always normally vulnerable (ruling 5)")
	eq(C.armor(100, 0.25), 25, "W the armour group for a quarter")
	eq(C.armor(80, 1.5), 120, "W the armour group for one and a half")
end

-- ---- B. the Cradleback's windows, side and grooves --------------------------------------

do
	local st = {}
	local total = 0
	for _, ph in ipairs(C.BROOD_PHASES) do total = total + ph[2] end
	local seen = run(st, C.BROOD_PHASES, true, total + 0.55)
	eq(table.concat(seen, ","),
		"spit,recover,clutch_warn,release,shoulder,rest,spit", "B her cycle: the worm's shot, then her clutch")
	check(near(total, 15.75), "B her cycle keeps the first version's 15.75 s (ruling 9)")
	local me = {x = 0, y = 0, z = 0}
	local left, right = {x = -2, y = 0, z = 0.3}, {x = 2, y = 0, z = 0.3}
	check(C.exposed(0, me, left) and not C.exposed(0, me, right) and
		not C.exposed(0, me, {x = 0.2, y = 0, z = 2}), "B yaw 0: her exposed side is -x")
	-- Facing -x (yaw pi/2), her local +X is world +z: the exposed side is -z.
	check(C.exposed(math.pi / 2, me, {x = 0, y = 0, z = -2}) and
		not C.exposed(math.pi / 2, me, {x = 0, y = 0, z = 2}), "B yaw pi/2: exposed side -z")
	check(C.BROOD_PHASES[1][1] == "spit" and not C.BROOD_WARNINGS.spit and B.stuck == nil and
		B.inside == nil, "B her strike is the worm's: no warning, no stuck window (ruling 12)")
	eq(C.brood_factor({phase = "spit", t = 0.1}, false), B.outside, "B her shot: no window")
	eq(C.brood_factor({phase = "recover", t = 3}, true), B.outside, "B nor after it")
	check(near(B.outside, 0.4), "B outside her shoulder window 0.4 (0.25 with the stuck window)")
	-- the group's time on her stays: a cycle's mean factor from her exposed side, before and now
	local old_mean = (3 * 1 + 2 * B.raised + (15.75 - 5) * 0.25) / 15.75
	local new_mean = (2 * B.raised + (15.75 - 2) * B.outside) / 15.75
	check(math.abs(new_mean - old_mean) / old_mean < 0.03, ("B a cycle's mean factor %.3f (it was %.3f)"):format(
		new_mean, old_mean))
	eq(C.brood_factor({phase = "shoulder", t = 0.1}, true), B.outside, "B shoulder before frame 5")
	eq(C.brood_factor({phase = "shoulder", t = 1}, true), B.raised, "B shoulder, exposed side: raised")
	eq(C.brood_factor({phase = "shoulder", t = 1}, false), B.outside, "B shoulder, wrong side: little")
	eq(C.brood_factor({phase = "shoulder", t = 2.3}, true), B.outside, "B shoulder after frame 45")
	eq(C.brood_factor({phase = "release", t = 0.6}, true), B.outside, "B the eggs' roll is no window")
	-- grooves on a synthetic floor: flat at y 10 in a 30 x 30 room round 0, 0 ...
	local function room(x, z) if math.abs(x) <= 15 and math.abs(z) <= 15 then return 10 end end
	local g = C.pick_grooves(room, {x = 0, y = 10, z = 0})
	eq(g.shortest, B.lane_len, "B a large flat floor: full grooves")
	eq(g.fx .. "," .. g.fz, "0,1", "B the first facing of equals")
	check(near(g.yaw, 0), "B yaw of +z is 0")
	eq(g.lanes[1].points[1].x .. "," .. g.lanes[1].points[1].z, "-3,3",
		"B the first groove's head: local x -3, lane_start in front")
	-- ... a wall at z 6 in front cuts +z: the next facing wins
	local function walled(x, z) if z >= 6 then return nil end return room(x, z) end
	g = C.pick_grooves(walled, {x = 0, y = 10, z = 0})
	eq(g.fx .. "," .. g.fz .. " " .. g.shortest, "1,0 8", "B a wall in front: another facing")
	-- ... a step of one is walked, a step of two cuts
	local function stepped(x, z)
		if z >= 7 then return 11 end
		return 10
	end
	local lanes = C.lanes(stepped, {x = 0, y = 10, z = 0}, 0, 1)
	-- (the middle groove reaches back to a node in front of her since Round 91 DEATH: two points more)
	eq(#lanes[2].points, B.lane_start - B.mid_start + B.lane_len, "B a step of one stays in the groove")
	eq(lanes[2].points[#lanes[2].points].y, 11, "B the groove follows the floor's height")
	local function cliff(x, z) if z >= 7 then return 12 end return 10 end
	lanes = C.lanes(cliff, {x = 0, y = 10, z = 0}, 0, 1)
	eq(#lanes[2].points, 7 - B.mid_start, "B a step of two ends the groove")
	-- the clutch fills the target's groove and a neighbour (ruling 7), the third dry
	local function lit_of(lateral, r2)
		local lit, dry = C.pick_lit(lateral, function(n) return n == 2 and r2 or 1 end)
		local list = {}
		for lane = 1, 3 do if lit[lane] then list[#list + 1] = lane end end
		return table.concat(list, "+") .. " dry " .. dry
	end
	eq(lit_of(-3), "1+2 dry 3", "B the target in the left groove: it and the middle")
	eq(lit_of(-1.6), "1+2 dry 3", "B at the left groove's inner edge: still the left")
	eq(lit_of(-6), "1+2 dry 3", "B beside the left groove: the left")
	eq(lit_of(3.2), "2+3 dry 1", "B in the right groove: it and the middle")
	eq(lit_of(0, 1), "1+2 dry 3", "B in the middle groove: it and one side (a roll)")
	eq(lit_of(1.5, 2), "2+3 dry 1", "B at the middle groove's edge: the middle and the other side")
	local lit = C.pick_lit(nil, function(n) return n end)
	check(lit[3] and lit[2] and not lit[1], "B without a target a rolled groove and its neighbour")
	-- the frame round her: facing +z her grooves' local x is world +x (C.lanes: rx = fz, -fx)
	local a, l = C.lane_frame({x = 10, y = 0, z = 10}, 0, 1, {x = 7, y = 0, z = 15})
	check(near(a, 5) and near(l, -3), "B along and lateral in her facing's frame")
	check(C.in_band(-3, 5, -1.5, 3, 10) and C.in_band(-3, 5, -4.5, 3, 10) and
		not C.in_band(-3, 5, -1.4, 3, 10) and not C.in_band(-3, 2.9, -3, 3, 10),
		"B a groove's band is its whole width (1.5 to each side), between its ends")
	local e0, end0 = C.egg_along(8, 0)
	local e1, end1 = C.egg_along(8, 0.35)
	local e2, end2 = C.egg_along(8, 0.7)
	check(near(e0, B.lane_start) and not end0 and near(e1, B.lane_start + 3.5) and not end1 and
		near(e2, B.lane_start + 7) and end2, "B an egg crosses a groove of eight in 0.7 s")
	local f0, t0 = C.pool_span(8)
	check(near(f0, B.lane_start + 8 - B.pool_len - 0.5) and near(t0, B.lane_start + 7.5),
		"B the poison covers a groove's last " .. B.pool_len .. " nodes")
	f0 = C.pool_span(3)
	check(near(f0, B.lane_start - 0.5), "B and a short groove whole")
	local p = C.egg_at({{x = 0, y = 0, z = 0}, {x = 0, y = 0, z = 4}}, 0.5)
	check(near(p.z, 2), "B an egg halfway down its groove")
end

-- ---- I. the Wickling's fuse --------------------------------------------------------------

do
	local st = {}
	eq(C.imp_step(st, 0.1, true, false), nil, "I outside gas no fuse")
	eq(C.imp_step(st, 0.1, false, true), nil, "I outside a fight no fuse")
	eq(C.imp_step(st, 0.1, true, true), "fuse", "I a fight in a ready cloud lights the fuse")
	local events, t = {}, 0
	while t < I.fuse + I.flash + 0.2 do
		local e = C.imp_step(st, 0.05, true, true)
		if e then events[#events + 1] = e .. "@" .. ("%.2f"):format(t + 0.05) end
		t = t + 0.05
	end
	eq(events[1], "burst@" .. ("%.2f"):format(I.fuse), "I the burst two seconds later")
	eq(events[2], "free@" .. ("%.2f"):format(I.fuse + I.flash), "I free after the flash")
	eq(C.imp_step(st, 0.1, true, true), nil, "I no new fuse while it rests")
end

-- I2: through the real gas: a cloud, a Wickling in it with two packmates, a player in it
-- and one outside, a packmate outside.
local last_ring
local function fake_mob(name, pos, hp)
	local ent = setmetatable({name = name, health = hp, hp_max = hp, _cmi_is_mob = true,
		_grug_tier = "normal", temp = {}}, {__index = entities[name] or {}})
	function ent:check_for_death() self.checked = true end
	object_of({x = pos.x, y = pos.y, z = pos.z}, ent)
	return ent
end
do
	gas.clear()
	check(gas.add("g1", {x = 100, y = 11, z = 100, r = 4}), "I2 a cloud added")
	local imp = fake_mob("grug_mobs:nether_imp", {x = 101, y = 10, z = 100}, 1000)
	local mate = fake_mob("grug_mobs:nether_imp", {x = 99, y = 10, z = 101}, 1000)
	local mate2 = fake_mob("grug_mobs:nether_imp", {x = 100, y = 10, z = 98}, 1000)
	local away = fake_mob("grug_mobs:nether_imp", {x = 110, y = 10, z = 100}, 1000)
	local inside = player_of("in", {x = 102, y = 10, z = 101}, 2000)
	local outside = player_of("out", {x = 112, y = 10, z = 100}, 2000)
	local now = clock_us / 1e6
	check(C.ready_gas_at(chain, gas.state, imp.object:get_pos(), now) ~= nil,
		"I2 the Wickling stands in a ready cloud")
	check(C.ready_gas_at(chain, gas.state, away.object:get_pos(), now) == nil,
		"I2 the far one does not")
	local st = {}
	local burst = false
	local t = 0
	while t < I.fuse + 0.5 and not burst do
		local ready = C.ready_gas_at(chain, gas.state, imp.object:get_pos(), clock_us / 1e6) ~= nil
		local e = C.imp_step(st, 0.05, true, ready or st.phase ~= nil)
		if e == "burst" then
			burst = true
			eq(gas.ignite_at(imp.object:get_pos()), 1, "I2 the fuse lights the cloud")
		end
		step(0.05)
		t = t + 0.05
	end
	for _ = 1, 10 do step(0.1) end
	check(burst, "I2 the fuse burst")
	-- (the user's ruling 13: gas hurts players only; the first version took a quarter)
	eq(imp.health, 1000, "I2 the burst spares the Wickling that lit it")
	eq(mate.health, 1000, "I2 and a packmate in the cloud")
	eq(mate2.health, 1000, "I2 and the other packmate")
	eq(away.health, 1000, "I2 a packmate outside the cloud nothing")
	eq(inside.hp, 1500, "I2 a player in the cloud a quarter of his health")
	eq(outside.hp, 2000, "I2 a player outside nothing")
	check(C.ready_gas_at(chain, gas.state, imp.object:get_pos(), clock_us / 1e6) == nil,
		"I2 the spent cloud lights no second fuse")
	for _, o in ipairs({imp, mate, mate2, away}) do o.object.removed = true end
	inside.pos, outside.pos = nil, nil
	gas.clear()
end

-- ---- L. the leash ------------------------------------------------------------------------

do
	-- the reach (ruling 4): no cavern bound; the zone, and a shooter's range
	local me = {x = 0, y = -6000, z = 0}
	check(C.may_reach("nether", me, {x = 23.9, y = -6000, z = 0}, W.spit_range), "L a worm reaches 23.9 nodes off")
	check(not C.may_reach("nether", me, {x = 24.1, y = -6000, z = 0}, W.spit_range), "L not 24.1")
	check(not C.may_reach("nether", me, {x = 17, y = -5983, z = 0}, W.spit_range),
		"L the range counts up and down too (17 across, 17 up)")
	check(not C.may_reach("hall", me, {x = 2, y = -6000, z = 0}, W.spit_range), "L never in the hall")
	check(not C.may_reach(nil, me, {x = 2, y = -6000, z = 0}, W.spit_range), "L never above the band")
	check(C.may_reach("nether", me, {x = 200, y = -6000, z = 0}, nil, I.reach_dy),
		"L without a range (the Wickling): anywhere across, its chase leash decides")
	check(C.may_reach("nether", me, {x = 2, y = -6000 - I.reach_dy, z = 0}, nil, I.reach_dy) and
		not C.may_reach("nether", me, {x = 2, y = -6000 + I.reach_dy + 0.5, z = 0}, nil, I.reach_dy),
		"L but only " .. I.reach_dy .. " rows up or down")
	check(C.places({bosses = {}, packs = {}, lurks = {{site = 1, pos = {x = 1, y = 2, z = 3}}}})[1] ~= nil,
		"L a worm's place needs no leash box from the layout")
end

-- ---- the generator, for P, R and the step tests ----------------------------------------

local GEN = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local N = dofile(GEN .. "/layout.lua")
local R = dofile(GEN .. "/raster.lua")(Z)
local Wk = dofile(GEN .. "/walk.lua")(R)
local function params()
	return N.params({level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)})
end
-- The read interface of grug_mapgen.nether (main.lua), over one layout.
local function interface(layout, record)
	local c = R.compile(layout, N.shape_box)
	local by = N.site_index(layout)
	local floors = {}
	local M = {ready = true, level = 1, record = record or 0, layout = layout,
		hall = layout.hall, placements = layout.placements, c = c}
	function M.site(id) return by[id] end
	function M.floor(k)
		if not floors[k] then floors[k] = Wk.floor(c, layout, k) end
		return floors[k]
	end
	function M.walk_at(pos)
		local p = layout.params
		for k, y in ipairs(layout.floors) do
			if pos.y >= y - p.vary - 3 + Wk.REL_LO and pos.y <= y + p.vary + 3 + Wk.REL_HI then
				local f = M.floor(k)
				local x, z = math.floor(pos.x + 0.5) - f.x0, math.floor(pos.z + 0.5) - f.z0
				if x >= 0 and z >= 0 and x < f.sx and z < f.sz then return f, z * f.sx + x + 1 end
			end
		end
		return nil
	end
	return M
end

-- The generated nodes as the engine's raycast meets them: the solid boxes of a region's
-- node (rock and brimstone full; a slab, a stair and an outer stair as grug_nether's node
-- boxes, turned as raster.lua's RISE and OUTER_HIGH say).
local SOLID = {[Wk.IDS.rock] = true, [Wk.IDS.brimstone] = true}
local function node_boxes(g, x, y, z)
	local id = g.node(x, y, z)
	if SOLID[id] then return {{x - .5, y - .5, z - .5, x + .5, y + .5, z + .5}} end
	if id ~= Wk.IDS.stair and id ~= Wk.IDS.slab and id ~= Wk.IDS.outer then return nil end
	local out = {{x - .5, y - .5, z - .5, x + .5, y, z + .5}}
	local p2 = g.param2(x, y, z)
	local hx, hz
	if id == Wk.IDS.stair then
		hx, hz = R.RISE[p2][1], R.RISE[p2][2]
	elseif id == Wk.IDS.outer then
		hx, hz = R.OUTER_HIGH[p2][1], R.OUTER_HIGH[p2][2]
	end
	if hx then
		local x1, x2, z1, z2 = x - .5, x + .5, z - .5, z + .5
		if hx == 1 then x1 = x elseif hx == -1 then x2 = x end
		if hz == 1 then z1 = z elseif hz == -1 then z2 = z end
		out[2] = {x1, y, z1, x2, y + .5, z2}
	end
	return out
end
-- The first point of a -> b inside a solid box of g (sampled finely), or nil.
local function first_box_hit(g, a, b)
	local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
	local len = math.sqrt(dx * dx + dy * dy + dz * dz)
	local n = math.max(1, math.ceil(len / math.min(0.05, len / 200)))
	for i = 0, n do
		local t = i / n
		local px, py, pz = a.x + dx * t, a.y + dy * t, a.z + dz * t
		local nx, ny, nz = math.floor(px + .5), math.floor(py + .5), math.floor(pz + .5)
		for _, bb in ipairs(node_boxes(g, nx, ny, nz) or {}) do
			if px >= bb[1] and px <= bb[4] and py >= bb[2] and py <= bb[5] and pz >= bb[3] and
					pz <= bb[6] then
				return {x = px, y = py, z = pz}, {x = nx, y = ny, z = nz}
			end
		end
	end
	return nil
end
-- core.raycast over `ray_world` (a Wk.region; nil: nothing in the way): the first solid
-- node, as the engine yields it; core.get_node names what stands there (the homing lock's
-- sight test reads its walkable flag).
local ray_world
core.registered_nodes["fixture:solid"] = {walkable = true}
core.get_node = function(p)
	local solid = ray_world and node_boxes(ray_world, math.floor(p.x + 0.5), math.floor(p.y + 0.5),
		math.floor(p.z + 0.5))
	return {name = solid and "fixture:solid" or "air"}
end
-- Nodes a test puts on a ray (Round 90 follow-up, the cast's sight): `ray_extra(a, b)`
-- names the node standing on that line ("fixture:torch", "fixture:rock", "fixture:lava"),
-- or nil; it is yielded before the world's hit, at the line's middle, and
-- core.get_node_or_nil names it there.
local ray_extra
local extra_names = {}
core.registered_nodes["fixture:torch"] = {walkable = false}
core.registered_nodes["fixture:rock"] = {walkable = true}
core.registered_nodes["fixture:lava"] = {walkable = false, liquidtype = "source"}
local function cell_key(p)
	return math.floor(p.x + 0.5) .. "," .. math.floor(p.y + 0.5) .. "," .. math.floor(p.z + 0.5)
end
core.raycast = function(a, b)
	local hit, under = nil, nil
	if ray_world then hit, under = first_box_hit(ray_world, a, b) end
	local name = ray_extra and ray_extra(a, b)
	local mid
	if name then
		mid = {x = (a.x + b.x) / 2, y = (a.y + b.y) / 2, z = (a.z + b.z) / 2}
		extra_names[cell_key(mid)] = name
	end
	return function()
		if mid then
			local m = mid
			mid = nil
			return {type = "node", under = m, above = m, intersection_point = m}
		end
		if not hit then return nil end
		local h = hit
		hit = nil
		return {type = "node", under = under, above = under, intersection_point = h}
	end
end
-- The walking cells of floor grid f a walker reaches from (x, z) without leaving the disc
-- {x, z, r} (the grid's own moves, diagonals included): a list of {x, y, z} feet cells.
local MOVES8 = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}, {1, 1}, {1, -1}, {-1, 1}, {-1, -1}}
local function flood(f, x0, z0, disc)
	local seen, queue, out = {[x0 .. "," .. z0] = true}, {{x0, z0}}, {}
	local n = f.sx * f.sz
	while #queue > 0 do
		local c = table.remove(queue)
		local x, z = c[1], c[2]
		out[#out + 1] = {x = x, y = (C.grid_feet(f, x, z)), z = z}
		local mask = f.grid:byte(n + (z - f.z0) * f.sx + (x - f.x0) + 1)
		local bit = 1
		for k = 1, 8 do
			if math.floor(mask / bit) % 2 == 1 then
				local nx, nz = x + MOVES8[k][1], z + MOVES8[k][2]
				local ddx, ddz = nx - disc.x, nz - disc.z
				if ddx * ddx + ddz * ddz <= disc.r * disc.r and not seen[nx .. "," .. nz] then
					seen[nx .. "," .. nz] = true
					queue[#queue + 1] = {nx, nz}
				end
			end
			bit = bit * 2
		end
	end
	return out
end
-- ---- P. the places over generated layouts -----------------------------------------------

local AIR = Wk.IDS.air
local nine, groove_min, layouts = true, math.huge, 0
-- (Round 90 COMPACT: the layouts as main.lua takes them, every proof the accept rule: the
-- closer caverns leave an attempt failing a proof now and then)
local P_ = dofile(GEN .. "/proofs.lua")(R, Wk)
local function accept(LL)
	local rp = P_.run(LL, R.compile(LL, N.shape_box), N.site_index(LL))
	if #rp.failures > 0 then return false, rp.failures[1] end
	return true
end
for _, seed in ipairs({"12345", "1", "987654321"}) do
	for _, record in ipairs({0, 1, 7}) do
		local L, why = N.build(params(), N.seed_text(seed, record, 1), accept)
		if check(L ~= nil, "P layout seed " .. seed .. " record " .. record .. " " .. tostring(why)) then
			layouts = layouts + 1
			local M = interface(L, record)
			local list = C.places(L.placements)
			local boss, packs, lurks = 0, 0, 0
			-- (Round 90 SIZE: a mini-boss at every site, one to two a floor; no worm in her nests)
			local nests = {}
			for _, b in ipairs(L.placements.bosses) do nests[b.site] = true end
			local lurks_outside = 0
			for _, lk in ipairs(L.placements.lurks) do
				if not nests[lk.site] then lurks_outside = lurks_outside + 1 end
			end
			for _, pl in ipairs(list) do
				if pl.kind == "boss" then boss = boss + 1 end
				if pl.kind == "pack" then packs = packs + 1 end
				if pl.kind == "lurk" then lurks = lurks + 1 end
			end
			local tag = " (" .. seed .. "/" .. record .. ")"
			eq(boss, #L.placements.bosses, "P a mini-boss at every site" .. tag)
			-- (Round 91 PLACES: a place a mini-boss holds is one of its floor's sites, the
			-- floor's ordinary sites one fewer)
			local held = 0
			for _, po in ipairs(L.placements.pois or {}) do if po.boss then held = held + 1 end end
			check(#L.placements.bosses + held >= #L.floors, "P at least one mini-boss site a floor (" ..
				#L.placements.bosses .. " and " .. held .. " places held)" .. tag)
			eq(packs, #L.placements.packs, "P a pack at every pack place" .. tag)
			eq(lurks, lurks_outside, "P a worm at every lurk outside her nest" .. tag)
			local clouds = {}
			for _, g in ipairs(L.placements.gas) do
				clouds[#clouds + 1] = {x = g.pos.x, y = g.pos.y, z = g.pos.z, r = g.radius}
			end
			for _, pl in ipairs(list) do
				local f = M.walk_at(pl.pos)
				if check(f ~= nil, "P " .. pl.id .. " lies on a floor's walk grid" .. tag) then
					if pl.kind == "pack" then
						local cells = C.spawn_cells(f, pl.pos, pl.size, I.spread, function(p)
							return not C.outside_clouds(clouds, p, I.gas_margin)
						end)
						eq(#cells, pl.size, "P " .. pl.id .. " has a spot for every member" .. tag)
					else
						local home = C.snap(f, pl.pos)
						check(home and home.x == pl.pos.x and home.z == pl.pos.z,
							"P " .. pl.id .. " stands on its own column" .. tag)
					end
				end
				if pl.kind == "boss" then
					-- the handover's minimum: a dry floor of 9 x 9 with four free rows
					local home = C.snap(f, pl.pos)
					local g = Wk.region(M.c, {x = home.x - 4, y = home.y - 1, z = home.z - 4},
						{x = home.x + 4, y = home.y + 4, z = home.z + 4})
					local ok = true
					for dz = -4, 4 do
						for dx = -4, 4 do
							local y = C.grid_feet(f, home.x + dx, home.z + dz)
							if y ~= home.y then ok = false end
							for dy = 0, 3 do
								if g.node(home.x + dx, home.y + dy, home.z + dz) ~= AIR then ok = false end
							end
						end
					end
					nine = nine and ok
					check(ok, "P the mini-boss site holds 9 x 9 dry with four free rows" .. tag)
					local grooves = C.pick_grooves(function(x, z) return (C.grid_feet(f, x, z)) end, home)
					groove_min = math.min(groove_min, grooves.shortest)
					check(grooves.shortest >= B.lane_min, "P her grooves are " .. grooves.shortest ..
						" nodes at least" .. tag)
				end
			end
			local idx = C.index(list, 64)
			local found = C.near(idx, list[1].pos, 1, 1)
			check(#found >= 1 and found[1].id == list[1].id or found[2] ~= nil,
				"P the index finds a place at its own spot" .. tag)
		end
	end
end
print(("P %d layouts: 9 x 9 at every mini-boss site %s, shortest groove %d nodes"):format(layouts,
	tostring(nine), groove_min))

-- ---- the engine files: one boot of grug_core's reset files and grug_mobs' places -------

local world = {}       -- grug_core's mod storage
local mobs_store = {}  -- grug_mobs' mod storage
local function boot(setting, layout_record, layout)
	hooks.mods_loaded = nil
	for k in pairs(passes) do passes[k] = nil end
	boss_kill_callbacks = {}
	grug_mobs.register_on_boss_kill = function(fn) boss_kill_callbacks[#boss_kill_callbacks + 1] = fn end
	grug_mobs.settle_mob_death = function() return true end
	core.settings.get = function(_, key)
		if key == "grug_reset_nether" then return tostring(setting) end
		return nil
	end
	core.get_mod_storage = function() return new_store(world) end
	core.after = function() end
	core.request_shutdown = function() end
	core.load_area = function() end
	core.get_node_or_nil = function(p) return {name = extra_names[cell_key(p)] or "ignore"} end
	core.emerge_area = function() end
	grug_core.severe = {report = function() end}
	dofile(repo .. "/mods/CORE/grug_core/map_reset.lua")
	dofile(repo .. "/mods/CORE/grug_core/nether_reset.lua")
	grug_mobs.storage = new_store(mobs_store)
	registry = {}
	dofile(repo .. "/mods/ENTITIES/grug_mobs/nether_mobs.lua")
	dofile(repo .. "/mods/ENTITIES/grug_mobs/nether_places.lua")
	grug_mapgen = {nether = layout and interface(layout, layout_record) or {ready = false}}
	Z.set_hall(layout and layout.hall.box or nil)
	fire("mods_loaded")
	return grug_mobs.nether
end

local L0 = N.build(params(), N.seed_text("12345", 0, 1), accept)
local NP = boot(0, 0, L0)
local hall = L0.hall
check(NP.places() ~= nil and #NP.places() > 0, "R the places read at the start")
eq(grug_core.nether_reset.applied, 0, "R the Nether's number 0")

-- ---- W2/B2/I3. the real steps ------------------------------------------------------------

-- (a pack: the first of the cast's own size, I.pack; Round 90 SIZE gave packs sizes 2 to 5)
local function place_of(kind)
	for _, pl in ipairs(NP.places()) do
		if pl.kind == kind and (kind ~= "pack" or pl.size == I.pack) then return pl end
	end
end
-- core.after, queued on the fake clock (a field's stagger); run_afters runs the due ones.
local afters = {}
local function fake_after(seconds, fn, ...)
	afters[#afters + 1] = {at = clock_us + math.floor(seconds * 1e6 + 0.5), fn = fn, args = {...}}
end
core.after = fake_after
local function run_afters()
	local i = 1
	while i <= #afters do
		local a = afters[i]
		if a.at <= clock_us then
			table.remove(afters, i)
			a.fn(unpack(a.args))
		else
			i = i + 1
		end
	end
end
-- The fake clock run on by `seconds` in 0.05 s steps, the queued afters with it (no
-- creature's step).
local function settle(seconds)
	local t = 0
	while t < seconds - 1e-9 do
		clock_us = clock_us + 50000
		t = t + 0.05
		run_afters()
	end
end
-- A worm out of the ground (Round 90 LURK: a place fills buried; the tests of its fight
-- start with it out): its place woken (whoever is there), its body out, its emerge over.
local function rouse(pl)
	NP.emerge(pl, true)
	settle(W.rise)
	local worm = pl.live[1] and pl.live[1]:get_luaentity()
	if worm then worm.temp.grug_nm_rise, worm.temp.grug_nm_look = nil, 0 end
	return worm
end
local function spawn_at(pl)
	for _, o in ipairs(objects) do if o.ent then o.removed = true end end
	local player = player_of("visitor", {x = pl.pos.x + 30, y = pl.pos.y, z = pl.pos.z}, 3000)
	NP.visit(player)
	player.pos = nil
	if pl.kind == "lurk" then return {rouse(pl)} end
	local out = {}
	for _, o in ipairs(pl.live) do out[#out + 1] = o:get_luaentity() end
	return out
end
local function drive(ent, seconds, dt)
	local t = 0
	while t < seconds - 1e-9 do
		ent:do_custom(dt or 0.05)
		clock_us = clock_us + math.floor((dt or 0.05) * 1e6 + 0.5)
		t = t + (dt or 0.05)
	end
end
local function spits()
	local n, last = 0, nil
	for _, o in ipairs(objects) do
		if o.ent and o.ent.name == "grug_mobs:nether_spit" and not o.removed then n = n + 1; last = o end
	end
	return n, last
end

-- The holds of one-shot clips in a creature's clip log: for each, how long it showed its
-- last frame before the next clip began (or until `until_us`). The longest, and its clip.
-- A phase lasts its clip and 0.05 s, and a phase change lands on the next 0.05 s step:
-- HOLD_OK covers both.
local HOLD_OK = 0.101
local function longest_hold(ent, until_us)
	local anims = registered[ent.name].animation
	local worst, which = 0, nil
	local log = ent.clip_log or {}
	for i, c in ipairs(log) do
		if anims[c.clip .. "_loop"] == false then
			local length = (anims[c.clip .. "_end"] - anims[c.clip .. "_start"]) / anims[c.clip .. "_speed"]
			local next_us = log[i + 1] and log[i + 1].us or until_us
			local hold = (next_us - c.us) / 1e6 - length
			if hold > worst then worst, which = hold, c.clip end
		end
	end
	return worst, which
end

do
	local pl = place_of("lurk")
	local worm = spawn_at(pl)[1]
	check(worm ~= nil and worm.name == "grug_mobs:nether_worm", "W2 a Suturemaw at a lurk")
	worm._grug_level = C.LEVEL
	worm.damage = 63.9
	local wp = worm.object.pos
	local target = player_of("w2", {x = wp.x + 6, y = wp.y + 0.5, z = wp.z}, 3000)
	local function count(id)
		local n = 0
		for _, p in ipairs(particles_played) do if p.id == id then n = n + 1 end end
		return n
	end
	local before, lines0 = spits(), count("nether_spit_line")
	worm.clip_log = {}
	local c0 = clock_us
	drive(worm, 0.6)
	eq(worm.attack, target, "W2 it takes the player in sight")
	local n, shot = spits()
	eq(n - before, 1, "W2 it shoots at once, without a warning")
	eq(worm.temp.grug_nm_cycle.phase, "spit", "W2 the shot's phase")
	eq(worm.clip, "shoot", "W2 the shoot clip")
	check(worm.temp.grug_telegraph ~= true, "W2 no warning on its nametag")
	eq(count("nether_spit_line") - lines0, 0, "W2 no line on the floor")
	check(near(worm.object.yaw, math.atan2(-6, 0), 1e-6), "W2 it faces its target")
	local lock = shot and shot.ent._grug_lock
	check(lock ~= nil and lock.target == target and not shot.ent._grug_straight,
		"W2 the shot is locked on its target: it homes (the surface mobs' lock)")
	eq(shot and shot.ent._grug_damage, worm.damage * W.spit_mult, "W2 the shot's damage")
	eq(shot and shot.ent._grug_attacker_level, C.LEVEL, "W2 its level (the player-side pressure fit)")
	check(shot and near(shot.pos.y, wp.y + W.crown.y + W.lift, 1e-9) and
		near(shot.pos.x, wp.x + W.crown.z, 1e-6), "W2 the shot leaves over its mouth")
	check(lock and near(lock.duration, (vector.distance(shot.pos, target.pos)) / W.spit_speed, 1e-9),
		"W2 it flies at the spit's speed")
	-- the target steps aside: the shot follows it (grug_core.homing_step aims at the body)
	target.pos.z = target.pos.z + 3
	local dest = lock and grug_core.homing_step(lock, 0.05)
	check(dest and near(dest.z, target.pos.z, 1e-9) and near(dest.y, target.pos.y + 0.9, 1e-9),
		"W2 the shot homes on the target where it went")
	-- its hit: a player in the Nether is struck and poisoned, one in the arrival hall not
	local SP = entities["grug_mobs:nether_spit"]
	local hall_p = player_of("w2h", {x = hall.centre.x, y = hall.centre.y, z = hall.centre.z}, 3000)
	SP.hit_player(shot.ent, hall_p)
	check(#hall_p.punches == 0 and not hall_p.poisoned, "W2 a shot arriving in the arrival hall hurts nobody")
	SP.hit_player(shot.ent, target)
	check(#target.punches == 1 and target.poisoned == W.poison.ticks, "W2 the shot strikes and poisons")
	hall_p.pos = nil
	target.punches, target.poisoned, target.hp = {}, nil, 3000
	shot.removed = true
	-- after the shot's clip, the stand loop
	drive(worm, W.spit)
	eq(worm.temp.grug_nm_cycle.phase, "rest", "W2 the rest after the shot")
	eq(worm.clip, "stand", "W2 back in its stand loop")
	-- it turns to its target all the time, not only to shoot
	target.pos = {x = wp.x + 5, y = wp.y + 0.5, z = wp.z + 5}
	drive(worm, 0.1)
	check(near(worm.object.yaw, math.atan2(-5, 5), 1e-6), "W2 it turns with its target during its rest")
	target.pos = {x = wp.x - 4, y = wp.y + 0.5, z = wp.z + 7}
	drive(worm, 0.05)
	check(near(worm.object.yaw, math.atan2(4, 7), 1e-6), "W2 at every step")
	-- always normally vulnerable: the punch never writes a window's armour
	for _, wait in ipairs({0.3, 2}) do
		drive(worm, wait)
		worm.object.armor = {fleshy = 100}
		entities["grug_mobs:nether_worm"].on_punch(worm, target)
		eq(worm.resolved_armor, 100, "W2 a punch in its " .. worm.temp.grug_nm_cycle.phase .. ": full")
	end
	-- the next shot 8.2 s after the first
	local first, shot2_us = spits(), nil
	for _ = 1, 200 do
		drive(worm, 0.05)
		if spits() > first then
			shot2_us = clock_us - 50000
			break
		end
	end
	local gap = shot2_us and (shot2_us - c0) / 1e6
	-- (a phase change lands on the step after its time: up to a step each)
	check(gap and gap >= W.spit + W.rest - 1e-6 and gap <= W.spit + W.rest + 0.101,
		("W2 the next shot %s s after the first (8.2)"):format(tostring(gap)))
	-- K: over its cycles no one-shot clip holds its last frame
	local hold, which = longest_hold(worm, clock_us)
	check(hold <= HOLD_OK, ("K the worm holds no clip's last frame (longest %.2f s, %s)"):format(hold, tostring(which)))
	-- the target walks into the arrival hall's box: no target, a reset when idle, and
	-- back under (Round 90 LURK): the body slides down, then the rim takes its place
	target.pos = {x = hall.centre.x, y = hall.centre.y, z = hall.centre.z}
	resets = {}
	local sank, lips
	for _ = 1, math.ceil((W.spit + W.rest + 2) / 0.05) do
		drive(worm, 0.05)
		sank = sank or (worm.temp.grug_nm_sink and worm.object.bones and worm.object.bones.Haunch)
		lips = lips or (worm.temp.grug_nm_sink and worm.object.bones and worm.object.bones.Heel)
	end
	check(worm.temp.grug_nm_target == nil and #resets >= 1, "W2 a target gone: it resets")
	check(sank and sank.position.vec.y == -10 * W.sunk and sank.position.interpolation == W.sink,
		"Z then its body slides " .. W.sunk .. " nodes down over " .. W.sink .. " s")
	-- (Round 91 VENT) its lips with it, to the rim's rest: the rim that takes its place shows the same
	check(lips and W.lips and lips.position.vec.y == -10 * W.lips and lips.position.interpolation == W.sink,
		"Z and its heel and lips slide " .. tostring(W.lips) .. " nodes down with it (the rim's rest)")
	check(worm.object.removed and #pl.live == 0 and pl.rim and not pl.rim.removed and
		pl.rim.ent.name == "grug_mobs:nether_worm_rim", "Z and its rim takes its place: buried again")
	check(pl.rim and near(pl.rim.yaw, worm.object.yaw), "Z the rim faces as the worm faced")
	target.pos = nil
	for _, o in ipairs(objects) do
		if o.ent and o.ent.name == "grug_mobs:nether_spit" then o.removed = true end
	end
	worm.object.removed = true
end

-- K: no hop: mobs_redo's do_jump makes a mob with walk_chance 0 jump at jump_height
-- whenever it fights on solid ground, and ignores `jump`; the worms carry 0.
for _, name in ipairs({"grug_mobs:nether_worm", "grug_mobs:nether_worm_boss"}) do
	local d = registered[name]
	check(d.jump_height == 0 and d.walk_chance == 0 and d.walk_velocity == 0 and d.knock_back == false,
		"K " .. name .. " never jumps, walks or is knocked back")
	check(d.animation.frame_blend and d.animation.frame_blend > 0, "K " .. name .. "'s clips blend")
end
do
	local api = read("mods/ENTITIES/mobs/api.lua")
	local body = api:match("function mob_class:do_jump%(%)(.-)\nend")
	check(body and body:find("self.jump_height == 0", 1, true) and not body:find("self.jump ", 1, true)
		and body:find("self.walk_chance == 0", 1, true),
		"K (mobs_redo's do_jump asks jump_height and walk_chance, never `jump`: the hop's cause)")
end

do
	local pl = place_of("boss")
	local brood = spawn_at(pl)[1]
	check(brood ~= nil and brood.name == "grug_mobs:nether_worm_boss", "B2 the Cradleback at her site")
	check(brood._grug_boss_id ~= nil and brood._grug_boss_id:find("^nether:0:") ~= nil,
		"B2 her ledger id carries the record")
	check(entities["grug_mobs:nether_worm_boss"]._grug_no_tint == true, "B2 no elite tint")
	brood.damage = 115.05
	local start = brood.temp.grug_nm_grooves
	check(start and start.shortest >= B.lane_min, "B2 her grooves")
	check(brood.temp.grug_nm_floor ~= nil, "B2 her floor for the grooves her clutch lays")
	local home = brood.object:get_pos()
	-- the generated nodes round her site, as the raycast meets them
	ray_world = Wk.region(grug_mapgen.nether.c, {x = pl.pos.x - 16, y = pl.pos.y - 9, z = pl.pos.z - 16},
		{x = pl.pos.x + 16, y = pl.pos.y + 10, z = pl.pos.z + 16})
	-- her target where the left groove of her start facing runs (lane 1), two nodes down
	-- it: off her start facing's middle line (ruling 19: the clutch turns to it)
	local p1 = start.lanes[1].points[2]
	local target = player_of("b2", {x = p1.x, y = p1.y - 0.5, z = p1.z}, 50000)
	brood.clip_log = {}
	local spits0 = spits()
	drive(brood, 0.1)
	local n_sp, her_shot = spits()
	eq(brood.temp.grug_nm_cycle.phase, "spit", "B2 her strike at once, no warning")
	check(brood.temp.grug_telegraph ~= true, "B2 no \"!!\" before it")
	check(n_sp == spits0 + 1 and her_shot.ent._grug_lock and her_shot.ent._grug_lock.target == target,
		"B2 a shot locked on her target (the worm's)")
	check(her_shot and math.abs(her_shot.pos.y - (home.y + B.crown.y + B.lift)) < 1e-9,
		"B2 it leaves at her mouth (" .. (B.crown.y + B.lift) .. " over the tread)")
	if her_shot then her_shot.removed = true end
	drive(brood, B.spit)
	eq(brood.temp.grug_nm_cycle.phase, "recover", "B2 then she stands")
	brood.object.armor = {}
	entities["grug_mobs:nether_worm_boss"].on_punch(brood, target)
	eq(brood.resolved_armor, C.armor(brood.armor, B.outside), "B2 no window after her shot: " .. B.outside)
	warning_lines = {}
	drive(brood, B.recover - 0.1)
	local st = brood.temp.grug_nm_cycle
	for _ = 1, 10 do
		if st.phase == "clutch_warn" then break end
		drive(brood, 0.05)
	end
	eq(st.phase, "clutch_warn", "B2 the clutch's warning")
	eq(brood.clip, "clutch", "B2 the needle stands (clutch_warn)")
	-- (Round 90 LURK, ruling 19) the clutch's grooves laid toward her target: her mouth down
	-- them, the target in the middle one
	local grooves = st.aim
	check(grooves ~= nil and grooves ~= start, "B2 her clutch lays its own grooves")
	local rx, rz = grooves.fz, -grooves.fx
	local tb = math.atan2(-(target.pos.x - home.x), target.pos.z - home.z)
	check(near(brood.object.yaw, grooves.yaw) and near(grooves.yaw, tb, 1e-9),
		"B2 mouth down the grooves, toward her target")
	local along_t, lat_t = C.lane_frame(home, grooves.fx, grooves.fz, target.pos)
	check(along_t > 0 and math.abs(lat_t) < 1e-9, "B2 her target in the middle groove's line")
	local lit = st.lit
	local o = lit and (lit[1] and 1 or 3)
	local d = o and (4 - o)
	check(lit and lit[2] and (lit[1] ~= nil) ~= (lit[3] ~= nil) and not lit[d],
		"B2 her target's groove and its neighbour lit, the far one dry")
	eq(#warning_lines, 1, "B2 one warning line")
	eq(warning_lines[1] and warning_lines[1].text, B.line:format("b2"), "B2 naming her target")
	eq(warning_lines[1] and warning_lines[1].names[1], "b2", "B2 to the players of her fight")
	local marked, mark_ok, timed = 0, true, true
	for i = #particles_played, 1, -1 do
		local pp = particles_played[i]
		if pp.id ~= "nether_groove" then break end
		marked = marked + 1
		timed = timed and near(pp.frame.time, B.clutch_warn + B.release_at)
		-- each mark on an edge of a lit groove, 0.1 over that edge's surface
		local fine = false
		for _, lane in ipairs({2, o}) do
			local pts = grooves.lanes[lane].points
			for k, q in ipairs(pts) do
				for side, e in ipairs(q.edges or {}) do
					if near(pp.frame.from.x, e.x) and near(pp.frame.from.z, e.z) and
							near(pp.frame.from.y, e.y + 0.1) then fine = true end
					-- (the middle groove's first mark starts at her collision front on its bearing, between
					-- its first two edge points: Round 91 DEATH)
					local n = pts[k + 1] and pts[k + 1].edges and pts[k + 1].edges[side]
					if n and k == 1 then
						local f = (grooves.front or B.mid_front) - grooves.lanes[lane].head
						if f > 0 and f < 1 and near(pp.frame.from.x, e.x + (n.x - e.x) * f) and
								near(pp.frame.from.z, e.z + (n.z - e.z) * f) and
								near(pp.frame.from.y, e.y + (n.y - e.y) * f + 0.1) then fine = true end
					end
				end
			end
		end
		mark_ok = mark_ok and fine
	end
	local want = 2 * (#grooves.lanes[o].points - 1) + 2 * (#grooves.lanes[2].points - 1)
	eq(marked, want, "B2 the two lit grooves marked along both edges, node by node")
	check(mark_ok, "B3 every mark lies 0.1 over its edge's surface")
	check(timed, "B2 the marks last until the eggs leave (" .. (B.clutch_warn + B.release_at) .. " s)")
	-- the groove points and their edges stand on their nodes' surface
	local surfaced, off_full = grooves.surfaced == true, 0
	for lane = 1, 3 do
		for _, q in ipairs(grooves.lanes[lane].points) do
			local fy = q.fy or q.y
			local hit = first_box_hit(ray_world, {x = q.x, y = fy + 0.4, z = q.z},
				{x = q.x, y = fy - 1.6, z = q.z})
			if not (hit and near(q.y, hit.y, 1e-9)) then surfaced = false end
			if hit and math.abs(hit.y - (fy - 0.5)) > 0.25 then off_full = off_full + 1 end
			check(q.edges and #q.edges == 2 and near(math.abs((q.edges[1].x - q.x) * rx +
				(q.edges[1].z - q.z) * rz), B.lane_half - 0.15), "B3 a point's edges at the groove's sides")
		end
	end
	check(surfaced, "B3 every groove point stands on its node's surface (" .. off_full ..
		" of them on a slab's or a stair's half)")
	-- the players: one at the lit outer groove's outer edge, one on the border of the two
	-- lit grooves, one in the dry groove's middle, one standing in the middle groove's far end
	local function at(lane, k, side)
		local q = grooves.lanes[lane].points[k]
		return {x = q.x + rx * side, y = q.y, z = q.z + rz * side}
	end
	local n1, n2, n3 = #grooves.lanes[o].points, #grooves.lanes[2].points, #grooves.lanes[d].points
	check(n1 >= 3 and n2 >= 3 and n3 >= 4, ("B2 the aimed grooves hold %d, %d and %d points"):format(n1, n2, n3))
	local out_side = o == 1 and -1 or 1
	local edge = player_of("b2edge", at(o, math.min(3, n1), 1.45 * out_side), 50000)
	-- (as far out as before: the middle groove's points begin nearer her since Round 91 DEATH)
	local border = player_of("b2border", at(2, math.min(n2, 3 + B.lane_start - B.mid_start),
		B.lane_half * out_side), 50000)
	local dry = player_of("b2dry", at(d, math.min(4, n3), 0), 50000)
	local far = player_of("b2far", at(2, n2, 0.4), 50000)
	target.pos = nil
	for _ = 1, 40 do
		if st.phase == "release" then break end
		drive(brood, 0.05)
	end
	eq(st.phase, "release", "B2 the release")
	-- the poison's clock as an earlier clutch leaves it: this clutch's poison still ticks
	-- at its crack (fix round 1)
	st.pool_tick = 1
	drive(brood, B.release_at - 0.1)
	check(st.eggs == nil and not edge.still, "B2 no egg before its frame 8")
	drive(brood, 0.15)
	check(st.eggs ~= nil and #st.eggs == 2, "B2 two eggs leave at the release's frame 8")
	pushes = {}
	-- (the middle egg rolls from nearer her since Round 91 DEATH: up to 0.9 s, the crack after it)
	drive(brood, 1.1)
	eq(edge.still and #edge.still, 1, "B2 the egg sweeps its groove's whole width: the player at its edge is hit")
	eq(edge.still and edge.still[1].amount, math.floor(brood.damage * B.egg_mult), "B2 the egg's hit")
	eq(edge.still and edge.still[1].object, brood.object, "B2 a punch reason naming her (dodge, fit, armour)")
	eq(edge.poisoned, B.egg_poison.ticks, "B2 and poisoned")
	eq(border.still and #border.still, 1, "B2 a player in both lit grooves is hit once")
	check(not dry.still and #dry.punches == 0, "B2 the dry groove stays dry")
	eq(#edge.punches + #far.punches, 0, "B2 no engine push from her body (her punch's knockback)")
	-- (Round 90 follow-up: the sweep pushes nobody; its first push of 3 m/s carried about
	-- 0.23 nodes, a client braking a push in the air at 20 nodes/s²)
	eq(#pushes, 0, "B2 the sweep pushes nobody")
	eq(far.still and #far.still, 2, "B2 the far end: the egg's hit, then the poison's first tick at its crack")
	eq(far.still and far.still[2].amount, math.floor(brood.damage * B.pool_mult), "B2 a second in the poison")
	check(st.eggs == nil and st.pools and #st.pools == 2, "B2 two eggs cracked into poison")
	eq(st.phase, "shoulder", "B2 the shoulder while the eggs end")
	eq(brood.clip, "shoulder", "B2 her shoulder clip")
	local pool = st.pools[1]
	local plane = grooves.lanes[o == 1 and 1 or 2]
	local pf, pt = C.pool_span(#plane.points, plane.head)
	check(pool and near(pool.to - pool.from, pt - pf) and pt - pf <= B.pool_len + 1e-9 and
		pool.from >= B.lane_start - 0.5 - 1e-9, "B2 a pool over the groove's last nodes, never nearer her than 2.5")
	drive(brood, 0.54, 0.09)
	local yaw = brood.object.yaw
	local function side(sign)
		-- a player beside her on her local x axis
		return {x = home.x + sign * 2 * math.cos(yaw), y = home.y, z = home.z + sign * 2 * math.sin(yaw)}
	end
	local flank = player_of("flank", side(-1), 50000)
	local wrong = player_of("wrong", side(1), 50000)
	entities["grug_mobs:nether_worm_boss"].on_punch(brood, flank)
	eq(brood.resolved_armor, C.armor(brood.armor, B.raised), "B2 the shoulder from her exposed side")
	entities["grug_mobs:nether_worm_boss"].on_punch(brood, wrong)
	eq(brood.resolved_armor, C.armor(brood.armor, B.outside), "B2 the shoulder from the wrong side")
	flank.pos, wrong.pos = nil, nil
	-- at 0.09 s steps: one tick a second, not one every 1.08 s (fix round 1)
	drive(brood, 4.5, 0.09)
	eq(#far.still, 1 + B.pool_time, "B2 the poison hurts the player standing in it once a second, " ..
		B.pool_time .. " ticks in five seconds")
	eq(#far.punches, 0, "B2 and never pushes him out")
	drive(brood, 1.5)
	eq(#far.still, 1 + B.pool_time, "B2 then it is spent")
	eq(#dry.punches + #(dry.still or {}), 0, "B2 the dry groove's far end has no poison")
	check(st.pools == nil, "B2 the poison is gone after its time")
	eq(st.phase, "rest", "B2 her rest")
	eq(brood.clip, "stand", "B2 standing")
	-- K: over her whole cycle no one-shot clip holds its last frame
	local hold, which = longest_hold(brood, clock_us)
	-- a lost fight in the middle of her clutch's warning stops it: no eggs
	for _ = 1, 400 do
		if st.phase == "clutch_warn" then break end
		drive(brood, 0.05)
	end
	eq(st.phase, "clutch_warn", "B2 her next clutch")
	for _, p in ipairs({edge, border, dry, far}) do p.pos = nil end
	brood.attack, brood.temp.grug_nm_target = nil, nil
	drive(brood, 0.6)
	check(st.phase ~= "clutch_warn" and st.phase ~= "release" and st.eggs == nil and st.lit == nil,
		"B2 her target gone in the clutch's warning: the clutch stops, no eggs")
	check(hold <= HOLD_OK, ("K the Cradleback holds no clip's last frame (longest %.2f s, %s)"):format(hold,
		tostring(which)))
	brood.object.removed = true
	ray_world = nil
end

do
	local pl = place_of("pack")
	local imps = spawn_at(pl)
	eq(#imps, I.pack, "I3 a pack of " .. I.pack)
	local imp = imps[1]
	check(imp._grug_camp_pos ~= nil, "I3 a member roams round its spot")
	-- in a fight in a ready cloud at its feet
	gas.clear()
	local at = imp.object:get_pos()
	gas.add("g2", {x = at.x, y = at.y + 1, z = at.z, r = 4})
	local foe = player_of("i3", {x = at.x + 1, y = at.y, z = at.z}, 3000)
	imp.attack, imp.state = foe, "attack"
	local second = imps[2]
	second.object.pos = {x = at.x + 0.5, y = at.y, z = at.z}
	second.attack, second.state = foe, "attack"
	local marks, timed = 0, true
	local free = imp:do_custom(0.05)
	eq(free, false, "I3 the fuse owns the Wickling")
	for _, p in ipairs(particles_played) do
		if p.id == "nether_reach_mark" then
			marks = marks + 1
			timed = timed and near(p.frame.time, I.fuse)
		end
	end
	check(marks >= 12 and marks <= 20 and timed, "I3 the burst's reach is marked on the floor for " ..
		"the fuse's time (" .. marks .. " points)")
	second:do_custom(0.05)
	check(not (second.temp.grug_nm_fuse and second.temp.grug_nm_fuse.phase),
		"I3 a second Wickling in the same cloud lights no second fuse")
	eq(imp.clip, "fuse", "I3 the fuse burns (fuse_warn)")
	check(imp.rooted and imp.rooted >= I.fuse, "I3 rooted while it burns")
	drive(imp, I.fuse)
	eq(imp.clip, "flash", "I3 the flash")
	for _ = 1, 3 do step(0.1) end
	eq(foe.hp, 3000 - 750, "I3 the burst through the real gas hurt the player beside it")
	-- the reach: its target runs on into the next cavern (40 nodes off): still its target
	-- (the ordinary chase leash, aggro.lua, ends that chase); then into the arrival hall
	gas.clear()
	drive(imp, I.flash + 0.1)
	resets, evades = {}, {}
	foe.pos = {x = at.x + 40, y = at.y, z = at.z}
	imp.attack, imp.state = foe, "attack"
	drive(imp, 1.1)
	check(#resets == 0 and #evades == 0 and imp.attack == foe,
		"L a Wickling keeps a target beyond its cavern's wall")
	check(entities["grug_mobs:nether_imp"]._grug_target_veto(imp, foe) == false,
		"L and the veto spares nobody for it")
	foe.pos = {x = hall.centre.x, y = hall.centre.y, z = hall.centre.z}
	drive(imp, 1.1)
	eq(#resets, 1, "L a Wickling whose target stepped into the arrival hall resets home")
	check(entities["grug_mobs:nether_imp"]._grug_target_veto(imp, foe) == true,
		"L the veto spares a player in the hall")
	-- the rows it reaches: a player 8 rows over it (a bridge, a ledge) is out of its reach
	-- and his punch does nothing; 6 rows is in (fix round 1)
	foe.pos = {x = at.x + 3, y = at.y + I.reach_dy + 1, z = at.z}
	check(entities["grug_mobs:nether_imp"]._grug_target_veto(imp, foe) == true,
		"L a player " .. (I.reach_dy + 1) .. " rows over a Wickling is out of its reach")
	imp.resolved_armor, imp.object.armor = nil, {fleshy = 100}
	check(entities["grug_mobs:nether_imp"].on_punch(imp, foe) == true and imp.resolved_armor == nil,
		"L and his punch does nothing")
	foe.pos = {x = at.x + 3, y = at.y + I.reach_dy - 1, z = at.z}
	check(entities["grug_mobs:nether_imp"]._grug_target_veto(imp, foe) == false,
		"L one " .. (I.reach_dy - 1) .. " rows over it is in")
	-- a Wickling that stands in the arrival hall goes home: idle, the evade run; fighting,
	-- the reset (fix round 1)
	imp.attack, imp.state = nil, "stand"
	imp.object.pos = {x = hall.centre.x, y = hall.centre.y, z = hall.centre.z}
	resets, evades = {}, {}
	drive(imp, 1.1)
	check(#evades == 1 and #resets == 0, "L an idle Wickling in the hall walks home")
	foe.pos = {x = hall.centre.x + 1, y = hall.centre.y, z = hall.centre.z}
	imp.attack, imp.state = foe, "attack"
	drive(imp, 1.1)
	eq(#resets, 1, "L one fighting there resets home")
	-- the Wickling itself far from its spot, idle: the ordinary roam cap, not this file
	imp.attack, imp.state = nil, "stand"
	imp.object.pos = {x = at.x + 30, y = at.y, z = at.z}
	resets, evades = {}, {}
	drive(imp, 1.1)
	check(#resets == 0 and #evades == 0, "L no cavern wall: nothing here sends an idle Wickling home")
	foe.pos = nil
	for _, e in ipairs(imps) do e.object.removed = true end
end

-- ---- W3/I4/V. on the height field (after GEN's merge) -----------------------------------

local function surface_of(g, x, fy, z)
	local hit = first_box_hit(g, {x = x, y = fy + 0.4, z = z}, {x = x, y = fy - 1.6, z = z})
	return hit and hit.y or nil
end
local function region_of(pl, s_)
	local r = s_.reach + 3
	return Wk.region(grug_mapgen.nether.c, {x = math.floor(s_.x - r), y = s_.y - 9,
		z = math.floor(s_.z - r)}, {x = math.ceil(s_.x + r), y = s_.y + 10, z = math.ceil(s_.z + r)})
end

do
	-- W3: on the height field a worm locks on a player on the low part of its field (under
	-- its site's height): one in its notice by sight, a farther one after that player's
	-- hit; the lock's sight test reads the generated nodes' boxes, from its eye (the shot's
	-- height over its feet) to the player's chest
	local M0 = grug_mapgen.nether
	local near_pick, far_pick
	for _, pl in ipairs(NP.places()) do
		if pl.kind == "lurk" then
			local s_ = M0.site(pl.site)
			local f = M0.walk_at(pl.pos)
			local g
			for _, c in ipairs(flood(f, pl.pos.x, pl.pos.z, {x = s_.x, z = s_.z, r = s_.reach})) do
				local dx, dz = c.x - pl.pos.x, c.z - pl.pos.z
				local d = math.sqrt(dx * dx + dz * dz)
				if c.y < s_.y - 1 and d > 4 then
					g = g or region_of(pl, s_)
					local sy = surface_of(g, c.x, c.y, c.z)
					local home_y = surface_of(g, pl.pos.x, (C.grid_feet(f, pl.pos.x, pl.pos.z)), pl.pos.z)
					if sy and home_y then
						local eye = {x = pl.pos.x, y = home_y + W.crown.y + W.lift, z = pl.pos.z}
						local d3 = math.sqrt(d * d + (sy - home_y) ^ 2)
						if not first_box_hit(g, eye, {x = c.x, y = sy + 1, z = c.z}) and d3 < W.spit_range - 1 then
							local cand = {pl = pl, cell = c, sy = sy, d = d, g = g, home_y = home_y}
							if d3 < W.notice - 1 and (not near_pick or d > near_pick.d) then near_pick = cand end
							if not far_pick or d > far_pick.d then far_pick = cand end
						end
					end
				end
			end
		end
	end
	check(near_pick ~= nil and far_pick ~= nil,
		"W3 worm fields with cells under the site's height in clear sight")
	for _, case in ipairs({{near_pick, "in its notice"}, {far_pick, "after its hit"}}) do
		local pick, how = case[1], case[2]
		if pick then
			local pl = pick.pl
			ray_world = pick.g
			local worm = spawn_at(pl)[1]
			worm.object.pos.y = pick.home_y
			local low = player_of("w3", {x = pick.cell.x, y = pick.sy, z = pick.cell.z}, 3000)
			local s_ = grug_mapgen.nether.site(pl.site)
			check(pick.cell.y <= s_.y - 2, ("W3 (%s) the player stands %d rows under the site, " ..
				"%.1f nodes off"):format(how, s_.y - pick.cell.y, pick.d))
			if how == "after its hit" then
				-- mobs_redo's answer to a hit: the hitter is its target
				worm.attack, worm.state = low, "attack"
			end
			local before = spits()
			drive(worm, 0.1)
			eq(worm.attack, low, "W3 (" .. how .. ") the worm takes the player")
			local n, shot = spits()
			check(n == before + 1 and shot.ent._grug_lock and shot.ent._grug_lock.target == low,
				"W3 (" .. how .. ") and shoots a shot locked on it")
			check(shot and math.abs(shot.pos.y - (pick.home_y + W.crown.y + W.lift)) < 1e-9,
				"W3 (" .. how .. ") the shot leaves " .. W.lift .. " over the Crown")
			low.pos = nil
			worm.object.removed = true
			if shot then shot.removed = true end
			ray_world = nil
		end
	end
	-- a rock between: no shot; given up, it goes back under (Round 90 LURK); with the way
	-- clear another player in its wake brings it out and it strikes
	local pl = place_of("lurk")
	local worm = spawn_at(pl)[1]
	local wp = worm.object.pos
	local foe = player_of("w3b", {x = wp.x + 7, y = wp.y, z = wp.z}, 3000)
	local wall = {node = function(x) return x == math.floor(wp.x + 4.5) and Wk.IDS.rock or AIR end,
		param2 = function() return 0 end}
	ray_world = wall
	local before = spits()
	drive(worm, 3)
	check(spits() == before and worm.object.removed and #pl.live == 0 and pl.rim and not pl.rim.removed,
		"W3 rock between: no shot; the player given up, it went back under")
	ray_world = nil
	foe.pos = nil
	local foe2 = player_of("w3b2", {x = wp.x + 7, y = wp.y, z = wp.z}, 3000)
	NP.visit(foe2)
	settle(W.rise)
	local worm2 = pl.live[1] and pl.live[1]:get_luaentity()
	check(worm2 ~= nil and worm2 ~= worm, "W3 the way clear: a player in its wake brings it out")
	drive(worm2, W.emerge - W.rise + 0.6)
	eq(spits(), before + 1, "W3 and it strikes")
	foe2.pos = nil
	worm2.object.removed = true
	for _, o in ipairs(objects) do
		if o.ent and o.ent.name == "grug_mobs:nether_spit" then o.removed = true end
	end
	-- a slab's edge stops the line to the chest of a player a terrace lower: it locks on
	-- the head, over the slab
	worm = spawn_at(pl)[1]
	wp = worm.object.pos
	local lower = player_of("w3c", {x = wp.x + 7, y = wp.y - 1, z = wp.z}, 3000)
	ray_world = {node = function(x, y)
		return (x == wp.x + 4 and y == wp.y + 0.5) and Wk.IDS.slab or AIR end,
		param2 = function() return 0 end}
	before = spits()
	drive(worm, 0.1)
	local eye = {x = wp.x, y = wp.y + W.crown.y + W.lift, z = wp.z}
	check(first_box_hit(ray_world, eye, {x = lower.pos.x, y = lower.pos.y + 1, z = lower.pos.z}) ~= nil and
		not first_box_hit(ray_world, eye, {x = lower.pos.x, y = lower.pos.y + 1.6, z = lower.pos.z}),
		"W3 (the slab stops the line to the chest, not to the head)")
	eq(spits(), before + 1, "W3 over a slab: it locks on the head and shoots")
	ray_world = nil
	lower.pos = nil
	worm.object.removed = true
	for _, o in ipairs(objects) do
		if o.ent and o.ent.name == "grug_mobs:nether_spit" then o.removed = true end
	end
end

do
	-- U: rock stops every strike at a player who hits the creature: after three tries in a
	-- row it gives that player up (another target or a reset home, healed), ignores them
	-- and voids their punches while the give-up lasts; a free line still strikes. The worm
	-- (Round 90 LURK) goes back under after its reset, and the player it gave up does not
	-- wake it while the give-up lasts.
	local pl = place_of("lurk")
	local worm = spawn_at(pl)[1]
	local wp = worm.object.pos
	worm.hp_max, worm.health = 3134, 3134
	local wall_x = math.floor(wp.x + 4.5)
	ray_world = {node = function(x) return x == wall_x and Wk.IDS.rock or AIR end,
		param2 = function() return 0 end}
	local foe = player_of("u1", {x = wp.x + 6, y = wp.y, z = wp.z}, 3000)
	worm.attack, worm.state = foe, "attack" -- it hit the worm
	worm.health = 1000
	resets = {}
	local gave_at
	local shots0 = spits()
	for k = 1, 30 do
		drive(worm, 0.05)
		check(spits() == shots0, "U no shot while rock stops the line (" .. k .. ")")
		if not gave_at and #resets > 0 then gave_at = k * 0.05 break end
	end
	check(gave_at ~= nil and gave_at <= 1.2, "U the worm gives the blocked player up after three tries (" ..
		tostring(gave_at) .. " s)")
	eq(#resets, 1, "U it resets home once")
	eq(worm.health, 3134, "U healed to full")
	eq(worm.attack, nil, "U the player is no longer its target")
	worm.resolved_armor = nil
	local r = entities["grug_mobs:nether_worm"].on_punch(worm, foe)
	check(r == true and worm.resolved_armor == nil and worm.attack == nil,
		"U a punch from the given-up player does nothing")
	drive(worm, 1.2)
	check(worm.object.removed and pl.rim and not pl.rim.removed, "U nobody to strike: it went back under")
	-- buried, the given-up player in its wake does not wake it while the give-up lasts
	local woke = false
	for _ = 1, 26 do
		NP.visit(foe)
		woke = woke or #pl.live > 0
		drive(worm, 0.5) -- (the clock: the worm is gone)
	end
	check(not woke, "U the given-up player does not wake it for its 15 s")
	-- the give-up over: behind the rock its sight stops at (Round 90 follow-up, the cast's
	-- sight) the player does not wake it; at a lip its eye sees over while no strike's line
	-- clears it (the rare case the give-up is for: here its sight let through), the same
	-- spot wakes it: three tries, given up, back under again
	drive(worm, 2.5)
	NP.visit(foe)
	settle(W.rise)
	eq(#pl.live, 0, "U behind rock the player does not wake it (its sight stops at the rock)")
	local sees0 = grug_mobs.nether_sees
	grug_mobs.nether_sees = function() return true end
	NP.visit(foe)
	settle(W.rise)
	local again = pl.live[1] and pl.live[1]:get_luaentity()
	check(again ~= nil, "U the give-up over, at a lip its eye sees over the same spot wakes it")
	if again then
		drive(again, W.emerge + 3)
		check(#resets == 2 and again.object.removed and spits() == shots0,
			"U given up again and back under, no shot (" .. #resets .. " resets)")
	end
	grug_mobs.nether_sees = sees0
	foe.pos = nil
	-- two blocked tries against another player, then the line clears: the count starts
	-- over and it strikes
	worm = spawn_at(pl)[1]
	local foe3 = player_of("u1b", {x = wp.x + 7, y = wp.y, z = wp.z}, 3000)
	resets = {}
	worm.attack, worm.state = foe3, "attack" -- it hit the worm
	drive(worm, 0.8)
	check(worm.attack == foe3 and worm.temp.grug_nm_fails and worm.temp.grug_nm_fails.n == 2,
		"U two tries at another player stopped (" .. tostring(worm.attack == foe3) .. " " ..
		tostring(worm.temp.grug_nm_fails and worm.temp.grug_nm_fails.n) .. " " .. #resets .. " " ..
		tostring(worm.temp.grug_nm_retry) .. " " .. tostring(worm.temp.grug_nm_cycle.phase) .. ")")
	ray_world = nil
	local before = spits()
	drive(worm, 0.5)
	eq(worm.temp.grug_nm_cycle.phase, "spit", "U the line clear: the third try shoots")
	check(worm.temp.grug_nm_fails == nil and #resets == 0, "U and the count starts over")
	eq(spits() - before, 1, "U one shot")
	foe3.pos = nil
	worm.object.removed = true

	-- the Cradleback: with another player in sight she turns to them, alone she resets
	local bpl = place_of("boss")
	local brood = spawn_at(bpl)[1]
	local bp = brood.object.pos
	brood.hp_max, brood.health = 18802, 18802
	local bwall = math.floor(bp.x + 5.5)
	ray_world = {node = function(x) return x == bwall and Wk.IDS.rock or AIR end,
		param2 = function() return 0 end}
	local shielded = player_of("u2", {x = bp.x + 8, y = bp.y, z = bp.z}, 50000)
	local other = player_of("u3", {x = bp.x - 6, y = bp.y, z = bp.z}, 50000)
	brood.attack, brood.state = shielded, "attack"
	brood.temp.grug_nm_target = shielded
	resets = {}
	local turned
	local shots0 = spits()
	for k = 1, 40 do
		drive(brood, 0.05)
		if not turned and brood.attack == other then turned = k * 0.05 end
	end
	local nb, last_shot = spits()
	check(turned ~= nil and turned <= 1.2, "U she gives the shielded player up and turns to the other (" ..
		tostring(turned) .. " s)")
	eq(#resets, 0, "U with another player in sight she does not reset")
	check(nb == shots0 + 1 and last_shot.ent._grug_lock.target == other, "U and shoots at the other")
	other.pos = nil
	drive(brood, 6)
	resets = {}
	brood.attack, brood.state = nil, "stand"
	brood.temp.grug_nm_cycle = {}
	brood.temp.grug_nm_target = nil
	brood.temp.grug_nm_gave = nil
	brood.attack, brood.state = shielded, "attack"
	brood.health = 5000
	drive(brood, 1.5)
	check(#resets == 1 and brood.health == 18802 and brood.attack == nil,
		"U alone with the shielded player she resets home, healed")
	shielded.pos = nil
	brood.object.removed = true
	ray_world = nil
end

do
	-- U2: several players. A swing every 0.25 s, as mobs_redo answers one (a counted hit
	-- costs 10 health; an idle creature takes its hitter as its target).
	local function swing(ent, name, who)
		ent.resolved_armor = nil
		local void = entities[name].on_punch(ent, who) == true
		if not void then
			ent.health = ent.health - 10
			if ent.attack == nil then ent.attack, ent.state = who, "attack" end
		end
		return not void
	end
	-- the pure set: two players at once, the time and the distance
	local set = {}
	C.give_up(set, "a", {x = 0, y = 0, z = 0}, 100)
	C.give_up(set, "b", {x = 1, y = 0, z = 0}, 101)
	check(C.given_up(set, "a", {x = 0, y = 0, z = 0}, 110) and C.given_up(set, "b", {x = 1, y = 0, z = 0}, 110),
		"U2 two players given up at once")
	check(not C.given_up(set, "a", {x = 0, y = 0, z = 0}, 115.01), "U2 a give-up runs out after 15 s")
	check(not C.given_up(set, "b", {x = 9.1, y = 0, z = 0}, 110), "U2 or when its player moved 8 nodes")
	check(set.a == nil and set.b == nil, "U2 a run-out entry is dropped")

	-- the worm (Round 90 LURK): two blocked tries, the player leaves: it goes under and its
	-- count with it; back in its wake he brings out a new worm, three tries again
	local WORM_N = "grug_mobs:nether_worm"
	local pl = place_of("lurk")
	local worm = spawn_at(pl)[1]
	local wp = worm.object.pos
	worm.hp_max, worm.health = 3134, 3134
	local wall_x = math.floor(wp.x + 4.5)
	ray_world = {node = function(x) return x == wall_x and Wk.IDS.rock or AIR end,
		param2 = function() return 0 end}
	local r = player_of("u2r", {x = wp.x + 6, y = wp.y, z = wp.z}, 3000)
	swing(worm, WORM_N, r)
	drive(worm, 0.8)
	check(worm.temp.grug_nm_fails and worm.temp.grug_nm_fails.n == 2, "U2 two tries at a player stopped")
	r.pos = nil
	drive(worm, 1.2)
	check(worm.object.removed, "U2 the player gone, it went back under, its count with it")
	r.pos = {x = wp.x + 6, y = wp.y, z = wp.z}
	-- (the wall as a lip its eye sees over, no strike clearing it: the rest of U2; the
	-- cast's sight let through, Round 90 follow-up)
	local sees0 = grug_mobs.nether_sees
	grug_mobs.nether_sees = function() return true end
	NP.visit(r)
	settle(W.rise)
	local w2 = pl.live[1] and pl.live[1]:get_luaentity()
	if check(w2 ~= nil and w2 ~= worm, "U2 back in its wake: it comes out again") then
		drive(w2, W.emerge - W.rise)
		resets = {}
		swing(w2, WORM_N, r)
		drive(w2, 0.8)
		check(#resets == 0 and w2.attack == r and not grug_mobs.nether_given_up(w2, r),
			"U2 back again: not given up after two tries")
		r.pos = nil
		drive(w2, 1.2)
	end
	-- two players behind the wall, both swinging, 60 s: it comes out for them in turn and
	-- gives each up; nothing it takes stays (every worm that comes out is whole), a
	-- given-up player's hits never count, no shot
	local a = player_of("u2a", {x = wp.x + 6, y = wp.y, z = wp.z}, 3000)
	local b = player_of("u2b", {x = wp.x + 6, y = wp.y, z = wp.z + 1}, 3000)
	resets = {}
	local before = spits()
	local win = {} -- per player: whether its hits count, when they stopped counting
	local short_gap, counted, outs, whole, longest = 0, 0, 0, true, 0
	local current, hits = nil, {}
	local t = 0
	for k = 1, 1200 do
		if k % 20 == 0 then
			NP.visit(a)
			NP.visit(b)
		end
		run_afters()
		local e = pl.live[1] and pl.live[1]:get_luaentity()
		if current and current.object.removed then
			-- the worm went under: every hit it took went with it
			for _, h in ipairs(hits) do longest = math.max(longest, t - h) end
			current, hits = nil, {}
		end
		if e and e ~= current then
			current, hits, outs = e, {}, outs + 1
			whole = whole and e.health == 1000
		end
		if e and k % 5 == 0 then
			for _, who in ipairs({a, b}) do
				local w = win[who] or {}
				win[who] = w
				if swing(e, WORM_N, who) then
					counted = counted + 1
					hits[#hits + 1] = t
					if not w.open then
						if w.closed and t - w.closed < 14 then short_gap = short_gap + 1 end
						w.open = t
					end
				elseif w.open then
					w.open, w.closed = nil, t
				end
			end
		end
		if e then drive(e, 0.05) else clock_us = clock_us + 50000 end
		t = t + 0.05
	end
	check(spits() == before, "U2 two shielded players: no shot in 60 s")
	check(outs >= 4 and #resets >= 4, ("U2 it came out for them %d times, every give-up with nobody to " ..
		"strike a reset (%d) and back under"):format(outs, #resets))
	check(whole, "U2 every worm that comes out is whole")
	-- (out of the ground, three tries at each of the two, a look, the sink)
	check(counted > 0 and longest <= W.emerge + 4, ("U2 every counted hit (%d) went under with its worm " ..
		"within %.2f s"):format(counted, longest))
	eq(short_gap, 0, "U2 a player given up counts no hits again before the give-up runs out")
	a.pos, b.pos = nil, nil
	grug_mobs.nether_sees = sees0

	-- one shielded, one in the open: it fights the open one; the shielded one's hits are
	-- void and never turn it
	worm = spawn_at(pl)[1]
	for name in pairs(pl.gave) do pl.gave[name] = nil end
	local open = player_of("u2o", {x = wp.x - 6, y = wp.y, z = wp.z}, 3000)
	local sh = player_of("u2s", {x = wp.x + 6, y = wp.y, z = wp.z}, 3000)
	swing(worm, WORM_N, sh)
	resets = {}
	local flips, voided, shots0 = 0, 0, spits()
	drive(worm, 1.7)
	eq(worm.attack, open, "U2 the shielded one given up, it turns to the one in the open")
	check(entities[WORM_N]._grug_target_veto(worm, sh) == true,
		"U2 the given-up one fails the veto threat and a taunt read")
	-- (13 s: inside the give-up; after it the shielded one's hits count again while the
	-- worm fights the other, ordinary party play)
	for k = 1, 260 do
		if k % 5 == 0 then
			if not swing(worm, WORM_N, sh) then voided = voided + 1 end
		end
		drive(worm, 0.05)
		if worm.attack == sh then flips = flips + 1 end
	end
	eq(voided, 52, "U2 every hit of the given-up one is void")
	eq(flips, 0, "U2 and none turns it")
	eq(#resets, 0, "U2 no reset while it has someone to strike")
	check(spits() - shots0 >= 2, "U2 it strikes the one in the open")
	open.pos, sh.pos = nil, nil
	worm.object.removed = true

	-- the Cradleback in a group: the tank shielded, a damage dealer in the open
	local bpl = place_of("boss")
	local brood = spawn_at(bpl)[1]
	local bp = brood.object.pos
	brood.hp_max, brood.health = 18802, 18802
	local bwall = math.floor(bp.x + 5.5)
	ray_world = {node = function(x) return x == bwall and Wk.IDS.rock or AIR end,
		param2 = function() return 0 end}
	local tank = player_of("u2t", {x = bp.x + 8, y = bp.y, z = bp.z}, 50000)
	local dd = player_of("u2d", {x = bp.x - 6, y = bp.y, z = bp.z}, 50000)
	swing(brood, "grug_mobs:nether_worm_boss", tank)
	resets = {}
	drive(brood, 1.2)
	eq(brood.attack, dd, "U2 she gives the shielded tank up and turns to the damage dealer")
	local bflips, bvoid = 0, 0
	for k = 1, 200 do
		if k % 5 == 0 and not swing(brood, "grug_mobs:nether_worm_boss", tank) then bvoid = bvoid + 1 end
		drive(brood, 0.05)
		if brood.attack == tank then bflips = bflips + 1 end
	end
	check(bvoid == 40 and bflips == 0 and #resets == 0,
		"U2 the tank's hits void, never turning her, no reset (" .. bvoid .. " void, " .. bflips .. " flips)")
	check(entities["grug_mobs:nether_worm_boss"]._grug_target_veto(brood, tank) == true,
		"U2 the tank's taunt fails the veto")
	tank.pos, dd.pos = nil, nil
	brood.object.removed = true
	ray_world = nil
end

do
	-- I4: the fuse's reach marks on uneven ground: each on the floor's surface, inside the
	-- sphere the burst hurts, the next half node out not
	local M0 = grug_mapgen.nether
	local pl, cloud
	-- (an ordinary grotto's pack: a Sulphur Geysers' stands on its place's level ground, Round
	-- 91 PLACES)
	for _, p in ipairs(NP.places()) do
		if p.kind == "pack" and M0.site(p.site).type == "sulphur_grotto" and tostring(p.id):sub(1, 4) ~= "poi:" then
			for _, g in ipairs(M0.placements.gas) do
				if g.site == p.site then pl, cloud = p, g end
			end
		end
		if pl then break end
	end
	if check(pl ~= nil, "I4 a pack in a sulphur grotto") then
		ray_world = region_of(pl, M0.site(pl.site))
		local imps = spawn_at(pl)
		local imp = imps[1]
		gas.clear()
		gas.add("i4", {x = cloud.pos.x, y = cloud.pos.y, z = cloud.pos.z, r = cloud.radius})
		local f = M0.walk_at(cloud.pos)
		local fy = C.grid_feet(f, cloud.pos.x, cloud.pos.z)
		imp.object.pos = {x = cloud.pos.x, y = surface_of(ray_world, cloud.pos.x, fy, cloud.pos.z), z = cloud.pos.z}
		local foe = player_of("i4", {x = cloud.pos.x + 1, y = imp.object.pos.y, z = cloud.pos.z}, 3000)
		imp.attack, imp.state = foe, "attack"
		local before = #particles_played
		imp:do_custom(0.05)
		eq(imp.temp.grug_nm_fuse.phase, "fuse", "I4 the fuse burns in the real cloud")
		local marks, on_floor, inside, tight, lo, hi = 0, true, true, true, math.huge, -math.huge
		local cx, cy, cz, r = cloud.pos.x, cloud.pos.y, cloud.pos.z, cloud.radius
		for i = before + 1, #particles_played do
			local pp = particles_played[i]
			if pp.id == "nether_reach_mark" then
				marks = marks + 1
				local m = pp.frame.caster
				local y = m.y - 0.15
				local row = C.grid_feet(f, math.floor(m.x + 0.5), math.floor(m.z + 0.5))
				local sy = row and surface_of(ray_world, m.x, row, m.z)
				on_floor = on_floor and sy ~= nil and math.abs(sy - y) < 1e-9
				local dx, dz = m.x - cx, m.z - cz
				inside = inside and dx * dx + dz * dz + (y - cy) ^ 2 <= r * r + 1e-9
				local d = math.sqrt(dx * dx + dz * dz)
				local ox, oz = cx + dx / d * (d + 0.5), cz + dz / d * (d + 0.5)
				local row2 = C.grid_feet(f, math.floor(ox + 0.5), math.floor(oz + 0.5))
				local sy2 = row2 and surface_of(ray_world, ox, row2, oz)
				if sy2 and (d + 0.5) ^ 2 + (sy2 - cy) ^ 2 <= r * r then tight = false end
				lo, hi = math.min(lo, y), math.max(hi, y)
			end
		end
		check(marks >= 16, "I4 the reach marked (" .. marks .. " of 20 points)")
		check(on_floor, "I4 every mark lies on the floor's surface (0.15 over it)")
		check(inside, "I4 every mark is where a body is inside the burst")
		check(tight, "I4 half a node further out a body is outside it (or there is no floor)")
		print(("I4 the ring's floor spans %.1f nodes of height (cloud r %d)"):format(hi - lo, r))
		check(hi - lo >= 0.5, "I4 the ground under the ring is uneven")
		drive(imp, I.fuse)
		for _ = 1, 3 do step(0.1) end
		eq(foe.hp, 3000 - 750, "I4 the burst hurt the player beside it")
		gas.clear()
		foe.pos = nil
		for _, e in ipairs(imps) do e.object.removed = true end
		ray_world = nil
	end
end

do
	-- V: a punch from a player the creature cannot reach does nothing (ruling 4): the
	-- worm's from past its range or from the arrival hall; within its range, whatever
	-- cavern or way the player stands in, it counts. The Wickling's from the hall only.
	local pl = place_of("lurk")
	local worm = spawn_at(pl)[1]
	local wp = worm.object.pos
	local P = entities["grug_mobs:nether_worm"]
	local far = player_of("v1", {x = wp.x + W.spit_range + 1, y = wp.y, z = wp.z}, 3000)
	worm.resolved_armor, worm.attack = nil, nil
	worm.object.armor = {fleshy = 100}
	local r = P.on_punch(worm, far)
	check(r == true and worm.resolved_armor == nil and worm.attack == nil,
		"V a punch from past the worm's range does nothing")
	check(P._grug_target_veto(worm, far) == true, "V and that player is nobody's target")
	local next_cave = player_of("v2", {x = wp.x + W.spit_range - 2, y = wp.y, z = wp.z}, 3000)
	P.on_punch(worm, next_cave)
	eq(worm.resolved_armor, 100, "V one from within its range, in a neighbouring cavern, counts")
	check(P._grug_target_veto(worm, next_cave) == false, "V and that player may be its target")
	local hall_p = player_of("v3", {x = hall.centre.x, y = hall.centre.y, z = hall.centre.z}, 3000)
	worm.resolved_armor = nil
	check(P.on_punch(worm, hall_p) == true and worm.resolved_armor == nil and
		P._grug_target_veto(worm, hall_p) == true, "V from the arrival hall nothing")
	far.pos, next_cave.pos = nil, nil
	worm.object.removed = true
	local imps = spawn_at(place_of("pack"))
	local imp = imps[1]
	local IP = entities["grug_mobs:nether_imp"]
	local ip = imp.object.pos
	local away = player_of("v4", {x = ip.x + 40, y = ip.y, z = ip.z}, 3000)
	imp.object.armor = {fleshy = 100}
	imp.resolved_armor = nil
	IP.on_punch(imp, away)
	check(imp.resolved_armor == 100 and IP._grug_target_veto(imp, away) == false,
		"V a Wickling's hit from 40 nodes off counts (its chase leash decides)")
	imp.resolved_armor = nil
	check(IP.on_punch(imp, hall_p) == true and imp.resolved_armor == nil and
		IP._grug_target_veto(imp, hall_p) == true, "V and from the hall does nothing")
	away.pos, hall_p.pos = nil, nil
	for _, e in ipairs(imps) do e.object.removed = true end
end

do
	-- H: the hint to a player whose hit does nothing: once, then at most one every 3 s;
	-- outside the place and given up read differently; never for a counted hit
	local pl = place_of("lurk")
	local worm = spawn_at(pl)[1]
	local wp = worm.object.pos
	local P = entities["grug_mobs:nether_worm"]
	local far = player_of("h1", {x = wp.x + W.spit_range + 2, y = wp.y, z = wp.z}, 3000)
	local near_p = player_of("h2", {x = wp.x + 2, y = wp.y, z = wp.z}, 3000)
	-- (one more in its reach keeps it out of the ground while h2 is given up)
	local keep = player_of("h3", {x = wp.x - 3, y = wp.y, z = wp.z}, 3000)
	flashes = {}
	P.on_punch(worm, near_p)
	eq(#flashes, 0, "H no hint for a counted hit")
	P.on_punch(worm, far)
	eq(#flashes, 1, "H a void hit from past its reach: one hint")
	eq(flashes[1] and flashes[1].text, "Out of its reach", "H which says it is out of its reach")
	for _ = 1, 10 do
		P.on_punch(worm, far)
		drive(worm, 0.1)
	end
	eq(#flashes, 1, "H ten more within a second: no more")
	drive(worm, 2.1)
	P.on_punch(worm, far)
	eq(#flashes, 2, "H after 3 s: the next")
	worm.temp.grug_nm_gave = {}
	C.give_up(worm.temp.grug_nm_gave, "h2", near_p:get_pos(), clock_us / 1e6)
	drive(worm, 3.1)
	P.on_punch(worm, near_p)
	eq(flashes[#flashes].text, "It cannot reach you here", "H a given-up player's void hit says so")
	eq(flashes[#flashes].name, "h2", "H to that player")
	far.pos, near_p.pos, keep.pos = nil, nil, nil
	worm.object.removed = true
end

-- ---- S. stuns, the fuse's lock, the far target (fix round 1) ----------------------------

do
	-- pure: a window by the clock, a stun in a warning, the fuse put out
	local st
	local sh = {phase = "shoulder", since = 50, t = 0}
	eq(C.brood_factor(sh, true, 51), B.raised, "S the shoulder by the clock")
	eq(C.brood_factor(sh, true, 50 + B.close_at + 1), B.outside,
		"S and shut after frame 45's time although the phase never stepped on (a stun)")
	-- the worm warns no more: a stun lets its phase run on by the stun's time
	st = {i = 2, phase = "rest", left = 2, t = 5.55}
	eq(C.after_stun(st, 1.5, C.WORM_PHASES, C.WORM_WARNINGS), nil, "S a stun in the worm's rest: no abort")
	check(near(st.left, 0.5) and near(st.t, 5.55), "S the rest ran on by the stun's time")
	st = {i = 2, phase = "rest", left = 0.3, t = 7.25}
	C.after_stun(st, 0.75, C.WORM_PHASES, C.WORM_WARNINGS)
	check(near(st.left, 0.01), "S a phase the stun outlasted ends on the next step, no overrun")
	eq(C.cycle_step(st, 0.05, C.WORM_PHASES, true), "spit", "S the next shot then, not a second one early")
	-- hers: a stun in her clutch's warning goes to her rest; one that ends her recovery:
	-- the clutch's warning whole
	st = {i = 3, phase = "clutch_warn", left = 1, t = 0.25}
	eq(C.after_stun(st, 1.2, C.BROOD_PHASES, C.BROOD_WARNINGS), "rest", "S a stun in her clutch's warning: rest")
	eq(st.phase, "rest", "S no clutch without a fresh warning")
	st = {i = 2, phase = "recover", left = 0.3, t = 5.25}
	C.after_stun(st, 0.75, C.BROOD_PHASES, C.BROOD_WARNINGS)
	eq(C.cycle_step(st, 0.05, C.BROOD_PHASES, true), "clutch_warn", "S her recovery ends after the stun")
	check(near(st.left, B.clutch_warn), "S and the clutch's warning lasts its whole clip (" .. st.left .. ")")
	-- a server step of a second at the recovery's end does not shorten the warning
	st = {i = 2, phase = "recover", left = 0.1, t = 5.45}
	eq(C.cycle_step(st, 1, C.BROOD_PHASES, true), "clutch_warn", "S a 1 s step ends the recovery")
	check(near(st.left, B.clutch_warn), "S and the warning still lasts its whole clip")
	for _, ph in ipairs({"clutch_warn", "release"}) do
		local b = {i = 1, phase = ph, left = 0.5, t = 0.2}
		eq(C.after_stun(b, 1, C.BROOD_PHASES, C.BROOD_WARNINGS), "rest",
			"S the Cradleback's " .. ph .. " cancelled by a stun")
	end
	local sho = {i = 5, phase = "shoulder", left = 2, t = 0.85}
	eq(C.after_stun(sho, 1, C.BROOD_PHASES, C.BROOD_WARNINGS), nil, "S a shoulder runs on")
	local f = {phase = "fuse", left = 1}
	check(C.imp_out(f) and f.phase == nil and f.rest == I.rest, "S a fuse put out rests as after a burst")
	check(not C.imp_out({}), "S nothing to put out")
end

do
	-- the worm: a stun in its rest neither fires a shot early nor a second one; the next
	-- shot comes on its time; a player shooting from the edge of its reach stays its
	-- target and it does not heal
	local pl = place_of("lurk")
	local worm = spawn_at(pl)[1]
	local wp = worm.object.pos
	local target = player_of("s1", {x = wp.x + 5, y = wp.y + 0.5, z = wp.z}, 3000)
	local c0 = clock_us
	local before = spits()
	drive(worm, 2.6)
	eq(spits(), before + 1, "S2 the first shot")
	eq(worm.temp.grug_nm_cycle.phase, "rest", "S2 its rest")
	clock_us = clock_us + 3e6 -- 3 s stunned: no step ran
	worm._grug_stun_left = 0
	drive(worm, 0.05)
	eq(spits(), before + 1, "S2 no shot at the stun's end")
	eq(worm.clip, "stand", "S2 standing")
	local shot2_us
	for _ = 1, 160 do
		drive(worm, 0.05)
		if spits() > before + 1 then
			shot2_us = clock_us - 50000
			break
		end
	end
	local gap = shot2_us and (shot2_us - c0) / 1e6
	check(gap and gap >= W.spit + W.rest - 0.06 and gap <= W.spit + W.rest + 0.11,
		("S2 the next shot on its time after the stun (%s s, 8.2)"):format(tostring(gap)))
	-- a player shooting from 20 nodes off, in another cavern, stays its target
	local far = player_of("s1far", {x = wp.x + 20, y = wp.y + 0.5, z = wp.z}, 3000)
	target.pos = nil
	resets = {}
	worm.attack, worm.state = far, "attack"
	worm.temp.grug_nm_target = far
	drive(worm, 2)
	eq(worm.temp.grug_nm_target, far, "S2 a player within its reach stays its target")
	eq(#resets, 0, "S2 and it does not heal to full")
	far.pos = nil
	for _, o in ipairs(objects) do
		if o.ent and o.ent.name == "grug_mobs:nether_spit" then o.removed = true end
	end
	worm.object.removed = true
end

do
	-- the Wickling: nothing moves it from the fuse to the recoil's end; a stun or a
	-- reset puts the fuse out; a target outside its cavern lights nothing
	local pl = place_of("pack")
	local imps = spawn_at(pl)
	local imp = imps[1]
	gas.clear()
	local at = imp.object:get_pos()
	gas.add("g3", {x = at.x, y = at.y + 1, z = at.z, r = 4})
	local foe = player_of("s3", {x = at.x + 1, y = at.y, z = at.z}, 3000)
	imp.attack, imp.state = foe, "attack"
	imp:do_custom(0.05)
	eq(imp.temp.grug_nm_fuse.phase, "fuse", "S3 the fuse burns")
	check(imp.knock_back == false and imp.jump_height == 0,
		"S3 no push, no walk clip, no hop while it burns")
	clock_us = clock_us + 1e6
	imp._grug_stun_left = 0
	imp:do_custom(0.05)
	eq(imp.temp.grug_nm_fuse.phase, nil, "S3 a stun puts the fuse out")
	check(rawget(imp, "knock_back") == nil and rawget(imp, "jump_height") == nil,
		"S3 and it is knocked back like any small mob again")
	drive(imp, I.fuse + I.flash)
	for _ = 1, 3 do step(0.1) end
	eq(foe.hp, 3000, "S3 no burst from a fuse put out")
	eq(imp.clip, "stand", "S3 standing")
	-- rested: a fresh fuse later, then a reset home puts it out
	imp.attack, imp.state = nil, "stand"
	drive(imp, I.rest)
	imp.attack, imp.state = foe, "attack"
	imp:do_custom(0.05)
	eq(imp.temp.grug_nm_fuse.phase, "fuse", "S3 a new fuse after its rest")
	imp.temp.grug_evading = {started = 0}
	imp:do_custom(0.05)
	eq(imp.temp.grug_nm_fuse.phase, nil, "S3 a reset home puts the fuse out")
	imp.temp.grug_evading = nil
	-- near home a reset drops the target without an evade run: put out too
	imp.attack, imp.state = nil, "stand"
	drive(imp, I.rest)
	imp.attack, imp.state = foe, "attack"
	imp:do_custom(0.05)
	eq(imp.temp.grug_nm_fuse.phase, "fuse", "S3 a fuse again")
	imp.attack, imp.state = nil, "stand"
	imp:do_custom(0.05)
	eq(imp.temp.grug_nm_fuse.phase, nil, "S3 a lost fight puts the fuse out")
	-- a dead target is no lost fight
	imp.attack, imp.state = nil, "stand"
	drive(imp, I.rest)
	imp.attack, imp.state = foe, "attack"
	imp:do_custom(0.05)
	foe.hp = 0
	imp:do_custom(0.05)
	eq(imp.temp.grug_nm_fuse.phase, "fuse", "S3 a dead target leaves the fuse burning")
	foe.hp = 3000
	drive(imp, I.fuse + I.flash + 0.1)
	for _ = 1, 3 do step(0.1) end
	gas.clear()
	gas.add("g3", {x = at.x, y = at.y + 1, z = at.z, r = 4})
	-- a target in the arrival hall lights nothing
	imp.attack, imp.state = nil, "stand"
	drive(imp, I.rest + 0.1)
	foe.pos = {x = hall.centre.x, y = hall.centre.y, z = hall.centre.z}
	imp.attack, imp.state = foe, "attack"
	imp.temp.grug_nm_leash = 0
	imp:do_custom(0.05)
	eq(imp.temp.grug_nm_fuse.phase, nil, "S3 no fuse for a target in the arrival hall")
	gas.clear()
	foe.pos = nil
	for _, e in ipairs(imps) do e.object.removed = true end
end

-- ---- R. respawn --------------------------------------------------------------------------

do
	local pl = place_of("pack")
	for _, o in ipairs(objects) do if o.ent then o.removed = true end end
	pl.live, pl.dead = {}, 0
	local visitor = player_of("r", {x = pl.pos.x + 20, y = pl.pos.y, z = pl.pos.z}, 3000)
	-- no fill from the hall, none from far away, none while the block is not active
	visitor.pos = {x = hall.centre.x, y = hall.centre.y, z = hall.centre.z}
	NP.visit(visitor)
	eq(#pl.live, 0, "R no fill from the arrival hall")
	visitor.pos = {x = pl.pos.x + 60, y = pl.pos.y, z = pl.pos.z}
	NP.visit(visitor)
	eq(#pl.live, 0, "R no fill from 60 nodes")
	visitor.pos = {x = pl.pos.x + 20, y = pl.pos.y, z = pl.pos.z}
	active_blocks = false
	NP.visit(visitor)
	eq(#pl.live, 0, "R no fill while its block is not active")
	active_blocks = true
	NP.visit(visitor)
	eq(#pl.live, I.pack, "R a player near: the pack fills")
	NP.visit(visitor)
	eq(#pl.live, I.pack, "R a full pack is not filled twice")
	-- one dies, the others are lost to an unload: the two come back, not the dead one
	local a = pl.live[1]:get_luaentity()
	grug_mobs.settle_mob_death(a)
	a.health = 0
	pl.live[2].removed, pl.live[3].removed = true, true
	a.object.removed = true
	NP.visit(visitor)
	eq(#pl.live, I.pack - 1, "R members lost to an unload come back, the dead does not")
	for _, o in ipairs(pl.live) do
		local e = o:get_luaentity()
		grug_mobs.settle_mob_death(e)
		e.health = 0
		o.removed = true
	end
	check(mobs_store[C.DUE_KEY] ~= nil, "R the cleared pack's time is saved")
	local dues = deserialize(mobs_store[C.DUE_KEY])
	eq(dues[pl.id], now_s + I.respawn, "R it is due after its respawn time")
	NP.visit(visitor)
	eq(#pl.live, 0, "R a cleared pack stays empty")
	now_s = now_s + I.respawn - 1
	NP.visit(visitor)
	eq(#pl.live, 0, "R still a second early")
	now_s = now_s + 1
	NP.visit(visitor)
	eq(#pl.live, I.pack, "R then it fills whole")
	check(mobs_store[C.DUE_KEY] == nil, "R and its time is gone")
	-- a cleared worm and her time, kept over a restart (Round 90 LURK: its place fills
	-- buried, it comes out when woken; a cleared place shows no rim until its time)
	local worm_place = place_of("lurk")
	for _, o in ipairs(objects) do if o.ent then o.removed = true end end
	worm_place.live, worm_place.dead = {}, 0
	visitor.pos = {x = worm_place.pos.x + 20, y = worm_place.pos.y, z = worm_place.pos.z}
	NP.visit(visitor)
	check(#worm_place.live == 0 and worm_place.rim and not worm_place.rim.removed,
		"R a worm's place fills buried: its rim, no worm")
	local w = rouse(worm_place)
	grug_mobs.settle_mob_death(w)
	w.health = 0
	w.object.removed = true
	eq(deserialize(mobs_store[C.DUE_KEY])[worm_place.id], now_s + W.respawn, "R a worm's time")
	NP.visit(visitor)
	check(#worm_place.live == 0 and not (worm_place.rim and not worm_place.rim.removed),
		"R a cleared worm's place shows no rim before its time")
	visitor.pos = nil
end

-- ---- Z. the buried worm (Round 90 LURK, the user's ruling 16) --------------------------

local RIM_N, WORM_N = "grug_mobs:nether_worm_rim", "grug_mobs:nether_worm"
local function d3(a, b)
	local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end
local function rim_up(pl) return pl.rim ~= nil and not pl.rim.removed end
local function worm_of(pl)
	local o = pl.live[1]
	return o and o:get_luaentity()
end
-- A walking cell's feet (y the floor's surface, as a player stands) at distance lo..hi of
-- `home` whose distance to every worm home but `home`'s field's own lies past `clear`,
-- and to each of `far_from` past its bound: the nearest to lo first.
local function stand_near(home, lo, hi, clear, far_from)
	local M0 = grug_mapgen.nether
	local f = M0.walk_at(home)
	local best, best_d
	for dz = -math.ceil(hi), math.ceil(hi) do
		for dx = -math.ceil(hi), math.ceil(hi) do
			local x, z = home.x + dx, home.z + dz
			local fy = f and C.grid_feet(f, x, z)
			if fy then
				local p = {x = x, y = fy - 0.5, z = z}
				local d = d3(p, home)
				local ok = d >= lo and d <= hi and Z.place_at(p) == "nether"
				for _, pl in ipairs(NP.places()) do
					if ok and pl.kind == "lurk" and pl.home ~= home and d3(p, pl.home) <= clear then
						local own = false
						for _, q in ipairs(far_from or {}) do own = own or q.place == pl end
						if not own then ok = false end
					end
				end
				for _, q in ipairs(far_from or {}) do
					local dq = d3(p, q.place.home)
					if ok and (dq <= q.beyond or (q.within and dq > q.within)) then ok = false end
				end
				if ok and (not best_d or d < best_d) then best, best_d = p, d end
			end
		end
	end
	return best
end
local function clear_all()
	for _, o in ipairs(objects) do if o.ent then o.removed = true end end
	afters = {}
end
local function spit_count() return (spits()) end

do
	-- a field of two in the generated layout
	local by = {}
	for _, pl in ipairs(NP.places()) do
		if pl.kind == "lurk" then
			by[pl.site] = by[pl.site] or {}
			table.insert(by[pl.site], pl)
		end
	end
	local fa, fb
	-- (an ordinary field: a Worm Nest's worms stand at its vents, nearer each other, Round 91
	-- PLACES)
	for _, pl in ipairs(NP.places()) do
		local list = pl.kind == "lurk" and tostring(pl.id):sub(1, 4) ~= "poi:" and by[pl.site]
		if not fa and list and #list == 2 and d3(list[1].home, list[2].home) <= 20 then
			fa, fb = list[1], list[2]
		end
	end
	check(fa ~= nil, "Z a worm field of two")
	clear_all()
	-- (the respawn times of the sections before have run out)
	now_s = now_s + W.respawn
	for _, pl in ipairs({fa, fb}) do pl.live, pl.dead, pl.rim = {}, 0, nil end
	for k in pairs(fa.gave) do fa.gave[k] = nil end
	-- a player at 13 to 16 nodes of the first (and past every other worm's wake), in sight
	local p13 = stand_near(fa.home, 13, 16, W.wake + 1, {{place = fb, beyond = W.wake + 1}})
	-- the trigger spot: 8 to 10 of the first, past the second's wake (the respawn below) and
	-- within its reach (it follows the field only for a player it would take)
	local p10 = stand_near(fa.home, 8, 10, W.wake + 1,
		{{place = fb, beyond = W.wake + 1, within = W.notice - 1}})
	if check(p13 ~= nil and p10 ~= nil, "Z spots round the field (past its wake and within)") then
		local zp = player_of("zp", {x = p13.x, y = p13.y, z = p13.z}, 3000)
		local s0 = spit_count()
		NP.visit(zp)
		check(rim_up(fa) and rim_up(fb) and #fa.live == 0 and #fb.live == 0,
			"Z a worm's place fills buried: its rim only, no creature")
		-- the rim: the worm's mesh with its body under the floor and shrunk to nothing,
		-- no mob, not pointable, not physical, never saved, no step, immortal, no punch
		local RP = entities[RIM_N]
		local ip = RP.initial_properties
		check(ip.mesh == registered[WORM_N].mesh and ip.textures[1] == registered[WORM_N].textures[1][1],
			"Z the rim is the worm's own mesh and skin (its torn lips)")
		local ov = fa.rim.bones and fa.rim.bones.Haunch
		check(ov and ov.position.vec.y == -10 * W.sunk and ov.scale.vec.y < 0.01,
			"Z its body moved " .. W.sunk .. " nodes under the floor and shrunk to a point")
		-- (Round 91 VENT, the user: "the spikes stick out of the ground") its heel and lips lower
		local hv = fa.rim.bones and fa.rim.bones.Heel
		check(hv and W.lips and W.lips > 0 and hv.position.vec.y == -10 * W.lips and
			(hv.position.interpolation or 0) == 0 and hv.scale == nil,
			"Z its heel and torn lips " .. tostring(W.lips) .. " nodes lower than the model draws them")
		check(fa.rim.anim and fa.rim.anim.range.x == 0 and fa.rim.anim.range.y == 0 and fa.rim.anim.speed == 0,
			"Z it holds the stand clip's first frame (the lips never move)")
		check(ip.pointable == false and ip.physical == false and ip.static_save == false and
			ip.nametag == nil and ip.collisionbox[4] == 0 and ip.selectionbox[4] == 0,
			"Z not pointable (no swing, shot, cast or aim ray points it), no body, never saved, no name tag")
		check(not RP._cmi_is_mob and RP.on_step == nil and RP.do_custom == nil and RP.health == nil,
			"Z no mob: no health, no step (no lava, no environment damage), nothing the health bar reads")
		check(fa.rim.armor.immortal == 1 and RP.on_punch(fa.rim.ent) == true,
			"Z immortal, and a punch does nothing")
		-- every ability target and area filter asks the one predicate, which takes mobs only;
		-- the combat ray names an object a mob only with the same field
		local abil = read("mods/PLAYER/grug_abilities/init.lua")
		local hm = abil:match("local function hostile_mob%(user, ent%)(.-)\nend")
		check(hm and hm:find("ent._cmi_is_mob", 1, true) and
			abil:find("return hostile_mob(user, ent) and not evading(ent)", 1, true),
			"Z no skill, area or nearest-enemy search takes it (valid_target: mobs only)")
		check(read("mods/CORE/grug_core/combat_ray.lua"):find("if ent._cmi_is_mob then", 1, true),
			"Z the crosshair names no rim a target (combat_ray: mobs only)")
		-- gas: a burst over the rim hurts nothing there
		local hits = gas.burst({x = fa.home.x, y = fa.home.y + 1, z = fa.home.z, r = 4})
		check(#hits == 0 and rim_up(fa), "Z a gas burst over the rim hurts nothing")
		-- not from 13 nodes, not behind rock, not from the arrival hall
		eq(spit_count(), s0, "Z buried: no shot")
		zp.pos = {x = p10.x, y = p10.y, z = p10.z}
		ray_extra = function() return "fixture:rock" end
		NP.visit(zp)
		ray_extra = nil
		check(rim_up(fa) and #fa.live == 0, "Z a player within its wake behind rock does not wake it")
		check(not C.may_reach("hall", fa.home, p10, W.wake) and not C.may_reach("above", fa.home, p10, W.wake) and
			C.may_reach("nether", fa.home, p10, W.wake), "Z never from the arrival hall or above the band")
		check(not C.may_reach("nether", fa.home, {x = fa.home.x + W.wake + 0.5, y = fa.home.y, z = fa.home.z}, W.wake),
			"Z never past its wake")
		-- a player it gave up does not wake it
		C.give_up(fa.gave, "zp", zp:get_pos(), clock_us / 1e6)
		NP.visit(zp)
		check(rim_up(fa) and #fa.live == 0, "Z nor a player it gave up")
		fa.gave.zp = nil
		-- in sight within its wake: it wakes. Its rim plays the emerge clip with its body
		-- rising out of the vent; it is no creature yet (no name tag, no health bar, nothing
		-- to point at, target or hurt: LURK fix round 1) until the body is out
		NP.visit(zp)
		local wake_us = clock_us
		check(#fa.live == 0 and rim_up(fa) and fa.waking == wake_us,
			"Z in sight within " .. W.wake .. " nodes: it wakes, its rim rising, no creature yet")
		local ro = fa.rim.bones.Haunch
		check(ro.position.vec.y == 0 and ro.position.interpolation == W.rise and
			ro.scale.vec.y == 1 and fa.rim.anim.range.x == 66 and fa.rim.anim.range.y == 94,
			"Z the rim plays the emerge clip, its body whole and rising over " .. W.rise .. " s")
		local rh = fa.rim.bones.Heel
		check(rh and rh.position.vec.y == 0 and rh.position.interpolation == W.rise,
			"Z its lips rise with the body over " .. W.rise .. " s (Round 91 VENT)")
		eq(#afters, 2, "Z the body's coming out and the field's other worm queued")
		settle(W.rise - 0.05)
		check(#fa.live == 0 and rim_up(fa), "Z no creature while the body rises (" .. W.rise .. " s)")
		check(fb.waking ~= nil and rim_up(fb) and #fb.live == 0,
			"Z the field's other worm, a player in its reach, wakes " .. W.stagger .. " s later")
		settle(0.05)
		local wa = worm_of(fa)
		check(wa ~= nil and not rim_up(fa) and fa.waking == nil, "Z the body out: the worm takes the rim's place")
		check(wa and wa.temp.grug_nm_rise == wake_us and wa.object.anim.range.x == 66 + W.rise * 20 and
			wa.object.anim.range.y == 94 and wa.animation_current == "emerge",
			"Z in the emerge clip's rest, from the frame the rim showed (" .. (66 + W.rise * 20) .. ")")
		check(wa and (wa.object.bones == nil or wa.object.bones.Haunch == nil),
			"Z its body up: no override, the model's own place")
		eq(wa and wa.health, 1000, "Z whole")
		-- the clip's rest: no shot before its end
		wa.clip_log = {}
		local t = 0
		while t < W.emerge - W.rise - 0.1 do
			drive(wa, 0.05)
			run_afters()
			t = t + 0.05
		end
		eq(spit_count(), s0, "Z no shot while it comes out")
		local wb = worm_of(fb)
		check(wb ~= nil and not rim_up(fb) and wb.temp.grug_nm_rise ~= nil, "Z the field broke out together")
		drive(wa, 0.15)
		eq(spit_count(), s0 + 1, "Z then it shoots at once (no warning)")
		eq(wa.attack, zp, "Z at the player who woke it")
		check(wa.clip_log[1] and wa.clip_log[1].clip == "stand" and
			math.abs((wa.clip_log[1].us - wake_us) / 1e6 - W.emerge) < 0.06,
			"Z the stand loop right after the emerge's frames")
		-- the second worm dies while the field is out: its place comes back buried after its
		-- time while the first still fights (the player stands past its wake)
		drive(wb, W.emerge + 0.1)
		grug_mobs.settle_mob_death(wb)
		wb.health = 0
		wb.object.removed = true
		local due = deserialize(mobs_store[C.DUE_KEY])[fb.id]
		eq(due, now_s + W.respawn, "Z its time as before (the place's due, unchanged)")
		eq(registered[WORM_N].drops[1].name, C.COIN, "Z the coin as before")
		now_s = now_s + W.respawn
		drive(wa, 0.5)
		NP.visit(zp)
		check(rim_up(fb) and #fb.live == 0 and worm_of(fa) == wa and not wa.object.removed,
			"Z the dead one comes back buried while the other fights")
		-- an unload takes the fighting one and the rim: both come back buried, no time written
		local store0 = mobs_store[C.DUE_KEY]
		wa.object.removed, fb.rim.removed = true, true
		zp.pos = {x = p13.x, y = p13.y, z = p13.z}
		NP.visit(zp)
		check(rim_up(fa) and rim_up(fb) and #fa.live == 0 and #fb.live == 0 and mobs_store[C.DUE_KEY] == store0,
			"Z after an unload both lie buried again; no time written")
		-- the player dies while the body rises: no creature ever comes, the rim sinks back,
		-- and the field's other worm (nobody in its reach then) stays buried
		zp.pos = {x = p10.x, y = p10.y, z = p10.z}
		local s1 = spit_count()
		NP.visit(zp)
		zp.hp = 0
		settle(W.rise + W.stagger + 0.05)
		local back = fa.rim and fa.rim.bones.Haunch
		check(#fa.live == 0 and #fb.live == 0 and rim_up(fa) and rim_up(fb) and fa.waking == nil and
			fb.waking == nil and back and back.position.vec.y == -10 * W.sunk and back.scale.vec.y < 0.01 and
			back.position.interpolation == W.sink,
			"Z a player dead before the body is out: no creature, the rim sinks back, its field stays buried")
		local bh = fa.rim and fa.rim.bones.Heel
		check(bh and W.lips and bh.position.vec.y == -10 * W.lips and bh.position.interpolation == W.sink,
			"Z its lips back down to the rest with the body (Round 91 VENT)")
		check(fa.rim.anim.range.x == 66, "Z (its lips still in the emerge clip while the body sinks)")
		settle(W.sink)
		check(fa.rim.anim.range.x == 0 and fa.rim.anim.range.y == 0 and fa.rim.anim.speed == 0,
			"Z then back to the rest frame (LURK fix round 2)")
		-- the player logs out once the first is out: it goes back under after its clip; the
		-- other, woken for him, never comes out
		zp.hp = 3000
		NP.visit(zp)
		settle(W.rise)
		local w1 = worm_of(fa)
		zp.pos = nil
		local came = false
		for _ = 1, 60 do
			drive(w1, 0.05)
			run_afters()
			came = came or #fb.live > 0
		end
		check(w1 ~= nil and w1.object.removed and rim_up(fa) and rim_up(fb) and not came and
			spit_count() == s1, "Z a player gone mid-emerge: no shot, back under; the other never came out")
		-- a DoT or area put on a worm before it went under lands on nothing: the worm is no
		-- more, the rim is no mob, and the next to come out is whole
		zp.pos = {x = p10.x, y = p10.y, z = p10.z}
		NP.visit(zp)
		settle(W.rise)
		local w3 = worm_of(fa)
		w3.health = 400
		zp.pos = nil
		drive(w3, W.emerge - W.rise + 1.2)
		local living = 0
		for _, o in ipairs(core.get_objects_inside_radius(fa.home, 3)) do
			local e = o:get_luaentity()
			if e and e.name == WORM_N then living = living + 1 end
		end
		check(w3.object.removed and w3.object:get_luaentity() == nil and living == 0,
			"Z a hit or tick due after it went under finds no creature there")
		zp.pos = {x = p10.x, y = p10.y, z = p10.z}
		NP.visit(zp)
		settle(W.rise)
		local w4 = worm_of(fa)
		check(w4 ~= nil and w4 ~= w3 and w4.health == 1000, "Z the next one to come out is whole")
		zp.pos = nil
		-- (LURK fix round 1) a field mate that would take nobody (here: no player in its
		-- sight) stays buried when its field breaks out: no rise, no creature, nothing that
		-- comes out to sink again; its own wake brings it out later
		clear_all()
		for _, pl in ipairs({fa, fb}) do pl.live = {} end
		local blind = fb.home
		ray_extra = function(a) return a.x == blind.x and a.z == blind.z and "fixture:rock" or nil end
		zp.pos = {x = p10.x, y = p10.y, z = p10.z}
		NP.visit(zp)
		local rim_b = fb.rim
		local stirred = false
		for _ = 1, 40 do
			settle(0.05)
			stirred = stirred or fb.waking ~= nil or #fb.live > 0 or fb.rim ~= rim_b
		end
		check(worm_of(fa) ~= nil and not stirred and fb.rim.bones.Haunch.scale.vec.y < 0.01,
			"Z its field out, a mate that would take nobody stays buried: never rises, never sinks")
		ray_extra = nil
		-- (LURK fix round 2) while its mate fights, the player stepping into its sight within
		-- its reach (past its wake) brings it out; with the field back under, the same spot
		-- does not
		local qb = stand_near(fb.home, W.wake + 1, W.notice - 1, W.wake + 1,
			{{place = fa, beyond = W.wake + 1}})
		if check(qb ~= nil, "Z a spot in that mate's reach, past both wakes") then
			zp.pos = {x = qb.x, y = qb.y, z = qb.z}
			NP.visit(zp)
			check(fb.waking ~= nil, ("Z its mate out, the player in its sight %.1f nodes off: it wakes"):format(
				d3(qb, fb.home)))
			settle(W.rise)
			local wbq = worm_of(fb)
			check(wbq ~= nil, "Z and joins the fight")
			-- both back under (the real bury), then the same spot: nothing
			for _, pl in ipairs({fa, fb}) do
				local e = worm_of(pl)
				if e then NP.bury(e) end
			end
			local stirred2 = false
			for _ = 1, 4 do
				NP.visit(zp)
				settle(0.5)
				stirred2 = stirred2 or fb.waking ~= nil or #fb.live > 0 or fa.waking ~= nil or #fa.live > 0
			end
			check(rim_up(fa) and rim_up(fb) and not stirred2,
				"Z the field back under: the same spot wakes nothing (only the " .. W.wake .. "-node wake)")
		end
		local pb = stand_near(fb.home, 6, 10, W.wake + 1, {{place = fa, beyond = 0}})
		if check(pb ~= nil, "Z a spot in that mate's wake") then
			zp.pos = {x = pb.x, y = pb.y, z = pb.z}
			NP.visit(zp)
			settle(W.rise)
			check(worm_of(fb) ~= nil, "Z its own wake brings it out")
		end
		zp.pos = nil
		clear_all()
	end
end

do
	-- a field of three (the layout's fields hold one or two worms: one more added to the
	-- placements), and a restart: the world as the reset files and the places read it again
	local M0 = grug_mapgen.nether
	local L3 = deep_copy(L0)
	local by = {}
	for i, lk in ipairs(L3.placements.lurks) do
		by[lk.site] = by[lk.site] or {}
		table.insert(by[lk.site], i)
	end
	local nests = {}
	for _, b in ipairs(L3.placements.bosses) do nests[b.site] = true end
	local site, extra
	for _, lk in ipairs(L3.placements.lurks) do
		local list = by[lk.site]
		if not site and #list == 2 and not nests[lk.site] then
			local a, b = L3.placements.lurks[list[1]], L3.placements.lurks[list[2]]
			local f = M0.walk_at(a.pos)
			for dz = -6, 6 do
				for dx = -6, 6 do
					local x, z = math.floor((a.pos.x + b.pos.x) / 2) + dx, math.floor((a.pos.z + b.pos.z) / 2) + dz
					local fy = f and C.grid_feet(f, x, z)
					if not extra and fy and math.abs(fy - a.pos.y) <= 2 then
						local p = {x = x, y = fy, z = z}
						if d3(p, a.pos) >= 4 and d3(p, b.pos) >= 4 then extra = p end
					end
				end
			end
			if extra then site = lk.site end
		end
	end
	if check(site ~= nil, "Z a worm field of two to make three") then
		table.insert(L3.placements.lurks, {site = site, pos = extra})
		local store0 = mobs_store[C.DUE_KEY]
		NP = boot(0, 0, L3)
		core.after = fake_after
		afters = {}
		eq(mobs_store[C.DUE_KEY], store0, "Z a restart keeps the times")
		local field = {}
		for _, pl in ipairs(NP.places()) do
			if pl.kind == "lurk" and pl.site == site then field[#field + 1] = pl end
		end
		eq(#field, 3, "Z three worms in one field")
		local far = {}
		for _, pl in ipairs(field) do far[#far + 1] = {place = pl, beyond = 0, within = W.notice - 1} end
		local at = stand_near(field[1].home, 6, 10, W.wake + 1, far)
		if check(at ~= nil, "Z a spot in the first's wake, in reach of all three") then
			local zq = player_of("zq", {x = at.x, y = at.y, z = at.z}, 3000)
			local up, rising, lying = 0, 0, 0
			NP.visit(zq)
			for _, pl in ipairs(field) do
				if worm_of(pl) then up = up + 1 end
				if rim_up(pl) and pl.waking then rising = rising + 1 elseif rim_up(pl) then lying = lying + 1 end
			end
			check(up == 0 and rising == 1 and lying == 2,
				"Z after a restart the field lay buried: the woken one's rim rising, two lying")
			up = 0
			settle(2 * W.stagger + W.rise)
			for _, pl in ipairs(field) do
				if worm_of(pl) and not rim_up(pl) then up = up + 1 end
			end
			eq(up, 3, "Z a field of three breaks out together (all out " .. (2 * W.stagger + W.rise) .. " s after the wake)")
			zq.pos = nil
		end
		clear_all()
	end
end

-- ---- SI. the cast's sight (Round 90 follow-up) -------------------------------------------
-- core.line_of_sight stops at every node but air (environment.cpp:63-79), so a torch hid a
-- player; the cast asks grug_mobs.nether_sees: walkable nodes, liquids and unknown nodes
-- stop it, a torch does not. (The fake engine's line_of_sight answers "blocked" for every
-- line, so any test that still asked it would fail here.)

do
	local by, fa, fb = {}, nil, nil
	for _, pl in ipairs(NP.places()) do
		if pl.kind == "lurk" then
			by[pl.site] = by[pl.site] or {}
			table.insert(by[pl.site], pl)
		end
	end
	for _, pl in ipairs(NP.places()) do
		local list = pl.kind == "lurk" and by[pl.site]
		if not fa and list and #list == 2 and d3(list[1].home, list[2].home) <= 20 then
			fa, fb = list[1], list[2]
		end
	end
	local function fresh()
		clear_all()
		for _, pl in ipairs({fa, fb}) do pl.live, pl.dead, pl.rim, pl.waking = {}, 0, nil, nil end
		for k in pairs(fa.gave) do fa.gave[k] = nil end
		for k in pairs(fb.gave) do fb.gave[k] = nil end
	end
	now_s = now_s + W.respawn
	local p10 = fa and stand_near(fa.home, 8, 10, W.wake + 1,
		{{place = fb, beyond = W.wake + 1, within = W.notice - 1}})
	local qb = fa and stand_near(fb.home, W.wake + 1, W.notice - 1, W.wake + 1,
		{{place = fa, beyond = W.wake + 1}})
	if check(p10 ~= nil and qb ~= nil, "SI a field of two and spots round it") then
		local zs = player_of("zs", {x = p10.x, y = p10.y, z = p10.z}, 3000)
		-- the wake: a torch on the line does not stop it; rock and lava do
		for _, case in ipairs({{"fixture:torch", true}, {"fixture:rock", false}, {"fixture:lava", false}}) do
			fresh()
			ray_extra = function() return case[1] end
			NP.visit(zs)
			ray_extra = nil
			check((fa.waking ~= nil) == case[2], ("SI %s on the line of a worm's wake: %s"):format(case[1],
				case[2] and "it wakes" or "it stays buried"))
		end
		-- the mate's test: its field out, the player in its reach past its wake, a torch on
		-- its line: it wakes; rock: it does not
		for _, case in ipairs({{"fixture:torch", true}, {"fixture:rock", false}}) do
			fresh()
			zs.pos = {x = qb.x, y = qb.y, z = qb.z}
			NP.visit(zs) -- (the rims laid; qb lies past both wakes)
			NP.emerge(fa, true)
			settle(W.rise)
			ray_extra = function(a) return a.x == fb.home.x and a.z == fb.home.z and case[1] or nil end
			NP.visit(zs)
			ray_extra = nil
			check(worm_of(fa) ~= nil and (fb.waking ~= nil) == case[2], ("SI %s on a field mate's line, its " ..
				"mate out: %s"):format(case[1], case[2] and "it wakes" or "it stays buried"))
		end
		-- the target test before a shot: a worm out takes a player behind a torch and shoots;
		-- behind rock it takes nobody
		for _, case in ipairs({{"fixture:torch", true}, {"fixture:rock", false}}) do
			fresh()
			local worm = rouse(fa)
			local wp = worm.object.pos
			local foe = player_of("si", {x = wp.x + 6, y = wp.y, z = wp.z}, 3000)
			local before = spits()
			ray_extra = function() return case[1] end
			drive(worm, 0.1)
			ray_extra = nil
			check((worm.attack == foe and spits() == before + 1) == case[2] and
				(case[2] or worm.attack == nil), ("SI %s between a worm and a player: %s"):format(case[1],
				case[2] and "it takes him and shoots" or "it takes nobody"))
			foe.pos = nil
		end
		-- the hall's rule unchanged: a player in the arrival hall wakes nothing
		fresh()
		local function state()
			local out = {}
			for _, pl in ipairs(NP.places()) do
				if pl.kind == "lurk" then out[#out + 1] = tostring(pl.waking) .. "/" .. #pl.live end
			end
			return table.concat(out, ",")
		end
		local before_hall = state()
		zs.pos = {x = hall.centre.x, y = hall.centre.y, z = hall.centre.z}
		ray_extra = function() return "fixture:torch" end
		NP.visit(zs)
		settle(W.rise + 3 * W.stagger)
		ray_extra = nil
		check(state() == before_hall, "SI a player in the arrival hall wakes nothing")
		zs.pos = nil
		fresh()
	end
end

-- ---- CL. the Cradleback's clutch goes at the named player (ruling 19) --------------------

do
	local pl = place_of("boss")
	local M0 = grug_mapgen.nether
	local f = M0.walk_at(pl.pos)
	ray_world = Wk.region(M0.c, {x = pl.pos.x - 16, y = pl.pos.y - 9, z = pl.pos.z - 16},
		{x = pl.pos.x + 16, y = pl.pos.y + 10, z = pl.pos.z + 16})
	local sides = {{1, 0, "east"}, {-1, 0, "west"}, {0, 1, "south"}, {0, -1, "north"}, {1, 1, "a diagonal"}}
	local yaws = {}
	for _, side in ipairs(sides) do
		local brood = spawn_at(pl)[1]
		brood.damage = 115.05
		local home = brood.object:get_pos()
		local n = math.sqrt(side[1] * side[1] + side[2] * side[2])
		local tx, tz = math.floor(home.x + side[1] / n * 4 + 0.5), math.floor(home.z + side[2] / n * 4 + 0.5)
		local fy = C.grid_feet(f, tx, tz)
		local target = player_of("cl", {x = tx, y = (fy or home.y + 0.5) - 0.5, z = tz}, 500000)
		local st = brood.temp.grug_nm_cycle
		warning_lines = {}
		for _ = 1, 200 do
			if st and st.phase == "clutch_warn" then break end
			drive(brood, 0.05)
			st = brood.temp.grug_nm_cycle
		end
		local aim = st.aim
		local bearing = math.atan2(-(tx - home.x), tz - home.z)
		local _, lateral = C.lane_frame(home, aim.fx, aim.fz, target.pos)
		check(st.phase == "clutch_warn" and near(brood.object.yaw, bearing, 1e-9) and st.lit[2] and
			math.abs(lateral) < 1e-9 and #warning_lines == 1 and warning_lines[1].text == B.line:format("cl"),
			"CL the named player " .. side[3] .. " of her: her mouth, the lit middle groove and the line at him")
		yaws[#yaws + 1] = aim.yaw
		local still0 = target.still and #target.still or 0
		for _ = 1, 80 do
			if st.pools then break end
			drive(brood, 0.05)
		end
		local hit = target.still and target.still[still0 + 1]
		check(hit and hit.object == brood.object and hit.amount == math.floor(brood.damage * B.egg_mult),
			"CL and the sweep hits him there")
		target.pos = nil
		brood.object.removed = true
	end
	local distinct = 0
	for i = 1, #yaws do
		local same = false
		for j = 1, i - 1 do same = same or near(yaws[i], yaws[j], 1e-6) end
		if not same then distinct = distinct + 1 end
	end
	eq(distinct, #sides, "CL five sides, five directions (no fixed facing)")
	-- a clutch with nobody to aim at shows no marks (FIGHT's review: it did for one step)
	local brood = spawn_at(pl)[1]
	local home = brood.object:get_pos()
	local foe = player_of("cl0", {x = home.x + 4, y = home.y, z = home.z}, 500000)
	local st
	for _ = 1, 200 do
		drive(brood, 0.05)
		st = brood.temp.grug_nm_cycle
		if st.phase == "recover" and st.left <= 0.06 then break end
	end
	foe.pos = nil
	brood.attack, brood.temp.grug_nm_target = nil, nil
	warning_lines = {}
	local marks0 = 0
	for _, pp in ipairs(particles_played) do if pp.id == "nether_groove" then marks0 = marks0 + 1 end end
	drive(brood, 0.2)
	local marks1 = 0
	for _, pp in ipairs(particles_played) do if pp.id == "nether_groove" then marks1 = marks1 + 1 end end
	check(st.phase ~= "clutch_warn" and st.lit == nil and marks1 == marks0 and #warning_lines == 0 and
		brood.temp.grug_telegraph ~= true, "CL a clutch with nobody to aim at shows no marks, no line, no \"!!\"")
	brood.object.removed = true
	ray_world = nil
end

-- ---- G. the reward and the Nether reset -------------------------------------------------

grug_inventory = {give = function(player, stack)
	player.inv[#player.inv + 1] = stack
	return ItemStack("")
end}
local rolled = 0
grug_items = {roll_gear_item = function(ilvl, quality)
	rolled = rolled + 1
	local s = ItemStack("grug_gear:boss_piece")
	s.ilvl, s.quality = ilvl, quality
	return s
end}
local function kill(player, id)
	for _, fn in ipairs(boss_kill_callbacks) do fn(player, id or C.CREDIT_ID) end
end
local function coins(player)
	local n = 0
	for _, s in ipairs(player.inv) do if s:get_name() == C.COIN then n = n + s:get_count() end end
	return n
end
local function pieces(player)
	local n = 0
	for _, s in ipairs(player.inv) do if s:get_name() == "grug_gear:boss_piece" then n = n + 1 end end
	return n
end
do
	-- her death settles through the ledger with the credit id
	local pl = place_of("boss")
	for _, o in ipairs(objects) do if o.ent then o.removed = true end end
	pl.live, pl.dead = {}, 0
	local v = player_of("gv", {x = pl.pos.x + 20, y = pl.pos.y, z = pl.pos.z}, 3000)
	NP.visit(v)
	local brood = pl.live[1]:get_luaentity()
	ledger_calls = {}
	grug_mobs.settle_mob_death(brood)
	eq(#ledger_calls, 1, "G her death settles through the bosses' ledger")
	eq(ledger_calls[1] and ledger_calls[1].credit_as, C.CREDIT_ID, "G with her credit id")
	eq(deserialize(mobs_store[C.DUE_KEY])[pl.id], now_s + B.respawn, "G her time")
	v.pos = nil

	local p = player_of("gp", nil, 3000)
	kill(p)
	eq(coins(p), B.coins, "G ten coins")
	eq(pieces(p), 1, "G the item of the boss-drop band")
	eq(p:get_meta():get_string(C.LOOT_KEY), "0", "G recorded at the Nether's number")
	kill(p)
	eq(coins(p), 2 * B.coins, "G ten coins every kill")
	eq(pieces(p), 1, "G the item once per reset")
	kill(p, "rift:1")
	eq(coins(p), 2 * B.coins, "G another boss's credit gives nothing here")
	local item_level, item_quality = nil, nil
	-- the Nether reset: the setting raised, a new start
	NP = boot(1, 1, N.build(params(), N.seed_text("12345", 1, 1), accept))
	check(grug_core.nether_reset.pending(), "G the reset applies at this start")
	eq(grug_core.nether_reset.applied, 1, "G the Nether's number 1")
	check(mobs_store[C.DUE_KEY] == nil, "G the respawn times cleared by the reset")
	-- the character, not in the band, catches up where it stands
	p:get_meta():set_string("grug_classes:race", "dwarf")
	check(grug_core.nether_reset.behind(p), "G the character is behind the record")
	grug_core.nether_reset.caught_up(p)
	eq(p:get_meta():get_string(C.LOOT_KEY), "", "G its item record cleared (register_on_relocate)")
	kill(p)
	eq(pieces(p), 2, "G a new item after the reset")
	eq(p:get_meta():get_string(C.LOOT_KEY), "1", "G recorded at the new number")
	kill(p)
	eq(pieces(p), 2, "G and again once")
	-- a character that never caught up (an older record in its meta) is still due
	local q = player_of("gq", nil, 3000)
	q:get_meta():set_string(C.LOOT_KEY, "0")
	kill(q)
	eq(pieces(q), 1, "G a stale record does not block the item")
	eq(rolled, 3, "G three items rolled in all")
	local last = q.inv[#q.inv]
	item_level, item_quality = last.ilvl, last.quality
	eq(item_level, B.loot_ilvl, "G at the boss-drop band's level")
	check(item_quality == 2 or item_quality == 3, "G blue or gold")
end

-- ---- the effects' budget ------------------------------------------------------------------

do
	local ids = {}
	for id in pairs(registry) do ids[#ids + 1] = id end
	table.sort(ids)
	eq(table.concat(ids, ","),
		"nether_brood_pool,nether_egg,nether_fuse,nether_groove,nether_lintel,nether_mask,nether_palm,nether_reach_mark,nether_sac_ripe,nether_seam,nether_shadow,nether_weight",
		-- (Round 91 CAST: nether_mobs.lua loads the next families, the Stillvoice's palm with them;
		-- Round 91 MINIBOSS: and the mini-bosses, their six effects with them)
		"E the twelve effects registered within the particle rules (her shot line went with ruling 12)")
end

os.time = real_time
if failures > 0 then
	error(("R90 MOBS PORTABLE FAIL failures=%d checks=%d"):format(failures, checks), 0)
end
print(("R90 MOBS PORTABLE PASS checks=%d"):format(checks))
