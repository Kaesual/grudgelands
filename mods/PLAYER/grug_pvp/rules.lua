-- Pure PvP flag rules (docs/planning/pvp-plan.md §2 rulings 1-10 and 16, §4).
-- No engine calls: init.lua hands in the per-player record, the zone answers
-- of a position and the clock (whole seconds, os.time()), so the portable test
-- (tools/r31_pvp/portable_test.lua) drives the same code.
--
-- A record is {loc = false | "contested" | "enemy", button_until = s,
-- contact_at = s}. Absolute times, so offline time counts.

local R = {}

R.BUTTON_SECONDS = 60 -- ruling 2: the button flags for 60 s from the press
R.CONTACT_FLAG_SECONDS = 60 -- ruling 2: contact keeps the flag for 60 s
R.PVP_COMBAT_SECONDS = 10 -- ruling 8: PvP combat after the last contact
R.CREDIT_SECONDS = 15 -- rulings 9/16: landed damage that earns the kill
R.PVP_DEATH_SECONDS = 30 -- Round 70: an enemy's hit this recent makes a death
-- PvP, which costs no durability (a value of its own, not the kill credit)

function R.new_record()
	return {loc = false, button_until = 0, contact_at = 0}
end

-- The territory at a position for a player of `own_faction` (rulings 2 and
-- 3; since Round 32 also the zone banner's status, grug_map location.lua).
-- `pvp_rule` and `faction_here` are grug_zones' answers for the position:
-- "contested" on contested ground (the 31-60 zones, the islands, land at
-- y <= -501 down to the Nether's border), "enemy" in the other faction's
-- peaceful territory, "friendly" in the own (a hall of the arena Breach Road
-- too, R.zone_answers) and in peaceful ground no faction owns (the Nether's
-- arrival hall, Round 90); nil in deep ocean and the dragon channels (nil
-- rule) and for a player without a faction.
function R.territory(pvp_rule, faction_here, own_faction)
	if not own_faction then
		return nil
	end
	if pvp_rule == "contested" then
		return "contested"
	end
	if pvp_rule == "peaceful" then
		if faction_here and faction_here ~= own_faction then
			return "enemy"
		end
		return "friendly"
	end
	return nil
end

-- The arena Breach Road's halls (Round 85, round85-plan.md rulings 1, 10 and
-- 11; Round 89 ruling 3): inside a hall's friendly boxes (its interior, upper
-- stair and balcony) its faction is at home, in 3D, so the doorway, both
-- roofs, the courts and the field stay what the zone says. `halls` is a list
-- of {faction, min = {x, y, z}, max = {x, y, z}} (inclusive node boxes,
-- `breach_layout.lua` world().halls[faction].friendly, several per faction);
-- the faction whose box holds the node of `pos`, or nil.
function R.hall_at(halls, pos)
	if not halls or not pos then
		return nil
	end
	local floor = math.floor
	local x, y, z = floor(pos.x + 0.5), floor(pos.y + 0.5), floor(pos.z + 0.5)
	for index = 1, #halls do
		local hall = halls[index]
		local lo, hi = hall.min, hall.max
		if x >= lo.x and x <= hi.x and y >= lo.y and y <= hi.y and
				z >= lo.z and z <= hi.z then
			return hall.faction
		end
	end
	return nil
end

-- grug_zones' answers for a position (its PvP rule and, on peaceful ground,
-- the faction owning it), with a hall's friendly boxes as its faction's
-- peaceful ground: the one answer the location flag and the zone banner read.
-- The Nether (Round 90, `nether` = grug_core.nether; nil: none) answers
-- first, whatever the surface above: contested ground below the border, the
-- column under deep ocean included, so every player there is flagged; its
-- arrival hall peaceful ground of no faction, friendly for both, so the
-- location flag ends there as on own peaceful ground (the contact and the
-- button keep their 60 s). grug_zones' deep rule (y <= -501) thus ends at the
-- border chunk's top.
function R.zone_answers(zones, halls, pos, nether)
	local place = nether and nether.place_at(pos)
	if place then
		if place == "hall" then
			return "peaceful", nil
		end
		return "contested", nil
	end
	local hall = R.hall_at(halls, pos)
	if hall then
		return "peaceful", hall
	end
	local rule = zones.pvp_rule_at(pos)
	return rule, rule == "peaceful" and zones.faction_at(pos) or nil
