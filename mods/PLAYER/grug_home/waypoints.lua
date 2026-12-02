-- Round 29 waystones (WP17, docs/design/world.md section 6): one waystone at
-- the centre of every start's and capital's waypoint pad, placed by the
-- mapgen (`grug_mapgen:waystone`, whose right-click lands here), and since
-- Round 31 one on the waypoint pad of each faction's PvP fortress (pvp-plan
-- ruling 18), and since Round 85 one in each hall of the arena Breach Road.
-- A faction's network is its three starts, three capitals, its fortress and
-- its hall: eight stones. Standing within reach of
-- an own-faction stone, or right-clicking it, discovers it for the
-- character; the own start counts as discovered from creation. From a stone
-- a player travels to any discovered stone of the network: instant, free,
-- no cooldown, alive and out of combat, through grug_home.travel (the home
-- return's own emerge, validation and teleport). Enemy stones are inert.
-- Since Round 45 (PT9) every list ends with the owner's activated Claim
-- Stone under the home's own name (Round 89 ruling 6; grug_home.claim_waypoint,
-- claim_home.lua), reached the same way and landing in its arrival cube;
-- without one the entry "Your Claim Stone" reads "No claim stone". The stone is an origin too: its owner travels
-- from it to the discovered waystones (grug_home.travel_from_claim, the stone
-- form's Waypoints tab). Since Round 72 the window has an Expeditions tab and
-- the stones inside an Expedition open the list without it (below); since
-- Round 72.1 with it, but only the run's state and its actions.
local path = core.get_modpath(core.get_current_modname())
local rules = dofile(path .. "/waypoints_core.lua")
local KEY = "grug_home:waypoints"
local SIDES = {{x=1,z=0},{x=-1,z=0},{x=0,z=1},{x=0,z=-1}}

-- The registry: the `travel_waypoint` socket of every home location and of
-- both fortresses, which is the cell the mapgen wrote the waystone into.
-- Built at load like the innkeeper homes; a settlement without one is a
-- broken blueprint. A fortress has no innkeeper, so it is no home location:
-- its label and seat race come from the settlement registry by its key
-- (`r31_pvp_catalog.lua`).
local FORTRESSES = {{key="pvp_fortress_accord", faction="accord"},
 {key="pvp_fortress_throng", faction="throng"}}
local rows, by_id, by_cell = {}, {}, {}
local function cell_key(pos)
 return pos.x .. "," .. pos.y .. "," .. pos.z
end
local function add_row(id, label, faction, race, start)
 local socket
 for _, entry in ipairs(grug_core.settlement_sockets_at(id)) do
  if entry.id == "travel_waypoint" and entry.role == "waypoint" then socket = entry end
 end
 if not socket then
  error("[grug_home] waystone socket missing: " .. id, 0)
 end
 -- A socket without its own arrival side (the starts, the fortresses)
 -- arrives on +x first (arrival_at below).
 local row = {id=id, label=label, faction=faction, race=race, start=start,
  pos=socket.pos, side=socket.arrival}
 rows[#rows + 1] = row
 by_id[row.id] = row
 by_cell[cell_key(row.pos)] = row
end
for index, location in ipairs(grug_home.locations()) do
 add_row(location.id, location.label, location.faction, location.race, index <= 6)
end
local settlements = {}
for _, row in ipairs(grug_core.settlement_socket_settlements()) do settlements[row.key] = row end
for _, fortress in ipairs(FORTRESSES) do
 local row = settlements[fortress.key]
 if not row then error("[grug_home] fortress missing: " .. fortress.key, 0) end
 add_row(fortress.key, row.display_name or fortress.key, fortress.faction, row.race_id, false)
end
-- Round 85 (round85-plan.md rulings 1 and 21): one ordinary waystone in each
-- hall of the arena Breach Road, the eighth stone of its faction's network,
-- at the cell grug_mapgen's layout names (its blocks write the stone there);
-- the arrival side is the hall's arrival socket beside it. No settlement:
-- the label is here and the stone has no seat race.
local HALLS = {{id="breach_road_accord", faction="accord", label="Breachward Hall"},
 {id="breach_road_throng", faction="throng", label="Breakfang Hall"}}
local mapgen = rawget(_G, "grug_mapgen")
local breach = mapgen and mapgen.breach
for _, hall in ipairs(breach and HALLS or {}) do
 local layout = breach.halls[hall.faction]
 local pos = vector.new(layout.waystone)
 local row = {id=hall.id, label=hall.label, faction=hall.faction, start=false, pos=pos,
  side={x=layout.arrival.x - pos.x, z=layout.arrival.z - pos.z}}
 rows[#rows + 1] = row
 by_id[row.id] = row
 by_cell[cell_key(row.pos)] = row
end

-- Round 90: a stone another mod owns (the Nether's arrival hall,
-- grug_nether_portal), registered during the load like the rows above: `row`
-- = {id, label, pos or nil, faction or any = true, hidden, no_map, side,
-- refuse(player) -> nil or the refusal of a trip to it, travel(player, origin,
-- still) -> ok, refusal: the trip itself, when the owner makes it}. Its id is
-- stable saved state like every waystone's.
local networks
-- Since Round 90 a registered stone may get its position later, once its node
-- stands (grug_nether_portal: the hall's stone is written when the hall is
-- first visited): until then nobody discovers it, and the owner's trip judges it.
function grug_home.place_waystone(id, pos)
 local row = by_id[id]
 if not row or row.pos then return end
 row.pos = vector.new(pos)
 by_cell[cell_key(row.pos)] = row
end

function grug_home.register_waystone(row)
 assert(type(row.id) == "string" and not by_id[row.id], "waystone id taken: " .. tostring(row.id))
 rows[#rows + 1] = row
 by_id[row.id] = row
 if row.pos then by_cell[cell_key(row.pos)] = row end
 networks = {}
end

-- Round 91 (PLACES): the stone `id` opens the circle `circle` (rules.reachable:
-- the Nether's arrival hall opens its Ember Waystones, grug_nether places.lua).
function grug_home.open_circle(id, circle)
 local row = by_id[id]
 if not row then return false end
 row.circles = row.circles or {}
 row.circles[circle] = true
 return true
end

-- A player's discovered set, decoded once per session and kept by discover,
-- the only writer of KEY (Round 81, audit P4-03: the discovery pass asks
-- every second). Weak keys: a rejoin is a new object and decodes afresh.
-- Callers read the set and never change it; discover adds to it.
local known_sets = setmetatable({}, {__mode = "k"})
local function known_set(player)
 local set = known_sets[player]
 if not set then
  set = rules.decode(player:get_meta():get_string(KEY))
  known_sets[player] = set
 end
 return set
end
-- Each faction's network, built once (the rows are final after load). A
-- player without a faction (before character creation) has none: an empty
-- list, never a cache entry (a nil key would raise). Callers only read it.
local NO_NETWORK = {}
networks = {}
local function network_of(faction)
 if faction == nil then return NO_NETWORK end
 local network = networks[faction]
 if not network then
  network = rules.network(rows, faction)
  networks[faction] = network
 end
 return network
end
local function race_of(player)
 return grug_core.get_player_race(player:get_player_name())
end

-- Round 91 (PLACES): kept(id) -> true for a stored id no row has now that must
-- stay in the list (grug_nether place_embers.lua: this record's Ember Waystones
-- while the Nether's layout could not be read).
local keepers = {}
function grug_home.keep_unlisted(fn) keepers[#keepers + 1] = fn end
local function kept(id)
 for _, fn in ipairs(keepers) do
  if fn(id) then return true end
 end
 return false
end

local function discover(player, row)
 local set = known_set(player)
 set[row.id] = true
 player:get_meta():set_string(KEY, rules.encode(set, rows, kept))
 local text = "Waypoint discovered: " .. row.label
 grug_core.flash(player, text, grug_core.FLASH_COLOR.notice)
 core.chat_send_player(player:get_player_name(), text)
end

-- The discovered stones of the player's own network this character may travel
-- to, for the lists outside the waystone window (the Claim Stone's Waypoints
-- tab): every known row, a hidden or unmapped one included; `pos` is nil while
-- such a stone does not stand (yet) in this world, and the trip judges it.
function grug_home.travel_waypoints(player)
 local set, race, result = known_set(player), race_of(player), {}
 for _, row in ipairs(network_of(grug_factions.get_faction(player))) do
  -- (a stone of a circle is reached from its circle's stones alone, Round 91)
  if rules.known(set, row, race) and not row.circle then
   result[#result + 1] = {id=row.id, label=row.label, pos=row.pos and vector.new(row.pos) or nil}
  end
 end
 return result
end

-- The discovered stones of the player's own network, for the map markers.
function grug_home.known_waypoints(player)
 local set, race, result = known_set(player), race_of(player), {}
 for _, row in ipairs(network_of(grug_factions.get_faction(player))) do
  if rules.known(set, row, race) and row.pos and not row.no_map then
   result[#result + 1] = {id=row.id, label=row.label, pos=vector.new(row.pos)}
  end
 end
 return result
end

-- The first free side of the destination stone: the socket's own arrival
-- side first (a capital plot's turned +x, else +x), then the others.
local function arrival_at(row)
 local first = row.side or SIDES[1]
 local order = {first}
 for _, side in ipairs(SIDES) do
  if side.x ~= first.x or side.z ~= first.z then order[#order + 1] = side end
 end
 for _, side in ipairs(order) do
  local arrival = grug_home.safe_arrival(vector.offset(row.pos, side.x, -0.49, side.z))
  if arrival then return arrival end
 end
end

-- A stone by id and its validated arrival (or nil), for a trip through
-- grug_home.travel from outside the network: the Expeditions' way back (Round 71).
function grug_home.waystone_pos(id)
 local row = by_id[id]
 return row and row.pos and vector.new(row.pos) or nil
end
function grug_home.waystone_arrival(id)
 local row = by_id[id]
 return row and row.pos and arrival_at(row) or nil
end

-- Round 72 (round72-plan.md §2.10): the window of a network stone has two tabs,
-- Waystones and Expeditions. The Expeditions tab lists the Expeditions the
-- player may enter and enters one; grug_expeditions fills it through
-- grug_home.register_expedition_tab and owns every rule of it, so this file
-- only asks. The Claim Stone's form shows the same tab
-- (grug_housing/stone_form.lua). A stone inside an Expedition opens the
-- waystone list with the tab's actions alone (grug_home.show_waystones,
-- Round 72.1). Without a registered tab the window has no tabs, as before.
-- tab.rows(player) -> {{id, label}, ...}, and when empty the one line saying why
-- tab.enter(player, id, waystone id or nil (the Claim Stone), still(player))
--   -> true, or false and the refusal; `still` is asked again on the trip's step
-- Round 72.1, the player's own Expedition below the rows:
-- tab.actions(player) -> nil, or {id, text = its state line, buttons =
--   {{action, label, confirm, role}, ...}}; `confirm`, when given, is shown first with
--   Confirm and Back; `role` (Round 72.2), a grug_core.ui.button_style role for the
--   button and its Confirm
-- tab.act(player, id, action) -> true, or false and the refusal
local expedition_tab
function grug_home.register_expedition_tab(tab) expedition_tab = tab end
-- The Expeditions tab's rows and line for `player`, or nil without the tab.
function grug_home.expedition_rows(player)
 if expedition_tab then return expedition_tab.rows(player) end
end
-- Round 72.1: its actions block for `player` (above), or nil; and an action of
-- it from the owner's Claim Stone, whose form checks the stone itself.
function grug_home.expedition_actions(player)
 if expedition_tab then return expedition_tab.actions(player) end
end
function grug_home.expedition_act(player, id, action)
 if not expedition_tab then return false, "There is no Expedition here." end
 return expedition_tab.act(player, id, action)
end
-- The button of `action` in `block`, or nil: only what the window offered acts.
function grug_home.expedition_button(block, id, action)
 if not block or block.id ~= id then return nil end
 for _, button in ipairs(block.buttons) do
  if button.action == action then return button end
 end
end

local dialogs, serial = {}, 0
local WIDTH, TAB_OFFSET = 10, 0.85
local TABS = {{id="waystones", label="Waystones"}, {id="expeditions", label="Expeditions"}}

local function tab_buttons(dialog, growth)
 local fs = {}
 for index, tab in ipairs(TABS) do
  local field = "waystone_tab_" .. index
  fs[#fs + 1] = grug_core.ui.button_style(field, tab.id == dialog.tab and "selected" or "normal", growth)
  fs[#fs + 1] = ("button[%.2f,0.15;3.3,0.6;%s;%s]"):format(0.4 + (index - 1) * 3.4, field, tab.label)
 end
 return table.concat(fs)
end

-- The window's frame, its tabs when it has them, and its header; the caller
-- draws `body_h` of rows below and closes the container.
local function head(player, dialog, body_h, subtitle)
 local top = dialog.tabs and TAB_OFFSET or 0
 local height = 2.65 + body_h + top
 local growth = grug_core.ui.text_growth(player, WIDTH, height)
 local fs = {grug_core.ui.frame(WIDTH, height, nil, nil, player)}
 if dialog.tabs then fs[#fs + 1] = tab_buttons(dialog, growth) end
 fs[#fs + 1] = ("container[0,%.2f]"):format(top)
 fs[#fs + 1] = grug_core.ui.service_header(WIDTH, dialog.origin.label .. " Waystone", subtitle,
  nil, growth)
 fs[#fs + 1] = grug_core.ui.panel(0.2, 1.5, 9.6, body_h)
 return fs, growth
end

-- The Waystones tab's status column (Round 89). Left of it stands a
-- waystone's or the home's name: up to 24 characters (grug_housing NAME_MAX;
-- a default "<player>'s Home" has at most 27 narrower ones). The widest, 24
-- W, is 360 px in the 16 px default font (hud_layout.text_px), 6.76 units
-- at the smallest unit a form is drawn with beside that font (0.5555 x 96 px
-- against 16 px, both times the GUI scaling and the display density:
-- guiFormSpecMenu.cpp getFixedImgsize, fontengine.cpp), so the column starts
-- 0.15 units after it; the Travel button ends with the separator line. The
-- Expeditions tab's buttons share the column, so switching tabs moves none.
local STATUS_X, STATUS_W = 7.35, 2.25

local function waystones_form(player, dialog)
 local origin = dialog.origin
 local entries = rules.entries(rows, grug_factions.get_faction(player),
  known_set(player), race_of(player), origin.id, origin)
 -- (a stone of a circle lists no Claim Stone, Round 91)
 if not origin.circle then
  entries[#entries + 1] = rules.claim_entry(grug_home.claim_waypoint(player))
 end
 local fs = head(player, dialog, 0.7 * #entries, "Discovered destinations")
 for index, entry in ipairs(entries) do
  local y = 1.15 + 0.7 * index
  fs[#fs + 1] = ("box[0.4,%.2f;9.2,0.012;#829c9625]"):format(y + 0.35)
  fs[#fs + 1] = ("label[0.4,%.2f;%s]"):format(y, core.formspec_escape(entry.row.label))
  if entry.state == "here" then
   fs[#fs + 1] = ("label[%.2f,%.2f;You are here]"):format(STATUS_X, y)
  elseif entry.state == "travel" then
   fs[#fs + 1] = ("button[%.2f,%.2f;%.2f,0.6;go_%s;Travel]"):format(STATUS_X, y - 0.3,
    STATUS_W, entry.row.claim and rules.CLAIM_ID or entry.row.id)
  elseif entry.state == "no_claim" then
   fs[#fs + 1] = ("label[%.2f,%.2f;%s]"):format(STATUS_X, y,
    core.colorize("#8a8a8a", "No claim stone"))
  else
   fs[#fs + 1] = ("label[%.2f,%.2f;%s]"):format(STATUS_X, y,
    core.colorize("#8a8a8a", "Not yet visited"))
  end
 end
 fs[#fs + 1] = ("button_exit[7.9,%.2f;1.7,0.65;close;Close]"):format(1.75 + 0.7 * #entries)
 fs[#fs + 1] = "container_end[]"
 return table.concat(fs)
end

-- The Expeditions tab: one row per Expedition the player may enter, else the
-- one line saying why (none inside an Expedition); below them the player's own
-- run, its state and its buttons, or a confirmation; a refusal of the last
-- click below.
local function expeditions_form(player, dialog)
 local list, line = {}, nil
 if not dialog.actions_only then list, line = expedition_tab.rows(player) end
 local block = expedition_tab.actions(player)
 local rows_h = #list > 0 and 0.7 * #list or (line and 1.1 or 0)
 local confirm = dialog.confirm and grug_home.expedition_button(block, dialog.confirm.id,
  dialog.confirm.action)
 dialog.confirm = confirm and dialog.confirm or nil
 local block_h = block and (#block.buttons > 0 and 1.6 or 0.9) or 0
 local body_h = math.max(rows_h + block_h, 0.9)
 local fs, growth = head(player, dialog, body_h + (dialog.message and 0.5 or 0),
  dialog.actions_only and "Your Expedition" or "Expeditions you can enter")
 for index, row in ipairs(list) do
  local y = 1.15 + 0.7 * index
  fs[#fs + 1] = ("label[0.4,%.2f;%s]"):format(y, core.formspec_escape(row.label))
  fs[#fs + 1] = ("button[%.2f,%.2f;%.2f,0.6;enter_%s;Enter]"):format(STATUS_X, y - 0.3,
   STATUS_W, row.id)
 end
 if #list == 0 and line then
  fs[#fs + 1] = grug_core.ui.prose(0.4, 1.6, 9.2, 0.9, line, true, growth)
 end
 if block then
  local y = 1.6 + rows_h
  fs[#fs + 1] = grug_core.ui.prose(0.4, y, 9.2, 0.8,
   confirm and confirm.confirm or block.text, true, growth)
  if confirm then
   fs[#fs + 1] = ("button[%.2f,%.2f;%.2f,0.6;act_back;Back]"):format(STATUS_X - STATUS_W - 0.1,
    y + 0.85, STATUS_W)
   if confirm.role then fs[#fs + 1] = grug_core.ui.button_style("act_confirm", confirm.role, growth) end
   fs[#fs + 1] = ("button[%.2f,%.2f;%.2f,0.6;act_confirm;Confirm]"):format(STATUS_X, y + 0.85,
    STATUS_W)
  else
   for index, button in ipairs(block.buttons) do
    local field = ("act_%s_%s"):format(button.action, block.id)
    if button.role then fs[#fs + 1] = grug_core.ui.button_style(field, button.role, growth) end
    fs[#fs + 1] = ("button[%.2f,%.2f;%.2f,0.6;%s;%s]"):format(
     STATUS_X - (STATUS_W + 0.1) * (index - 1), y + 0.85, STATUS_W, field,
     core.formspec_escape(button.label))
   end
  end
 elseif #list == 0 and not line then
  fs[#fs + 1] = grug_core.ui.prose(0.4, 1.6, 9.2, 0.9, "You have no Expedition.", true, growth)
 end
 if dialog.message then
  fs[#fs + 1] = ("label[0.4,%.2f;%s]"):format(1.75 + body_h,
   core.formspec_escape(core.colorize("#ff6060", dialog.message)))
 end
 local bottom = 1.75 + body_h + (dialog.message and 0.5 or 0)
 fs[#fs + 1] = ("button_exit[7.9,%.2f;1.7,0.65;close;Close]"):format(bottom)
 fs[#fs + 1] = "container_end[]"
 return table.concat(fs)
end

local function form(player, dialog)
 if dialog.tab == "expeditions" and expedition_tab then return expeditions_form(player, dialog) end
 return waystones_form(player, dialog)
end

local function show(player, dialog)
 core.show_formspec(player:get_player_name(), dialog.formname, form(player, dialog))
end

-- `tabs`: true for both tabs, "actions" for the Expeditions tab without its
-- rows (a stone inside an Expedition), nil for none.
local function open(player, origin, tabs)
 local name = player:get_player_name()
 serial = serial + 1
 local dialog = {formname="grug_home:waystone:" .. serial, origin=origin,
  tabs=tabs ~= nil and expedition_tab ~= nil, actions_only=tabs == "actions", tab="waystones"}
 dialogs[name] = dialog
 show(player, dialog)
end

-- Right-click on a waystone (grug_mapgen's node). Discovers an own-faction
-- stone and opens its travel list; an enemy stone only answers with the
-- refusal line every service of the other faction gives (Round 31).
function grug_home.use_waystone(player, pos)
 local row = by_cell[cell_key(vector.round(pos))]
 if not row then return end
 if player:get_hp() <= 0 then return end
 if not row.any and not grug_factions.serves(row.faction, player) then
  grug_factions.refuse(player, "Waystone", row.faction)
  return
 end
 if not rules.serves(row, grug_factions.get_faction(player)) then return end
 local set = known_set(player)
 if not rules.known(set, row, race_of(player)) then discover(player, row) end
 -- A stone of every faction (the Nether's hall) has no Expeditions tab: an
 -- Expedition's way back leads to a faction's own stone.
 open(player, row, not row.any or nil)
end

-- Round 72: the window of a stone outside the network, an Expedition's
-- (grug_expeditions.use_waystone): the same list of the player's waystones and
-- Claim Stone, by the same rules from `origin` = {id, label, pos}, which
-- answers the faction of the player who opened it; without a "You are here".
-- Since Round 72.1 with the Expeditions tab of the run's actions alone.
function grug_home.show_waystones(player, origin)
 if player:get_hp() <= 0 then return end
 open(player, {id=origin.id, label=origin.label, pos=vector.new(origin.pos),
  faction=grug_factions.get_faction(player)}, "actions")
end

-- Whether the player stands at the origin: a waystone's reach, or that of
-- the owner's Claim Stone while it is still the same activated stone.
local function at_origin(player, origin)
 if origin.claim then
  local current = grug_home.claim_waypoint(player)
  if not current or current.id ~= origin.id then return false end
 end
 return rules.near(origin, player:get_pos())
end

-- Round 72.2: redraws, once, every open Expeditions tab whose player `wanted(player)`
-- names, while it is still the form the server showed last (a window another
-- form replaced without a quit must not pop back: default/node_formspec.lua's
-- shown_form, Round 37 PLY-03) and the player still stands at its stone; and
-- the owner's Claim Stone form (grug_housing, which checks its own stone).
-- grug_expeditions calls it when a run starts closing or ends; nothing counts
-- down here.
function grug_home.refresh_expeditions(wanted)
 local default = rawget(_G, "default")
 local forms = default and default.node_formspec
 for name, dialog in pairs(dialogs) do
  local player = core.get_player_by_name(name)
  if player and dialog.tab == "expeditions" and expedition_tab and player:get_hp() > 0 and
    (not forms or forms.shown_form(name) == dialog.formname) and
    at_origin(player, dialog.origin) and wanted(player) then
   dialog.message, dialog.confirm = nil, nil
   show(player, dialog)
  end
 end
 local housing = rawget(_G, "grug_housing")
 if housing and type(housing.refresh_expeditions) == "function" then
  housing.refresh_expeditions(wanted)
 end
end

-- Starts a trip from `origin` (a waystone, or the owner's Claim Stone) to
-- `target` (a waystone, or the Claim Stone): ok, or false and the refusal.
-- On the server step after the emerge the trip still needs the same living,
-- out-of-combat player of the same faction at the origin, and a Claim Stone
-- target still the owner's activated stone.
local function start_trip(player, origin, target)
 local name = player:get_player_name()
 local faction = grug_factions.get_faction(player)
 local refusal = rules.refusal({alive=player:get_hp() > 0, faction=faction,
  race=race_of(player), set=known_set(player), origin=origin, target=target,
  at_origin=origin ~= nil and at_origin(player, origin),
  in_combat=grug_core.in_combat(player), pending=grug_home.is_pending(player),
  barred=target and target.refuse and target.refuse(player) or nil})
 if refusal then return false, refusal end
 -- A stone whose owner makes the trip (the Nether's hall: its arrival judged
 -- and the player held there as on the portal's trip).
 if target.travel then
  return target.travel(player, origin, function(p)
   return grug_factions.get_faction(p) == faction and not grug_core.in_combat(p) and
    at_origin(p, origin)
  end)
 end
 local unavailable = target.claim and
  "Your Claim Stone cannot be reached right now. Please try again." or
  "The " .. target.label .. " waystone cannot be reached right now. Please try again."
 return grug_home.travel(player, {pos=target.pos, unavailable=unavailable,
  check=function(p)
   if p:get_hp() <= 0 or grug_factions.get_faction(p) ~= faction then return false end
   if grug_core.in_combat(p) or not at_origin(p, origin) then
    core.chat_send_player(name, "Travel canceled.")
    return false
   end
   if target.claim then
    local current = grug_home.claim_waypoint(p)
    if not current or current.id ~= target.id then
     core.chat_send_player(name, "Your Claim Stone is gone. Travel canceled.")
     return false
    end
   end
   return true
  end,
  arrival=function()
   if not target.claim then return arrival_at(target) end
   -- Emerged, but the arrival cube is not free (as Return home says it).
   local arrival = grug_home.claim_arrival(target)
   if not arrival then return nil, "Your Claim Stone's arrival is blocked." end
   return arrival
  end}), "Travel is already being prepared."
end

-- Round 72: enters the Expedition `id` of the Expeditions tab from `origin`
-- (a waystone, or the owner's Claim Stone) by the waystones' rules: alive, of
-- the stone's faction and standing at it, at the click and again on the
-- trip's step; grug_expeditions adds its own (combat among them) and makes
-- the trip. Returns ok, or false and the refusal.
local function enter_expedition(player, origin, id)
 local faction = grug_factions.get_faction(player)
 if player:get_hp() <= 0 then return false, "You cannot travel now." end
 if faction == nil or origin.faction ~= faction then
  return false, "This waystone does not answer you."
 end
 if not at_origin(player, origin) then
  return false, origin.claim and "Stand at your Claim Stone to travel." or
   "Stand at the waystone to travel."
 end
 return expedition_tab.enter(player, id, not origin.claim and origin.id or nil, function(p)
  return grug_factions.get_faction(p) == faction and at_origin(p, origin)
 end)
end

-- Round 72.1: an action of the Expeditions tab from `origin` by the same
-- stone rules as entering (alive, of its faction, standing at it); the
-- action's own rules are grug_expeditions'. A button with a confirmation
-- asks it first; `confirmed` is the Confirm click.
local function expedition_action(player, dialog, id, action, confirmed)
 local faction = grug_factions.get_faction(player)
 if player:get_hp() <= 0 then return false, "You cannot do that now." end
 if faction == nil or dialog.origin.faction ~= faction or not at_origin(player, dialog.origin) then
  return false, "Stand at the waystone to do that."
 end
 local button = grug_home.expedition_button(expedition_tab.actions(player), id, action)
 if not button then return false, "That is no longer possible." end
 if button.confirm and not confirmed then
  dialog.confirm = {id=id, action=action}
  return true
 end
 return expedition_tab.act(player, id, action)
end

-- The Expeditions tab of the owner's Claim Stone (grug_housing/stone_form.lua).
function grug_home.expedition_from_claim(player, id)
 if not expedition_tab then return false, "There is no Expedition to enter." end
 local origin = grug_home.claim_waypoint(player)
 if not origin then return false, "You have no activated Claim Stone." end
 return enter_expedition(player, origin, id)
end

core.register_on_player_receive_fields(function(player, formname, fields)
 if formname:sub(1, 19) ~= "grug_home:waystone:" then return false end
 local name = player:get_player_name()
 local dialog = dialogs[name]
 if not dialog or dialog.formname ~= formname then return true end
 if fields.quit then dialogs[name] = nil; return true end
 if dialog.tabs then
  for index, tab in ipairs(TABS) do
   if fields["waystone_tab_" .. index] then
    dialog.tab, dialog.message, dialog.confirm = tab.id, nil, nil
    show(player, dialog)
    return true
   end
  end
 end
 local target, expedition
 for field in pairs(fields) do
  local id = field:match("^go_(.+)$")
  if id == rules.CLAIM_ID then
   target = grug_home.claim_waypoint(player)
   if not target then
    core.chat_send_player(name, "You have no activated Claim Stone.")
    return true
   end
  elseif id then
   target = by_id[id]
  end
  expedition = expedition or field:match("^enter_(.+)$")
 end
 if dialog.tab == "expeditions" and expedition_tab then
  local act_id, action, confirmed
  for field in pairs(fields) do
   local a, i = field:match("^act_(%a+)_(.+)$")
   if a then act_id, action = i, a end
  end
  if fields.act_confirm and dialog.confirm then
   act_id, action, confirmed = dialog.confirm.id, dialog.confirm.action, true
  end
  if act_id or fields.act_back then
   dialog.confirm, dialog.message = nil, nil
   if act_id then
    local ok, refusal = expedition_action(player, dialog, act_id, action, confirmed)
    dialog.message = not ok and refusal or nil
   end
   show(player, dialog)
   return true
  end
 end
 if expedition and dialog.tab == "expeditions" and expedition_tab then
  local ok, refusal = enter_expedition(player, dialog.origin, expedition)
  if not ok then
   dialog.message = refusal
   show(player, dialog)
   return true
  end
 elseif not target then
  return true
 else
  local ok, refusal = start_trip(player, dialog.origin, target)
  if not ok then
   core.chat_send_player(name, refusal)
   return true
  end
 end
 dialogs[name] = nil
 core.close_formspec(name, formname)
 return true
end)

-- Round 45 PT9 follow-up: the owner's activated Claim Stone is an origin as
-- well (the stone form's Waypoints tab, grug_housing/stone_form.lua): from it
-- to any discovered waystone of the own network, by the waystones' rules.
-- Returns ok, or false and the refusal line.
function grug_home.travel_from_claim(player, id)
 local origin = grug_home.claim_waypoint(player)
 if not origin then return false, "You have no activated Claim Stone." end
 return start_trip(player, origin, by_id[id])
end

-- Discovery by proximity: once a second, every player against the stones of
-- their own network, on the player's join slot (Round 81, audit P4-03; the
-- test of rules.newly_found without its lists).
grug_core.register_player_pass(1, function(player)
 local faction = grug_factions.get_faction(player)
 if faction and player:get_hp() > 0 then
  local set, race, pos = known_set(player), nil, player:get_pos()
  for _, row in ipairs(network_of(faction)) do
   if not set[row.id] and rules.near(row, pos) then
    race = race or race_of(player)
    if not rules.known(set, row, race) then discover(player, row) end
   end
  end
 end
end)

local function clear(player) dialogs[player:get_player_name()] = nil end
core.register_on_leaveplayer(clear)
core.register_on_dieplayer(clear)
