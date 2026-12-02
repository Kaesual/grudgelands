"""Encounter copy and production estimates for the draft pick page."""
from dataclasses import dataclass


@dataclass(frozen=True)
class Study:
    idea: str
    route: str
    cost: str
    footprint: str
    poses: tuple
    trade: str


STUDIES = {
    "mantle": Study(
        "The last face of the gold seam walked out on four feet. Three flint slabs overlap across its back. A single streak of exposed gold runs down its flank.",
        "Original rigid shell rig. The crown rides the trunk. Two plates hinge shut as the muzzle, tail and feet fold inside. The axle turns the assembled body.",
        "2–3 artist-days","1.80 × 1.90",
        ("Both front feet leave the earth. The higher paw hangs there before the stamp.",
         "The muzzle disappears. The two end plates meet the crown as he turns towards the farthest player.",
         "The gold vein turns under the belly once per revolution. The closed shell shows the width of the charge.",
         "Against the wall the plates spring apart, the head hangs low and the forefeet splay. He stands exposed for 1–2 seconds."),
        "The extended muzzle and tail reach beyond the walking footprint. The folded shell makes a compact striking surface."),
    "mill": Study(
        "A living quarry wheel stands on four stone chocks. A missing core lets a player see daylight through its middle. One gold wedge splits the rim.",
        "Original axle rig. A rigid annulus carries the wedge. Four jointed chocks and a short stone snout tuck towards its bore.",
        "1½–2½ artist-days","1.60 × 1.85",
        ("He rocks onto the back chocks, front pair raised. The rim falls forward to jar the roof.",
         "The feet disappear inside the rim and the gold wedge lines up with his target.",
         "The tall wheel runs on its narrow edge. The bore stays open through the turn.",
         "The wheel lists, its front chocks spread and the nose hangs outside the rim."),
        "Its side view gives the clearest roll direction. Head-on, the opening vanishes and the tuck is smaller."),
    "ledger": Study(
        "The dead clerk walks the court reading the payroll book in his palm. A bell hangs from its binding. His other hand holds the same two-hook iron that marked the wages.",
        "Finish on the generated humanoid NPC rig with original skeletal head, split coat, book and iron. The draft adds wrist pivots for the two props. Retarget the three gestures and add a death clip.",
        "1½–2½ artist-days","0.92 × 0.82",
        ("He bends over and extends the iron low towards the old standing place.",
         "He rolls his wrist and lifts the open pages towards the gallery. The bell rises above his shoulder.",
         "He looks down the iron at one face. The circular brand sits at eye height."),
        "The shared straight legs limit the stoop. The broad book carries the shift cue even when its little bell is too small to see."),
    "sexton": Study(
        "The shift bell goes wherever the auditor goes. A bare rib cage leans out from under its crooked yoke. He holds a single branded wage between finger and thumb.",
        "Use the Skeleton Raider skeleton for the production fit. Hide the bow slot, build a rigid shoulder yoke and hinged bell, and key the coin hand. The page uses original study geometry throughout.",
        "2–3 artist-days","0.85 × 0.82",
        ("He crooks at the waist and reaches low with the coin hand towards the floor.",
         "One arm goes up under the yoke. The bell lifts sideways over his skull to summon the miners.",
         "He sights the chosen worker over the coin held up to one empty eye."),
        "The existing shoulder swing needs limiting under the yoke. Its ribs and walk carry well, but the coin alone is too small to announce a burst."),
    "die": Study(
        "A portable coining press stands watch beneath the great one. Daylight shows through its square jaw. The heavy square foot on one fist is the die that struck the stolen pay.",
        "Original iron frame on two legs. A stamp and an open pair of tongs swing from different shoulders. Three painted vent slits wrap the furnace at its waist.",
        "2–3 artist-days","1.65 × 1.10",
        ("The copper sole of the stamp goes overhead, leaving the tongs low. The downswing brands the tank’s floor.",
         "He turns and lifts the empty tongs towards the wall press. Its two eyes catch before the heat comes.",
         "Both arms spread low in a collecting gesture. Watch the slits as the Mint’s creatures arrive."),
        "The wide stamping arm needs space outside the walking box. The open jaw keeps the body recognisable against the basalt."),
    "balance": Study(
        "The Mint weighs each account on a walking assay balance. An empty receiving pan hangs opposite a solid die weight. The beam tells the party which side is about to move.",
        "Original mast, pivoting beam and two separately keyed hangers. Counter-rotate the hangers to keep the die plumb. The heated slits wrap the central plinth.",
        "2½–4 artist-days","1.45 × 1.10",
        ("The receiving pan drops, cocking the solid die high. The raised weight is the side to leave.",
         "The beam rises level above the mast and both hangers fan out towards the wall press.",
         "The beam tips the other way. He raises the receiving pan and lets the heavy die hang low."),
        "Its widest tips are decorative overhang. At a column the narrower Walking Die gives the tank a clearer view.")
}

