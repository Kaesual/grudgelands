"""The proposed encounter script and the production notes shown on the pick page."""
from dataclasses import dataclass


@dataclass(frozen=True)
class Entry:
    name: str
    role: str
    box: str
    portrait: str
    tell: str
    solo: str
    four: str
    route: str
    cost: str
    today: str
    new: str


CAST = {
    "worm": Entry(
        "Suturemaw", "Vent worm", "1.1 × 1.45 × 1.6",
        "Six ivory chisels surround a green throat. The copper collars bunch up behind the head like a sleeve pushed back from a hand.",
        "Three chisels tap the rim of a floor or low wall vent. After 1.5 s the head thrusts through the opening, lowers its chin and spits along a fixed line across the floor or water. The chisels stick for 3 s while the worm works itself loose.",
        "Pass across the mouth, step out of the spit line, then strike its exposed neck. A dry vent near the entrance is a one-coin hunt with a walkable route back.",
        "One player draws the strike across empty stone. The other three wait on the flanks. At a poison crossing, clear the shot from shore before launching single-seat boats. A rider who gets thrown out swims to the nearest dry shelf.",
        "Own five-bone B3D. Shared weights join the collars. The shipped Serpent would give a narrow cobra neck and lose the telescoping, radial mouth.",
        "1–2 days to finish the death curl and vent emergence from this proof.",
        "The Bog Witch's hex bottle applies poison on contact. An Expedition wall trap sends a shot along a fixed axis. Incoming damage ejects a boat rider.",
        "An oriented vent with a 1.5 s warning, an exposed hit box for 3 s and a short crawl between two sockets after the fight. Give every boat ambush a bank within a survivable poison swim."),
    "gargoyle": Entry(
        "Latchstone", "Gallery gargoyle", "1.05 × 1.65 × 1.0",
        "Its folded wings meet in two slate lancets. The hands are also its plinth. A warm horizontal slit shows between the beak and the lower jaw.",
        "When someone passes its pedestal the slit opens bright for 2 s. It comes off the plinth, lands one body length behind that player and fights on the floor. Shooting a shut one from the front only chips stone.",
        "Pass on the inside of the gallery and turn at the slit. Its landing leaves the back of the neck exposed.",
        "Send the front player past while the rear pair faces the statues. Pull the awakened animal inland before sending anyone past the next.",
        "Own rigid perch rig with folded wing and beak hinges. A painted Stone Golem could stand up, but would have neither the lancets nor the perched profile.",
        "2–3 days, including the uncurl and a stone-breaking death.",
        "The Second Shift's Expedition ambush detects a crossing. The Duewarden has a signalled frontal hit.",
        "A visible armoured statue pose, a directional pass trigger and a short landing with a vulnerable recovery."),
    "bruiser": Entry(
        "Bankbreaker", "Winged demon · elite", "1.65 × 2.75 × 1.45",
        "A heavy chest hangs between two wing wrists. One sail opens wide and the other folds back. From the side, the open wrist points across the ledge.",
        "He plants an outside foot for 2 s. A single downstroke drives a strip of air sideways across the path, carrying anyone in it about four nodes. He needs both knuckles on the ground to fold the sail again.",
        "Step behind the raised wrist or put rock at your back. Use the recovery to cross a narrow ledge.",
        "The tank turns the marked strip along the bank. The other three cross behind his folded wing and attack through recovery.",
        "Own heavyweight rig. Independent wing wrists and deep-set arms carry the weight. NPC shoulders with attached fans would keep a narrow, upright human stance.",
        "3–4 days for the four base clips, asymmetrical beat and folded travel pose.",
        "The island dragons spread their wings before a gust that pushes players about six nodes.",
        "A locked sideways strip with a four-node shove and an inland escape lane. Fold the wings on stairs. At 3 nodes this is the tallest ordinary enemy. Four clear nodes let its raised wrist show the shove before it lands."),
    "cantor": Entry(
        "Stillvoice", "Succubus", "0.76 × 2.10 × 0.65",
        "A grave-faced woman in a high coif, twin braids and a floor-length closed coat. Two hollow crescents frame her head. She raises an open palm and mouths the victim's words half a beat early.",
        "Her palm turns pale for 2 s. An unbroken sightline then draws the target up to three nodes toward her and drains one pulse of health. The draw lasts at most 1.5 s. She lowers her hand for 5 s.",
        "Move behind the nearest buttress during the warning. If caught, move sideways into cover. The timed release and a dry catch shelf keep a missed warning survivable.",
        "A companion hits her raised hand's owner to break concentration. Keep the healer a step behind stone and take the open lane during recovery.",
        "Player-derived NPC rig with a closed coat, a coif, braids and crescent polygon parts. Key the hand and the chin. The rigid hem needs a split panel for stairs.",
        "1–2 days beyond the shared NPC skeleton, including a fall clip.",
        "The Kraken pulls a swimmer down. A Bog Witch needs sight to shoot.",
        "A sideways draw with steering, sight, hit and timeout releases, plus one drain pulse. Place the whole three-node draw on dry ground."),
    "imp": Entry(
        "Wickling", "Sulphur imp", "0.68 × 0.78 × 0.65",
        "A match-sized horn curls out of a sulphur bladder. His long ears hang clear of the fuse, and his knuckles almost brush the floor.",
        "In gas he crouches and the fuse burns from tip to root over 2 s. The cloud then flashes in a three-node circle, hurting him and nearby creatures. Out of gas he only scratches.",
        "Draw him away from vapour for one branded coin. For a quicker kill, wait for his crouch and leave the circle.",
        "Lead a pack through one cloud, trigger it with the imp, and leave its far edge clear for the tank. One flash can light one neighbouring pocket.",
        "Small NPC rig with a crouch clip and added ear blades, bladder, tail and fuse. Shorten the stride and keep the bag above the hips. A goblin repaint would lose the fuse silhouette.",
        "1–2 days for proportions, added parts and crouch-to-flash.",
        "An Expedition floor trap shows a ring, then hits players in it. A Mage's Fireball supplies a fire hit.",
        "Gas lights on a fuse or fire hit. At most two pockets flash per ignition, damaging players and mobs. Killing the imp outside gas pays the same coin."),
    "brood": Entry(
        "Cradleback", "Brood mother · vent worm", "1.9 × 2.2 × 2.55",
        "Her back carries six sulphur eggs in hooked ribs. The raised tail is a pale needle visible over the clutch.",
        "She repeats the worm's straight strike. Her own trick is a clutch sent down two of three parallel grooves. The tail points uphill, then two eggs glow and roll for 3 s, cracking into poison at the low ends. The unlit groove stays dry.",
        "Stand where all three heads of the grooves are visible. Walk the unlit groove to hit her shoulder after the clutch.",
        "A spotter calls the clear groove by position. The tank points her mouth away from it. The other two cross through it to the exposed side.",
        "Reuse the new worm chain with a heavier haunch, six rigid pods and a keyed tail. A painted cobra would erase both the cradle and the uphill signal.",
        "1–2 additional days after Suturemaw, including a clutch release and death.",
        "Suturemaw's precedents are the Bog Witch's poison and the straight Expedition wall shot.",
        "Two rolling eggs pick distinct grooves and show their starts together. Pods crack on arrival, poison in place for 4 s and clear on reset."),
    "wardens": Entry(
        "Lintel Wardens", "Paired gargoyles · one encounter", "1.2 × 2.25 × 1.1 each",
        "Each carries half of a pointed arch. One has a pale keystone, its twin an ember one. The stones face each other across the aisle.",
        "The pale stone lights, then an amber seam joins the twins across the aisle. After 2 s it hardens into a damaging lintel for 3 s. Only the twin sending the seam has a soft throat. On the next cast they trade places in the pattern.",
        "Cross at the start of the warning or stay outside the segment. Work down the glowing sender first. The surviving twin loses the lintel and fights like a Latchstone.",
        "Split two to each side before the seam sets. Call the sending stone. Both sides can damage its throat from their own side without crossing the line.",
        "Mirror the new gargoyle rig and attach half arches to its outer wrists. Reuse the crouch and death, add a matched reach into the aisle.",
        "1–2 additional days for both after Latchstone.",
        "The Expedition pack wipe returns surviving and fallen packmates together. Auditor Nemm's floor warning clears on reset.",
        "A paired, alternating sender with a timed damaging segment between two living endpoints. End the segment immediately when either one falls."),
    "matron": Entry(
        "Widow of Echoes", "Matron · succubus", "0.95 × 2.42 × 0.84",
        "Two blank faces on stems rise from a pleated mourning ruff. The central face alone has a mouth. Her high collar and long sleeves follow Stillvoice's dress.",
        "The central hand announces the familiar draw. Her own trick follows it. One side mask turns toward a second aisle, glows for 2 s and casts the same brief draw from that second sightline. The opposite mask stays shut.",
        "Keep a pillar between yourself and the mask that turned. Move round its foot after the first release and attack while she folds the ruff.",
        "The front pair breaks her main concentration. The rear pair watches the masks and calls left or right, then breaks the echo by striking its lit face.",
        "Reuse Stillvoice's NPC derivative with two independently aimed mask bones and a polygon ruff. Give each mask a clear edge beyond her shoulders.",
        "1–2 additional days after Stillvoice, including the turn and fold.",
        "The Kraken's short downward pull and the Bog Witch's sight check are the component precedents.",
        "A second, visibly offset sight origin, a targetable active mask and at most one live draw at a time. A pillar interrupts either line."),
    "collector": Entry(
        "Plumb Collector", "Winged collector · elite", "2.0 × 3.05 × 1.65",
        "A brass weight hangs below the outside wing. A thin pale cord makes a full vertical stroke between the two. Only the collector carries this measuring tool.",
        "His ordinary wingbeat shoves sideways. Between beats he holds the weight still for 2 s over the outer rail beside the highest player. A plumb shadow marks the rail and the landing visible through its open shaft. The falling weight clips the rail and strikes the landing once.",
        "Move one body width out of the shadow, including on a lower floor. Take the stairs inland during his recovery.",
        "One runner takes the upper stair. The other three leave the corresponding column clear below. When the weight hits, close from the dry side.",
        "Reuse Bankbreaker's rig with a brass yard and one keyed plumb on the wrist. Add a straight drop and a hauling recovery.",
        "1–2 additional days after Bankbreaker. Give this wider pair of open sails a dedicated hall.",
        "Auditor Nemm locks a floor spot and the island dragons telegraph a gust.",
        "A strike that projects through one open gallery onto the walkable landing below. Show a shadow on both floors, stop at the first solid cover and separate drop from gust by 4 s."),
    "yokehorn": Entry(
        "Yokehorn", "Orravel · the drover", "3.9 × 4.85 × 2.9",
        "One long ox yoke grows through his brow. It stays level when he walks. Below it hang a heavy muzzle, a bare red belly and a drover's broad axe.",
        "He bows until both horn tips skim the lake, as if to let the payer put a coin between them. His eyes kindle when he sees who brought it. To call the pour he lifts his fist and sights down the haft.",
        "From the approach, look for the space between the horn tip and the blade. The low head shows which way he faces.",
        "Follow the axe head to the intake. On the second receipt he jerks his head up and his own split ring burns across the bare belly.",
        "Own heavy biped. Keep both horns on the skull and key the bowed neck, weighted steps, receiving hand, axe shoulder and exposed gut. The rigid yoke needs one head bone.",
        "4–5 days for the base clips, wade, collection, pour and stagger.",
        "The Duewarden signals a frontal slam. Island dragons change pace at a health threshold.",
        "The shared altar and receipts below. Keep the blade clear of the outside horn through the pour."),
    "candle": Entry(
        "The Last Candle", "Orravel · the vigil", "2.7 × 4.7 × 2.3",
        "A long pale taper has slumped into the shape of a fat demon. Wax hangs from his cheeks. A single flame burns between black horns. He carries his double axe upright like a candle snuffer.",
        "The wick comes through the lava first. He raises a few coins to his face, then sees the living figures behind them. The upright haft tips towards the called intake. The flame holds still through the warning.",
        "The flame marks the altar from the approach. From the dry lip his drooping cheek and counting hand are in reach.",
        "Read the lowering axe from either bank. When the second receipt burns, the flame gutters and its gold reappears as the split ring on his belly.",
        "Own tapering rig with a low centre of mass, a long neck and a single keyed flame mesh. His cheek folds follow the jaw. Key the tilt of the axe apart from the head.",
        "4–6 days for the base clips, rise, count, tilt and guttering stagger.",
        "The Duewarden telegraphs a frontal hit and Auditor Nemm marks a floor position.",
        "The shared encounter below and a shrinking flame silhouette for the stagger. The wick uses a mesh."),
    "hollowhand": Entry(
        "The Hollow Hand", "Orravel · the toll keeper", "3.45 × 3.05 × 2.9",
        "He squats over one heel and holds a hand big enough to take a person. Three fingers curl around open air, high enough to show what he wants while his face is still in shadow. In the other hand his double axe hangs just above the lake.",
        "The open palm comes up for payment. He brings it towards his eyes, sees the living, then sets his thumb against the first finger. The low axe comes up level with his shoulder to call the pour.",
        "Spot the spread fingers from the approach. The head is low enough to meet your eyes when he leans over the lip.",
        "The raised palm stays clear of the axe while the runners change banks. After the second receipt the hand drops open and its light reappears in the brand on his belly.",
        "Own crouched biped with offset haunches. Give the receiving wrist, thumb and three fingers their own pivots. Key the lean onto the forward foot and the other arm's axe lift.",
        "5–6 days for the base clips, wade, count, lift and release.",
        "The island dragons use arena-bound threat and the Duewarden signals a frontal hit.",
        "The common encounter below. The receiving hand has to clear both the blades and the belly at release.")
}

