from dataclasses import dataclass
from functools import partial

from choreography import imp_clips
from creditor91 import bailiff, body
from yoke_motion import clips as creditor_clips
from armatures import latch, breaker, voice
from movement import (latch_clips, breaker_clips, voice_clips, collector_clips,
                      warden_clips, widow_clips)


@dataclass
class Entry:
    name: str
    suffix: str
    pick: str
    pigment: str
    size: tuple
    selection: tuple
    bind: object
    motion: object
    note: str

    @property
    def stem(self):
        return "grug_mobs_nether_"+self.suffix

    @property
    def collision(self):
        w,h,d = self.size
        return (-w/2,0,-d/2,w/2,h,d/2)


CAST = [
    Entry("Latchstone","gargoyle","gargoyle","slate",(1.05,1.65,1),(-.83,0,-.58,.83,2.1,.85),
          latch,latch_clips,"Perched wrists, tucked hocks, beak and slate lancets follow the pick. Cool slate replaces copper edging and lit eyes so the perch can pass for dead stone. A recessed mouth slit takes the optional faint coal colour."),
    Entry("Bankbreaker","demon","bruiser","umber",(1.65,2.75,1.45),(-1.22,0,-.55,1.22,2.9,.65),
          breaker,breaker_clips,"A single ribcage carries the sternum into the armpits and the shoulder blades into the back. Warm planes pick out the chest shelf, abdomen, deltoids, arms and thighs. The shoulder blades slope into the spine. His brow drops sharply at the nose and a lifted lip bares two short canines. The unequal sails frame the turn and the hip guard is dark leather."),
    Entry("Stillvoice","succubus","cantor","mourning",(.76,2.1,.65),(-.64,0,-.37,.64,2.35,.52),
          voice,voice_clips,"The pale face, braids, hollow crescents and closed coat keep their shapes. Black mulberry deepens the plum cloth and smoked silver replaces the bright trim. A fitted rig bends the continuous hem for her step."),
]


for sign,finish,metal in [(1,"pale","pale limestone"),(-1,"ember","dull ember")]:
    CAST.append(Entry("Lintel Warden · "+finish,"gargoyle_boss_"+finish,"wardens","slate",
        (1.2,2.25,1.1),(-1.08,0,-.7,1.08,2.8,1.0),partial(latch,sign),partial(warden_clips,sign),
        f"The paired pick separates into two rigs for independent facing. This half arch rises over the {'L' if sign==1 else 'R'} wing. The {metal} keystone survives the shift from copper-edged masonry to cold slate. Read the arch side from either end of the aisle."))
CAST.extend([
    Entry("Widow of Echoes","succubus_boss","matron","mourning",(.95,2.42,.84),(-1.23,0,-.51,1.23,2.85,.53),
          partial(voice,True),widow_clips,"Both blank masks retain their long stems, pleated ruff and independent sightlines. Her enclosed mourning coat keeps the Stillvoice's mulberry, with ash-pale porcelain in place of warm ivory. The ruff folds and each mask can turn alone."),
    Entry("Plumb Collector","demon_boss","collector","umber",(2,3.05,1.65),(-1.67,0,-.86,1.67,3.5,.87),
          partial(breaker,True),collector_clips,"Both sails stay open at rest. The yard, pale cord and pointed brass plumb keep their shapes. His umber hide follows the same chest shelf, shoulder blades and long limb muscles as the Bankbreaker. Pale amber eyes narrow towards the nose above a crooked snarl. A dark leather hip guard leaves the hanging brass as the brightest large shape below his hands."),
])

CAST.extend([
    Entry("Yokehorn","boss","yokehorn","oxblood",(3,4.85,2.9),(-2.78,0,-1.34,2.78,5.2,2.08),
          body,creditor_clips,"The 5.5-node study is fitted to 5.2 nodes at the horn tips for the 26-node plateau and its two terrace rises. The picked ox yoke, muzzle, broad belly, cloven feet and double axe retain their profiles. The red hide deepens to oxblood, with a continuous rubbed belly and a cool steel bevel. The picked payment brand stays on the gut as an old scar and catches fire when paid. The haft turns in the grip for the battle guard. The origin lies between his hooves. Two short wing arms rise between the shoulder blades. In guard their roots sit at (±0.446, 3.593, −1.066) in object-local nodes. The chestnut leather reaches from the oxblood arm to three swept fingertips. Rubbed folds follow the fingers, with fine red veins branching from the wrist on both skins. The pair spans 2.71 nodes inside the 4.22-node shoulder width, with the crowns at 4.51 nodes. Two quick beats accompany the climb, recoil, payment and enrage. The wings tuck aft as the axe goes overhead and fold against his back for the death hold."),
    Entry("Bailiff","bailiff","imp","bailiff",(.68,.78,.65),(-.5,0,-.45,.5,1,.6),
          bailiff,imp_clips,"The Wickling supplies the entire body and every clip. Blood-red hide replaces sulphur yellow, with a tarnished chain of stamped coins around the sac. His inherited face, fuse, hands and tail keep their outlines. The shelf arrival uses placement and the ordinary walk."),
])
