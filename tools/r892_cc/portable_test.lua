-- Round 89.2 lane CC portable test (LuaJIT; round89.2-plan.md §2 ruling 10):
-- every boss refuses a root and a slow cast by a player, as he refuses a stun.
--
--   luajit tools/r892_cc/portable_test.lua [repo]
--
-- The real speed verbs of grug_mobs/init.lua (cut out: is_boss, root, stun,
-- slow, tick_speed_effects), the real telegraph.lua wind-up, the
-- royal leader's mark start_npcs.lua writes at placement (cut out), and the
-- real ability paths on a fake engine: the Mage's Ice Nova (root and its
-- frost look) and Ice Wave (slow, kits_mage.lua), the Warrior's Hamstring
-- (kits_warrior.lua) and Charge with Halt (charge.lua, stun and slow), the
-- Scout's Snare Shot arrow (scout.lua).
--
--   B  the bosses themselves (an Expedition's boss, a king, a General, a
--      dragon, the rift's boss): every path's damage lands and every other effect
--      stays (Cold Shock, the cut, the ring), but speeds, clocks and the frost
--      look are unchanged; the verbs answer false;
--   O  others (the kings' royal guards and the Generals' bodyguards, an
--      ordinary mob, an ordinary elite, an Expedition's elite and add, a
--      dragon's whelp, a king's summon): rooted, slowed and stunned exactly
--      as before, Charge's stun with all its effects (a guard in his wind-up
--      too) and its end;
--   W  a boss's own wind-up (telegraph.lua) still holds him, refuses a
--      player's root and slow during it and lets him go after it;
--   S  an old save: a boss carrying a root and a slow runs them out and gets
--      his speeds back;
--   P  start_npcs.lua's placement marks a king and a General as the boss
--      himself from the first moment, a guard of his group not;
--   T  the source: only telegraph.lua and rift.lua pass `own` to root.
-- Prints "R892 CC PORTABLE PASS checks=<n>", or the failures and raises.

local ROOT = arg and arg[1] or "."
local failures, checks = 0, 0
local function check(ok, label)
	checks = checks + 1
	if not ok then
		failures = failures + 1
		print("FAIL " .. label)
	end
	return ok
end
local function eq(actual, expected, label)
	return check(actual == expected, label .. " (got " .. tostring(actual) ..
		", expected " .. tostring(expected) .. ")")
end
local function read(path)
	local handle = assert(io.open(ROOT .. "/" .. path, "rb"))
	local text = handle:read("*a")
	handle:close()
	return text
