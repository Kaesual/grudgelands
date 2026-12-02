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
--   * the Cradleback's kill settles through the bosses' ledger (grug_mobs.boss_settle
--     with a credit id: who fought her and stood near, or died in the fight); each of
--     them gets ten branded coins, and the item of the boss-drop band once per
--     character and Nether reset.
--
-- Saved state (upgrade contract §6.2, §6.3): grug_mobs' mod storage `nether_due` (the
-- respawn times by place id), cleared with the Nether reset's world part; player meta
-- `grug_mobs:nether_brood_loot` (the Nether's number of the character's last item),
-- cleared when a character catches up with a reset (register_on_relocate). The
-- creatures themselves are never saved.
local C = grug_mobs.nether_cast
local W, I, B = C.SUTUREMAW, C.WICKLING, C.CRADLEBACK
local storage = grug_mobs.storage
local place_at = grug_core.nether.place_at

local WORM = "grug_mobs:nether_worm"
local IMP = "grug_mobs:nether_imp"
local BROOD = "grug_mobs:nether_worm_boss"
local RIM = "grug_mobs:nether_worm_rim"
local NAME_OF = {boss = BROOD, pack = IMP, lurk = WORM}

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
local function punches(name, factor_of)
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
		local factor = factor_of and factor_of(self, hitter)
		if factor and self.object and type(self.armor) == "number" then
			self.object:set_armor_groups({fleshy = C.armor(self.armor, factor), immortal = 1})
		end
		return resolve(self, hitter, tflp, caps, dir, damage)
	end
end

for _, name in ipairs({WORM, IMP, BROOD}) do
	core.registered_entities[name]._grug_target_veto = veto
end
punches(IMP)
punches(WORM)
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

-- Every death of a member (the shared boundary, before its death clip).
local settle_mob_death = grug_mobs.settle_mob_death
function grug_mobs.settle_mob_death(self)
	local result = settle_mob_death(self)
	local t = self.temp
	local place = t and t.grug_nether_place
	if place and not t.grug_nm_settled then
		t.grug_nm_settled = true
		NP.stats.deaths = NP.stats.deaths + 1
		if place.kind == "boss" and self._grug_boss_id then
			grug_mobs.boss_settle(self._grug_boss_id, self, nil, C.CREDIT_ID)
		end
		place.dead = (place.dead or 0) + 1
		if place.dead >= place.size then
			dues[place.id] = os.time() + C.respawn_of(place.kind)
			save_dues()
		end
	end
	return result
end

-- Each player the ledger credits with her kill (grug_mobs.register_on_boss_kill).
grug_mobs.register_on_boss_kill(function(player, id)
	if id ~= C.CREDIT_ID then return end
	NP.stats.rewards = NP.stats.rewards + 1
	give(player, ItemStack(C.COIN .. " " .. B.coins))
	local meta = player:get_meta()
	local applied = grug_core.nether_reset.applied
	local items = rawget(_G, "grug_items")
	if C.loot_due(meta:get_string(C.LOOT_KEY), applied) and items and items.roll_gear_item then
		local stack = items.roll_gear_item(B.loot_ilvl,
			math.random(100) <= B.loot_gold and 3 or 2)
		local gear = rawget(_G, "grug_gear")
		if gear and gear.initialize_weapon_tooltip then
			gear.initialize_weapon_tooltip(stack, player)
		end
		give(player, stack)
		meta:set_string(C.LOOT_KEY, tostring(applied))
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
local function spawn(place, cell, record, start)
	local pos = {x = cell.x, y = cell.y - 0.5, z = cell.z}
	local name = NAME_OF[place.kind]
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
	if place.kind == "pack" then
		-- A camp member's idle roam (aggro.lua roam_check) round its own spot.
		ent._grug_camp_pos = copy(pos)
	elseif place.kind == "lurk" then
		object:set_yaw(place.yaw)
		grug_mobs.nether_worm_reveal(ent, start or core.get_us_time())
		-- the players this worm gave up stay given up while it lies buried (its wake asks)
		ent.temp.grug_nm_gave = place.gave
	else
		ent._grug_boss_id = C.boss_id(record, place.site)
		grug_mobs.boss_attempt_reset(ent._grug_boss_id)
		ent.temp.grug_nm_grooves = place.grooves
		ent.temp.grug_nm_floor = place.floor_at
		object:set_yaw(place.grooves.yaw)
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

local function lift_rim(place)
	if place.rim then
		place.rim:remove()
	end
	place.rim, place.waking = nil, nil
end

-- Fill `place` if it is empty, due and loaded (a worm's: its rim, buried).
local function fill(place, now)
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
	if core.compare_block_status(place.pos, "active") ~= true then return end
	if place.kind == "lurk" then
		if not rim_up(place) then lay_rim(place) end
		return
	end
	local record = grug_mapgen.nether.record
	for i = 1, place.size - place.dead do
		spawn(place, place.cells[(i - 1) % #place.cells + 1], record)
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
	for _, place in ipairs(C.near(index, pos, RANGE, RANGE_Y)) do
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

-- The places (for the probes): the list, nil before the layout was read.
function NP.places()
	return places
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
	local list = C.places(N.placements)
	local counts = {boss = 0, pack = 0, lurk = 0}
	for _, place in ipairs(list) do
		counts[place.kind] = counts[place.kind] + 1
		local f = N.walk_at(place.pos)
		place.live, place.dead = {}, 0
		if f and place.kind == "pack" then
			place.cells = C.spawn_cells(f, place.pos, place.size, I.spread, avoid)
		else
			place.cells = {f and C.snap(f, place.pos) or nil}
		end
		if #place.cells == 0 then place.cells = {copy(place.pos)} end
		if place.kind == "lurk" then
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
	core.log("action", ("[grug_mobs] nether: %d places (%d mini-boss, %d packs, %d worms) " ..
		"read in %.0f ms"):format(#list, counts.boss, counts.pack, counts.lurk,
		(core.get_us_time() - t0) / 1000))
end)
