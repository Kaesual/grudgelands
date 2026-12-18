grug_quests = {}
local path = core.get_modpath(core.get_current_modname())
dofile(path .. "/registry.lua")
dofile(path .. "/state.lua")
dofile(path .. "/labels.lua")
dofile(path .. "/npc.lua")
dofile(path .. "/npcs.lua")
dofile(path .. "/use.lua")
dofile(path .. "/validate.lua")
dofile(path .. "/loader.lua")
-- The quest log is part of the map window since Round 44 (grug_map
-- quest_box.lua).
dofile(path .. "/hud.lua")
-- The character's next story quest (Round 91.1; the Nether portal's line).
grug_quests.story = dofile(path .. "/story.lua")
core.register_on_mods_loaded(function()
	grug_quests.resolve_npc_factions()
	grug_quests.bind_role_givers()
	grug_quests.validate_quest_data()
	grug_quests.validate_registry()
end)
