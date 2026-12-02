-- The scenario (Round 89.2 lane ROOM): the look of a boss skill's floor brand and of
-- the mark on a player, through the real calls, in a Test Vault run at level 25 whose
-- boss (the court's golem) lends them its pack. The brand over an armed floor trap's
-- fired mark, on flat floor, up a step the probe writes into the arrival room (a
-- disposable change of this run's box) and down it; the mark in third person (the
-- ring) and first person (the status with its countdown, the ring hidden); its burst.
local E = grug_expeditions
local BRAND = "grug_expeditions:floor_brand"
local MARK_NODE = "grug_expeditions:trap_mark"
local BRAND_OPTS = {radius = 2.5, time = 60, share = 0.15}

local function rel(run, x, y, z) return vector.add(run.minp, vector.new(x, y, z)) end

local function mobs_in(run, fn)
	local out = {}
	for object in core.objects_in_area(run.minp, run.maxp) do
		local ent = object:get_luaentity()
		if ent and ent._grug_expedition and (not fn or fn(ent)) then out[#out + 1] = ent end
	end
	return out
end

local function shot(lib, name)
	lib.wait(3)
	lib.logf("BURST %s", name)
	lib.wait(1.5)
end

-- The player on a floor cell of the vault (its floor is y 4, feet at 4.5), looking
-- along `yaw` and down by `pitch`.
local function stand(lib, player, run, x, z, yaw, pitch, y)
	lib.pin = rel(run, x, (y or 4) + 0.5, z)
	player:set_pos(lib.pin)
	player:set_look_horizontal(yaw)
	player:set_look_vertical(pitch)
end

local function brands_in(run, a, b)
	return #core.find_nodes_in_area(rel(run, a.x, a.y, a.z), rel(run, b.x, b.y, b.z), {BRAND})
end

return function(lib, player)
	lib.keep_alive = player
	lib.hits = {}
	core.register_on_player_hpchange(function(_, change, reason)
		if change < 0 and reason.type == "punch" and not reason.object then
			lib.hits[#lib.hits + 1] = {amount = -change, at = core.get_us_time()}
		end
	end, false)
	grug_core.get_dodge_chance = function() return 0 end
	grug_xp.set_xp(player, grug_xp.xp_for_level(25))
	local run = assert(E.create(player, "test_vault", 5))
	lib.wait_for(function() return run.state == "ready" end, 120)
	lib.check(run.state == "ready" and run.level == 25, "the Test Vault is ready at 25")
	lib.check(E.enter(player, "highcourt"), "enter starts")
	lib.wait_for(function() return E.run_inside(player) == run end, 40)
	lib.check(E.run_inside(player) == run, "inside the box")
	stand(lib, player, run, 8, 8, 0, 0.3)
	local boss = lib.wait_for(function()
		for _, ent in ipairs(mobs_in(run)) do if ent._grug_boss_id then return true end end
	end, 20)
	local golem
	for _, ent in ipairs(mobs_in(run)) do if ent._grug_boss_id then golem = ent end end
	lib.check(boss ~= nil and golem ~= nil, "the court's boss stands")

	-- 1. Over a floor trap's mark: the armed trap fired once by the character.
	local trap = E.traps.chosen(run).floor[1]
	local t = vector.subtract(trap.cell, run.minp)
	stand(lib, player, run, t.x, t.z, 0, 0.3)
	lib.wait(2.5)
	lib.pin = nil
	lib.check(core.get_node(trap.cell).name == MARK_NODE, "the trap fired: its mark lies at " ..
		core.pos_to_string(t))
	local others = {}
	for _, row in ipairs(E.traps.chosen(run).floor) do others[#others + 1] = row.cell end
	local over = grug_mobs.expedition_brand(golem, rel(run, t.x + 1, 4.5, t.z), BRAND_OPTS)
	local around = brands_in(run, {x = t.x - 2, y = 5, z = t.z - 3}, {x = t.x + 4, y = 5, z = t.z + 3})
	lib.logf("BRAND over the trap: %d cells, the mark %s", around, core.get_node(trap.cell).name)
	lib.check(core.get_node(trap.cell).name == MARK_NODE and around >= 15, "the mark kept, the brand round it")
	stand(lib, player, run, t.x + 1, t.z - 5, 0, 0.45)
	shot(lib, "brand_trap")
	grug_mobs.expedition_cancel(over)
	lib.check(brands_in(run, {x = t.x - 2, y = 5, z = t.z - 3}, {x = t.x + 4, y = 5, z = t.z + 3}) == 0 and
		core.get_node(trap.cell).name == MARK_NODE, "cancelled: air again, the mark still there")

	-- 2. Flat floor in the arrival room, and its tick on the character.
	local flat = grug_mobs.expedition_brand(golem, rel(run, 8, 4.5, 11), BRAND_OPTS)
	local n_flat = brands_in(run, {x = 5, y = 5, z = 8}, {x = 11, y = 5, z = 14})
	lib.logf("BRAND flat: %d cells", n_flat)
	lib.check(n_flat == 21, "21 cells on flat floor")
	stand(lib, player, run, 8, 5, 0, 0.5)
	shot(lib, "brand_flat")
	local before = #lib.hits
	stand(lib, player, run, 8, 11, 0, 0.3)
	lib.wait(3)
	lib.pin = nil
	local ticks = #lib.hits - before
	lib.logf("BRAND ticks in 3 s on it: %d, %s each", ticks, tostring(lib.hits[#lib.hits] and
		lib.hits[#lib.hits].amount))
	lib.check(ticks >= 2 and ticks <= 4, "about one tick a second (exact: tools/r892_room portable)")
	grug_mobs.expedition_cancel(flat)

	-- 3. A step: the probe raises the arrival room's floor from z 12 on by one node.
	for x = 4, 15 do
		for z = 12, 15 do core.set_node(rel(run, x, 5, z), {name = "default:stonebrick"}) end
	end
	local up = grug_mobs.expedition_brand(golem, rel(run, 8, 4.5, 11), BRAND_OPTS)
	local low = brands_in(run, {x = 5, y = 5, z = 8}, {x = 11, y = 5, z = 11})
	local high = brands_in(run, {x = 5, y = 6, z = 12}, {x = 11, y = 6, z = 14})
	lib.logf("BRAND up a step: %d below, %d on the step", low, high)
	lib.check(low + high == 21 and high > 0, "every column, on the step one node higher")
	stand(lib, player, run, 8, 5, 0, 0.45)
	shot(lib, "brand_step_up")
	stand(lib, player, run, 11, 15, math.pi * 0.85, 0.5, 5)
	shot(lib, "brand_step_side")
	grug_mobs.expedition_cancel(up)
	local down = grug_mobs.expedition_brand(golem, rel(run, 8, 5.5, 12), BRAND_OPTS)
	low = brands_in(run, {x = 5, y = 5, z = 8}, {x = 11, y = 5, z = 11})
	high = brands_in(run, {x = 5, y = 6, z = 12}, {x = 11, y = 6, z = 15})
	lib.logf("BRAND down a step: %d below, %d on the step", low, high)
	lib.check(low > 0 and low + high == 21, "from above too")
	grug_mobs.expedition_cancel(down)

	-- 4. The mark: the boss in a fight with the character, the ring for the others.
	grug_core.engage_mob(golem, player)
	lib.wait(0.5)
	local fighters = grug_mobs.expedition_fight_players(golem)
	lib.check(fighters and fighters[1] == player, "the character is the fight's player")
	stand(lib, player, run, 8, 6, 0, 0.35)
	local landed
	local mark = grug_mobs.expedition_mark_player(golem, player, {time = 11, radius = 3, share = 0.45,
		alone_share = 0.25, label = "Wage Brand", landed = function(n) landed = n end})
	lib.check(mark ~= nil, "marked")
	lib.check(grug_core.get_status(player, "expedition_mark") ~= nil, "the carrier's status")
	player:set_camera({mode = "third"})
	shot(lib, "mark_third")
	player:set_camera({mode = "first"})
	shot(lib, "mark_first")
	player:set_camera({mode = "any"})
	before = #lib.hits
	lib.wait_for(function() return landed ~= nil end, 8)
	lib.pin = nil
	lib.logf("MARK burst: landed %s, hit %s", tostring(landed), tostring(lib.hits[before + 1] and
		lib.hits[before + 1].amount))
	lib.check(landed == 1 and grug_core.get_status(player, "expedition_mark") == nil, "it burst, the cue gone")
	local rings = 0
	for object in core.objects_inside_radius(player:get_pos(), 3) do
		local ent = object:get_luaentity()
		if ent and ent.name == "grug_expeditions:carrier_mark" then rings = rings + 1 end
	end
	lib.check(rings == 0, "the ring gone")
	lib.keep_alive = nil
	E.end_run(run, "probe")
end
