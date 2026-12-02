-- Round 89.2 lane NEMM portable test (LuaJIT): Auditor Nemm on his own body and kit
-- (round89.2-plan.md §3 "Auditor Nemm", §4 NEMM). Loads the REAL
-- grug_mobs/auditor_nemm.lua with the real boss_kit.lua, telegraph.lua and
-- boss_bodies.lua, mobs/api.lua's set_animation cut out (the clip lock), on a small
-- fake engine; the Expedition's calls (grug_expeditions boss_skills.lua, traps.lua:
-- ROOM's fixture proves them) are recorders here. Checks:
--   A  the definition: the Ledger Clerk's body from the table, no tint, the raider's
--      ranged numbers, the glowing brand for the arrow, HP x9, his court rules;
--   S  the skills' order at 0.1 s and 0.5 s steps: the marked spot every 12 s at his
--      target's spot (no line, no hold, its clip), the wage brand every 20 s (never on
--      his target, the user's line naming the carrier, 4 s, 3 nodes, 45 % / 25 %, held
--      for its 1.2 s wind-up only), one use at a time: no marked spot while a brand
--      lies; the shift change once at half health (the line, then two Buried Miners
--      at the two places), again after a reset;
--   W  the wage brand skipped with nobody but his target, cut when its carrier leaves
--      in the wind-up (the mark taken back), over when the carrier drops it later;
--   E  a reset, an evade and his death take back the pending spot, the mark and the
--      adds (expedition_clear) and nothing runs on the dying body; outside an
--      Expedition he fights without error;
--   K  the elite wind-up kept with today's numbers under the kit; the shot rhythm:
--      with only the marked spot firing, today's shots of two minutes (it keeps his
--      shot clock); with every skill, today's 2.5 s between skills (counts printed);
--   P  the template: the two places on the auditors' galleries, inside his court,
--      each a walk over the walk grid to his marker on the court floor;
--   R  ruling 1 with his numbers: no single skill kills an ungeared Priest from full
--      health at 40, 50, 60 or 69; what two in a row cost.
-- Usage (repo root): luajit tools/r892_nemm/portable_test.lua [REPO]
-- Prints "R892 NEMM PORTABLE PASS checks=<n>" or raises.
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
local function load_in(source, env, label)
	local chunk = assert(loadstring(source, "=" .. label))
	setfenv(chunk, setmetatable(env, {__index = _G}))
	return chunk()
