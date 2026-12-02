-- The Tithe Altar (Round 91 lane ALTAR; the boss design's sections 1.1 and 3): one node on
-- the far rim of the plateau in the altar's long hall, where a group pays the branded
-- coins that summon the boss, and later pays its debt. The generator writes it at the
-- layout's `altar.node` (grug_mapgen.nether.altar), turned by param2 =
-- core.dir_to_facedir(altar.axis) so its front, the coin slot (the -z face), looks along
-- the path toward the beach; nothing places it at runtime.
--
-- A low basalt block with a table top and two horns at the back (a node box within one
-- node), tiles drawn by tools/r91_altar/altar_tex.py. Like brimstone it is solid, never
-- dug, never blown up, drops nothing and is no ground content (rock.lua). It carries
-- LIGHT, which shows the place where the group pays; the plateau itself is lit by the
-- glowing rock the generator sets in its floor (Round 91 PLACES, the user's ruling: the
-- crown read 0 from the lake alone). Its table top is one jump over the rim: the arena
-- counts the cell over it as standing ground (nether_altar.lua).
--
-- What a right-click does (the offering, the state of the arena) is grug_mobs'
-- (nether_altar.lua), which sets on_rightclick once it loads.
local T = {}
grug_nether.tithe_altar = T

T.NODE = "grug_nether:tithe_altar"
-- About 8 beside it (a light source lights its neighbours one less, src/voxelalgorithms).
T.LIGHT = 9

local side, front, top = "grug_nether_tithe_altar_side.png", "grug_nether_tithe_altar_front.png",
	"grug_nether_tithe_altar_top.png"

core.register_node(T.NODE, {
	description = "Tithe Altar",
	drawtype = "nodebox",
	paramtype = "light",
	paramtype2 = "facedir",
	-- top, bottom, +x, -x, back (+z), front (-z)
	tiles = {top, side, side, side, side, front},
	node_box = {type = "fixed", fixed = {
		{-0.5, -0.5, -0.5, 0.5, -0.3, 0.5},     -- the plinth
		{-0.38, -0.3, -0.38, 0.38, 0.15, 0.38}, -- the body
		{-0.5, 0.15, -0.45, 0.5, 0.35, 0.45},   -- the table
		{-0.45, 0.35, 0.2, -0.28, 0.5, 0.38},   -- the horns, at the back
		{0.28, 0.35, 0.2, 0.45, 0.5, 0.38},
	}},
	selection_box = {type = "fixed", fixed = {-0.5, -0.5, -0.5, 0.5, 0.5, 0.5}},
	light_source = T.LIGHT,
	is_ground_content = false,
	diggable = false,
	drop = "",
	on_blast = function() end,
	groups = {not_in_creative_inventory = 1},
	sounds = default.node_sound_stone_defaults(),
})
