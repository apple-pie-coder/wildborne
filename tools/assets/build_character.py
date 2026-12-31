#!/usr/bin/env python3
"""Builds the people of the game from MakeHuman's CC0 base mesh, clothes and rig.

    tools/wb py tools/assets/build_character.py man
    tools/wb py tools/assets/build_character.py woman

writes assets/characters/BODY.glb (body, head and all movements), one file per garment and per
head of hair in assets/characters/BODY/, the pictures of the skins, and data/looks/BODY.tres
with the measures that the game needs.

The 163-bone MakeHuman rig is reduced to a game skeleton using Godot's humanoid
bone names. Movements are recordings of real people, put onto the skeleton by motion.py.
Faces, age and expressions are shapes that the head can take, mixed in the game.
"""
import hashlib, json, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from glb import Builder, matrix_quat, normals
import motion
R = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..")); MH = R+"/.cache/people/dl/mh/makehuman/data/"; AS = R+"/.cache/people/mhassets/"
BODY = sys.argv[1] if len(sys.argv) > 1 else "man"; SEX = {"man": "male", "woman": "female"}[BODY]; OUT = R+"/assets/characters/"
ONLY = set(sys.argv[2:])            # parts to build again: body, hair, clothes, skins, strands; or single styles, as hair:short02
STYLES = {p.split(":")[1] for p in ONLY if ":" in p}; ONLY = {p.split(":")[0] for p in ONLY}

# ---- mesh -------------------------------------------------------------------
unit = lambda v: v/np.linalg.norm(v)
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
def moved(*mix):
    """How far every point of the base mesh goes for a mix of the shapes in the pack."""
    d = np.zeros_like(base)
    for name, w in mix:
        for l in open(MH+"targets/"+name.replace("SEX", SEX)+".target"):
            if l[0] in "#\n": continue
            p = l.split(); d[int(p[0])] += w*np.array([float(x) for x in p[1:4]])
    return d
MAC = "macrodetails/"; STRONG = {"man": .4, "woman": .3}[BODY]
base += moved((MAC+"caucasian-SEX-young", .5), (MAC+"asian-SEX-young", .25), (MAC+"african-SEX-young", .25), (MAC+"universal-SEX-young-averagemuscle-averageweight", 1-STRONG), (MAC+"universal-SEX-young-maxmuscle-averageweight", STRONG), (MAC+"proportions/SEX-young-averagemuscle-averageweight-idealproportions", .5))
def pairs(name, w): return [(name.replace("?", s), w) for s in "lr"]
# The mean of all people looks tired and has no edges. Open eyes, a jaw, cheekbones.
base += moved(*pairs("eyes/?-eye-height1-incr", .25), *pairs("eyes/?-eye-height2-incr", .32), *pairs("eyes/?-eye-height3-incr", .28), *pairs("eyes/?-eye-bag-decr", .4), ("mouth/mouth-angles-up", .22), ("mouth/mouth-cupidsbow-incr", .35),
    *({"man": [("head/head-fat-decr", .35), ("chin/chin-jaw-drop-incr", .30), ("chin/chin-width-incr", .20), ("chin/chin-prominent-incr", .25), *pairs("cheek/?-cheek-bones-incr", .45), *pairs("cheek/?-cheek-volume-decr", .30), ("nose/nose-point-width-decr", .25), ("nose/nose-hump-incr", .15)],
       "woman": [("head/head-fat-decr", .25), ("head/head-oval", .30), ("head/head-invertedtriangular", .30), ("head/head-scale-horiz-decr", .22), ("chin/chin-width-decr", .80), ("chin/chin-jaw-drop-decr", .60), ("chin/chin-bones-decr", .50), ("chin/chin-prominent-decr", .25), ("chin/chin-height-decr", .25), ("nose/nose-volume-decr", .30), ("nose/nose-scale-vert-decr", .15), *pairs("eyes/?-eye-scale-incr", .45), *pairs("cheek/?-cheek-bones-incr", .40), ("nose/nose-scale-horiz-decr", .30), ("nose/nose-point-width-decr", .35), ("mouth/mouth-lowerlip-volume-incr", .40), ("mouth/mouth-upperlip-volume-incr", .40), ("mouth/mouth-scale-horiz-decr", .15)]}[BODY]))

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

# ---- shapes of the head: faces, age, expressions -----------------------------
# Nothing moves below the cut between the head and the rest of the skin.
OF_HEAD = W[:, idx["Head"]]; FREE = np.clip((OF_HEAD-.32)/.6, 0, 1); FREE = FREE*FREE*(3-2*FREE); RING = (OF_HEAD > .3) & (OF_HEAD < .7)
def of_head(d): return (d-d[RING].mean(0))*FREE[:, None]
def people(c, a, f): return [(MAC+f"{n}-SEX-young", w) for n, w in (("caucasian", c-.5), ("asian", a-.25), ("african", f-.25)) if w]
# Beside the face that is there without any shape.
FACES = {
 "face_1": people(1., 0, 0)+[("head/head-rectangular", .35), ("nose/nose-hump-incr", .45), ("chin/chin-prominent-incr", .4), *pairs("cheek/?-cheek-bones-incr", .4)],
 "face_2": people(0, 1., 0)+[("head/head-round", .35), ("nose/nose-width2-incr", .2), *pairs("cheek/?-cheek-volume-incr", .25)],
 "face_3": people(0, 0, 1.)+[("head/head-oval", .3), *pairs("cheek/?-cheek-bones-incr", .3)],
 "face_4": people(.8, .2, 0)+[("head/head-square", .55), ("head/head-fat-incr", .3), ("chin/chin-width-incr", .45), ("nose/nose-volume-incr", .4), ("nose/nose-point-width-incr", .4), ("mouth/mouth-scale-horiz-incr", .35)],
 "face_5": people(.4, .1, .5)+[("head/head-diamond", .45), ("head/head-scale-vert-incr", .25), ("nose/nose-scale-vert-incr", .35), ("nose/nose-greek-incr", .4), ("mouth/mouth-upperlip-height-incr", .3), *pairs("eyes/?-eye-corner2-up", .4), ("chin/chin-triangle", .35)]}
EYE = "expression/units/caucasian/"
SHAPES = {k: of_head(moved(*v)) for k, v in FACES.items()}
SHAPES["old"] = of_head(moved((MAC+"caucasian-SEX-old", 1), (MAC+"caucasian-SEX-young", -1)))*.85
MOODS = {"blink": [(EYE+"eye-left-closure", 1.), (EYE+"eye-right-closure", 1.)],
 "gasp": [(EYE+"mouth-open", .5), (EYE+"eyebrows-left-inner-up", .5), (EYE+"eyebrows-right-inner-up", .5)],
 "strain": [(EYE+"mouth-retraction", .55), (EYE+"mouth-part-later", .22), (EYE+"eyebrows-left-down", .8), (EYE+"eyebrows-right-down", .8), (EYE+"eye-left-slit", .55), (EYE+"eye-right-slit", .55), (EYE+"nose-compression", .5)]}
