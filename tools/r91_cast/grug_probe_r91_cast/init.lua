-- Round 91 CAST probe (never shipped; staged by tools/r91_cast/capture.sh through
-- tools/luanti_headless.sh PROBE=, or copied into a test game's mods for the user).
--
-- /r91_cast latch | brute | voice (privilege `server`): puts the caller 9 nodes from the
-- first Latchstone, Bankbreaker or Stillvoice place of the layout, facing it. Bring
-- torches: the Nether is dark.
--
-- With r91cc_auto = true it takes one real client (NAME) through each family, logs
-- "SHOT <name>" when a view is ready and waits for <world>/r91cc_ack (the script takes
-- the screenshot), and logs engine checks as PASS / FAIL lines:
--   swing  (Fix round 1) a Latchstone woken by a real swing: the client clicks the stone
--          (a left click on its window, capture.sh click.py, "CLICK <name>")
--   latch  an ordinary statue gallery's Latchstone: its place holds the stone (no
--          creature), a torch held at 3 nodes lights its slit and nothing else does; a
--          pass (to its plinth, then on past it) wakes it, its warning on the plinth, its
--          landing behind the player as he looked; the player gone, it goes home and is
--          stone again
--   ward   (Fix round 1) a Bankbreaker's gust under Stone Ward, the player inside the
--          strip on open ground: how far the real client is thrown (2 nodes)
--   edge   (Fix round 1) a gust toward a lava pool, a liquid or a drop beside a
--          Bankbreaker (found on the walk data): it ends on safe ground before the edge
--          (his moves are forced there: his cycle set to the end of the blows before it)
--   voice  a Stillvoice: her warning and draw through the carrier, her drain (his health
--          and hers at the drain's start and end), then a draw ended by her death: the
--          player let go at once and set down without drift
--   cost   each family's step, measured over the run
-- The player is kept alive (health topped up twice a second, except through the drain
-- it measures) and never attacks.
local P = "[r91cc] "
local NAME = "grugcap"
local AUTO = core.settings:get_bool("r91cc_auto", false)
local SETTLE = tonumber(core.settings:get("r91cc_settle") or "") or 3
local ONLY = core.settings:get("r91cc_only") or ""
local function part(name)
	return ONLY == "" or ("," .. ONLY .. ","):find("," .. name .. ",", 1, true) ~= nil
end
local C = grug_mobs.nether_cast
local NP = grug_mobs.nether
local N = grug_mapgen.nether
local EMBER = "grug_mobs_nether_gargoyle_ember.png"
local SKIN = "grug_mobs_nether_gargoyle.png"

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

-- A walking cell dmin..dmax nodes from `pos` (feet row), within a row of it, three rows
-- clear, in sight of an eye 1.5 over pos (unless `blind`): the one nearest the middle of
-- the ring (and, with `avoid`, far from that spot).
local function ring_cell(pos, dmin, dmax, avoid, blind)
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
				if y and clear and clear >= 3 and math.abs(y - pos.y) <= 1 and (blind or
						core.line_of_sight(p(pos.x, pos.y + 1, pos.z), p(x, y + 1.2, z))) then
					local k = math.abs(d - mid)
					if avoid then
						local ax, az = x - avoid.x, z - avoid.z
						k = k - math.sqrt(ax * ax + az * az) / 10
					end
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

-- The pushes (Bankbreaker), recorded.
local pushes = {}
do
	local push = grug_core.push_player
	grug_core.push_player = function(player, from, speed, lift)
		local v = push(player, from, speed, lift)
		pushes[#pushes + 1] = {name = player:get_player_name(), speed = speed}
		log("moved push %.1f m/s: %s", speed, v and core.pos_to_string(v, 2) or "refused")
		return v
	end
end

-- Every hit a family deals with its own hit (nether_mobs.lua hit_still, through the kit
-- the families call): the player's health before and after, logged (a dodge or a soak
-- shows as nothing taken).
do
	local kit = grug_mobs.nether_kit
	local hit = kit.hit_still
	kit.hit_still = function(self, player, mult)
		local before = player:get_hp()
		local ok = hit(self, player, mult)
		log("moved hit %s x%s: %s, %d -> %d", self.name:sub(11), tostring(mult), tostring(ok), before,
			player:get_hp())
		return ok
	end
end

-- Each family's step, measured, and its phases logged.
local cost = {}
local drain_start, drain_seen
local last_phase = {}
for _, name in ipairs({"grug_mobs:nether_gargoyle", "grug_mobs:nether_demon", "grug_mobs:nether_succubus"}) do
	local def = core.registered_entities[name]
	local step = def.do_custom
	cost[name] = {n = 0, us = 0}
	def.do_custom = function(self, dtime, ...)
		local t = core.get_us_time()
		local r = step(self, dtime, ...)
		local c = cost[name]
		c.n, c.us = c.n + 1, c.us + (core.get_us_time() - t)
		local st = self.temp and self.temp.grug_nf
		local ph = tostring(st and st.phase)
		if last_phase[self] ~= ph then
			-- (her drain: his health and hers at its start and its end)
			if ph == "drain" and st.target then
				drain_start = {who = st.target, hp = st.target:get_hp(), her = self.health}
			elseif last_phase[self] == "drain" and drain_start and drain_start.who:get_pos() then
				drain_seen = {hp = drain_start.hp - drain_start.who:get_hp(), her = (self.health or 0) - drain_start.her}
				log("moved drain %d of his health, %d to her", drain_seen.hp, drain_seen.her)
			end
			last_phase[self] = ph
			local lc = self.temp and self.temp.grug_last_contact
			log("phase %s %s (reason %s, target %s, state %s, evading %s, contact %s s ago)",
				name:sub(11), ph, tostring(st and st.reason),
				tostring(self.attack and self.attack:is_player() and self.attack:get_player_name()),
				tostring(self.state), tostring(self.temp and self.temp.grug_evading ~= nil),
				lc and ("%.1f"):format(grug_core.mono_time() - lc) or "none")
		end
		return r
	end
end

-- ---- the automatic run ---------------------------------------------------------------

local thread
local topping = true
-- Set whenever the probe's player rides something (a carrier); the runs clear it.
local rode_since = false
-- The creature the probe's player keeps in contact with: every 3 s its leash's contact
-- clock is set as a player's hit sets it (grug_core combat.lua), so the ordinary leash's
-- 15 s contact rule does not end the fight while the probe's player never attacks (a
-- punch from Lua is no accepted swing and counts for nothing).
local contact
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
	local file = io.open(core.get_worldpath() .. "/r91cc_ack", "r")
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
-- Torches on the floor round a spot (every 4 nodes), never within a cloud's reach.
local function light(centre, reach)
	local cells = core.find_nodes_in_area_under_air(p(centre.x - reach, centre.y - 7, centre.z - reach),
		p(centre.x + reach, centre.y + 7, centre.z + reach), {"grug_nether:brimstone"})
	for _, c in ipairs(cells) do
		if c.x % 4 == 0 and c.z % 4 == 0 then
			core.set_node(p(c.x, c.y + 1, c.z), {name = "default:torch", param2 = 1})
		end
	end
