#!/usr/bin/env python3
"""Builds what hunting and fishing need: assets/items/hunt.glb and the marks animals leave,
assets/nature/tracks.png. All shapes and pictures are our own; wood and stone come from the
textures in sources.json.
"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from build_crafted import HOLD, V, cross_lash, handle, knapped, lathe, moved, reed_picture, rope, wound, wrap
from build_nature import Mesh, OUT, end_grain, graded, lump, merge, prim, rot, tex, unit
from glb import Builder, normals
TAU = 2*np.pi
TOP = -.75  # A spear is held below its middle.

def cloud(rng, k, n=512): return np.asarray(Image.fromarray((rng.random((k, k))*255).astype(np.uint8)).resize((n, n), Image.BICUBIC), float)/255
def picture(a): return Image.fromarray((np.clip(a, 0, 1)*255).astype(np.uint8))

def flesh(rng, lean, dark, fat, share):
    """Muscle: long fibres, darker between the bundles, with pale fat along some seams."""
    y, x = np.mgrid[0:512, 0:512]/512; bend = cloud(rng, 5)*.22+cloud(rng, 11)*.07; f = np.sin((y+bend)*TAU*34+cloud(rng, 40)*3)*.5+.5; seam = np.abs(np.sin((y+bend*1.6)*TAU*3.2+cloud(rng, 7)*4)); vein = np.clip((share-seam)/share, 0, 1)*np.clip(cloud(rng, 9)*2.4-.7, 0, 1); a = V(*dark)+(V(*lean)-V(*dark))*(.35+.4*f+.5*(cloud(rng, 18)-.5))[..., None]; return picture(a+(V(*fat)-a)*(vein*.85)[..., None])

def cut(seed, size, bone=True):
    """A piece of meat with the end of the bone in it."""
    r = np.random.default_rng(seed); p, n, u, t = lump(r, V(1, .40, .70)*size, 22, .34, 12); m = Mesh().add(p+[0, size*.40, 0], n, np.stack([p[:, 0]*5.5+p[:, 1]*2, p[:, 2]*5.5], 1), t); b = Mesh()
    if bone: b.tube([V(size*.55, size*.42, 0), V(size*1.08, size*.46, .004), V(size*1.22, size*.47, .006)], [size*.10, size*.085, size*.105], 14, (1, 1)).disc(V(size*1.22, size*.47, .006), [1, .02, 0], size*.105, 14)
    return m, b

def long_bone(length, r, seed):
    q = np.random.default_rng(seed); x = np.linspace(-.5, .5, 15); swell = .62+.85*np.abs(x*2)**5; path = np.stack([x*length, .012*length*np.sin(x*4), 0*x], 1); m = Mesh().tube(path, r*swell, 14, (1, 2))
    for s in (-1, 1):
        for k in (-1, 1): p, n, u, t = lump(q, V(1.05, .95, .85)*r*1.05, 9, .10, 6); m.add(p+[s*length*.5, 0, k*r*.62], n, u, t)
    return m

def feather(length, width, bend, seed):
    q = np.random.default_rng(seed); n = 22; x = np.linspace(0, 1, n); rib = np.stack([x*length, bend*x**2*length+.004, 0*x], 1); shaft = Mesh().tube(rib, .0017*(1-.75*x), 5, (.2, .4)); vane = Mesh()
    w = width*np.sin(np.clip((x-.16)/.84, 0, 1)**.62*np.pi*.94)**.75*(x > .16)
    for s in (-1, 1): edge = rib+np.stack([-.18*w, -.10*w, s*w*(1+.03*q.normal(0, 1, n))], 1); P = np.concatenate([rib+[0, .0004, 0], edge]); t = np.array([(i, i+1, n+i, i+1, n+i+1, n+i) for i in range(n-1)]).reshape(-1, 3); N = np.tile([0, 1., 0], (len(P), 1)); vane.add(P, N, np.stack([np.tile(x, 2), np.concatenate([np.full(n, .5), .5+s*.48*np.ones(n)])], 1), wound(P, N, t))
    return shaft, vane

def fish(length, rows=26, sides=16):
    """Head towards +X. Colours run along the body in u and around it in v."""
    x = np.linspace(0, 1, rows); h = length*.115*np.interp(x, [0, .04, .15, .35, .6, .82, .92, 1], [.10, .34, .72, 1, .93, .5, .33, .30]); P, N, U = [], [], []; a = np.linspace(0, TAU, sides+1); m = Mesh()
    for i in range(rows):
        for ang in a: P.append(((.5-x[i])*length, np.sin(ang)*h[i], np.cos(ang)*h[i]*.55)); N.append((0, np.sin(ang)*.55, np.cos(ang))); U.append((x[i]*.8, ang/TAU))
    k = sides+1; t = np.array([(i*k+j, i*k+j+1, (i+1)*k+j, i*k+j+1, (i+1)*k+j+1, (i+1)*k+j) for i in range(rows-1) for j in range(sides)]).reshape(-1, 3); m.add(np.array(P), unit(np.array(N)), np.array(U), wound(np.array(P), np.array(N), t)); f = Mesh()
    def fin(pts):
        P = np.array([(q[0]*length, q[1]*length, 0) for q in pts]); T = np.array([(0, i, i+1) for i in range(1, len(P)-1)]); f.add(P, np.tile([0, 0, 1.], (len(P), 1)), np.stack([.84+.14*np.linspace(0, 1, len(P)), .1+.8*np.linspace(0, 1, len(P))], 1), T)
    fin([(-.47, 0), (-.63, .115), (-.60, .02), (-.60, -.02), (-.63, -.115)]); fin([(-.24, .06), (-.28, .13), (-.38, .125), (-.36, .055)]); fin([(-.24, -.055), (-.29, -.12), (-.37, -.115), (-.36, -.05)]); fin([(-.0, -.10), (-.05, -.155), (-.10, -.15), (-.08, -.10)]); return m, f

def scales(rng, back, side, belly, spots):
    v, u = np.mgrid[0:256, 0:512]; v, u = v/256, u/512; up = np.sin(v*TAU); a = np.where(up[..., None] > 0, V(*side)+(V(*back)-V(*side))*np.clip(up, 0, 1)[..., None]**.8, V(*side)+(V(*belly)-V(*side))*np.clip(-up*1.6, 0, 1)[..., None]); c = np.asarray(Image.fromarray((rng.random((26, 52))*255).astype(np.uint8)).resize((512, 256), Image.BICUBIC), float)/255
    a = a+(V(*spots)-a)*(np.clip((c-.62)*9, 0, 1)*np.clip(1-abs(up)*.9, 0, 1)*.75*(u < .82))[..., None]; a = a*(1+.10*np.sin(u*TAU*85+np.floor(v*46)*np.pi)*np.sin(v*TAU*46))[..., None]; a = np.where((u > .83)[..., None], V(*back)*1.3*(.7+.4*np.sin(v*TAU*12)**2)[..., None], a); eye = np.minimum(np.hypot((u-.075)*2.0, (v-.055)*1.0), np.hypot((u-.075)*2.0, (v-.445)*1.0)); a = np.where((eye < .030)[..., None], V(.55, .46, .16), a); a = np.where((eye < .017)[..., None], V(.01, .01, .01), a); return picture(a)

def pelt(rng, w, d, thick=.018, legs=.16):
    """A flat fur with its four corners drawn out."""
    a = np.linspace(0, TAU, 73); c, s = np.cos(a), np.sin(a); r = 1/np.maximum(np.abs(c), np.abs(s))**.55*(1+legs*np.exp(-((np.abs(np.abs(np.sin(2*a))-1))/.10)**1)*.9)*(1+.03*np.sin(a*9+1)+.02*np.sin(a*17)); rings = np.linspace(0, 1, 9); P, N, U = [], [], []
    for q in rings:
        for i in range(73): x, z = c[i]*r[i]*q*w*.5, s[i]*r[i]*q*d*.5; P.append((x, thick*(1-q**6)+.006*np.sin(x*9+z*7), z)); N.append((c[i]*q**8, 1, s[i]*q**8)); U.append((x*1.1+.5, z*1.1+.5))
    t = np.array([(i*73+j, i*73+j+1, (i+1)*73+j, i*73+j+1, (i+1)*73+j+1, (i+1)*73+j) for i in range(8) for j in range(72)]).reshape(-1, 3); return Mesh().add(np.array(P), unit(np.array(N)), np.array(U), wound(np.array(P), np.array(N), t))

def furred(colour, rng):
    """Hair at the scale of one's hand."""
    base = V(*colour)*(1+.22*(cloud(rng, 4)-.5))[..., None]; n = rng.random((512, 512)); hair = sum(np.asarray(Image.fromarray((np.roll(n, k*37, 0)*255).astype(np.uint8)).resize((512, 512*7), Image.BICUBIC).crop((0, k*300, 512, k*300+512)), float)/255 for k in range(4))/4; hair = (hair-hair.mean())/hair.std(); return picture(base*(1+.20*hair[..., None])*(1+.25*(cloud(rng, 9)-.5))[..., None])

