-- Round 91.1 lane RIFT portable test (round91.1-plan.md §2 ruling 5, §3 "RIFT").
--
--   luajit tools/r911_rift/portable_test.lua [repo]
--
-- Loads the REAL grug_core combat.lua (base_pool, the armour helper and the
-- central hp-change modifier) with environment_damage.lua, the REAL grug_mobs levels.lua (the tiers) and
-- the REAL grug_mobs rift_spawn.lua on a fake engine whose set_hp runs the
-- modifier as the engine does. Checks:
--   A  the amount: an unarmoured same-level Mage loses 0.70 x 0.80 x the
--      neutral pool (70 % of its own pool) to a normal Rift Spawn at 52 and
--      at 60 (1,156 and 1,510); a rare's burst is 1.4 times that, an elite's
--      1.8 (the tier's damage factor); an elite's kills a Mage at 60; the
--      mob's swing damage and the pressure fit play no part;
--   M  mitigation: armour lowers it by the real armour curve at the Rift
--      Spawn's level; a dodge takes all of it;
--   T  the targets: a mob and an NPC in the radius take nothing; every player
--      in the radius is hit once, one outside it not at all; the Rift Spawn
--      is gone afterwards and does not burst again; an immortal player is
--      left alone (no dodge roll, nothing set);
--   D  the death line (the real death_messages.lua): a player the burst kills
--      is defeated by the Rift Spawn, as by a mob's punch; a punch without
--      puncher or actor keeps the fallback line;
--   L  the loot: the static rows Abyssal Crystal 1 in 2 and Rough Diamond 1 in
--      10, one each, no Slime Gel; no band table at any level (the real
--      subtypes.lua over data/drops.json); both payouts through the real
--      price_rules.lua; the real recipe-details source index names the Rift
--      Spawn for both items.
-- Prints "R911 RIFT PORTABLE PASS checks=<n>" or the failures.
local repo = arg[1] or "."

local checks, failures = 0, 0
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

-- ---- The fake engine ---------------------------------------------------------

local hp_modifiers = {}
local clock = 1700000000
core = {
	registered_items = {}, registered_entities = {}, registered_nodes = {},
	settings = {get = function() return nil end},
	get_us_time = function() return clock * 1000000 end,
	register_on_player_hpchange = function(fn, modifier)
		if modifier then hp_modifiers[#hp_modifiers + 1] = fn end
	end,
	get_connected_players = function() return {} end,
	get_player_by_name = function() return nil end,
	is_player = function(obj)
		return type(obj) == "table" and obj.is_player ~= nil and obj:is_player()
	end,
	chat_send_player = function() end,
	chat_send_all = function() end,
	colorize = function(_, text) return text end,
	add_particlespawner = function() end,
	after = function() end,
	global_exists = function(name) return rawget(_G, name) ~= nil end,
	get_mod_storage = function()
		return {get_string = function() return "" end, set_string = function() end}
	end,
	serialize = function() return "return {}" end,
	deserialize = function() return {} end,
	formspec_escape = function(text) return text end,
	log = function() end,
	get_objects_in_area = function() return {} end,
}
setmetatable(core, {__index = function(_, key)
	if type(key) == "string" and key:match("^register_") then return function() end end
	return nil
end})
vector = {new = function(x, y, z) return {x = x, y = y, z = z} end}
grug_sounds = {CLICK_STYLE = "", play = function() return false end}

grug_core = {particles = {play = function() end}}
dofile(repo .. "/mods/CORE/grug_core/hud_layout.lua")
dofile(repo .. "/mods/CORE/grug_core/combat_ray.lua")
dofile(repo .. "/mods/CORE/grug_core/combat.lua")
-- The lava and node shares the modifier asks (as tools/r70_death loads them).
dofile(repo .. "/tools/r81_passes/all_players_pass.lua")(grug_core, core)
dofile(repo .. "/mods/CORE/grug_core/environment_damage.lua")
dofile(repo .. "/mods/CORE/grug_core/death_messages.lua")
check(#hp_modifiers == 1, "the central modifier registers")
local modifier = hp_modifiers[1]
function grug_core.feed() return true end
function grug_core.get_armor_rating(player) return player.rating or 0 end
function grug_core.get_dodge_chance(player) return player.dodge or 0 end

-- levels.lua for the tiers; the Rift Spawn registers into the same table.
grug_core.nearest_tag_player_d2 = function() end
grug_xp = {mob_xp = function(level) return 25 + 5 * level end}
grug_mobs = {}
dofile(repo .. "/mods/ENTITIES/grug_mobs/levels.lua")
local def
grug_mobs.register_mob = function(_, d) def = d end
mobs = {spawn = function() end}
dofile(repo .. "/mods/ENTITIES/grug_mobs/rift_spawn.lua")
if not check(def ~= nil and type(def.do_custom) == "function", "the Rift Spawn registers") then
	error("R911 RIFT PORTABLE FAIL")
end

-- Objects in the world: the radius query measures from the burst's position.
local world = {}
core.get_objects_inside_radius = function(pos, radius)
	local out = {}
	for _, object in ipairs(world) do
		local p = object:get_pos()
		local dx, dy, dz = p.x - pos.x, p.y - pos.y, p.z - pos.z
		if dx * dx + dy * dy + dz * dz <= radius * radius then out[#out + 1] = object end
	end
	return out
end

-- A player whose set_hp runs the modifier as the engine does (s_player.cpp:
-- the modifier's result replaces the change, then the clamp).
local function player(name, hp_max, pos, rating, dodge)
	local p = {name = name, hp = hp_max, hp_max = hp_max, pos = pos,
		rating = rating, dodge = dodge, sets = 0, punches = 0, reasons = {}}
	function p:is_player() return true end
	function p:get_player_name() return self.name end
	function p:get_hp() return self.hp end
	function p:get_pos() return self.pos end
	function p:get_properties() return {hp_max = self.hp_max} end
	function p:get_luaentity() return nil end
	function p:get_armor_groups() return self.armor_groups or {fleshy = 100} end
	function p:punch() self.punches = self.punches + 1 end
	function p:set_hp(hp, reason)
		self.sets = self.sets + 1
		self.reasons[#self.reasons + 1] = reason
		local change = modifier(self, hp - self.hp, reason or {type = "set_hp"})
		self.hp = math.max(0, math.min(self.hp_max, self.hp + change))
	end
	return p
end

-- A mob or an NPC: any hurt would come as a punch or a set_hp.
local function entity(pos, ent)
	local e = {pos = pos, ent = ent, punches = 0, sets = 0}
	function e:is_player() return false end
	function e:get_pos() return self.pos end
	function e:get_luaentity() return self.ent end
	function e:get_hp() return 100 end
	function e:punch() self.punches = self.punches + 1 end
	function e:set_hp() self.sets = self.sets + 1 end
	return e
end

local MOB_POS = {x = 0, y = 10, z = 0}

-- One burst of a Rift Spawn at `level`/`tier` with `target` in reach.
local function burst(level, tier, target)
	local removed = 0
	local mob = {
		v_start = true, timer = 1.99, explosion_timer = 2, reach = 3,
		attack = target, _grug_level = level, _grug_tier = tier,
		description = def.description,
		damage = 999, -- the swing's damage: must play no part in the burst
		line_of_sight = function() return true end,
		stop_attack = function() end,
	}
	mob.object = {
		get_pos = function() return MOB_POS end,
		remove = function() removed = removed + 1 end,
		get_luaentity = function() return mob end,
		is_player = function() return false end,
		punch = function() end,
	}
	world[#world + 1] = mob.object
	def.do_custom(mob, 0.05)
	def.do_custom(mob, 0.05)
	return removed
end

local function mage_pool(level)
	return math.floor(grug_core.base_pool(level) * 0.80 + 0.5)
end
local function at(dx)
	return {x = MOB_POS.x + dx, y = MOB_POS.y, z = MOB_POS.z}
end

-- ---- A: the amount -------------------------------------------------------------

local EXPECTED = {[52] = 1156, [60] = 1510}
for _, level in ipairs({52, 60}) do
	world = {}
	local mage = player("mage" .. level, mage_pool(level), at(1))
	world[1] = mage
	burst(level, "normal", mage)
	local lost = mage.hp_max - mage.hp
	eq(lost, EXPECTED[level], "A a normal burst at " .. level .. " costs the unarmoured Mage")
	check(math.abs(lost / mage.hp_max - 0.70) < 0.001,
		"A that is 70 % of the Mage's pool at " .. level .. " (" .. lost / mage.hp_max .. ")")
	eq(mage.sets, 1, "A one set_hp at " .. level)
	local reason = mage.reasons[1] or {}
	eq(reason.type, "punch", "A the hit is a punch for dodge and absorb")
	eq(reason.custom_type, grug_core.ARMOR_APPLIED_CUSTOM_TYPE,
		"A armour applied once, by the burst")
	eq(reason.object, nil, "A no puncher: the pressure fit never sees it")
	eq(mage.punches, 0, "A no swing")
	for _, row in ipairs({{"rare", 1.4}, {"elite", 1.8}}) do
		world = {}
		local other = player(row[1] .. level, 100000, at(1))
		world[1] = other
		burst(level, row[1], other)
		eq(other.hp_max - other.hp, math.floor(0.56 * row[2] * grug_core.base_pool(level) + 0.5),
			"A a " .. row[1] .. " burst at " .. level .. " is " .. row[2] .. " times the share")
	end
end
eq(grug_mobs.tier_damage_factor("rare"), 1.4, "A the rare's factor read from levels.lua")
eq(grug_mobs.tier_damage_factor("elite"), 1.8, "A the elite's factor read from levels.lua")
eq(grug_mobs.tier_damage_factor(nil), 1, "A an untiered mob is normal")
world = {}
local doomed = player("doomed", mage_pool(60), at(1))
world[1] = doomed
burst(60, "elite", doomed)
eq(doomed.hp, 0, "A an elite's burst at 60 kills an unarmoured Mage")

-- ---- M: mitigation -----------------------------------------------------------

for _, rating in ipairs({40, 120}) do
	world = {}
	local knight = player("knight" .. rating, 100000, at(1), rating)
	world[1] = knight
	burst(60, "normal", knight)
	local lost = knight.hp_max - knight.hp
	local reduction = grug_core.armor_reduction(rating, 60, 0.70)
	eq(lost, math.ceil(1510 * (1 - reduction)), "M armour " .. rating .. " at the Rift Spawn's level")
	check(lost < 1510 and lost > 0, "M armour " .. rating .. " lowers the burst")
end
world = {}
local dodger = player("dodger", 5000, at(1), 0, 1)
world[1] = dodger
burst(60, "normal", dodger)
eq(dodger.hp, 5000, "M a dodge takes the whole burst")

-- ---- T: the targets --------------------------------------------------------

world = {}
local target = player("target", 100000, at(1))
local beside = player("beside", 100000, {x = MOB_POS.x, y = MOB_POS.y, z = MOB_POS.z + 3.4})
local outside = player("outside", 100000, at(3.6))
local mob = entity(at(1.5), {_cmi_is_mob = true, type = "monster", health = 100})
local npc = entity(at(-2), {_cmi_is_mob = true, type = "npc", health = 100})
local thing = entity(at(-1), {name = "__builtin:item"})
world = {target, beside, outside, mob, npc, thing}
local removed = burst(52, "normal", target)
eq(target.hp_max - target.hp, 1156, "T the target is hit")
eq(target.sets, 1, "T the target is hit once")
eq(beside.hp_max - beside.hp, 1156, "T a player 3.4 away is hit")
eq(beside.sets, 1, "T that player is hit once")
eq(outside.sets, 0, "T a player 3.6 away is not hit")
eq(mob.punches + mob.sets, 0, "T a mob in the radius takes nothing")
eq(npc.punches + npc.sets, 0, "T an NPC in the radius takes nothing")
eq(thing.punches + thing.sets, 0, "T another object takes nothing")
eq(removed, 1, "T the Rift Spawn is gone after its burst, and bursts once")

-- An immortal player (stasis, an admin): the engine would not damage him, so
-- the burst leaves him alone before the dodge roll and the absorb.
world = {}
local ghost = player("ghost", 5000, at(1), 0, 1)
ghost.armor_groups = {immortal = 1}
local fed = 0
local real_feed = grug_core.feed
grug_core.feed = function() fed = fed + 1 return true end
world[1] = ghost
burst(60, "normal", ghost)
grug_core.feed = real_feed
eq(ghost.sets, 0, "T an immortal player is not hit")
eq(fed, 0, "T and gets no dodge line")

-- ---- D: the death line ------------------------------------------------------

world = {}
local victim = player("victim", mage_pool(60), at(1))
world[1] = victim
burst(60, "elite", victim)
eq(victim.hp, 0, "D the elite's burst kills")
local reason = victim.reasons[1] or {}
eq(reason.grug_actor, "Rift Spawn", "D the hit names the Rift Spawn")
local category, line = grug_core.death_message("victim", reason)
eq(category, "mob", "D the death is a mob's")
check(line and line:find("Rift Spawn", 1, true) ~= nil,
	"D the line names the Rift Spawn (" .. tostring(line) .. ")")
local plain_category = grug_core.death_message("victim",
	{type = "punch", custom_type = grug_core.ARMOR_APPLIED_CUSTOM_TYPE})
eq(plain_category, "fallback", "D a hit without puncher or actor keeps the fallback")
eq((grug_core.death_message("victim", {type = "punch", grug_actor = "grug_mobs:rift_spawn"})),
	"fallback", "D a technical name is no actor")

-- ---- L: the loot (step 2, the user's pick) ------------------------------------

-- The real subtypes.lua with only drops.json as data: band_drop_rows is the
-- lookup aggro.lua's drop filter asks first (a nil answer keeps the
-- definition's static drops).
local json = dofile(repo .. "/tools/r28_b4_quests/json.lua")
local MOBS = repo .. "/mods/ENTITIES/grug_mobs"
local handle = assert(io.open(MOBS .. "/data/drops.json", "rb"))
local drops_text = handle:read("*a")
handle:close()
core.get_modpath = function() return MOBS end
core.get_current_modname = function() return "grug_mobs" end
core.get_dir_list = function() return {} end
core.parse_json = function(text)
	if text == drops_text then return json.decode(text) end
	return {}
end
table.copy = table.copy or function(t)
	local out = {}
	for k, v in pairs(t) do out[k] = v end
	return out
end
dofile(MOBS .. "/subtypes.lua")
local by = {}
for _, row in ipairs(def.drops) do by[row.name] = row end
eq(#def.drops, 2, "L two static rows, the Slime Gel row gone")
local crystal = by["grug_materials:abyssal_crystal"] or {}
local diamond = by["grug_materials:rough_diamond"] or {}
check(crystal.chance == 2 and crystal.min == 1 and crystal.max == 1,
	"L Abyssal Crystal 1 in 2, one")
check(diamond.chance == 10 and diamond.min == 1 and diamond.max == 1,
	"L Rough Diamond 1 in 10, one")
for level = 1, 60 do
	if grug_mobs.band_drop_rows({name = "grug_mobs:rift_spawn", _grug_level = level}) ~= nil then
		check(false, "L no band table at " .. level .. ": the static rows roll")
	end
end
check(true, "L no band table at any level")
-- The recipe details page's real source index names the Rift Spawn.
grug_jobs = {}
local S = dofile(repo .. "/mods/PLAYER/grug_jobs/sources.lua")
grug_jobs = nil
local index = S.build({entities = {["grug_mobs:rift_spawn"] = def}})
for _, item in ipairs({"grug_materials:abyssal_crystal", "grug_materials:rough_diamond"}) do
	local named = false
	for _, source in ipairs(index.sources(item) or {}) do
		if source.kind == "drop" and source.mob == "grug_mobs:rift_spawn" and
				source.label == "Rift Spawn" then named = true end
	end
	check(named, "L the details page names the Rift Spawn for " .. item)
end
local rules = dofile(repo .. "/mods/ENTITIES/grug_traders/price_rules.lua")
eq(rules.payout("raw", 5), 40, "L Abyssal Crystal pays 40c (raw, harvest tier 5)")
eq(rules.payout("gem", 6), 400, "L Rough Diamond pays 400c (gem, tier 6)")

print(("%d checks, %d failures"):format(checks, failures))
if failures > 0 then
	error("R911 RIFT PORTABLE FAIL")
end
print("R911 RIFT PORTABLE PASS checks=" .. checks)
