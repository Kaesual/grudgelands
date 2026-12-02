--
-- The boss kit (Round 89.2, round89.2-plan.md §3 "One skill at a time", "The
-- warning line", Flintback's roll; combat_stats.md §3 "Boss skills"): a few
-- helpers a boss's own file plugs together, not a framework. A mob that uses
-- no kit behaves exactly as before. The kit knows no Expedition: what only a
-- room knows (the players of a fight, the room's box, a skill's hit on a
-- player) comes in as a function of the boss's declaration, and
-- grug_expeditions offers the Expedition's answers as grug_mobs.expedition_*
-- calls (docs/technical/modules/expeditions.md).
--
-- THE PUBLIC CALLS
--
--   grug_mobs.boss_kit(name, def, kit)
--     Declares the kit of entity `name` on its definition `def`, before
--     grug_mobs.register_mob(name, def) (it wraps def.do_custom). `kit`:
--       skills   {skill, ...}: the boss's skills (below), in priority order.
--       elite    false (default): the automatic elite wind-up never starts.
--                A table: it stays, with today's numbers (telegraph.lua), as
--                one of the boss's skills under the same one-at-a-time rule:
--                  clip    a clip (below) played for its 2 s, optional;
--                  landed  function(self, at, dir) at the hit: `at` the
--                          floor point in front of him at his reach, `dir`
--                          his horizontal facing; optional.
--                  sight   function(a, b) -> true when the cone's hit
--                          reaches from `a` to `b` (both 1.1 over the feet);
--                          optional, default core.line_of_sight (Round 89.2
--                          DUE: Duewarden passes the traps' rule, which no
--                          floor brand stops).
--       players  function(self) -> {player ObjectRef, ...}: the players of
--                the fight. Default: the living players he is engaged with
--                and his player target. An Expedition boss passes ROOM's
--                call.
--       gap      seconds between the end of one skill (or elite wind-up)
--                and the start of the next; default grug_mobs.KIT_GAP.
--       clear    function(self, why): takes back what his skills left in the
--                world (rings, brands, marks, adds, a heated look), once per
--                attempt, when it ends: why = "reset", "evade", "death" or
--                "gone" (unloaded or removed). Optional.
--
--   A skill (a plain table; the numbers are the boss file's constants):
--       id            a name, unique within the boss.
--       every, first  a timed skill: its first use after `first` seconds of
--                     fight (default `every`), then `every` seconds after the
--                     start of the previous use. Fight time counts only while
--                     the fight has players and stops for nothing else.
--       at            or a health threshold: once per attempt, when his
--                     health falls to this share of the maximum (0.5 = half).
--       armed         or true: an armed skill (Round 91 BOSS, Yokehorn's
--                     window after a payment): due only after
--                     grug_mobs.kit_arm(self, id), once per arming; it goes
--                     after the thresholds and before the timed skills.
--       windup        seconds of wind-up, default 0.
--       clip          the body's clip during the wind-up, optional:
--                     {x = first frame, y = last frame, speed = frames per
--                     second, loop = true|false} (the body table's values).
--       needs_target  true: the use is cut short (why "target") when the
--                     player `start` named in s.target leaves the fight
--                     during the wind-up. Default false: the skill goes on.
--       hold          false: he fights normally after the wind-up while the
--                     use runs. Default true: he holds to its end.
--       start(self, s)       at the start; return false to skip this use (it
--                            counts as used). s.players: the fight's players
--                            now; s.target: a player name the skill may set;
--                            s.windup: this use's wind-up, which it may change.
--       fire(self, s)        at the wind-up's end.
--       step(self, s, dtime) each step after it, until it returns true;
--                            without `step` the use ends with `fire`.
--       undo(self, s, why)   the use was cut short (exactly once): why =
--                            "reset", "evade", "death", "gone", "idle"
--                            (nobody left in the fight) or "target".
--     While a use winds up or holds, he does not swing, shoot, turn or move,
--     and he takes damage as always; the next ordinary swing follows one
--     attack interval after it, the next shot one shot interval. One use runs at a time; a skill that falls
--     due waits until the running one and the gap are over. Health
--     thresholds go first (in list order, so two that fall due together run
--     one after another), then an armed skill (list order), then the timed
--     skill that has waited longest (ties: list order), then the elite
--     wind-up. All state is in self.temp, counted in his own step.
--
--   grug_mobs.kit_arm(self, id) -> bool
--     Makes his armed skill `id` due (Round 91 BOSS): it runs when the use
--     running now and the gap are over, once. False when he has no fight
--     running (no attempt state) or `id` is no armed skill of his.
--
--   grug_mobs.kit_players(self) -> {player, ...}
--     The players of his fight now (the kit's `players`), alive.
--   grug_mobs.kit_running(self) -> id | "elite" | nil
--     The use running now.
--   grug_mobs.kit_warn(self, text) -> count
--     grug_core.warning_line(grug_mobs.kit_players(self), text).
--   grug_mobs.kit_clip(self, clip)
--     Plays `clip` (as above) now; no walk, stand, run, punch or shot clip
--     overwrites it until the use ends or kit_clip(self, nil) (mobs/api.lua
--     set_animation). The death clip always passes.
--   grug_mobs.kit_farthest(self, players) -> player | nil
--     The living player of `players` farthest from him.
--
--   grug_mobs.kit_charge(spec) -> skill
--     The charge (Flintback's roll, written for any boss): a skill table for
--     `kit.skills`. `spec` takes the skill fields id, every, first, at,
--     needs_target and these (defaults in brackets):
--       windup   the curl's seconds [2]; the line is found at its start
--       speed    nodes per second of the travel [10]
--       width    the rolled body's width in nodes [1.8]
--       height   its height in nodes [2]
--       max      the longest line in nodes [40]
--       daze     seconds dazed at the end [1.5]: no attack, no turning, no
--                movement, damage taken as always
--       pick     function(self, s) -> a player or a position to charge
--                toward [the fight's living player farthest away]; a player
--                picked becomes s.target
--       room     function(self) -> {x0, x1, y0, y1, z0, z1} (nodes,
--                inclusive) or nil: the box he never leaves
--       floor    function(self) -> a boss floor's cell set or nil
--                [grug_mobs.boss_floor_of]: the cells he never leaves
--       victims  function(self) -> {player, ...} who can be passed [the
--                fight's players]
--       hit      function(self, player, s): a player the body passed, once
--                per use (the boss's damage; the kit deals none)
--       throw    m/s of the push aside [grug_mobs.knockback_speed(self)]
--       push     function(self, player, from): moves a passed player aside
--                instead of the push (Round 91 BOSS: a push carries a player
--                only v^2/40 nodes on a real client, so a boss that must move
--                him far enough uses a carrier); `from` the point on the line
--                beside him. Optional: grug_core.push_player with `throw`.
--       trail    function(self, s, d0, d1): each step of the travel, after the
--                passed players, the stretch d0..d1 nodes along s.line the
--                body covered (Round 91 BOSS: Yokehorn's furrow). Optional.
--       clips    {curl = clip, roll = clip, dazed = clip}, each optional
--       start    function(self, s) -> false: after the line is found
--                (s.line), e.g. the warning line
--       undo     function(self, s, why)
--     The line runs from his feet straight toward the point, over floor and
--     single steps up or down, as far as the whole body fits: every node
--     column under it has its floor at most one node above or below, head
--     room for its height, no lava or damaging node, inside `room` and, under
--     its middle, on `floor`. It is shown on the floor during the curl (two
--     rails at the body's edges, particle effect "boss_charge_line") and does
--     not follow anyone. A line of zero length skips the curl and travel: he
--     is dazed at once. The travel moves the body along it at `speed`
--     without physics, for any step time; every player of `victims` the body
--     passes is hit once and pushed aside (grug_core.push_player from the
--     line). The end of the travel, hit or not, is his attack for the 15 s
--     rule (grug_mobs.boss_attacked). A Taunt during it changes his target
--     afterwards, never the line. A boss refuses a player's root and slow
--     (grug_mobs.root and grug_mobs.slow, init.lua); a root or a slow on a
--     kit user that is no boss does not act on the charge (curl, travel or
--     daze), its clock runs on, and what is left of it applies afterwards.
--
--   grug_mobs.kit_line(self, toward, spec) -> line
--     The charge's line alone: {length = nodes, dir = {x, z}, stop =
--     "wall" | "drop" | "hazard" | "room" | "floor" | "max", ...}.
--
--   grug_core.warning_line(players, text)            (grug_core/feed.lua)
--     The warning line (ruling 5): `text` in the middle of the screen
--     (hud_layout.anchors.warning, an element of its own) for about 3 s, to
--     each player of the list, with the shipped wind-up sound once to each;
--     a newer line replaces the older one. Returns how many saw it.
--
-- A use ends at a reset (grug_mobs.leash_reset), an evade, a death
-- (grug_mobs.settle_mob_death), the object's removal or unload
-- (mob_class.on_deactivate), or when the fight has nobody left; its undo
-- runs exactly once, its clip stops, and at the attempt's end `kit.clear`
-- runs. The elite wind-up of a kit boss ends with it.
--
-- Cost: nothing for a mob without a kit (telegraph.lua's one lookup). A kit
-- boss pays its players call and a few field tests a step; a charge's line
-- reads at most a few thousand nodes once, at the curl's start (memoised,
-- the navigation's own cell test), and its travel tests the victims a step.
--

local floor, ceil, sqrt, max, min = math.floor, math.ceil, math.sqrt, math.max, math.min

grug_mobs.KIT_GAP = 2 -- s between two uses (and an elite wind-up)

-- entity name -> its kit (telegraph.lua reads it).
local kits = {}
grug_mobs.boss_kits = kits

local function alive(player)
	return player ~= nil and player:get_hp() > 0
end

-- The default players of a fight: the player target and the engaged.
local function default_players(self)
	local out, seen = {}, {}
	local target = self.attack
	if target and core.is_player(target) and alive(target) then
		out[1] = target
		seen[target:get_player_name()] = true
	end
	local t = self.temp
	for name in pairs(t and t.grug_engaged or {}) do
		if not seen[name] then
			local player = core.get_player_by_name(name)
			if alive(player) then
				out[#out + 1] = player
				seen[name] = true
			end
		end
	end
	return out
end

function grug_mobs.kit_players(self)
	local kit = self and kits[self.name]
	if not kit then return {} end
	local out = {}
	for _, player in ipairs((kit.players or default_players)(self) or {}) do
		if alive(player) then out[#out + 1] = player end
	end
	return out
end

function grug_mobs.kit_warn(self, text)
	return grug_core.warning_line(grug_mobs.kit_players(self), text)
end

function grug_mobs.kit_farthest(self, players)
	local pos = self.object and self.object:get_pos()
	if not pos then return nil end
	local best, far
	for _, player in ipairs(players or {}) do
		local at = alive(player) and player:get_pos()
		if at then
			local dx, dz = at.x - pos.x, at.z - pos.z
			local d = dx * dx + dz * dz
			if not far or d > far then best, far = player, d end
		end
	end
	return best
end

local function holds_name(players, name)
	for _, player in ipairs(players) do
		if player:get_player_name() == name then return true end
	end
	return false
end

-- The clip of a use: written to the object; mobs/api.lua set_animation
-- leaves it alone while temp.grug_kit_clip is set (the death clip passes).
-- `animation_current` names no clip of mobs_redo's, so whatever the AI
-- writes after it is played.
function grug_mobs.kit_clip(self, clip)
	local t, object = self.temp, self.object
	if not t or not object then return end
	if clip then
		t.grug_kit_clip = clip
		object:set_animation({x = clip.x, y = clip.y}, clip.speed or 15,
			self.animation and self.animation.frame_blend or 0, clip.loop ~= false)
		self.animation_current = "grug_kit"
	elseif t.grug_kit_clip then
		t.grug_kit_clip = nil
		self.animation_current = "grug_kit"
		if self.state ~= "die" and self.set_animation then self:set_animation("stand") end
	end
end

-- He stops where he is (the fall keeps its speed).
local function halt(self)
	local v = self.object and self.object:get_velocity()
	if v then self.object:set_velocity({x = 0, y = v.y, z = 0}) end
end

local function cbox_of(self)
	local box = self._grug_cbox
	if not box then
		local props = self.object:get_properties()
		box = props and props.collisionbox
	end
	return box or {-0.5, 0, -0.5, 0.5, 1, 0.5}
end

--
-- The skill clock. self.temp.grug_kit: {fight, rest, due = {id -> fight
-- time}, used = {id -> true} (thresholds), armed = {id -> true}, called =
-- {id -> true} (armed skills made due by kit_arm), run = the use running
-- {skill, s, phase, left}, elite = true while the elite wind-up runs, active
-- = the attempt has had a fighting step}.
--
local function new_state(kit)
	local K = {fight = 0, rest = 0, due = {}, used = {}, armed = {}, called = {}}
	for _, skill in ipairs(kit.skills) do
		if skill.every then K.due[skill.id] = skill.first or skill.every end
	end
	return K
end

-- The skill due now: a threshold first (once its health share is reached it
-- stays due, armed, until used), then an armed skill kit_arm called, then the
-- timed skill due longest.
local function due_skill(self, kit, K)
	local share = (self.health or 0) / max(1, self.hp_max or 1)
	local best, best_at, called
	for _, skill in ipairs(kit.skills) do
		if skill.at then
			if not K.used[skill.id] and (K.armed[skill.id] or share <= skill.at) then
				K.armed[skill.id] = true
				return skill
			end
		elseif skill.armed then
			if K.called[skill.id] and not called then called = skill end
		elseif K.fight >= K.due[skill.id] and (not best_at or K.due[skill.id] < best_at) then
			best, best_at = skill, K.due[skill.id]
		end
	end
	return called or best
end

local function after_use(self, kit, K)
	K.run = nil
	K.rest = kit.gap
	grug_mobs.kit_clip(self, nil)
	-- The use was his attack: the ordinary swings and shots resume one interval
	-- later. A held step skipped mobs_redo's step, where `timer` (the shot
	-- clock, mobs/api.lua do_states) advances, so it is restarted as well as
	-- the swing clock (Round 89.2 KIT fix 2).
	self.punch_timer = 0
	self.timer = 0
end

local function cut_use(self, kit, K, why)
	local run = K.run
	if not run then return end
	after_use(self, kit, K)
	if run.skill.undo then run.skill.undo(self, run.s, why) end
end

-- The attempt ends: the use and the elite wind-up stop, the world is cleared.
local function end_attempt(self, kit, why)
	local t = self.temp
	local K = t and t.grug_kit
	if not K then return end
	t.grug_kit = nil
	cut_use(self, kit, K, why)
	grug_mobs.kit_clip(self, nil)
	if t.grug_tg_left or t.grug_telegraph then
		t.grug_tg_left, t.grug_tg_engaged, t.grug_telegraph = nil, nil, nil
		if type(self.update_tag) == "function" then self:update_tag() end
	end
	if K.active and kit.clear then kit.clear(self, why) end
end

-- The wind-up is over: fire, then run or end. True while he holds.
local function fire_use(self, kit, K, run)
	local skill = run.skill
	run.phase = "run"
	if skill.hold == false then grug_mobs.kit_clip(self, nil) end
	if skill.fire then skill.fire(self, run.s) end
	if K.run ~= run then return false end
	if not skill.step then
		after_use(self, kit, K)
		return false
	end
	return skill.hold ~= false
end

local function begin_use(self, kit, K, skill, players)
	if skill.at then
		K.used[skill.id] = true
	elseif skill.armed then
		K.called[skill.id] = nil
	else
		K.due[skill.id] = K.fight + skill.every
	end
	local s = {id = skill.id, players = players, windup = skill.windup or 0}
	if skill.start and skill.start(self, s) == false then return false end
	if self.temp.grug_kit ~= K then return false end
	local run = {skill = skill, s = s, phase = "windup", left = s.windup}
	K.run = run
	halt(self)
	if skill.clip then
		grug_mobs.kit_clip(self, skill.clip)
	elseif self.set_animation then
		self:set_animation("stand")
	end
	if run.left <= 0 then return fire_use(self, kit, K, run) end
	return true
end

-- One step of a kit boss (its wrapped do_custom). True while he holds: the
-- step of mobs_redo's AI (swing, shot, turn, walk, target search) is skipped.
local function kit_step(self, kit, dtime)
	local t = self.temp
	if not t or self.state == "die" or (self.health or 0) <= 0 then return false end
	local K = t.grug_kit
	if t.grug_evading then
		end_attempt(self, kit, "evade")
		return false
	end
	local players = grug_mobs.kit_players(self)
	if #players == 0 then
		if K then cut_use(self, kit, K, "idle") end
		return false
	end
	if not K then
		K = new_state(kit)
		t.grug_kit = K
	end
	K.active = true
	K.fight = K.fight + dtime
	if K.rest > 0 then K.rest = K.rest - dtime end
	local run = K.run
	if run then
		local skill, s = run.skill, run.s
		if run.phase == "windup" then
			if skill.needs_target and s.target and not holds_name(players, s.target) then
				cut_use(self, kit, K, "target")
				return false
			end
			run.left = run.left - dtime
			if run.left > 0 then return true end
			return fire_use(self, kit, K, run)
		end
		s.players = players
		local done = skill.step(self, s, dtime)
		if K.run ~= run then return false end
		if done then
			after_use(self, kit, K)
			return false
		end
		return skill.hold ~= false
	end
	if t.grug_tg_left or K.rest > 0 then return false end
	local skill = due_skill(self, kit, K)
	if not skill then return false end
	return begin_use(self, kit, K, skill, players)
end

function grug_mobs.kit_arm(self, id)
	local kit = self and kits[self.name]
	local K = self and self.temp and self.temp.grug_kit
	if not (kit and K) then return false end
	for _, skill in ipairs(kit.skills) do
		if skill.id == id and skill.armed then
			K.called[id] = true
			return true
		end
	end
	return false
end

function grug_mobs.kit_running(self)
	local t = self and self.temp
	local K = t and t.grug_kit
	if K and K.run then return K.run.skill.id end
	if t and t.grug_tg_left and kits[self.name] then return "elite" end
	return nil
end

-- The elite wind-up under the kit (telegraph.lua asks and tells).
function grug_mobs.kit_elite_may_start(self)
	local kit = kits[self.name]
	local K = self.temp and self.temp.grug_kit
	return kit ~= nil and kit.elite and K ~= nil and not K.run and K.rest <= 0
		and due_skill(self, kit, K) == nil or false
end

function grug_mobs.kit_elite_started(self)
	local kit = kits[self.name]
	local K = self.temp and self.temp.grug_kit
	if K then K.elite = true end
	if kit and kit.elite and kit.elite.clip then grug_mobs.kit_clip(self, kit.elite.clip) end
end

function grug_mobs.kit_elite_resolved(self)
	local kit = kits[self.name]
	local K = self.temp and self.temp.grug_kit
	grug_mobs.kit_clip(self, nil)
	if not (kit and K) then return end
	K.elite = nil
	K.rest = kit.gap
	local landed = kit.elite and kit.elite.landed
	local pos = landed and self.object and self.object:get_pos()
	if pos then
		local dir = core.yaw_to_dir((self.object:get_yaw() or 0) + (self.rotate or 0))
		local reach = self.reach or 3
		landed(self, {x = pos.x + dir.x * reach, y = pos.y + cbox_of(self)[2],
			z = pos.z + dir.z * reach}, dir)
	end
end

function grug_mobs.boss_kit(name, def, kit)
	assert(type(kit) == "table", name .. ": a boss kit is a table")
	kit.skills = kit.skills or {}
	kit.gap = kit.gap or grug_mobs.KIT_GAP
	kit.elite = kit.elite or false
	local ids = {}
	for _, skill in ipairs(kit.skills) do
		assert(type(skill.id) == "string" and not ids[skill.id], name .. ": a skill needs a new id")
		local kinds = (skill.every ~= nil and 1 or 0) + (skill.at ~= nil and 1 or 0) +
			(skill.armed and 1 or 0)
		assert(kinds == 1, name .. " " .. skill.id
			.. ": a skill is timed (every), a health threshold (at) or armed")
		ids[skill.id] = true
	end
	kits[name] = kit
	local own = def.do_custom
	def.do_custom = function(self, dtime, moveresult)
		local hold = kit_step(self, kit, dtime)
		local result
		if own then result = own(self, dtime, moveresult) end
		if hold then return false end
		return result
	end
end

-- The ends of an attempt besides the evade (kit_step): a reset, a death, the
-- object's removal or unload.
local leash_reset = grug_mobs.leash_reset
function grug_mobs.leash_reset(self)
	local kit = self and kits[self.name]
	if kit then end_attempt(self, kit, "reset") end
	return leash_reset(self)
end

local settle_mob_death = grug_mobs.settle_mob_death
function grug_mobs.settle_mob_death(self)
	local kit = kits[self.name]
	if kit then end_attempt(self, kit, "death") end
	return settle_mob_death(self)
end

local old_on_deactivate = mobs.mob_class.on_deactivate
mobs.mob_class.on_deactivate = function(self, removal)
	local kit = kits[self.name]
	if kit then end_attempt(self, kit, "gone") end
	if old_on_deactivate then
		return old_on_deactivate(self, removal)
	end
end

--
-- The charge.
--
local SAMPLE = 0.25 -- nodes between two tested points of a line
local RAIL_PITCH = 0.6 -- nodes between two motes of the shown line
local PLAYER_RADIUS = 0.35 -- a player's half width with a little slack

local nav = mobs.grug_nav

-- The line from feet position `start` toward `toward` for a body of the
-- spec, read with `cell(x, y, z) -> open, ground` (grug_nav's test). See the
-- header. Returns {length, dir, stop, start, levels = {[i] = floor level of
-- point i}, n} (point i at i * SAMPLE nodes; point 0 the start).
local function find_line(start, toward, spec, cell, room, cells)
	local width, height = spec.width or 1.8, spec.height or 2
	local r = width / 2
	local head = max(1, ceil(height - 0.01))
	local fy = floor(start.y + 0.55)
	local line = {start = {x = start.x, y = fy - 0.5, z = start.z}, levels = {[0] = fy},
		n = 0, length = 0, dir = {x = 0, z = 0}, stop = "max"}
	local dx, dz = toward.x - start.x, toward.z - start.z
	local len = sqrt(dx * dx + dz * dz)
	if len < 0.01 then return line end
	local ux, uz = dx / len, dz / len
	line.dir = {x = ux, z = uz}
	local memo = {}
	local function read(x, y, z)
		local k = grug_mobs.boss_floor.key(x, y, z)
		local c = memo[k]
		if c == nil then
			local open, ground = cell(x, y, z)
			c = (open and 1 or 0) + (ground and 2 or 0)
			memo[k] = c
		end
		return c % 2 == 1, c >= 2
	end
	-- The floor level of column (x, z) from level fy, or nil and why.
	local function column(x, z, at)
		local blocked
		for k = 0, head - 1 do
			local open, ground = read(x, at + k, z)
			if not open then
				if not ground then return nil, "hazard" end
				blocked = blocked or k
			end
		end
		if not blocked then
			local open, ground = read(x, at - 1, z)
			if ground then return at end
			if not open then return nil, "hazard" end
			local open2, ground2 = read(x, at - 2, z)
			if ground2 then return at - 1 end
			return nil, open2 and "drop" or "hazard"
		end
		if blocked > 0 then return nil, "wall" end
		for k = 1, head do
			local open, ground = read(x, at + k, z)
			if not open then return nil, ground and "wall" or "hazard" end
		end
		return at + 1
	end
	local xs, zs, gs = {}, {}, {}
	local steps = floor((spec.max or 40) / SAMPLE)
	for i = 1, steps do
		local cx, cz = start.x + ux * i * SAMPLE, start.z + uz * i * SAMPLE
		local count, top, low, why = 0, -math.huge, math.huge, nil
		for x = floor(cx - r + 0.5), floor(cx + r + 0.5) do
			for z = floor(cz - r + 0.5), floor(cz + r + 0.5) do
				local ex = max(0, math.abs(cx - x) - 0.5)
				local ez = max(0, math.abs(cz - z) - 0.5)
				if not why and ex * ex + ez * ez < r * r then
					if room and (x < room.x0 or x > room.x1 or z < room.z0 or z > room.z1) then
						why = "room"
					else
						local g, reason = column(x, z, fy)
						if not g then
							why = reason
						else
							count = count + 1
							xs[count], zs[count], gs[count] = x, z, g
							if g > top then top = g end
							if g < low then low = g end
						end
					end
				end
			end
		end
		if not why and top - low > 1 then why = "drop" end
		if not why and room and (top < room.y0 or top + head - 1 > room.y1) then why = "room" end
		if not why then
			-- The body rides on the highest floor under it: head room there.
			for c = 1, count do
				if gs[c] < top then
					local open = read(xs[c], top + head - 1, zs[c])
					if not open then why = "wall" break end
				end
			end
		end
		if not why and cells then
			local mx, mz = floor(cx + 0.5), floor(cz + 0.5)
			local own
			for c = 1, count do
				if xs[c] == mx and zs[c] == mz then own = gs[c] end
			end
			if not (own and cells[grug_mobs.boss_floor.key(mx, own, mz)]) then why = "floor" end
		end
		if why then
			line.stop = why
			break
		end
		fy = top
		line.levels[i] = top
		line.n = i
	end
	line.length = line.n * SAMPLE
	return line
end
grug_mobs.kit_find_line = find_line

-- Point `d` nodes along the line (feet position).
local function point_at(line, d)
	local i = min(line.n, floor(d / SAMPLE + 1e-6))
	return {x = line.start.x + line.dir.x * d, y = line.levels[i] - 0.5,
		z = line.start.z + line.dir.z * d}
end

local function feet_of(self)
	local pos = self.object and self.object:get_pos()
	if not pos then return nil end
	return {x = pos.x, y = pos.y + cbox_of(self)[2], z = pos.z}
end

function grug_mobs.kit_line(self, toward, spec)
	local start = feet_of(self)
	if not start then return {length = 0, n = 0, dir = {x = 0, z = 0}, stop = "max", levels = {}} end
	local body = {mob = self, wades = false}
	local cell = function(x, y, z) return nav.cell(body, x, y, z) end
	local cells = (spec.floor or grug_mobs.boss_floor_of)(self)
	return find_line(start, toward, spec, cell, spec.room and spec.room(self) or nil, cells)
end

-- The line on the floor: two rails at the body's edges, one effect per rail
-- and stretch of one floor height, for `time` seconds.
local function show_line(line, width, time)
	if line.n <= 0 then return end
	local r = width / 2
	local nx, nz = -line.dir.z * r, line.dir.x * r
	local first = 0
	for i = 1, line.n + 1 do
		if i > line.n or line.levels[i] ~= line.levels[first] then
			local a, b = point_at(line, first * SAMPLE), point_at(line, (i - 1) * SAMPLE)
			local y = line.levels[first] - 0.5 + 0.1
			local n = floor(((i - 1 - first) * SAMPLE) / RAIL_PITCH) + 1
			for side = -1, 1, 2 do
				grug_core.particles.play("boss_charge_line", {time = time, n = n,
					from = {x = a.x + nx * side, y = y, z = a.z + nz * side},
					to = {x = b.x + nx * side, y = y, z = b.z + nz * side}})
			end
			first = i
		end
	end
end

-- The players the body passed between `d0` and `d1` along the line, each
-- once: hit, then pushed aside from the line.
local function pass(self, spec, s, d0, d1)
	local line = s.line
	local a = point_at(line, d0)
	local ux, uz = line.dir.x, line.dir.z
	local reach = (spec.width or 1.8) / 2 + PLAYER_RADIUS
	local height = spec.height or 2
	for _, player in ipairs((spec.victims or grug_mobs.kit_players)(self) or {}) do
		local name = player:get_player_name()
		local p = not s.passed[name] and alive(player) and player:get_pos()
		if p then
			local along = (p.x - a.x) * ux + (p.z - a.z) * uz
			along = max(0, min(d1 - d0, along))
			local c = point_at(line, d0 + along)
			local ox, oz = p.x - c.x, p.z - c.z
			if ox * ox + oz * oz <= reach * reach and p.y >= c.y - 1 and p.y <= c.y + height then
				s.passed[name] = true
				grug_mobs.boss_attacked(self)
				if spec.hit then spec.hit(self, player, s) end
				local from = {x = c.x, y = p.y, z = c.z}
				if ox * ox + oz * oz < 0.0001 then
					from.x, from.z = c.x + uz * 0.1, c.z - ux * 0.1
				end
				if spec.push then
					spec.push(self, player, from)
				else
					grug_core.push_player(player, from,
						spec.throw or grug_mobs.knockback_speed(self), spec.lift)
				end
				if self.temp.grug_kit == nil then return end -- the hit ended the attempt
			end
		end
	end
end

function grug_mobs.kit_charge(spec)
	local clips = spec.clips or {}
	local skill = {id = spec.id, every = spec.every, first = spec.first, at = spec.at,
		needs_target = spec.needs_target, windup = spec.windup or 2, clip = clips.curl,
		undo = spec.undo}
	skill.start = function(self, s)
		local toward
		if spec.pick then
			toward = spec.pick(self, s)
		else
			toward = grug_mobs.kit_farthest(self, s.players)
		end
		if toward and toward.get_pos then
			s.target = toward:get_player_name()
			toward = toward:get_pos()
		end
		if not toward then return false end
		local line = grug_mobs.kit_line(self, toward, spec)
		s.line = line
		if line.dir.x ~= 0 or line.dir.z ~= 0 then
			self.object:set_yaw(core.dir_to_yaw({x = line.dir.x, y = 0, z = line.dir.z})
				- (self.rotate or 0))
		end
		if spec.start and spec.start(self, s) == false then return false end
		if line.length <= 0 then
			s.windup = 0
		else
			show_line(line, spec.width or 1.8, s.windup)
		end
	end
	skill.fire = function(self, s)
		s.travelled, s.passed = 0, {}
		if s.line.length > 0 then
			s.box = cbox_of(self)
			grug_mobs.kit_clip(self, clips.roll)
		else
			s.dazed = spec.daze or 1.5
			grug_mobs.kit_clip(self, clips.dazed)
		end
	end
	skill.step = function(self, s, dtime)
		if s.dazed then
			s.dazed = s.dazed - dtime
			return s.dazed <= 0
		end
		local d0 = s.travelled
		local d1 = min(s.line.length, d0 + (spec.speed or 10) * dtime)
		pass(self, spec, s, d0, d1)
		if self.temp.grug_kit == nil or not self.object:get_pos() then return true end
		if spec.trail and d1 > d0 then spec.trail(self, s, d0, d1) end
		s.travelled = d1
		local feet = point_at(s.line, d1)
		halt(self)
		self.object:move_to({x = feet.x, y = feet.y - s.box[2], z = feet.z}, true)
		if d1 >= s.line.length then
			-- The travel was his attack, hit or not (the coordinator's ruling,
			-- fix 3): curl, travel, daze and the walk back stay inside the
			-- 15 s rule (boss_floor.lua).
			grug_mobs.boss_attacked(self)
			s.dazed = spec.daze or 1.5
			grug_mobs.kit_clip(self, clips.dazed)
		end
		return false
	end
	return skill
end
