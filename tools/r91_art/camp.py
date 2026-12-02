"""Travel kit of a routed survey party. Shared cloth, leather, grain and journal atlas."""
from math import cos, sin, tau, pi
import numpy as np
from PIL import Image, ImageDraw

from surface import Surface, band, block, mapped, tube, unit
from stone import field

NAMES = ("wood","splinter","iron","brass","hide","lining","canvas","wool",
         "ash","char","stone","paper","wax","glass","roll","banner")
COLORS = ((96,71,53),(154,119,84),(66,65,66),(154,119,74),
          (106,65,43),(150,128,99),(113,105,86),(84,77,78),
          (140,128,118),(51,45,43),(104,91,84),(221,193,142),
          (172,144,104),(133,53,43),(122,110,93),(125,120,110))
ATLAS = "grug_nether_camp_kit"
STYLES = ("crate","supply_pack","bedroll","fire_ring","banner","fallen_fly","spilled_pot")


def pigment():
    rng = np.random.default_rng(349)
    im = Image.new("RGB",(256,256))
    y,x = np.mgrid[:64,:64]
    for i,(name,base) in enumerate(zip(NAMES,COLORS)):
        tissue = field(1200+i,13,9)[::4,::4]
        shade = 6*tissue+rng.normal(0,1.9,(64,64))
        if name in ("wood","splinter","char"):
            grain = y+2.7*np.sin(x/12+y/8)+3*tissue
            shade += 8*np.cos(grain*.83)+5*np.sin(grain*2.7)+5*np.sin(y*.23)
        if name in ("canvas","wool","lining","banner","roll"):
            shade += np.where(y%3==0,-5,2)+np.where((x+y%2)%3==0,-3,1)
        if name in ("hide","iron","brass","glass"):
            shade += 8*field(i+1300,7)[::4,::4] + (x<18)*(19-x)*.45
        tile = Image.fromarray((np.array(base)+shade[:,:,None]*[1,.9,.82]).clip(0,255).astype('uint8'))
        d = ImageDraw.Draw(tile)
        if name in ("wood","splinter"):
            for n in range(7):
                a,b = rng.integers(0,56,2)
                d.line([(a,b),(a+7,b-1),(a+16,b)],fill=(91,66,50))
                d.line([(a,b+1),(a+6,b)],fill=(143,112,84))
        if name=="paper":
            # Inked route with a missing turn. A broad blank margin stays visible at distance.
            d.line([(11,9),(20,13),(24,25),(35,28),(42,39),(51,42)],fill="#705245",width=2)
            for a,b in [(11,9),(35,28),(51,42)]: d.ellipse((a-2,b-2,a+2,b+2),outline="#765749")
            for n,w in enumerate((14,9,16)):
                d.line((10,44+n*4,10+w,44+n*4),fill="#8d7057")
            d.line((5,34,60,32),fill="#c9ae80")
        if name=="roll":
            points = []
            for t in np.linspace(0,4.6*pi,140):
                r = 1.65*t
                points.append((32+r*cos(t),32+.94*r*sin(t)))
            d.line(points,fill="#504b4a",width=3)
        if name in ("canvas","banner"):
            for a,b in [(12,39),(15,38),(18,37),(21,36),(24,35)]:
                d.line((a,b-2,a+1,b+2),fill="#b2a898")
        im.paste(tile,(i%4*64,i//4*64))
    return im


def mat(name):
    i = NAMES.index(name)
    x,y = i%4*64,i//4*64
    return tuple(n/256 for n in (x+1.5,y+1.5,x+62.5,y+62.5))


def beam(s,center,size,color,angles=(0,0,0)):
    block(s,center,size,mat(color),angles)


def staff(s,path,radii,color,sides=7):
    tube(s,path,radii,mat(color),sides)


def loft(s,sections,color,sides=10,phase=.5):
    rings = [[(x+rx*cos((i+phase)*tau/sides),y,z+rz*sin((i+phase)*tau/sides))
              for i in range(sides)] for x,y,z,rx,rz in sections]
    band(s,rings,mat(color))
    return rings


def cloth(s,rows,front,outer,liner=None):
    """Two-sided cloth cut to its actual outline. Both sides follow the folds."""
    uv = [(0,0),(1,0),(1,1),(0,1)]
    for k in range(len(rows)-1):
        for j in range(len(rows[0])-1):
            ids = [(k,j),(k,j+1),(k+1,j+1),(k+1,j)]
            pts = [rows[a][b] for a,b in ids]
            # Split the twisted patch before computing its normal.
            for tri in [(0,1,2),(0,2,3)]:
                for direction,name in [(1,outer),(-1,liner or outer)]:
                    s.face([pts[n] for n in tri],np.array(front)*direction,
                           [mapped(mat(name),(j+uv[n][0])/(len(rows[0])-1),
                                   (k+uv[n][1])/(len(rows)-1)) for n in tri])


def crate():
    s = Surface()
    # Open slats expose the empty interior. The back hinge still holds half a lid.
    beam(s,(0,.052,0),(.85,.10,.80),"wood")
    for x in (-.414,.414):
        for z in (-.37,.37): beam(s,(x,.39,z),(.096,.78,.095),"splinter")
    for k in range(3):
        h = .18+k*.224
        for x in (-.431,.431): beam(s,(x,h,0),(.068,.206,.84),"wood")
        beam(s,(0,h,.391),(.82,.206,.058),"wood")
        if k<2:
            beam(s,(0,h,-.396),(.82,.206,.060),"wood")
        else:
            beam(s,(-.23,h,-.396),(.37,.191,.063),"wood",(0,0,-5))
            beam(s,(.29,h-.02,-.40),(.24,.18,.062),"splinter",(0,0,8))
    # Three split boards of unequal length kick up behind the barricade.
    for x,length,angle in [(-.29,.49,9),(-.082,.71,6),(.14,.37,11)]:
        beam(s,(x,.73+length*.46,.34-length*.11),(.19,length,.048),"splinter",(-angle,0,-3))
    beam(s,(-.083,.915,.268),(.59,.074,.055),"wood",(-7,0,-3))
    beam(s,(0,.37,-.435),(.81,.078,.045),"splinter",(0,0,-26))
    for x in (-.36,.36):
        for y in (.16,.59):
            staff(s,[(x,y,-.44),(x,y,-.466)],[.034,.029],"iron",6)
    return s


def pack():
    s = Surface()
    loft(s,[(0,.02,0,.26,.192),(-.018,.12,0,.365,.261),(-.025,.40,.02,.34,.23),
            (.013,.60,.056,.279,.185),(.04,.65,.05,.22,.141)],"hide",12)
    # A bent carry handle leaves a legible hole above the rolled mouth.
    staff(s,[(-.19,.60,.06),(-.17,.77,.07),(-.10,.84,.065),(.08,.855,.075),(.17,.79,.07),(.19,.62,.06)],
          [.035,.027,.031,.033,.029,.035],"hide")
    rows = [[(-.26,.62,.124),(0,.68,.175),(.27,.62,.139)],
            [(-.29,.58,-.095),(-.017,.65,-.102),(.246,.61,-.098)],
            [(-.28,.45,-.211),(-.023,.51,-.247),(.214,.48,-.205)],
            [(-.219,.334,-.231),(-.04,.283,-.275),(.176,.341,-.232)]]
    cloth(s,rows,(0,.6,-1),"canvas","lining")
    # Folded journal, with a triangular dog-ear catching the floor light.
    paper = [[(-.196,.55,-.228),(-.012,.577,-.252),(.151,.593,-.214)],
             [(-.207,.357,-.287),(-.042,.328,-.312),(.121,.351,-.290)]]
    cloth(s,paper,(0,.35,-1),"paper")
    s.face([(.121,.351,-.291),(.151,.398,-.277),(.098,.398,-.292)],(0,.4,-1),
           [mapped(mat("lining"),u,v) for u,v in [(0,1),(1,0),(0,0)]])
    # Two unlit waxed torch heads and a stoppered bottle in side pockets.
    for x,z,h in [(-.27,.10,.83),(-.34,.035,.75)]:
        staff(s,[(x+.06,.21,z),(x,h-.13,z)],[.025,.029],"wood")
        staff(s,[(x,h-.19,z),(x-.014,h-.07,z),(x-.02,h,z+.01)],[.041,.055,.039],"wax",6)
        staff(s,[(x-.005,h-.164,z),(x-.011,h-.119,z)],[.049,.055],"hide",6)
    loft(s,[(.291,.195,-.046,.058,.068),(.311,.265,-.05,.092,.084),(.311,.415,-.045,.079,.075),
            (.313,.477,-.043,.044,.040),(.311,.526,-.042,.039,.037)],"glass",8)
    staff(s,[(.311,.52,-.042),(.311,.564,-.042)],[.037,.04],"splinter",8)
    loft(s,[(.285,.139,-.04,.079,.088),(.30,.225,-.047,.098,.099),(.30,.294,-.045,.097,.097)],"hide",8)
    beam(s,(-.015,.227,-.25),(.074,.21,.028),"hide")
    beam(s,(-.015,.241,-.269),(.087,.043,.023),"brass")
    return s


def bedroll():
    s = Surface()
    xs = [-.34,-.16,.045,.22,.34]
    zs = [-.455,-.24,.03,.24,.374]
    rows = []
    for k,z in enumerate(zs):
        row = []
        for j,x in enumerate(xs):
            h = .034+.035*(.5+.5*cos(j*2.2+k*.85))
            row.append((x+.014*sin(k+j),h,z+.025*cos(j+k)))
        rows.append(row)
    cloth(s,rows,(0,1,0),"wool","lining")
    # One corner was kicked back; its lighter underside cuts across the blanket.
    cloth(s,[[(-.32,.08,-.42),(-.08,.12,-.33),(.26,.08,-.45)],
             [(-.27,.109,-.21),(-.07,.15,-.13),(.19,.10,-.31)]],(0,1,0),"lining")
    staff(s,[(.17,.094,.185),(.22,.073,.11),(.26,.061,.092),(.31,.06,.008)],
          [.011,.014,.012,.007],"hide",5)
    rings=[]
    for x,r,z in [(-.36,.114,.30),(-.31,.134,.30),(-.14,.146,.31),(.10,.141,.32),(.315,.12,.34)]:
        rings.append([(x,.14+r*.86*sin(i*tau/10),z+r*cos(i*tau/10)) for i in range(10)])
    band(s,rings,mat("wool"),caps=False)
    for k in (0,-1):
        s.face(rings[k],(-1 if k==0 else 1,0,0),[mapped(mat("roll"),.5+.48*cos(i*tau/10),.5+.48*sin(i*tau/10)) for i in range(10)])
    return s


def hearth():
    s = Surface()
    loft(s,[(0,.006,0,.35,.29),(.01,.033,.015,.327,.258),(-.02,.049,.01,.198,.17)],"ash",12)
    rng = np.random.default_rng(120)
    for i in range(9):
        a = i*tau/9+.08
        x,z = .358*cos(a),.348*sin(a)
        h = rng.uniform(.10,.185)
        if i==6:
            h,x,z=.072,-.255,-.354
        w = rng.uniform(.085,.123)
        loft(s,[(x,.007,z,w*.8,.074),(x-.013,h*.49,z,w,.091),
                (x+.014,h,z+.004,w*.65,.057)],"stone",6,phase=rng.random())
    for a,b in [((-.237,.067,-.12),(.25,.095,.044)),((.18,.081,-.18),(-.14,.133,.182)),
                ((-.08,.075,-.15),(.021,.153,.104))]:
        staff(s,[a,b],[.047,.034],"char",6)
    return s


def banner():
    s = Surface()
    staff(s,[(-.24,0,.12),(-.197,.74,.08),(-.14,1.30,.036),(-.177,1.69,.062)],
          [.058,.046,.039,.022],"splinter")
    staff(s,[(-.084,1.32,.061),(-.174,1.51,.062)], [.027,.009],"splinter",5)
    staff(s,[(-.34,1.53,.036),(-.12,1.48,.044),(.36,1.37,.073)],
          [.031,.031,.023],"wood")
    xs=[-.24,-.12,-.042,.026,.13,.18,.29,.344]
    hem=[.55,.61,.475,.91,.74,.98,.79,1.12]
    rows=[]
    for level in (0,.27,.68,1):
        row=[]
        for i,x in enumerate(xs):
            y=(1.474-.19*x)*(1-level)+hem[i]*level
            row.append((x-.068*level,y,.043-.061*sin(i*1.41)-.079*level+.025*sin(i+level)))
        rows.append(row)
    cloth(s,rows,(0,0,-1),"banner","canvas")
    for x in (-.19,.28):
        staff(s,[(x,1.411-.19*x,.017),(x,1.492-.19*x,.029)],[.023,.025],"lining",6)
    return s


def fly():
    s = Surface()
    # A snapped A-pole with half the shelter dragged low across it.
    staff(s,[(-.42,.01,.115),(-.13,.53,.152),(-.021,.76,.154)],[.038,.031,.019],"splinter")
    staff(s,[(.38,.014,.185),(.051,.53,.15),(-.034,.70,.158)],[.031,.028,.021],"wood")
    rows = [[(-.42,.046,-.39),(-.29,.07,-.41),(-.07,.09,-.36),(.12,.06,-.41),(.31,.024,-.36)],
            [(-.30,.17,-.18),(-.235,.227,-.125),(-.065,.228,-.17),(.093,.18,-.21),(.25,.16,-.16)],
            [(-.115,.49,.052),(-.13,.534,.03),(-.027,.61,.07),(.055,.432,.038),(.146,.33,.06)],
            [(-.072,.619,.13),(-.089,.597,.085),(-.018,.7,.15),(.056,.434,.068),(.135,.354,.17)]]
    cloth(s,rows,(0,1,-1),"canvas","lining")
    staff(s,[(-.028,.727,.153),(.132,.34,.30),(.28,.034,.421)],[.011,.010,.009],"lining",5)
    staff(s,[(.275,.004,.421),(.302,.112,.437)],[.018,.014],"splinter",5)
    return s


def pot():
    s = Surface()
    # Draw an open vessel from foot to lip and back down the inside.
    def vessel(radius,height,tilt,at,handle=False):
        rot = np.array([[1,0,0],[0,cos(tilt),-sin(tilt)],[0,sin(tilt),cos(tilt)]])
        profile = [(0,.51),(.17,.85),(.44,1),(.82,.95),(.94,.82),(1,.89),(.99,.74),(.74,.78),(.19,.47)]
        rings = [np.array([(r*radius*cos(i*tau/10),h*height,r*radius*sin(i*tau/10))
                          for i in range(10)])@rot.T for h,r in profile]
        shift = np.array(at,dtype=float)
        shift[1] -= np.min(np.array(rings)[:,:,1])
        rings = np.array(rings)+shift
        band(s,rings[:6],mat("iron"),caps=False)
        # Invert the normals inside the mouth. The iron is opaque on both walls.
        for k in range(5,len(rings)-1):
            for i in range(10):
                j=(i+1)%10
                pts = [rings[k,i],rings[k,j],rings[k+1,j],rings[k+1,i]]
                direction = rot@[0,1,0] if k==5 else rings[k].mean(axis=0)-pts[0]
                s.face(pts,direction,[mapped(mat("iron"),u,v) for u,v in [(0,0),(1,0),(1,1),(0,1)]])
        for k,n in [(0,-1),(-1,1)]:
            s.face(rings[k],rot@[0,n,0],[mapped(mat("iron"),.5+.49*cos(i*tau/10),.5+.49*sin(i*tau/10)) for i in range(10)])
        if handle:
            path = [(radius*cos(a),height*.65+radius*.8*sin(a),radius*.49*sin(a))
                    for a in np.linspace(0,pi,7)]
            # The bail has fallen against the pot.
            staff(s,np.array(path)@rot.T+shift,[.014]*7,"iron",5)
    vessel(.225,.30,-1.03,(-.14,.008,.025),True)
    vessel(.071,.113,.84,(.268,.007,-.161))
    staff(s,[(.09,.025,-.278),(.344,.039,.059)],[.014,.016],"splinter",5)
    loft(s,[(.328,.018,.069,.035,.057),(.332,.032,.072,.047,.061),
            (.335,.046,.078,.038,.053)],"iron",7)
    return s


PIECES = dict(zip(STYLES,(crate,pack,bedroll,hearth,banner,fly,pot)))


def study(output,nether,here,png,encoded,plate):
    from statues import pack as pack_node
    from layouts import LAYOUTS, cells, height, catalog
    tex = pigment()
    output(nether/"textures"/(ATLAS+".png"),png(tex))
    models = {}
    plates = []
    for name,sculpt in PIECES.items():
        m = sculpt().finish()
        m.points[:,1] -= m.points[:,1].min()
        assert np.abs(m.points[:,[0,2]]).max()<.5
        assert m.points[:,1].max() < {"crate":1.5,"banner":1.8}.get(name,1.)
        stem = "grug_nether_"+name
        output(nether/"models"/(stem+".b3d"),pack_node(stem,ATLAS,m))
        models[name] = m
        title = {"fallen_fly":"Torn shelter fly","spilled_pot":"Spilled cookpot"}.get(name,name.replace("_"," ").capitalize())
        plates.append((encoded(plate([(m,m.points,tex)],angle=-28 if name!="supply_pack" else 24,
                                     elevation=30 if name in ("fire_ring","bedroll","spilled_pot") else 17)),title))
        print(f"{name}: {len(m.points)} vertices, {len(m.tris)} triangles")
    output(here/"grug_probe_r91_art"/"layouts.lua",catalog().encode())
    scenes = []
    rock = Image.open(nether/"textures/grug_nether_brimstone_breccia.png").convert("RGB")
    for layout in LAYOUTS:
        parts = []
        half = len(LAYOUTS[layout])//2
        occupied = {(x,z) for _,x,_,z,_ in cells(layout)}
        for z in range(-half,half+1):
            for x in range(-half,half+1):
                if x*x+z*z>(half+.75)**2 and (x,z) not in occupied:
                    continue
                h = height(layout,x,z)
                m=Surface()
                block(m,(x,(h-.32)/2,z),(1,h+.32,1),(0.,0.,1.,1.))
                m.finish()
                for i,(p,n) in enumerate(zip(m.points,m.normals)):
                    axis=np.argmax(abs(n))
                    m.uv[i]=p[[0,2] if axis==1 else [2,1] if axis==0 else [0,1]]/16
                parts.append((m,m.points,rock))
        for kind,x,h,z,p2 in cells(layout):
            m=models[kind]
            a=p2*pi/2
            rot=np.array([[cos(a),0,sin(a)],[0,1,0],[-sin(a),0,cos(a)]])
            parts.append((m,m.points@rot.T+[x,h,z],tex))
        scenes.append((encoded(plate(parts,angle=-56 if layout=="ledge" else -48,elevation=36,size=(760,428))), layout.capitalize()))
    return ("camp","Fallen Camp","A split crate lid, a blanket kicked back from the hearth and a kettle lying on its lip mark the line of retreat. The open journal, waxed torch heads and stoppered bottle draw the eye to the supply pack. The camp has no light source of its own.","camp",
            [*scenes,*plates],[("camp_"+key,key.capitalize()) for key in LAYOUTS])
