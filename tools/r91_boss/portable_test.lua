-- Round 91 BOSS fixture (plain Lua 5.1 / LuaJIT, a fake engine): Yokehorn and the
-- Bailiffs, mods/ENTITIES/grug_mobs/yokehorn.lua with its rules (yokehorn_rules.lua), on
-- the REAL boss kit (boss_kit.lua, its armed skill and the charge's push and trail), the
-- REAL boss floor's key (boss_floor.lua), the REAL navigation cell test (mobs/grug_nav.lua)
-- the charge's line reads, the REAL Tithe Altar's arena (nether_altar.lua), the REAL
-- demonic lava (grug_nether demonic_lava.lua), the REAL hall data (grug_mapgen
-- nether/layout.lua N.arena_data on a hall of its own), the REAL carrier rule
-- (nether_cast.lua C.throw_end), the REAL settle by roster cut out of bosses.lua, the REAL
-- particle helper and catalogue (tools/r40_pm/helper_stub.lua) and the REAL status icon
-- registry (status_icons.lua). The boss and the Bailiffs are entity tables on the real
-- prototypes, stepped through their wrapped do_custom; mobs_redo's own AI is not run (he
-- is placed by hand).
--   B  the definitions: body, boxes, clips, level, health, glow; the Bailiff; the kit's
--      skills; the statuses and the effects exist; the kit's armed skill and assertion
--   I  the summoning: the column, the rise to the landing, the surprise (no skill, no
--      hit), the Sealed status, the fight's start
--   S  the sweep: warning, hit in the arc, miss behind and beyond reach, its clock
--   P  the pour: marks (two, three, three by phase), alone and in a crowd, the lava's
--      flow and its drain; a carrier who dies or logs out drops his mark (no lava); the
--      design's alternative
--   Y  the yoke: line, hit, the carrier (never push_player), bounded on the plateau, the
--      furrow and its life; none in phase 3
--   C  collection: points by debt and phase, no armour (set_hp), nothing without debt
--   W  payment and the window: two seconds beside the altar, lava under the feet, under
--      eight stacks, the window's damage factor and its 20 s
--   D  the dives at 65 % and 30 %: hidden, untouchable, the floods, the heave and the
--      breach, the phases; the Bailiffs by roster (1 to 10), their target, their debt, their
--      death's payment, at most four alive
--   E  the foreclosure at 9:00: the rim, the middle ring, the crown, until drained
--   K  the kill: the settle by roster, nothing left (marks, statuses, Bailiffs, lava)
--   X  a wipe in every phase: the sink, nothing left; two attempts in a row
--   G  the boss lost (removed by the engine): the attempt ends "gone" once (the altar's
--      ending flag), the coins back, also with no kit state yet (Round 91 MINIBOSS); a
--      restart's stray body removes itself
--   R  a roster player's death, logout and teleport mid-skill (mark, debt, statuses)
--   N  the damage check (design 1.6) printed; particles at the peak
-- Usage: luajit tools/r91_boss/portable_test.lua <repo>
local repo = arg[1] or "."

local failures, checks = 0, 0
local function check(ok, label)
	checks = checks + 1
	if not ok then
		failures = failures + 1
		print("FAIL " .. label)
	end
	return ok
end
local function eq(a, b, label)
	return check(a == b, label .. " (" .. tostring(a) .. " vs " .. tostring(b) .. ")")
end
local function read(path)
	local f = assert(io.open(repo .. "/" .. path, "rb"))
	local text = f:read("*a")
	f:close()
	return text
end
local function cut(text, from, to)
	local a = assert(text:find(from, 1, true), from)
	local _, e = assert(text:find(to, a, true))
	return text:sub(a, e)
end
local floor, abs, sqrt = math.floor, math.abs, math.sqrt
local function noop() end
local function copy(p) return {x = p.x, y = p.y, z = p.z} end
math.randomseed(91)
function table.copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = table.copy(v) end
	return out
end

-- ---- serialisation, item stacks --------------------------------------------------------

