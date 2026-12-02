-- The Nether as one zone (Round 90, plan section 3.2): the one answer to "is
-- this position in the Nether, and in which place of it". Every rule asks
-- here; nobody compares y on their own. Pure: no `core` call, so the mapgen
-- environment and fixtures can load the file as it is.
--
-- The band is counted in map chunks (80 nodes, borders at y = 80k - 32): the
-- border chunk of indestructible rock on top, the levels below it.
--
-- What the zone switches (lane ZONE; each rule asks place_at or in_band_y):
-- the PvP flag and the hall's peace for both factions (grug_pvp rules.lua
-- R.zone_answers), no digging and no placing but a torch (grug_core
-- protection.lua, placement.lua), no mount but a boat (grug_mounts
-- entity.lua nether_refusal), no ordinary spawn row and no depth arrival
-- (grug_mobs spawn_policy.lua, spawn_abms.lua, depth_pulse.lua), both maps
-- blank and no party arrow across the border (grug_map minimap.lua,
-- window.lua, providers.lua, location.lua), the Miner's Guild's T6 band
-- (grug_guild effect.lua).
local M = {}

-- The border chunk's top and bottom node, and a level's height.
M.TOP_Y = -4993
M.BORDER_BOTTOM_Y = -5072
M.LEVEL_HEIGHT = 2880

-- The places' names for players (plan section 3.6: working names until the
-- user confirms them): the location line, the banner and the map window.
M.NAMES = {nether = "The Nether", border = "The Nether", hall = "Arrival Hall"}

local floor = math.floor

-- The lowest node of level `n` (1 = the first level, down to -7952).
function M.level_bottom(n)
	return M.BORDER_BOTTOM_Y - n * M.LEVEL_HEIGHT
end

-- Whether node row `y` (a whole number) lies in the band, the border chunk
-- included: for rules that know only a y (an ABM's range, a depth band).
function M.in_band_y(y)
	return y <= M.TOP_Y
end

-- The arrival hall's box {min = pos, max = pos} (inclusive node bounds), set
-- by the layout's owner once per Nether record; nil until then.
local hall

function M.set_hall(box)
	hall = box
end

function M.hall()
	return hall
end

-- nil above the band, "border" in the border chunk, "hall" inside the
-- arrival hall's box, "nether" everywhere else below the border. `pos` may
-- be a float position (a player's feet): each coordinate is rounded half up
-- (floor(v + 0.5)), so feet on a floor's top (floor row + 0.5) stand in the
-- row above the floor. This is not the engine's rounding (vector.round and
-- math.round round half away from zero) and differs from it only at exact
-- halves below zero: y = -4992.5 itself is outside the band (nil). The rule
-- for every caller: pass the raw position, never vector.round it first; the
-- hall box reaches below its floor (min.y = hall.y - 5, the height field's
-- lowest row), so feet anywhere on the hall's uneven floor are inside it.
function M.place_at(pos)
	local y = floor(pos.y + 0.5)
	if y > M.TOP_Y then
		return nil
	end
	if y >= M.BORDER_BOTTOM_Y then
		return "border"
	end
	if hall then
		local x, z = floor(pos.x + 0.5), floor(pos.z + 0.5)
		local lo, hi = hall.min, hall.max
		if x >= lo.x and x <= hi.x and y >= lo.y and y <= hi.y and
				z >= lo.z and z <= hi.z then
			return "hall"
		end
	end
	return "nether"
end

return M
