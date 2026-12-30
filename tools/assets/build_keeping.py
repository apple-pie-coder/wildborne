#!/usr/bin/env python3
"""Everything for keeping animals: assets/items/keeping.glb with cut grass, hay, eggs, milk, cheese,
goat hair, dung, the halter, the saddlebags, the woollen cap, the trough, the nest and the gate.

All shapes are our own and most pictures are painted here; wood and bark come from the same scans
as the houses. Things lie on the ground at y 0. The gate turns around X 0, like the door.
"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from build_nature import Mesh, OUT, end_grain, graded, lump, merge, prim, rot, tex, unit
from build_crafted import HOLD, V, broth, lathe, liquid, moved, reed_picture, rope, wound, wrap
from build_building import PLANK, ROWS, block, board, pole
from build_shore import cloudy, line, turns
from build_water import ring, stave
from glb import Builder, normals
q = np.random.default_rng
C = 2.4

# ---- pictures ---------------------------------------------------------------------
def shell(seed, tone, spots, n=128):
    """An egg: matt, a little darker at the thick end, with fine speckles."""
    r = q(seed); y, x = np.mgrid[0:n, 0:n]/n; soft = cloudy(r, n, ((4, .6), (20, .4))); fine = cloudy(r, n, ((64, .5), (128, .5))); col = V(*tone)*(.86+.24*soft[..., None])*(1-.10*y[..., None]); return Image.fromarray(((col*(1-spots*np.clip((fine-.66)*7, 0, 1)[..., None])).clip(0, 1)*255).astype(np.uint8))

def rind(n=256):
    """Fresh cheese: pale, pressed by the cloth it hung in."""
    r = q(3); y, x = np.mgrid[0:n, 0:n]/n; soft = cloudy(r, n, ((5, .5), (26, .3), (90, .2))); cloth = .5+.5*np.sin(x*n*.55)*np.sin(y*n*.55); return Image.fromarray(((V(.86, .79, .62)*(.80+.26*soft[..., None])*(1-.10*cloth[..., None])).clip(0, 1)*255).astype(np.uint8))

def fleece(tone, seed, n=256, contrast=.55):
    """Hair in locks that all run one way."""
    r = q(seed); lock = np.asarray(Image.fromarray((r.random((6, 26))*255).astype(np.uint8)).resize((n, n), Image.BICUBIC), float)/255; hair = np.asarray(Image.fromarray((r.random((10, n))*255).astype(np.uint8)).resize((n, n), Image.BICUBIC), float)/255; return Image.fromarray(((V(*tone)*(1-contrast*.5+contrast*(.6*lock+.4*hair))[..., None]).clip(0, 1)*255).astype(np.uint8))

def knit(tone, band, n=256):
    """Rows of loops, with a darker band."""
    r = q(8); y, x = np.mgrid[0:n, 0:n]/n; a = (x*22) % 1-.5; v = (y*26+np.abs(a)*.9) % 1; loop = np.sin(v*np.pi)**.6*(1-1.1*np.abs(np.abs(a)-.25)); soft = cloudy(r, n, ((8, .5), (60, .5))); dark = np.clip(1-np.abs(y-.80)*14, 0, 1)+np.clip(1-np.abs(y-.62)*26, 0, 1); col = V(*tone)*(1-np.clip(dark, 0, 1))[..., None]+V(*band)*np.clip(dark, 0, 1)[..., None]; return Image.fromarray(((col*(.45+.62*loop[..., None])*(.82+.30*soft[..., None])).clip(0, 1)*255).astype(np.uint8))

def leather(n=256):
    r = q(5); soft = cloudy(r, n, ((8, .3), (32, .4), (90, .3))); return Image.fromarray(((V(.42, .25, .135)*(.60+.60*soft[..., None])).clip(0, 1)*255).astype(np.uint8))

# ---- shapes -----------------------------------------------------------------------
def egg(at, turn, size=.0225, rows=11, sides=14):
    """Blunt at one end. It lies on its side when it is not turned."""
    a = np.linspace(0, np.pi, rows); b = np.linspace(0, 2*np.pi, sides+1); lengthwise = np.cos(a)*size*1.30; wide = np.sin(a)*size*(1-.16*np.cos(a)); P = np.array([(l, w*np.cos(k), w*np.sin(k)) for l, w in zip(lengthwise, wide) for k in b]); U = np.array([(k/(2*np.pi), i/(rows-1)) for i in range(rows) for k in b]); m = sides+1
    t = np.array([(i*m+j, i*m+j+1, (i+1)*m+j) for i in range(rows-1) for j in range(sides)]+[(i*m+j+1, (i+1)*m+j+1, (i+1)*m+j) for i in range(rows-1) for j in range(sides)]); N = unit(P*V(.62, 1, 1)); return moved(Mesh().add(P, N, U, wound(P, N, t)), turn, at)

def straw(r, count, spread, long, thick, base, tilt=.25, wide=.0016, curve=.10):
    """Loose stalks around a middle. `base` is their height, `thick` how high they are heaped."""
    m = Mesh()
    for i in range(count):
        a = r.uniform(0, 2*np.pi); at = V(np.cos(a), 0, np.sin(a))*spread*np.sqrt(r.random()); d = V(np.cos(r.uniform(0, 6.3)), r.normal(0, tilt), np.sin(r.uniform(0, 6.3))); d = unit(d); L = long*r.uniform(.6, 1.1); up = base+thick*r.random()*(1-(np.linalg.norm(at)/max(spread, .001))**2*.75); side = unit(np.cross(d, V(0, 1, 0))); f = np.linspace(-.5, .5, 5)[:, None]
        path = at+V(0, up, 0)+d*L*f+side*L*curve*r.normal(0, 1)*(f*f*4-.5)*.5; path[:, 1] = np.maximum(path[:, 1], .003); m.tube(path, wide*r.uniform(.8, 1.5)*V(1, 1, 1, .9, .5), 4, (.5, .25))
    return m

def bundle(r, count, long, radius, wide, waist, droop=.0):
    """Stalks tied together in the middle, lying along X."""
    m = Mesh()
    for i in range(count):
        a = r.uniform(0, 2*np.pi); k = np.sqrt(r.random()); f = np.linspace(-.5, .5, 7); open_ = 1+(np.abs(f)*2)**1.6*r.uniform(.5, 1.35); y = np.sin(a)*k*radius*open_*waist; z = np.cos(a)*k*radius*open_; L = long*r.uniform(.78, 1.06); way = np.stack([f*L+r.normal(0, long*.03), y+radius*1.02-droop*(np.abs(f)*2)**2+r.normal(0, .002, 7), z+r.normal(0, .003, 7)], 1); way[:, 1] = np.maximum(way[:, 1], .004); m.tube(way, wide*r.uniform(.7, 1.3)*V(.8, 1, 1, 1, 1, .85, .35), 4, (.5, .25))
    return m

def half_trunk(r, long, radius, thick):
    """A trunk split and hollowed out: bark outside, clean wood inside."""
    xs = np.linspace(-.5, .5, 15)*long; a = np.linspace(-.02, np.pi+.02, 17); ph = r.uniform(0, 6.3, 3); bark, wood, rims = Mesh(), Mesh(), Mesh()
    girth = lambda x, k: radius*(1+.045*np.sin(k*3+ph[0]+x*1.6)+.03*np.sin(k*5+ph[1])+.025*np.sin(x*4+ph[2]))
    P = np.array([(x, -np.sin(k)*girth(x, k), np.cos(k)*girth(x, k)) for x in xs for k in a]); N = np.array([(0, -np.sin(k), np.cos(k)) for x in xs for k in a]); m = 17; t = np.array([(i*m+j, i*m+j+1, (i+1)*m+j) for i in range(14) for j in range(16)]+[(i*m+j+1, (i+1)*m+j+1, (i+1)*m+j) for i in range(14) for j in range(16)]); bark.add(P, N, np.array([(k/np.pi*1.5, x*1.3) for x in xs for k in a]), wound(P, N, t))
    inner = np.linspace(-.5, .5, 13)*(long-.22); deep = lambda x: np.clip((.5-np.abs(x)/(long-.22))*9, 0, 1)**.45; row = lambda u: ROWS[3][0]+(ROWS[3][1]-ROWS[3][0])*u
    P = np.array([(x, -np.sin(k)*(radius-thick)*deep(x), np.cos(k)*(radius-thick)*(.88+.12*deep(x))) for x in inner for k in a]); N = np.array([(-np.sign(x)*(1-deep(x)), np.sin(k)+.05, -np.cos(k)) for x in inner for k in a]); t = np.array([(i*m+j, i*m+j+1, (i+1)*m+j) for i in range(12) for j in range(16)]+[(i*m+j+1, (i+1)*m+j+1, (i+1)*m+j) for i in range(12) for j in range(16)]); wood.add(P, unit(N), np.array([(x/PLANK, row(k/np.pi)) for x in inner for k in a]), wound(P, unit(N), t))
    for s, k in ((1, 0.), (-1, np.pi)):  # The flat edge between bark and hollow, and both ends.
        P = np.array([p for x, xi in zip(xs, np.interp(np.arange(15), np.linspace(0, 14, 13), inner)) for p in ((x, .004, s*girth(x, k)), (xi, .004, s*(radius-thick)*(.88+.12*deep(xi))))]); N = np.tile(V(0, 1, 0), (30, 1)); t = np.array([(2*i, 2*i+1, 2*i+2) for i in range(14)]+[(2*i+1, 2*i+3, 2*i+2) for i in range(14)]); wood.add(P, N, np.column_stack([P[:, 0]/PLANK, row(np.tile([.05, .4], 15))]), wound(P, N, t))
    for s in (-1, 1):
        k_ = np.linspace(0, np.pi, 17); edge = np.array([(s*long/2, -np.sin(k)*girth(s*long/2, k), np.cos(k)*girth(s*long/2, k)) for k in k_]); P = np.concatenate([[(s*long/2, .004, 0)], edge]); N = np.tile(V(s, 0, 0), (18, 1)); rims.add(P, N, np.column_stack([P[:, 2]/radius*.5+.5, P[:, 1]/radius*.5+.5]), wound(P, N, np.array([(0, i, i+1) for i in range(1, 17)])))
        P = V((s*long/2, .004, -radius*.9), (s*long/2, .004, radius*.9), (s*(long-.22)/2, .004, -radius*.72), (s*(long-.22)/2, .004, radius*.72)); N = np.tile(V(0, 1, 0), (4, 1)); wood.add(P, N, np.column_stack([P[:, 2]/PLANK, row(P[:, 0]*0+.5+P[:, 0]*.1)]), wound(P, N, np.array([(0, 1, 2), (1, 3, 2)])))
    return bark, wood, rims


def build():
    b = Builder(); r = q(1); grass_ = np.asarray(reed_picture(q(6)), float); green = Image.fromarray((grass_*V(.52, .74, .30)).clip(0, 255).astype(np.uint8)); hay_ = Image.fromarray((grass_*V(.92, .86, .56)).clip(0, 255).astype(np.uint8)); plank = tex("raw_plank_wall/diffuse.jpg", 1024); wood_nor = tex("raw_plank_wall/nor_gl.jpg", 512)
    M = {"grass": b.material("cut_grass", green, rough=.85), "hay": b.material("hay", hay_, rough=.95), "cord": b.material("cord", rough=.95, factor=(.30, .225, .115, 1)), "egg": b.material("egg_shell", shell(1, (.80, .62, .46), .30), rough=.55), "baked": b.material("baked_egg", shell(2, (.52, .36, .24), .75), rough=.8), "white": b.material("egg_white", rough=.35, factor=(.86, .83, .74, 1)), "yolk": b.material("egg_yolk", rough=.45, factor=(.80, .40, .035, 1)),
         "cheese": b.material("cheese", rind(), rough=.6), "inside": b.material("cheese_inside", rough=.55, factor=(.88, .82, .66, 1)), "hair": b.material("goat_hair", fleece((.62, .56, .47), 11), rough=1.), "dung": b.material("dung", graded(tex("forrest_ground_01/diffuse.jpg", 256), (.62, .56, .40), .5, .42), rough=.95), "rope": b.material("halter_rope", rough=.95, factor=(.52, .41, .24, 1)),
         "leather": b.material("bag_leather", leather(), rough=.62), "strap": b.material("strap", rough=.7, factor=(.105, .055, .028, 1)), "knit": b.material("wool", knit((.60, .54, .45), (.27, .12, .08)), rough=1.), "bark": b.material("bark", graded(tex("pine_bark/diffuse.jpg", 512), (.92, .86, .82), .55, .85), tex("pine_bark/nor_gl.jpg", 512), .95), "boards": b.material("boards", graded(plank, (.80, .74, .66), .62, .80), wood_nor, .86), "peeled": b.material("peeled", graded(plank.crop((0, 372, 1024, 502)).rotate(90, expand=True).resize((256, 1024)), (.66, .60, .53), .45, .80), rough=.9), "end": b.material("cut_end", end_grain(r), rough=.9), "wicker": b.material("nest_twigs", graded(tex("bark_brown_02/diffuse.jpg", 256), (.95, .85, .70), .5, .75), rough=.95)}
    P = lambda name, *parts: b.mesh(name, [prim(b, m, M[k]) for k, m in parts])

    # ---- grass, fresh and dried
    r = q(21); P("cut_grass", ("grass", merge(bundle(r, 120, .44, .036, .0021, .8, .012))), ("cord", wrap((0, .037, 0), .039, .016, 3, (1, 0, 0), .0034, .82)))
    r = q(22); P("hay", ("hay", merge(bundle(r, 230, .50, .085, .0019, .82, .030), straw(r, 46, .20, .20, .10, .02, .5, .0015))), ("cord", merge(wrap((-.055, .086, 0), .092, .014, 2, (1, 0, 0), .0042, .84), wrap((.055, .086, 0), .092, .014, 2, (1, 0, 0), .0042, .84))))

    # ---- eggs, raw and baked in the embers
    lie = lambda a, t=.0: rot([0, 1, 0], a)@rot([0, 0, 1], t); P("egg", ("egg", merge(egg((-.026, .0205, .004), lie(.5, .1)), egg((.024, .0205, .020), lie(2.2, -.1)), egg((.006, .0205, -.028), lie(4.0, .12)))))
    half = Mesh(); p, n, u, t, c = egg((0, 0, 0), np.eye(3), .0205).out(); keep = np.array([i for i in t.reshape(-1, 3) if (p[i][:, 1] < .0005).all()]); half.add(p, n, u, keep); face = Mesh().disc(V(0, 0, 0), [0, 1, 0], .0200, 18); fp, fn, fu, ft, fc = face.out(); fp = fp*V(1.28, 1, 1); face = Mesh().add(fp, fn, fu, ft); yolk = lump(q(4), V(.0105, .0045, .0105), 9, .04, 8)
    where = lambda m: moved(m, rot([0, 1, 0], .5)@rot([0, 0, 1], .12), (.036, .021, .020)); P("baked_egg", ("baked", merge(egg((-.026, .0205, -.006), lie(.9, .1)), where(half))), ("white", where(face)), ("yolk", where(moved(Mesh().add(*yolk[:4]), at=(-.003, .001, 0)))))

    # ---- milk in a bowl like the one that is carved, and cheese
    outer = [(.0, .004), (.035, .0), (.050, .004), (.075, .022), (.092, .052), (.097, .068)]; inner = [(.090, .068), (.086, .052), (.069, .027), (.045, .012), (.0, .010)]; bowl = lathe(outer+inner, 30, (1.2, 2.)); p, n, u, t, c = bowl.out(); bowl = Mesh().add(p, n, np.column_stack([u[:, 0]*.5, ROWS[3][0]+(ROWS[3][1]-ROWS[3][0])*(u[:, 1]*3 % 1)]), t); milk = b.material("milk", broth(9, (.80, .77, .70), (.93, .91, .86)), rough=.18)
    b.mesh("bowl_milk", [prim(b, bowl, M["boards"]), prim(b, liquid(.0865, .053), milk)])
    # A round cheese with a slice cut out and laid beside it.
    def round_cheese(a0, a1, R=.075, H=.046):
        a = np.linspace(a0, a1, 26); prof = [(0, H), (R*.80, H), (R*.95, H*.90), (R, H*.70), (R, H*.30), (R*.95, H*.10), (R*.82, 0), (0, 0)]; rim, cut = Mesh(), Mesh(); P_ = np.array([(k*np.cos(x), y, k*np.sin(x)) for k, y in prof for x in a]); N = np.array([(np.cos(x)*(k > .001)*(1 if .05 < y/H < .95 else .35), 1. if y/H > .85 else (-1. if y/H < .15 else (y/H-.5)), np.sin(x)*(k > .001)*(1 if .05 < y/H < .95 else .35)) for k, y in prof for x in a]); m = 26; t = np.array([(i*m+j, i*m+j+1, (i+1)*m+j) for i in range(7) for j in range(25)]+[(i*m+j+1, (i+1)*m+j+1, (i+1)*m+j) for i in range(7) for j in range(25)]); rim.add(P_, unit(N), np.column_stack([P_[:, 0]*5+.5, P_[:, 2]*5+P_[:, 1]*5]), wound(P_, unit(N), t))
        for x, s in ((a0, 1), (a1, -1)): P_ = np.array([(k*np.cos(x), y, k*np.sin(x)) for k, y in prof]); N = np.tile(V(np.sin(x)*s, 0, -np.cos(x)*s), (8, 1)); cut.add(P_, N, np.array(prof)*8, wound(P_, N, np.array([(0, i, i+1) for i in range(1, 7)])))
        return rim, cut
    whole, cut = round_cheese(.9, 2*np.pi); piece, cut2 = round_cheese(0, .8); shift = rot([0, 1, 0], .25); P("cheese", ("cheese", merge(moved(whole, at=(-.012, 0, 0)), moved(piece, shift, (.032, 0, .010)))), ("inside", merge(moved(cut, at=(-.012, 0, 0)), moved(cut2, shift, (.032, 0, .010)))))

    # ---- goat hair in locks, and dung
    r = q(31); locks = Mesh()
    for i in range(46):
        a = r.uniform(0, 6.3); at = V(np.cos(a), 0, np.sin(a))*.070*np.sqrt(r.random()); d = unit(V(np.cos(a+r.normal(0, .8)), r.normal(0, .2), np.sin(a+r.normal(0, .8)))); f = np.linspace(-.5, .5, 8); L = r.uniform(.09, .15); side = unit(np.cross(d, V(0, 1, 0))); way = at+V(0, .018+.045*r.random()*(1-np.linalg.norm(at)/.09), 0)+np.outer(f*L, d)+np.outer(np.sin(f*9+a)*.012, side)+np.outer(np.cos(f*11+a)*.005, V(0, 1, 0)); way[:, 1] = np.maximum(way[:, 1], .008); locks.tube(way, .0105*r.uniform(.7, 1.2)*V(.35, .8, 1, 1.05, 1, .85, .6, .15), 7, (.25, .7))
    P("goat_hair", ("hair", locks)); r = q(32); drops = Mesh()
    for i in range(9): g = lump(r, V(.040, .026, .036)*r.uniform(.75, 1.15), 11, .16, 9); at = V(np.cos(i*2.4)*.030*np.sqrt(i), .022+.020*(i < 3), np.sin(i*2.4)*.030*np.sqrt(i)); drops.add(g[0]+at, g[1], g[2]*.5, g[3])
    P("dung", ("dung", merge(drops, straw(r, 9, .06, .06, .05, .015, .6, .0012))))

    # ---- the halter, laid out in loops, and the bags
    a = np.linspace(0, 2*np.pi, 40); nose = np.stack([np.cos(a)*.105, .012+.004*np.sin(a*3), np.sin(a)*.085], 1); crown = np.stack([np.cos(a)*.150+.06, .013+.004*np.cos(a*2), np.sin(a)*.115+.02], 1); s = np.linspace(0, 1, 50); lead = np.stack([-.105-.16*s+.05*np.sin(s*9), .012+.010*np.sin(s*20)**2, .02+.13*np.sin(s*8)], 1)
    P("halter", ("rope", merge(rope(nose, .0062), rope(crown, .0062), rope(lead, .0062), *[wrap(c, .0125, .026, 4, ax, .0036) for c, ax in (((.105, .014, 0), (0, 0, 1)), ((-.09, .014, .02), (0, 0, 1)), ((.0, .014, .083), (1, 0, 0)))])))
    def pillow(c, size, power=.42, top=1.):
        N_, K = 14, 26; e = lambda t: np.sign(t)*np.abs(t)**power; a_ = np.linspace(-np.pi/2, np.pi/2, N_+1); k = np.linspace(0, 2*np.pi, K+1); P_ = np.array([(e(np.cos(i))*e(np.cos(j))*size[0], e(np.sin(i))*size[1]*(top if i > 0 else 1), e(np.cos(i))*e(np.sin(j))*size[2]) for i in a_ for j in k]); m = K+1; t = np.array([(i*m+j, i*m+j+1, (i+1)*m+j) for i in range(N_) for j in range(K)]+[(i*m+j+1, (i+1)*m+j+1, (i+1)*m+j) for i in range(N_) for j in range(K)]); N = unit(P_/V(*size)**2); return Mesh().add(P_+V(*c), N, np.array([(j/(2*np.pi)*2, i/np.pi) for i in a_ for j in k]), wound(P_, N, t))
    bags, straps = None, []
    for s_ in (-1, 1):
        c = V(s_*.155, .115, 0); bags = merge(*([bags] if bags else []), pillow(c, (.125, .115, .085)), pillow(c+V(0, .075, .004), (.131, .052, .090), .5))
        for x in (-.055, .055): straps.append(line([c+V(x, .080, .094), c+V(x, .020, .098), c+V(x, -.030, .093)], .0085)); straps.append(line([c+V(x-.014, .000, .098), c+V(x, -.004, .104), c+V(x+.014, .000, .098)], .0085))
    straps += [line([(-.15, .215, z), (-.06, .250, z), (.06, .250, z), (.15, .215, z)], .011) for z in (-.045, .045)]; P("saddlebags", ("leather", bags), ("strap", merge(*straps)))

    # ---- a knitted cap: worn on the head, whose top is at the origin's height plus a little
    prof = [(.118, -.018), (.123, -.010), (.124, .010), (.121, .032), (.117, .034), (.117, .060), (.108, .092), (.086, .121), (.050, .141), (.018, .148), (0, .149)]; cap = lathe(prof, 32, (3, 4.), .012, 3); p, n, u, t, c = cap.out(); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.array(prof), axis=0), axis=1))]); v_ = np.repeat(1-L/L[-1], 33); cap = Mesh().add(p*V(.90, 1, 1.02), n, np.column_stack([u[:, 0], v_]), t); under = lathe([(.114, -.016), (.113, .05), (.085, .110), (0, .136)], 24, (3, 1.)); p, n, u, t, c = under.out(); under = Mesh().add(p*V(.90, 1, 1.02), -n, u, t[:, ::-1]); tuft = Mesh(); r = q(41)
    for i in range(34): d = unit(r.normal(0, 1, 3)+V(0, .35, 0)); tuft.tube([V(0, .160, 0)+d*.004, V(0, .160, 0)+d*.017, V(0, .160, 0)+d*.030+r.normal(0, .002, 3)], [.004, .0042, .002], 5, (.2, .4))
    P("wool_cap", ("knit", merge(cap, under)), ("hair", tuft))

    # ---- the trough: a hollowed trunk on two pairs of crossed poles, and what is in it
    r = q(51); bark, wood, ends = half_trunk(r, 1.70, .235, .045); at = V(0, .52, 0); legs = []
    for x in (-.58, .58):
        for s_ in (-1, 1): legs.append(pole(r, (x+s_*.035, -.06, s_*.30), (x+s_*.035, .60, -s_*.315), .036, .006, 9))
    bind = merge(*[merge(turns((x, .235, 0), .056, .06, 4, (1, 0, 0))) for x in (-.58, .58)]); P("trough", ("bark", merge(moved(bark, at=at), *[m for m, _ in legs])), ("boards", moved(wood, at=at)), ("end", merge(moved(ends, at=at), *[e for _, e in legs])), ("cord", bind))
    r = q(52); feed = straw(r, 170, .30, .24, .085, -.02, .35, .0021); p, n, u, t, c = feed.out(); feed = Mesh().add(p*V(2.1, 1, .50)+V(-.30, .435, 0), n, u, t); P("trough_feed", ("hay", feed))

    # ---- the nest: twigs laid in a ring, straw in the hollow, and eggs in it
    r = q(61); twigs = Mesh()
    for i in range(96):
        a = r.uniform(0, 6.3); k = .215+r.normal(0, .020); y = .018+.085*r.random()*(1-abs(k-.215)*12); span = r.uniform(.5, 1.0); f = np.linspace(-.5, .5, 7); way = np.stack([np.cos(a+f*span)*(k+f*.05*r.normal()), y+f*.03*r.normal(), np.sin(a+f*span)*(k+f*.05*r.normal())], 1); way[:, 1] = np.maximum(way[:, 1], .006); twigs.tube(way, .0052*r.uniform(.6, 1.2)*V(.6, .9, 1, 1, 1, .85, .4), 5, (.4, .3))
    p, n, u, t, c = straw(r, 210, .185, .15, .050, .012, .22, .0020).out(); p[:, 1] += .060*(np.linalg.norm(p[:, [0, 2]], axis=1)/.2)**2; P("nest", ("wicker", twigs), ("hay", Mesh().add(p, n, u, t)))
    P("nest_eggs", ("egg", merge(*[egg((np.cos(i*2.1)*.040, .066+.004*(i % 2), np.sin(i*2.1)*.040), lie(i*1.9, .15), .0240) for i in range(4)])))

    # ---- the gate: a leaf of poles that turns around X 0, as wide as the gap between two posts
    r = q(71); W = C-.22; rails = [pole(r, (.03, y, 0), (W, y+r.normal(0, .006), 0), .036, .008, 10) for y in (.24, .60, .98)]; stiles = [pole(r, (x, .12, .052), (x, 1.10, .052), .036, .005, 10) for x in (.10, W-.09)]; brace = pole(r, (.14, .22, .052), (W-.14, .99, .052), .031, .008, 9); ties = merge(*[turns((x, y, .026), .050, .045, 3, (0, 1, 0)) for x in (.10, W-.09) for y in (.24, .60, .98)], turns((W*.52, .60, .026), .046, .040, 3, (1, 0, 0)))
    loop = lambda x: merge(*[line(np.stack([x+np.cos(a)*.085-.06*(x > 1)*0, np.full(40, y)+a*.0025, np.sin(a)*.085], 1), .0080) for y in (.92,)]); parts = rails+stiles+[brace]
    P("gate", ("peeled", merge(*[m for m, _ in parts])), ("end", merge(*[e for _, e in parts])), ("cord", merge(ties, *[turns((-.055, y, 0), .083, .05, 3, (0, 1, 0)) for y in (.30, .92)])))
    b.save(OUT+"items/keeping.glb"); print("keeping", os.path.getsize(OUT+"items/keeping.glb")//1024, "KB")

if __name__ == "__main__": build()
