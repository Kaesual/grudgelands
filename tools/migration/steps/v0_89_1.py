"""Step 0.89.1 (Round 89.1, the arena halls' stair pockets closed): a world
marker for the online part, nothing else.

The two hall templates of the arena Breach Road fill the one-wide gap
between each lower stair and the wall (beside the landing up to the
landing's top, beside the steps a one-block floor plate), inside the boxes of
0.88.0 and 0.89.0. As for step 0.89.0, a step never reads the map (contract
section 5.2): the marker `migrate_world:0.89.1` makes the game's handler
(grug_core/migrations.lua) record grug_mapgen/hall_rewrite.lua's job again,
and the job rewrites each hall template's box after the load.
"""


def migrate(world):
    world.mark_world()
