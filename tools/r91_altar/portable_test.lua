-- Round 91 ALTAR fixture (plain Lua 5.1, a fake engine): the Tithe Altar and its arena,
-- mods/ITEMS/grug_nether/tithe_altar.lua and mods/ENTITIES/grug_mobs/nether_altar.lua,
-- with the REAL demonic lava (grug_nether demonic_lava.lua), the REAL torch rule
-- (torch.lua), the REAL hall data (grug_mapgen nether/layout.lua N.arena_data on a hall of
-- its own), the REAL settle and lockout cut out of grug_mobs bosses.lua, the REAL particle
-- helper (tools/r40_pm/helper_stub.lua) and, last, the REAL grug_quality roll.
--   N  the node: registered, light, not dug, facedir, its tiles exist
--   O  the offering: the price taken with the state in one callback, two in one step,
--      too few coins, no coin, no boss yet, a closed altar refuses
--   T  torches: removed at the offering by the torch rule, refused in the box while not
--      idle (with the hint), allowed when idle and outside the box
--   C  the closure: the roster (either faction, in the air over the plateau, a shelf, the
--      landing; not the dead, not the logged out, not the path, not the beach), a player
--      on or over the path moved to the beach, the path whole
--   P  a closure that is not whole (a blocked cell, an unloaded block) and an empty
--      roster: cancelled, the coins back, a line
--   F  the fight: a roster player's logout, death, teleport and rejoin (moved to the beach
--      in the join callback), an outsider moved, the players, the target and punch rule,
--      the cast's calm on the plateau and path
--   K  a kill: the settle by roster (dead or alive, online, took part), the reward and
--      the lockout, the full inventory's queue; the lava drained (plateau now, path 10 s
--      later), the coins spent, idle; a second offering while clearing
--   W  a wipe: the boss's clear, the lava, the statuses' hook, the coins spent, idle
--   R  a restart in each state: the open offering becomes a refund given at the next join,
--      a full inventory keeps the rest owed; the lava swept
--   X  the Nether reset in each state: the refund first; the map reset keeps the keys
--   Q  the reward kind "nether": two items at item level 70, always gold; nothing in the
--      lockout; the Cradleback's id is no "nether" kind; the other bosses unchanged
-- Usage: luajit tools/r91_altar/portable_test.lua <repo>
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
local floor = math.floor
local function noop() end
local function copy(p) return {x = p.x, y = p.y, z = p.z} end

-- ---- serialisation, item stacks --------------------------------------------------------

