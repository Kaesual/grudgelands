-- The particle effect catalogue (Round 40): every effect the game plays,
-- as emitters for grug_core.particles.play (particles.lua explains the
-- fields). The player-skill effects are the accepted V3 catalogue
-- (tools/r40_v3/effects.py, round40-plan.md §2.15): counts, times, shapes,
-- colours and sizes as the user took them, single colour, no art sprite
-- (Round 66 gave the priest's Smite, Censure and Final Word their symbols).
-- Counts are before grug_particle_scale. Where the build differs from the
-- catalogue, the line says so (and effects.py carries the same numbers).

local register = grug_core.particles.register
local FIRE = "mobs_fire_particle.png"

-- The skill effects' look (after Round 54, the user's pick on 2026-10-21:
-- "glowing and vivid" for every skill effect, tools/r52_pfx/effects.py
-- look()): lit() is a light, spark, magic or fire emitter, its tint on the
-- white mote, added onto what is behind it, glow 14; plain() is dust, earth,
-- wood, smoke or mist, its tint on the white mote with the plain blend. The
-- skill colours are the families' vivid tints (effects.py VIVID). The user
-- extended the look to every other effect on 2026-10-21 (bosses, mobs, crits,
-- the absorb soak, the level-up, the area defaults): the same rule, with
-- pale or dull light tints in this file made more saturated, the material
-- textures (rock, bubbles, opaque snow, the rift spawn's smoke, dust and wind)
-- unchanged and the colours mob code passes in frame.color (bosses.lua
-- KIT_COLORS, boss_dragons.lua BREATH_COLORS, arrow impacts) as they are.
local function lit(def)
	if not def.tex then
		def.mote = true
	end
	def.blend, def.glow = "add", 14
	return def
end

local function plain(def)
	if not def.tex then
		def.mote = true
	end
	return def
end

local function spawner(n, time, def)
	def.kind, def.n, def.time = "spawner", n, time
	return def
end

local function single(n, def)
	def.kind, def.n = "single", n
	return def
end

-- Ice Nova (and Frostbind's ranged nova): a flat ring of frost motes from the
-- feet out to the nova's radius in a third of a second, over a slower mist.
-- The ring's speed carries it to frame.reach exactly (14 m/s in the
-- catalogue reaches 5.2 m for the 5 m nova; "reach" lands on the radius).
register("ice_nova", {
	single(48, lit({color = "#4cc3ff", shape = {"disc", {0, 0.25, 0}, 0.4, true},
		radial = "reach", exp = {0.34, 0.34}, size = {2.5, 2.5}})),
	spawner(16, 0.1, plain({color = "#8fd3ff", shape = {"disc", {0, 0.15, 0}, 0.6, false},
		radial = {3, 5}, exp = {0.6, 0.8}, size = {4, 6}, glow = 4})),
})

-- Fireball impact (Brand's 2 m splash shows through the same impact):
-- embers in a half dome that fall back, and a short dark puff.
register("fireball", {
	spawner(28, 0.05, lit({at = "target", tex = FIRE, shape = {"sphere", {0, 1, 0}, 0.2, false},
		vel = {{-5, 1, -5}, {5, 6, 5}}, acc = {0, -12, 0}, exp = {0.4, 0.8},
		size = {1, 2}})),
	spawner(10, 0.1, plain({at = "target", color = "#3a2a22", shape = {"sphere", {0, 1, 0}, 0.4, false},
		vel = {{-0.6, 0.5, -0.6}, {0.6, 1.5, 0.6}}, exp = {0.8, 1.2}, size = {3, 5}, glow = 0})),
})

-- Mighty Blow: a diagonal red slash hanging in front of the warrior (upper
-- right to lower left), plus today's six blood drops on the target, kept
-- exactly as they were (no fade).
register("mighty_blow", {
	spawner(20, 0.08, lit({color = "#ff1f3a", shape = {"line", {1.2, 2, -0.5}, {1.2, 0.6, 0.6}},
		exp = {0.3, 0.4}, size = {3, 4}})),
	spawner(6, 0.2, {at = "target", tex = "mobs_blood.png", fade = false,
		shape = {"box", {-0.5, 0, -0.5}, {0.5, 1, 0.5}}, vel = {{-2, 0, -2}, {2, 3, 2}},
		exp = {0.3, 0.7}, size = {1.5, 3}, glow = 10}),
})

-- A skill arrow's trail: an unattached spawner along the launch line
-- (frame.from -> frame.to) over the flight time (frame.time, at most 1 s),
-- tinted per skill (frame.color). grug_projectiles plays it for a launch
-- that asks for it.
register("skill_arrow", {
	spawner(30, "frame", lit({color = "#e9e4d0", shape = {"line", "frame"},
		vel = {{-0.2, -0.1, -0.2}, {0.2, 0.2, 0.2}}, exp = {0.3, 0.45}, size = {1, 1.5}})),
})

-- Charge: a low dust ring around the target on arrival ...
register("charge_ring", {
	spawner(14, 0.05, plain({at = "target", color = "#b8a27a", shape = {"disc", {0, 0.1, 0}, 0.5, true},
		radial = {4, 5}, exp = {0.3, 0.45}, size = {3, 4}, glow = 0})),
})

-- ... and the dust kicked up along the dash's ground path, frame.from to
-- frame.to over frame.time (grug_abilities.charge_dust lifts the feet
-- positions 0.1 m).
register("charge_dust", {
	spawner(18, "frame", plain({color = "#b8a27a", shape = {"line", "frame"},
		vel = {{-0.5, 0.3, -0.5}, {0.5, 1.2, 0.5}}, exp = {0.4, 0.7}, size = {2.5, 4}, glow = 0})),
})

-- Hamstring: a short low red cut across the target's legs.
register("hamstring", {
	single(6, lit({at = "target", color = "#ff2a48", shape = {"line", {-0.4, 0.4, -0.3}, {0.4, 0.35, 0.3}},
		exp = {0.25, 0.3}, size = {2.5, 3}})),
})

-- Taunt: a few bronze motes jump up above the target's head (the Bulwark
-- tint since Round 53, tools/r52_pfx retint).
register("taunt", {
	single(6, lit({at = "target", color = "#f0a030", shape = {"box", {-0.2, 2.1, -0.2}, {0.2, 2.3, 0.2}},
		vel = {{-0.2, 1.2, -0.2}, {0.2, 2, 0.2}}, exp = {0.5, 0.7}, size = {2.5, 3}})),
})

-- Bellow (Taunt's area transform): a steel-grey shock ring along the ground
-- out to the Bellow radius (frame.reach; 20 m/s in the catalogue for 8 m).
register("bellow", {
	single(40, lit({color = "#9cbce6", shape = {"disc", {0, 0.2, 0}, 0.4, true}, radial = "reach",
		exp = {0.4, 0.4}, size = {2.5, 2.5}})),
})

-- Hold Ground: a bronze ring of motes at the feet that rises slowly.
register("hold_ground", {
	spawner(24, 0.1, lit({color = "#f0a030", shape = {"disc", {0, 0.1, 0}, 1, true},
		vel = {{0, 0.5, 0}, {0, 1.2, 0}}, exp = {0.7, 0.9}, size = {2, 2.5}})),
})

-- Blink: frost motes rush into the spot the mage leaves (caster) and burst
-- at the arrival point (target).
register("blink", {
	spawner(14, 0.1, lit({color = "#4cc3ff", shape = {"sphere", {0, 1, 0}, 1, true},
		attract = {origin = {0, 1, 0}, strength = 3, kill = true}, exp = {0.3, 0.4},
		size = {2, 2.5}})),
	spawner(14, 0.05, lit({at = "target", color = "#4cc3ff", shape = {"sphere", {0, 1, 0}, 0.2, false},
		radial = {3, 4}, exp = {0.3, 0.4}, size = {2, 2.5}})),
})

-- Glacial Ward's frost motes appear on a shell around the mage and drift in;
-- Rime Mantle plays them (the retired Glacial Ward's id, kept).
register("glacial_ward", {
	spawner(20, 0.2, lit({color = "#4cc3ff", shape = {"sphere", {0, 1, 0}, 1.1, true},
		attract = {origin = {0, 1, 0}, strength = 2.5, kill = true}, exp = {0.4, 0.5},
		size = {2, 2.5}})),
})

-- Heal: golden motes rise around the healed player.
register("heal", {
	spawner(12, 0.1, lit({at = "target", color = "#ffcf2a", shape = {"disc", {0, 0.1, 0}, 0.5, false},
		vel = {{0, 1.5, 0}, {0, 2.5, 0}}, exp = {0.7, 0.9}, size = {2, 2.5}})),
})

-- Shield: a pale-gold shell of motes flashes around the shielded player.
register("shield_spell", {
	spawner(18, 0.05, lit({at = "target", color = "#ffe04a", shape = {"sphere", {0, 1, 0}, 0.9, true},
		exp = {0.35, 0.45}, size = {2, 2.5}})),
})

-- Mend: three golden motes rise from the player on the cast and on each tick.
register("mend", {
	single(3, lit({at = "target", color = "#ffcf2a", shape = {"disc", {0, 0.6, 0}, 0.4, false},
		vel = {{0, 1.2, 0}, {0, 1.8, 0}}, exp = {0.6, 0.8}, size = {2, 2.5}})),
})

-- Word of Ruin: judging gold motes peel off the target and stream to the
-- priest's chest (an attractor at the caster).
register("word_of_ruin", {
	spawner(16, 0.3, lit({at = "target", color = "#ffb800", shape = {"sphere", {0, 1, 0}, 0.5, false},
		attract = {at = "caster", origin = {0, 1.2, 0}, strength = 2, kill = true},
		exp = {0.6, 0.7}, size = {2, 2.5}})),
})

-- Snare Shot landed: a green ring springs out around the target's legs.
register("snare_hit", {
	spawner(10, 0.05, lit({at = "target", color = "#5cd03a", shape = {"disc", {0, 0.4, 0}, 0.2, true},
		radial = {2, 2.5}, exp = {0.4, 0.5}, size = {2, 2.5}})),
})

-- Sidestep: a pale-green shimmer around the scout.
register("sidestep", {
	single(8, lit({color = "#50f0a8", shape = {"sphere", {0, 1, 0}, 0.6, true},
		vel = {{0, 0.2, 0}, {0, 0.6, 0}}, exp = {0.35, 0.45}, size = {2, 2.5}})),
})

-- Sprint: a puff of dust kicked up behind the scout.
register("sprint", {
	single(8, plain({color = "#b8a27a", shape = {"box", {-0.6, 0.05, -0.3}, {-0.2, 0.2, 0.3}},
		vel = {{-2, 0.5, -0.5}, {-1, 1.5, 0.5}}, exp = {0.4, 0.6}, size = {3, 4}, glow = 0})),
})

-- Opening landed: a brief white flash of sparks at the target.
register("opening", {
	single(6, lit({at = "target", color = "#ffffff", shape = {"sphere", {0, 1.1, 0}, 0.15, false},
		vel = {{-2, -1, -2}, {2, 2, 2}}, exp = {0.15, 0.2}, size = {1.5, 2}})),
})

-- The shared proc flash: a quick ring of motes in the proc's colour
-- (frame.color, grug_core.PROC_COLORS) rises around the player.
register("proc", {
	single(8, lit({color = "#ffcf40", shape = {"disc", {0, 0.3, 0}, 0.6, true},
		vel = {{0, 1.5, 0}, {0, 2.2, 0}}, exp = {0.4, 0.5}, size = {2, 2.5}})),
})

-- One colour per proc (the readiness windows and trinket specials that
-- fire). Round 53 reuses `ruination` and `unbroken` for the new skills of
-- those names and adds the four windows the picked cards tint
-- (tools/r52_pfx: Cold Shock, Retort, Clear Conscience, Follow the Line).
grug_core.PROC_COLORS = {
	ruination = "#ff5a3a",    -- Warrior: Ruination
	unbroken = "#e8c06a",     -- Warrior: Unbroken
	cold_shock = "#4cc3ff",   -- Mage: Cold Shock's window (a Nova hit)
	retort = "#9cbce6",       -- Warrior: Retort's window (a hit taken)
	clear_conscience = "#ffe680", -- Priest: Clear Conscience's window
	follow_the_line = "#98e03a",  -- Scout: Follow the Line's window
	last_light = "#ffe9a0",   -- trinket: the low-health shield
	reclaimer = "#7ae08a",    -- trinket: the kill restore
}

-- Plays the proc flash around `player` in the colour of `proc`.
function grug_core.proc_flash(player, proc)
	local pos = player and player:get_pos()
	if pos then
		grug_core.particles.play("proc", {caster = pos, color = grug_core.PROC_COLORS[proc]})
	end
end

-- Round 40's looks moved onto the helper, lit since 0.54.1: the critical hit's gold sparks and
-- the absorb shield's soak (combat.lua), the level-up burst (grug_xp).
register("crit", {
	spawner(8, 0.15, lit({at = "target", color = "#ffd100", fade = false,
		shape = {"box", {-0.4, 0.6, -0.4}, {0.4, 1.4, 0.4}}, vel = {{-1, 1, -1}, {1, 3, 1}},
		exp = {0.3, 0.6}, size = {2, 3}})),
})
register("absorb", {
	spawner(6, 0.15, lit({at = "target", color = "#ffe04a", fade = false,
		shape = {"box", {-0.4, 0.4, -0.4}, {0.4, 1.4, 0.4}}, vel = {{-1, 0, -1}, {1, 2, 1}},
		exp = {0.2, 0.5}, size = {1.5, 2.5}})),
})
register("level_up", {
	spawner(18, 0.2, lit({color = "#ffd100", fade = false,
		shape = {"box", {-0.5, 0.2, -0.5}, {0.5, 1.8, 0.5}}, vel = {{-1, 1, -1}, {1, 3, 1}},
		exp = {0.35, 0.7}, size = {1.5, 3}})),
})

-- The delayed one-shot area (Round 52, grug_core/area.lua area.delayed:
-- area_warning is Meteor's and Fire Rain's warning, area_fall and
-- area_impact are unused defaults). Each takes the skill's tint (frame.color)
-- and the area's radius (frame.reach). The warning: a ring of motes on the
-- radius at the anchor, each living the whole delay (frame.time, at most
-- 3 s), the dragon lightning_ring pattern ...
register("area_warning", function(frame)
	local life = frame.time or 1.5
	return {single(20, lit({at = "target", color = "#ff9a1a", fade = false,
		shape = {"disc", {0, 0.15, 0}, frame.reach or 3, true}, exp = {life, life},
		size = {3, 3}}))}
end, {reach = 3, time = 1.5})

-- ... large motes that fall over the area from frame.height (below the
-- first solid node above the anchor, area.fall_height) and reach the ground
-- as the delay ends ...
register("area_fall", function(frame)
	local life = frame.time or 1.5
	local height = frame.height or 12
	local speed = -height / life
	return {single(6, lit({at = "target", color = "#ff5a12", fade = false,
		shape = {"disc", {0, height, 0}, 0.6 * (frame.reach or 3), false},
		vel = {{0, speed, 0}, {0, speed, 0}}, exp = {life, life}, size = {8, 10}}))}
end, {reach = 3, time = 1.5, height = 12})

-- ... and the impact: a ground ring out to the radius and a short spray.
register("area_impact", function(frame)
	local reach = frame.reach or 3
	return {
		single(40, lit({at = "target", color = "#ff9a1a", shape = {"disc", {0, 0.2, 0}, 0.4, true},
			radial = "reach", exp = {0.35, 0.35}, size = {2.5, 3}})),
		spawner(30, 0.15, lit({at = "target", color = "#ff5a12",
			shape = {"disc", {0, 0.3, 0}, 0.8 * reach, false}, vel = {{-1, 2, -1}, {1, 5, 1}},
			acc = {0, -9, 0}, exp = {0.5, 0.9}, size = {2, 3.5}})),
	}
end, {reach = 3})

------------------------------------------------------------------------------
-- The new skills of round K (Round 53, round53-plan.md §4 HOOKS): the 34
-- "new" cards the user picked in Round 52 (tools/r52_pfx/effects.py, its
-- data.json and emitters.lua; "keep" cards play the entries above and the
-- seven "retint" cards changed their colour there). Each is registered under
-- the card's `id` as written; a card that reads the frame (the radius, the
-- delay, the fall height) is a function, the effects.py one in Lua, with the
-- card's sample frame. The class lanes play a card where its `hook` says.
-- tools/r53_hooks/portable_test.lua checks every one against its card.
------------------------------------------------------------------------------

local function round3(value)
	return math.floor(value * 1000 + 0.5) / 1000
end

-- A fall that lands with the delay (effects.py _fall_time): at `speed` m/s
-- from frame.height it takes min(delay, height / speed) and starts after the
-- rest of the delay (the emitter's `after`). Faster than spreading the fall
-- over the whole delay (the user, 2026-10-21).
local METEOR_FALL_SPEED = 14
local CENSURE_FALL_SPEED = 12
local function fall_time(height, life, speed)
	local fall = math.min(life, height / speed)
	return fall, life - fall
end

-- A fall that is one comet (effects.py _comet): `sizes` single particles in
-- a row along a slanted path, all at one velocity, so the head reaches the
-- anchor as the delay (frame.time) ends, from frame.height; no fade, so the
-- head lands whole.
local function comet(frame, tex, sizes, speed)
	local height, life = frame.height or 10, frame.time or 1.5
	local fall, after = fall_time(height, life, speed)
	local slope = 0.35 -- horizontal metres per metre of fall
	local vx, vy = slope * height / fall, -height / fall
	local path = math.sqrt(vx * vx + vy * vy)
	local ux, uy = -vx / path, -vy / path -- back along the path
	local out = {}
	for k, size in ipairs(sizes) do
		local back = 0.7 * (k - 1)
		local p = {round3(-slope * height + ux * back), round3(height + uy * back), 0}
		out[#out + 1] = single(1, lit({at = "target", tex = tex, fade = false, after = after,
			shape = {"box", p, p}, vel = {{round3(vx), round3(vy), 0}, {round3(vx), round3(vy), 0}},
			exp = {fall, fall}, size = {size, size}}))
	end
	return out
end

-- The area warning ring of area_warning in another colour (Winter Field,
-- Censure), under its own id: spec.color would repaint the fall and the
-- burst too (area.delayed).
local function warning_ring(color)
	return function(frame)
		local life = frame.time or 1.5
		return {single(20, lit({at = "target", color = color, fade = false,
			shape = {"disc", {0, 0.15, 0}, frame.reach or 3, true}, exp = {life, life},
			size = {3, 3}}))}
	end
end

-- Mage, Ember. Fiery Spark's hit: five embers that fall back.
register("spark_hit", {
	single(5, lit({at = "target", tex = FIRE, shape = {"sphere", {0, 1, 0}, 0.15, false},
		vel = {{-1.5, 0.5, -1.5}, {1.5, 2.5, 1.5}}, acc = {0, -9, 0}, exp = {0.3, 0.45},
		size = {1.2, 1.8}})),
})
-- Flame Lance: a white-hot line along the flight (grug_projectiles' trail,
-- frame.from to frame.to over frame.time) and a short bright hit.
register("flame_lance_trail", {
	spawner(24, "frame", lit({tex = FIRE, shape = {"line", "frame"},
		vel = {{-0.3, -0.1, -0.3}, {0.3, 0.4, 0.3}}, exp = {0.2, 0.3}, size = {2, 3}})),
})
register("flame_lance_hit", {
	single(8, lit({at = "target", color = "#ffd86a", shape = {"sphere", {0, 1, 0}, 0.15, false},
		vel = {{-3, 0, -3}, {3, 3, 3}}, acc = {0, -6, 0}, exp = {0.2, 0.35}, size = {2, 3}})),
})
-- Meteor (area.delayed: the default warning, this fall and burst): one comet
-- of three fire particles, then a ring to the radius and a spray.
register("meteor_fall", function(frame)
	return comet(frame, FIRE, {14, 9, 5}, METEOR_FALL_SPEED)
end, {reach = 3, time = 1.5, height = 10})
register("meteor_impact", function(frame)
	local reach = frame.reach or 3
	return {
		single(32, lit({at = "target", color = "#ff9a1a", shape = {"disc", {0, 0.2, 0}, 0.4, true},
			radial = "reach", exp = {0.3, 0.3}, size = {3, 3}})),
		spawner(20, 0.1, lit({at = "target", tex = FIRE, shape = {"disc", {0, 0.3, 0}, 0.8 * reach, false},
			vel = {{-1.5, 2, -1.5}, {1.5, 5, 1.5}}, acc = {0, -9, 0}, exp = {0.4, 0.7},
			size = {2, 3.5}})),
	}
end, {reach = 3})
-- Fire Rain: one second of flames falling straight over 0.7 x the radius
-- from at most 8 m, then the large burst.
register("fire_rain_fall", function(frame)
	local half = 0.7 * (frame.reach or 5)
	local height = math.min(frame.height or 8, 8)
	return {spawner(40, 1, lit({at = "target", tex = FIRE,
		shape = {"box", {-half, height, -half}, {half, height, half}},
		vel = {{0, -2 * height, 0}, {0, -2 * height, 0}}, exp = {0.5, 0.5}, size = {4, 6}}))}
end, {reach = 5, time = 1.5, height = 8})
register("fire_rain_impact", function(frame)
	local reach = frame.reach or 5
	return {
		single(40, lit({at = "target", color = "#ff5a12", shape = {"disc", {0, 0.2, 0}, 0.5, true},
			radial = "reach", exp = {0.35, 0.35}, size = {3, 3.5}})),
		spawner(36, 0.15, lit({at = "target", tex = FIRE, shape = {"disc", {0, 0.3, 0}, 0.8 * reach, false},
			vel = {{-2, 3, -2}, {2, 6, 2}}, acc = {0, -9, 0}, exp = {0.5, 0.9}, size = {2.5, 4}})),
	}
end, {reach = 5})

-- Mage, Rime. Ice Wave: a fan of frost flakes over the cone in front (single
-- particles, whose velocity turns with the facing).
register("ice_wave", {
	single(10, lit({color = "#4cc3ff", shape = {"box", {0.4, 1, -0.2}, {0.6, 1.3, 0.2}},
		vel = {{9, -0.5, -6}, {12, 0.5, 6}}, exp = {0.38, 0.42}, size = {2.5, 3.5}})),
})
register("cold_spark_hit", {
	single(4, lit({at = "target", color = "#9fe2ff", shape = {"sphere", {0, 1, 0}, 0.15, false},
		vel = {{-1, 0.3, -1}, {1, 1.5, 1}}, acc = {0, -4, 0}, exp = {0.35, 0.5}, size = {1.5, 2}})),
})
-- Winter Field: a frost warning ring, a slow flurry from at most 5 m over
-- 0.7 x the radius, a frost ring and a low mist.
register("winter_field_warning", warning_ring("#4cc3ff"), {reach = 4, time = 1})
register("winter_field_fall", function(frame)
	local half = 0.7 * (frame.reach or 4)
	local height = math.min(frame.height or 5, 5)
	return {spawner(36, 1, lit({at = "target", color = "#9fe2ff",
		shape = {"box", {-half, height, -half}, {half, height, half}},
		vel = {{-0.4, -4, -0.4}, {0.4, -3, 0.4}}, exp = {1.2, 1.6}, size = {3, 4}}))}
end, {reach = 4, time = 1, height = 8})
register("winter_field_impact", function(frame)
	local reach = frame.reach or 4
	return {
		single(40, lit({at = "target", color = "#4cc3ff", shape = {"disc", {0, 0.2, 0}, 0.4, true},
			radial = "reach", exp = {0.35, 0.35}, size = {2.5, 3}})),
		spawner(24, 0.2, plain({at = "target", color = "#8fd3ff",
			shape = {"disc", {0, 0.15, 0}, 0.8 * reach, false},
			vel = {{-0.3, 0.1, -0.3}, {0.3, 0.4, 0.3}}, exp = {1.2, 1.8}, size = {4, 6}, glow = 6})),
	}
end, {reach = 4})

-- Warrior, Bulwark. Retort's readied swing landing: steel-white sparks.
register("retort_hit", {
	single(6, lit({at = "target", color = "#dfeaff", shape = {"sphere", {0, 1.1, 0}, 0.1, false},
		vel = {{-2.5, -0.5, -2.5}, {2.5, 2.5, 2.5}}, acc = {0, -8, 0}, exp = {0.15, 0.25},
		size = {1.2, 1.8}})),
})
-- Unbroken: steel motes pulled onto the warrior and a bronze ring outward.
register("unbroken", {
	spawner(22, 0.15, lit({color = "#9cbce6", shape = {"sphere", {0, 1, 0}, 1.2, true},
		attract = {origin = {0, 1, 0}, strength = 3, kill = true}, exp = {0.3, 0.35},
		size = {2, 3}})),
	spawner(16, 0.05, lit({color = "#f0a030", shape = {"disc", {0, 0.1, 0}, 0.5, true},
		radial = {3, 4}, exp = {0.35, 0.45}, size = {2.5, 3}})),
})

-- Warrior, Ruin. Broadstroke: a wide horizontal crimson slash in front.
register("broadstroke", {
	spawner(22, 0.12, lit({color = "#ff1f3a", shape = {"line", {1.4, 1.2, 1.9}, {1.4, 1, -1.9}},
		exp = {0.3, 0.4}, size = {3, 4}})),
})
-- Ruination: a column of flaring embers on the cast, three hot sparks on
-- each landed swing while it runs.
register("ruination", {
	spawner(30, 0.2, lit({color = "#ff4214", shape = {"disc", {0, 0.1, 0}, 0.7, false},
		vel = {{0, 2.5, 0}, {0, 4.5, 0}}, exp = {0.35, 0.55}, size = {2, 3}})),
})
register("ruination_swing", {
	single(3, lit({at = "target", color = "#ff7a1a", shape = {"sphere", {0, 1.1, 0}, 0.2, false},
		vel = {{-1, 0.5, -1}, {1, 2, 1}}, acc = {0, -6, 0}, exp = {0.25, 0.35}, size = {1.5, 2}})),
})

-- Priest, Mercy. Hearten: a golden ring to frame.reach, four motes on each
-- recipient.
register("hearten", {
	single(24, lit({color = "#ffcf2a", shape = {"disc", {0, 0.3, 0}, 0.4, true}, radial = "reach",
		exp = {0.5, 0.5}, size = {2.5, 2.5}})),
})
register("hearten_recipient", {
	single(4, lit({at = "target", color = "#ffcf2a", shape = {"disc", {0, 0.1, 0}, 0.4, false},
		vel = {{0, 1.5, 0}, {0, 2.2, 0}}, exp = {0.6, 0.8}, size = {2, 2.5}})),
})
-- Haven: an ivory ring to frame.reach and rising gold, then two motes on
-- each of the status' ticks.
register("haven", {
	single(40, lit({color = "#ffe680", shape = {"disc", {0, 0.3, 0}, 0.5, true}, radial = "reach",
		exp = {0.7, 0.7}, size = {3, 3}})),
	spawner(24, 0.3, lit({color = "#ffcf2a", shape = {"disc", {0, 0.1, 0}, 1, false},
		vel = {{0, 2, 0}, {0, 3.5, 0}}, exp = {0.8, 1}, size = {2, 3}})),
})
register("haven_tick", {
	single(2, lit({at = "target", color = "#ffe680", shape = {"disc", {0, 0.8, 0}, 0.35, false},
		vel = {{0, 1, 0}, {0, 1.5, 0}}, exp = {0.6, 0.8}, size = {2, 2.5}})),
})

-- Priest, Reckoning. The priest's symbols (Round 66, the user's picks of
-- 2026-10-28): a hammer for Smite and Final Word, a book for Censure. Both
-- textures are ivory and gold already, so they carry no tint (a textured
-- emitter ignores `color`, particles.lua texture()); lit() adds them with
-- glow 14 like every skill light.
local HAMMER = "grug_core_fx_hammer.png"
local BOOK = "grug_core_fx_book.png"

