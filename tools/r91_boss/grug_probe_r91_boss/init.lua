-- Disposable Round 91 BOSS engine probe (never shipped), staged by tools/r91_boss/capture.sh
-- through tools/luanti_headless.sh PROBE=. With r91bo_auto = true it drives Yokehorn's fight
-- (grug_mobs.yokehorn on the Tithe Altar's arena, grug_mobs.nether_altar) in this world's
-- altar hall with two real clients: grugcap1 (the roster, on the plateau) and grugcap2
-- (on the beach, outside the fight), and logs PASS / FAIL and measurements:
--   boot 1 (the shipped node, light 0): the altar's node and a few glowing floor cells
--           placed for this probe (the generator writes them once PLACES lands); the
--           summoning, the rise, the fight's start; a pour, the yoke and its furrow, a
--           payment and the window, the dive at 65 % with its floods, Bailiff and breach,
--           the foreclosure (grugcap1 turning a full circle on the crown, grugcap2 facing
--           the plateau from the beach: the design's 4.6 scan, the client mod bossscan
--           logs what each client receives), the kill and its settle, a second attempt and
--           its wipe; shots for the user from the plateau and the beach;
--   boot 2 (the lit variant: light_source LIT on the demonic lava, an override for this
--           boot only): the closure, a pour and the foreclosure again, with their shots,
--           the light's changed map blocks and the writer's step cost.
-- Every write of demonic lava in the arena is logged ("W <us> x y z 1|0") for the scan's
-- delays (tools/r91_boss/analyze.py); the writer's step (L.step) and the boss's step are
-- timed per window ("STEPS <window> ...").
local P = "[r91bo] "
local AUTO = core.settings:get_bool("r91bo_auto", false)
local SETTLE = tonumber(core.settings:get("r91bo_settle") or "") or 1.5
local LIT = 7
local N1, N2 = "grugcap1", "grugcap2"
local A = grug_mobs.nether_altar
local YK = grug_mobs.yokehorn
local Y = YK and YK.Y
local L = grug_nether.demonic_lava
local H = A and A.hall()
local WORLD = core.get_worldpath()
local PHASE_FILE = WORLD .. "/r91bo_phase"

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

-- Boot 2: the lit variant, for this boot only (the shipped node keeps light 0).
if PHASE == 2 and AUTO then
	core.override_item(L.NODE, {light_source = LIT})
end
if H then
	log("HALL %d %d %d %d %d", H.centre.x, H.centre.y, H.centre.z, H.axis.x, H.axis.z)
end

-- ---- measuring ------------------------------------------------------------------------

local box = H and H.box
local function in_box(pos)
	return box and pos.x >= box.min.x and pos.x <= box.max.x and pos.y >= box.min.y and
		pos.y <= box.max.y and pos.z >= box.min.z and pos.z <= box.max.z
end
-- every write of demonic lava (or its vanish) in the arena
local swap = core.swap_node
function core.swap_node(pos, node)
	local before = in_box(pos) and core.get_node(pos).name
	swap(pos, node)
	if before and (node.name == L.NODE) ~= (before == L.NODE) then
		log("W %d %d %d %d %d", core.get_us_time(), pos.x, pos.y, pos.z, node.name == L.NODE and 1 or 0)
	end
end
-- the writer's and the boss's step, per window
local window
local function timed(fn, key)
	return function(...)
		local t = core.get_us_time()
		local a, b = fn(...)
		if window then
			local list = window[key]
			list[#list + 1] = core.get_us_time() - t
		end
		return a, b
	end
end
L.step = timed(L.step, "lava")
core.register_on_mods_loaded(function()
	local proto = YK and core.registered_entities[YK.NAME]
	if proto then proto.do_custom = timed(proto.do_custom, "boss") end
end)
local function stats(list)
	if #list == 0 then return 0, 0, 0 end
	local s = {}
	for i, v in ipairs(list) do s[i] = v end
	table.sort(s)
	return #s, s[math.ceil(#s / 2)] / 1000, s[#s] / 1000
end
local function open_window(label)
	window = {label = label, lava = {}, boss = {}, t = core.get_us_time()}
end
local function close_window()
	if not window then return end
	local n, p50, mx = stats(window.lava)
	local bn, bp50, bmx = stats(window.boss)
	log("STEPS %s: %.1f s, writer %d steps p50 %.3f ms max %.3f ms; boss %d steps p50 %.3f ms max %.3f ms",
		window.label, (core.get_us_time() - window.t) / 1e6, n, p50, mx, bn, bp50, bmx)
	window = nil
end
-- the light round the arena: the map blocks with a cell whose light changed
local function light_grid()
	local g = {}
	local m = 8
	for x = box.min.x - m, box.max.x + m do
		for z = box.min.z - m, box.max.z + m do
			for y = H.centre.y - 1, H.centre.y + 10 do
				local l = core.get_node_light({x = x, y = y, z = z})
				if l then g[x .. "," .. y .. "," .. z] = l end
			end
		end
	end
	return g
end
local function changed_blocks(a, b)
	local blocks, cells = {}, 0
	for k, l in pairs(b) do
		if a[k] and a[k] ~= l then
			cells = cells + 1
			local x, y, z = k:match("^(-?%d+),(-?%d+),(-?%d+)$")
			blocks[math.floor(x / 16) .. "," .. math.floor(y / 16) .. "," .. math.floor(z / 16)] = true
		end
	end
	local n = 0
	for _ in pairs(blocks) do n = n + 1 end
	return n, cells
end

-- ---- the scenario's helpers (tools/r91_altar's probe) -----------------------------------

local function p(x, y, z) return {x = x, y = y, z = z} end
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
local function read_ack() return read_file(WORLD .. "/r91bo_ack") end
local function shot(who, name, from, to)
	local player = player_ref(who)
	player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false, wielditem = false,
		breathbar = false, minimap = false, minimap_radar = false, chat = false})
	look_at(player, from, to)
	wait(SETTLE)
	look_at(player, from, to)
	log("SHOT %s %s", who, name)
	wait_for(function() return read_ack() == name end, 60)
