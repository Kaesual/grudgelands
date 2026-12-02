# Class Kits — Resources & Abilities (MVP)

Decided spec (established 2026-08-06; the kits rebuilt in Round 53, round
K of the class rework, [round 53 plan](../planning/round53-plan.md)).
Implementation: WP4 (`grug_abilities`, resource HUD, damage pipeline hooks in
`grug_core`), WP19 (kit tuning, GCD, target memory), WP35 (§2b's universal
ability and §2c's ability-item skins), WP38 (§2b's proc model, which retires
WP19's GCD), and WP39 (crosshair-authoritative hostile combat, weapon-ready
reticle and projectile Fireball, shipped 2026-08-10); skill trees extend these
kits in WP11.
Attribute/derived-stat formulas: `combat_stats.md` §1/§2; threat values:
`combat_stats.md` §4.

**Since Round 53 every class starts with two or three starters and gains
the rest of its kit from its two talent trees** ([skill_trees.md](skill_trees.md)
§1.1: unlocks, transforms and one ultimate per tree). The numbers below are
the frozen balance calculator's; a talent re-tunes them, and a talented
skill is the design working, not a bug. A **fourth class, the Scout**
([scout.md](scout.md)): leather armour, a bow and a blade. The Scout carries
its bow in the Weapon slot, shown as "Ranged", and its sword or dagger in the
offhand, shown as "Melee" (Round 28 ruling 25): bow skills read Ranged,
Strike and every melee skill read Melee. Each skill swings exactly one slot's
item; no class gets a second strike, damage roll or talent axis from the
other hand. Every class's offhand is class-specific — Warrior a shield, Mage
and Priest a spellbook ("Caster offhand"), Scout the Melee blade — and both
hand items always count toward stats (`inventory_equipment.md` §2). The numbers in the
§3–§5 tables are the **untalented base** values. The user's ruling of
2026-09-16 removed **class changing** from the game entirely, admins
included.

Core principles:

- **Instant abilities + cooldowns, no cast times** (kept by the user's
  "maximally simple" rulings of 2026-10-19). A heavy skill may instead
  occupy the next action for a while *after* the cast (§2b "Scheduling",
  the action clock); every area effect triggers exactly once. Travel home, including
  to a Claim Stone ([housing.md](housing.md) §8), is immediate and uses no
  cast.
- **Abilities use indestructible, bound inventory representations.** The base
  kit, including Strike, is inserted once at character creation. Since Round
  44 representations live on the hotbar only (`inventory_equipment.md` §6);
  dropping one or returning it to its catalog icon deletes only that copy,
  without a world drop or lost entitlement. The Talents & Skills catalogue
  restores an unlocked ability only when no carried copy exists. External storage, equipment slots and trading refuse these items.
  Reconnect and talent changes normalize existing copies without re-granting
  discarded ones. Left click attacks or casts; a running charge or cooldown
  shows as the overlay on the skill's hotbar slot (§2b "The cooldown
  overlay"). Appearance follows §2c.
