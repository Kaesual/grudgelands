-- Where the Nether's cast stands and comes back (Round 90 lane MOBS; the creatures are
-- nether_mobs.lua's, their numbers and rules nether_cast.lua's):
--   * the places come from the layout (grug_mapgen.nether.placements: the mini-boss at
--     every `bosses` site, a Wickling pack of its size at every `packs` place, a
--     Suturemaw at every `lurks` spot outside her nests), their spots from its walk data,
--     read once when every mod has loaded;
--   * a place fills when a player in the Nether comes within RANGE and its map block is
--     active (generated and loaded): one player pass a second per player in the band
--     (grug_core.register_player_pass), which looks up the few index cells round the
--     player; never a spawn row (ZONE switched those off in the band);
--   * a worm's place fills buried (Round 90 LURK, the user's ruling 16): only its rim
--     (nether_mobs.lua); the same pass wakes it when the player stands within its
--     `wake`, in its reach and sight: its rim rises, and when the body is out the worm
--     takes its place; every other buried worm of its field (its cavern, the placements'
--     `site`) that would take a player follows, the nearest first; a worm without a
--     target sinks and its rim comes back (NP.bury);
--   * the reach (ruling 4 after the first test): a creature acts across its cavern's
--     bounds, into ways and neighbouring caverns, on any player it reaches
--     (nether_cast.lua C.may_reach: in the Nether proper, never in the arrival hall, and
--     for the two worms within their shot's range); a punch from a player it cannot
--     reach does nothing; a Wickling chases by the ordinary chase leash (aggro.lua) and
--     resets home when its target steps into the hall;
--   * a cleared place stays empty for its respawn time (nether_cast.lua), counted from
--     its last member's death in wall-clock seconds, kept in mod storage and cleared by
--     a Nether reset; members lost to an unload come back when a player returns;
--   * Round 91 CAST: a pack place may hold a Bankbreaker or Stillvoices instead
--     (nether_cast.lua C.pack_family), an ordinary statue gallery two Latchstones beside
--     its statues (NP.gallery_places), and a place of interest that carries its own
--     `creatures` replaces its cavern's (C.poi_places); a Latchstone's place fills with
--     its stone (nether_families.lua), which wakes it through NP.wake_latch and takes it
--     back through NP.perch;
--   * the Cradleback's kill settles through the bosses' ledger (grug_mobs.boss_settle
--     with a credit id: who fought her and stood near, or died in the fight); each of
--     them gets ten branded coins, and the item of the boss-drop band once per
--     character and Nether reset;
--   * Round 91 MINIBOSS: a place of interest a mini-boss holds (the layout's `boss`,
--     `spots.boss`) holds it (nether_cast.lua C.held_place: the Lintel Wardens a
--     cathedral, the Widow of Echoes a Hall of Voices, the Plumb Collector a Bone Bridge,
--     the Cradleback a Worm Nest), beside the place's own creatures; each settles as the
--     Cradleback does, under its own credit id and item key (C.REWARDS), the Wardens when
--     the second falls; a fallen Warden comes back with its twin's reset (NP.restore_pair).
--     A Worm Nest's brood sacs are places of their own (C.sac_places): from a player's
--     arrival each ripens in its time, sinks into the nest's nearest free vent and a new
--     worm lies buried there, one of its field (NP.ripen; at most C.SAC.cap a nest; a
--     risen worm never comes back).
--
-- Saved state (upgrade contract §6.2, §6.3): grug_mobs' mod storage `nether_due` (the
-- respawn times by place id), cleared with the Nether reset's world part; player meta
-- `grug_mobs:nether_brood_loot` (the Nether's number of the character's last item) and
-- since Round 91 MINIBOSS `grug_mobs:nether_wardens_loot`, `_widow_loot`, `_plumb_loot`
-- (the same for each mini-boss's own item), cleared when a character catches up with a
-- reset (register_on_relocate). The creatures themselves are never saved.
local C = grug_mobs.nether_cast
local W, I, B = C.SUTUREMAW, C.WICKLING, C.CRADLEBACK
local storage = grug_mobs.storage
local place_at = grug_core.nether.place_at

local WORM = "grug_mobs:nether_worm"
local IMP = "grug_mobs:nether_imp"
local BROOD = "grug_mobs:nether_worm_boss"
local RIM = "grug_mobs:nether_worm_rim"
-- Round 91 CAST's families (nether_families.lua)
local GARGOYLE = "grug_mobs:nether_gargoyle"
local STONE = "grug_mobs:nether_gargoyle_stone"
local DEMON = "grug_mobs:nether_demon"
local SUCCUBUS = "grug_mobs:nether_succubus"
-- Round 91 MINIBOSS's (nether_minibosses.lua)
local MB = grug_mobs.nether_minibosses
local NAME_OF = {boss = BROOD, pack = IMP, lurk = WORM, latch = GARGOYLE, brute = DEMON,
	voice = SUCCUBUS, wardens = MB.PALE, widow = MB.WIDOW, plumb = MB.PLUMB, sac = MB.SAC}

-- A place fills while a player in the Nether is this close (each horizontal axis, and
-- vertically): inside one active block range, past a cavern's reach.
local RANGE, RANGE_Y = 48, 20
-- The index's cells, in nodes.
local CELL = 64

local NP = {stats = {spawned = 0, deaths = 0, rewards = 0, items = 0}}
grug_mobs.nether = NP

-- ---- the saved state and its clears ------------------------------------------------

C.install_reset(grug_core.nether_reset, storage)

local dues = {}
do
	local text = storage:get_string(C.DUE_KEY)
	local data = text ~= "" and core.deserialize(text) or nil
	if type(data) == "table" then
		for id, due in pairs(data) do
			if type(id) == "string" and type(due) == "number" then dues[id] = due end
		end
	end
end

local function save_dues()
	storage:set_string(C.DUE_KEY, next(dues) and core.serialize(dues) or "")
end

-- ---- effects (grug_core.particles; the budget: tens at once per creature) ----------

local register = grug_core.particles.register
-- `n` motes, or with `spacing` one every that many nodes of the line (at most `n`).
local function line(n, color, size, spacing)
	return function(frame)
		local life = math.max(0.2, math.min(3, frame.time or 1.5))
		local count = n
		if spacing and frame.from and frame.to then
			count = math.max(2, math.min(n, math.ceil(vector.distance(frame.from, frame.to) / spacing) + 1))
		end
		return {{kind = "single", n = count, color = color, mote = true, blend = "add",
			fade = false, glow = 12, shape = {"line", "frame"}, exp = {life, life},
			size = size}}
	end
end
local SAMPLE_LINE = {from = {x = 0, y = 0, z = 0}, to = {x = 0, y = 0, z = 8}, time = 1.5}
-- The Cradleback's two lit grooves, for the clutch's warning: both edges of each, drawn
-- node by node (two motes a node, so a groove's steps are followed; 56 motes for two
-- grooves of eight nodes).
register("nether_groove", line(2, "#ff8a2a", {3, 3.5}), SAMPLE_LINE)
-- The burst's reach on the floor for the Wickling's fuse: one mote a point
-- (nether_mobs.lua burst_ring, 20 points), the game's area warning's look.
register("nether_reach_mark", function(frame)
	local life = math.max(0.2, math.min(3, frame.time or 1.5))
	return {{kind = "single", n = 1, color = "#ff9a1a", mote = true, blend = "add", fade = false,
		glow = 12, shape = {"box", {0, 0, 0}, {0, 0, 0}}, exp = {life, life}, size = {3, 3}}}
end, {time = 2})
-- The Wickling's burning fuse: a few sparks at its tip, twice a second.
register("nether_fuse", {{kind = "spawner", n = 4, time = 0.5, color = "#ffc040",
	mote = true, blend = "add", glow = 14, shape = {"box", {-0.05, 0, -0.05}, {0.05, 0.1, 0.05}},
	vel = {{-0.6, 0.6, -0.6}, {0.6, 1.6, 0.6}}, acc = {0, -3, 0}, exp = {0.25, 0.45},
	size = {1, 1.6}}})
-- A rolling egg: a glow across its groove's whole width where it is (frame.from..to),
-- every 0.1 s of its roll (0.7 s down a groove of eight nodes).
register("nether_egg", {{kind = "single", n = 4, color = "#d6e04a", mote = true,
	blend = "add", glow = 12, shape = {"line", "frame"}, exp = {0.25, 0.25},
	size = {8, 10}}}, SAMPLE_LINE)
-- A cracked egg's poison over a groove's far part (frame.half: its half extents in x
-- and z), once a second while it lasts.
register("nether_brood_pool", function(frame)
	local h = frame.half or {x = 1.5, z = 2}
	return {{kind = "spawner", n = 10, time = 1, color = "#7cc23a", mote = true,
		shape = {"box", {-h.x, 0, -h.z}, {h.x, 0.3, h.z}},
		vel = {{-0.1, 0.2, -0.1}, {0.1, 0.6, 0.1}}, exp = {1, 1.5}, size = {5, 8}, glow = 6}}
end, {half = {x = 1.5, z = 2}})

-- ---- the prototypes ----------------------------------------------------------------

-- The reach as the target veto (init.lua's `_grug_ignore_player` asks it): a player the
-- creature cannot reach (nether_mobs.lua `reaches`: in the hall, above the band, past a
-- worm's shot range or a Wickling's rows), or one it gave up (nether_mobs.lua aim_failed; only the two worms
-- give players up) is nobody's target: grug_core's threat switch and a taunt ask this
-- veto too, so such a player's taunt fails.
local function outside(self, player)
	if not (self.temp and self.temp.grug_nether_place) then return false end
	local pp = player:get_pos()
	return not (pp and grug_mobs.nether_reaches(self, pp))
end
local function veto(self, player)
	return outside(self, player) or grug_mobs.nether_given_up(self, player)
end

-- The hint to a player whose punch does nothing (below), in the flash line the evade's
-- "Evading" uses (grug_core.flash), so it reads as the game's answer and not a bug: at
-- most one per player every HINT_US, whatever hit it (a swing, a cast, an area that
-- clips several creatures), so an area hit never spams it.
local HINT_US = 3000000
local OUT_OF_REACH = "Out of its reach"     -- it cannot reach you: come closer
local GIVEN_UP = "It cannot reach you here" -- given up: move, or wait
local hinted = {}
local function hint(player, text)
	local name = player:get_player_name()
	local now = core.get_us_time()
	if hinted[name] and now - hinted[name] < HINT_US then return end
	hinted[name] = now
	grug_core.flash(player, text)
end
core.register_on_leaveplayer(function(player)
	hinted[player:get_player_name()] = nil
end)

-- Every punch goes through here (mobs_redo on_punch; a melee swing's, an ability's, an
-- area's, an arrow's). A player's punch from where the creature cannot reach them does
-- nothing: no damage, no answer, no reset (so nobody hurts it where it cannot act, and
-- nobody drags it into a reset over and over). The same holds for a player the creature
-- gave up (the veto), while that give-up lasts. Either way the attacker gets the hint
-- above. Otherwise a window is the whole mob's state (plan §3.4): the fleshy armour
-- group the punch reads is set from the window and the attacker's side (`factor_of`, nil
-- for none: the Wickling, and the worm, always normally vulnerable since ruling 5) just
-- before it is resolved.
local function punches(name, factor_of, on_hit)
	local prototype = core.registered_entities[name]
	local resolve = prototype.on_punch
	prototype.on_punch = function(self, hitter, tflp, caps, dir, damage)
		if hitter and core.is_player(hitter) then
			local text = (outside(self, hitter) and OUT_OF_REACH) or
				(grug_mobs.nether_given_up(self, hitter) and GIVEN_UP)
			if text then
				hint(hitter, text)
				return true
			end
		end
		if on_hit then on_hit(self, hitter) end
		local factor = factor_of and factor_of(self, hitter)
		if factor and self.object and type(self.armor) == "number" then
			self.object:set_armor_groups({fleshy = C.armor(self.armor, factor), immortal = 1})
		end
		return resolve(self, hitter, tflp, caps, dir, damage)
	end
end

for _, name in ipairs({WORM, IMP, BROOD, GARGOYLE, DEMON, SUCCUBUS, MB.PALE, MB.EMBER, MB.WIDOW,
		MB.PLUMB, MB.SAC}) do
	core.registered_entities[name]._grug_target_veto = veto
end
punches(IMP)
punches(WORM)
-- Round 91 CAST: the Latchstone's stone and nape, the Bankbreaker's recovery (states of
-- the whole mob, nether_cast.lua C.latch_factor, C.brute_factor); a companion's hit on a
-- Stillvoice breaks her draw.
local function phase_of(self)
	local st = self.temp and self.temp.grug_nf
	return st and st.phase
end
punches(GARGOYLE, function(self) return C.latch_factor(phase_of(self)) end)
punches(DEMON, function(self) return C.brute_factor(phase_of(self)) end)
punches(SUCCUBUS, nil, function(self, hitter) grug_mobs.nether_voice_hit(self, hitter) end)
-- Round 91 MINIBOSS: the Wardens' soft and covered throats through a seam, the Widow's fold
-- and her broken draws and echo, the Plumb Collector's haul (states of the whole mob).
for _, name in ipairs({MB.PALE, MB.EMBER}) do
	punches(name, function(self) return C.warden_factor(grug_mobs.nether_warden_role(self)) end)
end
punches(MB.WIDOW, function(self) return C.widow_factor(phase_of(self)) end,
	function(self, hitter) grug_mobs.nether_widow_hit(self, hitter) end)
punches(MB.PLUMB, function(self) return C.plumb_factor(grug_mobs.nether_plumb_phase(self)) end)
punches(MB.SAC)
-- The picked colours stay (the handover): no elite tint on the Cradleback.
core.registered_entities[BROOD]._grug_no_tint = true

punches(BROOD, function(self, hitter)
	local st = self.temp and self.temp.grug_nm_cycle or {}
	local pos = self.object:get_pos()
	local from = hitter and hitter:get_pos()
	local exposed = pos ~= nil and from ~= nil and
		C.exposed(self.object:get_yaw() or 0, pos, from)
	return C.brood_factor(st, exposed, core.get_us_time() / 1e6)
end)

-- ---- the hall's calm for the Wickling (the two worms' is their target rule) --------

