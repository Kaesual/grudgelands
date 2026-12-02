-- Round 91 DEATH probe (never shipped; staged by tools/r91_death/capture.sh through
-- tools/luanti_headless.sh PROBE=).
--
-- With r91death_auto = true it takes one real client (NAME) through the parts r91death_only
-- names (all when empty), logs "SHOT <name>" when a view is ready and waits for
-- <world>/r91death_ack (the script takes the screenshot), or "TIMED <name> <offsets>" for a
-- series: the script writes <name> into <world>/r91death_go, the probe acts at once (a
-- kill) and the script takes <name>_<i> at each offset (seconds) after it:
--   brood      the Cradleback's death at her own site in her fight, as a player sees it
--   sac        a Worm Nest over three minutes with its real clock: a player standing there
--              (not peaceful, kept alive, never hitting back): what fills, ripens, rises,
--              breaks out, and what stops it; a shot every 20 s
--   deaths     every Nether creature's death in a daylight studio (a shot halfway through
--              its death clip, at its end, a second later and after its removal)
--   clutch     the Cradleback's clutch from a melee player's spot at her body: the shot
--              during the warning and whether the sweep reaches him
--   sacstates  a nest's sacs through their states (the clock shortened), a sac's death
-- THE TRACE: every Nether creature that dies is watched from its death to its removal:
-- each change of its animation (whoever wrote it), every bone override and its removal,
-- logged with the seconds since the death ("trace" lines).
local P = "[r91death] "
local NAME = "grugcap"
local AUTO = core.settings:get_bool("r91death_auto", false)
local SETTLE = tonumber(core.settings:get("r91death_settle") or "") or 3
local ONLY = core.settings:get("r91death_only") or ""
local function part(name)
	return ONLY == "" or ("," .. ONLY .. ","):find("," .. name .. ",", 1, true) ~= nil
end
local C = grug_mobs.nether_cast
local NP = grug_mobs.nether
local N = grug_mapgen.nether
local MB = grug_mobs.nether_minibosses
local B = C.CRADLEBACK

local WORM, IMP, BROOD = "grug_mobs:nether_worm", "grug_mobs:nether_imp", "grug_mobs:nether_worm_boss"

local function log(fmt, ...)
	core.log("action", P .. (select("#", ...) > 0 and fmt:format(...) or fmt))
end
local function check(ok, label)
	log("%s %s", ok and "PASS" or "FAIL", label)
	return ok
end
local function p(x, y, z) return {x = x, y = y, z = z} end
local function now() return core.get_us_time() / 1e6 end

-- ---- the trace ------------------------------------------------------------------------

local watched = {}
local function since(w) return (core.get_us_time() - w.t0) / 1e6 end
local function anim_text(obj)
	local range, speed, blend, loop = obj:get_animation()
	if not range then return "none" end
	return ("%d-%d @%s blend %s loop %s"):format(range.x, range.y, tostring(speed), tostring(blend),
		tostring(loop))
end

-- A creature dying: watched from the check that finds its health gone.
do
	local check_for_death = mobs.mob_class.check_for_death
	mobs.mob_class.check_for_death = function(self, cause)
		local obj = self.object
		local fresh = self.state ~= "die" and (self.health or 1) <= 0 and obj and obj:get_pos() and
			self.name and self.name:find("nether", 1, true)
		if fresh then
			watched[obj] = {name = self.name:sub(11), t0 = core.get_us_time(), anim = "?"}
			log("trace %s +0.00 dies (%s), before: %s", self.name:sub(11), tostring(cause and cause.type),
				anim_text(obj))
		end
		local r = check_for_death(self, cause)
		if fresh then
			local w = watched[obj]
			w.anim = obj:get_pos() and anim_text(obj) or "removed"
			log("trace %s +%.2f after the death check: %s (state %s)", w.name, since(w), w.anim,
				tostring(self.state))
		end
		return r
	end
end

