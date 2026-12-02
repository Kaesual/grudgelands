-- Round 91 lane WIRE fixture (LuaJIT, plain 5.1): the accepted place art wired into the game and
-- the user's answers of 2026-12-01 (round91-plan.md "After the joint test"; the art's handover
-- tools/r91_art/HANDOVER.md). Each case fails on the base (round91 a9d747a7 + r91-art):
--   R  the Bone Bridge's rail: the handover's table over every mask (each piece's arms at its
--      facedir are exactly the rail cells beside it in its row, the corner's outer or inner by
--      its diagonal, the rib's blade away from the deck), then on the 40 layouts of the seed
--      check (their first attempt) every rail cell of every bridge: its piece's arms meet its
--      row's neighbours (none unmatched), ribs only on straights with the blade on top, the
--      masks met counted; the rail and rib nodes the art's meshes with a full-cell collision;
--   C  the Fallen Camp: each form's pieces by the art's plans (the seven kinds, the two new
--      ones walked through), the supply pack's front cell free, the scattered form's banner
--      spot (its Stillvoice) free and the air over every banner, on the 40 layouts; the
--      nodes the art's meshes with the handover's walk classes and boxes;
--   N  the Worm Nest: no sac stands on a vent stone (the user's word), on the 40 layouts;
--   S  the brood sac: its numbers (ripening 20 to 30 s, the stages scaled with it, the hatch
--      the clip's 1.05 s, back after 5 minutes) and its definition (the art's mesh, skin,
--      boxes and four clips), each state on its clip, speed and skin, sent only on a change,
--      the death through the Nether's hold (nether_minibosses.lua on a stand-in engine).
--   luajit tools/r91_wire/portable_test.lua <repo>
local repo = arg[1] or "."
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local R = dofile(dir .. "/raster.lua")(Z)

local failures = 0
local function check(ok, message)
	if ok then print("ok   " .. message) else failures = failures + 1; print("FAIL " .. message) end
end
local function exists(path)
	local f = io.open(path, "rb")
	if f then f:close() end
	return f ~= nil
end

-- ---- R. the rail's table ----------------------------------------------------------------------
local BITS = {{0, 1, 1}, {1, 0, 2}, {0, -1, 4}, {-1, 0, 8}}
-- the handover's second table, as written there: the arms of each piece at facedir 0 .. 3
local ARMS = {
	straight = {"EW", "NS", "EW", "NS"}, corner = {"EN", "SE", "WS", "NW"}, ["end"] = {"E", "S", "W", "N"},
	tee = {"EWN", "SNE", "WES", "NSW"}, cross = {"NESW", "NESW", "NESW", "NESW"}, post = {"", "", "", ""},
}
local GROUP = {rail = "straight", rib = "straight", rib_tip = "straight", rail_outer = "corner",
	rail_inner = "corner", rail_end = "end", rail_tee = "tee", rail_cross = "cross", rail_post = "post"}
local LETTER = {N = 1, E = 2, S = 4, W = 8}
local function arms(kind, p2)
	local g = GROUP[kind]
	if not g then return nil end
	local m = 0
	for ch in ARMS[g][p2 + 1]:gmatch(".") do m = m + LETTER[ch] end
	return m
end
do
	local ok = type(R.rail_piece) == "function"
	local bad = {}
	for m = 0, 15 do
		local nb = {}
		for _, b in ipairs(BITS) do
			if ok and m % (2 * b[3]) >= b[3] then nb[b[1] .. "," .. b[2]] = true end
		end
		local function has(x, y, z) return y == 0 and nb[x .. "," .. z] == true end
		for _, deck_diag in ipairs({true, false}) do
			local kind, p2 = "none", -1
			if ok then
				kind, p2 = R.rail_piece(has, function(x, z) return deck_diag and x ~= 0 and z ~= 0 end, 0, 0, 0, nil)
			end
			local want_corner = m == 3 or m == 6 or m == 9 or m == 12
			if arms(kind, p2) ~= m or (want_corner and kind ~= (deck_diag and "rail_outer" or "rail_inner")) then
				bad[#bad + 1] = ("%d:%s/%d"):format(m, kind, p2)
			end
		end
	end
	check(ok and #bad == 0, "R the handover's table: every mask 0..15 gets the piece whose arms at its facedir are " ..
		"exactly its row's neighbours, a corner outer over deck and inner over the chasm" ..
		(#bad > 0 and (" (wrong: " .. table.concat(bad, " ") .. ")") or ""))
	-- the rib: only on a straight, its blade away from the deck (N/S run: E deck -> 3; E/W run: N deck -> 2)
	local rib_ok = ok
	if ok then
		local function run(ns) return function(x, y, z) return y == 0 and (ns and x == 0 and z ~= 0 or not ns and z == 0 and x ~= 0) end end
		local k1, f1 = R.rail_piece(run(true), function(x) return x == 1 end, 0, 0, 0, "rib")
		local k2, f2 = R.rail_piece(run(true), function(x) return x == -1 end, 0, 0, 0, "rib_tip")
		local k3, f3 = R.rail_piece(run(false), function(_, z) return z == 1 end, 0, 0, 0, "rib")
		local k4, f4 = R.rail_piece(run(false), function(_, z) return z == -1 end, 0, 0, 0, "rib")
		local k5 = R.rail_piece(function(x, y, z) return y == 0 and ((x == 1 and z == 0) or (x == 0 and z == 1)) end,
			function() return true end, 0, 0, 0, "rib")
		rib_ok = k1 == "rib" and f1 == 3 and k2 == "rib_tip" and f2 == 1 and k3 == "rib" and f3 == 2 and k4 == "rib" and
			f4 == 0 and k5 == "rail_outer"
	end
	check(rib_ok, "R the rib on a straight only, turned away from the deck (the studio's facings)")
end

-- the nodes, through a stand-in engine (place_nodes.lua registers them)
local defs = {}
do
	local env = setmetatable({
		core = {register_node = function(name, def) defs[name] = def end},
		default = {node_sound_stone_defaults = function() return {} end},
	}, {__index = _G})
	local chunk = assert(loadfile(repo .. "/mods/ITEMS/grug_nether/place_nodes.lua"))
	setfenv(chunk, env)
	chunk()
end
local function full(b)
	local f = b and b.type == "fixed" and b.fixed
	return f and f[1] == -0.5 and f[2] == -0.5 and f[3] == -0.5 and f[4] == 0.5 and f[5] == 0.5 and f[6] == 0.5
end
do
	local good, names = 0, {}
	for kind, g in pairs(GROUP) do
		local k = R.PLACE_KINDS[kind]
		local d = k and defs[k.node]
		local tile = d and d.tiles and d.tiles[1]
		if d and d.drawtype == "mesh" and exists(repo .. "/mods/ITEMS/grug_nether/models/" .. d.mesh) and
				type(tile) == "table" and tile.name == "grug_nether_bone_joint.png" and tile.backface_culling == false and
				full(d.collision_box) and full(d.selection_box) and d.paramtype2 == "facedir" and k.walk == "decor" and
				d.walkable ~= false then
			good = good + 1
		else
			names[#names + 1] = kind .. ":" .. tostring(g)
		end
	end
	check(good == 9, ("R the nine rail and rib pieces: the art's meshes, double-sided, facedir, a full-cell " ..
		"collision and selection, in the way of a walker (%d of 9%s)"):format(good,
		#names > 0 and ("; not: " .. table.concat(names, ", ")) or ""))
	local deck = defs["grug_nether:bone_deck"]
	local t = deck and deck.tiles and deck.tiles[1]
	check(type(t) == "table" and t.name == "grug_nether_bone_deck.png" and t.align_style == "world" and t.scale == 4 and
		deck.drawtype == nil, "R the deck: a full node, the art's sheet over four nodes aligned to the world")
end

-- ---- the 40 layouts of the seed check (their first attempt) -------------------------------------
local p = N.params({level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)})
local IDS = {rock = 1, brimstone = 2, air = 3, lava = 4, stair = 5, water = 6, slab = 7, outer = 8, glow = 9}
local KIND_OF = {}
do
	local kinds = {}
	for kind in pairs(R.PLACE_KINDS) do kinds[#kinds + 1] = kind end
	table.sort(kinds)
	for i, kind in ipairs(kinds) do
		IDS[kind] = 19 + i
		KIND_OF[19 + i] = kind
	end
end
local masks, rails, unmatched, first_bad = {}, 0, 0, nil
local ribs, ribs_bad, tall, bridges = 0, 0, 0, 0
local corners = {rail_outer = 0, rail_inner = 0}
local camps, forms, pieces = 0, {}, {}
local camp_bad, camp_first = 0, nil
local nests, sacs, on_vent, vents_min = 0, 0, 0, math.huge
for i = 1, 40 do
	local seed, rec = tostring(1000 + 7919 * math.ceil(i / 5)), (i - 1) % 5
	local L = N.build(p, N.seed_text(seed, rec, 1), function() return true end)
	local c = R.compile(L, N.shape_box)
	local by = N.site_index(L)
	for _, po in ipairs(L.placements.pois) do
		local s = by[po.site]
		if po.kind == "bone_bridge" then
			bridges = bridges + 1
			-- the deck's footprint (the gallery's spans and islet, as writers.bone reads it)
			local deck = {}
			for k, q in ipairs(c.prims) do
				local sh = q.shape
				if (sh.t == "span" or sh.t == "blob") and sh.owners and sh.owners[1] == po.site then
					q.write(function(x, _, z, kind)
						if kind ~= "air" then deck[x .. "," .. z] = true end
					end, {x = q.x1, y = s.y - 12, z = q.z1}, {x = q.x2, y = s.y + 2, z = q.z2})
				end
			end
			local cells, list = {}, {}
			for _, q in ipairs(c.prims) do
				if q.shape.t == "bone" and q.shape.gallery == po.site then
					q.write(function(x, y, z, kind, p2)
						if GROUP[kind] then
							local key = x .. "," .. y .. "," .. z
							cells[key] = {x = x, y = y, z = z, kind = kind, p2 = p2}
							list[#list + 1] = key
						end
					end, {x = q.x1, y = q.y1, z = q.z1}, {x = q.x2, y = q.y2, z = q.z2})
				end
			end
			local cols = {}
			for _, key in ipairs(list) do
				local e = cells[key]
				local m = 0
				for _, b in ipairs(BITS) do
					if cells[(e.x + b[1]) .. "," .. e.y .. "," .. (e.z + b[2])] then m = m + b[3] end
				end
				rails = rails + 1
				masks[m] = (masks[m] or 0) + 1
				if arms(e.kind, e.p2) ~= m then
					unmatched = unmatched + 1
					first_bad = first_bad or ("%s/%d %s at %s facedir %d, mask %d"):format(seed, rec, e.kind, key, e.p2, m)
				end
				if corners[e.kind] then corners[e.kind] = corners[e.kind] + 1 end
				local ck = e.x .. "," .. e.z
				local col = cols[ck]
				if not col then
					col = {lo = e.y, hi = e.y}
					cols[ck] = col
				end
				col.lo, col.hi = math.min(col.lo, e.y), math.max(col.hi, e.y)
				-- a rib on a straight; the blade only on its column's top, a corner's diagonal by the deck
				if e.kind == "rib" or e.kind == "rib_tip" then
					ribs = ribs + 1
					if (m ~= 5 and m ~= 10) or (e.kind == "rib_tip" and cells[e.x .. "," .. (e.y + 1) .. "," .. e.z]) or
							(e.kind == "rib" and not cells[e.x .. "," .. (e.y + 1) .. "," .. e.z]) then
						ribs_bad = ribs_bad + 1
					end
				end
				if e.kind == "rail_outer" or e.kind == "rail_inner" then
					local dx, dz = 0, 0
					for _, b in ipairs(BITS) do
						if m % (2 * b[3]) >= b[3] then dx, dz = dx + b[1], dz + b[2] end
					end
					if (e.kind == "rail_outer") ~= (deck[(e.x + dx) .. "," .. (e.z + dz)] == true) then
						unmatched = unmatched + 1
						first_bad = first_bad or ("%s/%d %s at %s over the wrong diagonal"):format(seed, rec, e.kind, key)
					end
				end
			end
			for _, col in pairs(cols) do
				if col.hi - col.lo >= 2 then tall = tall + 1 end
			end
		elseif po.kind == "camp" or po.kind == "nest" then
			local at = {}
			for _, q in ipairs(c.prims) do
				if q.shape.t == "poi" and q.shape.site == po.site then
					q.write(function(x, y, z, kind)
						at[x .. "," .. y .. "," .. z] = kind
					end, {x = q.x1, y = q.y1, z = q.z1}, {x = q.x2, y = q.y2, z = q.z2})
				end
			end
			local function bad(why)
				camp_bad = camp_bad + 1
				camp_first = camp_first or ("%s/%d %s %s: %s"):format(seed, rec, po.kind, tostring(po.form), why)
			end
			if po.kind == "camp" then
				camps = camps + 1
				local f = po.form
				forms[f] = (forms[f] or 0) + 1
				pieces[f] = pieces[f] or {}
				for key, kind in pairs(at) do
					if kind ~= "glow" then pieces[f][kind] = (pieces[f][kind] or 0) + 1 end
					if kind == "banner" then
						local x, y, z = key:match("^(-?%d+),(-?%d+),(-?%d+)$")
						if at[x .. "," .. (tonumber(y) + 1) .. "," .. z] then bad("something over the banner") end
					end
				end
				local st = po.spots.stash
				local fk = st.front.x .. "," .. st.front.y .. "," .. st.front.z
				if at[fk] then bad("the pack's front cell holds " .. at[fk]) end
				if at[st.x .. "," .. st.y .. "," .. st.z] ~= "supply_pack" then bad("no pack at the stash") end
				for _, fam in ipairs(po.creatures.families or {}) do
					local q = fam.pos
					if at[q.x .. "," .. q.y .. "," .. q.z] then bad("the " .. fam.family .. "'s spot holds a piece") end
				end
				for _, pk in ipairs(po.creatures.packs or {}) do
					local q = pk.pos
					if at[q.x .. "," .. q.y .. "," .. q.z] then bad("the pack's spot holds a piece") end
				end
			else
				nests = nests + 1
				vents_min = math.min(vents_min, #(po.spots.vents or {}))
				for _, q in ipairs(po.spots.sacs or {}) do
					sacs = sacs + 1
					if at[q.x .. "," .. (q.y - 1) .. "," .. q.z] == "vent" then on_vent = on_vent + 1 end
					for _, v in ipairs(po.spots.vents or {}) do
						if v.x == q.x and v.z == q.z and v.y == q.y then on_vent = on_vent + 1 end
					end
				end
			end
		end
	end
end
local mlist = {}
for m = 0, 15 do mlist[#mlist + 1] = ("%d:%d"):format(m, masks[m] or 0) end
check(bridges >= 150 and rails > 0 and unmatched == 0, ("R the 40 layouts' %d Bone Bridges: all %d rail cells' " ..
	"pieces meet their row's neighbours, none unmatched (%d%s); masks met %s; corners outer %d, inner %d"):format(
	bridges, rails, unmatched, first_bad and (", " .. first_bad) or "", table.concat(mlist, " "), corners.rail_outer,
	corners.rail_inner))
check(ribs > 0 and ribs_bad == 0 and tall > 0, ("R %d rib cells, each on a straight, the blade on its column's top " ..
	"(%d wrong); %d columns of three rows or more (sagging decks), each row its own piece"):format(ribs, ribs_bad, tall))

-- ---- C. the Fallen Camp ------------------------------------------------------------------------
do
	local WANT = {
		barricade = {"crate", "supply_pack", "bedroll", "fire_ring", "banner", "fallen_fly", "spilled_pot"},
		ledge = {"crate", "supply_pack", "bedroll", "fire_ring", "banner", "fallen_fly", "spilled_pot"},
		scattered = {"crate", "supply_pack", "bedroll", "fire_ring", "banner", "fallen_fly", "spilled_pot"},
	}
	local text, missing = {}, {}
	for _, f in ipairs({"barricade", "ledge", "scattered"}) do
		local got = {}
		for _, kind in ipairs(WANT[f]) do
			local n = pieces[f] and pieces[f][kind] or 0
			got[#got + 1] = kind .. " " .. n
			if n == 0 then missing[#missing + 1] = f .. ":" .. kind end
		end
		text[#text + 1] = ("%s %d (%s)"):format(f, forms[f] or 0, table.concat(got, ", "))
	end
	check(camps > 0 and #missing == 0, ("C the 40 layouts' %d camps, each form with every piece of its plan: %s%s"):format(
		camps, table.concat(text, "; "), #missing > 0 and ("; missing " .. table.concat(missing, ", ")) or ""))
	check(camp_bad == 0, ("C every camp's pack at its stash, its front cell free, its creatures' spots free, the air " ..
		"over every banner (%d wrong%s)"):format(camp_bad, camp_first and (": " .. camp_first) or ""))
	local CLASS = {crate = {"decor", true}, supply_pack = {"decor", true}, bedroll = {"air", false},
		fire_ring = {"air", false}, banner = {"air", false}, fallen_fly = {"air", false}, spilled_pot = {"air", false}}
	local good, names = 0, {}
	for kind, want in pairs(CLASS) do
		local k = R.PLACE_KINDS[kind]
		local d = k and defs[k.node]
		local tile = d and d.tiles and d.tiles[1]
		if d and k.walk == want[1] and (d.walkable ~= false) == want[2] and d.drawtype == "mesh" and
				exists(repo .. "/mods/ITEMS/grug_nether/models/" .. d.mesh) and type(tile) == "table" and
				tile.name == "grug_nether_camp_kit.png" and d.paramtype2 == "facedir" and d.light_source == nil then
			good = good + 1
		else
			names[#names + 1] = kind
		end
	end
	local crate = defs["grug_nether:crate"]
	local cb = crate and crate.collision_box and crate.collision_box.fixed
	check(good == 7 and cb and cb[5] == 1, ("C the seven pieces: the art's meshes on the camp atlas, unlit, the " ..
		"crate and the pack in the way (the crate's collision 1.5 high), the rest walked through (%d of 7%s)"):format(
		good, #names > 0 and ("; not: " .. table.concat(names, ", ")) or ""))
end

-- ---- N. the Worm Nest -----------------------------------------------------------------------------
check(nests > 0 and on_vent == 0 and vents_min >= N.NEST_VENTS, ("N the 40 layouts' %d nests: none of their %d " ..
	"sacs stands on a vent stone (%d do), every nest %d vents or more (fewest %d)"):format(nests, sacs, on_vent,
	N.NEST_VENTS, vents_min))

-- ---- S. the brood sac --------------------------------------------------------------------------
local C = dofile(repo .. "/mods/ENTITIES/grug_mobs/nether_cast.lua")
do
	local S = C.SAC
	local lo, hi = math.huge, -math.huge
	for site = 1, 300 do
		for i = 1, 6 do
			local r = C.sac_ripen(site, 1, i)
			lo, hi = math.min(lo, r), math.max(hi, r)
		end
	end
	check(S.ripen[1] == 20 and S.ripen[2] == 30 and lo == 20 and hi == 30,
		("S a sac ripens 20 to 30 s after a player's arrival (drawn %d..%d), its warning the last %d s"):format(lo, hi, S.warn))
	check(S.warn == 6 and C.sac_state(100 + 10.7, 100, 20, false) == "young" and
		C.sac_state(100 + 10.6, 100, 20, false) == "swollen" and C.sac_state(100 + 6, 100, 20, false) == "ripe" and
		C.sac_state(100 + 14.1, 100, 30, false) == "young" and C.sac_state(100 + 13.9, 100, 30, false) == "swollen",
		"S the stages scale with the span: swollen the last third before the warning (20 s: from 10.7 s left, " ..
		"30 s: from 14 s), ripe the last 6 s")
	check(math.abs(S.hatch - (95 - 75 + 1) / 20) < 1e-9, "S the hatch lasts the mesh's hatch clip: 21 frames at 20 fps, 1.05 s")
	check(S.respawn == 300 and C.respawn_of("sac") == 300, "S a killed or ripened sac comes back after 5 minutes")
end

-- the sac's definition and looks: nether_minibosses.lua on a stand-in engine (whatever it asks
-- for at load answers a do-nothing; the sac's own calls recorded)
do
	local registered, calls = {}, {}
	local nop
	nop = setmetatable({}, {__index = function() return nop end, __call = function() return nop end})
	local function stub()
		return setmetatable({}, {__index = function() return nop end})
	end
	local K = stub()
	function K.base(def) return def end
	function K.warning(self, on) self._warn = on end
	local gm = stub()
	gm.nether_cast = C
	gm.nether_kit = K
	gm.nether_family_kit = stub()
	function gm.register_mob(name, def) registered[name] = def end
	function gm.set_base_texture(self, t) calls[#calls + 1] = {"skin", t}; self.skin = t end
	function gm.nether_death(self) self.died = true; return true end
	local env = setmetatable({
		grug_mobs = gm,
		grug_core = stub(),
		core = setmetatable({registered_entities = setmetatable({}, {__index = function(t, k)
			local v = {}
			rawset(t, k, v)
			return v
		end})}, {__index = function() return nop end}),
	}, {__index = _G})
	local chunk = assert(loadfile(repo .. "/mods/ENTITIES/grug_mobs/nether_minibosses.lua"))
	setfenv(chunk, env)
	local ok, err = pcall(chunk)
	check(ok, "S nether_minibosses.lua loads on the stand-in engine" .. (ok and "" or (": " .. tostring(err))))
	local d = registered["grug_mobs:nether_sac"] or {}
	local a = d.animation or {}
	local tex = d.textures and d.textures[1]
	local cb, sb, vs = d.collisionbox or {}, d.selectionbox or {}, d.visual_size or {}
	check(d.mesh == "grug_mobs_nether_sac.b3d" and exists(repo .. "/mods/ENTITIES/grug_mobs/models/" .. tostring(d.mesh)) and
		type(tex) == "table" and #tex == 1 and tex[1] == "grug_mobs_nether_sac.png" and vs.x == 1 and vs.y == 1 and
		cb[1] == -0.36 and cb[2] == 0 and cb[5] == 0.72 and sb[1] == -0.5 and sb[2] == 0 and sb[5] == 1.02 and sb[6] == 0.5 and
		exists(repo .. "/mods/ENTITIES/grug_mobs/textures/grug_mobs_nether_sac_ripe.png"),
		"S the sac wears the art's brood sac: its mesh, its one skin, its own size, the grounded box 0.72 and the pick box 1 x 1.02 x 1")
	check(a.idle_start == 0 and a.idle_end == 60 and a.stand_start == 0 and a.stand_end == 60 and a.ripe_start == 61 and
		a.ripe_end == 74 and a.hatch_start == 75 and a.hatch_end == 95 and a.hatch_loop == false and
		a.die_start == 96 and a.die_end == 119 and a.die_loop == false and a.idle_loop ~= false and a.ripe_loop ~= false,
		"S its four clips as the handover gives them: idle 0-60 (also stand), ripe 61-74 (loops), hatch 75-95 and die " ..
		"96-119 (each once, held at its end)")
	check(type(d.on_die) == "function", "S its death its own (on_die: never mobs_redo's death path)")
	local show = gm.nether_sac_show
	local WANT = {dormant = {0, 60, 10, true, "base"}, young = {0, 60, 20, true, "base"},
		swollen = {0, 60, 30, true, "base"}, ripe = {61, 74, 20, true, "ripe"}, hatch = {75, 95, 20, false, "ripe"},
		die = {96, 119, 20, false, nil}}
	local good, bad, sends = 0, {}, 0
	local self = {animation = a, object = {}}
	function self.object.set_animation(_, range, fps, _, loop)
		self.anim = {range.x, range.y, fps, loop}
		sends = sends + 1
	end
	if type(show) == "function" then
		for _, st in ipairs({"dormant", "young", "swollen", "ripe", "hatch", "young", "die"}) do
			self.skin = nil
			show(self, st)
			local w, an = WANT[st], self.anim or {}
			local skin = self.skin and self.skin[1]
			local want_skin = w[5] and ("grug_mobs_nether_sac" .. (w[5] == "ripe" and "_ripe" or "") .. ".png")
			if an[1] == w[1] and an[2] == w[2] and an[3] == w[3] and an[4] == w[4] and skin == want_skin and
					self._warn == (st == "ripe" or st == "hatch") then
				good = good + 1
			else
				bad[#bad + 1] = st
			end
		end
		show(self, "die")
		show(self, "die")
	end
	check(good == 7, ("S each state on its clip at its speed and its skin: dormant, young, swollen breathe on idle " ..
		"(6, 3, 2 s a breath), ripe pulses amber with \"!!\", hatch opens once, a clock reset back to idle and the " ..
		"brood skin, die collapses in the skin it had (%d of 7%s)"):format(good, #bad > 0 and ("; wrong " .. table.concat(bad, ", ")) or ""))
	check(sends == 7, ("S its look sent once per change of state, never again for the same (%d sends for 7 changes " ..
		"and 2 repeats)"):format(sends))
	local died = {animation = a, object = {set_animation = function() end}, temp = {}}
	local ok2 = type(d.on_die) == "function" and d.on_die(died) == true
	check(ok2 and died.died and died._sac_state == "die", "S killed: its die clip, then the Nether's death hold " ..
		"(grug_mobs.nether_death, true: mobs_redo neither plays nor removes it)")
end

if failures > 0 then error(failures .. " failure(s)", 0) end
print("all passed")
