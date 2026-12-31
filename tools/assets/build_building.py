#!/usr/bin/env python3
"""Builds every wall, floor and roof, and the furniture: assets/building/parts.glb.

A cell is 2.4 m wide and a step 1.2 m high, as in scripts/building/grid.gd. Walls run along X
and stand in the middle of their thickness. Slopes rise from +Z to -Z. Each board has its own
piece of a photographed plank, so nothing repeats from board to board.
"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from build_nature import Mesh, OUT, SRC, end_grain, graded, lump, merge, prim, rot, scan, tex, unit
from build_crafted import V, broth, handle, lathe, liquid, moved, reed_picture, rope, wound, wrap, HOLD
from glb import Builder, Gltf
C, S = 2.4, 1.2
PLANK = 2.1    # metres of board in one width of the plank picture
STONE = 2.4    # metres of wall in one width of the masonry picture: one cell, so that it runs on without a seam

def plank_rows():
    """Finds the dark gaps between the 19 planks of the picture."""
    g = np.asarray(tex("raw_plank_wall/diffuse.jpg", 1024, "L"), float).mean(1); n = 19; pitch = 1024/n
    first = min(range(int(pitch)), key=lambda o: sum(g[int(o+i*pitch) % 1024] for i in range(n))); return [((first+i*pitch+5)/1024, (first+(i+1)*pitch-5)/1024) for i in range(n)]
ROWS = plank_rows()
# Rows without strong stains come first and are used most.
FRESH = [1, 2, 3, 4, 7, 9, 12, 13, 14, 17, 18, 0, 16]

def board(q, size, at=(0, 0, 0), axis=0, bevel=.006, turn=None, old=.2, face=None):
    """A board with worn edges. `axis` is the way the grain runs, `face` the broad side. Each one gets
    a number from 0 to 1, by which worn walls lose their boards (shaders/wear.gdshaderinc)."""
    L = size[axis]; o = [k for k in range(3) if k != axis]
    if face is None: face = o[0] if size[o[0]] < size[o[1]] else o[1]
    w = [k for k in o if k != face][0]; W, T = size[w], size[face]; b = min(bevel, T*.3, W*.3)
    ring = [(-W/2+b, T/2), (W/2-b, T/2), (W/2, T/2-b), (W/2, -T/2+b), (W/2-b, -T/2), (-W/2+b, -T/2), (-W/2, -T/2+b), (-W/2, T/2-b)]
    row = ROWS[q.integers(19) if q.random() < old else FRESH[q.integers(len(FRESH))]]; u0 = q.random(); n = max(int(L/.6), 1); xs = np.linspace(-.5, .5, n+1)*L; sag = q.normal(0, .0016, (n+1, 2)); sag[[0, -1]] = 0; m = Mesh(); P, N, U, t = [], [], [], []
    flip = q.random() < .5
    for i in range(8):
        a, c = np.array(ring[i]), np.array(ring[(i+1) % 8]); d = c-a; nn = np.array([d[1], -d[0]]); nn = nn/np.linalg.norm(nn); nn = nn if nn@(a+c) > 0 else -nn; k = len(P)
        for j, x in enumerate(xs):
            for p in (a, c): v = np.zeros(3); v[axis] = x; v[w] = p[0]+sag[j, 0]; v[face] = p[1]+sag[j, 1]; nv = np.zeros(3); nv[w], nv[face] = nn; P.append(v); N.append(nv); f = np.clip((p[0]/W+.5)*.96+.02, 0, 1); f = 1-f if flip else f; U.append((u0+x/PLANK, row[0]+(row[1]-row[0])*f))
        for j in range(n): e = k+j*2; t += [(e, e+1, e+2), (e+1, e+3, e+2)]
    P, N, U, t = np.array(P), np.array(N), np.array(U), np.array(t)
    for s in (-1, 1):
        k = len(P); cap = np.zeros((8, 3)); cap[:, axis] = s*L/2; cap[:, w] = [r[0] for r in ring]; cap[:, face] = [r[1] for r in ring]; cn = np.zeros((8, 3)); cn[:, axis] = s; P = np.vstack([P, cap]); N = np.vstack([N, cn]); U = np.vstack([U, np.column_stack([u0+cap[:, w]*.12, row[0]+(row[1]-row[0])*(cap[:, face]/T*.3+.5)])]); t = np.vstack([t, [(k, k+i, k+i+1) for i in range(1, 7)]])
    if turn is not None: P, N = P@turn.T, N@turn.T
    return m.add(P+np.array(at, float), N, U, wound(P, N, t), np.tile([u0*7.13 % 1, 0, 1, 1.], (len(P), 1)))

def block(size, at=(0, 0, 0), scale=STONE, shift=(0, 0), skip=()):
    """A box dressed in masonry. The picture runs on from wall to wall."""
    h = np.array(size, float)/2; c = np.array(at, float); m = Mesh()
    for axis in range(3):
        for s in (-1, 1):
            if (axis, s) in skip: continue
            a, b = [k for k in range(3) if k != axis]; P = []
            for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1)): v = np.zeros(3); v[axis] = s*h[axis]; v[a] = i*h[a]; v[b] = j*h[b]; P.append(v+c)
            P = np.array(P); N = np.zeros((4, 3)); N[:, axis] = s
            U = np.column_stack([P[:, 0]+(P[:, 2] if axis == 0 else 0)*1., -P[:, 1]]) if axis != 1 else P[:, [0, 2]]
            m.add(P, N, U/scale+np.array(shift), wound(P, N, np.array([(0, 1, 2), (0, 2, 3)])))
    return m

def prism(outline, x0, x1, uv, both=True):
    """An outline in (z, y) pulled along X. `uv` turns a point and its side into a texture spot."""
    m = Mesh(); o = np.array(outline, float); mid = o.mean(0)
    for i in range(len(o)):
        a, b = o[i], o[(i+1) % len(o)]; d = b-a; n = np.array([d[1], -d[0]]); n = n/np.linalg.norm(n); n = n if n@((a+b)/2-mid) > 0 else -n
        P = np.array([[x0, a[1], a[0]], [x1, a[1], a[0]], [x1, b[1], b[0]], [x0, b[1], b[0]]]); N = np.tile([0, n[1], n[0]], (4, 1)); m.add(P, N, uv(P, i), wound(P, N, np.array([(0, 1, 2), (0, 2, 3)])))
    if both:
        for x, s in ((x0, -1.), (x1, 1.)): P = np.column_stack([np.full(len(o), x), o[:, 1], o[:, 0]]); N = np.tile([s, 0, 0], (len(P), 1)); m.add(P, N, uv(P, -1), wound(P, N, np.array([(0, i, i+1) for i in range(1, len(o)-1)])))
    return m

def pole(q, a, b, r, bend=.012, sides=9):
    a, b = V(*a), V(*b); t = np.linspace(0, 1, 6); ax = unit(np.cross(b-a, [.3, 1, .2])); path = a+np.outer(t, b-a)+np.outer(np.sin(t*np.pi)*q.normal(0, bend), ax); rad = r*np.linspace(1.06, .92, 6)*(1+q.normal(0, .02, 6)); m = Mesh().tube(path, rad, sides, (1, .8)); e = Mesh().disc(path[0], unit(path[0]-path[1]), rad[0], sides).disc(path[-1], unit(path[-1]-path[-2]), rad[-1], sides); return m, e

def cladding(q, high, holes=(), top=None, end=None):
    """Boards overlapping like shingles on the outside. `holes` are (x0, x1, y0, y1), `top` cuts them off at a slope."""
    m = Mesh(); n = round(high/.2); p = high/n
    for i in range(n):
        y0 = i*p; spans = [(-C/2 if top is None else top(y0+p*.62), C/2 if end is None else end(y0+p*.62))]
        for h in holes:
            if y0+p*.5 > h[2] and y0+p*.5 < h[3]: spans = [s for a, b in spans for s in ((a, min(b, h[0])), (max(a, h[1]), b))]
        for a, b in spans:
            if b-a < .05: continue
            cut = [a, b]
            if b-a > 1.9 and q.random() < .55: cut = [a, a+(b-a)*q.choice([.5, .25, .75]), b]
            for x0, x1 in zip(cut[:-1], cut[1:]): m = merge(m, board(q, (x1-x0-.003, p+.022, .026), ((x0+x1)/2, y0+p/2+.006, .030+q.normal(0, .0015)), 0, .004, rot([1, 0, 0], -.05), .22)) if m.k else board(q, (x1-x0-.003, p+.022, .026), ((x0+x1)/2, y0+p/2+.006, .030), 0, .004, rot([1, 0, 0], -.05), .22)
    return m

def sawn(m, at, out):
    """Cuts off everything on the far side of a plane, for boards under a slope."""
    p, n, u, t, c = m.out(); out = unit(V(*out)); far = (p-V(*at))@out; made = Mesh()
    whole = (far[t] <= 1e-6).all(1); made.add(p, n, u, t[whole], c)
    for tri in t[~whole & (far[t] < -1e-6).any(1)]:
        ring = []
        for a, b in zip(tri, np.roll(tri, -1)):
            if far[a] <= 0: ring.append([x[a] for x in (p, n, u, c)])
            if (far[a] < 0) != (far[b] < 0) and far[a] != far[b]: s = far[a]/(far[a]-far[b]); ring.append([x[a]+(x[b]-x[a])*s for x in (p, n, u, c)])
        if len(ring) > 2: P, N, U, K = [np.array(x) for x in zip(*ring)]; made.add(P, N, U, np.array([(0, i, i+1) for i in range(1, len(ring)-1)]), K)
    return made

def beam(q, size, at, axis): return board(q, size, at, axis, .010, None, .5)

def thatch(q, x0, x1, eave=.36, thick=.19):
    """The slab of straw: under it the slope from (z 1.2, y 0) to (z -1.2, y 1.2)."""
    k = S/C; low, high = C/2+eave, -C/2; line = lambda z: (C/2-z)*k; nose = low+.02; o = [(high, line(high)), (low, line(low)), (nose, line(low)+.05), (low-.05, line(low-.05)+thick), (high, line(high)+thick)]
    L = np.hypot(1, k); uv = lambda P, i: np.column_stack([P[:, 0]/1.15+.3, P[:, 2]*L/1.15+(P[:, 1]*.6 if i in (1, 2) else 0)]) if i != -1 else np.column_stack([P[:, 1]/1.15, P[:, 2]/1.15]); return prism(o, x0, x1, uv)

def fringe(q, x0, x1, eave=.36, thick=.19, per=62):
    """Loose straw at the eave and lying on the slope, so that the edge is not a straight line."""
    k = S/C; m = Mesh(); d = unit(V(0, -k, 1)); up = unit(V(0, 1, k))
    for i in range(int((x1-x0)*per)):
        x = q.uniform(x0+.01, x1-.01); f = q.random(); z = C/2+eave-.06; base = V(x, (C/2-z)*k+.02+f*(thick-.03), z-.05*f); e = q.uniform(.07, .17); m.tube([base, base+d*e*.6+V(q.normal(0, .006), 0, 0), base+d*e+V(q.normal(0, .014), -e*.12, 0)], [.0065, .0055, .0022], 4, (.3, .2))
    for i in range(int((x1-x0)*per*.8)):
        x = q.uniform(x0+.02, x1-.02); z = q.uniform(-C/2+.1, C/2+eave-.2); base = V(x, (C/2-z)*k+thick*.985, z); e = q.uniform(.16, .34); m.tube([base-up*.004, base+d*e*.5+up*.006, base+d*e+V(q.normal(0, .02), 0, 0)+up*.001], [.004, .0055, .002], 4, (.3, .2))
    return m

# ---- roofs of every shape
# Seen from above, side 0 of a cell looks to -Z and each further one turns left, as in grid.gd. A
# roof rises from the sides that end there (bits 0 to 3) and from corners where only the corner
# does (bits 4 to 7, corner i lies between side i and i+1). scripts/building/roof_form.gd says the
# same for the game.
SIDES = [(0, -1), (-1, 0), (0, 1), (1, 0)]
SLOPE = 4

def turned(mask, t): return sum(1 << ((i+t) % 4) for i in range(4) if mask >> i & 1)+sum(16 << ((i+t) % 4) for i in range(4) if mask >> 4+i & 1)

def roof_masks():
    """Every shape once. The plain slope keeps its old place, the others take their smallest number."""
    found = set()
    for mask in range(1, 256):
        if all(not (mask >> 4+i & 1) or not (mask >> i & 1 or mask >> (i+1) % 4 & 1) for i in range(4)): found.add(min(turned(mask, t) for t in range(4)))
    return sorted(found-{1})

def lift(mask, u, v):
    """Height in steps over a cell that goes from -1 to 1."""
    d = [(1-u*x-v*z)/2 for x, z in SIDES]; return min([d[i] for i in range(4) if mask >> i & 1]+[max(d[i], d[(i+1) % 4]) for i in range(4) if mask >> 4+i & 1])

def facets(mask, eave, wide=None):
    """The slopes of a roof: for each side the convex pieces of ground under it, seen with that side at +Z."""
    e = eave/(C/2); lo = [-1-e*(mask >> 1 & 1), -1-e*(mask & 1)]; hi = [1+e*(mask >> 3 & 1), 1+e*(mask >> 2 & 1)]
    if wide: lo[0], hi[0] = -wide, wide
    polys = [[(lo[0], lo[1]), (hi[0], lo[1]), (hi[0], hi[1]), (lo[0], hi[1])]]
    for a, b in ((1, 0), (0, 1), (1, -1), (1, 1)):
        cut = []
        for poly in polys:
            for sign in (1, -1):
                out = []
                for p0, p1 in zip(poly, poly[1:]+poly[:1]):
                    f0, f1 = sign*(a*p0[0]+b*p0[1]), sign*(a*p1[0]+b*p1[1])
                    if f0 >= -1e-9: out.append(p0)
                    if (f0 > 1e-9 and f1 < -1e-9) or (f0 < -1e-9 and f1 > 1e-9): t = f0/(f0-f1); out.append((p0[0]+(p1[0]-p0[0])*t, p0[1]+(p1[1]-p0[1])*t))
                clean = [p for k, p in enumerate(out) if np.hypot(p[0]-out[k-1][0], p[1]-out[k-1][1]) > 1e-6]
                if len(clean) > 2 and abs(sum(p[0]*n[1]-n[0]*p[1] for p, n in zip(clean, clean[1:]+clean[:1]))) > 1e-6: cut.append(clean)
        polys = cut
    found = {}
    for poly in polys:
        c = np.mean(poly, 0); h = lift(mask, *c); i = min((k for k in range(4) if abs((1-c[0]*SIDES[k][0]-c[1]*SIDES[k][1])/2-h) < 1e-6), key=lambda k: 0 if mask >> k & 1 else 1); a = -(i-2)*np.pi/2; found.setdefault(i, []).append(np.array([(np.cos(a)*x+np.sin(a)*z, -np.sin(a)*x+np.cos(a)*z) for x, z in poly])*C/2)
    return found

def across(polys, fixed, axis):
    """Where a line meets the pieces: from and to along the other axis."""
    spans = []
    for poly in polys:
        hits = []
        for a, b in zip(poly, np.roll(poly, -1, 0)):
            if (a[axis]-fixed)*(b[axis]-fixed) < 0: t = (fixed-a[axis])/(b[axis]-a[axis]); hits.append(a[1-axis]+(b[1-axis]-a[1-axis])*t)
        if len(hits) > 1: spans.append([min(hits), max(hits)])
    out = []
    for a, b in sorted(spans):
        if out and a < out[-1][1]+.01: out[-1][1] = max(out[-1][1], b)
        else: out.append([a, b])
    return out

def roof(q, mask, eave=.36, thick=.19, wide=None):
    """Straw, loose straw, rafters, laths and cords of one shape of roof."""
    k = S/C; L = np.hypot(1, k); pitch = rot([1, 0, 0], np.arctan2(S, C)); slab, loose, timber, laths, cords = Mesh(), Mesh(), Mesh(), Mesh(), Mesh(); d = unit(V(0, -k, 1)); up = unit(V(0, 1, k)); line = lambda z: (C/2-z)*k
    def add(m, part, i): p, n, u, t, c = part.out(); R = rot([0, 1, 0], (i-2)*np.pi/2); m.add(p@R.T, n@R.T, u, t)
    # The parts of the outer edge that need a face of their own.
    e = eave/(C/2)
    # An eave is not cut off upright: it reaches out a little and leans back, as in thatch().
    tops, noses = facets(mask, eave-.05, wide), facets(mask, eave+.02, wide)
    for i, polys in facets(mask, eave, wide).items():
        m, ls, tm, lt = Mesh(), Mesh(), Mesh(), Mesh(); shut = mask >> i & 1
        for poly, crest, nose in zip(polys, tops[i], noses[i]):
            fan = np.array([(0, j, j+1) for j in range(1, len(poly)-1)])
            for ring, lift_, n in ((crest, thick, up), (poly, 0., -up)): x, z = ring[:, 0], ring[:, 1]; P = np.column_stack([x, line(z)+lift_, z]); N = np.tile(n, (len(P), 1)); m.add(P, N, np.column_stack([x/1.15+.3, z*L/1.15]), wound(P, N, fan))
            for j, (a, b) in enumerate(zip(poly, np.roll(poly, -1, 0))):
                mid = (a+b)/2; out = np.array([b[1]-a[1], a[0]-b[0]]); out = out/np.linalg.norm(out); out = out if out@(mid-poly.mean(0)) > 0 else -out
                g = rot([0, 1, 0], (i-2)*np.pi/2)@V(mid[0]+out[0]*.02, 0, mid[1]+out[1]*.02); g = g[[0, 2]]/(C/2); lim = [(-1-e*(mask >> 1 & 1)) if not wide else -wide, -1-e*(mask & 1), (1+e*(mask >> 3 & 1)) if not wide else wide, 1+e*(mask >> 2 & 1)]
                if lim[0] < g[0] < lim[2] and lim[1] < g[1] < lim[3]: continue
                k_ = (j+1) % len(poly); low = [V(o[0], line(o[1]), o[1]) for o in (a, b)]; middle = [V(nose[o][0], line(poly[o][1])+.05, nose[o][1]) for o in (j, k_)]; high = [V(crest[o][0], line(crest[o][1])+thick, crest[o][1]) for o in (j, k_)]
                for under, over in ((low, middle), (middle, high)): P = np.array([under[0], under[1], over[1], over[0]]); n = unit(np.cross(P[1]-P[0], P[2]-P[0])); N = np.tile(n if n@V(out[0], 0, out[1]) > 0 else -n, (4, 1)); m.add(P, N, np.column_stack([P[:, 0]/1.15+.3, P[:, 2]*L/1.15+P[:, 1]*.6]) if abs(out[1]) > .5 else P[:, 1:]/1.15, wound(P, N, np.array([(0, 1, 2), (0, 2, 3)])))
        def straw(base, way, e_, r_): ls.tube([base, base+way*e_*.6, base+way*e_+V(q.normal(0, .014), -e_*.10, 0)], r_, 4, (.3, .2))
        spread = max(p[:, 0].max() for p in polys)-min(p[:, 0].min() for p in polys); x0 = min(p[:, 0].min() for p in polys)
        for _ in range(int(spread*44)):
            x = x0+q.random()*spread; z = C/2+eave-.06; f = q.random()
            if shut and any(inside(p, np.array([x, z])) for p in polys): straw(V(x, line(z)+.02+f*(thick-.03), z-.05*f), d, q.uniform(.07, .17), [.0065, .0055, .0022])
        for _ in range(int(spread*26)):
            x = x0+q.random()*spread; z = q.uniform(-C/2+.05, C/2+eave-.2)
            if any(inside(p, np.array([x, z])) for p in polys): base = V(x, line(z)+thick*.985, z); e_ = q.uniform(.16, .34); ls.tube([base-up*.004, base+d*e_*.5+up*.006, base+d*e_+V(q.normal(0, .02), 0, 0)+up*.001], [.004, .0055, .002], 4, (.3, .2))
        if not wide:
            for x in (-.8, 0.001, .8):
                for a, b in across(polys, x, 0):
                    b = min(b, C/2-.02)
                    if b-a > .15: tm = merge(tm, board(q, (.07, .10, (b-a)*L-.02), (x, line((a+b)/2)-.056, (a+b)/2), 2, .008, pitch, .5)) if tm.k else board(q, (.07, .10, (b-a)*L-.02), (x, line((a+b)/2)-.056, (a+b)/2), 2, .008, pitch, .5)
            for z in (-.95, -.5, -.05, .4, .85, 1.3):
                for a, b in across(polys, z, 1):
                    if b-a > .12: one_ = pole(q, (a, line(z)+.012, z), (b, line(z)+.012, z), .018, .006, 7)[0]; lt = merge(lt, one_) if lt.k else one_
        add(slab, m, i); add(loose, ls, i)
        if tm.k: add(timber, tm, i)
        if lt.k: add(laths, lt, i)
    # A roll of straw along every ridge and hip, tied down with cord.
    if wide: w = wide*C/2; y = S/2+thick-.035; slab.tube([V(-w-.01, y, 0), V(w+.01, y, 0)], [.115, .115], 10, (.6, 1.)); [slab.disc(V(s_*(w+.01), y, 0), V(s_, 0, 0), .115, 10) for s_ in (-1, 1)]; [cords.tube([V(s_*t*.05, y+np.cos(g)*.120, np.sin(g)*.120) for g, s_ in zip(np.linspace(-1.7, 1.7, 9), np.linspace(-1, 1, 9))], [.007]*9, 4, (.3, .3)) for t in (-1, 1)]
    if not wide:
        for a in range(8):
            w = np.array([np.sin(a*np.pi/4), -np.cos(a*np.pi/4)]); far = np.array([round(w[0]/.7), round(w[1]/.7)]).clip(-1, 1).astype(float); mid = far*.5; n = np.array([-far[1], far[0]])*.02
            if lift(mask, *mid) < (lift(mask, *(mid+n))+lift(mask, *(mid-n)))/2+1e-4: continue
            end = far*(1+(e if far.all() and all(lift(mask, *(far*s_)) <= 1e-6 for s_ in (1,)) else 0)); sink = .055 if far.all() else .035; A = V(0, lift(mask, 0, 0)*S+thick-sink, 0); B = V(end[0]*C/2, lift(mask, *end)*S+thick-sink, end[1]*C/2); slab.tube([A, B], [.115, .115], 10, (.6, 1.)); loose.tube([B-(B-A)*.02, B+unit(B-A)*.05], [.112, .08], 8, (.3, .2)); along = unit(B-A); side = unit(np.cross(along, V(0, 1, 0))); top = np.cross(side, along)
            for f in np.arange(.18, np.linalg.norm(B-A)-.05, .42):
                for t in (-1, 1): cords.tube([A+along*(f+s_*.05*t)+side*np.cos(g)*.120+top*np.sin(g)*.120 for g, s_ in zip(np.linspace(-.1, np.pi+.1, 7), np.linspace(-1, 1, 7))], [.007]*7, 4, (.3, .3))
    return slab, loose, timber, laths, cords

def half_roll(x0, x1, ties, r=.115, sink=.035, thick=.19):
    """The same roll where the ridge runs between two cells: each side brings its half."""
    m, cords = Mesh(), Mesh(); k = np.linspace(-.35, np.pi/2, 9); mid = V(0, S+thick-sink, -C/2); ring = np.column_stack([np.zeros(9), np.sin(k), np.cos(k)]); n = len(k)
    P = np.concatenate([mid+ring*r+V(x, 0, 0) for x in (x0, x1)]); N = np.tile(ring, (2, 1)); uv = np.concatenate([np.column_stack([k/(2*np.pi)*.6, np.full(n, -x)]) for x in (x0, x1)]); m.add(P, N, uv, wound(P, N, np.array([t for i in range(n-1) for t in ((i, i+1, n+i), (i+1, n+i+1, n+i))])))
    for x, s_ in ((x0, -1.), (x1, 1.)): P = np.vstack([mid+V(x, 0, 0), mid+V(x, -r*.35, 0), mid+ring*r+V(x, 0, 0)]); N = np.tile([s_, 0, 0], (len(P), 1)); m.add(P, N, P[:, 1:]/1.15, wound(P, N, np.array([(0, i, i+1) for i in range(1, len(P)-1)])))
    P = mid+V(*[(x0, r, 0), (x1, r, 0), (x1, -r, 0), (x0, -r, 0)]); N = np.tile([0, 0, -1.], (4, 1)); m.add(P, N, P[:, :2]/1.15, wound(P, N, np.array([(0, 1, 2), (0, 2, 3)])))
    for x in ties:
        for t in (-1, 1): cords.tube([mid+V(x+s_*t*.05, np.sin(g)*(r+.005), np.cos(g)*(r+.005)) for g, s_ in zip(np.linspace(-.3, np.pi/2, 6), np.linspace(-1, 0, 6))], [.007]*6, 4, (.3, .3))
    return m, cords

def inside(poly, p):
    s = [(b[0]-a[0])*(p[1]-a[1])-(b[1]-a[1])*(p[0]-a[0]) for a, b in zip(poly, np.roll(poly, -1, 0))]; return min(s) >= -1e-9 or max(s) <= 1e-9

def flags(q, n=4, y=0., thick=.10):
    """Flat stones laid close together."""
    m = Mesh(); xs = np.linspace(-C/2, C/2, n+1); rows = [np.sort(np.concatenate([[-C/2, C/2], np.linspace(-C/2, C/2, k+1)[1:-1]+q.normal(0, .05, k-1)])) for k in (3, 4, 3, 4)]
    for z0, z1, r in zip(xs[:-1], xs[1:], rows):
        for x0, x1 in zip(r[:-1], r[1:]):
            g = .009; w, d = x1-x0-2*g, z1-z0-2*g; e = .014; h = q.normal(0, .0022); c = V((x0+x1)/2, y, (z0+z1)/2); P = []; ring = lambda i, yy: [V(sx*(w/2-i), yy, sz*(d/2-i)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; levels = [ring(0, -thick), ring(0, -e+h), ring(e, h)]; us = q.random(2)
            for a, b in zip(levels[:-1], levels[1:]):
                for i in range(4): p = np.array([a[i], a[(i+1) % 4], b[(i+1) % 4], b[i]]); nn = unit(np.cross(p[1]-p[0], p[2]-p[0])); nn = nn if nn@(p.mean(0)*[1, 0, 1]+[0, .001, 0]) > 0 else -nn; m.add(p+c, np.tile(nn, (4, 1)), p[:, [0, 2]]*.55+us+p[:, 1:2]*.5, wound(p, np.tile(nn, (4, 1)), np.array([(0, 1, 2), (0, 2, 3)])))
            p = np.array(levels[-1]); nn = np.tile([0, 1., 0], (4, 1)); m.add(p+c, nn, p[:, [0, 2]]*.55+us, wound(p, nn, np.array([(0, 1, 2), (0, 2, 3)])))
    return m

def build():
    q = np.random.default_rng; b = Builder(); wood_nor = tex("raw_plank_wall/nor_gl.jpg", 1024); plank = tex("raw_plank_wall/diffuse.jpg", 1024); stone_nor = tex("rustic_stone_wall_02/nor_gl.jpg", 1024)
    # New photographs of straw are grey with age. Ours was cut last week.
    straw = np.asarray(graded(tex("thatch_roof_angled/diffuse.jpg", 1024), (1, 1, 1), 0., 1.), float)[..., 0]/255; straw = np.clip((straw-.10)*2.15, 0, 1)[..., None]; straw = Image.fromarray((np.clip(V(.10, .070, .035)+straw*V(.78, .60, .34), 0, 1)*255).astype(np.uint8))
    M = {"plank": b.material("boards", graded(plank, (.80, .74, .66), .62, .80), wood_nor, .86), "beam": b.material("beams", graded(plank, (.66, .58, .50), .60, .62), wood_nor, .9),
         "bark": b.material("bark", graded(tex("pine_bark/diffuse.jpg", 512), (.92, .86, .82), .55, .85), tex("pine_bark/nor_gl.jpg", 512), .95), "end": b.material("cut_end", end_grain(q(3)), rough=.9),
         "pole": b.material("peeled_poles", graded(tex("bark_brown_02/diffuse.jpg", 512), (1.2, 1.0, .80), .45, 1.0), tex("bark_brown_02/nor_gl.jpg", 512), .85),
         "stone": b.material("masonry", graded(tex("rustic_stone_wall_02/diffuse.jpg", 1024), (.94, .97, 1.02), .55, .86), stone_nor, .92), "flag": b.material("flagstone", graded(tex("aerial_rocks_02/diffuse.jpg", 1024), (.92, .95, 1.), .3, .92), tex("aerial_rocks_02/nor_gl.jpg", 1024), .85),
         "thatch": b.material("thatch", straw, tex("thatch_roof_angled/nor_gl.jpg", 1024), .95), "straw": b.material("straw", reed_picture(q(31)), rough=.9), "cord": b.material("cord", rough=.95, factor=(.30, .225, .115, 1))}
    WALLS = ("wall", "window_wall", "doorway", "half_wall", "gable", "gable_peak")
    P = lambda name, *parts: b.mesh(name, [prim(b, m, M[k], numbers=k == "plank" and name in WALLS) for k, m in parts])
    def deck(r, joists=True): return merge(*[board(r, (.2-.004, .042, C-.004), (-C/2+.1+i*.2, -.021+r.normal(0, .0012), 0), 2, .004) for i in range(12)])
    # ---- base
    r = q(1); rim = merge(*[beam(r, (C-.004, .16, .14), (0, -.123, s*(C/2-.072)), 0) for s in (-1, 1)], *[beam(r, (.14, .16, C-.29), (s*(C/2-.072), -.123, 0), 2) for s in (-1, 1)]); skirt = block((C-.008, 1.75, C-.008), (0, -.20-.875, 0), skip=((1, 1), (1, -1)))
    P("foundation", ("plank", deck(r)), ("beam", rim), ("stone", skirt))
    P("stone_foundation", ("flag", flags(q(2))), # Reaches out under thick walls. Between two of them it lies hidden in the flagstones.
      ("stone", block((C+.30, 1.88, C+.30), (0, -.955, 0), skip=((1, -1),))))
    r = q(3); P("floor", ("plank", deck(r)), ("beam", merge(*[beam(r, (C-.01, .12, .07), (0, -.103, z), 0) for z in (-.9, -.3, .3, .9)])))
    # ---- timber walls
    def frame(r, high, posts=(-.6, .6)): return [beam(r, (C-.02, .09, .10), (0, .045, -.035), 0), beam(r, (C-.02, .09, .10), (0, high-.045, -.035), 0)]+[beam(r, (.08, high-.18, .08), (x, high/2, -.035), 1) for x in posts]
    r = q(4); P("wall", ("plank", cladding(r, 2*S)), ("beam", merge(*frame(r, 2*S))))
    r = q(5); w = (-.42, .42, 1.0, 1.8); P("window_wall", ("plank", cladding(r, 2*S, [w])), ("beam", merge(*frame(r, 2*S), *[beam(r, (.07, .94, .15), (x, 1.4, .0), 1) for x in (-.45, .45)], *[beam(r, (1.06, .07, .17), (0, y, .005), 0) for y in (.965, 1.835)], beam(r, (.035, .8, .035), (0, 1.4, .0), 1), beam(r, (.84, .035, .035), (0, 1.4, .001), 0))))
    r = q(6); d = (-.50, .50, -1, 2.06); P("doorway", ("plank", cladding(r, 2*S, [d])), ("beam", merge(*[beam(r, (.68, .09, .10), (s*.85, .045, -.035), 0) for s in (-1, 1)], beam(r, (C-.02, .09, .10), (0, 2*S-.045, -.035), 0), *[beam(r, (.09, 2.10, .16), (s*.545, 1.05, .0), 1) for s in (-1, 1)], beam(r, (1.24, .10, .17), (0, 2.11, .002), 0))))
    r = q(7); P("half_wall", ("plank", cladding(r, S)), ("beam", merge(*frame(r, S), beam(r, (C-.02, .045, .17), (0, S-.012, .0), 0))))
    # The gable rises from -X to +X and is closed by a rafter along the slope.
    r = q(8); lean = rot([0, 0, 1], np.arctan2(S, C)); L = np.hypot(S, C); raf = board(r, (L-.04, .09, .09), (0, S/2-.055, -.03), 0, .01, lean, .5); P("gable", ("plank", sawn(cladding(r, S, top=lambda y: -C/2+max(y/S-.62/6, 0)*C), (0, S/2-.012, 0), (-S, C, 0))), ("beam", merge(raf, beam(r, (C-.12, .09, .09), (.03, .045, -.035), 0), beam(r, (.08, S*.70, .08), (.55, S*.42, -.035), 1))))
    # The door turns around X 0, at its left side.
    r = q(9); leaf = merge(*[board(r, (.196, 1.99, .036), (.105+i*.198, 1.015, 0), 1, .005) for i in range(5)]); bars = merge(*[board(r, (.92, .11, .03), (.50, y, -.032), 0, .005, None, .5) for y in (.32, 1.68)], board(r, (1.50, .10, .028), (.50, 1.0, -.031), 0, .005, rot([0, 0, 1], .98), .5)); grip = merge(*[rope([(.88, y+.09, z), (.88, y+.06, z*2.3), (.88, y-.06, z*2.3), (.88, y-.09, z)], .008) for y, z in ((1.02, .035), (1.02, -.045))]); P("door", ("plank", leaf), ("beam", bars), ("cord", grip))
    r = q(10); P("timber_post", ("beam", board(r, (.15, S, .15), (0, S/2, 0), 1, .014, None, .5)))
    # ---- masonry
    T = .30; P("stone_post", ("stone", block((.36, S, .36), (0, S/2, 0), shift=(.37, .2)))); P("stone_wall", ("stone", block((C, 2*S, T), (0, S, 0)))); P("stone_half_wall", ("stone", block((C, S-.06, T), (0, S/2-.03, 0))), ("flag", block((C, .06, T+.06), (0, S-.03, 0), 1.4)))
    def pierced(x0, x1, y0, y1): return merge(*[block(*a) for a in [((x0+C/2, 2*S, T), ((x0-C/2)/2, S, 0)), ((C/2-x1, 2*S, T), ((x1+C/2)/2, S, 0)), ((x1-x0, 2*S-y1, T), ((x0+x1)/2, (2*S+y1)/2, 0))]+([((x1-x0, y0, T), ((x0+x1)/2, y0/2, 0))] if y0 > 0 else [])])
    r = q(12); P("stone_window_wall", ("stone", pierced(-.45, .45, .95, 1.85)), ("beam", merge(beam(r, (1.3, .13, T+.03), (0, 1.85+.05, 0), 0), beam(r, (.98, .05, T+.10), (0, .95, 0), 0), *[beam(r, (.05, .84, .08), (x, 1.4, 0), 1) for x in (-.42, 0, .42)], beam(r, (.84, .04, .05), (0, 1.4, .001), 0))))
    r = q(13); P("stone_doorway", ("stone", pierced(-.60, .60, 0, 2.12)), ("beam", merge(beam(r, (1.56, .15, T+.03), (0, 2.16, 0), 0), *[beam(r, (.10, 2.09, .18), (s*.55, 1.045, 0), 1) for s in (-1, 1)])))
    tri = Mesh(); h = T/2
    for s in (-1, 1): p = V(*[(-C/2, 0, s*h), (C/2, 0, s*h), (C/2, S, s*h)]); n = np.tile([0, 0, float(s)], (3, 1)); tri.add(p, n, np.column_stack([p[:, 0], -p[:, 1]])/STONE, wound(p, n, np.array([(0, 1, 2)])))
    p = V(*[(-C/2, 0, -h), (-C/2, 0, h), (C/2, S, h), (C/2, S, -h)]); n = np.tile(unit(V(-S, C, 0)), (4, 1)); tri.add(p, n, p[:, [0, 2]]/STONE, wound(p, n, np.array([(0, 1, 2), (0, 2, 3)]))); p = V(*[(C/2, 0, -h), (C/2, 0, h), (C/2, S, h), (C/2, S, -h)]); n = np.tile([1., 0, 0], (4, 1)); tri.add(p, n, np.column_stack([p[:, 2], -p[:, 1]])/STONE, wound(p, n, np.array([(0, 1, 2), (0, 2, 3)]))); P("stone_gable", ("stone", tri))
    # ---- roof
    r = q(14); pitch = rot([1, 0, 0], np.arctan2(S, C)); under = lambda z, dy: (C/2-z)*S/C-dy; rafters = merge(*[board(r, (.07, .10, L-.02), (x, S/2-.056, 0), 2, .008, pitch, .5) for x in (-.8, 0, .8)]); lath = [pole(r, (-C/2, under(z, -.012), z), (C/2, under(z, -.012), z), .018, .006, 7) for z in (-.95, -.5, -.05, .4, .85, 1.3)]
    P("roof", ("thatch", thatch(r, -C/2, C/2)), ("straw", fringe(r, -C/2, C/2)), ("beam", rafters), ("pole", merge(*[l[0] for l in lath])))
    r = q(15); P("roof_side", ("thatch", thatch(r, -.11, .11)), ("straw", fringe(r, -.11, .11)))
    P("roof_ridge", *zip(("thatch", "cord"), half_roll(-C/2, C/2, (-.9, -.3, .3, .9)))); P("roof_ridge_end", *zip(("thatch", "cord"), half_roll(-.12, .12, (0.,))))
    r = q(47); slab, loose, _, _, cords = roof(r, 5, wide=.11/1.2); P("roof_side_ridge", ("thatch", slab), ("straw", loose), ("cord", cords))
    for mask in roof_masks():
        if mask != SLOPE: P("roof_%d" % mask, *[x for x in zip(("thatch", "straw", "beam", "pole", "cord"), roof(q(100+mask), mask)) if x[1].k])
    # The gable under a ridge in the middle of a cell rises from both sides.
    r = q(48); low = S/2; half = np.arctan2(low, C/2); L2 = np.hypot(low, C/2); P("gable_peak", ("plank", sawn(sawn(cladding(r, low, top=lambda y: -C/2+max(y/low-.62/3, 0)*C/2, end=lambda y: C/2-max(y/low-.62/3, 0)*C/2), (0, low-.012, 0), (-low, C/2, 0)), (0, low-.012, 0), (low, C/2, 0))), ("beam", merge(*[board(r, (L2-.03, .09, .09), (s_*C/4, low/2-.055, -.03), 0, .01, rot([0, 0, 1], -s_*half), .5) for s_ in (-1, 1)], beam(r, (C-.12, .09, .09), (0, .045, -.035), 0), beam(r, (.08, low*.8, .08), (0, low*.42, -.035), 1))))
    tri = Mesh(); h = T/2
    for s_ in (-1, 1): p = V(*[(-C/2, 0, s_*h), (C/2, 0, s_*h), (0, low, s_*h)]); n = np.tile([0, 0, float(s_)], (3, 1)); tri.add(p, n, np.column_stack([p[:, 0], -p[:, 1]])/STONE, wound(p, n, np.array([(0, 1, 2)]))); p = V(*[(s_*C/2, 0, -h), (s_*C/2, 0, h), (0, low, h), (0, low, -h)]); n = np.tile(unit(V(s_*low, C/2, 0)), (4, 1)); tri.add(p, n, p[:, [0, 2]]/STONE, wound(p, n, np.array([(0, 1, 2), (0, 2, 3)])))
    P("stone_gable_peak", ("stone", tri))
    # ---- stairs and fence
    r = q(17); steps = merge(*[board(r, (2.28, .05, .38), (0, (i+1)*.2-.025, C/2-.2-i*.4), 0, .008) for i in range(6)]); cheek = merge(*[board(r, (.07, .30, L), (x, S/2-.14, 0), 2, .01, pitch, .5) for x in (-1.11, 1.11)], *[beam(r, (.07, S+.55, .10), (x, S/2-.29, -C/2+.06), 1) for x in (-1.11, 1.11)], *[beam(r, (2.16, .16, .035), (0, i*.2+.075, C/2-.37-i*.4), 0) for i in range(6)]); P("stairs", ("plank", steps), ("beam", cheek))
    r = q(18); rails = [pole(r, (-C/2-.05, y+r.normal(0, .015), .045*s), (C/2+.05, y+r.normal(0, .02), .045*s), .042, .02) for y, s in ((.30, 1), (.66, -1), (1.02, 1))]; tie = merge(*[moved(wrap((0, 0, 0), .062, .05, 4, (0, 1, 0), .006), at=(x, y, 0)) for x in (-1.12, 1.12) for y in (.32, .67, 1.01)]); P("fence", ("bark", merge(*[l[0] for l in rails])), ("end", merge(*[l[1] for l in rails])), ("cord", tie))
    r = q(19); post = pole(r, (0, -.5, 0), (0, 1.22, 0), .066, .004, 11); P("fence_post", ("bark", post[0]), ("end", post[1]))
    # ---- furniture
    r = q(20); w, d, h = 1.0, .52, .42; box = merge(*[board(r, (w, h/3-.003, .03), (0, .05+h/6+i*h/3, s*(d/2-.015)), 0, .005) for i in range(3) for s in (-1, 1)], *[board(r, (.03, h/3-.003, d-.06), (s*(w/2-.015), .05+h/6+i*h/3, 0), 2, .005) for i in range(3) for s in (-1, 1)], *[board(r, (w+.03, .03, .105), (0, .05+h+.02+.075*np.cos((i-2)*.42), (i-2)*.113), 0, .005, rot([1, 0, 0], (i-2)*.33)) for i in range(5)]); trim = merge(*[board(r, (.05, h+.05, .05), (x*(w/2-.005), h/2+.03, z*(d/2-.005)), 1, .006, None, .6) for x in (-1, 1) for z in (-1, 1)], *[board(r, (.035, .075, d*.9), (x*(w/2-.02), .05+h+.035, 0), 2, .006, None, .6) for x in (-1, 1)], board(r, (.16, .11, .03), (0, .05+h-.03, d/2+.012), 0, .006, None, .6)); loops = merge(*[rope([(x*(w/2+.01), .33, z) for z in (-.09, -.06)]+[(x*(w/2+.035), .27, 0)]+[(x*(w/2+.01), .33, z) for z in (.06, .09)], .011) for x in (-1, 1)]); P("chest", ("plank", box), ("beam", trim), ("cord", loops))
    g = Gltf(SRC+"wicker_basket_02/wicker_basket_02.gltf"); wick = b.material("wicker", Image.open(g.image(0)), Image.open(g.image(0, "normalTexture")), .8, quality=90); bk = scan("wicker_basket_02", lambda n: n == "wicker_basket_02_base", 2.3); p = bk.out(); y0 = p[0][:, 1].min(); c = (p[0].max(0)+p[0].min(0))/2; b.mesh("storage_basket", [prim(b, Mesh().add(p[0]-[c[0], y0, c[2]], p[1], p[2], p[3]), wick)]); print("basket", np.ptp(p[0], 0).round(2))
    r = q(21); top = merge(*[board(r, (1.7, .07, .17), (0, .85, -.255+i*.172), 0, .012) for i in range(4)]); legs = merge(*[beam(r, (.10, .82, .10), (x, .41, z), 1) for x in (-.70, .70) for z in (-.24, .24)], *[beam(r, (1.32, .08, .05), (0, .22, z), 0) for z in (-.24, .24)], *[beam(r, (.07, .08, .42), (x, .74, 0), 2) for x in (-.70, .70)]); shelf = merge(*[board(r, (1.4, .03, .15), (0, .275, -.17+i*.16), 0, .005) for i in range(3)]); bits = [pole(r, (-.55, .915, -.20), (-.10, .905, -.13), .017, .004, 7), pole(r, (.30, .955, .10), (.62, .905, .02), .014, .004, 7)]; chips = merge(*[board(r, (r.uniform(.03, .07), .006, .022), (r.uniform(-.1, .5), .888, r.uniform(-.2, .24)), 0, .001, rot([0, 1, 0], r.random()*3)) for _ in range(16)]); saw = lump(q(5), V(.07, .05, .06), 12, .2, 12); st = Mesh().add(saw[0]+[-.30, .925, .12], saw[1], saw[2], saw[3]); P("workbench", ("plank", merge(top, shelf, chips)), ("beam", legs), ("pole", merge(*[x[0] for x in bits])), ("flag", st))
    r = q(22); legs = [pole(r, (x, -.05, z*.42), (x, 1.62, -z*.05), .030) for x in (-.72, .72) for z in (-1, 1)]; bars = [pole(r, (-.86, y, z), (.86, y, z), .018, .008, 7) for y, z in ((1.50, 0), (1.12, .15), (1.12, -.15), (.72, .24), (.72, -.24))]; ty = merge(*[wrap((x, y, z), .040, .05, 4, (0, 1, 0), .005) for x in (-.72, .72) for y, z in ((1.5, 0), (1.12, .15), (1.12, -.15))]); P("drying_rack", ("pole", merge(*[l[0] for l in legs+bars])), ("end", merge(*[l[1] for l in legs+bars])), ("cord", ty))
    r = q(23); load = Mesh()
    for i in range(40): y, z = ((1.5, 0), (1.12, .15), (1.12, -.15), (.72, .24), (.72, -.24))[i % 5]; x = r.uniform(-.6, .6); [load.tube([(x+r.normal(0, .02), y+.02, z+r.normal(0, .012)), (x+r.normal(0, .02), y-.1, z+r.normal(0, .02)), (x+r.normal(0, .03), y-r.uniform(.18, .28), z+r.normal(0, .03))], [.005, .008, .003], 4, (.3, .3)) for _ in range(5)]
    b.mesh("rack_load", [prim(b, load, b.material("drying_leaves", rough=.95, factor=(.20, .155, .055, 1)))])
    def reeds(r, w, l, y, n, rad): m = Mesh(); [m.tube([(-w/2+(i+.5)*w/n+r.normal(0, .003), y+r.normal(0, .004), z) for z in np.linspace(-l/2, l/2, 5)+r.normal(0, .02)], np.full(5, rad*r.uniform(.8, 1.1)), 5, (.4, .3)) for i in range(n)]; return m
    r = q(24); P("reed_mat", ("straw", merge(reeds(r, .78, 1.9, .016, 44, .0125), reeds(r, .76, 1.86, .036, 38, .012), moved(reeds(r, .24, .62, .05, 13, .014), rot([0, 1, 0], np.pi/2), (0, .02, -.80)))), ("cord", merge(*[rope([(x, .052, z) for x in np.linspace(-.39, .39, 12)], .0055) for z in (-.6, -.2, .2, .6)])))
    r = q(25); posts = merge(*[beam(r, (.09, h, .09), (x*.46, h/2, z*.98), 1) for x in (-1, 1) for z, h in ((-1, .78), (1, .48))], *[beam(r, (.05, .15, 1.9), (x*.46, .28, 0), 2) for x in (-1, 1)], beam(r, (.86, .15, .05), (0, .28, .98), 0)); head = merge(*[board(r, (.86, .13, .03), (0, .33+i*.14, -.98), 0, .006) for i in range(3)], *[board(r, (.88, .03, .15), (0, .31, -.86+i*.215), 0, .005) for i in range(9)]); P("bed", ("beam", posts), ("plank", head), ("straw", merge(*[reeds(r, .84, 1.86, .35+k*.024, 46, .0135) for k in range(4)], moved(merge(*[reeds(r, .26, .66, k*.026, 14, .015) for k in range(3)]), rot([0, 1, 0], np.pi/2), (0, .46, -.74)))), ("cord", merge(*[rope([(x, .445, z) for x in np.linspace(-.42, .42, 12)], .0055) for z in (-.45, 0, .45, .8)])))
    # ---- things to carry
    p_, h_, e_ = handle(.36, .0150, .0150, 41, .004); hd = Mesh().tube([(0, .335, HOLD+z) for z in (-.095, -.09, 0, .09, .095)], [.044, .050, .052, .050, .044], 14, (1, .6)); he = Mesh().disc([0, .335, HOLD-.095], [0, 0, -1], .044, 14).disc([0, .335, HOLD+.095], [0, 0, 1], .044, 14); P("mallet", ("pole", h_), ("end", merge(e_, he)), ("bark", hd), ("cord", wrap((0, .275, HOLD), .0175, .03, 5)))
    r = q(43); P("board_stack", ("plank", merge(*[board(r, (1.15, .035, .17), (r.normal(0, .02), .018+i*.037, r.normal(0, .012)), 0, .005, rot([0, 1, 0], r.normal(0, .05))) for i in range(3)])))
    r = q(44); bl = [lump(r, V(.135, .075, .085), 14, .06, 6) for _ in range(3)]
    def squared(s, seed): m = block(s, scale=.55, shift=q(seed).random(2)); return m
    P("cut_stone", ("flag", merge(moved(squared((.27, .15, .17), 1), rot([0, 1, 0], .12), (-.10, .075, .10)), moved(squared((.25, .14, .16), 2), rot([0, 1, 0], -.2), (.06, .07, -.12)), moved(squared((.24, .14, .16), 3), rot([0, 1, 0], .5), (-.02, .22, 0)))))
    r = q(45); dry = Mesh()
    for i in range(60): a, rr = i*2.4, .05*np.sqrt((i+.5)/60); y = .008+.030*(1-rr/.05)*r.random(); s, n, u, t = lump(r, V(1, .8, .9)*r.uniform(.0055, .0080), 7, .35, 9); dry.add(s+[np.cos(a)*rr, y, np.sin(a)*rr], n, u, t)
    b.mesh("dried_berries", [prim(b, dry, b.material("dried_berry", rough=.6, factor=(.075, .012, .018, 1)))])
    bundle = Mesh(); r = q(46)
    for i in range(70): a, rr = i*2.4, .02*np.sqrt((i+.5)/70); o = V(0, np.cos(a)*rr, np.sin(a)*rr); s = 1+3.2*rr/.02*.5; bundle.tube([o*.9+[-.10, 0, 0], o*.7+[-.02, 0, 0], o*s+[.07, r.normal(0, .006), 0], o*s*1.3+[r.uniform(.10, .14), r.normal(0, .012), r.normal(0, .012)]], [.0016, .0018, .0045, .0012], 4, (.3, .3))
    b.mesh("dried_nettles", [prim(b, bundle, b.material("dried_leaf", rough=.95, factor=(.115, .125, .045, 1))), prim(b, wrap((-.025, 0, 0), .0165, .016, 4, (1, 0, 0), .003), M["cord"])])
    outer = [(.0, .0), (.030, .0), (.036, .003), (.055, .017), (.068, .036), (.074, .056), (.0755, .066)]; inner = [(.0755, .066), (.0735, .0685), (.0700, .0660), (.0670, .052), (.058, .032), (.042, .018), (.022, .012), (.0, .011)]; bowl = merge(lathe(outer, 36, (2, 5), .018, 2), lathe(inner, 36, (2, 5), .018, 2)); carved = b.material("carved_wood", graded(tex("raw_plank_wall/diffuse.jpg", 512).crop((0, 20, 512, 84)).resize((512, 512), Image.LANCZOS), (.80, .62, .44), .9, .72), None, .62)
    b.mesh("nettle_tea", [prim(b, bowl, carved), prim(b, liquid(.0672, .053), b.material("tea", broth(8, (.07, .055, .012), (.22, .17, .05), .5), rough=.08))])
    os.makedirs(OUT+"building", exist_ok=True); b.save(OUT+"building/parts.glb"); print(os.path.getsize(OUT+"building/parts.glb")//1024, "KB")

if __name__ == "__main__": build()
