--
-- Level & tier engine (combat_stats.md §3/§6, biomes_mobs.md §0).
--
-- Every mob gets its level ONCE, on its first active tick, from the level
-- field at its position; HP/damage/XP are DERIVED from that level and the
-- tier, never hand-written in a mob def.
--
--   HP = 20 + 5*L + 0.66*L^2
--   damage = 2 + 0.3*L + 0.005*L^2   XP = grug_xp.mob_xp(L) = 25 + 5*L
--   elite: x3 HP, x1.8 dmg, x4 XP, armor 80, scale x1.4, gold tint
--   rare:  x2.5 HP, x1.4 dmg, x2 XP, armor 90, scale x2, violet tint
--   boss:  100000 HP flat (fixed apex encounter budget: the dragons, for five
--          players, the user 2026-11-10), normal damage and XP
--
-- ENGINE vs. DEF CONTRACT (the one rule for the whole mod):
--   * HP (hp_min/hp_max/health), damage and XP are ALWAYS engine-owned.
--     A def that hand-sets them is overridden — do not write them.
--   * armor is engine-owned only when the tier says so (elite 80 / rare
--     90) or when the def leaves it nil (then: normal = 100). An explicit
--     def armor at tier "normal" is kept.
--   * Everything else (speeds, view_range, drops, visuals) stays def-owned;
--     the tier visuals (scale/tint) are layered on top of them at runtime.
--   * ONE tier extends that list, and it is spelled out in the TIERS table
--     rather than hidden in a def: the `critter` tier also owns `level`,
--     `fall_damage` and the telegraph flag (see below).
--
-- THE `critter` TIER (biomes_mobs.md §3.0, decided 2026-08-08) is the SECOND
-- documented exception to "stats derived, never hand-rolled" — after the
-- Kraken's `_grug_fixed_level` L70 — and, unlike that one, it is a TIER in
-- this engine and never a hand-set stat in a def:
--   * always level 1 and always 1 HP, whatever the level field says at the
--     mob's position (`level = 1`, `hp_flat = 1` below);
--   * 0 XP flat (`xp_flat`). Critters are scenery and food, never an XP farm.
--   * `fall_damage` off. At 1 HP any 7-node fall is lethal (mobs_redo
--     charges `d - 6`, api.lua falling), which would quietly delete the
--     population in exactly the hilly terrain a travelling player crosses.
--     NB it must be `false`, NOT `0`: mobs_redo tests `if self.fall_damage`
--     and every number — 0 included — is truthy in Lua, so `fall_damage = 0`
--     is a no-op. §3.0 writes "0"; the engine reading is what ships.
--   * never elite or rare (`grug_mobs.set_tier` refuses the promotion) and
--     never telegraphs — hence `telegraph` being a positive TIER flag: a
--     `tier ~= "normal"` gate would hand a rabbit a 2 s wind-up and a x3
--     cone hit.
-- Everything else about a critter (speed 3.4, passive/runaway, the meat-only
-- drop list) stays def-owned like any other mob.
--
-- Persistence note: mobs_redo serializes every plain entity field into
-- staticdata (api.lua clean_staticdata:3546-3558,3626) and re-applies fields whose
-- name is an object-property name (is_property_name:3630-3634,3669-3675) on activation.
-- mobs_redo reads `self.hp_max` first wherever it needs the max (the Round 73
-- HPCAP patches in api.lua), and storing it makes the raised max survive
-- unload/reload for free. Function fields are
-- dropped by the serializer — anything callable must be re-installed on
-- every activation (see ensure_init).
--

local MAX_LEVEL = 60
grug_mobs.MAX_LEVEL = MAX_LEVEL

-- Hard ceilings per level source. The mob field is the 1..60 progression
-- axis; grug_zones.guard_level_at is documented 20..70 (world.md §1: the
-- capital watch is 60+), so capping guards at 60 would silently delete the
-- elite city watch. `_grug_fixed_level` bypasses both (Kraken = 70).
local LEVEL_CAP = {mob = MAX_LEVEL, guard = 70}