-- The hammer falls straight down head first (the texture draws the head at
-- the bottom): one particle from `top` metres over the target's feet that
-- lands after `fall` seconds with the face of its head at `foot`. The face
-- sits HAMMER_FACE metres per size unit under the particle's centre (the
-- texture's lowest row, 26 of 64 pixels under the middle; size 1 = 0.1 m).
-- No fade, so the hammer lands whole; it vanishes as it lands.
local HAMMER_FACE = 0.04
local function hammer(size, top, foot, fall)
	local speed = round3((top - foot - HAMMER_FACE * size) / fall)
	return single(1, lit({at = "target", tex = HAMMER, fade = false,
		shape = {"box", {0, top, 0}, {0, top, 0}}, vel = {{0, -speed, 0}, {0, -speed, 0}},
		exp = {fall, fall}, size = {size, size}}))
end

-- Smite, the basic attack, a small Final Word (the user, 2026-10-21; the
-- hammer since Round 66): the hammer (size 7) falls from 3.2 m onto the
-- target in 0.15 s, then a small gold ring of eight springs out at its feet
-- (about 1 m; `after` the fall, one server step of granularity). The damage
-- stays instant. Single particles, no spawner: it plays about once a second.
local SMITE_FALL = 0.15
register("smite_hit", {
	hammer(7, 3.2, 0.15, SMITE_FALL),
	single(8, lit({at = "target", color = "#ffb800", shape = {"disc", {0, 0.15, 0}, 0.3, true},
		radial = {3, 3.5}, exp = {0.25, 0.3}, size = {2.5, 2.5}, after = SMITE_FALL})),
})
-- Rebuke: a gold line from the priest's hand (frame.from) to the target's
-- body (frame.to).
register("rebuke", {
	spawner(14, 0.08, lit({color = "#ffb800", shape = {"line", "frame"},
		vel = {{-0.2, -0.2, -0.2}, {0.2, 0.2, 0.2}}, exp = {0.12, 0.18}, size = {2, 3}})),
})
-- Censure: a gold warning ring, the book (size 16; a falling seal of light
-- before Round 66) falling from frame.height in the delay, a gold ring to
-- the radius.
register("censure_warning", warning_ring("#ffb800"), {reach = 3, time = 0.75})
register("censure_fall", function(frame)
	local height, life = frame.height or 6, frame.time or 0.75
	local fall, after = fall_time(height, life, CENSURE_FALL_SPEED)
	return {single(1, lit({at = "target", tex = BOOK, fade = false, after = after,
		shape = {"box", {0, height, 0}, {0, height, 0}},
		vel = {{0, -height / fall, 0}, {0, -height / fall, 0}}, exp = {fall, fall},
		size = {16, 16}}))}
end, {reach = 3, time = 0.75, height = 6})
register("censure_impact", {
	single(32, lit({at = "target", color = "#ffb800", shape = {"disc", {0, 0.2, 0}, 0.3, true},
		radial = "reach", exp = {0.3, 0.3}, size = {3, 3}})),
})
-- Final Word: a white column falls onto the target with the hammer (size
-- 12) inside it, both from 7 m in the column's 0.1 s, and a gold ring bursts.
-- The column gave one of its 26 motes to the hammer (Round 66), so the
-- effect keeps its 46 particles.
register("final_word", {
	spawner(25, 0.1, lit({at = "target", color = "#fff0a8", shape = {"line", {0, 7, 0}, {0, 0.2, 0}},
		exp = {0.2, 0.3}, size = {4, 5}})),
	spawner(20, 0.05, lit({at = "target", color = "#ffb800", shape = {"disc", {0, 0.15, 0}, 0.4, true},
		radial = {5, 6}, exp = {0.25, 0.35}, size = {2.5, 3}})),
	hammer(12, 7, 0.2, 0.1),
})