end

-- The location flag after one sample: contested ground and enemy territory
-- flag, own peaceful territory clears, no territory keeps the previous value.
function R.location(previous, pvp_rule, faction_here, own_faction)
	local territory = R.territory(pvp_rule, faction_here, own_faction)
	if territory == nil then
		return previous
	end
	return territory ~= "friendly" and territory or false
end

function R.flagged(rec, now)
	return rec.loc ~= false or now < rec.button_until or
		now < rec.contact_at + R.CONTACT_FLAG_SECONDS
end

function R.pvp_combat(rec, now)
	return now < rec.contact_at + R.PVP_COMBAT_SECONDS
end

-- {flagged, reason, seconds_left, pvp_combat}. The reason is the strongest
-- one that keeps the flag: the location first (no countdown), then whichever
-- of the button and the contact timer runs longer.
function R.state(rec, now)
	local state = {flagged = false, pvp_combat = R.pvp_combat(rec, now)}
	if rec.loc then
		state.flagged = true
		state.reason = rec.loc == "enemy" and "location_enemy" or
			"location_contested"
		return state
	end
	local button = rec.button_until - now
	local contact = rec.contact_at + R.CONTACT_FLAG_SECONDS - now
	if button > 0 or contact > 0 then
		state.flagged = true
		if button >= contact then
			state.reason, state.seconds_left = "button", button
		else
			state.reason, state.seconds_left = "contact", contact
		end
	end
	return state
end

-- The part of a state the change callbacks report.
function R.same_state(a, b)
	return a ~= nil and b ~= nil and a.flagged == b.flagged and
		a.reason == b.reason and a.pvp_combat == b.pvp_combat
end

function R.press_button(rec, now)
	rec.button_until = now + R.BUTTON_SECONDS
end

function R.contact(rec, now)
	rec.contact_at = now
end

-- Ruling 10: death clears the button, the contact and the location flag.
function R.clear(rec)
	rec.loc, rec.button_until, rec.contact_at = false, 0, 0
end

-- Ruling 1, for an enemy player pair: both must be flagged.
function R.can_harm(attacker, target, now)
	return R.flagged(attacker, now) and R.flagged(target, now)
end

-- Ruling 6, for an own-faction pair: an unflagged helper never supports a
-- flagged player.
function R.can_support(helper, target, now)
	return R.flagged(helper, now) or not R.flagged(target, now)
end

-- Ruling 9: logout in PvP combat while flagged is death.
function R.logout_death(rec, now)
	return R.flagged(rec, now) and R.pvp_combat(rec, now)
end

-- Rulings 9/16: the names in `damagers` (name -> time of the last landed
-- hit) that landed damage within the last 15 s, sorted.
function R.credited(damagers, now)
	local names = {}
	for name, at in pairs(damagers or {}) do
		if now - at <= R.CREDIT_SECONDS then
			names[#names + 1] = name
		end
	end
	table.sort(names)
	return names
end

-- Round 70 (durability_repair.md): is this death a PvP death? True when any
-- name in `damagers` landed damage within the last 30 s, whatever finished the
-- victim and whether or not that enemy is still online.
function R.pvp_death(damagers, now)
	for _, at in pairs(damagers or {}) do
		if now - at <= R.PVP_DEATH_SECONDS then
			return true
		end
	end
	return false
end

-- The ruling-16 counters, in the PvP tab's order.
R.STAT_KEYS = {"kills", "killing_blows", "deaths", "guards", "captains",
	"generals", "kings"}
-- count_npc_kill kinds -> counter.
R.NPC_COUNTER = {guard = "guards", captain = "captains",
	general = "generals", king = "kings"}

return R
