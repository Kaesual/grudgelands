-- The places of interest's nodes (Round 91 PLACES; round91-plan.md section 2.2, the POI
-- design r91/poi/design.md). The generator writes them by name (grug_mapgen nether/raster.lua
-- R.PLACE_KINDS names each and says how a walker and the light take it); the game logic is
-- places.lua. Like the rock (rock.lua) none is dug by any tool, blown up or dropped, none is
-- ground content, and none the generator writes is a light source (the band's light is the
-- generator's, R.light) but the Ember Waystone, whose light R.light spreads as the altar's.
-- Every one but the full nodes (the vent stone, the bone deck, the plinth) passes light. The
-- looks are the repository's own textures under modifiers, no outside art: the user's look
-- decides (round91-plan.md section 6, "PLACES' look"); the Bone Bridge's bone and the Fallen
-- Camp's pieces are the art lane's meshes and textures (Round 91 ART, CC0, accepted by the user
-- on 2026-12-01; tools/r91_art/HANDOVER.md, wired by Round 91 WIRE).
--
-- Facing (param2, facedir): a decor node's front is its -z face at facedir 0 (the layout's
-- FRONT_P2); the statues' meshes face +z at facedir 0 (MESH_P2, MODEL's handover).
local BRIM = "grug_nether_brimstone_breccia.png"

local function fixed(def)
	def.is_ground_content = false
	def.diggable = false
	def.drop = ""
	def.on_blast = function() end
	def.groups = def.groups or {}
	def.groups.not_in_creative_inventory = 1
	def.sounds = def.sounds or default.node_sound_stone_defaults()
	return def
end
-- a decor node: light passes, sunlight does not matter down there
local function decor(def)
	def.paramtype = "light"
	def.sunlight_propagates = true
	def.paramtype2 = def.paramtype2 or "facedir"
	return fixed(def)
end
local function box(...) return {type = "fixed", fixed = {...}} end

