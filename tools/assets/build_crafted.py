#!/usr/bin/env python3
"""Builds everything the player makes: assets/items/crafted.glb.

Shapes are our own unless they come from scan(). Tool models stand upright with the
blade towards +Z; the hand closes around (0, 0.11, -0.044), like on the hatchet.
"""
import os, sys
import numpy as np
from PIL import Image, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from build_nature import Mesh, OUT, SRC, end_grain, graded, lump, merge, prim, rot, scan, tex, unit
from glb import Builder, Gltf
HOLD = -.044
V = lambda *a: np.array(a, float)

def moved(m, turn=np.eye(3), at=(0, 0, 0), scale=1.):
    p, n, u, t, c = m.out(); return Mesh().add(p*scale@turn.T+np.array(at), n@turn.T, u, t, c)

def lathe(profile, sides=28, uvs=(3, 6.), wobble=0., seed=0):
    """Turns an outline (radius, height) around the upright axis. Smooth, with a seam in the texture."""
    r = np.random.default_rng(seed); o = np.array(profile, float); a = np.linspace(0, 2*np.pi, sides+1); w = 1+wobble*(np.sin(a*2+r.random()*6)+.6*np.sin(a*3+r.random()*6)); d = np.gradient(o, axis=0); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(o, axis=0), axis=1))])
    P = np.stack([np.outer(o[:, 0], np.cos(a)*w), np.outer(o[:, 1], np.ones_like(a)), np.outer(o[:, 0], np.sin(a)*w)], -1).reshape(-1, 3); N = unit(np.stack([np.outer(d[:, 1], np.cos(a)), np.outer(-d[:, 0], np.ones_like(a)), np.outer(d[:, 1], np.sin(a))], -1).reshape(-1, 3))
    U = np.stack([np.tile(a/(2*np.pi)*uvs[0], len(o)), np.repeat(L*uvs[1], sides+1)], 1); m = sides+1; t = np.array([(i*m+j, (i+1)*m+j, i*m+j+1, i*m+j+1, (i+1)*m+j, (i+1)*m+j+1) for i in range(len(o)-1) for j in range(sides)]).reshape(-1, 3)
    return Mesh().add(P, N, U, wound(P, N, t))

def wound(p, n, t):
    """Turns every triangle so that its front agrees with its normals."""
    f = np.cross(p[t[:, 1]]-p[t[:, 0]], p[t[:, 2]]-p[t[:, 0]]); back = (f*n[t].sum(1)).sum(1) < 0; t = t.copy(); t[back] = t[back][:, ::-1]; return t

def knapped(seed, outline, length, thick, rows=11, across=7, rough=.30):
    """Struck stone: a lens-shaped blade along +Y whose flakes keep hard edges."""
    r = np.random.default_rng(seed); ys = np.linspace(0, 1, rows); xs = np.linspace(-1, 1, across); tris = []
    for side in (1, -1):
        g = np.zeros((rows, across, 3))
        for i, y in enumerate(ys):
            lo, hi = outline(y); e = 1 if 0 < i < rows-1 else .3
            for j, x in enumerate(xs):
                inner = abs(x) < .99 and 0 < i < rows-1; jx = r.normal(0, .09) if inner else 0; jy = r.normal(0, .022) if inner else 0; bulge = (1-abs(x)**1.7)*e*(1+r.normal(0, rough)*inner)
                g[i, j] = (side*thick*.5*bulge*np.sin(np.pi*min(y*.93+.10, 1))**.45, (y+jy)*length, lo+(hi-lo)*(x+jx+1)/2)
        # Both halves share the same edge.
        if side == 1: rim = g.copy()
        else: g[:, 0], g[:, -1], g[0], g[-1] = rim[:, 0], rim[:, -1], rim[0], rim[-1]
        for i in range(rows-1):
            for j in range(across-1):
                a, b, c, d = g[i, j], g[i, j+1], g[i+1, j], g[i+1, j+1]; tris += [(a, b, c), (b, d, c)] if r.random() < .5 else [(a, b, d), (a, d, c)]
                if side == 1: tris[-2:] = [q[::-1] for q in tris[-2:]]
    T = np.array(tris); n = np.cross(T[:, 1]-T[:, 0], T[:, 2]-T[:, 0]); ok = np.linalg.norm(n, axis=1) > 1e-10; T, n = T[ok], unit(n[ok]); mid = T.mean(1); out = n[:, 0]*np.sign(mid[:, 0]-0) < 0; T[out] = T[out][:, ::-1]; n[out] *= -1
    P = T.reshape(-1, 3); return Mesh().add(P, np.repeat(n, 3, 0), P[:, [2, 1]]*7, np.arange(len(P)).reshape(-1, 3))

