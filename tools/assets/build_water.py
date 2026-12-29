#!/usr/bin/env python3
"""Builds what holds clean water: assets/items/water.glb with the rain barrel, the well,
the waterskin and the bowl of clean water.

All shapes are our own. Wood, stone and bark come from the same scans as the tools and the
furniture; the leather is painted here.
"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from build_nature import Mesh, OUT, end_grain, graded, lump, merge, prim, rot, tex, unit
from build_crafted import V, broth, lathe, liquid, moved, rope, wound, wrap
from build_building import PLANK, ROWS, FRESH, board
from glb import Builder
q = np.random.default_rng

def ring(y, radius, wire, r, turns=2, sides=8):
    """A withy bent around the barrel, its ends tucked under."""
    a = np.linspace(0, 2*np.pi*turns, 40*turns); return Mesh().tube(np.stack([np.cos(a)*radius, y+(a/a[-1]-.5)*wire*2.1*(turns-1)+np.sin(a*3)*.0012, np.sin(a)*radius], 1), wire*(1+.08*np.sin(a*7+r.random()*6)), sides, (1, .35))

def stave(r, a0, a1, tall, outer, thick):
    """One curved board of a barrel. `outer` gives the radius at a height from 0 to 1."""
    ys = np.linspace(0, 1, 13); m = Mesh(); row = ROWS[FRESH[r.integers(len(FRESH))]]; u0 = r.random(); gap = .006/.36; a0, a1 = a0+gap*r.uniform(.2, .6), a1-gap*r.uniform(.2, .6); top = r.normal(0, .004); shade = r.normal(0, .0015)
    def sheet(angles, radius, facing):
        P, N, U = [], [], []
        for y in ys:
            for k, a in enumerate(angles):
                rr = radius(y); P.append([np.cos(a)*rr, y*(tall+top), np.sin(a)*rr]); N.append(facing(a)); U.append([u0+y*tall/PLANK, row[0]+(row[1]-row[0])*(.04+.92*k/(len(angles)-1))])
        n = len(angles); P, N, U = np.array(P), np.array(N), np.array(U); t = np.array([(i*n+j, i*n+j+1, (i+1)*n+j, i*n+j+1, (i+1)*n+j+1, (i+1)*n+j) for i in range(len(ys)-1) for j in range(n-1)]).reshape(-1, 3); m.add(P, N, U, wound(P, N, t))
    arc = np.linspace(a0, a1, 4); sheet(arc, lambda y: outer(y)+shade, lambda a: [np.cos(a), 0, np.sin(a)]); sheet(arc, lambda y: outer(y)-thick, lambda a: [-np.cos(a), 0, -np.sin(a)])
    for a, s in ((a0, -1), (a1, 1)):
        P, N, U = [], [], []
        for y in ys:
            for k in (0, 1): rr = outer(y)-thick*k+(shade if k == 0 else 0); P.append([np.cos(a)*rr, y*(tall+top), np.sin(a)*rr]); N.append([-np.sin(a)*s, 0, np.cos(a)*s]); U.append([u0+y*tall/PLANK, row[0]+(row[1]-row[0])*(.1+.2*k)])
        P, N, U = np.array(P), np.array(N), np.array(U); t = np.array([(2*i, 2*i+1, 2*i+2, 2*i+1, 2*i+3, 2*i+2) for i in range(len(ys)-1)]).reshape(-1, 3); m.add(P, N, U, wound(P, N, t))
    P = np.array([[np.cos(a)*rr, tall+top, np.sin(a)*rr] for rr in (outer(1.), outer(1.)-thick) for a in arc]); N = np.tile([0, 1., 0], (8, 1)); U = np.array([[u0+k*.02, row[0]+(row[1]-row[0])*(.1+.25*i)] for k in range(2) for i in range(4)]); t = np.array([(i, i+1, i+4, i+1, i+5, i+4) for i in range(3)]).reshape(-1, 3); return m.add(P, N, U, wound(P, N, t))

def leather():
    """Tanned hide: brown, darker in the folds, with the grain of skin."""
    r = q(83); n = sum(np.asarray(Image.fromarray((r.random((k, k))*255).astype(np.uint8)).resize((512, 512), Image.BICUBIC), float)/255*a for k, a in ((5, .45), (14, .30), (60, .15), (170, .10))); y, x = np.mgrid[0:512, 0:512]/512.; crease = np.abs(np.sin((x*3+n*1.3)*np.pi*2))**.35; c = V(.50, .315, .175)*(.55+.62*n[..., None])*(.80+.20*crease[..., None]); c *= 1-.22*np.clip((y[..., None]-.7)*3, 0, 1); return Image.fromarray((c*255).clip(0, 255).astype(np.uint8))

def skin(seed, full):
    """A bag of hide that hangs from its neck. Lying down when it is a thing on the ground."""
    r = q(seed); prof = [(0, 0), (.040, .003), (.072, .022), (.090, .058), (.092, .098), (.078, .140), (.052, .176), (.029, .200), (.021, .218), (.022, .232), (.028, .244), (.020, .245), (0, .240)]; bag = lathe(prof, 40, (2, 4.), .05, seed); p, n, u, t, c = bag.out(); h = p[:, 1]/.245; a = np.arctan2(p[:, 2], p[:, 0]); flat = .74 if full else .30; p[:, 2] *= flat+(1-flat)*np.clip((h-.72)/.2, 0, 1)
    if not full: p[:, 0] *= 1+.10*np.sin(h*np.pi)
    sink = (np.sin(a*5+h*7)*.0035+np.sin(a*9-h*13+seed)*.0022)*np.sin(np.clip(h, 0, 1)*np.pi)*(1.1 if full else 2.6); d = unit(p*[1, 0, 1]+1e-9); p += d*sink[:, None]; f = np.cross(p[t[:, 1]]-p[t[:, 0]], p[t[:, 2]]-p[t[:, 0]]); N = np.zeros_like(p); [np.add.at(N, t[:, k], f) for k in range(3)]; N = unit(N+1e-12); s = (N*n).sum(1, keepdims=True); N = np.where(s < 0, -N, N)
    m = 41; rows = len(prof); seam = np.arange(rows)*m; avg = unit(N[seam]+N[seam+m-1]); N[seam] = avg; N[seam+m-1] = avg; return Mesh().add(p, N, u, wound(p, N, t))

def build():
    rng = q(17); b = Builder(); wood_nor = tex("raw_plank_wall/nor_gl.jpg", 1024); plank = tex("raw_plank_wall/diffuse.jpg", 1024)
    boards = b.material("boards", graded(plank, (.80, .74, .66), .62, .80), wood_nor, .86); old = b.material("wet_boards", graded(plank, (.50, .44, .38), .60, .55), wood_nor, .7); bark = b.material("bark", graded(tex("pine_bark/diffuse.jpg", 512), (.92, .86, .82), .55, .85), tex("pine_bark/nor_gl.jpg", 512), .95)
    peeled = b.material("peeled_wood", graded(tex("bark_brown_02/diffuse.jpg", 512), (1.25, 1.02, .78), .45, 1.05), tex("bark_brown_02/nor_gl.jpg", 512), .82); end = b.material("cut_end", end_grain(rng), rough=.9); cord = b.material("cord", rough=.95, factor=(.30, .225, .115, 1)); rock = b.material("well_stone", graded(tex("aerial_rocks_02/diffuse.jpg", 1024), (.86, .85, .82), .35, .95), tex("aerial_rocks_02/nor_gl.jpg", 1024), .92)
    carved = b.material("carved_wood", graded(tex("raw_plank_wall/diffuse.jpg", 512).crop((0, 20, 512, 84)).resize((512, 512), Image.LANCZOS), (.80, .62, .44), .9, .72), None, .62); mud = b.material("wet_ground", graded(tex("forrest_ground_01/diffuse.jpg", 512), (.60, .54, .48), .5, .5), tex("forrest_ground_01/nor_gl.jpg", 512), .8)
    # ---- the barrel
    r = q(3); n = 17; tall = .92; outer = lambda y: .356+.034*(1-(2*y-1)**2); cut = np.cumsum(r.uniform(.85, 1.15, n)); cut = np.concatenate([[0], cut/cut[-1]*2*np.pi]); staves = merge(*[stave(r, cut[i], cut[i+1], tall, outer, .030) for i in range(n)])
    hoops = merge(*[ring(y*tall, outer(y)+.010, .0105, r) for y in (.10, .30, .70, .90)]); ties = merge(*[moved(wrap((0, 0, 0), .024, .036, 4, (0, 0, 1), .0036, .62), rot([0, 1, 0], -a), (np.cos(a)*(outer(y)+.010), y*tall, np.sin(a)*(outer(y)+.010))) for y, a in ((.10, .6), (.30, 2.9), (.70, 1.1), (.90, 4.4))])
    floor = Mesh().disc(V(0, .055, 0), [0, 1, 0], .345, 30); p, nn, u, t, c = floor.out(); floor = Mesh().add(p, nn, np.column_stack([p[:, 0]/PLANK, ROWS[3][0]+(ROWS[3][1]-ROWS[3][0])*(p[:, 2]/.345*.45+.5)]), t)
    b.mesh("rain_barrel", [prim(b, staves, boards), prim(b, floor, old), prim(b, hoops, bark), prim(b, ties, cord)])
    # ---- the well: a ring of field stones, two posts, a roller with a rope, and a small roof
    r = q(12); stones = Mesh(); y = 0.
    for lay in range(4):
        k = 13-(lay % 2); high = (.21, .19, .175, .13)[lay]
        for i in range(k):
            a = (i+.5*(lay % 2)+r.normal(0, .05))*2*np.pi/k; wide = 2*np.pi*.62/k*r.uniform(1.02, 1.16); pp, nn, uu, tt = lump(r, V(wide*.54, high*.60, r.uniform(.135, .155)), 9, .20, 16); turn = rot([0, 1, 0], np.pi/2-a+r.normal(0, .06))@rot([1, 0, 0], r.normal(0, .05)); rr = .62+r.normal(0, .010); stones.add(pp@turn.T+[np.cos(a)*rr, y+high*.5-.03, np.sin(a)*rr], nn@turn.T, np.column_stack([pp[:, 0]*1.5+pp[:, 1]*.35, pp[:, 1]*1.2+pp[:, 2]*1.5])+r.random(2), tt)
        y += high*.93
    bottom = Mesh().disc(V(0, .035, 0), [0, 1, 0], .56, 30); posts, ends = Mesh(), Mesh()
    for s in (-1, 1): path = [V(s*.80, -.25, 0), V(s*.795, .5, .006*s), V(s*.785, 1.1, -.004), V(s*.78, 1.80, 0)]; posts.tube(path, [.056, .054, .050, .046], 12, (1.4, .45)); ends.disc(path[-1], [0, 1, 0], .046, 12); fork = [V(s*.785, 1.34, 0), V(s*.785, 1.42, .075), V(s*.785, 1.52, .11)]; posts.tube(fork, [.026, .024, .020], 8, (.8, .4)); ends.disc(fork[-1], fork[-1]-fork[-2], .020, 8)
    roll = [V(-.92, 1.455, .062), V(0, 1.452, .064), V(.95, 1.455, .062)]; posts.tube(roll, [.042, .044, .042], 12, (1.2, .45)); ends.disc(roll[0], [-1, 0, 0], .042, 12).disc(roll[-1], [1, 0, 0], .042, 12); crank = [V(.93, 1.455, .062), V(.955, 1.60, .10), V(1.10, 1.61, .10)]; posts.tube([V(.93, 1.36, .035), crank[0], crank[1]], [.017]*3, 8, (.6, .3)); posts.tube([V(.93, 1.60, .10), V(1.12, 1.60, .10)], [.016, .016], 8, (.6, .3))
    line = merge(wrap((0, 1.452, .064), .050, .20, 9, (1, 0, 0), .0075), rope([(.02, 1.452, .114), (.02, 1.30, .112), (.02, 1.08, .085)], .0075), rope([(.02+.115*np.cos(a), .90+.20*np.sin(a), .085) for a in np.linspace(0, np.pi, 18)], .0065))
    pail = moved(lathe([(0, .002), (.085, 0), (.094, .008), (.108, .10), (.114, .19), (.103, .19), (.096, .10), (.082, .022), (0, .020)], 26, (3, 5), .012, 5), at=(.02, .72, .085)); band = merge(*[moved(ring(0, rad, .006, r, 1, 6), at=(.02, y0, .085)) for y0, rad in ((.755, .105), (.875, .116))])
    rq = q(21); lean = .66; roof = merge(*[board(rq, (1.92, .022, .155), (0, 1.985-.135*(i+.5)*np.sin(lean)*1.02+.012*i, s*(.135*(i+.5)*np.cos(lean)+.004)), 0, .004, rot([1, 0, 0], s*(lean-.03)), .4) for s in (-1, 1) for i in range(4)], board(rq, (1.96, .05, .07), (0, 2.005, 0), 0, .012, None, .6)); rafters = merge(*[board(rq, (.05, .06, .62), (x, 1.79, s*.215), 2, .008, rot([1, 0, 0], s*(lean-.03)), .5) for x in (-.78, .78) for s in (-1, 1)])
    b.mesh("well", [prim(b, stones, rock), prim(b, bottom, mud), prim(b, posts, peeled), prim(b, ends, end), prim(b, merge(pail), carved), prim(b, band, bark), prim(b, line, cord), prim(b, merge(roof, rafters), old)])
    # ---- the skin, lying on its side when it is put down
    hide = b.material("leather", leather(), rough=.62)
    for name, full in (("waterskin", False), ("waterskin_full", True)):
        thick = .092*(.74 if full else .30); lie = rot([1, 0, 0], np.pi/2-.06); down = lambda m: moved(m, lie, (0, thick+.004, -.115)); plug = lathe([(0, .228), (.0175, .230), (.019, .262), (.013, .272), (0, .273)], 14, (1, 5)); neck = wrap((0, .214, 0), .0225, .020, 5, (0, 1, 0), .0030); a = np.linspace(0, 1, 40); strap = rope(np.stack([.024+.150*np.sin(a*np.pi)**.8*(1-.25*a), .214-.200*np.sin(a*np.pi*.5)**1.4, -.012*np.ones(40)], 1), .0042)
        b.mesh(name, [prim(b, down(skin(4, full)), hide), prim(b, down(plug), carved), prim(b, merge(down(neck), down(strap)), cord)])
    # ---- the bowl
    out = [(.0, .0), (.030, .0), (.036, .003), (.055, .017), (.068, .036), (.074, .056), (.0755, .066)]; inn = [(.0755, .066), (.0735, .0685), (.0700, .0660), (.0670, .052), (.058, .032), (.042, .018), (.022, .012), (.0, .011)]; bowl = merge(lathe(out, 36, (2, 5), .018, 2), lathe(inn, 36, (2, 5), .018, 2)); b.mesh("bowl_clean_water", [prim(b, bowl, carved), prim(b, liquid(.0672, .053), b.material("clean_water", broth(9, (.16, .27, .31), (.36, .48, .50), .12), rough=.02))])
    b.save(OUT+"items/water.glb")

if __name__ == "__main__": build()
