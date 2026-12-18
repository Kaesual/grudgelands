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
-- tunnel straight and its two caverns aligned) down every floor to the altar's long hall
-- (N.HALL, Round 91), with side lakes at its leaves; every channel has a bank on one side. The caverns' types
-- are never alike side by side.
--
-- Geometry conventions (plan section 3.3): a walking surface s means a support (rock or
-- a stair) at s - 1 and air at s .. s + HEAD - 1; ways are HEAD = 4 high and at least 4
-- lanes wide (ramps 3); a stair rises toward its facedir's direction (raster.lua RISE).
local N = {}

-- The generator's version: it enters the layout's digest (main.lua), so a change of
-- what layout.lua or raster.lua produce must raise it (upgrade contract 6.2: such a
-- release declares a Nether reset, and a start that missed it reports nether:changed).
N.SCHEMA = "grug_nether_layout_v17"
N.HEAD = 4
-- The irregularity of the cave (raster.lua): a round cavern's outline by direction (share of
-- its radius: the hall's; the others' are drawn, `lobes`; the altar's beach N.HALL); a way's bend (nodes either side), its widening (lanes per side) and its
-- roof (rows above HEAD); a ramp's and a connector's roof.
N.AMP, N.BEND, N.WIDEN, N.ROOF, N.BUMP = 0.2, 4, 3, 3, 2
-- A gas cloud's radius, and how far past it a burst reaches (grug_nether gas.lua: a
-- torch within the cube of half-size ceil(r + REACH) comes off; REACH is 1 there).
N.GAS_RADIUS, N.GAS_REACH = 4, 1
local floor, max, min, abs, sqrt = math.floor, math.max, math.min, math.abs, math.sqrt
-- A zero without its sign (Round 91.1): a product or a negation of a zero axis component is
-- -0 as a double, and whether LuaJIT holds it as a double (-0, "-0" as text) or as an integer
-- (0, "0") depends on the architecture and on whether the code ran compiled, so a stored
-- direction must never hold one (its text keys a param2, the layout's digest serialises it).
local function nz(a) if a == 0 then return 0 end return a end
N.nz = nz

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
	-- The caverns' radii by type (a number, or {lo, hi} drawn per cavern); `other` a worm
	-- field's, a sulphur grotto's and a plain cavern's (the altar's hall: N.HALL).
	-- A pack's cavern keeps its reach within `notice` less one (N.PACK_REACH), and the cast's
	-- shot ranges cover a worm field's and a mini-boss's cavern (nether_cast.lua: spit_range).
	-- (COMPACT: a wider spread, small grottos to large halls; before it lava lakes 19-23,
	-- poison lakes 17-20, statue galleries 14-18, the others 10-12)
	radius = {hall = 18, lava_lake = {17, 24}, poison_lake = {15, 25}, chasm = 12,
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
-- hall with ENTRY's gate and waystone, a chasm under its bridges; the altar's beach is set
-- by N.HALL, form).
N.PACK_REACH = 15
N.CHANNEL_RMIN, N.CHANNEL_R = 10, 12
local OUTLINE = {
	hall = {lobes = N.AMP, stretch = 0},
	altar = {lobes = 0, stretch = 0},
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
		s.r, s.wall, s.cap = rad(RAD.lava_lake), r.int(6, 7), r.int(4, 5)
	elseif t == "altar" then
		-- the altar's hall's beach (N.HALL, Round 91 HALL): its outline is fixed below
		s.r, s.wall, s.cap = N.HALL.BEACH_R, 9, 5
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
	outline(p, r, s, t)
	if t == "altar" then
		-- (stretched across the hall's axis: its direction is set where the hall is placed)
		s.amp, s.el = N.HALL.BEACH_AMP, N.HALL.BEACH_EL
	end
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

-- ---- the altar's long hall (Round 91 HALL; the boss design r91/boss/yokehorn-encounter.md
-- section 2, the user's ruling Q3 (a)) -------------------------------------------------
-- The deepest lava lake's cavern is a long hall: a beach (the site itself: a cavern the
-- lava's channel ends in, every way into the hall arriving there), a corridor of lava, a
-- path three wide over it, and at the far end a plateau of three terraces in a round
-- pool. Its own axis u runs from the beach toward the plateau along the lava's inflow, v
-- across it (v = u turned a quarter toward +z from +x); u = 0 at the plateau's centre P,
-- the rows by the site's height y (the rim's feet row; the lava two below, at y - 3, as
-- every lava lake's). The numbers are the design's first numbers (section 2.2), the plateau
-- grown from radius 13 to 16 since Round 91.1 (the user's ruling 11: each terrace a node
-- wider; everything measured from the plateau follows from R, the beach's side moved out
-- with it so the path stays 34 long):
--   plateau  radius 16: the rim (11.5 .. 16) at 0, the middle ring (6.5 .. 11.5) at +1,
--            the crown at +2, every rise a stair; nothing on it but the altar's cell
--   pool     radius 24 round it, lava one row deep
--   path     u -50 .. -17, v -1 .. 1, at 0: three wide and 34 long, two over the lava (its
--            row at -16 beside the plateau's one cell there meets the rim three wide)
--   corridor u -50 .. -15, v -10 .. 10: the lava between the beach and the pool
--   shelves  ways out of the lava (proofs.lua exits): beside the path at u -46, -36, -26
--            (a step at v +-2, a shelf in the lava's row at v +-3), and round the plateau
--            at 45, 90, 135, 225, 270 and 315 degrees from +u (the Bailiffs climb out at 90
--            and 270), each a stair from the lava up to the rim
--   landing  u 17 .. 19, v -2 .. 2 (0 degrees): the stair Yokehorn climbs out by (and its
--            cells at 16 beside the plateau's one there: five wide onto the rim)
--   column   u 21 .. 23, v -1 .. 1, the rows y - 2 .. y + 7 over the pool (the summoning's)
--   altar    its cell at u 14, v 0 on the rim, its eight neighbours level rim
--   beach    the site's cavern, centred at u BEACH_U, its outline clipped to REACH + R from
--            P: every walking cell that is not the hall's own lies at least REACH (34)
--            nodes from every plateau cell (the longest reach of a player's skill is 31:
--            the design's section 2.1), its front at the path's first cell
-- The hall writes no node of the world but its own footprint (raster.lua writers.arena);
-- the growth keeps everything else out of reach (grow: hall_room).
-- (the plateau's radius, Round 91.1: what lies round it is measured from it)
local HALL_R = 16
N.HALL = {
	R = HALL_R, MIDDLE = 11.5, CROWN = 6.5, POOL = HALL_R + 8, HALF = 10,
	-- (the path 34 long from the beach to the rim's edge; the corridor's lava to past it)
	PATH_FROM = -HALL_R - 34, PATH_TO = -HALL_R - 1, CORRIDOR_TO = -HALL_R + 1,
	REACH = 34,
	-- the beach: a cavern of radius 13 stretched across the axis (its outline 1 - 0.2 along
	-- the axis, 1 + 0.2 across it: about 21 deep and 31 wide), lobes held small; its centre
	-- 11 behind the path's first cell
	BEACH_R = 13, BEACH_EL = 0.2, BEACH_AMP = 0.03, BEACH_U = -HALL_R - 45,
	-- the beach's return point (the boundary's relocation: a joiner on the plateau or the
	-- path while a fight runs is moved here), 5 behind the path's first cell
	RETURN_U = -HALL_R - 39,
	SHELF_U = {-HALL_R - 30, -HALL_R - 20, -HALL_R - 10},
	SPOKES = {45, 90, 135, 225, 270, 315},
	BAILIFFS = {90, 270},
	-- (the altar on the rim two in from its edge, the landing from the edge out, the column
	-- past the landing's foot)
	ALTAR_U = HALL_R - 2, LANDING_U = HALL_R + 1, COLUMN_U = HALL_R + 5, COLUMN_ROWS = 10,
	-- the ways out round the plateau: their levels 0, -1 and -2 (the shelf in the lava's row)
	-- in bands of 1.2 from the rim's edge out (an orthogonal step changes the radius by one at
	-- most, so no level is skipped)
	LEDGE = {1.3, 2.5, 3.7},
	-- the roofs the design drew (over y): the pool's vault (its top at the centre and at its
	-- wall of radius POOL), the corridor's (over its middle, lower toward its walls); since
	-- SHAPE the least roof over the hall's own cells and the column (raster.lua arena_geo:
	-- never less than these over them)
	POOL_TOP = 16, POOL_WALL = 10, CORRIDOR_TOP = 9,
	-- the walls and the vault as natural rock (Round 91 SHAPE, the user's ruling of
	-- 2026-12-01: the corridor's and the pool's walls with a random outline, the vault of uneven
	-- height with ledges and hanging teeth; no rocks in the lava, the plateau's rim as it is;
	-- raster.lua arena_geo). The pool's outline at the lava's surface: pool + pool_amp times a
	-- cavern's lobes (two noises on a circle round P, as R.dome_column), within pool_lo ..
	-- POOL_HI, at least pool_keep within keep_cos of the landing's direction (the column and
	-- the landing stay well inside). Its roof: a dome over the plateau from pool_top ..
	-- + pool_top_amp over P down to pool_mid .. + pool_mid_amp at `inner` (inner_keep toward
	-- the landing), by the square of the distance's share; past it the walls lean in, the roof
	-- falling straight to the wall's top pool_wall .. + pool_wall_amp rows over y at the
	-- outline. The corridor's walls each half +- half_amp (within half_lo .. HALF_HI) from the
	-- axis by two noises along it (Round 91.1: the least half rising by flare_slope a node over
	-- the last flare_from nodes to CORRIDOR_TO, so a sight line from the beach's return point
	-- to the plateau's far rim, 16 across, passes where the pool is still narrow), their tops cor_wall .. + cor_wall_amp, its crown cor_top ..
	-- + cor_top_amp, between them by the square. Over both a bump of up to `bump` rows by
	-- position and ledges of `ledge` rows (a step noise), never over cap_pool (cap_corridor in
	-- the corridor) rows over y. Teeth hang from it, one on a cell of `tooth_grid` nodes at a
	-- place of its own in it, where a noise passes tooth_at: tooth_len .. tooth_len +
	-- tooth_span rows at their tip, two less a node out, never lower than tooth_low rows over
	-- y (above every sight line from the beach and along the path: eyes at y + 1.5 to y + 3.5)
	-- and never within tooth_keep nodes (Chebyshev) of the hall's own cells or the column.
	-- Every column of the footprint is air from its floor (or the lava) to its top: no ledge,
	-- no tooth a player could stand on.
	-- (the outline's radii from R: its least 7.5 past the plateau's edge, 3.8 past the ledges')
	ROUGH = {pool = HALL_R + 10, pool_amp = 6, pool_lo = HALL_R + 7.5, pool_keep = HALL_R + 10, keep_cos = 0.9,
		inner = HALL_R + 4.5, inner_keep = HALL_R + 8, pool_top = 16.5, pool_top_amp = 2.5, pool_mid = 12.5,
		pool_mid_amp = 2, pool_wall = 2, pool_wall_amp = 4,
		half = 11, half_amp = 6, half_lo = 9, flare_from = 14, flare_slope = 0.34, cor_wall = 2, cor_wall_amp = 3, cor_top = 11,
		cor_top_amp = 2, bump = 1.5, ledge = 2, cap_pool = 21, cap_corridor = 16,
		tooth_grid = 4, tooth_at = 0.35, tooth_len = 3, tooth_span = 5, tooth_low = 6, tooth_keep = 2},
	-- the footprint's bounds (the outlines' largest: the pool's radius, the corridor's half)
	POOL_HI = HALL_R + 13, HALF_HI = 13,
	-- the corridor's mouth into the beach (raster.lua writers.arena): the beach's roof over its
	-- last n columns before the path rises toward the corridor's, `fall` rows lower a node back
	MOUTH = {n = 4, fall = 2.5},
	-- the growth's reach over the floor above (grow, altar_hall): from ABOVE_ROW rows over the
	-- rim a piece's walking cells lie 25 rows or more over the plateau's (a piece's feet lie a
	-- row over its lowest row at least, the store keeps rows 2 apart), so 23.1 nodes from the
	-- plateau's edge across suffice for REACH: a circle of ABOVE_R (cells R + 24 from P)
	ABOVE_ROW = 24, ABOVE_R = HALL_R + 22,
	-- glowing rock in the plateau's floor (the user, 2026-12-01: the crown read light 0; a
	-- glowing floor hurts as it does everywhere): a fixed symmetric set of cells (u, v), each
	-- on level ground of its terrace (its floor node a full node), none on the altar's cell or
	-- beside it, none where the path meets the rim (raster.lua arena_glow; `altar.glow`): the
	-- crown's centre, four round it, four on the middle ring's diagonals, four on the rim
	-- between the spokes; every plateau cell then reads light 3 or more, the crown's middle 7
	-- (it read 0, the middle ring 2.6 on the mean, at GLOW_LIGHT 8; tools/r91_places). Round
	-- 91.1 (the plateau at radius 16, the middle ring 6.5 .. 11.5): four more on the middle
	-- ring's axes, the diagonals' and the rim's moved out with their terraces (13 left 56
	-- cells of the middle ring's axes and the crown's diagonals under 3; tools/r911_yoke_hall)
	FLOOR_GLOW = {{0, 0}, {4, 0}, {-4, 0}, {0, 4}, {0, -4}, {6, 6}, {6, -6}, {-6, 6}, {-6, -6},
		{9, 0}, {-9, 0}, {0, 9}, {0, -9}, {5, 13}, {-5, 13}, {5, -13}, {-5, -13}},
}
-- World x, z of hall coordinates (u, v) for a hall at P along (ax, az); and back.
function N.hall_xz(h, u, v) return h.x + u * h.ax - v * h.az, h.z + u * h.az + v * h.ax end
function N.hall_uv(h, x, z)
	local dx, dz = x - h.x, z - h.z
	return dx * h.ax + dz * h.az, dz * h.ax - dx * h.az
end
-- The hall's floor at (u, v): its level over y (2, 1 or 0 on the plateau, 0 on the path, -1
-- a step and -2 a shelf in the lava's row on the ways out), and what it is; nil where the
-- lava lies (or outside the hall's floor).
function N.hall_level(u, v)
	local H = N.HALL
	local d2 = u * u + v * v
	if d2 <= H.R * H.R then
		if d2 <= H.CROWN * H.CROWN then return 2, "plateau" end
		if d2 <= H.MIDDLE * H.MIDDLE then return 1, "plateau" end
		return 0, "plateau"
	end
	-- (the path's last row meets the rim beside the plateau's one cell there, -R 0: three
	-- wide onto it)
	if v >= -1 and v <= 1 and u >= H.PATH_FROM and u <= H.PATH_TO + 1 then return 0, "path" end
	if u >= H.PATH_FROM and u <= H.PATH_TO then
		local av = v < 0 and -v or v
		if av <= 3 then
			for _, u0 in ipairs(H.SHELF_U) do
				if u >= u0 - 1 and u <= u0 + 1 then return av == 2 and -1 or -2, "shelf" end
			end
		end
		return nil
	end
	-- the spokes round the plateau: a band of 1.2 per level past the rim's edge (LEDGE), a
	-- ray's cells within 1.5 of it (the landing within 2.5: five wide)
	local e = sqrt(d2) - H.R
	if e > H.LEDGE[3] then return nil end
	local level = e <= H.LEDGE[1] and 0 or (e <= H.LEDGE[2] and -1 or -2)
	-- (the landing from the rim's edge, five wide onto it)
	if v >= -2 and v <= 2 and u >= H.LANDING_U - 1 and u <= H.LANDING_U + 2 then
		return level, "landing"
	end
	for _, deg in ipairs(H.SPOKES) do
		local a = deg * math.pi / 180
		local cu, cv = math.cos(a), math.sin(a)
		local along, across = u * cu + v * cv, v * cu - u * cv
		if along > 0 and across >= -1.5 and across <= 1.5 then return level, "shelf" end
	end
	return nil
end
-- The arena's zone for the creatures' calm (as the arrival hall's, N.calm_zone): the path
-- and its shelves' feet rows; every creature keeps its reach from it (the plateau lies 34
-- from every other walking cell: proofs.lua arena "reach").
function N.arena_zone(h)
	local H = N.HALL
	local x1, z1 = N.hall_xz(h, H.PATH_FROM, -3)
	local x2, z2 = N.hall_xz(h, H.PATH_TO + 1, 3)
	return {x1 = min(x1, x2), x2 = max(x1, x2), z1 = min(z1, z2), z2 = max(z1, z2), y1 = h.y - 2, y2 = h.y}
end
-- The encounter's data (Round 91 HALL; the read interface's `altar`, main.lua, for ALTAR
-- and BOSS): every position a node position (feet cells: the floor node is one below),
-- lists in a fixed order. `h` the hall (x, z the plateau's centre, y the rim's feet row,
-- ax, az its axis), `s` its site (the beach).
function N.arena_data(h, s)
	local H = N.HALL
	local function at(u, v, dy)
		local x, z = N.hall_xz(h, u, v)
		return {x = x, y = h.y + dy, z = z}
	end
	local d = {site = s.id, axis = {x = h.ax, z = h.az}, centre = {x = h.x, y = h.y, z = h.z},
		radius = H.R, middle = H.MIDDLE, crown = H.CROWN, pool = H.POOL, reach = H.REACH,
		-- (the pool's natural outline lies within pool_hi of P: the lake a player can wade,
		-- the arena's bound; Round 91 fix round)
		pool_hi = H.POOL_HI,
		node = at(H.ALTAR_U, 0, 0), facing = {x = nz(-h.ax), z = nz(-h.az)}, beach = at(H.RETURN_U, 0, 0),
		plateau = {}, path = {}, shelves = {}, bailiffs = {}, landing = {}, column = {}, glow = {}}
	-- (the plateau's cells whose floor node glows, Round 91 PLACES)
	for _, q in ipairs(H.FLOOR_GLOW) do
		local l = N.hall_level(q[1], q[2])
		d.glow[#d.glow + 1] = at(q[1], q[2], l)
	end
	-- (the altar's own cell holds its node, Round 91 PLACES: 528 cells)
	for u = -H.R, H.R do
		for v = -H.R, H.R do
			local l, kind = N.hall_level(u, v)
			if kind == "plateau" and not (u == H.ALTAR_U and v == 0) then d.plateau[#d.plateau + 1] = at(u, v, l) end
		end
	end
	for u = H.PATH_FROM, H.PATH_TO + 1 do
		for v = -1, 1 do
			local _, kind = N.hall_level(u, v)
			if kind == "path" then d.path[#d.path + 1] = at(u, v, 0) end
		end
	end
	-- the ways out of the lava: beside the path (from the beach on, the -v side first), then
	-- round the plateau by angle; each with its cells (levels 0, -1, -2) and `out`, the
	-- shelf's middle cell in the lava's row, where one climbs out (round the plateau its cell
	-- in the lava's row nearest the ray, the first in u, v order of those as near)
	for _, u0 in ipairs(H.SHELF_U) do
		for _, sg in ipairs({-1, 1}) do
			local sh = {kind = "path", cells = {}, out = at(u0, 3 * sg, -2)}
			for u = u0 - 1, u0 + 1 do
				for k = 2, 3 do sh.cells[#sh.cells + 1] = at(u, k * sg, k == 2 and -1 or -2) end
			end
			d.shelves[#d.shelves + 1] = sh
		end
	end
	for _, deg in ipairs(H.SPOKES) do
		local a = deg * math.pi / 180
		local cu, cv = math.cos(a), math.sin(a)
		local sh = {kind = "plateau", deg = deg, cells = {}}
		local o, best = floor(H.R + H.LEDGE[3]) + 1, math.huge
		for u = -o, o do
			for v = -o, o do
				local l, kind = N.hall_level(u, v)
				local along, across = u * cu + v * cv, v * cu - u * cv
				if kind == "shelf" and u * u + v * v > H.R * H.R and along > 0 and abs(across) <= 1.5 then
					sh.cells[#sh.cells + 1] = at(u, v, l)
					if l == -2 and abs(across) < best - 1e-9 then best, sh.out = abs(across), at(u, v, l) end
				end
			end
		end
		d.shelves[#d.shelves + 1] = sh
		for _, b in ipairs(H.BAILIFFS) do
			if b == deg then d.bailiffs[#d.bailiffs + 1] = #d.shelves end
		end
	end
	for u = H.LANDING_U - 1, H.LANDING_U + 2 do
		for v = -2, 2 do
			local l, kind = N.hall_level(u, v)
			if kind == "landing" then d.landing[#d.landing + 1] = at(u, v, l) end
		end
	end
	for dy = -2, H.COLUMN_ROWS - 3 do
		for u = H.COLUMN_U, H.COLUMN_U + 2 do
			for v = -1, 1 do d.column[#d.column + 1] = at(u, v, dy) end
		end
	end
	-- LAVA's session box (grug_nether.demonic_lava open, read_heights): every cell above,
	-- from the lava's row (read_heights finds no floor over the lake there) to the column's top
	local b = {x1 = math.huge, x2 = -math.huge, z1 = math.huge, z2 = -math.huge}
	for _, list in ipairs({d.plateau, d.path, d.landing, d.column}) do
		for _, q in ipairs(list) do
			b.x1, b.x2, b.z1, b.z2 = min(b.x1, q.x), max(b.x2, q.x), min(b.z1, q.z), max(b.z2, q.z)
		end
	end
	for _, sh in ipairs(d.shelves) do
		for _, q in ipairs(sh.cells) do
			b.x1, b.x2, b.z1, b.z2 = min(b.x1, q.x), max(b.x2, q.x), min(b.z1, q.z), max(b.z2, q.z)
		end
	end
	d.box = {min = {x = b.x1, y = h.y - 3, z = b.z1}, max = {x = b.x2, y = h.y + H.COLUMN_ROWS - 3, z = b.z2}}
	return d
end
-- A statue gallery's statues (STATUE_AT along the free diagonals, 2 x 2) lie this far from
-- its centre at most: CAST's Latchstones perch beside them (nether_places.lua).
N.STATUE_REACH = 13
-- The creatures keep their reach from every calm zone (the hall's and the arena's): the
-- distance from feet at (x, y, z) to the nearest.
function N.calm_far(zones, x, y, z)
	local best = math.huge
	for _, zone in ipairs(zones) do best = min(best, N.calm_dist(zone, x, y, z)) end
	return best
end
-- The drops (a shaft from a cavern into the poison lake below it) and the mini-boss
-- sites, chosen before the relief: the mini-boss's cavern holds its 9 x 9 ground.
N.BOSS_APART = 100
-- The calm zones of a level: the arrival hall's and the altar's arena's (N.arena_zone).
local function calm_zones(g)
	local zones = {N.calm_zone(g.sites[g.hall])}
	if g.arena then zones[2] = N.arena_zone(g.arena) end
	return zones
end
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
	local calm = calm_zones(g)
	for id = 1, #S do
		local s = S[id]
		if s.open and (s.type == "worm_field" or s.type == "sulphur_grotto" or
				s.type == "plain" or s.type == "chasm") and not s.channel and not s.drop and
				(not well[id] or s.reach - 2 >= N.PLATEAU + 2) and dist[id] and dist[id] >= 2 and s.rmin >= 8 and
				N.calm_far(calm, s.x, s.y, s.z) >= N.CALM.boss then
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

-- ---- the places of interest (Round 91 PLACES; round91-plan.md section 2.2 and 2.6, the POI
-- design r91/poi/design.md) ------------------------------------------------------------
-- `pois` places a floor (4: 32 a layout), eight kinds, each in a cavern of its type that is
-- neither the hall, beside the hall, a mini-boss's nest, a cavern the lava runs through nor
-- one with a drop's hole, never beside another of its kind; the kinds dealt to the floors
-- by their bands (N.PLACE `floors`), the Ember Waystones one every two floors. A place is
-- laid out in its cavern's own axes: u along `axis` (a cardinal direction, away from the
-- ways where it can) toward its head (the strongbox, the lectern, the stone, the bloom), v
-- across it (v = u turned a quarter toward +z from +x, as the altar's hall). Its ground is
-- held by hard relief zones at fixed levels (a level floor, a dais, terraces, a pit), and
-- everything it writes (N.place_cells: decor nodes, a geyser's vent stones, a pool, statues on
-- their plinths) and every spot stands on one of them, so every level is known here; the ways'
-- mouths take their levels from them (plan_relief). Its creatures replace the cavern's
-- arrangement. The forms per kind (three, the waystone one) are dealt in turn over the
-- layout, never one form twice on a floor; each is laid out for the cavern it gets (a
-- plain's narrowest radius is 7 to 10 after PACK, so the design's footprints shrink).
N.PLACE = {
	geysers = {types = {"sulphur_grotto"}, floors = {1, 99}, forms = {"lanes", "ring", "terraces"}},
	counting_house = {types = {"plain"}, floors = {1, 99}, forms = {"office", "ledger_hall", "strongroom"}},
	cathedral = {types = {"statue_gallery"}, floors = {2, 99}, forms = {"nave", "crossing", "chapter_ring"},
		boss = "lintel_wardens"},
	voices = {types = {"plain"}, floors = {2, 99}, forms = {"colonnade", "rotunda", "choir"},
		boss = "widow_of_echoes"},
	bone_bridge = {types = {"gallery"}, floors = {1, 98}, forms = {"straight", "dogleg", "star", "spur"},
		boss = "plumb_collector"},
	camp = {types = {"plain", "worm_field", "chasm"}, floors = {1, 5}, forms = {"barricade", "ledge", "scattered"}},
	nest = {types = {"worm_field"}, floors = {1, 99}, forms = {"pit", "wall", "field"}, boss = "cradleback"},
	waystone = {types = {"plain", "worm_field"}, floors = {2, 99}, forms = {"stone_ring"}},
}
-- the kinds in the order their caverns are sought on a floor (the scarcest first)
N.PLACE_ORDER = {"bone_bridge", "cathedral", "nest", "geysers", "waystone", "voices", "counting_house", "camp"}
-- The mini-bosses' rooms (MODEL's handover: a square of n nodes, `rows` free over it) where
-- one holds a place of its family (the user's Q6: at most one each a layout, counted as one
-- of its floor's mini-boss sites; MINIBOSS reads `boss` and `spots.boss`).
N.BOSS_ROOM = {lintel_wardens = {8, 5}, widow_of_echoes = {7, 4}, plumb_collector = {9, 5}, cradleback = {9, 4}}
-- A geyser's cloud (grug_nether gas.lua; the design: radius 2 to 3, a period of 6 to 10 s)
N.VENT_R, N.VENT_PERIOD = 2, {6, 10}
-- the fewest vents a geysers place and a nest has (the design: 4 to 9 and 5 to 9; a nest's
-- since Round 91 NEST: N.NEST)
N.GEYSER_VENTS, N.NEST_VENTS = 4, 7
-- The Worm Nest's sacs and vents (Round 91 NEST, the user after WIRE: "raise the number of sacs
-- and the number of worms allowed at most a little, so that players get real problems if they
-- do not destroy the sacs"; the coordinator's default, about half more, until his word):
-- `sacs` the sacs a nest plans, the larger caverns' (footprint F of `large` and more) and the
-- smaller ones' (was three to five), on the place's rim (a ring of cells F - 1 to F from its
-- centre), spread round it, never on a vent, in a way's mouth or the Cradleback's room; fewer
-- than `sacs_min` refuse the form; no cell lies within `reach` (a melee player's reach, the
-- area skills' radii 3 to 5) of every sac, so nobody bursts them all from one spot. `vents`
-- the vents it plans (each risen worm needs a free one: grug_mobs nether_cast.lua C.SAC.cap 9
-- worms a nest), at least N.NEST_VENTS, `apart2` the squared distance two keep (was 9).
N.NEST = {sacs = {8, 7}, large = 7, sacs_min = 6, reach = 4, vents = 9, apart2 = 5}
-- the rows a family's spot keeps clear (CAST: three, four over a Bankbreaker's raised wrist)
N.FAMILY_ROWS = {latchstone = 3, stillvoice = 3, bankbreaker = 4}
-- the nodes a place writes (raster.lua R.PLACE_KINDS names them)
-- A strongbox's coins (the user's Q4: 3, with the audit) and the camp's pack are the game
-- logic's (grug_nether places.lua); a sac pays nothing (grug_mobs nether_places.lua).

-- (u, v) of a place at (cx, cz) along (ax, az) in world x, z
local function place_xz(q, u, v) return q.x + u * q.ax - v * q.az, q.z + u * q.az + v * q.ax end
-- a direction (du, dv) in world x, z
local function place_dir(q, du, dv) return nz(du * q.ax - dv * q.az), nz(du * q.az + dv * q.ax) end
N.place_xz, N.place_dir = place_xz, place_dir
-- param2 of a decor node facing (fx, fz) (its front, the -z face at facedir 0), and of a
-- statue's mesh (forward +z at facedir 0)
local FRONT_P2 = {["0,-1"] = 0, ["-1,0"] = 1, ["0,1"] = 2, ["1,0"] = 3}
local MESH_P2 = {["0,1"] = 0, ["1,0"] = 1, ["0,-1"] = 2, ["-1,0"] = 3}
N.MESH_KINDS = {statue = true, statue_broken = true}
local function local_zone_dist(k, u, v)
	if k.r then
		local du, dv = u - k.u, v - k.v
		return sqrt(du * du + dv * dv) - k.r
	end
	local vu, vv = k.u2 - k.u1, k.v2 - k.v1
	local len2 = vu * vu + vv * vv
	local t = len2 > 0 and ((u - k.u1) * vu + (v - k.v1) * vv) / len2 or 0
	if t < 0 then t = 0 elseif t > 1 then t = 1 end
	local eu, ev = u - (k.u1 + t * vu), v - (k.v1 + t * vv)
	return sqrt(eu * eu + ev * ev) - k.w
end

-- A place's plan in its own axes: zones (discs {u, v, r, l}, bands {u1, v1, u2, v2, w, l}),
-- cells {u, v, dy, kind, face = {du, dv}, opt} (dy over the feet row of its ground; -1 the
-- floor node itself; `opt` a cell that may be left out where a way needs the room),
-- `fill` rows (a counter wall to the cavern's outline: {u, v1, v2, kind, gap = {lo, hi}}),
-- `pillars` (buttresses floor to roof, {u, v}), spots and creatures.
local function plan_new()
	return {zones = {}, cells = {}, fills = {}, pillars = {}, spots = {}, packs = {}, lurks = {},
		families = {}, vents = {}, refuges = {}, statues = {}, sacs = {}, audit = {}, pool = {}}
end
local function disc(pl, u, v, r, l) pl.zones[#pl.zones + 1] = {u = u, v = v, r = r, l = l} end
local function band(pl, u1, v1, u2, v2, w, l)
	pl.zones[#pl.zones + 1] = {u1 = u1, v1 = v1, u2 = u2, v2 = v2, w = w, l = l}
end
-- an octagon of bands at radius rr round (u, v), level l
local function ring(pl, u, v, rr, w, l)
	for k = 0, 7 do
		local a1, a2 = k * math.pi / 4, (k + 1) * math.pi / 4
		band(pl, u + rr * math.cos(a1), v + rr * math.sin(a1), u + rr * math.cos(a2), v + rr * math.sin(a2), w, l)
	end
end
local function cell(pl, u, v, dy, kind, face, opt)
	pl.cells[#pl.cells + 1] = {u = u, v = v, dy = dy, kind = kind, face = face, opt = opt}
end
local function level_of(pl, u, v)
	for _, k in ipairs(pl.zones) do
		if local_zone_dist(k, u, v) <= 0 then return k.l end
	end
	return nil
end
-- a statue on its plinth at (u, v) facing (fu, fv): living ones are the place's
-- Latchstones (their stone stands in the first air cell over the plinth, CAST)
local function statue(pl, u, v, fu, fv)
	cell(pl, u, v, 0, "plinth")
	pl.statues[#pl.statues + 1] = {u = u, v = v, face = {fu, fv}}
end
-- the face toward (0, 0) from (u, v), snapped to an axis
local function face_in(u, v)
	if abs(u) >= abs(v) then return {u > 0 and -1 or 1, 0} end
	return {0, v > 0 and -1 or 1}
end
-- n spread points of a list, by the seed
local function pick_spread(list, n, r)
	local out, step = {}, #list / n
	local off = r.float() * step
	for i = 0, n - 1 do
		local j = floor(off + i * step) % #list + 1
		out[#out + 1] = list[j]
	end
	return out
end

-- The forms: each returns its plan for a cavern of footprint F (the spots' largest distance
-- from its centre: the narrowest radius less 2) or nil when F is too small. `hold` asks for
-- the mini-boss's room.
local FORMS = {}
-- Sulphur Geysers: vent stones in the floor, each a cloud of VENT_R one row over it on a
-- clock (phase, a share of the period); the bloom at the head (the Sulphur-cured boon);
-- refuges outside every cloud; vents never linked (more than 2 VENT_R + LINK apart: a chain
-- never runs between them; the clock is the place's, not a chain's)
FORMS.lanes = function(F)
	if F < 5 then return nil end
	local pl = plan_new()
	disc(pl, 0, 0, F + 0.5, 0)
	-- rows six apart across the grotto, firing as a wave toward the bloom
	local rows = F >= 9 and {-6, 0, 6} or {-4, 2}
	for i, u in ipairs(rows) do
		for _, v in ipairs({-3, 3}) do pl.vents[#pl.vents + 1] = {u = u, v = v, phase = (i - 1) / #rows} end
	end
	cell(pl, F, 0, 0, "bloom", {-1, 0})
	pl.spots.bloom = {u = F, v = 0, front = {u = F - 1, v = 0}}
	pl.packs[1] = {u = rows[1] + 3, v = 0}
	return pl
end
FORMS.ring = function(F)
	if F < 5 then return nil end
	local pl = plan_new()
	disc(pl, 0, 0, F + 0.5, 0)
	-- vents round the bloom; opposite ones fire in turn, so the safe side turns round it
	local at = {{3, 3}, {-3, 3}, {-3, -3}, {3, -3}}
	if F >= 7 then
		at = {}
		for k = 0, 4 do
			local a = (k + 0.5) * 2 * math.pi / 5
			at[#at + 1] = {floor(5 * math.cos(a) + 0.5), floor(5 * math.sin(a) + 0.5)}
		end
	end
	for k, q in ipairs(at) do pl.vents[#pl.vents + 1] = {u = q[1], v = q[2], phase = ((k - 1) % 2) / 2} end
	cell(pl, 0, 0, 0, "bloom", {-1, 0})
	pl.spots.bloom = {u = 0, v = 0, front = {u = -1, v = 0}}
	pl.packs[1] = F >= 7 and {u = 1, v = 1} or {u = 0, v = 2}
	return pl
end
FORMS.terraces = function(F)
	if F < 5 then return nil end
	local pl = plan_new()
	-- terraces climbing toward the bloom, each a level a band (two zones a level apart keep
	-- three nodes between them: raster.lua level_grid), their vents firing together from
	-- the bottom up: two in the smaller grottos (the bloom's terrace has none), three where
	-- the grotto has room
	if F >= 8 then
		band(pl, -7, -F, -7, F, 1, 0)
		band(pl, -2, -F, -2, F, 1, 1)
		disc(pl, F - 2, 0, 3, 2)
		pl.vents = {{u = -7, v = -3, phase = 0}, {u = -7, v = 3, phase = 0}, {u = -2, v = 0, phase = 1 / 3},
			{u = F - 2, v = -3, phase = 2 / 3}, {u = F - 2, v = 3, phase = 2 / 3}}
		pl.packs[1] = {u = -2, v = -4}
	else
		band(pl, -2, -F, -2, F, 1, 0)
		disc(pl, F - 1, 0, 2, 1)
		pl.vents = {{u = -2, v = -3, phase = 0}, {u = -2, v = 3, phase = 0.5}}
		pl.packs[1] = {u = F - 1, v = 1}
	end
	cell(pl, F, 0, 0, "bloom", {-1, 0})
	pl.spots.bloom = {u = F, v = 0, front = {u = F - 1, v = 0}}
	return pl
end
-- Counting House of the Undertithe: the strongbox (3 coins a character and reset, the
-- audit's Wicklings at `audit`), desks with coin heaps, a counter
local function desks(pl, u_from, u_to, F, r)
	for u = u_from, u_to, -3 do
		for _, v in ipairs({-3, -2, 2, 3}) do
			if u * u + v * v <= F * F then
				cell(pl, u, v, 0, "desk", {1, 0}, true)
				if r.chance(0.4) then cell(pl, u, v, 1, "coin_heap", nil, true) end
			end
		end
	end
end
FORMS.office = function(F, r)
	if F < 5 then return nil end
	local pl = plan_new()
	disc(pl, 0, 0, F + 0.5, 0)
	for v = 2, F do
		for _, sg in ipairs({-1, 1}) do
			if (F - 2) * (F - 2) + v * v <= (F + 0.5) * (F + 0.5) then cell(pl, F - 2, sg * v, 0, "counter", {-1, 0}) end
		end
	end
	cell(pl, F, 0, 0, "strongbox", {-1, 0})
	pl.spots.box = {u = F, v = 0, front = {u = F - 1, v = 0}}
	pl.audit = {{u = F - 1, v = -2}, {u = F - 1, v = 2}}
	desks(pl, F - 5, -F + 2, F, r)
	pl.packs[1] = {u = F - 5, v = 0}
	return pl
end
FORMS.ledger_hall = function(F, r)
	if F < 7 then return nil end
	local pl = plan_new()
	-- the counter's dais a level up at the head, the hall's floor below it (three nodes
	-- between them)
	disc(pl, F - 1, 0, 1.5, 1)
	disc(pl, -1, 0, F - 4.5, 0)
	cell(pl, F, 0, 0, "strongbox", {-1, 0})
	pl.spots.box = {u = F, v = 0, front = {u = F - 1, v = 0}}
	pl.audit = {{u = F - 1, v = -1}, {u = F - 2, v = 0}}
	desks(pl, F - 6, -F + 2, F, r)
	pl.families[1] = {family = "stillvoice", u = F - 1, v = 1, face = {-1, 0}}
	return pl
end
FORMS.strongroom = function(F, r)
	if F < 5 then return nil end
	local pl = plan_new()
	disc(pl, 0, 0, F + 0.5, 0)
	-- a counter wall across the whole cavern (to its outline: `fills`) with one gap two wide
	pl.fills[1] = {u = 1, kind = "counter", face = {-1, 0}, gap = {0, 1}}
	cell(pl, F, 0, 0, "strongbox", {-1, 0})
	pl.spots.box = {u = F, v = 0, front = {u = F - 1, v = 0}}
	pl.audit = {{u = 3, v = -2}, {u = 3, v = 3}}
	desks(pl, -3, -F + 2, F, r)
	pl.families[1] = {family = "bankbreaker", u = -1, v = 0, face = {-1, 0}}
	return pl
end
-- Gargoyle Cathedral: statues on plinths (2 to 4 living: the Latchstones), the lectern
-- (the Stone Ward boon)
FORMS.nave = function(F, r, hold)
	if F < 8 then return nil end
	local pl = plan_new()
	disc(pl, 0, 0, F, 0)
	local a = F >= 14 and 3 or 2
	local top = hold and F - 10 or F - 4
	for u = -F + 3, top, 3 do
		for _, sg in ipairs({-1, 1}) do
			local v = sg * (a + 1)
			if u * u + v * v <= (F - 1) * (F - 1) then statue(pl, u, v, 0, -sg) end
		end
	end
	cell(pl, F, 0, 0, "lectern", {-1, 0})
	pl.spots.lectern = {u = F, v = 0, front = {u = F - 1, v = 0}}
	if hold then pl.room = {u = F - 6, v = 0} end
	return pl
end
FORMS.crossing = function(F, r, hold)
	if F < 9 then return nil end
	local pl = plan_new()
	disc(pl, 0, 0, F, 0)
	local ds = {5}
	if F >= 11 then ds[2] = 8 end
	for _, d in ipairs(ds) do
		for _, sg in ipairs({-1, 1}) do
			for _, sv in ipairs({-1, 1}) do
				statue(pl, sg * d, sv * 2, -sg, 0)
				statue(pl, sv * 2, sg * d, 0, -sg)
			end
		end
	end
	cell(pl, F, 0, 0, "lectern", {-1, 0})
	pl.spots.lectern = {u = F, v = 0, front = {u = F - 1, v = 0}}
	if hold then return nil end
	return pl
end
FORMS.chapter_ring = function(F, r, hold)
	if F < 8 then return nil end
	local pl = plan_new()
	disc(pl, 0, 0, F, 0)
	local rr = F - 2
	local n = min(14, max(8, floor(2 * math.pi * rr / 4)))
	local seen = {}
	for k = 0, n - 1 do
		local a = (k + 0.5) * 2 * math.pi / n
		local u, v = floor(rr * math.cos(a) + 0.5), floor(rr * math.sin(a) + 0.5)
		if not seen[u .. "," .. v] then
			seen[u .. "," .. v] = true
			local f = face_in(u, v)
			statue(pl, u, v, f[1], f[2])
		end
	end
	cell(pl, 0, 0, 0, "lectern", {-1, 0})
	pl.spots.lectern = {u = 0, v = 0, front = {u = -1, v = 0}}
	if hold then return nil end
	return pl
end
-- Hall of Voices: a sunken pool of poison one node deep (its water in the floor's row, so
-- its bank is a way out everywhere), buttresses floor to roof, the Stillvoices behind
-- them, the speaking stone at the head (the boon against the draw once they are dead)
FORMS.colonnade = function(F, r, hold)
	if F < 5 then return nil end
	local pl = plan_new()
	disc(pl, 0, 0, F + 0.5, 0)
	local top = hold and -F + 6 or F - 3
	for u = -F + 3, top do
		if u ~= -1 and u ~= 0 then
			for _, v in ipairs({-1, 0}) do pl.pool[#pl.pool + 1] = {u = u, v = v} end
		end
	end
	for _, u in ipairs(F >= 7 and {-4, 0, 4} or {-3, 0, 3}) do
		for _, v in ipairs({-3, 2}) do
			if u * u + v * v <= F * F then pl.pillars[#pl.pillars + 1] = {u = u, v = v} end
		end
	end
	-- (each Stillvoice right behind a buttress, the buttress between her and the pool)
	local us = F >= 7 and {-4, 4} or {-3, 3}
	for _, q in ipairs({{us[1], -4}, {us[2], 3}, {us[2], -4}, {us[1], 3}}) do
		pl.families[#pl.families + 1] = {family = "stillvoice", u = q[1], v = q[2], face = {0, q[2] > 0 and -1 or 1}}
	end
	cell(pl, F, 0, 0, "speaking_stone", {-1, 0})
	pl.spots.stone = {u = F, v = 0, front = {u = F - 1, v = 0}}
	if hold then pl.room = {u = F - 4, v = 0} end
	return pl
end
FORMS.rotunda = function(F, r, hold)
	if F < 7 or hold then return nil end
	local pl = plan_new()
	disc(pl, 0, 0, F + 0.5, 0)
	for u = -4, 4 do
		for v = -4, 4 do
			local d = sqrt(u * u + v * v)
			if d > 2.5 and d <= 3.5 and not (u < 0 and v >= -1 and v <= 1) then
				pl.pool[#pl.pool + 1] = {u = u, v = v}
			end
		end
	end
	-- (the buttresses just outside the pool's ring, the Stillvoices behind them as far out as
	-- the cavern allows: review L3, a buttress between each and the pool)
	local rb, rv = 4.5, min(6, F - 0.5)
	for k = 0, 5 do
		local a = (k + 0.5) * math.pi / 3
		pl.pillars[#pl.pillars + 1] = {u = floor(rb * math.cos(a) + 0.5), v = floor(rb * math.sin(a) + 0.5)}
	end
	-- (behind four of the six buttresses, on their rays)
	for _, k in ipairs({0, 1, 3, 4}) do
		local a = (k + 0.5) * math.pi / 3
		local u, v = floor(rv * math.cos(a) + 0.5), floor(rv * math.sin(a) + 0.5)
		local f = face_in(u, v)
		pl.families[#pl.families + 1] = {family = "stillvoice", u = u, v = v, face = f}
	end
	cell(pl, 1, 0, 0, "speaking_stone", {-1, 0})
	pl.spots.stone = {u = 1, v = 0, front = {u = 0, v = 0}}
	return pl
end
FORMS.choir = function(F, r, hold)
	if F < 5 or hold then return nil end
	local pl = plan_new()
	-- a row a level up at the back, stepping down to the pool at the head (three nodes
	-- between the two zones)
	band(pl, -F + 1.5, -F, -F + 1.5, F, 1, 1)
	band(pl, 3.25, -F, 3.25, F, F - 2.25, 0)
	for u = F - 1, F do
		for v = -2, 2 do pl.pool[#pl.pool + 1] = {u = u, v = v} end
	end
	for _, q in ipairs({{-F + 1, -3}, {-F + 1, 3}, {-F + 2, 0}, {-F + 2, -5}}) do
		if q[1] * q[1] + q[2] * q[2] <= F * F then
			pl.families[#pl.families + 1] = {family = "stillvoice", u = q[1], v = q[2], face = {1, 0}}
		end
	end
	for _, q in ipairs({{1, -4}, {1, 4}}) do pl.pillars[#pl.pillars + 1] = {u = q[1], v = q[2]} end
	cell(pl, F - 2, 0, 0, "speaking_stone", {-1, 0})
	pl.spots.stone = {u = F - 2, v = 0, front = {u = F - 3, v = 0}}
	return pl
end
-- Fallen Camp: the supply pack (once per character and reset), crates, bedrolls, a cold fire
-- ring, a banner of no faction, a torn shelter fly and a spilled cookpot: a camp lived in, then
-- fled (Round 91 WIRE: the art's plans, tools/r91_art/HANDOVER.md "Placement sketches", in the
-- form's own axes: the plans' x is u, their z is v, each piece with its facedir there, front -v
-- at 0, -u at 1, +v at 2, +u at 3). Every piece but the pack and the hearth is optional (left
-- out where a way's mouth needs the room); the pack's front cell stays free, and in the
-- scattered form the banner's creature spot.
local CAMP_FACE = {[0] = {0, -1}, {-1, 0}, {0, 1}, {1, 0}}
local function piece(pl, u, v, kind, fd, opt)
	for _, c in ipairs(pl.cells) do
		if c.u == u and c.v == v then return end
	end
	cell(pl, u, v, 0, kind, CAMP_FACE[fd], opt)
end
-- A plan mirrored across its axis (v to -v; a piece's facing with it): a camp tries each turn
-- and its mirror and keeps the one that keeps the most of its plan (plan_places try)
local function mirror(pl)
	local function m(q)
		if q.v then q.v = nz(-q.v) end
		if q.v1 then q.v1, q.v2 = nz(-q.v1), nz(-q.v2) end
		if q.face then q.face = {q.face[1], nz(-q.face[2])} end
		if q.front then m(q.front) end
	end
	for _, list in ipairs({pl.zones, pl.cells, pl.packs, pl.families, pl.vents, pl.sacs, pl.statues, pl.audit,
			pl.pool, pl.pillars}) do
		for _, q in ipairs(list) do m(q) end
	end
	for _, sp in pairs(pl.spots) do m(sp) end
	return pl
end
-- The barricade (the plan as drawn: a ring of crates with a three-cell break on each side
-- along the axis, the bedrolls kicked back at the four corners inside, the fly against the back
-- wall, the kettle beside the cold fire, the pack facing the fire)
FORMS.barricade = function(F)
	if F < 5 then return nil end
	local pl = plan_new()
	disc(pl, 0, 0, F + 0.5, 0)
	piece(pl, 0, 0, "fire_ring", 0)
	piece(pl, 0, 2, "supply_pack", 0)
	pl.spots.stash = {u = 0, v = 2, front = {u = 0, v = 1}}
	for _, q in ipairs({{1, 0, "spilled_pot", 0}, {0, -2, "fallen_fly", 1}, {1, -3, "banner", 2},
			{-2, -2, "bedroll", 2}, {2, -2, "bedroll", 2}, {-2, 2, "bedroll", 0}, {2, 2, "bedroll", 0},
			{-1, -4, "crate", 3}, {0, -4, "crate", 0}, {1, -4, "crate", 1}, {-3, -3, "crate", 3},
			{-2, -3, "crate", 0}, {2, -3, "crate", 0}, {3, -3, "crate", 1}, {-3, -2, "crate", 1},
			{3, -2, "crate", 3}, {-3, 2, "crate", 1}, {3, 2, "crate", 3}, {-3, 3, "crate", 3},
			{-2, 3, "crate", 0}, {2, 3, "crate", 0}, {3, 3, "crate", 1}, {-1, 4, "crate", 3},
			{0, 4, "crate", 0}, {1, 4, "crate", 1}}) do
		piece(pl, q[1], q[2], q[3], q[4], true)
	end
	pl.packs[1] = {u = -2, v = 0}
	return pl
end
-- The ledge (the plan: the hearth's disc of radius 2 a level up at the head, the pack on its
-- far lip facing back, the kettle off to one side; the snapped fly and a crate on the lower
-- approach, either side of the line from the entrance, inside the lower ground's disc: a level
-- needs 1.5 nodes, so nothing of the lower ground lies within 3 of the ledge)
FORMS.ledge = function(F)
	if F < 7 then return nil end
	local pl = plan_new()
	disc(pl, F - 2, 0, 2, 1)
	disc(pl, -2, 0, F - 5, 0)
	local h = F - 3 -- (the plan's x 0 at u F - 3: its hearth at F - 2)
	piece(pl, h + 1, 0, "fire_ring", 1)
	piece(pl, h + 3, 0, "supply_pack", 1)
	pl.spots.stash = {u = F, v = 0, front = {u = F - 1, v = 0}}
	for _, q in ipairs({{1, -2, "bedroll", 2}, {0, -1, "banner", 3}, {2, -1, "spilled_pot", 2},
			{1, 2, "bedroll", 0}}) do
		piece(pl, h + q[1], q[2], q[3], q[4], true)
	end
	piece(pl, F - 8, -1, "crate", 2, true)
	piece(pl, F - 8, 1, "fallen_fly", 0, true)
	pl.packs[1] = {u = -2, v = 0}
	return pl
end
-- Scattered (the plan worked outwards from the stash and the banner: the pack on the rim facing
-- in, a fly two cells before it past its free front cell, the cold fire, a bedroll and the
-- kettle round the middle, a second fly near the rear by the banner; the crates the seed
-- scatters as before, where they fit)
FORMS.scattered = function(F, r)
	if F < 5 then return nil end
	local pl = plan_new()
	disc(pl, 0, 0, F + 0.5, 0)
	local a0 = r.float() * 2 * math.pi
	local su, sv = floor((F - 1) * math.cos(math.pi / 6) + 0.5), floor((F - 1) * math.sin(math.pi / 6) + 0.5)
	local f = face_in(su, sv)
	cell(pl, su, sv, 0, "supply_pack", f)
	pl.spots.stash = {u = su, v = sv, front = {u = su + f[1], v = sv + f[2]}}
	-- (the cells kept free: the pack's front, the banner's creature spot, the pack's)
	local free = {[(su + f[1]) .. "," .. (sv + f[2])] = true, ["0," .. (-F + 3)] = true, ["-2,1"] = true}
	local function put(u, v, kind, fd)
		if not free[u .. "," .. v] then piece(pl, u, v, kind, fd, true) end
	end
	put(-1, -F + 2, "banner", 2)
	put(0, 1, "fire_ring", 2)
	put(-1, -1, "bedroll", 2)
	put(2, -1, "spilled_pot", 0)
	put(su + 2 * f[1], sv + 2 * f[2], "fallen_fly", 3)
	put(1, -F + 4, "fallen_fly", 3)
	for k = 0, 6 do
		local a = a0 + k * 2 * math.pi / 7
		local d = 2.5 + (F - 3.5) * r.float()
		local u, v = floor(d * math.cos(a) + 0.5), floor(d * math.sin(a) + 0.5)
		if abs(u - su) + abs(v - sv) > 2 and (u ~= 0 or v ~= 0) then put(u, v, "crate", k % 4) end
	end
	pl.families[1] = {family = "stillvoice", u = 0, v = -F + 3, face = {0, -1}}
	pl.packs[1] = {u = -2, v = 1}
	return pl
end
-- Worm Nest: vents (a worm lies buried at one, a new worm rises at one; plain floor, no vent
-- stone since Round 91 VENT), the brood sacs' spots, worms at vents.
-- The sacs' spots are candidates (Round 91 NEST): every cell of the place's rim, F - 1 to F from
-- its centre, by angle round it; realize takes N.NEST.sacs of those that may hold one, spread.
local function nest_rim(pl, F)
	local rim = {}
	for u = -F, F do
		for v = -F, F do
			local d2 = u * u + v * v
			if d2 > (F - 1) * (F - 1) and d2 <= F * F then
				rim[#rim + 1] = {u = u, v = v, a = math.atan2(v, u), d2 = d2}
			end
		end
	end
	table.sort(rim, function(a, b)
		if a.a ~= b.a then return a.a < b.a end
		return a.d2 < b.d2
	end)
	for _, q in ipairs(rim) do pl.sacs[#pl.sacs + 1] = {u = q.u, v = q.v} end
end
-- (vents n at most, scattered between `inner` and F - 1 from the centre, N.NEST.apart2 apart;
-- `ok(u, v)` a further rule)
local function nest_scatter(pl, F, r, inner, n, ok_at)
	local tries = 0
	while #pl.vents < n and tries < 200 do
		tries = tries + 1
		local a, d = r.float() * 2 * math.pi, inner + (F - 1 - inner) * r.float()
		local u, v = floor(d * math.cos(a) + 0.5), floor(d * math.sin(a) + 0.5)
		local ok = u * u + v * v <= (F - 1) * (F - 1) and (not ok_at or ok_at(u, v))
		for _, q in ipairs(pl.vents) do
			if ok and (q.u - u) * (q.u - u) + (q.v - v) * (q.v - v) < N.NEST.apart2 then ok = false end
		end
		if ok then pl.vents[#pl.vents + 1] = {u = u, v = v} end
	end
end
FORMS.pit = function(F, r, hold)
	if F < 5 or hold then return nil end
	local pl = plan_new()
	-- a pit a level down in the middle, the vents on a ring round it
	local rr = max(4.5, F - 1)
	disc(pl, 0, 0, 1, -1)
	-- (the ring a node wide to either side: the sacs' rim on it, Round 91 NEST)
	ring(pl, 0, 0, rr, 1, 0)
	local n = min(N.NEST.vents, max(5, floor(2 * math.pi * rr / 3)))
	for k = 0, n - 1 do
		local a = (k + 0.25) * 2 * math.pi / n
		pl.vents[#pl.vents + 1] = {u = floor(rr * math.cos(a) + 0.5), v = floor(rr * math.sin(a) + 0.5)}
	end
	nest_rim(pl, F)
	return pl
end
FORMS.wall = function(F, r, hold)
	if F < 5 or hold then return nil end
	local pl = plan_new()
	disc(pl, 0, 0, F + 0.5, 0)
	-- the vents in two rows along one wall (its +v half), the sacs round the rim
	for _, rr in ipairs({F - 1, F - 3}) do
		local n = max(1, floor(math.pi * rr / 2.5))
		for k = 0, n do
			local a = k * math.pi / n
			local u, v = floor(rr * math.cos(a) + 0.5), floor(rr * math.sin(a) + 0.5)
			local ok = v >= 0
			for _, q in ipairs(pl.vents) do
				if ok and (q.u - u) * (q.u - u) + (q.v - v) * (q.v - v) < N.NEST.apart2 then ok = false end
			end
			if ok and #pl.vents < N.NEST.vents then pl.vents[#pl.vents + 1] = {u = u, v = v} end
		end
	end
	nest_rim(pl, F)
	return pl
end
FORMS.field = function(F, r, hold)
	if F < 5 then return nil end
	if hold and F < 7 then return nil end
	local pl = plan_new()
	disc(pl, 0, 0, F + 0.5, 0)
	nest_scatter(pl, F, r, hold and 6 or (F < 6 and 1 or 2), N.NEST.vents, hold and function(u, v) return max(abs(u), abs(v)) > 4 end)
	nest_rim(pl, F)
	if hold then pl.room = {u = 0, v = 0} end
	return pl
end
-- Ember Waystone: a ring of six standing stones round a low dais, the waystone's spot in
-- its middle (the stone is the game logic's, as ENTRY's in the hall)
FORMS.stone_ring = function(F, r)
	if F < 5 then return nil end
	local pl = plan_new()
	-- the low dais (a level up, its four sides on it) where the cavern has room for three
	-- nodes between it and the stones' ring, else level ground
	local rr = F >= 6 and 5 or 4
	if F >= 6 then
		disc(pl, 0, 0, 1, 1)
		ring(pl, 0, 0, rr, 1, 0)
	else
		disc(pl, 0, 0, F + 0.5, 0)
	end
	disc(pl, -F + 1, 0, 1, 0)
	for k = 0, 5 do
		local a = (k + 0.5) * math.pi / 3
		local u, v = floor(rr * math.cos(a) + 0.5), floor(rr * math.sin(a) + 0.5)
		cell(pl, u, v, 0, "standing_stone", face_in(u, v), true)
		cell(pl, u, v, 1, "standing_stone", face_in(u, v), true)
	end
	pl.spots.stone = {u = 0, v = 0, front = {u = -1, v = 0}}
	return pl
end
N.PLACE_FORMS = FORMS

-- The room a place keeps clear for a way of site s: per way a capsule along it from rmin - 3
-- (its mouth band's start) out past the wall, its core lanes and half a node beside them (a
-- ramp: toward its entrance).
local function mouth_keep(p, g, s)
	local out = {}
	for _, eid in ipairs(s.edges) do
		local e = g.edges[eid]
		local o = g.sites[e.a == s.id and e.b or e.a]
		local dx, dz, ox, oz = 0, 0, 0, 0
		if e.t == "ramp" then
			local ex, ez = N.ramp_entrance(p, e, s, g.sites)
			dx, dz = ex - s.x, ez - s.z
		elseif e.axis == "x" then
			dx, oz = o.x > s.x and 1 or -1, 0.5
		else
			dz, ox = o.z > s.z and 1 or -1, 0.5
		end
		local d = sqrt(dx * dx + dz * dz)
		if d > 0 then
			dx, dz = dx / d, dz / d
			out[#out + 1] = {x1 = s.x + ox + dx * (s.rmin - 3), z1 = s.z + oz + dz * (s.rmin - 3),
				x2 = s.x + ox + dx * (s.reach + 3), z2 = s.z + oz + dz * (s.reach + 3), w = 2.5, dx = dx, dz = dz}
		end
	end
	return out
end
-- Whether the hard zones of s leave every column of its cavern a level (the relief's hard
-- pass, raster.lua level_grid: within every zone's bound, one level per 1.5 nodes off it):
-- then every zone keeps its own level after the one-level-a-node pass.
local function hard_ok(s, extra)
	local R0 = s.reach
	for qz = floor(s.z - R0), math.ceil(s.z + R0) do
		for qx = floor(s.x - R0), math.ceil(s.x + R0) do
			local lo, hi = -math.huge, math.huge
			for _, list in ipairs({s.hard, extra}) do
				for _, k in ipairs(list) do
					local d = zone_dist(k, qx, qz)
					local cap = d > 0 and floor(d / 1.5) or 0
					if k.v - cap > lo then lo = k.v - cap end
					if not k.min and k.v + cap < hi then hi = k.v + cap end
				end
			end
			if lo > hi then return false end
		end
	end
	return true
end
-- A plan in site s along (ax, az): its zones joined to the cavern's hard zones, its cells,
-- spots and creatures in world nodes, checked as far as the layout knows them (inside the
-- cavern's narrowest radius, off its ways' mouths, every level known and every zone
-- consistent, the creatures out of the calm zones' reach, the geysers' clouds apart and
-- off the refuges, the mini-boss's room clear); the rasterized proofs do the rest
-- (proofs.lua places). Returns the place (its record and what build_shapes writes), or nil.
-- (why a plan did not fit, by the line that refused it, while N.place_why is a table: the
-- seed check counts them)
local function no(tag, kind, form)
	if N.place_why then
		local k = tag .. ":" .. tostring(kind) .. ":" .. tostring(form)
		N.place_why[k] = (N.place_why[k] or 0) + 1
	end
	return nil
end
-- Whether a cell is one a player may have to cross (a walker has no way round it): its eight
-- neighbours in turn round it (RING8), `w[i]` whether the i-th is a walking cell on its
-- level; the cell is never needed when every walking neighbour of its four sides lies on one
-- unbroken run of walking neighbours round it (a dead end of one side is never needed
-- either). tools/r90_gen/glow_check.lua proves the same on the rasterizer's nodes.
N.RING8 = {{1, 0}, {1, 1}, {0, 1}, {-1, 1}, {-1, 0}, {-1, -1}, {0, -1}, {1, -1}}
function N.way_round(w)
	local start
	for i = 1, 8 do if not w[i] then start = i end end
	if not start then return true end
	local arc, run = {}, 0
	for k = 1, 8 do
		local i = (start + k - 1) % 8 + 1
		if w[i] then
			if k == 1 or not w[(i + 6) % 8 + 1] then run = run + 1 end
			arc[i] = run
		end
	end
	local seen
	for _, i in ipairs({1, 3, 5, 7}) do
		if w[i] then
			if seen and seen ~= arc[i] then return false end
			seen = arc[i]
		end
	end
	return true
end
-- (a place's glowing floor: the offsets from a key spot it tries, two or three nodes off,
-- the nearest first)
local PLACE_GLOW_AT = {}
for du = -3, 3 do
	for dv = -3, 3 do
		if max(abs(du), abs(dv)) >= 2 then PLACE_GLOW_AT[#PLACE_GLOW_AT + 1] = {du, dv} end
	end
end
table.sort(PLACE_GLOW_AT, function(a, b)
	local da, db = a[1] * a[1] + a[2] * a[2], b[1] * b[1] + b[2] * b[2]
	if da ~= db then return da < db end
	if a[1] ~= b[1] then return a[1] > b[1] end
	return a[2] > b[2]
end)
local function realize(p, r, g, s, kind, form, pl, ax, az, hold, calm, keep)
	local q = {x = s.x, z = s.z, ax = ax, az = az}
	local lim = s.rmin - 2
	local zones = {}
	for _, k in ipairs(pl.zones) do
		if k.r then
			local x, z = place_xz(q, k.u, k.v)
			zones[#zones + 1] = {x = x, z = z, r = k.r, v = k.l, place = true}
		else
			local x1, z1 = place_xz(q, k.u1, k.v1)
			local x2, z2 = place_xz(q, k.u2, k.v2)
			zones[#zones + 1] = {x1 = x1, z1 = z1, x2 = x2, z2 = z2, w = k.w, v = k.l, place = true}
		end
	end
	local room
	if hold then
		local n = N.BOSS_ROOM[N.PLACE[kind].boss][1]
		local lo = -floor(n / 2)
		room = {u1 = pl.room.u + lo, u2 = pl.room.u + lo + n - 1, v1 = pl.room.v + lo, v2 = pl.room.v + lo + n - 1}
	end
	local function in_room(u, v)
		return room and u >= room.u1 and u <= room.u2 and v >= room.v1 and v <= room.v2
	end
	local function kept(x, z)
		for _, k in ipairs(keep) do
			if zone_dist(k, x, z) <= 0 then return true end
		end
		return false
	end
	-- a cell's world position and level; nil where it may not stand (`edge`: up to the
	-- outline's narrowest radius less one, a fill's cells)
	-- (`open`: a flat cell a way may cross, a vent stone or a sac's spot, kept or not)
	local function at(u, v, edge, open)
		local l = level_of(pl, u, v)
		if not l then return nil end
		local x, z = place_xz(q, u, v)
		local dx, dz = x - s.x, z - s.z
		local m = edge and s.rmin - 1 or lim
		if dx * dx + dz * dz > m * m or (not open and kept(x, z)) then return nil end
		return x, s.y + l, z
	end
	local function face_of(f)
		if not f then return nil end
		local fx, fz = place_dir(q, f[1], f[2])
		return {x = fx, z = fz}
	end
	-- (the plan's cells in the mini-boss's room leave, but not essential ones)
	local cells = {}
	for _, c in ipairs(pl.cells) do
		if in_room(c.u, c.v) and (c.opt or c.kind == "plinth") then
			-- left out
		else
			local x, y, z = at(c.u, c.v)
			if not x then
				if not c.opt and c.kind ~= "plinth" then return no(1389, kind, form) end
			else
				local f = face_of(c.face)
				local key = f and (f.x .. "," .. f.z)
				local p2 = 0
				if key then p2 = (N.MESH_KINDS[c.kind] and MESH_P2[key] or FRONT_P2[key]) or 0 end
				cells[#cells + 1] = {x = x, y = y + c.dy, z = z, kind = c.kind, p2 = p2, u = c.u, v = c.v, dy = c.dy}
			end
		end
	end
	local function has_cell(u, v, kind)
		for _, c in ipairs(cells) do
			if c.u == u and c.v == v and (not kind or c.kind == kind) then return c end
		end
	end
	-- the pool: water in the floor's row, each cell's four sides water or level floor of its
	-- own zone (no water flows: proofs.lua places)
	local pool = {}
	for _, c in ipairs(pl.pool) do pool[c.u .. "," .. c.v] = true end
	for _, c in ipairs(pl.pool) do
		local x, y, z = at(c.u, c.v)
		local l = level_of(pl, c.u, c.v)
		local ok = x ~= nil and not in_room(c.u, c.v)
		for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
			local nu, nv = c.u + d[1], c.v + d[2]
			if ok and not pool[nu .. "," .. nv] and (level_of(pl, nu, nv) ~= l or not at(nu, nv, true)) then
				ok = false
			end
		end
		if ok then
			cells[#cells + 1] = {x = x, y = y - 1, z = z, kind = "water", p2 = 0, u = c.u, v = c.v, dy = -1}
		else
			pool[c.u .. "," .. c.v] = nil
		end
	end
	if #pl.pool > 0 and next(pool) == nil then return no(1424, kind, form) end
	-- (`walking`: whether a walker passes the cell, by the pieces' walk classes, raster.lua
	-- R.PLACE_KINDS "air": the glow's step-round test, as tools/r90_gen/glow_check.lua reads the
	-- nodes; without it nothing but a bedroll, a banner or a coin heap may stand on a cell one
	-- uses: a spot, a glowing floor node, Round 91 WIRE)
	local WALK_THROUGH = {bedroll = true, banner = true, coin_heap = true, fire_ring = true, fallen_fly = true,
		spilled_pot = true}
	local function blocked(u, v, walking)
		if pool[u .. "," .. v] then return true end
		for _, c in ipairs(cells) do
			if c.u == u and c.v == v and c.dy >= 0 and c.kind ~= "bedroll" and c.kind ~= "banner" and
					c.kind ~= "coin_heap" and not (walking and WALK_THROUGH[c.kind]) then
				return true
			end
		end
		for _, pp in ipairs(pl.pillars) do
			if pp.u == u and pp.v == v and not in_room(u, v) then return true end
		end
		return false
	end
	-- a walking cell of the plan: its level known, nothing on it
	local function walk(u, v, open)
		local x, y, z = at(u, v, false, open)
		if not x or blocked(u, v) then return nil end
		return {x = x, y = y, z = z}
	end
	local pillars = {}
	for _, pp in ipairs(pl.pillars) do
		local x, _, z = at(pp.u, pp.v)
		if x and not in_room(pp.u, pp.v) then pillars[#pillars + 1] = {x = x, z = z} end
	end
	local rec = {kind = kind, form = form, id = "poi_" .. s.id, site = s.id, floor = s.k,
		axis = {x = ax, z = az}, size = {along = lim, across = lim}, seed = s.seed,
		spots = {}, creatures = {packs = {}, lurks = {}, families = {}}}
	-- the interactables: the node and its front cell (a walking cell)
	local names = {}
	for name in pairs(pl.spots) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do
		local sp = pl.spots[name]
		local x, y, z = at(sp.u, sp.v)
		local fr = walk(sp.front.u, sp.front.v)
		if not x or not fr then return no(1458, kind, form) end
		rec.spots[name] = {x = x, y = y, z = z, front = fr,
			facing = face_of({sp.front.u - sp.u, sp.front.v - sp.v})}
		rec.pos = rec.pos or {x = fr.x, y = fr.y, z = fr.z}
	end
	-- the creatures: each spot a walking cell out of every calm zone's reach
	local fams = rec.creatures.families
	local function calm_far(c, reach) return N.calm_far(calm, c.x, c.y, c.z) >= reach end
	for _, f in ipairs(pl.families) do
		if not in_room(f.u, f.v) then
			local c = walk(f.u, f.v)
			if not c or not calm_far(c, p.notice + 1) then return no(1469, kind, form) end
			fams[#fams + 1] = {family = f.family, pos = c, facing = face_of(f.face)}
		end
	end
	for _, pk in ipairs(pl.packs) do
		local c = walk(pk.u, pk.v)
		if not c or not calm_far(c, p.notice + 1) then return no(1475, kind, form) end
		rec.creatures.packs[#rec.creatures.packs + 1] = {pos = c, notice = p.notice,
			size = N.PACK_SIZES[r.int(1, #N.PACK_SIZES)]}
	end
	-- the statues: plinths that stand, then the living among them (2 to 4, spread)
	local st = {}
	for _, sv in ipairs(pl.statues) do
		local c = has_cell(sv.u, sv.v, "plinth")
		if c then st[#st + 1] = {sv = sv, c = c} end
	end
	if kind == "cathedral" then
		if #st < 6 then return no(1486, kind, form) end
		local live = {}
		for _, k in ipairs(pick_spread(st, min(4, max(2, floor(#st / 4))), r)) do live[k] = true end
		rec.spots.statues, rec.spots.living, rec.spots.order = {}, {}, {}
		for i, e in ipairs(st) do
			local x, y, z = e.c.x, e.c.y + 1, e.c.z
			local f = face_of(e.sv.face)
			rec.spots.statues[i] = {x = x, y = y, z = z, facing = f}
			if live[e] then
				local cc = {x = x, y = y, z = z}
				if not calm_far(cc, p.notice + 1) then return no(1496, kind, form) end
				rec.spots.living[#rec.spots.living + 1] = i
				fams[#fams + 1] = {family = "latchstone", pos = cc, facing = f}
			else
				local broken = r.chance(0.25)
				cells[#cells + 1] = {x = x, y = y, z = z, kind = broken and "statue_broken" or "statue",
					p2 = MESH_P2[f.x .. "," .. f.z] or 0, u = e.sv.u, v = e.sv.v, dy = 1}
			end
		end
		-- the order along the axis (for "passed"), the nearest the main mouth first
		local order = {}
		for i in ipairs(st) do order[i] = i end
		table.sort(order, function(a, b)
			if st[a].sv.u ~= st[b].sv.u then return st[a].sv.u < st[b].sv.u end
			return a < b
		end)
		rec.spots.order = order
	end
	-- the vents: a geyser's a vent stone in the floor's row and a cloud one row over it. A nest's
	-- vent is where a worm lies buried or a ripe sac's worm rises, on the cavern's ordinary floor:
	-- no node of its own (the user's re-test of 2026-12-02, Round 91 VENT: "normal blocks that do
	-- not stand out"; its spot is a walking cell as before, so the walk data and the proofs read
	-- the same floor). A sac stands on that floor too, never on a vent (the user's word of
	-- 2026-12-01, Round 91 WIRE: a vent on a sac's cell is left out). A nest's sacs (Round 91
	-- NEST): of its rim's cells those that
	-- may hold one (a walking cell of the place, not a vent's, out of every way's mouth and the
	-- mini-boss's room), N.NEST.sacs of them spread round the rim
	local sacs = {}
	if kind == "nest" then
		local vent_at, free = {}, {}
		for _, vt in ipairs(pl.vents) do vent_at[vt.u .. "," .. vt.v] = true end
		for _, sc in ipairs(pl.sacs) do
			local c = not vent_at[sc.u .. "," .. sc.v] and not in_room(sc.u, sc.v) and walk(sc.u, sc.v)
			if c then free[#free + 1] = {u = sc.u, v = sc.v, c = c} end
		end
		local n = N.NEST.sacs[lim >= N.NEST.large and 1 or 2]
		if #free < N.NEST.sacs_min then return no(1580, kind, form) end
		-- (spread: from a first one by the seed, each next the free cell farthest from those
		-- taken, the first such by angle)
		local taken = {}
		local first = free[r.int(1, #free)]
		sacs[1], taken[first] = first, true
		while #sacs < n and #sacs < #free do
			local best, best_d
			for _, q in ipairs(free) do
				if not taken[q] then
					local d
					for _, sc in ipairs(sacs) do
						local du, dv = q.u - sc.u, q.v - sc.v
						local e = du * du + dv * dv
						if not d or e < d then d = e end
					end
					if not best_d or d > best_d then best, best_d = q, d end
				end
			end
			sacs[#sacs + 1], taken[best] = best, true
		end
	end
	local sac_at = {}
	for _, sc in ipairs(sacs) do sac_at[sc.u .. "," .. sc.v] = true end
	local vents = {}
	for _, vt in ipairs(pl.vents) do
		local c = not sac_at[vt.u .. "," .. vt.v] and walk(vt.u, vt.v, kind == "nest")
		if c and not in_room(vt.u, vt.v) then
			vents[#vents + 1] = {x = c.x, y = c.y, z = c.z, phase = vt.phase, u = vt.u, v = vt.v}
			if kind == "geysers" then
				cells[#cells + 1] = {x = c.x, y = c.y - 1, z = c.z, kind = "vent", p2 = 0, u = vt.u, v = vt.v, dy = -1}
			end
		end
	end
	if kind == "geysers" then
		if #vents < N.GEYSER_VENTS then return no(1524, kind, form) end
		local reach = N.VENT_R + N.GAS_REACH
		for i, a in ipairs(vents) do
			for j = i + 1, #vents do
				local b = vents[j]
				local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
				local link = 2 * N.VENT_R + 1
				if dx * dx + dy * dy + dz * dz <= link * link then return no(1530, kind, form) end
			end
		end
		local function clear_of(c)
			for _, vt in ipairs(vents) do
				local dx, dy, dz = c.x - vt.x, c.y - vt.y, c.z - vt.z
				if dx * dx + dy * dy + dz * dz <= reach * reach then return false end
			end
			return true
		end
		for _, sp in pairs(rec.spots) do
			if not clear_of(sp.front) then return no(1541, kind, form) end
		end
		for _, pk in ipairs(rec.creatures.packs) do
			if not clear_of(pk.pos) then return no(1544, kind, form) end
		end
		-- the refuges: the place's walking cells clear of every cloud (spread, up to four)
		local refuges = {}
		for u = -lim, lim do
			for v = -lim, lim do
				local c = walk(u, v)
				if c and clear_of(c) then refuges[#refuges + 1] = c end
			end
		end
		if #refuges < 2 then return no(1554, kind, form) end
		rec.spots.refuges = pick_spread(refuges, min(4, #refuges), r)
		rec.period = r.int(N.VENT_PERIOD[1], N.VENT_PERIOD[2])
		rec.spots.vents = {}
		for _, vt in ipairs(vents) do
			rec.spots.vents[#rec.spots.vents + 1] = {x = vt.x, y = vt.y, z = vt.z, phase = vt.phase,
				radius = N.VENT_R}
		end
	elseif kind == "nest" then
		if #vents < N.NEST_VENTS then return no(1563, kind, form) end
		rec.spots.vents = {}
		for _, vt in ipairs(vents) do
			local c = {x = vt.x, y = vt.y, z = vt.z}
			if not calm_far(c, N.CALM.lurk) then return no(1567, kind, form) end
			rec.spots.vents[#rec.spots.vents + 1] = c
		end
		-- two or three worms rooted at vents at the start (the larger nests three), a pack in
		-- the largest
		local nw = lim >= 8 and 3 or 2
		for _, vt in ipairs(pick_spread(rec.spots.vents, min(nw, #rec.spots.vents), r)) do
			rec.creatures.lurks[#rec.creatures.lurks + 1] = {pos = {x = vt.x, y = vt.y, z = vt.z}}
		end
		rec.spots.sacs = {}
		for _, sc in ipairs(sacs) do rec.spots.sacs[#rec.spots.sacs + 1] = sc.c end
		-- (spread: no cell of the place within N.NEST.reach of every sac)
		local R2 = N.NEST.reach * N.NEST.reach
		for u = -lim, lim do
			for v = -lim, lim do
				local all = true
				for _, sc in ipairs(sacs) do
					local du, dv = sc.u - u, sc.v - v
					if du * du + dv * dv > R2 then
						all = false
						break
					end
				end
				if all then return no(1581, kind, form) end
			end
		end
		if lim >= 9 and not hold then
			local c = walk(-lim + 2, 0)
			if c and calm_far(c, p.notice + 1) then
				rec.creatures.packs[1] = {pos = c, notice = p.notice, size = N.PACK_SIZES[r.int(1, #N.PACK_SIZES)]}
			end
		end
	end
	-- the audit's spots (the counting house: walking cells behind the counter)
	if #pl.audit > 0 then
		rec.spots.audit = {}
		for _, a in ipairs(pl.audit) do
			local c = walk(a.u, a.v)
			if c then rec.spots.audit[#rec.spots.audit + 1] = c end
		end
		if #rec.spots.audit < 2 then return no(1596, kind, form) end
	end
	-- the waystone's guard: a Bankbreaker or a Wickling pack at the entrance's side
	if kind == "waystone" then
		local c = walk(-lim + 1, 0)
		if not c or not calm_far(c, p.notice + 1) then return no(1601, kind, form) end
		if r.chance(0.5) then
			fams[#fams + 1] = {family = "bankbreaker", pos = c, facing = face_of({1, 0})}
		else
			rec.creatures.packs[1] = {pos = c, notice = p.notice, size = N.PACK_SIZES[r.int(1, #N.PACK_SIZES)]}
		end
		-- the stone's four sides level walking cells (ENTRY's hall waystone's rule)
		for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
			if not walk(pl.spots.stone.u + d[1], pl.spots.stone.v + d[2]) then return no(1609, kind, form) end
		end
		-- the Ember Waystone itself, written by the generator like the altar's node (its kind
		-- `ember_stone`; a light source of the band's light; review part 2, item 6)
		local st = rec.spots.stone
		cells[#cells + 1] = {x = st.x, y = st.y, z = st.z, kind = "ember_stone", p2 = 0,
			u = pl.spots.stone.u, v = pl.spots.stone.v, dy = 0}
	end
	-- (a place without an interactable, the nest: its centre or its first sac's spot)
	if not rec.pos then
		local c = walk(0, 0, true) or (rec.spots.sacs and rec.spots.sacs[1])
		if not c then return no(0, kind, form) end
		rec.pos = {x = c.x, y = c.y, z = c.z}
	end
	if #fams + #rec.creatures.packs + #rec.creatures.lurks == 0 then return no(1612, kind, form) end
	-- the mini-boss's room: every cell of its square a walking cell of one level
	if hold then
		local l0
		for u = room.u1, room.u2 do
			for v = room.v1, room.v2 do
				local l = level_of(pl, u, v)
				if l0 == nil then l0 = l end
				local x, z = place_xz(q, u, v)
				local dx, dz = x - s.x, z - s.z
				if not l or l ~= l0 or blocked(u, v) or dx * dx + dz * dz > (s.rmin - 1) * (s.rmin - 1) then
					return no(1623, kind, form)
				end
			end
		end
		local x, y, z = at(pl.room.u, pl.room.v)
		if not x then return no(1628, kind, form) end
		local fam = N.PLACE[kind].boss
		rec.boss = fam
		local xa, za = place_xz(q, room.u1, room.v1)
		local xb, zb = place_xz(q, room.u2, room.v2)
		rec.spots.boss = {x = x, y = y, z = z, size = N.BOSS_ROOM[fam][1], rows = N.BOSS_ROOM[fam][2],
			facing = face_of({-1, 0}), x1 = min(xa, xb), x2 = max(xa, xb), z1 = min(za, zb), z2 = max(za, zb)}
	end
	-- the scene's glowing floor (the user's word of 2026-12-01, fix round 1): up to
	-- FLOOR_GLOW.place nodes, two beside each key spot (an interactable's front cell; the
	-- place's centre too in a cathedral, a camp and a nest; where those give fewer than two,
	-- the centre and four points round it, a held place's room among them), each the floor
	-- node of a cell of the place two or three nodes from it with nothing on it, a player
	-- always able to step round it (N.way_round over its neighbours on its level), never beside
	-- another, never on a cell one must stand on: an interactable's node or front cell, the
	-- counter's line (its gap), a refuge, an audit's, a creature's, a vent's or a sac's spot,
	-- a statue, the mini-boss's room (its square), a way's mouth (a keep capsule). A Bone
	-- Bridge has none (bridge: its deck). build_shapes drops those beside a stairwell.
	rec.spots.glow = {}
	do
		local reserved = {}
		local function res(c) if c then reserved[c.x .. "," .. c.z] = true end end
		for _, name in ipairs(names) do res(rec.spots[name]); res(rec.spots[name].front) end
		for _, list in ipairs({rec.spots.refuges or {}, rec.spots.audit or {}, rec.spots.vents or {},
				rec.spots.sacs or {}, rec.spots.statues or {}}) do
			for _, c in ipairs(list) do res(c) end
		end
		for _, f in ipairs(fams) do res(f.pos) end
		for _, list in ipairs({rec.creatures.packs, rec.creatures.lurks}) do
			for _, c in ipairs(list) do res(c.pos) end
		end
		local function on_line(u)
			for _, f in ipairs(pl.fills) do
				if abs(u - f.u) <= 1 then return true end
			end
			return false
		end
		local glows = rec.spots.glow
		local function glow_at(u, v)
			local x, y, z = at(u, v, true)
			if not x or blocked(u, v) or reserved[x .. "," .. z] or in_room(u, v) or on_line(u) then return false end
			local l = level_of(pl, u, v)
			local w = {}
			for i, e in ipairs(N.RING8) do
				local nu, nv = u + e[1], v + e[2]
				w[i] = level_of(pl, nu, nv) == l and at(nu, nv, true, true) ~= nil and not blocked(nu, nv, true)
			end
			if not N.way_round(w) then return false end
			for _, gq in ipairs(glows) do
				if abs(gq.x - x) <= 1 and abs(gq.z - z) <= 1 then return false end
			end
			glows[#glows + 1] = {x = x, y = y, z = z}
			cells[#cells + 1] = {x = x, y = y - 1, z = z, kind = "glow", p2 = 0, u = u, v = v, dy = -1}
			return true
		end
		local function beside(ku, kv)
			local n = 0
			for _, d in ipairs(PLACE_GLOW_AT) do
				if #glows < N.FLOOR_GLOW.place and n < 2 and glow_at(ku + d[1], kv + d[2]) then n = n + 1 end
			end
		end
		local keys = {}
		for _, name in ipairs(names) do
			local f = rec.spots[name].front
			keys[#keys + 1] = {floor((f.x - s.x) * ax + (f.z - s.z) * az + 0.5),
				floor((f.z - s.z) * ax - (f.x - s.x) * az + 0.5)}
		end
		if kind == "cathedral" or kind == "camp" or kind == "nest" or #keys == 0 then keys[#keys + 1] = {0, 0} end
		for _, k in ipairs(keys) do beside(k[1], k[2]) end
		if #glows < 2 then
			local m = max(3, lim - 3)
			for _, k in ipairs({{0, 0}, {m, 0}, {-m, 0}, {0, m}, {0, -m}}) do
				if #glows < 2 then beside(k[1], k[2]) end
			end
		end
	end
	-- the zones last (the costliest check): every column of the cavern keeps a level
	if not hard_ok(s, zones) then return no(1635, kind, form) end
	local fills = {}
	for _, f in ipairs(pl.fills) do
		local list = {}
		for v = -s.reach - 1, s.reach + 1 do
			if v < f.gap[1] or v > f.gap[2] then
				local x, z = place_xz(q, f.u, v)
				-- (a counter wall across a way's mouth would open it, or close the way: the
				-- form refuses this axis; review M1. Its cells run to the cavern's reach)
				local dx, dz = x - s.x, z - s.z
				if dx * dx + dz * dz <= s.reach * s.reach and kept(x, z) then return no(1700, kind, form) end
				list[#list + 1] = {x = x, z = z}
			end
		end
		-- and every way's mouth (its keep capsule from rmin - 3 out) wholly on the near side of
		-- the wall: none opens into the vault or runs along the wall
		for _, k in ipairs(keep) do
			local du = (k.x1 - s.x) * ax + (k.z1 - s.z) * az
			if du > f.u - k.w - 0.5 then return no(1701, kind, form) end
		end
		rec.spots.gap = {}
		for v = f.gap[1], f.gap[2] do
			local x, z = place_xz(q, f.u, v)
			rec.spots.gap[#rec.spots.gap + 1] = {x = x, y = s.y + (level_of(pl, f.u, v) or 0), z = z}
		end
		local fx, fz = place_dir(q, f.face[1], f.face[2])
		fills[#fills + 1] = {cells = list, kind = f.kind, p2 = FRONT_P2[fx .. "," .. fz] or 0}
	end
	-- (a wall to the outline: the place's box, its cells and its fills inside the reach as
	-- build_shapes grows it, keeps clear of every other cavern's circle by validate's own rule,
	-- or the form refuses this axis instead of the layout's attempt failing; SHAPE, since every
	-- layout tries a strongroom first)
	if fills[1] then
		local b = {x1 = math.huge, x2 = -math.huge, z1 = math.huge, z2 = -math.huge,
			y1 = s.y + N.REL_LO, y2 = s.y + N.REL_HI}
		local function grow(x, z)
			b.x1, b.x2, b.z1, b.z2 = min(b.x1, x), max(b.x2, x), min(b.z1, z), max(b.z2, z)
		end
		for _, c in ipairs(cells) do
			grow(c.x, c.z)
			b.y1, b.y2 = min(b.y1, c.y), max(b.y2, c.y)
		end
		for _, f in ipairs(fills) do
			for _, c in ipairs(f.cells) do
				local dx, dz = c.x - s.x, c.z - s.z
				if dx * dx + dz * dz <= s.reach * s.reach then grow(c.x, c.z) end
			end
		end
		-- (a cavern's rows as its dome's box has them: shape_box)
		for _, o in ipairs(g.sites) do
			if o ~= s and o.open and o.reach and o.top and o.chasm ~= s.id and s.chasm ~= o.id and
					o.y - 3 + N.REL_LO <= b.y2 + 1 and o.top >= b.y1 - 1 then
				local dx = max(b.x1 - o.x, 0, o.x - b.x2)
				local dz = max(b.z1 - o.z, 0, o.z - b.z2)
				if dx * dx + dz * dz < (o.reach + 2) * (o.reach + 2) then return no(1702, kind, form) end
			end
		end
	end
	return {rec = rec, zones = zones, cells = cells, pillars = pillars, fills = fills}
end
-- The Bone Bridge (the user's answer 1 of 2026-12-01: the simpler variant, on a chasm where
-- the generator reserves it): a gallery's bridges become a deck of bone, railed where it
-- borders the chasm (raster.lua writers.bone: no lethal fall from the place, proofs.lua
-- places "bridge"), a Bankbreaker on its islet (the gallery's platform), a Latchstone at
-- its edge toward one or two of its spans (the islet is level to radius ISLET + 2: a span
-- sags only past it, raster.lua writers.span). Its form is its gallery's: two spans in a
-- line (straight), at an angle (dogleg), three or four (star), one (spur). With the
-- Plumb Collector its islet grows to radius ISLET_HOLD for his room.
N.ISLET, N.ISLET_HOLD = 2, 6
local function bridge(p, r, g, s, hold, calm)
	local dirs = {}
	for _, eid in ipairs(s.edges) do
		local e = g.edges[eid]
		local o = g.sites[e.a == s.id and e.b or e.a]
		if e.axis == "x" then dirs[#dirs + 1] = {o.x > s.x and 1 or -1, 0}
		else dirs[#dirs + 1] = {0, o.z > s.z and 1 or -1} end
	end
	if #dirs == 0 then return nil end
	local form = "spur"
	if #dirs >= 3 then form = "star"
	elseif #dirs == 2 then form = (dirs[1][1] == -dirs[2][1] and dirs[1][2] == -dirs[2][2]) and "straight" or "dogleg" end
	local ch = g.sites[s.chasm]
	if hold and (not ch or ch.rmin < N.ISLET_HOLD + 3) then return nil end
	local d0 = dirs[1]
	local rec = {kind = "bone_bridge", form = form, id = "poi_" .. s.id, site = s.id, floor = s.k,
		axis = {x = d0[1], z = d0[2]}, size = {along = s.reach + 2, across = 2}, seed = g.sites[s.chasm].seed,
		pos = {x = s.x, y = s.y, z = s.z}, spots = {}, creatures = {packs = {}, lurks = {}, families = {}}}
	local fams = rec.creatures.families
	local c = {x = s.x, y = s.y, z = s.z}
	if N.calm_far(calm, c.x, c.y, c.z) < p.notice + 1 then return nil end
	rec.spots.islet = {x = s.x, y = s.y, z = s.z, r = hold and N.ISLET_HOLD or N.ISLET}
	rec.spots.deck = {}
	for _, d in ipairs(dirs) do
		rec.spots.deck[#rec.spots.deck + 1] = {from = {x = s.x, y = s.y, z = s.z},
			to = {x = s.x + d[1] * (s.reach + 2), y = s.y, z = s.z + d[2] * (s.reach + 2)}}
	end
	if not hold then
		fams[#fams + 1] = {family = "bankbreaker", pos = c, facing = {x = d0[1], z = d0[2]}}
		for i = 1, min(2, #dirs) do
			local d = dirs[i]
			local q = {x = s.x + d[1] * N.ISLET, y = s.y, z = s.z + d[2] * N.ISLET}
			if N.calm_far(calm, q.x, q.y, q.z) < p.notice + 1 then return nil end
			fams[#fams + 1] = {family = "latchstone", pos = q, facing = {x = d[1], z = d[2]}}
		end
	else
		local fam = N.PLACE.bone_bridge.boss
		rec.boss = fam
		rec.spots.boss = {x = s.x, y = s.y, z = s.z, size = N.BOSS_ROOM[fam][1], rows = N.BOSS_ROOM[fam][2],
			facing = {x = d0[1], z = d0[2]}}
		-- (his room is the islet: the place's Latchstone keeps to its far span)
		local d = dirs[#dirs]
		local q = {x = s.x + d[1] * (N.ISLET_HOLD - 1), y = s.y, z = s.z + d[2] * (N.ISLET_HOLD - 1)}
		if N.calm_far(calm, q.x, q.y, q.z) < p.notice + 1 then return nil end
		fams[#fams + 1] = {family = "latchstone", pos = q, facing = {x = d[1], z = d[2]}}
	end
	return {rec = rec, zones = {}, cells = {}, pillars = {}, fills = {}, islet = rec.spots.islet.r, bone = true}
end

-- The places of a layout (plan_relief, after the hard zones and before the ways' mouths):
-- the kinds dealt to the floors, then per floor its caverns, the scarcest kind first. Each
-- place's zones join its cavern's hard zones and its tilt is taken away (a built room's
-- floor is level where it stands). A mini-boss family's place (cathedral, voices, bridge,
-- nest) is held once a layout where its floor has an ordinary mini-boss site, which it
-- replaces. g.places: the places in order; g.place_fallbacks: the slots another kind took.
local function plan_places(p, r, g)
	local S = g.sites
	local F = p.floors
	g.places, g.place_fallbacks = {}, {}
	if (p.pois or 0) <= 0 then return end
	local calm = calm_zones(g)
	-- graph distance from the altar's beach (an Ember Waystone keeps three caverns from it)
	local adist = {}
	if g.altar then
		adist[g.altar] = 0
		local queue, head = {g.altar}, 1
		while queue[head] do
			local id = queue[head]; head = head + 1
			for _, n in ipairs(neighbours(g, id)) do
				if not adist[n] then adist[n] = adist[id] + 1; queue[#queue + 1] = n end
			end
		end
	end
	-- 1. the kinds per floor: an Ember Waystone every two floors, the rest of `pois` a floor
	-- shared evenly among the other seven (the user's split: 4 each at 32)
	local function band_of(kind)
		local b = N.PLACE[kind].floors
		local hi = b[2] >= 98 and F - (99 - b[2]) or min(F, b[2])
		return max(1, b[1]), hi
	end
	local slots, count = {}, {}
	for k = 1, F do slots[k] = {} end
	for k = 2, F, 2 do
		if #slots[k] < p.pois then slots[k][#slots[k] + 1] = "waystone" end
	end
	local others = {}
	for _, kind in ipairs(N.PLACE_ORDER) do if kind ~= "waystone" then others[#others + 1] = kind end end
	local rest = p.pois * F
	for k = 1, F do rest = rest - #slots[k] end
	for i, kind in ipairs(others) do
		count[kind] = floor(rest / #others) + (i <= rest % #others and 1 or 0)
	end
	local list = {}
	for _, kind in ipairs(others) do
		for _ = 1, count[kind] do list[#list + 1] = {kind = kind} end
	end
	r.shuffle(list)
	for i, e in ipairs(list) do
		local lo, hi = band_of(e.kind)
		e.w, e.i = hi - lo, i
		-- (the counting house: one on the first two floors)
		if e.kind == "counting_house" and not list.house then list.house, e.w = true, -1 end
	end
	table.sort(list, function(a, b)
		if a.w ~= b.w then return a.w < b.w end
		return a.i < b.i
	end)
	for _, e in ipairs(list) do
		local lo, hi = band_of(e.kind)
		if e.w < 0 then lo, hi = 1, min(2, F) end
		local best, bs
		for k = lo, hi do
			if #slots[k] < p.pois then
				local has = false
				for _, kk in ipairs(slots[k]) do if kk == e.kind then has = true end end
				local score = (has and 0 or 100) + (p.pois - #slots[k]) * 10 + r.float()
				if not bs or score > bs then best, bs = k, score end
			end
		end
		if best then slots[best][#slots[best] + 1] = e.kind end
	end
	-- 2. the caverns, floor by floor
	local on = {}
	for k = 1, F do on[k] = {} end
	for id = 1, #S do
		local s = S[id]
		if s.open and s.k and on[s.k] then on[s.k][#on[s.k] + 1] = s end
	end
	local rank = {}
	for i, kind in ipairs(N.PLACE_ORDER) do rank[kind] = i end
	local turn, placed, used_form = {}, {}, {}
	local hold_drop
	local strongroom = false
	for _, kind in ipairs(N.PLACE_ORDER) do turn[kind], placed[kind] = 0, 0 end
	local want_hold = {}
	for kind, def in pairs(N.PLACE) do if def.boss then want_hold[kind] = true end end
	local function boss_count(k)
		local n = 0
		for _, id in ipairs(g.boss_sites) do if S[id].k == k then n = n + 1 end end
		return n
	end
	local function eligible(s, kind)
		local def = N.PLACE[kind]
		local typed = false
		for _, t in ipairs(def.types) do if s.type == t then typed = true end end
		if not typed or s.place or s.boss or s.channel or s.drop or s.drop_planned or s.altar or
				s.kind == "hall" or (g.dist[s.id] or 0) < 2 then
			return false
		end
		if kind ~= "bone_bridge" and not s.rel then return false end
		if kind == "bone_bridge" and not s.chasm then return false end
		if kind == "waystone" and s.k == F and (adist[s.id] or 99) < 3 then return false end
		for _, n in ipairs(neighbours(g, s.id)) do
			if S[n].place and S[n].place.rec.kind == kind then return false end
		end
		return true
	end
	-- the axes to try for s: the head away from the ways first
	local function axes(s)
		local dirs = {}
		for _, eid in ipairs(s.edges) do
			local e = g.edges[eid]
			local o = S[e.a == s.id and e.b or e.a]
			if e.t == "ramp" then
				local ex, ez = N.ramp_entrance(p, e, s, S)
				local d = sqrt((ex - s.x) * (ex - s.x) + (ez - s.z) * (ez - s.z))
				if d > 0 then dirs[#dirs + 1] = {(ex - s.x) / d, (ez - s.z) / d} end
			elseif e.axis == "x" then dirs[#dirs + 1] = {o.x > s.x and 1 or -1, 0}
			else dirs[#dirs + 1] = {0, o.z > s.z and 1 or -1} end
		end
		local out = {}
		for i, a in ipairs({{1, 0}, {0, 1}, {-1, 0}, {0, -1}}) do
			local score = 0
			for _, d in ipairs(dirs) do score = score - (a[1] * d[1] + a[2] * d[2]) end
			out[#out + 1] = {a = a, score = score, i = i}
		end
		table.sort(out, function(x, y)
			if x.score ~= y.score then return x.score > y.score end
			return x.i < y.i
		end)
		return out
	end
	-- (`only`: that form alone, the turn left as it is)
	local function try(s, kind, hold, only)
		if kind == "bone_bridge" then return bridge(p, r, g, s, hold, calm) end
		local def = N.PLACE[kind]
		local forms = only and {only} or def.forms
		local keep = mouth_keep(p, g, s)
		-- (the ways' mouths by site while N.place_keep is a table: tools/r91_nest checks the
		-- sacs against them)
		if N.place_keep then N.place_keep[s.id] = keep end
		for i = 0, #forms - 1 do
			local form = forms[(turn[kind] + i) % #forms + 1]
			if not used_form[s.k .. kind .. form] then
				-- (a Fallen Camp, Round 91 WIRE: every turn and its mirror, the one that keeps the
				-- most of its plan, the first of the axes' order on a tie: a way's mouth beside
				-- it takes its optional pieces, and a camp that lost one side read as scattered
				-- boxes; every other kind the first that fits)
				local best, best_n
				for _, ax in ipairs(axes(s)) do
					for _, flip in ipairs(kind == "camp" and {false, true} or {false}) do
						local pl = FORMS[form](s.rmin - 2, r, hold)
						if pl and flip then mirror(pl) end
						local got = pl and realize(p, r, g, s, kind, form, pl, ax.a[1], ax.a[2], hold, calm, keep)
						if got then
							local n = 0
							for _, c in ipairs(got.cells) do
								if c.kind ~= "glow" then n = n + 1 end
							end
							if not best_n or n > best_n then best, best_n = got, n end
							if kind ~= "camp" then break end
						end
					end
					if best and kind ~= "camp" then break end
				end
				if best then
					if not only then turn[kind] = turn[kind] + i + 1 end
					return best
				end
			end
		end
	end
	-- the index in g.boss_sites of the ordinary site a place held in s replaces (its floor's
	-- nearest), and whether every other one of the floor then keeps BOSS_APART from s (review
	-- L1)
	function hold_drop(s)
		local best, bd
		for i, id in ipairs(g.boss_sites) do
			local b = S[id]
			local dx, dz = b.x - s.x, b.z - s.z
			if b.k == s.k and (not bd or dx * dx + dz * dz < bd) then best, bd = i, dx * dx + dz * dz end
		end
		return best
	end
	local function hold_ok(s)
		local drop = hold_drop(s)
		if not drop then return false end
		for i, id in ipairs(g.boss_sites) do
			local b = S[id]
			local dx, dz = b.x - s.x, b.z - s.z
			if i ~= drop and b.k == s.k and dx * dx + dz * dz < N.BOSS_APART * N.BOSS_APART then return false end
		end
		return true
	end
	local function take(s, kind, got)
		s.place = got
		placed[kind] = placed[kind] + 1
		if got.rec.form == "strongroom" then strongroom = true end
		used_form[s.k .. kind .. got.rec.form] = true
		g.places[#g.places + 1] = got.rec
		if got.rec.boss then
			want_hold[kind] = nil
			-- it replaces the ordinary mini-boss site of its floor nearest it (hold_ok)
			local near_i = hold_drop(s)
			for i = #g.boss_sites, 1, -1 do
				local b = S[g.boss_sites[i]]
				if i == near_i then
					table.remove(g.boss_sites, i)
					b.boss, b.rel.flat = nil, nil
					for j = #b.hard, 1, -1 do
						if b.hard[j].boss_zone then table.remove(b.hard, j) end
					end
					break
				end
			end
		end
		if got.zones[1] then
			for _, z in ipairs(got.zones) do s.hard[#s.hard + 1] = z end
			s.rel.k0, s.rel.gx, s.rel.gz = 0, 0, 0
		end
	end
	local function place_one(k, kind)
		local cands = {}
		for _, s in ipairs(on[k]) do
			if eligible(s, kind) then cands[#cands + 1] = s end
		end
		r.shuffle(cands)
		-- (a Bone Bridge takes a gallery with the most ways: a dry way across, not a spur; the
		-- kinds whose idea needs room, the largest caverns first: review L3)
		local by_size = {voices = true, geysers = true, nest = true, waystone = true}
		if kind == "bone_bridge" or by_size[kind] then
			for i, c in ipairs(cands) do c.order_ = i end
			table.sort(cands, function(a, b)
				local ka = kind == "bone_bridge" and #a.edges or (a.rmin or 0)
				local kb = kind == "bone_bridge" and #b.edges or (b.rmin or 0)
				if ka ~= kb then return ka > kb end
				return a.order_ < b.order_
			end)
		end
		-- (one strongroom a layout where a counting house's cavern allows it, the user's finding
		-- 4 of 2026-12-01, the coordinator's default: until one stands, a counting house tries
		-- that form first in every cavern of its floor; its counter rule unchanged, the others
		-- keep the forms' turn, so more stay rare)
		if kind == "counting_house" and not strongroom then
			for _, s in ipairs(cands) do
				local got = try(s, kind, false, "strongroom")
				if got then
					take(s, kind, got)
					return true
				end
			end
		end
		local holds = want_hold[kind] and boss_count(k) > 0
		for _, hold in ipairs(holds and {true, false} or {false}) do
			for _, s in ipairs(cands) do
				local got = (not hold or hold_ok(s)) and try(s, kind, hold) or nil
				if got then
					take(s, kind, got)
					return true
				end
			end
		end
		return false
	end
	for k = 1, F do
		table.sort(slots[k], function(a, b) return rank[a] < rank[b] end)
		for _, kind in ipairs(slots[k]) do
			if not place_one(k, kind) then
				-- another kind takes the slot: the ones furthest below their count first
				local alt = {}
				for _, kk in ipairs(N.PLACE_ORDER) do
					local lo, hi = band_of(kk)
					if kk ~= kind and kk ~= "waystone" and k >= lo and k <= hi then
						alt[#alt + 1] = {kind = kk, d = (count[kk] or 0) - placed[kk], i = rank[kk]}
					end
				end
				table.sort(alt, function(a, b)
					if a.d ~= b.d then return a.d > b.d end
					return a.i < b.i
				end)
				local took
				for _, a in ipairs(alt) do
					if place_one(k, a.kind) then took = a.kind; break end
				end
				g.place_fallbacks[#g.place_fallbacks + 1] = {floor = k, wanted = kind, took = took or false}
			end
		end
	end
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
			if s.kind ~= "hall" and s.type ~= "lava_lake" and s.type ~= "poison_lake" and not s.altar then
				k0 = r.chance(0.5) and 0.06 or -0.06
			end
			-- (the altar's beach, the regroup place: half the tilt)
			if s.altar then gm = gm / 2 end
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
			if s.boss then h[#h + 1] = {x = s.x, z = s.z, r = N.PLATEAU, v = 0, boss_zone = true} end
			-- (the altar's beach at the path's level from its centre to the path, Round 91
			-- HALL: the regroup place and the way onto the path)
			if s.altar then
				local x1, z1 = N.hall_xz(g.arena, N.HALL.BEACH_U, 0)
				local x2, z2 = N.hall_xz(g.arena, N.HALL.PATH_FROM - 1, 0)
				h[#h + 1] = {x1 = x1, z1 = z1, x2 = x2, z2 = z2, w = 3.5, v = 0}
			end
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
	-- the places of interest (Round 91 PLACES): their zones join the hard ones, so the ways'
	-- mouths below take their levels from them
	plan_places(p, r, g)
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
	local domes, ways, ramps, feats, slabs, places = {}, {}, {}, {}, {}, {}
	-- 1. The caverns' air.
	for id = 1, #S do
		local s = S[id]
		if s.open and s.kind ~= "gallery" then
			domes[#domes + 1] = {t = "dome", owners = {id}, x = s.x, z = s.z, y = s.y,
				r = s.r, amp = s.amp, el = s.el, ec = s.ec, es = s.es, wall = s.wall, wall_lo = s.wall_lo,
				wall_span = s.wall_span,
				cap = s.cap,
				seed = s.seed, reach = s.reach, top = s.top, tall = s.kind == "chasm" or nil}
			-- (the altar's beach stops REACH + R from the plateau's centre, Round 91 HALL:
			-- no cell of it lies within the longest reach of the plateau)
			if s.altar then
				domes[#domes].clip = {x = g.arena.x, z = g.arena.z, r = N.HALL.REACH + N.HALL.R}
			end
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
			-- the altar's hall beyond its beach (N.HALL; raster.lua writers.arena): its corridor,
			-- path, pool, plateau, shelves and landing, one shape over its whole footprint
			if s.altar then
				local h = g.arena
				local x1, z1 = N.hall_xz(h, N.HALL.PATH_FROM - 1 - N.HALL.MOUTH.n, -N.HALL.POOL_HI - 1)
				local x2, z2 = N.hall_xz(h, N.HALL.POOL_HI + 1, N.HALL.POOL_HI + 1)
				local H = N.HALL
				-- its floor cells (N.hall_level) as u, v, level triples
				local cells = {}
				for u = H.PATH_FROM, H.POOL do
					for v = -H.POOL, H.POOL do
						local l = N.hall_level(u, v)
						if l then
							cells[#cells + 1] = u
							cells[#cells + 1] = v
							cells[#cells + 1] = l
						end
					end
				end
				-- (the altar's node in its cell, Round 91 PLACES, the review's L2: the generator
				-- writes it, grug_nether:tithe_altar where that node is registered, air else;
				-- its light a source of the band's light, raster.lua R.light)
				local nx, nz = N.hall_xz(h, H.ALTAR_U, 0)
				feats[#feats + 1] = {t = "arena", owners = own, x = h.x, y = s.y, z = h.z, ax = h.ax,
					az = h.az, seed = s.seed + 13, from = H.PATH_FROM, to = H.CORRIDOR_TO, half = H.HALF,
					pool = H.POOL, pool_top = H.POOL_TOP, pool_wall = H.POOL_WALL, crown = H.CROWN,
					middle = H.MIDDLE, corridor_top = H.CORRIDOR_TOP, cells = cells, rough = H.ROUGH,
					pool_hi = H.POOL_HI, half_hi = H.HALF_HI, column = {u = H.COLUMN_U, rows = H.COLUMN_ROWS},
					radius = H.R,
					mouth = H.MOUTH,
					altar = {u = H.ALTAR_U, v = 0},
					lights = {{x = nx, y = s.y, z = nz, kind = "altar"}},
					x1 = min(x1, x2), x2 = max(x1, x2), z1 = min(z1, z2), z2 = max(z1, z2),
					y1 = s.y - 7, y2 = s.y + H.ROUGH.cap_pool + 2}
			end
			-- (a Gargoyle Cathedral's statues are its own, Round 91 PLACES)
			if s.type == "statue_gallery" and not s.place then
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
			-- (a Bone Bridge's islet holding the Plumb Collector is larger, Round 91 PLACES)
			local pr = s.place and s.place.islet or N.ISLET
			slabs[#slabs + 1] = {t = "blob", owners = own, x = s.x, z = s.z, r = pr, y = s.y,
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
					c0 = c0, pr = pr, rmin = s.rmin}
			end
		end
	end
	-- 7. The places of interest (Round 91 PLACES): each place's nodes (`poi`: its decor,
	-- vent stones, pool, statues and plinths, a counter wall to the outline), its buttresses
	-- (brimstone floor to roof), and a Bone Bridge's deck and rails (`bone`, raster.lua
	-- writers.bone, from its gallery's spans and islet as written); written after every other
	-- shape but the glow
	for id = 1, #S do
		local s = S[id]
		local pc = s.open and s.place
		if pc and pc.bone then
			local reach = s.reach + 3
			-- (every node of it lies over its chasm's outline: the checks take it as the chasm's
			-- circle, validate)
			places[#places + 1] = {t = "bone", owners = {id, s.chasm}, gallery = id, chasm = s.chasm,
				x = s.x, z = s.z, y = s.y, r = S[s.chasm].reach, x1 = s.x - reach, x2 = s.x + reach,
				z1 = s.z - reach, z2 = s.z + reach, y1 = s.y - N.HEAD, y2 = s.y + 1}
		elseif pc then
			local flat, b = {}, {x1 = math.huge, x2 = -math.huge, y1 = math.huge, y2 = -math.huge,
				z1 = math.huge, z2 = -math.huge}
			local function grow_box(x, y1, y2, z)
				b.x1, b.x2, b.z1, b.z2 = min(b.x1, x), max(b.x2, x), min(b.z1, z), max(b.z2, z)
				b.y1, b.y2 = min(b.y1, y1), max(b.y2, y2)
			end
			-- (its glowing floor keeps off a stairwell's box, its connector's line and a bridge's
			-- box, a node round them: tools/r90_gen/glow_check.lua's rule)
			local function near_way(c)
				for _, list in ipairs({ramps, slabs}) do
					for _, sh in ipairs(list) do
						local bx = N.shape_box(sh)
						if c.x >= bx.x1 - 1 and c.x <= bx.x2 + 1 and c.z >= bx.z1 - 1 and c.z <= bx.z2 + 1 and
								c.y >= bx.y1 - 2 and c.y <= bx.y2 then
							if sh.t ~= "capsule" then return true end
							local vx, vz = sh.x2 - sh.x1, sh.z2 - sh.z1
							local len2 = vx * vx + vz * vz
							local u = len2 > 0 and max(0, min(1, ((c.x - sh.x1) * vx + (c.z - sh.z1) * vz) / len2)) or 0
							local ex, ez = c.x - (sh.x1 + u * vx), c.z - (sh.z1 + u * vz)
							if ex * ex + ez * ez <= (sh.hw + 1) * (sh.hw + 1) then return true end
						end
					end
				end
				return false
			end
			for i = #pc.cells, 1, -1 do
				local c = pc.cells[i]
				if c.kind == "glow" and near_way(c) then
					table.remove(pc.cells, i)
					local gl = pc.rec.spots.glow
					for j = #gl, 1, -1 do
						if gl[j].x == c.x and gl[j].z == c.z then table.remove(gl, j) end
					end
				end
			end
			local lights = {}
			for _, c in ipairs(pc.cells) do
				flat[#flat + 1] = c.x; flat[#flat + 1] = c.y; flat[#flat + 1] = c.z
				flat[#flat + 1] = c.kind; flat[#flat + 1] = c.p2
				grow_box(c.x, c.y, c.y, c.z)
				-- (a node of the place that gives light: the Ember Waystone; its glowing floor)
				if c.kind == "ember_stone" or c.kind == "glow" then
					lights[#lights + 1] = {x = c.x, y = c.y, z = c.z, kind = c.kind}
				end
			end
			local fills = {}
			for _, f in ipairs(pc.fills) do
				local list = {}
				for _, q in ipairs(f.cells) do
					-- (inside the cavern's reach, the outline's farthest column: the wall runs
					-- to the outline everywhere, nobody walks round its end; written on the
					-- dome's own columns alone, so the shape stays the cavern's own)
					local dx, dz = q.x - s.x, q.z - s.z
					if dx * dx + dz * dz <= s.reach * s.reach then
						list[#list + 1] = q.x; list[#list + 1] = q.z
						grow_box(q.x, s.y + N.REL_LO, s.y + N.REL_HI, q.z)
					end
				end
				fills[#fills + 1] = {cells = list, kind = f.kind, p2 = f.p2}
			end
			if b.x1 <= b.x2 then
				places[#places + 1] = {t = "poi", owners = {id}, site = id, cells = flat, fills = fills,
					lights = lights[1] and lights or nil,
					x1 = b.x1, x2 = b.x2, y1 = b.y1, y2 = b.y2, z1 = b.z1, z2 = b.z2}
			end
			for _, q in ipairs(pc.pillars) do
				places[#places + 1] = {t = "box", owners = {id}, kind = "brimstone", x1 = q.x, x2 = q.x,
					z1 = q.z, z2 = q.z, y1 = s.y - 3 + N.REL_LO, y2 = s.top}
			end
		end
	end
	for _, list in ipairs({domes, ways, ramps, feats, slabs, exits, places}) do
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
}
N.WORMS_ONLY = {worm_field = {"worms"}, plain = {"worms"}, chasm = {"worm"},
	statue_gallery = {"worms"}}
local function build_placements(p, r, g)
	local S = g.sites
	local calm = calm_zones(g)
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
			if lo > hi or N.calm_far(calm, sp.x, s.y, sp.z) < (sp.kind == "pack" and p.notice + 1 or N.CALM.lurk) then
				return nil
			end
		end
		return out
	end
	-- the arrangement of every cavern, in a shuffled order, each unlike its neighbours'
	-- where one of its type's fits (a pack's size counts); the altar's hall holds none (Round
	-- 91 HALL: it is Yokehorn's, the boss design section 2.4 item 6)
	local order = {}
	for id = 1, #S do
		local s = S[id]
		-- (nor does a place of interest's cavern: its own creatures replace it, Round 91 PLACES)
		if s.open and s.kind ~= "gallery" and s.kind ~= "hall" and not s.altar and not s.boss and
				not s.place then
			order[#order + 1] = id
		end
	end
	r.shuffle(order)
	local chosen = {}
	for _, id in ipairs(order) do
		local s = S[id]
		local opts = {}
		for _, name in ipairs(N.ARRANGEMENTS[s.type]) do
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
			-- (near the altar's path: away from its middle, Round 91 HALL)
			if not hole[id] and calm[2] and N.calm_dist(calm[2], s.x, s.y, s.z) <
					N.calm_dist(calm[1], s.x, s.y, s.z) then
				d = {x = (calm[2].x1 + calm[2].x2) / 2, z = (calm[2].z1 + calm[2].z2) / 2}
			end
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
						ok = lo <= hi and N.calm_far(calm, x, s.y, z) >= N.CALM.lurk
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
	-- the places of interest (Round 91 PLACES, plan_places): their records, each creature
	-- with its cavern's leash box and place (as the arrangements' above)
	for _, rec in ipairs(g.places or {}) do
		local s = S[rec.site]
		local box = s.kind == "gallery" and leash(S[s.chasm]) or leash(s)
		if s.kind == "gallery" then
			box.max.y = s.top + 2
		end
		local cr = rec.creatures
		for _, list in ipairs({cr.packs, cr.families}) do
			for _, c in ipairs(list) do
				c.leash, c.place = box, s.kind == "gallery" and {x = s.x, z = s.z, r = s.reach} or whole(s)
			end
		end
		for _, c in ipairs(cr.lurks) do
			c.place, c.leash = worm_place(s, c.pos.x, c.pos.z)
		end
		pl.pois[#pl.pois + 1] = rec
	end
	-- gas over the sulphur grottos, the worms at their spots (above)
	for id = 1, #S do
		local s = S[id]
		if s.open and s.place and s.place.rec.kind == "geysers" then
			-- (a Sulphur Geysers' clouds are its vents', each on the place's clock: `poi`,
			-- `phase`, `period`; grug_nether places.lua)
			local rec = s.place.rec
			for _, vt in ipairs(rec.spots.vents) do
				pl.gas[#pl.gas + 1] = {id = "gas_" .. (#pl.gas + 1), site = id,
					pos = {x = vt.x, y = vt.y + 1, z = vt.z}, radius = vt.radius, poi = rec.id,
					phase = vt.phase, period = rec.period}
			end
		elseif s.open and s.type == "sulphur_grotto" then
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
	if sh.t == "arena" then
		-- (the altar's hall: its corridor's box and its pool's square, Round 91 HALL; their
		-- outlines' largest since SHAPE)
		local H = N.HALL
		local out = {}
		for _, q in ipairs({{H.PATH_FROM - 1, H.CORRIDOR_TO + 1, H.HALF_HI + 1},
				{-H.POOL_HI - 1, H.POOL_HI + 1, H.POOL_HI + 1}}) do
			local x1, z1 = N.hall_xz(sh, q[1], -q[3])
			local x2, z2 = N.hall_xz(sh, q[2], q[3])
			out[#out + 1] = {x1 = min(x1, x2), x2 = max(x1, x2), z1 = min(z1, z2), z2 = max(z1, z2), y1 = b.y1,
				y2 = b.y2}
		end
		return out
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
	-- the hall stays calm (N.calm_zone), and so does the altar's path (N.arena_zone, Round 91
	-- HALL): a cavern near either must have room for a worm out of every creature's reach
	-- of it, rmin - 3 out on its far side (build_placements' "far"); a statue gallery keeps
	-- its statues, beside which the Latchstones perch (nether_places.lua), out of a worm's
	-- reach of the path
	local calm = {}
	local function calm_ok(c)
		for _, q in ipairs(calm) do
			local zone = q.zone
			local dx, dz = c.x - q.x, c.z - q.z
			local d = sqrt(dx * dx + dz * dz)
			if d < 1 then return false end
			local f = max(0, c.rmin - 3) / d
			if N.calm_dist(zone, c.x + dx * f, c.y, c.z + dz * f) < N.CALM.lurk + 1 then return false end
			if q.statues and c.type == "statue_gallery" and
					N.calm_dist(zone, c.x, c.y, c.z) < N.CALM.lurk + N.STATUE_REACH then
				return false
			end
		end
		return true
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
	-- a lava lake at the end of a channel from one of `from`
	local function lake(k, from)
		for i = #from, 1, -1 do
			local X = from[i]
			if X.kind ~= "hall" then
				for _, pt in ipairs(shuffled(PORTS)) do
					if not X.ports[pt[4]] then
						local c = new(k, "lava_lake")
						c.channel = true
						form(p, r, c, "lava_lake")
						if try_place(X, pt, c, gap_from(X), 0, true) then return c end
					end
				end
			end
		end
	end
	-- The altar's long hall (N.HALL, Round 91 HALL) at the end of a channel from one of
	-- `from` (the last floor's lava course): its beach at a free port of one of them, at the
	-- least distance a channel allows, the hall running on along that port. Stored as the
	-- beach's circle and the hall's reach: over the floor's rows a circle of REACH + R round
	-- the plateau's centre (less the store's margin: a cavern's cells and a way's lanes stay
	-- REACH + R from it), over the floor above's rows (its walking cells lie 25 rows or more
	-- over the plateau's) one of ABOVE_R, so nothing else comes within REACH of a plateau cell
	-- (proofs.lua arena "reach"); it holds the corridor and the pool. The beach's port toward
	-- the corridor is closed: its two side ports stay open for one or two more ways, so every
	-- way into the hall arrives at the beach.
	local function altar_hall(k, from)
		local H = N.HALL
		for i = #from, 1, -1 do
			local X = from[i]
			if X.kind ~= "hall" then
				for _, pt in ipairs(shuffled(PORTS)) do
					if not X.ports[pt[4]] then
						local c = new(k, "altar")
						c.channel, c.altar = true, true
						form(p, r, c, "altar")
						-- (stretched across the axis: raster.lua dome_column, cos and sin of twice
						-- the stretch's angle)
						c.ec, c.es = pt[3] == "x" and -1 or 1, 0
						spot(X, pt, c, max(gap_from(X), N.CHANNEL_GAP), 0)
						local h = {ax = pt[1], az = pt[2], y = c.y}
						h.x, h.z = c.x - H.BEACH_U * h.ax, c.z - H.BEACH_U * h.az
						local own = own_of(c)
						local function disc(rr, y1, y2)
							return {c = {x = h.x, z = h.z, r = rr}, x1 = h.x - rr, x2 = h.x + rr, z1 = h.z - rr,
								z2 = h.z + rr, y1 = y1, y2 = y2, own = own}
						end
						local list = {way_room(X, c, pt[3], true), cyl(c, own),
							disc(H.REACH + H.R - 2, c.y - 40, c.y + H.ABOVE_ROW - 1),
							disc(H.ABOVE_R, c.y + H.ABOVE_ROW, c.y + p.floor_gap + H.ABOVE_ROW)}
						-- (the corridor's end at the beach lies past that circle: its box too)
						local ar = {t = "arena", x = h.x, z = h.z, ax = h.ax, az = h.az, x1 = 0, x2 = 0, z1 = 0,
							z2 = 0, y1 = c.y - 8, y2 = c.y + H.ROUGH.cap_pool + 2}
						list[#list + 1] = cube(collision_boxes(ar)[1], own)
						if not st.hit(list) then
							st.add(list)
							commit(c)
							link("floor", X, c, pt, true)
							c.ports[pt[4]] = true
							return c, h
						end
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
			calm[1] = {zone = N.calm_zone(hall), x = p.origin_x, z = p.origin_z}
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
			local c, h = altar_hall(k, chain)
			if not c then return nil, "no room for the altar's hall" end
			g.altar, g.arena = c.id, h
			table.insert(g.lakes, 1, c.id)
			-- (the path stays calm: build_placements, calm_ok)
			local zone = N.arena_zone(h)
			calm[#calm + 1] = {zone = zone, x = (zone.x1 + zone.x2) / 2, z = (zone.z1 + zone.z2) / 2,
				statues = true}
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
		-- (Round 91 HALL: on the last floor the altar's beach's two side ports first, so one or
		-- two more ways than the lava's arrive at the hall, all at its beach; the growth alone
		-- seldom comes back to the lava course's end)
		if k == F and g.altar then
			local beach = g.sites[g.altar]
			for _, pt in ipairs(PORTS) do
				for _ = 1, 4 do
					if beach.ports[pt[4]] then break end
					local c = new(F, "cavern")
					form(p, r, c, theme({beach}))
					try_place(beach, pt, c, gap_from(beach), 0)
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
		elseif sh.t == "bone" then sh.circ = {x = sh.x, z = sh.z, r = sh.r}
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
-- in the hall, in a statue gallery or on the altar's beach.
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
	-- (no stalagmite in a place of interest's cavern either, Round 91 PLACES)
	for _, po in ipairs(pl.pois) do guarded[po.site] = true end
	for _, sh in ipairs(shapes) do
		if sh.t == "dome" then
			local id = sh.owners[1]
			local s = S[id]
			local rel = {keep = keep[id], lo = N.REL_LO, hi = N.REL_HI, x = s.x, z = s.z,
				a0 = s.rel.a0, k0 = s.rel.k0, gx = s.rel.gx, gz = s.rel.gz, flat = s.rel.flat,
				amp = N.NOISE_AMP, scale = N.NOISE_SCALE,
				seed = r.int(1, 999999)}
			sh.relief = rel
			sh.mites = not guarded[id] and s.kind ~= "hall" and s.type ~= "statue_gallery" and not s.altar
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
-- The glowing floor (the user's word of 2026-12-01, Round 91 PLACES' fix round 1: "a sensible
-- lighting of the scenes"; constants for him to tune). A dry cavern without a place tries
-- `tries` per node of its glow share (k * r) and keeps up to max(1, r / per_r) of them, each on
-- a level floor node whose eight neighbours are level walking ground of the cavern (a player
-- always steps round it; raster.lua dome_glow), `keep` nodes off its relief's zones (a way's
-- mouth band, a ramp's connector, a creature's spot, a lake's shore), never beside another; a
-- place takes up to `place` of its own beside its key spots (realize).
N.FLOOR_GLOW = {tries = 3, per_r = 5, keep = 2, place = 4}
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
				floor = (dry and not s.place and not s.altar) and floor(m * N.FLOOR_GLOW.tries + 0.5) or 0,
				floor_max = max(1, floor(s.r / N.FLOOR_GLOW.per_r)), floor_keep = N.FLOOR_GLOW.keep,
				mouths = mouths, side = N.GLOW_MOUTH_SIDE,
				per = k >= 2 and 2 or 1, sides = k < 1 and {1} or {1, -1}}
		elseif sh.t == "seg" then
			local ramp = g.edges[sh.edge].t == "ramp"
			spec = {every = max(2, floor((ramp and 8 or 16) / k + 0.5))}
		elseif sh.t == "arena" then
			-- (the altar's long hall: its walls and vault, never its floor, path, plateau or
			-- shelves; Round 91 PLACES, HALL's review M2: raster.lua arena_glow), and the
			-- plateau's own few floor nodes (N.HALL.FLOOR_GLOW, the user's word of 2026-12-01)
			spec = {wall = floor(15 * k + 0.5), ceil = floor(10 * k + 0.5), floor = N.HALL.FLOOR_GLOW}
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
				arrangement = s.arrangement or (s.place and "place") or nil,
				place = s.place and s.place.rec.id or nil}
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
		-- (Round 91 PLACES: the slots of `pois` another kind took, or none did: {floor, wanted,
		-- took or false})
		place_fallbacks = g.place_fallbacks,
		-- the altar's hall (Round 91 HALL): the encounter's data (N.arena_data), and its place
		-- (the plateau's centre and the axis) for the rasterizer and the proofs
		arena = N.arena_data(g.arena, g.sites[g.altar]),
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
		-- (and the altar's path's, Round 91 HALL: N.arena_zone)
		calm = {zone = N.calm_zone(hall), arena = N.arena_zone(g.arena), pack = p.notice + 1,
			lurk = N.CALM.lurk, boss = N.CALM.boss},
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
