#!/usr/bin/env python3
"""Carves the caves: assets/places/caves.glb and one data/places/shapes/<id>.tres for each.

A cave is a solid that air is taken out of. The shape is written down as a distance field,
turned into a surface, and coloured with how much air is around (r), how much daylight comes
in from the mouth (g) and how wet it is (b). All shapes are our own; the rock on them comes
from the ground pictures the game already has.

The mouth lies at the origin, its floor at height 0. The cave leads towards -Z, into the hill.
A rocky outcrop frames the mouth, so that it meets a slope of 15 to 38 degrees.
"""
import os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from build_nature import OUT
from glb import Builder
r = np.random.default_rng
ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
FINE, ROUGH, MAP = .25, .5, .5
## How far in the outcrop reaches. Behind it the cave lies under the ground.
EARTH = 7.5


def noise(p, size, seed):
    """Smooth noise from -1 to 1 at points (n, 3)."""
    r = np.random.default_rng(seed); table = r.uniform(-1, 1, 4096).astype(np.float32); q = p/size; i = np.floor(q).astype(np.int64); f = (q-i).astype(np.float32); f = f*f*f*(f*(f*6-15)+10); out = np.zeros(len(p), np.float32)
    for c in range(8):
        o = np.array([c & 1, c >> 1 & 1, c >> 2 & 1]); k = i+o; h = (k[:, 0]*73856093 ^ k[:, 1]*19349663 ^ k[:, 2]*83492791) & 4095; w = np.ones(len(p), np.float32)
        for a in range(3): w = w*(f[:, a] if o[a] else 1-f[:, a])
        out += table[h]*w
    return out

def boulder(p, at, size, seed, turn=0., sides=17):
    """Distance to a stone with broken faces instead of round ones."""
    q = r(seed); i = np.arange(sides)+.5; up = 1-2*i/sides; a = np.pi*(1+5**.5)*i+q.uniform(0, 6); n = np.stack([np.cos(a)*np.sqrt(1-up*up), up, np.sin(a)*np.sqrt(1-up*up)], 1)+q.normal(0, .20, (sides, 3)); n /= np.linalg.norm(n, axis=1, keepdims=True); high = q.uniform(.76, 1.0, sides); w = p-np.array(at); c, s = np.cos(turn), np.sin(turn); w = np.stack([w[:, 0]*c+w[:, 2]*s, w[:, 1], -w[:, 0]*s+w[:, 2]*c], 1)/np.array(size); d = np.full(len(p), -9., np.float32)
    for k in range(sides): d = smax(d, (w@n[k]-high[k]).astype(np.float32), .05)
    return d*min(size)

def smin(a, b, k): h = np.clip(.5+.5*(b-a)/k, 0, 1); return b*(1-h)+a*h-k*h*(1-h)
def smax(a, b, k): return -smin(-a, -b, k)


