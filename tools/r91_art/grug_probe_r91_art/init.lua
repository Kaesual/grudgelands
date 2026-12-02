-- Disposable studio. Coordinates in each scene are relative to the centre floor node.
local mod = core.get_current_modname()
local dir = core.get_modpath(mod)
local sac = dofile(dir .. "/sac.lua")
core.register_entity(mod .. ":sac", {
	static_save = false,
	initial_properties = {
		visual = "mesh", mesh = sac.mesh, textures = sac.textures[1],
		visual_size = sac.visual_size, collisionbox = sac.collisionbox,
		selectionbox = sac.selectionbox, pointable = false, physical = false,
	},
})

local scenes = {}
local function nest(stage)
	for i, frame in ipairs({24, 65, 95, 119}) do
		local x = i * 2 - 5
		local obj = stage.entity(x, 0.5, 0, "sac")
		if i == 2 or i == 3 then obj:set_properties({textures = {"grug_mobs_nether_sac_ripe.png"}}) end
		obj:set_animation({x = frame, y = frame}, 0, 0, false)
	end
end
scenes[#scenes + 1] = {id = "nest", build = nest, eye = {0, 3.1, -6.5}, target = {0, 0.95, 0}}
scenes[#scenes + 1] = {id = "nest_distance", build = nest, eye = {0, 2.12, -9.93}, target = {0, 0.95, 0}, fov = 72}

dofile(dir .. "/nodes.lua")(dir, mod)
dofile(dir .. "/span.lua")(scenes, mod, dofile(dir .. "/span_plan.lua"))
dofile(dir .. "/campsite.lua")(scenes, mod, dofile(dir .. "/layouts.lua"))
dofile(dir .. "/studio.lua")(mod, scenes)
