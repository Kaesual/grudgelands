"""Paint the bridge demons in sculpt coordinates, shared by both body sizes."""
import numpy as np
from PIL import Image

from paint import atlas

# Each strip runs from the front over the flank to the back. The stock
# swatches occupy the top left. UVs stop inside the edge texels at the seams.
TORSO = (0, 128, 256, 128, .84, 2.19)
ARM = (128, 0, 128, 72, .93, 2.15)
THIGH = (128, 72, 128, 56, .27, 1.14)


def unwrap(mesh, vertices, chart, path=None):
    x, y, z = np.asarray(mesh.points[vertices]).T
    left, top, width, height, bottom, crown = chart
    if path is not None:
        # The arm and leg bend forward. Follow the centre of each section.
        path = path[np.argsort(path[:, 1])]
        x = abs(x) - np.interp(y, path[:, 1], abs(path[:, 0]))
        z = z - np.interp(y, path[:, 1], path[:, 2])
    u = np.arctan2(abs(x), z) / np.pi
    v = np.clip((crown - y) / (crown - bottom), 0, 1)
    # All UVs, including the stock swatches, are halved once after sculpting.
    mesh.uv[vertices] = list(zip((left + .5 + u*(width-1))/128,
                                 (top + .5 + v*(height-1))/128))


def wash(x, center, width):
    return np.exp(-((x - center) / width)**2)


def trunk(u, y):
    # A single broad shelf crosses the sternum. Its lower edge curves up into
    # the armpit, deepening towards the arm. Keep the medial edge open.
    arch = 1.61 - .028*wash(u,.13,.085) + .21*(u/.44)**2
    front = wash(u, .14, .26)
    value = 29*front*wash(y, arch+.13, .16) - 33*front*wash(y, arch, .041)
    value += 14*wash(u,.17,.19)*wash(y,2.035-.16*u,.045)
    value -= 21*wash(u,0,.027)*wash(y,1.76,.18)
    # Rectus and oblique planes meet under the rib arch. Short, inclined
    # intersections taper before the side wall and lower belly.
    inner = wash(u,.094,.084)
    value += 24*inner*wash(y,1.36,.24) - 16*wash(u,0,.021)*wash(y,1.37,.19)
    for level, tilt in [(1.48,.29), (1.33,-.20), (1.18,-.34)]:
        value -= 31*inner*wash(y,level+tilt*u,.027)
    value -= 21*wash(u,.16+.22*(y-1.23),.028)*wash(y,1.35,.24)
    value += 18*wash(u,.21+.38*(y-1.27),.066)*wash(y,1.36,.22)
    # The sweep of the latissimus narrows towards the hip. The scapula
    # changes plane above it. The spinal groove ends between the two blades.
    value += 27*wash(u,.65+.21*(1.67-y),.093)*wash(y,1.55,.29)
    blade = 1.54 + 1.4*abs(u-.79)
    value += 32*wash(u,.81,.145)*wash(y,blade+.15,.14)
    value -= 30*wash(u,.80,.132)*wash(y,blade,.045)
    value += 19*wash(u,.88+.48*(y-1.95),.11)*wash(y,2.03,.15)
    value -= 30*wash(u,1,.028)*wash(y,1.72,.38)
    value += 17*wash(u,.94,.037)*wash(y,1.30,.26)
    return value


def arm(u, y):
    # The deltoid tapers above the elbow between the biceps and triceps.
    edge = 1.70 + .95*(u-.48)**2
    value = 36*wash(u,.46,.39)*wash(y,edge+.20,.17)
    value -= 35*wash(u,.47,.33)*wash(y,edge,.050)
    value += 28*wash(u,.13+.24*(y-1.58),.14)*wash(y,1.62,.24)
    value += 25*wash(u,.83,.15)*wash(y,1.66,.25)
    value -= 21*wash(u,.44+.34*(y-1.55),.070)*wash(y,1.51,.19)
    value += 24*wash(u,.41+.68*(y-1.27),.13)*wash(y,1.30,.18)
    return value


def thigh(u, y):
    # The outer quadriceps sweeps around the knee and the hamstring forks
    # above its back. The darkest turn sits in the hollow behind the knee.
    value = 32*wash(u,.22+.38*(y-.74),.17)*wash(y,.83,.22)
    value += 21*wash(u,.50+.32*(y-.74),.12)*wash(y,.78,.26)
    value -= 24*wash(u,.38+.39*(y-.74),.062)*wash(y,.80,.22)
    value += 23*wash(u,.81,.15)*wash(y,.85,.23)
    value -= 28*wash(u,.90,.09)*wash(y,.65,.081)
    value += 16*wash(u,.66,.17)*wash(y,.49,.11)
    return value


def skin(collector=False):
    accents = {"sulphur": "ffcc79", "blue": "b49473"}
    if collector:
        accents.update(brass="8f714c", wick="c5b295", sulphur="ffd693")
    sheet = Image.new("RGB", (256,256))
    sheet.paste(atlas("umber", accents))
    for chart, painter in [(TORSO,trunk), (ARM,arm), (THIGH,thigh)]:
        left, top, width, height, bottom, crown = chart
        py, px = np.mgrid[:height, :width]
        u = px/(width-1)
        y = crown - py/(height-1)*(crown-bottom)
        tone = painter(u,y)
        # Rubbed umber lightens to warm ochre at the high planes. The fine
        # grain belongs to the hide and crosses the turn between muscles.
        tone += 2.1*np.sin(px*.31+py*.17) + ((19*px+47*py+7*px*py)%17-8)*.39
        rgb = [100,61,46] + tone[:,:,None]*[1,.76,.53]
        sheet.paste(Image.fromarray(np.uint8(np.clip(rgb,0,255))), (left,top))
    return sheet
