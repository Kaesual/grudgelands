-- Visual fields for K.base. Each clip uses inclusive engine frames at 20 fps.
local base = "grug_mobs_nether_sac.png"
return {
	mesh = "grug_mobs_nether_sac.b3d",
	textures = {{base}},
	visual_size = {x = 1, y = 1, z = 1},
	collisionbox = {-0.36, 0, -0.36, 0.36, 0.72, 0.36},
	selectionbox = {-0.5, 0, -0.5, 0.5, 1.02, 0.5},
	animation = {
		stand_start = 0, stand_end = 60, stand_speed = 20, stand_loop = true,
		idle_start = 0, idle_end = 60, idle_speed = 20, idle_loop = true,
		ripe_start = 61, ripe_end = 74, ripe_speed = 20, ripe_loop = true,
		hatch_start = 75, hatch_end = 95, hatch_speed = 20, hatch_loop = false,
		die_start = 96, die_end = 119, die_speed = 20, die_loop = false,
	},
}
