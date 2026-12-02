"""The larval case has three sprung valves and a dark, bedded throat."""
from math import sin, cos, pi, tau
from types import SimpleNamespace
import numpy as np
from PIL import Image, ImageDraw

from choreography import Clip, joint
from mesh import export, Readback
from pigments import painting
from surface import Surface, mapped, band, unit

STEM = "grug_mobs_nether_sac"
ANGLES = [.23 + i*tau/3 for i in range(3)]
SHELL = (.012,.016,.488,.984)
LINING = (.512,.016,.985,.735)
ROOT = (.512,.765,.985,.985)


def skin(ripe):
    img = Image.new("RGB",(128,128))
    shell = painting("lacquer","egg",139,64,128)
    # A thin, polished edge borders the softer shell. Broad, translucent windows
    # reveal the same branching yolk vessels in either state.
    pix = np.array(shell,dtype=float)
    y,x = np.mgrid[:128,:64]
    u,v = x/63,y/127
    contour = u-.54+.12*np.sin(v*4.2)
    window = 1-(contour/.40)**2-((v-.52)/.36)**2
    mix = np.clip(window*2.7,0,1)
    tone = np.array([202,126,81] if ripe else [121,64,65])
    scattered = (window*24+np.sin(8*u-4*v)*7)[:,:,None]
    pix = pix*(1-.91*mix[:,:,None])+(tone+scattered)*.91*mix[:,:,None]
    img.paste(Image.fromarray(np.uint8(np.clip(pix,0,255))))
    d = ImageDraw.Draw(img)
    for outline in [[(19,87),(23,76),(22,66),(32,53),(36,40),(35,34)],
                    [(23,76),(33,74),(41,64)],[(32,53),(26,48),(25,40)]]:
        d.line(outline,fill="#884a42" if ripe else "#673841",width=1)
    img.paste(painting("lacquer","jaw",220,64,96),(64,0))
    img.paste(painting("lacquer","socket",221,64,32),(64,96))
    return img


def model():
    s = Surface()
    # A recessed, blind throat visible only once the valves part.
    rings = []
    for r,h in [(.21,0),(.32,.048),(.24,.123),(.155,.103),(.11,.032)]:
        rings.append([(r*cos(i*tau/12),h,r*sin(i*tau/12)) for i in range(12)])
    band(s,rings,ROOT,caps=False)
    s.face(rings[-1],(0,1,0),[mapped(ROOT,.5+.4*cos(i*tau/12),.5+.4*sin(i*tau/12)) for i in range(12)])
    parents,pivots = {"Foot":None},{"Foot":np.zeros(3)}
    for index,a in enumerate(ANGLES):
        belly,tip = f"Belly{index}",f"Lip{index}"
        for name,h,r in [(belly,.34,.29),(tip,.71,.12)]:
            parents[name] = "Foot"
            pivots[name] = np.array([r*cos(a),h,r*sin(a)])
        layers = [(.068,.234,.99),(.20,.351,.995),(.42,.359,.995),
                  (.60,.265,.972),(.723,.131,.84),(.795,.072,.46)]
        influences = [{"Foot":1.},{belly:.48,"Foot":.52},{belly:1.},
                      {belly:.46,tip:.54},{tip:1.},{tip:1.}]
        outer,inner = [],[]
        for k,(h,r,w) in enumerate(layers):
            row, underside = [],[]
            for j in range(6):
                t = 2*j/5-1
                angle = a + t*w*pi/3 + .28*(h-.2)
                ridge = (1-abs(t))*.019
                radius = r+ridge
                y = h - .036*t*t*(k/5) + .014*index*(k/5)
                axis = np.array([cos(angle),0,sin(angle)])
                row.append(axis*radius + [0,y,0])
                underside.append(axis*(radius-.026)+[0,y-.012,0])
            outer.append(row)
            inner.append(underside)
        for k in range(5):
            for j in range(5):
                ids = [(k,j),(k,j+1),(k+1,j+1),(k+1,j)]
                for grid,mat,sign in [(outer,SHELL,1),(inner,LINING,-1)]:
                    pts = [grid[n][m] for n,m in ids]
                    radial = pts[0]*[1,0,1]
                    s.face(pts,radial*sign,[mapped(mat,m/5,1-n/5) for n,m in ids],
                           [influences[n] for n,m in ids])
        for j in (0,5):
            for k in range(5):
                pts = [outer[k][j],inner[k][j],inner[k+1][j],outer[k+1][j]]
                direction = np.array([-sin(a),0,cos(a)])*(1 if j else -1)
                s.face(pts,direction,[mapped(LINING,m,n) for m,n in [(0,0),(.2,0),(.2,1),(0,1)]],
                       [influences[k]]*2+[influences[k+1]]*2)
        for j in range(5):
            s.face([outer[-1][j],inner[-1][j],inner[-1][j+1],outer[-1][j+1]],(0,1,0),
                   [mapped(LINING,m,n) for m,n in [(0,0),(0,1),(1,1),(1,0)]],[{tip:1.}]*4)
    return SimpleNamespace(mesh=s.finish(), parents=parents,pivots=pivots,depth=True,factor=1.)


def shape(belly_r,belly_y,tip_r,tip_y,fold=1.,drag=0.):
    poses = {}
    for i,a in enumerate(ANGLES):
        for name,r,h in [(f"Belly{i}",belly_r,belly_y),(f"Lip{i}",tip_r,tip_y)]:
            poses[name] = joint(shift=(r*cos(a)+drag,h,r*sin(a)),scale=fold)
    return poses


def make():
    inhale = shape(.017,.018,.012,.061)
    snap = shape(.102,.060,.158,.185)
    open_case = shape(.065,-.14,.36,-.48,.78)
    crushed = shape(.035,-.265,.145,-.641,.33,.079)
    clips = [
        Clip("idle","Breathing",[(0,{}),(24,inhale),(38,inhale),(60,{})],24,True),
        Clip("ripe","Warning pulse",[(0,{}),(4,snap),(7,snap),(13,{})],4,True),
        Clip("hatch","Valves peel away",[(0,{}),(3,snap),(13,open_case),(20,open_case)],20),
        Clip("die","Crushed husk",[(0,{}),(3,shape(-.025,.01,-.02,-.08)),(12,crushed),(23,crushed)],23),
    ]
    data = export(STEM, model(), clips)
    rig = Readback(data,STEM,clips)
    first = 0
    ranges = {}
    for c in clips:
        last = first+c.length-1
        pts = [rig.pose(f) for f in range(first,last+1)]
        assert all(np.isfinite(p).all() and p[:,1].min() >= -1.e-6 for p in pts)
        if c.loop:
            assert np.allclose(pts[0],pts[-1])
        else:
            assert np.allclose(pts[-1],pts[c.keys[-2][0]])
        ranges[c.name] = (first,last,first+c.still)
        first = last+1
    assert rig.pose(ranges["die"][1])[:,1].max()<.18
    assert rig.pose(ranges["ripe"][2])[:,1].max()>rig.pose(0)[:,1].max()+.16
    assert np.ptp(rig.pose(ranges["hatch"][1])[:,0])>np.ptp(rig.pose(0)[:,0])+.08
    return data,rig,ranges
