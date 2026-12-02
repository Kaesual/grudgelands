-- Supply the place_nodes.lua helpers and either the production or studio namespace.
return function(register, fixed, decor, box, ns)
	register(ns .. ":bone_deck", fixed({
		description = "Bone Deck",
		tiles = {{name = "grug_nether_bone_deck.png", align_style = "world", scale = 4}},
	}))
	local cell = {-0.5, -0.5, -0.5, 0.5, 0.5, 0.5}
	for _, row in ipairs({
		{"bone_rail", "Bone Rail"}, {"bone_rail_outer", "Outer Bone Rail"},
		{"bone_rail_inner", "Inner Bone Rail"}, {"bone_rail_end", "Bone Rail End"},
		{"bone_rail_tee", "Bone Rail Tee"}, {"bone_rail_cross", "Bone Rail Cross"},
		{"bone_rail_post", "Bone Rail Post"},
		{"bone_rib", "Bone Rib"}, {"bone_rib_tip", "Bone Rib Tip"},
	}) do
		register(ns .. ":" .. row[1], decor({
			description = row[2], drawtype = "mesh", mesh = "grug_nether_" .. row[1] .. ".b3d",
			tiles = {{name = "grug_nether_bone_joint.png", backface_culling = false}},
			paramtype2 = "facedir",
			collision_box = box(unpack(cell)), selection_box = box(unpack(cell)),
		}))
	end
end