def tracks():
    """Four marks side by side: cloven hoof, paw, hare, blood. Alpha is how deep they are."""
    n = 256; k = 4; rng = np.random.default_rng(4); out = Image.new("RGBA", (n*4, n)); S = n*k
    def mark(shapes, blur, colour):
        im = Image.new("L", (S, S)); d = ImageDraw.Draw(im)
        for s in shapes: d.polygon([(S*(.5+x), S*(.5-y)) for x, y in s], fill=255)
        im = im.resize((n, n), Image.LANCZOS).filter(ImageFilter.GaussianBlur(blur)); a = np.asarray(im, float)/255*(.72+.5*(cloud(rng, 24, n)-.5)); return Image.fromarray(np.dstack([np.full((n, n, 3), np.array(colour)), np.clip(a, 0, 1)*255]).astype(np.uint8), "RGBA")
    ell = lambda x, y, a, b, t=0.: [(x+a*np.cos(q)*np.cos(t)-b*np.sin(q)*np.sin(t), y+a*np.cos(q)*np.sin(t)+b*np.sin(q)*np.cos(t)) for q in np.linspace(0, TAU, 40)]
    toe = lambda s: [(s*(.035+.105*np.sin(q)**.8*(1-.45*(i/30))), -.30+.60*i/30) for i, q in enumerate(np.linspace(.02, np.pi-.25, 31))]+[(s*.03, .28), (s*.025, -.28)]
    soil = (38, 27, 17); out.paste(mark([toe(-1), toe(1)], 2, soil), (0, 0)); out.paste(mark([ell(-.17, .10, .062, .10, .18), ell(-.065, .235, .062, .105), ell(.065, .235, .062, .105), ell(.17, .10, .062, .10, -.18), [(0, .06), (.10, -.03), (.155, -.17), (.09, -.235), (0, -.20), (-.09, -.235), (-.155, -.17), (-.10, -.03)]], 3, soil), (n, 0))
    out.paste(mark([ell(-.12, .20, .060, .17), ell(.12, .20, .060, .17), ell(-.02, -.10, .045, .075), ell(.03, -.30, .045, .075)], 3, soil), (n*2, 0)); q = np.random.default_rng(9); drops = []
    for i in range(26): r = .03+.34*q.random()**1.4; t = q.random()*TAU; z = .075*(1-r*2)+.012*q.random(); drops.append(ell(np.cos(t)*r, np.sin(t)*r, max(z, .008)*(1+q.random()*.7), max(z, .008), t))
    out.paste(mark(drops, 1, (74, 6, 4)), (n*3, 0)); out.save(OUT+"nature/tracks.png", optimize=True)

