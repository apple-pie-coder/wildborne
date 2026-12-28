#!/usr/bin/env python3
"""Builds trees, plants, rocks, item models and ground textures.

Trees are our own geometry. Their needles and leaves are cards whose pictures are
baked from Poly Haven's scanned saplings, which are far too dense to draw directly.
Foliage vertex colours: R = how far it sways, G = sway phase, B = inner shading.
"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(__file__))
from glb import Builder, Gltf, normals
R = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..")); SRC = R+"/.cache/src/"; OUT = R+"/assets/"
unit = lambda v: v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def tex(path, size=1024, mode="RGB"): return Image.open(SRC+path).convert(mode).resize((size, size), Image.LANCZOS)
def graded(img, tint=(1, 1, 1), sat=1., gain=1.):
    a = np.asarray(img.convert("RGB"), float)/255; l = (a@[.3, .59, .11])[..., None]; return Image.fromarray(((l+(a-l)*sat)*np.array(tint)*gain*255).clip(0, 255).astype(np.uint8))
def rot(axis, a):
    c, s = np.cos(a), np.sin(a); x, y, z = unit(np.array(axis, float)); k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]]); return np.eye(3)+s*k+(1-c)*k@k

# ---- baking scanned foliage onto cards ------------------------------------------
def bake(model, pick, box, px, samples, rng, up=1, right=0, cut_black=False, material=None):
    """Splats points from the scan's surface onto a picture seen from the front."""
    g = Gltf(SRC+f"{model}/{model}.gltf"); w, h = px[0]*2, px[1]*2; dep = 3-up-right; img = np.zeros((h, w, 4), np.float32); zb = np.full(h*w, -1e9, np.float32); jobs = []
    for name, mat, p, n, uv, t in g.parts():
        if not pick(name) or (material and material not in g.j["materials"][mat]["name"]): continue
        c = p[t].mean(1); keep = ((c >= box[0]) & (c <= box[1])).all(1); jobs.append((mat, p, n, uv, t[keep]))
    areas = [np.linalg.norm(np.cross(p[t[:, 1]]-p[t[:, 0]], p[t[:, 2]]-p[t[:, 0]]), axis=1) for _, p, _, _, t in jobs]; total = sum(a.sum() for a in areas)
    for (mat, p, n, uv, t), ar in zip(jobs, areas):
        im_ = np.asarray(Image.open(g.image(mat)).convert("RGB"), np.float32)/255; H, W = im_.shape[:2]
        k = rng.choice(len(t), int(samples*ar.sum()/total), p=ar/ar.sum()); r = rng.random((len(k), 2)); f = r.sum(1) > 1; r[f] = 1-r[f]; bc = np.stack([1-r.sum(1), r[:, 0], r[:, 1]], 1)[..., None].astype(np.float32); T = t[k]
        P = (p[T]*bc).sum(1); U = (uv[T]*bc).sum(1); col = im_[(U[:, 1] % 1*H).astype(int) % H, (U[:, 0] % 1*W).astype(int) % W]; ok = np.ones(len(P), bool)
        if cut_black: ok = col.max(1) > .07
        x = ((P[:, right]-box[0][right])/(box[1][right]-box[0][right])*w).astype(int); y = ((1-(P[:, up]-box[0][up])/(box[1][up]-box[0][up]))*h).astype(int); ok &= (x >= 0) & (x < w) & (y >= 0) & (y < h)
        x, y, z, col = x[ok], y[ok], P[ok][:, dep], col[ok]; o = np.argsort(z); i = (y*w+x)[o]; z = z[o]; last = np.zeros(h*w, np.int64)-1; last[i] = np.arange(len(i)); hit = np.flatnonzero(last >= 0); zi = z[last[hit]]; nearer = zi > zb[hit]; hit = hit[nearer]; zb[hit] = zi[nearer]
        flat = img.reshape(-1, 4); flat[hit, :3] = col[o][last[hit]]*(1); flat[hit, 3] = 1
    m = img[..., 3:]; small = lambda a: (a[0::2, 0::2]+a[1::2, 0::2]+a[0::2, 1::2]+a[1::2, 1::2])/4
    return bleed(small(img[..., :3]*m), small(m))
def bleed(rgb, a):
    """Spreads colour under transparent texels so distant mipmaps have no dark rim."""
    c, w = rgb.copy(), a.copy(); lay = [(c, w)]
    while min(c.shape[:2]) > 4: c = (c[0::2, 0::2]+c[1::2, 0::2]+c[0::2, 1::2]+c[1::2, 1::2])/4; w = (w[0::2, 0::2]+w[1::2, 0::2]+w[0::2, 1::2]+w[1::2, 1::2])/4; lay.append((c, w))
    fill = lay[-1][0]/np.maximum(lay[-1][1], 1e-4)
    for c, w in lay[-2::-1]: fill = np.where(w > .02, c/np.maximum(w, 1e-4), fill.repeat(2, 0).repeat(2, 1)[:c.shape[0], :c.shape[1]])
    return Image.fromarray((np.concatenate([fill, np.clip(a*1.5, 0, 1)], 2)*255).clip(0, 255).astype(np.uint8), "RGBA")
