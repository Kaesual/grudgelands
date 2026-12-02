-- The places of interest's game logic, its core (Round 91 PLACES; round91-plan.md sections 2.2,
-- 2.6 and 4 PLACES, the POI design r91/poi/design.md). The places are the generator's
-- (grug_mapgen.nether.placements.pois, docs/technical/nether-generator.md "The places of
-- interest"), their nodes place_nodes.lua's, their creatures the cast's (grug_mobs
-- nether_places.lua reads each place's `creatures`). This file reads the layout once every mod
-- has loaded, answers a right-click on a place's node (P.use, by the node's position: each
-- kind's handler, P.handlers), keeps the takes and gives the boons, runs one player pass for
-- the kinds that watch players (P.passes), and holds the two kinds that take:
--   strongbox     (Counting House) BOX_COINS branded coins, once per character, place and
--                 Nether record, and the house calls its audit: a Wickling steps out at each of
--                 its audit spots and goes for the opener
--   supply pack   (Fallen Camp) torches, healing potions and one branded coin (SUPPLY by the
--                 floor), once per character, place and record, and a line of the dead party's
--                 journal
-- The other kinds: place_boons.lua (the lectern, the bloom, the speaking stone),
-- place_geysers.lua (the geysers' clock), place_embers.lua (the Ember Waystones). The Bone
-- Bridge has no logic of its own (its gust is the cast's), the Worm Nest's sacs are grug_mobs'
-- (nether_minibosses.lua, Round 91 MINIBOSS).
--
-- Saved state (upgrade contract §6.2 and §6.4): player meta KEY, "<record> <place id> ...",
-- the places this character took from under the Nether record `record` (a place id is the
-- layout's, "poi_<site>"); it reads as empty under any other record and is cleared when the
-- character catches up with a Nether reset (grug_core.nether_reset.register_on_relocate).
-- Boons are statuses (never saved); the audit's Wicklings are never saved.
local P = {}
grug_nether.places = P

P.KEY = "grug_nether:places"
P.BOON = 600
P.STONE_WARD, P.VOICE_WARD, P.SULPHUR = "grug_nether:stone_ward", "grug_nether:voice_ward",
	"grug_nether:sulphur_cured"
P.COIN = "grug_mobs:branded_coin"
-- the user's Q4: 3 coins, with the audit
P.BOX_COINS = 3
P.AUDIT_MOB = "grug_mobs:nether_imp"
-- an audit's member leaves once it has had no target this long (it went home, its opener left
-- or died): the audit takes only its opener
P.AUDIT_IDLE = 5
-- The camp's supply pack (the design: 16 torches, a healing potion of the level's kind, a
-- coin; deeper a second potion instead of half the torches). A proposal for the user.
P.SUPPLY = {
	{floors = {1, 3}, items = {"default:torch 16", "grug_alchemy:potion_healing_t6 1", "grug_mobs:branded_coin 1"}},
	{floors = {4, 99}, items = {"default:torch 8", "grug_alchemy:potion_healing_t6 2", "grug_mobs:branded_coin 1"}},
}
-- The dead party's journal (story text: one line a take, by the place).
P.JOURNAL = {
	"\"Third night. The lava sings below the camp. Torvik says it counts us.\"",
	"\"We left the coins on the desks. Nobody wanted to be the one who took them.\"",
	"\"The statues turned. I am sure of it now. Keep the torches lit.\"",
	"\"Mara went toward the voice in the hall. We did not follow. We should have.\"",
	"\"Down is the only way the lava runs. Down is where it waits.\"",
	"\"Last torch. If you find this, take what is left and do not sleep here.\"",
}

local floor = math.floor

-- ---- the takes (pure) ---------------------------------------------------------------------
-- The set of place ids taken under `record` in the stored text.
function P.decode(text, record)
	local set = {}
	local head, rest = (text or ""):match("^(%-?%d+)(.*)$")
	if head and tonumber(head) == record then
		for id in rest:gmatch("%S+") do set[id] = true end
	end
	return set
end
-- The stored text of `set` under `record` (ids sorted: never the table's order).
function P.encode(record, set)
	local ids = {}
	for id in pairs(set) do ids[#ids + 1] = id end
	table.sort(ids)
	return tostring(record) .. (#ids > 0 and (" " .. table.concat(ids, " ")) or "")
end
-- The supply a camp on `floor_` gives: a list of item strings.
function P.supply(floor_)
	for _, s in ipairs(P.SUPPLY) do
		if floor_ >= s.floors[1] and floor_ <= s.floors[2] then return s.items end
	end
	return P.SUPPLY[1].items
end
-- The journal line a camp gives (by its place id: the same line at every take there).
function P.journal(id)
	local h = 7
	for i = 1, #id do h = (h * 31 + id:byte(i)) % 2147483647 end
	return P.JOURNAL[h % #P.JOURNAL + 1]
end

-- ---- the engine side --------------------------------------------------------------------
local N, record
local by_node = {}   -- "x,y,z" of an interactable -> {poi, name}
local function key(p) return p.x .. "," .. p.y .. "," .. p.z end
local function round(p)
	return {x = floor(p.x + 0.5), y = floor(p.y + 0.5), z = floor(p.z + 0.5)}
end
-- The layout's read interface and its Nether record, once read (nil before and without one).
function P.layout() return N, record end

function P.say(player, text, color)
	grug_core.flash(player, text, color or grug_core.FLASH_COLOR.notice)
	core.chat_send_player(player:get_player_name(), text)
end
local say = P.say

local function give(player, stack)
	stack = ItemStack(stack)
	if stack:is_empty() or not core.registered_items[stack:get_name()] then return 0 end
	local count = stack:get_count()
	local inv = rawget(_G, "grug_inventory")
	local leftover = inv and inv.give(player, stack) or player:get_inventory():add_item("main", stack)
	local taken = count - leftover:get_count()
	if taken > 0 and grug_core.feed_item then grug_core.feed_item(player, stack, taken) end
	if not leftover:is_empty() then core.add_item(player:get_pos(), leftover) end
	return count
end

-- a take: false when this character took from the place already under this record
function P.take(player, id)
	local meta = player:get_meta()
	local set = P.decode(meta:get_string(P.KEY), record)
	if set[id] then return false end
	set[id] = true
	meta:set_string(P.KEY, P.encode(record, set))
	return true
end
function P.taken(player, id)
	return P.decode(player:get_meta():get_string(P.KEY), record)[id] == true
end
grug_core.nether_reset.register_on_relocate(function(player)
	local meta = player:get_meta()
	if meta:get_string(P.KEY) ~= "" then meta:set_string(P.KEY, "") end
end)

-- The boons: one timed status each (grug_core.set_status; the icons grug_core
-- status_icons.lua's).
P.BOONS = {
	[P.STONE_WARD] = {label = "Stone Ward", detail = "The Bankbreaker's charge and gust carry you half as far"},
	[P.VOICE_WARD] = {label = "Voice Ward", detail = "A Stillvoice's first draw breaks at once"},
	[P.SULPHUR] = {label = "Sulphur-cured", detail = "A gas burst costs half"},
}
function P.boon(player, id)
	local b = P.BOONS[id]
	return grug_core.set_status(player, id, {duration = P.BOON, label = b.label, detail = b.detail}) ~= nil
end

local register = grug_core.particles.register
-- The audit: a puff of ash where each Wickling steps out (public, a dozen motes).
register("nether_audit", {{kind = "single", n = 12, at = "target", color = "#3a2a22", mote = true,
	shape = {"box", {-0.4, 0, -0.4}, {0.4, 1.6, 0.4}}, vel = {{-0.3, 0.2, -0.3}, {0.3, 1, 0.3}},
	exp = {0.6, 1}, size = {6, 10}}})
-- A boon taken: a short glow round the player (to him alone).
register("nether_boon", {{kind = "single", n = 10, at = "target", color = "#f0d890", mote = true,
	blend = "add", glow = 12, shape = {"sphere", {0, 1, 0}, 0.8, false}, radial = {0.4, 0.8},
	exp = {0.6, 0.6}, size = {5, 8}}})
function P.glow(player)
	grug_core.particles.play("nether_boon", {target = player:get_pos(), viewer = player:get_player_name()})
end

-- The audit: a Wickling at each audit spot, its home there, going for the opener (an
-- ordinary Wickling of the cast's, unsaved; its place {kind "audit"} is never counted down
-- or respawned: grug_mobs nether_places.lua settles it like a pack member, and its size never
-- runs out). It drops no coin (the strongbox pays BOX_COINS, the user's Q4) and leaves once it
-- has had no target for AUDIT_IDLE seconds, so audits never wait for a later visitor.
-- Members whose object is gone drop out of the watch.
local function watch_audit(place, idle)
	local left = {}
	for _, object in ipairs(place.live) do
		local ent = object:get_pos() and object:get_luaentity()
		if ent and (ent.health or 0) > 0 then
			if ent.attack then
				idle[object] = 0
			else
				idle[object] = (idle[object] or 0) + 1
			end
			if idle[object] >= P.AUDIT_IDLE then object:remove() else left[#left + 1] = object end
		end
	end
	place.live = left
	if #left > 0 then core.after(1, watch_audit, place, idle) end
end
P.watch_audit = watch_audit
function P.audit(poi, player)
	local gm = rawget(_G, "grug_mobs")
	if not (gm and gm.add_entity_unsaved and core.registered_entities[P.AUDIT_MOB]) then return 0 end
	local place = {id = "audit:" .. poi.id, kind = "audit", site = poi.site, size = math.huge,
		dead = 0, live = {}}
	local n = 0
	for _, q in ipairs(poi.spots.audit or {}) do
		local pos = {x = q.x, y = q.y - 0.5, z = q.z}
		local object = gm.add_entity_unsaved(pos, P.AUDIT_MOB)
		local ent = object and object:get_luaentity()
		if ent then
			n = n + 1
			if gm.place_on_ground then gm.place_on_ground(object, pos) end
			ent.delay = 0
			ent._grug_home, ent._grug_camp_pos = {x = pos.x, y = pos.y, z = pos.z}, {x = pos.x, y = pos.y, z = pos.z}
			ent.temp = ent.temp or {}
			ent.temp.grug_nether_place = place
			ent.drops = {}
			place.live[#place.live + 1] = object
			if ent.do_attack then ent:do_attack(player) end
			grug_core.particles.play("nether_audit", {target = pos})
		end
	end
	if n > 0 then core.after(1, watch_audit, place, {}) end
	return n
end


-- The handlers by the spot's name (the record's interactables): fn(poi, player).
P.handlers = {}
P.handlers.box = function(poi, player)
	if not P.take(player, poi.id) then
		return say(player, "You have taken this house's coins already.")
	end
	give(player, P.COIN .. " " .. P.BOX_COINS)
	local n = P.audit(poi, player)
	say(player, ("You take %d branded coins.%s"):format(P.BOX_COINS,
		n > 0 and " The house calls its audit!" or ""), n > 0 and grug_core.FLASH_COLOR.error or nil)
end
P.handlers.stash = function(poi, player)
	if not P.take(player, poi.id) then
		return say(player, "The pack holds nothing more for you.")
	end
	for _, item in ipairs(P.supply(poi.floor)) do give(player, item) end
	say(player, "You take what the fallen left behind.")
	core.chat_send_player(player:get_player_name(), core.colorize("#c8b89a", P.journal(poi.id)))
end

-- A right-click on a place's node.
function P.use(pos, player)
	if not (player and player:is_player()) or player:get_hp() <= 0 or not N then return end
	local at = by_node[key(round(pos))]
	if not at or grug_core.nether_reset.behind(player) then return end
	local fn = P.handlers[at.name]
	if fn then fn(at.poi, player) end
end
-- The nodes a right-click on which is P.use's.
function P.interactive(names)
	for _, node in ipairs(names) do
		core.override_item(node, {on_rightclick = function(pos, _, clicker) P.use(pos, clicker) end})
	end
end
P.interactive({"grug_nether:strongbox", "grug_nether:supply_pack"})

-- ---- the players near the places, the layout ----------------------------------------------
-- fn(player, pos) once a second for each player in the Nether (the kinds that watch players).
P.passes = {}
local place_at = grug_core.nether.place_at
grug_core.register_player_pass(1, function(player)
	if not N or #P.passes == 0 then return end
	local pos = player:get_pos()
	if not pos or not place_at(pos) then return end
	for _, fn in ipairs(P.passes) do fn(player, pos) end
end)
-- fn(N, record) once the layout was read (each kind's own reading).
P.on_layout = {}
core.register_on_mods_loaded(function()
	local mapgen = rawget(_G, "grug_mapgen")
	N = mapgen and mapgen.nether
	if not (N and N.ready and N.placements) then
		N = nil
		return
	end
	record = N.record
	local INTERACT = {box = true, stash = true, lectern = true, bloom = true, stone = true}
	for _, poi in ipairs(N.placements.pois or {}) do
		for name, sp in pairs(poi.spots or {}) do
			if INTERACT[name] and type(sp) == "table" and sp.front and poi.kind ~= "waystone" then
				by_node[key(sp)] = {poi = poi, name = name}
			end
		end
	end
	for _, fn in ipairs(P.on_layout) do fn(N, record) end
	core.log("action", ("[grug_nether] places: %d of the layout's"):format(#(N.placements.pois or {})))
end)

-- (for the fixture and the probes)
function P.state()
	return {by_node = by_node}
end