-- The multiplier model is `hp`/`dmg`/`xp`; the critter row opts out of two
-- thirds of it with FLAT overrides instead of a multiplier, because "1 HP"
-- and "0 XP" are not a factor of anything — see the header. `level`, when
-- present, fixes the level before the field is ever queried; `telegraph` is
-- the single source of truth for the elite/rare wind-up gate (init.lua's
-- do_custom guard and telegraph.lua's own re-check both ask this table).
local TIERS = {
	normal = {hp = 1, dmg = 1, xp = 1, armor = nil, scale = 1,
		tint = nil, prefix = ""},
	critter = {hp = 1, dmg = 1, xp = 1, armor = nil, scale = 1,
		tint = nil, prefix = "",
		level = 1, hp_flat = 1, xp_flat = 0, fall_damage = false},
	-- Elite scale 1.4 for every elite (Round 28 ruling 9): at 1.6 the city
	-- watch and the royal guards towered over their own king.
	elite = {hp = 3, dmg = 1.8, xp = 4, armor = 80, scale = 1.4,
		tint = "#ffa800:80", prefix = "Elite ", telegraph = true},
	-- Rare between normal and elite (Round 49 ruling 6): tougher than a
	-- normal, weaker than an elite; the size and tint stay its recognition.
	-- UTF-8 written literally: \u{} escapes are LuaJIT-only (luanti-lua.md).
	rare = {hp = 2.5, dmg = 1.4, xp = 2, armor = 90, scale = 2,
		tint = "#a64dff:90", prefix = "★ ", telegraph = true},
	-- Only the dragons stand on this tier (boss_dragons.lua). 100,000 since
	-- Round 73 BOSSHP (the user, 2026-11-10: a dragon for five players; it was
	-- 30,000); above the engine's u16 limit, see ENGINE_HP_MAX.
	boss = {hp = 1, dmg = 1, xp = 1, armor = nil, scale = 1,
		hp_flat = 100000,
		tint = nil, prefix = "Boss "},
}

-- Named leaders (subtypes.lua, design frame §2.4) and the Round 31 camp
-- captains (guard.lua): one size factor and 1.5 times the HP of their level
-- and tier (user, 2026-10-02: 2x was too strong). The one place for both.
grug_mobs.LEADER = {size = 1.15, hp = 1.5}

local function tier_def(tier)
	return TIERS[tier] or TIERS.normal
end

-- Does this tier use the elite/rare wind-up (telegraph.lua)? POSITIVE test,
-- deliberately: the negative form `tier ~= "normal"` silently included every
-- tier added later — the critter being exactly that case (biomes_mobs.md
-- §3.0: "the telegraph gate must be a positive elite/rare test").
function grug_mobs.tier_telegraphs(tier)
	return tier_def(tier).telegraph == true
end

-- mob name -> level/tier config from the def (see register_level_cfg)
local level_cfg = {}

local function round1(x)
	return math.floor(x * 10 + 0.5) / 10
end

-- Derived stats for a level/tier pair. Single source of truth — every
-- other place asks here instead of repeating a formula.
--
-- `hp_flat`/`xp_flat` opt a tier out of the multiplier model for that one
-- stat. The critter tier fixes both reward stats; the boss tier fixes HP while
-- retaining formula-derived damage and XP. Normal/elite/rare keep the
-- multiplier arithmetic. XP is the kill-equivalent unit of grug_xp (Round 28
-- ruling 30) times the tier multiplier.
local damage_scale = tonumber(core.settings:get("grug_mob_damage_scale")) or 1.5
if damage_scale ~= damage_scale or damage_scale < 0 or damage_scale > 10 then
	core.log("warning", "[grug_mobs] invalid grug_mob_damage_scale; using 1.5")
	damage_scale = 1.5
end
function grug_mobs.scale_attack_damage(base)
	return base * damage_scale
end

function grug_mobs.stats_for(level, tier)
	local t = tier_def(tier)
	return t.hp_flat or math.floor((20 + 5 * level + 0.66 * level * level)
			* t.hp + 0.5),
		grug_mobs.scale_attack_damage(round1((2 + 0.3 * level + 0.005 * level * level) * t.dmg)),
		t.xp_flat or grug_xp.mob_xp(level) * t.xp
end

-- A tier's damage factor, for a hit that is a share of the pool instead of
-- the mob's swing (the Rift Spawn's burst, rift_spawn.lua).
function grug_mobs.tier_damage_factor(tier)
	return tier_def(tier).dmg
