"""Pose scores. Joint offsets use nodes, angles use degrees about local X/Y/Z."""
from math import cos, pi, sin

FLINT = ("mantle","mill")
NEMM = ("ledger","sexton")
BASIC = ("Stand","Walk","Attack","Die")
SKILLS = {
    "mantle": ("Stamp","Curl","Roll","Dazed"),
    "mill": ("Stamp","Curl","Roll","Dazed"),
    "ledger": ("Marked spot","Shift change","Wage brand"),
    "sexton": ("Marked spot","Shift change","Wage brand"),
    "die": ("Die strike","Press call","Dues"),
    "balance": ("Die strike","Press call","Dues"),
}
FPS = 18
READING_PITCH = 30
LENGTHS = {"Stand":28,"Walk":20,"Attack":16,"Die":20,"Curl":18,"Roll":25,"Dazed":28}


def ranges(key):
    clips = {}
    frame = 0
    for name in BASIC + SKILLS[key]:
        length = LENGTHS.get(name,22)
        clips[name] = (frame,frame+length-1)
        frame += length
    return clips


def smooth(t):
    t = min(1,max(0,t))
    return t*t*(3-2*t)


def flint_curl(key):
    wheel = key=="mill"
    fold = {"Snout": (46,0,0,0,.17,-.64)}
    for f,end in [(1,"Fore"),(-1,"Hind")]:
        for s,side in [(-1,"L"),(1,"R")]:
            fold[end+side] = (f*62,0,0,-s*.09,.30,-f*.21)
    if not wheel:
        fold["Snout"] = (46,0,0,0,.54,-1.00)
        fold["RearScale"] = (-32,0,0,0,0,0)
        fold["ForeScale"] = (32,0,0,0,0,0)
        fold["Tail"] = (-66,0,0,0,.47,.32)
    fold["Body"] = (0,0,0,0,-.26 if wheel else -.095,0)
    return fold


def windup(key,clip):
    if key in FLINT:
        if clip == "Stamp":
            return {"Body":(-30,0,0,0,.27,0),"ForeR":(-70,0,28,0,.03,0),
                    "ForeL":(-45,0,-15,0,0,0),"Snout":(-17,0,0,0,0,0)}
        return flint_curl(key)
    if key in NEMM:
        if clip=="Marked spot":
            # Crouch and trace the target's old floor with one extended arm.
            return {"Body":(23,0,0,0,-.10,0),"Head":(12,12,0,0,0,0),
                    "ArmR":(-10,0,65,0,0,0),"WristR":(66,0,-26,0,0,0),
                    "ArmL":(9,0,-22,0,0,0)}
        if clip=="Shift change":
            if key=="sexton":
                return {"ArmL":(-12,0,-134,0,0,0),"Yoke":(0,0,20,0,0,0),
                        "WristL":(-29,0,32,0,0,0),"Head":(-14,-14,0,0,0,0)}
            # Lift the reading hand, then turn the pages out towards the gallery.
            return {"ArmL":(-10,0,-142,0,0,0),"WristL":(118,-30,-15,0,0,0),
                    "Head":(-19,-20,0,0,0,0)}
        return {"ArmR":(-55,0,112,0,0,0),"WristR":(-40,0,-100,0,0,0),
                "ArmL":(-22,0,14,0,0,0),"Head":(3,15,-12,0,0,0)}
    if key=="die":
        return {
            "Die strike":{"ArmR":(-135,0,32,0,.10,0),"Body":(-8,-16,-8,0,0,0)},
            "Press call":{"ArmL":(-18,0,-113,0,0,0),"Body":(-6,-24,0,0,0,0)},
            "Dues":{"ArmL":(-10,0,-75,0,0,0),"ArmR":(-16,0,68,0,0,0),
                    "Body":(18,0,0,0,-.12,0)},
        }[clip]
    return {
        "Die strike":{"Beam":(0,0,44,0,0,0),"ArmR":(0,0,-44,0,0,0),
                      "ArmL":(0,0,-44,0,0,0)},
        "Press call":{"Mast":(0,30,0,0,.68,0),"ArmL":(0,0,-67,0,0,0),
                      "ArmR":(0,0,67,0,0,0)},
        "Dues":{"Beam":(0,0,-30,0,0,0),"ArmL":(-12,0,-30,0,0,0),
                "ArmR":(0,0,30,0,0,0),"Body":(7,0,0,0,-.12,0)},
    }[clip]


def pose(key,clip,t):
    phase = t*2*pi
    if clip=="Stand":
        return {"Body": (0,1.7*sin(phase),0,0,.015*(1-cos(phase)),0)}
    if clip=="Walk":
        move = {"Body":(0,3*sin(phase),0,0,.065*abs(sin(phase)),0)}
        for i,joint in enumerate(("ForeL","ForeR","HindR","HindL","LegL","LegR","ArmR","ArmL")):
            move[joint] = ((1 if i%2 else -1)*25*sin(phase),0,0,0,0,0)
        if key=="ledger":
            move["ArmL"] = (7*sin(phase),0,0,0,0,0)
        return move
    if clip=="Attack":
        swing = sin(pi*t)**2
        part = "Snout" if key in FLINT else "ArmR"
        move = {part:(-44*swing,0,14*swing,0,0,.19*swing),
                "Body":(11*swing,8*swing,0,0,0,.16*swing)}
        if key=="ledger":
            move["Head"] = (-READING_PITCH*swing,0,0,0,0,0)
        return move
    if clip=="Die":
        s = smooth(t)
        pitch = 25-READING_PITCH if key=="ledger" else 25
        return {"Body":(0,0,84*s,0,-.30*s,0),"Head":(pitch*s,0,0,0,0,0)}
    if clip=="Dazed":
        # First four frames unfold from the roll, then stay up, feet planted.
        unfold = 1-smooth(t*3)
        result = {k:tuple(unfold*x for x in v) for k,v in flint_curl(key).items()}
        hold = 1-unfold
        result["Body"] = (-15*hold,0,(-11+3*sin(phase))*hold,0,
                          result["Body"][4]+.13*hold,0)
        result["Snout"] = (result["Snout"][0]+47*hold,-10*hold,0,0,result["Snout"][4],result["Snout"][5])
        for side,s in [("L",-1),("R",1)]:
            p = result["Fore"+side]
            result["Fore"+side] = (p[0]+10*hold,0,s*52*hold,p[3],p[4],p[5])
        return result
    if clip=="Roll":
        result = flint_curl(key)
        result["Body"] = (360*t,0,0,0,result["Body"][4],0)
        return result
    # Skill clips reach the held warning at 60%; the encounter owns the release.
    amount = smooth(t/.85 if clip=="Curl" else t/.60)
    warning = windup(key,clip)
    if key=="ledger":
        # Lift the reading gaze into the original target or gallery sightline.
        pitch,*rest = warning["Head"]
        warning["Head"] = (pitch-READING_PITCH,*rest)
    return {j:tuple(amount*x for x in v) for j,v in warning.items()}
