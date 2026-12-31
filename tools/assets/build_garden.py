#!/usr/bin/env python3
"""Builds everything for the garden: assets/items/garden.glb and the pictures of the crops.

All shapes and the pictures of barley, turnip and bean leaves are our own. Soil and wood
come from the same scans as the ground and the tools.
"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(__file__))
from build_nature import Mesh, OUT, bleed, beside, end_grain, graded, lump, merge, prim, rot, save_card, scan, tex, unit
from build_crafted import HOLD, V, broth, cross_lash, handle, knapped, lathe, liquid, moved, rope, wound, wrap
from glb import Builder
q = np.random.default_rng

# ---- pictures ------------------------------------------------------------------
def finish(pic):
    a = np.asarray(pic, np.float32)/255; m = a[..., 3:]; half = lambda x: (x[0::2, 0::2]+x[1::2, 0::2]+x[0::2, 1::2]+x[1::2, 1::2])/4; return bleed(half(a[..., :3]*m), half(m))
def shade(c, g): return tuple(int(v) for v in np.clip(np.array(c)*g, 0, 255))+(255,)
def blade(draw, x, y, lean, tall, wide, colour, g, bend=1.):
    """A long leaf that bends over. Returns its middle line."""
    t = np.linspace(0, 1, 26); cx = x+lean*(.4*t+.6*t**2); cy = y-tall*(t-.30*bend*t**3); w = wide*np.sin(np.pi*np.clip(t*.82+.16, 0, 1))**.8*(1-t**6); draw.polygon(list(zip(cx-w, cy))+list(zip(cx+w, cy))[::-1], fill=shade(colour, g)); draw.polygon(list(zip(cx-w, cy))+list(zip(cx, cy))[::-1], fill=shade(colour, g*.80)); return cx, cy
def barley(rng, ears):
    cards = []
    for k in range(2):
        W, H = 768, 1024; pic = Image.new("RGBA", (W, H)); n = 34
        for i in range(n):
            layer = Image.new("RGBA", (W, H)); d = ImageDraw.Draw(layer); g = .52+.55*i/n+rng.normal(0, .05); x = W*(.5+rng.normal(0, .15)); lean = rng.normal(0, .10)*W+(x-W/2)*.35; tall = H*rng.uniform(.52, .70); leaf = (104, 132, 58)
            for _ in range(2): blade(d, x+rng.normal(0, 8), H-tall*rng.uniform(0, .45), rng.normal(0, .24)*W, H*rng.uniform(.26, .42), rng.uniform(6, 11), leaf, g*rng.uniform(.85, 1.1), rng.uniform(.6, 1.7))
            t = np.linspace(0, 1, 18); cx = x+lean*t**2; cy = H-tall*t; d.line(list(zip(cx, cy)), fill=shade((126, 142, 74), g), width=6)
            if ears:
                a = np.arctan2(cy[-1]-cy[-3], cx[-1]-cx[-3])+rng.normal(0, .22); c, s = np.cos(a), np.sin(a); p0 = np.array([cx[-1], cy[-1]]); L = rng.uniform(120, 160)
                for r in range(15):
                    f = r/14; base = p0+np.array([c, s])*L*f; w = 13*(1-.45*f)
                    for side in (-1, 1):
                        off = base+np.array([-s, c])*side*w*.65; e = off+np.array([c, s])*150*rng.uniform(.8, 1.1)+np.array([-s, c])*side*38*rng.uniform(.5, 1.3); d.line([tuple(off), tuple(e)], fill=shade((190, 176, 104), g*.95), width=3)
                for r in range(15):
                    f = r/14; base = p0+np.array([c, s])*L*f; w = 13*(1-.45*f)
                    for side in (-1, 1): off = base+np.array([-s, c])*side*w*.6; ax = np.array([c, s])*13; ay = np.array([-s, c])*7*(1-.3*f); d.polygon([tuple(off+ax*np.cos(u)+ay*np.sin(u)) for u in np.linspace(0, 6.28, 12)], fill=shade((176, 172, 92), g*(1.05 if side > 0 else .88)))
            pic.alpha_composite(layer)
        cards.append(finish(pic))
    return beside(*cards)
def turnip_leaves(rng):
    """Two lobed leaves with pale ribs."""
    cards = []
    for k in range(2):
        W, H = 512, 1024; pic = Image.new("RGBA", (W, H)); d = ImageDraw.Draw(pic); t = np.linspace(0, 1, 90); cx = W/2+np.sin(t*2.4+k)*26*t; cy = H-H*.97*t; env = np.where(t < .30, .05, np.sin(np.pi*np.clip((t-.30)/.70, 0, 1))**.55*(.55+.45*np.clip((t-.3)/.45, 0, 1))); lobes = 1-.42*np.abs(np.sin(t*np.pi*6.5+k*.8))*np.clip(1.5-t*1.5, 0, 1); w = W*.44*env*lobes+rng.normal(0, 3.5, 90)*(t > .3)
        side = lambda s: list(zip(cx+s*np.maximum(w, 7*(1-t)+1), cy-np.abs(w)*.10)); d.polygon(side(-1)+side(1)[::-1], fill=(74, 112, 40, 255)); d.polygon(side(-1)+list(zip(cx, cy))[::-1], fill=(60, 95, 34, 255))
        a = np.asarray(pic, float).copy(); blot = np.asarray(Image.fromarray((rng.random((48, 24))*255).astype(np.uint8)).resize((W, H), Image.BICUBIC), float)/255-.5; fine = rng.normal(0, 1, (H//3+1, W//3+1)).repeat(3, 0).repeat(3, 1)[:H, :W]; a[..., :3] *= (1+blot[..., None]*.42+fine[..., None]*.035); pic = Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA"); mask = pic.getchannel("A").copy(); d = ImageDraw.Draw(pic)
        for i in range(30, 86, 6):
            for s in (-1, 1): e = (cx[i]+s*w[i]*.86, cy[i]-w[i]*.62); m = ((cx[i]+e[0])/2, (cy[i]+e[1])/2+12); d.line([(cx[i], cy[i]), m, e], fill=(122, 150, 78, 255), width=5); [d.line([m, (m[0]+s*rng.uniform(14, 44), m[1]-rng.uniform(-6, 48))], fill=(98, 130, 60, 255), width=3) for _ in range(2)]
        for i in range(89): d.line([(cx[i], cy[i]), (cx[i+1], cy[i+1])], fill=(168, 178, 122, 255), width=int(15*(1-t[i])+4))
        stalk = Image.new("L", (W, H)); ds = ImageDraw.Draw(stalk); [ds.line([(cx[i], cy[i]), (cx[i+1], cy[i+1])], fill=255, width=int(15*(1-t[i])+4)) for i in range(89)]; pic.putalpha(Image.fromarray(np.maximum(np.asarray(mask), np.asarray(stalk)))); cards.append(finish(pic))
    return beside(*cards)
def bean_vine(rng):
    """Bean plants on a stick: leaves in threes, and pods on the right-hand card."""
    cards = []
    for k in range(2):
        W, H = 512, 1024; pic = Image.new("RGBA", (W, H)); d = ImageDraw.Draw(pic); d.line([(W/2+6, H), (W/2-4, 20)], fill=(104, 84, 60, 255), width=13); d.line([(W/2+2, H), (W/2-8, 20)], fill=(138, 114, 84, 255), width=4); t = np.linspace(0, 1, 80); d.line(list(zip(W/2+np.sin(t*24)*13, H-t*H*.96)), fill=(96, 122, 56, 255), width=7); spots = [(f, s) for f in np.linspace(.05, .95, 19) for s in (-1, 1)]
        for j in rng.permutation(len(spots)):
            f, s = spots[j]; reach = W*rng.uniform(.10, .30)*(1.1-.55*f); c = np.array([W/2+s*reach, H-f*H*.93-rng.uniform(0, 30)]); d.line([(W/2, H-f*H*.93+16), tuple(c)], fill=(100, 126, 58, 255), width=4); g = rng.uniform(.66, 1.12)
            for leaf in range(3):
                an = -np.pi/2+(leaf-1)*1.05+rng.normal(0, .25)+s*.3; L = rng.uniform(62, 88)*(1.12-.4*f); u = np.linspace(0, 1, 16); wide = L*.36*np.sin(np.pi*u**.72)**.9; ax, ay = np.array([np.cos(an), np.sin(an)]), np.array([-np.sin(an), np.cos(an)]); mid = c+np.outer(u*L, ax); l, r = mid+wide[:, None]*ay, mid-wide[:, None]*ay; col = (82, 118, 46); d.polygon([tuple(p) for p in l]+[tuple(p) for p in r[::-1]], fill=shade(col, g)); d.polygon([tuple(p) for p in l]+[tuple(p) for p in mid[::-1]], fill=shade(col, g*.84)); d.line([tuple(p) for p in mid], fill=shade((126, 154, 84), g), width=3); [d.line([tuple(mid[i]), tuple(mid[i]+(e*wide[i]*.8)*ay+ax*L*.10)], fill=shade((104, 138, 64), g), width=2) for i in (3, 6, 9) for e in (-1, 1)]
        if k == 1:
            for _ in range(15): f = rng.uniform(.10, .84); s = rng.choice([-1, 1]); p = np.array([W/2+s*W*rng.uniform(.04, .24), H-f*H*.93]); L = rng.uniform(88, 128); u = np.linspace(0, 1, 14); x = p[0]+s*np.sin(u*1.7)*16; y = p[1]+u*L; w = 9*np.sin(np.pi*np.clip(u*.94+.05, 0, 1))**.5+1.5*np.sin(u*27); g = rng.uniform(.85, 1.15); d.polygon(list(zip(x-w, y))+list(zip(x+w, y))[::-1], fill=shade((150, 162, 84), g)); d.line(list(zip(x-w*.4, y)), fill=shade((190, 198, 124), g), width=3)
        cards.append(finish(pic))
    return beside(*cards)

# ---- plants --------------------------------------------------------------------
UP = lambda P: np.tile([0, 1., 0], (len(P), 1))
def tuft(seed, n, tall, wide, spread, which, sway=.6, seg=2):
    g = Mesh(); r = q(seed)
    for j in range(n): an = j*np.pi/n+r.normal(0, .2); k = which(j, r); g.card(V(r.normal(0, spread), -.03, r.normal(0, spread)), V(r.normal(0, .06), 1, r.normal(0, .06)), V(np.cos(an), 0, np.sin(an)), tall*r.uniform(.88, 1.1), wide*r.uniform(.9, 1.1), (.5*k+.01, .01, .5*k+.49, .985), 0, UP, (0, sway), r.random(), seg, .5)
    return g
def rosette(seed, n, length, lift):
    """Leaves that rise from one point and bend outwards."""
    g = Mesh(); r = q(seed)
    for j in range(n):
        an = j*2.4+r.normal(0, .2); up = lift*r.uniform(.8, 1.15)*(1-.35*j/n); d = V(np.cos(an)*np.cos(up), np.sin(up), np.sin(an)*np.cos(up)); k = j % 2; L = length*r.uniform(.8, 1.1); g.card(V(np.cos(an), 0, np.sin(an))*.012, d, V(-np.sin(an), 0, np.cos(an)), L, L*.52, (.5*k+.01, .01, .5*k+.49, .985), .42, lambda P: unit(P*[.6, 0, .6]+[0, 1, 0]), (0, .35), r.random(), 4, .55)
    return g

def build():
    rng = q(91); save_card("barley", barley(rng, True)); save_card("barley_young", barley(rng, False)); save_card("turnip", turnip_leaves(rng)); save_card("bean", bean_vine(rng)); b = Builder()
    soil = b.material("garden_soil", graded(tex("forrest_ground_01/diffuse.jpg", 512), (.98, .82, .66), .55, .82), tex("forrest_ground_01/nor_gl.jpg", 512), .98); crumb = b.material("compost", graded(tex("forest_leaves_03/diffuse.jpg", 512), (.90, .78, .62), .6, .50), tex("forest_leaves_03/nor_gl.jpg", 512), 1.); bark = b.material("bark", graded(tex("pine_bark/diffuse.jpg", 512), (.92, .86, .82), .55, .85), tex("pine_bark/nor_gl.jpg", 512), .95)
    peeled = b.material("peeled_wood", graded(tex("bark_brown_02/diffuse.jpg", 512), (1.25, 1.02, .78), .45, 1.05), tex("bark_brown_02/nor_gl.jpg", 512), .82); end = b.material("cut_end", end_grain(rng), rough=.9); rock = b.material("ground_stone", graded(tex("aerial_rocks_02/diffuse.jpg", 512), (.82, .86, .92), .25, .85), tex("aerial_rocks_02/nor_gl.jpg", 512), .8); cord = b.material("cord", rough=.95, factor=(.30, .225, .115, 1)); carved = b.material("carved_wood", graded(tex("raw_plank_wall/diffuse.jpg", 512).crop((0, 20, 512, 84)).resize((512, 512), Image.LANCZOS), (.80, .62, .44), .9, .72), None, .62)
    leaves = lambda name: b.material(name+"_leaves", double=True)
    # ---- the bed: two raised rows with a furrow between them, crumbling at the edge
    r = q(5); nx, nz = 58, 32; X, Z = np.meshgrid(np.linspace(-.99, .99, nx), np.linspace(-.56, .56, nz)); rough = sum(np.asarray(Image.fromarray((r.random((k, k*2))*255).astype(np.uint8)).resize((nx, nz), Image.BICUBIC), float)/255*a for k, a in ((4, .5), (9, .3), (16, .3)))-.55
    edge = np.clip(np.minimum((.99-np.abs(X))/.17, (.56-np.abs(Z))/.15), 0, 1); edge = edge*edge*(3-2*edge); Y = -.07+edge*(.165+.045*np.cos(Z/.28*np.pi)**1*-1*(np.abs(Z) < .56)+rough*.075); P = np.stack([X+rough*.02, Y, Z+rough*.03], -1).reshape(-1, 3); gx = np.gradient(Y, axis=1)/np.gradient(X, axis=1); gz = np.gradient(Y, axis=0)/np.gradient(Z, axis=0); N = unit(np.stack([-gx, np.ones_like(gx), -gz], -1).reshape(-1, 3)); T = np.array([(i*nx+j, i*nx+j+1, (i+1)*nx+j, i*nx+j+1, (i+1)*nx+j+1, (i+1)*nx+j) for i in range(nz-1) for j in range(nx-1)]).reshape(-1, 3); bed = Mesh().add(P, N, P[:, [0, 2]]*.95, wound(P, N, T))
    for _ in range(120):
        x, z = r.uniform(-.93, .93), r.uniform(-.50, .50); y = Y[int((z+.56)/1.12*(nz-1)), int((x+.99)/1.98*(nx-1))]; s = r.uniform(.008, .030)*(1.35 if abs(x) > .8 or abs(z) > .42 else 1); p, n, u, t = lump(r, V(1, .75, .9)*s, 6, .3, 9); k = rot([0, 1, 0], r.random()*6.28); bed.add(p@k.T+[x, y+s*.35, z], n@k.T, u*.12+r.random(2), t)
    b.mesh("garden_bed", [prim(b, bed, soil)])
    # ---- crops, young to ripe
    b.mesh("barley_young", [prim(b, tuft(11, 3, .42, .34, .035, lambda j, r: r.integers(2)), leaves("barley_young"), True)]); b.mesh("barley_ripe", [prim(b, tuft(12, 4, .92, .62, .045, lambda j, r: r.integers(2), .8, 3), leaves("barley"), True)])
    b.mesh("turnip_small", [prim(b, rosette(21, 4, .13, 1.0), leaves("turnip"), True)]); b.mesh("turnip_leafy", [prim(b, rosette(22, 8, .30, 1.12), leaves("turnip"), True)])
    pale = b.material("turnip_skin", turnip_skin(), rough=.5); body = lathe([(0, -.075), (.006, -.055), (.020, -.045), (.046, -.022), (.054, .004), (.047, .028), (.026, .042), (0, .046)], 26, (1, 6.5), .02, 3); b.mesh("turnip_ripe", [prim(b, rosette(23, 10, .34, 1.15), leaves("turnip"), True), prim(b, moved(body, at=(0, .012, 0), scale=1.25), pale)])
    b.mesh("bean_small", [prim(b, tuft(31, 2, .30, .16, .01, lambda j, r: 0, .4), leaves("bean"), True)]); b.mesh("bean_vine", [prim(b, tuft(32, 3, .85, .44, .012, lambda j, r: 0, .3, 3), leaves("bean"), True)]); b.mesh("bean_ripe", [prim(b, tuft(33, 3, 1.15, .58, .012, lambda j, r: 1, .3, 3), leaves("bean"), True)])
    # ---- the compost heap: a crib of sticks full of leaves and earth
    crib, ends = Mesh(), Mesh(); r = q(41)
    for lay in range(5):
        for s in (-1, 1): w = r.uniform(.026, .034); y = .03+lay*.075+(.037 if lay % 1 else 0); a, c = V(-.58+r.normal(0, .02), y, s*.45), V(.58+r.normal(0, .02), y+r.normal(0, .008), s*.45); crib.tube([a, (a+c)/2+r.normal(0, .008, 3), c], [w, w*.98, w*.9], 9, (1, .4)); ends.disc(a, a-c, w, 9).disc(c, c-a, w*.9, 9); a, c = V(s*.45, y+.038, -.58+r.normal(0, .02)), V(s*.45, y+.038+r.normal(0, .008), .58+r.normal(0, .02)); crib.tube([a, (a+c)/2+r.normal(0, .008, 3), c], [w, w*.98, w*.9], 9, (1, .4)); ends.disc(a, a-c, w, 9).disc(c, c-a, w*.9, 9)
    p, n, u, t = lump(r, V(.47, .30, .47), 22, .16, 16); p[:, 1] = np.maximum(p[:, 1], -.10); heap = Mesh().add(p+[0, .24, 0], n, p[:, [0, 2]]*1.3+p[:, [1]]*.8, t)
    for _ in range(70): an = r.random()*6.28; rr = .40*np.sqrt(r.random()); s = r.uniform(.012, .035); pp, nn, uu, tt = lump(r, V(1, .6, .8)*s, 5, .3, 8); heap.add(pp+[np.cos(an)*rr, .24+.295*np.sqrt(max(1-(rr/.47)**2, 0))-s*.2, np.sin(an)*rr], nn, uu*.15+r.random(2), tt)
    b.mesh("compost_heap", [prim(b, heap, crumb), prim(b, crib, bark), prim(b, ends, end)])
    # ---- things that are carried
    p, h, e = handle(.74, .0160, .0165, 17); hoe = moved(knapped(61, lambda y: (-(.040+.018*y), .040+.018*y), .175, .026, 10, 9, .20), rot([1, 0, 0], np.pi/2+.42), (0, .665, HOLD-.030)); b.mesh("stone_hoe", [prim(b, h, peeled), prim(b, e, end), prim(b, hoe, rock), prim(b, merge(cross_lash((0, .660, HOLD), .030, .034, 5), wrap((0, .612, HOLD), .0200, .030, 5)), cord)])
    def pile(seed, count, size, radius, squash, colour, name, rough=.6, wobble=0.):
        m = Mesh(); r = q(seed)
        for i in range(count):
            lay = i/count; rr = radius*np.sqrt(r.random())*(1-.55*lay); an = r.random()*6.28; y = size[1]+max(0, (1-(rr/radius)**2))*radius*squash*lay; k = rot([0, 1, 0], r.random()*6.28)@rot([0, 0, 1], r.normal(0, .3)); pp, nn, uu, tt = lump(r, V(*size)*r.uniform(.85, 1.12), 7, wobble, 6); m.add(pp@k.T+[np.cos(an)*rr, y, np.sin(an)*rr], nn@k.T, uu, tt)
        return prim(b, m, b.material(name, rough=rough, factor=(*colour, 1)))
    b.mesh("barley_grain", [pile(3, 340, (.0062, .0026, .0027), .062, .62, (.56, .38, .15), "barley_grain", .7)]); b.mesh("turnip_seeds", [pile(4, 300, (.0030, .0029, .0030), .040, .55, (.10, .035, .022), "turnip_seed", .55)]); b.mesh("beans", [pile(5, 74, (.0125, .0068, .0078), .055, .62, (.46, .20, .12), "bean_seed", .35)])
    r = q(9); mound = Mesh()
    for i in range(170): lay = i/170; rr = .085*np.sqrt(r.random())*(1-.6*lay); an = r.random()*6.28; s = r.uniform(.008, .020); pp, nn, uu, tt = lump(r, V(1, .8, .9)*s, 6, .35, 9); mound.add(pp+[np.cos(an)*rr, s*.6+.055*(1-(rr/.085)**2)*lay, np.sin(an)*rr], nn, uu*.10+r.random(2), tt)
    b.mesh("compost", [prim(b, mound, crumb)])
    crown = b.material("turnip_crown", Image.open(OUT+"foliage/turnip.png"), rough=.7, alpha=.4, double=True); lay_ = lambda m, a, at, s=1.: moved(m, rot([0, 1, 0], a)@rot([0, 0, 1], -np.pi/2+.10), at, s); one = merge(moved(rosette(51, 6, .20, 1.32), at=(0, .040, 0))); b.mesh("turnip", [prim(b, merge(lay_(body, .1, (0, .052, 0)), lay_(body, -.35, (-.015, .045, .105), .86)), pale), prim(b, merge(lay_(one, .1, (0, .052, 0)), lay_(one, -.35, (-.015, .045, .105), .86)), crown)])
    roast = b.material("turnip_roast", roasted_skin(), rough=.55); b.mesh("roasted_turnip", [prim(b, merge(moved(body, rot([0, 0, 1], .5), (0, .05, 0)), moved(body, rot([1, 0, 0], .7), (.075, .046, .055), .85), moved(body, rot([0, 0, 1], -.6), (-.02, .046, .095), .85)), roast)])
    crust = bread(); br = b.material("flatbread", crust, rough=.85); r = q(12); discs = Mesh()
    for i in range(3): w = lathe([(0, .013), (.05, .014), (.078, .012), (.088, .006), (.086, .001), (.06, 0), (0, 0)], 34, (1, 1), .05, i); pp, nn, uu, tt, cc = w.out(); pp = pp+np.outer(np.sin(pp[:, 0]*38+i)*np.cos(pp[:, 2]*31), [0, .0028, 0]); discs.add(pp@rot([0, 1, 0], i*1.3).T+[r.normal(0, .010), i*.0150, r.normal(0, .010)], nn@rot([0, 1, 0], i*1.3).T, .5+pp[:, [0, 2]]*5.2, tt)
    b.mesh("flatbread", [prim(b, discs, br)])
    outer = [(.0, .0), (.030, .0), (.036, .003), (.055, .017), (.068, .036), (.074, .056), (.0755, .066)]; inner = [(.0755, .066), (.0735, .0685), (.0700, .0660), (.0670, .052), (.058, .032), (.042, .018), (.022, .012), (.0, .011)]; bowl = merge(lathe(outer, 36, (2, 5), .018, 2), lathe(inner, 36, (2, 5), .018, 2))
    def bits(seed, n, size, y, spread, squash=.55):
        r = q(seed); m = Mesh()
        for i in range(n): rr = spread*np.sqrt((i+.5)/n); pp, nn, uu, tt = lump(r, V(1, squash, .7)*size*r.uniform(.8, 1.2), 7, .15, 8); k = rot([0, 1, 0], r.random()*6.28); m.add(pp@k.T+[np.cos(i*2.4)*rr, y+size*.1, np.sin(i*2.4)*rr], nn@k.T, uu, tt)
        return m
    b.mesh("barley_porridge", [prim(b, bowl, carved), prim(b, liquid(.0672, .053), b.material("porridge", broth(8, (.42, .31, .16), (.66, .54, .34)), rough=.55)), prim(b, bits(7, 90, .0048, .053, .060), b.material("cooked_grain", rough=.5, factor=(.60, .45, .24, 1)))]); b.mesh("bean_stew", [prim(b, bowl, carved), prim(b, liquid(.0672, .053), b.material("bean_broth", broth(6, (.17, .07, .03), (.38, .18, .08)), rough=.2)), prim(b, bits(8, 26, .0095, .053, .056), b.material("cooked_bean", rough=.3, factor=(.36, .13, .07, 1))), prim(b, bits(10, 7, .0125, .053, .048, .7), b.material("cooked_turnip", rough=.4, factor=(.66, .56, .34, 1)))])
    # A spoon as it lies in the right hand: the palm is where it begins, the bowl is up, hollow towards -X.
    dip_ = [(.0, -1.), (.50, -.86), (.86, -.48), (1., 0.)]; hollow = [(1., 0.), (.90, .03), (.76, -.38), (.44, -.68), (.0, -.78)]; spoon = Mesh()
    for line in (dip_, hollow): P_, N_, U_, T_, *_c = lathe(line, 20, (1, 1), 0., 3).out(); S_ = V(.0185, .0105, .0265); P_, N_ = P_*S_, unit(N_/S_); spoon.add(np.stack([-P_[:, 1], P_[:, 2]+.125, P_[:, 0]], 1), np.stack([-N_[:, 1], N_[:, 2], N_[:, 0]], 1), U_, T_[:, ::-1])
    stem = [V(.001, .103, 0), V(.0045, .085, 0), V(.0035, .04, .001), V(.0, -.01, .001), V(-.002, -.058, 0)]; spoon.tube(stem, [.0042, .0044, .0042, .0050, .0058], 9, (1, .5)); spoon.disc(stem[-1], V(0, -1, 0), .0058, 9)
    b.mesh("spoon", [prim(b, spoon, carved)]); P_, N_, U_, T_, *_c = lathe([(0., .16), (.45, .12), (.88, -.08)], 14, (1, 1), 0., 3).out(); full = Mesh(); full.add(np.stack([-P_[:, 1]*.011, P_[:, 2]*.0265+.125, P_[:, 0]*.0185], 1), unit(np.stack([-N_[:, 1], N_[:, 2]*.4, N_[:, 0]*.4], 1)), U_, T_[:, ::-1])
    b.mesh("spoonful", [prim(b, full, b.material("spoonful", rough=.5, factor=(.5, .4, .25, 1)))])
    b.save(OUT+"items/garden.glb")

def turnip_skin():
    """White below, purple where the sun reached it."""
    r = q(77); y, x = np.mgrid[0:256, 0:256]/255.; swirl = np.asarray(Image.fromarray((r.random((9, 14))*255).astype(np.uint8)).resize((256, 256), Image.BICUBIC), float)/255-.5; f = np.clip((.62-y)*5.5+swirl*1.6, 0, 1)[..., None]; c = V(.86, .82, .70)*(1-f)+V(.44, .13, .30)*f; c *= (1+.06*np.sin(y*150+swirl*9)[..., None]); c *= np.clip(1-np.abs(y-.02)*0, .4, 1)[..., None]; return Image.fromarray((c*255).clip(0, 255).astype(np.uint8)[::-1])
def roasted_skin():
    """Golden, browned in patches, with a last touch of purple around the top."""
    r = q(79); y, x = np.mgrid[0:256, 0:256]/255.
    n = sum(np.asarray(Image.fromarray((r.random((k, k))*255).astype(np.uint8)).resize((256, 256), Image.BICUBIC), float)/255*a for k, a in ((5, .5), (13, .35), (36, .15)))
    top = np.clip((.30-y)*4+(n-.5)*1.5, 0, 1)[..., None]; burnt = np.clip((n-.55)*6, 0, 1)[..., None]
    c = V(.90, .70, .38)*(1-top)+V(.62, .34, .30)*top; c *= 1-.18*n[..., None]; c = c*(1-burnt*.75)+V(.36, .19, .08)*burnt*.75
    return Image.fromarray((c*255).clip(0, 255).astype(np.uint8)[::-1])
def bread():
    r = q(78); y, x = np.mgrid[0:256, 0:256]/127.5-1; d = np.hypot(x, y); n = sum(np.asarray(Image.fromarray((r.random((k, k))*255).astype(np.uint8)).resize((256, 256), Image.BICUBIC), float)/255*a for k, a in ((6, .5), (15, .3), (40, .2))); c = V(.70, .50, .28)*(1-.25*n[..., None]); burnt = np.clip((n-.56)*7, 0, 1)[..., None]*np.clip(1.1-d, 0, 1)[..., None]; return Image.fromarray(((c*(1-burnt*.72))*255).clip(0, 255).astype(np.uint8))

if __name__ == "__main__": build()