class Cave:
    def __init__(self, id, title, seed, ways, rooms, drips=(), rocks=(), pools=(), spots=(), props=False, rough=1.):
        self.id, self.title, self.seed, self.ways, self.rooms, self.drips, self.rocks, self.pools, self.spots, self.props, self.rough = id, title, seed, ways, rooms, drips, rocks, pools, spots, props, rough
        pts = np.array([[p[0], p[1], p[2], p[3], p[4]] for w in ways for p in w]+[[c[0]+s*c[3], c[1], c[2]+t*c[4], 0, c[5]] for c in rooms for s in (-1, 1) for t in (-1, 1)])
        pad = 2.; self.low = np.array([min(pts[:, 0].min()-pts[:, 3].max(), -6.)-pad, min(pts[:, 1].min(), -1.6)-pad, pts[:, 2].min()-3-pad]); self.high = np.array([max(pts[:, 0].max()+pts[:, 3].max(), 6.)+pad, max((pts[:, 1]+pts[:, 4]).max(), 5.)+pad, 4.])

    def air(self, p):
        """Distance to the walls, negative in the air, and the height of the floor below."""
        best = np.full(len(p), 9., np.float32); weight = np.zeros(len(p), np.float32)+1e-9; floor = np.zeros(len(p), np.float32)
        def add(d, y):
            nonlocal best, floor, weight
            best = smin(best, d, .7); w = np.exp(-np.clip(d, -3, 9)*2.2); floor = floor+y*w; weight = weight+w
        for way in self.ways:
            for a, b in zip(way[:-1], way[1:]):
                a, b = np.array(a, float), np.array(b, float); d = b[[0, 2]]-a[[0, 2]]; t = np.clip(((p[:, [0, 2]]-a[[0, 2]])@d)/(d@d+1e-9), 0, 1); near = a+(b-a)*t[:, None]
                side = np.hypot(p[:, 0]-near[:, 0], p[:, 2]-near[:, 2]); up = p[:, 1]-near[:, 1]; w, h = near[:, 3], near[:, 4]
                add((np.sqrt((side/w)**2+((up-.42*h)/(.60*h))**2)-1)*np.minimum(w, .6*h), near[:, 1])
        for x, y, z, rx, rz, h in self.rooms:
            q = np.stack([(p[:, 0]-x)/rx, (p[:, 1]-y-.30*h)/(.70*h), (p[:, 2]-z)/rz], 1); add((np.linalg.norm(q, axis=1)-1)*min(rx, rz, .7*h), np.full(len(p), y))
        floor = floor/weight; s = self.seed; r = self.rough
        # Layers of the rock stand out as ledges.
        bent = p+np.stack([noise(p, 3.1, s+1), noise(p, 4., s+2), noise(p, 3.1, s+3)], 1)*.8; layers = noise(np.stack([bent[:, 0]*.12, bent[:, 1]*1.35, bent[:, 2]*.12], 1), 1., s+4)
        d = best+(noise(p, 2.6, s+5)*.46+noise(p, 1.15, s+6)*.24+noise(p, .55, s+7)*.085+layers*.34)*r
        for x, z, big, long, hangs in self.drips:
            # A cone of stone, thick where it began.
            y0 = self.level(floor, p, x, z) if not hangs else None
            side = np.hypot(p[:, 0]-x-noise(p, .7, s+9)*.05, p[:, 2]-z)
            if hangs:
                top = self.roof(x, z); f = np.clip((top-p[:, 1])/long, 0, 1); inside = (side-big*(1-f)**.75)*.75; inside = np.maximum(inside, (top-long-p[:, 1])*.5)
            else: f = np.clip((p[:, 1]-y0)/long, 0, 1); inside = (side-big*(1-f)**.6)*.75; inside = np.maximum(inside, (p[:, 1]-y0-long)*.5)
            d = smax(d, -(inside+noise(p, .35, s+11)*.03), .16)
        ground = floor+noise(p*[1, 0, 1], 1.9, s+12)*.10+noise(p*[1, 0, 1], .7, s+13)*.035
        for x, z, big, deep in self.pools: ground = ground-deep*np.clip(1.25-np.hypot(p[:, 0]-x, p[:, 2]-z)/big, 0, 1)**.8
        d = smax(d, ground-p[:, 1], .34)
        for x, z, a, b, c, turn in self.rocks:
            inside = boulder(p, (x, self.floor_at(x, z)+b*.45, z), (a, b, c), s+int(x*10)+50, turn)+noise(p, .8, s+15)*.08+noise(p, .4, s+16)*.05; d = smax(d, -inside, .10)
        return d, ground

    def floor_at(self, x, z):
        """The floor without its bumps, from the nearest way or room."""
        best, y = 9e9, 0.
        for way in self.ways:
            for a, b in zip(way[:-1], way[1:]):
                a, b = np.array(a, float), np.array(b, float); d = b[[0, 2]]-a[[0, 2]]; t = np.clip(((np.array([x, z])-a[[0, 2]])@d)/(d@d+1e-9), 0, 1); n = a+(b-a)*t; g = np.hypot(x-n[0], z-n[2])/n[3]
                if g < best: best, y = g, n[1]
        for cx, cy, cz, rx, rz, h in self.rooms:
            g = np.hypot((x-cx)/rx, (z-cz)/rz)
            if g < best: best, y = g, cy
        return y

    def level(self, floor, p, x, z): return self.floor_at(x, z)-.1

    def roof(self, x, z):
        for cx, cy, cz, rx, rz, h in self.rooms:
            g = np.hypot((x-cx)/rx, (z-cz)/rz)
            if g < 1: return cy+.30*h+.70*h*np.sqrt(1-g*g)+.25
        return self.floor_at(x, z)+2.6

    def rock(self, p):
        """The outcrop around the mouth."""
        s = self.seed; d = np.full(len(p), 9., np.float32)
        for k, (x, y, z, a, b, c, turn) in enumerate(((-2.8, .6, -1.9, 2.1, 2.7, 2.3, .3), (2.9, .9, -2.2, 2.0, 3.0, 2.4, -.4), (.2, 3.2, -2.7, 3.3, 1.5, 2.4, .1), (.1, 2.2, -5.4, 4.4, 2.5, 3.1, .7), (-4.4, -.5, .5, 1.3, 1.2, 1.3, 1.1), (3.9, -.6, .8, 1.1, 1.0, 1.2, .5), (-2.0, -.9, 1.6, .8, .7, .9, .2))):
            d = smin(d, boulder(p, (x, y, z), (a, b, c), s+k*7, turn), .22)
        # A collar around the passage closes the gaps between the stones.
        d = smin(d, smax(self.tube(p)-1.15, p[:, 2]+.35, .3), .45)
        bent = p+np.stack([noise(p, 2.7, s+21), noise(p, 3.3, s+22), noise(p, 2.9, s+23)], 1)*.7; layers = noise(np.stack([bent[:, 0]*.15, bent[:, 1]*1.2+bent[:, 0]*.12, bent[:, 2]*.15], 1), 1., s+24)
        d = d+noise(p, 1.9, s+25)*.30+noise(p, .85, s+26)*.13+noise(p, .42, s+27)*.055+layers*.20
        # The way in is level up to the ground outside and then dives under it.
        top = -.52*np.maximum(p[:, 2]-1.75, 0)-.02+noise(p*[1, 0, 1], .9, s+28)*.05; ramp = smax(smax(p[:, 1]-top, np.abs(p[:, 0]+noise(p, 1.3, s+29)*.3)-2.3, .4), np.maximum(np.maximum(p[:, 2]-4.4, -2.-p[:, 2]), -2.8-p[:, 1]), .3)
        return smin(d, ramp, .15)

    def tube(self, p):
        """Distance to the first stretch of the way in, without any roughness."""
        (x0, y0, z0, r0, h0), (x1, y1, z1, r1, h1) = self.ways[0][:2]; a = np.array([x0, y0+h0*.45, z0]); b = np.array([x1, y1+h1*.45, z1]); d = b-a; t = np.clip(((p-a)@d)/(d@d), 0, 1)
        return np.linalg.norm(p-a-t[:, None]*d, axis=1)-(r0+(r1-r0)*t)

    def solid(self, p):
        air, ground = self.air(p); rock = self.rock(p); earth = p[:, 2]+EARTH
        # Between the outcrop and the hill a crust around the passage keeps it whole.
        crust = np.maximum(air-1., p[:, 2]+.8); return np.maximum(np.minimum(np.minimum(rock, earth), crust), -air), air, rock, earth, ground

    def grid(self, step):
        n = np.ceil((self.high-self.low)/step).astype(int)+1; axes = [self.low[k]+np.arange(n[k])*step for k in range(3)]; g = np.stack(np.meshgrid(*axes, indexing="ij"), -1).reshape(-1, 3); out = [np.concatenate(x) for x in zip(*[self.solid(part.astype(np.float32)) for part in np.array_split(g, max(len(g)//400000, 1))])]; return n, [o.reshape(n) for o in out]


def surface(f, low, step):
    """Surface nets: one point in every cell the surface passes through."""
    n = np.array(f.shape); inside = f < 0; cells = n-1; corner = lambda a, b, c: f[a:a+cells[0], b:b+cells[1], c:c+cells[2]]; total = np.zeros((*cells, 3)); count = np.zeros(cells)
    grid = np.stack(np.meshgrid(*[np.arange(k) for k in cells], indexing="ij"), -1).astype(float); corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    for a in corners:
        for axis in range(3):
            if a[axis]: continue
            b = list(a); b[axis] = 1; va, vb = corner(*a), corner(*b); hit = (va < 0) != (vb < 0); t = np.where(hit, va/np.where(hit, va-vb, 1), 0); at = grid+np.array(a); at[..., axis] += t; total += at*hit[..., None]; count += hit
    used = count > 0; index = np.full(cells, -1); index[used] = np.arange(used.sum()); points = low+total[used]/count[used][:, None]*step; faces = []
    for axis in range(3):
        u, v = (axis+1) % 3, (axis+2) % 3; a = [slice(None)]*3; b = [slice(None)]*3; a[axis], b[axis] = slice(0, -1), slice(1, None); ia, ib = inside[tuple(a)], inside[tuple(b)]; cross = np.argwhere(ia != ib); cross = cross[(cross[:, u] > 0) & (cross[:, v] > 0) & (cross[:, u] < n[u]-1) & (cross[:, v] < n[v]-1)]; out = ia[tuple(cross.T)]; q = []
        for du, dv in ((1, 1), (0, 1), (0, 0), (1, 0)): c = cross.copy(); c[:, u] -= du; c[:, v] -= dv; q.append(index[tuple(c.T)])
        q = np.stack(q, 1); q[~out] = q[~out][:, ::-1]; faces += [q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
    return points, np.concatenate(faces)

def sample(f, low, step, p):
    q = np.clip((p-low)/step, 0, np.array(f.shape)-1.001); i = q.astype(int); t = q-i; out = 0.
    for c in range(8): o = np.array([c & 1, c >> 1 & 1, c >> 2 & 1]); w = np.prod(np.where(o, t, 1-t), 1); k = i+o; out = out+f[k[:, 0], k[:, 1], k[:, 2]]*w
    return out

def spread(air, low, step, start):
    """How far the air at each point is from the mouth, walking through the cave."""
    skip = 2; open_ = air[::skip, ::skip, ::skip] < .05; far = np.full(open_.shape, 1e9); near = np.round((start-low)/(step*skip)).astype(int); far[tuple(near)] = 0
    for turn in range(400):
        old = far.copy()
        for axis in range(3):
            for s in (1, -1): far = np.minimum(far, np.roll(far, s, axis)+step*skip)
        far = np.where(open_, far, 1e9)
        if np.array_equal(old, far): break
    # Walls take on what the air beside them has.
    for turn in range(2):
        for axis in range(3):
            for s in (1, -1): far = np.minimum(far, np.roll(far, s, axis)+step*skip)
    return np.where(far > 1e8, 60., far), step*skip

def carve(cave):
    """Everything slow about one cave: its surface for the eye and for the feet."""
    n, (f, air, rock, earth, ground) = cave.grid(FINE); points, faces = surface(f, cave.low, FINE)
    # The outside of the crust and of the earth lies in the ground and is never seen.
    cut = (sample(air, cave.low, FINE, points) > FINE) & (sample(rock, cave.low, FINE, points) > FINE); faces = faces[~cut[faces].any(1)]
    grad = np.stack(np.gradient(f, FINE), -1); N = np.stack([sample(grad[..., k], cave.low, FINE, points) for k in range(3)], 1); N = N/np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
    ao = np.zeros(len(points));
    for h, w in ((.3, .34), (.7, .28), (1.4, .22), (2.6, .16)): ao += w*np.clip(sample(f, cave.low, FINE, points+N*h)/h, 0, 1)
    far, wide = spread(air, cave.low, FINE, np.array([0, 1.2, 0.])); way = sample(far, cave.low, wide, points+N*.3); light = np.exp(-np.maximum(way-1.5, 0)/4.2); outside = points[:, 2] > -EARTH; onrock = outside & (np.abs(sample(rock, cave.low, FINE, points)) < np.abs(sample(air, cave.low, FINE, points))); light = np.where(onrock, 1, light)
    wet = np.clip(.35+noise(points, 3.4, cave.seed+31)*.6, 0, 1)*np.clip(way/8, 0, 1)
    for x, z, big, deep in cave.pools: wet = np.maximum(wet, np.clip(1.7-np.hypot(points[:, 0]-x, points[:, 2]-z)/big, 0, 1))
    used, faces = np.unique(faces, return_inverse=True); faces = faces.reshape(-1, 3); colour = np.stack([np.clip(ao*1.25+.08, 0, 1), light, wet, onrock.astype(float)], 1)[used]
    seen = (points[used], N[used], faces, colour)
    m, (g, air2, rock2, *_rest) = cave.grid(ROUGH); solid, tris = surface(g, cave.low, ROUGH); cut = (sample(air2, cave.low, ROUGH, solid) > ROUGH) & (sample(rock2, cave.low, ROUGH, solid) > ROUGH); tris = tris[~cut[tris].any(1)]; used2, tris = np.unique(tris, return_inverse=True); tris = tris.reshape(-1, 3); solid = solid[used2]
    shape(cave, air, f); print(cave.id, len(faces), "triangles,", len(tris), "solid", flush=True); return seen, solid, tris

def shape(cave, air, f):
    """What the game needs to know without looking at the surface: floor and roof, square by square."""
    k = round(MAP/FINE); xs = np.arange(cave.low[0], cave.high[0], MAP); zs = np.arange(cave.low[2], 2.3, MAP); ys = cave.low[1]+np.arange(air.shape[1])*FINE; low, high = [], []
    for j in range(len(zs)):
        for i in range(len(xs)):
            col = air[min(i*k, air.shape[0]-1), :, min(j*k, air.shape[2]-1)] < 0; at = np.flatnonzero(col)
            if len(at) < 4: low.append(1.); high.append(0.); continue
            top = at[-1]
            # Before the mouth there is nothing but sky, or the brow of the rock.
            while zs[j] > -.6 and ys[top] < 2.8 and f[min(i*k, air.shape[0]-1), top+1, min(j*k, air.shape[2]-1)] > 0: top += 1
            low.append(round(float(ys[at[0]])-.10, 2)); high.append(round(float(ys[top]), 2))
    spots = {}
    for kind, x, z, turn in cave.spots: spots.setdefault(kind, []).append((x, cave.floor_at(x, z), z, turn))
    text = ['[gd_resource type="Resource" script_class="CaveShape" format=3]', '', '[ext_resource type="Script" path="res://scripts/places/cave_shape.gd" id="1"]', '', '[resource]', 'script = ExtResource("1")', f'id = &"{cave.id}"', f'corner = Vector2({xs[0]:g}, {zs[0]:g})', f'step = {MAP:g}', f'columns = {len(xs)}', 'floors = PackedFloat32Array('+', '.join(f"{v:g}" for v in low)+')', 'roofs = PackedFloat32Array('+', '.join(f"{v:g}" for v in high)+')',
            'pools = PackedVector4Array('+', '.join(f"{x:g}, {cave.floor_at(x, z)-deep*.18:g}, {z:g}, {big*1.12:g}" for x, z, big, deep in cave.pools)+')', 'spots = {'+', '.join(f'&"{kind}": PackedVector4Array('+', '.join(f"{v:g}" for s in at for v in s)+')' for kind, at in spots.items())+'}', f'is_mine = {"true" if cave.props else "false"}',
            'way = PackedFloat32Array('+', '.join(f"{v:g}" for q in cave.ways[0][:3] for v in q)+')',
            'props = PackedVector4Array('+', '.join(f"{v:g}" for s in frames(cave) for v in s)+')', '']
    os.makedirs(os.path.join(ROOT, "data/places/shapes"), exist_ok=True); open(os.path.join(ROOT, f"data/places/shapes/{cave.id}.tres"), "w").write("\n".join(text))

def frames(cave):
    """Where a mine is held up by timber: place and the way the passage runs."""
    if not cave.props: return []
    out = []
    for w, way in enumerate(cave.ways):
        left = 1.6 if w == 0 else 2.4
        for a, b in zip(way[:-1], way[1:]):
            a, b = np.array(a, float), np.array(b, float); d = b-a; long = np.hypot(d[0], d[2]); t = left
            while t < long: at = a+d*t/long; out.append((at[0], at[1], at[2], np.arctan2(-d[0], -d[2]))); t += 2.7
            left = t-long
    return out


def drips(seed, room, count, tall=(0.5, 2.2)):
    """Stalactites, with stalagmites below some of them."""
    q = r(seed); x, y, z, rx, rz, h = room; out = []
    for i in range(count):
        a, g = q.uniform(0, 2*np.pi), np.sqrt(q.uniform(.05, .72)); at = (x+np.cos(a)*rx*g, z+np.sin(a)*rz*g); long = q.uniform(*tall); out.append((*at, .10+long*.11, long, True))
        if q.random() < .5: out.append((at[0]+q.normal(0, .05), at[1], .14+long*.13, long*q.uniform(.35, .75), False))
    return out

DEN = (.4, -1.5, -9.6, 3.4, 2.9, 2.9)
HALL = (-2.2, -4.6, -25.5, 8.2, 7.0, 7.4)
NOOK = (7.4, -4.2, -21.0, 2.7, 2.6, 2.9)
FORK_A, FORK_B = (-6.6, -3.0, -17.4, 3.7, 3.3, 3.7), (6.8, -4.4, -20.2, 4.6, 4.0, 4.6)
PAINT = (.8, -3.7, -20.4, 5.2, 4.6, 5.0)
FACE = (1.2, -6.2, -30.5, 3.2, 2.8, 3.1)
MOUTH = (0, 0, .9, 1.55, 2.5)
CAVES = [
    Cave("den", "a small dry hollow", 101, [[MOUTH, (0, -.45, -3.2, 1.35, 2.3), (.3, -1.3, -7.2, 1.45, 2.2)]], [DEN], rocks=[(-2.0, -10.6, .8, .55, .6, .4), (2.9, -8.4, .6, .4, .5, 1.1)], spots=[("chest", -.9, -11.0, .3), ("page", 1.7, -10.4, -.7), ("fire", .4, -9.2, 0)]),
    Cave("hall", "a long way down to a hall of dripstone", 202, [[MOUTH, (.2, -.6, -4.4, 1.35, 2.3), (1.8, -1.9, -9.5, 1.3, 2.2), (.6, -3.3, -14.8, 1.4, 2.5), (-1.2, -4.5, -20.0, 1.9, 3.0)], [(3.6, -4.5, -23.0, 1.3, 2.2), (6.4, -4.2, -21.4, 1.2, 2.1)]], [HALL, NOOK], drips=drips(7, HALL, 26)+drips(8, NOOK, 4, (.3, .8)), rocks=[(-8.0, -29.0, 1.1, .8, .9, .3), (2.6, -29.2, 1.2, .9, 1.0, 1.2), (-5.0, -20.2, .8, .6, .7, .9)], pools=[(-3.4, -26.6, 2.3, .75)], spots=[("chest", 8.4, -20.2, -1.9), ("page", 7.4, -22.4, 2.8), ("ore", -9.0, -25.2, 1.5), ("water", -3.4, -26.6, 0)]),
    Cave("fork", "two chambers and a choice between them", 303, [[MOUTH, (0, -.6, -4.2, 1.35, 2.3), (-.4, -1.8, -9.0, 1.4, 2.3), (-3.4, -2.6, -13.8, 1.25, 2.1), (-5.8, -3.0, -16.6, 1.4, 2.4)], [(-.4, -1.8, -9.0, 1.4, 2.3), (2.6, -3.0, -13.6, 1.15, 2.0), (5.6, -4.2, -18.0, 1.4, 2.3)]], [FORK_A, FORK_B], drips=drips(17, FORK_B, 9, (.4, 1.3)), rocks=[(-8.4, -18.8, .8, .6, .7, .2), (9.2, -22.4, 1.0, .8, .8, .8), (4.2, -22.2, .6, .45, .5, 2.)], spots=[("chest", -7.6, -19.2, .4), ("ore", 10.0, -20.6, -1.5), ("page", 5.2, -22.6, .2), ("fire", -6.4, -16.6, 0)]),
    Cave("painted", "a chamber with pictures older than anybody", 404, [[MOUTH, (-.3, -.6, -4.0, 1.6, 2.6), (-1.4, -1.8, -9.0, 1.5, 2.5), (-.2, -3.1, -14.4, 1.4, 2.4), (.4, -3.6, -17.4, 1.7, 2.7)]], [PAINT], drips=drips(27, PAINT, 5, (.3, .8)), rocks=[(4.6, -18.4, .8, .6, .7, .6), (-3.2, -23.0, .7, .5, .6, 1.4)], spots=[("page", 2.8, -22.8, -.3), ("offering", .8, -21.4, 0), ("painting", .8, -20.4, 0)], rough=.72),
    Cave("mine", "a mine that somebody dug and left", 505, [[MOUTH, (0, -1.1, -6.0, 1.30, 2.25), (0, -2.7, -13.5, 1.25, 2.2), (.4, -4.4, -21.0, 1.25, 2.2), (.9, -5.8, -27.6, 1.5, 2.4)], [(.1, -3.0, -15.0, 1.2, 2.15), (-4.6, -3.4, -16.6, 1.15, 2.1), (-8.6, -3.7, -16.2, 1.25, 2.1)], [(.4, -4.5, -21.4, 1.2, 2.15), (5.0, -4.9, -22.8, 1.15, 2.1), (7.6, -5.1, -24.8, 1.3, 2.1)]], [FACE], rocks=[(3.2, -32.0, .8, .6, .7, .4), (-9.4, -15.4, .5, .4, .45, 1.), (8.6, -25.6, .5, .4, .5, 0.)], spots=[("ore", -9.6, -16.6, 1.3), ("ore", 8.6, -26.0, -2.6), ("ore", .4, -33.0, 0), ("ore", 4.0, -29.4, -1.6), ("chest", -.9, -31.0, .8), ("page", 2.9, -30.0, -1.2)], props=True, rough=.62),
]

def build():
    b = Builder(); mat = b.material("cave_rock")
    with ProcessPoolExecutor(4) as pool: done = list(pool.map(carve, CAVES))
    for cave, ((points, N, faces, colour), solid, tris) in zip(CAVES, done):
        b.mesh(cave.id, [b.prim(points, N, points[:, [0, 2]]*.2, faces, mat, color=colour)]); b.mesh(cave.id+"_solid", [b.prim(solid, np.tile([0, 1., 0], (len(solid), 1)), solid[:, [0, 2]], tris, mat)])
    b.save(OUT+"places/caves.glb")

if __name__ == "__main__": build()
