-- Boss skills (Round 89.2): what a boss's skill asks of its Expedition, offered as
-- grug_mobs.expedition_* calls, so grug_mobs and its boss kit hold no Expedition code.
-- Every signature: the module guide's "Boss skills" (docs/technical/modules/
-- expeditions.md); the rules: docs/planning/round89.2-plan.md §3. The adds and the end
-- of an attempt are packs.lua's, the hit and the sight rule traps.lua's (not copies).
--
-- A BOSS here is a live body of an Expedition pack (packs.lua M._pack_of); for anything
-- else every call answers nil, false or 0 and does nothing, so a boss outside every
-- Expedition calls them safely.
--
-- STRIKES  the trap's ring at several spots now and one hit each after a delay, one `use`
--          for the whole skill: a player in two rings is hit once (a core.after, as a
--          strike's).
-- MARK     one object attached to the carrier: a flat glowing ring of the burst's radius
--          at the feet. The engine hides a child of the local player in first person,
--          so the carrier's own cue is the status `expedition_mark` with its countdown.
--          The pass bursts it at its time, or drops it without a burst when the carrier
--          is dead, gone, out of the room or the boss is; a death, a logout and a way
--          out of the run drop it at once.
-- BRAND    flat glowing nodes in the air cells over the floor within its radius, up or
--          down a single step and in sight of its middle (a node over the floor each:
--          a wall stops it, a single block does not), never outside the run's box.
--          Only air is written, so a fired floor trap's mark stays; an unfired trap's
--          cell is covered like any other (no hole shows where it waits). A trap that
--          first fires under a brand hits as always but finds no air for its mark: the
--          brand's removal writes the mark there (traps.lua T.fired_at) instead of air.
--          A cell goes back only while it still holds a brand; two brands share a cell
--          by count. Once a second the pass hits
--          every living player of the run who stands on a brand, once however many.
-- THE ATTEMPT  all of it lives in the run's state here and goes at the boss's wipe and
--          death (packs.lua M._on_attempt_end), at expedition_clear and at the run's end.
--          A pending hit also asks for the live boss when it falls.
--
-- COST: no pass while nothing lies. One pass every TICK seconds only while a run holds a
-- mark or a brand: per mark a few field tests and a box test, once a second its players
-- inside against its brands' cell sets (two lookups per player and brand). A brand
-- writes about 20 nodes (radius 2.5) and later clears them: one node change sent each
-- way; a mark is one object. Particles: the trap's (16 per ring, 8 per hit or burst).
-- Nothing is saved; brand nodes a crash leaves go with the slot's next preparation.
local M = grug_expeditions
local T = M.traps

local TICK = 0.2
local BRAND_EVERY = 1
local BRAND = "grug_expeditions:floor_brand"
local MARK = "grug_expeditions:carrier_mark"
local STATUS = "expedition_mark" -- grug_core status_icons.lua
local BRAND_TILE = "[fill:16x16:#d8782ca8^(grug_core_mote.png^[resize:16x16^[multiply:#ffc860)"
-- A ring texture shipped with the atlas (grug_map), glowing gold; seen from above only.
local RING = "grug_map_ring.png^[colorize:#ffb43c:220"
-- The ring's height and its lift over the feet in the player's model units (10 = 1
-- node): over a brand's top (0.03), under nothing.
local RING_HEIGHT, RING_LIFT = 0.01, 0.5
-- Feet this far above or below a brand's floor stand on it (a floor trap's band).
local FOOT_ABOVE, FOOT_BELOW = 0.6, 0.3
-- The rows a brand's column may take, its middle's own first: a single step up or down.
local STEPS = {0, 1, -1}

-- ---- Look ----------------------------------------------------------------------

core.register_node(BRAND, {
	description = "Brand",
	drawtype = "nodebox",
	node_box = {type = "fixed", fixed = {-0.5, -0.5, -0.5, 0.5, -0.47, 0.5}},
	tiles = {BRAND_TILE},
	use_texture_alpha = "blend",
	paramtype = "light",
	sunlight_propagates = true,
	light_source = 4,
	walkable = false,
	pointable = false,
	diggable = false,
	buildable_to = false,
	floodable = false,
	is_ground_content = false,
	drop = "",
	groups = {not_in_creative_inventory = 1},
	on_blast = function() end,
})

core.register_entity(MARK, {
	initial_properties = {
		physical = false,
		collide_with_objects = false,
		pointable = false,
		collisionbox = {0, 0, 0, 0, 0, 0},
		selectionbox = {0, 0, 0, 0, 0, 0},
		visual = "cube",
		textures = {RING, "blank.png", "blank.png", "blank.png", "blank.png", "blank.png"},
		use_texture_alpha = true,
		backface_culling = false,
		shaded = false,
		glow = 14,
		static_save = false,
		show_on_minimap = false,
		damage_texture_modifier = "",
	},
	on_punch = function() return true end,
	-- The engine detaches the children of a removed player (a logout): it goes too.
	on_detach = function(self)
		if self._grug_gone then return end
		self._grug_gone = true
		self.object:remove()
	end,
})