end
local function go(player, stand, at)
	player:set_pos(p(stand.x, stand.y - 0.45, stand.z))
	if at then look_at(player, stand, at) end
end
local function first_live(pl)
	for _, o in ipairs(pl.live or {}) do
		local e = o:get_luaentity()
		if e and (e.health or 0) > 0 then return e end
	end
end
local function calm(on)
	local privs = core.get_player_privs(NAME)
	privs.peaceful_player = on or nil
	core.set_player_privs(NAME, privs)
end
local function hdist(a, b)
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end
local function phase_of(e)
	return e and e.temp and e.temp.grug_nf and e.temp.grug_nf.phase
end
-- Somewhere far from every creature to wait out a reset.
local function away(player, pl)
	local f = N.walk_at(pl.pos)
	local cell = f and ring_cell(pl.pos, 40, 46, nil, true)
	if cell then go(player, cell) else player:set_pos(p(pl.pos.x, pl.pos.y + 40, pl.pos.z)) end
end

local function latch_run(player)
	local pl = places_of("latch")[1]
	if not check(pl ~= nil, "latch a Latchstone's place in the layout") then return end
	log("latch place %s at %s", pl.id, core.pos_to_string(pl.pos))
	calm(true)
	emerge(pl.pos, 40)
	light(pl.pos, 14)
	local eye = p(pl.pos.x, pl.pos.y + 1, pl.pos.z)
	local far = ring_cell(pl.pos, 9, 11)
	local near = ring_cell(pl.pos, 2.5, 3.5)
	if not check(far and near, "latch standing cells round its perch") then return end
	go(player, far, eye)
	NP.visit(player)
	wait_for(function() return pl.stone and pl.stone:get_pos() end, 10)
	local stone = pl.stone and pl.stone:get_luaentity()
	check(stone ~= nil and not stone._cmi_is_mob and #pl.live == 0,
		"latch perched it is its stone: no creature, no name tag, no health bar")
	wait(SETTLE)
	go(player, near, eye)
	player:set_wielded_item(ItemStack("default:torch"))
	wait(2)
	local tex = pl.stone and pl.stone:get_properties().textures[1]
	check(tex == EMBER, "latch a torch held at 3 nodes lights its slit (" .. tostring(tex) .. ")")
	shot("latch_torch")
	player:set_wielded_item(ItemStack(""))
	wait(2)
	tex = pl.stone and pl.stone:get_properties().textures[1]
	check(tex == SKIN, "latch without a torch its slit is dark (" .. tostring(tex) .. ")")
	shot("latch_stone")
	check(#pl.live == 0, "latch a calm player beside it wakes nothing")
	-- the pass: to its plinth, then on past it
	calm(false)
	go(player, near, eye)
	wait(0.8)
	local beyond = ring_cell(pl.pos, 7.5, 9, near)
	go(player, beyond, eye)
	local woke = wait_for(function() return #pl.live > 0 end, 2)
	local e = first_live(pl)
	check(woke and phase_of(e) == "wake", "latch he walked on past it: it wakes, its warning")
	wait(0.7)
	shot("latch_wake")
	local at, look = player:get_pos(), player:get_look_horizontal()
	wait_for(function() return phase_of(e) == "land" or phase_of(e) == nil end, 3)
	local ep = e and e.object:get_pos()
	if ep then
		local b = C.behind(at, look)
		local dir = {x = -math.sin(look), z = math.cos(look)}
		local ahead = (ep.x - at.x) * dir.x + (ep.z - at.z) * dir.z
		log("moved latch landed %.2f nodes from the point behind him, %.2f along his look", hdist(ep, b), ahead)
		check(ahead < 0 and hdist(ep, at) <= 3.5, "latch it landed behind him")
		look_at(player, at, p(ep.x, ep.y + 0.8, ep.z))
	end
	wait(0.3)
	shot("latch_land")
	wait(2)
	-- the player gone: home and stone again
	away(player, pl)
	calm(true)
	local back = wait_for(function() return pl.stone and pl.stone:get_pos() and #pl.live == 0 end, 60)
	check(back, "latch without a target it goes home and is stone again")
	calm(false)
end

-- The Bankbreaker at his place, rooted (his moves are forced below: the probe asks for
-- them where it wants them), fighting the probe's player.
local function brute_at(player, pl)
	calm(true)
	emerge(pl.pos, 40)
	light(pl.pos, 14)
	local c = pl.cells[1]
	go(player, ring_cell(c, 5, 6, nil, true) or c, p(c.x, c.y + 2, c.z))
	NP.visit(player)
	wait_for(function() return first_live(pl) end, 10)
	local e = first_live(pl)
	if not check(e ~= nil, "brute he stands at his place") then return nil end
	wait(SETTLE)
	grug_mobs.root(e, 120)
	return e
end

-- His gust now, at the player standing on `stand`: his cycle set to the end of the blows
-- before it (C.BRUTE_PHASES index 5), so the gust's warning is entered toward him. The
-- player's position before and after, and the gust's facing.
local function forced_gust(player, e, stand)
	local q = e.object:get_pos()
	go(player, stand, p(q.x, q.y + 1.5, q.z))
	calm(false)
	e:do_attack(player, true)
	contact = e
	wait(0.3)
	e.temp.grug_nf = {i = 5, phase = "fight", left = 0.05, t = 0}
	if not wait_for(function() return phase_of(e) == "gust_warn" end, 3) then return nil end
	local st = e.temp.grug_nf
	if not wait_for(function() return phase_of(e) == "gust" end, 3) then return nil end
	local before = player:get_pos()
	wait_for(function() return phase_of(e) == "recover" end, 3)
	wait(1.2)
	return before, player:get_pos(), st
end

-- A height function over the walk data at `c`.
local function heights(c)
	local f = N.walk_at(c)
	return f and function(x, z) return (C.grid_feet(f, math.floor(x + 0.5), math.floor(z + 0.5))) end
end

-- Standing cells 2 to 3 nodes from a Bankbreaker's spawn cell `c` with the throw toward his
-- left (the facing from him to the cell) measured on the walk data: {cell, left, to, d}.
local function gust_cells(c)
	local height = heights(c)
	local out = {}
	if not height then return out end
	for dz = -3, 3 do
		for dx = -3, 3 do
			local d2 = dx * dx + dz * dz
			local y = height(c.x + dx, c.z + dz)
			if d2 >= 4 and d2 <= 9 and y and math.abs(y - c.y) <= 1 then
				local n = math.sqrt(d2)
				local left = {x = -dz / n, z = dx / n}
				local cell = p(c.x + dx, y, c.z + dz)
				local to, _, d = C.throw_end(height, cell, left, C.BANKBREAKER.gust_throw)
				out[#out + 1] = {cell = cell, left = left, to = to, d = d or 0}
			end
		end
	end
	return out
end

-- (Fix round 1) Stone Ward's gust inside the strip on open ground: half, 2 nodes.
local function ward_run(player)
	for _, pl in ipairs(places_of("brute")) do
		local c = pl.cells and pl.cells[1]
		local open
		for _, g in ipairs(c and gust_cells(c) or {}) do
			if g.d >= C.BANKBREAKER.gust_throw - 1e-9 then open = g break end
		end
		if open then
			log("brute ward place %s, the player at %s", pl.id, core.pos_to_string(open.cell))
			local e = brute_at(player, pl)
			if not e then return end
			check(grug_core.set_status(player, C.STONE_WARD, {duration = 120, kind = "buff",
				description = "Stone Ward (probe)"}) ~= nil, "brute Stone Ward set for the probe")
			local before, after, st = forced_gust(player, e, open.cell)
			if not check(before ~= nil, "brute his gust under Stone Ward") then return end
			local q = e.object:get_pos()
			local _, l0 = C.lane_frame(q, st.fx, st.fz, before)
			local _, l1 = C.lane_frame(q, st.fx, st.fz, after)
			log("moved gust under Stone Ward %.2f nodes to his left, %.2f in all", l0 - l1, hdist(before, after))
			check(l0 - l1 >= 1.5 and l0 - l1 <= 2.6, "brute under Stone Ward the gust throws about 2 nodes")
			grug_core.clear_status(player, C.STONE_WARD)
			contact = nil
			e.object:remove()
			away(player, pl)
			calm(true)
			return
		end
	end
	check(false, "brute an open place for the ward's gust")
end

-- (Fix round 1) A gust toward a lava pool or a drop: it ends on safe ground before the
-- edge. The edge is found on the walk data (the column that cut the throw); a column with
-- no walking cell is looked at in the world (lava, a liquid, a hole), a lower one is a
-- drop; the deepest drop or the first lava wins.
local function edge_run(player)
	local best, lava
	local tried = 0
	for _, pl in ipairs(places_of("brute")) do
		local c = pl.cells and pl.cells[1]
		local height = c and heights(c)
		for _, g in ipairs(c and gust_cells(c) or {}) do
			if g.to and g.d >= 1 and g.d <= 3 then
				local nx, nz = g.cell.x + g.left.x * (g.d + 1), g.cell.z + g.left.z * (g.d + 1)
				local ny = height(nx, nz)
				if ny and ny < g.to.y - 3 and (not best or ny - g.to.y < best.drop) then
					best = {pl = pl, g = g, drop = ny - g.to.y, at = p(nx, ny, nz)}
				elseif not ny and not lava and tried < 8 then
					tried = tried + 1
					emerge(p(nx, g.cell.y, nz), 8)
					for dy = 0, 2 do
						local name = core.get_node(p(math.floor(nx + 0.5), g.cell.y - dy, math.floor(nz + 0.5))).name
						if name:find("lava") or name:find("water") then
							lava = {pl = pl, g = g, node = name, at = p(nx, g.cell.y - dy, nz)}
						end
					end
				end
			end
		end
		if lava then break end
	end
	local pick = lava or best
	if not check(pick ~= nil, "brute an edge beside a Bankbreaker (lava, a liquid or a drop)") then return end
	log("edge %s at %s, the player at %s, the throw cut at %.1f of 4",
		lava and lava.node or ("a drop of " .. -pick.drop), core.pos_to_string(pick.at),
		core.pos_to_string(pick.g.cell), pick.g.d)
	local e = brute_at(player, pick.pl)
	if not e then return end
	local before, after = forced_gust(player, e, pick.g.cell)
	if not check(before ~= nil, "brute his gust at the edge") then return end
	shot("brute_edge")
	local fy = math.floor(after.y + 0.5)
	local height = heights(p(after.x, fy, after.z))
	local col = height and height(after.x, after.z)
	local node = core.get_node(p(math.floor(after.x + 0.5), fy, math.floor(after.z + 0.5))).name
	log("moved gust at the edge %.2f nodes, ending on column %s (feet row %d, start %d), in %s",
		hdist(before, after), tostring(col), fy, pick.g.cell.y, node)
	check(col ~= nil and math.abs(col - pick.g.cell.y) <= 1 and not node:find("lava") and not node:find("water")
		and math.abs(fy - pick.g.cell.y) <= 1, "brute the gust at the edge ends on safe ground")
	check(hdist(before, after) >= 0.5, "brute and it threw him")
	contact = nil
	e.object:remove()
	away(player, pick.pl)
	calm(true)
end

-- (Fix round 1) A Latchstone woken by a real swing: the client punches the stone (a left
-- click on its window, capture.sh click.py).
local function swing_run(player)
	local pl = places_of("latch")[2] or places_of("latch")[1]
	if not check(pl ~= nil, "swing a Latchstone's place") then return end
	calm(true)
	emerge(pl.pos, 30)
	light(pl.pos, 10)
	-- (in the Nether near it first: a place fills only for a player in the band)
	local near0 = ring_cell(pl.cells[1], 8, 10, nil, true)
	if near0 then go(player, near0, p(pl.pos.x, pl.pos.y + 1, pl.pos.z)) end
	NP.visit(player)
	wait_for(function() return pl.stone and pl.stone:get_pos() end, 10)
	local sp = pl.stone and pl.stone:get_pos()
	local stand = sp and ring_cell(pl.cells[1], 1.8, 2.4)
	if not check(stand ~= nil, "swing a cell two nodes from the stone") then return end
	go(player, stand, p(sp.x, sp.y + 1.0, sp.z))
	calm(false)
	player:set_wielded_item(ItemStack(""))
	wait(1.5)
	log("CLICK latch_swing")
	wait_for(function() return read_ack() == "latch_swing" end, 30)
	local woke = wait_for(function() return #pl.live > 0 end, 3)
	local e = first_live(pl)
	check(woke and e ~= nil, "swing a real swing on the stone wakes it")
	if e then
		log("moved swing: woken in phase %s, its health %d of %d", tostring(phase_of(e)), e.health or -1, e.hp_max or -1)
		shot("latch_swing")
	end
	calm(true)
	away(player, pl)
end

-- (Fix round 1) The Stillvoice: a draw that runs out ends in her drain (the phase logger
-- measures it); the next draw ends by her death: the player set down at once.
local function voice_run(player)
	local pl = places_of("voice")[1]
	if not check(pl ~= nil, "voice a Stillvoice's place in the layout") then return end
	log("voice place %s at %s", pl.id, core.pos_to_string(pl.pos))
	calm(true)
	emerge(pl.pos, 40)
	light(pl.pos, 14)
	local stand0 = ring_cell(pl.pos, 7, 8)
	if stand0 then go(player, stand0, p(pl.pos.x, pl.pos.y + 1.5, pl.pos.z)) end
	NP.visit(player)
	wait_for(function() return first_live(pl) end, 10)
	local e = first_live(pl)
	if not check(e ~= nil, "voice she stands at her place") then return end
	wait(SETTLE)
	calm(false)
	e:do_attack(player, true)
	contact = e
	e.health = math.max(1, (e.hp_max or e.health) - 500)
	-- the player keeps off (6 to 8 nodes, stepping back each second) until she reaches
	local function keep_off(phase, seconds)
		local kept = 0
		return wait_for(function()
			kept = kept + 1
			if phase_of(e) == phase then return true end
			if kept % 20 == 0 and phase_of(e) == nil then
				local q = e.object:get_pos()
				local c = q and ring_cell(p(math.floor(q.x + 0.5), math.floor(q.y + 0.5), math.floor(q.z + 0.5)), 6, 8)
				if c then go(player, c, p(q.x, q.y + 1.5, q.z)) end
			end
			return false
		end, seconds)
	end
	if not check(keep_off("warn", 20), "voice her warning") then contact = nil return end
	topping = false
	wait(0.8)
	shot("voice_warn")
	if not check(wait_for(function() return phase_of(e) == "draw" end, 3), "voice her draw") then return end
	check(player:get_attach() ~= nil, "voice the player rides her carrier")
	drain_seen = nil
	wait_for(function() return phase_of(e) == nil end, 6)
	check(drain_seen ~= nil and drain_seen.hp > 0 and drain_seen.her > 0,
		"voice her drain: his health to her (" .. (drain_seen and ("%d, %d"):format(drain_seen.hp, drain_seen.her) or "none") .. ")")
	topping = true
	-- the next draw, ended by her death
	if not check(keep_off("draw", 20), "voice her next draw") then contact = nil return end
	wait(0.3)
	local carrier = player:get_attach()
	check(carrier ~= nil, "voice he rides her carrier")
	e.health = 0
	if e.check_for_death then e:check_for_death({type = "punch", puncher = player}) end
	local t = 0
	wait_for(function()
		t = t + 0.05
		return player:get_attach() == nil
	end, 2)
	local at = player:get_pos()
	wait(1)
	local later = player:get_pos()
	log("moved her death: let go after about %.2f s, then %.2f nodes in a second", t, hdist(at, later))
	check(player:get_attach() == nil and t <= 0.3, "voice her death lets him go at once")
	check(hdist(at, later) < 0.5, "voice set down where he was, no drift")
	contact = nil
	away(player, pl)
	calm(true)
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
	log("places %d: latch %d brute %d voice %d pack %d lurk %d boss %d", #NP.places(),
		counts.latch or 0, counts.brute or 0, counts.voice or 0, counts.pack or 0, counts.lurk or 0,
		counts.boss or 0)
	if part("swing") then swing_run(player) end
	if part("latch") then latch_run(player) end
	if part("ward") then ward_run(player) end
	if part("edge") then edge_run(player) end
	if part("voice") then voice_run(player) end
	for name, c in pairs(cost) do
		log("cost %s %d steps, %.1f us a step", name, c.n, c.n > 0 and c.us / c.n or 0)
	end
	log("stats spawned %d deaths %d", NP.stats.spawned, NP.stats.deaths)
	log("shutdown")
	core.request_shutdown("probe done", false, 0)
end

local top = 0
local contact_t
core.register_globalstep(function(dtime)
	top = top + dtime
	if top >= 0.5 then
		top = 0
		local player = player_ref()
		if topping and player and player:get_hp() > 0 then
			player:set_hp(player:get_properties().hp_max)
		end
	end
	if not AUTO then return end
	local player = player_ref()
	if player and player:get_attach() then rode_since = true end
	if contact and player and top == 0 then
		contact_t = (contact_t or 0) + 1
		if contact_t >= 6 and contact.object:get_pos() then
			contact_t = 0
			contact.temp = contact.temp or {}
			contact.temp.grug_last_contact = grug_core.mono_time()
		end
	end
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

core.register_chatcommand("r91_cast", {
	params = "latch | brute | voice",
	description = "Round 91 CAST probe: go to a family's first place",
	privs = {server = true},
	func = function(name, param)
		local kind = ({latch = "latch", brute = "brute", voice = "voice"})[param]
		local player = core.get_player_by_name(name)
		local pl = kind and places_of(kind)[1]
		if not (player and pl) then return false, "No such place." end
		local cell = ring_cell(pl.pos, 8, 10) or pl.pos
		go(player, cell, p(pl.pos.x, pl.pos.y + 1.5, pl.pos.z))
		return true, ("%s at %s"):format(pl.id, core.pos_to_string(pl.pos))
	end,
})