-- Scout, Quarry. Split Shot: a few splinters along frame.from (the struck
-- target) to frame.to (one secondary), once per secondary.
register("split_shot_splinter", {
	single(5, plain({color = "#c8a878", shape = {"line", "frame"},
		vel = {{-0.3, 0, -0.3}, {0.3, 0.5, 0.3}}, exp = {0.25, 0.3}, size = {1.5, 2}, glow = 4})),
})
-- Arrowfall: one trail for the volley along the flight, an earth spray where
-- the first arrow lands.
register("arrowfall_trail", {
	spawner(40, "frame", lit({color = "#ffe680", shape = {"line", "frame"},
		vel = {{-0.4, -0.2, -0.4}, {0.4, 0.4, 0.4}}, exp = {0.3, 0.45}, size = {1.5, 2.2}})),
})
register("arrowfall_impact", {
	spawner(24, 0.08, plain({at = "target", color = "#b89a68", shape = {"sphere", {0, 0.5, 0}, 0.3, false},
		vel = {{-3, 1, -3}, {3, 5, 3}}, acc = {0, -10, 0}, exp = {0.4, 0.7}, size = {1.5, 2.5},
		glow = 2})),
})

-- Scout, Veil. Parry: silver sparks off the blade in front.
register("parry", {
	single(8, lit({color = "#e4e8ff", shape = {"box", {0.6, 1.2, -0.1}, {0.7, 1.4, 0.1}},
		vel = {{-1, -0.5, -2}, {1, 2, 2}}, exp = {0.15, 0.25}, size = {1.2, 1.8}})),
})
-- Flourish: a violet slash across the cone in front.
register("flourish", {
	spawner(18, 0.1, lit({color = "#9a66ff", shape = {"line", {1.5, 1.2, 1.5}, {1.5, 1, -1.5}},
		exp = {0.25, 0.35}, size = {2.5, 3.5}})),
})
-- Close Dance: sinking smoke and silver glints on the cast, two glints on
-- each landed blade swing while it runs.
register("close_dance", {
	spawner(20, 0.15, plain({color = "#5a4a9a", shape = {"disc", {0, 0.3, 0}, 0.6, false},
		radial = {1.5, 2.5}, acc = {0, -0.5, 0}, exp = {0.6, 0.9}, size = {4, 6}, glow = 2})),
	single(6, lit({color = "#e4e8ff", shape = {"disc", {0, 0.4, 0}, 0.6, false},
		vel = {{0, 1.5, 0}, {0, 2.5, 0}}, exp = {0.3, 0.45}, size = {1.2, 1.6}})),
})
register("close_dance_swing", {
	single(2, lit({at = "target", color = "#e4e8ff", shape = {"sphere", {0, 1.1, 0}, 0.15, false},
		vel = {{-1.5, 0, -1.5}, {1.5, 1.5, 1.5}}, exp = {0.15, 0.2}, size = {1.2, 1.6}})),
})

