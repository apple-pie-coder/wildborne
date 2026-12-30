#!/usr/bin/env python3
"""What one defends oneself with: assets/items/fight.glb. A shield of raw hide on a frame of
rods, tusks and the helmet made of them, and a spear with a cast copper head. All shapes are our own.
"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from build_crafted import HOLD, V, cross_lash, handle, lathe, moved, rope, wound, wrap
from build_finds import cast, smooth
from build_hunt import TOP, TAU, cloud, furred, picture
from build_nature import Mesh, OUT, end_grain, graded, merge, prim, rot, tex, unit
from build_water import leather
from glb import Builder

def tusk(length, r, curl=1.9):
    """A boar's tusk: three-sided, bent into part of a circle, sharp at the end. Starts at the origin, grows up."""
    s = np.linspace(0, 1, 18); a = s*curl; R = length/curl; path = np.stack([R*(1-np.cos(a)), R*np.sin(a), 0*s], 1); rad = r*np.interp(s, [0, .1, .6, .9, 1], [.92, 1, .86, .42, .04]); return Mesh().tube(path, rad, 10, (1, 1.5)).disc(path[0], [0, -1, 0], rad[0], 10)

def skin(rng):
    """Raw hide stretched and dried: pale, with darker blotches and the spine down the middle."""
    y, x = np.mgrid[0:512, 0:512]/512; c = cloud(rng, 5)*.55+cloud(rng, 13)*.30+cloud(rng, 50)*.15; spine = np.exp(-((x-.5+.02*(cloud(rng, 6)-.5))/.09)**2); a = V(.62, .47, .30)*(.62+.62*c)[..., None]; a = a+(V(.33, .20, .11)-a)*(spine*(.35+.5*cloud(rng, 22))+.45*np.clip(cloud(rng, 7)*3-1.9, 0, 1))[..., None]; return picture(a)

def dome(R, high, rings=16, sides=64, back=False, thick=.006):
    """A round, bulging face towards +Z, drawn in a little between the pegs of its rim."""
    a = np.linspace(0, TAU, sides+1); P, N, U = [], [], []
    for q in np.linspace(0, 1, rings):
        for t in a:
            r = R*q*(1+.012*np.cos(t*12)*q**6); z = high*(1-q**2.2)-(thick if back else 0)+.0025*np.sin(t*5+q*7)*q*(1-q); P.append((np.sin(t)*r, np.cos(t)*r, z)); n = unit(V(np.sin(t)*high*2.2*q**1.2, np.cos(t)*high*2.2*q**1.2, R)); N.append(-n if back else n); U.append((.5+np.sin(t)*q*.48, .5+np.cos(t)*q*.48))
    k = sides+1; t = np.array([(i*k+j, i*k+j+1, (i+1)*k+j, i*k+j+1, (i+1)*k+j+1, (i+1)*k+j) for i in range(rings-1) for j in range(sides)]).reshape(-1, 3); P, N = np.array(P), np.array(N); return Mesh().add(P, N, np.array(U), wound(P, N, t))

