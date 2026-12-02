-- Per-stack equipment quality and affixes (items_crafting.md §§5.1, 6, 6b).
--
-- This mod deliberately publishes the historical `grug_items` API name: the
-- shipped trader probes that one global before offering rolled Uncommons.
-- The mod itself is named grug_quality so its ownership remains explicit.
--
-- Shared item-meta keys (all belong to one concrete ItemStack):
--   grug_quality       integer 1 Common / 2 Uncommon / 3 Rare / 4 reserved
--   grug_ench          ordered {channel, stat, tier, value} affixes; the value
--                      is the enchant rule at the item level and tier
--                      (item_tiers.md §1.1), rewritten whenever either changes
--   grug_ilvl          per-stack item level; absent falls back to _grug_ilvl
--   grug_crowned       1 once a Fallen Crown was applied (crown_item; it may
--                      be applied again while it raises a number)
--   grug_req_level     per-stack equip requirement, absent without an ilvl
--   grug_base_name     uncolored, unaffixed definition name used on rebuild
--   grug_roll_seed     exact PcgRandom seed used for the last affix roll
--   grug_trinket_special authored passive text preserved across regeneration
--
-- Derived consumer keys are rebuilt from grug_ench and are not authorities:
--   _grug_strength, _grug_dexterity, _grug_intelligence,
--   _grug_max_hp_percent, _grug_max_mana_percent, _grug_crit_percent,
--   _grug_dodge_percent, _grug_armor_rating, _grug_attack_speed_percent.

grug_items = {}

local QUALITY = {
	[1] = {name = "Common", color = "#FFFFFF"},
	[2] = {name = "Uncommon", color = "#4A90FF"},
	[3] = {name = "Rare", color = "#FFD700"},
	[4] = {name = "Unique", color = "#FF8000"},
}

local AFFIX = {
	str = {label = "Strength", short = "Str", prefix = "Heavy",
		suffix = "of the Bear", decimals = 0},
	dex = {label = "Dexterity", short = "Dex", prefix = "Quick",
		suffix = "of the Fox", decimals = 0},
	int = {label = "Intelligence", short = "Int", prefix = "Clever",
		suffix = "of the Owl", decimals = 0},
	max_hp_percent = {label = "maximum HP", short = "Max HP",
		prefix = "Stout", suffix = "of the Ox", decimals = 1, percent = true},
	max_mana_percent = {label = "maximum Mana", short = "Max Mana",
		prefix = "Attuned", suffix = "of the Raven", decimals = 1,
		percent = true},
	crit_percent = {label = "Crit", short = "Crit", prefix = "Lucky",
		suffix = "of the Eagle", decimals = 1, percent = true},
	attack_speed_percent = {label = "attack speed", short = "Attack speed",
		prefix = "Swift", suffix = "of the Hornet", decimals = 1,
		percent = true},
	dodge_percent = {label = "Dodge", short = "Dodge", prefix = "Elusive",
		suffix = "of the Cat", decimals = 1, percent = true},
	-- Stored with one decimal, shown x10 as a whole number like every armor
	-- rating (grug_gear.format_armor, Round 78): a stored 4.8 reads "+48".
	armor_rating = {label = "armor rating", short = "Armor", prefix = "Stalwart",
		suffix = "of the Tortoise", decimals = 1, rating = true},
}

local POOLS = {
	greataxe = {"str", "attack_speed_percent", "crit_percent", "max_hp_percent"},
	sword = {"str", "dex", "attack_speed_percent", "crit_percent",
		"max_hp_percent", "max_mana_percent"},
	dagger = {"str", "dex", "int", "attack_speed_percent", "crit_percent",
		"max_hp_percent", "max_mana_percent"},
	bow = {"dex", "crit_percent", "attack_speed_percent", "max_hp_percent",
		"max_mana_percent"},
	caster_weapon = {"int", "max_mana_percent", "crit_percent",
		"max_hp_percent"},
	shield = {"str", "dex", "max_hp_percent", "armor_rating"},
	spellbook = {"int", "max_mana_percent", "crit_percent", "max_hp_percent"},
	metal_armor = {"str", "max_hp_percent", "armor_rating"},
	leather_armor = {"dex", "max_hp_percent", "max_mana_percent",
		"crit_percent", "dodge_percent"},
	cloth_armor = {"int", "max_mana_percent", "max_hp_percent", "crit_percent"},
	trinket_prefix = {"str", "int", "dex"},
	trinket_suffix = {"max_hp_percent", "max_mana_percent", "crit_percent"},
}

-- Gear drops per kill (round33-plan.md §2.1), percent of a white, a blue and
-- a gold item. One roll decides, so a kill drops at most one item. Named
-- rares (tier "rare"), zone leaders and war-camp captains (§2.9a, whatever
-- their tier) share the elite row; a critter drops no gear.
local ELITE_DROPS = {white = 10, blue = 10, gold = 5}
grug_items.DROP_CHANCES = {
	normal = {white = 5, blue = 2, gold = 1},
	elite = ELITE_DROPS,
	rare = ELITE_DROPS,
}

-- Bosses: the Kings, the dragons and the rift boss (Round 36) through their
-- reward ledger, a fortress General on every enemy player's kill of him
-- (Round 31: he has no ledger). Always `count` items, each gold at `gold`
-- percent (`gold_of` by boss kind), else blue, at a fixed item level. Their
-- other loot (Fallen Crown, Scaled Hide, war trophies) comes from their own
-- code. `locked`: what a kill inside the character's 24-hour loot lockout
-- gives instead, by boss kind -- the rift boss an elite's roll at its level
-- (round36-plan.md §2.1), every other boss nothing. Round 91 ALTAR: the Tithe
-- Altar's boss ("nether"), always gold at item level 70 (round91-plan.md
-- ruling 2.3.6).
grug_items.BOSS_DROPS = {count = 2, gold = 50,
	ilvl = {king = 70, general = 65, dragon = 70, rift = 60, nether = 70},
	gold_of = {nether = 100},
	locked = {rift = "elite"}}

-- A bag from any mob, independent of the gear roll: `chance` percent per
-- kill, the size by the mob's level.
grug_items.BAG_DROPS = {chance = 0.1, sizes = {
	{maximum = 15, item = "grug_inventory:bag_small"},
	{maximum = 30, item = "grug_inventory:bag_medium"},
	{maximum = 45, item = "grug_inventory:bag_large"},
	{item = "grug_inventory:bag_great"},
}}

-- The enchant tier of an item level (round33-plan.md §2.3): 1-10 is T1 ...
-- 51-60 T6; above 60 (boss drops) T7.
function grug_items.enchant_tier(ilvl)
	ilvl = math.floor(tonumber(ilvl) or 1)
	if ilvl > 60 then return 7 end
	return math.max(1, math.ceil(ilvl / 10))
end

