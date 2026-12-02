# Combat, Attributes & Progression Mechanics

Decided spec (last revised 2026-09-18; established 2026-08-06).
Implementation: WP3 (classes/stats pipeline),
WP4 (abilities/threat tools), WP6 (mob tiers/speed), WP5+WP7 (item/
consumable values), WP35 (weapon slot and the two-handed rule), WP38
(native swing/proc timing) and WP39 (current-ray hostile authority, reticle,
diagnostics and swept projectiles; shipped 2026-08-10). Damage pipeline and
threat live in `grug_core`.

Core principles:

- We think in **skills + items**: skills are acquired and improved through
  the class skill tree (**1 talent point every 2 levels, the first at level 2
  — 30 points at level 60**, user ruling 2026-09-16); items carry
  stats/enchantments. The trees the points are spent in are
  [skill_trees.md](skill_trees.md). No talent raises a stat cap or
  multiplies the armor rating; every cap below holds for everyone.
- **One readable level curve**: player pools and normal-mob HP share the
  rounded `20 + 5L + 0.66L²` base. Class factors, percentages and gear form
  visible secondary axes; level itself does not hide inside attributes.
- Simplify known mechanisms, keep the recognizability.

## 1. Attributes

Three attributes, **automatic per-class growth** (no manual point
allocation in the MVP; can be added on top later without breaking
anything). Item enchants (+Str etc.) are the player-driven part.

| Attribute | Effects |
|-----------|---------|
| Strength | non-Scout melee damage |
| Intelligence | spell damage; from gear also healing/absorbs |
| Dexterity | crit chance, dodge chance, Scout melee/ranged damage |

- Base at level 1: **10 / 10 / 10** (Str/Int/Dex), all classes.
- Growth per level (4 points): **Warrior +3 Str / +1 Dex · Mage +3 Int /
  +1 Dex · Priest +1 Str / +2 Int / +1 Dex · Scout +1 Str / +1 Int / +2
  Dex** ([scout.md](scout.md)).

## 2. Player formulas

- **Class-neutral base pool** `P(L)` =
  `round(20 + 5×L + 0.66×L²)`, with `L` clamped to 1–60.
- **Max HP** = `round(P(L) × class factor × (1 + gear% + talent%))`.
  Class factors are Warrior **1.20**, Scout **1.00**, Priest **0.80**,
  Mage **0.80** (since 0.53.0; `grug_classes.get_hp_class_factor`).
- **Mana** = `round(P(L) × (1 + gear% + talent%))` for Mage/Priest.
  The Warrior uses flat Rage 0–100. Strength never adds HP and Intelligence
  never adds mana.
- **Melee damage** = weapon damage + melee attribute/10 (fractions included
  since Round 33; the assembled damage is floored once at settlement), where the
  attribute is Dexterity for Scout and Strength for other classes. Since 2026-08-08,
  **"weapon damage" has a source: the melee weapon** — the item in the
  WEAPON SLOT, or for the Scout the Melee offhand (Round 28 ruling 25;
  `inventory_equipment.md` §2) — the single, fixed source for every
  sword-type skill, with **no fallback to the wielded item**. An empty slot
  swings for the **bare-handed baseline**: the hand's own damage and its
  own interval, read from the registered hand item rather than assumed.
- **Spell power** = Int/10, fractions included (Round 33). It is the flat
  term of damaging spells; like every damage it is floored once after the
  level scalar (Round 36: spells no longer round before it).
- **Spell base** (Round 46 ruling 10) = `0.5 × round(4 + 0.35L) + 0.5 ×
  round(4 + 0.35 × ilvl)`: half the level baseline weapon, half the staff or
  wand in the Weapon slot at its own item level, without the family factor
  (the staff's ×1.2 is melee only). An own-level staff or wand therefore
  gives exactly the level baseline; a first-tier weapon (ilvl 1) gives 9.5
  instead of 15 at level 30 and 14.5 instead of 25 at level 60. No usable
  caster weapon in the slot (empty, another family, broken) adds 0: the
  spell base is the level half alone, half of today's (the user,
  2026-10-12; Mage and Priest start with the Bronze Staff). Every Mage and
  Priest damage spell adds spell power to it (`grug_core.spell_base`): that
  sum is the Mage's unit D (the untalented Fiery Spark hit) and the
  Priest's spell unit, and each spell is a coefficient of it (classes.md
  §4, §5). The Priest's talent adds "of a base hit" are `B(L) × S / Bw(L)`,
  a **spell base hit**: exactly `B(L)` with an own-level staff or wand,
  scaled like the spell with an older one, half without one (the user,
  2026-10-12). The Warrior's and the Scout's talent adds are shares of their
  units S, R and M ([skill_trees.md](skill_trees.md) §2.10); healing keeps
  the support factor.
- **Support factor** (Round 36) = `1 + gear Int / 10 / B(L)` on
  pool-derived healing and absorbs, where gear Int is the Intelligence above
  the class's own level growth (`grug_classes.get_support_factor`). Gear
  Intelligence counts as it counts for a Mage's Fireball; without it a
  character heals or absorbs exactly the listed pool share.
- **Timed spell damage** is a separate percentage multiplier on the fully
  assembled hostile spell formula. It never enters spell power and therefore
  never raises healing or absorbs.
- **Damage level scalar** = `P(L) / (8 × B(L))`, where
  `B(L) = round(4 + 0.35L) + (10 + 3(L−1))/10` is the own-level
  baseline sword plus Warrior melee bonus (the Strength term keeps its
  fraction like live damage, Round 34, so same-level damage meets the fit
  exactly). Damage assembles weapon/ability,
  attribute and talent terms before this scalar and floors once at
  settlement; a positive authored damage value settles to at least 1.
  `B(L)` is also "a base hit": Charge's 12 % and the Priest's talent adds
  are shares of it, so they keep their share at every level
  ([skill_trees.md](skill_trees.md) §2.10, Round 35); the Priest's adds
  use the spell base hit above (Round 46).
- **Support values are already level-derived and are never level-scaled a
  second time.** Heal is 25 % of `P(L)`, Shield 24 %, each Mend tick 7 %
  (Round 53, before talents). Multiply that pool share by the support factor, then pass the
  resulting absolute amount unchanged through `scale_player_value` and the
  existing `heal_player`/`add_absorb` seams. Percentage consumables likewise
  derive once from the relevant final pool and bypass the damage scalar.
- **Mana costs** are rounded percentages of the unmodified `P(L)`, minimum 1.
  HP/mana enchants and pool talents therefore change capacity, not spell cost.
- **Weapon item level has exactly one damage axis:** the authored weapon curve
  `round(4 + 0.35 × ilvl)` (then the weapon-family factor). Combat applies no
  second ilvl multiplier. Character level still supplies the shared damage fit.
- **Endgame headroom**: own-level quest/craft gear is the baseline. Boss
  drops and crowned items reach item level **65 / 70** (the General 65, Kings,
  dragons and a crowned T6 item 70; round70-plan.md §2.10).
  At L60 the 1H weapon values are 25 / 27 / 29 damage for ilvl 60 / 65 / 70.
  Enchant values grow with item level ([item_tiers.md](item_tiers.md) §1.1):
  a fully damage-enchanted level-60 Warrior gains about **+47 % / +57 % /
  +69 %** at item level 60 / 65 / 70, the order of the intended +50–60 %
  ceiling; the Scout's set +49 / +59 / +69 % (Round 36's Dexterity curve)
  and the Priest's heal set match it (item_tiers §1.3). These
  are itemization ceilings, not extra level-curve terms.
- **Higher-mob-level damage malus** (Round 70): against a mob `gap` levels above
  the player, from the first level, multiply player damage by
  `max(0.25, 1 − 0.05×gap)`: 0.85 at 3 levels, 0.75 at 5, 0.50 at 10, the floor
  0.25 from 15. It is part of the same final damage multiplication and
  is floored only once with the level scalar (`grug_core.level_malus`).
- **Crit** = 5% + 0.05%×Dex, **cap 30%**; a crit deals **×2** damage, and a
  healing crit heals ×2 (Round 33, [item_tiers.md](item_tiers.md) §1.0).
  Area hits and splashes never crit (`deal_ability_damage`'s
  `opts.no_crit`, Round 53: Ice Wave, Ice Nova, Meteor, Fire Rain, Winter
  Field, Fireball's splash, Censure, Flourish, Split Shot's splash), nor do
  the Priest's support, Word of Ruin's heal and Retort's Recover
  ([classes.md](classes.md) §2).
- **Dodge** = 0.1%×Dex, **cap 30%**; a dodge avoids the hit entirely
- Player armor is a numerical **rating** evaluated against the attacker's
  level. It is not itself a percentage; endgame plate and shields remain useful
  against enemies above level 60.
- **Shown ×10** (Round 78 ruling 12): the rating carries one decimal inside
  and every text shows it ten times larger as a whole number
  (`grug_gear.format_armor`): tooltips, the Character page, enchants, ability,
  talent and elixir texts. The formulas below use the inner unit; Help states
  the same formula in shown units (`200 + 5 × L`, 85 per level above 60).
- **How armor resolves** (rating model adopted 2026-09-20): armor rating sums
  over head/chest/legs/feet, an equipped shield, affixes, statuses and
  talents. Which armor a
  character may wear at all is the class rank of
  `inventory_equipment.md` §2.
  - For attacker level `L >= 1`, `K(L) = 20 + 0.5×min(L,60) +
    8.5×max(L−60,0)`. Reduction is
    `min(0.70, rating / (rating + K(L)))`. All raw rating enters that formula;
    only the resulting reduction is capped. Overcap rating against an
    equal-level enemy therefore remains useful against a stronger enemy.
  - The attacker level is the live Grudgelands mob/NPC level, the attacking
    player's character level in PvP, or the immutable attacker level stamped
    onto a projectile. Unattributed and environmental damage has no attacker
    level and bypasses armor.
  - **Talents and skills add rating, never multiply it** (since Round 53):
    Ironbound adds a share of `K(L)` at the character's own level, Rime
    Mantle and Unbroken a status `armor` for their duration (shares of
    `K(L)` as well). The old Unbroken capstone's ×1.65 and its low-HP
    rating went with the old trees. The one multiplier is the Dwarf's
    racial "Thick Skin" (0.53.1, world.md §7): a positive total ×1.05,
    taken in the same rating combat and the Character page read.
  - It applies **only to `reason.type == "punch"`**. There is no
    damage-type system, so that IS the whole definition of "physical":
    fall damage, drowning, lava and starvation are never reduced by a
    breastplate.
  - **Resolution order** for an ordinary punch in the central hp-change
    modifier: **dodge (cancels the hit entirely) → Grudgelands-mob pressure
    fit → armor → absorb shield.**
    Foreign entities without a Grudgelands level bypass the pressure fit.
    Authoritative swing abilities assemble gear, the class melee attribute and a selected proc,
    then apply the level scalar and mob-level malus once before crit and armor.
    Raw native tool/fist punches cannot initiate player combat against mobs or
    players. Authoritative attacks enter the modifier for dodge and absorb
    using a namespaced `custom_type` that skips
    only the already-performed armor step. Fall damage is separate: a native
    negative fall change of `r` settles as `ceil(max_hp × r / 20)`. Native zero
    stays zero and there is no 100%-of-pool cap. This preserves the engine's
    impact-derived input rather than reconstructing block distance (no race
    changes it since 0.53.1). Armor, dodge and the absorb shield never
    apply (see "Environmental damage" below). For hits, a shield therefore always soaks *post*-mitigation
    damage, i.e. shield points are worth full damage rather than pre-armor
    damage.
  - **Rounding: the reduced damage rounds up**, so armor alone can never
    turn a landed hit into 0 — however much of it a tank stacks, the hit
    still costs at least 1 HP.
- **Every equipment slot enforces the item's level requirement**
  min(item level, 60) (Round 33, round33-plan.md §2.2): weapons, the
  Scout's Melee offhand, armour, shields, spellbooks and trinkets alike;
  base items require their base item level 1 / 11 / 21 / 31 / 41 / 51
  (the ladder, Round 45), boss drops above item level 60 level 60. The
  definition carries `_grug_req_level`, a dropped, upgraded or crowned stack
  its own `grug_req_level` (`grug_inventory/equipment.lua`, the allow
  callback; `grug_quality`);
  weapon base damage ≈ 4 + 0.35×level (level-60 weapon ≈ 25; itemization
  details → items/crafting design).
- **Consumables use the same `_grug_ilvl` decision helper.** Food, potions and
  elixirs are refused on use below that character level with `Requires level
  N.`, consume nothing, and may not duplicate the comparison or level source.

Anchors (computed):

| Level | Base pool | Warrior HP | Priest HP | Mage HP | Caster mana | Warrior Str |
|------:|----------:|-----------:|----------:|--------:|------------:|------------:|
| 1 | 26 | 31 | 21 | 21 | 26 | 10 |
| 10 | 136 | 163 | 109 | 109 | 136 | 37 |
| 30 | 764 | 917 | 611 | 611 | 764 | 97 |
| 60 | 2696 | 3235 | 2157 | 2157 | 2696 | 187 |

Crit/dodge are server-side rolls in our own damage pipeline (`grug_core`,
mcl_damage-style, unified damage reasons). Flat caps, no
diminishing-returns curves.

Equipment sources and ordinary affixes add before final
consumer caps. Crit and Dodge remain capped at 30%; armor reduction is capped
at 70% after the attacker-level formula. Raw armor rating is never discarded.
The Character UI exposes effective Crit/Dodge, the resulting armor rating and
its reduction against enemies of the character's own level −5, ±0, +5 and +10
(Round 88; Armor's detail). The Help page keeps the general formulas, cap
rules and multiplier explanations, not the Talents header. These displays do
not change with the selected target or the last attacker.
No talent or skill overrides the reduction cap.

The Character page's Stats mode (Round 88, the user's ruling 8; layout in
[inventory_equipment.md](inventory_equipment.md) §1) lists maximum HP and
mana, or HP and fixed Rage, Strength, Intelligence and Dexterity (with their
effect on hover), Armor, Dodge and Crit. A selected row's detail shows the
stat's direct effects (melee bonus, spell power, healing and absorb factor,
Crit and Dodge from Dexterity, reductions) and where its value comes from:
the pools as the calculation (base pool × class factor × each percentage),
the others as base, level growth, each equipment slot, talents and effects.
Every number comes from the accessors combat reads. The HUD bars display
current pool values.

Active timed statuses are an additional stat source. `grug_core.set_status`
accepts only `hp_pool_percent`, `mana_pool_percent`, `crit_percent`, `armor`
and `spell_damage_percent`; unknown keys reject the whole status. Values sum
across active status ids before the ordinary caps. `armor` means rating, not a
percentage. Replacing the `food` status
therefore replaces its contribution, while a future `elixir` status stacks
with it even on the same key. HP/mana pool percentages use the same base,
class factor and final rounding as talent percentages. Every modifier change,
expiry and clear runs the normal stat refresh: maximum HP is updated and
current HP clamped, the private mana ledger is clamped, and the resource HUD
and open Character page refresh. `spell_damage_percent` is consumed only by
hostile spell damage formulas; unlike Intelligence spell power, it has no
effect on support formulas.

There are no target-race systems: the PvP weapon counter and the Warding
Draught were removed in Round 33.

### Environmental damage, deaths and shore movement

Environmental damage to players scales with the **actual** pool
(`player:get_properties().hp_max`, maximum HP below). Mobs follow the same
idea (Round 28 ruling 6), see "Mobs" at the end of this list.

- A player whose head point is inside an opaque, walkable, non-liquid full
  regular cube takes **floor(5% of maximum HP) per second, minimum 1 HP**.
  Thin doors, panes, shutters, meshes, non-walkable plants, liquids and nodes
  explicitly opting out do not suffocate. The
  character-creation stasis state and players holding the `noclip` privilege
  are exempt. The head point is the eye height above the feet, but never
  above the top of the player's collision box: on foot the eye is inside the
  box, while a rider's eye height is the mount camera's (0.45.1, `mounts.md`),
  so a rider's head point stays at the sit box's top, inside the mount's body.
- **Lava** (Round 24 ruling 24): **ceil(20% of maximum HP) per second**. The
  engine's once-per-second node-damage tick keeps its cadence, but its flat
  `damage_per_second` (8) is replaced, not added to. The engine picks the
  strongest damaging node among the player's body points, so standing in
  several lava nodes is still one hit per second. A full pool therefore lasts
  at most five ticks.
- **Pool-damage nodes** (Round 36): a node in the group `grug_pool_damage`
  hurts by that percent of the maximum HP per second, rounded up, the same
  replacement of the engine's flat tick as lava (`grug_core.node_pool_damage`).
  The rift's void is **11 %**, about nine ticks from a full pool at any level;
  armour never reduces it, the absorb shield soaks it.