LASTING = list(SHAPES); SHAPES.update({k: moved(*v)*FREE[:, None] for k, v in MOODS.items()})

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
        elif p[0][0].isalpha() and p[0] != "material": mode = None
    v, vt, f = load_obj(obj); ref, wt, off = np.array(ref), np.array(wt), np.array(off)
    assert len(ref) == len(v), (name, len(ref), len(v))
    pos = (base[ref]*wt[..., None]).sum(1)+off*np.array(scale); w = (W[ref]*np.clip(wt, 0, 1)[..., None]).sum(1)
    return pos, vt, f, w, dele

def shaped(kind, name, shapes):
    """A fitted part, and how its points go along with every shape of the head."""
    global base
    part = fit(kind, name); plain = base; d = []
    for s in shapes: base = plain+SHAPES[s]; d.append((fit(kind, name)[0]-part[0])*S)
    base = plain; return part, d

def split(pos, vt, f, w, whole=None, shapes=()):
    """One vertex per position/uv pair, with smooth normals taken before the split, from the
    whole surface where only a piece of it is wanted. Shapes come out as pairs for Builder.prim."""
    whole = f if whole is None else whole; n = normals(pos, whole[:, :, 0]); u, inv = np.unique(f.reshape(-1, 2), axis=0, return_inverse=True)
    uv = vt[u[:, 1]].copy(); uv[:, 1] = 1-uv[:, 1]
    ww = w[u[:, 0]]; o = np.argsort(-ww, 1)[:, :4]; top = np.take_along_axis(ww, o, 1); top /= np.maximum(top.sum(1, keepdims=True), 1e-9)
    out = pos[u[:, 0]], n[u[:, 0]], uv, inv.reshape(-1, 3), o, top
    return out if not len(shapes) else (*out, [(d[u[:, 0]], (normals(pos+d, whole[:, :, 0])-n)[u[:, 0]]) for d in shapes])

def finer(pos, vt, f, w, shapes):
    """Every triangle in four."""
    def halves(k, *rows):
        e = np.sort(np.concatenate([f[:, [0, 1], k], f[:, [1, 2], k], f[:, [2, 0], k]]), 1); u, inv = np.unique(e, axis=0, return_inverse=True); return [np.concatenate([r, (r[u[:, 0]]+r[u[:, 1]])/2]) for r in rows], inv.reshape(3, -1).T+len(rows[0])
    (pos, w, *shapes), m = halves(0, pos, w, *shapes); (vt,), n = halves(1, vt); a, b_, c = (np.stack([f[:, i, 0], f[:, i, 1]], 1) for i in range(3)); ab, bc, ca = (np.stack([m[:, i], n[:, i]], 1) for i in range(3))
    return pos, vt, np.concatenate([np.stack(t_, 1) for t_ in ((a, ab, ca), (ab, b_, bc), (ca, bc, c), (ab, bc, ca))]), w, shapes

# The shirt and trousers fit both bodies.
OUTFIT, SHOES = "male_casualsuit05", "shoes01"; S = {"man": .1, "woman": .105}[BODY]
suit, shoes = fit("clothes", OUTFIT), fit("clothes", SHOES); hidden = suit[4] | shoes[4]
body_f = base_f[~np.isin(base_f[:, :, 0], list(hidden)).all(1)]
origin = np.array([0, min(shoes[0][:, 1]), 0]); put = lambda p: (p-origin)*S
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
im = lambda p, s=1024, m="RGB": Image.open(p).convert(m).resize((s, s), Image.LANCZOS)
def first(d, *keys): return next(d+"/"+f for f in sorted(os.listdir(d)) if all(k in f for k in keys) and f.endswith(".png"))

# ---- one file for each thing that can be put on --------------------------------
class Parts(Builder):
    """A file whose meshes hang on the skeleton. Materials are made the first time they are used."""
    def __init__(self): super().__init__(); self.made = {}; self.meshes = []; self.moves = {}
    def look(self, name, make):
        if name not in self.made: self.made[name] = make()
        return self.made[name]
    def add(self, name, prims, shapes=()): self.meshes.append((name, prims, list(shapes)))
    def prim(self, pos, nrm, uv, tris, mat, joints=None, weights=None, color=None, shapes=()): return mat, [pos, nrm, uv, joints, weights, color], tris, list(shapes)
    def joined(self, prims):
        """Everything of one material as one piece, because each piece is drawn by itself."""
        for mat in dict.fromkeys(p[0] for p in prims):
            same = [p for p in prims if p[0] == mat]; k = np.cumsum([0]+[len(p[1][0]) for p in same]); pos, nrm, uv, joints, weights, color = [None if same[0][1][i] is None else np.concatenate([p[1][i] for p in same]) for i in range(6)]
            shapes = [tuple(np.concatenate([p[3][i][j] for p in same]) for j in (0, 1)) for i in range(len(same[0][3]))]; yield super().prim(pos, nrm, uv, np.concatenate([np.asarray(p[2])+o for p, o in zip(same, k)]), mat, joints, weights, color=color, shapes=shapes)
    def write(self, path):
        first_node = len(self.j["nodes"])
        for n in names:
            par = BONES[n][0]; self.node(n, root=False, translation=(head[n]-(head[par] if par else 0)).tolist())
        for n in names:
            ch = [first_node+idx[c] for c in names if BONES[c][0] == n]
            if ch: self.j["nodes"][first_node+idx[n]]["children"] = ch
        ibm = np.tile(np.eye(4), (len(names), 1, 1))
        for n in names: ibm[idx[n]][3, :3] = -head[n]          # column-major, as glTF stores it
        self.j["skins"] = [{"joints": [first_node+i for i in range(len(names))], "inverseBindMatrices": self.acc(ibm.reshape(-1, 16).astype(np.float32), "MAT4"), "skeleton": first_node}]
        for name, prims, shapes in self.meshes: self.mesh(name, list(self.joined(prims)), shapes, skin=0)
        self.j["scenes"][0]["nodes"].append(first_node)
        if self.moves: self.j["animations"] = []
        for name, (length, poses, hips) in self.moves.items():
            ts = np.linspace(0, length, len(poses)); rows = np.array([[matrix_quat(q[n]) for n in names] for q in poses])
            for i in range(1, len(rows)): rows[i] *= np.where((rows[i]*rows[i-1]).sum(1) < 0, -1, 1)[:, None]
            ta = self.acc(ts.astype(np.float32), "SCALAR", bounds=True); an = {"name": name, "samplers": [], "channels": []}
            def chan(node, path_, data, kind): an["samplers"].append({"input": ta, "output": self.acc(data.astype(np.float32), kind), "interpolation": "LINEAR"}); an["channels"].append({"sampler": len(an["samplers"])-1, "target": {"node": node, "path": path_}})
            chan(first_node, "translation", np.array(hips), "VEC3")
            for n in names: chan(first_node+idx[n], "rotation", rows[:, idx[n]], "VEC4")
            self.j["animations"].append(an)
        self.save(path)

