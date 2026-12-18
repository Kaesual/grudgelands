-- Round 91.1 lane TEXTS portable fixture (LuaJIT): the Nether portal's hint
-- and the next story quest's line, the tall crops' seed tooltips
-- (round91.1-plan.md §2 rulings 3, 4, 7; §3 and §4 "TEXTS").
--
--   luajit tools/r911_texts/portable_test.lua [REPO]
--
-- Loads the shipped grug_nether_portal rules.lua, grug_quests story.lua (with
-- registry.lua's acceptance rule), grug_farming tooltips.lua and
-- crop_profiles.lua, and the real quest files' story chains. Cases:
--   H  the hint: the boss-only and the level-and-boss refusals give the
--      requirement and then the ruling's tail word for word on a line of its
--      own (Fix 1), the level-only line is unchanged; the keys and the life
--      (the real P.use path: tools/r90_entry);
--   C  each faction's story: the finale's chain of prerequisites in order;
--   N  the line at every position of both chains: nothing done, each quest
--      the next to take, each in the log, each below its opening level; the
--      finale in the log or turned in: no line;
--   T  the Throng's step with two prerequisites, in both orders of
--      completion (the second order on a copy whose kz_front_04 is free);
--   L  a character below level 42 and one between two quests' levels;
--   G  the giver's part: name, settlement and whole coordinates; a giver
--      without a socket position, without a settlement, without anything;
--      the engine half over stubs (a giver without a socket: no error);
--   K  the tall crops' seed tooltips from the real profiles;
--   F  (Fix 1) the real feed.lua's `life`: three 15 s lines in order, kept at
--      2.6 s, darker at the end, gone at 15.1 s; a default line beside them
--      gone at 2.5 s; a key replaces; a life that is no positive number is
--      the default.
-- Prints "R911 TEXTS PASS checks=<n>" or the failures (exit 1).
local repo = arg[1] or "."
local checks, failures = 0, {}
local function check(ok, label)
	checks = checks + 1
	if not ok then failures[#failures + 1] = label end
	return ok
end
local function eq(actual, expected, label)
	return check(actual == expected, label .. " (got " .. tostring(actual) .. ", expected " ..
		tostring(expected) .. ")")
end

local R = dofile(repo .. "/mods/PLAYER/grug_nether_portal/rules.lua")
local S = dofile(repo .. "/mods/PLAYER/grug_quests/story.lua")
-- registry.lua's one acceptance rule (a quest opens at its level - 2); its
-- table stays the global until the definitions are read
rawset(_G, "grug_quests", {})
dofile(repo .. "/mods/PLAYER/grug_quests/registry.lua")
local acceptance_level = grug_quests.acceptance_level

-- ---- H. the hint ------------------------------------------------------------------
local boss = "Isquarre the Tithe-Eater"
local TAIL = "He appears at the rift only for players who have reached the finale of their " ..
	"faction's story questline, and then always, about five minutes after each defeat."
local function joined(lines) return table.concat(lines, " | ") end
eq(joined(R.hint({boss = true}, boss)), "The portal does not open for you: defeat " .. boss .. " first. | " .. TAIL,
	"H the boss-only refusal: the requirement, then the tail on its own line")
eq(joined(R.hint({level = true, boss = true}, boss)), "The portal does not open for you: reach level 60 and defeat " ..
	boss .. ". | " .. TAIL, "H the level-and-boss refusal: the requirement, then the tail")
eq(joined(R.hint({level = true}, boss)), "The portal does not open for you: reach level 60.",
	"H the level-only line stays one line")
eq(R.BOSS_TAIL, TAIL, "H the tail word for word")
eq(R.NOTICE_LIFE, 15, "H each line lives 15 s")
eq(joined({R.HINT_KEYS[1], R.HINT_KEYS[2], R.STORY_KEY}), "nether_portal | nether_portal_tail | nether_portal_story",
	"H three keys, three lines at most (the feed's FEED_LINES)")
eq(R.FINALE.accord, "accord_main_collector", "H the Accord's finale")
eq(R.FINALE.throng, "throng_main_finale", "H the Throng's finale")
for _, id in ipairs(R.QUESTS) do
	check(R.FINALE.accord == id or R.FINALE.throng == id, "H the gate's quests are the finales: " .. id)
end

-- ---- the quest definitions from the shipped files -------------------------------------
local json = dofile(repo .. "/tools/r28_b4_quests/json.lua")
local dir = repo .. "/mods/PLAYER/grug_quests/data/zones"
local quests = {}
-- the files that hold the two stories (C proves the chains complete: an
-- unknown prerequisite would drop out of them)
for _, name in ipairs({"elandor_ashenward_march.quests.json", "elandor_ashenward_march.front.quests.json",
		"elandor_stormvault_heights.front.quests.json", "elandor_lethariel.front.quests.json",
		"kragmar_bannerbreak_mesa.quests.json", "kragmar_bannerbreak_mesa.front.quests.json",
		"kragmar_blackwind_rise.front.quests.json", "kragmar_kezamba.front.quests.json"}) do
	local handle = assert(io.open(dir .. "/" .. name, "rb"))
	local data = json.decode(handle:read("*a"))
	handle:close()
	for _, q in ipairs(data.quests or {}) do
		-- the registered definition's fields the line reads (loader.lua definition,
		-- registry.lua register_quest: npc = the first variant's first giver)
		quests[q.id] = {id = q.id, title = q.title, level = q.level, min_level = acceptance_level(q.level),
			prerequisites = q.requires or {}, npc = q.giver}
	end
end
rawset(_G, "grug_quests", nil)

-- ---- C. the chains ------------------------------------------------------------------
local ACCORD = {"accord_main_impounded", "cinderline_front_05", "cinderline_front_04", "archshadow_front_02",
	"archshadow_front_03", "accord_main_accounts", "accord_main_standard", "lasthedge_front_04",
	"accord_main_orders", "accord_main_audit", "accord_main_roll", "splitbolt_front_08", "splitbolt_front_06",
	"lethariel_front_04", "accord_main_tally", "accord_main_collector"}
local THRONG = {"throng_main_01", "bb_front_ramp_04", "bb_front_ramp_05", "throng_main_02", "throng_main_03",
	"bb_front_torn_05", "throng_main_04", "throng_main_05", "throng_main_06", "bw_front_ashveil_04",
	"kz_front_04", "throng_main_07", "throng_main_finale"}
local function same(a, b)
	if #a ~= #b then return false end
	for i = 1, #a do if a[i] ~= b[i] then return false end end
	return true
end
local chains = {accord = S.chain(quests, R.FINALE.accord), throng = S.chain(quests, R.FINALE.throng)}
check(same(chains.accord, ACCORD), "C the Accord's story: " .. table.concat(chains.accord, ","))
check(same(chains.throng, THRONG), "C the Throng's story: " .. table.concat(chains.throng, ","))
eq(quests.throng_main_07.prerequisites[1], "bw_front_ashveil_04", "C throng_main_07's first prerequisite")
eq(quests.throng_main_07.prerequisites[2], "kz_front_04", "C throng_main_07's second prerequisite")
eq(quests.accord_main_impounded.level, 42, "C the Accord's story starts at level 42")
eq(quests.throng_main_01.level, 42, "C the Throng's story starts at level 42")

-- ---- N. every position ----------------------------------------------------------------
local GIVER = {name = "Giver", settlement = "Town", x = 12, z = -7}
local function state(map) return function(id) return map[id] end end
local function done_before(chain, i)
	local map = {}
	for k = 1, i - 1 do map[chain[k]] = "completed" end
	return map
end
local function line(quest_map, finale, map, level, giver)
	return S.line(S.next(quest_map, finale, state(map), level), giver or GIVER)
end
for faction, chain in pairs(chains) do
	local finale = R.FINALE[faction]
	for i, id in ipairs(chain) do
		local def = quests[id]
		local tag = ("N %s %d %s"):format(faction, i, id)
		local map = done_before(chain, i)
		eq(line(quests, finale, map, 60), ("Your next story quest: %s – Giver, Town (12, -7)."):format(def.title),
			tag .. " the next to take")
		eq(line(quests, finale, map, def.min_level), ("Your next story quest: %s – Giver, Town (12, -7)."):format(
			def.title), tag .. " at its opening level")
		eq(line(quests, finale, map, def.min_level - 1), ("Your next story quest opens at level %d: %s – Giver, " ..
			"Town (12, -7)."):format(def.min_level, def.title), tag .. " below its opening level")
		map[id] = "active"
		if id == finale then
			eq(line(quests, finale, map, 60), nil, tag .. " the finale in the log: no line")
			map[id] = "completed"
			eq(line(quests, finale, map, 60), nil, tag .. " the finale turned in: no line")
		else
			eq(line(quests, finale, map, 30), ("Continue your story quest: %s."):format(def.title),
				tag .. " in the log (whatever the level)")
		end
	end
	-- the found quest is the definition, its giver the def's npc
	local found = S.next(quests, finale, state({}), 60)
	eq(found.def.id, chain[1], "N " .. faction .. " nothing done: the first quest")
	check(type(found.def.npc) == "string" and found.def.npc ~= "", "N " .. faction .. " its giver is named")
end
eq(S.next(quests, "no_such_finale", state({}), 60), nil, "N an unknown finale: nothing")

-- ---- T. the two-prerequisite step --------------------------------------------------------
do
	local base = done_before(THRONG, 10) -- up to throng_main_06
	local map = {}
	for k, v in pairs(base) do map[k] = v end
	map.bw_front_ashveil_04 = "completed"
	eq(S.next(quests, R.FINALE.throng, state(map), 60).def.id, "kz_front_04",
		"T ashveil turned in, the Kezamba quest not: the Kezamba quest is next")
	-- the other order, on a copy whose kz_front_04 needs nothing
	local free = {}
	for k, v in pairs(quests) do free[k] = v end
	free.kz_front_04 = {id = "kz_front_04", title = quests.kz_front_04.title, level = 59,
		min_level = quests.kz_front_04.min_level, prerequisites = {}, npc = quests.kz_front_04.npc}
	local order = S.chain(free, R.FINALE.throng)
	eq(order[#order - 2], "kz_front_04", "T the free copy: the data's order still decides")
	eq(order[#order - 3], "bw_front_ashveil_04", "T ...ashveil before it")
	map = {}
	for k, v in pairs(base) do map[k] = v end
	map.kz_front_04 = "completed"
	eq(S.next(free, R.FINALE.throng, state(map), 60).def.id, "bw_front_ashveil_04",
		"T the Kezamba quest turned in first: ashveil is next")
	map.bw_front_ashveil_04 = "completed"
	eq(S.next(free, R.FINALE.throng, state(map), 60).def.id, "throng_main_07", "T both turned in: the step itself")
	map.bw_front_ashveil_04, map.kz_front_04 = nil, "active"
	eq(S.line(S.next(free, R.FINALE.throng, state(map), 60), GIVER),
		"Continue your story quest: " .. quests.kz_front_04.title .. ".",
		"T the later one in the log, the earlier not taken: continue the one in the log")
end

-- ---- L. levels -------------------------------------------------------------------------
eq(line(quests, R.FINALE.accord, {}, 39), "Your next story quest opens at level 40: " ..
	quests.accord_main_impounded.title .. " – Giver, Town (12, -7).", "L Accord level 39: opens at 40")
eq(line(quests, R.FINALE.throng, {}, 12), "Your next story quest opens at level 40: " ..
	quests.throng_main_01.title .. " – Giver, Town (12, -7).", "L Throng level 12: opens at 40")
eq(line(quests, R.FINALE.throng, {}, 41), "Your next story quest: " .. quests.throng_main_01.title ..
	" – Giver, Town (12, -7).", "L level 41 (below the quest's 42): may take it")
eq(line(quests, R.FINALE.accord, done_before(ACCORD, 11), 50), "Your next story quest opens at level 53: " ..
	quests.accord_main_roll.title .. " – Giver, Town (12, -7).", "L between the audit (49) and the roll (55)")
eq(line(quests, R.FINALE.throng, done_before(THRONG, 9), 52), "Your next story quest opens at level 53: " ..
	quests.throng_main_06.title .. " – Giver, Town (12, -7).", "L between oath 05 (50) and oath 06 (55)")

-- ---- G. the giver's part ------------------------------------------------------------------
do
	local found = S.next(quests, R.FINALE.accord, state({}), 60)
	local title = quests.accord_main_impounded.title
	eq(S.line(found, {name = "Giver", settlement = "Town", x = 12.4, z = -6.6}),
		"Your next story quest: " .. title .. " – Giver, Town (12, -7).", "G whole coordinates")
	eq(S.line(found, {name = "Giver", settlement = "Town"}), "Your next story quest: " .. title ..
		" – Giver, Town.", "G no socket position: no coordinates")
	eq(S.line(found, {name = "Giver", x = 3, z = 4}), "Your next story quest: " .. title .. " – Giver (3, 4).",
		"G no settlement name")
	eq(S.line(found, {}), "Your next story quest: " .. title .. ".", "G nothing known: the title alone")
	eq(S.line(found), "Your next story quest: " .. title .. ".", "G no giver table")
	eq(S.line(nil, GIVER), nil, "G nothing found: no line")
	local low = S.next(quests, R.FINALE.accord, state({}), 1)
	eq(S.line(low, {name = "Giver"}), "Your next story quest opens at level 40: " .. title .. " – Giver.",
		"G below the level, no socket")

	-- the engine half over stubs: the registry's quests and NPCs, the socket's place
	local positions = {}
	local npcs = {}
	for _, id in ipairs(ACCORD) do
		local npc = quests[id].npc
		npcs[npc] = {title = "Name of " .. npc, settlement = "town_" .. npc}
	end
	local held_map, level = {}, 60
	rawset(_G, "grug_quests", {registered_quests = quests, registered_npcs = npcs,
		quest_held = function(_, id) return held_map[id] end,
		giver_position = function(npc) return positions[npc] end})
	rawset(_G, "grug_xp", {get_level = function() return level end})
	local settlements = {}
	for npc in pairs(npcs) do settlements[#settlements + 1] = {key = "town_" .. npc, display_name = "Town " .. npc} end
	rawset(_G, "grug_core", {settlement_socket_settlements = function() return settlements end})
	local npc = quests.accord_main_impounded.npc
	local ok, text = pcall(S.player_line, {}, R.FINALE.accord)
	check(ok, "G engine half: a giver without a socket position is no error")
	eq(text, ("Your next story quest: %s – Name of %s, Town %s."):format(title, npc, npc),
		"G engine half: no coordinates")
	positions[npc] = {x = 100, z = -250}
	eq(S.player_line({}, R.FINALE.accord), ("Your next story quest: %s – Name of %s, Town %s (100, -250).")
		:format(title, npc, npc), "G engine half: the socket's place")
	held_map.accord_main_impounded = "active"
	eq(S.player_line({}, R.FINALE.accord), "Continue your story quest: " .. title .. ".", "G engine half: in the log")
	held_map.accord_main_impounded, level = nil, 10
	eq(S.player_line({}, R.FINALE.accord), ("Your next story quest opens at level 40: %s – Name of %s, Town %s " ..
		"(100, -250)."):format(title, npc, npc), "G engine half: below the level")
	npcs[npc] = nil
	ok, text = pcall(S.player_line, {}, R.FINALE.accord)
	check(ok and text == ("Your next story quest opens at level 40: %s – (100, -250)."):format(title),
		"G engine half: an unknown NPC is no error (" .. tostring(text) .. ")")
	held_map.accord_main_collector = "completed"
	eq(S.player_line({}, R.FINALE.accord), nil, "G engine half: the finale turned in")
	rawset(_G, "grug_quests", nil)
	rawset(_G, "grug_xp", nil)
	rawset(_G, "grug_core", nil)
end

-- ---- K. tall crops ------------------------------------------------------------------------
do
	local profiles = dofile(repo .. "/mods/ITEMS/grug_farming/crop_profiles.lua")
	local items, crops = {}, {}
	local function item(name, description) items[name] = {description = description} end
	local keys = {}
	for key in pairs(profiles) do keys[#keys + 1] = key end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local row = {key = key, harvest_item = "harvest:" .. key, seed = "grug_farming:seed_" .. key,
			profile = profiles[key]}
		item(row.harvest_item, key)
		item(row.seed, key .. " Seeds")
		crops[#crops + 1] = row
	end
	for _, name in ipairs({"default:papyrus", "default:cactus", "grug_cooking:salt_crust", "grug_farming:salt_pan",
			"grug_gathering:wild_cocoa", "grug_gathering:rock_salt", "grug_gathering:sunleaf",
			"grug_gathering:marshbloom", "grug_gathering:stormkelp", "grug_gathering:gravemoss",
			"grug_gathering:dragonweed", "grug_gathering:crimson_lotus"}) do
		item(name, name)
	end
	rawset(_G, "core", {registered_items = items, get_item_group = function() return 0 end,
		override_item = function(name, fields) items[name].description = fields.description end})
	local apply = dofile(repo .. "/mods/ITEMS/grug_farming/tooltips.lua")
	apply(crops)
	local tall = {sugar_cane = 4, corn = 3, bamboo_shoot = 3}
	for _, key in ipairs(keys) do
		local text = items["grug_farming:seed_" .. key].description
		local n = text:match("\nGrows (%d+) blocks tall: needs that much room above the soil to ripen%.$")
		local heights = profiles[key].heights
		if heights then
			eq(tonumber(n), math.max(unpack(heights)), "K " .. key .. " seed: the profile's height")
			eq(tonumber(n), tall[key], "K " .. key .. " seed: grows " .. tostring(tall[key]) .. " tall")
			check(text:find("Plant on farm soil near water. Needs daylight or torchlight.\n", 1, true),
				"K " .. key .. " seed keeps its planting line")
		else
			check(n == nil and not text:find("blocks tall", 1, true), "K " .. key .. " seed: no tall line")
			check(tall[key] == nil, "K " .. key .. " is no tall crop")
		end
		check(not items["harvest:" .. key].description:find("blocks tall", 1, true),
			"K " .. key .. " harvest: no tall line")
	end
	local before = items["grug_farming:seed_sugar_cane"].description
	apply(crops)
	eq(items["grug_farming:seed_sugar_cane"].description, before, "K a second pass changes nothing")
	rawset(_G, "core", nil)
end

-- ---- F. the feed's `life` (Fix 1), on the real feed.lua ------------------------------------
-- The fake HUD, clock and steps the way tools/r28_a6_ui loads the feed.
do
	local clock_us, steps, players = 0, {}, {}
	rawset(_G, "core", {
		get_us_time = function() return clock_us end,
		get_player_by_name = function(name) return players[name] end,
		get_player_window_information = function() return nil end,
		after = function() end,
		register_on_joinplayer = function(fn) steps.join = fn end,
		register_on_leaveplayer = function() end,
		register_globalstep = function(fn) steps.step = fn end,
		register_on_mods_loaded = function() end,
	})
	rawset(_G, "grug_core", {})
	dofile(repo .. "/mods/CORE/grug_core/hud_layout.lua")
	dofile(repo .. "/mods/CORE/grug_core/feed.lua")
	local function advance(seconds)
		for _ = 1, math.floor(seconds / 0.05 + 0.5) do
			clock_us = clock_us + 50000
			steps.step(0.05)
		end
	end
	local p = {name = "ann", huds = {}}
	function p:get_player_name() return self.name end
	function p:hud_add(def)
		local copy = {}
		for k, v in pairs(def) do copy[k] = v end
		self.huds[#self.huds + 1] = copy
		return #self.huds
	end
	function p:hud_change(id, stat, value) self.huds[id][stat] = value end
	players.ann = p
	steps.join(p)
	-- slot 1 is the lowest line, the newest
	local function slots() return p.huds[3].text .. " | " .. p.huds[2].text .. " | " .. p.huds[1].text end
	local function color(slot) return p.huds[slot].number end
	local C = grug_core.FEED_COLOR.notice
	local DARK = grug_core.feed_darker(C)
	eq(grug_core.hud_layout.FEED_LINES, 3, "F the feed shows three lines")

	-- three lines with life 15 under three keys: shown in order, still there at 2.6 s
	grug_core.feed(p, "notice", "Req", "k1", 15)
	grug_core.feed(p, "notice", "Tail", "k2", 15)
	grug_core.feed(p, "notice", "Story", "k3", 15)
	eq(slots(), "Req | Tail | Story", "F three lines, the first on top, the last lowest")
	advance(2.6)
	eq(slots(), "Req | Tail | Story", "F all three still shown at 2.6 s")
	eq(color(1), C, "F full colour at 2.6 s")
	advance(14.4 - 2.6)
	eq(color(1), C, "F full colour at 14.4 s")
	advance(0.2)
	eq(color(1), DARK, "F darker in the last FEED_DARK seconds (14.6 s)")
	eq(color(3), DARK, "F ...each of them")
	eq(slots(), "Req | Tail | Story", "F still shown at 14.6 s")
	advance(0.5)
	eq(slots(), " |  | ", "F all three gone at 15.1 s")

	-- beside two long lines, a line with four arguments still goes at 2.5 s
	grug_core.feed(p, "notice", "Req", "k1", 15)
	grug_core.feed(p, "notice", "Short", "short")
	grug_core.feed(p, "notice", "Tail", "k2", 15)
	eq(slots(), "Req | Short | Tail", "F a default line beside two long ones")
	advance(2.4)
	eq(slots(), "Req | Short | Tail", "F the default line at 2.4 s")
	advance(0.2)
	eq(slots(), " | Req | Tail", "F the default line gone at 2.6 s, the long ones kept")
	-- a repeated push under one key replaces, never stacks
	grug_core.feed(p, "notice", "Req again", "k1", 15)
	eq(slots(), " | Tail | Req again", "F a repeated key replaces its line, no duplicate")
	advance(15.1)
	eq(slots(), " |  | ", "F all gone")

	-- a life that is no positive number falls back to the default 2.5 s
	for _, life in ipairs({0, -3, "15"}) do
		grug_core.feed(p, "notice", "Odd", "odd", life)
		advance(2.4)
		eq(p.huds[1].text, "Odd", "F life " .. tostring(life) .. ": shown at 2.4 s")
		advance(0.2)
		eq(p.huds[1].text, "", "F life " .. tostring(life) .. ": the default, gone at 2.6 s")
	end
	rawset(_G, "core", nil)
	rawset(_G, "grug_core", nil)
end

if #failures > 0 then
	for _, f in ipairs(failures) do print("FAIL " .. f) end
	error(("R911 TEXTS FAIL %d of %d"):format(#failures, checks), 0)
end
print(("R911 TEXTS PASS checks=%d"):format(checks))