- **Drowning** (ruling 24): once the engine has run the breath out (it removes
  one breath every 2 s while the head is in a `drowning` node), the player
  takes **ceil(10% of maximum HP) per second** — at most ten ticks from a full
  pool. The engine's own flat drown hit (every 2 s) is cancelled; Grudgelands
  deals the per-second tick instead, under the engine's own conditions (head
  node with `drowning > 0`, zero breath, not immortal, the `drowning` player
  flag on). Lava also has `drowning`, so a submerged head in lava takes both.
- **The Nether's hazards** (Round 90, `grug_nether`): **Nether lava** is a
  node of its own that never flows, in the `lava` group, so it is lava for
  every rule here (20 % a second, the absorb shield and armour never reduce
  it, the fire death line; mobs 20 %). **Poison water** is a pool-damage
  node of **5 %** a second (ruling 4), drowning like water; the shield soaks
  it as the rift's void. A **gas burst** costs **ceil(25 % of maximum HP)**
  once per burst to every player inside the cloud and to no creature (the
  user's ruling 13, Round 90 FIGHT: gas is something players dodge, not a
  weapon against the creatures); armour does not reduce it,
  the absorb shield soaks it; it names nobody, so a kill an enemy prepared
  stays theirs, and has its own death line, as poison has. **Glowing
  brimstone** in a floor (Round 90 GEN2, the user's ruling 18) costs a player
  standing on it **ceil(5 % of maximum HP)** a second (the 1 s player visit:
  its elapsed time rounded to whole seconds, as the environment's pool damage
  counts its ticks, at most two a visit after a server stall; the same hazard
  path as the gas: armour does not reduce it, names nobody,
  its own death line) and no creature. None of these throws a boat's rider out
  ([boats.md](boats.md) §6).
- **Dragon arena hazards** (Round 31, `world.md` §4b): ice water **250** and
  ember fissures **350** damage per second, a fixed amount (not a pool
  share) dealt as node damage once a second; ice water also slows. Armor
  never reduces it and it is never PvP contact; the absorb shield soaks it
  like dragon scorch. The dragon's wrath (500 per second to a fight
  participant outside the arena, `world.md` §4b) takes the same path, but
  the absorb shield never soaks it (`grug_core.bypasses_absorb`).
- Fall damage is the pool conversion in §2 above
  (`ceil(max_hp × r / 20)`), the same for every race.
