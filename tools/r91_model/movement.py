"""Combat beats at twenty frames per second. +Z faces the victim."""
from math import sin
from choreography import Clip, cycle, joint


def pose(**rotations):
    return {bone:joint(*angles) for bone,angles in rotations.items()}


def action(name, cue, keys, still, loop=False):
    return Clip(name,cue,keys,still,loop)


def rest():
    return cycle("stand","Breath lifts the chest. The face follows the aisle.",40,
                 lambda a: pose(Chest=(-2*sin(a),),Head=(2*sin(a),3*sin(a))),10)


def stride(short=False):
    def step(a):
        s = sin(a)
        return pose(LegR=(24*s,),LegL=(-24*s,),KneeR=(-15*max(s,0),),
                    KneeL=(15*min(s,0),),ArmR=(-14*s,),ArmL=(14*s,),
                    Chest=(3,4*s,3*s))
    return cycle("walk","Hind feet trade the load while the low arms counter-swing.",
                 16 if short else 24,step,4 if short else 6)


def latch_clips(warden=0):
    watch = pose(Head=(-18,15), Jaw=(18,), WingL=(0,0,-12), WingR=(0,0,12))
    spring = pose(Chest=(18,),Head=(-22,),ArmR=(-58,-12),ArmL=(-58,12),
                  ElbowL=(-12,),ElbowR=(-12,),LegL=(34,),LegR=(29,),
                  WingL=(0,0,-24),WingR=(0,0,24))
    catch = pose(Chest=(23,), Head=(14,),LegL=(-20,),LegR=(-20,),
                 ElbowL=(-30,),ElbowR=(-30,),WingL=(0,0,-15),WingR=(0,0,15))
    rake = pose(Chest=(8,-17),ArmR=(-78,12,8),ElbowR=(-14,),Jaw=(26,),Head=(-13,-10))
    fallen = pose(Hips=(0,0,68),Head=(28,),WingR=(0,0,32),ArmL=(-27,))
    return [rest(),stride(True),
            action("attack","A talon scythes forward below the open beak.",[(0,{}),(3,rake),(5,rake),(11,{})],3),
            action("die","The outer lancet hits stone and the beak folds against it.",[(0,{}),(9,fallen),(17,fallen)],12),
            action("perch","Stone. The wrists bear weight and the mouth stays shut.",[(0,{}),(1,{})],0,True),
            action("wake","The beak opens and the stone lancets separate.",[(0,{}),(3,watch),(6,watch)],3),
            action("leap","Both wrists leave the pedestal and reach behind the passer. Move the origin along the leap.",[(0,watch),(3,spring),(8,spring)],3),
            action("land","The wrists catch the floor. The lowered head exposes the nape.",[(0,spring),(3,catch),(7,catch),(13,{})],3),
            action("petrify","The head tucks and both lancets settle into their masonry outline.",[(0,watch),(7,{}),(12,{})],0)]


def breaker_death(original):
    cue = "His knees fail and the sails crumple behind him."
    if original:  # The first three casts in the archived appearance study.
        dead = pose(Hips=(-72,0,12),WingR=(0,-46,),WingL=(0,31,),Head=(22,),ArmR=(-35,))
        return action("die",cue,[(0,{}),(11,dead),(19,dead)],13)

    buckle = pose(Hips=(-12,), Chest=(5,), Head=(9,), LegR=(-20,), LegL=(-14,),
                  KneeR=(35,), KneeL=(27,), ArmR=(-9,0,-12), ArmL=(-6,0,10))
    dead = pose(Hips=(-72,0,1.5), Chest=(-16,), WingR=(0,-46,), WingL=(0,31,),
                ArmR=(35,0,-34), PalmR=(-14,), ArmL=(38,0,23),
                LegR=(-19,0,-12), KneeR=(28,), LegL=(-12.5,0,17), KneeL=(22,))
    # The neck settles between the shoulders as the back of the skull lands.
    dead["Head"] = joint(-12,4,10,shift=(0,0,-.216))
    contact = dead | pose(Hips=(-68,0,2), Chest=(-14,))
    return Clip("die", cue, [(0,{}),(3,buckle),(9,contact),(11,dead),(19,dead)], 13,
                ground_bones=("KneeR","KneeL","Hips","Chest"))


