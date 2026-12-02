-- Round 91 lane SHAPE fixture: the generator's fixes after the user's joint test of
-- 2026-12-01 (round91-plan.md "After the joint test"), each case failing on the base:
--   1. the altar's long hall looks like the caverns (the user's ruling): on three layouts its
--      walls' outline and its teeth natural, and what must hold (tools/r91_shape/hall_check.lua:
--      no ledge, the headroom, the sight lines, LAVA's height grid);
--   2. the Bone Bridge's rails (finding 5): round every deck cell, its outer corners too, a rail
--      or a rib two rows high wherever the column lies open over the chasm; every rail and rib
--      piece's collision a full cell (since Round 91 WIRE the art's meshes, each piece chosen
--      by its neighbours, replace the connected node boxes: tools/r91_wire checks the joints);
--   3. a strongroom in every layout where a cavern allows it (finding 4): eight layouts that
--      had none;
--   4. a cavern's floor glow a player cannot step round (found by the lane's seed check; the
--      case is the layout where it stood, which the fix's parent built with it).
-- Layouts are built without the proofs (their first attempt): the proofs run in r91_hall and
-- the seed check over 40 layouts (tools/r90_size/check.lua, with hall_check).
--   luajit tools/r91_shape/portable_test.lua <repo>
local repo = arg[1] or "."
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local R = dofile(dir .. "/raster.lua")(Z)
local Wk = dofile(dir .. "/walk.lua")(R)
local HC = dofile(repo .. "/tools/r91_shape/hall_check.lua")(N, R, Wk)

local failures = 0
local function check(ok, message)
	if ok then print("ok   " .. message) else failures = failures + 1; print("FAIL " .. message) end
end
local p = N.params({level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)})
local function build(seed, record)
	return N.build(p, N.seed_text(seed, record, 1), function() return true end)
end

-- ---- 1. the hall ----------------------------------------------------------------------------
local first
for _, sd in ipairs({{"12345", 0}, {"1", 1}, {"987654321", 7}}) do
	local L = build(sd[1], sd[2])
	first = first or L
	local c = R.compile(L, N.shape_box)
	local res = HC.check(L, c)
	check(res.natural, ("%s/%d: the hall's walls and vault natural: %s"):format(sd[1], sd[2], res.text))
	check(res.holds, ("%s/%d: what must hold (no ledge, headroom, sight, LAVA's grid)"):format(
		sd[1], sd[2]))
end

-- ---- 2. the Bone Bridge's rails ---------------------------------------------------------------
do
	local L = first
	local c = R.compile(L, N.shape_box)
	local by = N.site_index(L)
	local bridges, decks, gaps, corners, first_gap = 0, 0, 0, 0, nil
	for _, po in ipairs(L.placements.pois) do
		if po.kind == "bone_bridge" then
			bridges = bridges + 1
			local gallery = by[po.site]
			local chasm
			for _, sh in ipairs(L.shapes) do
				if sh.t == "dome" and sh.owners and sh.owners[1] == gallery.chasm then chasm = sh end
			end
			-- the deck as the bone writer reads it: every column's top node the gallery's
			-- spans and islet write
			local tops = {}
			for i, sh in ipairs(L.shapes) do
				if (sh.t == "span" or sh.t == "blob") and sh.owners and sh.owners[1] == po.site then
					local q = c.prims[i]
					q.write(function(x, y, z, kind)
						if kind ~= "air" then
							local k = z * 65536 + x
							if not tops[k] or y > tops[k][2] then tops[k] = {x, y, z} end
						end
					end, {x = q.x1, y = gallery.y - 12, z = q.z1}, {x = q.x2, y = gallery.y + 2, z = q.z2})
				end
			end
			local lo, hi = {x = math.huge, z = math.huge}, {x = -math.huge, z = -math.huge}
			for _, t in pairs(tops) do
				lo.x, lo.z, hi.x, hi.z = math.min(lo.x, t[1]), math.min(lo.z, t[3]), math.max(hi.x, t[1]), math.max(hi.z, t[3])
			end
			local g = Wk.region(c, {x = lo.x - 2, y = gallery.y - 12, z = lo.z - 2}, {x = hi.x + 2, y = gallery.y + 6, z = hi.z + 2})
			local RAIL = {[Wk.IDS.rail] = true}
			local rail_id, rib_id = Wk.IDS.rail, Wk.IDS.rib
			for _, t in pairs(tops) do
				decks = decks + 1
				local x, y, z = t[1], t[2], t[3]
				for _, d in ipairs(R.RING8) do
					local nx, nz = x + d[1], z + d[2]
					if not tops[nz * 65536 + nx] and chasm and R.dome_open(chasm, nx, y, nz) then
						if d[1] ~= 0 and d[2] ~= 0 then corners = corners + 1 end
						for yy = y + 1, y + 2 do
							local id = g.node(nx, yy, nz)
							if id ~= rail_id and id ~= rib_id and not RAIL[id] then
								gaps = gaps + 1
								first_gap = first_gap or ("%d,%d,%d beside the deck at %d,%d,%d"):format(nx, yy, nz, x, y, z)
							end
						end
					end
				end
			end
		end
	end
	check(bridges > 0 and gaps == 0 and corners > 0, ("the layout's %d Bone Bridges: round all %d deck cells a rail or a rib " ..
		"two rows high in every column open over the chasm, the %d diagonal ones (outer corners) included: %d " ..
		"cells missing%s"):format(bridges, decks, corners, gaps, first_gap and (" (" .. first_gap .. ")") or ""))