local function ser(v)
	if type(v) == "table" then
		local keys = {}
		for k in pairs(v) do keys[#keys + 1] = k end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		local parts = {}
		for _, k in ipairs(keys) do parts[#parts + 1] = "[" .. ser(k) .. "]=" .. ser(v[k]) end
		return "{" .. table.concat(parts, ",") .. "}"
	elseif type(v) == "string" then
		return ("%q"):format(v)
	end
	return tostring(v)
end
local Stack = {}
Stack.__index = Stack
function ItemStack(spec)
	if type(spec) == "table" then return setmetatable({name = spec.name, count = spec.count}, Stack) end
	spec = spec or ""
	local name, count = spec:match("^(%S+)%s+(%d+)$")
	if not name then name, count = spec, spec == "" and 0 or 1 end
	return setmetatable({name = name, count = tonumber(count)}, Stack)
end
function Stack:get_name() return self.count > 0 and self.name or "" end
function Stack:get_count() return self.count end
function Stack:is_empty() return self.count <= 0 end
function Stack:get_stack_max() return 99 end
function Stack:take_item(n)
	n = math.min(n or 1, self.count)
	self.count = self.count - n
	return setmetatable({name = self.name, count = n}, Stack)
end

-- ---- the fake engine -------------------------------------------------------------------

local T = 0             -- the server's clock, seconds
local world = {}
local function key(x, y, z) return x .. "," .. y .. "," .. z end
local function name_at(x, y, z) return world[key(x, y, z)] or "air" end
local function set(x, y, z, name) world[key(x, y, z)] = name ~= "air" and name or nil end
local ids, names_by_id = {}, {}
local function id(name)
	if not ids[name] then
		names_by_id[#names_by_id + 1] = name
		ids[name] = #names_by_id
	end
	return ids[name]
end
local nodes, entities = {}, {}
local steps, lbms, afters = {}, {}, {}
local on_join, on_leave, on_die, on_loaded, on_punchplayer = {}, {}, {}, {}, {}
local connected, players = {}, {}
local lines, flashes = {}, {}
local particles_sent, particles_alive = 0, {}
local function is_player(o) return type(o) == "table" and o.is_player ~= nil and o:is_player() end

-- Objects: every entity the code adds, stepped each server step.
local objects = {}
local Obj = {}
Obj.__index = Obj
function Obj:get_pos() return not self.removed and copy(self.pos) or nil end
function Obj:set_pos(p) self.pos = copy(p) end
function Obj:move_to(p) self.pos = copy(p) end
function Obj:get_luaentity() return not self.removed and self.ent or nil end
function Obj:is_valid() return not self.removed end
function Obj:is_player() return false end
function Obj:remove()
	if self.removed then return end
	self.removed = true
	local ent = self.ent
	if ent and ent.on_deactivate then ent:on_deactivate(true) end
end
function Obj:set_properties(p) for k, v in pairs(p) do self.props[k] = v end end
function Obj:get_properties() return self.props end
function Obj:set_attach(parent) self.parent = parent end
function Obj:get_attach() return self.parent end
function Obj:set_animation(range, speed, blend, loop)
	self.anims[#self.anims + 1] = {x = range.x, y = range.y, speed = speed, loop = loop, at = T}
end
function Obj:set_velocity(v) self.vel = copy(v) end
function Obj:get_velocity() return copy(self.vel) end
function Obj:set_acceleration(a) self.acc = copy(a) end
function Obj:set_yaw(y) self.yaw = y end
function Obj:get_yaw() return self.yaw end
function Obj:set_armor_groups(g) self.armor = g end
function Obj:get_armor_groups() return self.armor end
function Obj:punch() end

core = {
	registered_nodes = nodes,
	registered_entities = entities,
	registered_items = nodes,
	settings = {get = function() return nil end, get_bool = function() return nil end},
	register_node = function(name, def) def.name = name nodes[name] = def end,
	override_item = function(name, fields) for k, v in pairs(fields) do nodes[name][k] = v end end,
	register_entity = function(name, def) def.name = name entities[name] = def end,
	register_lbm = function(def) lbms[#lbms + 1] = def end,
	register_globalstep = function(fn) steps[#steps + 1] = fn end,
	register_on_mods_loaded = function(fn) on_loaded[#on_loaded + 1] = fn end,
	register_on_joinplayer = function(fn) on_join[#on_join + 1] = fn end,
	register_on_leaveplayer = function(fn) on_leave[#on_leave + 1] = fn end,
	register_on_dieplayer = function(fn) on_die[#on_die + 1] = fn end,
	register_on_punchplayer = function(fn) on_punchplayer[#on_punchplayer + 1] = fn end,
	register_on_placenode = noop,
	get_us_time = function() return floor(T * 1e6 + 0.5) end,
	get_item_group = function(name, group)
		local def = nodes[name]
		return def and def.groups and def.groups[group] or 0
	end,
	get_content_id = id,
	get_name_from_content_id = function(c) return names_by_id[c] end,
	get_node_raw = function(x, y, z) return id(name_at(x, y, z)), 0, 0, true end,
	get_node_or_nil = function(pos)
		return {name = name_at(floor(pos.x + 0.5), floor(pos.y + 0.5), floor(pos.z + 0.5))}
	end,
	swap_node = function(pos, node) set(pos.x, pos.y, pos.z, node.name) end,
	remove_node = function(pos) set(pos.x, pos.y, pos.z, "air") end,
	find_nodes_in_area = function() return {} end,
	get_connected_players = function()
		local out = {}
		for _, p in ipairs(connected) do out[#out + 1] = p end
		return out
	end,
	get_player_by_name = function(name)
		for _, p in ipairs(connected) do if p.name == name then return p end end
		return nil
	end,
	is_player = is_player,
	serialize = ser,
	deserialize = function(text)
		if type(text) ~= "string" or text == "" then return nil end
		local fn = loadstring("return " .. text)
		return fn and fn() or nil
	end,
	log = noop,
	get_modpath = function() return repo .. "/mods/ENTITIES/grug_mobs" end,
	after = function(t, fn, ...) afters[#afters + 1] = {at = T + t, fn = fn, args = {...}} end,
	yaw_to_dir = function(yaw) return {x = -math.sin(yaw), y = 0, z = math.cos(yaw)} end,
	dir_to_yaw = function(dir) return -math.atan2(dir.x, dir.z) end,
	add_particle = function(def)
		particles_sent = particles_sent + 1
		particles_alive[#particles_alive + 1] = T + (def.expirationtime or 1)
	end,
	add_particlespawner = function(def)
		particles_sent = particles_sent + def.amount
		for i = 1, def.amount do
			local e = type(def.exptime) == "table" and def.exptime.max or def.maxexptime or 1
			particles_alive[#particles_alive + 1] = T + def.time * i / def.amount + e
		end
	end,
	item_place_node = function(itemstack) return itemstack, nil end,
}
core.bulk_swap_node = function(list, node) for _, pos in ipairs(list) do core.swap_node(pos, node) end end
vector = {
	new = function(x, y, z) if type(x) == "table" then return copy(x) end return {x = x, y = y, z = z} end,
	distance = function(a, b)
		local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
		return sqrt(dx * dx + dy * dy + dz * dz)
	end,
}
default = {LIGHT_MAX = 14, node_sound_stone_defaults = function() return {} end}
core.register_node("air", {walkable = false, groups = {}})
core.register_node("grug_nether:brimstone", {walkable = true, groups = {}})
core.register_node("grug_nether:lava", {walkable = false, groups = {lava = 3}, damage_per_second = 8})
core.register_node("default:torch", {walkable = false, groups = {torch = 1}})
core.register_node("ignore", {walkable = false, groups = {}})

local function new_meta()
	local m = {}
	return {
		data = m,
		get_string = function(_, k) return m[k] or "" end,
		set_string = function(_, k, v) m[k] = v ~= "" and v or nil end,
		get_int = function(_, k) return floor(tonumber(m[k]) or 0) end,
		set_int = function(_, k, v) m[k] = tostring(v) end,
	}
end

-- A player: the level-60 neutral pool (2,696), a faction, an inventory.
local POOL = 2696
local Player = {}
Player.__index = Player
function Player:get_player_name() return self.name end
function Player:get_pos() return copy(self.pos) end
function Player:set_pos(p) self.pos = copy(p) self.moves = self.moves + 1 end
function Player:get_hp() return self.hp end
local die
function Player:set_hp(hp, reason)
	if self.dodge and hp < self.hp then hp = self.hp end
	self.reasons[#self.reasons + 1] = {from = self.hp, to = hp, reason = reason}
	self.hp = math.max(0, hp)
	if self.hp <= 0 and not self.dead then die(self) end
end
function Player:is_player() return true end
function Player:get_meta() return self.meta end
function Player:get_attach() return self.attached end
function Player:set_attach(parent) self.attached = parent end
function Player:set_detach() self.attached = nil end
function Player:get_properties() return {hp_max = POOL} end
local function new_player(name, pos, faction)
	local p = setmetatable({name = name, pos = copy(pos), hp = POOL, faction = faction or "accord",
		meta = new_meta(), coins = 0, room = 10000, moves = 0, reasons = {}, statuses = {}}, Player)
	players[name] = p
	return p
end
local function join(p)
	connected[#connected + 1] = p
	for _, fn in ipairs(on_join) do fn(p) end
end
local function leave(p)
	for _, fn in ipairs(on_leave) do fn(p) end
	for i = #connected, 1, -1 do if connected[i] == p then table.remove(connected, i) end end
end
die = function(p)
	p.hp, p.dead = 0, true
	for _, fn in ipairs(on_die) do fn(p, {type = "set_hp"}) end
end
local function revive(p, pos)
	p.hp, p.dead, p.attached, p.reasons = POOL, nil, nil, {}
	if pos then p.pos = copy(pos) end
end

-- ---- the mods' surroundings ------------------------------------------------------------

local storage = new_meta()
storage.get_keys = function() return {} end
local pushes, attacked = 0, 0
local settled = {}

grug_inventory = {give = function(player, stack)
	stack = ItemStack(stack)
	local n = stack:get_count()
	local take = math.min(n, player.room)
	player.room = player.room - take
	if stack.name == "grug_mobs:branded_coin" then player.coins = player.coins + take end
	return ItemStack(n - take > 0 and (stack.name .. " " .. (n - take)) or "")
end}

grug_core = {
	register_player_pass = noop, register_world_exception = noop,
	warning_line = function(list, text)
		for _, p in ipairs(list) do lines[#lines + 1] = {p.name, text, T} end
		return #list
	end,
	flash = function(p, text) flashes[#flashes + 1] = {p.name, text} end,
	feed = noop, feed_item = noop,
	cancel_dash = noop,
	get_player_faction = function(name) return players[name] and players[name].faction end,
	opposing_faction = function(f) return f == "accord" and "throng" or "accord" end,
	damage_source = function(o) return o end,
	register_on_effective_heal = noop, register_on_effective_absorb = noop,
	nether_reset = {clear = noop}, map_reset = {clear = noop},
	mono_time = function() return T end,
	base_pool = function(level)
		level = math.max(1, math.min(60, floor(level)))
		return floor(20 + 5 * level + 0.66 * level * level + 0.5)
	end,
	-- armour off in this fixture: the shares land whole (the engine applies it)
	apply_player_armor = function(_, amount) return amount end,
	ARMOR_APPLIED_CUSTOM_TYPE = "grug_core:player_armor_applied",
	push_player = function() pushes = pushes + 1 end,
	set_status = function(player, sid, def)
		player.statuses[sid] = def
		return def
	end,
	clear_status = function(player, sid) player.statuses[sid] = nil return true end,
}
local hit_hook
grug_core.register_on_player_hit_mob = function(fn) hit_hook = fn end
grug_core.nether = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
dofile(repo .. "/mods/CORE/grug_core/status_icons.lua")
local icons = grug_core.status_icons

-- The hall: a real arena of N.arena_data on a hall of its own (axis +x).
local N = dofile(repo .. "/mods/MAPGEN/grug_mapgen/nether/layout.lua")
local P = grug_core.nether.TOP_Y - 600
local H = {x = 0, y = P, z = 0, ax = 1, az = 0}
local D = N.arena_data(H, {id = 7})
grug_mapgen = {nether = {altar = D}}
do
	local b0, b1 = D.box.min, D.box.max
	for x = b0.x - 2, b1.x + 2 do
		for z = b0.z - 2, b1.z + 2 do
			local u, v = N.hall_uv(H, x, z)
			local l = N.hall_level(u, v)
			if l then
				for y = b0.y - 3, P + l - 1 do set(x, y, z, "grug_nether:brimstone") end
			else
				for y = b0.y - 3, P - 3 do set(x, y, z, "grug_nether:brimstone") end
				set(x, P - 2, z, "grug_nether:lava")
			end
		end
	end
end

-- ---- loading the mods ------------------------------------------------------------------

grug_nether = {gas = {ignite_at = noop}}
dofile(repo .. "/mods/ITEMS/grug_nether/demonic_lava.lua")
local L = grug_nether.demonic_lava
dofile(repo .. "/mods/ITEMS/grug_nether/torch.lua")
dofile(repo .. "/mods/ITEMS/grug_nether/tithe_altar.lua")
set(D.node.x, D.node.y, D.node.z, "grug_nether:tithe_altar")

-- grug_mobs: the settle cut out of bosses.lua, the cast's pure rules, the kit and the floor.
local bosses_text = read("mods/ENTITIES/grug_mobs/bosses.lua")
local a0 = assert(bosses_text:find("local function player_enemy_of(player, faction)", 1, true))
local a1 = assert(bosses_text:find("\nlocal royal_reset", 1, true))
local settle_cut = "local LOOT_LOCKOUT, LEDGER_RANGE, DEATH_GRACE = 24 * 60 * 60, 60, 60\n" ..
	"local ledgers, RACES, GENERALS = {}, {}, {}\n" .. bosses_text:sub(a0, a1) .. "\nreturn ledgers\n"
grug_mobs = {storage = storage, clear_boss_activity = noop,
	nether_reaches = function() return true end,
	leash_reset = noop, settle_mob_death = function() return true end,
	knockback_speed = function() return 9 end, stamp_arrow_damage = noop,
	register_disposition = noop, remove_tag_carrier = noop,
	set_base_texture = function(self, textures) self.skin = textures[1] end,
}
local C = dofile(repo .. "/mods/ENTITIES/grug_mobs/nether_cast.lua")
grug_mobs.nether_cast = C
local ledgers = assert(loadstring(settle_cut))()
grug_mobs.register_on_boss_kill(function(player, boss) settled[#settled + 1] = {player.name, boss} end)
grug_mobs.register_boss_reward_hook(function() return {} end)
local O = dofile(repo .. "/mods/ENTITIES/mobs/grug_obstacle.lua")
local nav = dofile(repo .. "/mods/ENTITIES/mobs/grug_nav.lua")
nav.init({obstacle = O, max_jump = 4, max_drop = 6})
local deactivate_calls = 0
mobs = {grug_nav = nav, grug_obstacle = O, mob_class = {on_deactivate = function()
	deactivate_calls = deactivate_calls + 1
end}}
dofile(repo .. "/mods/ENTITIES/grug_mobs/boss_floor.lua")
grug_mobs.boss_attacked = function() attacked = attacked + 1 end
dofile(repo .. "/mods/ENTITIES/grug_mobs/boss_kit.lua")
grug_core.particles = dofile(repo .. "/tools/r40_pm/helper_stub.lua")(repo)
local catalogue = grug_core.particles

-- mobs_redo's set_animation, cut out of api.lua (the kit's clip patch inside).
local mob_class = {}
do
	local env = setmetatable({random = math.random, core = core, mob_class = mob_class}, {__index = _G})
	local chunk = assert(loadstring(cut(read("mods/ENTITIES/mobs/api.lua"),
		"function mob_class:set_animation(anim, force)", "\nend\n"), "=set_animation"))
	setfenv(chunk, env)
	chunk()
end
function mob_class:do_attack(player) self.attack = player end
function mob_class:death_anim() self.died_anim = true return true end
function mob_class:update_tag() self.tag_updates = (self.tag_updates or 0) + 1 end
mobs.mob_class.do_attack = mob_class.do_attack

-- The mob registry's seam: the prototype is the definition (the kit wrapped its
-- do_custom), with mobs_redo's on_punch as damage x the fleshy group / 100.
local defs = {}
local function base_on_punch(self, hitter, tflp, caps, dir, damage)
	if self.health <= 0 then return true end
	local fleshy = self.object.armor and self.object.armor.fleshy or 100
	self.health = self.health - damage * fleshy / 100
	self.hits_taken = (self.hits_taken or 0) + 1
	return false
end
grug_mobs.register_mob = function(name, def)
	defs[name] = def
	def.on_punch = base_on_punch
	entities[name] = def
end

-- The nether kit's base (cut out of nether_mobs.lua).
do
	local text = cut(read("mods/ENTITIES/grug_mobs/nether_mobs.lua"), "local function base(def)", "\nend\n")
	local chunk = assert(loadstring("local C = ...\n" .. text .. "\nreturn base", "=base"))
	grug_mobs.nether_kit = {base = chunk(C)}
end
-- The Nether's death (nether_mobs.lua nether_death, which Yokehorn and the Bailiff call
-- since Round 91 DEATH: the clip, then the dead pose held): recorded as the death clip.
grug_mobs.nether_death = function(self) self.died_anim = true return true end
-- CAST's carrier entity: only its fields are read here.
core.register_entity("grug_mobs:nether_draw_carrier", {})
do
	local text = cut(read("mods/ENTITIES/grug_mobs/nether_families.lua"),
		"local function carry(player, to, hold, owner)", "\nend\n")
	grug_mobs.nether_carry = assert(loadstring('local CARRIER = "grug_mobs:nether_draw_carrier"\n' ..
		text .. "\nreturn carry", "=carry"))()
end
grug_mobs.nether_sees = function() return true end

-- add_entity: an object, its entity built on the prototype (a mob gets its level's numbers).
local HP = {}
local function new_entity(name, obj)
	local proto = entities[name]
	if not proto then return nil end
	local ent = setmetatable({name = name, object = obj, temp = {}, state = "stand",
		rotate = proto.rotate or 0, armor = 80}, {__index = function(_, k)
			local v = proto[k]
			if v ~= nil then return v end
			return mob_class[k]
		end})
	if HP[name] then ent.health, ent.hp_max = HP[name], HP[name] end
	-- (the prototype's own callback first, as the engine's metatable gives it: Yokehorn's
	-- wraps the kit's, Round 91 MINIBOSS)
	ent.on_deactivate = function(self, removal)
		return (proto.on_deactivate or mobs.mob_class.on_deactivate)(self, removal)
	end
	return ent
end
local carries = {} -- every carrier made: {rider = name (set after), object}
function core.add_entity(pos, name)
	if not entities[name] then return nil end
	local obj = setmetatable({pos = copy(pos), props = {}, anims = {}, vel = {x = 0, y = 0, z = 0},
		acc = {x = 0, y = 0, z = 0}, yaw = 0, name = name}, Obj)
	obj.ent = new_entity(name, obj)
	objects[#objects + 1] = obj
	if name == "grug_mobs:nether_draw_carrier" then carries[#carries + 1] = obj end
	return obj
end
grug_mobs.add_entity_unsaved = core.add_entity

-- The arena, then Yokehorn.
local roster_events = {}
grug_home = {register_on_teleport = noop}
dofile(repo .. "/mods/ENTITIES/grug_mobs/nether_altar.lua")
local A = grug_mobs.nether_altar
A.read_heights = function(minp, maxp) return L.scan_heights(minp, maxp, name_at) end
A.register_on_roster(function(name, why) roster_events[#roster_events + 1] = name .. ":" .. why end)
core.register_globalstep(function() L.step() end)
-- the levels' health for the two (levels.lua stats_for: elite x3, normal x1)
local function hp_of(level, tier_hp, scale)
	return floor((20 + 5 * level + 0.66 * level * level) * tier_hp + 0.5) * (scale or 1)
end
dofile(repo .. "/mods/ENTITIES/grug_mobs/yokehorn.lua")
for _, fn in ipairs(on_loaded) do fn() end
local YK = grug_mobs.yokehorn
local Y = YK.Y
HP[YK.NAME] = hp_of(Y.LEVEL, 3, Y.HP_SCALE)
HP[YK.BAILIFF] = hp_of(Y.BAILIFF_LEVEL, 1)
local KIT = grug_mobs.boss_kits[YK.NAME]
-- every effect played, by id
local plays = {}
do
	local play = catalogue.play
	catalogue.play = function(effect, frame)
		plays[effect] = (plays[effect] or 0) + 1
		return play(effect, frame)
	end
end

-- ---- running the world -------------------------------------------------------------------

local step_no = 0
local function run(seconds, dt, each)
	dt = dt or 0.1
	for _ = 1, floor(seconds / dt + 0.5) do
		T = T + dt
		step_no = step_no + 1
		local keep = {}
		for _, a in ipairs(afters) do
			if a.at <= T + 1e-9 then a.fn(unpack(a.args)) else keep[#keep + 1] = a end
		end
		afters = keep
		-- CAST's carrier (its own step is CAST's): the rider is set down at its end
		for _, obj in ipairs(objects) do
			local e = not obj.removed and obj.name == "grug_mobs:nether_draw_carrier" and obj.ent
			local rider = e and e._rider and players[e._rider]
			if rider then
				if rider.attached == obj and e._to then rider.pos = copy(e._to) end
				if rider.attached == obj then rider.attached = nil end
				obj:remove()
			end
		end
		for _, fn in ipairs(steps) do fn(dt) end
		for _, obj in ipairs(objects) do
			local ent = not obj.removed and obj.ent
			if ent and ent.do_custom and ent.state ~= "die" then ent.do_custom(ent, dt) end
		end
		if each then each() end
	end
end
local function run_until(cond, max)
	local waited = 0
	while not cond() and waited < max do
		run(0.1)
		waited = waited + 0.1
	end
	return cond()
end
local function live_objects(name)
	local out = {}
	for _, obj in ipairs(objects) do
		if not obj.removed and (not name or obj.name == name) then out[#out + 1] = obj end
	end
	return out
end
local function boss() local f = YK.fight() return f and f.boss:get_luaentity() end
local NODE_LAVA = L.NODE
local function lava_count(filter)
	local n = 0
	for k, name in pairs(world) do
		if name == NODE_LAVA then
			local x, y, z = k:match("^(-?%d+),(-?%d+),(-?%d+)$")
			if not filter or filter(tonumber(x), tonumber(y), tonumber(z)) then n = n + 1 end
		end
	end
	return n
end
local path_set = {}
for _, c in ipairs(D.path) do path_set[c.x .. "," .. c.z] = true end
for _, sh in ipairs(D.shelves) do
	if sh.kind == "path" then for _, c in ipairs(sh.cells) do path_set[c.x .. "," .. c.z] = true end end
end
local function off_path(x, _, z) return not path_set[x .. "," .. z] end
local function said(text, since)
	for _, l in ipairs(lines) do
		if l[2] == text and (not since or l[3] >= since) then return true end
	end
	return false
end
local function said_like(pattern, since)
	for _, l in ipairs(lines) do
		if l[2]:find(pattern) and (not since or l[3] >= since) then return l[2] end
	end
	return nil
end
local function at(u, v, dy) local x, z = N.hall_xz(H, u, v) return {x = x, y = P + (dy or 0) - 0.5, z = z} end
local BEACH = {x = D.beach.x, y = D.beach.y - 0.45, z = D.beach.z}
local COIN = "grug_mobs:branded_coin"
local function offer(p) return nodes[A.NODE].on_rightclick(D.node, {name = A.NODE}, p, ItemStack(COIN .. " 40")) end
local function damage_of(p, since)
	local total = 0
	for i = since or 1, #p.reasons do total = total + (p.reasons[i].from - p.reasons[i].to) end
	return total
end
local function debt(name) return (YK.fight().debt[name] or 0) end
local function hurt_boss(share)
	local b = boss()
	b.health = b.hp_max * share
end

-- The group: four on the plateau (two of the Throng: either faction), one on the beach.
local alice = new_player("alice", at(0, 0, 2), "accord")   -- the crown
local bryn = new_player("bryn", at(7, 3, 1), "throng")      -- the middle ring
local cara = new_player("cara", at(-14, 0, 0), "throng")    -- the rim, beach side (radius 16 since Round 91.1)
local dov = new_player("dov", at(0, 14, 0), "accord")       -- the rim, a side
local kai = new_player("kai", BEACH, "accord")              -- the beach
for _, p in ipairs({alice, bryn, cara, dov, kai}) do join(p) end
local GROUP = {alice, bryn, cara, dov}
local START = {alice = at(0, 0, 2), bryn = at(7, 3, 1), cara = at(-14, 0, 0), dov = at(0, 14, 0)}
local function regroup()
	for _, p in ipairs(GROUP) do
		revive(p, START[p.name])
		local here = false
		for _, q in ipairs(connected) do if q == p then here = true end end
		if not here then join(p) end
	end
end

-- An attempt up to the fight's start (the intro over).
local function summon_fight(who)
	regroup()
	lines = {}
	local s = offer(who or alice)
	eq(s:get_count(), 0, "the offering takes the coins")
	run(A.WARNING + 0.8)
	eq(A.state(), "fight", "the closure starts the fight")
	return boss()
end
local function to_fight_start()
	run(Y.RISE + Y.SURPRISE + 0.2)
end
-- The fight's own clock (seconds since the surprise ended).
local function fight_t() return L.now() - YK.fight().t0 end
-- Steps until fight time t (the kit's gap and gates may add a step or two).
local function until_fight(t) local left = t - fight_t() if left > 0 then run(left) end end
local function wipe()
	for _, p in ipairs(GROUP) do if not p.dead then die(p) end end
	run(1.2)
	run(clip_sink or 3.2)
	run(A.PATH_DRAIN + 1)
end

-- ==== B: the definitions ================================================================
do
	local def = defs[YK.NAME]
	check(def ~= nil, "B Yokehorn is registered")
	eq(def.mesh, "grug_mobs_nether_boss.b3d", "B his mesh")
	eq(def.textures[1][1], "grug_mobs_nether_boss.png", "B his skin")
	eq(def.visual_size.x, 1 / 1.4, "B the handover's size over the elite's 1.4")
	local box = {-1.5, 0, -1.45, 1.5, 4.85, 1.45}
	for i = 1, 6 do check(abs(def.collisionbox[i] * 1.4 - box[i]) < 1e-9, "B the collision box " .. i) end
	eq(def.selectionbox.rotate, true, "B the selection turns with him")
	eq(def._grug_tier, "elite", "B an elite")
	eq(def._grug_fixed_level, 70, "B level 70")
	eq(HP[YK.NAME], 97308, "B his health 97,308 (an elite's at 70 x 9), not scaled by the roster")
	eq(HP[YK.BAILIFF], 3134, "B a Bailiff's health 3,134 (a level-65 ordinary creature)")
	eq(def._grug_no_leash, true, "B no leash: a sealed fight never resets")
	eq(def._grug_unsaved, true, "B never saved")
	eq(def.lava_damage, 0, "B his lava does not hurt him")
	check((def.glow or 0) > 0, "B he glows on the dark plateau")
	eq(entities[YK.NAME]._grug_no_tint, true, "B no elite tint on the painted skin")
	eq(def.animation.die_start, 723, "B the death clip")
	eq(def.animation.punch_start, 196, "B the swing is his ordinary attack")
	local bd = defs[YK.BAILIFF]
	eq(bd.mesh, "grug_mobs_nether_imp.b3d", "B the Bailiff is the Wickling's body")
	eq(bd.textures[1][1], "grug_mobs_nether_bailiff.png", "B ... with its own texture")
	eq(bd._grug_fixed_level, 65, "B ... level 65")
	eq(bd.lava_damage, 0, "B ... out of the lake unhurt")
	check((bd.glow or 0) > 0, "B ... and glows")
	eq(#bd.drops, 0, "B ... no coin")
	for _, f in ipairs({"grug_mobs_nether_boss.png", "grug_mobs_nether_boss_lit.png",
			"grug_mobs_nether_bailiff.png", "grug_mobs_item_branded_coin.png"}) do
		local h = io.open(repo .. "/mods/ENTITIES/grug_mobs/textures/" .. f, "rb")
		check(h ~= nil, "B texture " .. f)
		if h then h:close() end
	end
	local want = {"rise", "dive65", "dive30", "paid", "foreclose", "sweep", "pour", "yoke", "collect"}
	for i, sid in ipairs(want) do eq(KIT.skills[i] and KIT.skills[i].id, sid, "B the kit's skill " .. i) end
	eq(KIT.gap, Y.GAP, "B the kit's gap")
	eq(KIT.skills[4].armed, true, "B the window is an armed skill")
	-- the kit's assertion: one kind per skill
	local ok = pcall(grug_mobs.boss_kit, "test:none", {}, {skills = {{id = "x", every = 1, armed = true}}})
	eq(ok, false, "B a skill both timed and armed is refused")
	ok = pcall(grug_mobs.boss_kit, "test:none2", {}, {skills = {{id = "y"}}})
	eq(ok, false, "B a skill of no kind is refused")
	for sid, kind in pairs({nether_debt = "debuff", nether_pour = "debuff", nether_sealed = "neutral",
			nether_paying = "neutral"}) do
		eq(icons.kind_of(sid), kind, "B the status " .. sid)
	end
	local played = read("mods/ENTITIES/grug_mobs/yokehorn.lua")
	for effect in played:gmatch('particles%.play%("([%w_]+)"') do
		check(catalogue.registered(effect) ~= nil, "B the effect " .. effect .. " is in the catalogue")
	end
	-- the clips lie inside the handover's frames (0-767)
	for cname, c in pairs(YK.CLIPS) do
		check(c.x >= 0 and c.y <= 767 and c.x < c.y, "B the clip " .. cname)
	end
end

-- ==== I: the summoning ==================================================================
local column_seen, clip_sink
do
	regroup()
	offer(alice)
	run(A.WARNING + 0.8, 0.1, function()
		if A.state() == "fight" and not column_seen then
			column_seen = true
		end
	end)
	eq(A.state(), "fight", "I the fight begins at the closure")
	local f = YK.fight()
	check(f ~= nil, "I the summon made the fight")
	eq(f.roster_n, 4, "I the roster of four (either faction)")
	local b = boss()
	check(b ~= nil, "I Yokehorn is in the world")
	eq(b._grug_boss_id, A.BOSS_ID, "I ... with the ledger's id")
	for _, p in ipairs(GROUP) do
		check(p.statuses.nether_sealed ~= nil, "I " .. p.name .. " is Sealed")
	end
	eq(kai.statuses.nether_sealed, nil, "I the beach is not Sealed")
	-- the rise: no hit and no skill line through the intro; he ends on the landing
	local t0 = T
	local hp0 = {}
	for _, p in ipairs(GROUP) do hp0[p.name] = p.hp end
	local col = 0
	run(1.5)
	col = lava_count(function(x, _, z)
		for _, c in ipairs(D.column) do if c.x == x and c.z == z then return true end end
		return false
	end)
	check(col > 20, "I the column of lava rises (" .. col .. " cells at 1.5 s)")
	run(Y.RISE - 1.5 + 0.1)
	local pos = b.object:get_pos()
	local g = YK.geo()
	check(abs(pos.x - g.landing.x) < 0.01 and abs(pos.z - g.landing.z) < 0.01, "I he stands on the landing")
	check(said(YK.LINES.surprise, t0), "I the surprise's line")
	run(Y.SURPRISE + 0.2)
	for _, p in ipairs(GROUP) do eq(p.hp, hp0[p.name], "I no hit on " .. p.name .. " in the intro") end
	check(YK.fight().t0 ~= nil, "I the fight's clock runs after the surprise")
	run(1)
	eq(lava_count(function(x, _, z)
		for _, c in ipairs(D.column) do if c.x == x and c.z == z then return true end end
		return false
	end), 0, "I the column has fallen")
	eq(b.object.props.physical, true, "I he walks again (physical)")
end

-- ==== S: the sweep =======================================================================
do
	local b = boss()
	local g = YK.geo()
	-- him on the crown facing +x (yaw: +x is -pi/2 with yaw_to_dir(-sin, cos))
	b.object.pos = at(0, 0, 2)
	b.object.yaw = core.dir_to_yaw({x = 1, y = 0, z = 0})
	alice.pos, bryn.pos = at(3, 0, 2), at(-3, 0, 2)         -- in front, behind
	cara.pos, dov.pos = at(0, 9, 1), at(7.5, 0, 1)           -- far, beyond reach
	local f = YK.fight()
	local since = #lines
	local h = {alice = #alice.reasons, bryn = #bryn.reasons, cara = #cara.reasons, dov = #dov.reasons}
	f.last.pour, f.last.yoke, f.last.collect = 1e9, 1e9, 1e9 -- the others held back here
	local t = T
	run(0.6)
	eq(grug_mobs.kit_running(b), "sweep", "S the sweep winds up with a player in reach")
	check(particles_sent > 0, "S the arc shows")
	run(Y.SWEEP_WINDUP + 0.1)
	eq(damage_of(alice, h.alice + 1), floor(Y.SWEEP_SHARE * POOL + 0.5), "S 45 % in the arc")
	eq(damage_of(bryn, h.bryn + 1), 0, "S nothing behind him")
	eq(damage_of(cara, h.cara + 1), 0, "S nothing far away")
	eq(damage_of(dov, h.dov + 1), 0, "S nothing beyond his reach")
	eq(debt("alice"), Y.DEBT_HIT, "S debt +2 for the hit")
	check(alice.statuses.nether_debt and alice.statuses.nether_debt.value == 2, "S the debt status shows 2")
	-- not again within its 10 s
	run(5)
	eq(damage_of(alice, h.alice + 2), 0, "S no second sweep within 10 s")
	-- nobody in reach: none
	alice.pos = at(-8, 0, 0)
	run(6)
	check(grug_mobs.kit_running(b) ~= "sweep", "S no sweep without a player in reach")
	eq(pushes, 0, "S no push")
	f.last.sweep = 1e9
end

-- ==== P: the pour ========================================================================
local function reset_clocks(f, keep)
	for _, s in ipairs({"sweep", "pour", "yoke", "collect"}) do
		if s ~= keep then f.last[s] = 1e9 end
	end
end
do
	local f = YK.fight()
	local b = boss()
	for _, p in ipairs(GROUP) do p.reasons = {} end
	f.debt = {}
	reset_clocks(f, "pour")
	f.last.pour = nil
	-- spread out: each alone on the rim's quarters
	alice.pos, bryn.pos, cara.pos, dov.pos = at(14, 3, 0), at(-3, 14, 0), at(-14, 0, 0), at(3, -14, 0)
	b.object.pos = at(0, 0, 2)
	until_fight(Y.POUR_FIRST)
	run(0.6)
	local marked = {}
	for _, p in ipairs(GROUP) do if p.statuses.nether_pour then marked[#marked + 1] = p end end
	eq(#marked, 2, "P phase 1 marks two players")
	f.last.pour = 1e9
	local text = said_like("^Yokehorn points the axe at ")
	check(text ~= nil, "P the line names them: " .. tostring(text))
	eq(#live_objects(YK.MARK), 2, "P a ring attached to each")
	for _, m in ipairs(live_objects(YK.MARK)) do check(m.parent ~= nil, "P the ring is attached") end
	local lava0 = lava_count(off_path)
	run(Y.POUR_MARK)
	eq(#live_objects(YK.MARK), 0, "P the rings go when the lava falls")
	for _, p in ipairs(marked) do
		eq(damage_of(p), floor(Y.POUR_SHARE * POOL + 0.5), "P alone: 30 % on " .. p.name)
		eq(debt(p.name), Y.DEBT_HIT, "P ... and debt")
	end
	run(0.5)
	local lava1 = lava_count(off_path)
	check(lava1 > lava0, "P the lava falls and flows (" .. lava1 .. " cells)")
	run(L.FLOW_LIFE + 3)
	eq(lava_count(off_path), 0, "P the flow drains after its life")
	-- an ignored mark: the carrier stands with another player
	for _, p in ipairs(GROUP) do p.reasons, p.hp = {}, POOL end
	alice.pos, bryn.pos = at(-5, 0, 1), at(-5, 1, 1)
	cara.pos, dov.pos = at(5, 0, 1), at(5, 1, 1)
	local LETHAL, PLAIN = floor(Y.POUR_CROWD_SHARE * POOL + 0.5), floor(Y.POUR_SHARE * POOL + 0.5)
	local partner = {alice = bryn, bryn = alice, cara = dov, dov = cara}
	for _, variant in ipairs({"c", "a"}) do
		for _, p in ipairs(GROUP) do p.reasons, p.hp = {}, POOL end
		YK.set_pour(variant)
		f.last.pour = fight_t() - 100
		run(0.6)
		f.last.pour = 1e9
		local carrier = {}
		for _, p in ipairs(GROUP) do carrier[p.name] = p.statuses.nether_pour ~= nil end
		run(Y.POUR_VARIANTS[variant].mark + 0.2)
		for _, p in ipairs(GROUP) do
			local d = damage_of(p)
			local want
			if variant == "c" then
				-- the carrier beside another: 80 %; a bystander in the splash: 30 %
				want = carrier[p.name] and LETHAL or (carrier[partner[p.name].name] and PLAIN or 0)
			else
				-- every one in a shared splash: 80 %
				want = (carrier[p.name] or carrier[partner[p.name].name]) and LETHAL or 0
			end
			eq(d, want, "P variant " .. variant .. " in a crowd on " .. p.name .. (carrier[p.name] and
				" (carrier)" or ""))
		end
		run(L.FLOW_LIFE + 3)
	end
	YK.set_pour(nil)
	-- a carrier who dies or logs out mid-mark: the mark goes, no lava
	for _, p in ipairs(GROUP) do revive(p) end
	alice.pos, bryn.pos, cara.pos, dov.pos = at(14, 3, 0), at(-3, 14, 0), at(-14, 0, 0), at(3, -14, 0)
	f.last.pour = fight_t() - 100
	run(0.6)
	local carriers = {}
	for _, p in ipairs(GROUP) do if p.statuses.nether_pour then carriers[#carriers + 1] = p end end
	eq(#carriers, 2, "P two marked again")
	f.last.pour = 1e9
	local lava_before = lava_count(off_path)
	die(carriers[1])
	leave(carriers[2])
	run(Y.POUR_MARK + 0.5)
	eq(#live_objects(YK.MARK), 0, "P the marks of the dead and the gone are dropped")
	eq(lava_count(off_path), lava_before, "P ... and no lava falls for them")
	eq(carriers[1].statuses.nether_pour, nil, "P the dead carrier's status went")
	eq(debt(carriers[1].name), 0, "P his debt went with him")
	join(carriers[2])
	eq(A.roster()[carriers[2].name], nil, "P the one who logged out is off the roster")
end

-- ==== the attempt so far ends; a new one for the rest ====================================
wipe()
eq(A.state(), "idle", "a wipe makes the altar idle")

-- ==== Y: the yoke ========================================================================
do
	summon_fight()
	to_fight_start()
	local f = YK.fight()
	local b = boss()
	reset_clocks(f, "yoke")
	f.last.yoke = nil
	-- him on the rim's beach side facing the altar; the farthest player at the far rim,
	-- one player across the line between
	-- (all on the rim of radius 16, 11.5 .. 16: Round 91.1)
	b.object.pos = at(-13, 0, 0)
	alice.pos = at(13, 0, 0)        -- the farthest: the line runs the axis
	bryn.pos = at(0, 0.6, 2)        -- on the line (the crown)
	cara.pos = at(-8, 11, 0)        -- aside
	dov.pos = at(-12, -5, 0)
	until_fight(Y.YOKE_FIRST)
	run(0.6)
	eq(grug_mobs.kit_running(b), "yoke", "Y the yoke winds up")
	check(said_like("^Yokehorn lowers the yoke toward alice"), "Y the line names the farthest")
	local h0 = #bryn.reasons
	local lava0 = lava_count(off_path)
	local carried
	local c0 = #carries
	local from = copy(bryn.pos)
	run(Y.YOKE_WINDUP + 2.5)
	for i = c0 + 1, #carries do
		if carries[i].ent._rider == "bryn" then carried = carries[i] end
	end
	eq(damage_of(bryn, h0 + 1), floor(Y.YOKE_SHARE * POOL + 0.5), "Y 50 % to the player passed")
	eq(debt("bryn"), Y.DEBT_HIT, "Y ... debt +2")
	check(carried ~= nil and carried.name == "grug_mobs:nether_draw_carrier", "Y ... carried aside by CAST's carrier")
	if carried then
		local e = carried.ent
		check(e._to ~= nil and A.on_plateau({x = e._to.x, y = e._to.y + 0.5 - 0.5, z = e._to.z}),
			"Y ... toward a point on the plateau")
		local dx, dz = e._to.x - from.x, e._to.z - from.z
		check(sqrt(dx * dx + dz * dz) <= Y.YOKE_THROW + 0.01, "Y ... at most 3 nodes")
	end
	eq(pushes, 0, "Y no push_player: the carrier moves him")
	eq(damage_of(cara), 0, "Y nothing aside the line")
	local furrow = lava_count(off_path) - lava0
	check(furrow >= 10, "Y the furrow lies behind him (" .. furrow .. " cells)")
	check(f.furrow and f.furrow > 0, "Y the furrow went through the session")
	local tells = plays.yokehorn_furrow or 0
	run(Y.FURROW_LIFE + 1)
	eq(lava_count(off_path), 0, "Y the furrow is gone after its life")
	eq((plays.yokehorn_furrow or 0), 3, "Y the furrow's motes over its life (3 lines, " .. tells .. " at once)")
	-- a line that would leave the plateau stops at its edge (room and floor)
	b.object.pos = at(0, -14, 0)
	local line = grug_mobs.kit_line(b, {x = b.object.pos.x, y = P, z = b.object.pos.z - 30},
		{width = Y.YOKE_WIDTH, height = 4.85, max = 40, room = function() return YK.geo().room end,
		floor = function() return YK.geo().cells end})
	check(line.stop ~= "max" and line.length < 4, "Y a line toward the lake stops at the plateau's edge (" ..
		line.stop .. ", " .. line.length .. ")")
end

-- ==== C: collection ======================================================================
do
	local f = YK.fight()
	local b = boss()
	for _, p in ipairs(GROUP) do revive(p, START[p.name]) end
	reset_clocks(f, "collect")
	f.last.collect = nil
	f.debt = {alice = 10, bryn = 0, cara = 3}
	YK.add_debt("dov", 1)
	b.object.pos = at(-14, 3, 0)
	until_fight(Y.COLLECT_FIRST)
	run(0.6)
	eq(grug_mobs.kit_running(b), "collect", "C the count runs")
	check(said(YK.LINES.collect), "C the collection's line")
	local skins = {}
	run(Y.COLLECT_WINDUP + 0.1, 0.1, function() skins[b.skin or "?"] = true end)
	check(skins["grug_mobs_nether_boss_lit.png"] and skins["grug_mobs_nether_boss.png"], "C the brand flickers")
	local pts = function(n) return floor(n * Y.COLLECT_SHARE[1] * POOL + 0.5) end
	eq(damage_of(alice), pts(10), "C 10 stacks: 3 % each")
	eq(damage_of(bryn), 0, "C no debt, nothing")
	eq(damage_of(cara), pts(3), "C 3 stacks")
	eq(damage_of(dov), pts(1), "C 1 stack")
	local r = alice.reasons[#alice.reasons].reason
	eq(r.type, "set_hp", "C no armour: a set_hp (a shield soaks it)")
	eq(r.custom_type, YK.COLLECT_TYPE, "C ... its own type")
	eq(debt("alice"), 10, "C the debt is kept")
	eq(b.skin, "grug_mobs_nether_boss.png", "C the plain skin after")
	eq(Y.collection(20, 3, POOL), floor(20 * 0.04 * POOL + 0.5), "C phase 3: 4 % a stack")
	eq(Y.next_at("collect", 3, 100), 120, "C phase 3: every 20 s")
end

-- ==== W: payment and the window ==========================================================
do
	local f = YK.fight()
	local b = boss()
	reset_clocks(f)
	for _, p in ipairs(GROUP) do p.reasons = {} end
	f.debt = {alice = 9, bryn = 5, cara = 9}
	for n in pairs(f.debt) do YK.add_debt(n, 0) end
	local altar = D.node
	local beside = {x = altar.x - 1, y = altar.y - 0.5, z = altar.z + 1}
	b.object.pos = at(-8, 0, 0)
	-- under two seconds: nothing
	alice.pos = copy(beside)
	run(1.2)
	check(alice.statuses.nether_paying ~= nil, "W the Paying status beside the altar")
	alice.pos = at(0, 0, 2)
	run(1.5)
	eq(debt("alice"), 9, "W stepping away before two seconds pays nothing")
	eq(alice.statuses.nether_paying, nil, "W ... the status goes")
	-- lava under the feet: no payment (and, since Round 91.1 ruling 11, no debt for the lava)
	local cell = {x = floor(beside.x + 0.5), y = floor(beside.y + 0.5), z = floor(beside.z + 0.5)}
	set(cell.x, cell.y, cell.z, NODE_LAVA)
	bryn.pos = copy(beside)
	run(2.6)
	check(debt("bryn") == 5 and bryn.statuses.nether_paying == nil,
		"W lava under the feet: no payment, and no debt for the lava (" .. debt("bryn") .. ")")
	set(cell.x, cell.y, cell.z, "air")
	f.debt.bryn = 5
	-- five stacks: paid, no window
	run(2.6)
	eq(debt("bryn"), 0, "W two seconds beside the altar pay every stack")
	check(grug_mobs.kit_running(b) ~= "paid", "W under eight stacks: no window")
	bryn.pos = at(0, 5, 1)
	-- nine stacks: the window
	alice.pos = copy(beside)
	run(2.6)
	eq(debt("alice"), 0, "W alice pays nine")
	run(0.3)
	eq(grug_mobs.kit_running(b), "paid", "W eight or more: the window opens")
	check(said(YK.LINES.window), "W the window's line")
	eq(b.skin, "grug_mobs_nether_boss_lit.png", "W the lit brand")
	-- the damage factor in the window
	local hp = b.health
	entities[YK.NAME].on_punch(b, alice, 1, {}, nil, 100)
	eq(hp - b.health, C.armor(80, Y.WINDOW_FACTOR), "W he takes 1.5 x in the window")
	-- an outsider's hit does nothing
	hp = b.health
	entities[YK.NAME].on_punch(b, kai, 1, {}, nil, 100)
	eq(b.health, hp, "W a hit from off the plateau does nothing")
	run(Y.WINDOW_TIME + 0.2)
	check(grug_mobs.kit_running(b) ~= "paid", "W the window ends after five seconds")
	eq(b.skin, "grug_mobs_nether_boss.png", "W the plain skin back")
	hp = b.health
	entities[YK.NAME].on_punch(b, alice, 1, {}, nil, 100)
	eq(hp - b.health, 80, "W ... and the plain damage")
	-- a second payment of nine within 20 s: paid, no window
	alice.pos = at(0, 0, 2)
	cara.pos = copy(beside)
	run(2.6)
	eq(debt("cara"), 0, "W cara pays")
	run(0.5)
	check(grug_mobs.kit_running(b) ~= "paid", "W no second window within 20 s")
	cara.pos = START.cara
	check(Y.window_ok(8, 100, 79) and not Y.window_ok(8, 100, 81) and not Y.window_ok(7, 100, nil),
		"W the window's rule (8 stacks, 20 s apart)")
end

-- ==== D: the dives and the Bailiffs ======================================================
do
	local f = YK.fight()
	local b = boss()
	reset_clocks(f)
	for _, p in ipairs(GROUP) do revive(p, START[p.name]) end
	f.debt = {cara = 6, alice = 2}
	for n in pairs(f.debt) do YK.add_debt(n, 0) end
	b.object.pos = at(-6, 0, 1)
	local lava0 = lava_count(off_path)
	hurt_boss(0.64)
	run(0.3)
	eq(grug_mobs.kit_running(b), "dive65", "D at 65 % he wades in")
	check(said(YK.LINES.dive), "D the dive's line")
	check(run_until(function() return b.object.props.is_visible == false end, Y.WADE + 1), "D hidden")
	local fired = T
	run(0.3)
	eq(b.object.props.pointable, false, "D untargetable")
	local hp = b.health
	entities[YK.NAME].on_punch(b, alice, 1, {}, nil, 100)
	eq(b.health, hp, "D no damage while under")
	local flood = lava_count(off_path) - lava0
	check(flood >= 80, "D two quarters of the rim flood (" .. flood .. " cells)")
	eq(f.phase, 2, "D phase 2")
	local bailiffs = live_objects(YK.BAILIFF)
	eq(#bailiffs, Y.bailiff_wave(4, 0), "D two Bailiffs for a roster of four")
	check(said(YK.LINES.bailiffs), "D the Bailiffs' line")
	for _, o in ipairs(bailiffs) do
		eq(o.ent._yk_attempt, A.attempt(), "D a Bailiff carries the attempt")
		eq(o.ent._grug_boss_summon, A.BOSS_ID, "D ... and his id (a hit makes a participant)")
	end
	run(1.2)
	for _, o in ipairs(bailiffs) do
		eq(o.ent.attack, cara, "D a Bailiff goes for the most indebted (cara)")
	end
	-- the heave beside the most indebted, then the breach there
	local h0 = {}
	for _, p in ipairs(GROUP) do h0[p.name] = #p.reasons end
	run(fired + Y.HEAVE_AT + 0.3 - T)
	check(said_like("^The lake heaves beside cara"), "D the lake heaves beside cara")
	run(fired + Y.DIVE_TIME + 0.3 - T)
	eq(b.object.props.is_visible, true, "D he breaches")
	local bp = b.object:get_pos()
	local cu = Y.breach_point(D, START.cara)
	check(abs(bp.x - cu.x) < 0.01 and abs(bp.z - cu.z) < 0.01, "D ... at the rim point toward cara")
	eq(damage_of(cara, h0.cara + 1) >= floor(Y.BREACH_SHARE * POOL + 0.5), true, "D the breach hits cara")
	eq(damage_of(dov, h0.dov + 1), 0, "D ... not dov across the plateau")
	local away
	for i = 1, #carries do
		local e = carries[i].ent
		if e._rider == "cara" then away = e end
	end
	check(away ~= nil and A.on_plateau(away._to), "D ... and carries her away on the plateau")
	run(Y.BREACH_CLIP + 0.2)
	check(grug_mobs.kit_running(b) ~= "dive65", "D the dive is over")
	run(Y.FLOOD_TIME)
	eq(lava_count(off_path), 0, "D the floods drained")
	-- a Bailiff's hit is debt; its death pays four stacks round it
	f.debt.cara = 9
	for _, fn in ipairs(on_punchplayer) do fn(cara, bailiffs[1]) end
	cara.hp = cara.hp - 50
	run(0.1)
	eq(debt("cara"), 10, "D a Bailiff's hit that landed: +1")
	for _, fn in ipairs(on_punchplayer) do fn(cara, b.object) end
	cara.hp = cara.hp - 50
	run(0.1)
	eq(debt("cara"), 11, "D his swing that landed: +1")
	for _, fn in ipairs(on_punchplayer) do fn(cara, b.object) end
	run(0.1)
	eq(debt("cara"), 11, "D a dodged swing: no debt")
	cara.dodge = true
	local h_before = cara.hp
	YK.hurt(b, cara, Y.SWEEP_SHARE)
	eq(cara.hp, h_before, "D a dodged skill hit takes nothing")
	eq(debt("cara"), 11, "D ... and adds no debt")
	cara.dodge = nil
	local one = bailiffs[1].ent
	cara.pos = copy(bailiffs[1].pos)
	one.health, one.state = 0, "die"
	one.on_die(one, bailiffs[1]:get_pos())
	eq(debt("cara"), 7, "D a dying Bailiff beside her pays four stacks")
	bailiffs[1].removed = true
	-- the next wave after 40 s: by roster, never more than four alive
	for n = 1, 10 do
		eq(Y.bailiff_wave(n, 0), ({1, 1, 1, 2, 2, 3, 3, 4, 4, 4})[n], "D a wave for a roster of " .. n)
	end
	eq(Y.bailiff_wave(10, 3), 1, "D ten players, three alive: one more")
	eq(Y.bailiff_wave(10, 4), 0, "D ... four alive: none")
	f.roster_n = 10
	run(Y.BAILIFF_EVERY + 1)
	eq(#live_objects(YK.BAILIFF), 4, "D with ten on the roster, at most four alive")
	-- phase 2's pour: three
	reset_clocks(f, "pour")
	f.last.pour = fight_t() - 100
	for _, p in ipairs(GROUP) do revive(p, START[p.name]) end
	run(Y.GAP + 0.6)
	local marked = 0
	for _, p in ipairs(GROUP) do if p.statuses.nether_pour then marked = marked + 1 end end
	eq(marked, 3, "D phase 2 marks three")
	run(Y.POUR_MARK + L.FLOW_LIFE + 2)
	-- the second dive: phase 3, no yoke, three marked
	for _, p in ipairs(GROUP) do revive(p, START[p.name]) end
	hurt_boss(0.29)
	run_until(function() return f.phase == 3 and not f.hidden and grug_mobs.kit_running(b) == nil end, 30)
	eq(f.phase, 3, "D at 30 %: phase 3")
	eq(Y.next_at("yoke", 3, 0), nil, "D phase 3 has no yoke")
	for _, p in ipairs(GROUP) do revive(p, START[p.name]) end
	reset_clocks(f, "pour")
	f.last.pour = fight_t() - 100
	run(Y.GAP + 0.6)
	marked = 0
	for _, p in ipairs(GROUP) do if p.statuses.nether_pour then marked = marked + 1 end end
	eq(marked, 3, "D phase 3 marks three of four (Round 91.1 ruling 11: at most three)")
	run(Y.POUR_MARK + 0.3)
end

-- ==== K: the kill ==========================================================================
do
	local f = YK.fight()
	local b = boss()
	local attempt = A.attempt()
	for _, p in ipairs(GROUP) do
		revive(p, START[p.name])
		hit_hook(p, b)
	end
	settled = {}
	b.health = 0
	b.state = "die"
	grug_mobs.settle_mob_death(b)
	b.on_die(b, b.object:get_pos())
	eq(#settled, 4, "K the settle credits the roster")
	eq(A.state(), "clearing", "K the altar clears")
	eq(YK.fight(), nil, "K the fight is gone")
	eq(#live_objects(YK.BAILIFF), 0, "K the Bailiffs are removed")
	eq(#live_objects(YK.MARK), 0, "K no ring left")
	for _, p in ipairs(GROUP) do
		for _, sid in ipairs({"nether_debt", "nether_sealed", "nether_pour", "nether_paying"}) do
			eq(p.statuses[sid], nil, "K " .. p.name .. " keeps no " .. sid)
		end
	end
	eq(b.object.removed, nil, "K the dying body plays its death (not removed by the clear)")
	check(b.died_anim, "K ... the death clip")
	run(A.PATH_DRAIN + 1)
	eq(lava_count(), 0, "K no lava left")
	eq(A.state(), "idle", "K idle")
	b.object:remove()
	-- a stray Bailiff of that attempt removes itself
	local stray = core.add_entity(at(0, 16, 0), YK.BAILIFF)
	stray.ent._yk_attempt = attempt
	run(0.2)
	eq(stray.removed, true, "K a Bailiff of an ended attempt removes itself")
end

-- ==== E: the foreclosure =================================================================
do
	summon_fight()
	to_fight_start()
	local f = YK.fight()
	local b = boss()
	reset_clocks(f)
	b.object.pos = at(-8, 0, 0)
	f.t0 = f.t0 - Y.FORECLOSE_AT
	run(0.6)
	eq(grug_mobs.kit_running(b), "foreclose", "E at 9:00 he forecloses")
	check(said(YK.LINES.foreclose), "E the foreclosure's line")
	local function on(list)
		local set_ = {}
		for _, c in ipairs(list) do set_[key(c.x, c.y, c.z)] = true end
		return function(x, y, z) return set_[key(x, y, z)] == true end
	end
	local g = YK.geo()
	run(Y.FORECLOSE_WINDUP + 0.3)
	check(lava_count(on(g.rim)) >= #g.rim - 4, "E the rim floods (" .. lava_count(on(g.rim)) .. " of " .. #g.rim .. ")")
	eq(lava_count(on(g.crown)), 0, "E ... the crown not yet")
	run(Y.FORECLOSE_STEP)
	check(lava_count(on(g.middle)) >= #g.middle - 4, "E the middle ring 10 s later")
	run(Y.FORECLOSE_STEP)
	check(lava_count(on(g.crown)) >= #g.crown - 4, "E the crown 10 s after that")
	-- every cell a roster player can stand on (the arena's `stand`: the plateau, its six
	-- shelves, the landing) is lava now, but the altar's own
	local dry = 0
	local ground = {}
	for _, c in ipairs(D.plateau) do ground[#ground + 1] = c end
	for _, c in ipairs(D.landing) do ground[#ground + 1] = c end
	for _, sh in ipairs(D.shelves) do
		if sh.kind == "plateau" then for _, c in ipairs(sh.cells) do ground[#ground + 1] = c end end
	end
	for _, c in ipairs(ground) do
		if name_at(c.x, c.y, c.z) ~= NODE_LAVA and not (c.x == D.node.x and c.z == D.node.z) then
			dry = dry + 1
		end
	end
	eq(dry, 0, "E by the crown's wave every stand cell (" .. #ground .. ", the shelves and landing too) is lava")
	local live = L.stats and select(3, L.stats()) or 0
	check(live <= L.MAX_LIVE, "E inside LAVA's bound (" .. tostring(live) .. " live)")
	f.last.pour = fight_t() - 100
	run(1)
	eq(next(f.marks), nil, "E no pour after the foreclosure")
	run(30)
	check(lava_count(on(g.rim)) >= #g.rim - 4, "E the lava stays until the attempt ends")
	wipe()
	eq(lava_count(), 0, "E the wipe drains it")
	eq(A.state(), "idle", "E idle")
end

-- ==== X: a wipe in each phase; two attempts in a row =====================================
for phase = 1, 3 do
	summon_fight()
	to_fight_start()
	local f = YK.fight()
	local b = boss()
	reset_clocks(f)
	local function settled_dive(want)
		return function() return f.phase == want and not f.hidden and grug_mobs.kit_running(b) == nil end
	end
	if phase >= 2 then hurt_boss(0.64) run_until(settled_dive(2), 30) end
	if phase >= 3 then hurt_boss(0.29) run_until(settled_dive(3), 30) end
	eq(f.phase, phase, "X in phase " .. phase)
	local before = deactivate_calls
	local since = T
	for _, p in ipairs(GROUP) do die(p) end
	run(1.2)
	eq(A.state(), "clearing", "X phase " .. phase .. ": the wipe")
	check(said(YK.LINES.sink, since), "X ... he sinks, counting")
	eq(b.object.removed, nil, "X ... through the sink clip")
	run(3.2)
	eq(b.object.removed, true, "X ... then he is gone")
	run(A.PATH_DRAIN + 1)
	eq(A.state(), "idle", "X phase " .. phase .. ": idle")
	eq(lava_count(), 0, "X phase " .. phase .. ": no lava")
	eq(#live_objects(YK.NAME) + #live_objects(YK.BAILIFF) + #live_objects(YK.MARK), 0,
		"X phase " .. phase .. ": no boss, Bailiff or ring")
	for _, p in ipairs(GROUP) do
		for _, sid in ipairs({"nether_debt", "nether_sealed", "nether_pour", "nether_paying"}) do
			eq(p.statuses[sid], nil, "X phase " .. phase .. ": " .. p.name .. " keeps no " .. sid)
		end
	end
	eq(YK.fight(), nil, "X phase " .. phase .. ": no fight state")
	check(deactivate_calls > before, "X the removal deactivated him")
end

-- ==== R: a roster player leaves mid-skill; the Pour's alternative =======================
do
	summon_fight()
	to_fight_start()
	local f = YK.fight()
	local b = boss()
	reset_clocks(f, "pour")
	b.object.pos = at(16, 0, 0)
	-- the design's variant (b): a 4 s mark, 30 % in a crowd too
	YK.set_pour("b")
	alice.pos, bryn.pos = at(-5, 0, 1), at(-5, 1, 1)
	cara.pos, dov.pos = at(5, 0, 1), at(5, 1, 1)
	f.last.pour = fight_t() - 100
	run(0.6)
	f.last.pour = 1e9
	for _, p in ipairs(GROUP) do
		if p.statuses.nether_pour then
			check(abs(p.statuses.nether_pour.duration - Y.POUR_VARIANTS.b.mark) < 0.2,
				"R variant b: the countdown shows 4 s on " .. p.name)
		end
	end
	run(Y.POUR_VARIANTS.c.mark + 0.1)
	eq(#live_objects(YK.MARK), 2, "R variant b: the mark is still on at 3 s")
	run(Y.POUR_VARIANTS.b.mark - Y.POUR_VARIANTS.c.mark + 0.4)
	for _, p in ipairs(GROUP) do
		local d = damage_of(p)
		check(d == 0 or d == floor(Y.POUR_SHARE * POOL + 0.5), "R variant b: 30 % in a crowd on " ..
			p.name .. " (" .. d .. ")")
	end
	YK.set_pour(nil)
	run(L.FLOW_LIFE + 2)
	-- a marked player gone from the arena alive (any teleport, found by the arena's look)
	for _, p in ipairs(GROUP) do p.reasons, p.hp = {}, POOL end
	alice.pos, bryn.pos, cara.pos, dov.pos = at(14, 3, 0), at(-3, 14, 0), at(-14, 0, 0), at(3, -14, 0)
	YK.add_debt("dov", 5)
	YK.add_debt("bryn", 5)
	f.last.pour = fight_t() - 100
	run(0.6)
	f.last.pour = 1e9
	local gone
	for _, p in ipairs(GROUP) do if p.statuses.nether_pour and not gone then gone = p end end
	check(gone ~= nil, "R a marked player")
	local lava0 = lava_count(off_path)
	gone.pos = {x = 5000, y = 10, z = 5000}
	run(1.2)
	eq(A.roster()[gone.name], nil, "R ... who left the arena is off the roster")
	for _, sid in ipairs({"nether_debt", "nether_sealed", "nether_pour", "nether_paying"}) do
		eq(gone.statuses[sid], nil, "R ... and keeps no " .. sid)
	end
	eq(f.debt[gone.name], nil, "R ... his debt went")
	run(Y.POUR_MARK)
	local fell = lava_count(off_path) - lava0
	check(fell > 0, "R the other mark still falls (" .. fell .. ")")
	check(gone.pos.x == 5000 and damage_of(gone) == 0, "R nothing falls on the one who left")
	-- a carry never ends in standing lava: it stops before the first column holding live lava
	revive(alice, at(0, 0, 2))
	local s0 = A.session()
	L.fill(s0, {L.feet(s0, 2, 0)}, L.now(), L.now() + 30)
	run(0.2)
	local c0 = #carries
	YK.throw(alice, {x = 1, z = 0}, 3)
	local e = carries[#carries] and #carries > c0 and carries[#carries].ent
	check(e and e._to.x < 1.6, "R a carry stops before standing lava (end x " .. tostring(e and e._to.x) .. ")")
	run(0.2)
	-- the breach never on or within 2.5 of the altar's node
	for _, q in ipairs({at(10, 1, 0), at(11, 0, 0), at(10, -1, 0), at(12, 0.4, 0), at(0, 0, 2)}) do
		local bp = Y.breach_point(D, q)
		local dx, dz = bp.x - D.node.x, bp.z - D.node.z
		check(dx * dx + dz * dz > 2.5 * 2.5, ("R the breach toward %.1f,%.1f clears the altar (%.2f)"):format(
			q.x, q.z, sqrt(dx * dx + dz * dz)))
	end
	-- a teleport through grug_home's hook is the same path ("teleport"): the roster's
	-- callback releases him (nether_altar.lua); a death mid-mark: P above
	wipe()
	gone.pos = START[gone.name]
end

-- ==== T: a roster player on the altar's table top (the whole-round review M1) ==========
do
	-- the table top lies 0.85 over the rim's floor: his feet in the altar's own cell
	local TOP = {x = D.node.x, y = D.node.y + 0.35, z = D.node.z}
	regroup()
	lines = {}
	alice.pos = copy(TOP)
	local m0 = alice.moves
	eq(offer(alice):get_count(), 0, "T the offering from the table top")
	run(A.WARNING + 0.8)
	eq(A.state(), "fight", "T the fight begins")
	eq(A.roster().alice, "in", "T at the closure he joins the roster")
	eq(alice.moves, m0, "T ... and is not moved to the beach")
	to_fight_start()
	local f = YK.fight()
	local b = boss()
	reset_clocks(f)
	b.object.pos = at(-8, 0, 0)
	check(A.on_plateau(alice.pos) and A.targetable(alice), "T he is on the plateau and a target")
	local in_list = false
	for _, p in ipairs(A.players()) do if p == alice then in_list = true end end
	check(in_list, "T he is in the fight's players")
	-- marked by a pour (alone in the fight: phase 3 marks at most three), and its lava keeps
	-- off the altar's columns (Round 91.1 ruling 11: the altar stays reachable)
	for _, p in ipairs({bryn, cara, dov}) do die(p) end
	f.phase = 3
	f.last.pour = fight_t() - 100
	run(Y.GAP + 0.6)
	f.last.pour = 1e9
	check(alice.statuses.nether_pour ~= nil, "T he can be marked")
	run(Y.POUR_MARK + 0.3)
	eq(name_at(D.node.x, D.node.y + 1, D.node.z), "air", "T no pour's lava over the altar (its kept columns)")
	run(Y.POUR_FLOW_LIFE + 1)
	run(Y.WINDOW_TIME + 2)
	-- the collection takes him
	for _, p in ipairs(GROUP) do revive(p) end
	alice.pos = copy(TOP)
	f.debt = {alice = 5}
	YK.add_debt("alice", 0)
	f.phase = 1
	f.last.collect = nil
	f.t0 = L.now() - Y.COLLECT_FIRST
	-- (his payment held off meanwhile: it is tested next)
	run(Y.GAP + 0.6 + Y.COLLECT_WINDUP + 0.2, 0.1, function() if f.paying.alice then f.paying.alice = L.now() end end)
	eq(damage_of(alice), floor(5 * Y.COLLECT_SHARE[1] * POOL + 0.5), "T the collection takes him")
	f.last.collect = 1e9
	-- he can pay from the table top (beside the altar, no lava under him)
	run(Y.PAY_TIME + 0.6)
	eq(debt("alice"), 0, "T he pays from the table top")
	-- the foreclosure's last wave covers the cell over the altar: he burns
	f.t0 = L.now() - Y.FORECLOSE_AT
	run(0.6)
	run(Y.FORECLOSE_WINDUP + 2 * Y.FORECLOSE_STEP + 0.6)
	eq(name_at(D.node.x, D.node.y + 1, D.node.z), NODE_LAVA, "T the foreclosure's last wave covers the altar's column")
	f.debt.alice = 3
	run(Y.PAY_TIME + 0.6)
	eq(debt("alice"), 3, "T standing in it there is standing in his lava: no payment")
	wipe()
	alice.pos = START.alice
	eq(A.state(), "idle", "T idle after")
end

-- ==== G: the boss lost; a restart's stray body ===========================================
do
	alice.coins = 0
	summon_fight()
	to_fight_start()
	local b = boss()
	local clears = 0
	local finish = A.finish
	local calls = 0
	A.finish = function(why) calls = calls + 1 return finish(why) end
	b.object:remove() -- the engine removes him (an unload, a clearobjects)
	A.finish = finish
	eq(A.state(), "clearing", "G the boss lost ends the attempt")
	check(calls >= 1, "G ... through finish('gone')")
	eq(YK.fight(), nil, "G ... and its clear ran")
	run(0.1)
	run(A.PATH_DRAIN + 1)
	eq(A.state(), "idle", "G idle")
	eq(alice.coins, 40, "G the coins go back for a boss lost")
	-- (Round 91 MINIBOSS, the follow-up of BOSS's delta review) a boss removed with no kit
	-- state (before his first kit step): the attempt still ends "gone", the coins back
	alice.coins = 0
	summon_fight()
	to_fight_start()
	local b2 = boss()
	b2.temp.grug_kit = nil
	calls = 0
	A.finish = function(why) calls = calls + 1 return finish(why) end
	b2.object:remove()
	A.finish = finish
	eq(A.state(), "clearing", "G a boss removed before his first kit step ends the attempt")
	check(calls >= 1, "G ... through finish('gone') (his on_deactivate)")
	eq(YK.fight(), nil, "G ... and its clear ran")
	run(0.1)
	run(A.PATH_DRAIN + 1)
	eq(A.state(), "idle", "G idle")
	eq(alice.coins, 40, "G the coins go back")
	-- the altar's ending flag: a clear that removes the boss re-enters finish once only
	summon_fight()
	to_fight_start()
	local count, realclear = 0, nil
	A.forget_boss()
	local f = YK.fight()
	A.register_boss({summon = function() return true end, clear = function(_, why)
		count = count + 1
		if f.boss then f.boss:remove() end -- his on_deactivate calls finish("gone") again
	end})
	A.finish("wipe")
	eq(count, 1, "G a clear that removes the boss runs once (the ending flag)")
	run(A.PATH_DRAIN + 1)
	eq(A.state(), "idle", "G idle again")
	-- back to Yokehorn's hooks: reload his file's registration
	A.forget_boss()
	A.register_boss({summon = function() return false end, clear = noop})
	-- a body left by a restart (no fight): it removes itself
	local body = core.add_entity(at(0, 0, 2), YK.NAME)
	run(0.2)
	eq(body.removed, true, "G a body of no attempt removes itself")
end

-- ==== N: the damage check (design 1.6) and the peak of particles =========================
do
	local priest, warrior = floor(0.8 * POOL + 0.5), floor(1.2 * POOL + 0.5)
	local function pts(share) return floor(share * POOL + 0.5) end
	print(("N shares of the level-60 pool %d: sweep %d, pour alone %d, pour in a crowd %d, yoke %d, " ..
		"breach %d; a Priest %d, a Warrior %d"):format(POOL, pts(Y.SWEEP_SHARE), pts(Y.POUR_SHARE),
		pts(Y.POUR_CROWD_SHARE), pts(Y.YOKE_SHARE), pts(Y.BREACH_SHARE), priest, warrior))
	check(pts(Y.YOKE_SHARE) < priest, "N the largest answerable hit (the yoke) leaves an ungeared Priest alive")
	check(pts(Y.YOKE_SHARE) + pts(Y.POUR_SHARE) >= priest, "N the yoke and a pour together kill her")
	check(pts(Y.POUR_CROWD_SHARE) >= priest and pts(Y.POUR_CROWD_SHARE) + floor(0.2 * POOL) >= POOL,
		"N an ignored pour (80 % and a second in its lava) kills a healthy neutral pool")
	for stacks = 10, 40, 10 do
		print(("N a collection of %d stacks: %d (phase 1), %d (phase 3)"):format(stacks,
			Y.collection(stacks, 1, POOL), Y.collection(stacks, 3, POOL)))
	end
	-- the peak: the sweep's arc, a yoke's rails, the heave, the breach, four pours, a wave
	particles_alive = {}
	T = T + 100
	local pos = at(0, 0, 2)
	catalogue.play("yokehorn_sweep_arc", {caster = pos, dir = {x = 1, y = 0, z = 0}, reach = 5})
	catalogue.play("yokehorn_heave", {caster = pos})
	catalogue.play("yokehorn_breach", {caster = pos})
	for _ = 1, 4 do catalogue.play("yokehorn_pour", {caster = pos}) end
	for _ = 1, 2 do catalogue.play("yokehorn_bailiff_climb", {caster = pos}) end
	for side = -1, 1, 2 do
		catalogue.play("boss_charge_line", {time = 1.5, n = 44, from = {x = -13, y = P, z = side * 1.5},
			to = {x = 13, y = P, z = side * 1.5}})
	end
	local alive = 0
	for _, t in ipairs(particles_alive) do if t > T then alive = alive + 1 end end
	print("N particles alive at the worst overlap: " .. alive)
	check(alive < 250, "N under 250 particles at the peak")
	particles_alive = {}
	catalogue.play("yokehorn_column", {caster = pos})
	catalogue.play("nether_altar_embers", {from = pos, to = {x = pos.x + 34, y = pos.y, z = pos.z}})
	check(#particles_alive <= 80, "N the column's second: " .. #particles_alive)
end

print(("R91 BOSS PORTABLE %s checks=%d failures=%d"):format(failures == 0 and "PASS" or "FAIL", checks, failures))
if failures > 0 then error(("r91_boss: %d failures"):format(failures)) end
