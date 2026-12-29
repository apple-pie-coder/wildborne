#!/usr/bin/env python3
"""Everything for life on the water: assets/items/shore.glb with driftwood, mussels, seaweed,
resin, the bucket, the paddle, the shell knife, the jetty and the raft, assets/nature/shore.glb
with what lies on beaches and under water, and assets/foliage/seaweed.png.

All shapes are our own; the seaweed, the shells and the resin are painted here. Wood and stone
come from the same scans as the houses. Things lie on the ground at y 0. Tools stand upright
with the place of the hand at y 0.11, like all others in build_crafted.py. The raft floats: the
water is at y 0 and its bow points to -Z.
"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from build_nature import Mesh, OUT, bleed, end_grain, graded, lump, merge, prim, rot, save_card, tex, unit
from build_crafted import HOLD, V, broth, handle, lathe, liquid, moved, rope, wound, wrap
from build_building import PLANK, ROWS, block, board, pole
from build_finds import cast, lumps
from build_water import ring, stave
from glb import Builder, normals
q = np.random.default_rng
CELL = 2.4


def cloudy(r, n, parts):
    """Soft noise from 0 to 1, a sum of grids with their weights."""
    return sum(np.asarray(Image.fromarray((r.random((k, k))*255).astype(np.uint8)).resize((n, n), Image.BICUBIC), float)/255*w for k, w in parts)

# ---- pictures ---------------------------------------------------------------------
def seaweed_card(r, n=512):
    """Four long blades side by side: leathery, wavy at the edge, with a paler rib."""
    img = np.zeros((n, n, 4), float); y, x = np.mgrid[0:n, 0:n]/n; tone = cloudy(r, n, ((6, .5), (24, .3), (90, .2)))
    for k in range(4):
        f = y[:, 0]; mid = (k+.5)/4+.018*np.sin(f*9+k*2)*f; wide = (.030+.062*np.sin(np.clip((1-f)*1.05, 0, 1)*np.pi)**.55)*(1+.035*np.sin(f*64+k*2)+.030*np.sin(f*117+k*3)+.020*np.sin(f*233+k)); wide[f > .90] *= 1-.55*(f[f > .90]-.90)/.10
        d = (x-mid[:, None])/wide[:, None]; inside = np.abs(d) < 1; rib = np.exp(-(d*7)**2); wave = .5+.5*np.sin(d*4+y*95+tone*6)
        shade = (.52+.42*tone+.20*wave*np.abs(d))[..., None]; col = V(.36, .315, .085)*shade*(1-.25*(y[..., None])); col = col+rib[..., None]*V(.17, .15, .05); hole = cloudy(r, n, ((60, 1.),)) > .975
        img[inside, :3] = col[inside]; img[inside & ~hole, 3] = 1
    a = img[..., 3:]; return bleed((img[..., :3]*a).astype(np.float32), a.astype(np.float32))

def shell_picture(r, n=256):
    """The outside of a mussel: blue-black, with the rings of its years and worn at the hinge."""
    y, x = np.mgrid[0:n, 0:n]/n; tone = cloudy(r, n, ((5, .5), (30, .3), (100, .2))); rings = .5+.5*np.sin((x+tone*.05)*70+np.sin(x*22)*2); l = (.52+.35*rings+.45*tone)[..., None]
    col = V(.070, .082, .135)*l; worn = np.clip((.30-x+tone*.22)*3.2, 0, 1)[..., None]; return Image.fromarray(((col*(1-worn)+V(.34, .30, .38)*(.6+.6*tone[..., None])*worn).clip(0, 1)*255).astype(np.uint8))

def pearl_picture(r, n=256):
    """The inside: pale, with a blue rim."""
    y, x = np.mgrid[0:n, 0:n]/n; tone = cloudy(r, n, ((4, .6), (14, .4))); edge = np.clip((np.maximum(np.abs(y-.5)*2, x)-.62)*2.6, 0, 1)[..., None]; col = V(.72, .73, .76)*(.82+.25*tone[..., None])+V(.02, -.01, .05)*np.sin(tone*24)[..., None]; return Image.fromarray(((col*(1-edge)+V(.16, .18, .30)*edge).clip(0, 1)*255).astype(np.uint8))

def amber(r, n=128):
    tone = cloudy(r, n, ((5, .6), (18, .4)))[..., None]; return Image.fromarray(((V(.44, .17, .016)*(1-tone)+V(.84, .46, .085)*tone).clip(0, 1)*255).astype(np.uint8))

# ---- shapes -----------------------------------------------------------------------
def line(path, r, close=1.):
    """A thick rope seen from a few steps away: one tube whose twist is only hinted at."""
    path = np.array(path, float); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]); n = max(int(L[-1]/(r*3.4/close)), 4); s = np.linspace(0, L[-1], n); way = np.stack([np.interp(s, L, path[:, k]) for k in range(3)], 1)
    return Mesh().tube(way, lambda i, a: r*(1+.16*np.cos(a*2-i*1.5)), 6, (1, .05))

def turns(c, r, length, count, axis=(0, 1, 0), wire=.006):
    """Such a rope wound around a post."""
    a = np.linspace(0, 2*np.pi*count, int(count*12)); y = unit(np.array(axis, float)); x = unit(np.cross(y, [.2, .1, 1])); z = np.cross(x, y); return line(np.array(c)+np.cos(a)[:, None]*x*r+np.sin(a)[:, None]*z*r+np.outer(np.linspace(-.5, .5, len(a))*length, y), wire, .8)

def shell(long=.062, wide=.030, deep=.0125, inside=False, rows=9, cols=9):
    """Half a mussel. The hinge is at x 0, it opens towards -y; the middle line runs along +x."""
    f = np.linspace(0, 1, rows); s = np.linspace(-1, 1, cols); P, U = [], []
    for i, k in enumerate(f):
        half = wide*.5*np.sin(np.pi*np.clip(k*.86+.05, 0, 1))**.62*(1 if k > 0 else .25)+.0015; side = .0045*np.sin(k*np.pi)
        for j, w in enumerate(s): P.append((k*long, deep*np.sin(np.pi*np.clip(k*.80+.12, 0, 1))**.8*np.sqrt(max(1-w*w, 0)), w*half+side)); U.append((k, .5+w*.46))
    P = np.array(P); t = np.array([(i*cols+j, i*cols+j+1, (i+1)*cols+j) for i in range(rows-1) for j in range(cols-1)]+[(i*cols+j+1, (i+1)*cols+j+1, (i+1)*cols+j) for i in range(rows-1) for j in range(cols-1)]); up = np.tile(V(0, 1, 0), (len(P), 1)); t = wound(P, up, t); N = normals(P, t)
    if inside: P = P*V(.985, .90, .97)-V(0, .0009, 0); N = -N; t = t[:, ::-1]
    return Mesh().add(P, N, np.array(U), t)

def mussel(at, turn, big=1., gap=.0, rows=9, cols=9):
    """Both halves of a mussel, `gap` radians open. Outside, inside."""
    lean = rot([0, 0, 1], gap); flip = np.diag([1., -1, 1]); outer, inner = Mesh(), Mesh()
    for s in (1, -1):
        for m, o in ((outer, shell(rows=rows, cols=cols)), (inner, shell(inside=True, rows=rows, cols=cols))):
            p, n, u, t, c = o.out(); p, n = p@lean.T, n@lean.T
            if s < 0: p, n, t = p@flip, n@flip, t[:, ::-1]
            m.add(p*big@turn.T+V(*at), n@turn.T, u, t)
    return outer, inner

def any_turn(r): return rot(unit(r.normal(0, 1, 3)), r.uniform(0, 6.3))

def drift(seed, long, thick, bent, roots, branch=True):
    """A trunk the sea has peeled and bleached: bent, tapered, with the stumps of roots and boughs."""
    r = q(seed); m, ends = Mesh(), Mesh(); s = np.linspace(-.5, .5, 15); way = np.stack([s*long, thick*.62+.05*np.sin(s*5+seed), bent*np.cos(s*np.pi*1.1)+.035*np.sin(s*11+seed)], 1); ph = r.uniform(0, 6.3, 4)
    girth = lambda i, a: thick*(1.12-.42*(i/14.))*(1+.10*np.sin(a*3+ph[0]+i*.35)+.06*np.sin(a*5+ph[1]-i*.5)+.035*np.sin(a*9+ph[2]))*(1 if 0 < i < 14 else .86)
    m.tube(way, girth, 18, (1.6, .9)); ends.disc(way[0], [-1, .05, 0], thick*.95, 18).disc(way[-1], [1, .05, 0], thick*.60, 18)
    for k in range(roots):
        a = k*2*np.pi/roots+r.normal(0, .25); d = unit(V(-1.25, .75*np.sin(a)+.25, 1.1*np.cos(a))); L = r.uniform(.22, .42)*thick/.13; f = np.linspace(0, 1, 7)[:, None]; path = way[1]+V(0, 0, 0)+d*L*f+V(-.10, .02, 0)*f*f+r.normal(0, .010, (7, 3))*f; m.tube(path, thick*np.array([.50, .44, .36, .28, .20, .13, .05]), 9, (.6, .6))
    for k in range(3 if branch else 0):
        i = 5+k*3; a = r.uniform(.2, np.pi-.2); d = unit(V(.55, np.sin(a), np.cos(a))); L = r.uniform(.16, .46); f = np.linspace(0, 1, 6)[:, None]; path = way[i]+d*L*f+r.normal(0, .012, (6, 3))*f; m.tube(path, thick*np.array([.34, .30, .26, .21, .15, .06]), 9, (.6, .6))
    return m, ends

def blades(seed, count, spread, tall, flat=0., wide=.30):
    """Seaweed that grows from one spot. `flat` lets the tips trail along the surface."""
    r = q(seed); m = Mesh()
    for i in range(count):
        an = i*2.4+r.normal(0, .3); k = r.integers(4); out = V(np.cos(an), 0, np.sin(an)); base = out*spread*r.uniform(.1, 1)-V(0, .04, 0); high = tall*r.uniform(.65, 1.05); n = 8; f = np.linspace(0, 1, n); lean = out*r.uniform(.12, .34); trail = unit(V(1, 0, .35)+r.normal(0, .25, 3)*V(1, 0, 1)); side = unit(np.cross(V(0, 1, 0), out))
        # Upright first, then bent over in an even curve until it trails.
        fine = np.linspace(0, 1, 60); bend = np.clip((fine-(1-flat-.28))/.46, 0, 1); bend = 1.42*bend*bend*(3-2*bend)*(flat > 0); rise = np.cumsum(np.cos(bend))/60; reach = np.cumsum(np.sin(bend))/60
        P, N, U, C = [], [], [], []
        for g in f:
            up = high*np.interp(g, fine, rise); along = high*np.interp(g, fine, reach); mid = base+V(0, up, 0)+lean*g*high+trail*along+side*.05*np.sin(g*6+i); twist = side*np.cos(g*1.6+i)+out*np.sin(g*1.6+i)
            for w in (-.5, .5): P.append(mid+twist*wide*w*(high/1.2)**.5); N.append(unit(np.cross(twist, V(0, 1, 0))+V(0, .8, 0))); U.append((k*.25+.008+.234*(w+.5), .995-.985*g)); C.append((g**1.4, r.random()*0+i*.137 % 1, .45+.55*g, 1))
        P, N, U, C = map(np.array, (P, N, U, C)); t = np.array([(2*i, 2*i+1, 2*i+2) for i in range(n-1)]+[(2*i+1, 2*i+3, 2*i+2) for i in range(n-1)]); m.add(P, N, U, wound(P, N, t), C)
    return m

def heap(seed, count, radius, high, wide=.075, long=.34):
    """Blades thrown on a pile."""
    r = q(seed); m = Mesh()
    for i in range(count):
        a = r.uniform(0, 6.3); d = V(np.cos(a), 0, np.sin(a)); side = V(-d[2], 0, d[0]); c = V(*(r.normal(0, radius*.40, 2)), 0)[[0, 2, 1]]; n = 9; f = np.linspace(-.5, .5, n); k = r.integers(4); lift = high*(i+1)/count; P, N, U = [], [], []; w1 = r.uniform(5, 9); w2 = r.uniform(0, 6)
        for g in f:
            mid = c+d*long*g+side*.030*np.sin(g*w1+w2); y = .006+lift*np.exp(-((mid[0]**2+mid[2]**2)/(radius*.85)**2))+.008*np.sin(g*17+w2)
            for w in (-.5, .5): P.append(mid+side*wide*w+V(0, y+.010*np.sin(g*23+w*5+w2), 0)); N.append((0, 1, 0)); U.append((k*.25+.02+.21*(w+.5), .98-.95*(g+.5)))
        P, N, U = map(np.array, (P, N, U)); t = np.array([(2*j, 2*j+1, 2*j+2) for j in range(n-1)]+[(2*j+1, 2*j+3, 2*j+2) for j in range(n-1)]); t = wound(P, N.astype(float), t); m.add(P, unit(normals(P, t)+V(0, .4, 0)), U, t)
    return m

PADDLE_MIDDLE = 1.05

def paddle_blade():
    """Cut out of a board: long shoulders, a round end, thick in the middle."""
    n = 15; ys = np.linspace(0, 1, n); half = np.interp(ys, [0, .12, .45, .8, .93, 1], [.020, .046, .072, .078, .062, .020]); P, U = [], []; cols = 7
    for s in (1, -1):
        for i, y in enumerate(ys):
            for j, w in enumerate(np.linspace(-1, 1, cols)): thick = (.0135-.006*y)*(1-abs(w)**2.2)+.0028; P.append((s*thick, 1.64+y*.46, HOLD+w*half[i])); U.append((P[-1][1]/PLANK, ROWS[3][0]+(ROWS[3][1]-ROWS[3][0])*(.5+w*.44)))
    P, U = np.array(P), np.array(U); k = n*cols; t = [(o+i*cols+j, o+i*cols+j+1, o+(i+1)*cols+j) for o in (0, k) for i in range(n-1) for j in range(cols-1)]+[(o+i*cols+j+1, o+(i+1)*cols+j+1, o+(i+1)*cols+j) for o in (0, k) for i in range(n-1) for j in range(cols-1)]
    rim = [i*cols for i in range(n)]+[(n-1)*cols+j for j in range(1, cols)]+[i*cols+cols-1 for i in range(n-2, -1, -1)]; t += [(a, b, a+k) for a, b in zip(rim, rim[1:])]+[(b, b+k, a+k) for a, b in zip(rim, rim[1:])]; t = np.array(t); out = P-V(0, 0, HOLD); out[:, 1] = 0; out[:, 0] *= 30; out = out+1e-9; t = wound(P, unit(out), t)
    return Mesh().add(P, normals(P, t), U, t)


def build():
    b = Builder(); wood_nor = tex("raw_plank_wall/nor_gl.jpg", 512); plank = tex("raw_plank_wall/diffuse.jpg", 1024); brown, brown_nor = tex("bark_brown_02/diffuse.jpg", 512), tex("bark_brown_02/nor_gl.jpg", 512); rng = q(5)
    pale = graded(brown, (1.10, 1.05, .96), .30, 1.22); pale_end = graded(end_grain(rng), (1.02, 1.0, .96), .35, .66)
    M = {"drift": b.material("driftwood", pale, brown_nor, .92), "drift_end": b.material("driftwood_end", pale_end, rough=.95), "shell": b.material("mussel_shell", shell_picture(q(1)), rough=.34), "pearl": b.material("mussel_inside", pearl_picture(q(2)), rough=.28),
         "flesh": b.material("mussel_flesh", rough=.42, factor=(.72, .33, .085, 1)), "resin": b.material("resin", amber(q(3)), rough=.16), "bark": b.material("bark", graded(tex("pine_bark/diffuse.jpg", 512), (.92, .86, .82), .55, .85), tex("pine_bark/nor_gl.jpg", 512), .95),
         "bast": b.material("inner_bark", rough=.9, factor=(.42, .235, .12, 1)), "boards": b.material("boards", graded(plank, (.80, .74, .66), .62, .80), wood_nor, .86), "wet": b.material("wet_boards", graded(plank, (.62, .57, .50), .55, .62), wood_nor, .72), "peeled": b.material("peeled_wood", graded(brown, (1.25, 1.02, .78), .45, 1.05), brown_nor, .82),
         "end": b.material("cut_end", end_grain(rng), rough=.9), "cord": b.material("cord", rough=.95, factor=(.30, .225, .115, 1)), "stone": b.material("ground_stone", graded(tex("aerial_rocks_02/diffuse.jpg", 512), (.82, .86, .92), .25, .7), tex("aerial_rocks_02/nor_gl.jpg", 512), .85)}
    P = lambda name, *parts: b.mesh(name, [prim(b, m, M[k]) for k, m in parts])

    # ---- driftwood to carry: three short pieces
    bits = [drift(30+i, .52+.08*i, .038-.004*i, .02, 0, i == 0) for i in range(3)]; lay = [(rot([0, 1, 0], .10), (0, 0, -.045)), (rot([0, 1, 0], -.12), (.02, 0, .045)), (rot([0, 1, 0], .24), (-.02, .058, .005))]
    P("driftwood", ("drift", merge(*[moved(m, w, at) for (m, _), (w, at) in zip(bits, lay)])), ("drift_end", merge(*[moved(e, w, at) for (_, e), (w, at) in zip(bits, lay)])))

    # ---- mussels: closed, opened by the fire, and the empty halves
    r = q(11); closed = [mussel((np.cos(i*2.4)*.034*np.sqrt(i), .017+.017*(i > 5), np.sin(i*2.4)*.034*np.sqrt(i)), rot([0, 1, 0], i*1.7)@rot([1, 0, 0], r.normal(0, .35))@rot([0, 0, 1], r.normal(.0, .14)), r.uniform(.95, 1.2), .015) for i in range(9)]
    P("mussels", ("shell", merge(*[o for o, _ in closed])), ("pearl", merge(*[k for _, k in closed]))); opened, food = [], Mesh()
    for i in range(6):
        at = V(np.cos(i*2.4)*.050*np.sqrt(i), .026, np.sin(i*2.4)*.050*np.sqrt(i)); w = rot([0, 1, 0], i*1.9)@rot([1, 0, 0], .35+r.normal(0, .15)); opened.append(mussel(at, w, 1.18, .42)); g = lump(r, V(.017, .0065, .0095), 9, .15, 10); food.add((g[0]+V(.036, .0, 0))@w.T*1.18+at, g[1]@w.T, g[2], g[3])
    P("roasted_mussels", ("shell", merge(*[o for o, _ in opened])), ("pearl", merge(*[k for _, k in opened])), ("flesh", food)); halves, insides = Mesh(), Mesh()
    for i in range(7):
        w = rot([0, 1, 0], i*2.2)@rot([1, 0, 0], np.pi*(i % 2)+r.normal(0, .18)); at = V(np.cos(i*2.4)*.040*np.sqrt(i), .004+(.013 if i % 2 else 0)+.006*(i > 4), np.sin(i*2.4)*.040*np.sqrt(i))
        for m, o in ((halves, shell()), (insides, shell(inside=True))): p, n, u, t, c = o.out(); m.add(p*1.15@w.T+at, n@w.T, u, t)
    P("mussel_shells", ("shell", halves), ("pearl", insides))

    # ---- seaweed, fresh and dried
    card = seaweed_card(q(21)); save_card("seaweed", card); look = np.asarray(card).copy(); fresh = b.material("seaweed", card, rough=.38, alpha=.5, double=True); dry = np.asarray(graded(card, (1.0, 1.10, .80), .80, 1.05)); dried = b.material("dried_seaweed", Image.fromarray(np.dstack([dry, look[..., 3]])), rough=.72, alpha=.5, double=True)
    b.mesh("seaweed", [prim(b, heap(31, 26, .17, .085), fresh)]); b.mesh("dried_seaweed", [prim(b, heap(32, 15, .10, .030, .085, .28), dried), prim(b, wrap((0, .020, 0), .036, .022, 4, (1, 0, 0), .0034, 1.), M["cord"])])

    # ---- resin on the bark it ran down
    sheet, inner = Mesh(), Mesh(); a = np.linspace(-1.1, 1.1, 13); r = q(12)
    for m, R1, s in ((sheet, .060, 1), (inner, .053, -1)):
        p = np.array([(x, np.cos(k)*R1-.026, np.sin(k)*R1) for x in np.linspace(-.095, .095, 9) for k in a]); n = np.array([(0, np.cos(k)*s, np.sin(k)*s) for _ in range(9) for k in a]); t = np.array([(j*13+i, j*13+i+1, j*13+i+13) for j in range(8) for i in range(12)]+[(j*13+i+1, j*13+i+14, j*13+i+13) for j in range(8) for i in range(12)]); p[:, 0] += np.tile(.010*np.sin(a*5), 9)*np.sign(p[:, 0]); m.add(p, n, np.stack([p[:, 2]*4, p[:, 0]*3], 1), wound(p, n, t))
    drops = Mesh()
    for i in range(12):
        k = r.uniform(-.75, .75); x = r.uniform(-.070, .070); size = V(r.uniform(.013, .026), r.uniform(.008, .014), r.uniform(.011, .018))*(1.5 if i < 3 else 1); g = lump(r, size, 8, .06, 10); w = rot([1, 0, 0], k); drops.add(g[0]@w.T+V(x, np.cos(k)*.062-.026, np.sin(k)*.062), g[1]@w.T, g[2]*.5, g[3])
    P("resin", ("bark", sheet), ("bast", inner), ("resin", drops))

    # ---- the bucket: staves, two withies, a rope to carry it
    r = q(13); n = 13; tall = .27; outer = lambda y: .118+.030*y; cut = np.cumsum(r.uniform(.88, 1.12, n)); cut = np.concatenate([[0], cut/cut[-1]*2*np.pi]); staves = [stave(r, cut[i], cut[i+1], tall, outer, .014) for i in range(n)]
    for i in (0, n//2):
        # Two staves stand higher and hold the rope.
        p, nn, u, t, c = staves[i].out(); p = p.copy(); p[:, 1] *= 1.17; staves[i] = Mesh().add(p, nn, u, t)
    hoops = merge(*[ring(y*tall, outer(y)+.005, .0062, r) for y in (.16, .74)]); floor = Mesh().disc(V(0, .022, 0), [0, 1, 0], .108, 26); p, nn, u, t, c = floor.out(); floor = Mesh().add(p, nn, np.column_stack([p[:, 0]/PLANK, ROWS[3][0]+(ROWS[3][1]-ROWS[3][0])*(p[:, 2]/.108*.45+.5)]), t)
    ears = [((cut[i]+cut[i+1])/2, V(np.cos((cut[i]+cut[i+1])/2)*.141, tall*1.09, np.sin((cut[i]+cut[i+1])/2)*.141)) for i in (0, n//2)]; one, two = ears[0][1], ears[1][1]; f = np.linspace(0, 1, 30)[:, None]
    up = one*(1-f)+two*f+V(0, 1, 0)*np.sin(f*np.pi)*.150; over = unit(np.cross(two-one, V(0, 1, 0))); down = one*1.04*(1-f)+two*1.04*f+over*np.sin(f*np.pi)*.150*np.sign(over[0])-V(0, 1, 0)*np.sin(f*np.pi)**.5*.018
    lashes = lambda: merge(*[wrap(tuple(e*V(1, 1, 1)), .013, .026, 4, (0, 1, 0), .0036) for _, e in ears]); body = [("boards", merge(*staves)), ("wet", floor), ("bark", hoops)]
    P("bucket", *body, ("cord", merge(rope(down, .0062), lashes())))
    for name, deep, shallow, floor_ in (("bucket_water", (.050, .070, .048), (.17, .165, .095), .25), ("bucket_clean", (.060, .105, .115), (.27, .30, .25), .45)):
        top = b.material(name+"_surface", broth(len(name), deep, shallow, floor_), rough=.06); b.mesh(name, [prim(b, m, M[k]) for k, m in body]+[prim(b, merge(rope(up, .0062), lashes()), M["cord"]), prim(b, liquid(outer(.80)-.0145, tall*.80), top)])

    # ---- the paddle: a pole with a cross grip and a blade
    path, shaft, ends = handle(1.72, .0185, .0170, 14, .003); grip = [V(0, .012, HOLD-.055), V(.002, .018, HOLD), V(0, .012, HOLD+.055)]; cross = Mesh().tube(grip, [.0135, .0165, .0135], 12, (1, .35)); caps = Mesh().disc(grip[0], [0, 0, -1], .0135, 12).disc(grip[-1], [0, 0, 1], .0135, 12); bind = merge(wrap((0, 1.665, HOLD), .0205, .05, 9, (0, 1, 0), .0034), wrap((0, .046, HOLD), .0215, .026, 5, (0, 1, 0), .0034))
    # Its middle is where one carries it. The upper grip is a good metre above that.
    middle = lambda m: moved(m, np.eye(3), (0, -PADDLE_MIDDLE, 0)); P("paddle", ("peeled", middle(merge(shaft, cross))), ("end", middle(caps)), ("boards", middle(paddle_blade())), ("cord", middle(bind)))

    # ---- a knife with an edge of shell
    path, shaft, ends = handle(.150, .0145, .0135, 15, .003); turn = rot([1, 0, 0], np.pi/2)@rot([0, 1, 0], np.pi/2)@rot([0, 0, 1], np.pi/2); edge = Mesh(); lining = Mesh()
    for m, o in ((edge, shell(.095, .044, .0095)), (lining, shell(.095, .044, .0095, True))): p, n_, u, t, c = o.out(); w = np.array([[0, 1., 0], [1, 0, 0], [0, 0, -1]]); m.add(p@w.T+V(-.002, .128, HOLD+.004), n_@w.T, u, wound(p@w.T, n_@w.T, t))
    P("shell_knife", ("peeled", shaft), ("end", ends), ("shell", edge), ("pearl", lining), ("cord", merge(wrap((0, .135, HOLD), .0155, .034, 8, (0, 1, 0), .0030), wrap((0, .030, HOLD), .0155, .012, 3, (0, 1, 0), .0030))))

    # ---- a jetty: one cell of deck, two piles that go down into the bed. It runs along Z.
    r = q(16); deck = merge(*[board(r, (CELL-.004, .042, .2-.005), (r.normal(0, .004), -.021+r.normal(0, .0012), -CELL/2+.1+i*.2), 0, .005, None, .3) for i in range(12)]); beams = merge(*[board(r, (.10, .13, CELL-.004), (x, -.107, 0), 2, .010, None, .5) for x in (-.86, .86)], board(r, (2.10, .12, .12), (0, -.232, 0), 0, .010, None, .5)); piles, tops = [], []
    for x in (-.86, .86): m, e = pole(r, (x*1.03, -5.2, .0), (x, -.172, 0), .092, .02, 14); piles.append(m); tops.append(e)
    bind = merge(*[merge(turns((x, -.232, 0), .108, .10, 5), turns((x, -.232, .0), .096, .10, 4, (1, 0, 0))) for x in (-.86, .86)]); P("jetty", ("boards", deck), ("wet", beams), ("bark", merge(*piles)), ("cord", bind)); short = [pole(r, (x*1.01, -1.15, .0), (x, -.172, 0), .092, .008, 14) for x in (-.86, .86)]
    P("jetty_shown", ("boards", deck), ("wet", beams), ("bark", merge(*[m for m, _ in short])), ("end", merge(*[e for _, e in short])), ("cord", bind))

    # ---- the raft: eight trunks, three cross beams, a low deck, a lashed crate and a stone for an anchor
    r = q(17); trunks, cuts = [], []; xs = np.linspace(-1.085, 1.085, 8)
    for i, x in enumerate(xs):
        half = 1.88+r.normal(0, .07)-.05*abs(i-3.5); m, e = pole(r, (x+r.normal(0, .008), -.020+r.normal(0, .006), -half), (x+r.normal(0, .008), -.020+r.normal(0, .006), half), .148, .010, 16); trunks.append(m); cuts.append(e)
    cross = [pole(r, (-1.28, .152, z), (1.28, .152, z), .052, .006, 12) for z in (-1.34, .0, 1.34)]; floor = merge(*[board(r, (.262, .034, 3.06), (-.93+.266*i, .218+r.normal(0, .0015), r.normal(0, .02)), 2, .006, None, .3) for i in range(8)]); lash = Mesh(); lines = []
    for z in (-1.34, .0, 1.34):
        for i, x in enumerate(xs):
            if z != 0 or i in (0, 7): a = np.linspace(0, 4*np.pi, 56); lines.append(line(np.stack([x+np.sign(np.sin(a*.5))*.0+(.055+.115*np.clip(-np.sin(a), 0, 1))*np.cos(a)*1.0, .070+np.sin(a)*(.140), z+np.linspace(-.050, .050, 56)], 1), .0085))
    crate_at = V(0, .235, -.98); w, h, d = .92, .40, .50; sides = merge(*[board(r, (w, .126, .024), (0, .066+.130*k, s*(d/2-.012)), 0, .005, None, .4) for s in (-1, 1) for k in range(3)], *[board(r, (.024, .126, d-.05), (s*(w/2-.012), .066+.130*k, 0), 2, .005, None, .4) for s in (-1, 1) for k in range(3)], *[board(r, (w+.03, .022, .170), (0, h+.012, -.172+.172*k), 0, .005, None, .3) for k in range(3)]); posts = merge(*[board(r, (.045, h, .045), (x*(w/2-.045), h/2, z*(d/2-.045)), 1, .006, None, .5) for x in (-1, 1) for z in (-1, 1)])
    straps = []
    for x in (-.27, .27): o = .012; loop = [(x, -.02, -d/2-o), (x, h*.5, -d/2-o), (x, h+.026, -d/2-o*1.6), (x, h+.031, 0), (x, h+.026, d/2+o*1.6), (x, h*.5, d/2+o), (x, -.02, d/2+o)]; straps.append(line(np.array(loop)+crate_at, .0085))
    rock = lump(q(18), V(.155, .105, .125), 14, .28, 14); stone = Mesh().add(rock[0]+V(.72, .325, 1.12), rock[1], rock[2]*.5, rock[3]); coil = np.linspace(0, 2*np.pi*4, 150); lines += [line(np.stack([.28+np.cos(coil)*(.150+.010*np.sin(coil*.25)), .246+coil/(2*np.pi)*.0145, 1.16+np.sin(coil)*(.150+.010*np.sin(coil*.25))], 1), .0085), merge(turns((.72, .325, 1.12), .128, .012, 1.05, (1, 0, 0), .0085), turns((.72, .325, 1.12), .128, .012, 1.05, (0, 0, 1), .0085)), line([(.43, .262, 1.16), (.52, .242, 1.18), (.60, .258, 1.14)], .0085)]
    P("raft", ("bark", merge(*trunks)), ("end", merge(*cuts, *[e for _, e in cross])), ("peeled", merge(*[m for m, _ in cross])), ("boards", floor), ("wet", moved(merge(sides, posts), at=crate_at)), ("cord", merge(*lines, *straps)), ("stone", stone)); b.save(OUT+"items/shore.glb"); print("items", os.path.getsize(OUT+"items/shore.glb")//1024, "KB")

    # ---- what lies on the beach and grows in the water
    b = Builder(); trunk, cut_ = b.material("driftwood", pale, brown_nor, .92), b.material("driftwood_end", pale_end, rough=.95)
    for name, args in (("driftwood_a", (3, 2.3, .125, .16, 5)), ("driftwood_b", (4, 1.7, .100, -.12, 0)), ("driftwood_c", (8, 2.0, .140, .07, 6))): m, e = drift(*args); b.mesh(name, [prim(b, moved(m, at=(0, -.045, 0)), trunk), prim(b, moved(e, at=(0, -.045, 0)), cut_)])
    outside, rock_ = b.material("mussel_shell", shell_picture(q(1)), rough=.34), b.material("shore_stone", graded(tex("aerial_rocks_02/diffuse.jpg", 512), (.74, .78, .74), .35, .55), tex("aerial_rocks_02/nor_gl.jpg", 512), .8)
    for name, seed in (("mussel_bed_a", 41), ("mussel_bed_b", 42)):
        r = q(seed); rocks = Mesh(); cluster = []; tops = []
        for i in range(4): size = V(r.uniform(.17, .30), r.uniform(.09, .15), r.uniform(.15, .24))*(1.2 if i == 0 else .85); at = V(0, .02, 0) if i == 0 else V(np.cos(i*2.1+seed)*.30, .0, np.sin(i*2.1+seed)*.27); g = lump(r, size, 11, .28, 14); rocks.add(g[0]+at, g[1], g[2]*.6, g[3]); tops += [(p+at, n) for p, n in zip(g[0], g[1]) if n[1] > .25 and p[1]+at[1] > .03]
        for i in range(72): p, n = tops[r.integers(len(tops))]; side = unit(np.cross(n, r.normal(0, 1, 3))); up_ = unit(n+side*.45); third = unit(np.cross(up_, side)); w = np.column_stack([up_, unit(np.cross(third, up_)), third]); cluster.append(mussel(p-n*.012+r.normal(0, .006, 3), w, r.uniform(1.1, 1.7), .0, 6, 5))
        b.mesh(name, [prim(b, rocks, rock_), prim(b, merge(*[o for o, _ in cluster]), outside)]); b.mesh(name+"_bare", [prim(b, rocks, rock_)])
    leaf = b.material("seaweed", double=True)
    for name, seed, count, tall, flat in (("seaweed_a", 51, 24, 1.05, .30), ("seaweed_b", 52, 18, .85, .15)):
        foot = Mesh(); r = q(seed); g = lump(r, V(.15, .08, .12), 9, .28, 12); foot.add(g[0], g[1], g[2]*.6, g[3]); b.mesh(name, [prim(b, blades(seed, count, .19, tall, flat, .15), leaf, True), prim(b, foot, rock_)])
    foot = Mesh(); g = lump(q(51), V(.15, .08, .12), 9, .28, 12); foot.add(g[0], g[1], g[2]*.6, g[3]); b.mesh("seaweed_cut", [prim(b, blades(53, 9, .15, .22, 0., .13), leaf, True), prim(b, foot, rock_)])
    b.save(OUT+"nature/shore.glb"); print("nature", os.path.getsize(OUT+"nature/shore.glb")//1024, "KB")

if __name__ == "__main__": build()
