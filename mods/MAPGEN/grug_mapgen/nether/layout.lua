-- The Nether's layout (Round 90 lane GEN, round90-plan.md section 4 GEN; the concept's
-- sections 4 to 6): one level as a generated three-dimensional graph of caverns and the
-- ways between them, and the shapes the rasterizer (raster.lua) cuts into the brimstone.
-- Pure Lua 5.1 and deterministic: no engine call, no pairs order in the output, so the
-- main environment, the mapgen environment and the fixtures build the same layout from
-- the same seed text (the world seed, the Nether record and the level, nothing else).
--
--   local N = dofile(dir .. "/layout.lua")
--   local p = N.params({level = 1, level_top = -5073, level_bottom = -7952})
--   local layout, why = N.build(p, N.seed_text(world_seed, record, level), accept)
--
-- The graph (Round 90 PACK, `grow`): about `caverns` caverns on each of `floors` floors
-- (`floor_gap` nodes apart), each floor grown for itself from what the floor above handed
-- it, every cavern set beside a placed one as close as their way allows. Ways:
--   floor    a tunnel between two caverns of one floor along x or z (straight, or a
--            dogleg), most of them a few nodes of rock long,
--   descent  a lava channel's straight stair tunnel to the next floor's cavern,
--   ramp     a stairwell (N.well) at an axis port of a cavern and the cavern under it,
--   drop     a shaft from a cavern's floor into the poison lake below it (players only).
-- A chasm is a cavern two floors tall; the site above it is its gallery: the ways of
-- that floor cross the chasm on bridges and look down into it. The arrival hall is the
-- highest cavern, in the level's middle on the first floor, with four exits.
-- Lava springs in the hall and runs in channels along ways that never climb (each channel
-- tunnel straight and its two caverns aligned) down every floor to the altar's lava lake,
-- with side lakes at its leaves; every channel has a bank on one side. The caverns' types
-- are never alike side by side.
--
-- Geometry conventions (plan section 3.3): a walking surface s means a support (rock or
-- a stair) at s - 1 and air at s .. s + HEAD - 1; ways are HEAD = 4 high and at least 4
-- lanes wide (ramps 3); a stair rises toward its facedir's direction (raster.lua RISE).
local N = {}

-- The generator's version: it enters the layout's digest (main.lua), so a change of
-- what layout.lua or raster.lua produce must raise it (upgrade contract 6.2: such a
-- release declares a Nether reset, and a start that missed it reports nether:changed).
N.SCHEMA = "grug_nether_layout_v10"
N.HEAD = 4
-- The irregularity of the cave (raster.lua): a round cavern's outline by direction (share of
-- its radius: the hall's and the altar's lake's; the others' are drawn, `lobes`); a way's bend (nodes either side), its widening (lanes per side) and its
-- roof (rows above HEAD); a ramp's and a connector's roof.
N.AMP, N.BEND, N.WIDEN, N.ROOF, N.BUMP = 0.2, 4, 3, 3, 2
-- A gas cloud's radius, and how far past it a burst reaches (grug_nether gas.lua: a
-- torch within the cube of half-size ceil(r + REACH) comes off; REACH is 1 there).
N.GAS_RADIUS, N.GAS_REACH = 4, 1
local floor, max, min, abs, sqrt = math.floor, math.max, math.min, math.abs, math.sqrt

