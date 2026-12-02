"""Opaque mineral, hide and cloth swatches, painted at 32 pixels per material."""
from io import BytesIO

import numpy as np
from PIL import Image
from sculpt import TILES

# A shared mid-tone family, restrained edges and a small cue in each palette.
# Entries follow the named material slots in the picked maquettes.
PALETTES = {
    "slate": ("36373b 43464a 50565b 636769 666867 303539 322926 424a49 "
              "54575a 383b40 777878 545558 61676a 4f5458 25282a 4b4d4e"),
    "umber": ("332724 603c2c 453931 76543e 886944 9c6240 b69b74 60422d "
              "57372f 392a29 967b65 674535 7b6e61 514943 261f20 70634b"),
    "mourning": ("322736 493642 4d424d 70616b 756666 77545a 9f8a88 50464d "
                 "51334d 362536 a99699 67555d 776b74 514955 29222d 6a5a64"),
}


def atlas(family, overrides=None):
    colours = dict(zip(TILES, PALETTES[family].split(), strict=True))
    colours.update(overrides or {})
    y,x = np.mgrid[:32,:32]
    image = np.empty((128,128,3),np.uint8)
    for i,mat in enumerate(TILES):
        # Sparse mineral inclusions / leather pores over a broad hand-rubbed highlight.
        grain = (x*37 + y*71 + x*y*17 + i*31) % 103
        d = np.rint(3*np.sin((x+y*.6+i)*.15) + 2*np.cos((y-x*.2)*.23))
        d += np.where(grain<8,-6,np.where(grain>98,5,0))
        rgb = np.array(list(bytes.fromhex(colours[mat])))
        tile = np.clip(rgb+d[:,:,None],0,255)
        image[(i//4)*32:(i//4+1)*32,(i%4)*32:(i%4+1)*32] = tile
    return Image.fromarray(image)


def png(im):
    buf = BytesIO()
    im.save(buf,"PNG",compress_level=9)
    return buf.getvalue()