FAMILIES=list(CAST)[:5]
MINIS=list(CAST)[5:9]
BOSSES=list(CAST)[9:]

PHASES = [
    ("Offering", "The empty palm",
     "Offer 20 branded coins at the altar. Isquarre's defeat made his victors immune to the coins. A column rises in the middle of the lake. Orravel steps out to collect, counts, then notices the humanoids. He wades to the north lip as demonic lava covers the narrow approach. Players already waiting on the plateau see his hand close."),
    ("100–70% HP", "Read the pour",
     "The tank holds him at the north lip. He draws the axe back for a 2 s frontal sweep. Between sweeps he turns to the furthest engaged player and aims the whole haft at their bank. The axe head indicates the pour. A ring follows that runner for 4 s, freezes for 2 s, then becomes a temporary lava source. Step across the lip of the ring. Lava flows down the marked course and disappears after 15 s. The raised central stair stays dry."),
    ("70–35% HP", "Burn the receipt",
     "A wax tablet rises in one gutter. As it rises, its matching intake flashes a split ring. He closes his receiving hand and hunches over his bare belly. Incoming damage falls sharply. During this phase the axe points to the flashing intake for 8 s. He then marks the furthest player with the same tracking ring. Lure the pour onto it. Lava follows the cut, melts the tablet and opens his guard for 10 s. Miss and the tablet stays for the next pour. The lake keeps its lava and both shoulders stay reachable."),
    ("35–0% HP", "Make him sign twice",
     "Two receipts rise, west then east. Each gets the same 8 s lead. One runner claims each call by moving furthest away while the other returns along the dry central stair. The second may run before the first stream cools. A correct pair opens his guard and burns his own Tithe-Brand across his belly. The broken ring lasts for the 12 s stagger. Tank and healer hold the lip and cross the stair between sweeps. One runner can do both turns if another player falls."),
    ("Settlement", "The walk out",
     "His hand opens. Personal rewards settle directly and both streams cool. The path reopens on death or wipe. The offering pays for one attempt. A party of The Accord or The Throng can still meet enemies on the far bank on its walk home.")
]
