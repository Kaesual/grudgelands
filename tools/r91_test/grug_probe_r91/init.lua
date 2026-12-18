-- Round 91 test probe (never shipped; tools/r91_test/README.md). The user tests Rounds 90 and
-- 91 together in his own client: copy this folder into a test game's mods folder beside
-- Round 90's grug_probe_r90_mobs (they share no command and no global).
--
-- /r91 <what> [n] (privilege `server`) puts the caller at a safe standing cell a few nodes in
-- front of the n-th instance of <what> (default the first), facing it, and says in one chat
-- line (prefixed "[r91] ") where he is and what to look for. Everything is read from this world's Nether layout
-- (grug_mapgen.nether: placements.pois with their kinds, forms, spots and `boss`,
-- placements.bosses, altar) and the cast's places (grug_mobs.nether.places()); no creature's
-- entity name is assumed (the mini-bosses are built in parallel).
--   places      geysers, house (office, ledger, strongroom by form), cathedral, voices, bridge,
--               camp, nest, ember
--   families    latchstone, bankbreaker, stillvoice (the n-th nearest place holding one);
--               Round 90's worm and imp the same way (/r90_mobs has their detailed tests)
--   mini-bosses wardens, widow, plumb (the places they hold), cradleback (her ordinary sites,
--               then a nest she holds); a held place without its creature is said in chat
--   the boss    beach (the hall's return point), plateau (the crown), altar (the cell in front
--               of the altar); coins [n] (branded coins, default 40, in one stack, in hand
--               where it is free); pour a|b|c (the Pour's variant for the next attempt through
--               grug_mobs.yokehorn.set_pour); lockout (clears the caller's 24-hour reward
--               lockout, the game's own key); boons (the caller's boons and their time left)
--   other       glow (beside the nearest glowing floor node of a cavern), floor <1-8> (the
--               middle of the floor's first ordinary cavern), hall (the arrival hall), gate
--               (level 60 and one defeat of Isquarre, the gate's two conditions since the
--               round's GATE), rift (as Round 90's /r90_mobs), list (the counts per kind and floor)
--   fix round   (after the joint test, 2026-12-01) sac [young|swollen|ripe|hatch] (in front of
--               the nearest Worm Nest's sacs; with a state the nearest living sac starts it),
--               death <kind> (one creature of the Nether in front of the caller, dying 3 s later)
-- Every teleport refuses a dead caller, emerges the target's area and waits for it, releases a
-- dash, a carrier (grug_core.cancel_dash) and a mount (grug_mounts.dismount) only right before
-- the move, warns of the altar's fight's roster rule, and takes only a cell whose floor is solid and neither a
-- glowing node nor a hazard, with two rows of air (no liquid, no lava, no gas cloud) over it:
-- in the Nether a walking cell of the floor's walk grid. The move itself is grug_home.travel's
-- (the game's one travel path and its teleport callbacks), and an arrival in the Nether's band
-- finds the arrival hall's portal and waystone as an arrival through the gate does
-- (grug_nether_portal.ensure_hall_portal; /r91 hall writes them before its cell is picked).
-- Nothing is saved but what the game
-- saves itself (coins are items; the lockout is the game's key; the gate's defeat is
-- grug_achievements' own counter; the Pour's choice lives in
-- memory until the next attempt takes it).
--
-- With r91test_auto = true it drives one real client (NAME) through every command for
-- tools/r91_test/capture.sh: a "SHOT <name>" line after each teleport (the script takes the
-- picture and writes the name into <world>/r91test_ack) and one PASS or FAIL line a command.
local TAG = "[r91test] "
local NAME = "grugcap"
local AUTO = core.settings:get_bool("r91test_auto", false)
local SETTLE = tonumber(core.settings:get("r91test_settle") or "") or 3
local N = grug_mapgen.nether
local C = grug_mobs.nether_cast
local GLOW = "grug_nether:glowing_brimstone"
-- a statue's plinth: a full node nobody steps up onto (walk.lua Wk.PLINTH), no floor to put him on
local PLINTH = "grug_nether:plinth"
local COIN = "grug_mobs:branded_coin"
local floor, sqrt, abs, max = math.floor, math.sqrt, math.abs, math.max

local function log(fmt, ...)
	core.log("action", TAG .. (select("#", ...) > 0 and fmt:format(...) or fmt))
end
local function p(x, y, z) return {x = x, y = y, z = z} end
local function say(name, text) core.chat_send_player(name, "[r91] " .. text) end
local function at(pos) return ("%d,%d,%d"):format(floor(pos.x + 0.5), floor(pos.y + 0.5), floor(pos.z + 0.5)) end
local function unit(dx, dz)
	local d = sqrt(dx * dx + dz * dz)
	if d < 1e-6 then return nil end
	return {x = dx / d, z = dz / d}
end
local function floor_of(site_id)
	local s = N.site(site_id)
	return s and s.k or 0
end

-- ---- where a body may stand -----------------------------------------------------------

local function def_at(pos)
	local node = core.get_node_or_nil(pos)
	return node and core.registered_nodes[node.name], node
end
-- lava (the Nether's has no liquidtype), poison water, anything that hurts or drowns
local function harmful(def)
	return (def.damage_per_second or 0) > 0 or (def.liquidtype or "none") ~= "none" or
		(def.drowning or 0) > 0 or def.liquid_move_physics == true or ((def.groups or {}).lava or 0) > 0
end
local function passable(pos)
	local def = def_at(pos)
	return def ~= nil and not def.walkable and not harmful(def)
end
local function solid(pos)
	local def, node = def_at(pos)
	return def ~= nil and def.walkable ~= false and node.name ~= GLOW and node.name ~= PLINTH and not harmful(def)
end
-- inside a gas cloud's reach (the layout's clouds, a geyser's vents included)
local function in_cloud(c)
	for _, g in ipairs(N.placements and N.placements.gas or {}) do
		local dx, dy, dz = c.x - g.pos.x, c.y + 0.5 - g.pos.y, c.z - g.pos.z
		local r = (g.radius or 4) + 1.5
		if dx * dx + dy * dy + dz * dz <= r * r then return true end
	end
	return false
end
-- a feet cell: a solid floor that is no glowing node, two rows a body passes, no cloud
local function standable(c)
	return solid(p(c.x, c.y - 1, c.z)) and passable(c) and passable(p(c.x, c.y + 1, c.z)) and not in_cloud(c)
end
local function sees(a, b)
	if grug_mobs.nether_sees then return grug_mobs.nether_sees(a, b) end
	return core.line_of_sight(a, b)
end

-- The feet row of the Nether's walk grid in column (x, z) near y0 (two rows clear), or nil.
local function grid_y(x, y0, z)
	local f = N.walk_at(p(x, y0, z))
	if not f then return nil end
	local y, clear = C.grid_feet(f, x, z)
	if y and (clear or 0) >= 2 and abs(y - y0) <= 4 then return y end
	return nil
end
-- Outside the Nether's grids: the standable row in the column nearest y0.
local function scan_y(x, y0, z)
	for d = 0, 5 do
		for _, y in ipairs(d == 0 and {y0} or {y0 + d, y0 - d}) do
			if standable(p(x, y, z)) then return y end
		end
	end
	return nil
end

-- The columns round `target` from rmin to rmax nodes, those nearest `dist` first, and with a
-- `prefer` direction {x, z} those on its side first.
local function ring(target, dist, prefer, rmin, rmax)
	local out = {}
	rmin, rmax = rmin or 2, rmax or dist + 4
	local tx, tz = floor(target.x + 0.5), floor(target.z + 0.5)
	local R = math.ceil(rmax)
	for dx = -R, R do
		for dz = -R, R do
			local d = sqrt(dx * dx + dz * dz)
			if d >= rmin and d <= rmax then
				local score = abs(d - dist)
				if prefer and d > 0 then score = score + (1 - (dx * prefer.x + dz * prefer.z) / d) * 3 end
				out[#out + 1] = {x = tx + dx, z = tz + dz, score = score}
			end
		end
	end
	table.sort(out, function(a, b)
		if a.score ~= b.score then return a.score < b.score end
		if a.x ~= b.x then return a.x < b.x end
		return a.z < b.z
	end)
	return out
end

-- The first candidate a body may stand on from which `look` is in sight (else the first one
-- it may stand on at all). A candidate with `y` is taken as given; one without takes the
-- walk grid's row in the Nether, the world's elsewhere, near y0.
local function pick(cands, y0, look)
	local nether = N.walk_at(p(floor(cands.at.x + 0.5), y0, floor(cands.at.z + 0.5))) ~= nil
	local fallback
	for i, c in ipairs(cands) do
		if i > 400 then break end
		local y = c.y
		if not y then
			if nether then y = grid_y(c.x, y0, c.z) else y = scan_y(c.x, y0, c.z) end
		end
		local cell = y and p(c.x, y, c.z)
		if cell and standable(cell) then
			if not look or sees(p(cell.x, cell.y + 1.5, cell.z), look) then return cell end
			fallback = fallback or cell
		end
	end
	return fallback
end

local function look_at(player, from, to)
	local dx, dy, dz = to.x - from.x, to.y - (from.y + 1.5), to.z - from.z
	player:set_look_horizontal(math.atan2(-dx, dz))
	player:set_look_vertical(-math.atan2(dy, sqrt(dx * dx + dz * dz)))
end

-- Right before the set_pos (never earlier: a carried player let go before the emerge wait
-- would fall where he is carried): a dash and a carrier end (the cast's and Yokehorn's
-- carries: grug_core.cancel_dash lets go of one, nether_families.lua), a mount the game's way
-- (as grug_home travel.lua: a raw detach makes the mount's next step put him back on its
-- position, grug_mounts entity.lua), anything else ridden is left.
local function release(player)
	if grug_core.cancel_dash then grug_core.cancel_dash(player) end
	local mounts = rawget(_G, "grug_mounts")
	if mounts and mounts.is_mounted(player) then mounts.dismount(player, nil, true) end
	if player:get_attach() then player:set_detach() end
end

-- The altar's fight, said before the move (its rule, nether_altar.lua: a roster player
-- found outside the arena leaves the roster within a second, alone that is a wipe and the
-- coins are spent; an outsider found inside is moved to the beach).
local function arena_note(name, stand)
	local A = grug_mobs.nether_altar
	local st = A and A.state and A.state() or "idle"
	if st == "idle" or not A.inside then return "" end
	local inside = A.inside(p(stand.x, stand.y - 0.5, stand.z))
	local on = (A.roster() or {})[name] == "in"
	if st == "fight" then
		if on and not inside then
			return " You are on the altar's roster: leaving the arena takes you off it (alone, that is a wipe " ..
				"and the coins are spent)."
		elseif not on and inside then
			return " A fight runs and you are not on its roster: the altar moves you to the beach."
		end
	elseif st == "summoning" and inside then
		return " The altar is summoning: whoever stands on the plateau when the path closes joins its roster."
	end
	return ""
end

-- ---- the teleport ---------------------------------------------------------------------

-- The automatic run's record of the last teleport (seq of the command that asked it).
local seq, last = 0, {}
local pending = {}   -- name -> the newest request's token: an older one's callback does nothing

-- The Nether's arrival hall as an arrival through the gate leaves it (finding 7 of the joint
-- test, 2026-12-01): grug_nether_portal writes the hall's portal and its waystone at runtime,
-- only on the game's own arrival paths (a trip down, a respawn or a waystone trip through
-- grug_home's teleport, a join in the band). `now` (the hall's own area is loaded: /r91
-- hall, before its cell is picked) writes them at once; otherwise the game's ensure emerges
-- the hall's area and writes them, once a session.
local function hall_portal(now)
	local portal = rawget(_G, "grug_nether_portal")
	if not portal then return false end
	if now and portal.hall_portal_now and portal.hall_portal_now() then return true end
	if portal.ensure_hall_portal then portal.ensure_hall_portal() end
	return false
end
local function in_band(pos)
	return grug_core.nether and grug_core.nether.place_at(pos) ~= nil
end

local refuse
-- The move goes through grug_home.travel, the game's one travel path (its emerge, then its
-- teleport: a dash and a mount ended, the combat identity renewed, and every
-- register_on_teleport callback: the hall's portal, the altar's roster, the faction tag, an
-- Expedition's inside set), never a raw set_pos. `after(player)` runs once he stands there.
local function arrive(name, stand, look, line, target, after)
	local player = core.get_player_by_name(name)
	if not player then return end
	if player:get_hp() <= 0 then
		return refuse(name, "You died while the area loaded; you were not moved.")
	end
	line = line .. arena_note(name, stand)
	local function gone(why)
		return function(q) refuse(q:get_player_name(), why) end
	end
	local started = grug_home.travel(player, {
		pos = p(stand.x, stand.y, stand.z),
		unavailable = "The area could not be prepared; you were not moved.",
		check = function(q)
			if q:get_hp() > 0 then return true end
			refuse(name, "You died while the area loaded; you were not moved.")
			return false
		end,
		arrival = function(q)
			say(name, line)
			-- (what he rode at the move, for the automatic run's check)
			local ride = q:get_attach()
			local mounts = rawget(_G, "grug_mounts")
			local was = {ride = ride and ride:get_luaentity() and ride:get_luaentity().name,
				mounted = mounts ~= nil and mounts.is_mounted(q)}
			release(q)
			look_at(q, stand, look)
			last = {seq = seq, ok = true, stand = stand, look = look, target = target or look, was = was}
			log("%s at %s facing %s: %s", name, at(stand), at(look), line)
			if in_band(stand) then hall_portal(false) end
			if after then core.after(0, function()
				local here = core.get_player_by_name(name)
				if here then after(here) end
			end) end
			return p(stand.x, stand.y - 0.45, stand.z)
		end,
		fallback = gone("The area could not be prepared; you were not moved."),
	})
	if not started then refuse(name, "Another trip is being prepared; you were not moved.") end
end
refuse = function(name, line)
	say(name, line)
	last = {seq = seq, ok = false, why = line}
	log("%s: %s", name, line)
end

-- spec: target (the thing, a node position), look (the point to face), cands() (built once the
-- area is emerged; .at its centre), r and dy (the emerged area's half-width and half-height),
-- what (for a miss),
-- line(stand) the chat line.
local function go(name, spec)
	local player = core.get_player_by_name(name)
	if not player then return false, "No player." end
	if player:get_hp() <= 0 then return false, "You are dead: respawn first; you were not moved." end
	local token = {}
	pending[name] = token
	local t, r, dy = spec.target, spec.r or 14, spec.dy or 8
	core.emerge_area(p(t.x - r, t.y - dy, t.z - r), p(t.x + r, t.y + dy, t.z + r), function(_, _, remaining)
		if remaining > 0 or pending[name] ~= token then return end
		pending[name] = nil
		-- (on the server step, out of the emerge callback: `before` may write nodes)
		core.after(0, function()
			if not core.get_player_by_name(name) then return end
			if spec.before then spec.before() end
			local cands = spec.cands()
			cands.at = cands.at or t
			local stand = pick(cands, t.y, spec.look)
			if not stand then
				return refuse(name, ("No safe standing cell near %s at %s; you were not moved."):format(spec.what,
					at(t)))
			end
			arrive(name, stand, spec.look, spec.line(stand), t, spec.after)
		end)
	end)
	return true
end

-- ---- the layout's lists -----------------------------------------------------------------

local KIND = {
	geysers = {"geysers"}, house = {"counting_house"}, office = {"counting_house", "office"},
	ledger = {"counting_house", "ledger_hall"}, strongroom = {"counting_house", "strongroom"},
	cathedral = {"cathedral"}, voices = {"voices"}, bridge = {"bone_bridge"}, camp = {"camp"},
	nest = {"nest"}, ember = {"waystone"},
}
local KEY_SPOT = {geysers = "bloom", counting_house = "box", cathedral = "lectern", voices = "stone",
	camp = "stash", waystone = "stone"}
local POI_LINE = {
	geysers = "Sulphur Geysers: the vents burst in turn on a clock, motes rise over a vent 1.5 s " ..
		"before; stay in a refuge. The bloom ahead gives Sulphur-cured (right-click).",
	counting_house = "Counting House: the strongbox ahead gives 3 branded coins once and calls an " ..
		"audit of Wicklings; desks with coin heaps, the counter.",
	cathedral = "Gargoyle Cathedral: statues on plinths, some are living Latchstones (a torch within " ..
		"4 nodes makes a living one's slit glow). The lectern gives Stone Ward.",
	voices = "Hall of Voices: Stillvoices behind the buttresses draw you in; with them dead the " ..
		"speaking stone gives Voice Ward, before that it stays silent.",
	bone_bridge = "Bone Bridge: a railed bone deck over the chasm to an islet and its guards; no gust " ..
		"or throw may carry you off the deck.",
	camp = "Fallen Camp: crates, bedrolls, a cold fire, a spilled cookpot, a torn shelter fly, a " ..
		"banner; the supply pack gives torches, " ..
		"a potion and a coin once, with a journal line.",
	nest = "Worm Nest: worms buried at vents in the plain floor (only a few torn tips show), the pack " ..
		"in the largest part; brood sacs on the plain floor ripen while you are near and hatch worms at " ..
		"free vents.",
	waystone = "Ember Waystone: stepping up to it discovers it; right-click it for the arrival hall's " ..
		"stone and the other Ember Waystones.",
}
local POI_NAME = {geysers = "Sulphur Geysers", counting_house = "Counting House", cathedral = "Gargoyle Cathedral",
	voices = "Hall of Voices", bone_bridge = "Bone Bridge", camp = "Fallen Camp", nest = "Worm Nest",
	waystone = "Ember Waystone"}

-- The mini-bosses: the places a family holds (`pois[i].boss`, `spots.boss`); the Cradleback's
-- ordinary sites (`placements.bosses`) first, then a nest she holds.
local MINI = {
	wardens = {boss = "lintel_wardens", name = "Lintel Wardens", line = "a pair; look for the " ..
		"damaging seam between them and what happens when one dies."},
	widow = {boss = "widow_of_echoes", name = "Widow of Echoes", line = "her draw comes from a second " ..
		"sight line; breaking that line should stop it."},
	plumb = {boss = "plumb_collector", name = "Plumb Collector", line = "he fights on the islet; his " ..
		"weight falls on a marked cell, and nothing may knock you off the railed deck."},
	cradleback = {boss = "cradleback", name = "Cradleback", line = "her clutch lights two grooves " ..
		"with a warning line naming you, then the eggs sweep them and crack into poison."},
}
local function pois_of(kind, form)
	local out = {}
	for _, po in ipairs(N.placements.pois or {}) do
		if po.kind == kind and (not form or po.form == form) then out[#out + 1] = po end
	end
	return out
end

local function poi_spec(po, n, total)
	local s = N.site(po.site)
	local head = ("%s (%s, %d of %d, floor %d, %s)"):format(POI_NAME[po.kind] or po.kind, po.form, n, total,
		po.floor or (s and s.k) or 0, po.id)
	local spec = {what = POI_NAME[po.kind] or po.kind}
	local back = po.axis and {x = -po.axis.x, z = -po.axis.z} or nil
	if po.kind == "bone_bridge" then
		local il = po.spots.islet
		local d = po.spots.deck and po.spots.deck[1]
		local prefer = d and unit(d.to.x - il.x, d.to.z - il.z) or back
		spec.target, spec.look = p(il.x, il.y, il.z), p(il.x, il.y + 1, il.z)
		spec.cands = function() return ring(il, (il.r or 3) + 3, prefer, (il.r or 3) + 1) end
	elseif po.kind == "nest" then
		spec.target, spec.look = p(po.pos.x, po.pos.y, po.pos.z), p(po.pos.x, po.pos.y + 0.5, po.pos.z)
		spec.cands = function() return ring(po.pos, 5, back, 3) end
	else
		local sp = po.spots[KEY_SPOT[po.kind]] or po.pos
		local prefer = sp.front and unit(sp.front.x - sp.x, sp.front.z - sp.z) or back
		spec.target, spec.look = p(sp.x, sp.y, sp.z), p(sp.x, sp.y + 0.5, sp.z)
		spec.cands = function()
			local list = ring(sp, 4, prefer, 2)
			if po.kind == "geysers" then
				-- a refuge first (the walking cells clear of every cloud and its reach)
				local refuges = {}
				for _, q in ipairs(po.spots.refuges or {}) do
					local d = sqrt((q.x - sp.x) ^ 2 + (q.z - sp.z) ^ 2)
					if d >= 2 and d <= 9 then refuges[#refuges + 1] = {x = q.x, y = q.y, z = q.z, d = d} end
				end
				table.sort(refuges, function(a, b) return abs(a.d - 4) < abs(b.d - 4) end)
				for i = #refuges, 1, -1 do table.insert(list, 1, refuges[i]) end
			end
			return list
		end
	end
	local held = ""
	if po.boss then
		for key, m in pairs(MINI) do
			if m.boss == po.boss then
				held = (" The %s holds this place (/r91 %s)."):format(
					m.name, key)
			end
		end
	end
	spec.line = function(stand)
		return ("%s at %s. %s%s"):format(head, at(stand), POI_LINE[po.kind] or "", held)
	end
	return spec
end

-- The cast's places of a kind, the nearest to pos first.
local function places_near(kind, pos)
	local out = {}
	for _, pl in ipairs(grug_mobs.nether.places() or {}) do
		if pl.kind == kind then
			local d = (pl.pos.x - pos.x) ^ 2 + (pl.pos.y - pos.y) ^ 2 + (pl.pos.z - pos.z) ^ 2
			out[#out + 1] = {pl = pl, d = d}
		end
	end
	table.sort(out, function(a, b) return a.d < b.d end)
	for i, e in ipairs(out) do out[i] = e.pl end
	return out
end
local function first_live(pl)
	for _, o in ipairs(pl.live or {}) do
		local e = o:get_pos() and o:get_luaentity()
		if e and (e.health or 0) > 0 then return o end
	end
end

local FAMILY = {
	latchstone = {kind = "latch", name = "Latchstone", dist = 6, line = "it sits as stone among the " ..
		"statues; a torch within 4 nodes shows a faint ember in its slit. Walk past it to wake it: " ..
		"\"!!\", then it leaps behind you and its nape is open on landing."},
	bankbreaker = {kind = "brute", name = "Bankbreaker", dist = 8, line = "before his charge and his " ..
		"gust the lane or strip is marked on the floor with \"!!\"; a throw stops short of lava, " ..
		"water, holes and edges."},
	stillvoice = {kind = "voice", name = "Stillvoice", dist = 8, line = "keep 3 to 12 nodes off: her palm " ..
		"pales, \"!!\" and a line names you, then she draws you to her; breaking her sight or a " ..
		"companion's hit stops it."},
	worm = {kind = "lurk", name = "Suturemaw field (Round 90)", dist = 10, line = "buried worms, their " ..
		"rims only, break out together when you come in sight (/r90_mobs worm for the detailed test)."},
	imp = {kind = "pack", name = "Wickling pack (Round 90)", dist = 9, line = "a pack that chases " ..
		"together; in a cloud one lights its fuse (/r90_mobs imp|gas)."},
}

local function family_spec(fam, pl, n, total)
	local live = first_live(pl)
	local lp = live and live:get_pos()
	local look = lp and p(lp.x, lp.y + 1, lp.z) or p(pl.pos.x, pl.pos.y + 1, pl.pos.z)
	local prefer = pl.yaw and {x = -math.sin(pl.yaw), z = math.cos(pl.yaw)} or nil
	return {
		what = fam.name, target = p(pl.pos.x, pl.pos.y, pl.pos.z), look = look,
		cands = function() return ring(pl.pos, fam.dist, prefer, 3) end,
		line = function(stand)
			return ("%s (%d of %d nearest, floor %d, %s) at %s: %s"):format(fam.name, n, total,
				floor_of(pl.site), pl.id, at(stand), fam.line)
		end,
	}
end

local ORDINARY = {pack = true, lurk = true, latch = true, brute = true, voice = true, audit = true}

local function minis_of(key)
	local m = MINI[key]
	local out = {}
	if key == "cradleback" then
		for _, b in ipairs(N.placements.bosses or {}) do out[#out + 1] = {site = b} end
	end
	for _, po in ipairs(N.placements.pois or {}) do
		if po.boss == m.boss and po.spots and po.spots.boss then out[#out + 1] = {held = po} end
	end
	return out
end

-- Whether a mini-boss creature stands for this entry: a place of the cast at its site that is
-- no ordinary family's (the mini-boss lane's), or a living elite or boss in its room now.
local function mini_present(e, centre, r)
	local site = e.held and e.held.site or e.site.site
	for _, pl in ipairs(grug_mobs.nether.places() or {}) do
		if pl.site == site and not ORDINARY[pl.kind] then
			if e.site and pl.id ~= "brood:" .. tostring(e.site.id) then
				-- another mini-boss site of the same cavern: not this one
			elseif first_live(pl) then
				return true, pl
			elseif (pl.dead or 0) > 0 or (grug_mobs.nether.due and grug_mobs.nether.due(pl.id)) then
				return "dead", pl
			else
				-- (the cast fills a place once a second for a player near it)
				return "filling", pl
			end
		end
	end
	for _, o in ipairs(core.get_objects_inside_radius(centre, r)) do
		local ent = o:get_luaentity()
		if ent and (ent._grug_tier == "elite" or ent._grug_tier == "boss") and (ent.health or 0) > 0 then
			return true
		end
	end
	return false
end

local function mini_spec(key, e, n, total)
	local m = MINI[key]
	local spec = {what = m.name}
	local where, room
	if e.held then
		local sb = e.held.spots.boss
		local prefer = sb.facing and unit(sb.facing.x, sb.facing.z) or nil
		local dist = (sb.size or 9) / 2 + 2.5
		spec.target, spec.look = p(sb.x, sb.y, sb.z), p(sb.x, sb.y + 1, sb.z)
		spec.cands = function() return ring(sb, dist, prefer, dist - 1.5) end
		where = ("holding the %s %s, floor %d"):format(POI_NAME[e.held.kind] or e.held.kind, e.held.id,
			e.held.floor or floor_of(e.held.site))
		room = (sb.size or 9) / 2 + 2
	else
		local b = e.site
		local prefer
		for _, pl in ipairs(grug_mobs.nether.places() or {}) do
			if pl.id == "brood:" .. tostring(b.id) and pl.grooves then prefer = unit(pl.grooves.fx, pl.grooves.fz) end
		end
		spec.target, spec.look = p(b.pos.x, b.pos.y, b.pos.z), p(b.pos.x, b.pos.y + 1.2, b.pos.z)
		spec.cands = function() return ring(b.pos, 6, prefer, 4) end
		where = ("her mini-boss site %s, floor %d"):format(tostring(b.id), floor_of(b.site))
		room = 6
	end
	spec.line = function(stand)
		local present = mini_present(e, spec.target, room)
		local note = ""
		if present == "dead" then
			note = " It is dead now and waits for its respawn."
		elseif present == "filling" then
			note = " It appears within a second or two."
		elseif not present then
			note = " No creature stands here yet: this build has no mini-boss for this place (or it has not filled yet)."
		end
		return ("%s (%d of %d, %s) at %s: %s%s"):format(m.name, n, total, where, at(stand), m.line, note)
	end
	return spec
end

-- ---- the boss's hall ------------------------------------------------------------------

local function boss_spec(what)
	local A = N.altar
	if not A then return nil end
	if what == "beach" then
		local b = A.beach
		return {what = "the beach", target = p(b.x, b.y, b.z), r = 16,
			look = p(b.x + A.axis.x * 20, b.y + 2, b.z + A.axis.z * 20),
			cands = function()
				local list = ring(b, 0, nil, 0, 3)
				table.insert(list, 1, {x = b.x, y = b.y, z = b.z})
				return list
			end,
			line = function(stand)
				return ("The altar's beach (its return point) at %s: the lava path ahead leads to the " ..
					"plateau; a joiner during a fight lands here."):format(at(stand))
			end}
	elseif what == "plateau" then
		local c = A.centre
		local crown = (A.y or c.y) + 2
		return {what = "the plateau's crown", target = p(c.x, crown, c.z), r = 24,
			look = p(A.node.x, A.node.y + 0.5, A.node.z),
			cands = function()
				local list = {}
				for _, q in ipairs(A.plateau or {}) do
					if q.y == crown then
						list[#list + 1] = {x = q.x, y = q.y, z = q.z, d = (q.x - c.x) ^ 2 + (q.z - c.z) ^ 2}
					end
				end
				table.sort(list, function(a, b) return a.d < b.d end)
				return list
			end,
			line = function(stand)
				return ("The plateau's crown at %s, facing the Tithe Altar on the rim. Its " .. #(A.glow or {}) .. " glowing " ..
					"floor nodes hurt if you stand on them; how dark is the crown?"):format(at(stand))
			end}
	elseif what == "altar" then
		local a, f = A.node, A.facing
		return {what = "the altar", target = p(a.x, a.y, a.z), r = 16,
			look = p(a.x, a.y + 0.3, a.z),
			cands = function()
				local list = {{x = a.x + f.x, y = a.y, z = a.z + f.z}, {x = a.x + 2 * f.x, y = a.y, z = a.z + 2 * f.z}}
				local rest = {}
				for _, q in ipairs(A.plateau or {}) do
					rest[#rest + 1] = {x = q.x, y = q.y, z = q.z, d = (q.x - a.x) ^ 2 + (q.z - a.z) ^ 2}
				end
				table.sort(rest, function(u, v) return u.d < v.d end)
				for _, q in ipairs(rest) do list[#list + 1] = q end
				return list
			end,
			line = function(stand)
				return ("In front of the Tithe Altar at %s: right-click it with %d branded coins in one " ..
					"stack (/r91 coins) to summon Yokehorn; the path burns 6 s later."):format(at(stand),
					grug_mobs.nether_altar and grug_mobs.nether_altar.PRICE or 40)
			end}
	end
end

-- ---- the rest ---------------------------------------------------------------------------

local function ordinary_site(k)
	local taken = {}
	for _, po in ipairs(N.placements.pois or {}) do taken[po.site] = true end
	for _, b in ipairs(N.placements.bosses or {}) do taken[b.site] = true end
	local types = {plain = true, worm_field = true, sulphur_grotto = true, statue_gallery = true, chasm = true}
	for _, s in ipairs(N.layout.sites or {}) do
		if s.k == k and types[s.type] and s.kind ~= "hall" and not taken[s.id] and not s.place and not s.boss and
				not s.altar and not s.channel and not s.drop then
			return s
		end
	end
end

local function floor_spec(k)
	local s = ordinary_site(k)
	if not s then return nil end
	return {what = "the cavern's middle", target = p(floor(s.x + 0.5), s.y, floor(s.z + 0.5)),
		r = math.ceil((s.reach or 12) + 2),
		look = p(s.x + (s.reach or 10), s.y + 1, s.z),
		cands = function() return ring(s, 0, nil, 0, 4) end,
		line = function(stand)
			return ("Floor %d, cavern %d (a %s) at %s: its middle; an ordinary cavern of this floor and " ..
				"its creatures."):format(k, s.id, s.type:gsub("_", " "), at(stand))
		end}
end

local function hall_spec()
	local h = N.hall
	if not h then return nil end
	local w = h.waystone or h.centre
	return {what = "the arrival hall", target = p(h.arrival.x, h.arrival.y, h.arrival.z), r = 16,
		look = p(w.x, w.y + 0.5, w.z),
		-- (its area is emerged: the gate and the stone are written before the cell is picked)
		before = function() hall_portal(true) end,
		cands = function()
			local list = ring(h.arrival, 0, nil, 0, 3)
			table.insert(list, 1, {x = h.arrival.x, y = h.arrival.y, z = h.arrival.z})
			return list
		end,
		line = function(stand)
			return ("The arrival hall at %s, the gate's arrival cell: the Portal to the Rift behind or " ..
				"beside you, the hall's waystone ahead (standing near it discovers it); no creature " ..
				"acts here."):format(at(stand))
		end}
end

-- The nearest glowing floor node (two rows of air over it) of a cavern: the sites nearest the
-- caller, one after another, each emerged and searched; then a cell beside it.
local function glow_go(name, player)
	local pos = player:get_pos()
	local sites = {}
	for _, s in ipairs(N.layout.sites or {}) do
		if s.kind ~= "hall" then
			sites[#sites + 1] = {s = s, d = (s.x - pos.x) ^ 2 + ((s.y - pos.y) * 2) ^ 2 + (s.z - pos.z) ^ 2}
		end
	end
	table.sort(sites, function(a, b) return a.d < b.d end)
	if player:get_hp() <= 0 then return false, "You are dead: respawn first; you were not moved." end
	local token = {}
	pending[name] = token
	local function try(i)
		if pending[name] ~= token then return end
		local e = sites[i]
		if not e or i > 8 then
			pending[name] = nil
			return refuse(name, "No glowing floor node in the eight caverns nearest you; you were not moved.")
		end
		local s = e.s
		local r = (s.reach or 12) + 3
		local b0 = p(floor(s.x - r), s.y - 8, floor(s.z - r))
		local b1 = p(floor(s.x + r), s.y + 8, floor(s.z + r))
		core.emerge_area(b0, b1, function(_, _, remaining)
			if remaining > 0 or pending[name] ~= token then return end
			local here = core.get_player_by_name(name)
			if not here then return end
			local found = {}
			for _, q in ipairs(core.find_nodes_in_area(b0, b1, {GLOW})) do
				if passable(p(q.x, q.y + 1, q.z)) and passable(p(q.x, q.y + 2, q.z)) then
					found[#found + 1] = {x = q.x, y = q.y, z = q.z, d = vector.distance(q, pos)}
				end
			end
			table.sort(found, function(a, b) return a.d < b.d end)
			for j = 1, math.min(#found, 12) do
				local q = found[j]
				local feet = p(q.x, q.y + 1, q.z)
				local cands = ring(feet, 1.5, nil, 1, 2.9)
				cands.at = feet
				local look = p(q.x, q.y + 0.5, q.z)
				local stand = pick(cands, feet.y, look)
				if stand then
					pending[name] = nil
					return arrive(name, stand, look, ("Beside a glowing floor node at %s (cavern %d, a %s, " ..
						"floor %d), you at %s: stepping on it costs 5 %% of your health a second; " ..
						"creatures take nothing."):format(at(q), s.id, (s.type or "?"):gsub("_", " "), s.k or 0,
						at(stand)), q)
				end
			end
			try(i + 1)
		end)
	end
	try(1)
	return true
end

-- The gate's two conditions for the caller (the round's GATE, the user's ruling of 2026-12-02):
-- grug_xp's level 60 and one defeat of Isquarre, credited as the boss ledger credits his kill
-- (grug_achievements' counter, which also earns its achievement "The Last Claim Denied", as a
-- real kill does); no quest is touched.
local function open_gate(player)
	if grug_xp.get_level(player) < 60 then grug_xp.set_xp(player, grug_xp.xp_for_level(60)) end
	local rules = grug_nether_portal.rules
	local function defeats()
		return grug_achievements.rules.count(player:get_meta(), rules.DEFEATS)
	end
	if defeats() < 1 then grug_achievements.add(player, rules.DEFEATS, 1) end
	if defeats() < 1 or grug_xp.get_level(player) < 60 then
		return false, "The gate could not be opened."
	end
	return true, ("Level %d, Isquarre defeated %d time(s): the portal at the rift lets you pass."):format(
		grug_xp.get_level(player), defeats())
end

-- The rift (Round 90's /r90_mobs rift): the ground 12 nodes off its anchor, facing it.
local function rift_spec()
	local site = grug_mobs.rift_site and grug_mobs.rift_site()
	if not site then return nil end
	local a = site.anchor
	local t = p(a.x + 12, a.y, a.z + 12)
	return {what = "the rift", target = t, r = 12, dy = 32, look = p(a.x, a.y + 1, a.z),
		cands = function()
			local list = {}
			for _, c in ipairs(ring(t, 0, nil, 0, 4)) do
				for y = a.y + 20, a.y - 30, -1 do
					if standable(p(c.x, y, c.z)) then
						list[#list + 1] = {x = c.x, y = y, z = c.z}
						break
					end
				end
				if #list >= 6 then break end
			end
			return list
		end,
		line = function(stand)
			return ("At the rift at %s, facing Isquarre's spot, where the portal stands after the " ..
				"rift's next pass."):format(at(stand))
		end}
end

-- Branded coins in one stack: into the hand when it is free or already holds coins with room,
-- else into a free slot of the main inventory.
local function give_coins(player, n)
	local def = core.registered_items[COIN]
	if not def then return false, "No branded coin item in this game." end
	local most = ItemStack(COIN):get_stack_max()
	if n < 1 or n > most then return false, ("Give 1 to %d coins (one stack)."):format(most) end
	local hand = player:get_wielded_item()
	if hand:is_empty() then
		player:set_wielded_item(ItemStack(COIN .. " " .. n))
		return true, ("%d branded coins in your hand (one stack). Right-click the Tithe Altar with them."):format(n)
	end
	if hand:get_name() == COIN and hand:get_count() + n <= most then
		hand:set_count(hand:get_count() + n)
		player:set_wielded_item(hand)
		return true, ("%d branded coins added to the stack in your hand (now %d)."):format(n, hand:get_count())
	end
	local inv = player:get_inventory()
	for i = 1, inv:get_size("main") do
		if inv:get_stack("main", i):is_empty() then
			inv:set_stack("main", i, ItemStack(COIN .. " " .. n))
			return true, ("%d branded coins in one stack in slot %d of your inventory: take it in hand " ..
				"before you offer."):format(n, i)
		end
	end
	return false, "No free slot for the coins."
end

-- The Pour's variant for the next attempt: kept here until a fight starts (or at once when one
-- runs), then handed to grug_mobs.yokehorn.set_pour, which sets it for that attempt only.
local pour_want, pour_t = nil, 0
local function variant_text(Y, v)
	local d = Y.POUR_VARIANTS[v]
	local who = ({all = "everyone in a shared splash takes 80 %", none = "nobody takes 80 %",
		carrier = "the carrier takes 80 % if another stands within 2"})[d.lethal] or d.lethal
	return ("%s (a %d s mark, %s)"):format(v, d.mark, who)
end
local function set_pour(v)
	local yk = grug_mobs.yokehorn
	if not yk then return false, "Yokehorn is not in this build." end
	local Y = yk.Y
	if not Y.POUR_VARIANTS[v] then
		return false, ("Use /r91 pour a|b|c; the default is %s."):format(variant_text(Y, Y.POUR_DEFAULT))
	end
	local f = yk.fight()
	if f then
		yk.set_pour(v)
		pour_want = nil
		return true, ("The Pour of the running attempt is now %s; the default is %s."):format(variant_text(Y, v),
			Y.POUR_DEFAULT)
	end
	pour_want = v
	return true, ("The Pour of the next attempt will be %s; the default is %s."):format(variant_text(Y, v),
		Y.POUR_DEFAULT)
end
core.register_globalstep(function(dtime)
	if not pour_want then return end
	pour_t = pour_t + dtime
	if pour_t < 0.25 then return end
	pour_t = 0
	local yk = grug_mobs.yokehorn
	local f = yk and yk.fight()
	if f then
		yk.set_pour(pour_want)
		log("pour %s set for attempt %s", pour_want, tostring(f.attempt))
		pour_want = nil
	end
end)

-- The reward lockout under the altar's boss id (bosses.lua's key, "grug_boss_lockout:<id>").
local function lockout_key()
	local A = grug_mobs.nether_altar
	return "grug_boss_lockout:" .. (A and A.BOSS_ID or "nether:yokehorn")
end
local function clear_lockout(player)
	local meta = player:get_meta()
	local key = lockout_key()
	local left = meta:get_int(key) - os.time()
	meta:set_string(key, "")
	if left > 0 then
		return true, ("Your Yokehorn reward lockout is cleared (%d min were left)."):format(math.ceil(left / 60))
	end
	return true, "You had no Yokehorn reward lockout; nothing to clear."
end

local function list_boons(player)
	local P = grug_nether.places
	local now = core.get_us_time()
	local out = {}
	for id, b in pairs(P.BOONS or {}) do
		local rec = grug_core.get_status(player, id)
		if rec then
			local left = rec.expiry_us and max(0, floor((rec.expiry_us - now) / 1e6)) or nil
			out[#out + 1] = left and ("%s (%d:%02d left)"):format(b.label, floor(left / 60), left % 60) or b.label
		end
	end
	table.sort(out)
	if #out == 0 then
		return true, "No boons. The lectern (Stone Ward), the bloom (Sulphur-cured) and a silenced speaking " ..
			"stone (Voice Ward) give them."
	end
	return true, "Your boons: " .. table.concat(out, ", ") .. "."
end

-- The counts per kind and floor.
local function list_counts()
	local floors = #(N.layout.floors or {})
	local function row(label, counts)
		local cells, total = {}, 0
		for k = 1, floors do
			cells[#cells + 1] = tostring(counts[k] or 0)
			total = total + (counts[k] or 0)
		end
		return ("%-12s %s = %d"):format(label, table.concat(cells, " "), total)
	end
	local lines = {("Nether record %s, %d floors; counts on floors 1 to %d:"):format(tostring(N.record), floors, floors)}
	for _, key in ipairs({"geysers", "house", "office", "ledger", "strongroom", "cathedral", "voices", "bridge",
			"camp", "nest", "ember"}) do
		local counts = {}
		for _, po in ipairs(pois_of(KIND[key][1], KIND[key][2])) do
			local k = po.floor or floor_of(po.site)
			counts[k] = (counts[k] or 0) + 1
		end
		lines[#lines + 1] = row(key, counts)
	end
	for _, key in ipairs({"latchstone", "bankbreaker", "stillvoice", "worm", "imp"}) do
		local counts = {}
		for _, pl in ipairs(grug_mobs.nether.places() or {}) do
			if pl.kind == FAMILY[key].kind then
				local k = floor_of(pl.site)
				counts[k] = (counts[k] or 0) + 1
			end
		end
		lines[#lines + 1] = row(key .. " places", counts)
	end
	for _, key in ipairs({"wardens", "widow", "plumb", "cradleback"}) do
		local counts = {}
		for _, e in ipairs(minis_of(key)) do
			local k = e.held and (e.held.floor or floor_of(e.held.site)) or floor_of(e.site.site)
			counts[k] = (counts[k] or 0) + 1
		end
		lines[#lines + 1] = row(key, counts)
	end
	-- the Counting Houses by form (the strongroom: at least one a layout since the fix round)
	local forms, houses = {}, pois_of("counting_house")
	for _, po in ipairs(houses) do forms[po.form] = (forms[po.form] or 0) + 1 end
	lines[#lines + 1] = ("Counting Houses %d: strongroom %d, office %d, ledger %d."):format(#houses,
		forms.strongroom or 0, forms.office or 0, forms.ledger_hall or 0)
	return true, table.concat(lines, "\n")
end

-- ---- the Worm Nest's sacs (/r91 sac [state]) ------------------------------------------------

-- The nests of the cast's sac places ({nest, sacs}), the nearest to pos first; a nest the
-- Cradleback holds, and one whose sacs all wait their respawn, last.
local function nests_near(pos)
	local by, list, held = {}, {}, {}
	local places = grug_mobs.nether.places() or {}
	for _, pl in ipairs(places) do
		if pl.kind == "boss" then held[pl.site] = true end
	end
	local t = os.time()
	for _, pl in ipairs(places) do
		if pl.kind == "sac" and pl.nest then
			local e = by[pl.nest]
			if not e then
				local np = pl.nest.pos
				e = {nest = pl.nest, sacs = {}, held = held[pl.site] == true, waiting = true,
					d = (np.x - pos.x) ^ 2 + (np.y - pos.y) ^ 2 + (np.z - pos.z) ^ 2}
				by[pl.nest] = e
				list[#list + 1] = e
			end
			e.sacs[#e.sacs + 1] = pl
			local due = grug_mobs.nether.due and grug_mobs.nether.due(pl.id)
			if not (due and due > t) then e.waiting = false end
		end
	end
	table.sort(list, function(a, b)
		if a.waiting ~= b.waiting then return not a.waiting end
		if a.held ~= b.held then return not a.held end
		return a.d < b.d
	end)
	return list
end

-- The stages of a sac whose whole time is `ripen` seconds (C.sac_state's thresholds).
local function sac_stages(ripen)
	local S = C.SAC
	local swollen = (ripen - S.warn) / 3
	return ("A sac's stages: dormant (a slow breath, 6 s: nobody within %d nodes, its clock stands); " ..
		"young (from your arrival, %.0f s, a breath every 3 s); swollen (%.0f s, a breath every 2 s); " ..
		"ripe (the last %d s: amber, \"!!\", motes, a fast pulse; it also waits ripe while the nest has " ..
		"%d worms or no free vent); hatch (%.2f s, it opens, then sinks into the nearest free vent and " ..
		"a buried worm lies there). This sac ripens %d s after your arrival. Killed, it collapses and " ..
		"lies %d s, then comes back after %d minutes."):format(S.arrive, ripen - S.warn - swollen, swollen, S.warn, S.cap, S.hatch, ripen,
		rawget(C, "DEATH_HOLD") or 0, math.floor(S.respawn / 60))
end

-- Sets the living sac `e` of place `pl` (one of `sacs`, its nest's) to the start of `state`
-- through the sacs' own clock (nether_cast.lua C.nest_seen, C.ripe_at, C.sac_state): its own
-- start is moved so that it ripens when the state wants; the nest's clock starts no later
-- (C.ripe_at takes the later of the two), the other sacs keeping their time. `hatch` asks
-- the nest for room first (grug_mobs.nether.can_ripen, as the sac's own step does: it holds
-- the vent) and opens it; without room it is set ripe and waits. Returns the state it shows.
local function sac_set(e, pl, sacs, state)
	local S, nest = C.SAC, pl.nest
	local t = core.get_us_time() / 1e6
	C.nest_seen(nest, t)
	local left = ({young = pl.ripen, swollen = S.warn + (pl.ripen - S.warn) / 3, ripe = S.warn,
		hatch = 0})[state]
	local start = t - (pl.ripen - left)
	if start < nest.arrival then
		for _, other in ipairs(sacs) do
			if other ~= pl then other.filled = max(other.filled or nest.arrival, nest.arrival) end
		end
		nest.arrival = start
	end
	pl.filled = start
	if nest.claims then nest.claims[e.object] = nil end
	e._sac_hatch = nil
	if state == "hatch" then
		if grug_mobs.nether.can_ripen(e) then e._sac_hatch = t + S.hatch end
	end
	return C.sac_state(C.ripe_at(nest, pl, t), t, pl.ripen, e._sac_hatch ~= nil)
end

local SAC_LOOK = {
	young = "it breathes, a breath every 3 s",
	swollen = "its breath quickens, its last third before the warning",
	ripe = "amber, \"!!\", motes and a fast pulse; in 6 s it hatches if the nest has room",
	hatch = "it opens for a moment, then sinks into the nearest free vent and a buried worm lies " ..
		"there (it breaks out when you come in its sight)",
}

-- After the arrival: the living sac of the nest nearest the player (the nest fills its sacs
-- for a player near it, about once a second), set to `state`.
local function sac_apply(name, entry, state, tries)
	local player = core.get_player_by_name(name)
	if not player then return end
	local pp = player:get_pos()
	local best, best_pl, best_d
	for _, pl in ipairs(entry.sacs) do
		local o = first_live(pl)
		local q = o and o:get_pos()
		if q then
			local d = vector.distance(q, pp)
			if not best_d or d < best_d then best, best_pl, best_d = o:get_luaentity(), pl, d end
		end
	end
	if not best then
		if tries < 32 then
			return core.after(0.25, function() sac_apply(name, entry, state, tries + 1) end)
		end
		return say(name, ("No sac stands in this nest now (each comes back %d minutes after it burst or " ..
			"ripened): nothing set."):format(math.floor(C.SAC.respawn / 60)))
	end
	local got = sac_set(best, best_pl, entry.sacs, state)
	local note = got == state and "" or (" The nest has no room (%d worms or no free vent): it waits " ..
		"ripe instead."):format(C.SAC.cap)
	say(name, ("The nearest sac (%s) is now %s: %s.%s"):format(best_pl.id, got, SAC_LOOK[got] or got, note))
	log("sac %s set to %s (asked %s)", best_pl.id, got, state)
end

local function sac_spec(name, player, state)
	local list = nests_near(player:get_pos())
	local entry = list[1]
	if not entry then return nil, "No Worm Nest has sacs in this layout." end
	local nest = entry.nest
	-- the nest's sac nearest its centre that does not wait its respawn
	local sac, sd
	for _, pl in ipairs(entry.sacs) do
		local due = grug_mobs.nether.due and grug_mobs.nether.due(pl.id)
		local d = (pl.pos.x - nest.pos.x) ^ 2 + (pl.pos.z - nest.pos.z) ^ 2
		if not (due and due > os.time()) and (not sd or d < sd) then sac, sd = pl, d end
	end
	sac = sac or entry.sacs[1]
	local out = unit(sac.pos.x - nest.pos.x, sac.pos.z - nest.pos.z)
	return {what = "the Worm Nest's sacs", target = p(sac.pos.x, sac.pos.y, sac.pos.z), r = 20,
		look = p(sac.pos.x, sac.pos.y + 0.3, sac.pos.z),
		-- (a cell from which the nest's clock runs: C.at_nest)
		cands = function()
			local list2 = {}
			for _, c in ipairs(ring(sac.pos, 3, out, 2, 6)) do
				if C.at_nest(nest, p(c.x, sac.pos.y, c.z)) then list2[#list2 + 1] = c end
			end
			return list2
		end,
		after = state and function() sac_apply(name, entry, state, 0) end or nil,
		line = function(stand)
			local s = N.site(nest.site)
			local head = ("Worm Nest %s (floor %d%s) at %s, its sacs ahead."):format(nest.id, s and s.k or 0,
				entry.held and ", held by the Cradleback" or "", at(stand))
			if state then
				return ("%s The nearest sac goes to %s once it stands (a second or two); /r91 sac lists the " ..
					"stages."):format(head, state)
			end
			return head .. " " .. sac_stages(sac.ripen)
		end}
end

-- ---- a death to watch (/r91 death <kind>) ----------------------------------------------------

local MB = grug_mobs.nether_minibosses or {}
local DEATHS = {
	{"worm", "grug_mobs:nether_worm"}, {"wickling", "grug_mobs:nether_imp"},
	{"cradleback", "grug_mobs:nether_worm_boss"}, {"latchstone", "grug_mobs:nether_gargoyle"},
	{"bankbreaker", "grug_mobs:nether_demon"}, {"stillvoice", "grug_mobs:nether_succubus"},
	{"warden", MB.PALE}, {"warden2", MB.EMBER}, {"widow", MB.WIDOW}, {"plumb", MB.PLUMB},
	{"bailiff", "grug_mobs:nether_bailiff"}, {"yokehorn", "grug_mobs:nether_boss"}, {"sac", MB.SAC},
}
local DEATH_OF = {}
for _, row in ipairs(DEATHS) do DEATH_OF[row[1]] = row[2] end
local DEATH_WAIT = 3
local deaths = {}  -- the automatic run's record: the last spawned body

-- A body's half width and height (its registered box, the elite tier's x1.4 scale).
local function body_of(name)
	local def = core.registered_entities[name]
	local cb = def.initial_properties and def.initial_properties.collisionbox or def.collisionbox or
		{-0.5, 0, -0.5, 0.5, 2, 0.5}
	local s = def._grug_tier == "elite" and 1.4 or 1
	return max(abs(cb[1]), abs(cb[3]), cb[4], cb[6]) * s, (cb[5] - cb[2]) * s
end
local function die_seconds(name)
	local a = core.registered_entities[name].animation
	if not (a and a.die_start and a.die_end) then return 0 end
	return (a.die_end - a.die_start) / (a.die_speed or 15)
end

-- A feet cell in front of the player (else on any side) where the body fits: a standable
-- centre, every column of its width passable to its height.
local function room_ahead(player, half, height)
	local pos = player:get_pos()
	local yaw = player:get_look_horizontal()
	local dir = {x = -math.sin(yaw), z = math.cos(yaw)}
	local base = p(floor(pos.x + 0.5), floor(pos.y + 0.5), floor(pos.z + 0.5))
	local w, rows = math.ceil(half - 0.5), math.ceil(height)
	local dist = half + 2.5
	local function fits(c, y)
		local cell = p(c.x, y, c.z)
		if not standable(cell) or in_band(cell) and N.walk_at(cell) == nil then return false end
		for dx = -w, w do
			for dz = -w, w do
				for dy = 0, rows - 1 do
					if not passable(p(c.x + dx, y + dy, c.z + dz)) then return false end
				end
			end
		end
		return true
	end
	for pass = 1, 2 do
		for _, c in ipairs(ring(base, dist, dir, dist - 0.5, dist + 4)) do
			local d = sqrt((c.x - base.x) ^ 2 + (c.z - base.z) ^ 2)
			local ahead = ((c.x - base.x) * dir.x + (c.z - base.z) * dir.z) / d
			if pass == 2 or ahead > 0.6 then
				for _, dy in ipairs({0, 1, -1, 2, -2}) do
					if fits(c, base.y + dy) then return p(c.x, base.y + dy, c.z) end
				end
			end
		end
	end
end

local function death_go(name, player, kind)
	local ent_name = DEATH_OF[kind or ""]
	if not ent_name then
		local kinds = {}
		for _, row in ipairs(DEATHS) do kinds[#kinds + 1] = row[1] end
		return false, "Use /r91 death " .. table.concat(kinds, "|") .. "."
	end
	if not core.registered_entities[ent_name] then return false, ent_name .. " is not in this build." end
	if player:get_hp() <= 0 then return false, "You are dead: respawn first." end
	local A = grug_mobs.nether_altar
	-- Yokehorn's death settles a running fight as a kill (nether_altar.lua A.boss_died): only
	-- while the altar is idle
	if kind == "yokehorn" and A and A.state() ~= "idle" then
		return false, ("The altar is not idle (%s): Yokehorn's death would end that attempt; try once it is " ..
			"idle."):format(A.state())
	end
	local half, height = body_of(ent_name)
	local cell = room_ahead(player, half, height)
	if not cell then
		return false, ("No room for a %s (%.1f wide, %.1f tall) within %d nodes of you."):format(
			core.registered_entities[ent_name].description or kind, half * 2, height, math.ceil(half + 7))
	end
	local obj = grug_mobs.add_entity_unsaved(p(cell.x, cell.y - 0.5, cell.z), ent_name)
	local e = obj and obj:get_luaentity()
	if not e then return false, "The " .. kind .. " could not be spawned here." end
	-- it stands still and does nothing (no target, no place, no attempt) until its death
	e.do_custom = function() return false end
	-- and nobody can hit it: a punch would tag it and pay its drops, XP and quest count to the hitter
	e.do_punch = function() return false end
	obj:set_properties({pointable = false})
	local pp = player:get_pos()
	obj:set_yaw(math.atan2(-(pp.x - cell.x), pp.z - cell.z))
	look_at(player, p(pp.x, pp.y + 0.5, pp.z), p(cell.x, cell.y - 0.5 + height * 0.45, cell.z))
	local clip, hold = die_seconds(ent_name), rawget(C, "DEATH_HOLD") or 0
	local label = core.registered_entities[ent_name].description or kind
	deaths = {obj = obj, e = e, name = ent_name, clip = clip, hold = hold, cell = cell, t = core.get_us_time()}
	core.after(DEATH_WAIT, function()
		if not obj:get_pos() or e.state == "die" then return end
		if kind == "yokehorn" and A and A.state() ~= "idle" then
			-- (an offering came meanwhile: no death that could settle it)
			obj:remove()
			return say(name, "The altar left idle meanwhile: Yokehorn was removed without his death.")
		end
		-- a death by no one (no credit, no drop: an untagged body drops nothing)
		e.health = 0
		e:check_for_death({type = "set_hp"})
		log("death %s at %s: killed", kind, at(cell))
	end)
	local note = ""
	if kind == "worm" or kind == "cradleback" then note = " It falls to its hook and must not stand up again." end
	return true, ("A %s at %s, facing you; it dies in %d s: its death clip (%.1f s), then it lies " ..
		"in its last pose %d s and vanishes.%s"):format(label, at(cell), DEATH_WAIT, clip, hold, note)
end

local USAGE = "geysers|house|office|ledger|strongroom|cathedral|voices|bridge|camp|nest|ember|" ..
	"latchstone|bankbreaker|stillvoice|worm|imp|wardens|widow|plumb|cradleback [n] | beach|plateau|altar|" ..
	"glow|hall|gate|rift|list|boons|lockout | coins [n] | pour a|b|c | floor <1-8> | " ..
	"sac [young|swollen|ripe|hatch] | death <kind>"

local function run(name, param)
	seq = seq + 1
	local player = core.get_player_by_name(name)
	if not player then return false, "Only a player in the game can use this." end
	local what, arg = (param or ""):match("^%s*(%S*)%s*(%S*)")
	what = what:lower()
	local n = tonumber(arg)
	if what == "gate" then return open_gate(player) end
	if what == "coins" then
		local A = grug_mobs.nether_altar
		return give_coins(player, floor(n or (A and A.PRICE) or 40))
	end
	if what == "pour" then return set_pour(arg:lower()) end
	if what == "lockout" then return clear_lockout(player) end
	if what == "boons" then return list_boons(player) end
	if what == "rift" then
		local spec = rift_spec()
		if not spec then return false, "No rift site in this world." end
		return go(name, spec)
	end
	if not (N.ready and N.placements) then return false, "This world has no Nether layout." end
	if what == "list" or what == "" then return list_counts() end
	if what == "hall" then
		local spec = hall_spec()
		if not spec then return false, "This layout has no arrival hall." end
		return go(name, spec)
	end
	if what == "death" then return death_go(name, player, arg:lower()) end
	if what == "sac" then
		local state = arg:lower()
		if state == "" then
			state = nil
		elseif not SAC_LOOK[state] then
			return false, "Use /r91 sac [young|swollen|ripe|hatch]."
		end
		if not grug_mobs.nether.places() then return false, "The cast has not read the layout." end
		local spec, why = sac_spec(name, player, state)
		if not spec then return false, why end
		return go(name, spec)
	end
	if what == "glow" then return glow_go(name, player) end
	if what == "beach" or what == "plateau" or what == "altar" then
		local spec = boss_spec(what)
		if not spec then return false, "This layout has no altar's hall." end
		return go(name, spec)
	end
	if what == "floor" then
		local k = floor(n or 0)
		if k < 1 or k > #(N.layout.floors or {}) then
			return false, ("Use /r91 floor <1-%d>."):format(#(N.layout.floors or {}))
		end
		local spec = floor_spec(k)
		if not spec then return false, ("Floor %d has no ordinary cavern."):format(k) end
		return go(name, spec)
	end
	n = math.max(1, floor(n or 1))
	if KIND[what] then
		local list = pois_of(KIND[what][1], KIND[what][2])
		if #list == 0 then return false, ("No %s in this layout."):format(what) end
		if n > #list then return false, ("Only %d %s in this layout."):format(#list, what) end
		return go(name, poi_spec(list[n], n, #list))
	end
	if FAMILY[what] then
		if not grug_mobs.nether.places() then return false, "The cast has not read the layout." end
		local list = places_near(FAMILY[what].kind, player:get_pos())
		if #list == 0 then return false, ("No place holds a %s."):format(FAMILY[what].name) end
		if n > #list then return false, ("Only %d places hold a %s."):format(#list, FAMILY[what].name) end
		return go(name, family_spec(FAMILY[what], list[n], n, #list))
	end
	if MINI[what] then
		local list = minis_of(what)
		if #list == 0 then return false, ("This layout gives the %s no place."):format(MINI[what].name) end
		if n > #list then return false, ("Only %d for the %s in this layout."):format(#list, MINI[what].name) end
		return go(name, mini_spec(what, list[n], n, #list))
	end
	return false, "Usage: /r91 " .. USAGE
end

core.register_chatcommand("r91", {
	params = "<what> [n]: " .. USAGE,
	description = "Round 91 test: go to a place, family, mini-boss or the boss's hall of the Nether; coins, " ..
		"the Pour's variant, the reward lockout, boons; a nest's sacs by state; a creature's death",
	privs = {server = true},
	func = run,
})

if not AUTO then return end

-- ---- the automatic run (tools/r91_test/capture.sh) -------------------------------------

local lines = {}
do
	local send = core.chat_send_player
	core.chat_send_player = function(name, text, ...)
		if name == NAME then lines[#lines + 1] = text end
		return send(name, text, ...)
	end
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
	local file = io.open(core.get_worldpath() .. "/r91test_ack", "r")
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
local function check(ok, label)
	log("%s %s", ok and "PASS" or "FAIL", label)
	return ok
end
local function angle(a)
	a = a % (2 * math.pi)
	return a > math.pi and 2 * math.pi - a or a
end

-- The player is healed twice a second: the run watches, it does not fight.
local heal_t = 0
core.register_globalstep(function(dtime)
	heal_t = heal_t + dtime
	if heal_t < 0.5 then return end
	heal_t = 0
	local player = player_ref()
	if player and player:get_hp() > 0 then player:set_hp(player:get_properties().hp_max) end
end)

local cmd = core.registered_chatcommands.r91.func
local shots = 0

-- One teleport: the command, its arrival, then after SETTLE s on the real client: still there
-- (not fallen, not pushed off), on a cell a body may stand on, a few nodes from the thing,
-- facing it, one chat line (`nlines` lines: `sac <state>` adds the state's own). Returns the
-- verdict and the last [r91] line.
local function teleport(param, rode, nlines)
	nlines = nlines or 1
	local player = player_ref()
	local l0 = #lines
	local s0 = seq + 1
	local ok, msg = cmd(NAME, param)
	if not ok then
		local what = param:match("^(%S+)")
		if KIND[what] and #pois_of(KIND[what][1], KIND[what][2]) == 0 and tostring(msg):find("^No ") then
			log("SKIP /r91 %s: none in this layout; refused with \"%s\"", param, tostring(msg))
			return true
		end
		return check(false, ("/r91 %s: refused: %s"):format(param, tostring(msg)))
	end
	if not wait_for(function() return last.seq == s0 end, 180) then
		return check(false, ("/r91 %s: no arrival within 180 s"):format(param))
	end
	if not last.ok then return check(false, ("/r91 %s: %s"):format(param, tostring(last.why))) end
	local stand, look, target = last.stand, last.look, last.target
	wait(SETTLE)
	if nlines > 1 then
		wait_for(function()
			local n = 0
			for i = l0 + 1, #lines do
				if lines[i]:sub(1, 6) == "[r91] " then n = n + 1 end
			end
			return n >= nlines
		end, 10)
	end
	local pos = player:get_pos()
	local drift = sqrt((pos.x - stand.x) ^ 2 + (pos.z - stand.z) ^ 2)
	local fall = (stand.y - 0.5) - pos.y
	local cell = p(floor(pos.x + 0.5), floor(pos.y + 0.5), floor(pos.z + 0.5))
	local safe = standable(cell)
	local under = core.get_node(p(cell.x, cell.y - 1, cell.z)).name
	local d = sqrt((target.x - stand.x) ^ 2 + (target.z - stand.z) ^ 2)
	local want = math.atan2(-(look.x - stand.x), look.z - stand.z)
	local off = angle(player:get_look_horizontal() - want)
	-- (the probe's own lines: the game may add its own, an Ember Waystone's discovery)
	local said, text = 0, ""
	for i = l0 + 1, #lines do
		if lines[i]:sub(1, 6) == "[r91] " then said, text = said + 1, lines[i] end
	end
	local hp = player:get_hp()
	local good = hp > 0 and drift < 0.8 and abs(fall) < 0.8 and safe and d <= 14 and off < 0.3 and said == nlines
	local label = param
	if rode then
		-- staged on a carrier or a mount: it rode it at the move and rides nothing now
		local was = last.was or {}
		local rode_ok = (rode == "carrier" and was.ride == "grug_mobs:nether_draw_carrier") or
			(rode == "mount" and was.mounted)
		local free = player:get_attach() == nil and not grug_mounts.is_mounted(player)
		good = good and rode_ok and free
		label = ("%s (%s: at the move %s, mounted %s; now attached %s, mounted %s)"):format(param, rode,
			tostring(was.ride), tostring(was.mounted), tostring(player:get_attach() ~= nil),
			tostring(grug_mounts.is_mounted(player)))
	end
	check(good, ("/r91 %s: at %s on %s, %.1f nodes from the thing, facing off %.2f rad, after %d s alive " ..
		"(hp %d) moved %.2f and fell %.2f, standable %s, %d chat line(s): %s"):format(label, at(stand), under, d,
		off, SETTLE, hp, drift, fall, tostring(safe), said, text))
	shots = shots + 1
	local shot = ("r91_%02d_%s"):format(shots, param:gsub("[^%w]", "_"))
	log("SHOT %s", shot)
	wait_for(function() return read_ack() == shot end, 30)
	return good, text
end

local function snap(name)
	shots = shots + 1
	local shot = ("r91_%02d_%s"):format(shots, name)
	log("SHOT %s", shot)
	wait_for(function() return read_ack() == shot end, 30)
end

-- Finding 7 of the joint test: /r91 hall in a fresh world finds the hall's portal and its
-- waystone. Before: the hall's area emerged (the generator's own blocks), no gate node and
-- no stone; after the teleport: the gate's pane, frame and keystone nodes round the arrival,
-- the stone's node at the layout's cell and its waystone row placed (and discovered nearby).
local function fresh_hall()
	local portal = rawget(_G, "grug_nether_portal")
	if not check(portal ~= nil and N.hall ~= nil, "hall: grug_nether_portal and the hall's layout") then return end
	local a = N.hall.arrival
	local b0, b1 = p(a.x - 8, a.y - 2, a.z - 8), p(a.x + 8, a.y + 6, a.z + 8)
	local names = {portal.NODES.hall.pane, portal.NODES.hall.frame, portal.NODES.hall.key}
	local spot = portal.stone_spot(N)
	local loaded = false
	core.emerge_area(b0, b1, function(_, _, remaining) if remaining == 0 then loaded = true end end)
	wait_for(function() return loaded end, 120)
	local function count()
		local n = {}
		for _, nm in ipairs(names) do n[#n + 1] = #core.find_nodes_in_area(b0, b1, {nm}) end
		local stone = spot and core.get_node(spot).name or "?"
		return n, stone
	end
	local n, stone = count()
	check(loaded and n[1] + n[2] + n[3] == 0 and stone ~= portal.STONE and
		grug_home.waystone_pos(portal.HALL_STONE) == nil,
		("hall (fresh world, before the teleport): area loaded %s, gate nodes pane %d frame %d keystone %d, " ..
			"the stone's cell %s holds %s, waystone row placed %s"):format(tostring(loaded), n[1], n[2], n[3],
			spot and at(spot) or "?", stone, tostring(grug_home.waystone_pos(portal.HALL_STONE) ~= nil)))
	local l0 = #lines
	teleport("hall")
	n, stone = count()
	local wp = grug_home.waystone_pos(portal.HALL_STONE)
	wait(2)
	local found = false
	for i = l0 + 1, #lines do
		if lines[i]:find("Waypoint discovered", 1, true) then found = true end
	end
	-- (discovery by proximity: within 8 nodes, grug_home waypoints_core.lua REACH)
	local pp = player_ref():get_pos()
	local near = spot ~= nil and vector.distance(p(pp.x, 0, pp.z), p(spot.x, 0, spot.z)) <= 8
	check(n[1] > 0 and n[2] > 0 and n[3] > 0 and stone == portal.STONE and wp ~= nil and
		vector.distance(wp, spot) < 0.1 and (found or not near),
		("hall (after /r91 hall): gate nodes pane %d frame %d keystone %d, the stone's cell %s holds %s, " ..
			"waystone row at %s, within reach %s, discovered by standing near %s"):format(n[1], n[2], n[3],
			spot and at(spot) or "?", stone, wp and at(wp) or "none", tostring(near), tostring(found)))
end

-- /r91 death <kind>: the body stands in front of the player, a few nodes off, on a cell it
-- fits; it dies DEATH_WAIT s later (its own on_die), plays its clip, holds, and is removed
-- at about DEATH_WAIT + clip + hold.
local function death_test(kind)
	local player = player_ref()
	deaths = {}
	local ok, msg = cmd(NAME, "death " .. kind)
	local d = deaths
	if not (ok and d.obj) then return check(false, ("/r91 death %s: refused: %s"):format(kind, tostring(msg))) end
	local t0 = d.t
	local died
	local on_die = d.e.on_die
	d.e.on_die = function(self, pos)
		died = core.get_us_time()
		return on_die(self, pos)
	end
	local pp, q = player:get_pos(), d.obj:get_pos()
	local dist = vector.distance(p(pp.x, 0, pp.z), p(q.x, 0, q.z))
	local want = math.atan2(-(q.x - pp.x), q.z - pp.z)
	local off = angle(player:get_look_horizontal() - want)
	local cell_ok = standable(d.cell)
	wait(1.5)
	snap("death_" .. kind)
	wait_for(function() return not d.obj:get_pos() end, DEATH_WAIT + d.clip + d.hold + 6)
	local gone = core.get_us_time()
	local life = (gone - t0) / 1e6
	local dead_for = died and (gone - died) / 1e6 or -1
	check(died ~= nil and not d.obj:get_pos() and dist <= 9 and off < 0.6 and cell_ok and
		dead_for >= d.clip + d.hold - 0.3 and dead_for <= d.clip + d.hold + 1.2,
		("/r91 death %s: %s at %s, %.1f nodes in front (facing off %.2f rad), standable %s; died %.1f s after " ..
			"the spawn, removed %.2f s after its death (clip %.2f + hold %.1f): %s"):format(kind, d.name,
			at(d.cell), dist, off, tostring(cell_ok), died and (died - t0) / 1e6 or -1, dead_for, d.clip, d.hold,
			tostring(msg)))
end

-- /r91 sac <state>: the nearest living sac shows that state (its own step's look), and a
-- hatch makes a worm (or, without room, it waits ripe: said so).
local function sac_test(state)
	local NPL = grug_mobs.nether
	local risen0 = NPL.stats.risen or 0
	local good, text = teleport("sac " .. state, nil, 2)
	local id, got = tostring(text):match("The nearest sac %((.-)%) is now (%a+)")
	local shows = "?"
	if got == "hatch" then
		wait_for(function() return (NPL.stats.risen or 0) > risen0 end, 4)
		shows = ("risen worms %d -> %d"):format(risen0, NPL.stats.risen or 0)
		good = good and (NPL.stats.risen or 0) > risen0
	elseif got then
		local e
		for _, pl in ipairs(NPL.places() or {}) do
			if pl.id == id then
				local o = first_live(pl)
				e = o and o:get_luaentity()
			end
		end
		wait_for(function() return e ~= nil and e._sac_state == got end, 2)
		shows = e and tostring(e._sac_state) or "no body"
		good = good and e ~= nil and e._sac_state == got
	end
	local room = state == "hatch" and got == "ripe" and tostring(text):find("no room", 1, true) ~= nil
	check(good and (got == state or room), ("/r91 sac %s: set %s on %s, it shows %s"):format(state, tostring(got),
		tostring(id), shows))
end

local function count_coins(player)
	local best = 0
	local inv = player:get_inventory()
	for _, st in ipairs(inv:get_list("main") or {}) do
		if st:get_name() == COIN then best = max(best, st:get_count()) end
	end
	return best
end

local function scenario()
	wait_for(function()
		local player = player_ref()
		return player and grug_core.world_preparation_status().ready and
			player:get_meta():get_string("grug_classes:arriving") == ""
	end, 240)
	local player = player_ref()
	if not grug_classes.get_class(player) then
		submit(player, "", {faction_accord = "Accord"})
		submit(player, "", {race_dwarf = "Dwarf"})
		submit(player, "", {class_warrior = "Warrior"})
		submit(player, "", {create_character = "Create"})
		wait(1)
	end
	core.close_formspec(NAME, "")
	-- (it stands among creatures a few nodes off: level 60 and no damage, the heal besides)
	grug_xp.set_xp(player, grug_xp.xp_for_level(60))
	player:set_armor_groups({immortal = 1})
	player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false, wielditem = false,
		breathbar = false, minimap = false, minimap_radar = false})
	if not check(N.ready and grug_mobs.nether.places() ~= nil, "the layout and the cast's places are ready") then
		log("shutdown")
		core.request_shutdown("probe done", false, 0)
		return
	end
	-- the privilege the command asks (the server grants the test player none by default)
	local privs = core.get_player_privs(NAME)
	privs.server = true
	core.set_player_privs(NAME, privs)
	local ok, msg = core.registered_chatcommands.r91.func(NAME, "list")
	check(ok and msg and msg:find("geysers", 1, true) ~= nil and msg:find("cradleback", 1, true) ~= nil and
		msg:find("Counting Houses %d+: strongroom %d+, office %d+, ledger %d+%.") ~= nil,
		"/r91 list: " .. tostring(msg):gsub("\n", " | "))
	-- first of all teleports: the hall in this fresh world (finding 7)
	fresh_hall()
	for _, param in ipairs({"geysers", "house", "office", "ledger", "strongroom", "cathedral", "voices",
			"bridge", "camp", "nest", "ember", "ember 2", "latchstone", "bankbreaker", "stillvoice", "worm", "imp",
			"wardens", "widow", "plumb", "cradleback", "cradleback 2", "floor 1", "glow", "floor 8",
			"beach", "plateau", "altar", "rift"}) do
		teleport(param)
	end
	-- a mounted caller (staged at the rift: mounts are refused in the Nether) into the hall
	local pp = player:get_pos()
	local mounted = grug_mounts.spawn_entity(player, 1, pp)
	if check(mounted and grug_mounts.is_mounted(player), "staging: the caller on a mount at the rift") then
		wait(1)
		teleport("hall", "mount")
	end
	-- a carried caller (the cast's carrier, as a Bankbreaker's throw) from the beach to the plateau
	teleport("beach")
	local A = N.altar
	local bp = player:get_pos()
	local carrier = grug_mobs.nether_carry(player, {x = bp.x - A.axis.x * 8, y = bp.y, z = bp.z - A.axis.z * 8}, 3)
	if check(carrier ~= nil and player:get_attach() ~= nil, "staging: the caller on a carrier on the beach") then
		teleport("plateau", "carrier")
	end
	-- every Nether creature's death, from the crown (open, and the altar idle: Yokehorn too)
	teleport("plateau")
	for _, row in ipairs(DEATHS) do death_test(row[1]) end
	local bad_ok, bad_msg = cmd(NAME, "death nothing")
	check(not bad_ok and tostring(bad_msg):find("/r91 death worm|", 1, true) ~= nil,
		"/r91 death nothing: refused: " .. tostring(bad_msg))
	-- the nearest nest's sacs: the stages, then each state on the nearest sac
	teleport("sac")
	for _, state in ipairs({"young", "swollen", "ripe", "hatch"}) do sac_test(state) end
	-- coins: one stack of 40 (the hand is free: the run wields nothing)
	player:set_wielded_item(ItemStack(""))
	ok, msg = cmd(NAME, "coins")
	local hand = player:get_wielded_item()
	check(ok and hand:get_name() == COIN and hand:get_count() == 40,
		("/r91 coins: %s; in hand %s"):format(tostring(msg), hand:to_string()))
	ok, msg = cmd(NAME, "coins 5")
	hand = player:get_wielded_item()
	check(ok and hand:get_count() == 45, ("/r91 coins 5: %s; in hand %s (the main list's largest coin stack %d)"):format(
		tostring(msg), hand:to_string(), count_coins(player)))
	-- the Pour: kept for the next attempt (no fight runs), a wrong letter refused
	ok, msg = cmd(NAME, "pour b")
	check(ok and pour_want == "b" and grug_mobs.yokehorn.fight() == nil and msg:find("default is c", 1, true) ~= nil,
		"/r91 pour b: " .. tostring(msg))
	local bad_ok, bad = cmd(NAME, "pour x")
	check(not bad_ok and pour_want == "b", "/r91 pour x: refused: " .. tostring(bad))
	ok, msg = cmd(NAME, "pour c")
	check(ok and pour_want == "c", "/r91 pour c: " .. tostring(msg))
	pour_want = nil
	-- the lockout: an hour left, cleared through the game's key
	local key = lockout_key()
	player:get_meta():set_int(key, os.time() + 3600)
	ok, msg = cmd(NAME, "lockout")
	check(ok and player:get_meta():get_int(key) == 0, ("/r91 lockout (%s): %s"):format(key, tostring(msg)))
	-- the boons: none, then Stone Ward from the places' own boon
	ok, msg = cmd(NAME, "boons")
	local none = ok and msg:find("No boons", 1, true) ~= nil
	grug_nether.places.boon(player, grug_nether.places.STONE_WARD)
	ok, msg = cmd(NAME, "boons")
	check(none and ok and msg:find("Stone Ward (", 1, true) ~= nil and msg:find(" left)", 1, true) ~= nil,
		"/r91 boons: " .. tostring(msg))
	grug_core.clear_status(player, grug_nether.places.STONE_WARD)
	-- the gate
	ok, msg = cmd(NAME, "gate")
	check(ok and grug_xp.get_level(player) >= 60 and
		grug_achievements.rules.count(player:get_meta(), grug_nether_portal.rules.DEFEATS) >= 1,
		"/r91 gate: " .. tostring(msg))
	-- a dead caller: refused, not moved; then respawned (the immortal group skips all damage,
	-- set_hp's too: lifted for this case)
	player:set_armor_groups({fleshy = 100})
	player:set_hp(0)
	wait(1)
	if check(player:get_hp() == 0, "staging: the caller dead") then
		local before = player:get_pos()
		local l0 = #lines
		local dead_ok, dead_msg = cmd(NAME, "hall")
		wait(2)
		check(not dead_ok and tostring(dead_msg):find("dead", 1, true) ~= nil and
			vector.distance(before, player:get_pos()) < 0.5 and not (function()
				for i = l0 + 1, #lines do
					if lines[i]:sub(1, 6) == "[r91] " then return true end
				end
			end)(),
			("/r91 hall (dead): refused: %s; moved %.2f"):format(tostring(dead_msg),
			vector.distance(before, player:get_pos())))
		player:respawn()
		wait(3)
	end
	player:set_armor_groups({immortal = 1})
	-- a word it does not know
	ok, msg = cmd(NAME, "nonsense")
	check(not ok and msg:find("Usage", 1, true) ~= nil, "/r91 nonsense: refused with the usage")
	log("done: %d shots", shots)
	log("shutdown")
	core.request_shutdown("probe done", false, 0)
end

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