end

--
-- Nametag (combat_stats.md section 6): neutral white, per viewer through the
-- observer-managed child entity in grug_core/tag_carrier.lua. Con colors stay
-- in the HUD target frame.
--
-- The shared carrier module owns the only player-position snapshot. Settlement
-- work animation also asks this nearest-player view, so keep the old public
-- seam without maintaining a second globalstep.
local nearest_player_d2 = grug_core.nearest_tag_player_d2

function grug_mobs.tag_text(self)
	local hp_max = self.hp_max or 0
	if hp_max <= 0 then
		local prop = self.object and self.object:get_properties()
		hp_max = prop and prop.hp_max or math.max(1, self.health or 1)
	end
	local hp = math.max(0, math.floor(self.health or 0))
	local prefix = tier_def(self._grug_tier).prefix
	-- Elite/rare wind-up warning (telegraph.lua, combat_stats.md §3): a
	-- RUNTIME flag in self.temp, so it can never be serialized into a mob's
	-- staticdata and stick there. telegraph.lua sets/clears it and forces an
	-- update_tag on both edges.
	if self.temp and self.temp.grug_telegraph then
		prefix = "!! " .. prefix
	end
	return prefix
		.. (self.description or self.name or "?")
		.. " [Lv " .. (self._grug_level or 1) .. "] "
		.. grug_core.format_k(hp) .. "/" .. grug_core.format_k(hp_max)
end

-- Per-entity replacement for mobs_redo's mob_class:update_tag (api.lua),
-- which hardcodes a green->red HP color we do not want and which we must
-- not patch. Installing it as an instance field means mobs_redo's own calls
-- reach us: check_for_death (api.lua) calls update_tag on EVERY health
-- change, which is exactly the "update on damage" requirement — no polling
-- and no throttle needed, and no write happens unless the text changed.
--
-- `_grug_tag` is the desired text. Health, telegraph and tier changes write it
-- to the carrier immediately; only players currently in its observer set get
-- that property update, and a later observer receives the carrier's current
-- property when the object is first sent.
local function update_tag(self)
	if not self.object or not grug_mobs.wants_nametag(self) then
		return
	end
	local text = grug_mobs.tag_text(self)
	if text == self._grug_tag then
		return
	end
	self._grug_tag = text
	grug_core.set_tag_carrier_text(grug_mobs.ensure_tag_carrier(self), text)
end
grug_mobs.update_tag = update_tag

--
-- WHO CARRIES A NAMETAG (Round 67 ruling 25): only what a player deals with.
-- Every hostile and neutral mob, guard, king, vendor, trainer, service and
-- quest giver keeps its tag; a critter (disposition `critter`) and a plain
-- settlement citizen (socket role `idle` or `work`, start_npcs.lua) carry
-- none. Nothing else hangs on the tag: the target frame prints tag_text, a
-- critter has no health bar, and the quest marker rides only on a quest
-- giver's carrier (grug_quests npc.lua).
--
local UNTAGGED_ROLES = {idle = true, work = true}

function grug_mobs.wants_nametag(self)
	return self._grug_disposition ~= "critter" and
		not UNTAGGED_ROLES[self._grug_socket_role]
end

