"""Native 16-texel material tiles. Faces keep their nearest-neighbour pixels."""
from PIL import Image, ImageDraw

# Base, shadow and cut edge. The last three tiles address the heat register.
PALETTE = {
    "shale": ("353e47","2f3841","465159"),
    "flint": ("657782","606e78","74828a"),
    "cleft": ("9babb0","8f9fa3","a6b2b2"),
    "gold": ("dbac51","b78b49","f3d784"),
    "iron": ("39414a","303740","505962"),
    "steel": ("858b8b","747b7d","a2a7a4"),
    "char": ("282a30","22232a","393a3e"),
    "copper": ("ac7f52","906e50","c39a70"),
    "coat": ("2f4a47","2a4240","49625a"),
    "linen": ("918a72","817c66","aba48c"),
    "bone": ("dfd3ae","c4bb9f","f2e5c3"),
    "ink": ("2a2624","242225","403832"),
    "violet": ("544666","463a57","837497"),
    "bar1": ("ed884b","cb6238","ffd18a"),
    "bar2": ("44454a","383b41","53575a"),
    "bar3": ("44454a","383b41","53575a"),
}
TILES = list(PALETTE)


def paint(heat=0):
    image = Image.new("RGB",(64,64))
    d = ImageDraw.Draw(image)
    for i,(name,colors) in enumerate(PALETTE.items()):
        if name in ("bar2","bar3") and heat >= int(name[-1])-1:
            colors = PALETTE["bar1"]
        base,shadow,edge = ["#"+c for c in colors]
        x,y = i%4*16,i//4*16
        d.rectangle((x,y,x+15,y+15),fill=base)
        if name in ("shale","flint","cleft"):
            # A flake scar has a long sharp lip and a short step below it.
            d.polygon([(x+2,y+10),(x+6,y+6),(x+13,y+4),(x+8,y+8)],fill=shadow)
            d.line([(x+2,y+9),(x+5,y+6),(x+10,y+5)], fill=edge)
        elif name == "linen":
            for row,width in [(4,10),(7,8),(10,9)]:
                d.line((x+row,y+3,x+row,y+width),fill=shadow)
                d.point((x+row,y+width+2),fill=shadow)
        elif name in ("coat","violet"):
            d.line((x+2,y+2,x+2,y+14),fill=shadow)
            d.line((x+12,y+11,x+13,y+11),fill=edge)
        else:
            d.line((x+2,y+3,x+5,y+3),fill=edge)
            d.line((x+10,y+12,x+13,y+12),fill=shadow)
    return image