def rope(path, r=.0032, turns=90., sides=5):
    """Two strands laid around each other."""
    path = np.array(path, float); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]); n = max(int(L[-1]/(.0045*r/.0032)), 8); s = np.linspace(0, L[-1], n); q = np.stack([np.interp(s, L, path[:, k]) for k in range(3)], 1); d = unit(np.gradient(q, axis=0)); ref = np.where(np.abs(d[:, 1:2]) < .8, V(0, 1, 0), V(1, 0, 0)); x = unit(np.cross(ref, d)); y = np.cross(d, x); m = Mesh()
    for k in (0, np.pi): a = s*turns*.0032/r*2.2+k; m.tube(q+(np.cos(a)[:, None]*x+np.sin(a)[:, None]*y)*r*.62, np.full(n, r*.66), sides, (1, .03))
    return m

def wrap(c, r, length, count, axis=(0, 1, 0), wire=.0032, squash=1.):
    """Cord wound around a stick."""
    a = np.linspace(0, 2*np.pi*count, int(count*16)); y = unit(np.array(axis, float)); x = unit(np.cross(y, [.2, .1, 1])); z = np.cross(x, y); return rope(np.array(c)+np.cos(a)[:, None]*x*r*squash+np.sin(a)[:, None]*z*r+np.outer(np.linspace(-.5, .5, len(a))*length, y), wire)

def cross_lash(c, r, spread, count, wire=.0033):
    """Cord that crosses over a joint between a handle and a head."""
    m = []
    for s in (-1, 1): a = np.linspace(0, 2*np.pi*count, count*18); m.append(rope(np.array(c)+np.stack([np.cos(a)*r*1.02, s*np.sin(a)*spread+np.linspace(-.01, .01, len(a)), np.sin(a)*r], 1), wire))
    return merge(*m)

def handle(length, r0, r1, seed, bend=.008):
    r = np.random.default_rng(seed); y = np.linspace(0, 1, 13); knots = r.random(13); path = np.stack([bend*np.sin(y*3+1)-bend*.8+r.normal(0, .0012, 13), y*length, HOLD+bend*np.sin(y*4.1)+r.normal(0, .0012, 13)], 1); rad = np.interp(y, [0, .08, .5, 1], [r0*1.08, r0, (r0+r1)/2, r1])*(1+.10*(knots > .82)); return path, Mesh().tube(path, rad, 14, (1.5, .35)), Mesh().disc(path[0], [0, -1, 0], rad[0], 14).disc(path[-1], [0, 1, 0], rad[-1], 14)

