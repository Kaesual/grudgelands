-- Round 91 lane CAST fixture (LuaJIT, plain 5.1): the Latchstone, the Bankbreaker and the
-- Stillvoice. Loads the REAL grug_mobs nether_cast.lua, nether_mobs.lua,
-- nether_families.lua and nether_places.lua, grug_core's nether.lua, homing.lua and reset
-- files, the REAL gas, and GEN's REAL generator for generated layouts, on the small fake
-- engine of tools/r90_mobs (copied, with a few additions below).
--   A  the clips: the handover's frames, every phase lasts its clip, the warnings' lengths
--   C  the pure rules: passing a plinth, behind a player, the leap's arc, the factors, the
--      gust's strip and push (Stone Ward), the draw's end over the floor (a hole, a step),
--      its releases and drain, the velocity; which family a pack place holds by its
--      cavern; a place of interest's own creatures (the `families` reader)
--   P0 the places of a synthetic layout: the place of interest's families replace its
--      cavern's; an ordinary statue gallery's two Latchstones beside its statues, clear
--      of its worm, facing its centre
--   L  the Latchstone through its real code: stone (no mob, no tag, never saved), the
--      torch tell, a pass wakes it (the warning: wake clip, ember, "!!", a quarter), the
--      leap one body length behind, the nape (1.5), the fight, no held pose, home and
--      stone again (no death, no coin); a hit wakes it at a quarter; a stun ends its
--      warning without a leap; a peaceful player wakes nothing
--   B  the Bankbreaker: blows, the charge's warning (the lane marked, "!!",
--      charge_start), the charge (moved down the lane, a hit once, thrown on), his
--      recovery (1.5); the gust's warning (the strip marked), the gust (the player in the
--      strip thrown 4 nodes to his left, one behind his raised wrist untouched), half
--      under Stone Ward; no target, no move; a stun cancels a warning
--   V  the Stillvoice: blows, her warning (palm, "!!", the warning line naming him), the
--      draw through a carrier (he rides it, drawn 3 nodes, let go), her drain (a hit, a
--      heal); a companion's hit breaks it (no drain), his own does not; her sight line;
--      out of sight at the warning's end; the Hall of Voices' boon breaks her first draw;
--      a dead player let go; never across a lava channel; a rider not reached for; the
--      carrier's own safety
--   R  their return after their respawn times, the coin, level 65, normal, silent, the veto
--   T  (r91-sight) the cast's sight: a torch on the line hides nobody (a wake by passing,
--      the leap's landing, the gust, the draw's warning and hold, the drain); rock does
--      (the gust, a drawn player let go)
--   E  the effects: one new (her palm), the moves' marks in the dozens
--   G  over three generated layouts: every family's spot a walking cell, far from the
--      hall's calm zone, in its caverns only, no perch beside a worm; the members per
--      floor before and after (printed)
-- Usage: luajit tools/r91_cast/portable_test.lua <repo>
local repo = arg and arg[1] or "."
local failures, checks = 0, 0
-- R91_CAST_VERBOSE=1 prints the passing checks too (their labels carry the measurements).
local VERBOSE = os.getenv("R91_CAST_VERBOSE") == "1"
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
	line_of_sight = function() return true end,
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

-- ---- Round 91 CAST: the fake engine's additions -------------------------------------------

local SCR = "grug_mobs:nether_succubus"
local GAR = "grug_mobs:nether_gargoyle"
local STN = "grug_mobs:nether_gargoyle_stone"
local DEM = "grug_mobs:nether_demon"
local CAR = "grug_mobs:nether_draw_carrier"

-- players: their look, what they wield, attachment
local base_player_of = player_of
player_of = function(name, pos, hp_max)
	local p = base_player_of(name, pos, hp_max)
	p.look, p.wield = 0, ""
	function p:get_look_horizontal() return self.look end
	function p:get_wielded_item() return ItemStack(self.wield) end
	function p:set_attach(parent) self.parent = parent end
	function p:get_attach() return self.parent end
	function p:set_detach() self.parent = nil end
	function p:set_pos(q) self.pos = {x = q.x, y = q.y, z = q.z} end
	return p
end
-- objects: an interpolated move, a punch through the entity's own on_punch, acceleration,
-- the textures last set
local base_object_of = object_of
object_of = function(pos, ent)
	local o = base_object_of(pos, ent)
	function o:move_to(q) self.pos = {x = q.x, y = q.y, z = q.z}; self.moved = (self.moved or 0) + 1 end
	function o:punch(hitter, tflp, caps, dir)
		local e = self.ent
		if e and e.on_punch then return e:on_punch(hitter, tflp, caps, dir) end
	end
	function o:set_acceleration(a) self.acc = a end
	function o:set_properties(p) if p.textures then self.textures = p.textures end end
	return o
end
core.get_item_group = function(name, group)
	if group == "torch" and name == "default:torch" then return 1 end
	return 0