-- The enchant value rule (item_tiers.md §1.1): value = a + b L + c L^2 with
-- L = clamp(min(item level, 10 x tier), 1, 70), rounded to the stat's
-- decimals and at least `minimum`. An enchant grows with its item's level up
-- to its tier's top; T7 (boss drops, the crown) reaches item level 70.
local CURVES = {
	str = {a = 0.8, b = 0.15, c = 0.0025, minimum = 1},
	dex = {a = 0.8, b = 0.13, c = 0.0011, minimum = 1},
	int = {a = 0.8, b = 0.15, c = 0.0025, minimum = 1},
	crit_percent = {a = 1.7, b = 0.044, c = 0, minimum = 0},
	attack_speed_percent = {a = 1.6, b = 0.04, c = 0, minimum = 0},
	max_hp_percent = {a = 1.6, b = 0.04, c = 0, minimum = 0},
	max_mana_percent = {a = 2.2, b = 0.03, c = 0, minimum = 0},
	dodge_percent = {a = 1.5, b = 0.032, c = 0, minimum = 0},
	armor_rating = {a = 0, b = 0.08, c = 0, minimum = 0.5},
}

function grug_items.enchant_value(stat, ilvl, tier)
	local curve = CURVES[stat]
	if not curve then return nil end
	local level = math.max(1, math.min(math.floor(tonumber(ilvl) or 1),
		10 * (tonumber(tier) or 1), 70))
	local raw = curve.a + curve.b * level + curve.c * level * level
	local factor = AFFIX[stat].decimals == 1 and 10 or 1
	return math.max(curve.minimum, math.floor(raw * factor + 0.5) / factor)
end

-- The value an enchant of `tier` reaches at its tier's top (the station's
-- "up to" label).
function grug_items.enchant_top_value(stat, tier)
	return grug_items.enchant_value(stat, 10 * tier, tier)
end

grug_items.QUALITY = QUALITY
grug_items.AFFIXES = AFFIX
grug_items.POOLS = POOLS

-- Trinket identity specials do not change the two channel-specific pools.
function grug_items.enchant_pool(family, channel)
	return POOLS[family == "trinket" and ("trinket_" .. channel) or family]
end

local DERIVED_KEYS = {
	"_grug_strength", "_grug_dexterity", "_grug_intelligence",
	"_grug_max_hp_percent", "_grug_max_mana_percent", "_grug_crit_percent",
	"_grug_dodge_percent", "_grug_armor_rating",
	"_grug_attack_speed_percent",
}

local STAT_META = {
	str = "_grug_strength",
	dex = "_grug_dexterity",
	int = "_grug_intelligence",
	max_hp_percent = "_grug_max_hp_percent",
	max_mana_percent = "_grug_max_mana_percent",
	crit_percent = "_grug_crit_percent",
	dodge_percent = "_grug_dodge_percent",
	armor_rating = "_grug_armor_rating",
	attack_speed_percent = "_grug_attack_speed_percent",
}

local roll_serial = 0

local function clamp(value, minimum, maximum)
	return math.max(minimum, math.min(maximum, value))
end

local function first_line(text)
	return (tostring(text or ""):gsub("\n.*", ""))
end

