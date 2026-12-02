-- Round 89.2 lane ROOM portable test (LuaJIT): what a boss's skill asks of its
-- Expedition, on the real traps.lua, packs.lua, encounters.lua and boss_skills.lua and
-- the real particle path, with stubs of the engine, of a mob's body and of grug_mobs.
-- Prints "R892 ROOM PORTABLE PASS checks=<n>".
--
--   luajit tools/r892_room/portable_test.lua [REPO]
--
-- A. Outside an Expedition: every call answers nil, false or 0.
-- B. The players of a fight: on the list, alive, inside the run, in the room.
-- C. A skill's hit: the share of the run level's pool, once per `use`, the 15 s rule.
-- D. Several marked spots: overlapping rings hit once, sight, cancel, an evade, a wipe.
-- E. The mark on a player: the cue, the burst alone and with others, every way to drop it.
-- F. The floor brand: its cells on flat floor, a step and by a wall, a trap's cell and
--    mark kept, one tick a second however many, its life, a reset, a death, the run's end.
-- G. Adds of one attempt: placed, joining, counted, no reward, killed, lost, at a wipe,
--    at the boss's death and the run's end; the boss's own pack unchanged.
-- H. The sight test and Nemm's marked spot unchanged.
local repo = arg[1] or "."
local checks = 0
local function check(ok, label)
	checks = checks + 1
	if not ok then error("FAIL " .. label, 2) end
end

-- ---- The fake engine ---------------------------------------------------------------
local clock = 0
local timers = {}
local overrides = {} -- "x,y,z" -> node name
local walls = {}     -- "x,y,z" -> true: stone
local function key(p) return p.x .. "," .. p.y .. "," .. p.z end

vector = {}
function vector.new(x, y, z) return {x = x, y = y, z = z} end
function vector.copy(v) return {x = v.x, y = v.y, z = v.z} end
function vector.add(a, b)
	if type(b) == "number" then return {x = a.x + b, y = a.y + b, z = a.z + b} end
	return {x = a.x + b.x, y = a.y + b.y, z = a.z + b.z}
end
function vector.subtract(a, b)
	if type(b) == "number" then return {x = a.x - b, y = a.y - b, z = a.z - b} end
	return {x = a.x - b.x, y = a.y - b.y, z = a.z - b.z}
