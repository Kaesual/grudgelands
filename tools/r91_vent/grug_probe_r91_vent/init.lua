-- Disposable Round 91 VENT capture probe (never shipped), staged by tools/r91_vent/capture.sh
-- through tools/luanti_headless.sh PROBE=. With r91vent_auto = true it shows one real client
-- three buried worms' rims (the user's re-test of 2026-12-02: "the spikes stick out of the
-- ground"): a Worm Nest's own worm at a vent, a worm risen from one of its sacs (NP.ripen) and
-- a field worm outside every place. Each from four nodes at eye height and from above, in the
-- game's light (a torch beside the camera) and brightened ("SHOT <name>", waiting for
-- <world>/r91vent_ack), with the node under it and the rim's bone overrides logged. Then the
-- nest's worm wakes for a burst of frames ("BURST <name>": the script writes "<name>:start",
-- the probe wakes it, the script shoots for a few seconds and writes "<name>"): its rise out
-- of the rim, the creature, its sink and the rim back (the player is peaceful: no worm takes
-- him, so it sinks once its clip is over). A cut-down copy of tools/r91_nest's probe.
local P = "[r91vent] "
local NAME = "grugcap"
local AUTO = core.settings:get_bool("r91vent_auto", false)
local SETTLE = tonumber(core.settings:get("r91vent_settle") or "") or 6
local N = grug_mapgen.nether
local NP = grug_mobs.nether
local C = grug_mobs.nether_cast
local floor = math.floor

local function log(fmt, ...)
	core.log("action", P .. (select("#", ...) > 0 and fmt:format(...) or fmt))
end
local function p(x, y, z) return {x = x, y = y, z = z} end
local function look_at(player, from, to)
	local dx, dy, dz = to.x - from.x, to.y - (from.y + 1.5), to.z - from.z
	player:set_look_horizontal(math.atan2(-dx, dz))
	player:set_look_vertical(-math.atan2(dy, math.sqrt(dx * dx + dz * dz)))
end
local thread
local function wait(seconds)
	local t = 0
	while t < seconds do t = t + coroutine.yield() end
end
local function wait_for(fn, seconds)
	local t = 0
	while not fn() do
		if t >= seconds then return false end
		t = t + coroutine.yield()
	end
	return true
end
local function read_ack()
	local file = io.open(core.get_worldpath() .. "/r91vent_ack", "r")
	if not file then return "" end
	local text = file:read("*l") or ""
	file:close()
	return text
end
local function player_ref() return core.get_player_by_name(NAME) end
local function submit(player, formname, fields)
	for _, fn in ipairs(core.registered_on_player_receive_fields) do
		if fn(player, formname, fields) then return end
	end
end
local function emerge(p0, p1)
	local done = false
	core.emerge_area(p0, p1, function(_, _, remaining)
		if remaining == 0 then done = true end
	end)
	wait_for(function() return done end, 240)
end
local function hud_off(player)
	player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false, wielditem = false,
		breathbar = false, minimap = false, minimap_radar = false, chat = false})
	for id in pairs(player:hud_get_all() or {}) do player:hud_remove(id) end
end
-- the brightened light curve (tools/r91_wire's: a node at light 0 drawn at 80 of 255)
local LIT = {80, 92, 104, 116, 128, 140, 152, 164, 176, 188, 200, 212, 224, 236, 246, 255}
-- a walking cell of the floor's grid between dmin and dmax from pos, its feet within a row
local function ring_cell(pos, dmin, dmax)
	local f = N.walk_at(pos)
	if not f then return nil end
	local best, best_k
	local mid = (dmin + dmax) / 2
	for dz = -math.ceil(dmax), math.ceil(dmax) do
		for dx = -math.ceil(dmax), math.ceil(dmax) do
			local d = math.sqrt(dx * dx + dz * dz)
			local x, z = pos.x + dx, pos.z + dz
			if d >= dmin and d <= dmax then
				local y, clear = C.grid_feet(f, x, z)
				if y and clear and clear >= 3 and math.abs(y - pos.y) <= 1 then
					local k = math.abs(d - mid) + (y ~= pos.y and 0.5 or 0)
					if not best_k or k < best_k then best, best_k = p(x, y, z), k end
				end
			end
		end
	end
	return best
end
local function torch_near(pos)
	for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}, {1, 1}, {-1, -1}, {1, -1}, {-1, 1}}) do
		local q = p(pos.x + d[1], pos.y, pos.z + d[2])
		local under = core.registered_nodes[core.get_node(p(q.x, q.y - 1, q.z)).name]
		if core.get_node(q).name == "air" and under and under.walkable then
			core.set_node(q, {name = "default:torch", param2 = 1})
			return q
		end
	end