-- ---- floors -----------------------------------------------------------------------------
-- A Sulphur Geysers' vent: a flat stone of the floor (a full node one walks on, the design's
-- "no hole, so no new height change"), crusted yellow. (A Worm Nest's vents are its plain
-- floor since Round 91 VENT: the user's "normal blocks that do not stand out".)
core.register_node("grug_nether:vent_stone", fixed({
	description = "Vent Stone",
	tiles = {BRIM .. "^[colorize:#d8b838:150", BRIM, BRIM .. "^[colorize:#a08428:90"},
}))
-- The Bone Bridge's deck: old bone over its spans and islet (the art's 256 px sheet laid over
-- four nodes each way, aligned to the world).
core.register_node("grug_nether:bone_deck", fixed({
	description = "Bone Deck",
	tiles = {{name = "grug_nether_bone_deck.png", align_style = "world", scale = 4}},
}))
-- A statue's plinth: a full block of dark stone, the statue (or a perched Latchstone) in the
-- first air cell over it (MODEL's handover); a walker never steps up onto it.
core.register_node("grug_nether:plinth", fixed({
	description = "Plinth",
	tiles = {BRIM .. "^[colorize:#24140f:130"},
}))

-- ---- the Gargoyle Cathedral --------------------------------------------------------------
-- MODEL's static meshes with the Latchstone's own skin (a perched Latchstone is that mesh in
-- an entity, grug_mobs nether_families.lua: at 3 nodes nothing tells them apart).
core.register_node("grug_nether:statue", decor({
	description = "Gargoyle Statue",
	drawtype = "mesh",
	mesh = "grug_mobs_nether_gargoyle_statue.b3d",
	tiles = {"grug_mobs_nether_gargoyle.png"},
	selection_box = box(-0.93, -0.5, -0.65, 0.93, 1.6, 0.79),
	collision_box = box(-0.93, -0.5, -0.65, 0.93, 1.6, 0.79),
}))
core.register_node("grug_nether:statue_broken", decor({
	description = "Broken Gargoyle Statue",
	drawtype = "mesh",
	mesh = "grug_mobs_nether_gargoyle_statue_broken.b3d",
	tiles = {"grug_mobs_nether_gargoyle.png"},
	selection_box = box(-0.89, -0.5, -0.65, 0.93, 0.55, 0.72),
	collision_box = box(-0.89, -0.5, -0.65, 0.93, 0.55, 0.72),
}))
-- The lectern (the Stone Ward boon, places.lua): a slanted stand of dark stone.
core.register_node("grug_nether:lectern", decor({
	description = "Lectern",
	drawtype = "nodebox",
	tiles = {"default_bookshelf.png^[colorize:#2a1410:150", BRIM .. "^[colorize:#24140f:120"},
	node_box = box({-0.15, -0.5, -0.15, 0.15, 0.6, 0.15}, {-0.35, -0.5, -0.35, 0.35, -0.35, 0.35},
		{-0.4, 0.55, -0.3, 0.4, 0.7, 0.35}),
	collision_box = box(-0.4, -0.5, -0.35, 0.4, 0.7, 0.35),
}))

-- ---- the Counting House of the Undertithe ------------------------------------------------
core.register_node("grug_nether:ledger_desk", decor({
	description = "Ledger Desk",
	drawtype = "nodebox",
	tiles = {"default_wood.png^[colorize:#3a1c12:170"},
	node_box = box({-0.5, 0.2, -0.45, 0.5, 0.35, 0.45}, {-0.45, -0.5, -0.4, -0.35, 0.2, 0.4},
		{0.35, -0.5, -0.4, 0.45, 0.2, 0.4}),
}))
-- The counter: brimstone slabs on a plinth, too high to jump (collision 1.5).
core.register_node("grug_nether:counter", decor({
	description = "Counter",
	drawtype = "nodebox",
	tiles = {BRIM .. "^[colorize:#4a2618:110"},
	node_box = box({-0.5, -0.5, -0.4, 0.5, 0.45, 0.4}, {-0.5, 0.45, -0.5, 0.5, 0.6, 0.5}),
	collision_box = box(-0.5, -0.5, -0.5, 0.5, 1.0, 0.5),
}))
-- The strongbox (places.lua: 3 coins a character and Nether reset, and the audit).
core.register_node("grug_nether:strongbox", decor({
	description = "Strongbox",
	drawtype = "nodebox",
	tiles = {"default_chest_steel_top.png^[colorize:#3a2010:120", "default_chest_steel_top.png^[colorize:#3a2010:120",
		"default_chest_steel_side.png^[colorize:#3a2010:120", "default_chest_steel_side.png^[colorize:#3a2010:120",
		"default_chest_steel_side.png^[colorize:#3a2010:120", "default_chest_steel_front.png^[colorize:#3a2010:90"},
	node_box = box(-0.45, -0.5, -0.4, 0.45, 0.3, 0.4),
}))
-- Heaps of coins glinting on the desks (decor: nothing to take, walked through).
core.register_node("grug_nether:coin_heap", decor({
	description = "Heap of Coins",
	drawtype = "nodebox",
	walkable = false,
	tiles = {"default_gold_block.png^[colorize:#7a3010:90"},
	node_box = box({-0.3, -0.5, -0.2, 0.05, -0.35, 0.15}, {0.0, -0.5, -0.05, 0.25, -0.4, 0.25}),
}))

-- ---- the Sulphur Geysers and the Hall of Voices ------------------------------------------
-- The bloom (the Sulphur-cured boon, places.lua): a crust of sulphur flowers.
core.register_node("grug_nether:sulphur_bloom", decor({
	description = "Sulphur Bloom",
	drawtype = "nodebox",
	tiles = {"default_coral_orange.png^[colorize:#e0d040:170"},
	node_box = box({-0.4, -0.5, -0.4, 0.4, -0.2, 0.4}, {-0.2, -0.2, -0.25, 0.15, 0.25, 0.2},
		{0.05, -0.2, 0.0, 0.3, 0.05, 0.3}),
	collision_box = box(-0.4, -0.5, -0.4, 0.4, 0.25, 0.4),
}))
-- The speaking stone (the boon against the draw once the hall's Stillvoices are dead).
core.register_node("grug_nether:speaking_stone", decor({
	description = "Speaking Stone",
	drawtype = "nodebox",
	tiles = {BRIM .. "^[colorize:#6c6a74:150"},
	node_box = box({-0.35, -0.5, -0.3, 0.35, 0.9, 0.3}, {-0.25, 0.9, -0.2, 0.25, 1.2, 0.2}),
	collision_box = box(-0.35, -0.5, -0.3, 0.35, 1.2, 0.3),
}))

-- ---- the Fallen Camp ---------------------------------------------------------------------
-- What a routed party left (the art's seven meshes on one 256 px atlas, unlit: the brimstone's
-- glow and the player's torch light them; the handover's boxes). The crate and the supply pack
-- stand in the way (the crate's splintered lid rises into the cell above: its collision 1.5
-- high over its whole cell; the pack's two stepped boxes); the rest is walked through. Front
-- -z at facedir 0 (the layout's FRONT_P2). The supply pack's click is places.lua's (once per
-- character and Nether reset); the banner is of no faction (neither The Accord's nor The
-- Throng's colours: ash cloth), the air over its footing left free (the layout).
for _, piece in ipairs({
	{"crate", "Crate", {-0.47, -0.5, -0.47, 0.47, 0.93, 0.43}, {-0.5, -0.5, -0.5, 0.5, 1, 0.5}},
	{"supply_pack", "Supply Pack", {-0.42, -0.5, -0.32, 0.41, 0.38, 0.26},
		{{-0.35, -0.5, -0.25, 0.35, 0.1, 0.25}, {-0.25, 0.1, -0.2, 0.25, 0.25, 0.2}}},
	{"bedroll", "Bedroll", {-0.37, -0.5, -0.49, 0.36, -0.25, 0.47}},
	{"fire_ring", "Cold Fire Ring", {-0.45, -0.5, -0.45, 0.44, -0.32, 0.44}},
	{"banner", "Torn Banner", {-0.36, -0.5, -0.10, 0.38, 1.21, 0.19}},
	{"fallen_fly", "Torn Shelter Fly", {-0.46, -0.5, -0.42, 0.42, 0.29, 0.46}},
	{"spilled_pot", "Spilled Cookpot", {-0.39, -0.5, -0.34, 0.38, -0.04, 0.14}},
}) do
	core.register_node("grug_nether:" .. piece[1], decor({
		description = piece[2],
		drawtype = "mesh",
		mesh = "grug_nether_" .. piece[1] .. ".b3d",
		tiles = {{name = "grug_nether_camp_kit.png", backface_culling = true}},
		walkable = piece[4] ~= nil,
		selection_box = box(unpack(piece[3])),
		collision_box = piece[4] and {type = "fixed", fixed = piece[4]} or nil,
	}))
end

-- ---- the Bone Bridge and the Ember Waystone ----------------------------------------------
-- Rails and ribs two rows high round the deck over the chasm (raster.lua writers.bone, its outer
-- corners included): the art's vertebrae, one mesh per piece (a straight, the outer and the inner
-- turn, an end, a tee, a cross, a lone post; a rib's bowed shaft and its blade on top), each
-- chosen and turned by the generator from its neighbours in its row (raster.lua R.rail_piece,
-- the handover's table: every arm meets the next piece's at the shared cell face, so the rail
-- runs on unbroken along a span, round every corner and round the islet). Double-sided (an arm's
-- cap is seen from both sides); the collision and the selection a full cell, so nobody slips
-- between them.
for _, piece in ipairs({
	{"bone_rail", "Bone Rail"}, {"bone_rail_outer", "Outer Bone Rail"}, {"bone_rail_inner", "Inner Bone Rail"},
	{"bone_rail_end", "Bone Rail End"}, {"bone_rail_tee", "Bone Rail Tee"}, {"bone_rail_cross", "Bone Rail Cross"},
	{"bone_rail_post", "Bone Rail Post"}, {"bone_rib", "Bone Rib"}, {"bone_rib_tip", "Bone Rib Tip"},
}) do
	core.register_node("grug_nether:" .. piece[1], decor({
		description = piece[2],
		drawtype = "mesh",
		mesh = "grug_nether_" .. piece[1] .. ".b3d",
		tiles = {{name = "grug_nether_bone_joint.png", backface_culling = false}},
		collision_box = box(-0.5, -0.5, -0.5, 0.5, 0.5, 0.5),
		selection_box = box(-0.5, -0.5, -0.5, 0.5, 0.5, 0.5),
	}))
end
-- The Ember Waystone's ring of standing stones (two rows each).
core.register_node("grug_nether:standing_stone", decor({
	description = "Standing Stone",
	drawtype = "nodebox",
	tiles = {BRIM .. "^[colorize:#2e1a14:110"},
	node_box = box(-0.35, -0.5, -0.3, 0.35, 0.5, 0.3),
	collision_box = box(-0.4, -0.5, -0.4, 0.4, 0.5, 0.4),
}))
-- The Ember Waystone (the generator writes it at its spot, like the altar's node; its light is
-- a source of the band's light): the waystone's shape in ember colours, burning faintly; a
-- right-click is grug_home's waystone.
core.register_node("grug_nether:ember_waystone", decor({
	description = "Ember Waystone",
	drawtype = "nodebox",
	tiles = {"grug_mapgen_waystone_top.png^[colorize:#8a2a08:150", "grug_mapgen_waystone_top.png^[colorize:#8a2a08:150",
		"grug_mapgen_waystone.png^[colorize:#8a2a08:150"},
	light_source = 4,
	node_box = box({-0.4, -0.5, -0.4, 0.4, -0.3, 0.4}, {-0.25, -0.3, -0.25, 0.25, 1, 0.25}),
	on_rightclick = function(pos, _, clicker)
		local home = rawget(_G, "grug_home")
		if clicker and clicker:is_player() and home and home.use_waystone then home.use_waystone(clicker, pos) end
	end,
}))
