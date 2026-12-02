-- The Nether's rock (Round 90 lane GEN, plan section 3.3): the brimstone the levels are
-- cut into, its stairs (every height change on a way of the Nether is a stair), and the
-- border rock of the border chunk. None of them is ground content (the engine's caves and
-- dungeons never carve them, cavegen.cpp and dungeongen.cpp test is_ground_content), none
-- can be dug by any tool (diggable = false, no dig groups) or blown up (on_blast), and
-- none drops anything. The generator writes them by name
-- (grug_mapgen/nether/raster.lua).
-- The material is the user's pick of Round 90 lane ROCK (the breccia; tools/r90_rock):
-- one sheet of 256 px runs over 16 x 16 nodes in world alignment (16 texels a node), so
-- a wall or a floor shows no per-node repetition and full nodes, stairs and slabs
-- carry the same surface without seams.
local function rock_tiles(kind)
	return {{name = "grug_nether_" .. kind .. "_breccia.png",
		align_style = "world", scale = 16}}
end

local function indestructible(def)
	def.is_ground_content = false
	def.diggable = false
	def.drop = ""
	def.on_blast = function() end
	def.groups = {not_in_creative_inventory = 1}
	def.sounds = default.node_sound_stone_defaults()
	return def
end

core.register_node("grug_nether:brimstone", indestructible({
	description = "Brimstone",
	tiles = rock_tiles("brimstone"),
}))

-- The stair shape of the vendored stairs mod: facedir 0 rises toward +z, 1 toward +x,
-- 2 toward -z, 3 toward -x (the generator's raster.lua RISE table).
core.register_node("grug_nether:brimstone_stair", indestructible({
	description = "Brimstone Stair",
	drawtype = "nodebox",
	paramtype = "light",
	paramtype2 = "facedir",
	node_box = {type = "fixed", fixed = {
		{-0.5, -0.5, -0.5, 0.5, 0, 0.5},
		{-0.5, 0, 0, 0.5, 0.5, 0.5},
	}},
	tiles = rock_tiles("brimstone"),
}))

-- The relief's corners and ridges (raster.lua shape_for): an outer stair (one high
-- quarter: (-x, +z) at facedir 0, turned clockwise by each facedir step) where a cell is
-- lower on two adjacent sides, a slab where it is lower on opposite sides.
core.register_node("grug_nether:brimstone_stair_outer", indestructible({
	description = "Brimstone Stair Corner",
	drawtype = "nodebox",
	paramtype = "light",
	paramtype2 = "facedir",
	node_box = {type = "fixed", fixed = {
		{-0.5, -0.5, -0.5, 0.5, 0, 0.5},
		{-0.5, 0, 0, 0, 0.5, 0.5},
	}},
	tiles = rock_tiles("brimstone"),
}))

core.register_node("grug_nether:brimstone_slab", indestructible({
	description = "Brimstone Slab",
	drawtype = "nodebox",
	paramtype = "light",
	node_box = {type = "fixed", fixed = {-0.5, -0.5, -0.5, 0.5, 0, 0.5}},
	tiles = rock_tiles("brimstone"),
}))

core.register_node("grug_nether:border_rock", indestructible({
	description = "Border Rock",
	tiles = rock_tiles("border_rock"),
}))
