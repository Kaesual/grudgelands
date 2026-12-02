# Round 91 · Nether model handover

Place the origin on the tread. At yaw zero +Z is forward and +Y is up. Ten entity mesh units equal one node. The Lua blocks give the mob registration values. Boxes use min XYZ followed by max XYZ in nodes. The elite tier in `grug_mobs/levels.lua` multiplies visual size and both boxes by 1.4. The blocks for both Lintel Wardens, the Widow of Echoes and the Plumb Collector divide each base dimension by 1.4 so they reach the pictured size in game. Set `_grug_no_tint` on the prototype to preserve the painted skin.

Inclusive Luanti frames at **20 fps**. The beat is the frame shown on the plate and the event frame for a timed strike. Use one hit box. Drive translations along paths, leaps and lake entries in the fight code. On interrupt or action completion select the next state explicitly.

Socket offsets are in bone-local mesh units for attachments. The last column is the sampled position in object-local nodes on the cited frame. Rotate it by the object's yaw for a world-space effect. The Stillvoice draws to the ground socket in front of her. Her separate palm socket follows the gesture. Resolve the target against its own tread and perform the sight test against the active caster.

## Latchstone

Mesh `models/grug_mobs_nether_gargoyle.b3d` and skin `textures/grug_mobs_nether_gargoyle.png` under `mods/ENTITIES/grug_mobs/`. Final visual size 1 × 1 × 1. 1,540 vertices, 800 triangles, 16 weighted bones. Each skin is 128 × 128 RGB with one material.

```lua
visual_size = {x = 1, y = 1, z = 1},
collisionbox = {-0.525, 0, -0.5, 0.525, 1.65, 0.5},
selectionbox = {-0.83, 0, -0.58, 0.83, 2.1, 0.85, rotate = true},
```

Perched wrists, tucked hocks, beak and slate lancets follow the pick. Cool slate replaces copper edging and lit eyes so the perch can pass for dead stone. A recessed mouth slit takes the optional faint coal colour.

`models/grug_mobs_nether_gargoyle_statue.b3d` uses the ordinary slate skin. Static node, 1,540 vertices and 800 triangles. Height 2.10 nodes. Set both `selection_box` and `collision_box` to `{type = "fixed", fixed = {-0.93, -0.5, -0.65, 0.93, 1.6, 0.79}}` in node-local coordinates.

`models/grug_mobs_nether_gargoyle_statue_broken.b3d` uses the ordinary slate skin. Static node, 1,704 vertices and 604 triangles. Height 1.05 nodes. Set both `selection_box` and `collision_box` to `{type = "fixed", fixed = {-0.89, -0.5, -0.65, 0.93, 0.55, 0.72}}` in node-local coordinates.

Torch reveal uses `textures/grug_mobs_nether_gargoyle_ember.png` on the living entity. Restore the base skin when the torch leaves. Both node meshes use `visual_scale = 1` and `paramtype = "light"`. Place the node in the first air cell over the plinth. Place the live feet at its centre minus 0.5 Y. Match facing and light at the plinth.

| Clip | Frames | FPS | Playback | Beat | What the player sees |
|---|---:|---:|---|---:|---|
| `stand` | 0–40 | 20 | Loop | 10 | Breath lifts the chest. The face follows the aisle. |
| `walk` | 41–57 | 20 | Loop | 45 | Hind feet trade the load while the low arms counter-swing. |
| `attack` | 58–69 | 20 | Once | 61 | A talon scythes forward below the open beak. |
| `die` | 70–87 | 20 | Once | 82 | The outer lancet hits stone and the beak folds against it. |
| `perch` | 88–89 | 20 | Loop | 88 | Stone. The wrists bear weight and the mouth stays shut. |
| `wake` | 90–96 | 20 | Once | 93 | The beak opens and the stone lancets separate. |
| `leap` | 97–105 | 20 | Once | 100 | Both wrists leave the pedestal and reach behind the passer. Move the origin along the leap. |
| `land` | 106–119 | 20 | Once | 109 | The wrists catch the floor. The lowered head exposes the nape. |
| `petrify` | 120–132 | 20 | Once | 120 | The head tucks and both lancets settle into their masonry outline. |

| Socket | Bone | Offset | Frame | Object-local XYZ |
|---|---|---|---:|---|
| Mouth | `Jaw` | -0, 0.355, 3.325 | 61 | 0.282, 1.088, 0.605 |
| Hand R | `PalmR` | -0, 0, 0 | 61 | 0.732, 1.264, 0.953 |
| Hand L | `PalmL` | -0, 0, 0 | 61 | -0.426, 0.2, 0.504 |