def build():
    rng = np.random.default_rng(51); b = Builder()
    stick = b.material("peeled_wood", graded(tex("bark_brown_02/diffuse.jpg", 512), (1.25, 1.02, .78), .45, 1.05), tex("bark_brown_02/nor_gl.jpg", 512), .82); end = b.material("cut_end", end_grain(rng), rough=.9); flint = b.material("flint", graded(tex("aerial_rocks_02/diffuse.jpg", 512), (.86, .92, 1.0), .25, 1.15), None, .40); cord = b.material("cord", rough=.95, factor=(.30, .225, .115, 1)); straw = b.material("straw", reed_picture(rng), rough=.88, double=True)
    raw = b.material("raw_meat", flesh(rng, (.40, .085, .065), (.20, .025, .02), (.74, .60, .50), .16), rough=.62); done = b.material("roasted_meat", flesh(rng, (.42, .20, .09), (.13, .05, .02), (.50, .32, .16), .14), rough=.7); bone = b.material("bone", graded(tex("aerial_rocks_02/diffuse.jpg", 256), (1.12, 1.02, .82), .25, 1.75), rough=.55)
    # ---- food and what animals leave
    for name, look, seed in (("raw_meat", raw, 3), ("roasted_meat", done, 3)): m, k = cut(seed, .085); b.mesh(name, [prim(b, m, look), prim(b, k, bone)])
    b.mesh("bone", [prim(b, merge(moved(long_bone(.24, .013, 1), rot([0, 1, 0], .35), (0, .016, .02)), moved(long_bone(.19, .011, 2), rot([0, 1, 0], -.5), (.01, .038, .0))), bone)])
    deer = furred((.47, .33, .21), rng); hair = b.material("deer_fur", deer, rough=.95, double=True); skin = b.material("hide_inside", graded(tex("bark_brown_02/diffuse.jpg", 256).filter(ImageFilter.GaussianBlur(6)), (1.35, 1.12, .90), .35, 1.6), rough=.8, double=True)
    a = np.linspace(0, TAU*2.6, 90); rr = .020+.0075*a/TAU*2; prof = np.stack([np.cos(a)*rr, np.sin(a)*rr], 1); x = np.linspace(-.17, .17, 9); P = np.array([(xx*(1+.05*np.sin(i*.21)), p[0]+.044, p[1]) for xx in x for i, p in enumerate(prof)]); n = len(a); t = np.array([(i*n+j, i*n+j+1, (i+1)*n+j, i*n+j+1, (i+1)*n+j+1, (i+1)*n+j) for i in range(8) for j in range(n-1)]).reshape(-1, 3); N = np.tile(np.column_stack([np.zeros(n), np.cos(a), np.sin(a)]), (9, 1)); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))]); U = np.stack([P[:, 0]*2.4, np.tile(L*2.4, 9)], 1); roll = Mesh().add(P, N, U, wound(P, N, t)); inner = Mesh().add(P-N*.0035, -N, U, wound(P, -N, t)); ties = merge(*[wrap((xx, .044, 0), .064, .014, 3, (1, 0, 0), .0032) for xx in (-.09, .09)]); b.mesh("hide", [prim(b, roll, hair), prim(b, inner, skin), prim(b, ties, cord)])
    rug = pelt(rng, .86, 1.95); under = pelt(rng, .80, 1.86, .004); pillow = Mesh().add(*(lambda p, n_, u, t_: (p+[0, .052, -.72], n_, np.stack([p[:, 0]*2+.5, p[:, 2]*2+.5], 1), t_))(*lump(rng, V(.27, .058, .13), 18, .06, 6))); b.mesh("bedroll", [prim(b, moved(rug, at=(0, .022, 0)), hair), prim(b, moved(under, rot([0, 1, 0], .05), (.01, .008, .01)), skin), prim(b, pillow, hair)])
    y, xx = np.mgrid[0:256, 0:256]/256; barb = .5+.5*np.sin((xx*1.0+np.abs(y-.5)*.8)*TAU*40); plume = b.material("feather", picture((V(.27, .22, .17)+(V(.62, .57, .50)-V(.27, .22, .17))*np.clip(np.abs(y-.5)*2.2, 0, 1)[..., None])*(.80+.25*barb)[..., None]), rough=.7, double=True); quill = b.material("quill", rough=.5, factor=(.72, .66, .52, 1)); shafts, vanes = [], []
    for s, (turn, at) in enumerate([(.0, (-.08, .0, .0)), (.35, (-.075, .004, .025)), (-.32, (-.07, .008, -.02))]): k, v = feather(.17-.015*s, .017, .10, s); shafts.append(moved(k, rot([0, 1, 0], turn), at)); vanes.append(moved(v, rot([0, 1, 0], turn), at))
    b.mesh("feather", [prim(b, merge(*shafts), quill), prim(b, merge(*vanes), plume)])
    for name, args, rough in (("raw_fish", ((.13, .16, .07), (.42, .42, .22), (.80, .78, .66), (.66, .64, .36)), .30), ("roasted_fish", ((.12, .065, .03), (.36, .20, .08), (.50, .33, .16), (.20, .10, .04)), .5)): m, f = fish(.36); look = b.material(name, scales(np.random.default_rng(6), *args), rough=rough, double=True); lay = rot([1, 0, 0], np.pi/2); b.mesh(name, [prim(b, moved(m, lay, (0, .024, 0)), look), prim(b, moved(f, lay, (0, .024, 0)), look)])
    # ---- weapons
    p, h, e = handle(1.92, .0150, .0125, 21, .014); up = lambda m: moved(m, at=(0, TOP, 0)); blade = moved(knapped(41, lambda y: (-.026*np.sin(np.pi*min(.25+y*.75, 1))**.8-.002, .026*np.sin(np.pi*min(.25+y*.75, 1))**.8+.002), .165, .014, 13, 7), at=(0, 1.885, HOLD+p[-1][2]-HOLD)); b.mesh("spear", [prim(b, up(h), stick), prim(b, up(e), end), prim(b, up(blade), flint), prim(b, up(merge(wrap((p[-1][0], 1.86, p[-1][2]), .0150, .075, 11), cross_lash((p[-1][0], 1.915, p[-1][2]), .0155, .018, 3, .0028))), cord)])
    s = np.linspace(-1, 1, 25); limb = np.stack([0*s, .11+s*.66, HOLD+.012-.17*np.abs(s)**2.1+.030*np.clip(np.abs(s)-.86, 0, 1)*6*.14], 1); rad = np.interp(np.abs(s), [0, .12, .2, 1], [.0155, .0160, .0140, .0068]); b.mesh("bow", [prim(b, Mesh().tube(limb, rad, 12, (1, 1.2)), stick), prim(b, merge(wrap((0, .11, HOLD+.012), .0165, .11, 16, (0, 1, 0), .0030), *[wrap(limb[i], .0085, .012, 4, (0, 1, 0), .0022) for i in (1, -2)]), cord)]); print("bow string from", limb[1].round(3), "to", limb[-2].round(3))
    shaft = Mesh().tube([V(0, 0, 0), V(0, .36, 0), V(0, .70, 0)], [.0042, .0044, .0040], 8, (.4, .6)).disc(V(0, 0, 0), [0, -1, 0], .0042, 8); tip = moved(knapped(52, lambda y: (-.0125*(1-y)**.8, .0125*(1-y)**.8), .046, .0065, 7, 5), at=(0, .695, 0)); fl = Mesh()
    for k in range(3): c, q = np.cos(k*TAU/3), np.sin(k*TAU/3); P = np.array([[c*d, yy, q*d] for d, yy in ((.004, .035), (.019, .030), (.021, .075), (.004, .135))]); T = np.array([(0, 1, 2), (0, 2, 3)]); fl.add(P, np.tile([-q, 0, c], (4, 1)), np.array([(0, .5), (0, .98), (.4, .98), (1, .5)]), T)
    arrow = lambda: [shaft, tip, fl, merge(wrap((0, .69, 0), .0045, .022, 7, (0, 1, 0), .0014), wrap((0, .145, 0), .0045, .012, 4, (0, 1, 0), .0012))]; mats = [stick, flint, plume, cord]; b.mesh("arrow", [prim(b, m, k) for m, k in zip(arrow(), mats)])
    lay = [(rot([0, 0, 1], np.pi/2+.05*k)@rot([0, 1, 0], k*1.1), (.36, .010+.008*(k % 2), -.03+.03*k)) for k in range(3)]; b.mesh("arrows", [prim(b, merge(*[moved(arrow()[i], r, at) for r, at in lay]), mats[i]) for i in range(4)])
    # ---- fishing and traps
    p, h, e = handle(2.15, .0120, .0042, 33, .020); b.mesh("fishing_rod", [prim(b, h, stick), prim(b, e, end), prim(b, merge(wrap((p[-1][0], 2.13, p[-1][2]), .0050, .02, 5, (0, 1, 0), .0014), wrap((0, .30, HOLD+.002), .0125, .05, 9, (0, 1, 0), .0022)), cord)]); print("rod tip", p[-1].round(3))
    cork = lathe([(0, -.030), (.0045, -.026), (.012, -.008), (.0135, .004), (.009, .018), (.003, .024), (.0024, .052), (0, .053)], 14); b.mesh("float", [prim(b, cork, b.material("float", rough=.5, factor=(.62, .16, .06, 1)))])
    bow_ = np.linspace(0, 1, 13); sap = np.stack([-.36+.60*bow_**1.5, .62*np.sin(bow_*np.pi*.62), 0*bow_], 1); tip_ = sap[-1]; ring = np.linspace(0, TAU, 40); loop = np.stack([.0*ring+tip_[0]+.03, .16+.085*np.cos(ring), .085*np.sin(ring)], 1); pegs = Mesh().tube([V(.24, -.05, .11), V(.235, .20, .10)], [.012, .010], 8, (1, .5)).tube([V(.30, -.05, -.10), V(.27, .19, -.10)], [.012, .010], 8, (1, .5)).tube([V(.245, .175, .13), V(.268, .175, -.13)], [.008, .008], 7, (1, .5)); b.mesh("snare", [prim(b, merge(Mesh().tube(sap, np.linspace(.013, .005, 13), 9, (1, 1.5)), pegs), stick), prim(b, merge(rope(np.stack([np.linspace(tip_[0], tip_[0]+.03, 6), np.linspace(tip_[1], .245, 6), 0*np.zeros(6)], 1), .0024), rope(loop, .0024), wrap(tuple(tip_), .0055, .02, 5, (0, 1, 0), .0018)), cord)])
    side = lathe([(.0, .02), (.10, .03), (.150, .10), (.155, .28), (.150, .46), (.142, .60)], 30, (6, 3), .015, 3); throat = lathe([(.142, .60), (.115, .56), (.070, .47), (.045, .40)], 30, (6, 3), .015, 3); hoops = merge(*[rope(np.stack([np.cos(ring)*q, 0*ring+yy, np.sin(ring)*q], 1), .0055) for yy, q in ((.10, .153), (.28, .159), (.46, .154), (.60, .146))]); down = rot([0, 0, 1], -np.pi/2); at = (-.31, .155, 0); b.mesh("basket_trap", [prim(b, moved(side, down, at), straw), prim(b, moved(throat, down, at), straw), prim(b, moved(hoops, down, at), cord), prim(b, rope([(.02, .315, 0), (.03, .36, .02), (.10, .33, .08), (.20, .20, .19), (.26, .02, .30)], .004), cord)])
    b.save(OUT+"items/hunt.glb"); tracks()

if __name__ == "__main__": build()