--
-- THE SAME TEXT PATH FOR A PEACEFUL NPC.
--
-- The user's finding: a villager's, an elder's or a vendor's nametag was
-- readable from the far side of a settlement while a guard's or a wolf's
-- disappeared at thirty metres, so a busy district was a wall of floating
-- names. The cause was not a different range but the ABSENCE of one: those
-- three families once wrote a static parent nametag. They now share the same
-- carrier and per-viewer observer rule as combat mobs.
--
-- A caller without `tag_text` owns a plain desired string. Observer and
-- lifecycle management are centralized in grug_core's single 1 Hz pass.
--
function grug_mobs.set_plain_tag(self, text)
	if not self.object or type(text) ~= "string" or text == "" then return end
	local carrier = grug_mobs.ensure_tag_carrier(self)
	grug_core.set_tag_carrier_text(carrier, text)
end

-- The shared-snapshot distance, published for the "is anybody watching" test
-- of the settlement work animations
-- (start_villagers.lua). One shared snapshot, refreshed once a second for the
-- whole mob population, is the point of it.
grug_mobs.nearest_player_d2 = nearest_player_d2

--
-- Stat application
--

-- Applies the derived stats to the live entity. `keep_fraction` preserves
-- the current HP percentage (tier promotion of a wounded mob); otherwise
-- the mob ends up at full HP.
-- The derived stats of a live mob: its level and tier, and a definition's
-- HP factor on top (named leaders and camp captains, grug_mobs.LEADER.hp).
local function derived_stats(self)
	local hp, damage, xp = grug_mobs.stats_for(self._grug_level or 1, self._grug_tier)
	local cfg = level_cfg[self.name]
	if cfg and cfg.hp_scale then
		hp = math.floor(hp * cfg.hp_scale + 0.5)
	end
	return hp, damage, xp
end