def breaker_clips(original=False):
    cock = pose(Chest=(8,12),Head=(-10,-12),WingR=(0,-16,-30),WristR=(0,-14,-8),
                ArmL=(-21,),LegR=(15,))
    gust = pose(Chest=(18,-18),Head=(-18,18),WingR=(0,36,31),WristR=(0,19,12),
                ArmR=(-30,),ElbowR=(-34,),WingL=(0,8,-14))
    tuck = pose(Chest=(22,),Head=(-18,),WingR=(0,-62,),WingL=(0,22,),ArmR=(12,),ArmL=(12,))
    def run(a):
        s = sin(a)
        return tuck | pose(LegR=(34*s,),LegL=(-34*s,),KneeR=(-21*max(s,0),),KneeL=(21*min(s,0),))
    land = pose(Chest=(26,),ArmR=(-27,),ArmL=(-27,),Head=(-26,),LegR=(-26,),LegL=(-26,),
                KneeR=(32,),KneeL=(32,),WingR=(0,-18,-20),WingL=(0,18,20))
    swipe = pose(Chest=(6,-23),ArmL=(-64,-25,-14),ElbowL=(-22,),Head=(-8,22))
    walk = stride()
    walk.keys = [(f,p|pose(WingR=(0,-62),WingL=(0,22))) for f,p in walk.keys]
    walk.cue = "The open sail folds aft for the bridge or stair. The knuckles swing on the stride."
    return [rest(),walk,
            action("attack","The inside fist hooks across the breastbone.",[(0,{}),(3,swipe),(5,swipe),(12,{})],3),
            breaker_death(original),
            action("charge_start","Wings tuck and the chin drops behind one shoulder.",[(0,{}),(3,tuck),(6,tuck)],3),
            cycle("charge","He drives through the lane with both sails swept back.",16,run,4),
            action("gust","The outside wrist rises then snaps across the ledge. Apply the push on the marked frame.",[(0,{}),(3,cock),(4,gust),(6,gust),(15,{})],4),
            action("land","Both knuckles brace on landing and his head rises between the wrists.",[(0,cock),(3,land),(7,land),(15,{})],3)]


def voice_clips():
    draw = pose(ArmL=(-46,8,15),ElbowL=(24,),PalmL=(35,-10),Head=(-7,-14),ArmR=(9,0,-10))
    pull = draw | pose(ElbowL=(-25,),PalmL=(24,-5),Chest=(-5,),Head=(3,-10))
    release = pose(ArmL=(12,0,48),ElbowL=(21,),Chest=(-17,24),Head=(-10,20))
    drain = pose(ArmL=(-43,0,19),ArmR=(-43,0,-19),ElbowL=(-41,-20),ElbowR=(-41,20),
                 Head=(17,),Chest=(8,))
    cut = pose(ArmR=(-67,14,-10),ElbowR=(-21,),Head=(-5,16),Chest=(9,-13))
    fall = pose(Hips=(0,0,-76),Chest=(18,),Head=(18,),ArmL=(-30,),ArmR=(18,))
    def walk(a):
        s = sin(a)
        return pose(HemL=(14*s,),HemR=(-14*s,),Chest=(0,3*s,2*s),Head=(0,-2*s),
                    ArmR=(8*s,),ArmL=(-8*s,))
    return [rest(),cycle("walk","The closed hem parts in profile around alternating steps.",32,walk,8),
            action("attack","A sleeve lashes forward past her cheek.",[(0,{}),(3,cut),(9,{})],3),
            action("die","The coif tips sideways. The coat folds under her as she falls.",[(0,{}),(12,fall),(20,fall)],15),
            action("draw","One palm rises toward the victim. Begin the pull as it opens.",[(0,{}),(3,draw),(5,draw)],3),
            action("draw_hold","The raised palm draws inward, then extends again. Keep the victim in front of this hand.",
                   [(0,draw),(12,pull),(24,draw)],12,True),
            action("release","The wrist flies outward as the sightline or concentration breaks.",[(0,draw),(2,release),(4,release),(11,{})],2),
            action("drain","Both sleeves close toward her mouth on the life pulse.",[(0,draw),(4,drain),(7,drain),(13,draw)],4)]


