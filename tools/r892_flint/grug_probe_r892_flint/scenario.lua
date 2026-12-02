-- The scenario (Round 89.2 lane FLINT): Flintback's fight in his real court, a Stilled
-- Seam run at level 20, one character kept alive and pinned where a shot needs it, the
-- camera in third person. Each skill once, on screenshots (a BURST line each): the melee
-- stop from the side (his snout before the character), the roll's curl with its line on
-- the floor and the warning line, the roll, the daze, rockfall's warning and its rings.
-- Then his death while the rings are pending: the use ends, no rock falls after it, the
-- door opens, the kill is credited, no reset. Every skill's start and end is logged
-- (SKILL lines) with the fight's clock, and every hit on the character (HIT lines).
local E = grug_expeditions
local us = core.get_us_time

return function(lib, player)
	lib.keep_alive = player
	grug_xp.set_xp(player, grug_xp.xp_for_level(20))
	local hits = {}
	core.register_on_player_hpchange(function(_, change, reason)
		if change < 0 then
			hits[#hits + 1] = {amount = -change, at = us()}
			lib.logf("HIT %d (%s%s)", -change, tostring(reason.type), reason.object and ", a mob" or "")
		end
	end, false)
	local credit = {}
	grug_mobs.register_on_boss_kill(function(p, id) credit[#credit + 1] = p:get_player_name() .. " " .. id end)

	local run = assert(E.create(player, "stilled_seam", 0))
	lib.wait_for(function() return run.state == "ready" end, 150)
	lib.check(run.state == "ready" and run.level == 20, "The Stilled Seam is ready at 20")
	core.load_area(run.minp, run.maxp)
	lib.check(E.enter(player, "highcourt"), "enter starts")
	lib.wait_for(function() return E.run_inside(player) == run end, 40)
	lib.check(E.run_inside(player) == run, "inside the box")

	local function rel(x, y, z) return {x = run.minp.x + x, y = run.minp.y + y, z = run.minp.z + z} end
	local function walkable(x, y, z)
		local def = core.registered_nodes[core.get_node(rel(x, y, z)).name]
		return not def or def.walkable ~= false
	end
	local function floor_at(x, z)
		x, z = math.floor(x + 0.5), math.floor(z + 0.5)
		for y = 16, 2, -1 do
			if walkable(x, y - 1, z) and not walkable(x, y, z) and not walkable(x, y + 1, z) then return y end
		end
	end
	-- The character pinned on the floor of column x, z, looking along `yaw`.
	local function stand(x, z, yaw, pitch)
		lib.pin = rel(x, (floor_at(x, z) or 5) - 0.5, z)
		player:set_pos(lib.pin)
		player:set_look_horizontal(yaw)
		player:set_look_vertical(pitch or 0.15)
	end
	local function yaw_to(from, to) return math.atan2(-(to.x - from.x), to.z - from.z) end
	local function shot(name, settle)
		lib.wait(settle or 0)
		lib.logf("BURST %s", name)
	end

	-- Into the court's east mouth, so that his block is active and he stands.
	stand(88, 108, math.pi / 2) -- 20 nodes off his marker: beyond his sight
	local boss_obj = lib.wait_for(function()
		for object in core.objects_in_area(run.minp, run.maxp) do
			local e = object:get_luaentity()
			if e and e._grug_boss_id then return true end
		end
	end, 40)
	local boss, ent
	for object in core.objects_in_area(run.minp, run.maxp) do
		local e = object:get_luaentity()
		if e and e._grug_boss_id then boss, ent = object, e end
	end
	lib.check(boss_obj ~= nil and ent ~= nil and ent.name == "grug_mobs:flintback", "Flintback stands in his court")
	local props = boss:get_properties()
	lib.logf("BODY mesh %s, texture %s, visual scale %s, box %s, hp %s", tostring(props.mesh),
		tostring(props.textures[1]), tostring(ent._grug_visual_scale), core.serialize(props.collisionbox):sub(8),
		tostring(ent.hp_max))
	lib.check(props.mesh == "grug_mobs_flintback.b3d" and props.textures[1] == "grug_mobs_boss_bodies.png",
		"the Seam Mantle without the gold tint")

	-- His kit's phases, logged as they change.
	local fight_t0
	local last
	lib.on_step_extra = function()
		local id = grug_mobs.kit_running(ent)
		local K = ent.temp and ent.temp.grug_kit
		local r = K and K.run
		local phase = r and (r.s.dazed and "dazed" or r.phase) or nil
		local now = (id or "-") .. ":" .. tostring(phase)
		if K and not fight_t0 then fight_t0 = us() - K.fight * 1e6 end
		if now ~= last then
			last = now
			local extra = ""
			if r and r.s.line and phase == "windup" then
				extra = (" line %.1f nodes, stopped by %s"):format(r.s.line.length, r.s.line.stop)
			end
			lib.logf("SKILL %s %s at %.2f s of fight%s", tostring(id), tostring(phase),
				fight_t0 and (us() - fight_t0) / 1e6 or -1, extra)
		end
	end
	local step_hook = lib.on_step
	lib.on_step = function()
		if lib.on_step_extra then pcall(lib.on_step_extra) end
		return step_hook and step_hook()
	end

	-- 1. Melee: he walks up to the character east of him and stops; seen at an angle.
	player:set_camera({mode = "third"})
	local mark = vector.subtract(boss:get_pos(), run.minp)
	-- 4 nodes off: inside his melee line (4 nodes edge to edge), so he walks up
	stand(mark.x + 4, mark.z, yaw_to({x = mark.x + 4, z = mark.z}, mark))
	lib.wait(0.5)
	grug_core.deal_ability_damage(player, boss, 50)
	lib.wait_for(function()
		local v = boss:get_velocity()
		local p = boss:get_pos()
		return p and v and vector.length(v) < 0.1 and vector.distance(p, player:get_pos()) < 3.2
	end, 6)
	-- the gap over two seconds of his swings (the smallest), and a look at it: the
	-- camera behind the character turned 50 degrees off him, so both stand in the frame
	local least = math.huge
	local t_gap = us()
	while us() - t_gap < 2e6 do
		local p, q = boss:get_pos(), player:get_pos()
		least = math.min(least, math.sqrt((p.x - q.x) ^ 2 + (p.z - q.z) ^ 2) - 0.95 - 0.3)
		coroutine.yield()
	end
	lib.logf("MELEE gap %.2f nodes edge to edge at the least (his stop gap %s)", least, tostring(ent._grug_stop_gap))
	lib.check(least > 1.08 and least < 2, "he walked up, and his snout (1.08 past his box) stops short of the character")
	player:set_look_horizontal(yaw_to(vector.subtract(player:get_pos(), run.minp),
		vector.subtract(boss:get_pos(), run.minp)) + 0.9)
	player:set_look_vertical(0.2)
	shot("melee_stop", 1.2)
	lib.wait(1)

	-- 2. The roll: the character at the court's west end, looking at him.
	player:set_camera({mode = "third"})
	local west = {x = mark.x - 12, z = mark.z}
	local bp = vector.subtract(boss:get_pos(), run.minp)
	stand(west.x, west.z, yaw_to(west, bp), 0.25)
	lib.wait_for(function() return grug_mobs.kit_running(ent) == "roll" end, 15)
	lib.check(grug_mobs.kit_running(ent) == "roll", "the roll comes")
	-- a little to his side, so that the character does not hide him
	player:set_look_horizontal(yaw_to(west, vector.subtract(boss:get_pos(), run.minp)) + 0.4)
	shot("roll_curl", 0.9)
	-- 0.5 s before the travel: the screenshot comes about a second after its line
	shot("roll_travel", 0.6)
	local dazed = lib.wait_for(function()
		local r = ent.temp.grug_kit and ent.temp.grug_kit.run
		return r and r.s.dazed ~= nil
	end, 5)
	-- the character steps aside to see him dazed (he lies where the roll ended)
	do
		local at = vector.subtract(boss:get_pos(), run.minp)
		local side = {x = at.x + 3, z = at.z - 5}
		stand(side.x, side.z, yaw_to(side, at), 0.3)
	end
	shot("roll_dazed", 0)
	lib.check(dazed ~= nil, "he ends the roll dazed")
	lib.wait_for(function() return grug_mobs.kit_running(ent) == nil end, 4)

	-- 3. Rockfall: the warning and the rings.
	stand(west.x + 2, west.z, yaw_to({x = west.x + 2, z = west.z}, vector.subtract(boss:get_pos(), run.minp)), 0.45)
	lib.wait_for(function() return grug_mobs.kit_running(ent) == "rockfall" end, 20)
	lib.check(grug_mobs.kit_running(ent) == "rockfall", "rockfall comes")
	shot("rockfall_line", 0.4)
	lib.wait_for(function()
		local r = ent.temp.grug_kit and ent.temp.grug_kit.run
		return r and r.phase == "run"
	end, 3)
	shot("rockfall_rings", 0.35)
	lib.wait(0.6) -- the screenshot's latency; the rocks fall 1.5 s after the rings

	-- 4. His death while the rings are pending.
	local before = #hits
	local died
	for _ = 1, 40 do
		if not boss:get_pos() or (ent.health or 0) <= 0 then break end
		grug_core.deal_ability_damage(player, boss, 4000)
		coroutine.yield()
	end
	died = us()
	lib.logf("DEATH health %s, state %s, running %s", tostring(ent.health), tostring(ent.state),
		tostring(grug_mobs.kit_running(ent)))
	lib.check((ent.health or 0) <= 0, "he died with the rings out")
	lib.check(grug_mobs.kit_running(ent) == nil, "no skill runs on the dying body")
	lib.wait(2.5)
	local late = 0
	for i = before + 1, #hits do
		if hits[i].at > died + 0.05e6 and hits[i].amount > 100 then late = late + 1 end
	end
	lib.check(late == 0, "no rock fell after his death")
	lib.check(E.rewards_open(run), "the door opens on his death")
	lib.logf("CREDIT %s", table.concat(credit, "; "))
	lib.check(#credit == 1 and credit[1]:find("expedition:stilled_seam", 1, true) ~= nil, "the kill is credited once")
	lib.check(not boss:get_pos(), "the body is gone after the death clip")
	lib.check((ent.health or 0) <= 0, "no reset healed him")
	lib.pin = nil
end