-- The engine keeps an object's `hp_max` property as u16 (object_properties.h), so
-- the property is written no higher than this; `self.hp_max` stays the game's max
-- and every reader asks it first (mobs/api.lua check_for_death, Round 73 HPCAP).
-- Above it: the dragons (the boss tier's 100,000), the Duewarden at every level and
-- Auditor Nemm from level 57 (x9 since Round 89.2; Flintback, x6, stays below it).
local ENGINE_HP_MAX = 65535

local function apply_stats(self, keep_fraction)
	if not self.object then
		return
	end
	local hp, damage, xp = derived_stats(self)
	local fraction = 1
	if keep_fraction then
		local old_max = self.hp_max
		if not old_max or old_max <= 0 then
			local prop = self.object:get_properties()
			old_max = prop and prop.hp_max or 0
		end
		if old_max > 0 and self.health then
			fraction = math.min(1, math.max(0, self.health / old_max))
		end
	end
	self.hp_max = hp
	self.hp_min = hp -- mobs_redo rolls health in hp_min..hp_max (api.lua mob_activate)
	self.object:set_properties({hp_max = math.min(hp, ENGINE_HP_MAX)})
	self.health = math.max(1, math.floor(hp * fraction + 0.5))
	-- Keep mobs_redo's damage bookkeeping in sync so raising the max does
	-- not read as "was healed" and trigger a spurious damage sound.
	self.old_health = self.health
	self.damage = damage
	self._grug_xp = xp

	local armor = tier_def(self._grug_tier).armor
	if armor then
		self.armor = armor
	elseif self.armor == nil then
		self.armor = 100
	end
	-- mobs_redo also accepts a full armor-group table; never flatten one.
	if type(self.armor) == "number" then
		self.object:set_armor_groups({fleshy = self.armor, immortal = 1})
	end
end

--
-- Tier visuals: scale + tint (combat_stats.md §3 readability rules)
--

local function tint_textures(textures, tint)
	if type(textures) == "string" then
		return textures .. "^[colorize:" .. tint
	end
	local out = {}
	for i = 1, #textures do
		out[i] = textures[i] .. "^[colorize:" .. tint
	end
	return out
end

-- The tier's tint for this mob, or nil. A prototype with `_grug_no_tint`
-- (kings, royal guards and Generals, bosses.lua: the user, 2026-10-20 --
-- they read by size, crown and royal colours, which a tint would muddy)
-- keeps its scale but never the tint.
local function tier_tint(self, tier)
	if self._grug_no_tint then
		return nil
	end
	return tier_def(tier).tint
end

-- Idempotent, and correct across tier CHANGES: the pristine texture list is
-- remembered once (so colorize never stacks) and the scale is applied
-- relative to the scale already in place — mobs:scale_mob(..., true)
-- overwrites base_size/base_colbox/base_selbox, which persist in
-- staticdata, so applying the same factor twice would double the mob.
--
-- Round 67 ruling 26: the scale re-checks the room (room.lua tier_scale). A
-- body that would not fit where the mob stands keeps the size it has, and
-- `_grug_visual_scale` (a plain field, saved with the mob) records the scale
-- actually applied; a mob saved before it carries its tier's scale. The
-- feet stay where they are: scale_mob scales the box around the origin, so a
-- body reaching below its origin (spider, golem) would otherwise grow into
-- the ground.
local function apply_tier_visuals(self)
	local tier = self._grug_tier or "normal"
	local applied = self._grug_visual_tier or "normal"
	if applied == tier then
		self._grug_visual_tier = tier
		return
	end
	local current = self._grug_visual_scale or tier_def(applied).scale
	local scale = grug_mobs.tier_scale(self, current, tier_def(tier).scale)
	local factor = scale / current
	if factor ~= 1 then
		local box = self.base_colbox
		local pos = self.object:get_pos()
		mobs:scale_mob(self, factor, factor, true)
		if pos and box and box[2] ~= 0 then
			pos.y = pos.y + box[2] * (1 - factor)
			self.object:set_pos(pos)
		end
		-- The nametag carrier copied the old box when it was made; the tag
		-- and the HP bar have to ride on the rescaled top, and this sync
		-- moves both.
		grug_core.sync_tag_carrier_box(self.object)
	end
	self._grug_visual_scale = scale
	if self._grug_base_texture == nil then
		self._grug_base_texture = self.base_texture
	end
	local textures = self._grug_base_texture
	local tint = tier_tint(self, tier)
	if textures and tint then
		textures = tint_textures(textures, tint)
	end
	if textures then
		self.base_texture = textures -- reapplied by mob_activate on reload
		self.textures = textures
		self.object:set_properties({textures = textures})
	end
	self._grug_visual_tier = tier
end

-- Replace the PRISTINE texture list of a live mob and re-apply the tier tint
-- on top of it. This is the seam the WP13 visuals lane writes a composed
-- humanoid skin through (grug_visuals.apply_entity): writing `base_texture`
-- directly would either lose an elite's gold tint or, on the next tier change,
-- let apply_tier_visuals colorize an already-colorized string.
--
-- The SCALE is deliberately untouched: mobs:scale_mob is relative and has
-- already run for this tier, so re-applying it here would double the mob.
function grug_mobs.set_base_texture(self, textures)
	if not self or not self.object or type(textures) ~= "table" then
		return
	end
	self._grug_base_texture = textures
	local tint = tier_tint(self, self._grug_tier or "normal")
	local out = textures
	if tint then
		out = tint_textures(textures, tint)
	end
	self.base_texture = out
	self.textures = out
	self.object:set_properties({textures = out})
end

--
-- Level assignment
--

local function resolve_level(self, cfg, tier)
	local t = tier_def(tier)
	if t.level then
		-- Tier-fixed level (critter: always 1). Checked before `cfg.fixed`
		-- and before the field is queried at all — a critter has no level
		-- source, so there is nothing to cap or clamp.
		return t.level
	end
	if self._grug_spawn_level then
		-- Round 28 rulings 34 and 38: a spawn region, a recipe camp or a
		-- named leader hands the mob its level before the first tick
		-- (spawn_regions.lua). It replaces the level field, the def's floor
		-- and the source cap.
		return math.max(1, self._grug_spawn_level)
	end
	if cfg.fixed then
		-- Hand-set level: bypasses the field AND the source cap on purpose
		-- (the Kraken is L70, kraken.lua).
		return math.max(1, cfg.fixed)
	end
	local cap = LEVEL_CAP[cfg.source] or MAX_LEVEL
	local pos = self.object and self.object:get_pos()
	local level
	if pos then
		if cfg.source == "guard" then
			level = grug_zones.guard_level_at(pos)
		else
			-- The gameplay level: a zone's spawn regions where it has a
			-- recipe, else the zone field (grug_core level overlay).
			level = grug_core.mob_level_at(pos)
		end
	end
	-- The field has no value here (open water surface, ocean for guards):
	-- the def floor is the documented fallback.
	level = level or cfg.min
	level = math.max(cfg.min, math.min(cfg.max or cap, level))
	return math.max(1, math.min(cap, math.round(level)))
end

-- The level a mob has, or the one its first tick will give it, without
-- writing it: for a decision taken at spawn time, before ensure_init (the
-- underground elite roll, spawn_policy.lua). nil for a mob without a level
-- config.
function grug_mobs.pending_level(ent)
	local cfg = ent and level_cfg[ent.name]
	if not cfg then
		return nil
	end
	return ent._grug_level or resolve_level(ent, cfg, ent._grug_tier or cfg.tier)
end

-- A registered mob's hand-set level (`_grug_fixed_level`: the kings, the
-- dragons, the rift boss), or nil. Read-only; mobs_redo keeps no `_grug_`
-- field in the entity table, so the map's Bosses layer asks here (Round 47).
function grug_mobs.fixed_level(name)
	local cfg = level_cfg[name]
	return cfg and cfg.fixed or nil
