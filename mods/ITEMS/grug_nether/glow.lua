-- The Nether's glowing rock (Round 90 GEN2, the user's ruling 18 of 2026-12-01: the
-- Nether is not wholly black; sparse, faint lights in walls, roofs and floors show a
-- room's shape, darkness still prevails). The generator sets it here and there in the rock
-- beside a cavern's or a way's air (grug_mapgen/nether/raster.lua R.glow_cells) and writes
-- its light itself (R.light: a second source beside the lava). Like brimstone it is solid,
-- never dug, never blown up, drops nothing and is no ground content (rock.lua).
--
-- A glowing node in the floor hurts a player standing on it, never a creature (the same
-- players-only rule as the gas since the user's ruling 13): once a second, on the
-- per-player visit (grug_core.register_player_pass, as gas.lua's look pass), the node under
-- the feet; GLOW_PERCENT of the player's maximum health (a "set_hp" with GLOW_TYPE, hazard
-- damage that names nobody, so a kill an enemy prepared stays the enemy's; the client shows
-- its hurt flash as for any loss of health). A player who steps off loses that once;
-- standing on it, a pool lasts 20 s. The generator keeps it out of the floors where people
-- must pass or wait (the arrival hall, a way's mouth, a stairwell, a bridge, a place or a
-- creature's spot); the altar hall's plateau holds a few by the user's ruling (Round 91: the
-- crown read light 0), none where the path meets the rim or beside the altar
-- (grug_mapgen nether/raster.lua arena_glow). Creatures take nothing: the node has no damage_per_second (mobs_redo
-- hurts a mob only in such a node) and the visit walks players only.
local G = {}
grug_nether.glow = G

G.NODE = "grug_nether:glowing_brimstone"
-- The user's pick (2026-12-01): 8, a torch gives 12 and the lava 13; a node of 8 shows its
-- face at about half of full brightness and lights its neighbours at 7, 6, ... 1 (decode
-- table, src/light.cpp). The one constant is the generator's, beside its density
-- (grug_mapgen nether/layout.lua N.GLOW_LIGHT; a pure file, read here before grug_mapgen
-- loads).
G.LIGHT = dofile(core.get_modpath("grug_mapgen") .. "/nether/layout.lua").GLOW_LIGHT
G.PERCENT = 5
G.TYPE = "grug_nether:glow"
G.PERIOD = 1

core.register_node(G.NODE, {
	description = "Glowing Brimstone",
	tiles = {{name = "grug_nether_glowing_brimstone_breccia.png", align_style = "world", scale = 16}},
	light_source = G.LIGHT,
	is_ground_content = false,
	diggable = false,
	drop = "",
	on_blast = function() end,
	groups = {not_in_creative_inventory = 1},
	sounds = default.node_sound_stone_defaults(),
})

grug_core.register_hazard_damage(G.TYPE)
grug_core.register_death_cause(G.TYPE, "glow", {
	"%s stood too long on the burning rock.",
	"%s did not step off the glowing stone.",
})

-- The node a body stands on (pos: the feet, as get_pos gives them): the node holding the
-- point 0.1 below the feet (the engine probes 0.1 above them for the liquid a body is in,
-- localplayer.cpp). Feet resting on a node's top at N + 0.5, or a hair under or over it,
-- read node N; feet 0.1 or more above it (a jump, a fall) read the air over it.
function G.under(pos)
	return {x = math.floor(pos.x + 0.5), y = math.floor(pos.y + 0.4), z = math.floor(pos.z + 0.5)}
end

local place_at = grug_core.nether.place_at
local pool_share = grug_nether.gas.pool_share

-- One visit (`elapsed`: the game time since the pass last visited the player,
-- grug_core.register_player_pass): the player standing on glowing rock loses the pool
-- share of G.PERCENT for each whole tick of that time, `elapsed` rounded to whole periods
-- as grug_core environment_damage.lua does (one at steady steps whatever the slot's
-- jitter, so the hit never wobbles), at most G.CAP_TICKS of them (after a server stall the
-- visit cannot know how long before it the player stepped on). Returns the damage dealt
-- (for the fixture). Its own pass rather than a step of gas.lua's look pass: that pass
-- returns early where no cloud is (most of the band) and belongs to the gas; a pass costs
-- one visit per player a second, spread over the slots.
G.CAP_TICKS = 2
function G.visit(player, elapsed)
	local ticks = math.min(G.CAP_TICKS, math.floor((tonumber(elapsed) or G.PERIOD) / G.PERIOD + 0.5))
	if ticks < 1 then return 0 end
	local pos = player:get_pos()
	if not pos or not place_at(pos) then return 0 end
	local node = core.get_node_or_nil(G.under(pos))
	if not node or node.name ~= G.NODE then return 0 end
	local hp = player:get_hp()
	if hp <= 0 then return 0 end
	local share = pool_share(player:get_properties().hp_max, G.PERCENT) * ticks
	player:set_hp(math.max(0, hp - share), {type = "set_hp", from = "mod", custom_type = G.TYPE})
	return share
end

grug_core.register_player_pass(G.PERIOD, G.visit)