def beside(*imgs):
    o = Image.new("RGBA", (sum(i.width for i in imgs), imgs[0].height)); x = 0
    for i in imgs: o.paste(i, (x, 0)); x += i.width
    return o
def tone(img, tint, sat=1., gain=1.): o = graded(img, tint, sat, gain).convert("RGBA"); o.putalpha(img.getchannel("A")); return o

# ---- geometry ---------------------------------------------------------------------
class Mesh:
    def __init__(s): s.p, s.n, s.u, s.c, s.t, s.k = [], [], [], [], [], 0
    def add(s, p, n, u, t, c=None):
        s.p.append(p); s.n.append(n); s.u.append(u); s.c.append(np.tile([0, 0, 1, 1.], (len(p), 1)) if c is None else c); s.t.append(np.asarray(t)+s.k); s.k += len(p); return s
    def out(s): return [np.concatenate(x) for x in (s.p, s.n, s.u, s.t, s.c)]
    def tube(s, path, rad, sides, uvs=(1, 1.5), sway=None, cap=None):
        path = np.array(path, float); d = unit(np.gradient(path, axis=0)); ref = np.array([1, 0, 0]) if abs(d[0][0]) < .8 else np.array([0, 0, 1]); a = np.linspace(0, 2*np.pi, sides+1); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]); P, N, U, C = [], [], [], []
        for i in range(len(path)):
            x = unit(np.cross(ref, d[i])); z = np.cross(d[i], x); n = np.cos(a)[:, None]*x+np.sin(a)[:, None]*z; ru = rad(i, a) if callable(rad) else rad[i]
            P.append(path[i]+n*(ru[:, None] if np.ndim(ru) else ru)); N.append(n); U.append(np.stack([a/(2*np.pi)*uvs[0], np.full(sides+1, -L[i]/uvs[1])], 1)); C.append(np.tile([sway[i] if sway is not None else 0, 0, 1, 1.], (sides+1, 1)))
        m = sides+1; q = np.array([(i*m+j, i*m+j+1, (i+1)*m+j, i*m+j+1, (i+1)*m+j+1, (i+1)*m+j) for i in range(len(path)-1) for j in range(sides)]).reshape(-1, 3); return s.add(np.concatenate(P), np.concatenate(N), np.concatenate(U), q, np.concatenate(C))
    def disc(s, c, n, r, sides, flip=False):
        n = unit(np.array(n, float)); x = unit(np.cross(n, [.3, 1, .2])); z = np.cross(n, x); a = np.linspace(0, 2*np.pi, sides, endpoint=False); rr = r if np.ndim(r) else np.full(sides, r); e = c+np.cos(a)[:, None]*x*rr[:, None]+np.sin(a)[:, None]*z*rr[:, None]
        t = [(0, 1+i, 1+(i+1) % sides) if not flip else (0, 1+(i+1) % sides, 1+i) for i in range(sides)]; return s.add(np.vstack([c, e]), np.tile(n, (sides+1, 1)), np.vstack([[.5, .5], np.stack([.5+.49*np.cos(a), .5+.49*np.sin(a)], 1)]), np.array(t))
    def card(s, base, along, side, length, width, uv, droop, nfun, sway, phase, seg=2, inner=.45):
        P, U, C = [], [], []; along = unit(along); side = unit(side); up = np.cross(side, along); up = up*np.sign(up[1]+1e-6)
        for i in range(seg+1):
            f = i/seg; m = base+along*length*f-np.array([0, 1, 0])*droop*length*f*f
            for q in (-.5, .5): P.append(m+side*width*q); U.append([uv[0]+(uv[2]-uv[0])*(q+.5), uv[3]+(uv[1]-uv[3])*f]); C.append([sway[0]+(sway[1]-sway[0])*f, phase, inner+(1-inner)*min(f*1.5, 1), 1])
        P = np.array(P); t = [(2*i, 2*i+1, 2*i+2) if k == 0 else (2*i+1, 2*i+3, 2*i+2) for i in range(seg) for k in (0, 1)]; return s.add(P, nfun(P), np.array(U), np.array(t), np.array(C))

