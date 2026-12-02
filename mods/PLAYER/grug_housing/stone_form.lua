-- The owner's Claim Stone formspec (ruling 13): fuel slot, remaining time,
-- access list, pick up with confirmation and "Set as home" when grug_home
-- offers it. A draft (Round 26 ruling 8) gets a small form of its own: the
-- time left, counting down every second while the form is open, the
-- activation button, pick up and close; no fuel slot, access list or "Set as
-- home" (permissions are set once the stone is active). It has no text field
-- and no inventory list, so the per-second redraw loses nothing the player
-- typed or held. Lane A's stone node opens the form through
-- grug_housing.open_stone_interface(player, claim) on the owner's
-- right-click.
--
-- Round 45 PT9 follow-up: the activated stone is a waypoint for its owner, so
-- its form has a second tab, "Waypoints", with the owner's discovered
-- waystones to travel to (grug_home.travel_from_claim, the waystones' rules).
-- A draft has no tabs.
--
-- Round 72 (round72-plan.md section 2.10): a tab "Expeditions" after it, the
-- same as every waystone's: the Expeditions the owner may enter, entered from
-- the stone (grug_home.expedition_rows, expedition_from_claim; the rules are
-- grug_expeditions'). Since Round 72.1 with the owner's run below: its state
-- and its leader's Finish or Cancel, which asks first (expedition_actions,
-- expedition_act).
--
-- Round 50 (ruling 7): while the owner has belongings from an old map
-- (recovered.lua), the activated stone's form has the tab "Belongings (N)",
-- the Claim Stone inventory: take-only, scrollable, never in the draft's
-- form. Each slot is one entry; a take deletes the entry or keeps the rest
-- (re-checked against the stored entry, so a stale slot takes nothing).
-- Round 86: an account claim's members all see the account's entries
-- (recovered.holder), each in its own view; a take by one shows to the others.
--
-- One session per player holds the claim id, never the claim table: every
-- action re-reads the player's claim from the registry and re-checks that it
-- is still placed, still the player's own and still within reach.

return function(ui)

local theme = grug_core.ui
local TAB_OFFSET = 0.85

local FORMNAME = "grug_housing:stone"
local NOTICE = "grug_housing:notice"
local LIST = "fuel"
-- How far the owner may stand from the stone while the form acts.
local REACH = 10

local sessions = {}
local detached = {}

-- The client holds one formspec at a time: a form another mod shows replaces
-- ours without a "quit", and the draft countdown must not pop ours back over
-- it. Any other form shown to the player (or a close of ours or of any form)
-- ends the session, as default/node_formspec.lua does for node forms.
local show_formspec = core.show_formspec
function core.show_formspec(playername, formname, formspec)
	if formspec == "" then
		if formname == "" or formname == FORMNAME then sessions[playername] = nil end
	elseif formname ~= FORMNAME and formname ~= NOTICE then
		sessions[playername] = nil
	end
	return show_formspec(playername, formname, formspec)
end

local function inventory_name(name)
	return "grug_housing_fuel_" .. name
end

-- The Claim Stone inventory (Round 50): one detached list per player, the
-- entry key of each slot, built when the Belongings tab is shown.
local RECOVERED = "recovered"
local RECOVERED_SCROLL = "recovered_scroll"
local slot_keys = {}
local recovered_inv = {}

local function recovered_name(name)
	return "grug_housing_recovered_" .. name
end

-- The player's claim, if it is still the placed claim of this session, owned
-- by the player and within reach; nil otherwise. Round 86: a member's claim
-- is its account's (state "member").
local function current_claim(player, session)
	if not session then return nil end
	local name = player:get_player_name()
	local claim, state = grug_housing.player_claim(name)
	if not claim or (state ~= "placed" and state ~= "member") or claim.id ~= session.claim_id or
			grug_housing.permission(claim, name) ~= "owner" then
		return nil
	end
	local pos, center = player:get_pos(), claim.center
	if not pos or not center then return nil end
	local dx, dy, dz = pos.x - center.x, pos.y - center.y, pos.z - center.z
	if dx * dx + dy * dy + dz * dz > REACH * REACH then return nil end
	return claim
end

-- Players with access, without the owner, sorted by name. The claim carries
-- them as `permissions = {[name] = level}`; the level is read back through
-- the contract's permission() so the list shows what protection enforces
-- (an owner reads "owner", which is no row).
local LEVEL_LABEL = {interact = "Interact", everything = "Everything"}

local function access_rows(claim)
	local rows = {}
	local map = type(claim.permissions) == "table" and claim.permissions or {}
	for name, raw in pairs(map) do
		local level = grug_housing.permission(claim, name)
		if LEVEL_LABEL[level] then
			rows[#rows + 1] = {name = name, level = level}
		elseif level == "owner" and LEVEL_LABEL[raw] and claim.kind == "account" then
			-- Round 86: a member of an account claim named before it joined;
			-- its entry applies again if it leaves, so it shows and can be
			-- removed.
			rows[#rows + 1] = {name = name, level = raw, owner = true}
		end
	end
	table.sort(rows, function(a, b) return a.name < b.name end)
	return rows
end

-- "4 min 05 s": the draft countdown, to the second.
local function countdown(seconds)
	seconds = math.max(0, math.floor(tonumber(seconds) or 0))
	return ("%d min %02d s"):format(math.floor(seconds / 60), seconds % 60)
end

-- Round 86: an account claim or draft (kind "account").
local function is_account(claim)
	return claim.kind == "account"
end

-- R26 rulings 8-9: the draft's own form (redrawn every second while open).
local function draft_formspec(claim, session, player)
	local need = grug_housing.ACTIVATION_LUMPS
	local growth = theme.text_growth(player, 10.75, 4.9)
	local account = is_account(claim)
	local fs = {theme.frame(10.75, 4.9, account and "Your Account Claim Stone (draft, not active)" or
		"Your Claim Stone (draft, not active)", nil, player),
		theme.button_style("activate", "selected", growth), theme.button_style("pick_up", "danger", growth)}
	fs[#fs + 1] = ("label[0.4,1.05;%s]"):format(ui.text(
		"It protects nothing yet and crumbles in " ..
		countdown(grug_housing.draft_remaining(claim)) ..
		" unless you activate it.", ui.RED))
	fs[#fs + 1] = "label[0.4,1.5;" .. ui.esc(("Activation takes %d coal, charcoal or " ..
		"anthracite from your inventory"):format(need)) .. "]"
	fs[#fs + 1] = "label[0.4,1.9;" .. ui.esc(("(%s of fuel) and protects its map " ..
		"square (80 x 80) at once."):format(ui.format_remaining(need * grug_housing.LUMP_SECONDS))) .. "]"
	fs[#fs + 1] = ("button[0.4,2.3;4.2,0.7;activate;%s]"):format(
		ui.esc(("Activate (%d coal)"):format(need)))
	fs[#fs + 1] = "tooltip[activate;" .. ui.esc(("After activation the stone " ..
		"stays in place for %d hours."):format(
		grug_housing.PICKUP_LOCK_SECONDS / 3600)) .. "]"
	if session.message then
		fs[#fs + 1] = ("label[0.4,3.35;%s]"):format(ui.text(session.message,
			session.message_color))
	elseif account then
		-- Ruling 16: one account stone is ever activated.
		fs[#fs + 1] = "label[0.4,3.35;" .. ui.esc("Activated, it is your account's home; " ..
			"its other drafts crumble then.") .. "]"
	end
	fs[#fs + 1] = "button[0.4,3.8;3.1,0.8;pick_up;Pick up stone]"
	fs[#fs + 1] = "button_exit[7.25,3.8;3.1,0.8;close;Close]"
	return table.concat(fs)
end

-- Round 86: an account claim's owners, on the heading's row ("+N" beyond
-- what fits).
local OWNERS_CHARS = 42
local function owners_line(claim)
	local names = grug_housing.owner_names(claim)
	local text = "Owners: " .. table.concat(names, ", ")
	local shown = #names
	while #text > OWNERS_CHARS and shown > 1 do
		shown = shown - 1
		local list = {}
		for index = 1, shown do list[index] = names[index] end
		text = ("Owners: %s +%d"):format(table.concat(list, ", "), #names - shown)
	end
	return text
end

-- The fuel panel; returns how much taller than 2.6 it is (Round 86: the
-- burn times' box grows with the text so it never scrolls, and the pick-up
-- wait has its own line below it instead of on the box's second line).
-- The panel's and the rename row's text use `fs.text_scale`
-- (grug_core.ui.text_scale, as the Account page does): at a large GUI
-- scaling the client cuts the form's units to the window while its fonts
-- keep their size, so the text would grow wider and taller than the boxes
-- laid out in units (Round 86 FORMFIX: the burn times wrapped and
-- scrolled at scaling 1.5). With it a line keeps its width and height in
-- units, as at scaling 1 (LINE per line at text growth 1).
local PANEL_BOTTOM, LINE = 2.8, 0.37
local function fuel_section(fs, claim, inv)
	local left = grug_housing.is_active(claim) and
		(grug_housing.remaining_seconds(claim) or 0) or 0
	local lumps = ui.lumps(left)
	local growth = tonumber(fs.growth) or 1
	local scale = tonumber(fs.text_scale) or growth
	local times_h = 2 * LINE * growth + 0.03
	local wait = grug_housing.pickup_wait(claim) or 0
	local wait_y = 1.95 + times_h + 0.22 * growth
	local bottom = wait > 0 and wait_y + 0.25 * growth or 1.95 + times_h + 0.05
	local extra = math.max(0, bottom - PANEL_BOTTOM)
	fs[#fs + 1] = theme.panel(0.25, 0.2, 10.25, 2.6 + extra)
	-- The heading restores the labels to `scale`; the rename row's heading
	-- keeps it, the access heading below sets the growth again.
	if is_account(claim) then
		fs[#fs + 1] = theme.heading(0.4, 0.5, "Your account's Claim Stone", scale)
		fs[#fs + 1] = "label[5.3,0.5;" .. ui.esc(owners_line(claim)) .. "]"
	else
		fs[#fs + 1] = theme.heading(0.4, 0.5, "Your Claim Stone", scale)
	end
	fs[#fs + 1] = "label[0.4,1.1;Fuel: coal lumps, charcoal or anthracite]"
	fs[#fs + 1] = ("list[%s;%s;0.4,1.4;1,1;]"):format(inv, LIST)
	if lumps > 0 then
		-- The slot itself stays empty so every fuel kind can be put;
		-- the burning lumps are drawn over it (images take no clicks).
		fs[#fs + 1] = ("item_image[0.4,1.4;1,1;%s]"):format(ui.DISPLAY_FUEL)
		fs[#fs + 1] = ("label[%.2f,2.15;%d]"):format(lumps >= 10 and 1.0 or 1.12, lumps)
	end
	if left > 0 then
		fs[#fs + 1] = ("label[1.7,1.65;%s]"):format(ui.text(
			"Fuel left: " .. ui.format_remaining(left), left < ui.DAY and ui.RED or nil))
	else
		fs[#fs + 1] = ("label[1.7,1.65;%s]"):format(ui.text(
			"No fuel: anyone can access your home right now", ui.RED))
	end
	fs[#fs + 1] = grug_core.ui.prose(1.7, 1.95, 8.2, times_h,
		"Lump: 7 h 16 min · Anthracite: 10 h 54 min\nUp to about 30 days.", true, growth, scale)
	if wait > 0 then
		fs[#fs + 1] = ("label[1.7,%s;%s]"):format(("%g"):format(wait_y), ui.esc("Pick-up possible in " ..
			ui.format_remaining(wait) .. "."))
	end
	return extra
end

-- grug_home, when it offers travel from the stone (an optional dependency).
local function travel_api()
	local home = rawget(_G, "grug_home")
	if home and type(home.travel_from_claim) == "function" and
			type(home.travel_waypoints) == "function" then
		return home
	end
end

-- grug_home, when it offers the Expeditions tab (Round 72): its rows decide.
-- Since Round 72.1 also the actions below them, when it offers those.
local function actions_of(home, player)
	if type(home.expedition_actions) == "function" then return home.expedition_actions(player) end
end

local function expedition_api()
	local home = rawget(_G, "grug_home")
	if home and type(home.expedition_rows) == "function" and
			type(home.expedition_from_claim) == "function" then
		return home
	end
end

-- The tabs of the activated stone's form: the stone, Waypoints when grug_home
-- offers travel, Expeditions when it offers that tab, Belongings while some
-- wait. session.tab_ids keeps the shown order for the tab index; buttons
-- translate to that existing event below. Four tabs share the width.
local function tabs(player, session)
	local ids, labels = {"main"}, {"Claim Stone"}
	if travel_api() then
		ids[#ids + 1], labels[#labels + 1] = "waypoints", "Waypoints"
	end
	local home = expedition_api()
	if home and home.expedition_rows(player) then
		ids[#ids + 1], labels[#labels + 1] = "expeditions", "Expeditions"
	end
	local waiting = grug_housing.recovered.count(player:get_player_name())
	if waiting > 0 then
		ids[#ids + 1], labels[#labels + 1] = "belongings", ("Belongings (%d)"):format(waiting)
	end
	session.tab_ids = ids
	local selected = 1
	for index, id in ipairs(ids) do
		if id == session.tab then selected = index end
	end
	session.tab = ids[selected]
	local growth = theme.text_growth(player)
	local width = #ids > 3 and (9.95 - 0.1 * (#ids - 1)) / #ids or 3.3
	local size = #ids > 3 and ("%.2f"):format(width) or "3.3"
	local fs = {}
	for index, label in ipairs(labels) do
		local field = "stone_tab_" .. index
		fs[#fs + 1] = theme.button_style(field, index == selected and "selected" or "normal", growth)
		fs[#fs + 1] = ("button[%.2f,0.15;%s,0.6;%s;%s]"):format(
			0.4 + (index - 1) * (width + 0.1), size, field, ui.esc(label))
	end
	return table.concat(fs)
end

-- The Waypoints tab: one Travel button per discovered waystone of the own
-- network; the stone itself is not listed.
local function waypoints_formspec(player, session, home, header)
	local rows = home.travel_waypoints(player)
	local height = 2.6 + 0.7 * math.max(1, #rows)
	local fs = {theme.frame(10.75, height + TAB_OFFSET, nil, nil, player), header,
		"container[0," .. TAB_OFFSET .. "]",
		theme.heading(0.4, 0.5, "Travel from your Claim Stone",
			theme.text_growth(player, 10.75, height + TAB_OFFSET))}
	for index, row in ipairs(rows) do
		local y = 0.6 + 0.7 * index
		fs[#fs + 1] = ("label[0.4,%.2f;%s]"):format(y, ui.esc(row.label))
		fs[#fs + 1] = ("button[6.9,%.2f;3.45,0.6;go_%s;Travel]"):format(y - 0.3, row.id)
	end
	if #rows == 0 then
		fs[#fs + 1] = "label[0.4,1.3;" .. ui.esc("No waystone discovered yet.") .. "]"
	end
	if session.message then
		fs[#fs + 1] = ("label[0.4,%.2f;%s]"):format(height - 1.35,
			ui.text(session.message, session.message_color))
	end
	fs[#fs + 1] = ("button_exit[7.25,%.2f;3.1,0.8;close;Close]"):format(height - 1.0)
	fs[#fs + 1] = "container_end[]"
	return table.concat(fs)
end

-- The Expeditions tab: one Enter button per Expedition the owner may enter,
-- else the one line saying why; below, the owner's run with its state and
-- buttons, or the confirmation one of them asks.
local function expeditions_formspec(player, session, home, header)
	local rows, line = home.expedition_rows(player)
	rows = rows or {}
	local rows_h = #rows > 0 and 0.7 * #rows or 1.1
	local block = actions_of(home, player)
	local confirm = session.confirm and block and home.expedition_button(block, session.confirm.id,
		session.confirm.action)
	if not confirm then session.confirm = nil end
	local block_h = block and (#block.buttons > 0 and 1.6 or 0.9) or 0
	local height = 2.6 + rows_h + block_h
	local growth = theme.text_growth(player, 10.75, height + TAB_OFFSET)
	local fs = {theme.frame(10.75, height + TAB_OFFSET, nil, nil, player), header,
		"container[0," .. TAB_OFFSET .. "]",
		theme.heading(0.4, 0.5, "Enter an Expedition from your Claim Stone", growth)}
	for index, row in ipairs(rows) do
		local y = 0.6 + 0.7 * index
		fs[#fs + 1] = ("label[0.4,%.2f;%s]"):format(y, ui.esc(row.label))
		fs[#fs + 1] = ("button[6.9,%.2f;3.45,0.6;enter_%s;Enter]"):format(y - 0.3, row.id)
	end
	if #rows == 0 then
		fs[#fs + 1] = theme.prose(0.4, 1.0, 9.95, 1.0, line or "", true, growth)
	end
	if block then
		local y = 1.0 + rows_h
		fs[#fs + 1] = theme.prose(0.4, y, 9.95, 0.8, confirm and confirm.confirm or block.text,
			true, growth)
		if confirm then
			fs[#fs + 1] = ("button[3.4,%.2f;3.45,0.6;act_back;Back]"):format(y + 0.85)
			if confirm.role then fs[#fs + 1] = theme.button_style("act_confirm", confirm.role, growth) end
			fs[#fs + 1] = ("button[6.9,%.2f;3.45,0.6;act_confirm;Confirm]"):format(y + 0.85)
		else
			for index, button in ipairs(block.buttons) do
				local field = ("act_%s_%s"):format(button.action, block.id)
				if button.role then fs[#fs + 1] = theme.button_style(field, button.role, growth) end
				fs[#fs + 1] = ("button[%.2f,%.2f;3.45,0.6;%s;%s]"):format(
					6.9 - 3.5 * (index - 1), y + 0.85, field, ui.esc(button.label))
			end
		end
	end
	if session.message then
		fs[#fs + 1] = ("label[0.4,%.2f;%s]"):format(height - 1.35,
			ui.text(session.message, session.message_color))
	end
	fs[#fs + 1] = ("button_exit[7.25,%.2f;3.1,0.8;close;Close]"):format(height - 1.0)
	fs[#fs + 1] = "container_end[]"
	return table.concat(fs)
end

-- Fills the player's Claim Stone inventory from the entries, in their order;
-- returns the number of entries.
local function fill_recovered(name)
	local inv = recovered_inv[name]
	local entries = grug_housing.recovered.entries(name)
	local keys, stacks = {}, {}
	for index, entry in ipairs(entries) do
		keys[index], stacks[index] = entry.key, entry.stack
	end
	inv:set_size(RECOVERED, #entries)
	inv:set_list(RECOVERED, stacks)
	slot_keys[name] = keys
	return #entries
end

-- Scrollbar steps per row: one wheel step scrolls a row (grug_inventory's
-- bag view does the same).
local SCROLL_FACTOR = 0.125
local VISIBLE_ROWS = 4

-- The Belongings tab: the Claim Stone inventory above the player's bag.
local function belongings_formspec(player, session, header)
	local name = player:get_player_name()
	local count = fill_recovered(name)
	local station = grug_inventory.STATION
	local pitch = station.pitch
	local rows = math.max(1, math.ceil(count / 8))
	local visible = math.min(rows, VISIBLE_ROWS)
	local area_h = visible * pitch - (pitch - 1)
	local box, bottom = grug_inventory.station_box("Belongings from the old map", area_h,
		theme.text_growth(player))
	local inv = "detached:" .. recovered_name(name)
	local width = grug_inventory.VIEW_GEOMETRY.width
	local fs = {header, "container[0," .. TAB_OFFSET .. "]", box}
	local steps = pitch / SCROLL_FACTOR
	local max = math.max(0, rows - visible) * steps
	if max > 0 then
		local value = math.max(0, math.min(max, math.floor(session.recovered_scroll or 0)))
		local thumb = math.max(1, math.floor(visible * (max + 1) / rows + 0.5))
		fs[#fs + 1] = ("scrollbaroptions[min=0;max=%d;smallstep=%d;largestep=%d;" ..
			"thumbsize=%d;arrows=hide]"):format(max, steps, visible * steps, thumb)
		fs[#fs + 1] = ("scrollbar[%.3f,%.3f;0.3,%.3f;vertical;%s;%d]"):format(
			station.x + width + 0.15, station.y, area_h, RECOVERED_SCROLL, value)
		fs[#fs + 1] = "scrollbaroptions[min=0;max=1000;smallstep=10;largestep=100;" ..
			"thumbsize=1;arrows=default]"
	end
	fs[#fs + 1] = ("scroll_container[%.3f,%.3f;%.3f,%.3f;%s;vertical;%.3f]"):format(
		station.x, station.y, width, area_h, RECOVERED_SCROLL, SCROLL_FACTOR)
	fs[#fs + 1] = ("list[%s;%s;0,0;8,%d;]"):format(inv, RECOVERED, rows)
	fs[#fs + 1] = "scroll_container_end[]"
	fs[#fs + 1] = ("label[%.3f,%.3f;%s]"):format(station.box_x, bottom + 0.35,
		ui.esc("Take them into your inventory; place a packed container to unpack it."))
	local y = bottom + 0.75
	if session.message then
		fs[#fs + 1] = ("label[%.3f,%.3f;%s]"):format(station.box_x, y + 0.1,
			ui.text(session.message, session.message_color))
	end
	fs[#fs + 1] = ("button_exit[%.3f,%.3f;3.1,0.8;close;Close]"):format(
		station.box_x + station.box_w - 3.1, y)
	fs[#fs + 1] = ("listring[%s;%s]listring[current_player;main]"):format(inv, RECOVERED)
	fs[#fs + 1] = "container_end[]"
	return grug_inventory.station_formspec(player, table.concat(fs), y + 0.8 + TAB_OFFSET, session, 3)
end

-- Round 86: the slot of the home's name and its rename row on the activated
-- stone's Claim Stone tab (lane NAMES), right below the fuel section;
-- `fs` is that tab's list (`fs.growth` the text growth), `y` the row's top.
-- Returns the height it uses: everything below moves down by it. One
-- panel: the heading, the house icon, the name field (the home's name, or
-- what the owner typed before a refusal) and Rename (or Enter in the
-- field).
local RENAME_H = 1.1
-- The bytes of the raw name field that are read (grug_core.text.cut): a
-- valid name has at most NAME_MAX ASCII characters.
local HOME_NAME_BYTES = 4 * 24
local function rename_row(fs, claim, player, session, y)
	fs[#fs + 1] = theme.panel(0.25, y, 10.25, RENAME_H - 0.05)
	fs[#fs + 1] = theme.heading(0.4, y + 0.525, "Home name", fs.text_scale or fs.growth)
	fs[#fs + 1] = ("image[2.2,%g;0.6,0.6;%s]"):format(y + 0.225, grug_housing.HOME_ICON)
	fs[#fs + 1] = theme.input_background(2.95, y + 0.175, 4.0, 0.7, "home_name")
	fs[#fs + 1] = ("field[2.95,%g;4.0,0.7;home_name;;%s]"):format(y + 0.175,
		ui.esc(session.home_typed or grug_housing.home_name(claim)))
	fs[#fs + 1] = "field_close_on_enter[home_name;false]"
	fs[#fs + 1] = ("button[7.15,%g;3.1,0.7;home_rename;Rename]"):format(y + 0.175)
	fs[#fs + 1] = "tooltip[home_name;" .. ui.esc(("Everyone sees this name with the " ..
		"house icon. Up to %d letters A-Z, digits, spaces, ' and -."):format(
		grug_housing.NAME_MAX or 24)) .. "]"
	return RENAME_H
end

-- Round 86: the rename row's fields (lane NAMES): true when it handled the
-- submission (the form is then shown again), false otherwise. The typed
-- text is kept across the form's other buttons, as the access name is.
local function rename_fields(player, session, claim, fields)
	if fields.home_name then
		local typed = grug_core.text.cut(fields.home_name, HOME_NAME_BYTES)
		session.home_typed = typed ~= grug_housing.home_name(claim) and typed or nil
	end
	if not (fields.home_rename or fields.key_enter_field == "home_name") then return false end
	session.busy = true
	local ok, message = grug_housing.rename(claim, player:get_player_name(),
		grug_core.text.cut_trim(fields.home_name, HOME_NAME_BYTES))
	session.busy = nil
	if ok then session.home_typed = nil end
	-- The form's message line (say(), defined further down).
	session.message, session.message_color = message, not ok and ui.RED or nil
	return true
end

local function main_formspec(player, claim, session)
	session.draft = grug_housing.is_draft(claim)
	if session.draft then return draft_formspec(claim, session, player) end
	local home = travel_api()
	local header = tabs(player, session)
	if session.tab == "waypoints" then
		return waypoints_formspec(player, session, home, header)
	elseif session.tab == "expeditions" then
		return expeditions_formspec(player, session, expedition_api(), header)
	elseif session.tab == "belongings" then
		return belongings_formspec(player, session, header)
	end
	local name = player:get_player_name()
	local inv = "detached:" .. inventory_name(name)
	-- Close takes the focus at every send (0.45.1): otherwise the engine
	-- focuses the name field, which eats the inventory key, also after a tab
	-- switch; the field gets it when the player clicks into it.
	-- `fs.growth`: the text growth (grug_core.ui.text_growth), also for fuel_section.
	local growth = theme.text_growth(player)
	-- `fs.text_scale`: the fuel panel's and the rename row's text size
	-- (grug_core.ui.text_scale; never above the growth, at most halved).
	local scale = theme.text_scale and tonumber(theme.text_scale(player)) or growth
	local fs = {"set_focus[close;true]", header, "container[0," .. TAB_OFFSET .. "]",
		theme.button_style("pick_up", "danger", growth), theme.button_style("perm_remove", "danger", growth),
		growth = growth, text_scale = math.max(0.5 * growth, math.min(growth, scale))}
	local extra = fuel_section(fs, claim, inv)
	-- Everything below the rename row moves down by its height.
	local dy = extra + rename_row(fs, claim, player, session, 2.85 + extra)
	local function y(value) return ("%g"):format(value + dy) end

	local rows = access_rows(claim)
	session.names = {}
	local entries = {}
	for index, row in ipairs(rows) do
		session.names[index] = row.name
		entries[index] = ui.esc(row.name .. " — " .. LEVEL_LABEL[row.level] ..
			(row.owner and " (an owner now)" or ""))
	end
	if session.selected and not session.names[session.selected] then
		session.selected = nil
	end
	fs[#fs + 1] = theme.panel(0.25, 2.85 + dy, 5.65, 2.65) .. theme.panel(6.0, 2.85 + dy, 4.5, 2.65)
	fs[#fs + 1] = theme.heading(0.4, 3.0 + dy, "Access for other players", growth)
	if #entries == 0 then
		fs[#fs + 1] = "textlist[0.4," .. y(3.3) ..
			";5.2,1.15;perm_list;#999999Nobody else has access.;0;false]"
	else
		fs[#fs + 1] = ("textlist[0.4,%s;5.2,1.15;perm_list;%s;%d;false]"):format(
			y(3.3), table.concat(entries, ","), session.selected or 0)
	end
	fs[#fs + 1] = theme.input_background(6.2, 3.6 + dy, 4.05, 0.7, "perm_name")
	fs[#fs + 1] = ("field[6.2,%s;4.05,0.7;perm_name;Player name;%s]"):format(
		y(3.6), ui.esc(session.typed or ""))
	fs[#fs + 1] = "field_close_on_enter[perm_name;false]"
	fs[#fs + 1] = "button[6.2," .. y(4.5) .. ";1.85,0.65;perm_interact;Interact]"
	fs[#fs + 1] = "button[8.15," .. y(4.5) .. ";2.1,0.65;perm_everything;Everything]"
	fs[#fs + 1] = "button[0.4," .. y(4.65) .. ";3.2,0.65;perm_remove;Remove access]"
	fs[#fs + 1] = "tooltip[perm_interact;" ..
		ui.esc("Doors, gates, chests, furnaces and stations") .. "]"
	fs[#fs + 1] = "tooltip[perm_everything;Also building and digging]"
	if session.message then
		fs[#fs + 1] = ("label[0.4,%s;%s]"):format(y(5.65), ui.text(session.message,
			session.message_color))
	end
	fs[#fs + 1] = "button[0.4," .. y(5.85) .. ";3.1,0.8;pick_up;Pick up stone]"
	local home = rawget(_G, "grug_home")
	if home and type(home.set_home_claim) == "function" then
		fs[#fs + 1] = "button[3.8," .. y(5.85) .. ";3.1,0.8;set_home;Set as home]"
	end
	fs[#fs + 1] = "button_exit[7.25," .. y(5.85) .. ";3.1,0.8;close;Close]"
	fs[#fs + 1] = ("listring[%s;%s]listring[current_player;main]"):format(inv, LIST)
	-- The player's whole combined bag below (0.49.1 ruling 6); the session
	-- keeps its scroll position.
	fs[#fs + 1] = "container_end[]"
	return grug_inventory.station_formspec(player, table.concat(fs), 5.85 + 0.8 + TAB_OFFSET + dy,
		session, 2)
end

local function confirm_formspec(draft, player, account)
	local lines
	if draft then
		lines = "label[0.4,1.1;" .. ui.esc("It is not active yet; you can place it " ..
			"again at once.") .. "]"
	else
		-- Round 86: an account claim ends for every owner.
		lines = (account and ("label[0.4,1.1;" .. ui.esc("The protection ends at once for " ..
			"every owner. Whole unburnt lumps come back to you.") .. "]") or
			"label[0.4,1.1;The protection ends at once. Whole unburnt lumps come back.]") ..
			"label[0.4,1.6;" .. ui.esc(("You can place it again at once; activation " ..
			"costs %d lumps again."):format(grug_housing.ACTIVATION_LUMPS)) .. "]"
	end
	return theme.frame(10.75, 3.9, "Pick up your Claim Stone?", nil, player) ..
		theme.button_style("confirm_pick_up", "danger", theme.text_growth(player, 10.75, 3.9)) .. lines ..
		"button[0.4,2.6;4.2,0.8;confirm_pick_up;Pick up]" ..
		"button[4.9,2.6;4.2,0.8;cancel_pick_up;Cancel]"
end

local function notice_formspec(message, color, player)
	return theme.frame(9.5, 2.9, nil, nil, player) ..
		("label[0.4,0.7;%s]"):format(ui.text(message, color)) ..
		"button_exit[3.15,1.6;3.2,0.8;ok;OK]"
end

local function show(player, session)
	local name = player:get_player_name()
	if session.mode == "confirm" then
		local claim = current_claim(player, session)
		core.show_formspec(name, FORMNAME, confirm_formspec(claim ~= nil and
			grug_housing.is_draft(claim), player, claim ~= nil and is_account(claim)))
		return true
	end
	local claim = current_claim(player, session)
	if not claim then
		sessions[name] = nil
		core.close_formspec(name, FORMNAME)
		return false
	end
	core.show_formspec(name, FORMNAME, main_formspec(player, claim, session))
	return true
end

local function say(session, message, color)
	session.message = message
	session.message_color = color
end

-- Round 72.1: an action button of the Expeditions tab, its Confirm or Back.
-- Only what the tab offers acts; a button with a confirmation asks it first.
local function expedition_action(player, session, fields)
	local home = expedition_api()
	local id, action
	for field in pairs(fields) do
		local a, i = field:match("^act_(%a+)_(.+)$")
		if a then id, action = i, a end
	end
	local confirmed = fields.act_confirm ~= nil and session.confirm ~= nil
	if confirmed then id, action = session.confirm.id, session.confirm.action end
	session.confirm = nil
	say(session, nil)
	local block = actions_of(home, player)
	if not id or not block then return end
	local button = home.expedition_button(block, id, action)
	if not button then return say(session, "That is no longer possible.", ui.RED) end
	if button.confirm and not confirmed then
		session.confirm = {id = id, action = action}
		return
	end
	local ok, message = home.expedition_act(player, id, action)
	if not ok then say(session, message or "That is not possible now.", ui.RED) end
end

local function is_expedition_action(fields)
	if fields.act_confirm or fields.act_back then return true end
	for field in pairs(fields) do
		if field:match("^act_%a+_.") then return true end
	end
	return false
end

-- Return the part of a put that add_fuel did not accept: into the inventory
-- (grug_inventory.give), and onto the ground beside the player when it is
-- full.
local function give_back(player, stack)
	if stack:is_empty() then return end
	local leftover = grug_inventory.give(player, stack)
	if not leftover:is_empty() then
		core.add_item(player:get_pos(), leftover)
	end
end

local function ensure_inventory(name)
	if detached[name] then return end
	detached[name] = core.create_detached_inventory(inventory_name(name), {
		allow_move = function() return 0 end,
		allow_take = function() return 0 end,
		allow_put = function(_, _, _, stack, player)
			if not grug_housing.is_fuel(stack:get_name()) or
					player:get_player_name() ~= name then
				return 0
			end
			local session = sessions[name]
			local claim = session and session.mode == "main" and
				current_claim(player, session)
			-- A draft takes no fuel: it is activated first (R26 ruling 9).
			if not claim or grug_housing.is_draft(claim) then return 0 end
			return stack:get_count()
		end,
		on_put = function(inv, listname, index, stack, player)
			-- The slot never keeps anything: the fuel is burnt into the claim
			-- or handed back.
			inv:set_stack(listname, index, ItemStack(""))
			local session = sessions[name]
			local claim = current_claim(player, session)
			local count = stack:get_count()
			local item = stack:get_name()
			local accepted, room = 0, 0
			if claim then
				room = grug_housing.fuel_room_seconds(claim)
				session.busy = true
				accepted = tonumber(grug_housing.add_fuel(claim, count, item)) or 0
				session.busy = nil
				accepted = math.max(0, math.min(count, math.floor(accepted)))
			end
			local rest = count - accepted
			if rest > 0 then
				give_back(player, ItemStack(item .. " " .. rest))
			end
			if not session then return end
			local each = grug_housing.fuel_seconds(item)
			if accepted == 0 and room > 0 and each > grug_housing.LUMP_SECONDS then
				-- Round 47 ruling 12: a piece goes in only if its whole time fits.
				local def = (core.registered_items or {})[item]
				local label = def and def.description and
					def.description:match("^[^\n]*") or item
				say(session, ("Not enough room for one %s (%s): the stone takes only %s more."):format(
					label, ui.format_remaining(each), ui.format_remaining(room)), ui.RED)
			elseif accepted == 0 then
				say(session, ("The fuel slot is full (%d lumps)."):format(
					grug_housing.FUEL_MAX), ui.RED)
			elseif rest > 0 then
				say(session, ("Added %d, %d returned: the slot holds at most %d lumps' worth."):format(
					accepted, rest, grug_housing.FUEL_MAX))
			else
				say(session, ("Added %d."):format(accepted))
			end
			show(player, session)
		end,
	}, name)
	detached[name]:set_size(LIST, 1)
	-- The Claim Stone inventory: take-only, for the owner, on the Belongings
	-- tab of an activated stone in reach; the slot must still hold its entry.
	local function may_take(player, index, stack)
		if player:get_player_name() ~= name then return false end
		local session = sessions[name]
		if not session or session.mode ~= "main" or session.tab ~= "belongings" then
			return false
		end
		local claim = current_claim(player, session)
		if not claim or grug_housing.is_draft(claim) then return false end
		local key = slot_keys[name] and slot_keys[name][index]
		return key ~= nil and
			ItemStack(grug_housing.recovered.stored(key)):to_string() == stack:to_string()
	end
	recovered_inv[name] = core.create_detached_inventory(recovered_name(name), {
		allow_move = function() return 0 end,
		allow_put = function() return 0 end,
		allow_take = function(inv, listname, index, stack, player)
			if not may_take(player, index, inv:get_stack(listname, index)) then return 0 end
			return stack:get_count()
		end,
		on_take = function(_, _, index, stack, player)
			local key = slot_keys[name][index]
			local taken = grug_housing.recovered.take(key, stack:get_count())
			if taken:get_count() ~= stack:get_count() then
				core.log("error", ("[grug_housing] %s took %s from %s, which held %s"):format(
					name, stack:to_string(), key, grug_housing.recovered.stored(key)))
			end
			if grug_housing.recovered.stored(key) == "" then slot_keys[name][index] = nil end
			core.log("action", ("[grug_housing] %s took %s from the Claim Stone (%s)"):format(
				name, stack:to_string(), key))
			-- Redrawn once the move is done (a shift-click may still fill
			-- more slots with this stack): the tab's count, the slots closed up.
			-- Round 86: also for every other member looking at the same
			-- account belongings (their stale slots take nothing meanwhile).
			core.after(0, function()
				local holder = grug_housing.recovered.holder(name)
				for viewer, session in pairs(sessions) do
					local online = core.get_player_by_name(viewer)
					if online and session.tab == "belongings" and
							grug_housing.recovered.holder(viewer) == holder then
						show(online, session)
					end
				end
			end)
		end,
	}, name)
end

function grug_housing.open_stone_interface(player, claim)
	if not player or not player.is_player or not player:is_player() or
			type(claim) ~= "table" then
		return false
	end
	local name = player:get_player_name()
	if grug_housing.permission(claim, name) ~= "owner" then return false end
	ensure_inventory(name)
	local session = {claim_id = claim.id, mode = "main"}
	sessions[name] = session
	return show(player, session)
end

-- The bytes of the raw name and list fields that are read (the cut before
-- the trim or the event parse, grug_core.text.cut): a player name has at
-- most 20 characters, a list event is "CHG:<row>".
local NAME_BYTES = 4 * 20
local LIST_EVENT_BYTES = 32

-- The typed name, else the selected row.
local function target_name(session, fields)
	local typed = grug_core.text.cut_trim(fields.perm_name, NAME_BYTES)
	if typed ~= "" then return typed end
	return session.selected and session.names and session.names[session.selected]
end

local function set_access(player, session, claim, fields, level)
	local target = target_name(session, fields)
	if not target then
		say(session, "Type a player name or select one from the list.", ui.RED)
		return
	end
	local current = grug_housing.permission(claim, target)
	-- Round 86: an owner's old entry (a member) may only be removed.
	local stale = current == "owner" and level == nil and type(claim.permissions) == "table" and
		LEVEL_LABEL[claim.permissions[target]] ~= nil
	if current == "owner" and not stale then
		say(session, "You own this claim.", ui.RED)
		return
	end
	if level then
		if not core.player_exists(target) then
			say(session, "There is no player called " .. target .. ".", ui.RED)
			return
		end
		if current == level then
			say(session, target .. " already has " .. LEVEL_LABEL[level] .. ".")
			return
		end
	elseif not stale and not LEVEL_LABEL[current] then
		say(session, target .. " has no access.", ui.RED)
		return
	end
	session.busy = true
	local ok, message = grug_housing.set_permission(claim, target, level)
	session.busy = nil
	if ok then
		session.typed = nil
		session.selected = nil
		say(session, message or (level and (target .. ": " .. LEVEL_LABEL[level] .. ".")
			or (target .. " no longer has access.")))
	else
		say(session, message or "That did not work.", ui.RED)
	end
end

-- R26 ruling 9: the activation button pays the lumps from the inventory.
local function activate(player, session)
	session.busy = true
	local ok, message = grug_housing.activate(player)
	session.busy = nil
	say(session, message or (ok and "Your Claim Stone is active." or
		"The Claim Stone could not be activated."), not ok and ui.RED or nil)
end

local function pick_up(player, session)
	local name = player:get_player_name()
	if not current_claim(player, session) then
		sessions[name] = nil
		core.close_formspec(name, FORMNAME)
		return
	end
	session.busy = true
	local ok, message = grug_housing.pick_up(player)
	session.busy = nil
	if ok then
		sessions[name] = nil
		core.show_formspec(name, NOTICE, notice_formspec(
			message or "You picked up your Claim Stone.", nil, player))
		return
	end
	session.mode = "main"
	say(session, message or "You cannot pick up the stone now.", ui.RED)
	show(player, session)
end

-- The waystone id of a Travel button on the Waypoints tab, if one was pressed;
-- the same for an Enter button of the Expeditions tab with "enter".
local function travel_target(fields, kind)
	local pattern = "^" .. (kind or "go") .. "_(.+)$"
	for field in pairs(fields) do
		local id = field:match(pattern)
		if id then return id end
	end
end

core.register_on_player_receive_fields(function(player, formname, fields)
	if formname == NOTICE then return true end
	if formname ~= FORMNAME then
		-- Fields from another form: ours is no longer open.
		sessions[player:get_player_name()] = nil
		return false
	end
	local name = player:get_player_name()
	local session = sessions[name]
	if not session then return true end
	if session.mode == "confirm" then
		if fields.confirm_pick_up then
			pick_up(player, session)
		elseif fields.cancel_pick_up then
			session.mode = "main"
			show(player, session)
		elseif fields.quit then
			sessions[name] = nil
		end
		return true
	end
	-- The themed buttons retain the existing validated tab-index route.
	for index in ipairs(session.tab_ids or {}) do
		if fields["stone_tab_" .. index] then fields.stone_tab = tostring(index); break end
	end
	if fields.perm_name then session.typed = grug_core.text.cut(fields.perm_name, NAME_BYTES) end
	-- The Claim Stone inventory's scroll value, as the bag view keeps its own.
	local scroll_kind, scroll_value
	if type(fields[RECOVERED_SCROLL]) == "string" then
		scroll_kind, scroll_value = fields[RECOVERED_SCROLL]:match("^(%u+):(%-?%d+)$")
		if scroll_kind == "CHG" or scroll_kind == "VAL" then
			session.recovered_scroll = math.max(0, tonumber(scroll_value))
		end
	end
	-- The bag view's scroll value; a pure scrollbar event needs no redraw.
	if grug_inventory.keep_scroll(session, fields) or scroll_kind == "CHG" then return true end
	local claim = current_claim(player, session)
	if not claim then
		sessions[name] = nil
		if not fields.quit then core.close_formspec(name, FORMNAME) end
		return true
	end
	-- The rename row (lane NAMES) first: it also keeps the typed name when
	-- the submission is a click in the access list below.
	if rename_fields(player, session, claim, fields) then
		show(player, session)
		return true
	end
	if fields.perm_list then
		local event = core.explode_textlist_event(
			grug_core.text.cut(fields.perm_list, LIST_EVENT_BYTES))
		if (event.type == "CHG" or event.type == "DCL") and session.names and
				session.names[event.index] then
			session.selected = event.index
			session.typed = session.names[event.index]
			say(session, nil)
			show(player, session)
		end
		return true
	end
	if fields.perm_interact then
		set_access(player, session, claim, fields, "interact")
	elseif fields.perm_everything then
		set_access(player, session, claim, fields, "everything")
	elseif fields.perm_remove then
		set_access(player, session, claim, fields, nil)
	elseif fields.activate then
		activate(player, session)
	elseif fields.pick_up then
		session.mode = "confirm"
	elseif fields.set_home then
		local home = rawget(_G, "grug_home")
		if home and type(home.set_home_claim) == "function" then
			local ok, message = home.set_home_claim(player, claim)
			if ok == false then
				say(session, message or "You cannot set your home here.", ui.RED)
			else
				say(session, message or "Your Claim Stone is now your home.")
			end
		end
	elseif fields.stone_tab then
		session.tab = session.tab_ids and session.tab_ids[tonumber(fields.stone_tab)] or "main"
		session.confirm = nil
		say(session, nil)
	elseif grug_inventory.hotbar_switch_fields(player, fields) then
		-- The view's hotbar switch (Round 50): the re-show below.
	elseif session.tab == "waypoints" and travel_target(fields) and travel_api() then
		local ok, message = travel_api().travel_from_claim(player, travel_target(fields))
		if ok then
			sessions[name] = nil
			core.close_formspec(name, FORMNAME)
			return true
		end
		say(session, message or "You cannot travel now.", ui.RED)
	elseif session.tab == "expeditions" and expedition_api() and is_expedition_action(fields) then
		expedition_action(player, session, fields)
	elseif session.tab == "expeditions" and travel_target(fields, "enter") and expedition_api() then
		local ok, message = expedition_api().expedition_from_claim(player,
			travel_target(fields, "enter"))
		if ok then
			sessions[name] = nil
			core.close_formspec(name, FORMNAME)
			return true
		end
		say(session, message or "You cannot travel now.", ui.RED)
	elseif fields.quit then
		sessions[name] = nil
		return true
	else
		-- Enter in the name field, or anything unknown: keep the form as is.
		return true
	end
	show(player, session)
	return true
end)

-- Every change of the claim redraws an open form; a claim that is gone closes
-- it. The acting player's own call (busy) redraws once, afterwards.
function ui.stone_claim_changed(claim, event)
	if type(claim) ~= "table" then return end
	for name, session in pairs(sessions) do
		if session.claim_id == claim.id and not session.busy then
			local player = core.get_player_by_name(name)
			if not player then
				sessions[name] = nil
			elseif event == "picked_up" or event == "destroyed" or
					event == "removed" or event == "deleted" or event == "draft_expired" then
				sessions[name] = nil
				core.close_formspec(name, FORMNAME)
			elseif session.mode == "main" then
				show(player, session)
			end
		end
	end
end

local function forget(player)
	local name = player:get_player_name()
	sessions[name] = nil
	if detached[name] then
		core.remove_detached_inventory(inventory_name(name))
		detached[name] = nil
	end
	if recovered_inv[name] then
		core.remove_detached_inventory(recovered_name(name))
		recovered_inv[name], slot_keys[name] = nil, nil
	end
end
core.register_on_leaveplayer(forget)
core.register_on_dieplayer(function(player)
	local name = player:get_player_name()
	if sessions[name] then
		sessions[name] = nil
		core.close_formspec(name, FORMNAME)
	end
end)

-- R26: the draft countdown counts down while the form is open. Only players
-- whose open stone form currently shows a draft are redrawn, once a second;
-- closing the form, activating, picking up or the draft's expiry ends it
-- (the session is gone or no longer a draft).
local DRAFT_TICK = 1
local draft_elapsed = 0
core.register_globalstep(function(dtime)
	draft_elapsed = draft_elapsed + dtime
	if draft_elapsed < DRAFT_TICK then return end
	draft_elapsed = 0
	for name, session in pairs(sessions) do
		if session.draft and session.mode == "main" and not session.busy then
			local player = core.get_player_by_name(name)
			if player then show(player, session) else sessions[name] = nil end
		end
	end
end)

-- Round 72.2: grug_home.refresh_expeditions redraws, once, an open Expeditions
-- tab of a player `wanted(player)` names when their run starts closing or ends.
-- A session ends with any other form shown (above), so nothing pops back.
function grug_housing.refresh_expeditions(wanted)
	for name, session in pairs(sessions) do
		local player = core.get_player_by_name(name)
		if player and session.mode == "main" and session.tab == "expeditions" and
				not session.busy and wanted(player) then
			session.message, session.confirm = nil, nil
			show(player, session)
		end
	end
end

-- Test seam for tools/r25_interfaces (read-only views of the session state).
ui.stone_sessions = sessions
ui.stone_formname = FORMNAME

end