end

-- Called from grug_mobs.register_mob for every mob def. Also normalizes the
-- def's armor so a mob is never armor-less during the single step between
-- activation and its first do_custom tick (mobs_redo builds the armor
-- groups from def.armor at activation; nil would mean "no fleshy group" =
-- invulnerable).
function grug_mobs.register_level_cfg(name, def)
	local tier = def._grug_tier or "normal"
	level_cfg[name] = {
		min = def._grug_min_level or 1,
		max = def._grug_max_level,
		source = def._grug_level_source or "mob",
		fixed = def._grug_fixed_level,
		tier = tier,
		xp_override = def._grug_xp_reward,
		-- Like xp_override: mobs_redo copies only its field whitelist into the
		-- entity table, so a def's `_grug_no_coin_bag` lives here (Round 46).
		no_coin_bag = def._grug_no_coin_bag == true,
		hp_scale = def._grug_hp_scale,
		-- A sub-type's tier is authored data (subtypes.lua, Round 28 ruling
		-- 35): no spawn roll a base family carries may promote it.
		authored = def._grug_authored_tier == true,
	}
	def.armor = tier_def(tier).armor or def.armor or 100
	-- Def-time normalization, exactly like the armor line above and for the
	-- same reason: the value has to be in the def BEFORE mobs:register_mob
	-- copies its field whitelist into the entity table (api.lua mobs:register_mob
	-- `fall_damage = def.fall_damage`), because a nil there falls through the
	-- class metatable to mobs_redo's default of `true`. `false` and not `0`
	-- — see the header.
	if tier_def(tier).fall_damage == false then
		def.fall_damage = false
	end
end

--
-- RE-ASSERT THE DERIVED MAXIMUM ON EVERY ACTIVATION, because mob_activate loses
-- it (playtest round 1, 2026-09-15: "Elite Accord Guard [Lv 60] 945/10").
--
-- `hp_max` is in mobs_redo's `is_property_name` table (api.lua), so the
-- staticdata loop writes it to the OBJECT and never back onto `self`
-- (api.lua is_property_name). Two consequences, and the second is the bug:
--
--   1. `self.hp_max` is nil for the whole of every activation after the first,
--      so `tag_text` and aggro.lua's leash heal fall back to the property.
--      (Since Round 73 HPCAP the staticdata loop keeps the saved `hp_max` on
--      `self` as well, because the property stops at 65535; this function
--      still re-derives it.)
--   2. The NEXT save therefore carries no `hp_max` at all -- `clean_staticdata`
--      serializes the fields that exist -- and on the activation after that the
--      object keeps `initial_properties.hp_max`, which for a def that does not
--      set one is mobs_redo's own default of 10 (api.lua mobs:register_mob). A level-60 elite
--      guard then reads 945/10, and its first damage is clamped to 10 by
--      check_for_death's "make sure health isn't higher than max"
--      (api.lua check_for_death). That is two reload cycles, which is why it looked random.
--
-- Fixing it where the max is OWNED rather than in the vendored api.lua: the
-- level and tier are persisted plain fields, so the derived max is a pure
-- function of what came back, and re-deriving it is idempotent. The health is
-- deliberately NOT touched except to bring a value above the max down: a wounded
-- mob stays wounded across a reload.
--
local function reassert_max(self)
	local hp, damage = derived_stats(self)
	-- Startup settings also apply after a current-world entity reactivation.
	self.damage = damage
	if self.hp_max == hp and self.hp_min == hp then
		return -- steady state: two comparisons and nothing else
	end
	self.hp_max = hp
	self.hp_min = hp
	self.object:set_properties({hp_max = math.min(hp, ENGINE_HP_MAX)})
	if (self.health or 0) > hp then
		self.health = hp
		self.old_health = hp
	end