## Bankbreaker

Mesh `models/grug_mobs_nether_demon.b3d` and skin `textures/grug_mobs_nether_demon.png` under `mods/ENTITIES/grug_mobs/`. Final visual size 1 × 1 × 1. 2,954 vertices, 1,440 triangles, 17 weighted bones. Each skin is 256 × 256 RGB with one material.

```lua
visual_size = {x = 1, y = 1, z = 1},
collisionbox = {-0.825, 0, -0.725, 0.825, 2.75, 0.725},
selectionbox = {-1.22, 0, -0.55, 1.22, 2.9, 0.65, rotate = true},
```

A single ribcage carries the sternum into the armpits and the shoulder blades into the back. Warm planes pick out the chest shelf, abdomen, deltoids, arms and thighs. The shoulder blades slope into the spine. His brow drops sharply at the nose and a lifted lip bares two short canines. The unequal sails frame the turn and the hip guard is dark leather.

The back settles onto the tread. The wings pass through it. Keep the origin at floor height through the two-second hold on frame 98.

| Clip | Frames | FPS | Playback | Beat | What the player sees |
|---|---:|---:|---|---:|---|
| `stand` | 0–40 | 20 | Loop | 10 | Breath lifts the chest. The face follows the aisle. |
| `walk` | 41–65 | 20 | Loop | 47 | The open sail folds aft for the bridge or stair. The knuckles swing on the stride. |
| `attack` | 66–78 | 20 | Once | 69 | The inside fist hooks across the breastbone. |
| `die` | 79–98 | 20 | Once | 92 | His knees fail and the sails crumple behind him. |
| `charge_start` | 99–105 | 20 | Once | 102 | Wings tuck and the chin drops behind one shoulder. |
| `charge` | 106–122 | 20 | Loop | 110 | He drives through the lane with both sails swept back. |
| `gust` | 123–138 | 20 | Once | 127 | The outside wrist rises then snaps across the ledge. Apply the push on the marked frame. |
| `land` | 139–154 | 20 | Once | 142 | Both knuckles brace on landing and his head rises between the wrists. |

| Socket | Bone | Offset | Frame | Object-local XYZ |
|---|---|---|---:|---|
| Wing wrist R | `WristR` | -0, 0, 0 | 127 | 1.535, 2.304, -0.053 |
| Hand R | `PalmR` | -0, -0.495, 0 | 69 | 1.03, 0.954, -0.081 |
| Wing wrist L | `WristL` | -0, 0, 0 | 127 | -0.927, 2.57, 0.168 |
| Hand L | `PalmL` | -0, -0.495, 0 | 69 | -0.163, 1.974, 1.176 |
| Mouth | `Head` | -0, 0.989, 4.255 | 69 | 0.045, 2.151, 0.497 |

## Stillvoice

Mesh `models/grug_mobs_nether_succubus.b3d` and skin `textures/grug_mobs_nether_succubus.png` under `mods/ENTITIES/grug_mobs/`. Final visual size 1 × 1 × 1. 2,010 vertices, 1,044 triangles, 11 weighted bones. Each skin is 128 × 128 RGB with one material.

```lua
visual_size = {x = 1, y = 1, z = 1},
collisionbox = {-0.38, 0, -0.325, 0.38, 2.1, 0.325},
selectionbox = {-0.64, 0, -0.37, 0.64, 2.35, 0.52, rotate = true},
```

The pale face, braids, hollow crescents and closed coat keep their shapes. Black mulberry deepens the plum cloth and smoked silver replaces the bright trim. A fitted rig bends the continuous hem for her step.

| Clip | Frames | FPS | Playback | Beat | What the player sees |
|---|---:|---:|---|---:|---|
| `stand` | 0–40 | 20 | Loop | 10 | Breath lifts the chest. The face follows the aisle. |
| `walk` | 41–73 | 20 | Loop | 49 | The closed hem parts in profile around alternating steps. |
| `attack` | 74–83 | 20 | Once | 77 | A sleeve lashes forward past her cheek. |
| `die` | 84–104 | 20 | Once | 99 | The coif tips sideways. The coat folds under her as she falls. |
| `draw` | 105–110 | 20 | Once | 108 | One palm rises toward the victim. Begin the pull as it opens. |
| `draw_hold` | 111–135 | 20 | Loop | 123 | The raised palm draws inward, then extends again. Keep the victim in front of this hand. |
| `release` | 136–147 | 20 | Once | 138 | The wrist flies outward as the sightline or concentration breaks. |
| `drain` | 148–161 | 20 | Once | 152 | Both sleeves close toward her mouth on the life pulse. |

