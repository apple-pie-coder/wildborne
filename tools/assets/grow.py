"""Grows hair: narrow cards that start on the scalp, follow a parting or a crown, fall by their own
weight, lie on head and coat, and gather into locks. Beards, brows and lashes come from here too.

Every card shows one of the bundles that `bundles()` draws. What a vertex knows beside its place:
red is the tone of its card, green how far it is from the root, blue how much light gets there.
"""
import numpy as np
from PIL import Image

COLUMNS = 8          # bundles side by side in the picture, from dense to a few stray hairs
unit = lambda v: v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
step = lambda v, a, b: (lambda s: s*s*(3-2*s))(np.clip((v-a)/(b-a), 0, 1))


def bundles(size=(512, 1024), seed=3):
    """The picture of all bundles: tone of a hair, its shift of the highlight, and where it is."""
    rng = np.random.default_rng(seed); w, h = size; sub = 3; cw = w//COLUMNS*sub; rows = np.arange(h); t = rows/(h-1)
    tone, shift, cover = (np.zeros((h, w)) for _ in range(3))
    # Locks of each bundle, hairs in a lock, how far the locks spread, and where the first of them end.
    for c, (locks, many, spread, ends) in enumerate([(9, 15, .43, .80), (8, 13, .43, .70), (7, 11, .42, .62), (6, 9, .41, .55), (5, 7, .40, .5), (4, 5, .36, .45), (3, 3, .30, .45), (2, 2, .22, .4)]):
        t_, s_, a_ = (np.zeros((h, cw)) for _ in range(3)); x = np.arange(cw)/sub; full = w/COLUMNS
        order = [(l, k) for l in range(locks) for k in range(many)]; rng.shuffle(order); middle = np.linspace(.5-spread, .5+spread, locks)+rng.normal(0, .02, locks); lean = rng.normal(0, .05, locks); end_ = ends+(1-ends)*rng.random(locks); wide = 1.25/locks*rng.uniform(.8, 1.2, locks); warm = rng.normal(0, .07, locks)
        for l, k in order:
            # Every lock ends in a point: its hairs come together, and the outer ones are shorter.
            off = (rng.beta(1.3, 1.3)-.5); end = end_[l]*(1-.30*abs(off)*2*rng.random()); u = np.clip(t/end_[l], 0, 1); path = np.clip((middle[l]+lean[l]*t**1.5+off*wide[l]*(1-.94*u**1.5)+rng.uniform(-.012, .012)*np.sin(t*rng.uniform(3, 7)+rng.random()*6)*t)*full, 1.4, full-1.4)
            thick = rng.uniform(1.15, 1.9)*np.clip((end-t)/.16, 0, 1)**.6*np.clip((t-rng.random()**2*.07)/.02+1, 0, 1); g = np.clip(thick[:, None]*.5+.5-abs(x[None]-path[:, None]), 0, 1)*np.clip(thick/.9, 0, 1)[:, None]
            own = np.clip(rng.normal(.5, .15)+warm[l]+.04*np.sin(t*7+rng.random()*6), .06, 1)[:, None]*(1-.15*np.clip(abs(x[None]-path[:, None])/np.maximum(thick[:, None]*.5, .3), 0, 1)); s = rng.random()
            t_ = t_*(1-g)+own*g; s_ = s_*(1-g)+s*g; a_ = np.maximum(a_, g)
        small = lambda m: m.reshape(h, cw//sub, sub).mean(2); tone[:, c*w//COLUMNS:(c+1)*w//COLUMNS] = small(t_); shift[:, c*w//COLUMNS:(c+1)*w//COLUMNS] = small(s_); cover[:, c*w//COLUMNS:(c+1)*w//COLUMNS] = small(a_)
    # Beside a hair lies its own tone, so that no dark edge shows from afar.
    for m in (tone, shift):
        full, much = m.copy(), cover.copy()
        for _ in range(24):
            f = sum(np.roll(full, d, 1) for d in (-1, 0, 1)); a = sum(np.roll(much, d, 1) for d in (-1, 0, 1)); full, much = np.where(much > .2, full, f), np.where(much > .2, much, a)
        m[:] = np.where(cover > .2, m/np.maximum(cover, .2), full/np.maximum(much, 1e-4)); m[:] = np.where(much > 1e-3, m, .5)
    return Image.fromarray((np.clip(np.stack([tone, shift, np.zeros_like(tone), cover], 2), 0, 1)*255).astype(np.uint8), "RGBA")


class Body:
    """What hair grows on and lies on: points with the direction away from the body."""
    def __init__(self, at, out, coat=None, coat_out=None, room=.030):
        self.at, self.out, self.coat, self.coat_out, self.room = at, unit(out), coat, None if coat is None else unit(coat_out), room

    @staticmethod
    def _near(p, cloud, many=6000):
        return np.concatenate([np.argmin(((p[i:i+many, None]-cloud[None])**2).sum(2), 1) for i in range(0, len(p), many)]) if len(p)*len(cloud) < 3e7 else np.concatenate([np.argmin(((p[i:i+800, None]-cloud[None])**2).sum(2), 1) for i in range(0, len(p), 800)])

    def height(self, p):
        k = self._near(p, self.at); return ((p-self.at[k])*self.out[k]).sum(1), self.out[k]

    def push(self, p, least):
        """Brings points out of the body, and those below the neck out of the coat."""
        for _ in range(2):
            h, n = self.height(p); p = p+n*np.maximum(least-h, 0)[:, None]
        if self.coat is not None:
            low = p[:, 1] < self.coat[:, 1].max()+.02
            if low.any():
                k = self._near(p[low], self.coat); h = ((p[low]-self.coat[k])*self.coat_out[k]).sum(1); far = np.linalg.norm(p[low]-self.coat[k], axis=1); p[low] += self.coat_out[k]*np.where(far < .09, np.maximum(self.room-h, 0), 0)[:, None]
        return p


def roots(at, faces, out, density, many, rng):
    """Points spread evenly over the surface, as dense as `density` says at its vertices."""
    t = at[faces]; area = np.linalg.norm(np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0]), axis=1)*density[faces].mean(1); pick = rng.choice(len(faces), many*5, p=area/area.sum()); a = rng.dirichlet([1, 1, 1], many*5)
    d = (a*density[faces[pick]]).sum(1); good = d > .30; pick, a, d = pick[good], a[good], d[good]; p = (a[:, :, None]*t[pick]).sum(1); n = unit((a[:, :, None]*out[faces[pick]]).sum(1)); kept = [0]; far = ((p-p[0])**2).sum(1); share = 1/d
    for _ in range(many-1): k = int(np.argmax(far/share)); kept.append(k); far = np.minimum(far, ((p-p[k])**2).sum(1))
    corner = faces[pick, np.argmax(a, 1)]; return p[kept], n[kept], corner[kept]


