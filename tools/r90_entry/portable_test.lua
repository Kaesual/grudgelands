-- Round 90 lane ENTRY portable fixture (LuaJIT): the Nether's portals, the
-- gate, the trips down and up, respawn in the hall and the reconnect.
--
--   luajit tools/r90_entry/portable_test.lua [REPO]
--
-- Loads the shipped grug_nether_portal (rules.lua, init.lua), grug_core's
-- nether.lua and grug_home's travel.lua (the one travel and respawn path) on
-- a fake engine with a flat overworld round the rift's anchor and a fake
-- arrival hall below the border. Cases:
--   G  the gate: level, Isquarre defeated once (grug_achievements' count) or a
--      faction's quest against him turned in, the hints;
--   S  the shapes: the gate's cells, the rings round the anchor, the hall's
--      candidates (GEN's arrival in front of each);
--   J  the judge: flat, a step (foundation), two steps, a blocked cell, a
--      protected cell, leaves, water, an unloaded cell, a cliff;
--   P  the rift's portal through the rift's pass: emerge, search, write,
--      record, once; a site with no room reported once; the map reset clears
--      the record;
--   D  the trip down and its refusals (level, no defeat, combat, no layout, a
--      pending trip), a mounted player dismounted, the hold released on every
--      path (arrival, walked away, combat at the check, an emerge that fails,
--      a stall, a cell that is not free);
--   U  the trip up: the rift's front, a blocked front, everything blocked, no
--      record;
--   R  respawn through travel.lua: a death in the band, in the hall, in the
--      border chunk, one node above it, with no layout, behind a Nether reset,
--      RESET's trip from the waiting point, the Expeditions' handler before
--      and after this one;
--   C  a join in the band (the hall or a cavern, after a restart too) places
--      or finds the hall's portal and gives its stone its place; a join above
--      the border asks nothing; a join behind the record does
--      not.
-- Prints "R90 ENTRY PASS checks=<n>" or the failures.
local repo = arg[1] or "."
local checks, failures = 0, {}
local function check(ok, label)
	checks = checks + 1
	if not ok then failures[#failures + 1] = label end
end

-- ---- vectors ------------------------------------------------------------------
local vmeta = {}
local function vnew(x, y, z)
	if type(x) == "table" then return setmetatable({x = x.x, y = x.y, z = x.z}, vmeta) end
	return setmetatable({x = x, y = y, z = z}, vmeta)
end
local function round(n) return math.floor(n + 0.5) end
rawset(_G, "vector", {new = vnew,
	offset = function(p, x, y, z) return vnew(p.x + x, p.y + y, p.z + z) end,
	add = function(p, q)
		if type(q) == "number" then return vnew(p.x + q, p.y + q, p.z + q) end
		return vnew(p.x + q.x, p.y + q.y, p.z + q.z)
	end,
	subtract = function(p, q)
		if type(q) == "number" then return vnew(p.x - q, p.y - q, p.z - q) end
		return vnew(p.x - q.x, p.y - q.y, p.z - q.z)
	end,
	round = function(p) return vnew(round(p.x), round(p.y), round(p.z)) end,
	distance = function(a, b)
		local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
		return math.sqrt(dx * dx + dy * dy + dz * dz)
	end})
local function near(a, b) return a and b and vector.distance(a, b) < 0.01 end

local R = dofile(repo .. "/mods/PLAYER/grug_nether_portal/rules.lua")
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")

-- ---- G. the gate ----------------------------------------------------------------
-- Since Round 91's GATE (the user's ruling of 2026-12-02): level 60 and Isquarre defeated
-- once (grug_achievements' boss:rift count), no quest needed; a turned-in quest still passes.
local function held(map) return function(id) return map[id] end end
check(R.DEFEATS == "boss:rift", "G the defeat is grug_achievements' rift counter")
check(R.gate(60, 1, held({})) == true, "G level 60, Isquarre defeated once, no quest: passes")
check(R.gate(60, 3, held({accord_main_collector = "active"})) == true,
	"G defeated, the quest still held: passes (the quest is not asked)")
check(R.gate(60, 0, held({accord_main_collector = "completed"})) == true,
	"G the Accord's quest turned in before the change still passes")
check(R.gate(61, nil, held({throng_main_finale = "completed"})) == true, "G ...the Throng's too")
local ok, missing = R.gate(60, 0, held({accord_main_collector = "active"}))
check(ok == false and missing.boss and not missing.level, "G level 60, never defeated, the quest held: refused")
ok, missing = R.gate(59, 2, held({}))
check(ok == false and missing.level and not missing.boss, "G level 59 is short, defeats or not")
ok, missing = R.gate(1, nil, held({}))
check(ok == false and missing.level and missing.boss, "G both missing")
check(R.gate(60, 0, held({accord_main_final = "completed"})) == false,
	"G a later quest alone does not stand in for the kill (completed only grows, the kill's id stays)")
local boss = "Isquarre the Tithe-Eater"
-- Round 91.1: the hint is a list of feed lines; where he is missing, the second says when he
-- rises (ruling 3, R.BOSS_TAIL)
local h = R.hint({level = true}, boss)
check(#h == 1 and h[1] == "The portal does not open for you: reach level 60.", "G the level hint")
h = R.hint({boss = true}, boss)
check(#h == 2 and h[1] == "The portal does not open for you: defeat " .. boss .. " first." and
	h[2] == R.BOSS_TAIL, "G the defeat hint names him, then when he rises, not the level")
local both = R.hint({level = true, boss = true}, boss)
check(#both == 2 and both[1] == "The portal does not open for you: reach level 60 and defeat " .. boss .. "." and
	both[2] == R.BOSS_TAIL, "G both named, then when he rises")
-- the record the gate reads is counted only while an achievement asks for it
-- (grug_achievements/init.lua's boss hook): the catalogue's row on it
do
	local rows = dofile(repo .. "/mods/PLAYER/grug_achievements/catalog.lua").achievements
	local row
	for _, a in ipairs(rows) do if a.counter == R.DEFEATS then row = a end end
	check(row and row.id == "last_claim_denied" and not row.faction and not row.manual,
		"G an achievement for every character counts Isquarre's defeats (The Last Claim Denied)")
end

-- ---- S. shapes --------------------------------------------------------------------
local cells = R.cells({x = 0, y = 0, z = 0}, "x")
-- look rework 2 (the user's pick): the frame round a 3 x 3 pane again, a keystone at the lintel's middle
local parts = {frame = 0, key = 0, pane = 0}
for _, c in ipairs(cells) do
	parts[c.part] = parts[c.part] + 1
	check(math.abs(c.pos.x) <= 2 and c.pos.y >= 0 and c.pos.y <= 3 and c.pos.z == 0, "S a cell inside the footprint")
	if c.part == "pane" then check(math.abs(c.pos.x) <= 1 and c.pos.y <= 2, "S a pane cell inside the frame") end
	if c.part == "key" then check(c.pos.x == 0 and c.pos.y == 3, "S the keystone at the lintel's middle") end
end
check(parts.pane == 9 and parts.frame == 10 and parts.key == 1, "S a 3 x 3 pane in a 5 x 4 frame with one keystone")
check(#R.box({x = 0, y = 0, z = 0}, "x") == 20, "S the footprint: 5 wide, 4 high, 1 deep")
check(R.facedir("x") == 0 and R.facedir("z") == 1, "S the pane's facedir per axis")
local anchor = {x = 1004, y = 20, z = 1000}
local cand = R.rift_candidates(anchor)
local rings = (R.RING_MAX - R.RING_MIN + 1) * R.DIRECTIONS
check(#cand == rings * 4, "S every ring and direction, four facings")
local faces, far = true, true
for i, c in ipairs(cand) do
	local front = R.front({x = c.x, y = 0, z = c.z}, c.axis, c.side)
	local d0 = math.sqrt((c.x - anchor.x) ^ 2 + (c.z - anchor.z) ^ 2)
	local d1 = math.sqrt((front.x - anchor.x) ^ 2 + (front.z - anchor.z) ^ 2)
	if i <= rings and d1 >= d0 then faces = false end
	-- the nearest point of a gate (its arrival) stays out of his sight from home
	-- (20) with room; every cell stays inside the rift's pass (48)
	if d1 < 27 or d0 > 45 then far = false end
end
check(faces, "S the first pass faces the anchor, the second the other ways")
check(far, "S every rift candidate lies outside his sight and inside the rift's range")
check(cand[1].x == 1034 and cand[1].z == 1000 and cand[1].axis == "z" and cand[1].side == -1,
	"S the first candidate: east, facing west")
local hall = {centre = {x = 0, y = -5111, z = 0}, arrival = {x = 6, y = -5111, z = -6}}
local hc = R.hall_candidates(hall.arrival, hall.centre)
check(#hc == 4, "S four hall candidates")
for i, c in ipairs(hc) do
	local f = R.front({x = c.x, y = hall.arrival.y, z = c.z}, c.axis, c.side)
	check(f.x == 6 and f.z == -6, "S hall candidate " .. i .. ": GEN's arrival in front")
end
check(hc[1].x == 8 and hc[1].axis == "z" and hc[1].side == -1, "S first: behind the arrival, facing the centre")
check(hc[3].x == 4 and hc[3].side == 1, "S third: between the arrival and the centre")
local rec = R.decode(R.encode({base = {x = -3, y = 12, z = 40}, axis = "x", side = -1}))
check(rec and rec.base.x == -3 and rec.base.y == 12 and rec.axis == "x" and rec.side == -1, "S the record")
check(R.decode("") == nil and R.decode("1 2 3 y 1") == nil, "S a bad record reads as none")
check(R.respawns_in_hall("nether", true, false) and R.respawns_in_hall("hall", true, false) and
	R.respawns_in_hall("border", true, false), "S the band respawns in the hall")
check(not R.respawns_in_hall(nil, true, false) and not R.respawns_in_hall("nether", false, false) and
	not R.respawns_in_hall("nether", true, true), "S above, no layout, behind: not")

-- ---- the fake engine ----------------------------------------------------------------
local W -- the world: ground heights round the anchor, node overrides, unloaded cells
local function key(p) return round(p.x) .. "," .. round(p.y) .. "," .. round(p.z) end
local HALL_FLOOR = -5112
local function in_hall_space(x, y, z)
	return x * x + z * z <= 14 * 14 and y > HALL_FLOOR and y <= HALL_FLOOR + 9
end
local function node_at(p)
	local x, y, z = round(p.x), round(p.y), round(p.z)
	local k = x .. "," .. y .. "," .. z
	if W.over[k] then return W.over[k] end
	if y <= -4993 then
		if in_hall_space(x, y, z) then return "air" end
		if y <= -5073 then return "brimstone" end
		return "border_rock"
	end
	local h = W.heights[x .. "," .. z] or W.ground
	if y <= h then return W.surface[x .. "," .. z] or "dirt" end
	return "air"
end
local function reset_world()
	W = {over = {}, heights = {}, surface = {}, ground = 19, unloaded = {}, band_loaded = true}
end
reset_world()

local registered_nodes = {
	air = {walkable = false, buildable_to = true, drawtype = "airlike"},
	dirt = {walkable = true}, stone = {walkable = true},
	brimstone = {walkable = true}, border_rock = {walkable = true},
	grass = {walkable = false, buildable_to = true, drawtype = "plantlike"},
	water = {walkable = false, buildable_to = true, liquidtype = "source", drawtype = "liquid"},
	leaves = {walkable = true, drawtype = "allfaces_optional", groups = {leaves = 1}},
	torch = {walkable = false, buildable_to = false, drawtype = "torchlike"},
}

local after, emerges, metas = {}, {}, {}
local callbacks = {join = {}, leave = {}, die = {}}
local storage_data = {}
local function run_after(max_delay)
	local guard = 0
	while true do
		guard = guard + 1
		local index
		for i, a in ipairs(after) do
			if a.delay <= (max_delay or 0) then index = i; break end
		end
		if not index or guard > 1000 then return end
		local a = table.remove(after, index)
		a.fn()
	end
end
-- Every queued emerge ends with `action` (0 = generated), then the deferred steps.
local function finish_emerges(action)
	local list = emerges
	emerges = {}
	W.band_loaded = true
	W.unloaded = {}
	for _, e in ipairs(list) do e.fn(nil, action or 0, 0) end
	run_after(0)
end

local severes, motes, clears, feeds, feedlog = {}, {}, {}, {}, {}
local stones = {}
local guards = {}
local holds = {}
local players = {}
local function boot(opts)
	opts = opts or {}
	after, emerges, metas, storage_data = {}, {}, {}, opts.storage or {}
	callbacks = {join = {}, leave = {}, die = {}}
	severes, motes, clears = {}, {}, {}
	local nodes = {}
	for name, def in pairs(registered_nodes) do nodes[name] = def end
	rawset(_G, "core", {
		registered_nodes = nodes,
		get_modpath = function(name)
			if name == "grug_nether_portal" then return repo .. "/mods/PLAYER/grug_nether_portal" end
			return repo .. "/mods/PLAYER/" .. name
		end,
		get_current_modname = function() return "grug_nether_portal" end,
		get_mod_storage = function()
			return {get_string = function(_, k) return storage_data[k] or "" end,
				set_string = function(_, k, v) storage_data[k] = v ~= "" and v or nil end}
		end,
		register_node = function(name, def) nodes[name] = def end,
		register_on_joinplayer = function(fn) callbacks.join[#callbacks.join + 1] = fn end,
		register_on_leaveplayer = function(fn) callbacks.leave[#callbacks.leave + 1] = fn end,
		register_on_dieplayer = function(fn) callbacks.die[#callbacks.die + 1] = fn end,
		after = function(delay, fn) after[#after + 1] = {delay = delay, fn = fn} end,
		emerge_area = function(a, b, fn) emerges[#emerges + 1] = {a = a, b = b, fn = fn} end,
		EMERGE_CANCELLED = 1, EMERGE_ERRORED = 2,
		load_area = function() end,
		get_node_or_nil = function(p)
			if (round(p.y) <= -4993 and not W.band_loaded) or W.unloaded[key(p)] then return nil end
			return {name = node_at(p)}
		end,
		set_node = function(p, node)
			W.over[key(p)] = node.name
			local def = nodes[node.name]
			if def and def.on_construct then def.on_construct(vnew(p)) end
		end,
		get_meta = function(p)
			local k = key(p)
			metas[k] = metas[k] or {}
			return {set_string = function(_, f, v) metas[k][f] = v end,
				get_string = function(_, f) return metas[k][f] or "" end}
		end,
		get_item_group = function(name, group)
			local def = nodes[name]
			return def and def.groups and def.groups[group] or 0
		end,
		get_player_by_name = function(name) return players[name] end,
		log = function() end,
		is_protected = function() return false end,
		check_player_privs = function(name) return name == "admin" end,
		registered_entities = {["__builtin:falling_node"] = {try_place = function() return true end}},
		register_on_leaveplayer = function(fn) callbacks.leave[#callbacks.leave + 1] = fn end,
		get_us_time = function() return os.clock() * 1e6 end,
		chat_send_player = function(name, text) feeds[name] = text end,
	})
	rawset(_G, "default", {node_sound_stone_defaults = function() return {} end})
	rawset(_G, "grug_sounds", {play = function() end})
	rawset(_G, "grug_factions", {get_faction = function() return "accord" end})
	rawset(_G, "grug_core", {
		nether = Z,
		nether_reset = {behind = function(p) return p.behind == true end},
		map_reset = {clear = function(owner, fn) clears[#clears + 1] = {owner = owner, fn = fn} end},
		feed = function(p, _, text, key, life)
			local name = p:get_player_name()
			feeds[name] = text
			-- Round 91.1: the lines shown, oldest first, a key replacing its line
			local log = feedlog[name] or {}
			for i = #log, 1, -1 do if key ~= nil and log[i].key == key then table.remove(log, i) end end
			log[#log + 1] = {text = text, key = key, life = life}
			feedlog[name] = log
		end,
		severe = {report = function(_, _, _, k) severes[#severes + 1] = k end},
		hold_movement = function(p, name) holds[p:get_player_name() .. "|" .. name] = true end,
		release_movement = function(p, name) holds[p:get_player_name() .. "|" .. name] = nil end,
		in_combat = function(p) return p.combat == true end,
		invalidate_combat_identity = function() end,
		get_player_race = function() return "human" end,
		start_position = function() return vnew(0, 20, 0) end,
		world_feature_at = function(p) return W.feature and W.feature[key(p)] or nil end,
		world_alterable = function(p) return not (W.immutable and W.immutable[key(p)]) end,
		particles = {play = function(id, frame) motes[#motes + 1] = {id = id, frame = frame} end},
		register_world_alteration_guard = function(fn) guards.alteration = fn end,
		register_natural_renewal_guard = function(fn) guards.renewal = fn end,
		register_protection_reason = function(fn) guards.reason = fn end,
	})
	Z.set_hall({min = {x = -14, y = HALL_FLOOR + 1, z = -14}, max = {x = 14, y = HALL_FLOOR + 9, z = 14}})
	rawset(_G, "grug_mounts", {dismount = function(p) p.dismounts = (p.dismounts or 0) + 1;
		p.dismount_held = holds[p:get_player_name() .. "|" .. R.HOLD] == true end})
	rawset(_G, "grug_xp", {get_level = function(p) return p.level end})
	-- Round 91.1: the next story quest's line (tools/r911_texts tests it); here only who is asked
	rawset(_G, "grug_quests", {quest_held = function(p, id) return p.quests[id] end,
		story = {player_line = function(p, finale) p.story_asked = finale; return p.story_line end}})
	-- grug_achievements' own rules over the player's meta (its counter of Isquarre's defeats)
	rawset(_G, "grug_achievements", {rules = dofile(repo .. "/mods/PLAYER/grug_achievements/core.lua")})
	local near_fn
	rawset(_G, "grug_mobs", {register_on_rift_near = function(fn) near_fn = fn end,
		names = {required = function() return boss end}})
	rawset(_G, "grug_mapgen", {nether = opts.no_layout and {ready = false, level = 1, record = 0} or
		{ready = true, level = 1, record = opts.record or 0, hall = {site = 1, centre = vnew(hall.centre),
			-- GEN's spot for the hall's waystone (since GEN's merge always there; false: none)
			arrival = vnew(hall.arrival),
			waystone = opts.waystone == nil and {x = 6, y = -5111, z = -3} or opts.waystone or nil,
			box = {min = {x = -14, y = HALL_FLOOR + 1, z = -14}, max = {x = 14, y = HALL_FLOOR + 9, z = 14}}}}})
	rawset(_G, "grug_housing", {claim_at = function(p) return W.claims and W.claims[key(p)] end})
	-- grug_home: the shipped travel path over a fixed innkeeper home
	local inn = {id = "inn", label = "Test", pos = vnew(0, 20, 50), arrival = vnew(1, 19.51, 50)}
	stones = {}
	rawset(_G, "grug_home", {
		-- the waystone network's seams this mod uses (grug_home/waypoints.lua;
		-- tools/r29_w tests the network itself): the row, and the stone's arrival
		-- by the waystones' rule (+x first, then the other sides; safe_arrival is
		-- travel.lua's, loaded below)
		register_waystone = function(row) stones[row.id] = row end,
		place_waystone = function(id, pos) if not stones[id].pos then stones[id].pos = vnew(pos) end end,
		use_waystone = function() end,
		waystone_arrival = function(id)
			local row = stones[id]
			if not (row and row.pos) then return nil end
			for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
				local a = grug_home.safe_arrival({x = row.pos.x + d[1], y = row.pos.y - 0.49, z = row.pos.z + d[2]})
				if a then return a end
			end
		end,
		get = function() return {id = inn.id, label = inn.label, pos = vnew(inn.pos), arrival = vnew(inn.arrival)} end,
		innkeeper = function() return {id = inn.id, label = inn.label, pos = vnew(inn.pos), arrival = vnew(inn.arrival)} end,
	})
	local function expeditions()
		-- the Expeditions' handler's shape (guard.lua): a row only inside a slot
		-- box (x >= 8064, y -112..-49), nil everywhere else
		grug_home.register_respawn_home(function(p)
			local pos = p:get_pos()
			if pos.x >= 8064 and pos.y >= -112 and pos.y <= -49 then
				return {id = "expedition:1", pos = vnew(8070, -100, 0), arrival = vnew(8070, -100.49, 0)}
			end
		end)
	end
	dofile(repo .. "/mods/PLAYER/grug_home/travel.lua")
	if opts.expeditions == "first" then expeditions() end
	dofile(repo .. "/mods/PLAYER/grug_nether_portal/init.lua")
	if opts.expeditions == "after" then expeditions() end
	return near_fn
end

local function new_player(name, fields)
	local data = {}
	local p = {name = name, hp = 20, level = 60, quests = {accord_main_collector = "completed"},
		pos = vnew(1031, 19.5, 1000), trail = {}}
	for k, v in pairs(fields or {}) do p[k] = v end
	function p.get_player_name() return name end
	function p.is_player() return true end
	function p.get_hp(self) return self.hp end
	function p.get_pos(self) return self.pos end
	function p.set_pos(self, q) self.pos = vnew(q); self.trail[#self.trail + 1] = vnew(q) end
	function p.get_meta() return {get_string = function(_, k) return data[k] or "" end,
		set_string = function(_, k, v) data[k] = v end,
		get_int = function(_, k) return tonumber(data[k]) or 0 end,
		set_int = function(_, k, v) data[k] = tostring(v) end} end
	players[name] = p
	return p
end
local function held_trip(p) return holds[p:get_player_name() .. "|" .. R.HOLD] == true end

-- ---- J. the judge -----------------------------------------------------------------
local near_fn = boot()
local site = {key = "r20_anchor_077", anchor = vnew(anchor)}
-- a world view through the engine half's reading, reached through a probe of
-- rules.lua with the same callbacks: drive it by placing the portal
local function rift_place()
	near_fn(site, {})
	finish_emerges(0)
end
rift_place()
local stored = R.decode(storage_data.rift_portal)
check(stored and stored.base.x == 1034 and stored.base.y == 20 and stored.base.z == 1000 and
	stored.axis == "z" and stored.side == -1, "P flat ground: the first candidate, recorded")
local veil_cell = vnew(1034, 21, 1000)
check(W.over[key(veil_cell)] == "grug_nether_portal:pane", "P the pane written")
check(W.over[key(vnew(1034, 23, 1001))] == "grug_nether_portal:frame" and
	W.over[key(vnew(1034, 20, 998))] == "grug_nether_portal:frame", "P the lintel and a post written")
check(W.over[key(vnew(1034, 23, 1000))] == "grug_nether_portal:keystone", "P the keystone written")
check(metas[key(veil_cell)] and metas[key(veil_cell)].infotext:find("Nether", 1, true), "P the pane's infotext: down")
local writes = 0
for _ in pairs(W.over) do writes = writes + 1 end
check(writes == 20, "P twenty nodes, nothing else")
near_fn(site, {})
check(#emerges == 0 and #motes == 1 and motes[1].id == "rift_crack", "P placed once: later passes show motes only")
check(#clears == 1 and clears[1].owner:find("rift", 1, true), "P the record's map-reset clear")
clears[1].fn()
check(storage_data.rift_portal == nil, "P the map reset empties the record")

local function judge_world(setup)
	reset_world()
	setup()
	near_fn = boot()
	near_fn(site, {})
	finish_emerges(0)
	return R.decode(storage_data.rift_portal)
end
local placed = judge_world(function() W.heights["1034,998"] = 17 end)
check(placed and placed.base.x == 1034 and placed.base.z == 1000 and placed.base.y == 20,
	"J one column two steps lower: still the first candidate")
check(W.over["1034,18,998"] == "grug_nether_portal:frame" and W.over["1034,19,998"] == "grug_nether_portal:frame",
	"J its foundation nodes")
placed = judge_world(function() W.heights["1034,998"] = 16 end)
check(placed and placed.base.x == 1034 and placed.base.z == 1003, "J three steps lower: the next candidate")
placed = judge_world(function() W.heights["1032,1000"] = 18 end)
check(placed and placed.base.z == 1000, "J the approach a step lower: still the first")
placed = judge_world(function() W.heights["1032,1000"] = 17 end)
check(placed and placed.base.z == 1003, "J the approach two steps lower: the next")
placed = judge_world(function() W.heights["1033,1000"] = 20 end)
check(placed and placed.base.z == 1003, "J the approach higher than the gate: the next")
placed = judge_world(function() W.over["1034,22,999"] = "stone" end)
check(placed and placed.base.z == 1003, "J a blocked cell: the next candidate")
placed = judge_world(function() W.over["1034,21,1000"] = "grass" end)
check(placed and placed.base.x == 1034, "J a plant is no obstacle")
placed = judge_world(function() W.feature = {["1034,21,999"] = "road"} end)
check(placed and placed.base.z == 1003, "J a road cell: the next candidate")
placed = judge_world(function() W.immutable = {["1034,22,998"] = true} end)
check(placed and placed.base.z == 1003, "J immutable ground: the next candidate")
placed = judge_world(function() W.claims = {["1034,21,998"] = {}} end)
check(placed and placed.base.z == 1003, "J a claim: the next candidate")
placed = judge_world(function() W.surface["1034,998"] = "leaves" end)
check(placed and placed.base.z == 1003, "J a tree's top is no ground")
placed = judge_world(function()
	W.heights["1032,1000"] = 18
	W.over["1032,19,1000"] = "water"
end)
check(placed and placed.base.z == 1003, "J water on the approach: the next candidate")
placed = judge_world(function() W.heights["1034,998"] = 50 end)
check(placed and placed.base.z == 1003, "J a cliff above the window: the next candidate")
-- unloaded: the search waits, then finds the first candidate once loaded
reset_world()
near_fn = boot()
W.unloaded["1034,21,999"] = true
near_fn(site, {})
local list = emerges
emerges = {}
for _, e in ipairs(list) do e.fn(nil, 0, 0) end
run_after(0)
check(storage_data.rift_portal == nil, "J an unloaded cell: nothing placed, nothing skipped")
W.unloaded = {}
for _ = 1, 12 do near_fn(site, {}) end
finish_emerges(0)
placed = R.decode(storage_data.rift_portal)
check(placed and placed.base.x == 1034, "J after the wait: the first candidate")
-- no room anywhere: reported once, not searched again this session
reset_world()
W.ground = 19
near_fn = boot()
W.immutable = setmetatable({}, {__index = function() return true end})
near_fn(site, {})
finish_emerges(0)
for _ = 1, 20 do near_fn(site, {}) end
local site_reports = 0
for _, k in ipairs(severes) do if k == "nether_portal:rift_site" then site_reports = site_reports + 1 end end
check(storage_data.rift_portal == nil and site_reports == 1 and #emerges == 0, "J no room: one report, no retry")

-- ---- D. the trip down ---------------------------------------------------------------
reset_world()
near_fn = boot()
near_fn(site, {})
finish_emerges(0)
local portal = R.decode(storage_data.rift_portal)
local veil = vnew(portal.base.x, portal.base.y, portal.base.z)
local function front_feet() return vnew(1032, 19.51, 1000) end
local hall_feet = vnew(6, -5111.49, -6)
local function try(p, setup)
	feeds[p.name] = nil
	if not p.keep_feed then feedlog[p.name] = nil end
	p.story_asked = nil
	if setup then setup(p) end
	core.registered_nodes["grug_nether_portal:pane"].on_rightclick(veil, {name = "grug_nether_portal:pane"}, p)
end

local p = new_player("ann", {level = 59, quests = {}, pos = front_feet()})
try(p)
-- Round 91.1: one line per sentence group, each under its key, each living R.NOTICE_LIFE
local function shown(name)
	local out = {}
	for i, l in ipairs(feedlog[name] or {}) do
		out[i] = l.key .. "|" .. tostring(l.life) .. "|" .. l.text
	end
	return table.concat(out, "\n")
end
local L = R.NOTICE_LIFE
check(L == 15, "D the gate's lines live 15 s")
check(shown("ann") == "nether_portal|15|The portal does not open for you: reach level 60 and defeat " .. boss ..
	".\nnether_portal_tail|15|" .. R.BOSS_TAIL, "D level and quest missing: both named, then the tail")
check(#emerges == 0 and not held_trip(p) and near(p.pos, front_feet()), "D refused: no trip, not held, not moved")
try(p, function(q) q.level = 60; q.quests = {accord_main_collector = "active"} end)
check(shown("ann") == "nether_portal|15|The portal does not open for you: defeat " .. boss .. " first.\n" ..
	"nether_portal_tail|15|" .. R.BOSS_TAIL, "D level 60, the quest open, never defeated: he is named, then the tail")
check(p.story_asked == "accord_main_collector", "D his refusal asks for the faction's next story quest")
-- with a story line: the third and lowest; a second click replaces all three, never stacks
p.story_line = "Your next story quest: T – N, S (1, 2)."
try(p, function(q) q.level = 60; q.quests = {} end)
local three = "nether_portal|15|The portal does not open for you: defeat " .. boss .. " first.\n" ..
	"nether_portal_tail|15|" .. R.BOSS_TAIL .. "\nnether_portal_story|15|Your next story quest: T – N, S (1, 2)."
check(shown("ann") == three, "D the story line the third, lowest, under its key, 15 s")
p.keep_feed = true
try(p)
check(shown("ann") == three, "D a repeated click replaces the three lines by their keys")
p.keep_feed, p.story_line = nil, nil
try(p, function(q) q.level = 59; q.quests = {throng_main_finale = "completed"} end)
check(shown("ann") == "nether_portal|15|The portal does not open for you: reach level 60.", "D the level short: one line")
check(p.story_asked == nil, "D the level alone asks no story quest")
try(p, function(q) q.level = 60; q.combat = true end)
check(feeds.ann == "Cannot travel in combat." and #emerges == 0, "D never in combat")
p.combat = false
check(#emerges == 0 and not held_trip(p), "D nothing started by the refusals")

-- a mounted player: dismounted before the hold, then the trip
p.mounted = true
try(p)
check(p.dismounts == 1 and p.dismount_held == false, "D a rider is dismounted first, before the hold")
check(held_trip(p) and #emerges == 1, "D held while the hall is prepared")
check(feeds.ann == "The portal draws you down.", "D told")
local e = emerges[1]
check(e.a.y <= -5111 - 8 and e.b.y >= -5111 + 8 and e.a.x <= 6 - 16, "D the hall's arrival area is emerged")
-- a second click while it is prepared starts nothing
try(p)
check(#emerges == 1, "D a pending trip ignores a second click")
W.band_loaded = false
finish_emerges(0)
check(near(p.pos, hall_feet), "D arrival at GEN's arrival point, on its floor")
check(not held_trip(p), "D the hold released")
check(Z.place_at(p.pos) == "hall", "D standing in the hall")
check(W.over["8,-5111,-6"] == "grug_nether_portal:pane_hall" and W.over["8,-5108,-5"] == "grug_nether_portal:frame_hall",
	"D the hall's portal written behind the arrival")
check(metas["8,-5110,-6"] and metas["8,-5110,-6"].infotext:find("rift", 1, true), "D its infotext: up")

-- refusals after the emerge
local function trip_down(setup_before_emerge, action)
	p.pos = front_feet()
	p.trail = {}
	try(p)
	if setup_before_emerge then setup_before_emerge(p) end
	if action == "timeout" then
		run_after(30)
	else
		finish_emerges(action or 0)
	end
end
trip_down(function(q) q.pos = vnew(1020, 19.5, 1000) end)
check(near(p.pos, vnew(1020, 19.5, 1000)) and feeds.ann == "Travel canceled." and not held_trip(p),
	"D walked away (pushed): canceled, released")
trip_down(function(q) q.combat = true end)
check(near(p.pos, front_feet()) and feeds.ann == "Cannot travel in combat." and not held_trip(p),
	"D combat at the check: canceled, released")
p.combat = false
severes = {}
trip_down(nil, 2)
check(near(p.pos, front_feet()) and not held_trip(p) and severes[1] == "nether_portal:prepare",
	"D an emerge that fails: stays, released, reported")
severes = {}
emerges = {}
trip_down(nil, "timeout")
check(near(p.pos, front_feet()) and not held_trip(p) and #severes == 0 and feeds.ann:find("try again"),
	"D a stall: stays, released, told, no report")
emerges = {}
W.over["6,-5111,-6"] = "stone"
trip_down(nil, 0)
check(near(p.pos, front_feet()) and not held_trip(p) and severes[1] == "nether_portal:hall_cell" and
	feeds.ann == "The way down could not be opened.", "D a cell not free: stays, released, reported")
W.over["6,-5111,-6"] = nil
-- a torch at the arrival is no obstacle (the only thing a player places below)
W.over["6,-5111,-6"] = "torch"
trip_down(nil, 0)
check(near(p.pos, hall_feet), "D a torch on the arrival cell does not block it")
W.over["6,-5111,-6"] = nil
-- death while prepared: the trip's callbacks are no-ops
p.pos = front_feet()
try(p)
for _, fn in ipairs(callbacks.die) do fn(p) end
finish_emerges(0)
check(near(p.pos, front_feet()), "D a death while prepared ends the trip")
holds[p.name .. "|" .. R.HOLD] = nil -- the engine clears every hold at a death (movement.lua)

-- Round 91 GATE: level 60, Isquarre defeated once (the ledger's credit through
-- grug_achievements' counter), no quest held or turned in: the trip goes
do
	local helper = new_player("gil", {level = 60, quests = {}, pos = front_feet()})
	grug_achievements.rules.add(helper:get_meta(), R.DEFEATS, 1)
	try(helper)
	check(feeds.gil == "The portal draws you down." and held_trip(helper) and #emerges == 1,
		"D level 60, Isquarre defeated once, no quest: the trip down starts")
	finish_emerges(0)
	check(near(helper.pos, hall_feet) and not held_trip(helper), "D ...and lands in the hall")
	players.gil = nil
	feeds.gil = nil
end

-- no layout: sealed, reported
reset_world()
near_fn = boot({no_layout = true})
storage_data.rift_portal = R.encode({base = {x = 1034, y = 20, z = 1000}, axis = "z", side = -1})
p = new_player("ann", {pos = front_feet()})
try(p)
check(feeds.ann == "The way down is sealed." and #emerges == 0 and severes[1] == "nether_portal:no_layout",
	"D no layout: sealed, reported, nobody sent down")

-- ---- U. the trip up ---------------------------------------------------------------
reset_world()
near_fn = boot()
near_fn(site, {})
finish_emerges(0)
p = new_player("bob", {level = 1, quests = {}, pos = vnew(hall_feet)})
grug_nether_portal.hall_portal_now()
local hall_veil_pos = vnew(8, -5110, -6)
check(W.over["8,-5110,-6"] == "grug_nether_portal:pane_hall", "U the hall's portal stands")
local function up(setup)
	p.pos = vnew(hall_feet)
	feeds.bob = nil
	if setup then setup() end
	core.registered_nodes["grug_nether_portal:frame_hall"].on_rightclick(hall_veil_pos, {}, p)
	finish_emerges(0)
end
up()
check(near(p.pos, front_feet()), "U anyone climbs back, to the rift portal's front")
check(not held_trip(p) and feeds.bob == "The portal draws you up.", "U released, told")
up(function() W.over["1032,20,1000"] = "stone" end)
check(near(p.pos, vnew(1031, 19.51, 1000)), "U a blocked front: one cell further")
W.over["1032,20,1000"] = nil
up(function() W.heights["1032,1000"] = 18 end)
check(near(p.pos, vnew(1032, 18.51, 1000)), "U the front a step lower: arrives on it")
W.heights["1032,1000"] = nil
up(function()
	for _, c in ipairs(R.UP_CELLS) do
		local f = R.front(portal.base, portal.axis, portal.side, c[1], c[2])
		W.over[key(f)] = "stone"
	end
end)
check(near(p.pos, hall_feet) and feeds.bob == "The way out of the portal at the rift is blocked." and
	not held_trip(p), "U everything blocked: stays, told")
reset_world()
near_fn = boot()
p = new_player("bob", {pos = vnew(hall_feet)})
grug_nether_portal.hall_portal_now()
up()
check(near(p.pos, hall_feet) and feeds.bob == "The way up is closed." and severes[1] == "nether_portal:no_rift",
	"U no portal at the rift: closed, reported")
p.combat = true
up()
check(feeds.bob == "Cannot travel in combat.", "U never in combat")

-- ---- R. respawn ---------------------------------------------------------------------
local INN = vnew(1, 19.51, 50)
local function respawn(fields, expeditions)
	reset_world()
	-- the Expedition box's start: open air over ground
	W.over["8070,-100,0"], W.over["8070,-99,0"] = "air", "air"
	near_fn = boot({expeditions = expeditions, no_layout = fields.no_layout})
	W.band_loaded = false
	local q = new_player("cid", fields)
	q.hp = 20 -- the engine restores HP before on_respawnplayer runs
	local started = grug_home.respawn(q)
	finish_emerges(0)
	return q, started
end
local q = respawn({pos = vnew(60, -5111.5, 30)})
check(near(q.trail[1], hall_feet) and near(q.pos, hall_feet), "R a death in the band: the hall, one teleport")
check(holds["cid|grug_home:respawn"] == nil, "R the respawn's hold released")
check(W.over["8,-5111,-6"] == "grug_nether_portal:pane_hall", "R the hall's portal placed for the respawn")
q = respawn({pos = vnew(0, -5111.5, 0)})
check(near(q.pos, hall_feet), "R a death in the hall: the hall")
q = respawn({pos = vnew(0, -5000, 0)})
check(near(q.pos, hall_feet), "R a death in the border chunk: the hall, no crash")
q = respawn({pos = vnew(0, -4992, 0)})
check(near(q.pos, INN), "R one node above the band: the ordinary home")
q = respawn({pos = vnew(60, -5111.5, 30), no_layout = true})
check(near(q.pos, INN), "R no layout: the ordinary home")
q = respawn({pos = vnew(60, -5111.5, 30), behind = true})
check(near(q.pos, INN), "R behind a Nether reset: not caught")
q = respawn({pos = vnew(0, 31000, 0), behind = true})
check(near(q.trail[1], INN) and near(q.pos, INN), "R RESET's trip from the waiting point goes home")
for _, order in ipairs({"first", "after"}) do
	q = respawn({pos = vnew(60, -5111.5, 30)}, order)
	check(near(q.pos, hall_feet), "R the Expeditions' handler " .. order .. ": a death in the band, the hall")
	q = respawn({pos = vnew(8100, -80, 10)}, order)
	check(near(q.pos, vnew(8070, -100.49, 0)), "R the Expeditions' handler " .. order .. ": a box keeps its own")
end
-- the hall's arrival is not free: the respawn still ends somewhere (the start pocket)
reset_world()
near_fn = boot()
W.over["6,-5111,-6"] = "stone"
q = new_player("cid", {pos = vnew(60, -5111.5, 30)})
grug_home.respawn(q)
finish_emerges(0)
finish_emerges(0) -- the hall's portal found no room: the respawn follows the home that replaced it
check(near(q.pos, INN) and holds["cid|grug_home:respawn"] == nil,
	"R a blocked hall arrival ends at home, released")

-- no room for the hall's portal: nobody is sent down, a death below goes home
reset_world()
near_fn = boot()
near_fn(site, {})
finish_emerges(0)
W.over["8,-5108,-4"], W.over["6,-5108,-8"] = "brimstone", "brimstone"
W.over["4,-5108,-6"], W.over["6,-5108,-4"] = "brimstone", "brimstone"
p = new_player("eve", {pos = front_feet()})
severes = {}
core.registered_nodes["grug_nether_portal:pane"].on_rightclick(veil, {}, p)
finish_emerges(0)
check(near(p.pos, front_feet()) and feeds.eve == "The way down could not be opened." and
	severes[1] == "nether_portal:hall_room" and not held_trip(p), "R no room for the hall's portal: nobody goes down")
p.pos = vnew(60, -5111.5, 30)
grug_home.respawn(p)
finish_emerges(0)
check(near(p.pos, INN), "R no hall portal: a death below goes home")

-- ---- C. a join ------------------------------------------------------------------------
reset_world()
near_fn = boot()
W.band_loaded = false
q = new_player("dan", {pos = vnew(hall_feet)})
for _, fn in ipairs(callbacks.join) do fn(q) end
run_after(0)
check(#emerges >= 1, "C a join in the hall prepares its portal's area")
finish_emerges(0)
check(W.over["8,-5111,-6"] == "grug_nether_portal:pane_hall", "C its portal placed")
reset_world()
near_fn = boot()
q = new_player("dan", {pos = vnew(hall_feet), behind = true})
for _, fn in ipairs(callbacks.join) do fn(q) end
run_after(0)
finish_emerges(0)
check(W.over["8,-5111,-6"] == nil, "C a join behind the record is RESET's")
-- a restart: the portal and the stone stand from an earlier session; a join in a
-- cavern (not the hall) gives the stone its place before anyone walks to it
reset_world()
near_fn = boot()
grug_nether_portal.hall_portal_now()
near_fn = boot()
check(stones.nether_hall.pos == nil, "C a restart: the stone's row has no place yet")
W.band_loaded = false
q = new_player("dan", {pos = vnew(60, -5111.5, 30)})
check(grug_core.nether.place_at(q.pos) == "nether", "C the joiner stands in a cavern, not the hall")
for _, fn in ipairs(callbacks.join) do fn(q) end
run_after(0)
check(#emerges >= 1, "C a join in a cavern after a restart emerges the hall")
finish_emerges(0)
local stone_nodes = 0
for _, v in pairs(W.over) do if v == "grug_nether_portal:waystone" then stone_nodes = stone_nodes + 1 end end
check(stones.nether_hall.pos and stones.nether_hall.pos.x == 6 and stones.nether_hall.pos.z == -3 and
	stone_nodes == 1, "C ... and the standing stone gets its place (used and discovered), no second stone")
-- a join above the border asks nothing of the hall
reset_world()
near_fn = boot()
W.band_loaded = false
q = new_player("dan", {pos = vnew(500, 19.51, 500)})
for _, fn in ipairs(callbacks.join) do fn(q) end
run_after(0)
check(#emerges == 0 and stones.nether_hall.pos == nil, "C a join above the border emerges nothing")
-- a second layout read of the hall finds the written portal instead of writing another
reset_world()
near_fn = boot()
grug_nether_portal.hall_portal_now()
near_fn = boot()
grug_nether_portal.hall_portal_now()
local hall_veils = 0
for _, v in pairs(W.over) do if v == "grug_nether_portal:pane_hall" then hall_veils = hall_veils + 1 end end
check(hall_veils == 9, "C a new session finds the hall's portal, writes no second one")
-- a wall where the first hall gate would stand: the second candidate
reset_world()
near_fn = boot()
W.over["8,-5108,-4"] = "brimstone"
grug_nether_portal.hall_portal_now()
check(W.over["6,-5111,-8"] == "grug_nether_portal:pane_hall", "C a wall in the first: the second hall candidate")

-- ---- F. fix round 1: the rift portal's ground is guarded ----------------------------
local rec = {base = {x = 1034, y = 20, z = 1000}, axis = "z", side = -1}
check(R.guarded(rec, {x = 1032, y = 20, z = 1000}) and R.guarded(rec, {x = 1031, y = 19, z = 1001}) and
	R.guarded(rec, {x = 1032, y = 18, z = 999}), "F the approach cells and their floor are guarded")
check(R.guarded(rec, {x = 1032, y = 200, z = 1000}), "F up to the sky (nothing falls in from above)")
check(R.guarded(rec, {x = 1034, y = 23, z = 1002}), "F the gate's own box")
check(not R.guarded(rec, {x = 1032, y = 17, z = 1000}), "F not three rows under the foot")
check(not R.guarded(rec, {x = 1035, y = 20, z = 1000}), "F not behind the gate")
check(not R.guarded(rec, {x = 1032, y = 20, z = 1003}) and not R.guarded(rec, {x = 1030, y = 20, z = 1000}),
	"F not beside the approach, not beyond its depth")
for _, c in ipairs(R.UP_CELLS) do
	for dy = 0, -R.STEP, -1 do
		local f = R.front(rec.base, rec.axis, rec.side, c[1], c[2])
		check(R.guarded(rec, {x = f.x, y = f.y + dy, z = f.z}) and
			R.guarded(rec, {x = f.x, y = f.y + dy - 1, z = f.z}), "F every way-up cell and its floor")
	end
end
reset_world()
near_fn = boot()
storage_data.rift_portal = nil
check(core.is_protected({x = 1032, y = 20, z = 1000}, "griefer") == false, "F nothing guarded before the portal stands")
near_fn(site, {})
finish_emerges(0)
local front2 = {x = 1032, y = 20, z = 1000}
check(core.is_protected(front2, "griefer") == true, "F no player places or digs in front of the gate")
check(core.is_protected({x = 1032, y = 19, z = 1000}, "griefer") == true, "F nor digs its floor")
check(core.is_protected(front2, "admin") == false, "F the protection_bypass privilege passes")
check(core.is_protected({x = 1040, y = 20, z = 1000}, "griefer") == false, "F elsewhere the previous rule answers")
check(guards.alteration(front2) == false and guards.alteration({x = 1040, y = 20, z = 1000}) == true,
	"F liquids, fire, blasts, growth and mobs: the world alteration guard refuses there")
check(guards.renewal(front2) == false, "F no natural renewal there")
check(guards.reason(front2, "griefer") == "nether_portal", "F the hint names the portal")
local fall = core.registered_entities["__builtin:falling_node"]
check(fall.try_place({}, {x = 1032, y = 25, z = 1000}, {name = "air"}) == false and
	fall.try_place({}, {x = 1032, y = 19, z = 1000}, {name = "dirt"}) == false,
	"F a falling node does not land in it (it drops as an item)")
check(fall.try_place({}, {x = 1040, y = 19, z = 1000}, {name = "dirt"}) == true, "F elsewhere it lands")
-- the record lives in memory: a new start reads it once, later reads never touch storage
near_fn = boot({storage = {rift_portal = storage_data.rift_portal}})
storage_data.rift_portal = "garbage"
check(grug_nether_portal.rift_record() and grug_nether_portal.rift_record().base.x == 1034,
	"F the record is read once at load and kept in memory")
check(core.is_protected(front2, "griefer") == true, "F a restart guards it again")
-- a torch in the hall's approach does not close it
reset_world()
near_fn = boot()
W.over["7,-5111,-6"] = "torch"
registered_nodes.torch.groups = {torch = 1}
grug_nether_portal.hall_portal_now()
check(W.over["8,-5111,-6"] == "grug_nether_portal:pane_hall", "F a torch in the hall's approach: the first place still")
-- a trip grug_home.cancel cut off: the hold goes after the stall time
reset_world()
near_fn = boot()
near_fn(site, {})
finish_emerges(0)
p = new_player("fay", {pos = vnew(1032, 19.51, 1000)})
core.registered_nodes["grug_nether_portal:pane"].on_rightclick(veil, {}, p)
check(held_trip(p), "F held while prepared")
grug_home.cancel(p)
run_after(31)
check(not held_trip(p), "F a trip cut off by grug_home.cancel releases the hold after the stall time")
p.pos = vnew(1032, 19.51, 1000)
core.registered_nodes["grug_nether_portal:pane"].on_rightclick(veil, {}, p)
finish_emerges(0)
run_after(31)
check(near(p.pos, hall_feet) and not held_trip(p), "F an ordinary trip is untouched by the guard")
-- no layout: one severe report per start
reset_world()
near_fn = boot({no_layout = true})
p = new_player("gus", {pos = vnew(1032, 19.51, 1000)})
storage_data.rift_portal = nil
severes = {}
core.registered_nodes["grug_nether_portal:pane"].on_rightclick(veil, {}, p)
core.registered_nodes["grug_nether_portal:pane"].on_rightclick(veil, {}, p)
check(#severes == 1 and feeds.gus == "The way down is sealed.", "F no layout: one report per start, every click told")

-- ---- H. the hall's waypoint (a waystone of the network, hidden until discovered) ----
reset_world()
near_fn = boot()
local row = stones.nether_hall
check(row and row.label == "Arrival Hall" and row.any and row.hidden and row.no_map,
	"H a row of every faction, hidden until discovered, no map marker, id nether_hall")
check(row.pos == nil, "H no position until the stone stands (nobody discovers a stone that is not there)")
local spot = grug_nether_portal.stone_spot(grug_mapgen.nether)
check(spot.x == 6 and spot.y == -5111 and spot.z == -3, "H the stone at GEN's hall.waystone")
check(clears[1] and #clears == 1, "H nothing new to clear: the discovery is the waystones' own (kept by both resets)")
grug_nether_portal.hall_portal_now()
check(W.over["6,-5111,-3"] == "grug_nether_portal:waystone", "H the stone placed with the hall's portal")
check(row.pos and row.pos.x == 6 and row.pos.z == -3, "H its position given once it stands")
check(core.registered_nodes["grug_nether_portal:waystone"].groups.nether_keep == 1 and
	core.registered_nodes["grug_nether_portal:waystone"].diggable == false, "H kept by the generator, not diggable")
-- a trip to it from an overworld stone: the portal's trip (held, the hall emerged, the stone's side)
reset_world()
near_fn = boot()
local q = new_player("hal", {level = 1, quests = {}, pos = vnew(500, 19.51, 500)})
local at_origin = true
check(stones.nether_hall.refuse(q) == nil, "H no gate asked again: the discovery is the proof")
W.band_loaded = false
local ok_trip = stones.nether_hall.travel(q, {id = "dawnmere"}, function() return at_origin end)
check(ok_trip == true and held_trip(q) and #emerges >= 1, "H the trip starts held, the hall emerged first")
finish_emerges(0)
check(near(q.pos, vnew(7, -5111.49, -3)) and not held_trip(q), "H arrives beside the hall's stone, released")
check(W.over["6,-5111,-3"] == "grug_nether_portal:waystone" and W.over["8,-5111,-6"] == "grug_nether_portal:pane_hall",
	"H the stone and the gate stand after the trip")
-- refusals at the check: left the origin, combat
q.pos = vnew(500, 19.51, 500)
stones.nether_hall.travel(q, {id = "dawnmere"}, function() return at_origin end)
at_origin = false
finish_emerges(0)
check(near(q.pos, vnew(500, 19.51, 500)) and feeds.hal == "Travel canceled." and not held_trip(q),
	"H left the stone meanwhile: canceled, released")
at_origin = true
stones.nether_hall.travel(q, {id = "dawnmere"}, function() return at_origin end)
q.combat = true
finish_emerges(0)
q.combat = false
check(near(q.pos, vnew(500, 19.51, 500)) and feeds.hal == "Cannot travel in combat." and not held_trip(q),
	"H combat meanwhile: canceled")
-- behind a Nether reset: refused (RESET's trip home goes first)
q.behind = true
check(stones.nether_hall.refuse(q) == "The Nether was renewed; that waystone cannot be reached now.",
	"H behind a Nether reset: refused")
q.behind = false
-- the stone's side not free: refused, reported
reset_world()
near_fn = boot()
for _, c in ipairs({"7,-5111,-3", "5,-5111,-3", "6,-5111,-2", "6,-5111,-4"}) do W.over[c] = "stone" end
q = new_player("ida", {pos = vnew(500, 19.51, 500)})
severes = {}
stones.nether_hall.travel(q, {id = "dawnmere"}, function() return true end)
finish_emerges(0)
check(near(q.pos, vnew(500, 19.51, 500)) and severes[#severes] == "nether_portal:hall_stone_cell" and
	not held_trip(q), "H no free side at the stone: stays, released, reported")
-- no room for the stone itself: refused, reported once
reset_world()
near_fn = boot()
W.over["6,-5111,-3"] = "stone"
q = new_player("jon", {pos = vnew(500, 19.51, 500)})
severes = {}
stones.nether_hall.travel(q, {id = "dawnmere"}, function() return true end)
finish_emerges(0)
check(near(q.pos, vnew(500, 19.51, 500)) and severes[1] == "nether_portal:hall_stone" and
	feeds.jon == "The Arrival Hall cannot be reached right now.", "H no room for the stone: refused, reported")
check(stones.nether_hall.pos == nil, "H a stone that could not stand has no position: nobody discovers it")
-- no layout: the row stays (the discovery is kept), without a place, refused
reset_world()
near_fn = boot({no_layout = true})
q = new_player("kim", {pos = vnew(500, 19.51, 500)})
check(stones.nether_hall and stones.nether_hall.pos == nil and
	stones.nether_hall.refuse(q) == "The way to the Nether is sealed.", "H no layout: kept, no place, sealed")
-- GEN's spot when the layout has one, well formed; else the fallback
reset_world()
near_fn = boot({waystone = {x = 2, y = -5111, z = 5}})
check(grug_nether_portal.stone_spot(grug_mapgen.nether).x == 2 and
	grug_nether_portal.stone_spot(grug_mapgen.nether).z == 5, "H GEN's hall.waystone taken")
-- GEN's merge: a layout without the spot is the generator's fault: loud, and no stone
for label, bad in pairs({missing = false, text = "here", fraction = {x = 2.5, y = -5111, z = 5},
		strings = {x = "2", y = -5111, z = 5}}) do
	reset_world()
	near_fn = boot({waystone = bad})
	severes = {}
	local s1 = grug_nether_portal.stone_spot(grug_mapgen.nether)
	grug_nether_portal.stone_spot(grug_mapgen.nether)
	grug_nether_portal.hall_portal_now()
	local stone_nodes = 0
	for _, v in pairs(W.over) do if v == "grug_nether_portal:waystone" then stone_nodes = stone_nodes + 1 end end
	check(s1 == nil and #severes == 1 and severes[1] == "nether_portal:no_waystone_spot" and stone_nodes == 0 and
		stones.nether_hall.pos == nil, "H hall.waystone " .. label .. ": reported once, no stone, no place")
end
-- after a Nether reset the new layout's hall: the row follows the layout of this start
reset_world()
near_fn = boot({record = 1, waystone = {x = -4, y = -5111, z = 7}})
check(grug_nether_portal.stone_spot(grug_mapgen.nether).x == -4 and
	grug_nether_portal.stone_spot(grug_mapgen.nether).z == 7, "H after a Nether reset: the new hall's stone")

-- GEN's reserved spot (`hall.portal`, optional): used first when the layout has one
reset_world()
near_fn = boot()
grug_mapgen.nether.hall.portal = {x = 6, y = -5111, z = -9, axis = "x", side = 1}
grug_nether_portal.hall_portal_now()
check(W.over["6,-5111,-9"] == "grug_nether_portal:pane_hall" and W.over["8,-5111,-6"] == nil,
	"C GEN's hall.portal is taken first")
reset_world()
near_fn = boot()
grug_mapgen.nether.hall.portal = {x = 6, y = -5111, z = -9, axis = "y", side = 1}
grug_nether_portal.hall_portal_now()
check(W.over["8,-5111,-6"] == "grug_nether_portal:pane_hall", "C a malformed hall.portal: the candidates")
for label, bad in pairs({boolean = true, number = 7, text = "spot",
		["string coordinates"] = {x = "6", y = -5111, z = -9, axis = "x", side = 1},
		["a fraction"] = {x = 6.5, y = -5111, z = -9, axis = "x", side = 1},
		["side 0"] = {x = 6, y = -5111, z = -9, axis = "x", side = 0}}) do
	reset_world()
	near_fn = boot()
	grug_mapgen.nether.hall.portal = bad
	local ok = pcall(grug_nether_portal.hall_portal_now)
	check(ok and W.over["8,-5111,-6"] == "grug_nether_portal:pane_hall", "C hall.portal as " .. label ..
		": ignored, no crash")
end
for _, name in ipairs({"pane", "frame", "keystone", "pane_hall", "frame_hall", "keystone_hall"}) do
	local def = core.registered_nodes["grug_nether_portal:" .. name]
	check(def and def.groups.nether_keep == 1 and def.diggable == false, "C " .. name ..
		" is kept by the generator (nether_keep) and cannot be dug")
end

if #failures > 0 then
	for _, f in ipairs(failures) do print("FAIL " .. f) end
	error(("R90 ENTRY FAIL %d of %d"):format(#failures, checks), 0)
end
print("R90 ENTRY PASS checks=" .. checks)
