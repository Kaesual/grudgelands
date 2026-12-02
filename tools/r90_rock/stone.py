"""Six original, opaque pixel surfaces. All fields wrap on the same 16-node square."""
import numpy as np
from PIL import Image

SIZE = 256
Y, X = np.indices((SIZE, SIZE)) + .5


def field(seed, nx, ny=None, x=X, y=Y):
    """Sample a periodic lattice. Warping coordinates keeps the opposing edges neighbours."""
    ny = nx if ny is None else ny
    values = np.random.default_rng(seed).uniform(-1, 1, (ny, nx))
    gx, gy = x * nx / SIZE, y * ny / SIZE
    ix, iy = np.floor(gx).astype(int), np.floor(gy).astype(int)
    u, v = gx - ix, gy - iy
    u, v = u*u*(3-2*u), v*v*(3-2*v)
    top = values[iy % ny, ix % nx]*(1-u) + values[iy % ny, (ix+1) % nx]*u
    low = values[(iy+1) % ny, ix % nx]*(1-u) + values[(iy+1) % ny, (ix+1) % nx]*u
    return top*(1-v) + low*v


def ramp(value, stops):
    """Cut the painted values into steps at original pixel size."""
    stops = np.array(stops)
    value = np.round(value*18)/18
    return np.stack([np.interp(value, np.linspace(0, 1, len(stops)), channel)
                     for channel in stops.T], axis=-1).round().astype('uint8')


def pigment(rgb, mask, color):
    return np.where(mask[:, :, None], color, rgb)


def cells(seed, count, x, y):
    """Jittered cooling centres. Return the joint distance and the face's own tilt."""
    rng = np.random.default_rng(seed)
    offsets = rng.uniform(.04, .96, (count, count, 2))
    tones = rng.uniform(-1, 1, (count, count))
    angles = rng.uniform(0, 2*np.pi, (count, count))
    span = SIZE/count
    ix, iy = np.floor(x/span).astype(int), np.floor(y/span).astype(int)
    first = np.full_like(x, np.inf)
    second = first.copy()
    tone, plane = np.zeros_like(x), np.zeros_like(x)
    for j in (-1, 0, 1):
        for i in (-1, 0, 1):
            cx, cy = ix+i, iy+j
            k = (cy % count, cx % count)
            dx, dy = x/span-cx-offsets[k][:, :, 0], y/span-cy-offsets[k][:, :, 1]
            dist = np.hypot(dx, dy)
            near = dist < first
            second = np.minimum(second, np.maximum(dist, first))
            first = np.minimum(first, dist)
            tone = np.where(near, tones[k], tone)
            tilt = dx*np.cos(angles[k]) + dy*np.sin(angles[k])
            plane = np.where(near, tilt, plane)
    return (second-first)*span, tone, plane


def breccia():
    # A cut through clinker: fractured ash-coloured clasts in a red, mineralised binder.
    mass = field(10, 4) + .42*field(11, 9)
    chip = field(12, 36) + .55*field(13, 65, 91)
    grit = field(14, 105, 137)
    x = X + 3.7*field(15, 21) + 1.4*field(16, 52)
    y = Y + 3.4*field(17, 18) + 1.1*field(18, 56)
    # Cooling crosses whole sheets in some areas and breaks small rubble in others.
    joint, face, slope = cells(19, 8, x, y)
    rubble, fragment, tilt = cells(24, 17, x, y)
    secondary_cut = rubble + 6*mass + 2
    loose = secondary_cut < joint
    face = np.where(loose, .55*fragment+.45*face, face)
    slope = np.where(loose, tilt, slope)
    joint = np.minimum(joint, np.maximum(0, secondary_cut))
    fine, small, _ = cells(20, 32, x+2*field(21, 24), y)
    cut = joint - (1.7 - 2.4*mass + 1.4*chip)
    heel = (cut > 0) & (cut < 2.2) & (slope + .27*chip > -.08)
    flake = np.maximum(0, 1-np.abs(slope-.26)*10) * (chip > -.2)
    stone = ramp(.50 + .18*face + .30*slope + .11*mass + .09*chip + .04*grit
                 + .07*flake + .15*heel - .12*((fine < 1.5) & (chip > .35)),
                 [(34,31,36), (57,49,50), (79,67,63), (104,91,79), (131,116,95)])
    binder = ramp(.40+.22*mass+.27*small+.18*chip+.07*grit - .19*(fine < 1.2),
                  [(39,32,36), (60,45,44), (84,59,49), (103,77,60)])
    # Ochre collects on a few broken edges, including small enclosed pockets.
    mineral = field(22, 7) + .37*field(23, 27) + .22*chip
    ochre = ramp(.43 + .23*chip + .18*small + .11*grit,
                 [(65,51,37), (96,77,48), (125,105,63), (151,131,81)])
    binder = pigment(binder, (mineral > .49) & (cut > -2.8), ochre)
    return pigment(stone, cut <= 0, binder)


