-- Round 89.2 lane DUE: Duewarden's hall as the game sees it, for the fixture and the
-- cover map (LuaJIT). The BUILT template (mods/PLAYER/grug_expeditions/templates/
-- last_mint.exp, read by the real template.lua) is laid into slot 1's box, below y 0
-- as every run is; its floor is the shared proof's height map (tools/expedition_
-- templates/proofs.lua). The sight rule is the traps' own (`cell_of`, `solid`,
-- `clear_between` cut out of grug_expeditions/traps.lua, the code behind
-- grug_mobs.expedition_in_sight) and the press's test is duewarden.lua's own
-- (`grug_mobs.duewarden.press_sees`), loaded on a few stubs: the cover map and the hit
-- use the same two points.
--
--   local H = dofile(repo .. "/tools/r892_due/hall.lua")(repo)
--   H.tpl, H.map, H.minp; H.world(x, y, z) -> node name (map coordinates);
--   H.set(x, y, z, name) writes a node over the template (a brand); H.clear_between;
--   H.due (grug_mobs.duewarden); H.eyes (the eye points, map coordinates);
--   H.cells: the hall's floor cells {x, z, h, feet} (template coordinates), feet the
--   lowest a player stands there (proofs.lua m.surface); H.ENVELOPE.
return function(repo)
	local function read(path)
		local handle = assert(io.open(repo .. "/" .. path, "rb"))
		local text = handle:read("*a")
		handle:close()
		return text
	end
	local T = dofile(repo .. "/mods/PLAYER/grug_expeditions/template.lua")
	local C = dofile(repo .. "/mods/PLAYER/grug_expeditions/catalogue.lua")
	local PR = dofile(repo .. "/tools/expedition_templates/proofs.lua")
	local _, ffi = pcall(require, "ffi")
	pcall(ffi.cdef, [[int uncompress(uint8_t *dest, unsigned long *destLen, const uint8_t *src, unsigned long srcLen);]])
	local zlib = ffi.load("z")
	local function inflate(bytes)
		local out, size = ffi.new("uint8_t[?]", 4194304), ffi.new("unsigned long[1]", 4194304)
		assert(zlib.uncompress(out, size, bytes, #bytes) == 0)
		return ffi.string(out, size[0])
	end
	local tpl = T.parse(read("mods/PLAYER/grug_expeditions/templates/last_mint.exp"), inflate, "last_mint")
	local REG = PR.registry(repo)
	local DOOR = "grug_expeditions:reward_door"
	local map = PR.map(tpl, REG, {open = {[DOOR] = true}})
	local minp = C.slot_box(1)
	local H = {tpl = tpl, map = map, minp = minp, PR = PR, REG = REG}

	-- The world: the template's nodes at minp, rock round it, nodes written over it.
	local over = {}
	local function key(x, y, z) return x .. "," .. y .. "," .. z end
	function H.world(x, y, z)
		local n = over[key(x, y, z)]
		if n then return n end
		local tx, ty, tz = x - minp.x, y - minp.y, z - minp.z
		if not map.inside(tx, ty, tz) then return "default:stone" end
		return map.name(tx, ty, tz)
	end
	function H.set(x, y, z, name) over[key(x, y, z)] = name end
	function H.reset() over = {} end
	local walkable = {}
	local function def_of(name)
		local d = walkable[name]
		if d == nil then
			if name == "air" then d = {walkable = false}
			elseif name == "grug_expeditions:floor_brand" or name == "grug_expeditions:trap_mark" then
				d = {walkable = false} -- boss_skills.lua, traps.lua: flat, not walkable
			else d = {walkable = REG(name).walkable ~= false} end
			walkable[name] = d
		end
		return d
	end
	H.def_of = def_of

	-- The traps' sight rule, cut out of traps.lua and run on this world.
	local traps = read("mods/PLAYER/grug_expeditions/traps.lua")
	local a = assert(traps:find("local function cell_of(pos)", 1, true))
	local _, b = traps:find("\nlocal function body_distance", a, true)
	local env = {math = math, core = {
		get_node_or_nil = function(p) return {name = H.world(p.x, p.y, p.z)} end,
		registered_nodes = setmetatable({}, {__index = function(_, name) return def_of(name) end}),
	}}
	local chunk = assert(loadstring(traps:sub(a, b - #"\nlocal function body_distance") ..
		"\nreturn clear_between", "=traps.lua clear_between"))
	setfenv(chunk, env)
	H.clear_between = chunk()

	-- duewarden.lua on stubs: its numbers and its press test.
	do
		local saved_gm, saved_core = rawget(_G, "grug_mobs"), rawget(_G, "core")
		grug_mobs = {}
		dofile(repo .. "/mods/ENTITIES/grug_mobs/boss_bodies.lua")
		grug_mobs.boss_kit = function(_, def, kit) H.def, H.kit = def, kit end
		grug_mobs.register_mob = function() end
		grug_mobs.expedition_in_sight = function(p, q) return H.clear_between(p, q) end
		core = {registered_entities = {["grug_mobs:duewarden"] = {}}}
		if not table.copy then
			local function copy(t)
				if type(t) ~= "table" then return t end
				local out = {}
				for k, v in pairs(t) do out[k] = copy(v) end
				return out
			end
			table.copy = copy
		end
		dofile(repo .. "/mods/ENTITIES/grug_mobs/duewarden.lua")
		H.due = grug_mobs.duewarden
		H.bodies = grug_mobs.boss_bodies
		H.grug_mobs = grug_mobs
		grug_mobs, core = saved_gm, saved_core
	end

	-- The press's test, with the stubs it was loaded on as its grug_mobs.
	function H.press_sees(eyes, feet)
		local saved = rawget(_G, "grug_mobs")
		grug_mobs = H.grug_mobs
		local ok, result = pcall(H.due.press_sees, eyes, feet)
		grug_mobs = saved
		assert(ok, result)
		return result
	end

	H.eyes = {}
	for i, name in ipairs(H.due.EYES) do
		local p = assert(tpl.places[name], "the template's place " .. name)
		H.eyes[i] = {x = minp.x + p.x, y = minp.y + p.y, z = minp.z + p.z}
	end

	H.ENVELOPE = {x0 = tpl.places.boss_room_min.x, z0 = tpl.places.boss_room_min.z,
		x1 = tpl.places.boss_room_max.x, z1 = tpl.places.boss_room_max.z}
	H.cells = {}
	for _, cell in ipairs(map.list) do
		if cell.x >= H.ENVELOPE.x0 and cell.x <= H.ENVELOPE.x1 and cell.z >= H.ENVELOPE.z0 and
				cell.z <= H.ENVELOPE.z1 then
			H.cells[#H.cells + 1] = {x = cell.x, z = cell.z, h = cell.h, feet = map.surface(cell.x, cell.z)}
		end
	end
	-- A cell's feet in map coordinates.
	function H.feet(cell)
		return {x = minp.x + cell.x, y = minp.y + cell.feet, z = minp.z + cell.z}
	end
	-- Which eyes see a player standing on `cell`: {west, east} booleans.
	function H.seen_by(cell)
		local feet = H.feet(cell)
		local out = {}
		for i, eye in ipairs(H.eyes) do out[i] = H.press_sees({eye}, feet) end
		return out
	end
	return H
end