-- ---- The boss and the run -------------------------------------------------------

local states = {} -- run -> {strikes, marks, brands = {handle -> true}, cells, traps, brand_at}
local ticking = false

local function state_of(run)
	local state = states[run]
	if not state then
		state = {run = run, strikes = {}, marks = {}, brands = {}, cells = {}, brand_at = 0}
		states[run] = state
	end
	return state
end

-- The boss's live run and pack, or nil.
local function boss_run(self)
	local pack = M._pack_of(self)
	local run = pack and pack.run
	if not run or run.state == "ended" then return nil end
	return run, pack
end

-- The boss's entity while it lives and is not evading home, else nil.
local function live(object)
	local ent = object and object:get_luaentity()
	if ent and (ent.health or 0) > 0 and not (ent.temp and ent.temp.grug_evading) then
		return ent
	end
end

-- The boss's room: the template's envelope (encounters.lua), else the run's box.
local function room_box(self, run)
	local room = grug_mobs.expedition_boss_room and grug_mobs.expedition_boss_room(self)
	if room then return room end
	return {x0 = run.minp.x, x1 = run.maxp.x, z0 = run.minp.z, z1 = run.maxp.z,
		y0 = run.minp.y, y1 = run.maxp.y}
end

-- Feet in the box's cells.
local function in_box(b, pos)
	return pos.x >= b.x0 - 0.5 and pos.x < b.x1 + 0.5 and pos.z >= b.z0 - 0.5 and
		pos.z < b.z1 + 0.5 and pos.y >= b.y0 - 0.5 and pos.y < b.y1 + 0.5
end

local function amount(share, level)
	return math.floor(share * grug_core.base_pool(level) + 0.5)
end

-- One hit through the traps' path, once per `use`; false when `use` had the player.
local function deal(run, player, share, use)
	if use then
		local name = player:get_player_name()
		if use[name] then return false end
		use[name] = true
	end
	T.hurt(player, amount(share, run.level), run.level)
	return true
end

