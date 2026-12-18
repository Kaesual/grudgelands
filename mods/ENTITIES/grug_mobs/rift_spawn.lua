-- Rift Spawn: two-second visual fuse, no node damage. The custom burst is
-- terminal because mobs_redo promotes a zero node radius near water or inside
-- protection and its fallback boom would otherwise punch nearby objects again.
--
-- The burst (Round 91.1 ruling 5) hurts players only, each once: BURST_SHARE of
-- the class-neutral pool at the Rift Spawn's level (70 % of the 0.80 class
-- pool of a Mage or Priest) times its tier's damage factor, as a boss skill's
-- hit goes: armour at its level here, then the central modifier's dodge and
-- absorb (grug_core.ARMOR_APPLIED_CUSTOM_TYPE, no puncher, so the mob-swing
-- pressure fit never sees it). Mobs and NPCs in the radius take nothing.

local RIFT_RADIUS = 3.5
local BURST_SHARE = 0.70 * 0.80

local function reset_fuse(self)
	self.v_start = false
	self.timer = 0
	self.blinktimer = 0
	self.blinkstatus = false
	self.object:set_texture_mod("")
	self.object:set_properties({glow = self.glow})
end

local function valid_burst_target(self, pos)
	local target = self.attack
	local target_pos = target and target:get_pos()
	local target_is_player = target and core.is_player(target)
	if not target or not target_pos or
			target:get_hp() <= 0 or
			(target_is_player and mobs.is_invisible and mobs:is_invisible(self,
				target:get_player_name())) then
		self:stop_attack()
		return false
	end
	local dx = target_pos.x - pos.x
	local dy = target_pos.y - pos.y
	local dz = target_pos.z - pos.z
	local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
	local mob_eye = {x = pos.x, y = pos.y + 0.5, z = pos.z}
	local target_eye = {x = target_pos.x, y = target_pos.y + 0.5,
		z = target_pos.z}
	if distance > self.reach or
			self:line_of_sight(mob_eye, target_eye) ~= true then
		reset_fuse(self)
		return false
	end
	return true
end

-- The burst's amount before mitigation, rounded once.
local function burst_amount(self, level)
	return math.floor(BURST_SHARE * grug_core.base_pool(level) *
		grug_mobs.tier_damage_factor(self._grug_tier) + 0.5)
end

-- Armour at the Rift Spawn's level here, then the central modifier: dodge,
-- absorb, death (the Expedition traps' and Yokehorn's path). A player the
-- engine never damages (player_sao.cpp setHP, `immortal`) is left alone: no
-- dodge line, no absorb spent. `grug_actor` names the Rift Spawn in the death
-- line, since the hit carries no puncher (death_messages.lua).
local function hurt(self, player, amount, level)
	local hp = player:get_hp()
	if hp <= 0 then return end
	local groups = player:get_armor_groups()
	if groups and (groups.immortal or 0) > 0 then return end
	local applied = grug_core.apply_player_armor(player, amount, level)
	if applied < 1 then return end
	player:set_hp(hp - applied, {type = "punch",
		custom_type = grug_core.ARMOR_APPLIED_CUSTOM_TYPE,
		grug_actor = self.description})
end

local function burst_due(self, dtime)
	if not self.v_start or self._grug_rift_burst then return end
	-- mobs_redo advances this timer once in on_step and once in its explode
	-- state after do_custom returns. Predict that same due boundary here.
	if (self.timer or 0) + dtime * 2 <= (self.explosion_timer or 2) then return end
	local pos = self.object and self.object:get_pos()
	if not pos then return false end
	if not valid_burst_target(self, pos) then return false end
	self._grug_rift_burst = true
	local level, amount = self._grug_level or 1, nil
	for _, object in ipairs(core.get_objects_inside_radius(pos, RIFT_RADIUS)) do
		if core.is_player(object) then
			amount = amount or burst_amount(self, level)
			hurt(self, object, amount, level)
		end
	end
	grug_core.particles.play("rift_spawn_burst", {caster = pos})
	grug_sounds.play("rift_burst", pos)
	self.object:remove()
	return false
end

local rift = {
	description = "Rift Spawn", clock = "night", type = "monster",
	_grug_voice = "spirit",
	_grug_tier = "normal", attack_type = "explode", attack_players = true,
	group_attack = false, reach = 3, pathfinding = 1,
	walk_velocity = 1.5, run_velocity = 4.6, jump = true, jump_height = 4,
	stepheight = 1.1, fear_height = 6, view_range = 14,
	explosion_radius = 0, explosion_damage_radius = 0,
	explosion_timer = 2, allow_fuse_reset = true, stop_to_explode = true,
	-- The fuse is a grug_sounds event (mobs_redo's mob_sound routes it); the
	-- burst plays in burst_due, so mobs_redo's own boom never runs.
	sounds = {fuse = "rift_fuse"},
	do_custom = burst_due,
	visual = "mesh", mesh = "grug_mobs_rift_spawn.b3d", glow = 3,
	textures = {{"grug_mobs_rift_spawn.png", "grug_mobs_blank.png"}},
	visual_size = {x = 2, y = 2},
	collisionbox = {-0.3, -0.01, -0.3, 0.3, 1.69, 0.3},
	-- Rotated selection box = measured mesh bounds (Round 28, tools/r28_a3).
	selectionbox = {-0.35, -0.05, -0.9, 0.35, 1.65, 0.5, rotate = true},
	makes_footstep_sound = false,
	animation = {
		stand_start = 0, stand_end = 23, stand_speed = 30,
		walk_start = 24, walk_end = 49, walk_speed = 30,
		run_start = 24, run_end = 49, run_speed = 60,
		fuse_start = 49, fuse_end = 80, fuse_speed = 30,
	},
	-- Its loot (Round 91.1, the user's pick): two independent rolls, one item
	-- each. Static rows like its peers of the deep (Bedrock Sentinel, Ember
	-- Wisp), so the recipe details page names it; the chances live only here.
	drops = {
		{name = "grug_materials:abyssal_crystal", chance = 2, min = 1, max = 1},
		{name = "grug_materials:rough_diamond", chance = 10, min = 1, max = 1},
	},
	water_damage = 0, lava_damage = 4, light_damage = 0,
}

grug_mobs.register_mob("grug_mobs:rift_spawn", rift)
-- Its deep row went with Round 46 (lane DP, WP audit E4): below y -1000 the
-- Rift Spawn comes with the depth pulse (depth_pulse.lua).
-- The surface row of the four front and island zones (spawn_policy.lua
-- RECIPE_ZONE_ROWS) states its final numbers: until Round 30 the Round 24
-- palette budget turned the registered chance 6000 and cap 1 into chance
-- 4000 (x1.5 attempts) and at most 3 Rift Spawns in the counting radius (its
-- per-species night cap); that budget is gone and the row keeps the result.
mobs:spawn({name = "grug_mobs:rift_spawn",
	nodes = {"default:gravel", "default:snowblock",
		"grug_nodes:dirt_with_bone_litter", "default:dirt_with_rainforest_litter",
		"grug_nodes:dirt_with_canopy_litter"},
	interval = 30, chance = 4000, active_object_count = 3,
	min_height = 0, max_height = 600})
