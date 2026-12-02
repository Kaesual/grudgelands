-- Disposable engine probe (Round 90 lane RESET: the Nether reset). Never
-- shipped: tools/r90_reset/engine.sh stages it through
-- tools/luanti_headless.sh for seven boots of one world, with real network
-- clients (tools/r43_it/client.py) for the characters "deep" and "surface".
-- Between boots engine.sh does the platform's part on the stopped world: the
-- band's map blocks deleted (y <= -313 in map.sqlite) and/or
-- grug_reset_nether raised.
--
--   boot 1  fresh world: band blocks generated at BAND, the probe's own
--           Nether state written; deep and surface join as new players and
--           leave, saved as complete characters (deep in the band, surface
--           above it, both with a stand-in of Nether-bound player meta);
--           shuts down once the world preparation is ready
--   boot 2  deleted and raised to 1: the state cleared, the band gone; deep
--           is held and sent home (the innkeeper's arrival), surface catches
--           up where it stands, both records 1, the stand-in cleared;
--           band blocks generated again, state written
--   boot 3  raised to 2, nothing deleted: the game stops itself
--   boot 4  restarted without the repair: applied and cleared again, stops
--   boot 5  deleted, setting kept at 2 (the repair of boots 3 and 4):
--           applied and cleared, plays on
--   boot 6  deleted, setting kept at 2: reported, plays on (its marker is
--           generated again, so a raise-only repair finds it)
--   boot 7  raised to 3 without deleting again: the band played on in boot 6
--           is still there, so the game stops itself
-- From boot 3 on each boot writes "boot<N>" as its state after the check, so
-- the next boot's clear (or its absence) shows. A boot that plays on lasts
-- at least 20 s, past the marker's deferred emerge. Each boot logs
-- "RESULT PASS|FAIL" at its shutdown.

local P = "[r90_reset_probe] "
local storage = core.get_mod_storage()
local boot = storage:get_int("boot") + 1
storage:set_int("boot", boot)
local R = grug_core.nether_reset
local BAND = {x = 200, y = -5300, z = 200}
local WAIT = {x = 0, y = 31000, z = 0}
local SETUP = {
	deep = {faction = "accord", race = "human", old = {x = 200.5, y = -5300, z = 200.5}},
	surface = {faction = "throng", race = "orc", old = {x = 300.5, y = 60, z = -300.5}},
}
local EXPECT = {
	{pending = false, applied = 0, state = "", band = false, stops = false, clients = true},
	{pending = true, applied = 1, state = "", band = false, stops = false, clients = true},
	{pending = true, applied = 2, state = "", band = true, stops = true},
	{pending = true, applied = 2, state = "", band = true, stops = true},
	{pending = true, applied = 2, state = "", band = false, stops = false},
	{pending = false, applied = 2, state = "boot5", band = false, stops = false},
	{pending = true, applied = 3, state = "", band = false, stops = true},
}
local expect = EXPECT[boot] or {}
local failures, checks = 0, 0
local clock = 0
local function log(msg) core.log("action", P .. msg) end
local function check(ok, msg)
	checks = checks + 1
	if ok then
		log("ok   " .. msg)
	else
		failures = failures + 1
		core.log("error", P .. "FAIL " .. msg)
	end
	return ok
end
local function ps(pos) return pos and core.pos_to_string(vector.round(pos)) or "nil" end
core.register_globalstep(function(dtime) clock = clock + dtime end)

-- The probe's own Nether-bound state, cleared the way every owner clears.
local state_before = storage:get_string("state")
R.clear("the probe's Nether state", function() storage:set_string("state", "") end)
log(("boot %d: pending %s, applied %d, state before %q after %q"):format(boot,
	tostring(R.pending()), R.applied, state_before, storage:get_string("state")))
check(EXPECT[boot] ~= nil, "boot " .. boot .. " is planned")
check(R.pending() == expect.pending, "boot " .. boot .. ": pending " .. tostring(expect.pending))
check(R.applied == expect.applied, "boot " .. boot .. ": applied " .. tostring(expect.applied))
check(storage:get_string("state") == expect.state,
	"boot " .. boot .. ": the probe's state is " .. ("%q"):format(expect.state or "?"))
if boot >= 3 then
	storage:set_string("state", "boot" .. boot)
end
-- The Nether-bound player stand-in, cleared through the hook.
R.register_on_relocate(function(player)
	player:get_meta():set_string("probe:nether_bound", "")
end)

local self_stop = false
local function finish()
	if self_stop then return end
	self_stop = true
	core.request_shutdown("probe done", false, 0)
end
core.register_on_shutdown(function()
	if expect.stops then
		check(not self_stop and clock < 15, ("the game stopped the server itself (%.1f s)"):
			format(clock))
	else
		check(self_stop, "the game played on until the probe ended the boot")
	end
	log(("RESULT %s checks=%d failures=%d t=%.1fs"):format(failures == 0 and "PASS" or "FAIL",
		checks, failures, clock))
end)

-- Band blocks in the map, read without generating them.
local function band_in_map()
	core.load_area(BAND)
	local node = core.get_node_or_nil(BAND)
	return node ~= nil and node.name ~= "ignore", node and node.name
end
local band_done = not expect.clients
local function generate_band()
	core.emerge_area(BAND, BAND, function(_, action, remaining)
		if remaining > 0 then return end
		core.after(0, function()
			local present, name = band_in_map()
			check(present, ("the band block at %s is generated (%s, action %d)"):
				format(ps(BAND), tostring(name), action))
			storage:set_string("state", "boot" .. boot)
			band_done = true
		end)
	end)
end

core.after(0, function()
	local present, name = band_in_map()
	check(present == expect.band, ("boot %d: band blocks in the map: %s (%s)"):
		format(boot, tostring(expect.band), tostring(name)))
	if expect.clients then
		generate_band()
	end
end)

--
-- The characters (boots 1 and 2).
--
local done = {}
local function all_done()
	return done.deep and done.surface
end
core.register_on_leaveplayer(function(player)
	local name = player:get_player_name()
	local row = SETUP[name]
	if not row then return end
	if boot == 1 then
		local meta = player:get_meta()
		meta:set_string("grug_factions:faction", row.faction)
		meta:set_string("grug_classes:race", row.race)
		meta:set_string("grug_classes:class", "warrior")
		meta:set_string("grug_classes:arriving", "")
		meta:set_string("probe:nether_bound", "1")
		player:set_pos(row.old)
		check(meta:get_int("grug_core:reset_nether") == 0, name .. ": a new character's record is 0")
		log(("setup %s: saved at %s"):format(name, ps(row.old)))
		done[name] = true
	else
		log(("leave %s at %s"):format(name, ps(player:get_pos())))
	end
end)

local function judge(name, tries)
	local player = core.get_player_by_name(name)
	if not player then
		check(false, name .. " stayed until judged")
		done[name] = true
		return
	end
	local busy = grug_core.player_in_creation_stasis(name) or grug_home.is_pending(player)
	if busy and tries > 0 then
		core.after(0.5, function() judge(name, tries - 1) end)
		return
	end
	local pos = player:get_pos()
	local meta = player:get_meta()
	check(not busy, name .. " is released")
	check(meta:get_string("grug_core:reset_nether") == "1", name .. "'s record is 1")
	check(meta:get_string("probe:nether_bound") == "", name .. "'s Nether-bound stand-in is gone")
	-- A record of 0 is never written (map_reset.record writes only a change).
	check(meta:get_int("grug_core:reset_world") == 0, name .. ": no map-reset relocation")
	if name == "deep" then
		local home = grug_home.get(player)
		check(not R.in_band(pos) and vector.distance(pos, WAIT) > 1,
			"deep left the band and the waiting point: " .. ps(pos))
		check(home ~= nil and vector.distance(pos, home.arrival) < 2,
			("deep stands at its home's arrival %s: %s"):format(home and ps(home.arrival) or "nil",
				ps(pos)))
	else
		check(vector.distance(pos, SETUP.surface.old) < 0.1,
			"surface catches up where it stands: " .. ps(pos))
	end
	log(("%s judged at %s"):format(name, ps(pos)))
	done[name] = true
end

core.register_on_joinplayer(function(player)
	local name = player:get_player_name()
	if boot ~= 2 or not SETUP[name] then return end
	log(("join %s at %s, held %s"):format(name, ps(player:get_pos()),
		tostring(grug_core.player_in_creation_stasis(name))))
	if name == "deep" then
		check(grug_core.player_in_creation_stasis(name), "deep is held at join")
		check(vector.distance(player:get_pos(), WAIT) < 1, "deep waits at the waiting point")
	else
		check(not grug_core.player_in_creation_stasis(name), "surface is not held")
	end
	core.after(1, function() judge(name, 30) end)
end)

-- The boot's end: the characters done, the band written, the world ready
-- (boots 1 and 2), and in every boot that plays on 20 s for the marker's
-- deferred emerge (15 s); boots 3, 4 and 7 wait for the game's own stop (a
-- failsafe ends them after 20 s).
local function watch()
	if self_stop then return end
	if expect.stops then
		if clock > 20 then
			check(false, "the game did not stop the server within 20 s")
			finish()
			return
		end
	elseif expect.clients then
		if all_done() and band_done and grug_core.world_preparation_status().ready and
				clock > 20 then
			log("characters, band and preparation done")
			return finish()
		end
		if clock > 200 then
			check(false, "boot " .. boot .. " finished in time")
			return finish()
		end
	elseif clock > 20 then
		return finish()
	end
	core.after(0.5, watch)
end
core.after(1, watch)