- **Skills pick up drops within hand reach.** A fresh physical LMB press
  attempts pickup of the first visible dropped item within 4 m exactly once,
  unless a hostile stands behind it (loot never hides a hostile; the press is
  then a combat press). Combat range never extends pickup reach; pickup does
  not also cast. A press that is the click on a drop picks up that drop
  even when the server's ray misses it (the client may draw it elsewhere),
  if the server has it within 6.6 m of the eye (hand reach plus the
  engine's own interaction tolerance; 0.49.1).
- **No global cooldown** (removed 2026-08-09 with the proc model of §2b;
  it was 1.0 s from 2026-08-06 to WP35). A GCD existed to stop instant
  chaining, and the two limiters that replaced it do that job better and
  visibly: each skill has its **own** charge timer, and every effect costs
  a **resource**. A flat second on top of both only added an invisible
  delay — and against §2b's swing skills it would have capped attack speed,
  which is the defect that already made the Strike an exception.
- **Target memory is not action aim authority** (healing revision decided
  2026-09-24). Enemy and
  ally use separate 8 s slots. The enemy slot feeds only the Target Frame and
  other UI context: no melee hit, hostile cast or projectile may fall back to
  it. Hostile damage always follows the current crosshair ray. The ally slot
  must not redirect heals or shields; those use a currently pointed valid ally
  or the caster. Owner death, respawn, disconnect or class sync
  clears both slots, and a dead/unloaded/left target is invalidated.
- **Every ability declares one target kind.** `hostile` requires a current
  living hostile player or combat-capable mob; a client label or remembered
  target cannot override the server's faction check. Civilian non-combatants
  are never hostile targets: direct casts refuse them, projectiles pass through
  them and hostile area effects skip them. `friendly` accepts another living
  same-faction player. Friendly skills resolve to a currently pointed valid
  ally within the skill's range and line of sight, otherwise the caster; their
  ray looks past mobs and hostile players to the first friendly player (Round
  78), so a heal reaches the tank behind the boss.
  There is no remembered-ally fallback; looking into empty space always selects
  self (user ruling 2026-09-24). An aimed ally the PvP flag rules out (an
  unflagged helper, a flagged ally) is a refusal at no cost, never a self-cast
  (Round 31 ruling 9).
  Service NPCs, guards and mobs are not player party
  members and cannot receive player heals or shields. `self`
  ignores all pointed and remembered objects and anchors the
  cast on its user. Strike and every swing skill, Charge, Taunt and the
  direct casts and shots (Fiery Spark, Cold Spark, Fireball, Flame
  Lance, Smite, Rebuke, Word of Ruin, Final Word and the Scout's bow
  skills) are hostile; Blink, Rime Mantle, Hold Ground, Unbroken,
  Ruination, Bellow, Hearten, Haven, Sidestep, Sprint, Parry and Close
  Dance are self, and so are the areas cast as offensive self skills (Ice
  Wave, Ice Nova, Meteor, Fire Rain, Winter Field, Censure and Flourish:
  they hit around the caster or at the ground under the crosshair,
  [ability_targeting.md](ability_targeting.md) §4); Heal, Shield and Mend
  are friendly. A friendly skill's documented self fallback
  remains part of that skill, not a fourth target kind.
- **Two or three starters per class** (§3–§5, [scout.md](scout.md) §2);
  every other skill comes from a talent tree, two to four unlocks and one
  ultimate per tree ([skill_trees.md](skill_trees.md) §1.1). A normal
  loadout uses four to six skills; owning more is allowed.
- **Balance constraints** (decided 2026-08-06): party content is sized
  for **2–3 players**, and every encounter must be **beatable without a
  healer** (food/potions as the substitute) — the Priest makes parties
  comfortable, never mandatory.
- **Numeric ability tooltips are player-specific and exact** (Round 69 ruling
  9). Every damaging skill shows what a hit computes for this player now, in
  one form, "N damage": level, weapon (a swing skill the melee slot, the fists
  without one), gear, talents and a status's spell damage, before Crit, target
  armor and target-level malus, and without a window that may be open
  (Ruination, a Cold Shock or Clear Conscience hit). A hit on a target's
  condition (Finisher's bonus) stays a share. Healing and absorb numbers follow
  the same rule. Absorb settlement retains fractional points; its tooltip
  displays that seam's value rounded down. The
  registered item definition keeps a number-free fallback; the player's
  ability ItemStack carries the effective description and refreshes on kit
  sync and on level, talent, equipment and status-modifier changes. Its timing
  line shows the player's
  effective cooldown (a talent that shortens it, such as Quick Step or
  Onset, shows in it), the effective cost, and a swing skill's effective
  charge. Below it a **"Range: N m"** line (0.53.1,
  [fix plan](../planning/round53-fix-plan.md) ruling 8) names the effective
  pointing range, range talents and the race bonus included, for the
  crosshair skills (hostile and friendly target kinds) and the four ground
  areas (Meteor, Fire Rain, Winter Field, Censure); a skill whose range is
  a radius around the caster, and every other self skill, shows none. The
  skill texts carry no pointing-range numbers of their own; radii stay in
  the text. Strike's
  player-specific rage sentence is additionally resource-gated as decided on
  2026-09-18: only a rage-resource class receives it; mana-resource and
  class-less characters retain the class-neutral swing text (§2b).
- **Every skill states its cost** (Round 80 ruling 12) through one text,
  `grug_abilities.cost_text`: "N% base mana (M mana)" for a share of the base
  pool, M the whole mana the cast charges this player now (after cost
  talents), "N rage", or "free". The tooltip's timing line and every granting
  talent node ("Cost: …", [skill_trees.md](skill_trees.md) §2.10) use it; the
  skill texts and node descriptions state no cost of their own.

## 1. Resources

| Resource | Classes | Pool | Regeneration |
|----------|---------|------|--------------|
| Mana | Mage, Priest | `round(20 + 5L + 0.66L²)`, before mana-percent gear/talents (combat_stats §2) | `1 + 0.15 × level` mana/s out of combat, a lower in-combat rate (combat_stats §5) |
| Rage | Warrior | 0–100, starts at 0 | **+8 × the weapon's base swing interval / 1 s** per landed §2b authoritative swing (native tool and fist packets deal nothing and earn none, combat_stats §2): the same 8 per second with every weapon; **+3** per hit taken, +15 from Charge; decays **5/s** out of combat. Ruling 25 of 2026-09-16 lowered the income and raised the decay, Round 46 ruling 9 tied it to the swing interval — the ledger and what it buys are in §3 |

- **Rage is granted on damage that actually landed**, not on a swing
  attempted: a target that cancels the punch (a vendor NPC, an evading
  mob), an `immune_to` mob or a player with PvP off yields **0 rage**.
  PvP refusal, dodge and full absorb likewise pay 0 (`combat_stats.md` §2).
- **In combat** = engaged with a live mob, or another hit within the last
  5 s (10 s after PvP contact); death clears it (`combat_stats.md` §5 "Combat state" owns the rule).
  The definition lives in `grug_core` (`in_combat`) and is shared with
  recovery (combat_stats §5).
- Resources are runtime state, not persisted: mana is full on respawn and
  on a character's first join in a server run, rage is 0 on join and
  respawn. A relog within one server run keeps the mana value and every
  running cooldown and charge (Round 81 ruling 2); a server restart starts
  them over.
- Mana costs are rounded percentages of the caster's unmodified base pool,
  minimum 1. Full-pool cast counts at L1/L60 are: 5% = **26/19**, 6% =
  **13/16**, 8% = **13/12**, and 10% = **8/9**. Pool enchants and talents do
  not increase costs (cost talents lower them). Heal (10 %) therefore
  supplies 8 casts at level 1 and 9 at level 60; four untalented 25 % casts
  equal one neutral health pool before the support factor.
- **HUD: one thin bar per resource, directly above the hotbar slots**
  (user ruling 2026-09-16, shipped in round 4; it replaces the colored
  resource *line* this bullet used to describe). Every class has exactly one
  secondary bar — rage **or** mana, never both — in the same two colors
  (mana `0x4a9bd8`, rage `0xc41e3a`), with the exact numbers written inside
  the bar. The life bar sits directly above it in the same style, and the
  builtin half-heart statbars are off: half hearts were rejected as "an ugly
  approximation", and at 3235 HP one of the engine's ten hearts is 323.5 HP
  (161.75 HP per half heart, which is the step it actually draws). A
  character who has not picked a class yet keeps the secondary row reserved
  and empty, so nothing moves when the class arrives. The column the bars
  belong to is owned by `grug_core/hud_layout.lua`; no mod carries an offset
  of its own **into that column**. Details and what is still open:
  `docs/research/hud-bars.md`.

## 2. Damage pipeline (grug_core)

- Ability damage/heals go through `grug_core` helpers that roll **crit**
  (attacker's chance, ×2 since Round 33, for damage and heals) and — for player targets — **dodge**
  (combat_stats §2), then apply via `object:punch` so armor groups and mob
  death handling (XP, loot) keep working. `deal_ability_damage`'s
  `opts.no_crit` (Round 53) skips the crit roll: area hits and splashes
  never crit (Ice Wave, Ice Nova, Meteor, Fire Rain, Winter Field,
  Fireball's splash, Censure, Flourish, Split Shot's splash), as the
  balance calculator models them; heals pass the same flag to
  `heal_player` for support that never crits. Ability (cast) punches carry no
  knockback; only Strike and the melee swing skills push a normal mob back
  (combat_stats §3, Round 28 ruling 7). A future knockback skill displaces
  the mob through `grug_mobs.displace_mob`; the `damage_groups.knockback`
  velocity override no longer survives a player hit.
- Mob→player punches roll the player's dodge centrally (hp change
  modifier in `grug_core`).
- **Melee carries the melee bonus and rolls crit** (combat_stats §2). Swing
  ability stacks mirror the equipped weapon's interval for native
  animation/interaction but publish zero damage; their combat packets are
  input only, and the authoritative held loop builds a full slot-fed swing
  against the current server ray. Ordinary tools and fists do not initiate player combat; only selected
  skills may attack.
- **Threat** goes through `grug_core.add_threat` and `add_heal_threat`
  into each mob's threat table (combat_stats §4: tank abilities ×3, healing
  ×0.5); Taunt (`grug_core.taunt`) sets top×1.1 and forces the target
  through mobs_redo `do_attack(player, force)`.

## 2b. Contextual skill input

All selected skills support native empty-hand digging and zero native combat
damage. Swing versus cast describes the effect, not a different mouse binding.
Only skills initiate player combat; ordinary tools retain their gathering role.
The equipped hand slots are the combat source, never a weapon in the hotbar:
Strike and every melee skill swing the melee slot (the Scout's Melee offhand,
everyone else's Weapon slot), the Scout's bow skills read its Ranged slot. A
held skill shows the item of its own slot in first and third person.

### Left click and held input

**Hold modes** (Round 28 ruling 14; one state machine since Round 32). A
held LMB is either **gather** or **combat locked on a foe**; only the start
differs:

- **Start.** At key-down the hold is combat when the combat ray
  (non-walkable plants and dropped items never hide a mob) finds a valid
  hostile within the larger of hand reach (4 m) and the selected skill's
  range (Loose: hand reach only, its LMB is Strike or digging); that hostile,
  a neutral mob too, is its foe. Every other press starts as gather: a node,
  a protected node, a dropped item with no hostile behind it, air, an NPC or
  an ally.
- **Gather** digs and picks up, never attacks. On a protected node the hand
  may not dig (town ground, walls, undiggable dressing), the client keeps
  pointing, so the refused dig keeps the protection hint and, where
  diggable, the client's cracks; a short tap there still casts a selected
  self/support skill (Blink in a town, the same tap window as below), a
  hold only earns the hint. A self or support skill fires once per fresh
  press at its target (for a self skill air or any actor: a hostile, an
  ally, an NPC, a trader, a protected player, since 0.45.1; an ally for a
  heal) and never from a hold on its own. The only repeat while held: a
  support cast a fresh press began on an ally repeats on that same ally,
  never on another one that walks into the crosshair, and never after that
  press ends. A press refused only for the action clock waits for it
  (Scheduling, below); a waiting heal keeps the recipient its press aimed at.
- **Gather becomes combat** as soon as a hostile combat accepts is in the
  crosshair and within that reach: any mob it may attack, a neutral mob or
  critter too (the user, 2026-10-03), and a player only where
  `grug_pvp.can_harm` allows. It happens only while the selected skill
  attacks hostiles; with a self or support skill selected the hold stays
  gather (a mob walking in never makes a miner cast Ward or Blink). A
  protected player, an NPC, an ally or a hostile out of reach never
  switches it.
- **Combat** never digs: the held skill item's pointing range drops to zero
  (the client points at nothing, so it neither digs nor shows cracks) and
  the server refuses any dig, so a miss beside a living foe digs nothing.
  Each hit goes to the valid hostile now in the crosshair and reach; the
  last one aimed at is the foe (switching enemies is free, and the new one
  is the foe to wait for).
- **Combat becomes gather** when the foe is gone: dead, despawned or
  unloaded, no longer a valid target for this player (its PvP flag dropped,
  so `grug_pvp.can_harm` refuses; a mob evading home after a leash reset,
  which also never switches a gather hold), or fled farther than twice the
  reach above (`FLEE_REACH` in
  `input.lua`; a foe briefly stepping out of reach keeps the lock). A
  hostile in the crosshair at that moment becomes the new foe instead. Then
  the gather rules apply again, including the switch back to combat, also
  for the same foe once it is back in the crosshair and reach.
- **A mob evading home** after a leash reset takes no hit and is no target
  (one predicate, `grug_abilities.valid_target`, for the crosshair, the hold,
  swings and casts; Round 36 §2.14.1): a fresh press at it shows "Evading" in
  the flash line, at most once per 1.5 s, a held press stays quiet; a selected
  self or support skill still fires on the fresh press as it would at a
  hostile. A ray at a mount means its rider, for the press as for the
  crosshair.
- **A hotbar switch while held** (Round 36, the user's playtest finding of
  2026-10-05): an LMB held across a switch to another item is the same
  press, decided again for the new item as if it had been pressed with it,
  once the new item has stayed wielded 0.2 s (real time; a further
  switch restarts the wait, a release inside it acts for nothing). So a
  slot the scroll wheel only passes never fires its skill (Blink mid-fight).
  While it waits the hold acts on nothing (no Strike either), but digging
  does not wait, and a combat lock waits with its zero range. Then
  the start rule above decides gather or combat, except that a combat lock
  keeps its foe while that foe is not gone for the new skill's reach (a
  miss beside it still digs nothing). The new skill then acts as on a fresh
  press: an attacking skill casts or swings (the basic attack if it is not
  ready, below), a self or support skill fires once where a fresh press would (at
  a hostile, an ally or air; while a combat lock is kept, also at a node
  beside the foe), Loose strikes. Besides the
  wait, two things differ from a real press: it reports nothing (refusals and "Evading"; a
  held press stays quiet), and it has no tap window, so a gather hold digs
  on at once and a quick release casts nothing. Cooldowns, resources and the
  weapon clock are untouched (back to a skill on cooldown only falls back). A
  switch to an ordinary tool or an empty slot ends the skill mode (both
  stacks point again, the tool or hand digs natively); a switch back is
  decided again. Digging goes on in both directions: the client keeps its
  crack time across a wield change and the server accepts that dig, also
  during the wait and across a fast scroll. A held RMB across a switch stays
  cancelled until both buttons are released (its native place or
  interaction belongs to the old item), as does a hold a stun or death
  cancelled.

The check costs a held gather step nothing on a solid node or air, one
combat ray behind a plant, loot or an actor, and nothing at all with a self
or support skill selected.

The mode ends on release, cancel, death and leave and on a switch to an item
that is no skill; the pointing range returns then. A switch to another skill
decides it again (above) and moves the zero range to the new stack. A
release seen within 0.15 s of the decision keeps the mode (a native punch
can report a press before the control report does). The zero range reaches the client one round trip after the server
sees the press: a press on a mob within 4 m reports itself at once and the
client does not dig for 0.15 s after a punch anyway, but a press on a mob
beyond 4 m is seen with the next control report, and a switch from gather
reaches the client one round trip late, so cracks may flash briefly if the
crosshair is on a diggable node within that window (accepted by the user,
2026-10-01). The node is never removed.

Within its mode, the current first visible crosshair target determines the
action. Every operation checks its own reach: 4 m interaction/digging, 3 m
Strike, and the selected spell's authored range. Solid terrain and
intervening objects (dropped items excepted) matter.

- **Hostile:** use the selected applicable ready skill immediately. If it is
  unavailable (including cooldown, resources or applicability), the
  player's basic attack fires once instead, silently (Round 53 K8): the
  current form of Strike, which swings when it is a swing (Strike, Retort)
  and casts when it is a cast (a Mage's or Priest's basic attack). There is
  no fallback when the selected skill is that basic attack, or when the
  refusal is the action clock or the cast interval: the hold then waits, so
  a cast is never woven between swings. Holding repeats at the appropriate
  clocks; once the selected skill is ready it takes precedence again. A
  selected self or support skill fires only on the fresh press (an
  applicable heal here targets self, never the hostile or a remembered
  ally); held, the hold attacks with the basic attack. A fresh press of a
  self or support skill that only the action clock or its cast interval
  refuses waits for them instead (Round 74, below): no fallback of that
  press fires before it.
- **Friendly player:** use an applicable heal/support action on the eligible
  ally a fresh press aims at, repeated while held on that ally. No Strike
  fallback or attack through that ally. An offensive self skill (Ice Nova,
  which hits around the caster, never the ally) fires once on the fresh
  press (0.45.1).
- **Any other actor** (an NPC, a trader, a protected player, an ally the
  PvP flag forbids supporting): a selected self skill fires once on the
  fresh press, as at air (0.45.1); a heal at a forbidden ally refuses at no
  cost; nothing else acts, and nothing behind the actor is reached.
- **Hand-diggable node:** dig with hand capabilities, never equipped-weapon
  mining power. On the initial press only, a selected self/support skill
  (every self skill and the friendly heals, Heal, Shield and Mend) waits for
  the release, whether it is ready or not: a release the server sees within
  0.35 s of the press is a tap and casts (an unready skill reports its
  refusal at that tap); a longer hold digs. The window absorbs the
  release's delay (0.45.1, the user's playtest of 2026-10-10; it was
  200 ms): the press reaches the server at once; the release does too while
  the client was digging the node (its stop-digging packet carries the
  controls), otherwise only with the client's next control report (every
  server step, 0.09 s), and the server reads it at its next input pass, so
  a click of up to about 0.15 s arrives within 0.35 s in the worst case.
  Where the crosshair points during the tap does not matter (kiting with the
  eyes on the ground: another node, air or an actor); the tap still casts
  on release, aimed as it is then: a heal (Heal, Shield, Mend) tapped at
  the ground goes to the ally under the crosshair at release, else to the
  caster (the user, 0.45.1). The client's own dig completion is an immediate edge and
  proves the button was held that long, so the dig guard keeps 0.2 s: a
  completion later than that ends the tap as a hold (a node the hand digs
  in 0.3 s is dug, nothing is cast; on protected ground only the hint
  shows), an earlier one (Creative's fast hand)
  is refused, the client restores the node and digs it again. Without a
  selected self/support skill, digging begins immediately. Held past the
  window, the hold digs what it points at, also a new node; a cooldown
  becoming ready cannot interrupt the dig. A very short click in the air
  (shorter than one control report, about 0.09 s) can still go unseen
  (Round 20 limit).
- **Dropped item:** one pickup attempt at the beginning of each physical press,
  including when inventory is full; the clicked drop when the server's ray
  misses it (0.49.1). That decision does not also cast. The
  hold is a gather hold: it may subsequently dig, attack only once a threat
  switches it to combat (above), and another drop requires another
  press. A hostile behind the drop makes it a combat
  press instead: no pickup, the attack goes through the loot.
- **Empty or otherwise inapplicable context** (air, out of reach, a node
  bare hands cannot dig): one applicable self/support activation on the
  fresh press, otherwise no mechanical effect. A hold that later aims at
  air casts nothing.

Block progress belongs to the current node and is lost on retargeting. Apples,
plants and torches require positive digging time; the initial torch timing is
0.3 s. Actual removal preserves normal node callbacks, protection, `can_dig`,
drops and empty-hand tool restrictions. Digging never wears a skill item.
Crack feedback may begin during click arbitration, but removal may not.

### Scheduling and effect boundaries

Selected skill and fallback Strike are mutually exclusive in one decision.
After a successful skill, Strike must wait at least the actual weapon interval,
without shortening a later existing deadline; after a swing, a cast waits one
interval of the current melee weapon (the action clock in both directions,
Round 53 K9), and a cast holds the next cast back for its own occupied time
("You are still busy." on a fresh press inside it). A fresh press of a self
or support skill (every class's: Ruination, Hold Ground, Ice Nova, Blink,
the heals ...) refused only for the action clock or its cast interval is
kept instead (Round 74, the user's finding that Ruination and Hold Ground
never fired in melee): it fires at the first input pass its clocks allow,
as the press would have (aimed as the crosshair is then: Blink's direction,
a cone's facing, a ground point), with no fallback swing of that press
before it, and afterwards a held press goes on with the basic attack. A
waiting heal (Heal, Shield, Mend) fires only while the crosshair gives the
recipient its press aimed at (that ally, or no ally: the caster), never an
ally walking in and never the caster instead of the aimed ally; otherwise it
waits on and, if that never happens, ends silently. One cast waits at a time
and a new press replaces it; it is dropped silently on a hotbar switch, an
RMB interaction, stun, death or leave, and with its notice when another
refusal (cost, cooldown, lock) appears or after what held it back at the
press (an earlier cast's occupied time, its own interval; at least one
interval of the melee weapon) plus 0.25 s. A cost or cooldown refusal of the press itself
stays immediate and loud, a hostile-target skill never waits. Skill
cooldowns/cast intervals still apply; no global cooldown is added. A held basic attack with
a cast interval (Fiery Spark, Cold Spark, Smite, Loose) carries the
server-step lateness of its last cast, at most 0.1 s and half the
interval, into its next interval and its own occupied time, so it keeps
its pace on 0.09 s server steps; a cast after a pause carries nothing. Early clicks, release/repress,
retargeting and skill swaps cannot reset the weapon clock. Concrete equipped
weapon changes start a full interval; lag never replays missed attacks.

Combat and healing actions repeat against appropriate aimed targets. Movement
utilities such as Blink and Sprint activate once per physical press, even if
cooldown expires during the hold; Ice Nova remains a combat action. In empty
space self/support actions fire only once per press.

A melee attempt uses a single-use authoritative transaction for the current
ray-selected hostile. Native skill punch packets are acquisition/input only,
not another damage stream. Aim misses do not spend the weapon interval;
a valid attempted attack does, including a later dodge, immunity or rejection.
Existing damage, resource/proc acceptance, PvP, absorb and wear boundaries remain.
Enemy target-frame memory is presentation only and never authorizes an attack.
Friendly spells choose the current eligible visible in-range ally, otherwise
self; already-applied periodic effects retain their original recipient.

### Right click

A short RMB interaction opens the aimed NPC, door, container or other normal
interactive target. An interaction owns that press until release and cancels
pending item actions; it cannot also fire a right-click shot. Food is the exception
described below: a food press decides click versus hold first. Interaction
reach remains 4 m even with a long-range spell selected.

Loose is an ordinary LMB cast since Round 53 (the bow draw is deleted): a
press at a visible hostile looses one arrow, a held press repeats on its cast
interval (0.85 s, divided by the bow's own attack-speed affix, never below
0.65 s), and with no arrow left the held fallback swings Strike at a foe in
reach. **Bladecraft** (Veil V1), which replaces Loose in place, is the one
skill with a right-click action: **LMB swings the Melee-slot blade, RMB looses
the same Loose shot** at a hostile, on Loose's interval and the action clock
(a shot pushes the next swing by one weapon interval, a swing holds the shot
back as long). The hand shows the weapon of its last real attack, the bow
after a shot that flew and the blade after a swing at a foe (Round 72, the
user's ruling of 2026-11-07; [character visuals](character_visuals.md#4-the-weapon-in-hand));
the swing stays equal to Strike at 1.00 M. Its RMB press is neither food nor an interaction (an
interactive target within 4 m still opens instead); held, it shoots again
whenever its clock allows. Other bow skills are LMB casts with their own
ammunition and cooldowns.

Food owns its whole RMB press, whatever it points at (ruling 2026-09-28). A
release the server sees within 0.35 s of the press is a **click** (0.45.1,
it was 200 ms: an RMB release always waits for the control report, the
derivation of the LMB tap window above): on release it performs the ordinary
right-click at the target the press began on — placing a placeable food
(apple, meat blocks), planting, or opening the pointed door, container, NPC or
trader. Holding longer is a **hold**: it eats one serving 1.5 s after
the press and never interacts with the pointed node or entity; engine place
repeats during the hold do nothing, and placeable foods show no client
placement preview. Pointing at nothing, a hold eats as well. A click at a
dropped item picks it up, as a punch does (0.84.1; a full inventory leaves
it lying).

On a touch screen (Round 84 default 16) food sets the engine's per-item
gesture (`touch_interaction`): pointed at nothing a long tap holds place
(the RMB hold above), at a node and at an object a short tap is the click
and a long tap holds dig (user ruling 2026-11-21, whatever the player's
punch gesture setting). With food in hand no skill is selected, so a punch
does no damage. What a tap does with food in hand, under the engine's
default touch settings (tap interaction, a long tap after 0.4 s), out of
combat and on foot unless the row says otherwise; read from the engine and
game source, not tried on a touch device:

| Pointed at | Short tap | Long tap |
|---|---|---|
| The sky, or anything out of reach | nothing | eats one portion, 1.5 s after the long tap begins (about 1.9 s after the touch) |
| A door, a chest or anything else you can use (a furnace, a sign, a workbench, a berry bush) | uses it, as an empty hand would (a locked door or chest of somebody else stays shut) | digs the block, as an empty hand would (a wooden door, an empty chest; never where protection forbids it) |
| Another node | places the food if it is a block (an apple, a meat block) or plants it if it plants (never where protection forbids it); otherwise nothing | digs the block, as an empty hand would (never where protection forbids it) |
| An NPC or a trader | talks | nothing |
| A dropped item | picks it up (0.84.1) | picks it up |
| A hostile mob | nothing | nothing |
| Another player | nothing | nothing |
| Your own mount or boat, while riding | dismounts | nothing |

A quest object answers like an NPC: a short tap starts its use, a long tap
does nothing. So eating on a touch screen needs the sky; in a small room where every tap
meets a node within reach there is no touch eating (accepted, 2026-11-21).
The engine decides a long tap again by what it points at now: held on after
it has picked up a drop, it digs the node behind it or, with the sky
behind, eats. While riding, the mount's pointing box also covers the rider,
and in first person the rider's eye lies inside it, so every tap then
points at the mount (in third person, a tap on the rider or the mount
does). In combat the
hold is refused at the 0.35 s mark with "Cannot eat while in combat." (no
visual, no slowdown); a click in combat still interacts, and it places only
what blocks nobody, such as a torch or a plant ([placement in
combat](combat_stats.md#placement-in-combat-and-around-bodies)). While
eating, the wielded item hides, the food's image shows large at the bottom
centre behind the HUD and bobs, crumbs fly from the head every 0.2 s, the
eating sound loops at half gain and walk speed is ×0.35. The crosshair
progress ring (the old bow draw ring's frames, tinted green, never the gold
full frame) appears when the hold is confirmed at 0.35 s and fills with held time
/ 1.5 s; it disappears on every end of eating (release, portion eaten,
cancel, stun, item or slot change, death, leave) and never appears on a
combat refusal. Release before 1.5 s
eats nothing; one press eats at most one serving. An active RMB press (food
or Bladecraft's shot) suppresses LMB combat/digging. Seeds, buckets, hoes, fishing, mounts and
ordinary placed items retain their own context-appropriate actions.

### Failure messages

A skill that cannot act says why in the red flash line ("Fireball is not
ready.", "Not enough mana.", "No room to blink.", "Not enough room at
target.", "You need an arrow.", ...) — on a fresh press only: the key-down
decision, the single empty-space or tap cast of a press, or the RMB press of
Bladecraft's shot. Held repeats never report, nor does the decision of a press
carried across a hotbar switch. The same message shows at most
once per second per player; a different message shows at once (Round 28
ruling 13). A refused skill on a hostile falls back to the basic attack
(Hostile, above).

### Cancellation and native-client limits

Stun and death cancel pending actions. An item swap drops the old item's
pending actions (a tap, eating); an LMB held across it goes on
with the new item (hold modes above). Our own NPC/node interactions
cancel before opening. Native inventory, pause, chat and focus loss are observed
as ordinary release: they may resolve a pending short skill click (accepted; no client changes are required or promised).

A release and a new press that both fall between two control reports (under
roughly 90 ms at the default server step) are invisible in the control
state; the native item call a new press sends is the evidence instead (the
client sends an empty-air or object call on the press edge only). Food uses
it too: such a call during a food press settles that press and starts a new
one. (The bow draw's missed-release rule of Round 41 went with the draw in
Round 53.)

### The weapon-ready reticle

- Weapon readiness is **binary** and separate from every skill's charge. With a
  swing skill selected, a small gold ring overlays the ordinary crosshair only
  while the weapon clock is ready; it is absent while the weapon interval is
  running and when no swing skill is selected. It does not indicate that a
  target is valid.
- An aim miss leaves the ring visible. Starting one valid attack hides it
  immediately; it returns once the equipped weapon interval expires. A dodge,
  immunity or other post-aim rejection therefore still hides it for the normal
  interval.
- This is a HUD state transition, not an ItemStack wear bar. It sends only the
  not-ready and ready changes of the selected weapon clock; it never rewrites
  inventory on a progress tick and has no smooth intermediate frames.

### Crosshair feedback

The game ships its own `crosshair.png` and a byte-identical
`object_crosshair.png`, so the engine's native "pointing at an object" switch
is invisible (skill items keep a 4-node native range for hand digging and
would mark only targets within 4 m). All target feedback is a server HUD
overlay: the same crosshair image tinted, drawn over the engine crosshair
(user ruling 2026-09-28).

- **Hostile (red):** the selected skill targets hostiles and its own aim
  authority finds a valid hostile within the skill's effective range: the
  current server ray to `get_range` (swing skills 3 m, Taunt 8, Charge 12,
  the Mage's and Priest's direct casts 20, the bow skills 25, plus the
  `range_add` talents such as Far Cast, Long Reach and Long View and the
  race bonus where it applies) and the skill's target rule, the same predicate a press uses
  (a mob evading home is no target). The overlay reads that authority
  without its side effects: no Target Frame memory, no cast diagnostics.
- **Red or green only where a press would act:** no skill state while the
  player cannot act (mounted, stunned, in character creation); the ray still
  feeds the Target Frame.
- **Friendly (green):** the selected skill is a friendly heal/buff and a valid
  visible ally is pointed within its range (the ally rule of the friendly
  casts, without their side effects).
- **Interact (light blue):** the first thing within hand reach (4 m) is
  something a press would interact with: an entity with `on_rightclick` (NPC,
  trader, villager, mount), a dropped item, or a node with `on_rightclick`.
  This applies with any wielded item, and uses contextual input's own
  classification.
- A skill state takes precedence over interact. Self-target skills (Blink,
  Ice Nova, Sprint, ...) have no skill state, the ground areas cast as
  offensive self skills (Meteor, Fire Rain, Winter Field, Censure) neither.
  Otherwise the plain crosshair shows.
- The state is refreshed every 0.15 s from the shared 0.05 s input pass,
  whose input handling and weapon-ready ring stay on every pass (one
  hand-reach ray per player, plus one skill ray while a targeted skill is
  selected; the skill ray is skipped when the hand ray's first hit is a
  walkable node, because a combat ray along the same line would end there
  without a target, and for up to 0.25 s while the same skill looks from the
  same eye position along the same direction and its last ray hit no object)
  and sends a HUD packet only when it changes. Its server-driven latency is
  accepted.
- Layering, bottom to top: engine crosshair, state overlay (z 1), weapon-ready
  ring (z 2), progress ring (z 3). The progress ring is eating's (its other
  owner, the bow draw, is gone since Round 53): whichever owner shows it first
  owns it until it hides it.
- The engine draws the crosshair at integer scale `floor(hud_scaling x
  display density)`; a Lua image element uses the unrounded factor. The
  overlay and draw ring therefore scale by `floor(f) / f` of the client's
  reported `real_hud_scaling` when it is fractional, so they land on the
  crosshair's own pixels. All sprites have odd sizes, centred like the
  crosshair; on an odd window width the two can still differ by one pixel.

### Rules for hostile casts and projectiles

- Charge, Taunt, Smite, Rebuke, Word of Ruin and Final Word require a
  currently pointed valid hostile within their own range and
  server-validated line of sight. They never fall back to
  enemy target memory. No valid target means no effect, resource payment or
  cooldown.
- The Mage's projectiles (Fiery Spark, Cold Spark, Fireball, Flame Lance)
  and Scout arrows lock a current in-range visible hostile at actual
  release, then home for a bounded launch-time flight duration. No target means
  no shot/resource payment. After launch, terrain/characters do not intercept
  and range is not rechecked. Damage resolves once at impact through existing
  defenses; invalid lifecycle/target cancels. See `combat_stats.md` for the
  shared Round 17 contract, also used by non-player projectiles.
- The Mage's projectiles fly 20 m/s (Flame Lance 35 m/s) from a 20 m
  initial range; their damage is a coefficient of D, the spell base (half
  the level baseline weapon, half the equipped staff or wand at its own
  item level; combat_stats §2, Round 46) + spell power (§4).
- Friendly heals and shields resolve through currently pointed valid in-range
  visible ally → self, with no ally-memory fallback (user ruling 2026-09-24). A hostile, NPC, guard, item or dead player
  is not an eligible ally target. Input routing may consume a drop click for
  pickup before a spell is invoked; that does not alter spell target resolution.

### The cooldown overlay

Round 40 (the user's rulings and picks, round plan §2.1, §2.9, §2.13); it
replaces the item wear bar, which no longer shows cooldowns or charges.

- A skill with a running **cooldown** (cast skills) or **charge** (swing
  skills: Hamstring, Opening) that sits in a **hotbar** slot is covered with
  **50 % black over the whole icon square**; the cover clears **clockwise
  from twelve o'clock** like a clock hand. It is drawn from 72 pre-rendered
  frames, one per 5°; a frame shows the elapsed share, so the frame count
  never depends on the duration (2 s and 300 s use the same frames).
- The **remaining time** sits in the middle of the icon as **image digits**
  that scale with the icon (white, black outline), without decimals or unit:
  above 60 s the minutes rounded up (`5m` from 5:00 down to 4:01, `2m` at
  1:01), from 60 s down the seconds rounded up (`60`, `59` … `1`).
- **No ready signal:** cover and number vanish when the skill is ready; a
  fully charged swing skill shows nothing, which is the default state.
- **The action clock** (Round 74, the user's ruling): a **cast** skill in a
  hotbar slot with no running cooldown of its own, whose cast the action
  clock or its own cast interval holds back (a swing holds every cast back
  until the next swing is due, a cast its occupied time; Scheduling,
  above), is covered **like a cooldown** (50 % black; the user's ruling
  after the screenshots: a block is a block, and a lighter cover was barely
  visible on the dark icons) but **without a number**; the cover clears clockwise like
  the cooldown's, in **4 steps** (every 18th frame), restarting with every
  swing. A running cooldown takes precedence in its slot. Swing skills and
  items that are not skills show nothing of it.
- **The waiting cast** (a fresh press the clock refused, kept until it can
  fire; Scheduling, above) has a **gold frame** (3 px on a 48 px slot)
  along the edge of its slot, over any cover, while it waits; it is gone
  when the cast fires or the wait ends.
- **Hotbar only:** a skill in a bag or in the main inventory past the hotbar
  shows nothing. The overlay follows a skill moved between slots or into
  and out of the hotbar, the hotbar's item count and the engine's two-row
  split in a narrow window.
- **Cost:** per shown slot two HUD image elements (the cover and the whole
  number as one image). One pass every 0.1 s visits only players with a
  running cooldown or charge, at most 100 per pass (up to 100 such players
  keep the 0.1 s cadence; beyond that they take turns, round robin), and
  writes only a visible change: a new frame, a new number, an element added
  or removed (a 300 s cooldown: 134 changes; a pass with nothing new sends
  nothing). A swing or a cast that blocks the action clock brings the
  player into the pass until 2 s after the block; meanwhile an emptied slot
  keeps its elements blank, so a held fight's next swing changes a texture
  instead of adding elements (the clock cover costs one write per covered
  slot and step: with a sword and four free casts about 17 writes per
  second more than the cooldowns alone). The hotbar is read again after an
  inventory action, a new timer and every 0.5 s. The overlay never writes
  the inventory (the wear bar re-sent the whole `main` list on every
  visible step).
- **Layout:** the elements sit on the engine's own slot rectangles,
  computed from the window size and the `real_hud_scaling` and
  `real_gui_scaling` the client reports (about 0.2 s after a resize, polled
  every 0.5 s). The server cannot tell the display density from
  `gui_scaling`: it assumes `gui_scaling` 1 (which matters only where 48 ×
  density is not a whole number) and `hud_hotbar_max_width` at its default
  1.0. A client that reports no window information gets fixed HUD units for
  one row at density 1.
- Code: `grug_abilities/cooldown_hud.lua` (the elements and the pass),
  `cooldown_math.lua` (number, frame and slot arithmetic, the digit size
  `DIGIT_SHARE`); textures from `tools/r40_cd/gen_cooldown_textures.py`
  (`--check`).

### Strike

Strike is the **universal** ability — no class owns it, every character has
it, including one that has not picked a class yet.

| Ability | Cost | Charge | Effect |
|---------|------|--------|--------|
| Strike | free | none — it is the plain attack | Native melee (3 m) with the item in the melee slot (the Scout's Melee offhand, otherwise the Weapon slot): weapon damage + melee attribute/10 (Scout Dex, otherwise Str; fractions count), crit ×2, threat ×1. Grants the Warrior 8 rage × the weapon's base swing interval / 1 s per landed swing (§1, §3); the tooltip shows the equipped weapon's value and the swing's damage. Hold or click LMB. |

- **Granted to every class and to a classless character** — a fresh
  character is never standing in the world with no way to fight back. Each
  class's **basic attack** is free and comes first on a new character's
  hotbar (Round 53 K7): the Warrior's is Strike itself (Retort replaces it
  in place with Bulwark's first node), the Mage's Fiery Spark and the
  Priest's Smite replace Strike in place (registered as transforms of it
  without a talent), and the Scout's Loose stands beside it (Strike comes
  after the Scout's starters and is the held fallback with no arrow
  left).
- **Free**, because it is what *generates* the Warrior's resource.
- **Tooltip resource gate** (decided 2026-09-18): the sentence
  `Generates <8 + Stoke bonus> rage when it lands.` is rendered only for a
  character whose class resource is rage. Mana-resource classes and class-less
  characters see the swing text alone.
- It is the **"no effect" slot**: the baseline every other swing skill is
  measured against, and the slot to sit on while the others charge.
- **An empty melee slot makes it weak, never uncastable**: it swings for
  the bare-hand baseline. The same holds for every weapon-scaled class
  ability.
- It is **melee**, so the elf's +3 m ability-range passive (`world.md` §7)
  does **not** apply to it — that perk is a **ranged/spell** bonus, or an
  elf would carry a 6 m sword. The melee class abilities (Mighty Blow,
  Hamstring) keep their 3 m for the same reason.
- **Hostile players are valid targets**, through the same friendly-fire
  check, dodge pre-roll and threat report as every other ability.

## 2d. Ability entitlement and the Skills catalogue

A character permanently sees every currently unlocked active ability in the
Talents & Skills catalogue. Initial class creation grants the universal and
base-class starter kit once, onto the shown hotbar layout (Round 50 D1). A
later talent unlock places nothing: its ability waits in the catalogue until
the player drags it onto a hotbar layout (Round 50 D1). Talent changes, joins
and equipment changes never recreate a deleted representation. Losing a
talent removes its representation.

At initial character creation, the base abilities occupy the first hotbar
slots in kit order: the class's basic attack on key 1 (Strike, or the class
basic attack that replaces it), then the remaining class abilities; a class
whose own basic attack replaces nothing (`basic_attack = true`) gets it on
key 1 and Strike after its other starters (Round 53 K7); the
starter supplies lie on hotbar slots 7 (apples) and 8 (torches), Round 49
ruling 10. Existing carried items are preserved. This startup arrangement
does not reorder the player's inventory on joins or talent changes. A later
class change puts each missing base ability on its kit slot when that is
free, else where a talent unlock would put it.

Ability items live on the hotbar only (`main[1..8]`, Round 44,
`inventory_equipment.md` §6). `main[9..]`, the bags, the potion belt,
`craft`, equipment, the quiver, bag slots, nodes, detached inventories and
other characters refuse them. Dropping one deletes the representation without
changing entitlement or combat state; dragging it back onto its catalogue
icon does the same. Recovery is available only when no copy exists in
`main`, `craft` or any owned bag, lands on a hotbar slot, and snapshots
current skin, description, range and cooldown/charge display. Server ledgers
remain authoritative.

## 2c. What an ability item looks like

Revised 2026-09-23, Round 18:

- Every active class/talent ability has a recognizable action icon in inventory,
  hotbar and Skills catalogue. It does not composite the equipped weapon into
  that icon. The skill name still appears briefly on selection.
- First-person wield and third-person held presentation still use the equipped
  weapon (or the ability's declared equipment source); utilities follow the same
  rule. Swapping equipment refreshes presentation without changing the action icon.
- Preserve the cooldown overlay, material-tier weapon appearance
  and honest empty-slot presentation. Icons grant no entitlement or combat power.
- The selected skill shows an animated element overlay on the first-person
  weapon (Round 52, class plan C7): one family per talent tree
  (`grug_abilities.WEAPON_FX`, Strike none), one strip per weapon type the
  class wields (Round 53 deleted the bow's draw-stage strips with the draw),
  one animation per family on the item
  definition, the strip's name in the stack meta. An empty slot, Strike and a
  strip not yet picked show none (a transparent override); a strip ships only
  once the user picked it. Third person and other players never show it (the
  engine would not animate it there, [module
  guide](../technical/module-guide.md#combat-and-classes)). The strips use
  opaque pixels only, because the held weapon draws no half-transparent
  pixel.
- Existing accepted weapon and armor media are unchanged. The round delivers a
  reviewed active-skill contact sheet and provenance for imported/generated icons.

## 3. Warrior (Rage)

Tank/melee. The Warrior's abilities count as tank abilities: **×3 threat**
on Charge's hit and on the procs of Mighty Blow, Broadstroke (its other
targets too) and Hamstring; Taunt and Bellow set the threat directly.

Round 53 (round K, `docs/planning/round53-plan.md` §4 WARRIOR) rebuilt the
kit on the graph talents: two starters, Strike and Charge, and nine skills
unlocked by the Bulwark and Ruin trees (`grug_classes/talent_graph_warrior.lua`,
[skill_trees.md](skill_trees.md) §2.1–§2.2). S is a Strike hit (the melee
weapon's damage plus the melee bonus, before the one scaling pass), P the
class-neutral base pool, F the support factor, K the level's armor
constant. Mighty Blow is the rage dump (no cooldown, the rage cost is the
limiter); Hamstring is the control tool. Every self cast occupies both
clocks for 0.35 s (no cast and no swing inside it; the swing timer is kept,
not reset), Charge for 0.75 s; a swing holds the next cast back for one
weapon interval (§2b "Scheduling").

| Ability | Unlock | Cost | Cooldown | Effect |
|---------|--------|------|----------|--------|
| Strike | universal | free | the weapon interval | The plain swing (§2b "Strike"); 8 rage × the weapon's base interval / 1 s when it lands. |
| Charge | starter | — (generates 15 rage) | cast, 10 s | Dash to the currently pointed enemy up to 12 m away (the base range; the elf's +3 m applies, the tooltip's range line shows it); on arrival within reach 12 % of a base hit (`combat_stats.md` §2), the 15 rage and, on an accepted hit, a 0.75 s stun. A dash that ends out of reach is a miss: the cooldown is spent, nothing else. Bosses refuse the stun and Halt's slow; a king's or a General's guards take both (`combat_stats.md` "Control and threat expiry"). No enemy-memory fallback. Destination, dash and arrival below. Halt (B11) adds a 20/25/30 % slow for the stun and 2 s more, Reach the Fight (U14) 5 rage, Onset (U6) takes up to 1.5 s off the cooldown. |
| Retort | Bulwark B1, transforms Strike | free | the weapon interval | A full Strike swing. A hostile punch that took the Warrior's health (not dodged, not fully absorbed, not lethal) opens the window `retort` for 4 s, at most every 6 s (internal cooldown), with a grey flash and a status icon; the next landed Retort spends it for +0.25 S (Measured Answer to +0.40) and heals a flat 0.7/1.3/2.0 % P × F with Recover, never a crit. Its readiness lives only in the window, never in a charge or a cost, so a held LMB always swings. |
| Hold Ground | Bulwark B4 | 25 rage | 24 s | A shield of 12 % P × F for 5 s (Layered Guard +3/6/9 points); no immunity. |
| Taunt | Bulwark B7 | free | cast, 8 s | Currently pointed mob (8 m) is forced onto the Warrior for 3 s; no enemy-memory fallback; threat set to top×1.1 (combat_stats §4). |
| Bellow | Bulwark B9, transforms Taunt | free | 8 s (Taunt's) | Every mob within 6 m and ±3 m around the Warrior (the area query from the feet, no line of sight, `valid_target`) is taunted as by Taunt; refused with no mob in range. |
| Unbroken *(ultimate)* | Bulwark B12 | 25 rage | 60 s | For 8 s (Enduring Stand up to +1.5 s) +0.5 K armor rating (the status `unbroken`) and a shield of 15 % P × F that ends with it; no immunity. |
| Mighty Blow | Ruin U1 | 25 rage | **swing**, no charge | On a completed landed swing with enough rage, 1.45 S instead of the plain hit (Heavy Hand +0.05–0.20 S; Finisher +0.08–0.24 S against a target below 30 % health before the swing; Relentless −1 to −3 rage). Its delta is folded into that native punch before its one crit/mitigation/dodge path — never a second punch. Without the rage it is a plain swing. |
| Broadstroke | Ruin U7, transforms Mighty Blow | 25 rage | **swing**, no charge | Mighty Blow's hit, and at most 2 other hostiles in a 100°, 3 m arc in front (nearest first, ±3 m, no line of sight, `valid_target`) take 0.35 S each (Follow Through to 0.50 S); they may crit and give no rage. |
| Hamstring | Ruin U4 | 10 rage | **swing**, 8 s charge | A full Strike hit; a landed charged proc also slows by 35 % for 3 s (Clean Cut up to +1.5 s). |
| Ruination *(ultimate)* | Ruin U12 | 20 rage | 60 s | Opens the window `ruination` for 8 s (Long Fury up to +1.5 s): every swing deals ×1.15 (procs and Broadstroke's other targets included) and each landed swing gives 2 more rage × the weapon's base interval / 1 s. |

**Charge destination** (Round 28 ruling 12). The preferred spot is 1.3 m in
front of the target on the line toward the caster, at the target's feet
height; it is always tried, even when the caster stands closer. Room is
checked with Blink's rules: the player's real collision box against the
nodes' collision boxes, one node of step-up allowed, and a clear ray from the
caster's eye to the destination eye. A spot without room is searched back
toward the caster in 0.5 m steps; the back-search never passes the caster and
stays at most 3 m (melee reach) horizontally from the target's centre. With
no room the cast fails with "Not enough room at target." and costs neither
rage nor cooldown. While LMB stays held on the target, a failed Charge is
retried at most every 0.25 s; Strike swings in between.

**Charge is a dash** (Round 40, rulings 3, 10, 11 and 16 of the
[round plan](../planning/round40-plan.md)). The warrior rides an invisible
carrier from the cast position to the destination at a constant **24 m/s**
and cannot steer; the path is planned once at the cast from the ground along
the line (`grug_abilities/charge_path.lua`): level ground is a straight run,
every step, slope, low obstacle (at most 1.6 m) or drop (at most 4 m) is a
ballistic hop, so uphill the dash reads as leaps. Stairs are flown as a few
longer hops; where no hop clears a whole flight, it lands after an earlier
step and goes on. A step down that no hop can land behind (the destination
right behind its edge) is run to and dropped off, as on foot (0.45.1).

- **Holes:** where the ground drops away (no ground, a liquid, or ground
  lower than the rim) and comes back within **4 nodes** (rim to far rim) at
  most **one node above the rim**, the hole is crossed in **one hop**,
  whatever its depth; shallow dips are jumped too. Liquids count as air: a
  hop crosses them, but the dash never lands or stands in a liquid. A hole
  that does not come back that way stops the dash **at its rim**; ground
  within reach below is followed down (a ledge, a wide dip), and a dash that
  then cannot climb out again stops at the rim of that drop.
- **Arrival:** when the dash ends, the hit lands if the warrior's feet are
  within **3 m** (`CHARGE_REACH`, the Strike range) of the target's
  collision box and the target is still a valid hostile (re-fetched; the PvP
  flags asked again): damage, the stun, the 15 rage and the dust ring at the
  target. Otherwise it is a **miss** — a wall, a rim, a target that moved —
  and only the cooldown is spent. A cast that cannot start (no target, no
  room) still costs nothing.
- **Cancelled:** a stun or root on the warrior, death, logout and every
  travel (`grug_home/travel.lua`, before its teleport) end the dash at once
  as a miss, the warrior let go where the planned path is at that moment (a
  logout mid-hop: on the hop's takeoff, never saved in the air; any cancel
  inside a straight drop: on its top). A warrior
  rooted at the cast does not move.
- **During the dash** hits reach the warrior (no immunity); knockback and
  pulls do not change where the dash ends. He keeps the charge pose; in third person and for
  others the model runs 0.5 m ahead of the camera on dashes of 3 m or more;
  first person gets a short FOV kick (×1.1). Dust rises along the level
  stretches.
- **The stop:** the warrior is held on the stop for about 0.34 s (three of
  the client's smoothing time constants at the default 0.09 s server step)
  and then put exactly on it, so the client's trailing drawn position
  cannot leave him short (on a stair, the stair below).

### The rage ledger (ruling 25, 2026-09-16)

The user's finding of 2026-09-16 was that **rage fills too fast** — "in combat
the resource is effectively unlimited". Ruling 25 answers it with **option
(b): lower the income and add decay**. These are the current numbers.

| Source | Rage | Note |
|--------|------|------|
| a landed full swing | **+8 × base swing interval / 1 s** | was +12. Round 46 ruling 9: dagger 5.6, sword and wand 8, battle axe and staff 11.2, bare hand 7.2 per hit — 8 per second with every weapon. The interval is the weapon's base one: the attack-speed enchant swings faster and so earns more per second. Fractions are kept; the bar shows whole points. Only an authoritative swing (Strike or a swing skill) lands; native tool and fist packets deal nothing and pay nothing. |
| a hit taken | **+3** | was +4. The orc race passive adds +1 (`world.md` §7). |
| Charge | +15 | unchanged; it is an engage tool, not income. Reach the Fight adds 5. |
| Ruination's window | +2 × base swing interval / 1 s per landed swing | Round 53, scaled like the swing grant (Round 46 ruling 9). |
| out of combat | **−5 per second** | was −2 per second, on the shared `grug_core.in_combat` state (combat_stats §5). |
| cap | 100 | unchanged. |

Trinket specials add to this ledger: the Battlebeat Band's rage per accepted
weapon hit and the Reclaimer's Mark's rage on an XP-eligible kill
(`items_crafting.md` §6.2,
[trinket exception](items_crafting.md#trinket-exception-one-prefix-one-suffix-one-special)).

What that buys, from an empty bar: **13 landed sword swings to full** (12.5 s
of swinging with any weapon) instead of 9, **a Mighty Blow about every 3 s**
(every 4th sword swing, 5th dagger swing, 3rd battle-axe swing) instead of
every 3rd sword swing, and a full bar bleeds out in
**20 seconds** of peace instead of 50. A swing skill with no charge timer is
still limited by its resource alone — which is what Mighty Blow was built to
be — but the limit is now something the player feels.

Ruin's **Stoke** leans on this ledger: +1/2/3 rage per landed swing on the
1 s reference, scaled by the weapon's interval like the base. **Relentless**
lowers Mighty Blow's and Broadstroke's 25 by up to 3.

## 4. Mage (Mana)

Ranged damage; fragile, keeps enemies away. Fire hits hard (Ember), frost
slows and roots (Rime): kiting with slows is the Mage's advantage.

Round 53 (round K, `docs/planning/round53-plan.md` §4 MAGE) rebuilt the kit
on the graph talents: two starters, Fiery Spark in Strike's place and Ice
Wave, and nine skills unlocked by the Ember and Rime trees
(`grug_classes/talent_graph_mage.lua`, [skill_trees.md](skill_trees.md)
§2.3–§2.4). The numbers are the balance calculator's frozen builds plus its
one stored change (`tuning/mage_rime`: the Rime Mantle shield, the Nova
root, the Wave slow). **D** is the untalented Fiery Spark hit, the spell
base + spell power (`combat_stats.md` §2) before the one level scalar; P is
the class-neutral base pool, K the level's armor constant. Every cast is
instant; "occupied" is how long it holds the next cast back, and every cast
pushes the next swing by one weapon interval (§2b "Scheduling"). Area hits and Fireball's splash never crit; the projectiles'
direct hits may.

| Ability | Unlock | Cost | Cooldown | Occupied | Effect |
|---------|--------|------|----------|---------:|--------|
| Fiery Spark | starter, in Strike's place | free | 1 s cast interval | 1 s | The class basic attack: a homing fire bolt at the crosshair target within 20 m, 1.0 D. Shares Strike's key; the held fallback fires it. At most eight per caster in flight. |
| Ice Wave | starter | 8 % base mana | 12 s | 1 s | A frontal cone (70°, 5 m, `area.cone`): 0.25 D and a 50 % slow for 3 s on every accepted hit. |
| Fireball | Ember F4 | 6 % | 5 s | 1 s | A homing projectile within 20 m: 1.60 D, and 0.15 D to other hostiles within 2 m and ±2 m of the impact (no line of sight), never the primary (Afterglow and Wide Ember add). |
| Flame Lance | Ember F5 | 10 % | 8 s | 1.5 s | A fast homing bolt (35 m/s) within 20 m with a white-hot trail: 2.20 D. Its own launch cue. |
| Meteor | Ember F8 | 14 % | 18 s | 1 s | A ground area under the crosshair within 20 m ([ability_targeting.md](ability_targeting.md) §4): after 1.5 s with a warning and a fall, 1.40 D to every hostile within 3 m (Broad Impact up to +0.75 m); the impact cue once at the anchor. |
| Fire Rain *(ultimate)* | Ember F12 | 22 % | 60 s | 1.5 s | The same ground area: after 1.5 s one shower of 2.50 D within 5 m (Spreading Rain up to +0.75 m). |
| Cold Spark | Rime R1, transforms Fiery Spark | free | 1 s cast interval (Fiery Spark's) | 1 s | A homing frost bolt within 20 m: 1.0 D (Keen Cold +0.03–0.09 D, fire bonuses do not apply) and a 12 % slow for 1.5 s, refreshed, never stacked. Spends Cold Shock's window for its value. Its own launch cue. |
| Blink | Rime R4 | 8 % | 20 s | — | Teleport up to 10 m in the look direction, never through walls. Escape valve. Targeting below. Its own cast cue since Round 53. |
| Rime Mantle | Rime R7 | 10 % | 24 s | 0.3 s | For 6 s (Lasting Armor up to +1.5 s) armor +0.20 K (Thick Ice up to +0.12 K; the status `rime_mantle`) and a shield of 12 % P that lasts as long, without the support factor. |
| Ice Nova | Rime R9, transforms Ice Wave | 10 % | 18 s (Ice Wave's key) | 1 s | 0.65 D to every hostile within 5 m around the Mage (Far Frost up to +0.75 m), then a 2.5 s root on each accepted hit; with Cold Shock ranked the first accepted hit opens the window `cold_shock` (4 s, one charge, no internal cooldown) for the next Cold Spark. Players use the hard-root movement flag; rooted targets may still attack. Small crystal particles persist only while the Nova root is active. |
| Winter Field *(ultimate)* | Rime R13 | 18 % | 60 s | 1.5 s | A ground area within 15 m: after 1 s with a warning, 1.0 D and a 40 % slow for 5 s within 4 m. No stun. |

Returning Cold (R11) takes up to 3 s off the shared Ice Wave and Ice Nova
cooldown, Quick Step (R6) up to 3 s off Blink's; Measured Fuel, Controlled
Burn and Clear Thought lower the costs, Far Cast lengthens both Sparks'
range.

**Blink targeting** (playtest ruling, 2026-09-28). The look ray runs from the
eye for the full distance; walkable nodes stop it, non-walkable nodes (plants,
torches, liquids) do not.

- **Top face aimed at** (ground, a roof, a pillar top): the player stands on it
  at the aimed point.
- **Side face aimed at** (a wall): eye level in front of the face, standing on
  the ground there if the feet would be inside it, otherwise in the air as
  aimed. If the aimed node's top is at most one node above that spot and has
  room, the player steps up onto it instead; a two-node wall is not climbed.
- **Ceiling aimed at**: head just below it (the player then falls).
- **Nothing hit**: the eye moves the full distance, also straight up or over a
  hole; falling afterwards is intended, there is no fall protection. When the
  ray ends less than eye height above the ground, the feet would be inside
  it: the player is lifted to stand on the ground there (at most eye height).
- Room is checked with the player's real collision box against the nodes'
  collision boxes. A box that clips a block beside the chosen spot is first
  moved to the centre of its node column rather than lifted onto the block.
  A spot without room is searched back horizontally toward the caster in
  0.5 m steps, allowing up to one node of step-up (eye height when nothing
  was hit). Every destination must be in line of sight: a clear ray from the
  caster's eye to the destination eye.
- A move shorter than 1.5 m fails with "No room to blink." and costs neither
  mana nor cooldown. On flat ground this means aiming steeper than about 45°
  down fails.

## 5. Priest (Mana)

Healer/support with a solo damage tool. Round 53 (round K,
`docs/planning/round53-plan.md` §4 PRIEST) rebuilt the kit on the graph
talents: two starters, Smite and Heal, and eight skills unlocked by the Mercy
and Reckoning trees (`grug_classes/talent_graph_priest.lua`). The numbers are
the balance calculator's frozen builds; P is the class-neutral base pool,
Q the support factor (gear Intelligence, `combat_stats.md` §2), one unit the
spell base plus spell power before the damage fit. Every cast is instant and
occupies the next cast for 1 s (Heal, Hearten, Haven and Final Word 1.5 s);
support, its ticks and Word of Ruin's heal never crit. The instant heals, Heal
and Hearten, are refused at full health (Round 80 ruling 10, below); Mend and
Haven cast at full health, since a heal over time ahead of damage is a
tactic, and so do Shield and Word of Ruin.

Skill names (Round 31 user ruling): skills that carried another game's exact
names were renamed — the Priest's Heal, Shield and Mend and the Mage's Ice
Nova (§4). Generic words such as Smite, Blink or Sprint stay. The Shield
spell is an absorb on a player; its tooltip says so, which keeps it apart from
the offhand shield items.

| Ability | Unlock | Cost | Cooldown | Effect |
|---------|--------|------|----------|--------|
| Smite | starter, in Strike's place | free | 1 s cast interval | The class basic attack: current-crosshair 20 m hit for 1 unit, no enemy-memory fallback. Shares Strike's key; the held fallback fires it. |
| Heal | starter | 10% base mana | 5 s | Heals 25% P × Q. Resolves currently pointed valid ally (15 m) → self. Refused while that target has full health ("Target is at full health.": no mana, no cooldown; Round 80 ruling 10). Threat: 0.5× effective healing (WP6). |
| Shield | Mercy | 9% | 12 s | Pointed ally → self; absorbs 24% P × Q for 10 s or until consumed; any recast replaces it. |
| Mend | Mercy | 8% | 12 s | Pointed ally → self; a `mend` status whose four ticks come 3, 6, 9 and 12 s after the cast, each 7% P × Q fixed at the cast; a recast renews it, death and leaving end it. |
| Hearten | Mercy | 14% | 20 s | You and up to 3 friendly players within 6 m and ±3 m (no line of sight), lowest health share first: 15% P × Q each. Refused when every one of them has full health ("Everyone is at full health.": no mana, no cooldown; Round 80 ruling 10). |
| Haven *(ultimate)* | Mercy | 22% | 60 s | You and up to 4 friendly players within 8 m and ±3 m (no line of sight) get a `haven` status: 7% P × Q every 2 s, 6 times; it stacks with Mend and keeps ticking outside the circle. |
| Rebuke | Reckoning | 6% | 6 s | 20 m hit for 1.8 units. |
| Word of Ruin | Reckoning | 10% | 16 s | 20 m hit for 1.6 units; heals you half the damage dealt, at most 6% P × Q (the pool cap only). |
| Censure | Reckoning | 12% | 18 s | The ground anchor under the crosshair within 16 m (`ability_targeting.md`, skill inventory §3a; "No ground found." refuses before cost); after a 0.75 s warning one hit of 1.2 units to the 4 nearest hostiles within 3 m (band ±3, no line of sight). |
| Final Word *(ultimate)* | Reckoning | 20% | 60 s | 20 m hit for 2.8 units. |

Talents: Steady Word and Sharpened Word add +5/10/15% of a base hit to
Smite and are max-combined; Clear Conscience opens a 5 s window after Heal,
Shield or Mend (8 s internal cooldown) that the next Smite spends for
+10/20/30% of a base hit; Gentle Hand, Warding Faith (5 ranks, +2 to +10
points) and Patient Care add pool points; Lasting Haven adds 1-3 ticks; Hard
Faith adds 3/6/9% to Rebuke, Word of Ruin and Final Word; Measured Care and
Measured Judgment cut their skills' costs. Every area and group filter is the
abilities' `valid_target`, so the PvP flag decides who an area may touch.

## 6. Explicitly deferred

- Cast times / cast-bar spells → Phase 3 polish. (Ability sounds landed in
  Round 34: one cue per ability theme, `grug_abilities.CAST_SOUNDS`.)
  (**Ability icons are no longer deferred**: Round 18 separates action icons from held weapon art; historically an ability
  item shows the equipped weapon plus its own color — §2c.)
- Warrior shield abilities: none exist and none is scheduled; WP14
  delivered the offhand shields without one (BACKLOG "Audit 2026-10 open
  questions", DP-10).
- Party-wide buffs and auras (e.g. a party-wide war cry) → later. Round
  53's group skills are one-shot effects, not auras: Hearten heals once,
  Haven places one heal-over-time status, Bellow taunts once. Party frames
  are implemented under the separate [party contract](parties.md).
- The Scout has no player poison mechanic and no player poison stat. Its Veil
  tree uses existing dodge, crit, slow and escape mechanics. Mob poison and
  Alchemy's Antivenom remain separate world mechanics. Stealth is deferred in
  [scout.md](scout.md) §8; the Veil ultimate is Close Dance.
- PvP tuning of roots/taunt (diminishing returns etc.) → balancing pass.

### Control execution

Stun prevents voluntary movement and all new or pending skills, native melee,
held swings and held casts. Pending input is discarded without catch-up bursts;
already launched projectiles continue. Gravity is unchanged. Stun and root have
independent lifetimes; root/slow immunity does not grant stun immunity. Death
and disconnect clear player control. Ice Nova's root lands only on an
accepted hit and respects the PvP gates and movement immunity. Death,
respawn and leave clear the cast intervals and the action clock.