ROOMS = {
    "seam": ("Flintback","The Stilled Seam","20–69",("mantle","mill"),
             "The guild mistook the back wall for a gold seam until it stood up. The uneven court lets the first boss teach two different steps. Players leave a ring or step across a line.",
             "The muzzle, feet and tail disappear together. When they come back out, the party can see its opening.",
             "A 26 × 26 court envelope surrounds the fractured dome. The central east–west section is 26 cells long and two cells across at z 107–108. Its first walking rows vary from y 3 to 5, in single steps. The lava fall lights the north-east edge.",
             "Nemm’s marked spot supplies a timed floor ring. The Stone Golem already throws a stone. The dragon’s wing gust supplies a damaging shove.",
             "Place three or four warning rings, drop one rock into each, then clear them. Lock the farthest player’s bearing and advance the grounded body along that line across valid steps. Stop on a wall or blocked edge, push a struck player once and suspend attacks while dazed. This is a scripted charge.",
             "Four simultaneous warning rings use 64 motes. Four impact bursts use 32 more for 0.35 s. The rolling body needs zero particles."),
    "shift": ("Auditor Nemm","The Second Shift","40–69",("ledger","sexton"),
              "Every wage renews the dead miners’ duty. Under the auditors’ gallery, Nemm knows which name is next on the roll.",
              "The open book tells you who keeps these miners at work. Raising it and sighting down the iron give two different warnings at a distance.",
              "The audit court has a 32 × 32 envelope. Its central band spans x 48–79, with a sunken centre and timber ribs above. Two of four rim trap sites arm for each run. Candle and lantern light warm the gallery, with a lava fall in the north wall.",
              "Nemm already marks a single floor position for 1.5 s. The Second Shift already spawns Buried Miners in ambushes. Shield Bubble attaches a visible effect to a particular player.",
              "At half health, bring two Buried Miners down from the galleries and bind them to the boss reset. Attach a wage mark to one non-tank, follow that player for four seconds and burst at their current position. Remove the mark on burst, death or reset.",
              "The marked spot uses 16 warning motes and an eight-mote hit. Two short ten-mote arrival puffs and one eight-mote wage burst add at most 28. The moving wage mark is one attached object."),
    "mint": ("Duewarden","The Last Mint","60–69",("die","balance"),
             "The soot factors left their guard at the machine that brands battlefield pay. One press walks. The larger one watches from the north wall.",
             "The square fist identifies the floor strike. When the empty hand rises, the threat comes from the wall.",
             "A 28 × 26 chamfered nave contains four solid 2 × 2 columns. The inner faces leave 18 cells across and eight between the north and south pairs. Two floor traps arm on the rim. Emberglass, hanging lanterns and an east-wall lava fall light the floor.",
             "A fired Expedition trap leaves a flat luminous floor mark. The wall press has two emberglass eyes. Dragon enrage summons adds, and Shield Bubble updates a visible texture when its state changes.",
             "Keep a glowing floor brand for about 20 s after the tank blow. Flare both wall eyes on the call. Four seconds later, test each player’s cover from the press against its four columns. Summon the Mint’s Ember Wisps and tie each living add to melee damage and one visible heat step. Clear marks, calls and adds on reset.",
             "A brief eight-mote impact is enough for the stamp. The long brand, the eye flare, the heat sweep and the changing vents can all use flat overlays or textures with zero following particles.")
}
# Center-screen text paired with the start of the wind-up.
LINES = {
    "seam": (("Rockfall","The dome groans above Flintback.","Leave the three or four rings before the rocks fall."),
             ("The roll","Flintback curls up and turns toward <name>.","Clear the line to the farthest player. The collision knocks a player back and is his hardest single hit. The wall opens a 1–2 s reprieve.")),
    "shift": (("Marked spot","Auditor Nemm marks the floor beneath <name>.","Leave the old spot before its ring strikes."),
              ("Shift change","Auditor Nemm rings the shift bell.","At half health, collect the two Buried Miners coming down from the galleries."),
              ("Wage brand","Auditor Nemm stares intensely at <name>.","The named non-tank has four seconds to carry the burst clear of the others.")),
    "mint": (("Die strike","Duewarden raises the die over <name>.","The tank takes the blow and moves him off the glowing floor. The mark lasts about 20 s."),
             ("The press fires","The eyes of the press flare up.","Put a column between yourself and the wall press within four seconds."),
             ("Dues","Duewarden calls in what he is owed.","Kill the adds to cool his melee hits. Each death takes one lit slit away."))
}
