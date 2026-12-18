-- Demonic lava (Round 91 LAVA): the scripted lava of the boss encounter, a node
-- and the one writer that lays it and takes it away again (the encounter
-- design's section 4; docs/technical/nether-demonic-lava.md is the seam the
-- boss lane codes against). Nothing here knows a boss, a hall or an altar:
-- the caller opens a session over its arena's box and schedules cells.
--
-- The rules that keep the restore simple:
--   * Demonic lava is written ONLY into air, and only inside an open
--     session's box. A cell holding anything else (a torch) is skipped, and a
--     flow treats it as blocked. So whatever it covered, the restore is air.
--   * A vanish swaps back to air only a cell that still holds demonic lava:
--     idempotent, and it never touches a node someone put there in between.
--   * Every cell carries its due times on one absolute clock (L.now()): a
--     late server step makes that step late and shifts nothing after it.
--   * At most MAX_PER_STEP cells a server step, the rest in due order on the
--     next; at most MAX_LIVE live cells a session, the latest due are cut.
--   * Nothing is saved. The live set is memory; an LBM run at every block
--     activation swaps every demonic lava node that is not in the live set
--     back to air, so after a restart (empty live set) every saved cell goes
--     at its block's first activation, and a block that was unloaded and
--     loaded again during a fight keeps its live cells. A cell whose block is
--     not loaded when it should vanish is left to that sweep.
-- Pure apart from the node, the LBM, the globalstep and read_heights: the
-- fixture (tools/r91_lava/portable_test.lua) drives it on a fake engine.
local L = {}
grug_nether.demonic_lava = L

local NODE = "grug_nether:demonic_lava"
L.NODE = NODE

