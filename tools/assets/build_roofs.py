#!/usr/bin/env python3
"""Builds the other roofs: assets/building/roofs.glb with wooden shingles and stone slabs for
every shape that build_building.py knows, and all three kinds twice as steep.

Shingles and slabs are laid one by one, from the eave up, each over the next. Every one of them
carries a number of its own from 0 to 1 in its second pair of texture coordinates. Worn roofs
lose those with the highest numbers first (shaders/wear.gdshaderinc). Straw needs none, it gets
thin where the shader says so.
"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
import build_building as bb
from build_nature import Mesh, OUT, graded, merge, prim, rot, tex, unit
from build_crafted import V, wound
from build_building import C, PLANK, SIDES, SLOPE, across, board, facets, half_roll, lift, roof_masks
from build_crafted import reed_picture
from glb import Builder

EDGE = 1e-6
# Boards under everything that is laid.
DECK = .024


class Kind:
    """How one material is laid."""
    def __init__(s, name, rows, wide, butt, thin, eave, cap, cap_thick, cap_long, gap, ragged): s.name, s.rows, s.wide, s.butt, s.thin, s.eave, s.cap, s.cap_thick, s.cap_long, s.gap, s.ragged = name, rows, wide, butt, thin, eave, cap, cap_thick, cap_long, gap, ragged


SHINGLE = Kind("shingle", 10, (.13, .23), .034, .007, .34, .135, .022, 1.3, .004, .022)
SLAB = Kind("slab", 7, (.28, .52), .052, .012, .343, .20, .045, .50, .008, .014)


def clipped(poly, axis, limit, keep_below):
    """The part of a convex outline on one side of a line."""
    out = []
    for a, b in zip(poly, np.roll(poly, -1, 0)):
        fa, fb = ((limit-a[axis]), (limit-b[axis])) if keep_below else ((a[axis]-limit), (b[axis]-limit))
        if fa >= -EDGE: out.append(a)
        if (fa > EDGE and fb < -EDGE) or (fa < -EDGE and fb > EDGE): out.append(a+(b-a)*(fa/(fa-fb)))
    clean = [p for i, p in enumerate(out) if np.linalg.norm(p-out[i-1]) > 1e-5]
    if len(clean) < 3: return None
    c = np.array(clean); size = abs(np.sum(c[:, 0]*np.roll(c[:, 1], -1)-np.roll(c[:, 0], -1)*c[:, 1]))
    return c if size > 1e-5 else None


def numbered(m, value):
    """Gives everything in a mesh the number by which it is lost."""
    p, n, u, t, c = m.out(); c = c.copy(); c[:, 0] = value; return Mesh().add(p, n, u, t, c)


def bar(a, b, uv, value):
    """A piece with four corners at each end."""
    m = Mesh(); a, b = np.array(a, float), np.array(b, float); mid = (a.mean(0)+b.mean(0))/2; long = np.linalg.norm(b.mean(0)-a.mean(0)); round_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(a, -1, 0)-a, axis=1))])
    def face(p, u): n = unit(np.cross(p[1]-p[0], p[2]-p[0])); n = n if n@(p.mean(0)-mid) > 0 else -n; N = np.tile(n, (4, 1)); m.add(p, N, uv(np.array(u)), wound(p, N, np.array([(0, 1, 2), (0, 2, 3)])), np.tile([value, 0, 1, 1.], (4, 1)))
    for i in range(4): j = (i+1) % 4; face(np.array([a[i], b[i], b[j], a[j]]), [(0, round_[i]), (long, round_[i]), (long, round_[i+1]), (0, round_[i+1])])
    for e in (a, b): face(e, [(0, 0), (.02, 0), (.02, round_[1]), (0, round_[1])])
    return m


def skin(q, kind):
    """Where in its picture a piece lies: along its grain and across, in metres."""
    if kind is SHINGLE:
        row = bb.ROWS[q.integers(19) if q.random() < .5 else bb.FRESH[q.integers(len(bb.FRESH))]]; u0 = q.random(); high = row[1]-row[0]; v0 = q.random()*.25; return lambda u: np.column_stack([u0+u[:, 0]/PLANK, row[0]+high*np.clip(v0+u[:, 1]*3.2, .02, .98)])
    at = q.random(2); a = q.choice([0, np.pi/2, np.pi, -np.pi/2]); c, s = np.cos(a), np.sin(a); return lambda u: (u@np.array([[c, -s], [s, c]]))*.55+at


def laid(q, kind, mask, wide=None):
    """Pieces, boards under them and rafters of one shape of roof. The sides of its cell where
    the roof goes on are left open."""
    S = bb.S; k = S/C; L = np.hypot(1, k); pitch = rot([1, 0, 0], np.arctan2(S, C)); line = lambda z: (C/2-z)*k; tops, deck, timber = Mesh(), Mesh(), Mesh(); eave = kind.eave; e = eave/(C/2); up = unit(V(0, 1, k)); dz = C/kind.rows
    def add(m, part, i): p, n, u, t, c = part.out(); R = rot([0, 1, 0], (i-2)*np.pi/2); m.add(p@R.T, n@R.T, u, t, c)
    for i, polys in facets(mask, eave, wide).items():
        polys = [np.array(p) for p in polys]; m, d, tm = Mesh(), Mesh(), Mesh(); x_min, x_max = min(p[:, 0].min() for p in polys), max(p[:, 0].max() for p in polys); shut = mask >> i & 1
        goes_on = [s for s in (-C/2, C/2) if any((np.abs(p[:, 0]-s) < 1e-4).sum() > 1 for p in polys)]
        # Counted from the lower end, so that where a piece lies over the one below it, row falls on
        # row. The last one goes on under the ridge.
        for j, z_lo in enumerate(np.arange(C/2+eave, -C/2+.02, -dz)):
            z_hi = z_lo-dz; z_cut = max(z_hi, -C/2)
            # Joints never lie above each other, not even where two cells meet. The strip beside a
            # gable covers no more than .055 of what this leaves open.
            shift = 0. if wide else (.055, -.045, .02, -.03, .04)[j % 5]; x = x_min+shift
            while x < x_max+shift-.02:
                w = q.uniform(*kind.wide)
                if x_max+shift-x-w < kind.wide[0]*.8: w = x_max+shift-x
                a, b = x, x+w; x += w; low = z_lo+(q.random()*kind.ragged if z_lo < C/2+eave-.01 or not shut else 0.); t_lo = DECK+kind.butt*q.uniform(.82, 1.12); t_hi = DECK+kind.thin; lean = q.normal(0, .0025); value = q.random(); uv = skin(q, kind); top = lambda P: line(P[:, 1])+t_hi+(t_lo-t_hi)*(P[:, 1]-z_hi)/(z_lo-z_hi)+lean*(P[:, 0]-(a+b)/2)/w*2
                for poly in polys:
                    # Where a roof goes on beside this cell its pieces reach over by the same bit.
                    own = poly.copy()
                    for side in goes_on: own[np.abs(poly[:, 0]-side) < 1e-4, 0] += shift
                    piece = clipped(own, 0, a+kind.gap/2, False); piece = clipped(piece, 0, b-kind.gap/2, True) if piece is not None else None; piece = clipped(piece, 1, z_cut, False) if piece is not None else None; piece = clipped(piece, 1, low, True) if piece is not None else None
                    if piece is None: continue
                    n = len(piece); y = top(piece); P = np.column_stack([piece[:, 0], y, piece[:, 1]]); N = np.tile(unit(up+V(0, 0, (t_lo-t_hi)/(z_lo-z_hi)*-.6)), (n, 1)); col = lambda c: np.tile([value, 0, 1, 1.], (c, 1)); m.add(P, N, uv(np.column_stack([piece[:, 1]*L, piece[:, 0]-a])), wound(P, N, np.array([(0, h, h+1) for h in range(1, n-1)])), col(n))
                    for h in range(n):
                        g, f = P[h], P[(h+1) % n]; is_butt = abs(g[2]-low) < 1e-4 and abs(f[2]-low) < 1e-4; is_side = any(abs(g[0]-s) < 1e-4 and abs(f[0]-s) < 1e-4 for s in (a+kind.gap/2, b-kind.gap/2)+((x_min, x_max) if wide else ()))
                        if not is_butt and not is_side: continue
                        foot = [V(o[0], line(o[2])+DECK*.6, o[2]) for o in (g, f)]; Q = np.array([g, f, foot[1], foot[0]]); out = V(0, 0, 1) if is_butt else V(np.sign(g[0]-(a+b)/2), 0, 0); N = np.tile(out, (4, 1)); m.add(Q, N, uv(np.column_stack([Q[:, 2]*L+(Q[:, 1]-g[1])*1.0, Q[:, 0]-a]) if is_butt else np.column_stack([Q[:, 2]*L, Q[:, 1]-g[1]])), wound(Q, N, np.array([(0, 1, 2), (0, 2, 3)])), col(4))
        # The boards under it, seen from the room.
        n_boards = 12; high = C/n_boards; z = C/2+eave; rows = [C/2+eave]+[C/2+eave-.0-(h+1)*(eave/2) for h in range(2)]+[C/2-h*high for h in range(1, n_boards+1)]
        for z1, z0 in zip(rows[:-1], rows[1:]):
            row = bb.ROWS[bb.FRESH[q.integers(len(bb.FRESH))]]; u0 = q.random(); value = q.random(); dip = -q.random()*.003
            for poly in polys:
                # Seen from below each lies a little over the next, so that no light comes through.
                for y, nn, over in ((dip, -up, -.005), (DECK*.9, up, .0015)):
                    piece = clipped(poly, 1, z0+over, False); piece = clipped(piece, 1, z1-over, True) if piece is not None else None
                    if piece is None: continue
                    P = np.column_stack([piece[:, 0], line(piece[:, 1])+y, piece[:, 1]]); N = np.tile(nn, (len(P), 1)); d.add(P, N, np.column_stack([u0+P[:, 0]/PLANK, row[0]+(row[1]-row[0])*np.clip((P[:, 2]-z0)/(z1-z0)*.94+.03, 0, 1)]), wound(P, N, np.array([(0, h, h+1) for h in range(1, len(P)-1)])), np.tile([value, .55, 1, 1.], (len(P), 1)))
        # A board closes the eave.
        if shut:
            for a, b in across(polys, C/2+eave-.012, 1):
                if b-a > .05: f = numbered(board(q, (b-a-.002, .105, .024), ((a+b)/2, line(C/2+eave-.012)-.022, C/2+eave-.012), 0, .004), .0); tm = merge(tm, f) if tm.k else f
        if not wide:
            size = (.07, .10) if kind is SHINGLE else (.09, .13)
            for x in (-.8, 0.001, .8):
                for a, b in across(polys, x, 0):
                    b = min(b, C/2+eave-.03)
                    if b-a > .15: r = numbered(board(q, (size[0], size[1], (b-a)*L-.02), (x, line((a+b)/2)-size[1]*.56*L, (a+b)/2), 2, .008, pitch, .5), .0); tm = merge(tm, r) if tm.k else r
        if m.k: add(tops, m, i)
        if d.k: add(deck, d, i)
        if tm.k: add(timber, tm, i)
    # Boards or stones along every ridge and hip.
    if wide and mask != SLOPE: tops = merge(tops, cap(q, kind, V(-wide*C/2-.012, S/2, 0), V(wide*C/2+.012, S/2, 0), *[unit(V(0, 1, s*k)) for s in (-1, 1)]))
    if not wide:
        for a in range(8):
            w = np.array([np.sin(a*np.pi/4), -np.cos(a*np.pi/4)]); far = np.array([round(w[0]/.7), round(w[1]/.7)]).clip(-1, 1).astype(float); mid = far*.5; side = np.array([-far[1], far[0]])*.02
            if lift(mask, *mid) < (lift(mask, *(mid+side))+lift(mask, *(mid-side)))/2+1e-4: continue
            end = far*(1+(e if far.all() and lift(mask, *far) <= 1e-6 else 0)); A = V(0, lift(mask, 0, 0)*S, 0); B = V(end[0]*C/2, lift(mask, *end)*S, end[1]*C/2); ns = []
            for s in (1, -1):
                at = mid+side*s*4; h = .01; gx = (lift(mask, at[0]+h, at[1])-lift(mask, at[0]-h, at[1]))/(2*h)*S/(C/2); gz = (lift(mask, at[0], at[1]+h)-lift(mask, at[0], at[1]-h))/(2*h)*S/(C/2); ns.append(unit(V(-gx, 1, -gz)))
            tops = merge(tops, cap(q, kind, A, B, *ns))
    return tops, deck, timber


def cap(q, kind, A, B, *normals_):
    """Two rows of boards or stones that lean on each other along a ridge."""
    m = Mesh(); along = unit(B-A); long = np.linalg.norm(B-A); count = max(round(long/kind.cap_long), 1); under = DECK+kind.butt*.86
    mean = unit(sum(normals_)) if len(normals_) > 1 else V(0, 1, 0)
    for n in normals_:
        w = unit(np.cross(along, n)); others = [o for o in normals_ if o is not n]; away = n-others[0] if others else V(0, 0, 1); w = w if w@away > 0 else -w
        for h in range(count):
            a, b = A+along*long*h/count, A+along*(long*(h+1)/count-kind.gap*(h+1 < count)); lift_ = under/max(n[1], .3)*V(0, 1, 0)*1.0+n*q.uniform(0, .004); wide_ = kind.cap*q.uniform(.94, 1.06); thick = kind.cap_thick*q.uniform(.9, 1.15); rise = mean*thick/max(mean@n, .4)
            ring_ = lambda p: [p+lift_, p+lift_+w*wide_, p+lift_+w*wide_+n*thick, p+lift_+rise]
            m = merge(m, bar(ring_(a), ring_(b), skin(q, kind), .25+.75*q.random())) if m.k else bar(ring_(a), ring_(b), skin(q, kind), .25+.75*q.random())
    return m


def half_cap(q, kind, x0, x1):
    """The ridge between two cells: each side brings its half, and closes its own back."""
    S = bb.S; m = cap(q, kind, V(x0, S, -C/2), V(x1, S, -C/2), unit(V(0, 1, S/C))); y = S+DECK+kind.butt; P = V(*[(x0, y, -C/2), (x1, y, -C/2), (x1, S-.03, -C/2), (x0, S-.03, -C/2)]); N = np.tile([0, 0, -1.], (4, 1)); uv = skin(q, kind); m.add(P, N, uv(np.column_stack([P[:, 0], P[:, 1]-S])), wound(P, N, np.array([(0, 1, 2), (0, 2, 3)])), np.tile([0, 0, 1, 1.], (4, 1))); return m


def verge(q, kind):
    """What stands out beyond a gable: a strip of roof with a board along each side. The boards
    end below the thinnest part of each row. Any higher they would cast a spot of shadow on every one."""
    S = bb.S; k = S/C; L = np.hypot(1, k); half = .165; pitch = rot([1, 0, 0], np.arctan2(S, C)); tops, deck, timber = laid_strip(q, kind, half); long = (C+kind.eave)*L; mid = kind.eave/2; bars = [numbered(board(q, (.024, .15, long-.004), (s*(half-.012), (C/2-mid)*k+DECK+kind.thin-.006-.075*L, mid), 2, .005, pitch), 0.) for s in (-1, 1)]; return tops, deck, merge(timber, *bars) if timber.k else merge(*bars)


def laid_strip(q, kind, half):
    """The plain slope between two lines."""
    keep = bb.C; tops, deck, timber = laid(q, kind, SLOPE, wide=half/(C/2)); assert bb.C == keep; return tops, deck, timber


def slate():
    """Split stone is plainer than the ground the picture was taken of."""
    a = np.asarray(graded(tex("aerial_rocks_02/diffuse.jpg", 1024), (1, 1, 1), .25, 1.), float)/255; grey = a.mean((0, 1)); return Image.fromarray(((grey+(a-grey)*.42)*V(.86, .92, 1.0)*.80*255).clip(0, 255).astype(np.uint8))


def build():
    q = np.random.default_rng; b = Builder(); wood_nor = tex("raw_plank_wall/nor_gl.jpg", 1024); plank = tex("raw_plank_wall/diffuse.jpg", 1024)
    straw = np.asarray(graded(tex("thatch_roof_angled/diffuse.jpg", 1024), (1, 1, 1), 0., 1.), float)[..., 0]/255; straw = np.clip((straw-.10)*2.15, 0, 1)[..., None]; straw = Image.fromarray((np.clip(V(.10, .070, .035)+straw*V(.78, .60, .34), 0, 1)*255).astype(np.uint8))
    M = {"shingle": b.material("shingles", graded(plank, (.80, .69, .58), .55, .66), wood_nor, .88), "slab": b.material("slates", slate(), tex("aerial_rocks_02/nor_gl.jpg", 1024), .8),
         "plank": b.material("boards", graded(plank, (.80, .74, .66), .62, .80), wood_nor, .86), "beam": b.material("beams", graded(plank, (.66, .58, .50), .60, .62), wood_nor, .9),
         "pole": b.material("peeled_poles", graded(tex("bark_brown_02/diffuse.jpg", 512), (1.2, 1.0, .80), .45, 1.0), tex("bark_brown_02/nor_gl.jpg", 512), .85),
         "thatch": b.material("thatch", straw, tex("thatch_roof_angled/nor_gl.jpg", 1024), .95), "straw": b.material("straw", reed_picture(q(31)), rough=.9), "cord": b.material("cord", rough=.95, factor=(.30, .225, .115, 1))}
    P = lambda name, *parts: b.mesh(name, [prim(b, m, M[k], numbers=k in ("shingle", "slab", "plank", "beam")) for k, m in parts if m.k])
    for steep in (False, True):
        bb.S = 2.4 if steep else 1.2; first = "steep_" if steep else ""
        for kind, seed in ((SHINGLE, 600), (SLAB, 800)):
            name = first+kind.name; seed += 1000*steep; it = lambda parts: zip((kind.name, "plank", "beam"), parts)
            P(name, *it(laid(q(seed), kind, SLOPE)))
            for mask in roof_masks():
                if mask != SLOPE: P(name+"_%d" % mask, *it(laid(q(seed+mask), kind, mask)))
            P(name+"_side", *it(verge(q(seed+300), kind))); P(name+"_ridge", (kind.name, half_cap(q(seed+301), kind, -C/2, C/2))); P(name+"_ridge_end", (kind.name, half_cap(q(seed+302), kind, -.175, .175)))
            tops, deck, timber = laid(q(seed+303), kind, 5, wide=.165/(C/2)); k = bb.S/C; L = np.hypot(1, k); r = q(seed+304); long = (C/2+kind.eave)*L; mid = (C/2+kind.eave)/2
            bars = [numbered(board(r, (.024, .15, long-.004), (s*.153, (C/2-mid)*k-.03, z*mid), 2, .005, rot([1, 0, 0], z*np.arctan2(bb.S, C))), 0.) for s in (-1, 1) for z in (-1, 1)]; P(name+"_side_ridge", *it((tops, deck, merge(timber, *bars) if timber.k else merge(*bars))))
        if steep:
            parts = ("thatch", "straw", "beam", "pole", "cord"); thick = .24
            for mask in roof_masks()+[SLOPE]: P("steep_roof" if mask == SLOPE else "steep_roof_%d" % mask, *zip(parts, bb.roof(q(2600+mask), mask, thick=thick)))
            r = q(2900); P("steep_roof_side", ("thatch", bb.thatch(r, -.11, .11, thick=thick)), ("straw", bb.fringe(r, -.11, .11, thick=thick)))
            P("steep_roof_ridge", *zip(("thatch", "cord"), half_roll(-C/2, C/2, (-.9, -.3, .3, .9), thick=thick, sink=.075))); P("steep_roof_ridge_end", *zip(("thatch", "cord"), half_roll(-.12, .12, (0.,), thick=thick, sink=.075)))
            slab, loose, _, _, cords = bb.roof(q(2901), 5, thick=thick, wide=.11/1.2); P("steep_roof_side_ridge", ("thatch", slab), ("straw", loose), ("cord", cords))
    bb.S = 1.2; os.makedirs(OUT+"building", exist_ok=True); b.save(OUT+"building/roofs.glb")


if __name__ == "__main__": build()
