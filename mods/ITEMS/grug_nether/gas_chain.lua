-- The Nether's gas clouds, the engine-free part (Round 90 HAZARD; plain Lua
-- 5.1, loaded by gas.lua and by tools/r90_hazard/portable_test.lua). The
-- start was the hazard prototype's gas.lua (tools/r90_proto_hazard), reshaped
-- for a cloud set that the layout fills one cloud at a time.
--
-- A cloud is a sphere {x, y, z, r} under an id the caller chooses (a number
-- or a string). Two clouds are LINKED when their spheres come within LINK
-- nodes of each other. Fire reaching a cloud ignites it; a burning cloud
-- bursts once (the caller hurts every player inside it, no creature: the user's
-- ruling 13; nothing is written to the terrain) and lights each linked cloud HOP seconds later.
--
-- THE BOUND, and why a chain ends: a cloud bursts at most once per chain. It
-- is `queued` while a burst of it is pending and spent from its burst until
-- REGROW seconds later, and REGROW is longer than any chain lasts, so a chain
-- is a breadth-first walk of the link graph that visits each cloud at most
-- once. On top of that a chain schedules at most MAX_CHAIN bursts in all, its
-- first one included, so a field of linked clouds still gets a bounded burst:
-- a chain lasts at most (MAX_CHAIN - 1) * HOP seconds (9.3 s), under REGROW
-- (30 s; the fixture checks it). Since Round 91 (PLACES) a cloud may grow back
-- sooner (its own `regrow`, a Sulphur Geysers' vent), so the chain also keeps
-- its own record (`seen`): it never schedules a cloud twice.
--
-- Lookups go through a hash of CELL-node cells, so adding a cloud, finding the
-- clouds at a point and the ones near a player cost a few cells, not the
-- whole set. A cloud's radius is at most MAX_RADIUS.
local M = {}

M.HOP = 0.3
M.MAX_CHAIN = 32
M.REGROW = 30
M.LINK = 1
M.MAX_RADIUS = 8
M.CELL = 16

local floor = math.floor

function M.new()
	return {clouds = {}, cells = {}, pending = {}, count = 0}
end

local function cell_key(cx, cy, cz)
	return cx .. "," .. cy .. "," .. cz
end

local function cell_of(v)
	return floor(v / M.CELL)
end

-- Calls fn(list) for every cell list overlapping the box centre +- reach.
local function each_cell(state, x, y, z, reach, fn)
	for cz = cell_of(z - reach), cell_of(z + reach) do
		for cy = cell_of(y - reach), cell_of(y + reach) do
			for cx = cell_of(x - reach), cell_of(x + reach) do
				local list = state.cells[cell_key(cx, cy, cz)]
				if list then fn(list) end
			end
		end
	end
end

-- Ids compare by their text, so mixed numbers and strings sort too.
local function by_id(a, b)
	return tostring(a.id) < tostring(b.id)
end

function M.linked(a, b, link)
	local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
	local reach = a.r + b.r + (link or M.LINK)
	return dx * dx + dy * dy + dz * dz <= reach * reach
end

-- Whether a cloud is valid input: finite numbers, 0 < r <= MAX_RADIUS.
function M.valid(cloud)
	if type(cloud) ~= "table" then return false end
	for _, k in ipairs({"x", "y", "z", "r"}) do
		local v = cloud[k]
		if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
			return false
		end
	end
	return cloud.r > 0 and cloud.r <= M.MAX_RADIUS
end

function M.remove(state, id)
	local cloud = state.clouds[id]
	if not cloud then return false end
	for other in pairs(cloud.links) do
		local o = state.clouds[other]
		if o then o.links[id] = nil end
	end
	local list = state.cells[cloud.cell]
	for index = #list, 1, -1 do
		if list[index] == cloud then table.remove(list, index) end
	end
	if #list == 0 then state.cells[cloud.cell] = nil end
	for index = #state.pending, 1, -1 do
		if state.pending[index].cloud == cloud then table.remove(state.pending, index) end
	end
	state.clouds[id] = nil
	state.count = state.count - 1
	return true
end

-- Adds (or replaces) cloud `id`; false for an invalid cloud. `c.regrow` (Round 91 PLACES:
-- a Sulphur Geysers' vent, on its place's clock, grug_nether places.lua) is the cloud's own
-- time to grow back, at least MIN_REGROW, else REGROW.
M.MIN_REGROW = 2
function M.add(state, id, c)
	if id == nil or not M.valid(c) then return false end
	M.remove(state, id)
	local regrow = tonumber(c.regrow)
	local cloud = {id = id, x = c.x, y = c.y, z = c.z, r = c.r,
		regrow = regrow and regrow >= M.MIN_REGROW and regrow or nil,
		spent_until = -math.huge, queued = false, links = {}}
	cloud.cell = cell_key(cell_of(c.x), cell_of(c.y), cell_of(c.z))
	each_cell(state, c.x, c.y, c.z, c.r + M.MAX_RADIUS + M.LINK, function(list)
		for _, other in ipairs(list) do
			if M.linked(cloud, other) then
				cloud.links[other.id] = true
				other.links[id] = true
			end
		end
	end)
	local list = state.cells[cloud.cell]
	if not list then
		list = {}
		state.cells[cloud.cell] = list
	end
	list[#list + 1] = cloud
	state.clouds[id] = cloud
	state.count = state.count + 1
	return true
end

function M.clear(state)
	state.clouds, state.cells, state.pending, state.count = {}, {}, {}, 0
end

function M.ready(cloud, now)
	return not cloud.queued and cloud.spent_until <= now
end

-- Whether pos lies within `margin` nodes of the cloud's sphere.
function M.contains(cloud, pos, margin)
	local dx, dy, dz = pos.x - cloud.x, pos.y - cloud.y, pos.z - cloud.z
	local reach = cloud.r + (margin or 0)
	return dx * dx + dy * dy + dz * dz <= reach * reach
end

-- The clouds whose sphere, widened by `margin`, holds pos; sorted by id.
function M.clouds_at(state, pos, margin)
	margin = margin or 0
	local result = {}
	each_cell(state, pos.x, pos.y, pos.z, M.MAX_RADIUS + margin, function(list)
		for _, cloud in ipairs(list) do
			if M.contains(cloud, pos, margin) then result[#result + 1] = cloud end
		end
	end)
	table.sort(result, by_id)
	return result
end

-- At most `limit` clouds whose centre lies within `radius` of pos, nearest
-- first (ties by id).
function M.near(state, pos, radius, limit)
	local found = {}
	each_cell(state, pos.x, pos.y, pos.z, radius, function(list)
		for _, cloud in ipairs(list) do
			local dx, dy, dz = cloud.x - pos.x, cloud.y - pos.y, cloud.z - pos.z
			local d = dx * dx + dy * dy + dz * dz
			if d <= radius * radius then found[#found + 1] = {cloud = cloud, d = d} end
		end
	end)
	table.sort(found, function(a, b)
		if a.d ~= b.d then return a.d < b.d end
		return tostring(a.cloud.id) < tostring(b.cloud.id)
	end)
	local result = {}
	for index = 1, math.min(limit, #found) do result[index] = found[index].cloud end
	return result
end

-- Fire reaches cloud `id` at `now`: starts a chain unless the cloud is spent
-- or already burning. Returns the chain or nil. `scheduled` counts every
-- cloud the chain ever put into the pending list, its first one included.
function M.ignite(state, id, now)
	local cloud = state.clouds[id]
	if not cloud or not M.ready(cloud, now) then return nil end
	-- (`seen`: every cloud the chain scheduled; it bursts once per chain by this record,
	-- whatever a cloud's own regrow, Round 91 PLACES)
	local chain = {bursts = 0, scheduled = 1, started = now, seen = {[id] = true}}
	cloud.queued = true
	state.pending[#state.pending + 1] = {t = now, cloud = cloud, chain = chain}
	return chain
end

-- Every burst due at `now`, in due order (ties by id), each {cloud, chain, t}.
-- A burst schedules its ready neighbours HOP later while its chain has
-- scheduled fewer than MAX_CHAIN clouds.
function M.step(state, now)
	local bursts = {}
	while true do
		local best, best_index
		for index = 1, #state.pending do
			local p = state.pending[index]
			if p.t <= now + 1e-9 and (not best or p.t < best.t or
					(p.t == best.t and tostring(p.cloud.id) < tostring(best.cloud.id))) then
				best, best_index = p, index
			end
		end
		if not best then break end
		table.remove(state.pending, best_index)
		local cloud, chain = best.cloud, best.chain
		cloud.queued = false
		cloud.spent_until = best.t + (cloud.regrow or M.REGROW)
		chain.bursts = chain.bursts + 1
		bursts[#bursts + 1] = {cloud = cloud, chain = chain, t = best.t}
		local neighbours = {}
		for other in pairs(cloud.links) do neighbours[#neighbours + 1] = state.clouds[other] end
		table.sort(neighbours, by_id)
		for _, other in ipairs(neighbours) do
			if chain.scheduled < M.MAX_CHAIN and M.ready(other, best.t) and not chain.seen[other.id] then
				other.queued = true
				chain.seen[other.id] = true
				chain.scheduled = chain.scheduled + 1
				state.pending[#state.pending + 1] = {t = best.t + M.HOP, cloud = other, chain = chain}
			end
		end
	end
	return bursts
end

function M.busy(state)
	return #state.pending > 0
end

return M
