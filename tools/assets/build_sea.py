#!/usr/bin/env python3
"""Everything for life below the water: assets/items/sea.glb with oysters, ice, the net and the
still, assets/nature/sea.glb with kelp, oyster beds and pondweed, and two leaf pictures.

All shapes and pictures are our own; wood and stone come from the same scans as elsewhere.
Things lie on the ground at y 0. The net floats: the water is at y 0 and it hangs along X.
"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from build_nature import Mesh, OUT, bleed, end_grain, graded, lump, merge, prim, rot, save_card, tex, unit
from build_crafted import V, lathe, liquid, moved, rope, wound, wrap
from build_building import board, pole
from build_finds import smooth
from build_places import clay_picture
from build_shore import any_turn, blades, cloudy, line, turns
from glb import Builder, normals
q = np.random.default_rng

# ---- pictures ---------------------------------------------------------------------
def kelp_card(r, n=512):
    """Three long straps with crimped edges, lit from behind like in shallow water."""
    img = np.zeros((n, n, 4), float); y, x = np.mgrid[0:n, 0:n]/n; tone = cloudy(r, n, ((5, .5), (22, .3), (80, .2)))
    for k in range(3):
        f = y[:, 0]; mid = (k+.5)/3+.012*np.sin(f*7+k*2.1); wide = (.055+.070*np.sin(np.clip((1-f)*1.02, 0, 1)*np.pi)**.45)*(1+.045*np.sin(f*58+k*2)+.035*np.sin(f*103+k)); wide[f > .92] *= 1-.6*(f[f > .92]-.92)/.08
        d = (x-mid[:, None])/wide[:, None]; inside = np.abs(d) < 1; fold = .5+.5*np.sin(y*150+np.abs(d)*5+tone*7); shade = (.55+.45*tone+.25*fold*np.abs(d)**1.5)[..., None]
        col = V(.33, .335, .075)*shade+V(.16, .15, .02)*np.exp(-(d*5)**2)[..., None]; img[inside, :3] = col[inside]; img[inside, 3] = 1
    a = img[..., 3:]; return bleed((img[..., :3]*a).astype(np.float32), a.astype(np.float32))

def pondweed_card(r, n=512):
    """Four stems with small pointed leaves on both sides."""
    img = np.zeros((n, n, 4), float); y, x = np.mgrid[0:n, 0:n]/n
    for k in range(4):
        mid = (k+.5)/4; s = np.abs(x-mid-.006*np.sin(y*14+k)) < .0045; img[s, :3] = V(.21, .24, .08); img[s, 3] = 1
        for i in range(26):
            at = .985-i*.037; side = 1 if i % 2 else -1; L = .105*(1-.35*(i/26)**2)*r.uniform(.85, 1.1); up = r.uniform(.55, .95); d = unit(np.array([side*1., -up])); c = np.array([mid+.006*np.sin(at*14+k), at]); rx, ry = x-c[0], y-c[1]; t = (rx*d[0]+ry*d[1])/L; w = np.abs(rx*-d[1]+ry*d[0]); half = .0185*np.sin(np.pi*np.clip(t, 0, 1))**.7; m = (t > 0) & (t < 1) & (w < half)
            tone = r.uniform(.75, 1.15); col = V(.20, .36, .085)*tone; img[m, :3] = col+V(.10, .10, .04)*np.exp(-(w[m]/.003)**2)[:, None]; img[m, 3] = 1
    a = img[..., 3:]; return bleed((img[..., :3]*a).astype(np.float32), a.astype(np.float32))

def net_card(r, n=512, cells=8):
    """Knotted cord in diamonds. Repeats on all sides."""
    y, x = np.mgrid[0:n, 0:n]/n*cells; u, v = x+y+.05*np.sin(2*np.pi*x), x-y+.05*np.sin(2*np.pi*y); a = np.abs((u+.5) % 1-.5); b_ = np.abs((v+.5) % 1-.5); near = np.minimum(a, b_); knot = np.hypot(a, b_)
    on = (near < .050) | (knot < .125); tone = .62+.38*np.cos((u-v)*22)*np.exp(-near*14)+.25*r.random((n, n)); col = V(.33, .265, .155)*tone[..., None]*(1-.35*(knot < .125))[..., None]; A = on.astype(float)[..., None]; return bleed((col*A).astype(np.float32), A.astype(np.float32))

def oyster_picture(r, n=256):
    """Layer upon layer, chalky grey with green and violet between."""
    y, x = np.mgrid[0:n, 0:n]/n; tone = cloudy(r, n, ((5, .45), (18, .3), (64, .25))); rings = (x*9+tone*2.2+.35*np.sin(y*19)) % 1; edge = np.clip((rings-.72)*3.6, 0, 1)
    col = (V(.40, .385, .335)*(.62+.62*tone[..., None])+V(-.05, .0, -.05)*cloudy(r, n, ((7, 1.),))[..., None])*(1-.45*edge[..., None]); return Image.fromarray((col.clip(0, 1)*255).astype(np.uint8))

def cloudy_picture(r, dark, light, n=128):
    tone = cloudy(r, n, ((5, .6), (20, .4)))[..., None]; return Image.fromarray(((dark*(1-tone)+light*tone).clip(0, 1)*255).astype(np.uint8))

def nacre(r, n=128):
    tone = cloudy(r, n, ((4, .6), (12, .4)))[..., None]; y, x = np.mgrid[0:n, 0:n]/n; scar = np.exp(-(((x-.62)/.10)**2+((y-.5)/.16)**2))[..., None]; return Image.fromarray(((V(.80, .80, .77)*(.80+.28*tone)*(1-.45*scar)+V(.03, .0, .05)*np.sin(tone*20)).clip(0, 1)*255).astype(np.uint8))

def ice_picture(r, n=256):
    """Clear at the bottom of the block, white where air was caught in it."""
    tone = cloudy(r, n, ((4, .5), (14, .3), (50, .2))); y, x = np.mgrid[0:n, 0:n]/n; veins = np.zeros((n, n))
    for _ in range(9): a, c, w = r.uniform(0, 3.1), r.uniform(.1, .9), r.uniform(.002, .006); d = np.abs((x-.5)*np.cos(a)+(y-c)*np.sin(a)+.03*np.sin((x+y)*9+a*7)); veins = np.maximum(veins, np.exp(-(d/w)**2)*r.uniform(.15, .6))
    l = np.clip((tone-.35)*2.0, 0, 1)[..., None]; col = V(.36, .53, .60)*(1-l)+V(.76, .85, .89)*l+veins[..., None]*.22; return Image.fromarray((col.clip(0, 1)*255).astype(np.uint8))

# ---- shapes -----------------------------------------------------------------------
def oyster_half(seed, long=.105, wide=.082, deep=.018, inside=False, flat=False, rows=9, cols=11):
    """One half of an oyster: hinge at x 0, uneven all around, in thick frills. Opens towards -y."""
    r = q(seed); ph = r.uniform(0, 6.3, 5); f = np.linspace(0, 1, rows); s = np.linspace(-1, 1, cols); P, U = [], []
    for k in f:
        half = wide*.5*(np.sin(np.pi*np.clip(k*.80+.10, 0, 1))**.55)*(1+.07*np.sin(k*9+ph[0]))+.004
        for w in s:
            edge = max(abs(w), k); frill = (0 if inside else .0045*np.sin(k*21+w*3+ph[1])+.0030*np.sin(k*37+ph[2]))*(1-.4*edge); lift = (deep*(.35 if flat else 1.))*np.sqrt(max(1-w*w*.94, 0))*np.sin(np.pi*np.clip(k*.72+.20, 0, 1))**.8
            P.append((k*long*(1+.05*np.sin(w*4+ph[3])), lift+frill*(.2+lift/deep)+.0045*np.sin(w*5+k*4+ph[4])*edge, w*half+.010*np.sin(k*2.6+ph[3]))); U.append((k, .5+w*.46))
    P = np.array(P); t = np.array([(i*cols+j, i*cols+j+1, (i+1)*cols+j) for i in range(rows-1) for j in range(cols-1)]+[(i*cols+j+1, (i+1)*cols+j+1, (i+1)*cols+j) for i in range(rows-1) for j in range(cols-1)]); t = wound(P, np.tile(V(0, 1, 0), (len(P), 1)), t); N = normals(P, t)
    if inside: P = P*V(.975, .78, .955)-V(0, .0014, 0); N = -N; t = t[:, ::-1]
    return Mesh().add(P, N, np.array(U), t)

def oyster(seed, at, turn, big=1., rows=8, cols=9):
    """Closed: a deep half below and a flat one above."""
    o = Mesh(); flip = np.diag([1., -1, 1])
    for s in (1, -1):
        p, n, u, t, c = oyster_half(seed, flat=s > 0, rows=rows, cols=cols).out()
        if s < 0: p, n, t = p@flip, n@flip, t[:, ::-1]
        o.add(p*big@turn.T+V(*at), n@turn.T, u, t)
    return o

def block_of_ice(seed, size):
    """Broken out of a sheet: flat above and below, with sharp uneven sides."""
    r = q(seed); n = 7; a = np.sort(np.arange(n)/n*2*np.pi+r.uniform(-.28, .28, n)); w, h, d = size; rim = np.stack([np.cos(a)*w*r.uniform(.82, 1.12, n), np.sin(a)*d*r.uniform(.82, 1.12, n)], 1)*.5; low = rim*r.uniform(.84, 1.06, (n, 1)); m = Mesh()
    def face(pts, uv): pts = np.array(pts, float); nn = unit(np.cross(pts[1]-pts[0], pts[2]-pts[0])); mid = pts.mean(0)-V(0, h/2, 0); nn = nn if nn@mid > 0 else -nn; N = np.tile(nn, (len(pts), 1)); t = np.array([(0, i, i+1) for i in range(1, len(pts)-1)]); m.add(pts, N, np.array(uv, float), wound(pts, N, t))
    face([(x, h+.004*np.sin(x*40), z) for x, z in rim], rim*3+.5); face([(x, 0, z) for x, z in low], low*3+.5)
    for i in range(n):
        j = (i+1) % n; A, B, C, D = V(low[i, 0], 0, low[i, 1]), V(low[j, 0], 0, low[j, 1]), V(rim[i, 0], h, rim[i, 1]), V(rim[j, 0], h, rim[j, 1]); mid = (A+B+C+D)/4*V(1.05, 1, 1.05)+V(0, r.uniform(-.2, .2)*h, 0); k = i*.31
        for tri, uv in (((A, B, mid), ((k, 0), (k+.3, 0), (k+.15, .2))), ((B, D, mid), ((k+.3, 0), (k+.3, .4), (k+.15, .2))), ((D, C, mid), ((k+.3, .4), (k, .4), (k+.15, .2))), ((C, A, mid), ((k, .4), (k, 0), (k+.15, .2)))): face(tri, uv)
    return m

def netting(width, tall, seed, cols=22, rows=9, belly=.16, cell=.62):
    """A net that hangs from y 0 along X, with folds and a belly."""
    r = q(seed); ph = r.uniform(0, 6.3, 4); P, U = [], []
    for i in range(rows):
        k = i/(rows-1)
        for j in range(cols): s = j/(cols-1)-.5; P.append((s*width*(1-.05*np.sin(k*np.pi)), -tall*k+.03*np.cos(s*18+ph[0])*(1-k), belly*np.sin(k*np.pi)*np.cos(s*np.pi)+.045*np.sin(s*15+k*3+ph[1])*(.3+k)+.02*np.sin(s*31+ph[2]))); U.append((s*width/cell, tall*k/cell))
    P = np.array(P); t = np.array([(i*cols+j, i*cols+j+1, (i+1)*cols+j) for i in range(rows-1) for j in range(cols-1)]+[(i*cols+j+1, (i+1)*cols+j+1, (i+1)*cols+j) for i in range(rows-1) for j in range(cols-1)]); return Mesh().add(P, normals(P, t), np.array(U), t)

def fish(at, turn, long, deep=.23, seed=0):
    """A plain silver fish that hangs in the net: belly, back, tail and fins."""
    f = np.linspace(0, 1, 13); high = long*deep*.5*np.sin(np.pi*np.clip(f*.90+.055, 0, 1))**.72+.002; P, N, U, T = [], [], [], []; k = 12
    for i, x in enumerate(f):
        for j in range(k+1): a = j/k*2*np.pi; P.append(((x-.5)*long*.84, np.cos(a)*high[i], np.sin(a)*high[i]*.50)); U.append((x, .5-.5*np.cos(a)))
    P = np.array(P); T = np.array([(i*(k+1)+j, (i+1)*(k+1)+j, i*(k+1)+j+1) for i in range(12) for j in range(k)]+[(i*(k+1)+j+1, (i+1)*(k+1)+j, (i+1)*(k+1)+j+1) for i in range(12) for j in range(k)]); out = P*V(.1, 1, 1); T = wound(P, unit(out+1e-9), T); body = Mesh().add(P, normals(P, T), np.array(U), T); fins = Mesh()
    for pts in ([(.40, .0, 0), (.56, .13, 0), (.515, 0, 0), (.56, -.13, 0)], [(-.05, .10, 0), (.08, .185, 0), (.16, .07, 0)], [(.06, -.10, 0), (.13, -.165, 0), (.19, -.06, 0)]):
        p = np.array(pts, float)*long*V(1, deep/.23, 1); fins.add(p, np.tile(V(0, 0, 1.), (len(p), 1)), np.array(pts)[:, :2]*2+.5, np.array([(0, i, i+1) for i in range(1, len(p)-1)]))
    return moved(body, turn, at), moved(fins, turn, at)

def scales(r, n=256):
    """u runs from the head to the tail, v from the back to the belly."""
    y, x = np.mgrid[0:n, 0:n]/n; tone = cloudy(r, n, ((8, .5), (40, .5))); row = .5+.5*np.sin(x*180)*np.sin(y*120); back = np.clip((.42-y+tone*.12)*4.5, 0, 1)[..., None]; col = (V(.62, .66, .68)*(.80+.18*row[..., None]+.15*tone[..., None]))*(1-back)+V(.13, .20, .21)*(.8+.5*tone[..., None])*back
    eye = np.hypot((x-.085)*1.0, (y-.40)*.55); col[eye < .020] = V(.75, .70, .45); col[eye < .011] = V(.02, .02, .02); return Image.fromarray((col.clip(0, 1)*255).astype(np.uint8))

def build():
    b = Builder(); rng = q(6); brown, brown_nor = tex("bark_brown_02/diffuse.jpg", 512), tex("bark_brown_02/nor_gl.jpg", 512); net = net_card(q(3)); fired = clay_picture(512, (.40, .235, .150), 21)
    M = {"oyster": b.material("oyster_shell", oyster_picture(q(1)), rough=.82), "nacre": b.material("nacre", nacre(q(2)), rough=.22), "flesh": b.material("oyster_flesh", rough=.25, factor=(.52, .45, .36, 1)), "cooked": b.material("oyster_cooked", rough=.42, factor=(.66, .47, .27, 1)),
         "ice": b.material("ice", ice_picture(q(4)), rough=.10), "net": b.material("net", net, rough=.95, alpha=.4, double=True), "cord": b.material("cord", rough=.95, factor=(.30, .225, .115, 1)), "float": b.material("float", graded(brown, (1.12, .98, .80), .40, .95), brown_nor, .82), "end": b.material("cut_end", end_grain(rng), rough=.9),
         "stone": b.material("ground_stone", graded(tex("aerial_rocks_02/diffuse.jpg", 512), (.82, .86, .92), .25, .7), tex("aerial_rocks_02/nor_gl.jpg", 512), .85), "fired": b.material("fired_clay", fired, rough=.86), "soot": b.material("sooty_clay", graded(fired, (.42, .40, .40), .35, .70), rough=.95), "ash": b.material("ash", rough=1., factor=(.115, .108, .10, 1)),
         "wood": b.material("bark", graded(tex("pine_bark/diffuse.jpg", 512), (.92, .86, .82), .55, .85), tex("pine_bark/nor_gl.jpg", 512), .95), "pipe": b.material("elder", graded(brown, (1.12, .98, .80), .45, .95), brown_nor, .85), "fish": b.material("silver_fish", scales(q(5)), rough=.24), "fin": b.material("silver_fin", rough=.45, factor=(.30, .36, .37, 1), double=True)}
    P = lambda name, *parts: b.mesh(name, [prim(b, m, M[k]) for k, m in parts])

    # ---- oysters: closed, and opened over the fire
    r = q(11); P("oysters", ("oyster", merge(*[(lambda w, big: oyster(60+i, V(np.cos(i*2.4)*.050*np.sqrt(min(i, 4)), .020+.036*(i > 3), np.sin(i*2.4)*.050*np.sqrt(min(i, 4)))-w@V(.052*big, 0, 0), w, big))(rot([0, 1, 0], i*1.7)@rot([1, 0, 0], r.normal(0, .16))@rot([0, 0, 1], r.normal(0, .12)), r.uniform(.98, 1.2)) for i in range(7)])))
    shells, inner, food = Mesh(), Mesh(), Mesh(); flip = np.diag([1., -1, 1])
    for i in range(5):
        w = rot([0, 1, 0], i*2.1)@rot([0, 0, 1], r.normal(0, .06)); at = V(np.cos(i*2.4)*.056*np.sqrt(i), .021+.006*i, np.sin(i*2.4)*.056*np.sqrt(i))-w@V(.057, 0, 0)
        for m, o in ((shells, oyster_half(70+i)), (inner, oyster_half(70+i, inside=True))): p, n, u, t, c = o.out(); m.add(p@flip@w.T*1.1+at, n@flip@w.T, u, t[:, ::-1])
        g = lump(r, V(.030, .0085, .021), 9, .14, 10); food.add((g[0]+V(.058, -.006, .003))@w.T*1.1+at, g[1]@w.T, g[2], g[3])
    P("roasted_oysters", ("oyster", shells), ("nacre", inner), ("cooked", food))

    # ---- ice, as it comes out of a hole
    P("ice", ("ice", merge(moved(block_of_ice(1, (.25, .105, .19)), rot([0, 1, 0], .3), (-.03, 0, -.02)), moved(block_of_ice(2, (.15, .085, .13)), rot([0, 1, 0], 1.2)@rot([0, 0, 1], .10), (.135, .004, .060)), moved(block_of_ice(3, (.13, .075, .11)), rot([1, 0, 0], .22), (-.01, .098, .01)))))

    # ---- the net: folded for the pack, hanging in the water, and with a catch in it
    r = q(12); heap = Mesh()
    for i in range(9):
        # Folds laid over each other.
        n = 15; m = 7; Q, U = [], []; a = i*.9
        for j in range(m):
            for k in range(n): s, g = k/(n-1)-.5, j/(m-1)-.5; Q.append((s*.56, .020+.015*i+.030*np.sin(s*17+g*6+i*2)*(1-abs(s))+.016*np.cos(g*15+i)-.03*(abs(s)*2)**3, g*.36+.03*np.sin(s*9+i))); U.append((s*1.15+i*.3, g*.75))
        Q = np.array(Q); t = np.array([(j*n+k, j*n+k+1, (j+1)*n+k) for j in range(m-1) for k in range(n-1)]+[(j*n+k+1, (j+1)*n+k+1, (j+1)*n+k) for j in range(m-1) for k in range(n-1)]); t = wound(Q, np.tile(V(0, 1, 0), (len(Q), 1)), t); heap = merge(heap, moved(Mesh().add(Q, normals(Q, t), np.array(U), t), rot([0, 1, 0], a*.35))) if i else moved(Mesh().add(Q, normals(Q, t), np.array(U), t))
    def cork(at, turn, big=1.): L, R = .105*big, .034*big; way = [V(0, 0, z) for z in np.linspace(-L/2, L/2, 5)]; body = Mesh().tube(way, np.array([.72, .96, 1., .96, .72])*R, 12, (1, .5)); ends = Mesh().disc(way[0], [0, 0, -1], R*.72, 12).disc(way[-1], [0, 0, 1], R*.72, 12); return moved(body, turn, at), moved(ends, turn, at)
    corks = [cork((np.cos(i*1.3)*.17, .155+.012*np.sin(i*2), np.sin(i*1.3)*.10), rot([0, 1, 0], i*1.1)@rot([1, 0, 0], .2*np.sin(i))) for i in range(6)]; a = np.linspace(0, 2*np.pi*2.6, 90); coil = line(np.stack([np.cos(a)*(.21+.012*np.sin(a*.7)), .13+.010*np.sin(a*1.3)+.004*a, np.sin(a)*(.13+.01*np.cos(a*.6))], 1), .0075)
    P("fishing_net", ("net", heap), ("float", merge(*[c for c, _ in corks])), ("end", merge(*[e for _, e in corks])), ("cord", coil))
    WIDE, TALL = 3.2, 1.25; xs = np.linspace(-WIDE/2, WIDE/2, 9); wave = lambda x: .010*np.sin(x*3.1); corks = [cork((x, .004+wave(x), .02*np.sin(x*4)), rot([0, 1, 0], np.pi/2)@rot([1, 0, 0], .05*np.sin(x*9)), 2.0 if i in (0, 8) else 1.15) for i, x in enumerate(xs)]; top = np.linspace(-WIDE/2-.05, WIDE/2+.05, 60); ropes = [line(np.stack([top, -.012+wave(top), .02*np.sin(top*4)], 1), .0065)]
    low = np.linspace(-WIDE/2, WIDE/2, 60); foot_z = lambda x: .045*np.sin(x/WIDE*15+3)*1.0; ropes.append(line(np.stack([low, -TALL+.012*np.cos(low*7), foot_z(low)], 1), .0065)); weights = Mesh()
    for x in np.linspace(-WIDE/2+.08, WIDE/2-.08, 7): g = lump(r, V(.052, .040, .046), 9, .25, 10); weights.add(g[0]+V(x, -TALL-.035, foot_z(x)), g[1], g[2]*.4, g[3]); ropes.append(turns((x, -TALL-.030, foot_z(x)), .050, .014, 1.6, (1, 0, 0), .0055))
    for s in (-1, 1): ropes.append(line([(s*(WIDE/2+.04), -.02, 0), (s*(WIDE/2+.16), -.5, .05), (s*(WIDE/2+.22), -1.0, .02), (s*(WIDE/2+.24), -TALL-.05, 0)], .0065)); g = lump(r, V(.095, .070, .085), 11, .25, 12); weights.add(g[0]+V(s*(WIDE/2+.24), -TALL-.06, 0), g[1], g[2]*.5, g[3])
    P("net_set", ("net", netting(WIDE, TALL, 5)), ("float", merge(*[c for c, _ in corks])), ("end", merge(*[e for _, e in corks])), ("cord", merge(*ropes)), ("stone", weights)); bodies, fins = Mesh(), Mesh()
    for i, (x, y, L) in enumerate(((-1.12, -.42, .34), (-.52, -.78, .40), (-.08, -.33, .30), (.42, -.62, .37), (.98, -.36, .33), (1.18, -.86, .29))):
        m, f = fish((x, y, .16*np.sin(-y/TALL*np.pi)*np.cos(x/WIDE*np.pi)+.03), rot([0, 1, 0], .25*np.sin(i*3)+np.pi*(i % 2))@rot([0, 0, 1], .55*np.sin(i*2.3+1)), L, .24, i); bodies = merge(bodies, m) if i else m; fins = merge(fins, f) if i else f
        if i == 1: P("net_catch_few", ("fish", bodies), ("fin", fins))
    P("net_catch", ("fish", bodies), ("fin", fins))

    # ---- the still: a pot over the fire, a sealed lid, and a pipe down to a jar that stands wet
    r = q(13); ring_ = Mesh(); legs = Mesh()
    for i in range(11):
        a = i/11*2*np.pi+.18
        if abs((a-np.pi/2+np.pi) % (2*np.pi)-np.pi) < .42: continue
        g = lump(r, (.115, .080, .092), 12, .3, 12); w = rot([0, 1, 0], -a+np.pi/2); ring_.add(g[0]@w.T+V(np.cos(a)*.44, .035, np.sin(a)*.44), g[1]@w.T, g[2]*.5, g[3])
    for a in (.35, 2.65, 4.45): g = lump(r, (.085, .150, .085), 12, .22, 12); legs.add(g[0]+V(np.cos(a)*.215, .115, np.sin(a)*.215), g[1], g[2]*.5, g[3])
    pot = lathe(np.vstack([smooth([(0, .245), (.12, .250), (.225, .315), (.268, .440), (.240, .560), (.196, .610), (.210, .640)], 26), smooth([(.196, .640), (.182, .606), (.0, .560)], 6)]), 44, (4, 2.2), .012, 6); lid = lathe(smooth([(.222, .630), (.214, .668), (.160, .752), (.082, .812), (.050, .852), (.050, .905), (.040, .925), (0, .930)], 26), 40, (3, 2.2), .010, 7); seal = Mesh().tube([V(np.cos(k)*.214, .640+.006*np.sin(k*5), np.sin(k)*.214) for k in np.linspace(0, 2*np.pi, 40)], np.full(40, .020), 9, (3, .2))
    pipe_ = smooth([(.040, .880), (.200, .890), (.420, .775), (.640, .600), (.800, .462)], 22); tube_ = Mesh().tube([V(x, y, .012*np.sin(x*9)) for x, y in pipe_], np.linspace(.026, .021, 22), 12, (1, .4)); joint = merge(wrap((.066, .884, 0), .031, .050, 7, (1, .05, 0), .0040), wrap((.770, .490, 0), .027, .045, 6, (.8, -.62, 0), .0038), wrap((.450, .748, 0), .036, .030, 5, (.8, -.62, 0), .0045))
    jar = lathe(np.vstack([smooth([(0, .060), (.095, .064), (.142, .140), (.150, .240), (.110, .350), (.062, .398), (.060, .455), (.070, .470)], 24), smooth([(.056, .470), (.046, .40), (0, .36)], 5)]), 36, (3, 2.2), .012, 8); base = Mesh(); g = lump(r, (.215, .062, .195), 13, .22, 12); base.add(g[0]+V(.835, .012, 0), g[1], g[2]*.6, g[3]); jar = moved(jar, at=(.835, 0, 0)); stick, tip = pole(r, (.452, -.30, .055), (.448, .748, -.004), .021, .010, 9); fork, tip2 = pole(r, (.450, .640, .010), (.445, .800, .062), .014, .004, 8)
    bed = Mesh().disc(V(0, .012, 0), [0, 1, 0], .37, 26); P("still", ("stone", merge(ring_, legs, base)), ("ash", bed), ("soot", pot), ("fired", merge(lid, seal, jar)), ("pipe", tube_), ("cord", joint), ("wood", merge(stick, fork)), ("end", merge(tip, tip2)))
    # ---- a bottle with a letter in it, half in the sand
    r = q(14); glass = b.material("bottle_glass", graded(cloudy_picture(r, V(.10, .17, .11), V(.17, .25, .15)), gain=1.), rough=.16); wall = lathe(smooth([(0, .004), (.034, .004), (.040, .016), (.040, .125), (.034, .158), (.0165, .188), (.0145, .238), (.0185, .242), (.0185, .252), (.0135, .254)], 40), 28, (2, 1.5), .001, 5); plug = Mesh().tube([V(0, .246, 0), V(0, .272, 0)], [.0128, .0140], 14, (1, .3)).disc(V(0, .272, 0), [0, 1, 0], .0140, 14); wax = Mesh().tube([V(0, .250, 0), V(0, .262, 0)], [.0195, .0155], 14, (1, .3))
    lay = rot([0, 1, 0], .5)@rot([0, 0, 1], 1.36); b.mesh("bottle", [prim(b, moved(wall, lay, (.11, .038, 0)), glass), prim(b, moved(plug, lay, (.11, .038, 0)), M["float"]), prim(b, moved(wax, lay, (.11, .038, 0)), M["soot"])])
    b.save(OUT+"items/sea.glb"); print("items", os.path.getsize(OUT+"items/sea.glb")//1024, "KB")

    # ---- what grows on the floor of the sea and of lakes
    b = Builder(); save_card("kelp", kelp_card(q(31))); save_card("pondweed", pondweed_card(q(32))); rock_ = b.material("sea_stone", graded(tex("aerial_rocks_02/diffuse.jpg", 512), (.74, .78, .74), .35, .55), tex("aerial_rocks_02/nor_gl.jpg", 512), .85); shell_ = b.material("oyster_shell", oyster_picture(q(1)), rough=.82)
    for name, seed in (("oyster_bed_a", 81), ("oyster_bed_b", 82)):
        r = q(seed); rocks = Mesh(); tops = []; many = []
        for i in range(4): size = V(r.uniform(.24, .40), r.uniform(.12, .20), r.uniform(.20, .32))*(1.2 if i == 0 else .82); at = V(0, .02, 0) if i == 0 else V(np.cos(i*2.1+seed)*.40, 0, np.sin(i*2.1+seed)*.36); g = lump(r, size, 12, .28, 14); rocks.add(g[0]+at, g[1], g[2]*.7, g[3]); tops += [(p+at, n) for p, n in zip(g[0], g[1]) if n[1] > .35 and p[1]+at[1] > .05]
        for i in range(34): p, n = tops[r.integers(len(tops))]; side = unit(np.cross(n, r.normal(0, 1, 3))); up_ = unit(n+side*r.uniform(-.4, .5)); third = unit(np.cross(side, up_)); w = np.column_stack([unit(np.cross(up_, third)), up_, third]); many.append(oyster(200+i, p+n*.012, w, r.uniform(1.0, 1.55), 6, 7))
        b.mesh(name, [prim(b, rocks, rock_), prim(b, merge(*many), shell_)]); b.mesh(name+"_bare", [prim(b, rocks, rock_)])
    kelp, weed = b.material("kelp", double=True), b.material("pondweed", double=True)
    def stand_of(mesh, cards):
        """The leaf pictures hold a different number of strips than the seaweed."""
        p, n, u, t, c = mesh.out(); u = u.copy(); k = np.floor(u[:, 0]*4+1e-6); u[:, 0] = ((k % cards)+(u[:, 0]*4-k))/cards; return Mesh().add(p, n, u, t, c)
    for name, seed, count, tall, flat in (("kelp_a", 61, 20, 3.1, .22), ("kelp_b", 62, 15, 2.4, .10)): g = lump(q(seed), V(.22, .12, .19), 10, .28, 12); foot = Mesh().add(g[0], g[1], g[2]*.7, g[3]); b.mesh(name, [prim(b, stand_of(blades(seed, count, .30, tall, flat, .24), 3), kelp, True), prim(b, foot, rock_)])
    g = lump(q(61), V(.22, .12, .19), 10, .28, 12); foot = Mesh().add(g[0], g[1], g[2]*.7, g[3]); b.mesh("kelp_cut", [prim(b, stand_of(blades(63, 9, .22, .34, 0., .18), 3), kelp, True), prim(b, foot, rock_)])
    for name, seed, count, tall in (("pondweed_a", 71, 22, 1.15), ("pondweed_b", 72, 16, .80)): b.mesh(name, [prim(b, blades(seed, count, .42, tall, .08, .30), weed, True)])
    b.save(OUT+"nature/sea.glb"); print("nature", os.path.getsize(OUT+"nature/sea.glb")//1024, "KB")

if __name__ == "__main__": build()
