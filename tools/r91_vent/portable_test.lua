-- Round 91 lane VENT fixture (LuaJIT, plain 5.1): the Worm Nest's floor and the buried worm
-- (the user's re-test of 2026-12-02: "The worms (or rather the spikes on the head) stick out
-- of the ground in the buried state. Also there are still the yellow-green blocks in the floor
-- there, in which the worms sit. Those should be 'normal' blocks instead that do not stand out
-- in their surroundings."). Each case fails on the base (round91 e29c8b4f):
--   V  on ten layouts of the seed check (their first attempt), the nodes the generator writes
--      (raster.lua R.write, as the mapgen and the walk data read them): under every Worm Nest
--      vent the floor is a plain support of the cavern (no vent stone) with the walking cell
--      over it; no vent stone under any buried worm's spot (a nest's own, a field's outside
--      every place); a Sulphur Geysers' vents keep theirs (not the user's finding).
--   L  the rim at rest (nether_mobs.lua's overrides, nether_cast.lua W.sunk and W.lips) skinned
--      from the worm's own mesh as Irrlicht's B3D loader does it (tools/r28_a3/mesh_bounds.py):
--      nothing rises more than 0.05 nodes over the floor plane (the base's torn lips 0.20), and
--      the skinning itself reads the model as the Python reader does (the base's 0.202).
-- The rim's overrides themselves (at rest, rising, sinking back, the worm's own sink) are
-- tools/r90_mobs's Z case.
--   luajit tools/r91_vent/portable_test.lua <repo>
local repo = arg[1] or "."
local failures = 0
local function check(ok, message)
	print((ok and "PASS " or "FAIL ") .. message)
	if not ok then failures = failures + 1 end
	return ok
end

-- ---- V. the floor under the vents ------------------------------------------------------------
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local R = dofile(dir .. "/raster.lua")(Z)
local Wk = dofile(dir .. "/walk.lua")(R)
do
	local p = N.params({level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)})
	-- the kinds as R.write puts them (each kind its own name)
	local ids = setmetatable({}, {__index = function(_, k) return k end})
	local function column(c, x, y, z)
		local mn, mx = {x = x, y = y - 1, z = z}, {x = x, y = y, z = z}
		local data, p2 = {}, {}
		R.write(c, ids, mn, mx, data, p2, mn, mx)
		return data[1], data[2]
	end
	local nests, nvents, plain, geysers, gvents, gstone, worms, on_stone = 0, 0, 0, 0, 0, 0, 0, 0
	local kinds, first_bad = {}, nil
	for i = 1, 10 do
		local seed, rec = tostring(1000 + 7919 * math.ceil(i / 5)), (i - 1) % 5
		local L = N.build(p, N.seed_text(seed, rec, 1), function() return true end)
		local c = R.compile(L, N.shape_box)
		local function bad(why)
			first_bad = first_bad or ("%s/%d: %s"):format(seed, rec, why)
		end
		local spots = {}
		for _, po in ipairs(L.placements.pois) do
			if po.kind == "nest" then
				nests = nests + 1
				for _, v in ipairs(po.spots.vents or {}) do
					nvents = nvents + 1
					local under, at = column(c, v.x, v.y, v.z)
					kinds[under] = (kinds[under] or 0) + 1
					if under ~= "vent" and Wk.supports(Wk.IDS[under]) and at == "air" then
						plain = plain + 1
					else
						bad(("nest %s's vent at %d,%d,%d on %s under %s"):format(po.id, v.x, v.y, v.z, under, at))
					end
				end
				for _, lk in ipairs(po.creatures.lurks or {}) do spots[#spots + 1] = lk.pos end
			elseif po.kind == "geysers" then
				geysers = geysers + 1
				for _, v in ipairs(po.spots.vents or {}) do
					gvents = gvents + 1
					if column(c, v.x, v.y, v.z) == "vent" then gstone = gstone + 1 end
				end
			end
		end
		for _, lk in ipairs(L.placements.lurks or {}) do spots[#spots + 1] = lk.pos end
		for _, q in ipairs(spots) do
			worms = worms + 1
			if column(c, q.x, q.y, q.z) == "vent" then
				on_stone = on_stone + 1
				bad(("a buried worm on a vent stone at %d,%d,%d"):format(q.x, q.y, q.z))
			end
		end
	end
	local list = {}
	for k, n in pairs(kinds) do list[#list + 1] = k .. " " .. n end
	table.sort(list)
	check(nests >= 30 and nvents > 0 and plain == nvents,
		("V ten layouts' %d Worm Nests: all %d vents on the cavern's plain floor with the walking cell over " ..
		"it, %d (the floor under them: %s)%s"):format(nests, nvents, plain, table.concat(list, ", "),
		first_bad and ("; first: " .. first_bad) or ""))
	check(worms > 0 and on_stone == 0, ("V no buried worm on a vent stone: %d worms' spots (a nest's own and the " ..
		"fields'), %d on one"):format(worms, on_stone))
	check(geysers > 0 and gstone == gvents, ("V the Sulphur Geysers keep their vent stones: %d places, %d of %d " ..
		"vents"):format(geysers, gstone, gvents))
end

-- ---- L. the rim at rest ----------------------------------------------------------------------
-- A minimal B3D reader and skinner after tools/r28_a3/mesh_bounds.py (Irrlicht's loader:
-- global = parent * T * R * S, the quaternion by getMatrix_transposed, a joint's KEYS clamped at
-- the ends, a bone override added to the animated position and multiplied into its scale).
local function load_b3d(path)
	local fh = assert(io.open(path, "rb"), path)
	local data = fh:read("*a")
	fh:close()
	local function i32(at)
		local a, b, c, d = data:byte(at, at + 3)
		local v = a + b * 256 + c * 65536 + d * 16777216
		return v >= 2147483648 and v - 4294967296 or v
	end
	local function f32(at)
		local a, b, c, d = data:byte(at, at + 3)
		local sign = d >= 128 and -1 or 1
		local e = (d % 128) * 2 + math.floor(c / 128)
		local m = ((c % 128) * 256 + b) * 256 + a
		if e == 0 then return sign * math.ldexp(m, -149) end
		return sign * math.ldexp(1 + m / 8388608, e - 127)
	end
	local model = {joints = {}, verts = {}}
	local verts_start = 0
	local function quat(w, x, y, z)
		local n = math.sqrt(w * w + x * x + y * y + z * z)
		if n == 0 then n = 1 end
		w, x, y, z = w / n, x / n, y / n, z / n
		local d = {}
		for k = 0, 15 do d[k] = 0 end
		d[0] = 1 - 2 * y * y - 2 * z * z
		d[4] = 2 * x * y + 2 * z * w
		d[8] = 2 * x * z - 2 * y * w
		d[1] = 2 * x * y - 2 * z * w
		d[5] = 1 - 2 * x * x - 2 * z * z
		d[9] = 2 * z * y + 2 * x * w
		d[2] = 2 * x * z + 2 * y * w
		d[6] = 2 * z * y - 2 * x * w
		d[10] = 1 - 2 * x * x - 2 * y * y
		d[15] = 1
		return d
	end
	local function local_matrix(t, s, r)
		local m = quat(r[1], r[2], r[3], r[4])
		for col = 0, 2 do
			for k = 0, 2 do m[4 * col + k] = m[4 * col + k] * s[col + 1] end
		end
		m[12], m[13], m[14] = t[1], t[2], t[3]
		return m
	end
	local function mul(a, b)
		local out = {}
		for col = 0, 3 do
			for row = 0, 3 do
				local v = 0
				for k = 0, 3 do v = v + a[4 * k + row] * b[4 * col + k] end
				out[4 * col + row] = v
			end
		end
		return out
	end
	local function transform(m, v)
		return {v[1] * m[0] + v[2] * m[4] + v[3] * m[8] + m[12],
			v[1] * m[1] + v[2] * m[5] + v[3] * m[9] + m[13],
			v[1] * m[2] + v[2] * m[6] + v[3] * m[10] + m[14]}
	end
	local function inverse(m)
		local a = {}
		for r = 0, 2 do
			a[r] = {}
			for c = 0, 2 do a[r][c] = m[4 * c + r] end
		end
		local det = a[0][0] * (a[1][1] * a[2][2] - a[1][2] * a[2][1]) -
			a[0][1] * (a[1][0] * a[2][2] - a[1][2] * a[2][0]) + a[0][2] * (a[1][0] * a[2][1] - a[1][1] * a[2][0])
		local others = {[0] = {1, 2}, [1] = {0, 2}, [2] = {0, 1}}
		local inv = {}
		for r = 0, 2 do
			inv[r] = {}
			for c = 0, 2 do
				local r1, r2 = others[c][1], others[c][2]
				local c1, c2 = others[r][1], others[r][2]
				local minor = a[r1][c1] * a[r2][c2] - a[r1][c2] * a[r2][c1]
				inv[r][c] = ((r + c) % 2 == 0 and 1 or -1) * minor / det
			end
		end
		local out = {}
		for k = 0, 15 do out[k] = 0 end
		for r = 0, 2 do
			for c = 0, 2 do out[4 * c + r] = inv[r][c] end
		end
		for r = 0, 2 do
			out[12 + r] = -(inv[r][0] * m[12] + inv[r][1] * m[13] + inv[r][2] * m[14])
		end
		out[15] = 1
		return out
	end
	local IDENTITY = local_matrix({0, 0, 0}, {1, 1, 1}, {1, 0, 0, 0})
	local function parse(at, stop, parent, glob)
		while at + 8 <= stop do
			local tag, size = data:sub(at, at + 3), i32(at + 4)
			local body, finish = at + 8, at + 8 + size
			if tag == "BB3D" then
				parse(body + 4, finish, nil, IDENTITY)
			elseif tag == "NODE" then
				local zero = data:find("\0", body, true)
				local v = zero + 1
				local j = {name = data:sub(body, zero - 1), parent = parent,
					t = {f32(v), f32(v + 4), f32(v + 8)}, s = {f32(v + 12), f32(v + 16), f32(v + 20)},
					r = {f32(v + 24), f32(v + 28), f32(v + 32), f32(v + 36)}, keys = {}, weights = {}}
				model.joints[#model.joints + 1] = j
				parse(v + 40, finish, j, mul(glob, local_matrix(j.t, j.s, j.r)))
			elseif tag == "MESH" then
				verts_start = #model.verts
				parse(body + 4, finish, parent, glob)
			elseif tag == "VRTS" then
				local flags, sets, set_size = i32(body), i32(body + 4), i32(body + 8)
				local floats = 3 + ((flags % 2 == 1) and 3 or 0) + ((math.floor(flags / 2) % 2 == 1) and 4 or 0) +
					sets * set_size
				for k = body + 12, finish - floats * 4, floats * 4 do
					model.verts[#model.verts + 1] = transform(glob, {f32(k), f32(k + 4), f32(k + 8)})
				end
			elseif tag == "BONE" and parent then
				for k = body, finish - 8, 8 do
					local w = f32(k + 4)
					if w > 0 then parent.weights[#parent.weights + 1] = {i32(k) + verts_start + 1, w} end
				end
			elseif tag == "KEYS" and parent then
				local flags = i32(body)
				local k = body + 4
				while k < finish do
					local frame = math.max(1, i32(k)) - 1
					k = k + 4
					local key = {frame = frame}
					if flags % 2 == 1 then key.t = {f32(k), f32(k + 4), f32(k + 8)}; k = k + 12 end
					if math.floor(flags / 2) % 2 == 1 then key.s = {f32(k), f32(k + 4), f32(k + 8)}; k = k + 12 end
					if math.floor(flags / 4) % 2 == 1 then
						key.r = {f32(k), f32(k + 4), f32(k + 8), f32(k + 12)}
						k = k + 16
					end
					parent.keys[#parent.keys + 1] = key
				end
			end
			at = finish
		end
	end
	parse(1, #data + 1, nil, IDENTITY)
	-- a joint's channel at frame 0 (the rest: the stand clip's first frame), clamped at the ends
	local function first(keys, field)
		local best
		for _, key in ipairs(keys) do
			if key[field] and (not best or key.frame < best.frame) then best = key end
		end
		return best and best[field]
	end
	local function globals(frame0, over)
		local out = {}
		for i, j in ipairs(model.joints) do
			local t, s, r = j.t, j.s, j.r
			if frame0 then
				t, s, r = first(j.keys, "t") or t, first(j.keys, "s") or s, first(j.keys, "r") or r
			end
			local o = over and over[j.name]
			if o and o.position then t = {t[1] + o.position.x, t[2] + o.position.y, t[3] + o.position.z} end
			if o and o.scale then s = {s[1] * o.scale.x, s[2] * o.scale.y, s[3] * o.scale.z} end
			local l = local_matrix(t, s, r)
			local pi
			for k, q in ipairs(model.joints) do if q == j.parent then pi = k end end
			out[i] = pi and mul(out[pi], l) or l
		end
		return out
	end
	local bind = globals(false)
	local bind_inv = {}
	for i, m in ipairs(bind) do bind_inv[i] = inverse(m) end
	-- the highest point of the skinned rest pose under `over`, in nodes over the entity's origin,
	-- and the vertices above `floor_y`
	function model.top(over, floor_y)
		local anim = globals(true, over)
		local acc = {}
		for i, j in ipairs(model.joints) do
			if #j.weights > 0 then
				local skin = mul(anim[i], bind_inv[i])
				for _, vw in ipairs(j.weights) do
					local p = transform(skin, model.verts[vw[1]])
					local a = acc[vw[1]] or {0, 0, 0, 0}
					acc[vw[1]] = a
					a[1], a[2], a[3], a[4] = a[1] + p[1] * vw[2], a[2] + p[2] * vw[2], a[3] + p[3] * vw[2], a[4] + vw[2]
				end
			end
		end
		local top, above = -math.huge, 0
		for vi, v in ipairs(model.verts) do
			local a = acc[vi]
			local y = (a and a[4] > 0) and a[2] / a[4] or v[2]
			y = y / 10
			if y > top then top = y end
			if y > floor_y then above = above + 1 end
		end
		return top, above
	end
	return model
end

do
	local C = dofile(repo .. "/mods/ENTITIES/grug_mobs/nether_cast.lua")
	local W = C.SUTUREMAW
	local worm = load_b3d(repo .. "/mods/ENTITIES/grug_mobs/models/grug_mobs_nether_worm.b3d")
	-- nether_mobs.lua's rim: the body (Haunch) W.sunk under and a point, the heel W.lips lower
	local body = {position = {x = 0, y = -10 * W.sunk, z = 0}, scale = {x = 0.001, y = 0.001, z = 0.001}}
	local old_top = worm.top({Haunch = body}, 0)
	local lips = W.lips or 0
	local top, above = worm.top({Haunch = body, Heel = {position = {x = 0, y = -10 * lips, z = 0}}}, 0)
	local stand = worm.top(nil, 0)
	check(math.abs(old_top - 0.202) < 0.005 and math.abs(stand - 1.10) < 0.01,
		("L the skinning reads the model as tools/r28_a3's reader does: the rim's lips as drawn %.3f nodes " ..
		"over the floor, the standing worm %.2f"):format(old_top, stand))
	check(lips > 0 and top <= 0.05, ("L the rim at rest: its heel and lips %s nodes lower, nothing more than " ..
		"%.3f nodes over the floor plane (0.05 the bound; as drawn %.3f), %d vertices above it (the few torn " ..
		"tips)"):format(tostring(W.lips), top, old_top, above))
end

if failures > 0 then error(failures .. " failure(s)", 0) end
print("all passed")