end
local function setup(player, race)
	if not grug_classes.get_class(player) then
		submit(player, "", {["race_" .. race] = race})
		submit(player, "", {class_warrior = "Warrior"})
		submit(player, "", {create_character = "Create"})
		wait(1)
		wait_for(function() return player:get_meta():get_string("grug_classes:arriving") == "" end, 180)
		wait(1)
	end
	core.close_formspec(player:get_player_name(), "")
	grug_xp.set_xp(player, grug_xp.xp_for_level(60))
	local groups = player:get_armor_groups()
	groups.immortal = 1 -- his swings land nothing; the skills' set_hp does (healed below)
	player:set_armor_groups(groups)
end
local function ready(name)
	local player = player_ref(name)
	return player and grug_core.world_preparation_status().ready and
		player:get_meta():get_string("grug_classes:arriving") == ""
end
local function right_click(player)
	player:set_wielded_item(ItemStack(A.COIN .. " 40"))
	local node = core.get_node(H.node)
	local def = core.registered_nodes[node.name]
	local out = def.on_rightclick(H.node, node, player, player:get_wielded_item(),
		{type = "node", under = H.node, above = H.node})
	player:set_wielded_item(out)
end
local function boss() local f = YK.fight() return f and f.boss:get_luaentity(), f end
local function fight_t() local f = YK.fight() return f and f.t0 and (L.now() - f.t0) or nil end
local function hold_all(f, keep)
	for _, s in ipairs({"sweep", "pour", "yoke", "collect"}) do
		if s ~= keep then f.last[s] = 1e9 end
	end
end
local function lava_count()
	return #core.find_nodes_in_area(box.min, box.max, {L.NODE})
end

-- the roster's player is healed every second (the probe watches the skills, not a death)
local HEAL = false
local heal_t = 0
core.register_globalstep(function(dtime)
	if not HEAL then return end
	heal_t = heal_t + dtime
	if heal_t < 1 then return end
	heal_t = 0
	local p1 = player_ref(N1)
	if p1 and p1:get_hp() > 0 then p1:set_hp(p1:get_properties().hp_max) end
end)