end
local function rim_of(place)
	return place.rim and place.rim:get_pos() and place.rim or nil
end
local function bones(object)
	local out = {}
	for _, b in ipairs({"Heel", "Haunch"}) do
		local o = object:get_bone_override(b)
		local pos, scl = o.position and o.position.vec, o.scale and o.scale.vec
		out[#out + 1] = ("%s pos %s scale %s"):format(b, pos and core.pos_to_string(pos, 2) or "-",
			scl and core.pos_to_string(scl, 3) or "-")
	end
	return table.concat(out, "; ")
end
-- One view in the game's light and brightened; the camera's feet at pos (it floats).
local function shot(player, name, pos, to)
	hud_off(player)
	for _, l in ipairs({false, true}) do
		player:set_lighting({static = {light_curve = l and LIT or {}}})
		player:set_pos(p(pos.x, pos.y, pos.z))
		look_at(player, pos, to)
		wait(SETTLE)
		look_at(player, pos, to)
		local n = name .. (l and "_lit" or "")
		log("SHOT %s at %.1f,%.1f,%.1f", n, pos.x, pos.y, pos.z)
		wait_for(function() return read_ack() == n end, 60)
	end
	player:set_lighting({static = {light_curve = {}}})
end

-- a buried worm's place: its rim from four nodes at eye height and from above
local function views(player, label, place)
	local c = place.cells[1]
	emerge(vector.subtract(c, 20), vector.add(c, 20))
	local stand = ring_cell(c, 3.5, 4.5)
	if not stand then
		log("FAIL %s: no stand 4 nodes from %s", label, core.pos_to_string(c))
		return nil
	end
	player:set_pos(stand)
	if not wait_for(function() return rim_of(place) end, 30) then
		log("FAIL %s: no rim at %s", label, core.pos_to_string(c))
		return nil
	end
	torch_near(stand)
	local under = core.get_node(p(c.x, c.y - 1, c.z)).name
	log("%s: %s at %s, on %s, rim at %s; %s", label, place.id, core.pos_to_string(c), under,
		core.pos_to_string(place.rim:get_pos(), 2), bones(place.rim))
	local to = p(c.x, c.y - 0.4, c.z)
	shot(player, label .. "_eye", stand, to)
	-- from above: over the side toward the stand, the eye about 4.5 nodes over the floor
	local dx, dz = stand.x - c.x, stand.z - c.z
	local n = math.max(1, math.sqrt(dx * dx + dz * dz))
	local up = p(c.x + floor(dx / n * 1.5 + 0.5), c.y + 3, c.z + floor(dz / n * 1.5 + 0.5))
	for _ = 1, 3 do
		if core.get_node(up).name == "air" and core.get_node(p(up.x, up.y + 1, up.z)).name == "air" then break end
		up.y = up.y - 1
	end
	shot(player, label .. "_above", up, to)
	return stand
end