-- The design's first numbers (section 4), named so a measurement can move one.
L.MAX_LIVE = 1050       -- live cells a session at once (section 4.3; Round 91.1: Yokehorn's
                        -- plateau at radius 16 holds at most 1,026 at once, the foreclosure's
                        -- 886 stand columns and the path's 140: 758 at radius 13)
L.MAX_PER_STEP = 128    -- appear and vanish events a server step (4.2 had 64)
L.FLOW_TICK = 0.25      -- a flow's front grows one ring this often (4.4)
L.FLOW_BUDGET = 3       -- level steps a source, or a cell reached by pouring down, may still spread
L.FLOW_MAX_CELLS = 48   -- cells a source (4.4)
L.FLOW_LIFE = 12        -- seconds a flow cell lives from its due arrival (4.4)
L.FURROW_WIDTH = 3      -- the yoke's body (4.4)
L.FURROW_SPEED = 10     -- nodes a second, the kit's charge (1.2)
L.FURROW_LIFE = 8       -- seconds a furrow cell lives (1.2)

-- The node (section 4.1). Not a liquid: the engine moves nothing, the lava
-- guard is not involved. The same lighting flags as air (paramtype light,
-- sunlight_propagates, light 0), so a swap between the two keeps the cell's
-- light without a lighting update (map.cpp addNodeAndUpdate); the hall is lit
-- by its lake. The lava group gives the engine's node-damage tick, which
-- combat.lua turns into 20 % of the pool a second that no shield soaks
-- (grug_core.is_engine_lava_damage, bypasses_absorb), mobs_redo's lava branch
-- and its danger test (is_node_dangerous, grug_nav), and a boat rider's hazard
-- rule. Not in nether_keep: the Nether generator's rewrite of a chunk erases
-- it, never keeps it.
core.register_node(NODE, {
	description = "Demonic Lava",
	drawtype = "glasslike",
	tiles = {{
		name = "grug_nether_demonic_lava_animated.png",
		backface_culling = false,
		animation = {type = "vertical_frames", aspect_w = 16, aspect_h = 16, length = 3.0},
	}},
	use_texture_alpha = "opaque",
	paramtype = "light",
	sunlight_propagates = true,
	light_source = 0,
	walkable = false,
	pointable = false,
	diggable = false,
	buildable_to = false,
	floodable = false,
	is_ground_content = false,
	liquid_move_physics = true,
	-- Thinner than the lake's 7: a player walks out of a two or three cell
	-- course in about a second (the hazard prototype).
	move_resistance = 3,
	-- Only switches the engine's tick on; combat.lua replaces the amount.
	-- Nether lava's value, so a body in this and poison water burns as lava.
	damage_per_second = 4 * 2,
	post_effect_color = {a = 191, r = 200, g = 16, b = 64},
	drop = "",
	groups = {lava = 3, not_in_creative_inventory = 1},
	on_blast = function() end,
})

local floor, sqrt, abs = math.floor, math.sqrt, math.abs
local LAVA_NODE, AIR_NODE = {name = NODE}, {name = "air"}
local APPEAR, VANISH = 1, 2

local function round(v) return floor(v + 0.5) end
local function hash(x, y, z)
	return (z + 32768) * 4294967296 + (y + 32768) * 65536 + (x + 32768)
end

-- The writer's clock in seconds: every due time is on it.
function L.now()
	return core.get_us_time() / 1e6
end

-- ---- State -----------------------------------------------------------------------

local sessions = {}    -- the open sessions (and closed ones still draining)
local live = {}        -- position hash -> the live record (every session's)
local heap, heap_n = {}, 0
local seq = 0          -- events and records in the order they were made
local c_air, c_lava
L.swept = 0            -- cells the sweep took (for the probe)

-- The due events: a binary heap by (due time, order made).
local function before(a, b)
	if a.t ~= b.t then return a.t < b.t end
	return a.seq < b.seq
end

local function push(t, kind, r)
	seq = seq + 1
	local ev = {t = t, seq = seq, kind = kind, r = r, gen = r.gen}
	heap_n = heap_n + 1
	local i = heap_n
	heap[i] = ev
	while i > 1 do
		local parent = floor(i / 2)
		if not before(heap[i], heap[parent]) then break end
		heap[i], heap[parent] = heap[parent], heap[i]
		i = parent
	end
end

local function pop()
	local top = heap[1]
	heap[1] = heap[heap_n]
	heap[heap_n] = nil
	heap_n = heap_n - 1
	local i = 1
	while true do
		local l, r, m = 2 * i, 2 * i + 1, i
		if l <= heap_n and before(heap[l], heap[m]) then m = l end
		if r <= heap_n and before(heap[r], heap[m]) then m = r end
		if m == i then break end
		heap[i], heap[m] = heap[m], heap[i]
		i = m
	end
	return top
end

-- Every record has at most one current event (its appearance while pending,
-- its vanish while live); a drain or a join leaves the old one stale in the
-- heap until its time, and a vanish "until drained" (math.huge) never comes.
-- So when stale events outnumber current ones, or none is current, the heap
-- is rebuilt from the current ones: a closed, settled session leaves nothing.
local function tidy()
	local current = 0
	for index = 1, #sessions do
		current = current + sessions[index].live + sessions[index].pending
	end
	if heap_n == 0 or (current > 0 and heap_n <= 2 * current + 64) then return end
	local kept = {}
	for i = 1, heap_n do
		local ev = heap[i]
		if ev.gen == ev.r.gen and ev.r.state ~= "gone" then kept[#kept + 1] = ev end
	end
	table.sort(kept, before) -- a sorted array is a heap
	heap, heap_n = kept, #kept
end

-- The writer's own figures: events in the heap, sessions in the list (open or
-- draining), live cells over all sessions.
function L.stats()
	local n = 0
	for _ in pairs(live) do n = n + 1 end
	return heap_n, #sessions, n
end

-- ---- Sessions ----------------------------------------------------------------------

local function box_of(minp, maxp)
	return {x = round(minp.x), y = round(minp.y), z = round(minp.z)},
		{x = round(maxp.x), y = round(maxp.y), z = round(maxp.z)}
end

local function overlap(a, b)
	return a.minp.x <= b.maxp.x and b.minp.x <= a.maxp.x and a.minp.y <= b.maxp.y and
		b.minp.y <= a.maxp.y and a.minp.z <= b.maxp.z and b.minp.z <= a.maxp.z
end

local function inside(s, x, y, z)
	local a, b = s.minp, s.maxp
	return x >= a.x and x <= b.x and y >= a.y and y <= b.y and z >= a.z and z <= b.z
end

-- Opens a session over the box {minp, maxp} (inclusive, the arena's cells)
-- with its height grid heights[x][z] = the floor node's y (nil: no floor, the
-- lake; L.read_heights builds one). Sessions are independent; a box that
-- overlaps another session's (an open one, or a closed one still draining)
-- is refused, and so is a box not wholly in the Nether band. Returns the
-- session, or nil and the reason.
function L.open(spec)
	if type(spec) ~= "table" or type(spec.minp) ~= "table" or type(spec.maxp) ~= "table" then
		return nil, "no box"
	end
	local minp, maxp = box_of(spec.minp, spec.maxp)
	if maxp.x < minp.x or maxp.y < minp.y or maxp.z < minp.z then return nil, "empty box" end
	if not grug_core.nether.in_band_y(maxp.y) then return nil, "outside the Nether" end
	local s = {minp = minp, maxp = maxp, heights = spec.heights or {}, live = 0, pending = 0,
		records = {}, closed = false}
	for index = 1, #sessions do
		if overlap(s, sessions[index]) then return nil, "busy" end
	end
	sessions[#sessions + 1] = s
	return s
end

-- A closed session leaves the list once its last cell is gone.
local function settle(s)
	if s.closed and s.live == 0 and s.pending == 0 then
		for index = #sessions, 1, -1 do
			if sessions[index] == s then table.remove(sessions, index) end
		end
		tidy()
	end
end

function L.height(s, x, z)
	local column = s.heights[x]
	return column and column[z]
end

-- The feet cell over column (x, z), nil where the grid has no floor or the
-- cell lies outside the box.
function L.feet(s, x, z)
	x, z = round(x), round(z)
	local h = L.height(s, x, z)
	if not h or not inside(s, x, h + 1, z) then return nil end
	return {x = x, y = h + 1, z = z}
end

-- Live and pending cells of a session.
function L.count(s)
	return s.live, s.pending
end

function L.is_live(pos)
	return live[hash(round(pos.x), round(pos.y), round(pos.z))] ~= nil
end

-- ---- Records -------------------------------------------------------------------------

local function add_record(s, x, y, z, appear, vanish, report, flow, ring, budget)
	seq = seq + 1
	local r = {s = s, x = x, y = y, z = z, h = hash(x, y, z), appear = appear, vanish = vanish,
		gen = 1, state = "pending", report = report, flow = flow, ring = ring, budget = budget,
		id = seq}
	s.pending = s.pending + 1
	local records = s.records
	records[#records + 1] = r
	-- Forget gone records now and then, so a long fight's list stays short.
	if #records > 2 * (s.live + s.pending) + 64 then
		local kept = {}
		for index = 1, #records do
			if records[index].state ~= "gone" then kept[#kept + 1] = records[index] end
		end
		s.records = kept
	end
	push(appear, APPEAR, r)
	return r
end

-- A report: what became of the cells a call took, filled in as they come
-- due. taken, written, joined (live lava lay there already: the later vanish
-- kept) and skipped, a list of {x, y, z, why}: why "blocked" (a node other
-- than air: a torch, a block), "unloaded" (its block was not in memory) or
-- "cut" (the session held MAX_LIVE). Cancelled cells (a drain) are not
-- listed. The cells came whole once written + joined == taken.
local function new_report()
	return {taken = 0, written = 0, joined = 0, skipped = {}}
end
L.new_report = new_report

local function finite(t)
	return type(t) == "number" and t == t and t > -math.huge and t < math.huge
end

-- Schedules one cell: demonic lava in `pos` from appear_at to vanish_at (both
-- on L.now()'s clock; vanish_at may be math.huge, "until drained", which
-- costs nothing once drained). A cell that is live in the session already
-- when this one comes due keeps the later vanish. False outside the box, for
-- a closed session, an appear_at that is not finite or an empty span. With
-- `report` (new_report()) the cell's outcome is counted there.
function L.schedule(s, pos, appear_at, vanish_at, report)
	if s.closed or not finite(appear_at) or not (vanish_at > appear_at) then return false end
	local x, y, z = round(pos.x), round(pos.y), round(pos.z)
	if not inside(s, x, y, z) then return false end
	add_record(s, x, y, z, appear_at, vanish_at, report)
	if report then report.taken = report.taken + 1 end
	return true
end

-- Schedules a list of cells with one span, in list order: when the bound cuts,
-- it cuts the last. Returns how many were taken and their report.
function L.fill(s, cells, appear_at, vanish_at)
	local report = new_report()
	for index = 1, #cells do
		L.schedule(s, cells[index], appear_at, vanish_at, report)
	end
	return report.taken, report
end

-- A flow from the column of `pos` starting at `at` (section 4.4): the source's
-- feet cell, then one ring every FLOW_TICK over the height grid. A front cell
-- spreads to its four neighbours whose feet cell is air and not lava; if one
-- of them is lower (or it borders the lake, a column of the box without a
-- floor, where it pours away and nothing is written) it spreads only down, and a cell reached by pouring down gets
-- FLOW_BUDGET level steps; otherwise it spreads level with its budget less
-- one. It never climbs, nor leaves the box. At most FLOW_MAX_CELLS cells; each lives `life`
-- (FLOW_LIFE) from its due arrival, so it drains in the order it came. The
-- spread is decided as each cell is written, against the world as it is then.
-- A caller may give the flow its own numbers: `budget` (FLOW_BUDGET), `max_cells`
-- (FLOW_MAX_CELLS) and `keep(x, z)`, true for a column the flow never enters (a
-- wall to it; a source there writes nothing). Each left out takes the default.
-- Returns the flow, a report (above) with `planned` (cells it set out to
-- cover; a neighbour that is not open is never planned, so skipped lists only
-- cells that closed between plan and write), or nil over the lake, outside or
-- in a kept column.
function L.flow(s, pos, at, life, budget, max_cells, keep)
	if s.closed or not finite(at) then return nil end
	local feet = L.feet(s, pos.x, pos.z)
	if not feet or (keep and keep(feet.x, feet.z)) then return nil end
	life = life or L.FLOW_LIFE
	local flow = new_report()
	flow.t0, flow.life, flow.planned, flow.taken = at, life, 1, 1
	flow.budget, flow.max_cells, flow.keep = budget or L.FLOW_BUDGET, max_cells or L.FLOW_MAX_CELLS, keep
	flow.visited = {[hash(feet.x, feet.y, feet.z)] = true}
	add_record(s, feet.x, feet.y, feet.z, at, at + life, flow, flow, 0, flow.budget)
	return flow
end

-- The furrow's cells (section 4.4): the feet cells of the columns whose
-- centre lies within width / 2 across the line from `from` to `to` (and
-- along it, half a node past each end), in order along the line, each with
-- `d`, its distance from `from` along it.
function L.furrow_cells(s, from, to, width)
	local half = (width or L.FURROW_WIDTH) / 2
	local dx, dz = to.x - from.x, to.z - from.z
	local length = sqrt(dx * dx + dz * dz)
	local ux, uz = 1, 0
	if length > 1e-9 then ux, uz = dx / length, dz / length end
	local cells = {}
	for x = floor(math.min(from.x, to.x) - half), math.ceil(math.max(from.x, to.x) + half) do
		for z = floor(math.min(from.z, to.z) - half), math.ceil(math.max(from.z, to.z) + half) do
			local px, pz = x - from.x, z - from.z
			local along = px * ux + pz * uz
			if along >= -0.5 and along <= length + 0.5 and abs(px * uz - pz * ux) < half then
				local feet = L.feet(s, x, z)
				if feet then
					feet.d = along > 0 and along or 0
					cells[#cells + 1] = feet
				end
			end
		end
	end
	table.sort(cells, function(a, b)
		if a.d ~= b.d then return a.d < b.d end
		if a.x ~= b.x then return a.x < b.x end
		return a.z < b.z
	end)
	return cells
end

-- The furrow laid as a body travels the line from `at` at `speed`
-- (FURROW_SPEED): each cell appears when the body reaches it and lives `life`
-- (FURROW_LIFE). Returns how many cells were taken and their report.
function L.furrow(s, from, to, at, speed, life, width)
	speed, life = speed or L.FURROW_SPEED, life or L.FURROW_LIFE
	local report = new_report()
	for _, cell in ipairs(L.furrow_cells(s, from, to, width)) do
		local due = at + cell.d / speed
		L.schedule(s, cell, due, due + life, report)
	end
	return report.taken, report
end

-- Drains a session's cells for which filter(record) is true (every cell
-- without a filter; a record has x, y, z): a pending cell is cancelled, a
-- live one vanishes at `at` (now when nil) unless it would sooner. A flow
-- whose cells are cancelled spreads no further. The session stays open.
-- Returns the number of cells touched.
function L.drain(s, at, filter)
	at = at or L.now()
	local touched = {}
	for _, r in ipairs(s.records) do
		if r.state ~= "gone" and (not filter or filter(r)) then touched[#touched + 1] = r end
	end
	for _, r in ipairs(touched) do
		r.gen = r.gen + 1
		if r.state == "pending" then
			r.state = "gone"
			s.pending = s.pending - 1
		else
			if r.vanish > at then r.vanish = at end
			push(r.vanish, VANISH, r)
		end
	end
	settle(s)
	tidy()
	return #touched
end

-- Closes a session: everything drains at `at` (now; a cell drained sooner
-- keeps its time, so drain(s, now, on_plateau) then close(s, now + 10) takes
-- the plateau now and the path 10 s later), nothing new is taken, and the box
-- is free again once the last cell is gone.
function L.close(s, at)
	if s.closed then return end
	L.drain(s, at)
	s.closed = true
	settle(s)
end

-- ---- The writer ----------------------------------------------------------------------

local function resolve_ids()
	c_air, c_lava = core.get_content_id("air"), core.get_content_id(NODE)
end

local function leave(r)
	r.state = "gone"
	r.gen = r.gen + 1
	settle(r.s)
end

-- Whether a flow may spread into the feet cell (x, y, z): in the box, not yet
-- part of this flow, no live lava, loaded air now.
local function open_cell(s, flow, x, y, z)
	local h = hash(x, y, z)
	if not inside(s, x, y, z) or flow.visited[h] or live[h] then return false end
	local cid, _, _, ok = core.get_node_raw(x, y, z)
	return ok and cid == c_air
end

local DIRS = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}

local function spread(r)
	local s, flow = r.s, r.flow
	if flow.planned >= flow.max_cells then return end
	local h = r.y - 1
	local a, b = s.minp, s.maxp
	local keep = flow.keep
	local lower, downs, levels = false, {}, {}
	for _, dir in ipairs(DIRS) do
		local nx, nz = r.x + dir[1], r.z + dir[2]
		local nh = L.height(s, nx, nz)
		if nx < a.x or nx > b.x or nz < a.z or nz > b.z or (keep and keep(nx, nz)) then
			-- Beyond the box or a kept column: a wall, never a way.
		elseif nh == nil then
			lower = true -- the lake: it pours away there, nothing is written
		elseif nh < h then
			if open_cell(s, flow, nx, nh + 1, nz) then
				lower = true
				downs[#downs + 1] = {nx, nh + 1, nz}
			end
		elseif nh == h and r.budget > 0 and open_cell(s, flow, nx, nh + 1, nz) then
			levels[#levels + 1] = {nx, nh + 1, nz}
		end
	end
	local children, budget = levels, r.budget - 1
	if lower then children, budget = downs, flow.budget end
	local due = flow.t0 + (r.ring + 1) * L.FLOW_TICK
	for _, c in ipairs(children) do
		if flow.planned >= flow.max_cells then break end
		flow.visited[hash(c[1], c[2], c[3])] = true
		flow.planned = flow.planned + 1
		flow.taken = flow.taken + 1
		add_record(s, c[1], c[2], c[3], due, due + flow.life, flow, flow, r.ring + 1, budget)
	end
end

-- What a due appearance does; returns what happened.
local function arrive(r)
	local s = r.s
	s.pending = s.pending - 1
	local other = live[r.h]
	if other then
		-- Live lava there already: a flow is blocked by it, anything else
		-- joins it and keeps the later vanish.
		if not r.flow and r.vanish > other.vanish then
			other.vanish = r.vanish
			other.gen = other.gen + 1
			push(other.vanish, VANISH, other)
		end
		leave(r)
		return r.flow and "blocked" or "joined"
	end
	if s.live >= L.MAX_LIVE then
		leave(r)
		return "cut"
	end
	local cid, _, _, ok = core.get_node_raw(r.x, r.y, r.z)
	if not ok then
		leave(r)
		return "unloaded"
	end
	if cid ~= c_air and cid ~= c_lava then
		leave(r)
		return "blocked"
	end
	-- Air, or demonic lava nobody holds (a sweep not yet run): it is ours.
	if cid == c_air then core.swap_node(r, LAVA_NODE) end
	r.state = "live"
	r.gen = r.gen + 1
	live[r.h] = r
	s.live = s.live + 1
	push(r.vanish, VANISH, r)
	if r.flow then spread(r) end
	return "written"
end

-- The appearance, counted in the cell's report.
local function appear(r)
	local result = arrive(r)
	local report = r.report
	if report then
		if result == "written" then
			report.written = report.written + 1
		elseif result == "joined" then
			report.joined = report.joined + 1
		else
			report.skipped[#report.skipped + 1] = {x = r.x, y = r.y, z = r.z, why = result}
		end
	end
	return result
end

local function vanish(r)
	local s = r.s
	live[r.h] = nil
	s.live = s.live - 1
	leave(r)
	local cid, _, _, ok = core.get_node_raw(r.x, r.y, r.z)
	if not ok then return "unloaded" end -- left to the sweep at the next load
	if cid ~= c_lava then return "changed" end
	core.swap_node(r, AIR_NODE)
	return "cleared"
end

-- One server step: the due events in due order, at most MAX_PER_STEP. An
-- event made stale by a drain or a join costs nothing. L.trace, when set, is
-- called as trace(kind, record, due, now, result) for each event (the probe's
-- lateness).
function L.step(now)
	if heap_n == 0 then return end
	now = now or L.now()
	if not c_lava then resolve_ids() end
	local done = 0
	while heap_n > 0 and done < L.MAX_PER_STEP do
		local ev = heap[1]
		if ev.t > now then break end
		pop()
		local r = ev.r
		if ev.gen == r.gen then
			done = done + 1
			local result
			if ev.kind == APPEAR then result = appear(r) else result = vanish(r) end
			if L.trace then L.trace(ev.kind == APPEAR and "appear" or "vanish", r, ev.t, now, result) end
		end
	end
end

-- Every step, not throttled: a due cell is at most one step late, and an idle
-- step is one comparison. Called through the table so the probe can time it.
core.register_globalstep(function() L.step() end)

-- ---- The restore at load -----------------------------------------------------------

-- Every demonic lava node not in the live set goes back to air when its block
-- is activated (section 4.5).
core.register_lbm({
	label = "Demonic lava outside the live set back to air",
	name = "grug_nether:demonic_lava_sweep",
	nodenames = {NODE},
	run_at_every_load = true,
	bulk_action = function(pos_list)
		local stale = {}
		for _, pos in ipairs(pos_list) do
			if not live[hash(pos.x, pos.y, pos.z)] then stale[#stale + 1] = pos end
		end
		if #stale > 0 then
			core.bulk_swap_node(stale, AIR_NODE)
			L.swept = L.swept + #stale
		end
	end,
})

-- ---- The height grid ---------------------------------------------------------------

-- heights[x][z] for the columns of the box from name_at(x, y, z): scanning
-- down from the top, the first walkable node is the floor; a liquid or lava
-- first (the lake) means no floor; air, demonic lava and other nodes a body
-- passes (a torch) are looked through.
function L.scan_heights(minp, maxp, name_at)
	local nodes = core.registered_nodes
	local heights = {}
	for x = minp.x, maxp.x do
		local column = {}
		for z = minp.z, maxp.z do
			for y = maxp.y, minp.y, -1 do
				local name = name_at(x, y, z)
				if name ~= "air" and name ~= NODE then
					local def = nodes[name]
					if not def then break end
					if def.walkable ~= false then
						column[z] = y
						break
					end
					local groups = def.groups or {}
					if (groups.lava or 0) > 0 or (groups.liquid or 0) > 0 or
							(def.liquidtype and def.liquidtype ~= "none") then
						break
					end
				end
			end
		end
		heights[x] = column
	end
	return heights
end

-- The height grid of a box read from the map (one VoxelManip read; it loads
-- saved blocks from disk).
function L.read_heights(minp, maxp)
	minp, maxp = box_of(minp, maxp)
	local vm = core.get_voxel_manip()
	local e1, e2 = vm:read_from_map(minp, maxp)
	local area = VoxelArea:new({MinEdge = e1, MaxEdge = e2})
	local data = vm:get_data()
	local names = {}
	return L.scan_heights(minp, maxp, function(x, y, z)
		local cid = data[area:index(x, y, z)]
		local name = names[cid]
		if not name then
			name = core.get_name_from_content_id(cid)
			names[cid] = name
		end
		return name
	end)
end
