#!/usr/bin/env python3
"""Builds what looks after the body and what is left of food: assets/items/care.glb with the
splint, the nettle poultice and spoiled food. All shapes are our own.
"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from build_nature import Mesh, OUT, SRC, end_grain, graded, lump, merge, prim, rot, tex, unit
from build_crafted import V, moved, rope, wrap
from glb import Builder, Gltf
q = np.random.default_rng

def cloth():
    """Coarse weave of plant fibre."""
    r = q(5); y, x = np.mgrid[0:256, 0:256]; weave = .5+.25*np.sin(x*np.pi/4)*np.sign(np.sin(y*np.pi/4))+.25*np.sin(y*np.pi/4)*np.sign(np.sin(x*np.pi/4)); n = np.asarray(Image.fromarray((r.random((20, 20))*255).astype(np.uint8)).resize((256, 256), Image.BICUBIC), float)/255; c = V(.70, .64, .48)*(.62+.36*weave[..., None])*(.86+.24*n[..., None]); return Image.fromarray((c*255).clip(0, 255).astype(np.uint8))

def mould():
    """Brown mush with grey-green patches."""
    r = q(6); n = sum(np.asarray(Image.fromarray((r.random((k, k))*255).astype(np.uint8)).resize((256, 256), Image.BICUBIC), float)/255*a for k, a in ((6, .5), (15, .3), (44, .2))); f = np.clip((n-.50)*7, 0, 1)[..., None]; c = V(.20, .125, .065)*(.7+.7*n[..., None])*(1-f)+V(.42, .47, .38)*(.75+.5*r.random((256, 256, 1)))*f; return Image.fromarray((c*255).clip(0, 255).astype(np.uint8))

def build():
    rng = q(23); b = Builder(); peeled = b.material("peeled_wood", graded(tex("bark_brown_02/diffuse.jpg", 512), (1.25, 1.02, .78), .45, 1.05), tex("bark_brown_02/nor_gl.jpg", 512), .82); end = b.material("cut_end", end_grain(rng), rough=.9); cord = b.material("cord", rough=.95, factor=(.30, .225, .115, 1)); weave = b.material("fibre_cloth", cloth(), rough=.95)
    # ---- the splint: two peeled sticks with cord around them
    r = q(2); wood, ends = Mesh(), Mesh()
    for s in (-1, 1): p = np.stack([s*.026+r.normal(0, .0016, 9), .017+r.normal(0, .0012, 9), np.linspace(-.17, .17, 9)+s*.006], 1); wood.tube(p, np.full(9, .0125)*(1+r.normal(0, .05, 9)), 12, (1, .3)); ends.disc(p[0], [0, 0, -1], .0122, 12).disc(p[-1], [0, 0, 1], .0122, 12)
    ties = merge(*[moved(wrap((0, 0, 0), .0145, .030, 5, (0, 0, 1), .0034, 2.75), at=(0, .017, z)) for z in (-.105, .0, .105)], rope([(.02, .032, .105), (.055, .012, .135), (.072, .005, .165), (.060, .005, .195)], .0034)); b.mesh("splint", [prim(b, wood, peeled), prim(b, ends, end), prim(b, ties, cord)])
    # ---- the poultice: crushed leaves on a folded cloth
    r = q(8); pad = Mesh()
    for i in range(3): p, n, u, t = lump(r, V(.062-.004*i, .0062, .048-.003*i), 12, .03, 5); k = rot([0, 1, 0], r.normal(0, .10)); pad.add(p@k.T+[0, .006+i*.0085, 0], n@k.T, p[:, [0, 2]]*11, t)
    leaf_pic = Image.open(Gltf(SRC+"nettle_plant/nettle_plant.gltf").image(0)).convert("RGB"); crushed = Mesh()
    for i in range(60): an = r.random()*6.28; rr = .036*np.sqrt(r.random()); p, n, u, t = lump(r, V(1, .28, r.uniform(.4, .8))*r.uniform(.006, .013), 6, .25, 6); k = rot([0, 1, 0], r.random()*6.28)@rot([0, 0, 1], r.normal(0, .35)); crushed.add(p@k.T+[np.cos(an)*rr*1.15, .030+.007*(1-(rr/.036)**2)+r.random()*.002, np.sin(an)*rr*.85], n@k.T, u*.2+r.random(2), t)
    b.mesh("nettle_poultice", [prim(b, pad, weave), prim(b, crushed, b.material("crushed_leaf", rough=.55, factor=(.075, .135, .028, 1)))])
    # ---- food gone bad: a sunken heap with mould on it
    r = q(14); heap = Mesh()
    for i in range(46): lay = i/46; an = i*2.4+r.normal(0, .3); rr = .062*np.sqrt(r.random())*(1-.5*lay); s = r.uniform(.013, .024); p, n, u, t = lump(r, V(1, .62, .85)*s, 8, .18, 9); k = rot([0, 1, 0], r.random()*6.28); heap.add(p@k.T+[np.cos(an)*rr, s*.45+.030*(1-(rr/.062)**2)*lay, np.sin(an)*rr], n@k.T, u*.35+r.random(2), t)
    b.mesh("spoiled_food", [prim(b, heap, b.material("mouldy", mould(), rough=.7))])
    b.save(OUT+"items/care.glb")

if __name__ == "__main__": build()
