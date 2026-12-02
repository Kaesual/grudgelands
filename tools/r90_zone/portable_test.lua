-- Round 90 lane ZONE portable test (LuaJIT): the Nether as one zone and the
-- rules it switches (docs/planning/round90-plan.md §3.2, §4 ZONE). Loads the
-- shipped grug_core/nether.lua, grug_pvp/rules.lua, grug_core/protection.lua
-- and placement.lua, grug_mobs/spawn_policy.lua and spawn_abms.lua, and
-- grug_map/atlas.lua and providers.lua on stubs. The other rules are cases
-- in the fixtures of their mechanisms: the mounts in tools/r72_mounts, the
-- depth pulse in tools/r46_dp, the location names in tools/r28_m1, the
-- minimap in tools/r27_minimap, the map window in tools/r66_map, the
-- location flag through grug_pvp's real sample, the eligibility by faction,
-- the combat logout and the kill credit in tools/r31_pvp, the guild's T6
-- band in tools/r58_consume.
--
--   luajit tools/r90_zone/portable_test.lua [REPO]
--
--   Z  the zone: the border chunk's rows, the first Nether row, a float
--      position by its node, the hall box inclusive and by node, in_band_y
--   P  PvP (rules.lua R.zone_answers with the zone): contested below the
--      border under any column (deep ocean's nil rule included), the hall
--      peaceful for both factions; the flag set below, ended in the hall for
--      both; above the border every answer is the zone's as before; in the
--      hall the 60 s after the last contact and the button still flag, an
--      unflagged player can neither attack out nor heal a flagged ally, a
--      flagged pair still fights; the logout and the credit rules unchanged
--   X  protection: nothing dug or placed below the border for either faction
--      or none, the bypass and the empty actor as before, the hint; a torch
--      placed through placement.lua's seam passes, a block does not, and
--      the seam leaks nowhere else (a town); a world exception (the torch
--      rule's seam) answers for a placed torch; the terrain guard
--      (world_alterable) refuses the band; the lowest overworld row as before
--   S  spawns: every row refused below the border, the independent
--      authorities' too, as before above it; the merged spawn ABM's range
--      ends above the band
--   A  maps: atlas.in_nether and same_side; the party provider shows no
--      member across the border, either way
-- Prints "R90 ZONE PORTABLE PASS checks=<n>" or raises on the first failure.
local repo = arg[1] or "."
local checks = 0
local function check(ok, label)
	checks = checks + 1
	if not ok then error("FAIL " .. label, 2) end
end

local N = dofile(repo .. "/mods/CORE/grug_core/nether.lua")

-- ---- Z. The zone ---------------------------------------------------------------
check(N.place_at({x = 0, y = -4992, z = 0}) == nil, "Z the lowest overworld row")
check(N.place_at({x = 0, y = -4992.6, z = 0}) == "border", "Z a float in row -4993 is the border")
check(N.place_at({x = 0, y = -4992.4, z = 0}) == nil, "Z a float in row -4992 is not")
check(N.place_at({x = 0, y = -4992.5, z = 0}) == nil, "Z -4992.5 itself is outside (half up, not away from zero)")
check(N.place_at({x = 0, y = -4993, z = 0}) == "border", "Z the border chunk's top")
check(N.place_at({x = 0, y = -5072, z = 0}) == "border", "Z the border chunk's bottom")
check(N.place_at({x = 0, y = -5073, z = 0}) == "nether", "Z the first Nether row")
check(N.place_at({x = 9000, y = -31000, z = -9000}) == "nether", "Z the map floor, any column")
check(N.level_bottom(1) == -7952, "Z the first level's bottom")
check(N.in_band_y(-4993) and not N.in_band_y(-4992), "Z in_band_y at the border's top")
check(N.hall() == nil and N.place_at({x = 10, y = -5200, z = 10}) == "nether", "Z no hall yet")
N.set_hall({min = {x = 0, y = -5210, z = 0}, max = {x = 20, y = -5200, z = 30}})
check(N.place_at({x = 0, y = -5210, z = 0}) == "hall", "Z the hall's min corner")
check(N.place_at({x = 20, y = -5200, z = 30}) == "hall", "Z the hall's max corner")
check(N.place_at({x = 20.4, y = -5210.5, z = 30.3}) == "hall", "Z feet on the floor at the corner")
check(N.place_at({x = 20.6, y = -5205, z = 10}) == "nether", "Z beyond the max x face")
check(N.place_at({x = 10, y = -5211, z = 10}) == "nether", "Z the floor node itself")
check(N.place_at({x = 10, y = -5199, z = 10}) == "nether", "Z above the hall")
check(N.NAMES.nether == "The Nether" and N.NAMES.hall == "Arrival Hall" and
	N.NAMES.border == "The Nether", "Z the working names")

local HALL = {x = 10, y = -5205, z = 10}
local DEEP = {x = 100, y = -6000, z = 100}

-- ---- P. PvP --------------------------------------------------------------------
local R = dofile(repo .. "/mods/PLAYER/grug_pvp/rules.lua")
local column = {} -- x -> the zone answers of that column above
local zones = {
	pvp_rule_at = function(pos)
		local c = column[pos.x] or "peaceful_accord"
		if c == "ocean" then return nil end
		if pos.y <= -501 then return "contested" end
		return c == "contested" and "contested" or "peaceful"
	end,
	faction_at = function(pos)
		local c = column[pos.x] or "peaceful_accord"
		return c == "peaceful_throng" and "throng" or "accord"
	end,
}
local function answer(pos, own, nether)
	local rule, here = R.zone_answers(zones, {}, pos, nether)
	return R.territory(rule, here, own)
end
column[100], column[200], column[300] = "ocean", "peaceful_throng", "contested"
for _, x in ipairs({100, 200, 300, 400}) do
	for _, y in ipairs({-5073, -6000, -7952, -12000}) do
		local pos = {x = x, y = y, z = 5}
		check(answer(pos, "accord", N) == "contested" and answer(pos, "throng", N) == "contested",
			"P contested below the border under column " .. x .. " at " .. y)
	end
	check(answer({x = x, y = -5000, z = 5}, "accord", N) == "contested", "P the border chunk")
end
-- The deep-ocean column above answers nothing today: without the zone a
-- player down there would keep whatever flag they had.
check(answer({x = 100, y = -6000, z = 5}, "accord", nil) == nil, "P without the zone: no answer under the sea")
check(R.location(false, "contested", nil, "accord") == "contested", "P arriving below flags")
local rule, here = R.zone_answers(zones, {}, HALL, N)
check(rule == "peaceful" and here == nil, "P the hall: peaceful, no owner")
check(answer(HALL, "accord", N) == "friendly" and answer(HALL, "throng", N) == "friendly",
	"P the hall is friendly for both factions")
check(R.location("contested", rule, here, "accord") == false and
	R.location("contested", rule, here, "throng") == false, "P the hall ends the location flag for both")
-- Above the border every answer is the zone's, the deep rule's included.
for _, case in ipairs({{{x = 200, y = 10, z = 5}, "accord", "enemy"}, {{x = 200, y = 10, z = 5}, "throng", "friendly"},
		{{x = 400, y = 10, z = 5}, "accord", "friendly"}, {{x = 300, y = 10, z = 5}, "accord", "contested"},
		{{x = 400, y = -501, z = 5}, "accord", "contested"}, {{x = 400, y = -4992, z = 5}, "throng", "contested"},
		{{x = 100, y = -4992, z = 5}, "throng", nil}}) do
	check(answer(case[1], case[2], N) == case[3] and answer(case[1], case[2], nil) == case[3],
		"P above the border unchanged at " .. case[1].x .. "," .. case[1].y .. " for " .. case[2])
end
-- The standing rules inside the hall (the location flag false there).
local now = 2000000
local function rec(contact_ago, button_left)
	return {loc = false, button_until = button_left and now + button_left or 0,
		contact_at = contact_ago and now - contact_ago or 0}
end
check(R.flagged(rec(59), now) and R.state(rec(59), now).reason == "contact",
	"P the hall: 59 s after the last contact still flagged")
check(not R.flagged(rec(60), now), "P the hall: 60 s after it, safe")
check(R.flagged(rec(nil, 30), now), "P the hall: a pressed button keeps its 60 s")
local outside = {loc = "contested", button_until = 0, contact_at = 0}
check(not R.can_harm(rec(), outside, now) and not R.can_harm(outside, rec(), now),
	"P no attack out of the hall by an unflagged player, none into it")
check(R.can_harm(rec(10), outside, now), "P a flagged player in the hall still fights")
check(not R.can_support(rec(), outside, now), "P no heal from the hall on a flagged ally")
check(R.can_support(rec(), rec(), now), "P healing an unflagged ally in the hall")
-- The logout and the credit: unchanged by place.
check(R.logout_death({loc = "contested", button_until = 0, contact_at = now - 5}, now),
	"P a logout in PvP combat below the border is death")
check(R.logout_death(rec(5), now), "P a logout in the hall within 10 s of a contact is death")
check(not R.logout_death(rec(11), now), "P after 10 s it is none")
local damagers = {enemy = now - 14, old = now - 16}
local credited = R.credited(damagers, now)
check(#credited == 1 and credited[1] == "enemy", "P the environment finishes: the enemy of 14 s ago gets the kill")
check(R.pvp_death({enemy = now - 29}, now) and not R.pvp_death({enemy = now - 31}, now),
	"P a death to lava 29 s after an enemy's hit is a PvP death, 31 s is not")

-- ---- X. Protection -------------------------------------------------------------
local nodes = {}
local function key(pos) return pos.x .. "," .. pos.y .. "," .. pos.z end
local placed = {}
local REG = {
	air = {name = "air", buildable_to = true, walkable = false},
	["grug_nether:brimstone"] = {name = "grug_nether:brimstone"},
	["default:cobble"] = {name = "default:cobble", type = "node", groups = {}},
	["default:torch"] = {name = "default:torch", type = "node", walkable = false,
		groups = {torch = 1, attached_node = 1}},
	["default:stone"] = {name = "default:stone"},
}
local privs = {admin = true}
_G.core = {
	registered_nodes = REG, registered_entities = {}, nodedef_default = {},
	check_player_privs = function(name) return privs[name] == true end,
	is_protected = function() return false end,
	get_node_or_nil = function(pos) return {name = nodes[key(pos)] or "air"} end,
	get_objects_inside_radius = function() return {} end,
	-- builtin's item_place_node as far as protection goes (builtin/game/item.lua)
	item_place_node = function(itemstack, placer, pointed)
		local cell = pointed.above
		if core.is_protected(cell, placer:get_player_name()) then return itemstack, nil end
		nodes[key(cell)] = itemstack:get_name()
		placed[#placed + 1] = cell
		return itemstack, cell
	end,
}
local world_refuses = false
local factions = {ann = "accord", ben = "throng", cid = nil, admin = "accord"}
_G.grug_zones = {
	territory_rule_at = function(pos) return pos.y <= -501 and "contested_land" or "accord_home" end,
	hard_protection_kind_at = function() return nil end,
	water_class_at = function() return "land" end,
}
_G.grug_core = {nether = N,
	zone_authority_installed = function() return true end,
	get_player_faction = function(name) return factions[name] end,
	world_protected_for_faction = function() return world_refuses end,
	world_feature_at = function() return nil end,
	in_combat = function() return false end,
	feed = function() end,
}
dofile(repo .. "/mods/CORE/grug_core/protection.lua")
dofile(repo .. "/mods/CORE/grug_core/placement.lua")
local LOW = {x = 5, y = -4992, z = 5}
for _, who in ipairs({"ann", "ben", "cid"}) do
	for _, pos in ipairs({{x = 5, y = -4993, z = 5}, {x = 5, y = -5072, z = 5}, DEEP, HALL}) do
		check(core.is_protected(pos, who) == true, "X " .. who .. " can neither dig nor place at " .. pos.y)
	end
	check(grug_core.protection_hint(DEEP, who) == "The Nether – only torches can be placed",
		"X the hint for " .. who)
end
check(core.is_protected(LOW, "ann") == false and core.is_protected(LOW, "ben") == false,
	"X the lowest overworld row: both factions dig (the deep rule) as before")
check(core.is_protected(DEEP, "admin") == false, "X the bypass privilege as before")
check(core.is_protected(DEEP, "") == true, "X an empty actor as before")
check(grug_core.natural_ground_alterable(DEEP) == false and grug_core.world_alterable(DEEP) == false and
	grug_core.ground_growth_allowed(DEEP) == false, "X the terrain guard refuses the band")
check(grug_core.natural_ground_alterable({x = 5, y = -4993, z = 5}) == false, "X and the border chunk")
check(grug_core.world_alterable(LOW) == true, "X the lowest overworld row stays alterable")

local function stack(name)
	return {get_name = function() return name end, get_definition = function() return REG[name] end}
end
local function player(name)
	return {is_player = function() return true end, get_player_name = function() return name end,
		get_hp = function() return 20 end}
end
local function place(name, item, cell)
	local under = {x = cell.x, y = cell.y - 1, z = cell.z}
	nodes[key(under)] = "grug_nether:brimstone"
	local _, at = core.item_place_node(stack(item), player(name), {type = "node", under = under, above = cell})
	return at ~= nil
end
check(place("ann", "default:torch", {x = 1, y = -6000, z = 1}), "X a torch placed in the Nether")
check(place("ben", "default:torch", {x = 2, y = -5205, z = 12}), "X a torch placed in the hall")
check(grug_core.placement.torch_placer == nil, "X the seam forgets the placer afterwards")
check(not place("ann", "default:cobble", {x = 3, y = -6000, z = 3}), "X a block is refused")
check(nodes[key({x = 3, y = -6000, z = 3})] == nil, "X ...and nothing written")
-- The seam leaks nowhere: a torch in a place the world rule refuses.
world_refuses = true
check(not place("ann", "default:torch", {x = 4, y = 20, z = 4}), "X a torch in a town stays refused")
world_refuses = false
check(place("ann", "default:torch", {x = 5, y = 20, z = 5}), "X a torch where the world allows")
-- A placed torch: nobody takes it without the torch rule; its owner's world
-- exception answers (here: the enemy may, the ally not).
local torch = {x = 1, y = -6000, z = 1}
check(core.is_protected(torch, "ann") and core.is_protected(torch, "ben"),
	"X without the torch rule nobody takes a placed torch")
grug_core.register_world_exception(function(pos, name)
	if nodes[key(pos)] ~= "default:torch" then return nil end
	if name == "ben" then return true end
	return false, "Only an enemy can take this torch"
end)
check(core.is_protected(torch, "ben") == false, "X the torch rule lets its enemy take it")
check(core.is_protected(torch, "ann") == true and
	grug_core.protection_hint(torch, "ann") == "Only an enemy can take this torch",
	"X ...and refuses the ally with its hint")
check(core.is_protected(DEEP, "ben") == true, "X the rock beside it stays protected")

-- ---- S. Spawns -----------------------------------------------------------------
_G.core = {settings = {get_bool = function() return true end, get = function() return nil end},
	register_globalstep = function() end, register_on_leaveplayer = function() end,
	get_objects_inside_radius = function() return {} end,
	get_timeofday = function() return 0.5 end,
	get_item_group = function() return 0 end,
	log = function() end}
local mods_loaded, abms = {}, {}
core.register_on_mods_loaded = function(fn) mods_loaded[#mods_loaded + 1] = fn end
core.register_abm = function(def) abms[#abms + 1] = def end
_G.grug_core = {nether = N, DAY_PHASE_START = 0.1875, DAY_PHASE_END = 0.8125}
_G.grug_zones = {mob_level_at = function() return 30 end, id_at = function() return nil end,
	biome_at = function() return "grug_meadows" end}
_G.grug_mapgen = nil
_G.grug_mobs = {spawn_regions = {fallback_palettes = function() return {}, {}, {} end}}
dofile(repo .. "/mods/ENTITIES/grug_mobs/spawn_policy.lua")
grug_mobs.in_start_footprint = function() return false end
local allows = grug_mobs.spawn_policy_allows
check(allows("grug_mobs:zombie", {x = 8, y = -60, z = 8}) == true, "S an underground row above the band")
check(allows("grug_mobs:zombie", {x = 8, y = -4992, z = 8}) == true, "S ...down to the lowest overworld row")
for _, mob in ipairs({"grug_mobs:zombie", "grug_mobs:cave_bat", "grug_mobs:kraken", "grug_mobs:goby",
		"grug_mobs:abyssal_shark"}) do
	for _, pos in ipairs({{x = 8, y = -4993, z = 8}, DEEP, HALL, {x = 8, y = -30000, z = 8}}) do
		check(allows(mob, pos) == false, "S " .. mob .. " refused at " .. pos.y)
	end
end
_G.mobs = {}
dofile(repo .. "/mods/ENTITIES/grug_mobs/spawn_abms.lua")
mobs.register_spawn_abm({nodenames = {"default:stone"}, min_y = -31000, max_y = -2, interval = 30,
	chance = 7000, action = function() end}, "grug_mobs:zombie")
mobs.register_spawn_abm({nodenames = {"default:stone"}, min_y = -300, max_y = -100, interval = 30,
	chance = 7000, action = function() end}, "grug_mobs:cave_bat")
for _, fn in ipairs(mods_loaded) do fn() end
check(#abms == 1 and abms[1].min_y == -4992 and abms[1].max_y == -2,
	"S the merged underground ABM ends above the band (" .. tostring(abms[1] and abms[1].min_y) .. ")")

-- ---- A. Maps -------------------------------------------------------------------
_G.core = {register_on_mods_loaded = function() end}
local online = {}
core.get_player_by_name = function(name) return online[name] end
_G.grug_core = {nether = N, faction_ids = {"accord", "throng"}}
local A = dofile(repo .. "/mods/PLAYER/grug_map/atlas.lua")
_G.grug_map = {atlas = A}
_G.grug_parties = {view = function() return {members = {{name = "up"}, {name = "down"}, {name = "hall"}}} end}
dofile(repo .. "/mods/PLAYER/grug_map/providers.lua")
check(A.in_nether(DEEP) and A.in_nether(HALL) and not A.in_nether(LOW), "A in_nether")
check(A.same_side(DEEP, HALL) and A.same_side(LOW, {x = 0, y = 50, z = 0}) and
	not A.same_side(LOW, DEEP), "A same_side")
local function at(name, pos)
	local p = {get_player_name = function() return name end, get_pos = function() return pos end,
		get_look_horizontal = function() return 0 end}
	online[name] = p
	return p
end
at("up", {x = 0, y = 12, z = 0})
at("down", DEEP)
at("hall", HALL)
local function party_seen(viewer)
	local seen = {}
	for _, marker in ipairs(A.collect_markers(viewer, {party = true})) do seen[#seen + 1] = marker.label end
	table.sort(seen)
	return table.concat(seen, ",")
end
check(party_seen(at("viewer", {x = 5, y = 3, z = 5})) == "up", "A above: only the member above")
check(party_seen(at("viewer", {x = 5, y = -5500, z = 5})) == "down,hall", "A below: only the members below")
online.viewer = nil
-- Without the zone (an older fixture's stub) every member shows.
grug_core.nether = nil
check(party_seen(at("viewer", {x = 5, y = 3, z = 5})) == "down,hall,up", "A no zone: every member")

print("R90 ZONE PORTABLE PASS checks=" .. checks)