| Socket | Bone | Offset | Frame | Object-local XYZ |
|---|---|---|---:|---|
| Hand R | `PalmR` | -0, 0.661, 0.248 | 77 | 0.534, 1.558, 0.193 |
| Hand L | `PalmL` | -0, 0.661, 0.248 | 77 | -0.48, 1.208, 0.379 |
| Mouth | `Head` | -0, 1.173, 2.23 | 152 | 0, 1.449, 0.334 |
| Draw hand | `PalmL` | -0, 1.156, 0.413 | 123 | -0.523, 1.641, 0.093 |
| Held target feet | `Hips` | -0, -8.01, 12.552 | 123 | 0, 0, 1.222 |

## Lintel Warden · pale

Mesh `models/grug_mobs_nether_gargoyle_boss_pale.b3d` and skin `textures/grug_mobs_nether_gargoyle_boss_pale.png` under `mods/ENTITIES/grug_mobs/`. Final visual size 1 × 1 × 1. 1,730 vertices, 900 triangles, 16 weighted bones. Each skin is 128 × 128 RGB with one material.

```lua
visual_size = {x = 1 / 1.4, y = 1 / 1.4, z = 1 / 1.4},
collisionbox = {-0.6 / 1.4, 0, -0.55 / 1.4, 0.6 / 1.4, 2.25 / 1.4, 0.55 / 1.4},
selectionbox = {-1.08 / 1.4, 0, -0.7 / 1.4, 1.08 / 1.4, 2.8 / 1.4, 1 / 1.4, rotate = true},
```

The paired pick separates into two rigs for independent facing. This half arch rises over the L wing. The pale limestone keystone survives the shift from copper-edged masonry to cold slate. Read the arch side from either end of the aisle.

Allow 8 × 8 nodes of gallery floor and 5 clear overhead for the two plinths and a traversable aisle. The two arch-tip sockets bound the seam. Exchange send and receive on successive casts. A surviving twin can use the Latchstone clips.

| Clip | Frames | FPS | Playback | Beat | What the player sees |
|---|---:|---:|---|---:|---|
| `stand` | 0–40 | 20 | Loop | 10 | Breath lifts the chest. The face follows the aisle. |
| `walk` | 41–57 | 20 | Loop | 45 | Hind feet trade the load while the low arms counter-swing. |
| `attack` | 58–69 | 20 | Once | 61 | A talon scythes forward below the open beak. |
| `die` | 70–87 | 20 | Once | 82 | The outer lancet hits stone and the beak folds against it. |
| `perch` | 88–89 | 20 | Loop | 88 | Stone. The wrists bear weight and the mouth stays shut. |
| `wake` | 90–96 | 20 | Once | 93 | The beak opens and the stone lancets separate. |
| `leap` | 97–105 | 20 | Once | 100 | Both wrists leave the pedestal and reach behind the passer. Move the origin along the leap. |
| `land` | 106–119 | 20 | Once | 109 | The wrists catch the floor. The lowered head exposes the nape. |
| `petrify` | 120–132 | 20 | Once | 120 | The head tucks and both lancets settle into their masonry outline. |
| `seam_send` | 133–151 | 20 | Loop | 142 | The arch reaches across the aisle and the beak lifts, exposing the sender's throat. |
| `seam_receive` | 152–170 | 20 | Loop | 161 | The other arch braces low. The chin covers the receiving keystone. |
| `seam_break` | 171–183 | 20 | Once | 174 | The arch kicks back when the line breaks. Return to the ground fight. |

| Socket | Bone | Offset | Frame | Object-local XYZ |
|---|---|---|---:|---|
| Hand R | `PalmR` | -0, 0, 0 | 61 | 0.787, 1.348, 1.049 |
| Hand L | `PalmL` | -0, 0, 0 | 61 | -0.501, 0.231, 0.447 |
| Arch tip | `WingL` | 2.355, 14.13, -1.229 | 142 | -0.893, 2.639, -0.313 |
| Mouth | `Jaw` | -0, 0.41, 3.84 | 61 | 0.325, 1.238, 0.698 |

