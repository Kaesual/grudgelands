-- Round 89.2 lane FLINT portable test (LuaJIT): Flintback's fight (round89.2-plan.md §3
-- "The fights", §4 "FLINT, NEMM, DUE"). Loads the REAL grug_mobs/flintback.lua with the
-- REAL boss kit (boss_kit.lua), boss floor (boss_floor.lua), body table
-- (boss_bodies.lua), navigation cell test (mobs/grug_nav.lua, grug_obstacle.lua) and
-- mobs_redo's set_animation cut out of api.lua, on a fake engine that holds the REAL
-- built template of The Stilled Seam (its nodes by tools/building_templates/nodes.json,
-- as tools/r74_nav reads them). The Expedition's calls (boss_skills.lua, proven in
-- tools/r892_room) are recorders here. Checks:
--   B  the definition: the Seam Mantle's mesh, texture, sizes and boxes from the body
--      table, its clips, no gold tint, the stop gap, x6 health, the golem's attacks, no
--      elite wind-up, the two skills and the plan's two warning lines;
--   R  rockfall: the line to the players of his fight, the stamp, then one ring under
--      each of them and one on a cell of his floor at 45 %, radius 2, 1.5 s, held until
--      the rocks fall, a falling rock over each ring; a reset and a death in either
--      phase take the rings back and end the use; at step times 0.05 s and 0.5 s;
--   L  the roll in his court: first at 12 s, the line names the farthest player, the
--      rolled body as wide as the table's at his live scale, the travel on his floor and
--      in his room, a player on the line hit once at 60 % (expedition_hit), one beside
--      it not, then dazed; at step times 0.05 s and 0.5 s;
--   M  the roll's lines on the built court: from his marker and from his floor's four
--      corners toward eight sides (printed with their stops), and a sample of boss and
--      target cells; every point of every line tested again here: the whole body over
--      floor, no lava in a column under it, the middle on his floor, inside his room;
--   N  ruling 1: an ungeared Priest (0.8 of the pool) survives any one skill from full
--      health, levels 20 to 69 (printed, with two skills in a row);
--   Q  the 15 s rule (boss_floor.lua QUIET): a party that dodges every roll and leaves
--      every ring, his ordinary throws modelled every shot interval while he is not
--      held: the longest stretch without an attack, at 0.05 s and 0.5 s;
--   D  his death mid-skill: the use ends, the rings go back (expedition_clear), no
--      reset, no skill afterwards.
-- Usage (repo root): luajit tools/r892_flint/portable_test.lua [REPO]
-- Prints "R892 FLINT PORTABLE PASS checks=<n>" or raises.
local repo = arg and arg[1] or "."
local checks = 0
local function check(ok, label)
	checks = checks + 1
	if not ok then error("FAIL " .. label, 2) end
end
local function eq(a, b, label)
	check(a == b, label .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")")
end
local function near(a, b, eps, label)
	check(a ~= nil and math.abs(a - b) <= eps, label .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")")
end
local function read(path)
	local handle = assert(io.open(repo .. "/" .. path, "rb"))
	local text = handle:read("*a")
	handle:close()
	return text
end
local function cut(text, from, to, label)
	local a = text:find(from, 1, true)
	check(a ~= nil, label .. ": start anchor")
	local b, e = text:find(to, a, true)
	check(b ~= nil, label .. ": end anchor")
	return text:sub(a, e)
end
local floor, sqrt, abs, max, min = math.floor, math.sqrt, math.abs, math.max, math.min
math.randomseed(892)

function table.copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = table.copy(v) end
	return out
end

