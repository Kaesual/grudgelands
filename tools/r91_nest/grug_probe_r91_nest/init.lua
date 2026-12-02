-- Disposable Round 91 NEST capture probe (never shipped), staged by tools/r91_nest/capture.sh
-- through tools/luanti_headless.sh PROBE=. With r91nest_auto = true it takes one real client to
-- the layout's Worm Nest with the most sacs that no mini-boss holds and stands him there for
-- three minutes with the real clock, never hitting anything (he ignores the sacs and the
-- worms; immortal, so the timeline runs its whole length): every change of a sac and of a
-- worm of the nest's field logged ("timing t="), the worms out and the cap over time, every
-- spit that struck him (its hit after the player-side fit, grug_core.mob_pressure_scale, what
-- an unarmoured level-60 player would have lost), a shot every 30 s ("SHOT <name>", waiting
-- for <world>/r91nest_ack). A cut-down copy of tools/r91_wire's probe (its timing part).
local P = "[r91nest] "
local NAME = "grugcap"
local AUTO = core.settings:get_bool("r91nest_auto", false)
local SETTLE = tonumber(core.settings:get("r91nest_settle") or "") or 6
local N = grug_mapgen.nether
local NP = grug_mobs.nether
local C = grug_mobs.nether_cast
local floor = math.floor

local function log(fmt, ...)
	core.log("action", P .. (select("#", ...) > 0 and fmt:format(...) or fmt))
end
local function p(x, y, z) return {x = x, y = y, z = z} end
local function now() return core.get_us_time() / 1e6 end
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
	local file = io.open(core.get_worldpath() .. "/r91nest_ack", "r")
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
-- a walking cell of the floor's grid between dmin and dmax from pos, nearest the middle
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
				if y and clear and clear >= 2 and math.abs(y - pos.y) <= 1 then
					local k = math.abs(d - mid)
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
local function alive(pl)
	local out = {}
	for _, o in ipairs(pl.live or {}) do
		local e = o:get_luaentity()
		if e and (e.health or 0) > 0 and e.state ~= "die" then out[#out + 1] = e end
	end
	return out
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
local function poi_of(site)
	for _, po in ipairs(N.placements.pois or {}) do
		if po.site == site then return po end
	end
end

-- the spits that strike him: their hit after the player-side fit (an unarmoured level-60
-- player's loss, the poison's 27 aside)
local struck = {n = 0, hp = 0, start = nil}
core.register_on_punchplayer(function(player, hitter, _, caps)
	if player:get_player_name() ~= NAME or not struck.start then return end
	local ent = hitter and hitter:get_luaentity()
	local raw = caps and caps.damage_groups and caps.damage_groups.fleshy or 0
	local level = ent and (ent._grug_attacker_level or ent._grug_level) or 65
	local hit = math.ceil(raw * grug_core.mob_pressure_scale(level))
	struck.n, struck.hp = struck.n + 1, struck.hp + hit
	log("timing t=%5.1f struck by %s: %d (raw %.2f)", now() - struck.start, ent and ent.name or "?", hit, raw)
end)

local function timing_run(player, entry)
	local nest = entry.nest
	local po = poi_of(nest.site)
	emerge(vector.subtract(nest.pos, 24), vector.add(nest.pos, 24))
	local function field()
		local out = {}
		for _, pl in ipairs(NP.places()) do
			if pl.kind == "lurk" and pl.site == nest.site then out[#out + 1] = pl end
		end
		return out
	end
	log("timing nest %s (%s) at %s: %d sacs, %d vents, %d worms of its field, the cap %d",
		nest.id, tostring(po and po.form), core.pos_to_string(nest.pos), #entry.sacs, #nest.vents,
		#field(), C.SAC.cap)
	for i, pl in ipairs(entry.sacs) do
		log("timing sac %d at %s ripens %d s after the arrival", i, core.pos_to_string(pl.pos), pl.ripen)
	end
	local stand = ring_cell(nest.pos, 2, 4) or nest.pos
	player:set_pos(p(stand.x, stand.y, stand.z))
	torch_near(stand)
	local start = now()
	struck.start = start
	local said = {}
	local function say(key, text, t)
		if said[key] ~= text then
			log("timing t=%5.1f %s: %s", t, key, text)
			said[key] = text
		end
	end
	local next_shot, cap_at, most = 0, nil, 0
	local mid = p(nest.pos.x, nest.pos.y + 0.3, nest.pos.z)
	while now() - start < 180 do
		local t = now() - start
		for i, pl in ipairs(entry.sacs) do
			local e = alive(pl)[1]
			local s
			if e then
				local at = C.ripe_at(pl.nest, pl, now())
				s = tostring(e._sac_state) .. (at and (" ripe at t=%.0f"):format(at - start) or " no clock")
			else
				s = NP.due(pl.id) and ("gone, back at t=%.0f"):format(NP.due(pl.id) - os.time() + t) or "empty"
			end
			say("sac " .. i, s, t)
		end
		local out, places = 0, 0
		for _, w in ipairs(field()) do
			local s
			if w.gone then s = "gone for good"
			elseif w.waking then s = "rising"
			elseif #alive(w) > 0 then s = "out"
			elseif w.rim and w.rim:get_pos() then s = "buried"
			elseif NP.due(w.id) then s = "dead (respawn due)"
			else s = "empty" end
			if s == "out" then out = out + 1 end
			if not w.gone then places = places + 1 end
			say("worm " .. w.id .. (w.risen and " (from a sac)" or ""), s, t)
		end
		say("worms", ("%d out of %d places (the cap %d)"):format(out, places, C.SAC.cap), t)
		if out > most then most = out end
		if not cap_at and places >= math.min(C.SAC.cap, #nest.vents) then
			cap_at = t
			log("timing t=%5.1f the nest is full: %d worm places", t, places)
		end
		if t >= next_shot then
			next_shot = next_shot + 30
			hud_off(player)
			player:set_pos(p(stand.x, stand.y, stand.z))
			look_at(player, stand, mid)
			local n = ("timing_t%03d"):format(floor(t + 0.5))
			log("SHOT %s", n)
			wait_for(function() return read_ack() == n end, 60)
		else
			wait(0.5)
		end
	end
	local risen, ripened, waiting = 0, 0, 0
	for _, w in ipairs(field()) do if w.risen then risen = risen + 1 end end
	for _, pl in ipairs(entry.sacs) do
		if NP.due(pl.id) then ripened = ripened + 1 elseif #alive(pl) > 0 then waiting = waiting + 1 end
	end
	log("timing after 180 s: %d of %d sacs ripened, %d wait ripe, %d worms risen from sacs, %d worms of the " ..
		"field, at most %d out at once, full at t=%s; struck %d times for %d health (the poison aside)",
		ripened, #entry.sacs, waiting, risen, #field(), most, cap_at and ("%.1f"):format(cap_at) or "never",
		struck.n, struck.hp)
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
	if not (N.ready and NP.places()) then
		log("FAIL no layout or no places")
	else
		local list = nests()
		log("ordinary nests %d", #list)
		if list[1] then timing_run(player, list[1]) else log("FAIL no ordinary nest") end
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