-- Once a second from the Wickling's step: a target it no longer reaches (in the
-- arrival hall, above the band, beyond its rows) resets it home, and a Wickling that
-- stands in the hall itself goes home (with a target: reset, idle: the evade run). How
-- far it chases is the ordinary chase leash (aggro.lua leash_check:
-- `_grug_leash_range` from where the chase began), not its cavern's wall.
function NP.leash_tick(self, pos, dtime)
	local t = self.temp
	t.grug_nm_leash = (t.grug_nm_leash or 0) + dtime
	if t.grug_nm_leash < 1 then return end
	t.grug_nm_leash = 0
	if not t.grug_nether_place or t.grug_evading then return end
	local target = self.attack
	if place_at(pos) ~= "nether" then
		if target then grug_mobs.reset_home(self) else grug_mobs.evade_home(self) end
		return
	end
	if target and core.is_player(target) then
		local pp = target:get_pos()
		if not (pp and grug_mobs.nether_reaches(self, pp)) then
			grug_mobs.reset_home(self)
		end
	end
end

-- ---- deaths and the reward ---------------------------------------------------------

local function give(player, stack)
	local leftover = grug_inventory.give(player, stack)
	local taken = stack:get_count() - leftover:get_count()
	if taken > 0 then grug_core.feed_item(player, stack, taken) end
	if not leftover:is_empty() then
		core.add_item(player:get_pos(), leftover)
	end