def wanted(part): return not ONLY or part in ONLY
# ---- hair, in its own files -----------------------------------------------------
import grow
HAIR = ("cropped", "curls", "short01", "short02", "short03", "short04", "bob01", "bob02", "ponytail01", "braid01", "long01")
class Wearer:
    """The head as grow.py wants it, and what every hair does when the face, a hat or a basket moves it."""
    def __init__(self):
        self.p = put(base); f = base_f[:, :, 0]; self.n = normals(self.p, f); inside = base_vt[base_f[:, :, 1]].mean(1); mouth = (inside[:, 0] > .74) & (1-inside[:, 1] > .85); f = f[(f < 13380).all(1) & ~mouth]; f = f[(self.p[f][:, :, 1] > head["Neck"][1]-.09).all(1)]; self.skin = f[(OF_HEAD[f] > .32).all(1)]
        used = np.unique(f); coat, over = put(suit[0]), normals(put(suit[0]), suit[2][:, :, 0]); high = coat[:, 1] > head["Chest"][1]-.05
        self.body = grow.Body(np.concatenate([self.p[used], self.p[f].mean(1)]), np.concatenate([self.n[used], self.n[f].mean(1)]), coat[high], over[high]); self.scalp = np.unique(self.skin)
    def wearing(self, mesh, title, moods=False):
        """A piece for Builder.prim, with the shapes of the head, one for hats and one for baskets."""
        p, neck = mesh.pos, head["Neck"][1]; on_head = grow.step(p[:, 1], neck-.01, neck+.05); high = grow.step(p[:, 1], neck-.09, neck-.01)*(1-on_head); g = np.zeros((len(p), len(names))); g[:, idx["Head"]] = on_head; g[:, idx["Neck"]] = high; g[:, idx["UpperChest"]] = 1-on_head-high
        o = np.argsort(-g, 1)[:, :4]; none = np.zeros_like(p); shapes = [(SHAPES[s][mesh.corner]*S, none) for s in (SHAPES if moods else LASTING)]
        if not moods:
            s_ = self.p[self.scalp]; near = np.concatenate([np.argmin(((s_-q[:, None])**2).sum(2), 1) for q in np.array_split(p, 12)]); way = p-s_[near]; far = np.linalg.norm(way, axis=1); flat = np.clip((p[:, 1]-head["Head"][1]-.045)/.03, 0, 1); shapes.append((-way*(np.maximum(far-.005, 0)/np.maximum(far, 1e-6)*flat)[:, None], none))
            short = np.minimum(p[:, 1]-(neck-.02), 0); shapes.append((np.stack([np.zeros(len(p)), -short*.86, short*.12], 1), none))
        print(title, len(mesh.tris), "triangles")
        fine = lambda v, step: np.round(v/step)*step          # what nobody sees only makes the files larger
        p = fine(p, 2.**-15); shapes = [(fine(d, 2.**-15), m) for d, m in shapes]; return b.prim(p, fine(mesh.nrm, 2.**-7), mesh.uv, mesh.tris, b.material(title if moods else "hair", rough=.7, double=True), o, np.take_along_axis(g, o, 1), color=mesh.colour, shapes=shapes)
WHO = Wearer()
def shaded(*what):
    """The light at points, worked out once for the same shapes, because that takes most of a minute."""
    key = hashlib.sha1(b"".join(np.ascontiguousarray(np.round(x, 6)).tobytes() for x in what)).hexdigest()[:16]; note = R+f"/.cache/people/light_{key}.npy"
    if not os.path.exists(note): np.save(note, grow.shade(*what))
    return np.load(note)
def hair(style):
    comb = grow.Head(WHO.body, WHO.p, WHO.skin, WHO.n, haired(), head["Head"], brow_height()); return [WHO.wearing(comb.comb(style), style)], LASTING+["under_hat", "over_pack"]

# ---- where hair and beards grow -------------------------------------------------
smooth_ = lambda v, a, b_: (lambda s: s*s*(3-2*s))(np.clip((v-a)/(b_-a), 0, 1))
BEARDS = ("short", "full")          # stubble is only a shade that the skin shows
def bearded():
    q = put(base)-head["Head"]; x, y, z = np.abs(q[:, 0]), q[:, 1], q[:, 2]
    # Below a line from the ear to the corner of the mouth, and between nose and lip, but not on the lips.
    line = np.interp(x, [0, .024, .040, .055, .066, .076], [-.034, -.030, -.020, -.004, .016, .040]); jaw = smooth_(line-y, 0, .012)*smooth_(y, -.104, -.082)*smooth_(z, -.004, .016)
    whiskers = smooth_(-.0125-y, 0, .004)*smooth_(y, -.029, -.0225)*smooth_(.036-x, 0, .010)*smooth_(z, .07, .085); lips = np.hypot(x/.0265, (y+.0325)/.0112)-1
    grow_ = np.clip(np.maximum(jaw, whiskers*1.7), 0, 1)*smooth_(lips, 0, .16)*(OF_HEAD > .32); grow_[13380:] = 0; return grow_
BROW, LASH = {"man": ("eyebrow001", "eyelashes02"), "woman": ("eyebrow010", "eyelashes01")}[BODY]
def brow_height():
    """How far the brows are above the joint of the head: a fringe ends there."""
    q = put(fit("eyebrows", BROW)[0]); return float(q[:, 1].mean()-head["Head"][1])


def beard(style): return [WHO.wearing(grow.beard(WHO.body, WHO.p, WHO.skin, WHO.n, bearded(), head["Head"], style), "beard "+style, True)], list(SHAPES)
def haired():
    """Everything above the hairline, which runs from the brow over the ears to the nape."""
    q = put(base)-head["Head"]; way = np.degrees(np.arctan2(np.abs(q[:, 0]), q[:, 2]-.01)); line = np.interp(way, [0, 36, 52, 62, 69, 80, 88, 112, 126, 150, 180], [.096, .098, .088, .066, .030, .026, .050, .058, .018, -.024, -.036])*skull_like
    grow = smooth_(q[:, 1]-line, -.002, .009)*(OF_HEAD > .32); grow[13380:] = 0; return grow
skull_like = {"man": 1., "woman": .95}[BODY]

