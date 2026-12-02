grug_core = {}

local modpath = core.get_modpath(core.get_current_modname())
dofile(modpath .. "/ui.lua")
dofile(modpath .. "/ui_rows.lua")
dofile(modpath .. "/ui_window.lua")
-- grug_core depends on grug_sounds (which depends on default), so this
-- replaces the old default prepend after its click styles were installed.
-- Explicit no_prepend forms opt in using UI.prepend themselves.
core.register_on_joinplayer(function(player)
	player:set_formspec_prepend(grug_core.ui.prepend(false))
end)

-- World migrations (Round 43): the step registry, then the world version's
-- start guard, before anything in this game reads or writes saved state (the
-- map-reset clears included). The mods that can load before grug_core write
-- no saved state at load (docs/technical/upgrade-contract.md).
dofile(modpath .. "/migrations.lua")
dofile(modpath .. "/world_version.lua")
-- The privilege cache (Round 81): grug_core.has_priv, which mobs.has_priv
-- and every per-step privilege test ask.
dofile(modpath .. "/privs.lua")
-- Join slots for per-player periodic passes (Round 81):
-- grug_core.register_player_pass.
dofile(modpath .. "/player_slots.lua")

-- Player-facing faction identity remains core-owned. World coordinates,
-- ownership, levels and anchors are installed later by the validated WP40
-- session; this module deliberately contains no fallback world geometry.
grug_core.factions = {
	accord = {
		id = "accord",
		name = "Accord",
		color = "#3f6fce",
		seat_race = "human",
	},
	throng = {
		id = "throng",
		name = "Throng",
		color = "#c41e3a",
		seat_race = "orc",
	},
}

grug_core.faction_ids = {"accord", "throng"}

function grug_core.opposing_faction(faction_id)
	return faction_id == "accord" and "throng" or "accord"
end

-- Resolved by grug_factions. Keeping the stub here preserves the acyclic
-- dependency: grug_core never depends on a player mod.
function grug_core.get_player_faction(name)
	return nil
end

-- Resolved by grug_classes through the same stub-override pattern.
function grug_core.get_player_race(name)
	return nil
end

