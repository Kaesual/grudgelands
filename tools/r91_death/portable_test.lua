-- Round 91 lane DEATH fixture (LuaJIT, plain 5.1): the fix round after the user's joint test
-- of Rounds 90 and 91 (round91-plan.md "After the joint test"), one case per finding, each
-- failing on the base (round91 b63bb66c). Loads the REAL grug_mobs nether_cast.lua,
-- nether_mobs.lua (with nether_families.lua and nether_minibosses.lua), nether_places.lua and
-- boss_kit.lua on the fake engine of tools/r91_miniboss (copied whole, as that one copied
-- tools/r91_cast's; its synthetic arena with a Worm Nest and a Cradleback's site).
--   D   every Nether creature's death (findings 3 and 8): its death clip ends on its dead
--       pose (the frames each model holds it), does not loop, nothing replaces it, the body
--       is no longer pointable and its tag goes, and it lies C.DEATH_HOLD seconds before it
--       is removed (mobs_redo removed it at its clip's last frame); the worms play their die
--       only to its held hook (the whole clip draws back up into the rest pose); Yokehorn
--       and the Bailiff die the same way
--   CL  the Cradleback's clutch (finding 2): the middle groove reaches back to a node in
--       front of her where the floor connects, sweeping from her collision front on its
--       bearing (CL2: flush at 1.25 east or west), the outer ones as before, all ending where
--       they ended; the poison where it lay; a melee player at her body is swept, nobody
--       hugging her flank, behind her, beside the band, in the dry groove or beside her body
--       in the lit outer groove's line; a step, pillar or pit near her cuts nothing short
--   SS  the brood sac's states (finding 1): dormant, young, swollen, ripe, hatch, die, each
--       on one of the art lane's four clips (wired by Round 91 WIRE: the stand-in cube's tints
--       and sizes gave way to the mesh's clips, speeds and skins); sent only when the state
--       changes; it opens before it sinks into its vent; at the cap it waits ripe without
--       opening; killed, it collapses and lies the hold
-- Usage: luajit tools/r91_death/portable_test.lua <repo>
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
	settle_mob_death = function() return true end,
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

-- ==== Round 91 DEATH's cases ===================================================================

-- The seams the death path calls (recorded): the tag carrier, the textures and sizes sent.
local tags_removed = {}
grug_mobs.remove_tag_carrier = function(self) tags_removed[self] = clock_us end
local sent = {}
do
	local base_object = object_of
	object_of = function(pos, ent)
		local o = base_object(pos, ent)
		local set_properties = o.set_properties
		function o:set_properties(p)
			set_properties(self, p)
			if p.visual_size then self.size = p.visual_size end
			if p.pointable == false then self.unpointable = true end
		end
		local set_animation = o.set_animation
		function o:set_animation(range, speed, blend, loop)
			set_animation(self, range, speed)
			self.anim_log = self.anim_log or {}
			self.anim_log[#self.anim_log + 1] = {range = range, speed = speed, us = clock_us}
		end
		return o
	end
end
grug_mobs.set_base_texture = function(self, t)
	self.skin = t[1]
	sent[self] = (sent[self] or 0) + 1
end

-- A creature's death as mobs_redo's check_for_death ends it (mobs/api.lua): dead, its
-- death settled (the kit's end, the places' count), then its on_die, whose true keeps the
-- body (its removal its own); without one, death_anim (the removal at its clip's last frame).
local function die(ent)
	ent.health = 0
	ent.state = "die"
	grug_mobs.settle_mob_death(ent)
	local pos = ent.object:get_pos()
	if ent.on_die then
		if not ent:on_die(pos) then ent.object:remove() end
		return
	end
	local a = ent.animation
	if a and a.die_start then
		ent:set_animation("die")
		core.after((a.die_end - a.die_start) / (a.die_speed or 15), function() ent.object:remove() end)
	else
		ent.object:remove()
	end
end

-- ---- D. every creature's death: its clip ends on its dead pose, does not loop, nothing
-- replaces it, and the body lies C.DEATH_HOLD before it goes (findings 3 and 8) ------------

do
	NP = boot()
	C = grug_mobs.nether_cast
	-- the frames each model holds its dead pose (the choreographies: tools/r90_model/
	-- choreography.py, tools/r91_model/movement.py; measured on the shipped meshes by
	-- tools/r91_death/clip_ends.py): the worms' die returns to the rest pose after them
	local DEAD = {
		["grug_mobs:nether_worm"] = {207, 217}, ["grug_mobs:nether_worm_boss"] = {308, 318},
		["grug_mobs:nether_imp"] = {153, 159}, [GAR] = {79, 87}, [DEM] = {90, 98}, [SCR] = {96, 104},
		[PALE] = {79, 87}, [EMBER] = {79, 87}, [WIDOW] = {96, 104}, [PLUMB] = {90, 98},
		-- (Round 91 WIRE: the art's brood sac, collapsed on 108-119, tools/r91_art/HANDOVER.md)
		[SAC] = {108, 119},
	}
	check(type(C.DEATH_HOLD) == "number" and C.DEATH_HOLD >= 1.5, "D a dead body lies a while (" ..
		tostring(C.DEATH_HOLD) .. " s)")
	local hold = C.DEATH_HOLD or 0
	local names = {}
	for name in pairs(DEAD) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do
		local def = registered[name]
		local a = def and def.animation or {}
		local short = name:sub(11)
		local dead = DEAD[name]
		if dead then
			check(a.die_end and a.die_end >= dead[1] and a.die_end <= dead[2],
				("D %s: its death clip %s-%s ends on its dead pose (frames %d-%d)"):format(short,
				tostring(a.die_start), tostring(a.die_end), dead[1], dead[2]))
			eq(a.die_loop, false, "D " .. short .. ": its death clip does not loop")
		end
		check(type(def.on_die) == "function", "D " .. short .. ": it dies through the Nether's death")
		-- spawned and killed in the middle of whatever it does: the clip, then the hold
		local o = core.add_entity({x = 0, y = Y, z = 0}, name)
		local e = o:get_luaentity()
		e.clip_log = {}
		o.anim_log = {}
		local length = a.die_start and (a.die_end - a.die_start) / a.die_speed or 0
		die(e)
		local after = {}
		for _, c in ipairs(e.clip_log) do after[#after + 1] = c.clip end
		eq(table.concat(after, ","), dead and "die" or "", "D " .. short .. ": its death clip, nothing else")
		check(o.unpointable and tags_removed[e] ~= nil, "D " .. short .. ": no longer pointable, its tag gone")
		advance(length + hold - 0.1)
		check(not o.removed, ("D %s: lies in its dead pose until %.2f s"):format(short, length + hold - 0.1))
		eq(#e.clip_log, #after, "D " .. short .. ": no clip replaces its death meanwhile")
		advance(0.2)
		check(o.removed, ("D %s: gone after its clip and the hold (%.2f s)"):format(short, length + hold))
	end
	local yk = read("mods/ENTITIES/grug_mobs/yokehorn.lua")
	local _, n = yk:gsub("return grug_mobs%.nether_death%(self%)", "")
	eq(n, 2, "D Yokehorn and the Bailiff die through the Nether's death too")
	check(yk:find("die_start = 723, die_end = 767", 1, true) and yk:find("die_start = 137, die_end = 159", 1, true),
		"D Yokehorn's clip (lying from 744) and the Bailiff's (the Wickling's, fallen from 153) end on their dead poses")
	unload_all()
end

-- ---- CL. the clutch's middle groove reaches a melee player at her body (finding 2) ------------------------

do
	mobs_store[C.DUE_KEY] = nil
	NP = boot()
	C = grug_mobs.nether_cast
	B = C.CRADLEBACK
	-- (the pure rules) the middle groove reaches back toward her to column mid_start (1), the
	-- outer ones from lane_start, all ending where they ended
	local function flat(x, z) return Y end
	local lanes = C.lanes(flat, {x = 0, y = Y, z = 0}, 0, 1)
	eq(#lanes[2].points .. " from " .. tostring(lanes[2].points[1] and lanes[2].points[1].z) .. " head " ..
		tostring(lanes[2].head), "10 from 1 head 1", "CL the middle groove: from a node in front of her to 10")
	eq(#lanes[1].points .. " from " .. lanes[1].points[1].z .. ", " .. #lanes[3].points .. " from " ..
		lanes[3].points[1].z, "8 from 3, 8 from 3", "CL the outer grooves as before: from 3 to 10")
	check(B.mid_front >= 1.25 and B.mid_front <= 1.35, "CL its sweep and marks begin at her collision front (" ..
		tostring(B.mid_front) .. ")")
	-- (the review's finding 2) a step of two, a pillar or a pit one or two nodes in front of her
	-- never cuts the middle groove short of where it reached before: built from lane_start, the
	-- near part only where it connects
	local function floor_with(col, h) return function(x, z) if z == col and x == 0 then return h end return Y end end
	for _, c in ipairs({{1, Y + 2, "a step of two at 1", 9, 2}, {2, nil, "a pillar at 2", 8, 3},
			{1, nil, "a pit at 1", 9, 2}, {2, Y - 2, "a drop of two at 2", 8, 3}}) do
		local l = C.lanes(floor_with(c[1], c[2]), {x = 0, y = Y, z = 0}, 0, 1)[2]
		eq(#l.points .. " head " .. l.head, c[4] .. " head " .. c[5], "CL " .. c[3] .. ": the middle groove still from 3 to 10")
	end
	local short = C.pick_grooves(floor_with(1, Y + 2), {x = 0, y = Y, z = 0})
	eq(short.shortest, B.lane_len, "CL the site check counts as before")
	-- where the poison lies does not change: the last five nodes, never nearer than 2.5
	local f1, t1 = C.pool_span(10, 1)
	local f2, t2 = C.pool_span(8, 3)
	check(near(f1, f2) and near(t1, t2) and near(f1, 5.5), "CL the poison over the same last five nodes")
	local f3, t3 = C.pool_span(5, 1)
	check(near(f3, 2.5) and near(t3, 5.5), "CL a short middle groove's poison no nearer than before (2.5)")
	-- the egg in the middle groove: 10 nodes a second from a node in front of her
	local e1, end1 = C.egg_along(10, 0.1, 1)
	check(near(e1, 2) and not end1, "CL the middle egg at a melee player's spot a tenth of a second out")
	-- (the engine side) her clutch with a melee player at her body: he is in the middle groove
	local pl = place_of("boss")
	local bob = player_of("bob", {x = pl.pos.x, y = FEET, z = pl.pos.z + 2}, 1000000)
	NP.visit(bob)
	local her = alive_of(pl)[1]
	if check(her ~= nil, "CL she stands at her site") then
		her:do_attack(bob)
		local st
		local function drive(seconds)
			local t = 0
			while t < seconds - 1e-9 do
				her:do_custom(0.05)
				advance(0.05)
				t = t + 0.05
			end
		end
		for _ = 1, 400 do
			st = her.temp.grug_nm_cycle
			if st and st.phase == "recover" then break end
			drive(0.05)
		end
		if st and st.phase == "recover" then st.left = 0.05 end
		for _ = 1, 40 do
			if st.phase == "clutch_warn" then break end
			drive(0.05)
		end
		eq(st.phase, "clutch_warn", "CL her clutch's warning")
		local home = her.object:get_pos()
		local aim = st.aim
		local along, lateral = C.lane_frame(home, aim.fx, aim.fz, bob.pos)
		check(near(along, 2, 1e-6) and near(lateral, 0, 1e-6) and st.lit and st.lit[2],
			("CL the melee player at her body (%.2f in front) stands in the lit middle groove"):format(along))
		-- the others, where they are safe by design: behind her, beside the nine-node
		-- band, in the dry groove's head, and beside her body in an outer groove's line
		local rx, rz = aim.fz, -aim.fx
		local function at(a, l) return {x = home.x + aim.fx * a + rx * l, y = FEET, z = home.z + aim.fz * a + rz * l} end
		local dry = st.lit[1] and 3 or 1
		local dry_x = dry == 1 and -B.lane_gap or B.lane_gap
		local lit_o = 4 - dry
		local lit_x = -dry_x
		local behind = player_of("behind", at(-1.6, 0), 1000000)
		local beside = player_of("beside", at(2, 5), 1000000)
		local drygroove = player_of("drygroove", at(3.5, dry_x), 1000000)
		local flank = player_of("flank", at(1.5, lit_x), 1000000)
		-- (the review's finding 1) hugging her flank on either side, where the design sends
		-- players during the warning: never swept; just in front of her collision front: swept
		local huggers = {player_of("hug1", at(0.2, 1.3), 1000000), player_of("hug2", at(1.2, 1.45), 1000000),
			player_of("hug3", at(0.6, -1.4), 1000000), player_of("hug4", at(1.25, -1.3), 1000000),
			player_of("hug5", at(0, 1.5), 1000000)}
		local front = player_of("front", at(1.6, 0.5), 1000000)
		for _ = 1, 80 do
			if st.pools then break end
			drive(0.05)
		end
		local function hits(p)
			local n = 0
			for _, h in ipairs(p.still or {}) do if h.object == her.object then n = n + 1 end end
			return n
		end
		local first = bob.still and bob.still[1]
		check(first and first.object == her.object and first.amount == math.floor((her.damage or 1) * B.egg_mult),
			"CL the sweep hits the melee player at her body (it never did from 3 nodes out)")
		eq(hits(behind) + hits(beside) + hits(drygroove) + hits(flank), 0,
			"CL nothing new: behind her, beside the band, the dry groove, beside her body in the lit outer groove's line")
		local hugged = 0
		for _, h in ipairs(huggers) do hugged = hugged + hits(h) end
		eq(hugged, 0, "CL a player hugging either flank (lateral 1.25 to 1.5, along 0 to 1.3) is not swept")
		eq(hits(front), 1, "CL a melee player just in front of her (1.6 out) is")
		for _, h in ipairs(huggers) do h.pos = nil end
		front.pos = nil
		check(st.pools ~= nil, "CL the eggs crack into poison at the grooves' ends")
		local reach = 0
		for _, pool in ipairs(st.pools or {}) do reach = math.max(reach, pool.to - pool.from) end
		check(st.pools and #st.pools == 2 and near(reach, B.pool_len), "CL two pools of five nodes")
		for _, pool in ipairs(st.pools or {}) do
			check(pool.from >= B.lane_start - 0.5 - 1e-9, ("CL a pool from %.1f: never nearer her than 2.5"):format(pool.from))
		end
	end
	unload_all()
	bob.pos = nil
end

-- ---- CL2. her collision box is never turned with her (fix step 2): on an east or west
-- bearing a melee player pushing into her stands flush at 1.25, and is swept there -----------

do
	mobs_store[C.DUE_KEY] = nil
	NP = boot()
	C = grug_mobs.nether_cast
	B = C.CRADLEBACK
	check(near(C.near_front(0, 1), B.mid_front) and near(C.near_front(1, 0), 1.2) and near(C.near_front(-1, 0), 1.2) and
		near(C.near_front(0, -1), B.mid_front) and C.near_front(0.7071, 0.7071) <= B.mid_front,
		"CL2 the sweep's near limit: 1.3 north or south, 1.2 east or west (flush at 1.25)")
	local pl = place_of("boss")
	local eve = player_of("eve", {x = pl.pos.x + 1.25, y = FEET, z = pl.pos.z}, 1000000)
	NP.visit(eve)
	local her = alive_of(pl)[1]
	if check(her ~= nil, "CL2 she stands at her site") then
		local home = her.object:get_pos()
		eve.pos = {x = home.x + 1.25, y = FEET, z = home.z}
		her:do_attack(eve)
		local function drive(seconds)
			local t = 0
			while t < seconds - 1e-9 do
				her:do_custom(0.05)
				advance(0.05)
				t = t + 0.05
			end
		end
		local st
		for _ = 1, 400 do
			st = her.temp.grug_nm_cycle
			if st and st.phase == "recover" then break end
			drive(0.05)
		end
		if st and st.phase == "recover" then st.left = 0.05 end
		for _ = 1, 40 do
			if st.phase == "clutch_warn" then break end
			drive(0.05)
		end
		check(st.phase == "clutch_warn" and near(st.aim.fx, 1, 1e-9) and near(st.aim.front, 1.2, 1e-9),
			"CL2 she faces east, her sweep from 1.2")
		local hug1 = player_of("hugE1", {x = home.x + 0.5, y = FEET, z = home.z + 1.5}, 1000000)
		local hug2 = player_of("hugE2", {x = home.x + 1.1, y = FEET, z = home.z - 1.5}, 1000000)
		for _ = 1, 80 do
			if st.pools then break end
			drive(0.05)
		end
		local function hits(p)
			local n = 0
			for _, h in ipairs(p.still or {}) do if h.object == her.object then n = n + 1 end end
			return n
		end
		eq(hits(eve), 1, "CL2 the melee player flush against her east side (1.25 out) is swept")
		eq(hits(hug1) + hits(hug2), 0, "CL2 a player hugging her flank on that bearing is not")
		hug1.pos, hug2.pos = nil, nil
	end
	unload_all()
	eve.pos = nil
end

-- ---- SS. the sac's states: alive and how near, its hatch, its death (finding 1) -------------

do
	mobs_store[C.DUE_KEY] = nil
	NP = boot()
	C = grug_mobs.nether_cast
	SC = C.SAC
	-- the pure rule
	eq(C.sac_state(nil, 100, 60, false), "dormant", "SS nobody at the nest: dormant")
	eq(C.sac_state(160, 100, 60, false), "young", "SS the clock's first two thirds: young")
	eq(C.sac_state(120, 100, 60, false), "swollen", "SS its last third before the warning: swollen")
	eq(C.sac_state(104, 100, 60, false), "ripe", "SS its last six seconds: ripe")
	eq(C.sac_state(99, 100, 60, false), "ripe", "SS past its time without room: ripe, waiting")
	eq(C.sac_state(99, 100, 60, true), "hatch", "SS opening: hatch")
	for _, s in ipairs({"dormant", "young", "swollen", "ripe", "hatch", "die"}) do
		local look = C.SAC_LOOK[s]
		check(look and (look.clip == "idle" or look.clip == "ripe" or look.clip == "hatch" or look.clip == "die") and
			look.fps > 0, "SS the state " .. s .. " plays one of the mesh's four clips (" .. tostring(look and look.clip) .. ")")
	end
	-- (Round 91 WIRE: the mesh keeps its own size; its breath quickens instead of the cube's swelling)
	check(C.SAC_LOOK.dormant.fps < C.SAC_LOOK.young.fps and C.SAC_LOOK.young.fps < C.SAC_LOOK.swollen.fps,
		"SS its breath quickens toward its time")
	local function sacs_of(site)
		local out = {}
		for _, pl in ipairs(NP.places()) do if pl.kind == "sac" and pl.site == site then out[#out + 1] = pl end end
		table.sort(out, function(a, b) return a.ripen < b.ripen end)
		return out
	end
	local nest15 = sacs_of(15)
	-- (Round 91 WIRE: the sacs ripen in 20 to 30 s now, so a nest's draws lie a second or two
	-- apart; the cases below need the second sac's time after the first's hatch: six apart)
	for i, pl in ipairs(nest15) do pl.ripen = nest15[1].ripen + 6 * (i - 1) end
	local cam = player_of("cam", {x = 90, y = FEET, z = 120}, 1000000)
	NP.visit(cam)
	local first = nest15[1]
	local fe = alive_of(first)[1]
	local acc = 0 -- (the player pass once a second, however the steps are driven)
	local function drive(seconds)
		local t = 0
		while t < seconds - 1e-9 do
			for _, pl in ipairs(nest15) do for _, e in ipairs(alive_of(pl)) do e:do_custom(0.05) end end
			acc = acc + 0.05
			if acc >= 1 - 1e-9 then acc = 0; NP.visit(cam) end
			advance(0.05)
			t = t + 0.05
		end
	end
	drive(2)
	eq(fe._sac_state, "dormant", "SS a sac nobody stands by: dormant")
	check(fe.skin == "grug_mobs_nether_sac.png" and fe.object.anim and fe.object.anim.range.x == 0 and
		fe.object.anim.range.y == 60 and fe.object.anim.speed == C.SAC_LOOK.dormant.fps,
		"SS its brood skin, breathing slowly on idle (Round 91 WIRE: the mesh, was the cube small and pale)")
	-- (the last of them) killed: it collapses (its die look: flat), lies the hold
	local third = table.remove(nest15)
	local te = alive_of(third)[1]
	local deaths0 = NP.stats.deaths
	die(te)
	eq(te._sac_state, "die", "SS killed: its die look")
	check(te.object.anim and te.object.anim.range.x == 96 and te.object.anim.range.y == 119,
		"SS it collapses (its die clip; Round 91 WIRE: was the cube flattened)")
	eq(NP.stats.deaths, deaths0 + 1, "SS a death")
	-- (Round 91 WIRE: its die clip, 96 to 119 at 20 fps, plays before the hold)
	local die_s = (te.animation.die_end - te.animation.die_start) / te.animation.die_speed
	advance(die_s + C.DEATH_HOLD - 0.1)
	check(not te.object.removed, "SS it lies its clip and the hold")
	advance(0.2)
	check(te.object.removed, "SS then it goes")
	cam.pos = {x = 90, y = FEET, z = 101}
	NP.visit(cam)
	local t0 = first.nest.arrival
	local seen, order = {}, {}
	local sends0 = sent[fe] or 0
	local function watch(seconds)
		local t = 0
		while t < seconds - 1e-9 do
			drive(0.05)
			t = t + 0.05
			local s = fe._sac_state
			if s and not seen[s] then
				seen[s] = clock_us
				order[#order + 1] = s
			end
		end
	end
	watch(first.ripen - SC.warn - 0.5)
	eq(table.concat(order, ","), "young,swollen", "SS from the arrival: young, then swollen")
	check(not fe.temp.grug_telegraph, "SS no \"!!\" before its warning")
	watch(1)
	eq(fe._sac_state, "ripe", "SS its last six seconds: ripe")
	check(fe.temp.grug_telegraph and fe.skin == "grug_mobs_nether_sac_ripe.png" and fe.object.anim.range.x == 61 and
		fe.object.anim.range.y == 74, "SS ripe: \"!!\", the amber skin, the quick pulse (Round 91 WIRE: the mesh's ripe clip)")
	local risen0 = NP.stats.risen or 0
	watch(SC.warn - 0.5 + 0.1)
	eq(fe._sac_state, "hatch", "SS at its time it opens (hatch)")
	check(not fe.object.removed and (NP.stats.risen or 0) == risen0, "SS still there while it opens: no worm yet")
	watch(SC.hatch + 0.1)
	check(fe.object.removed and (NP.stats.risen or 0) == risen0 + 1, "SS opened, it sinks into its vent: a new worm")
	eq((sent[fe] or 0) - sends0, 4, "SS its look sent four times in its life (young, swollen, ripe, hatch), never per step")
	-- at the cap: it waits ripe, never opening (no flapping between ripe and hatch)
	local CC = grug_mobs.nether_cast
	local cap0 = CC.SAC.cap
	CC.SAC.cap = 3
	local second = nest15[2]
	local se = alive_of(second)[1]
	local hatched = false
	local t = 0
	while t < math.max(0, second.ripen - first.ripen) + 4 do
		drive(0.05)
		t = t + 0.05
		hatched = hatched or se._sac_state == "hatch"
	end
	check(not se.object.removed and se._sac_state == "ripe" and not hatched, "SS at the cap it waits ripe, never opening")
	CC.SAC.cap = cap0
	drive(SC.hatch + 0.2)
	check(se.object.removed, "SS room again: it opens and ripens")
	unload_all()
	cam.pos = nil
end

-- ---- SF. two ripe sacs, one slot left: one opens, the other waits ripe (no flap) ----------

do
	mobs_store[C.DUE_KEY] = nil
	NP = boot()
	C = grug_mobs.nether_cast
	local sacs = {}
	for _, pl in ipairs(NP.places()) do if pl.kind == "sac" and pl.site == 15 then sacs[#sacs + 1] = pl end end
	local dan = player_of("dan", {x = 90, y = FEET, z = 101}, 1000000)
	NP.visit(dan)
	for i, pl in ipairs(sacs) do pl.ripen = i <= 2 and 10 + 0.1 * i or 500 end
	local cap0 = C.SAC.cap
	C.SAC.cap = 3 -- the nest's two worms and one slot
	local opened, ripe_seen = {}, {}
	local acc = 0
	for _ = 1, 400 do
		for i, pl in ipairs(sacs) do
			for _, e in ipairs(alive_of(pl)) do
				e:do_custom(0.05)
				if e._sac_state == "hatch" then opened[i] = true end
				if e._sac_state == "ripe" then ripe_seen[i] = true end
			end
		end
		acc = acc + 0.05
		if acc >= 1 - 1e-9 then acc = 0; NP.visit(dan) end
		advance(0.05)
	end
	eq((opened[1] and 1 or 0) + (opened[2] and 1 or 0), 1, "SF two ripe sacs and one slot: only one ever opens")
	eq(NP.stats.risen or 0, 1, "SF one worm")
	check(ripe_seen[1] and ripe_seen[2] and (#alive_of(sacs[1]) + #alive_of(sacs[2])) == 1, "SF the other waits ripe")
	C.SAC.cap = cap0
	unload_all()
	dan.pos = nil
end

os.time = real_time
if failures > 0 then
	error(("R91 DEATH PORTABLE FAIL failures=%d checks=%d"):format(failures, checks), 0)
end
print(("R91 DEATH PORTABLE PASS checks=%d"):format(checks))
