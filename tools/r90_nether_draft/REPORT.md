# Round 90 · Nether creature draft

**My pick for Orravel is The Last Candle.** At twenty nodes I can still follow the pale body up to the flame. When the second receipt burns, the flame shrinks and the same gold appears on his belly. A runner at the back gets to see what their pour did. The first pass gave trim, armour and weapons equal weight. Across the lake I lost the collector among those details. [Open the offline pick page](index.html)

| Take | What breaks the skyline | What the party reads |
|---|---|---|
| **Yokehorn** | An ox yoke grows sideways through the brow of a red, heavy-bellied drover. His two blades sit beyond its tip. | The horns stay level until he throws his head back and bares the branded gut. The long span reads best head-on. |
| **The Last Candle** | Pale wax swells around short legs and tapers to one flame between two black horns. The axe stands upright beside him. | The upright axe tipping towards a gutter is a big change in shape. The wick gutters when the belly takes the brand. |
| **The Hollow Hand** | A low demon sits over one heel. Three hooked fingers and a thumb reach over his head to take payment. His axe almost trails in the lake. | The demand is legible while the face is still in shadow. The hand opens and drops away when the brand lands. Its spread reads best from the dry stair. |

## Cast and model routes

I recommend **Suturemaw, Wickling and Cradleback first**. That gives a solo player a coin hunt, lets a group turn fire against a pack, and makes a second creature from the proven skeleton. Costs below are unmeasured artist-days. A mini-boss estimate starts from its finished family rig.

| Family | Family trick and model | Mini-boss and addition |
|---|---|---|
| Suturemaw | Bait a vent strike and hit the exposed throat. Own five-bone worm, 1–2 days to finish. | **Cradleback** sends eggs down two of three grooves. Same chain with pods and a tail, +1–2 days. |
| Latchstone | Pass the pedestal and turn when the slit opens. Own crouched gargoyle, 2–3 days. | **Lintel Wardens** stretch a damaging seam between them. Mirrored rigs with half arches, +1–2 days for the pair. |
| Bankbreaker | Step behind the raised wing before its sideways shove. Own heavyweight rig, 3–4 days. | **Plumb Collector** drops a weight through a gallery shaft. Add yard and keyed plumb, +1–2 days. |
| Stillvoice | Break her sightline at a buttress or have a companion interrupt the draw. NPC rig with closed coat, braids and coif, 1–2 days. | **Widow of Echoes** draws from a second sightline. Add two turning masks, +1–2 days. |
| Wickling | Pull him out of gas for a safe kill or ignite the pocket under a pack. Crouched NPC rig with sac, tail and fuse, 1–2 days. | — |

Bankbreaker is the tallest ordinary mob at **3 nodes**. Four nodes of overhead clearance preserve the raised-wrist warning. All three bosses need original rigs. I estimate 4–5 artist-days for Yokehorn’s neck and low stance, 4–6 for the Candle’s weighted gait and wick, and 5–6 for the Hollow Hand’s lean and articulated fingers.

## The encounter and new needs

The offering raises a lava column. Orravel reaches for payment, sees the living and seals the approach. Four players bait 15-second flows into two gutters to burn his wax receipts. Tank and healer hold the dry lip while two runners trade banks.

All three bodies now use the whole double axe for the warning. He draws it back to sweep and extends it to call a pour. During a receipt he holds the axe head towards the required intake for the eight-second lead. The tracking ring still determines where the lava lands. His receiving hand closes over his gut while a receipt protects him. Burning the second tablet of the pair prints the broken Tithe-Brand on his bare belly for the twelve-second stagger. [Compare the six fight poses](renders/cues.png)

New work includes oriented vents, a statue wake and landing, directional gusts, a steerable timed draw, bounded gas ignition, rolling clutches, linked wardens, a mask sightline and a two-level plumb strike. The boss needs one paid attempt, an enforced boundary, bounded lava with restart restoration, receipt melting and stagger windows.

## Verification

**Upgrade classification: compatible.** Only the draft tools, their index entry and the offline review assets changed.

- **Latchstone.** The old perch had 59 intersecting arm/leg triangle pairs. The knees now fold under the pelvis, the heels sit behind them and the talons bear weight ahead of them. The tucked thigh also clears the folded wing between launch and landing. I inspected orbit views of the perch, launch, landing and floor strike, including views from above and below. A triangle intersection check sampled 81 positions through those poses and back to the perch. It found zero arm/leg, arm/wing or leg/wing intersections. These are authoring poses. The production rig and engine collision belong to integration. [Fixed side view](renders/gargoyle_side_neutral.png)
- **Cast preservation.** A byte comparison against the first pass matched all 48 individual stills of the eight other creatures, including both Wardens. The six Latchstone plates were rendered again.
- **Pick page.** Firefox exercised the 18 new boss views and six Latchstone views at 1,380 and 390 px, including the shared gallery switches and enlarged encounter plate. The three cards fit side by side on desktop and stacked on mobile. The embedded comparison images matched their PNG files.
- **Reproduction.** `python3 tools/r90_nether_draft/build.py --check` passed in 3.1 s. It reproduced the offline HTML, 72 comparison stills, five presentation plates and the Suturemaw B3D proof. The proof still has 1,508 vertices, 784 triangles, five bones and three moving clips. The first pass checked all 88 frames against the independent reader. A grep found no fixture that reads this report or the tools index, so the document changes required no repository fixture run. Final `git status --porcelain` was empty.

## Blockers / questions

- Which body, or which parts of the three, should carry forward? I recommend The Last Candle as the Undertithe’s roll keeper and Isquarre’s creditor.
- Which offering rule? I recommend 20 branded coins spent once, including on a wipe, with ten per mini-boss encounter.
- Round 91 owns admission, reconnects, simultaneous offerings, death credit and lockout. I favour securing the plateau before paying. Engine loading, collision, darkness and four-player balance await integration and the coordinator’s independent review.