-- The traps' rule for a place: every living player of the run inside within `radius`
-- of `point` (from the body's nearest point) and in sight of it.
local function in_area(run, point, radius)
	local out = {}
	for name in pairs(run.inside) do
		local player = core.get_player_by_name(name)
		if player and player:get_hp() > 0 then
			local distance, near = T.body_distance(point, player:get_pos())
			if distance <= radius and T.clear_between(point, near) then out[#out + 1] = player end
		end
	end
	return out
end

local function fight_names(self, run, pack)
	local box = room_box(self, run)
	local names = {}
	for name in pairs(pack.players) do
		local player = core.get_player_by_name(name)
		if player and player:get_hp() > 0 and M.run_inside(name) == run and
				in_box(box, player:get_pos()) then
			names[#names + 1] = name
		end
	end
	table.sort(names)
	return names
end

-- ---- The pass -------------------------------------------------------------------

local pass
local function start_pass()
	if ticking then return end
	ticking = true
	core.after(TICK, pass)
end

local function drop_mark(state, handle)
	if not state.marks[handle] then return end
	state.marks[handle] = nil
	local ent = handle.object:get_luaentity()
	if ent then ent._grug_gone = true end
	handle.object:remove()
	local player = core.get_player_by_name(handle.name)
	if player then grug_core.clear_status(player, STATUS) end
end

local function drop_brand(state, handle)
	if not state.brands[handle] then return end
	state.brands[handle] = nil
	for k in pairs(handle.cells) do
		local row = state.cells[k]
		if row then
			row.refs = row.refs - 1
			if row.refs <= 0 then
				state.cells[k] = nil
				local node = core.get_node_or_nil(row.pos)
				if node and node.name == BRAND then
					core.set_node(row.pos, {name = T.fired_at(state.run, row.pos) and T.MARK or "air"})
				end
			end
		end
	end
end

local function burst(run, state, handle, player)
	local feet = player:get_pos()
	drop_mark(state, handle)
	local boss = live(handle.boss)
	if not boss then return end
	local opts = handle.opts
	T.play("expedition_trap_hit", feet, opts.radius)
	local hit = in_area(run, {x = feet.x, y = feet.y + 0.5, z = feet.z}, opts.radius)
	local alone = #hit == 1
	for _, other in ipairs(hit) do
		local share = opts.share
		if alone and other == player then share = opts.alone_share or opts.share end
		deal(run, other, share)
	end
	if #hit > 0 then grug_mobs.boss_attacked(boss) end
	if opts.landed then opts.landed(#hit) end
end

local function key(x, y, z) return x .. "," .. y .. "," .. z end

-- The share of the brand under the feet, the highest of several, and its boss.
local function brand_under(state, feet)
	local x, z = math.floor(feet.x + 0.5), math.floor(feet.z + 0.5)
	local y = math.floor(feet.y + 0.5)
	local best
	for dy = 0, 1 do
		local k = key(x, y + dy, z)
		local row = state.cells[k]
		local height = row and feet.y - (row.pos.y - 0.5)
		if height and height >= -FOOT_BELOW and height <= FOOT_ABOVE then
			for handle in pairs(state.brands) do
				if handle.cells[k] and (not best or handle.share > best.share) then best = handle end
			end
		end
	end
	return best
end

local function brand_tick(run, state)
	for name in pairs(run.inside) do
		local player = core.get_player_by_name(name)
		if player and player:get_hp() > 0 then
			local brand = brand_under(state, player:get_pos())
			if brand then
				deal(run, player, brand.share)
				local boss = live(brand.boss)
				if boss then grug_mobs.boss_attacked(boss) end
			end
		end
	end
end

-- The handles of a set, so a callback may add one while they are walked.
local function list(set)
	local out = {}
	for handle in pairs(set) do out[#out + 1] = handle end
	return out
end

local function step_mark(run, state, handle, now)
	local player = core.get_player_by_name(handle.name)
	if not player or player:get_hp() <= 0 or M.run_inside(player) ~= run or
			not in_box(handle.box, player:get_pos()) or not live(handle.boss) then
		drop_mark(state, handle)
	elseif now >= handle.ends_at then
		burst(run, state, handle, player)
	end
end

local function step_marks(run, state, now)
	for _, handle in ipairs(list(state.marks)) do
		-- One an earlier one's callback dropped is gone.
		if state.marks[handle] then step_mark(run, state, handle, now) end
	end
end

pass = function()
	local now = grug_core.mono_time()
	local busy = false
	for run, state in pairs(states) do
		step_marks(run, state, now)
		for _, handle in ipairs(list(state.brands)) do
			if now >= handle.ends_at then drop_brand(state, handle) end
		end
		if next(state.brands) and now >= state.brand_at then
			-- On its cadence: a late pass does not stretch the second.
			state.brand_at = math.max(state.brand_at + BRAND_EVERY, now)
			brand_tick(run, state)
		end
		busy = busy or next(state.marks) ~= nil or next(state.brands) ~= nil
	end
	if busy then
		core.after(TICK, pass)
	else
		ticking = false
	end
end

-- Everything of the run's attempt taken back.
local function clear(run)
	local state = states[run]
	if not state then return end
	for handle in pairs(state.strikes) do
		handle.cancelled = true
		state.strikes[handle] = nil
	end
	for handle in pairs(state.marks) do drop_mark(state, handle) end
	for handle in pairs(state.brands) do drop_brand(state, handle) end
end

M._on_attempt_end(clear)
M.register_on_end(function(run)
	clear(run)
	states[run] = nil
end)

local function drop_marks_of(name, run)
	for at, state in pairs(states) do
		if not run or at == run then
			for handle in pairs(state.marks) do
				if handle.name == name then drop_mark(state, handle) end
			end
		end
	end
end
core.register_on_dieplayer(function(player) drop_marks_of(player:get_player_name()) end)
core.register_on_leaveplayer(function(player) drop_marks_of(player:get_player_name()) end)
M.register_on_leave(function(run, name) drop_marks_of(name, run) end)

-- ---- The calls (module guide "Boss skills") --------------------------------------

function grug_mobs.expedition_fight_players(self)
	local run, pack = boss_run(self)
	if not run then return nil end
	local out = {}
	for _, name in ipairs(fight_names(self, run, pack)) do
		out[#out + 1] = core.get_player_by_name(name)
	end
	return out
end

function grug_mobs.expedition_hit(self, player, share, use)
	local run = boss_run(self)
	if not run or not core.is_player(player) or player:get_hp() <= 0 or
			M.run_inside(player) ~= run or not deal(run, player, share, use) then
		return false
	end
	grug_mobs.boss_attacked(self)
	return true
end

function grug_mobs.expedition_strikes(self, spots, opts)
	local run = boss_run(self)
	if not run or type(spots) ~= "table" or #spots == 0 then return nil end
	opts = opts or {}
	local radius = opts.radius or T.RADIUS
	local delay = opts.delay or T.WARNING
	local share = opts.share or T.DAMAGE_SHARE
	local feet = {}
	for i, pos in ipairs(spots) do
		feet[i] = {x = pos.x, y = pos.y, z = pos.z}
		T.play("expedition_trap_warning", feet[i], radius, delay)
	end
	local state = state_of(run)
	local object = self.object
	local handle = {}
	handle.stop = function() state.strikes[handle] = nil end
	state.strikes[handle] = true
	core.after(delay, function()
		state.strikes[handle] = nil
		if handle.cancelled or run.state == "ended" then return end
		local boss = live(object)
		if not boss or (opts.still and not opts.still()) then return end
		handle.done = true
		local use, count = {}, 0
		for _, at in ipairs(feet) do
			T.play(opts.effect or "expedition_trap_hit", at, radius)
			for _, player in ipairs(in_area(run, {x = at.x, y = at.y + 0.5, z = at.z}, radius)) do
				if deal(run, player, share, use) then count = count + 1 end
			end
		end
		if count > 0 then grug_mobs.boss_attacked(boss) end
		if opts.landed then opts.landed(count) end
	end)
	return handle
end

function grug_mobs.expedition_mark_player(self, player, opts)
	local run, pack = boss_run(self)
	if not run or type(opts) ~= "table" or not (opts.time and opts.radius and opts.share)
			or not core.is_player(player) then
		return nil
	end
	local name = player:get_player_name()
	local fighting = false
	for _, other in ipairs(fight_names(self, run, pack)) do
		if other == name then fighting = true end
	end
	local state = state_of(run)
	for handle in pairs(state.marks) do
		if handle.name == name then fighting = false end
	end
	if not fighting then return nil end
	local object = core.add_entity(player:get_pos(), MARK)
	if not object then return nil end
	local size = 2 * opts.radius
	object:set_properties({visual_size = {x = size, y = RING_HEIGHT, z = size}})
	object:set_attach(player, "", {x = 0, y = RING_LIFT, z = 0}, {x = 0, y = 0, z = 0})
	grug_core.set_status(player, "expedition_mark", {duration = opts.time,
		label = opts.label or "Marked"})
	local handle = {name = name, boss = self.object, box = room_box(self, run), opts = opts,
		object = object, ends_at = grug_core.mono_time() + opts.time}
	handle.stop = function() drop_mark(state, handle) end
	state.marks[handle] = true
	start_pass()
	return handle
end

-- A brand's cell: air (or a brand of this run already) over a walkable floor, in the box.
local function brand_cell(run, state, cell)
	if cell.x < run.minp.x or cell.x > run.maxp.x or cell.y <= run.minp.y or cell.y > run.maxp.y or
			cell.z < run.minp.z or cell.z > run.maxp.z then
		return false
	end
	local node = core.get_node_or_nil(cell)
	if not node or not (node.name == "air" or
			(node.name == BRAND and state.cells[key(cell.x, cell.y, cell.z)])) then
		return false
	end
	local below = core.get_node_or_nil({x = cell.x, y = cell.y - 1, z = cell.z})
	local def = below and core.registered_nodes[below.name]
	return def ~= nil and def.walkable ~= false
end

function grug_mobs.expedition_brand(self, pos, opts)
	local run = boss_run(self)
	if not run or not pos or type(opts) ~= "table" or
			not (opts.radius and opts.time and opts.share) then
		return nil
	end
	local state = state_of(run)
	local centre = T.cell_of(pos)
	local eye = {x = centre.x, y = centre.y + 0.5, z = centre.z}
	local now = grug_core.mono_time()
	local handle = {boss = self.object, share = opts.share, ends_at = now + opts.time, cells = {}}
	local r = math.floor(opts.radius)
	for dx = -r, r do
		for dz = -r, r do
			if dx * dx + dz * dz <= opts.radius * opts.radius then
				for _, dy in ipairs(STEPS) do
					local cell = {x = centre.x + dx, y = centre.y + dy, z = centre.z + dz}
					if brand_cell(run, state, cell) then
						local k = key(cell.x, cell.y, cell.z)
						if T.clear_between(eye, {x = cell.x, y = cell.y + 0.5, z = cell.z}) then
							local row = state.cells[k]
							if row then
								row.refs = row.refs + 1
							else
								core.set_node(cell, {name = BRAND})
								state.cells[k] = {pos = cell, refs = 1}
							end
							handle.cells[k] = true
						end
						break
					end
				end
			end
		end
	end
	if not next(state.brands) then state.brand_at = now + BRAND_EVERY end
	handle.stop = function() drop_brand(state, handle) end
	state.brands[handle] = true
	start_pass()
	return handle
end

grug_mobs.expedition_cancel = T.cancel

function grug_mobs.expedition_clear(self)
	local run, pack = boss_run(self)
	if not run then return end
	clear(run)
	M._clear_adds(pack)
end

grug_mobs.expedition_in_sight = T.clear_between

function grug_mobs.expedition_place(self, name)
	local run = boss_run(self)
	local pos = run and run.places and run.places[name]
	return pos and {x = pos.x, y = pos.y, z = pos.z} or nil
end