-- the nests no mini-boss holds, by their sac places ({nest, sacs}), most sacs first
local function nests()
	local held = {}
	for _, po in ipairs(N.placements.pois or {}) do
		if po.boss then held[po.site] = true end
	end
	local by, list = {}, {}
	for _, pl in ipairs(NP.places() or {}) do
		if pl.kind == "sac" and not held[pl.site] then
			local e = by[pl.nest]
			if not e then
				e = {nest = pl.nest, sacs = {}}
				by[pl.nest] = e
				list[#list + 1] = e
			end
			e.sacs[#e.sacs + 1] = pl
		end
	end
	table.sort(list, function(a, b)
		if #a.sacs ~= #b.sacs then return #a.sacs > #b.sacs end
		return a.nest.id < b.nest.id
	end)
	return list
end
local function live_ent(pl)
	for _, o in ipairs(pl.live or {}) do
		local e = o:get_pos() and o:get_luaentity()
		if e and (e.health or 0) > 0 then return e end
	end
end

local function scenario()
	wait_for(function()
		local player = player_ref()
		return player and grug_core.world_preparation_status().ready and
			player:get_meta():get_string("grug_classes:arriving") == ""
	end, 180)
	local player = player_ref()
	if not grug_classes.get_class(player) then
		submit(player, "", {faction_accord = "Accord"})
		submit(player, "", {race_dwarf = "Dwarf"})
		submit(player, "", {class_warrior = "Warrior"})
		submit(player, "", {create_character = "Create"})
		wait(1)
	end
	core.close_formspec(NAME, "")
	grug_xp.set_xp(player, grug_xp.xp_for_level(60))
	player:set_armor_groups({immortal = 1})
	player:set_physics_override({gravity = 0, speed = 0, jump = 0})
	-- peaceful: no worm wakes for him or takes him (nether_places.lua would_take, nether_mobs.lua
	-- spared), so every rim stays buried until the probe wakes one, and that one sinks again
	local privs = core.get_player_privs(NAME)
	privs.peaceful_player = true
	core.set_player_privs(NAME, privs)
	core.run_priv_callbacks(NAME, "peaceful_player", nil, "grant")
	if not (N.ready and NP.places()) then
		log("FAIL no layout or no places")
	else
		local entry = nests()[1]
		if not entry then
			log("FAIL no ordinary nest")
		else
			local nest = entry.nest
			local own, field
			for _, pl in ipairs(NP.places()) do
				if pl.kind == "lurk" and pl.site == nest.site and not pl.risen and not own then own = pl end
			end
			-- a field worm: the nearest to the nest of those outside every place
			local best
			for _, pl in ipairs(NP.places()) do
				if pl.kind == "lurk" and pl.id:find("^lurk:") then
					local d = vector.distance(pl.cells[1], nest.pos)
					if not best or d < best then field, best = pl, d end
				end
			end
			log("nest %s at %s: %d sacs, %d vents; its worm %s; the field worm %s", nest.id,
				core.pos_to_string(nest.pos), #entry.sacs, #nest.vents, own and own.id or "none",
				field and field.id or "none")
			local stand = own and views(player, "nest_worm", own)
			-- a worm risen from a sac: one the nest's own clock made (its sacs ripen while he is
			-- near), else from its nearest living sac now
			local risen
			for _, pl in ipairs(NP.places()) do
				if pl.risen and pl.site == nest.site and rim_of(pl) and not risen then risen = pl end
			end
			local sac = not risen and wait_for(function()
				for _, pl in ipairs(entry.sacs) do
					if live_ent(pl) then return true end
				end
			end, 30)
			if sac then
				local pp = player:get_pos()
				local e, d0
				for _, pl in ipairs(entry.sacs) do
					local ent = live_ent(pl)
					if ent then
						local d = vector.distance(ent.object:get_pos(), pp)
						if not d0 or d < d0 then e, d0 = ent, d end
					end
				end
				if e and NP.ripen(e) then
					for _, pl in ipairs(NP.places()) do
						if pl.risen and pl.site == nest.site then risen = pl end
					end
				end
			end
			if risen then views(player, "risen_worm", risen) else log("FAIL no sac ripened") end
			if field then views(player, "field_worm", field) end
			-- the nest's worm wakes, rises, stands its clip, sinks; the rim back
			if own and stand and rim_of(own) then
				hud_off(player)
				player:set_pos(stand)
				local c = own.cells[1]
				look_at(player, stand, p(c.x, c.y + 0.2, c.z))
				wait(SETTLE)
				log("BURST nest_rise")
				wait_for(function() return read_ack() == "nest_rise:start" end, 60)
				local t0 = core.get_us_time()
				NP.emerge(own, true)
				log("woke %s", own.id)
				wait_for(function() return rim_of(own) == nil end, 5)
				log("risen out at %.2f s", (core.get_us_time() - t0) / 1e6)
				wait_for(function() return rim_of(own) ~= nil end, 10)
				log("rim back at %.2f s; %s", (core.get_us_time() - t0) / 1e6, rim_of(own) and bones(own.rim) or "-")
				wait_for(function() return read_ack() == "nest_rise" end, 60)
			end
		end
	end
	log("shutdown")
	core.request_shutdown("probe done", false, 0)
end

if AUTO then
	core.register_globalstep(function(dtime)
		if not thread then
			if not player_ref() then return end
			thread = coroutine.create(scenario)
		end
		if coroutine.status(thread) == "dead" then return end
		local ok, err = coroutine.resume(thread, dtime)
		if not ok then
			log("SCENARIO ERROR %s", debug.traceback(thread, tostring(err)))
			log("shutdown")
			core.request_shutdown("probe failed", false, 0)
		end
	end)
end