def warden_clips(mirror):
    clips = latch_clips(mirror)
    side = "L" if mirror==1 else "R"
    axis = 1 if mirror==1 else -1
    reach = {"Wing"+side:joint(0,axis*14,-axis*34),
             "Arm"+side:joint(-57,axis*22,-axis*20),
             "Elbow"+side:joint(-21), "Head":joint(-25,-axis*18),"Jaw":joint(25)}
    brace = {"Wing"+side:joint(0,-axis*15,-axis*11),
             "Arm"+side:joint(-25,0,-axis*24),"Head":joint(13,axis*24)}
    breath = reach | {"Jaw":joint(31),"Chest":joint(-4)}
    catch = brace | {"Chest":joint(4,0,-axis*4)}
    return clips + [
        action("seam_send","The arch reaches across the aisle and the beak lifts, exposing the sender's throat.",
               [(0,reach),(9,breath),(18,reach)],9,True),
        action("seam_receive","The other arch braces low. The chin covers the receiving keystone.",
               [(0,brace),(9,catch),(18,brace)],9,True),
        action("seam_break","The arch kicks back when the line breaks. Return to the ground fight.",
               [(0,reach),(3,{"Wing"+side:joint(0,axis*24,axis*17),"Head":joint(17)}),(12,{})],3)]


def widow_clips():
    clips = voice_clips()
    for s,side in [(-1,"R"),(1,"L")]:
        opened = {"Ruff"+side:joint(0,s*24,-s*27),"Mask"+side:joint(-8,s*46,s*9),
                  "Arm"+side:joint(-40,s*24,-s*19),"Head":joint(7,-s*12)}
        taking = opened | {"Mask"+side:joint(12,s*54,s*18),"Chest":joint(5,s*6)}
        clips.append(action("echo_"+side.lower(),"The "+side+" mask swings outside the ruff and turns toward its own aisle. Cast the echo from its eye.",
                            [(0,opened),(9,taking),(18,opened)],9,True))
    closed = pose(RuffL=(0,35,23),RuffR=(0,-35,-23),MaskL=(25,-28),MaskR=(25,28),Head=(17,))
    return clips + [action("fold","Both masks turn inward and the pleats fold against her back during recovery.",
                           [(0,{}),(4,closed),(11,closed),(20,{})],6)]


def collector_clips(original=False):
    def weight(y):
        return {"Plumb":joint(shift=(0,y,0))}
    sight = pose(Head=(18,-27),WingR=(0,-14,-13),WingL=(0,6,9)) | weight(.42)
    suspended = sight | pose(Head=(15,-31))
    falling = pose(Head=(29,-32),WingR=(0,-14,-13)) | weight(-2.8)
    haul = pose(Head=(-10,-20),WingR=(0,-15,-24),WingL=(0,9,13)) | weight(-1.3)
    return breaker_clips(original)+[
        action("plumb_mark","The weight hangs short and motionless over the open shaft. Place both shadows on its axis.",
               [(0,sight),(10,suspended),(20,sight)],10,True),
        action("plumb_drop","The line pays out vertically through the upper rail. The weight reaches the lower landing on the beat.",
               [(0,sight),(2,sight),(5,falling),(8,falling)],5),
        action("plumb_haul","The sails counterbalance the load as the cord draws back to the yard.",
               [(0,falling),(8,haul),(16,sight),(22,{})],8)]
