-- The Nether's nodes (Round 90). One file per owner so the round's lanes do
-- not meet: rock.lua (brimstone, the border rock), hazards.lua (Nether lava,
-- poison water and what else hurts down there), glow.lua (the glowing rock, GEN2),
-- tithe_altar.lua (the Tithe Altar's node, Round 91 ALTAR; grug_mobs gives it its use).
-- place_nodes.lua, places.lua and place_*.lua (the places of interest, Round 91 PLACES).
grug_nether = {}
local modpath = core.get_modpath("grug_nether")
dofile(modpath .. "/rock.lua")
dofile(modpath .. "/hazards.lua")
dofile(modpath .. "/gas.lua")
dofile(modpath .. "/torch.lua")
dofile(modpath .. "/demonic_lava.lua")
dofile(modpath .. "/glow.lua")
dofile(modpath .. "/tithe_altar.lua")
dofile(modpath .. "/place_nodes.lua")
dofile(modpath .. "/places.lua")
dofile(modpath .. "/place_boons.lua")
dofile(modpath .. "/place_geysers.lua")
dofile(modpath .. "/place_embers.lua")
