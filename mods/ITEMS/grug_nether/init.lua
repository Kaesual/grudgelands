-- The Nether's nodes (Round 90). One file per owner so the round's lanes do
-- not meet: rock.lua (brimstone, the border rock), hazards.lua (Nether lava,
-- poison water and what else hurts down there), glow.lua (the glowing rock, GEN2).
grug_nether = {}
local modpath = core.get_modpath("grug_nether")
dofile(modpath .. "/rock.lua")
dofile(modpath .. "/hazards.lua")
dofile(modpath .. "/gas.lua")
dofile(modpath .. "/torch.lua")
dofile(modpath .. "/glow.lua")
