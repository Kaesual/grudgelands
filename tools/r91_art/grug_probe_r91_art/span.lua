-- The deck's near edge steps one cell outward, around a convex and a re-entrant turn.
return function(scenes, mod, rails)
	core.register_entity(mod .. ":figure", {
		static_save = false, initial_properties = {visual = "mesh", mesh = "character.b3d",
			textures = {"character.png"}, physical = false, pointable = false},
	})
	local function span(s)
		for x = -6, 6 do
			local near = x <= 0 and -2 or -4
			for z = -9, 5 do
				for y = -3, 0 do s.node(x, y, z, "air") end
			end
			for z = near, near + 4 do s.node(x, 0, z, mod .. ":bone_deck") end
		end
		for _, foot in ipairs({{-3, -5}, {1, -6}, {4, -8}}) do
			for y = -3, -2 do s.node(foot[1], y, foot[2], "grug_nether:brimstone") end
		end
		s.node(4, 0, -6, mod .. ":bone_deck") -- short spur out to the isolated post
		for _, row in ipairs(rails) do
			local x, z, shape, p2 = unpack(row)
			s.node(x, 0, z, mod .. ":bone_deck")
			s.node(x, 1, z, mod .. ":" .. shape, p2)
			s.node(x, 2, z, mod .. ":" .. (shape == "bone_rib" and "bone_rib_tip" or shape), p2)
		end
		local fig = s.entity(-2, 0.5, -1, "figure")
		local own = s.player:get_properties()
		fig:set_properties({mesh = own.mesh, textures = own.textures, visual_size = own.visual_size})
		fig:set_animation({x = 0, y = 0}, 0, 0, false)
	end
	scenes[#scenes + 1] = {id = "bridge", build = span, eye = {-2.5, 6.8, -13.1}, target = {0, 1, -3.8},
		glow = {{-3, -1, -5}, {1, -1, -6}, {4, -1, -8}}, torch = {-1, 1, -2}}
end