-- The severe-error helper (Round 41): a [GRUG-SEVERE] log line and a red chat
-- message for an error the server survives. The mapgen environment loads the
-- same file; install_main relays its reports to chat.
grug_core.severe = dofile(modpath .. "/severe.lua")
grug_core.severe.install_main()
-- Text rules for untrusted input (Round 81): the cut of a raw form field
-- before any trim or event parse, and the UTF-8 byte-length rule the mail,
-- bridge and account cleaners share. Pure, no engine calls.
grug_core.text = dofile(modpath .. "/text.lua")
-- The bottom-centre HUD column. Pure data plus arithmetic, depends on
-- nothing, and every HUD writer in the game reads it.
dofile(modpath .. "/hud_layout.lua")
-- The shared screen flash line (skill errors, mining hints); reads hud_layout.
dofile(modpath .. "/flash.lua")
-- Player-facing item names for running text (quests, dialogue, tracker).
dofile(modpath .. "/item_names.lua")
-- The message feed above the status icon row and the level-up banner
-- (Round 28 ruling 20); reads hud_layout and the item names above.
dofile(modpath .. "/feed.lua")
dofile(modpath .. "/tag_carrier.lua")
-- The status icon registry (pure data), read by status.lua and combat_hud.lua.
dofile(modpath .. "/status_icons.lua")
dofile(modpath .. "/status.lua")
dofile(modpath .. "/atmosphere.lua")
-- After atmosphere.lua (it extends that preset table) and before
-- zone_authority.lua, which only installs a seam grug_mapgen fills in later.
dofile(modpath .. "/atmosphere_zones.lua")
dofile(modpath .. "/zone_authority.lua")
-- The mounted flight ceiling (y). grug_mounts clamps flying mounts to it and
-- full-world preparation sizes every tile's column from it, so it lives in the
-- mod both depend on (grug_mounts depends on grug_core, never the reverse).
grug_core.FLIGHT_CEILING = 600
-- The platform's map reset (upgrade contract): before every file and mod
-- that clears its map-bound state during its load, starts_preload.lua first.
dofile(modpath .. "/map_reset.lua")
-- The Nether (Round 90): the zone's one answer (pure, also loaded by the
-- mapgen environment) and its reset, the shape of the map reset.
grug_core.nether = dofile(modpath .. "/nether.lua")
dofile(modpath .. "/nether_reset.lua")
-- The deletion of a character (Round 83): the one list of every mod's
-- per-character clear. A listed mod without its clear stops the start.
grug_core.character_delete = dofile(modpath .. "/character_delete.lua")
core.register_on_mods_loaded(function()
	local missing = grug_core.character_delete.missing()
	if #missing > 0 then
		error("[grug_core] character_delete: no forget_character in " ..
			table.concat(missing, ", "), 0)
	end
end)
-- After zone_authority.lua: it reads grug_core.start_identities(), which that
-- file publishes. The request itself waits for register_on_mods_loaded.
dofile(modpath .. "/starts_preload.lua")
-- The settlement NPC socket registry. After zone_authority.lua only because
-- everything in grug_core is loaded in dependency order; it needs nothing
-- from it, and grug_mapgen fills it once the authority is installed.
dofile(modpath .. "/settlement_sockets.lua")
-- "May this player still use this NPC's window" (Round 81 GUARDS): every
-- settlement service window asks it; it reads the socket registry above.
dofile(modpath .. "/npc_window.lua")
dofile(modpath .. "/protection.lua")
-- The pointed node's on_rightclick for items with their own on_place.
dofile(modpath .. "/node_rightclick.lua")
dofile(modpath .. "/water_guard.lua")
dofile(modpath .. "/lava_guard.lua")
-- The one particle path and its effect catalogue (Round 40); every effect,
-- combat.lua's crit and absorb included, plays through it.
dofile(modpath .. "/particles.lua")
dofile(modpath .. "/particle_effects.lua")
dofile(modpath .. "/combat_debug.lua")
dofile(modpath .. "/combat_ray.lua")
-- The shield bubble (Round 89): its entity and grug_core.shield_bubble, which
-- combat.lua's absorb bookkeeping calls.
dofile(modpath .. "/shield_bubble.lua")
dofile(modpath .. "/combat.lua")
-- Knockback on players by weight class (Round 88); needs combat.lua's
-- knockback_pushes.
dofile(modpath .. "/knockback.lua")
-- The area helpers of the class rework (Round 52): ground anchor, area query,
-- group recipients, delayed impact. They read combat_ray and the particles
-- only when called.
dofile(modpath .. "/area.lua")
dofile(modpath .. "/homing.lua")
dofile(modpath .. "/combat_hud.lua")
dofile(modpath .. "/death_messages.lua")
dofile(modpath .. "/environment_damage.lua")
-- The placement rules (Round 72): in combat and around live bodies; the seam
-- round core.item_place_node and the falling node's landing.
dofile(modpath .. "/placement.lua")
-- After combat.lua: the aggregator reads grug_core.mono_time() (one clock for
-- every combat timer, see there). It is the ONLY writer of a player's
-- physics_override in the game -- grug_mobs, grug_abilities and grug_classes
-- all go through its named modifiers, root flag and exclusive hold
-- (skill_trees.md §3.9, rulings 11 and 26).
dofile(modpath .. "/movement.lua")

-- Actors collide with terrain but pass through other active objects. Mobs and
-- NPCs receive the matching property in the vendored mobs definition path.
-- This is intentionally a join-time object property, not persisted player
-- data; every player ObjectRef starts each session with the decided rule.
core.register_on_joinplayer(function(player)
	player:set_properties({collide_with_objects = false})
end)
