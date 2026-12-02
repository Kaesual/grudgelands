# Round 91 LOOK · Bridge demons and Yokehorn

**Offline comparison.** The [paired study](look2.html) is 7,866,577 bytes. It includes the completed step 4 shoot (101 pairs) and 18 of 18 step 5 client pairs.

**Bankbreaker.** Torchlight outlined the two pectoral bulbs as separate objects. The rebuilt ribcage runs from sternum to armpit, the deltoids taper into the arms, and the hip guard is dark leather. The downcast face gained a lowered inner brow, amber eyes widening towards the temples and a raised lip exposing a canine. The skin models the chest shelf, abdomen, shoulders, arms and thighs. I left the dark back band off so the shoulder blades read into the lats across the wing roots.

**Plumb Collector.** The open sails framed the chest bulbs, and the bright hip plate competed with the plumb. He shares the continuous chest, painted muscle planes and dark guard. The spinal groove separates the shoulder blades between his sails. Pale amber eyes and a crooked snarl hold their shape in three-quarter view. The user accepted both bridge demons after step 2.

**Yokehorn.** Step 2 narrowed the first wings. Step 3 moved the roots between the shoulder blades but left long spars. Step 4 shortened the arms and filled each scalloped web to its heel. Span across steps 1, 3 and 4 was 7.30, 5.38 and 2.71 nodes (shoulders 4.22). Surface per wing, including spars and both sides, was 4.57, 2.40 and 1.94 nodes². The crowns reach 4.51 nodes and each root sits at (±0.446, 3.593, −1.066). Both wings show from behind and in profile. Front guard shows a fleck, rise frame 99 the tips. Climb, recoil, payment and enrage get two quick beats. Death ends with folded wings.

Step 5 gives the web a continuous chestnut leather surface. Small oxblood veins branch from the knuckle between rubbed folds. The arm matches the hide and the fingers echo the horns. Wing UVs use a free patch on both the plain and lit-brand skins. The eyes keep their ember colour. A byte comparison with step 4 found mesh changes only in the texture coordinates of 156 membrane vertices. The licence and skin fixtures (`r84_water`, `r91_boss`) passed in step 5.

| First cast → current | Vertices | Triangles | Weighted bones |
|---|---:|---:|---:|
| Bankbreaker | 2,990 → 2,954 | 1,544 → 1,440 | 17 |
| Plumb Collector | 3,130 → 3,094 | 1,618 → 1,514 | 18 |
| Yokehorn | 4,370 → 5,094 | 2,262 → 2,606 | 19 → 21 |

**Step 6 · Floor contact.** The exporter grounded the lowest vertex on every frame. As each demon fell backward, a wingtip lifted the entire body. The revised fall buckles at the knees and settles onto the back, with the head between the shoulders and the hands and heels beside the body. The shins, feet and torso now determine floor contact throughout `die`. Frames 90–98 hold the fallen pose, including the still at 92 and the two-second in-game hold at 98.

| Shipped mesh | Torso minimum before (nodes) | After (nodes) |
|---|---:|---:|
| Bankbreaker · `grug_mobs_nether_demon.b3d` | 1.532 | 0.000 |
| Plumb Collector · `grug_mobs_nether_demon_boss.b3d` | 1.787 | 0.000 |

Heights are the minimum Y of the skinned ribcage vertices at frame 98 with the entity origin on the tread and final visual scale 1. The lowest skull vertex is within 0.005 nodes of the floor on each mesh. The largest penetration outside the wings is a horn, 0.061 nodes on the Bankbreaker and 0.071 on the Collector. All Bankbreakers use the same mesh. The gallery shows both revised poses with the wings clipped at the floor. [Model gallery](index.html).

**Compatible.** `python3 tools/r91_model/build.py --check` passed for all nine entries and both pages, including the new floor checks for the torso, skull and limbs. The original transforms match on every frame outside the two revised death clips. `python3 tools/r91_death/clip_ends.py .` also passed. It reads both shipped B3Ds and checks that the played endpoint stays fallen and motionless. The capture probe and its regenerated catalogue passed `tools/check_lua.sh`.

## Blockers / questions

The user accepted the appearance of all three creatures. The coordinator can photograph both new death poses at frame 98 from floor level and three-quarter above by torchlight. [Studio details](HANDOVER.md#winged-demon-death-poses).

```sh
~/projects/grudgelands-orchestration/r45/lua_run.sh look91 2 env LC_ALL=C tools/r91_model/capture.sh --dead-poses /tmp/r91-look-dead
```