def build():
    rng = np.random.default_rng(71); b = Builder(); r = rng
    stick = b.material("peeled_wood", graded(tex("bark_brown_02/diffuse.jpg", 512), (1.25, 1.02, .78), .45, 1.05), tex("bark_brown_02/nor_gl.jpg", 512), .82); end = b.material("cut_end", end_grain(rng), rough=.9); cord = b.material("cord", rough=.95, factor=(.30, .225, .115, 1))
    raw = b.material("raw_hide", skin(np.random.default_rng(8)), rough=.66, double=True); hair = b.material("hide_hair", furred((.30, .20, .13), np.random.default_rng(9)), rough=.95, double=True); sheet = leather(); tan = b.material("leather", sheet, rough=.62, double=True); dark = b.material("dark_leather", graded(sheet, (.72, .70, .70), 1., .62), rough=.6, double=True)
    n = 256; ivory = V(.80, .72, .55)*(.80+.30*cloud(np.random.default_rng(3), 6, n)+.10*np.sin(np.mgrid[0:n, 0:n][1]/n*TAU*9))[..., None]; bone = b.material("tusk", picture(ivory), rough=.36)
    v = sum(cloud(np.random.default_rng(5), k, n)*a for k, a in ((4, .5), (12, .3), (40, .2))); copper = b.material("copper", picture(V(.80, .40, .235)*(.62+.6*v)[..., None]), rough=.34); b.j["materials"][copper]["pbrMetallicRoughness"]["metallicFactor"] = .85
    # ---- a round shield, held by a grip across its middle. The front looks along +Z, the grip is upright at the origin.
    R, high, off = .335, .050, .062; face = moved(dome(R, high), at=(0, 0, off)); inner = moved(dome(R*.985, high, back=True), at=(0, 0, off)); a = np.linspace(0, TAU, 73)
    rim = Mesh().tube(np.stack([np.sin(a)*R*(1+.012*np.cos(a*12)), np.cos(a)*R*(1+.012*np.cos(a*12)), np.full(73, off-.002)+.002*np.sin(a*4)], 1), np.full(73, .0135), 9, (1, 6))
    spokes = Mesh()
    for k in range(-2, 3):
        x = k*.105; h = np.sqrt((R*.98)**2-x*x); y = np.linspace(-h, h, 11); q = np.hypot(x, y)/R; z = off+high*(1-np.clip(q, 0, 1)**2.2)-.017
        spokes.tube(np.stack([np.full(11, x), y, z], 1), np.full(11, .0075), 8, (1, 2)); spokes.tube(np.stack([y, np.full(11, x), z-.013], 1), np.full(11, .0070), 8, (1, 2))
    grip = Mesh().tube([V(0, -.20, off+high*.55-.022), V(0, -.105, .010), V(0, -.05, .0), V(0, .05, .0), V(0, .105, .010), V(0, .20, off+high*.55-.022)], [.012, .0145, .015, .015, .0145, .012], 10, (1, 1.5)); lash = merge(*[wrap((np.sin(t)*R*1.0, np.cos(t)*R*1.0, off-.002), .0150, .020, 4, (np.cos(t), -np.sin(t), 0), .0026) for t in np.arange(12)*TAU/12+TAU/24], wrap((0, 0, 0), .0155, .085, 15, (0, 1, 0), .0028), *[wrap((0, s*.20, off+high*.55-.020), .0135, .018, 4, (1, 0, 0), .0026) for s in (-1, 1)])
    # Tufts of hair left on around the edge, and four tusks on the front.
    tuft = Mesh()
    for t in np.linspace(0, TAU, 150, endpoint=False):
        q = R*(.93+.05*r.random()); s = V(np.sin(t)*q, np.cos(t)*q, off+high*(1-(q/R)**2.2)); out = V(np.sin(t), np.cos(t), .12)+r.normal(0, .18, 3); tuft.tube([s, s+out*.022, s+out*.040+V(0, -.012, 0)], [.0042, .0030, .0006], 4, (.3, .2))
    studs = merge(*[moved(tusk(.10, .0085), rot([0, 0, 1], -t-.9), (np.sin(t)*.120, np.cos(t)*.120, off+high*.90+.004)) for t in np.arange(4)*TAU/4]); tied = merge(*[wrap((np.sin(t+.2)*.120, np.cos(t+.2)*.120, off+high*.90+.003), .0100, .010, 3, (np.cos(t), -np.sin(t), 0), .0022) for t in np.arange(4)*TAU/4])
    b.mesh("hide_shield", [prim(b, face, raw), prim(b, inner, hair), prim(b, merge(rim, spokes, grip), stick), prim(b, merge(lash, tied), cord), prim(b, tuft, hair), prim(b, studs, bone)])
    # ---- tusks as they come from the boar
    pair = [moved(tusk(.135, .0095), rot([0, 1, 0], y)@rot([1, 0, 0], np.pi/2), at) for y, at in ((.3, (-.035, .010, .05)), (2.7, (.045, .010, -.035)), (1.5, (-.02, .026, .0)))]; b.mesh("tusk", [prim(b, merge(*pair[:2]), bone)])
    # ---- the helmet, in the axes of the head bone like the hat: a leather cap with rows of split tusks
    cap = [(.112, .002), (.1135, .030), (.1105, .060), (.099, .092), (.078, .116), (.046, .131), (.0, .137)]; shell = lathe(cap, 44, (5, 5), .006, 5); lining = lathe([(x-.004 if x > .004 else 0, y-.003) for x, y in cap][::-1], 44, (5, 5), .006, 5); rows = Mesh(); C = np.array(cap)
    for row, (low, up, count, flip) in enumerate(((.006, .046, 30, 1), (.040, .080, 28, -1), (.074, .110, 23, 1), (.104, .130, 15, -1))):
        for k in range(count):
            t = (k+.5*(row % 2))/count*TAU; s = np.linspace(0, 1, 9); y = low+(up-low)*s; rad = np.interp(y, C[::-1, 1][::-1], C[:, 0])+.0045; lean = flip*(.10*np.sin(s*np.pi)+.05*s)*(1+row*.35); w = TAU*.0125*np.interp(s, [0, .5, .85, 1], [.95, 1.0, .72, .25])*(.112/rad.mean())**.2
            rows.tube(np.stack([np.sin(t+lean)*rad, y, np.cos(t+lean)*rad], 1), np.maximum(w*.093, .0012), 7, (.6, .8))
    knob = merge(moved(tusk(.075, .0075, 1.3), rot([0, 0, 1], .25)@rot([0, 1, 0], np.pi/2), (0, .132, .004))); t = np.linspace(0, TAU, 60); bands = merge(*[rope(np.stack([np.sin(t)*(np.interp(y, C[:, 1], C[:, 0])+.007), 0*t+y, np.cos(t)*(np.interp(y, C[:, 1], C[:, 0])+.007)], 1), .0024) for y in (.004, .045, .081, .111)])
    flap = Mesh()
    for s in (-1, 1):  # Cheek pieces hang before the ears.
        P = []; N = []; U = []
        for i, y in enumerate(np.linspace(.012, -.098, 8)):
            wide = np.interp(i, [0, 4, 7], [.040, .034, .012])
            for j, x in enumerate(np.linspace(-1, 1, 6)): t0 = s*1.42+x*wide/.108; rr = np.interp(y, [-.10, -.03, .012], [.079, .100, .114]); P.append((np.sin(t0)*rr, y, np.cos(t0)*rr*1.02+.006)); N.append((np.sin(t0), 0, np.cos(t0))); U.append((x*.2, y*4))
        T = np.array([(i*6+j, i*6+j+1, (i+1)*6+j, i*6+j+1, (i+1)*6+j+1, (i+1)*6+j) for i in range(7) for j in range(5)]).reshape(-1, 3); P, N = np.array(P), np.array(N, float); flap.add(P, N, np.array(U), wound(P, N, T))
    hem = Mesh().tube(np.stack([np.sin(t)*.1145, 0*t+.001, np.cos(t)*.1145], 1), np.full(60, .0055), 8, (1, 5)); b.mesh("tusk_helmet", [prim(b, merge(shell, lining, flap), tan), prim(b, hem, dark), prim(b, merge(rows, knob), bone), prim(b, bands, cord)])
    # ---- the copper spear: a leaf-shaped head with a rib, on the same shaft as the other one
    p, h, e = handle(1.92, .0150, .0125, 21, .014); up = lambda m: moved(m, at=(0, TOP, 0)); leaf = smooth([(.0, -.011), (.045, -.014), (.085, -.031), (.125, -.029), (.215, -.002), (.222, .0), (.215, .002), (.125, .029), (.085, .031), (.045, .014), (.0, .011), (.0, -.011)], 60)[:-1]; top = p[-1]
    head = merge(moved(cast(leaf, .0060, .0026), rot([0, 1, 0], np.pi/2), (0, 0, 0)), Mesh().tube([V(0, -.02, 0), V(0, .06, 0), V(0, .13, 0), V(0, .205, 0)], [.0165, .0110, .0062, .0015], 12, (1, 1))); b.mesh("copper_spear", [prim(b, up(h), stick), prim(b, up(e), end), prim(b, up(moved(head, at=(top[0], 1.885, top[2]))), copper), prim(b, up(merge(wrap((top[0], 1.835, top[2]), .0150, .060, 10), wrap((top[0], .92, top[2]), .0150, .16, 24))), cord)])
    b.save(OUT+"items/fight.glb")

if __name__ == "__main__": build()
