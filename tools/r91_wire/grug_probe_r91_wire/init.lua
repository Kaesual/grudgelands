-- Disposable Round 91 WIRE capture probe (never shipped), staged by tools/r91_wire/capture.sh
-- through tools/luanti_headless.sh PROBE=. With r91wire_auto = true it takes one real client
-- through the places this lane wired (the art lane's brood sac, the Bone Bridge's bone, the
-- Fallen Camp's pieces) and logs "SHOT <name>" at each view, waiting for <world>/r91wire_ack:
--   nest     a Worm Nest no mini-boss holds, by torch: its sacs held each in another state
--            (young, swollen, ripe, hatch, die: their clips and skins), the floor under them
--   timing   another such nest over three minutes with the real clock: a player standing
--            there (immortal, never hitting back): what fills, ripens, hatches, rises; a shot
--            every 30 s; every change logged ("timing t=")
--   bridge   the layout's first Bone Bridge no mini-boss holds: a span, the corner where it
--            leaves the islet, the islet's ring, a tee where there is one
--   camp     the first camp of each form, from its entrance (where a way into its cavern
--            comes in, on its side away from the camp's head): as seen, brightened, with a
--            torch set a few nodes in; and from above
-- Each bridge and camp view twice: as the player sees it, and brightened ("_lit": the
-- player's static light curve lifted, Luanti 5.18: the shape, not the game's look). The
-- census logs a bridge's and each camp's nodes against the generator's own.
local P = "[r91wire] "
local NAME = "grugcap"
local AUTO = core.settings:get_bool("r91wire_auto", false)
local SETTLE = tonumber(core.settings:get("r91wire_settle") or "") or 6
local ONLY = core.settings:get("r91wire_only") or ""
local function part(name)
	return ONLY == "" or ("," .. ONLY .. ","):find("," .. name .. ",", 1, true) ~= nil
end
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
	local file = io.open(core.get_worldpath() .. "/r91wire_ack", "r")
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
-- the brightened light curve (a node at light 0 drawn at 80 of 255)
local LIT = {80, 92, 104, 116, 128, 140, 152, 164, 176, 188, 200, 212, 224, 236, 246, 255}
-- One view (`lit`: also brightened); the camera's feet at pos (it floats: no gravity).
local function shot(player, name, pos, to, lit)
	hud_off(player)
	for _, l in ipairs(lit and {false, true} or {false}) do
		player:set_lighting({static = {light_curve = l and LIT or {}}})
		player:set_pos({x = pos.x, y = pos.y, z = pos.z})
		look_at(player, pos, to)
		wait(SETTLE)
		look_at(player, pos, to)
		local n = name .. (l and "_lit" or "")
		log("SHOT %s at %.1f,%.1f,%.1f (light %s)", n, pos.x, pos.y, pos.z, tostring(core.get_node_light(vector.round(pos))))
		wait_for(function() return read_ack() == n end, 60)
	end
	player:set_lighting({static = {light_curve = {}}})
end
-- a box's nodes against the generator's (grug_mapgen.nether.expected), with the kinds counted
local function census(what, b0, b1)
	local vm = core.get_voxel_manip()
	local e0, e1 = vm:read_from_map(b0, b1)
	local data, p2 = vm:get_data(), vm:get_param2_data()
	local want, wp2 = {}, {}
	N.expected(e0, e1, want, wp2, b0, b1)
	local area = VoxelArea:new({MinEdge = e0, MaxEdge = e1})
	local differ, n, count = 0, 0, {}
	for z = b0.z, b1.z do
		for y = b0.y, b1.y do
			for x = b0.x, b1.x do
				local i = area:index(x, y, z)
				n = n + 1
				if data[i] ~= want[i] or (p2[i] or 0) ~= (wp2[i] or 0) then differ = differ + 1 end
				local name = core.get_name_from_content_id(data[i])
				if name:find("^grug_nether:bone") or name:find("^grug_nether:crate") or name:find("supply_pack") or
						name:find("bedroll") or name:find("fire_ring") or name:find("banner") or name:find("fallen_fly") or
						name:find("spilled_pot") or name:find("vent_stone") then
					count[name:sub(13)] = (count[name:sub(13)] or 0) + 1
				end
			end
		end
	end
	local keys = {}
	for k in pairs(count) do keys[#keys + 1] = k end
	table.sort(keys)
	local parts = {}
	for _, k in ipairs(keys) do parts[#parts + 1] = k .. " " .. count[k] end
	log("census %s: %d nodes, %d differ from the generator's; %s", what, n, differ, table.concat(parts, ", "))
	return differ
end
local function ground(x, y0, z)
	for y = y0 + 6, y0 - 8, -1 do
		local def = core.registered_nodes[core.get_node(p(x, y - 1, z)).name]
		if def and def.walkable and core.get_node(p(x, y, z)).name == "air" then return y end
	end
	return y0
end
-- a walking cell of the floor's grid (C.grid_feet) between dmin and dmax from pos, nearest the
-- middle, on pos's level
local function ring_cell(pos, dmin, dmax, side)
	local f = N.walk_at(pos)
	if not f then return nil end
	local best, best_k
	local mid = (dmin + dmax) / 2
	for dz = -math.ceil(dmax), math.ceil(dmax) do
		for dx = -math.ceil(dmax), math.ceil(dmax) do
			local d = math.sqrt(dx * dx + dz * dz)
			local x, z = pos.x + dx, pos.z + dz
			if d >= dmin and d <= dmax and (not side or dx * side.x + dz * side.z > 0) then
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
-- the camera player peaceful (no creature takes him: the views without a fight's marks), but
-- not while the nest's clock is timed
local function calm(on)
	local privs = core.get_player_privs(NAME)
	privs.peaceful_player = on or nil
	core.set_player_privs(NAME, privs)
end
local function places_of(kind)
	local out = {}
	for _, pl in ipairs(NP.places() or {}) do
		if pl.kind == kind then out[#out + 1] = pl end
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
	for _, pl in ipairs(places_of("sac")) do
		if not held[pl.site] then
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
local function floor_name(pos)
	return core.get_node(p(pos.x, pos.y - 1, pos.z)).name
end

-- ---- nest: the sacs, each held in another state ---------------------------------------------
local function nest_run(player, entry)
	local nest = entry.nest
	local po = poi_of(nest.site)
	emerge(vector.subtract(nest.pos, 24), vector.add(nest.pos, 24))
	census("nest " .. nest.id .. " " .. tostring(po and po.form), vector.subtract(nest.pos, 12), vector.add(nest.pos, 12))
	local stand = ring_cell(nest.pos, 4, 5.5) or nest.pos
	player:set_pos(p(stand.x, stand.y, stand.z))
	local filled = wait_for(function()
		for _, pl in ipairs(entry.sacs) do if #alive(pl) == 0 then return false end end
		return true
	end, 20)
	log("nest %s (%s) at %s: %d sacs, all filled %s; under them: %s", nest.id, tostring(po and po.form),
		core.pos_to_string(nest.pos), #entry.sacs, tostring(filled), (function()
			local t = {}
			for _, pl in ipairs(entry.sacs) do t[#t + 1] = floor_name(pl.pos) end
			return table.concat(t, ", ")
		end)())
	-- each sac held in a state (its step off), the states in turn round the nest
	local STATES = {"young", "ripe", "hatch", "die", "swollen", "dormant"}
	table.sort(entry.sacs, function(a, b)
		return math.atan2(a.pos.z - stand.z, a.pos.x - stand.x) < math.atan2(b.pos.z - stand.z, b.pos.x - stand.x)
	end)
	local held = {}
	for i, pl in ipairs(entry.sacs) do
		local e = alive(pl)[1]
		if e then
			e.do_custom = function() return false end
			e._sac_state = nil
			grug_mobs.nether_sac_show(e, STATES[(i - 1) % #STATES + 1])
			held[#held + 1] = e
			log("nest sac %d at %s shows %s (clip %s)", i, core.pos_to_string(pl.pos), e._sac_state,
				tostring(e.animation_current))
		end
	end
	torch_near(stand)
	local mid = p(nest.pos.x, nest.pos.y + 0.3, nest.pos.z)
	local eye = p(stand.x, stand.y + 0.6, stand.z)
	shot(player, "nest_states", eye, mid, true)
	-- low and close: the floor under the sacs
	local near = ring_cell(entry.sacs[1].pos, 2, 3) or stand
	shot(player, "nest_close", p(near.x, near.y + 0.2, near.z), p(entry.sacs[1].pos.x, entry.sacs[1].pos.y, entry.sacs[1].pos.z))
	for _, e in ipairs(held) do
		if e.object:get_pos() then e.do_custom = nil; e._sac_state = nil end
	end
end

-- ---- timing: a nest over three minutes -----------------------------------------------------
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
	log("timing nest %s (%s) at %s: %d sacs, %d vents, %d worms of its field", nest.id, tostring(po and po.form),
		core.pos_to_string(nest.pos), #entry.sacs, #nest.vents, #field())
	for i, pl in ipairs(entry.sacs) do
		log("timing sac %d at %s ripens %d s after the arrival", i, core.pos_to_string(pl.pos), pl.ripen)
	end
	local stand = ring_cell(nest.pos, 4, 6) or nest.pos
	player:set_pos(p(stand.x, stand.y, stand.z))
	torch_near(stand)
	local start = now()
	local state, said = {}, {}
	local function say(key, text, t)
		if said[key] ~= text then
			log("timing t=%5.1f %s: %s", t, key, text)
			said[key] = text
		end
	end
	local next_shot = 0
	local mid = p(nest.pos.x, nest.pos.y + 0.3, nest.pos.z)
	while now() - start < 180 do
		local t = now() - start
		for i, pl in ipairs(entry.sacs) do
			local e = alive(pl)[1]
			local s
			if e then
				local at = C.ripe_at(pl.nest, pl, now())
				s = tostring(e._sac_state) .. " (clip " .. tostring(e.animation_current) .. ")" ..
					(at and (" ripe at t=%.0f"):format(at - start) or " no clock")
			else
				s = NP.due(pl.id) and ("gone, back at t=%.0f"):format(NP.due(pl.id) - os.time() + t) or "empty"
			end
			say("sac " .. i, s, t)
		end
		for _, w in ipairs(field()) do
			local s
			if w.gone then s = "gone for good"
			elseif w.waking then s = "rising"
			elseif #alive(w) > 0 then s = "out"
			elseif w.rim and w.rim:get_pos() then s = "buried"
			elseif NP.due(w.id) then s = "dead (respawn due)"
			else s = "empty" end
			say("worm " .. w.id .. (w.risen and " (from a sac)" or ""), s, t)
		end
		say("nest", nest.arrival and ("clock from t=%.0f"):format(nest.arrival - start) or "no clock", t)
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
	local risen, ripened = 0, 0
	for _, w in ipairs(field()) do if w.risen then risen = risen + 1 end end
	for _, pl in ipairs(entry.sacs) do if NP.due(pl.id) then ripened = ripened + 1 end end
	log("timing after 180 s: %d of %d sacs gone (ripened), %d worms risen from sacs, %d worms of the field, stats risen %d",
		ripened, #entry.sacs, risen, #field(), NP.stats.risen or 0)
end

-- ---- bridge -------------------------------------------------------------------------------
local function bridge_run(player)
	local po
	for _, q in ipairs(N.placements.pois or {}) do
		if q.kind == "bone_bridge" and not q.boss and not po then po = q end
	end
	if not po then
		log("no Bone Bridge no mini-boss holds")
		return
	end
	local s = N.site(po.site)
	local isl = po.spots.islet
	local r = s.reach + 4
	local b0 = {x = floor(s.x - r), y = s.y - 10, z = floor(s.z - r)}
	local b1 = {x = floor(s.x + r), y = s.y + 10, z = floor(s.z + r)}
	emerge(b0, b1)
	census("bridge " .. po.form .. " " .. po.id, b0, b1)
	local d = po.spots.deck[1]
	local ux, uz = d.to.x - d.from.x, d.to.z - d.from.z
	local len = math.sqrt(ux * ux + uz * uz)
	ux, uz = ux / len, uz / len
	log("bridge %s %s at %d,%d,%d, islet r %d, %d spans", po.form, po.id, isl.x, isl.y, isl.z, isl.r, #po.spots.deck)
	-- along the first span toward the islet, two thirds out, at eye height
	local fx, fz = floor(isl.x + ux * (isl.r + 6) + 0.5), floor(isl.z + uz * (isl.r + 6) + 0.5)
	local span = p(fx, ground(fx, isl.y, fz), fz)
	shot(player, "bridge_span", span, p(isl.x, isl.y, isl.z), true)
	-- the span's side from above, beside it: its rail along the sag
	local sx, sz = isl.x + ux * (isl.r + 5) - uz * 5, isl.z + uz * (isl.r + 5) + ux * 5
	shot(player, "bridge_side", p(sx, isl.y + 3, sz), p(isl.x + ux * (isl.r + 5), isl.y - 1, isl.z + uz * (isl.r + 5)), true)
	-- over the corner where that span leaves the islet
	local cx, cz = isl.x + ux * (isl.r + 1) - uz * 4, isl.z + uz * (isl.r + 1) + ux * 4
	shot(player, "bridge_corner", p(cx, isl.y + 4, cz), p(isl.x + ux * isl.r, isl.y, isl.z + uz * isl.r), true)
	-- the islet's ring from its far side
	local ix, iz = isl.x - ux * (isl.r + 3), isl.z - uz * (isl.r + 3)
	shot(player, "bridge_islet", p(ix, isl.y + 6, iz), p(isl.x, isl.y, isl.z), true)
	-- a tee or a cross, nearest the islet, from three nodes off and two up
	local tee = core.find_nodes_in_area(b0, b1, {"grug_nether:bone_rail_tee", "grug_nether:bone_rail_cross"})
	table.sort(tee, function(a, b)
		local da = (a.x - isl.x) * (a.x - isl.x) + (a.z - isl.z) * (a.z - isl.z)
		local db = (b.x - isl.x) * (b.x - isl.x) + (b.z - isl.z) * (b.z - isl.z)
		return da < db
	end)
	if tee[1] then
		local t = tee[1]
		local ox, oz = t.x - isl.x, t.z - isl.z
		local ol = math.max(0.1, math.sqrt(ox * ox + oz * oz))
		shot(player, "bridge_tee", p(t.x - ox / ol * 3, t.y + 2, t.z - oz / ol * 3), p(t.x, t.y, t.z), true)
		log("bridge tee or cross at %s: %s, %d of them in the box", core.pos_to_string(t), core.get_node(t).name, #tee)
	else
		log("bridge: no tee or cross on this bridge")
	end
end

-- ---- camps --------------------------------------------------------------------------------
local function camp_run(player)
	local seen = {}
	local layout = N.layout
	for _, po in ipairs(N.placements.pois or {}) do
		if po.kind == "camp" and not seen[po.form] then
			seen[po.form] = true
			local s = N.site(po.site)
			emerge(p(s.x - s.reach - 4, s.y - 8, s.z - s.reach - 4), p(s.x + s.reach + 4, s.y + 12, s.z + s.reach + 4))
			census("camp " .. po.form .. " " .. po.id, p(s.x - s.reach, s.y - 6, s.z - s.reach),
				p(s.x + s.reach, s.y + 6, s.z + s.reach))
			-- its entrance: the way into the cavern most behind the camp's head
			local best, bd
			for _, w in ipairs(layout.ways or {}) do
				if w.a == po.site or w.b == po.site then
					local o = N.site(w.a == po.site and w.b or w.a)
					local dx, dz = o.x - s.x, o.z - s.z
					local dl = math.sqrt(dx * dx + dz * dz)
					-- (a stairwell's cavern lies straight under: no direction)
					if dl >= 1 then
						local u = (dx * po.axis.x + dz * po.axis.z) / dl
						if not bd or u < bd then best, bd = {x = dx / dl, z = dz / dl}, u end
					end
				end
			end
			best = best or {x = -po.axis.x, z = -po.axis.z}
			local f = N.walk_at(p(s.x, s.y, s.z))
			local stand
			for k = s.reach, 2, -1 do
				local x, z = floor(s.x + best.x * k + 0.5), floor(s.z + best.z * k + 0.5)
				local y = f and C.grid_feet(f, x, z)
				if y and k <= s.rmin then
					stand = p(x, y, z)
					break
				end
			end
			stand = stand or p(s.x + best.x * (s.rmin - 1), s.y, s.z + best.z * (s.rmin - 1))
			local mid = p(s.x, s.y + 0.5, s.z)
			log("camp %s %s at %d,%d,%d (rmin %d), entrance at %s", po.form, po.id, s.x, s.y, s.z, s.rmin,
				core.pos_to_string(stand))
			shot(player, "camp_" .. po.form, stand, mid, true)
			-- a torch a few nodes in, as a player lights his way
			local tq = p(floor(stand.x + (s.x - stand.x) * 0.35 + 0.5), stand.y, floor(stand.z + (s.z - stand.z) * 0.35 + 0.5))
			local tc = ring_cell(tq, 0, 1.5)
			local torch = tc and torch_near(tc)
			log("camp %s torch at %s", po.form, torch and core.pos_to_string(torch) or "none")
			shot(player, "camp_" .. po.form .. "_torch", stand, mid, false)
			shot(player, "camp_" .. po.form .. "_above", p(stand.x, stand.y + 4, stand.z), mid, true)
		end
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
	if not (N.ready and NP.places()) then
		log("FAIL no layout or no places")
	else
		local list = nests()
		log("ordinary nests %d", #list)
		calm(true)
		if part("nest") and list[1] then nest_run(player, list[1]) end
		if part("bridge") then bridge_run(player) end
		if part("camp") then camp_run(player) end
		if part("timing") and list[2] then
			calm(false)
			timing_run(player, list[2])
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
