"""Read the authored, dressed templates in memory, including their hanging lamps."""
from pathlib import Path
import sys

source = Path(__file__).resolve().parents[1]/"expedition_templates"
sys.path.insert(0,str(source))
from sources import stilled_seam, second_shift, last_mint
import registry


def measure():
    rooms = {}
    for room,source_module in (("seam",stilled_seam),("shift",second_shift),("mint",last_mint)):
        t = source_module.build()
        _,_,_,_,x,y,z = next(row for row in t.encounters if row[0]=="boss")
        roof = next(h for h in range(y,t.sy) if registry.walkable(t.get(x,h,z)))
        first_prop = []
        for xx in range(x-1,x+2):
            for zz in range(z-1,z+2):
                first_prop.append(next(h-y for h in range(y+1,t.sy) if t.get(xx,h,zz)!="air"))
        rooms[room] = dict(marker=(x,y,z),roof=roof-y,overhead=min(first_prop))
    # The court's roll study crosses the middle east–west. Both adjacent rows
    # must exist along the whole route to carry the draft's two-node body.
    floor = stilled_seam.build.last["heights"]
    owners = stilled_seam.build.last["owner"]
    rows = [[floor[x,z] for x in range(54,80) if owners.get((x,z))=="court"] for z in (107,108)]
    assert all(len(row)==26 for row in rows)
    assert all(abs(a-b)<=1 for row in rows for a,b in zip(row,row[1:]))
    rooms["seam"]["section"] = (min(map(min,rows)),max(map(max,rows)))
    return rooms
