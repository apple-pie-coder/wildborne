"""Draws what people left on the walls of the painted cave: hands blown around with ochre,
hands pressed on, and the animals of the island in charcoal. Everything here is drawn by
this script. The wall shows through, because colour on rock wears off where it stands out.

tools/wb py tools/assets/build_paintings.py  ->  assets/places/painting_{hands,herd}.png
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 1024, 640
OCHRE, RUST, COAL = (134, 44, 22), (158, 70, 30), (24, 19, 17)


def noise(seed, *sizes):
    r = np.random.default_rng(seed); out = np.zeros((H, W)); total = 0
    for size, weight in sizes:
        small = Image.fromarray((r.random((max(H//size, 2), max(W//size, 2)))*255).astype(np.uint8)); out += np.asarray(small.resize((W, H), Image.BICUBIC), float)/255*weight; total += weight
    return out/total


def hand(r, x, y, big, turn, left):
    """A mask of one hand with spread fingers."""
    m = Image.new("L", (W, H), 0); d = ImageDraw.Draw(m); c, s = np.cos(turn), np.sin(turn); side = -1 if left else 1
    at = lambda px, py: (x+(px*side*c-py*s)*big, y+(px*side*s+py*c)*big)
    def limb(a, b, wa, wb):
        for k in np.linspace(0, 1, 26): px, py = at(a[0]+(b[0]-a[0])*k, a[1]+(b[1]-a[1])*k); w = (wa+(wb-wa)*k)*big; d.ellipse((px-w, py-w, px+w, py+w), fill=255)
    d.polygon([at(*p) for p in ((-.36, -.38), (.36, -.40), (.40, .10), (.24, .46), (-.24, .46), (-.38, .12))], fill=255)
    for (fx, fy), (tx, ty) in (((-.28, -.32), (-.46+r.normal(0, .03), -.86)), ((-.10, -.36), (-.15+r.normal(0, .03), -1.04)), ((.11, -.36), (.15+r.normal(0, .03), -1.02)), ((.29, -.30), (.43+r.normal(0, .03), -.80))): limb((fx, fy), (tx, ty), .105, .080)
    limb((.30, .16), (.72, -.22+r.normal(0, .04)), .13, .085); limb((0, .4), (r.normal(0, .05), .95), .22, .20)
    return m


def layer(colour, amount):
    out = np.zeros((H, W, 4)); out[..., :3] = colour; out[..., 3] = np.clip(amount, 0, 1); return out


def over(top, under):
    a = top[..., 3:]; b = under[..., 3:]*(1-a); al = a+b; out = np.zeros_like(top); out[..., :3] = (top[..., :3]*a+under[..., :3]*b)/np.maximum(al, 1e-5); out[..., 3:] = al; return out


def save(name, picture, seed):
    # Worn away in flakes, and gone towards the edges so that no border shows on the wall.
    wear = np.clip((noise(seed, (5, 1), (14, 1.4), (60, 1.6))-.36)*4.2, 0, 1); y, x = np.mgrid[0:H, 0:W]; edge = np.clip(np.minimum(np.minimum(x, W-1-x), np.minimum(y, H-1-y))/46., 0, 1)
    picture[..., 3] *= (.30+.70*wear)*edge*.92; rgb = picture[..., :3]*(.86+.28*noise(seed+1, (8, 1), (40, 1))[..., None]); rgb = np.where(picture[..., 3:] > .004, rgb, np.array(OCHRE))
    Image.fromarray(np.clip(np.concatenate([rgb, picture[..., 3:]*255], 2), 0, 255).astype(np.uint8), "RGBA").save(f"assets/places/painting_{name}.png", optimize=True); print(name, "drawn")


def hands():
    r = np.random.default_rng(7); all_ = np.zeros((H, W, 4)); taken = []
    while len(taken) < 17:
        x, y = r.uniform(110, W-110), r.uniform(130, H-120)
        if any(np.hypot(x-a, y-b) < 104 for a, b in taken): continue
        taken.append((x, y)); big = r.uniform(62, 84)*(0.72 if len(taken) in (5, 11) else 1); m = hand(r, x, y, big, r.normal(0, .35), r.random() < .55); shape = np.asarray(m.filter(ImageFilter.GaussianBlur(2.0)), float)/255; colour = [OCHRE, RUST, COAL][r.choice(3, p=[.55, .2, .25])]
        if len(taken) % 4 == 0: all_ = over(layer(colour, shape*(.55+.45*noise(len(taken), (4, 1), (18, 1)))), all_); continue
        halo = np.asarray(m.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(big*.30)), float)/255; dots = r.random((H, W)); spray = np.clip(halo*1.5, 0, 1)*(.45+.55*(dots < halo*1.25)); all_ = over(layer(colour, spray*.95), all_); all_[..., 3] *= 1-shape*.96
    save("hands", all_, 50)


def beast(d, x, y, big, facing, kind, r):
    """One animal out of a few strokes, the way it is remembered and not the way it is measured."""
    p = lambda a, b: (x+a*facing*big, y+b*big); wob = lambda: r.normal(0, .012)
    def stroke(points, wide):
        points = np.array(points, float); L = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(points, axis=0).T))])
        for k in np.linspace(0, L[-1], int(L[-1]*big/2)+2):
            w = np.interp(k/L[-1], np.linspace(0, 1, len(wide)), wide)*big; cx, cy = p(np.interp(k, L, points[:, 0]), np.interp(k, L, points[:, 1])); d.ellipse((cx-w, cy-w, cx+w, cy+w), fill=255)
    if kind == "deer":
        stroke([(-.62, -.06), (-.2, -.02), (.25, -.05), (.52, -.12)], (.15, .19, .18, .15)); stroke([(.52, -.14), (.72, -.42), (.80, -.60)], (.12, .075, .06)); stroke([(.78, -.60), (1.0, -.50)], (.065, .035)); stroke([(.74, -.64), (.64, -.72)], (.03, .012)); stroke([(-.74, -.10), (-.84, .0)], (.035, .015))
        for a, b, c in ((-.62, -.70, -.60), (-.50, -.40, -.46), (.42, .50, .40), (.54, .72, .74)): stroke([(a, .06), (b+wob(), .40), (c+wob(), .82)], (.075, .035, .022))
        if r.random() < .7:
            for lean in (-.10, .14): stroke([(.78, -.64), (.72+lean, -.95), (.86+lean*1.6, -1.28)], (.02, .017, .010)); [stroke([(.75+lean*(1+k*.3), -.82-k*.17), (.92+lean+k*.03, -.98-k*.17)], (.014, .008)) for k in range(3)]
    else:
        stroke([(-.60, .02), (-.1, -.08), (.35, -.04), (.62, .08)], (.20, .27, .25, .15)); stroke([(.62, .08), (.98, .22)], (.14, .05)); stroke([(.55, -.10), (.60, -.26)], (.05, .02)); stroke([(.86, .26), (.92, .12)], (.018, .010)); stroke([(-.78, -.04), (-.92, .06), (-.88, .14)], (.022, .014, .010))
        for a, b in ((-.58, -.62), (-.42, -.36), (.32, .30), (.46, .52)): stroke([(a, .16), (b+wob(), .40), (b+wob(), .60)], (.085, .045, .03))
        for k in np.linspace(-.5, .5, 12): stroke([(k, -.27+.10*abs(k)), (k-.05, -.38+.10*abs(k)+wob())], (.014, .007))


def herd():
    r = np.random.default_rng(21); out = np.zeros((H, W, 4))
    for x, y, big, facing, kind, colour, fill in ((250, 330, 150, 1, "deer", OCHRE, .85), (560, 230, 112, 1, "deer", COAL, .9), (800, 330, 128, 1, "deer", RUST, .85), (470, 470, 110, 1, "boar", COAL, .92), (730, 510, 74, 1, "boar", OCHRE, .85), (140, 180, 70, 1, "deer", RUST, .8)):
        m = Image.new("L", (W, H), 0); beast(ImageDraw.Draw(m), x, y, big, facing, kind, r); inner = np.asarray(m.filter(ImageFilter.GaussianBlur(1.6)), float)/255; line = np.clip(inner-np.asarray(m.filter(ImageFilter.MinFilter(9)).filter(ImageFilter.GaussianBlur(5)), float)/255, 0, 1)
        out = over(layer(colour, inner*(.34+.5*noise(int(x), (6, 1), (26, 1.5)))*fill), out); out = over(layer(tuple(int(c*.55) for c in colour), line*1.2), out)
    m = Image.new("L", (W, H), 0); d = ImageDraw.Draw(m)
    # Six people with spears, small beside what they hunt.
    for i, x in enumerate((70, 112, 330, 372, 640, 905)):
        y = (470, 492, 566, 552, 585, 520)[i]; k = 1+.12*(i % 3); d.ellipse((x-6*k, y-46*k, x+6*k, y-34*k), fill=255)
        for a, b, w in (((0, -34), (2, 0), 7), ((2, 0), (-10, 30), 5), ((2, 0), (14, 29), 5), ((0, -28), (20, -34), 4), ((0, -26), (-13, -12), 4), ((-14, -20), (52, -52), 3)): d.line((x+a[0]*k, y+a[1]*k, x+b[0]*k, y+b[1]*k), fill=255, width=w)
    out = over(layer(COAL, np.asarray(m.filter(ImageFilter.GaussianBlur(1.3)), float)/255*.95), out); save("herd", out, 80)


hands(); herd()