end
-- What stands on a creature's line of sight (r91-sight): nil (air), "rock" (walkable: it
-- stops the cast's sight) or "torch" (a body walks through it: it does not). The engine's
-- raycast yields it at the line's middle for every line longer than half a node across
-- (the floor's vertical surface rays pass), and core.line_of_sight is the engine's: any
-- node but air stops it, the torch too (so a test that a torch hides nothing fails while
-- a family still asks core.line_of_sight).
local between = nil
local marker
core.registered_nodes["fixture:rock"] = {walkable = true}
core.registered_nodes["default:torch"] = {walkable = false, drawtype = "torchlike"}
core.raycast = function(a, b)
	local dx, dz = b.x - a.x, b.z - a.z
	local yielded = false
	return function()
		if yielded or not between or dx * dx + dz * dz < 0.25 then return nil end
		yielded = true
		marker = {x = math.floor((a.x + b.x) / 2 + 0.5), y = math.floor((a.y + b.y) / 2 + 0.5),
			z = math.floor((a.z + b.z) / 2 + 0.5)}
		return {type = "node", under = marker, above = marker,
			intersection_point = {x = (a.x + b.x) / 2, y = (a.y + b.y) / 2, z = (a.z + b.z) / 2}}
	end
end
core.get_node_or_nil = function(p)
	if between and marker and p.x == marker.x and p.y == marker.y and p.z == marker.z then
		return {name = between == "rock" and "fixture:rock" or "default:torch"}
	end
	return {name = "air"}
end
core.line_of_sight = function() return between == nil end
local statuses = {}
grug_core.get_status = function(player, id)
	return statuses[player:get_player_name()] and statuses[player:get_player_name()][id] or nil
end
grug_mobs.set_base_texture = function(self, t) self.skin = t[1] end
-- core.after on the fake clock
local afters = {}
core.after = function(seconds, fn, ...)
	afters[#afters + 1] = {at = clock_us + math.floor(seconds * 1e6 + 0.5), fn = fn, args = {...}}
end

local L, D, S = C.LATCHSTONE, C.BANKBREAKER, C.STILLVOICE

-- ---- A. the clips: every phase lasts its clip ---------------------------------------------

local fam_text = read("mods/ENTITIES/grug_mobs/nether_families.lua")
local function frames(mob, clip)
	local block = fam_text:match('register_mob%(' .. mob .. '.-do_custom')
	local a = tonumber(block and block:match(clip .. "_start = (%d+)"))
	local b = tonumber(block and block:match(clip .. "_end = (%d+)"))
	return a, b
end
local function clip_len(mob, clip)
	local a, b = frames(mob, clip)
	return a and (b - a) / 20 or -1
end
do
	-- the handover's frames (tools/r91_model/HANDOVER.md)
	local want = {
		GARGOYLE = {stand = {0, 40}, walk = {41, 57}, punch = {58, 69}, die = {70, 87},
			wake = {90, 96}, leap = {97, 105}, land = {106, 119}, petrify = {120, 132}},
		DEMON = {stand = {0, 40}, walk = {41, 65}, punch = {66, 78}, die = {79, 98},
			charge_wind = {99, 105}, charge = {106, 122}, gust = {123, 138}, land = {139, 154}},
		SUCCUBUS = {stand = {0, 40}, walk = {41, 73}, punch = {74, 83}, die = {84, 104},
			draw = {105, 110}, draw_hold = {111, 135}, release = {136, 147}, drain = {148, 161}},
	}
	for mob, clips in pairs(want) do
		for clip, f in pairs(clips) do
			local a, b = frames(mob, clip)
			eq(a and (a .. "-" .. b), f[1] .. "-" .. f[2], "A " .. mob .. " " .. clip .. " frames")
		end
	end
	-- a phase lasts its clip, plus a step at most (no held last frame)
	local function lasts(len, phase, label)
		check(phase >= len - 1e-9 and phase <= len + 0.051, ("A %s: %.2f s for a clip of %.2f s"):format(label, phase, len))
	end
	lasts(clip_len("GARGOYLE", "wake"), L.wake_clip, "the Latchstone's wake")
	lasts(clip_len("GARGOYLE", "leap"), L.leap, "its leap")
	lasts(clip_len("GARGOYLE", "land"), L.land, "its landing")
	lasts(clip_len("GARGOYLE", "petrify"), L.petrify, "its petrify")
	lasts(clip_len("DEMON", "charge_wind"), D.charge_start, "the Bankbreaker's charge_start")
	lasts(clip_len("DEMON", "gust"), D.gust, "his gust")
	lasts(clip_len("DEMON", "land"), D.recover, "his recovery")
	lasts(clip_len("SUCCUBUS", "draw"), S.draw_clip, "the Stillvoice's draw")
	lasts(clip_len("SUCCUBUS", "release"), S.release, "her release")
	lasts(clip_len("SUCCUBUS", "drain"), S.drain, "her drain")
	check(near(D.gust_at, (127 - 123) / 20, 1e-9), "A the gust's push at its frame 127")
	check(near(S.drain_at, (152 - 148) / 20, 1e-9), "A the drain's pulse at its frame 152")
	-- the warnings are at least a second and a half (the Latchstone's, the gust's, the draw's)
	check(L.wake >= 1.5 and D.gust_warn >= 1.5 and S.warn >= 1.5 and D.charge_warn >= 1.2,
		"A every move's warning lasts 1.2 s (the charge) or 1.5 s and more")
end

-- ---- C. the pure rules ----------------------------------------------------------------------

do
	-- passing a plinth
	local noted = {}
	check(not C.latch_look(noted, "a", 10, 0, true), "C a player far off is no pass")
	check(not C.latch_look(noted, "a", 7, 0, true), "C nor one who never came to the plinth")
	check(not C.latch_look(noted, "a", 4, 0, true) and noted.a, "C one within 5 is noted at its plinth")
	check(not C.latch_look(noted, "a", 6, 0, true), "C still near (6 nodes)")
	check(C.latch_look(noted, "a", 7, 0, true) and not noted.a, "C walked on past 6.5: he passed it")
	C.latch_look(noted, "b", 4, 0, true)
	check(not C.latch_look(noted, "b", 8, 0, false) and not noted.b, "C out of its sight he is forgotten")
	C.latch_look(noted, "c", 4, 5, true)
	check(not noted.c, "C 5 rows above its plinth is not at its plinth")
	-- behind a player: looking +Z (look 0), behind is -Z
	local b = C.behind({x = 0, y = 0, z = 0}, 0)
	check(near(b.x, 0, 1e-9) and near(b.z, -L.behind, 1e-9), "C one body length behind a player looking +Z")
	b = C.behind({x = 0, y = 0, z = 0}, math.pi / 2)
	check(near(b.x, L.behind, 1e-9) and near(b.z, 0, 1e-9), "C and behind one looking -X (look pi/2)")
	local top = C.arc({x = 0, y = 0, z = 0}, {x = 4, y = 0, z = 0}, 0.5)
	check(near(top.y, L.arc, 1e-9) and near(top.x, 2, 1e-9), "C the leap's arc tops at the middle")
	-- factors
	eq(C.latch_factor("wake"), L.stone, "C its wake is stone")
	eq(C.latch_factor("land"), L.nape, "C its landing the nape")
	eq(C.latch_factor(nil), 1, "C else a whole hit")
	eq(C.brute_factor("recover"), D.raised, "C the Bankbreaker's recovery")
	eq(C.brute_factor("gust_warn"), 1, "C not his warning")
	-- the gust's strip and push
	check(C.in_strip(3, 0) and C.in_strip(5.5, 2.5) and not C.in_strip(0, 0) and not C.in_strip(3, 2.6)
		and not C.in_strip(6, 0), "C the strip: 0.5 to 5.5 in front, 2.5 to each side")
	local dir, dist = C.gust_throw(0, 1, false)
	local _, lat = C.lane_frame({x = 0, y = 0, z = 0}, 0, 1, dir)
	check(near(lat, -1, 1e-9) and dist == D.gust_throw, "C the gust throws toward his left (local -X), 4 nodes")
	local _, d2 = C.gust_throw(0, 1, true)
	eq(d2, D.gust_ward, "C under Stone Ward 2 nodes")
	check(C.charge_len(1) == 4 and C.charge_len(6) == 9 and C.charge_len(20) == D.charge_len and
		C.charge_len(0) == 3, "C a charge runs 3 past its target, 3 to 10 nodes")
	-- a throw bounded by the floor, at every kind of edge (Fix round 1, review High 1)
	local flat0 = function() return 5 end
	local te, hold, td = C.throw_end(flat0, {x = 1, y = 5, z = 1}, {x = -1, z = 0}, 4)
	check(te and near(te.x, -3, 1e-9) and te.y == 5 and near(hold, 4 / D.throw_speed + 0.4, 1e-9) and td == 4,
		"C a throw on flat ground: its whole 4 nodes")
	local edges = {
		lava = function(x) if x >= 2.5 and x < 4.5 then return nil end return 5 end,   -- no walking cell
		chasm = function(x) if x >= 2.5 then return -20 end return 5 end,             -- a drop off a deck
		step = function(x) if x >= 2.5 then return 7 end return 5 end,                -- a step of two
		wall = function(x) if x >= 2.5 then return nil end return 5 end,              -- rock
	}
	for kind, h in pairs(edges) do
		local e2 = C.throw_end(h, {x = 0, y = 5, z = 0}, {x = 1, z = 0}, 4)
		-- the first bad column (x 3, from 2.5) found at 2.5: half a node back, at 1.5
		check(e2 and near(e2.x, 1.5, 1e-9), ("C a throw toward %s stops half a node before it (%.1f)"):format(kind,
			e2 and e2.x or -1))
	end
	check(C.throw_end(edges.lava, {x = 1.5, y = 5, z = 0}, {x = 1, z = 0}, 4) == nil,
		"C at the edge itself (less than half a node left): no throw")
	check(C.throw_end(function() return nil end, {x = 0, y = 5, z = 0}, {x = 1, z = 0}, 4) == nil,
		"C a player on no walking cell is not thrown")
	local stair = function(x) return x >= 1.5 and 6 or 5 end
	local e3 = C.throw_end(stair, {x = 0, y = 5, z = 0}, {x = 1, z = 0}, 4)
	check(e3 and near(e3.x, 4, 1e-9) and e3.y == 6, "C a step of one is no edge")
	-- the leap's landing: a standing cell or none (review Low 4)
	local function grid(cells, clear)
		local f = {x0 = 0, z0 = 0, sx = 10, sz = 10, base_y = 0}
		local hs, cs = {}, {}
		for z = 0, 9 do
			for x = 0, 9 do
				local h = cells(x, z)
				hs[#hs + 1] = string.char(h or 255)
				cs[#cs + 1] = string.char(h and (clear or 3) or 0)
			end
		end
		f.grid = table.concat(hs) .. string.rep(string.char(255), 100) .. table.concat(cs)
		return f
	end
	local g1 = grid(function() return 5 end)
	local lc = C.landing_cell(g1, {x = 5, y = 5, z = 3.5}, {x = 5, y = 5, z = 5}, 5)
	check(lc and lc.x == 5 and (lc.z == 3 or lc.z == 4), "C a landing on the cell behind him")
	local g2 = grid(function(x, z) if x == 5 and z == 5 then return 5 end end)
	check(C.landing_cell(g2, {x = 5, y = 5, z = 3.5}, {x = 5, y = 5, z = 5}, 5) == nil,
		"C no cell but his own: no landing")
	local g3 = grid(function() return 5 end, 1)
	check(C.landing_cell(g3, {x = 5, y = 5, z = 3.5}, {x = 5, y = 5, z = 5}, 5) == nil,
		"C cells of one row clear: no landing (its body 1.65)")
	local g4 = grid(function(x, z)
		if z <= 4 then return 9 end
		if x == 5 and z == 5 then return 5 end
	end)
	check(C.landing_cell(g4, {x = 5, y = 5, z = 3.5}, {x = 5, y = 5, z = 5}, 5) == nil,
		"C a ledge four rows up: no landing")
	local tv = C.pull_velocity({x = 0, y = 0, z = 0}, 0, {x = 4, y = 0, z = 0}, D.throw_speed, 0.5, D.throw_arrive)
	check(near(tv.x, D.throw_speed, 1e-9), "C a throw's carrier at its own speed")
	-- the draw
	local flat = function() return 0 end
	local e, d = C.draw_end(flat, {x = 0, y = 0, z = 0}, {x = 10, y = 0, z = 0})
	check(e and near(e.x, 3, 1e-9) and near(d, 3, 1e-9), "C a draw takes 3 nodes at most")
	e, d = C.draw_end(flat, {x = 0, y = 0, z = 0}, {x = 3, y = 0, z = 0})
	check(e and near(e.x, 1.5, 1e-9), "C never closer to her than 1.5")
	check(C.draw_end(flat, {x = 0, y = 0, z = 0}, {x = 1.6, y = 0, z = 0}) == nil, "C one at her side is not drawn")
	local hole = function(x) if x > 1.2 and x < 1.8 then return nil end return 0 end
	e = C.draw_end(hole, {x = 0, y = 0, z = 0}, {x = 10, y = 0, z = 0})
	check(e and e.x <= 1.0 + 1e-9, "C the draw stops before a hole (lava, water, a drop)")
	local wall = function(x) return x >= 2 and 2 or 0 end
	e = C.draw_end(wall, {x = 0, y = 0, z = 0}, {x = 10, y = 0, z = 0})
	check(e and e.x < 2, "C and before a step of two")
	eq(C.draw_released(0.5, 1, true, true), "broken", "C a companion's hit breaks it")
	eq(C.draw_released(0.5, 1, false, false), "sight", "C so does her sight line")
	eq(C.draw_released(0.5, 0.2, true, false), "arrived", "C arrived")
	eq(C.draw_released(1.5, 1, true, false), "timer", "C its time")
	eq(C.draw_released(1.0, 1, true, false), nil, "C else it goes on")
	check(C.drains("arrived") and C.drains("timer") and not C.drains("broken") and not C.drains("sight")
		and not C.drains("ward"), "C only a draw that ran out drains")
	local v = C.pull_velocity({x = 0, y = 0, z = 0}, -1, {x = 3, y = 0, z = 0})
	check(near(v.x, S.speed, 1e-9) and v.y == -1, "C the carrier at its speed, falling as it falls")
	v = C.pull_velocity({x = 0, y = 0, z = 0}, 0, {x = 0.5, y = 0, z = 0})
	check(near(v.x, S.speed * 0.5, 1e-9), "C slowing within a node of the end")
	-- placement rules
	local seen = {}
	for site = 1, 400 do
		for _, t in ipairs({"plain", "worm_field", "chasm", "poison_lake", "sulphur_grotto", "statue_gallery"}) do
			local k = C.pack_family(t, site, 0)
			seen[t .. ":" .. k] = (seen[t .. ":" .. k] or 0) + 1
		end
	end
	check(not seen["chasm:brute"] and not seen["poison_lake:voice"] and not seen["sulphur_grotto:brute"]
		and not seen["sulphur_grotto:voice"] and not seen["statue_gallery:brute"]
		and not seen["statue_gallery:voice"], "C no Bankbreaker by a chasm, no family in a grotto or a gallery's centre")
	check((seen["plain:voice"] or 0) > 80 and (seen["plain:brute"] or 0) > 80 and (seen["plain:pack"] or 0) > 120,
		"C a plain's pack: Wicklings, Stillvoices and Bankbreakers (" .. tostring(seen["plain:pack"]) .. "/" ..
		tostring(seen["plain:voice"]) .. "/" .. tostring(seen["plain:brute"]) .. " of 400)")
	eq(C.pack_family("plain", 17, 3), C.pack_family("plain", 17, 3), "C the same on every start")
	-- a place of interest's own creatures (the POI design's record)
	local poi = {id = "p9", site = 4, creatures = {packs = {{pos = {x = 1, y = 2, z = 3}, size = 3}},
		lurks = {{pos = {x = 5, y = 2, z = 5}}},
		families = {{family = "latchstone", pos = {x = 2, y = 2, z = 2}, facing = {x = 1, z = 0}},
			{family = "stillvoice", pos = {x = 3, y = 2, z = 2}}, {family = "dragon", pos = {x = 0, y = 0, z = 0}}}}}
	local pl = {bosses = {}, packs = {{id = "pack_1", site = 4, pos = {x = 0, y = 2, z = 0}, size = 3},
		{id = "pack_2", site = 8, pos = {x = 50, y = 2, z = 0}, size = 3}},
		lurks = {{site = 4, pos = {x = 9, y = 2, z = 9}}, {site = 8, pos = {x = 59, y = 2, z = 9}}}, pois = {poi}}
	local list, held = C.places(pl, 0, function(id) return {id = id, type = "statue_gallery"} end)
	local kinds = {}
	for _, p in ipairs(list) do kinds[#kinds + 1] = p.kind .. "@" .. p.site end
	eq(table.concat(kinds, ","), "pack@4,lurk@4,latch@4,voice@4,pack@8,lurk@8",
		"C the place's own creatures replace its cavern's; an unknown family is skipped")
	check(held[4] and not held[8], "C the held caverns")
	check(near(list[3].yaw, C.yaw_of(1, 0), 1e-9) and list[4].yaw == nil, "C a family's facing at rest")
	eq(#C.places(pl), 4, "C without the sites the places are Round 90's (the cavern's own)")
end

-- ---- the synthetic arena: a flat floor, its walk grid, a layout's read interface ------------

local Y = -6000            -- the feet row of the floor
local FEET = Y - 0.5       -- a body's position standing on it
local function make_floor(x0, z0, sx, sz, h_of)
	local hs, ms, cs = {}, {}, {}
	for z = z0, z0 + sz - 1 do
		for x = x0, x0 + sx - 1 do
			local h = h_of(x, z)
			hs[#hs + 1] = string.char(h and h + 10 or 255)
			ms[#ms + 1] = string.char(255)
			cs[#cs + 1] = string.char(h and 5 or 0)
		end
	end
	return {x0 = x0, z0 = z0, sx = sx, sz = sz, base_y = Y - 10,
		grid = table.concat(hs) .. table.concat(ms) .. table.concat(cs)}
end
-- a lava channel across x = 125..126 (no walking cell) and a hole at (128, 40)
-- a lava channel across x = 125..126 (no walking cell), a hole at (128, 40), a chasm's
-- floor 8 rows down at x 100..110, z 30..40 (the drop beside a gallery or a bridge), and a
-- void at x 140.., z 30..50 with one island cell (160, 40)
local F = make_floor(-20, -20, 200, 120, function(x, z)
	if x == 125 or x == 126 then return nil end
	if x == 128 and z == 40 then return nil end
	if x >= 100 and x <= 110 and z >= 30 and z <= 40 then return -8 end
	if x >= 140 and z >= 30 and z <= 50 then
		if x == 160 and z == 40 then return 0 end
		return nil
	end
	return 0
end)

local SITES = {
	{id = 5, type = "plain", x = 40, y = Y, z = 10, k = 1},
	{id = 7, type = "statue_gallery", x = 40, y = Y, z = 70, k = 1},
}
local BY = {}
for _, s in ipairs(SITES) do BY[s.id] = s end
local SHAPES = {}
for _, d in ipairs({{1, -1}, {-1, 1}}) do
	for _, a in ipairs({4, 8}) do
		local px, pz = 40 + d[1] * a, 70 + d[2] * a
		SHAPES[#SHAPES + 1] = {t = "box", kind = "brimstone", owners = {7}, x1 = px, x2 = px + 1, z1 = pz, z2 = pz + 1}
	end
end
local POI = {id = "poi_1", kind = "gargoyle_cathedral", site = 5, pos = {x = 40, y = Y, z = 10},
	creatures = {families = {
		{family = "latchstone", pos = {x = 10, y = Y, z = 10}, facing = {x = 1, z = 0}},
		{family = "bankbreaker", pos = {x = 40, y = Y, z = 10}},
		{family = "stillvoice", pos = {x = 100, y = Y, z = 10}},
	}}}
local PLACEMENTS = {bosses = {}, packs = {}, gas = {}, pois = {POI},
	lurks = {{site = 7, pos = {x = 46, y = Y, z = 64}, spot = "statues"}}}
local HALL_BOX = {min = {x = 1000, y = Y - 3, z = 1000}, max = {x = 1030, y = Y + 10, z = 1030}}
local function arena()
	return {ready = true, level = 1, record = 0, placements = PLACEMENTS,
		layout = {sites = SITES, shapes = SHAPES,
			calm = {zone = {x1 = 994, x2 = 1036, z1 = 994, z2 = 1036, y1 = Y - 3, y2 = Y + 10}}},
		site = function(id) return BY[id] end,
		walk_at = function(pos)
			local x, z = math.floor(pos.x + 0.5), math.floor(pos.z + 0.5)
			if x >= F.x0 and z >= F.z0 and x < F.x0 + F.sx and z < F.z0 + F.sz and math.abs(pos.y - Y) < 8 then
				return F, (z - F.z0) * F.sx + (x - F.x0) + 1
			end
			return nil
		end}
end

local mobs_store = {}
local function boot()
	hooks.mods_loaded = nil
	for k in pairs(passes) do passes[k] = nil end
	core.settings.get = function(_, key) if key == "grug_reset_nether" then return "0" end return nil end
	core.get_mod_storage = function() return new_store({}) end
	core.request_shutdown = function() end
	grug_core.severe = {report = function() end}
	dofile(repo .. "/mods/CORE/grug_core/map_reset.lua")
	dofile(repo .. "/mods/CORE/grug_core/nether_reset.lua")
	grug_mobs.storage = new_store(mobs_store)
	registry = {}
	dofile(repo .. "/mods/ENTITIES/grug_mobs/nether_mobs.lua")
	dofile(repo .. "/mods/ENTITIES/grug_mobs/nether_places.lua")
	grug_mapgen = {nether = arena()}
	Z.set_hall(HALL_BOX)
	fire("mods_loaded")
	return grug_mobs.nether
end
local NP = boot()
C = grug_mobs.nether_cast

local function place_of(kind, site)
	for _, pl in ipairs(NP.places()) do
		if pl.kind == kind and (not site or pl.site == site) then return pl end
	end
end
local function count_effect(id, from)
	local n = 0
	for i = (from or 0) + 1, #particles_played do if particles_played[i].id == id then n = n + 1 end end
	return n
end
local function advance(seconds)
	clock_us = clock_us + math.floor(seconds * 1e6 + 0.5)
end
local function drive(ent, seconds, dt, each)
	local t = 0
	dt = dt or 0.05
	while t < seconds - 1e-9 do
		ent:do_custom(dt)
		if each then each() end
		advance(dt)
		t = t + dt
	end
end
local function live_of(pl)
	return pl.live[1] and pl.live[1]:get_luaentity()
end

-- ---- P0. the places of the synthetic layout --------------------------------------------------

do
	local latch, brute, voice = place_of("latch", 5), place_of("brute", 5), place_of("voice", 5)
	check(latch and brute and voice, "P0 the place of interest's three families are places")
	check(place_of("pack", 5) == nil, "P0 its cavern's own placements gave way")
	local perches = {}
	for _, pl in ipairs(NP.places()) do
		if pl.kind == "latch" and pl.site == 7 then perches[#perches + 1] = pl end
	end
	eq(#perches, C.GALLERY_PERCHES, "P0 an ordinary statue gallery holds two Latchstones")
	for _, p in ipairs(perches) do
		local nearpillar = false
		for _, sh in ipairs(SHAPES) do
			if p.pos.x >= sh.x1 - 1 and p.pos.x <= sh.x2 + 1 and p.pos.z >= sh.z1 - 1 and p.pos.z <= sh.z2 + 1 then
				nearpillar = true
			end
		end
		check(nearpillar, "P0 " .. p.id .. " beside a statue")
		check(math.abs(p.pos.x - 46) > 2 or math.abs(p.pos.z - 64) > 2, "P0 " .. p.id .. " clear of its worm")
		local dx, dz = 40 - p.pos.x, 70 - p.pos.z
		check(near(p.yaw, math.atan2(-dx, dz), 1e-9), "P0 " .. p.id .. " faces the gallery's centre")
	end
end

-- ---- L. the Latchstone ---------------------------------------------------------------------

do
	local pl = place_of("latch", 5)
	local walker = player_of("walker", {x = 30, y = FEET, z = 10}, 3000)
	NP.visit(walker)
	local stone = pl.stone and pl.stone:get_luaentity()
	check(stone ~= nil and stone.name == STN, "L its place fills with its stone")
	eq(#pl.live, 0, "L no creature while perched")
	check(stone and not stone._cmi_is_mob and registered[STN] == nil and entities[STN].initial_properties.static_save == false,
		"L the stone is no mob (no tag, no health bar, no target frame) and never saved")
	check(stone and near(pl.stone.yaw, C.yaw_of(1, 0), 1e-9), "L it faces as the place says")
	local SP = entities[STN]
	-- the torch tell
	local torch = player_of("torch", {x = 13, y = FEET, z = 10}, 3000)
	torch.wield = "default:torch"
	SP.on_step(stone, 1.0)
	eq(pl.stone.textures and pl.stone.textures[1], "grug_mobs_nether_gargoyle_ember.png",
		"L a torch held within 4 nodes lights its slit")
	torch.pos = {x = 16, y = FEET, z = 10}
	SP.on_step(stone, 1.0)
	eq(pl.stone.textures[1], "grug_mobs_nether_gargoyle.png", "L gone at 6 nodes")
	torch.wield = ""
	torch.pos = {x = 13, y = FEET, z = 10}
	SP.on_step(stone, 1.0)
	eq(pl.stone.textures[1], "grug_mobs_nether_gargoyle.png", "L a player without a torch shows nothing")
	torch.pos = nil
	-- a player walking past its plinth
	walker.pos = {x = 10, y = FEET, z = 13}
	SP.on_step(stone, 0.3)
	check(stone._noted and stone._noted.walker, "L the walker at its plinth is noted")
	eq(#pl.live, 0, "L still stone while he is beside it")
	walker.pos = {x = 10, y = FEET, z = 18}
	walker.look = 0 -- walking on along +Z
	SP.on_step(stone, 0.3)
	local ent = live_of(pl)
	check(ent ~= nil and ent.name == GAR, "L he walked on past it: the Latchstone wakes")
	check(pl.stone == nil, "L its stone gave way")
	if ent then
		ent.damage = 64
		eq(ent.temp.grug_nf.phase, "wake", "L its warning")
		eq(ent.skin, "grug_mobs_nether_gargoyle_ember.png", "L its slit lit")
		check(ent.temp.grug_telegraph, "L the !! in its tag")
		eq(ent.clip, "wake", "L the wake clip")
		check(near(ent.object.yaw, math.atan2(-(10 - 10), 18 - 10), 1e-9), "L turned to him")
		-- a hit through its wake is stone
		ent.object:punch(walker, 1, {}, nil)
		eq(ent.resolved_armor, C.armor(100, L.stone), "L a hit through its wake: a quarter")
		ent.clip_log = {}
		drive(ent, L.wake - 0.05)
		eq(ent.temp.grug_nf.phase, "wake", "L 1.45 s on: still its warning, on its plinth")
		check(near(ent.object.pos.x, 10, 1e-9) and near(ent.object.pos.z, 10, 1e-9), "L it has not moved")
		eq(ent.clip, "stand", "L the stand loop after its wake clip")
		drive(ent, 0.1)
		eq(ent.temp.grug_nf.phase, "leap", "L then it leaps")
		eq(ent.skin, "grug_mobs_nether_gargoyle.png", "L its slit dark again")
		drive(ent, 0.2)
		check(ent.object.pos.y > FEET + 0.5, "L along its arc")
		drive(ent, L.leap)
		eq(ent.temp.grug_nf.phase, "land", "L it lands")
		check(near(ent.object.pos.x, 10, 1e-9) and (near(ent.object.pos.z, 16, 1e-9) or near(ent.object.pos.z, 17, 1e-9))
			and near(ent.object.pos.y, FEET, 1e-9),
			("L one body length behind him (1.5: the nearest standing cell, z %.1f)"):format(ent.object.pos.z))
		ent.object:punch(walker, 1, {}, nil)
		eq(ent.resolved_armor, C.armor(100, L.nape), "L its nape through its landing: 1.5 from any side")
		drive(ent, L.land + 0.05)
		eq(ent.temp.grug_nf.phase, nil, "L then it fights")
		eq(ent.attack, walker, "L the walker its target")
		ent.object:punch(walker, 1, {}, nil)
		eq(ent.resolved_armor, 100, "L a whole hit while it fights")
		-- no held pose over its wake, leap and landing
		local anims = registered[GAR].animation
		local worst = 0
		for i, c in ipairs(ent.clip_log) do
			if anims[c.clip .. "_loop"] == false and ent.clip_log[i + 1] then
				local len = (anims[c.clip .. "_end"] - anims[c.clip .. "_start"]) / 20
				worst = math.max(worst, (ent.clip_log[i + 1].us - c.us) / 1e6 - len)
			end
		end
		check(worst <= 0.101, ("L no held pose (longest %.2f s)"):format(worst))
		-- without a target, home and back to stone
		ent.attack, ent.state = nil, "stand"
		ent.object.pos = {x = 18, y = FEET, z = 10}
		local ev0 = #evades
		drive(ent, 0.1)
		check(#evades > ev0, "L no target, far from its perch: the evade run home")
		ent.object.pos = {x = 13, y = FEET, z = 10}
		drive(ent, 0.1)
		check(ent.object.vel.x < 0 and ent.clip == "walk", "L within 5 of its perch it walks the rest itself")
		ent.object.pos = {x = 10.2, y = FEET, z = 10}
		drive(ent, L.settle + 0.1)
		eq(ent.temp.grug_nf.phase, "petrify", "L idle at home it petrifies")
		eq(ent.clip, "petrify", "L the petrify clip")
		local deaths = NP.stats.deaths
		drive(ent, L.petrify + 0.05)
		check(ent.object.removed, "L the creature is gone")
		check(pl.stone and pl.stone:get_pos() ~= nil and near(pl.stone.pos.x, 10, 1e-9), "L its stone back at its perch")
		eq(NP.stats.deaths, deaths, "L no death, no coin, no time")
	end
	-- a hit wakes it and lands at a quarter
	local stone2 = pl.stone:get_luaentity()
	local hitter = player_of("hitter", {x = 12, y = FEET, z = 10}, 3000)
	pl.stone:punch(hitter, 1, {}, nil)
	ent = live_of(pl)
	check(ent and ent.temp.grug_nf.phase == "wake" and ent.temp.grug_nf.target == hitter, "L a hit wakes it for its attacker")
	eq(ent and ent.resolved_armor, C.armor(100, L.stone), "L and lands on it at a quarter")
	check(stone2 and pl.stone == nil, "L the stone gave way")
	-- a stun in its warning: no leap, it fights where it stands
	ent._grug_stun_left = 1
	drive(ent, 0.1)
	eq(ent.temp.grug_nf.phase, nil, "L a stun ends its warning without a leap")
	check(near(ent.object.pos.x, 10, 1e-9), "L where it stood")
	eq(ent.attack, hitter, "L and fights")
	ent.object.removed = true
	pl.live = {}
	-- the hall stays calm, and a peaceful player wakes nothing
	NP.visit(walker)
	local st3 = pl.stone:get_luaentity()
	local guest = player_of("guest", {x = 10, y = FEET, z = 13}, 3000)
	SP.on_step(st3, 0.3)
	mobs.has_priv = function(name) return name == "guest" end
	guest.pos = {x = 10, y = FEET, z = 18}
	SP.on_step(st3, 0.3)
	mobs.has_priv = function() return false end
	eq(#pl.live, 0, "L a peaceful player's pass wakes nothing")
	-- (Fix round 1, review Low 8) nor an invisible one's
	guest.pos = {x = 10, y = FEET, z = 13}
	st3._noted = {}
	local invisible = mobs.is_invisible
	mobs.is_invisible = function(_, _, name) return name == "guest" end
	SP.on_step(st3, 0.3)
	guest.pos = {x = 10, y = FEET, z = 18}
	SP.on_step(st3, 0.3)
	mobs.is_invisible = invisible
	eq(#pl.live, 0, "L an invisible player's pass wakes nothing")
	-- (review seams) the perched stone under area damage, a damage-over-time effect and
	-- targeting: none of them reaches it; they all ask for a mob of ours (`_cmi_is_mob`:
	-- grug_abilities kits.lua mob_of, grug_core combat.lua is_mob and combat_ray.lua; the
	-- target frame and the ability targeting `_grug_level`), and its armour is immortal
	check(not st3._cmi_is_mob and st3._grug_level == nil and st3.health_max == nil and
		pl.stone.armor.immortal == 1, "L the stone is no mob: no area, no damage over time, no target")
	-- no standing cell behind him: no leap (review Low 4)
	local islander = player_of("islander", {x = 160, y = FEET, z = 40}, 3000)
	NP.wake_latch(pl, islander)
	local lent = live_of(pl)
	check(lent and lent.temp.grug_nf.phase == "wake", "L woken for a player on an island")
	drive(lent, L.wake + 0.1)
	check(lent.temp.grug_nf.phase == nil and near(lent.object.pos.x, 10, 1e-9) and near(lent.object.pos.z, 10, 1e-9),
		"L no standing cell behind him: no leap, it comes down where it stands")
	eq(lent.attack, islander, "L and fights")
	lent.object.removed = true
	pl.live = {}
	islander.pos = nil
	hitter.pos, walker.pos, guest.pos = nil, nil, nil
end

-- ---- B. the Bankbreaker --------------------------------------------------------------------

-- The carrier `name` rides now (a draw's or a throw's), or nil.
local function ridden(name)
	local p = player_by_name(name)
	local parent = p and p.parent
	if parent and parent.ent and parent.ent.name == CAR and not parent.removed then return parent end
end
-- Lets `name` off his carrier at once (the tests' own step).
local function unride(name)
	local c = ridden(name)
	if c then c.removed = true end
	local p = player_by_name(name)
	if p then p.parent = nil end
end

-- Drives `ent` until its phase is `phase` (at most `max` seconds); the seconds it took.
local function until_phase(ent, phase, max, each)
	local t = 0
	while t < (max or 30) do
		ent:do_custom(0.05)
		if each then each() end
		advance(0.05)
		t = t + 0.05
		local st = ent.temp.grug_nf
		if st and st.phase == phase then return t end
	end
	return nil
end

do
	local pl = place_of("brute", 5)
	local victim = player_of("victim", {x = 46, y = FEET, z = 10}, 5000)
	NP.visit(victim)
	local ent = live_of(pl)
	check(ent ~= nil and ent.name == DEM, "B a Bankbreaker at its place")
	ent.damage = 64
	ent:do_attack(victim)
	ent.clip_log = {}
	local p0 = #particles_played
	drive(ent, D.fight - 0.1)
	eq(ent.temp.grug_nf.phase, "fight", "B ordinary blows first (" .. D.fight .. " s)")
	check(until_phase(ent, "charge_warn", 0.3), "B then the charge's warning")
	check(ent.temp.grug_telegraph, "B !! in his tag")
	check(count_effect("nether_groove", p0) >= 2 * 8, "B the lane marked on the floor along both edges (" ..
		count_effect("nether_groove", p0) .. ")")
	eq(#ent.temp.grug_nf.lane, 9, "B a lane through his target 6 nodes off and 3 past him, on flat ground")
	local cs = false
	local tw = until_phase(ent, "charge", 3, function() cs = cs or ent.clip == "charge_wind" end)
	check(tw and tw >= D.charge_warn - 0.06 and tw <= D.charge_warn + 0.06,
		("B he charges after his warning (%.2f s)"):format(tw or -1))
	check(cs, "B the charge_start clip at the warning's end")
	eq(ent.clip, "charge", "B the charge loop")
	local hp0 = victim.hp
	drive(ent, 0.6)
	check(ent.object.pos.x > 41, "B down his lane toward his target")
	eq(#(victim.still or {}), 1, "B the victim in his lane is hit")
	local c = ridden("victim")
	check(victim.hp < hp0 and c and near(c.ent._to.x, victim.pos.x + D.charge_throw, 1e-9) and
		near(c.ent._to.z, victim.pos.z, 1e-9), "B and thrown 2 nodes on down the lane (a carrier)")
	unride("victim")
	local tr = until_phase(ent, "recover", 2)
	check(tr ~= nil, "B his recovery at the lane's end")
	eq(#victim.still, 1, "B once a charge")
	check(near(ent.object.pos.x, 40 + D.charge_from + 9 - 1, 1e-6), "B at the lane's end")
	eq(ent.clip, "land", "B the land clip")
	ent.object:punch(victim, 1, {}, nil)
	eq(ent.resolved_armor, C.armor(100, D.raised), "B his recovery: 1.5 from any side")
	check(until_phase(ent, "fight", 1), "B blows again")
	ent.object:punch(victim, 1, {}, nil)
	eq(ent.resolved_armor, 100, "B a whole hit outside it")
	-- the gust: the victim in front, a bystander behind his raised wrist
	local bp = ent.object.pos
	victim.pos = {x = bp.x + 3, y = FEET, z = bp.z}
	local behind = player_of("behind", {x = bp.x - 1.5, y = FEET, z = bp.z + 1}, 5000)
	p0 = #particles_played
	check(until_phase(ent, "gust_warn", D.fight + 0.2), "B the gust's warning")
	check(count_effect("nether_groove", p0) >= 4 * 4, "B the strip's outline on the floor (" ..
		count_effect("nether_groove", p0) .. ")")
	local fx, fz = ent.temp.grug_nf.fx, ent.temp.grug_nf.fz
	check(near(fx, 1, 1e-9) and near(fz, 0, 1e-9), "B turned to his target where it stood")
	local tg = until_phase(ent, "gust", 3)
	check(tg and tg >= D.gust_warn - 0.06 and tg <= D.gust_warn + 0.06, ("B the gust after its warning (%.2f s)"):format(tg or -1))
	check(ridden("victim") == nil, "B nobody thrown before its frame 127")
	drive(ent, D.gust_at + 0.05)
	c = ridden("victim")
	check(c ~= nil, "B the victim in the strip rides a carrier")
	if c then
		local _, lat_to = C.lane_frame(bp, fx, fz, c.ent._to)
		local _, lat_at = C.lane_frame(bp, fx, fz, victim.pos)
		check(near(lat_at - lat_to, D.gust_throw, 1e-9), "B thrown 4 nodes sideways, to his left")
		-- the carrier goes there by itself and lets him go there
		local t = 0
		while not c.removed and t < 2 do
			c.pos = {x = c.pos.x + c.vel.x * 0.05, y = c.pos.y, z = c.pos.z + c.vel.z * 0.05}
			entities[CAR].on_step(c.ent, 0.05)
			advance(0.05)
			t = t + 0.05
		end
		check(c.removed and victim.parent == nil, ("B let go after %.2f s"):format(t))
		local _, lat_end = C.lane_frame(bp, fx, fz, victim.pos)
		check(math.abs(lat_at - lat_end - D.gust_throw) <= D.throw_arrive + 1e-9,
			("B 4 nodes to his left (%.2f)"):format(lat_at - lat_end))
		victim.pos = {x = bp.x + 3, y = FEET, z = bp.z}
	end
	check(ridden("behind") == nil, "B the one behind his raised wrist untouched")
	-- with Stone Ward: half
	statuses.victim = {[C.STONE_WARD] = {}}
	check(until_phase(ent, "gust_warn", 30), "B his next gust")
	local st = ent.temp.grug_nf
	unride("victim") -- (his charge on the way threw him too)
	victim.pos = {x = ent.object.pos.x + st.fx * 3, y = FEET, z = ent.object.pos.z + st.fz * 3}
	local wp
	until_phase(ent, "recover", 3, function()
		local cc = ridden("victim")
		if cc and not wp then
			local _, l0 = C.lane_frame(ent.object.pos, st.fx, st.fz, victim.pos)
			local _, l1 = C.lane_frame(ent.object.pos, st.fx, st.fz, cc.ent._to)
			wp = l0 - l1
		end
	end)
	check(wp and near(wp, D.gust_ward, 1e-9), "B under Stone Ward the gust throws half as far")
	unride("victim")
	statuses.victim = nil
	-- without a target his moves stop
	ent.attack, ent.state = nil, "stand"
	drive(ent, 20)
	check(ent.temp.grug_nf.phase == nil, "B no target, no move")
	-- a stun in a warning cancels it
	ent:do_attack(victim)
	victim.pos = {x = ent.object.pos.x + 3, y = FEET, z = ent.object.pos.z}
	check(until_phase(ent, "charge_warn", D.fight + 0.2), "B a warning")
	ent._grug_stun_left = 1
	advance(1)
	drive(ent, 0.05)
	check(ent.temp.grug_nf.phase ~= "charge" and ent.temp.grug_nf.phase ~= "charge_warn", "B a stun cancels it: no charge (" ..
		tostring(ent.temp.grug_nf.phase) .. ")")
	check(not ent.temp.grug_telegraph, "B and its !!")
	-- (Fix round 1) the gust at every kind of edge, its sight, a drawn player; the charge
	-- under Stone Ward. A gust forced: his cycle at the end of the blows before it.
	behind.pos = nil
	local function gust_at(bpos, vpos)
		unride("victim")
		ent._grug_stun_left = nil
		ent.object.pos = {x = bpos.x, y = FEET, z = bpos.z}
		victim.pos = {x = vpos.x, y = FEET, z = vpos.z}
		ent:do_attack(victim)
		ent.temp.grug_nf = {i = 5, phase = "fight", left = 0.01, t = 0}
		check(until_phase(ent, "gust", 3), "B a gust")
		drive(ent, D.gust_at + 0.05)
		return ridden("victim")
	end
	local c1 = gust_at({x = 121, z = 20}, {x = 121, z = 17})
	check(c1 and c1.ent._to.x < 124.5 - 0.3 and c1.ent._to.x > 121.5,
		("B a gust toward a lava channel ends on its bank, the body whole (x %.1f)"):format(c1 and c1.ent._to.x or -1))
	local c2 = gust_at({x = 97, z = 38}, {x = 97, z = 35})
	check(c2 and c2.ent._to.x < 99.5 - 0.3,
		("B toward a drop (a gallery's or a bridge's edge) it ends before the edge (x %.1f)"):format(c2 and c2.ent._to.x or -1))
	local c3 = gust_at({x = 124, z = 20}, {x = 124, z = 17})
	check(c3 == nil, "B a player at the very edge is not thrown at all")
	between = "rock"
	local c4 = gust_at({x = 60, z = 20}, {x = 60, z = 17})
	between = nil
	check(c4 == nil, "B rock or a rib between them: the gust does not reach him")
	-- a player a Stillvoice draws (riding her carrier) is not thrown too
	unride("victim")
	local held = core.add_entity({x = 60, y = FEET, z = 17}, CAR)
	held.ent._rider = "victim"
	ent.object.pos = {x = 60, y = FEET, z = 20}
	victim.pos = {x = 60, y = FEET, z = 17}
	victim.parent = held
	ent:do_attack(victim)
	ent.temp.grug_nf = {i = 5, phase = "fight", left = 0.01, t = 0}
	until_phase(ent, "gust", 3)
	drive(ent, D.gust_at + 0.05)
	check(ridden("victim") == held, "B a gust on a drawn player: he stays on her carrier")
	victim.parent = nil
	held.removed = true
	-- the charge's throw under Stone Ward: half
	statuses.victim = {[C.STONE_WARD] = {}}
	ent.object.pos = {x = 40, y = FEET, z = 50}
	victim.pos = {x = 46, y = FEET, z = 50}
	ent:do_attack(victim)
	ent.temp.grug_nf = {i = 1, phase = "fight", left = 0.01, t = 0}
	check(until_phase(ent, "charge", 3), "B a charge")
	local cw
	until_phase(ent, "recover", 2, function() cw = cw or ridden("victim") end)
	check(cw and near(cw.ent._to.x - 46, D.charge_ward, 1e-9),
		("B under Stone Ward his charge throws 1 node (%.1f)"):format(cw and cw.ent._to.x - 46 or -1))
	statuses.victim = nil
	unride("victim")
	ent.object.removed = true
	pl.live = {}
	behind.pos, victim.pos = nil, nil
end

-- ---- V. the Stillvoice -----------------------------------------------------------------------

local function carriers()
	local out = {}
	for _, o in ipairs(objects) do if o.ent and o.ent.name == CAR and not o.removed then out[#out + 1] = o end end
	return out
end
-- the carrier moves by its velocity each step (the engine's physics)
local function physics(dt)
	for _, o in ipairs(carriers()) do
		o.pos = {x = o.pos.x + o.vel.x * dt, y = o.pos.y, z = o.pos.z + o.vel.z * dt}
		local e = o.ent
		entities[CAR].on_step(e, dt)
	end
end
do
	local pl = place_of("voice", 5)
	local victim = player_of("drawn", {x = 106, y = FEET, z = 10}, 5000)
	NP.visit(victim)
	local ent = live_of(pl)
	check(ent ~= nil and ent.name == SCR, "V a Stillvoice at her place")
	ent.damage = 64
	ent.hp_max, ent.health = 1000, 800
	ent:do_attack(victim)
	local lines0 = #warning_lines
	drive(ent, S.rest - 0.1)
	eq(ent.temp.grug_nf.phase, nil, "V ordinary blows first")
	local p0 = #particles_played
	drive(ent, 0.15)
	eq(ent.temp.grug_nf.phase, "warn", "V then her warning")
	check(ent.temp.grug_telegraph, "V !! in her tag")
	eq(#warning_lines, lines0 + 1, "V a warning line")
	eq(warning_lines[#warning_lines].text, "The Stillvoice reaches for drawn.", "V naming him")
	drive(ent, 1)
	check(count_effect("nether_palm", p0) >= 2, "V her palm pales")
	eq(#carriers(), 0, "V nobody drawn through her warning")
	drive(ent, S.warn - 1 + 0.05)
	eq(ent.temp.grug_nf.phase, "draw", "V then she draws")
	local cs = carriers()
	eq(#cs, 1, "V a carrier")
	check(cs[1] and victim:get_attach() == cs[1], "V the player rides it")
	eq(ent.clip, "draw", "V the draw clip")
	local t = 0
	while ent.temp.grug_nf.phase == "draw" and t < 3 do
		ent:do_custom(0.05); physics(0.05); advance(0.05); t = t + 0.05
	end
	check(t < S.hold + 0.1, ("V the draw ends within its time (%.2f s)"):format(t))
	eq(ent.temp.grug_nf.reason, "arrived", "V he arrived")
	check(victim:get_attach() == nil and #carriers() == 0, "V let go, the carrier gone")
	check(near(victim.pos.x, 103, 0.35), ("V drawn 3 nodes toward her (at %.2f)"):format(victim.pos.x))
	eq(ent.clip, "release", "V her release")
	local still0 = #(victim.still or {})
	drive(ent, S.release + S.drain_at + 0.05)
	eq(ent.temp.grug_nf.phase, "drain", "V her drain")
	eq(#victim.still, still0 + 1, "V the pulse hits him")
	eq(ent.health, 800 + 128, "V and heals her by as much")
	drive(ent, S.drain)
	eq(ent.temp.grug_nf.phase, nil, "V then her rest")
	-- a companion's hit breaks her draw: no drain
	local friend = player_of("friend", {x = 99, y = FEET, z = 12}, 5000)
	victim.pos = {x = 106, y = FEET, z = 10}
	drive(ent, S.rest + S.warn + 0.1)
	eq(ent.temp.grug_nf.phase, "draw", "V a second draw")
	ent.object:punch(friend, 1, {}, nil)
	ent:do_custom(0.05)
	eq(ent.temp.grug_nf.reason, "broken", "V a companion's hit breaks it")
	check(victim:get_attach() == nil, "V let go at once")
	still0 = #victim.still
	drive(ent, S.release + 0.1)
	eq(ent.temp.grug_nf.phase, nil, "V no drain after a broken draw")
	eq(#victim.still, still0, "V nothing drained")
	-- his own hit does not break it
	victim.pos = {x = 106, y = FEET, z = 10}
	drive(ent, S.rest + S.warn + 0.1)
	ent.object:punch(victim, 1, {}, nil)
	ent:do_custom(0.05)
	eq(ent.temp.grug_nf.phase, "draw", "V the drawn player's own hit does not break it")
	-- her sight line breaks it
	between = "rock"
	ent:do_custom(0.05)
	between = nil
	eq(ent.temp.grug_nf.reason, "sight", "V her sight line broken: released")
	check(victim:get_attach() == nil, "V let go")
	drive(ent, S.release + 0.1)
	-- out of her sight when the warning ends: no draw
	victim.pos = {x = 106, y = FEET, z = 10}
	drive(ent, S.rest + 0.1)
	eq(ent.temp.grug_nf.phase, "warn", "V a warning")
	between = "rock"
	drive(ent, S.warn)
	between = nil
	check(ent.temp.grug_nf.reason == "sight" and #carriers() == 0, "V behind a buttress at its end: nobody drawn")
	drive(ent, S.release + 0.1)
	-- the Hall of Voices' boon: a Stillvoice's first draw breaks at once (this one drew
	-- him before; a new one has not)
	ent.object.removed = true
	pl.live = {}
	NP.visit(victim)
	ent = live_of(pl)
	ent.damage = 64
	ent:do_attack(victim)
	statuses.drawn = {[C.VOICE_WARD] = {}}
	local f0 = #flashes
	drive(ent, S.rest + S.warn + 0.1)
	eq(ent.temp.grug_nf.reason, "ward", "V under the hall's boon her first draw breaks at once")
	check(#carriers() == 0 and #flashes == f0 + 1, "V nobody drawn, a flash line says so")
	victim.pos = {x = 106, y = FEET, z = 10}
	drive(ent, S.release + 0.1 + S.rest + S.warn + 0.1)
	eq(ent.temp.grug_nf.phase, "draw", "V her second draw holds")
	ent:do_custom(0.05)
	statuses.drawn = nil
	-- a drawn player who dies is let go
	for _, fn in ipairs(hooks.die or {}) do fn(victim) end
	check(victim:get_attach() == nil, "V a drawn player who dies is let go")
	ent:do_custom(0.05)
	check(ent.temp.grug_nf.phase == "release", "V and her draw ends")
	drive(ent, S.release + 0.1)
	-- the draw never crosses the lava channel: a player across it is drawn to its bank only
	victim.pos = {x = 128.5, y = FEET, z = 10}
	victim.parent = nil
	ent.object.pos = {x = 122, y = FEET, z = 10}
	drive(ent, S.rest + S.warn + 0.1)
	local c = carriers()[1]
	local to = ent.temp.grug_nf.to
	check(to and to.x >= 127 - 1e-9, ("V a draw stops at the channel's bank (ends at x %.1f)"):format(to and to.x or -1))
	ent:do_custom(0.05)
	-- a rider is not drawn
	drive(ent, 3)
	victim.parent = {}
	victim.pos = {x = 106, y = FEET, z = 10}
	ent.object.pos = {x = 100, y = FEET, z = 10}
	drive(ent, S.rest + S.warn + 0.2)
	check(ent.temp.grug_nf.phase == nil, "V a player riding (a boat) is not reached for")
	victim.parent = nil
	-- one at her side gets her blows; she reaches for one who keeps off instead
	victim.pos = {x = 101.5, y = FEET, z = 10}
	drive(ent, 0.5)
	check(ent.temp.grug_nf.phase == nil, "V a target at her side is not reached for")
	local back = player_of("back", {x = 107, y = FEET, z = 12}, 3000)
	drive(ent, 0.1)
	check(ent.temp.grug_nf.phase == "warn" and ent.temp.grug_nf.target == back,
		"V she reaches for the one keeping off")
	drive(ent, S.warn + 0.1)
	eq(ent.temp.grug_nf.phase, "draw", "V and draws him")
	between = "rock"
	ent:do_custom(0.05)
	between = nil
	drive(ent, S.release + 0.1)
	back.pos = nil
	ent.object.removed = true
	pl.live = {}
	friend.pos, victim.pos = nil, nil
	-- a carrier whose rider is gone goes; one held past the longest draw lets him go
	local o = core.add_entity({x = 0, y = FEET, z = 0}, CAR)
	o.ent._rider = "nobody"
	entities[CAR].on_step(o.ent, 0.05)
	check(o.removed, "V a carrier without its rider goes")
	local r = player_of("rider", {x = 0, y = FEET, z = 0}, 3000)
	o = core.add_entity({x = 0, y = FEET, z = 0}, CAR)
	o.ent._rider = "rider"
	r:set_attach(o)
	entities[CAR].on_step(o.ent, S.hold + 1.1)
	check(o.removed and r:get_attach() == nil, "V the carrier lets him go after the longest draw")
	check(o.acc and o.acc.y < 0, "V and it falls")
	r.pos = nil
	check(entities[CAR].initial_properties.static_save == false,
		"V a carrier is never saved: an unload or a restart leaves none (the rider is not attached after a rejoin)")

	-- (Fix round 1, review High 2 and Low 3, the brief's seams) every exit of a draw: the
	-- player let go at once where the carrier stands, his movement his again
	NP.visit(victim)
	local function fresh()
		for _, ob in ipairs(pl.live) do ob.removed = true end
		pl.live = {}
		victim.pos = {x = 106, y = FEET, z = 10}
		victim.parent = nil
		NP.visit(victim)
		local e = live_of(pl)
		e.damage = 64
		e.object.pos = {x = 100, y = FEET, z = 10}
		e:do_attack(victim)
		e.temp.grug_nf = {rest = 0, drawn = {}}
		return e
	end
	local function drawing(e)
		local t = 0
		while e.temp.grug_nf.phase ~= "draw" and t < 3 do
			e:do_custom(0.05); physics(0.05); advance(0.05); t = t + 0.05
		end
		-- a few steps of the pull
		for _ = 1, 3 do e:do_custom(0.05); physics(0.05); advance(0.05) end
		return e.temp.grug_nf.phase == "draw" and ridden("drawn")
	end
	-- the carrier alone (her step stopped), a few steps: no drift
	local function carrier_only(c)
		local at
		for _ = 1, 10 do
			if c.removed then break end
			physics(0.05); advance(0.05)
		end
		at = {x = victim.pos.x, z = victim.pos.z}
		for _ = 1, 10 do physics(0.05); advance(0.05) end
		return c.removed and victim.parent == nil and near(victim.pos.x, at.x, 1e-9)
	end
	local exits = {
		{"her death (a companion's killing blow)", function(e) e.health = 0 end},
		{"her stun", function(e) e._grug_stun_left = 2 end},
		{"her reset (the evade)", function(e) e.temp.grug_evading = {started = 0} end},
		{"her removal (an unload)", function(e) e.object.removed = true end},
	}
	for _, x in ipairs(exits) do
		local e = fresh()
		local c = drawing(e)
		if check(c ~= nil, "V a draw for: " .. x[1]) then
			local cx = c.pos.x
			x[2](e)
			check(carrier_only(c), "V " .. x[1] .. ": the carrier lets him go at once, no drift")
			check(math.abs(victim.pos.x - cx) < 0.5, ("V set down where the carrier stood (%.2f from it)"):format(
				math.abs(victim.pos.x - cx)))
		end
		e._grug_stun_left = nil
	end
	-- logout, death, a teleport and a blink (grug_core.cancel_dash, the seam travel, Return
	-- Home, the Nether's portal and blink call before their set_pos)
	local pexits = {
		{"his logout", function() fire("leave", victim) end},
		{"his death", function() fire("die", victim) end},
		{"a teleport or a blink", function() grug_core.cancel_dash(victim) end},
	}
	for _, x in ipairs(pexits) do
		local e = fresh()
		local c = drawing(e)
		if check(c ~= nil, "V a draw for: " .. x[1]) then
			x[2]()
			check(c.removed and victim.parent == nil, "V " .. x[1] .. ": let go at once")
			e:do_custom(0.05)
			check(e.temp.grug_nf.phase == "release" and not e.temp.grug_nf.drain, "V and her draw ends without a drain")
		end
	end
	-- a second Stillvoice does not reach for a drawn player
	do
		local e = fresh()
		check(drawing(e), "V a draw")
		local second = core.add_entity({x = 104, y = FEET, z = 14}, SCR):get_luaentity()
		second.temp.grug_nether_place = pl
		second:do_attack(victim)
		second.temp.grug_nf = {rest = 0, drawn = {}}
		second:do_custom(0.05)
		check(second.temp.grug_nf.phase == nil, "V a second Stillvoice does not reach for him while he is drawn")
		second.object.removed = true
		unride("drawn")
	end
	-- the drain: no heal on a dodge or a whole soak; nothing out of her sight at the pulse
	do
		local e = fresh()
		e.hp_max, e.health = 2000, 1500
		local set_hp = victim.set_hp
		victim.set_hp = function() end -- every hit dodged or soaked
		local t, pulsed = 0, false
		while (e.temp.grug_nf.phase ~= nil or t < 1) and t < 6 do
			e:do_custom(0.05); physics(0.05); advance(0.05); t = t + 0.05
			pulsed = pulsed or e.temp.grug_nf.pulsed == true
		end
		victim.set_hp = set_hp
		check(pulsed, "V her drain pulsed")
		eq(e.health, 1500, "V a dodged or soaked drain heals her nothing")
		e = fresh()
		e.hp_max, e.health = 2000, 1500
		local still0 = #(victim.still or {})
		t = 0
		while e.temp.grug_nf.phase ~= "drain" and t < 6 do
			e:do_custom(0.05); physics(0.05); advance(0.05); t = t + 0.05
		end
		eq(e.temp.grug_nf.phase, "drain", "V her drain begins")
		between = "rock"
		drive(e, S.drain)
		between = nil
		check(#(victim.still or {}) == still0 and e.health == 1500, "V out of her sight at the pulse: no drain")
	end
	for _, ob in ipairs(pl.live) do ob.removed = true end
	pl.live = {}
	unride("drawn")
	victim.pos = nil
end

-- ---- T. a torch on the line hides nobody; rock does (r91-sight) ------------------------------
-- (the families ask the cast's one sight test, grug_mobs.nether_sees; a torch on the line
-- stopped core.line_of_sight, which they asked before)

do
	between = "torch"
	-- a wake by passing, and the leap's landing in sight
	local lp = place_of("latch", 5)
	for _, ob in ipairs(lp.live) do ob.removed = true end
	lp.live = {}
	local tw = player_of("torchwalker", {x = 30, y = FEET, z = 10}, 3000)
	NP.visit(tw)
	local stone = lp.stone and lp.stone:get_luaentity()
	check(stone ~= nil, "T the stone at its perch")
	tw.pos = {x = 10, y = FEET, z = 13}
	entities[STN].on_step(stone, 0.3)
	tw.pos, tw.look = {x = 10, y = FEET, z = 18}, 0
	entities[STN].on_step(stone, 0.3)
	local le = live_of(lp)
	check(le and le.temp.grug_nf.phase == "wake", "T a torch on the line: a pass still wakes it")
	if le then
		drive(le, L.wake + 0.1)
		eq(le.temp.grug_nf.phase, "leap", "T and it leaps: a torch does not hide its landing")
		le.object.removed = true
	end
	lp.live = {}
	tw.pos = nil
	-- the gust
	local bpl = place_of("brute", 5)
	for _, ob in ipairs(bpl.live) do ob.removed = true end
	bpl.live = {}
	local gv = player_of("gustvictim", {x = 60, y = FEET, z = 57}, 5000)
	NP.visit(gv)
	local be = live_of(bpl)
	be.damage = 64
	be.object.pos = {x = 60, y = FEET, z = 60}
	be:do_attack(gv)
	be.temp.grug_nf = {i = 5, phase = "fight", left = 0.01, t = 0}
	check(until_phase(be, "gust", 3), "T a gust")
	drive(be, D.gust_at + 0.05)
	check(ridden("gustvictim") ~= nil, "T a torch on the line: the gust still throws him")
	unride("gustvictim")
	between = "rock"
	be:do_attack(gv)
	be.temp.grug_nf = {i = 5, phase = "fight", left = 0.01, t = 0}
	until_phase(be, "gust", 3)
	drive(be, D.gust_at + 0.05)
	check(ridden("gustvictim") == nil, "T rock on the line (a rib): the gust does not reach him")
	between = "torch"
	be.object.removed = true
	bpl.live = {}
	gv.pos = nil
	-- the draw's warning, its hold and the drain
	local vpl = place_of("voice", 5)
	for _, ob in ipairs(vpl.live) do ob.removed = true end
	vpl.live = {}
	local dv = player_of("drawnt", {x = 106, y = FEET, z = 10}, 5000)
	NP.visit(dv)
	local ve = live_of(vpl)
	ve.damage = 64
	ve.hp_max, ve.health = 2000, 1500
	ve.object.pos = {x = 100, y = FEET, z = 10}
	ve:do_attack(dv)
	ve.temp.grug_nf = {rest = 0, drawn = {}}
	local t, drew = 0, false
	while ve.temp.grug_nf.phase ~= "drain" and t < 5 do
		ve:do_custom(0.05); physics(0.05); advance(0.05); t = t + 0.05
		drew = drew or ve.temp.grug_nf.phase == "draw"
	end
	check(drew, "T a torch on the line: her warning ends in a draw")
	eq(ve.temp.grug_nf.reason, "arrived", "T and the draw holds to its end")
	local hits = #(dv.still or {})
	drive(ve, S.drain)
	check(#(dv.still or {}) == hits + 1 and ve.health > 1500, "T and her drain takes him")
	-- rock still breaks a draw's hold
	ve.temp.grug_nf = {rest = 0, drawn = {}}
	dv.pos = {x = 106, y = FEET, z = 10}
	t = 0
	while ve.temp.grug_nf.phase ~= "draw" and t < 3 do
		ve:do_custom(0.05); physics(0.05); advance(0.05); t = t + 0.05
	end
	between = "rock"
	ve:do_custom(0.05)
	eq(ve.temp.grug_nf.reason, "sight", "T rock on the line: the drawn player is let go")
	check(dv.parent == nil, "T off her carrier")
	between = nil
	ve.object.removed = true
	vpl.live = {}
	dv.pos = nil
end

-- ---- R. their return -------------------------------------------------------------------------

do
	local pl = place_of("brute", 5)
	local p = player_of("ret", {x = 46, y = FEET, z = 10}, 3000)
	NP.visit(p)
	local ent = live_of(pl)
	local dues0 = NP.stats.deaths
	grug_mobs.settle_mob_death(ent)
	ent.object.removed = true
	eq(NP.stats.deaths, dues0 + 1, "R a Bankbreaker's death is counted")
	NP.visit(p)
	eq(#pl.live, 0, "R his place stays empty")
	now_s = now_s + D.respawn + 1
	NP.visit(p)
	eq(#pl.live, 1, "R back after " .. D.respawn .. " s")
	pl.live[1].removed = true
	local lp = place_of("latch", 5)
	NP.visit(p)
	lp.stone:punch(p, 1, {}, nil)
	ent = live_of(lp)
	grug_mobs.settle_mob_death(ent)
	ent.object.removed = true
	NP.visit(p)
	check(lp.stone == nil or lp.stone:get_pos() == nil, "R a dead Latchstone's perch stays empty")
	now_s = now_s + L.respawn + 1
	NP.visit(p)
	check(lp.stone and lp.stone:get_pos() ~= nil, "R its stone back after " .. L.respawn .. " s")
	eq(registered[GAR].drops[1].name, C.COIN, "R one branded coin each")
	check(registered[DEM].drops[1].name == C.COIN and registered[SCR].drops[1].name == C.COIN and
		registered[GAR].drops[1].max == 1, "R the coin")
	for _, name in ipairs({GAR, DEM, SCR}) do
		eq(registered[name]._grug_fixed_level, C.LEVEL, "R " .. name .. " at level 65")
		eq(registered[name]._grug_tier, "normal", "R " .. name .. " normal")
		eq(registered[name]._grug_voice, false, "R " .. name .. " silent")
		check(entities[name]._grug_target_veto ~= nil, "R " .. name .. " carries the reach's veto")
	end
	p.pos = nil
end

-- ---- E. the effects ------------------------------------------------------------------------

do
	local ids = {}
	for id in pairs(registry) do ids[#ids + 1] = id end
	table.sort(ids)
	eq(table.concat(ids, ","),
		"nether_brood_pool,nether_egg,nether_fuse,nether_groove,nether_lintel,nether_mask,nether_palm,nether_reach_mark,nether_sac_ripe,nether_seam,nether_shadow,nether_weight",
		-- (Round 91 MINIBOSS: nether_mobs.lua loads the mini-bosses too, their six effects with them)
		"E one new effect (her palm); the moves' marks are the grooves' motes")
	-- the most a move shows at once: a lane of 10 nodes on both edges (two motes a node)
	-- and the strip's outline
	check(2 * 2 * (D.charge_len - 1) <= 64 and 2 * 2 * (2 * (D.strip_to - D.strip_from) + 4 * D.strip_half + 4) <= 128,
		"E a move's marks in the dozens of motes")
end

-- ---- G. over generated layouts: where the families stand, the counts per floor --------------

local GEN = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local N = dofile(GEN .. "/layout.lua")
local R = dofile(GEN .. "/raster.lua")(Z)
local Wk = dofile(GEN .. "/walk.lua")(R)
local P_ = dofile(GEN .. "/proofs.lua")(R, Wk)
local function accept(LL)
	local rp = P_.run(LL, R.compile(LL, N.shape_box), N.site_index(LL))
	if #rp.failures > 0 then return false, rp.failures[1] end
	return true
end
local function interface(layout, record)
	local c = R.compile(layout, N.shape_box)
	local by = N.site_index(layout)
	local floors = {}
	local M = {ready = true, level = 1, record = record, layout = layout, placements = layout.placements}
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
local function params()
	return N.params({level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)})
end
local KINDS = {"boss", "lurk", "pack", "latch", "brute", "voice"}
local total_before, total_after = {}, {}
-- (Round 91 PLACES: a place of interest's own worms, a Worm Nest's, come on top of the layout's)
local poi_worms = 0
for _, seed in ipairs({"12345", "1", "987654321"}) do
	local record = 0
	local Lt, why = N.build(params(), N.seed_text(seed, record, 1), accept)
	if check(Lt ~= nil, "G layout seed " .. seed .. " " .. tostring(why)) then
		local M = interface(Lt, record)
		local tag = " (" .. seed .. ")"
		local function members(list)
			local per = {}
			for _, pl in ipairs(list) do
				local s = M.site(pl.site)
				local k = s and s.k or 0
				per[k] = per[k] or {}
				per[k][pl.kind] = (per[k][pl.kind] or 0) + (pl.size or 1)
			end
			return per
		end
		local before = members(C.places(Lt.placements))
		local list, held = C.places(Lt.placements, record, M.site)
		NP.gallery_places(M, list, held)
		local after = members(list)
		for _, po in ipairs(Lt.placements.pois or {}) do
			poi_worms = poi_worms + #((po.creatures or {}).lurks or {})
		end
		local zone = Lt.calm.zone
		local worms = {}
		for _, pl in ipairs(list) do
			if pl.kind == "lurk" then worms[#worms + 1] = pl.pos end
		end
		local ok_cells, ok_calm, ok_types, ok_worm = true, true, true, true
		for _, pl in ipairs(list) do
			if pl.kind == "latch" or pl.kind == "brute" or pl.kind == "voice" then
				local f = M.walk_at(pl.pos)
				local y = f and C.grid_feet(f, pl.pos.x, pl.pos.z)
				if y ~= pl.pos.y then
					ok_cells = false
					print("  off a walking cell: " .. pl.id)
				end
				if C.calm_dist(zone, pl.pos.x, pl.pos.y, pl.pos.z) < C.LATCHSTONE.forget + 1 then
					ok_calm = false
					print("  too near the hall: " .. pl.id)
				end
				local t = M.site(pl.site).type
				-- (a place of interest's own family stands where its place puts it, Round 91
				-- PLACES: the Bone Bridge's Latchstones and Bankbreaker on its railed deck)
				local own = tostring(pl.id):sub(1, 4) == "poi:"
				if not own and ((pl.kind == "brute" and (t == "chasm" or t == "sulphur_grotto")) or
						(pl.kind == "voice" and (t == "poison_lake" or t == "sulphur_grotto")) or
						(pl.kind == "latch" and t ~= "statue_gallery")) then
					ok_types = false
				end
				if pl.kind == "latch" then
					for _, w in ipairs(worms) do
						if math.abs(w.x - pl.pos.x) <= 2 and math.abs(w.z - pl.pos.z) <= 2 and math.abs(w.y - pl.pos.y) <= 3 then
							ok_worm = false
						end
					end
				end
			end
		end
		check(ok_cells, "G every family's spot is a walking cell" .. tag)
		check(ok_calm, "G none within 17 of the hall's calm zone" .. tag)
		check(ok_types, "G each family in its caverns only" .. tag)
		check(ok_worm, "G no perch beside a worm" .. tag)
		print("G per floor, members before -> after" .. tag .. ":")
		for k = 1, #Lt.floors do
			local b, a = before[k] or {}, after[k] or {}
			local row = {}
			for _, kind in ipairs(KINDS) do
				row[#row + 1] = ("%s %d->%d"):format(kind, b[kind] or 0, a[kind] or 0)
				total_before[kind] = (total_before[kind] or 0) + (b[kind] or 0)
				total_after[kind] = (total_after[kind] or 0) + (a[kind] or 0)
			end
			print(("  floor %d: %s"):format(k, table.concat(row, ", ")))
		end
	end
end
do
	local row = {}
	for _, kind in ipairs(KINDS) do
		row[#row + 1] = ("%s %d->%d"):format(kind, total_before[kind] or 0, total_after[kind] or 0)
	end
	print("G three layouts, members before -> after: " .. table.concat(row, ", "))
	check((total_after.latch or 0) > 0 and (total_after.brute or 0) > 0 and (total_after.voice or 0) > 0,
		"G every family stands somewhere")
	check((total_after.pack or 0) > (total_after.brute or 0) + (total_after.voice or 0),
		"G the Wicklings stay the worms' most common company")
	eq(total_after.lurk, total_before.lurk + poi_worms, "G every worm stays (and the Worm Nests' own, " ..
		poi_worms .. ", come on top)")
end

os.time = real_time
if failures > 0 then
	error(("R91 CAST PORTABLE FAIL failures=%d checks=%d"):format(failures, checks), 0)
end
print(("R91 CAST PORTABLE PASS checks=%d"):format(checks))