## Lintel Warden · ember

Mesh `models/grug_mobs_nether_gargoyle_boss_ember.b3d` and skin `textures/grug_mobs_nether_gargoyle_boss_ember.png` under `mods/ENTITIES/grug_mobs/`. Final visual size 1 × 1 × 1. 1,730 vertices, 900 triangles, 16 weighted bones. Each skin is 128 × 128 RGB with one material.

```lua
visual_size = {x = 1 / 1.4, y = 1 / 1.4, z = 1 / 1.4},
collisionbox = {-0.6 / 1.4, 0, -0.55 / 1.4, 0.6 / 1.4, 2.25 / 1.4, 0.55 / 1.4},
selectionbox = {-1.08 / 1.4, 0, -0.7 / 1.4, 1.08 / 1.4, 2.8 / 1.4, 1 / 1.4, rotate = true},
```

The paired pick separates into two rigs for independent facing. This half arch rises over the R wing. The dull ember keystone survives the shift from copper-edged masonry to cold slate. Read the arch side from either end of the aisle.

Allow 8 × 8 nodes of gallery floor and 5 clear overhead for the two plinths and a traversable aisle. The two arch-tip sockets bound the seam. Exchange send and receive on successive casts. A surviving twin can use the Latchstone clips.

| Clip | Frames | FPS | Playback | Beat | What the player sees |
|---|---:|---:|---|---:|---|
| `stand` | 0–40 | 20 | Loop | 10 | Breath lifts the chest. The face follows the aisle. |
| `walk` | 41–57 | 20 | Loop | 45 | Hind feet trade the load while the low arms counter-swing. |
| `attack` | 58–69 | 20 | Once | 61 | A talon scythes forward below the open beak. |
| `die` | 70–87 | 20 | Once | 82 | The outer lancet hits stone and the beak folds against it. |
| `perch` | 88–89 | 20 | Loop | 88 | Stone. The wrists bear weight and the mouth stays shut. |
| `wake` | 90–96 | 20 | Once | 93 | The beak opens and the stone lancets separate. |
| `leap` | 97–105 | 20 | Once | 100 | Both wrists leave the pedestal and reach behind the passer. Move the origin along the leap. |
| `land` | 106–119 | 20 | Once | 109 | The wrists catch the floor. The lowered head exposes the nape. |
| `petrify` | 120–132 | 20 | Once | 120 | The head tucks and both lancets settle into their masonry outline. |
| `seam_send` | 133–151 | 20 | Loop | 142 | The arch reaches across the aisle and the beak lifts, exposing the sender's throat. |
| `seam_receive` | 152–170 | 20 | Loop | 161 | The other arch braces low. The chin covers the receiving keystone. |
| `seam_break` | 171–183 | 20 | Once | 174 | The arch kicks back when the line breaks. Return to the ground fight. |

| Socket | Bone | Offset | Frame | Object-local XYZ |
|---|---|---|---:|---|
| Hand R | `PalmR` | -0, 0, 0 | 61 | 0.784, 1.343, 1.046 |
| Arch tip | `WingR` | -2.347, 14.082, -1.225 | 142 | 0.89, 2.63, -0.311 |
| Hand L | `PalmL` | -0, 0, 0 | 61 | -0.499, 0.23, 0.446 |
| Mouth | `Jaw` | -0, 0.408, 3.827 | 61 | 0.324, 1.234, 0.696 |

## Widow of Echoes

Mesh `models/grug_mobs_nether_succubus_boss.b3d` and skin `textures/grug_mobs_nether_succubus_boss.png` under `mods/ENTITIES/grug_mobs/`. Final visual size 1 × 1 × 1. 2,470 vertices, 1,272 triangles, 15 weighted bones. Each skin is 128 × 128 RGB with one material.

```lua
visual_size = {x = 1 / 1.4, y = 1 / 1.4, z = 1 / 1.4},
collisionbox = {-0.475 / 1.4, 0, -0.42 / 1.4, 0.475 / 1.4, 2.42 / 1.4, 0.42 / 1.4},
selectionbox = {-1.23 / 1.4, 0, -0.51 / 1.4, 1.23 / 1.4, 2.85 / 1.4, 0.53 / 1.4, rotate = true},
```

Both blank masks retain their long stems, pleated ruff and independent sightlines. Her enclosed mourning coat keeps the Stillvoice's mulberry, with ash-pale porcelain in place of warm ivory. The ruff folds and each mask can turn alone.

