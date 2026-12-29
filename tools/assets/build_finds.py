#!/usr/bin/env python3
"""Clay, leather, copper and what is made of them: assets/items/finds.glb.

Things lie on the ground at y 0. Tools stand upright with the place of the hand at y 0.044
before the axis, like all others in build_crafted.py.
"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from build_nature import Mesh, OUT, end_grain, graded, lump, merge, prim, rot, tex, unit
from build_crafted import HOLD, V, cross_lash, handle, lathe, moved, rope, wound, wrap
from build_building import block
from build_places import clay_picture, smooth
from build_water import leather
from glb import Builder, normals
q = np.random.default_rng


def lumps(seed, places, size, rough=.3, sub=12, uv=.5):
    r = q(seed); m = Mesh()
    for at in places: p, n, u, t = lump(r, V(*size)*r.uniform(.8, 1.2), sub, rough, 12); w = rot(unit(r.normal(0, 1, 3)), r.uniform(0, 3)); m.add(p@w.T+V(*at), n@w.T, u*uv, t)
    return m

def cast(outline, thick, bevel, bulge=0.):
    """Cast metal: an outline in (y, z) with a rounded edge, thin along X."""
    o = np.array(outline, float); mid = o.mean(0); rings = [(0, 0.), (thick*.5-bevel, 0.), (thick*.5, bevel)]; m = Mesh(); k = len(o)
    d = unit(np.roll(o, -1, 0)-np.roll(o, 1, 0)); inward = np.stack([-d[:, 1], d[:, 0]], 1); inward = np.where(((mid-o)*inward).sum(1, keepdims=True) > 0, inward, -inward)
    for s in (-1, 1):
        P = np.concatenate([np.column_stack([np.full(k, s*x), o+inward*e]) for x, e in rings]+[np.column_stack([np.full(k, s*(thick*.5+bulge)), o*.35+mid*.65]), [[s*(thick*.5+bulge), *mid]]]); t = [(i*k+j, i*k+(j+1) % k, (i+1)*k+j) for i in range(3) for j in range(k)]+[(i*k+(j+1) % k, (i+1)*k+(j+1) % k, (i+1)*k+j) for i in range(3) for j in range(k)]+[(3*k+j, 3*k+(j+1) % k, 4*k) for j in range(k)]; t = np.array(t)
        out = P-V(0, *mid); out[:, 0] *= 3; t = wound(P, out, t); N = normals(P, t); m.add(P, N, P[:, [1, 2]]*5, t)
    return m


def build():
    b = Builder(); sheet = leather(); M = {
     "clay": b.material("wet_clay", clay_picture(base=(.40, .355, .29), seed=79), rough=.6), "fired": b.material("fired_clay", clay_picture(), rough=.88), "bark": b.material("bark", graded(tex("pine_bark/diffuse.jpg", 512), (.92, .86, .82), .55, .85), tex("pine_bark/nor_gl.jpg", 512), .95),
     "bast": b.material("inner_bark", rough=.9, factor=(.42, .235, .12, 1)), "coal": b.material("charcoal", graded(tex("bark_brown_02/diffuse.jpg", 256), (.8, .8, .84), .1, .16), tex("bark_brown_02/nor_gl.jpg", 256), .8), "leather": b.material("leather", sheet, rough=.62, double=True), "dark": b.material("dark_leather", graded(sheet, (.72, .70, .70), 1., .62), rough=.6),
     "fat": b.material("tallow", rough=.42, factor=(.56, .45, .24, 1)), "ore": b.material("copper_ore", graded(tex("aerial_rocks_02/diffuse.jpg", 256), (.34, .66, .52), 1., .72), tex("aerial_rocks_02/nor_gl.jpg", 256), .55), "rock": b.material("ground_stone", graded(tex("aerial_rocks_02/diffuse.jpg", 512), (.82, .86, .92), .25, .7), tex("aerial_rocks_02/nor_gl.jpg", 512), .85),
     "stick": b.material("peeled_wood", graded(tex("bark_brown_02/diffuse.jpg", 512), (1.25, 1.02, .78), .45, 1.05), tex("bark_brown_02/nor_gl.jpg", 512), .82), "end": b.material("cut_end", end_grain(q(3)), rough=.9), "cord": b.material("cord", rough=.95, factor=(.30, .225, .115, 1)), "ash": b.material("ash", graded(tex("burned_ground_01/diffuse.jpg", 512), (1, .98, .96), .25, .9), tex("burned_ground_01/nor_gl.jpg", 512), 1.), "ember": b.material("charred_end", rough=.75, factor=(.030, .029, .031, 1)), "soot": b.material("soot", rough=1., factor=(.02, .018, .016, 1)), "stone": b.material("stone", graded(tex("aerial_rocks_02/diffuse.jpg", 512), sat=.25, gain=.8), tex("aerial_rocks_02/nor_gl.jpg", 512), .95)}
    r = q(5); n = 256; y, x = np.mgrid[0:n, 0:n]; v = sum(np.asarray(Image.fromarray((r.random((k, k))*255).astype(np.uint8)).resize((n, n), Image.BICUBIC), float)/255*a for k, a in ((4, .5), (12, .3), (40, .2))); dents = np.clip(v, 0, 1)[..., None]; M["copper"] = b.material("copper", Image.fromarray((np.clip(V(.80, .40, .235)*(.62+.6*dents), 0, 1)*255).astype(np.uint8)), rough=.34); b.j["materials"][M["copper"]]["pbrMetallicRoughness"]["metallicFactor"] = .85

    # ---- materials
    ball = lumps(1, [(0, .055, 0), (.095, .038, .03), (-.05, .034, .085)], (.075, .055, .068), .12, 18); b.mesh("clay", [prim(b, ball, M["clay"])])
    bark, inner = Mesh(), Mesh(); r = q(2)
    for i in range(5):
        a0 = r.uniform(-.5, .5); a = np.linspace(-1.35, 1.35, 11); R0 = .040+.008*r.random(); L = .15+.03*r.random(); w = rot([0, 1, 0], a0); at = V(r.normal(0, .02), .012+i*.017, (i-2)*.026)
        for m, R1, s in ((bark, R0, 1), (inner, R0-.0035, -1)):
            P = np.array([(xx, .030-np.cos(k)*R1*.62, np.sin(k)*R1) for xx in np.linspace(-L, L, 7) for k in a]); N = np.array([(0, -np.cos(k)*s, np.sin(k)*s) for _ in range(7) for k in a]); t = np.array([(j*11+i_, j*11+i_+1, j*11+i_+11) for j in range(6) for i_ in range(10)]+[(j*11+i_+1, j*11+i_+12, j*11+i_+11) for j in range(6) for i_ in range(10)]); P = P+r.normal(0, .0009, P.shape); m.add(P@w.T+at, N@w.T, np.stack([P[:, 2]*4, P[:, 0]*3], 1), wound(P, N, t))
    b.mesh("alder_bark", [prim(b, bark, M["bark"]), prim(b, inner, M["bast"]), prim(b, wrap((0, .052, 0), .068, .03, 4, (1, 0, 0), .0035, .9), M["cord"])])
    r = q(3); sticks = Mesh(); cuts = Mesh()
    for i in range(11):
        L, R0, a0 = r.uniform(.032, .062), r.uniform(.012, .021), r.uniform(0, np.pi); d = V(np.cos(a0), r.uniform(-.12, .12)+(.25 if i > 7 else 0), np.sin(a0)); d = unit(d); at = V(np.cos(i*2.4)*.024*np.sqrt(min(i, 7)), R0*.85+.026*(i > 7), np.sin(i*2.4)*.024*np.sqrt(min(i, 7))); ph = r.uniform(0, 6.3, 3)
        sticks.tube([at-d*L, at-d*L*.3, at+d*L*.4, at+d*L], lambda k, a, R0=R0, ph=ph: R0*(1+.10*np.sin(a*5+ph[0])+.07*np.sin(a*9+ph[1])+.05*np.sin(k*2+ph[2])), 13, (.5, .35)); cuts.disc(at+d*L, d, R0*.97, 13); cuts.disc(at-d*L, -d, R0*.97, 13)
    b.mesh("charcoal", [prim(b, sticks, M["coal"]), prim(b, cuts, M["ember"])])
    roll = []; th = np.linspace(0, 2*np.pi*2.6, 70); rad = .020+.0085*th/(2*np.pi)*1.5; P = np.concatenate([np.column_stack([np.full(70, x_), rad*np.cos(th)+.058, rad*np.sin(th)]) for x_ in (-.15, -.05, .05, .15)]); N = np.tile(np.column_stack([np.zeros(70), np.cos(th), np.sin(th)]), (4, 1)); t = np.array([(j*70+i, j*70+i+1, j*70+i+70) for j in range(3) for i in range(69)]+[(j*70+i+1, j*70+i+71, j*70+i+70) for j in range(3) for i in range(69)]); U = np.column_stack([np.tile(th*.10, 4), np.repeat([0, .33, .66, 1], 70)]); b.mesh("leather", [prim(b, Mesh().add(P, N, U, wound(P, N, t)), M["leather"]), prim(b, merge(wrap((-.07, .058, 0), .056, .014, 2, (1, 0, 0), .0036), wrap((.07, .058, 0), .056, .014, 2, (1, 0, 0), .0036)), M["cord"])])
    b.mesh("tallow", [prim(b, lathe(smooth([(.0, 0), (.052, .001), (.060, .008), (.057, .040), (.050, .046), (.0, .0475)], 22), 30, (2, 4), .03, 4), M["fat"]), prim(b, moved(lathe(smooth([(.0, 0), (.045, .001), (.052, .007), (.049, .032), (.043, .037), (.0, .038)], 22), 30, (2, 4), .04, 6), rot([0, 0, 1], .10), (.052, .040, .03)), M["fat"])])
    r = q(6); chunk = lumps(6, [(0, .045, 0), (.085, .030, .035), (-.055, .028, .06)], (.062, .046, .052), .38, 14); green = lumps(7, [V(0, .045, 0)+unit(r.normal(0, 1, 3)*[1, .8, 1]+[0, .5, 0])*[.058, .044, .050] for _ in range(26)]+[V(.085, .030, .035)+unit(r.normal(0, 1, 3)+[0, .7, 0])*.040 for _ in range(12)], (.013, .009, .012), .35, 6, .2); b.mesh("copper_ore", [prim(b, chunk, M["rock"]), prim(b, green, M["ore"])])
    bar = lambda at, a: moved(cast([(-.018, -.062), (.004, -.056), (.012, -.050), (.012, .050), (.004, .056), (-.018, .062)], .050, .006), rot([0, 1, 0], a), at); b.mesh("copper", [prim(b, merge(bar((0, .019, 0), .2), bar((.055, .019, .012), -.15), bar((.022, .046, .004), 1.2)), M["copper"])])

    # ---- pots
    wall = lambda out, thick: np.vstack([smooth(out, 34), smooth([(max(x_-thick, 0), y_+(thick if i == 0 else 0)) for i, (x_, y_) in enumerate(out)][::-1], 30)]); pot_out = [(.0, 0), (.055, .001), (.090, .028), (.108, .075), (.100, .125), (.082, .150), (.090, .166)]
    ears = merge(*[Mesh().tube([V(s*.094, .135, 0), V(s*.125, .140, 0), V(s*.132, .118, 0), V(s*.104, .100, 0)], [.0085, .0075, .0075, .009], 9, (1, .1)) for s in (-1, 1)]); b.mesh("clay_pot", [prim(b, lathe(wall(pot_out, .008), 44, (2, 3), .015, 3), M["fired"]), prim(b, ears, M["fired"])])
    jar_out = [(.0, 0), (.13, .002), (.19, .08), (.235, .22), (.232, .36), (.17, .50), (.125, .545), (.145, .585)]; lid = lathe(smooth([(.0, .640), (.018, .640), (.026, .625), (.018, .612), (.06, .606), (.150, .592), (.152, .584), (.0, .580)], 30), 44, (2, 2), .01, 8); b.mesh("storage_jar", [prim(b, lathe(wall(jar_out, .014), 52, (3, 2), .018, 9), M["fired"]), prim(b, lid, M["fired"]), prim(b, rope(np.column_stack([np.cos(np.linspace(0, 12.6, 90))*.152, np.linspace(.520, .534, 90), np.sin(np.linspace(0, 12.6, 90))*.152]), .006), M["cord"])])

    # ---- a lantern: a copper frame with thin scraped hide around a tallow light
    def lamp(name, lit):
        hoop = lambda y_, R1, w: lathe([(R1-.004, y_-w), (R1, y_-w), (R1+.002, y_), (R1, y_+w), (R1-.004, y_+w)], 26, (2, 4)); frame = merge(hoop(.006, .056, .006), hoop(.150, .056, .005), *[Mesh().tube([V(np.cos(a)*.054, .008, np.sin(a)*.054), V(np.cos(a)*.054, .150, np.sin(a)*.054)], [.0032, .0032], 6) for a in np.arange(4)*np.pi/2+.4], lathe(smooth([(.056, .152), (.050, .166), (.026, .184), (.014, .188), (.012, .198), (.0, .200)], 18), 26, (2, 4)), Mesh().disc(V(0, .002, 0), [0, -1, 0], .055, 24), Mesh().disc(V(0, .006, 0), [0, 1, 0], .055, 24)); a = np.linspace(-.2, np.pi+.2, 16); ring = Mesh().tube(np.column_stack([np.cos(a)*.046, .185+np.sin(a)*.060, a*0]), np.full(16, .0028), 6)
        skin = b.material("scraped_hide_"+name, rough=.7, factor=(.62, .30, .09, .78) if lit else (.52, .42, .28, .9), double=True); b.j["materials"][skin]["alphaMode"] = "BLEND"
        if lit: b.j["materials"][skin]["emissiveFactor"] = [.30, .105, .018]
        pane = lathe([(.0515, .012), (.0520, .080), (.0515, .148)], 26, (2, 4)); parts = [prim(b, merge(frame, ring), M["copper"]), prim(b, pane, skin)]
        if lit: glow = b.material("lamp_flame", rough=1., factor=(1., .75, .35, 1)); b.j["materials"][glow]["emissiveFactor"] = [1., .62, .20]; parts += [prim(b, lathe(smooth([(.0, .006), (.030, .006), (.031, .040), (.0, .043)], 12), 18), M["fat"]), prim(b, lathe(smooth([(.0, .046), (.0085, .058), (.006, .076), (.0, .094)], 12), 12), glow)]
        # Held by its ring: the hand is above the lamp.
        b.mesh(name, parts)
    lamp("lantern", True); lamp("empty_lantern", False)

    # ---- tools of copper
    def tool(name, length, r0, r1, seed, extra): p, h, e = handle(length, r0, r1, seed); b.mesh(name, [prim(b, h, M["stick"]), prim(b, e, M["end"])]+extra)
    axe = [(.505, .030), (.512, -.02), (.520, -.075), (.548, -.128), (.502, -.139), (.452, -.139), (.408, -.128), (.436, -.075), (.444, -.02), (.451, .030)]; tool("copper_axe", .56, .0165, .0175, 16, [prim(b, moved(cast(smooth(axe+[axe[0]], 40)[:-1], .030, .010), at=(0, 0, HOLD)), M["copper"]), prim(b, merge(cross_lash((0, .478, HOLD), .026, .040, 4), wrap((0, .432, HOLD), .0205, .024, 4)), M["cord"])])
    c = np.linspace(-1, 1, 25); up = .527-.052*c**2; h = np.interp(abs(c), [0, .2, .9, 1], [.019, .017, .008, .0015]); pick = np.vstack([np.column_stack([up+h, c*.185]), np.column_stack([up-h, c*.185])[::-1]]); tool("copper_pickaxe", .61, .0165, .017, 19, [prim(b, moved(cast(pick, .030, .008), at=(0, 0, HOLD)), M["copper"]), prim(b, merge(cross_lash((0, .521, HOLD), .025, .034, 5), wrap((0, .474, HOLD), .0200, .030, 5)), M["cord"])])
    blade = smooth([(.150, -.013), (.20, -.016), (.268, -.014), (.318, .006), (.290, .013), (.220, .015), (.150, .013), (.150, -.013)], 36)[:-1]; tool("copper_knife", .172, .0128, .0118, 14, [prim(b, moved(cast(blade, .0055, .0022), at=(0, 0, HOLD)), M["copper"]), prim(b, wrap((0, .152, HOLD), .0138, .034, 7), M["cord"])])

    # ---- clothes as they lie
    def boot(s, at, a):
        leg = lathe(smooth([(.050, .05), (.054, .10), (.058, .20), (.066, .29), (.063, .292), (.054, .20), (.049, .10)], 30), 30, (2, 3), .02, 5); foot = Mesh(); p, n_, u, t = lump(q(8), (.050, .046, .118), 18, .06, 6); p[:, 1] = np.maximum(p[:, 1], -.030); foot.add(p*[1, 1, 1]+[0, .044, .052], n_, u*.7, t); sole = moved(lathe(smooth([(.0, 0), (.048, 0), (.052, .006), (.048, .013), (.0, .014)], 14), 26, (2, 2)), at=(0, 0, 0)); p, n_, u, t, c_ = sole.out(); sole = Mesh().add(p*[1.02, 1, 2.35]+[0, 0, .050], unit(n_*[1, 1, .4]), u, t); w = rot([0, 1, 0], a); laces = merge(*[wrap((0, y_, 0), .0585+.006*(y_ > .2), .012, 2, (0, 1, 0), .0032) for y_ in (.115, .185, .25)]); return [moved(k, w, at) for k in (merge(leg, foot), sole, laces)]
    l, r_ = boot(-1, (-.075, 0, 0), .12), boot(1, (.075, 0, .02), -.25); b.mesh("leather_boots", [prim(b, merge(l[0], r_[0]), M["leather"]), prim(b, merge(l[1], r_[1]), M["dark"]), prim(b, merge(l[2], r_[2]), M["cord"])])
    def glove(at, a, s):
        m = Mesh(); p, n_, u, t = lump(q(9), (.046, .014, .055), 14, .05, 4); m.add(p, n_, u*.6, t)
        for i in range(4): xx = (i-1.5)*.0215; L = (.062, .072, .068, .052)[i]; m.tube([(xx, 0, .035), (xx*1.12, .003, .065), (xx*1.25, .001, .050+L)], [.0112, .0108, .0085], 10, (.4, .3)).disc(V(xx*1.25, .001, .050+L), [0, 0, 1], .0085, 10)
        m.tube([(-.036*s, 0, -.012), (-.060*s, .004, .014), (-.066*s, .002, .040)], [.0135, .0125, .0095], 10, (.4, .3)).disc(V(-.066*s, .002, .040), [0, 0, 1], .0095, 10); cuff = lathe([(.040, 0), (.046, .035), (.054, .070), (.051, .070), (.043, .035), (.037, 0)], 22, (2, 3)); cuff = moved(cuff, rot([1, 0, 0], -np.pi/2), (0, 0, -.040)); p, n_, u, t, c_ = cuff.out(); cuff = Mesh().add(p*[1, .42, 1], unit(n_*[1, 2, 1]), u, t); return moved(merge(m, cuff), rot([0, 1, 0], a), at)
    b.mesh("leather_gloves", [prim(b, merge(glove((-.065, .022, 0), .15, 1), glove((.06, .030, .015), -.35, -1)), M["leather"])])

    # ---- the kiln: a dome of clay on a ring of stones, open to the front
    shell = lathe(np.vstack([smooth([(.62, 0), (.63, .16), (.60, .42), (.49, .70), (.30, .89), (.135, .955), (.125, 1.02)], 30), smooth([(.105, 1.02), (.110, .94), (.26, .84), (.43, .66), (.52, .42), (.54, .16), (.54, 0)], 20)]), 64, (4, 1.1), .02, 5); p, n_, u, t, c_ = shell.out(); mid = p[t].mean(1); a = np.arctan2(mid[:, 0], mid[:, 2]); door = (np.abs(a) < .36) & (mid[:, 1] < .16+.24*np.sqrt(np.clip(1-(a/.37)**2, 0, 1))); dome = Mesh().add(p, n_, u, t[~door])
    arch = []; k = np.linspace(-1.15, 1.15, 13); lip = Mesh().tube([V(np.sin(x_*.34)*.635, .02+.39*np.sqrt(np.clip(1-(x_/1.16)**2, 0, 1)), np.cos(x_*.34)*.635) for x_ in k], np.full(13, .036), 9, (1, .3)); ring = Mesh(); r = q(12)
    for i in range(15): a_ = i/15*2*np.pi+.21; p, n_, u, t = lump(r, (.125, .085, .10), 12, .3, 12); w = rot([0, 1, 0], -a_+np.pi/2); (ring.add(p@w.T+V(np.sin(a_)*.66, .03, np.cos(a_)*.66), n_@w.T, u*.5, t) if min(a_, 2*np.pi-a_) > .42 else None)
    bed = Mesh().disc(V(0, .015, 0), [0, 1, 0], .53, 30); shelf = [((np.cos(a_)*.26), .30, np.sin(a_)*.26-.06) for a_ in (.6, 2.6, 4.4)]; b.mesh("kiln", [prim(b, dome, M["fired"]), prim(b, lip, M["fired"]), prim(b, ring, M["stone"]), prim(b, bed, M["ash"])])
    b.save(OUT+"items/finds.glb")

if __name__ == "__main__": build()
