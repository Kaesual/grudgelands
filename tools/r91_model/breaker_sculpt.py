"""Continuous chest and facial planes for the two bridge demons, in sculpt space."""
import numpy as np

from breaker_hide import ARM, TORSO, unwrap


def remove_parts(mesh, parts):
    """Compact the original cast after binding, retaining weights on the surviving faces."""
    keep = np.ones(len(mesh.points), dtype=bool)
    for part in parts:
        keep[part.vertices] = False
    remap = np.cumsum(keep) - 1
    mesh.tris = [tuple(remap[i] for i in tri) for tri in mesh.tris if keep[tri[0]]]
    for field in ("points", "normals", "uv", "weights"):
        setattr(mesh, field, [v for i, v in enumerate(getattr(mesh, field)) if keep[i]])
    mesh.parts.clear()


def ribcage(m):
    # From sternum around the flank to the spine. Each row crosses both muscles.
    # The lower pectoral edge climbs into the armpit; the back peaks at the scapula.
    rows = [
        [(0,.86,.22),(.19,.85,.23),(.31,.85,.16),(.38,.85,.04),(.38,.85,-.13),(.23,.88,-.29),(0,.88,-.31)],
        [(0,1.20,.31),(.20,1.19,.28),(.36,1.25,.19),(.43,1.26,.04),(.43,1.24,-.16),(.26,1.23,-.33),(0,1.22,-.36)],
        [(0,1.52,.40),(.26,1.47,.36),(.48,1.48,.24),(.55,1.47,.07),(.56,1.52,-.17),(.34,1.45,-.34),(0,1.46,-.37)],
        [(0,1.72,.44),(.26,1.62,.50),(.52,1.66,.40),(.68,1.75,.17),(.70,1.73,-.17),(.43,1.62,-.43),(0,1.62,-.36)],
        [(0,1.88,.45),(.28,1.89,.53),(.56,1.92,.43),(.77,1.94,.18),(.77,1.94,-.13),(.46,1.93,-.45),(0,1.94,-.37)],
        [(0,2.025,.32),(.28,2.00,.38),(.56,2.06,.24),(.70,2.07,.04),(.68,2.05,-.16),(.39,2.08,-.32),(0,2.12,-.28)],
        [(0,2.17,.23),(.14,2.16,.19),(.23,2.15,.12),(.25,2.15,.01),(.23,2.15,-.11),(.14,2.18,-.21),(0,2.19,-.22)],
    ]
    start = len(m.points)
    for low,high in zip(rows,rows[1:]):
        for i in range(len(low)-1):
            for side in (-1, 1):
                # Match the diagonal across the sternum as well as the outline.
                quad = np.array([low[i],low[i+1],high[i+1],high[i]]) * [side,1,1]
                for tri in (quad[[0,1,2]],quad[[0,2,3]]):
                    weights = [{"Hips" if y <= 1.26 else "Chest":1} for _,y,_ in tri]
                    m.face(tri, "slag", tri.mean(axis=0)*[1,0,1], weights)
    # Light travels across the stretched hide, with harder turns at the
    # underside of the muscle. Keep the end caps and other castings faceted.
    adjacent = {}
    for pt,normal in zip(m.points[start:],m.normals[start:]):
        adjacent.setdefault(tuple(pt),[]).append(normal)
    for i in range(start,len(m.points)):
        normal = m.normals[i]
        near = [n for n in adjacent[tuple(m.points[i])] if n @ normal > .6]
        softened = normal*.32 + np.mean(near,axis=0)*.68
        m.normals[i] = softened / np.linalg.norm(softened)
    for row, up, bone in [(rows[0], -1, "Hips"), (rows[-1], 1, "Chest")]:
        ring = list(row) + [(-x,y,z) for x,y,z in row[-2:0:-1]]
        m.face(ring, "slag", (0,up,0), [{bone:1}]*len(ring))


def second_brow(m):
    for side in (-1,1):
        # A heavy supraorbital plane leaves the small bright eye exposed.
        m.plate([(side*.040,2.327,.363),(side*.150,2.333,.343),
                 (side*.201,2.378,.304),(side*.058,2.361,.364)], "wick", .010, "ink")
        m.tube([(side*.025,2.375,.355),(side*.132,2.397,.326),
                (side*.238,2.421,.259),(side*.278,2.39,.157)],
               [.036,.057,.061,.029],"slag",5)


