-- The scenario (Round 89.2 lane NEMM): Auditor Nemm's fight in his real court, The
-- Second Shift at 40, with one real client standing in the court (held on its spot,
-- kept alive). His fight runs as in the game: a hurled brand in flight, the marked
-- spot at 12 s of the fight, the shift change when the probe takes him under half
-- health (its line, the clip, the two Buried Miners on the galleries). The wage
-- brand needs a second player of his fight, so its look comes from the same calls
-- the skill makes (its line, the mark with its ring and the carrier's status, its
-- clip); its choice of carrier is the portable fixture's.
local E = grug_expeditions
local NEMM = "grug_mobs:auditor_nemm"
local MINER = "grug_mobs:zombie"
local BRAND = "grug_mobs:nemm_brand"
local STAND = {x = 74, z = 95, h = 8} -- a floor cell of the court, north-east of him

local function rel(run, x, y, z) return vector.add(run.minp, vector.new(x, y, z)) end

local function find(run, name)
	local out = {}
	for object in core.objects_in_area(run.minp, run.maxp) do
		local ent = object:get_luaentity()
		if ent and ent.name == name and (ent.health or 1) > 0 then out[#out + 1] = ent end
	end
	return out
end

local function look(player, x, y, z)
	local eye = vector.offset(player:get_pos(), 0, 1.5, 0)
	local dx, dy, dz = x - eye.x, y - eye.y, z - eye.z
	player:set_look_horizontal(math.atan2(-dx, dz))
	player:set_look_vertical(math.atan2(-dy, math.sqrt(dx * dx + dz * dz)))
end

local function burst(lib, name)
	lib.logf("BURST %s", name)
	lib.wait(1.2)
end

return function(lib, player)
	lib.keep_alive = player
	grug_xp.set_xp(player, grug_xp.xp_for_level(40))
	local run = assert(E.create(player, "second_shift", 0))
	lib.wait_for(function() return run.state == "ready" end, 150)
	lib.check(run.state == "ready" and run.level == 40, "The Second Shift is ready at 40")
	lib.check(E.enter(player, "highcourt"), "enter starts")
	lib.wait_for(function() return E.run_inside(player) == run end, 40)
	lib.check(E.run_inside(player) == run, "inside the box")
	lib.pin = rel(run, STAND.x, STAND.h - 0.5, STAND.z)
	player:set_pos(lib.pin)
	lib.wait_for(function() return #find(run, NEMM) > 0 end, 30)
	local nemm = find(run, NEMM)[1]
	lib.check(nemm ~= nil, "Auditor Nemm stands in his court")
	if not nemm then E.end_run(run, "probe") return end
	local npos = nemm.object:get_pos()
	local props = nemm.object:get_properties()
	lib.logf("NEMM at %s tier %s scale %s hp %s/%s mesh %s textures %s visual %.3f", core.pos_to_string(
		vector.subtract(vector.round(npos), run.minp)), tostring(nemm._grug_tier), tostring(nemm._grug_visual_scale),
		tostring(nemm.health), tostring(nemm.hp_max), props.mesh, table.concat(props.textures, " "),
		props.visual_size.x)
	lib.check(props.mesh == "grug_mobs_auditor_nemm.b3d" and not props.textures[1]:find("colorize", 1, true),
		"his own body, no tint")
	local mid = vector.offset(npos, 0, 1.4, 0)
	look(player, mid.x, mid.y, mid.z)
	lib.wait(4)
	burst(lib, "nemm_court")

	-- The fight: the character on his list.
	player:set_camera({mode = "third"})
	grug_core.engage_mob(nemm, player)
	local engaged = lib.wait_for(function()
		local list = grug_mobs.expedition_fight_players(nemm)
		return list and list[1] == player
	end, 5)
	lib.check(engaged ~= nil, "the character is the player of his fight")
	-- A brand in flight.
	local flying = lib.wait_for(function() return #find(run, BRAND) > 0 end, 15)
	lib.check(flying ~= nil, "he hurls a brand")
	if flying then lib.logf("BURST brand_in_flight") lib.wait(1.2) end
	-- The marked spot at 12 s of the fight, the ring at the character's feet.
	local marked = lib.wait_for(function() return grug_mobs.kit_running(nemm) == "marked_spot" end, 20)
	lib.check(marked ~= nil, "the marked spot")
	if marked then burst(lib, "marked_spot") end

	-- The wage brand's look: the line, the mark, the clip.
	lib.wait_for(function() return grug_mobs.kit_running(nemm) == nil end, 10)
	local clip = grug_mobs.boss_bodies.auditor_nemm.clips.wage_brand
	grug_mobs.kit_clip(nemm, {x = clip.frames.x, y = clip.frames.y, speed = clip.speed, loop = clip.loop})
	local seen = grug_mobs.kit_warn(nemm, ("Auditor Nemm stares intensely at %s."):format(player:get_player_name()))
	local landed
	local mark = grug_mobs.expedition_mark_player(nemm, player, {time = 4, radius = 3, share = 0.45,
		alone_share = 0.25, label = "Wage brand", landed = function(n) landed = n end})
	lib.check(seen == 1 and mark ~= nil, "the wage brand's line and mark")
	lib.wait(0.3)
	burst(lib, "wage_brand_third")
	player:set_camera({mode = "first"})
	burst(lib, "wage_brand_first")
	player:set_camera({mode = "third"})
	lib.wait_for(function() return landed ~= nil end, 6)
	grug_mobs.kit_clip(nemm, nil)
	lib.logf("WAGE burst: landed %s", tostring(landed))

	-- The shift change: under half health, the real skill.
	lib.wait(2)
	nemm.health = math.floor(nemm.hp_max * 0.45)
	if type(nemm.update_tag) == "function" then nemm:update_tag() end
	local rang = lib.wait_for(function() return grug_mobs.kit_running(nemm) == "shift_change" end, 15)
	lib.check(rang ~= nil, "the shift change at half health")
	look(player, mid.x, mid.y, mid.z)
	if rang then
		lib.wait(0.4)
		burst(lib, "shift_bell")
	end
	lib.wait_for(function() return grug_mobs.expedition_add_count(nemm) == 2 end, 6)
	local miners = find(run, MINER)
	lib.check(grug_mobs.expedition_add_count(nemm) == 2 and #miners >= 2, "two Buried Miners join")
	for _, m in ipairs(miners) do
		local p = vector.subtract(vector.round(m.object:get_pos()), run.minp)
		lib.logf("MINER at %s tier %s level %s add %s", core.pos_to_string(p), tostring(m._grug_tier),
			tostring(m._grug_level), tostring(m._grug_add))
	end
	-- Both galleries in view: the west one's top and the south one.
	local w, s = run.places.shift_miner_west, run.places.shift_miner_south
	look(player, (w.x + s.x) / 2, w.y + 1, (w.z + s.z) / 2)
	burst(lib, "shift_miners")
	lib.wait(3)
	burst(lib, "shift_miners_come")
	player:set_camera({mode = "any"})
	lib.pin = nil
	E.end_run(run, "probe")
	lib.wait(1)
	local left = 0
	for object in core.objects_in_area(run.minp, run.maxp) do
		local ent = object:get_luaentity()
		if ent and ent.name == MINER and ent._grug_add then left = left + 1 end
	end
	lib.check(left == 0, "the run's end removes the miners")
	lib.keep_alive = nil
end