------------------------------------------------------------------------------
-- Bosses and mob specials (Round 40 PM): the `boss` and `mob` cards of the
-- accepted catalogue, played from grug_mobs. Looks the catalogue keeps
-- ("stays", "keep the wind-up") or lists as unchanged are moved here with
-- today's numbers and textures (fade = false), so grug_particle_scale
-- reaches them too.
------------------------------------------------------------------------------

-- The kings' and Generals' signature (bosses.lua, a 2 s wind-up). Shatter:
-- an exact ring of stone dust on the blast radius (frame.reach) at the
-- king's feet, each mote living the whole wind-up (frame.time) ...
register("king_windup_ring", function(frame)
	local life = frame.time or 2
	return {single(40, plain({at = "target", color = "#b0a090", fade = false,
		shape = {"disc", {0, 0.1, 0}, frame.reach or 6, true}, vel = {{0, 0.1, 0}, {0, 0.1, 0}},
		exp = {life, life}, size = {3.5, 3.5}, glow = 4}))}
end, {reach = 6, time = 2})

-- ... then a ring of dust bursting out along the ground to the radius
-- (frame.reach; 17 m/s in the catalogue reaches 6.4 m) and thrown chunks.
register("king_shatter", {
	single(48, plain({at = "target", color = "#b0a090", shape = {"disc", {0, 0.2, 0}, 0.6, true},
		radial = "reach", exp = {0.34, 0.34}, size = {3.5, 3.5}, glow = 0})),
	spawner(12, 0.05, {at = "target", tex = "grug_mobs_rock.png",
		shape = {"sphere", {0, 0.3, 0}, 1, false}, vel = {{-3, 4, -3}, {3, 7, 3}},
		acc = {0, -12, 0}, exp = {0.7, 0.9}, size = {3, 4}, glow = 0}),
})

