-- The torch rule (Round 90 HAZARD; the user's rulings: the ordinary torch is
-- a player's light in the Nether, no limit per player, a reset clears them;
-- 2026-11-29: "everyone may place and remove torches, no matter who placed
-- them").
--
-- In the band core.is_protected refuses everyone (lane ZONE, protection.lua)
-- except a torch being placed through placement.lua's seam and what a world
-- exception allows. This file's exception allows the dig of any torch in the
-- band (group `torch`), the arrival hall included, to any player; the digger
-- gets it as an ordinary dig gives it. It returns nil for every other cell, so
-- ZONE's rule and hint ("only torches can be placed") answer there. Nothing is
-- recorded: a torch is a node in the band's map blocks, which the platform's
-- delete takes at a Nether reset.
local T = {}
grug_nether.torch = T

local place_at = grug_core.nether.place_at

local function is_torch(name)
	return core.get_item_group(name, "torch") > 0
end

-- The world exception (grug_core.register_world_exception): true for a torch
-- in the band, nil for anything else.
function T.rule(pos)
	if not place_at(pos) then return nil end
	local node = core.get_node_or_nil(pos)
	if not node or not is_torch(node.name) then return nil end
	return true
end
grug_nether.torch_rule = T.rule
grug_core.register_world_exception(T.rule)

-- A mob's script removes a torch in the band. true when it removed one.
function grug_nether.remove_torch(pos)
	if not T.rule(pos) then return false end
	core.remove_node(pos)
	return true
end

-- A new flame lights the gas it stands in.
core.register_on_placenode(function(pos, newnode)
	if is_torch(newnode.name) and place_at(pos) then
		grug_nether.gas.ignite_at(pos)
	end
end)
