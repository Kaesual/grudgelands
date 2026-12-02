-- The scenario (Round 89.2 lane DUE): Duewarden's skills in his real hall, a Last Mint
-- run at level 60, one character (kept alive, never dodging). Each skill once, with a
-- shot: the die strike's wind-up and its brand, the press's flare and heat from the
-- open (hit) and from behind a column (not hit), the dues and his heat, his death
-- (the credit, the door, his adds and brands gone, nothing dropped). A `BURST <name>`
-- line is run.sh's cue for a screenshot.
local E = grug_expeditions
local BRAND = "grug_expeditions:floor_brand"
local WISP = "grug_mobs:ember_wisp"
local due = grug_mobs.duewarden

local function rel(run, x, y, z) return vector.add(run.minp, vector.new(x, y, z)) end

local function mobs_in(run, filter)
	local out = {}
	for object in core.objects_in_area(run.minp, run.maxp) do
		local ent = object:get_luaentity()
		if ent and ent._grug_expedition and (not filter or filter(ent)) then out[#out + 1] = ent end
	end
	return out
end

return function(lib, player)
	lib.keep_alive = player
	grug_core.get_dodge_chance = function() return 0 end
	local us = core.get_us_time
	-- Every hit on the character: its amount, whether a mob's body dealt it, when.
	local hits = {}
	core.register_on_player_hpchange(function(_, change, reason)
		if change < 0 then
			hits[#hits + 1] = {amount = -change, object = reason.object ~= nil, at = us()}
		end
	end, false)
	-- The warning lines, as they are shown.
	local lines = {}
	local warning_line = grug_core.warning_line
	grug_core.warning_line = function(list, text)
		lines[#lines + 1] = {text = text, at = us(), n = #list}
		lib.logf("LINE %q to %d player(s)", text, #list)
		return warning_line(list, text)
	end
	local kills = {}
	grug_mobs.register_on_boss_kill(function(_, id) kills[#kills + 1] = id end)

	grug_xp.set_xp(player, grug_xp.xp_for_level(60))
	local run = assert(E.create(player, "last_mint", 0))
	local t0 = us()
	lib.wait_for(function() return run.state == "ready" end, 150)
	lib.logf("ready after %.1f s", (us() - t0) / 1e6)
	lib.check(run.state == "ready" and run.level == 60, "The Last Mint is ready at 60")
	lib.check(E.enter(player, "highcourt"), "enter starts")
	lib.wait_for(function() return E.run_inside(player) == run end, 40)
	lib.check(E.run_inside(player) == run, "inside the box")
	core.load_area(rel(run, 44, 26, 6), rel(run, 82, 50, 42))

	local function feet(x, z)
		for y = 26, 40 do
			local below = core.registered_nodes[core.get_node(rel(run, x, y - 1, z)).name]
			if below and below.walkable ~= false and core.get_node(rel(run, x, y, z)).name == "air" then return y end
		end
		return 32
	end
	-- Stand on a cell of the hall, looking at a map point (or along a yaw).
	local function stand(x, z, at, pitch)
		lib.pin = rel(run, x, feet(x, z) - 0.49, z)
		player:set_pos(lib.pin)
		if at then
			local d = vector.subtract(at, lib.pin)
			player:set_look_horizontal(math.atan2(-d.x, d.z))
			player:set_look_vertical(pitch or -0.1)
		end
	end
	local function shot(name, settle)
		lib.wait(settle or 3)
		lib.logf("BURST %s", name)
		lib.wait(0.8)
	end
	local function boss_of()
		return mobs_in(run, function(e) return e._grug_boss_id ~= nil end)[1]
	end
	local function adds()
		return mobs_in(run, function(e) return e._grug_add and (e.health or 0) > 0 end)
	end
	local function brands()
		return #core.find_nodes_in_area(rel(run, 44, 26, 6), rel(run, 82, 40, 42), {BRAND})
	end
	local function look()
		local props = boss_of() and boss_of().object:get_properties()
		return props and props.textures and props.textures[1] or "-"
	end
	-- The big hit of a place (the press: no body behind it) since `from`.
	local function place_hits(from, to)
		local out = {}
		for _, h in ipairs(hits) do
			if not h.object and h.at >= from and h.at <= to and h.amount >= 600 then out[#out + 1] = h.amount end
		end
		return out
	end

	-- A room is placed when a player comes near (encounters.lua): stand before his
	-- marker and wait for him.
	stand(64, 26, rel(run, 64, 32, 23), -0.35)
	lib.wait_for(function() return boss_of() ~= nil end, 20)
	local boss = assert(boss_of(), "Duewarden stands")
	lib.wait(1)
	local home = boss.object:get_pos()
	lib.logf("BOSS at %s, HP %d, damage %.1f, look %s, visual %s", core.pos_to_string(vector.subtract(home,
		run.minp), 1), boss.hp_max, boss.damage, look(), boss.object:get_properties().mesh)
	lib.check(boss.hp_max == math.floor(8088 * due.HP_SCALE + 0.5), "9 x an elite's HP at 60")
	lib.check(boss.object:get_properties().mesh == "grug_mobs_duewarden.b3d", "on the Walking Die")
	lib.check(look() == "grug_mobs_boss_bodies.png", "at rest, no tint")
	local base_damage = boss.damage

	-- ---- 1. The die strike and its brand ----------------------------------------------
	grug_core.engage_mob(boss, player)
	lib.wait_for(function() return boss.temp and boss.temp.grug_tg_left ~= nil end, 12)
	lib.check(boss.temp.grug_tg_left ~= nil, "the die strike winds up")
	lib.logf("BURST die_strike_windup")
	local n_hits = #hits
	lib.wait_for(function() return boss.temp.grug_tg_left == nil end, 4)
	lib.wait(0.3)
	local struck = 0
	for i = n_hits + 1, #hits do
		if hits[i].object and hits[i].amount >= 400 then struck = hits[i].amount end
	end
	lib.logf("DIE STRIKE hit %d; brand nodes %d", struck, brands())
	lib.check(struck > 0, "the die strike hits the character before him")
	lib.check(brands() >= 12, "a brand lies where it landed")
	stand(72, 30, vector.offset(home, 0, -1, 0), 0.45)
	shot("die_strike_brand", 2.5)

	-- ---- 2. The press from the open ---------------------------------------------------
	stand(64, 36, rel(run, 64, 36, 11), -0.12)
	local n_lines = #lines
	lib.wait_for(function() return #lines > n_lines end, 40)
	local press = lines[#lines]
	lib.check(press and press.text == due.PRESS_LINE, "the press's line")
	lib.wait(1.2)
	lib.logf("BURST press_flare")
	lib.wait_for(function() return us() >= press.at + 4.45e6 end, 6)
	lib.logf("BURST press_heat")
	lib.wait(1)
	local open = place_hits(press.at + 3.8e6, press.at + 4.6e6)
	lib.logf("PRESS in the open: %d hit(s) %s", #open, table.concat(open, ","))
	lib.check(#open == 1, "the press hits the character in the open once")

	-- ---- 3. The dues and his heat -----------------------------------------------------
	boss.health = math.floor(0.69 * boss.hp_max)
	n_lines = #lines
	lib.wait_for(function() return #lines > n_lines end, 10)
	lib.check(lines[#lines].text == due.DUES_LINE, "the dues' line at 70 %")
	lib.wait(2.5)
	local p = boss.object:get_pos()
	stand(64, 36, vector.offset(p, 0, 1.5, 0), -0.1)
	lib.logf("DUES %d adds (%d alive by the call), damage %.1f (x%.2f), look %s", #adds(),
		grug_mobs.expedition_add_count(boss), boss.damage, boss.damage / base_damage, look())
	lib.check(#adds() == 2 and grug_mobs.expedition_add_count(boss) == 2, "two Ember Wisps join him")
	lib.check(math.abs(boss.damage / base_damage - 1.4) < 1e-6, "40 % more on his melee and die strike")
	lib.check(look() == "grug_mobs_duewarden_heat2.png", "three furnace slits lit")
	shot("dues_heat", 1.5)

	-- ---- 4. The press from behind a column (the cover map's patch at 50, 20) ------------
	stand(51, 20, rel(run, 61, 34, 12), -0.05)
	n_lines = #lines
	lib.wait_for(function()
		return #lines > n_lines and lines[#lines].text == due.PRESS_LINE
	end, 40)
	press = lines[#lines]
	lib.wait_for(function() return us() >= press.at + 4.15e6 end, 6)
	lib.logf("BURST press_cover")
	lib.wait(1)
	local hidden = place_hits(press.at + 3.8e6, press.at + 4.6e6)
	lib.logf("PRESS behind the column: %d hit(s)", #hidden)
	lib.check(#hidden == 0, "the column covers the character")

	-- ---- 5. One add down, 40 %: one more; then his death ------------------------------
	local one = adds()[1]
	one.health = 0
	one:check_for_death({type = "unknown"})
	lib.wait(0.5)
	lib.logf("HEAT with one add: look %s, x%.2f", look(), boss.damage / base_damage)
	boss.health = math.floor(0.39 * boss.hp_max)
	n_lines = #lines
	lib.wait_for(function() return #lines > n_lines and lines[#lines].text == due.DUES_LINE end, 12)
	lib.wait(2.5)
	lib.logf("DUES at 40 %%: %d adds alive", #adds())
	lib.check(#adds() == 2, "the second call fills what is free")
	stand(64, 33, vector.offset(boss.object:get_pos(), 0, 1.5, 0), -0.1)
	lib.wait(2)
	local dying
	for i = 1, 60 do
		if not boss.object:get_pos() or boss.state == "die" then break end
		local before = boss.health
		-- 4000 (about 31,000 at 60, as tools/r72_mint's probe): a punch's damage group
		-- is an s16 in the engine, so more wraps negative and heals (seen with 6000).
		local dealt = grug_core.deal_ability_damage(player, boss.object, 4000)
		if i <= 3 or i % 10 == 0 then
			lib.logf("KILL hit %d: dealt %s, health %s -> %s, stunned %s, evading %s, state %s, kit %s", i,
				tostring(dealt), tostring(before), tostring(boss.health), tostring(grug_core.is_stunned(player)),
				tostring(boss.temp and boss.temp.grug_evading), tostring(boss.state),
				tostring(grug_mobs.kit_running(boss)))
		end
		dying = boss.object:get_pos() or dying
		lib.wait(0.2)
	end
	if boss.object:get_pos() and boss.state ~= "die" then
		-- The probe's own finish (logged): the death path every cause takes.
		lib.logf("KILL fallback: health %s, set to 0 with the character as the puncher", tostring(boss.health))
		dying = boss.object:get_pos()
		boss.health = 0
		boss:check_for_death({type = "punch", puncher = player})
	end
	lib.logf("BURST death")
	lib.wait(3)
	local items = 0
	for object in core.objects_inside_radius(dying or home, 8) do
		local ent = object:get_luaentity()
		if ent and ent.name == "__builtin:item" then items = items + 1 end
	end
	local places = E.places(run)
	lib.logf("DEATH: credit %d, door %s, adds %d, brands %d, items %d, boss %s", #kills,
		core.get_node(places.door).name, #adds(), brands(), items, boss_of() and "left" or "gone")
	lib.check(#kills == 1, "one credit")
	lib.check(core.get_node(places.door).name == "air", "the door opened")
	lib.check(#adds() == 0, "his adds are gone")
	lib.check(brands() == 0, "his brands are gone")
	lib.check(items == 0, "he drops nothing")
	lib.check(boss_of() == nil, "his body is gone")
	lib.keep_alive, lib.pin = nil, nil
	E.end_run(run, "probe")
end