-- Cleave hits a 120 degree cone (60 degrees either side of the facing) out
-- to its radius (frame.reach, 6 m). Its wind-up: red motes rise across the
-- cone, one 1 s spawner set per wind-up second; a spawner's box stays
-- world-aligned, so three squares at 0.58 of the radius, at -40, 0 and +40
-- degrees, cover the sector whatever the facing. On the hit a red arc
-- sweeps across the cone at its radius: three 40 degree chords at once.
local CLEAVE_ANGLES = {-40, 0, 40}
register("king_cleave_windup", function(frame)
	local reach = frame.reach or 6
	local r, half = reach * 0.58, reach * 0.29
	local list = {}
	for index, degrees in ipairs(CLEAVE_ANGLES) do
		local a = math.rad(degrees)
		local x, z = r * math.cos(a), r * math.sin(a)
		list[index] = spawner(index == 2 and 6 or 5, 1, lit({color = "#ff2a2a",
			shape = {"box", {x - half, 0.1, z - half}, {x + half, 0.3, z + half}},
			vel = {{0, 0.4, 0}, {0, 1, 0}}, exp = {0.6, 0.9}, size = {3, 4}}))
	end
	return list
end, {reach = 6})
register("king_cleave", function(frame)
	local reach = frame.reach or 6
	local list = {}
	for index, degrees in ipairs({-60, -20, 20}) do
		local a, b = math.rad(degrees), math.rad(degrees + 40)
		list[index] = spawner(10, 0.12, lit({color = "#ff2a2a",
			shape = {"line", {reach * math.cos(a), 1.2, reach * math.sin(a)},
				{reach * math.cos(b), 1, reach * math.sin(b)}},
			exp = {0.3, 0.4}, size = {3.5, 4.5}}))
	end
	return list
end, {reach = 6})

-- The other kits' wind-up: motes in the kit's colour (frame.color, bosses.lua
-- KIT_COLORS) rise around the king, one 1 s spawner per wind-up second ...
register("king_aura", {
	spawner(20, 1, lit({color = "#ffb52a", shape = {"disc", {0, 0.2, 0}, 1, false},
		vel = {{0, 0.8, 0}, {0, 1.6, 0}}, exp = {0.7, 0.9}, size = {2.5, 3}})),
})

-- ... and the resolve: a rise in the kit's colour on each creature it
-- touched (a rallied guard, the regrowing troll, a summoned raider).
register("king_resolve", {
	spawner(12, 0.1, lit({at = "target", color = "#ffb52a", shape = {"disc", {0, 0.1, 0}, 0.6, false},
		vel = {{0, 1.5, 0}, {0, 2.5, 0}}, exp = {0.6, 0.8}, size = {2.5, 3}})),
})

-- Every elite's and rare's wind-up (telegraph.lua): the orange burst of
-- Round 40, lit since 0.54.1 ...
register("elite_windup", {
	spawner(24, 0.4, lit({color = "#ff5a1e", fade = false,
		shape = {"box", {-0.7, 0.2, -0.7}, {0.7, 1.8, 0.7}}, vel = {{-0.5, 1, -0.5}, {0.5, 3, 0.5}},
		exp = {0.3, 0.7}, size = {2.5, 4}})),
})

-- ... and the cone hit: an orange arc sweeps across the 90 degree cone at
-- the elite's reach (frame.reach; the catalogue's 3 m and +-2.6 m).
register("elite_cone", function(frame)
	local reach = frame.reach or 3
	local half = reach * 2.6 / 3
	return {spawner(20, 0.12, lit({color = "#ff5a12",
		shape = {"line", {reach, 1.1, -half}, {reach, 1, half}}, exp = {0.3, 0.4},
		size = {3, 4}}))}
end, {reach = 3})

-- The dragons (boss_dragons.lua). Breath wind-up: glowing motes on a shell
-- gather into the breath's launch point (caster) and vanish there; frost or
-- fire by frame.color.
register("breath_windup", {
	spawner(20, 1, lit({color = "#4cc3ff", shape = {"sphere", {0, 0, 0}, 1.6, true},
		attract = {origin = {0, 0, 0}, strength = 1.5, kill = true}, exp = {0.7, 0.9},
		size = {2.5, 3.5}})),
})

-- The breath's muzzle burst (54 motes), frost or fire.
-- The frost one stays plain: the snow texture is opaque, so added it would
-- clip to white squares by day.
local function breath_burst(tex, glows)
	local def = {tex = tex, fade = false, shape = {"box", {-2, 0, -2}, {2, 3, 2}},
		vel = {{-3, 0.5, -3}, {3, 5, 3}}, exp = {0.4, 1.6}, size = {2, 6}, glow = 10}
	return {spawner(54, 0.35, glows and lit(def) or def)}