Allow 7 × 7 nodes and 4 clear overhead for two aisles around a buttress. Use the selected mask socket for its own line of sight. A single rotated body selection covers the ruff. Return through `fold` when the echo ends.

| Clip | Frames | FPS | Playback | Beat | What the player sees |
|---|---:|---:|---|---:|---|
| `stand` | 0–40 | 20 | Loop | 10 | Breath lifts the chest. The face follows the aisle. |
| `walk` | 41–73 | 20 | Loop | 49 | The closed hem parts in profile around alternating steps. |
| `attack` | 74–83 | 20 | Once | 77 | A sleeve lashes forward past her cheek. |
| `die` | 84–104 | 20 | Once | 99 | The coif tips sideways. The coat folds under her as she falls. |
| `draw` | 105–110 | 20 | Once | 108 | One palm rises toward the victim. Begin the pull as it opens. |
| `draw_hold` | 111–135 | 20 | Loop | 123 | The raised palm draws inward, then extends again. Keep the victim in front of this hand. |
| `release` | 136–147 | 20 | Once | 138 | The wrist flies outward as the sightline or concentration breaks. |
| `drain` | 148–161 | 20 | Once | 152 | Both sleeves close toward her mouth on the life pulse. |
| `echo_r` | 162–180 | 20 | Loop | 171 | The R mask swings outside the ruff and turns toward its own aisle. Cast the echo from its eye. |
| `echo_l` | 181–199 | 20 | Loop | 190 | The L mask swings outside the ruff and turns toward its own aisle. Cast the echo from its eye. |
| `fold` | 200–220 | 20 | Once | 206 | Both masks turn inward and the pleats fold against her back during recovery. |

| Socket | Bone | Offset | Frame | Object-local XYZ |
|---|---|---|---:|---|
| Hand R | `PalmR` | -0, 0.801, 0.3 | 77 | 0.648, 1.889, 0.234 |
| Hand L | `PalmL` | -0, 0.801, 0.3 | 77 | -0.583, 1.464, 0.459 |
| Mouth | `Head` | -0, 1.422, 2.704 | 152 | 0, 1.757, 0.405 |
| Draw hand | `PalmL` | -0, 1.402, 0.501 | 123 | -0.634, 1.99, 0.113 |
| Held target feet | `Hips` | -0, -9.714, 15.222 | 123 | 0, 0, 1.482 |
| Echo sight R | `MaskR` | -0, 0.3, 2.053 | 171 | 1.26, 1.83, -0.56 |
| Echo sight L | `MaskL` | -0, 0.3, 2.053 | 190 | -1.26, 1.83, -0.56 |

## Plumb Collector

Mesh `models/grug_mobs_nether_demon_boss.b3d` and skin `textures/grug_mobs_nether_demon_boss.png` under `mods/ENTITIES/grug_mobs/`. Final visual size 1 × 1 × 1. 3,094 vertices, 1,514 triangles, 18 weighted bones. Each skin is 256 × 256 RGB with one material.

```lua
visual_size = {x = 1 / 1.4, y = 1 / 1.4, z = 1 / 1.4},
collisionbox = {-1 / 1.4, 0, -0.825 / 1.4, 1 / 1.4, 3.05 / 1.4, 0.825 / 1.4},
selectionbox = {-1.67 / 1.4, 0, -0.86 / 1.4, 1.67 / 1.4, 3.5 / 1.4, 0.87 / 1.4, rotate = true},
```

Both sails stay open at rest. The yard, pale cord and pointed brass plumb keep their shapes. His umber hide follows the same chest shelf, shoulder blades and long limb muscles as the Bankbreaker. Pale amber eyes narrow towards the nose above a crooked snarl. A dark leather hip guard leaves the hanging brass as the brightest large shape below his hands.

The back settles onto the tread. The wings pass through it. Keep the origin at floor height through the two-second hold on frame 98.

Allow 9 × 9 nodes and 5 clear above the upper gallery. For the Bone Bridge, place the islet landing under the outside wing, about 3 nodes below the Collector's tread. The weight tip reaches a fixed 2.89 nodes below his feet on the drop beat. Keep the shaft clear to that landing and resolve the hit there. Use `plumb_mark → plumb_drop → plumb_haul`.

