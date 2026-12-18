# WP40 flying-mob near-ground nudge

## Scope and engine seam

This package changes only Grudgelands mobs registered through
`grug_mobs.register_mob` whose live mobs_redo fields say `fly = true` and
`fly_in = "air"`. Water fliers such as the Kraken and every ground mob are
outside the mechanism. The same file also holds the liquid rules of Round
91.1 (lane BIRDS), which cover every air flier, the list form
(`fly_in = {"air"}`) included, but no boss or `_grug_no_leash` actor: no
spawn in or right over a liquid, no descent within one node of a liquid
surface below or ahead, a straight rise out of a liquid with removal when no
air is found or the flier stays under for 10 s, and a diving player target
given up after 2 s; the rules and their numbers are in the header of
`grug_mobs/flight.lua`. They ride on this probe's clock (below) and leave the
drift's numbers unchanged.

mobs_redo calls `do_custom` before `do_states` on each entity step. Its
`dogfight` attack branch already tracks the target vertically when the target
is outside reach. It compares the floored mob origin with the floored target
origin plus one node, then commands `+walk_velocity` or `-walk_velocity` while
the next node is valid flight medium. Collision boxes enter the later punch
line-of-sight calculation; they do not determine this vertical command. The
eagle/vulture box begins 0.01 nodes below its origin, so the existing origin
rule does drive it down to a grounded player rather than preserving a hidden
high-altitude offset. The nudge
therefore runs from the existing Grudgelands `do_custom` wrapper and yields
whenever mobs_redo owns purposeful steering: attack, runaway, following,
evade, or a Grudgelands root. It does not acquire or replace a target.

## Frozen tuning contract

- Probe period: 0.75 seconds, with the first probe staggered over 16 phases by
  the entity's initial integer position.
- Probe depth: at most 12 integer node positions directly below the entity's
  collision-box bottom. A walkable registered node or liquid surface is the
  lower boundary. An unknown, unloaded, or `ignore` node ends the probe with
  an unknown result. Twelve known open nodes are a valid lower bound of at
  least 12 nodes clearance and request the same gentle descent as known high
  ground; this lets a bird cross a ravine without hovering there forever.
- Comfortable clearance: 2 to 4 nodes between the ground-node top and the
  live collision-box bottom. This puts ordinary birds within practical melee
  reach without pinning them to one altitude.
- Above 4 nodes: additive vertical bias tends toward -0.65 nodes/second.
- Below 2 nodes: additive vertical bias tends toward +0.55 nodes/second.
- Inside the band or without a valid probe, the additive bias tends toward
  zero. When another steering owner becomes active, a still-recognizable bias
  is removed immediately; an externally replaced Y velocity is preserved.
  Purposeful steering also invalidates the ground cache, because it may carry
  the mob to another column. Free flight measures again from the current
  position before applying any new ground-relative bias: a new staggered
  probe, or, for a flier the liquid rules cover, the next probe of the clock
  that kept running for its liquid probe during the steering.
- Bias acceleration is limited to 0.8 nodes/second squared. Position is never
  teleported. The controller subtracts its previous additive bias from the
  current velocity before adding the next bias, preserving native horizontal
  and vertical steering. If mobs_redo replaces vertical velocity between
  ticks, that value becomes the new baseline and the obsolete bias is
  discarded. Crossing a ravine retains only the bounded, acceleration-limited
  downward tendency; it never commands a velocity based on the distant floor.

All controller state lives under mobs_redo's transient `self.temp` table. A
reload starts with no cached ground and zero owned bias; there is no persisted
format and no migration path.

## Verification boundary

No fixture of WP40's own exists (the `tools/wp40/quality/flight_fixture.lua`
this document once named was never added). `tools/r911_birds/portable_test.lua`
loads the production controller with stand-in objects and a node world and
covers the liquid rules, the flier in free flight, in an attack and on the run
over land and water, and the probe's node reads per bird and second;
`tools/r45_pt7` covers the fly clip in the same file.