end
register("breath_burst_rime", breath_burst("default_snow.png^[colorize:#8ee8ff:120", false))
register("breath_burst_scorch", breath_burst("default_item_smoke.png^[colorize:#ff7338:210", true))

-- A breath bolt's trail: one mote per call at the bolt (caster); the bolt
-- plays it up to 12 times (boss_dragons.lua TUNING.trail_particles, under
-- the scale), frost or fire by frame.color.
register("breath_trail", {
	single(1, lit({color = "#4cc3ff", shape = {"box", {0, 0, 0}, {0, 0, 0}},
		vel = {{-0.3, -0.3, -0.3}, {0.3, 0.3, 0.3}}, exp = {0.3, 0.5}, size = {3, 4}})),
})

-- A breath bolt's ground patch (rime or scorch); the rime stays plain (the
-- opaque snow texture).
register("dragon_patch_rime", {
	spawner(36, 0.25, {tex = "default_snow.png^[colorize:#8ee8ff:120", fade = false,
		shape = {"box", {-1, 0, -1}, {1, 0.5, 1}}, vel = {{-1, 0.2, -1}, {1, 1.5, 1}},
		exp = {0.4, 1.2}, size = {1.5, 3.5}, glow = 8}),
})
register("dragon_patch_scorch", {
	spawner(36, 0.25, lit({tex = "default_item_smoke.png^[colorize:#ff5a20:210", fade = false,
		shape = {"box", {-1, 0, -1}, {1, 0.5, 1}}, vel = {{-1, 0.2, -1}, {1, 1.5, 1}},
		exp = {0.4, 1.2}, size = {1.5, 3.5}})),
})

-- Stormscale's lightning: the warning ring (32 motes on the exact
-- circle of frame.reach for the wind-up, frame.time) ...
register("lightning_ring", function(frame)
	local life = frame.time or 1.5
	return {single(32, lit({at = "target", tex = "grug_mobs_rock.png^[colorize:#fff27a:230",
		fade = false, shape = {"disc", {0, 0.1, 0}, frame.reach or 2, true}, exp = {life, life},
		size = {3, 3}}))}
end, {reach = 2, time = 1.5})

-- ... and the strike: a white-yellow column drops from 8 m onto the spot,
-- with a ground burst.
register("lightning_strike", {
	spawner(24, 0.08, lit({at = "target", color = "#ffffff", shape = {"line", {0, 8, 0}, {0, 0.2, 0}},
		exp = {0.15, 0.25}, size = {4, 5}})),
	spawner(48, 0.05, lit({at = "target", color = "#ffe83a", shape = {"disc", {0, 0.2, 0}, 0.4, true},
		radial = {6, 7}, exp = {0.3, 0.4}, size = {2.5, 3.5}})),
})

-- The wing gust: the warning ring at its reach (frame.reach) for the whole
-- wind-up (frame.time), kept ...
register("gust_windup", function(frame)
	local life = frame.time or 1.25
	return {single(40, {at = "target", tex = "default_item_smoke.png^[colorize:#d8eef4:150",
		fade = false, shape = {"disc", {0, 0.2, 0}, frame.reach or 8, true},
		vel = {{0, 0.3, 0}, {0, 0.3, 0}}, exp = {life, life}, size = {4, 4}, glow = 6})}
end, {reach = 8, time = 1.25})

-- ... and on release a pale ring blowing outward to the reach (frame.reach;
-- 18 m/s in the catalogue reaches 8 m).
register("gust_release", {
	single(48, plain({at = "target", color = "#d8eef4", shape = {"disc", {0, 0.5, 0}, 1, true},
		radial = "reach", exp = {0.39, 0.39}, size = {3.5, 3.5}, glow = 6})),
})

-- The take-off dust (plain) and the dive's wind-up (lit since 0.54.1).
register("dragon_takeoff", {
	spawner(48, 0.4, {tex = "default_item_smoke.png^[colorize:#d8eef4:130", fade = false,
		shape = {"box", {-4, 0, -4}, {4, 3, 4}}, vel = {{-3, 0.5, -3}, {3, 5, 3}},
		exp = {0.4, 1.6}, size = {2, 6}, glow = 3}),
})
register("dive_windup", {
	spawner(80, 1, lit({tex = "default_item_smoke.png^[colorize:#ffd24a:190", fade = false,
		shape = {"box", {-5, 0, -5}, {5, 4, 5}}, vel = {{-3, 0.5, -3}, {3, 5, 3}},
		exp = {0.4, 1.6}, size = {2, 6}})),
})

-- The dive's slam: an exact gold ring out to the slam's reach (frame.reach;
-- 18 m/s in the catalogue reaches 7.1 m) and a dust cloud.
register("dive_slam", {
	single(48, lit({at = "target", color = "#ffb52a", shape = {"disc", {0, 0.2, 0}, 1, true},
		radial = "reach", exp = {0.34, 0.34}, size = {4, 4}})),
	spawner(32, 0.2, plain({at = "target", color = "#a89a80", shape = {"disc", {0, 0.2, 0}, 3, false},
		vel = {{-1, 0.5, -1}, {1, 2, 1}}, exp = {0.8, 1.2}, size = {5, 7}, glow = 0})),
})

-- Enrage at half health: a red burst around the dragon.
register("enrage", {
	spawner(96, 0.5, lit({at = "target", color = "#ff2a2a", shape = {"box", {-7, 0, -7}, {7, 4, 7}},
		vel = {{-3, 0.5, -3}, {3, 5, 3}}, exp = {0.4, 1.6}, size = {2, 6}})),
})

-- A dragon's return warning (bosses.lua): a golden column of 180 motes
-- over 8 s at the lair, played as eight 1 s pieces in a row (frame.piece
-- 1..8: four of 23 and four of 22), so only nearby players receive it.
register("dragon_return", function(frame)
	return {spawner((frame.piece or 1) <= 4 and 23 or 22, 1, lit({
		tex = "default_item_smoke.png^[colorize:#ffd24a:220", fade = false,
		shape = {"box", {-5, 0, -5}, {5, 12, 5}}, vel = {{-1, 2, -1}, {1, 6, 1}},
		exp = {1, 3}, size = {4, 9}}))}
end, {piece = 1})

-- A dark puff where a whelp appears.
register("whelp_arrival", {
	spawner(16, 0.1, plain({at = "target", color = "#40384a", shape = {"sphere", {0, 0.8, 0}, 0.6, false},
		vel = {{-1, 0.5, -1}, {1, 2, 1}}, exp = {0.6, 0.9}, size = {4, 6}, glow = 0})),
})

-- The depth pulse (Round 46 lane DP, grug_mobs/depth_pulse.lua). Its 2 s
-- warning: dark violet motes drawn in to the spot where an arrival will
-- appear, played at 0 s and 1 s (a spawner lives at most 1 s); then a short
-- burst when the body appears, the same burst when an arrival fades. 32
-- particles per arrival, 8 per fade. Glowing, so they read in a dark cave.
register("depth_windup", {
	spawner(12, 1, lit({color = "#7a3cff", fade = false, shape = {"sphere", {0, 0.6, 0}, 1.4, true},
		attract = {origin = {0, 0.6, 0}, strength = 1.2, kill = true}, exp = {0.6, 0.8},
		size = {2, 3}})),
})
register("depth_burst", {
	single(8, lit({color = "#9a5cff", shape = {"sphere", {0, 0.6, 0}, 0.3, false},
		vel = {{-1.5, -0.5, -1.5}, {1.5, 1.5, 1.5}}, exp = {0.4, 0.6}, size = {2.5, 3.5}})),
})

-- The Kraken's drag: bubbles around the dragged player.
register("kraken_drag", {
	spawner(16, 0.1, {at = "target", tex = "mobs_bubble_particle.png",
		shape = {"sphere", {0, 1, 0}, 0.6, false}, vel = {{-0.5, 1, -0.5}, {0.5, 2.5, 0.5}},
		exp = {0.5, 0.8}, size = {2, 3}, glow = 0}),
})

-- Mob specials (verbs.lua and the families). A spider's web: white strands
-- burst at the player's legs and sink.
register("web", {
	single(8, plain({at = "target", color = "#f0f0f0", shape = {"box", {-0.3, 0.2, -0.3}, {0.3, 0.6, 0.3}},
		vel = {{-1, -0.2, -1}, {1, 0.3, 1}}, acc = {0, -1, 0}, exp = {0.7, 0.9}, size = {2, 3},
		glow = 0})),
})