def reed_picture(rng, w=256, h=512, dark=1.):
    """Dry reed seen from close by: long fibres, joints and faded patches."""
    x = np.arange(w); tone_ = np.repeat(np.repeat(rng.normal(0, 1, (1, w//2)), 2, 1), h, 0)*.055+rng.normal(0, .03, (h, w)); slow = np.asarray(Image.fromarray((rng.random((12, 8))*255).astype(np.uint8)).resize((w, h), Image.BICUBIC), float)/255-.5; l = (.62+tone_+slow*.28)*dark; return Image.fromarray(((l[..., None]*V(1.02, .84, .54)+slow[..., None]*V(.02, .06, .0))*255).clip(0, 255).astype(np.uint8))

def reed_stalk(path, r, sides=6): return Mesh().tube(path, r, sides, (.5, .25))

def broth(seed, deep, shallow, floor=0.):
    """A liquid seen from above: darker at the rim, slow swirls, and the wooden floor when it is clear."""
    r = np.random.default_rng(seed); y, x = np.mgrid[0:256, 0:256]/127.5-1; d = np.hypot(x, y); swirl = sum(np.asarray(Image.fromarray((r.random((k, k))*255).astype(np.uint8)).resize((256, 256), Image.BICUBIC), float)/255/i for i, k in ((1, 5), (2, 11), (4, 24)))/1.75-.5; f = np.clip(1-d**2.2+swirl*.55, 0, 1)[..., None]
    grain = (np.sin(y*46+swirl*5+np.sin(x*3)*1.5)*.10+1)[..., None]; col = V(*deep)+(V(*shallow)-V(*deep))*f; col = col*(1-floor*f)+col*grain*floor*f; col *= np.where(d > .955, .55, 1)[..., None]; return Image.fromarray((np.clip(col, 0, 1)*255).astype(np.uint8))

def liquid(r, y): return Mesh().disc(V(0, y, 0), [0, 1, 0], r, 28)

def split_log(seed, length=.34, r=.082):
    """A third of a log: bark outside, pale fresh wood where it was split."""
    q = np.random.default_rng(seed); a0, a1 = -.62+q.normal(0, .1), .72+q.normal(0, .1); a = np.linspace(a0, a1, 8); arc = np.stack([np.cos(a), np.sin(a)], 1)*r*(1+q.normal(0, .025, (8, 1))); core = V(.006, 0)+q.normal(0, .004, 2); xs = np.linspace(-.5, .5, 7)*length; bark, wood, ends = Mesh(), Mesh(), Mesh(); jag = q.normal(0, .0028, (7, 2, 2))
    P = np.array([[x, *(k*(1+.02*np.sin(i*2+j)))] for i, x in enumerate(xs) for j, k in enumerate(arc)]); t = np.array([(i*8+j, i*8+j+1, (i+1)*8+j, i*8+j+1, (i+1)*8+j+1, (i+1)*8+j) for i in range(6) for j in range(7)]).reshape(-1, 3); N = unit(P*[0, 1, 1]); bark.add(P, N, np.stack([np.tile(a/3, 7), np.repeat(xs*1.6, 8)], 1), wound(P, N, t))
    for s, edge in ((0, 0), (1, 7)):
        mid = [(core+(arc[edge]-core)*f) for f in (0, .5, 1)]; P = np.array([[x, *(mid[k]+(jag[i, s] if k == 1 else 0))] for i, x in enumerate(xs) for k in range(3)]); flat = unit(np.cross([1, 0, 0], [0, *(arc[edge]-core)])); flat = flat*np.sign(flat@[0, *(core-arc.mean(0))]); N = np.tile(flat, (len(P), 1)); t = np.array([(i*3+k, i*3+k+1, (i+1)*3+k, i*3+k+1, (i+1)*3+k+1, (i+1)*3+k) for i in range(6) for k in range(2)]).reshape(-1, 3); wood.add(P, N, np.stack([P[:, 0]*1.2+s*.37, np.tile([0, .04, .08], 7)+s*.2+seed*.13], 1), wound(P, N, t))
    for x, n in ((xs[0], -1), (xs[-1], 1)):
        ring = np.vstack([core, arc]); P = np.column_stack([np.full(len(ring), x), ring]); N = np.tile([n, 0, 0], (len(P), 1)); t = np.array([(0, i, i+1) for i in range(1, 8)]); ends.add(P, N, .5+ring/r*.46, wound(P, N.astype(float), t))
    return bark, wood, ends

def build():
    rng = np.random.default_rng(31); b = Builder(); q = np.random.default_rng
    straw = reed_picture(rng)
    M = {
     "bark": b.material("bark", graded(tex("pine_bark/diffuse.jpg", 512), (.92, .86, .82), .55, .85), tex("pine_bark/nor_gl.jpg", 512), .95),
     "stick": b.material("peeled_wood", graded(tex("bark_brown_02/diffuse.jpg", 512), (1.25, 1.02, .78), .45, 1.05), tex("bark_brown_02/nor_gl.jpg", 512), .82),
     "end": b.material("cut_end", end_grain(rng), rough=.9),
     "wood": b.material("split_wood", graded(tex("raw_plank_wall/diffuse.jpg", 512).crop((0, 20, 512, 84)).resize((512, 512), Image.LANCZOS), (1.0, .90, .74), .85, 1.0), None, .85),
     "bowl": b.material("carved_wood", graded(tex("raw_plank_wall/diffuse.jpg", 512).crop((0, 20, 512, 84)).resize((512, 512), Image.LANCZOS), (.80, .62, .44), .9, .72), None, .62),
     "flint": b.material("flint", graded(tex("aerial_rocks_02/diffuse.jpg", 512), (.86, .92, 1.0), .25, 1.15), None, .40),
     "rock": b.material("ground_stone", graded(tex("aerial_rocks_02/diffuse.jpg", 512), (.82, .86, .92), .25, .85), tex("aerial_rocks_02/nor_gl.jpg", 512), .8),
     "cord": b.material("cord", rough=.95, factor=(.30, .225, .115, 1)),
     "straw": b.material("straw", straw, rough=.88), "straw2": b.material("straw_two_sided", straw, rough=.88, double=True),
     "char": b.material("charred_wood", graded(tex("bark_brown_02/diffuse.jpg", 512), (.8, .8, .82), .15, .26), tex("bark_brown_02/nor_gl.jpg", 512), .95),
     "ash": b.material("ash", graded(tex("burned_ground_01/diffuse.jpg", 512), (1, .98, .96), .25, .9), tex("burned_ground_01/nor_gl.jpg", 512), 1.),
    }
    # ---- materials
    a = np.linspace(0, 2*np.pi*4.5, 130); coil = rope(np.stack([np.cos(a)*(.052+.0035*np.sin(a*.7)), .006+.0058*(a/(2*np.pi))+.002*np.sin(a*1.3), np.sin(a)*(.047+.003*np.cos(a*.9))], 1), .0042); tie = moved(wrap((0, 0, 0), .0155, .02, 4, (0, 0, 1), .0036, .8), at=(.051, .02, 0)); tail = rope([(.05, .03, .01), (.072, .02, .03), (.085, .005, .05), (.075, .004, .075)], .0042); b.mesh("cord", [prim(b, merge(coil, tie, tail), M["cord"])])
    leaf = lambda w, tip=1.1: lambda y: (-w*(1-y**tip)*(.72+.6*y*(1-y)), w*.82*(1-y**(tip*1.5))**.8)
    b.mesh("flake", [prim(b, merge(moved(knapped(3, leaf(.028), .088, .017), rot([0, 0, 1], 1.45), (.035, .010, 0)), moved(knapped(9, leaf(.019), .062, .012), rot([0, 1, 0], .9)@rot([0, 0, 1], 1.5), (.03, .008, .052))), M["flint"])])
    def blade_tool(name, length, r0, r1, seed, extra): p, h, e = handle(length, r0, r1, seed); b.mesh(name, [prim(b, h, M["stick"]), prim(b, e, M["end"])]+extra(p))
    # ---- tools
    b.mesh("knife", (lambda p, h, e: [prim(b, h, M["stick"]), prim(b, e, M["end"]), prim(b, moved(knapped(21, lambda y: (-.019*(1-y**2.6), .021*(1-y**2.2)*(1-.15*y)), .135, .0125, 12, 7), at=(0, .148, HOLD)), M["flint"]), prim(b, merge(wrap((0, .152, HOLD), .0135, .036, 6), cross_lash((0, .163, HOLD), .0145, .012, 2, .0028)), M["cord"])])(*handle(.168, .0125, .0115, 4, .002)))
    celt = lambda y: (-.050+.012*y, .030+.018*np.sin(y*np.pi*.5)-.036*(1-y)**3)
    b.mesh("stone_axe", (lambda p, h, e: [prim(b, h, M["stick"]), prim(b, e, M["end"]), prim(b, moved(knapped(33, lambda y: (-(.027+.017*y), .027+.017*y-.02*max(y-.9, 0)*5), .185, .040, 10, 8, .16), rot([1, 0, 0], np.pi/2), (0, .468, HOLD-.058)), M["rock"]), prim(b, merge(cross_lash((0, .466, HOLD), .031, .040, 4), wrap((0, .418, HOLD), .0205, .034, 5), wrap((0, .516, HOLD), .0190, .020, 3)), M["cord"])])(*handle(.545, .0165, .0175, 6)))
    curve = np.linspace(-1, 1, 11); pick_path = np.stack([curve*0, .515-.055*curve**2, HOLD+curve*.175+.012], 1); pr = q(8); pick = Mesh().tube(pick_path, lambda i, a: np.interp(abs(curve[i]), [0, .55, .9, 1], [.026, .021, .010, .0025])*(1+.10*np.cos(a*3+i)+.05*pr.normal(0, 1, len(a))*(np.arange(len(a)) % (len(a)-1) > 0)), 9, (.6, .12)); o = pick.out(); T = o[0][o[3]]; n = unit(np.cross(T[:, 1]-T[:, 0], T[:, 2]-T[:, 0])); pn = o[1][o[3]].mean(1); bad = (n*pn).sum(1) < 0; n[bad] *= -1; T[bad] = T[bad][:, ::-1]; P = T.reshape(-1, 3); pick = Mesh().add(P, np.repeat(n, 3, 0), P[:, [2, 1]]*6, np.arange(len(P)).reshape(-1, 3))
    b.mesh("stone_pickaxe", (lambda p, h, e: [prim(b, h, M["stick"]), prim(b, e, M["end"]), prim(b, pick, M["rock"]), prim(b, merge(cross_lash((0, .513, HOLD), .029, .036, 5), wrap((0, .462, HOLD), .0200, .036, 5)), M["cord"])])(*handle(.60, .0165, .017, 9)))
    head = Mesh(); r = q(5)
    for i in range(46): an = i*2.4; rr = .030*np.sqrt((i+.5)/46); base = V(np.cos(an)*rr, .40, HOLD+np.sin(an)*rr); out = V(np.cos(an), 0, np.sin(an)); head.tube([base-[0, .05, 0]-out*.004, base, base+[0, .05, 0]+out*.006, base+[0, r.uniform(.085, .125), 0]+out*r.uniform(.002, .02)], [.0035, .005, .005, .002], 5, (.4, .2))
    b.mesh("torch", (lambda p, h, e: [prim(b, h, M["stick"]), prim(b, e, M["end"]), prim(b, head, M["char"]), prim(b, merge(wrap((0, .385, HOLD), .0345, .046, 7), wrap((0, .44, HOLD), .0355, .012, 2)), M["cord"])])(*handle(.42, .0135, .0145, 12)))
    # ---- wood
    parts = [split_log(i) for i in (1, 2, 5)]; put_ = [(rot([1, 0, 0], 1.5), (0, .0, -.052)), (rot([0, 1, 0], .12)@rot([1, 0, 0], 1.62), (.01, .0, .062)), (rot([0, 1, 0], -.25)@rot([1, 0, 0], .2), (-.005, .052, -.012))]; stack = [merge(*[moved(parts[i][k], put_[i][0], put_[i][1]) for i in range(3)]) for k in range(3)]; b.mesh("firewood", [prim(b, stack[0], M["bark"]), prim(b, stack[1], M["wood"]), prim(b, stack[2], M["end"])])
    outer = [(.0, .0), (.030, .0), (.036, .003), (.055, .017), (.068, .036), (.074, .056), (.0755, .066)]; inner = [(.0755, .066), (.0735, .0685), (.0700, .0660), (.0670, .052), (.058, .032), (.042, .018), (.022, .012), (.0, .011)]; bowl = merge(lathe(outer, 36, (2, 5), .018, 2), lathe(inner, 36, (2, 5), .018, 2)); b.mesh("bowl", [prim(b, bowl, M["bowl"])])
    def filled(name, colour, rough, bits): b.mesh(name, [prim(b, bowl, M["bowl"]), prim(b, liquid(.0672, .053), b.material(name+"_surface", broth(len(name), *colour), rough=rough))]+bits)
    def chunks(seed, n, size, y=.053, spread=.052, rough=.3): r = q(seed); m = Mesh(); [m.add(*(lambda p, nn, u, t: (p+[c[0], y+size*.12, c[1]], nn, u, t))(*lump(r, V(1, .55, .85)*size*r.uniform(.75, 1.2), 7, rough, 9))) for c in [np.array([np.cos(i*2.4), np.sin(i*2.4)])*spread*np.sqrt((i+.5)/n) for i in range(n)]]; return m
    leaf_mat = b.material("leaf", graded(Image.open(Gltf(SRC+"nettle_plant/nettle_plant.gltf").image(0)).convert("RGB"), (.88, 1., .75), .9, 1.0), rough=.75, double=True); cooked_leaf = b.material("cooked_leaf", rough=.35, factor=(.055, .10, .022, 1), double=True)
    root_pic = Image.open(Gltf(SRC+"sweet_potato/sweet_potato.gltf").image(0)).convert("RGB"); root_nor = Image.open(Gltf(SRC+"sweet_potato/sweet_potato.gltf").image(0, "normalTexture")).convert("RGB"); raw = b.material("root", graded(root_pic, (1.25, 1.02, .74), .22, 1.35), root_nor, .8); roast = b.material("roasted_root", graded(root_pic, (1.05, .72, .46), .4, .62), root_nor, .6); flesh = b.material("root_flesh", rough=.6, factor=(.62, .46, .22, 1)); meat_m = b.material("stewed_meat", graded(tex("bark_brown_02/diffuse.jpg", 256), (.95, .55, .38), .5, .8), rough=.4); berry_m = b.material("stewed_berry", rough=.2, factor=(.20, .008, .03, 1))
    filled("bowl_water", ((.085, .12, .125), (.25, .25, .20), .8), .04, []); foam = Mesh(); r = q(70)
    for i in range(150): an = r.random()*6.28 if i % 3 else r.normal(1.2, .5); rr = .0655-abs(r.normal(0, .009 if i % 3 else .020)); s = r.uniform(.0008, .0024); foam.add(*(lambda p, n, u, t: (p+[np.cos(an)*rr, .0533, np.sin(an)*rr], n, u, t))(*lump(r, (s, s*.6, s), 5, 0, 0)))
    filled("bowl_hot_water", ((.11, .14, .14), (.29, .28, .23), .8), .06, [prim(b, foam, b.material("bubble", rough=.08, factor=(.42, .42, .38, 1)))])
    shreds = Mesh(); r = q(3)
    for i in range(44): an = r.random()*6.28; rr = .058*np.sqrt(r.random()); d = r.random()*6.28; k = rot([0, 1, 0], d); p, n, u, t = lump(r, V(1, .09, r.uniform(.35, .6))*r.uniform(.007, .013), 7, .15, 5); shreds.add(p@k.T+[np.cos(an)*rr, .0535, np.sin(an)*rr], n@k.T, u, t)
    filled("nettle_soup", ((.09, .13, .03), (.27, .33, .10)), .18, [prim(b, shreds, cooked_leaf), prim(b, chunks(12, 5, .009, .052, .045), flesh)]); filled("hearty_stew", ((.16, .08, .03), (.40, .22, .10)), .2, [prim(b, chunks(14, 8, .0125, .052, .050), meat_m), prim(b, chunks(19, 5, .0105, .053, .040), flesh)]); filled("berry_compote", ((.16, .01, .03), (.42, .04, .08)), .15, [prim(b, chunks(23, 24, .0075, .052, .056, 0), berry_m)])
    # ---- plants
    stalks = Mesh(); r = q(18)
    for i in range(26): an = i*2.4; rr = .030*np.sqrt((i+.5)/26); o = V(0, np.cos(an)*rr, np.sin(an)*rr); l, k = -.27+r.normal(0, .014), .27+r.normal(0, .02); stalks.tube([o*1.35+[l, 0, 0], o+[-.09, 0, 0], o+[.09, 0, 0], o*1.4+[k, -.004, 0]], [.0050, .0048, .0044, .0036], 7, (.4, .2))
    b.mesh("reed_bundle", [prim(b, stalks, M["straw"]), prim(b, merge(*[wrap((x, 0, 0), .0365, .016, 3, (1, 0, 0), .0034) for x in (-.105, .105)]), M["cord"])])
    root = scan("sweet_potato", lambda n: True); roots = merge(moved(root, np.diag([.78, 1.75, .78])@np.eye(3), (0, 0, 0))); lay = lambda m, a, at, s=1.: moved(m, rot([0, 1, 0], a)@rot([0, 0, 1], np.pi/2), at, s); three = merge(lay(roots, .15, (.08, .024, -.026)), lay(roots, .55, (.085, .022, .030), .86), lay(roots, -.25, (.07, .058, .002), .74)); hair = Mesh(); r = q(2)
    for i in range(34): x = r.uniform(-.07, .07); z = r.uniform(-.045, .05); d = unit(r.normal(0, 1, 3)+[0, -.3, 0]); s = V(x, .026, z); hair.tube([s, s+d*.02, s+d*r.uniform(.03, .045)+[0, -.008, 0]], [.0009, .0007, .0003], 4)
    b.mesh("reed_root", [prim(b, three, raw), prim(b, hair, M["cord"])]); b.mesh("roasted_root", [prim(b, three, roast)])
    sprig = merge(*[moved(scan("nettle_plant", lambda n, v=v: n == v), rot([0, 1, 0], y)@rot([0, 0, 1], z), at, 1.25) for v, y, z, at in (("nettle_plant_tall_b_LOD0", .2, 1.25, (.13, .01, -.02)), ("nettle_plant_medium_a_LOD0", .7, 1.35, (.10, .015, .045)), ("nettle_plant_medium_b_LOD0", -.35, 1.2, (.09, .035, -.03)))]); b.mesh("nettle_leaves", [prim(b, sprig, leaf_mat)])
    # ---- clothing: the hat sits on the head bone, the basket hangs on the chest bone
    brim = [(.198, -.012), (.17, .006), (.13, .032), (.108, .052), (.098, .085), (.078, .108), (.040, .121), (.0, .124)]; hat = lathe(brim, 44, (7, 5), .012, 5); under = lathe([(.0, .118), (.074, .102), (.093, .082), (.103, .048), (.17, .001), (.196, -.015)], 44, (7, 5), .012, 5); strands = Mesh(); r = q(44); bp = np.array(brim)[::-1]; L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(bp, axis=0), axis=1))])
    for i in range(330): s0 = L[-1]*r.uniform(.0, .82); s1 = min(s0+r.uniform(.05, .11), L[-1]+.012); an = r.random()*6.28; s = np.linspace(s0, s1, 4); rr = np.interp(s, L, bp[:, 0])+np.maximum(s-L[-1], 0); y = np.interp(s, L, bp[:, 1])+[.002, .0045, .004, .0005]-np.maximum(s-L[-1], 0)*.8; aa = an+np.linspace(0, r.normal(0, .05), 4); strands.tube(np.stack([np.cos(aa)*rr, y, np.sin(aa)*rr], 1), [.0012, .0026, .0024, .0008], 4, (.3, .2))
    aa = np.linspace(0, 2*np.pi, 60); band = merge(*[rope(np.stack([np.cos(aa)*(.1065+k*.001), .060+k*.0075+0*aa, np.sin(aa)*(.1065+k*.001)], 1), .0038) for k in range(-1, 2)]); b.mesh("reed_hat", [prim(b, hat, M["straw"]), prim(b, under, M["straw"]), prim(b, strands, M["straw"]), prim(b, band, M["cord"])])
    g = Gltf(SRC+"wicker_basket_02/wicker_basket_02.gltf"); wick = b.material("wicker", Image.open(g.image(0)), Image.open(g.image(0, "normalTexture")), .8, quality=90); basket = scan("wicker_basket_02", lambda n: n == "wicker_basket_02_base", 1.75); 
    lid = scan("wicker_basket_02", lambda n: n == "wicker_basket_02_lid", 1.75); lp = lid.out(); c = lp[0].mean(0); _, _, vh = np.linalg.svd(lp[0]-c, full_matrices=False); nrm = vh[2]*np.sign(vh[2][1]+1e-9); ax = np.cross(nrm, [0, 1, 0]); turn = rot(ax, np.arccos(np.clip(nrm[1], -1, 1))); flat = (lp[0]-c)@turn.T; top = basket.out()[0][:, 1].max()
    # The hollow side of the lid faces down: its rim is the wide end.
    lo, hi = np.percentile(flat[:, 1], [3, 97]); wide = lambda m: np.hypot(*flat[m][:, [0, 2]].T).max(); turn = turn if wide(flat[:, 1] < lo+.02) >= wide(flat[:, 1] > hi-.02) else rot([1, 0, 0], np.pi)@turn; flat = (lp[0]-c)@turn.T; lid = Mesh().add(flat+[0, top-flat[:, 1].min()-.045, 0], lp[1]@turn.T, lp[2], lp[3]); closed = merge(basket, lid); print("basket", np.ptp(closed.out()[0], 0).round(3), "lid", np.ptp(flat, 0).round(3)); b.mesh("pack_basket", [prim(b, closed, wick)])
    # ---- the campfire: a ring of stones, ash, and charred sticks leaning together
    ring = Mesh(); r = q(77)
    for i in range(11): an = i*2*np.pi/11+r.normal(0, .06); s = V(r.uniform(.095, .13), r.uniform(.065, .095), r.uniform(.075, .10)); p, n, u, t = lump(r, s, 14, .28, 14); k = rot([0, 1, 0], -an+r.normal(0, .3)); ring.add(p@k.T+[np.cos(an)*.43, s[1]*.55, np.sin(an)*.43], n@k.T, u*.6, t)
    a = np.linspace(0, 2*np.pi, 33); rad = np.linspace(0, .40, 7); r = q(6); P = np.array([[rr*np.cos(k), .035*(1-(rr/.42)**2)+.012+.006*np.sin(k*3+rr*20), rr*np.sin(k)] for rr in rad for k in a]); t = np.array([(i*33+j, i*33+j+1, (i+1)*33+j, i*33+j+1, (i+1)*33+j+1, (i+1)*33+j) for i in range(6) for j in range(32)]).reshape(-1, 3); N = np.tile([0, 1., 0], (len(P), 1)); bed = Mesh().add(P, N, P[:, [0, 2]]*1.6+.5, wound(P, N, t))
    burnt, fresh, cut = Mesh(), Mesh(), Mesh()
    for i in range(7): an = i*2*np.pi/7+r.normal(0, .15); d = V(np.cos(an), 0, np.sin(an)); foot = d*r.uniform(.25, .30)+[0, .03, 0]; peak = -d*r.uniform(.02, .06)+[0, r.uniform(.27, .36), 0]; mid = foot+(peak-foot)*.45+r.normal(0, .008, 3); w = r.uniform(.020, .031); fresh.tube([foot, foot+(mid-foot)*.5, mid], [w, w*1.02, w*.96], 9, (1, .4)); burnt.tube([mid, mid+(peak-mid)*.5, peak], [w*.97, w*.88, w*.5], 9, (1, .4)); cut.disc(foot, foot-mid, w, 9)
    for s, an in ((-1, .5), (1, 2.3)): d = V(np.cos(an), 0, np.sin(an)); c = V(0, .055, 0)+V(-d[2], 0, d[0])*s*.07; burnt.tube([c-d*.25, c, c+d*.24], [.040, .044, .036], 11, (1, .4)); burnt.disc(c-d*.25, -d, .040, 11).disc(c+d*.24, d, .036, 11)
    b.mesh("campfire", [prim(b, ring, M["rock"]), prim(b, bed, M["ash"]), prim(b, fresh, M["bark"]), prim(b, burnt, M["char"]), prim(b, cut, M["end"])])
    coals = Mesh(); r = q(15)
    for i in range(38): an = i*2.4; rr = .20*np.sqrt((i+.5)/38); p, n, u, t = lump(r, V(1, .7, .85)*r.uniform(.014, .028), 6, .35, 9); coals.add(p+[np.cos(an)*rr, .052-.03*(rr/.2)**2, np.sin(an)*rr], n, u, t)
    b.mesh("embers", [prim(b, coals, b.material("embers", rough=1., factor=(.03, .02, .018, 1)))])
    heap = Mesh(); r = q(52)
    for i in range(17): an = i*2.4; rr = .62*np.sqrt((i+.3)/17); s = V(1, r.uniform(.55, .8), r.uniform(.7, 1.))*r.uniform(.09, .24)*(1.15-rr*.6); p, n, u, t = lump(r, s, 12, .30, 14); k = rot(r.normal(0, 1, 3), r.uniform(0, .5))@rot([0, 1, 0], r.random()*6.28); heap.add(p@k.T+[np.cos(an)*rr, s[1]*.45, np.sin(an)*rr], n@k.T, u*.9, t)
    b.mesh("rubble", [prim(b, heap, M["rock"])]); b.save(OUT+"items/crafted.glb")

if __name__ == "__main__": build()
