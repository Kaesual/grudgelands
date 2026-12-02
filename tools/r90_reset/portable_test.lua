-- Round 90 lane RESET portable test: the Nether reset (round90-plan.md §3.1,
-- docs/technical/upgrade-contract.md §6). Loads the REAL files under minimal
-- `core` stubs:
--
--   A. the number, the records and the trigger (grug_core/nether_reset.lua
--      over the real map_reset.lua and nether.lua): the Nether's number is
--      grug_reset_nether plus the map reset's applied value, a number above
--      the world's record clears, the record follows after every mod, a full
--      map reset is a Nether reset, both at once count once, a failing clear
--      stops the load, a start that stops before the record clears again;
--   B. the check at the first server step: the marker block read from the map
--      without generating it; a raise without the delete reported
--      [GRUG-SEVERE] with a stop on every start until the delete; a delete
--      without the raise reported at every start while the server plays on,
--      its marker block generated again, so a raise-only repair finds it and stops
--      and the whole reset repairs it; a lowered setting reported; the marker
--      generated when missing and confirmed at the shutdown or when seen;
--   C. the character (the real grug_classes/selection.lua and
--      grug_factions/init.lua): behind the record and in the band, or at the
--      waiting point after an interrupted move, it is held, waits at the
--      waiting point, and once the preparation is ready goes the way a death
--      outside the Nether goes (grug_home.respawn), its Nether-bound player
--      state cleared before its record is written; anywhere else it catches
--      up where it stands; a map reset's relocation catches up too; a failed
--      home disconnects with the record unwritten and the next join retries;
--      new characters record the world's value;
--   D. the declaration (the 0.90.0 Nether reset, the band's bound equal to
--      the zone's top) and the setting's entry.
--
-- Usage (repo root): luajit tools/r90_reset/portable_test.lua [repo]
grug_sounds = {play = function() return false end, CLICK_STYLE = ""}
grug_inventory = {give = function(player, stack)
	return player:get_inventory():add_item("main", stack)
end}
local repo = arg and arg[1] or "."
local failures, checks = 0, 0
local function check(ok, label)
	checks = checks + 1
	if not ok then
		failures = failures + 1
		print("FAIL " .. label)
	end
	return ok
end
local function eq(actual, expected, label)
	return check(actual == expected, label .. " (got " .. tostring(actual) ..
		", expected " .. tostring(expected) .. ")")
end
local function read(path)
	local f = assert(io.open(path, "rb"), "cannot read " .. path)
	local text = f:read("*a")
	f:close()
	return text
end
local function noop() end
local function deep_copy(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in pairs(value) do out[k] = deep_copy(v) end
	return out
end
table.copy = deep_copy

-- A mod storage / meta on a plain table ("" deletes, like the engine).
local function new_store(t)
	t = t or {}
	local s = {data = t}
	function s.get_string(_, k) return t[k] or "" end
	function s.set_string(_, k, v)
		if v == "" then t[k] = nil else t[k] = v end
	end
	function s.get_int(_, k) return math.floor(tonumber(t[k]) or 0) end
	function s.set_int(_, k, v) t[k] = tostring(v) end
	return s
end
vector = {
	offset = function(p, x, y, z) return {x = p.x + x, y = p.y + y, z = p.z + z} end,
	distance = function(a, b)
		return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2)
	end,
}

local CORE = repo .. "/mods/CORE/grug_core"
local ZONE = dofile(CORE .. "/nether.lua")
local SEVERE = dofile(CORE .. "/severe.lua")

-- One start of grug_core's two reset files: `settings` (the two settings as
-- text), `world` (grug_core's mod storage), `map` (node name by "x,y,z" of
-- the blocks in the database). Returns the game table and the stub's record.
local function boot(settings, world, map)
	local run = {mods_loaded = {}, newplayer = {}, join = {}, after = {}, delays = {},
		shutdown = {},
		logs = {}, errors = {}, chats = {}, loaded = {}, emerges = {}, shutdowns = {}}
	core = {
		EMERGE_CANCELLED = 0, EMERGE_ERRORED = 1, EMERGE_FROM_MEMORY = 2,
		EMERGE_FROM_DISK = 3, EMERGE_GENERATED = 4,
		settings = {get = function(_, key) return settings[key] end},
		get_mod_storage = function() return new_store(world) end,
		register_on_mods_loaded = function(fn) run.mods_loaded[#run.mods_loaded + 1] = fn end,
		register_on_newplayer = function(fn) run.newplayer[#run.newplayer + 1] = fn end,
		register_on_joinplayer = function(fn) run.join[#run.join + 1] = fn end,
		register_on_shutdown = function(fn) run.shutdown[#run.shutdown + 1] = fn end,
		after = function(delay, fn)
			run.after[#run.after + 1] = fn
			run.delays[#run.after] = delay
		end,
		log = function(level, text)
			run.logs[#run.logs + 1] = level .. " " .. text
			if level == "error" then run.errors[#run.errors + 1] = text end
		end,
		chat_send_all = function(text) run.chats[#run.chats + 1] = text end,
		colorize = function(_, s) return s end,
		load_area = function(p) run.loaded[#run.loaded + 1] = p end,
		get_node_or_nil = function(p)
			-- A block load_area found nowhere is a blank one: "ignore".
			return {name = map[p.x .. "," .. p.y .. "," .. p.z] or "ignore"}
		end,
		emerge_area = function(a, b, cb) run.emerges[#run.emerges + 1] = {a, b, cb} end,
		request_shutdown = function(msg, reconnect, delay)
			run.shutdowns[#run.shutdowns + 1] = {msg, reconnect, delay}
		end,
	}
	local game = {nether = ZONE, severe = SEVERE}
	grug_core = game
	dofile(CORE .. "/map_reset.lua")
	dofile(CORE .. "/nether_reset.lua")
	return game, run
end
local function all(list) for _, fn in ipairs(list) do fn() end end
local function meta_player(name, t)
	local meta = new_store(t)
	return {get_meta = function() return meta end,
		get_player_name = function() return name end}
end

--
-- A. The number, the records and the trigger.
--
do
	local world, map = {}, {}
	local g, run = boot({}, world, map)
	local M = g.nether_reset
	eq(M.pending(), false, "A a fresh world: nothing pending")
	eq(M.applied, 0, "A ...applied 0")
	local ran = 0
	M.clear("x", function() ran = ran + 1 end)
	eq(ran, 0, "A no reset: a clear does not run")
	all(run.mods_loaded)
	eq(world.reset_nether, nil, "A no reset: no world record written")

	g, run = boot({grug_reset_nether = "1"}, world, map)
	M = g.nether_reset
	eq(M.pending(), true, "A grug_reset_nether 1 above the missing record: pending")
	eq(M.applied, 1, "A ...applied 1")
	M.clear("x", function() ran = ran + 1 end)
	eq(ran, 1, "A a pending reset runs the clear")
	eq(world.reset_nether, nil, "A the world record waits for every mod")
	-- A start that stops here (no mods_loaded) runs the clears again next time.
	g, run = boot({grug_reset_nether = "1"}, world, map)
	M = g.nether_reset
	M.clear("x", function() ran = ran + 1 end)
	eq(ran, 2, "A a start that stopped before the record clears again")
	all(run.mods_loaded)
	eq(world.reset_nether, "1", "A the world record is written after every mod")
	eq(world.reset_world, nil, "A ...the map reset's record is not touched")

	g, run = boot({grug_reset_nether = "1"}, world, map)
	M = g.nether_reset
	eq(M.pending(), false, "A the same setting again: nothing pending")
	eq(M.applied, 1, "A ...applied stays 1")

	-- A full map reset is a Nether reset: the number follows grug_reset_world.
	g, run = boot({grug_reset_nether = "1", grug_reset_world = "1"}, world, map)
	M = g.nether_reset
	eq(g.map_reset.pending(), true, "A a raised grug_reset_world: the map reset is pending")
	eq(M.pending(), true, "A ...and so is the Nether reset")
	eq(M.applied, 2, "A ...with the number 1 + 1")
	all(run.mods_loaded)
	eq(world.reset_nether, "2", "A ...recorded")
	-- Both raised at once count once.
	g, run = boot({grug_reset_nether = "2", grug_reset_world = "2"}, world, map)
	M = g.nether_reset
	eq(M.pending() and M.applied, 4, "A both raised: one reset, number 4")
	ran = 0
	M.clear("x", function() ran = ran + 1 end)
	eq(ran, 1, "A ...one clear")
	all(run.mods_loaded)
	g = boot({grug_reset_nether = "2", grug_reset_world = "2"}, world, map)
	eq(g.nether_reset.pending(), false, "A ...and the next start applies nothing")

	g, run = boot({grug_reset_nether = "3", grug_reset_world = "2"}, world, map)
	local ok, err = pcall(g.nether_reset.clear, "the test state",
		function() error("disk full") end)
	check(not ok and tostring(err):find("clearing the test state failed", 1, true) ~= nil and
		tostring(err):find("disk full", 1, true) ~= nil,
		"A a failing clear stops the load with a clear error: " .. tostring(err))
	g = boot({grug_reset_nether = "junk", grug_reset_world = "2"}, {reset_world = "2"}, map)
	eq(g.nether_reset.applied, 2, "A a non-number setting reads as 0")
end

--
-- B. The check at the first server step.
--
local MARKER = ZONE.TOP_Y
eq(math.floor(MARKER / 16), -313, "B the marker block is map block y -313, the platform's bound")
local MKEY = "0," .. MARKER .. ",0"
local function shutdown(run, fns)
	for _, fn in ipairs(fns or run.shutdown) do fn() end
end
do
	local world, map = {}, {}
	-- A fresh world: the marker is missing, nothing to judge; it is generated
	-- and confirmed by the shutdown that saves it.
	local g, run = boot({}, world, map)
	all(run.mods_loaded)
	eq(#run.after, 1, "B the check waits for the first server step")
	all(run.after)
	eq(#run.loaded, 1, "B the marker block is loaded from the map")
	check(run.loaded[1] and run.loaded[1].x == 0 and run.loaded[1].y == MARKER and
		run.loaded[1].z == 0, "B ...at x = z = 0 on the band's top")
	eq(#run.shutdowns, 0, "B a fresh world is not stopped")
	eq(#run.emerges, 1, "B the missing marker is generated")
	check(run.delays[2] and run.delays[2] >= 10, "B ...after the first mod-storage commit (" ..
		tostring(run.delays[2]) .. " s)")
	eq(world.reset_nether_marker, nil, "B ...not confirmed before it is saved")
	run.emerges[1][3](nil, core.EMERGE_GENERATED, 0)
	map[MKEY] = "default:stone"
	shutdown(run)
	eq(world.reset_nether_marker, "0", "B ...confirmed at the shutdown that saves it")

	-- The platform's operation: the band deleted, the setting raised.
	map[MKEY] = nil
	g, run = boot({grug_reset_nether = "1"}, world, map)
	all(run.mods_loaded)
	all(run.after)
	eq(#run.shutdowns, 0, "B delete and raise: the start plays on")
	eq(#run.errors, 0, "B ...with no error")
	eq(#run.emerges, 1, "B ...and the new Nether's marker is generated")
	-- The server stops before the emerge completes: nothing is confirmed.
	shutdown(run)
	eq(world.reset_nether_marker, "0", "B an unfinished emerge confirms nothing")
	map[MKEY] = "default:stone"
	-- The next start finds it and confirms it at once.
	g, run = boot({grug_reset_nether = "1"}, world, map)
	all(run.mods_loaded)
	all(run.after)
	eq(#run.shutdowns + #run.emerges, 0, "B an ordinary start: no stop, no emerge")
	eq(world.reset_nether_marker, "1", "B ...the marker seen in the map is confirmed")

	-- Half one: the setting raised, the delete never ran.
	g, run = boot({grug_reset_nether = "2"}, world, map)
	all(run.mods_loaded)
	all(run.after)
	eq(#run.shutdowns, 1, "B raised without the delete: the server stops")
	eq(run.shutdowns[1] and run.shutdowns[1][2], false, "B ...without a reconnect")
	check(run.errors[1] and run.errors[1]:find("^%[GRUG%-SEVERE%]") ~= nil and
		run.errors[1]:find("still there although grug_reset_nether was raised", 1, true) ~= nil,
		"B ...with a severe line naming the half: " .. tostring(run.errors[1]))
	eq(#run.emerges, 0, "B ...nothing generated")
	shutdown(run)
	eq(world.reset_nether_marker, "1", "B ...nothing confirmed")
	eq(world.reset_nether, "1", "B ...the record goes back to the value before that start")
	-- Restarted without the repair: applied and cleared again, stopped again.
	g, run = boot({grug_reset_nether = "2"}, world, map)
	eq(g.nether_reset.pending(), true, "B a restart without the delete applies the reset again")
	local cleared = 0
	g.nether_reset.clear("x", function() cleared = cleared + 1 end)
	eq(cleared, 1, "B ...its clears run again")
	all(run.mods_loaded)
	all(run.after)
	eq(#run.shutdowns, 1, "B ...and it stops again")
	eq(#run.emerges, 0, "B ...still generating nothing")
	eq(world.reset_nether, "1", "B ...with the record back again")
	-- The platform repeats the delete: the next start applies and clears and
	-- plays on.
	map[MKEY] = nil
	g, run = boot({grug_reset_nether = "2"}, world, map)
	eq(g.nether_reset.pending(), true, "B the repair's start applies the reset")
	all(run.mods_loaded)
	all(run.after)
	eq(#run.shutdowns + #run.errors, 0, "B the repeated delete repairs it")
	eq(world.reset_nether, "2", "B ...and the record follows")
	run.emerges[1][3](nil, core.EMERGE_GENERATED, 0)
	map[MKEY] = "default:stone"
	shutdown(run)
	eq(world.reset_nether_marker, "2", "B ...and its marker is confirmed")

	-- Half two: the band deleted, the setting not raised. Reported, played on
	-- (the user's ruling): the same layout comes back, nothing is cleared.
	map[MKEY] = nil
	g, run = boot({grug_reset_nether = "2"}, world, map)
	eq(g.nether_reset.pending(), false, "B deleted without the raise: nothing applies")
	all(run.mods_loaded)
	all(run.after)
	eq(#run.shutdowns, 0, "B ...the server plays on")
	check(run.errors[1] and run.errors[1]:find("^%[GRUG%-SEVERE%]") ~= nil and
		run.errors[1]:find("deleted but grug_reset_nether was not raised", 1, true) ~= nil,
		"B ...with a severe line naming the half: " .. tostring(run.errors[1]))
	check(run.errors[1] and run.errors[1]:find("delete the map blocks with posy <= -313 again",
		1, true) ~= nil and run.errors[1]:find("set grug_reset_nether to 3", 1, true) ~= nil,
		"B ...naming the whole repair: the delete again and the value the setting needs")
	eq(world.reset_nether_unraised, "2", "B ...the mismatch is remembered")
	eq(#run.emerges, 1, "B ...the marker is generated again")
	run.emerges[1][3](nil, core.EMERGE_GENERATED, 0)
	map[MKEY] = "default:stone"
	shutdown(run)
	-- Restarted without the repair: the marker is back, the report repeats.
	g, run = boot({grug_reset_nether = "2"}, world, map)
	all(run.mods_loaded)
	all(run.after)
	eq(#run.shutdowns, 0, "B a restart without the repair plays on")
	check(run.errors[1] and run.errors[1]:find("not raised", 1, true) ~= nil,
		"B ...and reports again although the marker is back")
	-- A repair that only raises: the band generated since is still there.
	g, run = boot({grug_reset_nether = "3"}, world, map)
	eq(g.nether_reset.pending(), true, "B a raise alone applies")
	all(run.mods_loaded)
	all(run.after)
	eq(#run.shutdowns, 1, "B ...and stops: the band played on is still in the map")
	check(run.errors[1] and run.errors[1]:find("still there", 1, true) ~= nil,
		"B ...as a raise without the delete")
	eq(world.reset_nether_unraised, "2", "B ...the mismatch stays until a clean reset")
	-- The whole repair: deleted again, raised.
	map[MKEY] = nil
	g, run = boot({grug_reset_nether = "3"}, world, map)
	local cleared = 0
	g.nether_reset.clear("x", function() cleared = cleared + 1 end)
	all(run.mods_loaded)
	all(run.after)
	eq(#run.shutdowns + #run.errors, 0, "B the whole Nether reset repairs it")
	eq(cleared, 1, "B ...clearing the old Nether's state")
	eq(g.nether_reset.applied, 3, "B ...with the new number")
	eq(world.reset_nether_unraised, nil, "B ...and the mismatch is forgotten")
	run.emerges[1][3](nil, core.EMERGE_GENERATED, 0)
	shutdown(run)
	eq(world.reset_nether_marker, "3", "B ...its marker confirmed again")

	-- A missing marker nobody saw for this number is no verdict.
	g, run = boot({grug_reset_nether = "3"}, {reset_nether = "3", reset_nether_marker = "2"}, {})
	all(run.after)
	eq(#run.shutdowns, 0, "B an unconfirmed marker: no verdict")
	eq(#run.emerges, 1, "B ...it is generated")

	-- A lowered setting is reported and plays on.
	g, run = boot({grug_reset_nether = "1"}, {reset_nether = "3", reset_nether_marker = "3"},
		{[MKEY] = "default:stone"})
	eq(g.nether_reset.pending(), false, "B a lowered setting applies nothing")
	eq(g.nether_reset.applied, 3, "B ...the record stays the applied value")
	all(run.after)
	check(run.errors[1] and run.errors[1]:find("lowered", 1, true) ~= nil,
		"B ...and is reported: " .. tostring(run.errors[1]))
	check(run.errors[1] and run.errors[1]:find("needs grug_reset_nether = 4", 1, true) ~= nil,
		"B ...with the value the next reset needs (record 3 + 1 - map 0)")
	eq(#run.shutdowns, 0, "B ...without a stop")

	local M = g.nether_reset
	eq(M.verdict(true, true, false), "not_deleted", "B verdict: applied, still there")
	eq(M.verdict(true, false, true), nil, "B verdict: applied and deleted")
	eq(M.verdict(false, false, true), "not_raised", "B verdict: deleted, not applied, seen before")
	eq(M.verdict(false, false, false), nil, "B verdict: never seen")
	eq(M.verdict(false, true, true), nil, "B verdict: an ordinary start")
end

-- The states the platform names (its answer of 2026-11-29, section 5),
-- each passing without a stop and without a severe line, and the stop's
-- loop under the platform's restart policy (every 10 s, indefinitely).
local function copy(t)
	local out = {}
	for k, v in pairs(t) do out[k] = v end
	return out
end
local function snapshot(t)
	local keys = {}
	for k, v in pairs(t) do keys[#keys + 1] = k .. "=" .. tostring(v) end
	table.sort(keys)
	return table.concat(keys, " ")
end
local function quiet(run, label)
	eq(#run.shutdowns, 0, label .. ": no stop")
	eq(#run.errors, 0, label .. ": no severe line")
end
do
	-- (a) A realm created on 0.90.0 or later whose Nether was never
	-- generated: no blocks, no marker, the setting absent.
	local world, map = {}, {}
	local g, run = boot({}, world, map)
	all(run.mods_loaded)
	all(run.after)
	quiet(run, "P(a) a new realm, Nether never generated")
	shutdown(run)
	g, run = boot({}, world, map)
	all(run.mods_loaded)
	all(run.after)
	quiet(run, "P(a) ...and its next start")

	-- (b) After a full map reset: grug_reset_world raised alone,
	-- grug_reset_nether absent, the map empty.
	world, map = {reset_world = "1", reset_nether = "1", reset_nether_marker = "1"},
		{[MKEY] = "default:stone"}
	g, run = boot({grug_reset_world = "1"}, world, map)
	all(run.after)
	quiet(run, "P(b) the realm before the map reset")
	map = {}
	g, run = boot({grug_reset_world = "2"}, world, map)
	eq(g.nether_reset.pending() and g.nether_reset.applied, 2,
		"P(b) a map reset with grug_reset_nether absent is a Nether reset")
	all(run.mods_loaded)
	all(run.after)
	quiet(run, "P(b) after a full map reset")

	-- (c) Raised, nobody entered the Nether, reset again; once with a start
	-- shorter than the marker's delay (no marker), once with a longer one.
	world, map = {reset_nether = "1", reset_nether_marker = "1"}, {}
	g, run = boot({grug_reset_nether = "2"}, world, map)
	all(run.mods_loaded)
	run.after[1]()
	quiet(run, "P(c) a reset, its start stopped within 15 s")
	shutdown(run)
	eq(world.reset_nether_marker, "1", "P(c) ...confirms no marker")
	g, run = boot({grug_reset_nether = "3"}, world, map)
	all(run.mods_loaded)
	all(run.after)
	quiet(run, "P(c) ...reset again")
	run.emerges[1][3](nil, core.EMERGE_GENERATED, 0)
	map[MKEY] = "default:stone"
	shutdown(run)
	eq(world.reset_nether_marker, "3", "P(c) a start past the delay confirms its marker")
	map[MKEY] = nil
	g, run = boot({grug_reset_nether = "4"}, world, map)
	all(run.mods_loaded)
	all(run.after)
	quiet(run, "P(c) ...reset again (the delete took the marker)")

	-- (d) A restore of map, mod storage and the counters together, also to
	-- a state before a later reset.
	world, map = {reset_nether = "4", reset_nether_marker = "4"}, {[MKEY] = "default:stone"}
	local saved_world, saved_map = copy(world), copy(map)
	map[MKEY] = nil
	g, run = boot({grug_reset_nether = "5"}, world, map)
	all(run.mods_loaded)
	all(run.after)
	run.emerges[1][3](nil, core.EMERGE_GENERATED, 0)
	map[MKEY] = "default:stone"
	shutdown(run)
	quiet(run, "P(d) the later reset")
	g, run = boot({grug_reset_nether = "4"}, saved_world, saved_map)
	eq(g.nether_reset.pending(), false, "P(d) a restore to before it applies nothing")
	all(run.mods_loaded)
	all(run.after)
	quiet(run, "P(d) ...and plays on quietly")

	-- The stop's loop: setting raised, blocks not deleted, restarted again and
	-- again. Every start writes the severe line and stops; mod storage stays
	-- exactly as it was (the record put back, nothing confirmed or added).
	world, map = {reset_nether = "4", reset_nether_marker = "4"}, {[MKEY] = "default:stone"}
	local before = snapshot(world)
	for i = 1, 3 do
		g, run = boot({grug_reset_nether = "5"}, world, map)
		all(run.mods_loaded)
		all(run.after)
		shutdown(run)
		eq(#run.shutdowns, 1, "L start " .. i .. " stops")
		eq(#run.errors, 1, "L start " .. i .. " writes the severe line once")
		eq(snapshot(world), before, "L start " .. i .. " leaves mod storage as it was")
		eq(#run.emerges, 0, "L start " .. i .. " generates nothing")
	end
	-- Blocks gone, setting not raised: the severe line at every start.
	world, map = {reset_nether = "4", reset_nether_marker = "4"}, {}
	for i = 1, 3 do
		g, run = boot({grug_reset_nether = "4"}, world, map)
		all(run.mods_loaded)
		all(run.after)
		if run.emerges[1] then run.emerges[1][3](nil, core.EMERGE_GENERATED, 0) end
		map[MKEY] = "default:stone"
		shutdown(run)
		eq(#run.shutdowns, 0, "U start " .. i .. " plays on")
		check(run.errors[1] and run.errors[1]:find("not raised", 1, true) ~= nil and
			run.errors[1]:find("set grug_reset_nether to 5", 1, true) ~= nil,
			"U start " .. i .. " writes the severe line with the value needed")
	end
	-- Its repair, the platform's "run the reset again" (delete, raise): clean.
	map = {}
	g, run = boot({grug_reset_nether = "5"}, world, map)
	local cleared = 0
	g.nether_reset.clear("x", function() cleared = cleared + 1 end)
	all(run.mods_loaded)
	all(run.after)
	quiet(run, "U the platform's repair")
	check(g.nether_reset.pending() and cleared == 1, "U ...applies and clears")
	eq(world.reset_nether_unraised, nil, "U ...and forgets the mismatch")
end

-- Character records on the module alone.
do
	local g, run = boot({grug_reset_nether = "2"}, {reset_nether = "1"}, {})
	local M = g.nether_reset
	local old = meta_player("old", {["grug_classes:race"] = "human",
		["grug_core:reset_nether"] = "1"})
	eq(M.behind(old), true, "A a character below the record is behind")
	local raceless = meta_player("raceless", {})
	eq(M.behind(raceless), false, "A a character without a race never is")
	for _, fn in ipairs(run.join) do fn(raceless) end
	eq(raceless:get_meta():get_int("grug_core:reset_nether"), 2,
		"A a join without a race records the world's value")
	local joined = meta_player("joined", {["grug_classes:race"] = "orc"})
	for _, fn in ipairs(run.join) do fn(joined) end
	eq(joined:get_meta():get_string("grug_core:reset_nether"), "",
		"A a join with a race writes no record by itself")
	local new = meta_player("new", {})
	for _, fn in ipairs(run.newplayer) do fn(new) end
	eq(new:get_meta():get_int("grug_core:reset_nether"), 2, "A on_newplayer records it")
	local seen
	M.register_on_relocate(function(p) seen = p:get_meta():get_int("grug_core:reset_nether") end)
	M.caught_up(old)
	eq(seen, 1, "A the Nether-bound player state goes before the record is written")
	eq(old:get_meta():get_int("grug_core:reset_nether"), 2, "A ...then the record follows")
	eq(M.in_band({x = 5, y = ZONE.TOP_Y + 1, z = 5}), false, "A above the border: not in the band")
	eq(M.in_band({x = 5, y = ZONE.TOP_Y, z = 5}), true, "A the border chunk's top is")
	eq(M.in_band({x = 5, y = -6000, z = 5}), true, "A ...and the Nether below")
end

--
-- C. The character, on the real character creation.
--
local after_queue, emerges, chat, disconnects, errors = {}, {}, {}, {}, {}
local callbacks = {join = {}, newplayer = {}, leave = {}, fields = {}, mods_loaded = {}}
local players, holds, progress_listeners = {}, {}, {}
local current_mod = "sfinv"
local modpaths = {
	sfinv = repo .. "/mods/BASE/sfinv",
	grug_core = CORE,
	grug_factions = repo .. "/mods/PLAYER/grug_factions",
	grug_classes = repo .. "/mods/PLAYER/grug_classes",
}
local world_storage = {reset_world = "1", reset_nether = "1"}
local settings = {grug_reset_world = "1", grug_reset_nether = "1"}
local marker_checks = 0
core = {
	EMERGE_CANCELLED = 0, EMERGE_ERRORED = 1, EMERGE_FROM_MEMORY = 2,
	EMERGE_FROM_DISK = 3, EMERGE_GENERATED = 4,
	settings = {get = function(_, key) return settings[key] end},
	get_mod_storage = function() return new_store(world_storage) end,
	log = function(level, text) if level == "error" then errors[#errors + 1] = text end end,
	get_modpath = function(name) return modpaths[name] end,
	get_current_modname = function() return current_mod end,
	global_exists = function(name) return rawget(_G, name) ~= nil end,
	get_player_window_information = function() return nil end,
	formspec_escape = function(s) return (s:gsub("[%[%];,\\]", "\\%0")) end,
	colorize = function(_, s) return s end,
	chat_send_player = function(name, msg) chat[#chat + 1] = name .. ": " .. msg end,
	chat_send_all = noop,
	after = function(_, fn) after_queue[#after_queue + 1] = fn end,
	get_player_by_name = function(name) return players[name] end,
	show_formspec = noop, close_formspec = noop,
	load_area = function() marker_checks = marker_checks + 1 end,
	-- The platform deleted the band: the marker block is not in the map.
	get_node_or_nil = function() return {name = "ignore"} end,
	emerge_area = function(a, _, cb)
		if a.y == ZONE.TOP_Y then marker_checks = marker_checks + 10 return end
		emerges[#emerges + 1] = cb
	end,
	request_shutdown = function() error("C must never stop the server") end,
	disconnect_player = function(name, reason)
		disconnects[#disconnects + 1] = name .. ": " .. reason
	end,
	check_player_privs = function() return true end,
	register_on_joinplayer = function(fn) table.insert(callbacks.join, fn) end,
	register_on_newplayer = function(fn) table.insert(callbacks.newplayer, fn) end,
	register_on_leaveplayer = function(fn) table.insert(callbacks.leave, fn) end,
	register_on_player_receive_fields = function(fn)
		table.insert(callbacks.fields, {fn = fn, mod = current_mod})
	end,
	register_on_mods_loaded = function(fn) table.insert(callbacks.mods_loaded, fn) end,
	register_on_shutdown = noop,
	register_globalstep = noop, register_chatcommand = noop,
	register_on_player_hpchange = noop, register_on_respawnplayer = noop,
	register_on_punchplayer = noop, register_on_dieplayer = noop,
}
minetest = core
function dump(v) return tostring(v) end
local function run_after()
	while #after_queue > 0 do
		local queue = after_queue
		after_queue = {}
		for _, fn in ipairs(queue) do fn() end
	end
end

local prep = {mode = "starts", completed = 0, total = 10, percent = 0, ready = false, failed = false}
grug_core = {
	factions = {
		accord = {id = "accord", name = "Accord", color = "#3f6fce"},
		throng = {id = "throng", name = "Throng", color = "#c41e3a"},
	},
	faction_ids = {"accord", "throng"},
	FLASH_COLOR = {error = 0xff4444, notice = 0xf0e6c8},
	zone_authority_installed = function() return true end,
	world_preparation_status = function() return deep_copy(prep) end,
	register_on_preparation_progress = function(fn)
		progress_listeners[#progress_listeners + 1] = fn
	end,
	starts_ready = function() return prep.ready and 6 or 0, 6 end,
	starts_preload_failed = function() return prep.failed end,
	request_starts_preload = function() return true end,
	hold_movement = function(p, name) holds[p:get_player_name()] = name end,
	release_movement = function(p, name)
		if holds[p:get_player_name()] == name then holds[p:get_player_name()] = nil end
	end,
	invalidate_combat_identity = noop,
	create_tag_carrier = function() return {} end,
	set_tag_carrier_text = noop, remove_tag_carrier = noop,
	start_position = function(faction, race)
		return {x = faction == "accord" and 100 or -100, y = 10, z = race and #race or 0}
	end,
	nether = ZONE, severe = SEVERE,
}
local function notify_progress()
	for _, fn in ipairs(progress_listeners) do fn(grug_core.world_preparation_status()) end
end

-- The home a death outside the Nether gives (grug_home/travel.lua): its first
-- teleport goes straight to the arrival and holds there; `home_ok` false is a
-- home that cannot be prepared at all (no row).
local HOME = {x = 500, y = 20, z = 500}
local home_ok, respawns = true, {}
grug_home = {respawn = function(p)
	respawns[#respawns + 1] = p:get_player_name() .. "@" .. p.pos.y
	if not home_ok then return false end
	p:set_pos(HOME)
	holds[p:get_player_name() .. ":respawn"] = "grug_home:respawn"
	return true
end}

local Player = {}
Player.__index = Player
-- What the engine saves with a player: its meta and its position.
local saved_meta, saved_pos = {}, {}
local function make_player(name)
	saved_meta[name] = saved_meta[name] or {}
	return setmetatable({name = name, meta = new_store(saved_meta[name]),
		armor = {fleshy = 100}, pos = saved_pos[name] or {x = 7, y = 9, z = 7}, hp = 20,
		huds = {}, hud_next = 0, inventory_formspec = ""}, Player)
end
function Player:get_player_name() return self.name end
function Player:get_meta() return self.meta end
local empty_slot = {is_empty = function() return true end}
function Player:get_inventory()
	return {add_item = noop, set_stack = noop, get_stack = function() return empty_slot end}
end
function Player:get_armor_groups() return deep_copy(self.armor) end
function Player:set_armor_groups(g) self.armor = g end
function Player:set_inventory_formspec(fs) self.inventory_formspec = fs end
function Player:hud_add(def)
	self.hud_next = self.hud_next + 1
	self.huds[self.hud_next] = deep_copy(def)
	return self.hud_next
end
function Player:hud_change(id, stat, value) self.huds[id][stat] = value end
function Player:hud_remove(id) self.huds[id] = nil end
function Player:set_pos(p) self.pos = p end
function Player:get_pos() return self.pos end
function Player:get_hp() return self.hp end
function Player:set_hp(hp) self.hp = hp end
function Player:get_properties() return {hp_max = 20} end
function Player:set_nametag_attributes() end

local function join(name, is_new)
	local p = make_player(name)
	players[name] = p
	if is_new then
		for _, fn in ipairs(callbacks.newplayer) do fn(p) end
	end
	for _, fn in ipairs(callbacks.join) do fn(p) end
	run_after()
	return p
end
local function leave(p)
	for _, fn in ipairs(callbacks.leave) do fn(p, false) end
	saved_pos[p.name] = p.pos
	players[p.name] = nil
end

-- The real files in dependency order.
current_mod = "sfinv"
dofile(repo .. "/mods/BASE/sfinv/api.lua")
sfinv.register_page("sfinv:crafting", {title = "Home", get = function() return "SFINV_HOME" end})
current_mod = "grug_core"
dofile(CORE .. "/ui.lua")
dofile(CORE .. "/hud_layout.lua")
dofile(CORE .. "/map_reset.lua")
dofile(CORE .. "/nether_reset.lua")
current_mod = "grug_factions"
dofile(repo .. "/mods/PLAYER/grug_factions/init.lua")
current_mod = "grug_classes"
do
	local real_dofile = dofile
	dofile = function(path)
		if path:match("/scout%.lua$") or path:match("/selection%.lua$") or
			path:match("/creation_window%.lua$") or path:match("/creation_camera%.lua$") then
			if path:match("/selection%.lua$") then
				grug_classes.apply_stats = noop
				grug_classes.get_max_hp = function() return 20 end
			end
			return real_dofile(path)
		end
		return nil
	end
	real_dofile(repo .. "/mods/PLAYER/grug_classes/init.lua")
	dofile = real_dofile
end
for _, fn in ipairs(callbacks.mods_loaded) do fn() end
-- The Nether reset of this start: grug_reset_nether 1 over grug_reset_world 1.
eq(grug_core.nether_reset.applied, 2, "C the world applies the Nether number 2")
eq(world_storage.reset_nether, "2", "C ...and records it")
run_after()
eq(marker_checks, 11, "C the check ran once (the band deleted: no stop, the marker generated)")
-- ENTRY's stored hall respawn on a stand-in, cleared through the hook.
local cleared = {}
grug_core.nether_reset.register_on_relocate(function(p)
	cleared[#cleared + 1] = p:get_player_name() .. ":" ..
		p:get_meta():get_string("grug_core:reset_nether")
	p:get_meta():set_string("probe:hall_respawn", "")
end)
local arrivals = 0
grug_classes.register_on_arrival(function() arrivals = arrivals + 1 end)

-- A complete character whose map record is current (so only the Nether can
-- move it), its Nether record 1, standing at `pos`.
local function existing(name, race, pos, extra)
	local t = {["grug_factions:faction"] = race == "orc" and "throng" or "accord",
		["grug_classes:race"] = race, ["grug_classes:class"] = "warrior",
		["grug_xp:xp"] = "123456", ["grug_money:copper"] = "777",
		["grug_core:reset_world"] = "1", ["grug_core:reset_nether"] = "1",
		["probe:hall_respawn"] = "1,-5100,1"}
	for k, v in pairs(extra or {}) do t[k] = v end
	saved_meta[name] = t
	saved_pos[name] = pos
end
local function at(p, q) return p.pos.x == q.x and p.pos.y == q.y and p.pos.z == q.z end
local WAIT = {x = 0, y = 31000, z = 0}

-- C1. In the band while the world is prepared: held at the waiting point.
existing("deep", "human", {x = 300, y = -5500, z = 300})
local before = deep_copy(saved_meta.deep)
local d = join("deep", false)
eq(holds.deep, "class_creation", "C1 a character in the band is held at join")
eq(d.armor.immortal, 1, "C1 ...and safe")
check(at(d, WAIT), "C1 ...at the waiting point, out of the new rock")
eq(#respawns, 0, "C1 nothing moves it before the preparation is ready")
eq(saved_meta.deep["grug_core:reset_nether"], "1", "C1 ...and no record yet")
prep.ready, prep.completed, prep.percent = true, 10, 100
notify_progress()
run_after()
eq(respawns[1], "deep@31000", "C1 at readiness it takes the respawn path from the waiting point")
check(at(d, HOME), "C1 ...to its home")
eq(holds.deep, nil, "C1 the creation hold is released")
eq(holds["deep:respawn"], "grug_home:respawn", "C1 ...the respawn's own hold keeps it until it lands")
eq(d.armor.immortal, nil, "C1 no longer immortal")
eq(d.inventory_formspec, "SFINV_HOME", "C1 the inventory is back")
eq(saved_meta.deep["grug_core:reset_nether"], "2", "C1 the record is written")
eq(cleared[1], "deep:1", "C1 the Nether-bound player state went before the record")
eq(saved_meta.deep["probe:hall_respawn"], nil, "C1 ...the stored hall respawn is gone")
eq(saved_meta.deep["grug_core:reset_world"], "1", "C1 no map-reset relocation")
eq(arrivals + #chat, 0, "C1 no arrival flow, no welcome")
local changed = {}
for k, v in pairs(saved_meta.deep) do
	if before[k] ~= v and k ~= "grug_core:reset_nether" then changed[#changed + 1] = k end
end
for k in pairs(before) do
	if saved_meta.deep[k] == nil and k ~= "probe:hall_respawn" then changed[#changed + 1] = k end
end
eq(table.concat(changed, ","), "", "C1 nothing else about the character changes")
leave(d)
d = join("deep", false)
eq(holds.deep, nil, "C1 the next join is an ordinary one")
eq(#respawns, 1, "C1 ...with no second move")
leave(d)

-- C2. In the border chunk, the world ready: moved at once.
existing("border", "orc", {x = -40, y = ZONE.BORDER_BOTTOM_Y, z = 40})
local b = join("border", false)
eq(respawns[2], "border@31000", "C2 the border chunk is the band too")
check(at(b, HOME), "C2 ...moved home")
eq(saved_meta.border["grug_core:reset_nether"], "2", "C2 ...recorded")
leave(b)

-- C3. Above the border: catches up where it stands.
existing("surface", "elf", {x = 10, y = ZONE.TOP_Y + 1, z = 10})
local s = join("surface", false)
eq(holds.surface, nil, "C3 a character above the border is not held")
check(at(s, {x = 10, y = ZONE.TOP_Y + 1, z = 10}), "C3 ...and stays where it stood")
eq(#respawns, 2, "C3 ...no move")
eq(saved_meta.surface["grug_core:reset_nether"], "2", "C3 ...it takes the record")
eq(cleared[#cleared], "surface:1", "C3 ...its Nether-bound state cleared first")
leave(s)

-- C4. A disconnect at the waiting point keeps the move pending.
prep.ready, prep.completed, prep.percent = false, 3, 30
existing("leaver", "orc", {x = 50, y = -6000, z = 50})
local l = join("leaver", false)
check(at(l, WAIT), "C4 held at the waiting point while the world is prepared")
leave(l)
check(saved_pos.leaver.y == 31000, "C4 ...it leaves from there")
eq(saved_meta.leaver["grug_core:reset_nether"], "1", "C4 ...with the record unwritten")
prep.ready, prep.completed, prep.percent = true, 10, 100
notify_progress()
l = join("leaver", false)
eq(respawns[#respawns], "leaver@31000", "C4 the next join from the waiting point moves it home")
check(at(l, HOME), "C4 ...home")
eq(saved_meta.leaver["grug_core:reset_nether"], "2", "C4 ...recorded")
leave(l)

-- C5. No home: disconnected, nothing written, the next join retries.
home_ok = false
existing("homeless", "human", {x = 0, y = -7000, z = 0})
local h = join("homeless", false)
eq(#disconnects, 1, "C5 a home that cannot be prepared disconnects")
check(disconnects[1] and disconnects[1]:find("^homeless: ") ~= nil, "C5 ...that player")
check(errors[#errors] and errors[#errors]:find("homeless", 1, true) ~= nil, "C5 ...and logs it")
eq(saved_meta.homeless["grug_core:reset_nether"], "1", "C5 ...the record unwritten")
leave(h)
home_ok = true
h = join("homeless", false)
check(at(h, HOME), "C5 the retry moves it home")
eq(saved_meta.homeless["grug_core:reset_nether"], "2", "C5 ...and records it")
leave(h)

-- C6. Behind the map reset as well: the map's relocation (the race start)
-- catches up with the Nether in the same step, once.
existing("both", "human", {x = 9, y = -5300, z = 9},
	{["grug_core:reset_world"] = "0", ["grug_core:reset_nether"] = "0"})
local respawns_before, cleared_before = #respawns, #cleared
local o = join("both", false)
eq(#emerges, 1, "C6 the map reset's relocation loads the race start")
emerges[1](nil, core.EMERGE_GENERATED, 0)
run_after()
check(o.pos.x == 100 and o.pos.y == 10, "C6 ...moved to the human start")
eq(#respawns, respawns_before, "C6 ...not by the Nether's path")
eq(saved_meta.both["grug_core:reset_world"], "1", "C6 the map record is written")
eq(saved_meta.both["grug_core:reset_nether"], "2", "C6 ...and the Nether's")
eq(#cleared, cleared_before + 1, "C6 ...its Nether-bound state cleared once")
leave(o)
o = join("both", false)
eq(holds.both, nil, "C6 the next join is an ordinary one")
leave(o)

-- C7. Current with the Nether in the band: not moved (a reconnect below the
-- border is the portal's business).
existing("current", "elf", {x = 3, y = -5800, z = 3}, {["grug_core:reset_nether"] = "2"})
local c = join("current", false)
eq(holds.current, nil, "C7 a character at the world's record is not held")
check(at(c, {x = 3, y = -5800, z = 3}), "C7 ...and stays")
leave(c)

-- C8. New characters record the world's value and are never moved by it.
local n = join("newbie", true)
eq(saved_meta.newbie["grug_core:reset_nether"], "2", "C8 a new character records the value")
leave(n)
eq(#disconnects, 1, "C no other player was disconnected")

--
-- D. The declaration and the setting.
--
do
	local decl = read(repo .. "/tools/web_data/upgrade.json")
	local list = decl:match('"nether_reset": %[([^%]]*)%]')
	check(list ~= nil and list:find('"0.90.0"', 1, true) ~= nil,
		"D the first Nether release declares a Nether reset")
	local bound = tonumber(decl:match('"nether_band_posy": (%-?%d+)'))
	eq(bound, math.floor(ZONE.TOP_Y / 16), "D the declared bound is the zone's top map block")
	local types = read(repo .. "/settingtypes.txt")
	check(types:find("\ngrug_reset_nether (", 1, true) ~= nil and
		types:find("grug_reset_nether %b() int 0 0") ~= nil,
		"D settingtypes.txt lists grug_reset_nether (int, default 0, min 0)")
	check(not read(repo .. "/minetest.conf"):find("grug_reset_nether", 1, true),
		"D the shipped configuration never sets it")
end

if failures > 0 then
	error(("R90 RESET PORTABLE FAIL failures=%d checks=%d"):format(failures, checks), 0)
end
print(("R90 RESET PORTABLE PASS checks=%d"):format(checks))