end

-- First-tick initialization + per-activation re-hooks. Cheap enough to call
-- on every step: two field comparisons in the steady state.
function grug_mobs.ensure_init(self)
	local cfg = level_cfg[self.name]
	if not cfg then
		return
	end
	if not self._grug_home then
		-- Evade home (combat_stats.md §4, aggro.lua leash_reset): where this
		-- mob RUNS back to when it ends a chase further out than its own
		-- radius. NOT the leash distance itself — that is measured from where
		-- each chase began (temp.grug_chase_anchor), so a mob can never
		-- out-drift its own leash by wandering. Plain field -> the home is the
		-- FIRST activation position and survives unload with the mob.
		local pos = self.object and self.object:get_pos()
		if pos then
			self._grug_home = {x = pos.x, y = pos.y, z = pos.z}
		end
	end
	if not self._grug_level then
		-- Plain fields persist via staticdata, so this runs exactly once
		-- per mob, not once per activation.
		-- The tier is settled FIRST: a tier can fix the level (critter), so
		-- resolve_level has to be told which one applies. `self._grug_tier`
		-- may already be set when the rare spawner promoted this entity
		-- before its first tick (set_tier).
		self._grug_tier = self._grug_tier or cfg.tier
		self._grug_level = resolve_level(self, cfg, self._grug_tier)
		apply_tier_visuals(self)
		apply_stats(self, false)
	elseif self.object and not (self.temp and self.temp.grug_max_asserted) then
		-- Already levelled, i.e. this is a reactivation: put the derived maximum
		-- back (see reassert_max -- mob_activate never restores the field).
		-- Once per activation (Round 30 P2, perf review 2026-10 #6): mob_activate
		-- starts every activation with a fresh `temp`, and after this call
		-- hp_max, hp_min and damage cannot drift from derived_stats. Those are
		-- a pure function of the level, the tier and the definition's static
		-- hp_scale; the level and tier change only through set_tier and
		-- relevel, which both re-derive all three through apply_stats, and
		-- nothing else writes the three fields.
		reassert_max(self)
		if self.temp then self.temp.grug_max_asserted = true end
	end
	if self.update_tag ~= update_tag then
		-- Function fields and the static-save=false carrier never survive an
		-- unload. Re-install the method, drop the persisted text cache and write
		-- the current text to the fresh carrier. Its observer set starts empty;
		-- the central one-second pass assigns nearby viewers.
		self.update_tag = update_tag
		self._grug_tag = nil
		-- Once per activation, with the level settled above: the name the
		-- names file gives this mob (names.lua, Round 38).
		if grug_mobs.apply_name then grug_mobs.apply_name(self) end
		update_tag(self)
	end
end

-- XP a player earns for killing this mob, before the split (Round 46
-- ruling 5, grug_xp.kill_xp: the player's own-level kill equivalent times
-- the level-difference factor, 0 at the gray line, times the tier
-- multiplier). Without a player level: the mob's own-level value.
-- An explicit `_grug_xp_reward` in the def wins (Kraken: 0 = never a farm).
function grug_mobs.kill_xp(self, player_level)
	local cfg = level_cfg[self.name]
	if cfg and cfg.xp_override ~= nil then
		return cfg.xp_override
	end
	if player_level == nil and self._grug_xp ~= nil then
		return self._grug_xp
	end
	local level = self._grug_level or 1
	if player_level == nil then
		local _, _, xp = grug_mobs.stats_for(level, self._grug_tier)
		return xp
	end
	local t = tier_def(self._grug_tier)
	return t.xp_flat or grug_xp.kill_xp(level, player_level, t.xp)
end

-- Whether this mob's kill never rolls a coin bag (aggro.lua drop_coin_bag):
-- its definition's `_grug_no_coin_bag` (the Kraken, read at registration) or
-- the live mob's own field (set per mob, e.g. a depth-pulse arrival).
function grug_mobs.no_coin_bag(self)
	if self._grug_no_coin_bag then return true end
	local cfg = level_cfg[self.name]
	return cfg ~= nil and cfg.no_coin_bag == true
end

-- The one no-XP predicate (Round 46): this player's kill XP for this mob
-- before the split, 0 for every case that pays nothing -- the gray line
-- (grug_xp.is_gray, also over a `_grug_xp_reward`), a mob of the player's own
-- faction, a critter (tier xp 0) and a `_grug_xp_reward` of 0 (the Kraken,
-- the reed angelfish). The kill settlement (init.lua award_kill_xp) pays it
-- and the target frame shows a mob gray with "(no XP)" exactly when it is 0.
function grug_mobs.player_kill_xp(self, player, player_level)
	player_level = player_level or grug_xp.get_level(player)
	if grug_xp.is_gray(self._grug_level or 1, player_level)
			or grug_factions.same_faction(player, self.object) then
		return 0
	end
	return grug_mobs.kill_xp(self, player_level)
end

-- Promote/demote a live mob to a registered tier: applies the
-- multipliers, scale, tint and nametag. Idempotent, and safe to call before
-- the mob's first tick (the tier is stored and picked up by ensure_init).
-- Used by the rare spawner and by any def-independent tier decision. A
-- critter and a sub-type (authored tier) keep the tier of their definition.
function grug_mobs.set_tier(ent, tier)
	if not ent or not ent.object then
		return
	end
	-- "Never elite or rare" (biomes_mobs.md §3.0). Enforced on the ENGINE
	-- side rather than trusted to every caller: the rare spawner picks by
	-- mob name today, but a future elite roll must not be able to turn a
	-- 1 HP rabbit into a x3-HP telegraphing elite by accident.
	local cfg = level_cfg[ent.name]
	if cfg and (cfg.tier == "critter" or cfg.authored) then
		return
	end
	ent._grug_tier = TIERS[tier] and tier or "normal"
	if not ent._grug_level then
		return -- not initialized yet; ensure_init applies everything at once
	end
	apply_tier_visuals(ent)
	apply_stats(ent, true) -- keep the wounded fraction
	update_tag(ent)
end

-- Round 28 rulings 34 and 38: give a live mob a new level, tier untouched
-- (spawn_regions.lua hands a region's, camp's or leader's level). Before the
-- first tick only the field is written and ensure_init applies it; a mob
-- that already levelled (families with a composed look level during
-- activation) gets its stats re-derived at the same wounded fraction, its
-- name and tag refreshed and its composed look (armour bracket) recomposed.
-- Unlike set_tier it applies to every tier, authored sub-types included.
function grug_mobs.relevel(ent, level)
	if not ent or not ent.object then
		return
	end
	ent._grug_spawn_level = level
	if not ent._grug_level or ent._grug_level == level then
		return
	end
	ent._grug_level = level
	apply_stats(ent, true)
	-- A name may change with the level band (names.lua, Round 38).
	if grug_mobs.apply_name then grug_mobs.apply_name(ent) end
	update_tag(ent)
	if grug_mobs.refresh_visual then
		grug_mobs.refresh_visual(ent)
	end
end