end
do
	-- the nodes, through a stand-in engine (place_nodes.lua registers them)
	local defs = {}
	local env = setmetatable({
		core = {register_node = function(name, def) defs[name] = def end},
		default = {node_sound_stone_defaults = function() return {} end},
		rawget = rawget, _G = {},
	}, {__index = _G})
	local chunk = assert(loadfile(repo .. "/mods/ITEMS/grug_nether/place_nodes.lua"))
	setfenv(chunk, env)
	chunk()
	-- (Round 91 WIRE: the art's mesh pieces replaced the connected node boxes; what this lane
	-- proved stays: every piece's collision a full cell, so nobody slips between rail cells)
	local good, n = 0, 0
	for kind, k in pairs(R.PLACE_KINDS) do
		if kind:match("^rail") or kind:match("^rib") then
			n = n + 1
			local d = defs[k.node]
			local cb = d and d.collision_box
			local full = cb and cb.type == "fixed" and cb.fixed[1] == -0.5 and cb.fixed[2] == -0.5 and
				cb.fixed[3] == -0.5 and cb.fixed[4] == 0.5 and cb.fixed[5] == 0.5 and cb.fixed[6] == 0.5
			if full and d.walkable ~= false then good = good + 1 end
		end
	end
	check(n >= 2 and good == n, ("every rail and rib piece (%d of %d): the collision a full cell"):format(good, n))
end

-- ---- 3. a strongroom in every layout ----------------------------------------------------------
do
	local SPECS = {{"8919", 0}, {"16838", 2}, {"24757", 0}, {"32676", 0}, {"40595", 1}, {"48514", 0},
		{"56433", 2}, {"64352", 1}}
	local with, houses, rooms, none = 0, 0, 0, {}
	for _, sd in ipairs(SPECS) do
		local L = build(sd[1], sd[2])
		local n = 0
		for _, po in ipairs(L.placements.pois) do
			if po.kind == "counting_house" then
				houses = houses + 1
				if po.form == "strongroom" then n = n + 1 end
			end
		end
		rooms = rooms + n
		if n > 0 then with = with + 1 else none[#none + 1] = sd[1] .. "/" .. sd[2] end
	end
	check(with == #SPECS, ("%d of %d layouts that had none hold a strongroom (%d of their %d counting houses)%s"):format(
		with, #SPECS, rooms, houses, #none > 0 and ("; none in " .. table.concat(none, ", ")) or ""))
end

-- ---- 4. a cavern's floor glow where nobody can step round it ---------------------------
-- (found by this lane's seed check: a column of the stalagmites' grid without one counted as
-- blocked in the glow's ring, so a glowing node passed whose two walking sides it parted, at
-- -1,-5369,-200 on 16838/4; the generator's own walk round it now, on the nodes)
do
	local GC = dofile(repo .. "/tools/r90_gen/glow_check.lua")(N, R, Wk)
	local L = build("16838", 4)
	local c = R.compile(L, N.shape_box)
	local nodes = GC.nodes(L, c)
	local bad, floors = GC.bad_floors(L, nodes, c)
	check(#bad == 0, ("16838/4: no glowing node where one must stand or cannot step round it (%d nodes, %d " ..
		"a player can stand on; %d bad%s)"):format(#nodes, floors, #bad, bad[1] and (": " .. bad[1]) or ""))
end

if failures > 0 then error(failures .. " failure(s)", 0) end
print("all passed")
