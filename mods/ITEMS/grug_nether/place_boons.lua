-- The places' boons (Round 91 PLACES; round91-plan.md §3 "Boons", the user's Q3 and his
-- answer 4 of 2026-12-01): a right-click on the place's node gives its boon, one timed status
-- of BOON seconds (places.lua P.boon), the player's own, taken again as often as he likes:
--   lectern         (Gargoyle Cathedral) Stone Ward: the Bankbreaker's charge and gust carry
--                   the player half as far (the cast reads it where it throws, grug_mobs
--                   nether_families.lua)
--   bloom           (Sulphur Geysers) Sulphur-cured: a gas burst costs half (gas.lua's
--                   `cured`, set below)
--   speaking stone  (Hall of Voices) once the hall's own Stillvoices are dead (the cast's
--                   places: none alive, every one killed): Voice Ward, a Stillvoice's first draw
--                   on him breaks at once (the cast reads it, its draw)
-- No saved state (statuses are never saved).
local P = grug_nether.places

-- Whether a Hall of Voices is silenced: every Stillvoice place of its own (the cast's places,
-- grug_mobs.nether.places()) is cleared: none of its members alive, all of them killed or its
-- respawn time pending (`due(id)`, grug_mobs.nether.due: after a restart the count is gone,
-- the due time is not; a place never filled, or filled again after its respawn time, is not).
-- A Widow of Echoes holding the hall (Round 91 MINIBOSS: the cast's place kind "widow")
-- counts as one of them.
function P.silenced(places, site, due)
	local found = false
	for _, pl in ipairs(places or {}) do
		if pl.site == site and (pl.kind == "voice" or pl.kind == "widow") then
			found = true
			for _, o in ipairs(pl.live or {}) do
				local ent = o:get_pos() and o:get_luaentity()
				if ent and (ent.health or 0) > 0 then return false end
			end
			if (pl.dead or 0) < (pl.size or 1) and not (due and due(pl.id)) then return false end
		end
	end
	return found
end

grug_nether.gas.cured = function(player)
	return grug_core.get_status(player, P.SULPHUR) ~= nil
end

P.handlers.lectern = function(_, player)
	P.boon(player, P.STONE_WARD)
	P.glow(player)
	P.say(player, "Stone Ward: the Bankbreaker's charge and gust carry you half as far.")
end
P.handlers.bloom = function(_, player)
	P.boon(player, P.SULPHUR)
	P.glow(player)
	P.say(player, "Sulphur-cured: a burst of gas costs you half.")
end
P.handlers.stone = function(poi, player)
	if poi.kind ~= "voices" then return end
	local NP = rawget(_G, "grug_mobs") and grug_mobs.nether
	if not P.silenced(NP and NP.places and NP.places(), poi.site, NP and NP.due) then
		return P.say(player, "The stone is silent while its keepers listen.")
	end
	P.boon(player, P.VOICE_WARD)
	P.glow(player)
	P.say(player, "Voice Ward: a Stillvoice's first draw breaks on you.")
end
P.interactive({"grug_nether:lectern", "grug_nether:sulphur_bloom", "grug_nether:speaking_stone"})