-- The plateau's glowing floor for the shots (about nine cells: the crown's centre, a ring,
-- the rim between the spokes; the generator's list once PLACES lands, H.glow).
local function place_glow()
	local cells = H.glow
	if not cells then
		cells = {}
		local function floor_cell(u, v, level) local c = at(u, v, level) c.y = c.y - 1 return c end
		cells[#cells + 1] = floor_cell(0, 0, 2)
		for _, a in ipairs({0, 90, 180, 270}) do
			local r = math.rad(a + 45)
			cells[#cells + 1] = floor_cell(math.floor(7 * math.cos(r) + 0.5), math.floor(7 * math.sin(r) + 0.5), 1)
		end
		for _, a in ipairs({20, 160, 200, 340}) do
			local r = math.rad(a)
			cells[#cells + 1] = floor_cell(math.floor(11 * math.cos(r) + 0.5), math.floor(11 * math.sin(r) + 0.5), 0)
		end
	end
	for _, c in ipairs(cells) do core.set_node(c, {name = "grug_nether:glowing_brimstone"}) end
	return #cells
end

-- ---- boot 1 ---------------------------------------------------------------------------

local CROWN
local function summon(p1, tag)
	right_click(p1)
	wait_for(function() return A.state() == "fight" end, A.WARNING + A.CLOSE_WAIT + 2)
	local b = boss()
	pass(A.state() == "fight" and b ~= nil, "%s the closure summons Yokehorn (state %s)", tag, A.state())
	return b
end

local function boot_one()
	local p1, p2 = player_ref(N1), player_ref(N2)
	setup(p1, "dwarf")
	setup(p2, "orc")
	local lo = {x = math.min(box.min.x, H.beach.x) - 16, y = H.centre.y - 12, z = math.min(box.min.z, H.beach.z) - 16}
	local hi = {x = math.max(box.max.x, H.beach.x) + 16, y = H.centre.y + 20, z = math.max(box.max.z, H.beach.z) + 16}
	emerge(lo, hi)
	CROWN = at(0, 0, 2)
	local BEACH = {x = H.beach.x, y = H.beach.y, z = H.beach.z}
	local VIEW = at(0, 0, 3)
	stand(p1, CROWN)
	stand(p2, BEACH)
	wait(2)
	local before = core.get_node_light(CROWN)
	core.set_node(H.node, {name = A.NODE, param2 = core.dir_to_facedir({x = H.axis.x, y = 0, z = H.axis.z})})
	local glow = place_glow()
	wait(1)
	log("light at the crown: %s without, %s with the altar and %d glowing floor cells", tostring(before),
		tostring(core.get_node_light(CROWN)), glow)
	HEAL = true

	-- the summoning
	open_window("closure")
	right_click(p1)
	wait_for(function() return A.state() ~= "summoning" end, A.WARNING + A.CLOSE_WAIT + 2)
	local b, f = boss()
	pass(A.state() == "fight" and b ~= nil and f.roster_n == 1, "the closure summons Yokehorn (roster %s)",
		f and f.roster_n or "-")
	shot(N2, "A_rise_beach", BEACH, at(17, 0, 2))
	close_window()
	wait_for(function() return f.t0 ~= nil end, 8)
	local bp = b.object:get_pos()
	local g = YK.geo()
	pass(f.t0 ~= nil and math.abs(bp.x - g.landing.x) < 1 and math.abs(bp.z - g.landing.z) < 1,
		"the rise and the surprise: he stands on the landing, the fight's clock runs")
	pass(p1:get_meta() ~= nil and grug_core.get_status(p1, "nether_sealed") ~= nil, "grugcap1 is Sealed")
	shot(N1, "A_yokehorn_plateau", CROWN, b.object:get_pos())

	-- a pour on grugcap1 (alone: 30 %), then its lava's flow
	hold_all(f, "pour")
	f.last.pour = fight_t() - 100
	open_window("pour")
	wait_for(function() return f.marks[N1] ~= nil end, 3)
	pass(f.marks[N1] ~= nil and grug_core.get_status(p1, "nether_pour") ~= nil, "the pour marks grugcap1")
	f.last.pour = 1e9
	shot(N2, "A_pour_mark_beach", BEACH, p1:get_pos())
	wait_for(function() return f.marks[N1] == nil end, Y.POUR_MARK + 2)
	local here = p1:get_pos()
	wait(0.6)
	local poured = lava_count()
	stand(p1, at(-4, 4, 1))
	pass(poured > 140, "the pour's lava flows (%d cells in the arena with the path's)", poured)
	shot(N1, "A_pour_lava_plateau", at(-4, 4, 1), here)
	shot(N2, "A_pour_lava_beach", BEACH, here)
	wait(L.FLOW_LIFE)
	close_window()

	-- the yoke toward grugcap1 across the crown, the furrow
	b.object:set_pos(at(-10, 0, 0))
	stand(p1, at(9, -2, 0))
	hold_all(f, "yoke")
	f.last.yoke = fight_t() - 100
	open_window("yoke")
	wait_for(function() return grug_mobs.kit_running(b) == "yoke" end, 3)
	wait(Y.YOKE_WINDUP + 1.6)
	local furrow = f.furrow or 0
	pass(furrow > 0, "the yoke's furrow: %d cells", furrow)
	shot(N2, "A_yoke_furrow_beach", BEACH, at(0, 0, 0))
	wait(Y.FURROW_LIFE)
	close_window()
	f.last.yoke = 1e9

	-- a payment of nine stacks beside the altar: the window
	YK.add_debt(N1, 9)
	local beside = at(10, 1, 0)
	stand(p1, beside)
	wait_for(function() return grug_mobs.kit_running(b) == "paid" end, 6)
	pass(grug_mobs.kit_running(b) == "paid" and (f.debt[N1] or 0) == 0, "the payment opens the window")
	shot(N1, "A_window_plateau", p1:get_pos(), b.object:get_pos())
	wait(Y.WINDOW_TIME)

	-- the dive at 65 %: floods, a Bailiff, the breach
	stand(p1, CROWN)
	b.health = b.hp_max * 0.64
	open_window("dive")
	wait_for(function() return f.hidden end, 6)
	wait(0.5)
	local bailiffs = 0
	for object in pairs(f.bailiffs) do if object:get_pos() then bailiffs = bailiffs + 1 end end
	pass(f.hidden and f.phase == 2 and bailiffs == Y.bailiff_wave(1, 0) and (f.flooded or 0) > 60,
		"the dive: hidden, phase %d, %d Bailiff(s), %d flooded cells", f.phase, bailiffs, f.flooded or 0)
	shot(N2, "A_dive_beach", BEACH, at(0, 0, 0))
	wait_for(function() return not f.hidden end, Y.DIVE_TIME + 2)
	pass(not f.hidden, "the breach")
	close_window()
	wait(2)

	-- the foreclosure: grugcap1 turns a full circle on the crown (the client scan)
	hold_all(f)
	stand(p1, CROWN)
	local light0 = light_grid()
	f.t0 = f.t0 - Y.FORECLOSE_AT
	open_window("foreclosure")
	wait_for(function() return f.foreclosed end, 3)
	local t = 0
	while t < Y.FORECLOSE_WINDUP + 2 * Y.FORECLOSE_STEP + 2 do
		local dt = coroutine.yield()
		t = t + dt
		local yaw = (t / 12) * 2 * math.pi
		p1:set_look_horizontal(yaw)
		p1:set_look_vertical(0.35)
	end
	-- every cell a roster player can stand on is lava by the crown's wave (review M1)
	local dry, ground = 0, {}
	for _, c in ipairs(H.plateau) do ground[#ground + 1] = c end
	for _, c in ipairs(H.landing) do ground[#ground + 1] = c end
	for _, sh in ipairs(H.shelves) do
		if sh.kind == "plateau" then for _, c in ipairs(sh.cells) do ground[#ground + 1] = c end end
	end
	for _, c in ipairs(ground) do
		if core.get_node(c).name ~= L.NODE and not (c.x == H.node.x and c.z == H.node.z) then dry = dry + 1 end
	end
	pass(dry == 0, "the foreclosure's last wave: %d of %d stand cells dry (shelves and landing included)",
		dry, #ground)
	local light1 = light_grid()
	local blocks, cells = changed_blocks(light0, light1)
	log("LIGHT foreclosure (light %d): %d map blocks with a changed light, %d cells", 0, blocks, cells)
	pass((f.foreclosure or 0) > 400, "the foreclosure fills the plateau (%d cells)", f.foreclosure or 0)
	close_window()
	shot(N2, "A_foreclosure_beach", BEACH, at(0, 0, 0))
	shot(N1, "A_foreclosure_plateau", CROWN, at(-10, 6, 0))

	-- the kill
	b.health = 50
	grug_core.deal_ability_damage(p1, b.object, 1000)
	wait(0.5)
	pass(A.state() == "clearing" and YK.fight() == nil, "the kill: state %s", A.state())
	wait_for(function() return A.state() == "idle" end, A.PATH_DRAIN + 4)
	local left = 0
	for _, object in ipairs(core.get_objects_inside_radius(H.centre, 30)) do
		local e = object:get_luaentity()
		if e and (e.name == YK.BAILIFF or e.name == YK.MARK) then left = left + 1 end
	end
	pass(A.state() == "idle" and lava_count() == 0 and left == 0,
		"after the kill: %s, %d lava cells, %d Bailiffs or rings left", A.state(), lava_count(), left)

	-- a second attempt, and its wipe (grugcap1 leaves the arena)
	stand(p1, CROWN)
	open_window("drain")
	local b2 = summon(p1, "the second attempt:")
	wait(Y.FIGHT_AT + 1)
	stand(p1, BEACH)
	wait_for(function() return A.state() ~= "fight" end, 4)
	local gone = wait_for(function() return not (b2 and b2.object:get_pos()) end, 5)
	pass(A.state() == "clearing" and gone, "the wipe: %s, the boss sank and went", A.state())
	wait_for(function() return A.state() == "idle" end, A.PATH_DRAIN + 4)
	pass(A.state() == "idle" and lava_count() == 0, "after the wipe: %s, %d lava cells", A.state(), lava_count())
	close_window()
	HEAL = false
	local file = io.open(PHASE_FILE, "w")
	file:write("2\n")
	file:close()
	log("shutdown")
	core.request_shutdown("probe boot 1 done", false, 0)
end

-- ---- boot 2: the lit variant ------------------------------------------------------------

local function boot_two()
	local p1, p2 = player_ref(N1), player_ref(N2)
	setup(p1, "dwarf")
	setup(p2, "orc")
	log("the demonic lava's light this boot: %d", core.registered_nodes[L.NODE].light_source or 0)
	CROWN = at(0, 0, 2)
	local BEACH = {x = H.beach.x, y = H.beach.y, z = H.beach.z}
	stand(p1, CROWN)
	stand(p2, BEACH)
	wait(3)
	HEAL = true
	local light0 = light_grid()
	open_window("closure (lit)")
	right_click(p1)
	wait_for(function() return A.state() ~= "summoning" end, A.WARNING + A.CLOSE_WAIT + 2)
	local b, f = boss()
	pass(A.state() == "fight" and b ~= nil, "lit: the closure summons Yokehorn")
	wait(1)
	close_window()
	local blocks, cells = changed_blocks(light0, light_grid())
	log("LIGHT path (light %d): %d map blocks with a changed light, %d cells", LIT, blocks, cells)
	shot(N2, "B_closure_lit_beach", BEACH, at(-30, 0, 0))
	wait_for(function() return f.t0 ~= nil end, 8)
	hold_all(f, "pour")
	f.last.pour = fight_t() - 100
	wait_for(function() return f.marks[N1] ~= nil end, 3)
	f.last.pour = 1e9
	wait_for(function() return f.marks[N1] == nil end, Y.POUR_MARK + 2)
	local here = p1:get_pos()
	wait(0.8)
	stand(p1, at(-4, 4, 1))
	shot(N1, "B_pour_lit_plateau", at(-4, 4, 1), here)
	wait(L.FLOW_LIFE)
	hold_all(f)
	stand(p1, CROWN)
	local l0 = light_grid()
	f.t0 = f.t0 - Y.FORECLOSE_AT
	open_window("foreclosure (lit)")
	wait_for(function() return f.foreclosed end, 3)
	local t = 0
	while t < Y.FORECLOSE_WINDUP + 2 * Y.FORECLOSE_STEP + 2 do
		local dt = coroutine.yield()
		t = t + dt
		p1:set_look_horizontal((t / 12) * 2 * math.pi)
		p1:set_look_vertical(0.35)
	end
	blocks, cells = changed_blocks(l0, light_grid())
	log("LIGHT foreclosure (light %d): %d map blocks with a changed light, %d cells", LIT, blocks, cells)
	close_window()
	shot(N2, "B_foreclosure_lit_beach", BEACH, at(0, 0, 0))
	shot(N1, "B_foreclosure_lit_plateau", CROWN, at(-10, 6, 0))
	open_window("drain (lit)")
	b.health = 50
	grug_core.deal_ability_damage(p1, b.object, 1000)
	wait_for(function() return A.state() == "idle" end, A.PATH_DRAIN + 5)
	close_window()
	pass(A.state() == "idle" and lava_count() == 0, "lit: the kill and the drain: %s, %d lava cells",
		A.state(), lava_count())
	HEAL = false
	log("shutdown")
	core.request_shutdown("probe boot 2 done", false, 0)
end

local function scenario()
	wait_for(function() return ready(N1) and ready(N2) end, 300)
	if not (H and YK) then
		log("no altar's hall or no Yokehorn")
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
			if not (player_ref(N1) and player_ref(N2)) then return end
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
