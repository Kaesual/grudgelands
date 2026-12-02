# Round 91 · MODEL

Eight animated B3Ds, two cathedral node meshes and eleven original skins are ready. The Bailiff uses the shipped Wickling mesh. Upgrade classification is **compatible**. [Offline look page](index.html) · [Frames, boxes and sockets](HANDOVER.md)

| Creature | Vertices / triangles / bones | RGB textures | Collision W × H × D |
|---|---|---|---|
| Latchstone | 1,540 / 800 / 16 | 2 × 128² | 1.05 × 1.65 × 1 |
| Bankbreaker | 2,990 / 1,544 / 17 | 128² | 1.65 × 2.75 × 1.45 |
| Stillvoice | 2,010 / 1,044 / 11 | 128² | .76 × 2.1 × .65 |
| Lintel Wardens, each | 1,730 / 900 / 16 | 128² each | 1.2 × 2.25 × 1.1 |
| Widow of Echoes | 2,470 / 1,272 / 15 | 128² | .95 × 2.42 × .84 |
| Plumb Collector | 3,130 / 1,618 / 18 | 128² | 2 × 3.05 × 1.65 |
| Yokehorn | 4,370 / 2,262 / 19 | 2 × 256² | 3 × 4.85 × 2.9 |
| Bailiff | 1,382 / 722 / 16 | 128² | .68 × .78 × .65 |

All rigs have `stand`, `walk`, `attack` and `die`. Yokehorn calls his ordinary attack `swing`.

- **Latchstone** adds `perch, wake, leap, land, petrify`. Cool slate replaces copper edges and bright eyes for concealment. Only the added mouth slit warms. The perch and intact statue coincide. The sealed fracture halves their 2.10-node height. Static counts are 1,540/800/0 and 1,704/604/0.
- **Bankbreaker** adds `charge_start, charge, gust, land`. The asymmetric sails and warm hide stay. Burnt umber unifies the bright panels. The outside sail crosses the ledge in one frame. He pivots between his feet.
- **Stillvoice** adds `draw, draw_hold, release, drain`. Mulberry and smoked silver darken the plum and trim. The pale face, braids and closed coat remain. Two hem joints carry her stride. The held target stays on its tread.
- **Wardens** inherit Latchstone’s clips and add `seam_send, seam_receive, seam_break`. Two mirrored rigs keep their half arches and pale or ember keystones against slate.
- **Widow** inherits Stillvoice’s clips and adds `echo_r, echo_l, fold`. Ash porcelain keeps each turning face visible against the closed mourning dress.
- **Collector** inherits Bankbreaker’s clips and adds `plumb_mark, plumb_drop, plumb_haul`. Tarnished brass and pale cord preserve the falling measure against umber.
- **Yokehorn** adds `rise, surprised, sweep_windup, sweep, point, pour, yoke_lower, yoke_run, yoke_stagger, count, collect, paid, wade, breach, foreclose, sink`. The 5.5-node study fits at 5.2 on the 26-node plateau. Oxblood deepens the red, the haft rotates through guard, and payment lights the old belly scar.
- **Bailiff** inherits `fuse_warn, flash` alongside the four base clips. A coin chain and blood red replace the sulphur sac painting. Both worms and the Wickling remain byte-identical.

`python3 tools/r91_model/build.py --check` passed for nine entries and 2,175 frames. Every `die` ends fallen. Yokehorn holds that pose on frames 744–767. All 891 pose/light/view combinations decoded at original resolution in the 6.61 MB gallery. Probe Lua and shell syntax passed. The original lane also checked JavaScript syntax and passed `r84_water` (licence), `r26_status_icons` and `web_data` (texture inventories).

The coordinator captured 127 studio shots with a clean client log using the full capture command.

```sh
~/projects/grudgelands-orchestration/r45/lua_run.sh model91-probe 2 env LC_ALL=C tools/r91_model/capture.sh /tmp/r91-model-shots
```

## Blockers / questions

Only `nether_boss_die.png` needs a retake. The probe now freezes Yokehorn at frame 767 for that shot. The earlier browser run ended before taking a layout screenshot. Visual acceptance belongs to the user.