def glass():
    # Large compression facets with short shell-shaped strikes inside the fracture faces.
    grain = field(45, 63, 101)
    joint, tone, tilt = cells(46, 7, X+2.3*field(47, 15), Y+2*field(48, 17))
    shell = tilt*4 + .8*tone + .43*field(49, 12) + .12*grain
    glint = (np.abs(shell-np.round(shell)) < .083) & (tilt > .08) & (tone+grain > .03)
    return ramp(.48 + .19*tone + .29*tilt + .09*field(50, 8) + .035*grain
                - .21*(joint < 1.2) + .27*glint,
                [(22,23,30), (38,37,48), (52,53,65), (75,77,89), (104,103,111)])


def flow():
    # Folded, sheared lava skins. Lenses swell, pinch shut and split into laminae.
    broad = field(60, 4) + .42*field(61, 8)
    v = Y + X + 44*field(62, 3) + 12*field(63, 7) + 2.3*field(64, 28)
    u = X + 11*field(65, 6)
    lens = field(66, 5, 27, u, v) + .34*field(67, 8, 53, u, v)
    ribs = field(68, 12, 93, u, v+.65*field(69, 59))
    grit = field(70, 82, 94)
    exposed = lens+.23*broad > .04
    lip = (np.abs(lens + .23*broad-.04) < .085) & (ribs > -.48)
    quiet = ramp(.45+.18*broad+.12*lens+.06*ribs+.06*grit,
                 [(34,32,40), (58,51,56), (79,64,64), (101,83,78)])
    weld = ramp(.40+.21*lens+.13*broad+.17*ribs+.05*grit+.15*lip,
                [(57,40,42), (83,51,46), (109,70,52), (135,100,71), (153,123,86)])
    skin = pigment(quiet, exposed, weld)
    # A grey chilled skin survives in ragged rafts across sections of the flow.
    chill = field(102, 8, 13, u, v) + .35*field(103, 21, 31, u, v) - .45*lens
    rind = ramp(.46+.20*broad+.12*chill+.12*ribs+.08*grit,
                [(40,34,41), (62,55,59), (80,71,71), (102,92,85)])
    skin = pigment(skin, chill > .72, rind)
    ash = (lens > .48) & (ribs + .7*field(71, 7, 19, u, v) > 1.0)
    skin = pigment(skin, ash, ramp(.5+.25*ribs+.16*grit,
                                [(77,63,54), (110,91,67), (150,130,86)]))
    # Discontinuous transverse tears interrupt the folds in the cooler surface.
    tears = field(72, 28, 11, u, v) + .24*field(100, 57, 24, u, v)
    split = (np.abs(tears) < .085) & (field(101, 12, 20, u, v)+.43*lens > .34)
    skin[split] = (skin[split]*.72).astype('uint8')
    return skin