local function copy_table(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for key, child in pairs(value) do out[key] = copy_table(child) end
	return out
end

local function string_hash(text)
	local value = 5381
	for index = 1, #text do
		value = (value * 33 + text:byte(index)) % 2147483647
	end
	return value
end

local function automatic_seed(salt)
	roll_serial = (roll_serial + 1) % 1000000
	local clock = type(core.get_us_time) == "function" and core.get_us_time()
		or ((type(core.get_gametime) == "function" and core.get_gametime() or 0)
			* 1000000)
	return (math.floor(clock % 2147483647) + string_hash(salt or "")
		+ roll_serial * 7919) % 2147483647
end

local function rng_for(seed, salt)
	seed = tonumber(seed)
	if not seed then seed = automatic_seed(salt) end
	seed = math.floor(math.abs(seed)) % 2147483647
	return PcgRandom(seed), seed
end

local function random_fraction(rng)
	return rng:next(0, 1000000) / 1000000
end

local function random_chance(rng, percent)
	if percent <= 0 then return false end
	if percent >= 100 then return true end
	return rng:next(1, 10000) <= percent * 100
end

local function effective_ilvl(stack, supplied)
	if tonumber(supplied) then return clamp(math.floor(tonumber(supplied)), 1, 75) end
	local meta = stack:get_meta()
	local value = meta:get_int("grug_ilvl")
	if value > 0 then return clamp(value, 1, 75) end
	local def = stack:get_definition() or {}
	value = tonumber(def._grug_ilvl)
	return value and clamp(math.floor(value), 1, 75) or nil
end

-- Every equipment family carries the requirement min(ilvl, 60), the item
-- level from level 1 (grug_gear.required_level, round45-plan.md §4.1).
-- Callers pass equipment stacks only (family_for is not "tool").
local function write_item_level_meta(stack, meta, ilvl)
	meta:set_int("grug_ilvl", ilvl)
	meta:set_int("grug_req_level", grug_gear.required_level(ilvl))
end

-- A stack's equip requirement: its own, else its definition's; nil for none.
local function required_level(stack)
	local value = stack:get_meta():get_int("grug_req_level")
	if value > 0 then return value end
	return tonumber((stack:get_definition() or {})._grug_req_level)
end

function grug_items.effective_ilvl(stack)
	if not stack or stack:is_empty() then return nil end
	return effective_ilvl(stack)
end

local function family_for(stack)
	local def = stack:get_definition() or {}
	if ((def.groups or {}).grug_gathering_tool or 0) > 0 then return "tool" end
	if type(def._grug_quality_family) == "string" then
		return def._grug_quality_family
	end
	local groups = def.groups or {}
	if (groups.grug_equip_trinket or 0) > 0 then return "trinket" end
	if (groups.grug_equip_weapon or 0) > 0 then
		if (groups.grug_bow or 0) > 0 then return "bow" end
		if (groups.staff or 0) > 0 or (groups.wand or 0) > 0 or
				(groups.grug_caster_weapon or 0) > 0 then
			return "caster_weapon"
		end
		return grug_gear.weapon_family(stack)
	end
	local rank = tonumber(groups.grug_armor_class)
	if rank == 3 then return "metal_armor" end
	if rank == 2 then return "leather_armor" end
	if rank == 1 then return "cloth_armor" end
	if (groups.grug_shield or 0) > 0 then return "shield" end
	if (groups.grug_spellbook or 0) > 0 then return "spellbook" end
	if (groups.pickaxe or 0) > 0 or (groups.shovel or 0) > 0 or
			(groups.axe or 0) > 0 or (groups.hoe or 0) > 0 then
		return "tool"
	end
	return nil
end

function grug_items.family_for(stack)
	if not stack or stack:is_empty() then return nil end
	return family_for(stack)
end

-- One found enchant (a drop, a boss reward, a vendor's rolled item): the
-- item's tier, so it is worth exactly the rule at its item level.
local function found_affix(channel, stat, ilvl)
	return {channel = channel, stat = stat, tier = grug_items.enchant_tier(ilvl)}
end

local function read_affixes(meta)
	local text = meta:get_string("grug_ench")
	if text == "" then return {} end
	local value = core.deserialize(text)
	if type(value) ~= "table" then return {} end
	local out, seen, channels = {}, {}, {}
	for index = 1, math.min(2, #value) do
		local slot = value[index]
		if type(slot) == "table" and AFFIX[slot.stat] and
				type(slot.value) == "number" and not seen[slot.stat] and
				type(slot.tier) == "number" and slot.tier % 1 == 0 and
				slot.tier >= 1 and slot.tier <= 7 and
				(slot.channel == "prefix" or slot.channel == "suffix") and
				not channels[slot.channel] then
			seen[slot.stat] = true
			channels[slot.channel] = true
			out[#out + 1] = {channel = slot.channel, stat = slot.stat,
				value = slot.value, tier = slot.tier}
		end
	end
	return out
end

function grug_items.get_affixes(stack)
	if not stack or stack:is_empty() then return {} end
	return read_affixes(stack:get_meta())
end

local function write_derived(meta, affixes)
	for index = 1, #DERIVED_KEYS do meta:set_string(DERIVED_KEYS[index], "") end
	local totals = {}
	for index = 1, #affixes do
		local slot = affixes[index]
		totals[slot.stat] = (totals[slot.stat] or 0) + slot.value
	end
	for stat, value in pairs(totals) do
		meta:set_string(STAT_META[stat], tostring(value))
	end
	return totals
end

local function format_number(value, decimals)
	if decimals == 1 then return string.format("%.1f", value) end
	return tostring(math.floor(value + 0.5))
end

-- An enchant value as the tooltip shows it (whole attributes, one decimal
-- for the percentages, armor as its rating x10).
function grug_items.format_enchant_value(stat, value)
	if AFFIX[stat].rating then return grug_gear.format_armor(value) end
	return format_number(value, AFFIX[stat].decimals)
end

local function suffix_tail(word)
	return word:gsub("^of the ", "")
end

local function generated_name(base_name, affixes)
	local prefixes, suffixes = {}, {}
	for index = 1, #affixes do
		local definition = AFFIX[affixes[index].stat]
		if affixes[index].channel == "prefix" then
			prefixes[#prefixes + 1] = definition.prefix
		else
			suffixes[#suffixes + 1] = definition.suffix
		end
	end
	local name = (#prefixes > 0 and table.concat(prefixes, " ") .. " " or "")
		.. base_name
	if #suffixes == 1 then
		name = name .. " " .. suffixes[1]
	elseif #suffixes == 2 then
		name = name .. " of " .. suffix_tail(suffixes[1]) .. " and " ..
			suffix_tail(suffixes[2])
	end
	return name
end

-- Leather tier 4 is "Hardened" since Round 54 under its old item ids
-- (grug_gear.MATERIALS); a stack stored with the old base name takes the new
-- one at its next rebuild (every gear stack a player carries is rebuilt on
-- the next equipment or level change, grug_gear's tooltip refresh).
local RENAMED_BASE = {pattern = "_leather_scaled$", old = "Scaled ", new = "Hardened "}

local function ensure_base_name(stack)
	local meta = stack:get_meta()
	local name = meta:get_string("grug_base_name")
	if name:sub(1, #RENAMED_BASE.old) == RENAMED_BASE.old and
			stack:get_name():find(RENAMED_BASE.pattern) then
		name = RENAMED_BASE.new .. name:sub(#RENAMED_BASE.old + 1)
		meta:set_string("grug_base_name", name)
	end
	if name ~= "" then return name end
	local def = stack:get_definition() or {}
	name = first_line(def.description)
	if name == "" then name = stack:get_name() end
	meta:set_string("grug_base_name", name)
	return name
end

local function base_lines(stack, ilvl)
	if grug_gear and type(grug_gear.describe_stack_base) == "function" then
		return grug_gear.describe_stack_base(stack, ilvl)
	end
	local def = stack:get_definition() or {}
	local lines = {}
	for line in tostring(def.description or ""):gmatch("[^\n]+") do
		lines[#lines + 1] = line
	end
	table.remove(lines, 1)
	return lines
end

-- An enchant's value, stat and tier ("+5 Strength (T2)"); `extra` goes
-- inside the brackets.
local function affix_value_text(slot, extra)
	local definition = AFFIX[slot.stat]
	return "+" .. grug_items.format_enchant_value(slot.stat, slot.value) ..
		(definition.percent and "% " or " ") .. definition.label .. " (T" .. slot.tier ..
		(extra and extra ~= "" and "; " .. extra or "") .. ")"
end

-- One enchant's tooltip line, named by its channel (Round 56 ruling 12):
-- "Prefix: +5 Strength (T2)"; a max HP or Mana enchant adds its amount at
-- the player's level inside the brackets.
local CHANNEL_WORD = {prefix = "Prefix", suffix = "Suffix"}

local function affix_line(slot, player)
	local extra = ""
	if player and (slot.stat == "max_hp_percent" or
			slot.stat == "max_mana_percent") and grug_classes and
			type(grug_classes.pool_percent_amount) == "function" then
		local pool = slot.stat == "max_hp_percent" and "hp" or "mana"
		extra = grug_classes.pool_percent_amount(player, pool, slot.value) ..
			" at your level"
	end
	return CHANNEL_WORD[slot.channel] .. ": " .. affix_value_text(slot, extra)
end

-- The enchant lines of a stack in their fixed order, the prefix first,
-- whatever order they were stored in.
local function affix_lines(affixes, player)
	local out = {}
	for _, channel in ipairs({"prefix", "suffix"}) do
		for index = 1, #affixes do
			if affixes[index].channel == channel then
				out[#out + 1] = affix_line(affixes[index], player)
			end
		end
	end
	return out
end

-- The enchant colours (round31-plan.md §2.2): the per-stack inventory image
-- of an item with affixes carries the prefix and suffix colour layers
-- (grug_gear.enchant_image); without affixes the key stays empty, so a plain
-- stack has no image meta at all. The engine draws the wielded item from the
-- same image, and so do the visible weapon entity (grug_visuals) and the
-- ability items (grug_abilities). A broken stack is cracked over this image by
-- grug_repair.refresh_appearance, which regenerate_description runs next.
-- Returns true when the key changed.
local function refresh_enchant_image(stack, affixes)
	local def = stack:get_definition()
	if not grug_gear.has_enchant_masks(def) then return false end
	local prefix, suffix
	for index = 1, #affixes do
		if affixes[index].channel == "prefix" then
			prefix = affixes[index].stat
		else
			suffix = affixes[index].stat
		end
	end
	local desired = ""
	if prefix or suffix then
		desired = grug_gear.enchant_image(def.inventory_image, prefix, suffix)
	end
	local meta = stack:get_meta()
	local current = meta:get_string("inventory_image")
	if current == desired then return false end
	-- A broken stack shows grug_repair's cracked rendering and keeps the
	-- uncracked image as its saved base: unchanged when that base is ours.
	local drawn = meta:get_string("_grug_broken_drawn_inventory_image")
	if drawn ~= "" and current == drawn and
			meta:get_string("_grug_broken_base_inventory_image") == desired then
		return false
	end
	meta:set_string("inventory_image", desired)
	return true
end

grug_items.refresh_enchant_image = refresh_enchant_image

-- The colour legend of the enchanting stations (round31-plan.md §2.2.2):
-- formspec elements for a 4.2 x 1.3 area at (x, y), the nine stats in three
-- rows with their swatches. Short words: the area ends before the station's
-- repair button.
local LEGEND_WORD = {str = "Str", dex = "Dex", int = "Int", max_hp_percent = "HP",
	max_mana_percent = "Mana", crit_percent = "Crit", attack_speed_percent = "Speed",
	dodge_percent = "Dodge", armor_rating = "Armor"}

function grug_items.enchant_legend_formspec(x, y)
	local out = {("label[%.2f,%.2f;%s]"):format(x, y,
		core.formspec_escape("Prefix / suffix colours"))}
	for index, stat in ipairs(grug_gear.ENCHANT_ORDER) do
		local column, row = (index - 1) % 3, math.floor((index - 1) / 3)
		local cx, cy = x + column * 1.35, y + 0.3 + row * 0.36
		out[#out + 1] = ("box[%.2f,%.2f;0.24,0.24;%s]"):format(cx, cy,
			grug_gear.ENCHANT_COLORS[stat])
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(cx + 0.32, cy + 0.12,
			LEGEND_WORD[stat])
	end
	return table.concat(out)
end

function grug_items.regenerate_description(stack, player)
	if not stack or stack:is_empty() then return false end
	local family = family_for(stack)
	if not family then return false end
	local meta = stack:get_meta()
	local affixes = read_affixes(meta)
	local image_changed = refresh_enchant_image(stack, affixes)
	local ilvl = effective_ilvl(stack)
	local base_name = ensure_base_name(stack)
	local display_name = generated_name(base_name, affixes)
	local quality = meta:get_int("grug_quality")
	if quality < 1 or quality > 4 then
		quality = tonumber((stack:get_definition() or {})._grug_quality) or 1
		quality = clamp(math.floor(quality), 1, 4)
		meta:set_int("grug_quality", quality)
	end
	local lines = {core.colorize(QUALITY[quality].color, display_name)}
	local inherited = base_lines(stack, ilvl)
	for index = 1, #inherited do lines[#lines + 1] = inherited[index] end
	for _, line in ipairs(affix_lines(affixes, player)) do lines[#lines + 1] = line end
	if meta:get_int("grug_crowned") == 1 then lines[#lines + 1] = "Crowned" end
	lines[#lines + 1] = grug_gear.usable_by(stack)
	local requirement = family ~= "tool" and
		grug_gear.requirement_line(required_level(stack))
	if requirement then lines[#lines + 1] = requirement end
	local repair = rawget(_G, "grug_repair")
	if repair then
		local durability = repair.durability_line(stack)
		if durability then lines[#lines + 1] = durability end
		repair.refresh_appearance(stack)
	end
	write_derived(meta, affixes)
	local desired = table.concat(lines, "\n")
	if meta:get_string("description") == desired then return image_changed end
	meta:set_string("description", desired)
	return true
end

local function apply_capabilities(stack, totals)
	local def = stack:get_definition() or {}
	local base = def.tool_capabilities
	if type(base) ~= "table" then return end
	local caps = copy_table(base)
	local _, described = grug_gear.describe_stack_base(stack,
		effective_ilvl(stack))
	local damage = described and described.damage or
		(caps.damage_groups and caps.damage_groups.fleshy)
	if type(damage) == "number" and damage > 0 and caps.damage_groups then
		caps.damage_groups.fleshy = damage
	end
	local speed = totals.attack_speed_percent or 0
	if speed > 0 and type(caps.full_punch_interval) == "number" then
		caps.full_punch_interval = caps.full_punch_interval / (1 + speed / 100)
	end
	local meta = stack:get_meta()
	if stack:get_wear() >= 65535 then
		-- Enchanting never repairs an item. Keep the new usable capabilities
		-- for the existing repair service while the concrete stack stays broken.
		meta:set_string("_grug_repair_caps", core.serialize(caps))
		meta:set_tool_capabilities({full_punch_interval = 1.4,
			damage_groups = {fleshy = 0}, groupcaps = {}, punch_attack_uses = 0})
	else
		meta:set_tool_capabilities(caps)
	end
end

-- Rewrites a stack's tool capabilities from its item level and enchants, as
-- a craft or an enchant writes them (a broken stack keeps them for the
-- repair). The online part of the migration step 0.45.0 calls it for a
-- weapon whose damage no longer matches its item level: an unmodified
-- first-tier weapon read its damage from the definition, which the item
-- level ladder lowered (grug_core/migrations.lua).
function grug_items.refresh_capabilities(stack)
	if not stack or stack:is_empty() then return end
	local totals = {}
	for _, slot in ipairs(read_affixes(stack:get_meta())) do
		totals[slot.stat] = (totals[slot.stat] or 0) + slot.value
	end
	apply_capabilities(stack, totals)
end

local function choose_unique(pool, count, rng)
	local choices = {}
	for index = 1, #pool do choices[index] = pool[index] end
	for index = #choices, 2, -1 do
		local other = rng:next(1, index)
		choices[index], choices[other] = choices[other], choices[index]
	end
	local out = {}
	for index = 1, math.min(count, #choices) do out[index] = choices[index] end
	return out
end

-- Every write of a stack's enchants comes here: each value is the rule at
-- the stack's item level and the enchant's tier (item_tiers.md §1.1). Values
-- are derived on write, not on read: only this mod writes an item level or
-- an enchant tier (rolls, enchants, upgrades, the crown), while tooltips and
-- the equipment totals read far more often. Quality is the enchant count
-- plus one (Common 1, Uncommon 2, Rare 3).
local function store_affixes(stack, affixes, player)
	local meta = stack:get_meta()
	local ilvl = effective_ilvl(stack) or 1
	for index = 1, #affixes do
		local affix = affixes[index]
		affix.value = grug_items.enchant_value(affix.stat, ilvl, affix.tier)
	end
	meta:set_string("grug_ench", #affixes > 0 and core.serialize(affixes) or "")
	meta:set_int("grug_quality", #affixes + 1)
	apply_capabilities(stack, write_derived(meta, affixes))
	grug_items.regenerate_description(stack, player)
end

-- A found item at item level `ilvl` with `count` (0, 1 or 2) random enchants
-- of the item level's tier; without a count, the stack's preset quality
-- decides it. Zero makes a plain Common at that item level. A trinket's
-- prefix and suffix draw from their own pools, so its single enchant takes
-- either channel at even odds.
function grug_items.roll_enchants(stack, ilvl, count, seed)
	if not stack or stack:is_empty() then return false, "empty item" end
	local family = family_for(stack)
	if not family or (family ~= "trinket" and not POOLS[family]) then
		return false, "item has no enchant pool"
	end
	ilvl = effective_ilvl(stack, ilvl)
	if not ilvl then return false, "item has no item level" end
	local meta = stack:get_meta()
	local rng, used_seed = rng_for(seed, stack:get_name())
	local wanted = count == nil and meta:get_int("grug_quality") - 1 or count
	wanted = clamp(math.floor(tonumber(wanted) or 0), 0, 2)
	local affixes = {}
	if family == "trinket" then
		local channels = wanted == 2 and {"prefix", "suffix"} or
			(wanted == 1 and {rng:next(1, 2) == 1 and "prefix" or "suffix"} or {})
		for index, channel in ipairs(channels) do
			local pool = POOLS["trinket_" .. channel]
			affixes[index] = found_affix(channel, pool[rng:next(1, #pool)], ilvl)
		end
	else
		local stats = choose_unique(POOLS[family], wanted, rng)
		for index = 1, #stats do
			affixes[index] = found_affix(index == 1 and "prefix" or "suffix",
				stats[index], ilvl)
		end
	end
	write_item_level_meta(stack, meta, ilvl)
	meta:set_int("grug_roll_seed", used_seed)
	store_affixes(stack, affixes)
	return true, used_seed
end

local function material_tier(stack)
	return tonumber((stack:get_definition() or {})._grug_bracket)
end

local function enchant_name(affix)
	return "T" .. affix.tier .. " " .. AFFIX[affix.stat].label
end

-- Round 45 (lane EU): an operation works on the one item the player placed
-- in the Crafting tab's target slot (grug_jobs/operation_jobs.lua); its
-- materials are the job's ingredients, so a plan judges only the item.

-- Why `recipe`, an enchant, cannot go onto `stack`, or nil when it can (the
-- Crafting tab lists only these): the recipe's family, an item tier of at
-- least the enchant's, a stat in one channel only, and a change.
local function enchant_refusal(recipe, stack)
	if not stack or stack:is_empty() then return "Place an item to enchant." end
	if stack:get_count() ~= 1 then return "Place exactly one item." end
	if family_for(stack) ~= recipe.family then
		return "This enchantment is for another kind of item."
	end
	local tier = material_tier(stack)
	if not tier or tier < recipe.tier then
		return "The item tier must be at least the enchantment tier."
	end
	local current = read_affixes(stack:get_meta())
	for index = 1, #current do
		local affix = current[index]
		if affix.stat == recipe.enchant_stat then
			if affix.channel ~= recipe.enchant_channel then
				return "The other channel already uses this stat."
			end
			if affix.tier == recipe.tier then
				return "This enchantment would not change the item."
			end
		end
	end
	return nil
end
grug_items.enchant_refusal = enchant_refusal

-- An enchant writes the recipe's tier into its channel. Overwriting stays
-- allowed: `replaces` names the enchant the channel holds now, without the
-- amount at the player's level ("Replaces prefix: +5 Strength (T2)", Round
-- 56 ruling 12; two lines at most in the enchant box); `warning` names a replaced enchant of a higher tier (a crowned or
-- boss item's T7, a better found one), whose cap the new one never reaches.
local function enchant_plan(recipe, stack, player)
	local reason = enchant_refusal(recipe, stack)
	if reason then return nil, reason end
	local source = ItemStack(stack)
	local current = read_affixes(source:get_meta())
	local channels = {}
	for index = 1, #current do channels[current[index].channel] = current[index] end
	local replaced = channels[recipe.enchant_channel]
	local replaces = replaced and "Replaces " .. replaced.channel .. ": " ..
		affix_value_text(replaced)
	local added = {channel = recipe.enchant_channel, stat = recipe.enchant_stat,
		tier = recipe.tier}
	channels[recipe.enchant_channel] = added
	local affixes = {}
	for _, channel in ipairs({"prefix", "suffix"}) do
		if channels[channel] then affixes[#affixes + 1] = channels[channel] end
	end
	store_affixes(source, affixes, player)
	local warning
	if replaced and replaced.tier > recipe.tier then
		warning = "Replaces " .. enchant_name(replaced) .. " with " ..
			enchant_name(added) .. "."
	end
	return {output = source, recipe = recipe, replaces = replaces, warning = warning}
end

-- An item's upgrade span (item_tiers.md §3.1): its item level, its cap
-- 10 x its material tier, and that tier; nil and the reason for an item
-- without either (tools, wood and stone gear). A crowned item, a boss drop
-- above 60 or an item pinned above its tier's top has an item level at or
-- above the cap: it takes no level.
function grug_items.upgrade_span(stack)
	if not stack or stack:is_empty() then return nil, "Place an item to upgrade." end
	local family = family_for(stack)
	local tier = material_tier(stack)
	local ilvl = effective_ilvl(stack)
	if not family or family == "tool" or not tier or not ilvl then
		return nil, "This item cannot be upgraded."
	end
	return ilvl, 10 * tier, tier
end

-- A profession upgrade (item_tiers.md §3.1, spec §2.26): `levels` more item
-- levels on an item of the recipe's families and material tier, never past
-- the cap; its enchants keep stat, channel and tier and follow the new item
-- level, and the requirement follows the item level.
local function upgrade_plan(recipe, stack, player, levels)
	local ilvl, cap, tier = grug_items.upgrade_span(stack)
	if not ilvl then return nil, cap end
	if stack:get_count() ~= 1 then return nil, "Place exactly one item." end
	if not recipe.family_set[family_for(stack)] then
		return nil, "This upgrade is for another kind of item."
	end
	if tier ~= recipe.tier then
		return nil, "This upgrade takes tier " .. recipe.tier .. " items."
	end
	if ilvl >= cap then return nil, "Already at the cap (item level " .. cap .. ")." end
	levels = tonumber(levels)
	if not levels or levels < 1 or levels % 1 ~= 0 then
		return nil, "Enter a number of levels of 1 or more."
	end
	if ilvl + levels > cap then
		return nil, "At most +" .. (cap - ilvl) .. " levels: the cap is item level " ..
			cap .. "."
	end
	local source = ItemStack(stack)
	local meta = source:get_meta()
	write_item_level_meta(source, meta, ilvl + levels)
	store_affixes(source, read_affixes(meta), player)
	return {output = source, recipe = recipe, levels = levels, ilvl = ilvl + levels}
end

-- The result of an operation on `stack` (`levels` for an upgrade), without
-- the profession gate (a job's end: a profession unlearned meanwhile still
-- finishes its job). Works on a copy. A plan is {output, recipe, replaces?,
-- warning?, levels?, ilvl?}, or nil and the refusal.
function grug_items.operation_result(recipe, stack, player, levels)
	if type(recipe) ~= "table" or grug_jobs.station_operation(recipe.id) ~= recipe then
		return nil, "Select a registered operation."
	end
	if recipe.operation == "upgrade" then return upgrade_plan(recipe, stack, player, levels) end
	return enchant_plan(recipe, stack, player)
end

-- The same behind the profession gate: the preview and the job's start.
function grug_items.operation_plan(recipe, stack, player, levels)
	if type(recipe) ~= "table" or grug_jobs.station_operation(recipe.id) ~= recipe then
		return nil, "Select a registered operation."
	end
	local allowed, reason = grug_jobs.can_craft_recipe(player, recipe)
	if not allowed then return nil, reason end
	return grug_items.operation_result(recipe, stack, player, levels)
end

-- The crown (round33-plan.md §2.5, round70-plan.md §2.10, round84-plan.md
-- ruling 1 and default 19, item_tiers.md §4): one Fallen Crown lifts one item
-- to its material tier's top + 10, CROWN_CAP at most (never lower than it is),
-- and every enchant below T7 one tier; empty channels stay empty. It may be
-- applied again and again, but only while it raises a number: the item level
-- or an enchant's value. A value is capped by the item level (L = min(item
-- level, 10 x tier, 70)), so a tier alone is no gain and is refused. The chain
-- ends: the level reaches its target at the first crown, and every later one
-- must lift an enchant tier, which stops at T7 (six crowns at most).
-- `grug_crowned` marks an item crowned at least once (the "Crowned" line).
-- Returns the crowned copy and the preview text, or nil and the refusal. The
-- crown NPC (grug_traders) takes the crown and the fee.
grug_items.CROWN_CAP = 70

local function crown_value_text(stat, value)
	return "+" .. grug_items.format_enchant_value(stat, value) ..
		(AFFIX[stat].percent and "%" or "")
end

local function crown_plan(stack)
	if not stack or stack:is_empty() then return nil, "Hand over the item to crown." end
	local family = family_for(stack)
	if not family or family == "tool" then return nil, "Only equipment can be crowned." end
	if stack:get_count() ~= 1 then return nil, "Hand over exactly one item." end
	local tier = material_tier(stack)
	local ilvl = effective_ilvl(stack)
	if not tier or not ilvl then return nil, "This item has no tier." end
	local target = math.max(ilvl, math.min(10 * tier + 10, grug_items.CROWN_CAP))
	local affixes = read_affixes(stack:get_meta())
	local lines, rises, below_t7 = {}, target > ilvl, false
	if rises then lines[1] = "Item level " .. ilvl .. " becomes " .. target .. "." end
	local filled = {}
	for index = 1, #affixes do
		local affix = affixes[index]
		filled[affix.channel] = true
		local next_tier = math.min(affix.tier + 1, 7)
		below_t7 = below_t7 or affix.tier < 7
		local before = grug_items.enchant_value(affix.stat, ilvl, affix.tier)
		local after = grug_items.enchant_value(affix.stat, target, next_tier)
		local name = enchant_name(affix) .. " " .. crown_value_text(affix.stat, before)
		if after > before then
			rises = true
			lines[#lines + 1] = name .. " becomes " ..
				(next_tier > affix.tier and "T" .. next_tier .. " " or "") ..
				crown_value_text(affix.stat, after) .. "."
		elseif next_tier > affix.tier then
			lines[#lines + 1] = name .. " becomes T" .. next_tier .. ", still " ..
				crown_value_text(affix.stat, after) .. " at item level " .. target .. "."
		end
		affix.tier = next_tier
	end
	if not rises then
		local enchants = #affixes == 0 and "it has no enchants" or
			(not below_t7 and (#affixes == 1 and "its enchant is T7" or "its enchants are T7")) or
			"no enchant would gain value at that level"
		return nil, "The crown would raise nothing: the item stays at item level " ..
			ilvl .. ", and " .. enchants .. "."
	end
	if not filled.prefix and not filled.suffix then
		lines[#lines + 1] = "Both channels stay empty."
	elseif not filled.prefix or not filled.suffix then
		lines[#lines + 1] = "The empty " .. (filled.prefix and "suffix" or "prefix") ..
			" stays empty."
	end
	local out = ItemStack(stack)
	local out_meta = out:get_meta()
	out_meta:set_int("grug_crowned", 1)
	write_item_level_meta(out, out_meta, target)
	store_affixes(out, affixes)
	return out, table.concat(lines, " ")
end

-- The preview text of crowning `stack`, or nil and the refusal reason.
function grug_items.crown_preview(stack)
	local out, text = crown_plan(stack)
	if not out then return nil, text end
	return text
end

-- Applies a Fallen Crown to a copy of `stack`: the crowned ItemStack and the
-- preview text, or nil and the refusal reason. The caller swaps the stack.
function grug_items.crown_item(stack, player)
	local out, text = crown_plan(stack)
	if out and player then grug_items.regenerate_description(out, player) end
	return out, text
end

function grug_items.mastery_band(player)
	local level = grug_xp.get_level(player)
	if level >= 46 then return 4 end
	if level >= 31 then return 3 end
	if level >= 16 then return 2 end
	return 1
end

-- Every crafted equipment base is deterministic Common gear with empty
-- channels. Authored identity specials are retained by description generation.
function grug_items.crafted_output(stack, player)
	if not stack or stack:is_empty() or not family_for(stack) then return false end
	local meta = stack:get_meta()
	ensure_base_name(stack)
	meta:set_int("grug_quality", 1)
	meta:set_string("grug_ench", "")
	local ilvl = effective_ilvl(stack)
	if ilvl and family_for(stack) ~= "tool" then write_item_level_meta(stack, meta, ilvl) end
	local totals = write_derived(meta, {})
	apply_capabilities(stack, totals)
	grug_items.regenerate_description(stack, player)
	if grug_gear and type(grug_gear.initialize_weapon_tooltip) == "function" then
		grug_gear.initialize_weapon_tooltip(stack, player)
	end
	return true
end

-- Author-fixed enchants (Round 57, quests.md "Choice rewards"): whether
-- `affixes`, a list of {channel = "prefix" | "suffix", stat = <a stat of
-- grug_items.AFFIXES>}, may sit on item `item` (a name, an item string or
-- a stack): equipment with an enchant pool (no tool), at most one enchant
-- per channel, distinct stats, each stat in the family's pool for its
-- channel (a trinket's per channel). Returns true, or false and the reason.
function grug_items.check_affixes(item, affixes)
	local stack = ItemStack(item)
	if stack:is_empty() or not core.registered_items[stack:get_name()] then
		return false, "unknown item " .. tostring(stack:get_name())
	end
	if type(affixes) ~= "table" or #affixes > 2 then return false, "at most two enchants" end
	if #affixes == 0 then return true end
	local family = family_for(stack)
	if not family or family == "tool" or (family ~= "trinket" and not POOLS[family]) then
		return false, stack:get_name() .. " takes no enchants"
	end
	local channels, stats = {}, {}
	for _, affix in ipairs(affixes) do
		if type(affix) ~= "table" or (affix.channel ~= "prefix" and affix.channel ~= "suffix") then
			return false, "an enchant names its channel, prefix or suffix"
		end
		if channels[affix.channel] then return false, "two enchants in the " .. affix.channel end
		if not AFFIX[affix.stat] or stats[affix.stat] then
			return false, "unknown or repeated enchant stat " .. tostring(affix.stat)
		end
		local found = false
		for _, stat in ipairs(grug_items.enchant_pool(family, affix.channel) or {}) do
			if stat == affix.stat then found = true end
		end
		if not found then
			return false, ("%s is not in the %s pool of %s"):format(affix.stat, affix.channel, family)
		end
		channels[affix.channel], stats[affix.stat] = true, true
	end
	return true
end

-- An authored stack (Round 57: the quest rewards): item `item` (a name or
-- an item string with a count) at item level `ilvl` with the enchants
-- `affixes` ({channel, stat}, grug_items.check_affixes; never rolled), each
-- of the item level's tier (as a found enchant), through the one store
-- path, so the values, the quality (Common, Uncommon, Rare), the name and
-- the tooltip follow. Equipment only takes the item level (a tool or a
-- plain item ignores `ilvl` and must have no enchants). With `player` the
-- tooltip is the receiver's (the weapon line, HP and Mana amounts), as
-- grug_inventory.give initialises it. Returns the stack, or nil and the
-- reason.
function grug_items.make_stack(item, ilvl, affixes, player)
	affixes = affixes or {}
	local ok, reason = grug_items.check_affixes(item, affixes)
	if not ok then return nil, reason end
	local stack = ItemStack(item)
	local family = family_for(stack)
	if family and family ~= "tool" then
		local meta = stack:get_meta()
		ilvl = effective_ilvl(stack, ilvl)
		ensure_base_name(stack)
		if ilvl then write_item_level_meta(stack, meta, ilvl) end
		local stored = {}
		for index, affix in ipairs(affixes) do
			stored[index] = found_affix(affix.channel, affix.stat, ilvl or 1)
		end
		store_affixes(stack, stored, player)
	end
	if player and grug_gear and type(grug_gear.initialize_weapon_tooltip) == "function" then
		grug_gear.initialize_weapon_tooltip(stack, player)
	end
	return stack
end

-- The tooltip text of an item (Round 57; the shared helper of the quest
-- rewards and the recipe details, which draw items as buttons and images:
-- those show the definition's description, never a stack's meta).
-- Contract:
--   grug_items.tooltip_text(item, player) -> string
--   `item`   an ItemStack, an item string or an item name; never changed
--            (the helper works on a copy);
--   `player` optional: the reader, for the player-dependent lines (a
--            weapon's "Effective at level" line, the HP and Mana amounts of
--            those enchants), as an inventory stack shows them to that player;
-- returns the lines the engine shows as that stack's tooltip: the name as
-- the first line (an equipment name keeps its quality colour escape), then
-- the item level, the stats, the enchant lines (prefix first), "Crowned",
-- who may use it, the level requirement and the durability; a plain item
-- its description (translation escapes kept, the client resolves them);
-- an unknown item its name. Not formspec-escaped: the caller escapes it
-- (core.formspec_escape) for tooltip[] or a label.
function grug_items.tooltip_text(item, player)
	local stack = ItemStack(item)
	if stack:is_empty() then return "" end
	local name = stack:get_name()
	local def = core.registered_items[name]
	if not def then return name end
	if family_for(stack) then
		grug_items.regenerate_description(stack, player)
		if player and grug_gear and type(grug_gear.initialize_weapon_tooltip) == "function" then
			grug_gear.initialize_weapon_tooltip(stack, player)
		end
	end
	local text = stack:get_meta():get_string("description")
	if text == "" then text = def.description or name end
	return text
end

local function gear_stack(itemname, ilvl, quality, rng, seed)
	local stack = ItemStack(itemname)
	-- A child seed keeps each independently dropped stack reproducible without
	-- sharing mutable RNG state with its affix sequence.
	local child_seed = seed + rng:next(1, 1000000)
	grug_items.roll_enchants(stack, ilvl, quality - 1, child_seed)
	return stack
end

-- "king", "dragon", "general", "rift" or "nether" for a boss that rolls
-- BOSS_DROPS, else nil. The General leads a "general:" encounter; his
-- bodyguards share the id but are no leader, and a King's royal guards share
-- his. "nether" is the Tithe Altar's boss alone (grug_mobs nether_altar.lua
-- BOSS_ID): the Cradleback's "nether:<record>:<site>" settles with a credit
-- id and pays her own reward.
local function boss_kind(self)
	local id = self._grug_boss_id
	if type(id) ~= "string" then return nil end
	if id:match("^dragon:") then return "dragon" end
	if id:match("^rift:") then return "rift" end
	if id == "nether:yokehorn" then return "nether" end
	if not self._grug_royal_king then return nil end
	if id:match("^king:") then return "king" end
	if id:match("^general:") then return "general" end
	return nil
end

-- A zone leader (a leader sub-type, placed with `_grug_leader`) or a
-- Battlegrounds camp captain.
local function named_leader(self)
	if self._grug_leader then return true end
	local name = self.name or ""
	local subtype = type(grug_mobs.subtype) == "function" and grug_mobs.subtype(name)
	if type(subtype) == "table" and subtype.leader then return true end
	local garrison = grug_mobs.pvp_garrison
	return type(garrison) == "table" and garrison.pvp_kind(name) == "captain"
end

local function bag_for(level)
	for _, row in ipairs(grug_items.BAG_DROPS.sizes) do
		if not row.maximum or level <= row.maximum then return row.item end
	end
end

-- What one kill drops (round33-plan.md §2.1): at most one gear item by the
-- mob's tier at its level, two at a boss's fixed item level, and,
-- independently, a bag. `locked`: a boss kill inside the player's loot
-- lockout, which rolls BOSS_DROPS.locked's tier instead, or nothing. A list
-- of ItemStacks and the seed used.
function grug_items.roll_mob_gear(self, seed, locked)
	if not self or self._grug_no_quality_loot then return {} end
	local tier = self._grug_tier or "normal"
	local boss = boss_kind(self)
	if boss and locked then
		tier = grug_items.BOSS_DROPS.locked[boss]
		if not tier then return {} end
		boss = nil
	end
	local level = math.max(1, math.floor(tonumber(self._grug_level) or 1))
	-- An Expedition mob drops at its own level, above 60 too (Round 71).
	local ilvl = boss and grug_items.BOSS_DROPS.ilvl[boss] or
		(self._grug_expedition and level or math.min(level, 60))
	-- The pool of the item level's material tier; boss drops above 60 are T6.
	local items = grug_gear.drop_pool[grug_items.enchant_tier(math.min(ilvl, 60))]
	local rng, used_seed = rng_for(seed,
		(self.name or "mob") .. ":" .. (boss or tier) .. ":" .. ilvl)
	local out = {}
	local function add(quality)
		local itemname = items[rng:next(1, #items)]
		out[#out + 1] = gear_stack(itemname, ilvl, quality, rng,
			used_seed + #out * 104729)
	end
	if boss then
		local gold = grug_items.BOSS_DROPS.gold_of[boss] or grug_items.BOSS_DROPS.gold
		for _ = 1, grug_items.BOSS_DROPS.count do
			add(random_chance(rng, gold) and 3 or 2)
		end
	elseif tier ~= "critter" then
		local row = named_leader(self) and grug_items.DROP_CHANCES.elite or
			grug_items.DROP_CHANCES[tier] or grug_items.DROP_CHANCES.normal
		local roll = rng:next(1, 10000)
		if roll <= row.white * 100 then
			add(1)
		elseif roll <= (row.white + row.blue) * 100 then
			add(2)
		elseif roll <= (row.white + row.blue + row.gold) * 100 then
			add(3)
		end
	end
	if random_chance(rng, grug_items.BAG_DROPS.chance) then
		out[#out + 1] = ItemStack(bag_for(level))
	end
	return out, used_seed
end

-- One gear item of `quality` (1 white, 2 blue, 3 gold) at `ilvl`, from the pool a
-- kill at that level rolls from: an Expedition's chest (Round 71).
function grug_items.roll_gear_item(ilvl, quality, seed)
	local items = grug_gear.drop_pool[grug_items.enchant_tier(math.min(ilvl, 60))]
	local rng, used_seed = rng_for(seed, "gear:" .. ilvl)
	return gear_stack(items[rng:next(1, #items)], ilvl, quality, rng, used_seed)
end

-- The existing grug_mobs death hook is reached only after its shared
-- player-tag/enemy-kill predicate. It drops concrete ItemStacks so their meta
-- survives, including on bosses whose ordinary string-drop list is empty.
grug_mobs.register_kill_loot_hook(function(self, tagger_name)
	-- Encounters reward through their ledger, except a fortress General, who
	-- has none (Round 31): his gear drops here, on the same enemy-player kill
	-- that drops his war trophies. His bodyguards drop no gear, like royal
	-- guards.
	local general = type(self._grug_boss_id) == "string" and
		self._grug_boss_id:match("^general:") and self._grug_royal_king
	if (self._grug_boss_id or self._grug_royal_king) and not general then return end
	-- Encounter adds drop no gear and no bag (Round 34 ruling 7): a dragon's
	-- whelps and the raiders a King calls, like royal guards and bodyguards.
	if self._grug_boss_summon or self._grug_royal_summon then return end
	local rolled = grug_items.roll_mob_gear(self)
	local pos = self.object and self.object:get_pos()
	if not pos then return end
	for index = 1, #rolled do
		local object = core.add_item(pos, rolled[index])
		if object then
			local rng = rng_for(automatic_seed(tagger_name .. ":drop"), tagger_name)
			object:set_velocity({x = random_fraction(rng) - 0.5, y = 5,
				z = random_fraction(rng) - 0.5})
		end
	end
end)

grug_mobs.register_boss_reward_hook(function(self, id, player, locked)
	local rewards = grug_items.roll_mob_gear(self, nil, locked)
	for index = 1, #rewards do
		local stack = rewards[index]
		if grug_gear and
				type(grug_gear.initialize_weapon_tooltip) == "function" then
			-- This initializer first regenerates every quality description with
			-- the receiving player, then adds the effective-level line for
			-- weapons.  Do this before give_or_queue may serialize the stack.
			grug_gear.initialize_weapon_tooltip(stack, player)
		else
			grug_items.regenerate_description(stack, player)
		end
	end
	return rewards
end)

-- Affix aggregates that do not already have a native per-stack consumer.
-- Cache invalidation wraps the one equipment write seam before its deliberately
-- first grug_classes consumer runs, so max-pool clamping sees current rolls.
local aggregate_cache = {}
-- The same pass per slot (Round 88 STATS): the Character page's "where it
-- comes from" lines, so they sum to the totals combat reads.
local slot_cache = {}

local function equipment_totals(player)
	local name = player:get_player_name()
	local cached = aggregate_cache[name]
	if cached then return cached end
	local totals = {str = 0, dex = 0, int = 0, crit_percent = 0,
		dodge_percent = 0, armor_rating = 0, max_hp_percent = 0,
		max_mana_percent = 0}
	local slots = {}
	local inventory = player:get_inventory()
	for _, slot in ipairs(grug_inventory.equipment_slots) do
		local stack = inventory:get_stack(slot.list, 1)
		if stack and not stack:is_empty() and
				not grug_core.equipment_is_broken(stack) then
			local meta = stack:get_meta()
			local affixes = read_affixes(meta)
			local own = {}
			for index = 1, #affixes do
				local affix = affixes[index]
				totals[affix.stat] = (totals[affix.stat] or 0) + affix.value
				own[affix.stat] = (own[affix.stat] or 0) + affix.value
			end
			local def = stack:get_definition() or {}
			local hp = tonumber(def._grug_max_hp_percent) or 0
			local mana = tonumber(def._grug_max_mana_percent) or 0
			totals.max_hp_percent = totals.max_hp_percent + hp
			totals.max_mana_percent = totals.max_mana_percent + mana
			own.max_hp_percent = (own.max_hp_percent or 0) + hp
			own.max_mana_percent = (own.max_mana_percent or 0) + mana
			slots[#slots + 1] = {list = slot.list, name = stack:get_name(), stats = own}
		end
	end
	aggregate_cache[name] = totals
	slot_cache[name] = slots
	return totals
end

-- Per equipped, unbroken slot in slot order: {list, name (the item), stats
-- = {stat = value}}, the affixes plus the definition's pool percentages.
-- A copy; read on a Character page build, never per step.
function grug_items.get_equipment_slot_sources(player)
	equipment_totals(player)
	local result = {}
	for index, entry in ipairs(slot_cache[player:get_player_name()] or {}) do
		local stats = {}
		for key, value in pairs(entry.stats) do stats[key] = value end
		result[index] = {list = entry.list, name = entry.name, stats = stats}
	end
	return result
end

function grug_items.get_equipment_affix_totals(player)
	local source = equipment_totals(player)
	local result = {}
	for key, value in pairs(source) do result[key] = value end
	return result
end

-- Rating contribution outside base armor and affixes: the shield's full-set
-- base rating. Affixes remain separately
-- visible through get_equipment_affix_totals for the combat breakdown.
function grug_items.get_equipment_armor_rating_bonus(player)
	local shield = grug_inventory.get_equipped_offhand(player)
	local shield_rating = 0
	if shield and not grug_core.equipment_is_broken(shield) and
			core.get_item_group(shield:get_name(), "grug_shield") > 0 then
		local _, described = grug_gear.describe_stack_base(shield, effective_ilvl(shield))
		shield_rating = tonumber(described and described.armor) or 0
	end
	return shield_rating
end

local original_equipment_changed = grug_inventory.equipment_changed
grug_inventory.equipment_changed = function(player, listname, reason)
	-- Pure wear keeps the affix totals: they depend on the broken state only,
	-- and the breaking use is a full change (grug_inventory.equipment_changed).
	if player and player.get_player_name and
			not (reason == "durability_metadata" and listname) then
		aggregate_cache[player:get_player_name()] = nil
	end
	return original_equipment_changed(player, listname, reason)
end

grug_classes.get_equipment_pool_percent = function(player, pool)
	local totals = equipment_totals(player)
	if pool == "hp" then return totals.max_hp_percent or 0 end
	if pool == "mana" then
		return totals.max_mana_percent or 0
	end
	return 0
end

-- Dropped gear may carry an off-anchor ilvl above its registered material
-- item's catalog anchor. Preserve the shared gate for definition-only items,
-- but let the concrete stack requirement win when this mod wrote one.
local original_can_use_item_level = grug_core.can_use_item_level
grug_core.can_use_item_level = function(player, item)
	if type(item) ~= "string" and item and item.get_meta then
		local required = item:get_meta():get_int("grug_req_level")
		if required > 0 then
			local current = grug_core.get_player_level(player)
			return current >= required, required, current
		end
	end
	return original_can_use_item_level(player, item)
end

local original_attributes = grug_classes.get_attributes
grug_classes.get_attributes = function(player)
	local base = original_attributes(player)
	local totals = equipment_totals(player)
	base.str = base.str + (totals.str or 0)
	base.dex = base.dex + (totals.dex or 0)
	base.int = base.int + (totals.int or 0)
	return base
end

local original_crit_raw = grug_classes.get_crit_chance_raw
grug_classes.get_crit_chance_raw = function(player)
	return original_crit_raw(player) +
		(equipment_totals(player).crit_percent or 0) / 100
end

local original_dodge_raw = grug_classes.get_dodge_chance_raw
grug_classes.get_dodge_chance_raw = function(player)
	return original_dodge_raw(player) +
		(equipment_totals(player).dodge_percent or 0) / 100
end

local function raw_armor(player)
	local base = grug_inventory.get_equipped_armor(player)
	local affixes = grug_items.get_equipment_affix_totals(player)
	local equipment_bonus = grug_items.get_equipment_armor_rating_bonus(player)
	local talent = grug_classes.get_talent_bonus(player, "armor_percent_add")
	local status = grug_core.status_modifier_sum(player, "armor")
	local total = base + (affixes.armor_rating or 0) + equipment_bonus + talent + status
	-- The Dwarf's "Thick Skin" (world.md §7): +5% of a positive total, here
	-- so combat and the Character page read the same number.
	local mult = grug_core.get_race_perk(player, "armor_rating_mult")
	if mult and total > 0 then
		total = total * mult
	end
	return total, {base = total, result = total}
end

grug_core.get_armor_rating = raw_armor
grug_core.get_armor_rating_breakdown = function(player)
	local _, breakdown = raw_armor(player)
	return breakdown
end

core.register_on_leaveplayer(function(player)
	aggregate_cache[player:get_player_name()] = nil
	slot_cache[player:get_player_name()] = nil
end)

core.log("action", "[grug_quality] deterministic PcgRandom quality rolls enabled")
