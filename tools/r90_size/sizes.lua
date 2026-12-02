-- Round 90 lane SIZE: the level's sizes measured and proposed, as overrides of the
-- generator's parameters (mods/MAPGEN/grug_mapgen/nether/layout.lua N.DEFAULTS).
-- Part B moved the decided size ("large") into N.DEFAULTS; "today" is the size shipped
-- before it (grug_nether_layout_v4), spelled out. (Round 90 GEN2 removed `packs`, the
-- worm fields' share with a pack: every worm field holds one where it fits.)
local S = {}
S.today = {cells_x = 5, cells_z = 5, floors = 4, spacing = 96, floor_gap = 42, vary = 4,
	lakes = 3, ramp_rise = 12, ramp_in = 3.4, ramp_out = 7, ramp_mid = 5.2,
	ramp_corner = 28, altar = "largest",
	radius = {hall = 16, lava_lake = {17, 20}, altar = 22, poison_lake = {15, 17}, chasm = 12,
		statue_gallery = {12, 15}, other = {10, 12}}}
-- the generator's defaults as they ship (size B since part B)
S.shipped = {}
-- today's size with Round 91's altar on the deepest lake (the rule alone)
S.today_deep = {altar = "deepest"}
for k, v in pairs(S.today) do if S.today_deep[k] == nil then S.today_deep[k] = v end end
-- spiral ramps of two to three turns per floor (18 a turn, wider walkway and shaft)
local RAMP = {ramp_rise = 18, ramp_in = 5, ramp_out = 9, ramp_mid = 7, ramp_corner = 34}
local function with(t, u)
	local o = {}
	for k, v in pairs(t) do o[k] = v end
	for k, v in pairs(u) do o[k] = v end
	return o
end
S.wide = with(RAMP, {cells_x = 9, cells_z = 9, floors = 4, spacing = 112, altar = "deepest",
	lakes = 4,
	radius = {hall = 18, lava_lake = {19, 23}, altar = 26, poison_lake = {17, 20}, chasm = 12,
		statue_gallery = {14, 18}, other = {10, 12}}})
local BIG = {hall = 18, lava_lake = {19, 23}, altar = 26, poison_lake = {17, 20}, chasm = 12,
	statue_gallery = {14, 18}, other = {10, 12}}
S.t_f6 = {floors = 6, altar = "deepest"}
S.w7f6 = with(RAMP, {cells_x = 7, cells_z = 7, floors = 6, spacing = 112, altar = "deepest", radius = BIG})
S.w7f8 = with(RAMP, {cells_x = 7, cells_z = 7, floors = 8, spacing = 112, altar = "deepest", radius = BIG})
S.w9f6 = with(RAMP, {cells_x = 9, cells_z = 9, floors = 6, spacing = 112, altar = "deepest", radius = BIG})
S.w5f8 = with(RAMP, {cells_x = 5, cells_z = 5, floors = 8, spacing = 112, altar = "deepest", radius = BIG})
local DEEP = with(RAMP, {spacing = 112, altar = "deepest", channel_packs = true,
	lakes = 4, radius = BIG})
S.d7f8 = with(DEEP, {cells_x = 7, cells_z = 7, floors = 8})
S.d7f10 = with(DEEP, {cells_x = 7, cells_z = 7, floors = 10})
S.d9f10 = with(DEEP, {cells_x = 9, cells_z = 9, floors = 10})
S.d5f12 = with(DEEP, {cells_x = 5, cells_z = 5, floors = 12})
S.l13f8 = with(DEEP, {cells_x = 13, cells_z = 5, floors = 8})
S.d7f10t = with(DEEP, {cells_x = 7, cells_z = 7, floors = 10, loops = 0.15})
S.v7f6 = with(DEEP, {cells_x = 7, cells_z = 7, floors = 6, vary = 0})
S.v9f6 = with(DEEP, {cells_x = 9, cells_z = 9, floors = 6, vary = 0})
S.v5f8 = with(DEEP, {cells_x = 5, cells_z = 5, floors = 8, vary = 0})
-- the proposals
local PROP = {vary = 0, altar = "deepest", channel_packs = true, lakes = 4,
	ramp_rise = 18, ramp_in = 5, ramp_out = 9, ramp_mid = 7, radius = BIG}
S.gentle = with(PROP, {cells_x = 7, cells_z = 7, floors = 6, spacing = 112, floor_gap = 36,
	ramp_corner = 34})
S.large = with(PROP, {cells_x = 9, cells_z = 9, floors = 8, spacing = 128, floor_gap = 36,
	ramp_corner = 40})
S.large_caves = with(S.large, {notice = 20, radius = {hall = 18, lava_lake = {19, 23}, altar = 26,
	poison_lake = {17, 20}, chasm = 14, statue_gallery = {14, 18}, other = {12, 15}}})
S.deep = with(S.large, {floors = 12})
return S
