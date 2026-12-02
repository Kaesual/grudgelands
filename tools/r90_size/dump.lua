-- Round 90 lane SIZE: one layout's drawing data as JSON (for page.py's final page): its
-- sites (id, floor, x, z, r, type, y, arrangement), ways, placements (packs with their
-- size, worms with their spot and place, mini-bosses, places of interest), hall, altar and
-- box. Works on any tree of the generator (the size before part B included).
--   luajit tools/r90_size/dump.lua <generator repo> <seed/record> > out.json
local repo, case = arg[1], arg[2]
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local seed, record = case:match("([^/]+)/(%d+)")
local p = N.params({level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)})
local L = assert(N.build(p, N.seed_text(seed, tonumber(record), 1)))
local function num(v) return v == math.floor(v) and ("%d"):format(v) or ("%.2f"):format(v) end
local function list(t, f)
	local o = {}
	for i, v in ipairs(t) do o[i] = f(v) end
	return "[" .. table.concat(o, ",") .. "]"
end
local x1, z1, x2, z2 = math.huge, math.huge, -math.huge, -math.huge
for _, s in ipairs(L.sites) do
	local r = s.reach or s.r or 0
	x1, z1, x2, z2 = math.min(x1, s.x - r), math.min(z1, s.z - r), math.max(x2, s.x + r), math.max(z2, s.z + r)
end
local PL = L.placements
io.write("{", ('"case":"%s","schema":"%s","floors":%d,'):format(case, L.schema, #L.floors),
	('"box":[%s,%s,%s,%s],'):format(num(x1), num(z1), num(x2), num(z2)),
	('"hall":%d,"altar":%d,'):format(L.hall.site, L.altar or -1),
	'"sites":', list(L.sites, function(s)
		return ('[%d,%d,%s,%s,%s,"%s",%s,"%s",%s]'):format(s.id, s.k, num(s.x), num(s.z), num(s.r or 0),
			s.type or s.kind, num(s.y), s.arrangement or "", s.channel and "true" or "false")
	end), ',"ways":', list(L.ways, function(w)
		return ('[%d,%d,"%s",%d]'):format(w.a, w.b, w.t, w.lava and 1 or 0)
	end), ',"packs":', list(PL.packs, function(q)
		return ('[%s,%s,%d,%d]'):format(num(q.pos.x), num(q.pos.z), q.size or 3, q.site)
	end), ',"lurks":', list(PL.lurks, function(q)
		return ('[%s,%s,"%s",%s,%d]'):format(num(q.pos.x), num(q.pos.z), q.spot or "diagonal",
			num(q.place and q.place.r or 0), q.site)
	end), ',"bosses":', list(PL.bosses, function(q)
		return ('[%s,%s,%d]'):format(num(q.pos.x), num(q.pos.z), q.site)
	end), ',"pois":', list(PL.pois, function(q)
		return ('[%s,%s,"%s",%d]'):format(num(q.pos.x), num(q.pos.z), q.kind, q.site)
	end), "}\n")