end
function vector.multiply(a, s) return {x = a.x * s, y = a.y * s, z = a.z * s} end
function vector.equals(a, b) return a.x == b.x and a.y == b.y and a.z == b.z end
function vector.distance(a, b)
	local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- The map: stone up to y 0 (the floor's top at 0.5), air above; a step of one node from
-- x 90 on; stone where `walls` says. From x 200 on, a box's floor below y 0: stone up to
-- y -108 (its top at -107.5).
local function node_name(pos)
	local over = overrides[key(pos)]
	if over then return over end
	if pos.x >= 200 then return pos.y <= -108 and "default:stone" or "air" end
	if pos.y <= 0 or walls[key(pos)] or (pos.x >= 90 and pos.y == 1) then return "default:stone" end
	return "air"
end
local function wall(x0, x1, y0, y1, z0, z1)
	for x = x0, x1 do for y = y0, y1 do for z = z0, z1 do walls[x .. "," .. y .. "," .. z] = true end end end
end

local particles_sent = {}
local current_effect
local entity_defs = {}
local objects = {}   -- every object made, mobs and marks
local players = {}
local callbacks = {die = {}, leave = {}, join = {}, shutdown = {}}
local mob_entities = {
	["grug_mobs:flintback"] = {attack_type = "dogfight"},
	["grug_mobs:buried_miner"] = {attack_type = "dogfight"},
	["grug_mobs:ember_wisp"] = {attack_type = "dogfight"},
}

local function new_object(pos)
	local object = {pos = vector.copy(pos), attached = nil, props = {}}
	function object.get_pos() return not object.removed and vector.copy(object.pos) or nil end
	function object.set_pos(_, p) object.pos = vector.copy(p) end
	function object.set_velocity() end
	function object.set_properties(_, props) for k, v in pairs(props) do object.props[k] = v end end
	function object.set_attach(_, parent, bone, position)
		object.attached = {parent = parent, bone = bone, position = position}
	end
	function object.get_attach() return object.attached and object.attached.parent end
	function object.remove() object.removed = true end
	function object.is_player() return false end
	objects[#objects + 1] = object
	return object
end

-- A mob's body: what packs.lua and boss_skills.lua touch of one.
local function new_body(pos, name, data)
	local ent = {name = name, state = "stand", temp = {}, health = 100, hp_max = 100, reach = 3,
		attack_type = "dogfight", view_range = 16}
	for field, value in pairs(data or {}) do ent[field] = value end
	local object = new_object(pos)
	function object.get_luaentity() return not object.removed and ent or nil end
	-- The block goes inactive: the body is gone, its static copy waits.
	function object.go_inactive()
		local saved = {}
		for field, value in pairs(ent) do
			if type(value) ~= "function" and field ~= "temp" and field ~= "object" and
					field ~= "attack" and field ~= "state" then
				saved[field] = value
			end
		end
		saved._at = vector.copy(object.pos)
		object.removed = true
		return saved
	end
	ent.object = object
	function ent:do_attack(target, force)
		if self.state == "attack" and not force then return end
		self.attack, self.state = target, "attack"
		if self._grug_pack then grug_mobs.pack_contact(self, target) end
	end
	function ent:stop_attack() self.attack, self.state = nil, "stand" end
	function ent:update_tag() end
	return ent
end

core = {
	settings = {get = function() return nil end},
	registered_nodes = {air = {walkable = false}, ["default:stone"] = {walkable = true}},
	registered_entities = mob_entities,
	get_modpath = function() return repo .. "/mods/PLAYER/grug_expeditions" end,
	get_current_modname = function() return "grug_expeditions" end,
	log = function(level, text) if level == "error" then error("unexpected error log: " .. text) end end,
	serialize = function(t) return t end,
	get_us_time = function() return clock * 1e6 end,
	after = function(seconds, fn, ...)
		timers[#timers + 1] = {at = clock + seconds, fn = fn, args = {...}}
	end,
	load_area = function() end,
	line_of_sight = function() return true end,
	register_node = function(name, def) core.registered_nodes[name] = def end,
	register_entity = function(name, def) entity_defs[name] = def end,
	register_on_mods_loaded = function() end,
	register_on_dieplayer = function(fn) table.insert(callbacks.die, fn) end,
	register_on_leaveplayer = function(fn) table.insert(callbacks.leave, fn) end,
	register_on_joinplayer = function(fn) table.insert(callbacks.join, fn) end,
	register_on_shutdown = function(fn) table.insert(callbacks.shutdown, fn) end,
	get_node_or_nil = function(pos) return {name = node_name(pos)} end,
	get_node = function(pos) return {name = node_name(pos)} end,
	-- Every node the game writes here is a brand in air or air back over one.
	set_node = function(pos, node)
		overrides[key(pos)] = node.name ~= "air" and node.name or nil
	end,
	add_particle = function(def)
		particles_sent[#particles_sent + 1] = {id = current_effect, born = clock, pos = def.pos}
	end,
	add_particlespawner = function() error("no spawner expected") end,
	get_player_by_name = function(name)
		local p = players[name]
		return p and p.online and p or nil
	end,
	is_player = function(p) return type(p) == "table" and p.is_player ~= nil and p.is_player() end,
	chat_send_all = function() end,
	objects_in_area = function()
		local list, i = {}, 0
		for _, object in ipairs(objects) do
			if not object.removed then list[#list + 1] = object end
		end
		return function()
			i = i + 1
			return list[i]
		end
	end,
}
core.add_entity = function(pos, name, data)
	if entity_defs[name] then
		local object = new_object(pos)
		local ent = setmetatable({object = object}, {__index = entity_defs[name]})
		function object.get_luaentity() return not object.removed and ent or nil end
		object.entity_name = name
		return object
	end
	assert(mob_entities[name], "no mob " .. name)
	local ent = new_body(pos, name, data)
	if not grug_mobs.live_claim(ent) then return nil end
	return ent.object
end
local function activate(saved)
	local ent = new_body(saved._at, saved.name, saved)
	ent._at = nil
	if not grug_mobs.live_claim(ent) then return nil end
	return ent
end

local function advance(seconds)
	local target = clock + seconds
	while true do
		local best
		for index, row in ipairs(timers) do
			if row.at <= target + 1e-9 and (not best or row.at < timers[best].at) then best = index end
		end
		if not best then break end
		local row = table.remove(timers, best)
		clock = math.max(clock, row.at)
		row.fn(unpack(row.args))
	end
	clock = target
end

-- ---- grug_core, grug_mobs and grug_expeditions as the files need them ----------------
local statuses = {}  -- name -> {id, label, duration} or nil
local attacked = 0   -- grug_mobs.boss_attacked calls
local xp_awards, drop_rows = 0, 0
grug_core = {ARMOR_APPLIED_CUSTOM_TYPE = "grug_core:player_armor_applied",
	LOGOUT_DEATH_CUSTOM_TYPE = "grug_core:logout_death"}
dofile(repo .. "/mods/CORE/grug_core/particles.lua")
local real_play = grug_core.particles.play
grug_core.particles.play = function(id, frame)
	current_effect = id
	real_play(id, frame)
	current_effect = nil
end
function grug_core.mono_time() return clock end
function grug_core.base_pool(level) -- grug_core/combat.lua's curve
	level = math.max(1, math.min(60, math.floor(tonumber(level) or 1)))
	return math.floor(20 + 5 * level + 0.66 * level * level + 0.5)
end
function grug_core.apply_player_armor(_, damage) return damage end
function grug_core.mark_in_combat() end
function grug_core.engage_mob() end
function grug_core.death_message(name) return "fled", name .. " fled" end
function grug_core.set_status(player, id, def)
	statuses[player:get_player_name()] = {id = id, label = def.label, duration = def.duration}
	return true
end
function grug_core.clear_status(player, id)
	local row = statuses[player:get_player_name()]
	if row and row.id == id then statuses[player:get_player_name()] = nil end
end

grug_mobs = {
	rift_rules = {SPAWN_RANGE = 48},
	place_on_ground = function(object, pos) object:set_pos(pos) end,
	set_tier = function(ent, tier) ent._grug_tier = tier end,
	ensure_init = function(ent) ent.health = ent.hp_max end,
	live_claim = function() return true end,
	boss_attempt_reset = function() end,
	boss_settle = function() end,
	leash_reset = function() end,
	evade_home = function(ent) ent.temp.grug_evading = {started = clock} end,
	walk_clear = function() end,
	boss_attacked = function() attacked = attacked + 1 end,
	cleanup_xp_participants = function(self) self.temp.grug_xp_participants = nil end,
	-- The base death boundary's guards (grug_mobs init.lua): settled once.
	settle_mob_death = function(self)
		if not self.temp.grug_kill_loot_settled then self.temp.grug_kill_loot_settled = true end
		if self.temp.grug_xp_settled then return false end
		self.temp.grug_xp_settled = true
		xp_awards = xp_awards + 1
		return true
	end,
	_item_drop_filter = function(_, drops) drop_rows = drop_rows + 1; return drops end,
}
mobs = {grug_nav = {forget = function() end}}
grug_materials = {RESOURCES = {}}
grug_home = {register_on_teleport = function() end}

local MINP, MAXP = {x = 0, y = -10, z = 0}, {x = 127, y = 40, z = 127}
local run_of, runs = {}, {}
local hooks = {ended = {}, left = {}, ready = {}, entered = {}}
local TEMPLATE = {traps = {
	{kind = "floor", group = "f", pick = 1, pos = {x = 75, y = 11, z = 60}}, -- (75, 1, 60)
	{kind = "floor", group = "g", pick = 1, pos = {x = 74, y = 11, z = 61}}, -- (74, 1, 61)
}}
grug_expeditions = {
	LOGOUT_DEATH = "grug_expeditions:logout_death",
	templates = {test = TEMPLATE},
	definition = function() return {template = "test"} end,
	run_inside = function(name)
		if type(name) ~= "string" then name = name:get_player_name() end
		return run_of[name]
	end,
	run_at = function(pos)
		for _, run in ipairs(runs) do
			if run.state ~= "ended" and pos.x >= run.minp.x and pos.x <= run.maxp.x and
					pos.z >= run.minp.z and pos.z <= run.maxp.z then
				return run
			end
		end
	end,
	register_on_end = function(fn) hooks.ended[#hooks.ended + 1] = fn end,
	register_on_leave = function(fn) hooks.left[#hooks.left + 1] = fn end,
	register_on_ready = function(fn) hooks.ready[#hooks.ready + 1] = fn end,
	register_on_enter = function(fn) hooks.entered[#hooks.entered + 1] = fn end,
	register_on_close = function() end,
	open_door = function() end,
	encounters = function() return {} end,
	catalogue = {EXPEDITIONS = {}},
}
local M = grug_expeditions

-- The real files: traps, packs, encounters (packs.lua as its own dofile), boss_skills.
dofile(repo .. "/mods/PLAYER/grug_expeditions/traps.lua")
local P = dofile(repo .. "/mods/PLAYER/grug_expeditions/packs.lua")
do
	local real_dofile, real_loadfile = dofile, loadfile
	local fake_loot = {ore_items = function() return {} end, check = function() end, TABLES = {}}
	dofile = function(file)
		local base = file:match("[^/]+$")
		if base == "packs.lua" then return P end
		if base == "loot.lua" then return fake_loot end
		return real_dofile(file)
	end
	loadfile = function(file)
		if file:match("chest%.lua$") then return function() end end
		return real_loadfile(file)
	end
	dofile(repo .. "/mods/PLAYER/grug_expeditions/encounters.lua")
	dofile, loadfile = real_dofile, real_loadfile
end
dofile(repo .. "/mods/PLAYER/grug_expeditions/boss_skills.lua")
local TR = M.traps
local BRAND = "grug_expeditions:floor_brand"
local MARK_NODE = "grug_expeditions:trap_mark"
check(core.registered_nodes[BRAND].walkable == false and core.registered_nodes[BRAND].pointable == false,
	"the brand is no floor and no target")
check(entity_defs["grug_expeditions:carrier_mark"].initial_properties.static_save == false,
	"a mark is never saved")
for _, call in ipairs({"expedition_fight_players", "expedition_hit", "expedition_strikes",
		"expedition_mark_player", "expedition_brand", "expedition_cancel", "expedition_add",
		"expedition_add_count", "expedition_clear", "expedition_in_sight", "expedition_mark",
		"expedition_unmark", "expedition_boss_room"}) do
	check(type(grug_mobs[call]) == "function", "the call " .. call)
end

local function new_player(name, run, x, z, y)
	local p = {name = name, hp = 1000000, online = true, hits = {}, meta = {}}
	p.pos = {x = x, y = y or 0.5, z = z}
	function p.get_player_name() return name end
	function p.is_player() return true end
	function p.get_pos() return p.online and vector.copy(p.pos) or nil end
	function p.get_hp() return p.hp end
	function p.set_hp(_, hp, reason)
		p.hits[#p.hits + 1] = {amount = p.hp - hp, at = clock, reason = reason}
		p.hp = math.max(0, hp)
	end
	function p.get_meta()
		return {get_string = function(_, f) return p.meta[f] or "" end,
			set_string = function(_, f, v) p.meta[f] = v end}
	end
	players[name] = p
	run_of[name] = run
	if run then run.inside[name] = true end
	return p
end
local function hits_of(p) return #p.hits end
local function last_hit(p) return p.hits[#p.hits] and p.hits[#p.hits].amount end
local function die(p)
	p.hp = 0
	for _, fn in ipairs(callbacks.die) do fn(p) end
end
local function logout(p)
	local run = run_of[p.name]
	if run then
		run.inside[p.name] = nil
		for _, fn in ipairs(hooks.left) do fn(run, p.name, "logout") end
	end
	for _, fn in ipairs(callbacks.leave) do fn(p) end
	p.online = false
	run_of[p.name] = nil
end
local function leave_run(p)
	local run = run_of[p.name]
	run.inside[p.name] = nil
	run_of[p.name] = nil
	for _, fn in ipairs(hooks.left) do fn(run, p.name, "travel") end
end
local function count(id, since)
	local n = 0
	for _, row in ipairs(particles_sent) do
		if row.id == id and row.born >= (since or 0) then n = n + 1 end
	end
	return n
end

local next_run = 0
local function new_run(level)
	next_run = next_run + 1
	local run = {id = next_run, expedition = "test", level = level or 30, minp = MINP, maxp = MAXP,
		inside = {}, state = "running",
		places = {boss_room_min = {x = 40, y = 1, z = 30}, boss_room_max = {x = 100, y = 1, z = 90},
			gallery_a = {x = 50, y = 1, z = 50}, gallery_b = {x = 52, y = 1, z = 50}}}
	runs[#runs + 1] = run
	return run
end
local function end_run(run)
	run.state = "ended"
	for name in pairs(run.inside) do
		run.inside[name] = nil
		run_of[name] = nil
	end
	for _, fn in ipairs(hooks.ended) do fn(run, "empty") end
end
-- A boss of `run` at its marker, its pack, its body.
local function new_boss(run)
	local pack = P.new(run, "expedition:test:" .. run.id)
	assert(P.add(pack, {mob = "grug_mobs:flintback", tier = "boss", count = 1}, {x = 70, y = 1, z = 60}))
	local boss = pack.members[1].object:get_luaentity()
	return boss, pack
end
local function pull(boss, p) grug_core.engage_mob(boss, p) end
local function share_of(run, share) return math.floor(share * grug_core.base_pool(run.level) + 0.5) end

-- ---- A. Outside an Expedition -----------------------------------------------------------
do
	local stray = new_body({x = 10, y = 1, z = 10}, "grug_mobs:flintback", {})
	local run = new_run()
	local p = new_player("a0", run, 10, 10)
	check(grug_mobs.expedition_fight_players(stray) == nil, "A no players")
	check(grug_mobs.expedition_hit(stray, p, 0.5, {}) == false and hits_of(p) == 0, "A no hit")
	check(grug_mobs.expedition_strikes(stray, {{x = 10, y = 0.5, z = 10}}) == nil, "A no strikes")
	check(grug_mobs.expedition_mark_player(stray, p, {time = 4, radius = 3, share = 0.45}) == nil,
		"A no mark")
	check(grug_mobs.expedition_brand(stray, {x = 10, y = 0.5, z = 10},
		{radius = 2.5, time = 20, share = 0.15}) == nil, "A no brand")
	check(grug_mobs.expedition_add(stray, "grug_mobs:buried_miner", "gallery_a") == nil, "A no add")
	check(grug_mobs.expedition_add_count(stray) == 0, "A no adds")
	check(grug_mobs.expedition_place(stray, "gallery_a") == nil, "A no place")
	grug_mobs.expedition_clear(stray)
	grug_mobs.expedition_cancel(nil)
	check(grug_mobs.expedition_fight_players(nil) == nil, "A nil is no boss")
	advance(2)
	check(hits_of(p) == 0 and overrides["10,1,10"] == nil, "A nothing in the world")
	end_run(run)
end

-- ---- B. The players of a fight ----------------------------------------------------------
local run = new_run(30)
local boss, pack = new_boss(run)
local a = new_player("a", run, 60, 60)
local b = new_player("b", run, 20, 60)     -- on the list, outside the room
local c = new_player("c", run, 62, 60)     -- in the room, never engaged
local d = new_player("d", run, 64, 60)     -- on the list, dead
local other_run = new_run(30)
local e = new_player("e", other_run, 66, 60) -- engaged from another run: never on the list
check(grug_mobs.expedition_fight_players(boss)[1] == nil, "B nobody before the pull")
pull(boss, a)
pull(boss, b)
pull(boss, d)
pull(boss, e)
d.hp = 0
local fighters = grug_mobs.expedition_fight_players(boss)
check(#fighters == 1 and fighters[1] == a, "B only a: on the list, alive, in the room")
b.pos = {x = 41, y = 0.5, z = 61}
fighters = grug_mobs.expedition_fight_players(boss)
check(#fighters == 2 and fighters[1] == a and fighters[2] == b, "B b came in: sorted by name")
b.pos = {x = 39.4, y = 0.5, z = 61}
check(#grug_mobs.expedition_fight_players(boss) == 1, "B half a node past the envelope is out")
b.pos = {x = 39.6, y = 0.5, z = 61}
check(#grug_mobs.expedition_fight_players(boss) == 2, "B the envelope's edge cell is in")
-- d stays dead from here on: off the list.
die(d)

-- ---- C. A skill's hit -------------------------------------------------------------------
do
	attacked = 0
	local use = {}
	check(grug_mobs.expedition_hit(boss, a, 0.6, use) == true, "C a hit")
	check(last_hit(a) == share_of(run, 0.6), "C 60 % of the level's pool: " .. tostring(last_hit(a)))
	check(grug_mobs.expedition_hit(boss, a, 0.6, use) == false and hits_of(a) == 1, "C once per use")
	check(grug_mobs.expedition_hit(boss, b, 0.6, use) == true and hits_of(b) == 1, "C another player")
	check(attacked == 2, "C an attack for the 15 s rule per hit")
	check(grug_mobs.expedition_hit(boss, e, 0.6) == false and hits_of(e) == 0, "C not in the boss's run")
	check(grug_mobs.expedition_hit(boss, d, 0.6) == false, "C not a dead one")
	check(grug_mobs.expedition_hit(boss, a, 0.6) == true and hits_of(a) == 2, "C without a use, every call")
end

-- ---- D. Several marked spots ------------------------------------------------------------
do
	attacked = 0
	local since = clock
	a.pos, b.pos, c.pos = {x = 60, y = 0.5, z = 60}, {x = 70, y = 0.5, z = 70}, {x = 80, y = 0.5, z = 80}
	local ha, hb, hc = hits_of(a), hits_of(b), hits_of(c)
	-- Two rings over a, one over b; c within its ring's radius but behind a wall.
	wall(81, 81, 1, 4, 76, 84)
	local landed
	local handle = grug_mobs.expedition_strikes(boss, {{x = 59.5, y = 0.5, z = 60},
		{x = 60.5, y = 0.5, z = 60}, {x = 70, y = 0.5, z = 70}, {x = 82, y = 0.5, z = 80}},
		{share = 0.45, radius = 2, delay = 1.5, landed = function(n) landed = n end})
	check(handle ~= nil, "D a handle")
	check(count("expedition_trap_warning", since) == 4 * 16, "D four rings, 16 particles each")
	advance(1.4)
	check(hits_of(a) == ha and landed == nil, "D nothing before the delay")
	advance(0.2)
	check(hits_of(a) == ha + 1 and last_hit(a) == share_of(run, 0.45), "D a in two rings: hit once")
	check(hits_of(b) == hb + 1, "D b in one ring")
	check(hits_of(c) == hc, "D c behind the wall: no hit")
	check(landed == 2 and attacked == 1, "D landed(2), one attack")
	check(count("expedition_trap_hit", since) == 4 * 8, "D four hits, 8 particles each")
	-- Cancelled, evading, a wipe, no player: nothing falls.
	local cancelled = grug_mobs.expedition_strikes(boss, {{x = 60, y = 0.5, z = 60}})
	grug_mobs.expedition_cancel(cancelled)
	local evaded = grug_mobs.expedition_strikes(boss, {{x = 60, y = 0.5, z = 60}})
	boss.temp.grug_evading = {}
	advance(1.6)
	boss.temp.grug_evading = nil
	check(hits_of(a) == ha + 1, "D a cancelled strike and one of an evading boss fall nowhere")
	check(evaded.done == nil, "D the evaded one stayed undone")
	grug_mobs.expedition_strikes(boss, {{x = 60, y = 0.5, z = 60}},
		{still = function() return false end})
	advance(1.6)
	check(hits_of(a) == ha + 1, "D still() false takes it back")
	local cleared = grug_mobs.expedition_strikes(boss, {{x = 60, y = 0.5, z = 60}})
	grug_mobs.expedition_clear(boss)
	advance(1.6)
	check(cleared.cancelled and hits_of(a) == ha + 1, "D expedition_clear takes a pending strike back")
	landed = nil
	grug_mobs.expedition_strikes(boss, {{x = 30, y = 0.5, z = 30}}, {landed = function(n) landed = n end})
	advance(1.6)
	check(landed == 0 and attacked == 1, "D an empty ring: landed(0), no attack")
	for k in pairs(walls) do walls[k] = nil end
end

-- ---- E. The mark on a player ------------------------------------------------------------
local function mark_object(name)
	for _, object in ipairs(objects) do
		if object.entity_name == "grug_expeditions:carrier_mark" and not object.removed and
				object.attached and object.attached.parent.name == name then
			return object
		end
	end
end
local MARK_OPTS = {time = 4, radius = 3, share = 0.45, alone_share = 0.25, label = "Wage Brand"}
do
	attacked = 0
	a.pos, b.pos, c.pos = {x = 60, y = 0.5, z = 60}, {x = 70, y = 0.5, z = 70}, {x = 80, y = 0.5, z = 80}
	local landed
	local opts = {time = 4, radius = 3, share = 0.45, alone_share = 0.25, label = "Wage Brand",
		landed = function(n) landed = n end}
	local handle = grug_mobs.expedition_mark_player(boss, a, opts)
	check(handle ~= nil, "E a mark")
	local object = mark_object("a")
	check(object and object.props.visual_size.x == 6 and object.props.visual_size.z == 6,
		"E a ring of the burst's radius")
	check(object.attached.bone == "" and object.attached.position.y > 0, "E attached at the feet")
	check(statuses.a and statuses.a.id == "expedition_mark" and statuses.a.label == "Wage Brand" and
		statuses.a.duration == 4, "E the carrier's own cue: the status with its countdown")
	check(grug_mobs.expedition_mark_player(boss, a, MARK_OPTS) == nil, "E one mark per carrier")
	check(grug_mobs.expedition_mark_player(boss, c, MARK_OPTS) == nil, "E c is no player of the fight")
	check(grug_mobs.expedition_mark_player(boss, b, {time = 4}) == nil, "E radius and share required")
	local ha = hits_of(a)
	advance(3.9)
	check(hits_of(a) == ha and landed == nil, "E nothing before its time")
	advance(0.3)
	check(hits_of(a) == ha + 1 and last_hit(a) == share_of(run, 0.25), "E alone: the lower share")
	check(landed == 1 and attacked == 1, "E landed(1), an attack")
	check(object.removed and statuses.a == nil, "E the ring and the cue are gone")
	-- With b within 3 nodes: both the full share.
	b.pos = {x = 62, y = 0.5, z = 60}
	ha = hits_of(a)
	local hb = hits_of(b)
	grug_mobs.expedition_mark_player(boss, a, opts)
	advance(4.2)
	check(hits_of(a) == ha + 1 and last_hit(a) == share_of(run, 0.45), "E with b near: the full share")
	check(hits_of(b) == hb + 1 and last_hit(b) == share_of(run, 0.45), "E b caught")
	check(landed == 2, "E landed(2)")
	-- b behind a wall is not caught, and a counts alone.
	wall(61, 61, 1, 4, 58, 62)
	ha, hb = hits_of(a), hits_of(b)
	grug_mobs.expedition_mark_player(boss, a, opts)
	advance(4.2)
	check(hits_of(b) == hb and last_hit(a) == share_of(run, 0.25), "E a wall between: alone")
	for k in pairs(walls) do walls[k] = nil end
	-- Every way to drop it: no burst, the ring and the cue gone.
	local function dropped(label, act, restore)
		ha, hb = hits_of(a), hits_of(b)
		landed = nil
		local h = grug_mobs.expedition_mark_player(boss, a, opts)
		check(h ~= nil, label .. ": marked")
		local ring = mark_object("a")
		advance(1)
		act(h)
		advance(4)
		check(hits_of(a) == ha and hits_of(b) == hb and landed == nil, label .. ": no burst")
		check(ring.removed and statuses.a == nil, label .. ": the ring and the cue gone")
		if restore then restore() end
	end
	dropped("E a death", function() die(a) end, function()
		a.hp = 1000000
		pull(boss, a)
	end)
	dropped("E the room left", function() a.pos = {x = 30, y = 0.5, z = 60} end,
		function() a.pos = {x = 60, y = 0.5, z = 60} end)
	dropped("E the run left", function() leave_run(a) end, function()
		run_of.a, run.inside.a = run, true
		pull(boss, a)
	end)
	dropped("E cancelled", function(h) grug_mobs.expedition_cancel(h) end)
	dropped("E expedition_clear", function() grug_mobs.expedition_clear(boss) end)
	dropped("E the boss evading", function() boss.temp.grug_evading = {} end,
		function() boss.temp.grug_evading = nil end)
	dropped("E a logout", function() logout(a) end, function()
		a.online = true
		run_of.a, run.inside.a = run, true
		a.meta = {}
		pull(boss, a)
	end)
	check(#grug_mobs.expedition_fight_players(boss) == 2, "E a and b fight again")
end

-- ---- F. The floor brand -----------------------------------------------------------------
local function brand_cells()
	local n = 0
	for _, name in pairs(overrides) do if name == BRAND then n = n + 1 end end
	return n
end
local BRAND_OPTS = {radius = 2.5, time = 20, share = 0.15}
do
	attacked = 0
	-- A trap's cell (75, 1, 60) unfired, (74, 1, 61) fired: its mark lies there.
	overrides["74,1,61"] = MARK_NODE
	a.pos, b.pos = {x = 76, y = 0.5, z = 60}, {x = 50, y = 0.5, z = 50}
	local h1 = grug_mobs.expedition_brand(boss, {x = 75, y = 0.5, z = 60}, BRAND_OPTS)
	check(h1 ~= nil, "F a brand")
	check(brand_cells() == 20, "F 21 cells within 2.5, the mark's cell left: " .. brand_cells())
	check(overrides["75,1,60"] == BRAND and overrides["74,1,61"] == MARK_NODE,
		"F an unfired trap's cell covered (no hole), the fired one's mark kept")
	check(overrides["77,1,60"] == BRAND and overrides["77,1,61"] == BRAND and overrides["77,1,62"] == nil,
		"F the radius: 2 and (2, 1) in, (2, 2) out")
	check(overrides["75,0,60"] == nil, "F no stone touched")
	check(grug_mobs.expedition_brand(boss, {x = 75, y = 0.5, z = 60}, {radius = 2.5}) == nil,
		"F time and share required")
	-- One tick a second for a on it, none for b.
	local ha, hb = hits_of(a), hits_of(b)
	advance(0.7)
	check(hits_of(a) == ha, "F no tick in the first second")
	advance(0.6)
	check(hits_of(a) == ha + 1 and last_hit(a) == share_of(run, 0.15), "F a's tick: 15 %")
	check(hits_of(b) == hb and attacked == 1, "F b off it; an attack")
	-- A second brand over the first: still one tick a second.
	local h2 = grug_mobs.expedition_brand(boss, {x = 76, y = 0.5, z = 60}, BRAND_OPTS)
	advance(3)
	check(hits_of(a) == ha + 4, "F two brands under a: one tick a second, " .. (hits_of(a) - ha))
	-- A jump clears it; standing on its edge cell counts.
	a.pos = {x = 76, y = 1.6, z = 60}
	advance(2)
	check(hits_of(a) == ha + 4, "F in the air: no tick")
	a.pos = {x = 77.4, y = 0.5, z = 61.4}
	advance(1)
	check(hits_of(a) == ha + 5, "F on an edge cell: a tick")
	-- The shared cells stay while one brand lies on them.
	grug_mobs.expedition_cancel(h1)
	check(overrides["76,1,60"] == BRAND and overrides["73,1,60"] == nil, "F shared cells stay, h1's own go")
	grug_mobs.expedition_cancel(h2)
	check(brand_cells() == 0 and overrides["74,1,61"] == MARK_NODE, "F all gone, the trap's mark kept")
	-- Its life: gone after its time.
	grug_mobs.expedition_brand(boss, {x = 60, y = 0.5, z = 40}, {radius = 2.5, time = 3, share = 0.15})
	check(brand_cells() == 21, "F on open floor: 21 cells")
	advance(3.3)
	check(brand_cells() == 0, "F gone after its time")
	-- A step: from below, the step's cells lie one node higher; from above, the lower ones.
	grug_mobs.expedition_brand(boss, {x = 89, y = 0.5, z = 60}, BRAND_OPTS)
	check(overrides["91,2,60"] == BRAND and overrides["90,2,62"] == BRAND and overrides["89,1,60"] == BRAND
		and overrides["87,1,60"] == BRAND and node_name({x = 90, y = 1, z = 60}) == "default:stone",
		"F up a step")
	check(brand_cells() == 21, "F a step: every column found, " .. brand_cells())
	-- Standing on the step's brand ticks.
	ha = hits_of(a)
	a.pos = {x = 91, y = 1.5, z = 60}
	advance(1.3)
	check(hits_of(a) == ha + 1, "F a tick on the step")
	grug_mobs.expedition_clear(boss)
	check(brand_cells() == 0, "F expedition_clear")
	grug_mobs.expedition_brand(boss, {x = 91, y = 1.5, z = 60}, BRAND_OPTS)
	check(overrides["89,1,60"] == BRAND and overrides["92,2,60"] == BRAND, "F down a step")
	-- A wall: no brand inside it or behind it.
	grug_mobs.expedition_clear(boss)
	wall(61, 61, 1, 5, 38, 42)
	grug_mobs.expedition_brand(boss, {x = 60, y = 0.5, z = 40}, BRAND_OPTS)
	check(overrides["62,1,40"] == nil and overrides["62,1,39"] == nil and overrides["61,1,40"] == nil
		and overrides["61,2,40"] == nil, "F nothing in or behind the wall")
	check(overrides["59,1,40"] == BRAND and overrides["60,1,42"] == BRAND, "F the open side")
	for k in pairs(walls) do walls[k] = nil end
	-- Not over the run's box.
	grug_mobs.expedition_clear(boss)
	grug_mobs.expedition_brand(boss, {x = 1, y = 0.5, z = 1}, BRAND_OPTS)
	check(overrides["-1,1,1"] == nil and overrides["0,1,1"] == BRAND, "F never outside the box")
	grug_mobs.expedition_clear(boss)
	a.pos = {x = 60, y = 0.5, z = 60}
end

-- ---- G. Adds of one attempt -------------------------------------------------------------
do
	xp_awards, drop_rows = 0, 0
	local alive0 = pack.alive
	local add = grug_mobs.expedition_add(boss, "grug_mobs:buried_miner", "gallery_a")
	check(add ~= nil and add._grug_add == true and add._grug_tier == "normal", "G an add, normal tier")
	check(add._grug_spawn_level == run.level and add._grug_expedition == run.id, "G at the run's level")
	check(add._grug_boss_id == nil and add._grug_pack ~= nil, "G no ledger, a body key")
	check(vector.distance(add.object:get_pos(), run.places.gallery_a) == 0, "G at its place")
	check(add.attack == boss.attack or add.attack ~= nil, "G set on a player of the fight")
	check(pack.alive == alive0 and #pack.members == 1, "G no member: the pack's count unchanged")
	check(grug_mobs.expedition_add_count(boss) == 1, "G one living add")
	local elite = grug_mobs.expedition_add(boss, "grug_mobs:ember_wisp", "gallery_b", "elite")
	check(elite._grug_tier == "elite" and grug_mobs.expedition_add_count(boss) == 2, "G an elite add")
	check(grug_mobs.expedition_add(boss, "grug_mobs:buried_miner", "nowhere") == nil, "G no place")
	check(grug_mobs.expedition_add(boss, "grug_mobs:buried_miner", "gallery_a", "boss") == nil,
		"G never a boss tier")
	check(grug_mobs.expedition_add(boss, "grug_mobs:no_such", "gallery_a") == nil, "G no such mob")
	check(grug_mobs.expedition_add(add, "grug_mobs:buried_miner", "gallery_a") == nil, "G an add calls none")
	-- Its contact puts a new player on the boss's list.
	local f = new_player("f", run, 65, 65)
	add:do_attack(f, true)
	local names = {}
	for _, p in ipairs(grug_mobs.expedition_fight_players(boss)) do names[#names + 1] = p.name end
	check(table.concat(names, ",") == "a,b,f", "G the add's contact joins the boss's list: " ..
		table.concat(names, ","))
	-- A player who leaves the list leaves the adds' threat too (fix 3).
	add.temp.grug_threat, elite.temp.grug_threat = {f = 5, a = 1}, {f = 3}
	check(grug_mobs.pack_release(boss, "f") == true, "G f released from the boss's fight")
	check(add.temp.grug_threat.f == nil and elite.temp.grug_threat.f == nil and add.temp.grug_threat.a == 1,
		"G the release clears f's threat on the adds, a's kept")
	add:do_attack(f, true)
	add.temp.grug_threat.f = 5
	die(f)
	check(add.temp.grug_threat.f == nil, "G a death clears it on the adds too")
	-- The named place (fix 4).
	local place = grug_mobs.expedition_place(boss, "gallery_a")
	check(place and vector.equals(place, run.places.gallery_a) and place ~= run.places.gallery_a,
		"G a named place, a copy")
	check(grug_mobs.expedition_place(boss, "nowhere") == nil, "G an unknown place: nil")
	-- Killed: no experience, no loot, gone from the count, not replaced.
	add.health, add.state = 0, "die"
	grug_mobs.settle_mob_death(add)
	check(xp_awards == 0, "G a killed add settles no experience")
	check(grug_mobs._item_drop_filter(add, {"x"}) == nil and drop_rows == 0, "G and drops nothing")
	add.object:remove()
	check(grug_mobs.expedition_add_count(boss) == 1, "G one left")
	advance(2)
	check(grug_mobs.expedition_add_count(boss) == 1 and #pack.adds == 1, "G the dead one never comes back")
	-- Lost: its block goes inactive; the tick drops it, its copy removes itself later.
	local saved = elite.object.go_inactive()
	advance(1.1)
	check(#pack.adds == 0 and grug_mobs.expedition_add_count(boss) == 0, "G a lost add is dropped")
	check(activate(saved) == nil, "G its copy removes itself at activation")
	-- Present at a wipe: removed, and the next attempt calls its own.
	local w1 = grug_mobs.expedition_add(boss, "grug_mobs:buried_miner", "gallery_a")
	local w2 = grug_mobs.expedition_add(boss, "grug_mobs:buried_miner", "gallery_b")
	grug_mobs.expedition_brand(boss, {x = 60, y = 0.5, z = 40}, BRAND_OPTS)
	grug_mobs.expedition_mark_player(boss, b, MARK_OPTS)
	local pending = grug_mobs.expedition_strikes(boss, {{x = 60, y = 0.5, z = 60}})
	local ha = hits_of(a)
	check(grug_mobs.pack_reset(boss) == true, "G the boss resets: the wipe")
	check(w1.object.removed and w2.object.removed and #pack.adds == 0, "G the wipe removes the adds")
	check(brand_cells() == 0 and mark_object("b") == nil and statuses.b == nil and pending.cancelled,
		"G the wipe takes the brand, the mark and the pending strike back")
	advance(5)
	check(hits_of(a) == ha and #pack.adds == 0 and #pack.members == 1 and pack.alive == 1,
		"G nothing falls, nobody comes back, the boss alone")
	check(grug_mobs.expedition_add(boss, "grug_mobs:buried_miner", "gallery_a") == nil,
		"G no add without a fight")
	-- A new attempt: adds again, then the boss's death removes them.
	boss.temp.grug_evading = nil
	pull(boss, a)
	local n1 = grug_mobs.expedition_add(boss, "grug_mobs:buried_miner", "gallery_a")
	grug_mobs.expedition_brand(boss, {x = 60, y = 0.5, z = 40}, BRAND_OPTS)
	check(n1 ~= nil and grug_mobs.expedition_add_count(boss) == 1, "G the next attempt calls its own")
	xp_awards = 0
	boss.health, boss.state = 0, "die"
	grug_mobs.settle_mob_death(boss)
	check(xp_awards == 1, "G the boss settles as before")
	check(n1.object.removed and #pack.adds == 0 and brand_cells() == 0, "G the boss's death removes adds and brands")
end

-- The runs share one box here: only one is live from now on.
end_run(run)
end_run(other_run)

-- ---- G2. The run's end -------------------------------------------------------------------
do
	local run2 = new_run(40)
	local boss2, pack2 = new_boss(run2)
	local g = new_player("g", run2, 60, 60)
	local h = new_player("h", run2, 62, 60)
	pull(boss2, g)
	pull(boss2, h)
	local add = grug_mobs.expedition_add(boss2, "grug_mobs:buried_miner", "gallery_a")
	grug_mobs.expedition_brand(boss2, {x = 60, y = 0.5, z = 40}, BRAND_OPTS)
	grug_mobs.expedition_mark_player(boss2, g, MARK_OPTS)
	local pending = grug_mobs.expedition_strikes(boss2, {{x = 62, y = 0.5, z = 60}})
	local hh = hits_of(h)
	check(brand_cells() == 21 and statuses.g ~= nil, "G2 a brand and a mark lie")
	end_run(run2)
	check(brand_cells() == 0 and statuses.g == nil and mark_object("g") == nil, "G2 the run's end clears both")
	check(add.object.removed and pack2.adds[1] == nil, "G2 and the add")
	advance(5)
	check(hits_of(h) == hh and pending, "G2 the pending strike falls nowhere")
	check(grug_mobs.expedition_fight_players(boss2) == nil, "G2 an ended run's boss: no players")
end

-- ---- F2. A trap that first fires under a brand ------------------------------------------
do
	overrides["74,1,61"] = nil -- the map is shared: this run's (74, 1, 61) waits unfired
	local trun = new_run(30)
	for _, fn in ipairs(hooks.ready) do fn(trun) end
	local tboss = new_boss(trun)
	local t = new_player("t", trun, 75, 60)
	for _, fn in ipairs(hooks.entered) do fn(trun, "t") end
	t.pos = {x = 70, y = 0.5, z = 50}
	local brand = grug_mobs.expedition_brand(tboss, {x = 75, y = 0.5, z = 60}, BRAND_OPTS)
	check(overrides["75,1,60"] == BRAND and overrides["74,1,61"] == BRAND, "F2 both waiting traps covered")
	local ht = hits_of(t)
	t.pos = {x = 75, y = 0.5, z = 60}
	advance(2)
	t.pos = {x = 70, y = 0.5, z = 50}
	check(hits_of(t) >= ht + 1 and TR.fired_at(trun, {x = 75, y = 1, z = 60}), "F2 the trap fired and hit")
	check(overrides["75,1,60"] == BRAND, "F2 no air for its mark while the brand lies")
	grug_mobs.expedition_cancel(brand)
	check(overrides["75,1,60"] == MARK_NODE, "F2 the brand gone: the fired trap's mark")
	check(overrides["74,1,61"] == nil, "F2 the unfired one: air again")
	end_run(trun)
	overrides["75,1,60"] = nil
end

-- ---- P. The pack's strike test beside a player on a brand, below y 0 (fix 1) ---------------
do
	-- The engine's test (environment.cpp line_of_sight): every node on the line from the
	-- node of `a` to that of `b` must be air; numeric.h floatToInt takes a half away from 0.
	local function to_node(v) return v > 0 and math.floor(v + 0.5) or math.ceil(v - 0.5) end
	local real_los = core.line_of_sight
	core.line_of_sight = function(a, b)
		local n = math.max(1, math.ceil(vector.distance(a, b) / 0.05))
		for i = 0, n do
			local f = i / n
			local at = {x = to_node(a.x + (b.x - a.x) * f), y = to_node(a.y + (b.y - a.y) * f),
				z = to_node(a.z + (b.z - a.z) * f)}
			if node_name(at) ~= "air" then return false end
		end
		return true
	end
	local nrun = new_run(30)
	nrun.minp, nrun.maxp = {x = 200, y = -120, z = 0}, {x = 327, y = -80, z = 127}
	local pack = P.new(nrun, "expedition:test:" .. nrun.id)
	assert(P.add(pack, {mob = "grug_mobs:flintback", tier = "boss", count = 1}, {x = 210, y = -107.5, z = 60}))
	local nboss = pack.members[1].object:get_luaentity()
	local n = new_player("n", nrun, 212, 60, -107.5)
	grug_mobs.expedition_brand(nboss, {x = 212, y = -107.5, z = 60}, BRAND_OPTS)
	check(overrides["212,-107,60"] == BRAND, "P a brand under the player, below y 0")
	check(core.line_of_sight({x = 210, y = -106.5, z = 60}, {x = 212, y = -106.5, z = 60}) == false,
		"P the engine's test from feet + 1 stops at the brand")
	pull(nboss, n)
	advance(10)
	local at = nboss.object:get_pos()
	check(at.x == 210 and at.z == 60, "P in reach and seen from 1.1 over the feet: the boss stays, no jump")
	end_run(nrun)
	core.line_of_sight = real_los
end

-- ---- H. The sight test and Nemm's marked spot ---------------------------------------------
do
	wall(61, 61, 1, 5, 38, 42)
	local from, to = {x = 60, y = 1.5, z = 40}, {x = 63, y = 1.5, z = 40}
	check(grug_mobs.expedition_in_sight(from, to) == false, "H a wall blocks")
	check(grug_mobs.expedition_in_sight(from, {x = 60, y = 1.5, z = 45}) == true, "H open floor")
	check(grug_mobs.expedition_in_sight == TR.clear_between, "H the traps' own rule")
	for k in pairs(walls) do walls[k] = nil end
	overrides["60,1,41"] = BRAND
	check(grug_mobs.expedition_in_sight({x = 60, y = 1, z = 40}, {x = 60, y = 1, z = 43}) == true,
		"H a brand stops no sight")
	overrides["60,1,41"] = nil
	-- Nemm's mark: a strike in the boss's own run, taken back by expedition_unmark.
	local run3 = new_run(40)
	local nemm = new_boss(run3)
	nemm._grug_home = {x = 70, y = 1, z = 60}
	local i = new_player("i", run3, 60, 60)
	local hi = hits_of(i)
	local mark = grug_mobs.expedition_mark(nemm, {x = 60, y = 0.5, z = 60})
	check(type(mark) == "table", "H Nemm's mark: a handle")
	advance(1.6)
	check(hits_of(i) == hi + 1 and last_hit(i) == share_of(run3, 0.45), "H it falls as before")
	mark = grug_mobs.expedition_mark(nemm, {x = 60, y = 0.5, z = 60})
	grug_mobs.expedition_unmark(mark)
	advance(1.6)
	check(hits_of(i) == hi + 1 and mark.cancelled, "H expedition_unmark takes it back")
	end_run(run3)
end

advance(2)
print("R892 ROOM PORTABLE PASS checks=" .. checks)