| Clip | Frames | FPS | Playback | Beat | What the player sees |
|---|---:|---:|---|---:|---|
| `stand` | 0–40 | 20 | Loop | 10 | Breath lifts the chest. The face follows the aisle. |
| `walk` | 41–65 | 20 | Loop | 47 | The open sail folds aft for the bridge or stair. The knuckles swing on the stride. |
| `attack` | 66–78 | 20 | Once | 69 | The inside fist hooks across the breastbone. |
| `die` | 79–98 | 20 | Once | 92 | His knees fail and the sails crumple behind him. |
| `charge_start` | 99–105 | 20 | Once | 102 | Wings tuck and the chin drops behind one shoulder. |
| `charge` | 106–122 | 20 | Loop | 110 | He drives through the lane with both sails swept back. |
| `gust` | 123–138 | 20 | Once | 127 | The outside wrist rises then snaps across the ledge. Apply the push on the marked frame. |
| `land` | 139–154 | 20 | Once | 142 | Both knuckles brace on landing and his head rises between the wrists. |
| `plumb_mark` | 155–175 | 20 | Loop | 165 | The weight hangs short and motionless over the open shaft. Place both shadows on its axis. |
| `plumb_drop` | 176–184 | 20 | Once | 181 | The line pays out vertically through the upper rail. The weight reaches the lower landing on the beat. |
| `plumb_haul` | 185–207 | 20 | Once | 193 | The sails counterbalance the load as the cord draws back to the yard. |

| Socket | Bone | Offset | Frame | Object-local XYZ |
|---|---|---|---:|---|
| Wing wrist R | `WristR` | -0, 0, 0 | 127 | 1.791, 2.688, -0.062 |
| Hand R | `PalmR` | -0, -0.577, 0 | 69 | 1.201, 1.113, -0.095 |
| Wing wrist L | `WristL` | -0, 0, 0 | 127 | -1.417, 3.055, 0.628 |
| Hand L | `PalmL` | -0, -0.577, 0 | 69 | -0.19, 2.304, 1.372 |
| Mouth | `Head` | -0, 1.154, 4.964 | 69 | 0.053, 2.509, 0.58 |
| Plumb eye | `PalmR` | 9.696, 12.813, 1.847 | 165 | 2.112, 2.493, 0.6 |
| Weight tip | `Plumb` | -0, -5.656, 0 | 181 | 2.112, -2.886, 0.6 |

## Yokehorn

Mesh `models/grug_mobs_nether_boss.b3d` and skin `textures/grug_mobs_nether_boss.png` under `mods/ENTITIES/grug_mobs/`. Final visual size 1 × 1 × 1. 5,094 vertices, 2,606 triangles, 21 weighted bones. Each skin is 256 × 256 RGB with one material.

```lua
visual_size = {x = 1, y = 1, z = 1},
collisionbox = {-1.5, 0, -1.45, 1.5, 4.85, 1.45},
selectionbox = {-2.78, 0, -1.34, 2.78, 5.2, 2.08, rotate = true},
```

The 5.5-node study is fitted to 5.2 nodes at the horn tips for the 26-node plateau and its two terrace rises. The picked ox yoke, muzzle, broad belly, cloven feet and double axe retain their profiles. The red hide deepens to oxblood, with a continuous rubbed belly and a cool steel bevel. The picked payment brand stays on the gut as an old scar and catches fire when paid. The haft turns in the grip for the battle guard. The origin lies between his hooves. Two short wing arms rise between the shoulder blades. In guard their roots sit at (±0.446, 3.593, −1.066) in object-local nodes. The chestnut leather reaches from the oxblood arm to three swept fingertips. Rubbed folds follow the fingers, with fine red veins branching from the wrist on both skins. The pair spans 2.71 nodes inside the 4.22-node shoulder width, with the crowns at 4.51 nodes. Two quick beats accompany the climb, recoil, payment and enrage. The wings tuck aft as the axe goes overhead and fold against his back for the death hold.

During `count`, flicker the brand on the finger beats by alternating the base skin and `grug_mobs_nether_boss_lit.png` through `grug_mobs.set_base_texture(self, {skin})`. Hold the lit skin throughout `paid`. Restore the base skin on exit, interrupt or reset. The steel, eyes and hide are identical on both skins.

The terrain and encounter code own translation, lava and visibility. Rise from the 3 × 3 column to the 5 × 3 landing. The horns and blades overhang the three-node charge body. Use the paired hoof sockets for the furrow. After `wade` or `sink`, hide him as he passes below the surface. `foreclose` is the enrage. The 2-second stamp can land inside its 3-second encounter warning. `swing` is the ordinary attack.

