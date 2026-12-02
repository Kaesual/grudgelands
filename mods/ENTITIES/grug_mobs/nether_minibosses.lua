-- The Nether's three new mini-bosses and the Worm Nest's brood sacs (Round 91 lane
-- MINIBOSS, round91-plan.md §4 MINIBOSS; the creature draft's mechanics,
-- tools/r90_nether_draft; the bodies and clips of tools/r91_model/HANDOVER.md, frames
-- inclusive at 20 a second): the Lintel Wardens (a pair, `nether_gargoyle_boss_pale` and
-- `_ember`), the Widow of Echoes (`nether_succubus_boss`), the Plumb Collector
-- (`nether_demon_boss`) and the sac (`nether_sac`). Their numbers and rules are
-- nether_cast.lua's (C.WARDENS, C.WIDOW, C.PLUMB, C.SAC, pure); where they stand, their
-- return, the sacs' ripening and the reward are nether_places.lua's. Loaded at the end of
-- nether_mobs.lua, after nether_families.lua, whose pieces it uses
-- (grug_mobs.nether_kit, grug_mobs.nether_family_kit, grug_mobs.nether_carry). Design:
-- docs/design/biomes_mobs.md "Round 91 the Nether's mini-bosses".
--
-- Elite encounters of level 65 like the Cradleback (the elite path scales the bodies by
-- 1.4: the definitions carry the handover's final size divided by it), melee mobs of
-- mobs_redo's between their moves, never saved, silent, no drop of their own (the reward
-- is the ledger's: nether_places.lua). The Wardens and the Plumb Collector are on the
-- boss kit (boss_kit.lua: one move at a time, the wind-up held, every end of an attempt
-- takes its marks back); the Widow keeps the Stillvoice's state machine (her draws ride
-- CAST's carrier, which lets the player go on every exit: nether_families.lua). Every
-- move of a player is a carrier's (a push carries only v^2/40 nodes on a real client);
-- every sight test is the cast's (grug_mobs.nether_sees). No clip ends in a held pose.
local C = grug_mobs.nether_cast
local K = grug_mobs.nether_kit
local F = grug_mobs.nether_family_kit
local WD, WI, PC, SC = C.WARDENS, C.WIDOW, C.PLUMB, C.SAC
local S, D = C.STILLVOICE, C.BANKBREAKER

local PALE = "grug_mobs:nether_gargoyle_boss_pale"
local EMBER = "grug_mobs:nether_gargoyle_boss_ember"
local WIDOW = "grug_mobs:nether_succubus_boss"
local PLUMB = "grug_mobs:nether_demon_boss"
local SAC = "grug_mobs:nether_sac"
local ELITE = 1.4 -- the elite path multiplies size and boxes by this (levels.lua)

local floor, abs, max, min, sqrt = math.floor, math.abs, math.max, math.min, math.sqrt
local function now() return core.get_us_time() / 1e6 end
local function copy(p) return {x = p.x, y = p.y, z = p.z} end
local function up(p, dy) return {x = p.x, y = p.y + dy, z = p.z} end
local function shrink(box)
	local out = {}
	for i = 1, 6 do out[i] = box[i] / ELITE end
	out.rotate = box.rotate
	return out
end
local function dead(ent)
	return not ent or ent.state == "die" or (ent.health or 0) <= 0
end
local function place_of(self)
	return self.temp and self.temp.grug_nether_place
end
-- A kit clip: {x, y, speed, loop}.
local function clip(x, y, loop) return {x = x, y = y, speed = 20, loop = loop or false} end

-- ---- effects (grug_core.particles; tens at once per mini-boss) -----------------------

local register = grug_core.particles.register
local SAMPLE_LINE = {from = {x = 0, y = 0, z = 0}, to = {x = 0, y = 0, z = 8}, time = 2}
-- A line of motes along frame.from..to, one every `spacing` nodes (at most n).
local function line(n, color, size, spacing, life)
	return function(frame)
		local exp = life or max(0.2, min(3, frame.time or 1))
		local count = n
		if frame.from and frame.to then
			local dx, dy, dz = frame.to.x - frame.from.x, frame.to.y - frame.from.y, frame.to.z - frame.from.z
			count = max(2, min(n, math.ceil(sqrt(dx * dx + dy * dy + dz * dz) / spacing) + 1))
		end
		return {{kind = "single", n = count, color = color, mote = true, blend = "add", fade = false,
			glow = 12, shape = {"line", "frame"}, exp = {exp, exp}, size = size}}
	end
end
-- The Wardens' seam through its warning (thin, amber, from arch to arch) and the lintel
-- while it is hard (bright, every tick).
register("nether_seam", line(30, "#ffb040", {2, 2.5}, 0.5), SAMPLE_LINE)
register("nether_lintel", line(30, "#ffe070", {4, 5}, 0.5, 0.6), SAMPLE_LINE)
-- The Widow's turned mask: pale motes at its eye, twice a second through the echo's
-- warning.
register("nether_mask", {{kind = "spawner", n = 5, time = 0.5, color = "#f4f0ff", mote = true,
	blend = "add", glow = 12, shape = {"box", {-0.12, -0.12, -0.12}, {0.12, 0.12, 0.12}},
	vel = {{-0.15, 0, -0.15}, {0.15, 0.3, 0.15}}, exp = {0.4, 0.7}, size = {1.4, 2.2}}})
-- The weight's shadow: a ring on the floor round the mark and a smaller one inside it,
-- for the mark's time.
register("nether_shadow", function(frame)
	local life = max(0.2, min(3, frame.time or 2))
	return {
		{kind = "single", n = 18, color = "#ff8a2a", mote = true, blend = "add", fade = false, glow = 12,
			shape = {"disc", {0, 0.1, 0}, C.PLUMB.shadow, true}, exp = {life, life}, size = {3, 3.5}},
		{kind = "single", n = 8, color = "#ffc060", mote = true, blend = "add", fade = false, glow = 12,
			shape = {"disc", {0, 0.1, 0}, C.PLUMB.shadow / 2, true}, exp = {life, life}, size = {2.5, 3}},
	}
end, {time = 2})
-- The weight's strike: brass dust thrown up round the mark.
register("nether_weight", {{kind = "spawner", n = 24, time = 0.3, color = "#c8a050", mote = true,
	glow = 8, shape = {"box", {-0.6, 0, -0.6}, {0.6, 0.2, 0.6}},
	vel = {{-1.5, 1, -1.5}, {1.5, 3, 1.5}}, acc = {0, -6, 0}, exp = {0.4, 0.8}, size = {2, 3.5}}})
-- A ripening sac: pale motes rising off it, twice a second through its last seconds.
register("nether_sac_ripe", {{kind = "spawner", n = 4, time = 0.5, color = "#f0e0b8", mote = true,
	blend = "add", glow = 10, shape = {"box", {-0.25, 0.2, -0.25}, {0.25, 0.6, 0.25}},
	vel = {{-0.1, 0.4, -0.1}, {0.1, 0.9, 0.1}}, exp = {0.4, 0.6}, size = {1.2, 1.8}}})

-- ---- the Lintel Wardens -------------------------------------------------------------

local SEAM_SEND, SEAM_RECEIVE, SEAM_BREAK = clip(133, 151, true), clip(152, 170, true), clip(171, 183)

-- The pair's state is its place's (`place.pair`: turn, the next seam's time, the seam
-- running, the two objects by their index: 1 the pale one, 2 the ember one).
local function pair_of(self)
	local place = place_of(self)
	return place and place.pair
end
local function twin_of(self)
	local pair = pair_of(self)
	local o = pair and pair.members[3 - (self._lw_index or 1)]
	local ent = o and o:get_pos() and o:get_luaentity()
	if dead(ent) then return nil end
	return ent
end

-- Its role in the seam running now (ONE HIT BOX: C.warden_factor): "send", "receive" or
-- nil (no seam, or it is breaking).
function grug_mobs.nether_warden_role(self)
	local pair = pair_of(self)
	local seam = pair and pair.seam
	if not seam or seam.broke then return nil end
	if seam.sender == self.object then return "send" end
	if seam.receiver == self.object then return "receive" end
	return nil
end

-- The seam ends (its time, either Warden's fall, a reset, the kit's cut): both fight on.
local function end_seam(pair)
	local seam = pair and pair.seam
	if not seam then return end
	pair.seam = nil
	for _, o in ipairs({seam.sender, seam.receiver}) do
		local ent = o:get_pos() and o:get_luaentity()
		if ent and not dead(ent) then
			K.warning(ent, false)
			grug_mobs.kit_clip(ent, nil)
		end
	end
end

-- The players near the seam, for its warning line.
local function seam_players(self, a, b)
	local mid = {x = (a.x + b.x) / 2, y = (a.y + b.y) / 2, z = (a.z + b.z) / 2}
	local out = {}
	for _, v in ipairs(K.victims(self, mid, vector.distance(a, b) / 2 + 12)) do out[#out + 1] = v.obj end
	return out
end

local seam_skill = {
	id = "seam",
	-- (polled: the pair's own clock decides, `pair.next_at`, and whose turn it is)
	every = 0.5, first = 0.5,
	windup = WD.warn,
	clip = SEAM_SEND,
	start = function(self, s)
		local pair = pair_of(self)
		if not pair then return false end
		local t = now()
		if not pair.next_at then
			pair.next_at = t + WD.first
			return false
		end
		if pair.seam or t < pair.next_at or pair.turn ~= self._lw_index then return false end
		local twin = twin_of(self)
		local a = self.object:get_pos()
		local b = twin and twin.object:get_pos()
		if not (a and b) then return false end
		local dx, dz = b.x - a.x, b.z - a.z
		local d = sqrt(dx * dx + dz * dz)
		-- rock between them: no seam (tried again in a second)
		if d < WD.min_len or d > WD.max_len or not grug_mobs.nether_sees(up(a, WD.eye), up(b, WD.eye)) then
			pair.next_at = t + 1
			return false
		end
		pair.seam = {sender = self.object, receiver = twin.object, a = copy(a), b = copy(b), t = 0, tick = 0}
		pair.next_at = t + WD.every
		pair.turn = 3 - self._lw_index
		-- they face each other and hold still (the receiver through its own step)
		K.turn_to(self, a, b)
		K.turn_to(twin, b, a)
		twin:set_velocity(0)
		grug_mobs.kit_clip(twin, SEAM_RECEIVE)
		K.warning(self, true)
		-- the band on the floor along both its edges, and the seam from arch to arch
		local rx, rz = dz / d * WD.half, -dx / d * WD.half
		local height = F.height_fn(F.feet(a))
		local fy = floor(a.y + 0.5)
		for side = -1, 1, 2 do
			F.mark_line(height, {x = a.x + rx * side, z = a.z + rz * side},
				{x = b.x + rx * side, z = b.z + rz * side}, fy, WD.warn)
		end
		K.effect("nether_seam", {from = up(a, WD.eye), to = up(b, WD.eye), time = WD.warn})
		grug_core.warning_line(seam_players(self, a, b), WD.line)
	end,
	fire = function(self, s)
		local seam = pair_of(self) and pair_of(self).seam
		if not seam or seam.sender ~= self.object then return end
		K.warning(self, false)
		seam.hard, seam.t, seam.tick = true, 0, 0
	end,
	step = function(self, s, dtime)
		local pair = pair_of(self)
		local seam = pair and pair.seam
		if not seam or seam.sender ~= self.object then return true end
		-- either one fallen: the seam ends at once, the survivor fights on alone
		local twin = seam.receiver:get_pos() and seam.receiver:get_luaentity()
		if dead(twin) then
			end_seam(pair)
			return true
		end
		seam.t = seam.t + dtime
		if not seam.broke then
			seam.tick = seam.tick - dtime
			if seam.tick <= 0 then
				seam.tick = seam.tick + WD.tick
				local a, b = seam.a, seam.b
				K.effect("nether_lintel", {from = up(a, WD.eye), to = up(b, WD.eye)})
				local mid = {x = (a.x + b.x) / 2, y = (a.y + b.y) / 2, z = (a.z + b.z) / 2}
				-- every player whose feet stand in its band (a body does not stop it)
				for _, v in ipairs(K.victims(self, mid, vector.distance(a, b) / 2 + 2)) do
					if C.on_seam(a, b, v.pos) then K.hit_still(self, v.obj, WD.tick_mult) end
				end
			end
			if seam.t >= WD.hard then
				seam.broke, seam.t = true, 0
				grug_mobs.kit_clip(self, SEAM_BREAK)
				grug_mobs.kit_clip(twin, SEAM_BREAK)
			end
			return false
		end
		if seam.t >= WD.seam_break then
			end_seam(pair)
			return true
		end
		return false
	end,
	undo = function(self)
		local pair = pair_of(self)
		if pair and pair.seam and pair.seam.sender == self.object then end_seam(pair) end
	end,
}

-- The kit's end of a Warden's attempt: a reset or an evade takes the pair home together
-- (its twin resets too, a fallen twin comes back: nether_places.lua NP.restore_pair, the
-- ledger cleared by the reset); a death or an unload takes only the seam (above).
local function warden_clear(self, why)
	local pair = pair_of(self)
	if not pair then return end
	if pair.seam and (pair.seam.sender == self.object or pair.seam.receiver == self.object) then
		end_seam(pair)
	end
	if (why == "reset" or why == "evade") and not pair.resetting then
		pair.resetting = true
		pair.next_at, pair.turn = nil, 1
		local twin = twin_of(self)
		if twin and twin.attack then
			grug_mobs.reset_home(twin)
		elseif not twin and grug_mobs.nether then
			grug_mobs.nether.restore_pair(place_of(self))
		end
		pair.resetting = nil
	end
end

local function warden_step(self, dtime)
	local pos = self.object:get_pos()
	if not pos then return false end
	if grug_mobs.nether then grug_mobs.nether.leash_tick(self, pos, dtime) end
	local pair = pair_of(self)
	local seam = pair and pair.seam
	-- the receiver holds still through the seam, turned to its sender
	if seam and seam.receiver == self.object then
		local sender = seam.sender:get_pos() and seam.sender:get_luaentity()
		if dead(sender) then
			end_seam(pair)
			return
		end
		self:set_velocity(0)
		K.turn_to(self, pos, sender.object:get_pos())
		return false
	end
end

local function warden_def(mesh, skin)
	return K.base({
		description = "Lintel Warden",
		_grug_tier = "elite",
		_grug_hp_scale = WD.hp_scale,
		_grug_leash_range = WD.leash,
		attack_type = "dogfight", reach = 2, pathfinding = 1,
		walk_velocity = 1.5, run_velocity = 4, walk_chance = 0,
		jump = true, jump_height = 4, stepheight = 1.1, knock_back = false,
		view_range = 14, group_attack = true,
		mesh = mesh,
		textures = {{skin}},
		visual_size = {x = 1 / ELITE, y = 1 / ELITE},
		collisionbox = shrink({-0.6, 0, -0.55, 0.6, 2.25, 0.55}),
		selectionbox = shrink({-1.08, 0, -0.7, 1.08, 2.8, 1, rotate = true}),
		animation = {
			frame_blend = K.FRAME_BLEND,
			stand_start = 0, stand_end = 40, stand_speed = 20, stand_loop = true,
			walk_start = 41, walk_end = 57, walk_speed = 20, walk_loop = true,
			run_start = 41, run_end = 57, run_speed = 30, run_loop = true,
			punch_start = 58, punch_end = 69, punch_speed = 20, punch_loop = false,
			die_start = 70, die_end = 87, die_speed = 20, die_loop = false,
			seam_send_start = 133, seam_send_end = 151, seam_send_speed = 20, seam_send_loop = true,
			seam_receive_start = 152, seam_receive_end = 170, seam_receive_speed = 20,
			seam_receive_loop = true,
			seam_break_start = 171, seam_break_end = 183, seam_break_speed = 20, seam_break_loop = false,
		},
		drops = {},
		do_custom = warden_step,
	})
end

for name, look in pairs({[PALE] = "pale", [EMBER] = "ember"}) do
	local def = warden_def("grug_mobs_nether_gargoyle_boss_" .. look .. ".b3d",
		"grug_mobs_nether_gargoyle_boss_" .. look .. ".png")
	grug_mobs.register_disposition(name, "aggressive")
	grug_mobs.boss_kit(name, def, {skills = {seam_skill}, clear = warden_clear})
	grug_mobs.register_mob(name, def)
end

-- ---- the Widow of Echoes ------------------------------------------------------------

-- The draw ends: the player let go where the carrier stands.
local function let_go(st)
	local carrier = st.carrier
	st.carrier = nil
	if not carrier then return end
	local cp = carrier:get_pos()
	local player = st.target
	if player and player:get_pos() and player:get_attach() == carrier then
		player:set_detach()
		if cp then player:set_pos(cp) end
	end
	carrier:remove()
end

-- Her eye for a sight test: her own (1.6 over her feet) or a mask's (C.WIDOW.masks).
local function eye_of(self, pos, mask)
	if not mask then return up(pos, 1.6) end
	return C.at_offset(pos, self.object:get_yaw() or 0, WI.masks[mask])
end
local function sees_from(eye, pp)
	return grug_mobs.nether_sees(eye, {x = pp.x, y = pp.y + 1.2, z = pp.z})
end

-- The players of her fight (her warning lines go to them).
local function her_fight(self, pos)
	local out = {}
	for _, obj in ipairs(core.get_objects_inside_radius(pos, S.range + 8)) do
		if core.is_player(obj) and K.wanted(self, obj) then out[#out + 1] = obj end
	end
	return out
end

-- A move's end: the player let go, the next phase begun.
local function widow_to(self, st, phase, reason)
	let_go(st)
	K.warning(self, false)
	st.phase, st.t, st.reason, st.broken = phase, 0, reason or st.reason, nil
	if phase == "release" then
		st.drain = C.drains(reason)
		self.animation_current = nil
		K.clip(self, "release")
	elseif phase == "fold" then
		self.animation_current = nil
		K.clip(self, "fold")
	elseif phase == nil then
		st.rest, st.target, st.mask = WI.rest, nil, nil
		self.animation_current = nil
	end
end

-- A companion's hit (any other player's) breaks her warning and draw, and her echo (the
-- lit face: one hit box) (nether_places.lua punches).
function grug_mobs.nether_widow_hit(self, hitter)
	local st = self.temp and self.temp.grug_nf
	if st and (st.phase == "warn" or st.phase == "draw" or st.phase == "echo" or st.phase == "echo_draw") and
			hitter and core.is_player(hitter) and hitter ~= st.target then
		st.broken = true
	end
end

-- The draw itself from `mask` (nil: her own): along the floor toward her (C.draw_end), on
-- CAST's carrier, which she holds (`_owner`: it lets him go when she can no longer hold
-- him). True when he rides it.
local function draw(self, st, pos, target)
	local tp = target:get_pos()
	local height = tp and F.height_fn(F.feet(tp))
	local to = height and C.draw_end(height, F.feet(tp), pos)
	if not to then return false end
	st.to = {x = to.x, y = to.y - 0.5, z = to.z}
	local carrier = grug_mobs.nether_carry(target, st.to, S.hold + 0.5, self.object)
	if not carrier then return false end
	st.carrier = carrier
	return true
end

-- Her echo's target: a player of her fight 3 to 12 nodes off, riding nothing, whom the
-- mask on his side sees (another than her draw's first, else him). {player, mask} or nil.
local function echo_pick(self, pos, first)
	local best, best_mask, best_score
	local yaw = self.object:get_yaw() or 0
	for _, obj in ipairs(core.get_objects_inside_radius(pos, S.range)) do
		local op = core.is_player(obj) and obj:get_pos()
		if op and not obj:get_attach() and K.wanted(self, obj) then
			local dx, dz = op.x - pos.x, op.z - pos.z
			local d = sqrt(dx * dx + dz * dz)
			local mask = C.echo_side(yaw, pos, op)
			if d >= S.reach_min and d <= S.range and sees_from(eye_of(self, pos, mask), op) then
				local score = (obj ~= first and 100 or 0) + d
				if not best_score or score > best_score then best, best_mask, best_score = obj, mask, score end
			end
		end
	end
	return best, best_mask
end

local ECHO_CLIP = {r = "echo_r", l = "echo_l"}

local function widow_step(self, dtime)
	local pos = self.object:get_pos()
	if not pos then return false end
	local t = K.temp(self)
	-- the elite's frontal wind-up never starts: her cycle is her fight (as the Cradleback's)
	t.grug_tg_cd = 10
	if grug_mobs.nether then grug_mobs.nether.leash_tick(self, pos, dtime) end
	local st = t.grug_nf
	if not st then
		st = {rest = WI.rest, drawn = {}}
		t.grug_nf = st
	end
	local stunned = K.after_stun(self, t, dtime, core.get_us_time())
	st.rest = max(0, (st.rest or 0) - dtime)
	local target = st.target
	if stunned and (st.phase == "warn" or st.phase == "draw") then
		widow_to(self, st, "release", "stun")
	elseif stunned and (st.phase == "echo" or st.phase == "echo_draw") then
		widow_to(self, st, "fold", "stun")
	end
	if not st.phase then
		target = self.attack
		if not target then
			st.rest = WI.rest
			return nil
		end
		if not (self.state == "attack" and st.rest <= 0 and K.wanted(self, target)) then return nil end
		-- whom she reaches for: the Stillvoice's choice (her target if he keeps off, else
		-- the farthest who does), in her own sight
		local pick, best
		for _, obj in ipairs(core.get_objects_inside_radius(pos, S.range)) do
			local op = core.is_player(obj) and obj:get_pos()
			if op and not obj:get_attach() and K.wanted(self, obj) then
				local dx, dz = op.x - pos.x, op.z - pos.z
				local d = sqrt(dx * dx + dz * dz)
				if d >= S.reach_min and d <= S.range and sees_from(eye_of(self, pos), op) then
					local score = obj == target and math.huge or d
					if not best or score > best then pick, best = obj, score end
				end
			end
		end
		if not pick then return nil end
		st.phase, st.t, st.target, st.broken, st.spark, st.first = "warn", 0, pick, nil, 0, pick
		self:set_velocity(0)
		K.turn_to(self, pos, pick:get_pos())
		K.warning(self, true)
		self.animation_current = nil
		K.clip(self, "stand")
		grug_core.warning_line(her_fight(self, pos), WI.line:format(pick:get_player_name()))
		return false
	end
	st.t = st.t + dtime
	local valid = F.living(target) and K.wanted(self, target)
	local phase = st.phase
	if phase == "warn" or phase == "echo" then
		if not valid or st.broken then
			widow_to(self, st, phase == "warn" and "release" or "fold", "broken")
			return false
		end
		local tp = target:get_pos()
		local mask = phase == "echo" and st.mask or nil
		if phase == "warn" then K.turn_to(self, pos, tp) end
		st.spark = st.spark - dtime
		if st.spark <= 0 then
			st.spark = 0.5
			if mask then
				K.effect("nether_mask", {caster = eye_of(self, pos, mask)})
			else
				K.effect("nether_palm", {caster = K.at_offset(pos, self.object:get_yaw() or 0,
					{x = -0.634, y = 1.99, z = 0.113})})
			end
		end
		if st.t < (mask and WI.echo_warn or WI.warn) then return false end
		local after = phase == "warn" and "release" or "fold"
		if not sees_from(eye_of(self, pos, mask), tp) or target:get_attach() then
			widow_to(self, st, after, "sight")
			return false
		end
		-- the Hall of Voices' boon: her first draw on him breaks at once (hers as a
		-- Stillvoice's)
		local name = target:get_player_name()
		local ward = grug_core.get_status and grug_core.get_status(target, C.VOICE_WARD) ~= nil
		if ward and not st.drawn[name] then
			st.drawn[name] = true
			grug_core.flash(target, "Her draw breaks on you")
			widow_to(self, st, after, "ward")
			return false
		end
		st.drawn[name] = true
		if not draw(self, st, pos, target) then
			widow_to(self, st, after, "floor")
			return false
		end
		st.phase, st.t = phase == "warn" and "draw" or "echo_draw", 0
		if phase == "warn" then K.clip(self, "draw") end
		return false
	elseif phase == "draw" or phase == "echo_draw" then
		local carrier = st.carrier
		local cp = carrier and carrier:get_pos()
		if phase == "draw" and st.t >= WI.draw_clip and self.animation_current == "draw" then
			K.clip(self, "draw_hold")
		end
		local reason
		if not (valid and cp and target:get_attach() == carrier) then
			reason = "broken"
		else
			local dx, dz = st.to.x - cp.x, st.to.z - cp.z
			reason = C.draw_released(st.t, sqrt(dx * dx + dz * dz),
				sees_from(eye_of(self, pos, phase == "echo_draw" and st.mask or nil), cp), st.broken)
			if phase == "draw" then K.turn_to(self, pos, cp) end
		end
		if reason then widow_to(self, st, phase == "draw" and "release" or "fold", reason) end
		return false
	elseif phase == "release" then
		if st.t < WI.release then return false end
		if st.drain and valid then
			st.phase, st.t, st.pulsed = "drain", 0, false
			K.clip(self, "drain")
			return false
		end
		st.phase = "echo_pick"
	elseif phase == "drain" then
		if not st.pulsed and st.t >= WI.drain_at then
			st.pulsed = true
			-- the Stillvoice's drain: only while he is in her range and sight
			local tp = valid and target:get_pos()
			local dx, dz = tp and tp.x - pos.x or 0, tp and tp.z - pos.z or 0
			if tp and dx * dx + dz * dz <= S.range * S.range and sees_from(eye_of(self, pos), tp) then
				local before = target:get_hp()
				if K.hit_still(self, target, WI.drain_mult) then
					local took = before - target:get_hp()
					local amount = floor((self.damage or 1) * WI.drain_mult)
					if took > 0 then
						self.health = min(self.hp_max or self.health, (self.health or 0) + min(amount, took))
						if type(self.update_tag) == "function" then self:update_tag() end
					end
				end
			end
		end
		if st.t < WI.drain then return false end
		st.phase = "echo_pick"
	elseif phase == "fold" then
		if st.t >= WI.fold then widow_to(self, st, nil) end
		return false
	end
	if st.phase == "echo_pick" then
		-- her trick: a mask turns toward a second aisle (another player than the first if
		-- one is there), lit for its warning
		local who, mask = echo_pick(self, pos, st.first)
		if not who then
			widow_to(self, st, "fold", "none")
			return false
		end
		st.phase, st.t, st.target, st.mask, st.broken, st.spark = "echo", 0, who, mask, nil, 0
		self:set_velocity(0)
		K.warning(self, true)
		self.animation_current = nil
		K.clip(self, ECHO_CLIP[mask])
		grug_core.warning_line(her_fight(self, pos), WI.echo_line:format(who:get_player_name()))
		return false
	end
	return false
end

grug_mobs.register_disposition(WIDOW, "aggressive")
grug_mobs.register_mob(WIDOW, K.base({
	description = "Widow of Echoes",
	_grug_tier = "elite",
	_grug_hp_scale = WI.hp_scale,
	_grug_leash_range = 20,
	attack_type = "dogfight", reach = 2, pathfinding = 1,
	-- (the Stillvoice's pace: she draws a player back, she does not run him down)
	walk_velocity = 1.2, run_velocity = 2.5, walk_chance = 0,
	jump = true, jump_height = 4, stepheight = 1.1, knock_back = false,
	view_range = 14, group_attack = true,
	mesh = "grug_mobs_nether_succubus_boss.b3d",
	textures = {{"grug_mobs_nether_succubus_boss.png"}},
	visual_size = {x = 1 / ELITE, y = 1 / ELITE},
	collisionbox = shrink({-0.475, 0, -0.42, 0.475, 2.42, 0.42}),
	selectionbox = shrink({-1.23, 0, -0.51, 1.23, 2.85, 0.53, rotate = true}),
	animation = {
		frame_blend = K.FRAME_BLEND,
		stand_start = 0, stand_end = 40, stand_speed = 20, stand_loop = true,
		walk_start = 41, walk_end = 73, walk_speed = 20, walk_loop = true,
		run_start = 41, run_end = 73, run_speed = 30, run_loop = true,
		punch_start = 74, punch_end = 83, punch_speed = 20, punch_loop = false,
		die_start = 84, die_end = 104, die_speed = 20, die_loop = false,
		draw_start = 105, draw_end = 110, draw_speed = 20, draw_loop = false,
		draw_hold_start = 111, draw_hold_end = 135, draw_hold_speed = 20, draw_hold_loop = true,
		release_start = 136, release_end = 147, release_speed = 20, release_loop = false,
		drain_start = 148, drain_end = 161, drain_speed = 20, drain_loop = false,
		echo_r_start = 162, echo_r_end = 180, echo_r_speed = 20, echo_r_loop = true,
		echo_l_start = 181, echo_l_end = 199, echo_l_speed = 20, echo_l_loop = true,
		fold_start = 200, fold_end = 220, fold_speed = 20, fold_loop = false,
	},
	drops = {},
	do_custom = widow_step,
}))

-- ---- the Plumb Collector ------------------------------------------------------------

local GUST, MARK, DROP, HAUL, LAND = clip(123, 138), clip(155, 175, true), clip(176, 184), clip(185, 207),
	clip(139, 154)

-- His gust: the Bankbreaker's (C.BANKBREAKER: the strip, the throw toward his left along
-- the floor, half under Stone Ward; rock or a rib between them breaks it).
local gust_skill = {
	id = "gust", every = PC.gust_every, first = PC.gust_first,
	windup = D.gust_warn,
	start = function(self, s)
		local target = self.attack
		local tp = target and target:get_pos()
		local pos = self.object:get_pos()
		if not (tp and pos and K.wanted(self, target)) then return false end
		local dx, dz = tp.x - pos.x, tp.z - pos.z
		local d = sqrt(dx * dx + dz * dz)
		if d < 0.5 then dx, dz, d = 0, 1, 1 end
		s.fx, s.fz = dx / d, dz / d
		self.object:set_yaw(C.yaw_of(s.fx, s.fz))
		F.strip_marks(pos, s.fx, s.fz, D.gust_warn)
		K.warning(self, true)
	end,
	fire = function(self, s)
		K.warning(self, false)
		grug_mobs.kit_clip(self, GUST)
		s.t, s.pushed = 0, false
	end,
	step = function(self, s, dtime)
		s.t = s.t + dtime
		if not s.pushed and s.t >= D.gust_at then
			s.pushed = true
			local pos = self.object:get_pos()
			for _, v in ipairs(pos and K.victims(self, pos, D.strip_to + D.strip_half + 1) or {}) do
				local along, lateral = C.lane_frame(pos, s.fx, s.fz, v.pos)
				if C.in_strip(along, lateral) and v.pos.y > pos.y - 1.5 and v.pos.y < pos.y + 2.5 and
						F.sees(pos, v.pos, 1.5) then
					local warded = grug_core.get_status and grug_core.get_status(v.obj, C.STONE_WARD) ~= nil
					local dir, dist = C.gust_throw(s.fx, s.fz, warded)
					K.hit_still(self, v.obj, D.gust_mult)
					F.throw(v.obj, dir, dist)
				end
			end
		end
		return s.t >= D.gust
	end,
	undo = function(self) K.warning(self, false) end,
}

-- The rows of air over the feet row `fy` of column (x, z), at most `cap` (a walkable,
-- unknown or unloaded node ends them).
local function headroom(x, fy, z, cap)
	for d = 0, cap - 1 do
		local node = core.get_node_or_nil({x = x, y = fy + d, z = z})
		if not node then return d end
		if node.name ~= "air" then
			local def = core.registered_nodes[node.name]
			if not def or def.walkable then return d end
		end
	end
	return cap
end

-- Where he hangs the weight over `mark` (a walking cell's feet): his standing cell for a
-- facing (C.plumb_stand), tried round the bearing from where he is, the first whose
-- column is a walking cell within a row of the mark's, with no blocked cell beside it (the
-- walk data's clearance: his body is two nodes wide) and four rows of air over it (his
-- body); and how far he lifts there (C.plumb_lift over its rows of air). {stand (feet),
-- yaw, lift} or nil.
local function plumb_spot(pos, mark)
	local N = rawget(_G, "grug_mapgen") and grug_mapgen.nether
	local f = N and N.ready and N.walk_at and N.walk_at(mark)
	if not f then return nil end
	local base = C.yaw_of(mark.x - pos.x, mark.z - pos.z)
	for k = 0, 15 do
		local yaw = base + (k % 2 == 0 and 1 or -1) * math.ceil(k / 2) * math.pi / 8
		local stand = C.plumb_stand(mark, yaw)
		local sx, sz = floor(stand.x + 0.5), floor(stand.z + 0.5)
		local y, clear = C.grid_feet(f, sx, sz)
		if y and clear and abs(y - mark.y) <= 1 and clear >= 2 then
			local rows = headroom(sx, y, sz, PC.rows)
			if rows >= 4 then
				return {stand = {x = stand.x, y = y, z = stand.z}, yaw = yaw, lift = C.plumb_lift(rows),
					rows = rows}
			end
		end
	end
	return nil
end
grug_mobs.nether_headroom = headroom

-- His weight (the header of C.PLUMB): the mark and his rise through the wind-up (his own
-- step moves him: plumb_step), the drop at its beat, the haul, the landing.
local plumb_skill = {
	id = "plumb", every = PC.plumb_every, first = PC.plumb_first,
	windup = PC.mark, clip = MARK,
	start = function(self, s)
		local pos = self.object:get_pos()
		if not pos then return false end
		-- the farthest player of his fight within his reach, in his sight
		local who, far
		for _, player in ipairs(s.players) do
			local pp = player:get_pos()
			local dx, dz = pp.x - pos.x, pp.z - pos.z
			local d = dx * dx + dz * dz
			-- (only a player within his room's reach of his home: he never leaves his islet
			-- and spans for a far mark; fix round 1, the review's backlog)
			local home = self._grug_home or pos
			local hx, hz = pp.x - home.x, pp.z - home.z
			if K.wanted(self, player) and d <= PC.reach * PC.reach and F.sees(pos, pp, 2) and
					hx * hx + hz * hz <= PC.room * PC.room and (not far or d > far) then
				who, far = player, d
			end
		end
		local pp = who and who:get_pos()
		local N = rawget(_G, "grug_mapgen") and grug_mapgen.nether
		local f = pp and N and N.ready and N.walk_at and N.walk_at(pp)
		local cell = f and C.snap(f, {x = floor(pp.x + 0.5), y = floor(pp.y + 0.5), z = floor(pp.z + 0.5)})
		local spot = cell and plumb_spot(pos, cell)
		if not spot then return false end
		s.mark, s.spot, s.from, s.t0 = cell, spot, copy(pos), now()
		s.glide = min(PC.mark - 0.2, max(PC.rise, vector.distance(pos, spot.stand) / 8))
		self.temp.pc = s
		self.object:set_yaw(spot.yaw)
		-- no fall while he hangs in the air (mobs_redo falling(): its acceleration)
		self.disable_falling = true
		self.object:set_acceleration({x = 0, y = 0, z = 0})
		K.warning(self, true)
		K.effect("nether_shadow", {caster = {x = cell.x, y = cell.y - 0.5, z = cell.z}, time = PC.mark + 0.25})
		grug_core.warning_line(s.players, PC.line:format(who:get_player_name()))
	end,
	fire = function(self, s)
		K.warning(self, false)
		grug_mobs.kit_clip(self, DROP)
		s.phase, s.t = "drop", 0
	end,
	step = function(self, s, dtime)
		s.t = s.t + dtime
		if s.phase == "drop" then
			if not s.hit and s.t >= PC.drop_at then
				s.hit = true
				local mark = s.mark
				K.effect("nether_weight", {caster = {x = mark.x, y = mark.y - 0.5, z = mark.z}})
				for _, v in ipairs(K.victims(self, mark, PC.shadow + 2)) do
					if C.in_shadow(mark, {x = v.pos.x, y = floor(v.pos.y + 0.5), z = v.pos.z}) then
						K.hit_still(self, v.obj, PC.drop_mult)
					end
				end
			end
			if s.t >= PC.drop then
				s.phase, s.t = "haul", 0
				grug_mobs.kit_clip(self, HAUL)
			end
		elseif s.phase == "haul" then
			if s.t >= PC.haul then
				s.phase, s.t = "land", 0
				grug_mobs.kit_clip(self, LAND)
			end
		elseif s.phase == "land" then
			local st = s.spot.stand
			local frac = min(1, s.t / PC.land)
			local p = {x = st.x, y = st.y - 0.5 + s.spot.lift * (1 - frac), z = st.z}
			self.object:set_velocity({x = 0, y = 0, z = 0})
			self.object:set_pos(p)
			if s.t >= PC.land then return true end
		end
		return false
	end,
	undo = function(self, s, why)
		K.warning(self, false)
		-- down at once where he hangs (a reset, a death, nobody left)
		if why ~= "gone" and s.spot and self.object:get_pos() then
			local st = s.spot.stand
			self.object:set_pos({x = st.x, y = st.y - 0.5, z = st.z})
		end
	end,
}

-- The weight's end (done or cut): he falls again by mobs_redo's rule.
local function plumb_grounded(self)
	if self.temp then self.temp.pc = nil end
	self.disable_falling = nil
end

local function plumb_step(self, dtime)
	local pos = self.object:get_pos()
	if not pos then return false end
	if grug_mobs.nether then grug_mobs.nether.leash_tick(self, pos, dtime) end
	local s = self.temp and self.temp.pc
	if s and grug_mobs.kit_running(self) ~= "plumb" then
		plumb_grounded(self)
		s = nil
	end
	-- through the mark: he glides to his spot and rises, the weight over the shadow
	if s and not s.phase then
		local frac = min(1, (now() - s.t0) / s.glide)
		local st = s.spot.stand
		local p = {x = s.from.x + (st.x - s.from.x) * frac, y = s.from.y + (st.y - 0.5 - s.from.y) * frac +
			s.spot.lift * frac, z = s.from.z + (st.z - s.from.z) * frac}
		self.object:set_velocity({x = 0, y = 0, z = 0})
		self.object:set_pos(p)
		self.object:set_yaw(s.spot.yaw)
	elseif s then
		self.object:set_velocity({x = 0, y = 0, z = 0})
	end
end

-- The phase whose hits deal more (C.plumb_factor): his haul.
function grug_mobs.nether_plumb_phase(self)
	local s = self.temp and self.temp.pc
	return s and s.phase
end

local plumb = K.base({
	description = "Plumb Collector",
	_grug_tier = "elite",
	_grug_hp_scale = PC.hp_scale,
	_grug_leash_range = 24,
	attack_type = "dogfight", reach = 2.5, pathfinding = 1,
	walk_velocity = 1.2, run_velocity = 3.5, walk_chance = 0,
	jump = true, jump_height = 4, stepheight = 1.1, knock_back = false, fall_damage = 0,
	view_range = 14, group_attack = true,
	mesh = "grug_mobs_nether_demon_boss.b3d",
	textures = {{"grug_mobs_nether_demon_boss.png"}},
	visual_size = {x = 1 / ELITE, y = 1 / ELITE},
	collisionbox = shrink({-1, 0, -0.825, 1, 3.05, 0.825}),
	selectionbox = shrink({-1.67, 0, -0.86, 1.67, 3.5, 0.87, rotate = true}),
	animation = {
		frame_blend = K.FRAME_BLEND,
		stand_start = 0, stand_end = 40, stand_speed = 20, stand_loop = true,
		walk_start = 41, walk_end = 65, walk_speed = 20, walk_loop = true,
		run_start = 41, run_end = 65, run_speed = 30, run_loop = true,
		punch_start = 66, punch_end = 78, punch_speed = 20, punch_loop = false,
		die_start = 79, die_end = 98, die_speed = 20, die_loop = false,
	},
	drops = {},
	do_custom = plumb_step,
})
grug_mobs.register_disposition(PLUMB, "aggressive")
grug_mobs.boss_kit(PLUMB, plumb, {skills = {plumb_skill, gust_skill}, gap = PC.gap,
	clear = function(self) plumb_grounded(self) end})
grug_mobs.register_mob(PLUMB, plumb)

-- ---- the Worm Nest's brood sac ------------------------------------------------------

-- A small sac on the floor that never moves or attacks, alive and breathing toward its time:
-- the art lane's brood sac (Round 91 ART, wired by Round 91 WIRE; tools/r91_art/HANDOVER.md:
-- its mesh, two skins, boxes and four clips, its origin on the floor's top). Its states and
-- their looks are C.SAC_LOOK's (nether_cast.lua C.sac_state: dormant while nobody is at the
-- nest, young, swollen, ripe, hatch, die), each shown when the state changes, never every
-- step: its clip at its speed and its skin (the amber one from its warning on). Ripe (its last
-- seconds) it also shows "!!" and gives off motes; at its time, when the nest has room
-- (NP.can_ripen: below the cap, a free vent), it hatches (SC.hatch, the clip's length: the
-- open husk shows), then sinks into the nest's nearest free vent and a buried worm lies
-- there (NP.ripen); without room it waits ripe.
local SAC_SKINS = {base = "grug_mobs_nether_sac.png", ripe = "grug_mobs_nether_sac_ripe.png"}

-- The look of `state` (C.SAC_LOOK), when it changed: its clip from the definition's ranges at
-- its own speed, its skin (one slot: the mesh has one material), the "!!" while it is ripe
-- or hatching.
local function sac_show(self, state)
	if self._sac_state == state then return end
	self._sac_state = state
	local look = C.SAC_LOOK[state]
	if look.skin then grug_mobs.set_base_texture(self, {SAC_SKINS[look.skin]}) end
	local a = self.animation
	self.object:set_animation({x = a[look.clip .. "_start"], y = a[look.clip .. "_end"]}, look.fps, 0,
		a[look.clip .. "_loop"] ~= false)
	self.animation_current = look.clip
	K.warning(self, state == "ripe" or state == "hatch")
end
grug_mobs.nether_sac_show = sac_show

local function sac_step(self, dtime)
	local place = place_of(self)
	local pos = self.object:get_pos()
	if not (place and place.nest and pos) then return false end
	local t = now()
	local at = C.ripe_at(place.nest, place, t)
	local NPL = grug_mobs.nether
	if self._sac_hatch then
		-- opened: it sinks into its vent (or, the room gone meanwhile, waits ripe)
		if t >= self._sac_hatch then
			self._sac_hatch = nil
			if NPL and NPL.ripen(self) then return false end
		end
	elseif at and t >= at and NPL and NPL.can_ripen(self) then
		self._sac_hatch = t + SC.hatch
	end
	sac_show(self, C.sac_state(at, t, place.ripen, self._sac_hatch ~= nil))
	if self._sac_state == "ripe" or self._sac_state == "hatch" then
		self._sac_spark = (self._sac_spark or 0) - dtime
		if self._sac_spark <= 0 then
			self._sac_spark = 0.5
			K.effect("nether_sac_ripe", {caster = pos})
		end
	end
	return false
end

-- Killed: it collapses (its `die` look) and lies the death's hold (nether_mobs.lua).
local function sac_died(self)
	self._sac_hatch = nil
	-- (a vent it held for its hatch is free again)
	local place = place_of(self)
	if place and place.nest and place.nest.claims then place.nest.claims[self.object] = nil end
	sac_show(self, "die")
	return grug_mobs.nether_death(self)
end

local sac = K.base({
	description = "Brood Sac",
	_grug_tier = "normal",
	_grug_hp_scale = SC.hp_scale,
	passive = true, attack_type = "dogfight", reach = 0,
	walk_velocity = 0, run_velocity = 0, walk_chance = 0, runaway = false,
	jump = false, jump_height = 0, stepheight = 0, knock_back = false, fall_damage = 0,
	view_range = 1, group_attack = false,
	-- (the art's brood sac: one material, its own size; it comes breathing, then shows its
	-- state: sac_show; its death clip plays through grug_mobs.nether_death in sac_died, so
	-- mobs_redo's own death path stays off)
	mesh = "grug_mobs_nether_sac.b3d",
	textures = {{SAC_SKINS.base}},
	visual_size = {x = 1, y = 1, z = 1},
	collisionbox = {-0.36, 0, -0.36, 0.36, 0.72, 0.36},
	-- (round its widest pulse)
	selectionbox = {-0.5, 0, -0.5, 0.5, 1.02, 0.5},
	animation = {
		stand_start = 0, stand_end = 60, stand_speed = 20, stand_loop = true,
		idle_start = 0, idle_end = 60, idle_speed = 20, idle_loop = true,
		ripe_start = 61, ripe_end = 74, ripe_speed = 20, ripe_loop = true,
		hatch_start = 75, hatch_end = 95, hatch_speed = 20, hatch_loop = false,
		die_start = 96, die_end = 119, die_speed = 20, die_loop = false,
	},
	-- (a danger, not a reward: no drop, no coin bag, no experience, the target frame's "(no XP)";
	-- nether_places.lua settles its death as paying nothing at all, the user's word after Round
	-- 91 WIRE)
	drops = {},
	_grug_no_coin_bag = true,
	_grug_xp_reward = 0,
	do_custom = sac_step,
	on_die = sac_died,
})
-- it never attacks
sac.attack_players = false
grug_mobs.register_disposition(SAC, "neutral")
grug_mobs.register_mob(SAC, sac)

-- Their reach (C.may_reach): rows up or down, the chase leash bounds the rest; the picked
-- colours stay (the handover: no elite tint).
for name, dy in pairs({[PALE] = WD.reach_dy, [EMBER] = WD.reach_dy, [WIDOW] = WI.reach_dy,
		[PLUMB] = PC.reach_dy}) do
	core.registered_entities[name]._grug_nm_reach_dy = dy
	core.registered_entities[name]._grug_no_tint = true
end

grug_mobs.nether_minibosses = {PALE = PALE, EMBER = EMBER, WIDOW = WIDOW, PLUMB = PLUMB, SAC = SAC,
	seam_skill = seam_skill, plumb_skill = plumb_skill, gust_skill = gust_skill}
