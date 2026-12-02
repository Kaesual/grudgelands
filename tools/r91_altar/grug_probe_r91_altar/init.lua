-- Disposable Round 91 ALTAR engine probe (never shipped), staged by tools/r91_altar/capture.sh
-- through tools/luanti_headless.sh PROBE=. With r91al_auto = true it drives the Tithe Altar's
-- arena (grug_mobs.nether_altar) in this world's altar hall (grug_mapgen.nether.altar) with
-- two real clients, grugcap1 (The Accord) and grugcap2 (The Throng), and logs PASS / FAIL:
--   boot 1: the altar's node at `altar.node` (the generator writes it since Round 91
--           PLACES; this probe sets it again, for a world of an earlier schema) and the light at the crown, the middle ring, the rim and
--           beside the altar, without and with it; two offerings in one server step; a
--           torch removed at the offering and one refused during the summoning; the
--           closure (the path's lava counted, the roster); grugcap2's logout ("KICK") and
--           rejoin on the plateau ("JOIN": on the beach in the join callback); the wipe by
--           grugcap1's death (the boss's clear, the plateau's lava now, the path's 10 s
--           later, the coins spent, idle); a kill of the stand-in boss (a wolf guarded by
--           A.guard: an outsider's punch does nothing, the roster's lands; the settle by
--           roster, the reward into a full inventory's queue, the lockout); a third
--           summoning and a shutdown in the middle of its fight;
--   boot 2: at the joins the open offering's refund and the queued reward (two gold items
--           at item level 70), no lava left in the arena, the altar idle.
-- It logs "SHOT <name>" when a view is ready (grugcap1's display) and waits for
-- <world>/r91al_ack.
local P = "[r91al] "
local AUTO = core.settings:get_bool("r91al_auto", false)
local SETTLE = tonumber(core.settings:get("r91al_settle") or "") or 4
local N1, N2 = "grugcap1", "grugcap2"
local A = grug_mobs.nether_altar
local H = A and A.hall()
local LAVA = "grug_nether:demonic_lava"
local WORLD = core.get_worldpath()
local PHASE_FILE = WORLD .. "/r91al_phase"

local function log(fmt, ...)
	core.log("action", P .. (select("#", ...) > 0 and fmt:format(...) or fmt))
end
local function pass(ok, fmt, ...)
	log("%s " .. fmt, ok and "PASS" or "FAIL", ...)
end
local function read_file(path)
	local file = io.open(path, "r")
	if not file then return "" end
	local text = file:read("*l") or ""
	file:close()
	return text
end
local PHASE = read_file(PHASE_FILE) == "2" and 2 or 1

local function p(x, y, z) return {x = x, y = y, z = z} end
-- world cell of hall coordinates (u along the axis from the beach toward the plateau, v
-- across, dy over the rim's feet row)
local function at(u, v, dy)
	return p(H.centre.x + u * H.axis.x - v * H.axis.z, H.centre.y + (dy or 0),
		H.centre.z + u * H.axis.z + v * H.axis.x)
end
local function stand(player, cell)
	if grug_core.cancel_dash then grug_core.cancel_dash(player) end
	player:set_pos({x = cell.x, y = cell.y - 0.45, z = cell.z})
end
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
local function player_ref(name) return core.get_player_by_name(name) end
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
local function count(player, item)
	local n = 0
	for _, list in pairs(player:get_inventory():get_lists()) do
		for _, stack in ipairs(list) do
			if stack:get_name() == item then n = n + stack:get_count() end
		end
	end
	return n
end
-- The gear items at item level 70 and gold quality in the inventory.
local function rewards(player)
	local n = 0
	for _, list in pairs(player:get_inventory():get_lists()) do
		for _, stack in ipairs(list) do
			local meta = stack:get_meta()
			if meta:get_int("grug_ilvl") == 70 and meta:get_int("grug_quality") == 3 then n = n + 1 end
		end
	end
	return n
end
local function lava_in_arena()
	local b = H.box
	return #core.find_nodes_in_area(b.min, b.max, {LAVA})
end
local function lava_split()
	local path, other = 0, 0
	local cols = {}
	for _, c in ipairs(H.path) do cols[c.x .. "," .. c.z] = true end
	for _, sh in ipairs(H.shelves) do
		if sh.kind == "path" then for _, c in ipairs(sh.cells) do cols[c.x .. "," .. c.z] = true end end
	end
	for _, q in ipairs(core.find_nodes_in_area(H.box.min, H.box.max, {LAVA})) do
		if cols[q.x .. "," .. q.z] then path = path + 1 else other = other + 1 end
	end
	return path, other
end
local function path_columns()
	local n, seen = 0, {}
	local function add(c)
		local k = c.x .. "," .. c.z
		if not seen[k] then seen[k], n = true, n + 1 end
	end
	for _, c in ipairs(H.path) do add(c) end
	for _, sh in ipairs(H.shelves) do if sh.kind == "path" then for _, c in ipairs(sh.cells) do add(c) end end end
	return n
end

-- The joins and leaves (this mod's callbacks run after the arena's).
local joins, left = {}, {}
core.register_on_joinplayer(function(player)
	local name = player:get_player_name()
	joins[name] = {pos = player:get_pos(), roster = A and A.roster()[name],
		coins = count(player, A and A.COIN or ""), rewards = rewards(player)}
	left[name] = nil
end)
core.register_on_leaveplayer(function(player) left[player:get_player_name()] = true end)

local function read_ack()
	return read_file(WORLD .. "/r91al_ack")
end
local function shot(name, player, from, to)
	player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false, wielditem = false,
		breathbar = false, minimap = false, minimap_radar = false, chat = false})
	look_at(player, from, to)
	wait(SETTLE)
	look_at(player, from, to)
	log("SHOT %s", name)
	wait_for(function() return read_ack() == name end, 60)