-- Poison: green bubbles rise from the player when poisoned, two on each tick.
local POISON_BUBBLE = "mobs_bubble_particle.png^[multiply:#7ac943"
register("poison", {
	single(6, {at = "target", tex = POISON_BUBBLE, shape = {"disc", {0, 0.8, 0}, 0.4, false},
		vel = {{0, 0.8, 0}, {0, 1.4, 0}}, exp = {0.5, 0.7}, size = {2, 2.5}, glow = 4}),
})
register("poison_tick", {
	single(2, {at = "target", tex = POISON_BUBBLE, shape = {"disc", {0, 0.8, 0}, 0.4, false},
		vel = {{0, 0.8, 0}, {0, 1.4, 0}}, exp = {0.5, 0.7}, size = {2, 2.5}, glow = 4}),
})

-- A pounce or a boar's charge: dust at the take-off (caster) and where it
-- lands (target); each moment plays with its own anchor only.
local POUNCE_DUST = {color = "#b8a27a", mote = true, shape = {"box", {-0.4, 0.05, -0.4}, {0.4, 0.2, 0.4}},
	vel = {{-1.5, 0.4, -1.5}, {1.5, 1.2, 1.5}}, exp = {0.4, 0.6}, size = {3, 4}, glow = 0}
local function copy(def, extra)
	local out = {}
	for key, value in pairs(def) do out[key] = value end
	for key, value in pairs(extra or {}) do out[key] = value end
	return out
end
register("pounce", {
	single(6, copy(POUNCE_DUST)),
	single(6, copy(POUNCE_DUST, {at = "target"})),
})

-- The ambusher breaking cover: a splash, or a dirt burst on land
-- (frame.color).
register("ambush", {
	spawner(14, 0.05, plain({at = "target", color = "#9cc8e0", shape = {"disc", {0, 0.2, 0}, 0.6, false},
		vel = {{-2, 2, -2}, {2, 4, 2}}, acc = {0, -10, 0}, exp = {0.5, 0.7}, size = {2.5, 3.5},
		glow = 0})),
})

-- The ooze's damage aura, on a tick that hurt someone: a few green bubbles
-- pop on the ground within its radius (frame.reach).
register("ooze_aura", function(frame)
	return {single(5, {at = "target", tex = "mobs_bubble_particle.png^[multiply:#6aa83a",
		shape = {"disc", {0, 0.1, 0}, frame.reach or 2, false}, vel = {{0, 0.3, 0}, {0, 0.8, 0}},
		exp = {0.5, 0.7}, size = {2.5, 3.5}, glow = 2})}
end, {reach = 2})

-- The treant's slowing aura, while it slows someone: brown leaves drift
-- down within its 3 m.
register("treant_aura", {
	single(5, plain({at = "target", color = "#7a5a32", shape = {"disc", {0, 3, 0}, 3, false},
		vel = {{-0.3, -0.8, -0.3}, {0.3, -0.5, 0.3}}, exp = {1.8, 2.2}, size = {2.5, 3}, glow = 0})),
})

-- The Oerkki's blink: a violet puff where it leaves (caster) and a smaller
-- one where it arrives (target).
register("oerkki_blink", {
	spawner(12, 0.2, lit({color = "#8a3cff", shape = {"box", {-0.5, 0, -0.5}, {0.5, 1, 0.5}},
		vel = {{-2, 0, -2}, {2, 3, 2}}, exp = {0.3, 0.7}, size = {1.5, 3}})),
	spawner(12, 0.2, lit({at = "target", color = "#8a3cff", fade = false,
		shape = {"box", {-0.4, 0, -0.4}, {0.4, 1.4, 0.4}}, exp = {0.2, 0.5}, size = {1, 2}})),
})

-- The Wisp's blink: pale puffs where it leaves and where it arrives.
local WISP_PUFF = lit({color = "#9fe2ff", shape = {"sphere", {0, 1, 0}, 0.3, false},
	vel = {{-0.8, 0, -0.8}, {0.8, 1, 0.8}}, exp = {0.4, 0.6}, size = {2, 3}})
register("wisp_blink", {
	single(5, copy(WISP_PUFF)),
	single(5, copy(WISP_PUFF, {at = "target"})),
})

