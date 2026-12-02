-- Round 91 lane MINIBOSS fixture (LuaJIT, plain 5.1): the Lintel Wardens, the Widow of
-- Echoes, the Plumb Collector and the Worm Nest's brood sacs. Loads the REAL grug_mobs
-- nether_cast.lua, nether_mobs.lua (with nether_families.lua and nether_minibosses.lua),
-- nether_places.lua and boss_kit.lua, grug_core's nether.lua, homing.lua and reset files,
-- the REAL gas, grug_nether's place_boons.lua condition (P.silenced) and GEN's REAL
-- generator for generated layouts, on the small fake engine of tools/r91_cast (copied,
-- with the kit's seams below: mobs_redo's on_deactivate, the reset the kit wraps).
--   A  the definitions: the handover's frames and boxes (the elite's 1.4 divided out),
--      elite, level 65, no drop of their own, no tint; every phase lasts its clip; the sac
--   C  the pure rules: the held place by family, the pair's spots, the seam's band, the
--      factors, the masks' sides, the weight over its mark, the lift, the shadow, the
--      sacs' clock and vents, the rewards' keys
--   P  the places of a synthetic layout: each held place holds its mini-boss beside its own
--      creatures, the held nest the Cradleback and its sacs
--   W  the Lintel Wardens on the REAL kit: the seam's warning, its hits (in the band, a
--      third player in it, none outside), the soft and covered throats, the break, the
--      turn, rock between them, one fallen mid-seam (it ends at once, the survivor alone),
--      the reward when the second falls, the survivor's reset brings the fallen back, an
--      unload brings both back
--   V  the Widow of Echoes: the draw, the echo from the mask on his side (a pillar between
--      the mask and him breaks it, not one between her and him), a companion's hit on her
--      lit face, the fold, one carrier at a time, her death mid-echo, the Voice Ward, the
--      speaking stone silent while she lives
--   B  the Plumb Collector on the REAL kit: the gust (thrown on a carrier, half under Stone
--      Ward), the weight (the farthest player marked, the shadow, his rise, the drop's hit
--      in the shadow only, the haul's factor, the landing), the target gone mid-mark, a
--      reset mid-mark, no stand cell no drop, 4 s between the two
--   S  the sacs: their clock with nobody near, the arrival, the warning, the ripening into
--      a buried worm at the nearest free vent, the cap, the burst coin, a risen worm never
--      back, the forget; a nest the Cradleback holds
--   X  fix round 1: the nest's cap counts the worms that come back; a refilled pair's seam
--      clock starts afresh
--   R  the reward: ten coins each, each family's item once per character and record, the
--      relocate clears every key; the coin flow of a nest against a worm field (printed)
--   G  over three generated layouts: the mini-bosses a layout before and after, by family
--      and floor, every spot a walking cell, the Plumb Collector's lift on the real islets
-- Usage: luajit tools/r91_miniboss/portable_test.lua <repo> (R91_MB_QUICK=1: without G)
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
	function o:remove()
		if self.removed then return end
		self.removed = true
		if self.ent and self.ent.on_deactivate then self.ent:on_deactivate(true) end
	end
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
local settled_log = {}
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
		proto.set_velocity = function(self) self.object.vel = {x = 0, y = self.object.vel.y or 0, z = 0} end
		-- (mobs_redo's shared callback, which the kit wraps: mob_class.on_deactivate)
		proto.on_deactivate = function(self, removal) mobs.mob_class.on_deactivate(self, removal) end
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
	-- (as aggro.lua's: the reset first, which the kit wraps, then the way home)
	reset_home = function(self)
		grug_mobs.leash_reset(self)
		resets[#resets + 1] = self; self.attack = nil; self.state = "stand"
		if self.hp_max then self.health = self.hp_max end
	end,
	leash_reset = function() end,

	evade_home = function(self) evades[#evades + 1] = self end,
	place_on_ground = function(object, pos) object:set_pos(pos) end,
	add_entity_unsaved = function(pos, name) return core.add_entity(pos, name) end,
	boss_attempt_reset = function() end,
	boss_settle = function(id, self, race, credit_as)
		ledger_calls[#ledger_calls + 1] = {id = id, credit_as = credit_as}
	end,
	register_on_boss_kill = function(fn) boss_kill_callbacks[#boss_kill_callbacks + 1] = fn end,
	-- (the shared boundary's guards as each death reached it: Round 91 NEST, a sac and a
	-- risen worm pay nothing, init.lua's loot and experience guards set before it runs)
	settle_mob_death = function(self)
		settled_log[#settled_log + 1] = {self = self, loot = self.temp and self.temp.grug_kill_loot_settled == true,
			xp = self.temp and self.temp.grug_xp_settled == true}
		return true
	end,
}
mobs = {has_priv = function() return false end, mob_class = {on_deactivate = function() end}}
function mobs:is_invisible() return false end
-- The REAL boss kit (the Wardens' and the Plumb Collector's), before the mini-bosses load.
dofile(repo .. "/mods/ENTITIES/grug_mobs/boss_kit.lua")
-- (each start's nether_places.lua wraps the death boundary: a new start wraps the kit's)
local kit_settle = grug_mobs.settle_mob_death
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

local WD, WI, PC, SC = C.WARDENS, C.WIDOW, C.PLUMB, C.SAC
local D, S, W, B = C.BANKBREAKER, C.STILLVOICE, C.SUTUREMAW, C.CRADLEBACK
local CAR = "grug_mobs:nether_draw_carrier"
local PALE, EMBER = "grug_mobs:nether_gargoyle_boss_pale", "grug_mobs:nether_gargoyle_boss_ember"
local WIDOW, PLUMB, SAC = "grug_mobs:nether_succubus_boss", "grug_mobs:nether_demon_boss", "grug_mobs:nether_sac"

-- core.after's queue runs on the fake clock (the worms' rise).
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
local function advance(seconds)
	clock_us = clock_us + math.floor(seconds * 1e6 + 0.5)
	now_s = 1000000 + math.floor((clock_us - 5000000) / 1e6)
	run_afters()
end

-- What stops a line of sight: rock columns (every height), set by the tests; the engine's
-- raycast walked in tenth-node steps.
local rocks = {}
core.raycast = function(a, b)
	local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
	local n = math.max(1, math.ceil(math.sqrt(dx * dx + dy * dy + dz * dz) / 0.1))
	local i, done = 0, false
	return function()
		if done then return nil end
		while i < n do
			i = i + 1
			local t = i / n
			local x, y, z = a.x + dx * t, a.y + dy * t, a.z + dz * t
			local cx, cz = math.floor(x + 0.5), math.floor(z + 0.5)
			if rocks[cx .. "," .. cz] then
				done = true
				local p = {x = cx, y = math.floor(y + 0.5), z = cz}
				return {type = "node", under = p, above = p, intersection_point = {x = x, y = y, z = z}}
			end
		end
		done = true
		return nil
	end
end
-- and roofs: rock from a row up (the Plumb Collector's rows of air over his spot)
local roofs = {}
core.get_node_or_nil = function(p)
	local key = p.x .. "," .. p.z
	if rocks[key] or (roofs[key] and p.y >= roofs[key]) then return {name = "fixture:rock"} end
	return {name = "air"}
end

-- ---- the synthetic arena: a flat floor, its walk grid, a layout's read interface ------------

local Y = -6000            -- the feet row of the floor
local FEET = Y - 0.5       -- a body's position standing on it
local function make_floor(x0, z0, sx, sz, h_of, clear_of)
	local hs, ms, cs = {}, {}, {}
	for z = z0, z0 + sz - 1 do
		for x = x0, x0 + sx - 1 do
			local h = h_of(x, z)
			hs[#hs + 1] = string.char(h and h + 10 or 255)
			ms[#ms + 1] = string.char(255)
			cs[#cs + 1] = string.char(h and (clear_of and clear_of(x, z) or 5) or 0)
		end
	end
	return {x0 = x0, z0 = z0, sx = sx, sz = sz, base_y = Y - 10,
		grid = table.concat(hs) .. table.concat(ms) .. table.concat(cs)}
end
-- A void beside the Bone Bridge's islet at x 101..111, z 25..33 with one island cell (104,
-- 28) within his room's reach of his home (no standing cell for the Plumb Collector within
-- his weight's reach of it); the islet's region with twelve rows of air (his whole lift).
local F = make_floor(-20, -20, 220, 140, function(x, z)
	if x >= 101 and x <= 111 and z >= 25 and z <= 33 then
		if x == 104 and z == 28 then return 0 end
		return nil
	end
	return 0
end, function(x, z)
	if x >= 88 and x <= 111 and z >= 8 and z <= 32 then return 12 end
	return 5
end)

local SITES = {
	{id = 11, type = "statue_gallery", x = 20, y = Y, z = 20, k = 1},
	{id = 12, type = "plain", x = 60, y = Y, z = 20, k = 1},
	{id = 13, type = "gallery", x = 100, y = Y, z = 20, k = 2},
	{id = 14, type = "worm_field", x = 20, y = Y, z = 90, k = 2},
	{id = 15, type = "worm_field", x = 90, y = Y, z = 90, k = 3},
	{id = 16, type = "worm_field", x = 170, y = Y, z = 90, k = 3},
}
local BY = {}
for _, s in ipairs(SITES) do BY[s.id] = s end
local function at(x, z) return {x = x, y = Y, z = z} end
local POIS = {
	{id = "poi_11", kind = "cathedral", site = 11, pos = at(20, 20), boss = "lintel_wardens",
		spots = {boss = {x = 20, y = Y, z = 20, size = 8, rows = 5, facing = {x = -1, z = 0},
			x1 = 16, x2 = 23, z1 = 16, z2 = 23}},
		creatures = {families = {{family = "latchstone", pos = at(6, 20), facing = {x = 1, z = 0}}}}},
	{id = "poi_12", kind = "voices", site = 12, pos = at(60, 20), boss = "widow_of_echoes",
		spots = {boss = {x = 60, y = Y, z = 20, size = 7, rows = 4, facing = {x = 0, z = 1}}},
		creatures = {families = {{family = "stillvoice", pos = at(50, 8)}}}},
	{id = "poi_13", kind = "bone_bridge", site = 13, pos = at(100, 20), boss = "plumb_collector",
		spots = {boss = {x = 100, y = Y, z = 20, size = 9, rows = 5, facing = {x = 1, z = 0}},
			islet = {x = 100, y = Y, z = 20, r = 6}},
		creatures = {families = {{family = "latchstone", pos = at(90, 34), facing = {x = 0, z = -1}}}}},
	{id = "poi_14", kind = "nest", site = 14, pos = at(20, 90), boss = "cradleback",
		spots = {boss = {x = 20, y = Y, z = 90, size = 9, rows = 4, facing = {x = 0, z = 1}},
			sacs = {at(26, 96), at(14, 84), at(26, 84)},
			vents = {at(30, 90), at(10, 90), at(20, 100), at(20, 80), at(28, 98)}},
		creatures = {lurks = {{pos = at(30, 90)}, {pos = at(10, 90)}}, packs = {}, families = {}}},
	{id = "poi_15", kind = "nest", site = 15, pos = at(90, 90),
		spots = {sacs = {at(92, 90), at(88, 90), at(90, 92), at(90, 87)},
			vents = {at(96, 90), at(84, 90), at(90, 96), at(90, 84), at(95, 95), at(85, 85), at(95, 85)}},
		creatures = {lurks = {{pos = at(96, 90)}, {pos = at(84, 90)}}, packs = {}, families = {}}},
}
local PLACEMENTS = {bosses = {{id = "b1", site = 16, pos = at(170, 90)}}, packs = {}, gas = {}, lurks = {},
	pois = POIS}
local HALL_BOX = {min = {x = 1000, y = Y - 3, z = 1000}, max = {x = 1030, y = Y + 10, z = 1030}}
local function arena()
	return {ready = true, level = 1, record = 0, placements = PLACEMENTS,
		layout = {sites = SITES, shapes = {},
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
	-- (each start registers its own reward callback: the last start's only)
	for k in pairs(boss_kill_callbacks) do boss_kill_callbacks[k] = nil end
	grug_mobs.settle_mob_death = kit_settle
	dofile(repo .. "/mods/ENTITIES/grug_mobs/nether_mobs.lua")
	dofile(repo .. "/mods/ENTITIES/grug_mobs/nether_places.lua")
	grug_mapgen = {nether = arena()}
	Z.set_hall(HALL_BOX)
	fire("mods_loaded")
	-- (the reset files' own start checks wait in core.after: not this fixture's)
	for k in pairs(afters) do afters[k] = nil end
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
local function last_effect(id)
	for i = #particles_played, 1, -1 do if particles_played[i].id == id then return particles_played[i].frame end end
end
local function alive_of(pl)
	local out = {}
	for _, o in ipairs(pl.live) do
		local e = o:get_luaentity()
		if e and (e.health or 0) > 0 and e.state ~= "die" then out[#out + 1] = e end
	end
	return out
end
local function hits_on(player) return #(player.still or {}) end
local function carriers()
	local out = {}
	for _, o in ipairs(objects) do
		if o.ent and o.ent.name == CAR and not o.removed then out[#out + 1] = o end
	end
	return out
end
-- A mob's death through the shared boundary (its kit's end first, then the places' count).
local function kill(ent)
	ent.health = 0
	ent.state = "die"
	grug_mobs.settle_mob_death(ent)
end
local function lines_with(text, from)
	local n = 0
	for i = (from or 0) + 1, #warning_lines do
		if warning_lines[i].text:find(text, 1, true) then n = n + 1 end
	end
	return n
end
-- Removes every creature of the fixture (an unload).
local function unload_all()
	for _, o in ipairs(objects) do if o.ent and not o.removed and not o.is_player then o:remove() end end
end

-- ---- A. the definitions ---------------------------------------------------------------------

local mb_text = read("mods/ENTITIES/grug_mobs/nether_minibosses.lua")
do
	-- the handover's frames (tools/r91_model/HANDOVER.md)
	local function frames_in(block, clip)
		return tonumber(block:match(clip .. "_start = (%d+)")), tonumber(block:match(clip .. "_end = (%d+)"))
	end
	local wblock = mb_text:match("local function warden_def.-do_custom")
	local vblock = mb_text:match('description = "Widow of Echoes".-do_custom')
	local pblock = mb_text:match('description = "Plumb Collector".-do_custom')
	local want = {
		{wblock, {stand = {0, 40}, walk = {41, 57}, punch = {58, 69}, die = {70, 87}, seam_send = {133, 151},
			seam_receive = {152, 170}, seam_break = {171, 183}}, "the Wardens"},
		{vblock, {stand = {0, 40}, walk = {41, 73}, punch = {74, 83}, die = {84, 104}, draw = {105, 110},
			draw_hold = {111, 135}, release = {136, 147}, drain = {148, 161}, echo_r = {162, 180},
			echo_l = {181, 199}, fold = {200, 220}}, "the Widow"},
		{pblock, {stand = {0, 40}, walk = {41, 65}, punch = {66, 78}, die = {79, 98}}, "the Plumb Collector"},
	}
	for _, w in ipairs(want) do
		for clip, f in pairs(w[2]) do
			local a, b = frames_in(w[1] or "", clip)
			eq(a and (a .. "-" .. b), f[1] .. "-" .. f[2], "A " .. w[3] .. " " .. clip .. " frames")
		end
	end
	-- the kit's clips (the Plumb Collector's weight and gust, the Wardens' seam)
	for name, f in pairs({GUST = {123, 138}, MARK = {155, 175}, DROP = {176, 184}, HAUL = {185, 207},
			LAND = {139, 154}}) do
		check(mb_text:find(("clip(%d, %d"):format(f[1], f[2]), 1, true) ~= nil, "A the Plumb Collector's " .. name ..
			" clip " .. f[1] .. "-" .. f[2])
	end
	check(mb_text:find("clip(133, 151, true), clip(152, 170, true), clip(171, 183)", 1, true) ~= nil,
		"A the seam's three clips")
	-- every phase lasts its clip (plus a step at most)
	local function lasts(len, phase, label)
		check(phase >= len - 1e-9 and phase <= len + 0.051, ("A %s: %.2f s for a clip of %.2f s"):format(label, phase, len))
	end
	lasts((183 - 171) / 20, WD.seam_break, "the seam's break")
	lasts((220 - 200) / 20, WI.fold, "the Widow's fold")
	lasts((147 - 136) / 20, WI.release, "her release")
	lasts((161 - 148) / 20, WI.drain, "her drain")
	lasts((184 - 176) / 20, PC.drop, "the weight's drop")
	lasts((207 - 185) / 20, PC.haul, "its haul")
	lasts((154 - 139) / 20, PC.land, "his landing")
	check(math.abs(PC.drop_at - (181 - 176) / 20) < 1e-9, "A the weight lands at the drop's frame 181")
	check(math.abs(WI.drain_at - (152 - 148) / 20) < 1e-9, "A her drain's pulse at its frame 152")
	-- the warnings
	check(WD.warn >= 2 and WI.warn >= 1.5 and WI.echo_warn >= 2 and PC.mark >= 2 and SC.warn >= 5,
		"A every warning: the seam 2 s, the draw 1.5 s, the echo 2 s, the weight 2 s, a ripe sac 6 s")
	-- the bodies: the handover's final boxes divided by the elite's 1.4, elite, level 65
	local function box_eq(b, want_box, label)
		local ok = b ~= nil
		for i = 1, 6 do ok = ok and near(b[i] * 1.4, want_box[i], 1e-9) end
		check(ok, "A " .. label)
	end
	box_eq(registered[PALE].collisionbox, {-0.6, 0, -0.55, 0.6, 2.25, 0.55}, "the Warden's collision at 1.4")
	box_eq(registered[EMBER].selectionbox, {-1.08, 0, -0.7, 1.08, 2.8, 1}, "the ember Warden's selection at 1.4")
	box_eq(registered[WIDOW].collisionbox, {-0.475, 0, -0.42, 0.475, 2.42, 0.42}, "the Widow's collision at 1.4")
	box_eq(registered[WIDOW].selectionbox, {-1.23, 0, -0.51, 1.23, 2.85, 0.53}, "the Widow's selection at 1.4")
	box_eq(registered[PLUMB].collisionbox, {-1, 0, -0.825, 1, 3.05, 0.825}, "the Plumb Collector's collision at 1.4")
	box_eq(registered[PLUMB].selectionbox, {-1.67, 0, -0.86, 1.67, 3.5, 0.87}, "his selection at 1.4")
	for _, name in ipairs({PALE, EMBER, WIDOW, PLUMB}) do
		local d = registered[name]
		check(d._grug_tier == "elite" and d._grug_fixed_level == C.LEVEL and #d.drops == 0 and
			d._grug_unsaved and d._grug_voice == false and near(d.visual_size.x * 1.4, 1, 1e-9),
			"A " .. name .. ": elite, level 65, unsaved, silent, no drop of its own, its final size 1")
		check(entities[name]._grug_no_tint and entities[name]._grug_nm_reach_dy == 12 and
			entities[name]._grug_target_veto ~= nil, "A " .. name .. ": no tint, 12 rows of reach, the target veto")
	end
	eq(registered[PALE].mesh, "grug_mobs_nether_gargoyle_boss_pale.b3d", "A the pale Warden's mesh")
	eq(registered[EMBER].mesh, "grug_mobs_nether_gargoyle_boss_ember.b3d", "A the ember Warden's mesh")
	eq(registered[WIDOW].mesh, "grug_mobs_nether_succubus_boss.b3d", "A the Widow's mesh")
	eq(registered[PLUMB].mesh, "grug_mobs_nether_demon_boss.b3d", "A the Plumb Collector's mesh")
	check(grug_mobs.boss_kits[PALE] and grug_mobs.boss_kits[EMBER] and grug_mobs.boss_kits[PLUMB] and
		not grug_mobs.boss_kits[WIDOW], "A the Wardens and the Plumb Collector on the boss kit, the Widow on the Stillvoice's machine")
	eq(grug_mobs.boss_kits[PLUMB].gap, PC.gap, "A his drop and gust 4 s apart at least (the kit's gap)")
	-- the sac: never attacks or moves, a third of the Wickling's health, no drop (Round 91 NEST,
	-- the user: "a danger, not a reward"; it was one coin)
	local sd = registered[SAC]
	check(sd.passive and sd.attack_players == false and sd.walk_velocity == 0 and sd.run_velocity == 0 and
		sd.jump == false and near(sd._grug_hp_scale * 3, C.WICKLING.hp_scale, 1e-9) and sd._grug_tier == "normal",
		"A the sac: passive, never moves, a third of a Wickling's health")
	check(#sd.drops == 0 and sd._grug_no_coin_bag == true and sd._grug_xp_reward == 0,
		"A no drop, no coin bag, no experience (Round 91 NEST; was one branded coin)")
	-- (Round 91 WIRE: the art lane's brood sac, accepted by the user; was the Bog Ooze's cube, tinted)
	check(sd.mesh == "grug_mobs_nether_sac.b3d" and sd.textures[1][1] == "grug_mobs_nether_sac.png",
		"A the art's brood sac, its own skin")
	-- the effects within the particle rules (the fake registry asserts them at load)
	for _, id in ipairs({"nether_seam", "nether_lintel", "nether_mask", "nether_shadow", "nether_weight",
			"nether_sac_ripe"}) do
		check(registry[id] ~= nil, "A the effect " .. id)
	end
end

-- ---- C. the pure rules ----------------------------------------------------------------------

do
	-- the held place by family
	local function poi(boss, extra)
		local p = {id = "poi_7", site = 7, kind = "cathedral", boss = boss,
			spots = {boss = {x = 10, y = 2, z = 30, size = 8, rows = 5, facing = {x = -1, z = 0}}}}
		for k, v in pairs(extra or {}) do p[k] = v end
		return p
	end
	for fam, kind in pairs({lintel_wardens = "wardens", widow_of_echoes = "widow", plumb_collector = "plumb",
			cradleback = "boss"}) do
		local h = C.held_place(poi(fam))
		check(h and h.kind == kind and h.id == "poi:poi_7:" .. kind and h.pos.x == 10 and h.pos.z == 30 and
			h.size == (kind == "wardens" and 2 or 1) and near(h.yaw, C.yaw_of(-1, 0), 1e-9),
			"C " .. fam .. " holds its place as kind " .. kind)
	end
	check(C.held_place(poi("dragon")) == nil and C.held_place(poi(nil)) == nil and
		C.held_place({boss = "widow_of_echoes", spots = {}}) == nil, "C no mini-boss for another family or no room")
	-- the pair across the aisle
	local a, b = C.pair_spots({x = 0, y = 5, z = 0}, {x = -1, z = 0}, 3)
	check(a.x == 0 and b.x == 0 and math.abs(a.z - b.z) == 6 and a.y == 5, "C the pair 3 to either side across the aisle")
	-- the seam's band
	local s0, s1 = {x = 0, y = 0, z = 0}, {x = 0, y = 0, z = 6}
	check(C.on_seam(s0, s1, {x = 0, y = 0, z = 3}) and C.on_seam(s0, s1, {x = 0.85, y = 0, z = 3}) and
		not C.on_seam(s0, s1, {x = 1, y = 0, z = 3}), "C the band: 0.9 to either side of the line")
	check(not C.on_seam(s0, s1, {x = 0, y = 0, z = 6.5}) and not C.on_seam(s0, s1, {x = 0, y = 0, z = -0.5}),
		"C not past either Warden")
	check(not C.on_seam(s0, s1, {x = 0, y = 3, z = 3}) and C.on_seam(s0, s1, {x = 0, y = 2, z = 3}) and
		not C.on_seam(s0, s1, {x = 0, y = -1.5, z = 3}), "C feet under the seam's height only")
	eq(C.warden_factor("send"), WD.soft, "C the sender's soft throat")
	eq(C.warden_factor("receive"), WD.covered, "C the receiver's covered keystone")
	eq(C.warden_factor(nil), 1, "C else a whole hit")
	eq(C.widow_factor("fold"), WI.raised, "C the Widow's fold")
	eq(C.widow_factor("echo"), 1, "C not her echo")
	eq(C.plumb_factor("haul"), PC.raised, "C the Plumb Collector's haul")
	eq(C.plumb_factor("drop"), 1, "C not the drop")
	-- the masks' sides (local +X is (cos yaw, sin yaw))
	eq(C.echo_side(0, {x = 0, y = 0, z = 0}, {x = 5, y = 0, z = 1}), "r", "C a player at her local +X: the right mask")
	eq(C.echo_side(0, {x = 0, y = 0, z = 0}, {x = -5, y = 0, z = 1}), "l", "C at her -X: the left")
	local eye = C.at_offset({x = 0, y = 0, z = 0}, 0, WI.masks.r)
	check(near(eye.x, 1.26, 1e-9) and near(eye.z, -0.56, 1e-9) and near(eye.y, 1.83, 1e-9), "C the right mask's eye")
	-- the weight over its mark, for any facing
	for k = 0, 7 do
		local yaw = k * math.pi / 4 + 0.3
		local mark = {x = 3, y = 7, z = -2}
		local st = C.plumb_stand(mark, yaw)
		local tip = C.at_offset(st, yaw, {x = PC.weight.x, y = 0, z = PC.weight.z})
		check(near(tip.x, 3, 1e-9) and near(tip.z, -2, 1e-9), ("C the weight's tip over the mark (yaw %.2f)"):format(yaw))
	end
	eq(C.plumb_lift(7), PC.lift, "C the model's whole drop under seven rows of air")
	check(near(C.plumb_lift(5), 5 - PC.body - 0.2, 1e-9), "C less under five rows")
	eq(C.plumb_lift(3), 0, "C none where his body barely fits")
	eq(C.plumb_lift(nil), 0, "C none without the walk data")
	check(C.in_shadow({x = 0, y = 0, z = 0}, {x = 1.4, y = 0, z = 0.3}) and
		not C.in_shadow({x = 0, y = 0, z = 0}, {x = 1.6, y = 0, z = 0}) and
		not C.in_shadow({x = 0, y = 0, z = 0}, {x = 0, y = 3, z = 0}), "C the shadow: 1.5 round the mark, its rows")
	-- the sacs' clock
	local seen = {}
	for site = 1, 200 do
		for i = 1, 6 do
			local r = C.sac_ripen(site, 3, i)
			seen.lo = math.min(seen.lo or 99, r)
			seen.hi = math.max(seen.hi or 0, r)
		end
	end
	-- (Round 91 WIRE, the user's word: faster while players are near, 20 to 30 s; was 45 to 75)
	check(seen.lo >= 20 and seen.hi <= 30 and seen.hi - seen.lo >= 8,
		("C a sac ripens in 20 to 30 s (%d..%d)"):format(seen.lo, seen.hi))
	eq(C.sac_ripen(9, 2, 1), C.sac_ripen(9, 2, 1), "C the same on every start")
	local nest = {}
	eq(C.ripe_at(nest, {ripen = 50}, 10), nil, "C no arrival, no clock")
	C.nest_seen(nest, 100)
	eq(C.ripe_at(nest, {ripen = 50}, 101), 150, "C from the arrival")
	eq(C.ripe_at(nest, {ripen = 50, filled = 101.5}, 102), 151.5, "C or from its own filling, if later")
	C.nest_seen(nest, 104)
	eq(nest.arrival, 100, "C a player still there keeps the clock")
	eq(C.ripe_at(nest, {ripen = 50}, 110), nil, "C nobody for 5 s: the clock stops")
	C.nest_seen(nest, 112)
	eq(nest.arrival, 112, "C the next arrival starts it again")
	local vents = {{x = 0, y = 0, z = 0}, {x = 5, y = 0, z = 0}, {x = 9, y = 0, z = 0}}
	local v = C.free_vent(vents, {x = 6, y = 0, z = 0}, {{pos = {x = 5, y = 0, z = 0}}})
	check(v and v.x == 9, "C the nearest vent no worm stands on")
	eq(C.free_vent(vents, {x = 0, y = 0, z = 0}, {{pos = vents[1]}, {pos = vents[2]}, {pos = vents[3]}}), nil,
		"C none when every vent is taken")
	-- the rewards' keys
	local keys = {}
	for id, r in pairs(C.REWARDS) do
		check(r.coins == 10 and r.ilvl == B.loot_ilvl and r.gold == B.loot_gold, "C " .. id .. ": ten coins, the boss-drop band")
		keys[r.key] = (keys[r.key] or 0) + 1
	end
	local n = 0
	for _, c in pairs(keys) do n = n + 1; check(c == 1, "C one key a family") end
	eq(n, 4, "C four item keys (the Cradleback's kept)")
	eq(C.REWARDS[C.CREDIT_ID].key, "grug_mobs:nether_brood_loot", "C the Cradleback's key as it was")
	for _, kind in ipairs({"wardens", "widow", "plumb"}) do
		eq(C.respawn_of(kind), 1800, "C " .. kind .. " back after 30 minutes")
	end
	-- (Round 91 WIRE, the user's word: a killed sac back after 5 minutes, was 30)
	eq(C.respawn_of("sac"), 300, "C sac back after 5 minutes")
	-- the relocate clears every key
	local relocate
	C.install_reset({clear = function() end, register_on_relocate = function(fn) relocate = fn end},
		new_store({}))
	local pm = new_store({})
	for _, k in ipairs(C.LOOT_KEYS) do pm:set_string(k, "4") end
	relocate({get_meta = function() return pm end})
	local left = 0
	for _, k in ipairs(C.LOOT_KEYS) do if pm:get_string(k) ~= "" then left = left + 1 end end
	eq(left, 0, "C a character catching up loses every item record")
end

-- ---- P. the places of the synthetic layout --------------------------------------------------

do
	local wp, vp, pp, cp = place_of("wardens", 11), place_of("widow", 12), place_of("plumb", 13), place_of("boss", 14)
	check(wp and wp.size == 2 and wp.id == "poi:poi_11:wardens", "P the cathedral holds the Lintel Wardens (a pair)")
	check(vp and vp.size == 1, "P the Hall of Voices holds the Widow")
	check(pp and pp.size == 1, "P the Bone Bridge holds the Plumb Collector")
	check(cp and cp.id == "poi:poi_14:boss", "P the held Worm Nest holds a Cradleback")
	check(place_of("boss", 16) ~= nil, "P the ordinary site keeps its Cradleback")
	check(place_of("latch", 11) and place_of("voice", 12) and place_of("latch", 13), "P each place keeps its own creatures")
	local sacs14, sacs15, lurks14 = 0, 0, 0
	for _, pl in ipairs(NP.places()) do
		if pl.kind == "sac" and pl.site == 14 then sacs14 = sacs14 + 1 end
		if pl.kind == "sac" and pl.site == 15 then sacs15 = sacs15 + 1 end
		if pl.kind == "lurk" and pl.site == 14 then lurks14 = lurks14 + 1 end
	end
	eq(sacs14, 3, "P the held nest's three sacs")
	eq(sacs15, 4, "P the ordinary nest's four sacs")
	eq(lurks14, 2, "P and its worms at their vents (the Cradleback's nest keeps them)")
	check(wp.cells[1].z == 17 and wp.cells[2].z == 23 and wp.cells[1].x == 20, "P the pair across the aisle")
end

-- ---- W. the Lintel Wardens -------------------------------------------------------------------

local wardens_ok = true
do
	local wp = place_of("wardens", 11)
	local alice = player_of("alice", {x = 20, y = FEET, z = 20}, 100000)
	NP.visit(alice)
	local both = alive_of(wp)
	eq(#both, 2, "W the pair at its place")
	local pale, ember
	for _, e in ipairs(both) do if e.name == PALE then pale = e else ember = e end end
	check(pale and ember and pale._lw_index == 1 and ember._lw_index == 2, "W the pale one and the ember one")
	check(pale and near(pale.object.yaw, math.atan2(0, 6), 1e-9), "W facing each other across the aisle")
	pale.damage, ember.damage = 64, 64
	pale.hp_max, ember.hp_max = 20000, 20000
	pale.health, ember.health = 20000, 20000
	local bob = player_of("bob", {x = 23, y = FEET, z = 20}, 100000)
	local carol = player_of("carol", {x = 20.3, y = FEET, z = 21.5}, 100000)
	pale:do_attack(alice)
	ember:do_attack(bob)
	local function step_pair(seconds, each)
		local t = 0
		while t < seconds - 1e-9 do
			for _, e in ipairs({pale, ember}) do
				if not e.object.removed and e.state ~= "die" then e:do_custom(0.05) end
			end
			if each then each() end
			advance(0.05)
			t = t + 0.05
		end
	end
	local function seam_at()
		local t = 0
		while t < 20 do
			step_pair(0.05)
			t = t + 0.05
			if wp.pair.seam then return t end
		end
	end
	local p0, l0 = #particles_played, #warning_lines
	local t1 = seam_at()
	check(t1 and t1 >= WD.first - 0.1 and t1 <= WD.first + 1.1, ("W the first seam after %.1f s of fight"):format(t1 or -1))
	local seam = wp.pair.seam
	check(seam and seam.sender == pale.object and seam.receiver == ember.object, "W the pale one sends it first")
	check(pale.temp.grug_telegraph, "W !! in the sender's tag")
	eq(pale.object.anim and pale.object.anim.range.x, 133, "W the sender's seam_send clip")
	eq(ember.object.anim and ember.object.anim.range.x, 152, "W the receiver's seam_receive clip")
	eq(lines_with(WD.line, l0), 1, "W the warning line")
	check(count_effect("nether_groove", p0) >= 2 * 6, "W its band marked on the floor along both edges (" ..
		count_effect("nether_groove", p0) .. ")")
	eq(count_effect("nether_seam", p0), 1, "W the seam from arch to arch")
	-- the soft and the covered throat through it
	pale.object:punch(alice, 1, {}, nil)
	eq(pale.resolved_armor, C.armor(100, WD.soft), "W the sender's throat is soft (1.5)")
	ember.object:punch(alice, 1, {}, nil)
	eq(ember.resolved_armor, C.armor(100, WD.covered), "W the receiver's keystone covered (0.5)")
	local e0 = {x = ember.object.pos.x, z = ember.object.pos.z}
	step_pair(WD.warn - 0.1)
	eq(hits_on(alice) + hits_on(carol), 0, "W no hit through the warning")
	check(near(ember.object.pos.x, e0.x, 1e-9) and near(ember.object.pos.z, e0.z, 1e-9), "W the receiver holds still")
	-- hard: every tick on every player in its band
	step_pair(0.15)
	check(seam.hard, "W the lintel hardens after its warning")
	eq(hits_on(alice), 1, "W a player in the band hit at once")
	eq(hits_on(carol), 1, "W a third player in the line too (a body does not stop it)")
	eq(hits_on(bob), 0, "W none outside the band")
	step_pair(WD.hard)
	local n = hits_on(alice)
	check(n >= WD.hard / WD.tick and n <= WD.hard / WD.tick + 1, ("W a hit every half second for 3 s (%d)"):format(n))
	check(alice.still[1].amount == 64 and alice.still[1].object == pale.object, "W the sender's hit (no push)")
	check(seam.broke, "W then it breaks")
	eq(pale.object.anim.range.x, 171, "W the seam_break clip")
	step_pair(WD.seam_break + 0.1)
	check(wp.pair.seam == nil and not pale.temp.grug_telegraph, "W over: both fight on")
	pale.object:punch(alice, 1, {}, nil)
	eq(pale.resolved_armor, 100, "W a whole hit outside the seam")
	-- the next seam: the other one sends
	local t2 = seam_at()
	check(t2 and wp.pair.seam.sender == ember.object, ("W the next seam the ember one sends (%.1f s later)"):format(t2 or -1))
	step_pair(WD.warn + WD.hard + WD.seam_break + 0.3)
	-- rock between them: no seam
	rocks["20,20"] = true
	step_pair(WD.every + 1)
	check(wp.pair.seam == nil, "W rock between them: no seam")
	rocks["20,20"] = nil
	-- one falls mid-seam: it ends at once, the survivor fights alone, no reward yet
	check(seam_at() ~= nil, "W a seam again once the rock is gone")
	step_pair(WD.warn + 0.3)
	check(wp.pair.seam and wp.pair.seam.hard, "W hard")
	local receiver = wp.pair.seam.receiver:get_luaentity()
	local sender = wp.pair.seam.sender:get_luaentity()
	ledger_calls = {}
	local ha = hits_on(alice)
	kill(receiver)
	receiver.object:remove()
	step_pair(0.05)
	check(wp.pair.seam == nil, "W one fallen mid-seam: the seam ends at once")
	step_pair(1)
	eq(hits_on(alice), ha, "W no hit after it")
	eq(#ledger_calls, 0, "W no reward while the other stands")
	step_pair(WD.every * 2)
	check(wp.pair.seam == nil, "W the survivor fights alone, no seam")
	-- the survivor's reset brings the fallen back (no reward was paid)
	sender.attack = alice
	grug_mobs.reset_home(sender)
	local back = alive_of(wp)
	eq(#back, 2, "W the survivor's reset brings the fallen twin back")
	eq(wp.dead, 0, "W the pair whole again")
	local idx = {}
	for _, e in ipairs(back) do idx[e._lw_index] = true end
	check(idx[1] and idx[2], "W the pale one and the ember one")
	-- both fall: the reward once, the pair's time
	for _, e in ipairs(back) do e.damage = 64 end
	kill(back[1])
	eq(#ledger_calls, 0, "W the first falls: nothing yet")
	kill(back[2])
	eq(#ledger_calls, 1, "W the second falls: the pair settles once")
	eq(ledger_calls[1] and ledger_calls[1].credit_as, "nether:lintel_wardens", "W under the Wardens' credit id")
	check(ledger_calls[1] and ledger_calls[1].id == C.boss_id(0, 11), "W one ledger for the pair")
	local dues = deserialize(mobs_store[C.DUE_KEY] or "{}") or {}
	eq(dues[wp.id], now_s + WD.respawn, "W back after 30 minutes")
	for _, o in ipairs(wp.live) do o:remove() end
	-- an unload mid-fight: both come back whole (one fallen and the other unloaded too)
	mobs_store[C.DUE_KEY] = nil
	NP = boot()
	wp = place_of("wardens", 11)
	NP.visit(alice)
	local two = alive_of(wp)
	eq(#two, 2, "W after a restart the pair stands again")
	kill(two[1])
	two[2].object:remove()
	NP.visit(alice)
	eq(#alive_of(wp), 2, "W one fallen, the other lost to an unload: both come back at the next visit")
	wardens_ok = failures == 0
	unload_all()
	alice.pos, bob.pos, carol.pos = nil, nil, nil
end

-- ---- V. the Widow of Echoes ------------------------------------------------------------------

-- The speaking stone's condition, cut out of grug_nether place_boons.lua (P.silenced).
local silenced
do
	local text = read("mods/ITEMS/grug_nether/place_boons.lua")
	local a = assert(text:find("function P.silenced(", 1, true))
	local _, e = assert(text:find("\nend\n", a, true))
	silenced = assert(loadstring("local P = {}\n" .. text:sub(a, e) .. "\nreturn P.silenced"))()
end

do
	local vp = place_of("widow", 12)
	local dan = player_of("dan", {x = 60, y = FEET, z = 27}, 100000)
	local erin = player_of("erin", {x = 68, y = FEET, z = 20}, 100000)
	NP.visit(dan)
	local widow = alive_of(vp)[1]
	check(widow and widow.name == WIDOW, "V the Widow at her place")
	check(widow and near(widow.object.yaw, C.yaw_of(0, 1), 1e-9), "V facing as her room faces")
	-- the speaking stone silent while she lives
	local vplace = place_of("voice", 12)
	for _, o in ipairs(vplace.live) do o:remove() end
	vplace.dead = vplace.size
	check(not silenced(NP.places(), 12, NP.due), "V the speaking stone silent while the Widow lives (her hall's Stillvoice dead)")
	widow.damage, widow.hp_max, widow.health = 64, 30000, 25000
	widow:do_attack(dan)
	local function drive_w(seconds, each)
		local t = 0
		while t < seconds - 1e-9 do
			widow:do_custom(0.05)
			check(#carriers() <= 1, "V at most one draw lives at a time") -- (counted every step)
			if each then each() end
			advance(0.05)
			t = t + 0.05
		end
	end
	local function phase() return widow.temp.grug_nf and widow.temp.grug_nf.phase end
	local function until_w(ph, max)
		local t = 0
		while t < (max or 30) do
			drive_w(0.05)
			t = t + 0.05
			if phase() == ph then return t end
		end
	end
	-- (fewer checks of the carrier count: it is counted every step; failures are what matter)
	local l0 = #warning_lines
	local tw = until_w("warn", 10)
	check(tw and tw >= WI.rest - 0.1, ("V blows first, then her warning (%.1f s)"):format(tw or -1))
	eq(widow.temp.grug_nf.target, dan, "V she reaches for the player who keeps off")
	check(widow.temp.grug_telegraph and lines_with("reaches for dan", l0) == 1, "V !! and the warning line naming him")
	check(until_w("draw", 2), "V her draw")
	local c = carriers()[1]
	check(c and dan.parent == c and c.ent._owner == widow.object, "V he rides her carrier, which she holds")
	-- (the capture's find: a mob's swing at him punched the carrier and killed it)
	check(c and c.armor.immortal == 1 and entities[CAR].on_punch() == true, "V no hit reaches the carrier")
	-- the carrier reaches its end: the draw ran out, her release, her drain
	c.pos = {x = c.ent._to.x, y = c.ent._to.y, z = c.ent._to.z}
	dan.pos = {x = c.pos.x, y = c.pos.y, z = c.pos.z}
	drive_w(0.1)
	eq(phase(), "release", "V arrived: her release")
	check(dan.parent == nil and carriers()[1] == nil, "V let go")
	local hd = hits_on(dan)
	check(until_w("drain", 1), "V her drain")
	drive_w(WI.drain)
	eq(hits_on(dan), hd + 1, "V the drain's pulse")
	-- her echo: the mask on the other player's side turns toward him
	local p0 = #particles_played
	local te = until_w("echo", 2)
	check(te ~= nil, "V then her echo")
	local st = widow.temp.grug_nf
	eq(st.target, erin, "V toward a second player, the one at her side")
	eq(st.mask, "r", "V the mask on his side (her local +X)")
	eq(widow.clip, "echo_r", "V the echo_r clip")
	check(widow.temp.grug_telegraph and lines_with("turns toward erin", l0) == 1, "V !! and the echo's line")
	drive_w(0.6)
	local mframe = last_effect("nether_mask")
	local eye = C.at_offset(widow.object.pos, widow.object.yaw, WI.masks.r)
	check(mframe and near(mframe.caster.x, eye.x, 1e-6) and near(mframe.caster.z, eye.z, 1e-6),
		"V the lit mask's motes at its eye")
	-- a companion's hit on her lit face breaks it: the fold, no draw
	widow.object:punch(dan, 1, {}, nil)
	eq(widow.resolved_armor, 100, "V a whole hit through the echo")
	drive_w(0.05)
	eq(phase(), "fold", "V a companion's hit breaks the echo: she folds")
	check(erin.parent == nil, "V nobody drawn")
	eq(widow.clip, "fold", "V the fold clip")
	widow.object:punch(dan, 1, {}, nil)
	eq(widow.resolved_armor, C.armor(100, WI.raised), "V her fold: a hit deals 1.5")
	drive_w(WI.fold + 0.05)
	eq(phase(), nil, "V then blows again")
	-- the next echo: a pillar between the mask and him (not between her and him) breaks it
	check(until_w("echo", 30), "V the next echo")
	eq(widow.temp.grug_nf.target, erin, "V again toward erin")
	rocks["62,19"] = true
	local herself = grug_mobs.nether_sees({x = 60, y = FEET + 1.6, z = 20}, {x = 68, y = FEET + 1.2, z = 20})
	local mask_sees = grug_mobs.nether_sees(C.at_offset(widow.object.pos, widow.object.yaw, WI.masks.r),
		{x = 68, y = FEET + 1.2, z = 20})
	check(herself and not mask_sees, "V the pillar hides him from the mask, not from her")
	drive_w(WI.echo_warn + 0.1)
	eq(phase(), "fold", "V the mask's line broken: no echo, she folds")
	eq(widow.temp.grug_nf.reason, "sight", "V for its sight")
	check(erin.parent == nil, "V nobody drawn")
	rocks["62,19"] = nil
	-- the next echo draws him; her death lets him go at once
	check(until_w("echo_draw", 30), "V an echo that draws")
	local ec = carriers()[1]
	check(ec and erin.parent == ec, "V erin rides the echo's carrier")
	kill(widow)
	entities[CAR].on_step(ec.ent, 0.05)
	check(ec.removed and erin.parent == nil, "V her death lets him go at once (the carrier's own rule)")
	-- the Voice Ward: her first draw on him breaks
	widow.object:remove()
	mobs_store[C.DUE_KEY] = nil
	NP = boot()
	vp = place_of("widow", 12)
	NP.visit(dan)
	widow = alive_of(vp)[1]
	widow.damage = 64
	widow:do_attack(dan)
	statuses.dan = {[C.VOICE_WARD] = {}}
	local f0 = #flashes
	check(until_w("release", 15), "V a warded player's draw")
	eq(widow.temp.grug_nf.reason, "ward", "V breaks at once (the Hall of Voices' boon)")
	check(#flashes > f0 and flashes[#flashes].text == "Her draw breaks on you", "V his flash line")
	statuses.dan = nil
	-- the speaking stone answers once she has fallen too
	local vpl = place_of("voice", 12)
	for _, o in ipairs(vpl.live) do o:remove() end
	vpl.dead = vpl.size
	check(not silenced(NP.places(), 12, NP.due), "V silent while she lives")
	kill(widow)
	check(silenced(NP.places(), 12, NP.due), "V the speaking stone answers once the Widow has fallen")
	eq(ledger_calls[#ledger_calls].credit_as, "nether:widow_of_echoes", "V her kill settles under her credit id")
	widow.object:remove()
	unload_all()
	dan.pos, erin.pos = nil, nil
end

-- ---- B. the Plumb Collector ------------------------------------------------------------------

do
	local pp = place_of("plumb", 13)
	local frank = player_of("frank", {x = 102.5, y = FEET, z = 20}, 100000)
	local gina = player_of("gina", {x = 106, y = FEET, z = 24}, 100000)
	NP.visit(frank)
	local pc = alive_of(pp)[1]
	check(pc and pc.name == PLUMB, "B the Plumb Collector on the islet")
	pc.damage, pc.hp_max, pc.health = 64, 40000, 40000
	pc:do_attack(frank)
	-- (gina is of his fight: she hit him once)
	pc.temp.grug_engaged = {gina = true}
	local runs, last_end, gaps = {}, nil, {}
	local function drive_p(seconds, each)
		local t = 0
		while t < seconds - 1e-9 do
			local before = grug_mobs.kit_running(pc)
			pc:do_custom(0.05)
			local after = grug_mobs.kit_running(pc)
			if before and not after then last_end = clock_us end
			if after and not before then
				runs[#runs + 1] = after
				if last_end then gaps[#gaps + 1] = (clock_us - last_end) / 1e6 end
			end
			if each then each() end
			advance(0.05)
			t = t + 0.05
		end
	end
	local function until_run(id, max)
		local t = 0
		while t < (max or 30) do
			drive_p(0.05)
			t = t + 0.05
			if grug_mobs.kit_running(pc) == id then return t end
		end
	end
	-- the gust: the Bankbreaker's
	local p0 = #particles_played
	local tg = until_run("gust", 8)
	check(tg and tg >= PC.gust_first - 0.1, ("B his gust first (%.1f s)"):format(tg or -1))
	check(pc.temp.grug_telegraph and count_effect("nether_groove", p0) >= 16, "B !! and the strip outlined")
	drive_p(D.gust_warn + D.gust_at + 0.05)
	local c = carriers()[1]
	check(c and frank.parent == c, "B frank in the strip rides a carrier")
	if c then
		local fx, fz = math.cos(pc.object.yaw + math.pi / 2), math.sin(pc.object.yaw + math.pi / 2)
		local d = math.sqrt((c.ent._to.x - frank.pos.x) ^ 2 + (c.ent._to.z - frank.pos.z) ^ 2)
		check(near(d, D.gust_throw, 0.01), ("B thrown 4 nodes (%.2f)"):format(d))
		c:remove()
		frank.parent = nil
	end
	-- the weight: the farthest player marked
	local l0 = #warning_lines
	p0 = #particles_played
	local hf = hits_on(frank)
	local tp = until_run("plumb", 12)
	check(tp ~= nil, "B then his weight")
	local s = pc.temp.pc
	check(s and s.mark.x == 106 and s.mark.z == 24, "B over the farthest player of his fight (gina)")
	check(lines_with("lowers his weight over gina", l0) == 1 and pc.temp.grug_telegraph, "B the warning line and !!")
	local sf = last_effect("nether_shadow")
	check(sf and sf.caster.x == 106 and sf.caster.z == 24 and near(sf.time, PC.mark + 0.25, 1e-9),
		"B the shadow on the floor round the mark for the mark's time")
	eq(pc.object.anim and pc.object.anim.range.x, 155, "B the plumb_mark clip")
	check(pc.disable_falling, "B no fall while he hangs")
	drive_p(PC.mark - 0.2)
	local tip = C.at_offset(pc.object.pos, pc.object.yaw, {x = PC.weight.x, y = 0, z = PC.weight.z})
	check(near(tip.x, 106, 0.01) and near(tip.z, 24, 0.01), "B the weight hangs over the mark")
	check(near(pc.object.pos.y, FEET + PC.lift, 0.01), ("B risen the model's 2.89 under a high roof (%.2f)"):format(
		pc.object.pos.y - FEET))
	eq(hits_on(gina), 0, "B no hit through the mark")
	local function until_pc(ph, max)
		local t = 0
		while t < (max or 3) do
			drive_p(0.05)
			t = t + 0.05
			if (s.phase == ph) or (ph == nil and pc.temp.pc == nil) then return t end
		end
	end
	check(until_pc("drop", 1), "B the drop at the mark's end")
	check(until_pc("haul", 1), "B the haul after it")
	eq(hits_on(gina), 1, "B the weight strikes the player in the shadow")
	eq(gina.still[1].amount, 64 * PC.drop_mult, "B four times his hit")
	eq(hits_on(frank), hf, "B nobody outside it")
	check(count_effect("nether_weight", p0) == 1, "B its dust")
	eq(s.phase, "haul", "B the haul")
	pc.object:punch(frank, 1, {}, nil)
	eq(pc.resolved_armor, C.armor(100, PC.raised), "B a hit through the haul deals 1.5")
	local tl = until_pc(nil, 3)
	check(tl and tl >= PC.haul + PC.land - 0.1, ("B the haul and the landing (%.2f s)"):format(tl or -1))
	check(near(pc.object.pos.y, FEET, 1e-6) and not pc.disable_falling and pc.temp.pc == nil,
		"B down again where he hung, falling as before")
	eq(hits_on(gina), 1, "B once a drop")
	pc.object:punch(frank, 1, {}, nil)
	eq(pc.resolved_armor, 100, "B a whole hit after it")
	-- the target gone mid-mark: the weight falls on the mark, nobody hit; under a roof
	-- five rows up he lifts less (5 - 3.05 - 0.2)
	for x = 88, 111 do for z = 8, 32 do roofs[x .. "," .. z] = Y + 5 end end
	until_run("plumb", 25)
	drive_p(PC.mark - 0.2)
	check(near(pc.object.pos.y, FEET + 5 - PC.body - 0.2, 0.01), ("B under five rows of air he lifts %.2f"):format(
		pc.object.pos.y - FEET))
	roofs = {}
	local gp = gina.pos
	gina.pos = nil
	drive_p(PC.drop + PC.haul + PC.land + 0.4)
	check(pc.temp.pc == nil and near(pc.object.pos.y, FEET, 1e-6), "B his mark's player gone: he drops on the mark and lands")
	eq(hits_on(gina), 1, "B nobody hit")
	gina.pos = gp
	-- a reset mid-mark: down at once
	until_run("plumb", 25)
	drive_p(1)
	check(pc.object.pos.y > FEET + 1, "B in the air")
	grug_mobs.reset_home(pc)
	check(near(pc.object.pos.y, FEET, 1e-6) and pc.temp.pc == nil and not pc.disable_falling,
		"B a reset mid-mark: down at once where he hung")
	eq(hits_on(gina), 1, "B and no drop")
	-- the gaps between his two moves
	local least = math.huge
	for _, g in ipairs(gaps) do least = math.min(least, g) end
	check(#gaps >= 2 and least >= PC.gap - 0.06, ("B 4 s at least between a drop and a gust (%.2f)"):format(least))
	-- no standing cell within his weight's reach of the mark: no drop
	pc:do_attack(frank)
	pc.temp.grug_engaged = {gina = true}
	gina.pos = {x = 104, y = FEET, z = 28}
	runs = {}
	drive_p(40)
	local plumbs = 0
	for _, r in ipairs(runs) do if r == "plumb" then plumbs = plumbs + 1 end end
	eq(plumbs, 0, "B a player on an island in the chasm: no stand for the weight, no drop")
	-- (fix round 1) a player beyond his room (10 nodes from his home, 16 from him at most)
	-- is no mark: the farthest within it is (frank); he never leaves his islet for a mark
	gina.pos = {x = 110, y = FEET, z = 20}
	until_run("plumb", 25)
	local fm = pc.temp.pc and pc.temp.pc.mark
	check(fm and math.abs(fm.x - 110) > 3, ("B a player beyond his room is no mark (the mark at %s)"):format(
		fm and (fm.x .. "," .. fm.z) or "none"))
	grug_mobs.reset_home(pc)
	pc:do_attack(frank)
	pc.temp.grug_engaged = {gina = true}
	-- his death mid-mark: down, no drop
	gina.pos = {x = 106, y = FEET, z = 24}
	until_run("plumb", 25)
	drive_p(0.8)
	local hg = hits_on(gina)
	kill(pc)
	check(near(pc.object.pos.y, FEET, 1e-6) and pc.temp.pc == nil, "B his death mid-mark: down where he hung")
	eq(hits_on(gina), hg, "B no drop")
	eq(ledger_calls[#ledger_calls].credit_as, "nether:plumb_collector", "B his kill settles under his credit id")
	pc.object:remove()
	unload_all()
	frank.pos, gina.pos = nil, nil
end

-- ---- S. the Worm Nest's sacs ---------------------------------------------------------------

do
	mobs_store[C.DUE_KEY] = nil
	NP = boot()
	local CC = grug_mobs.nether_cast
	local function sacs_of(site)
		local out = {}
		for _, pl in ipairs(NP.places()) do if pl.kind == "sac" and pl.site == site then out[#out + 1] = pl end end
		return out
	end
	local nest15 = sacs_of(15)
	local hank = player_of("hank", {x = 90, y = FEET, z = 120}, 100000)
	NP.visit(hank)
	local filled = 0
	for _, pl in ipairs(nest15) do filled = filled + #alive_of(pl) end
	eq(filled, 4, "S the nest's four sacs, filled for a player within 48 nodes")
	local nest = nest15[1].nest
	eq(nest.arrival, nil, "S a player 30 nodes off has not arrived")
	local deaths0 = NP.stats.deaths
	local function drive_s(sacs, seconds, visitor)
		local t, acc = 0, 0
		while t < seconds - 1e-9 do
			for _, pl in ipairs(sacs) do
				for _, e in ipairs(alive_of(pl)) do e:do_custom(0.05) end
			end
			acc = acc + 0.05
			if acc >= 1 - 1e-9 then
				acc = 0
				if visitor and visitor.pos then NP.visit(visitor) end
			end
			advance(0.05)
			t = t + 0.05
		end
	end
	drive_s(nest15, 100, hank)
	eq(NP.stats.risen or 0, 0, "S nobody at the nest: no sac ripens in 100 s")
	-- the arrival
	hank.pos = {x = 90, y = FEET, z = 101}
	NP.visit(hank)
	local t0 = nest.arrival
	check(t0 ~= nil, "S his arrival starts the nest's clock")
	table.sort(nest15, function(a, b) return a.ripen < b.ripen end)
	-- (Round 91 WIRE: the sacs ripen in 20 to 30 s now, so a nest's draws lie a second or two
	-- apart; the cap's cases need the second sac's time after the first's hatch: six apart)
	for i, pl in ipairs(nest15) do pl.ripen = nest15[1].ripen + 6 * (i - 1) end
	local first = nest15[1]
	local fe = alive_of(first)[1]
	eq(C.ripe_at(nest, first, t0), t0 + first.ripen, "S each sac its own time from the arrival (" .. first.ripen .. " s)")
	drive_s(nest15, first.ripen - SC.warn - 0.5, hank)
	check(not fe.temp.grug_telegraph and fe.object.removed ~= true, "S quiet until its last six seconds")
	drive_s(nest15, 1, hank)
	-- (Round 91 WIRE: the mesh's amber skin and its ripe clip; was the cube's tint and pulse)
	check(fe.temp.grug_telegraph and fe.skin == "grug_mobs_nether_sac_ripe.png",
		"S its last seconds: !! and the amber skin")
	check(fe.object.anim and fe.object.anim.range.x == 61 and fe.object.anim.range.y == 74, "S pulsing fast (its ripe clip)")
	-- (it opens for SC.hatch before it sinks since Round 91 DEATH)
	drive_s(nest15, SC.warn + SC.hatch, hank)
	check(fe.object.removed, "S ripe: it sinks")
	eq(NP.stats.risen, 1, "S a new worm")
	eq(NP.stats.deaths, deaths0, "S no death, no coin")
	local dues = deserialize(mobs_store[C.DUE_KEY] or "{}") or {}
	check(dues[first.id] ~= nil and dues[first.id] >= now_s + SC.respawn - 1, "S the sac back after 5 minutes (SC.respawn)")
	local risen
	for _, pl in ipairs(NP.places()) do if pl.risen and pl.site == 15 then risen = pl end end
	local starts = {}
	for _, pl in ipairs(NP.places()) do if pl.kind == "lurk" and pl.site == 15 and not pl.risen then starts[#starts + 1] = pl end end
	local want = C.free_vent(nest.vents, first.pos, starts)
	check(risen and want and risen.pos.x == want.x and risen.pos.z == want.z,
		"S at the nest's nearest free vent (" .. (risen and (risen.pos.x .. "," .. risen.pos.z) or "none") .. ")")
	check(risen and (risen.rim ~= nil or #risen.live > 0), "S buried there, a worm like every other")
	drive_s(nest15, 2, hank)
	check(risen and #alive_of(risen) == 1, "S it breaks out for the player at the nest (its field's rule)")
	-- the cap: at it a ripe sac waits
	local cap0 = CC.SAC.cap
	CC.SAC.cap = 3
	local second = nest15[2]
	local se = alive_of(second)[1]
	drive_s(nest15, math.max(0, second.ripen - first.ripen) + 2, hank)
	check(se and not se.object.removed and se.temp.grug_telegraph, "S at the cap a ripe sac waits")
	eq(NP.stats.risen, 1, "S no new worm")
	CC.SAC.cap = cap0
	drive_s(nest15, 0.1 + SC.hatch, hank)
	check(se and se.object.removed, "S below the cap again it ripens")
	eq(NP.stats.risen, 2, "S a second worm")
	-- a sac burst: nothing paid (Round 91 NEST), its time
	local third = nest15[3]
	local te = alive_of(third)[1]
	kill(te)
	eq(NP.stats.deaths, deaths0 + 1, "S a burst sac dies")
	local last = settled_log[#settled_log]
	check(last and last.self == te and last.loot and last.xp and
		grug_mobs._item_drop_filter(te, {{name = C.COIN, chance = 1}}) == nil,
		"S a burst sac pays nothing: no drop, its loot and experience settled as nothing (Round 91 NEST)")
	dues = deserialize(mobs_store[C.DUE_KEY] or "{}") or {}
	eq(dues[third.id], now_s + SC.respawn, "S back after 5 minutes (SC.respawn)")
	-- a risen worm killed never comes back
	local worm = alive_of(risen)[1]
	kill(worm)
	last = settled_log[#settled_log]
	check(last and last.self == worm and last.loot and last.xp and
		grug_mobs._item_drop_filter(worm, {{name = C.COIN, chance = 1}}) == nil,
		"S a risen worm killed pays nothing either (Round 91 NEST, the coordinator's default)")
	worm.object:remove()
	check(risen.gone, "S a risen worm killed is gone")
	dues = deserialize(mobs_store[C.DUE_KEY] or "{}") or {}
	eq(dues[risen.id], nil, "S no time of its own")
	NP.visit(hank)
	check(risen.rim == nil and #alive_of(risen) == 0, "S and nothing at its vent again")
	-- nobody at the nest for five seconds: the next arrival starts the clock again
	hank.pos = {x = 90, y = FEET, z = 120}
	drive_s(nest15, 6, hank)
	hank.pos = {x = 90, y = FEET, z = 101}
	NP.visit(hank)
	-- (Round 91 WIRE: the sacs ripen in 20 to 30 s now, so this arrival comes some 40 s after
	-- the first, not 60: later than the first sac's whole span is the point)
	check(nest.arrival > t0 + first.ripen, "S the clock starts again at the next arrival")
	-- a nest the Cradleback holds: its sacs ripen too, into the vents its worms leave free
	local nest14 = sacs_of(14)
	local ian = player_of("ian", {x = 20, y = FEET, z = 96}, 100000)
	NP.visit(ian)
	check(#alive_of(place_of("boss", 14)) == 1, "S the Cradleback in her nest")
	table.sort(nest14, function(a, b) return a.ripen < b.ripen end)
	local r0 = NP.stats.risen
	-- (its hatch, 1.05 s since Round 91 WIRE, after its time)
	drive_s(nest14, nest14[1].ripen + SC.hatch + 0.5, ian)
	eq(NP.stats.risen, r0 + 1, "S her nest's first sac ripens")
	local r14
	for _, pl in ipairs(NP.places()) do if pl.risen and pl.site == 14 then r14 = pl end end
	check(r14 and not (r14.pos.x == 30 and r14.pos.z == 90) and not (r14.pos.x == 10 and r14.pos.z == 90),
		"S into a vent none of her worms stands on")
	unload_all()
	hank.pos, ian.pos = nil, nil
end

-- ---- X. fix round 1: the nest's cap counts the worms that come back; a refilled pair's clock

do
	mobs_store[C.DUE_KEY] = nil
	NP = boot()
	local CC = grug_mobs.nether_cast
	-- M1: kill the nest's starting worms, let every sac ripen, let the starting worms return:
	-- never more than the cap (4 here, for the nest's 2 starting worms and 4 sacs)
	local cap1 = CC.SAC.cap
	CC.SAC.cap = 4
	local kim = player_of("kim", {x = 90, y = FEET, z = 101}, 100000)
	NP.visit(kim)
	local starts, sacs = {}, {}
	for _, pl in ipairs(NP.places()) do
		if pl.site == 15 and pl.kind == "lurk" then starts[#starts + 1] = pl end
		if pl.site == 15 and pl.kind == "sac" then sacs[#sacs + 1] = pl end
	end
	eq(#starts, 2, "X the nest's two starting worms")
	for _, pl in ipairs(starts) do
		NP.emerge(pl, true)
		advance(W.rise + 0.05)
		local e = alive_of(pl)[1]
		if check(e ~= nil, "X a starting worm out") then
			kill(e)
			local last = settled_log[#settled_log]
			check(last and last.self == e and not last.loot and not last.xp and
				grug_mobs._item_drop_filter(e, {{name = C.COIN, chance = 1}}) ~= nil,
				"X the nest's own worm pays as every worm (Round 91 NEST)")
			e.object:remove()
		end
	end
	for i, pl in ipairs(sacs) do pl.ripen = 4 + i end
	local function drive_all(seconds)
		local t, acc = 0, 0
		while t < seconds - 1e-9 do
			for _, pl in ipairs(sacs) do for _, e in ipairs(alive_of(pl)) do e:do_custom(0.05) end end
			acc = acc + 0.05
			if acc >= 1 - 1e-9 then acc = 0; NP.visit(kim) end
			advance(0.05)
			t = t + 0.05
		end
	end
	local r0 = NP.stats.risen or 0
	drive_all(20)
	eq((NP.stats.risen or 0) - r0, 2, "X two sacs ripen beside the two worms waiting to come back (the cap 4)")
	local waiting = 0
	for _, pl in ipairs(sacs) do waiting = waiting + #alive_of(pl) end
	eq(waiting, 2, "X the other two wait ripe")
	drive_all(C.SUTUREMAW.respawn + 5)
	local worms = 0
	for _, pl in ipairs(NP.places()) do
		if pl.site == 15 and pl.kind == "lurk" and not pl.gone and (pl.rim or #alive_of(pl) > 0) then
			worms = worms + 1
		end
	end
	eq(worms, 4, "X the starting worms back: four worms, never more than the cap")
	eq((NP.stats.risen or 0) - r0, 2, "X and no sac ripened past it")
	CC.SAC.cap = cap1
	unload_all()
	kim.pos = nil
	-- L1: a pair filled anew (after its respawn, or an unload and refill) starts its seam
	-- clock afresh: the first seam 6 s into the fight
	local wp = place_of("wardens", 11)
	local lee = player_of("lee", {x = 20, y = FEET, z = 20}, 100000)
	NP.visit(lee)
	wp.pair.next_at, wp.pair.turn = 0, 2 -- a stale clock from an earlier fight
	for _, o in ipairs(wp.live) do o:remove() end
	NP.visit(lee)
	check(wp.pair.next_at == nil and wp.pair.turn == 1 and wp.pair.seam == nil, "X a refilled pair's seam clock is new")
	local es = alive_of(wp)
	for _, e in ipairs(es) do e.damage = 64; e:do_attack(lee) end
	local t = 0
	while t < 10 and not wp.pair.seam do
		for _, e in ipairs(es) do e:do_custom(0.05) end
		advance(0.05)
		t = t + 0.05
	end
	check(wp.pair.seam and t >= WD.first, ("X its first seam %.1f s into the fight"):format(t))
	unload_all()
	lee.pos = nil
end

-- ---- R. the reward ------------------------------------------------------------------------

grug_inventory = {give = function(player, stack)
	player.inv[#player.inv + 1] = stack
	return ItemStack("")
end}
grug_items = {roll_gear_item = function(ilvl, quality)
	local s = ItemStack("grug_gear:boss_piece")
	s.ilvl, s.quality = ilvl, quality
	return s
end}
do
	local function reward(player, id) for _, fn in ipairs(boss_kill_callbacks) do fn(player, id) end end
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
	local nr = grug_core.nether_reset
	nr.applied = 4
	local ruth = player_of("ruth", nil, 3000)
	reward(ruth, "nether:lintel_wardens")
	eq(coins(ruth), 10, "R ten coins for the Wardens")
	eq(pieces(ruth), 1, "R and their item")
	eq(ruth:get_meta():get_string("grug_mobs:nether_wardens_loot"), "4", "R recorded at the Nether's number")
	reward(ruth, "nether:lintel_wardens")
	eq(coins(ruth), 20, "R ten coins every kill")
	eq(pieces(ruth), 1, "R the item once per character and record")
	reward(ruth, "nether:widow_of_echoes")
	reward(ruth, "nether:plumb_collector")
	reward(ruth, C.CREDIT_ID)
	eq(pieces(ruth), 4, "R each mini-boss its own item (the Widow's, the Plumb Collector's, the Cradleback's)")
	eq(coins(ruth), 50, "R ten coins each")
	reward(ruth, "rift:1")
	eq(coins(ruth), 50, "R another boss's credit gives nothing here")
	nr.applied = 5
	reward(ruth, "nether:lintel_wardens")
	eq(pieces(ruth), 5, "R a new record: the item again")
	local last = ruth.inv[#ruth.inv]
	check(last.ilvl == B.loot_ilvl and (last.quality == 2 or last.quality == 3), "R of the boss-drop band, blue or gold")
	ruth.pos = nil
	-- the coin flow (per player, killing everything as soon as it is back, travel left out)
	local field = 2 * 600 / W.respawn
	print(("R coins per ten minutes, one player: a worm field of 2 worms %.1f, of 3 %.1f; a Wickling pack " ..
		"of 3 %.1f; a Cradleback %.1f (and her item once a reset)"):format(field, 3 * 600 / W.respawn,
		3 * 600 / C.WICKLING.respawn, B.coins * 600 / B.respawn))
	-- (Round 91 NEST, the user after WIRE: "whether regrown or not: the sacs should never give
	-- coins ... they should drop nothing at all"; the coordinator's default: nor does a worm a
	-- sac became. The rule: a nest's coins come only from its own worms and its mini-boss.)
	local function coins_of(name)
		local n = 0
		for _, d in ipairs(registered[name].drops or {}) do
			if d.name == C.COIN then n = n + (d.max or 1) end
		end
		return n
	end
	local worm_coins, sac_coins = coins_of("grug_mobs:nether_worm"), coins_of(SAC)
	local nest_flow = 2 * worm_coins * 600 / W.respawn + 8 * sac_coins * 600 / SC.respawn
	print(("R a Worm Nest of 2 worms and its 7 or 8 sacs %.1f (its sacs and the worms they become pay " ..
		"nothing), held by a Cradleback %.1f"):format(nest_flow, nest_flow + B.coins * 600 / B.respawn))
	check(worm_coins == 1 and sac_coins == 0 and nest_flow == field,
		"R a nest's coins come only from its own worms (and its mini-boss): its sacs add none, burst or risen " ..
		"(the boundary's rule, S), the same as a worm field of its worms (" .. field .. " every ten minutes)")
end

-- ---- G. over generated layouts: the mini-bosses a layout, before and after ------------------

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
	local M = {ready = true, level = 1, record = record, layout = layout, placements = layout.placements, c = c}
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
-- (R91_MB_QUICK=1 leaves the generated layouts out, for a quick look while building)
if os.getenv("R91_MB_QUICK") ~= "1" then
	local KINDS = {"boss", "wardens", "widow", "plumb"}
	local tot_before, tot_after, lifts, sacs, layouts = 0, {}, {}, 0, 0
	for _, seed in ipairs({"12345", "1", "987654321"}) do
		local record = 0
		local Lt, why = N.build(params(), N.seed_text(seed, record, 1), accept)
		if check(Lt ~= nil, "G layout seed " .. seed .. " " .. tostring(why)) then
			layouts = layouts + 1
			local M = interface(Lt, record)
			local tag = " (" .. seed .. ")"
			local list = C.places(Lt.placements, record, M.site)
			local per = {}
			local before = #Lt.placements.bosses
			tot_before = tot_before + before
			local held_pois = 0
			for _, po in ipairs(Lt.placements.pois or {}) do if po.boss then held_pois = held_pois + 1 end end
			local cells_ok, held_n = true, 0
			for _, pl in ipairs(list) do
				if C.MINIBOSS[pl.kind] then
					local s = M.site(pl.site)
					local k = s and s.k or 0
					per[k] = per[k] or {}
					per[k][pl.kind] = (per[k][pl.kind] or 0) + 1
					tot_after[pl.kind] = (tot_after[pl.kind] or 0) + 1
					if pl.id:sub(1, 4) == "poi:" then held_n = held_n + 1 end
					local f = M.walk_at(pl.pos)
					local spots = {pl.pos}
					if pl.kind == "wardens" then spots = {C.pair_spots(pl.pos, pl.facing)} end
					for _, q in ipairs(spots) do
						local snap = f and C.snap(f, q)
						if not (snap and snap.x == q.x and snap.z == q.z and snap.y == pl.pos.y) then
							cells_ok = false
							print("  off a walking cell: " .. pl.id)
						end
					end
					if pl.kind == "plumb" then
						-- his rows of air on the islet (the rasterizer's nodes)
						local x, y, z = pl.pos.x, pl.pos.y, pl.pos.z
						local g = Wk.region(M.c, {x = x, y = y, z = z}, {x = x, y = y + PC.rows, z = z})
						local rows = 0
						while rows < PC.rows and g.node(x, y + rows, z) == Wk.IDS.air do rows = rows + 1 end
						lifts[#lifts + 1] = {clear = rows, lift = C.plumb_lift(rows)}
					end
				elseif pl.kind == "sac" then
					sacs = sacs + 1
				end
			end
			eq(held_n, held_pois, "G every held place holds its mini-boss" .. tag)
			check(cells_ok, "G every mini-boss's spot a walking cell of its room (the Wardens' two)" .. tag)
			local floors_without, row = 0, {}
			for k = 1, #Lt.floors do
				local n = 0
				for _, kind in ipairs(KINDS) do n = n + ((per[k] or {})[kind] or 0) end
				if n == 0 then floors_without = floors_without + 1 end
				row[#row + 1] = ("%d:%d"):format(k, n)
			end
			eq(floors_without, 0, "G no floor without a mini-boss" .. tag)
			print(("G %s: before %d (ordinary sites; %d held places stood empty), after %d (%s), per floor %s"):format(
				seed, before, held_pois, before + held_n, table.concat((function()
					local out = {}
					for _, kind in ipairs(KINDS) do out[#out + 1] = kind .. " " .. ((function()
						local n = 0
						for k = 1, #Lt.floors do n = n + ((per[k] or {})[kind] or 0) end
						return n
					end)()) end
					return out
				end)(), ", "), table.concat(row, " ")))
		end
	end
	local lift_txt = {}
	for _, l in ipairs(lifts) do lift_txt[#lift_txt + 1] = ("%s rows -> %.2f"):format(tostring(l.clear), l.lift) end
	print(("G %d layouts: mini-bosses %d before, after Cradlebacks %d, Wardens %d, Widow %d, Plumb %d; sacs %d; " ..
		"the Plumb Collector's lift on the islets: %s"):format(layouts, tot_before, tot_after.boss or 0,
		tot_after.wardens or 0, tot_after.widow or 0, tot_after.plumb or 0, sacs, table.concat(lift_txt, ", ")))
	check((tot_after.wardens or 0) > 0 and (tot_after.widow or 0) > 0 and (tot_after.plumb or 0) > 0,
		"G each new mini-boss holds a place somewhere")
end

os.time = real_time
if failures > 0 then
	error(("R91 MINIBOSS PORTABLE FAIL failures=%d checks=%d"):format(failures, checks), 0)
end
print(("R91 MINIBOSS PORTABLE PASS checks=%d"):format(checks))
