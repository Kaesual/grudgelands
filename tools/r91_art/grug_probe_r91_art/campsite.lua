return function(scenes, mod, layouts)
	for _, key in ipairs({"barricade", "ledge", "scattered"}) do
		local plan = layouts[key]
		local ledge = key == "ledge"
		local function camp(s)
			if ledge then
				for z = -2, 2 do
					for x = -1, 3 do
						local dx = x - 1
						if dx * dx + z * z <= 4 then s.node(x, 1, z, "grug_nether:brimstone") end
					end
				end
			end
			for _, row in ipairs(plan) do s.node(row[2], row[3] + 1, row[4], mod .. ":" .. row[1], row[5]) end
		end
		scenes[#scenes + 1] = {id = "camp_" .. key, build = camp,
			eye = ledge and {-5, 5.3, -5.8} or {-8, 5.8, -5.6}, target = {0, 0.9, 0},
			glow = ledge and {{2, 1, 0}, {-2, 0, -1}} or {{1, 0, 0}, {-2, 0, 1}, {3, 0, 2}},
			torch = ledge and {2, 2, 0} or {0, 1, -1}}
	end
end
