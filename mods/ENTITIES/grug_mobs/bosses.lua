-- Round 8 apex encounters: the two fixed island dragons and one royal group
-- on each capital's authored throne sockets.  None has an ambient spawn row.
-- Round 31 adds the two fortress Generals (pvp-plan ruling 17): the king
-- chassis without a crown, with two bodyguards on the royal guards' rules.
-- Round 36 adds the rift boss (rift.lua), which settles through the same
-- ledger and lockout.

local storage = core.get_mod_storage()
local RESPAWN_DRAGON = 30 * 60
local LOOT_LOCKOUT = 24 * 60 * 60
local LEDGER_RANGE = 60
local DEATH_GRACE = 60

local ledgers = {}

-- `colors`: the fixed enchant colours of the king's weapon (round31-plan.md
-- §2.2.4), a prefix and a suffix stat from the weapon family's pool. Visual
-- only: the king's rewards are rolled as before.
local RACES = {
	dwarf = {faction = "accord",
		kit = "shatter", weapon = "greataxe",
		colors = {prefix = "str", suffix = "max_hp_percent"}},
	human = {faction = "accord",
		kit = "rally", weapon = "sword",
		colors = {prefix = "str", suffix = "crit_percent"}},
	elf = {faction = "accord",
		kit = "volley", weapon = "staff",
		colors = {prefix = "int", suffix = "crit_percent"}},
	undead = {faction = "throng",
		kit = "bone_call", weapon = "staff",
		colors = {prefix = "int", suffix = "max_mana_percent"}},
	orc = {faction = "throng",
		kit = "cleave", weapon = "greataxe",
		colors = {prefix = "attack_speed_percent", suffix = "str"}},
	troll = {faction = "throng",
		kit = "regrowth", weapon = "staff",
		colors = {prefix = "max_hp_percent", suffix = "max_mana_percent"}},
}
-- Each king's name is his slot's in data/names.json (Round 38: "King of
-- Highcourt", "Dur Brannoc King"); his crown and broadcasts read it too.
for race, row in pairs(RACES) do
	row.name = grug_mobs.names.required("king_" .. race)
end

-- The fortress Generals: per faction its seat race, the race its fortress
-- registers as (lane S's catalogue, read through pvp_garrison.lua), whose
-- king's chassis and kit the General fights with. Their names come from
-- data/pvp_names.json (pvp_garrison.lua).
local GENERALS = grug_mobs.pvp_garrison.catalog.SEAT_RACE

local DRAGONS = {
	wyrmglass = {
		-- The broadcast's name: "The " and the dragon's (data/names.json).
		name = "The " .. grug_mobs.names.required("ice_dragon"),
		entity = "grug_mobs:ice_dragon",
		x = -3260, z = -40,
	},
	stormscale = {
		name = "The " .. grug_mobs.names.required("jungle_wyvern"),
		entity = "grug_mobs:jungle_wyvern",
		x = 3260, z = -40,
	},
}

local function dragon_pos(row, dx, dz)
	local x, z = row.x + (dx or 0), row.z + (dz or 0)
	return {x = x, y = grug_zones.terrain_height_at(x, z) + 1, z = z}
end

local function player_enemy_of(player, faction)
	local own = grug_core.get_player_faction(player:get_player_name())
	return own ~= nil and (not faction or own == grug_core.opposing_faction(faction))
end

local function ledger(id)
	local row = ledgers[id]
	if not row then
		row = {players = {}, deaths = {}}
		ledgers[id] = row
	end
	return row
end

local function boss_faction(id)
	local race = id and id:match("^king:(.+)$")
	if race then return RACES[race] and RACES[race].faction or nil end
	local faction = id and id:match("^general:(.+)$")
	return faction and GENERALS[faction] and faction or nil
end

local function participant(id, player)
	if not id or not player_enemy_of(player, boss_faction(id)) then return end
	ledger(id).players[player:get_player_name()] = true
end

-- A hit on the boss, a royal guard (which carries the king's id) or a
-- dragon's whelp (`_grug_boss_summon`, the dragon's id; Round 81 MOBRUN,
-- MOB3-01) makes the hitter a participant.
grug_core.register_on_player_hit_mob(function(player, mob)
	local id = mob and (mob._grug_boss_id or mob._grug_boss_summon)
	if id then participant(id, player) end
end)

grug_core.register_on_effective_heal(function(healer, target)
	local target_name = target:get_player_name()
	for id, row in pairs(ledgers) do
		if row.players[target_name] then participant(id, healer) end
	end
end)

grug_core.register_on_effective_absorb(function(source, target)
	local target_name = target:get_player_name()
	for id, row in pairs(ledgers) do
		if row.players[target_name] then participant(id, source) end
	end
end)

local function encounter_death(player, reason)
	-- A boss's arrow or breath punches with the projectile; it counts as the
	-- shooter's kill while that shooter exists (grug_core.damage_source).
	local killer = reason and reason.object and
		grug_core.damage_source(reason.object)
	if not killer then return false end
	if core.is_player(killer) then
		local victim_faction = grug_core.get_player_faction(
			player:get_player_name())
		return player_enemy_of(killer, victim_faction)
	end
	-- The encounter itself or another encounter NPC: a royal summon or a
	-- dragon's whelp (Round 81 MOBRUN, MOB3-01; world.md "death grace").
	local ent = killer:get_luaentity()
	return ent and (ent._grug_boss_id or ent._grug_royal_summon
		or ent._grug_boss_summon) ~= nil
end

core.register_on_dieplayer(function(player, reason)
	if not encounter_death(player, reason) then return end
	local name = player:get_player_name()
	local now = os.time()
	for _, row in pairs(ledgers) do
		if row.players[name] then row.deaths[name] = now end
	end
end)

local function crown_stack(race)
	local stack = ItemStack("grug_mobs:fallen_crown")
	local meta = stack:get_meta()
	meta:set_string("grug_defeated_race", race)
	meta:set_string("description", "Fallen Crown (" ..
		(RACES[race] and RACES[race].name or race) .. ")")
	return stack
end

local function pending_key()
	return "grug_mobs:pending_boss_loot"
end

-- grug_inventory.give: main[9..], the bags, the hotbar last (Round 44).
local function give_or_queue(player, stack)
	local leftover = grug_inventory.give(player, stack)
	-- Loot that entered the inventory shows in the message feed.
	local taken = ItemStack(stack):get_count() - leftover:get_count()
	if taken > 0 then grug_core.feed_item(player, stack, taken) end
	if leftover:is_empty() then return end
	local meta = player:get_meta()
	local pending = core.deserialize(meta:get_string(pending_key())) or {}
	pending[#pending + 1] = leftover:to_string()
	meta:set_string(pending_key(), core.serialize(pending))
	-- Online here (the kill loop takes players by name); one keyed feed
	-- line however many stacks are queued, never chat. The queue is handed
	-- over only at the next join, through the same give helper.
	grug_core.feed(player, "notice",
		"Boss loot is waiting: free inventory space, then rejoin.", "boss_loot")
end

local boss_reward_hooks = {}

function grug_mobs.register_boss_reward_hook(fn)
	table.insert(boss_reward_hooks, fn)
end

-- fn(self, boss_id, player, locked): `locked` is true for a kill inside the
-- player's loot lockout, which gives what that boss gives then (the rift
-- boss an elite's loot, the others nothing; grug_quality).
local function give_hook_rewards(player, id, self, locked)
	for _, fn in ipairs(boss_reward_hooks) do
		local rewards = fn(self, id, player, locked) or {}
		for index = 1, #rewards do
			give_or_queue(player, rewards[index])
		end
	end
end

core.register_on_joinplayer(function(player)
	local meta = player:get_meta()
	local pending = core.deserialize(meta:get_string(pending_key())) or {}
	if #pending == 0 then return end
	local keep = {}
	for index = 1, #pending do
		local stack = ItemStack(pending[index])
		local leftover = grug_inventory.give(player, stack)
		-- Queued loot that arrives now shows in the message feed.
		local taken = stack:get_count() - leftover:get_count()
		if taken > 0 then grug_core.feed_item(player, stack, taken) end
		if not leftover:is_empty() then keep[#keep + 1] = leftover:to_string() end
	end
	meta:set_string(pending_key(), #keep > 0 and core.serialize(keep) or "")
end)

local function lockout_key(id)
	return "grug_boss_lockout:" .. id
end

-- fn(player, boss_id) for every player the ledger credits with a King's, a
-- dragon's or the rift boss's kill ("rift:<site key>", Round 36), whether or
-- not the loot lockout lets them loot it (grug_achievements counts the
-- kills), and an Expedition boss's ("expedition:<catalogue id>", below).
local boss_kill_callbacks = {}

function grug_mobs.register_on_boss_kill(fn)
	boss_kill_callbacks[#boss_kill_callbacks + 1] = fn
end

-- `credit_as` (Round 71, an Expedition boss): credit only, under this stable id
-- instead of `id`, one ledger per run: no lockout and no reward, the chest pays.
-- `roster` (Round 91 ALTAR, a sealed fight: the Tithe Altar's, nether_altar.lua):
-- a list of names that replaces the range and the death grace: every roster
-- player the ledger names and who is online is credited, dead or alive.
local function settle_boss(id, self, race, credit_as, roster)
	local row = ledgers[id]
	local pos = self.object and self.object:get_pos()
	if not row or not pos then
		ledgers[id] = nil
		grug_mobs.clear_boss_activity(id)
		return
	end
	local now = os.time()
	local names = row.players
	if roster then
		names = {}
		for _, name in ipairs(roster) do names[name] = row.players[name] end
	end
	for name in pairs(names) do
		local player = core.get_player_by_name(name)
		local death_ok = row.deaths[name] and now - row.deaths[name] <= DEATH_GRACE
		local near = false
		if player and player:get_hp() > 0 then
			local p = player:get_pos()
			local dx, dy, dz = p.x - pos.x, p.y - pos.y, p.z - pos.z
			near = dx * dx + dy * dy + dz * dz <= LEDGER_RANGE * LEDGER_RANGE
		end
		if player and (roster or near or death_ok) then
			for index = 1, #boss_kill_callbacks do
				boss_kill_callbacks[index](player, credit_as or id)
			end
			local meta = player:get_meta()
			local key = lockout_key(id)
			if credit_as then
				-- Credited above; the chest pays.
			elseif meta:get_int(key) <= now then
				if race then
					give_or_queue(player, crown_stack(race))
				elseif id:find("^dragon:") then
					give_or_queue(player, ItemStack("grug_mobs:scaled_hide 4"))
				end
				give_hook_rewards(player, id, self, false)
				meta:set_int(key, now + LOOT_LOCKOUT)
			else
				give_hook_rewards(player, id, self, true)
			end
		end
	end
	ledgers[id] = nil
	grug_mobs.clear_boss_activity(id)
end
-- The rift boss's death settles here too (rift.lua).
grug_mobs.boss_settle = settle_boss

function grug_mobs.boss_attempt_reset(id)
	if id then
		ledgers[id] = nil
		grug_mobs.clear_boss_activity(id)
	end
end

local royal_reset -- a King's or General's encounter reset (below)

function grug_mobs.boss_leash_reset(self)
	if self and self._grug_royal_race then
		-- The king alone owns the three-NPC encounter. A guard may individually
		-- leash, heal and resume following, but must never clear participation
		-- or recreate the retinue underneath a live king attempt.
		if self._grug_royal_king and grug_mobs.royal_encounter_reset then
			-- A signature winding up when he resets never lands (Round 72
			-- BOSSRESET): the reset may come mid-cast now.
			if self.temp then self.temp.grug_royal_cast = nil end
			royal_reset(self)
		end
		return
	elseif self and self._grug_boss_id then
		if grug_mobs.cancel_dragon_action and
				self._grug_boss_id:find("^dragon:") then
			grug_mobs.cancel_dragon_action(self)
		end
		grug_mobs.boss_attempt_reset(self._grug_boss_id)
	end
end

core.register_craftitem("grug_mobs:fallen_crown", {
	description = "Fallen Crown",
	inventory_image = "grug_mobs_item_fallen_crown.png",
	stack_max = 1,
	groups = {grug_rare_trophy = 1},
})

local function shoot(self, target, arrow, offset_angle)
	target = self.attack -- Actual release, never the wind-up snapshot.
	local from = self.object:get_pos()
	local to = target and target:get_pos()
	if not from or not to then return end
	from = {x = from.x, y = from.y + 2.2, z = from.z}
	to = {x = to.x, y = to.y + 1, z = to.z}
	local dx, dy, dz = to.x - from.x, to.y - from.y, to.z - from.z
	if offset_angle and offset_angle ~= 0 then
		local c, s = math.cos(offset_angle), math.sin(offset_angle)
		dx, dz = dx * c - dz * s, dx * s + dz * c
	end
	local length = math.sqrt(dx * dx + dy * dy + dz * dz)
	if length <= 0 then return end
	local object = core.add_entity(from, arrow)
	local ent = object and object:get_luaentity()
	if not ent then return end
	-- The volley's middle arrow homes on the target, the two side arrows fly
	-- straight and may hit a bystander (Round 37 MP, MOC-04).
	if offset_angle and offset_angle ~= 0 then
		grug_mobs.stamp_straight_arrow(ent, self)
	else
		grug_mobs.stamp_arrow_damage(ent, self)
	end
	ent._grug_damage = self.damage
	ent._grug_attacker_level = self._grug_level
	ent.owner_id = tostring(self.object)
	local velocity = ent.velocity or 16
	object:set_velocity({x = dx * velocity / length,
		y = dy * velocity / length, z = dz * velocity / length})
end

-- Each hit pushes by the boss's own class (grug_core/knockback.lua); a
-- `knockback` (m/s, the kings' shatter 8, the rift boss's pulse) is the
-- attack's own push with its own lift of 4, in the same window, so the two
-- never add up: the stronger one counts.
local function hit_players(self, radius, multiplier, cone, knockback, faction)
	local pos = self.object:get_pos()
	if not pos then return end
	local facing
	if cone then facing = core.yaw_to_dir(self.object:get_yaw() or 0) end
	for _, object in ipairs(core.get_objects_inside_radius(pos, radius)) do
		if core.is_player(object) and object:get_hp() > 0 and
				(not faction or player_enemy_of(object, faction)) then
			local target = object:get_pos()
			local dx, dz = target.x - pos.x, target.z - pos.z
			local length = math.sqrt(dx * dx + dz * dz)
			local inside = not cone or length <= 0 or
				(dx * facing.x + dz * facing.z) / length >= 0.5
			if inside then
				object:punch(self.object, 1, {full_punch_interval = 1,
					damage_groups = {fleshy = self.damage * multiplier}}, nil)
				if knockback and knockback > 0 then
					grug_core.push_player(object, pos, knockback, 4)
				end
			end
		end
	end
end

-- The kings' shatter and cleave, also the rift boss's void pulse (rift.lua).
grug_mobs.boss_hit_players = hit_players

-- A dragon's arena (Round 31 DA2): its spawn point and the arena radius,
-- by boss id ("dragon:<id>"); nil for any other id. Cached once the zone
-- authority answers terrain heights.
local arenas = {}
local function dragon_arena(boss_id)
	local cached = arenas[boss_id]
	if cached then return cached end
	local id = type(boss_id) == "string" and boss_id:match("^dragon:(.+)$")
	local row = id and DRAGONS[id]
	if not row or not rawget(_G, "grug_zones") then return nil end
	local pos = dragon_pos(row)
	cached = {x = pos.x, y = pos.y, z = pos.z,
		radius = grug_mobs.dragon_arena_rules.RADIUS}
	arenas[boss_id] = cached
	return cached
end

grug_mobs.register_dragon_bosses({
	arena = dragon_arena,
	storage = storage,
	settle = settle_boss,
	player_enemy_of = player_enemy_of,
	respawn = RESPAWN_DRAGON,
})

local function royal_objects(id, radius, pos)
	local result = {}
	for _, object in ipairs(core.get_objects_inside_radius(pos, radius)) do
		local ent = object:get_luaentity()
		if ent and ent._grug_boss_id == id then result[#result + 1] = ent end
	end
	return result
end

-- Bone Call (the Undead King's signature) keeps at most BONE_CALL_CAP raiders
-- of his encounter standing: each cast tops up to it, two at a time (Round 37
-- MP, MOC-02). They belong to the King's faction and leave when his encounter
-- resets or he dies (remove_royal_summons).
local BONE_CALL_CAP = 4
local SUMMON_RANGE = 80

local function royal_summons(self, pos)
	local result = {}
	for _, object in ipairs(core.get_objects_inside_radius(pos, SUMMON_RANGE)) do
		local ent = object:get_luaentity()
		if ent and ent._grug_royal_summon == self._grug_boss_id and
				(ent.health or 0) > 0 then
			result[#result + 1] = object
		end
	end
	return result
end

local function remove_royal_summons(self)
	local pos = self.object and self.object:get_pos()
	if not pos then return end
	for _, object in ipairs(royal_summons(self, pos)) do object:remove() end
end

-- Returns the raiders it summoned.
local function bone_call(self, faction)
	local pos = self.object:get_pos()
	local count = #royal_summons(self, pos)
	local summoned = {}
	for _, dx in ipairs({-2, 2}) do
		if count >= BONE_CALL_CAP then return summoned end
		local object = core.add_entity({x = pos.x + dx, y = pos.y,
			z = pos.z + 2}, "grug_mobs:skeleton_raider")
		local ent = object and object:get_luaentity()
		if ent then
			ent._grug_royal_summon = self._grug_boss_id
			-- The King's own people are no target (init.lua's faction veto
			-- reads an instance faction too).
			ent._grug_faction = faction
			count = count + 1
			summoned[#summoned + 1] = object
		end
	end
	return summoned
end

-- The encounter reset of a King or General (evade, leash, the reset rules of
-- boss_floor.lua): the retinue comes back (start_npcs.lua) and the summons go.
-- A retinue standing whole at full health stays as it is (Round 72 BOSSRESET): a
-- reset may come every second while a player outside the floor keeps hitting,
-- and replacing two healthy guards each time would only make them flicker. The
-- ledger goes either way.
local ROYAL_RETINUE = 2 -- a king's throne guards, a General's bodyguards

local function retinue_whole(self)
	local pos = self.object and self.object:get_pos()
	if not pos then return false end
	local count = 0
	for _, ent in ipairs(royal_objects(self._grug_boss_id, 50, pos)) do
		if not ent._grug_royal_king then
			if (ent.health or 0) < (ent.hp_max or 0) then return false end
			count = count + 1
		end
	end
	return count >= ROYAL_RETINUE
end

royal_reset = function(self)
	if retinue_whole(self) then
		grug_mobs.boss_attempt_reset(self._grug_boss_id)
	else
		grug_mobs.royal_encounter_reset(self)
	end
	remove_royal_summons(self)
end

-- The signature's effects (Round 40 PM, the accepted particle catalogue):
-- Shatter marks its blast radius for the whole wind-up and bursts out to it,
-- Cleave lights its cone and sweeps an arc on the hit, the other kits rise in
-- their colour around the king and on each creature the resolve touched.
local SIGNATURE_WINDUP = 2
local SHATTER_RADIUS = 6
local CLEAVE_RADIUS = 6
local KIT_COLORS = {rally = "#e8c06a", regrowth = "#7ac943", bone_call = "#9aa88a",
	volley = "#e6eef0"}
local RESOLVE_BURSTS = 4

local function king_facing(self)
	return core.yaw_to_dir(self.object:get_yaw() or 0)
end

-- One wind-up second's effect; `first` is the cast's start, the second
-- second's spawners start halfway (spawners last at most 1 s).
local function royal_windup(self, kit, first)
	local pos = self.object and self.object:get_pos()
	if not pos then return end
	if kit == "shatter" then
		if first then
			grug_core.particles.play("king_windup_ring", {target = pos,
				reach = SHATTER_RADIUS, time = SIGNATURE_WINDUP})
		end
	elseif kit == "cleave" then
		grug_core.particles.play("king_cleave_windup", {caster = pos, dir = king_facing(self),
			reach = CLEAVE_RADIUS})
	else
		grug_core.particles.play("king_aura", {caster = pos, color = KIT_COLORS[kit]})
	end
end

local function resolve_burst(kit, object, count)
	local pos = count <= RESOLVE_BURSTS and object and object:get_pos()
	if pos then
		grug_core.particles.play("king_resolve", {target = pos, color = KIT_COLORS[kit]})
	end
end

local function royal_signature(self, race, target, start_health)
	local kit = RACES[race].kit
	local faction = RACES[race].faction
	if kit == "shatter" then
		hit_players(self, SHATTER_RADIUS, 3, false, 8, faction)
		local pos = self.object:get_pos()
		if pos then
			grug_core.particles.play("king_shatter", {target = pos, reach = SHATTER_RADIUS})
		end
	elseif kit == "rally" then
		local pos = self.object:get_pos()
		local offsets = {{x = -3, z = 2}, {x = 3, z = 2},
			{x = -3, z = 5}, {x = 3, z = 5}}
		local guard_index = 0
		for _, ent in ipairs(royal_objects(self._grug_boss_id, 50, pos)) do
			-- The retinue: every member of the encounter but its leader.
			if not ent._grug_royal_king then
				guard_index = guard_index + 1
				ent.health = math.min(ent.hp_max or ent.health,
					ent.health + math.floor((ent.hp_max or ent.health) * 0.2))
				ent.old_health = ent.health
				local offset = offsets[guard_index]
				if offset then
					grug_mobs.place_on_ground(ent.object, {x = pos.x + offset.x,
						y = pos.y, z = pos.z + offset.z})
				end
				resolve_burst(kit, ent.object, guard_index)
			end
		end
	elseif kit == "volley" then
		shoot(self, target, "grug_mobs:arrow_entity", -0.16)
		shoot(self, target, "grug_mobs:arrow_entity", 0)
		shoot(self, target, "grug_mobs:arrow_entity", 0.16)
	elseif kit == "bone_call" then
		for index, object in ipairs(bone_call(self, faction)) do
			resolve_burst(kit, object, index)
		end
	elseif kit == "cleave" then
		hit_players(self, CLEAVE_RADIUS, 3, true, 0, faction)
		local pos = self.object:get_pos()
		if pos then
			grug_core.particles.play("king_cleave", {caster = pos, dir = king_facing(self),
				reach = CLEAVE_RADIUS})
		end
	elseif kit == "regrowth" and self.health >= start_health then
		self.health = math.min(self.hp_max or self.health,
			self.health + math.floor((self.hp_max or self.health) * 0.2))
		self.old_health = self.health
		resolve_burst(kit, self.object, 1)
	end
end

-- `boss_id` is a General's encounter (Round 31); a king's is his race's.
local function king_tick(self, dtime, race, boss_id)
	self._grug_boss_id = boss_id or ("king:" .. race)
	self._grug_royal_race = race
	self._grug_royal_king = true
	self.temp = self.temp or {}
	if self._grug_start and not self.temp.grug_socket_claimed then
		self.temp.grug_socket_claimed = true
		if not grug_mobs.start_npc_claim(self) then return false end
	end
	if self.temp.grug_evading then
		if not self.temp.grug_royal_reset then
			self.temp.grug_royal_reset = true
			royal_reset(self)
		end
	else
		self.temp.grug_royal_reset = nil
	end
	-- The seat (Round 41 ruling 2): start_npcs.lua gives a king and a General
	-- the post fields of his throne socket, so the post guard's idle tick holds
	-- him there -- idle only, it waits out a fight, a cast and the evade run --
	-- walks him back after a fight or a leash reset and turns him to the
	-- socket's authored facing.
	if self._grug_post_x and not self.temp.grug_royal_cast then
		grug_mobs.start_post_tick(self, dtime)
	end
	local cast = self.temp.grug_royal_cast
	if cast then
		self:set_velocity(0)
		cast.left = cast.left - dtime
		if not cast.second and cast.left <= SIGNATURE_WINDUP / 2 then
			cast.second = true
			royal_windup(self, RACES[race].kit, false)
		end
		if cast.left <= 0 then
			royal_signature(self, race, cast.target, cast.health)
			self.temp.grug_royal_cast = nil
			self.temp.grug_royal_cooldown = 8
		end
		return
	end
	self.temp.grug_royal_cooldown = math.max(0,
		(self.temp.grug_royal_cooldown or 4) - dtime)
	if self.attack and self.attack:get_pos() and self.temp.grug_royal_cooldown <= 0 then
		self.temp.grug_royal_cast = {target = self.attack, left = SIGNATURE_WINDUP,
			health = self.health}
		grug_sounds.play("king_signature", self.object)
		self:set_animation(RACES[race].kit == "volley" and "shoot" or "punch", true)
		self:set_velocity(0)
		royal_windup(self, RACES[race].kit, true)
	end
end

local function king_def(race, row)
	local ranged = row.kit == "volley" or row.kit == "bone_call" or
		row.kit == "regrowth"
	return {
		description = row.name, clock = "any", type = "npc",
		_grug_voice = "humanoid",
		_grug_faction = row.faction, _grug_fixed_level = 70,
		_grug_tier = "elite", _grug_leash_range = 30,
		-- Three times an elite of his level (Round 73 BOSSHP, the user,
		-- 2026-11-10: a king for four players); the Generals copy this def and
		-- the factor with it. The guards and bodyguards keep their own defs.
		_grug_hp_scale = 3,
		attack_type = ranged and "dogshoot" or "dogfight",
		attack_players = true, attack_monsters = false, attack_npcs = false,
		group_attack = true, pathfinding = 1, reach = 3,
		arrow = row.kit == "volley" and "grug_mobs:arrow_entity" or
			(ranged and "grug_mobs:rock_entity" or nil),
		arrow_override = ranged and grug_mobs.stamp_arrow_damage or nil,
		shoot_interval = 3, shoot_offset = 1.5,
		-- The ranged kings are ordinary ground ranged mobs (Round 72, the
		-- user's ruling of 2026-11-07): with a ranged phase they shoot their
		-- arrow at a target they see in shot range and, without sight, walk
		-- and search the shared navigation until they see it (mobs/api.lua
		-- do_states). Without a `dogshoot_switch` they stood still inside
		-- their shot range. Since Round 78 the mode follows the distance
		-- (golem.lua).
		dogshoot_switch = ranged and 1 or nil,
		walk_velocity = 1.2, run_velocity = 4.6,
		jump = true, jump_height = 4, stepheight = 1.1, fear_height = 4,
		view_range = 18, owner = "",
		-- A king or General holds his seat (Round 41 ruling 2): no random
		-- turns, and no random walks either (`_grug_no_wander`, published on
		-- the prototype below); king_tick walks him back after a fight.
		randomly_turn = false,
		-- The NPC model with the armor boxes (Round 54, grug_visuals.NPC_MODEL;
		-- skin, armor, weapon card, offhand, back).
		visual = "mesh", mesh = "grug_visuals_npc.b3d",
		-- The definition fallback of a build without grug_visuals; with it, a
		-- king wears his people's royal tabard and crown over his one fixed
		-- look (round31-plan.md §2.1.6) and, since Round 54, the royal armour:
		-- the guards' metal line at his level's tier in his people's royal
		-- colours and gold, without a helmet (grug_visuals.compose).
		textures = {{"character.png", "blank.png", "blank.png", "blank.png", "blank.png"}},
		_grug_visual = function(self)
			return {race = race, look = grug_visuals.KING_LOOKS[race],
				royal = "king", armor_line = "metal", level = self._grug_level,
				weapon_family = row.weapon, weapon_colors = row.colors}
		end,
		-- The king is the tallest figure in his hall (Round 28 ruling 9):
		-- final visual_size 1.6 against his elite guards' 1.4. Elite visuals
		-- multiply model AND boxes by 1.4, so the authored base is 1.6 / 1.4
		-- and the box is the player box (character.b3d is 1.70 nodes tall at
		-- size 1) at that same base: 2.72 nodes once promoted, exactly the
		-- model's height.
		visual_size = {x = 8 / 7, y = 8 / 7},
		collisionbox = {-0.3 * 8 / 7, 0, -0.3 * 8 / 7, 0.3 * 8 / 7, 1.7 * 8 / 7,
			0.3 * 8 / 7},
		animation = {
			stand_start = 0, stand_end = 79, stand_speed = 30,
			walk_start = 168, walk_end = 187, walk_speed = 14, -- guard.lua's gait rule
			run_start = 168, run_end = 187, run_speed = 45,
			punch_start = 189, punch_end = 198, punch_speed = 30,
			shoot_start = 189, shoot_end = 198, shoot_speed = 30,
		},
		drops = {}, water_damage = 0, lava_damage = 4, light_damage = 0,
		do_custom = function(self, dtime) return king_tick(self, dtime, race) end,
		on_die = function(self)
			settle_boss("king:" .. race, self, race)
			remove_royal_summons(self)
			grug_mobs.royal_king_died(self)
		end,
	}
end

local ROYAL_FOLLOW_DISTANCE = 5
-- A follow ends only within ROYAL_RELEASE_DISTANCE of the leader (Round 58
-- review: a hysteresis, so a guard near the 5 m line does not start and end
-- its follow on every check).
local ROYAL_RELEASE_DISTANCE = 4
-- THE FOLLOW ON THE SHARED NAVIGATION (Round 42 NV2, round42-plan.md rulings
-- 4, 5 and 11). A leader that waits -- idle, at or on the way to his seat --
-- is a fixed goal: the guard walks at him and, stuck, follows a found path to
-- its end (mobs/grug_nav.lua `fixed_step`, as patrols and posts do). A leader
-- that fights, chases or runs home is a moving target: the guard tracks him
-- like a chaser its target (`combat_step` without giving up: a path is left
-- when he moved 4 nodes from its planned end, when the straight line to him
-- is walkable again, at its end) and runs, so it keeps up. The snap stays
-- the last stage: ROYAL_SNAP_AFTER seconds stuck without a path put the
-- guard on the leader, also while watched.
local ROYAL_SNAP_AFTER = 20
local nav = mobs.grug_nav
local LEADER_FEET = {x = 0, y = 0, z = 0}

-- A leader that is no fixed goal.
local function leader_moving(lent)
	return lent.attack ~= nil or lent.state == "attack"
		or (lent.temp ~= nil and lent.temp.grug_evading ~= nil)
end

local function royal_guard_base_tick(base_tick, self, dtime)
	-- A throne guard holds its post beside the seat (Round 58, the user's
	-- ruling of 2026-10-22: posts within ROYAL_FOLLOW_DISTANCE of the king, no
	-- free wander): idle and near its leader, the ordinary start-guard tick
	-- walks it to its socket and turns it the authored way. While the follow
	-- owns it, the king is the only live home target, so the post fields are
	-- hidden from start_post_tick. A bodyguard carries none (start_npcs.lua).
	--
	-- The post is held only while the leader stands near it (within the
	-- follow distance of the post, `grug_royal_post_ok`, decided by
	-- royal_guard_tick once a second): a guard whose idle leader stands
	-- further from the post stays beside him, so the walk to the post and the
	-- follow back never take turns (Round 58 review).
	local t = self.temp
	if not (t and (t.grug_royal_follow_active or t.grug_royal_post_ok == false)) then
		return base_tick(self, dtime)
	end
	local post_x, post_z, post_yaw = self._grug_post_x, self._grug_post_z,
		self._grug_post_yaw
	self._grug_post_x, self._grug_post_z, self._grug_post_yaw = nil, nil, nil
	local result = base_tick(self, dtime)
	self._grug_post_x, self._grug_post_z, self._grug_post_yaw =
		post_x, post_z, post_yaw
	return result
end

local function royal_guard_drop_attack(self)
	if not self.attack then return end
	if type(self.stop_attack) == "function" then
		self:stop_attack()
	else
		self.attack = nil
		self.state = "stand"
	end
end

-- The follow's navigation is the guard's own, with the leader as its target.
local function forget_follow(self, leader)
	local t = self.temp
	t.grug_royal_follow_active, t.grug_royal_leader = nil, nil
	t.grug_royal_stuck = nil
	local nst = t.grug_nav
	if nst and (nst.target == "royal_leader" or (leader and nst.target == leader)) then
		nav.forget(t)
	end
end

-- One step of an active follow, every server step (Round 41 ruling 1: do_states
-- never runs while the follow owns the guard). A hit taken since the last step
-- (do_punch → do_attack) is dropped and the guard walks on at once;
-- walk_toward re-asserts the walk clip on every step, so a write the swing
-- lock (mobs/api.lua set_animation) held back while a punch clip ended lands
-- on the next.
local function royal_follow_step(self, dtime, leader, lent, lpos, pos)
	royal_guard_drop_attack(self)
	local t = self.temp
	local steer, speed
	if leader_moving(lent) then
		local dx, dz = lpos.x - pos.x, lpos.z - pos.z
		steer = nav.combat_step(self, pos, dtime, leader, lpos,
			math.sqrt(dx * dx + dz * dz), false, true)
		speed = self.run_velocity
	else
		local box = lent._grug_cbox
		LEADER_FEET.x, LEADER_FEET.z = lpos.x, lpos.z
		LEADER_FEET.y = lpos.y + (box and box[2] or 0)
		steer = nav.fixed_step(self, pos, dtime, LEADER_FEET, "royal_leader")
	end
	local p = steer or lpos
	grug_mobs.walk_toward(self, p.x, p.z, pos, speed)
	local v = self.object:get_velocity()
	nav.command(self, pos, v and math.sqrt(v.x * v.x + v.z * v.z) or 0)
	-- Stuck time: from the first stuck window to progress, paused while a
	-- path is followed; a window in which the guard moved freely (running
	-- after a leader far away) starts it again.
	local nst = t.grug_nav
	if not nst or (not nst.want and nst.fails == 0) or nst.seen == "free" then
		t.grug_royal_stuck = nil
	elseif not nst.path then
		t.grug_royal_stuck = (t.grug_royal_stuck or 0) + dtime
	end
	if (t.grug_royal_stuck or 0) >= ROYAL_SNAP_AFTER then
		-- Unlike ambient patrol snaps, this is encounter correction, not
		-- travel: the guard must rejoin the authoritative king even while
		-- watched, and never moves the king in response to its own failure.
		grug_mobs.place_on_ground(self.object, lpos)
		forget_follow(self, leader)
	end
end

local function royal_guard_tick(base_tick, self, dtime, boss_id)
	self._grug_boss_id = boss_id or ("king:" .. self._grug_royal_race)
	local result = royal_guard_base_tick(base_tick, self, dtime)
	if result == false then return false end
	if not self.object then return end
	self.temp = self.temp or {}
	local t = self.temp
	t.grug_royal_follow = (t.grug_royal_follow or 0) + dtime
	if t.grug_royal_follow < 1 then
		-- Returning false is the mobs_redo ownership boundary: while follow is
		-- active, on_step must not run do_states or general_attack after this
		-- callback and overwrite the kingward movement with an enemy chase.
		if t.grug_royal_follow_active then
			local leader = t.grug_royal_leader
			local lent = leader and leader:get_luaentity()
			local lpos = lent and leader:get_pos()
			local pos = self.object:get_pos()
			if lpos and pos then
				royal_follow_step(self, dtime, leader, lent, lpos, pos)
			end
			return false
		end
		return
	end
	t.grug_royal_follow = 0
	local pos = self.object:get_pos()
	for _, ent in ipairs(royal_objects(self._grug_boss_id, 80, pos)) do
		-- The encounter's leader: a king or a General.
		if ent._grug_royal_king then
			local king_pos = ent.object:get_pos()
			self._grug_home = {x = king_pos.x, y = king_pos.y, z = king_pos.z}
			local dx, dz = king_pos.x - pos.x, king_pos.z - pos.z
			local post_x, post_z = self._grug_post_x, self._grug_post_z
			if post_x then
				local px, pz = king_pos.x - post_x, king_pos.z - post_z
				t.grug_royal_post_ok = px * px + pz * pz <=
					ROYAL_FOLLOW_DISTANCE * ROYAL_FOLLOW_DISTANCE
			end
			local hold = t.grug_royal_follow_active and ROYAL_RELEASE_DISTANCE or
				ROYAL_FOLLOW_DISTANCE
			if dx * dx + dz * dz <= hold * hold then
				if t.grug_royal_follow_active then
					-- arrived: it stands (no walk on past the line)
					self:set_velocity(0)
					self.state = "stand"
				end
				forget_follow(self, ent.object)
				return
			end
			t.grug_royal_follow_active = true
			t.grug_royal_leader = ent.object
			royal_follow_step(self, dtime, ent.object, ent, king_pos, pos)
			return false
		end
	end
	-- No leader in reach (fallen, unloaded): hold the post.
	t.grug_royal_post_ok = nil
	forget_follow(self, t.grug_royal_leader)
end

for race, row in pairs(RACES) do
	local race_id, race_row = race, row
	grug_mobs.register_mob("grug_mobs:king_" .. race_id,
		king_def(race_id, race_row))
	-- mobs_redo copies a field whitelist; its do_states reads this from the
	-- prototype (GRUG PATCH, Round 41 MOB): no random walk from the seat.
	core.registered_entities["grug_mobs:king_" .. race_id]._grug_no_wander = true
	-- No elite tint over the royal armour (levels.lua tier_tint; the user,
	-- 2026-10-20), here and on the royal guards and Generals below.
	core.registered_entities["grug_mobs:king_" .. race_id]._grug_no_tint = true
	local guard = grug_mobs.guard_definition(row.faction,
		grug_mobs.names.required("royal_guard_" .. race_id), "character.png")
	local base_tick = guard.do_custom
	guard._grug_fixed_level = 60
	guard._grug_tier = "elite"
	-- Only the king owns an encounter leash/reset. Royal guards return to the
	-- king through royal_guard_tick and never acquire an independent chase
	-- anchor or reset the three-NPC group.
	guard._grug_no_leash = true
	guard._grug_leash_range = nil
	-- The king's people, each guard with a look of its own, in the royal
	-- tabard (round31-plan.md §2.1.6) and, since Round 54, the royal armour
	-- with its helmet (grug_visuals.compose) on the guard chassis' NPC model.
	guard._grug_visual = function(self)
		return {race = race_id, look = grug_visuals.npc_look(self, race_id),
			royal = "guard", armor_line = "metal", level = self._grug_level,
			weapon_family = "sword"}
	end
	guard.do_custom = function(self, dtime)
		self._grug_royal_race = self._grug_royal_race or race_id
		return royal_guard_tick(base_tick, self, dtime)
	end
	guard.on_die = function(self) grug_mobs.royal_guard_died(self) end
	grug_mobs.register_mob("grug_mobs:royal_guard_" .. race_id, guard)
	core.registered_entities["grug_mobs:royal_guard_" .. race_id]._grug_no_tint = true
	-- No random walk from the post either (Round 58), as a king's from his seat.
	core.registered_entities["grug_mobs:royal_guard_" .. race_id]._grug_no_wander = true
end

-- Round 31: the two fortress Generals (pvp-plan ruling 17; "Generals respawn
-- like kings", the coordinator defaults). His seat race's king's chassis and
-- kit -- level 65 elite, the tallest figure of his keep -- and, like a king,
-- one fixed look of his seat race, but in the royal guards' tabard: no crown.
-- No Fallen Crown either and no reward ledger: on an enemy player's kill only
-- he drops a guard's war trophies and a boss's gear (two items at item level
-- 65, each gold at 50 %, else blue: grug_quality's BOSS_DROPS). His two bodyguards
-- follow him like royal guards, in the guard look of any race of their
-- faction (a mixed garrison, start_npcs.lua). start_npcs.lua's royal path
-- books the group's return. `_grug_royal_race` marks the group as a royal
-- encounter (boss_leash_reset); for a General it is his seat race.
local GENERAL_LOOKS = {
	accord = {tone = 3, hair = 2, style = 1, eyes = 2, feature = 2},
	throng = {tone = 1, hair = 1, style = 1, eyes = 3, feature = 3},
}
local garrison = grug_mobs.pvp_garrison
for faction, race in pairs(GENERALS) do
	local faction_id, race_id = faction, race
	local boss_id = "general:" .. faction_id
	local texture = "grug_mobs_guard_" .. faction_id .. ".png"
	local name = garrison.general_entity(faction_id)
	local general = king_def(race_id, RACES[race_id])
	general.description = garrison.general_name(faction_id)
	general._grug_fixed_level = garrison.GENERAL_LEVEL -- below a King's
	general._grug_visual = function(self)
		return {race = race_id, look = GENERAL_LOOKS[faction_id], royal = "guard",
			armor_line = "metal", level = self._grug_level,
			weapon_family = RACES[race_id].weapon,
			-- His seat king's fixed weapon colours (visual only, lane B).
			weapon_colors = RACES[race_id].colors}
	end
	-- A fresh copy of the guard's PvP-only loot (guard.lua).
	general.drops = grug_mobs.guard_definition(faction_id, "", texture).drops
	general.do_custom = function(self, dtime)
		return king_tick(self, dtime, race_id, boss_id)
	end
	general.on_die = function(self)
		grug_mobs.boss_attempt_reset(boss_id)
		grug_mobs.royal_king_died(self)
	end
	grug_mobs.register_mob(name, general)
	core.registered_entities[name]._grug_pvp_kind = garrison.pvp_kind(name)
	core.registered_entities[name]._grug_no_wander = true -- as a king's
	core.registered_entities[name]._grug_no_tint = true -- as a king's

	local bodyguard = garrison.bodyguard_entity(faction_id)
	local guard = grug_mobs.guard_definition(faction_id,
		grug_mobs.names.required("pvp_fortress_" .. faction_id .. ".bodyguard"), texture)
	local base_tick = guard.do_custom
	guard._grug_fixed_level = 60
	guard._grug_tier = "elite"
	guard._grug_no_leash = true
	guard._grug_leash_range = nil
	guard.do_custom = function(self, dtime)
		self._grug_royal_race = self._grug_royal_race or race_id
		return royal_guard_tick(base_tick, self, dtime, boss_id)
	end
	guard.on_die = function(self) grug_mobs.royal_guard_died(self) end
	grug_mobs.register_mob(bodyguard, guard)
	core.registered_entities[bodyguard]._grug_pvp_kind = garrison.pvp_kind(bodyguard)
end

-- Static authored navigation locations; no live entity or respawn information.
-- `entity` names the dragon's registration (the map's Bosses layer reads its
-- level, Round 47).
function grug_mobs.dragon_map_markers()
	local result = {}
	for id, row in pairs(DRAGONS) do
		result[#result + 1] = {id = "dragon:" .. id, name = row.name, pos = dragon_pos(row),
			entity = row.entity}
	end
	table.sort(result, function(a, b) return a.id < b.id end)
	return result
end

-- The dragon's liveness key (liveness.lua) is its boss id.
local function spawn_dragon(id, row)
	local pos = dragon_pos(row)
	local node = core.get_node_or_nil(pos)
	if not node or node.name == "ignore" then return false end
	-- The next generation, handed in as staticdata so the first activation
	-- already claims it (Round 37 MP): an older copy still on disk is stale
	-- and removes itself when its block loads.
	local key = "dragon:" .. id
	local object = core.add_entity(pos, row.entity, core.serialize({
		_grug_live_key = key, _grug_live_gen = grug_mobs.liveness.next_generation(key)}))
	local ent = object and object:get_luaentity()
	if not ent then return false end
	ent._grug_boss_id = "dragon:" .. id
	ent._grug_perches = {
		dragon_pos(row, 0, 0), dragon_pos(row, 18, 8),
		dragon_pos(row, -15, 12),
	}
	ent._grug_home = ent._grug_perches[1]
	storage:set_string("boss:dragon:" .. id .. ":alive", "1")
	storage:set_string("boss:dragon:" .. id .. ":due", "")
	return true
end

local function dragon_lair_loaded(row)
	local pos = dragon_pos(row)
	local node = core.get_node_or_nil(pos)
	return node and node.name ~= "ignore", pos
end

local DRAGON_RETURN_PIECES = 8

local function warn_dragon(id, row, now, due, pos)
	-- The warning is local to the contested objective. If nobody has the lair
	-- loaded when the base timer expires, `due` is moved forward here so the
	-- next activation receives the full authored minute instead of an instant
	-- respawn.
	local final_due = math.max(due, now + 60)
	storage:set_string("boss:dragon:" .. id .. ":due", tostring(final_due))
	storage:set_string("boss:dragon:" .. id .. ":warned", "1")
	for _, player in ipairs(core.get_connected_players()) do
		local player_pos = player:get_pos()
		if player_pos then
			local dx, dy, dz = player_pos.x - pos.x, player_pos.y - pos.y,
				player_pos.z - pos.z
			if dx * dx + dy * dy + dz * dz <= 160 * 160 then
				core.chat_send_player(player:get_player_name(),
					row.name .. " returns in 60 seconds.")
			end
		end
	end
	grug_sounds.play("dragon_return", pos)
	-- The golden column (180 motes over 8 s) as eight 1 s pieces in a row on
	-- the particle helper (Round 40 PM): the same look, sent only to the
	-- players near the lair instead of one 8 s spawner to everyone.
	for piece = 1, DRAGON_RETURN_PIECES do
		core.after(piece - 1, grug_core.particles.play, "dragon_return",
			{caster = pos, piece = piece})
	end
end

-- A dragon removed without its on_die (the admin's /clear_mobs, a crash
-- between the storage write and the map save) left `alive` set forever
-- (MOC-03). Its liveness record now tells (liveness.lua): missing for a
-- minute while its last known place is active, it counts as lost and gets the
-- ordinary warned return.
local function dragon_lost(id, row, now)
	storage:set_string("boss:dragon:" .. id .. ":alive", "")
	storage:set_string("boss:dragon:" .. id .. ":due", tostring(now))
	storage:set_string("boss:dragon:" .. id .. ":warned", "")
	core.log("action", "[grug_mobs] " .. row.name ..
		" lost without a recorded kill, return released")
end

local BOSS_PASS = 10
local boss_clock = 0
core.register_globalstep(function(dtime)
	boss_clock = boss_clock + dtime
	if boss_clock < BOSS_PASS then return end
	boss_clock = boss_clock - BOSS_PASS
	local now = os.time()
	for id, row in pairs(DRAGONS) do
		if storage:get_string("boss:dragon:" .. id .. ":alive") == "1" then
			if grug_mobs.liveness.watch("dragon:" .. id, BOSS_PASS) == "lost" then
				dragon_lost(id, row, now)
			end
		else
			local due = tonumber(storage:get_string("boss:dragon:" .. id .. ":due")) or 0
			local warned = storage:get_string("boss:dragon:" .. id .. ":warned") == "1"
			local loaded, pos = dragon_lair_loaded(row)
			if loaded and due == 0 and spawn_dragon(id, row) then
				-- First creation is not a respawn and carries no return warning.
			elseif loaded and not warned and due - now <= 60 then
				warn_dragon(id, row, now, due, pos)
			elseif loaded and warned and due <= now and spawn_dragon(id, row) then
				core.chat_send_all(row.name .. " has returned.")
				storage:set_string("boss:dragon:" .. id .. ":warned", "")
			end
		end
	end
end)