def fir(rng, H, detail):
    wood, leaf = Mesh(), Mesh(); bend = rng.normal(0, .012, 2); r0 = .0135*H+.03; N = 12 if detail else 5; hs = np.linspace(0, 1, N)**1.15*H; ctr = lambda y: np.array([bend[0]*y*y/6, y, bend[1]*y*y/6]); ph = rng.random(9)*6
    wood.tube([ctr(y)-[0, .35 if i == 0 else 0, 0] for i, y in enumerate(hs)], lambda i, a: r0*(1-hs[i]/H*.97)*(1+(.55*np.exp(-hs[i]*2.2)*(1+.35*np.sin(a*5+ph[0]))))+.004, 12 if detail else 6, (2, 2.2), sway=(hs/H)**2*.5)
    y = H*.15; w = 0; step = .40 if detail else .85
    while y < H-.25:
        f = (y-H*.10)/(H*.9); L = (H*.175+.35)*(1-f)**.80*min(1, .55+f*3)+.22; k = (7 if detail else 5); a0 = rng.random()*7
        for j in range(k):
            a = a0+j*2*np.pi/k+rng.normal(0, .18); pit = np.radians(-14+48*f+rng.normal(0, 6)); d = np.array([np.cos(a)*np.cos(pit), np.sin(pit), np.sin(a)*np.cos(pit)]); sd = np.array([-np.sin(a), 0, np.cos(a)]); l = L*rng.uniform(.82, 1.12); b0 = ctr(y+rng.uniform(-.12, .12)); pick = rng.integers(2); uv = (.5*pick+.01, .01, .5*pick+.49, .99); c0 = ctr(y-L*.35)
            nf = lambda P, c0=c0: unit(unit(P-c0)*.8+np.array([0, .75, 0])); tw = rng.normal(0, .25); s1 = sd*np.cos(tw)+np.cross(sd, d)*np.sin(tw)
            leaf.card(b0, d, s1, l, l*(.74 if detail else 1.0), uv, .16*(1-f)+.03, nf, (.0+f*f*.5, .35+f*f*.5), rng.random(), 2 if detail else 1)
            if detail: leaf.card(b0, d, np.cross(d, s1), l*.92, l*.42, uv, .16*(1-f)+.03, nf, (.0+f*f*.5, .35+f*f*.5), rng.random(), 2)
        y += step*(1.12-.55*f)*rng.uniform(.85, 1.15); w += 1
    top = ctr(H-.75); [leaf.card(top, np.array([0, 1., 0]), np.array([np.cos(q), 0, np.sin(q)]), 1.0, .5, (.01, .01, .49, .99), 0, lambda P: unit(P-ctr(H-2)), (.5, .6), .3, 1) for q in (0, 1.57)]
    return wood, leaf
