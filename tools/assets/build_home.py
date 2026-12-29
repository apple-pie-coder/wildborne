#!/usr/bin/env python3
"""Builds what makes a house a home: assets/items/home.glb with lights for the wall, the
hearth and its chimney, the barred door, the shutters, the smoke rack, the sand filter, and
salted, smoked and burnt food.

All shapes are our own. Wood, stone and bark come from the same scans as the houses. Things
for a wall begin at its surface and stand out towards +Z.
"""
import os, sys
import numpy as np
from PIL import Image, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from build_nature import Mesh, OUT, end_grain, graded, lump, merge, prim, rot, tex, unit
from build_crafted import V, broth, lathe, liquid, moved, rope, wound, wrap
from build_building import PLANK, ROWS, beam, block, board, pole
from build_hunt import cut, fish, flesh, scales
from build_water import ring, stave
from glb import Builder
q = np.random.default_rng

def opening(x0, x1, y0, y1, z0, z1):
    """The sooty inside of a fireplace: back, sides and ceiling, seen from the front."""
    m = Mesh()
    for p, n in (([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)], (0, 0, 1)), ([(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)], (1, 0, 0)), ([(x1, y0, z0), (x1, y0, z1), (x1, y1, z1), (x1, y1, z0)], (-1, 0, 0)), ([(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], (0, -1, 0))):
        p = V(*p); n = np.tile(V(*n).astype(float), (4, 1)); k = 0 if abs(n[0][0]) < .5 else 2; m.add(p, n, np.column_stack([p[:, k], p[:, 1] if abs(n[0][1]) < .5 else p[:, 2]])*.8, wound(p, n, np.array([(0, 1, 2), (0, 2, 3)])))
    return m

def logs(r, at, reach, w=.045):
    """Three logs on two stones, burnt where the fire was."""
    fresh, burnt, ends = Mesh(), Mesh(), Mesh()
    for i, (z, y, lean) in enumerate(((-.09, .10, .10), (.08, .10, -.08), (.0, .175, .22))):
        d = V(np.cos(lean), 0, np.sin(lean)); c = V(*at)+V(0, y, z); a, b = c-d*reach, c+d*reach; k = c-d*reach*.42; l = c+d*reach*.46
        fresh.tube([a, (a+k)/2, k], [w*.98, w, w], 11, (1, .4)); burnt.tube([k, c, l], [w, w*.86, w], 11, (1, .4)); fresh.tube([l, (l+b)/2, b], [w, w, w*.97], 11, (1, .4)); ends.disc(a, -d, w*.98, 11).disc(b, d, w*.97, 11)
    return fresh, burnt, ends

def grains(r, spread, count, size, at=(0, 0, 0), heap=0.):
    m = Mesh()
    for i in range(count):
        an, rr = i*2.4, spread*np.sqrt((i+.5)/count); p, n, u, t = lump(r, V(1, .9, 1)*size*r.uniform(.6, 1.3), 4, .4, 7); m.add(p+V(at[0]+np.cos(an)*rr, at[1]+heap*(1-(rr/spread)**2), at[2]+np.sin(an)*rr), n, u, t)
    return m

def mound(r, radius, high, n=28, k=9):
    """A heap of something loose."""
    a = np.linspace(0, 2*np.pi, n+1); f = np.linspace(0, 1, k); bump = 1+.05*np.sin(a*3+1)+.04*np.sin(a*5); bump[-1] = bump[0]
    P = np.array([[np.cos(t)*radius*x*b, high*(np.cos(x*np.pi)*.5+.5)*(1+.05*np.sin(t*4+x*9)), np.sin(t)*radius*x*b] for x in f for t, b in zip(a, bump)]); T = np.array([(i*(n+1)+j, i*(n+1)+j+1, (i+1)*(n+1)+j, i*(n+1)+j+1, (i+1)*(n+1)+j+1, (i+1)*(n+1)+j) for i in range(k-1) for j in range(n)]).reshape(-1, 3); g = np.cross(P[T[:, 1]]-P[T[:, 0]], P[T[:, 2]]-P[T[:, 0]]); g[g[:, 1] < 0] *= -1; N = np.zeros_like(P); [np.add.at(N, T[:, i], g) for i in range(3)]; N = unit(N+1e-12); return Mesh().add(P, N, P[:, [0, 2]]*3, wound(P, N, T))