end
local function ask(verb, name)
	log("%s %s", verb, name)
end

-- The stand-in boss: a wolf at the landing, guarded, with the arena's id; removed by clear.
local summons, clears = 0, {}
local wolf
local WANT_WOLF = false
local function register_stand_in()
	A.guard("grug_mobs:wolf")
	-- (Round 91 BOSS: Yokehorn holds the hook since; the stand-in replaces him here)
	A.forget_boss()
	A.register_boss({
		summon = function()
			summons = summons + 1
			if not WANT_WOLF then return true end
			local c = H.landing[1]
			local object = grug_mobs.add_entity_unsaved({x = c.x, y = c.y, z = c.z}, "grug_mobs:wolf")
			local ent = object and object:get_luaentity()
			if ent then
				ent._grug_boss_id = A.BOSS_ID
				ent._grug_level = 70
				-- a stand-in that no punch of the probe kills: the settle reads its position
				ent.health, ent.hp_max = 100000, 100000
				wolf = object
			end
			return true
		end,
		clear = function(_, why)
			clears[#clears + 1] = why
			if wolf then wolf:remove() end
			wolf = nil
		end,
	})
end

local saved_groups = {}
local function setup(player, race)
	local name = player:get_player_name()
	if not grug_classes.get_class(player) then
		submit(player, "", {["race_" .. race] = race})
		submit(player, "", {class_warrior = "Warrior"})
		submit(player, "", {create_character = "Create"})
		wait(1)
		-- the arrival's own teleport comes first
		wait_for(function()
			return player:get_meta():get_string("grug_classes:arriving") == ""
		end, 180)
		wait(1)
	end
	core.close_formspec(name, "")
	grug_xp.set_xp(player, grug_xp.xp_for_level(60))
	local groups = player:get_armor_groups()
	groups.immortal = nil
	saved_groups[name] = groups
	local immortal = table.copy(groups)
	immortal.immortal = 1
	player:set_armor_groups(immortal)
end
local function kill(player)
	player:set_armor_groups(saved_groups[player:get_player_name()])
	player:set_hp(0)
end
local function give_coins(player, n)
	player:set_wielded_item(ItemStack(A.COIN .. " " .. n))
end
local function right_click(player)
	local node = core.get_node(H.node)
	local def = core.registered_nodes[node.name]
	local stack = player:get_wielded_item()
	local t = core.get_us_time()
	local out = def.on_rightclick(H.node, node, player, stack, {type = "node", under = H.node,
		above = H.node})
	local us = core.get_us_time() - t
	player:set_wielded_item(out)
	return out, us
end
local function ready(name)
	local player = player_ref(name)
	return player and grug_core.world_preparation_status().ready and
		player:get_meta():get_string("grug_classes:arriving") == ""
end

local function boot_one()
	local p1, p2 = player_ref(N1), player_ref(N2)
	setup(p1, "dwarf")
	setup(p2, "orc")
	local bx, bz = H.beach.x, H.beach.z
	local lo = {x = math.min(H.box.min.x, bx) - 16, y = H.centre.y - 12, z = math.min(H.box.min.z, bz) - 16}
	local hi = {x = math.max(H.box.max.x, bx) + 16, y = H.centre.y + 20, z = math.max(H.box.max.z, bz) + 16}
	local t0 = core.get_us_time()
	emerge(lo, hi)
	log("emerged the hall in %.1f s", (core.get_us_time() - t0) / 1e6)
	local CROWN, MIDDLE, RIM = at(0, 0, 2), at(-7, 0, 1), at(-12, 0, 0)
	local FRONT = at(10, 0, 0)
	stand(p1, CROWN)
	stand(p2, at(-2, 2, 2))
	wait(2)
	-- the light without and with the altar's node (the generator writes it once PLACES lands)
	local function lights()
		return ("crown %s, middle ring %s, rim %s, beside the altar %s, crown's edge toward it %s"):format(
			tostring(core.get_node_light(CROWN)), tostring(core.get_node_light(MIDDLE)),
			tostring(core.get_node_light(RIM)), tostring(core.get_node_light(FRONT)),
			tostring(core.get_node_light(at(5, 0, 2))))
	end
	local had = core.get_node(H.node).name
	log("light before the altar: %s (the altar's cell holds %s)", lights(), had)
	core.set_node(H.node, {name = A.NODE, param2 = core.dir_to_facedir({x = H.axis.x, y = 0, z = H.axis.z})})
	wait(1)
	log("light with the altar: %s", lights())
	-- the altar from the middle ring, four nodes in front of its slot
	local NEAR = at(7, 0, 1)
	stand(p1, NEAR)
	shot("altar", p1, NEAR, {x = H.node.x, y = H.node.y - 1, z = H.node.z})
	stand(p1, CROWN)
	register_stand_in()

	-- torches: one on the path, one on the plateau; both must go at the offering
	local t_path, t_plat = at(-30, -1, 0), at(3, 3, 2)
	core.set_node(t_path, {name = "default:torch", param2 = 1})
	core.set_node(t_plat, {name = "default:torch", param2 = 1})
	pass(core.get_node(t_path).name == "default:torch" and core.get_node(t_plat).name == "default:torch",
		"torches set on the path and the crown")

	-- two offerings in one server step
	give_coins(p1, 45)
	give_coins(p2, 40)
	local out1, us1 = right_click(p1)
	local out2 = right_click(p2)
	pass(out1:get_count() == 5 and out2:get_count() == 40 and A.state() == "summoning",
		"two offerings in one step: the first took 40 (left %d), the second kept %d, state %s (the offering's callback %.2f ms)",
		out1:get_count(), out2:get_count(), A.state(), us1 / 1000)
	pass(core.get_node(t_path).name == "air" and core.get_node(t_plat).name == "air",
		"the torches went at the offering")
	-- a torch placed during the summoning is refused
	p2:set_wielded_item(ItemStack("default:torch 5"))
	local cell = at(2, -3, 2)
	local stack = core.item_place_node(p2:get_wielded_item(), p2, {type = "node",
		under = {x = cell.x, y = cell.y - 1, z = cell.z}, above = cell})
	pass(stack:get_count() == 5 and core.get_node(cell).name == "air",
		"a torch during the summoning is refused (still %d in hand, the cell holds %s)",
		stack:get_count(), core.get_node(cell).name)
	p2:set_wielded_item(ItemStack(""))

	-- the closure
	wait_for(function() return A.state() ~= "summoning" end, A.WARNING + A.CLOSE_WAIT + 2)
	local path, other = lava_split()
	local roster = A.roster()
	pass(A.state() == "fight" and path == path_columns() and other == 0,
		"the closure: state %s, the path's lava %d of %d cells, elsewhere %d", A.state(), path,
		path_columns(), other)
	pass(roster[N1] == "in" and roster[N2] == "in", "the roster: %s %s, %s %s", N1,
		tostring(roster[N1]), N2, tostring(roster[N2]))
	shot("closure", p1, CROWN, at(-40, 0, 0))

	-- grugcap2 logs out and joins again on the plateau
	ask("KICK", N2)
	wait_for(function() return left[N2] end, 60)
	pass(A.roster()[N2] == nil, "a roster player's logout drops it from the roster")
	joins[N2] = nil
	ask("JOIN", N2)
	wait_for(function() return joins[N2] ~= nil end, 120)
	local j = joins[N2]
	local db = j and vector.distance(j.pos, {x = H.beach.x, y = H.beach.y - 0.45, z = H.beach.z}) or -1
	pass(j and db < 0.5 and j.roster == nil and A.state() == "fight",
		"the rejoin on the plateau is on the beach in the join callback (%.2f from the return point), not on the roster",
		db)
	wait_for(function() return ready(N2) end, 60)
	p2 = player_ref(N2)
	setup(p2, "orc")

	-- grugcap1 dies: the wipe
	local deaths = #clears
	kill(p1)
	wait_for(function() return A.state() ~= "fight" end, 5)
	local wpath, wother = lava_split()
	pass(A.state() == "clearing" and clears[deaths + 1] == "wipe" and
		grug_mobs.storage:get_string(A.OPEN_KEY) == "" and wother == 0 and wpath > 0,
		"the wipe: state %s, clear %s, open offering %q, plateau lava %d, path lava %d",
		A.state(), tostring(clears[deaths + 1]), grug_mobs.storage:get_string(A.OPEN_KEY), wother, wpath)
	wait_for(function() return A.state() == "idle" end, A.PATH_DRAIN + 3)
	pass(A.state() == "idle" and lava_in_arena() == 0, "after the wipe: %s, %d lava cells left",
		A.state(), lava_in_arena())
	p1:respawn()
	wait(2)
	setup(p1, "dwarf")

	-- a kill: grugcap1 on the crown, grugcap2 on the beach (an outsider)
	WANT_WOLF = true
	stand(p1, CROWN)
	stand(p2, {x = H.beach.x, y = H.beach.y, z = H.beach.z})
	give_coins(p1, 40)
	right_click(p1)
	wait_for(function() return A.state() == "fight" end, A.WARNING + A.CLOSE_WAIT + 2)
	pass(A.state() == "fight" and wolf ~= nil and A.roster()[N1] == "in" and A.roster()[N2] == nil,
		"the second attempt: state %s, the stand-in %s", A.state(), wolf and "came" or "missing")
	local ent = wolf and wolf:get_luaentity()
	if ent then
		-- a raw scripted punch is no hit in this game (mobs/api.lua's swing seam): the
		-- ability path, as a cast lands
		local h0 = ent.health
		grug_core.deal_ability_damage(p2, wolf, 50)
		local h1 = ent.health
		grug_core.deal_ability_damage(p1, wolf, 50)
		local h2 = ent.health
		pass(h1 == h0 and h2 < h1, "the guard: the outsider's punch %d -> %d, the roster's %d -> %d",
			h0, h1, h1, h2)
		-- grugcap1's inventory full: the reward goes into the loot queue
		local inv = p1:get_inventory()
		for i = 1, inv:get_size("main") do inv:set_stack("main", i, ItemStack("default:cobble 99")) end
		for listname, list in pairs(inv:get_lists()) do
			if listname ~= "main" and listname:find("bag") then
				for i = 1, #list do inv:set_stack(listname, i, ItemStack("default:cobble 99")) end
			end
		end
		local died = A.boss_died(ent)
		local queued = core.deserialize(p1:get_meta():get_string("grug_mobs:pending_boss_loot")) or {}
		local lock = p1:get_meta():get_int("grug_boss_lockout:" .. A.BOSS_ID) - os.time()
		pass(died and #queued == 2 and lock > 86000 and clears[#clears] == "kill" and
			grug_mobs.storage:get_string(A.OPEN_KEY) == "",
			"the kill: settled %s, %d items queued for a full inventory, lockout %d s, clear %s",
			tostring(died), #queued, lock, tostring(clears[#clears]))
		for i = 1, inv:get_size("main") do inv:set_stack("main", i, ItemStack("")) end
		for listname, list in pairs(inv:get_lists()) do
			if listname ~= "main" and listname:find("bag") then
				for i = 1, #list do inv:set_stack(listname, i, ItemStack("")) end
			end
		end
	end
	pass(wolf == nil, "the clear removed the stand-in")
	wait_for(function() return A.state() == "idle" end, A.PATH_DRAIN + 3)
	pass(A.state() == "idle" and lava_in_arena() == 0, "after the kill: %s, %d lava cells left",
		A.state(), lava_in_arena())

	-- a third summoning, and the server stops in the middle of its fight
	WANT_WOLF = false
	give_coins(p1, 40)
	right_click(p1)
	wait_for(function() return A.state() == "fight" end, A.WARNING + A.CLOSE_WAIT + 2)
	local rec = core.deserialize(grug_mobs.storage:get_string(A.OPEN_KEY))
	pass(A.state() == "fight" and rec and rec.offerer == N1 and count(p1, A.COIN) == 0,
		"the third attempt runs (open offering by %s), the server stops now with %d lava cells lying",
		rec and rec.offerer or "nobody", lava_in_arena())
	local file = io.open(PHASE_FILE, "w")
	file:write("2\n")
	file:close()
	log("shutdown")
	core.request_shutdown("probe boot 1 done", false, 0)
end

local function boot_two()
	local p1 = player_ref(N1)
	local j = joins[N1]
	pass(j and j.coins == A.PRICE, "the refund at the join after the restart: %s coins",
		j and tostring(j.coins) or "no join")
	pass(j and j.rewards == 2, "the queued reward at the join: %s gold items at item level 70",
		j and tostring(j.rewards) or "no join")
	pass(grug_mobs.storage:get_string(A.OPEN_KEY) == "" and
		grug_mobs.storage:get_string(A.REFUND_KEY .. N1) == "",
		"no open offering, nothing owed after the join")
	-- the sweep runs when a block is activated (LAVA's LBM); a block only loaded (far from
	-- every player, or read by find_nodes) keeps its lava: forceload the arena's blocks
	stand(p1, at(0, 0, 2))
	local before = lava_in_arena()
	local blocks = {}
	for bx = math.floor(H.box.min.x / 16), math.floor(H.box.max.x / 16) do
		for by = math.floor(H.box.min.y / 16), math.floor(H.box.max.y / 16) do
			for bz = math.floor(H.box.min.z / 16), math.floor(H.box.max.z / 16) do
				local q = {x = bx * 16, y = by * 16, z = bz * 16}
				if core.forceload_block(q, true) then blocks[#blocks + 1] = q end
			end
		end
	end
	wait(5)
	local saved = lava_in_arena()
	log("the arena after the restart: %d saved lava cells before its %d blocks were activated, %d after",
		before, #blocks, saved)
	for _, q in ipairs(blocks) do core.forceload_free_block(q, true) end
	pass(saved == 0 and A.state() == "idle", "after the restart: %d lava cells in the arena, altar %s",
		saved, A.state())
	log("shutdown")
	core.request_shutdown("probe boot 2 done", false, 0)
end

local function scenario()
	wait_for(function() return ready(N1) and ready(N2) end, 300)
	if not H then
		log("no altar's hall in the layout")
		log("shutdown")
		core.request_shutdown("probe done", false, 0)
		return
	end
	log("phase %d; the hall at %d,%d,%d along %s,%s", PHASE, H.centre.x, H.centre.y, H.centre.z,
		H.axis.x, H.axis.z)
	if PHASE == 1 then boot_one() else boot_two() end
end

if AUTO then
	core.register_globalstep(function(dtime)
		if not thread then
			if not (player_ref(N1) and (PHASE == 2 or player_ref(N2))) then return end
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