def broadleaf(rng, H, detail):
    wood, leaf = Mesh(), Mesh(); tips = []; r0 = H*.021+.03
    def grow(p, d, l, r, lev, sw):
        n = 5 if lev == 0 else 4; pts = [p]; q = d
        for _ in range(n-1): q = unit(q+rng.normal(0, .10+.05*lev, 3)+np.array([0, .06, 0])); pts.append(pts[-1]+q*l/(n-1))
        if detail or lev < 2: wood.tube([pts[0]-(np.array([0, .3, 0]) if lev == 0 else 0)]+pts[1:], [r*(1.5 if lev == 0 and i == 0 else 1)*(1-.42*i/(n-1)) for i in range(n)], (11 if detail else 6) if lev == 0 else (6 if lev == 1 else 4), (2 if lev == 0 else 1, 1.6), sway=np.linspace(sw, sw+.12*(lev+.3), n))
        if lev >= 2: tips.append((pts[-1], sw+.2)); tips.append((pts[2], sw+.1))
        if lev == 3: return
        kids = (4, 4, 3)[lev]; a0 = rng.random()*7
        for j in range(kids):
            a = a0+j*2*np.pi/kids+rng.normal(0, .3); e1 = unit(np.cross(q, [.31, .2, .93])); e2 = np.cross(q, e1); sp = np.radians(rng.uniform(28, 52) if lev else rng.uniform(30, 55)); nd = unit(q*np.cos(sp)+(e1*np.cos(a)+e2*np.sin(a))*np.sin(sp)); at = pts[-1] if j < 2 else pts[-2]
            grow(at, nd, l*rng.uniform(.58, .74)*(1.0 if lev else .72), r*.56, lev+1, sw+.10)
    grow(np.zeros(3), np.array([0, 1., 0]), H*.40, r0, 0, 0.); P = np.array([t[0] for t in tips]); c = P.mean(0); c[1] -= .8; keep = tips if detail else [tips[i] for i in rng.permutation(len(tips))[:max(len(tips)//3, 24)]]
    for p, sw in keep:
        inner = .5+.5*min(np.linalg.norm(p-c)/(np.linalg.norm(P-c, axis=1).max()*.8), 1)
        for j in range(3 if detail else 2):
            d = unit(rng.normal(0, 1, 3)+[0, .35, 0]); sd = unit(np.cross(d, rng.normal(0, 1, 3))); size = rng.uniform(1.15, 1.7)*(H/11)*(1 if detail else 1.75); k = rng.integers(2); leaf.card(p-d*size*.5, d, sd, size, size, (.5*k+.01, .01, .5*k+.49, .99), .04, lambda Q: unit(unit(Q-c)+[0, .35, 0]), (sw, sw+.12), rng.random(), 1, inner)
    return wood, leaf
def lump(rng, size, sub, rough=.25, seed_dirs=7):
    """A noisy, slightly faceted ellipsoid."""
    lat, lon = sub, sub*2; th = np.linspace(0, np.pi, lat+1); ph = np.linspace(0, 2*np.pi, lon+1); d = np.stack([np.outer(np.sin(th), np.cos(ph)), np.outer(np.cos(th), np.ones_like(ph)), np.outer(np.sin(th), np.sin(ph))], -1).reshape(-1, 3); r = np.ones(len(d))
    for _ in range(seed_dirs): v = unit(rng.normal(0, 1, 3)); r = np.minimum(r, 1/np.maximum(d@v, 1e-3)*rng.uniform(1-rough, 1.02))
    p = d*r[:, None]*np.array(size); m = lon+1; t = np.array([(i*m+j, i*m+j+1, (i+1)*m+j, i*m+j+1, (i+1)*m+j+1, (i+1)*m+j) for i in range(lat) for j in range(lon)]).reshape(-1, 3); n = normals(p, t); n[::1] = unit(n); n = np.where((n*d).sum(1, keepdims=True) < 0, -n, n); seam = np.arange(lat+1)*m; avg = unit(n[seam]+n[seam+lon]); n[seam] = avg; n[seam+lon] = avg; return p, n, np.stack([np.tile(ph, lat+1)/np.pi, np.repeat(th, m)/np.pi], 1), t
def scan(model, pick, scale=1., turn=0., at=(0, 0, 0), sway=0.):
    m = Mesh(); g = Gltf(SRC+f"{model}/{model}.gltf")
    for name, mat, p, n, uv, t in g.parts():
        if not pick(name): continue
        q = rot([0, 1, 0], turn); p = p-[(p[:, 0].min()+p[:, 0].max())/2, p[:, 1].min(), (p[:, 2].min()+p[:, 2].max())/2]; p = p@q.T*scale; c = np.tile([0, .4, 1, 1.], (len(p), 1)); c[:, 0] = sway*np.clip(p[:, 1]/max(p[:, 1].max(), .01), 0, 1)**1.5; m.add(p+at, n@q.T, uv, t, c)
    return m
def names(model): return sorted({p[0] for p in Gltf(SRC+f"{model}/{model}.gltf").parts()})
def merge(*ms):
    o = Mesh()
    for m in ms: p, n, u, t, c = m.out(); o.add(p, n, u, t, c)
    return o

def prim(b, m, mat, sways=False):
    """Vertex colours are only written for our foliage shader; other materials would show them as paint."""
    o = m.out(); return b.prim(o[0], o[1], o[2], o[3], mat, color=o[4] if sways else None)
def size(model, v): return np.ptp(np.concatenate([p[2] for p in Gltf(SRC+f"{model}/{model}.gltf").parts() if p[0] == v]), 0)
def linen_end():
    """The rolled layers of cloth seen from the side."""
    y, x = np.mgrid[0:128, 0:128]/63.5-1; d = np.hypot(x, y); w = .52+.30*np.abs(np.sin((d*11+np.arctan2(y, x)/(2*np.pi))*np.pi))**.6; return Image.fromarray((w[..., None]*np.array([.92, .85, .72])*255).clip(0, 255).astype(np.uint8))
def end_grain(rng):
    a = np.arctan2(*(np.mgrid[0:256, 0:256]-127.5)); d = np.hypot(*(np.mgrid[0:256, 0:256]-127.5))/128; ring = .5+.5*np.sin((d+.02*np.sin(a*3)+.012*np.sin(a*7))*85); w = (.62+.16*ring-.18*d+rng.normal(0, .025, d.shape))[..., None]*np.array([1.02, .80, .56]); w[d > .92] *= .42; return Image.fromarray((w*255).clip(0, 255).astype(np.uint8))

def foliage_fir(rng):
    cards = []
    for nm in names("fir_sapling")[:2]:
        P = np.concatenate([p[2] for p in Gltf(SRC+"fir_sapling/fir_sapling.gltf").parts() if p[0] == nm]); cards.append(bake("fir_sapling", lambda n: n == nm, (P.min(0), P.max(0)), (512, 1024), 6000000, rng))
    save_card("fir", contrast(tone(beside(*cards), (.90, 1.0, .74), .80, 1.0)))

def foliage_broadleaf(rng):
    """Two leafy twigs, laid out leaf by leaf from the scanned leaves of island_tree_02."""
    src = np.asarray(Image.open(SRC+"island_tree_02/textures/island_tree_02_leaves_diff_1k.jpg").convert("RGB"), float); solid = src.max(2) > 26; leaves = []
    for y0, y1 in ((0, 450), (560, 1000)):
        cols = np.concatenate([[0], (solid[y0:y1].sum(0) > 4).astype(int), [0]]); a, b = np.flatnonzero(np.diff(cols) == 1), np.flatnonzero(np.diff(cols) == -1)
        for x0, x1 in zip(a, b):
            if x1-x0 > 60: m = solid[y0:y1, x0:x1]; r = np.flatnonzero(m.any(1)); leaves.append(Image.fromarray(np.dstack([src[y0:y1, x0:x1], m*255])[r[0]:r[-1]+1].astype(np.uint8), "RGBA"))
    cards = []
    for k in range(2):
        S = 1024; pic = Image.new("RGBA", (S, S)); draw = ImageDraw.Draw(pic); spots = []
        for t in range(15):
            an = t*2.399+rng.normal(0, .15); p = np.array([S/2, S/2]); d = np.array([np.cos(an), np.sin(an)]); n = int(rng.integers(6, 12))
            for q in range(n):
                e = p+d*S*rng.uniform(.034, .042); draw.line([tuple(p), tuple(e)], fill=(70, 56, 40, 255), width=max(7-q//2, 3)); p = e; d = d+rng.normal(0, .10, 2)+[0, .012]; d /= np.linalg.norm(d)
                if q > 0: spots += [(p+rng.normal(0, 15, 2), d, q/n) for _ in range(4)]
        order = rng.permutation(len(spots))
        for rank, o in enumerate(order):
            p, d, q = spots[o]; lf = leaves[rng.integers(len(leaves))]; l = rng.uniform(64, 96); lf = lf.resize((max(int(lf.width*l/lf.height*rng.uniform(.6, 1)), 8), int(l)), Image.LANCZOS); g = .50+.55*rank/len(order)+rng.normal(0, .06); tilt = np.degrees(np.arctan2(-d[1], d[0]))-90+rng.uniform(-75, 75)
            lf = tone(lf, (1, 1, 1), 1, g).rotate(tilt, expand=True, resample=Image.BICUBIC); a = np.radians(tilt+90); c = p+np.array([np.cos(a), -np.sin(a)])*l*.45; pic.alpha_composite(lf, (int(np.clip(c[0]-lf.width/2, 0, S-lf.width)), int(np.clip(c[1]-lf.height/2, 0, S-lf.height))))
        a = np.asarray(pic, np.float32)/255; m = a[..., 3:]; half = lambda x: (x[0::2, 0::2]+x[1::2, 0::2]+x[0::2, 1::2]+x[1::2, 1::2])/4; cards.append(bleed(half(a[..., :3]*m), half(m)))
    save_card("broadleaf", tone(beside(*cards), (.92, 1.0, .66), .80, 1.18))

def foliage_grass(rng):
    P = {n: p for n, _, p, _, _, _ in Gltf(SRC+"grass_medium_01/grass_medium_01.gltf").parts() if "large" in n}; cards = []
    for g in sorted(P)[:2]: lo, hi = P[g].min(0), P[g].max(0); lo[1] += (hi[1]-lo[1])*.14; cards.append(bake("grass_medium_01", lambda n: n == g, (lo, hi), (512, 512), 4000000, rng, cut_black=True))
    save_card("grass", tone(beside(*cards), (1.0, 1.0, .66), .85, 1.45))

def foliage_reeds(rng):
    """Two clumps of reeds, drawn blade by blade. Original work, no scan involved."""
    cards = []
    for k in range(2):
        W, H = 512, 1024; pic = Image.new("RGBA", (W, H)); blades = 46
        for i in range(blades):
            depth = i/blades; layer = Image.new("RGBA", (W, H)); draw = ImageDraw.Draw(layer); x = W*(.5+rng.normal(0, .13)); lean = rng.normal(0, .17)+(x/W-.5)*.7; tall = H*rng.uniform(.55, .97); wide = rng.uniform(5, 11); g = .50+.55*depth+rng.normal(0, .07); dry = rng.random()
            t = np.linspace(0, 1, 24); cx = x+lean*W*.55*t**2; cy = H-tall*t; w = wide*(1-t)**.55*(.75+.5*np.minimum(t*4, 1)); left = list(zip(cx-w, cy)); right = list(zip(cx+w, cy)); base = np.array([92, 112, 46])*(1-dry*.55)+np.array([164, 140, 78])*dry*.55
            draw.polygon(left+right[::-1], fill=tuple(int(v) for v in np.clip(base*g, 0, 255))+(255,)); draw.polygon(left+list(zip(cx, cy))[::-1], fill=tuple(int(v) for v in np.clip(base*g*.78, 0, 255))+(255,))
            if i % 7 == 3: hx, hy = float(cx[-4]), float(cy[-4]); draw.line([(hx, hy-10), (hx, hy-120)], fill=(112, 96, 60, 255), width=4); draw.rounded_rectangle([hx-10, hy-95, hx+10, hy-5], 10, fill=(74, 46, 28, 255)); draw.line([(hx+4, hy-88), (hx+4, hy-12)], fill=(104, 68, 42, 255), width=4)
            pic.alpha_composite(layer)
        a = np.asarray(pic, np.float32)/255; m = a[..., 3:]; half = lambda q: (q[0::2, 0::2]+q[1::2, 0::2]+q[0::2, 1::2]+q[1::2, 1::2])/4; cards.append(bleed(half(a[..., :3]*m), half(m)))
    save_card("reeds", beside(*cards))

def contrast(img):
    """Lifts the lit needles from the shaded ones, which the flat scan evens out."""
    a = np.asarray(img, float)/255; l = a[..., :3].mean(2, keepdims=True); m = np.median(l[a[..., 3] > .5]); a[..., :3] *= np.clip((l/m), .35, 2.4)**1.1; return Image.fromarray((a*255).clip(0, 255).astype(np.uint8), "RGBA")
def save_card(name, img): os.makedirs(OUT+"foliage", exist_ok=True); img.save(OUT+f"foliage/{name}.png")

def trees(rng):
    # ---- trees
    grain = end_grain(rng)
    b = Builder(); fb = b.material("fir_bark", graded(tex("pine_bark/diffuse.jpg"), (.92, .86, .82), .55, .85), tex("pine_bark/nor_gl.jpg"), .95); lb = b.material("broadleaf_bark", graded(tex("bark_brown_02/diffuse.jpg"), (.95, .92, .86), .7, .95), tex("bark_brown_02/nor_gl.jpg"), .95); fl = b.material("fir_foliage", double=True); ll = b.material("broadleaf_foliage", double=True); gr = b.material("end_grain", grain, rough=.9)
    for kind, fn, bark, lf, hs in (("fir", fir, fb, fl, (17., 13., 9.)), ("broadleaf", broadleaf, lb, ll, (11.5, 9.5))):
        for i, H in enumerate(hs):
            for lod in (0, 1): wood, leaf = fn(np.random.default_rng(77+i*13+len(kind)), H, lod == 0); b.mesh(f"{kind}_{'abc'[i]}_{'near' if lod == 0 else 'far'}", [prim(b, wood, bark), prim(b, leaf, lf, True)]); print(kind, i, lod, sum(map(len, wood.t)), sum(map(len, leaf.t)))
        r = hs[0]*.0135+.05; st = Mesh(); e = np.random.default_rng(3).random(9)*6; f = lambda i, a_: r*(1.55, 1.12, 1.0)[i]*(1+.05*np.sin(a_*5+e[0])*(3-i)*.6); st.tube([[0, -.3, 0], [0, .12, 0], [0, .42, 0]], f, 14, (2, 2.2)); top = Mesh().disc(np.array([0, .42, 0]), [0, 1, 0], r*.99, 14); b.mesh(kind+"_stump", [prim(b, st, bark), prim(b, top, gr)])
    # Dead trees: the same branches, bleached and bare.
    grey = b.material("dead_bark", graded(tex("bark_brown_02/diffuse.jpg"), (1.0, .97, .92), .22, 1.35), tex("bark_brown_02/nor_gl.jpg"), .95)
    for i, H in enumerate((8.0, 6.0)):
        for lod in (0, 1): b.mesh(f"dead_{'ab'[i]}_{'near' if lod == 0 else 'far'}", [prim(b, broadleaf(np.random.default_rng(310+i*7), H, lod == 0)[0], grey)])
    b.save(OUT+"nature/trees.glb")

def plants(rng):
    # ---- plants
    b = Builder()
    def pm(model, tint, sat, gain):
        os.makedirs(OUT+"foliage", exist_ok=True); graded(Image.open(Gltf(SRC+f"{model}/{model}.gltf").image(0)), tint, sat, gain).save(OUT+f"foliage/{model}.png"); return b.material(model+"_foliage", double=True)
    shrub = pm("shrub_03", (.86, 1.0, .72), .85, .85); sv = names("shrub_03"); parts = [scan("shrub_03", lambda n, v=v: n == v, 2.5, i*2.1, (.22*np.cos(i*2.4), 0, .22*np.sin(i*2.4)), .35) for i, v in enumerate(sv[:3])]; bush = merge(*parts); berry = Mesh(); pts = bush.out()[0]; out = pts[(pts[:, 1] > .25)]; 
    for _ in range(26):
        c = out[rng.integers(len(out))]*[1.02, 1, 1.02]
        for _ in range(rng.integers(2, 5)): p, n, u, t = lump(rng, (.017,)*3, 5, 0, 0); berry.add(p+c+rng.normal(0, .017, 3)-[0, .02, 0], n, u, t, np.tile([.3, .4, 1, 1.], (len(p), 1)))
    bm = b.material("berries", rough=.28, factor=(.32, .015, .04, 1)); b.mesh("berry_bush_full", [prim(b, bush, shrub, True), prim(b, berry, bm)]); b.mesh("berry_bush_bare", [prim(b, bush, shrub, True)])
    net = pm("nettle_plant", (.88, 1., .75), .9, .95); 
    b.mesh("nettle_patch", [prim(b, merge(scan("nettle_plant", lambda n: n == "nettle_plant_tall_a_LOD0", 3.6, 0, (-.07, 0, .03), .5), scan("nettle_plant", lambda n: n == "nettle_plant_small_a_LOD0", 5.0, 2., (.15, 0, -.08), .4)), net, True)])
    fern = pm("fern_02", (.9, 1., .75), .85, .9); fv = names("fern_02"); print({v: size("fern_02", v).round(2).tolist() for v in fv}); [b.mesh(f"fern_{'abcd'[i]}", [prim(b, scan("fern_02", lambda n, v=v: n == v, 1.35, 0, sway=.3), fern, True)]) for i, v in enumerate(fv)]
    gm = b.material("grass", double=True); 
    for i, (n, spread) in enumerate(((3, .10), (4, .22))):
        g = Mesh(); q0 = np.random.default_rng(i)
        for j in range(n): an = j*np.pi/n+q0.normal(0, .2); k = q0.integers(2); wdt = q0.uniform(.55, .8); g.card(np.array([q0.normal(0, spread), -.03, q0.normal(0, spread)]), np.array([q0.normal(0, .12), 1, q0.normal(0, .12)]), np.array([np.cos(an), 0, np.sin(an)]), q0.uniform(.42, .58), wdt, (.5*k+.01, .01, .5*k+.49, .985), 0, lambda Q: np.tile([0, 1., 0], (len(Q), 1)), (0, .55), q0.random(), 1, .5)
        b.mesh(f"grass_{'ab'[i]}", [prim(b, g, gm, True)])
    dry = b.material("dry_branch", graded(Image.open(Gltf(SRC+"dry_branches_medium_01/dry_branches_medium_01.gltf").image(0)), (1, .95, .88), .9, 1.0), rough=.95); dv = names("dry_branches_medium_01"); [b.mesh(f"branch_{'abc'[i]}", [prim(b, scan("dry_branches_medium_01", lambda n, v=v: n == v), dry)]) for i, v in enumerate(dv)]
    rm = b.material("reeds", double=True)
    for i, (n, spread) in enumerate(((5, .22), (7, .42))):
        g = Mesh(); q0 = np.random.default_rng(60+i)
        for j in range(n): an = j*np.pi/n+q0.normal(0, .25); k = q0.integers(2); g.card(np.array([q0.normal(0, spread), -.08, q0.normal(0, spread)]), np.array([q0.normal(0, .06), 1, q0.normal(0, .06)]), np.array([np.cos(an), 0, np.sin(an)]), q0.uniform(1.5, 2.1), q0.uniform(.8, 1.05), (.5*k+.01, .01, .5*k+.49, .985), 0, lambda P: np.tile([0, 1., 0], (len(P), 1)), (0, .9), q0.random(), 3)
        b.mesh(f"reeds_{'ab'[i]}", [prim(b, g, rm, True)])
    b.save(OUT+"nature/plants.glb")

def rocks(rng):
    # ---- rocks
    b = Builder()
    for s_ in (2, 1):
        m = f"rock_moss_set_0{s_}"; g = Gltf(SRC+f"{m}/{m}.gltf"); mt = b.material(m, graded(Image.open(g.image(0)), (.98, 1, .95), .8, 1.0), Image.open(g.image(0, "normalTexture")), .95); vs = names(m); big = sorted(vs, key=lambda v: -np.prod(size(m, v)))[:3]
        for i, v in enumerate(big): b.mesh(f"boulder_{'abcdef'[i+(0 if s_ == 2 else 3)]}", [prim(b, scan(m, lambda n, v=v: n == v), mt)]); print(m, v, size(m, v).round(2))
    st = b.material("stone", graded(tex("aerial_rocks_02/diffuse.jpg", 512), (1, 1, 1.02), .25, .95), tex("aerial_rocks_02/nor_gl.jpg", 512), .92)
    for i in range(3): q0 = np.random.default_rng(40+i); p, n, u, t = lump(q0, (.13, .075, .10), 14, .28, 14); b.mesh(f"stone_{'abc'[i]}", [prim(b, Mesh().add(p, n, u*.5, t), st)])
    b.save(OUT+"nature/rocks.glb")

def items(rng):
    # ---- things that are carried
    grain = end_grain(rng); b = Builder(); bk = b.material("log_bark", graded(tex("pine_bark/diffuse.jpg", 512), (.92, .86, .82), .55, .85), tex("pine_bark/nor_gl.jpg", 512), .95); gr = b.material("log_end", grain, rough=.9); log = Mesh().tube([[-.36, 0, 0], [0, .008, 0], [.36, 0, 0]], [.105, .102, .098], 16, (1.5, .7)); ends = Mesh().disc(np.array([.36, 0, 0]), [1, 0, 0], .098, 16).disc(np.array([-.36, 0, 0]), [-1, 0, 0], .105, 16); b.mesh("log", [prim(b, log, bk), prim(b, ends, gr)])
    sticks = Mesh(); q0 = np.random.default_rng(5)
    for i in range(3): y = (.0, .012, .03)[i]; sticks.tube([[-.30, y, (i-1)*.035], [-.05, y+q0.normal(0, .012), (i-1)*.03+q0.normal(0, .012)], [.15, y+q0.normal(0, .012), (i-1)*.04+q0.normal(0, .012)], [.31, y, (i-1)*.05]], [.013, .012, .010, .006], 8, (1, .4))
    b.mesh("sticks", [prim(b, sticks, bk)]); p, n, u, t = lump(np.random.default_rng(41), (.085, .055, .068), 14, .28, 14); b.mesh("stone", [prim(b, Mesh().add(p, n, u*.4, t), b.material("stone", graded(tex("aerial_rocks_02/diffuse.jpg", 512), sat=.25, gain=.95), tex("aerial_rocks_02/nor_gl.jpg", 512), .92))])
    fibre = Mesh(); q0 = np.random.default_rng(8)
    for i in range(46): an = q0.random()*6.28; rr = .028*np.sqrt(q0.random()); fl_ = q0.uniform(1.5, 3.4); o = np.array([0, np.cos(an), np.sin(an)])*rr; fibre.tube([o*fl_+[-.17+q0.normal(0, .015), 0, 0], o*1.2+[-.07, 0, 0], o*.8, o*1.2+[.07, 0, 0], o*fl_+[.17+q0.normal(0, .015), -.01, 0]], [.0022, .003, .003, .003, .0012], 4)
    b.mesh("fibre", [prim(b, fibre, b.material("fibre", rough=.9, factor=(.22, .23, .09, 1))), prim(b, Mesh().tube([[-.018, 0, 0], [-.006, .0, 0], [.006, 0, 0], [.018, 0, 0]], [.026, .029, .029, .026], 14), b.material("cord", rough=.95, factor=(.20, .13, .06, 1)))])
    pile = Mesh(); stem = Mesh(); q0 = np.random.default_rng(12)
    for i in range(19): lay = 0 if i < 12 else (1 if i < 18 else 2); an = i*2.4; rr = (.052*np.sqrt((i+.5)/12), .03*np.sqrt(max(i-11, 0)/6), 0)[lay]; p, n, u, t = lump(q0, (.0135, .0128, .0135), 9, 0, 0); pile.add(p+[rr*np.cos(an), .013+lay*.02, rr*np.sin(an)], n, u, t)
    b.mesh("berries", [prim(b, pile, b.material("berry", rough=.25, factor=(.30, .012, .035, 1)))])
    meat = Mesh(); q0 = np.random.default_rng(4)
    for i in range(4): p, n, u, t = lump(q0, (.085, .011, .024), 16, .30, 16); p = p+np.stack([p[:, 0]*0, .012*np.sin(p[:, 0]*30+i), .006*np.sin(p[:, 0]*55+i*2)], 1); p = p@rot([0, 1, 0], (i-1.5)*.22).T; meat.add(p+[0, .012+i*.013, (i-1.5)*.012], n@rot([0, 1, 0], (i-1.5)*.22).T, u*[1.2, .5], t)
    b.mesh("dried_meat", [prim(b, meat, b.material("dried_meat", graded(tex("bark_brown_02/diffuse.jpg", 256), (.95, .42, .30), .5, .85), tex("bark_brown_02/nor_gl.jpg", 256), .55))])
    roll = Mesh(); th = np.linspace(0, 2*np.pi*5, 90); rad = .012+.0042*th/(2*np.pi)*1.25; prof = np.stack([rad*np.cos(th), rad*np.sin(th)], 1); P, N, U, T = [], [], [], []
    for x in (-.035, .035): P.append(np.stack([np.full(90, x), prof[:, 0], prof[:, 1]], 1)); N.append(np.stack([np.zeros(90), np.cos(th), np.sin(th)], 1)); U.append(np.stack([th, np.full(90, x*20)], 1))
    roll.add(np.concatenate(P), np.concatenate(N), np.concatenate(U), np.array([(i, i+90, i+1, i+1, i+90, i+91) for i in range(89)]).reshape(-1, 3)); lin = b.material("linen", rough=.95, factor=(.52, .47, .38, 1), double=True); side = b.material("linen_side", linen_end(), rough=.98); caps = Mesh().disc(np.array([.0353, 0, 0]), [1, 0, 0], rad[-1]*1.0, 40).disc(np.array([-.0353, 0, 0]), [-1, 0, 0], rad[-1]*1.0, 40); b.mesh("bandage", [prim(b, roll, lin), prim(b, caps, side)])
    g = Gltf(SRC+"wooden_axe_03/wooden_axe_03.gltf"); b.mesh("hatchet", [prim(b, scan("wooden_axe_03", lambda n: True), b.material("hatchet", Image.open(g.image(0)), Image.open(g.image(0, "normalTexture")), .75))]); print("hatchet", size("wooden_axe_03", names("wooden_axe_03")[0]).round(2)); b.save(OUT+"items/items.glb")

def ground(rng):
    # ---- ground: colour with height in alpha, normal with roughness in alpha
    os.makedirs(OUT+"ground", exist_ok=True)
    for name, src, tint, sat, gain in (("grass", "forrest_ground_01", (.80, .90, .56), .72, .60), ("forest", "forest_leaves_03", (1., .93, .80), .7, .95), ("rock", "rock_face_03", (.92, .98, 1.04), .28, .88), ("shore", "river_small_rocks", (1, 1, 1), .8, .85)):
        c = graded(tex(src+"/diffuse.jpg"), tint, sat, gain).convert("RGBA"); hgt = np.asarray(tex(src+"/displacement.jpg", mode="L"), float); hgt = (hgt-hgt.min())/np.ptp(hgt)*255; c.putalpha(Image.fromarray(hgt.astype(np.uint8))); c.save(OUT+f"ground/{name}_colour.png"); n = tex(src+"/nor_gl.jpg").convert("RGBA"); n.putalpha(tex(src+"/rough.jpg", mode="L")); n.save(OUT+f"ground/{name}_normal.png")

PARTS = {f.__name__: f for f in (foliage_fir, foliage_broadleaf, foliage_grass, foliage_reeds, trees, plants, rocks, items, ground)}
if __name__ == "__main__":
    # The parts do not depend on each other, so they are built side by side.
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4) as pool:
        for job in [pool.submit(PARTS[n], np.random.default_rng(20261228)) for n in (sys.argv[1:] or PARTS)]: job.result()