end

-- A Worm Nest pays nothing for its sacs (the user, 2026-12-01, after Round 91 WIRE: "they are
-- a danger, not a reward; they should drop nothing at all"), and, by the same reason (the
-- coordinator's default), nothing for a worm a sac became, so letting sacs hatch is never a
-- way to earn: no item or coin bag (mobs_redo's drop rows, the filter below), no gear, no
-- experience, no quest, achievement or participant credit (the death boundary's own guards,
-- set before it runs: grug_mobs init.lua settle_mob_death and award_kill_xp, the way an
-- Expedition boss's add settles). The nest's own buried worms and its mini-boss pay as
-- every creature does.
local function unpaid(self)
	local place = self.temp and self.temp.grug_nether_place
	return place ~= nil and (place.kind == "sac" or place.risen == true)
end
NP.unpaid = unpaid
local item_drop_filter = grug_mobs._item_drop_filter
function grug_mobs._item_drop_filter(self, drops)
	if unpaid(self) then return nil end
	if item_drop_filter then return item_drop_filter(self, drops) end
	return drops
end

-- Every death of a member (the shared boundary, before its death clip).
local settle_mob_death = grug_mobs.settle_mob_death
function grug_mobs.settle_mob_death(self)
	if unpaid(self) then
		-- (its participants go with the body: mobs_redo's on_deactivate, init.lua)
		self.temp.grug_kill_loot_settled, self.temp.grug_xp_settled = true, true
	end
	local result = settle_mob_death(self)
	local t = self.temp
	local place = t and t.grug_nether_place
	if place and not t.grug_nm_settled then
		t.grug_nm_settled = true
		NP.stats.deaths = NP.stats.deaths + 1
		place.dead = (place.dead or 0) + 1
		-- a mini-boss's kill (Round 91 MINIBOSS: each under its own credit id; the Wardens
		-- pay when the second falls)
		local credit = C.CREDIT_OF[place.kind]
		if credit and self._grug_boss_id and place.dead >= place.size then
			grug_mobs.boss_settle(self._grug_boss_id, self, nil, credit)
		end
		if place.risen then
			-- a worm a sac became never comes back (Round 91 MINIBOSS)
			place.gone = true
		elseif place.dead >= place.size then
			dues[place.id] = os.time() + C.respawn_of(place.kind)
			save_dues()
		end
	end
	return result
end

-- Each player the ledger credits with a mini-boss's kill (grug_mobs.register_on_boss_kill):
-- ten coins, and its item once per character and Nether reset (C.REWARDS: the
-- Cradleback's and, since Round 91 MINIBOSS, each new mini-boss's under a key of its own).
grug_mobs.register_on_boss_kill(function(player, id)
	local reward = C.REWARDS[id]
	if not reward then return end
	NP.stats.rewards = NP.stats.rewards + 1
	give(player, ItemStack(C.COIN .. " " .. reward.coins))
	local meta = player:get_meta()
	local applied = grug_core.nether_reset.applied
	local items = rawget(_G, "grug_items")
	if C.loot_due(meta:get_string(reward.key), applied) and items and items.roll_gear_item then
		local stack = items.roll_gear_item(reward.ilvl,
			math.random(100) <= reward.gold and 3 or 2)
		local gear = rawget(_G, "grug_gear")
		if gear and gear.initialize_weapon_tooltip then
			gear.initialize_weapon_tooltip(stack, player)
		end
		give(player, stack)
		meta:set_string(reward.key, tostring(applied))
		NP.stats.items = NP.stats.items + 1
	end
end)

-- ---- the places --------------------------------------------------------------------

local places, index, fields

local function copy(p)
	return {x = p.x, y = p.y, z = p.z}
end

-- One member of `place` on the walking cell `cell` (feet). A worm takes its rising
-- rim's place, woken at `start` (microseconds): its body out, the emerge clip's rest.
-- `index`: which Lintel Warden (1 the pale one, 2 the ember one).
local function spawn(place, cell, record, start, index)
	local pos = {x = cell.x, y = cell.y - 0.5, z = cell.z}
	local name = NAME_OF[place.kind]
	if place.kind == "wardens" then name = index == 2 and MB.EMBER or MB.PALE end
	local object = grug_mobs.add_entity_unsaved(pos, name)
	local ent = object and object:get_luaentity()
	if not ent then return false end
	grug_mobs.place_on_ground(object, pos)
	-- The facing it is given below holds: mobs_redo's activation turns a new mob toward
	-- a random yaw over its next steps (api.lua mob_activate, `delay`).
	ent.delay = 0
	ent._grug_home = copy(pos)
	ent.temp = ent.temp or {}
	ent.temp.grug_nether_place = place
	if place.kind == "pack" or place.kind == "brute" or place.kind == "voice" then
		-- A camp member's idle roam (aggro.lua roam_check) round its own spot.
		ent._grug_camp_pos = copy(pos)
		if place.yaw then object:set_yaw(place.yaw) end
	elseif place.kind == "latch" then
		-- woken in its stone's place (NP.wake_latch), facing as the stone faced; its perch
		-- its camp (the ordinary chase leash, aggro.lua; it never roams: walk_chance 0)
		ent._grug_camp_pos = copy(pos)
		object:set_yaw(place.yaw or 0)
	elseif place.kind == "lurk" then
		object:set_yaw(place.yaw)
		grug_mobs.nether_worm_reveal(ent, start or core.get_us_time())
		-- the players this worm gave up stay given up while it lies buried (its wake asks)
		ent.temp.grug_nm_gave = place.gave
	elseif place.kind == "sac" then
		-- (Round 91 MINIBOSS) its ripening counts from here or the nest's arrival
		place.filled = core.get_us_time() / 1e6
		object:set_yaw(place.yaw or 0)
	elseif place.kind == "boss" then
		ent._grug_boss_id = C.boss_id(record, place.site)
		grug_mobs.boss_attempt_reset(ent._grug_boss_id)
		ent.temp.grug_nm_grooves = place.grooves
		ent.temp.grug_nm_floor = place.floor_at
		object:set_yaw(place.grooves.yaw)
	else
		-- Round 91 MINIBOSS: the Wardens, the Widow, the Plumb Collector (one ledger for the
		-- pair: the same id)
		ent._grug_boss_id = C.boss_id(record, place.site)
		grug_mobs.boss_attempt_reset(ent._grug_boss_id)
		if place.kind == "wardens" then
			-- facing its twin's spot across the aisle
			ent._lw_index = index or 1
			place.pair.members[ent._lw_index] = object
			local other = place.cells[3 - ent._lw_index] or cell
			object:set_yaw(math.atan2(-(other.x - cell.x), other.z - cell.z))
		else
			object:set_yaw(place.yaw or 0)
		end
	end
	place.live[#place.live + 1] = object
	NP.stats.spawned = NP.stats.spawned + 1
	return true
end

-- A worm's place with its rim showing (lying or rising).
local function rim_up(place)
	return place.rim ~= nil and place.rim:get_pos() ~= nil
end
-- The worm lies buried there: its rim showing and not rising (place.waking: the wake's
-- start, microseconds, while its body rises).
local function buried(place)
	return rim_up(place) and not place.waking
end

-- The rim of a buried worm, at its spot and facing.
local function lay_rim(place)
	local object = core.add_entity(place.home, RIM)
	if not object then return end
	object:set_yaw(place.yaw)
	place.rim, place.waking = object, nil
end

-- Round 91 CAST: a perched Latchstone's stone (nether_families.lua) at its perch, facing
-- as it faces; the stone knows its place (it wakes through NP.wake_latch).
local function stone_up(place)
	return place.stone ~= nil and place.stone:get_pos() ~= nil
end
local function lay_stone(place)
	local object = core.add_entity(place.home, STONE)
	local ent = object and object:get_luaentity()
	if not ent then return end
	object:set_yaw(place.yaw or 0)
	ent._place = place
	place.stone = object
end

local function lift_rim(place)
	if place.rim then
		place.rim:remove()
	end
	place.rim, place.waking = nil, nil
end

-- Fill `place` if it is empty, due and loaded (a worm's: its rim, buried).
local function fill(place, now)
	-- (a worm a sac became, killed: its place is gone for good)
	if place.gone then return end
	local live, alive = place.live, 0
	for i = #live, 1, -1 do
		local ent = live[i]:get_pos() and live[i]:get_luaentity()
		if ent and (ent.health or 0) > 0 then
			alive = alive + 1
		else
			table.remove(live, i)
		end
	end
	if alive > 0 then return end
	local due = dues[place.id]
	if due then
		if now < due then return end
		dues[place.id] = nil
		save_dues()
		place.dead = 0
	end
	if place.dead >= place.size then place.dead = 0 end
	-- (Round 91 MINIBOSS: a pair with one fallen and the other lost to an unload comes back
	-- whole, as at its reset)
	if place.kind == "wardens" then
		place.dead = 0
		-- (a pair filled anew starts its seam clock afresh: the first seam 6 s into the fight;
		-- fix round 1, the review's L1)
		place.pair.next_at, place.pair.turn, place.pair.seam = nil, 1, nil
	end
	if core.compare_block_status(place.pos, "active") ~= true then return end
	if place.kind == "lurk" then
		if not rim_up(place) then lay_rim(place) end
		return
	end
	if place.kind == "latch" then
		if not stone_up(place) then lay_stone(place) end
		return
	end
	local record = grug_mapgen.nether.record
	for i = 1, place.size - place.dead do
		spawn(place, place.cells[(i - 1) % #place.cells + 1], record, nil, i)
	end
end

-- Whether `player` at pp is one the worm at `place` would take within `range` (its
-- target test, nether_mobs.lua look and wanted): in the Nether proper within range
-- (C.may_reach, never the arrival hall), alive, not peaceful or invisible, not given up,
-- and in sight of its eye (the cast's sight, grug_mobs.nether_sees: rock stops it, a
-- torch does not).
local WORM_PROTO = core.registered_entities[WORM]
local function would_take(place, player, pp, range)
	local home = place.home
	if not C.may_reach(place_at(pp), home, pp, range) or player:get_hp() <= 0 then return false end
	local name = player:get_player_name()
	if mobs.has_priv(name, "peaceful_player") or mobs:is_invisible(WORM_PROTO, name) or
			C.given_up(place.gave, name, pp, core.get_us_time() / 1e6) then
		return false
	end
	return grug_mobs.nether_sees({x = home.x, y = home.y + 1.2, z = home.z},
		{x = pp.x, y = pp.y + 1.4, z = pp.z})
end

-- Whether a player the worm at `place` would take out of the ground is there (its whole
-- reach, W.notice).
local function takes(place)
	for _, obj in ipairs(core.get_objects_inside_radius(place.home, W.notice)) do
		if core.is_player(obj) then
			local pp = obj:get_pos()
			if pp and would_take(place, obj, pp, W.notice) then return true end
		end
	end
	return false
end

-- The body is out (W.rise after the wake at `start`): the worm takes the rim's place, if
-- this wake still stands and somebody is there for it (or `force`: the probes'); else the
-- rim sinks back as it lay (no creature ever came: nothing to flap).
local function reveal(place, start, force)
	if place.waking ~= start then return end
	if not rim_up(place) then
		place.waking = nil
		return
	end
	if not force and not takes(place) then
		place.waking = nil
		local rim = place.rim
		grug_mobs.nether_rim_rise(rim, true, W.sink)
		-- its body down, the lips back to their rest frame (unless it woke again meanwhile)
		core.after(W.sink, function()
			if place.rim == rim and not place.waking and rim:get_pos() then
				grug_mobs.nether_rim_rest(rim)
			end
		end)
		return
	end
	lift_rim(place)
	spawn(place, place.cells[1], grug_mapgen.nether.record, start)
end

-- A buried worm wakes (filled first: a field's other worms may lie beyond RANGE of every
-- player, or their time may just have run out): its rim rises, and W.rise later the worm
-- takes its place. False when it is not buried. (`force`: the worm comes out whoever is
-- there, for the probes.)
local function emerge(place, force)
	fill(place, os.time())
	if not buried(place) then return false end
	local start = core.get_us_time()
	place.waking = start
	grug_mobs.nether_rim_rise(place.rim)
	core.after(W.rise, reveal, place, start, force)
	return true
end
NP.emerge = emerge

-- A field mate's turn (ruling 16, LURK fix round 1): it breaks out with the field only
-- when a player it would take out of the ground is there; else it stays buried until its
-- own wake. Asked once, at its turn: it never comes out to go straight back under.
local function follow(place)
	fill(place, os.time())
	if buried(place) and takes(place) then emerge(place) end
end

-- The worm at `first` wakes, then every other buried worm of its field that would take a
-- player, the nearest to `from` first, W.stagger apart.
local function break_out(first, from)
	emerge(first)
	local rest = {}
	for _, place in ipairs(fields[first.site] or {}) do
		if place ~= first then
			local dx, dy, dz = place.home.x - from.x, place.home.y - from.y, place.home.z - from.z
			rest[#rest + 1] = {place = place, d = dx * dx + dy * dy + dz * dz}
		end
	end
	table.sort(rest, function(a, b)
		if a.d ~= b.d then return a.d < b.d end
		return a.place.id < b.place.id
	end)
	for k, r in ipairs(rest) do
		core.after(k * W.stagger, follow, r.place)
	end
end

-- Whether a worm of the field `site` is out of the ground or rising (its places' list is
-- one to three long).
local function field_up(site)
	for _, place in ipairs(fields[site] or {}) do
		if place.waking then return true end
		for _, o in ipairs(place.live) do
			local ent = o:get_pos() and o:get_luaentity()
			if ent and (ent.health or 0) > 0 then return true end
		end
	end
	return false
end

-- One player's visit (the pass below): the places near them, and the buried worms they
-- wake: within its wake (W.wake) as it would take them, and, while a worm of its field
-- is out or rising, anywhere it would take them out of the ground (W.notice: LURK fix
-- round 2, so a mate the wake passed by joins the fight once a player is in its reach
-- and sight; it only ever wakes for somebody it takes).
function NP.visit(player)
	if not index then return end
	local pos = player:get_pos()
	if not pos or place_at(pos) ~= "nether" then return end
	local now = os.time()
	local woken, sites, up
	local t = core.get_us_time() / 1e6
	for _, place in ipairs(C.near(index, pos, RANGE, RANGE_Y)) do
		-- (Round 91 MINIBOSS) a player at a Worm Nest: its sacs' clock runs
		local nest = place.nest
		if nest and nest.seen ~= t and C.at_nest(nest, pos) then C.nest_seen(nest, t) end
		fill(place, now)
		local range = W.wake
		if buried(place) then
			up = up or {}
			if up[place.site] == nil then up[place.site] = field_up(place.site) end
			if up[place.site] then range = W.notice end
		end
		if buried(place) and would_take(place, player, pos, range) then
			woken, sites = woken or {}, sites or {}
			if not sites[place.site] then
				sites[place.site] = true
				woken[#woken + 1] = place
			end
		end
	end
	for _, place in ipairs(woken or {}) do break_out(place, pos) end
end

-- The worm going back under (nether_mobs.lua, at the end of its sink): it leaves its place
-- for good (no death, no time, no coin) and its rim comes back where it stood, facing as
-- it faced; the next one to break out is whole.
function NP.bury(self)
	local object = self.object
	local place = self.temp and self.temp.grug_nether_place
	if place then
		place.yaw = object:get_yaw() or place.yaw
		for i = #place.live, 1, -1 do
			if place.live[i] == object then table.remove(place.live, i) end
		end
	end
	object:remove()
	if place then fill(place, os.time()) end
end

-- Round 91 CAST: a perched Latchstone wakes for `player` (its stone saw him pass its
-- plinth, or he hit it: `punch` {tflp, caps, dir}, which then lands on the creature, still
-- stone through its wake, at a quarter): the creature takes the stone's place, turned to
-- him, and begins its warning (nether_families.lua). False when nothing woke.
function NP.wake_latch(place, player, punch)
	if not stone_up(place) or #place.live > 0 then return false end
	place.stone:remove()
	place.stone = nil
	if not spawn(place, place.cells[1], grug_mapgen.nether.record) then return false end
	local object = place.live[#place.live]
	local ent = object:get_luaentity()
	grug_mobs.nether_latch_wake(ent, player)
	if punch then
		object:punch(player, punch.tflp, punch.caps, punch.dir)
	end
	return true
end

-- The Latchstone turning to stone again (nether_families.lua, at its petrify's end): it
-- leaves its place for good (no death, no time, no coin) and its stone comes back at its
-- perch.
function NP.perch(self)
	local object = self.object
	local place = self.temp and self.temp.grug_nether_place
	if place then
		for i = #place.live, 1, -1 do
			if place.live[i] == object then table.remove(place.live, i) end
		end
	end
	object:remove()
	if place then fill(place, os.time()) end
end

-- ---- Round 91 MINIBOSS: the Lintel Wardens' return, the Worm Nest's sacs -------------

-- A fallen Warden comes back with its twin's reset (nether_minibosses.lua warden_clear: no
-- reward was paid, the ledger is cleared by the reset): the missing one at its spot.
function NP.restore_pair(place)
	if not (place and place.kind == "wardens") then return end
	local have = {}
	for i = #place.live, 1, -1 do
		local ent = place.live[i]:get_pos() and place.live[i]:get_luaentity()
		if ent and (ent.health or 0) > 0 and ent.state ~= "die" then
			have[ent._lw_index or 1] = true
		else
			table.remove(place.live, i)
		end
	end
	place.dead = 0
	if core.compare_block_status(place.pos, "active") ~= true then return end
	for i = 1, 2 do
		if not have[i] then spawn(place, place.cells[i] or place.cells[1], grug_mapgen.nether.record, nil, i) end
	end
end

-- A place into the index of C.near (a worm a sac became).
local function index_add(place)
	local key = math.floor(place.pos.x / CELL) .. "," .. math.floor(place.pos.z / CELL)
	local list = index.cells[key]
	if not list then
		list = {}
		index.cells[key] = list
	end
	list[#list + 1] = place
end

-- A nest's worms: its field's places, the risen ones among them, none gone (a worm waiting
-- out its respawn counts: it comes back; fix round 1, the review's M1).
local function nest_worms(nest)
	local all = {}
	for _, pl in ipairs(fields[nest.site] or {}) do
		if not pl.gone then all[#all + 1] = pl end
	end
	return all
end

-- The vent a ripe sac of this place would sink into: the nest's nearest free one while the
-- nest is below its cap, else nil (it waits ripe). Another sac hatching now holds its vent
-- and its slot (`nest.claims` by object, until its hatch is over: NP.can_ripen).
local function ripe_vent(self)
	local place = self.temp and self.temp.grug_nether_place
	local nest = place and place.nest
	if not (nest and index) then return nil end
	local all = nest_worms(nest)
	local t = core.get_us_time() / 1e6
	for object, claim in pairs(nest.claims or {}) do
		if claim.till <= t or not object:get_pos() then
			nest.claims[object] = nil
		elseif object ~= self.object then
			all[#all + 1] = {pos = claim.vent}
		end
	end
	if #all >= C.SAC.cap then return nil end
	return C.free_vent(nest.vents, place.pos, all), place, nest
end

-- Whether the nest has room for this sac's worm now, and if so its vent and slot held for
-- its hatch (nether_minibosses.lua: only then does a ripe sac hatch, so two ripe sacs and
-- one slot left never both open; Round 91 DEATH).
function NP.can_ripen(self)
	local vent, _, nest = ripe_vent(self)
	if not vent then return false end
	nest.claims = nest.claims or {}
	nest.claims[self.object] = {vent = vent, till = core.get_us_time() / 1e6 + C.SAC.hatch + 1}
	return true
end

-- A ripe sac (nether_minibosses.lua, at the end of its hatch): it sinks into the nest's
-- nearest free vent (no death, no coin; its place waits its respawn) and a new worm lies
-- buried there, a member of the nest's field (it breaks out as every worm does, at once
-- when the field is out and a player it would take is there). At the cap or with every
-- vent taken it waits ripe. True when it ripened.
function NP.ripen(self)
	local vent, place, nest = ripe_vent(self)
	if not vent then return false end
	if nest.claims then nest.claims[self.object] = nil end
	for i = #place.live, 1, -1 do
		if place.live[i] == self.object then table.remove(place.live, i) end
	end
	self.object:remove()
	place.dead = place.size
	dues[place.id] = os.time() + C.respawn_of("sac")
	save_dues()
	grug_core.particles.play("nether_sac_ripe", {caster = {x = vent.x, y = vent.y - 0.5, z = vent.z}})
	nest.risen = (nest.risen or 0) + 1
	local cell = {x = vent.x, y = vent.y, z = vent.z}
	local worm = {id = "poi:" .. nest.id .. ":risen:" .. nest.risen, kind = "lurk", site = nest.site,
		pos = cell, size = 1, notice = W.notice, risen = true, live = {}, dead = 0, cells = {cell},
		home = {x = cell.x, y = cell.y - 0.5, z = cell.z}, gave = {},
		yaw = math.atan2(-(nest.pos.x - cell.x), nest.pos.z - cell.z)}
	places[#places + 1] = worm
	index_add(worm)
	fields[nest.site] = fields[nest.site] or {}
	table.insert(fields[nest.site], worm)
	NP.stats.risen = (NP.stats.risen or 0) + 1
	fill(worm, os.time())
	follow(worm)
	return true
end

-- The places (for the probes): the list, nil before the layout was read.
function NP.places()
	return places
end
-- Round 91 PLACES: a place's pending respawn time (os.time), or nil (grug_nether
-- place_boons.lua: a Hall of Voices whose Stillvoices wait to come back is silenced, after
-- a restart too).
function NP.due(id)
	return dues[id]
end

-- Round 91 CAST: the Latchstones of the ordinary statue galleries (nether_cast.lua
-- C.gallery_perches): beside the statues (the layout's `box` shapes of brimstone the
-- gallery owns) of every statue gallery that is neither a mini-boss's nest nor a place of
-- interest holding its own creatures (`held`), clear of its worms and far enough from the
-- hall's calm zone that nothing it notices stands there. Added to `list`.
function NP.gallery_places(N, list, held)
	local layout = N.layout
	if not (layout and layout.sites and layout.shapes) then return end
	local nest, worms = {}, {}
	for _, pl in ipairs(list) do
		if pl.kind == "boss" then nest[pl.site] = true end
		if pl.kind == "lurk" then
			worms[pl.site] = worms[pl.site] or {}
			table.insert(worms[pl.site], pl.pos)
		end
	end
	local pillars = {}
	for _, sh in ipairs(layout.shapes) do
		if sh.t == "box" and sh.kind == "brimstone" and sh.owners and sh.owners[1] then
			local id = sh.owners[1]
			pillars[id] = pillars[id] or {}
			table.insert(pillars[id], {x1 = sh.x1, x2 = sh.x2, z1 = sh.z1, z2 = sh.z2})
		end
	end
	local zone = layout.calm and layout.calm.zone
	for _, s in ipairs(layout.sites) do
		if s.type == "statue_gallery" and pillars[s.id] and not nest[s.id] and not held[s.id] then
			local f = N.walk_at({x = s.x, y = s.y, z = s.z})
			if f then
				local perches = C.gallery_perches(s, pillars[s.id], f, worms[s.id], zone,
					C.LATCHSTONE.forget + 1, N.record)
				for i, p in ipairs(perches) do
					list[#list + 1] = {id = ("latch:%d:%d"):format(s.id, i), kind = "latch",
						site = s.id, pos = {x = p.x, y = p.y, z = p.z}, yaw = p.yaw, size = 1,
						notice = C.LATCHSTONE.forget}
				end
			end
		end
	end
end

grug_core.register_player_pass(1, function(player)
	NP.visit(player)
end)

core.register_on_mods_loaded(function()
	local N = rawget(_G, "grug_mapgen") and grug_mapgen.nether
	if not (N and N.ready and N.placements and N.site and N.walk_at) then
		core.log("action", "[grug_mobs] nether: no layout ready, the cast stays away")
		return
	end
	local t0 = core.get_us_time()
	local clouds = {}
	for _, g in ipairs(N.placements.gas or {}) do
		clouds[#clouds + 1] = {x = g.pos.x, y = g.pos.y, z = g.pos.z, r = g.radius}
	end
	local function avoid(p) return not C.outside_clouds(clouds, p, I.gas_margin) end
	local list, held = C.places(N.placements, N.record, N.site)
	NP.gallery_places(N, list, held)
	local counts = {boss = 0, pack = 0, lurk = 0, latch = 0, brute = 0, voice = 0, wardens = 0,
		widow = 0, plumb = 0, sac = 0}
	for _, place in ipairs(list) do
		counts[place.kind] = counts[place.kind] + 1
		local f = N.walk_at(place.pos)
		place.live, place.dead = {}, 0
		if f and (place.kind == "pack" or (place.kind == "voice" and place.size > 1)) then
			place.cells = C.spawn_cells(f, place.pos, place.size, I.spread, avoid)
		elseif place.kind == "wardens" then
			-- (Round 91 MINIBOSS) the pair across the room's aisle, facing each other
			local a, b = C.pair_spots(place.pos, place.facing)
			place.cells = {f and C.snap(f, a) or a, f and C.snap(f, b) or b}
			place.pair = {turn = 1, members = {}}
		else
			place.cells = {f and C.snap(f, place.pos) or nil}
		end
		if #place.cells == 0 then place.cells = {copy(place.pos)} end
		if place.kind == "latch" then
			-- its perch: where its stone stands and its creature wakes
			local c = place.cells[1]
			place.home = {x = c.x, y = c.y - 0.5, z = c.z}
		elseif place.kind == "lurk" then
			-- where its rim and its body stand (as spawn puts a member), facing its
			-- cavern's middle until it turned to a target; the players it gave up
			local c = place.cells[1]
			place.home = {x = c.x, y = c.y - 0.5, z = c.z}
			local s = N.site(place.site)
			place.yaw = s and math.atan2(-(s.x - c.x), s.z - c.z) or 0
			place.gave = {}
		elseif place.kind == "boss" then
			-- her floor for the grooves (any x, z, rounded to its column: the clutch lays
			-- them toward her target, nether_mobs.lua); the facing whose shortest groove
			-- is longest, her facing at the start and the site's check
			place.floor_at = function(x, z)
				return f and (C.grid_feet(f, math.floor(x + 0.5), math.floor(z + 0.5))) or nil
			end
			place.grooves = C.pick_grooves(place.floor_at, place.cells[1])
			if place.grooves.shortest < B.lane_min then
				core.log("warning", ("[grug_mobs] nether: the Cradleback's site %s holds " ..
					"grooves of %d nodes only (%d wanted)"):format(tostring(place.site),
					place.grooves.shortest, B.lane_min))
			end
		end
	end
	places, index, fields = list, C.index(list, CELL), C.fields(list)
	core.log("action", ("[grug_mobs] nether: %d places (%d Cradlebacks, %d packs, %d worms, " ..
		"%d Latchstones, %d Bankbreakers, %d Stillvoice places; Lintel Wardens %d, Widow %d, " ..
		"Plumb Collector %d, brood sacs %d) read in %.0f ms"):format(#list,
		counts.boss, counts.pack, counts.lurk, counts.latch, counts.brute, counts.voice,
		counts.wardens, counts.widow, counts.plumb, counts.sac, (core.get_us_time() - t0) / 1000))
end)
