--
-- Auditor Nemm (Round 72; his own file, body and skills since Round 89.2,
-- round89.2-plan.md §3 "Auditor Nemm"): the boss of The Second Shift, the level 40-69
-- Expedition (docs/design/expeditions.md §14). grug_expeditions places him by his
-- template's boss marker, as an elite at the run's level; he stands in his court until
-- someone comes, sees the whole court, drops nothing (the reward room pays) and fights
-- at range as before (ruling 8): the raider's ranged loadout and numbers, the arrow
-- now a glowing brand hurled from his iron.
--
-- His body is the Ledger Clerk (grug_mobs.boss_bodies.auditor_nemm, no elite tint).
-- His skills run on the boss kit (boss_kit.lua), one at a time, with the Expedition's
-- answers (grug_mobs.expedition_*, grug_expeditions boss_skills.lua and traps.lua):
--
--   marked spot  every MARK_EVERY s: his current target's floor position, the floor
--                trap's ring now and its hit 1.5 s later (expedition_mark), as since
--                Round 72; no warning line, the ring is the warning. He keeps shooting,
--                his shot clock untouched (the kit restarts it after the other skills).
--   wage brand   every WAGE_EVERY s: a player of his fight who is not his current
--                target carries a mark for WAGE_TIME s (expedition_mark_player), named
--                in the warning line; then it bursts at the carrier's feet on everyone
--                within WAGE_RADIUS, WAGE_SHARE each, WAGE_ALONE for a carrier who got
--                away from the others. Skipped with nobody but his target. He holds
--                for the clip's wind-up and then keeps shooting.
--   shift change once at half health: the warning line, then two Buried Miners
--                (normal tier, the run's level) join his fight from the auditors'
--                galleries (the template's places SHIFT_PLACES, expedition_add).
--   the elite wind-up stays with today's numbers (telegraph.lua), under the same
--                one-at-a-time rule.
--
-- A reset, an evade, his death or his removal takes back what his skills left: the
-- pending marked spot, the mark, the miners (expedition_clear). Outside an Expedition
-- the calls are absent and he fights his target alone with no skill but the wind-up.
--

-- The numbers (first values for the user's test, round89.2-plan.md §3).
local MARK_EVERY = 12 -- s between two marked spots (Round 72)
local WAGE_EVERY, WAGE_FIRST = 20, 20 -- s
local WAGE_TIME = 4 -- s the mark lies on its carrier before it bursts
local WAGE_RADIUS = 3 -- nodes
local WAGE_SHARE, WAGE_ALONE = 0.45, 0.25 -- of the run level's neutral pool
local WAGE_WINDUP = 1.2 -- s he holds with his iron raised (the clip's held pose)
local SHIFT_AT = 0.5 -- of his health
local SHIFT_WINDUP = 2 -- s he rings the bell before the miners come
local SHIFT_MINER = "grug_mobs:zombie" -- the Buried Miner (names.json)
local SHIFT_PLACES = {"shift_miner_west", "shift_miner_south"} -- second_shift.py MINER_PLACES

local WAGE_LINE = "Auditor Nemm stares intensely at %s." -- the user's line
local SHIFT_LINE = "Auditor Nemm rings the shift bell."

local body = grug_mobs.boss_bodies.auditor_nemm

-- A body clip as the kit plays it.
local function kit_clip(name)
	local c = body.clips[name]
	return {x = c.frames.x, y = c.frames.y, speed = c.speed, loop = c.loop}
end
local MARK_CLIP, WAGE_CLIP, SHIFT_CLIP = kit_clip("marked_spot"), kit_clip("wage_brand"),
	kit_clip("shift_change")
-- The marked spot's clip, played once while he goes on fighting.
local MARK_CLIP_S = (MARK_CLIP.y - MARK_CLIP.x) / MARK_CLIP.speed

-- The brand he hurls: the raider's arrow's flight, a glowing gold mote (shipped art).
grug_mobs.register_simple_arrow("grug_mobs:nemm_brand", {
	label = "a glowing brand",
	texture = "grug_core_mote.png^[multiply:#ffb040",
	velocity = 16,
	size = {x = 0.5, y = 0.5},
	glow = 14,
	lifetime = 4,
	impact = "#ffb43c", -- gold sparks
})

local function copy(t)
	local out = {}
	for k, v in pairs(t) do out[k] = type(v) == "table" and copy(v) or v end
	return out
end

local nemm = {
	description = "Auditor Nemm",
	_grug_voice = "skeleton",
	clock = "any",
	type = "monster",
	-- HP/damage/XP/armor: engine-owned (levels.lua), his elite's HP times the factor.
	-- x14 from Round 73 BOSSHP, x9 since Round 89.2 (the skills carry the fight now).
	_grug_hp_scale = 9,

	-- The Skeleton Raider's ranged fight, unchanged (skeleton_raider.lua; ruling 8).
	reach = 3,
	attack_type = "dogshoot",
	attack_players = true,
	group_attack = true,
	pathfinding = 1,
	arrow = "grug_mobs:nemm_brand",
	arrow_override = grug_mobs.stamp_arrow_damage,
	shoot_interval = 2.5,
	-- The shot leaves the middle of his box (2.8 nodes tall at the elite size, the
	-- raider's 2.77) and homes on its target: the raider's lift.
	shoot_offset = 1.5,
	dogshoot_switch = 1,
	walk_velocity = 1,
	run_velocity = 4.0,
	_grug_soft_deaggro = false,
	jump = true,
	jump_height = 4,
	stepheight = 1.1,
	fear_height = 6,
	view_range = 20, -- he sees the whole court
	walk_chance = 0, -- he stands in his court until someone comes

	visual = "mesh",
	mesh = body.mesh,
	textures = {copy(body.textures)},
	visual_size = copy(body.visual_size),
	collisionbox = copy(body.collisionbox),
	selectionbox = copy(body.selectionbox),
	animation = copy(body.animation),
	makes_footstep_sound = true,

	drops = {},
	water_damage = 0,
	lava_damage = 4,
	light_damage = 0,
}

-- The players of his fight: the Expedition's answer, else his player target.
local function fight_players(self)
	local list = grug_mobs.expedition_fight_players and grug_mobs.expedition_fight_players(self)
	if list then return list end
	local target = self.attack
	return target and core.is_player(target) and {target} or {}
end

local function marked_spot()
	return {
		id = "marked_spot", every = MARK_EVERY, hold = false,
		start = function(self, s)
			local target = self.attack
			if not (grug_mobs.expedition_mark and target and core.is_player(target)) then
				return false
			end
			local name = target:get_player_name()
			for _, player in ipairs(s.players) do
				if player:get_player_name() == name then
					s.at = target:get_pos()
					return
				end
			end
			return false
		end,
		fire = function(self, s)
			local t = self.temp
			t.grug_nemm_mark = grug_mobs.expedition_mark(self, s.at)
			-- No wind-up and no hold: the clip plays over his ordinary fight.
			grug_mobs.kit_clip(self, MARK_CLIP)
			s.left = MARK_CLIP_S
		end,
		step = function(self, s, dtime)
			s.left = s.left - dtime
			if s.left > 0 then return false end
			-- The kit restarts the swing and shot clocks after a use; this one never
			-- paused him, so his own step below gives them back (the coordinator's
			-- ruling: his ranged fight keeps today's rhythm).
			self.temp.grug_nemm_clocks = {self.timer, self.punch_timer}
			return true
		end,
	}
end

local function wage_brand()
	return {
		id = "wage_brand", every = WAGE_EVERY, first = WAGE_FIRST,
		windup = WAGE_WINDUP, clip = WAGE_CLIP, hold = false, needs_target = true,
		start = function(self, s)
			if not grug_mobs.expedition_mark_player then return false end
			local target = self.attack
			local current = target and core.is_player(target) and target:get_player_name()
			local others = {}
			for _, player in ipairs(s.players) do
				if player:get_player_name() ~= current then others[#others + 1] = player end
			end
			if #others == 0 then return false end
			local carrier = others[math.random(#others)]
			s.mark = grug_mobs.expedition_mark_player(self, carrier, {time = WAGE_TIME,
				radius = WAGE_RADIUS, share = WAGE_SHARE, alone_share = WAGE_ALONE,
				label = "Wage brand", landed = function() s.burst = true end})
			if not s.mark then return false end
			s.target = carrier:get_player_name()
			s.left = WAGE_TIME
			grug_mobs.kit_warn(self, WAGE_LINE:format(s.target))
		end,
		-- Counted from the mark: it bursts (its pass looks every 0.2 s) or drops with
		-- its carrier; either way the use is over.
		step = function(self, s, dtime)
			s.left = s.left - dtime
			if s.burst or s.left <= -0.5 then return true end
			for _, player in ipairs(s.players) do
				if player:get_player_name() == s.target then return false end
			end
			return true
		end,
		undo = function(self, s)
			if s.mark and grug_mobs.expedition_cancel then grug_mobs.expedition_cancel(s.mark) end
		end,
	}
end

local function shift_change()
	return {
		id = "shift_change", at = SHIFT_AT, windup = SHIFT_WINDUP, clip = SHIFT_CLIP,
		start = function(self)
			if not grug_mobs.expedition_add then return false end
			grug_mobs.kit_warn(self, SHIFT_LINE)
		end,
		fire = function(self)
			for _, place in ipairs(SHIFT_PLACES) do
				grug_mobs.expedition_add(self, SHIFT_MINER, place, "normal")
			end
		end,
	}
end

-- His own step, after the kit's in the same server step: the clocks the marked spot's
-- end saved come back (the holding skills keep the kit's restart).
nemm.do_custom = function(self)
	local t = self.temp
	local clocks = t and t.grug_nemm_clocks
	if clocks then
		t.grug_nemm_clocks = nil
		self.timer, self.punch_timer = clocks[1], clocks[2]
	end
end

grug_mobs.boss_kit("grug_mobs:auditor_nemm", nemm, {
	skills = {shift_change(), marked_spot(), wage_brand()},
	-- The elite wind-up he had as an elite since Round 72, today's numbers.
	elite = {},
	players = fight_players,
	clear = function(self)
		local t = self.temp
		if t and t.grug_nemm_mark then
			if grug_mobs.expedition_unmark then grug_mobs.expedition_unmark(t.grug_nemm_mark) end
			t.grug_nemm_mark = nil
		end
		if grug_mobs.expedition_clear then grug_mobs.expedition_clear(self) end
	end,
})

grug_mobs.register_mob("grug_mobs:auditor_nemm", nemm)
-- mobs_redo copies a field whitelist: the painted body keeps its colours at the elite
-- tier (levels.lua tier_tint; the user, 2026-11-29: no gold tint on the three bosses).
core.registered_entities["grug_mobs:auditor_nemm"]._grug_no_tint = body.no_tint
