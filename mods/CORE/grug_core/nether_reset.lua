-- The Nether reset (Round 90, plan section 3.1; the upgrade contract's
-- section 6), the shape of map_reset.lua. The platform stops the realm,
-- deletes the band's map blocks (every block at and below the border chunk's
-- top, posy <= -313) and raises the platform-owned setting
-- `grug_reset_nether`; the game does the rest:
--   the world:     the Nether's number is that setting plus the map reset's
--                  applied value, so a full map reset is a Nether reset too
--                  and both at once count once. A number above the world's
--                  record clears the Nether-bound mod-storage state of every
--                  mod during that mod's own load (grug_core.nether_reset.
--                  clear), and the record takes the number once every mod has
--                  loaded. `applied` is that number: the layout's seed comes
--                  from the world seed and it, nothing else;
--   a character:   one whose record is below the world's and who stands in
--                  the band is held at its next join and sent to the home a
--                  death outside the Nether gives (grug_classes/selection.lua);
--                  any other created character just catches up. Either way
--                  its Nether-bound player state goes (register_on_relocate)
--                  before the record is written;
--   the check:     the game cannot see which rows the platform deleted, so at
--                  the first server step it reads one marker block, the
--                  band's topmost at x = z = 0, from the map without
--                  generating it. Still there although this start applied a
--                  reset: the delete did not run. Gone without a reset,
--                  after an earlier start had seen it: the setting was not
--                  raised. Both are [GRUG-SEVERE] reports on every start
--                  until the repair. The first also shuts the server down
--                  (seams between old and new ground); the second plays on
--                  (the user's ruling: the same layout comes back, only the
--                  old Nether's state is stale), and its repair is a whole
--                  Nether reset, the delete included.
-- A missing record is 0. A new character, or one without a stored race,
-- takes the world's record without a move.
--
-- World record: this mod's storage, key "reset_nether"; "reset_nether_unraised"
-- (the number of a Nether whose band was deleted without a raise, until a
-- reset applies); the marker's
-- confirmation "reset_nether_marker" (the number of the last start that saw
-- the marker block in the map). Character record: player meta
-- "grug_core:reset_nether".
local storage = core.get_mod_storage()
local WORLD_KEY = "reset_nether"
local MARKER_KEY = "reset_nether_marker"
local UNRAISED_KEY = "reset_nether_unraised"
local PLAYER_KEY = "grug_core:reset_nether"
local RACE_KEY = "grug_classes:race"
local SOURCE = "grug_core nether reset"

local M = {}
grug_core.nether_reset = M

local setting = math.floor(tonumber(core.settings:get("grug_reset_nether")) or 0)
local number = setting + grug_core.map_reset.applied
local record = storage:get_int(WORLD_KEY)
local pending = number > record
-- The Nether's applied record; the layout seed comes from the world seed and
-- this number, nothing else.
M.applied = pending and number or record

-- The marker block: the band's topmost layer (map block y = -313 for the
-- border chunk's top at -4993), the bound the platform's delete must reach.
M.MARKER = {x = 0, y = grug_core.nether.TOP_Y, z = 0}

-- Whether this start throws the old Nether's state away.
function M.pending()
	return pending
end

-- Runs `fn`, which clears `owner`'s state bound to the Nether, when this
-- start applies a Nether reset (a full map reset included); call it during
-- the owner's own load, before the state is read. Clears are idempotent:
-- every start that applies the reset runs them, and a start that does not
-- keep the record (it stopped before the record was written, or its check
-- stopped it and put the record back) leaves the next start to run them
-- again. A failing clear stops the load: the world never starts half
-- cleared.
function M.clear(owner, fn)
	if not pending then
		return
	end
	local ok, err = pcall(fn)
	if not ok then
		error(("[grug_core] Nether reset %d: clearing %s failed, the server does not start: %s"):
			format(number, owner, tostring(err)), 0)
	end
	core.log("action", ("[grug_core] Nether reset %d: cleared %s"):format(number, owner))
end

-- After every mod's load, so after every clear.
core.register_on_mods_loaded(function()
	if pending then
		storage:set_int(WORLD_KEY, number)
		core.log("action", ("[grug_core] Nether reset %d applied to the world (was %d)"):
			format(number, record))
	end
end)

-- The check's verdict: nil when the map agrees with the record, else
-- "not_deleted" (a reset applied, the marker block still in the map) or
-- "not_raised" (no reset applied, the marker block gone although an earlier
-- start of this Nether had seen it).
function M.verdict(applied_now, existed, confirmed)
	if applied_now and existed then
		return "not_deleted"
	end
	if not applied_now and not existed and confirmed then
		return "not_raised"
	end
	return nil
end

-- The setting's value at which the next start applies a reset: the number
-- one above the record.
local needed = record - grug_core.map_reset.applied + 1
local REPORTS = {
	not_deleted = {"the Nether's map blocks are still there although grug_reset_nether " ..
		"was raised", "delete the map blocks with posy <= -313 and start again; the " ..
		"setting stays as it is"},
	not_raised = {"the Nether's map blocks were deleted but grug_reset_nether was not " ..
		"raised", ("the server plays on with the same layout and the old Nether's " ..
		"stale state; repair with a whole Nether reset: stop, delete the map blocks with " ..
		"posy <= -313 again (the band generated since), set grug_reset_nether to %d, " ..
		"start"):format(needed)},
}
-- The marker's emerge waits for the first commit of the mod storage (10 s
-- of server time, src/server.h m_mod_storage_save_timer): a hard kill
-- before it must not leave the new marker block in the map (saved every
-- 5.3 s) beside the old record, which the next start would judge as a
-- delete that never ran.
local MARKER_EMERGE_DELAY = 15