# ---- the body, the head and what grows on a face -------------------------------
b = Parts()
# The head is a mesh of its own: it takes shapes, and leaves the picture for eyes that look out of it.
top_f = (OF_HEAD[body_f[:, :, 0]] > .3).any(1)
if wanted("body"):
    skin = b.material("skin", rough=.55); put_on = lambda part, m: b.prim(*split(put(part[0]), *part[1:4])[:4], m, *split(put(part[0]), *part[1:4])[4:])
    p, n, uv, t, jn, wt = split(put(base), base_vt, body_f[~top_f], W, body_f)
    cloth = b.material("outfit", weathered(im(first(AS+"clothes/"+OUTFIT, "diffuse"))), im(first(AS+"clothes/"+OUTFIT, "normal")), rough=.92)
    leather_ = b.material("shoes", darker(im(first(AS+"clothes/"+SHOES, "diffuse"), 512), (.55, .5, .46)), im(first(AS+"clothes/"+SHOES, "normal"), 512), rough=.7)
    b.add("Survivor", [b.prim(p, n, uv, t, skin, jn, wt), put_on(suit, cloth), put_on(shoes, leather_)]); print("skin", len(t), "triangles")
    around = np.concatenate([put(base)[body_f[:, :, 0]][OF_HEAD[body_f[:, :, 0]].max(1) > .02], put(fit("eyes", "low-poly")[0])[fit("eyes", "low-poly")[2][:, :, 0]]]); u = np.unique(body_f[top_f][:, :, 0]); light = np.ones(len(base)); light[u] = shaded(put(base)[u], normals(put(base), base_f[:, :, 0])[u], around)
    # What a vertex knows: where hair may grow and where a beard, both the other way round, because a
    # mesh without colours reads as white; and how much light gets there.
    know = np.stack([1-haired(), 1-bearded(), light], 1); p, n, uv, t, jn, wt, sh = split(put(base), base_vt, body_f[top_f], W, body_f, [d*S for d in SHAPES.values()]+[know]); known = np.concatenate([sh.pop()[0], np.ones((len(p), 1))], 1)
    face = [b.prim(p, n, uv, t, skin, jn, wt, color=known, shapes=sh)]; print("head", len(t), "triangles", len(p), "points", "light", known[:, 2].min().round(2), known[:, 2].mean().round(2))
    part, d = shaped("eyes", "low-poly", SHAPES); eye, vt, f, w = put(part[0]), part[1], part[2], part[3]
    # Finer than it comes, so that the shadow of the lids has an edge.
    for _ in range(2): eye, vt, f, w, d = finer(eye, vt, f, w, d)
    c = np.array([eye[eye[:, 0]*s_ > 0].mean(0) for s_ in (-1, 1)])[(eye[:, 0] > 0).astype(int)]; seen = shaded(eye, eye-c, put(base)[body_f[top_f][:, :, 0]], .022, 96); p, n, uv, t, jn, wt, sh = split(eye, vt, f, w, None, [*d, np.stack([seen]*3, 1)]); face.append(b.prim(p, n, uv, t, b.material("eyes", rough=.15), jn, wt, color=np.concatenate([sh.pop()[0], np.ones((len(p), 1))], 1), shapes=sh))
    skin_ = np.unique(WHO.skin); corner = lambda r: skin_[grow.Body._near(r, WHO.p[skin_])]
    # Brows run where MakeHuman has them, lashes along the rims of the lids.
    q = put(fit("eyebrows", BROW)[0]); q = q[q[:, 0] > 0]; q = q[np.argsort(q[:, 0])]; line = np.array([c_.mean(0) for c_ in np.array_split(q, 7)]); line[0, 0] -= .003; line[:, 1] = line[:, 1].mean()+(line[:, 1]-line[:, 1].mean())*{"man": .85, "woman": .50}[BODY]+np.linspace(.0008, -.0008, 7)*(BODY == "woman"); face.append(WHO.wearing(grow.brows(WHO.body, line, head["Head"], corner, {"man": 1.15, "woman": .75}[BODY]), "brows", True))
    q = put(fit("eyelashes", LASH)[0]); q = q[q[:, 0] > 0]; q = q[np.sqrt(((q[:, None]-WHO.p[skin_][None])**2).sum(2).min(1)) < .0011]; bins = np.array_split(q[np.argsort(q[:, 0])], 9); rims = [np.array([c_[np.argmax(c_[:, 1]*s_)] for c_ in bins]) for s_ in (1, -1)]
    face.append(WHO.wearing(grow.lashes(WHO.body, rims, head["Head"], corner, {"man": .0062, "woman": .0085}[BODY]), "lashes", True))
    b.add("Face", face, SHAPES)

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

# Where the joints of the man are, for what was laid out on him.
MAN = {"Hips": (.982, -.007), "UpperChest": (1.284, -.049), "Neck": (1.492, .012)}
def like_man(at):
    """A point beside the man's chest, at the same place beside this one."""
    at = np.array(at, float); ys = [MAN[k][0] for k in MAN]; y = np.interp(at[..., 1], ys, [head[k][1] for k in MAN]) + np.maximum(at[..., 1]-ys[-1], 0); z = at[..., 2]+np.interp(at[..., 1], ys, [head[k][2]-MAN[k][1] for k in MAN])*.5
    return np.stack([at[..., 0]*(head["LeftUpperArm"][0]/.204)**.8, y, z], -1)
def pack_straps(gap):
    """Two woven straps for the back basket, laid over the shoulders and under the arms."""
    p, f, w = put(suit[0]), suit[2][:, :, 0], suit[3]; n = normals(p, f); torso = w[:, [idx[k] for k in ("LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand")]].sum(1) < .35; p, n, w = p[torso], n[torso], w[torso]; out = []
    for side in (-1, 1):
        keys = np.array([[.075, 1.40, -.19], [.095, 1.50, -.09], [.105, 1.52, .02], [.110, 1.44, .12], [.125, 1.32, .16], [.155, 1.20, .12], [.165, 1.12, .02], [.140, 1.08, -.09], [.085, 1.07, -.17]])*[side, 1, 1]; keys = like_man(keys); s = np.linspace(0, 8, 90); path = np.stack([np.interp(s, np.arange(9), keys[:, k]) for k in range(3)], 1)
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

hide_ = lambda: b.look("worn_leather", lambda: b.material("worn_leather", leather(), rough=.62, double=True))
dark_ = lambda: b.look("worn_leather_dark", lambda: b.material("worn_leather_dark", darker(leather(), (.62, .60, .60)), rough=.58, double=True))
lace = lambda: b.look("laces", lambda: b.material("laces", rough=.95, factor=(.30, .225, .115, 1))); peg = lambda: b.look("toggles", lambda: b.material("toggles", rough=.8, factor=(.36, .24, .13, 1)))
of = lambda w, *keys: w[:, [i for i, k in enumerate(names) if any(x in k for x in keys)]].sum(1)
FINGER = ("Hand",)+FINGERS