-- A mob projectile's impact (caster = the projectile): a small puff tinted
-- per projectile (frame.color, the arrow's `impact`).
register("projectile_impact", {
	single(5, plain({color = "#a08860", shape = {"sphere", {0, 0, 0}, 0.15, false},
		vel = {{-1.5, -0.5, -1.5}, {1.5, 1.5, 1.5}}, acc = {0, -8, 0}, exp = {0.3, 0.45},
		size = {1.5, 2}, glow = 0})),
})

-- Round 40's looks moved onto the helper: the Bog Witch's hex bottle (lit since 0.54.1) and the
-- Rift Spawn's burst.
register("hex_bottle", {
	spawner(16, 0.25, lit({at = "target", color = "#9a3cff", fade = false,
		shape = {"box", {-0.4, 0, -0.4}, {0.4, 1.4, 0.4}}, exp = {0.2, 0.6}, size = {1, 2.5}})),
})
register("rift_spawn_burst", {
	spawner(32, 0.25, {tex = "mobs_tnt_smoke.png^[colorize:#6d36b5:70", fade = false,
		shape = {"box", {-0.5, 0, -0.5}, {0.5, 1.5, 0.5}}, vel = {{-3, 0, -3}, {3, 5, 3}},
		exp = {0.3, 0.8}, size = {2, 5}, glow = 5}),
})

-- The rift's dark motes (Round 36, on the helper since Round 81 MOBRUN,
-- MOB3-03: 1 s spawners, grug_particle_scale), its own texture with its
-- look. The crack: one spawner per stretch of it every second while a
-- player is near (rift.lua), caster = the stretch's corner, frame.size its
-- {x, z} extent, frame.n the motes of that second (rift_core.lua's rate).
local RIFT_MOTE = "grug_mobs_rift_particle.png"
register("rift_crack", function(frame)
	local size = frame.size or {8, 1}
	return {spawner(math.max(1, math.min(128, frame.n or 4)), 1, {tex = RIFT_MOTE, fade = false,
		shape = {"box", {0, 0, 0}, {size[1], 0.4, size[2]}},
		vel = {{-0.15, 0.4, -0.15}, {0.15, 1.1, 0.15}}, exp = {2, 3}, size = {1.5, 3.5}, glow = 3})}
end)

-- The rift boss: a burst of motes rising in a box of half-width r round it.
local function rift_burst(n, time, r, after)
	return spawner(n, time, {tex = RIFT_MOTE, fade = false, after = after,
		shape = {"box", {-r, 0, -r}, {r, 1.5, r}}, vel = {{-1, 0.5, -1}, {1, 2.5, 1}},
		exp = {0.5, 1.2}, size = {2, 4}, glow = 6})
end
-- The void pulse's 2 s wind-up as two 1 s pieces, then the pulse itself.
register("rift_pulse_windup", {rift_burst(15, 1, 1.5), rift_burst(15, 1, 1.5, 1)})
register("rift_pulse", {rift_burst(40, 0.4, 6)})
-- The boss rising from the rift: 1.5 s as a 1 s and a 0.5 s piece.
register("rift_rise", {rift_burst(40, 1, 2), rift_burst(20, 0.5, 2, 1)})

-- The arena "Breach Road"'s two cold hearths (Round 85 lane BUILD; the
-- draft's recipe, tools/r84_arena_draft/smoke.py): one 1 s spawner per
-- hearth every second (grug_mapgen/breach_smoke.lua), caster = the puffs'
-- origin. The draft's tint and 64 % start opacity, on the white mote with
-- the plain blend (the game's smoke look, the user 2026-10-21; the draft
-- drew it on the shipped smoke puff); its drift east and a little north. Three puffs a second that live 3 s (the
-- helper's longest; the draft's 5.5 s at two a second) keep at most 9 live
-- per hearth, 18 for the pair, inside the draft's 22; the faster rise
-- (2.6-3.2 instead of 2.2 nodes/s) still carries them past the piers. The
-- sizes are random within the draft's growth (0.9 -> 3.4 nodes), not tweened.
register("breach_hearth_smoke", {
	spawner(3, 1, plain({color = "#b9b4ae^[opacity:163",
		shape = {"box", {-0.13, 0, -0.13}, {0.13, 0, 0.13}},
		vel = {{0.46, 2.6, 0.06}, {0.64, 3.2, 0.24}}, exp = {3, 3}, size = {9, 24}})),
})

-- A boss's charge line (Round 89.2, grug_mobs/boss_kit.lua kit_charge): the
-- line the body will travel, on the floor for the curl (frame.time, at most
-- 3 s). One call per rail and per stretch of one floor height
-- (frame.from..frame.to, world positions a little above the floor), frame.n
-- motes evenly along it, at most 128 (the kit spaces them 0.6 nodes apart:
-- two rails of a 40-node line are about 140 motes, alive for the curl only).
register("boss_charge_line", function(frame)
	local life = math.max(0.1, math.min(3, frame.time or 2))
	return {single(math.max(1, math.min(128, frame.n or 2)), lit({color = "#ff6a1a",
		fade = false, shape = {"line", "frame"}, exp = {life, life}, size = {3, 3}}))}
end, {time = 2, n = 8, from = {x = 0, y = 0, z = 0}, to = {x = 4, y = 0, z = 0}})

-- Flintback's rockfall (Round 89.2 FLINT, grug_mobs/flintback.lua): a rock from
-- frame.height (at most 6 m) over a marked spot, falling straight for
-- frame.time (the last part of the ring's warning) so that it lands with the
-- ring's hit, then a few chips on the floor. One call per ring, three or four
-- rings a skill: 9 particles each.
register("flintback_rockfall", function(frame)
	local life = math.max(0.1, math.min(1, frame.time or 0.4))
	local height = math.min(frame.height or 5, 6)
	return {
		single(1, plain({at = "target", tex = "grug_mobs_rock.png",
			shape = {"box", {0, height, 0}, {0, height, 0}},
			vel = {{0, -height / life, 0}, {0, -height / life, 0}}, exp = {life, life},
			size = {9, 11}, glow = 0})),
		spawner(8, 0.05, plain({at = "target", tex = "grug_mobs_rock.png", after = life,
			shape = {"disc", {0, 0.2, 0}, 0.4, false}, vel = {{-2, 2, -2}, {2, 4, 2}},
			acc = {0, -12, 0}, exp = {0.4, 0.6}, size = {2.5, 3.5}, glow = 0})),
	}
end, {time = 0.4, height = 5})

-- Duewarden's press (Round 89.2 DUE, grug_mobs/duewarden.lua), at each of the
-- press's two eyes (caster = the eye's sight point, the open cell before the
-- lamp). The flare for the 4 s of the call: a 1 s spawner whose motes stay
-- up to 3 s. The heat at its end: a fan of hot motes thrown from the eye
-- into the hall along frame.dir (the press's facing, an axis; the fan's
-- side spread on the other axis), removed where they meet a node, so the
-- columns throw a shadow (`collide`). 24 + 96 per eye, 240 for the press,
-- over about 5 s, never two presses at once.
register("boss_press_flare", {
	spawner(24, 1, lit({color = "#ffb040", shape = {"sphere", {0, 0, 0}, 0.3},
		vel = {{-0.15, -0.1, -0.15}, {0.15, 0.25, 0.15}}, exp = {2.5, 3}, size = {5, 8}})),
})
register("boss_press_heat", function(frame)
	local d = frame.dir or {x = 0, z = 1}
	-- Forward 8..13 nodes/s, sideways up to 10: the world box of that fan.
	local f0, f1, side = 8, 13, 10
	local function range(forward, across)
		local a, b = forward * f0, forward * f1
		local s = math.abs(across) * side
		return math.min(a, b) - s, math.max(a, b) + s
	end
	local x0, x1 = range(d.x, d.z)
	local z0, z1 = range(d.z, d.x)
	return {spawner(96, 0.6, lit({color = "#ff6a24", shape = {"box", {-0.2, -0.3, -0.2}, {0.2, 0.3, 0.2}},
		vel = {{x0, -0.6, z0}, {x1, 0.6, z1}}, exp = {1.4, 2.2}, size = {4, 7}, collide = true}))}
end, {dir = {x = 0, y = 0, z = 1}})

-- Yokehorn, the Nether's boss (Round 91 BOSS, grug_mobs/yokehorn.lua; the boss
-- design's §1.6: under 250 alive at the peak, every warning readable without
-- them). caster = a feet or floor position, dir = his facing where it matters.
-- The sweep's arc: the front 120 degrees at frame.reach (his reach, at most 8)
-- on the floor for the 1.5 s wind-up, six chords of five motes: 30.
register("yokehorn_sweep_arc", function(frame)
	local r = math.max(1, math.min(8, frame.reach or 5))
	local out = {}
	for i = 0, 5 do
		local a0, a1 = math.rad(-60 + 20 * i), math.rad(-40 + 20 * i)
		out[#out + 1] = single(5, lit({color = "#ff4a1a", fade = false,
			shape = {"line", {r * math.cos(a0), 0.1, r * math.sin(a0)},
				{r * math.cos(a1), 0.1, r * math.sin(a1)}},
			exp = {1.5, 1.5}, size = {3, 3}}))
	end
	return out
end, {reach = 5})
-- The yoke's furrow (caster-free: frame.from..frame.to along its middle): a line of
-- motes for 3 s, played three times over its 8 s life, so a player who never received the
-- furrow's map blocks still sees it (the design's 4.6); at most 50 (a 40-node line).
register("yokehorn_furrow", function(frame)
	local n = 8
	if frame.from and frame.to then
		local dx, dz = frame.to.x - frame.from.x, frame.to.z - frame.from.z
		n = math.max(2, math.min(50, math.ceil(math.sqrt(dx * dx + dz * dz) / 0.8) + 1))
	end
	return {single(n, lit({color = "#ff2a3a", shape = {"line", "frame"},
		vel = {{0, 0.1, 0}, {0, 0.3, 0}}, exp = {3, 3}, size = {3, 4}}))}
end, {from = {x = 0, y = 0, z = 0}, to = {x = 20, y = 0, z = 0}})
-- The column he climbs out of (caster = its foot, the pool's lava row): 40 a
-- second, played once a second for the 3 s of the rise, each mote 1-1.6 s.
register("yokehorn_column", {
	spawner(40, 1, lit({color = "#ff3a20", shape = {"box", {-1.5, 0, -1.5}, {1.5, 9, 1.5}},
		vel = {{-0.2, 1.5, -0.2}, {0.2, 3, 0.2}}, exp = {1, 1.6}, size = {3, 5}})),
})
-- The lake heaves beside the rim (caster = the lava's surface where he breaches):
-- 20 a second, played twice for the 2 s warning, 40 in all.
register("yokehorn_heave", {
	spawner(20, 1, lit({color = "#ff5a1a", shape = {"disc", {0, 0.2, 0}, 1.6, false},
		vel = {{-0.4, 1.5, -0.4}, {0.4, 3.5, 0.4}}, acc = {0, -4, 0}, exp = {0.8, 1.4},
		size = {4, 7}})),
})
-- The breach's slam (caster = his feet where he comes up): 24 thrown outward.
register("yokehorn_breach", {
	single(24, lit({color = "#ff4020", shape = {"disc", {0, 0.3, 0}, 0.8, true},
		radial = {5, 8}, vel = {{0, 1, 0}, {0, 3, 0}}, acc = {0, -6, 0}, exp = {0.6, 1},
		size = {4, 6}})),
})
-- A Bailiff climbs out of the lake onto a shelf (caster = its feet): 12.
register("yokehorn_bailiff_climb", {
	single(12, lit({color = "#ff4a1a", shape = {"disc", {0, 0.2, 0}, 0.6, false},
		vel = {{-0.6, 2, -0.6}, {0.6, 4, 0.6}}, acc = {0, -8, 0}, exp = {0.6, 1},
		size = {3, 5}})),
})
-- The pour's lava falls at its carrier's feet (caster = the feet): 10 falling.
register("yokehorn_pour", {
	single(10, lit({color = "#ff2a2a", shape = {"box", {-0.4, 3, -0.4}, {0.4, 4, 0.4}},
		vel = {{0, -8, 0}, {0, -6, 0}}, exp = {0.5, 0.6}, size = {4, 6}})),
})