def mirrored(m):
    p, n, u, t, c = m.out(); back = V(-1, 1, 1); return Mesh().add(p*back, n*back, u, t[:, ::-1])

def sandy():
    r = q(91); n = r.normal(0, 1, (256, 256)); soft = np.asarray(Image.fromarray((r.random((9, 9))*255).astype(np.uint8)).resize((256, 256), Image.BICUBIC), float)/255-.5; return Image.fromarray(((V(.60, .50, .36)*(1+.10*n+.22*soft)[..., None])*255).clip(0, 255).astype(np.uint8))

def crusted(seed):
    """Raw meat under a coat of salt."""
    a = np.asarray(flesh(q(seed), (.34, .11, .085), (.20, .05, .04), (.70, .58, .50), .16).resize((256, 256), Image.LANCZOS), float)/255; r = q(seed+1); s = np.asarray(Image.fromarray((r.random((90, 90))*255).astype(np.uint8)).resize((256, 256), Image.BICUBIC), float)/255; s = np.asarray(Image.fromarray((s*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5)), float)/255+(r.random((256, 256))-.5)*.16; w = np.clip((s-.36)*2.2, 0, 1)[..., None]*.78; return Image.fromarray(((a*(1-w)+V(.80, .77, .72)*w)*255).astype(np.uint8))

def charred(seed):
    r = q(seed); n = sum(np.asarray(Image.fromarray((r.random((k, k))*255).astype(np.uint8)).resize((256, 256), Image.BICUBIC), float)/255*a for k, a in ((7, .5), (28, .3), (90, .2)))[..., None]; return Image.fromarray(((V(.030, .024, .020)+V(.16, .10, .06)*np.clip((n-.55)*3, 0, 1))*255).clip(0, 255).astype(np.uint8))

