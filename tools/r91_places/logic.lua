-- Round 91 lane PLACES fixture, part 2: the places' game logic (grug_nether place_nodes.lua and
-- places.lua, the geysers' regrow and chain record in gas_chain.lua, the Ember Waystones'
-- circle in grug_home waypoints_core.lua), on a fake engine over a real layout.
--   dofile(repo .. "/tools/r91_places/logic.lua")(repo, L, check)
return function(repo, L, check)
	local saved = {}
	for _, k in ipairs({"core", "default", "grug_core", "grug_nether", "grug_home", "grug_mobs",
			"grug_inventory", "ItemStack", "vector", "grug_mapgen"}) do
		saved[k] = rawget(_G, k)
	end
	-- ---- the fake engine ----------------------------------------------------------------
	local now_us = 1000 * 1e6
	local nodes, logs, flashes, chats, statuses, particles, ignited = {}, {}, {}, {}, {}, {}, {}
	local steps, passes, loaded, relocate, afters = {}, {}, {}, {}, {}
	local function run_afters()
		local list = afters
		afters = {}
		for _, a in ipairs(list) do a.fn(unpack(a.args)) end
	end
	local function k3(p) return p.x .. "," .. p.y .. "," .. p.z end
	local function stack(text)
		local s = {}
		local name, count = tostring(text):match("^(%S+)%s*(%d*)$")
		s.name, s.count = name or "", tonumber(count) or 1
		function s:get_name() return self.name end
		function s:get_count() return self.count end
		function s:is_empty() return self.name == "" or self.count <= 0 end
		return s
	end
	ItemStack = function(v) if type(v) == "table" then return v end return stack(v) end
	vector = {new = function(x, y, z) if type(x) == "table" then return {x = x.x, y = x.y, z = x.z} end
		return {x = x, y = y, z = z} end}
	core = {registered_nodes = {}, registered_items = {}, registered_entities = {["grug_mobs:nether_imp"] = {}},
		register_node = function(name, def) core.registered_nodes[name] = def; core.registered_items[name] = def end,
		override_item = function(name, def) for k, v in pairs(def) do core.registered_nodes[name][k] = v end end,
		register_globalstep = function(fn) steps[#steps + 1] = fn end,
		register_on_mods_loaded = function(fn) loaded[#loaded + 1] = fn end,
		after = function(_, fn, ...) afters[#afters + 1] = {fn = fn, args = {...}} end,
		get_us_time = function() return now_us end,
		log = function(_, m) logs[#logs + 1] = m end,
		chat_send_player = function(name, m) chats[#chats + 1] = name .. ": " .. m end,
		colorize = function(_, m) return m end,
		get_node_or_nil = function(p) return nodes[k3(p)] end,
		set_node = function(p, n) nodes[k3(p)] = {name = n.name} end,
		add_item = function() end}
	for _, n in ipairs({"default:torch", "grug_alchemy:potion_healing_t6", "grug_mobs:branded_coin"}) do
		core.registered_items[n] = {}
	end
	default = {node_sound_stone_defaults = function() return {} end}
	local relocations = 0
	grug_core = {FLASH_COLOR = {error = 1, notice = 2},
		flash = function(_, m) flashes[#flashes + 1] = m end,
		feed_item = function() end,
		nether_reset = {register_on_relocate = function(fn) relocate[#relocate + 1] = fn end,
			behind = function() return false end},
		set_status = function(p, id, def) statuses[p.name .. ":" .. id] = def; return def end,
		get_status = function(p, id) return statuses[p.name .. ":" .. id] end,
		particles = {register = function() end, play = function(id, f) particles[#particles + 1] = {id = id, f = f} end},
		register_player_pass = function(_, fn) passes[#passes + 1] = fn end,
		nether = {place_at = function() return "nether" end},
		severe = {report = function(...) logs[#logs + 1] = table.concat({...}, " ") end}}
	grug_nether = {gas = {ignite_at = function(p) ignited[#ignited + 1] = {x = p.x, y = p.y, z = p.z, t = now_us / 1e6} end}}
	local rows, circles, placed = {}, {}, {}
	grug_home = {register_waystone = function(row) rows[#rows + 1] = row end,
		open_circle = function(id, c) circles[id .. ":" .. c] = true; return true end,
		place_waystone = function(id, p) placed[id] = p end, use_waystone = function() end}
	local spawned = {}
	local NP_places = {}
	grug_mobs = {add_entity_unsaved = function(pos, name)
			local ent = {name = name, health = 10}
			local obj = {}
			function obj.get_luaentity() return not obj.removed and ent or nil end
			function obj.get_pos() return not obj.removed and pos or nil end
			function obj.remove() obj.removed = true end
			function ent:do_attack(p) self.target, self.attack = p, p end
			spawned[#spawned + 1] = {obj = obj, ent = ent, pos = pos}
			return obj
		end, place_on_ground = function() end, nether = {places = function() return NP_places end}}
	local given = {}
	grug_inventory = {give = function(player, s)
		given[#given + 1] = player.name .. ":" .. s:get_name() .. " " .. s:get_count()
		return stack("")
	end}
	local Mt = {ready = true, record = 3, placements = L.placements}
	grug_mapgen = {nether = Mt}
	local function player(name, pos)
		local meta = {}
		local p = {name = name, pos = pos}
		function p:is_player() return true end
		function p:get_hp() return 20 end
		function p:get_player_name() return self.name end
		function p:get_pos() return self.pos end
		function p:get_meta()
			return {get_string = function(_, k) return meta[k] or "" end, set_string = function(_, k, v) meta[k] = v end}
		end
		function p:get_inventory() return {add_item = function(_, _, s) return stack("") end} end
		p.meta = meta
		return p
	end
	-- ---- load the real files ----------------------------------------------------------------
	dofile(repo .. "/mods/ITEMS/grug_nether/place_nodes.lua")
	for _, f in ipairs({"places", "place_boons", "place_geysers", "place_embers"}) do
		dofile(repo .. "/mods/ITEMS/grug_nether/" .. f .. ".lua")
	end
	local P = grug_nether.places
	for _, fn in ipairs(loaded) do fn() end
	local st = {geysers = P.geysers, embers = P.embers}

	-- ---- 1. the takes, pure ----------------------------------------------------------------
	local s1 = P.decode("3 poi_4 poi_17", 3)
	local s2 = P.decode("3 poi_4 poi_17", 4)
	check(s1.poi_4 and s1.poi_17 and next(s2) == nil and P.encode(3, {poi_9 = true, poi_10 = true}) == "3 poi_10 poi_9" and
		P.encode(5, {}) == "5" and next(P.decode("", 0)) == nil,
		"G1 a take's record: the place ids under the Nether record, none under another (they go stale)")

	-- ---- 2. the strongbox: 3 coins once, the audit ------------------------------------------
	local box
	for _, po in ipairs(L.placements.pois) do if po.kind == "counting_house" and not box then box = po end end
	local a = player("ann", {x = box.spots.box.front.x, y = box.spots.box.front.y, z = box.spots.box.front.z})
	P.use(box.spots.box, a)
	local first_given, first_spawned = #given, #spawned
	P.use(box.spots.box, a)
	local b = player("bob", a.pos)
	P.use(box.spots.box, b)
	local targets_ok = true
	for i = 1, first_spawned do
		local e = spawned[i].ent
		if e.target ~= a or e.name ~= "grug_mobs:nether_imp" or not (e.temp and e.temp.grug_nether_place) or
				e.temp.grug_nether_place.size ~= math.huge then
			targets_ok = false
		end
	end
	-- the audit drops no coin, and leaves once it has had no target for AUDIT_IDLE seconds
	local no_drops = true
	for _, sp in ipairs(spawned) do if not (sp.ent.drops and #sp.ent.drops == 0) then no_drops = false end end
	spawned[1].ent.attack = nil
	for _ = 1, P.AUDIT_IDLE do run_afters() end
	local gone, staying = spawned[1].obj.removed == true, not spawned[2].obj.removed
	for _, sp in ipairs(spawned) do sp.ent.attack = nil end
	for _ = 1, P.AUDIT_IDLE + 1 do run_afters() end
	local all_gone = true
	for _, sp in ipairs(spawned) do if not sp.obj.removed then all_gone = false end end
	check(no_drops and gone and staying and all_gone and #afters == 0,
		"G2 the audit's Wicklings drop no coin (the box pays 3) and leave after " .. P.AUDIT_IDLE ..
		" s without a target (one going home leaves alone; then all, and the watch ends)")
	check(first_given == 1 and given[1] == "ann:grug_mobs:branded_coin 3" and #given == 2 and
		given[2] == "bob:grug_mobs:branded_coin 3" and first_spawned == #box.spots.audit and
		#spawned == 2 * first_spawned and targets_ok and a.meta[P.KEY] == "3 " .. box.id,
		("G2 the strongbox gives each character 3 coins once (a second try: nothing), the audit: %d " ..
		"Wicklings at its spots going for the opener, a place never counted down"):format(first_spawned))
	-- the Nether reset's catch-up clears the takes
	for _, fn in ipairs(relocate) do fn(a) end
	check(a.meta[P.KEY] == "", "G2 a character's takes go when it catches up with a Nether reset")

	-- ---- 3. the camp's pack ----------------------------------------------------------------
	local camp
	for _, po in ipairs(L.placements.pois) do if po.kind == "camp" and not camp then camp = po end end
	local c = player("cid", camp.spots.stash.front)
	local n0 = #given
	P.use(camp.spots.stash, c)
	P.use(camp.spots.stash, c)
	local items = {}
	for i = n0 + 1, #given do items[#items + 1] = given[i] end
	local want = P.supply(camp.floor)
	local journal = false
	for _, m in ipairs(chats) do if m:find(P.journal(camp.id), 1, true) then journal = true end end
	check(#items == #want and items[1] == "cid:" .. want[1] and journal and P.supply(2)[1] == "default:torch 16" and
		P.supply(5)[2] == "grug_alchemy:potion_healing_t6 2",
		("G3 the camp's pack once per character (floor %d: %s), and the journal's line"):format(camp.floor,
		table.concat(items, ", ")))

	-- ---- 4. the boons ---------------------------------------------------------------------
	local cat, bloom, voices
	for _, po in ipairs(L.placements.pois) do
		if po.kind == "cathedral" and not cat then cat = po end
		if po.kind == "geysers" and not bloom then bloom = po end
		if po.kind == "voices" and not voices then voices = po end
	end
	local d = player("dee", cat.spots.lectern.front)
	P.use(cat.spots.lectern, d)
	P.use(bloom.spots.bloom, d)
	local ward, cured = statuses["dee:" .. P.STONE_WARD], statuses["dee:" .. P.SULPHUR]
	-- the speaking stone: silent while a Stillvoice of its own lives or has not been killed
	local alive = {get_pos = function() return {} end, get_luaentity = function() return {health = 5} end}
	NP_places[1] = {site = voices.site, kind = "voice", live = {alive}, dead = 0, size = 1}
	P.use(voices.spots.stone, d)
	local silent = statuses["dee:" .. P.VOICE_WARD] == nil
	NP_places[1] = {site = voices.site, kind = "voice", live = {}, dead = 0, size = 1}
	local unkilled = not P.silenced(NP_places, voices.site)
	-- after a restart: the count is gone, the respawn time pending
	NP_places[1].id = "v1"
	local restarted = P.silenced(NP_places, voices.site, function(id) return id == "v1" and 12345 or nil end)
	NP_places[1] = {site = voices.site, kind = "voice", live = {}, dead = 1, size = 1}
	P.use(voices.spots.stone, d)
	local voice = statuses["dee:" .. P.VOICE_WARD]
	check(restarted and ward and ward.duration == 600 and cured and cured.duration == 600 and silent and unkilled and voice and
		voice.duration == 600 and grug_nether.gas.cured(d) == true and grug_nether.gas.cured(c) == false,
		"G4 the lectern's Stone Ward, the bloom's Sulphur-cured (the gas reads it), the speaking stone's " ..
		"Voice Ward only once the hall's Stillvoices are dead (silent while one lives or was never killed; " ..
		"after a restart a pending respawn time counts as killed), " ..
		"ten minutes each")

	-- ---- 5. the geysers' clock ---------------------------------------------------------------
	local g = st.geysers[1]
	local e = player("eve", g.poi.pos)
	local per = {}
	ignited, particles = {}, {}
	for _ = 1, 400 do
		now_us = now_us + 0.1 * 1e6
		passes[1](e)
		for _, fn in ipairs(steps) do fn(0.1) end
	end
	-- each vent bursts once a period at its phase, a warning WARN before each
	for _, v in ipairs(g.vents) do per[k3(v)] = 0 end
	local phase_ok = true
	for _, q in ipairs(ignited) do
		local kk = k3(q)
		per[kk] = (per[kk] or 0) + 1
	end
	local warns = 0
	for _, pp in ipairs(particles) do if pp.id == "nether_vent_warn" then warns = warns + 1 end end
	local counts = {}
	for _, v in ipairs(g.vents) do counts[#counts + 1] = per[k3(v)] end
	local expect = math.floor(40 / g.period)
	for _, n in ipairs(counts) do if n < expect - 1 or n > expect + 1 then phase_ok = false end end
	-- away from the place: no burst
	local total = #ignited
	local f = player("fay", {x = g.poi.pos.x + 200, y = g.poi.pos.y, z = g.poi.pos.z})
	-- (the clock lingers 3 s after the last player near it: past that, nothing)
	for _ = 1, 35 do
		now_us = now_us + 0.1 * 1e6
		passes[1](f)
		for _, fn in ipairs(steps) do fn(0.1) end
	end
	ignited = {}
	for _ = 1, 100 do
		now_us = now_us + 0.1 * 1e6
		passes[1](f)
		for _, fn in ipairs(steps) do fn(0.1) end
	end
	check(phase_ok and warns >= total - #g.vents and total > 0 and #ignited == 0 and #st.geysers >= 1, ("G5 the geysers' clock: over " ..
		"40 s each vent bursts once a period of %d s at its phase (%s), a warning before each (%d), " ..
		"none while nobody is near (past its 3 s linger)"):format(g.period, table.concat(counts, " "), warns))

	-- ---- 6. the Ember Waystones -------------------------------------------------------------
	local n_rows, circle_ok = 0, true
	for _, row in ipairs(rows) do
		n_rows = n_rows + 1
		if not (row.any and row.hidden and row.no_map and row.circle == P.EMBER_CIRCLE and row.returns[P.HALL_STONE] and
				row.id:match("^nether_ember_3_%d+$") and row.pos and row.label:match("^Floor %d+ Ember$")) then
			circle_ok = false
		end
	end
	-- (the stone the generator's, written by its writer id at the layout's spot like the
	-- altar's node: no runtime write, no kept node; fix round 1)
	local spots_ok = #st.embers == 4
	for _, em in ipairs(st.embers) do
		local sp = em.poi.spots.stone
		if em.spot.x ~= sp.x or em.spot.y ~= sp.y or em.spot.z ~= sp.z or em.state ~= nil then spots_ok = false end
	end
	local before = 0
	for _ in pairs(nodes) do before = before + 1 end
	passes[1](player("gus", st.embers[1].spot))
	local after = 0
	for _ in pairs(nodes) do after = after + 1 end
	check(n_rows == 4 and circle_ok and circles[P.HALL_STONE .. ":" .. P.EMBER_CIRCLE] and spots_ok and
		before == after and core.registered_nodes[P.EMBER_NODE] and
		core.registered_nodes[P.EMBER_NODE].groups.nether_keep == nil,
		"G6 four Ember Waystones (\"Floor N Ember\"), rows registered with their place from the start (a " ..
		"discovered one is a destination after a restart), of every faction hidden until discovered with no map marker, in their " ..
		"own circle with the way back to the hall's stone (their ids keyed by the Nether record), the hall's " ..
		"stone opening the circle; the stone itself the generator's (no node written at runtime, not a kept node)")

	-- ---- 7. the circle's rules (grug_home waypoints_core.lua) -------------------------------
	local Wr = dofile(repo .. "/mods/PLAYER/grug_home/waypoints_core.lua")
	local R = {
		{id = "town", label = "Town", faction = "accord", race = "human", start = true, pos = {x = 0, y = 0, z = 0}},
		{id = "nether_hall", label = "Hall", any = true, hidden = true, pos = {x = 0, y = -5000, z = 0},
			circles = {nether_ember = true}},
		{id = "e1", label = "Ember 1", any = true, hidden = true, circle = "nether_ember",
			returns = {nether_hall = true}, pos = {x = 50, y = -5100, z = 0}},
		{id = "e2", label = "Ember 2", any = true, hidden = true, circle = "nether_ember",
			returns = {nether_hall = true}, pos = {x = 90, y = -5200, z = 0}},
	}
	local known = {town = true, nether_hall = true, e1 = true, e2 = true}
	local function ids(list)
		local out = {}
		for _, en in ipairs(list) do out[#out + 1] = en.row.id end
		return table.concat(out, " ")
	end
	local at_town = ids(Wr.entries(R, "accord", known, "human", "town", R[1]))
	local at_hall = ids(Wr.entries(R, "accord", known, "human", "nether_hall", R[2]))
	local at_e1 = ids(Wr.entries(R, "accord", known, "human", "e1", R[3]))
	local function refusal(origin, target)
		return Wr.refusal({alive = true, faction = "accord", race = "human", set = known, origin = origin,
			target = target, at_origin = true})
	end
	-- a known stone with no place and no trip of its own is refused (grug_home never travels to
	-- nowhere); this record's discoveries stay in the stored list while the layout is unread
	local nowhere = refusal(R[2], {id = "e3", any = true, circle = "nether_ember", returns = {nether_hall = true}})
	local stored = Wr.encode({town = true, nether_ember_3_2 = true, nether_ember_2_1 = true}, R,
		function(id) return id:sub(1, 15) == "nether_ember_3_" end)
	check(nowhere == "That waystone cannot be reached right now." and stored == "town nether_ember_3_2",
		"G7 a stone with no place refused; this record's unlisted discoveries kept, an old record's dropped")
	check(at_town == "town nether_hall" and at_hall == "town nether_hall e1 e2" and at_e1 == "nether_hall e1 e2" and
		refusal(R[1], R[3]) ~= nil and refusal(R[2], R[3]) == nil and refusal(R[3], R[4]) == nil and
		refusal(R[3], R[2]) == nil and refusal(R[3], R[1]) ~= nil and refusal({id = "claim", claim = true}, R[3]) ~= nil,
		("G7 the circle: from an ordinary stone no Ember Waystone (%s), from the hall's every one (%s), from an " ..
		"Ember Waystone its circle and the hall's alone (%s); a trip to one refused from outside, allowed from " ..
		"the hall and the circle, and from one only to them"):format(at_town, at_hall, at_e1))

	-- ---- 8. the geysers' regrow and the chain's own record (gas_chain.lua) -------------------
	local G = dofile(repo .. "/mods/ITEMS/grug_nether/gas_chain.lua")
	local sgc = G.new()
	G.add(sgc, "a", {x = 0, y = 0, z = 0, r = 2, regrow = 5})
	G.add(sgc, "b", {x = 4, y = 0, z = 0, r = 2, regrow = 5})
	G.add(sgc, "c", {x = 100, y = 0, z = 0, r = 2})
	G.ignite(sgc, "a", 0)
	local bursts = {}
	for t = 0, 10, 0.1 do
		for _, bb in ipairs(G.step(sgc, t)) do bursts[#bursts + 1] = bb.cloud.id .. "@" .. math.floor(bb.t * 10 + 0.5) / 10 end
	end
	local again = G.ignite(sgc, "a", 5.1) ~= nil
	G.ignite(sgc, "c", 0)
	G.step(sgc, 0)
	check(#bursts == 2 and bursts[1] == "a@0" and bursts[2] == "b@0.3" and again and G.ready(sgc.clouds.c, 29) == false,
		("G8 a vent's own regrow (ready again 5 s after its burst), its chain bursting each cloud once by its own " ..
		"record (%s), a cloud without one keeping REGROW"):format(table.concat(bursts, " ")))

	for k, v in pairs(saved) do _G[k] = v end
end