def jacket():
    p, vt, f, w = put(suit[0]), suit[1], suit[2], suit[3]; hem = head["Hips"][1]-.055; keep = (p[:, 1] > hem) & (of(w, "UpperLeg") < .75); fore = of(w, "LowerArm"); gap = .012+.010*np.clip((hem+.16-p[:, 1])/.16, 0, 1)+.003*fore; out, faces = shell_of(p, f, keep, gap); used = np.unique(faces[:, :, 0]); near, near_w = out[used], w[used]
    a, n, uv, t, jn, wt = split(out, vt*3.2, faces, w); parts = [b.prim(a, n, uv, t, hide_(), jn, wt)]; print("jacket", len(t), "triangles")
    for loop in edges_of(faces[:, :, 0]):
        if len(loop) > 9: parts.append(along(out[loop], True, .0062, near, near_w, dark_()))
    # The front: a flap down the middle, closed with pegs.
    front = near[(near[:, 2] > 0) & (np.abs(near[:, 0]) < .05)]; ys = np.linspace(front[:, 1].min()+.004, head["Neck"][1]-.035, 34); at = lambda x_, y_: np.array([x_, y_, np.max(near[np.argsort(((near[:, :2]-[x_, y_])**2).sum(1)+(near[:, 2] < 0)*9)[:4], 2])]); line = np.array([at(.012, y) for y in ys]); line[:, 2] = np.convolve(np.pad(line[:, 2], 3, "edge"), np.ones(7)/7, "valid")
    parts.append(along(line+[0, 0, .002], False, .0045, near, near_w, dark_()))
    for k in np.linspace(3, 30, 6).astype(int):
        c = line[k]+[0, 0, .008]; parts.append(along([c+[-.017, .001, -.001], c, c+[.017, -.001, -.001]], False, .0042, near, near_w, peg(), 9, 0)); parts.append(along([c+[-.030, 0, -.006], c+[-.012, .002, .002], c+[.012, -.002, .002], c+[.026, 0, -.006]], False, .0016, near, near_w, lace(), 6, 0))
    # A belt of cord where the waist is.
    waist = head["Spine"][1]+.035; ring = []
    for a_ in np.linspace(0, 2*np.pi, 60, endpoint=False):
        d = np.array([np.sin(a_), 0, np.cos(a_)]); c = near[(np.abs(near[:, 1]-waist) < .035) & (of(near_w, "Arm", "Hand") < .2)]-[head["Spine"][0], 0, head["Spine"][2]]; m_ = c[(c@d) > .86*np.linalg.norm(c[:, [0, 2]], axis=1)]; ring.append(np.max(m_@d)+.0035 if len(m_) else np.nan)
    ring = np.array(ring); ok = ~np.isnan(ring); ang = np.linspace(0, 2*np.pi, 60, endpoint=False); ring = np.interp(ang, ang[ok], ring[ok], period=2*np.pi)
    for y_ in (0, .011): parts.append(along(np.stack([head["Spine"][0]+np.sin(ang)*ring, np.full(60, waist+y_), head["Spine"][2]+np.cos(ang)*ring], 1), True, .0055, near, near_w, lace()))
    return parts

ivory = lambda: b.look("bone_plates", lambda: b.material("bone_plates", rough=.5, factor=(.66, .58, .42, 1)))
def bone_vest():
    """Leather without sleeves, with rows of split bones sewn on before and behind."""
    p, vt, f, w = put(suit[0]), suit[1], suit[2], suit[3]; hem = head["Hips"][1]+.005; keep = (p[:, 1] > hem) & (of(w, "UpperLeg") < .6) & (of(w, "UpperArm", "LowerArm", "Hand") < .42); gap = .012+.006*np.clip((hem+.12-p[:, 1])/.12, 0, 1); out, faces = shell_of(p, f, keep, gap); used = np.unique(faces[:, :, 0]); near, near_w = out[used], w[used]
    a, n, uv, t, jn, wt = split(out, vt*3.2, faces, w); parts = [b.prim(a, n, uv, t, hide_(), jn, wt)]; print("bone vest", len(t), "triangles")
    for loop in edges_of(faces[:, :, 0]):
        if len(loop) > 9: parts.append(along(out[loop], True, .0062, near, near_w, dark_()))
    top = head["Neck"][1]-.095; low = hem+.092; body = near[of(near_w, "Arm", "Hand") < .25]
    def at(x_, y_, s):
        side = body[body[:, 2]*s > -.01]; o = np.argsort(((side[:, :2]-[x_, y_])**2).sum(1))[:5]; return np.array([x_, y_, np.median(side[o, 2])])
    rows = np.arange(low, top, .0265)
    for s in (1, -1):
        for k, y in enumerate(rows):
            wide = np.interp(y, [low, low+.15, top-.04, top], [.118, .128, .124, .090])
            for sg in (1, -1):
                xs = np.linspace(.014, wide, 6)*sg; line = np.array([at(x, y, s) for x in xs]); line[:, 2] = np.polyval(np.polyfit(xs, line[:, 2], 2), xs)+s*.011
                parts.append(along(line, False, .0098, near, near_w, ivory(), 9, 0))
        for x in (-.128, -.008, .008, .128): parts.append(along([at(np.clip(x, -.12, .12), y, s)*[0, 1, 1]+[x, 0, s*(.012 if abs(x) > .1 else .021)] for y in rows], False, .0026, near, near_w, lace(), 6, 1))
    return parts

def boots():
    parts = []; p, vt, f, w = put(shoes[0]), shoes[1], shoes[2], shoes[3]; n = normals(p, f[:, :, 0]); low = np.clip((.022-p[:, 1])/.012, 0, 1); a, n_, uv, t, jn, wt = split(p+n*(.0045+.003*low)[:, None], vt*2.6, f, w); parts.append(b.prim(a, n_, uv, t, dark_(), jn, wt))
    p, vt, f, w = put(suit[0]), suit[1], suit[2], suit[3]; top = .335; out, faces = shell_of(p, f, (p[:, 1] < top) & (of(w, "LowerLeg", "Foot", "Toes") > .3), .0085+.004*np.clip((p[:, 1]-.24)/.09, 0, 1), 10); used = np.unique(faces[:, :, 0]); near, near_w = out[used], w[used]; a, n_, uv, t, jn, wt = split(out, vt*3.2, faces, w); parts.append(b.prim(a, n_, uv, t, hide_(), jn, wt)); print("boots", len(t), "triangles")
    for loop in edges_of(faces[:, :, 0]):
        if len(loop) > 7: parts.append(along(out[loop], True, .0058, near, near_w, dark_()))
    ang = np.linspace(0, 2*np.pi, 40, endpoint=False)
    for s_ in (-1, 1):
        mine = near[near[:, 0]*s_ > 0]
        for y_ in (.115, .19, .265):
            c = mine[np.abs(mine[:, 1]-y_) < .035]; mid = (c.min(0)+c.max(0))/2; ring = []
            for a_ in ang: d = np.array([np.sin(a_), 0, np.cos(a_)]); q_ = c-mid; m_ = q_[(q_@d) > .85*np.linalg.norm(q_[:, [0, 2]], axis=1)]; ring.append(np.max(m_@d)+.002 if len(m_) else np.nan)
            ring = np.array(ring); ok = ~np.isnan(ring); ring = np.interp(ang, ang[ok], ring[ok], period=2*np.pi)
            for k in (0, .008): parts.append(along(np.stack([mid[0]+np.sin(ang)*ring, y_+k+.006*np.sin(ang), mid[2]+np.cos(ang)*ring], 1), True, .0036, near, near_w, lace()))
    return parts

