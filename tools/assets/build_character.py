#!/usr/bin/env python3
"""Builds assets/characters/survivor.glb from MakeHuman's CC0 base mesh, clothes and rig.

The 163-bone MakeHuman rig is reduced to a game skeleton using Godot's humanoid
bone names. Standing, walking and running are recordings of real people, put onto the
skeleton by motion.py. Actions such as chopping are our own: the legs are solved from
planted feet, which keeps shoes from sliding over the ground.
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from glb import Builder, matrix_quat, normals
import motion
R = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..")); MH = R+"/.cache/dl/mh/makehuman/data/"; AS = R+"/.cache/mhassets/"

# ---- mesh -------------------------------------------------------------------
def load_obj(path, group=None):
    v, vt, faces, g = [], [], [], None
    for l in open(path, encoding="utf8", errors="ignore"):
        p = l.split()
        if not p: continue
        if p[0] == "v": v.append([float(x) for x in p[1:4]])
        elif p[0] == "vt": vt.append([float(x) for x in p[1:3]])
        elif p[0] == "g": g = p[1]
        elif p[0] == "f" and (group is None or g == group):
            c = [(int(q.split("/")[0])-1, int(q.split("/")[1])-1) for q in p[1:]]
            faces += [(c[0], c[i], c[i+1]) for i in range(1, len(c)-1)]
    return np.array(v), np.array(vt), np.array(faces)

base, base_vt, base_f = load_obj(MH+"3dobjs/base.obj", "body")
def target(name, w):
    for l in open(MH+"targets/macrodetails/"+name+".target"):
        if l[0] in "#\n": continue
        p = l.split(); base[int(p[0])] += w*np.array([float(x) for x in p[1:4]])
for n, w in (("caucasian-male-young", .5), ("asian-male-young", .25), ("african-male-young", .25), ("universal-male-young-averagemuscle-averageweight", .6), ("universal-male-young-maxmuscle-averageweight", .4), ("proportions/male-young-averagemuscle-averageweight-idealproportions", .5)): target(n, w)

rig = json.load(open(MH+"rigs/default.mhskel")); wj = json.load(open(MH+"rigs/default_weights.mhw"))["weights"]
joint = lambda n: base[rig["joints"][n]].mean(0)
J = lambda b: joint(rig["bones"][b]["head"])

# ---- skeleton: our bone -> (parent, MakeHuman bone for its head) ------------
BONES = {"Hips": (None, None), "Spine": ("Hips", "spine05"), "Chest": ("Spine", "spine03"), "UpperChest": ("Chest", "spine01"), "Neck": ("UpperChest", "neck01"), "Head": ("Neck", "head")}
MAP = {"root": "Hips", "pelvis.L": "Hips", "pelvis.R": "Hips", "spine05": "Spine", "spine04": "Spine", "spine03": "Chest", "spine02": "Chest", "spine01": "UpperChest", "neck01": "Neck", "neck02": "Neck", "neck03": "Neck", "head": "Head"}
FINGERS = ("Thumb", "Index", "Middle", "Ring", "Little")
for s, S in (("L", "Left"), ("R", "Right")):
    BONES.update({S+"Shoulder": ("UpperChest", "clavicle."+s), S+"UpperArm": (S+"Shoulder", "upperarm01."+s), S+"LowerArm": (S+"UpperArm", "lowerarm01."+s), S+"Hand": (S+"LowerArm", "wrist."+s), S+"UpperLeg": ("Hips", "upperleg01."+s), S+"LowerLeg": (S+"UpperLeg", "lowerleg01."+s), S+"Foot": (S+"LowerLeg", "foot."+s), S+"Toes": (S+"Foot", "toe2-1."+s)})
    MAP.update({"clavicle."+s: S+"Shoulder", "shoulder01."+s: S+"Shoulder", "upperarm01."+s: S+"UpperArm", "upperarm02."+s: S+"UpperArm", "lowerarm01."+s: S+"LowerArm", "lowerarm02."+s: S+"LowerArm", "wrist."+s: S+"Hand", "upperleg01."+s: S+"UpperLeg", "upperleg02."+s: S+"UpperLeg", "lowerleg01."+s: S+"LowerLeg", "lowerleg02."+s: S+"LowerLeg", "foot."+s: S+"Foot"})
    for f in range(1, 6):
        for k in range(1, 4):
            n = f"{S}{FINGERS[f-1]}{k}"; BONES[n] = (S+"Hand" if k == 1 else f"{S}{FINGERS[f-1]}{k-1}", f"finger{f}-{k}.{s}"); MAP[f"finger{f}-{k}.{s}"] = n
        for k in range(1, 4): MAP[f"toe{f}-{k}.{s}"] = S+"Toes"
names = list(BONES); idx = {n: i for i, n in enumerate(names)}
def owner(b):
    while b not in MAP: b = rig["bones"][b]["parent"]
    return MAP[b]
W = np.zeros((len(base), len(names)))
for b, lst in wj.items():
    a = np.array(lst); np.add.at(W[:, idx[owner(b)]], a[:, 0].astype(int), a[:, 1])

# ---- clothing ----------------------------------------------------------------
def fit(kind, name):
    d = AS+f"{kind}/{name}/{name}"; ref, wt, off, dele, scale, mode = [], [], [], set(), [1, 1, 1], None
    for l in open(d+".mhclo", encoding="utf8"):
        p = l.split()
        if not p: mode = mode if mode == "verts" else mode; continue
        if p[0] in ("x_scale", "y_scale", "z_scale"):
            k = "xyz".index(p[0][0]); scale[k] = abs(base[int(p[1])][k]-base[int(p[2])][k])/float(p[3])
        elif p[0] == "obj_file": obj = os.path.join(os.path.dirname(d), p[1])
        elif p[0] == "verts": mode = "verts"
        elif p[0] == "delete_verts": mode = "del"
        elif mode == "verts" and p[0].lstrip("-").isdigit():
            if len(p) == 1: ref.append([int(p[0])]*3); wt.append([1, 0, 0]); off.append([0, 0, 0])
            else: ref.append([int(x) for x in p[:3]]); wt.append([float(x) for x in p[3:6]]); off.append([float(x) for x in p[6:9]])
        elif mode == "del":
            i = 0
            while i < len(p):
                if i+2 < len(p) and p[i+1] == "-": dele.update(range(int(p[i]), int(p[i+2])+1)); i += 3
                else: dele.add(int(p[i])); i += 1
        elif p[0][0].isalpha(): mode = None
    v, vt, f = load_obj(obj); ref, wt, off = np.array(ref), np.array(wt), np.array(off)
    assert len(ref) == len(v), (name, len(ref), len(v))
    pos = (base[ref]*wt[..., None]).sum(1)+off*np.array(scale); w = (W[ref]*np.clip(wt, 0, 1)[..., None]).sum(1)
    return pos, vt, f, w, dele

def split(pos, vt, f, w):
    """One vertex per position/uv pair, with smooth normals taken before the split."""
    n = normals(pos, f[:, :, 0]); u, inv = np.unique(f.reshape(-1, 2), axis=0, return_inverse=True)
    uv = vt[u[:, 1]].copy(); uv[:, 1] = 1-uv[:, 1]
    ww = w[u[:, 0]]; o = np.argsort(-ww, 1)[:, :4]; top = np.take_along_axis(ww, o, 1); top /= np.maximum(top.sum(1, keepdims=True), 1e-9)
    return pos[u[:, 0]], n[u[:, 0]], uv, inv.reshape(-1, 3), o, top

OUTFIT, SHOES, HAIR = "male_casualsuit05", "shoes01", "short02"
suit, shoes, hair = fit("clothes", OUTFIT), fit("clothes", SHOES), fit("hair", HAIR)
eyes, brows, lashes = fit("eyes", "low-poly"), fit("eyebrows", "eyebrow001"), None
hidden = suit[4] | shoes[4]
body_f = base_f[~np.isin(base_f[:, :, 0], list(hidden)).all(1)]
origin = np.array([0, min(shoes[0][:, 1]), 0]); S = 0.1; put = lambda p: (p-origin)*S
head = {n: (put(J(m)) if m else None) for n, (_, m) in BONES.items()}
head["Hips"] = (head["LeftUpperLeg"]+head["RightUpperLeg"])/2+np.array([0, .05, 0])
print("height %.2f m" % (put(base[base_f[:, :, 0].ravel()])[:, 1].max()))

def weathered(img):
    """Turns the blue denim into worn brown canvas and calms the bright shirt."""
    a = np.asarray(img, float)/255; l = a @ [.3, .59, .11]; blue = np.clip((a[..., 2]-a[..., 0])*7-.15, 0, 1)[..., None]; canvas = (.10+.42*l[..., None])*np.array([1.05, .90, .70])
    # Bleached patches inside the denim are grey, not blue: catch them through a blurred mask.
    near = np.asarray(Image.fromarray((blue[..., 0]*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(14)), float)/255; pale = np.clip((near-.35)*4, 0, 1)*np.clip((l-.30)*6, 0, 1)
    blue = np.maximum(blue, pale[..., None]); canvas = (.10+.42*np.minimum(l, .42+.25*(l-.42))[..., None])*np.array([1.05, .90, .70])
    a = a*(1-blue)+canvas*blue; red = np.clip((a[..., 0]-a[..., 1])*5-.6, 0, 1)[..., None]; a = a*(1-red*.55)+l[..., None]*np.array([.75, .55, .42])*red*.55
    return Image.fromarray((np.clip(a, 0, 1)*255).astype(np.uint8))
def darker(img, f): return Image.fromarray((np.asarray(img, float)*np.array(f)).clip(0, 255).astype(np.uint8))
b = Builder(); im = lambda p, s=1024, m="RGB": Image.open(p).convert(m).resize((s, s), Image.LANCZOS)
def first(d, *keys): return next(d+"/"+f for f in sorted(os.listdir(d)) if all(k in f for k in keys) and f.endswith(".png"))
mats = {
 "skin": b.material("skin", im(AS+"skins/young_caucasian_male/young_lightskinned_male_diffuse.png"), rough=.55),
 "suit": b.material("outfit", weathered(im(first(AS+"clothes/"+OUTFIT, "diffuse"))), im(first(AS+"clothes/"+OUTFIT, "normal")), rough=.92),
 "shoes": b.material("shoes", darker(im(first(AS+"clothes/"+SHOES, "diffuse"), 512), (.55, .5, .46)), im(first(AS+"clothes/"+SHOES, "normal"), 512), rough=.7),
 "hair": b.material("hair", im(first(AS+"hair/"+HAIR, "diffuse"), 1024, "RGBA"), rough=.75, alpha=.35, double=True),
 "eyes": b.material("eyes", im(AS+"eyes/materials/"+next(f for f in sorted(os.listdir(AS+"eyes/materials")) if "brown" in f and f.endswith(".png")), 512), rough=.15),
 "brows": b.material("brows", im(first(AS+"eyebrows/eyebrow001"), 256, "RGBA"), rough=.9, alpha=.3, double=True)}
prims = []
for part, m in (((base, base_vt, body_f, W), "skin"), (suit, "suit"), (shoes, "shoes"), (hair, "hair"), (eyes, "eyes"), (brows, "brows")):
    p, n, uv, t, jn, wt = split(put(part[0]), part[1], part[2], part[3]); prims.append(b.prim(p, n, uv, t, mats[m], jn, wt)); print(m, len(t), "triangles")

# ---- the reed cape: hanging strips that move with the body, shown when it is worn ----
from build_crafted import reed_picture, rope, wound
from build_nature import unit as unit_rows
def reed_cape():
    rng = np.random.default_rng(27); p, f, w = put(suit[0]), suit[2][:, :, 0], suit[3]; n = normals(p, f); pick = lambda *b_: w[:, [idx[x+y] for x in ("Left", "Right") for y in b_]].sum(1); fore, upper = pick("LowerArm", "Hand"), pick("UpperArm")
    waist = head["Hips"][1]+.06; ok = (p[:, 1] > waist) & (fore < .45); shell = f[ok[f].all(1)]; T = p[shell]; area = np.linalg.norm(np.cross(T[:, 1]-T[:, 0], T[:, 2]-T[:, 0]), axis=1); used = np.unique(shell); sp, sn, sw = p[used], n[used], w[used]
    P, N, U, I, G, count = [p+n*.011], [n], [np.stack([np.arctan2(p[:, 0], p[:, 2])*1.6, p[:, 1]*2.2], 1)], [shell], [w], len(p)
    for k in rng.choice(len(shell), 1500, p=area/area.sum()):
        a = rng.dirichlet([1, 1, 1]); at = a@p[shell[k]]; up = unit(a@n[shell[k]]); own = a@w[shell[k]]; arm = a@upper[shell[k]]; side = "Left" if at[0]*head["LeftUpperArm"][0] > 0 else "Right"; along = unit(head[side+"LowerArm"]-head[side+"UpperArm"]); d = unit(np.array([0, -1., 0])*(1-arm)+along*arm); d = unit(d+rng.normal(0, .07, 3)); L = rng.uniform(.13, .22); path, wt = [], []
        for s in np.linspace(0, 1, 5):
            c = at+d*L*s; j = np.argmin(((sp-c)**2).sum(1)); gap = .011+.022*s+rng.random()*.004; c = c+sn[j]*max(gap-(c-sp[j])@sn[j], 0); path.append(c); wt.append(own*(1-.45*s)+sw[j]*.45*s)
        path = np.array(path); t = unit_rows(np.gradient(path, axis=0)); x = unit_rows(np.cross(t, up)); y = unit_rows(np.cross(x, t)); y *= np.sign((y@up))[:, None]; wide = rng.uniform(.0035, .0065)*np.array([.7, 1, 1, .8, .15])
        # A flat strip with a raised middle, so that it catches light like a dry leaf.
        for q_, off in ((-1, 0), (0, .0022), (1, 0)): P.append(path+x*(q_*wide)[:, None]+y*off); N.append(unit_rows(y+x*q_*.7)); G.append(np.array(wt)); U.append(np.stack([np.full(5, k*.137+q_*.018), np.linspace(0, .45, 5)+k*.29], 1))
        tri = np.array([(o+i, o+i+1, o+i+5) if s_ == 0 else (o+i+1, o+i+6, o+i+5) for o in (0, 5) for i in range(4) for s_ in (0, 1)]); I.append(tri+count); count += 15
    around = np.linspace(0, 2*np.pi, 72); neck = head["Neck"]; near = sp[np.abs(sp[:, 1]-neck[1]) < .05]-neck; ring = []
    for a in around: d = np.array([np.sin(a), 0, np.cos(a)]); m = near[(near@d) > .8*np.linalg.norm(near[:, [0, 2]], axis=1)]; ring.append(np.percentile(m@d, 30)+.016 if len(m) else np.nan)
    ring = np.array(ring); good = ~np.isnan(ring); ring = np.interp(around, around[good], ring[good], period=2*np.pi); ring = np.convolve(np.r_[ring[-9:-1], ring, ring[1:9]], np.ones(9)/9, "same")[8:-8]; print("collar", ring.min().round(3), ring.max().round(3))
    collar = [rope(np.stack([neck[0]+np.sin(around)*(ring+k*.004), np.full(72, neck[1]+.006-k*.010)-.02*np.cos(around)*1.0, neck[2]+np.cos(around)*(ring+k*.004)], 1), .0046).out() for k in range(3)]
    def pack(p_, n_, u_, t_, g_, m): o = np.argsort(-g_, 1)[:, :4]; top = np.take_along_axis(g_, o, 1); return b.prim(p_, n_, u_, t_, m, o, top/np.maximum(top.sum(1, keepdims=True), 1e-9))
    straw = reed_picture(np.random.default_rng(31)); chest = np.zeros(len(names)); chest[idx["UpperChest"]] = 1; cord = b.material("cape_cord", rough=.95, factor=(.30, .225, .115, 1)); two = b.material("cape_reeds", straw, rough=.88, double=True)
    under = b.material("cape_lining", reed_picture(np.random.default_rng(32), 256, 256, .55), rough=.95, double=True); lining = pack(P[0], N[0], U[0], wound(P[0], N[0], I[0]), G[0], under)
    p_, n_, u_, g_ = (np.concatenate(x) for x in (P, N, U, G)); tri = np.concatenate(I[1:]); tri = wound(p_, n_, tri); keep, back = np.unique(tri, return_inverse=True); print("cape", len(tri), "triangles")
    return [pack(p_[keep], n_[keep], u_[keep], back.reshape(-1, 3), g_[keep], two), lining]+[pack(c[0], c[1], c[2], c[3], np.tile(chest, (len(c[0]), 1)), cord) for c in collar]

def pack_straps(gap):
    """Two woven straps for the back basket, laid over the shoulders and under the arms."""
    p, f, w = put(suit[0]), suit[2][:, :, 0], suit[3]; n = normals(p, f); torso = w[:, [idx[k] for k in ("LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand")]].sum(1) < .35; p, n, w = p[torso], n[torso], w[torso]; out = []
    for side in (-1, 1):
        keys = np.array([[.075, 1.40, -.19], [.095, 1.50, -.09], [.105, 1.52, .02], [.110, 1.44, .12], [.125, 1.32, .16], [.155, 1.20, .12], [.165, 1.12, .02], [.140, 1.08, -.09], [.085, 1.07, -.17]])*[side, 1, 1]; s = np.linspace(0, 8, 90); path = np.stack([np.interp(s, np.arange(9), keys[:, k]) for k in range(3)], 1)
        for _ in range(4): path[1:-1] = (path[:-2]+2*path[1:-1]+path[2:])/4
        d = unit_rows(np.gradient(path, axis=0)); near = np.array([np.argmin(((p-c)**2).sum(1)) for c in path]); face = n[near]; across = unit_rows(np.cross(d, face))
        for k in (-1.5, -.5, .5, 1.5):
            q_ = path+across*k*.0082; hit = np.array([np.argmin(((p-c)**2).sum(1)) for c in q_]); lift = gap-((q_-p[hit])*n[hit]).sum(1); lift = np.convolve(np.pad(lift, 4, "edge"), np.ones(9)/9, "valid"); lift[:6] *= np.linspace(0, 1, 6); lift[-6:] *= np.linspace(1, 0, 6); out.append(rope(q_+n[hit]*lift[:, None], .0046).out())
    count = 0; tri = []
    for o in out: tri.append(o[3]+count); count += len(o[0])
    P, N, U = (np.concatenate([o[k] for o in out]) for k in range(3)); g = np.concatenate([w[np.argmin(((p[None]-P[i:i+512, None])**2).sum(2), 1)] for i in range(0, len(P), 512)]); o = np.argsort(-g, 1)[:, :4]; top = np.take_along_axis(g, o, 1); print("straps", sum(len(t) for t in tri), "triangles")
    return [b.prim(P, N, U, np.concatenate(tri), b.material(f"straps_{gap}", rough=.95, factor=(.26, .19, .10, 1)), o, top/np.maximum(top.sum(1, keepdims=True), 1e-9))]

# ---- leather clothes: shells over the body's own shape, with a rolled seam along every edge ----
from build_water import leather
from build_nature import Mesh as Tubes
def shell_of(pos, f, keep, gap, calm=6):
    """The kept faces moved out by gap (one number per vertex), with the small folds smoothed away."""
    tri = f[:, :, 0]; use = keep[tri].all(1); n = normals(pos, tri); out = pos+n*gap[:, None]; e = tri[use][:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2)
    for _ in range(calm):
        total = np.zeros_like(out); count = np.zeros(len(out)); [np.add.at(total, e[:, i], out[e[:, 1-i]]) for i in (0, 1)]; [np.add.at(count, e[:, i], 1) for i in (0, 1)]; ok = count > 0; mean = out.copy(); mean[ok] = total[ok]/count[ok, None]; out = out*.5+mean*.5
        # Never closer to the body than most of the gap.
        lack = np.maximum(gap*.75-((out-pos)*n).sum(1), 0); out += n*lack[:, None]
    return out, f[use]

def edges_of(tri):
    """Closed loops of vertices along the open edges, longest first."""
    e = tri[:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2); once = {}
    for a, c in e.tolist(): once[(a, c)] = 1
    nxt = {a: c for a, c in once if (c, a) not in once}; loops = []
    while nxt:
        a, c = nxt.popitem(); loop = [a]
        while c in nxt: loop.append(c); c = nxt.pop(c)
        loops.append(loop)
    return sorted(loops, key=len, reverse=True)

def skinned(m, w, mat): o = np.argsort(-w, 1)[:, :4]; top = np.take_along_axis(w, o, 1); return b.prim(m[0], m[1], m[2], m[3], mat, o, top/np.maximum(top.sum(1, keepdims=True), 1e-9))
def along(path, closed, radius, near, near_w, mat, sides=8, rounds=3):
    """A round seam along a line, moving with the nearest points of the body."""
    path = np.array(path, float)
    for _ in range(rounds): path = (np.roll(path, 1, 0)+2*path+np.roll(path, -1, 0))/4 if closed else np.vstack([path[:1], (path[:-2]+2*path[1:-1]+path[2:])/4, path[-1:]])
    if closed: path = np.vstack([path, path[:1]])
    m = Tubes().tube(path, np.full(len(path), radius), sides, (6, 1)).out(); hit = np.array([np.argmin(((near-c)**2).sum(1)) for c in m[0]]); return skinned(m, near_w[hit], mat)

hide_, dark_ = b.material("worn_leather", leather(), rough=.62, double=True), b.material("worn_leather_dark", darker(leather(), (.62, .60, .60)), rough=.58, double=True); lace = b.material("laces", rough=.95, factor=(.30, .225, .115, 1)); peg = b.material("toggles", rough=.8, factor=(.36, .24, .13, 1))
of = lambda w, *keys: w[:, [i for i, k in enumerate(names) if any(x in k for x in keys)]].sum(1)
FINGER = ("Hand",)+FINGERS

def jacket():
    p, vt, f, w = put(suit[0]), suit[1], suit[2], suit[3]; hem = head["Hips"][1]-.055; keep = (p[:, 1] > hem) & (of(w, "UpperLeg") < .75); fore = of(w, "LowerArm"); gap = .012+.010*np.clip((hem+.16-p[:, 1])/.16, 0, 1)+.003*fore; out, faces = shell_of(p, f, keep, gap); used = np.unique(faces[:, :, 0]); near, near_w = out[used], w[used]
    a, n, uv, t, jn, wt = split(out, vt*3.2, faces, w); parts = [b.prim(a, n, uv, t, hide_, jn, wt)]; print("jacket", len(t), "triangles")
    for loop in edges_of(faces[:, :, 0]):
        if len(loop) > 9: parts.append(along(out[loop], True, .0062, near, near_w, dark_))
    # The front: a flap down the middle, closed with pegs.
    front = near[(near[:, 2] > 0) & (np.abs(near[:, 0]) < .05)]; ys = np.linspace(front[:, 1].min()+.004, head["Neck"][1]-.035, 34); at = lambda x_, y_: np.array([x_, y_, np.max(near[np.argsort(((near[:, :2]-[x_, y_])**2).sum(1)+(near[:, 2] < 0)*9)[:4], 2])]); line = np.array([at(.012, y) for y in ys]); line[:, 2] = np.convolve(np.pad(line[:, 2], 3, "edge"), np.ones(7)/7, "valid")
    parts.append(along(line+[0, 0, .002], False, .0045, near, near_w, dark_))
    for k in np.linspace(3, 30, 6).astype(int):
        c = line[k]+[0, 0, .008]; parts.append(along([c+[-.017, .001, -.001], c, c+[.017, -.001, -.001]], False, .0042, near, near_w, peg, 9, 0)); parts.append(along([c+[-.030, 0, -.006], c+[-.012, .002, .002], c+[.012, -.002, .002], c+[.026, 0, -.006]], False, .0016, near, near_w, lace, 6, 0))
    # A belt of cord where the waist is.
    waist = head["Spine"][1]+.035; ring = []
    for a_ in np.linspace(0, 2*np.pi, 60, endpoint=False):
        d = np.array([np.sin(a_), 0, np.cos(a_)]); c = near[(np.abs(near[:, 1]-waist) < .035) & (of(near_w, "Arm", "Hand") < .2)]-[head["Spine"][0], 0, head["Spine"][2]]; m_ = c[(c@d) > .86*np.linalg.norm(c[:, [0, 2]], axis=1)]; ring.append(np.max(m_@d)+.0035 if len(m_) else np.nan)
    ring = np.array(ring); ok = ~np.isnan(ring); ang = np.linspace(0, 2*np.pi, 60, endpoint=False); ring = np.interp(ang, ang[ok], ring[ok], period=2*np.pi)
    for y_ in (0, .011): parts.append(along(np.stack([head["Spine"][0]+np.sin(ang)*ring, np.full(60, waist+y_), head["Spine"][2]+np.cos(ang)*ring], 1), True, .0055, near, near_w, lace))
    return parts

ivory = b.material("bone_plates", rough=.5, factor=(.66, .58, .42, 1))
def bone_vest():
    """Leather without sleeves, with rows of split bones sewn on before and behind."""
    p, vt, f, w = put(suit[0]), suit[1], suit[2], suit[3]; hem = head["Hips"][1]+.005; keep = (p[:, 1] > hem) & (of(w, "UpperLeg") < .6) & (of(w, "UpperArm", "LowerArm", "Hand") < .42); gap = .012+.006*np.clip((hem+.12-p[:, 1])/.12, 0, 1); out, faces = shell_of(p, f, keep, gap); used = np.unique(faces[:, :, 0]); near, near_w = out[used], w[used]
    a, n, uv, t, jn, wt = split(out, vt*3.2, faces, w); parts = [b.prim(a, n, uv, t, hide_, jn, wt)]; print("bone vest", len(t), "triangles")
    for loop in edges_of(faces[:, :, 0]):
        if len(loop) > 9: parts.append(along(out[loop], True, .0062, near, near_w, dark_))
    top = head["Neck"][1]-.095; low = hem+.092; body = near[of(near_w, "Arm", "Hand") < .25]
    def at(x_, y_, s):
        side = body[body[:, 2]*s > -.01]; o = np.argsort(((side[:, :2]-[x_, y_])**2).sum(1))[:5]; return np.array([x_, y_, np.median(side[o, 2])])
    rows = np.arange(low, top, .0265)
    for s in (1, -1):
        for k, y in enumerate(rows):
            wide = np.interp(y, [low, low+.15, top-.04, top], [.118, .128, .124, .090])
            for sg in (1, -1):
                xs = np.linspace(.014, wide, 6)*sg; line = np.array([at(x, y, s) for x in xs]); line[:, 2] = np.polyval(np.polyfit(xs, line[:, 2], 2), xs)+s*.011
                parts.append(along(line, False, .0098, near, near_w, ivory, 9, 0))
        for x in (-.128, -.008, .008, .128): parts.append(along([at(np.clip(x, -.12, .12), y, s)*[0, 1, 1]+[x, 0, s*(.012 if abs(x) > .1 else .021)] for y in rows], False, .0026, near, near_w, lace, 6, 1))
    return parts

def boots():
    parts = []; p, vt, f, w = put(shoes[0]), shoes[1], shoes[2], shoes[3]; n = normals(p, f[:, :, 0]); low = np.clip((.022-p[:, 1])/.012, 0, 1); a, n_, uv, t, jn, wt = split(p+n*(.0045+.003*low)[:, None], vt*2.6, f, w); parts.append(b.prim(a, n_, uv, t, dark_, jn, wt))
    p, vt, f, w = put(suit[0]), suit[1], suit[2], suit[3]; top = .335; out, faces = shell_of(p, f, (p[:, 1] < top) & (of(w, "LowerLeg", "Foot", "Toes") > .3), .0085+.004*np.clip((p[:, 1]-.24)/.09, 0, 1), 10); used = np.unique(faces[:, :, 0]); near, near_w = out[used], w[used]; a, n_, uv, t, jn, wt = split(out, vt*3.2, faces, w); parts.append(b.prim(a, n_, uv, t, hide_, jn, wt)); print("boots", len(t), "triangles")
    for loop in edges_of(faces[:, :, 0]):
        if len(loop) > 7: parts.append(along(out[loop], True, .0058, near, near_w, dark_))
    ang = np.linspace(0, 2*np.pi, 40, endpoint=False)
    for s_ in (-1, 1):
        mine = near[near[:, 0]*s_ > 0]
        for y_ in (.115, .19, .265):
            c = mine[np.abs(mine[:, 1]-y_) < .035]; mid = (c.min(0)+c.max(0))/2; ring = []
            for a_ in ang: d = np.array([np.sin(a_), 0, np.cos(a_)]); q_ = c-mid; m_ = q_[(q_@d) > .85*np.linalg.norm(q_[:, [0, 2]], axis=1)]; ring.append(np.max(m_@d)+.002 if len(m_) else np.nan)
            ring = np.array(ring); ok = ~np.isnan(ring); ring = np.interp(ang, ang[ok], ring[ok], period=2*np.pi)
            for k in (0, .008): parts.append(along(np.stack([mid[0]+np.sin(ang)*ring, y_+k+.006*np.sin(ang), mid[2]+np.cos(ang)*ring], 1), True, .0036, near, near_w, lace))
    return parts

def gloves():
    parts = []; p, vt, f, w = put(base), base_vt, base_f, W; hand = of(w, *FINGER); far = np.min([np.linalg.norm(p-head[x+"Hand"], axis=1) for x in ("Left", "Right")], 0); arm = (of(w, "LowerArm") > .4) & (far < .075); keep = (hand > .5) | arm; print("sleeve to the wrist", np.min(np.linalg.norm(put(suit[0])-head["LeftHand"], axis=1)).round(3))
    out, faces = shell_of(p, f, keep, .0026+.012*np.clip((far-.02)/.05, 0, 1)*(hand < .5), 1); used = np.unique(faces[:, :, 0]); near, near_w = out[used], w[used]; a, n_, uv, t, jn, wt = split(out, vt*4., faces, w); parts.append(b.prim(a, n_, uv, t, hide_, jn, wt)); print("gloves", len(t), "triangles")
    for loop in edges_of(faces[:, :, 0]):
        if len(loop) > 7: parts.append(along(out[loop], True, .0042, near, near_w, dark_))
    return parts

# ---- posing -------------------------------------------------------------------
def rot(axis, deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a); x, y, z = axis
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]]); return np.eye(3)+s*k+(1-c)*k@k
X, Y, Z = np.eye(3); unit = lambda v: v/np.linalg.norm(v)
def frame(d, pole): y = unit(d); z = unit(pole-y*(pole@y)); return np.stack([np.cross(y, z), y, z], 1)
def aim(d0, p0, d1, p1): return frame(d1, p1) @ frame(d0, p0).T
L1 = np.linalg.norm(head["LeftLowerLeg"]-head["LeftUpperLeg"]); L2 = np.linalg.norm(head["LeftFoot"]-head["LeftLowerLeg"]); A0 = head["LeftFoot"][1]; HIP = head["Hips"][1]

def pose(hip=(0, 0, 0), hip_rot=(0, 0, 0), spine=(0, 0, 0), neck=(0, 0, 0), feet=None, arms=None, grip=(12, 12)):
    """Everything in metres and degrees, model facing +Z. Returns bone -> (local rotation, hip position)."""
    G = {}; eul = lambda e: rot(Y, e[1]) @ rot(X, e[0]) @ rot(Z, e[2])
    G["Hips"] = eul(hip_rot); hp = head["Hips"]+np.array(hip); P = {"Hips": hp}
    for n in ("Spine", "Chest", "UpperChest"): G[n] = G[BONES[n][0]] @ eul(np.array(spine)/3)
    for n in ("Neck", "Head"): G[n] = G[BONES[n][0]] @ eul(np.array(neck)/2)
    for S_, sg, k in (("Left", 1, 0), ("Right", -1, 1)):
        hj = hp+G["Hips"] @ (head[S_+"UpperLeg"]-head["Hips"]); f = feet[k]      # (x, y, z, pitch, knee out)
        t = np.array([head[S_+"Foot"][0]+sg*f[0], A0+f[1], head[S_+"Foot"][2]+f[2]]); d = t-hj; l = np.linalg.norm(d); mx = (L1+L2)*.998
        if l > mx: d *= mx/l; l = mx
        pole = unit(np.array([sg*f[4], .12, 1.])); c = np.clip((L1**2+l**2-L2**2)/(2*L1*l), -1, 1); u = unit(d); pr = unit(pole-u*(pole@u)); kn = hj+u*L1*c+pr*L1*np.sqrt(1-c*c)
        r0 = head[S_+"LowerLeg"]-head[S_+"UpperLeg"]; r1 = head[S_+"Foot"]-head[S_+"LowerLeg"]
        G[S_+"UpperLeg"] = aim(r0, Z, kn-hj, pr); G[S_+"LowerLeg"] = aim(r1, Z, hj+d-kn, pr); G[S_+"Foot"] = rot(Y, sg*6) @ rot(X, f[3]); G[S_+"Toes"] = rot(Y, sg*6) @ rot(X, min(f[3], 0) if f[3] < 0 else max(f[3]-35, 0)*.6)
        a = arms[k]  # (swing forward, out from the body, elbow bend, inward turn, wrist)
        G[S_+"Shoulder"] = G["UpperChest"] @ rot(Z, sg*(-3+max(a[1]-60, 0)*.25)); C = G["UpperChest"]
        ud = rot(X, -a[0]) @ rot(Z, sg*a[1]) @ -Y; back = rot(X, -a[0]) @ rot(Z, sg*a[1]) @ rot(Y, -sg*a[3]) @ -Z
        r0 = head[S_+"LowerArm"]-head[S_+"UpperArm"]; r1 = head[S_+"Hand"]-head[S_+"LowerArm"]; hinge = unit(np.cross(ud, back))
        G[S_+"UpperArm"] = C @ aim(r0, -Z, ud, back); fd = rot(hinge, -a[2]) @ ud; fb = rot(hinge, -a[2]) @ back
        along = -unit(r1); G[S_+"LowerArm"] = C @ aim(r1, -Z, fd, fb) @ rot(along, -sg*35)
        # Half of the palm's turn happens in the forearm, half at the wrist, as in a real arm.
        fdir = unit(head[S_+"Middle1"]-head[S_+"Hand"]); across = unit(head[S_+"Little1"]-head[S_+"Index1"]); palm = unit(np.cross(across, fdir))
        if palm[2]-palm[1] < 0: palm = -palm
        G[S_+"Hand"] = G[S_+"LowerArm"] @ rot(along, -sg*40) @ rot(np.cross(fdir, palm), a[4])
        for fi, F in enumerate(FINGERS):
            for q in range(1, 4):
                n = f"{S_}{F}{q}"; d = unit(head[f"{S_}{F}2"]-head[f"{S_}{F}1"]); ax = unit(np.cross(d, unit(palm+.6*across) if fi == 0 else palm))
                G[n] = G[BONES[n][0]] @ rot(ax, grip[k]*(.55 if fi == 0 else 1+.06*fi))
    return {n: (G[n] if BONES[n][0] is None else G[BONES[n][0]].T @ G[n]) for n in names}, hp

# ---- clips --------------------------------------------------------------------
smooth = lambda x: x*x*(3-2*x)
STAND = ((-.015, 0, .02, 0, .10), (-.015, 0, -.03, 0, .16))
def keyed(*keys):
    """Eased blend between poses given as (time, dict)."""
    def f(t):
        for (t0, a), (t1, b_) in zip(keys, keys[1:]):
            if t <= t1:
                s = smooth(np.clip((t-t0)/(t1-t0), 0, 1)); return {k: tuple(map(tuple, m)) if (m := np.array(a[k], float)*(1-s)+np.array(b_[k], float)*s).ndim > 1 else tuple(m) for k in a}
        return keys[-1][1]
    return f
def P(hip=(0, -.015, 0), hip_rot=(0, 0, 0), spine=(1, 0, 0), neck=(0, 0, 0), feet=STAND, arms=((3, 8, 12, 15, 3), (3, 8, 12, 15, 3)), grip=(16, 16)): return dict(hip=hip, hip_rot=hip_rot, spine=spine, neck=neck, feet=feet, arms=arms, grip=grip)
def breathe(p, period, amt=1.):
    def f(t):
        s = np.sin(2*np.pi*t/period); q = dict(p); q["hip"] = (p["hip"][0]+.006*np.sin(2*np.pi*t/period), p["hip"][1]-.003*s, p["hip"][2]); q["spine"] = (p["spine"][0]-1.3*s*amt, p["spine"][1], p["spine"][2]); q["neck"] = (p["neck"][0]+1.*s*amt, p["neck"][1]+2.5*np.sin(2*np.pi*t/period), 0)
        q["arms"] = tuple((a[0]+1.2*s, a[1]+.8*s, a[2], a[3], a[4]) for a in p["arms"]); return q
    return f
LOW = ((.03, 0, .22, 0, .35), (.03, .09, -.24, 38, .3)); KNEEL = ((.02, 0, .30, 0, .25), (.03, .10, -.36, 62, .2))
crouch = P(hip=(0, -.36, -.04), hip_rot=(12, 0, 0), spine=(26, 0, 0), neck=(-30, 0, 0), feet=LOW, arms=((22, 14, 52, 25, 5), (12, 14, 52, 25, 5)))
fall = P(hip=(0, 0, 0), hip_rot=(4, 0, 0), spine=(8, 0, 0), neck=(6, 0, 0), feet=((.03, .26, .16, 22, .15), (.03, .12, -.14, 34, .15)), arms=((28, 46, 38, 10, 0), (18, 52, 42, 10, 0)), grip=(20, 20))
kneel = P(hip=(0, -.46, -.02), hip_rot=(14, 0, 0), spine=(38, 0, 0), neck=(6, 0, 0), feet=KNEEL, arms=((48, 6, 22, 22, 8), (56, 4, 16, 22, 8)), grip=(22, 22))
def swim(period, fwd):
    def f(t):
        c = 2*np.pi*t/period; k = np.sin(c*2); pull = .5+.5*np.sin(c)
        if fwd:  # breaststroke with a flutter kick, body flat
            return P(hip=(0, -.12+.02*np.sin(c), 0), hip_rot=(82, 0, 0), spine=(-10, 0, 0), neck=(-50, 0, 0), feet=((-.02, .72+.10*k, -.86, 80, .1), (-.02, .72-.10*k, -.86, 80, .1)), arms=tuple((172-95*pull, 14+48*np.sin(np.pi*pull), 12+70*np.sin(np.pi*pull), 10, 0) for _ in (0, 1)), grip=(4, 4))
        return P(hip=(0, .02*np.sin(c), 0), hip_rot=(12, 0, 0), spine=(4, 0, 0), neck=(-12, 0, 0), feet=((.06, .20+.09*k, .10+.12*np.sin(c), 40, .3), (.06, .20-.09*k, .10-.12*np.sin(c), 40, .3)), arms=((38+10*np.sin(c), 48+12*np.cos(c), 40, 20, 0), (38-10*np.sin(c), 48+12*np.cos(c), 40, 20, 0)), grip=(6, 6))
    return f
WIDE = ((.05, 0, .20, 0, .2), (.06, 0, -.18, 8, .25))
ready = P(hip=(0, -.07, 0), hip_rot=(4, -14, 0), spine=(8, -14, 0), neck=(2, 20, 0), feet=WIDE, arms=((46, 8, 70, 30, 0), (24, 14, 82, 20, 0)), grip=(58, 62))
high = P(hip=(0, -.03, -.05), hip_rot=(-3, -26, 0), spine=(-6, -34, 0), neck=(6, 46, 0), feet=WIDE, arms=((104, 10, 78, 38, 0), (118, 42, 96, 5, -10)), grip=(58, 62))
hit = P(hip=(0, -.12, .07), hip_rot=(12, 16, 0), spine=(24, 24, 0), neck=(-14, -26, 0), feet=WIDE, arms=((56, -6, 30, 30, 0), (64, 2, 20, 30, 12)), grip=(58, 62))
mouth = P(arms=((3, 8, 14, 15, 3), (52, 16, 128, 42, 10)), neck=(8, 0, 0), grip=(16, 46))
down = P(hip=(0, -.80, -.10), hip_rot=(-82, 0, 0), spine=(0, 0, 0), neck=(-6, 18, 0), feet=((.05, .02, .75, -70, .3), (.10, .02, .70, -70, .6)), arms=((6, 30, 16, 10, 0), (-4, 44, 24, 10, 0)), grip=(18, 18))
buckle = P(hip=(0, -.42, -.05), hip_rot=(6, 0, 0), spine=(30, 0, 0), neck=(28, 0, 0), feet=LOW, arms=((20, 12, 30, 20, 0), (14, 14, 34, 20, 0)))
stand = P()
glide = P(hip=(0, -.12, 0), hip_rot=(82, 0, 0), spine=(-8, 0, 0), neck=(-46, 0, 0), feet=((-.02, .76, -.86, 80, .1), (-.02, .68, -.86, 80, .1)), arms=((128, 26, 34, 10, 0), (128, 26, 34, 10, 0)), grip=(8, 8))
gets = {**glide, "spine": (6, 8, 0), "neck": (-36, 0, 0), "feet": ((-.02, .68, -.86, 80, .1), (-.02, .78, -.86, 80, .1)), "arms": ((62, 52, 38, 10, 0), (122, 2, 4, 14, 0))}
floats = swim(1.8, False)(0.)
picks = {**floats, "hip_rot": (24, 10, 0), "spine": (16, 8, 0), "neck": (-20, 0, 0), "arms": ((20, 58, 40, 20, 0), (66, 4, 6, 20, 0))}
CLIPS = {"crouch_idle-loop": (4., breathe(crouch, 4., .6)),
 "jump": (.30, keyed((0, P(hip=(0, -.20, 0), hip_rot=(10, 0, 0), spine=(18, 0, 0), arms=((-24, 14, 24, 10, 0),)*2)), (.12, P(hip=(0, 0, 0), feet=((-.01, .06, 0, 35, .1), (-.01, .05, -.03, 40, .1)), arms=((70, 22, 40, 10, 0),)*2)), (.30, fall))), "fall-loop": (1.2, breathe(fall, 1.2, 1.5)),
 "land": (.42, keyed((0, fall), (.10, P(hip=(0, -.26, -.03), hip_rot=(10, 0, 0), spine=(22, 0, 0), neck=(-10, 0, 0), feet=((.03, 0, .06, 0, .3), (.03, 0, -.08, 0, .3)), arms=((26, 26, 30, 10, 0),)*2)), (.42, stand))),
 "reach_under": (1.05, keyed((0, glide), (.36, gets), (.50, {**gets, "grip": (8, 54)}), (.78, {**glide, "arms": ((110, 34, 40, 10, 0), (42, 8, 112, 20, 10)), "grip": (8, 54)}), (1.05, glide))),
 "reach_in_water": (1.0, keyed((0, floats), (.36, picks), (.50, {**picks, "grip": (6, 54)}), (.74, {**floats, "arms": ((30, 54, 40, 20, 0), (34, 6, 104, 24, 10)), "grip": (6, 54)}), (1.0, floats))),
 "swim_idle-loop": (1.8, swim(1.8, False)), "swim-loop": (1.5, swim(1.5, True)),
 "gather": (1.15, keyed((0, stand), (.40, kneel), (.62, {**kneel, "arms": ((56, 2, 30, 26, 8), (48, 2, 40, 26, 8)), "grip": (52, 52)}), (.78, {**kneel, "grip": (52, 52)}), (1.15, stand))), "chop": (.95, keyed((0, ready), (.36, high), (.52, hit), (.64, hit), (.95, ready))),
 "drink": (1.9, keyed((0, stand), (.50, kneel), (.80, {**kneel, "arms": ((62, 2, 12, 26, 20), (62, 2, 12, 26, 20)), "grip": (30, 30)}), (1.15, {**kneel, "spine": (26, 0, 0), "arms": ((58, 4, 112, 40, 20), (58, 4, 112, 40, 20)), "grip": (30, 30)}), (1.45, {**kneel, "spine": (26, 0, 0), "arms": ((58, 4, 116, 40, 20), (58, 4, 116, 40, 20)), "grip": (30, 30)}), (1.9, stand))),
 "eat": (1.3, keyed((0, stand), (.38, mouth), (.60, {**mouth, "neck": (3, 0, 0)}), (.80, mouth), (.95, {**mouth, "neck": (3, 0, 0)}), (1.3, stand))), "die": (1.5, keyed((0, stand), (.45, buckle), (1.15, down), (1.5, down)))}

# ---- recorded clips: file, skeleton, first and last frame, seconds, options --------
CAP = R+"/.cache/mocap/"; HEEL = put(shoes[0])[:, 2].min()
RECORDED = {
 "idle-loop": ("Neutral_ID.bvh", motion.STYLE, 715, 1315, 10., dict(home=True)),
 "walk-loop": ("08_03.bvh", motion.CMU, 144, 266, 1.0167, {}),
 "run-loop": ("09_09.bvh", motion.CMU, 34, 124, .75, {}),
 "sprint-loop": ("127_06.bvh", motion.CMU, 63, 140, .4833, dict(stretch=1.04)),
 "crouch_walk-loop": ("Crouched_FW.bvh", motion.STYLE, 1252, 1324, 1.05, dict(stretch=1.3, sink=.15, lean=4))}
MOVES = {}
for name, (file, skeleton, a, z, length, options) in RECORDED.items():
    poses, hips, speed, steps = motion.retarget(motion.Recording(CAP+file, skeleton), a, z, length, head, BONES, HEEL, **options)
    MOVES[name] = (length, poses, hips); print(f"{name}: {speed:.2f} m/s, feet down at", {k: round(v, 2) for k, v in steps.items()})

# ---- actions, recorded too, with the hands brought to what they work on --------------------
# How a handle lies in the hand, as at the end of this file.
def holds(S):
    h = head[S+"Hand"]; fingers = unit(head[S+"Middle1"]-h); thumbwards = unit(head[S+"Index1"]-head[S+"Little1"]); palm = unit(np.cross(fingers, thumbwards)); palm = palm if palm[2]-palm[1] > 0 else -palm
    handle = unit(thumbwards-fingers*(thumbwards@fingers)); return (head[S+"Middle1"]-h)*.88+palm*.032, handle, fingers, palm
HOLD = {S: holds(S) for S in ("Left", "Right")}
rows_unit = lambda v: v/np.linalg.norm(v, axis=-1, keepdims=True)
def frames(y, z): y = rows_unit(y); z = rows_unit(z-y*(y*z).sum(-1, keepdims=True)); return np.stack([np.cross(y, z), y, z], -1)
def hold(G, places, S, palm, handle, blade, elbow, weight=1.):
    """Brings the palm to a point, with a handle in it that stands along `handle` and strikes towards `blade`."""
    n = len(palm); w = np.broadcast_to(np.asarray(weight, float), (n,)); at, own, edge, _ = HOLD[S]; hand = frames(handle, blade) @ frames(own[None], edge[None])[0].T
    motion.reach(G, places(), head, S, palm-(hand @ at), np.broadcast_to(elbow, (n, 3)), w); G[S+"Hand"] = motion.part_way(G[S+"Hand"], hand, w)
def palm_at(G, places, S): return places()[S+"Hand"]+G[S+"Hand"] @ HOLD[S][0]
calm = lambda v, w=1.5: np.stack([motion.smoothed_open(c, w) for c in v.T], 1)

GAP = .24                          # between the two hands on a handle
def two_hands(strike, lean):
    """Both hands on one handle. It points where the lower arm throws it, and the edge leads the way."""
    def arms(G, places, t, close):
        r = palm_at(G, places, "Right"); l = palm_at(G, places, "Left"); top = calm(r*.62+l*.38, 1.); chest = places()["UpperChest"]
        turn = motion.follow(strike, t); s = np.radians(turn[:, 0]); side = np.radians(turn[:, 1])       # 0 handle straight ahead, 90 up, 150 behind the shoulder
        way = np.stack([-np.cos(s)*np.sin(side)*0-np.sin(side)*1., np.sin(s)*np.cos(side), np.cos(s)*np.cos(side)], 1); edge = np.stack([np.full(len(t), lean), -np.cos(s), np.sin(s)], 1)
        # Neither arm is asked for more than its length: the handle comes closer instead.
        Q = places(); long = {S: (np.linalg.norm(head[S+"LowerArm"]-head[S+"UpperArm"])+np.linalg.norm(head[S+"Hand"]-head[S+"LowerArm"]))*.985 for S in HOLD}
        for _ in range(12):
            for S, along in (("Right", .35), ("Left", .35-1)):
                at, own, blade, _p = HOLD[S]; wrist = top+rows_unit(way)*GAP*along-frames(way, edge) @ frames(own[None], blade[None])[0].T @ at; d = wrist-Q[S+"UpperArm"]; l = np.linalg.norm(d, axis=1); top = top-d/l[:, None]*np.maximum(l-long[S], 0)[:, None]
        top = calm(top, .7)
        hold(G, places, "Right", top+rows_unit(way)*GAP*.35, way, edge, (-.8, -.7, -.3)); hold(G, places, "Left", palm_at(G, places, "Right")-rows_unit(way)*GAP, way, edge, (.8, -.8, -.2)); close["Left"][:] = 62; close["Right"][:] = 62
    return arms

def mix(keys, t): return motion.follow(keys, t)
SPADE = 1.17                       # from the upper hand to the tip of the blade
def digging(slant, grip=.46):
    """A spade: the right hand at its end, the left one further down. The blade goes into the ground and comes up full."""
    def arms(G, places, t, close):
        mid = calm((palm_at(G, places, "Right")+palm_at(G, places, "Left"))/2, 1.); turn = motion.follow(slant, t); s = np.radians(turn[:, 0]); side = np.radians(turn[:, 1])
        way = np.stack([np.sin(side)*np.cos(s), np.sin(s), np.cos(s)*np.cos(side)], 1); edge = np.stack([np.zeros(len(t)), np.cos(s), -np.sin(s)], 1); top = mid-way*grip/2
        # So far along itself that the blade is this deep in the ground.
        deep = turn[:, 2]; slide = (turn[:, 3]-(top+way*SPADE)[:, 1])/np.minimum(way[:, 1], -.2); top = top+way*(slide*deep)[:, None]
        Q = places(); long = {S: (np.linalg.norm(head[S+"LowerArm"]-head[S+"UpperArm"])+np.linalg.norm(head[S+"Hand"]-head[S+"LowerArm"]))*.985 for S in HOLD}
        for _ in range(12):
            for S, along in (("Right", 0.), ("Left", grip)):
                at, own, blade, _p = HOLD[S]; wrist = top+way*along-frames(way, edge) @ frames(own[None], blade[None])[0].T @ at; d = wrist-Q[S+"UpperArm"]; l = np.linalg.norm(d, axis=1); top = top-d/l[:, None]*np.maximum(l-long[S], 0)[:, None]
        top = calm(top, .7); print("spade tip", (top+way*SPADE).round(2).tolist()[::6])
        hold(G, places, "Right", top, way, edge, (-.9, .1, -.6)); hold(G, places, "Left", palm_at(G, places, "Right")+way*grip, way, edge, (.8, -.7, -.3)); close["Left"][:] = 60; close["Right"][:] = 62
    return arms
def cupped(G, places, t, close):
    """Both hands into the water, then up to the mouth."""
    Q = places(); mouth = Q["Head"]+(G["Head"] @ np.array([0, -.015, .165])[None, :, None])[..., 0]; mid = Q["UpperChest"][:, [0]]*0
    go = mix(((0, 0), (.30, 0), (.52, 1), (1.62, 1), (1.85, 0), (2.1, 0)), t)[:, 0]; up = mix(((0, 0), (.72, 0), (1.05, 1), (1.42, 1), (1.62, .15), (2.1, 0)), t)[:, 0][:, None]; dip = mix(((0, .06), (.52, .05), (.66, .0), (2.1, .05)), t)[:, 0]
    for S, sg in (("Left", 1), ("Right", -1)):
        water = np.stack([Q["Head"][:, 0]*.5+sg*.045, .035+dip, Q["Head"][:, 2]+.13], 1); spot = water*(1-up)+(mouth+[sg*.035, -.02, 0])*up; thumb = np.stack([np.full(len(t), sg*1.), np.full(len(t), .25), np.zeros(len(t))], 1); fingers = np.array([-sg*.25, -.25, 1.])*(1-up)+np.array([-sg*.75, .45, .25])*up
        hold(G, places, S, spot, thumb, fingers, (sg*.75, -.8, -.1), go); close[S][:] = 26-8*go
def bite(G, places, t, close):
    """The recorded hands stop short of our mouth."""
    Q = places(); mouth = Q["Head"]+(G["Head"] @ np.array([0, .0, .175])[None, :, None])[..., 0]; w = mix(((0, 0), (.25, 0), (.46, 1), (.58, .75), (.72, 1), (.84, .75), (.95, 1), (1.18, 0), (1.4, 0)), t)[:, 0]
    for S, sg in (("Left", 1), ("Right", -1)):
        old = G[S+"Hand"].copy(); gap = mouth+[sg*.045, -.035, .01]-palm_at(G, places, S); motion.reach(G, places(), head, S, places()[S+"Hand"]+gap*w[:, None], np.broadcast_to((sg*.8, -.9, .1), (len(t), 3)), w); G[S+"Hand"] = old; close[S][:] = 48
def hammer(G, places, t, close):
    """A mallet in the right hand drives something in, the left hand steadies it."""
    c = places()["UpperChest"]; lift = mix(((0, .35), (.26, 1), (.36, 1), (.47, 0), (.56, .06), (.85, .35)), t); at = lambda a, z_: np.array(a)*lift+np.array(z_)*(1-lift)
    hold(G, places, "Right", c+at((-.27, .13, .12), (-.10, -.05, .47)), at((-.05, .55, -.80), (.10, .92, .30)), at((.05, .80, .60), (.0, -.32, .95)), (-.9, -.55, -.35))
    hold(G, places, "Left", c+np.array([.13, -.13, .43]), np.tile((-1., .1, 0), (len(t), 1)), np.tile((-.1, 1., .25), (len(t), 1)), (.7, -.9, 0)); close["Right"][:] = 62; close["Left"][:] = 14
ACTS = {
 "drink": ("111_18.bvh", ((0, 118), (.50, 213), (.70, 236), (1.5, 250), (2.1, 385)), dict(facing=230, depth=.80, look=-34, arms=cupped)),
 "pick": ("80_08.bvh", ((0, 196), (.42, 300), (.62, 338), (.74, 330), (1.15, 198)), dict(facing=230, grip=34)),
 "hammer": ("62_07.bvh", ((0, 300), (.85, 402)), dict(facing=300, look=-14, arms=hammer)),
 "leap": ("127_25.bvh", ((0, 46), (.50, 104)), dict(feet="air", facing=60, grip=40)),
 "chop": ("79_01.bvh", ((0, 236), (.34, 300), (.44, 326), (.52, 349), (.62, 362), (1.0, 436)), dict(facing=240, look=-8, arms=two_hands(((0, 56, 0), (.30, 105, 25), (.44, 128, 20), (.53, 36, 0), (.62, 32, 0), (1.0, 56, 0)), .35))),
 "mine": ("80_71.bvh", ((0, 768), (.36, 815), (.48, 836), (.58, 850), (.68, 857), (1.0, 868)), dict(facing=700, look=-22, arms=two_hands(((0, 40, 0), (.34, 112, 0), (.46, 122, 0), (.58, -18, 0), (.68, -22, 0), (1.0, 40, 0)), 0.))),
 "dig": ("79_04.bvh", ((0, 542), (.26, 573), (.42, 594), (.62, 615), (.86, 640), (1.05, 655), (1.4, 690)), dict(facing=600, look=-26, arms=digging(((0, -44, 0, 0, 0), (.26, -62, 0, .6, .08), (.42, -66, 0, 1, -.10), (.62, -50, 0, 1, -.10), (.86, -24, 6, 0, 0), (1.05, -6, 34, 0, 0), (1.4, -44, 0, 0, 0))))),
 "gather": ("111_18.bvh", ((0, 118), (.42, 205), (.62, 236), (.82, 268), (1.3, 385)), dict(facing=230, depth=.84)),
 "eat": ("79_15.bvh", ((0, 70), (.42, 160), (.75, 182), (1.0, 214), (1.4, 262)), dict(facing=120, arms=bite)),
 "jump": ("16_01.bvh", ((0, 122), (.34, 163)), dict(feet="air", facing=110)),
 "land": ("16_01.bvh", ((0, 184), (.14, 197), (.50, 250)), dict(feet="air", facing=200)),
 "swim-loop": ("126_03.bvh", ((0, 1000), (1.75, 1215)), dict(feet="free", facing=1100, prone=True, close=True, height=.80, legs_up=30, grip=6)),
 # A quick step out of the way, and standing ready behind a shield. The hop backwards is one ahead, run in reverse.
 "dodge_right": ("83_13.bvh", ((0, 132), (.09, 172), (.20, 212), (.33, 256), (.56, 330)), dict(feet="air", facing=60, grip=40)),
 "dodge_left": ("83_16.bvh", ((0, 112), (.09, 150), (.20, 196), (.33, 250), (.56, 330)), dict(feet="air", facing=60, grip=40)),
 "dodge_ahead": ("83_49.bvh", ((0, 222), (.07, 247), (.20, 285), (.33, 318), (.56, 385)), dict(feet="air", facing=60, grip=40)),
 "dodge_back": ("83_49.bvh", ((0, 350), (.09, 318), (.22, 285), (.33, 250), (.56, 185)), dict(feet="air", facing=60, grip=40)),
 "guard-loop": ("76_04.bvh", ((0, 226), (1.3, 240), (2.6, 226)), dict(facing=300, look=-4, close=True, grip=55)),
 "lie_down": ("113_08.bvh", ((0, 118), (2.4, 560)), dict(feet="free", facing=130, floor_hands=True)),
 "get_up": ("113_08.bvh", ((0, 1180), (2.3, 1690)), dict(feet="free", facing=1690, floor_hands=True)),
}
for name, (file, keys, options) in ACTS.items():
    poses, hips, _, k = motion.act(motion.Recording(CAP+file, motion.CMU), keys, head, BONES, HEEL, **options); MOVES[name] = (keys[-1][0], poses, hips)
    if name in ("lie_down", "get_up"):   # where hips and head lie, for beds
        q = poses[-1 if name == "lie_down" else 0]; turn, at = np.eye(3), hips[-1 if name == "lie_down" else 0]
        for b_ in ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"): at = at if b_ == "Hips" else at+turn @ (head[b_]-head[BONES[b_][0]]); turn = turn @ q[b_]; print(name, b_, at.round(3).tolist()) if b_ in ("Hips", "Head") else None
    print(f"{name}: {keys[-1][0]} s, hips at {hips[:, 1].min():.2f} to {hips[:, 1].max():.2f} m")

# ---- write --------------------------------------------------------------------
first_node = len(b.j["nodes"])
for n in names:
    par = BONES[n][0]; b.node(n, root=False, translation=(head[n]-(head[par] if par else 0)).tolist())
for n in names:
    ch = [first_node+idx[c] for c in names if BONES[c][0] == n]
    if ch: b.j["nodes"][first_node+idx[n]]["children"] = ch
ibm = np.tile(np.eye(4), (len(names), 1, 1))
for n in names: ibm[idx[n]][3, :3] = -head[n]          # column-major, as glTF stores it
b.j["skins"] = [{"joints": [first_node+i for i in range(len(names))], "inverseBindMatrices": b.acc(ibm.reshape(-1, 16).astype(np.float32), "MAT4"), "skeleton": first_node}]
b.mesh("Survivor", prims, skin=0); b.mesh("ReedCape", reed_cape(), skin=0); b.mesh("PackStraps", pack_straps(.010), skin=0); b.mesh("PackStrapsOver", pack_straps(.032), skin=0); b.mesh("LeatherJacket", jacket(), skin=0); b.mesh("BoneVest", bone_vest(), skin=0); b.mesh("LeatherBoots", boots(), skin=0); b.mesh("LeatherGloves", gloves(), skin=0); print("bones", {k: head[k].round(3).tolist() for k in ("Hips", "UpperChest", "Neck", "Head", "LeftUpperArm")}); b.j["scenes"][0]["nodes"].append(first_node); b.j["animations"] = []
for name, (length, fn) in CLIPS.items():
    if name in MOVES: continue
    solved = [pose(**fn(float(t))) for t in np.linspace(0, length, max(int(round(length*30)), 8)+1)]; MOVES[name] = (length, [q for q, _ in solved], [hp for _, hp in solved])
for name, (length, poses, hips) in MOVES.items():
    ts = np.linspace(0, length, len(poses)); rows = [[matrix_quat(q[n]) for n in names] for q in poses]
    rows = np.array(rows)
    for i in range(1, len(rows)): rows[i] *= np.where((rows[i]*rows[i-1]).sum(1) < 0, -1, 1)[:, None]
    ta = b.acc(ts.astype(np.float32), "SCALAR", bounds=True); an = {"name": name, "samplers": [], "channels": []}
    def chan(node, path, data, kind): an["samplers"].append({"input": ta, "output": b.acc(data.astype(np.float32), kind), "interpolation": "LINEAR"}); an["channels"].append({"sampler": len(an["samplers"])-1, "target": {"node": node, "path": path}})
    chan(first_node, "translation", np.array(hips), "VEC3")
    for n in names: chan(first_node+idx[n], "rotation", rows[:, idx[n]], "VEC4")
    b.j["animations"].append(an)
b.save(R+"/assets/characters/survivor.glb")
# The grip for tools, in the hand bone's own axes: used by scripts/player/player_animator.gd.
h = head["RightHand"]; fingers = unit(head["RightMiddle1"]-h); thumbwards = unit(head["RightIndex1"]-head["RightLittle1"]); palm = unit(np.cross(fingers, thumbwards)); palm = palm if palm[2]-palm[1] > 0 else -palm
handle = unit(thumbwards-fingers*(thumbwards@fingers)); print("grip at", np.round((head["RightMiddle1"]-h)*.88+palm*.032, 3).tolist(), "handle", np.round(handle, 3).tolist(), "blade", np.round(fingers, 3).tolist())