-- Reads the marker block from the map (core.load_area loads, never
-- generates: a block not in the database stays "ignore"), judges it, and
-- either shuts the server down or makes sure the next start can judge too:
-- the marker block is generated if missing (after the first mod-storage
-- commit), and confirmed for this number once it is known to be in the map
-- (now, or at the shutdown that saves it). A delete without the raise is
-- remembered (UNRAISED_KEY) and reported at every start until a reset
-- applies; its marker block is generated again (the confirmation already
-- holds this number and stays as it is). What stops a repair that raises
-- the setting without deleting again is that block: the repair's start
-- applies a reset and finds it in the map ("not_deleted").
local generated = false
local function check_marker()
	if number < record then
		grug_core.severe.report(SOURCE, "grug_reset_nether was lowered below what this " ..
			"world applied", ("setting %d, Nether number %d, record %d; the next Nether " ..
			"reset needs grug_reset_nether = %d"):format(setting, number, record, needed),
			"nether_lowered")
	end
	core.load_area(M.MARKER)
	local node = core.get_node_or_nil(M.MARKER)
	local existed = node ~= nil and node.name ~= "ignore"
	local confirmed = storage:get_string(MARKER_KEY) == tostring(M.applied)
	local verdict = M.verdict(pending, existed, confirmed)
	if not pending and storage:get_string(UNRAISED_KEY) == tostring(M.applied) then
		verdict = "not_raised"
	end
	core.log("action", ("[grug_core] Nether reset check: number %d, applied %d, " ..
		"marker %s, confirmed %s, verdict %s"):format(number, M.applied,
		existed and "in the map" or "absent", tostring(confirmed), verdict or "ok"))
	if verdict then
		-- The stop stays until the repair: the record goes back to the value
		-- before this start, so the next start applies (and clears) again.
		if verdict == "not_deleted" then
			storage:set_int(WORLD_KEY, record)
		end
		local report = REPORTS[verdict]
		grug_core.severe.report(SOURCE, report[1], ("Nether number %d, record %d: %s"):
			format(number, record, report[2]), "nether_" .. verdict)
		if verdict == "not_deleted" then
			core.request_shutdown("The Nether reset is incomplete; an administrator has " ..
				"been told.", false, 0)
			return
		end
		storage:set_string(UNRAISED_KEY, tostring(M.applied))
	elseif pending then
		-- A reset applied cleanly: an old delete without a raise is repaired.
		storage:set_string(UNRAISED_KEY, "")
	end
	if existed then
		if not verdict then
			storage:set_string(MARKER_KEY, tostring(M.applied))
		end
		return
	end
	core.after(MARKER_EMERGE_DELAY, function()
		core.emerge_area(M.MARKER, M.MARKER, function(_, action)
			generated = generated or action == core.EMERGE_GENERATED or
				action == core.EMERGE_FROM_DISK or action == core.EMERGE_FROM_MEMORY
		end)
	end)
end
core.after(0, check_marker)
-- A generated block is in the database once the shutdown has saved the map.
core.register_on_shutdown(function()
	if generated and storage:get_string(UNRAISED_KEY) == "" then
		storage:set_string(MARKER_KEY, tostring(M.applied))
	end
end)

-- A created character whose record is below the world's.
function M.behind(player)
	local meta = player:get_meta()
	return meta:get_string(RACE_KEY) ~= "" and meta:get_int(PLAYER_KEY) < M.applied
end

-- Whether `pos` lies in the band (the border chunk or below it): a character
-- behind the record is moved out from there.
function M.in_band(pos)
	return pos ~= nil and grug_core.nether.place_at(pos) ~= nil
end

function M.record(player)
	local meta = player:get_meta()
	if meta:get_int(PLAYER_KEY) ~= M.applied then
		meta:set_int(PLAYER_KEY, M.applied)
	end
end

-- fn(player) clears one piece of Nether-bound player state (a stored respawn
-- in the arrival hall) of a character that catches up with a Nether reset,
-- moved out of the band or not. Runs before the record is written, so a
-- failed move runs it again at the next join: idempotent.
local relocate_callbacks = {}
function M.register_on_relocate(fn)
	relocate_callbacks[#relocate_callbacks + 1] = fn
end

function M.clear_player(player)
	for _, fn in ipairs(relocate_callbacks) do
		fn(player)
	end
end

-- A character that catches up where it stands: its state goes, the record
-- follows.
function M.caught_up(player)
	M.clear_player(player)
	M.record(player)
end

-- A map reset's relocation (to the race start) moves the character out of
-- any band too: it catches up with the Nether in the same step.
grug_core.map_reset.register_on_relocate(function(player)
	if M.behind(player) then
		M.caught_up(player)
	end
end)

core.register_on_newplayer(M.record)
core.register_on_joinplayer(function(player)
	if player:get_meta():get_string(RACE_KEY) == "" then
		M.record(player)
	end
end)