-- Every write any code makes on a watched object (any ObjectRef's method table:
-- registerClass's __metatable is the method table itself).
local wrapped = false
local function wrap_methods(any)
	if wrapped then return end
	wrapped = true
	local methods = getmetatable(any)
	if type(methods) ~= "table" then
		log("trace: no method table to wrap")
		return
	end
	for _, m in ipairs({"set_animation", "set_bone_override", "remove", "set_properties"}) do
		local orig = methods[m]
		methods[m] = function(obj, a, ...)
			local w = watched[obj]
			if w then
				local what = ""
				if m == "set_animation" and type(a) == "table" then
					local speed, blend, loop = ...
					what = ("%s-%s @%s blend %s loop %s"):format(tostring(a.x), tostring(a.y), tostring(speed),
						tostring(blend), tostring(loop))
				elseif m == "set_bone_override" then
					what = tostring(a)
				elseif m == "set_properties" and type(a) == "table" then
					local keys = {}
					for k in pairs(a) do keys[#keys + 1] = k end
					table.sort(keys)
					what = table.concat(keys, ",")
				end
				log("trace %s +%.2f %s %s", w.name, since(w), m, what)
				if m == "remove" then watched[obj] = nil end
			end
			return orig(obj, a, ...)
		end
	end
end

-- Once a step: any change of a watched object's animation, and its end.
core.register_globalstep(function()
	for obj, w in pairs(watched) do
		if not obj:get_pos() then
			log("trace %s +%.2f gone", w.name, since(w))
			watched[obj] = nil
		else
			local a = anim_text(obj)
			if a ~= w.anim then
				log("trace %s +%.2f animation now %s", w.name, since(w), a)
				w.anim = a
			end
		end
	end
end)

-- The Cradleback's own hits on a player (her clutch's egg and pools: nether_mobs.lua
-- hit_still, a punch reason naming her body).
local her_hits = {}
core.register_on_player_hpchange(function(player, change, reason)
	local ent = reason and reason.object and reason.object.get_luaentity and reason.object:get_luaentity()
	if ent and ent.name == BROOD and change < 0 then
		local name = player:get_player_name()
		her_hits[name] = (her_hits[name] or 0) + 1
		log("her hit on %s: %d", name, change)
	end
	return change
end, false)

-- ---- helpers ---------------------------------------------------------------------------

local function places_of(kind)
	local out = {}
	for _, pl in ipairs(NP.places() or {}) do
		if pl.kind == kind then out[#out + 1] = pl end
	end
	return out
end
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
				if y and clear and clear >= 2 and math.abs(y - pos.y) <= 1 and
						grug_mobs.nether_sees(p(pos.x, pos.y + 1, pos.z), p(x, y + 1.2, z)) then
					local k = math.abs(d - mid)
					if not best_k or k < best_k then best, best_k = p(x, y, z), k end
				end
			end
		end
	end
	return best
end
local function look_at(player, from, at)
	local dx, dy, dz = at.x - from.x, at.y - (from.y + 1.5), at.z - from.z
	player:set_look_horizontal(math.atan2(-dx, dz))
	player:set_look_vertical(-math.atan2(dy, math.sqrt(dx * dx + dz * dz)))
end

local thread
local topping = true
local contacts = {}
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
local function read_file(name)
	local file = io.open(core.get_worldpath() .. "/" .. name, "r")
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
local function emerge(pos, r)
	local done = false
	core.emerge_area(vector.subtract(pos, r), vector.add(pos, r), function(_, _, remaining)
		if remaining == 0 then done = true end
	end)
	wait_for(function() return done end, 120)
end
local function shot(name, extra)
	log("SHOT %s%s", name, extra and (" " .. extra) or "")
	wait_for(function() return read_file("r91death_ack") == name end, 60)
end
-- A timed series: the script takes <name>_<i> `offsets[i]` seconds after `act` ran.
local function timed(name, offsets, act)
	local list = {}
	for i, o in ipairs(offsets) do list[i] = ("%.2f"):format(o) end
	log("TIMED %s %s", name, table.concat(list, ","))
	wait_for(function() return read_file("r91death_go") == name end, 30)
	act()
	log("acted %s", name)
	wait_for(function() return read_file("r91death_ack") == name end, 60)
end
local function light(centre, reach)
	local f = N.walk_at(centre)
	if not f then return end
	for x = centre.x - reach, centre.x + reach do
		for z = centre.z - reach, centre.z + reach do
			if x % 4 == 0 and z % 4 == 0 then
				local y = C.grid_feet(f, x, z)
				if y and core.get_node(p(x, y, z)).name == "air" then
					core.set_node(p(x, y, z), {name = "default:torch", param2 = 1})
				end
			end
		end
	end
end
local function go(player, stand, at)
	grug_core.cancel_dash(player)
	player:set_pos(p(stand.x, stand.y - 0.45, stand.z))
	if at then look_at(player, stand, at) end
end
local function alive(pl)
	local out = {}
	for _, o in ipairs(pl.live or {}) do
		local e = o:get_luaentity()
		if e and (e.health or 0) > 0 and e.state ~= "die" then out[#out + 1] = e end
	end
	return out
end
local function calm(on)
	local privs = core.get_player_privs(NAME)
	privs.peaceful_player = on or nil
	core.set_player_privs(NAME, privs)
end
local function away(player, pl)
	local cell = ring_cell(pl.pos, 40, 46)
	if cell then go(player, cell) else player:set_pos(p(pl.pos.x, pl.pos.y + 40, pl.pos.z)) end
end
local function fight(es, player)
	contacts = {}
	for _, e in ipairs(es) do
		e:do_attack(player, true)
		contacts[#contacts + 1] = e
	end
end
-- A kill by the player's punch (the game's path); its health first set to 1.
local function kill(e, player)
	e.health = 1
	e.object:punch(player, 1, {full_punch_interval = 1, damage_groups = {fleshy = 100}}, nil)
	if e.state ~= "die" and e.object:get_pos() then
		log("the punch did not kill %s (health %s): the death check directly", e.name, tostring(e.health))
		e.health = 0
		e:check_for_death({type = "punch", puncher = player})
	end
end
local function die_seconds(name)
	local a = core.registered_entities[name].animation
	if not (a and a.die_start and a.die_end) then return 0 end
	return (a.die_end - a.die_start) / (a.die_speed or 15)
end
local function hold_seconds()
	return rawget(C, "DEATH_HOLD") or 0
end

-- ---- brood: the Cradleback's death at her site ------------------------------------------

local function ordinary_brood()
	local held = {}
	for _, s in ipairs(places_of("sac")) do held[s.site] = true end
	for _, pl in ipairs(places_of("boss")) do
		if not held[pl.site] then return pl end
	end
	return places_of("boss")[1]
end

local function brood_run(player)
	local pl = ordinary_brood()
	if not check(pl ~= nil, "brood a Cradleback's site in the layout") then return end
	log("brood place %s at %s", pl.id, core.pos_to_string(pl.pos))
	calm(true)
	emerge(pl.pos, 30)
	light(pl.pos, 10)
	local c = pl.cells[1]
	local stand = ring_cell(c, 6, 8) or c
	go(player, stand, p(c.x, c.y + 1.2, c.z))
	NP.visit(player)
	if not check(wait_for(function() return #alive(pl) == 1 end, 10), "brood she stands at her site") then return end
	local e = alive(pl)[1]
	wait(SETTLE)
	calm(false)
	fight({e}, player)
	wait(4)
	local q = e.object:get_pos()
	look_at(player, stand, p(q.x, q.y + 1.1, q.z))
	wait(0.5)
	local clip = die_seconds(BROOD)
	log("brood her death clip %.2f s, hold %.2f s, phase %s", clip, hold_seconds(),
		tostring(e.temp.grug_nm_cycle and e.temp.grug_nm_cycle.phase))
	timed("brood_death", {0.15, 0.45, 0.8, 1.15, 1.5, 2.0, 2.6, 3.4}, function() kill(e, player) end)
	calm(true)
	away(player, pl)
end

-- ---- sac: a Worm Nest over three minutes --------------------------------------------------

local function sac_run(player)
	local sacs = places_of("sac")
	if not check(#sacs > 0, "sac a Worm Nest's sacs in the layout") then return end
	local held = {}
	for _, pl in ipairs(places_of("boss")) do held[pl.site] = true end
	local nest = sacs[1].nest
	for _, pl in ipairs(sacs) do if not held[pl.site] then nest = pl.nest break end end
	local mine = {}
	for _, pl in ipairs(sacs) do if pl.nest == nest then mine[#mine + 1] = pl end end
	local form = "?"
	for _, po in ipairs(N.placements.pois or {}) do
		if po.kind == "nest" and po.site == nest.site then form = tostring(po.form) end
	end
	local function field()
		local out = {}
		for _, pl in ipairs(NP.places()) do
			if pl.kind == "lurk" and pl.site == nest.site then out[#out + 1] = pl end
		end
		return out
	end
	log("sac nest %s (%s) at %s: %d sacs, %d vents, %d worms of its field, a held nest: %s", nest.id, form,
		core.pos_to_string(nest.pos), #mine, #nest.vents, #field(), tostring(held[nest.site] == true))
	for i, pl in ipairs(mine) do log("sac %d at %s ripens %d s after the arrival", i, core.pos_to_string(pl.pos), pl.ripen) end
	for _, w in ipairs(field()) do
		local on = false
		for _, v in ipairs(nest.vents) do
			if math.abs(v.x - w.pos.x) < 0.5 and math.abs(v.z - w.pos.z) < 0.5 then on = true end
		end
		log("sac field worm %s at %s, on a vent: %s", w.id, core.pos_to_string(w.pos), tostring(on))
	end
	calm(true)
	emerge(nest.pos, 30)
	light(nest.pos, 12)
	-- where /r91 nest puts a player: about five nodes off the nest's middle
	local stand = ring_cell(nest.pos, 4, 6) or nest.pos
	go(player, stand, p(nest.pos.x, nest.pos.y + 0.5, nest.pos.z))
	log("sac the player stands %.1f nodes from the nest's middle", vector.distance(stand, nest.pos))
	wait(1)
	calm(false)
	local start = now()
	local state = {}
	local function say(key, text, t)
		if state[key] ~= text then
			log("sac t=%5.1f %s: %s", t, key, text)
			state[key] = text
		end
	end
	local ripe_wait = {}
	local next_shot = 0
	local shots = 0
	while now() - start < 180 do
		local t = now() - start
		local tnow = now()
		for i, pl in ipairs(mine) do
			local e = alive(pl)[1]
			local s
			if e then
				local at = C.ripe_at(pl.nest, pl, tnow)
				-- a ripe sac still there a second after its time: what holds it
				if at and tnow > at + 1 and not ripe_wait[i] then
					ripe_wait[i] = true
					local all = 0
					for _, w in ipairs(field()) do if not w.gone then all = all + 1 end end
					local vent = C.free_vent(nest.vents, pl.pos, field())
					log("sac t=%5.1f sac %d is ripe and waits: %d worms of the nest (cap %d), a free vent: %s", t, i,
						all, C.SAC.cap, vent and core.pos_to_string(vent) or "none")
				end
				s = (e._sac_state or (e._sac_warn and "ripening" or "alive")) ..
					(at and (" ripe at t=%.0f"):format(at - start) or " no clock")
			else
				s = NP.due(pl.id) and "gone (back in 30 min)" or "empty"
			end
			say("sac " .. i, s, t)
		end
		for _, w in ipairs(field()) do
			local s
			if w.gone then s = "gone for good"
			elseif w.waking then s = "rising"
			elseif #alive(w) > 0 then
				local e = alive(w)[1]
				s = "out" .. (e.attack and " fighting" or "")
			elseif w.rim and w.rim:get_pos() then s = "buried"
			elseif NP.due(w.id) then s = "dead (respawn due)"
			else s = "empty" end
			say("worm " .. w.id, s, t)
		end
		say("nest", nest.arrival and ("clock from t=%.0f"):format(nest.arrival - start) or "no clock", t)
		if t >= next_shot then
			next_shot = next_shot + 20
			shots = shots + 1
			look_at(player, stand, p(nest.pos.x, nest.pos.y + 0.5, nest.pos.z))
			shot(("sac_t%03d"):format(math.floor(t + 0.5)))
		else
			wait(1)
		end
	end
	local risen, out, ripened = 0, 0, 0
	for _, w in ipairs(field()) do
		if w.risen then risen = risen + 1 end
		if #alive(w) > 0 then out = out + 1 end
	end
	for _, pl in ipairs(mine) do if NP.due(pl.id) then ripened = ripened + 1 end end
	log("sac after 180 s: %d of %d sacs gone (ripened or burst), %d worms risen from sacs, %d worms out now, " ..
		"stats risen %d", ripened, #mine, risen, out, NP.stats.risen or 0)
	calm(true)
	away(player, mine[1])
end

-- ---- clutch: the melee player at her body -----------------------------------------------

local function clutch_run(player)
	local pl = ordinary_brood()
	if not check(pl ~= nil, "clutch a Cradleback's site in the layout") then return end
	calm(true)
	emerge(pl.pos, 30)
	light(pl.pos, 10)
	local c = pl.cells[1]
	go(player, ring_cell(c, 6, 8) or c, p(c.x, c.y + 1.2, c.z))
	NP.visit(player)
	if not check(wait_for(function() return #alive(pl) == 1 end, 10), "clutch she stands at her site") then return end
	local e = alive(pl)[1]
	local q = e.object:get_pos()
	-- a melee player's spot: a walking cell two nodes from her middle
	local melee = ring_cell(p(math.floor(q.x + 0.5), math.floor(q.y + 0.5), math.floor(q.z + 0.5)), 1.9, 2.3)
	if not check(melee ~= nil, "clutch a walking cell at her body") then return end
	go(player, melee, p(q.x, q.y + 1.0, q.z))
	wait(SETTLE)
	calm(false)
	fight({e}, player)
	local st
	wait_for(function()
		st = e.temp and e.temp.grug_nm_cycle
		return st and st.phase == "recover"
	end, 12)
	if st and st.phase == "recover" then st.left = 0.05 end
	if not check(wait_for(function() return st and st.phase == "clutch_warn" end, 4), "clutch her warning") then
		calm(true)
		return
	end
	local pp = player:get_pos()
	local aim = st.aim
	local along, lateral = C.lane_frame(e.object:get_pos(), aim.fx, aim.fz, pp)
	log("clutch the player at along %.2f, lateral %.2f; the middle groove %d points from %.1f", along, lateral,
		#aim.lanes[2].points, aim.lanes[2].head or B.lane_start)
	local h0 = her_hits[NAME] or 0
	-- (looking down and to the side at the middle groove's edge beside him, from her
	-- collision front past him: the marks, not her body)
	local hq = e.object:get_pos()
	local rx, rz = aim.fz, -aim.fx
	local ea, el = 2.6, B.lane_half - 0.15
	look_at(player, pp, p(hq.x + aim.fx * ea + rx * el, pp.y - 0.4, hq.z + aim.fz * ea + rz * el))
	timed("clutch_warn", {0.2, 0.8}, function() end)
	wait_for(function() return st.phase ~= "release" and st.phase ~= "clutch_warn" end, 4)
	wait(0.3)
	local n = (her_hits[NAME] or 0) - h0
	log("clutch her hits on the melee player through the sweep: %d", n)
	check(n >= 1, "clutch the sweep reaches the melee player at her body")
	calm(true)
	away(player, pl)
end

-- ---- sacstates: a nest's sacs through their states ----------------------------------------

local function sacstates_run(player)
	local sacs = places_of("sac")
	if not check(#sacs > 0, "sacstates a Worm Nest") then return end
	local held = {}
	for _, pl in ipairs(places_of("boss")) do held[pl.site] = true end
	local nest = sacs[1].nest
	for _, pl in ipairs(sacs) do if not held[pl.site] then nest = pl.nest break end end
	local mine = {}
	for _, pl in ipairs(sacs) do if pl.nest == nest then mine[#mine + 1] = pl end end
	calm(true)
	emerge(nest.pos, 30)
	light(nest.pos, 12)
	-- (the probe shortens the clock: 24 s and four more a sac)
	for i, pl in ipairs(mine) do pl.ripen = 20 + 4 * i end
	local first = mine[1]
	local stand = ring_cell(first.pos, 2.5, 3.5) or ring_cell(nest.pos, 3, 6) or nest.pos
	go(player, stand, p(first.pos.x, first.pos.y + 0.3, first.pos.z))
	local start = now()
	wait_for(function()
		NP.visit(player)
		return #alive(first) == 1
	end, 15)
	local e = alive(first)[1]
	if not check(e ~= nil, "sacstates the first sac filled") then return end
	local function look() return e._sac_state or (e._sac_warn and "ripe" or "?") end
	log("sacstates the first sac's state %s", look())
	wait(2)
	shot("sacstate_early", look())
	local seen = {[look()] = true}
	local at = start + first.ripen
	while now() < at + 4 and e.object:get_pos() do
		local s = look()
		if not seen[s] then
			seen[s] = true
			log("sacstates t=%.1f the first sac now %s", now() - start, s)
			wait(0.5)
			if e.object:get_pos() then shot("sacstate_" .. s) end
		end
		wait(0.2)
	end
	log("sacstates the first sac's states seen: %s", (function()
		local l = {}
		for k in pairs(seen) do l[#l + 1] = k end
		table.sort(l)
		return table.concat(l, ",")
	end)())
	-- a sac killed (the last to ripen): its death
	local last = mine[#mine]
	local second = last ~= first and alive(last)[1]
	if second then
		local q = second.object:get_pos()
		local cam = ring_cell(last.pos, 2.5, 3.5)
		if cam then go(player, cam, p(q.x, q.y + 0.3, q.z)) end
		wait(1)
		local clip = die_seconds(MB.SAC)
		timed("sac_death", {0.15, math.max(0.4, clip), math.max(0.4, clip) + 1, math.max(0.4, clip) + hold_seconds() + 0.7},
			function() kill(second, player) end)
	end
	away(player, first)
end

-- ---- deaths: every creature in a daylight studio ------------------------------------------

local CAST = {
	{WORM, 5}, {IMP, 4}, {BROOD, 7}, {"grug_mobs:nether_gargoyle", 5}, {"grug_mobs:nether_demon", 7},
	{"grug_mobs:nether_succubus", 5}, {MB.PALE, 6}, {MB.EMBER, 6}, {MB.WIDOW, 6}, {MB.PLUMB, 8},
	{"grug_mobs:nether_bailiff", 4}, {"grug_mobs:nether_boss", 13}, {MB.SAC, 3.5},
}

local function deaths_run(player)
	local at = vector.round(player:get_pos())
	local S = vector.offset(at, 0, 60, 0)
	emerge(S, 22)
	local vm = core.get_voxel_manip()
	local minp, maxp = vector.offset(S, -16, -2, -16), vector.offset(S, 16, 16, 16)
	local emin, emax = vm:read_from_map(minp, maxp)
	local area = VoxelArea(emin, emax)
	local data = vm:get_data()
	local air, light_id, dark = core.get_content_id("air"), core.get_content_id("default:silver_sandstone"),
		core.get_content_id("default:stone")
	for z = minp.z, maxp.z do
		for y = minp.y, maxp.y do
			for x = minp.x, maxp.x do
				local rx, ry, rz = x - S.x, y - S.y, z - S.z
				local id = air
				if math.abs(rx) <= 15 and math.abs(rz) <= 15 and ry <= 0 and ry >= -1 then
					id = (rx + rz) % 2 == 0 and light_id or dark
				end
				data[area:index(x, y, z)] = id
			end
		end
	end
	vm:set_data(data)
	vm:write_to_map(true)
	core.set_timeofday(0.5)
	calm(true)
	topping = true
	local hold = hold_seconds()
	for _, row in ipairs(CAST) do
		local name, dist = row[1], row[2]
		local short = name:sub(11)
		local feet = vector.offset(S, 0, 0.5, 0)
		local obj = grug_mobs.add_entity_unsaved(feet, name)
		local e = obj and obj:get_luaentity()
		if not check(e ~= nil, "deaths " .. short .. " stands in the studio") then return end
		-- it stands: no step of its own (no target, no attempt, no place)
		e.do_custom = function() return false end
		obj:set_yaw(math.rad(35))
		local az = math.rad(35)
		local cam = p(S.x - math.sin(az) * dist, S.y + 0.5, S.z + math.cos(az) * dist)
		wait(1.5)
		local q = obj:get_pos()
		local cb = e._grug_cbox or {0, 0, 0, 0, 1.5, 0}
		local mid = p(q.x, q.y + (cb[5] or 1.5) * 0.45, q.z)
		go(player, p(cam.x, cam.y + 0.45, cam.z), mid)
		wait(1.5)
		local clip = die_seconds(name)
		local offsets = {math.max(0.15, clip / 2), clip + 0.1, clip + 1.0, clip + hold + 0.7}
		log("deaths %s: its death clip %.2f s, hold %.2f s, shots at %s", short, clip, hold,
			table.concat({("%.2f"):format(offsets[1]), ("%.2f"):format(offsets[2]), ("%.2f"):format(offsets[3]),
				("%.2f"):format(offsets[4])}, ","))
		local t_kill
		timed("death_" .. short, offsets, function()
			t_kill = now()
			e.health = 0
			e:check_for_death({type = "punch", puncher = player})
		end)
		wait(0.3)
		check(not obj:get_pos(), ("deaths %s removed by the end of its series (%.1f s after its death)"):format(short,
			now() - t_kill))
		if obj:get_pos() then obj:remove() end
	end
end

-- ---- the run ---------------------------------------------------------------------------

local function scenario()
	wait_for(function()
		local player = player_ref()
		return player and grug_core.world_preparation_status().ready and
			player:get_meta():get_string("grug_classes:arriving") == ""
	end, 180)
	local player = player_ref()
	wrap_methods(player)
	if not grug_classes.get_class(player) then
		submit(player, "", {faction_accord = "Accord"})
		submit(player, "", {race_dwarf = "Dwarf"})
		submit(player, "", {class_warrior = "Warrior"})
		submit(player, "", {create_character = "Create"})
		wait(1)
	end
	core.close_formspec(NAME, "")
	grug_xp.set_xp(player, grug_xp.xp_for_level(60))
	player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false,
		breathbar = false, minimap = false, minimap_radar = false})
	if not check(N.ready and NP.places() ~= nil, "the layout and the places are ready") then
		log("shutdown")
		core.request_shutdown("probe done", false, 0)
		return
	end
	if part("deaths") then deaths_run(player) end
	if part("brood") then brood_run(player) end
	if part("clutch") then clutch_run(player) end
	if part("sacstates") then sacstates_run(player) end
	if part("sac") then sac_run(player) end
	log("stats spawned %d deaths %d risen %d", NP.stats.spawned, NP.stats.deaths, NP.stats.risen or 0)
	log("shutdown")
	core.request_shutdown("probe done", false, 0)
end

local top = 0
local contact_t = 0
core.register_globalstep(function(dtime)
	top = top + dtime
	if top >= 0.5 then
		top = 0
		local player = player_ref()
		if topping and player and player:get_hp() > 0 then
			player:set_hp(player:get_properties().hp_max)
		end
		contact_t = contact_t + 1
		if contact_t >= 6 then
			contact_t = 0
			for _, e in ipairs(contacts) do
				if e.object:get_pos() then
					e.temp = e.temp or {}
					e.temp.grug_last_contact = grug_core.mono_time()
				end
			end
		end
	end
	if not AUTO then return end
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