def gloves():
    parts = []; p, vt, f, w = put(base), base_vt, base_f, W; hand = of(w, *FINGER); far = np.min([np.linalg.norm(p-head[x+"Hand"], axis=1) for x in ("Left", "Right")], 0); arm = (of(w, "LowerArm") > .4) & (far < .075); keep = (hand > .5) | arm; print("sleeve to the wrist", np.min(np.linalg.norm(put(suit[0])-head["LeftHand"], axis=1)).round(3))
    out, faces = shell_of(p, f, keep, .0026+.012*np.clip((far-.02)/.05, 0, 1)*(hand < .5), 1); used = np.unique(faces[:, :, 0]); near, near_w = out[used], w[used]; a, n_, uv, t, jn, wt = split(out, vt*4., faces, w); parts.append(b.prim(a, n_, uv, t, hide_(), jn, wt)); print("gloves", len(t), "triangles")
    for loop in edges_of(faces[:, :, 0]):
        if len(loop) > 7: parts.append(along(out[loop], True, .0042, near, near_w, dark_()))
    return parts

# ---- recorded clips: file, skeleton, first and last frame, seconds, options --------
CAP = R+"/.cache/mocap/"; HEEL = put(shoes[0])[:, 2].min()
RECORDED = {
 "idle-loop": ("Neutral_ID.bvh", motion.STYLE, 715, 1315, 10., dict(home=True)),
 "walk-loop": ("08_03.bvh", motion.CMU, 144, 266, 1.0167, {}),
 "run-loop": ("09_09.bvh", motion.CMU, 34, 124, .75, {}),
 "sprint-loop": ("127_06.bvh", motion.CMU, 63, 140, .4833, dict(stretch=1.04)),
 "crouch_walk-loop": ("Crouched_FW.bvh", motion.STYLE, 1252, 1324, 1.05, dict(stretch=1.3, sink=.15, lean=4, clear=.022)),
 "crouch_idle-loop": ("Crouched_ID.bvh", motion.STYLE, 900, 1380, 8., dict(home=True, sink=.15, lean=4))}
MOVES, SPEEDS = {}, {}
for name, (file, skeleton, a, z, length, options) in RECORDED.items():
    poses, hips, speed, steps = motion.retarget(motion.Recording(CAP+file, skeleton), a, z, length, head, BONES, HEEL, **options)
    MOVES[name] = (length, poses, hips); SPEEDS[name] = speed; print(f"{name}: {speed:.2f} m/s, feet down at", {k: round(v, 2) for k, v in steps.items()})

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
def plucks(there, home):
    """The right hand takes something out of the water and brings it to the bag, the left one goes on."""
    def arms(G, places, t, close):
        w = mix(((0, 0), (.38, 1), (.52, 1), (.80, 1), (1.05, 0)), t)[:, 0]; back = mix(((0, 0), (.50, 0), (.78, 1), (1.05, 1)), t); spot = places()["UpperChest"]+np.array(there)*(1-back)+np.array(home)*back
        hold(G, places, "Right", spot, np.array([.75, .35, .1])*(1-back)+np.array([.2, .9, .1])*back, unit(np.array(there))*(1-back)+np.array([.75, -.2, -.6])*back, (-.8, -.6, -.2), w); close["Right"][:] = 8+46*mix(((0, 0), (.40, 0), (.50, 1), (.90, 1), (1.05, 0)), t)[:, 0]
    return arms
SPOON = .125                       # from the palm to the middle of the spoon's bowl
def spooning(G, places, t, close):
    """A bowl in the left hand, a spoon in the right one, twice from one to the mouth."""
    Q = places(); c = Q["UpperChest"]; mouth = Q["Head"]+(G["Head"] @ np.array([0, -.005, .135])[None, :, None])[..., 0]; w = mix(((0, 0), (.42, 1), (2.42, 1), (2.8, 0)), t)[:, 0]
    bowl = calm(c+np.array([.055, -.17, .30])); hold(G, places, "Left", bowl, np.tile((.85, .12, .5), (len(t), 1)), np.tile((-.5, .05, .85), (len(t), 1)), (.8, -.9, -.1), w)
    up = mix(((0, 0), (.62, 0), (.98, 1), (1.16, 1), (1.46, 0), (1.62, 0), (1.98, 1), (2.16, 1), (2.42, .2), (2.8, 0)), t); dip = mix(((0, .05), (.42, .05), (.56, 0), (.66, .0), (1.46, .02), (1.56, 0), (1.66, 0), (2.8, .06)), t)
    way = rows_unit(np.array([.50, -.82, .12])*(1-up)+np.array([.78, .30, -.50])*up); tip = (bowl+np.array([-.01, .055, .0])+dip*[0, 1, 0])*(1-up)+mouth*up
    tip = tip+np.sin(np.pi*up)*[-.02, .0, .05]; hold(G, places, "Right", tip-way*SPOON, way, np.array([.4, .3, .85])*(1-up)+np.array([.3, .5, .9])*up, (-.85, -.75, -.1), w); close["Right"][:] = 58; close["Left"][:] = 24
def raising(wide):
    """Both hands lift a bowl, or something wider, to the mouth and tip it."""
    def arms(G, places, t, close):
        Q = places(); c = Q["UpperChest"]; mouth = Q["Head"]+(G["Head"] @ np.array([0, -.035, .150])[None, :, None])[..., 0]; w = mix(((0, 0), (.42, 1), (1.68, 1), (2.1, 0)), t)[:, 0]
        up = mix(((0, 0), (.36, 0), (.72, 1), (1.40, 1), (1.72, .1), (2.1, 0)), t); tip = mix(((0, 0), (.62, 0), (.80, 30), (1.36, 62), (1.60, 0), (2.1, 0)), t); s, k = np.sin(np.radians(tip)), np.cos(np.radians(tip))
        # The rim stays at the lips while the bottom swings up.
        far = np.concatenate([0*s, .012*k*0-.045*k+wide*s*.9, wide*k*.95+.02*s], 1); middle = calm(c+np.array([0, -.14, .30]), 1.)*(1-up)+(mouth+far)*up
        for S, sg in (("Left", 1), ("Right", -1)): hold(G, places, S, middle+[sg*(wide+.012), 0, 0]+np.concatenate([0*s, -.018*k, .018*s], 1), np.concatenate([0*s+sg*.2, k*.85, .55*k-s], 1), np.concatenate([0*s-sg*.35, .25*k+.8*s, .9*k], 1), (sg*.75, -.9, -.05), w); close[S][:] = 26
    return arms
def binding(G, places, t, close):
    """The right hand goes round the left forearm, as with a bandage."""
    Q = places(); c = calm(Q["UpperChest"]); w = mix(((0, 0), (.34, 1), (1.62, 1), (1.95, 0)), t)[:, 0]; hold(G, places, "Left", c+np.array([-.06, -.10, .33]), np.tile((-.25, .95, .1), (len(t), 1)), np.tile((-.95, -.25, .15), (len(t), 1)), (.9, -.75, .1), w)
    Q = places(); arm = Q["LeftLowerArm"]*.42+Q["LeftHand"]*.58; turn = 2*np.pi*mix(((0, 0), (.34, 0), (1.62, 2.5), (1.95, 2.5)), t)[:, 0]+.6; ring = np.stack([np.zeros(len(t))-.02*np.cos(turn*.4), .085*np.sin(turn), .085*np.cos(turn)], 1)
    hold(G, places, "Right", arm+ring, np.stack([np.full(len(t), .75), .3*np.cos(turn), -.45*np.sin(turn)], 1), np.stack([np.full(len(t), .45), .5+.35*np.cos(turn), np.full(len(t), .55)], 1), (-.9, -.7, -.1), w); close["Right"][:] = 44; close["Left"][:] = 30
