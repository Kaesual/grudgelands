"""Original opaque pixel paintings for the two rooted castings."""
from PIL import Image, ImageColor, ImageDraw
import numpy as np

from rooted import DETAIL, HIDE
from sculpt import TILES

DRAFTS = {
    "lacquer": "Oxblood plates catch a few hard reflections around a dark glass throat and lacquered egg cases.",
    "suture": "Pale stitches draw a branching cut through dark red hide, with old bone teeth and wax-skinned eggs.",
    "kiln": "Fired blood-red crust breaks into ember pits, with warm cores showing through the egg cases and inside the jaws.",
}


def color(hexadecimal):
    return np.array(ImageColor.getrgb("#" + hexadecimal))


def painting(style, part, seed, width=60, height=37):
    """Paint one wrap with a periodic horizontal seam and a fixed light direction."""
    rng = np.random.default_rng(seed)
    y,x = np.mgrid[:height,:width]
    def cells(count):
        cx = rng.uniform(0,width,count)
        cy = rng.uniform(-3,height+3,count)
        dx = (x[:,:,None]-cx+width/2)%width-width/2
        dy = y[:,:,None]-cy
        distances = np.sqrt(dx*dx + dy*dy*1.35)
        order = np.argsort(distances,axis=2)
        nearest, second = order[:,:,0], order[:,:,1]
        yy,xx = np.indices(x.shape)
        return nearest, distances[yy,xx,second]-distances[yy,xx,nearest], dx[yy,xx,nearest], dy[yy,xx,nearest]

    palettes = {
        "lacquer": dict(hide="551323", head="621529", egg="461d31", tooth="63404b",
                        jaw="a94453", socket="200e1b", rock="36303b", horn="602837"),
        "suture": dict(hide="55161d", head="611e26", egg="945d56", tooth="bba095",
                       jaw="a64f50", socket="200e17", rock="393039", horn="692e32"),
        "kiln": dict(hide="50191b", head="5b1c1d", egg="682523", tooth="735649",
                     jaw="eb6a3d", socket="281314", rock="3d3334", horn="532629"),
    }
    base = color(palettes[style][part])
    index, edge, dx, dy = cells(24 if style == "lacquer" else 46)
    grain = rng.normal(0, 1.5, (height,width))
    if style == "lacquer":
        shade = rng.uniform(-7,11,24)[index] - .75*dx - .8*dy + grain*.45
        shine = (edge < 1.4) & (dy < -2) & (dx < 1)
        shade += shine * (45 if part in ("egg","tooth","horn") else 27)
        shade -= 9*((edge < .65) & (dy > 1))
    elif style == "suture":
        shade = 4*np.sin(2*np.pi*x/width + y*.09) + 3*np.cos(4*np.pi*x/width - y*.14) + grain*1.5
    else:
        shade = rng.uniform(-10,11,46)[index] + grain*2 - 13*(edge < .95)
        shade += ((edge < 1.65) & (edge > .7) & (dy < -1))*9

    if part in ("tooth","horn","jaw"):
        # A worn longitudinal facet and a chipped tip read even at encounter distance.
        flute = np.cos(4*np.pi*x/width + .45*np.sin(y/height*np.pi))
        shade = (shade*.28 + (1-y/height)**2*31 + 13*flute
                 + (flute>.86)*(17 if style=="lacquer" else 7))
    if part == "rock":
        shade += 7
    rgb = base + shade[:,:,None]*[1,.74,.75]
    img = Image.fromarray(rgb.round().clip(0,255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    # Hand-placed principal marks; copies across the selvage make the join
    # disappear at the mouth-facing side of each wrapped component.
    for shift in (-width,0,width):
        def points(seq):
            return [(round(u*(width-1))+shift,round(v*(height-1))) for u,v in seq]
        def line(seq, ink, weight=1):
            d.line(points(seq), fill="#"+ink, width=weight)
        def polygon(seq, ink):
            d.polygon(points(seq), fill="#"+ink)
        if part in ("head","hide","egg") and style == "suture":
            seam = [(-.04,.71),(.08,.63),(.12,.43),(.22,.38),(.29,.19),(.35,.13)]
            if part == "egg":
                seam = [(.02,.92),(.05,.67),(.17,.49),(.21,.29),(.31,.13)]
                line([(.15,.51),(.29,.53),(.37,.60)],"674040")
                line([(.21,.31),(.15,.22),(.11,.08)],"674040")
            line([(u,v+.025) for u,v in seam],"ae625b",2)
            line(seam,"35141d",2 if part != "egg" else 1)
            if part != "egg":
                line([(.12,.44),(.09,.30),(.02,.25)],"45101b")
                for u,v in [(.045,.66),(.11,.54),(.16,.41),(.25,.31),(.30,.19)]:
                    line([(u-.028,v-.05),(u+.026,v+.052)],"321923",2)
                    line([(u-.024,v-.055),(u+.012,v+.012)],"c59684")
            # An older, short puckered scar on the opposite flank.
            line([(.57,.55),(.65,.49),(.72,.32),(.77,.34)],"935153")
        elif part in ("head","hide","egg") and style == "kiln":
            for u,v,sz in [(.035,.39,.76),(.17,.28,.42),(.33,.76,.82),(.59,.15,.48),(.71,.54,.69),(.91,.63,.41)]:
                if part == "egg":
                    sz *= 1.65
                def pit(coords):
                    return [(u+du*sz,v+dv*sz) for du,dv in coords]
                polygon(pit([(-.063,.04),(-.041,-.09),(.012,-.14),(.057,-.04),(.049,.105),(-.024,.14)]),"2a1118")
                line(pit([(.015,-.10),(.042,-.18),(.035,-.26),(.070,-.33)]),"341319")
                line(pit([(-.042,.074),(-.097,.12),(-.126,.105)]),"35141b")
                line(pit([(-.052,.08),(-.022,.14),(.048,.09)]),"a24d39")
                polygon(pit([(-.032,.025),(-.006,-.08),(.028,-.044),(.021,.042),(-.014,.069)]),
                        "f39a55" if part=="egg" else "bd4328")
                line(pit([(-.012,.042),(.008,-.006)]),"ffd09a" if part=="egg" else "e87543")
        elif part in ("head","egg","hide") and style == "lacquer":
            # Two large, broken caustics on the curve of the shell.
            for u,v,sz in [(.13,.29,1),(.64,.54,.65),(.93,.67,.38)]:
                polygon([(u,v),(u+.05*sz,v-.11*sz),(u+.13*sz,v-.12*sz),
                         (u+.068*sz,v-.068*sz),(u+.032*sz,v+.015*sz)],
                        "aa5962" if part=="egg" else "984050")
                line([(u+.026*sz,v-.038*sz),(u+.052*sz,v-.10*sz),(u+.088*sz,v-.11*sz)],
                     "e1a2a1" if part=="egg" else "b05d67")
    return img


def atlas(style):
    image = Image.new("RGB",(256,256),"#46151d")
    body = painting(style,"hide",101)
    for i, tile in enumerate(TILES):
        x, y = 64*(i%4), 64*(i//4)
        upper = painting(style,"egg",44) if tile == "venom" else body
        role = {"slag":"head", "ink":"socket", "venom":"jaw", "ivory":"tooth",
                "wick":"tooth", "basalt":"rock", "ash":"rock"}.get(tile,"horn")
        lower = painting(style,role,72+i,width=60,height=20)
        for panel, rect in [(upper,HIDE),(lower,DETAIL)]:
            left,top,right,bottom = rect
            assert panel.size == (right-left+1,bottom-top+1)
            # Extrude the border texels so mipmap filtering has a gutter.
            image.paste(panel.resize((64, rect[3]-rect[1]+5),Image.Resampling.NEAREST),(x,y+top-2))
            image.paste(panel,(x+left,y+top))
    return image
