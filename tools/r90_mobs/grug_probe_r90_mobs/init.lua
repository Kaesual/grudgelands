-- Round 90 MOBS probe (never shipped; staged by tools/r90_mobs/capture.sh through
-- tools/luanti_headless.sh PROBE=, or copied into a test game's mods for the user).
--
-- /r90_mobs worm | imp | gas | brood | list (privilege `server`): puts the caller in a
-- creature's cavern, facing it (the Wickling pack in a sulphur grotto for `gas`, in
-- front of the Cradleback's grooves for `brood`). Bring torches: the Nether is dark.
-- /r90_mobs gate (the round-end fix round, for the user's test): raises the caller to
-- level 60 and marks their faction's quest against Isquarre turned in, which the
-- portal's gate still accepts (grug_nether_portal/rules.lua QUESTS, LEVEL; since Round
-- 91's GATE it asks level 60 and Isquarre defeated once, /r91 gate); the rest of the
-- quest log is kept. Test worlds only.
-- /r90_mobs rift: puts the caller on the ground 12 nodes from Isquarre's spot at the rift
-- (grug_mobs.rift_site's anchor, emerged first), where the portal is placed on the
-- rift's next pass.
--
-- With r90mc_auto = true it takes one real client (NAME) through every mechanic of the
-- cast, logs "SHOT <name>" when a view is ready and waits for <world>/r90mc_ack (the
-- script takes the screenshot), and logs engine checks as PASS / FAIL lines:
--   spawn   the three creatures fill from the layout's places and play their clips
--   worm    (Round 90 FIGHT) a player on the low part of a worm field in the worm's
--           sight: it shoots at once, no warning; the homing shot hits; it turns with the
--           player as the player moves; a shot hits a player who stepped aside while it
--           flew; the stand loop after each shot; over the fight it never moves (no hop)
--           and no one-shot clip holds its last frame
--   gas     a Wickling pack in a grotto: a member in a ready cloud lights its fuse, the
--           burst goes through grug_nether.gas and hurts the player only (ruling 13), not it or its pack
--   brood   (Round 90 FIGHT) the Cradleback from her target's view, the player in an
--           outer groove: her whole cycle in order, the clutch lighting the player's
--           groove and its neighbour with the warning line, the eggs' sweep hitting the
--           player, the poison over the grooves' far part hurting a player in it once a
--           second; no hop, no held clip
--   chase   one Wickling without a leash chases the player along a link to the next
--           floor (the plan's open point: proved on walk data only; not in the default run)
--   stairs  a pack chases the player over the height field's stairs, then the player
--           steps into the arrival hall: the pack goes home across the relief
--   blocked a wall between a worm and a player who hits it: three tries, the player given
--           up, healed, punches void; the wall gone, it shoots again
--   cost    the places' pass and each creature's step, measured
--   lurk    (Round 90 LURK, ruling 16) a worm field of two by torchlight: both buried (their
--           rims only: not pointable, never saved, an aim ray passes), nothing from 13 to
--           16 nodes, within its wake in sight the field breaks out together, no shot
--           before the emerge's end; the player gone, both back under
--   clutch  (Round 90 LURK, ruling 19) the Cradleback's clutch at the player on two sides
--           of her: her mouth, the lit middle groove and the sweep's hit at him
-- The player is kept alive (health topped up twice a second) and never attacks.
local P = "[r90mc] "
local NAME = "grugcap"
local AUTO = core.settings:get_bool("r90mc_auto", false)
local SETTLE = tonumber(core.settings:get("r90mc_settle") or "") or 3
-- r90mc_only: a comma list of the parts to run (spawn,worm,gas,brood,stairs,blocked,
-- cost,chase,lurk,clutch); empty: all but chase.
local ONLY = core.settings:get("r90mc_only") or ""
local function part(name)
	if ONLY == "" then return name ~= "chase" end
	return ("," .. ONLY .. ","):find("," .. name .. ",", 1, true) ~= nil
end
local C = grug_mobs.nether_cast
local NP = grug_mobs.nether
local N = grug_mapgen.nether

local function log(fmt, ...)
	core.log("action", P .. (select("#", ...) > 0 and fmt:format(...) or fmt))
end
local function check(ok, label)
	log("%s %s", ok and "PASS" or "FAIL", label)
	return ok
end
local function p(x, y, z) return {x = x, y = y, z = z} end

local function places_of(kind, pred)
	local out = {}
	for _, pl in ipairs(NP.places() or {}) do
		if pl.kind == kind and (not pred or pred(pl)) then out[#out + 1] = pl end
	end
	return out
end
-- A place's disc: its site's reach round the site (the flood's bound).
local function disc_of(pl)
	local s = N.site(pl.site)
	return {x = s.x, z = s.z, r = s.reach}
end
local function grotto(pl)
	local s = N.site(pl.site)
	return s and s.type == "sulphur_grotto"
end
local function clouds_of(site)
	local out = {}
	for _, g in ipairs(N.placements.gas or {}) do
		if g.site == site then out[#out + 1] = g end
	end
	return out
end
-- A walking cell near pos (feet), from the walk data.
local function cell_near(pos)
	local f = N.walk_at(pos)
	return f and C.snap(f, p(math.floor(pos.x + 0.5), pos.y, math.floor(pos.z + 0.5))) or pos
end

-- The walking cells of floor grid f a walker reaches from (x, z) inside the disc
-- {x, z, r} (the grid's own moves), each {x, y, z, from = the cell it was reached from}.
local MOVES8 = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}, {1, 1}, {1, -1}, {-1, 1}, {-1, -1}}
local function flood(f, x0, z0, disc)
	local seen, queue, out, head = {}, {}, {}, 1
	local n = f.sx * f.sz
	local first = {x = x0, y = (C.grid_feet(f, x0, z0)), z = z0}
	seen[x0 .. "," .. z0] = first
	queue[1] = first
	while queue[head] do
		local c = queue[head]
		head = head + 1
		out[#out + 1] = c
		local mask = f.grid:byte(n + (c.z - f.z0) * f.sx + (c.x - f.x0) + 1) or 0
		local bit = 1
		for k = 1, 8 do
			if math.floor(mask / bit) % 2 == 1 then
				local nx, nz = c.x + MOVES8[k][1], c.z + MOVES8[k][2]
				local dx, dz = nx - disc.x, nz - disc.z
				if dx * dx + dz * dz <= disc.r * disc.r and not seen[nx .. "," .. nz] then
					local nc = {x = nx, y = (C.grid_feet(f, nx, nz)), z = nz, from = c}
					seen[nx .. "," .. nz] = nc
					queue[#queue + 1] = nc
				end
			end
			bit = bit * 2
		end
	end
	return out
end

local function first_solid(a, b)
	for pointed in core.raycast(a, b, false, false) do
		if pointed.type == "node" then
			local node = core.get_node_or_nil(pointed.under)
			local def = node and core.registered_nodes[node.name]
			if not def or def.walkable then return pointed.intersection_point end
		end
	end
end
-- The first walkable node's surface under a walking cell (feet row fy), by raycast (a
-- torch the run placed is no floor).
local function surface(x, fy, z)
	local hit = first_solid(p(x, fy + 0.4, z), p(x, fy - 1.6, z))
	return hit and hit.y
end

-- Every nether_* effect the cast plays, recorded (the checks read the marks' positions);
-- only for the automatic run, so a test session keeps no growing list.
local played = {}
if AUTO then
	local play = grug_core.particles.play
	grug_core.particles.play = function(id, frame)
		if id:sub(1, 7) == "nether_" then played[#played + 1] = {id = id, frame = frame} end
		return play(id, frame)
	end
end
local function played_since(n, id)
	local out = {}
	for i = n + 1, #played do
		if played[i].id == id then out[#out + 1] = played[i].frame end
	end
	return out
end

-- A spit's hit (nether_mobs.lua hit_player poisons with the worms' ticks; an egg's has 2).
local spit_hits = {}
do
	local poison = grug_mobs.poison_player
	grug_mobs.poison_player = function(player, ticks, ...)
		if ticks == C.SUTUREMAW.poison.ticks then
			spit_hits[#spit_hits + 1] = player:get_player_name()
		end
		return poison(player, ticks, ...)
	end
end

-- Where a player stands to see `kind`: (stand, look-at).
local function viewpoint(kind)
	if kind == "brood" then
		local pl = places_of("boss")[1]
		if not pl then return nil end
		-- In her middle groove, five nodes out: in her sight.
		local lane = pl.grooves.lanes[2].points
		local at = lane[math.min(3, #lane)] or pl.pos
		return cell_near(at), p(pl.pos.x, pl.pos.y + 1, pl.pos.z), pl
	elseif kind == "gas" then
		local pl = places_of("pack", grotto)[1]
		local g = pl and clouds_of(pl.site)[1]
		if not g then return nil end
		return cell_near(p(g.pos.x, g.pos.y - 1, g.pos.z)), p(pl.pos.x, pl.pos.y + 0.5, pl.pos.z), pl
	elseif kind == "imp" then
		local pl = places_of("pack")[1]
		if not pl then return nil end
		return cell_near(p(pl.pos.x + 9, pl.pos.y, pl.pos.z)), p(pl.pos.x, pl.pos.y + 0.5, pl.pos.z), pl
	elseif kind == "worm" then
		local pl = places_of("lurk")[1]
		if not pl then return nil end
		local s = N.site(pl.site)
		return cell_near(p(s.x, s.y, s.z)), p(pl.pos.x, pl.pos.y + 1, pl.pos.z), pl
	end
end

local function look_at(player, from, at)
	local dx, dy, dz = at.x - from.x, at.y - (from.y + 1.5), at.z - from.z
	player:set_look_horizontal(math.atan2(-dx, dz))
	player:set_look_vertical(-math.atan2(dy, math.sqrt(dx * dx + dz * dz)))
end

-- The gate's two conditions for the caller (the ENTRY engine probe's way: grug_xp's
-- level, the quest state's `completed` set), its other quests untouched.
local GATE_QUEST = {accord = "accord_main_collector", throng = "throng_main_finale"}
local function open_gate(player)
	local quest = GATE_QUEST[grug_factions.get_faction(player) or ""]
	if not quest then return false, "Choose a faction first." end
	if grug_xp.get_level(player) < 60 then grug_xp.set_xp(player, grug_xp.xp_for_level(60)) end
	local meta = player:get_meta()
	local state = core.deserialize(meta:get_string("grug_quests:state")) or
		{active = {}, completed = {}, tracked = {}, hud = true}
	state.active, state.completed = state.active or {}, state.completed or {}
	state.active[quest], state.completed[quest] = nil, true
	for i = #(state.tracked or {}), 1, -1 do
		if state.tracked[i] == quest then table.remove(state.tracked, i) end
	end
	meta:set_string("grug_quests:state", core.serialize(state))
	grug_quests.markers_changed(player)
	if grug_quests.quest_held(player, quest) ~= "completed" or grug_xp.get_level(player) < 60 then
		return false, "The gate could not be opened."
	end
	return true, ("Level %d, %s turned in: the portal at the rift lets you pass."):format(
		grug_xp.get_level(player), quest)
end

-- The rift: the ground in the column 12 nodes off the anchor (the ENTRY probe's spot),
-- from 20 above the anchor down, once the area is emerged.
local function to_rift(name)
	local site = grug_mobs.rift_site()
	if not site then return false, "No rift site in this world." end
	local a = site.anchor
	local x, z = a.x + 12, a.z + 12
	core.emerge_area(p(x - 8, a.y - 40, z - 8), p(x + 8, a.y + 24, z + 8), function(_, _, remaining)
		if remaining > 0 then return end
		local player = core.get_player_by_name(name)
		if not player then return end
		for y = a.y + 20, a.y - 40, -1 do
			local def = core.registered_nodes[core.get_node(p(x, y, z)).name]
			if def and def.walkable and (def.drawtype or "normal") == "normal" then
				player:set_pos(p(x, y + 0.5, z))
				look_at(player, p(x, y + 1, z), p(a.x, y + 1, a.z))
				core.chat_send_player(name, ("At the rift, %d,%d,%d."):format(x, y + 1, z))
				return
			end
		end
		core.chat_send_player(name, "No ground found at the rift.")
	end)
	return true, "Emerging the rift ..."
end

core.register_chatcommand("r90_mobs", {
	params = "worm | imp | gas | brood | list | gate | rift",
	description = "Round 90 test: go to a creature of the Nether's cast, open the portal's gate, go to the rift",
	privs = {server = true},
	func = function(name, param)
		local player = core.get_player_by_name(name)
		if player and param == "gate" then return open_gate(player) end
		if player and param == "rift" then return to_rift(name) end
		if not (player and NP.places()) then return false, "No Nether layout." end
		if param == "list" or param == "" then
			local counts = {}
			for _, pl in ipairs(NP.places()) do counts[pl.kind] = (counts[pl.kind] or 0) + 1 end
			return true, ("places: %d mini-boss, %d packs (%d in grottos), %d worms"):format(
				counts.boss or 0, counts.pack or 0, #places_of("pack", grotto), counts.lurk or 0)
		end
		local stand, at = viewpoint(param)
		if not stand then return false, "Nothing of that kind in this layout." end
		player:set_pos(p(stand.x, stand.y - 0.45, stand.z))
		look_at(player, stand, at)
		-- Round 91's fix round (the joint test's finding 7): a raw set_pos is none of the game's
		-- arrival paths, which write the arrival hall's portal and waystone
		-- (grug_nether_portal); every viewpoint lies in the band, so ask for them here.
		local portal = rawget(_G, "grug_nether_portal")
		if portal and portal.ensure_hall_portal then portal.ensure_hall_portal() end
		return true, ("At %d,%d,%d."):format(stand.x, stand.y, stand.z)
	end,
})

if not AUTO then return end

-- ---- the automatic run ---------------------------------------------------------------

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
	local file = io.open(core.get_worldpath() .. "/r90mc_ack", "r")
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
-- Torches on the floor round a place (every 4 nodes), never within a cloud's reach.
local function light(centre, reach)
	local clouds = {}
	for _, g in ipairs(N.placements.gas or {}) do clouds[#clouds + 1] = g end
	local cells = core.find_nodes_in_area_under_air(p(centre.x - reach, centre.y - 7, centre.z - reach),
		p(centre.x + reach, centre.y + 7, centre.z + reach), {"grug_nether:brimstone"})
	local n = 0
	for _, c in ipairs(cells) do
		local ok = c.x % 4 == 0 and c.z % 4 == 0
		for _, g in ipairs(clouds) do
			local dx, dy, dz = c.x - g.pos.x, c.y - g.pos.y, c.z - g.pos.z
			if dx * dx + dy * dy + dz * dz <= (g.radius + 4) * (g.radius + 4) then ok = false end
		end
		if ok then
			core.set_node(p(c.x, c.y + 1, c.z), {name = "default:torch", param2 = 1})
			n = n + 1
		end
	end
	return n
end
local function go(player, stand, at)
	emerge(stand, 40)
	player:set_pos(p(stand.x, stand.y - 0.45, stand.z))
	look_at(player, stand, at)
end
local function first_live(pl)
	for _, o in ipairs(pl.live or {}) do
		local e = o:get_luaentity()
		if e and (e.health or 0) > 0 then return e end
	end
end
local function frames(ent)
	local range = ent.object:get_animation()
	return range and (range.x .. "-" .. range.y) or "?"
end

-- The phases each creature enters, as they happen (every step, in the probe).
local phase_log = {}
core.register_globalstep(function()
	for _, pl in ipairs(NP.places() or {}) do
		for _, o in ipairs(pl.live or {}) do
			local e = o:get_luaentity()
			local st = e and e.temp and (e.temp.grug_nm_cycle or e.temp.grug_nm_fuse)
			if st then
				local key = tostring(o)
				local row = phase_log[key]
				if not row then
					row = {name = e.name, seen = {}, last = nil}
					phase_log[key] = row
				end
				local phase = st.phase or "idle"
				if phase ~= row.last then
					row.seen[#row.seen + 1] = phase
					row.last = phase
				end
			end
		end
	end
end)

-- Where each spit is added (the worms' shots leave at their mouth, step 2: the rooted
-- bodies' handover), with its shooter's position and facing then.
local launches = {}
do
	local add_entity = core.add_entity
	core.add_entity = function(pos, name, ...)
		local obj = add_entity(pos, name, ...)
		if name == "grug_mobs:nether_spit" then
			local best, bd
			for _, o in ipairs(core.get_objects_inside_radius(pos, 4)) do
				local e = o:get_luaentity()
				if e and (e.name == "grug_mobs:nether_worm" or e.name == "grug_mobs:nether_worm_boss") then
					local d = vector.distance(o:get_pos(), pos)
					if not bd or d < bd then best, bd = e, d end
				end
			end
			if best then
				launches[#launches + 1] = {pos = vector.new(pos), name = best.name,
					from = vector.new(best.object:get_pos()), yaw = best.object:get_yaw() or 0,
					by = best, us = core.get_us_time()}
			end
		end
		return obj
	end
end
-- Whether the last launch of `name` left at its mouth (nether_cast.lua crown + lift),
-- and how far off it was.
local function at_mouth(name)
	local l
	for i = #launches, 1, -1 do
		if launches[i].name == name then l = launches[i]; break end
	end
	if not l then return false, -1 end
	local T = name == "grug_mobs:nether_worm" and C.SUTUREMAW or C.CRADLEBACK
	local c, s = math.cos(l.yaw), math.sin(l.yaw)
	local o = T.crown
	local want = {x = l.from.x + o.x * c - o.z * s, y = l.from.y + o.y + T.lift, z = l.from.z + o.x * s + o.z * c}
	local d = vector.distance(want, l.pos)
	return d < 0.05, d, l.pos.y - l.from.y
end

-- The watched creatures, every step: how far they ever stood from where the watch began
-- (a hop, a step), how far their facing was from their target's bearing, and how long a
-- one-shot clip showed its last frame before the next clip began (the server's
-- animation, object:get_animation; a step's granularity).
local watched = {}
local function watch(e)
	local pos = e.object:get_pos()
	local w = {e = e, home = vector.new(pos), dy = 0, dxz = 0, yaw = 0, yaw_n = 0, hold = 0}
	watched[#watched + 1] = w
	return w
end
local function angle(a)
	a = a % (2 * math.pi)
	return a > math.pi and 2 * math.pi - a or a
end
core.register_globalstep(function()
	local now = core.get_us_time() / 1e6
	for _, w in ipairs(watched) do
		local e = w.e
		local pos = e.object and e.object:get_pos()
		if pos and (e.health or 0) > 0 then
			w.dy = math.max(w.dy, math.abs(pos.y - w.home.y))
			w.dxz = math.max(w.dxz, math.sqrt((pos.x - w.home.x) ^ 2 + (pos.z - w.home.z) ^ 2))
			local target = e.temp and e.temp.grug_nm_target
			local tp = target and target:get_pos()
			if tp and e.name == "grug_mobs:nether_worm" then
				local want = math.atan2(-(tp.x - pos.x), tp.z - pos.z)
				w.yaw = math.max(w.yaw, angle((e.object:get_yaw() or 0) - want))
				w.yaw_n = w.yaw_n + 1
			end
			local range, speed, _, loop = e.object:get_animation()
			local key = range and (range.x .. "-" .. range.y)
			if key ~= w.key then
				if w.key and not w.loop and w.speed and w.speed > 0 then
					local hold = now - w.since - (w.y - w.x) / w.speed
					if hold > w.hold then w.hold, w.hold_clip = hold, w.key end
				end
				w.key, w.since, w.loop, w.speed = key, now, loop, speed
				w.x, w.y = range and range.x, range and range.y
			end
		end
	end
end)

-- The hits each player takes from a creature itself (her eggs and pools; a spit's hit
-- names the spit), and the warning lines shown.
local hits_by = {}
core.register_on_player_hpchange(function(player, change, reason)
	if change >= 0 or reason.type ~= "punch" or not reason.object then return end
	local ent = reason.object:get_luaentity()
	if ent and ent.name then
		hits_by[#hits_by + 1] = {name = player:get_player_name(), by = ent.name, us = core.get_us_time()}
	end
end, false)
local lines = {}
do
	local warning_line = grug_core.warning_line
	grug_core.warning_line = function(players, text)
		lines[#lines + 1] = text
		log("warning line %q to %d", text, #players)
		return warning_line(players, text)
	end
end
-- A dodge cancels the hit (the central modifier returns 0, no change is reported) and
-- shows "You dodge!": counted apart, as a hit that landed on the dice.
local dodges = {}
do
	local feed = grug_core.feed
	grug_core.feed = function(player, kind, text, key, ...)
		if key == "combat:dodge" and player:get_player_name() == NAME then
			dodges[#dodges + 1] = core.get_us_time()
		end
		return feed(player, kind, text, key, ...)
	end
end
local function hits_since(us, by)
	local n = 0
	for _, h in ipairs(hits_by) do
		if h.us >= us and h.by == by and h.name == NAME then n = n + 1 end
	end
	return n
end
local function dodges_since(us)
	local n = 0
	for _, d in ipairs(dodges) do if d >= us then n = n + 1 end end
	return n
end

-- Twice a second the player is healed: the run watches, it does not fight.
local heal_t = 0
core.register_globalstep(function(dtime)
	heal_t = heal_t + dtime
	if heal_t < 0.5 then return end
	heal_t = 0
	local player = player_ref()
	if player and player:get_hp() > 0 then player:set_hp(player:get_properties().hp_max) end
end)

local bursts = {}
grug_nether.gas.on_burst = function(cloud, _, hits)
	bursts[#bursts + 1] = {id = cloud.id, hits = hits}
	log("BURST %s hits %s", tostring(cloud.id), table.concat(hits, " "))
end

local function spawn_check(player)
	for _, kind in ipairs({"worm", "imp", "brood"}) do
		local stand, at, pl = viewpoint(kind)
		if check(stand ~= nil, "spawn: a place for " .. kind) then
			go(player, p(stand.x + 0, stand.y, stand.z), at)
			-- (a worm fills buried, its rim only: woken here so its clips play)
			if kind == "worm" then
				wait_for(function() return pl.rim ~= nil and pl.rim:get_pos() ~= nil or first_live(pl) ~= nil end, 20)
				NP.emerge(pl, true)
			end
			local filled = wait_for(function() return first_live(pl) ~= nil end, 20)
			local e = first_live(pl)
			check(filled and e ~= nil, ("spawn: %s filled at %s (%d live, %s)"):format(kind, pl.id,
				#pl.live, e and e.name or "-"))
			if e then
				wait(1)
				check(e.object:get_animation() ~= nil, ("spawn: %s plays frames %s"):format(kind, frames(e)))
			end
		end
	end
end

-- A homing spit in flight from `e` (grug_core's lock on it), or nil.
local function spit_of(e)
	local pos = e.object:get_pos()
	if not pos then return nil end
	for _, o in ipairs(core.get_objects_inside_radius(pos, 30)) do
		local s = o:get_luaentity()
		if s and s.name == "grug_mobs:nether_spit" and s._grug_lock and s._grug_source == e.object then
			return s
		end
	end
end

local function worm_run(player)
	-- the low part of a worm field (under the site's height) in the worm's sight, then
	-- three more cells in its sight round it, for the turns
	local e, pl, low
	local others = {}
	local tried = 0
	for _, cand_pl in ipairs(places_of("lurk")) do
		if low or tried >= 8 then break end
		tried = tried + 1
		local s = N.site(cand_pl.site)
		local f = N.walk_at(cand_pl.pos)
		local cands = {}
		for _, c in ipairs(f and flood(f, cand_pl.pos.x, cand_pl.pos.z, disc_of(cand_pl)) or {}) do
			local d = math.sqrt((c.x - cand_pl.pos.x) ^ 2 + (c.z - cand_pl.pos.z) ^ 2)
			if d >= 5 and d <= 12.5 then
				cands[#cands + 1] = {x = c.x, y = c.y, z = c.z, d = d}
			end
		end
		if #cands > 0 then
			go(player, cell_near(p(s.x, s.y, s.z)), p(cand_pl.pos.x, cand_pl.pos.y + 1, cand_pl.pos.z))
			-- (buried since LURK: brought out here, its emerge over)
			wait_for(function() return cand_pl.rim ~= nil or first_live(cand_pl) ~= nil end, 20)
			NP.emerge(cand_pl, true)
			wait_for(function() e = first_live(cand_pl); return e ~= nil end, 20)
			wait(C.SUTUREMAW.emerge + 0.2)
			if e then
				local wp = e.object:get_pos()
				table.sort(cands, function(a, b)
					if a.y ~= b.y then return a.y < b.y end
					return a.d > b.d
				end)
				others = {}
				for _, c in ipairs(cands) do
					local sy = surface(c.x, c.y, c.z)
					if sy and grug_mobs.nether_sees(p(wp.x, wp.y + 1.2, wp.z), p(c.x, sy + 1.4, c.z)) then
						local cell = {x = c.x, y = sy, z = c.z, row = c.y, d = c.d,
							a = math.atan2(c.z - wp.z, c.x - wp.x)}
						if not low and c.y <= s.y - 2 then
							low, pl = cell, cand_pl
						elseif #others < 3 then
							local apart = true
							for _, o in ipairs(others) do
								if angle(o.a - cell.a) < 0.6 then apart = false end
							end
							if apart then others[#others + 1] = cell end
						end
					end
				end
				if not low then e = nil end
			end
		end
	end
	if not check(low ~= nil and #others >= 2, ("worm: a cell under its site's height in a worm's sight " ..
			"and %d more round it (%d fields tried)"):format(#others, tried)) then
		return
	end
	local s = N.site(pl.site)
	local wp = e.object:get_pos()
	log("torches worm %d", light(p(s.x, s.y, s.z), 14))
	wait(SETTLE)
	local w = watch(e)
	local n0, h0 = #played, #spit_hits
	local seen0 = #((phase_log[tostring(e.object)] or {seen = {}}).seen)
	local function stand_at(c)
		player:set_pos(p(c.x, c.y + 0.05, c.z))
		look_at(player, p(c.x, c.y + 0.5, c.z), p(wp.x, wp.y + 1, wp.z))
	end
	stand_at(low)
	local t0 = core.get_us_time()
	-- (a shot every 8.2 s; it may have shot while the player stood at its site)
	local hit = wait_for(function() return #spit_hits > h0 end, 9)
	check(hit, ("worm: it takes the player %d rows under its site, %.1f nodes off, and its shot " ..
		"hits %.1f s later"):format(s.y - low.row, low.d, (core.get_us_time() - t0) / 1e6))
	local row = phase_log[tostring(e.object)]
	local warned = false
	for i = seen0 + 1, row and #row.seen or 0 do warned = warned or row.seen[i] == "warn" end
	check(not warned and #played_since(n0, "nether_spit_line") == 0 and e.temp.grug_telegraph ~= true,
		"worm: no warning: no warning phase, no line, no \"!!\"")
	local ok_m, off_m, up_m = at_mouth(e.name)
	check(ok_m, ("worm: the shot left at the rooted body's mouth (%.3f off, %.2f over the tread)"):format(
		off_m, up_m or 0))
	local props = e.object:get_properties()
	check(props.textures and props.textures[1] == "grug_mobs_nether_worm.png" and props.selectionbox and
		props.selectionbox[5] <= 1.25, ("worm: its skin and its box over the rooted body (%s, top %.2f)"):format(
		tostring(props.textures and props.textures[1]), props.selectionbox and props.selectionbox[5] or -1))
	-- it turns with the player as the player moves, during its rest
	local turned = 0
	for i, c in ipairs(others) do
		stand_at(c)
		wait(0.6)
		local pos = e.object:get_pos()
		local want = math.atan2(-(c.x - pos.x), c.z - pos.z)
		if angle((e.object:get_yaw() or 0) - want) < 0.1 then turned = turned + 1 end
		if i == #others then shot("worm_turned") end
	end
	check(turned == #others, ("worm: it turns to the player at each of %d spots round it"):format(#others))
	-- the next shot in flight: the player steps aside, the shot follows
	stand_at(low)
	local spit
	wait_for(function() spit = spit_of(e); return spit ~= nil end, 10)
	if check(spit ~= nil, "worm: a homing shot in flight (locked on the player)") then
		local h1 = #spit_hits
		local aside = others[1]
		player:set_pos(p(aside.x, aside.y + 0.05, aside.z))
		check(wait_for(function() return #spit_hits > h1 end, 3),
			"worm: the shot follows the player who stepped aside and hits")
	end
	-- after the shot's clip: the stand loop
	wait(1)
	local range, _, blend, loop = e.object:get_animation()
	check(range and range.x == 0 and range.y == 40 and loop == true and blend and blend > 0,
		("worm: back in its stand loop after the shot (%s, loop %s, blend %s)"):format(frames(e),
		tostring(loop), tostring(blend)))
	shot("worm_idle")
	-- the next shot, for the picture
	stand_at(low)
	wait_for(function() return spit_of(e) ~= nil end, 10)
	shot("worm_shot")
	wait(1.5)
	check(w.dy < 0.05 and w.dxz < 0.05, ("worm: it never moved over %.0f s of fight (largest " ..
		"rise %.3f, shift %.3f nodes)"):format((core.get_us_time() - t0) / 1e6, w.dy, w.dxz))
	check(w.yaw_n > 0 and w.yaw < 0.15, ("worm: turned to its target at every step (largest " ..
		"error %.3f rad over %d steps)"):format(w.yaw, w.yaw_n))
	check(w.hold < 0.25, ("worm: no clip holds its last frame (longest %.2f s, %s)"):format(w.hold,
		tostring(w.hold_clip)))
end

local function gas_run(player)
	local stand, at, pl = viewpoint("gas")
	if not check(stand ~= nil, "gas: a pack in a sulphur grotto") then return end
	local s = N.site(pl.site)
	go(player, p(s.x, s.y, s.z), at)
	log("torches gas %d", light(p(s.x, s.y, s.z), 12))
	wait(SETTLE)
	wait_for(function() return first_live(pl) ~= nil end, 20)
	go(player, stand, at)
	local fuse
	local n0 = #played
	local found = wait_for(function()
		for _, o in ipairs(pl.live) do
			local e = o:get_luaentity()
			if e and e.temp.grug_nm_fuse and e.temp.grug_nm_fuse.phase == "fuse" then fuse = e; return true end
		end
		return false
	end, 40)
	if not check(found, "gas: a Wickling in the cloud lights its fuse") then return end
	check(frames(fuse) == "79-119", "gas: the fuse plays fuse_warn 79-119")
	-- the burst's reach on the floor: every mark on the surface, inside the sphere
	local marks = played_since(n0, "nether_reach_mark")
	local fp = fuse.object:get_pos()
	local cloud = grug_nether.gas.clouds_at(fp)[1]
	local f = N.walk_at(fp)
	local ok_floor, ok_in, lo, hi = 0, 0, math.huge, -math.huge
	for _, m in ipairs(marks) do
		local c = m.caster
		local row = f and C.grid_feet(f, math.floor(c.x + 0.5), math.floor(c.z + 0.5))
		local sy = row and surface(c.x, row, c.z)
		if sy and math.abs(sy - (c.y - 0.15)) < 0.02 then ok_floor = ok_floor + 1 end
		if cloud and (c.x - cloud.x) ^ 2 + (c.z - cloud.z) ^ 2 + (c.y - 0.15 - cloud.y) ^ 2 <= cloud.r ^ 2 + 1e-6 then
			ok_in = ok_in + 1
		end
		lo, hi = math.min(lo, c.y), math.max(hi, c.y)
	end
	check(#marks >= 12 and ok_floor == #marks and ok_in == #marks, ("gas: %d reach marks, %d on " ..
		"the floor's surface, %d inside the burst; the floor under them spans %.1f rows"):format(
		#marks, ok_floor, ok_in, hi - lo))
	-- for the picture: three quarters of the way to one mark, looking across the cloud
	local m0 = marks[1] and marks[1].caster
	if m0 and cloud then
		local vx, vz = cloud.x + 0.75 * (m0.x - cloud.x), cloud.z + 0.75 * (m0.z - cloud.z)
		local row = f and C.grid_feet(f, math.floor(vx + 0.5), math.floor(vz + 0.5))
		local sy = row and surface(vx, row, vz)
		if sy then
			player:set_pos(p(vx, sy + 0.05, vz))
			look_at(player, p(vx, sy + 0.3, vz), p(2 * cloud.x - vx, sy - 0.6, 2 * cloud.z - vz))
		end
	else
		look_at(player, stand, fuse.object:get_pos())
	end
	local before = #bursts
	log("SHOT imp_fuse")
	local burst = wait_for(function() return #bursts > before end, 5)
	if check(burst, "gas: the cloud burst through grug_nether.gas") then
		local hits = table.concat(bursts[#bursts].hits, " ")
		check(hits:find("nether_imp", 1, true) == nil, "gas: the burst spares the pack (ruling 13; " .. hits .. ")")
		check(hits:find(NAME, 1, true) ~= nil, "gas: and the player in the cloud")
	end
	wait_for(function() return read_ack() == "imp_fuse" end, 60)
	shot("imp_after_burst")
end

-- The Cradleback from her target's view: the player in her left groove, three nodes down.
local function brood_run(player)
	local pl = places_of("boss")[1]
	if not check(pl ~= nil, "brood: her site") then return end
	local g = pl.grooves
	local lane1 = g.lanes[1].points
	local stand = cell_near(lane1[math.min(3, #lane1)] or pl.pos)
	local her = p(pl.pos.x, pl.pos.y + 1.5, pl.pos.z)
	go(player, stand, her)
	log("torches brood %d", light(pl.pos, 14))
	wait(SETTLE)
	local e
	wait_for(function() e = first_live(pl); return e ~= nil end, 20)
	if not check(e ~= nil, "brood: the Cradleback stands") then return end
	log("brood: grooves facing %d,%d, lengths %d %d %d", g.fx, g.fz,
		#g.lanes[1].points, #g.lanes[2].points, #g.lanes[3].points)
	local w = watch(e)
	local function phase() return e.temp.grug_nm_cycle and e.temp.grug_nm_cycle.phase end
	local function view()
		local sy = surface(stand.x, stand.y, stand.z) or (stand.y - 0.5)
		player:set_pos(p(stand.x, sy + 0.05, stand.z))
		look_at(player, p(stand.x, sy + 0.5, stand.z), her)
	end
	view()
	local seen0 = #((phase_log[tostring(e.object)] or {seen = {}}).seen)
	local lines0 = #lines
	-- her strike: the worm's homing shot, no warning, from her mouth
	local h_b = #spit_hits
	if check(wait_for(function() return spit_of(e) ~= nil end, 20), "brood: her homing shot") then
		check(wait_for(function() return #spit_hits > h_b end, 3), "brood: it hits the player")
		local ok_b, off_b, up_b = at_mouth(e.name)
		check(ok_b, ("brood: it left at her mouth (%.3f off, %.2f over the tread)"):format(off_b, up_b or 0))
		check(not e.temp.grug_telegraph, "brood: no warning before her shot")
		shot("brood_shot")
	end
	local us0
	if check(wait_for(function() return phase() == "clutch_warn" end, 40), "brood: her clutch") then
		us0 = core.get_us_time()
		local st = e.temp.grug_nm_cycle
		local lit = st.lit or {}
		check(lit[1] and lit[2] and not lit[3], "brood: it lights the player's groove and its neighbour, the far one dry")
		check(#lines > lines0 and lines[#lines]:find(NAME, 1, true) ~= nil,
			"brood: the warning line names the player (" .. tostring(lines[#lines]) .. ")")
		check(frames(e) == "200-224", "brood: clutch_warn plays 200-224")
		shot("brood_clutch")
	end
	if check(wait_for(function() return e.temp.grug_nm_cycle.eggs ~= nil end, 4), "brood: the eggs leave") then
		-- (taken while the run goes on: the eggs roll for 0.7 s)
		log("SHOT brood_eggs")
	end
	check(wait_for(function() return e.temp.grug_nm_cycle.pools ~= nil end, 3),
		"brood: the eggs crack into poison")
	local cracked = core.get_us_time()
	us0 = us0 or core.get_us_time()
	check(hits_since(us0, e.name) + dodges_since(us0) >= 1, ("brood: the eggs' sweep hit the player " ..
		"(%d hits, %d dodged)"):format(hits_since(us0, e.name), dodges_since(us0)))
	check(e.temp.grug_nm_cycle.pools and #e.temp.grug_nm_cycle.pools == 2, "brood: two pools of poison")
	-- the poison: standing in it at once (the last node of the player's groove), then
	-- looking back along the groove
	local far = lane1[#lane1]
	local sy = surface(far.x, far.fy or far.y, far.z) or far.y
	local us1 = core.get_us_time()
	local spot = p(far.x, sy + 0.05, far.z)
	player:set_pos(spot)
	wait(0.3)
	-- (counted while the poison lies: a slow server's steps make the waits longer)
	local us2 = core.get_us_time()
	local drift, gone = 0, nil
	for _ = 1, 80 do
		wait(0.1)
		drift = math.max(drift, vector.distance(player:get_pos(), spot))
		if not e.temp.grug_nm_cycle.pools then
			gone = core.get_us_time()
			break
		end
	end
	gone = gone or core.get_us_time()
	local held = (gone - us2) / 1e6
	local pool_hits = hits_since(us2, e.name)
	check(pool_hits >= math.floor(held) and pool_hits <= math.floor(held) + 1 and drift < 0.5,
		("brood: the poison hurts a player standing in it once a second and does not push him " ..
		"(%d hits in the %.1f s it lay after he stepped in, moved %.2f nodes)"):format(pool_hits, held, drift))
	local lay = (gone - cracked) / 1e6
	check(lay >= 4.5 and lay <= 5.8, ("brood: the poison's six ticks ran over %.1f s from the crack"):format(lay))
	look_at(player, p(far.x, sy + 0.5, far.z), her)
	shot("brood_pools")
	view()
	wait_for(function() return phase() == "spit" end, 30)
	local row = phase_log[tostring(e.object)]
	local seen = {}
	for i = seen0 + 1, row and #row.seen or 0 do seen[#seen + 1] = row.seen[i] end
	seen = table.concat(seen, ",")
	check(seen:find("spit,recover,clutch_warn,release,shoulder,rest,spit", 1, true) ~= nil,
		"brood: her cycle in order (" .. seen .. ")")
	check(w.dy < 0.05 and w.dxz < 0.05, ("brood: she never moved (largest rise %.3f, shift %.3f)"):format(
		w.dy, w.dxz))
	check(w.hold < 0.25, ("brood: no clip holds its last frame (longest %.2f s, %s)"):format(w.hold,
		tostring(w.hold_clip)))
end

local function live_of(pl)
	local out = {}
	for _, o in ipairs(pl.live or {}) do
		local e = o:get_luaentity()
		if e and (e.health or 0) > 0 then out[#out + 1] = e end
	end
	return out
end

-- A pack chases over the stairs of its place, then goes home across the relief.
local function stairs_run(player)
	local best
	for _, pl in ipairs(places_of("pack", function(q) return not grotto(q) end)) do
		local f = N.walk_at(pl.pos)
		if f then
			for _, c in ipairs(flood(f, pl.pos.x, pl.pos.z, disc_of(pl))) do
				local n, q = 0, c
				while q.from do n, q = n + 1, q.from end
				local dy = math.abs(c.y - pl.pos.y)
				if n >= 8 and n <= 18 and dy >= 3 and (not best or dy > best.dy) then
					best = {pl = pl, cell = c, dy = dy, n = n}
				end
			end
		end
		if best and best.dy >= 4 then break end
	end
	if not check(best ~= nil, "stairs: a pack place with a walk of 3 rows or more") then return end
	local pl = best.pl
	local path, q = {}, best.cell
	while q do table.insert(path, 1, q); q = q.from end
	local s = N.site(pl.site)
	local start = path[1]
	go(player, p(start.x + 0, start.y, start.z), path[#path])
	log("torches stairs %d", light(p(s.x, s.y, s.z), 14))
	wait(1)
	local ok_fill = wait_for(function() return #live_of(pl) > 0 end, 20)
	if not check(ok_fill, "stairs: the pack stands") then return end
	for _, e in ipairs(live_of(pl)) do e:do_attack(player, true) end
	wait(1.5)
	local lag = 0
	for i = 2, #path do
		local c = path[i]
		local sy = surface(c.x, c.y, c.z) or (c.y - 0.5)
		player:set_pos(p(c.x, sy + 0.05, c.z))
		wait(0.4)
		local nearest = math.huge
		for _, e in ipairs(live_of(pl)) do
			nearest = math.min(nearest, vector.distance(e.object:get_pos(), player:get_pos()))
		end
		lag = math.max(lag, nearest)
	end
	local fin = player:get_pos()
	local close = wait_for(function()
		for _, e in ipairs(live_of(pl)) do
			local ep = e.object:get_pos()
			if math.abs(ep.y - fin.y) <= 1.5 and vector.distance(ep, fin) <= 3 then return true end
		end
		return false
	end, 6)
	check(close, ("stairs: the pack followed %d nodes over %d rows of relief (farthest lag %.1f)"):format(
		#path - 1, best.dy, lag))
	look_at(player, p(fin.x, fin.y + 0.5, fin.z), live_of(pl)[1] and live_of(pl)[1].object:get_pos() or
		p(start.x, start.y, start.z))
	shot("stairs_chase")
	-- into the arrival hall: a creature never follows there (its reach), the pack goes home
	local hall = N.hall and N.hall.centre
	if not check(hall ~= nil, "stairs: the arrival hall") then return end
	player:set_pos(p(hall.x, hall.y, hall.z))
	local t0 = core.get_us_time()
	local home = wait_for(function()
		for _, e in ipairs(live_of(pl)) do
			local ep, hp = e.object:get_pos(), e._grug_home
			if e.attack or not hp or (ep.x - hp.x) ^ 2 + (ep.z - hp.z) ^ 2 > 16 or math.abs(ep.y - hp.y) > 1.5 then
				return false
			end
		end
		return true
	end, 30)
	local rows = 0
	for _, e in ipairs(live_of(pl)) do rows = math.max(rows, math.abs(e._grug_home.y - fin.y)) end
	check(home, ("stairs: the player stepped into the hall; the pack is home across %.0f rows (%.1f s)"):format(
		rows, (core.get_us_time() - t0) / 1e6))
end

-- A player's hit as the game deals it (a raw object punch from a player is input only:
-- mobs_redo's on_punch drops it, api.lua "raw player-punch veto"); an ability's punch
-- goes through the creature's on_punch like a swing.
local function ability_hit(player, e)
	return grug_core.deal_ability_damage(player, e.object, 40)
end

-- A worm whose every strike rock stops: a wall of probe nodes between it and a player who
-- hits it. It gives the player up after three tries, resets healed, voids their punches;
-- the wall gone and the give-up over, it shoots again.
local function blocked_run(player)
	local pl = places_of("lurk")[1]
	if not check(pl ~= nil, "blocked: a worm") then return end
	local s = N.site(pl.site)
	go(player, cell_near(p(s.x, s.y, s.z)), p(pl.pos.x, pl.pos.y + 1, pl.pos.z))
	local e
	-- (buried since LURK: brought out here, its emerge over)
	wait_for(function() return pl.rim ~= nil or first_live(pl) ~= nil end, 20)
	NP.emerge(pl, true)
	wait_for(function() e = first_live(pl); return e ~= nil end, 20)
	wait(C.SUTUREMAW.emerge + 0.2)
	if not check(e ~= nil, "blocked: the worm stands") then return end
	local wp = e.object:get_pos()
	local fy = math.floor(wp.y + 0.5)
	-- a cell at its level 5 to 8 nodes off
	local f = N.walk_at(pl.pos)
	local stand
	for _, c in ipairs(flood(f, pl.pos.x, pl.pos.z, disc_of(pl))) do
		local d = math.sqrt((c.x - wp.x) ^ 2 + (c.z - wp.z) ^ 2)
		if not stand and c.y == fy and d >= 5 and d <= 8 then stand = c end
	end
	if not check(stand ~= nil, "blocked: a cell at the worm's level") then return end
	local sy = surface(stand.x, stand.y, stand.z) or (stand.y - 0.5)
	player:set_pos(p(stand.x, sy + 0.05, stand.z))
	look_at(player, p(stand.x, sy + 0.5, stand.z), p(wp.x, wp.y + 1, wp.z))
	-- the wall: three nodes on, three wide, three high, only into air
	local dx, dz = stand.x - wp.x, stand.z - wp.z
	local d = math.sqrt(dx * dx + dz * dz)
	local cx, cz = wp.x + dx / d * 3, wp.z + dz / d * 3
	local wall = {}
	for ox = -1, 1 do
		for oz = -1, 1 do
			for oy = 0, 2 do
				local q = p(math.floor(cx + ox + 0.5), fy + oy, math.floor(cz + oz + 0.5))
				if core.get_node(q).name == "air" then
					core.set_node(q, {name = "grug_nether:brimstone"})
					wall[#wall + 1] = q
				end
			end
		end
	end
	log("blocked: %d wall nodes between the worm at %s and the player at %s", #wall,
		core.pos_to_string(wp, 1), core.pos_to_string(player:get_pos(), 1))
	-- a freshly filled worm takes its level's health on its first steps: let it settle
	wait(3)
	local seen0 = #((phase_log[tostring(e.object)] or {seen = {}}).seen)
	local hp_max = e.health
	ability_hit(player, e)
	local hit_hp = e.health
	local took = wait_for(function() return e.attack == player end, 2)
	check(took, ("blocked: the player's hit makes it the worm's target (health %s of %s)"):format(
		tostring(hit_hp), tostring(hp_max)))
	local t0 = core.get_us_time()
	local gave = wait_for(function()
		return e.attack == nil and grug_mobs.nether_given_up(e, player)
	end, 5)
	local row = phase_log[tostring(e.object)]
	local shot_at = false
	for i = seen0 + 1, row and #row.seen or 0 do shot_at = shot_at or row.seen[i] == "spit" end
	check(gave and not shot_at and e.health == hp_max, ("blocked: it gave the player up after %.1f s, " ..
		"no shot, health %s of %s"):format((core.get_us_time() - t0) / 1e6, tostring(e.health),
		tostring(hp_max)))
	ability_hit(player, e)
	wait(1)
	check(e.health == hp_max and e.attack == nil, "blocked: a punch from the given-up player does nothing")
	for _, q in ipairs(wall) do core.set_node(q, {name = "air"}) end
	wait(15)
	local h0 = #spit_hits
	ability_hit(player, e)
	local fired = wait_for(function()
		local st = e.temp.grug_nm_cycle
		return e.attack == player and st and st.phase == "spit"
	end, 5)
	check(fired, "blocked: the wall gone and the give-up over, a hit makes it shoot")
	wait_for(function() return #spit_hits > h0 end, 4)
	local hit = false
	for i = h0 + 1, #spit_hits do hit = hit or spit_hits[i] == NAME end
	check(hit, "blocked: and its shot hits the player")
end

local function chase_run(player)
	local best
	for _, link in ipairs(N.links()) do
		if link.path and #link.path >= 12 and (not best or #link.path < #best.path) then best = link end
	end
	if not check(best ~= nil, "chase: a link between two floors") then return end
	local path = best.path
	log("chase: link %s (%s) floor %d -> %d, %d cells", tostring(best.edge), best.kind,
		best.from.floor, best.to.floor, #path)
	local start = path[1]
	go(player, start, path[math.min(6, #path)])
	wait(2)
	local imp_pos = cell_near(p(start.x + 3, start.y, start.z))
	local object = grug_mobs.add_entity_unsaved(p(imp_pos.x, imp_pos.y - 0.5, imp_pos.z), "grug_mobs:nether_imp")
	local e = object and object:get_luaentity()
	if not check(e ~= nil, "chase: a Wickling without a leash") then return end
	e:do_attack(player, true)
	wait(1)
	-- a light hit every 3 s keeps it a fight (the ordinary 15 s pursuit rule ends a
	-- chase nobody hits)
	local function poke()
		e.object:punch(player, 1, {full_punch_interval = 1, damage_groups = {fleshy = 1}}, nil)
	end
	poke()
	local since = 0
	for i = 2, #path do
		local c = path[i]
		player:set_pos(p(c.x, c.y - 0.45, c.z))
		wait(0.3)
		since = since + 0.3
		if since >= 3 and e.object:get_pos() and vector.distance(e.object:get_pos(), player:get_pos()) <= 6 then
			poke()
			since = 0
		end
	end
	local fin = path[#path]
	local ok = wait_for(function()
		local ip = e.object:get_pos()
		return ip and math.abs(ip.y + 0.5 - fin.y) <= 2 and vector.distance(ip, player:get_pos()) <= 4
	end, 20)
	local ip = e.object:get_pos()
	log("chase: player at %d,%d,%d, Wickling at %s, state %s, gave up %s", fin.x, fin.y, fin.z,
		ip and core.pos_to_string(vector.round(ip)) or "gone", tostring(e.state),
		tostring(e.temp and e.temp.grug_gave_up ~= nil))
	check(ok, "chase: the Wickling followed over the link to the next floor")
	object:remove()
end

-- Each creature's whole step (the shared wrapper and its own), timed over the run.
local spent, calls = {}, {}
for _, name in ipairs({"grug_mobs:nether_worm", "grug_mobs:nether_imp", "grug_mobs:nether_worm_boss"}) do
	local proto = core.registered_entities[name]
	local base = proto.do_custom
	proto.do_custom = function(self, dtime, moveresult)
		local a = core.get_us_time()
		local r = base(self, dtime, moveresult)
		spent[name] = (spent[name] or 0) + core.get_us_time() - a
		calls[name] = (calls[name] or 0) + 1
		return r
	end
end

local function cost_run(player)
	local packs = places_of("pack")
	local pl = packs[1]
	if not pl then return end
	go(player, p(pl.pos.x + 9, pl.pos.y, pl.pos.z), pl.pos)
	wait(4)
	local t0 = core.get_us_time()
	for _ = 1, 200 do NP.visit(player) end
	local visit_us = (core.get_us_time() - t0) / 200
	wait(5)
	local near = C.near(C.index(NP.places(), 64), player:get_pos(), 48, 20)
	local live = 0
	for _, place in ipairs(near) do live = live + #place.live end
	log("cost: the pass %.1f us a visit (%d places, %d creatures in range); steps: %s",
		visit_us, #near, live,
		(function()
			local out = {}
			for name, us in pairs(spent) do
				out[#out + 1] = ("%s %.1f us x %d"):format(name:match(":(.+)$"), us / calls[name], calls[name])
			end
			table.sort(out)
			return table.concat(out, ", ")
		end)())
end

-- ---- Round 90 LURK: the buried worm and the clutch's aim -----------------------------

local W = C.SUTUREMAW
-- The probe's player as one the worms leave alone (no wake, no target) while it sets up.
local function calm(on)
	local privs = core.get_player_privs(NAME)
	privs.peaceful_player = on or nil
	core.set_player_privs(NAME, privs)
end
local function rim_up(pl) return pl.rim ~= nil and pl.rim:get_pos() ~= nil end
local function feet(c) return p(c.x, c.y + 0.05, c.z) end

local function lurk_run(player)
	-- a field of two with a cell 13 to 16 nodes from the first worm, one 7 to 10 and one 3.5
	-- to 5 (for the picture), all in its sight and past every other worm's wake
	local by = {}
	for _, pl in ipairs(places_of("lurk")) do
		by[pl.site] = by[pl.site] or {}
		table.insert(by[pl.site], pl)
	end
	calm(true)
	local fa, fb, far, near, close
	local tried = 0
	for _, pl in ipairs(places_of("lurk")) do
		local list = by[pl.site]
		if not fa and #list == 2 and tried < 10 then
			tried = tried + 1
			local other = list[1] == pl and list[2] or list[1]
			local s = N.site(pl.site)
			go(player, cell_near(p(s.x, s.y, s.z)), pl.home)
			wait(1)
			local f = N.walk_at(pl.pos)
			local eye = p(pl.home.x, pl.home.y + 1.2, pl.home.z)
			local cf, cn, cc
			for _, c in ipairs(f and flood(f, pl.pos.x, pl.pos.z, disc_of(pl)) or {}) do
				local sy = surface(c.x, c.y, c.z)
				if sy then
					local q = p(c.x, sy, c.z)
					local d = vector.distance(q, pl.home)
					local clear = true
					for _, o in ipairs(places_of("lurk")) do
						if o ~= pl and o.home and vector.distance(q, o.home) <= W.wake + 1 then clear = false end
					end
					if clear and grug_mobs.nether_sees(eye, p(q.x, q.y + 1.4, q.z)) then
						if d >= 13 and d <= 16 and not cf then cf = q end
						if d >= 7 and d <= 10 and not cn then cn = q end
						if d >= 3.5 and d <= 5 and not cc then cc = q end
					end
				end
			end
			if cf and cn and cc then fa, fb, far, near, close = pl, other, cf, cn, cc end
		end
	end
	if not check(fa ~= nil, ("lurk: a field of two with cells in its sight 13-16, 7-10 and 3.5-5 " ..
			"nodes off (%d fields tried)"):format(tried)) then
		calm(false)
		return
	end
	local s = N.site(fa.site)
	log("torches lurk %d", light(p(s.x, s.y, s.z), 16))
	wait(SETTLE)
	local rim = fa.rim
	check(rim_up(fa) and rim_up(fb) and first_live(fa) == nil and first_live(fb) == nil,
		"lurk: both worms of the field lie buried: their rims, no creature")
	if rim then
		local props = rim:get_properties()
		local ov = rim:get_bone_override("Haunch")
		check(props.pointable == false and props.static_save == false and ov and ov.position and
			math.abs(ov.position.vec.y + 10 * W.sunk) < 1e-6 and ov.scale and ov.scale.vec.y < 0.01,
			"lurk: the rim: not pointable, never saved, its body under the floor and shrunk")
		-- close by, as a player sees it by torchlight (the player still left alone)
		player:set_pos(feet(close))
		look_at(player, close, p(fa.home.x, fa.home.y + 0.1, fa.home.z))
		wait(1)
		local through = true
		for pointed in core.raycast(p(close.x, close.y + 1.5, close.z), p(fa.home.x, fa.home.y + 0.1, fa.home.z),
				true, false) do
			if pointed.type == "object" and pointed.ref == rim then through = false end
		end
		check(through, "lurk: an aim ray at the rim passes through it")
		shot("lurk_rim")
	end
	-- the pass's cost with the buried field in range
	local t0 = core.get_us_time()
	for _ = 1, 200 do NP.visit(player) end
	log("cost: the pass %.1f us a visit beside a buried field", (core.get_us_time() - t0) / 200)
	-- 13 to 16 nodes off in its sight: nothing
	player:set_pos(feet(far))
	look_at(player, far, p(fa.home.x, fa.home.y + 0.5, fa.home.z))
	calm(false)
	wait(3)
	check(rim_up(fa) and first_live(fa) == nil, ("lurk: %.1f nodes off in its sight it stays buried"):format(
		vector.distance(far, fa.home)))
	-- within its wake: the field breaks out
	local n0 = #launches
	local mid = p((fa.home.x + fb.home.x) / 2, (fa.home.y + fb.home.y) / 2 + 1, (fa.home.z + fb.home.z) / 2)
	player:set_pos(feet(near))
	look_at(player, near, p(fa.home.x, fa.home.y + 0.6, fa.home.z))
	local t1 = core.get_us_time()
	-- (LURK fix round 1) woken, its rim rises with the emerge clip: no creature yet, so no
	-- name tag, no health bar, nothing to point at or hurt, until the body is out
	local t_w
	wait_for(function() t_w = fa.waking; return t_w ~= nil end, 3)
	if not check(t_w ~= nil, ("lurk: %.1f nodes off in its sight it wakes (%.1f s after the player " ..
			"came)"):format(vector.distance(near, fa.home), (core.get_us_time() - t1) / 1e6)) then return end
	local through = true
	for pointed in core.raycast(p(near.x, near.y + 1.5, near.z), p(fa.home.x, fa.home.y + 0.6, fa.home.z),
			true, false) do
		if pointed.type == "object" and pointed.ref ~= player then through = false end
	end
	check(first_live(fa) == nil and through, "lurk: its body rising, no creature yet: nothing to point at")
	wait(0.35)
	shot("lurk_rise")
	local e
	wait_for(function() e = first_live(fa); return e ~= nil end, 3)
	local t_e = t_w
	if not check(e ~= nil, ("lurk: the body out, the worm takes the rim's place (%.2f s after the wake)"):format(
			(core.get_us_time() - t_w) / 1e6)) then return end
	local range = e.object:get_animation()
	-- (the frame the rim shows when the body is out: 80, a server step later 81 or 82)
	check(range and range.x >= 66 + W.rise * 20 and range.x <= 68 + W.rise * 20 and range.y == 94,
		"lurk: in the emerge clip's rest " .. frames(e))
	shot("lurk_emerge")
	-- (LURK fix round 1) the field's other worm breaks out with it only for a player it
	-- would take (within its reach, in its sight); else it stays buried, never rising
	local d_b = vector.distance(near, fb.home)
	local sees = d_b <= W.notice and grug_mobs.nether_sees(p(fb.home.x, fb.home.y + 1.2, fb.home.z),
		p(near.x, near.y + 1.4, near.z))
	local eb, rose_b = nil, false
	wait_for(function()
		rose_b = rose_b or fb.waking ~= nil
		eb = first_live(fb)
		return eb ~= nil
	end, 2)
	if sees then
		check(eb ~= nil, ("lurk: its field's other worm (%.1f nodes from the player, in its sight) breaks " ..
			"out with it"):format(d_b))
	else
		check(eb == nil and not rose_b, ("lurk: its field's other worm (%.1f nodes from the player, %s) " ..
			"would take nobody: it stays buried, never rising"):format(d_b,
			d_b > W.notice and "past its reach" or "out of its sight"))
	end
	wait_for(function()
		for i = n0 + 1, #launches do if launches[i].by == e then return true end end
		return false
	end, 6)
	local first
	for i = n0 + 1, #launches do
		if not first and launches[i].by == e then first = launches[i] end
	end
	check(first and (first.us - t_e) / 1e6 >= W.emerge - 0.1, ("lurk: its first shot %.2f s after it " ..
		"woke (its emerge %.2f s)"):format(first and (first.us - t_e) / 1e6 or -1, W.emerge))
	-- (from farther off, still in their reach: both in view)
	player:set_pos(feet(far))
	look_at(player, far, mid)
	wait(0.5)
	log("lurk: out at the field's picture: first %s, second %s (%.1f and %.1f nodes off)",
		tostring(first_live(fa) ~= nil), tostring(first_live(fb) ~= nil), vector.distance(far, fa.home),
		vector.distance(far, fb.home))
	shot("lurk_field")
	-- nobody they may take (the player made peaceful, standing where he stood: their blocks
	-- stay active): both go back under
	player:set_pos(feet(far))
	look_at(player, far, mid)
	calm(true)
	local back = wait_for(function()
		return rim_up(fa) and rim_up(fb) and first_live(fa) == nil and first_live(fb) == nil
	end, 14)
	check(back, "lurk: nobody to take, both went back under (their rims again)")
	wait(1)
	shot("lurk_back")
	calm(false)
end

local function clutch_run(player)
	local pl = places_of("boss")[1]
	if not check(pl ~= nil, "clutch: her site") then return end
	local her = p(pl.pos.x, pl.pos.y + 1.5, pl.pos.z)
	go(player, cell_near(p(pl.pos.x + 5, pl.pos.y, pl.pos.z)), her)
	log("torches clutch %d", light(pl.pos, 14))
	wait(SETTLE)
	local e
	wait_for(function() e = first_live(pl); return e ~= nil end, 20)
	if not check(e ~= nil, "clutch: the Cradleback stands") then return end
	local hp = e.object:get_pos()
	for _, sd in ipairs({{4, 0, "east"}, {0, -4, "north"}}) do
		local c = cell_near(p(hp.x + sd[1], hp.y + 0.5, hp.z + sd[2]))
		local sy = surface(c.x, c.y, c.z) or (c.y - 0.5)
		local spot = p(c.x, sy + 0.05, c.z)
		player:set_pos(spot)
		-- (looking down at the floor between them: her mouth and the marks of his groove)
		local floor_at = p(hp.x + (c.x - hp.x) * 0.35, sy, hp.z + (c.z - hp.z) * 0.35)
		look_at(player, p(c.x, sy + 0.5, c.z), floor_at)
		local since = core.get_us_time() / 1e6
		local st
		local ok = wait_for(function()
			st = e.temp.grug_nm_cycle
			return st and st.phase == "clutch_warn" and (st.since or 0) > since
		end, 25)
		if check(ok and st.aim ~= nil, "clutch: her clutch with the player " .. sd[3] .. " of her") then
			local us0 = core.get_us_time()
			local want = math.atan2(-(c.x - hp.x), c.z - hp.z)
			local _, lat = C.lane_frame(hp, st.aim.fx, st.aim.fz, player:get_pos())
			check(angle((e.object:get_yaw() or 0) - want) < 0.05 and st.lit and st.lit[2] and math.abs(lat) < 0.3,
				("clutch: %s of her: her mouth at him (%.3f rad off), his groove lit (lateral %.2f), the line " ..
				"%s"):format(sd[3], angle((e.object:get_yaw() or 0) - want), lat, tostring(lines[#lines])))
			shot("clutch_" .. sd[3])
			wait_for(function() return e.temp.grug_nm_cycle.pools ~= nil end, 4)
			check(hits_since(us0, e.name) + dodges_since(us0) >= 1, ("clutch: %s of her the sweep hit him " ..
				"(%d hits, %d dodged)"):format(sd[3], hits_since(us0, e.name), dodges_since(us0)))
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
	player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false, wielditem = false,
		breathbar = false, minimap = false, minimap_radar = false})
	if not check(N.ready and NP.places() ~= nil, "the layout and the places are ready") then
		log("shutdown")
		core.request_shutdown("probe done", false, 0)
		return
	end
	log("places %d", #NP.places())
	if part("spawn") then spawn_check(player) end
	if part("worm") then worm_run(player) end
	if part("gas") then gas_run(player) end
	if part("brood") then brood_run(player) end
	if part("stairs") then stairs_run(player) end
	if part("blocked") then blocked_run(player) end
	if part("chase") then chase_run(player) end
	if part("cost") then cost_run(player) end
	if part("lurk") then lurk_run(player) end
	if part("clutch") then clutch_run(player) end
	log("stats spawned %d deaths %d", NP.stats.spawned, NP.stats.deaths)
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