- **Water brakes a fast fall** (the user, 2026-11-16, Round 80): a fall from
  about 30 nodes into deep water stops about 7.5 nodes down (it is below the
  no-damage landing speed after 6.5 nodes), a 60-node fall after about 14.5;
  shallower water does not protect from such a fall. The game's
  `minetest.conf` sets `movement_liquid_fluidity_smooth = 0.75` (engine
  default 0.5), a server setting every client receives; measured with
  `tools/r80_fixes/water_drop.sh` (the numbers in the setting's comment and
  the [Round 80 plan](../planning/round80-plan.md#completion-2026-11-16)). It brakes falls into every liquid a player moves in:
  lava, the rift void and the dragon arena's Ice Water stop a fall somewhat
  sooner too (their damage is unchanged). Swimming and the slow sinking are
  unchanged.
- **Armor never reduces** fall, lava, drowning or suffocation (armor is
  punch-only, §2). **The absorb shield never absorbs fall, lava or drowning
  damage** (nor the dragon's wrath, nor the max-HP clamp of an expiring HP
  buff or a gear swap, which is no damage at all); other sources (hits, suffocation, authored ground effects such as
  dragon scorch) still consume it. Both shares round up and deal at least 1 HP
  for any positive pool.
- **Mobs** (Round 28 ruling 6): environmental damage to a Grudgelands mob is a
  share of its `hp_max` per environment tick (mobs_redo ticks once per
  second), rounded up and at least 1 HP: **sun 5 %** (every mob with
  `light_damage > 0`, inside its light window), **lava 20 %**, **fire 10 %**,
  **water 10 %** (only mobs that water hurts) and **suffocation 5 %**. Fall
  damage has the player's shape, **`ceil(hp_max × (d − 6) / 20)`** for a fall
  of `d` nodes (after the floor's `fall_damage_add_percent`). The per-mob
  definition values (`light_damage`, `lava_damage`, `fire_damage`,
  `water_damage`, `suffocation`, `fall_damage`) are only on/off switches.
  **Elite and rare** tiers take **half**; the **boss tier (dragons), the
  kings and the PvP fortress Generals are immune**. Other `damage_per_second` nodes and `air_damage` keep
  mobs_redo's flat amounts. *Why:* flat amounts made high-level mobs nearly
  immortal (an L30 zombie, 764 HP, needed 6.4 minutes in the sun; now 20 s).
  Implementation: `grug_mobs/env_damage.lua`, called from `mobs/api.lua`
  `do_env_damage()` and `falling()`.
- Every player death sends exactly **one** short English line to all players.
  The selected template distinguishes fall, drowning, lava/fire node damage,
  the Nether's poison water and gas (causes their mod registers,
  `grug_core.register_death_cause`), suffocation, a mob punch (using the mob's display name), a player punch
  (using the player name) and an unattributed fallback.
  A projectile (arrow, fireball, the bog witch's hex bottle, dragon breath)
  names its shooter; when the shooter is gone it uses the projectile's own
  readable label ("an arrow", "a fireball"). No entity's technical name ever
  appears; an entity without a readable name is "a hostile creature". Boss
  encounters credit a projectile death to its shooter the same way
  (Round 28 ruling 17).
- **Shore-height ruling (2026-09-17):** shore exits have zero vertical rise:
  the first cardinal dry-land surface beside exposed surface water is exactly
  level with the water surface. Road bridges, decks and fords are
  functional-edge exceptions and keep their own road grade. The zero-rise rule
  is required because Luanti forces a swimming, non-grounded player to **0.2**
  effective stepheight regardless of the property
  (`reference_projects/luanti/src/client/localplayer.cpp:322`).

### Melee timing and aim authority (shipped 2026-08-10, WP39)

Swing ability timing, aim and skill charge timing are separate. The equipped
weapon supplies damage and `full_punch_interval`; the current crosshair ray
supplies the target; each selected swing skill supplies only its optional
charged effect. Enemy target memory is UI state and never supplies aim.

- **Skill items keep native interaction, not native combat damage.** All
  skills preserve native empty-hand digging and first-person LMB animation.
  Node/object press events supplement sampled controls; a fresh press may
  pick up one visible drop within 4 m. Native enemy punch packets are input
  only and cannot create damage, rage, threat, wear or procs by themselves.
  Dropped items never block the combat ray: a hostile behind loot is aimed
  at, struck and shown red as if the loot were not there.
  `classes.md` §2b owns current input arbitration and accepted engine limits.
- **One server-authoritative clock owns all swing-ability damage.** LMB held
  with a swing selected allows attempts; it never creates partial or fast
  ability damage. The combat pass has a 0.05 s accumulator threshold but runs
  only on an actual engine step (currently often 0.09 s), so it is not a
  frame-perfect client callback. Early clicks do not move the due time, and
  hold/click-spam have identical maximum DPS. At most one attack starts per
  pass. Normal server-step lateness is carried phase-faithfully into the next
  interval, capped at 0.1 s and half the FPI; lag never replays a backlog.
  Since Round 53 a held cast with a cast interval (the casters' basic
  attacks and Loose) carries the same bounded lateness (`CLOCK_CATCHUP`)
  into its next interval and its own occupied time; a cast after a pause
  carries nothing ([classes.md](classes.md) §2b "Scheduling").
- **Readiness waits for the current ray.** Once the interval expires, the
  weapon remains ready. While LMB stays held, a due pass raycasts from the
  current server eye position along the current look direction to the selected
  swing range (**3 m**). The first visible combat result must be a live
  hostile mob/player; walkable nodes block it. No object, a friendly object, a
  blocker or out-of-range aim is an **aim miss**: no damage/rage/threat/cost/
  charge/effect and, crucially, no clock advance. The ready attack fires on the
  first pass that observes a valid hostile under the crosshair.
- **A valid attack consumes the interval before outcome resolution.** Once the
  server has a valid ray target, it advances the clock and starts one full
  claim-once punch. A later evade, immunity, PvP refusal, dodge, full absorb,
  `do_punch` or CMI rejection is a **combat miss**: it still consumes the weapon
  interval, but keeps the existing no-resource/no-charge/no-effect/no-rage
  result. This prevents a dodging or invulnerable target from being retried on
  every server step.
- **Enemy target memory is presentation only.** A pointed/attempted/accepted
  hostile may refresh the 8 s Target Frame slot. No melee or hostile cast reads
  it back as a target. Moving the crosshair changes the next possible hostile
  immediately; looking away stops damage immediately. Owner lifecycle clears
  enemy and ally memory, but neither memory participates in the weapon clock.
- **The ready signal is a reticle transition, not item wear.** With a swing
  selected, one small gold ring overlays the normal crosshair exactly while the
  weapon is ready. It is absent while the interval runs and for non-swing
  items. It shows weapon readiness only, not target validity or proc charge;
  target validity is the separate crosshair state overlay (`classes.md` §2b). A
  valid attack hides it immediately and expiry shows it once; an aim miss
  leaves it visible. There is no smooth progress animation and no periodic
  inventory rewrite.
- **The melee slot is the sole swing source**: the Weapon slot, or the
  Scout's Melee offhand (Round 28 ruling 25; `grug_core.get_melee_weapon`).
  Ability stacks expose zero
  native combat damage while retaining native hand digging and animation. Their
  charge wear is not equipment wear. The server builds actual attacks from the
  equipped usable melee weapon; cosmetic getters separately retain broken equipment.
  Selected-skill/fallback scheduling and click arbitration are defined in
  `classes.md` §2b. Native tools/fists are not a second combat stream.
- **One accepted full swing resolves once.** Against players the order is
  **slot weapon + melee attribute (Scout Dexterity, otherwise Strength) → selected proc replacement → level scalar (plus
  mob-level malus when the target is a mob) → one crit → armor → integer
  damage → one dodge → one absorb →
  HP**. mobs_redo commits the proc
  only after `do_punch` and CMI accept. Mighty Blow (and Broadstroke's
  primary) is 1.45 × (weapon + melee bonus) plus its talents before crit;
  Hamstring is the ordinary full swing plus its 35 % slow, paid/applied
  only after HP damage lands. The swing callback (`register_on_swing`,
  Round 53) multiplies or adds to the raw damage before the one scaling
  pass (Ruination ×1.15, a readied Retort, Close Dance) and grants its rage
  and effects only on a landed swing ([classes.md](classes.md) §3).
- **Authoritative entry is claim-once.** One opaque token identifies the exact
  attacker and ray-selected target. The matching mob/PvP entry claims it once;
  callback-triggered reentrant punches on the same or another target are
  suppressed before damage/proc work.
- **Accepted mob side effects share the same boundary.** Provocation, loot tag,
  combat/threat/rage callbacks, crit visual and lethal rare/XP credit run only
  after `do_punch` and CMI accept, immediately before health subtraction.
### Hostile casts and projectiles (shipped with WP39)

- **Hostile direct casts require current aim.** Charge, Taunt, Smite,
  Rebuke, Word of Ruin and Final Word accept only a currently pointed valid hostile within their individual range and a
  server line-of-sight check. Enemy target memory is never a fallback. Failure
  to acquire a target spends no resource and arms no cooldown. Friendly
  heal/shield casts resolve through currently pointed valid in-range visible
  ally → self, never ally memory. Looking into empty space selects self
  (user ruling 2026-09-24). Their ray looks past mobs and hostile, protected
  and dead players to the first living friendly player (Round 78: the tank
  behind the boss); nodes still block (`grug_core.combat_ray`'s `friendly`
  option, set by `grug_abilities.aimed_target` for friendly skills: Heal,
  Shield and Mend).
- **All targeted projectiles lock at actual release (Round 17).** The current
  server-validated crosshair hostile must be in range and initially visible;
  no stale enemy memory and no valid target means no shot or mana/ammo payment.
  Mob/boss/guard missiles lock their valid attack target under the same initial
  range/line-of-sight rule, measured the way the shooter's own sight check
  measures it (Round 56): the distance between the shooter's and the
  target's positions against the shooter's shot range (§3), and a ray
  between those positions each raised 0.5 that only a walkable node stops (a
  dragon's breath: its own eye height and the target + 1, as its sight check);
  `grug_core.actor_projectile_lock`. Smite stays immediate; area skills stay area skills.
- The Mage's projectiles (Fiery Spark, Cold Spark, Fireball, Flame Lance)
  fly from a **20 m initial range** at **20 m/s** (Flame Lance 35 m/s) for a
  coefficient of the spell base + spell power ([classes.md](classes.md) §4);
  the basic attacks keep a 1 s cast interval, Fireball a 5 s cooldown.
  Scout arrows have no draw since Round 53: every
  bow skill is an instant shot for a share of R (bow damage + Dexterity
  ranged bonus; Loose 0.95 R, its held cadence 0.85 s divided by the bow's
  own attack-speed affix, never below 0.65 s), floored once after the level
  scalar (Round 35), at a nominal 40 m/s ([scout.md](scout.md) §2).
- **Flight is homing with a launch-time duration** derived from initial
  distance/speed. The visual converges on the moving target. Later movement out
  of range, intervening actors or terrain do not intercept it. Cover protects
  before launch only. No ballistic obstacle navigation or endless pursuit.
- **A mob's fan has one homing shot** (Round 37, user ruling,
  `round37-plan.md` §2.1.5): the dragon breath and a King's volley fire
  three projectiles; only the middle one homes on the locked target, so that
  target takes one hit. The two side projectiles fly their launch direction
  straight: they hit the first living player on their way whom the shooter
  would attack (its acquisition veto), never the locked target, end on the
  first walkable node (the breath leaves its ground patch there) and expire
  after their lifetime or with their shooter (`grug_mobs/verbs.lua`
  `stamp_straight_arrow`). Numbers before and after: `tools/r36_r/numbers.py`.
- **Damage settles once at impact**, through existing armor, dodge, absorb,
  immunity, PvP/evade, attribution, threat and action/wear rules. Geometric
  arrival does not guarantee HP loss. Lost/dead/unloaded/teleported targets
  cancel rather than retarget; respawned/replacement identities cannot be hit.
- Active shots remain bounded and nonpersistent. Every terminal/failure path
  releases its reservation exactly once. Reconnect/respawn cannot inherit old
  session shots. Scout batch creation reserves all siblings before atomic ammo
  payment and shares one action receipt for equipment wear.

### Combat diagnostics (shipped with WP39)

- `/combatdebug on|off` is a permanent, server/admin-only, per-player runtime
  diagnostic. It automatically clears on leave and never persists.
- Disabled means no extra raycast, globalstep, log formatting or particle work;
  existing combat sites perform only the enabled-state branch. Enabled output
  is rate-limited and records input/readiness, ray result and blocker, target/
  range/hostility, attack outcome, proc settlement, and projectile spawn/hit/
  expiry. It is suitable for `debug.txt`, not a player-facing combat meter.

Balance note: the swing-ability DPS baseline remains one full slot-fed swing
per weapon interval while a continuously tracked hostile stays in the current
ray. Aim gaps may delay a ready swing but never bank more than one. Ordinary
tools and fists provide no parallel player-damage path. Contextual input does
not alter the melee damage tables.

### PvP eligibility and flag

Geographic PvP (Round 31, `grug_pvp`; all PvP rules in [pvp.md](pvp.md),
the combat seams here). Two enemy players can harm each
other only while **both are flagged**; no attack, heal or area effect changes
anyone's flag. A player is flagged while standing in contested ground (the
31–60 zones, both islands, every land column at **y = −501 and below**,
depth tier T4 and deeper) or in
enemy territory, for **60 s** after pressing "Flag me for PvP", and for
**60 s** after the last PvP contact. Only the own faction's peaceful territory
clears the location flag, once those timers have run out; deep ocean and the
dragon channels keep the last value. Death clears all three.

- The gate sits in `valid_target` (swings, casts, area effects, projectile
  launch), in the crosshair ray (an unflagged enemy is a blocker with a
  neutral crosshair, reason `protected`) and at impact (`deal_ability_damage`
  and the swing punch). Nothing is paid for a refused target.
- Support is one-way: an unflagged helper cannot cast Heal, Shield or Mend
  on a flagged ally (Heal's splash included); the cast is refused with a
  line and costs nothing (no fallback to the caster). A flagged helper may
  support anyone of the own faction.
- **PvP contact** is hostile player damage that lands (HP lost or absorb
  consumed) for dealer and receiver, and effective support cast on an ally in
  PvP combat for the helper (effects over time count at application only).
  Fighting NPCs is never PvP contact.
- Leaving the game in PvP combat (contact within 10 s) is death: the enemy
  players who landed damage in the last 15 s get the kill at once, and the
  character starts dead at the next join. A server shutdown is not a logout.

## 3. Mobs

Normal tier at level L:

- **HP** = `20 + 5×L + 0.66×L²` · **Damage/hit** =
  `2 + 0.3×L + 0.005×L²`, rounded to one decimal · **XP** = one kill
  equivalent `M(L) = 25 + 5×L` for a player of the mob's own level
  (`grug_xp.mob_xp`); other players get `M(player level)` times the
  level-difference factor (Round 46 ruling 5, `progression.md` "Kill XP").
  There is no other kill multiplier (the Round 16 ×1.5 is gone) and no race
  bonus on kill XP.
- mobs_redo armor: normal 100, **elite 80 (×3 HP, ×1.8 dmg, ×4 XP)**,
  **rare patrol 90 (×2.5 HP, ×1.4 dmg, ×2 XP; between normal and elite,
  Round 49 ruling 6)**, and the registered
  **boss tier (100,000 HP flat since Round 73, 30,000 before; normal damage,
  XP and armor; no telegraph)**. Only the two dragons use the boss tier; a
  king and a General are elites with three times an elite's HP (the
  definition's `_grug_hp_scale`, Round 73: 32,436 at 70, 28,203 at 65); the
  user's group sizes are five players for a dragon and four for a king. The single implementation table and formula
  are the `TIERS` table and `grug_mobs.stats_for` in
  `mods/ENTITIES/grug_mobs/levels.lua`. An underground row's spawn turns
  elite at **4 %** from level 5, never in a start footprint (Round 46,
  [biomes_mobs.md](biomes_mobs.md) "Underground spawns").
- **Three mob classes** (decided 2026-08-08, full rule in
  `biomes_mobs.md` §3.0): **critters** (small animals — always level 1,
  always **1 HP**, **0 XP**, **food-only drops**, **no fall damage**,
  never elite/rare; a `critter` tier in the level engine, the second
  documented exception to "stats derived, never hand-rolled" after the
  Kraken), **passive prey** (large grazers — ordinary levels, HP, XP and
  leather drops, but they never attack on sight and only fight back when
  attacked) and **enemies** (everything else). Note the class is defined by
  size and loot role, NOT by speed — the speed bullet below is a
  consequence, not the definition. The tier is what owns all four critter
  properties; a mob def never hand-writes any of them (§3.0 for the field
  name and the one engine trap).
- **Speed**: every land melee attacker has `run_velocity` **at least 4.6**
  against the player's 4.0, including retaliating passive prey, the Zombie,
  the Stone/Mesa Golem and the Lava Seep (raised from 3.4 in Round 81,
  ruling 5). The ranged families (Bandit Archer, Poacher, Skeleton Archer,
  Skeleton Raider, Frost Stray, Bog Witch) remain **4.0**; harmless
  critters that never attack remain **3.4**. Named exceptions: the Bog Ooze
  remains **2.6** because its roster role is explicitly the one slow tank;
  the shore and pond animals stay slow, the Frog and the Shore Crab at
  **3.4** and the Tortoise at **3**, **3.75** in water (Round 84, ruling 3;
  it shoots back instead, `biomes_mobs.md`); the swimmers keep
  their own water speeds (the Stingray 3.5, the sharks 4 and 5). The
  deep-sea Kraken runs **10** inside a deep-ocean column and **5**
  elsewhere (`world.md` §2b). The ordinary 4.6 band feeds the
  pursuit policy of §4; Sprint and, since Round 88, the Swiftness Draught
  (4.0 × 1.30 = 5.2) are its named exceptions (§4). Each value is the `run_velocity` field of the
  family's definition in `grug_mobs/<family>.lua`.
- **Roaming pace (Round 24):** every mob roams at a calm walk and uses its
  full speed only in combat. mobs_redo moves an idle mob at `walk_velocity`
  and a fighting one at `run_velocity`, so `walk_velocity` is at most
  **2.5** (`grug_mobs.CALM_WALK_MAX`, checked at registration; hand-set
  encounter actors such as the Kraken, the dragons and the royals keep their
  bespoke tuning). The ranged families (Bandit Archer, Poacher, Skeleton
  Archer, Skeleton Raider, Frost Stray) roam at **1** and keep **4.0** for the
  whole fight: they opt out of the bound-actor soft de-aggro, the one combat
  reader of `walk_velocity` (the wedged-path crawl is gone since Round 42).
  Flying mobs also climb and dive toward a target at
  `walk_velocity`, so the Glowwing (walk 2) changes height at 2 m/s in
  combat (accepted).
- **Reach**: player swing abilities (Strike, Mighty Blow and Hamstring) use
  **3 m**, and an ordinary ground melee mob's reach is **3 m**. The small
  mobs and the fliers reach **2 m** (the Frog, the Tortoise, the Stingray,
  the Spiderling, the Stone Mite, the hostile bats, the Glowwing, the Ember
  Wisp and the Wisp), the Kraken and the Abyssal Shark keep their
  model-specific **4 m**, the dragons **6 m**, and non-combatant villagers
  keep 0. **A ground mob
  measures melee edge to edge** (Round 78, ruling 6; `mobs/grug_obstacle.lua`
  `melee_measure`): the horizontal gap between the two collision boxes, a height
  difference of up to one node between the feet free (a target on a step or in
  a hole is in melee), a larger one counted whole (a player three nodes up on a
  tower is out of an ordinary mob's reach, as before). Its reach is `reach` minus its registered
  radius and a player's 0.3, so an ordinary mob reaches exactly as far as before
  on level ground and an elite's or rare's grown body as far past its own edge.
  The contact run stops at a gap of **1 node** (at most 60 % of that reach), so a
  mob never stands in or on its target and its hits land there; fliers keep the
  origin distance and the contact run at `reach × 0.6`.
  Telegraphs continue to derive their geometry from the live reach; the
  ordinary elite/rare cone therefore reaches **4.5 m** (the swing skills'
  `range` in `grug_abilities/kits.lua` and `kits_warrior.lua`, the contact run in `mobs/api.lua`,
  the cone in `grug_mobs/telegraph.lua`). A mob's reach is the `reach` field
  of its definition in `grug_mobs/<family>.lua` (the villagers in
  `start_villagers.lua`).
- **Knockback: player melee swings only** (Round 28 ruling 7). Strike and the
  melee swing skills (Mighty Blow, Hamstring, Opening: every authoritative
  swing) push a normal mob back by **`c × swing interval`** with
  **c = 0.25 m per second** (`grug_mobs.KNOCKBACK_PER_SECOND`, one constant to
  tune by feel): dagger 0.7 s → 0.175 m, sword 1.0 s → 0.25 m, battle axe
  1.4 s → 0.35 m. The interval is the weapon's actual interval after the
  attack-speed affix, so knockback per second is the same for every weapon
  and weapon tier does not matter. It is a horizontal **position
  displacement** along attacker → mob (a velocity would be overwritten by the
  next AI step), applied only when the mob's collision box fits at the
  destination (no unknown or damaging node, and no walkable node reaching
  above its feet: snow dust or the slab it stands on are ground, a slab or
  stair beside a mob on full blocks is an obstacle) and the mob is pushed
  only when the node under its feet there is walkable (at most half a node
  lower, e.g. off a slab); otherwise there is no knockback. Mobs are
  therefore never pushed into walls or over ledges. A swimmer on the sea bed
  or a flier just above the ground can be pushed; one in open water or air
  (nothing walkable under its feet) cannot. Only the
  **normal and critter** tiers are pushed: no knockback for elite, rare, boss
  or king, nor for a `knock_back = false` mob (the Kraken). Casts, Charge,
  arrows, mob hits and every other punch carry no implicit knockback; several
  players' knockback adds up (accepted). The backpedal abuse stays
  impossible: mobs close at 0.6 m/s (4.6 vs 4.0), well above 0.25 m/s.
  A future limited/cooldown knockback skill displaces through
  `grug_mobs.displace_mob` (the same fit test); the old
  `damage_groups.knockback` velocity override no longer survives a player
  hit, because without the hit pause the next AI step overwrites the
  velocity. Implementation: `grug_mobs/separation.lua`, called from
  `mobs/api.lua` `on_punch`.
- **Knockback on players** (Round 37 ruling 2.1.3, Round 88 ruling 7): a
  push is a property of the **attack**, never of its damage and never of a
  level. Only **player melee in PvP** and a **mob's own hit** push a player.
  Player melee pushes only as an accepted swing (Strike or a melee swing
  skill) on a player the attacker may harm (both flagged, enemy factions), by
  a small fixed **2 m/s**. A refused or suppressed punch pushes nothing: an
  ally, an unflagged player, a native tool or fist click. A player's casts,
  arrows and every other ability damage push nothing, in PvP too, and
  **projectiles push nothing** (a mob's arrows, hex bottles, mud balls,
  rocks, dragon breath and side shots). A mob's melee and area hits push by
  its family's **weight class**: none **0**, light **2.5**, medium **4**,
  heavy **6 m/s** (starting values by feel); an **elite** pushes **×1.25**
  its class; a critter pushes nothing; the named rares and the bosses (the
  Kings, the Generals, the dragons, the Kraken, the rift boss and the
  Expeditions' bosses) are set one by one. The table of families, rares and
  bosses is `grug_mobs/knockback.lua`; the numbers are `grug_core.KNOCKBACK`
  (`grug_core/knockback.lua`). Every push is **horizontal**, from the
  attacker to the player, with one fixed lift of **1.5 m/s**, the same for
  every source, so no push points into the floor (an Expedition pack's too).
  **Pushes do not add up:** per player one window of **0.6 s** from the first
  push; inside it a further push applies only by the amount it is stronger
  than the strongest so far (its horizontal speed and its lift each), after
  it the next push counts in full. A boss attack with its own push (the
  kings' shatter, 8 m/s with a lift of 4; the rift boss's pulse, 7 m/s)
  shares that window. Riders are never pushed, nor is a player hit by the
  dragon's slam (it has its own arena push). Implementation: the one
  `core.calculate_knockback` override and `grug_core.push_player`
  (`grug_core/knockback.lua`); who pushes is `grug_core.knockback_pushes`
  (`grug_core/combat.lua`).
- **Actors do not collide with other objects.** Mobs, NPCs and players use
  `collide_with_objects = false`; terrain collision is unchanged. This removes
  actor-on-actor climbing (the player's `collide_with_objects` in
  `grug_core/init.lua`). The visible overlap is
  limited by **separation** (Round 28 ruling 5, kept deliberately simple): an
  engaged ground mob does not enter its target's column — the contact run
  stops at the 1 node gap above (Round 78), and once a second a mob closer
  than 0.5 m edge to edge (a target that walked into it) is moved out to that
  gap — and engaged mobs whose bodies overlap
  drift apart sideways (perpendicular to the line to their own target), at
  most 0.5 m per second. The same fit test as knockback applies; no
  pathfinding. Implementation: `grug_mobs/separation.lua`, called from the
  dogfight branch of `mobs/api.lua` `do_states()` for every ground mob in it (a
  mob with both attacks in melee too, Round 78).
- **The 4.6 > 4.0 inequality holds except for named exceptions**: long-cooldown
  skills (`skill_trees.md` §5, ruling 10 of 2026-09-16) and, since Round 88,
  the Swiftness Draught. Ruling 10: "skills may explicitly
  **break the base inequalities** (mob 4.4 > player 4.0, stat caps, roots)…
  The rule: **the bigger the break, the stronger the limit**, usually cooldown
  or duration." *(The ruling is quoted verbatim and says 4.4 because the band
  moved to 4.6 on the same day, in ruling 2 above; the numbers derived from it
  below are stated against the shipped 4.6.)* The first one is the Scout's
  **Sprint** — **+50 % for 10 s on a 180 s cooldown** (user amendment 2026-09-20,
  `scout.md` §2; 300 s until Round 88, ruling 3) — which puts a sprinting
  player at **6.0** against 4.6 for ten seconds in every three minutes. The second is the **Swiftness
  Draught**, **+30 % for 5 s** since Round 88 (ruling 3; +10 % before,
  4.0 × 1.10 = 4.4 < 4.6, archived
  [decision P4](../archive/design/items-history.md#101-2026-08-06)): 5.2
  against 4.6 for five seconds, on the shared 30-second potion clock. Both
  at once stay at 6.0: the movement clamp holds 1 + 0.5 + 0.3 at 1.5
  (`grug_core/movement.lua`). Nothing permanent is covered: a
  mount pays for its permanent 6.4–12 nodes/s with the damage dismount
  (`mounts.md` §3.1).
- **View range follows the attack type** (decided 2026-09-16, user ruling 3):
  a **`dogshoot` family sees 16 m**, a **melee family 10–14 m by habitat**.
  The full per-mob table and the habitat reasons are `biomes_mobs.md` §3.1;
  **16 is the ceiling for a land mob**. Acquisition range remains separate
  from Round 18 damage-sustained chase persistence. The
  same ruling asks for more ranged families: the first is the **Bandit
  Archer**, one slot in three of the existing bandit camp, which takes the
  registered ranged roster from **4 of 43 to 5 of 44** and is the first ranged
  enemy a player meets in the inner ring.
- **Aggro radius by level** (Round 56, user ruling 2026-10-22): a monster
  (wild mobs, elites, rares, bosses) picking a **player** target by itself
  notices a player far above its level only closer. With `gap` = player
  level − mob level, the radius is
  `max(view_range × clamp(1 − 0.2 × (gap − 5), 0, 1), 1)`: the full view
  range up to a gap of 5, then 20 % less per level (6 → 80 %, 7 → 60 %,
  8 → 40 %, 9 → 20 %, 10 and more → the 1 m floor). The test runs before
  the sight ray, so a player out of the radius costs no ray. A hit mob still
  fights back and the group alert (§4) is unchanged; guards, kings and every
  other mob of a faction, animals and NPCs keep their full view range, and so
  does every mob towards a mob target (`grug_mobs/aggro.lua`
  `player_aggro_radius`, read by `general_attack` in `mobs/api.lua`). An
  **Expedition's mob** keeps its full view range too (0.72.0, the user,
  2026-11-08): a level 60 player in a 20–29 run is noticed at full view
  range ([Expedition packs](#expedition-packs)).
- **Shot range** (Round 56, ruling 3 and D1): a ranged mob shoots within its
  own **shot range**, by default `view_range + 4` (a `dogshoot` family's 16 →
  20; a definition may set `_grug_shot_range`: the Tortoise's **33**, just
  beyond the longest player range of 31, Round 84), so a player can stand inside
  it without drawing aggro. A ranged mob (`shoot`, `dogshoot` in its ranged
  mode, fliers too) whose target is beyond its
  shot range walks closer the way a ground ranged mob without sight walks
  (§4) and stops **3 m inside** it, so it does not hover at the edge, or
  earlier, once inside its shot range, when its way is blocked (stuck or a
  failed search: a target across a ravine or a fence is shot at, not given
  up); inside it shoots. Its projectile locks the target with the same shot range and
  the same sight geometry (§2 "Hostile casts and projectiles"), so a shot it
  fires at a target it sees is never refused (`mobs/api.lua`
  `grug_shot_range`, `grug_mobs.stamp_arrow_damage`).
- **Ranged or melee by distance** (Round 78, ruling 6; every mob with both
  attacks, bosses and the open world alike: a `dogshoot` mob, all of which carry
  a `dogshoot_switch`): measured edge to edge like the reach above, it melees
  below **4 nodes** and shoots above **6**; between the two it keeps its mode, so
  it never flips at one line. In melee it closes to the 1 node gap and only
  chases when it has to; beyond its shot range with sight it closes in until it
  can shoot (above). Without sight it walks and searches toward melee range
  (§4) and re-checks **once a second**: with sight back outside the melee line it
  shoots, inside it melees. A visible target out of melee reach whose way failed
  a search (a ledge, a ravine) is shot at instead, and melee then waits until
  the target is in reach, has left past the ranged line, or (checked once a
  second while it is seen inside the melee line) can be walked to straight
  again, e.g. after it hopped down to open floor. This replaces the
  archers' clock (10 s ranged, 3 s melee) and the rule that a target within
  `reach` forces melee (`mobs/api.lua` `grug_dogshoot_mode`; the mode is the
  saved `dogshoot_switch`). The Expedition bosses: Flintback (the Stone Golem's
  attacks on his own body since Round 89.2) and Auditor Nemm (the raider's
  ranged fight) follow it, the Duewarden (melee only) holds the 1 node gap.
  Flintback's contact run stops 1.5 nodes off (`_grug_stop_gap`,
  `grug_obstacle.melee_measure`): his snout reaches past his square box.
- Pacing (Round 28 ruling 31): a level needs `k(L) = 8 + 0.29·(L − 1)`
  same-level normal kills' worth of XP (8 at level 1, about 25 at level 59;
  82 kill equivalents to level 10, 968 to level 60); quest rewards and
  gathering XP (ore, gem and fish) carry part of it (`progression.md` "XP
  units and level curve", "Gathering XP").
- **Gray kills award no XP**: a mob at level ≤ killer level − 10 gives 0
  XP (kills trivial-mob farming; Round 46 ruling 5, Round 49 ruling 5).
- **XP by level difference** (Round 46 ruling 5, Round 49 ruling 5): each
  recipient's XP is `M(player level)` times 1 − 0.10 per level the mob is
  below (−9 … −1) or 1 + 0.10 per level above (+1 … +5), at most 1.5, times
  the tier multiplier (`grug_xp.kill_xp`, called by `grug_mobs.kill_xp` in
  `mods/ENTITIES/grug_mobs/levels.lua`; settlement `grug_mobs.award_kill_xp`
  in `init.lua`).
- **XP participation and split**: a participant dealt accepted damage to the
  mob or delivered effective healing to an existing participant. At death,
  only participants who are online and within 40 m count; divide the award by
  that eligible count after calculating the level difference and gray rule
  per recipient; a gray member still counts in the head count. A
  player receives no XP from a mob of their own faction
  (`grug_mobs.award_kill_xp`). Settlement occurs once at the
  shared mobs_redo death boundary regardless of whether a player, NPC, mob or
  the environment dealt the final damage, without replacing the mob's death
  callback, animation or smoke fallback (`check_for_death` in
  `mods/ENTITIES/mobs/api.lua`).
- **Death never removes XP** (Round 18), regardless of level or cause.
- **Player-tag drop rule** (decided 2026-08-06, WP6): a mob drops loot
  only if a player damaged it (`do_punch` sets a tag) — **the tag expires after ~60 s
  without further player contact** (no "seeding" a wolf and letting
  guards farm it). Faction NPCs drop only when killed by ENEMY players
  (PvP); NPC-vs-mob kills never drop. Kills LotT's armor-litter
  problem. What drops is the mob's family table for its level band where
  one exists (an empty band drops nothing), else its static list (Round 28
  ruling 36, `biomes_mobs.md` "Round 28 sub-types and loot by band"). A
  looted kill of anything but a faction NPC or a critter also rolls a coin
  bag (Round 46, [economy.md](economy.md) §1).
- **Bounded-actor soft de-aggro:** where the retained encounter policy enables
  it, beyond ~25 m a chasing actor drops to walk speed. Round 18 ordinary
  damage-sustained world mobs do not use this slowdown or distance give-up;
  their incoming-damage clock plus current-target horizontal movement govern
  disengagement (Round 19 follow-up).
- **Readability rules for mobs** (decided 2026-08-06, shipped with WP6):
  elites/rares signal via **scale + tint** — elite `visual_size` ×1.4
  (Round 28 ruling 9; model, collision and selection box scale together;
  since Round 67 only where the scaled body fits where the mob stands, its
  feet kept on the ground, otherwise it keeps its base size and only the
  tint and prefix mark it; `grug_mobs/room.lua` `tier_scale`),
  gold `^[colorize:#ffa800:80`, nametag prefix `Elite `; rare ×2,
  violet `#a64dff:90`, nametag prefix `★ ` (kings, royal guards and Generals
  carry no tint since Round 54: they read by size, crown and royal colours;
  the user, 2026-10-20) — plus the `!! ` prefix while
  a wind-up runs. **Elites AND rares telegraph** (both tiers, no def
  opt-in): 2 s wind-up (stop, `!!` nametag, particle burst; a sound only
  where the mob's voice family names one — the user keeps it to humanoid
  specials, and the dragons growl at their own wind-ups) then a ×3 damage hit into a
  **90° frontal cone** of **reach + 1.5 m** (normally **4.5 m**) that requires **line of
  sight** — stepping aside, out of range or behind cover is a clean miss;
  an orange arc sweeps across the cone at the mob's reach on the hit
  (Round 40, [biomes_mobs.md](biomes_mobs.md) §3.1). "Stop" means the mob does nothing else while it winds up (Round 37,
  user ruling): its facing freezes at the start, so the cone points where
  the target stood then, and its ordinary swings and shots pause; the next
  ordinary swing follows one attack interval after the cone hit
  (`mobs/api.lua` `grug_winding_up`, `grug_mobs/telegraph.lua`).
  Cadence: the first wind-up needs **4 s of MELEE engagement** (a fight
  always opens with normal swings, and a ranged elite at distance never
  winds up into empty air), afterwards one every **10 s**. Only against a
  **player** target: the cone hits players only, so an elite fighting a mob
  (an elite guard against a wolf) swings plainly and never winds up (Round 81,
  ruling 7). The same
  mechanic later scales up to bosses. **Boss skills** (Round 89.2,
  round89.2-plan.md §3; `grug_mobs/boss_kit.lua`, whose header lists the
  calls): a boss that declares a kit has skills, each timed (a first use
  after some seconds of fight, then one every so many seconds after the
  previous one started) or tied to a health share (once per attempt), or
  armed by an event of the fight (Round 91: Yokehorn's window after a
  payment, once per arming, after the health shares). **One
  skill at a time**: a skill winds up or runs while the next waits, with a
  short gap (2 s) between the end of one and the start of the next; health
  thresholds go first, then the timed skill that waited longest. During a
  skill's wind-up, and while it holds after it, the boss does not swing,
  shoot, turn or move, and he takes damage as always; his next ordinary
  swing follows one attack interval after it, his next shot one shot
  interval (a skill that never held him may keep both clocks: Auditor
  Nemm's marked spot does, so his shots keep their beat). A skill plays the body's
  named clip, which no walk, stand, attack or shot clip overwrites while it
  runs. Fight time counts only while the fight has players. For a kit boss
  the automatic elite wind-up starts only under the same rule: off, or kept
  with the numbers above as one of his skills, optionally with a clip, a
  hook where it struck and a sight test of its own (Duewarden's lets no
  floor brand shield a player). **The warning line** (ruling 5): a skill the party
  must answer is announced by one line in the middle of the screen for
  about 3 s, below the flash line in an element of its own, shown only to
  the players of the boss's fight with the shipped wind-up sound once to
  each; a newer line replaces the older. **The charge** (Flintback's roll):
  a straight line worked out at the curl's start from the boss toward a
  point, as far as the whole rolled body fits over floor and single steps
  (no wall, no drop of two or more, no lava or damaging node, never out of
  his room or off his floor); it is shown on the floor during the curl,
  travelled at a fixed speed without physics, and every player the body
  passes is hit once and pushed aside by the boss's own push; then he is
  dazed (no attack, no turning, no movement, damage as always). A line of
  zero length dazes him at once. A Taunt during it changes his target
  afterwards, never the line. A player cannot root or slow a boss (below,
  "Control and threat expiry"), so nothing holds the charge. **One behavior
  verb per mob family** (boars charge, wolves hunt in packs and flee
  low to return with friends, zombies pursue while damage sustains the fight, skeleton archers
  `dogshoot`). **Named rares broadcast** their spawn faction-wide
  ("Grimtusk has been sighted…") — a meeting point for a low-population
  server.
- WP1 retune (**done with WP6**): boar = L1 (HP 26, dmg 2.3, XP 10 then,
  30 since Round 28), zombie = L3 (HP 41, dmg 2.9, XP 30 then, 40 since
  Round 28), and both now use the 4.6 melee band
  (`run_velocity` was 3.4/2.6 at WP6, raised to 4.4/4.2 with the soft
  de-aggro, then to the band's 4.6 in rounds 4 and 5).
- **Level floors** (`_grug_min_level`): a mob whose family belongs to a
  later zone keeps its floor even where the field reads lower — zombie 3,
  jungle lynx 4 (band 2 of Kapok, Round 24), wolf/hyena 10, guard 20. The floor is also the fallback
  where the level field has no value. An area or leader level (Round 28)
  replaces floor and field.
- **Guard levels** come from the separate `grug_core.guard_level_at`
  field (world.md §1) with its own cap of **70** (the mob axis stays
  1–60), and a guard at level **≥ 60 is promoted to elite
  automatically**. Its T3 positional base is `nil` in every exterior class,
  including the coastal belt. Inside a capital's protected city (its hard-protection x/z
  mask, `world_zones.md` §12) it is exactly 60 only inside the capital's
  protected volume (from the capital anchor's placement height − 80 upward,
  Round 24 ruling 30); below that floor and at all other non-exterior
  positions it is
  `min(70, max(20, surface_level_at(pos)))`. It does not apply the mob depth
  floor. WP13 may later raise that non-nil generic base outside the shallow
  capital hard volume, capped at 70, but may never lower it; exterior nil
  remains nil and permits no guard post. Ordinary and royal guards inside
  remain exactly 60. `_grug_fixed_level` is the sole explicit fixed-entity
  mechanism and bypasses positional and post-role fields only for a deliberately
  designed fixed entity. Its implemented uses are the Kraken (an elite)
  at L70, the Round 51 sharks (the Bay Shark, normal, at L30; the Abyssal
  Shark, elite, at L70) and every WP13 king at L70. No second king-specific fixed-level path exists.

| Mob level | HP | Dmg/hit | Kill XP (normal, solo, own level) | Elite / rare XP |
|-----------|----|---------|-----------------------:|----------------:|
| 1 | 26 | 2.3 | 30 | 120 / 60 |
| 10 | 136 | 5.5 | 75 | 300 / 150 |
| 30 | 764 | 15.5 | 175 | 700 / 350 |
| 60 | 2696 | 38.0 | 325 | 1300 / 650 |

### Same-level TTK check

Deterministic non-crit benchmark: the Warrior uses that level's ladder sword
at a normalized 1.0 s interval, Fireball uses its authoritative 1.0 s cast
interval, and Smite uses its 2.0 s cooldown. Elite armor 80 is included. Incoming normal
mob pressure uses one integer-settled hit per second before dodge, armor,
absorb or healing. `mob_pressure_scale` targets
`max(1, floor(P(L)/27))` damage for that hit; mob HP and raw damage curves do
not change.

The mandatory baseline bands are normal TTK **8–12 s** (Priest **12–16 s**),
elite TTK **3–4 times** its normal row, and raw normal-mob TTD **25–30 s**.
The KAT allows ±10% around those bands to absorb whole-hit rounding.
**The TTD band and the table's Raw TTD column hold at
`grug_mob_damage_scale` 1.0** (Round 81 ruling 4, documentation only): the
pressure fit divides by the unscaled damage curve, and the setting then
multiplies the hit. At the shipped default **1.5** every Raw TTD is two
thirds of the table's, about **18 s** against the neutral pool (Warrior
about 22 s, Mage about 17 s); see "Global non-player damage scale" below.
The TTK columns do not depend on the setting.

| L | Class | Effective hit | Normal TTK | Elite TTK | Raw TTD |
|---:|---|---:|---:|---:|---:|
| 1 | Warrior / Mage / Priest | 3 / 3 / 5 | 9 / 9 / 12 | 39 / 39 / 40 | 31 / 23 / 26 |
| 10 | Warrior / Mage / Priest | 17 / 17 / 23 | 8 / 8 / 12 | 32 / 32 / 46 | 33 / 25 / 28 |
| 20 | Warrior / Mage / Priest | 48 / 48 / 64 | 8 / 8 / 12 | 31 / 31 / 46 | 33 / 25 / 28 |
| 40 | Warrior / Mage / Priest | 159 / 159 / 207 | 9 / 9 / 14 | 31 / 31 / 48 | 33 / 25 / 28 |
| 60 | Warrior / Mage / Priest | 337 / 337 / 438 | 8 / 8 / 14 | 31 / 31 / 48 | 33 / 25 / 28 |

All rows are inside the KAT bands. Warrior TTD uses the allowed upper edge;
Mage L1 uses the allowed lower region. This is deliberate class durability,
not level drift: the L20 and L60 baseline feel remains the same.

### Position → mob level

`grug_zones.surface_mob_level_at(x, z)` supplies the authored surface level;
`grug_core.mob_level_at(pos)` applies that surface result together with the
depth and exterior-class rules and returns the final level directly. Target
surface geometry (`world_zones.md` §2, Round 22): the owning zone supplies
the level. Inside each zone its published range rises in three sub-ranges
from the home-facing side toward the faction front; Battlegrounds zones rise
from both sides toward the middle of the band, and both level-60 summits stay
flat.
Within 100 horizontal nodes of every authored start anchor the surface level
is 1, from 101 through 150 nodes it is 2, and beyond 150 nodes the zone's
level field applies; in the six starting zones the start-zone gradient
applies instead (band 1 behind the start, rising toward the front, band 3
only shortly before the front border; `world_zones.md` §2, Round 24). It is
the same surface level for spawns and for the mapgen's level-banded
content, except in a zone with a spawn recipe (Round 28 ruling 34, Lane
S1, [spawn_regions.md](spawn_regions.md)): there a surface mob takes a level
rolled in its role's range of its spawn region and a named leader the top of
its region, and the gameplay surface level (`grug_core.mob_level_at`: mob
levels, the fishing band, bandit loot) is the region's level. The field
itself keeps serving every zone without a recipe, the depth axis, guards and
the mapgen. Capital city zones contain no ambient hostile mobs while they
have no recipe; with one they spawn outside the protected city only
(ruling 3). Guards use
the separate positional `guard_level_at` contract above; the depth formula
does not affect that guard base. Every exterior class has no surface level.
Shelf `mob_level_at` is nil at normalized y >= 0 and uses the depth term alone
at normalized y < 0; deep ocean and immutable channels have no ordinary mob-
level result. The fixed level-70 elite Kraken is the explicit deep-ocean exception
and bypasses the resolver. **Depth axis**
(decided 2026-08-06,
WP6, rate recalibrated 2026-08-08): overworld caves scale with depth —
`mob_level_at = max(surface_level(x,z), depth_level(y))`, **3 levels per
50 nodes** below y=0, capped at 60; ore tiers follow the same depth
axis, so mining deep is the alternative progression path to travelling
out. The tier-rock starts are exact: T3 rock at **−301**, T4 at **−501**,
T5 at **−701** and T6 at **−1001** (`items_crafting.md` §3.0.4). The level
anchors therefore fall on the last node before two transitions: **−500 = level
30** is the last T3 node before T4, and **−1000 = level 60** is the last T5
node before T6 and the cap. What the rate really says is where depth **overtakes** the surface
field: at `y = −surface_level / 0.06`, e.g. **−83** in a level-5 start
area, **−417** in a level-25 heartland area and **−750** in a level-45 front
area — in the beginner zone depth takes over almost immediately, and a
level-60 surface zone meets the depth cap exactly at −1000.
(For normalized `y < 0`, the exact standard term is
`depth_level(y) = min(60, max(1, round_half_away_from_zero(-3*y/50)))`.)
**R7.6 underground verification (2026-09-18):** this existing term already is
the required integer three-step pattern, so no underground arithmetic changes.
After the clamped first interval, every complete uncapped 50-node window has
exactly three integer threshold crossings; the first 50 nodes occupy levels
1, 2 and 3, and the level-60 cap truncates only depths past the endpoint. The
R7.6 KAT pins every y from -1 through -1000 and the three crossings in each
complete 50-node window from depth 50 onward. There is no smooth depth ramp.
(The Nether is NOT part of this axis — its y-band is unreachable by digging,
portals only.) The retired WP18 radial field is historical and has no current
level authority.

The political boundary follows the tool tiers, not the level formula: y = −500
is the last T3 node, y = −501 begins contested T4 (Round 31; it was T5 from
−701), y = −701 begins T5 and y = −1001 begins T6. The surface column's race
region continues to select deep regional resources, but never changes the
universal PvP/terrain rule below −500.

**Depth buys frequency, not stats.** Below −300 the axis adds *spawn
pressure*: a player-centric arrival pulse whose rate grows with depth
(0.5 arrivals a minute at −300, 1 at −1000, 2 from −2000; Round 46), so deep
mining happens under interruption rather than against bigger numbers. An
arrival takes the ordinary underground level of its spot and is never
rolled elite. That is a spawn rule and it lives in `biomes_mobs.md` §4.1 —
curve, cap and roster in one place.

## 4. Threat (aggro) system

A core combat pillar — mobs choose targets by **threat**, not proximity:

- threat += damage dealt.
- Healing adds **0.5×healing** as threat to all mobs in combat with the
  group (within 30 m) — the healer pulls aggro if the tank sleeps. "The
  group" is the **healer and the heal target**: the threat lands on every
  mob within 30 m that is currently fighting one of those two. Parties do
  not change it ([parties.md](parties.md)).
- Tank abilities generate **×3 threat**; **taunt** sets threat to
  top×1.1 and forces the mob onto the tank for 3 s (8 s cooldown).
- A mob switches targets only when a rival exceeds **120%** of the
  current target's threat (hysteresis against ping-pong). A threat entry
  is only a switch candidate while its player is connected, alive and
  within the ordinary **threat candidate radius of 40 m**; active ambient
  pursuit follows the Round 18 exception below. A
  stale entry from someone who left the fight can never pull the mob.
- **A hit changes the target only through threat** (Round 37, user ruling):
  a player's hit on a mob that is already fighting adds threat and asks the
  switch rule above (120 %, the taunt lock); it never retargets the mob by
  itself. A mob without a target takes its first attacker, a hit from a mob
  or an NPC still turns the mob onto that hitter, and the group alert below
  is unchanged (`mobs/api.lua` `on_punch`'s retaliation tail,
  `grug_core/combat.lua` `check_switch`).
- **Ambient pursuit (Round 18):** ordinary free-roaming combat mobs, including
  Zombies and their ambient variants, use a 15-second clock since incoming
  effective player/guard damage. Initial aggro seeds the clock. Outgoing hits,
  taunt and threat-only updates do not refresh it. The Round 19 follow-up
  requires noticeable horizontal movement of the current live target before
  an expired clock triggers return. Standing still never refreshes the clock.
  No chase-origin distance or
  ordinary LOS-patience timeout ends a damage-sustained fight; a valid available
  target remains required. No distant terrain is loaded to keep a target alive.
- **Encounter-owned exceptions:** bosses/retinue, fixed guards, camp-owned mobs,
  location-bound rares and the bespoke ocean Kraken retain their previous
  home/post/encounter bounds and lifecycle. The old 40 m chase-origin drag,
  15-second contact and 45 m give-up rules apply only where these actors already
  used them; explicit encounter overrides remain authoritative. Kings, Generals
  and Expedition bosses have no chase leash since Round 72: the boss floor and
  the 15 s rule replace it ("Kings and bosses" below).
- **Evade:** reset clears threat, target and drop tag and heals the mob.
  Ambient (free, damage-pursuit) mobs reset **inside their 32-node wander
  radius** (`grug_mobs.WANDER_RADIUS`, below) only do that: no run, no
  untouchable state, they may idle there anyway (Round 36 §2.14.2). Reset
  **outside** it they run back visibly at 1.5× run speed, untouchable and
  without reacquiring targets, and are a normal mob again as soon as they are
  back inside the wander radius. The run is a fixed walk (`world.md` §4a,
  Round 42 ruling 10): an evader that moves less than 30 % of its speed
  over 1 s searches a short local path to a point **6 nodes** toward home
  (within 2 nodes of its height; home's direction first, then 20° and 40°
  aside) and follows it; a return that is still blocked teleports home
  after **40 seconds**, also in view. Bound actors (camp members, guards, rares, bosses, royals) keep
  their prior return threshold, their leash radius (25 for a camp member, 30
  for a guard, 40 by default), and end the run within about four nodes of
  home; patrollers and dragons never evade.
- **The way home** (Round 74, `round74-plan.md` §3.1 and §4 TRAIL): once a
  second the evade asks, in order, the registered **evade guides**
  (`grug_mobs.register_evade_guide(fn)`, `fn(self, pos, home)` returning the
  next point or nil; the Expeditions' guide answers for their own mobs; a mob a
  guide walks leaves its trail, so the guide's later nil walks it home), then
  the mob's own **trail**, then walks straight home as above. While a mob
  chases outside its arrival area (four nodes round its post, the wander
  radius of a free mob) it drops a waypoint every **8 nodes** walked, one
  where its navigation began a detour and one every **3 nodes** during it,
  only on the ground (not jumping, falling or swimming); at most **10**
  (one more leaves out the straightest inner point), runtime only. A new
  waypoint within **6 nodes** (and 2 in height) of one it walked at least
  **18 nodes** earlier cuts the loop between them, so a mob kited round and
  back keeps the short thread. The evade walks the trail back newest first,
  straight from point to point (a point counts within 2 nodes; a blocked
  leg searches for the point itself within 16 nodes), then home; a point
  whose leg fails (a ledge the mob came down) is skipped. The trail is
  cleared at home, at the arrival or the teleport, and when the mob is idle
  again without an evade. The arrival, the speed, the untouchable state and
  the 40 s teleport are unchanged.
  Incoming NPC damage does not create player reward credit.
- **Evading feedback:** an evading mob is no target. The crosshair stays
  neutral on it, a press does not lock or hit it, and a fresh press, or a
  player's projectile or cast that still reaches it, shows a short
  "Evading" in the flash line, at most once per 1.5 s per player (Round 36
  §2.14.1, `grug_mobs.evade_notice`; classes.md §2b).
- **Mobs in water** (Round 34): every mob that floats and does not fly swims.
  Idle roaming on land keeps treating water as a drop; in combat (attacking,
  fleeing, the evade run home) a mob follows its target into harmless water
  and crosses it, straight at the target (no route search). Lava and every
  damaging liquid stay a boundary, also for an immune mob; water that hurts a
  mob stays one for it. A swimming mob climbs onto a bank up to one node
  above the water; a higher wall stays a wall (the evade keeps its 40-second
  teleport). A mob idle in water (a fight that ended mid-lake, a reset close
  to home) swims toward its home once a second until it stands on land.
  An amphibian (tortoise, frog, crocodile, the crabs; Round 51 follow-up)
  swims at one height with its feet half a node under the surface; every
  other floating mob keeps rising out of the water and back about twice a
  second, which lets a mob that water hurts escape it. Both swim at their
  **full land speed** (Round 84, ruling 4: a swimming player, about 2.7
  nodes/s against 4 on land, could kill a land mob safely while water
  halved it); a definition may make a mob faster in water
  (`_grug_water_speed_factor`, the Tortoise 1.25). Lava and every other
  viscous liquid still slow a mob (lava to 1/8, `mobs/api.lua`
  `grug_liquid_speed`, which the stuck detector shares).
  Leashes, contact timeouts and arena edges are unchanged. Fliers,
  the water swimmers (Kraken, Reed Angelfish, and since Round 51 the
  Stingray family, the sharks and the Tide Goby) and the dragons and their
  whelps keep their own movement (`mobs/api.lua` `grug_may_wade`,
  `grug_mobs/aggro.lua` `shore_check`).
- **Swimmer reset** (Round 51, sea plan ruling S11): a pure water swimmer
  under the ordinary leash fights only targets within its reach, in water
  (feet or body in a water node, so a wader counts) or on a boat. It
  acquires no player out of its reach (the `_grug_target_veto` seam, which
  threat and taunt honour too), and a target that leaves its reach — onto a
  bank, a beach, a pier or a ground mount — resets it within a second: the
  unreachable-target give-up (below) forgets and heals it (and ignores that
  player for 8 nodes or 15 s), and the evade swims it back to its spawn
  point, which lies in deeper water, untouchable as every evader. A swimmer has no wander
  leash, so its evade ends within about four nodes of home, not at the
  32-node wander radius; reset next to home it only heals and forgets. So
  nobody fights a swimmer from the bank that cannot answer. The bespoke
  Kraken keeps its own open-sea leash (`grug_mobs/swimmer.lua`
  `in_swimmer_reach`, `grug_mobs/aggro.lua` `swimmer_reset`).
- **Catching up must be enough to hit** (decided 2026-08-13): a mob that has
  closed to within its `reach` lands its attacks on a target fleeing at full
  speed. The **attack cadence therefore runs during the chase**, not only
  while the target is inside reach; the only condition an attack still
  carries is being in reach at the moment the cadence is due. Fleeing costs
  HP — it is not a free escape from a fight already lost.
  **Shipped 2026-09-16** as the vendored mob-pressure cadence patch; the
  2026-09-17 close-obstacle pass completes it. `punch_timer` advances at the
  top of the dogfight branch and caps the backlog at one; the in-reach branch
  runs to `reach × 0.6` while retaining the cliff guard; the final punch
  claims the timer only after line of sight succeeds. A blocked ready swing
  therefore stays banked (the dogfight branch of `do_states` in
  `mobs/api.lua`; `mobs/grug_obstacle.lua`).
- **Hits never stall a mob's attack clock** (Round 28 ruling 8). No player
  hit — melee swing, arrow or ability, with or without knockback — pauses the
  mob. mobs_redo set a 0.25 s pause on every landed hit, which skipped the
  attack state and therefore the punch timer; several players hitting one mob
  stretched its attack interval a lot. Mob-vs-mob hits keep that pause.
- **Navigation** (Round 42, [round 42 plan](../planning/round42-plan.md)
  rulings 1–9 and 17–20, with Round 49's path repair, padding steps and
  ranged mobs; `mobs/grug_nav.lua`, the dogfight branch of `do_states` in
  `mobs/api.lua`). A ground melee mob in a fight walks straight at its
  target. It is **stuck** when it wants to move but moved
  itself less than **30 %** of the distance its current speed should have
  carried it over **0.5 s**; the current speed is the one it really has
  (slows, the evade speed and the liquid slowdown included). It wants to move
  while it chases, while it runs at a target in reach that it cannot see,
  and while a cliff edge holds it or it stands right under a target above
  it. It is never stuck while it strikes a visible target in reach, winds
  up, is ordered to stand, rooted, stunned or knocked back. Progress toward
  the target is not the measure: a target running away faster than the mob
  leaves no stuck mob.
  Inside an Expedition the search and the walkable line read the template's
  walk grid instead, and a mob searches as soon as its line to its target is
  blocked (Round 74, "Expedition packs" below); the rest of this paragraph is
  the engine's search everywhere else.
  A stuck mob asks the engine's pathfinder for a short local detour, never a
  long fixed path: straight to a target within **16 nodes**, otherwise to an
  intermediate point in the target's direction, on a ring of **10 nodes** and
  at the next attempt **16** (at 0°, ±20°, ±40°, the first point within
  **±3 nodes** of height where the mob stands with its head room). The search
  box is the two ends padded by **6 nodes** on the first search of a stuck
  episode, **12** on the second and **16** on every later one (Round 49;
  never below 2,
  [upstream workarounds](../technical/upstream-workarounds.md) §5; the
  engine's box reaches one node less on its positive side); no leg longer
  than **32 nodes** goes to the engine (guards and the other mobs of "Out of
  reach, reset at once" below search the target itself, at the pull and with
  padding 16). A mob searches at most once a second
  in a fight; after a failed search the same two nodes wait **1, 2, 4 s**
  (the negative path cache); the server starts at most **20 searches in any
  one second**, and every search runs inside the A* budget below. A found
  path is checked for **head room** (as many free cells as the mob is tall,
  rounded up, at every waypoint) and **width** (a mob up to two nodes wide
  needs a free 2×2 block at every waypoint and is steered through its
  middle; a wider one every cell round the waypoint); unknown and unloaded
  nodes count as blocked. A waypoint that fails the checks is repaired
  (Round 49): one of the 8 cells round it, on its level or one node up or
  down, where the mob fits standing on ground, one step from the previous
  waypoint and near the next (one step, or two nodes that a straight walk
  covers), takes its place, or the waypoint is left out when the waypoints
  before and after it are one step apart; the shortest way wins (a straight
  step before a diagonal one, which needs one of its two corners free),
  without a new search. A path with a waypoint that has no such cell is a failed
  search, so a wide mob that finds no wide route gives up like any other.
  The mob follows the path, smoothed: at each waypoint it steers at the
  furthest of the next eight it can walk to straight. It leaves the path when
  it strikes, at the path's end, when the target moved **4 nodes** from where
  the path was planned (a fleeing player is not chased along an old path),
  when the straight line to the target is walkable again (tested every
  **0.5 s**) or when it is stuck on the path; then it walks straight again.
  The walkable line samples the way every half node: feet to head free at
  both sides of the body, ground below, steps up to the mob's step height
  and drops down to its fear height; a diagonal step needs both corner cells
  free with ground under them; harmless water is ground for a mob that
  floats. Fliers never search. A ground `dogshoot` family (Round 49) that
  cannot see its target walks at it like a melee mob, stuck detector and
  search included, until it sees it (since Round 78 re-checked once a second,
  §3 "Ranged or melee by distance"); then it stops and shoots, which ends
  its stuck episode like a strike; it never shoots without sight. In melee
  it navigates like any melee mob. Beyond its shot range (§3, Round 56)
  every ranged mob walks the same way until it is 3 m inside it. A flying
  `dogshoot` mob in its ranged mode flies at its target (straight, it never
  searches) while it is beyond its shot range or cannot see it, and shoots
  once it sees it inside its shot range (the user, 2026-10-22). The ranged
  kings (Elf, Undead, Troll; Round 72, the user's ruling of 2026-11-07:
  every ranged mob, guard and boss without sight seeks it) are such ground
  `dogshoot` mobs (ranged or melee by distance since Round 78): they shoot
  their arrow (the Elf's arrow, the others' rock) at a target they see in
  shot range, and walk and search towards one they cannot see until they
  see it; their signatures are unchanged. No registered mob is a `dogshoot` mob without a
  `dogshoot_switch` any more. This
  replaces mobs_redo's stuck
  timer, the 1 s blocked-line-of-sight trigger and the sidestep of the
  close-cover ruling of 2026-09-17 and the walk-speed crawl of a wedged
  mob (ruling 17). The contact stop (§3 "Reach") applies only while the
  target is visible; a blocked melee mob keeps running at it, along its
  detour when it has one. The contact run retains its `at_cliff` guard.
  A ground melee attack computes one collision-box eye-height target-LOS ray
  per mob per server step and reuses it for the strike test, the custom
  attack hook and the punch gate. A blocked target invokes neither the custom
  hook nor the punch. Shoot and explode attacks retain their fixed `+0.5` LOS
  endpoints. Dogshoot melee and flying/swimming dogfight require both that
  common ray and their previous collision-box eye-height strike ray before
  calling the custom hook or punching.
  Across the server A* gets about **3 ms per server step** (Round 30, perf
  review 2026-10 #4; each search is timed). A request starts while the step
  has time left and nobody waits; otherwise it waits in FIFO order and the
  next step grants waiters by the running cost estimate of one search, so a
  step starts one or two no-path searches (2–3 ms each) or many cheap ones
  (a found path costs 14–211 µs). Each request has one generation-token
  entry. Cancellation invalidates only that generation, releases its strong
  entity-state reference immediately and puts any later request from the same
  mob at the tail. Death and unload cancel pending entries.
- **Tall mobs** (Round 42 ruling 20): a mob taller than two nodes (the
  elites and royal guards at 2.38, the kings at 2.72, the bog ooze, the war
  construct, a rare at twice its size) moves with a physics box **1.95**
  high, so it walks through a 2-high doorway. Its look and its selection box
  stay; the head clips through a lintel while it passes. Fliers keep their
  box (`mobs/grug_obstacle.lua` `physics_box`).
- **Unreachable targets are given up** (Round 30, the user's ruling on perf
  review 2026-10 #4; since Round 42 also a visible target, ruling 9).
  Failed searches in a row within one stuck episode count, whether they aimed
  at the target or at an intermediate point and however the target moved; a
  path rejected by the checks, a search whose ends the engine would refuse
  and a path the mob got stuck on count too. Progress resets the count:
  striking the target, reaching a path's end, or moving freely with a
  walkable straight line to the target. After **3 failed searches in a row**
  the mob gives the target up, **also when it can see it** (a player behind
  a fence, across deep water, on a pillar, in a closed house or a boat): it
  drops the target and goes home through the ordinary reset (Evade above:
  threat, target and tags cleared, healed, a run home when it stands beyond
  its radius). Afterwards target acquisition ignores that player until they
  moved **8 nodes** from where they stood or **15 s** passed, so a mob behind
  a fence cannot loop give-up and heal every few seconds; being hit or a
  group alert starts a new chase as usual. A target standing in a walkable
  node (a bottom slab, a lower stair step, snow dust) is searched for from
  the node above it, and a mob pressed into a fence searches from the open
  cell next to it. Guards, captains, the rift boss, rares and leaders follow
  the stricter rule below; the bespoke no-leash
  actors (Kraken, royal guards) only drop the target (no heal); kings,
  Generals and Expedition bosses hand it to their own reset rules ("Kings and
  bosses" below); the dragons and their whelps never give
  up and only wait: their arena edge ends the fight instead (`world.md` §4b,
  Round 31). The fixed walks (patrols, posts, the royal follow, the evade;
  `world.md` §4a) share the search, the budget and the negative cache's
  waits (1, 2, 4, 8 s, then 8 s) but never give anything up: their own later
  stages decide (`mobs/grug_nav.lua`, `mobs/grug_obstacle.lua`,
  `grug_mobs/aggro.lua` `give_up_target`, `grug_mobs/patrol.lua`
  `walk_fixed`).
- **Out of reach, reset at once** (Round 72, the user's rule of 2026-11-07,
  `round72-plan.md` §2.5): guards, captains and war commanders (the guard
  chassis), the rift boss, every leader and every named rare, switched on by
  their definition (`_grug_reach_reset`, read by `grug_mobs.reach_reset`), notice
  fast that they cannot reach their target. While the target is within
  **32 nodes**: a pull whose straight line to the target is not walkable
  searches at once, not after the mob got stuck; it searches the target itself,
  never an intermediate point, with the box padded by **16**; a found path
  counts only if its end is within the mob's reach of the target (the engine
  lowers a goal hovering above the ground by up to the mob's jump); only a
  strike clears the failures, not a path's end or a free walk; and **2
  failures** give the target up, about a second after the pull. The give-up is
  the reset of "Kings and bosses" below without its boss parts (`reset_home`):
  healed at once, threat, tag and target cleared, and the evade home from any
  distance beyond four nodes, untouchable (every punch is cancelled, and a
  player's swing, cast and projectile reach a mob only as a punch) until it is
  home at full health; a mob that resets at home is attackable at once. The
  give-up veto above (8 nodes or 15 s) stops a reset loop at home; a hit still
  starts a new chase, which resets again a second later. A ladder is a real escape: no mob climbs, the
  engine's search does not know ladders, and the guard goes home healed. The
  designated patroller heals without the run to its post. Beyond 32 nodes
  the rule above applies. Kings, Generals and Expedition bosses stay on their
  boss floor, the royal guards, bodyguards and an Expedition's packs on their
  own rules, and every other mob (wildlife, for cost) on the rule above
  (`grug_mobs/aggro.lua` `reach_reset`, `give_up_target`).
- **Kings and bosses** (Round 72, the user's rulings of 2026-11-07, replacing
  the Round 30 king give-up; `grug_mobs/boss_floor.lua`). One reset for every
  reason: healed, threat and loot tag cleared, the encounter's ledger cleared,
  the retinue restored (a King's or General's two guards, replaced only when
  one is missing or hurt; the summons go), the target dropped, and the evade
  to the seat from any distance beyond four nodes, untouchable (`aggro.lua`
  `reset_home`; an Expedition boss's is its pack's wipe).
  - **The boss floor** (kings, Generals, Expedition bosses): one flood fill
    from the seat over the cells the boss's own body stands in, with the
    navigation's cell test (head room of its 1.95 walking height, ground
    below, damaging and unknown nodes blocked), its step up, its drop down,
    diagonals past an open corner and its width; doors count as passable.
    It is bounded by the range: the leash radius round the seat (30 nodes,
    horizontal, the same height up and down) for a King or General, the
    room for an Expedition boss (its template's envelope). It is computed
    once per boss and server session, 400 cells a server step, the area
    loaded first; a fill that met nodes not generated yet is not used and
    runs again 10 s later. Once a second the current target's ground must be on the
    floor or within the boss's reach of it; otherwise the target has **no
    way or left the range**, one case. Walking stays with the navigation,
    whose give-up drops nothing for these bosses; a king stuck at a shut door
    falls to the 15 s rule. Without a floor (an Expedition template without
    an envelope) the navigation's give-up is the "no way". In practice a
    King's floor is his castle (measured in Round 72): a target outside the walls, more
    than about 3 nodes from the gate or from an inner floor cell, resets him
    at once.
  - **The one-way window.** The current target who has no way or left the
    range, also by a teleport, has left, and so has one who logged out; a
    death is no leaving, and a player the boss turned from on the floor (a
    Taunt, a threat switch) can no longer leave. Their threat goes to zero at once, the boss drops them and
    ignores them for sight for 8 nodes or 15 s, and they leave its engagement
    (and an Expedition boss's list). With no other player engaged the reset
    comes at once. Otherwise only a **Taunt** by someone who did not leave
    within **3 s** (`TAUNT_FORCE_TIME`) keeps the fight, a tank swap;
    without one the boss resets. Walking back saves nothing. The window is no
    evade: the boss stays attackable and tauntable.
  - **The 15 s rule** (kings, Generals, the rift boss, Expedition bosses; not
    elites or ordinary mobs, whose kiting is part of the game, nor the
    dragons, which keep their arena edge): a boss in a fight that made **no
    attack for 15 s** resets. An attack is a melee swing at a target in
    reach, a shot with sight or a signature that caught a player in its area,
    a dodged one too: a hit of the boss or its projectile on a player, or a
    projectile it locks on a target in sight. A cast alone is none, and a
    trap is nobody's attack. The rift boss keeps its chase leash and the
    navigation's give-up besides (its ground can change).
  - **A boss's skills at a reset** (Round 89.2, §3 "Boss skills"): a reset,
    an evade, a death, the boss's removal or unload ends the skill that runs
    (its own clean-up runs exactly once, its clip stops) and the attempt:
    what his skills left in the world goes, and the next attempt starts its
    skill clocks anew. The boss's reset rules above run on through every
    phase of a skill, and a skill that had a player in its area is an
    attack for the 15 s rule. A charge whose body travelled counts as his
    attack when its travel ends, before the daze, hit or not (the
    coordinator's ruling of Round 89.2): curl, travel, daze and the walk
    back come to about 14 s, and a missed charge never resets the fight.
- **A mob stuck in the rock leaves** (Round 67 ruling 26). A mob counts as
  stuck when its current (scaled) collision box overlaps the collision
  boxes of walkable nodes, not just its origin; a node box whose top is at
  most half a node above the body's bottom (snow layers, a slab, a stair's
  lower step) is footing, never stuck, and faces that only touch do not
  count. A mob stuck when it gives a target up is removed quietly (no drops,
  XP or credit) once no player is within **32 nodes**: on its next step,
  or on the first once-a-second check after the last player left. Until
  then the give-up runs as above, and a mob that moved free is let go.
  Mobs bound to something else stay (the dawn list, `biomes_mobs.md`:
  NPCs, rares, bosses and their adds, camp posts, patrols, leaders)
  (`grug_mobs/room.lua`).
  *Rationale, because the defect was invisible on paper*: the following
  pre-patch coordinates refer to commit `77261837` (2026-09-15). Vendored mobs_redo
  zeroed the mob's velocity as soon as the target was inside `reach`
  (`api.lua:2524` before the patch — the number this file carried,
  `:2493`, had drifted) while `punch_timer` accumulated **only in that same
  branch** (`:2500-2502` before the patch, printed here as `:2495-2497`;
  default interval 1 s at `:3771`, printed as `:3768`). A receding target
  left reach after one server step, so the timer gained one step while the mob
  lost the ground the target covered in it. Worked at the
  **dedicated-server default** `dedicated_server_step = 0.09`
  (`reference_projects/luanti/src/defaultsettings.cpp:498`; the setting is
  configurable and a singleplayer session does not use it, so this was the
  shape of the defect rather than a measurement): the timer gained 0.09 s while
  the mob lost ~0.36 m that it needed ~0.9 s to re-close at its
  0.4 nodes/s margin — roughly **one landed hit per ten seconds** instead of
  one per second. Raising `reach` could not repair that cadence defect (a
  stopped mob always leaves its own radius, whatever the radius). The later
  2 → 3 reach ruling instead narrows the player/mob cover mismatch and moves
  the derived telegraph and `dogshoot` melee switch with it intentionally.
  Because it changes every mob's feel, the patch shipped with the runtime test
  this paragraph demanded — a headless probe counting landed punches per 10 s
  against a receding and a standing target, before and after
  (`docs/research/mob-pressure.md`).

Party trinity: a good party = **tank + healer + 1–2 damage dealers**;
class kits must support this (Warrior: threat/taunt tools, Priest:
in-combat heals). Pulling several same-level mobs solo is dangerous by
design (`group_attack` stays on).

**Group alert** (Round 28 ruling 35; centred on the hit mob since Round 56,
user ruling 2026-10-22): a mob that is hit calls mobs within its view range
**around itself** (not around the hitter) that have `group_attack` and are
not fighting yet. It does not cascade: only the mob that was really hit
calls; an alerted mob only takes the hitter as its target and calls nobody,
not even its own camp's swarm (`grug_mobs.mark_alerted`). The hit mob's own
camp swarm runs as before, its chain inside one camp; kin without a camp
(the night families, rats) keep chaining their `camp_swarm` (kept by the user,
Round 56). The callees are the
same entity name (as before) and mobs of the same family when the hit mob has
`group_attack` too. The pack call (a fleeing pack hunter) and the camp swarm
use the same rule. A neutral mob never answers or calls anyone, not even a
mob of its own name (the disposition also switches `group_attack` off), so it
is always a single pull. **Start zones fight alone** (Round 37, user
ruling 2026-10-06): a sub-type whose levels end at 10 or below (every role
the six start zones' recipes place, camp defenders and chiefs included)
takes no part in group alerts. It neither calls nor answers mobs_redo's
group alert, the pack call or the camp swarm. From level 11 on nothing
changes (`grug_mobs/subtypes.lua` `alert_kin`, `START_BAND_MAX`). Families
and sub-types: `biomes_mobs.md` "Round 28 sub-types and loot by band".

## 5. Recovery (solo path)

### Combat state

"In combat" gates food ticks, eating, rage decay, the mana regeneration rate,
mounting, travel home and placing nodes that block movement ("Placement in
combat and around bodies" below). Decided 2026-09-28 (user
playtest rulings); owned by `grug_core` (`in_combat`).

- A player is **in combat** while at least one live mob is **engaged** with
  them, or while the timer runs (**5 s**, `COMBAT_TIMEOUT`; **10 s** after
  PvP contact).
- **Engagement (mob combat).** A mob is engaged with a player from the moment
  it takes them as its **target** (user ruling 2026-11-07, Round 72: sight
  aggro, a group alert, retaliation, a threat switch, a taunt; guards, mobs,
  bosses and kings alike), from the first hit between them in either direction
  (a landed or dodged hit of the mob or its projectile, or an accepted player
  hit on it) and whenever the player gains threat on it (§4: damage, healing
  threat, tank bonus, taunt). A chased player who was never hit is therefore
  in combat and cannot mount, eat or travel. Who may be targeted stays the
  acquisition rules' decision (the undead truce, the faction vetoes, an
  evading mob targets nobody); a target such a rule drops again at once is not
  engaged.
- **A mob that targets but never reaches** (a king at a safe spot, a mob
  behind a wall) holds the player until it lets them go by its ordinary
  rules: its navigation gives up (a few failed searches; kings and bosses
  reset by their own rules, §4 "Kings and bosses"), its
  15 s contact leash runs out without a player hit (a leash reset), it loses
  sight for its patience or they leave its 45 m chase range, or it dies or
  unloads. An ambient (damage-pursuit) mob holds a fleeing player until its
  15 s damage clock has run out and they move on. A mob that still sees them
  afterwards may take them again, and with that combat starts again.
- **Engagement ends immediately**, with no grace period, when the mob dies,
  resets (leash/evade: its threat table is cleared) or leaves the active world
  (removal or unload) -- for every engaged player -- and, for that one player,
  when the mob gives them up as its target (lost, dead, out of range). Once
  the last engaged mob is gone the player is out of combat in that same server
  step, so eating works right after the final kill. A poison applied by a mob
  does not hold combat on its own.
- In a group fight the other engaged players stay engaged while the mob picks
  its next target. A mob that stays **without a target** (or stranded, e.g. a
  fish flopping on land) on two consecutive once-a-second leash ticks drops
  every engagement; only a mob fleeing in mobs_redo's time-limited runaway
  state is exempt.
- A mob that keeps fighting someone else **forgets** an engaged player who is
  disconnected, dead or more than **40 m** away (the §4 threat candidate
  radius, here also for ambient pursuit mobs); its current target stays
  engaged, and a later threat switch onto a forgotten player engages them
  again. This check runs with the leash tick, so leaving such a fight ends
  combat within about a second.
- **The timer (fallback)** covers every hit that involves no tracked mob:
  PvP hits (dealt, received or dodged) and damage from other sources such as
  scorched ground. Such a hit keeps the player in combat for 5 s even with no
  mob engaged. **PvP contact** (§2 "PvP eligibility and flag") keeps both
  sides in combat for **10 s** (`PVP_COMBAT_TIMEOUT`); a later 5 s mark never
  shortens a running timer. Mob hits never arm the timer.
- **Death** clears both engagement and the timer at once. A dead player cannot
  be put back into combat by the killing blow's own bookkeeping, and the
  respawned player starts out of combat. Mobs keep their old threat entries,
  so besides a mob taking them as its target by sight, a new hit or threat
  gain, a threat-driven target switch onto the respawned player (only
  possible within 40 m of such a mob) engages them again.
- Engagement is event-driven: it is recorded and dropped only on the target
  changes, hits, threat changes and mob lifecycle events above, never by
  scanning the world.
- **An Expedition's pack** holds its own: from the pull on, whoever is on a
  pack's list stays in combat, also through a pause in the hitting, until the
  pack is dead or they leave its list ("Expedition packs" below).

### Placement in combat and around bodies

Round 72 (user rulings 2026-11-07 and 2026-11-08, `grug_core/placement.lua`):

- **In combat** a player places nothing that restricts movement: every
  walkable or climbable node (blocks, ladders, doors, beds, the notice board,
  the Claim Stone) and every liquid (the water bucket) is refused with the
  grey feed line "Cannot place that in combat.". Torches, plants and other
  nodes that block nobody stay allowed; digging and right-click interaction
  stay allowed.
- **In or out of combat** a walkable node is never placed into a cell that
  overlaps the collision box of a live mob (guards, bosses, NPCs) or another
  player; a body spans several cells, and a box that only touches a cell's
  face does not count. The placer's own body is exempt (Round 78 ruling 8),
  so towering (a block under one's own feet in a jump) works. The line is "Cannot place a block
  where someone stands.". A protected cell keeps its protection line.
- **A walkable falling node** (sand, gravel) is tested where it lands: when
  the landing cell overlaps a live body it drops as an item instead, also
  when its support was dug.
- Ladders the world already has stay, and cages are accepted: a bystander
  nobody targets may still wall a guard in.

### Recovery

- **No natural HP regeneration** (user decision 2026-09-29,
  [WP audit](../planning/wp-audit-2026-09-29.md#user-decisions-2026-09-29);
  WP21 closed): food is the recovery system out of combat; in-combat healing
  is the healer's/potion's job.
- **Food v2 restore buff** (R7.1/R7.2, decided 2026-09-18; supersedes R9 from
  2026-09-17; `items_crafting.md` §3.7 owns the tier table). Eating grants a
  runtime-only **300 s** buff with one tick every **5 s**. Only one food status
  may run; the latest replaces it. Every food has fixed instant HP by tier.
  Eating in combat is rejected before consuming the item or replacing a buff,
  with a short HUD notice. Accepted eating heals immediately; there is no
  deferred instant-heal queue. A successful serving plays the shared eating
  sound at **0.5 gain**; every refusal is silent. Existing regeneration pauses during combat;
  the status duration and secondary modifiers continue normally.
  - Raw/unprocessed food regenerates **2%** of maximum HP per tick at every
    tier. Wild Cocoa follows that HP rule.
    Food restores mana only through the Caster dishes, which every class may eat (Round 56 ruling 10;
    without a mana pool the mana part does nothing).
  - Dishes read their HP, mana or split regeneration plus secondary modifiers
    from tier data. Current cooked fish and meat are T1 HP dishes.
  - The natural replacement cadence is about **12 servings per hour**.
- **Healing potion**: instant fixed amount, **30 s shared cooldown** (60 s
  until Round 78 ruling 1; shown in the status row while it runs)
  (Alchemy craft, 70 to 1350 HP by tier; the vendors' Weak Healing Potion
  heals 35 HP). The potion holds the
  in-combat monopoly and is paid for in cooldown; a dish may restore
  more in total, but only out of combat and over seconds. Each food tick
  due during combat is skipped while the 300-second buff keeps running.
- **Alchemy** (2026-09-18, tiers since Round 33, [item_tiers.md](item_tiers.md)
  §5): Healing and Mana Potions I–VI restore **70 / 200 / 400 / 650 / 1000 /
  1350** and every potion and draught shares one persistent 30-second clock;
  the mana half may be consumed at full mana. Every successfully consumed
  potion, draught or elixir plays the shared drinking sound; a refused use is
  silent. Antivenom clears poison,
  Swiftness grants +30% speed for 5 seconds (+10% before Round 88), and Cave Draught grants night
  vision for 10 minutes. One elixir status is active at a time and stacks with
  food: at T1–T6 Vigor grants +4.0/4.8/5.6/6.4/7.2/8.0% maximum HP, Focus
  +5.0/5.6/6.2/6.8/7.4/8.0% maximum mana, Precision +4.2/5.2/6.0/7.0/7.8/8.6
  percentage points crit, Stoneskin +0.8/1.6/2.4/3.2/4.0/4.8 armor rating
  (shown +8/16/24/32/40/48) for 30 minutes; Deepwater grants water breathing for 10 minutes. Ordinary
  stat elixirs last 15 minutes. None of the elixirs touches the potion clock.
- Mana regeneration is **`1 + 0.15 × level` mana/s** out of combat (1.15 at
  L1, 2.5 at L10, 5.5 at L30, 10 at L60), multiplied by the Troll
  `ooc_regen_mult` perk. In combat the base rate is
  **`max(0.25 × (1 + 0.15 × level), 0.0025 × maximum mana)`**; the Troll
  perk does not apply, and no talent changes it since Round 53 (the old
  Cold Focus went with the old trees). Trinket mana regeneration (`grug_core.trinket_mana_regen`)
  adds on top in and out of combat; it and the other trinket specials
  (Battlebeat rage, the Reclaimer's Mark, Last Light) are owned by
  `items_crafting.md` §6.2
  ([trinket exception](items_crafting.md#trinket-exception-one-prefix-one-suffix-one-special)).
- The Troll perk (`ooc_regen_mult`, ×1.5) also multiplies food healing,
  instant and per tick (`grug_food.heal_multiplier`, Round 26).
- Food regeneration and pool bonuses are percent-based, but consumables now
  have tier minimum levels through `_grug_ilvl`. The neutral base pool spans
  26 at level 1 to 2696 at level 60, while class factors and pool percentages
  remain independent.
  Plain-looking HP and Mana enchants are internally percentages of the base
  pool and show both that percentage and its current-level absolute value.
- Every timed effect on the player is shown in the **status icon row**
  (`inventory_equipment.md` §5; Round 26, the status-icon package of WP
  audit D10), which replaced the first-pass text list. The combat state is
  not a status: a 32 px gold-framed crossed-swords icon right of the health
  bar replaces the former "Combat" text there (`grug_core/combat_hud.lua`).

## 6. Player and mob nameplates & con colors

- Every mob except a critter carries a nametag: `<Name> [Lv X] HP/maxHP`,
  updated on damage (Round 67 ruling 25: no tag on critters, nor on the
  plain citizens of a settlement, `settlements.md`).
  The exact level is readable to each viewer independently within nametag
  range.
- Nametag and Target Frame HP use one compact formatter: values below 1000 are
  full integers, 1000–9999 use one truncated decimal (`2300 → 2.3k`), and
  values from 10000 round to whole thousands (`51234 → 51k`;
  `grug_core.format_k`, used by `mods/ENTITIES/grug_mobs/levels.lua`).
- **Nametag visibility is proximity-capped per viewer** (25/30 m decided
  2026-08-07; per-viewer carrier mechanism decided 2026-09-18). A tag becomes
  visible when that viewer moves inside **25 m** of its parent, becomes hidden
  beyond **30 m**, and retains that viewer's prior state in the hysteresis
  band. One player's movement never changes another player's view. The radius
  sits just past the 20 m target-frame reach: everything a player can frame
  has a readable tag, plus a margin.
- Every player carries the nametag
  **`<Name> [Lv X] HP/maxHP`**, for example
  **`Thomas [Lv 5] 35/60`**. It updates immediately when HP or level changes
  and writes no property when the text is unchanged. The numbers remain plain
  integers. A player never sees their own tag carrier.
- Implementation: every tagged mob, tagged NPC, vendor and player owns one
  invisible, non-pointable, non-physical, unsaved child entity, and a faction
  unit a second one while a viewer of the other side is in range (friend and
  foe, below). The parent's
  nametag stays empty (non-players) or alpha-zero (players). The child carries
  the text, inherits the parent's nametag height, and uses the engine's managed
  observer set for the per-viewer rule above. One central pass, spread over
  eight steps of each second, snapshots player positions and manages every
  carrier once per second; unchanged observer sets are not written. Carriers have no per-entity `on_step`: the central pass also
  removes an orphan, while explicit parent lifecycle hooks remove the ordinary
  cases immediately. A **player's** carrier that is gone, invalid or detached
  is rebuilt instead (Round 78 ruling 7): the engine drops an unsaved entity
  whose map block is not in memory (the character waiting point at
  y = 31000), so the pass replaces it once the player stands on loaded ground,
  and every refresh of the player's tag (also with an unchanged text), a
  grug_home teleport, a respawn, mounting and dismounting re-ensure it at once.
- **Con colors are per viewer** and live in a **HUD target frame** (the
  mob you look at/punch; a nametag's colour is per side, not per level). The
  frame's **reach is 20 m** — our choice, not an engine constant: far
  enough past the 16 m view_range of our longest-sighted ground mobs to
  size up what is about to notice you, and inside the ability targeting
  ranges so what you can frame is roughly what you can hit. The frame
  also works on **players** (name + faction, faction-colored); an enemy
  player also shows "(flagged)" or "(protected)" from their own PvP flag
  (Round 31), red only while both are flagged and can fight, else gray. It refreshes
  twice a second from the crosshair's own skill ray when that ray reaches
  20 m and settles the question (nothing in reach, a wall, or a framable
  target first), otherwise from a 20 m ray of its own.
  Relative to the viewer's level L (mobs), a gradient by d = mob level − L
  (Round 46, the green end at −9 since Round 49; one integer RGB colour per
  level, `grug_xp.con_gradient`, which the quest HUD's level labels use too
  since Round 65). A mob is gray exactly when its kill would pay the
  viewer nothing: the frame asks the settlement's own predicate
  `grug_mobs.player_kill_xp` (`levels.lua`), so the two cannot drift:

| Relation | Color | XP |
|----------|-------|----|
| no XP (d ≤ −10, own faction, critter, `_grug_xp_reward` 0) | gray `#aaaaaa` | none, "(no XP)" |
| d = −9 … 0 | green `#55ff55` to yellow `#ffff55`, evenly per level | 10–100 % (−10 % per level below) |
| d = +1 … +5 | yellow to red `#ff5555`, evenly per level | 110–150 % (+10 % per level above) |
| d > +5 | red `#ff5555` | 150 % |

  Players keep their relation colours: own faction green, enemy red, gray when there is nothing at stake.

- **No skull tier** and no extra damage bonus for high-level mobs —
  mob damage already scales via the level formulas; the nametag carries
  the exact level anyway. The only level modifier is §2's malus on player
  damage against higher-level mobs.
- Implementation: shared carrier in `grug_core`, mob text and gray-XP rule in
  `grug_mobs`, player text in `grug_factions`, target frame HUD alongside WP6.

## 7. Offhand

- The engine has **no native offhand**; the offhand is the `grug_offhand`
  inventory list of `grug_inventory` (after VoxeLibre's `mcl_offhand`
  pattern; [inventory_equipment.md](inventory_equipment.md) §2).
- **The offhand is per class** (Round 28 ruling 25): **Warrior** — a shield
  (only Warriors equip shields); **Mage and Priest** — the "Caster offhand",
  a Tailor spellbook; **Scout** — its **melee weapon** (sword or dagger),
  shown as "Melee", while its Weapon slot is shown as "Ranged" and takes the
  bow. **Both hand items always count toward stats for every class.** Strike,
  Opening and every melee skill swing the Scout's Melee item (bare hand when
  empty); its bow skills read Ranged. There is no dual-wield: no class
  swings two weapons at once, and no dual-wield class path in V1.
- Equip rules (enforced centrally): occupied hands total at most two.
  Shields, spellbooks, the bow and every one-hand weapon count one hand;
  staff and greataxe require an empty offhand.
- **The mechanism of the two-handed rule** (decided 2026-08-08, shipped
  with WP35 — the weapon slot is the first place it can be enforced):
  items declare a hand count in `_grug_hands` (**greataxe/staff 2,
  sword/dagger/wand/bow 1**; a missing field means one-handed). Gathering tools,
  including Woodcutting Axes, are ineligible for Weapon. The weapon/offhand
  `allow_put` refuses pairs whose occupied hands exceed two, in both directions,
  with a message explaining the trade. Eligibility: `inventory_equipment.md` §2.
  It is a **refusal**, never an automatic
  unequip of the other slot; the drag refusal names the shift-click way.
  Since Round 66 (ruling 1) a shift-click of a two-hander on the Character
  page swaps both hands in one step, the offhand piece into the inventory
  when it fits there (`inventory_equipment.md` §1).
- Consequence, and it is a gameplay rule rather than a technicality:
  **carrying a shield or spellbook costs you the two-handed weapon.**
  Greataxe and staff users choose between the offhand and their weapon. The
  refusal text says so rather than failing silently.
- **No carried light** (user decision 2026-09-29,
  [WP audit](../planning/wp-audit-2026-09-29.md#user-decisions-2026-09-29) C5):
  torches are not offhand items and nothing carried gives a moving light
  radius.

### Control and threat expiry

Taunt retains three seconds of forced targeting and top threat times 1.1. Threat
accumulates without time decay; valid rivals need more than 120% of a valid
current target's threat. Taunt and player threat refuse evading mobs before
forcing a target or changing the ledger. A suppressed switch remains pending through the forced
window and is reconsidered after expiry even without a new hit. Invalid current
targets do not impose hysteresis on valid rivals. Charge stun lasts 0.75 seconds
on accepted hits, excluding bosses; it cancels pending attacks and
blocks movement and attack execution, preserving gravity.

**Bosses refuse control** (Round 89.2 ruling 10): a player's root, slow or stun
on the boss himself does nothing: no speed change, no clock, no frost or stun
look, while
the ability's damage and every other effect land as on any mob (Ice Nova still
readies Cold Shock, Hamstring's cut and Snare Shot's ring still show). There is
no "immune" message, as for the stun. The boss himself is a king or a General,
or whoever carries an encounter's ledger id that is not a royal group's: the
Expeditions' bosses (Flintback, Auditor Nemm, Duewarden, the Test Vault's
golem), the six kings and the two Generals, the dragons and the rift's boss.
"Royal guards, bodyguards and all adds shall be slowable and rootable. Only the
bosses themselves are immune" (the user): the kings' royal guards and the
Generals' bodyguards, an ordinary elite, an Expedition's elite, an add, a
dragon's whelp and a king's summon are rooted and slowed as before, and
stunned: "Guards and bodyguards may be stunned too; only the bosses are
immune" (the user; until then a guard, sharing his king's or General's ledger
id, refused the stun). A stunned guard stands for the stun, neither follows
his king nor fights, and follows him again after it. A boss's own hold (the
elite wind-up, the rift boss's pulse) is not a player's and still holds him.
The rule lives in the three verbs (`grug_mobs/init.lua` `is_boss` for `root`,
`slow` and `stun`), so no ability carries a copy; a king and a General carry
their mark from their placement on (`start_npcs.lua`).

## Global non-player damage scale

The startup setting `grug_mob_damage_scale` (main menu section *Combat*)
defaults to **1.5**; **1.0** retains the prior unscaled damage. Valid values are 0–10; invalid/nonfinite values
fall back to 1.5. Apply it exactly once to damage from all non-player
combat actors: ordinary/neutral mobs, guards, adds, elites/rares and bosses.
It covers melee, projectiles, auras, DoTs and authored attack ground effects,
including fixed-damage consumers as well as level-derived damage. Player
attacks, fall damage and ordinary environmental damage are unaffected.
Derived arrow/boss damage must not be multiplied again. This setting does not
change HP, density, aggression range, armor, rewards or ability cadence. The
same-level TTK check's raw TTD band is stated at 1.0; at the default 1.5 a
player takes half again as much per hit (Round 81 ruling 4).

## Nametag categories and injured health sprites

**Friend and foe** (Round 72, the user's ruling of 2026-11-07,
[plan](../planning/round72-plan.md) §2.8). A faction unit (a player with a
faction, a guard, royal guard, captain, commander, bodyguard, King, General,
or a settlement NPC) shows **green to its own side and red to the other**;
an NPC that never fights (villagers, elders, vendors, trainers, quest givers)
shows **light green and light red**, so a player sees it will not attack. A
viewer without a faction (only at the start position) sees the friend
colour. Since a nametag's colour is one property for all viewers, a unit's
two colours are two carriers: the one its callers hold serves its own side
and every viewer without a faction; the **foe carrier exists only while a
viewer of the other side is within tag range** and is made and removed by
the same central pass, which reads each viewer's faction once per snapshot.
The text reaches both carriers; the HP bar and the visibility callbacks see
both sides' observers together. A fighting mob's faction is its
`_grug_faction` (from its definition, set when it activates, so a guard or
King is never shown in another colour); a peaceful NPC's is its
settlement's, a capital's mount displays included (gear displays carry no tag). A summoned add
carrying its King's faction counts as a faction unit too. Every NPC and
guard is friend or foe (user ruling, Round 72): the guard violet and NPC
lavender categories remain as settings but no NPC or guard shows them.

Everything else keeps one colour for all viewers, with the existing 25/30 m
observer hysteresis: mobs without a faction stay red when aggressive, yellow
when neutral and white as critters (the Bedrock Sentinel is an aggressive
mob, no guard, since Round 72), and a player without a faction stays white.
Ten categories have configurable
foreground/background RGBA settings loaded once at server start: aggressive,
neutral, guard, npc, player, critter, friend, foe, npc_friend, npc_foe.
Defaults are red/yellow/violet/light lavender/white/white/green/red/light
green/light red respectively, with black background alpha 64/255 (about
25%). Other bosses, elites and adds reuse their behavior or faction-role category;
mounts get no additional tags. A neutral animal stays yellow when provoked.

A startup boolean (default on) enables a small green camera-facing sprite bar
for living injured combat mobs, bosses, guards and other fighting faction
units, seen by both sides. Hide at full HP or death;
no bars for players, critters or peaceful NPCs. Keep existing HP text. Reuse the
nametag visibility pass and observers; update fill only when visible integer
percentage changes. Bars are ephemeral/nonphysical/nonpointable and removed
with their parent. No individual-player copies or additional proximity scans.

Startup presentation settings:

| Category | Foreground setting/default | Background setting/default |
|---|---|---|
| Aggressive | `grug_nametag_aggressive_foreground` / `#ff4b4b` | `grug_nametag_aggressive_background` / `#00000040` |
| Neutral | `grug_nametag_neutral_foreground` / `#ffd447` | `grug_nametag_neutral_background` / `#00000040` |
| Guard | `grug_nametag_guard_foreground` / `#b76cff` | `grug_nametag_guard_background` / `#00000040` |
| NPC | `grug_nametag_npc_foreground` / `#d8c5ff` | `grug_nametag_npc_background` / `#00000040` |
| Player | `grug_nametag_player_foreground` / `#ffffff` | `grug_nametag_player_background` / `#00000040` |
| Critter | `grug_nametag_critter_foreground` / `#ffffff` | `grug_nametag_critter_background` / `#00000040` |
| Friend | `grug_nametag_friend_foreground` / `#4bdc4b` | `grug_nametag_friend_background` / `#00000040` |
| Foe | `grug_nametag_foe_foreground` / `#ff4b4b` | `grug_nametag_foe_background` / `#00000040` |
| NPC friend | `grug_nametag_npc_friend_foreground` / `#b9f5b0` | `grug_nametag_npc_friend_background` / `#00000040` |
| NPC foe | `grug_nametag_npc_foe_foreground` / `#ffb3b3` | `grug_nametag_npc_foe_background` / `#00000040` |

`grug_injured_mob_hp_bars` defaults to `true`. Invalid colors fall back to the
category default. **Every bar is world-sized** (Round 28 ruling 10): an
ordinary bar is 0.8 by 0.1 nodes whatever the mob's `visual_size` (a fox drawn
at 10 and a serpent drawn at 0.3 get the same bar) and hangs 0.12 nodes above
the mob's selection-box top, just under the nametag, which the engine draws
0.3 nodes above that top. The two dragons keep explicit world-space profiles
of 3 by 0.25 nodes, anchored just under their nametag: Wyrmglass at 2.77 nodes
above origin, Stormscale at 2.97. Billboard width and height are world
dimensions and are never divided by the parent's scale; only the attachment
position compensates it. A tier rescale after the bar exists re-attaches the
bar at the new box top, and the nametag carrier copies the rescaled box.

**Selection boxes match the model** (Round 28 ruling 10). Every mob whose
rendered mesh clearly exceeds its box (more than a quarter node) has a
rotated selection box (`rotate = true`, it turns with the mob's yaw) built
from the measured mesh bounds of its stand animation, horizontally never
narrower than its collision footprint, rounded out to 0.05 node
(`tools/r28_a3/mesh_bounds.py`). The collision box stays the movement
footprint. The boar family and the Ibex had such boxes already.
The server's aim hits a rotated box exactly where the client draws it at
every facing (Round 35; the engine's server raycast gets these boxes wrong,
[upstream workarounds](../technical/upstream-workarounds.md) §1).
There is no screen-space boss HUD. The sprite remains perspective-scaled. Flight visuals use a duration bounded to
0.05–2 seconds, so a shot never causes long pursuit.

## Expedition packs

Round 71 (the user's rulings, [concept](../planning/round71-expeditions-concept.md)
§2; `grug_expeditions/packs.lua`). The mobs of one encounter `room` are a **pack**.
Everything else of §3 and §4 holds for them (threat, taunt, hysteresis, loot tag,
XP); these rules replace the leash, the pursuit policy above and group alerts.

- **Pulled whole.** A hit, a threat gain, a hit taken or a mob taking a player as its
  target puts that player on the pack's **list** and sets every member on them,
  whatever the family (golems too). Mobs of a pack call nobody else: no alert crosses
  to another pack.
- **No de-aggro.** No leash, no contact timeout, no give-up distance, no patience,
  no soft de-aggro. A failed path search resets nothing.
- **No easing of the pull** (0.72.0): the aggro radius by level gap does not shrink
  for an Expedition's mob, and the Undead truce does not hold against it. Both read
  one mark, `_grug_expedition`, which `packs.lua`'s spawn sets on every mob of every
  pack, the boss included.
- **In combat.** Everybody on a list stays in combat (`in_combat`) until the pack is
  dead or they leave the list, so a waystone and Return Home stay refused: a pulled
  pack ends in a win, a death or a logout. It is a short timer the pack's once-a-second
  tick renews, about three seconds after the last mob dies at most, and a list can
  only hold players who are online, alive and inside.
- **A dead player leaves the list**, and the mobs forget them: back at the start
  waystone they are hunted only if they engage again.
- **Wipe.** With nobody left on its list the pack leaves combat: the living forget
  everything, heal and run home (the evade of §4, all the way to their marker), and its
  dead stand at their place at once. A fully dead pack stays dead. A respawned mob pays
  XP and drops like any other. The boss is a pack of one: a wipe heals it and sends it
  home, and the credit of that attempt ends with it. Since Round 72 it also follows the
  bosses' reset rules (§4 "Kings and bosses"): its room is its range, a player who
  leaves the room leaves its list, 15 s without an attack reset it, and its reset is
  the wipe. A failed path search does not move it.
- **Left behind.** A mob must never hold anyone with nothing able to reach them, and
  a mob in an inactive block has no step. So the tick looks at every living member of
  a pulled pack once a second. More than **32 nodes** from its target it jumps beside
  them, inside the active blocks of a player near it (`active_block_range` 4). **8 s**
  without getting a node closer, and not able to strike (in reach, or a shot, in sight):
  it jumps; a failed path search jumps at once. Without a live body (its block went
  inactive) a new body stands beside the player at the old health, and the old copy
  removes itself when it wakes. A jump lands on a free cell with a floor that the player can see, else on
  the player's own.
- **The way inside** (Round 74, `grug_expeditions/navigation.lua` and `walkgrid.lua`;
  [format](../technical/expedition-template-format.md)): every path of an Expedition's
  mob goes over its template's walk grid, one per template shared by every run. In a
  chase the search is A* over the grid, to the target itself at any distance, its
  steer points needing no check, and the walkable line reads the grid, no node; the
  mob tests that line on its first step at a target and every **0.5 s**, and searches
  as soon as it is blocked (once a second at most, the lockout above); the stuck
  detector stays the net, and three failed searches give up as above (a pack's mob
  jumps). The evade's guide walks the distance field of the mob's home (built on first
  use, kept for the server's life): once a second the furthest of the next **12**
  cells of its way home that it walks to in a straight line; when that cell is nearer
  than **3 nodes** (an alcove, a tight corner: the mob would run past it before the
  next decision) the furthest of the twelve instead, round the corner. A fixed walk of
  such a mob searches the grid as soon as its line to its point is blocked and follows
  the path, steered every step; one search a second at most in both modes. A moment
  off the grid (more than **2 nodes** from a walking cell its body fits) the guide keeps
  its last point **2 s**. A mob whose home the grid cannot reach (no way over it, The
  Last Mint's lake; or still off the grid after that hold and a fresh stretch of more
  than 2 s walking straight home, at the once-a-second decisions about **5–6 s** after
  it left the grid: fallen into that lake) is **set home at once** (the user, 2026-11-10), placed the way a pack's jump places a mob,
  instead of the 40 s teleport.
- **Idle** a pack's mob stays within 8 nodes of its marker, so packs can be fought one
  at a time.
- **Logout.** Logging out on a list counts as a death with Round 70's penalty, once
  ([durability](durability_repair.md)), and takes the player off the list; it happens
  at the next login, and a shutdown is no logout (`home_travel.md`).

## Ambient pursuit policy

This revision supersedes ordinary ambient chase-anchor and contact rules in §4.
Free-roaming combat mobs have a 15-second incoming-damage grace clock starting
on initial aggro. Effective player/guard HP damage, including DoT ticks, resets
it; outgoing hits, taunt and threat-only changes do not. There is no distance
from a damage-origin anchor. For a live current target, expiry only triggers
return when that target has moved at least 0.25 nodes horizontally since the
previous existing roughly one-second leash sample (squared X/Z displacement,
no direction or mob-distance comparison). Initial samples and target changes
establish a new baseline and never imply movement. Stationary targets keep the
fight active without resetting the damage clock: moving later can immediately
trigger return, and sideways/circular movement counts. Vertical motion alone
and smaller per-sample jitter do not count. This applies to melee and ranged
pursuit; outgoing mob attacks never sustain or end the clock.

Dead/unavailable targets and abandoned no-target encounters retain existing
cleanup; temporary pack flight without a target must not pin an expired fight.
Sampling state is runtime-only and cleared with the encounter. A reset heals
the mob; it runs home (invulnerable, with the 40-second teleport fallback) only
when the reset finds it outside its wander radius below, and only until it is
back inside that radius (Round 36 §2.14.2, §4 Evade). The 15-second clock
still starts at the first aggro.
Bosses/retinue, fixed guards, camp-owned mobs and location-bound rares keep their
existing encounter/post lifecycle and bounds. No additional terrain is loaded
to preserve a distant target.

**Wander leash (Round 24):** outside combat a free-roaming mob idles within
**32 nodes** (`grug_mobs.WANDER_RADIUS`) of its spawn point: once it has
wandered further it walks back with the camp roam cap's one-second nudge.
It applies to idle standing and walking only, so pursuit keeps the policy
above and there is no chase leash. Camp members keep their 20-node roam cap;
patrollers, named rares, bosses and summons, royals, bespoke no-leash actors,
NPCs and water-bound swimmers keep their own movement rules. Player participation/credit rules remain separate.
Friendly guard healing stays deferred; current healing targets remain players.
Round 28 ruling 4 keeps the leash anchored at the spawn point with radius 32;
spawn regions (about 100–200 m across, `spawn_regions.md`) keep mobs near
the region they spawned in. Members of a recipe camp (ruling 37) roam free
under this leash; only the camp fires keep the 20-node roam cap.

**Road and town push (Round 28 ruling 2):** roads and towns should feel safe
to travel and rest in without becoming a combat refuge. An idle (standing or
walking: no target, not following, not evading) free-roaming mob with the
**aggressive** disposition probes every 4–5 seconds of the leash slot (the
period picked per mob and probe, the first probe of an activation at a random
slot) eight points on a horizontal ring of radius equal to its `view_range`,
at its own height. A point hits on a road, bridge, village or (Round 31) PvP
fortress or war camp with its protection margin
(`grug_core.world_feature_at`) or in a start town or capital city
(`grug_zones.hard_protection_kind_at` "town"), or (Round 69) on an active
Claim Stone's claim, the same test as a spawn refusal: a draft or an unfuelled
claim does not push. Other POIs (including
outposts and hostile camps) do not push. With any hit the mob walks along a free ring
direction, never toward a hit: the free direction closest to the opposite of
the hits' mean direction (when the hits cancel, as for a mob standing on a
straight road or a crossroads, the free direction with the most free
neighbours; ties go to the direction nearer its spawn point, then to ring
order). When all eight points hit it walks straight toward its spawn point
(no push without one). It uses the wander leash's nudge. Inside the
wander radius the push steers; outside it the leash walks the mob home and the
push is not asked, so the two never fight. A claim counts for this idle push
only: the spawn drift band reads the road and town test alone, so a claim has
no band around it (hostile spawns are refused inside it). A mob whose spawn
point lies on an active claim is pushed by no claim, or the push and the leash
would pace it at the leash's rim; roads and towns still push it, and it goes when
`remove_far_mobs` takes it. Neutral mobs, critters, NPCs, camp
members, patrollers, rares, bosses and the other bound actors are never
pushed, and pursuit is unchanged: a fighting mob follows its target across any
road. It is a tendency, not a guarantee (the random walk may carry a mob back
for a while). Code: `grug_mobs/roam_avoid.lua`, called from `aggro.lua`
roam_check.

## Out-of-combat mob recovery

Living registered world mobs, guards and bosses recover to full HP after 30
continuous seconds of genuine idle time, rather than incremental regeneration.
This supplements the existing immediate full heal on a confirmed leash reset.
It never revives dead entities or changes damage, resistance or pursuit rules.

Use the existing one-second mob maintenance cadence. Observe actual entity HP:
any decrease, regardless of source, restarts quiet time. An attack target,
attack state, flight/flop, evade, or pending boss attack blocks idle recovery.
Only calm standing/walking qualifies; temporary target gaps cannot immediately
heal. Initialize a fresh quiet period on activation; clocks remain runtime-only.

Members of one boss encounter share recent activity, including king/retinue and
boss summons. A fighting or newly damaged member blocks the others' idle heal,
even when a following guard temporarily has no target. Use runtime activity
timestamps, not the reward-participation ledger (which can remain after combat).
No additional proximity scan or pathfinding is required. The full-heal operation
uses the existing reset transaction, retaining health bookkeeping, tag cleanup,
boss action cancellation and encounter ownership rules.

## Stun presentation

An accepted stun emits one small, bounded golden particle burst above its
target. Rejected, immune and dead targets emit none. This is feedback for the
existing stun result, not a separate control effect or damage source.

## Skill particle effects

Round 40 (round40-plan.md §2.4–§2.6, §2.15): every player skill but Strike
shows a single-colour particle effect, built from the accepted catalogue
`tools/r40_v3/effects.py`. One path plays every effect: the named emitters in
`grug_core/particle_effects.lua`, played by `grug_core.particles`
([module guide](../technical/module-guide.md#combat-and-classes)).

- **When:** an effect fires only when the skill really fires: a cast that
  passed every refusal, a swing proc that landed (its post), a proc window
  that opened, an arrow launch that committed. Never on the Strike fallback
  of a skill on cooldown, without charge or without its resource, and
  never on a refused cast. **Strike** has no effect.
- **The effects:** Ice Nova a flat frost ring out to the nova's radius over
  a slower mist; Fireball an ember splash and a dark puff on impact; Mighty
  Blow a red slash hanging diagonally in front of the warrior plus the six
  blood drops; True Draw, Snare Shot and Split Shot a trail along the
  launch line over the flight time, tinted per skill (Loose none since Round
  53, Arrowfall's own on its first arrow); Charge a dust ring around the
  target on arrival (the dash's dust trail is `grug_abilities.charge_dust`);
  Hamstring a red cut across the legs; Taunt motes above the target; Bellow
  a steel-grey ring out to its radius; Hold Ground a rising bronze ring;
  Blink an implosion where the mage leaves and a burst where it arrives;
  Rime Mantle frost motes drifting onto a shell (Glacial Ward's former
  effect, kept under its id `glacial_ward`); Heal rising motes; Shield a
  pale-gold shell; Mend three rising motes on the cast and on each tick;
  Word of Ruin gold motes streaming from the target to the priest; the
  landed Snare Shot a green ring at the legs; Sidestep a pale-green
  shimmer; Sprint a dust kick behind the scout; the landed Opening a white
  flash. Round 53 retinted Taunt, Bellow, Hold Ground, Blink, Heal, Mend
  and Word of Ruin to their tree's colours and plays the picked cards of
  `tools/r52_pfx` for every other new skill, each registered under its
  card's id (the cast, the flight, the impact, a window's swing, a ground
  area's warning, fall and burst through `area.delayed`). **Procs** (the
  readiness windows Cold Shock, Retort, Clear Conscience and Follow the
  Line, the Last Light and Reclaimer trinkets; the colours of Ruination and
  Unbroken stay registered with no caller) share one flash, a ring of eight
  motes rising around the player, in a colour per proc
  (`grug_core.PROC_COLORS`). Critical hits, absorb soaks and the level-up
  burst keep their look.
- **The look** (after Round 54, the user's pick on 2026-10-21: "glowing and
  vivid"): every skill and proc effect tints a soft white mote
  (`grug_core_mote.png`) instead of the grey smoke puff, which darkened every
  colour to about half, in its tree's vivid tint (`tools/r52_pfx/effects.py`
  `VIVID`). Light, spark, magic and fire particles add onto what is behind
  them (`blend = "add"`) with glow 14, so they shine at night and in caves
  and only self-light; dust, earth, wood splinters, smoke, frost mist and
  blood keep the plain blend. The same rule covers the boss and mob effects,
  crits, absorb soaks and the level-up (the user, 2026-10-21): their lights
  add with glow 14 (the catalogue's pale tints made more saturated; colours
  the mob code passes, such as a king's kit or a dragon's breath, stay),
  their dust, smoke, wind, webs, leaves and splashes stay plain, and the
  material textures (blood, rock, bubbles, opaque snow, the rift spawn's smoke, dust
  and wind) keep their look.
- **Smite** (2026-10-21) is a small Final Word: a hammer falls from 3.2 m
  onto the target and a gold ring of eight springs out to about 1 m as it
  lands (Final Word: a 7 m column with a large hammer inside it and a ring of
  20 to about 2 m).
- **The priest's symbols** (Round 66, the user's picks of 2026-10-28): the
  skill effects' only symbol textures, ivory and gold
  (`grug_core_fx_hammer.png`, `grug_core_fx_book.png`), so they take no
  tint; each is one single particle, lit like every skill light (added,
  glow 14), falling straight down without fading. Smite's hammer (size 7)
  falls head first in 0.15 s, its head landing at the target's feet, and
  the ring follows the fall; Final Word's hammer (size 12) falls with the
  column in its 0.1 s; Censure's book (size 16) replaced the falling seal
  with the same timing. The damage stays instant (Censure's after its
  delay, as before). Smite plays 9 particles (13 with the old beam), Final
  Word 46, Censure's fall 1.
- **Falls** (2026-10-21): Meteor's comet and Censure's book appear late in
  the delay and fall at 14 and 12 m/s, landing with the impact; neither fades
  on the way down. A low ceiling shortens the fall, never the delay.
- **Budget:** at most 76 particles per occurrence (Fire Rain's impact,
  Round 53; Ice Nova 64); every spawner
  is unattached and lives at most 1 s, so only players near the effect
  receive it; rings that mark a radius are single particles placed on the
  exact circle. Per-effect and busy-fight server costs:
  `tools/r40_px/costs.py`.
- **`grug_particle_scale`** (main menu, section *Combat*; default 1.0,
  0–2, read at server start): one factor for every player, with no
  per-player amount or toggle and no client detection. It multiplies every
  spawner's amount and every single-particle count, rounded, with at least
  one particle per emitter; lifetimes, shapes and speeds stay. 0 turns
  every effect on the helper off: the skill, proc, crit, shield and
  level-up particles and the boss and mob-special effects
  ([biomes_mobs.md](biomes_mobs.md) §3.1, Round 40 PM). What is not on the
  helper stays: the stun cross and root crystals (sized from the object's
  box), the food crumbs, the rift's own particles, the tails of mob
  fireballs, embers and void bolts, and the mob engine's blood, death and
  fall smoke. It exists to correct the amounts if
  web tests show a problem.
