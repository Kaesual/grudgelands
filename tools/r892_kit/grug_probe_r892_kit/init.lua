-- Disposable engine probe (Round 89.2 lane KIT): a boss skill's warning line
-- on a real client's screen, alone and together with the level-up banner and
-- the red flash line, for screenshots. Never shipped: tools/r892_kit/
-- capture.sh stages it through tools/luanti_headless.sh and connects one
-- real client. The driver (character creation, SHOT / ack handshake) follows
-- tools/r89_ui's probe. Each view's lines are written again every quarter
-- second until its shot is taken, so the 1.5 s flash line is still there.

local P = "[r892kit] "
local NAME = "grugcap"
local SETTLE = tonumber(core.settings:get("r892kit_settle") or "") or 2

local function log(msg) core.log("action", P .. msg) end

local function submit(player, formname, fields)
	for _, fn in ipairs(core.registered_on_player_receive_fields) do
		if fn(player, formname, fields) then return end
	end
end

local function read_ack()
	local file = io.open(core.get_worldpath() .. "/r892kit_ack", "r")
	if not file then return "" end
	local text = file:read("*l") or ""
	file:close()
	return text
end

local VIEWS = {
	{shot = "warning_alone", run = function(player)
		grug_core.warning_line({player}, "Flintback curls up and turns toward " .. NAME .. ".")
	end},
	{shot = "warning_all", run = function(player)
		grug_core.warning_line({player}, "Auditor Nemm stares intensely at " .. NAME .. ".")
		grug_core.flash(player, "Not enough mana")
		grug_core.banner(player, "Reached level 21!", 0xffd100)
	end},
}

local state = {phase = "wait", clock = 0, index = 1}

core.register_globalstep(function(dtime)
	state.clock = state.clock + dtime
	if state.clock < 0.25 then return end
	local step = state.clock
	state.clock = 0
	local player = core.get_player_by_name(NAME)
	if not player then return end
	if state.phase == "wait" then
		if not grug_core.world_preparation_status().ready then return end
		if player:get_meta():get_string("grug_classes:arriving") ~= "" then return end
		if not grug_classes.get_class(player) then
			submit(player, "", {faction_accord = "Accord"})
			submit(player, "", {race_dwarf = "Dwarf"})
			submit(player, "", {class_warrior = "Warrior"})
			submit(player, "", {create_character = "Create"})
			return
		end
		core.close_formspec(NAME, "")
		grug_xp.set_xp(player, grug_xp.xp_for_level(20))
		player:set_physics_override({gravity = 0, speed = 0, jump = 0})
		local info = core.get_player_window_information(NAME)
		log(("READY window %s hud %s gui %s"):format(
			info and info.size and (info.size.x .. "x" .. info.size.y) or "?",
			info and tostring(info.real_hud_scaling) or "?",
			info and tostring(info.real_gui_scaling) or "?"))
		state.phase = "run"
		state.waited = 0
		return
	end
	if state.phase ~= "run" then return end
	local view = VIEWS[state.index]
	if not view then
		state.phase = "done"
		log("shutdown")
		core.request_shutdown("probe done", false, 0)
		return
	end
	view.run(player)
	state.waited = state.waited + step
	if not view.logged and state.waited >= SETTLE then
		view.logged = true
		log("SHOT " .. view.shot)
	elseif view.logged and read_ack() == view.shot then
		state.index = state.index + 1
		state.waited = 0
		-- The next view starts on a clean screen (the banner's 3 s apart).
		grug_core.warning_line({player}, " ")
	end
end)
