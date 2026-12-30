"""Fir twigs, boughs and trees.

A twig is drawn needle by needle. A bough is a stem with twigs along both sides. Three models
of every tree come from the same boughs: `close` has every twig, `near` shows each bough as a
picture taken of it from above and one from the side, `far` only as the one from above.
"""
import numpy as np
from PIL import Image, ImageDraw

unit = lambda v: v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
UP = np.array([0., 1., 0.])

# The picture of twigs: two of them beside each other, and a strip of bark for the stems.
TWIG_PX = (496, 1024)
TWIG_M = (.44, .90)
TWIGS = 2
SHEET = (1024, 1024)
BARK_U = (1000/1024, 1020/1024)
# The picture of boughs: two from above, the same two from the side.
TOP_PX = 392
SIDE_PX = 112
BOUGH_M = 3.0
TOP_WIDE = .74
SIDE_WIDE = .26


def twig_picture(rng, scale=4):
    """One twig from above, its tip at the top."""
    w, h = TWIG_PX[0]*scale, TWIG_PX[1]*scale
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0)); pen = ImageDraw.Draw(img); mm = h/(TWIG_M[1]*1000)
    shoots = []  # start, direction, length in millimetres, how young

    def shoot(at, angle, length, young, depth):
        steps = max(int(length/14), 3); pts = [np.array(at, float)]; bend = rng.normal(0, .0035)
        for _ in range(steps):
            pts.append(pts[-1]+np.array([np.sin(angle), -np.cos(angle)])*length/steps); angle += bend-np.sin(angle)*.012
        shoots.append((np.array(pts), length, young, depth)); return np.array(pts)

    axis = shoot((TWIG_M[0]*500, TWIG_M[1]*1000-6), rng.normal(0, .02), 850, .35, 0)
    side = 1 if rng.random() < .5 else -1; f = .12
    while f < .95:
        p = axis[min(int(f*(len(axis)-1)), len(axis)-1)]; l = min(235*(1-f)**.72+30, 235)*rng.uniform(.62, 1.12)*min(1, .45+f*3); a = side*np.radians(rng.uniform(44, 56)-10*f)
        sub = shoot(p, a, l, .35+.5*f, 1)
        if l > 105:
            for g in np.arange(.36, .9, 62/l):
                q = sub[min(int(g*(len(sub)-1)), len(sub)-1)]; shoot(q, a+(1 if rng.random() < .5 else -1)*np.radians(rng.uniform(38, 52)), l*(1-g)*.50+18, .7, 2)
        f += rng.uniform(25, 37)/850; side = -side

    dark, mid, light = np.array([31, 45, 23.]), np.array([66, 90, 41.]), np.array([126, 148, 74.])

    def needle(p, angle, length, wide, colour):
        d = np.array([np.sin(angle), -np.cos(angle)]); n = np.array([-d[1], d[0]]); p = np.asarray(p); a = p*mm; b = (p+d*length*.55)*mm; c = (p+d*length)*mm; r = wide*mm*.5
        base = tuple(int(v) for v in np.clip(colour*.78, 0, 255))+(255,); tip = tuple(int(v) for v in np.clip(colour*1.10, 0, 255))+(255,); edge = tuple(int(v) for v in np.clip(colour*1.38, 0, 255))+(255,)
        pen.polygon([tuple(a-n*r*.8), tuple(b-n*r), tuple(b+n*r), tuple(a+n*r*.8)], fill=base); pen.polygon([tuple(b-n*r), tuple(c), tuple(b+n*r)], fill=tip); pen.line([tuple(a+n*r*.2), tuple(b+n*r*.25), tuple(c)], fill=edge, width=max(int(r*.55), 1))

    # The lowest first: needles below the shoots, the bark, needles to both sides, needles on top.
    for turn in range(3):
        for pts, length, young, depth in sorted(shoots, key=lambda s: -s[3]):
            tone = mid*(1-young*.45)+light*young*.45
            if turn == 1:
                pen.line([tuple(q*mm) for q in pts], fill=(82, 62, 42, 255) if depth else (74, 55, 40, 255), width=max(int((3.4, 2.4, 1.7)[depth]*mm), 2), joint="curve")
            for s in np.arange(0, length, (1.5, 1.05, 1.7)[turn]):
                g = s/length*(len(pts)-1); i = min(int(g), len(pts)-2); p = pts[i]+(pts[i+1]-pts[i])*(g-i); d = pts[i+1]-pts[i]; a = np.arctan2(d[0], -d[1]); long_ = 16.5*(1-.35*max(0, s/length-.75)*4)*rng.uniform(.8, 1.12)*(1 if depth else .95)
                for way in (-1, 1):
                    if turn == 0: needle(p, a+way*np.radians(rng.uniform(55, 80)), long_, 1.5, dark*rng.uniform(.62, .95))
                    elif turn == 1: needle(p, a+way*np.radians(rng.uniform(36, 62)), long_, 1.45, tone*rng.uniform(.58, 1.08))
                    elif rng.random() < .75: needle(p, a+way*np.radians(rng.uniform(6, 34)), long_*rng.uniform(.45, .8), 1.4, (tone*.42+light*.58)*rng.uniform(.85, 1.22))
    return img.resize(TWIG_PX, Image.LANCZOS)


