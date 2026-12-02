-- The Sulphur Geysers' clock (Round 91 PLACES; the POI design §1, the user's ruling 13: gas
-- hurts players only, the geysers are a dodge task). A geyser's vents are gas clouds of the
-- layout (placements.gas with `poi`, `phase`, `period`; grug_mapgen main.lua adds them with
-- their own regrow, a period less one second, gas_chain.lua): while a player is within
-- RANGE of the place (and DY up or down), each vent's cloud bursts once a period at its phase
-- (gas.ignite_at at its centre: the burst, its damage and the torches it throws down are
-- gas.lua's), and WARN seconds before, six motes rise over the vent. A torch still sets a
-- cloud off out of turn. One step every STEP seconds while a place is active, nothing else.
-- No saved state.
local P = grug_nether.places

P.GEYSER_RANGE, P.GEYSER_DY, P.WARN, P.STEP = 48, 20, 1.5, 0.1

-- A geyser vent's burst count at time t (seconds): it bursts whenever this rises.
function P.burst_index(t, period, phase)
	return math.floor(t / period - phase)
end
-- The time of burst number k.
function P.burst_time(k, period, phase)
	return (k + phase) * period
end

-- A geyser's warning: six motes rising over its vent for WARN seconds (public).
grug_core.particles.register("nether_vent_warn", {{kind = "spawner", n = 6, time = 1, at = "target",
	color = "#e8d050", mote = true, blend = "add", glow = 10, shape = {"box", {-0.3, 0, -0.3}, {0.3, 0.2, 0.3}},
	vel = {{-0.05, 1.2, -0.05}, {0.05, 1.8, 0.05}}, exp = {1, 1.4}, size = {6, 9}}})

local geysers = {}   -- {poi, period, vents = {{x, y, z, phase, k, warned}}}
P.geysers = geysers
local active, active_list = {}, {}
local function activate(g, until_)
	if not active[g] then active_list[#active_list + 1] = g end
	active[g] = until_
end
local elapsed = 0
core.register_globalstep(function(dtime)
	if #active_list == 0 then return end
	elapsed = elapsed + dtime
	if elapsed < P.STEP then return end
	elapsed = 0
	local t = core.get_us_time() / 1e6
	for i = #active_list, 1, -1 do
		local g = active_list[i]
		if t > active[g] then
			active[g] = nil
			table.remove(active_list, i)
			for _, v in ipairs(g.vents) do v.k, v.warned = nil, nil end
		else
			for _, v in ipairs(g.vents) do
				local k = P.burst_index(t, g.period, v.phase)
				if v.k == nil then
					v.k = k
				elseif k > v.k then
					v.k = k
					grug_nether.gas.ignite_at({x = v.x, y = v.y, z = v.z})
				end
				local due = P.burst_time(v.k + 1, g.period, v.phase)
				if due - t <= P.WARN and v.warned ~= v.k + 1 then
					v.warned = v.k + 1
					grug_core.particles.play("nether_vent_warn", {target = {x = v.x, y = v.y - 1.4, z = v.z}})
				end
			end
		end
	end
end)

P.passes[#P.passes + 1] = function(_, pos)
	local t = core.get_us_time() / 1e6
	for _, g in ipairs(geysers) do
		local q = g.poi.pos
		if math.abs(q.x - pos.x) <= P.GEYSER_RANGE and math.abs(q.z - pos.z) <= P.GEYSER_RANGE and
				math.abs(q.y - pos.y) <= P.GEYSER_DY then
			activate(g, t + 3)
		end
	end
end

P.on_layout[#P.on_layout + 1] = function(N)
	local vents_of = {}
	for _, gs in ipairs(N.placements.gas or {}) do
		if gs.poi then
			vents_of[gs.poi] = vents_of[gs.poi] or {}
			table.insert(vents_of[gs.poi], {x = gs.pos.x, y = gs.pos.y, z = gs.pos.z, phase = gs.phase or 0,
				period = gs.period})
		end
	end
	for _, poi in ipairs(N.placements.pois or {}) do
		if poi.kind == "geysers" and vents_of[poi.id] then
			geysers[#geysers + 1] = {poi = poi, period = poi.period or vents_of[poi.id][1].period or 8,
				vents = vents_of[poi.id]}
		end
	end
end
