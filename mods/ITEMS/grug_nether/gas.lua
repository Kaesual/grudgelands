-- The Nether's gas clouds (Round 90 HAZARD, plan section 4; the hazard
-- prototype tools/r90_proto_hazard measured the chain). The chain logic is
-- gas_chain.lua; this file holds the set, the engine side and the look.
--
-- The interface (the layout's owner fills it once per start; GEN, round90
-- plan section 7). Clouds are no saved state: the set lives in memory and the
-- layout puts it back at every start, so a Nether reset needs no stored clear.
--   grug_nether.gas.add(id, {x, y, z, r}) -> true | false
--       adds or replaces cloud `id` (a number or a string), a sphere of
--       radius 0 < r <= gas.MAX_RADIUS (8) round the centre; false for
--       invalid input (nothing is added).
--   grug_nether.gas.remove(id) -> true | false
--   grug_nether.gas.clear()         every cloud gone (a new layout's start)
--   grug_nether.gas.count() -> n
--   grug_nether.gas.ignite_at(pos) -> clouds lit
--       fire at pos: lights every ready cloud within reach of pos (the
--       sphere widened by REACH). The seam for any fire a later change adds
--       (a fire ability's impact, the boss's scripted lava, a mob's blast).
--   grug_nether.gas.clouds_at(pos) -> list of {id, x, y, z, r}
--
-- What lights a cloud: a torch placed within reach (torch.lua calls
-- ignite_at), and fire standing beside it, a torch or lava within reach of a
-- ready cloud near a player (the look pass below asks once per FIRE_CHECK
-- seconds per cloud): a cloud beside a lava fall therefore bursts again each
-- time it has grown back, a rhythm a group can time. No fire ability lights
-- one in this version: the abilities have no impact event to hang it on
-- (grug_abilities kits_mage.lua), and ignite_at is the seam for one.
--
-- A burst hurts every player inside the sphere by BURST_PERCENT of its
-- maximum health (a "set_hp" with GAS_TYPE, which names nobody, so the kill
-- of a player an enemy brought low stays the enemy's) and no creature (the
-- user's ruling 13 after the first test: gas is something players dodge, not
-- a weapon against the creatures), and changes no terrain. Its one node
-- change (the user's proposal, Round 90): every torch within the fire check's reach of
-- the cloud (the cube of half-size ceil(r + REACH) round the centre, larger
-- than the sphere, so no torch that would light the cloud again survives)
-- comes off and lies there as the item a dig gives. A placed torch is no
-- terrain; it goes through grug_nether.remove_torch, which asks nothing but
-- "a torch in the band". Lava beside a cloud stays and keeps its rhythm. The
-- work: one find_nodes_in_area over that cube (at most 19^3 nodes at r 8),
-- and at most DROP_SINGLES + one per kind of torch item entities a burst
-- beyond full stacks, however many torches fall.
--
-- PARTICLES (AGENTS.md "Performance"). Every effect goes through
-- grug_core.particles (spawners of at most 1 s). A cloud's idle look is one
-- spawner a LOOK_PERIOD of IDLE_COUNT motes living up to 3 s: about
-- 3 * IDLE_COUNT = 6 alive per cloud (the client spreads a spawner's motes
-- over its second, so four spawners can overlap: at most 8). The look pass shows each player in the
-- Nether, on its own visit (the 1 s player pass), the LOOK_LIMIT nearest ready
-- clouds within LOOK_RADIUS, to that player alone (frame.viewer): a player
-- near a cloud sees it within a second however many others are in the
-- Nether, and a client holds about 6 * LOOK_LIMIT = 72 idle motes, at most 96.
-- Server-wide that is at most LOOK_LIMIT one-player spawners a second per
-- player in the Nether; a visit costs one nearest-cloud lookup and never
-- walks all players or all clouds. A burst is public: 10 particles of 0.6 s;
-- a chain bursts one cloud each HOP at most per front, so a chain's flashes
-- add a few dozen.
local chain = dofile(core.get_modpath("grug_nether") .. "/gas_chain.lua")

local G = {}
grug_nether.gas = G
grug_nether.gas_chain = chain

G.MAX_RADIUS = chain.MAX_RADIUS
G.BURST_PERCENT = 25
G.GAS_TYPE = "grug_nether:gas"
-- A fire this far outside a cloud's sphere still lights it.
G.REACH = 1
G.LOOK_PERIOD = 1
G.LOOK_RADIUS = 32
G.LOOK_LIMIT = 12
G.IDLE_COUNT = 2
G.FIRE_CHECK = 5
-- The torches one burst drops where they stood; the rest lie as one stack per
-- kind of torch item (split at the item's stack_max) at the last one's place.
-- So a burst leaves at most DROP_SINGLES entities plus one per kind beyond full
-- stacks: two kinds today (the ordinary and the Anthracite torch), at most 5.
G.DROP_SINGLES = 3

local state = chain.new()
G.state = state

grug_core.register_hazard_damage(G.GAS_TYPE)
grug_core.register_death_cause(G.GAS_TYPE, "gas", {
	"%s breathed in a burning cloud.",
	"%s was caught when the gas went up.",
})

local function now()
	return core.get_us_time() / 1e6
end

function G.add(id, cloud)
	return chain.add(state, id, cloud)
end

function G.remove(id)
	return chain.remove(state, id)
end

function G.clear()
	chain.clear(state)
end

function G.count()
	return state.count
end

function G.clouds_at(pos)
	local result = {}
	for _, c in ipairs(chain.clouds_at(state, pos, 0)) do
		result[#result + 1] = {id = c.id, x = c.x, y = c.y, z = c.z, r = c.r}
	end
	return result
end

function G.ignite_at(pos)
	local lit, t = 0, now()
	for _, c in ipairs(chain.clouds_at(state, pos, G.REACH)) do
		if chain.ignite(state, c.id, t) then lit = lit + 1 end
	end
	return lit
end

-- ---- Look ---------------------------------------------------------------------

local register = grug_core.particles.register
-- Idle: a few slow, faintly glowing yellow-green motes inside the sphere.
register("nether_gas_idle", function(frame)
	local r = (frame.reach or 2) * 0.7
	return {{kind = "spawner", n = G.IDLE_COUNT, time = 1, at = "target", color = "#b8c440",
		mote = true, shape = {"box", {-r, -r * 0.6, -r}, {r, r * 0.6, r}},
		vel = {{-0.15, -0.05, -0.15}, {0.15, 0.12, 0.15}}, exp = {2.5, 3},
		size = {10, 16}, glow = 3}}
end, {reach = 2.5})
-- The burst: an orange flash outward to the sphere's edge.
register("nether_gas_burst", function(frame)
	return {{kind = "single", n = 10, at = "target", color = "#ff9a30", mote = true,
		blend = "add", shape = {"sphere", {0, 0, 0}, 0.4, false}, radial = "reach",
		exp = {0.6, 0.6}, size = {8, 12}, glow = 14}}
end, {reach = 2.5})

-- ---- Bursts -------------------------------------------------------------------

local function pool_share(hp_max, percent)
	hp_max = tonumber(hp_max) or 0
	if hp_max <= 0 then return 0 end
	return math.max(1, math.ceil(hp_max * percent / 100))
end
G.pool_share = pool_share

-- The cube within which fire lights a cloud (the fire check below and the
-- torches a burst throws down): its half-size round the centre's node, one
-- integer centre for both, so the two volumes are the same by construction
-- (a float centre on a negative exact half would otherwise round one way here
-- and the other way in the engine's find_node_near, util/numeric.h
-- doubleToInt).
local function fire_reach(cloud)
	return math.ceil(cloud.r + G.REACH)
end
G.fire_reach = fire_reach

local function fire_cell(cloud)
	return {x = math.floor(cloud.x + 0.5), y = math.floor(cloud.y + 0.5),
		z = math.floor(cloud.z + 0.5)}
end
G.fire_cell = fire_cell

local TORCHES = {"group:torch"}

-- Every torch within the cloud's fire reach comes off and drops as the item a
-- dig gives (DROP_SINGLES where they stood, the rest one stack per kind).
-- Returns the number of torches taken.
function G.drop_torches(cloud)
	local h, c = fire_reach(cloud), fire_cell(cloud)
	local positions = core.find_nodes_in_area(
		{x = c.x - h, y = c.y - h, z = c.z - h}, {x = c.x + h, y = c.y + h, z = c.z + h},
		TORCHES)
	local taken, merged, last = 0, {}, nil
	for _, pos in ipairs(positions) do
		local node = core.get_node(pos)
		if grug_nether.remove_torch(pos) then
			taken = taken + 1
			for _, item in ipairs(core.get_node_drops(node, "")) do
				local stack = ItemStack(item)
				if taken <= G.DROP_SINGLES then
					core.add_item(pos, stack)
				else
					local name = stack:get_name()
					merged[name] = (merged[name] or 0) + stack:get_count()
					last = pos
				end
			end
		end
	end
	if last then
		local names = {}
		for name in pairs(merged) do names[#names + 1] = name end
		table.sort(names)
		for _, name in ipairs(names) do
			local count = merged[name]
			local max = ItemStack(name):get_stack_max()
			while count > 0 do
				local n = math.min(count, max)
				core.add_item(last, ItemStack(name .. " " .. n))
				count = count - n
			end
		end
	end
	return taken
end

-- The burst of one cloud: its flash, its damage and the torches it throws
-- down. Returns the hits (for the probe's log).
function G.burst(cloud)
	local centre = {x = cloud.x, y = cloud.y, z = cloud.z}
	grug_core.particles.play("nether_gas_burst", {target = centre, reach = cloud.r})
	G.drop_torches(cloud)
	local hits = {}
	for _, obj in ipairs(core.get_objects_inside_radius(centre, cloud.r)) do
		if obj:is_player() then
			local hp = obj:get_hp()
			if hp > 0 then
				local share = pool_share(obj:get_properties().hp_max, G.BURST_PERCENT)
				-- (Sulphur-cured, a Sulphur Geysers' boon, Round 91 PLACES: a burst costs half)
				if G.cured and G.cured(obj) then share = math.max(1, math.ceil(share / 2)) end
				obj:set_hp(math.max(0, hp - share),
					{type = "set_hp", from = "mod", custom_type = G.GAS_TYPE})
				hits[#hits + 1] = obj:get_player_name() .. "-" .. share
			end
		end
	end
	return hits
end

-- G.on_burst(cloud, chain, hits): the probe's log seam; nil in the game.
G.on_burst = nil
-- G.cured(player) -> true when a burst costs the player half (Round 91 PLACES: places.lua
-- sets it to its Sulphur-cured boon); nil: none.
G.cured = nil

-- Chains are stepped only while one runs: one comparison a step otherwise.
local STEP = 0.1
local elapsed = 0
core.register_globalstep(function(dtime)
	if not chain.busy(state) then
		elapsed = 0
		return
	end
	elapsed = elapsed + dtime
	if elapsed < STEP then return end
	elapsed = 0
	for _, b in ipairs(chain.step(state, now())) do
		local hits = G.burst(b.cloud)
		if G.on_burst then G.on_burst(b.cloud, b.chain, hits) end
	end
end)

-- ---- The look pass and fire beside a cloud ------------------------------------

local FIRE_NODES = {"group:igniter", "group:torch"}
local place_at = grug_core.nether.place_at

-- Whether fire stands within reach of the cloud: one find_node_near over the
-- cube round its sphere, at most once per FIRE_CHECK seconds a cloud.
local function fire_beside(cloud, t)
	if cloud.fire_checked and t - cloud.fire_checked < G.FIRE_CHECK then return false end
	cloud.fire_checked = t
	return core.find_node_near(fire_cell(cloud), fire_reach(cloud), FIRE_NODES, true) ~= nil
end

grug_core.register_player_pass(G.LOOK_PERIOD, function(player)
	if state.count == 0 then return end
	local pos = player:get_pos()
	if not pos or not place_at(pos) then return end
	local t = now()
	local name = player:get_player_name()
	for _, cloud in ipairs(chain.near(state, pos, G.LOOK_RADIUS, G.LOOK_LIMIT)) do
		if chain.ready(cloud, t) then
			if fire_beside(cloud, t) then
				chain.ignite(state, cloud.id, t)
			else
				grug_core.particles.play("nether_gas_idle", {viewer = name,
					target = {x = cloud.x, y = cloud.y, z = cloud.z}, reach = cloud.r})
			end
		end
	end
end)