def build():
    b = Builder(); wood_nor = tex("raw_plank_wall/nor_gl.jpg", 512); plank = tex("raw_plank_wall/diffuse.jpg", 512); stone_nor = tex("rustic_stone_wall_02/nor_gl.jpg", 1024)
    M = {"plank": b.material("boards", graded(plank, (.80, .74, .66), .62, .80), wood_nor, .86), "beam": b.material("beams", graded(plank, (.66, .58, .50), .60, .62), wood_nor, .9), "end": b.material("cut_end", end_grain(q(3)).resize((128, 128)), rough=.9),
         "bark": b.material("bark", graded(tex("pine_bark/diffuse.jpg", 512), (.92, .86, .82), .55, .85), tex("pine_bark/nor_gl.jpg", 512), .95), "pole": b.material("peeled_poles", graded(tex("bark_brown_02/diffuse.jpg", 512), (1.2, 1.0, .80), .45, 1.0), tex("bark_brown_02/nor_gl.jpg", 512), .85),
         "stone": b.material("masonry", graded(tex("rustic_stone_wall_02/diffuse.jpg", 1024), (.94, .97, 1.02), .55, .86), stone_nor, .92), "flag": b.material("flagstone", graded(tex("aerial_rocks_02/diffuse.jpg", 512), (.92, .95, 1.), .3, .92), tex("aerial_rocks_02/nor_gl.jpg", 512), .85),
         "soot": b.material("soot", charred(7), rough=1.), "char": b.material("char", graded(tex("burned_ground_01/diffuse.jpg", 256), (1, 1, 1), .2, .35), None, .95), "ash": b.material("ash", graded(tex("burned_ground_01/diffuse.jpg", 256), (1, 1, 1), .15, 1.5), None, 1.), "cord": b.material("cord", rough=.95, factor=(.30, .225, .115, 1)),
         "clay": b.material("fired_clay", graded(tex("aerial_rocks_02/diffuse.jpg", 256).filter(ImageFilter.GaussianBlur(2)), (1.35, .82, .55), .35, .95), None, .8), "tallow": b.material("tallow", rough=.35, factor=(.62, .55, .38, 1)), "hide": b.material("smoked_hide", graded(tex("bark_brown_02/diffuse.jpg", 256).filter(ImageFilter.GaussianBlur(4)), (1.15, .88, .62), .5, 1.15), rough=.85, double=True),
         "sand": b.material("sand", sandy(), rough=1.), "salt": b.material("salt", rough=.45, factor=(.80, .78, .74, 1))}
    P = lambda name, *parts: b.mesh(name, [prim(b, m, M[k]) for k, m in parts])
    # ---- lights for the wall
    r = q(1); back = board(r, (.105, .36, .024), (0, 0, .012), 1, .006, None, .5); lower = V(0, -.10, .070); upper = V(0, .075, .142); arms = merge(*[board(r, (.030, .030, abs(at[2])-.006), (0, at[1], .024+(at[2]-.03)/2), 2, .004, None, .5) for at in (lower, upper)])
    hold = unit(upper-lower); hoops = merge(*[wrap(tuple(at), .021, .020, 4, tuple(hold), .0042) for at in (lower, upper)]); pegs = Mesh()
    for y in (-.145, .145): pegs.tube([V(0, y, .020), V(0, y, .034)], [.009, .008], 8, (1, 1)).disc(V(0, y, .034), [0, 0, 1], .008, 8)
    P("torch_holder", ("beam", merge(back, arms)), ("cord", hoops), ("pole", pegs)); print("torch leans", np.degrees(np.arctan2(hold[2], hold[1])).round(1), "through", lower, upper)
    r = q(2); shelf = board(r, (.17, .022, .165), (0, -.011, .0825), 0, .005); brace = moved(board(r, (.030, .185, .026), (0, 0, 0), 1, .004, None, .5), rot([1, 0, 0], .72), (0, -.090, .072)); plate = board(r, (.075, .235, .018), (0, -.115, .009), 1, .005, None, .5)
    dish = lathe([(0, .002), (.030, .001), (.050, .008), (.062, .026), (.060, .032), (.055, .029), (.044, .014), (.020, .009), (0, .009)], 30, (4, 6), .02, 4); p, n, u, t, c = dish.out(); a = np.arctan2(p[:, 0], p[:, 2]); far = np.hypot(p[:, 0], p[:, 2]); p[:, 2] += .024*np.exp(-(a/.30)**2)*np.clip(far/.055, 0, 1)**3; dish = Mesh().add(p, n, u, t, c); at = (0, 0, .085)
    fat = liquid(.052, .024); wick = Mesh().tube([V(0, .026, .010), V(.004, .027, .040), V(0, .034, .070), V(0, .045, .077)], [.0032, .0034, .0032, .0022], 7, (1, .1)); P("clay_lamp", ("beam", merge(shelf, brace, plate)), ("clay", moved(dish, at=at)), ("tallow", moved(fat, at=at)), ("char", moved(wick, at=at)))
    loose = (0, 0, 0); P("clay_lamp_loose", ("clay", moved(dish, at=loose)), ("tallow", moved(fat, at=loose)), ("char", moved(wick, at=loose)))
    # ---- the hearth. Its back is at -Z .40 and leans on a wall.
    r = q(4); stone = merge(block((1.56, .24, .92), (0, .12, .06), skip=((1, -1),)), *[block((.30, 1.02, .66), (s*.60, .75, -.07), shift=(s*.31, .1), skip=((1, -1),)) for s in (-1, 1)], block((.94, 1.02, .10), (0, .75, -.35)), block((1.50, .66, .66), (0, 1.87, -.07), shift=(.2, .4)), block((1.16, .20, .58), (0, 2.28, -.11), shift=(.5, .1))); shelf_ = beam(r, (1.66, .13, .16), (0, 1.60, .27), 0); lintel = beam(r, (1.54, .24, .62), (0, 1.38, -.06), 0)
    slab = block((1.60, .05, .96), (0, .262, .065), 1.4); f, burnt, ends = logs(r, (0, .285, -.07), .30); bed = moved(mound(r, .40, .035), at=(0, .286, -.07)); feet = merge(*[Mesh().add(*(lambda l: (l[0]+[s*.19, .315, -.07], l[1], l[2]*.6, l[3]))(lump(r, V(.050, .045, .13), 10, .25, 10))) for s in (-1, 1)])
    P("hearth", ("stone", stone), ("beam", merge(shelf_, lintel)), ("flag", merge(slab, feet)), ("soot", opening(-.449, .449, .287, 1.259, -.299, .255)), ("ash", bed), ("bark", f), ("char", burnt), ("end", ends))
    P("chimney_shaft", ("stone", block((.68, .60, .50), (0, .30, -.14), skip=((1, 1), (1, -1))))); rim = merge(*[block((.80, .09, .13), (0, .045, -.14+s*.245), 1.4) for s in (-1, 1)], *[block((.13, .09, .36), (s*.335, .045, -.14), 1.4) for s in (-1, 1)]); hole = Mesh().add(V((-.27, .01, -.32), (.27, .01, -.32), (.27, .01, .04), (-.27, .01, .04)), np.tile([0, 1., 0], (4, 1)), V((0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0))[:, :2].astype(float), np.array([(0, 2, 1), (0, 3, 2)])); P("chimney_top", ("flag", rim), ("soot", hole))
    # ---- the barred door hangs like the plain one: hinge at X 0, the room at -Z
    r = q(5); leaf = merge(*[board(r, (.160, 1.99, .048), (.090+i*.164, 1.015, 0), 1, .006) for i in range(6)]); ledges = merge(*[board(r, (.94, .13, .036), (.50, y, -.041), 0, .006, None, .5) for y in (.26, 1.72)], board(r, (1.44, .11, .034), (.50, .99, -.040), 0, .006, rot([0, 0, 1], .92), .5)); studs = Mesh()
    for x in (.09, .254, .418, .582, .746, .91):
        for y in (.26, 1.72):
            for z, s in ((.024, 1), (-.058, -1)): studs.tube([V(x, y, z), V(x, y, z+.010*s)], [.012, .009], 8, (1, 1)).disc(V(x, y, z+.010*s), [0, 0, s], .009, 8)
    grip = merge(*[rope([(.88, y+.09, z), (.88, y+.06, z*2.2), (.88, y-.06, z*2.2), (.88, y-.09, z)], .009) for y, z in ((1.02, .040), (1.02, -.050))]); guides = merge(*[board(r, (.055, .17, .05), (x, 1.24, -.083), 1, .006, None, .6) for x in (.26, .72)]); door = [("plank", leaf), ("beam", merge(ledges, guides)), ("cord", grip), ("pole", studs)]; bar = board(r, (.86, .085, .042), (.43, 0, 0), 0, .008, None, .3); P("barred_door", *door); P("door_bar", ("pole", bar))
    P("barred_door_shown", *door[:3], ("pole", merge(studs, moved(bar, at=(.24, 1.24, -.096)))))
    # ---- a shutter: hinge at X 0, the middle of the window at Y 0, its outside at +Z. The pair is for pictures.
    r = q(6); leaf = [("plank", merge(*[board(r, (.145, .92, .026), (.077+i*.149, 0, 0), 1, .004) for i in range(3)])), ("beam", merge(*[board(r, (.43, .075, .022), (.225, y, -.023), 0, .004, None, .5) for y in (-.31, .31)])), ("cord", merge(*[wrap((.006, y, -.012), .017, .05, 5, (0, 1, 0), .0042) for y in (-.31, .31)]))]
    P("shutter", *leaf); P("shutters", *[(k, moved(m if s < 0 else mirrored(m), at=(s*.45, 1.4, 0))) for k, m in leaf for s in (-1, 1)])
    # ---- the smoke rack: a small roof of bark on four poles, hides around the smoke
    r = q(7); legs = [pole(r, (x*.50, -.05, z*.36), (x*.46, 1.52, z*.32), .030, .008) for x in (-1, 1) for z in (-1, 1)]; bars = [pole(r, (-.60, y, z), (.60, y, z), .017, .006, 7) for y, z in ((1.20, -.16), (1.20, .0), (1.20, .16), (1.46, -.33), (1.46, .33))]; ties = merge(*[wrap((x*.46, 1.46, z*.33), .038, .05, 4, (0, 1, 0), .005) for x in (-1, 1) for z in (-1, 1)])
    lids = [board(r, (1.34, .016, .175), (0, 1.60-.075*k+.008*k, s*(.07+k*.155)), 0, .003, rot([1, 0, 0], s*.46), .4) for s in (-1, 1) for k in range(3)]; cap = pole(r, (-.70, 1.66, 0), (.70, 1.66, 0), .034, .006, 9)
    def curtain(x0, z0, x1, z1, y0, y1, seed):
        """Hide laced to the poles: sags between them and hangs in folds."""
        w = q(seed); n, k = 22, 10; f = np.linspace(0, 1, n); g = np.linspace(0, 1, k); d = V(x1-x0, 0, z1-z0); side = unit(np.cross(d, [0, 1, 0])); Pt = np.array([V(x0, y1+(y0-y1)*v+.018*np.sin(u*9+seed)*v, z0)+d*u+side*(.028*np.sin(u*np.pi*7+seed)*v**.6+.012*np.sin(u*23)) for v in g for u in f]); T = np.array([(i*n+j, i*n+j+1, (i+1)*n+j, i*n+j+1, (i+1)*n+j+1, (i+1)*n+j) for i in range(k-1) for j in range(n-1)]).reshape(-1, 3); fn = np.cross(Pt[T[:, 1]]-Pt[T[:, 0]], Pt[T[:, 2]]-Pt[T[:, 0]]); N = np.zeros_like(Pt); [np.add.at(N, T[:, i], fn) for i in range(3)]; N = unit(N); return Mesh().add(Pt, N, np.array([(u*1.3, v) for v in g for u in f]), T)
    hides = merge(curtain(-.50, -.36, .50, -.36, .62, 1.47, 3), curtain(.50, -.36, .50, .34, .66, 1.47, 5), curtain(-.50, .34, -.50, -.36, .64, 1.47, 8)); stones = Mesh()
    for i in range(9): an = i*2*np.pi/9; s = V(r.uniform(.07, .095), r.uniform(.05, .07), r.uniform(.06, .08)); p, n, u, t = lump(r, s, 11, .28, 12); k = rot([0, 1, 0], -an); stones.add(p@k.T+[np.cos(an)*.27, s[1]*.5, np.sin(an)*.25], n@k.T, u*.6, t)
    f, burnt, ends = logs(r, (0, -.055, 0), .17, .026); P("smoke_rack", ("pole", merge(*[l[0] for l in legs+bars], cap[0])), ("end", merge(*[l[1] for l in legs+bars], cap[1], ends)), ("bark", merge(*lids, f)), ("cord", ties), ("hide", hides), ("flag", stones), ("ash", mound(r, .24, .03)), ("char", burnt))
    dark = flesh(q(12), (.21, .060, .030), (.10, .022, .012), (.36, .20, .10), .12).resize((256, 256), Image.LANCZOS); smoked = b.material("smoked_meat", dark, rough=.72, double=True); r = q(8); strips = Mesh()
    for i in range(24): x = -.48+(i % 12)*.087+r.normal(0, .008); z = (-.16, .0, .16)[i % 3]; high = r.uniform(.16, .30); strips.tube([(x, 1.225, z+.012), (x+r.normal(0, .006), 1.225-high*.4, z+.016), (x+r.normal(0, .010), 1.225-high, z+.010)], lambda j, a, w=r.uniform(.016, .024): w*(.7, 1, .55)[j]*(1+.55*np.cos(a*2)), 9, (.6, .3))
    b.mesh("smoke_load", [prim(b, strips, smoked)])
    # ---- the filter: sand in a tub over another tub
    r = q(9)
    def tub(y0, tall, radius, count, seed):
        w = q(seed); cuts = np.cumsum(w.uniform(.85, 1.15, count)); cuts = np.concatenate([[0], cuts/cuts[-1]*2*np.pi]); outer = lambda y: radius*(1+.06*y); body = merge(*[stave(w, cuts[i], cuts[i+1], tall, outer, .022) for i in range(count)]); hoop = merge(*[ring(y*tall, outer(y)+.008, .0085, w) for y in (.18, .82)]); fl = Mesh().disc(V(0, .035, 0), [0, 1, 0], radius*.96, 24); p, n, u, t, c = fl.out(); fl = Mesh().add(p, n, np.column_stack([p[:, 0]/PLANK, ROWS[3][0]+(ROWS[3][1]-ROWS[3][0])*(p[:, 2]/radius*.45+.5)]), t); return [moved(m, at=(0, y0, 0)) for m in (body, hoop, fl)]
    low, high = tub(0, .36, .27, 13, 21), tub(.62, .52, .23, 12, 22); posts = [pole(r, (np.cos(a)*.345, -.04, np.sin(a)*.345), (np.cos(a)*.315, .92, np.sin(a)*.315), .026, .006) for a in (.5, .5+np.pi/2, .5+np.pi, .5+np.pi*1.5)]; rungs = merge(*[pole(r, (np.cos(a)*.33, .60, np.sin(a)*.33), (np.cos(a+np.pi)*.33, .60, np.sin(a+np.pi)*.33), .020, .004, 8)[0] for a in (.5, .5+np.pi/2)]); lash = merge(*[moved(ring(0, .285, .006, q(5), 2, 6), at=(0, y, 0)) for y in (.80,)]); reed = Mesh().tube([V(.02, .63, .02), V(.02, .52, .02), V(.03, .43, .03)], [.013, .012, .011], 9, (1, .3))
    P("sand_filter", ("plank", merge(low[0], high[0])), ("beam", merge(low[2], high[2])), ("bark", merge(low[1], high[1])), ("pole", merge(*[l[0] for l in posts], rungs, reed)), ("end", merge(*[l[1] for l in posts])), ("cord", lash), ("sand", moved(mound(r, .222, .030), at=(0, 1.045, 0))))
    # ---- sand, salt, and food that keeps
    r = q(10); P("sand", ("sand", merge(mound(r, .13, .075), grains(r, .15, 60, .0035, (0, .002, 0))))); a = np.linspace(0, 2*np.pi, 41); f = np.linspace(0, 1, 8); flap = np.array([[np.cos(t)*x*.115*(1+.10*np.sin(t*3+1)), .004+.030*x**3*(1+.55*np.sin(t*4)), np.sin(t)*x*.105*(1+.08*np.sin(t*2))] for x in f for t in a]); t_ = np.array([(i*41+j, i*41+j+1, (i+1)*41+j, i*41+j+1, (i+1)*41+j+1, (i+1)*41+j) for i in range(7) for j in range(40)]).reshape(-1, 3); g = np.cross(flap[t_[:, 1]]-flap[t_[:, 0]], flap[t_[:, 2]]-flap[t_[:, 0]]); g[g[:, 1] < 0] *= -1; N = np.zeros_like(flap); [np.add.at(N, t_[:, k], g) for k in range(3)]; N = unit(N+1e-12); cloth = Mesh().add(flap, N, flap[:, [0, 2]]*3+.5, wound(flap, N, t_))
    P("salt", ("hide", cloth), ("salt", merge(moved(mound(r, .056, .040), at=(0, .006, 0)), grains(r, .062, 90, .0026, (0, .010, 0), .034))))
    coat = b.material("salted_meat", crusted(31), rough=.75); m, k = cut(3, .085); bone = b.material("bone", graded(tex("aerial_rocks_02/diffuse.jpg", 128), (1.12, 1.02, .82), .25, 1.75), rough=.55); crumbs = Mesh(); p, n, u, t, c = m.out(); w = q(33)
    for i in w.choice(len(p), 150): g = lump(w, V(1, 1, 1)*w.uniform(.0012, .0026), 3, .4, 6); crumbs.add(g[0]+p[i], g[1], g[2], g[3])
    b.mesh("salted_meat", [prim(b, m, coat), prim(b, k, bone), prim(b, crumbs, M["salt"])]); lay = rot([1, 0, 0], np.pi/2)
    slabs = Mesh(); w = q(34)
    for i in range(3): g = list(lump(w, V(.086, .015, .040), 26, .30, 14)); g[0] = np.sign(g[0])*np.abs(g[0]/V(.086, .015, .040))**.62*V(.086, .015, .040); g[0][:, 1] += .006*np.sin(g[0][:, 0]*38+i*2)+.0016*np.sin(g[0][:, 2]*420+g[0][:, 0]*30); k_ = rot([0, 1, 0], (.1, -.35, .5)[i]); slabs.add(g[0]@k_.T+V((-.02, .017, .035), (.01, .019, -.040), (0, .047, .0))[i], g[1]@k_.T, np.column_stack([g[0][:, 0]*5+i*.3, g[0][:, 2]*5]), g[3])
    b.mesh("smoked_meat", [prim(b, slabs, smoked)])
    for name, args, rough in (("salted_fish", ((.36, .37, .33), (.60, .59, .52), (.84, .82, .76), (.78, .77, .72)), .7), ("smoked_fish", ((.13, .070, .022), (.46, .27, .085), (.62, .42, .17), (.30, .16, .05)), .32)):
        body, fins = fish(.34); look = b.material(name, scales(q(6), *args), rough=rough, double=True); parts_body = moved(body, lay, (0, .024, 0)); parts = [prim(b, parts_body, look), prim(b, moved(fins, lay, (0, .024, 0)), look)]
        if name == "salted_fish": p, n, u, t, c = parts_body.out(); up = np.flatnonzero((n[:, 1] > .35) & (np.abs(p[:, 0]) < .13)); w = q(8); dust = Mesh(); [dust.add(g[0]+p[i], g[1], g[2], g[3]) for i in w.choice(up, 80) for g in (lump(w, V(1, .7, 1)*w.uniform(.0010, .0022), 3, .4, 6),)]; parts.append(prim(b, dust, M["salt"]))
        b.mesh(name, parts)
    lumps = Mesh(); w = q(35)
    for i, (s, at) in enumerate((((.060, .026, .042), (0, .024, 0)), ((.030, .018, .026), (.062, .015, .030)), ((.022, .014, .020), (-.055, .012, -.030)))): g = lump(w, V(*s), 14, .42, 16); lumps.add(g[0]+V(*at), g[1], g[2], g[3])
    P("burnt_food", ("soot", lumps))
    b.save(OUT+"items/home.glb"); print(os.path.getsize(OUT+"items/home.glb")//1024, "KB")

if __name__ == "__main__": build()
