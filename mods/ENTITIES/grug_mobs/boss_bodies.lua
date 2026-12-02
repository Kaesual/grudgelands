-- The Expedition bosses' bodies (Round 89.2 MODELS, round89.2-plan.md §3 "The body
-- table"): the three bodies the user picked on the draft page (tools/boss_draft/), the
-- Seam Mantle for Flintback, the Ledger Clerk for Auditor Nemm and the Walking Die for
-- Duewarden. Their meshes and textures are written by tools/r892_models/build.py
-- (`--check`: the game's files byte-equal to its output). This file is data only: the
-- boss files apply it (wave 2), nothing here registers or changes a mob.
--
--   grug_mobs.boss_bodies[<boss>]       <boss> = "flintback", "auditor_nemm", "duewarden"
--     mesh           the .b3d file name
--     textures       {atlas}: one mesh buffer, one texture (a definition's `textures`
--                    takes {body.textures})
--     heat_textures  Duewarden only: {rest, one add, two adds}; index = living adds + 1
--                    (one furnace slit lit at rest, one more per living add)
--     visual_size    {x, y}
--     collisionbox   {x0, y0, z0, x1, y1, z1}: the feet at the origin (y0 = 0), square in
--                    x and z (an engine collision box does not turn with the body)
--     selectionbox   {x0, y0, z0, x1, y1, z1, rotate = true}: the standing body, turning
--                    with it
--     animation      a mobs_redo animation table: stand, walk, run, punch (and shoot for
--                    Nemm), die (`die_loop = false`); every *_speed in frames a second
--     clips          [<name>] = {frames = {x = first, y = last}, speed = fps, loop = bool}
--                    for object:set_animation(clip.frames, clip.speed, 0, clip.loop):
--                      flintback     stamp, curl, roll, dazed
--                      auditor_nemm  marked_spot, shift_change, wage_brand
--                      duewarden     die_strike, press_call, dues
--                    A wind-up clip (every one but roll and dazed) reaches its held pose
--                    at 60 % of its frames (curl at 85 %) and holds it to its last frame,
--                    so `loop = false` leaves the body in the warning; the skill's own
--                    code plays what follows (the punch clip for a release).
--     rolled         Flintback only: {width, height} of the curled body (the roll's line)
--     no_tint        true: apply as `_grug_no_tint` (levels.lua); the elite tier's gold
--                    colorize would muddy the painted body and Duewarden's heat slits
--
-- All lengths are the NORMAL tier's, as every mob definition's are: an Expedition boss
-- spawns as an elite (packs.lua spawn) and the elite tier scales the visual size and both
-- boxes by ELITE at runtime (levels.lua apply_tier_visuals), so the sizes in the game are
-- the draft page's sizes in nodes. The engine's B3D loader ignores the speed stored in
-- the file: every clip's speed is here. The frames are the files' (0-based engine frames,
-- tools/boss_draft/models/clips.json "engine_frames").

local ELITE = 1.4 -- levels.lua TIERS.elite.scale

-- A box given in nodes at the elite (the game's) size, as the normal tier's box.
local function normal(x0, y0, z0, x1, y1, z1, rotate)
	return {x0 / ELITE, y0 / ELITE, z0 / ELITE, x1 / ELITE, y1 / ELITE, z1 / ELITE,
		rotate = rotate}
end

local SIZE = {x = 1 / ELITE, y = 1 / ELITE}
local ATLAS = "grug_mobs_boss_bodies.png"
local FPS = 18 -- the draft's keyed rate (tools/boss_draft/motion.py FPS)

-- The ranges every body shares: stand, walk, attack and die (motion.py BASIC).
local function animation(ranged)
	local a = {
		stand_start = 0, stand_end = 27, stand_speed = FPS,
		walk_start = 28, walk_end = 47, walk_speed = FPS,
		-- The walk at twice the rate for the chase (a look value for the user's test).
		run_start = 28, run_end = 47, run_speed = 2 * FPS,
		punch_start = 48, punch_end = 63, punch_speed = FPS,
		die_start = 64, die_end = 83, die_speed = FPS, die_loop = false,
	}
	if ranged then
		-- The iron's swing doubles as the throw (no clip of its own).
		a.shoot_start, a.shoot_end, a.shoot_speed = 48, 63, FPS
	end
	return a
end

local function clip(first, last, speed, loop)
	return {frames = {x = first, y = last}, speed = speed or FPS, loop = loop == true}
end

grug_mobs.boss_bodies = {
	-- Seam Mantle: 2.06 nodes tall, 3.74 long; its walking footprint 1.80 x 1.90.
	flintback = {
		mesh = "grug_mobs_flintback.b3d",
		textures = {ATLAS},
		visual_size = SIZE,
		collisionbox = normal(-0.95, 0, -0.95, 0.95, 2.06, 0.95),
		selectionbox = normal(-1.01, 0, -1.72, 1.01, 2.06, 2.03, true),
		animation = animation(false),
		clips = {
			stamp = clip(84, 105),
			curl = clip(106, 123),
			-- One turn in 25 frames, 24 intervals as a loop, over about 6.2 nodes of floor
			-- (the curled body is 1.97 tall): 10 nodes a second (round89.2-plan.md §3)
			-- roll it without sliding at 24 * 10 / (pi * 1.97) = 38.8 frames a second;
			-- 40 turns it about 3 % fast (a look value).
			roll = clip(124, 148, 40, true),
			-- 28 frames, 27 intervals, 1.50 s: unfolds in its first frames, then sways once.
			dazed = clip(149, 176),
		},
		rolled = {width = 1.80 / ELITE, height = 1.97 / ELITE},
		no_tint = true,
	},
	-- Ledger Clerk: 2.80 nodes tall; the open ledger in his left palm, turned to him.
	auditor_nemm = {
		mesh = "grug_mobs_auditor_nemm.b3d",
		textures = {ATLAS},
		visual_size = SIZE,
		collisionbox = normal(-0.46, 0, -0.46, 0.46, 2.80, 0.46),
		selectionbox = normal(-0.93, 0, -0.46, 1.03, 2.80, 1.06, true),
		animation = animation(true),
		clips = {
			marked_spot = clip(84, 105),
			shift_change = clip(106, 127),
			wage_brand = clip(128, 149),
		},
		no_tint = true,
	},
	-- Walking Die: 3.23 nodes tall, 2.68 wide, a slab 1.08 deep; footprint 1.65 x 1.10.
	duewarden = {
		mesh = "grug_mobs_duewarden.b3d",
		textures = {ATLAS},
		heat_textures = {ATLAS, "grug_mobs_duewarden_heat1.png", "grug_mobs_duewarden_heat2.png"},
		visual_size = SIZE,
		collisionbox = normal(-0.825, 0, -0.825, 0.825, 3.23, 0.825),
		selectionbox = normal(-1.25, 0, -0.56, 1.45, 3.23, 0.56, true),
		animation = animation(false),
		clips = {
			die_strike = clip(84, 105),
			press_call = clip(106, 127),
			dues = clip(128, 149),
		},
		no_tint = true,
	},
}
