"""Write the rig, frame and attachment contracts from B3D readback."""
COMMAND = "~/projects/grudgelands-orchestration/r45/lua_run.sh model91-probe 2 env LC_ALL=C tools/r91_model/capture.sh /tmp/r91-model-shots"
LOOK_COMMAND = "~/projects/grudgelands-orchestration/r45/lua_run.sh look91 2 env LC_ALL=C tools/r91_model/capture.sh --look2 /tmp/r91-look6-shots"


def nums(values, divisor=1):
    return ", ".join(f"{n:g} / {divisor:g}" if n and divisor != 1 else f"{n:g}" for n in values)


def handover(rows):
    lines = ["# Round 91 · Nether model handover", "",
        "Place the origin on the tread. At yaw zero +Z is forward and +Y is up. Ten entity mesh units equal one node. The Lua blocks give the mob registration values. Boxes use min XYZ followed by max XYZ in nodes. The elite tier in `grug_mobs/levels.lua` multiplies visual size and both boxes by 1.4. The blocks for both Lintel Wardens, the Widow of Echoes and the Plumb Collector divide each base dimension by 1.4 so they reach the pictured size in game. Set `_grug_no_tint` on the prototype to preserve the painted skin.",
        "", "Inclusive Luanti frames at **20 fps**. The beat is the frame shown on the plate and the event frame for a timed strike. Use one hit box. Drive translations along paths, leaps and lake entries in the fight code. On interrupt or action completion select the next state explicitly.",
        "", "Socket offsets are in bone-local mesh units for attachments. The last column is the sampled position in object-local nodes on the cited frame. Rotate it by the object's yaw for a world-space effect. The Stillvoice draws to the ground socket in front of her. Her separate palm socket follows the gesture. Resolve the target against its own tread and perform the sight test against the active caster.", ""]
    for r in rows:
        divisor = 1.4 if r["elite"] else 1
        scale = "1 / 1.4" if r["elite"] else "1"
        lines += ["## "+r["name"],"",f'Mesh `models/{r["mesh"]}` and skin `textures/{r["texture"]}` under `mods/ENTITIES/grug_mobs/`. Final visual size 1 × 1 × 1. '
            f'{r["verts"]:,} vertices, {r["tris"]:,} triangles, {r["bones"]} weighted bones. Each skin is {r["texture_size"]} × {r["texture_size"]} RGB with one material.',"",
            "```lua",f'visual_size = {{x = {scale}, y = {scale}, z = {scale}}},',
            f'collisionbox = {{{nums(r["collision"],divisor)}}},',
            f'selectionbox = {{{nums(r["selection"],divisor)}, rotate = true}},',"```","",r["note"],""]
        lines.extend(r.get("details",[]))
        lines += ["| Clip | Frames | FPS | Playback | Beat | What the player sees |","|---|---:|---:|---|---:|---|"]
        for c in r["clips"]:
            if c.get("preview"):
                continue
            playback = "Loop" if c["loop"] else "Once"
            if "interior" in c:
                first,last = c["interior"]
                playback = f"Hold (loop {first}–{last} only)"
            lines.append(f'| `{c["name"]}` | {c["first"]}–{c["last"]} | 20 | {playback} | {c["still"]} | {c["cue"]} |')
        lines += ["","| Socket | Bone | Offset | Frame | Object-local XYZ |","|---|---|---|---:|---|"]
        for label,n,local,f,at in r["sockets"]:
            lines.append(f'| {label} | `{n}` | {nums(local)} | {f} | {nums(at)} |')
        lines.append("")
    lines += ["## Isolated client capture","","From the worktree root on the coordinator's workstation.","","```sh",COMMAND,"```","",
              "The client photographs the catalogue and the cathedral nodes in a disposable studio. Inspect the screenshots and both logs before accepting the media.","",
              "### Three-cast comparison","",
              "Open `tools/r91_model/look2.html` offline. Yokehorn opens in rear guard with a shared camera and a 1.68-node scale figure. Step 4's orange-red membrane is on the left and step 5's worn red-brown leather is on the right. Wing detail places the lens level with the wings. Turn to the side to see the scallops. Front guard hides almost the whole web. In the frontal rise, frame 99 catches the second upstroke. The original body joints follow their first-cast paths on every frame.","",
              "To photograph Yokehorn’s wing colours, run this from the LOOK worktree.","",
              "```sh",LOOK_COMMAND,"```","",
              "The 18 pairs show step 4 on the left and step 5 on the right. Each light (torch, dark cavern and lava below) covers guard from behind, rear three-quarter, side and front, a close-up from behind, and the lit-brand payment flutter. The earlier shoots, including the accepted demons and the 101 step 4 wing pairs, are embedded with their original captions. Inspect the capture logs, then embed the new pairs with the command below.","",
              "```sh","python3 tools/r91_model/build.py --look2-shots /tmp/r91-look6-shots","```","",
              "### Winged demon death poses","",
              "The current model gallery shows each fallen pose at frame 92. For four client shots of the held endpoint, run the command below from the LOOK worktree. The Bankbreaker and the Plumb Collector each lie on a flat brimstone floor by torchlight at frame 98. The side lens is 0.16 nodes above the tread. The rear three-quarter view looks down at 38 degrees.","",
              "```sh","~/projects/grudgelands-orchestration/r45/lua_run.sh look91 2 env LC_ALL=C tools/r91_model/capture.sh --dead-poses /tmp/r91-look-dead","```",""]
    return "\n".join(lines)