class Strands:
    """Cards on their way from the root. `lead(p, s, root)` says where hair is combed at a place."""
    def __init__(self, body, p, n, corner, rng): self.body, self.p, self.n, self.corner, self.rng = body, p, n, corner, rng

    def run(self, length, lead, lift=.2, weight=.3, stiff=.5, thick=.012, segments=7, wander=.12, guard=None, curl=None, locks=.5, lock_every=9, flat=.002, layer=None):
        """length: metres for every card. lift: how steeply it leaves the skin. weight: how much it falls.
        thick: height of the whole head of hair above the skin, of which every card gets its own share."""
        rng, many = self.rng, len(self.p); wide = lambda v: np.broadcast_to(np.asarray(v, float), many).copy(); length, lift, weight, stiff, thick = (wide(v) for v in (length, lift, weight, stiff, thick))
        self.layer = rng.random(many) if layer is None else layer; n = self.n; d = lead(self.p, 0., self.p); d = unit(d-n*(d*n).sum(1, keepdims=True)); side = unit(np.cross(d, n)); d = unit(d+side*rng.normal(0, wander, many)[:, None])
        d = unit(d*np.cos(lift)[:, None]+n*np.sin(lift)[:, None]); p = self.p+n*.0004; paths, outs = [p], [n]; ds = (length/segments)[:, None]; bend = rng.normal(0, wander, (many, 3))
        for i in range(segments):
            s = (i+1)/segments; h, out = self.body.height(p); near = np.exp(-np.maximum(h, 0)/.03)[:, None]; want = lead(p, s, self.p); want = unit(want-out*(want*out).sum(1, keepdims=True)*near)
            d = unit(d*(.35+stiff*1.6)[:, None]+want*.8+np.array([0, -1., 0])*(weight*(.5+s))[:, None]*1.4+bend*.25)
            new = self.body.push(p+d*ds, flat+thick*(.12+.88*self.layer)*step(np.full(many, s), -.05, .45)*(1-.25*s)); new = new if guard is None else guard(new, self.p); d = unit(new-p); p = p+d*ds; paths.append(p); outs.append(unit(out*near+outs[-1]*(1-near)))
        path, out = np.stack(paths, 1), np.stack(outs, 1)
        if locks:
            guide = rng.permutation(many)[:max(many//lock_every, 1)]; mine = guide[np.argmin(((self.p[:, None]-self.p[guide][None])**2).sum(2), 1)]; s = np.linspace(0, 1, segments+1)[None, :, None]
            path = path+(path[mine]-path)*np.clip(s**1.5*locks, 0, 1)*rng.uniform(.6, 1.1, many)[:, None, None]
            if guard is not None: path = np.stack([guard(path[:, i], self.p) for i in range(segments+1)], 1)
        if curl is not None:
            radius, turns = curl; s = np.linspace(0, 1, segments+1)[None, :]; along = unit(np.gradient(path, axis=1)); x = unit(np.cross(along, out)); y = np.cross(x, along); a = rng.random(many)[:, None]*6.28+s*turns*6.28*rng.uniform(.8, 1.2, many)[:, None]; r = radius*step(s, 0, .3)*rng.uniform(.6, 1.2, many)[:, None]
            path = path+x*(np.cos(a)*r)[..., None]+y*((np.sin(a)+.6)*r)[..., None]
        self.path, self.out = path, out; return self

    def cut(self, level):
        """Ends every strand where it first falls below its level, as scissors do."""
        many, k = self.path.shape[:2]; level = np.broadcast_to(np.asarray(level, float), many); y = self.path[:, :, 1]; below = y[:, 1:] < level[:, None]; i = np.where(below.any(1), below.argmax(1), k-2); r = np.arange(many); a, b = y[r, i], y[r, i+1]
        end = np.where(below.any(1), np.clip(i+(a-level)/np.where(np.abs(a-b) > 1e-6, a-b, 1e-6), .6, k-1), k-1); u = end[:, None]*np.linspace(0, 1, k)[None]; j = np.minimum(u.astype(int), k-2); f = (u-j)[..., None]
        self.path, self.out = (v[r[:, None], j]*(1-f)+v[r[:, None], j+1]*f for v in (self.path, self.out)); self.out = unit(self.out); return self

    def cards(self, width, columns=(0, 5), taper=.75, roll=.35, light=None, tone=None, rounded=.45, short=False):
        """Ribbons along the paths. The directions at their edges lean outwards, as on a round lock."""
        rng, (many, k) = self.rng, self.path.shape[:2]; s = np.linspace(0, 1, k)[None]; along = unit(np.gradient(self.path, axis=1)); x = unit(np.cross(along, self.out)); y = np.cross(x, along); a = rng.normal(0, roll, many)[:, None, None]; x, y = x*np.cos(a)+y*np.sin(a), y*np.cos(a)-x*np.sin(a)
        half = np.broadcast_to(np.asarray(width, float), many)[:, None]*rng.uniform(.75, 1.2, many)[:, None]*.5*(1-(1-taper)*s**2)*(.75+.25*step(s, 0, .2)); p = np.stack([self.path-x*half[..., None], self.path+x*half[..., None]], 2); n = np.stack([unit(self.out+y*rounded*.6-x*rounded), unit(self.out+y*rounded*.6+x*rounded)], 2)
        col = rng.integers(columns[0], columns[1]+1, many); flip = rng.random(many) < .5; u0, u1 = (col+.03)/COLUMNS, (col+.97)/COLUMNS; u0, u1 = np.where(flip, u1, u0), np.where(flip, u0, u1); uv = np.stack([np.stack([np.broadcast_to(u0[:, None], (many, k)), np.broadcast_to(s, (many, k))], 2), np.stack([np.broadcast_to(u1[:, None], (many, k)), np.broadcast_to(s, (many, k))], 2)], 2)
        lit = (.55+.45*np.clip(self.layer[:, None]*.8+.2*s, 0, 1)) if light is None else np.broadcast_to(light, (many, k)); own = np.clip(rng.normal(.5, .2, many), 0, 1) if tone is None else tone
        colour = np.stack([np.broadcast_to(own[:, None], (many, k)), np.broadcast_to(.36+.24*s if short else s, (many, k)), lit, np.ones((many, k))], 2); colour = np.repeat(colour[:, :, None], 2, 2)
        o = np.arange(many*k*2).reshape(many, k, 2); a, b, c, d = o[:, :-1, 0], o[:, :-1, 1], o[:, 1:, 0], o[:, 1:, 1]; tri = np.concatenate([np.stack([a, b, c], 2).reshape(-1, 3), np.stack([b, d, c], 2).reshape(-1, 3)])
        return Mesh(p.reshape(-1, 3), n.reshape(-1, 3), uv.reshape(-1, 2), tri, colour.reshape(-1, 4), np.repeat(self.corner, k*2))


class Mesh:
    """Cards of several kinds as one. `corner` is the point of the body that each one goes along with."""
    def __init__(self, pos, nrm, uv, tris, colour, corner): self.pos, self.nrm, self.uv, self.tris, self.colour, self.corner = pos, nrm, uv, tris, colour, corner

    def __add__(self, other): return Mesh(*(np.concatenate([a, b]) for a, b in ((self.pos, other.pos), (self.nrm, other.nrm), (self.uv, other.uv), (self.tris, other.tris+len(self.pos)), (self.colour, other.colour), (self.corner, other.corner))))


# ---- the ways to wear it -----------------------------------------------------------
class Head:
    """Combs heads of hair. Lengths are for a man; places are measured from the joint of the head."""
    def __init__(self, body, at, faces, out, density, joint, brow=.045, seed=11):
        self.body, self.at, self.faces, self.out, self.density, self.joint, self.brow, self.seed = body, at, faces, out, density, joint, brow, seed
        self.middle = joint+np.array([0, .105, .002]); self.crown = unit(np.array([.10, .80, -.60]))

    def start(self, many, where=None, seed=0):
        rng = np.random.default_rng(self.seed+seed); d = self.density if where is None else self.density*where(self.at-self.joint); return Strands(self.body, *roots(self.at, self.faces, self.out, d, many, rng), rng)

    def away(self, p):
        """From the crown to all sides, as short hair grows by itself, in a slight whirl."""
        u = unit(p-self.middle); t = u*(u@self.crown)[:, None]-self.crown; return unit(t+np.cross(u, t)*.28)

    def parted(self, p, at_x, back=.25, down=.0):
        """To both sides of a line over the top, and as it grows behind."""
        q = p-self.joint; side = np.tanh((q[:, 0]-at_x)/.010); over = step(q[:, 1], .085, .125)*step(q[:, 2], -.075, -.02); across = np.stack([side, np.full(len(p), -down), np.full(len(p), -back)], 1); return unit(across*over[:, None]+self.away(p)*(1-over)[:, None])

    def top(self, p): q = p-self.joint; return step(q[:, 1], .085, .125)*step(q[:, 2], -.085, -.045)

    def front(self, p): q = p-self.joint; return step(q[:, 2], .045, .085)*step(q[:, 1], .07, .10)

    def fringe(self, p): q = p-self.joint; return step(q[:, 2], .038, .056)*step(q[:, 1], .066, .088)*step(.064-np.abs(q[:, 0]), 0, .010)

    def wisps(self, comb, many=260):
        """The thin short hairs at the edge, so that a hairline does not look cut."""
        edge = lambda q: np.where((self.density > .02) & (self.density < .97), 1., 0.)*step(q[:, 1], .02, .05); rng = np.random.default_rng(self.seed+9); d = edge(self.at-self.joint); g = Strands(self.body, *roots(self.at, self.faces, self.out, d, many, rng), rng)
        g.run(rng.uniform(.010, .028, many), comb, lift=.10, weight=.05, stiff=.4, thick=.002, segments=2, wander=.35, locks=0, flat=.0005); return g.cards(.0055, (5, 7), .5, .15, rounded=.05, short=True)

    def comb(self, style):
        return getattr(self, "_"+style)()

    def _cropped(self):
        g = self.start(2300); top = self.top(g.p); g.run((.008+.006*top)*g.rng.uniform(.65, 1.2, 2300), lambda p, s, r: self.away(p), lift=.55, weight=.05, stiff=.8, thick=.004+.004*top, segments=2, wander=.3, locks=0, flat=.0008); return g.cards(.0056, (1, 5), .25, .25, rounded=.05, short=True)

    def _short02(self):
        a = self.start(1900); top, front = self.top(a.p), self.front(a.p); a.run((.018+.026*top+.004*front)*a.rng.uniform(.6, 1.2, 1900), lambda p, s, r: self.away(p), lift=.22+.33*top, weight=.14, stiff=.55, thick=.005+.012*top, segments=3, wander=.17, locks=.25, lock_every=7)
        b = self.start(170, lambda q: step(q[:, 1], .09, .12), 1); b.run(.040, lambda p, s, r: self.away(p), lift=.6, weight=.12, stiff=.6, thick=.019, segments=4, wander=.28, locks=.4, lock_every=5, layer=np.full(170, 1.)); return a.cards(.0052+.0026*top, (1, 5), .25, .22, rounded=.05, short=True)+b.cards(.0075, (3, 6), .3, rounded=.08, short=True)

    def _short01(self):
        comb = lambda p, s, r: self.parted(p, .034, .55); a = self.start(1350); top = self.top(a.p); a.run((.014+.052*top)*a.rng.uniform(.65, 1.12, 1350), comb, lift=.07+.24*top, weight=.16, stiff=.30, thick=.004+.013*top, segments=5, wander=.07, locks=.25, lock_every=9)
        b = self.start(110, lambda q: step(q[:, 1], .10, .125), 1); b.run(.065, comb, lift=.5, weight=.08, stiff=.4, thick=.020, segments=6, wander=.16, locks=.5, layer=np.full(110, 1.)); return a.cards(.0054+.0040*top, (0, 4), .30, .18, rounded=.08, short=True)+b.cards(.0085, (3, 6), .4, rounded=.12, short=True)

    def _short03(self):
        def comb(p, s, r): f = self.front(r)[:, None]; return unit(self.parted(p, .036, .15)*(1-f*.55)+np.array([-.75, -.25, .55])*f*(1.25-.9*s))
        a = self.start(1250); top, front = self.top(a.p), self.front(a.p); a.run((.022+.060*top+.022*front)*a.rng.uniform(.65, 1.1, 1250), comb, lift=.15+.35*top, weight=.22, stiff=.5, thick=.006+.016*top, segments=6, wander=.12, locks=.4, lock_every=8)
        b = self.start(110, lambda q: step(q[:, 1], .10, .125), 1); b.run(.085, comb, lift=.6, weight=.2, stiff=.5, thick=.024, segments=7, wander=.2, locks=.6, layer=np.full(110, 1.)); return a.cards(.0056+.0044*top, (0, 4), .30, .22, rounded=.10, short=True)+b.cards(.009, (3, 6), .35, rounded=.12, short=True)

    def _short04(self):
        def comb(p, s, r): q = p-self.joint; low = step(q[:, 1], .10, .04)[:, None]; return unit(np.array([0, .05, -1.])*(1-low)+np.array([0, -.75, -.75])*low+np.stack([-q[:, 0]*4*(q[:, 2] < -.03), np.zeros(len(p)), np.zeros(len(p))], 1))
        a = self.start(760); top = self.top(a.p); a.run(.045+.055*top, comb, lift=.10+.30*self.front(a.p), weight=.12, stiff=.35, thick=.006+.010*top, segments=7, wander=.07, locks=.45, lock_every=8)
        c = self.wisps(comb); b = self.start(90, lambda q: step(q[:, 1], .10, .125), 1); b.run(.10, comb, lift=.35, weight=.1, stiff=.4, thick=.018, segments=7, wander=.12, locks=.6, layer=np.full(90, 1.)); return a.cards(.0105, (0, 3), .40, .18, rounded=.14)+b.cards(.0085, (3, 6), .4, rounded=.14)+c

    def _curls(self):
        a = self.start(800); top = self.top(a.p); a.run(.034+.026*top, lambda p, s, r: self.away(p), lift=.75, weight=.22, stiff=.5, thick=.016+.014*top, segments=9, wander=.5, curl=(.0062, 1.7), locks=.55, lock_every=6); return a.cards(.0080, (1, 5), .8, .45, rounded=.25)

    def _hang(self, at_x, long, fringe=0., flick=0., seed=0):
        """Hair that falls from a parting, and in front as a fringe or to the sides of the face."""
        def comb(p, s, r):
            s = min(1., s*max((long+.10)/.17, 1.)); f = (self.fringe(r)*fringe)[:, None]; q = r-self.joint; now = p-self.joint; low = step(-now[:, 1], -.03, .05)*(long > .15); place = .050+.044*((r[:, 0]*997.13+r[:, 2]*613.7) % 1.); side_ = np.where(q[:, 0] >= at_x, 1., -1.); out = np.stack([np.tanh((q[:, 0]-at_x)/.02), np.zeros(len(p)), -.35*np.ones(len(p))], 1); fall = np.array([0, -1., 0])+out*flick*s+np.stack([-np.clip((now[:, 0]*side_-place)*16, -.6, 1.0)*side_*low, np.zeros(len(p)), (-.95+1.45*step(q[:, 2], .000, .062))*low], 1)
            return unit((self.parted(p, at_x, .12)*(1-s*.75)+fall*s*1.2)*(1-f)+np.array([0, -.8, .75])*f)
        def guard(p, r):
            q, f = p-self.joint, self.fringe(r)*fringe > .5; low = step(-q[:, 1], -.098, -.060)*step((r-self.joint)[:, 2], .015, .045); wide = .057+.010*step(-q[:, 1], -.07, -.02); side = np.where((r-self.joint)[:, 0] >= at_x, 1., -1.); x = side*np.maximum(side*q[:, 0], wide); p = p.copy(); new = np.where(f, q[:, 0], q[:, 0]*(1-low)+x*low); under = step(-q[:, 1], .0, .07); most = .090-.006*under; p[:, 0] = self.joint[0]+new*(1-under)+np.clip(new, -most, most)*under; return p
        a = self.start(760, None, seed); top, front = self.top(a.p), self.fringe(a.p)*fringe; q = a.p-self.joint; drop = q[:, 1]+long*a.rng.uniform(.88, 1.04, len(q)); a.run((np.maximum(drop, .03)+.055*top)*(1-front)+a.rng.uniform(.085, .095, len(q))*front, comb, lift=.10+.20*top, weight=.55, stiff=.30, thick=.006+.010*top+.003*(1-front)*(long < .15), segments=10 if long < .15 else 13, wander=.06, guard=guard, locks=.35, lock_every=8); a.cut(np.where(front > .5, self.joint[1]+self.brow+.004+a.rng.normal(0, .0022, len(q)), -9.))
        many = 130; b = self.start(many, lambda q: step(q[:, 1], .09, .125)*(1-fringe*step(q[:, 2], .02, .05)), seed+1); q = b.p-self.joint; b.run(q[:, 1]+long+.045, comb, lift=.12, weight=.55, stiff=.35, thick=.017 if long < .15 else .013, segments=10 if long < .15 else 13, wander=.05, guard=guard, locks=.5, lock_every=6, layer=np.full(many, 1.)); c = self.start(170, lambda q: step(q[:, 1], .10, .125)*step(.034-np.abs(q[:, 0]-at_x), 0, .012)*step(.045-q[:, 2], 0, .02), seed+2); c.run(.060, comb, lift=.05, weight=.3, stiff=.4, thick=.006, segments=5, wander=.06, locks=.2, layer=np.full(170, .5)); return c.cards(.0110, (0, 3), .4, .10, rounded=.2, short=True)+a.cards(.0150, (0, 3), .75, .22, rounded=.28)+b.cards(.0125, (3, 5), .55, rounded=.3)

    def _bob01(self): return self._hang(.022, .070)
    def _bob02(self): return self._hang(.0, .075, 1.)
    def _long01(self): return self._hang(.018, .27, 0., .05)

    def _tied(self, tie, loose):
        """All of it pulled to one place, with a few hairs that got away."""
        def comb(p, s, r):
            q, x = p-self.joint, np.clip((r-self.joint)[:, 0]*1.15, -.070, .070); first = self.joint+np.stack([x, np.maximum(.050+.098*np.sqrt(1-(x/.0715)**2), tie[1]-self.joint[1]), np.full(len(p), -.030)], 1); return unit(np.where((q[:, 2] > -.012)[:, None], unit(first-p)*.6+np.array([0, .10, -1.]), unit(tie-p)))
        a = self.start(620); far = np.linalg.norm(a.p-tie, axis=1)*(1+.10*step((a.p-self.joint)[:, 2], .02, .08)); a.run(far*1.16, comb, lift=.06, weight=0., stiff=.1, thick=.005, segments=8, wander=.02, locks=.25); a.path += (tie-a.path)*step(np.linspace(0, 1, 9), .8, 1.)[None, :, None]*.8
        many = loose; b = self.start(many, lambda q: np.maximum(step(q[:, 2], .02, .04)*step(q[:, 1], .085, .06), step(q[:, 1], .02, -.02)), 1); b.run(b.rng.uniform(.03, .085, many), lambda p, s, r: unit(self.away(p)*.4+np.array([0, -1., .1])), lift=.35, weight=.35, stiff=.5, thick=.012, segments=6, wander=.45, locks=0); return a.cards(.0135, (0, 2), .85, .12, rounded=.20)+b.cards(.006, (6, 7), .6)+self.wisps(comb)

    def _tail(self, at, way, long, many=110, spread=.016, seed=7):
        """A bundle that hangs from where it is tied."""
        rng = np.random.default_rng(seed); a = rng.random(many)*6.28; r = np.sqrt(rng.random(many)); x = unit(np.cross(way, [0, 1., .01])); y = np.cross(x, way); out = x*np.cos(a)[:, None]+y*np.sin(a)[:, None]
        g = Strands(self.body, at+out*(r*.009)[:, None], out, np.full(many, np.argmin(((self.at-at)**2).sum(1))), rng); g.run(long*rng.uniform(.7, 1.03, many), lambda p, s, q: unit(way*(1-s)+np.array([0, -1., 0])*s+out*max(.45-s, -.25)*spread*22), lift=0., weight=.55, stiff=.9, thick=.002, segments=9, wander=.05, locks=.45, lock_every=10, layer=r); g.out = np.repeat(out[:, None], 10, 1); return g.cards(.013, (0, 4), .55, .5, light=(.45+.55*r)[:, None])

    def band(self, at, way, radius=.0118, wide=.013):
        """What ties it: hair and cord wound around, dark because it is tight."""
        k = 14; x = unit(np.cross(way, [0, 1., .01] if abs(way[1]) < .9 else [0, 0, 1.])); y = np.cross(x, way); a = np.linspace(0, 6.283, k+1); ring = np.cos(a)[:, None]*x+np.sin(a)[:, None]*y; rows = [(-.5, .88), (-.3, 1.), (.3, 1.), (.5, .88)]
        p = np.concatenate([at+ring*radius*f+way*wide*s for s, f in rows]); n = np.tile(ring, (4, 1)); tri = np.array([t for r in range(3) for i in range(k) for t in ((r*(k+1)+i, r*(k+1)+i+1, (r+1)*(k+1)+i), (r*(k+1)+i+1, (r+1)*(k+1)+i+1, (r+1)*(k+1)+i))]); m = len(p)
        uv = np.stack([np.repeat([.3, .45, .6, .75], k+1)/COLUMNS, np.full(m, .30)], 1); return Mesh(p, n, uv, tri, np.tile([.3, .25, .28, 1.], (m, 1)), np.full(m, np.argmin(((self.at-at)**2).sum(1))))

    def _ponytail01(self):
        tie = self.joint+np.array([0, .088, -.112]); way = unit(np.array([0, .10, -1.])); return self._tied(tie, 34)+self._tail(tie-way*.004, way, .25, 190, .024)+self.band(tie+way*.004, way)

    def _braid01(self):
        tie = self.joint+np.array([0, -.020, -.082]); return self._tied(tie, 38)+self.braid(tie, .24)

    def braid(self, at, long, seed=5):
        """Three locks laid over each other, each a bundle of cards, down the back to a loose end."""
        rng = np.random.default_rng(seed); n = 64; s = np.linspace(0, 1, n); line = at+np.stack([np.zeros(n), -s*long, np.zeros(n)], 1); line = self.body.push(line-np.array([0, 0, .004]), .012); w = np.ones(9)/9
        for ax in range(3): line[:, ax] = np.convolve(np.pad(line[:, ax], 4, "edge"), w, "valid")
        made = None; turns = long/.036; fat = (.0128*(1-.30*s)); corner = np.argmin(((self.at-at)**2).sum(1)); back = np.array([0, 0, -1.]); right = np.array([1., 0, 0])
        for lock in range(3):
            a = s*turns*6.283+lock*2.094; middle = line+right*(np.sin(a)*fat*.92)[:, None]+back*((np.sin(2*a)*.42+.5)*fat)[:, None]; around = 7
            for k in range(around):
                b = k/around*6.283; g = Strands(self.body, middle[:1], back[None], np.array([corner]), rng); along = unit(np.gradient(middle, axis=0)); x = unit(np.cross(along, back)); y = np.cross(x, along); out = x*np.cos(b)+y*np.sin(b); g.path = (middle+out*(fat*.62)[:, None])[None]; g.out = out[None]; g.layer = np.ones(1)
                lit = np.clip(.45+.55*(out@back), .25, 1)[None]; m = g.cards(.0098, (0, 1), 1., .05, light=lit, tone=np.array([rng.uniform(.35, .65)])); m.uv[:, 1] = abs((np.repeat(s, 2)*turns*.42+rng.random()) % 2-1)*.60+.02; made = m if made is None else made+m
        return made+self._tail(line[-1], np.array([0, -1., 0]), .055, 34, .008, seed+1)+self.band(line[-1]+np.array([0, .004, 0]), np.array([0, -1., 0]), .0088, .010)


# ---- what grows on a face ------------------------------------------------------------
def beard(body, at, faces, out, density, joint, style, seed=21):
    """density is where a beard grows. Whiskers under the nose part in the middle."""
    many, long, thick, wide = {"short": (3000, .0105, .0030, .0034), "full": (2300, .030, .012, .0050)}[style]; rng = np.random.default_rng(seed)
    g = Strands(body, *roots(at, faces, out, density, many, rng), rng); q = g.p-joint; lip = step(q[:, 1], -.034, -.028)*step(q[:, 2], .066, .076); front = step(q[:, 2], .045, .08)*(1-lip)
    def comb(p, s, r):
        x = (p-joint)[:, 0]; whisker = np.stack([np.sign(x)*1.2, -.75-.5*np.full(len(p), s), np.full(len(p), .10)], 1); jaw = np.stack([-x*9*s, -np.ones(len(p)), .12+.30*front], 1); return unit(whisker*lip[:, None]+jaw*(1-lip)[:, None])
    length = long*rng.uniform(.6, 1.15, many)*(1-.10*lip) if style == "short" else long*(.42+.75*front*step(-q[:, 1], .045, .075)-.02*lip); g.run(length, comb, lift=(.24 if style == "short" else .34)-.14*lip, weight=.25, stiff=.5, thick=thick*(1-.6*lip), segments=2 if style == "short" else 5, wander=.35, locks=0 if style == "short" else .6, lock_every=8, flat=.0008)
    return g.cards(np.where(lip > .5, wide*.85, wide), (3, 7) if style == "short" else (1, 6), .4, .25, light=.72+.28*g.layer[:, None], rounded=.10, short=True)


def brows(body, line, joint, corner, thickness=1., seed=31):
    """line: points along the middle of one brow, from the nose outwards. The other side mirrors it."""
    rng = np.random.default_rng(seed); many = 150; t = np.sort(rng.random(many))**.92; path = lambda u: np.stack([np.interp(u, np.linspace(0, 1, len(line)), line[:, k]) for k in range(3)], 1)
    high = .0033*thickness*np.interp(t, [0, .12, .6, 1], [.70, 1., .75, .16]); p = path(t); p[:, 1] += rng.uniform(-1, 1, many)*high; h, n = body.height(p); p = p-n*(h-.0002)[:, None]; along = unit(path(np.clip(t+.04, 0, 1))-path(np.clip(t-.04, 0, 1))+1e-6); up = np.interp(t, [0, .10, .30, .7, 1], [1.5, .9, .45, .05, -.25])-(p-path(t))[:, 1]/.0035*.45
    made = None
    for side in (1, -1):
        m = np.array([side, 1, 1.]); r = p*m-joint*(m-1)*np.array([1, 0, 0]); way = unit(along+np.array([0, 1., 0])*up[:, None])*m; g = Strands(body, r, unit(n*m), corner(r), np.random.default_rng(seed+1)); g.run(np.interp(t, [0, .2, 1], [.0072, .0086, .0052]), lambda q, s, k: way, lift=.16, weight=0., stiff=.9, thick=.0009, segments=2, wander=.10, locks=0, flat=.0004); c = g.cards(.0032, (6, 7), .7, .2, light=np.ones((many, 3))*.9); made = c if made is None else made+c
    return made


def lashes(body, edges, joint, corner, long, seed=41):
    """edges: the rims of the upper and the lower lid of one eye, from the nose outwards."""
    rng, made = np.random.default_rng(seed), None
    for lid, (line, many, length, lift) in enumerate(((edges[0], 34, long, 1), (edges[1], 22, long*.55, -1))):
        t = (np.arange(many)+rng.uniform(.2, .8, many))/many; at = np.stack([np.interp(t, np.linspace(0, 1, len(line)), line[:, k]) for k in range(3)], 1); middle = line.mean(0)
        for side in (1, -1):
            m = np.array([side, 1, 1.]); r = at*m; fan = (t-.42)*1.25; k = 4; s = np.linspace(0, 1, k); l = length*np.interp(t, [0, .15, .7, 1], [.55, .8, 1.1, .95])*rng.uniform(.85, 1.1, many)
            first = unit(np.stack([fan*.9, np.full(many, -.10*lift), np.ones(many)], 1)); last = unit(np.stack([fan*1.1, np.full(many, .95*lift), np.full(many, .55)], 1)); way = unit(first[:, None]*(1-s[None, :, None])+last[:, None]*s[None, :, None])*m
            path = r[:, None]+np.cumsum(np.concatenate([np.zeros((many, 1, 3)), (way[:, 1:]+way[:, :-1])*.5*(l/(k-1))[:, None, None]], 1), 1); g = Strands(body, r, np.tile([0, 0, 1.], (many, 1)), corner(r), rng); g.path, g.out, g.layer = path, np.repeat(unit(np.cross(way[:, :1]*1., np.array([1., 0, 0]))*-1), k, 1), np.ones(many); c = g.cards(.0021, (6, 7), .6, .1, light=np.ones((many, k))); made = c if made is None else made+c
    return made


def shade(points, out, faces_at, reach=.07, rays=72, seed=2):
    """How much of the light around gets to each point: 1 in the open, less in a hollow."""
    rng = np.random.default_rng(seed); a, b, c = (faces_at[:, i].astype(np.float32) for i in range(3)); e1, e2, middle = b-a, c-a, (a+b+c)/3; big = np.linalg.norm(b-a, axis=1).max(); z = np.sqrt((np.arange(rays)+.5)/rays); turn = np.arange(rays)*2.39996; flat = np.sqrt(1-z*z); rays_ = np.stack([flat*np.cos(turn), flat*np.sin(turn), z], 1); got = np.ones(len(points))
    for i, (p, n) in enumerate(zip(points.astype(np.float32), unit(out))):
        near = ((middle-p)**2).sum(1) < (reach+big)**2; x = unit(np.cross(n, [.31, .87, .39])); d = (rays_ @ np.stack([x, np.cross(n, x), n])).astype(np.float32); o = p+n.astype(np.float32)*.0006; A, E1, E2 = a[near], e1[near], e2[near]
        h = np.cross(d[:, None], E2[None]); det = (E1[None]*h).sum(2); inv = 1/np.where(abs(det) < 1e-12, 1e-12, det); s = o-A; u = (s[None]*h).sum(2)*inv; q = np.cross(s, E1); v = (d @ q.T)*inv; t = (E2*q).sum(1)[None]*inv; hit = np.where((u >= 0) & (v >= 0) & (u+v <= 1) & (t > 1e-4), t, reach).min(1); got[i] = np.mean(np.clip(hit/reach, 0, 1)**.6)
    return got


def iris(size=512, seed=8):
    """One eye from the front. Red: fibres of the iris. Green: how white the white is. Blue: height for a little depth."""
    rng = np.random.default_rng(seed); y, x = (np.mgrid[0:size, 0:size]+.5)/size*2-1; r, a = np.hypot(x, y), np.arctan2(y, x)/6.28318+.5; rad = np.clip(r/.42, 0, 1.2); fibre = np.zeros((size, size))
    for many, much in ((46, .5), (90, .35), (170, .25)):
        k = rng.random((many, 5)); at = a*many+rng.normal(0, .02, (size, size))*0+np.sin(rad*9+many)*.22; i = np.floor(at).astype(int); f = at-i; wave = lambda j: np.take_along_axis(k[j % many], np.clip((rad*4).astype(int), 0, 4)[..., None], 1 if False else 2)[..., 0]; fibre += much*(wave(i)*(1-f)+wave(i+1)*f)
    collar = np.exp(-((rad-.50-.05*np.sin(a*6.283*9))/.08)**2); fibre = np.clip(.28+fibre*.62+collar*.10, 0, 1); veins = Image.new("L", (size, size)); from PIL import ImageDraw, ImageFilter; pen = ImageDraw.Draw(veins)
    for k in range(34):
        b = rng.choice([0, np.pi])+rng.normal(0, .75); p = np.array([np.cos(b), np.sin(b)])*.98; way = -p*.03; line = [tuple((p+1)/2*size)]
        for _ in range(rng.integers(6, 17)): way = way+rng.normal(0, .011, 2); way *= .03/np.linalg.norm(way); p = p+way; line.append(tuple((p+1)/2*size))
        pen.line(line, fill=int(rng.integers(50, 130)), width=1 if k % 3 else 2)
    v = np.asarray(veins.filter(ImageFilter.GaussianBlur(.9)), float)/255; blot = np.asarray(Image.fromarray((rng.random((12, 12))*255).astype(np.uint8)).resize((size, size), Image.BICUBIC), float)/255; white = np.clip(1-v*.8-blot*.10, 0, 1)
    return Image.fromarray((np.stack([fibre, white, np.clip(1-rad, 0, 1)], 2)*255).astype(np.uint8))


def pores(size=256, seed=9):
    """The surface of skin close by, as directions: pores between a net of fine folds."""
    rng = np.random.default_rng(seed); p = rng.random((900, 2)); y, x = (np.mgrid[0:size, 0:size]+.5)/size; first, second = np.full((size, size), 9.), np.full((size, size), 9.)
    for cx, cy in p: dx, dy = abs(x-cx), abs(y-cy); d = np.minimum(dx, 1-dx)**2+np.minimum(dy, 1-dy)**2; second = np.where(d < first, first, np.minimum(second, d)); first = np.minimum(first, d)
    fold = np.clip((np.sqrt(second)-np.sqrt(first))*size/5, 0, 1)**.6; pit = np.exp(-first*size*size/5)*(rng.random((size, size))*0+.8); h = fold-pit*.9; blur = lambda m: (m+np.roll(m, 1, 0)+np.roll(m, -1, 0)+np.roll(m, 1, 1)+np.roll(m, -1, 1))/5; h = blur(h); dx, dy = np.roll(h, -1, 1)-np.roll(h, 1, 1), np.roll(h, -1, 0)-np.roll(h, 1, 0); n = np.stack([-dx*.9, dy*.9, np.ones_like(h)], 2); n /= np.linalg.norm(n, axis=2, keepdims=True); return Image.fromarray(((n*.5+.5)*255).astype(np.uint8))