def bark_strip(rng):
    a = np.zeros((SHEET[1], 32, 4), np.uint8); a[..., 3] = 255; g = rng.normal(0, 1, (SHEET[1], 32)); g = (g+np.roll(g, 1, 0)+np.roll(g, 2, 0))/2.2
    round_ = 1-.45*np.abs(np.linspace(-1, 1, 32))**2; a[..., :3] = np.clip(np.array([92, 72, 54.])*(round_[None, :, None])*(1+g[..., None]*.16), 0, 255); return Image.fromarray(a, "RGBA")


def twig_sheet(rng):
    sheet = Image.new("RGBA", SHEET, (0, 0, 0, 0))
    for i in range(TWIGS): sheet.paste(twig_picture(rng), (i*TWIG_PX[0], 0))
    sheet.paste(bark_strip(rng), (SHEET[0]-32, 0)); return sheet


def twig_uv(pick): return (pick*TWIG_PX[0]+3)/SHEET[0], .004, ((pick+1)*TWIG_PX[0]-3)/SHEET[0], .996


def make_bough(rng, length=BOUGH_M):
    """Twigs of a bough in its own space: x along it, y up, z to the side, all as shares of its length."""
    twigs = []; count = 11 if length > 2 else (8 if length > 1.2 else 5); L = 1.
    for i in range(count):
        f = .13+.80*(i/(count-1))**.92
        for way in (-1, 1):
            g = f+rng.uniform(-.03, .03); reach = (.40*(1-g)**.62*min(1, .50+g*2.2)+.06)*rng.uniform(.70, 1.14); a = np.radians(rng.uniform(46, 60)-16*g); lift = rng.uniform(-.24, .10)
            d = unit(np.array([np.cos(a), lift, way*np.sin(a)])); roll = rng.normal(0, .38); s = unit(np.cross(d, UP)); s = unit(s*np.cos(roll)+np.cross(d, s)*np.sin(roll))
            twigs.append(dict(base=np.array([g, .0, 0]), d=d, s=s, long=reach*L, pick=int(rng.integers(TWIGS)), droop=rng.uniform(.10, .30)))
        # Some stand on top of the stem and hide it.
        if i % 2 == 0 and f < .9:
            a = rng.normal(0, .30); d = unit(np.array([np.cos(a), .30, np.sin(a)])); twigs.append(dict(base=np.array([f, .0, 0]), d=d, s=unit(np.cross(d, UP)+UP*rng.normal(0, .5)), long=(.24*(1-f)+.09)*rng.uniform(.9, 1.15), pick=int(rng.integers(TWIGS)), droop=.12))
    twigs.append(dict(base=np.array([.90, 0, 0]), d=np.array([1., .06, 0]), s=np.array([0, 0, 1.]), long=.12, pick=0, droop=0.))
    return twigs


def twig_points(t, seg=2):
    """Rows of two points along a twig, and how far along each row is."""
    wide = t["long"]*TWIG_M[0]/TWIG_M[1]; rows = []
    for i in range(seg+1):
        f = i/seg; m = t["base"]+t["d"]*t["long"]*f-UP*t["droop"]*t["long"]*f*f; rows.append((m-t["s"]*wide*.5, m+t["s"]*wide*.5, f))
    return rows


