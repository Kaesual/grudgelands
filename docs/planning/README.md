# Planning

Round plans, concepts and design sessions. Most files here are history: the
shipped rules live in [design](../design/README.md) and
[technical](../technical/README.md), open work in [BACKLOG](../../BACKLOG.md),
goals in [ROADMAP](../../ROADMAP.md), the current round in
[STATUS](../STATUS.md). Files stay at their paths: plans are cited about 680
times (round completions, `#carry-overs` anchors, code comments, tools).

## Active (not yet built, or the live plan)

- [round80-plan.md](round80-plan.md): Round 80, accounts phase 2.
- [round91-plan.md](round91-plan.md): Round 91, the Nether's second round (the cast, the places of interest, the altar and Yokehorn).
- [round91-places-design.md](round91-places-design.md) and [round91-yokehorn-design.md](round91-yokehorn-design.md): Round 91's two designs (the places of interest; Yokehorn's encounter) as written before the user's rulings; the plan's Completion says where the built round differs.
- [nether-concept.md](nether-concept.md): the first version of the Nether (the user's rulings of 2026-11-29, proposals and open points); the source for Rounds 90–92.
- [accounts-concept.md](accounts-concept.md): the long-term accounts model and the order of the later phases.
- [work-package-scopes.md](work-package-scopes.md): scope detail of the work packages BACKLOG still lists.

## Cited as the rule today

- [round36/story-bible.md](round36/story-bible.md): the story bible (names, rules of the world, the Undertithe), cited by `story.md` and `quests.md`.
- [ui-crafting-rework-plan.md](ui-crafting-rework-plan.md) §2.16–2.36: the crafting and professions rulings, cited by `professions.md` and `inventory_equipment.md`.
- [class-redesign/node-list.md](class-redesign/node-list.md): the talent node list, cited by `skill_trees.md` (hashed by `tools/r52_art`); [delivery-plan.md](class-redesign/delivery-plan.md) names the next class steps.
- [round71-l20-description.md](round71-l20-description.md): The Stilled Seam, the level 20 Expedition, as approved; cited by `expeditions.md` and `quests.md`.
- [round71-expeditions-concept.md](round71-expeditions-concept.md) and [round73-expedition-redesign-concept.md](round73-expedition-redesign-concept.md): the user's Expedition rulings and their reasons, cited by `expeditions.md`.
- [economy-vendor-plan.md](economy-vendor-plan.md) §2.3: the vendor shelves, cited by `settlements.md`.
- [round28-design-frame.md](round28-design-frame.md): the quest design frame (§4.7 text placeholders, §2.2 bands), cited by `quests.md` and `progression.md`.
- [wp-audit-2026-09-29.md](wp-audit-2026-09-29.md) "User decisions (2026-09-29)": rulings cited by ROADMAP and design.
- [round57-plan.md §9](round57-plan.md#9-later): unique items, a ROADMAP goal; [class-redesign-handoff.md](class-redesign-handoff.md) §7.2–7.3: open belt and tool ideas in BACKLOG.

## Data that tools read (never move)

`round28/` (items, design catalog, zones, mob names; renders are written
there), `round31/pvp-names.json`, `round36/`, `class-redesign/`,
`round71-outline/`, `round71-l20-*`, `round72-expeditions/`,
`round72-last-mint.md`, `round72-second-shift.md`, `map-icon-*.html`.

## History

- Round plans `round20-*` to `round79-plan.md` (no Round 77), the fix rounds
  `fix-0.49.1-plan.md`, `fix-0.50.2-plan.md`, `round53-fix-plan.md` and the
  sub-plans named `roundNN-<topic>`: most end with a completion and
  `#carry-overs`; the open carry-overs are indexed in BACKLOG.
- Design sessions, partial plans and surveys, all built or folded in: `armor-redesign-plan.md`
  (R54), `economy-vendor-plan.md` and `travel-boats-waypoints-plan.md` (R29),
  `pvp-plan.md` (R31), `tree-rework-handoff.md` (R47), `mail-plan.md`,
  `plant-art-plan.md`, `plant-growth-plan.md`, `sell-fuel-daytime-plan.md`
  (R48), `mapgen-native-plan.md` (R49), `ui-modernization-plan.md` and
  `ui-modernization-surfaces.md` (0.60.1), `ui-dialog-review.md` (0.61.1),
  `ui-polish-review.md` and `ui-polish-implementation.md` (0.63.0),
  `architecture-transfer.md` (R75.5), `status-icons-2026-09-29.md`,
  `class-redesign-handoff.md` and `class-redesign/` (R52–R53).
- `docs-cleanup-plan.md`: the documentation cleanup of 2026-11, done.
- Superseded: `deploy-plan.md` (a stub for a production deploy from 0.55.1;
  production now runs 0.78.0), `round71-expeditions-outline.md` (proposals),
  `round49-gameplay-draft.md` (folded into Round 49).