-- The level's size and its shares. `level_top` and `level_bottom` come from
-- grug_core.nether (the band in nodes); everything else is the layout's own.
N.DEFAULTS = {
	level = 1, level_top = -5073, level_bottom = -7952,
	origin_x = 0, origin_z = 0,
	-- Round 90 SIZE, the user's size B ("Large", 2026-11-30): about 475 caverns on 8 floors
	-- (docs/technical/nether-generator.md "The size"); Round 90 PACK (the user's ruling 14):
	-- each floor grown for itself (grow), `caverns` a floor (a chasm counts on its own floor,
	-- its gallery not), the caverns as close as their ways allow
	floors = 8, caverns = {57, 62},
	floor_gap = 36, top_margin = 44,
	vary = 0,       -- a cavern's floor lies up to this many nodes off its floor's height
	-- a floor way's rock rim to rim by reach: 2 for `openings` of them (a few steps from one
	-- cavern into the next), else 2 + 1 .. way_extra; the hall's ways 6 + `hall_way`;
	-- `dogleg` of the grown ways join off-line (a dogleg, 13 or more)
	way_extra = 4, openings = 0.5, hall_way = 12, dogleg = 0.15,
	loops = 0.5,    -- share of the facing pairs within loop_gap joined after a floor's growth
	loop_gap = 16,
	tall = 0.8,     -- share of the caverns grown beside one with a stairwell that become galleries
	chasms = 5,     -- galleries (each over its chasm) a floor at least, where they fit (GEN2)
	-- a statue gallery larger than the pack rule's reach holds a pack as a guard beside its
	-- worms (outside the rule, proofs.lua pack) instead of its worms alone (GEN2: off until
	-- the user's word, build_placements)
	gallery_guards = false,
	-- the glowing rock's density (N.GLOW: "thin", "middle", "dense"; "off" none), GEN2: the
	-- user's pick of 2026-12-01, dense
	glow = "dense",
	wells = 26,     -- stairwells from each floor to the next (grow)
	chain = {1, 2}, -- channel ways the lava runs on each floor before it descends
	drops = 0.5,    -- share of the poison lakes under a cavern that get a shaft
	lakes = 4, min_lakes = 2,
	bosses = {1, 2}, -- mini-boss sites per floor (a number, or {lo, hi} drawn per floor)
	pois = 4,       -- places of interest per floor (each kind several times in a level)
	notice = 16,    -- a pack notices a player this far (the pack rule's radius)
	attempts = 8,   -- derived seeds tried before the band stays rock
	-- The caverns' radii by type (a number, or {lo, hi} drawn per cavern); `altar` is the
	-- deepest lava lake's, `other` a worm field's, a sulphur grotto's and a plain cavern's.
	-- A pack's cavern keeps its reach within `notice` less one (N.PACK_REACH), and the cast's
	-- shot ranges cover a worm field's and a mini-boss's cavern (nether_cast.lua: spit_range).
	-- (COMPACT: a wider spread, small grottos to large halls; before it lava lakes 19-23,
	-- poison lakes 17-20, statue galleries 14-18, the others 10-12)
	radius = {hall = 18, lava_lake = {17, 24}, altar = 26, poison_lake = {15, 25}, chasm = 12,
		statue_gallery = {12, 23}, other = {8, 12}},
	-- The outline's unevenness (raster.lua dome_column): its lobes' share of the radius,
	-- drawn per cavern from `lobes` (0.2 for every cavern before COMPACT), and a stretch
	-- along a direction of its own of up to `stretch` (long caverns), each held where a
	-- rule needs the reach or the narrowest radius (outline)
	lobes = {0.16, 0.3}, stretch = 0.4,
}

function N.params(over)
	local p = {}
	for k, v in pairs(N.DEFAULTS) do p[k] = v end
	for k, v in pairs(over or {}) do p[k] = v end
	return p
end

function N.seed_text(world_seed, record, level, attempt)
	return ("%s/%d/%d/%d"):format(tostring(world_seed), record or 0, level or 1, attempt or 0)
end

-- ---- a deterministic generator (Park and Miller, exact in doubles) -----------------
local M31 = 2147483647
function N.rng(text)
	local h = 7
	for i = 1, #text do h = (h * 31 + text:byte(i)) % M31 end
	if h == 0 then h = 1 end
	local s = h
	local r = {}
	function r.next()
		s = (s * 48271) % M31
		return s
	end
	for _ = 1, 8 do r.next() end
	function r.int(a, b) return a + r.next() % (b - a + 1) end
	function r.float() return (r.next() - 1) / (M31 - 1) end
	function r.chance(q) return r.float() < q end
	function r.shuffle(t)
		for i = #t, 2, -1 do
			local j = r.int(1, i)
			t[i], t[j] = t[j], t[i]
		end
		return t
	end
	function r.pick(t) return t[r.int(1, #t)] end
	return r
end

-- The free diagonals: causeways, pillars, worm spots, gas.
local FREE_DIAG = {{1, -1}, {-1, 1}}
-- A statue gallery's statues: a 2 x 2 pillar of brimstone, floor to roof, at these
-- distances along each free diagonal (its min corner; the features, build_placements).
local STATUE_AT = {4, 8}

-- Theme types of the ordinary caverns (the concept's section 4 and 6).
N.THEMES = {"statue_gallery", "worm_field", "sulphur_grotto", "plain", "poison_lake"}
-- Places of interest by the type of cavern they live in (concept section 6).
local POI_OF = {
	{"counting_house", "plain"}, {"gargoyle_cathedral", "statue_gallery"},
	{"worm_nest", "worm_field"}, {"sulphur_geysers", "sulphur_grotto"},
	{"bone_bridge", "gallery"}, {"hall_of_voices", "plain"},
}

-- ---- types, sizes, positions -------------------------------------------------------
local function neighbours(g, id)
	local out = {}
	for _, eid in ipairs(g.sites[id].edges) do
		local e = g.edges[eid]
		out[#out + 1] = e.a == id and e.b or e.a
	end
	return out
end

-- What a cavern's type needs of its outline (shape_sites): its narrowest radius at least
-- `rmin` (a lake's liquid and shore, a gallery's statues and the worms between them, the
-- ways' and the creatures' spots: the ways' mouths keep off the centre, layout's relief),
-- its reach at most `reach` (a pack's cavern within the
-- pack's notice; the mini-boss's sites are such caverns, nether_cast.lua: spit_range), its
-- stretch at most `stretch` and fixed lobes where its features need a round outline (the
-- hall with ENTRY's gate and waystone, a chasm under its bridges, the altar's lake with
-- Round 91's plateau).
N.PACK_REACH = 15
N.CHANNEL_RMIN, N.CHANNEL_R = 10, 12
local OUTLINE = {
	hall = {lobes = N.AMP, stretch = 0},
	altar = {lobes = N.AMP, stretch = 0},
	chasm = {reach = N.PACK_REACH, stretch = 0},
	lava_lake = {rmin = 13, stretch = 0.15},
	poison_lake = {rmin = 12},
	statue_gallery = {rmin = 12},
	worm_field = {rmin = 7, reach = N.PACK_REACH},
	sulphur_grotto = {rmin = 7, reach = N.PACK_REACH},
	plain = {rmin = 7, reach = N.PACK_REACH},
}

-- A cavern's shape by its type (Round 90 PACK: drawn when the cavern is placed, since its
-- reach sets how close its neighbours stand). Its radius from p.radius (a fixed number, or
-- one drawn from {lo, hi}); its outline varies by direction by up to `amp` of the radius
-- (its lobes) and by its stretch `el` along a direction of its own (raster.lua
-- dome_column), its wall between wall_lo and 1.25 of `wall`, its vault up to 1.4 `cap` +
-- 1.5: `reach`, `rmin` and `top` are the bounds of that. The lobes and the stretch are
-- drawn per cavern and held to what its type needs (OUTLINE): the stretch gives way
-- first, then the lobes.
local function outline(p, r, s, t)
	local rule = OUTLINE[t] or {}
	-- (a cavern the lava runs through keeps room for its pool, its trench's lanes, the
	-- crossing and a bank: CHANNEL_RMIN)
	if s.channel and t ~= "hall" and t ~= "lava_lake" and t ~= "altar" then
		local c = {}
		for k, v in pairs(rule) do c[k] = v end
		c.rmin = max(c.rmin or 0, N.CHANNEL_RMIN)
		rule = c
		s.r = max(s.r, N.CHANNEL_R)
	end
	local a = p.lobes[1] + (p.lobes[2] - p.lobes[1]) * r.float()
	local e = min(rule.stretch or p.stretch, p.stretch) * r.float()
	local ex, ez = 0, 0
	while ex == 0 and ez == 0 do ex, ez = r.int(-8, 8), r.int(-8, 8) end
	if rule.lobes then a = rule.lobes end
	for _ = 1, 60 do
		local reach = math.ceil(s.r * (1 + a) * (1 + e))
		local rmin = floor(s.r * (1 - a) * (1 - e))
		if (not rule.reach or reach <= rule.reach) and (not rule.rmin or rmin >= rule.rmin) then break end
		if e > 0 then e = max(0, e - 0.02) elseif a > 0 then a = max(0, a - 0.02) else break end
	end
	-- the stretch's direction as cos and sin of twice its angle, exact in doubles
	local n2 = ex * ex + ez * ez
	s.amp, s.el, s.ec, s.es = a, e, (ex * ex - ez * ez) / n2, 2 * ex * ez / n2
end
local function bounds(s)
	s.reach = math.ceil(s.r * (1 + s.amp) * (1 + s.el))
	s.rmin = floor(s.r * (1 - s.amp) * (1 - s.el))
	s.wall_span = s.wall_lo < 1 and 0.5 * s.wall or 3
	s.top = s.y + floor(s.wall * s.wall_lo + s.wall_span + 0.5) + math.ceil(1.4 * s.cap + 1.5) +
	N.REL_HI
end
-- Gives site s (its kind, floor height and channel flag set) the type t and its shape. A
-- chasm reaches from its own floor up past its gallery's bridges (`gallery_y`); the gallery
-- takes its chasm's outline (form_gallery).
local function form(p, r, s, t, gallery_y)
	local RAD = p.radius
	local function rad(v)
		if type(v) == "number" then return v end
		return r.int(v[1], v[2])
	end
	s.type = t
	s.seed = r.int(1, 999999)
	s.wall_lo = 0.75
	if t == "hall" then
		s.r, s.wall, s.cap = rad(RAD.hall), 9, 7
	elseif t == "lava_lake" then
		s.r, s.wall, s.cap = rad(s.altar and RAD.altar or RAD.lava_lake), r.int(6, 7), r.int(4, 5)
	elseif t == "poison_lake" then
		s.r, s.wall, s.cap = rad(RAD.poison_lake), r.int(5, 7), r.int(4, 5)
	elseif t == "chasm" then
		-- the pack rule's radius: reach 15 within notice 16
		s.r, s.cap, s.wall_lo = rad(RAD.chasm), 5, 1.0
		s.wall = gallery_y - s.y + N.HEAD + 2
	elseif t == "statue_gallery" then
		s.r, s.wall, s.cap = rad(RAD.statue_gallery), r.int(6, 7), r.int(4, 5)
	else
		-- reach at most 15: a pack in the middle notices every cell (notice 16)
		s.r, s.wall, s.cap = rad(RAD.other), r.int(5, 7), r.int(4, 5)
	end
	outline(p, r, s, s.altar and "altar" or t)
	bounds(s)
end
-- A gallery over chasm c: one space, the chasm's outline; its bridges at its own floor.
local function form_gallery(u, c)
	u.type, u.r, u.reach, u.rmin, u.amp, u.el, u.wall, u.cap = "gallery", c.r, c.reach, c.rmin, c.amp, c.el, 0, 0
	u.top = u.y + N.HEAD + 2
end

-- ---- shapes -------------------------------------------------------------------------
-- The rasterizer's shapes, in write order (later shapes win): every shape is plain data
-- with its kind and its owners (the sites whose space it may share).
-- ---- the caverns' floors: a height field with no base plane -------------------------
-- Every cavern's floor is a field of levels over its site's height (raster.lua dome_level):
-- a base the layout knows (N.relief_base: a mound or a bowl round the centre, a tilt
-- across it) and noise on top, held at fixed values where something needs a known height
-- (a way's mouth, a pack's or mini-boss site's ground, a lake's shore, the hall's arrival)
-- and one level per 1.5 nodes round those, and one level per node between any two
-- neighbours. A cavern a pack may stand in has the same field as any other (a tilt, a
-- slight mound or bowl, noise); the pack rule is proved on what it notices (proofs.lua
-- pack), not by its shape. A way's mouth meets its cavern at the base's level there, and
-- the way climbs or dips between its two mouths.
N.REL_LO, N.REL_HI = -5, 5
local sqrt = math.sqrt
local function rel_round(v)
	v = floor(v + 0.5)
	if v < N.REL_LO then v = N.REL_LO elseif v > N.REL_HI then v = N.REL_HI end
	return v
end
N.rel_round = rel_round
N.PLATEAU = 6.5
function N.relief_base(rel, x, z)
	local dx, dz = x - rel.x, z - rel.z
	local r0 = math.sqrt(dx * dx + dz * dz)
	local f = rel.flat or 0
	if r0 <= f then return rel.a0 end
	-- past a bowl's flat bottom the tilt grows from nothing, so every ray from the centre
	-- rises at a constant slope
	local w = (r0 - f) / r0
	return rel.a0 - rel.k0 * (r0 - f) + (rel.gx * dx + rel.gz * dz) * w
end
-- The zones of a site whose level is fixed or bounded from below (add_relief).
local function zone_dist(k, x, z)
	if k.r then
		local dx, dz = x - k.x, z - k.z
		return sqrt(dx * dx + dz * dz) - k.r
	end
	local vx, vz = k.x2 - k.x1, k.z2 - k.z1
	local len2 = vx * vx + vz * vz
	local u = len2 > 0 and ((x - k.x1) * vx + (z - k.z1) * vz) / len2 or 0
	if u < 0 then u = 0 elseif u > 1 then u = 1 end
	local ex, ez = x - (k.x1 + u * vx), z - (k.z1 + u * vz)
	return sqrt(ex * ex + ez * ez) - k.w
end
-- The level the base gives at (x, z), held within the site's hard zones' bounds there
-- (one level per 1.5 nodes off each zone, raster.lua RELIEF_RING): the value of a soft
-- zone (a way's mouth, a gas or worm spot, a place of interest, a drop's hole).
-- The zone `z0` (a disc or a band) is held within the bounds at every node it covers:
-- those of the site's hard zones and of the soft zones placed before it (s.soft, in
-- order: the ways' mouths, drops, places of interest, gas and worm spots, packs, the
-- mini-boss); the zone then joins s.soft with its value.
local function bounds_over(s, z0)
	local lo, hi = N.REL_LO, N.REL_HI
	local x1, x2, z1, z2
	if z0.r then
		x1, x2, z1, z2 = z0.x - z0.r, z0.x + z0.r, z0.z - z0.r, z0.z + z0.r
	else
		x1, x2 = min(z0.x1, z0.x2) - z0.w, max(z0.x1, z0.x2) + z0.w
		z1, z2 = min(z0.z1, z0.z2) - z0.w, max(z0.z1, z0.z2) + z0.w
	end
	for qz = math.ceil(z1), floor(z2) do
		for qx = math.ceil(x1), floor(x2) do
			if zone_dist(z0, qx, qz) <= 0 then
				for _, list in ipairs({s.hard, s.soft}) do
					for _, k in ipairs(list) do
						local d = zone_dist(k, qx, qz)
						local cap = d > 0 and floor(d / 1.5) or 0
						if k.v - cap > lo then lo = k.v - cap end
						if not k.min and k.v + cap < hi then hi = k.v + cap end
					end
				end
			end
		end
	end
	return lo, hi
end
-- A disc whose bounds leave no value (it lies between zones of very different levels)
-- shrinks by a node at a time until one fits.
local function soft_value(s, x, z, z0)
	local v = rel_round(N.relief_base(s.rel, x, z))
	local given = z0 ~= nil
	z0 = z0 or {x = x, z = z, r = 0}
	local lo, hi = bounds_over(s, z0)
	while lo > hi and z0.r and z0.r > 0 do
		z0.r = max(0, z0.r - 1)
		lo, hi = bounds_over(s, z0)
	end
	if v < lo then v = lo end
	if v > hi then v = hi end
	if not given then return v end
	local c = {}
	for f, w in pairs(z0) do c[f] = w end
	c.v = v
	s.soft[#s.soft + 1] = c
	return v
end
N.soft_value = soft_value
-- A dry way's mouth band in site s (lane offsets -2 .. +3 round the way's line, from
-- rmin - 3 out past the wall), along `axis` toward `sign`.
function N.mouth_band(s, axis, sign)
	local from, to = s.rmin - 3, s.reach + 3
	if axis == "x" then
		return {x1 = s.x + sign * from, z1 = s.z + 0.5, x2 = s.x + sign * to, z2 = s.z + 0.5, w = 2.5}
	end
	return {x1 = s.x + 0.5, z1 = s.z + sign * from, x2 = s.x + 0.5, z2 = s.z + sign * to, w = 2.5}
end
-- A ramp's stairwell (COMPACT step 2: the spiral took two turns, some 88 nodes walked
-- for its 36 rows; a stair rises one level a node at most, so a drop needs that many
-- stair cells and no more): the drop from up's level to lo's in two legs of half each,
-- along `axis` away from the caverns (`qa`), side by side 5 lanes apart (a rock lane
-- between) toward `qc`, without bend or widening. Since PACK step 3 it stands at one of
-- the caverns' axis ports, its entrance `e.shaft` in their rim. The first leg starts at
-- up's level at the near end, the entrance, and runs away from them; a level landing at
-- the far end turns it to the second, which comes back to lo's level at the near end.
-- Each leg's stairs lie 2 to 1 + m nodes from the near end (PACK step 2, 4 to 3 + m
-- before: the connector reaches 1.5 past the entrance), flat beyond them both ways (a
-- landing's lanes keep off the stairs). Returns the legs and the landing as seg specs in
-- world coordinates, and both entrances {x, z}: up's at the first leg's near end, lo's at
-- the second's.
N.WELL_LEGS = 2
-- the stairwell's length along its axis past its entrance (u = -2 .. U + 1)
function N.well_u(drop) return math.ceil(drop / 2) + 5 end
function N.well(e, up, lo)
	local h = e.shaft
	local ax, qa, qc = h.axis, h.qa, h.qc
	local cax = ax == "x" and "z" or "x"
	local A0, C0 = h.x, h.z
	if ax == "z" then A0, C0 = h.z, h.x end
	local function at(along, cross)
		if ax == "x" then return {x = along, z = cross} end
		return {x = cross, z = along}
	end
	local n = N.WELL_LEGS
	local ms, left = {}, up.y - lo.y
	for k = 1, n do
		ms[k] = floor(left / (n - k + 1))
		left = left - ms[k]
	end
	local U = N.well_u(up.y - lo.y)
	local function X(u) return A0 + qa * (u + 1) end
	local out, y = {}, up.y
	for k = 1, n do
		local line, m = C0 + qc * 5 * (k - 1), ms[k]
		local outward = k % 2 == 1
		local L0, d = y, -m
		if not outward then L0, d = y - m, m end
		local sh = {axis = ax, line = line}
		if qa > 0 then
			sh.a1, sh.a2, sh.s1, sh.n, sh.run = X(-2), X(U + 1), L0, d, X(2)
		else
			sh.a1, sh.a2, sh.s1, sh.n, sh.run = X(U + 1), X(-2), L0 + d, -d, X(1 + m)
		end
		out[#out + 1] = sh
		y = y - m
		if k < n then
			local l2 = line + qc * 5
			out[#out + 1] = {axis = cax, a1 = min(line, l2) - 1, a2 = max(line, l2) + 2,
				line = X(outward and U - 1 or 1), s1 = y, run = 0, n = 0}
		end
	end
	return out, at(X(-1), C0), at(X(-1), C0 + qc * 5 * (n - 1))
end
-- A ramp's entrance in site s (its stairwell's, above).
function N.ramp_entrance(p, e, s, S)
	local up, lo = S[e.a], S[e.b]
	if up.k > lo.k then up, lo = lo, up end
	local _, top, bottom = N.well(e, up, lo)
	local q = s == up and top or bottom
	return q.x, q.z
end
-- The arrival hall stays calm (Round 90 COMPACT, the user's ruling 4): no creature stands
-- where it could notice or reach a player in the hall or its doorways, the hall's box
-- (layout.hall.box) grown by DOOR nodes across, feet to feet: a pack keeps its `notice` and one
-- more from it, a worm's its shot's range (nether_cast.lua: Suturemaw spit_range 24) and
-- one more, a mini-boss's hers (Cradleback spit_range 20) and one more (proofs.lua calm).
N.DOOR = 6
N.CALM = {lurk = 25, boss = 21}
function N.calm_zone(hall)
	return {x1 = hall.x - hall.reach - N.DOOR, x2 = hall.x + hall.reach + N.DOOR,
		z1 = hall.z - hall.reach - N.DOOR, z2 = hall.z + hall.reach + N.DOOR,
		y1 = hall.y + N.REL_LO, y2 = hall.top}
end
-- the distance from feet at (x, y, z) to the calm zone's feet rows (feet to feet, as
-- grug_mobs nether_cast.lua C.may_reach measures a reach)
function N.calm_dist(zone, x, y, z)
	local dx = max(zone.x1 - x, 0, x - zone.x2)
	local dz = max(zone.z1 - z, 0, z - zone.z2)
	local dy = max(zone.y1 - y, 0, y - zone.y2)
	return sqrt(dx * dx + dy * dy + dz * dz)
end
-- The drops (a shaft from a cavern into the poison lake below it) and the mini-boss
-- sites, chosen before the relief: the mini-boss's cavern holds its 9 x 9 ground.
N.BOSS_APART = 100
local function choose_sites(p, r, g)
	local S = g.sites
	-- (a drop's upper cavern is the one on the floor above whose inner floor lies over the
	-- lake's centre, where there is one: Round 90 PACK lays each floor out for itself)
	for id = 1, #S do
		local lo = S[id]
		if lo.open and lo.type == "poison_lake" and lo.k > 1 then
			for uid = 1, #S do
				local up = S[uid]
				local dx, dz = lo.x - (up.x or 0), lo.z - (up.z or 0)
				if up.open and up.k == lo.k - 1 and up.kind == "cavern" and up.type ~= "poison_lake" and
						not up.channel and not up.drop_planned and up.rmin >= 10 and
						dx * dx + dz * dz <= (up.rmin - 4) * (up.rmin - 4) then
					if r.chance(p.drops) then
						up.drop_planned, up.drop = true, true
						lo.drop_from = uid
					end
					break
				end
			end
		end
	end
	-- graph distance from the hall
	local dist, queue, head = {[g.hall] = 0}, {g.hall}, 1
	while queue[head] do
		local id = queue[head]; head = head + 1
		for _, n in ipairs(neighbours(g, id)) do
			if not dist[n] then dist[n] = dist[id] + 1; queue[#queue + 1] = n end
		end
	end
	g.dist = dist
	-- (a mini-boss's nest is never a stairwell's mouth, PACK step 3: a cavern with a
	-- stairwell only where its entrance, reach - 2 out, lies 2 past the nest's ground)
	local well = {}
	for _, e in ipairs(g.edges) do
		if e.t == "ramp" then well[e.a], well[e.b] = true, true end
	end
	-- mini-boss sites: `bosses` per floor (a number, or {lo, hi} drawn per floor), in a
	-- small cavern (a worm field, a sulphur grotto, a plain, a chasm: the cast's shot covers
	-- it from the centre, nether_cast.lua: spit_range) with no lava and no drop through it
	-- (her 9 x 9 dry ground at the centre), not beside the hall; on each floor the farthest
	-- worm fields first (the brood mother's nest), then any, two on one floor at least
	-- BOSS_APART nodes apart
	local by_floor = {}
	local calm = N.calm_zone(S[g.hall])
	for id = 1, #S do
		local s = S[id]
		if s.open and (s.type == "worm_field" or s.type == "sulphur_grotto" or
				s.type == "plain" or s.type == "chasm") and not s.channel and not s.drop and
				(not well[id] or s.reach - 2 >= N.PLATEAU + 2) and dist[id] and dist[id] >= 2 and s.rmin >= 8 and
				N.calm_dist(calm, s.x, s.y, s.z) >= N.CALM.boss then
			by_floor[s.k] = by_floor[s.k] or {}
			table.insert(by_floor[s.k], {id = id, score = (s.type == "worm_field" and 1000 or 0) +
				dist[id] * 10 + r.int(0, 4)})
		end
	end
	g.boss_sites = {}
	for k = 1, p.floors do
		local n = type(p.bosses) == "table" and r.int(p.bosses[1], p.bosses[2]) or p.bosses
		local ranked = by_floor[k] or {}
		table.sort(ranked, function(a, b)
			if a.score ~= b.score then return a.score > b.score end
			return a.id < b.id
		end)
		local taken = {}
		for _, c in ipairs(ranked) do
			if #taken >= n then break end
			local s, ok = S[c.id], true
			for _, t in ipairs(taken) do
				local dx, dz = S[t].x - s.x, S[t].z - s.z
				if dx * dx + dz * dz < N.BOSS_APART * N.BOSS_APART then ok = false end
			end
			if ok then
				taken[#taken + 1] = c.id
				g.boss_sites[#g.boss_sites + 1] = c.id
				s.boss = true
			end
		end
	end
end

-- The waystone's spot in the hall (lane ENTRY places the stone at runtime): the feet cell
-- of a one-node stone (up to two high) on level full floor with level walking cells on
-- its four sides, a few nodes from the arrival, in front of the gate if it can be (toward
-- the gate's side, -x) else beside it, never on the arrival, the gate or its front cells
-- or beside the gate, clear of the pool and its ways out and of every channel's trench
-- and bank (a node's margin if it fits, else none), inside the hall's floor. Its ground
-- is a hard relief zone like the portal's (proofs.lua portal). Returns x, z, or nil.
N.WAYSTONE_KEEP = 2.5
function N.waystone_spot(g, hall)
	local ax, az = N.hall_arrival(hall)
	local gx = ax + N.PORTAL_FRONT
	local strips = {}
	for _, eid in ipairs(hall.edges) do
		local e = g.edges[eid]
		if e.lava then
			local o = g.sites[e.a == hall.id and e.b or e.a]
			local sign
			if e.axis == "x" then sign = o.x > hall.x and 1 or -1 else sign = o.z > hall.z and 1 or -1 end
			strips[#strips + 1] = {axis = e.axis, sign = sign}
		end
	end
	local function portal_cell(x, z)
		-- the gate's cells (x = gx, z = az - 2 .. az + 2) and the cells beside them, its two
		-- front cells' rows
		if abs(x - gx) + max(0, abs(z - az) - 2) <= 1 then return true end
		return x >= ax and x <= gx - 1 and z >= az - 1 and z <= az + 1
	end
	local cands = {}
	for dz = -5, 5 do
		for dx = -5, 0 do
			local d = sqrt(dx * dx + dz * dz)
			if d >= 2.5 then
				cands[#cands + 1] = {dx = dx, dz = dz, score = abs(d - 3.5) + (dx < -1 and 0 or 2) +
					(dx * 7 + dz) * 1e-4}
			end
		end
	end
	table.sort(cands, function(a, b) return a.score < b.score end)
	for _, margin in ipairs({1, 0}) do
		for _, cd in ipairs(cands) do
			local sx, sz = ax + cd.dx, az + cd.dz
			local ok = true
			for _, q in ipairs({{0, 0}, {1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
				local x, z = sx + q[1], sz + q[2]
				local rx, rz = x - hall.x, z - hall.z
				local rr = sqrt(rx * rx + rz * rz)
				if rr < 5 + margin or rr > hall.rmin - 3 then ok = false end
				if (x == ax and z == az) or portal_cell(x, z) then ok = false end
				for _, st in ipairs(strips) do
					local along, lat = rx, rz
					if st.axis == "z" then along, lat = rz, rx end
					if along * st.sign >= -margin and lat >= -1 - margin and lat <= 4 + margin then ok = false end
				end
			end
			if ok then return sx, sz end
		end
	end
	return nil
end

local function plan_relief(p, r, g)
	choose_sites(p, r, g)
	local S = g.sites
	for id = 1, #S do
		local s = S[id]
		if s.open and s.kind ~= "gallery" then
			local ux, uz = 0, 0
			while ux == 0 and uz == 0 do ux, uz = r.int(-8, 8), r.int(-8, 8) end
			local n = sqrt(ux * ux + uz * uz)
			ux, uz = ux / n, uz / n
			local rel = {x = s.x, z = s.z}
			local gm = 0.3 + 0.12 * r.float()
			local k0 = 0
			if s.kind ~= "hall" and s.type ~= "lava_lake" and s.type ~= "poison_lake" then
				k0 = r.chance(0.5) and 0.06 or -0.06
			end
			rel.a0, rel.k0, rel.gx, rel.gz = 0, k0, ux * gm, uz * gm
			-- the mini-boss's 9 x 9 ground: a flat top round the centre, the field round it
			if s.boss then rel.flat = N.PLATEAU end
			s.rel = rel
		end
	end
	-- the hard zones: a liquid's surface and shore, a channel's trench, a ramp's
	-- connector, the hall's arrival and portal ground
	for id = 1, #S do
		local s = S[id]
		if s.rel then
			local h = {}
			s.hard, s.soft = h, {}
			-- (the mini-boss's 9 x 9 ground, flat: a hard zone, so no way's mouth band beside
			-- it can shrink it, Round 90 PACK; proofs.lua nest)
			if s.boss then h[#h + 1] = {x = s.x, z = s.z, r = N.PLATEAU, v = 0} end
			if s.channel then
				h[#h + 1] = {x = s.x, z = s.z, r = 5, v = 0}
				h[#h + 1] = {x = s.x, z = s.z, r = 7, v = 0, min = true}
			end
			local lake
			if s.type == "lava_lake" then lake = s.rmin - 4 end
			if s.type == "poison_lake" then lake = min(11, s.rmin - 4) end
			if lake then
				h[#h + 1] = {x = s.x, z = s.z, r = lake + 1, v = 0}
				h[#h + 1] = {x = s.x, z = s.z, r = lake + 3, v = 0, min = true}
				if s.type == "lava_lake" then
					h[#h + 1] = {x1 = s.x, z1 = s.z, x2 = s.x + 0.7071 * s.r, z2 = s.z - 0.7071 * s.r,
						w = 3, v = 0}
				end
			end
			if id == g.hall then
				local ax, az = N.hall_arrival(s)
				h[#h + 1] = {x = ax, z = az, r = 3, v = 0}
				-- the portal's ground: the gate's five columns and the two cells before it,
				-- and a node round them (layout.hall.portal)
				h[#h + 1] = {x1 = ax, z1 = az, x2 = ax + N.PORTAL_FRONT, z2 = az, w = 3, v = 0}
				-- the waystone's ground (layout.hall.waystone)
				local wx, wz = N.waystone_spot(g, s)
				if wx then
					s.waystone = {x = wx, z = wz}
					h[#h + 1] = {x = wx, z = wz, r = N.WAYSTONE_KEEP, v = 0}
				end
			end
		end
	end
	for _, e in ipairs(g.edges) do
		for _, id in ipairs({e.a, e.b}) do
			local s, o = S[id], S[e.a == id and e.b or e.a]
			if s.rel and e.t == "ramp" then
				local ex, ez = N.ramp_entrance(p, e, s, S)
				local nx, nz = floor(ex + 0.5), floor(ez + 0.5)
				local dx, dz = nx - s.x, nz - s.z
				local d = sqrt(dx * dx + dz * dz)
				s.hard[#s.hard + 1] = {x1 = s.x + dx / d * (s.rmin - 4), z1 = s.z + dz / d * (s.rmin - 4),
					x2 = s.x + dx / d * (s.reach + 3), z2 = s.z + dz / d * (s.reach + 3), w = 4, v = 0}
			elseif s.rel and e.lava then
				local sign
				if e.axis == "x" then sign = o.x > s.x and 1 or -1 else sign = o.z > s.z and 1 or -1 end
				if e.axis == "x" then
					s.hard[#s.hard + 1] = {x1 = s.x, z1 = s.z + 1.5, x2 = s.x + sign * (s.reach + 3),
						z2 = s.z + 1.5, w = 3.5, v = 0}
				else
					s.hard[#s.hard + 1] = {x1 = s.x + 1.5, z1 = s.z, x2 = s.x + 1.5,
						z2 = s.z + sign * (s.reach + 3), w = 3.5, v = 0}
				end
			end
		end
	end
	-- each end of a dry floor way or descent meets its cavern at its soft value at the
	-- way's mouth (where the way stops inside the cavern, rmin - 2 out); a channel's at
	-- level 0 (it never climbs), a gallery's at its platform
	for _, e in ipairs(g.edges) do
		if e.t == "floor" or e.t == "descent" then
			e.mouth = {}
			for _, pair in ipairs({{e.a, e.b}, {e.b, e.a}}) do
				local s, o = S[pair[1]], S[pair[2]]
				local m = 0
				if s.rel and not e.lava then
					local d = s.rmin - 2
					local px, pz = s.x + 0.5, s.z + 0.5
					local sign
					if e.axis == "x" then sign = o.x > s.x and 1 or -1 else sign = o.z > s.z and 1 or -1 end
					if e.axis == "x" then px = s.x + sign * d else pz = s.z + sign * d end
					local band = N.mouth_band(s, e.axis, sign)
					band.edge = e.id
					m = soft_value(s, px, pz, band)
				end
				e.mouth[s.id] = m
			end
		end
	end
end

local function stair_run(lo, hi, m, r)
	if m == 0 then return lo end
	if hi - lo + 1 < m then return nil end
	return lo + r.int(0, hi - lo + 1 - m)
end

local function build_shapes(p, r, g)
	local S = g.sites
	local H = N.HEAD
	local shapes = {}
	local function add(sh) shapes[#shapes + 1] = sh; return sh end
	local domes, ways, ramps, feats, slabs = {}, {}, {}, {}, {}
	-- 1. The caverns' air.
	for id = 1, #S do
		local s = S[id]
		if s.open and s.kind ~= "gallery" then
			domes[#domes + 1] = {t = "dome", owners = {id}, x = s.x, z = s.z, y = s.y,
				r = s.r, amp = s.amp, el = s.el, ec = s.ec, es = s.es, wall = s.wall, wall_lo = s.wall_lo,
				wall_span = s.wall_span,
				cap = s.cap,
				seed = s.seed, reach = s.reach, top = s.top, tall = s.kind == "chasm" or nil}
		end
	end
	-- 2. Tunnels: floor ways and the lava's descents.
	for _, e in ipairs(g.edges) do
		if e.t == "floor" or e.t == "descent" then
			local a, b = S[e.a], S[e.b]
			-- normalize: a has the lower coordinate along the axis
			if (e.axis == "x" and b.x < a.x) or (e.axis == "z" and b.z < a.z) then a, b = b, a end
			local along_a = e.axis == "x" and a.x or a.z
			local along_b = e.axis == "x" and b.x or b.z
			local cross_a = e.axis == "x" and a.z or a.x
			local cross_b = e.axis == "x" and b.z or b.x
			-- (a descent is a lava channel's, Round 90 PACK: its corridor was kept clear of both
			-- floors' caverns when it was placed, grow)
			local ra, rb = a.reach, b.reach
			local lo = floor(along_a + ra) + 3
			local hi = floor(along_b - rb) - 3
			-- each end at its mouth's level (plan_relief); when the stairs between do not
			-- fit, both mouths at their caverns' heights
			local ya, yb = a.y + e.mouth[a.id], b.y + e.mouth[b.id]
			if not stair_run(floor(along_a + ra) + 3, floor(along_b - rb) - 3, abs(yb - ya), r) or
					(cross_a ~= cross_b and floor(along_a + ra) + 3 + abs(yb - ya) + 3 >
						floor(along_b - rb) - 6) then
				e.mouth[a.id], e.mouth[b.id] = 0, 0
				ya, yb = a.y, b.y
				for _, site in ipairs({a, b}) do
					for _, k in ipairs(site.soft or {}) do
						if k.edge == e.id then k.v = 0 end
					end
				end
			end
			local m = yb - ya -- rise toward +along
			local own = {a.id, b.id}
			-- a way bends, widens and rises between its caverns, calm inside them and at
			-- a dogleg's corners (raster.lua writers.seg)
			local calm_a, calm_b = floor(along_a + ra) + 8, floor(along_b - rb) - 8
			-- a dry way stops inside its caverns where their floor is sure to be (rmin - 2
			-- from the centre; a gallery's way runs on to its platform, a channel to its pool):
			-- the cavern's floor beyond is its own, with its relief
			local trim_a = (a.kind ~= "gallery" and not e.lava) and floor(along_a + a.rmin - 2) or nil
			local trim_b = (b.kind ~= "gallery" and not e.lava) and math.ceil(along_b - b.rmin + 2) or nil
			local function seg(sh)
				sh.t, sh.owners, sh.edge = "seg", own, e.id
				sh.amp, sh.ext, sh.roof, sh.seed = N.BEND, N.WIDEN, N.ROOF, r.int(1, 999999)
				-- a dry way's floor climbs and dips along it (a channel's never climbs)
				if not e.lava then sh.bump = N.BUMP end
				if sh.end_a then sh.trim_lo = trim_a end
				if sh.end_b then sh.trim_hi = trim_b end
				sh.end_a, sh.end_b = nil, nil
				ways[#ways + 1] = sh
				return sh
			end
			if cross_a == cross_b then
				local c = stair_run(lo, hi, abs(m), r)
				if not c then return nil, "edge " .. e.id .. ": the stairs do not fit" end
				local sh = seg({axis = e.axis, a1 = along_a, a2 = along_b, end_a = true, end_b = true,
					line = cross_a, s1 = ya, run = c, n = m, calm_lo = calm_a, calm_hi = calm_b})
				if e.lava then sh.trench = true end
			else
				-- a dogleg (dry ways only): the stairs right after a's side, then the leg
				if e.lava then return nil, "edge " .. e.id .. ": a channel off its line" end
				local c = lo
				local leg_lo = lo + abs(m) + 3
				if leg_lo > hi - 3 then return nil, "edge " .. e.id .. ": the dogleg does not fit" end
				local xm = r.int(leg_lo, hi - 3)
				seg({axis = e.axis, a1 = along_a, a2 = xm + 2, line = cross_a, s1 = ya, end_a = true,
					run = c, n = m, calm_lo = calm_a, calm_hi = xm - 4})
				local l1, l2 = min(cross_a, cross_b) - 1, max(cross_a, cross_b) + 2
				seg({axis = e.axis == "x" and "z" or "x", a1 = l1, a2 = l2, line = xm,
					s1 = yb, run = 0, n = 0, calm_lo = l1 + 6, calm_hi = l2 - 6})
				seg({axis = e.axis, a1 = xm - 1, a2 = along_b, line = cross_b, s1 = yb, end_b = true,
					run = 0, n = 0, calm_lo = xm + 5, calm_hi = calm_b})
			end
		end
	end
	-- 3. Ramps: a stairwell at the two caverns' axis port (N.well), with
	-- a connector from each cavern to its entrance at that cavern's level.
	for _, e in ipairs(g.edges) do
		if e.t == "ramp" then
			local up, lo = S[e.a], S[e.b]
			if up.k > lo.k then up, lo = lo, up end
			local legs, top, bottom = N.well(e, up, lo)
			for _, sh in ipairs(legs) do
				sh.t, sh.owners, sh.edge = "seg", {up.id, lo.id}, e.id
				sh.amp, sh.ext, sh.roof, sh.seed = 0, 0, N.ROOF, r.int(1, 999999)
				ramps[#ramps + 1] = sh
			end
			for _, cq in ipairs({{up, top}, {lo, bottom}}) do
				local c, q = cq[1], cq[2]
				local dx, dz = q.x - c.x, q.z - c.z
				local d = sqrt(dx * dx + dz * dz)
				local inner = c.rmin - 3
				ramps[#ramps + 1] = {t = "capsule", owners = {up.id, lo.id}, kind = "air",
					x1 = c.x + dx / d * inner, z1 = c.z + dz / d * inner, x2 = q.x, z2 = q.z,
					hw = 2.5, y1 = c.y, y2 = c.y + H - 1, edge = e.id, roof = N.ROOF, seed = r.int(1, 999999)}
			end
			e.ramp = {x = floor((top.x + bottom.x) / 2 + 0.5), z = floor((top.z + bottom.z) / 2 + 0.5),
				bottom = lo.y, top = up.y}
		end
	end
	-- 4. Drops: a shaft from a cavern's floor into the poison lake below it.
	local drops = {}
	for id = 1, #S do
		local lo = S[id]
		if lo.open and lo.drop_from then
			local up = S[lo.drop_from]
			if up.open and up.drop_planned then
				local v = soft_value(up, lo.x, lo.z, {x = lo.x, z = lo.z, r = 5})
				local d = {t = "disc", owners = {up.id, lo.id}, kind = "air", x = lo.x, z = lo.z,
					r = 2, y1 = lo.y + N.HEAD, y2 = up.y + v - 1}
				feats[#feats + 1] = d
				drops[#drops + 1] = {from = up.id, to = lo.id, x = lo.x, z = lo.z,
					top = up.y + v, bottom = lo.y - 1, level = v}
				up.drop = true
			end
		end
	end
	g.drops = drops
	-- 5. The caverns' features: pools, lakes, plateaus, causeways, bridges over the
	-- channels, pillars.
	for id = 1, #S do
		local s = S[id]
		if s.open then
			local own = {id}
			if s.type == "lava_lake" then
				local rl = s.rmin - 4
				s.lake = rl
				feats[#feats + 1] = {t = "disc", owners = own, kind = "lava_lake", x = s.x,
					z = s.z, r = rl, y1 = s.y - 3, y2 = s.y - 1, amp_in = 0.15, seed = s.seed + 5}
				feats[#feats + 1] = {t = "disc", owners = own, kind = "brimstone", x = s.x,
					z = s.z, r = 4, y1 = s.y - 3, y2 = s.y - 1}
				local d = FREE_DIAG[1]
				local reach = (s.r - 1) * 0.7071
				feats[#feats + 1] = {t = "capsule", owners = own, kind = "brimstone",
					x1 = s.x, z1 = s.z, x2 = s.x + d[1] * reach, z2 = s.z + d[2] * reach,
					hw = 2, y1 = s.y - 3, y2 = s.y - 1}
				s.plateau = {x = s.x, y = s.y, z = s.z, r = 4}
			elseif s.type == "poison_lake" then
				local rl = min(11, s.rmin - 4)
				s.lake = rl
				feats[#feats + 1] = {t = "disc", owners = own, kind = "poison_lake", x = s.x,
					z = s.z, r = rl, y1 = s.y - 4, y2 = s.y - 1, amp_in = 0.15, seed = s.seed + 5}
			elseif s.channel then
				feats[#feats + 1] = {t = "disc", owners = own, kind = "pool", x = s.x, z = s.z,
					r = 4, y1 = s.y - 2, y2 = s.y - 1}
			end
			if s.type == "statue_gallery" then
				for _, d in ipairs(FREE_DIAG) do
					for _, a in ipairs(STATUE_AT) do
						local px, pz = s.x + d[1] * a, s.z + d[2] * a
						feats[#feats + 1] = {t = "box", owners = own, kind = "brimstone",
							x1 = px, x2 = px + 1, z1 = pz, z2 = pz + 1, y1 = s.y - 3 + N.REL_LO,
							y2 = s.top}
					end
				end
			end
		end
	end
	-- bridges over a channel's trench, one per channel tunnel in each of its caverns
	for _, e in ipairs(g.edges) do
		if e.lava then
			for _, pair in ipairs({{e.a, e.b}, {e.b, e.a}}) do
				local s, o = S[pair[1]], S[pair[2]]
				local sign
				if e.axis == "x" then sign = o.x > s.x and 1 or -1 else sign = o.z > s.z and 1 or -1 end
				local inner = s.lake or 4
				local d = floor((inner + s.rmin) / 2)
				local a1 = sign == 1 and d - 1 or -d - 2
				local box = {t = "box", owners = {s.id}, kind = "brimstone", y1 = s.y - 1,
					y2 = s.y - 1}
				if e.axis == "x" then
					box.x1, box.x2, box.z1, box.z2 = s.x + a1, s.x + a1 + 3, s.z - 1, s.z
				else
					box.z1, box.z2, box.x1, box.x2 = s.z + a1, s.z + a1 + 3, s.x - 1, s.x
				end
				feats[#feats + 1] = box
				-- the channel's ways out keep two nodes off its crossing (raster.lua NICHE)
				local t1 = (e.axis == "x" and s.x or s.z) + a1
				for _, sh in ipairs(ways) do
					if sh.edge == e.id and sh.trench then
						sh.no_niche = sh.no_niche or {}
						sh.no_niche[#sh.no_niche + 1] = {t1 - 2, t1 + 5}
					end
				end
			end
		end
	end
	-- 5b. A way out of every lake and pool (raster.lua writers.exit, proofs.lua exits): a
	-- swimmer steps only onto a node of the liquid's top row, so at chosen points of the
	-- shore a shelf of rock lies in that row with stairs up to the bank (a lava lake, two
	-- rows down, gets a step between). Written last, so nothing overwrites them. The
	-- writer drops an exit whose bank cells would lie on a channel's lanes (`strips`: the
	-- lanes -1 .. 4 off its line, from the cavern's centre toward the other cavern) or
	-- any of whose cells on or by a lava lake's plateau; a lava lake's causeway serves as
	-- a bank like the shore (its top gets the stairs).
	-- Candidate directions: poison lakes every 90 degrees, lava lakes every 22.5, turned by
	-- the site's own seed; pools every 45 from the diagonals.
	local exits = {}
	for _, f in ipairs(feats) do
		local kind = f.t == "disc" and f.kind
		if kind == "poison_lake" or kind == "lava_lake" or kind == "pool" then
			local s = S[f.owners[1]]
			local strips = {}
			for _, eid in ipairs(s.edges) do
				local e = g.edges[eid]
				if e.lava then
					local o = S[e.a == s.id and e.b or e.a]
					local sign
					if e.axis == "x" then sign = o.x > s.x and 1 or -1 else sign = o.z > s.z and 1 or -1 end
					strips[#strips + 1] = {axis = e.axis, sign = sign, at = e.axis == "x" and s.x or s.z,
						line = e.axis == "x" and s.z or s.x}
				end
			end
			local causeway
			if kind == "lava_lake" then
				local d = FREE_DIAG[1]
				local reach = (s.r - 1) * 0.7071
				causeway = {x1 = s.x, z1 = s.z, x2 = s.x + d[1] * reach, z2 = s.z + d[2] * reach, hw = 2}
			end
			local count, phase = 4, (s.seed % 90) / 90 * math.pi / 2
			if kind == "lava_lake" then count, phase = 16, (s.seed % 45) / 45 * math.pi / 8 end
			if kind == "pool" then count, phase = 8, math.pi / 4 end
			local dirs = {}
			-- ways out keep off the hall's waystone (a lake takes no stairwell, grow)
			local keep = {}
			if s.waystone then keep[#keep + 1] = {x = s.waystone.x, z = s.waystone.z, r = N.WAYSTONE_KEEP + 1} end
			exits[#exits + 1] = {t = "exit", owners = f.owners, x = f.x, z = f.z, r = f.r, keep = keep,
				amp_in = f.amp_in or 0, seed = f.seed or 0, dirs = dirs,
				w = f.y1 + (kind == "poison_lake" and 2 or 0), k = kind == "lava_lake" and 2 or 1,
				strips = strips, causeway = causeway, plateau = kind == "lava_lake" and 4 or nil}
			local function exit(ux, uz, sx, sz) dirs[#dirs + 1] = {ux, uz, sx, sz} end
			-- first on both sides of a causeway near the shore, where the lava narrows between
			-- it and the shore: toward it from the lava, and from it out across the lava
			if causeway then
				local d = FREE_DIAG[1]
				local ax, az = d[1] * 0.7071, d[2] * 0.7071
				local px, pz = -az, ax
				-- (and every 4 nodes farther in along a long causeway, clear of the plateau:
				-- size B's altar lake left pockets between its causeway and the shore)
				for _, sg in ipairs({1, -1}) do
					local alongs = {f.r - 3}
					for along = f.r - 7, 9, -4 do alongs[#alongs + 1] = along end
					for _, along in ipairs(alongs) do
						exit(-sg * px, -sg * pz, floor(s.x + ax * along + sg * px * 5 + 0.5),
							floor(s.z + az * along + sg * pz * 5 + 0.5))
					end
					for _, a2 in ipairs({f.r - 1, f.r - 3}) do
						exit(sg * px, sg * pz, floor(s.x + ax * a2 + 0.5), floor(s.z + az * a2 + 0.5))
					end
					for a2 = f.r - 7, 9, -4 do
						exit(sg * px, sg * pz, floor(s.x + ax * a2 + 0.5), floor(s.z + az * a2 + 0.5))
					end
				end
			end
			-- then beside each channel's lanes, out along it (where the lake runs into its
			-- inflow, the shore beside the lanes is the only shore there)
			for _, st in ipairs(strips) do
				for _, lat in ipairs({-2, 5}) do
					if st.axis == "x" then exit(st.sign, 0, s.x, s.z + lat) else exit(0, st.sign, s.x + lat, s.z) end
				end
			end
			for k = 0, count - 1 do
				local a = phase + k * 2 * math.pi / count
				exit(math.cos(a), math.sin(a))
			end
		end
	end
	-- 6. The galleries' bridges over their chasms: an arm per way and a platform.
	for id = 1, #S do
		local s = S[id]
		if s.open and s.kind == "gallery" then
			local own = {id, s.chasm}
			slabs[#slabs + 1] = {t = "blob", owners = own, x = s.x, z = s.z, r = 2, y = s.y,
				seed = r.int(1, 999999)}
			for _, eid in ipairs(s.edges) do
				local e = g.edges[eid]
				local o = S[e.a == id and e.b or e.a]
				local reach = s.reach + 2
				local sign
				if e.axis == "x" then sign = o.x > s.x and 1 or -1 else sign = o.z > s.z and 1 or -1 end
				local c0 = e.axis == "x" and s.x or s.z
				slabs[#slabs + 1] = {t = "span", owners = own, axis = e.axis,
					a1 = min(c0, c0 + sign * reach), a2 = max(c0, c0 + sign * reach),
					line = e.axis == "x" and s.z or s.x, y = s.y, ragged = 2, seed = r.int(1, 999999),
					c0 = c0, pr = 2, rmin = s.rmin}
			end
		end
	end
	for _, list in ipairs({domes, ways, ramps, feats, slabs, exits}) do
		for _, sh in ipairs(list) do add(sh) end
	end
	return shapes
end

-- ---- placements as data (MOBS reads them; nothing is spawned here) ------------------
-- Every cavern but the arrival hall holds at least one creature (Round 90 SIZE, the user's
-- ruling "no empty rooms"; proofs.lua "occupied"): the mini-boss, a pack, or worms
-- (lurks), in an arrangement chosen per cavern from those its type allows, never the
-- same as a neighbour's where another fits (N.ARRANGEMENTS; `arrangement` on the site,
-- `spot` on each placement):
--   a pack stands at its cavern's centre (the pack rule's premise: a small cavern, its
--     reach within `notice`; proofs.lua pack), in a cavern the lava runs through on the
--     bank's diagonal beside the pool ("bank"), its size from PACK_SIZES (`size`);
--   a worm stands on a diagonal free of ramps and ways ("diagonal"), in the middle of a
--     statue gallery or between its statues ("statues"), on a lava lake's island
--     ("island"), or on a lake's shore away from its ways ("shore");
--   every creature's `place` is the disc MOBS holds it to with its leash box: the whole
--     cavern ({x, z, r} = its centre and reach) while the worm's shot covers that from its
--     spot (spot's distance + reach within PLACE_R; nether_cast.lua: spit_range), else the
--     disc of PLACE_R round the worm (its box that disc's), in a large cavern.
N.PACK_SIZES = {2, 2, 2, 3, 3, 3, 3, 4, 4, 5}
N.PLACE_R = 21
-- What a cavern's type holds (Round 90 GEN2, the user's ruling 16 of 2026-12-01: worms
-- stand with a mobile pack, a cavern of worms alone is the exception): the arrangements
-- tried first, unlike every neighbour's where one fits, and `worms only` after them where
-- none of those fits (a statue gallery larger than the pack rule's reach, a pack's spot
-- by a drop's hole or too near the hall; before GEN2 a worm field held a pack with the
-- chance 0.7, a plain or a chasm worms alone as often as a pack, a statue gallery never
-- a pack).
N.ARRANGEMENTS = {
	worm_field = {"pack+worms"},
	sulphur_grotto = {"pack", "worm"}, -- the worm only where the lava runs through
	plain = {"pack", "pack+worm"},
	chasm = {"pack", "pack+worm"},
	statue_gallery = {"pack+worms"},
	poison_lake = {"shore", "shores"}, -- packs (the user's ruling 8: no worm on a lake)
	lava_lake = {"island", "island+shore"},
	altar = {"shore", "shores"},
}
N.WORMS_ONLY = {worm_field = {"worms"}, plain = {"worms"}, chasm = {"worm"},
	statue_gallery = {"worms"}}
local function build_placements(p, r, g)
	local S = g.sites
	local calm = N.calm_zone(S[g.hall])
	local pl = {packs = {}, bosses = {}, pois = {}, gas = {}, lurks = {}}
	-- a creature's box: its cavern's whole space, the floor's lowest level (REL_LO) and
	-- its support included, up to the roof that follows the floor (proofs.lua leash)
	local function leash(s)
		return {min = {x = floor(s.x - s.reach), y = s.y + N.REL_LO - 1, z = floor(s.z - s.reach)},
			max = {x = floor(s.x + s.reach + 0.999), y = s.top,
				z = floor(s.z + s.reach + 0.999)}}
	end
	local function whole(s) return {x = s.x, z = s.z, r = s.reach} end
	-- a worm's place and box at (x, z) in s: the whole cavern while its shot covers that,
	-- else the disc round it inside the cavern's reach (no way out of the cavern in it)
	local function worm_place(s, x, z)
		local dx, dz = x - s.x, z - s.z
		local d = sqrt(dx * dx + dz * dz)
		if d + s.reach <= N.PLACE_R then return whole(s), leash(s) end
		local pr = floor(min(N.PLACE_R, s.reach - d))
		local b = leash(s)
		b.min.x, b.max.x = x - pr, x + pr
		b.min.z, b.max.z = z - pr, z + pr
		return {x = x, z = z, r = pr}, b
	end
	for _, id in ipairs(g.boss_sites) do
		local s = S[id]
		pl.bosses[#pl.bosses + 1] = {id = "boss_" .. (#pl.bosses + 1), site = id,
			pos = {x = s.x, y = s.y + soft_value(s, s.x, s.z, {x = s.x, z = s.z, r = N.PLATEAU}),
				z = s.z}, leash = leash(s), place = whole(s), spot = "centre"}
		s.arrangement = "boss"
	end
	-- the directions (unit x, z) of what leaves a cavern: its ways (a floor way or descent
	-- along its axis, a ramp toward its entrance, a channel toward the other cavern, the
	-- causeway of a lava lake) and a drop's hole (its position)
	local function exits_of(s)
		local out = {}
		for _, eid in ipairs(s.edges) do
			local e = g.edges[eid]
			local o = S[e.a == s.id and e.b or e.a]
			local dx, dz
			if e.t == "ramp" and e.ramp then
				dx, dz = e.ramp.x - s.x, e.ramp.z - s.z
			elseif e.axis == "x" then
				dx, dz = o.x > s.x and 1 or -1, 0
			else
				dx, dz = 0, o.z > s.z and 1 or -1
			end
			local n = sqrt(dx * dx + dz * dz)
			if n > 0 then out[#out + 1] = {dx / n, dz / n} end
		end
		if s.type == "lava_lake" then out[#out + 1] = {FREE_DIAG[1][1] * 0.7071, FREE_DIAG[1][2] * 0.7071} end
		return out
	end
	local hole = {}
	for _, d in ipairs(g.drops or {}) do hole[d.from] = d end
	local function clear_of_hole(s, x, z, m)
		local d = hole[s.id]
		return not d or (x - d.x) * (x - d.x) + (z - d.z) * (z - d.z) >= m * m
	end
	-- the spots of an arrangement in s, or nil when one does not fit: {kind, x, z, spot}
	local function spots_of(s, name)
		local out = {}
		local function add(kind, x, z, spot)
			out[#out + 1] = {kind = kind, x = floor(x + 0.5), z = floor(z + 0.5), spot = spot}
		end
		local packs = name:find("pack") ~= nil
		local lake_packs = s.type == "poison_lake"
		-- (a statue gallery holds a pack at its centre only where the pack rule's premise
		-- holds, its reach within `notice`, and no lava's pool lies there: its statues stand
		-- on the free diagonals where a channel's cavern puts its pack; with
		-- `gallery_guards` a larger one holds its pack there as a guard, outside the rule
		-- like a poison lake's guards, proofs.lua pack)
		local guard = false
		if packs and s.type == "statue_gallery" and (s.channel or s.reach > p.notice - 1) then
			if s.channel or not p.gallery_guards then return nil end
			guard = true
		end
		if packs then
			-- (a grotto the lava runs through has its pool in the middle and its gas on the
			-- free diagonals: no spot keeps a pack's rule there, a worm stands in it)
			if s.channel and s.type == "sulphur_grotto" then return nil end
			if s.channel then
				-- beside the pool, on the bank's free diagonal (the lanes lie -1 .. 4 off
				-- the channel's lines through the centre)
				add("pack", s.x + FREE_DIAG[1][1] * 4, s.z + FREE_DIAG[1][2] * 4, "bank")
			else
				add("pack", s.x, s.z, guard and "guard" or "centre")
			end
			if not clear_of_hole(s, out[1].x, out[1].z, 7) then return nil end
		end
		local worms = name:match("worms?$") and (name:find("worms") and 2 or 1) or 0
		if s.type == "statue_gallery" then
			if worms == 1 then
				-- (the lava's pool lies in the middle of a gallery it runs through)
				if s.channel then return nil end
				add("lurk", s.x, s.z, "statues")
			else
				for _, d in ipairs(FREE_DIAG) do add("lurk", s.x + d[1] * 6, s.z + d[2] * 6, "statues") end
			end
			for _, sp in ipairs(out) do
				if not clear_of_hole(s, sp.x, sp.z, 5) then return nil end
			end
		elseif s.type == "sulphur_grotto" and worms > 0 then
			if not s.channel then return nil end
			-- beside the pool on a ramp's diagonal, the one no ramp leaves by where it can
			-- (the lanes lie -1 .. 4 off the lines; the worm's shot covers the cavern from it)
			local q = 1
			for _, d in ipairs(exits_of(s)) do
				if d[1] > 0.5 and d[2] > 0.5 then q = -1 end
			end
			add("lurk", s.x + q * 4, s.z + q * 4, "bank")
		elseif worms > 0 then
			-- on the free diagonals (a pack's bank spot takes the first), clear of a hole
			local a = floor((s.rmin - 2) * 0.7071)
			local cand = {}
			for i, d in ipairs(FREE_DIAG) do
				local x, z = s.x + d[1] * a, s.z + d[2] * a
				if clear_of_hole(s, x, z, 5) and not (packs and s.channel and i == 1) then
					cand[#cand + 1] = {x, z}
				end
			end
			if #cand < worms then return nil end
			if worms == 1 and #cand == 2 and r.chance(0.5) then cand[1] = cand[2] end
			for i = 1, worms do add("lurk", cand[i][1], cand[i][2], "diagonal") end
		end
		if name:find("island") then add("lurk", s.x, s.z, "island") end
		local shores = name:find("shores") and 2 or (name:find("shore") and 1 or 0)
		if shores > 0 then
			-- on the shore (a lake's edge plus two), at least 40 degrees (else 25) from every
			-- way out and the causeway, two of them at least 120 degrees apart
			local rho = (s.lake or s.rmin - 4) + 2
			local dirs = exits_of(s)
			local cand = {}
			local turn = r.int(0, 23)
			for _, cos_min in ipairs({0.766, 0.906}) do
				if #cand == 0 then
					for k = 0, 23 do
						local a = (k + turn) % 24 * math.pi / 12
						local ux, uz = math.cos(a), math.sin(a)
						local ok = true
						for _, d in ipairs(dirs) do
							if ux * d[1] + uz * d[2] > cos_min then ok = false end
						end
						if ok then cand[#cand + 1] = {a = a, x = s.x + ux * rho, z = s.z + uz * rho} end
					end
				end
			end
			if #cand == 0 then return nil end
			-- (a poison lake's guards are Wicklings: no shot reaches a boat from its own
			-- shore, the user's ruling 8)
			local kind = lake_packs and "pack" or "lurk"
			add(kind, cand[1].x, cand[1].z, "shore")
			if shores == 2 then
				local second
				for i = 2, #cand do
					local da = abs(cand[i].a - cand[1].a)
					if da > math.pi then da = 2 * math.pi - da end
					if da >= 2 * math.pi / 3 then second = cand[i]; break end
				end
				if not second then return nil end
				add(kind, second.x, second.z, "shore")
			end
		end
		-- every spot: ground its cavern's zones hold at one level, and the hall calm
		for _, sp in ipairs(out) do
			local lo, hi = bounds_over(s, {x = sp.x, z = sp.z, r = 0})
			if lo > hi or N.calm_dist(calm, sp.x, s.y, sp.z) < (sp.kind == "pack" and p.notice + 1 or N.CALM.lurk) then
				return nil
			end
		end
		return out
	end
	-- the arrangement of every cavern, in a shuffled order, each unlike its neighbours'
	-- where one of its type's fits (a pack's size counts)
	local order = {}
	for id = 1, #S do
		local s = S[id]
		if s.open and s.kind ~= "gallery" and s.kind ~= "hall" and not s.boss then
			order[#order + 1] = id
		end
	end
	r.shuffle(order)
	local chosen = {}
	for _, id in ipairs(order) do
		local s = S[id]
		local opts = {}
		for _, name in ipairs(N.ARRANGEMENTS[s.altar and "altar" or s.type]) do
			opts[#opts + 1] = name
		end
		r.shuffle(opts)
		local size = N.PACK_SIZES[r.int(1, #N.PACK_SIZES)]
		local taken = {}
		for _, n in ipairs(neighbours(g, id)) do
			if chosen[n] then taken[chosen[n]] = true end
		end
		local pick, pick_spots
		for _, list in ipairs({opts, N.WORMS_ONLY[s.type] or {}}) do
			for pass = 1, 2 do
				for _, name in ipairs(list) do
					local sig = name .. (name:find("pack") and size or "")
					if not pick and (pass == 2 or not taken[sig]) then
						local sp = spots_of(s, name)
						if sp then pick, pick_spots = name, sp end
					end
				end
			end
		end
		if not pick and s.type ~= "poison_lake" then
			-- a drop's hole next to every spot, or the hall too near (COMPACT): one worm on
			-- the hole's far side of the centre (else the hall's, at rmin - 3 out), else
			-- turned from there by 22.5 degrees at a time to either side, at the first spot
			-- 5 clear of the hole, of a statue by one node, of a gas cloud's spot by 4, whose
			-- ground the cavern's zones hold at one level (no zone binds it against another:
			-- its level on the nodes is the level its pos is given), out of the hall's reach
			local d = hole[id] or S[g.hall]
			local dx, dz = s.x - d.x, s.z - d.z
			local n = sqrt(dx * dx + dz * dz)
			if n < 1 then dx, dz, n = 1, 0, 1 end
			-- (PACK step 3: at rmin - 3, then the other distances inside the narrowest radius,
			-- the outer ones first: a cavern close to the hall found no spot at rmin - 3 alone)
			local dists = {hole[id] and min(5, s.rmin - 3) or s.rmin - 3}
			if not hole[id] then
				for a2 = s.rmin - 1, 2, -1 do if a2 ~= s.rmin - 3 then dists[#dists + 1] = a2 end end
			end
			-- (every distance first off the ways' mouth bands, then on them: a cavern near the
			-- hall may have no other spot, PACK fix round 2)
			local tries = {}
			for _, strict in ipairs({true, false}) do
				for _, a in ipairs(dists) do tries[#tries + 1] = {a, strict} end
			end
			for _, try in ipairs(tries) do
				local a, strict = try[1], try[2]
				if pick then break end
				local a0 = math.atan2(dz, dx)
				for k = 0, 15 do
					local x, z
					if k == 0 then
						x, z = floor(s.x + dx / n * a + 0.5), floor(s.z + dz / n * a + 0.5)
					else
						local ang = a0 + (k % 2 == 1 and 1 or -1) * floor((k + 1) / 2) * math.pi / 8
						x, z = floor(s.x + math.cos(ang) * a + 0.5), floor(s.z + math.sin(ang) * a + 0.5)
					end
					local ok = clear_of_hole(s, x, z, 5)
					if ok and s.type == "statue_gallery" then
						for _, fd in ipairs(FREE_DIAG) do
							for _, sa in ipairs(STATUE_AT) do
								local px, pz = s.x + fd[1] * sa, s.z + fd[2] * sa
								if x >= px - 1 and x <= px + 2 and z >= pz - 1 and z <= pz + 2 then ok = false end
							end
						end
					end
					if ok and s.type == "sulphur_grotto" then
						local ga = floor(s.rmin / 2)
						for _, fd in ipairs(FREE_DIAG) do
							local gx, gz = s.x + fd[1] * ga - x, s.z + fd[2] * ga - z
							if gx * gx + gz * gz < 16 then ok = false end
						end
					end
					-- (and off every way's mouth band where it can, PACK fix round 1)
					for _, k in ipairs(strict and s.soft or {}) do
						if ok and k.edge and zone_dist(k, x, z) <= 1 then ok = false end
					end
					if ok then
						local lo, hi = bounds_over(s, {x = x, z = z, r = 1})
						ok = lo <= hi and N.calm_dist(calm, x, s.y, z) >= N.CALM.lurk
					end
					if ok then
						pick, pick_spots = "worm", {{kind = "lurk", x = x, z = z, spot = hole[id] and "hole" or "far"}}
						break
					end
				end
			end
		end
		if pick then
			s.arrangement = pick
			chosen[id] = pick .. (pick:find("pack") and size or "")
			for _, sp in ipairs(pick_spots) do
				if sp.kind == "pack" then
					pl.packs[#pl.packs + 1] = {id = "pack_" .. (#pl.packs + 1), site = id,
						type = s.type, pos = {x = sp.x, y = s.y + soft_value(s, sp.x, sp.z,
							{x = sp.x, z = sp.z, r = 1}), z = sp.z}, leash = leash(s),
						place = whole(s), notice = p.notice, size = size, spot = sp.spot}
				end
			end
			s.worm_spots = {}
			for _, sp in ipairs(pick_spots) do
				if sp.kind == "lurk" then s.worm_spots[#s.worm_spots + 1] = sp end
			end
		end
	end
	-- places of interest: `pois` per floor, each in a free cavern of its kind's type (not
	-- the hall, not a mini-boss's) whose centre is ground (no lava's pool in the middle, no
	-- drop's hole within 5 of it), the kinds taken in turn from a shuffled list so that
	-- every kind recurs over the floors, never beside another of its kind
	local used = {[g.hall] = true}
	for _, b in ipairs(pl.bosses) do used[b.site] = true end
	local kinds = {}
	for i = 1, #POI_OF do kinds[i] = POI_OF[i] end
	r.shuffle(kinds)
	local turn = 0
	local site_order = {}
	for id = 1, #S do site_order[#site_order + 1] = id end
	r.shuffle(site_order)
	local poi_at = {}
	for k = 1, p.floors do
		local placed, tries = 0, 0
		while placed < p.pois and tries < #kinds do
			local po = kinds[turn % #kinds + 1]
			turn = turn + 1
			tries = tries + 1
			for _, id in ipairs(site_order) do
				local s = S[id]
				local near = false
				for _, n in ipairs(neighbours(g, id)) do
					if poi_at[n] == po[1] then near = true end
				end
				-- (and whose centre the cavern's zones hold at one level: where a soft and a
				-- hard zone bind it apart, the relief takes the hard one's level and the place
				-- would stand in a stair, Round 90 GEN2)
				local level_ok = true
				if s.rel then
					local lo, hi = bounds_over(s, {x = s.x, z = s.z, r = 0})
					level_ok = lo <= hi
				end
				if s.open and s.k == k and s.type == po[2] and not used[id] and not near and
						not s.channel and clear_of_hole(s, s.x, s.z, 5) and level_ok then
					used[id], poi_at[id] = true, po[1]
					pl.pois[#pl.pois + 1] = {kind = po[1], site = id,
						pos = {x = s.x, y = s.y + (s.rel and soft_value(s, s.x, s.z,
							{x = s.x, z = s.z, r = 1.5}) or 0), z = s.z}}
					placed, tries = placed + 1, 0
					break
				end
			end
		end
	end
	-- gas over the sulphur grottos, the worms at their spots (above)
	for id = 1, #S do
		local s = S[id]
		if s.open and s.type == "sulphur_grotto" then
			for _, d in ipairs(FREE_DIAG) do
				local a = floor(s.rmin / 2)
				local gx, gz = s.x + d[1] * a, s.z + d[2] * a
				pl.gas[#pl.gas + 1] = {id = "gas_" .. (#pl.gas + 1), site = id,
					pos = {x = gx, y = s.y + soft_value(s, gx, gz, {x = gx, z = gz, r = 1.5}) + 1, z = gz},
					radius = N.GAS_RADIUS}
			end
		end
		for _, sp in ipairs(s.worm_spots or {}) do
			local place, box = worm_place(s, sp.x, sp.z)
			pl.lurks[#pl.lurks + 1] = {site = id, pos = {x = sp.x,
				y = s.y + soft_value(s, sp.x, sp.z, {x = sp.x, z = sp.z, r = 1}), z = sp.z},
				leash = box, place = place, spot = sp.spot}
		end
	end
	return pl
end

-- ---- the checks every layout passes before it may reach the world ------------------
local function shape_box(sh)
	local t = sh.t
	if t == "dome" then
		-- the relief lowers the floor by -REL_LO at most: its support row below that
		return {x1 = sh.x - sh.reach, x2 = sh.x + sh.reach, z1 = sh.z - sh.reach,
			z2 = sh.z + sh.reach, y1 = sh.y - 3 + N.REL_LO, y2 = sh.top}
	elseif t == "seg" then
		local s2 = sh.s1 + sh.n
		local y1 = min(sh.s1, s2) - (sh.trench and 2 or 1) - (sh.bump or 0)
		local y2 = max(sh.s1, s2) + N.HEAD - 1 + (sh.roof or 0) + (sh.bump or 0) + 1
		local spread = (sh.amp or 0) + (sh.ext or 0)
		local c1, c2 = sh.line - 1 - spread, sh.line + (sh.trench and 4 or 2) + spread
		if sh.axis == "x" then
			return {x1 = sh.a1, x2 = sh.a2, z1 = c1, z2 = c2, y1 = y1, y2 = y2}
		end
		return {z1 = sh.a1, z2 = sh.a2, x1 = c1, x2 = c2, y1 = y1, y2 = y2}
	elseif t == "span" then
		local c1, c2 = sh.line - 1 - sh.ragged, sh.line + 2 + sh.ragged
		if sh.axis == "x" then
			return {x1 = sh.a1, x2 = sh.a2, z1 = c1, z2 = c2, y1 = sh.y - 7, y2 = sh.y - 1}
		end
		return {z1 = sh.a1, z2 = sh.a2, x1 = c1, x2 = c2, y1 = sh.y - 7, y2 = sh.y - 1}
	elseif t == "exit" then
		return {x1 = sh.x - sh.r - 3, x2 = sh.x + sh.r + 3, z1 = sh.z - sh.r - 3,
			z2 = sh.z + sh.r + 3, y1 = sh.w, y2 = sh.w + sh.k}
	elseif t == "blob" then
		return {x1 = sh.x - sh.r - 2, x2 = sh.x + sh.r + 2, z1 = sh.z - sh.r - 2,
			z2 = sh.z + sh.r + 2, y1 = sh.y - 4, y2 = sh.y - 1}
	elseif t == "capsule" then
		return {x1 = floor(min(sh.x1, sh.x2) - sh.hw), x2 = floor(max(sh.x1, sh.x2) + sh.hw + 1),
			z1 = floor(min(sh.z1, sh.z2) - sh.hw), z2 = floor(max(sh.z1, sh.z2) + sh.hw + 1),
			y1 = sh.y1, y2 = sh.y2 + (sh.roof or 0)}
	elseif t == "disc" then
		return {x1 = sh.x - sh.r, x2 = sh.x + sh.r, z1 = sh.z - sh.r, z2 = sh.z + sh.r,
			y1 = sh.y1, y2 = sh.y2}
	end
	return {x1 = sh.x1, x2 = sh.x2, z1 = sh.z1, z2 = sh.z2, y1 = sh.y1, y2 = sh.y2}
end
N.shape_box = shape_box

local function meets(a, b, m)
	return a.x1 - m <= b.x2 and a.x2 + m >= b.x1 and a.z1 - m <= b.z2 and a.z2 + m >= b.z1 and
		a.y1 - m <= b.y2 and a.y2 + m >= b.y1
end

-- The boxes the collision test uses: a tunnel with stairs as its flat parts at their
-- heights and its stairs in pieces of eight cells, a connector in pieces of four nodes;
-- every other shape its box.
local function collision_boxes(sh)
	local b = shape_box(sh)
	if sh.t == "capsule" then
		local dx, dz = sh.x2 - sh.x1, sh.z2 - sh.z1
		local n = max(1, floor(sqrt(dx * dx + dz * dz) / 4 + 0.5))
		local parts = {}
		for k = 0, n - 1 do
			local ax, az = sh.x1 + dx * k / n, sh.z1 + dz * k / n
			local bx, bz = sh.x1 + dx * (k + 1) / n, sh.z1 + dz * (k + 1) / n
			parts[#parts + 1] = {x1 = floor(min(ax, bx) - sh.hw), x2 = floor(max(ax, bx) + sh.hw + 1),
				z1 = floor(min(az, bz) - sh.hw), z2 = floor(max(az, bz) + sh.hw + 1),
				y1 = sh.y1, y2 = sh.y2 + (sh.roof or 0)}
		end
		return parts
	end
	if sh.t ~= "seg" then return {b} end
	local m = sh.n > 0 and sh.n or -sh.n
	local low = sh.trench and 2 or 1
	local parts = {}
	local function part(a1, a2, s_lo, s_hi)
		if a1 > a2 then return end
		local q = {x1 = b.x1, x2 = b.x2, z1 = b.z1, z2 = b.z2, y1 = s_lo - low - (sh.bump or 0),
			y2 = s_hi + N.HEAD - 1 + (sh.roof or 0) + (sh.bump or 0) + 1}
		if sh.axis == "x" then q.x1, q.x2 = a1, a2 else q.z1, q.z2 = a1, a2 end
		parts[#parts + 1] = q
	end
	local s2 = sh.s1 + sh.n
	if m == 0 then
		parts[1] = b
	else
		part(sh.a1, sh.run - 1, sh.s1, sh.s1)
		for t = sh.run, sh.run + m - 1, 8 do
			local t2 = min(t + 7, sh.run + m - 1)
			local h1 = sh.s1 + (sh.n > 0 and (t - sh.run) or (sh.run - t))
			local h2 = sh.s1 + (sh.n > 0 and (t2 - sh.run + 1) or (sh.run - t2))
			part(t, t2, min(h1, h2) - 1, max(h1, h2) + 1)
		end
		part(sh.run + m, sh.a2, s2, s2)
	end
	-- where the way is calm (in and near its caverns) it does not bend: only its widening
	local calm = (sh.amp or 0) - 1
	if calm > 0 then
		local out = {}
		for _, q in ipairs(parts) do
			local a1, a2 = sh.axis == "x" and q.x1 or q.z1, sh.axis == "x" and q.x2 or q.z2
			local pieces = {{a1, min(a2, sh.calm_lo), true}, {max(a1, sh.calm_lo + 1),
				min(a2, sh.calm_hi - 1), false}, {max(a1, sh.calm_hi), a2, true}}
			for _, pc in ipairs(pieces) do
				if pc[1] <= pc[2] then
					local r = {x1 = q.x1, x2 = q.x2, z1 = q.z1, z2 = q.z2, y1 = q.y1, y2 = q.y2}
					if sh.axis == "x" then
						r.x1, r.x2 = pc[1], pc[2]
						if pc[3] then r.z1, r.z2 = r.z1 + calm, r.z2 - calm end
					else
						r.z1, r.z2 = pc[1], pc[2]
						if pc[3] then r.x1, r.x2 = r.x1 + calm, r.x2 - calm end
					end
					out[#out + 1] = r
				end
			end
		end
		parts = out
	end
	return parts
end

-- ---- the level, grown floor by floor (Round 90 PACK) -------------------------------
-- The user's ruling 14 (2026-11-30, after COMPACT): each floor is packed for itself, its
-- neighbours touch or are joined by a short neck, stairs stand where a cavern of the next
-- floor lies below. The level is grown, floor after floor, from what is already placed: a
-- new cavern is set at one of the four ports (+x, -x, +z, -z) of a placed one, at the
-- least distance their reaches and the way between them allow (`gap` nodes of rock rim to
-- rim by reach: 2 for an opening, a few more otherwise, a dogleg 13 and more; the hall's
-- ways 6 + `hall_way`), and only where nothing already placed meets it or its way (every
-- shape as a circle or boxes, the margins of `validate` and one more). So every way is as
-- short as it can be by construction, and no rule between floors holds a floor apart: the
-- next floor only starts from the places the floor above handed it:
--   the lava's inflow  the lava runs from the hall over `chain` channel ways a floor and
--                      descends by a straight stair channel (its two caverns aligned, the
--                      stairs one level a node) to the next floor's first cavern, which the
--                      floor above places; on the last floor it ends in the altar's lake,
--                      and `lakes` - 1 more lakes branch off it on the lower floors;
--   the stairwells     a cavern takes a stairwell (N.well) at one of its free ports, its
--                      entrance in the rim, where both floors leave room, and the next
--                      floor's cavern under it is placed with it (both reaches within
--                      WELL_REACH; no lake or grotto); tried toward `wells` a floor pair;
--   the chasms         a cavern grown beside one with a stairwell becomes a gallery with
--                      the chance `tall`; its chasm below is placed with it and joined by
--                      the same step to the cavern under that one (straight under the
--                      gallery's own way).
-- The growth takes the placed caverns nearest the level's middle first, so a floor packs
-- round it; it stops at `caverns` a floor. The types come from a deck dealt per floor
-- (each theme about as often), a large cavern (a poison lake, a statue gallery) taking
-- the next cavern nearest the middle where it fits. Then `loops` of the remaining pairs whose free
-- ports face each other within DOGLEG across and `loop_gap` apart are joined: a floor is a
-- maze (dead ends, loops), not every neighbour is joined. Returns the graph, or nil and
-- why.
N.SAFE = 1      -- the growth's margin past validate's
N.DOGLEG = 12   -- a way's two caverns lie at most this far apart across it (a dogleg)
N.SPAN_GAP = 6  -- a gallery's way: its bridge reaches 2 past the chasm (build_shapes 6)
N.CHANNEL_GAP = 8 -- a lava channel's floor way
-- The ways' direction from s toward o (the hall's distinct exits).
function N.way_dir(e, s, o)
	if e.axis == "x" then return o.x > s.x and "x+" or "x-" end
	return o.z > s.z and "z+" or "z-"
end
-- A cavern's ports: {dx, dz, axis, its key, the facing key}.
local PORTS = {{1, 0, "x", "x+", "x-"}, {-1, 0, "x", "x-", "x+"}, {0, 1, "z", "z+", "z-"},
	{0, -1, "z", "z-", "z+"}}
-- The largest reach of the caverns a stairwell joins, the types that take none (a lake's
-- liquid, a grotto's gas) and those the cavern below it takes.
N.WELL_REACH = 24
local NO_WELL = {poison_lake = true, lava_lake = true, sulphur_grotto = true}
local WELL_BELOW = {"statue_gallery", "worm_field", "plain"}
local SMALL_DRY = {"worm_field", "plain"}

-- What is placed, as circles and boxes with their rows and owners (sets of sites), in
-- cells of CELL nodes. `hit` gives the first stored piece one of `list` meets: none that
-- shares an owner, rows within 2, circles and boxes as validate's `near` with SAFE more
-- (two circles as validate's).
local CELL = 32
local function new_store()
	local cells, st = {}, {}
	local function range(o)
		return floor(o.x1 / CELL), floor(o.x2 / CELL), floor(o.z1 / CELL), floor(o.z2 / CELL)
	end
	function st.add(list)
		for _, o in ipairs(list) do
			local x1, x2, z1, z2 = range(o)
			for cz = z1, z2 do
				for cx = x1, x2 do
					local key = cz * 100000 + cx
					local l = cells[key]
					if not l then l = {}; cells[key] = l end
					l[#l + 1] = o
				end
			end
		end
	end
	local function clash(a, b)
		-- (a piece `domes_only` shares its owners' domes, not their ways: a stairwell's legs)
		if not ((a.domes_only and not b.c) or (b.domes_only and not a.c)) then
			for s in pairs(a.own) do if b.own[s] then return false end end
		end
		if a.y1 - 2 > b.y2 or a.y2 + 2 < b.y1 then return false end
		local m = 2 + N.SAFE
		if a.c and b.c then
			-- (two caverns: validate's own rule, exact; an opening keeps 2 nodes of rock)
			local dx, dz, rr = a.c.x - b.c.x, a.c.z - b.c.z, a.c.r + b.c.r + 2
			return dx * dx + dz * dz < rr * rr
		elseif a.c or b.c then
			local c, q = a.c or b.c, a.c and b or a
			local dx = max(q.x1 - c.x, 0, c.x - q.x2)
			local dz = max(q.z1 - c.z, 0, c.z - q.z2)
			return dx * dx + dz * dz < (c.r + m) * (c.r + m)
		end
		local mm = 1 + N.SAFE
		return a.x1 - mm <= b.x2 and a.x2 + mm >= b.x1 and a.z1 - mm <= b.z2 and a.z2 + mm >= b.z1
	end
	function st.hit(list)
		for _, o in ipairs(list) do
			local x1, x2, z1, z2 = range(o)
			for cz = z1 - 1, z2 + 1 do
				for cx = x1 - 1, x2 + 1 do
					for _, q in ipairs(cells[cz * 100000 + cx] or {}) do
						if clash(o, q) then return q end
					end
				end
			end
		end
	end
	return st
end
local function own_of(a, b)
	local t = {[a] = true}
	if b then t[b] = true end
	return t
end
local function cyl(s, own)
	local r = s.reach
	return {c = {x = s.x, z = s.z, r = r}, x1 = s.x - r, x2 = s.x + r, z1 = s.z - r, z2 = s.z + r,
		y1 = s.y + N.REL_LO - 3, y2 = s.top, own = own}
end
local function cube(b, own)
	return {x1 = b.x1, x2 = b.x2, z1 = b.z1, z2 = b.z2, y1 = b.y1, y2 = b.y2, own = own}
end
-- A cavern's room: its circle, and a lake's square of its liquid and ways out (shape_box of
-- its disc and its exit: their corners lie past the reach of a round lake).
local function room(s, own)
	local list = {cyl(s, own)}
	local lake = (s.type == "lava_lake" and s.rmin - 4) or (s.type == "poison_lake" and min(11, s.rmin - 4))
	if lake then
		local h = lake + 3
		list[2] = {x1 = s.x - h, x2 = s.x + h, z1 = s.z - h, z2 = s.z + h, y1 = s.y - 4, y2 = s.y + 2, own = own}
	end
	return list
end
-- A floor way's (or a descent's) room between sites a and b along `axis`: from centre to
-- centre, its lanes as build_shapes and collision_boxes give them (calm while it is short,
-- a channel's trench two more), the rows its mouths, bumps and roof may take.
local function way_room(a, b, axis, lava)
	local la, lb = axis == "x" and a.z or a.x, axis == "x" and b.z or b.x
	local pa, pb = axis == "x" and a.x or a.z, axis == "x" and b.x or b.z
	local w1, w2 = N.BEND + N.WIDEN + 1, N.BEND + N.WIDEN + 2
	if la == lb and abs(pb - pa) - a.reach - b.reach <= 14 then w1, w2 = w1 - 3, w2 - 3 end
	if lava then w2 = w2 + 2 end
	local o = {y1 = min(a.y, b.y) + N.REL_LO - 5,
		y2 = max(a.y, b.y) + N.REL_HI + N.HEAD + N.ROOF + N.BUMP + 1, own = own_of(a, b)}
	local c1, c2 = min(la, lb) - w1, max(la, lb) + w2
	if axis == "x" then
		o.x1, o.x2, o.z1, o.z2 = min(pa, pb), max(pa, pb), c1, c2
	else
		o.z1, o.z2, o.x1, o.x2 = min(pa, pb), max(pa, pb), c1, c2
	end
	return o
end
-- A descent's room (a lava channel from a down to b): its pieces as build_shapes writes
-- them, the stair run at either place it may take.
local function descent_room(a, b, axis)
	if (axis == "x" and b.x < a.x) or (axis == "z" and b.z < a.z) then a, b = b, a end
	local pa, pb = axis == "x" and a.x or a.z, axis == "x" and b.x or b.z
	local lo, hi = floor(pa + a.reach) + 3, floor(pb - b.reach) - 3
	local list, own = {}, own_of(a, b)
	for run = lo, min(lo + 1, hi) do
		local sh = {t = "seg", axis = axis, a1 = pa, a2 = pb, line = axis == "x" and a.z or a.x,
			s1 = a.y, n = b.y - a.y, run = run, trench = true, amp = N.BEND, ext = N.WIDEN,
			roof = N.ROOF, calm_lo = lo + 5, calm_hi = hi - 5}
		for _, bx in ipairs(collision_boxes(sh)) do list[#list + 1] = cube(bx, own) end
	end
	return list
end
-- A stairwell from a (above) down to b (under it) at their axis port pt, its legs side
-- by side toward `side` (PACK step 3; a corner before, with connectors of some 13 nodes
-- each): the entrance `E` out along the port, the larger reach less 2, so the stairs (from
-- 3 past the entrance) start past both caverns and the entrance lies in their rim. Its
-- pieces as build_shapes writes them, owned by both caverns (the flat ends reach into
-- them like a way's mouth), and the connector from each cavern's centre.
local function well_room(a, b, pt, side)
	local E = max(a.reach, b.reach) - 2
	local shaft = {x = a.x + pt[1] * E, z = a.z + pt[2] * E, axis = pt[3], qa = pt[1] + pt[2], qc = side}
	local legs, top, bottom = N.well({shaft = shaft}, a, b)
	local own, list = own_of(a, b), {}
	for _, sh in ipairs(legs) do
		sh.t, sh.amp, sh.ext, sh.roof = "seg", 0, 0, N.ROOF
		for _, bx in ipairs(collision_boxes(sh)) do
			local o = cube(bx, own)
			o.domes_only = true
			list[#list + 1] = o
		end
	end
	for _, cq in ipairs({{a, top}, {b, bottom}}) do
		local c, t = cq[1], cq[2]
		local cap = {t = "capsule", x1 = c.x, z1 = c.z, x2 = t.x, z2 = t.z, hw = 2.5, y1 = c.y,
			y2 = c.y + N.HEAD - 1, roof = N.ROOF}
		for _, bx in ipairs(collision_boxes(cap)) do list[#list + 1] = cube(bx, own) end
	end
	return list, shaft
end

local function grow(p, r)
	local F = p.floors
	local g = {sites = {}, edges = {}, floors = {}, lakes = {}}
	for k = 1, F do g.floors[k] = p.level_top - p.top_margin - (k - 1) * p.floor_gap end
	local st = new_store()
	local on, count, wells, inflow = {}, {}, {}, {}
	for k = 1, F do on[k], count[k], wells[k] = {}, 0, 0 end
	local function new(k, kind)
		return {k = k, kind = kind, open = true, off = 0, ports = {}, y = g.floors[k]}
	end
	local function commit(s)
		s.id = #g.sites + 1
		g.sites[s.id] = s
		on[s.k][#on[s.k] + 1] = s
		if s.kind ~= "gallery" then count[s.k] = count[s.k] + 1 end
	end
	local function link(t, a, b, pt, lava)
		local e = {t = t, a = a.id, b = b.id}
		if pt then
			e.axis = pt[3]
			a.ports[pt[4]], b.ports[pt[5]] = true, true
		end
		if lava then e.lava, e.up, e.down = true, a.id, b.id end
		g.edges[#g.edges + 1] = e
		e.id = #g.edges
		return e
	end
	local function shuffled(t)
		local c = {}
		for i, v in ipairs(t) do c[i] = v end
		return r.shuffle(c)
	end
	-- a theme unlike every site of `beside` (a channel's cavern is no poison lake)
	local function theme(beside, channel, from)
		local allowed = {}
		for _, t in ipairs(from or N.THEMES) do
			local ok = not (channel and t == "poison_lake")
			for _, b in ipairs(beside) do if b.type == t then ok = false end end
			if ok then allowed[#allowed + 1] = t end
		end
		return allowed[1] and r.pick(allowed)
	end
	local function gap_from(P)
		if P.kind == "hall" then return 6 + p.hall_way end
		if r.chance(p.openings) then return 2 end
		return 2 + r.int(1, p.way_extra)
	end
	-- c at P's port pt, `gap` rim to rim by reach, `cross` off P's line
	local function spot(P, pt, c, gap, cross)
		local d = P.reach + c.reach + gap
		if pt[3] == "x" then c.x, c.z = P.x + pt[1] * d, P.z + cross
		else c.x, c.z = P.x + cross, P.z + pt[2] * d end
	end
	-- the hall stays calm (N.calm_zone): a cavern near it must have room for a worm out of
	-- every creature's reach of it, rmin - 3 out on its far side (build_placements' "far")
	local calm
	local function calm_ok(c)
		if not calm then return true end
		local dx, dz = c.x - p.origin_x, c.z - p.origin_z
		local d = sqrt(dx * dx + dz * dz)
		if d < 1 then return false end
		local f = max(0, c.rmin - 3) / d
		return N.calm_dist(calm, c.x + dx * f, c.y, c.z + dz * f) >= N.CALM.lurk + 1
	end
	-- places c at P's port and stores it and its way, unless something placed meets them
	local function try_place(P, pt, c, gap, cross, lava, kind)
		-- (a channel's trench needs a niche between its crossings: proofs.lua exits)
		if lava and kind ~= "descent" then gap = max(gap, N.CHANNEL_GAP) end
		spot(P, pt, c, gap, cross)
		if not calm_ok(c) then return false end
		local list = kind == "descent" and descent_room(P, c, pt[3]) or {way_room(P, c, pt[3], lava)}
		for _, o in ipairs(room(c, own_of(c))) do list[#list + 1] = o end
		if st.hit(list) then return false end
		st.add(list)
		commit(c)
		link(kind or "floor", P, c, pt, lava)
		return true
	end
	-- a way between two placed sites whose free ports face each other (a loop)
	local function try_join(a, b, maxgap)
		if (a.type == b.type and a.type ~= "gallery") or a.kind == "hall" or b.kind == "hall" then
			return false
		end
		for _, pt in ipairs(PORTS) do
			if not a.ports[pt[4]] and not b.ports[pt[5]] then
				local along = pt[3] == "x" and (b.x - a.x) * pt[1] or (b.z - a.z) * pt[2]
				local cross = pt[3] == "x" and b.z - a.z or b.x - a.x
				local gap = along - a.reach - b.reach
				local least = cross ~= 0 and 13 or ((a.kind == "gallery" or b.kind == "gallery") and N.SPAN_GAP or 2)
				if abs(cross) <= N.DOGLEG and gap <= maxgap and gap >= least then
					local o = way_room(a, b, pt[3], false)
					if not st.hit({o}) then
						st.add({o})
						link("floor", a, b, pt)
						return true
					end
				end
			end
		end
		return false
	end
	-- a stairwell from a down to a new cavern under it (a.below), at a free port of a (and
	-- so of the cavern below); never in a lake or a sulphur grotto (no liquid and no gas
	-- cloud's reach at a well's mouth), so the cavern below is a statue gallery, a worm
	-- field or a plain, its reach within WELL_REACH
	local function try_well(a)
		if a.k >= F or a.kind ~= "cavern" or NO_WELL[a.type] or a.reach > N.WELL_REACH then
			return false
		end
		for _, pt in ipairs(shuffled(PORTS)) do
			if not a.ports[pt[4]] then
				for _, side in ipairs(r.chance(0.5) and {1, -1} or {-1, 1}) do
					local b = new(a.k + 1, "cavern")
					form(p, r, b, theme({a}, false, WELL_BELOW))
					if b.reach > N.WELL_REACH then form(p, r, b, theme({a}, false, SMALL_DRY)) end
					b.x, b.z = a.x, a.z
					local list, shaft = well_room(a, b, pt, side)
					for _, o in ipairs(room(b, own_of(b))) do list[#list + 1] = o end
					if not st.hit(list) then
						st.add(list)
						commit(b)
						a.ports[pt[4]], b.ports[pt[4]] = true, true
						a.below = a.below or b
						local e = link("ramp", a, b)
						e.shaft = shaft
						wells[a.k] = wells[a.k] + 1
						return true
					end
				end
			end
		end
		return false
	end
	-- a lava lake (the altar's on the last floor) at the end of a channel from one of `from`
	local function lake(k, from, altar)
		for i = #from, 1, -1 do
			local X = from[i]
			if X.kind ~= "hall" then
				for _, pt in ipairs(shuffled(PORTS)) do
					if not X.ports[pt[4]] then
						local c = new(k, "lava_lake")
						c.channel, c.altar = true, altar or nil
						form(p, r, c, "lava_lake")
						if try_place(X, pt, c, gap_from(X), 0, true) then return c end
					end
				end
			end
		end
	end
	-- the floors of the side lakes: the lower ones
	local side = {}
	do
		local fl = {}
		for k = max(2, F - 4), F do fl[#fl + 1] = k end
		r.shuffle(fl)
		for i = 1, min(#fl, p.lakes - 1) do side[fl[i]] = true end
	end
	-- A. The lava's course first, through every floor (while the level is empty, so its
	-- long descents always find room): 1. the spring (the hall) or the inflow from the floor
	-- above,
	for k = 1, F do
		local chain = {}
		if k == 1 then
			local hall = new(1, "hall")
			hall.off = p.vary + 2
			hall.y = g.floors[1] + hall.off
			hall.channel = true
			form(p, r, hall, "hall")
			hall.x, hall.z = p.origin_x, p.origin_z
			st.add({cyl(hall, own_of(hall))})
			commit(hall)
			g.hall = hall.id
			calm = N.calm_zone(hall)
			chain[1] = hall
		else
			chain[1] = inflow[k]
		end
		-- 2. the lava's channel ways on this floor, and 3. down to the next floor's inflow (a
		-- straight channel of floor_gap stairs) from the last of them, or the altar's lake at
		-- the end; where no descent fits, the channel runs on (up to `chain`[2] + 4 ways)
		local function step(X)
			for _, pt in ipairs(shuffled(PORTS)) do
				if not X.ports[pt[4]] then
					local c = new(k, "cavern")
					c.channel = true
					form(p, r, c, theme({X}, true))
					if try_place(X, pt, c, gap_from(X), 0, true) then return c end
				end
			end
		end
		-- (toward the level's middle where it can, so the course stays under the hall)
		local function descend(A)
			if A.kind == "hall" then return end
			local order = shuffled(PORTS)
			local score = {}
			for _, pt in ipairs(order) do score[pt] = -(pt[1] * A.x + pt[2] * A.z) + 60 * r.float() end
			table.sort(order, function(a, b) return score[a] > score[b] end)
			for _, pt in ipairs(order) do
				if not A.ports[pt[4]] then
					local c = new(k + 1, "cavern")
					c.channel = true
					form(p, r, c, theme({A}, true))
					if try_place(A, pt, c, p.floor_gap + 6, 0, true, "descent") then return c end
				end
			end
		end
		local steps = r.int(p.chain[1], p.chain[2])
		while true do
			if #chain > steps then
				if k == F then break end
				inflow[k + 1] = descend(chain[#chain])
				if inflow[k + 1] then break end
			end
			if #chain > p.chain[2] + 4 then break end
			local c = step(chain[#chain])
			if not c then break end
			chain[#chain + 1] = c
		end
		if #chain < 2 and k == 1 then return nil, "the lava finds no way out of the hall" end
		if k < F then
			for i = #chain, 1, -1 do
				if inflow[k + 1] then break end
				inflow[k + 1] = descend(chain[i])
			end
			if not inflow[k + 1] then return nil, "the lava finds no way down from floor " .. k end
		else
			local c = lake(k, chain, true)
			if not c then return nil, "no room for the altar's lake" end
			g.altar = c.id
			table.insert(g.lakes, 1, c.id)
		end
		if side[k] then
			local c = lake(k, chain)
			if c then g.lakes[#g.lakes + 1] = c.id end
		end
	end
	-- B. Then each floor round what it was handed: 4. the hall's other exits,
	for k = 1, F do
		if k == 1 then
			local hall = g.sites[g.hall]
			for _, pt in ipairs(PORTS) do
				for _ = 1, 4 do
					if hall.ports[pt[4]] then break end
					local c = new(1, "cavern")
					form(p, r, c, theme({hall}))
					try_place(hall, pt, c, gap_from(hall), 0)
				end
			end
		end
		-- 5. the floor grows round the level's middle,
		local n = r.int(p.caverns[1], p.caverns[2])
		local tries = {}
		-- the floor's types dealt as a deck, each theme as often over the whole floor (the
		-- caverns it was handed counted: those under the stairwells are small, the lava's
		-- are no poison lakes), the large ones (the lakes, the statue galleries) in its first
		-- half; a large one grows from the floor's edge, where there is room; a type whose
		-- cavern did not fit stays on top (12 times at most)
		local deck, big, have, themed = {}, {}, {}, n
		for _, s in ipairs(on[k]) do
			if s.kind == "cavern" and s.type ~= "lava_lake" then have[s.type] = (have[s.type] or 0) + 1
			else themed = themed - 1 end
		end
		local want = {}
		for i, t in ipairs(N.THEMES) do
			want[i] = max(0, floor(themed / #N.THEMES + 0.5) - (have[t] or 0))
		end
		local left = n - count[k]
		while left > 0 do
			local any = false
			for i, t in ipairs(N.THEMES) do
				if left > 0 and want[i] > 0 then
					want[i], left, any = want[i] - 1, left - 1, true
					if t == "poison_lake" or t == "statue_gallery" then big[#big + 1] = t else deck[#deck + 1] = t end
				end
			end
			if not any then
				for i = 1, #N.THEMES do want[i] = 1 end
			end
		end
		r.shuffle(deck)
		for i = #big, 1, -1 do table.insert(deck, r.int(1, max(1, floor(#deck / 2))), big[i]) end
		local held = 0
		local function deal(P)
			for i = 1, #deck do
				if deck[i] ~= P.type then return table.remove(deck, i) end
			end
			return theme({P})
		end
		local function open_ports(s)
			local out = {}
			for _, pt in ipairs(PORTS) do
				if not s.ports[pt[4]] and (tries[s] and tries[s][pt[4]] or 0) < 3 then out[#out + 1] = pt end
			end
			return out
		end
		while count[k] < n do
			local front = {}
			for _, s in ipairs(on[k]) do
				if s.kind ~= "hall" and #open_ports(s) > 0 then front[#front + 1] = s end
			end
			if #front == 0 then break end
			table.sort(front, function(a, b)
				local da, db = a.x * a.x + a.z * a.z, b.x * b.x + b.z * b.z
				if da ~= db then return da < db end
				return a.id < b.id
			end)
			local P = front[floor(r.float() * min(#front, 3)) + 1]
			local pt = r.pick(open_ports(P))
			-- (a gallery only beside a cavern with a stairwell down, which it takes or makes:
			-- its chasm joins the cavern under that one in the same step, straight under the
			-- gallery's own way)
			local tall = k < F and P.kind == "cavern" and r.chance(p.tall)
			if tall and not P.below then try_well(P) end
			local below = tall and P.below
			local c, u
			if below and not below.ports[pt[4]] then
				c, u = new(k, "gallery"), new(k + 1, "chasm")
				form(p, r, u, "chasm", c.y)
				form_gallery(c, u)
			else
				c = new(k, "cavern")
				form(p, r, c, deal(P))
			end
			local gap, cross = gap_from(P), 0
			if P.kind == "gallery" or c.kind == "gallery" then gap = max(gap, N.SPAN_GAP) end
			if not u and r.chance(p.dogleg) then
				cross = (r.chance(0.5) and 1 or -1) * r.int(3, N.DOGLEG)
				gap = max(gap, 13)
			end
			local function room_for()
				spot(P, pt, c, gap, cross)
				local list = {way_room(P, c, pt[3], false)}
				if u then
					u.x, u.z = c.x, c.z
					list[2] = cyl(u, own_of(u, c))
					list[3] = way_room(below, u, pt[3], false)
					local bu = gap + P.reach - below.reach
					if bu < 2 or bu > p.loop_gap then return nil end
				else
					for _, o in ipairs(room(c, own_of(c))) do list[#list + 1] = o end
				end
				if not calm_ok(c) or st.hit(list) then return nil end
				return list
			end
			local list = room_for()
			if not list and not u and (c.type == "poison_lake" or c.type == "statue_gallery") then
				-- (a large cavern that does not fit there takes the next cavern nearest the
				-- middle where it does, by one of its free ports, straight)
				local P0, pt0, gap0, cross0 = P, pt, gap, cross
				for _, Q in ipairs(front) do
					local ports = open_ports(Q)
					if Q ~= P0 and Q.type ~= c.type and #ports > 0 then
						P, pt, cross = Q, r.pick(ports), 0
						gap = gap_from(Q)
						if Q.kind == "gallery" then gap = max(gap, N.SPAN_GAP) end
						list = room_for()
						if list then break end
					end
				end
				if not list then P, pt, gap, cross = P0, pt0, gap0, cross0 end
			end
			if not list then
				tries[P] = tries[P] or {}
				tries[P][pt[4]] = (tries[P][pt[4]] or 0) + 1
				if not u then
					held = held + 1
					table.insert(deck, held < 12 and 1 or #deck + 1, c.type)
					if held >= 12 then held = 0 end
				end
			else
				if not u then held = 0 end
				st.add(list)
				commit(c)
				link("floor", P, c, pt)
				if u then
					commit(u)
					c.chasm, u.gallery = u.id, c.id
					link("floor", below, u, pt)
				end
				local need = p.wells - wells[k]
				if need > 0 and r.chance(min(1, 1.5 * need / max(1, n - count[k]))) then try_well(c) end
			end
		end
		-- 5b. the chasms the floor still owes (Round 90 GEN2, toward `chasms` a floor pair:
		-- Round 91's bone bridge needs several a layout): a gallery at a free port of a
		-- cavern that has a stairwell down, its chasm joined to the cavern under that one,
		-- as in 5; then where a cavern takes a new stairwell for it
		if k < F then
			local have = 0
			for _, s in ipairs(on[k]) do if s.kind == "gallery" then have = have + 1 end end
			for _, make in ipairs({false, true}) do
				for _, P in ipairs(shuffled(on[k])) do
					if have >= p.chasms then break end
					if P.kind == "cavern" and make and not P.below then try_well(P) end
					local below = P.kind == "cavern" and P.below
					for _, pt in ipairs(below and shuffled(PORTS) or {}) do
						if have < p.chasms and not P.ports[pt[4]] and not below.ports[pt[4]] then
							local c, u = new(k, "gallery"), new(k + 1, "chasm")
							form(p, r, u, "chasm", c.y)
							form_gallery(c, u)
							local gap = max(gap_from(P), N.SPAN_GAP)
							spot(P, pt, c, gap, 0)
							u.x, u.z = c.x, c.z
							local bu = gap + P.reach - below.reach
							if bu >= 2 and bu <= p.loop_gap and calm_ok(c) then
								local list = {way_room(P, c, pt[3], false), cyl(u, own_of(u, c)),
									way_room(below, u, pt[3], false)}
								if not st.hit(list) then
									st.add(list)
									commit(c)
									link("floor", P, c, pt)
									commit(u)
									c.chasm, u.gallery = u.id, c.id
									link("floor", below, u, pt)
									have = have + 1
								end
							end
						end
					end
				end
			end
		end
		-- 6. the loops,
		local pairs_ = {}
		for i, a in ipairs(on[k]) do
			for j = i + 1, #on[k] do
				local b = on[k][j]
				local reach = a.reach + b.reach + p.loop_gap + N.DOGLEG
				if abs(a.x - b.x) <= reach and abs(a.z - b.z) <= reach then
					pairs_[#pairs_ + 1] = {a, b}
				end
			end
		end
		r.shuffle(pairs_)
		for _, ab in ipairs(pairs_) do
			if r.chance(p.loops) then try_join(ab[1], ab[2], p.loop_gap) end
		end
		-- 7. and the stairwells this floor still owes the next
		if k < F and wells[k] < p.wells then
			for _, s in ipairs(shuffled(on[k])) do
				if wells[k] >= p.wells then break end
				try_well(s)
			end
		end
	end
	if #g.lakes < p.min_lakes then return nil, "too few lava lakes (" .. #g.lakes .. ")" end
	-- the plain graph: the sites' ways, the lava's caverns
	for _, s in ipairs(g.sites) do s.edges = {} end
	for _, e in ipairs(g.edges) do
		local ea, eb = g.sites[e.a].edges, g.sites[e.b].edges
		ea[#ea + 1] = e.id
		eb[#eb + 1] = e.id
	end
	for _, s in ipairs(g.sites) do s.ports, s.below = nil, nil end
	return g
end

local function validate(p, g, shapes)
	local S = g.sites
	-- the band: nothing reaches the border chunk or the level's floor
	for i, sh in ipairs(shapes) do
		local b = shape_box(sh)
		sh.box = b
		sh.boxes = collision_boxes(sh)
		if b.y2 > p.level_top - 8 or b.y1 < p.level_bottom + 8 then
			return nil, "shape " .. i .. " leaves the level's band"
		end
	end
	-- shapes that share no site never meet (a one-node margin); shapes that do meet only
	-- inside a shared site's own space (a chasm's gallery and the chasm are one space)
	local site_box = {}
	for id = 1, #S do
		local s = S[id]
		if s.open and s.reach then
			site_box[id] = {x1 = s.x - s.reach - 1, x2 = s.x + s.reach + 1,
				z1 = s.z - s.reach - 1, z2 = s.z + s.reach + 1}
		end
	end
	local function allowed(a, b, ba, bb)
		for _, oa in ipairs(a.owners) do
			for _, ob in ipairs(b.owners) do
				if S[oa].chasm == ob or S[ob].chasm == oa then return true end
				if oa == ob then
					local sb = site_box[oa]
					local ix1, ix2 = max(ba.x1, bb.x1), min(ba.x2, bb.x2)
					local iz1, iz2 = max(ba.z1, bb.z1), min(ba.z2, bb.z2)
					-- the doorstep: two ways into one cavern may meet just outside it, where
					-- neither bends far yet (the calm stretch and the first nodes of the bend; the proofs
					-- on the nodes catch any rise such a meeting would make)
					if sb and ix1 >= sb.x1 - 14 and ix2 <= sb.x2 + 14 and iz1 >= sb.z1 - 14 and
							iz2 <= sb.z2 + 14 then
						return true
					end
				end
			end
		end
		return false
	end
	-- a cavern is round: it meets another shape only where its circle comes within a node
	-- of it (COMPACT: the caverns stand close, often diagonal to each other, where their
	-- boxes overlap and they do not) (and a stairwell's connector, a capsule, against them:
	-- its line's distance)
	for _, sh in ipairs(shapes) do
		if sh.t == "dome" then sh.circ = {x = sh.x, z = sh.z, r = sh.reach}
		elseif sh.t == "capsule" then sh.stroke = sh end
	end
	local function to_box(c, b)
		local dx = max(b.x1 - c.x, 0, c.x - b.x2)
		local dz = max(b.z1 - c.z, 0, c.z - b.z2)
		return sqrt(dx * dx + dz * dz)
	end
	local function to_line(c, l)
		local vx, vz = l.x2 - l.x1, l.z2 - l.z1
		local n2 = vx * vx + vz * vz
		local u = n2 > 0 and ((c.x - l.x1) * vx + (c.z - l.z1) * vz) / n2 or 0
		if u < 0 then u = 0 elseif u > 1 then u = 1 end
		local dx, dz = c.x - (l.x1 + u * vx), c.z - (l.z1 + u * vz)
		return sqrt(dx * dx + dz * dz) - l.hw - 1
	end
	-- a stroke's line against a box: the nearest of its ends to the box and the box's
	-- corners to its line (0 where it crosses the box)
	local function line_box(l, b)
		local ends = {{x = l.x1, z = l.z1}, {x = l.x2, z = l.z2}}
		local best = math.huge
		for _, q in ipairs(ends) do best = min(best, to_box(q, b)) end
		for _, q in ipairs({{x = b.x1, z = b.z1}, {x = b.x1, z = b.z2}, {x = b.x2, z = b.z1}, {x = b.x2, z = b.z2}}) do
			best = min(best, to_line(q, l) + l.hw + 1)
		end
		-- (crossing: the line's midpoint steps inside)
		for k = 0, 8 do
			local u = k / 8
			if to_box({x = l.x1 + u * (l.x2 - l.x1), z = l.z1 + u * (l.z2 - l.z1)}, b) == 0 then return 0 end
		end
		return best
	end
	local function near(a, b, ba, bb)
		local ca, cb = a.circ, b.circ
		if ca and cb then
			local dx, dz = ca.x - cb.x, ca.z - cb.z
			return sqrt(dx * dx + dz * dz) < ca.r + cb.r + 2
		elseif ca and b.stroke then return to_line(ca, b.stroke) < ca.r + 2
		elseif cb and a.stroke then return to_line(cb, a.stroke) < cb.r + 2
		elseif ca then return to_box(ca, bb) < ca.r + 2
		elseif cb then return to_box(cb, ba) < cb.r + 2
		elseif a.stroke and not b.stroke then return line_box(a.stroke, bb) < a.stroke.hw + 2
		elseif b.stroke and not a.stroke then return line_box(b.stroke, ba) < b.stroke.hw + 2 end
		return true
	end
	for i = 1, #shapes do
		local a = shapes[i]
		for j = i + 1, #shapes do
			local b = shapes[j]
			local same_way = a.edge ~= nil and a.edge == b.edge
			if not same_way and meets(a.box, b.box, 1) then
				for _, ba in ipairs(a.boxes) do
					for _, bb in ipairs(b.boxes) do
						if meets(ba, bb, 1) and near(a, b, ba, bb) and not allowed(a, b, ba, bb) then
							return nil, ("shapes %d (%s of %s) and %d (%s of %s) meet at %d..%d %d..%d %d..%d / %d..%d %d..%d %d..%d n=%s run=%s a1=%s a2=%s"):format(i, a.t,
								table.concat(a.owners, "+"), j, b.t, table.concat(b.owners, "+"), ba.x1, ba.x2, ba.y1, ba.y2, ba.z1, ba.z2, bb.x1, bb.x2, bb.y1, bb.y2, bb.z1, bb.z2, tostring(b.n), tostring(b.run), tostring(b.a1), tostring(b.a2)), a, b
						end
					end
				end
			end
		end
	end
	-- the hall: four exits to distinct neighbours in distinct directions
	local hall = S[g.hall]
	local dirs, ends = {}, {}
	for _, eid in ipairs(hall.edges) do
		local e = g.edges[eid]
		local o = S[e.a == g.hall and e.b or e.a]
		if e.t == "floor" then
			dirs[N.way_dir(e, hall, o)] = true
			ends[o.id] = true
		end
	end
	local nd, ne = 0, 0
	for _ in pairs(dirs) do nd = nd + 1 end
	for _ in pairs(ends) do ne = ne + 1 end
	if nd < 3 or ne < 3 then return nil, "the hall has fewer than three distinct exits" end
	if not hall.waystone then return nil, "the hall has no spot for the waystone" end
	-- types never alike side by side
	for _, e in ipairs(g.edges) do
		if S[e.a].type == S[e.b].type and S[e.a].type ~= "gallery" then
			return nil, "edge " .. e.id .. " joins two caverns of type " .. S[e.a].type
		end
	end
	-- the pack rule's radius and the poison rule by construction
	for id = 1, #S do
		local s = S[id]
		if s.open and s.type == "poison_lake" and s.lake > 11 then
			return nil, "poison lake " .. id .. " too wide"
		end
	end
	return true
end

-- One layout attempt; nil and the reason when it fails a check.
-- ---- the caverns' floor relief and their rock (raster.lua dome_level, writers.dome) -
-- Per cavern its base (plan_relief), the noise on it, and the zones whose level is fixed
-- (a value) or bounded from below (`min`), each with one level per 1.5 nodes round it:
--   fixed  a way's mouth band at the mouth's level; a ramp's connector, a channel's
--          trench, a lake and a pool at 0 (their liquid's surface); a pack's cell and the
--          mini-boss site's 9 x 9 ground, the places of interest at the base's top (a0);
--          gas and worm spots and a drop's hole at the base's level there; the hall's
--          arrival, portal and waystone ground at 0;
--   min    a lake's and a pool's shore at 0: a bank never lies below the liquid, so the
--          liquid cannot run out, but it rises from the shore at once (the ways out of
--          the liquid are shelves in its top row, writers.exit, not the relief's).
-- Every cavern gets noise of amplitude NOISE_AMP (a pack's and the mini-boss's ground is
-- held by its soft zone). Stalagmites never stand in a pack's or the mini-boss's cavern,
-- in the hall or in a statue gallery.
N.NOISE_AMP, N.NOISE_SCALE = 2.2, 7
-- The hall's arrival point (x, z): on the diagonal between two of its exits, 6 nodes
-- out each way; ENTRY's gate stands PORTAL_FRONT nodes behind it, its back to the wall.
N.PORTAL_FRONT = 2
function N.hall_arrival(hall) return hall.x + 6, hall.z - 6 end
local function add_relief(p, r, g, shapes, pl)
	local S = g.sites
	local keep, guarded = {}, {}
	for id = 1, #S do
		keep[id] = {}
		for _, k in ipairs(S[id].hard or {}) do
			local c = {}
			for f, v in pairs(k) do c[f] = v end
			c.hard = true
			keep[id][#keep[id] + 1] = c
		end
	end
	-- the soft zones, each with the value it was given in its turn (soft_value)
	for id = 1, #S do
		for _, k in ipairs(S[id].soft or {}) do keep[id][#keep[id] + 1] = k end
	end
	for _, pk in ipairs(pl.packs) do guarded[pk.site] = true end
	for _, b in ipairs(pl.bosses) do guarded[b.site] = true end
	for _, sh in ipairs(shapes) do
		if sh.t == "dome" then
			local id = sh.owners[1]
			local s = S[id]
			local rel = {keep = keep[id], lo = N.REL_LO, hi = N.REL_HI, x = s.x, z = s.z,
				a0 = s.rel.a0, k0 = s.rel.k0, gx = s.rel.gx, gz = s.rel.gz, flat = s.rel.flat,
				amp = N.NOISE_AMP, scale = N.NOISE_SCALE,
				seed = r.int(1, 999999)}
			sh.relief = rel
			sh.mites = not guarded[id] and s.kind ~= "hall" and s.type ~= "statue_gallery"
		end
	end
end

-- The glowing rock (Round 90 GEN2, the user's ruling 18 of 2026-12-01: the Nether is not
-- wholly black; sparse, faint lights in walls, roofs and floors show a room's shape): the
-- density's one number `k` (the user picks one of the three), and per host its spec
-- (raster.lua R.glow_cells): a cavern k * r nodes, half in its wall, a third in its roof, a
-- sixth in its floor (none in the hall's, a lake's or a lava cavern's floor), and beside
-- each way out one (thin: on one side), two (middle) or four (dense) more; a way one every
-- 16 / k nodes along it, a stairwell's legs every 8 / k (the exits easier to find).
N.GLOW = {thin = 0.5, middle = 1, dense = 2}
-- The glowing node's light (grug_nether glow.lua registers it with this; raster.lua R.light
-- spreads it from the node's light_source): the user's pick of 2026-12-01, 8 (a torch gives
-- 12 and the lava 13; 4 before)
N.GLOW_LIGHT = 8
N.GLOW_MOUTH_SIDE = 4.5 -- nodes off a way's line (its calm lanes -1 .. 2, a connector's 2.5)
local function add_glow(p, g, shapes)
	local k = N.GLOW[p.glow]
	if not k then return end
	local S = g.sites
	local n = #shapes
	for i = 1, n do
		local sh = shapes[i]
		local spec
		if sh.t == "dome" then
			local s = S[sh.owners[1]]
			local m = k * s.r
			local dry = s.kind ~= "hall" and not s.channel and s.type ~= "poison_lake" and
				s.type ~= "lava_lake"
			local mouths = {}
			for _, eid in ipairs(s.edges) do
				local e = g.edges[eid]
				local o = S[e.a == s.id and e.b or e.a]
				local dx, dz
				if e.t == "ramp" then
					local ex, ez = N.ramp_entrance(p, e, s, S)
					dx, dz = ex - s.x, ez - s.z
				elseif e.t == "floor" or e.t == "descent" then
					if e.axis == "x" then dx, dz = o.x > s.x and 1 or -1, 0
					else dx, dz = 0, o.z > s.z and 1 or -1 end
				end
				local d = dx and sqrt(dx * dx + dz * dz) or 0
				if d > 0 then mouths[#mouths + 1] = {dx / d, dz / d} end
			end
			spec = {wall = floor(m / 2 + 0.5), ceil = floor(m / 3 + 0.5),
				floor = dry and floor(m / 6 + 0.5) or 0, mouths = mouths, side = N.GLOW_MOUTH_SIDE,
				per = k >= 2 and 2 or 1, sides = k < 1 and {1} or {1, -1}}
		elseif sh.t == "seg" then
			local ramp = g.edges[sh.edge].t == "ramp"
			spec = {every = max(2, floor((ramp and 8 or 16) / k + 0.5))}
		end
		if spec then
			-- its box: the host's and a node round it (the glow lies in the rock beside)
			local b = shape_box(sh)
			shapes[#shapes + 1] = {t = "glow", of = i, spec = spec, owners = {},
				x1 = b.x1 - 1, x2 = b.x2 + 1, y1 = b.y1 - 1, y2 = b.y2 + 1, z1 = b.z1 - 1, z2 = b.z2 + 1}
		end
	end
end

local function attempt(p, seed_text)
	local r = N.rng(seed_text)
	-- (Round 90 PACK: the caverns are placed floor by floor where they fit, so the shapes
	-- meet nowhere by construction; validate stays the check)
	local g, why = grow(p, r)
	if not g then return nil, why end
	plan_relief(p, r, g)
	local shapes, swhy = build_shapes(p, r, g)
	if not shapes then return nil, swhy end
	local ok
	ok, why = validate(p, g, shapes)
	if not ok then return nil, why end
	local pl = build_placements(p, r, g)
	add_relief(p, r, g, shapes, pl)
	add_glow(p, g, shapes)
	for _, sh in ipairs(shapes) do sh.box, sh.boxes, sh.circ, sh.stroke = nil, nil, nil, nil end
	-- the plain result: every list in index order
	local sites, ways = {}, {}
	for id = 1, #g.sites do
		local s = g.sites[id]
		if s.open then
			sites[#sites + 1] = {id = id, k = s.k, kind = s.kind, type = s.type,
				x = s.x, y = s.y, z = s.z, r = s.r, reach = s.reach, rmin = s.rmin, top = s.top,
				wall = s.wall, cap = s.cap,
				lake = s.lake, channel = s.channel or false, altar = s.altar or false,
				chasm = s.chasm, gallery = s.gallery, plateau = s.plateau, edges = s.edges,
				arrangement = s.arrangement}
		end
	end
	for _, e in ipairs(g.edges) do
		ways[#ways + 1] = {id = e.id, t = e.t, a = e.a, b = e.b, axis = e.axis,
			lava = e.lava or false, up = e.up, down = e.down, ramp = e.ramp,
			mouth_a = e.mouth and e.mouth[e.a] or 0, mouth_b = e.mouth and e.mouth[e.b] or 0}
	end
	local hall = g.sites[g.hall]
	local ax, az = N.hall_arrival(hall)
	return {
		schema = N.SCHEMA, seed = seed_text, level = p.level, params = p,
		floors = g.floors, sites = sites, ways = ways, shapes = shapes, drops = g.drops,
		lakes = g.lakes, altar = g.altar,
		hall = {site = g.hall, centre = {x = hall.x, y = hall.y, z = hall.z},
			arrival = {x = ax, y = hall.y, z = az},
			-- ENTRY's gate (grug_nether_portal rules.lua): its foot cell (the veil's
			-- bottom-centre, in the feet row), the plane along z, the front toward -x, so the
			-- arrival is the second cell straight in front of it (rules.lua FRONT); proofs.lua
			-- "portal"
			portal = {x = ax + N.PORTAL_FRONT, y = hall.y, z = az, axis = "z", side = -1},
			-- ENTRY's waystone: the feet cell of its spot (N.waystone_spot; proofs.lua portal)
			waystone = {x = hall.waystone.x, y = hall.y, z = hall.waystone.z},
			-- inclusive node bounds, min.y the first air row (grug_core.nether place_at)
			-- min.y the lowest first air row the hall's floor may have (its relief's lowest
			-- level); every walking cell of the hall lies inside
			box = {min = {x = hall.x - hall.reach, y = hall.y + N.REL_LO, z = hall.z - hall.reach},
				max = {x = hall.x + hall.reach, y = hall.top, z = hall.z + hall.reach}}},
		placements = pl,
		-- the hall's calm (proofs.lua calm): its zone and each kind's reach
		calm = {zone = N.calm_zone(hall), pack = p.notice + 1, lurk = N.CALM.lurk, boss = N.CALM.boss},
	}
end

-- The level's layout: the first derived seed (the seed text, then "#1", "#2", ...) whose
-- layout passes every check and `accept(layout)` (the proofs on its nodes, when given;
-- it returns true, or false and the reason). After `attempts` failures: nil and the
-- reasons; the caller reports that loudly and the band stays solid rock.
function N.build(p, seed_text, accept)
	local reasons = {}
	for a = 0, p.attempts - 1 do
		local text = a == 0 and seed_text or (seed_text .. "#" .. a)
		local layout, why = attempt(p, text)
		if layout and accept then
			local ok, reason = accept(layout)
			if not ok then layout, why = nil, reason end
		end
		if layout then
			layout.attempt = a
			layout.rejected = reasons
			return layout
		end
		reasons[#reasons + 1] = why
	end
	return nil, table.concat(reasons, "; ")
end

-- The site record by id (layout.sites is a list of the open sites).
function N.site_index(layout)
	local by = {}
	for _, s in ipairs(layout.sites) do by[s.id] = s end
	return by
end

return N