The four holds in the clip table go from guard to the held pose and back to guard when played once over their full range. To sustain one, play its entry once and repeat only the indicated interior frames. Continue into the next action on its cue, or play the tail to return to guard.

On death he lies still from frame 744 through the final frame 767. Keep that final pose until removal.

| Clip | Frames | FPS | Playback | Beat | What the player sees |
|---|---:|---:|---|---:|---|
| `stand` | 0–40 | 20 | Loop | 0 | The belly breathes behind the level yoke. The axe rests diagonally across his guard. |
| `walk` | 41–73 | 20 | Loop | 49 | The weight rolls from one cloven hoof to the other. |
| `rise` | 74–134 | 20 | Once | 95 | He hooks the axe up the lava column and climbs, one hoof after the other. Move the actor onto the landing. |
| `surprised` | 135–195 | 20 | Once | 171 | He searches his palm for the coins, sees the group and recoils. |
| `swing` | 196–212 | 20 | Once | 203 | One short chop ahead of the bearing hoof. |
| `sweep_windup` | 213–243 | 20 | Hold (loop 217–237 only) | 217 | Both blades draw far back at shoulder height. The forward arc is coming. |
| `sweep` | 244–256 | 20 | Once | 250 | The double axe crosses the body in a broad, low arc. |
| `point` | 257–277 | 20 | Once | 261 | He sights along the haft and marks the carrier of the pour. |
| `pour` | 278–294 | 20 | Once | 284 | His elbow lifts and the axe drops like a sluice gate as the marked lava falls. |
| `yoke_lower` | 295–325 | 20 | Hold (loop 299–319 only) | 299 | The muzzle folds under the heavy yoke aimed along the charge line. |
| `yoke_run` | 326–342 | 20 | Loop | 330 | Head down, the cloven hooves cut the furrow under the charging body. |
| `yoke_stagger` | 343–373 | 20 | Once | 348 | One hoof skids as the head swings past the shoulder. The charge is spent. |
| `count` | 374–434 | 20 | Hold (loop 378–427 only) | 404 | His open hand counts individual debts. The thumb and two fingers close in sequence. |
| `collect` | 435–447 | 20 | Once | 438 | He closes the receiving fist against his chest as the collection lands. |
| `paid` | 448–548 | 20 | Hold (loop 452–542 only) | 452 | The yoke tips back, both hands spread and the lit brand faces the group for the payment window. |
| `wade` | 549–589 | 20 | Once | 571 | He turns into the lake, bends his knees and braces the axe to go under. |
| `breach` | 590–620 | 20 | Once | 604 | The horns break the surface, then the whole axe comes down onto the rim. |
| `foreclose` | 621–661 | 20 | Once | 641 | Both arms spread over the plateau. A hoof stamps the order for the lake to rise. |
| `sink` | 662–722 | 20 | Once | 695 | He turns from the empty plateau with the fist closed and disappears into the pool. |
| `die` | 723–767 | 20 | Once | 744 | The horn span and the iron fall backward together and stay on the ground. |

| Socket | Bone | Offset | Frame | Object-local XYZ |
|---|---|---|---:|---|
| Hoof R | `HoofR` | 1.611, -3.098, 2.85 | 330 | 1.175, 0.628, -0.73 |
| Hoof L | `HoofL` | -1.611, -3.098, 2.85 | 330 | -1.308, 0.996, 0.373 |
| Hand R | `PalmR` | -0, 0, 0 | 203 | 1.268, 2.675, 2.63 |
| Hand L | `PalmL` | -0, -0.991, 1.735 | 438 | -1.441, 3.632, 2.023 |
| Horn R | `Head` | 26.641, 13.382, 0.867 | 299 | 2.664, 4.266, 2.424 |
| Horn L | `Head` | -26.641, 13.382, 0.867 | 299 | -2.664, 4.266, 2.424 |
| Mouth | `Head` | -0, -2.354, 14.25 | 171 | 0.429, 4.683, 0.895 |
| Axe eye | `Axe` | 12.487, 17.745, -2.191 | 250 | -2.597, 3.152, 3.039 |
| Gut brand | `Chest` | -0, 7.93, 16.604 | 452 | 0, 2.682, 1.459 |

## Bailiff

