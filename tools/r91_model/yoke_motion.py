"""The creditor on the three terraces. Each held action has an interior sustain range."""
import struct
from math import sin
from choreography import cycle
from gen_cloak_model import find_node, kid, parse
from mesh import quaternion
from movement import action, pose

# Frame offsets within the named clips. Enter from idle, repeat the interior,
# finish the tail on release. The inner endpoints have the same transform.
SUSTAIN = {"sweep_windup":(4,24),"yoke_lower":(4,24),"count":(4,53),"paid":(4,94)}


def clips(cast=5):
    # The hand can roll the haft independently of the elbow. In guard the
    # crook clears the belly and the two bevels face the approaching group.
    guard = pose(ArmR=(-24,0,-8),Axe=(40,33,-76))
    def keyed(**values):
        return guard | pose(**values)
    def beat(name,cue,keys,still,loop=False):
        return action(name,cue,keys,still,loop)
    def hold(name,cue,target,pulse,end):
        first,last = SUSTAIN[name]
        return beat(name,cue,[(0,guard),(first,target),((first+last)//2,pulse),
                              (last,target),(end,guard)],first)
    climb = keyed(Chest=(22,-12),Head=(17,),ArmR=(-47,0,12),ElbowR=(-20,),
                  ArmL=(-47,-14,-12),LegL=(-48,),KneeL=(57,),HoofL=(-10,),Axe=(8,0,7))
    haul = keyed(Chest=(-13,15),Head=(-9,),ArmL=(-70,0,-13),LegR=(-38,),KneeR=(45,),HoofR=(-9,))
    peer = keyed(Chest=(13,-12),Head=(36,27),ArmL=(-58,-18,8),ElbowL=(-33,),PalmL=(33,-14,))
    flinch = keyed(Chest=(-15,8),Head=(-30,-24),ArmL=(-37,0,52),PalmL=(28,),ArmR=(-24,0,-13))
    backswing = keyed(Chest=(2,-11),Head=(6,23),ArmR=(-29,-18,-56),ElbowR=(-20,),Axe=(34,-45,78),
                     ArmL=(-31,20,19),LegL=(-12,),KneeL=(15,))
    cross = keyed(Chest=(16,49),Head=(-12,-32),ArmR=(-64,49,12),ElbowR=(-13,17),
                  Axe=(-40,45,81),ArmL=(11,-18,24))
    chop = keyed(Chest=(20,15),Head=(-12,-7),ArmR=(-47,20,-11),Axe=(26,27,146))
    point = keyed(Chest=(9,22),Head=(-9,-18),ArmR=(-44,35,-12),ElbowR=(-14,),
                  Axe=(49,-39,50),PalmL=(-18,),Thumb=(-22,))
    rain = keyed(Chest=(-8,6),Head=(-20,),ArmR=(-86,10,7),ElbowR=(-25,),
                 Axe=(51,0,-35),ArmL=(-46,-12,28))
    lower = keyed(Chest=(27,),Head=(21,),ArmR=(13,),ArmL=(17,),Axe=(9,0,8))
    def gait(a,run=False):
        s = sin(a)
        return (lower if run else guard) | pose(
            Hips=(0,0,(4 if run else 6)*s),Chest=((26 if run else 0),8*s,-3*s),
            LegL=(-31*s,),LegR=(31*s,),KneeL=(28*max(s,0),),KneeR=(-28*min(s,0),),
            HoofL=(-14*max(s,0),),HoofR=(14*min(s,0),),Head=(17 if run else -2*s,-6*s))
    dizzy = keyed(Chest=(-9,-19,18),Head=(12,28,-19),ArmL=(-34,0,38),KneeR=(25,),LegR=(-18,))
    open_hand = keyed(Head=(18,21),Chest=(2,-6),ArmL=(-53,-14,12),ElbowL=(-25,),PalmL=(42,),
                      Index=(-24,),Outer=(-15,),Thumb=(-26,))
    counted = open_hand | pose(Index=(51,),Outer=(26,),Thumb=(13,),Head=(11,24))
    fist = open_hand | pose(Index=(85,),Outer=(79,),Thumb=(49,),ElbowL=(-51,),Chest=(9,-13))
    paid = keyed(Chest=(-12,),Head=(-60,),ArmL=(-25,0,56),ArmR=(-18,0,-42),
                 PalmL=(22,),Axe=(40,-15,47))
    sink = keyed(Chest=(23,-28),Head=(16,-14),KneeR=(35,),KneeL=(38,),
                 LegL=(-32,),LegR=(-28,),ArmR=(-30,),PalmL=(-14,))
    breach = keyed(Chest=(-22,),Head=(-22,),ArmR=(-125,-12,-12),ElbowR=(-28,),Axe=(9,0,-20),
                   LegL=(-42,),KneeL=(49,),ArmL=(-67,0,25))
    slam = keyed(Chest=(38,18),Head=(-12,-12),ArmR=(-32,32,8),Axe=(27,21,79),
                 LegR=(-29,),KneeR=(43,),ArmL=(-42,0,26))
    wide = keyed(Chest=(-9,),Head=(-34,),ArmL=(-34,0,64),ArmR=(-38,0,-59),Axe=(19,-30,71))
    stamp = wide | pose(Chest=(17,),Head=(22,),LegL=(-30,),KneeL=(38,),HoofL=(-18,))
    fallen = keyed(Hips=(-83,0,12),Chest=(-11,),Head=(-17,),ArmL=(-10,0,49),ArmR=(10,0,-30))
    result = [
        cycle("stand","The belly breathes behind the level yoke. The axe rests diagonally across his guard.",40,
              lambda a:guard | pose(Chest=(-2*sin(a),),Head=(2*sin(a),3*sin(a))),0),
        cycle("walk","The weight rolls from one cloven hoof to the other.",32,gait,8),
        beat("rise","He hooks the axe up the lava column and climbs, one hoof after the other. Move the actor onto the landing.",
             [(0,sink),(10,climb),(21,haul),(32,climb),(46,haul),(60,guard)],21),
        beat("surprised","He searches his palm for the coins, sees the group and recoils.",
             [(0,guard),(12,peer),(30,peer),(36,flinch),(46,flinch),(60,guard)],36),
        beat("swing","One short chop ahead of the bearing hoof.",[(0,guard),(4,backswing),(7,chop),(10,chop),(16,guard)],7),
        hold("sweep_windup","Both blades draw far back at shoulder height. The forward arc is coming.",backswing,
             backswing|pose(Head=(9,35)),30),
        beat("sweep","The double axe crosses the body in a broad, low arc.",
             [(0,backswing),(3,chop),(6,cross),(8,cross),(12,guard)],6),
        beat("point","He sights along the haft and marks the carrier of the pour.",[(0,guard),(4,point),(14,point),(20,guard)],4),
        beat("pour","His elbow lifts and the axe drops like a sluice gate as the marked lava falls.",
             [(0,guard),(3,rain),(6,chop),(9,chop),(16,guard)],6),
        hold("yoke_lower","The muzzle folds under the heavy yoke aimed along the charge line.",lower,
             lower|pose(Head=(24,)),30),
        cycle("yoke_run","Head down, the cloven hooves cut the furrow under the charging body.",16,lambda a:gait(a,True),4),
        beat("yoke_stagger","One hoof skids as the head swings past the shoulder. The charge is spent.",
             [(0,lower),(5,dizzy),(10,dizzy|pose(Head=(-5,-32,23))),(19,dizzy),(30,guard)],5),
        beat("count","His open hand counts individual debts. The thumb and two fingers close in sequence.",
             [(0,guard),(4,open_hand),(16,open_hand|pose(Index=(52,))),(30,counted),
              (42,counted|pose(Thumb=(46,))),(53,open_hand),(60,guard)],30),
        beat("collect","He closes the receiving fist against his chest as the collection lands.",
             [(0,open_hand),(3,fist),(6,fist),(12,guard)],3),
        hold("paid","The yoke tips back, both hands spread and the lit brand faces the group for the payment window.",
             paid,paid|pose(Head=(-65,),Chest=(-15,)),100),
        beat("wade","He turns into the lake, bends his knees and braces the axe to go under.",
             [(0,guard),(9,haul),(22,sink),(33,sink),(40,guard)],22),
        beat("breach","The horns break the surface, then the whole axe comes down onto the rim.",
             [(0,sink),(6,breach),(11,breach),(14,slam),(19,slam),(30,guard)],14),
        beat("foreclose","Both arms spread over the plateau. A hoof stamps the order for the lake to rise.",
             [(0,guard),(7,wide),(16,stamp),(20,wide|pose(Chest=(15,),Head=(13,))),(30,wide),(40,guard)],20),
        beat("sink","He turns from the empty plateau with the fist closed and disappears into the pool.",
             [(0,guard),(15,fist),(33,sink),(50,sink),(60,guard)],33),
        beat("die","The horn span and the iron fall backward together and stay on the ground.",
             [(0,guard),(10,flinch),(21,fallen),(44,fallen)],21)]

    # Each wing follows the chest between these beats. A positive angle
    # lifts the left wing; mirrored rotation gives the right its little beat.
    wing_beats = {
        "rise": [0,-15,16,-14,9,0],
        "surprised": [0,0,-10,24,-19,0],
        "paid": [0,17,-8,17,0],
        "foreclose": [0,18,-20,16,-13,0],
        "die": [0,19,-37,-37],
    }
    for clip in result:
        if cast < 5 and clip.name in wing_beats:
            clip.keys = [(f, p | pose(WingL=(0,angle*.72,angle), WingR=(0,-angle*.72,-angle)))
                         for (f,p),angle in zip(clip.keys,wing_beats[clip.name],strict=True)]
        if cast >= 4 and clip.name in ("breach", "die"):
            if clip.name == "breach":
                # Turn the little webs aft as the axe arcs behind the back.
                tuck = (0,30,15) if cast == 5 else (0,0,-80)
                wing = [(0,0,0),tuck,tuck,(0,0,0),(0,0,0),(0,0,0)]
            else:
                # Fold flat before his weight settles on the upper back.
                folded = (-40,-70,70) if cast == 5 else (-20,-34,35)
                wing = [(0,0,0),(0,19*.72,19),folded,folded]
            clip.keys = [(f,p | pose(WingL=(x,y,z),WingR=(x,-y,-z)))
                         for (f,p),(x,y,z) in zip(clip.keys,wing,strict=True)]
    return result


def flutter(data, clips):
    """Key the wing beats on their own clock over the four body gestures."""
    tree = parse(data, 0, len(data))
    # Frame offsets of the two little upstrokes. At 20 fps the rebounds
    # are only a tenth of a second apart from the adjacent downstrokes.
    peaks = {"rise": 21, "surprised": 36, "paid": 49, "foreclose": 16}
    beats = [(-4, 0), (-2, -9), (0, 24), (2, -13), (4, 19), (6, -8), (8, 0)]
    for name, sign in (("WingL", 1), ("WingR", -1)):
        keys = kid(find_node(tree, name), "KEYS")
        assert struct.unpack_from("<i", keys.raw)[0] == 7
        track = {row[0]:row[1:] for row in struct.iter_unpack("<i10f", keys.raw[4:])}
        rest = track[1]
        first = 1  # B3D frame numbers start at one.
        for clip in clips:
            last = first + clip.length - 1
            if clip.name in peaks:
                for frame in range(first, last + 1):
                    track.pop(frame, None)
                track[first] = track[last] = rest
                for offset, angle in beats:
                    # Lift and open the wrist, then snap back behind the ribs.
                    w,x,y,z = quaternion((angle*.38, -sign*angle*.64, sign*angle*.58))
                    track[first + peaks[clip.name] + offset] = (*rest[:6], w,x,-y,-z)
            first = last + 1
        keys.raw = keys.raw[:4] + b"".join(struct.pack("<i10f", f, *track[f]) for f in sorted(track))
    return tree[0].encode()
