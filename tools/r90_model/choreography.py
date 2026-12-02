"""Local joint poses. Angles are right-handed degrees in the picked sculpt's axes."""
from dataclasses import dataclass
from math import cos, pi, sin

FPS = 20


@dataclass(frozen=True)
class JointPose:
    rot: tuple = (0, 0, 0)
    shift: tuple = (0, 0, 0)
    scale: float = 1


@dataclass
class Clip:
    name: str
    cue: str
    keys: list  # relative engine frame, joint poses
    still: int
    loop: bool = False
    ground_bones: tuple = ()  # Restrict floor contact to vertices carried by these bones.

    @property
    def length(self):
        return self.keys[-1][0] + 1


def joint(x=0, y=0, z=0, *, shift=(0, 0, 0), scale=1):
    return JointPose((x, y, z), shift, scale)


def cycle(name, cue, frames, make, still):
    return Clip(name, cue, [(f, make(2*pi*f/frames)) for f in range(0, frames+1, frames//8)],
                still, True)


def spine(pitch, yaw=(0,)*5, roll=(0,)*5):
    return {name: joint(x,y,z) for name,x,y,z in zip(
        ("Heel","Haunch","Gullet","Neck","Crown"), pitch, yaw, roll)}


def teeth(degrees):
    # Three alternately spaced teeth hinge outwards around the mouth.
    return {"Chisel"+str(i): joint(-degrees*cos(i*pi/3), degrees*sin(i*pi/3))
            for i in (0,2,4)}


def worm_clips(brood):
    def breathe(a):
        s = sin(a)
        pose = spine((0, 0, -2*s, 3*s, 1.5*s), (0, 0, s, 2*s, 2*s))
        if brood:
            pose["Needle"] = joint(-3*s, 0, 2*s)
        return pose

    # All movement originates above the bedded heel. The firing socket
    # extends level with the upper neck, even on a downward-facing step.
    cock = spine((0, 0, -14, -18, 22)) | teeth(24)
    tap = spine((0, 0, -11, -13, 20)) | teeth(-8)
    strike = spine((0, 0, 15, 21, -44)) | teeth(18)
    bow = spine((0, 0, 21, 32, -18)) | teeth(-5)
    heave = spine((0, 0, 18, 32, -20), (0, 0, 2, -3, 0)) | teeth(-5)
    fold = spine((0, 0, 30, 26, -14), roll=(0, 0, 22, 29, 22))

    clips = [
        cycle("stand", "The throat breathes and the crown sways above the fixed root.", 40, breathe, 0),
        cycle("walk", "A short rooted sway for locomotion fallbacks.", 24, breathe, 6),
        Clip("emerge", "The folded neck rises out of the throat of the vent.",
             [(0,fold),(7,fold),(20,cock),(28,{})], 7),
        Clip("vent_warn", "The chisels fan out, tap and settle.",
             [(0,{}),(6,cock),(10,tap),(15,cock),(19,tap),(24,cock),(30,{})], 15),
        Clip("attack", "The jaws thrust forward and the neck draws back upright.",
             [(0,{}),(3,strike),(6,strike),(9,spine((0,0,8,10,-23))),(12,{})], 6),
        Clip("stuck", "The neck strains, then draws the jaw upright.",
             [(0,{}),(7,bow),(18,heave),(30,bow),(42,heave),(51,bow),(60,{})], 18, True),
        Clip("die", "The crown twists into a low hook, then draws back into line.",
             [(0,{}),(7,fold),(17,fold),(26,{})], 13)
    ]
    if brood:
        flag = spine((0,0,12,14,-24)) | {
            "Tail":joint(6), "Needle":joint(-57),
            "EggL":joint(0,0,10,shift=(-.07,.21,0)), "EggR":joint(0,0,-10,shift=(.07,.21,0))}
        cast = spine((0,0,16,15,-31)) | {
            "Tail":joint(-43), "Needle":joint(-22),
            "EggL":joint(shift=(-.24,.32,.21)), "EggR":joint(shift=(.24,.32,.21))}
        transferred = {n:joint(shift=(s*.24,.32,.21),scale=.001) for n,s in (("EggL",-1),("EggR",1))}
        empty = {n:joint(scale=.001) for n in transferred}
        flank = spine((0,0,15,4,-26),(0,0,-10,-16,-12),(0,0,27,32,-21)) | {
            "Tail":joint(-48,0,9), "Needle":joint(-11)}
        clips[-1:-1] = [
            Clip("clutch_warn", "The needle lifts early over the egg rack, then lowers.",
                 [(0,{}),(4,flag),(15,flag),(24,{})], 9),
            Clip("clutch_release", "The needle flicks back. Two eggs clear their hooks together.",
                 [(0,{}),(7,cast),(8,cast | transferred),(12,empty),(18,{})], 7),
            Clip("shoulder_open", "The neck turns aside, baring the shoulder before it rights itself.",
                 [(0,{}),(5,flank),(45,flank),(56,{})], 24)]
    return clips


def imp_clips():
    def idle(a):
        return {"Chest":joint(3*sin(a)), "Head":joint(-4*sin(a),5*sin(a)), "Sac":joint(-5*sin(a)),
                "Tail":joint(0,12*sin(a)), "EarL":joint(0,0,4*sin(a)), "EarR":joint(0,0,-4*sin(a))}

    def stride(a):
        p = {"Chest":joint(6,8*sin(a)), "Head":joint(-7,-7*sin(a)), "Sac":joint(-6*cos(2*a)),
             "Tail":joint(8*cos(2*a),20*sin(a))}
        for side, lead in (("L",1),("R",-1)):
            s = lead*sin(a)
            p.update({ "Thigh"+side:joint(32*s), "Shin"+side:joint(-24*max(0,s)),
                       "Arm"+side:joint(-28*s), "Forearm"+side:joint(12*s),
                       "Ear"+side:joint(0,0,lead*6*cos(2*a))})
        return p

    rake = {"Chest":joint(-10,-22), "ArmL":joint(-71,-6,-22), "ForearmL":joint(-12,-13,-20),
            "Head":joint(4,21), "Tail":joint(-12,32)}
    scratch = {"Chest":joint(16,18), "ArmL":joint(-56,5,-26), "ForearmL":joint(-27,18,-26),
               "ArmR":joint(22), "Head":joint(-12,-23), "Tail":joint(15,-24)}
    # Both knees fold and the ears splay over the wrists. The raised bladder
    # and shrinking wick remain visible over the head in the crouch.
    crouch = {"Chest":joint(43), "Head":joint(-23), "Sac":joint(-52,0,-12),
              "ArmL":joint(-32,0,-32), "ArmR":joint(-32,0,32),
              "ForearmL":joint(-18,0,-26), "ForearmR":joint(-18,0,26),
              "ThighL":joint(-43), "ThighR":joint(-43), "ShinL":joint(73), "ShinR":joint(73),
              "EarL":joint(0,0,34), "EarR":joint(0,0,-34), "Tail":joint(37,28)}
    cold = joint(scale=.035)
    spent = crouch | {"Fuse":cold}
    jolt = {"Chest":joint(-26), "Head":joint(-16), "Sac":joint(16), "Fuse":cold,
            "ArmL":joint(-14,-16,-49), "ArmR":joint(-14,16,49),
            "ForearmL":joint(-20,0,-28), "ForearmR":joint(-20,0,28),
            "EarL":joint(0,0,-25), "EarR":joint(0,0,25), "Tail":joint(-28)}
    fallen = {"Hips":joint(20,0,81),"Chest":joint(18), "Head":joint(-17,-8),
              "ArmL":joint(36,0,33), "ArmR":joint(-38,0,21), "Tail":joint(27,33),
              "ThighR":joint(24), "ShinL":joint(35), "Fuse":joint(-28)}
    return [
        cycle("stand","The bladder rocks above the crouched runner and the ears twitch.",40,idle,0),
        cycle("walk","Short alternating strides swing the low knuckles and counterbalance the sac.",16,stride,4),
        Clip("attack","Outside gas one arm lifts, then rakes across the front.",
             [(0,{}),(5,rake),(7,rake),(10,scratch),(15,scratch),(20,{})], 10),
        Clip("fuse_warn","Both knees fold, the ears fan and the bladder tips up. The fuse burns to its root over two seconds. Leave the cloud.",
             [(0,{}),(8,crouch | {"Fuse":joint(scale=.8)}),(36,crouch | {"Fuse":joint(scale=.10)}),(40,spent)], 24),
        Clip("flash","The spent imp recoils from the flash with both arms wide, then regains its footing.",
             [(0,spent),(3,jolt),(7,jolt),(16,{})], 3),
        Clip("die","The legs give way, the sac lands on its side and the tail folds in.",
             [(0,{}),(6,crouch),(10,{"Hips":joint(0,0,43)}),(16,fallen),(22,fallen)], 22)
    ]
