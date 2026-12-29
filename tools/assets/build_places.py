#!/usr/bin/env python3
"""What people left behind on the island: assets/places/places.glb.

Every node stands on the ground at y 0 with its front towards +Z. Large pieces reach below the
ground, because the land under them is never quite level. A node called NAME_solid is what the
feet and hands meet instead of NAME.

Standing stones and cairns are carved with the tools of build_caves.py and drawn with the same
rock shader, so COLOR means the same there: r openness, a 1 for rock under the open sky.
"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from build_nature import Mesh, OUT, end_grain, graded, merge, prim, rot, tex, unit
from build_crafted import V, lathe, moved, reed_picture, rope, wound, wrap
from build_building import STONE, block, board, pole, plank_rows, thatch
from build_caves import boulder, noise, sample, smin, surface
from glb import Builder
q = np.random.default_rng


def carved(field, low, high, step=.07):
    """A stone from a distance field: mesh, openness and the simpler stone to bump into."""
    low, high = np.array(low, float), np.array(high, float); out = []
    for s in (step, step*3.2):
        n = np.ceil((high-low)/s).astype(int)+1; g = np.stack(np.meshgrid(*[low[k]+np.arange(n[k])*s for k in range(3)], indexing="ij"), -1).reshape(-1, 3).astype(np.float32); f = field(g).reshape(n); p, t = surface(f, low, s); grad = np.stack(np.gradient(f, s), -1); N = np.stack([sample(grad[..., k], low, s, p) for k in range(3)], 1); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
        ao = sum(w*np.clip(sample(f, low, s, p+N*h)/h, 0, 1) for h, w in ((.12, .4), (.3, .35), (.7, .25))); out.append((p, N, t, np.stack([np.clip(ao*1.2+.1, 0, 1), np.ones(len(p)), np.zeros(len(p)), np.ones(len(p))], 1)))
    return out

def stone(b, name, field, low, high, mat, step=.07):
    (p, n, t, c), (p2, n2, t2, _) = carved(field, low, high, step); b.mesh(name, [b.prim(p, n, p[:, [0, 2]], t, mat, color=c)]); b.mesh(name+"_solid", [b.prim(p2, n2, p2[:, [0, 2]], t2, mat)]); print(name, len(t), "triangles,", len(t2), "solid")

def box(size, at=(0, 0, 0), turn=None):
    m = block(size); return moved(m, turn if turn is not None else np.eye(3), at)

def rod(a, c, wide, more=0.):
    """A box from one point to another, for whatever is long and stands or lies at a slant."""
    a, c = np.array(a, float), np.array(c, float); L = np.linalg.norm(c-a); d = (c-a)/L; side = unit(np.cross(d, V(0, 0, 1) if abs(d[2]) < .9 else V(1, 0, 0))); return (wide, L+more, wide), (a+c)/2, np.stack([side, d, np.cross(side, d)], 1)

def solid(b, name, boxes, mat): m = merge(*[box(*x) for x in boxes]); b.mesh(name+"_solid", [prim(b, m, mat)])

def ruin_wall(r, length, high, thick=.46, holes=(), low=-1.1):
    """Masonry with a broken top. `high` turns a place along the wall into its height, `holes` are (x0, x1, y0, y1)."""
    step = .13; xs = np.arange(-length/2, length/2+1e-6, step); xs[-1] = length/2; tops = np.array([max(np.round((high((a+c)/2)+.10*np.sin(a*7.3)+r.normal(0, .05))/.115)*.115+r.normal(0, .012), .0) for a, c in zip(xs[:-1], xs[1:])]); m = Mesh(); T = thick/2
    def quad(P, n): P = np.array(P, float); N = np.tile(np.array(n, float), (4, 1)); u = np.column_stack([P[:, 0]+P[:, 2]*(abs(n[0]) > .5), -P[:, 1]]) if abs(n[1]) < .5 else P[:, [0, 2]]; m.add(P, N, u/STONE, wound(P, N, np.array([(0, 1, 2), (0, 2, 3)])))
    spans = []
    for i, (a, c) in enumerate(zip(xs[:-1], xs[1:])):
        parts = [(low, tops[i])]
        for h in holes:
            if (a+c)/2 > h[0] and (a+c)/2 < h[1]: parts = [s for y0, y1 in parts for s in ((y0, min(y1, h[2])), (max(y0, h[3]), y1)) if s[1]-s[0] > .02]
        spans.append(parts)
        for y0, y1 in parts:
            for z, n in ((T, 1), (-T, -1)): quad([(a, y0, z), (c, y0, z), (c, y1, z), (a, y1, z)], (0, 0, n))
            quad([(a, y1, -T), (c, y1, -T), (c, y1, T), (a, y1, T)], (0, 1, 0))
            if y0 > low+.01: quad([(a, y0, -T), (c, y0, -T), (c, y0, T), (a, y0, T)], (0, -1, 0))
    def bare(mine, other):
        out = list(mine)
        for o0, o1 in other: out = [s for a, c in out for s in ((a, min(c, o0)), (max(a, o1), c)) if s[1]-s[0] > .01]
        return out
    for i in range(len(xs)):
        left = spans[i-1] if i > 0 else []; right = spans[i] if i < len(spans) else []
        for y0, y1 in bare(right, left): quad([(xs[i], y0, -T), (xs[i], y0, T), (xs[i], y1, T), (xs[i], y1, -T)], (-1, 0, 0))
        for y0, y1 in bare(left, right): quad([(xs[i], y0, -T), (xs[i], y0, T), (xs[i], y1, T), (xs[i], y1, -T)], (1, 0, 0))
    return m, [((c-a, y1-y0, thick), ((a+c)/2, (y0+y1)/2, 0)) for (a, c), parts in zip(zip(xs[::4], np.append(xs[4::4], xs[-1])), [spans[min(i*4+2, len(spans)-1)] for i in range(len(xs[::4]))]) for y0, y1 in parts if c-a > .02]

def canvas():
    """Sailcloth after years outside: weave, seams, mildew and rust."""
    r = q(77); n = 512; x, y = np.meshgrid(np.arange(n), np.arange(n)); weave = 1+.05*np.sin(x*np.pi*.5)*np.cos(y*np.pi*.5); blot = np.zeros((n, n))
    for s in (6, 12, 26, 60): blot += np.asarray(Image.fromarray((r.random((n//s+1, n//s+1))*255).astype(np.uint8)).resize((n, n), Image.BICUBIC), float)/255*s**.5
    blot = (blot-blot.min())/np.ptp(blot); c = np.array([.54, .49, .39])*(.62+.55*blot[..., None])*weave[..., None]; dirt = np.clip((blot-.62)*4, 0, 1)[..., None]; c = c*(1-dirt*.35)+np.array([.22, .23, .16])*dirt*.35
    for k in (0, 256): c[:, k:k+5] *= .72; c[:, k+7:k+8] *= 1.2
    return Image.fromarray((np.clip(c, 0, 1)*255).astype(np.uint8))

def clay_picture(n=512, base=(.43, .315, .235), seed=78):
    """Fired clay: soft clouds of red and grey, finger marks and fine cracks."""
    r = q(seed); cloud = lambda s: np.asarray(Image.fromarray((np.pad(r.random((n//s, n//s)), ((0, 1), (0, 1)), "wrap")*255).astype(np.uint8)).resize((n, n), Image.BICUBIC), float)/255
    v = .45*cloud(128)+.3*cloud(64)+.15*cloud(16)+.10*cloud(4); v = (v-v.min())/np.ptp(v); c = np.array(base)*(.68+.52*v[..., None]); smoke = np.clip((cloud(128)-.58)*3, 0, 1)[..., None]; c = c*(1-smoke*.5)+np.array([.13, .115, .10])*smoke*.5
    im = Image.fromarray((np.clip(c, 0, 1)*255).astype(np.uint8)); d = ImageDraw.Draw(im)
    for _ in range(26):
        x, y = r.uniform(0, n, 2); a = r.uniform(0, 6.3); pts = [(x, y)]
        for _ in range(r.integers(4, 11)): a += r.normal(0, .6); x += np.cos(a)*9; y += np.sin(a)*9; pts.append((x, y))
        d.line(pts, fill=tuple(int(k*255*.42) for k in base), width=1)
    return im.filter(ImageFilter.GaussianBlur(.6))

def smooth(points, n=26):
    """More points along an outline, without corners."""
    o = np.array(points, float); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(o, axis=0), axis=1))]); t = np.linspace(0, L[-1], n); g = np.stack([np.interp(t, L, o[:, k]) for k in (0, 1)], 1)
    for _ in range(3): g[1:-1] = (g[:-2]+2*g[1:-1]+g[2:])/4
    return g

def sheet(corners, sag, seed, n=14, m=9, hole=0., uv=2.2):
    """A cloth between four corners (a b along the top, d c along the bottom) with folds and a torn edge."""
    a, bb, c, d = [V(*k) for k in corners]; r = q(seed); f = r.uniform(0, 6, 6); P, U = [], []
    for j in range(m+1):
        for i in range(n+1):
            u = i/n; cut = 1-hole*(.30+.30*np.sin(u*5+f[3])+.22*np.sin(u*17+f[4])+.16*(-1)**i*abs(np.sin(u*31))); v = j/m*(cut if hole > 0 else 1); p = (a*(1-u)+bb*u)*(1-v)+(d*(1-u)+c*u)*v; out = unit(np.cross(bb-a, d-a)); p = p-out*sag*np.sin(u*np.pi)*np.sin(v*np.pi)+out*(.035*np.sin(u*13+f[0])*v+.02*np.sin(u*27+v*5+f[1])*v); p[1] += .05*np.sin(u*9+f[2])*v*v; P.append(p); U.append((u*np.linalg.norm(bb-a)/uv, v*np.linalg.norm(d-a)/uv))
    P, U = np.array(P), np.array(U); t = []
    for j in range(m):
        for i in range(n):
            k = j*(n+1)+i; t += [(k, k+1, k+n+2), (k, k+n+2, k+n+1)]
    t = np.array(t); N = np.zeros_like(P); fn = np.cross(P[t[:, 1]]-P[t[:, 0]], P[t[:, 2]]-P[t[:, 0]])
    for k in range(3): np.add.at(N, t[:, k], fn)
    N = unit(N+1e-9); N = N if N[:, 1].mean() > 0 else -N; return Mesh().add(P, N, U, wound(P, N, t))

def bent(r, path, wide, thick, seg=9):
    """A grown and sawn timber that follows a curve: the ribs of a ship."""
    path = np.array(path, float); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]); s = np.linspace(0, L[-1], seg+1); c = np.stack([np.interp(s, L, path[:, k]) for k in range(3)], 1); d = unit(np.gradient(c, axis=0)); side = np.tile(V(1, 0, 0), (len(c), 1)); up = np.cross(side, d); m = Mesh(); row = plank_rows()[r.integers(19)]; u0 = r.random()
    for (sa, ua), (sb, ub), n in (((-1, 1), (1, 1), up), ((1, 1), (1, -1), side), ((1, -1), (-1, -1), -up), ((-1, -1), (-1, 1), -side)):
        A = c+side*sa*wide/2+up*ua*thick/2; B = c+side*sb*wide/2+up*ub*thick/2; P = np.stack([A, B], 1).reshape(-1, 3); N = np.repeat(n, 2, 0); U = np.stack([np.repeat(u0+s/2.1, 2), np.tile([row[0], row[1]], len(c))], 1); t = np.array([(2*i, 2*i+1, 2*i+2, 2*i+1, 2*i+3, 2*i+2) for i in range(seg)]).reshape(-1, 3); m.add(P, N, U, wound(P, N, t))
    for e, n in ((0, -d[0]), (-1, d[-1])): P = np.array([c[e]+side[e]*a*wide/2+up[e]*k*thick/2 for a, k in ((-1, -1), (1, -1), (1, 1), (-1, 1))]); N = np.tile(n, (4, 1)); m.add(P, N, np.array([(0, row[0]), (.05, row[0]), (.05, row[1]), (0, row[1])]), wound(P, N, np.array([(0, 1, 2), (0, 2, 3)])))
    return m


def build():
    b = Builder(); plank = tex("raw_plank_wall/diffuse.jpg", 1024); nor = tex("raw_plank_wall/nor_gl.jpg", 1024)
    M = {"grey": b.material("weathered_boards", graded(plank, (.74, .75, .74), .30, .72), nor, .92), "dark": b.material("old_beams", graded(plank, (.60, .55, .50), .45, .50), nor, .92),
         "stone": b.material("masonry", graded(tex("rustic_stone_wall_02/diffuse.jpg", 1024), (.94, .97, 1.0), .50, .80), tex("rustic_stone_wall_02/nor_gl.jpg", 1024), .94), "rock": b.material("cave_rock"),
         "pole": b.material("grey_poles", graded(tex("bark_brown_02/diffuse.jpg", 512), (1.05, 1.02, .98), .22, .92), tex("bark_brown_02/nor_gl.jpg", 512), .9), "end": b.material("cut_end", graded(end_grain(q(3)), (.8, .8, .8), .5, .8), rough=.95),
         "bark": b.material("bark", graded(tex("pine_bark/diffuse.jpg", 512), (.92, .86, .82), .55, .85), tex("pine_bark/nor_gl.jpg", 512), .95), "canvas": b.material("sailcloth", canvas(), rough=.95, double=True), "cord": b.material("cord", rough=.95, factor=(.24, .19, .11, 1)),
         "char": b.material("charred_wood", graded(tex("bark_brown_02/diffuse.jpg", 512), (.8, .8, .82), .15, .26), tex("bark_brown_02/nor_gl.jpg", 512), .95), "ash": b.material("ash", graded(tex("burned_ground_01/diffuse.jpg", 512), (1, .98, .96), .25, .9), tex("burned_ground_01/nor_gl.jpg", 512), 1.),
         "clay": b.material("burnt_clay", clay_picture(), rough=.95), "iron": b.material("rust", graded(tex("aerial_rocks_02/diffuse.jpg", 256), (.95, .55, .36), .8, .42), rough=.8),
         "thatch": b.material("old_thatch", graded(tex("thatch_roof_angled/diffuse.jpg", 1024), (1.05, .96, .76), .8, .95), tex("thatch_roof_angled/nor_gl.jpg", 1024), .97)}
    timber = lambda name, parts, mat="dark", more=(): b.mesh(name, [prim(b, merge(*parts), M[mat])]+[prim(b, m, M[k]) for k, m in more])
    def poles(r, lines): pairs = [pole(r, *l) for l in lines]; return merge(*[x[0] for x in pairs]), merge(*[x[1] for x in pairs])

    # ---- a camp: a tent of sailcloth, a cold fire, a log to sit on, a sea chest
    r = q(1); body, ends = poles(r, [((-1.25, -.3, -.95), (-1.05, 1.72, .06), .034), ((-1.25, -.3, .95), (-1.05, 1.72, -.06), .034), ((1.25, -.3, -.95), (1.08, 1.60, .05), .034), ((1.30, -.3, .80), (1.08, 1.60, -.05), .032), ((-1.35, 1.62, 0), (1.35, 1.50, 0), .032)])
    cloth = merge(sheet([(-1.22, 1.68, 0), (1.22, 1.56, 0), (1.30, .02, -1.12), (-1.30, .02, -1.12)], .13, 5), sheet([(-1.22, 1.68, 0), (1.22, 1.56, 0), (1.02, .30, 1.02), (-1.20, .03, 1.10)], .20, 6, 26, 9, hole=.75)); ties = merge(*[wrap((x, y, 0), .045, .07, 5, (1, 0, 0), .006) for x, y in ((-1.06, 1.63), (1.08, 1.53))])
    b.mesh("tent", [prim(b, body, M["pole"]), prim(b, ends, M["end"]), prim(b, cloth, M["canvas"]), prim(b, ties, M["cord"])]); solid(b, "tent", [((2.6, .05, 2.0), (0, .80, -.56), rot([1, 0, 0], -.95)), ((2.5, .05, 1.9), (0, .82, .54), rot([1, 0, 0], .95)), ((.10, 1.7, .10), (-1.1, .85, .42), rot([1, 0, 0], -.45)), ((.10, 1.6, .10), (1.15, .8, .40), rot([1, 0, 0], -.42))], M["pole"])
    r = q(2); ring = Mesh()
    from build_nature import lump
    for i in range(11): a = i/11*2*np.pi+r.normal(0, .06); p, n, u, t = lump(r, (.15*r.uniform(.8, 1.2), .10*r.uniform(.8, 1.2), .12), 12, .3, 12); w = rot([0, 1, 0], a); ring.add(p@w.T+V(np.cos(a)*.52, .045, np.sin(a)*.52)*V(1+r.normal(0, .05), 1, 1), n@w.T, u*.5, t)
    bed = Mesh().disc(V(0, .022, 0), [0, 1, 0], .47, 22); left, le = poles(r, [((-.22, .05, -.1), (.12, .07, .16), .032), ((.05, .05, -.24), (.02, .10, .20), .028), ((.24, .04, .02), (-.02, .12, .05), .026)]); b.mesh("cold_fire", [prim(b, ring, b.material("stone", graded(tex("aerial_rocks_02/diffuse.jpg", 512), sat=.25, gain=.8), tex("aerial_rocks_02/nor_gl.jpg", 512), .95)), prim(b, bed, M["ash"]), prim(b, merge(left, le), M["char"])]); solid(b, "cold_fire", [((1.0, .12, 1.0), (0, .03, 0))], M["ash"])
    r = q(3); log = Mesh().tube([[-.85, .17, 0], [-.3, .175, .02], [.3, .17, -.01], [.9, .165, .02]], [.19, .185, .18, .165], 14, (2, .8)); e = Mesh().disc(V(.9, .165, .02), [1, 0, 0], .165, 14).disc(V(-.85, .17, 0), [-1, 0, 0], .19, 14); b.mesh("seat_log", [prim(b, log, M["bark"]), prim(b, e, M["end"])])
    def chest(name, seed, open_=False):
        r = q(seed); w, h, d = .92, .46, .50; parts = [board(r, (w, .145, .026), (0, .03+.15*(i+.5), s*(d/2)), 0) for i in range(3) for s in (-1, 1)]+[board(r, (.026, .145, d-.03), (s*(w/2-.02), .03+.15*(i+.5), 0), 2) for i in range(3) for s in (-1, 1)]+[board(r, (w-.05, .02, d-.04), (0, .04, 0), 0)]; lid = [board(r, (w+.05, .024, .135), (0, 0, -d/2+.135*(i+.5)-.02), 0) for i in range(4)]+[board(r, (.05, .022, d), (x, -.02, 0), 2) for x in (-.3, .3)]; turn = rot([1, 0, 0], -1.05) if open_ else np.eye(3); lid = moved(moved(merge(*lid), at=(0, 0, d/2)), turn, (0, .49, -d/2)); bands = [box((.045, .012, d+.03), (x, .478 if not open_ else .02, 0)) for x in (-.36, .36)]+[box((.045, .45, .010), (x, .25, s*(d/2+.017))) for x in (-.36, .36) for s in (-1, 1)]+[box((.10, .12, .02), (0, .38, d/2+.02))]; b.mesh(name, [prim(b, merge(*parts, lid), M["dark"]), prim(b, merge(*bands), M["iron"])])
    chest("sea_chest", 4); chest("sea_chest_open", 4, True); solid(b, "sea_chest", [((.94, .50, .54), (0, .25, 0))], M["dark"])

    # ---- a cottage: four broken walls, a chimney, beams that came down
    r = q(11); L, D = 6.2, 4.6; walls, boxes = [], []
    for length, high, holes, turn, at in ((L, lambda x: 1.9+.5*np.sin(x*1.3)-.9*max(x-1.2, 0)**.8, [(-1.9, -1.0, .9, 1.7)], 0, (0, 0, -D/2)), (L, lambda x: 1.3+.6*np.cos(x*1.1+.5)+(.5 if x < -1.6 else 0), [(-.55, .55, -.02, 9)], 0, (0, 0, D/2)), (D-.46, lambda x: 2.2+.35*np.sin(x*2), [], np.pi/2, (-L/2+.23, 0, 0)), (D-.46, lambda x: 1.0+.7*np.sin(x*1.7+1.), [(-.5, .4, .8, 9)], np.pi/2, (L/2-.23, 0, 0))):
        m, bx = ruin_wall(r, length, high, holes=holes); w = rot([0, 1, 0], turn); walls.append(moved(m, w, at)); boxes += [(s, w@V(*c)+V(*at), w) for s, c in bx]
    stack = [block((1.5, 2.4, .75), (-L/2+.85, .1, 0)), block((1.0, 1.5, .62), (-L/2+.80, 2.0, 0)), block((.8, .9, .55), (-L/2+.78, 3.1, .03))]; hearth = block((1.2, .14, 1.3), (-L/2+1.75, .03, 0)); b.mesh("cottage", [prim(b, merge(*walls, *stack, hearth), M["stone"])]); solid(b, "cottage", boxes+[((1.5, 3.6, .8), (-L/2+.85, 1.2, 0)), ((1.2, .14, 1.3), (-L/2+1.75, .03, 0))], M["stone"])
    r = q(12); fallen = [board(r, (4.6, .17, .15), (.4, 1.02, -.55), 0, .012, rot([0, 0, 1], .42)@rot([0, 1, 0], .25)), board(r, (3.8, .16, .15), (1.2, .55, .7), 0, .012, rot([0, 0, 1], .22)@rot([0, 1, 0], -.4)), board(r, (2.6, .15, .14), (1.7, .10, -1.2), 0, .012, rot([0, 1, 0], .9)), board(r, (2.0, .03, .17), (-.6, .04, 1.1), 0, .006, rot([0, 1, 0], .5)), board(r, (1.6, .03, .18), (.7, .05, .2), 0, .006, rot([0, 1, 0], -.8))]; timber("fallen_beams", fallen)
    solid(b, "fallen_beams", [((4.6, .17, .16), (.4, 1.02, -.55), rot([0, 0, 1], .42)@rot([0, 1, 0], .25)), ((3.8, .17, .16), (1.2, .55, .7), rot([0, 0, 1], .22)@rot([0, 1, 0], -.4))], M["dark"])
    r = q(13); table = [board(r, (1.5, .035, .20), (0, .74, z), 0) for z in (-.32, -.11, .10, .31)]+[board(r, (.08, .74, .08), (x, .37, z), 1) for x in (-.62, .62) for z in (-.30, .30)]+[board(r, (.06, .08, .60), (x, .68, 0), 2) for x in (-.62, .62)]; timber("table", table, "grey"); solid(b, "table", [((1.5, .06, .86), (0, .73, 0)), ((.1, .7, .7), (-.62, .35, 0)), ((.1, .7, .7), (.62, .35, 0))], M["dark"])
    pile = lambda p: np.minimum.reduce([boulder(p, (x, y, z), (a, a*.7, a*.85), k*3+61, k) for k, (x, y, z, a) in enumerate(((0, .05, 0, .42), (.5, 0, .2, .30), (-.45, 0, .25, .34), (.15, .0, -.5, .33), (-.2, .30, -.05, .26), (.75, -.05, -.3, .22), (-.7, -.05, -.3, .20)))])+noise(p, .22, 9)*.03
    stone(b, "rubble", pile, (-1.2, -.3, -1.1), (1.3, .8, 1.), M["rock"], .045)

    # ---- standing stones and cairns
    for i, (w, h, t) in enumerate(((.52, 2.7, .34), (.62, 2.1, .30), (.42, 3.1, .36), (.75, 1.7, .32))):
        f = lambda p, w=w, h=h, t=t, i=i: boulder(p*[1, 1, 1], (0, h*.36, 0), (w*(1.15), h*.70, t*1.2), 70+i*7, i*.8, 21)+noise(p, .55, 81+i)*.07+noise(p, .2, 91+i)*.025+noise(p*[.3, 2.2, .3], .5, 95+i)*.035; stone(b, f"standing_stone_{'abcd'[i]}", f, (-1.2, -.7, -.9), (1.2, h+.3, .9), M["rock"], .055)
    stone(b, "altar_stone", lambda p: np.minimum(boulder(p, (0, .52, 0), (1.15, .22, .72), 121, .3, 21), np.minimum(boulder(p, (-.65, .1, .05), (.28, .36, .36), 122), boulder(p, (.62, .1, -.05), (.30, .36, .34), 123)))+noise(p, .4, 124)*.035, (-1.5, -.4, -1.1), (1.5, 1., 1.1), M["rock"], .05)
    def cairn(p):
        r = q(131); d = np.full(len(p), 9., np.float32)
        for lay in range(9):
            y = lay*.17; ring_ = max(.62-lay*.068, 0); n = max(int(ring_*11), 1)
            for k in range(n): a = k/n*2*np.pi+lay*.7+r.normal(0, .1); s = r.uniform(.17, .25); d = np.minimum(d, boulder(p, (np.cos(a)*ring_, y+.02, np.sin(a)*ring_), (s*1.15, s*.62, s), 140+lay*20+k, a, 13))
        return np.minimum(d, np.maximum(np.hypot(p[:, 0], p[:, 2])-(.55-p[:, 1]*.36), np.abs(p[:, 1]-.65)-.7))+noise(p, .16, 133)*.015
    stone(b, "cairn", cairn, (-1.1, -.3, -1.1), (1.1, 1.75, 1.1), M["rock"], .038)
    r = q(14); mast, me = poles(r, [((0, .6, 0), (.06, 3.1, .04), .028)]); flag = sheet([(.06, 2.98, .04), (.60, 2.90, .16), (.52, 2.62, .30), (.05, 2.60, .04)], .05, 8, 8, 5, .6, .8); b.mesh("cairn_pole", [prim(b, merge(mast, me), M["pole"]), prim(b, flag, M["canvas"]), prim(b, wrap((.055, 2.8, .04), .033, .09, 6, (0, 1, 0), .005), M["cord"])])

    # ---- a watchtower: stairs run up along the inside of its four sides
    r = q(21); H, F, LAND, WIDE = 2.4, 2.1, 1.9, .86; parts, rails, boxes = [], [], []; top = F*4
    posts, pe = poles(r, [((x*(H+.35), -.8, z*(H+.35)), (x*H, top+(2.35 if (x, z) != (1, -1) else 1.2), z*H), .115) for x in (-1, 1) for z in (-1, 1)]); boxes += [rod((x*(H+.35), -.8, z*(H+.35)), (x*H, top+(2.35 if (x, z) != (1, -1) else 1.2), z*H), .22) for x in (-1, 1) for z in (-1, 1)]
    for i in range(4):
        w = rot([0, 1, 0], i*np.pi/2); y0 = i*F; run = 2*LAND-WIDE; at = lambda x, y, z: w@V(x, y, z)
        # From the corner on the left to the corner on the right of this side, at +Z.
        for k in range(9): parts.append(board(r, (.30, .036, WIDE), at(-run/2+run*(k+.5)/9, y0+F*(k+1)/9.5, LAND), 0 if i % 2 else 2, turn=None if i % 2 == 0 else None, face=1) if i % 2 == 0 else board(r, (WIDE, .036, .30), at(-run/2+run*(k+.5)/9, y0+F*(k+1)/9.5, LAND), 0, face=1))
        for z in (LAND-WIDE/2+.03, LAND+WIDE/2-.03): parts.append(board(r, (np.hypot(run, F)+.2, .16, .045), at(0, y0+F/2-.06, z), 0, .006, w@rot([0, 0, 1], np.arctan2(F, run))))
        boxes.append(((np.hypot(run, F)+.1, .08, WIDE), at(0, y0+F/2+.03, LAND), w@rot([0, 0, 1], np.arctan2(F, run))))
        y1 = y0+F
        if i < 3:
            c = at(LAND, y1, LAND); parts += [board(r, (.96, .036, .23), (c[0], y1-.02, c[2]+(j-1.5)*.24), 0, face=1) for j in range(4)]; boxes.append(((.98, .08, .98), (c[0], y1-.04, c[2])))
        rail, re = poles(r, [(at(-run/2, y0+.95, LAND+WIDE/2-.03), at(run/2, y1+.95, LAND+WIDE/2-.03), .028), (at(run/2, y1+.95, LAND+WIDE/2+.02), at(LAND+.5, y1+.95, LAND+WIDE/2+.02), .028)]); rails += [rail, re]; boxes.append(((run+.9, F*.9+1., .05), at(.2, y0+F*.75, H+.02), w))
        brace, be = poles(r, [(at(-H, y0+.1, H+.02), at(H, y1-.1, H+.02), .05), (at(-H-.1, y1-.12, H), at(H+.1, y1-.12, H), .065)]); rails += [brace, be]
    first = V(-LAND, 0, LAND); parts += [board(r, (.96, .036, .23), (first[0], .06, first[2]+(j-1.5)*.24), 0, face=1) for j in range(4)]
    # The floor on top leaves the last stairs open; they come up along the side at +X... turned three times.
    w = rot([0, 1, 0], 3*np.pi/2); inner = LAND-WIDE/2-.04; n = 20
    for k in range(n): z = -H-.05+(H+.05+inner)*(k+.5)/n; m = board(r, (2*H+.1, .04, (H+.05+inner)/n-.008), (0, top-.02, z), 0, face=1); parts.append(moved(m, w)) if r.random() > .06 or k < 2 else None
    boxes.append(((2*H+.1, .08, H+.05+inner), w@V(0, top-.04, (-H-.05+inner)/2), w)); land = w@V(LAND, 0, LAND); parts += [moved(board(r, (.96, .036, .23), (0, top-.02, (j-1.5)*.24), 0, face=1), w, (land[0], 0, land[2])) for j in range(4)]; boxes.append(((.98, .08, .98), (land[0], top-.04, land[2])))
    for i in range(4):
        w = rot([0, 1, 0], i*np.pi/2); hand, he = poles(r, [((w@V(-H, top+h, H)), (w@V(H, top+h, H)), .035) for h in (.55, 1.05)]); rails += [hand, he]; boxes.append(((2*H+.2, 1.2, .08), w@V(0, top+.6, H+.02), w))
    w3 = rot([0, 1, 0], 3*np.pi/2); hand, he = poles(r, [(w3@V(-H+.1, top+.95, inner+.02), w3@V(LAND-.55, top+.95, inner+.02), .03)]); rails += [hand, he]; boxes.append(((H+LAND-.6, 1., .05), w3@V((LAND-.55-H)/2, top+.5, inner+.02), w3))
    roof = []; k = .55
    for s in (-1, 1):
        n = 13
        for j in range(n):
            if s == 1 and j in (3, 4, 8): continue
            a = np.arctan(k); long = (H+.5)/np.cos(a)*(1 if s == -1 or j % 4 else .7); roof.append(board(r, (.38, .026, long), ((j-(n-1)/2)*.40, top+2.45+k*(H+.5)-k*long*np.cos(a)/2, s*long*np.cos(a)/2), 2, .005, rot([1, 0, 0], s*a), .5, 1))
    ridge, ri = poles(r, [((-H-.3, top+2.42+k*(H+.5), 0), (H+.3, top+2.42+k*(H+.5), 0), .06), ((-H-.2, top+2.32, -H), (H+.2, top+2.32, -H), .055), ((-H-.2, top+2.32, H), (H-1.2, top+2.32, H), .055)])
    b.mesh("watchtower", [prim(b, merge(*parts, *roof), M["grey"]), prim(b, merge(posts, *[x for x in rails], ridge), M["pole"]), prim(b, merge(pe, ri), M["end"])]); solid(b, "watchtower", boxes, M["dark"])

    # ---- the ribs of a ship on the beach, bow to the left
    r = q(31); hull, planks, boxes = [], [], []; tilt = rot([1, 0, 0], .44); half = lambda s: 1.0-abs((s-.42)/.57)**2.2
    def rib(s, side, reach=1.): w = 2.3*max(half(s), .05)**.8; h = 2.5+1.5*abs(s-.45)**1.5*2; a = np.linspace(0, 1, 9)*reach; return np.stack([np.full(9, (s-.5)*13.), .1+h*(1-np.cos(a*np.pi/2))**1.25, side*w*np.sin(a*np.pi/2)**.72], 1)
    for i in range(17):
        s = .035+i*.0575
        for side in (-1, 1):
            reach = 1. if side < 0 else r.uniform(.45, .8); reach = (.62 if i in (5, 11) else .84 if i in (4, 12, 13) else 1.) if side < 0 else reach; path = rib(s, side, reach); hull.append(bent(r, path, .15, .19)); p = path@tilt.T; boxes += [((.22, np.linalg.norm(b_-a_)+.05, .24), (a_+b_)/2, np.stack([V(1, 0, 0), unit(b_-a_), np.cross(V(1, 0, 0), unit(b_-a_))], 1)) for a_, b_ in zip(p[[0, 3, 6]], p[[3, 6, 8]])]
    keel = bent(r, [(-6.9, 1.9, 0), (-6.6, .8, 0), (-6.0, .12, 0), (-3, 0, 0), (3, 0, 0), (6.2, .05, 0)], .24, .34, 14); hull += [keel, bent(r, [(6.0, .05, 0), (6.5, .5, 0), (6.95, 1.7, 0), (7.15, 3.3, 0)], .24, .32, 8), bent(r, [(-6.5, .6, 0), (-6.9, 2.0, 0), (-7.0, 2.9, 0)], .22, .28, 5)]
    boxes += [rod(tilt@V(*a), tilt@V(*c), .30, .1) for a, c in (((-6.0, .12, 0), (-6.6, .8, 0)), ((-6.6, .8, 0), (-6.95, 2.9, 0)), ((6.0, .05, 0), (6.5, .5, 0)), ((6.5, .5, 0), (6.95, 1.7, 0)), ((6.95, 1.7, 0), (7.15, 3.3, 0)))]
    for side, rows, gaps in ((-1, 9, 0), (1, 5, .1)):
        for j in range(rows):
            a = .06+j*.104; pts = []
            for s in np.linspace(.03, .97, 15): c = rib(s, side); k = a*8; i0 = int(k); pts.append(c[i0]+(c[min(i0+1, 8)]-c[i0])*(k-i0))
            pts = np.array(pts)+V(0, -.02, side*.11); start = 0
            while start < 14:
                n = r.integers(3, 7); end = min(start+n, 14)
                if r.random() > gaps+(.0, .0, .0, .0, .04, .12, .3, .45, .5)[j]: seg = pts[start:end+1]; m = Mesh(); row = plank_rows()[r.integers(19)]; u0 = r.random(); up = V(0, .5, side*.42) if j > 3 else V(0, .22, side*.75); up = unit(up)*.41; out = np.cross(V(1, 0, 0), up); out = unit(out)*side*np.sign(out[2]*side*side)*.028; L_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(seg, axis=0), axis=1))]); boxes += [((np.linalg.norm(c-a)+.04, .42, .07), tilt@((a+c)/2+up/2), tilt@np.stack([unit(c-a), unit(up-unit(c-a)*(up@unit(c-a))), unit(np.cross(c-a, up))], 1)) for a, c in zip(seg[:-1], seg[1:])]; [planks.append(face) for face in (strip(seg, up, out, row, u0+L_/2.1), strip(seg, up, -out, row, u0+L_/2.1, True))]
                start = end+(1 if r.random() < .3 else 0)
    boxes += [((13., .5, .4), (0, .1, 0))]
    deck = [board(r, (1.1+.5*r.random(), .04, .2), (x, .42+r.normal(0, .05), r.normal(0, .5)), 0, turn=rot([0, 1, 0], r.normal(0, .8))) for x in (-3.8, -2., .6, 2.2, 4.1)]
    spar, se = poles(r, [((1.0, .3, .4), (7.4, .55, 4.6), .15), ((-1.2, .1, 3.2), (1.6, .2, 4.9), .06)]); boxes.append(((7.7, .3, .3), (4.2, .42, 2.5), rot([0, 1, 0], -np.arctan2(4.2, 6.4))))
    b.mesh("wreck", [prim(b, moved(merge(*hull), tilt), M["dark"]), prim(b, moved(merge(*planks), tilt), M["grey"]), prim(b, merge(*deck), M["grey"]), prim(b, spar, M["pole"]), prim(b, se, M["end"]), prim(b, merge(wrap((2.2, .35, 1.2), .165, .3, 9, unit(V(6.4, .25, 4.2)), .012), rope([(2.2, .2, 1.4), (2.6, .05, 2.2), (2.2, .04, 2.9), (3., .04, 3.4)], .014)), M["cord"])]); solid(b, "wreck", boxes, M["dark"])
    r = q(32); staves = lathe([(.0, 0), (.24, 0), (.285, .12), (.31, .34), (.305, .46), (.28, .66), (.245, .80), (.22, .80), (.22, .74), (0, .74)], 18, (6, 1.)); hoops = merge(*[lathe([(a, y-.02), (a+.012, y-.018), (a+.012, y+.018), (a, y+.02)], 18, (2, 1)) for a, y in ((.262, .06), (.300, .24), (.302, .52), (.262, .73))]); b.mesh("old_barrel", [prim(b, staves, M["dark"]), prim(b, hoops, M["iron"])]); solid(b, "old_barrel", [((.52, .80, .52), (0, .40, 0))], M["dark"])

    # ---- a hide for hunters: branches and thatch with a gap to look through
    r = q(41); lines = []
    for wall, (x0, z0, x1, z1, slit) in enumerate(((-1.3, 1.0, 1.3, 1.0, True), (-1.3, -.9, -1.3, 1.0, False), (1.3, -.9, 1.3, 1.0, False))):
        n = 26 if wall == 0 else 18
        for i in range(n): f = (i+.5)/n; x, z = x0+(x1-x0)*f, z0+(z1-z0)*f; cut = (1.02, 1.32) if slit and abs(f-.5) < .36 else None; h = 1.75-.18*(z < 0)+r.normal(0, .05); lean = r.normal(0, .035, 2); lines += [((x, -.3, z), (x+lean[0]*.5, cut[0]+r.normal(0, .03), z+lean[1]*.5), .024), ((x+lean[0]*.7, cut[1]+r.normal(0, .02), z+lean[1]*.7), (x+lean[0], h, z+lean[1]), .021)] if cut else [((x, -.3, z), (x+lean[0], h, z+lean[1]), .024)]
    lines += [((-1.4, 1.0, 1.05), (1.4, 1.03, 1.05), .03), ((-1.4, 1.35, 1.05), (1.4, 1.33, 1.05), .03), ((-1.35, 1.62, 1.0), (1.35, 1.62, 1.0), .035), ((-1.35, 1.66, -.9), (1.35, 1.66, -.9), .035)]; walls_, we = poles(r, lines)
    p, n, u, t, c = thatch(q(42), -1.75, 1.75, .30, .24).out(); slab = Mesh().add(p*[1, .30, 1.12]+[0, 1.62, .05], unit(n*[1, 1/.30, 1/1.12]), u, t); straw = b.material("straw", reed_picture(q(43)), rough=.95); fringe = Mesh(); r = q(44)
    for i in range(230): side = r.integers(2); x = r.uniform(-1.72, 1.72); z, y = ((1.70, 1.60) if side else (-1.32, 2.02)); y += r.uniform(-.02, .05); d = V(r.normal(0, .06), -r.uniform(.05, .18), (1 if side else -1)*r.uniform(.02, .12)); fringe.tube([(x, y, z-(.1 if side else -.1)), V(x, y, z)+d*.4, V(x, y, z)+d], [.006, .005, .002], 4, (.4, .3))
    b.mesh("hide", [prim(b, walls_, M["pole"]), prim(b, we, M["end"]), prim(b, slab, M["thatch"]), prim(b, fringe, straw)]); timber("bench", [board(r, (1.4, .05, .28), (0, .44, 0), 0, face=1), board(r, (.07, .44, .24), (-.5, .20, 0), 1), board(r, (.07, .44, .24), (.5, .20, 0), 1)], "grey")
    solid(b, "hide", [((2.6, 1.05, .10), (0, .5, 1.0)), ((.55, 1.9, .10), (-1.12, .8, 1.0)), ((.55, 1.9, .10), (1.12, .8, 1.0)), ((.10, 1.9, 1.9), (-1.3, .8, .05)), ((.10, 1.9, 1.9), (1.3, .8, .05)), ((3.5, .10, 3.06), (0, 1.81, .22), rot([1, 0, 0], .133))], M["dark"])

    # ---- the frames of a mine, and a kiln that fell in
    r = q(51); frame = [board(r, (.17, 2.2, .16), (s*.98, 1.02, 0), 1, .014, rot([0, 0, 1], s*.05)) for s in (-1, 1)]+[board(r, (2.25, .18, .18), (0, 2.14, 0), 0, .014)]; timber("mine_frame", frame); solid(b, "mine_frame", [((.2, 2.2, .2), (s*.98, 1.05, 0)) for s in (-1, 1)], M["dark"])
    shell = lathe(np.vstack([smooth([(1.28, -.3), (1.25, .15), (1.14, .62), (.88, 1.05), (.48, 1.32), (.22, 1.40)]), smooth([(.20, 1.34), (.45, 1.20), (.78, .96), (1.0, .58), (1.08, .15), (1.08, -.3)], 14)]), 72, (4, .5), .03, 5); p, n, u, t, c = shell.out(); mid = p[t].mean(1); a = np.arctan2(mid[:, 2], mid[:, 0]); r = q(52); lip = 1.02+.22*np.sin(a*3+1)+.10*np.sin(a*7)+.05*np.sin(a*19); keep = ~((np.abs(a-np.pi/2) < .34) & (mid[:, 1] < .62)) & ~((np.abs(np.angle(np.exp(1j*(a+1.2)))) < .95) & (mid[:, 1] > lip*.72)); broken = Mesh().add(p, n, u, t[keep])
    b.mesh("old_kiln", [prim(b, broken, b.material("burnt_clay_two_sided", clay_picture(), rough=.95, double=True)), prim(b, Mesh().disc(V(0, .03, 0), [0, 1, 0], 1.1, 30), M["ash"])]); solid(b, "old_kiln", [((.35, 1.1, .9), (np.cos(k)*1.05, .5, np.sin(k)*1.05), rot([0, 1, 0], -k)) for k in np.arange(np.pi/2+.62, np.pi/2+2*np.pi-.5, .62)], M["clay"])
    r = q(53); stackl = [((-.9+r.normal(0, .04), .12+.19*j, (i-(4-j)/2)*.21), (.9+r.normal(0, .04), .12+.19*j, (i-(4-j)/2)*.21+r.normal(0, .01)), .095) for j in range(4) for i in range(6-j)]; bark, be = poles(r, stackl); b.mesh("wood_stack", [prim(b, bark, M["bark"]), prim(b, be, M["end"])]); solid(b, "wood_stack", [((1.9, .8, 1.05), (0, .38, 0))], M["dark"])

    # ---- things one finds: a page, a sack, a vein of copper, a bank of clay
    pic = Image.new("RGB", (256, 340), (206, 190, 154)); d = ImageDraw.Draw(pic); r = q(61); y = 34
    while y < 300:
        x = 26
        while x < 212: w = r.integers(8, 30); d.line([(x+k, y+r.normal(0, 1.4)) for k in range(0, w, 3)], fill=(66, 50, 38), width=2); x += w+7
        y += 15
    for _ in range(9): x, y, k = r.uniform(0, 256), r.uniform(0, 340), r.uniform(8, 40); d.ellipse((x-k, y-k, x+k, y+k), outline=(172, 146, 104))
    pic = pic.filter(ImageFilter.GaussianBlur(.7)); g = np.linspace(-.5, .5, 9); P = np.array([(x*.21, .012+.030*abs(x*2)**2.2*(1+.5*np.sin(z*4))+.012*np.sin(z*7+x*3), z*.28) for z in g for x in g]); t = np.array([(j*9+i, j*9+i+9, j*9+i+1, j*9+i+1, j*9+i+9, j*9+i+10) for j in range(8) for i in range(8)]).reshape(-1, 3); N = np.tile([0, 1., 0], (81, 1)); U = np.array([(x+.5, z+.5) for z in g for x in g]); b.mesh("page", [prim(b, Mesh().add(P, N, U, wound(P, N, t)), b.material("paper", pic, rough=.95, double=True))])
    sack = lathe(smooth([(.0, 0), (.20, .01), (.27, .10), (.275, .26), (.22, .42), (.10, .52), (.07, .55), (.10, .62), (.13, .66)], 30), 26, (3, 1.4), .07, 3); p, n, u, t, c = sack.out(); p = p*[1.15, 1, .85]+[0, 0, 0]; p[:, 0] += .06*np.clip(p[:, 1]-.3, 0, 1); b.mesh("sack", [prim(b, Mesh().add(p, n, u, t), M["canvas"]), prim(b, wrap((.015, .55, 0), .085, .035, 4, (0, 1, 0), .008), M["cord"])]); solid(b, "sack", [((.5, .55, .4), (0, .26, 0))], M["dark"])
    p, n, u, t, c = sack.out(); p = p*[1.25, .42, 1.05]; b.mesh("sack_open", [prim(b, Mesh().add(p, unit(n*[1, 2, 1]), u, t), M["canvas"])])
    lode = lambda p: np.minimum(np.minimum(boulder(p, (0, .28, 0), (.78, .62, .60), 201, .4, 19), boulder(p, (.55, .05, .25), (.42, .36, .38), 202)), boulder(p, (-.55, .02, .18), (.40, .34, .42), 203))+noise(p, .30, 204)*.05+noise(p, .11, 205)*.02
    (vp, vn, vt, vc), (sp, sn, st_, _) = carved(lode, (-1.3, -.35, -1.), (1.3, 1.15, 1.1), .045); b.mesh("copper_vein_solid", [b.prim(sp, sn, sp[:, [0, 2]], st_, M["rock"])]); stone(b, "copper_vein_spent", lambda p: np.minimum(boulder(p, (.1, -.02, 0), (.72, .26, .56), 206, .2, 19), np.minimum(boulder(p, (.75, .0, .4), (.20, .16, .18), 207), boulder(p, (-.65, .0, .45), (.17, .13, .15), 208)))+noise(p, .2, 209)*.04, (-1.2, -.35, -.9), (1.2, .5, 1.), M["rock"], .045)
    ore = b.material("copper_ore", graded(tex("aerial_rocks_02/diffuse.jpg", 256), (.34, .66, .52), 1., .72), tex("aerial_rocks_02/nor_gl.jpg", 256), .55); raw = b.material("raw_copper", graded(tex("aerial_rocks_02/diffuse.jpg", 256), (1.05, .60, .40), .7, .72), rough=.4); r = q(62); green, red = Mesh(), Mesh(); low, high, st = np.array([-1.3, -.35, -1.]), np.array([1.3, 1.15, 1.1]), .06; n_ = np.ceil((high-low)/st).astype(int)+1; grid = np.stack(np.meshgrid(*[low[k]+np.arange(n_[k])*st for k in range(3)], indexing="ij"), -1).reshape(-1, 3).astype(np.float32); face, _ = surface(lode(grid).reshape(n_), low, st); face = face[(face[:, 1] > .08) & (face[:, 2] > -.35)]
    for k in range(6):
        c0 = face[r.integers(len(face))]; near = face[np.linalg.norm((face-c0)*[1, 1.8, 1], axis=1) < .30]
        for i in range(24): at = near[r.integers(len(near))]; p, n, u, t = lump(r, V(.052, .024, .046)*r.uniform(.4, 1.15), 7, .35, 9); w = rot(unit(r.normal(0, 1, 3)), r.uniform(0, 3)); (red if i % 7 == 0 else green).add(p@w.T+at, n@w.T, u*.3, t)
    b.mesh("copper_vein", [b.prim(vp, vn, vp[:, [0, 2]], vt, M["rock"], color=vc), prim(b, green, ore), prim(b, red, raw)])
    mud = b.material("wet_clay", clay_picture(base=(.40, .355, .29), seed=79), rough=.6); r = q(63); bank = lambda p: smin(smin(boulder(p, (0, -.06, 0), (1.15, .34, .85), 211, .1, 15), boulder(p, (.55, .10, -.2), (.55, .30, .45), 212, .8, 15), .25), boulder(p, (-.5, .05, .25), (.50, .24, .42), 213, .3, 15), .25)+noise(p, .5, 214)*.06+noise(p, .16, 215)*.02
    for name, f in (("clay_bank", bank), ("clay_bank_dug", lambda p: np.maximum(bank(p*[1, 1, 1]), -(np.linalg.norm((p-[.1, .30, 0])*[1, 1.6, 1.2], axis=1)-.62)+noise(p, .2, 216)*.05))): (p, n, t, c), _ = carved(f, (-1.6, -.45, -1.3), (1.6, .6, 1.3), .055); b.mesh(name, [b.prim(p, n, np.stack([p[:, 0]+p[:, 1]*.5, p[:, 2]+p[:, 1]*.5], 1)*.6, t, mud)])
    b.save(OUT+"places/places.glb")

def strip(seg, up, out, row, u, back=False):
    """One long side of a plank that follows the hull, with its upper and lower edge."""
    m = Mesh(); a, c = (seg+out, seg+out+up); P = np.stack([a, c], 1).reshape(-1, 3); N = np.tile(unit(out), (len(P), 1)); U = np.stack([np.repeat(u, 2), np.tile([row[0], row[1]], len(seg))], 1); t = np.array([(2*i, 2*i+1, 2*i+2, 2*i+1, 2*i+3, 2*i+2) for i in range(len(seg)-1)]).reshape(-1, 3); m.add(P, N, U, wound(P, N, t))
    if back: return m
    for k, s in ((up, 1), (up*0, -1)): P = np.stack([seg+out+k, seg-out+k], 1).reshape(-1, 3); N = np.tile(unit(up)*s, (len(P), 1)); U = np.stack([np.repeat(u, 2), np.tile([row[0], row[0]+.01], len(seg))], 1); m.add(P, N, U, wound(P, N, t))
    return m

if __name__ == "__main__": build()