def limp(since, until):
    """Arms that nobody holds up any more come down to the ground."""
    def arms(G, places, t, close):
        w = mix(((0, 0), (since, 0), (until, 1), (until+.01, 1)), np.minimum(t, until))[:, 0]
        for S, sg in (("Left", 1), ("Right", -1)):
            Q = places(); wrist = Q[S+"Hand"]; down = wrist.copy(); down[:, 1] = np.minimum(wrist[:, 1], .055); old = G[S+"Hand"].copy()
            motion.reach(G, Q, head, S, wrist+(down-wrist)*w[:, None], np.broadcast_to((sg*.6, .25, -.3), (len(t), 3)), w); flat = old.copy(); flat = motion.turned(old @ (head[S+"Middle1"]-head[S+"Hand"]), (old @ (head[S+"Middle1"]-head[S+"Hand"]))*[1, .05, 1]) @ old; G[S+"Hand"] = motion.part_way(old, flat, w)
    return arms
ACTS = {
 "drink": ("111_18.bvh", ((0, 118), (.50, 213), (.70, 236), (1.5, 250), (2.1, 385)), dict(facing=230, depth=.80, look=-34, arms=cupped)),
 "pick": ("80_08.bvh", ((0, 196), (.42, 300), (.62, 338), (.74, 330), (1.15, 198)), dict(facing=230, grip=34)),
 "hammer": ("62_07.bvh", ((0, 300), (.85, 402)), dict(facing=300, look=-14, arms=hammer)),
 "leap": ("127_25.bvh", ((0, 46), (.50, 104)), dict(feet="air", facing=60, grip=40)),
 "chop": ("79_01.bvh", ((0, 236), (.34, 300), (.44, 326), (.52, 349), (.62, 362), (1.0, 436)), dict(facing=240, look=-8, arms=two_hands(((0, 56, 0), (.30, 105, 25), (.44, 128, 20), (.53, 36, 0), (.62, 32, 0), (1.0, 56, 0)), .35))),
 "mine": ("80_71.bvh", ((0, 768), (.36, 815), (.48, 836), (.58, 850), (.68, 857), (1.0, 868)), dict(facing=700, look=-22, arms=two_hands(((0, 40, 0), (.34, 112, 0), (.46, 122, 0), (.58, -18, 0), (.68, -22, 0), (1.0, 40, 0)), 0.))),
 "dig": ("79_04.bvh", ((0, 542), (.26, 573), (.42, 594), (.62, 615), (.86, 640), (1.05, 655), (1.4, 690)), dict(facing=600, look=-26, arms=digging(((0, -44, 0, 0, 0), (.26, -62, 0, .6, .08), (.42, -66, 0, 1, -.10), (.62, -50, 0, 1, -.10), (.86, -24, 6, 0, 0), (1.05, -6, 34, 0, 0), (1.4, -44, 0, 0, 0))))),
 "gather": ("111_18.bvh", ((0, 118), (.42, 205), (.62, 236), (.82, 268), (1.3, 385)), dict(facing=230, depth=.84)),
 "eat": ("79_15.bvh", ((0, 70), (.42, 160), (.75, 182), (1.0, 214), (1.4, 262)), dict(facing=120, stance=.85, arms=bite)),
 "jump": ("16_01.bvh", ((0, 122), (.34, 163)), dict(feet="air", facing=110)),
 "land": ("16_01.bvh", ((0, 184), (.14, 197), (.50, 250)), dict(feet="air", facing=200)),
 "swim-loop": ("126_03.bvh", ((0, 1000), (1.75, 1215)), dict(feet="free", facing=1100, prone=True, close=True, height=.80, legs_up=30, grip=6)),
 # A quick step out of the way, and standing ready behind a shield. The hop backwards is one ahead, run in reverse.
 "dodge_right": ("83_13.bvh", ((0, 132), (.09, 172), (.20, 212), (.33, 256), (.56, 330)), dict(feet="air", facing=60, grip=40)),
 "dodge_left": ("83_16.bvh", ((0, 112), (.09, 150), (.20, 196), (.33, 250), (.56, 330)), dict(feet="air", facing=60, grip=40)),
 "dodge_ahead": ("83_49.bvh", ((0, 222), (.07, 247), (.20, 285), (.33, 318), (.56, 385)), dict(feet="air", facing=60, grip=40)),
 "dodge_back": ("83_49.bvh", ((0, 350), (.09, 318), (.22, 285), (.33, 250), (.56, 185)), dict(feet="air", facing=60, grip=40)),
 "guard-loop": ("76_04.bvh", ((0, 226), (1.3, 240), (2.6, 226)), dict(facing=300, look=-4, close=True, grip=55)),
 # Between a leap and the ground, kept afloat, and picking something out of the water.
 "fall-loop": ("127_25.bvh", ((0, 88), (1.5, 122)), dict(feet="air", facing=60, grip=24, sway=True)),
 "swim_idle-loop": ("126_03.bvh", ((0, 1000), (2.3, 1215)), dict(feet="free", facing=1100, prone=True, close=True, height=.93, grip=6, upright=72, look=2)),
 "reach_in_water": ("126_03.bvh", ((0, 1000), (1.05, 1100)), dict(feet="free", facing=1100, prone=True, height=.93, grip=6, upright=62, look=-16, arms=plucks((-.10, -.30, .46), (-.10, -.24, .20)))),
 "reach_under": ("126_03.bvh", ((0, 1000), (1.05, 1130)), dict(feet="free", facing=1100, prone=True, height=.80, legs_up=30, grip=6, arms=plucks((-.10, -.42, .30), (-.12, -.20, -.12)))),
 "eat_soup": ("79_15.bvh", ((0, 70), (1.4, 214), (2.8, 262)), dict(facing=120, stance=.85, arms=spooning)),
 "sip": ("79_15.bvh", ((0, 70), (1.05, 214), (2.1, 262)), dict(facing=120, stance=.85, arms=raising(.062))),
 "sip_big": ("79_15.bvh", ((0, 70), (1.05, 214), (2.1, 262)), dict(facing=120, stance=.85, arms=raising(.125))),
 "tend": ("79_15.bvh", ((0, 70), (1.0, 150), (1.95, 230)), dict(facing=120, stance=.85, look=30, arms=binding)),
 # Sinking down from weakness, thrown back by a blow, and fallen ahead. The first and the last are people getting up, in reverse.
 "die": ("140_04.bvh", ((0, 900), (.5, 763), (.95, 640), (1.35, 480), (1.8, 300), (2.2, 100)), dict(feet="free", facing=900, stands=900, floor_hands=True)),
 "die_back": ("90_18.bvh", ((0, 62), (.9, 150), (1.2, 186), (1.5, 250)), dict(feet="free", facing=62, stands=62, floor_hands=True, arms=limp(.85, 1.35))),
 "die_ahead": ("139_16.bvh", ((0, 470), (.4, 380), (.75, 310), (1.1, 255), (1.5, 150), (1.8, 60)), dict(feet="free", facing=470, stands=470, floor_hands=True)),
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
if wanted("body"):
    b.moves = MOVES; b.write(OUT+BODY+".glb")
if wanted("clothes"):
    for file, meshes in {"reed_cape": lambda: {"ReedCape": reed_cape()}, "pack_straps": lambda: {"PackStraps": pack_straps(.010), "PackStrapsOver": pack_straps(.032)}, "leather_jacket": lambda: {"LeatherJacket": jacket()},
            "bone_vest": lambda: {"BoneVest": bone_vest()}, "leather_boots": lambda: {"LeatherBoots": boots()}, "leather_gloves": lambda: {"LeatherGloves": gloves()}}.items():
        b = Parts()
        for name, prims in meshes().items(): b.add(name, prims)
        b.write(OUT+BODY+"/"+file+".glb")
if wanted("hair"):
    for style in BEARDS: b = Parts(); b.add("Beard", *beard(style)); b.write(OUT+BODY+"/beard_"+style+".glb")
    for style in HAIR:
        if not STYLES or style in STYLES: b = Parts(); b.add("Hair", *hair(style)); b.write(OUT+BODY+"/hair_"+style+".glb")

def keep(picture, path):
    """A picture that the game loads by its name, with small versions for the distance."""
    picture.save(path, **({} if path.endswith("png") else {"quality": 86})); note = path+".import"; place = "res://"+os.path.relpath(path, R)
    if not os.path.exists(note): open(note, "w").write(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="{place}"\n\n[params]\n\ncompress/mode=2\nmipmaps/generate=true\n')
if wanted("strands") and BODY == "man": [keep(make(), OUT+name) for name, make in {"strands.png": grow.bundles, "eye.png": grow.iris, "pores.png": grow.pores}.items()]
if wanted("skins"):
    # Six tones and three ages. The pack has light, golden and dark skin, and the tones between are mixed from them.
    def skin_of(age, kind): d = AS+f"skins/{age}_{kind}_{SEX}"; return np.asarray(im(first(d), 1024), float)/255
    def spots(faces): m = Image.new("L", (1024, 1024)); d = ImageDraw.Draw(m); [d.polygon([(float(u)*1024, float(1-v)*1024) for u, v in base_vt[t]], fill=255) for t in faces[:, :, 1]]; return m
    # What clothes always hide is left out, and it is dark inside a mouth.
    seen = np.asarray(spots(body_f).filter(ImageFilter.MaxFilter(13)))[..., None] > 0; middle = 1-base_vt[body_f[:, :, 1]].mean(1)[:, 1]; across = base_vt[body_f[:, :, 1]].mean(1)[:, 0]
    shade = 1-.8*np.asarray(spots(body_f[(across > .74) & (middle > .85) & (OF_HEAD[body_f[:, :, 0]].mean(1) > .5)]).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(2)), float)[..., None]/255
    # How each tone looks in the middle of the face, the same at every age and for both bodies, as the menu shows them.
    TONES = {"fair": (190, 136, 110), "light": (179, 123, 94), "golden": (168, 112, 76), "olive": (144, 96, 65), "brown": (112, 74, 51), "dark": (76, 49, 34)}
    q = put(base)-head["Head"]; cheeks = (q[:, 2] > .045) & (q[:, 1] > -.030) & (q[:, 1] < .075) & (np.abs(q[:, 0]) < .055) & (np.arange(len(q)) < 13380); inside = np.asarray(spots(body_f[(across > .74) & (middle > .85)]).filter(ImageFilter.MaxFilter(9))) > 0
    face_ = (np.asarray(spots(body_f[cheeks[body_f[:, :, 0]].all(1) & (across > .74)])) > 0) & ~inside
    for age, title in (("young", "young"), ("middleage", "middle"), ("old", "old")):
        light, golden, dark = skin_of(age, "caucasian")*{"man": [.95, .93, .90], "woman": [.95, .86, .79]}[BODY], skin_of(age, "asian"), skin_of(age, "african")*[1.06, 1.12, 1.0]
        for tone, (l, g, d) in {"fair": (1, 0, 0), "light": (.75, .25, 0), "golden": (0, 1, 0), "olive": (.2, .5, .3), "brown": (.1, .28, .62), "dark": (0, 0, 1)}.items():
            # Light goes through skin like through a filter, so tones are mixed by multiplying.
            a = np.exp(l*np.log(light+.01)+g*np.log(golden+.01)+d*np.log(dark+.01))-.01; a = a*np.array(TONES[tone])/255/np.median(a[face_], 0); a = np.where(seen, a, a[seen[..., 0]].mean(0))*shade
            keep(Image.fromarray((np.clip(a, 0, 1)*255).astype(np.uint8)), OUT+f"{BODY}/skin_{tone}_{title}.jpg")

# ---- the measures that the game needs -------------------------------------------
# The grip for tools, in the hand bone's own axes. Where the skull is, for hats, and the back, for baskets.
at, handle, blade, _ = HOLD["Right"]; skull = put(base)[(OF_HEAD > .95) & (np.arange(len(base)) < 13380)]; skull = skull[skull[:, 1] > head["Head"][1]+.07]-head["Head"]; low_, high_ = skull.min(0), skull.max(0)
back = put(suit[0]); back = back[(np.abs(back[:, 1]-head["UpperChest"][1]) < .06) & (np.abs(back[:, 0]) < .08)]; behind = back[:, 2].min()-head["UpperChest"][2]
vec = lambda v: "Vector3(%s)" % ", ".join(f"{x:.4f}" for x in v); os.makedirs(R+"/data/looks", exist_ok=True)
def lies(name, k): return MOVES[name][2][k]*[-1, 0, -1]      # the model looks the other way than its node
open(R+f"/data/looks/{BODY}.tres", "w").write(f"""[gd_resource type="Resource" script_class="BodyDefinition" format=3]

[ext_resource type="Script" path="res://scripts/survivor/body_definition.gd" id="1"]

[resource]
script = ExtResource("1")
id = &"{BODY}"
height_m = {put(base[base_f[:, :, 0].ravel()])[:, 1].max():.3f}
grip_point = {vec(at)}
grip_handle = {vec(handle)}
grip_blade = {vec(blade)}
lying_hips = {vec(lies("lie_down", -1))}
rising_hips = {vec(lies("get_up", 0))}
clip_speeds = {{&"walk": {SPEEDS["walk-loop"]:.3f}, &"run": {SPEEDS["run-loop"]:.3f}, &"sprint": {SPEEDS["sprint-loop"]:.3f}, &"crouch_walk": {SPEEDS["crouch_walk-loop"]:.3f}, &"swim": 1.7}}
skull_middle = {vec((low_+high_)/2)}
skull_size = {vec(high_-low_)}
back_at = {behind:.4f}
""")
print("measures", {k: head[k].round(3).tolist() for k in ("Hips", "UpperChest", "Neck", "Head", "LeftUpperArm", "LeftFoot")})
