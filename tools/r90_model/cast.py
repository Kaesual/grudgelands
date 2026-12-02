"""The picked collision dimensions, facing and names of the shipped media."""
from dataclasses import dataclass

from choreography import imp_clips, worm_clips


@dataclass(frozen=True)
class Creature:
    key: str
    name: str
    id: str
    kind: str
    size: tuple
    distance: int
    binding_note: str

    @property
    def stem(self):
        return "grug_mobs_"+self.id

    @property
    def collision(self):
        w,h,d = self.size
        return (-w/2,0,-d/2,w/2,h,d/2)

    def clips(self):
        return imp_clips() if self.key == "imp" else worm_clips(self.key == "brood")


CAST = (
    Creature("worm","Suturemaw","nether_worm","Vent worm",(1.1,1.45,1.6),6,
             "The bedded heel carries a torn rim. Only the upper throat, crown and three chisels move."),
    Creature("imp","Wickling","nether_imp","Sulphur imp",(.68,.78,.65),4,
             "A fitted skeleton puts the joints in the picked crouch. The fuse contracts along its bent stem as it burns."),
    Creature("brood","Cradleback","nether_worm_boss","Brood mother",(1.9,2.2,2.55),9,
             "The front pair of eggs lift out of their hooks and transfer to the rolling eggs. Two tail joints let the needle signal uphill."),
)