def sill():
    # A tight steel-grey sill. Parallel shear steps break into short polished planes.
    v = Y-X + 8*field(73, 5) + 2*field(74, 16)
    ledge = field(75, 6, 32, X, v)
    comb = field(76, 10, 99, X, v)
    plane = np.floor((ledge + .18*field(77, 21))*3)/3
    edge = np.abs(ledge - np.roll(ledge, 1, axis=0)) > .12
    return ramp(.47+.29*plane+.13*field(78, 7)+.065*comb+.038*field(79, 101)
                + .16*(edge & (comb > .25)),
                [(20,24,29), (35,41,47), (49,57,61), (69,80,81), (101,109,104)])


def scoria():
    # Vesicles travel in rafts. Some cavities coalesce; others have only a chipped lip.
    rust = field(80, 5) + .46*field(81, 13)
    crumbs = field(82, 43) + .46*field(83, 101)
    draft = field(84, 9)
    ground = ramp(.50 + .22*rust + .15*crumbs + .05*draft,
                  [(44,31,36), (65,44,46), (90,58,52), (113,78,61), (135,104,79)])
    bloom = rust+.37*crumbs+.18*draft > .77
    ground = pigment(ground, bloom, ramp(.40+.23*rust+.22*crumbs,
                     [(66,48,42), (95,79,56), (128,110,72), (148,131,86)]))
    rng = np.random.default_rng(85)
    for count, low, high in [(48, .7, 2.7), (24, 1.3, 5.4), (12, 2.4, 10.5)]:
        # Draw local windows in periodic coordinates, including holes straddling the edge.
        for cx, cy in rng.uniform(0, SIZE, (count*count, 2)):
            iy, ix = int(cy), int(cx)
            chance = .54 - .30*rust[iy, ix] + .24*draft[iy, ix]
            if rng.random() > chance:
                continue
            a = rng.uniform(low, high)
            b = a*rng.uniform(.46, .91)
            ang = rng.uniform(-.85, .85) + .70*draft[iy, ix]
            radius = int(np.ceil(a*1.6+1))
            xx = np.arange(ix-radius, ix+radius+1)
            yy = np.arange(iy-radius, iy+radius+1)
            k = np.ix_(yy % SIZE, xx % SIZE)
            dx, dy = xx[None, :]+.5-cx, yy[:, None]+.5-cy
            h = (dx*np.cos(ang)+dy*np.sin(ang))/a
            v = (-dx*np.sin(ang)+dy*np.cos(ang))/b
            pits = np.hypot(h, v) + .13*crumbs[k] + .07*np.sin(3*np.arctan2(v, h)+ang)
            lip = (pits >= .79) & (pits < 1.17) & (v+.4*h > -.04)
            inner = ramp(.22+.18*h-.20*v+.16*crumbs[k]+.22*pits,
                         [(23,23,28), (39,31,34), (61,40,39), (87,56,46)])
            cut = pigment(ground[k], pits < .84, inner)
            ground[k] = pigment(cut, lip, ramp(.54+.17*rust[k]+.22*crumbs[k],
                                 [(67,45,42), (94,67,53), (126,93,69), (147,119,85)]))
    return ground


def hornfels():
    # Fused dark nodules in dense hornfels, with occasional pale fracture splinters.
    mass = field(90, 8) + .5*field(91, 17)
    mineral = field(92, 34, 27) + .5*field(93, 62)
    v = Y+X+14*field(94, 5) + 1.4*field(95, 36)
    split = field(96, 8, 47, X, v) + .27*field(97, 16, 85, X, v)
    shard = (mineral > .24) & (split > .69)
    return ramp(.48+.18*mass+.12*mineral+.09*(mineral > .31)+.05*field(98, 107)
                - .16*(split < -.78)+.24*shard,
                [(24,25,29), (39,39,44), (53,52,60), (73,68,76), (102,95,96)])


def materials():
    return {name: tuple(Image.fromarray(fn()) for fn in pair)
            for name, pair in [('breccia', (breccia, glass)), ('flow', (flow, sill)),
                               ('scoria', (scoria, hornfels))]}