end
local function deep(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = deep(v) end
	return out
end
local function same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not same(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end
math.randomseed(892)

-- ---------------------------------------------------------------------------
-- The fake engine: a clock with a core.after queue, players.
-- ---------------------------------------------------------------------------
local us = 1000000
local afters = {}
local function now() return us / 1e6 end
local function advance(seconds)
	us = us + math.floor(seconds * 1e6 + 0.5)
	local keep, due = {}, {}
	for _, a in ipairs(afters) do
		if a.at <= now() + 1e-9 then due[#due + 1] = a else keep[#keep + 1] = a end
	end
	afters = keep
	for _, a in ipairs(due) do a.fn(unpack(a.args)) end
end
local function vec(x, y, z) return {x = x, y = y, z = z} end
vector = {
	offset = function(a, x, y, z) return vec(a.x + x, a.y + y, a.z + z) end,
	distance = function(a, b)
		local x, y, z = a.x - b.x, a.y - b.y, a.z - b.z
		return math.sqrt(x * x + y * y + z * z)
	end,
}
local players = {}
local entities = {}
core = {
	registered_entities = entities,
	get_us_time = function() return us end,
	is_player = function(obj) return type(obj) == "table" and obj.is_player ~= nil and obj:is_player() end,
	get_player_by_name = function(name) return players[name] end,
	get_connected_players = function()
		local out = {}
		for _, p in pairs(players) do out[#out + 1] = p end
		return out
	end,
	line_of_sight = function() return true end,
	yaw_to_dir = function(yaw) return vec(-math.sin(yaw), 0, math.cos(yaw)) end,
	dir_to_yaw = function(dir) return -math.atan2(dir.x, dir.z) end,
	after = function(t, fn, ...) afters[#afters + 1] = {at = now() + t, fn = fn, args = {...}} end,
	log = function() end,
}
local function new_player(name, pos)
	local p = {name = name, pos = pos, hp = 20, punched = 0}
	function p:is_player() return true end
	function p:get_player_name() return self.name end
	function p:get_pos() return vec(self.pos.x, self.pos.y, self.pos.z) end
	function p:get_hp() return self.hp end
	function p:punch() self.punched = self.punched + 1 end
	players[name] = p
	return p
end

-- ---------------------------------------------------------------------------
-- The real code, the Expedition's calls as recorders.
-- ---------------------------------------------------------------------------
local lines = {}
grug_core = {
	mono_time = now,
	particles = {play = function() end},
	warning_line = function(list, text)
		local names = {}
		for _, p in ipairs(list) do names[#names + 1] = p:get_player_name() end
		table.sort(names)
		lines[#lines + 1] = {text = text, to = table.concat(names, ","), at = now()}
		return #names
	end,
}
grug_sounds = {play = function() end}
mobs = {grug_nav = {}, mob_class = {on_deactivate = function() end}}
local arrows, registered = {}, {}
grug_mobs = {
	tier_telegraphs = function(tier) return tier == "elite" end,
	root = function() end,
	leash_reset = function() end,
	settle_mob_death = function() end,
	boss_attacked = function() end,
	stamp_arrow_damage = function() end,
	register_simple_arrow = function(name, opts) arrows[name] = opts end,
	register_mob = function(name, def)
		registered[name] = def
		entities[name] = {}
	end,
}
dofile(repo .. "/mods/ENTITIES/grug_mobs/boss_bodies.lua")
dofile(repo .. "/mods/ENTITIES/grug_mobs/telegraph.lua")
dofile(repo .. "/mods/ENTITIES/grug_mobs/boss_kit.lua")
dofile(repo .. "/mods/ENTITIES/grug_mobs/auditor_nemm.lua")
local NAME = "grug_mobs:auditor_nemm"
local def = assert(registered[NAME], "Nemm is registered")
local body = grug_mobs.boss_bodies.auditor_nemm

-- The Expedition's answers (module guide "Boss skills"), recorded.
local rec
local fight
local function reset_rec()
	rec = {marks = {}, unmarks = 0, carried = {}, cancels = 0, adds = {}, clears = 0}
end
local EXPEDITION = {
	expedition_fight_players = function() return fight end,
	expedition_mark = function(_, pos)
		local h = {pos = pos, at = now()}
		rec.marks[#rec.marks + 1] = h
		return h
	end,
	expedition_unmark = function(h) if h then h.cancelled = true rec.unmarks = rec.unmarks + 1 end end,
	expedition_mark_player = function(_, player, opts)
		local h = {name = player:get_player_name(), opts = opts, at = now()}
		for _, other in ipairs(rec.carried) do
			if other.name == h.name and not other.over then return nil end
		end
		rec.carried[#rec.carried + 1] = h
		-- ROOM's pass bursts it at its time (a pass every 0.2 s).
		core.after(opts.time + 0.1, function()
			if not h.cancelled and not h.dropped then
				h.over, h.burst_at = true, now()
				if opts.landed then opts.landed(1) end
			end
		end)
		return h
	end,
	expedition_cancel = function(h) if h then h.cancelled = true rec.cancels = rec.cancels + 1 end end,
	expedition_add = function(_, mob, place, tier)
		rec.adds[#rec.adds + 1] = {mob = mob, place = place, tier = tier, at = now()}
		return {}
	end,
	expedition_clear = function() rec.clears = rec.clears + 1 end,
}
local function inside(on)
	for k, fn in pairs(EXPEDITION) do grug_mobs[k] = on and fn or nil end
end

-- mobs_redo's set_animation, cut out of api.lua (the kit's clip lock inside).
local anim_env = {random = math.random, core = core}
local mob_class = {}
anim_env.mob_class = mob_class
load_in(cut(read("mods/ENTITIES/mobs/api.lua"), "function mob_class:set_animation(anim, force)", "\nend\n",
	"set_animation"), anim_env, "set_animation")

-- ---------------------------------------------------------------------------
-- A. The definition.
-- ---------------------------------------------------------------------------
eq(def.mesh, body.mesh, "A the Ledger Clerk's mesh")
check(same(def.textures, {body.textures}), "A its atlas")
check(same(def.visual_size, body.visual_size), "A its size (the elite grows it to the draft's)")
check(same(def.collisionbox, body.collisionbox) and same(def.selectionbox, body.selectionbox), "A its boxes")
check(same(def.animation, body.animation), "A its animation table")
check(def.animation.shoot_start and def.animation.die_start, "A a shot and a death clip")
eq(entities[NAME]._grug_no_tint, true, "A no gold tint (the user, 2026-11-29)")
eq(def._grug_hp_scale, 9, "A x9 an elite's HP (plan §3; x14 before)")
local raider
do
	local saved = grug_mobs.register_mob
	grug_mobs.register_mob = function(name, d) if name == "grug_mobs:skeleton_raider" then raider = d end end
	dofile(repo .. "/mods/ENTITIES/grug_mobs/skeleton_raider.lua")
	grug_mobs.register_mob = saved
end
check(raider ~= nil and raider.description == "Skeleton Raider", "A the raider keeps his own file")
for _, key in ipairs({"reach", "attack_type", "attack_players", "group_attack", "pathfinding", "shoot_interval",
		"shoot_offset", "dogshoot_switch", "walk_velocity", "run_velocity", "_grug_soft_deaggro", "jump",
		"jump_height", "stepheight", "fear_height", "water_damage", "lava_damage", "light_damage",
		"_grug_voice", "arrow_override"}) do
	eq(def[key], raider[key], "A the raider's ranged fight: " .. key)
end
eq(def.view_range, 20, "A he sees the whole court")
eq(def.walk_chance, 0, "A he stands in his court")
eq(def.clock, "any", "A no clock")
eq(next(def.drops), nil, "A he drops nothing (the reward room pays)")
eq(def._grug_spawn_domains, nil, "A no spawn row")
eq(def.arrow, "grug_mobs:nemm_brand", "A he hurls a brand, no arrow")
local brand = arrows[def.arrow]
local raider_arrow = read("mods/ENTITIES/grug_mobs/skeleton_archer.lua")
check(brand and brand.texture:match("^grug_core_mote%.png") and io.open(repo ..
	"/mods/CORE/grug_core/textures/grug_core_mote.png", "rb") ~= nil, "A the brand is shipped art")
check(brand.glow and brand.glow > 0, "A it glows")
eq(brand.velocity, tonumber(raider_arrow:match("velocity = (%d+)")), "A the arrow's flight speed")
eq(brand.lifetime, tonumber(raider_arrow:match("lifetime = (%d+)")), "A the arrow's lifetime")
eq(brand.tail, nil, "A no particle trail (the catalogue's budget)")
local kit = grug_mobs.boss_kits[NAME]
check(kit and kit.elite and kit.elite ~= false, "A the elite wind-up kept")
local ids = {}
for _, skill in ipairs(kit.skills) do ids[#ids + 1] = skill.id end
eq(table.concat(ids, ","), "shift_change,marked_spot,wage_brand", "A his three skills")
local text = read("mods/ENTITIES/grug_mobs/auditor_nemm.lua")
eq(tonumber(text:match("local MARK_EVERY = (%d+)")), 12, "A the marked spot every 12 s, as since Round 72")

-- ---------------------------------------------------------------------------
-- The boss on the fake engine, stepped like init.lua's wrapper.
-- ---------------------------------------------------------------------------
local function new_boss(pos)
	local b = {name = NAME, temp = {}, health = 10000, hp_max = 10000, state = "attack", reach = 3,
		damage = 10, rotate = 0, punch_timer = 0, timer = 0, _grug_tier = "elite",
		_grug_cbox = deep(body.collisionbox), animation = deep(def.animation), attack_type = "dogshoot",
		shoot_interval = def.shoot_interval}
	setmetatable(b, {__index = mob_class})
	local o = {pos = vec(pos.x, pos.y, pos.z), yaw = 0, v = vec(0, 0, 0), anims = {}}
	function o:get_pos() return self.removed == nil and vec(self.pos.x, self.pos.y, self.pos.z) or nil end
	function o:get_velocity() return vec(self.v.x, self.v.y, self.v.z) end
	function o:set_velocity(v) self.v = vec(v.x, v.y, v.z) end
	function o:get_yaw() return self.yaw end
	function o:set_yaw(y) self.yaw = y end
	function o:get_properties() return {collisionbox = body.collisionbox} end
	function o:set_animation(range, speed, _, loop)
		self.anims[#self.anims + 1] = {x = range.x, y = range.y, speed = speed, loop = loop, at = now()}
	end
	function o:get_luaentity() return b end
	b.object = o
	function b:update_tag() end
	return b
end
-- One server step: telegraph_tick, the definition's do_custom (the kit), and then
-- mobs_redo's own step when not held, modelled for the shot clock: `timer` counts and
-- a shot leaves past the interval, never during the elite wind-up (api.lua do_states).
local function step(b, dt)
	advance(dt)
	if grug_mobs.tier_telegraphs(b._grug_tier) then grug_mobs.telegraph_tick(b, dt) end
	local r = def.do_custom(b, dt)
	if r ~= false then
		b.timer = b.timer + dt
		if b.timer > b.shoot_interval and not b.temp.grug_tg_left then
			b.timer = 0
			b.shots = (b.shots or 0) + 1
			b:set_animation("shoot")
		end
	end
	return r
end
local function clip_on(b, clip)
	local c = b.temp.grug_kit_clip
	return c ~= nil and c.x == clip.frames.x and c.y == clip.frames.y
end

-- ---------------------------------------------------------------------------
-- S. The skills' order and their parts, at two step times.
-- ---------------------------------------------------------------------------
inside(true)
local tank = new_player("tank", vec(0, 0, 12))
local healer = new_player("healer", vec(8, 0, 10))
local mage = new_player("mage", vec(-8, 0, 10))
local rogue = new_player("rogue", vec(0, 0, -12))
for _, dt in ipairs({0.1, 0.5}) do
	reset_rec()
	lines = {}
	fight = {healer, mage, rogue, tank}
	local b = new_boss(vec(0, 0, 0))
	b.attack = tank
	local t0 = now()
	local runs, held, overlap = {}, {}, false
	local prev
	local wage_held, wage_free, mark_held, shift_held = 0, 0, 0, 0
	local wage_clip, mark_clip, shift_clip = 0, 0, 0
	for _ = 1, math.floor(90 / dt + 0.5) do
		local t = now() - t0
		if t >= 50 and b.health > 6000 then b.health = 4900 end -- under half at 50 s
		local r = step(b, dt)
		local running = grug_mobs.kit_running(b)
		if prev and running and prev ~= running then overlap = true end
		if running and running ~= prev then runs[#runs + 1] = {id = running, at = now() - t0} end
		prev = running
		if running == "wage_brand" then
			if r == false then wage_held = wage_held + 1 else wage_free = wage_free + 1 end
			if clip_on(b, body.clips.wage_brand) then wage_clip = wage_clip + 1 end
		elseif running == "marked_spot" then
			if r == false then mark_held = mark_held + 1 end
			if clip_on(b, body.clips.marked_spot) then mark_clip = mark_clip + 1 end
		elseif running == "shift_change" then
			if r == false then shift_held = shift_held + 1 end
			if clip_on(b, body.clips.shift_change) then shift_clip = shift_clip + 1 end
		end
		held[#held + 1] = r == false
	end
	local L = "S" .. dt .. " "
	local tol = dt + 1e-6
	check(not overlap, L .. "one use at a time")
	-- The first uses: the marked spot at 12 s, the brand at 20 s.
	eq(runs[1].id, "marked_spot", L .. "first the marked spot")
	near(runs[1].at, 12, tol, L .. "after 12 s of fight")
	eq(runs[2].id, "wage_brand", L .. "then the wage brand")
	near(runs[2].at, 20, tol, L .. "after 20 s")
	-- The marked spot: his target's position, no line, no hold, its clip.
	check(#rec.marks >= 5, L .. "a marked spot every 12 s or so: " .. #rec.marks)
	for _, m in ipairs(rec.marks) do
		check(m.pos.x == tank.pos.x and m.pos.z == tank.pos.z, L .. "at his target's spot")
	end
	eq(mark_held, 0, L .. "he never holds for the marked spot")
	check(mark_clip > 0, L .. "its clip plays")
	-- The wage brand: never his target, the user's line naming the carrier to the fight.
	check(#rec.carried >= 3, L .. "a brand every 20 s or so: " .. #rec.carried)
	local brand_lines = {}
	for _, line in ipairs(lines) do
		if line.text:find("stares intensely", 1, true) then brand_lines[#brand_lines + 1] = line end
	end
	eq(#brand_lines, #rec.carried, L .. "one line per brand")
	for i, h in ipairs(rec.carried) do
		check(h.name ~= "tank", L .. "the brand never on his current target")
		eq(brand_lines[i].text, "Auditor Nemm stares intensely at " .. h.name .. ".", L .. "the user's line")
		eq(brand_lines[i].to, "healer,mage,rogue,tank", L .. "to the players of his fight")
		near(brand_lines[i].at, h.at, 1e-6, L .. "the line with the mark")
		local o = h.opts
		check(o.time == 4 and o.radius == 3 and o.share == 0.45 and o.alone_share == 0.25,
			L .. "4 s, 3 nodes, 45 %, 25 % alone")
		check(h.burst_at ~= nil, L .. "it bursts")
	end
	check(wage_held > 0 and wage_held * dt <= #rec.carried * (1.2 + tol), L .. "held only for the 1.2 s wind-up")
	check(wage_free > 0, L .. "then he fights on while the brand lies")
	check(wage_clip > 0, L .. "its clip in the wind-up")
	-- One use at a time: no marked spot from a brand's mark to its burst, and the next
	-- use at least the kit's 2 s gap after the burst.
	for _, h in ipairs(rec.carried) do
		for _, m in ipairs(rec.marks) do
			check(not (m.at > h.at - 1e-6 and m.at < h.burst_at + 2 - tol), L .. "no marked spot while a brand lies")
		end
	end
	-- The shift change: once, at half health, its line, held for 2 s, then the miners.
	local shifts = 0
	for _, r in ipairs(runs) do if r.id == "shift_change" then shifts = shifts + 1 end end
	eq(shifts, 1, L .. "the shift change once")
	local shift_line
	for _, line in ipairs(lines) do if line.text == "Auditor Nemm rings the shift bell." then shift_line = line end end
	check(shift_line and shift_line.at - t0 >= 50 - tol, L .. "the bell's line at half health")
	eq(#rec.adds, 2, L .. "two miners")
	check(rec.adds[1].mob == "grug_mobs:zombie" and rec.adds[1].tier == "normal" and rec.adds[2].mob ==
		"grug_mobs:zombie" and rec.adds[2].tier == "normal", L .. "Buried Miners at the normal tier")
	eq(rec.adds[1].place .. "," .. rec.adds[2].place, "shift_miner_west,shift_miner_south", L .. "at the two places")
	near(rec.adds[1].at - shift_line.at, 2, tol, L .. "2 s after the bell")
	check(shift_held * dt >= 2 - tol and shift_held * dt <= 2 + tol, L .. "held while he rings")
	check(shift_clip > 0, L .. "its clip")
	-- A reset: a new attempt calls them again.
	grug_mobs.leash_reset(b)
	check(rec.clears >= 1, L .. "a reset clears the attempt")
	b.health = 10000
	for _ = 1, math.floor(5 / dt + 0.5) do step(b, dt) end
	b.health = 4000
	for _ = 1, math.floor(20 / dt + 0.5) do step(b, dt) end
	eq(#rec.adds, 4, L .. "the next attempt rings again")
end

-- ---------------------------------------------------------------------------
-- W. The wage brand's edges.
-- ---------------------------------------------------------------------------
do
	-- Nobody but his target: skipped, no line, and tried again 20 s later.
	reset_rec()
	lines = {}
	fight = {tank}
	local b = new_boss(vec(0, 0, 0))
	b.attack = tank
	for _ = 1, 450 do step(b, 0.1) end -- 45 s
	eq(#rec.carried, 0, "W no brand with nobody but his target")
	for _, line in ipairs(lines) do check(not line.text:find("stares", 1, true), "W no line either") end
	fight = {mage, tank}
	for _ = 1, 200 do step(b, 0.1) end -- to 65 s: due again at 60
	eq(#rec.carried, 1, "W the next try finds the mage")
	eq(rec.carried[1].name, "mage", "W on the one who is not his target")
	-- The carrier leaves in the wind-up: cut, the mark taken back.
	reset_rec()
	local c = new_boss(vec(0, 0, 0))
	c.attack = tank
	fight = {mage, tank}
	for _ = 1, 202 do step(c, 0.1) end -- the brand at 20 s, in its wind-up
	eq(grug_mobs.kit_running(c), "wage_brand", "W in its wind-up")
	fight = {tank}
	step(c, 0.1)
	eq(grug_mobs.kit_running(c), nil, "W the carrier left: the use is cut")
	eq(rec.cancels, 1, "W and its mark taken back")
	-- The carrier drops it later (died): the use is over without a burst.
	reset_rec()
	local d = new_boss(vec(0, 0, 0))
	d.attack = tank
	fight = {mage, tank}
	for _ = 1, 230 do step(d, 0.1) end -- 3 s into the brand
	eq(grug_mobs.kit_running(d), "wage_brand", "W the brand lies")
	rec.carried[1].dropped = true
	fight = {tank}
	step(d, 0.1)
	eq(grug_mobs.kit_running(d), nil, "W over when its carrier is gone")
end

-- ---------------------------------------------------------------------------
-- E. The ends of an attempt.
-- ---------------------------------------------------------------------------
for _, how in ipairs({"reset", "evade", "death"}) do
	reset_rec()
	fight = {mage, tank}
	local b = new_boss(vec(0, 0, 0))
	b.attack = tank
	for _ = 1, 123 do step(b, 0.1) end -- the marked spot at 12 s, its hit pending
	for _ = 1, 82 do step(b, 0.1) end -- to 20.5 s: the brand's wind-up
	eq(grug_mobs.kit_running(b), "wage_brand", "E " .. how .. ": the brand winds up")
	if how == "reset" then
		grug_mobs.leash_reset(b)
	elseif how == "evade" then
		b.temp.grug_evading = {started = now()}
		step(b, 0.1)
	else
		b.health, b.state = 0, "die"
		grug_mobs.settle_mob_death(b)
	end
	eq(rec.cancels, 1, "E " .. how .. ": the mark taken back")
	eq(rec.unmarks, 1, "E " .. how .. ": the pending marked spot taken back")
	eq(rec.clears, 1, "E " .. how .. ": the attempt's things cleared (the adds with them)")
	eq(b.temp.grug_kit_clip, nil, "E " .. how .. ": the clip stopped")
	if how == "death" then
		local marks, carried = #rec.marks, #rec.carried
		for _ = 1, 400 do step(b, 0.1) end
		eq(#rec.marks + #rec.carried, marks + carried, "E death: no skill on the dying body")
		eq(rec.clears, 1, "E death: cleared once")
	end
end
-- Outside an Expedition: the calls are absent; he fights his target with no error,
-- and only the elite wind-up of his skills remains.
do
	inside(false)
	reset_rec()
	local b = new_boss(vec(0, 0, 0))
	b.attack = tank
	tank.pos = vec(0, 0, 2)
	local wound = 0
	for _ = 1, 600 do
		step(b, 0.1)
		if b.temp.grug_tg_left then wound = wound + 1 end
	end
	eq(#rec.marks + #rec.carried + #rec.adds, 0, "E outside: no Expedition skill")
	check(wound > 0, "E outside: the elite wind-up still comes")
	tank.pos = vec(0, 0, 12)
	inside(true)
end

-- ---------------------------------------------------------------------------
-- K. The elite wind-up and the shot rhythm.
-- ---------------------------------------------------------------------------
do
	reset_rec()
	fight = {mage, tank}
	local b = new_boss(vec(0, 0, 0))
	b.attack = tank
	tank.pos = vec(0, 0, 2) -- in melee reach
	local starts, during = {}, false
	local was
	for i = 1, 600 do
		step(b, 0.1)
		local w = b.temp.grug_tg_left ~= nil
		if w and not was then starts[#starts + 1] = i / 10 end
		if w and grug_mobs.kit_running(b) ~= "elite" then during = true end
		was = w
	end
	check(#starts >= 3, "K the elite wind-up comes in melee: " .. #starts)
	near(starts[1], 4.1, 0.15, "K the first after 4 s of melee, as today")
	check(not during, "K never beside a running skill")
	check(tank.punched > 0, "K its cone lands")
	tank.pos = vec(0, 0, 12)
end
local rhythm = {}
-- today: no kit at all; spot: the kit with only the marked spot firing (his target
-- alone: the brand is skipped, full health: no shift change, at range: no wind-up);
-- kit: all four players, every skill.
for _, mode in ipairs({"today", "spot", "kit"}) do
	reset_rec()
	fight = mode == "spot" and {tank} or {healer, mage, rogue, tank}
	local b = new_boss(vec(0, 0, 0))
	b.attack = tank
	local last, gaps = nil, {}
	local saved = def.do_custom
	if mode == "today" then def.do_custom = function() end end
	for _ = 1, 1200 do -- two minutes of shooting at range
		local before = b.shots or 0
		step(b, 0.1)
		if (b.shots or 0) > before then
			if last then gaps[#gaps + 1] = now() - last end
			last = now()
		end
	end
	def.do_custom = saved
	rhythm[mode] = {shots = b.shots or 0, gaps = gaps, marks = #rec.marks, brands = #rec.carried}
end
local beat = rhythm.today.gaps[1]
for _, mode in ipairs({"today", "spot", "kit"}) do
	local regular = 0
	for _, g in ipairs(rhythm[mode].gaps) do if math.abs(g - beat) < 1e-6 then regular = regular + 1 end end
	rhythm[mode].regular = regular
end
check(beat >= 2.5 - 1e-6 and beat <= 2.6 + 1e-6, "K today's beat: the 2.5 s interval at its step")
check(rhythm.today.regular == #rhythm.today.gaps, "K today: every shot on the beat")
-- The marked spot keeps his shot clock (the coordinator's ruling): with only it firing,
-- today's count and every shot on the beat.
check(rhythm.spot.marks >= 9 and rhythm.spot.brands == 0, "K spot: only the marked spot fires: " ..
	rhythm.spot.marks)
eq(rhythm.spot.shots, rhythm.today.shots, "K spot: today's shots in two minutes")
eq(rhythm.spot.regular, #rhythm.spot.gaps, "K spot: every shot on the beat")
-- The holding skills (the brand's wind-up, the shift change) keep the kit's restart:
-- each breaks one gap; every other gap is on the beat.
check(rhythm.kit.brands >= 5, "K kit: the brands fire too")
check(rhythm.kit.regular >= #rhythm.kit.gaps - 2 * rhythm.kit.brands,
	"K between skills his shots keep today's rhythm")
print(("K shots in two minutes at range: %d today, %d with only the marked spot, %d with every skill "
	.. "(%d marked spots, %d brands; the brand's hold restarts the clock)"):format(rhythm.today.shots,
	rhythm.spot.shots, rhythm.kit.shots, rhythm.kit.marks, rhythm.kit.brands))

-- ---------------------------------------------------------------------------
-- P. The template: the two places on the galleries, a walk to his marker.
-- ---------------------------------------------------------------------------
do
	local T = dofile(repo .. "/mods/PLAYER/grug_expeditions/template.lua")
	local W = dofile(repo .. "/mods/PLAYER/grug_expeditions/walkgrid.lua")
	local _, ffi = pcall(require, "ffi")
	ffi.cdef[[int uncompress(uint8_t *dest, unsigned long *destLen, const uint8_t *src, unsigned long srcLen);]]
	local zlib = ffi.load("z")
	local function inflate(bytes)
		local out, size = ffi.new("uint8_t[?]", 8388608), ffi.new("unsigned long[1]", 8388608)
		assert(zlib.uncompress(out, size, bytes, #bytes) == 0)
		return ffi.string(out, size[0])
	end
	local tpl = T.parse(read("mods/PLAYER/grug_expeditions/templates/second_shift.exp"), inflate, "second_shift")
	local g = W.new(tpl)
	local places = tpl.places
	local a, z = places.boss_room_min, places.boss_room_max
	local marker
	for _, row in ipairs(tpl.encounters) do if row.tier == "boss" then marker = row.pos end end
	check(marker ~= nil, "P his marker")
	local goal = W.cell(g, marker.x, marker.y, marker.z, 1, false)
	check(goal ~= nil and W.height(g, goal) == marker.y, "P his marker on the walk grid")
	local listed = text:match("local SHIFT_PLACES = (%b{})")
	local source = read("tools/expedition_templates/sources/second_shift.py")
	for name in listed:gmatch('"([%w_]+)"') do
		local p = places[name]
		check(p ~= nil, "P place " .. name .. " in the built template")
		check(source:find('"' .. name .. '"', 1, true) ~= nil, "P " .. name .. " in the source")
		check(p.x >= a.x and p.x <= z.x and p.z >= a.z and p.z <= z.z, "P " .. name .. " inside his court")
		local i = W.index(g, p.x, p.z)
		eq(W.height(g, i), p.y, "P " .. name .. " stands on its own walking cell")
		check(p.y > marker.y, "P " .. name .. " above the court floor (a gallery)")
		local cells, cost = W.path(g, i, goal, W.class(0.6), false)
		check(cells ~= nil, "P " .. name .. " walks to his marker over the walk grid")
		local down = 0
		for k = 2, #cells do
			local hk, hj = W.height(g, cells[k]), W.height(g, cells[k - 1])
			check(math.abs(hk - hj) <= 1, "P " .. name .. ": single steps only")
			if hk < hj then down = down + 1 end
		end
		check(down >= p.y - marker.y, "P " .. name .. " steps down to the court floor")
		print(("P %s at %d,%d,%d: %d cells to his marker (cost %d), %d steps down"):format(name, p.x, p.y, p.z,
			#cells, cost, down))
	end
end

-- ---------------------------------------------------------------------------
-- R. Ruling 1: a skill is expensive, never an instant death of a healthy player.
-- ---------------------------------------------------------------------------
do
	local base_pool = load_in(cut(read("mods/CORE/grug_core/combat.lua"), "function grug_core.base_pool(level)",
		"\nend\n", "base_pool") .. "return grug_core.base_pool\n", {grug_core = {}}, "base_pool")
	local PRIEST = 0.8 -- of the neutral pool (combat_stats.md §2)
	local MARK, WAGE, ALONE = 0.45, 0.45, 0.25 -- traps.lua T.DAMAGE_SHARE; auditor_nemm.lua
	eq(tonumber(read("mods/PLAYER/grug_expeditions/traps.lua"):match("T%.DAMAGE_SHARE = ([%d%.]+)")), MARK,
		"R the marked spot's share is the trap's")
	for _, level in ipairs({40, 50, 60, 69}) do
		local pool = base_pool(level)
		local priest = math.floor(PRIEST * pool + 0.5)
		for _, row in ipairs({{"marked spot", MARK}, {"wage brand", WAGE}, {"wage brand alone", ALONE}}) do
			local hit = math.floor(row[2] * pool + 0.5)
			check(hit < priest, ("R %s at %d: %d of an ungeared Priest's %d"):format(row[1], level, hit, priest))
		end
		print(("R level %d: pool %d, Priest %d; marked spot or wage brand %d (%.0f %%), alone %d (%.0f %%); "
			.. "two in a row %d (%.0f %%)"):format(level, pool, priest, math.floor(MARK * pool + 0.5),
			100 * MARK / PRIEST, math.floor(ALONE * pool + 0.5), 100 * ALONE / PRIEST,
			math.floor(2 * MARK * pool + 0.5), 200 * MARK / PRIEST))
	end
end

print("R892 NEMM PORTABLE PASS checks=" .. checks)
