-- The Nether's hazard nodes (Round 90 HAZARD, plan section 3.3; the hazard
-- prototype tools/r90_proto_hazard measured them). The generator writes them
-- by name (lane GEN); gas.lua and torch.lua beside this file hold the rest of
-- what hurts and lights down there.
--
-- Damage takes the game's own environment paths, so its amount, its death
-- line and the kill's owner are the standing ones (combat_stats.md
-- "Environmental damage"):
--   * Nether lava is in the `lava` group: a player's engine node-damage tick
--     becomes 20 % of the pool (combat.lua, grug_core.is_engine_lava_damage),
--     a mob's lava branch of mobs_redo 20 % of its pool (grug_mobs
--     env_damage.lua), mobs keep away from it (is_node_dangerous), items
--     dropped into it burn.
--   * Poison water is in `grug_pool_damage`: 5 % of a swimmer's pool a second
--     (Round 90 ruling 4; grug_core.node_pool_damage).
-- Neither tick names a player, so a kill an enemy prepared stays that enemy's
-- (grug_pvp credits every enemy who hit in the last 15 s).

-- Nether lava: not a liquid (plan 3.3). It never flows, so the engine moves
-- nothing and the lava guard is not involved; it stays where the generator
-- wrote it. It lights like lava (13) and moves like lava: the engine treats it
-- as a liquid for a body inside it (liquid_move_physics), as thick as lava
-- (move_resistance 7, lava's viscosity), so a player sinks into it slowly and
-- works out with jumps, and it is never walked on. The same view from inside.
local LAVA_TILE = {
	name = "default_lava_source_animated.png",
	backface_culling = false,
	animation = {type = "vertical_frames", aspect_w = 16, aspect_h = 16, length = 3.0},
}
core.register_node("grug_nether:lava", {
	description = "Nether Lava",
	-- glasslike: one cube a cell, the faces between two lava cells culled
	-- (the liquid drawtypes expect a liquid's flowing partner).
	drawtype = "glasslike",
	tiles = {LAVA_TILE},
	use_texture_alpha = "opaque",
	paramtype = "light",
	light_source = default.LIGHT_MAX - 1,
	walkable = false,
	pointable = false,
	diggable = false,
	buildable_to = false,
	floodable = false,
	is_ground_content = false,
	liquid_move_physics = true,
	move_resistance = 7,
	drowning = 1,
	-- Only switches the engine's tick on; combat.lua replaces the amount.
	-- At least poison water's 1, so a body in both burns as lava.
	damage_per_second = 4 * 2,
	post_effect_color = {a = 191, r = 255, g = 64, b = 0},
	drop = "",
	groups = {lava = 3, igniter = 1, not_in_creative_inventory = 1},
	on_blast = function() end,
})

-- Poison water: default water's fields under its own names, green. The
-- `water` group makes it boat water (boats.md section 3) and swim water; it
-- never flows (liquid_range 0) and is never renewed, picked up or built
-- into. A boat's rider sits above it and takes nothing; a swimmer loses 5 %
-- of the pool a second and drowns like in water.
local POISON = "grug_nether:poison_water_source"
local POISON_FLOWING = "grug_nether:poison_water_flowing"
local POISON_TINT = "^[colorize:#5fb32e:190"
local POISON_PERCENT = 5
grug_nether.POISON_PERCENT = POISON_PERCENT

local function poison_tile(name, length, culling)
	return {name = name .. POISON_TINT, backface_culling = culling,
		animation = {type = "vertical_frames", aspect_w = 16, aspect_h = 16, length = length}}
end

local function poison_def(fields)
	local def = {
		use_texture_alpha = "blend",
		paramtype = "light",
		walkable = false,
		pointable = false,
		diggable = false,
		buildable_to = false,
		is_ground_content = false,
		drop = "",
		drowning = 1,
		liquid_alternative_flowing = POISON_FLOWING,
		liquid_alternative_source = POISON,
		liquid_viscosity = 1,
		liquid_renewable = false,
		liquid_range = 0,
		damage_per_second = 1,
		post_effect_color = {a = 150, r = 40, g = 120, b = 20},
		groups = {water = 3, liquid = 3, grug_pool_damage = POISON_PERCENT,
			not_in_creative_inventory = 1},
	}
	for key, value in pairs(fields) do def[key] = value end
	return def
end

core.register_node(POISON, poison_def({
	description = "Poison Water",
	drawtype = "liquid",
	waving = 3,
	tiles = {
		poison_tile("default_water_source_animated.png", 2.0, false),
		poison_tile("default_water_source_animated.png", 2.0, true),
	},
	liquidtype = "source",
}))

core.register_node(POISON_FLOWING, poison_def({
	description = "Flowing Poison Water",
	drawtype = "flowingliquid",
	waving = 3,
	tiles = {"default_water.png" .. POISON_TINT},
	special_tiles = {
		poison_tile("default_water_flowing_animated.png", 0.5, false),
		poison_tile("default_water_flowing_animated.png", 0.5, true),
	},
	paramtype2 = "flowingliquid",
	liquidtype = "flowing",
}))

-- The death line names the poison (fire is lava's line already).
local POISON_LINES = {
	"%s swallowed the green water.",
	"%s swam where the water bites.",
}
grug_core.register_death_cause(POISON, "poison", POISON_LINES)
grug_core.register_death_cause(POISON_FLOWING, "poison", POISON_LINES)