local function ser(v)
	if type(v) == "table" then
		local keys = {}
		for k in pairs(v) do keys[#keys + 1] = k end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		local parts = {}
		for _, k in ipairs(keys) do
			parts[#parts + 1] = "[" .. ser(k) .. "]=" .. ser(v[k])
		end
		return "{" .. table.concat(parts, ",") .. "}"
	elseif type(v) == "string" then
		return ("%q"):format(v)
	end
	return tostring(v)
end

local STACK_MAX = 99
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
function Stack:get_stack_max() return STACK_MAX end
function Stack:to_string() return self.name .. " " .. self.count end
function Stack:get_meta() return {set_string = noop, get_string = function() return "" end} end
function Stack:take_item(n)
	n = math.min(n or 1, self.count)
	self.count = self.count - n
	return setmetatable({name = self.name, count = n}, Stack)
end

-- ---- the fake engine -------------------------------------------------------------------

local T = 0             -- the server's clock, seconds
local world = {}        -- "x,y,z" -> node name (air when absent)
local unloaded = {}     -- block key -> true
local function key(x, y, z) return x .. "," .. y .. "," .. z end
local function bkey(x, y, z) return floor(x / 16) .. "," .. floor(y / 16) .. "," .. floor(z / 16) end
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
local steps, lbms = {}, {}
local on_join, on_leave, on_die, on_loaded = {}, {}, {}, {}
local players, connected = {}, {}
local placed = {}       -- what the base item_place_node placed
local lines = {}        -- {who, text} of every warning line
local flashes, feeds = {}, {}
local particles_sent = 0

local function is_player(o) return type(o) == "table" and o.is_player ~= nil and o:is_player() end

core = {
	registered_nodes = nodes,
	registered_entities = entities,
	registered_items = nodes,
	settings = {get = function() return nil end, get_bool = function() return nil end},
	register_node = function(name, def)
		def.name = name
		nodes[name] = def
	end,
	override_item = function(name, fields)
		for k, v in pairs(fields) do nodes[name][k] = v end
	end,
	register_lbm = function(def) lbms[#lbms + 1] = def end,
	register_globalstep = function(fn) steps[#steps + 1] = fn end,
	register_on_mods_loaded = function(fn) on_loaded[#on_loaded + 1] = fn end,
	register_on_joinplayer = function(fn) on_join[#on_join + 1] = fn end,
	register_on_leaveplayer = function(fn) on_leave[#on_leave + 1] = fn end,
	register_on_dieplayer = function(fn) on_die[#on_die + 1] = fn end,
	register_on_placenode = noop,
	get_us_time = function() return floor(T * 1e6 + 0.5) end,
	get_item_group = function(name, group)
		local def = nodes[name]
		return def and def.groups and def.groups[group] or 0
	end,
	get_content_id = id,
	get_name_from_content_id = function(c) return names_by_id[c] end,
	get_node_raw = function(x, y, z)
		if unloaded[bkey(x, y, z)] then return id("ignore"), 0, 0, false end
		return id(name_at(x, y, z)), 0, 0, true
	end,
	get_node_or_nil = function(pos)
		if unloaded[bkey(pos.x, pos.y, pos.z)] then return nil end
		return {name = name_at(pos.x, pos.y, pos.z)}
	end,
	swap_node = function(pos, node)
		assert(not unloaded[bkey(pos.x, pos.y, pos.z)], "swap_node on an unloaded block")
		set(pos.x, pos.y, pos.z, node.name)
	end,
	remove_node = function(pos) set(pos.x, pos.y, pos.z, "air") end,
	find_nodes_in_area = function(minp, maxp, names)
		assert(names[1] == "group:torch")
		local out = {}
		for k, name in pairs(world) do
			local x, y, z = k:match("^(-?%d+),(-?%d+),(-?%d+)$")
			x, y, z = tonumber(x), tonumber(y), tonumber(z)
			if core.get_item_group(name, "torch") > 0 and x >= minp.x and x <= maxp.x and
					y >= minp.y and y <= maxp.y and z >= minp.z and z <= maxp.z then
				out[#out + 1] = {x = x, y = y, z = z}
			end
		end
		return out
	end,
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
	add_particle = function() particles_sent = particles_sent + 1 end,
	add_particlespawner = function() particles_sent = particles_sent + 1 end,
	-- the base the arena wraps: places the torch into `above`
	item_place_node = function(itemstack, placer, pointed_thing)
		placed[#placed + 1] = {item = itemstack:get_name(), pos = pointed_thing.above}
		return itemstack, pointed_thing.above
	end,
}
core.bulk_swap_node = function(list, node)
	for _, pos in ipairs(list) do core.swap_node(pos, node) end
end
vector = {distance = function(a, b)
	local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end}
default = {LIGHT_MAX = 14, node_sound_stone_defaults = function() return {} end}
core.register_node("air", {walkable = false, groups = {}})
core.register_node("grug_nether:brimstone", {groups = {}})
core.register_node("grug_nether:lava", {walkable = false, groups = {lava = 3}})
core.register_node("default:torch", {walkable = false, groups = {torch = 1}})
core.register_node("default:cobble", {groups = {}})
core.register_node("test:plant", {walkable = false, groups = {}})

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
local function new_storage()
	local s = new_meta()
	s.get_keys = function()
		local out = {}
		for k in pairs(s.data) do out[#out + 1] = k end
		table.sort(out)
		return out
	end
	return s
end

-- A player: position, health, faction, an inventory with `room` coins of space.
local step_no = 0
local Player = {}
Player.__index = Player
function Player:get_player_name() return self.name end
function Player:get_pos() return copy(self.pos) end
function Player:set_pos(p)
	self.pos = copy(p)
	self.moves = self.moves + 1
	self.moved_step = step_no
end
function Player:get_hp() return self.hp end
function Player:set_hp(hp) self.hp = hp end
function Player:is_player() return true end
function Player:get_meta() return self.meta end
local function new_player(name, pos, faction)
	local p = setmetatable({name = name, pos = copy(pos), hp = 100, faction = faction or "accord",
		meta = new_meta(), coins = 0, room = 10000, moves = 0}, Player)
	players[name] = p
	return p
end
local function join(p)
	for _, q in ipairs(connected) do assert(q ~= p, p.name .. " joins twice") end
	connected[#connected + 1] = p
	for _, fn in ipairs(on_join) do fn(p) end
end
local function leave(p)
	for _, fn in ipairs(on_leave) do fn(p) end
	for i = #connected, 1, -1 do if connected[i] == p then table.remove(connected, i) end end
end
local function die(p)
	p.hp = 0
	for _, fn in ipairs(on_die) do fn(p, {type = "set_hp"}) end
end

-- ---- the mods' surroundings ------------------------------------------------------------

local storage = new_storage()
local attempt_resets, cancelled_dashes = 0, 0
local settled = {}      -- the boss-kill callbacks' credits {name, id}
local REWARD_ITEM = "grug_gear:reward"

grug_inventory = {give = function(player, stack)
	stack = ItemStack(stack)
	local n = stack:get_count()
	local take = math.min(n, player.room)
	player.room = player.room - take
	if stack.name == "grug_mobs:branded_coin" then
		player.coins = player.coins + take
	else
		player.items = (player.items or 0) + take
	end
	return ItemStack(n - take > 0 and (stack.name .. " " .. (n - take)) or "")
end}

local nether_reset_pending = false
grug_core = {
	register_player_pass = noop,
	register_world_exception = noop,
	warning_line = function(list, text)
		for _, p in ipairs(list) do lines[#lines + 1] = {p.name, text} end
		return #list
	end,
	flash = function(p, text) flashes[#flashes + 1] = {p.name, text} end,
	feed = function(p, kind, text, k) feeds[#feeds + 1] = {p.name, text, k} end,
	feed_item = noop,
	cancel_dash = function() cancelled_dashes = cancelled_dashes + 1 end,
	get_player_faction = function(name) return players[name] and players[name].faction end,
	opposing_faction = function(f) return f == "accord" and "throng" or "accord" end,
	damage_source = function(o) return o end,
	register_on_effective_heal = noop,
	register_on_effective_absorb = noop,
	nether_reset = {clear = function(_, fn) if nether_reset_pending then fn() end end},
	map_reset = {clear = noop},
}
local hit_hook
grug_core.register_on_player_hit_mob = function(fn) hit_hook = fn end
grug_core.nether = dofile(repo .. "/mods/CORE/grug_core/nether.lua")

-- The hall: a real arena of N.arena_data on a hall of its own (axis +x).
local N = dofile(repo .. "/mods/MAPGEN/grug_mapgen/nether/layout.lua")
local P = grug_core.nether.TOP_Y - 600
local H = {x = 0, y = P, z = 0, ax = 1, az = 0}
local D = N.arena_data(H, {id = 7})
grug_mapgen = {nether = {altar = D}}

-- The hall's nodes: each floor of N.hall_level under its feet, the lake's lava at y - 2.
local function build_hall()
	world = {}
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
build_hall()

-- ---- loading the mods ------------------------------------------------------------------

local L, A
local function load_lava()
	grug_nether = grug_nether or {}
	lbms = {}
	dofile(repo .. "/mods/ITEMS/grug_nether/demonic_lava.lua")
	L = grug_nether.demonic_lava
end
grug_nether = {gas = {ignite_at = noop}}
load_lava()
dofile(repo .. "/mods/ITEMS/grug_nether/torch.lua")
dofile(repo .. "/mods/ITEMS/grug_nether/tithe_altar.lua")

-- The settle and the lockout, cut out of bosses.lua (from the faction test to the
-- attempt's reset): the ledger, the hit hook, the loot queue, the reward hooks.
local bosses_text = read("mods/ENTITIES/grug_mobs/bosses.lua")
local a0 = assert(bosses_text:find("local function player_enemy_of(player, faction)", 1, true))
local a1 = assert(bosses_text:find("\nlocal royal_reset", 1, true))
local cut = "local LOOT_LOCKOUT, LEDGER_RANGE, DEATH_GRACE = 24 * 60 * 60, 60, 60\n" ..
	"local ledgers, RACES, GENERALS = {}, {}, {}\n" .. bosses_text:sub(a0, a1) .. "\nreturn ledgers\n"
grug_mobs = {
	storage = storage,
	nether_cast = {COIN = "grug_mobs:branded_coin"},
	clear_boss_activity = noop,
	nether_reaches = function() return true end,
}
local reward_locked = {}
local ledgers = assert(loadstring(cut))()
local real_attempt_reset = grug_mobs.boss_attempt_reset
grug_mobs.boss_attempt_reset = function(boss)
	attempt_resets = attempt_resets + 1
	return real_attempt_reset(boss)
end
grug_mobs.register_on_boss_kill(function(player, boss) settled[#settled + 1] = {player.name, boss} end)
grug_mobs.register_boss_reward_hook(function(self, boss, player, locked)
	reward_locked[player.name] = locked
	if locked then return {} end
	return {ItemStack(REWARD_ITEM), ItemStack(REWARD_ITEM)}
end)

local function copy_list(list)
	local out = {}
	for i, v in ipairs(list) do out[i] = v end
	return out
end
-- bosses.lua's own join (the loot queue) and death hooks stay through every restart
local base_join, base_leave, base_die = copy_list(on_join), copy_list(on_leave), copy_list(on_die)
local roster_events, teleport_cb = {}, nil
grug_home = {register_on_teleport = function(fn) teleport_cb = fn end}
local function load_altar()
	grug_core.particles = dofile(repo .. "/tools/r40_pm/helper_stub.lua")(repo)
	grug_mobs.nether_reaches = function() return true end
	core.item_place_node = function(itemstack, placer, pointed_thing)
		placed[#placed + 1] = {item = itemstack:get_name(), pos = pointed_thing.above}
		return itemstack, pointed_thing.above
	end
	steps = {}
	on_join, on_leave, on_die = copy_list(base_join), copy_list(base_leave), copy_list(base_die)
	core.register_globalstep(function() L.step() end)
	on_loaded = {}
	dofile(repo .. "/mods/ENTITIES/grug_mobs/nether_altar.lua")
	for _, fn in ipairs(on_loaded) do fn() end
	A = grug_mobs.nether_altar
	A.read_heights = function(minp, maxp) return L.scan_heights(minp, maxp, name_at) end
	A.register_on_roster(function(name, why) roster_events[#roster_events + 1] = name .. ":" .. why end)
end
local function had_event(e)
	for _, x in ipairs(roster_events) do if x == e then return true end end
	return false
end
load_altar()

-- The boss's stand-in: records its hooks.
local summons, clears = 0, {}
local summon_answer, clear_raises = true, false
local function stand_in()
	A.forget_boss()
	A.register_boss({
		summon = function() summons = summons + 1 return summon_answer end,
		clear = function(_, why)
			clears[#clears + 1] = why
			if clear_raises then error("the boss's clear fails") end
		end,
	})
end
stand_in()

-- Steps of the server from now for `seconds`, every dt (lava first, as registered).
local function run(seconds, dt)
	dt = dt or 0.1
	local n = floor(seconds / dt + 0.5)
	for _ = 1, n do
		T = T + dt
		step_no = step_no + 1
		for _, fn in ipairs(steps) do fn(dt) end
	end
end

local NODE_LAVA = "grug_nether:demonic_lava"
local function lava_count()
	local n = 0
	for _, name in pairs(world) do if name == NODE_LAVA then n = n + 1 end end
	return n
end
local path_set = {}
for _, c in ipairs(D.path) do path_set[c.x .. "," .. c.z] = true end
for _, sh in ipairs(D.shelves) do
	if sh.kind == "path" then for _, c in ipairs(sh.cells) do path_set[c.x .. "," .. c.z] = true end end
end
local function lava_where()
	local on_path, other = 0, 0
	for k, name in pairs(world) do
		if name == NODE_LAVA then
			local x, _, z = k:match("^(-?%d+),(-?%d+),(-?%d+)$")
			if path_set[x .. "," .. z] then on_path = on_path + 1 else other = other + 1 end
		end
	end
	return on_path, other
end

-- Hall positions (feet, as a body stands: half a node over its floor's top).
local function at(u, v, dy) local x, z = N.hall_xz(H, u, v) return {x = x, y = P + (dy or 0) - 0.5, z = z} end
local CROWN, RIM = at(0, 0, 2), at(14, 3, 0) -- (the rim at radius 16 since Round 91.1)
local BEACH = {x = D.beach.x, y = D.beach.y - 0.45, z = D.beach.z}
local function near_beach(p) return math.abs(p.pos.x - BEACH.x) < 0.01 and math.abs(p.pos.z - BEACH.z) < 0.01 end
local COIN = "grug_mobs:branded_coin"
local function offer(p, stack) return nodes[A.NODE].on_rightclick(D.node, {name = A.NODE}, p, stack) end
local function last_flash(name)
	for i = #flashes, 1, -1 do if flashes[i][1] == name then return flashes[i][2] end end
end
local function said(text)
	for _, l in ipairs(lines) do if l[2] == text then return true end end
	return false
end
local function settle_all()
	run(A.PATH_DRAIN + 2)
end

-- ==== N: the node =======================================================================
do
	local def = nodes["grug_nether:tithe_altar"]
	check(def ~= nil, "N the altar node is registered")
	eq(def.light_source, 9, "N its light")
	eq(def.diggable, false, "N never dug")
	eq(def.paramtype2, "facedir", "N turned by facedir")
	eq(def.drop, "", "N drops nothing")
	eq(def.is_ground_content, false, "N no ground content")
	check(type(def.on_rightclick) == "function", "N the arena sets its right-click")
	for _, t in ipairs(def.tiles) do
		local f = io.open(repo .. "/mods/ITEMS/grug_nether/textures/" .. t, "rb")
		check(f ~= nil, "N tile " .. t .. " exists")
		if f then f:close() end
	end
	for _, box in ipairs(def.node_box.fixed) do
		check(box[1] >= -0.5 and box[2] >= -0.5 and box[3] >= -0.5 and box[4] <= 0.5 and
			box[5] <= 0.5 and box[6] <= 0.5, "N the node box stays in one node")
	end
	eq(A.hall(), D, "N the arena reads the layout's altar")
end

-- ==== O: the offering ==================================================================
local alice = new_player("alice", CROWN, "accord")
local bryn = new_player("bryn", RIM, "throng")
join(alice)
join(bryn)
do
	-- no boss yet: cold, coins kept
	A.forget_boss()
	local s = offer(alice, ItemStack(COIN .. " 45"))
	eq(s:get_count(), 45, "O no boss registered: the coins stay")
	eq(last_flash("alice"), "The altar is cold.", "O no boss registered: the line")
	stand_in()
	s = offer(alice, ItemStack(COIN .. " 39"))
	eq(s:get_count(), 39, "O 39 coins: refused, kept")
	eq(last_flash("alice"), "The altar asks for 40 branded coins in one stack.", "O the price's line")
	s = offer(alice, ItemStack("default:torch 50"))
	eq(s:get_count(), 50, "O no coin in hand: refused")
	eq(A.state(), "idle", "O still idle")
	-- two offerings in one server step: the first takes the price, the second keeps its coins
	local sa = offer(alice, ItemStack(COIN .. " 45"))
	local sb = offer(bryn, ItemStack(COIN .. " 40"))
	eq(sa:get_count(), 5, "O the first offering takes 40 from its stack")
	eq(sb:get_count(), 40, "O the second in the same step keeps its coins")
	eq(last_flash("bryn"), "The altar is still warm.", "O the second hears the altar is warm")
	eq(A.state(), "summoning", "O the state changed in the same callback")
	local rec = core.deserialize(storage:get_string(A.OPEN_KEY))
	check(rec and rec.offerer == "alice" and rec.price == 40, "O the open offering is written")
	check(said("The altar takes the coins. The lake answers."), "O the hall's line")
	-- a restart now: the open offering becomes alice's refund (R below repeats it per state)
end

-- ==== C: the closure ===================================================================
local cara = new_player("cara", at(0, 0, 2), "throng")         -- crown
local dov = new_player("dov", at(7, 0, 1), "accord")            -- in the air over the middle ring
dov.pos.y = dov.pos.y + 1.2
local eli -- on a plateau shelf (the 45 degree spoke)
local fen -- on the landing
local gus = new_player("gus", at(-30, 0, 0), "accord")          -- on the path
local hal = new_player("hal", at(-20, 1, 0), "throng")          -- in the air over the path
hal.pos.y = hal.pos.y + 1.4
local ivo = new_player("ivo", at(2, 2, 2), "accord")            -- dead on the plateau
local jon = new_player("jon", at(-3, 0, 2), "accord")           -- logs out before the closure
local kai = new_player("kai", BEACH, "throng")                  -- on the beach
do
	local shelf
	for _, sh in ipairs(D.shelves) do if sh.kind == "plateau" and sh.deg == 45 then shelf = sh end end
	local c = shelf.cells[1]
	eli = new_player("eli", {x = c.x, y = c.y - 0.5, z = c.z}, "throng")
	local l = D.landing[1]
	fen = new_player("fen", {x = l.x, y = l.y - 0.5, z = l.z}, "accord")
	for _, p in ipairs({cara, dov, eli, fen, gus, hal, ivo, jon, kai}) do join(p) end
	ivo.hp = 0
	-- a torch on the path and one on the plateau before the offering: gone at the offering?
	-- (this attempt is open already; the torches of T are tested on the next one)
	run(2.9)
	check(said("The path begins to burn."), "C the path's warning line")
	check(particles_sent > 0, "C the embers play")
	leave(jon)
	run(3.0)
	eq(A.state(), "summoning", "C the closure waits for the path's lava")
	run(1.0)
	eq(A.state(), "fight", "C the fight begins with the path whole")
	eq(summons, 1, "C the boss's summon ran once")
	local roster = A.roster()
	for _, n in ipairs({"alice", "bryn", "cara", "dov", "eli", "fen"}) do
		eq(roster[n], "in", "C " .. n .. " is on the roster")
	end
	for _, n in ipairs({"gus", "hal", "ivo", "jon", "kai"}) do
		eq(roster[n], nil, "C " .. n .. " is not on the roster")
	end
	check(near_beach(gus) and near_beach(hal), "C the path's players went to the beach")
	eq(kai.moves, 0, "C the beach's player stays")
	local on_path, other = lava_where()
	local expected = 0
	for _ in pairs(path_set) do expected = expected + 1 end
	eq(on_path, expected, "C the path and its shelves are lava, every cell")
	eq(other, 0, "C nothing else is lava")
	check(said("The way back is lava now."), "C the closure's line")
	eq(#A.players(), 6, "C six players in the fight")
	eq(A.attempt(), 1, "C the closure raised the attempt's number")
end

-- ==== F: the fight's boundary ==========================================================
do
	-- the target and punch rule on an encounter creature
	local hits = 0
	entities["test:boss"] = {on_punch = function() hits = hits + 1 return false end}
	A.guard("test:boss")
	local proto = entities["test:boss"]
	eq(proto._grug_target_veto(proto, alice), false, "F a roster player is a target")
	eq(proto._grug_target_veto(proto, kai), true, "F an outsider is no target")
	eq(proto.on_punch(proto, kai), true, "F an outsider's hit does nothing")
	eq(hits, 0, "F ... and reaches nothing")
	eq(last_flash("kai"), "Out of its reach", "F ... with the hint")
	proto.on_punch(proto, alice)
	eq(hits, 1, "F a roster player's hit lands")
	-- the cast's calm while not idle
	local creature = {object = {get_pos = function() return at(-60, 0, 0) end}}
	eq(grug_mobs.nether_reaches(creature, CROWN), false, "F no creature reaches the crown")
	eq(grug_mobs.nether_reaches(creature, at(-30, 0, 0)), false, "F nor the path")
	eq(grug_mobs.nether_reaches(creature, BEACH), true, "F the beach is reached")
	local standing = {object = {get_pos = function() return at(4, 0, 2) end}}
	eq(grug_mobs.nether_reaches(standing, BEACH), false, "F a creature on the plateau reaches nobody")
	-- torches: none placed into the box now; outside it, yes
	local before = #placed
	local stack = core.item_place_node(ItemStack("default:torch 3"), kai,
		{type = "node", under = {x = BEACH.x, y = P - 1, z = BEACH.z},
		above = {x = floor(at(-30, 2, 0).x), y = P, z = 2}})
	eq(#placed, before, "F no torch into the box while the fight runs")
	eq(stack:get_count(), 3, "F ... the torch stays in hand")
	eq(feeds[#feeds][2], A.TORCH_REFUSED, "F ... with the hint")
	core.item_place_node(ItemStack("default:torch"), kai,
		{type = "node", under = {x = BEACH.x, y = P - 1, z = BEACH.z}, above = {x = BEACH.x, y = P, z = BEACH.z}})
	eq(#placed, before + 1, "F a torch on the beach is placed")
	core.item_place_node(ItemStack("default:cobble"), kai,
		{type = "node", under = {x = 0, y = P + 1, z = 0}, above = {x = 0, y = P + 2, z = 0}})
	eq(#placed, before + 2, "F the wrap lets other items pass")
	-- logout drops, a death stays, a teleport drops, a rejoin goes to the beach
	leave(bryn)
	eq(A.roster().bryn, nil, "F a roster player who logs out leaves the roster")
	check(had_event("bryn:left"), "F ... the roster's callback hears 'left'")
	die(cara)
	eq(A.roster().cara, "dead", "F a roster player who dies stays on it, dead")
	check(had_event("cara:dead"), "F ... the callback hears 'dead'")
	dov.pos = {x = 5000, y = 10, z = 5000}
	run(1.1)
	eq(A.roster().dov, nil, "F a roster player gone from the arena leaves the roster")
	check(had_event("dov:moved"), "F ... the callback hears 'moved'")
	bryn.pos = copy(RIM)
	local step_before = step_no
	join(bryn)
	check(near_beach(bryn) and bryn.moved_step == step_before, "F a rejoin on the plateau is on the beach in the join callback")
	eq(A.roster().bryn, nil, "F ... and not on the roster")
	local dashes = cancelled_dashes
	kai.pos = copy(RIM)
	run(1.1)
	check(near_beach(kai), "F an outsider on the plateau during the fight goes to the beach")
	check(cancelled_dashes > dashes, "F ... a dash cancelled first")
	eq(#A.players(), 3, "F alice, eli and fen fight on")
	check(A.targetable(alice) and not A.targetable(cara) and not A.targetable(kai),
		"F targetable: alive roster players in the arena")
	eq(A.state(), "fight", "F the fight runs")
end

-- ==== K: a kill ========================================================================
do
	-- the ledger: alice, cara (dead), dov (gone), eli hit the boss; fen took no part; kai
	-- (an outsider) is in the ledger but not on the roster
	local boss_self = {name = "test:boss", _grug_boss_id = A.BOSS_ID, _grug_level = 70,
		object = {get_pos = function() return at(14, 0, 0) end}}
	for _, n in ipairs({"alice", "cara", "dov", "eli", "kai"}) do
		hit_hook(players[n], boss_self)
	end
	-- the boss's own lava on the crown (his pours, through the session)
	local s0 = A.session()
	L.fill(s0, {L.feet(s0, 0, 0), L.feet(s0, 1, 0)}, L.now(), math.huge)
	run(0.2)
	local _, crown_lava = lava_where()
	eq(crown_lava, 2, "K the boss's lava lies on the crown")
	eli.room = 1 -- a full inventory: one item fits, one is queued
	settled = {}
	eq(A.boss_died(boss_self), true, "K the boss's death settles")
	local credited = {}
	for _, s in ipairs(settled) do credited[s[1]] = s[2] end
	eq(credited.alice, A.BOSS_ID, "K alive, on the roster, took part: credited")
	eq(credited.cara, A.BOSS_ID, "K dead on the roster, took part: credited")
	eq(credited.eli, A.BOSS_ID, "K a participant on the roster: credited")
	eq(credited.dov, nil, "K left the arena: not credited")
	eq(credited.fen, nil, "K took no part: not credited")
	eq(credited.kai, nil, "K not on the roster: not credited")
	eq(alice.items, 2, "K the reward into the inventory")
	eq(eli.items, 1, "K a full inventory: what fits")
	local queued = core.deserialize(eli.meta:get_string("grug_mobs:pending_boss_loot"))
	eq(queued and #queued, 1, "K ... the rest in the loot queue")
	check(alice.meta:get_int("grug_boss_lockout:" .. A.BOSS_ID) > os.time(), "K the 24-hour lockout")
	eq(reward_locked.alice, false, "K outside the lockout: the reward")
	eq(clears[#clears], "kill", "K the boss's clear: kill")
	eq(storage:get_string(A.OPEN_KEY), "", "K the coins are spent")
	eq(A.state(), "clearing", "K clearing")
	local on_path, other = lava_where()
	run(0.3)
	on_path, other = lava_where()
	eq(other, 0, "K the plateau's lava drains at once")
	check(on_path > 0, "K the path's stays")
	local s = offer(alice, ItemStack(COIN .. " 40"))
	eq(s:get_count(), 40, "K an offering while clearing keeps its coins")
	eq(last_flash("alice"), "The altar is still warm.", "K ... the altar is warm")
	run(A.PATH_DRAIN)
	eq(lava_count(), 0, "K the path drains PATH_DRAIN later")
	eq(A.state(), "idle", "K idle once the path is clear")
	eq(next(A.roster()), nil, "K the roster is gone")
	-- a second kill inside the lockout: credit, no reward; the fight itself is not locked
	cara.hp, alice.room = 100, 10000
	local s2 = offer(alice, ItemStack(COIN .. " 40"))
	eq(s2:get_count(), 0, "K the lockout does not lock the offering")
	run(A.WARNING + 1)
	eq(A.state(), "fight", "K ... nor the fight")
	hit_hook(alice, boss_self)
	settled, reward_locked = {}, {}
	local items = alice.items
	A.boss_died(boss_self)
	eq(settled[1] and settled[1][1], "alice", "K inside the lockout: credited")
	eq(reward_locked.alice, true, "K ... and locked")
	eq(alice.items, items, "K ... no reward")
	settle_all()
	eq(A.state(), "idle", "K idle again")
end

-- ==== T: torches at the offering ========================================================
do
	local t1 = {x = floor(at(-30, -1, 0).x), y = P, z = -1}  -- on the path
	local t2 = {x = 4, y = P + 2, z = 0}                       -- on the crown
	local t3 = {x = floor(BEACH.x), y = P, z = 5}              -- on the beach
	set(t1.x, t1.y, t1.z, "default:torch")
	set(t2.x, t2.y, t2.z, "default:torch")
	set(t3.x, t3.y, t3.z, "default:torch")
	alice.pos = copy(CROWN)
	local before = #placed
	core.item_place_node(ItemStack("default:torch"), alice,
		{type = "node", under = {x = 0, y = P + 1, z = 0}, above = {x = 0, y = P + 2, z = 0}})
	eq(#placed, before + 1, "T a torch on the plateau while idle is placed")
	offer(alice, ItemStack(COIN .. " 40"))
	eq(name_at(t1.x, t1.y, t1.z), "air", "T the path's torch is removed at the offering")
	eq(name_at(t2.x, t2.y, t2.z), "air", "T the crown's torch is removed")
	eq(name_at(t3.x, t3.y, t3.z), "default:torch", "T the beach's torch stays")
	run(A.WARNING + 1)
	eq(A.state(), "fight", "T the path closes whole where the torch stood")
	-- W: a wipe right away (only alice and cara on the plateau: cara died earlier, she is
	-- alive again but stands on the crown? no: cara stands where she died)
end

-- ==== W: a wipe ========================================================================
do
	check(A.attempt() > 1, "W a later closure, a later attempt (" .. A.attempt() .. ")")
	-- a teleport (grug_home's) takes fen off the roster at once
	fen.pos = copy(BEACH)
	teleport_cb(fen)
	eq(A.roster().fen, nil, "W a roster player teleported away leaves the roster at once")
	local roster = A.roster()
	clears = {}
	local resets = attempt_resets
	for name, st in pairs(roster) do if st == "in" then die(players[name]) end end
	run(1.1)
	eq(A.state(), "clearing", "W no roster player alive: the attempt ends")
	eq(clears[1], "wipe", "W the boss's clear: wipe")
	check(had_event("fen:teleport"), "W a teleport out of the arena: the callback hears 'teleport'")
	check(attempt_resets > resets, "W the ledger is reset")
	eq(storage:get_string(A.OPEN_KEY), "", "W the coins are spent")
	local on_path, other = lava_where()
	eq(other, 0, "W the plateau's lava goes at once")
	check(on_path > 0, "W the path's later")
	settle_all()
	eq(lava_count(), 0, "W no lava left")
	eq(A.state(), "idle", "W idle")
	for _, p in pairs(players) do p.hp = 100 end
end

-- ==== A: a player on the altar's table top (Round 91 whole-round review M1) =============
do
	-- the table top lies 0.85 over the rim's floor: the feet in the altar's own cell
	local TOP = {x = D.node.x, y = D.node.y + 0.35, z = D.node.z}
	check(A.on_plateau(TOP) and A.inside(TOP) and not A.on_path(TOP),
		"A the altar's table top is the arena's standing ground")
	local here = false
	for _, q in ipairs(connected) do if q == alice then here = true end end
	if not here then join(alice) end
	alice.pos, alice.hp = copy(TOP), 100
	local m0 = alice.moves
	offer(alice, ItemStack(COIN .. " 40"))
	run(A.WARNING + 1)
	eq(A.state(), "fight", "A the fight begins")
	eq(A.roster().alice, "in", "A at the closure the player on the altar joins the roster")
	eq(alice.moves, m0, "A ... and is not moved to the beach")
	run(1.1)
	eq(A.roster().alice, "in", "A ... and stays on it (inside the arena)")
	for name, st in pairs(A.roster()) do if st == "in" then die(players[name]) end end
	run(1.1)
	settle_all()
	eq(A.state(), "idle", "A idle again")
	for _, p in pairs(players) do p.hp = 100 end
end

-- ==== E: the lake's edge (Round 91 fix round: SHAPE's pool outline, 23.5 .. 29 since 91.1) ==
do
	local HI, rg = N.HALL.POOL_HI, N.HALL.ROUGH
	eq(D.pool_hi, HI, "E the altar data publishes the pool outline's bound")
	-- (raster.lua arena_geo: the outline is clamped to pool_lo .. pool_hi, then raised to
	-- pool_keep toward the landing: a generator change past pool_hi fails here)
	check(rg.pool_lo <= HI and rg.pool_keep <= HI,
		"E the outline's every radius lies within pool_hi")
	check(N.HALL.HALF_HI <= A.HALL_WIDE, "E the corridor's widest walls lie within the lines' width")
	-- every lake cell within pool_hi: a body wading at its outer corner (0.3 from the wall)
	-- is in the arena and hears the lines; every corridor cell hears them
	local lena = new_player("lena", CROWN)
	join(lena)
	local function hears(p)
		for _, q in ipairs(A.hall_players()) do if q == p then return true end end
		return false
	end
	local lake, out, deaf = 0, 0, 0
	for u = -HI, HI do
		for v = -HI, HI do
			if u * u + v * v <= HI * HI and not N.hall_level(u, v) then
				lake = lake + 1
				lena.pos = at(u + (u < 0 and -0.2 or 0.2), v + (v < 0 and -0.2 or 0.2), -3)
				if not A.inside(lena.pos) then out = out + 1 end
				if not hears(lena) then deaf = deaf + 1 end
			end
		end
	end
	check(lake > 1000, "E the lake's cells within pool_hi (" .. lake .. ")")
	eq(out, 0, "E every lake cell within pool_hi is in the arena")
	eq(deaf, 0, "E ... and hears the hall's lines")
	deaf = 0
	for u = N.HALL.PATH_FROM, N.HALL.CORRIDOR_TO do
		for _, v in ipairs({-N.HALL.HALF_HI, N.HALL.HALF_HI}) do
			lena.pos = at(u, v, -3)
			if not hears(lena) then deaf = deaf + 1 end
		end
	end
	eq(deaf, 0, "E the corridor's widest cells hear the hall's lines")
	-- a fight: a roster player wading the lake's edge stays on the roster; an outsider there
	-- goes to the beach; one in the corridor off the path is outside the arena, as before
	local omar = new_player("omar", BEACH, "throng")
	join(omar)
	lena.pos = copy(CROWN)
	offer(lena, ItemStack(COIN .. " 40"))
	run(A.WARNING + 1)
	eq(A.state(), "fight", "E the fight begins")
	eq(A.roster().lena, "in", "E lena is on the roster")
	local edge = {{HI - 0.3, 0}, {0, HI - 0.3}, {0, 0.3 - HI}, {-18, -18}, {-25.2, 5}, {18, 18.3}}
	for _, q in ipairs(edge) do
		lena.pos = at(q[1], q[2], -3)
		run(1.1)
		eq(A.roster().lena, "in", ("E wading at (%.1f, %.1f): still on the roster"):format(q[1], q[2]))
	end
	check(not had_event("lena:moved"), "E ... never 'moved'")
	omar.pos = at(0, 0.3 - HI, -3)
	run(1.1)
	check(near_beach(omar), "E an outsider wading the lake's edge goes to the beach")
	omar.pos = at(-35, 8, -3)
	local moves = omar.moves
	run(1.1)
	eq(omar.moves, moves, "E an outsider in the corridor off the path is outside the arena")
	for name, st in pairs(A.roster()) do if st == "in" then die(players[name]) end end
	run(1.1)
	settle_all()
	eq(A.state(), "idle", "E idle again")
	for _, p in pairs(players) do p.hp = 100 end
	leave(lena)
	leave(omar)
end

-- ==== P: a closure that is not whole, an empty roster ==================================
do
	-- a foreign node a body passes on a path cell (not air: skipped, "blocked"; a walkable
	-- one would be a floor to the height grid, and the band places nothing but torches)
	local c = D.path[20]
	set(c.x, c.y, c.z, "test:plant")
	alice.pos, alice.coins = copy(CROWN), 0
	offer(alice, ItemStack(COIN .. " 40"))
	run(A.WARNING + A.CLOSE_WAIT + 0.5)
	eq(A.state() ~= "fight", true, "P a blocked path cell: no fight")
	check(said("The lava does not close the path: the altar returns the coins."), "P ... its line")
	eq(alice.coins, 40, "P ... the coins back at once")
	eq(storage:get_string(A.OPEN_KEY), "", "P ... no open offering")
	eq(storage:get_string(A.REFUND_KEY .. "alice"), "", "P ... nothing owed")
	settle_all()
	eq(A.state(), "idle", "P idle")
	eq(lava_count(), 0, "P no lava left")
	set(c.x, c.y, c.z, "air")
	-- an unloaded block on the path: "unloaded", the same
	local u = D.path[5]
	unloaded[bkey(u.x, u.y, u.z)] = true
	alice.coins = 0
	offer(alice, ItemStack(COIN .. " 40"))
	run(A.WARNING + A.CLOSE_WAIT + 0.5)
	eq(alice.coins, 40, "P an unloaded path block: cancelled, coins back")
	settle_all()
	unloaded = {}
	-- nobody on the plateau at the closure
	alice.coins = 0
	offer(alice, ItemStack(COIN .. " 40"))
	alice.pos = copy(BEACH)
	local others = {}
	for _, p in ipairs(connected) do
		if p ~= alice then others[#others + 1] = p end
	end
	for _, p in ipairs(others) do p.pos = copy(BEACH) end
	run(A.WARNING + 1)
	check(said("Nobody stands on the plateau: the altar returns the coins."), "P an empty roster: its line")
	eq(alice.coins, 40, "P ... the coins back")
	settle_all()
	-- the boss does not answer
	alice.pos, alice.coins = copy(CROWN), 0
	summon_answer = false
	clears = {}
	offer(alice, ItemStack(COIN .. " 40"))
	run(A.WARNING + 1)
	eq(alice.coins, 40, "P a summon that fails: the coins back")
	eq(table.concat(clears, ","), "cancel", "P ... the summon that was called is cleared: cancel")
	summon_answer = true
	settle_all()
	eq(A.state(), "idle", "P idle again")
	eq(lava_count(), 0, "P no lava left")
end

-- ==== R: a restart in each state, X: the Nether reset in each state =====================
local function restart(reset)
	-- the server stops: memory goes; the map keeps its lava, the storage its records
	nether_reset_pending = reset or false
	load_lava()
	load_altar()
	stand_in()
	nether_reset_pending = false
	connected = {}
	-- every block's first activation: the sweep (LAVA's LBM)
	local list = {}
	for k, name in pairs(world) do
		if name == NODE_LAVA then
			local x, y, z = k:match("^(-?%d+),(-?%d+),(-?%d+)$")
			list[#list + 1] = {x = tonumber(x), y = tonumber(y), z = tonumber(z)}
		end
	end
	for _, def in ipairs(lbms) do if def.bulk_action then def.bulk_action(list) end end
end
local function joined(p)
	for _, q in ipairs(connected) do if q == p then return end end
	join(p)
end
local function into(state)
	alice.pos, alice.hp = copy(CROWN), 100
	joined(alice)
	offer(alice, ItemStack(COIN .. " 40"))
	if state == "fight" then run(A.WARNING + 1) end
	if state == "clearing" then
		run(A.WARNING + 1)
		die(alice)
		run(1.1)
	end
	eq(A.state(), state, "R reached " .. state)
end
for _, reset in ipairs({false, true}) do
	local tag = reset and "X" or "R"
	for _, state in ipairs({"summoning", "fight", "clearing"}) do
		alice.coins, alice.room = 0, 10000
		into(state)
		restart(reset)
		local owed = storage:get_int(A.REFUND_KEY .. "alice")
		eq(owed, state == "clearing" and 0 or 40, tag .. " " .. state .. ": the open offering becomes a refund")
		eq(storage:get_string(A.OPEN_KEY), "", tag .. " " .. state .. ": no open offering after the start")
		eq(lava_count(), 0, tag .. " " .. state .. ": the sweep leaves no lava")
		eq(A.state(), "idle", tag .. " " .. state .. ": idle after the start")
		alice.room = state == "summoning" and 25 or 10000
		alice.pos, alice.hp = copy(CROWN), 100
		joined(alice)
		if state == "summoning" then
			eq(alice.coins, 25, tag .. " a full inventory: what fits")
			eq(storage:get_int(A.REFUND_KEY .. "alice"), 15, tag .. " ... the rest stays owed")
			check(feeds[#feeds][3] == "altar_refund", tag .. " ... and a line says so")
			leave(alice)
			alice.room = 10000
			join(alice)
			eq(alice.coins, 40, tag .. " the rest at the next join")
		else
			eq(alice.coins, state == "clearing" and 0 or 40, tag .. " " .. state .. ": the refund at the join")
		end
		eq(storage:get_string(A.REFUND_KEY .. "alice"), "", tag .. " " .. state .. ": nothing owed after")
		leave(alice)
	end
end
do
	-- the Nether reset's clear refunds first; refunds outlive both resets
	storage:set_string(A.OPEN_KEY, core.serialize({offerer = "zed", price = 40, time = 1}))
	storage:set_int(A.REFUND_KEY .. "yan", 7)
	restart(true)
	eq(storage:get_int(A.REFUND_KEY .. "zed"), 40, "X the reset's clear turns the open offering into a refund")
	eq(storage:get_int(A.REFUND_KEY .. "yan"), 7, "X a refund survives the Nether reset")
	-- the map reset (grug_mobs map_reset.lua, the real file) keeps both keys
	storage:set_string(A.OPEN_KEY, core.serialize({offerer = "zed", price = 40, time = 2}))
	storage:set_string("boss:dragon:x:due", "5")
	storage:set_string("live_gen:x", "3")
	local clear_fn
	grug_core.map_reset.clear = function(_, fn) clear_fn = fn end
	dofile(repo .. "/mods/ENTITIES/grug_mobs/map_reset.lua")
	clear_fn()
	eq(storage:get_string("boss:dragon:x:due"), "", "X the map reset clears the actors' records")
	eq(storage:get_string("live_gen:x"), "3", "X ... keeps the liveness generations")
	eq(storage:get_int(A.REFUND_KEY .. "zed"), 40, "X ... keeps what is owed")
	check(storage:get_string(A.OPEN_KEY) ~= "", "X ... keeps the open offering for this start")
	restart(false)
	eq(storage:get_int(A.REFUND_KEY .. "zed"), 80, "X ... which then becomes a refund")
end

-- ==== D: a character's deletion; L: the record's order ===============================
do
	local reg = dofile(repo .. "/mods/CORE/grug_core/character_delete.lua")
	local listed = false
	for _, m in ipairs(reg.MODS) do if m == "grug_mobs" then listed = true end end
	check(listed, "D grug_mobs takes part in a character's deletion (character_delete.MODS)")
	eq(type(grug_mobs.forget_character), "function", "D its clear")
	-- owed coins go with the character; a new character of the name gets nothing
	storage:set_int(A.REFUND_KEY .. "vala", 40)
	grug_mobs.forget_character("vala")
	grug_mobs.forget_character("vala")
	eq(storage:get_string(A.REFUND_KEY .. "vala"), "", "D a deleted character's owed coins are gone (twice: idempotent)")
	local vala = new_player("vala", BEACH, "throng")
	join(vala)
	eq(vala.coins, 0, "D a new character of the same name receives nothing")
	leave(vala)
	-- an offerer deleted in the middle of a fight: no refund is ever made out to the name
	local olga = new_player("olga", CROWN, "accord")
	local other = new_player("pim", at(1, 1, 2), "throng")
	join(olga)
	join(other)
	offer(olga, ItemStack(COIN .. " 40"))
	run(A.WARNING + 1)
	eq(A.state(), "fight", "D olga's summoning fights")
	leave(olga)
	grug_mobs.forget_character("olga")
	local rec = core.deserialize(storage:get_string(A.OPEN_KEY))
	eq(rec and rec.offerer, "", "D the open offering keeps no offerer")
	restart(false)
	eq(storage:get_string(A.REFUND_KEY .. "olga"), "", "D a restart owes the deleted offerer nothing")
	local olga2 = new_player("olga", BEACH, "accord")
	join(olga2)
	eq(olga2.coins, 0, "D a new olga receives nothing")
	leave(olga2)
	-- L1: a boss's clear that fails at a kill: the coins were settled before it
	alice.pos, alice.hp, alice.coins = copy(CROWN), 100, 0
	joined(alice)
	offer(alice, ItemStack(COIN .. " 40"))
	run(A.WARNING + 1)
	eq(A.state(), "fight", "L the attempt fights")
	clear_raises = true
	local boss_self = {name = "test:boss", _grug_boss_id = A.BOSS_ID, _grug_level = 70,
		object = {get_pos = function() return at(14, 0, 0) end}}
	local ok = pcall(A.boss_died, boss_self)
	clear_raises = false
	eq(ok, false, "L the boss's clear fails")
	eq(storage:get_string(A.OPEN_KEY), "", "L ... after the kill's record was settled")
	restart(false)
	joined(alice)
	eq(alice.coins, 0, "L ... so the next start refunds nothing for a paid kill")
	-- L1: an error inside the offering: no coins taken, no record
	local torch = {x = 4, y = P + 2, z = 1}
	set(torch.x, torch.y, torch.z, "default:torch")
	local remove = grug_nether.remove_torch
	grug_nether.remove_torch = function() error("the torch rule fails") end
	local stack = ItemStack(COIN .. " 40")
	ok = pcall(offer, alice, stack)
	grug_nether.remove_torch = remove
	eq(ok, false, "L an offering that fails half way")
	eq(stack:get_count(), 40, "L ... takes no coins")
	eq(storage:get_string(A.OPEN_KEY), "", "L ... and writes no record")
	set(torch.x, torch.y, torch.z, "air")
	restart(false)
	leave(other)
	for _, p in ipairs(connected) do if p == alice then leave(alice) end end
end

-- ==== G: geometry on a turned hall =====================================================
do
	local H2 = {x = 100, y = P, z = -40, ax = 0, az = -1}
	local D2 = N.arena_data(H2, {id = 9})
	grug_mapgen.nether.altar = D2
	A.reset_geometry()
	local function at2(u, v, dy) local x, z = N.hall_xz(H2, u, v) return {x = x, y = P + (dy or 0) - 0.5, z = z} end
	check(A.on_plateau(at2(0, 0, 2)) and A.on_plateau(at2(14, -3, 0)), "G the plateau on a turned hall")
	check(A.on_path(at2(-30, 1, 0)) and not A.on_plateau(at2(-30, 1, 0)), "G the path on a turned hall")
	check(A.inside(at2(18, 0, -2)) and not A.inside(at2(-52, 0, 0)), "G inside: the pool yes, the beach no")
	local far = at2(0, 0, 2)
	far.y = far.y + 20
	check(not A.on_plateau(far) and not A.inside(far), "G far over the plateau: neither")
	grug_mapgen.nether.altar = D
	A.reset_geometry()
end

-- ==== Q: the reward kind "nether" (the REAL grug_quality; r33_c1's engine stub) ==========
do
	local registered = {}
	local function permissive(base)
		return setmetatable(base, {__index = function() return function() end end})
	end
	local modpaths = {grug_gear = repo .. "/mods/ITEMS/grug_gear",
		grug_quality = repo .. "/mods/ITEMS/grug_quality",
		grug_traders = repo .. "/mods/ENTITIES/grug_traders"}
	local current_mod = "grug_gear"
	local serial = {}
	core = permissive({
		register_on_mods_loaded = noop,
		override_item = function(name, fields) for k, v in pairs(fields) do registered[name][k] = v end end,
		registered_items = registered,
		get_modpath = function(name) return modpaths[name] end,
		get_current_modname = function() return current_mod end,
		colorize = function(_, text) return text end,
		formspec_escape = function(text) return text end,
		register_tool = function(name, def) registered[name] = def end,
		register_craftitem = function(name, def) registered[name] = def end,
		serialize = function(value) serial[#serial + 1] = value return "S" .. #serial end,
		deserialize = function(text)
			local index = type(text) == "string" and tonumber(text:match("^S(%d+)$"))
			return index and serial[index] or nil
		end,
		get_us_time = function() return 1 end,
	})
	grug_sounds = {play = function() return false end, CLICK_STYLE = ""}
	grug_core = permissive({level_scale = function() return 1 end})
	grug_classes = permissive({get_melee_bonus = function() return 0 end})
	grug_mobs = permissive({register_kill_loot_hook = noop, register_boss_reward_hook = noop})
	grug_inventory = permissive({})
	grug_jobs = permissive({})
	grug_xp = permissive({get_level = function() return 10 end})
	local function meta()
		local f = {}
		local m = {}
		function m:get_string(k) return f[k] or "" end
		function m:set_string(k, v) f[k] = v ~= "" and v or nil end
		function m:get_int(k) return floor(tonumber(f[k]) or 0) end
		function m:set_int(k, v) self:set_string(k, tostring(v)) end
		function m:set_tool_capabilities() end
		return m
	end
	ItemStack = function(name)
		local m = meta()
		local s = {}
		function s:get_name() return name end
		function s:is_empty() return name == "" end
		function s:get_count() return 1 end
		function s:get_meta() return m end
		function s:get_definition() return registered[name] or {} end
		function s:get_wear() return 0 end
		function s:get_tool_capabilities() return (registered[name] or {}).tool_capabilities end
		return s
	end
	PcgRandom = function(seed)
		local state = seed % 2147483647
		if state == 0 then state = 1 end
		local function adv() state = (state * 48271) % 2147483647 end
		adv() adv() adv()
		return {next = function(_, low, high) adv() return low + state % (high - low + 1) end}
	end
	dofile(repo .. "/mods/ITEMS/grug_gear/init.lua")
	do
		local source = read("mods/CORE/grug_core/combat.lua")
		local body = source:match("(function grug_core%.can_use_item_level%(player, item%).-\nend)\n")
		assert(loadstring(body))()
		grug_core.get_player_level = function(player) return player.level end
	end
	current_mod = "grug_quality"
	dofile(repo .. "/mods/ITEMS/grug_quality/init.lua")
	local function seed_of(i) return (i * 2654435761) % 2147483646 + 1 end
	local boss = {name = "grug_mobs:yokehorn", _grug_boss_id = "nether:yokehorn", _grug_level = 70,
		_grug_tier = "elite"}
	local gear, gold, at70, most = 0, 0, 0, 0
	for i = 1, 300 do
		local n = 0
		for _, stack in ipairs(grug_items.roll_mob_gear(boss, seed_of(i))) do
			if not stack:get_name():find("^grug_inventory:bag_") then
				n = n + 1
				gear = gear + 1
				if stack:get_meta():get_int("grug_quality") == 3 then gold = gold + 1 end
				if stack:get_meta():get_int("grug_ilvl") == 70 then at70 = at70 + 1 end
			end
		end
		if n ~= 2 then most = most + 1 end
	end
	eq(most, 0, "Q two gear items every kill")
	eq(gold, gear, "Q always gold")
	eq(at70, gear, "Q item level 70")
	eq(#grug_items.roll_mob_gear(boss, seed_of(1), true), 0, "Q inside the lockout: nothing")
	-- the Cradleback's ledger id is no "nether" kind: her roll stays an elite's
	local brood = {name = "grug_mobs:nether_worm_boss", _grug_boss_id = "nether:3:17", _grug_level = 65,
		_grug_tier = "elite"}
	local brood_gold, brood_two = 0, 0
	for i = 1, 300 do
		local out = grug_items.roll_mob_gear(brood, seed_of(i))
		local n = 0
		for _, stack in ipairs(out) do
			if not stack:get_name():find("^grug_inventory:bag_") then n = n + 1 end
		end
		if n >= 2 then brood_two = brood_two + 1 end
		if n >= 1 and out[1]:get_meta():get_int("grug_ilvl") == 70 then brood_gold = brood_gold + 1 end
	end
	eq(brood_two, 0, "Q the Cradleback's id rolls no boss drop")
	eq(brood_gold, 0, "Q ... and nothing at item level 70")
	-- the dragons keep 50 % gold
	local dragon = {name = "grug_mobs:ice_dragon", _grug_boss_id = "dragon:x", _grug_level = 70}
	local dg, dn = 0, 0
	for i = 1, 400 do
		for _, stack in ipairs(grug_items.roll_mob_gear(dragon, seed_of(i))) do
			if not stack:get_name():find("^grug_inventory:bag_") then
				dn = dn + 1
				if stack:get_meta():get_int("grug_quality") == 3 then dg = dg + 1 end
			end
		end
	end
	check(dg > dn * 0.4 and dg < dn * 0.6, "Q a dragon stays about half gold (" .. dg .. "/" .. dn .. ")")
end

print(("R91 ALTAR PORTABLE %s checks=%d failures=%d"):format(failures == 0 and "PASS" or "FAIL",
	checks, failures))
if failures > 0 then error(("r91_altar: %d failures"):format(failures)) end