def photograph(twigs, sheet, side, px, wide, scale=2):
    """A bough from above or from the side. Its tip is at the top of the picture."""
    w, h = px[0]*scale, px[1]*scale; out = Image.new("RGBA", (w, h), (0, 0, 0, 0)); across, deep = (1, 2) if side else (2, 1)
    at = lambda p: np.array([(p[across]*(-1 if side else 1)/wide+.5)*w, (1-p[0]/1.03)*h])
    pen = ImageDraw.Draw(out); stem = lambda: ImageDraw.Draw(out).line([tuple(at(np.array([0., 0, 0]))), tuple(at(np.array([.92, 0, 0])))], fill=(70, 54, 41, 255), width=int(.012*w/wide)+2)
    order = sorted(twigs, key=lambda t: (t["base"]+t["d"]*t["long"]*.5)[deep]); low = [(t["base"]+t["d"]*t["long"]*.5)[deep] for t in order]; lo, hi = min(low), max(low)+1e-6; drawn = False
    for t, y in zip(order, low):
        if y > -.01 and not drawn: stem(); drawn = True
        rows = twig_points(t, 3); u0, v0, u1, v1 = twig_uv(t["pick"])
        for (a, b, f), (c, d, g) in zip(rows[:-1], rows[1:]):
            A, B, C = at(a), at(b), at(c); src = np.array([[u0*SHEET[0], (v1+(v0-v1)*f)*SHEET[1]], [u1*SHEET[0], (v1+(v0-v1)*f)*SHEET[1]], [u0*SHEET[0], (v1+(v0-v1)*g)*SHEET[1]]])
            m = np.array([B-A, C-A]).T
            if abs(np.linalg.det(m)) < 6: continue
            back = np.array([src[1]-src[0], src[2]-src[0]]).T@np.linalg.inv(m); off = src[0]-back@A; layer = sheet.transform((w, h), Image.AFFINE, (back[0, 0], back[0, 1], off[0], back[1, 0], back[1, 1], off[1]), Image.BICUBIC)
            mask = Image.new("L", (w, h), 0); D = at(d); ImageDraw.Draw(mask).polygon([tuple(A), tuple(B), tuple(D), tuple(C)], fill=255); arr = np.asarray(layer).astype(float).copy(); arr[..., 3] = arr[..., 3]*(np.asarray(mask) > 0); arr[..., :3] *= .62+.38*(y-lo)/(hi-lo); out.alpha_composite(Image.fromarray(arr.clip(0, 255).astype(np.uint8), "RGBA"))
    if not drawn: stem()
    return out.resize(px, Image.LANCZOS)


def boughs(rng, H, detail, ctr):
    """Where the boughs of a tree sit, and how they point."""
    out = []; y = H*.15; step = .42 if detail else .85
    while y < H-.25:
        f = (y-H*.10)/(H*.9); L = (H*.175+.35)*(1-f)**.80*min(1, .55+f*3)+.22; k = 6 if detail else 5; a0 = rng.random()*7
        for j in range(k):
            a = a0+j*2*np.pi/k+rng.normal(0, .18); pit = np.radians(-14+48*f+rng.normal(0, 6)); d = np.array([np.cos(a)*np.cos(pit), np.sin(pit), np.sin(a)*np.cos(pit)]); sd = np.array([-np.sin(a), 0, np.cos(a)]); tw = rng.normal(0, .22)
            out.append(dict(base=ctr(y+rng.uniform(-.14, .14)), d=d, s=sd*np.cos(tw)+np.cross(sd, d)*np.sin(tw), long=L*rng.uniform(.82, 1.12), pick=int(rng.integers(2)), droop=.15*(1-f)+.03, sway=(f*f*.5, .35+f*f*.5), phase=rng.random(), heart=ctr(y-L*.35)))
        y += step*(1.12-.55*f)*rng.uniform(.85, 1.15)
    return out


def bough_uv(pick, side):
    x = pick*TOP_PX if not side else 2*TOP_PX+pick*SIDE_PX; wide = SIDE_PX if side else TOP_PX; return (x+2)/SHEET[0], .003, (x+wide-2)/SHEET[0], .997