end
local function cut(src, from, to, label)
	local s = src:find(from, 1, true)
	assert(s, "anchor " .. label)
	local _, e = src:find(to, s + #from, true)
	assert(e, "end anchor " .. label)
	return src:sub(s, e)
end

-- Anything not named answers with another anything; a call answers nil.
local function any()
	return setmetatable({}, {__index = function() return any() end,
		__call = function() return nil end})
end
local function with_any(t)
	return setmetatable(t, {__index = function() return any() end})
end

------------------------------------------------------------------------------
-- The fake engine.
------------------------------------------------------------------------------
local log = {}
local function reset_log()
	log = {damage = {}, fx = {}, windows = {}, crystals = 0, stun_fx = 0}
end
reset_log()

local registered_entities = {}
local players = {}
local core = with_any({
	registered_entities = registered_entities,
	settings = {get = function() return nil end, get_bool = function() return nil end},
	get_player_by_name = function(name) return players[name] end,
	register_entity = function() end,
	get_modpath = function() return ROOT .. "/mods/PLAYER/grug_abilities" end,
	get_current_modname = function() return "grug_abilities" end,
	add_entity = function() return nil end,
	dir_to_yaw = function() return 0 end,
	get_us_time = function() return 0 end,
})

local vector = {
	new = function(x, y, z) return {x = x, y = y, z = z} end,
	distance = function(a, b)
		local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
		return math.sqrt(dx * dx + dy * dy + dz * dz)
	end,
	copy = function(v) return {x = v.x, y = v.y, z = v.z} end,
	offset = function(v, x, y, z) return {x = v.x + x, y = v.y + y, z = v.z + z} end,
	add = function(a, b) return {x = a.x + b.x, y = a.y + b.y, z = a.z + b.z} end,
	subtract = function(a, b) return {x = a.x - b.x, y = a.y - b.y, z = a.z - b.z} end,
}

local grug_mobs = {EVADE_SPEED_FACTOR = 1.5,
	-- Round 91.1 BIRDS: grug_mobs.stun asks flight.lua's stun_vertical, which
	-- changes only an air flier's vertical speed; no mob here flies.
	stun_vertical = function(_, vy) return vy end}
local area_targets = {}
local talent = {}
local grug_core = with_any({
	emit_stun_particles = function() log.stun_fx = log.stun_fx + 1 end,
	emit_root_crystals = function() log.crystals = log.crystals + 1 end,
	area = with_any({
		query = function() return area_targets end,
		cone = function() return area_targets end,
	}),
	deal_ability_damage = function(user, obj, amount, opts)
		log.damage[#log.damage + 1] = {obj = obj, amount = amount}
		if opts and opts.on_accepted then opts.on_accepted() end
		return true
	end,
	particles = {play = function(id) log.fx[#log.fx + 1] = id end},
	is_rooted = function() return false end,
	proc_flash = function() end,
	set_move_modifier = function() end,
	set_root = function() return true end,
	set_stun = function() end,
	mark_nova_root = function() end,
})
local grug_classes = with_any({
	get_talent_bonus = function(_, key) return talent[key] or 0 end,
	open_window = function(_, id) log.windows[#log.windows + 1] = id; return true end,
})
local registered = {}
local projectiles = {}
local grug_abilities = with_any({
	registered = registered,
	register_ability = function(def) registered[def.id] = def end,
	family_bonus = function() return 0 end,
	target_filter = function() return function() return true end end,
	valid_target = function() return true end,
	add_rage = function() end,
})
local grug_projectiles = with_any({
	register = function(name, def) projectiles[name] = def end,
})

local env = setmetatable({
	core = core, minetest = core, vector = vector,
	grug_mobs = grug_mobs, grug_core = grug_core, grug_classes = grug_classes,
	grug_abilities = grug_abilities, grug_projectiles = grug_projectiles,
	grug_sounds = with_any({play = function() end}),
}, {__index = function(_, k)
	local g = rawget(_G, k)
	if g ~= nil then return g end
	return any()
end})
local function load_file(path, label)
	local chunk = assert(loadfile(ROOT .. "/" .. path), label)
	return setfenv(chunk, env)()
end
local function load_text(src, label)
	return setfenv(assert(loadstring(src, "=" .. label)), env)()
end

-- The upvalue `name` reachable from `fn` (a local helper of a loaded file).
local function upvalue(fn, name, seen)
	seen = seen or {}
	if seen[fn] then return nil end
	seen[fn] = true
	local i = 1
	while true do
		local n, v = debug.getupvalue(fn, i)
		if not n then return nil end
		if n == name then return v end
		if type(v) == "function" then
			local found = upvalue(v, name, seen)
			if found then return found end
		end
		i = i + 1
	end
end

------------------------------------------------------------------------------
-- The real files.
------------------------------------------------------------------------------
local init = read("mods/ENTITIES/grug_mobs/init.lua")
load_text(cut(init, "local function save_speed_base(ent)", "\n--\n-- Put an object down",
	"speed verbs"), "speed verbs")
load_file("mods/ENTITIES/grug_mobs/telegraph.lua", "telegraph")
local K = {
	mob_ent = function(obj)
		local ent = obj and obj.get_luaentity and obj:get_luaentity()
		return ent and ent._cmi_is_mob and ent or nil
	end,
	effective_number = function(_, n) return n end,
	effective_support_number = function(_, n) return n end,
	spell_damage_value = function() return 10 end,
	support_value = function() return 10 end,
	current_enemy_target = function() return nil end,
	fx = function(id) log.fx[#log.fx + 1] = id end,
	facing = function() return {x = 0, y = 0, z = 1} end,
	family_bonus = function() return 0 end,
	target_filter = function() return function() return true end end,
}
load_file("mods/PLAYER/grug_abilities/kits_warrior.lua", "warrior")(K)
load_file("mods/PLAYER/grug_abilities/kits_mage.lua", "mage")(K)
load_file("mods/PLAYER/grug_abilities/charge.lua", "charge")(
	{plan = function() return {total = 0, segments = {}} end, live = {}}, 3)
load_file("mods/PLAYER/grug_abilities/scout.lua", "scout")

------------------------------------------------------------------------------
-- Mobs and a player.
------------------------------------------------------------------------------
local WALK, RUN = 1.5, 4.6
registered_entities["test:mob"] = {walk_velocity = WALK, run_velocity = RUN}
local function new_mob(fields)
	local ent = {name = "test:mob", _cmi_is_mob = true, health = 100, hp_max = 100,
		walk_velocity = WALK, run_velocity = RUN, state = "attack", temp = {}}
	for k, v in pairs(fields or {}) do ent[k] = v end
	local obj = {pos = {x = 1, y = 0, z = 0}, vel = {x = 2, y = -1, z = 0}}
	function obj:get_luaentity() return ent end
	function obj:get_pos() return self.pos end
	function obj:is_player() return false end
	function obj:get_velocity() return self.vel end
	function obj:set_velocity(v) self.vel = v end
	function obj:get_properties() return {collisionbox = {-0.5, 0, -0.5, 0.5, 2, 0.5}} end
	function obj:get_hp() return ent.health end
	ent.object = obj
	return ent
end

local function new_player(name)
	local p = {name = name, hp = 100, pos = {x = 0, y = 0, z = 0}}
	function p:get_player_name() return self.name end
	function p:is_player() return true end
	function p:get_hp() return self.hp end
	function p:get_pos() return self.pos end
	function p:get_attach() return nil end
	function p:get_look_horizontal() return 0 end
	function p:get_look_dir() return {x = 0, y = 0, z = 1} end
	function p:get_properties() return {} end
	function p:get_meta() return with_any({get_int = function() return 0 end,
		get_string = function() return "" end}) end
	players[name] = p
	return p
end
local caster = new_player("caster")

-- The speed state of a mob, as one comparable string.
local function state(ent)
	local base = ent._grug_speed_base
	return table.concat({tostring(ent.walk_velocity), tostring(ent.run_velocity),
		tostring(ent._grug_root_left), tostring(ent._grug_slow_left),
		tostring(ent._grug_slow_factor), tostring(ent._grug_nova_left),
		tostring(ent._grug_stun_left),
		base and (tostring(base.walk) .. "/" .. tostring(base.run)) or "nil"}, " ")
end
local function took_damage(ent)
	for _, d in ipairs(log.damage) do
		if d.obj == ent.object then return true end
	end
	return false
end

------------------------------------------------------------------------------
-- The ability paths, each on one mob.
------------------------------------------------------------------------------
local paths = {}
-- A skill's definition with a fixed damage (its numbers are r53_mage's).
local function fixed(def)
	return setmetatable({values = function() return {damage = 10} end}, {__index = def})
end
paths.ice_nova = function(ent)
	area_targets = {ent.object}
	talent.cold_shock_unit_add = 1
	registered.ice_nova.cast(caster, {}, fixed(registered.ice_nova))
	talent.cold_shock_unit_add = nil
end
paths.ice_wave = function(ent)
	area_targets = {ent.object}
	registered.ice_wave.cast(caster, {}, fixed(registered.ice_wave))
end
paths.hamstring = function(ent)
	-- The swing's damage is what proc_swing answers; `post` runs on a landed one.
	local amount, _, post = registered.hamstring.proc_swing(caster, ent.object,
		{weapon_damage = 10, melee_bonus = 0})
	if amount and amount > 0 then log.damage[#log.damage + 1] = {obj = ent.object, amount = amount} end
	post()
end
paths.charge = function(ent)
	talent.charge_slow_percent = 30
	ent.object.pos = {x = 0.5, y = 0, z = 0} -- within reach of the caster's feet
	grug_abilities.charge_dash(caster, ent.object, {x = 0, y = 0, z = 0},
		{values = function() return {damage = 10} end})
	talent.charge_slow_percent = nil
end
paths.snare = function(ent)
	projectiles.scout_arrow.on_hit(caster, ent.object,
		{damage = 10, slow = 2, slow_factor = 0.6}, ent.object.pos, 60)
end
local PATHS = {"ice_nova", "ice_wave", "hamstring", "charge", "snare"}

------------------------------------------------------------------------------
-- B: bosses refuse every path's root and slow (and the Charge's stun).
------------------------------------------------------------------------------
local BOSSES = {
	{"an Expedition's boss (Flintback)", {_grug_boss_id = "expedition:stilled_seam:1",
		_grug_expedition = 1, _grug_tier = "elite"}},
	{"a king", {_grug_boss_id = "king:human", _grug_royal_king = true, _grug_tier = "elite"}},
	{"a General", {_grug_boss_id = "general:accord", _grug_royal_king = true}},
	{"a king before his first tick", {_grug_royal_king = true}},
	{"a dragon", {_grug_boss_id = "dragon:wyrmglass", _grug_tier = "boss"}},
	{"the rift's boss", {_grug_boss_id = "rift:r20_anchor_077", _grug_tier = "elite"}},
}
for _, row in ipairs(BOSSES) do
	local label, fields = row[1], row[2]
	for _, id in ipairs(PATHS) do
		reset_log()
		local boss = new_mob(fields)
		local before = state(boss)
		local vel = boss.object.vel
		paths[id](boss)
		check(took_damage(boss), "B " .. label .. ", " .. id .. ": the damage lands")
		eq(state(boss), before, "B " .. label .. ", " .. id .. ": speeds and clocks unchanged")
		check(boss.object.vel == vel, "B " .. label .. ", " .. id .. ": his velocity untouched")
		for _ = 1, 10 do grug_mobs.tick_speed_effects(boss, 0.3) end
		eq(log.crystals, 0, "B " .. label .. ", " .. id .. ": no frost look")
		eq(log.stun_fx, 0, "B " .. label .. ", " .. id .. ": no stun look")
		eq(state(boss), before, "B " .. label .. ", " .. id .. ": still unchanged after 3 s")
		if id == "ice_nova" then
			eq(log.windows[1], "cold_shock", "B " .. label .. ": the Nova still readies Cold Shock")
		elseif id == "hamstring" then
			eq(log.fx[#log.fx], "hamstring", "B " .. label .. ": Hamstring's cut still plays")
		elseif id == "charge" then
			eq(log.fx[1], "charge_ring", "B " .. label .. ": Charge's ring still plays")
		elseif id == "snare" then
			eq(log.fx[1], "snare_hit", "B " .. label .. ": Snare Shot's ring still plays")
		end
	end
	local boss = new_mob(fields)
	eq(grug_mobs.root(boss, 2), false, "B " .. label .. ": root answers false")
	eq(grug_mobs.slow(boss, 2, 0.5), false, "B " .. label .. ": slow answers false")
	eq(grug_mobs.stun(boss, 1), false, "B " .. label .. ": stun answers false")
	eq(grug_mobs.is_boss(boss), true, "B " .. label .. ": is_boss")
end

-- telegraph.lua's wind-up start (O and W).
local start_windup = upvalue(grug_mobs.telegraph_tick, "start_windup")
check(type(start_windup) == "function", "telegraph.lua's start_windup found")

------------------------------------------------------------------------------
-- O: every other mob is rooted, slowed and stunned as before.
------------------------------------------------------------------------------
-- `guard`: a king's or a General's guard (since the user's second ruling
-- stunned like any mob; Round 89.2 CC fix round 1 had him refuse it).
local OTHERS = {
	{"a king's royal guard", {_grug_boss_id = "king:human", _grug_royal_race = "human",
		_grug_tier = "elite"}, true},
	{"a royal guard right after placement", {_grug_boss_id = "king:orc"}, true},
	{"a General's bodyguard", {_grug_boss_id = "general:accord", _grug_royal_race = "human",
		_grug_tier = "elite"}, true},
	{"the other General's bodyguard", {_grug_boss_id = "general:throng"}, true},
	{"an ordinary mob", {}},
	{"an ordinary elite", {_grug_tier = "elite"}},
	{"an Expedition's elite", {_grug_tier = "elite", _grug_expedition = 1, _grug_pack = 3}},
	{"an Expedition's add", {_grug_add = true, _grug_expedition = 1, _grug_pack = 4}},
	{"a dragon's whelp", {_grug_boss_summon = "dragon:wyrmglass"}},
	{"a king's summon", {_grug_royal_summon = "king:undead"}},
}
for _, row in ipairs(OTHERS) do
	local label, fields, guard = row[1], row[2], row[3]
	local function fresh()
		reset_log()
		return new_mob(fields)
	end
	eq(grug_mobs.is_boss(new_mob(fields)), false, "O " .. label .. ": not the boss")
	eq(grug_mobs.stun(new_mob(fields), 1), true, "O " .. label .. ": the stun")
	-- Ice Nova: rooted 2.5 s with the frost look, then free.
	local m = fresh()
	paths.ice_nova(m)
	eq(state(m), "0 0 2.5 nil nil 2.5 nil 1.5/4.6", "O " .. label .. ": the Nova roots")
	eq(m.object.vel.x, 0, "O " .. label .. ": the Nova stops him")
	for _ = 1, 8 do grug_mobs.tick_speed_effects(m, 0.3) end
	check(log.crystals > 0, "O " .. label .. ": the frost look shows")
	grug_mobs.tick_speed_effects(m, 0.3)
	eq(state(m), "nil nil nil nil nil 0 nil nil", "O " .. label .. ": the Nova runs out")
	-- Ice Wave: half speed 3 s.
	m = fresh()
	paths.ice_wave(m)
	eq(state(m), "0.75 2.3 nil 3 0.5 nil nil 1.5/4.6", "O " .. label .. ": Ice Wave slows")
	-- Hamstring: 35 % for 3 s.
	m = fresh()
	paths.hamstring(m)
	eq(state(m), table.concat({tostring(WALK * 0.65), tostring(RUN * 0.65),
		"nil 3 0.65 nil nil 1.5/4.6"}, " "), "O " .. label .. ": Hamstring slows")
	-- Charge with Halt: stunned 0.75 s and slowed 30 % for 2.75 s.
	m = fresh()
	paths.charge(m)
	eq(state(m), "0 0 nil 2.75 0.7 nil 0.75 1.5/4.6", "O " .. label .. ": Charge stuns and Halt slows")
	eq(log.stun_fx, 1, "O " .. label .. ": the stun look")
	if guard then
		-- The rest of the stun on a guard: his wind-up cancelled, his clocks
		-- reset, his tag redrawn; then mobs/api.lua's stun tick runs it out and
		-- Halt's slow and then his own speeds come back.
		m = fresh()
		local tags = 0
		m.update_tag = function() tags = tags + 1 end
		start_windup(m)
		m.timer, m.timer1 = 0.6, 0.4
		tags = 0
		paths.charge(m)
		eq(m.temp.grug_tg_left, nil, "O " .. label .. ": the stun cancels his wind-up")
		eq(m.temp.grug_telegraph, nil, "O " .. label .. ": ...and its !! tag")
		eq(tags, 1, "O " .. label .. ": the tag is redrawn")
		check(m.timer == 0 and m.timer1 == 0, "O " .. label .. ": his attack clocks reset")
		for _ = 1, 3 do
			m._grug_stun_left = math.max(0, m._grug_stun_left - 0.25)
			grug_mobs.tick_speed_effects(m, 0.25)
		end
		eq(m._grug_stun_left, 0, "O " .. label .. ": the stun ran out")
		-- As for every elite stunned in his wind-up: the wind-up's own 2 s hold
		-- runs out, then Halt's slow its 2.75 s.
		eq(m.walk_velocity, 0, "O " .. label .. ": the wind-up's hold runs out its 2 s")
		for _ = 1, 5 do grug_mobs.tick_speed_effects(m, 0.3) end
		eq(tostring(m.walk_velocity), tostring(WALK * (1 - 0.3)), "O " .. label .. ": then Halt's slow")
		for _ = 1, 10 do grug_mobs.tick_speed_effects(m, 0.3) end
		eq(state(m), "nil nil nil nil nil nil 0 nil", "O " .. label .. ": his own speeds are back")
	end
	-- Snare Shot: 0.6 for 2 s.
	m = fresh()
	paths.snare(m)
	eq(state(m), "0.9 2.76 nil 2 0.6 nil nil 1.5/4.6", "O " .. label .. ": Snare Shot slows")
	for _ = 1, 7 do grug_mobs.tick_speed_effects(m, 0.3) end
	eq(state(m), "nil nil nil nil nil nil nil nil", "O " .. label .. ": the slow runs out")
end

------------------------------------------------------------------------------
-- W: a boss's own wind-up (telegraph.lua) holds him.
------------------------------------------------------------------------------
for _, row in ipairs({BOSSES[1], BOSSES[2], BOSSES[5], BOSSES[6]}) do
	local label, fields = row[1], row[2]
	reset_log()
	local boss = new_mob(fields)
	start_windup(boss)
	eq(state(boss), "0 0 2 nil nil nil nil 1.5/4.6", "W " .. label .. ": the wind-up holds him")
	eq(boss.temp.grug_tg_left, 2, "W " .. label .. ": the wind-up runs")
	eq(boss.object.vel.x, 0, "W " .. label .. ": he stops dead")
	grug_mobs.tick_speed_effects(boss, 0.5)
	local held = state(boss)
	paths.ice_nova(boss)
	paths.ice_wave(boss)
	paths.hamstring(boss)
	eq(state(boss), held, "W " .. label .. ": a player's root and slow change nothing during it")
	for _ = 1, 4 do grug_mobs.tick_speed_effects(boss, 0.3) end
	eq(boss.walk_velocity, 0, "W " .. label .. ": still held at 1.7 s")
	eq(log.crystals, 0, "W " .. label .. ": no frost look on his own hold")
	grug_mobs.tick_speed_effects(boss, 0.4)
	eq(state(boss), "nil nil nil nil nil nil nil nil", "W " .. label .. ": free after 2 s, no slow left")
end
do -- an ordinary elite's wind-up as before
	local elite = new_mob({_grug_tier = "elite"})
	start_windup(elite)
	eq(state(elite), "0 0 2 nil nil nil nil 1.5/4.6", "W an ordinary elite's wind-up holds him")
end

------------------------------------------------------------------------------
-- S: an older version's root and slow saved on a boss run out.
------------------------------------------------------------------------------
do
	local boss = new_mob(BOSSES[1][2])
	boss.walk_velocity, boss.run_velocity = 0, 0
	boss._grug_speed_base = {walk = WALK, run = RUN}
	boss._grug_root_left, boss._grug_nova_left = 1.5, 1.5
	boss._grug_slow_left, boss._grug_slow_factor = 3, 0.5
	grug_mobs.tick_speed_effects(boss, 1.6)
	eq(state(boss), "0.75 2.3 nil 1.4 0.5 0 nil 1.5/4.6", "S the saved root runs out first")
	eq(grug_mobs.slow(boss, 8, 0.2), false, "S a new slow is still refused")
	eq(tostring(boss._grug_slow_left), "1.4", "S ...and lengthens nothing")
	grug_mobs.tick_speed_effects(boss, 1.5)
	eq(state(boss), "nil nil nil nil nil 0 nil nil", "S the saved slow runs out: his speeds are back")
end

------------------------------------------------------------------------------
-- P: the royal group's marks at placement (start_npcs.lua install, cut out).
------------------------------------------------------------------------------
do
	local npcs = read("mods/ENTITIES/grug_mobs/start_npcs.lua")
	local mark = load_text("return function(entity, slot)\n" ..
		cut(npcs, "\tif slot.boss_id then\n\t\t-- The encounter a royal group shares",
			"\n\tend\n", "royal marks") .. "end", "royal marks")
	local cases = {
		{"a king", {royal = true, leader = true, boss_id = "king:human"}, true},
		{"a General", {royal = true, leader = true, boss_id = "general:throng"}, true},
		{"a throne guard", {royal = true, boss_id = "king:human"}, false},
		{"a bodyguard", {royal = true, boss_id = "general:throng"}, false},
		{"a town guard", {}, false},
	}
	for _, case in ipairs(cases) do
		local ent = new_mob({})
		mark(ent, case[2])
		eq(grug_mobs.is_boss(ent), case[3], "P " .. case[1] .. " placed: the boss himself")
		eq(grug_mobs.root(ent, 1), not case[3], "P " .. case[1] .. " placed: a root")
		eq(grug_mobs.stun(ent, 1), not case[3], "P " .. case[1] .. " placed: a stun")
	end
end

------------------------------------------------------------------------------
-- T: only the mobs' own holds pass `own`.
------------------------------------------------------------------------------
do
	-- The files that call grug_mobs.root today, and every ability file.
	local own = {}
	local FILES = {"ENTITIES/grug_mobs/init.lua", "ENTITIES/grug_mobs/telegraph.lua",
		"ENTITIES/grug_mobs/rift.lua", "ENTITIES/grug_mobs/boss_kit.lua"}
	for _, file in ipairs({"blink", "charge", "charge_path", "init", "input", "kits",
			"kits_mage", "kits_priest", "kits_warrior", "scout"}) do
		FILES[#FILES + 1] = "PLAYER/grug_abilities/" .. file .. ".lua"
	end
	for _, path in ipairs(FILES) do
		local text = read("mods/" .. path):gsub("function grug_mobs%.root", "")
		for args in text:gmatch("grug_mobs%.root(%b())") do
			if select(2, args:gsub(",", ",")) >= 2 then own[#own + 1] = path:match("[^/]+$") end
		end
	end
	table.sort(own)
	eq(table.concat(own, " "), "rift.lua telegraph.lua", "T only the wind-ups pass `own`")
	check(read("mods/ENTITIES/grug_mobs/rift.lua"):find("grug_mobs.root(self, PULSE_WINDUP, true)",
		1, true) ~= nil, "T the rift boss's pulse is his own hold")
end

if failures > 0 then
	error(("R892 CC PORTABLE FAIL failures=%d checks=%d"):format(failures, checks), 0)
end
print(("R892 CC PORTABLE PASS checks=%d"):format(checks))