Mesh `models/grug_mobs_nether_imp.b3d` and skin `textures/grug_mobs_nether_bailiff.png` under `mods/ENTITIES/grug_mobs/`. Final visual size 1 × 1 × 1. 1,382 vertices, 722 triangles, 16 weighted bones. Each skin is 128 × 128 RGB with one material.

```lua
visual_size = {x = 1, y = 1, z = 1},
collisionbox = {-0.34, 0, -0.325, 0.34, 0.78, 0.325},
selectionbox = {-0.5, 0, -0.45, 0.5, 1, 0.6, rotate = true},
```

The Wickling supplies the entire body and every clip. Blood-red hide replaces sulphur yellow, with a tarnished chain of stamped coins around the sac. His inherited face, fuse, hands and tail keep their outlines. The shelf arrival uses placement and the ordinary walk.

Use the existing Wickling B3D with this texture. The encounter uses walk, ordinary scratch and death. The body also retains its original fuse and flash ranges.

| Clip | Frames | FPS | Playback | Beat | What the player sees |
|---|---:|---:|---|---:|---|
| `stand` | 0–40 | 20 | Loop | 0 | The bladder rocks above the crouched runner and the ears twitch. |
| `walk` | 41–57 | 20 | Loop | 45 | Short alternating strides swing the low knuckles and counterbalance the sac. |
| `attack` | 58–78 | 20 | Once | 68 | Outside gas one arm lifts, then rakes across the front. |
| `fuse_warn` | 79–119 | 20 | Once | 103 | Both knees fold, the ears fan and the bladder tips up. The fuse burns to its root over two seconds. Leave the cloud. |
| `flash` | 120–136 | 20 | Once | 123 | The spent imp recoils from the flash with both arms wide, then regains its footing. |
| `die` | 137–159 | 20 | Once | 159 | The legs give way, the sac lands on its side and the tail folds in. |

| Socket | Bone | Offset | Frame | Object-local XYZ |
|---|---|---|---:|---|
| Mouth | `Head` | -0, 0.619, 2.105 | 68 | -0.038, 0.519, 0.44 |
| Hand L | `ForearmL` | -0.124, -1.919, 1.672 | 68 | 0.051, 0.457, 0.603 |
| Hand R | `ForearmR` | 0.124, -1.919, 1.672 | 68 | -0.309, 0.08, 0.047 |
| Fuse tip | `Fuse` | -2.167, 1.053, 0.372 | 103 | -0.125, 0.706, -0.033 |

## Isolated client capture

From the worktree root on the coordinator's workstation.

```sh
~/projects/grudgelands-orchestration/r45/lua_run.sh model91-probe 2 env LC_ALL=C tools/r91_model/capture.sh /tmp/r91-model-shots
```

The client photographs the catalogue and the cathedral nodes in a disposable studio. Inspect the screenshots and both logs before accepting the media.

### Three-cast comparison

Open `tools/r91_model/look2.html` offline. Yokehorn opens in rear guard with a shared camera and a 1.68-node scale figure. Step 4's orange-red membrane is on the left and step 5's worn red-brown leather is on the right. Wing detail places the lens level with the wings. Turn to the side to see the scallops. Front guard hides almost the whole web. In the frontal rise, frame 99 catches the second upstroke. The original body joints follow their first-cast paths on every frame.

To photograph Yokehorn’s wing colours, run this from the LOOK worktree.

```sh
~/projects/grudgelands-orchestration/r45/lua_run.sh look91 2 env LC_ALL=C tools/r91_model/capture.sh --look2 /tmp/r91-look6-shots
```

The 18 pairs show step 4 on the left and step 5 on the right. Each light (torch, dark cavern and lava below) covers guard from behind, rear three-quarter, side and front, a close-up from behind, and the lit-brand payment flutter. The earlier shoots, including the accepted demons and the 101 step 4 wing pairs, are embedded with their original captions. Inspect the capture logs, then embed the new pairs with the command below.

```sh
python3 tools/r91_model/build.py --look2-shots /tmp/r91-look6-shots
```

### Winged demon death poses

The current model gallery shows each fallen pose at frame 92. For four client shots of the held endpoint, run the command below from the LOOK worktree. The Bankbreaker and the Plumb Collector each lie on a flat brimstone floor by torchlight at frame 98. The side lens is 0.16 nodes above the tread. The rear three-quarter view looks down at 38 degrees.

```sh
~/projects/grudgelands-orchestration/r45/lua_run.sh look91 2 env LC_ALL=C tools/r91_model/capture.sh --dead-poses /tmp/r91-look-dead
```
