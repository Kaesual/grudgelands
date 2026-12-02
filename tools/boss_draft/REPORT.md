# Expedition boss bodies

The user chose **Seam Mantle** for Flintback, **Ledger Clerk** for Auditor Nemm and **Walking Die** for Duewarden. The offline page records the decisions and keeps Split Millstone, Bell Porter and Assay Balance available for comparison under “Not chosen”. [Open the pick page](index.html)

Nemm now supports the open ledger in his left palm at chest height, with both written pages angled towards his skull. He lowers his gaze to read and steadies his wrist as he walks. The pages stay towards him through stand, walk, attack, marked spot, wage brand and die. For shift change he rolls his wrist out and lifts the open book and its bell above his shoulder.

## Checks

- The page-facing check passed on all 128 keyed frames of the six carrying clips. I inspected all seven clips from the front, side and three-quarter views and compared the original and revised skill poses at 20 nodes. The low iron still marks the floor, the raised book calls the shift, and the iron at eye height singles out the wage-brand target.
- `python3 tools/boss_draft/build.py --check` reproduced the six B3Ds, three textures, 68 PNG plates and standalone page in 5.2 seconds. The page embeds the rebuilt Clerk images and common-scale overview. The five other models and their individual PNGs are byte-identical to the first pass.
- Grep found no fixture reading this report. The second pass ran no Lua fixture or engine session. Upgrade classification is **compatible**.

## Integration notes

Seam Mantle folds to 1.80 nodes wide, 1.97 high and 1.90 deep. The browser plays its keyed turn and supplies the travel. Stair traversal, wall contact and the dazed pause belong to encounter integration. All six walking footprints fit the two-node grid. The tightest overhead measurement near a boss marker is five nodes under the Mint lamps. The Mint heat study assumes at most two living adds, with one more vent slit lit for each. The room-light plates are painted approximations.

## Blockers / questions

None for this pass.