def recast(rig, obsolete, cast):
    m = rig.mesh
    remove_parts(m, obsolete)
    start = len(m.points)
    ribcage(m)
    rig.torso_vertices = slice(start, len(m.points))
    if cast == 3:
        unwrap(m, slice(start,None), TORSO)
    for side, bone in [(-1, "ArmR"), (1, "ArmL")]:
        # A long descending deltoid has its widest plane at the shoulder,
        # then tapers down the existing upper-arm path.
        m.anchor = {bone: 1}
        m.loft([(side*x,y,z,rx,rz) for x,y,z,rx,rz in [
            (.96,1.63,.045,.15,.15),(.88,1.77,.04,.235,.245),(.79,1.99,.00,.29,.31),
            (.72,2.115,-.04,.22,.21),(.65,2.14,-.06,.12,.12)]], "slag", 7)
        if cast == 3:
            cap = m.parts[-1]
            unwrap(m, cap.vertices, ARM, cap.path)
    m.anchor = {"Head": 1}
    m.loft([(0,2.075,.18,.13,.14),(0,2.17,.225,.21,.205),
            (0,2.29,.115,.267,.233),(0,2.39,.065,.285,.248),
            (0,2.52,.018,.213,.197),(0,2.56,-.010,.136,.14)], "slag", 8)
    rig.skull_vertices = m.parts[-1].vertices
    if cast == 2:
        second_brow(m)
    else:
        snarl(m)
    m.anchor = {"Hips": 1}
    m.plate([(-.22,1.27,.303),(.22,1.27,.303),(.17,.91,.285),
             (.015,.71,.30),(-.155,.85,.30)], "veil", .063, "iron")


def snarl(m):
    # Columns run from the bridge to the temple. The lower brow and the eye
    # share an edge so the glare survives the low, upward player camera.
    for side in (-1, 1):
        reflect = np.array([side, 1, 1])
        crown = np.array([(.012,2.45,.281),(.125,2.493,.240),(.238,2.49,.162),(.259,2.44,.085)])
        ridge = np.array([(.010,2.372,.411),(.112,2.427,.389),(.216,2.472,.304),(.280,2.454,.161)])
        lid   = np.array([(.034,2.314,.403),(.120,2.363,.387),(.213,2.415,.307),(.255,2.434,.209)])
        eye   = np.array([(.034,2.314,.403),(.120,2.313,.379),(.213,2.369,.301),(.255,2.434,.209)])
        cheek = np.array([(.046,2.287,.367),(.130,2.274,.362),(.223,2.321,.275),(.266,2.39,.151)])
        for top, bottom, mat in [(crown,ridge,"clay"), (ridge,lid,"slag"),
                                 (lid,eye,"sulphur"), (eye,cheek,"basalt")]:
            for i in range(3):
                face = [top[i], top[i+1], bottom[i+1], bottom[i]]
                # At either end of the eye the two lids meet at a point.
                unique = list(dict.fromkeys(tuple(p) for p in face))
                m.face(np.array(unique)*reflect, mat, (side*.35,.05,1))
        m.face(np.array([cheek[1],cheek[2],cheek[3],(.23,2.242,.240)])*reflect,
               "slag", (side,0,1))
        # A wedge at the bridge hooks over the muzzle between the eyes.
        m.face(np.array([ridge[0],(.0,2.375,.420),(.0,2.253,.437),
                         (.064,2.272,.386)])*reflect, "clay", (side,0,1))

        # Wrap the mouth around the projecting jaw. One corner rises higher,
        # lifting the upper lip to show a short, dull canine on that side.
        lift = .031 if side == 1 else 0
        lip = np.array([(0,2.178,.439),(.090,2.181,.434),
                        (.163,2.199+lift,.384),(.218,2.225+lift,.310)])
        lower = np.array([(0,2.165,.440),(.090,2.150,.437),
                          (.163,2.162+lift,.389),(.218,2.225+lift,.310)])
        for i in range(3):
            corners = [lip[i],lip[i+1],lower[i]] if i == 2 else [lip[i],lip[i+1],lower[i+1],lower[i]]
            m.face(np.array(corners)*reflect, "ink", (side*.35,0,1))
        m.face(np.array([(.118,2.189+lift*.48,.419),(.164,2.200+lift,.386),
                         (.147,2.158+lift*.48,.410)])*reflect, "blue", (side*.45,0,1))
