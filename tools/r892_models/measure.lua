-- Written by tools/r892_models/build.py (do not edit): the three bodies' bounds
-- in nodes at the game's (the elite) size, feet at y 0, per clip over all its
-- frames (0-based engine frames), the standing frame 0 and the curled last frame
-- of Flintback's curl: {x0, y0, z0, x1, y1, z1}.
return {
	flintback = {
		body = "mantle",
		frames = 177,
		clips = {
			["Stand"] = {first = 0, last = 27, bounds = {-1.011, 0.000, -1.722, 1.011, 2.058, 2.029}},
			["Walk"] = {first = 28, last = 47, bounds = {-1.041, -0.000, -1.722, 1.041, 2.168, 2.034}},
			["Attack"] = {first = 48, last = 63, bounds = {-1.103, -0.000, -1.722, 1.055, 2.230, 2.166}},
			["Die"] = {first = 64, last = 83, bounds = {-1.152, -0.000, -1.722, 1.408, 2.559, 2.023}},
			["Stamp"] = {first = 84, last = 105, bounds = {-1.072, -0.000, -1.722, 1.085, 2.687, 2.044}},
			["Curl"] = {first = 106, last = 123, bounds = {-0.990, -0.000, -1.722, 0.990, 2.074, 2.023}},
			["Roll"] = {first = 124, last = 148, bounds = {-0.900, -0.000, -1.016, 0.900, 1.990, 1.016}},
			["Dazed"] = {first = 149, last = 176, bounds = {-1.461, -0.000, -1.509, 1.376, 2.482, 1.992}},
		},
		stand = {-0.990, 0.000, -1.722, 0.990, 2.058, 2.023},
		curled = {-0.900, -0.000, -0.955, 0.900, 1.974, 0.941},
	},
	auditor_nemm = {
		body = "ledger",
		frames = 150,
		clips = {
			["Stand"] = {first = 0, last = 27, bounds = {-0.929, 0.000, -0.455, 1.026, 2.804, 1.057}},
			["Walk"] = {first = 28, last = 47, bounds = {-0.940, -0.000, -0.509, 1.036, 2.841, 1.054}},
			["Attack"] = {first = 48, last = 63, bounds = {-0.914, -0.000, -0.457, 1.050, 2.813, 1.396}},
			["Die"] = {first = 64, last = 83, bounds = {-1.787, -0.000, -0.448, 1.101, 2.850, 1.051}},
			["Marked spot"] = {first = 84, last = 105, bounds = {-0.915, -0.000, -0.713, 1.381, 2.808, 1.290}},
			["Shift change"] = {first = 106, last = 127, bounds = {-1.352, 0.000, -0.448, 1.012, 3.032, 1.255}},
			["Wage brand"] = {first = 128, last = 149, bounds = {-0.941, 0.000, -0.448, 1.209, 3.052, 1.051}},
		},
		stand = {-0.914, 0.000, -0.448, 1.012, 2.804, 1.051},
	},
	duewarden = {
		body = "die",
		frames = 150,
		clips = {
			["Stand"] = {first = 0, last = 27, bounds = {-1.251, 0.000, -0.562, 1.448, 3.235, 0.562}},
			["Walk"] = {first = 28, last = 47, bounds = {-1.266, -0.000, -0.759, 1.485, 3.309, 0.994}},
			["Attack"] = {first = 48, last = 63, bounds = {-1.248, -0.000, -0.540, 1.799, 3.330, 1.558}},
			["Die"] = {first = 64, last = 83, bounds = {-2.358, -0.000, -0.540, 1.476, 3.539, 0.540}},
			["Die strike"] = {first = 84, last = 105, bounds = {-1.248, -0.000, -0.888, 1.551, 3.613, 1.531}},
			["Press call"] = {first = 106, last = 127, bounds = {-1.803, -0.000, -0.877, 1.449, 3.281, 1.066}},
			["Dues"] = {first = 128, last = 149, bounds = {-1.816, -0.000, -0.542, 2.267, 3.335, 1.183}},
		},
		stand = {-1.248, 0.000, -0.540, 1.435, 3.235, 0.540},
	},
}
