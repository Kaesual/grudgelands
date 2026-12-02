-- Round 91 MINIBOSS probe (never shipped; staged by tools/r91_miniboss/capture.sh through
-- tools/luanti_headless.sh PROBE=).
--
-- With r91mb_auto = true it takes one real client (NAME) to each new mini-boss's held place
-- and a Worm Nest, logs "SHOT <name>" when a view is ready and waits for
-- <world>/r91mb_ack (the script takes the screenshot), and logs engine checks as PASS / FAIL:
--   wardens  the Lintel Wardens' seam: its warning, then the client put in its band takes
--            the lintel's hits (server side, every half second), and it breaks
--   widow    the Widow of Echoes: her draw moves the real client, then her echo from the
--            mask (alone, the same player) moves him again
--   plumb    the Plumb Collector: his rise over the weight's shadow (the rows of air on the
--            real islet and his lift), the drop's hit on the client in the shadow, his
--            landing; his gust throws the real client
--   sac      a Worm Nest: the client's arrival starts its sacs' clock (shortened here to 10 s
--            and more), a sac's warning, its ripening into a worm buried at a vent
--   cost     each new creature's step, measured over the run
-- The player is kept alive (health topped up twice a second, except through the hits it
-- measures) and never attacks.
local P = "[r91mb] "
local NAME = "grugcap"
local AUTO = core.settings:get_bool("r91mb_auto", false)
local SETTLE = tonumber(core.settings:get("r91mb_settle") or "") or 3
local ONLY = core.settings:get("r91mb_only") or ""
local function part(name)
	return ONLY == "" or ("," .. ONLY .. ","):find("," .. name .. ",", 1, true) ~= nil
end
local C = grug_mobs.nether_cast
local NP = grug_mobs.nether
local N = grug_mapgen.nether
local MB = grug_mobs.nether_minibosses

local function log(fmt, ...)
	core.log("action", P .. (select("#", ...) > 0 and fmt:format(...) or fmt))
end
local function check(ok, label)
	log("%s %s", ok and "PASS" or "FAIL", label)
	return ok