-- ---------------------------------------------------------------------------
-- The template and its nodes.
-- ---------------------------------------------------------------------------
local T = dofile(repo .. "/mods/PLAYER/grug_expeditions/template.lua")
local PR = dofile(repo .. "/tools/expedition_templates/proofs.lua")
local REG = PR.registry(repo)
local _, ffi = pcall(require, "ffi")
ffi.cdef[[int uncompress(uint8_t *dest, unsigned long *destLen, const uint8_t *src, unsigned long srcLen);]]
local zlib = ffi.load("z")
local function inflate(bytes)
	local out, size = ffi.new("uint8_t[?]", 8388608), ffi.new("unsigned long[1]", 8388608)
	assert(zlib.uncompress(out, size, bytes, #bytes) == 0)
	return ffi.string(out, size[0])
end
local tpl = T.parse(read("mods/PLAYER/grug_expeditions/templates/stilled_seam.exp"), inflate, "stilled_seam")
local SX, SY, SZ = tpl.size.x, tpl.size.y, tpl.size.z
local LAVA = {["default:lava_source"] = true, ["default:lava_flowing"] = true}
-- The template at the origin; outside it stone. `override` holds test changes.
local override = {}
local function wkey(x, y, z) return x .. "," .. y .. "," .. z end
local function name_at(x, y, z)
	local o = override[wkey(x, y, z)]
	if o then return o end
	if x < 0 or y < 0 or z < 0 or x >= SX or y >= SY or z >= SZ then return "default:stone" end
	return tpl.nodes[tpl.cells:byte(z * SY * SX + y * SX + x + 1) + 1]
end
local defs = {}

-- ---------------------------------------------------------------------------
-- The fake engine: the clock, core.after, players.
-- ---------------------------------------------------------------------------
local us = 1000000
local afters = {}
local function advance(seconds)
	us = us + floor(seconds * 1e6 + 0.5)
	local now = us / 1e6
	local keep = {}
	for _, a in ipairs(afters) do
		if a.at <= now + 1e-9 then a.fn(unpack(a.args)) else keep[#keep + 1] = a end
	end
	afters = keep
end
local function vec(x, y, z) return {x = x, y = y, z = z} end
vector = {new = function(x, y, z)
	if type(x) == "table" then return vec(x.x, x.y, x.z) end
	return vec(x, y, z)
end}
local players = {}
local registered = {}
core = {
	registered_nodes = setmetatable({}, {__index = function(_, name)
		if defs[name] == nil then
			local def = REG(name)
			defs[name] = {name = name, walkable = name ~= "air" and def.walkable ~= false,
				liquidtype = def.liquidtype, groups = def.groups or {}, damage_per_second = def.damage_per_second}
		end
		return defs[name]
	end}),
	registered_entities = registered,
	get_us_time = function() return us end,
	is_player = function(obj) return type(obj) == "table" and obj.is_player ~= nil end,
	get_player_by_name = function(name) return players[name] end,
	get_node_or_nil = function(pos)
		return {name = name_at(floor(pos.x + 0.5), floor(pos.y + 0.5), floor(pos.z + 0.5))}
	end,
	yaw_to_dir = function(yaw) return vec(-math.sin(yaw), 0, math.cos(yaw)) end,
	dir_to_yaw = function(dir) return -math.atan2(dir.x, dir.z) end,
	load_area = function() end,
	log = function() end,
	after = function(t, fn, ...) afters[#afters + 1] = {at = us / 1e6 + t, fn = fn, args = {...}} end,
}

local function new_player(name, cell)
	local p = {name = name, pos = vec(cell.x, cell.y - 0.5, cell.z), hp = 20}
	function p:is_player() return true end
	function p:get_player_name() return self.name end
	function p:get_pos() return vec(self.pos.x, self.pos.y, self.pos.z) end
	function p:get_hp() return self.hp end
	players[name] = p
	return p
end

-- ---------------------------------------------------------------------------
-- The real code, and the seams it leaves to the game.
-- ---------------------------------------------------------------------------
local O = dofile(repo .. "/mods/ENTITIES/mobs/grug_obstacle.lua")
local nav = dofile(repo .. "/mods/ENTITIES/mobs/grug_nav.lua")
nav.init({obstacle = O, max_jump = 4, max_drop = 6})
mobs = {grug_nav = nav, grug_obstacle = O, mob_class = {on_deactivate = function() end}}

local warned, played = {}, {}
grug_core = {mono_time = function() return us / 1e6 end}
grug_core.warning_line = function(list, text)
	local names = {}
	for _, p in ipairs(list) do names[#names + 1] = p:get_player_name() end
	table.sort(names)
	warned[#warned + 1] = {text = text, to = table.concat(names, ","), at = us / 1e6}
	return #list
end
grug_core.particles = {play = function(id, frame) played[#played + 1] = {id = id, frame = frame, at = us / 1e6} end}
local pushes = {}
grug_core.push_player = function(player, from, speed) pushes[#pushes + 1] = {player = player.name, speed = speed} end

local calls = {reset = 0, death = 0, attacked = 0}
grug_mobs = {}
grug_mobs.leash_reset = function() calls.reset = calls.reset + 1 end
grug_mobs.settle_mob_death = function() calls.death = calls.death + 1 return true end
grug_mobs.knockback_speed = function() return 9 end
grug_mobs.stamp_arrow_damage = function() end
dofile(repo .. "/mods/ENTITIES/grug_mobs/boss_floor.lua")
local F = grug_mobs.boss_floor
grug_mobs.boss_attacked = function() calls.attacked = calls.attacked + 1 end
dofile(repo .. "/mods/ENTITIES/grug_mobs/boss_kit.lua")
dofile(repo .. "/mods/ENTITIES/grug_mobs/boss_bodies.lua")
local body = grug_mobs.boss_bodies.flintback

-- mobs_redo's set_animation, cut out of api.lua (the kit's clip patch inside).
local mob_class = {}
do
	local env = setmetatable({random = math.random, core = core, mob_class = mob_class}, {__index = _G})
	local chunk = assert(loadstring(cut(read("mods/ENTITIES/mobs/api.lua"),
		"function mob_class:set_animation(anim, force)", "\nend\n", "set_animation"), "=set_animation"))
	setfenv(chunk, env)
	chunk()
end

-- The Expedition's calls (grug_expeditions/boss_skills.lua), recorded.
local fight = {}
local exp = {strikes = {}, cancelled = {}, hits = {}, cleared = 0}
grug_mobs.expedition_fight_players = function() return fight end
grug_mobs.expedition_strikes = function(self, spots, opts)
	local handle = {spots = spots, opts = opts, at = us / 1e6}
	exp.strikes[#exp.strikes + 1] = handle
	return handle
end
grug_mobs.expedition_cancel = function(handle) exp.cancelled[#exp.cancelled + 1] = handle end
grug_mobs.expedition_hit = function(self, player, share)
	exp.hits[#exp.hits + 1] = {name = player:get_player_name(), share = share}
	return true
end
grug_mobs.expedition_clear = function() exp.cleared = exp.cleared + 1 end
local A, Bp = tpl.places.boss_room_min, tpl.places.boss_room_max
local ROOM = {x0 = min(A.x, Bp.x), x1 = max(A.x, Bp.x), z0 = min(A.z, Bp.z), z1 = max(A.z, Bp.z),
	y0 = 0, y1 = SY - 1}
grug_mobs.expedition_boss_room = function() return ROOM end

-- Flintback's file, with the registry's seam.
local def
grug_mobs.register_mob = function(name, d)
	eq(name, "grug_mobs:flintback", "B the entity keeps its name")
	def = d
	registered[name] = {}
end
dofile(repo .. "/mods/ENTITIES/grug_mobs/flintback.lua")
local KIT = grug_mobs.boss_kits["grug_mobs:flintback"]
local text = read("mods/ENTITIES/grug_mobs/flintback.lua")
local function const(name) return tonumber(text:match("local " .. name .. " = ([%d%.]+)")) end

-- His marker and his floor: the real fill for his body at the elite size.
local MARK
for _, row in ipairs(tpl.encounters) do
	if row.tier == "boss" then MARK = row.pos end
end
check(MARK ~= nil, "the template has his marker")
local function boss_box(scale)
	local c = body.collisionbox
	local box = {}
	for i = 1, 6 do box[i] = c[i] * scale end
	return box
end
local function body_of(scale)
	local m = {_grug_cbox = O.physics_box(boss_box(scale), {}), initial_properties = {stepheight = 1.1},
		jump_height = 4, fear_height = 4}
	return nav.body(m)
end
local fillst = F.new({x = MARK.x, y = MARK.y - 0.5, z = MARK.z}, body_of(1.4), ROOM)
while not F.step(fillst, 400) do end
local CELLS = fillst.cells
grug_mobs.boss_floor_of = function() return CELLS end
local function decode(k)
	local x = floor(k / 4294967296)
	local rest = k - x * 4294967296
	local y = floor(rest / 65536)
	return x - 32768, y - 32768, rest - y * 65536 - 32768
end
local floor_list = {}
for k in pairs(CELLS) do
	local x, y, z = decode(k)
	floor_list[#floor_list + 1] = {x = x, y = y, z = z}
end
table.sort(floor_list, function(a, b) return a.x * 1000 + a.z < b.x * 1000 + b.z end)
check(#floor_list > 300, "his floor fill holds his court (" .. #floor_list .. " cells)")
local function on_floor(x, y, z) return CELLS[F.key(x, y, z)] == true end

-- ---------------------------------------------------------------------------
-- The boss: an entity table on the real prototype's fields, stepped as the game's
-- wrapper steps it (the elite wind-up is off for him, so telegraph.lua does nothing).
-- ---------------------------------------------------------------------------
local function new_boss(cell, scale)
	scale = scale or 1.4
	local b = {name = "grug_mobs:flintback", temp = {}, health = 1000, hp_max = 1000,
		state = "attack", reach = def.reach, rotate = 0, punch_timer = 0, timer = 0,
		_grug_tier = "elite", _grug_visual_scale = scale, _grug_boss_id = "expedition:test",
		animation = def.animation}
	b._grug_cbox = O.physics_box(boss_box(scale), b)
	setmetatable(b, {__index = function(_, k)
		local v = registered["grug_mobs:flintback"][k]
		if v ~= nil then return v end
		return mob_class[k]
	end})
	local o = {pos = vec(cell.x, cell.y - 0.5, cell.z), yaw = 0, v = vec(0, 0, 0), anims = {}, moves = {}}
	function o:get_pos() return self.removed == nil and vec(self.pos.x, self.pos.y, self.pos.z) or nil end
	function o:move_to(p) self.pos = vec(p.x, p.y, p.z) self.moves[#self.moves + 1] = vec(p.x, p.y, p.z) end
	function o:get_velocity() return vec(self.v.x, self.v.y, self.v.z) end
	function o:set_velocity(v) self.v = vec(v.x, v.y, v.z) end
	function o:get_yaw() return self.yaw end
	function o:set_yaw(y) self.yaw = y end
	function o:get_properties() return {collisionbox = b._grug_cbox} end
	function o:set_animation(range, speed, _, loop)
		self.anims[#self.anims + 1] = {x = range.x, y = range.y, speed = speed, loop = loop, at = us / 1e6}
	end
	b.object = o
	function b:update_tag() end
	return b
end
local function step(b, dt)
	advance(dt)
	return def.do_custom(b, dt)
end
local function reset_records()
	warned, played, pushes = {}, {}, {}
	exp = {strikes = {}, cancelled = {}, hits = {}, cleared = 0}
end
local function cell_at(x, z)
	-- the floor cell of his floor in column x, z (the highest), or nil
	local best
	for _, c in ipairs(floor_list) do
		if c.x == x and c.z == z and (not best or c.y > best.y) then best = c end
	end
	return best
end

-- ---------------------------------------------------------------------------
-- B. The definition.
-- ---------------------------------------------------------------------------
do
	eq(def.mesh, body.mesh, "B the Seam Mantle's mesh")
	eq(def.textures[1][1], body.textures[1], "B ...its texture")
	for i = 1, 6 do
		eq(def.collisionbox[i], body.collisionbox[i], "B the collision box " .. i)
		eq(def.selectionbox[i], body.selectionbox[i], "B the selection box " .. i)
	end
	check(def.selectionbox.rotate == true, "B the selection box turns with him")
	eq(def.visual_size.x, body.visual_size.x, "B the visual size")
	for _, k in ipairs({"stand", "walk", "run", "punch", "die"}) do
		eq(def.animation[k .. "_start"], body.animation[k .. "_start"], "B the " .. k .. " clip")
		eq(def.animation[k .. "_speed"], body.animation[k .. "_speed"], "B the " .. k .. " speed")
	end
	eq(def.animation.shoot_start, body.animation.punch_start, "B the throw plays the swing")
	eq(def.animation.die_loop, false, "B the death holds its last frame")
	local proto = registered["grug_mobs:flintback"]
	eq(proto._grug_no_tint, true, "B no gold tint (the user, 2026-11-29)")
	eq(proto._grug_stop_gap, const("STOP_GAP"), "B his stop gap on the prototype")
	eq(def._grug_hp_scale, 6, "B six times an elite's health (8 -> 6)")
	eq(def._grug_tier, "elite", "B an elite")
	check(def.attack_type == "dogshoot" and def.arrow == "grug_mobs:rock_entity" and def.reach == 3
		and def.shoot_interval == 3 and def.view_range == 16 and def.walk_chance == 0,
		"B the golem's attacks: rocks at range, melee when close, reach 3, view 16")
	eq(#def.drops, 0, "B he drops nothing: the reward room pays")
	eq(KIT.elite, false, "B the automatic elite wind-up is off")
	eq(#KIT.skills, 2, "B two skills")
	eq(KIT.skills[1].id, "rockfall", "B rockfall")
	eq(KIT.skills[2].id, "roll", "B the roll")
	check(text:find('"The dome groans above Flintback."', 1, true) ~= nil, "B rockfall's line (plan §3)")
	check(text:find('"Flintback curls up and turns toward %s."', 1, true) ~= nil, "B the roll's line (plan §3)")
	-- the clips the skills play are the table's
	local stamp, curl = body.clips.stamp, body.clips.curl
	check(KIT.skills[1].clip.x == stamp.frames.x and KIT.skills[1].clip.y == stamp.frames.y
		and KIT.skills[1].clip.speed == stamp.speed, "B rockfall's wind-up plays the stamp")
	check(KIT.skills[2].clip.x == curl.frames.x and KIT.skills[2].clip.y == curl.frames.y, "B the roll's plays the curl")
end

-- ---------------------------------------------------------------------------
-- R. Rockfall, alone (the roll pushed out of the way: its first use set late).
-- ---------------------------------------------------------------------------
local function rockfall_scene(dt, cut_how, cut_phase)
	reset_records()
	players = {}
	local tank = new_player("tank", cell_at(MARK.x + 3, MARK.z) or MARK)
	local heal = new_player("heal", cell_at(MARK.x - 5, MARK.z + 2) or MARK)
	local dps = new_player("dps", cell_at(MARK.x, MARK.z - 6) or MARK)
	fight = {dps, heal, tank}
	local b = new_boss(MARK)
	b.attack = tank
	-- The roll's first use far away: rockfall alone in this scene.
	b.temp.grug_kit = nil
	local held, t, t0 = {}, 0, us / 1e6
	local cut_done = false
	while t < 22 do
		local K0 = b.temp.grug_kit
		if K0 and K0.due and K0.due.roll and K0.due.roll < 100 then K0.due.roll = 1000 end
		local r = step(b, dt)
		t = t + dt
		local run = b.temp.grug_kit and b.temp.grug_kit.run
		held[#held + 1] = {t = t, held = r == false, id = run and run.skill.id, phase = run and run.phase}
		if cut_how and not cut_done and run and run.phase == cut_phase then
			cut_done = true
			if cut_how == "reset" then
				grug_mobs.leash_reset(b)
			else
				b.health, b.state = 0, "die"
				grug_mobs.settle_mob_death(b)
			end
		end
	end
	return b, held, t0, {tank = tank, heal = heal, dps = dps}
end
for _, dt in ipairs({0.05, 0.5}) do
	local b, held, t0, who = rockfall_scene(dt)
	local L = "R" .. dt .. " "
	eq(#warned, 1, L .. "one warning line")
	eq(warned[1].text, "The dome groans above Flintback.", L .. "the plan's line")
	eq(warned[1].to, "dps,heal,tank", L .. "...to the players of his fight")
	near(warned[1].at - t0, 18, dt + 1e-6, L .. "after 18 s of fight")
	eq(#exp.strikes, 1, L .. "one strike call for the whole skill")
	local h = exp.strikes[1]
	near(h.at - warned[1].at, 1, dt + 1e-6, L .. "the rings after the 1 s stamp")
	eq(#h.spots, 4, L .. "a ring under each of the three and one more")
	for i, name in ipairs({"dps", "heal", "tank"}) do
		local p = who[name].pos
		check(h.spots[i].x == p.x and h.spots[i].y == p.y and h.spots[i].z == p.z, L .. "a ring under " .. name)
	end
	local extra = h.spots[4]
	check(on_floor(extra.x, floor(extra.y + 0.55), extra.z) and extra.y == floor(extra.y + 0.55) - 0.5,
		L .. "the fourth on a cell of his floor, at its feet height")
	near(h.opts.share, 0.45, 1e-9, L .. "45 % of the pool")
	eq(h.opts.radius, 2, L .. "radius 2")
	eq(h.opts.delay, 1.5, L .. "the rocks 1.5 s later")
	-- held from the line to the rocks
	local first_held, last_held
	for _, e in ipairs(held) do
		if e.id == "rockfall" then
			check(e.held, L .. "held while rockfall runs")
			first_held = first_held or e.t
			last_held = e.t
		end
	end
	near(last_held - first_held, 2.5, 2 * dt + 1e-6, L .. "held for the stamp and the 1.5 s of the rings")
	-- the stamp's clip, then its release
	local anims = b.object.anims
	local stamp = body.clips.stamp
	local saw_stamp, saw_down = false, false
	for _, a in ipairs(anims) do
		if a.x == stamp.frames.x and a.y == stamp.frames.y then saw_stamp = true end
		if saw_stamp and a.x == body.animation.punch_start then saw_down = true end
	end
	check(saw_stamp and saw_down, L .. "he stamps: the rear-up, then the swing down")
	-- a rock over each ring, landing with the hit
	local rocks = 0
	for _, p in ipairs(played) do
		if p.id == "flintback_rockfall" then
			rocks = rocks + 1
			near(p.at + p.frame.time, h.at + 1.5, dt + 1e-6, L .. "the rock lands with the ring's hit")
		end
	end
	eq(rocks, 4, L .. "a rock over each ring")
	eq(#exp.cancelled, 0, L .. "nothing taken back in a whole use")
end
for _, how in ipairs({"reset", "death"}) do
	for _, phase in ipairs({"windup", "run"}) do
		local b = rockfall_scene(0.1, how, phase)
		local L = "R " .. how .. " in the " .. phase .. ": "
		eq(grug_mobs.kit_running(b), nil, L .. "no use runs after it")
		eq(exp.cleared, 1, L .. "the attempt's things taken back once (expedition_clear)")
		if phase == "run" then
			eq(#exp.cancelled, 1, L .. "the pending rings cancelled")
			eq(exp.cancelled[1], exp.strikes[1], L .. "...the use's own")
		else
			eq(#exp.strikes, 0, L .. "no ring was laid")
		end
	end
end
eq(calls.reset, 2, "D a death started no reset (only the two resets the scenes made)")

-- ---------------------------------------------------------------------------
-- L. The roll in his court.
-- ---------------------------------------------------------------------------
local function roll_scene(dt, scale)
	reset_records()
	players = {}
	local attacked0 = calls.attacked
	-- He stands at his marker; the farthest player across the court to the west.
	local b = new_boss(MARK, scale)
	local far_cell
	for _, c in ipairs(floor_list) do
		if c.z == MARK.z and c.x < MARK.x and (not far_cell or c.x < far_cell.x) then far_cell = c end
	end
	local on_line = cell_at(MARK.x - 5, MARK.z)
	local beside = cell_at(MARK.x - 7, MARK.z + 4)
	local far = new_player("far", far_cell)
	local mid = new_player("mid", on_line)
	local side = new_player("side", beside)
	fight = {far, mid, side}
	b.attack = mid
	local t, t0 = 0, us / 1e6
	local line, dazed_at, over_at, curl_started
	local max_off = 0
	while t < 20 do
		local r = step(b, dt)
		t = t + dt
		local run = b.temp.grug_kit and b.temp.grug_kit.run
		if run and run.skill.id == "roll" then
			curl_started = curl_started or t
			line = line or run.s.line
			if run.s.dazed then dazed_at = dazed_at or t end
			check(r == false, "L" .. dt .. " held through curl, travel and daze")
		elseif dazed_at and not over_at then
			over_at = t
		end
	end
	return b, {line = line, dazed_at = dazed_at, over_at = over_at, curl_started = curl_started, t0 = t0,
		far = far, mid = mid, side = side, attacked = calls.attacked - attacked0}
end
for _, dt in ipairs({0.05, 0.5}) do
	local b, R = roll_scene(dt)
	local L = "L" .. dt .. " "
	near(R.curl_started, 12, dt + 1e-6, L .. "the first roll after 12 s")
	eq(warned[1] and warned[1].text, "Flintback curls up and turns toward far.", L .. "the line names the farthest")
	eq(warned[1].to, "far,mid,side", L .. "...to the players of his fight")
	local line = R.line
	check(line.dir.x < -0.99, L .. "the line runs toward him (west)")
	check(line.length > 8, L .. "a long line across the court (" .. line.length .. ", " .. line.stop .. ")")
	-- the shown line: the kit's rails over the curl
	local rails = 0
	for _, p in ipairs(played) do if p.id == "boss_charge_line" then rails = rails + 1 end end
	check(rails >= 2, L .. "the line shown on the floor (" .. rails .. " stretches)")
	-- the travel: on his floor, in his room, along the line
	for _, p in ipairs(b.object.moves) do
		local cx, cz = floor(p.x + 0.5), floor(p.z + 0.5)
		local fy = floor(p.y + 0.55) -- he rides on the highest floor under him, his middle a step lower at most
		check(on_floor(cx, fy, cz) or on_floor(cx, fy - 1, cz), L .. "every travel point over his floor")
		check(cx >= ROOM.x0 and cx <= ROOM.x1 and cz >= ROOM.z0 and cz <= ROOM.z1, L .. "...in his room")
		near(p.z, line.start.z, 1e-6, L .. "...on the line")
	end
	near(#b.object.moves * dt, line.length / 10, dt + 1e-6, L .. "the travel at 10 nodes a second")
	-- the hits: the player on the line once at 60 %, the one beside it never
	local by = {}
	for _, h in ipairs(exp.hits) do
		by[h.name] = (by[h.name] or 0) + 1
		near(h.share, 0.60, 1e-9, L .. "the roll's hit is 60 % of the pool")
	end
	eq(by.mid, 1, L .. "the player on the line hit once")
	eq(by.side, nil, L .. "the player 4 nodes beside it not")
	eq(#pushes, by.far and 2 or 1, L .. "each player hit is thrown aside")
	check(R.attacked >= 1, L .. "the roll counts as his attack")
	-- the daze
	check(R.dazed_at and R.over_at and abs(R.over_at - R.dazed_at - 1.5) <= 2 * dt + 1e-6,
		L .. "dazed for 1.5 s")
	local dazed = body.clips.dazed
	local last = b.object.anims[#b.object.anims]
	local saw = false
	for _, a in ipairs(b.object.anims) do
		if a.x == dazed.frames.x and a.y == dazed.frames.y then saw = true end
	end
	check(saw, L .. "the dazed clip played")
end
-- The rolled body's width at his live size (the line's rails lie at half of it).
do
	local seen = {}
	for _, scale in ipairs({1.4, 1.0}) do
		roll_scene(0.1, scale)
		local rail
		for _, p in ipairs(played) do
			if p.id == "boss_charge_line" then rail = rail or p end
		end
		seen[scale] = abs(rail.frame.from.z - MARK.z)
	end
	near(seen[1.4], body.rolled.width * 1.4 / 2, 1e-6, "L the rails at the rolled body's edges, elite size (1.8 wide)")
	near(seen[1.0], body.rolled.width / 2, 1e-6, "L ...and at a smaller live size")
end

-- ---------------------------------------------------------------------------
-- M. The roll's lines on the built court.
-- ---------------------------------------------------------------------------
local SPEC = {width = body.rolled.width * 1.4, height = body.rolled.height * 1.4, max = const("ROLL_MAX")}
local cbody = {wades = false}
local function cellf(x, y, z) return nav.cell(cbody, x, y, z) end
local function line_from(c, dx, dz)
	local start = {x = c.x, y = c.y - 0.5, z = c.z}
	return grug_mobs.kit_find_line(start, {x = c.x + dx * 50, y = start.y, z = c.z + dz * 50}, SPEC, cellf,
		ROOM, CELLS)
end
-- Every point of a line, again: the whole body's columns, their floor within a node of
-- the level the line gives, no lava from the floor to his head, the middle on his floor.
local r = SPEC.width / 2
local function verify(line, label)
	local bad, floor_bad, lava_bad
	for i = 1, line.n do -- point 0 is where he stands, not part of the line
		local d = i * 0.25
		local cx, cz = line.start.x + line.dir.x * d, line.start.z + line.dir.z * d
		local level = line.levels[i]
		-- the body rides on the highest floor under it; its middle may stand a step lower
		local mx, mz = floor(cx + 0.5), floor(cz + 0.5)
		if not (on_floor(mx, level, mz) or on_floor(mx, level - 1, mz)) then floor_bad = floor_bad or d end
		if not (cx >= ROOM.x0 - 0.5 and cx <= ROOM.x1 + 0.5 and cz >= ROOM.z0 - 0.5 and cz <= ROOM.z1 + 0.5) then
			bad = bad or "out of his room at " .. d
		end
		for x = floor(cx - r + 0.5), floor(cx + r + 0.5) do
			for z = floor(cz - r + 0.5), floor(cz + r + 0.5) do
				local ex, ez = max(0, abs(cx - x) - 0.5), max(0, abs(cz - z) - 0.5)
				if ex * ex + ez * ez < r * r then
					for y = level - 2, level + 1 do -- a lower column's floor node up to his head
						if LAVA[name_at(x, y, z)] then lava_bad = lava_bad or d end
					end
				end
			end
		end
	end
	check(bad == nil and floor_bad == nil and lava_bad == nil, label .. ": on his floor, in his room, over no lava ("
		.. tostring(bad) .. "; off the floor at " .. tostring(floor_bad) .. "; lava at " .. tostring(lava_bad) .. ")")
end
-- A corner: the cell of his floor farthest into it (he stands against the walls
-- there), and the farthest from which he can roll at all (a line toward the court's
-- middle longer than nothing).
local corners, free = {}, {}
local mid_x, mid_z = (ROOM.x0 + ROOM.x1) / 2, (ROOM.z0 + ROOM.z1) / 2
for _, k in ipairs({{"NW", -1, 1}, {"NE", 1, 1}, {"SW", -1, -1}, {"SE", 1, -1}}) do
	local order = {}
	for _, c in ipairs(floor_list) do order[#order + 1] = {s = c.x * k[2] + c.z * k[3], c = c} end
	table.sort(order, function(a, b) return a.s > b.s end)
	corners[k[1]] = order[1]
	for _, o in ipairs(order) do
		local dx, dz = mid_x - o.c.x, mid_z - o.c.z
		local n = sqrt(dx * dx + dz * dz)
		if grug_mobs.kit_find_line({x = o.c.x, y = o.c.y - 0.5, z = o.c.z},
				{x = mid_x, y = o.c.y - 0.5, z = mid_z}, SPEC, cellf, ROOM, CELLS).length > 0 then
			free[k[1]] = o
			break
		end
	end
end
local DIRS = {{"E", 1, 0}, {"NE", 1, 1}, {"N", 0, 1}, {"NW", -1, 1}, {"W", -1, 0}, {"SW", -1, -1},
	{"S", 0, -1}, {"SE", 1, -1}}
print("  The roll's lines (nodes, stop), rolled body " .. string.format("%.2f", SPEC.width) .. " wide:")
local origins = {{"marker", cell_at(MARK.x, MARK.z) or {x = MARK.x, y = MARK.y, z = MARK.z}}}
for _, k in ipairs({"NW", "NE", "SW", "SE"}) do
	origins[#origins + 1] = {"corner " .. k, corners[k].c}
	origins[#origins + 1] = {"free " .. k, free[k].c}
end
local lava_stops = 0
for _, o in ipairs(origins) do
	local parts = {}
	for _, d in ipairs(DIRS) do
		local n = sqrt(d[2] * d[2] + d[3] * d[3])
		local line = line_from(o[2], d[2] / n, d[3] / n)
		verify(line, "M " .. o[1] .. " " .. d[1])
		if line.stop == "hazard" then lava_stops = lava_stops + 1 end
		parts[#parts + 1] = string.format("%s %.1f %s", d[1], line.length, line.stop)
	end
	print(string.format("    %-10s (%d,%d,%d): %s", o[1], o[2].x, o[2].y, o[2].z, table.concat(parts, "; ")))
end
-- A sample: he at a cell of his floor, the target at another; the line against the way.
do
	local n, reached, short, lengths, ratios = 0, 0, 0, {}, {}
	local stops = {}
	for _ = 1, 60 do
		local a = floor_list[math.random(#floor_list)]
		for _ = 1, 40 do
			local b = floor_list[math.random(#floor_list)]
			local dx, dz = b.x - a.x, b.z - a.z
			local dist = sqrt(dx * dx + dz * dz)
			if dist >= 6 then
				n = n + 1
				local line = line_from(a, dx / dist, dz / dist)
				verify(line, "M sample")
				lengths[#lengths + 1] = line.length
				local reach = min(line.length, dist) / dist
				ratios[#ratios + 1] = reach
				if line.length >= dist - 1 then reached = reached + 1 end
				if line.length < 3 then short = short + 1 end
				stops[line.stop] = (stops[line.stop] or 0) + 1
			end
		end
	end
	table.sort(lengths)
	table.sort(ratios)
	local stop_text = {}
	for k, v in pairs(stops) do stop_text[#stop_text + 1] = k .. " " .. v end
	table.sort(stop_text)
	print(string.format("  Sample of %d lines (boss and target cells of his floor, 6 nodes apart or more):"
		.. " median %.1f nodes, %d %% reach the target's place, %d %% stop within 3 nodes, the median"
		.. " line covers %d %% of the way; stops: %s", n, lengths[floor(#lengths / 2) + 1],
		floor(100 * reached / n + 0.5), floor(100 * short / n + 0.5),
		floor(100 * ratios[floor(#ratios / 2) + 1] + 0.5), table.concat(stop_text, ", ")))
	check(short / n < 0.5, "M most lines are not very short")
end
-- The lava the lines keep clear of: the court's lava cells at its floor's heights.
local lava_cells = {}
for x = ROOM.x0, ROOM.x1 do
	for z = ROOM.z0, ROOM.z1 do
		for y = 2, 8 do
			if LAVA[name_at(x, y, z)] and not LAVA[name_at(x, y + 1, z)] then
				lava_cells[#lava_cells + 1] = string.format("%d,%d,%d", x, y, z)
			end
		end
	end
end
check(#lava_cells >= 1, "M the court has lava for the lines to keep clear of")
-- The test bites: a line toward the lava with lava read as floor is refused.
do
	local lx, ly, lz = lava_cells[1]:match("(%d+),(%d+),(%d+)")
	lx, ly, lz = tonumber(lx), tonumber(ly), tonumber(lz)
	local blind = function(x, y, z)
		if LAVA[name_at(x, y, z)] then return false, true end
		return cellf(x, y, z)
	end
	local best
	for _, c in ipairs(floor_list) do
		local d = (c.x - lx) ^ 2 + (c.z - lz) ^ 2
		if d >= 9 and (not best or d < best.d) then best = {d = d, c = c} end
	end
	local L = grug_mobs.kit_find_line({x = best.c.x, y = best.c.y - 0.5, z = best.c.z}, {x = lx, y = ly, z = lz},
		SPEC, blind, ROOM, nil)
	local ok, err = pcall(verify, L, "M the lava-blind line")
	check(not ok and not tostring(err):find("lava at nil", 1, true),
		"M the line test finds lava under a line that crosses it (" .. tostring(err) .. ")")
	checks = checks - 1
end
print(string.format("  His floor: %d cells for his body (1.9 wide at the elite size); the court's lava cells at"
	.. " floor height %s; lines stopped by lava (hazard) from the origins above: %d",
	#floor_list, table.concat(lava_cells, " "), lava_stops))

-- ---------------------------------------------------------------------------
-- N. Ruling 1, by the numbers.
-- ---------------------------------------------------------------------------
do
	-- grug_core.base_pool (combat.lua), read from the file: the run level's neutral pool.
	local combat = read("mods/CORE/grug_core/combat.lua")
	local pool_src = cut(combat, "function grug_core.base_pool(level)", "\nend\n", "base_pool")
	local env = {grug_core = {}, math = math, tonumber = tonumber}
	local chunk = assert(loadstring(pool_src, "=base_pool"))
	setfenv(chunk, env)
	chunk()
	local pool = env.grug_core.base_pool
	local ROCK, ROLL = const("ROCKFALL_SHARE"), const("ROLL_SHARE")
	print("  Ruling 1 (an ungeared Priest: 0.8 of the pool, no armour; the hit as it reaches the traps' path):")
	for _, level in ipairs({20, 30, 40, 50, 60, 69}) do
		local p = pool(level)
		local priest = floor(0.8 * p + 0.5)
		local rock, roll = floor(ROCK * p + 0.5), floor(ROLL * p + 0.5)
		check(roll < priest and rock < priest, "N an ungeared Priest survives either skill at " .. level)
		print(string.format("    level %d: pool %d, Priest %d HP; a rock %d (%d %%), the roll %d (%d %%);"
			.. " roll then rock %d (%d %% of the Priest)", level, p, priest, rock, floor(100 * rock / priest + 0.5),
			roll, floor(100 * roll / priest + 0.5), rock + roll, floor(100 * (rock + roll) / priest + 0.5)))
	end
end

-- ---------------------------------------------------------------------------
-- Q. The 15 s rule: a party that dodges every roll and leaves every ring.
-- ---------------------------------------------------------------------------
local QUIET = tonumber(read("mods/ENTITIES/grug_mobs/boss_floor.lua"):match("local QUIET = (%d+)"))
eq(QUIET, 15, "Q the 15 s rule")
for _, dt in ipairs({0.05, 0.5}) do
	reset_records()
	players = {}
	local tank = new_player("tank", cell_at(MARK.x - 3, MARK.z))
	local heal = new_player("heal", cell_at(MARK.x - 8, MARK.z + 3))
	local dps = new_player("dps", cell_at(MARK.x - 9, MARK.z - 4))
	fight = {dps, heal, tank}
	local b = new_boss(MARK)
	b.attack = tank
	local t, last, quiet, attacks = 0, 0, 0, 0
	local shot = 0
	local rolls, falls = 0, 0
	local before = calls.attacked
	local seen_run, home
	while t < 300 do
		-- The dodge: when a roll's travel begins, everybody steps 4 nodes off its line,
		-- and back when it is over.
		local run = b.temp.grug_kit and b.temp.grug_kit.run
		if run and run.skill.id == "roll" and run.phase == "run" and run ~= seen_run then
			seen_run = run
			rolls = rolls + 1
			local L = run.s.line
			home = {}
			for _, p in ipairs(fight) do
				home[p] = vec(p.pos.x, p.pos.y, p.pos.z)
				p.pos.x, p.pos.z = p.pos.x - L.dir.z * 4, p.pos.z + L.dir.x * 4
			end
		elseif home and not (run and run.skill.id == "roll") then
			for p, at in pairs(home) do p.pos = at end
			home = nil
		end
		local r = step(b, dt)
		t = t + dt
		-- His ordinary throw, once a shot interval while the AI step runs (not held).
		if r ~= false then
			shot = shot + dt
			if shot >= def.shoot_interval then
				shot = 0
				calls.attacked = calls.attacked + 1
			end
		else
			shot = 0 -- the kit restarts the shot clock after a use (boss_kit.lua after_use)
		end
		if calls.attacked ~= before then
			before = calls.attacked
			attacks = attacks + 1
			quiet = max(quiet, t - last)
			last = t
		end
	end
	quiet = max(quiet, t - last)
	for _, h in ipairs(exp.strikes) do falls = falls + 1 end
	eq(#exp.hits, 0, "Q" .. dt .. " every roll dodged")
	check(rolls >= 10 and falls >= 12, "Q" .. dt .. " 300 s of skills (" .. rolls .. " rolls, " .. falls .. " rockfalls)")
	check(quiet < QUIET, string.format("Q%s never 15 s without an attack (longest %.1f s)", dt, quiet))
	print(string.format("  15 s rule, step %.2f s: %d rolls and %d rockfalls in 300 s, all missed; the longest"
		.. " stretch without an attack %.1f s", dt, rolls, falls, quiet))
end

-- ---------------------------------------------------------------------------
-- D. His death during the roll's travel.
-- ---------------------------------------------------------------------------
do
	reset_records()
	players = {}
	local far
	for _, c in ipairs(floor_list) do
		if c.z == MARK.z and c.x < MARK.x and (not far or c.x < far.x) then far = c end
	end
	local p = new_player("far", far)
	fight = {p}
	local b = new_boss(MARK)
	b.attack = p
	local resets = calls.reset
	local died
	for _ = 1, 400 do
		local r = step(b, 0.05)
		local run = b.temp.grug_kit and b.temp.grug_kit.run
		if not died and run and run.skill.id == "roll" and run.s.travelled and run.s.travelled > 1 then
			died = #b.object.moves
			b.health, b.state = 0, "die"
			grug_mobs.settle_mob_death(b)
		end
	end
	check(died ~= nil, "D he died while rolling")
	eq(#b.object.moves, died, "D the body stops where it died")
	eq(grug_mobs.kit_running(b), nil, "D no skill on the dying body")
	eq(exp.cleared, 1, "D the attempt's things taken back once")
	eq(calls.reset, resets, "D no reset started by it")
	eq(b.temp.grug_kit_clip, nil, "D his skill clip stopped (the death clip may play)")
end

print("R892 FLINT PORTABLE PASS checks=" .. checks)
