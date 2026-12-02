-- Use the shipped namespace in place_nodes.lua. places.lua attaches the supply callback later.
return function(register, decor, box, ns)
	for _, p in ipairs({
		{"crate", "Crate", {-0.47, -0.5, -0.47, 0.47, 0.93, 0.43}, {-0.5, -0.5, -0.5, 0.5, 1, 0.5}},
		{"supply_pack", "Supply Pack", {-0.42, -0.5, -0.32, 0.41, 0.38, 0.26},
			{{-0.35, -0.5, -0.25, 0.35, 0.1, 0.25}, {-0.25, 0.1, -0.2, 0.25, 0.25, 0.2}}},
		{"bedroll", "Bedroll", {-0.37, -0.5, -0.49, 0.36, -0.25, 0.47}},
		{"fire_ring", "Cold Fire Ring", {-0.45, -0.5, -0.45, 0.44, -0.32, 0.44}},
		{"banner", "Torn Banner", {-0.36, -0.5, -0.10, 0.38, 1.21, 0.19}},
		{"fallen_fly", "Torn Shelter Fly", {-0.46, -0.5, -0.42, 0.42, 0.29, 0.46}},
		{"spilled_pot", "Spilled Cookpot", {-0.39, -0.5, -0.34, 0.38, -0.04, 0.14}},
	}) do
		register(ns .. ":" .. p[1], decor({
			description = p[2], drawtype = "mesh", mesh = "grug_nether_" .. p[1] .. ".b3d",
			tiles = {{name = "grug_nether_camp_kit.png", backface_culling = true}}, paramtype2 = "facedir",
			walkable = p[4] ~= nil, selection_box = box(unpack(p[3])),
			collision_box = p[4] and {type = "fixed", fixed = p[4]} or nil,
		}))
	end
end