end
local function p(x, y, z) return {x = x, y = y, z = z} end
local function places_of(kind)
	local out = {}
	for _, pl in ipairs(NP.places() or {}) do
		if pl.kind == kind then out[#out + 1] = pl end
	end
	return out
end
local function hdist(a, b)
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

-- A walking cell dmin..dmax nodes from `pos` (feet row), within a row of it, in sight of
-- an eye 1.5 over pos: the one nearest the middle of the ring.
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

-- Every hit a mini-boss deals with its own hit (the nether kit's hit_still): logged and
-- counted per player.
local hits = {}
do
	local kit = grug_mobs.nether_kit
	local hit = kit.hit_still
	kit.hit_still = function(self, player, mult)
		local before = player:get_hp()
		local ok = hit(self, player, mult)
		local name = player:get_player_name()
		if ok then hits[name] = (hits[name] or 0) + 1 end
		log("moved hit %s x%s: %s, %d -> %d", self.name:sub(11), tostring(mult), tostring(ok), before,
			player:get_hp())
		return ok
	end
end

-- Each new creature's step, measured.
local cost = {}
for _, name in ipairs({MB.PALE, MB.EMBER, MB.WIDOW, MB.PLUMB, MB.SAC}) do
	local def = core.registered_entities[name]
	local step = def.do_custom
	cost[name] = {n = 0, us = 0}
	def.do_custom = function(self, dtime, ...)
		local t = core.get_us_time()
		local r = step(self, dtime, ...)
		local c = cost[name]
		c.n, c.us = c.n + 1, c.us + (core.get_us_time() - t)
		return r
	end
end

-- ---- the automatic run ---------------------------------------------------------------

local thread
local topping = true
-- The creatures the probe's player keeps in contact with (the leash's 15 s contact rule:
-- the probe's player never attacks).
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
local function read_ack()
	local file = io.open(core.get_worldpath() .. "/r91mb_ack", "r")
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
	wait_for(function() return read_ack() == name end, 60)
end
-- Torches on the walking cells round a spot (every 4 nodes, the walk data's: a bone deck
-- or a vent stone as well as brimstone).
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
local function feet_cell(q)
	return p(math.floor(q.x + 0.5), math.floor(q.y + 0.5), math.floor(q.z + 0.5))
end
-- Somewhere far from every creature to wait out a reset.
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
local function done_with(es)
	contacts = {}
	for _, e in ipairs(es) do if e.object:get_pos() then e.object:remove() end end
end

-- The Lintel Wardens: the seam's warning, the client put in its band, the lintel's hits.
local function wardens_run(player)
	local pl = places_of("wardens")[1]
	if not check(pl ~= nil, "wardens a held cathedral in the layout") then return end
	log("wardens place %s at %s, cells %s %s", pl.id, core.pos_to_string(pl.pos),
		core.pos_to_string(pl.cells[1]), core.pos_to_string(pl.cells[2]))
	calm(true)
	emerge(pl.pos, 30)
	light(pl.pos, 10)
	local stand = ring_cell(pl.pos, 6, 9) or pl.cells[1]
	go(player, stand, p(pl.pos.x, pl.pos.y + 1.5, pl.pos.z))
	NP.visit(player)
	wait_for(function() return #alive(pl) == 2 end, 10)
	local es = alive(pl)
	if not check(#es == 2, "wardens the pair stands at its place") then return end
	-- the client in the aisle between them: they come to him from both sides
	go(player, pl.pos, p(pl.cells[1].x, pl.cells[1].y + 1.5, pl.cells[1].z))
	wait(SETTLE)
	calm(false)
	fight(es, player)
	pl.pair.next_at = core.get_us_time() / 1e6 + 1.5
	if not check(wait_for(function() return pl.pair.seam ~= nil end, 12), "wardens their seam begins") then
		done_with(es)
		return
	end
	local seam = pl.pair.seam
	-- the shots from beside the seam (4 nodes off its middle, across it), then the client
	-- into its band at its middle
	local mid = p((seam.a.x + seam.b.x) / 2, math.floor(seam.a.y + 0.5), (seam.a.z + seam.b.z) / 2)
	local dx, dz = seam.b.x - seam.a.x, seam.b.z - seam.a.z
	local d = math.sqrt(dx * dx + dz * dz)
	local f = N.walk_at(mid)
	local side
	for _, k in ipairs({5, -5, 4, -4, 3, -3}) do
		side = side or (f and C.snap(f, feet_cell(p(mid.x - dz / d * k, mid.y, mid.z + dx / d * k))))
	end
	go(player, side or mid, p(mid.x, mid.y + 1.8, mid.z))
	log("wardens seam %.1f nodes long, the camera at %s", d, core.pos_to_string(side or mid))
	wait(0.6)
	shot("wardens_seam")
	wait_for(function() return seam.hard end, 3)
	wait(0.3)
	shot("wardens_lintel")
	go(player, mid, p(seam.a.x, seam.a.y + 2, seam.a.z))
	topping = false
	local h0 = hits[NAME] or 0
	local hp0 = player:get_hp()
	wait_for(function() return pl.pair.seam == nil end, 6)
	local n, hp1 = (hits[NAME] or 0) - h0, player:get_hp()
	topping = true
	log("moved lintel: %d hits on the client in its band, health %d -> %d", n, hp0, hp1)
	check(n >= 2 and hp1 < hp0, "wardens the lintel hits the real client standing in its band, every half second")
	calm(true)
	done_with(es)
	away(player, pl)
end

-- The Widow of Echoes: her draw and her echo, each moving the real client.
local function widow_run(player)
	local pl = places_of("widow")[1]
	if not check(pl ~= nil, "widow a held Hall of Voices in the layout") then return end
	log("widow place %s at %s", pl.id, core.pos_to_string(pl.pos))
	calm(true)
	emerge(pl.pos, 30)
	light(pl.pos, 10)
	local c = pl.cells[1]
	-- (the hall's own Stillvoices stay away for this run: the probe's)
	for _, v in ipairs(places_of("voice")) do
		if v.site == pl.site then
			v.size = 0
			for _, o in ipairs(v.live or {}) do if o:get_pos() then o:remove() end end
		end
	end
	-- a cell 6 to 8 nodes off in her sight whose draw toward her runs 3 nodes over the floor
	local f = N.walk_at(c)
	local height = f and function(x, z) return (C.grid_feet(f, math.floor(x + 0.5), math.floor(z + 0.5))) end
	local stand
	for r = 6, 8 do
		for dz = -r, r do
			for dx = -r, r do
				local x, z = c.x + dx, c.z + dz
				local y = f and C.grid_feet(f, x, z)
				local dd = math.sqrt(dx * dx + dz * dz)
				if not stand and y and math.abs(y - c.y) <= 1 and dd >= 6 and dd <= 8 and
						grug_mobs.nether_sees(p(c.x, c.y + 1.6, c.z), p(x, y + 1.2, z)) then
					local _, dist = C.draw_end(height, p(x, y, z), c)
					local _, dist2 = C.draw_end(height, p(x + (c.x - x) / dd * 3, y, z + (c.z - z) / dd * 3), c)
					if dist and dist >= 2.9 and dist2 and dist2 >= 1.5 then stand = p(x, y, z) end
				end
			end
		end
	end
	if not check(stand ~= nil, "widow a cell 6 to 8 nodes from her, a clear draw toward her") then return end
	go(player, stand, p(c.x, c.y + 1.5, c.z))
	NP.visit(player)
	wait_for(function() return #alive(pl) == 1 end, 10)
	local e = alive(pl)[1]
	if not check(e ~= nil, "widow she stands at her place") then return end
	wait(SETTLE)
	calm(false)
	fight({e}, player)
	local function phase() return e.temp.grug_nf and e.temp.grug_nf.phase end
	wait_for(function() return e.temp.grug_nf ~= nil end, 3)
	e.temp.grug_nf.rest = 0
	if not check(wait_for(function() return phase() == "warn" end, 15), "widow her warning") then
		done_with({e})
		return
	end
	wait(0.7)
	shot("widow_warn")
	check(wait_for(function() return phase() == "draw" end, 3), "widow her draw")
	local b0 = player:get_pos()
	wait_for(function() return phase() ~= "draw" end, 3)
	local a0 = player:get_pos()
	log("moved her draw %.2f nodes (%s)", hdist(b0, a0), tostring(e.temp.grug_nf.reason))
	check(hdist(b0, a0) >= 1, "widow her draw moves the real client")
	if not check(wait_for(function() return phase() == "echo" end, 4), "widow then her echo from a mask") then
		done_with({e})
		return
	end
	log("widow echo: the %s mask toward %s", tostring(e.temp.grug_nf.mask),
		e.temp.grug_nf.target and e.temp.grug_nf.target:get_player_name() or "?")
	wait(0.9)
	shot("widow_echo")
	local ok = wait_for(function() return phase() == "echo_draw" end, 3)
	local b1 = player:get_pos()
	wait_for(function() return phase() ~= "echo_draw" end, 3)
	local a1 = player:get_pos()
	log("moved her echo %.2f nodes (%s)", hdist(b1, a1), tostring(e.temp.grug_nf.reason))
	check(ok and hdist(b1, a1) >= 1, "widow her echo draws the real client from the mask")
	check(wait_for(function() return phase() == nil end, 4), "widow she folds and fights on")
	calm(true)
	done_with({e})
	away(player, pl)
end

-- The Plumb Collector: his rise and the weight's drop on the client, then his gust.
local function plumb_run(player)
	local pl = places_of("plumb")[1]
	if not check(pl ~= nil, "plumb a held Bone Bridge in the layout") then return end
	log("plumb place %s at %s", pl.id, core.pos_to_string(pl.pos))
	calm(true)
	emerge(pl.pos, 30)
	light(pl.pos, 8)
	local c = pl.cells[1]
	log("plumb the islet's rows of air at its middle: %d", grug_mobs.nether_headroom(c.x, c.y, c.z, C.PLUMB.rows))
	local stand = ring_cell(c, 4, 5.5)
	if not check(stand ~= nil, "plumb a cell 4 to 5.5 nodes from him") then return end
	go(player, stand, p(c.x, c.y + 2, c.z))
	NP.visit(player)
	wait_for(function() return #alive(pl) == 1 end, 10)
	local e = alive(pl)[1]
	if not check(e ~= nil, "plumb he stands on the islet") then return end
	wait(SETTLE)
	calm(false)
	fight({e}, player)
	wait_for(function() return e.temp.grug_kit ~= nil end, 3)
	local K = e.temp.grug_kit
	if K then K.due.plumb, K.due.gust, K.rest = 0, 1e9, 0 end
	if not check(wait_for(function() return grug_mobs.kit_running(e) == "plumb" end, 6), "plumb his weight") then
		done_with({e})
		return
	end
	local s = e.temp.pc
	log("plumb mark %s, stand %s, rows %d, lift %.2f", core.pos_to_string(s.mark),
		core.pos_to_string(s.spot.stand, 1), s.spot.rows or -1, s.spot.lift)
	topping = false
	local hp0 = player:get_hp()
	local h0 = hits[NAME] or 0
	wait(1.0)
	local q = e.object:get_pos()
	look_at(player, player:get_pos(), p(q.x, q.y + 1.5, q.z))
	wait(0.2)
	shot("plumb_mark")
	log("moved his rise %.2f nodes over his spot", q.y - (s.spot.stand.y - 0.5))
	check(q.y - (s.spot.stand.y - 0.5) >= s.spot.lift - 0.05, "plumb he rises over the shadow")
	wait_for(function() return s.phase == "haul" end, 3)
	wait(0.2)
	shot("plumb_drop")
	local n, hp1 = (hits[NAME] or 0) - h0, player:get_hp()
	topping = true
	log("moved weight: %d hit on the client in its shadow, health %d -> %d", n, hp0, hp1)
	check(n == 1 and hp1 < hp0, "plumb the weight strikes the real client in its shadow once")
	check(wait_for(function() return grug_mobs.kit_running(e) == nil end, 4), "plumb he hauls and lands")
	local q2 = e.object:get_pos()
	check(q2 and math.abs(q2.y - (s.spot.stand.y - 0.5)) < 0.6, "plumb down on his spot again")
	-- his gust: the client 3 nodes in front of him
	local ep = feet_cell(e.object:get_pos())
	local near_cell = ring_cell(ep, 2.5, 3.5)
	if near_cell then go(player, near_cell, p(ep.x, ep.y + 2, ep.z)) end
	wait(0.5)
	if K then K.due.gust, K.rest = 0, 0 end
	if not check(wait_for(function() return grug_mobs.kit_running(e) == "gust" end, 6), "plumb his gust") then
		done_with({e})
		return
	end
	wait(1.0)
	shot("plumb_gust")
	local b = player:get_pos()
	wait_for(function() return grug_mobs.kit_running(e) == nil end, 3)
	wait(1.2)
	local a = player:get_pos()
	log("moved his gust %.2f nodes", hdist(b, a))
	check(hdist(b, a) >= 1.5, "plumb his gust throws the real client")
	calm(true)
	done_with({e})
	away(player, pl)
end

-- A Worm Nest: the arrival, a sac's warning, its ripening into a worm at a vent.
local function sac_run(player)
	local sacs = places_of("sac")
	if not check(#sacs > 0, "sac a Worm Nest's sacs in the layout") then return end
	-- an ordinary nest first (a held one has the Cradleback too)
	local nest = sacs[1].nest
	local held = {}
	for _, pl in ipairs(places_of("boss")) do held[pl.site] = true end
	for _, pl in ipairs(sacs) do if not held[pl.site] then nest = pl.nest break end end
	local mine = {}
	for _, pl in ipairs(sacs) do if pl.nest == nest then mine[#mine + 1] = pl end end
	log("sac nest %s at %s, %d sacs, %d vents", nest.id, core.pos_to_string(nest.pos), #mine, #nest.vents)
	calm(true)
	emerge(nest.pos, 30)
	light(nest.pos, 12)
	-- (the probe shortens the clock: 10 s and two more a sac)
	for i, pl in ipairs(mine) do pl.ripen = 10 + 3 * i end
	local stand = ring_cell(mine[1].pos, 2.5, 4) or ring_cell(nest.pos, 3, 6) or nest.pos
	go(player, stand, p(mine[1].pos.x, mine[1].pos.y + 0.2, mine[1].pos.z))
	-- (a peaceful player: the nest's worms stay buried, the risen one too)
	local filled = 0
	wait_for(function()
		NP.visit(player)
		filled = 0
		for _, pl in ipairs(mine) do filled = filled + #alive(pl) end
		return filled == #mine
	end, 15)
	check(nest.arrival ~= nil, "sac his arrival starts the nest's clock")
	check(filled == #mine, ("sac its %d sacs filled"):format(filled))
	local r0 = NP.stats.risen or 0
	local first = alive(mine[1])[1]
	check(wait_for(function() return first and first._sac_state == "ripe" end, 20), "sac the first sac's warning")
	wait(1.5)
	shot("sac_ripe")
	check(wait_for(function() return (NP.stats.risen or 0) > r0 end, 10), "sac it ripens: a new worm at a vent")
	local risen
	for _, pl in ipairs(NP.places()) do if pl.risen and pl.site == nest.site then risen = pl end end
	if risen then
		log("sac the new worm at %s, buried %s, out %d", core.pos_to_string(risen.pos), tostring(risen.rim ~= nil),
			#alive(risen))
		look_at(player, player:get_pos(), p(risen.pos.x, risen.pos.y + 0.5, risen.pos.z))
	end
	wait(1.5)
	shot("sac_worm")
	away(player, mine[1])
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
	player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false,
		breathbar = false, minimap = false, minimap_radar = false})
	if not check(N.ready and NP.places() ~= nil, "the layout and the places are ready") then
		log("shutdown")
		core.request_shutdown("probe done", false, 0)
		return
	end
	local counts = {}
	for _, pl in ipairs(NP.places()) do counts[pl.kind] = (counts[pl.kind] or 0) + 1 end
	log("places %d: Cradlebacks %d, Wardens %d, Widow %d, Plumb %d, sacs %d", #NP.places(), counts.boss or 0,
		counts.wardens or 0, counts.widow or 0, counts.plumb or 0, counts.sac or 0)
	if part("wardens") then wardens_run(player) end
	if part("widow") then widow_run(player) end
	if part("plumb") then plumb_run(player) end
	if part("sac") then sac_run(player) end
	for name, c in pairs(cost) do
		log("cost %s %d steps, %.1f us a step", name, c.n, c.n > 0 and c.us / c.n or 0)
	end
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