def tree(Mesh, rng, H, level, models):
    """`level` 0 is close, 1 near, 2 far. `models` are the boughs that the pictures show, by size."""
    detail = level < 2; wood, leaf = Mesh(), Mesh(); bend = rng.normal(0, .012, 2); r0 = .0135*H+.03; N = 12 if detail else 5; hs = np.linspace(0, 1, N)**1.15*H; ctr = lambda y: np.array([bend[0]*y*y/6, y, bend[1]*y*y/6]); ph = rng.random(9)*6
    wood.tube([ctr(y)-[0, .35 if i == 0 else 0, 0] for i, y in enumerate(hs)], lambda i, a: r0*(1-hs[i]/H*.97)*(1+(.55*np.exp(-hs[i]*2.2)*(1+.35*np.sin(a*5+ph[0]))))+.004, 12 if detail else 6, (2, 2.2), sway=(hs/H)**2*.5)
    for b in boughs(rng, H, detail, ctr):
        l, up = b["long"], unit(np.cross(b["s"], b["d"])); up = up*np.sign(up[1]+1e-6)
        normal = lambda P, c=b["heart"]: unit(unit(P-c)*.8+np.array([0, .75, 0]))
        if level:
            leaf.card(b["base"], b["d"], b["s"], l*1.03, l*(TOP_WIDE if detail else .95), bough_uv(b["pick"], False), b["droop"], normal, b["sway"], b["phase"], 2 if detail else 1)
            if detail: leaf.card(b["base"], b["d"], up, l*1.03, l*SIDE_WIDE, bough_uv(b["pick"], True), b["droop"], normal, b["sway"], b["phase"], 2)
            continue
        size = 0 if l > 2 else (1 if l > 1.2 else 2); world = lambda p: b["base"]+l*(b["d"]*p[0]+up*p[1]+b["s"]*p[2]-UP*b["droop"]*min(p[0], 1.1)**2)
        for t in models[size][b["pick"]]:
            rows = twig_points(t, 2 if size == 0 and t["long"] > .2 else 1); u0, v0, u1, v1 = twig_uv(t["pick"]); P, U, C = [], [], []
            for p, q, f in rows:
                for corner, u in ((p, u0), (q, u1)):
                    x = np.clip((t["base"]+t["d"]*t["long"]*f)[0], 0, 1); P.append(world(corner)); U.append([u, v1+(v0-v1)*f]); C.append([b["sway"][0]+(b["sway"][1]-b["sway"][0])*x, b["phase"], .45+.55*min(x*1.5, 1), 1])
            P = np.array(P); flat = unit(np.cross(P[1]-P[0], P[2]-P[0])); flat = flat*np.sign(flat[1]+1e-6)
            leaf.add(P, unit(normal(P)+flat*.45), np.array(U), np.array([(0, 1, 2), (1, 3, 2), (2, 3, 4), (3, 5, 4)][:2*(len(rows)-1)]), np.array(C))
        thick = .0052*l+.0045; n = 3 if size < 2 else 1; path = [world(np.array([x, -.004, 0])) for x in np.linspace(0, .94, n+1)]; P, NO, U, T, C = [], [], [], [], []; sides = 3
        for i, p in enumerate(path):
            x = i/n*.94
            for j in range(sides+1):
                a = 2*np.pi*j/sides; o = b["s"]*np.cos(a)+up*np.sin(a); P.append(p+o*thick*(1-.8*x)); NO.append(unit(o*.6+normal(p)*.4)); U.append([BARK_U[0]+(BARK_U[1]-BARK_U[0])*j/sides, x*.9]); C.append([b["sway"][0]+(b["sway"][1]-b["sway"][0])*x, b["phase"], .45+.55*min(x*1.5, 1), 1])
        m = sides+1; T = [(i*m+j+o[0], i*m+j+o[1], i*m+j+o[2]) for i in range(n) for j in range(sides) for o in ((0, 1, m), (1, m+1, m))]; leaf.add(np.array(P), np.array(NO), np.array(U), np.array(T), np.array(C))
    top = ctr(H-.75); fin = lambda P: unit(P-ctr(H-2)); tip = twig_uv(0) if level == 0 else bough_uv(0, False)
    for q in (0, 1.57): leaf.card(top, np.array([0, 1., 0]), np.array([np.cos(q), 0, np.sin(q)]), 1.0, .5, tip, 0, fin, (.5, .6), .3, 1)
    return wood, leaf


def models_and_sheets(rng, tone):
    """The boughs in three sizes and two looks, the picture of twigs and that of boughs."""
    twigs = tone(twig_sheet(rng)); models = [[make_bough(rng, size) for _ in range(2)] for size in (BOUGH_M, 1.6, .9)]; sheet = Image.new("RGBA", SHEET, (0, 0, 0, 0))
    for i, look in enumerate(models[0]): sheet.paste(photograph(look, twigs, False, (TOP_PX, SHEET[1]), TOP_WIDE), (i*TOP_PX, 0)); sheet.paste(photograph(look, twigs, True, (SIDE_PX, SHEET[1]), SIDE_WIDE), (2*TOP_PX+i*SIDE_PX, 0))
    return models, twigs, sheet
