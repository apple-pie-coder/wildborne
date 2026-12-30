"""Turns the CC0 animal models into the game's animals: assets/animals/*.glb.

Runs inside Blender: tools/assets/animals.sh [name ...]. The originals bring their shapes and, for deer and
hare, most movements. Sizes, coats of wolf, fox and boar, and all walking, trotting and galloping
that was missing are made here. Animals look along -Y in Blender, which is +Z in the game.
"""
import bpy, math, os, sys
import numpy as np
from mathutils import Matrix, Vector
ROOT = "/game"; SRC = ROOT+"/.cache/src/animals/"; OUT = ROOT+"/assets/animals/"; FPS = 30
TAU = math.tau

def smooth(a, b, x): t = np.clip((x-a)/(b-a), 0, 1); return t*t*(3-2*t)

# ---------------------------------------------------------------- scene
def open_blend(path):
    bpy.ops.wm.open_mainfile(filepath=SRC+path, use_scripts=False); sc = bpy.context.scene; sc.render.fps = FPS
    for l in bpy.context.view_layer.layer_collection.children: l.exclude = False; l.hide_viewport = False
    if bpy.context.object and bpy.context.object.mode != "OBJECT": bpy.ops.object.mode_set(mode="OBJECT")
    rig = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    for o in list(bpy.data.objects):
        if o != rig and not (o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)): bpy.data.objects.remove(o)
        else: o.hide_viewport = False; o.hide_set(False)
    if not rig.animation_data: rig.animation_data_create()
    rig.data.pose_position = "POSE"; rig.animation_data.action = None
    return rig, [o for o in bpy.data.objects if o.type == "MESH"]

def select(o):
    bpy.context.view_layer.update()
    for other in bpy.context.view_layer.objects:
        if other: other.select_set(False)
    o.select_set(True); bpy.context.view_layer.objects.active = o

def material(name, colour=None, normal=None, rough=.85, tint=None, alpha=False):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; p = t.nodes["Principled BSDF"]; p.inputs["Roughness"].default_value = rough; p.inputs["Specular IOR Level"].default_value = .25
    if tint: p.inputs["Base Color"].default_value = (*tint, 1)
    if colour:
        x = t.nodes.new("ShaderNodeTexImage"); x.image = colour; t.links.new(x.outputs[0], p.inputs["Base Color"])
        if alpha: t.links.new(x.outputs[1], p.inputs["Alpha"]); m.surface_render_method = "DITHERED"
    if normal:
        normal.colorspace_settings.name = "Non-Color"; x = t.nodes.new("ShaderNodeTexImage"); x.image = normal; n = t.nodes.new("ShaderNodeNormalMap"); t.links.new(x.outputs[0], n.inputs[1]); t.links.new(n.outputs[0], p.inputs["Normal"])
    return m

def keep_uv(o, name):
    for n in [u.name for u in o.data.uv_layers if u.name != name]: o.data.uv_layers.remove(o.data.uv_layers[n])

def refine(o, levels):
    """Applies everything but the armature, with a finer surface."""
    select(o)
    for m in list(o.modifiers):
        if m.type in ("EDGE_SPLIT", "TRIANGULATE"): o.modifiers.remove(m)
    if levels:
        s = o.modifiers.new("fine", "SUBSURF"); s.levels = levels; i = [m.type for m in o.modifiers].index("ARMATURE"); o.modifiers.move(len(o.modifiers)-1, i)
    for m in list(o.modifiers):
        if m.type != "ARMATURE": bpy.ops.object.modifier_apply(modifier=m.name)
    for p in o.data.polygons: p.use_smooth = True

# ---------------------------------------------------------------- coats, painted from where a texel lies on the body
def noise3(p, seed=0):
    i = np.floor(p).astype(np.int64); f = p-i; f = f*f*(3-2*f); out = 0
    for c in range(8):
        o = np.array([c & 1, c >> 1 & 1, c >> 2 & 1]); q = i+o; h = (q[:, 0]*374761393+q[:, 1]*668265263+q[:, 2]*2147483647+seed*1274126177) & 0xffffffff
        h = ((h ^ (h >> 13))*1274126177) & 0xffffffff; h = (h ^ (h >> 16))/0xffffffff; w = np.prod(np.where(o, f, 1-f), 1); out = out+h*w
    return out

def texels(o, size):
    """Position, normal and painted mask for every texel of an unwrapped mesh, in its rest shape."""
    me = o.data; me.calc_loop_triangles(); n = len(me.loop_triangles); tri = np.empty(n*3, int); me.loop_triangles.foreach_get("vertices", tri); lp = np.empty(n*3, int); me.loop_triangles.foreach_get("loops", lp)
    co = np.empty(len(me.vertices)*3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3); no = np.empty(len(me.vertices)*3); me.vertices.foreach_get("normal", no); no = no.reshape(-1, 3)
    uv = np.empty(len(me.loops)*2); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)[lp].reshape(-1, 3, 2)*size-.5; tri = tri.reshape(-1, 3)
    P = np.zeros((size, size, 3)); N = np.zeros((size, size, 3)); M = np.zeros((size, size), bool)
    for t in range(n):
        a, b, c = uv[t]; lo = np.floor(np.minimum(np.minimum(a, b), c)-1.5).astype(int); hi = np.ceil(np.maximum(np.maximum(a, b), c)+1.5).astype(int); lo = np.clip(lo, 0, size-1); hi = np.clip(hi, 0, size-1); d = (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        if abs(d) < 1e-9: continue
        X, Y = np.meshgrid(np.arange(lo[0], hi[0]+1), np.arange(lo[1], hi[1]+1)); w1 = ((X-a[0])*(c[1]-a[1])-(Y-a[1])*(c[0]-a[0]))/d; w2 = ((b[0]-a[0])*(Y-a[1])-(b[1]-a[1])*(X-a[0]))/d; w0 = 1-w1-w2; e = 1.5/max(math.sqrt(abs(d)), 1); inside = (w0 > -e) & (w1 > -e) & (w2 > -e)
        core = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6); inside &= core | ~M[Y, X]
        W = np.stack([w0, w1, w2], -1)[inside]; P[Y[inside], X[inside]] = W @ co[tri[t]]; N[Y[inside], X[inside]] = W @ no[tri[t]]; M[Y[inside], X[inside]] = True
    return P, N/(np.linalg.norm(N, axis=-1, keepdims=True)+1e-9), M

def strands(p, way, length, width):
    """Hair: noise drawn out along the direction it lies in."""
    w = way/(np.linalg.norm(way, axis=1, keepdims=True)+1e-9); ref = np.where(np.abs(w[:, 2:3]) > .8, [[1., 0, 0]], [[0, 0, 1.]]); s = np.cross(w, ref); s /= np.linalg.norm(s, axis=1, keepdims=True); u = np.cross(w, s)
    q = np.stack([(p*w).sum(1)/length, (p*s).sum(1)/width, (p*u).sum(1)/width], 1); return noise3(q)*.5+noise3(q*[1.7, 2.1, 2.1], 5)*.3+noise3(q*[.45, .35, .35], 9)*.2

def paint(o, name, size, colours, unit):
    """colours(p, n) gives the coat in linear colour, `unit` is a metre in model units."""
    P, N, M = texels(o, size); p, n = P[M], N[M]; base, long = colours(p, n)
    way = np.stack([n[:, 0]*0, np.ones(len(p)), -.45-n[:, 2]*0], 1); leg = long["leg"][:, None]; way = way*(1-leg)+np.array([[0, .15, -1.]])*leg; way = way-n*(way*n).sum(1, keepdims=True)
    h = strands(p, way, long["length"]*unit, .0042*unit); clump = strands(p+3, way, long["length"]*1.6*unit, .013*unit)
    c = base*(.62+.62*h[:, None])*(.72+.50*clump[:, None]); height = np.zeros((size, size)); height[M] = h*.35+clump*.35; img = np.zeros((size, size, 3)); img[:] = base.mean(0)*.8; img[M] = c
    gx = (np.roll(height, -1, 1)-np.roll(height, 1, 1))*M; gy = (np.roll(height, -1, 0)-np.roll(height, 1, 0))*M; nm = np.stack([-gx*1.6, -gy*1.6, np.ones_like(gx)], -1); nm /= np.linalg.norm(nm, axis=-1, keepdims=True)
    srgb = np.where(img <= .0031308, img*12.92, 1.055*np.clip(img, 0, 1)**(1/2.4)-.055)
    def image(tag, rgb, data): i = bpy.data.images.new(name+tag, size, size, is_data=data); i.pixels.foreach_set(np.concatenate([np.clip(rgb, 0, 1), np.ones((size, size, 1))], -1).astype(np.float32).ravel()); i.pack(); return i
    return image("_coat", srgb, False), image("_fur", nm*.5+.5, True)

def graded_image(i, saturation, tint):
    """Brings a photograph closer to the colours of the animal in the wild."""
    a = np.empty(len(i.pixels), np.float32); i.pixels.foreach_get(a); a = a.reshape(-1, 4); g = a[:, :3] @ np.array([.30, .59, .11], np.float32); a[:, :3] = np.clip((g[:, None]+(a[:, :3]-g[:, None])*saturation)*np.array(tint, np.float32), 0, 1); i.pixels.foreach_set(a.ravel()); i.pack(); return i

def dark_eye(i, across, down):
    """Wild boars show no white in their eyes. Takes the light out of one spot of the picture."""
    w, h = i.size; a = np.empty(len(i.pixels), np.float32); i.pixels.foreach_get(a); a = a.reshape(h, w, 4); spot = a[int((1-down[1])*h):int((1-down[0])*h), int(across[0]*w):int(across[1]*w), :3]; light = spot.max(2, keepdims=True)
    spot[:] = np.where(light > .20, spot*np.array([.16, .11, .07], np.float32)/np.maximum(light, .3)*.5+.004, spot); i.pixels.foreach_set(a.ravel()); i.pack()

def hair_length(o, rule):
    """How long the fur stands, 0 to 1, for the layered fur of the game. Kept as a vertex colour."""
    a = o.data.color_attributes.new("Fur", "BYTE_COLOR", "POINT"); co = np.empty(len(o.data.vertices)*3); o.data.vertices.foreach_get("co", co); v = np.clip(rule(co.reshape(-1, 3)), 0, 1)
    a.data.foreach_set("color", np.stack([v, v, v, np.ones_like(v)], 1).astype(np.float32).ravel()); o.data.color_attributes.active_color = a

def pieces(o):
    """Vertex indices of the parts of a mesh that hang together, the largest first."""
    root = list(range(len(o.data.vertices)))
    def find(i):
        while root[i] != i: root[i] = root[root[i]]; i = root[i]
        return i
    for e in o.data.edges: root[find(e.vertices[0])] = find(e.vertices[1])
    found = {}
    for i in range(len(root)): found.setdefault(find(i), set()).add(i)
    return sorted(found.values(), key=len, reverse=True)

def drop(o, gone):
    import bmesh
    m = bmesh.new(); m.from_mesh(o.data); m.verts.ensure_lookup_table(); bmesh.ops.delete(m, geom=[m.verts[i] for i in gone], context="VERTS"); m.to_mesh(o.data); m.free()

def fill_neck(o):
    """The original wolf has its face standing off the neck like a mask. This fills the fold behind the cheeks."""
    for old, new in (((.55, -1.33, 3.01), (.500, -1.38, 3.01)), ((.44, -1.60, 2.61), (.400, -1.62, 2.61)), ((.39, -1.39, 3.02), (.535, -1.20, 3.03)), ((.40, -1.26, 2.93), (.520, -1.08, 2.86)), ((.29, -1.60, 2.62), (.430, -1.44, 2.57)), ((.22, -1.51, 2.48), (.300, -1.36, 2.42)), ((.22, -1.04, 3.43), (.250, -1.04, 3.43))):
        for v in o.data.vertices:
            if abs(abs(v.co.x)-old[0]) < .012 and abs(v.co.y-old[1]) < .012 and abs(v.co.z-old[2]) < .012: v.co = Vector((math.copysign(new[0], v.co.x), new[1], new[2]))

def eyes(o, rig, bone, at, r, tint):
    """Dark, wet eyes for models that have none."""
    m = material("eye", rough=.12, tint=tint); parts = []
    for s in (-1, 1):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=r, location=(s*at[0], at[1], at[2])); e = bpy.context.object; e.data.materials.append(m); e.vertex_groups.new(name=bone).add(range(len(e.data.vertices)), 1, "REPLACE")
        for p in e.data.polygons: p.use_smooth = True
        if e.data.uv_layers: e.data.uv_layers[0].name = o.data.uv_layers[0].name
        parts.append(e)
    for other in bpy.context.view_layer.objects:
        if other: other.select_set(False)
    for e in parts: e.select_set(True)
    o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.join()

# ---------------------------------------------------------------- movement
class Clip:
    """Writes one action. Turns and shifts are given in the axes of the whole animal."""
    def __init__(self, rig, name, frames):
        self.rig, self.n = rig, frames; self.act = bpy.data.actions.new(name); self.act.use_fake_user = True; rig.animation_data.action = self.act
        for b in rig.pose.bones: b.rotation_mode = "QUATERNION"; b.matrix_basis = Matrix()
        self.at = 0; self.last = {}
    def set(self, bone, shift=(0, 0, 0), turn=(0, 0, 0)):
        b = self.rig.pose.bones[bone]; R = b.bone.matrix_local.to_3x3(); q = Matrix.Rotation(math.radians(turn[2]), 3, "Z") @ Matrix.Rotation(math.radians(turn[1]), 3, "Y") @ Matrix.Rotation(math.radians(turn[0]), 3, "X")
        quat = (R.inverted() @ q @ R).to_quaternion(); before = self.last.get(bone)
        if before and before.dot(quat) < 0: quat.negate()
        self.last[bone] = quat; b.rotation_quaternion = quat; b.location = R.inverted() @ Vector(shift); b.keyframe_insert("rotation_quaternion", frame=self.at); b.keyframe_insert("location", frame=self.at)

def step(t, phase, duty, stride, lift):
    """Where a foot is: along the way, height, and how far through the swing (or -1 on the ground)."""
    u = (t-phase) % 1.; half = stride*duty/2
    if u < duty: return -half+stride*u, 0., -1.
    s = (u-duty)/(1-duty); go = s*s*s*(s*(6*s-15)+10)*.75+.25*s; return half-stride*duty*go, lift*math.sin(math.pi*min(s*1.08, 1.))**1.25*(1.15-.3*s), s

GAITS = {  # phases: left hind, left front, right hind, right front
    "walk": dict(phase=(0, .25, .5, .75), duty=.64), "trot": dict(phase=(0, .5, .5, 0), duty=.42), "run": dict(phase=(0, .52, .10, .64), duty=.24)}

def gait(rig, name, kind, frames, stride, u, legs, body, head=None, tail=(), spine=(), lift=.12, bend=1., low=0.):
    """legs: control, pitch(control, t, swing) for each leg in GAITS order. u is the shoulder height."""
    g = GAITS[kind]; c = Clip(rig, name, frames)
    for f in range(frames+1):
        c.at = f; t = (f % frames)/frames; w = TAU*t
        for i, leg in enumerate(legs):
            y, z, s = step(t, g["phase"][i], g["duty"], stride*u, lift*u*(1.15 if i % 2 else 1.)); leg(c, y, z, s, bend)
        if kind == "run":  # Gathered in flight, stretched when the fore feet reach out.
            bob = .045*math.sin(w-.6); pitch = 5.5*math.sin(w+.5); arch = 9*math.sin(w-.9); sway = 0
        else:
            bob = (.010 if kind == "walk" else .020)*math.cos(2*w+(.6 if kind == "walk" else 2.2)); pitch = .8*math.sin(2*w); arch = 0; sway = .010*math.sin(w+.5)
        body(c, Vector((sway*u, 0, (bob-low)*u)), (pitch, 1.6*math.sin(w+.3) if kind == "walk" else 0, 1.8*math.sin(w) if kind != "run" else 0))
        for k, b in enumerate(spine): c.set(b, turn=(-arch/len(spine), 0, -1.8*math.sin(w)/len(spine) if kind != "run" else 0))
        if head: head(c, (-pitch*.7+(2.6*math.sin(2*w+1.1) if kind == "walk" else 1.2*math.sin(w))), bob*u)
        for k, b in enumerate(tail): c.set(b, turn=((-10 if kind == "run" else -4)+3*math.sin(2*w-k*.7), 0, 5*math.sin(w-k*.8)))
    return c.act

def still(rig, name, frames, pose):
    c = Clip(rig, name, frames)
    for f in range(0, frames+1, 2 if frames > 10 else 1): c.at = f; pose(c, f/frames)
    return c.act

# ---------------------------------------------------------------- finishing
def finish(rig, name, unit, clips, turn=0.):
    """unit: metres per model unit. clips: name -> (action, first, last, times faster)."""
    for a in list(bpy.data.actions):
        if a.name not in [c[0] for c in clips.values()]: bpy.data.actions.remove(a)
    for new, (old, a, b, pace) in clips.items():
        act = bpy.data.actions[old]
        if (a, b) != (None, None) or pace != 1:
            a0, b0 = (a, b) if a is not None else act.frame_range
            for fc in act.fcurves:
                for k in fc.keyframe_points: k.co.x = (k.co.x-a0)/pace; k.handle_left.x = (k.handle_left.x-a0)/pace; k.handle_right.x = (k.handle_right.x-a0)/pace
            act.use_frame_range = True; act.frame_start = 0; act.frame_end = round((b0-a0)/pace)
        act.name = "~"+new
    for new in clips: bpy.data.actions["~"+new].name = new
    rig.animation_data.action = None
    for b in rig.pose.bones: b.matrix_basis = Matrix()
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); z = min((o.evaluated_get(dg).matrix_world @ v.co).z for o in bpy.data.objects if o.type == "MESH" for v in o.evaluated_get(dg).data.vertices)
    rig.name = "Rig"; root = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(root); rig.parent = root; root.scale = (unit,)*3; root.location.z = -z*unit; root.rotation_euler.z = math.radians(turn)
    tris = sum(len(p.vertices)-2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    os.makedirs(OUT, exist_ok=True); bpy.ops.export_scene.gltf(filepath=OUT+name+".glb", export_format="GLB", export_animation_mode="ACTIONS", export_force_sampling=True, export_def_bones=True, export_optimize_animation_size=True, export_image_format="JPEG", export_jpeg_quality=88, export_tangents=True, export_yup=True, export_apply=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    for n in clips:  # Nothing may sink into the ground.
        rig.animation_data.action = bpy.data.actions[n]; low = []
        for part in (0, .5, 1): bpy.context.scene.frame_set(round(bpy.data.actions[n].frame_range[1]*part)); dg = bpy.context.evaluated_depsgraph_get(); low.append(round(min((o.evaluated_get(dg).matrix_world @ v.co).z for o in bpy.data.objects if o.type == "MESH" for v in o.evaluated_get(dg).data.vertices), 3))
        print("ANIMAL    %s lowest point %s m" % (n, low))
    print("ANIMAL %s: %d triangles, %d KB, clips %s" % (name, tris, os.path.getsize(OUT+name+".glb")//1024, {n: round(bpy.data.actions[n].frame_range[1]/FPS, 2) for n in clips}))

# ---------------------------------------------------------------- the animals
def walk_deer(rig, u, ctl):
    def leg(i):
        def go(c, y, z, s, bend):
            c.set(ctl[i][0], (0, y, z)); fold = math.sin(math.pi*s)**1.2 if s >= 0 else 0; c.set(ctl[i][1], turn=((38 if i % 2 else 30)*fold*bend, 0, 0))
            side = "_L" if i < 2 else "_R"; knee = "IK-FrontlegTarget" if i % 2 else "IK-BacklegTarget"; c.set(knee+side, (0, y*.6, z*(1.6 if i % 2 else .5)))
        return go
    def body(c, shift, turn): c.set("IK-Hip", shift, (turn[0], turn[1], turn[2])); c.set("IK-Backbone", (shift.x*-.6, 0, shift.z*.8), (turn[0]*.6, 0, -turn[2]))
    def head(c, nod, up): c.set("IK-Head", (0, -.05*nod*.3, up*.6+nod*.035-(.35 if nod else 0)), (nod*.5, 0, 0))
    gait(rig, "Walk", "walk", 34, .98, u, [leg(i) for i in range(4)], body, head, lift=.10)
    gait(rig, "Trot", "trot", 20, 1.55, u, [leg(i) for i in range(4)], body, head, lift=.17)

def deer(name, path, unit):
    rig, meshes = open_blend(path); im = {i.name: i for i in bpy.data.images}; [graded_image(im[k], s, t) for k, s, t in (("body", .72, (.80, .73, .64)), ("head", .85, (.80, .76, .70)), ("doe-body", .62, (.70, .66, .54)), ("doe-head", .75, (.78, .72, .62))) if k in im]; stag = name == "stag"; mats = {}
    for o in meshes:
        keep_uv(o, "UVMap"); refine(o, 1 if o.name != "Horns" else 0)
        for i, m in enumerate(o.data.materials):
            k = m.name.lower()
            if k not in mats:
                if k == "eye": mats[k] = material("eye", rough=.12, tint=(.012, .007, .004))
                elif stag: mats[k] = material(k, im[{"head": "head", "body": "body", "antlers": "deer-antlers.png"}[k]], im[{"head": "deer-head-normal.png", "body": "deer-body-normal.png", "antlers": "deer-antlers-normal.png"}[k]], .85 if k != "antlers" else .6)
                else: mats[k] = material(k, im["doe-"+k])
            o.data.materials[i] = mats[k]
    fl = "IK-Fronleg_L" if stag else "IK-Frontleg_L"; u = 3.75; ctl = [("IK-Backleg_L", "Backleg_L.002"), (fl, "Frontleg_L.002"), ("IK-Backleg_R", "Backleg_R.002"), ("IK-Frontleg_R", "Frontleg_R.002")]
    walk_deer(rig, u, ctl)
    look = "LookAround.000" if stag else "LookAround.001"
    finish(rig, name, unit, {"idle": ("Idle.000" if stag else "Idle.001", None, None, .8), "graze": ("Eat.001", None, None, .8), "look": (look, None, None, .8), "walk": ("Walk", None, None, 1), "trot": ("Trot", None, None, 1), "run": ("Run", None, None, .85), "die": ("Die.001", None, None, .8)})

def hare():
    rig, meshes = open_blend("rabbit.blend"); im = {i.name: i for i in bpy.data.images}
    for o in meshes:
        keep_uv(o, "UVMap"); body = o.name == "Rabbit"
        if not body: bpy.data.objects.remove(o); continue
        drop(o, set().union(*[p for p in pieces(o)[1:] if len(p) < 10])); refine(o, 1); hair_length(o, lambda p: .55*smooth(-10.5, -8.0, p[:, 1])*smooth(1.2, 3.0, p[:, 2])*(1-smooth(10.5, 11.5, p[:, 2]))); o.data.materials[0] = material("coat", graded_image(im["rabbot-skinn"], .9, (.80, .74, .66)), im["rabbit-NORM"], .9)
    finish(rig, "hare", .036, {"idle": ("Sitting.000", 0, 300, .8), "graze": ("Sitting.001", 250, 550, .8), "look": ("Guarding", 0, 200, .8), "walk": ("Jump", None, None, .7), "run": ("Running", None, None, .8), "die": ("Dying.000", None, None, .8)})

def boar():
    rig, meshes = open_blend("boar_0.blend"); im = {i.name: i for i in bpy.data.images}; dark_eye(im["boar"], (.670, .725), (.780, .860)); o = meshes[0]; keep_uv(o, "UVMap"); refine(o, 2)
    co = np.array([v.co for v in o.data.vertices]); floor = co[:, 2].min(); tall = 2.0; feet = [co[(co[:, 2] < floor+.12*tall) & (np.sign(co[:, 0]) == sx) & ((co[:, 1] > 0) == fr)].mean(0) for sx in (-1, 1) for fr in (True, False)]
    for v in o.data.vertices:  # Ankles and cloven hooves instead of posts.
        t = (v.co.z-floor)/tall
        if t < .46:
            c = min(feet, key=lambda f: (f[0]-v.co.x)**2+(f[1]-v.co.y)**2*.5)
            if math.hypot(v.co.x-c[0], v.co.y-c[1]) < .42: k = 1-.34*float(smooth(.46, .30, t)*smooth(.045, .13, t))-.10*float(smooth(.13, .045, t)); hoof = float(smooth(.11, .03, t)); v.co.x = c[0]+(v.co.x-c[0])*k*(1-.12*hoof); v.co.y = c[1]+(v.co.y-c[1])*k*(1+.42*hoof*(v.co.y > c[1]))
    hair_length(o, lambda p: smooth(-.95, -.25, p[:, 2])*(1-.72*smooth(1.0, 1.9, p[:, 1]))*(1-smooth(1.9, 2.6, p[:, 1]))*(.42+.30*smooth(.45, .9, p[:, 2])+.28*np.exp(-(p[:, 0]/.20)**2)*smooth(.6, .95, p[:, 2])*smooth(-1.2, .1, p[:, 1])))
    skin = im["boar"]; size = skin.size[0]; P, N, there = texels(o, size); px = np.empty(size*size*4, np.float32); skin.pixels.foreach_get(px); px = px.reshape(size, size, 4); p, n = P[there], N[there]; x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; old = px[..., :3][there]; lum = old.mean(1); patch = noise3(p*2.1, 4)-.5; fine = noise3(p*9, 8)-.5; bristle = strands(p, np.tile([[0., -1, -.35]], (len(p), 1)), .16, .012); mix = lambda a, b, w: a*(1-w[:, None])+np.array(b)*w[:, None]; t = (z-floor)/tall
    c = np.tile(np.array([.30, .225, .160]), (len(p), 1)); c = mix(c, [.155, .115, .085], smooth(.25, .95, z+patch*.5)*.85); c = mix(c, [.070, .055, .046], np.exp(-(x/.16)**2)*smooth(.5, .8, z)); c = mix(c, [.42, .335, .250], np.exp(-((y-.85)**2/.12+(z-.10-patch*.3)**2/.16))*.6); c = mix(c, [.46, .385, .300], smooth(1.35, 1.75, y)*smooth(.35, -.05, z)*smooth(2.55, 2.25, y)*.7); c = mix(c, [.12, .090, .070], smooth(-.35, -.85, z)*smooth(-.9, -.3, y+.0)*.35); c = mix(c, [.095, .073, .060], smooth(.52, .34, t)*.92); c = mix(c, [.045, .038, .034], smooth(.095, .06, t)); c = mix(c, [.15, .115, .10], smooth(2.42, 2.55, y)*.8)
    # The face, tusks and eyes of the original stay, and its light and dark everywhere.
    face = np.clip(smooth(1.75, 2.05, y)*smooth(.10, .16, lum)+smooth(.42, .55, lum), 0, 1); new = np.clip(c*(.58+.62*bristle[:, None])*(1+fine[:, None]*.3)*(.80+.9*np.clip(lum, 0, .35)[:, None]), 0, 1); px[..., :3][there] = old*face[:, None]+new*(1-face[:, None]); skin.pixels.foreach_set(px.ravel()); skin.update(); skin.pack(); o.data.materials[0] = material("coat", skin, None, .92)
    u = 2.0; ctl = ["body_L.004", "body.001_L.004", "body_R.004", "body.001_R.004"]
    def leg(i): return lambda c, y, z, s, bend: c.set(ctl[i], (0, -y, z))
    def body(c, shift, turn): c.set("Hips", (shift.x, 0, shift.z), (-turn[0], turn[1], turn[2]))
    def head(c, nod, up): c.set("body.002", turn=(-nod, 0, 0)); c.set("head", turn=(nod*.4, 0, 0))
    gait(rig, "Trot", "trot", 16, 1.25, u, [leg(i) for i in range(4)], body, head, lift=.14)
    gait(rig, "Run", "run", 13, 2.3, u, [leg(i) for i in range(4)], body, head, spine=["body"], lift=.18)
    def idle(c, t): w = TAU*t; c.set("Hips", (0, 0, .012*math.sin(w*3))); c.set("body.002", turn=(4*math.sin(w), 0, 9*math.sin(w+.6))); c.set("head", turn=(3*math.sin(w*2), 0, 6*math.sin(w))); c.set("tail.001", turn=(0, 0, 14*math.sin(w*5)))
    def root(c, t): w = TAU*t; c.set("Hips", (0, 0, -.05)); c.set("body.002", turn=(-26+3*math.sin(w*4), 0, 7*math.sin(w))); c.set("head", turn=(-16+8*math.sin(w*4+.7), 0, 5*math.sin(w*2))); c.set("tail.001", turn=(0, 0, 12*math.sin(w*4)))
    def look(c, t): e = math.sin(math.pi*t)**.5; c.set("body.002", turn=(14*e, 0, 24*e*math.sin(TAU*t))); c.set("head", turn=(6*e, 0, 14*math.sin(TAU*t)))
    def die(c, t): e = float(smooth(0, .75, t)); c.set("ROOT", (-.55*e, 0, .10*e), (0, 84*e, 0)); [c.set(b, (0, (.25 if k % 2 else -.2)*e, -.04*e)) for k, b in enumerate(ctl)]; c.set("body.002", turn=(-18*e, 0, 0))
    # Before a charge: head down, one fore hoof scraping. Off balance: thrown back on its haunches, shaking its head.
    def warn(c, t): w = TAU*t; dig = max(math.sin(w*2), 0.); back = max(-math.sin(w*2), 0.); c.set("Hips", (0, .03, -.05), (3, 0, 0)); c.set("body.002", turn=(-15+3*math.sin(w*2), 0, 5*math.sin(w))); c.set("head", turn=(-9+5*math.sin(w*2+.6), 0, 4*math.sin(w*2))); c.set(ctl[1], (0, .34*back-.10*dig, .20*dig)); c.set("tail.001", turn=(0, 0, 20*math.sin(w*4)))
    def reel(c, t): e = float(smooth(0, .12, t)*(1-smooth(.62, 1, t))); s = math.sin(TAU*t*3.5)*e; c.set("Hips", (.07*s, .16*e, -.13*e), (9*e, 5*s, 6*s)); c.set("body.002", turn=(22*e, 6*s, 20*s)); c.set("head", turn=(10*e, 0, 22*math.sin(TAU*t*3.5-.8)*e)); c.set(ctl[1], (0, -.12*e, .04*max(s, 0))); c.set(ctl[3], (0, -.16*e, .04*max(-s, 0))); c.set("tail.001", turn=(0, 0, 26*s))
    still(rig, "Idle", 150, idle); still(rig, "Root", 120, root); still(rig, "Look", 100, look); still(rig, "Die", 26, die); still(rig, "Warn", 36, warn); still(rig, "Reel", 42, reel)
    finish(rig, "boar", .42, {"idle": ("Idle", None, None, 1), "graze": ("Root", None, None, 1), "look": ("Look", None, None, 1), "walk": ("walk", None, None, 1), "trot": ("Trot", None, None, 1), "run": ("Run", None, None, 1), "attack": ("attack", None, None, 1), "die": ("Die", None, None, 1), "warn": ("Warn", None, None, 1), "reel": ("Reel", None, None, 1)}, 180.)

def wolf(fox=False):
    rig, meshes = open_blend("wolf/wolf.blend"); o = meshes[0]; o.data.materials.clear(); refine(o, 0); fill_neck(o)
    groups = {g.index: g.name for g in o.vertex_groups}
    def share(v, *names): return sum(g.weight for g in v.groups if any(groups[g.group].startswith(n) for n in names))
    if fox:  # A fox is lighter: short legs, fine muzzle, big ears, long brush.
        base = Vector((0, -1.72, 3.2)); tail0 = Vector((0, 2.6, 2.8))
        def shape(p, headed, tailed):
            q = p.copy(); q.x *= .86; low = max(1.75-p.z, 0); q.z += low*.16; q.z -= .10*float(smooth(1.6, 2.2, p.z))*(1-headed)
            if headed > 0:
                h = base+Vector(((p.x-base.x)*.92, (p.y-base.y)*1.02, (p.z-base.z)*.90)); snout = float(smooth(-2.0, -2.6, p.y)); h.x *= 1-.28*snout; ear = float(smooth(3.45, 3.85, p.z)); h.z += ear*.30; h.x *= 1+ear*.35; q = q.lerp(h, headed)
            if tailed > 0: t = p-tail0; q = q.lerp(tail0+Vector((t.x*2.5, t.y*1.9+t.z*-.62+.10*t.z, t.z*.92)), min(tailed, 1))
            return q
        for v in o.data.vertices: v.co = shape(v.co, share(v, "Head", "Jaw"), share(v, "Tail"))
        select(rig); bpy.ops.object.mode_set(mode="EDIT")
        for b in rig.data.edit_bones: hd, tl = float(b.name.startswith(("Head", "Jaw"))), float(b.name.startswith("Tail")); b.use_connect = False; a, z = shape(b.head, hd, tl), shape(b.tail, hd, tl); b.head = a; b.tail = z
        bpy.ops.object.mode_set(mode="OBJECT")
    refine(o, 2)
    # Controls: a foot stands on its ball, the wrist or hock follows from how it is tilted.
    select(rig); bpy.ops.object.mode_set(mode="EDIT"); E = rig.data.edit_bones; main = E.new("Main"); main.head = (0, 0, 0); main.tail = (0, 0, .5)
    for b in ("Bone", "Tail1"): E[b].parent = main if b == "Bone" else E["Bone"]
    legs = [("Back", "_L"), ("Front", "_L"), ("Back", "_R"), ("Front", "_R")]
    for part, S in legs:
        foot, toe = E[part+"Leg3"+S], E[part+"Toe"+S]; k = E.new("C"+part+S); k.head = foot.tail; k.tail = foot.tail+Vector((0, 0, .4)); k.parent = main; k.use_deform = False
        f = E.new("F"+part+S); f.head = foot.head; f.tail = foot.tail; f.roll = foot.roll; f.parent = k; f.use_deform = False; q = E.new("T"+part+S); q.head = toe.head; q.tail = toe.tail; q.roll = toe.roll; q.parent = main; q.use_deform = False
    bpy.ops.object.mode_set(mode="POSE")
    for part, S in legs:
        c = rig.pose.bones[part+"Leg2"+S].constraints.new("IK"); c.target = rig; c.subtarget = "F"+part+S; c.chain_count = 2; c.use_stretch = False
        for a, b in ((part+"Leg3"+S, "F"+part+S), (part+"Toe"+S, "T"+part+S)): r = rig.pose.bones[a].constraints.new("COPY_ROTATION"); r.target = rig; r.subtarget = b
    bpy.ops.object.mode_set(mode="OBJECT"); u = 3.35*(.86 if fox else 1.)
    def leg(i):
        part, S = legs[i]
        def go(c, y, z, s, bend):
            roll = 0 if s >= 0 else 26*float(smooth(.35, 1., (y/(.5*c.stance)+1)/2)); fold = math.sin(math.pi*s)**1.1 if s >= 0 else 0; tilt = (roll if s < 0 else 26*(1-float(smooth(0, .8, s))))+(48 if part == "Front" else 14)*fold*bend
            c.set("C"+part+S, (0, y, z+.02*tilt/26*u*.3), (tilt, 0, 0)); c.set("T"+part+S, (0, y, z), ((34*fold*bend) if s >= 0 else -4*roll/26, 0, 0))
        return go
    def body(c, shift, turn): c.set("Bone", shift, turn)
    def head(c, nod, up): c.set("Neck1", turn=(12+nod*.6, 0, 0)); c.set("Neck3", turn=(-8+nod*.3, 0, 0)); c.set("Head", turn=(-4-nod*.6, 0, 0))
    tail = ["Tail1", "Tail2", "Tail3"]
    def run(name, kind, frames, stride, **more): Clip.stance = stride*u*GAITS[kind]["duty"]; gait(rig, name, kind, frames, stride, u, [leg(i) for i in range(4)], body, head, tail, ["Bone.005", "Bone.001"], **more)
    run("Walk", "walk", 30, 1.12, lift=.10); run("Trot", "trot", 17, 1.75, lift=.15); run("Run", "run", 13, 2.8, lift=.17, low=.05, bend=.8)
    def idle(c, t): w = TAU*t; c.set("Bone", (0, 0, .015*math.sin(w*3))); c.set("Neck1", turn=(2*math.sin(w), 0, 8*math.sin(w))); c.set("Head", turn=(3*math.sin(w*2), 0, 10*math.sin(w+.5))); [c.set(b, turn=(2*math.sin(w*2-k), 0, 6*math.sin(w*2-k*.7))) for k, b in enumerate(tail)]
    def look(c, t): w = TAU*t; e = math.sin(math.pi*t)**.4; c.set("Neck1", turn=(-10*e, 0, 14*e*math.sin(w))); c.set("Neck3", turn=(-8*e, 0, 12*e*math.sin(w))); c.set("Head", turn=(12*e, 0, 16*e*math.sin(w))); [c.set(b, turn=(-3*e, 0, 2*math.sin(w))) for b in tail]
    def eat(c, t): w = TAU*t; c.set("Bone", (0, .1, -.10*u), (5, 0, 0)); c.set("Bone.001", turn=(12, 0, 0)); c.set("Neck1", turn=(34, 0, 0)); c.set("Neck2", turn=(26, 0, 4*math.sin(w*2))); c.set("Neck3", turn=(16, 0, 0)); c.set("Head", turn=(-22+7*math.sin(w*4), 0, 8*math.sin(w*2))); c.set("Jaw1", turn=(-9*abs(math.sin(w*4)), 0, 0)); [c.set(b, turn=(-3, 0, 5*math.sin(w))) for b in tail]
    def bite(c, t): a = float(smooth(0, .3, t)*(1-smooth(.35, .55, t))); b = float(smooth(.35, .52, t)*(1-smooth(.68, 1, t))); c.set("Bone", (0, (.28*a-.42*b)*u*.5, (-.12*a+.02*b)*u), (8*a-4*b, 0, 0)); c.set("Neck1", turn=(16*a-14*b, 0, 0)); c.set("Head", turn=(-14*a-12*b, 0, 0)); c.set("Jaw1", turn=(13*a+15*b*(1-float(smooth(.52, .62, t))), 0, 0)); [c.set(p+s, (0, (-.35*b if p == "CFront" else 0)*u*.5, .05*b*u if p == "CFront" else 0)) for p in ("CFront",) for s in ("_L", "_R")]
    def howl(c, t): e = float(smooth(0, .25, t)*(1-smooth(.8, 1, t))); c.set("Neck1", turn=(-26*e, 0, 0)); c.set("Neck2", turn=(-20*e, 0, 0)); c.set("Head", turn=(-34*e, 0, 0)); c.set("Jaw1", turn=(16*e, 0, 0))
    def die(c, t): e = float(smooth(0, .7, t)); c.set("Main", (-.75*e, 0, (.105*u+.27)*e), (0, 86*e, 0)); c.set("Bone", (0, 0, 0)); [c.set("C"+p+s, ((.12 if s == "_L" else -.05)*e, (-.55 if p == "Front" else .35)*e, -.05*e), ((40 if p == "Front" else 30)*e, 0, 0)) for p, s in legs]; [c.set("T"+p+s, ((.12 if s == "_L" else -.05)*e, (-.55 if p == "Front" else .35)*e, -.05*e), (50*e, 0, 0)) for p, s in legs]; c.set("Neck1", turn=(16*e, 0, 0)); c.set("Head", turn=(-10*e, 0, 0)); c.set("Jaw1", turn=(9*e, 0, 0))
    still(rig, "Idle", 150, idle); still(rig, "Look", 110, look); still(rig, "Eat", 90, eat); still(rig, "Bite", 26, bite); still(rig, "Howl", 120, howl); still(rig, "Die", 26, die)
    # Before it leaps: low, neck out, teeth bare. Off balance: thrown aside, head shaking.
    def warn(c, t): w = TAU*t; shake = math.sin(w*9); c.set("Bone", (0, .10*u*.5, (-.085+.006*math.sin(w*2))*u), (4, 0, .5*shake)); c.set("Neck1", turn=(21+1.5*math.sin(w*2), 0, 0)); c.set("Neck3", turn=(5, 0, 0)); c.set("Head", turn=(-24+1.2*shake, 0, 1.5*math.sin(w))); c.set("Jaw1", turn=(10+3*math.sin(w*4), 0, 0)); [c.set(b, turn=(-9, 0, 4*math.sin(w*2-k))) for k, b in enumerate(tail)]
    def reel(c, t): e = float(smooth(0, .12, t)*(1-smooth(.62, 1, t))); s = math.sin(TAU*t*3)*e; c.set("Bone", (.05*u*s, .13*u*e, -.10*u*e), (7*e, 7*s, 7*s)); c.set("Neck1", turn=(-10*e, 8*s, 18*s)); c.set("Neck3", turn=(4*e, 0, 14*s)); c.set("Head", turn=(9*e, 0, 20*math.sin(TAU*t*3-.8)*e)); c.set("Jaw1", turn=(9*e, 0, 0)); [c.set("CFront"+q, (0, -.05*u*e, .03*u*max((1 if q == "_L" else -1)*s, 0))) for q in ("_L", "_R")]; [c.set(b, turn=(-12*e, 0, 6*s)) for b in tail]
    if not fox: still(rig, "Warn", 36, warn); still(rig, "Reel", 40, reel)
    def coat(p, n):
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; up = n[:, 2]; k = .86 if fox else 1.; patch = noise3(p*1.6, 3)-.5; leg = 1-smooth(1.25*k, 1.85*k, z); head = smooth(-1.55, -1.95, y); muzzle = smooth(-2.15, -2.45, y)*head; tail_ = smooth(2.55, 2.85, y)*(1-leg*0); under = smooth(.15, -.55, up)*smooth(2.95, 2.3, z+patch*.4)*(1-tail_); mix = lambda a, b, w: a*(1-w[:, None])+np.array(b)*w[:, None]
        c = np.tile(np.array([.40, .145, .040] if fox else [.250, .200, .145]), (len(p), 1)); fine = noise3(p*5.5, 7)-.5; front = y < 0
        # Toes: dark lines between them and dark claws, on feet that are one piece.
        foot = smooth(.62*k, .42*k, z); cx = np.where(front, np.median(x[front & (z < .3)]) if (front & (z < .3)).any() else .4, np.median(x[~front & (z < .3)]) if (~front & (z < .3)).any() else .4); wide = .115*k; toes = foot*sum(np.exp(-((x-cx-t*wide)/(.016*k))**2) for t in (-1, 0, 1))*smooth(-.1, .35, up-n[:, 1]*.8)
        if fox:
            c = mix(c, [.27, .080, .022], smooth(.3, .95, up+patch*.6)*.8); c = mix(c, [.47, .20, .075], smooth(.2, -.3, up+fine*.5)*smooth(1.9, 2.4, z)*.45); white = smooth(.25, .60, np.clip(under*1.1, 0, 1)*smooth(2.5, 2.25, z+fine*.25)*(1-leg*.9)); c = mix(c, [.66, .59, .50], white); c = mix(c, [.016, .012, .010], smooth(1.12, .84, z+patch*.30+fine*.2)); c = mix(c, [.68, .61, .52], head*smooth(3.00, 2.86, z+fine*.05)*.95); c = mix(c, [.02, .015, .012], smooth(3.62, 3.85, z)*smooth(-.2, .5, n[:, 1])*head); end = np.percentile(y[tail_ > .9], 88) if (tail_ > .9).any() else 9; c = mix(c, [.09, .045, .024], tail_*smooth(end-1.5, end-.35, y+patch*.6)*.55); c = mix(c, [.74, .69, .61], tail_*smooth(end-.30, end-.05, y+fine*.3))
        else:
            back = z.max() if len(z) < 9 else np.percentile(z[(np.abs(y) < 1.2) & (x < .15)], 90) if ((np.abs(y) < 1.2) & (x < .15)).any() else 3.2
            saddle = smooth(back-.95, back-.25, z+patch*.75+fine*.35)*smooth(-1.75, -1.35, y)*(1-tail_)*(1-leg); c = mix(c, [.375, .290, .190], smooth(back-.65, back-1.25, z+patch*.4)*(1-tail_)*.75); c = mix(c, [.048, .042, .037], saddle*.86); c = mix(c, [.40, .33, .245], np.exp(-((z-back+.62+patch*.4)/.13)**2)*smooth(-1.5, -1.1, y)*smooth(1.9, 1.4, y)*.45)
            c = mix(c, [.62, .55, .45], np.clip(under*1.25, 0, 1)*(1-leg*.6)); c = mix(c, [.47, .365, .250], leg*.85); c = mix(c, [.10, .078, .060], leg*front*np.exp(-((x-cx)/(.09))**2)*smooth(.1, .5, -n[:, 1])*smooth(.5, .9, z)*.65)
            ruff = smooth(-1.05, -1.45, y)*(1-head)*smooth(2.2, 2.6, z); c = mix(c, [.46, .39, .30], ruff*smooth(3.35, 2.95, z+patch*.4)*.7); c = mix(c, [.67, .61, .52], head*smooth(3.10, 2.90, z+fine*.06)*.95); c = mix(c, [.105, .080, .060], head*smooth(3.18, 3.42, z+fine*.10)*.80); c = mix(c, [.085, .066, .052], head*np.exp(-(x/.075)**2)*smooth(3.0, 3.1, z)*.8); c = mix(c, [.25, .13, .065], smooth(3.62, 3.80, z)*smooth(-.2, .4, n[:, 1])*head*.85); c = mix(c, [.055, .047, .041], tail_*smooth(.2, .9, up)*.6); c = mix(c, [.022, .019, .017], tail_*smooth(1.62, 1.25, z+patch*.2)*.95)
        c = mix(c, [.018, .014, .012], np.clip(toes, 0, 1)*.75)
        c = mix(c, [.012, .010, .010], smooth(-2.42, -2.48, y)*smooth(2.70 if fox else 2.52, 2.78 if fox else 2.60, z)); c = mix(c, [.02, .015, .012], np.exp(-((y+2.11)**2+(z-(3.07 if fox else 3.10))**2)/.006)*smooth(.02, .08, x)*head)
        return np.clip(c*(.55 if fox else .60), 0, 1), dict(leg=np.clip(leg, 0, 1), length=np.where(head > .5, .020, .038)[:, None][:, 0].mean())
    unit = .125 if fox else .232; a, b = paint(o, "fox" if fox else "wolf", 2048, coat, 1/unit); o.data.materials.append(material("coat", a, b, .9))
    hair_length(o, lambda p: smooth(-2.12, -1.75, p[:, 1])*smooth(.55, 1.7, p[:, 2])*(1-.75*smooth(3.5, 3.7, p[:, 2])*(p[:, 1] < -1.5))*(1+.3*smooth(2.5, 2.8, p[:, 1])))
    eyes(o, rig, "Head", (.150 if not fox else .118, -2.10, 3.12 if not fox else 3.08), .046, (.16, .075, .012))
    finish(rig, "fox" if fox else "wolf", unit, {n.lower(): (a_, None, None, 1) for n, a_ in dict(idle="Idle", look="Look", graze="Eat", walk="Walk", trot="Trot", run="Run", attack="Bite", howl="Howl", die="Die", **({} if fox else dict(warn="Warn", reel="Reel"))).items()})

def pike(name="pike"):
    """The pike, and out of it five others: the perch (short, high, with dark bars and red fins), the trout (sturdier, with
    spots), and from the sea the mackerel (a slim torpedo), the cod (a big head and belly) and the flounder (lies on its side)."""
    rig, meshes = open_blend("esox/esoxV2-wip2.blend"); o = [m for m in meshes if m.name == "Esox-Lucios"][0]; im = {i.name: i for i in bpy.data.images}; keep_uv(o, "UVMap.001"); refine(o, 0); small = smaller(im["ESOX-V2"], 1024 if name == "pike" else 512, True); size = small.size[0]; a = np.empty(size*size*4, np.float32); small.pixels.foreach_get(a); a = a.reshape(size, size, 4); a[..., :3] = np.round(a[..., :3]*48)/48
    if name != "pike":
        co = np.array([v.co for v in o.data.vertices]); lo, hi = co.min(0), co.max(0); long = hi[1]-lo[1]; mid = np.median(co[:, 2]); P, N, there = texels(o, size); p, n = P[there], N[there]; at = (p[:, 1]-lo[1])/long; high = (p[:, 2]-mid)/(hi[2]-lo[2]); lum = a[..., :3][there].mean(1, keepdims=True); grain = .55+1.1*lum/max(float(lum.mean()), .01)*.45; up = n[:, 2]
        mix = lambda c, tone, w: c*(1-w[:, None])+np.array(tone)*w[:, None]; fin = smooth(.30, .42, np.abs(high))
        if name == "perch":
            c = mix(np.tile(np.array([.40, .385, .205]), (len(p), 1)), [.135, .155, .080], smooth(.0, .22, high)); c = mix(c, [.80, .77, .62], smooth(-.02, -.22, high)); bars = sum(np.exp(-((at-t+.03*high)/.020)**2) for t in (.30, .40, .50, .60, .70, .79)); c = mix(c, [.045, .060, .035], np.clip(bars, 0, 1)*smooth(-.18, .02, high)*.8); c = mix(c, [.56, .15, .055], fin*(high < 0)*.85); c = mix(c, [.55, .19, .08], smooth(.90, .95, at)*.7)
        elif name == "mackerel":
            c = mix(np.tile(np.array([.50, .60, .58]), (len(p), 1)), [.045, .185, .175], smooth(.02, .15, high)); c = mix(c, [.86, .87, .84], smooth(-.01, -.14, high)); wave = np.sin(at*150+4*np.sin(high*24+at*9)); c = mix(c, [.012, .035, .045], smooth(.15, .55, wave)*smooth(.05, .14, high)*smooth(.16, .22, at)); c = mix(c, [.20, .26, .26], fin*.7)
        elif name == "cod":
            c = mix(np.tile(np.array([.46, .40, .25]), (len(p), 1)), [.215, .185, .105], smooth(.0, .22, high)); c = mix(c, [.83, .80, .71], smooth(-.05, -.22, high)); spots = smooth(.52, .66, noise3(p*np.array([44, 44, 44])/long, 5))*smooth(-.14, .02, high); c = mix(c, [.150, .110, .055], spots*.75); c = mix(c, [.80, .76, .62], np.exp(-((high-.05-.07*np.exp(-((at-.36)/.10)**2))/.012)**2)*smooth(.20, .26, at)*.85); c = mix(c, [.27, .22, .13], fin*.7)
        elif name == "flounder":
            over = smooth(.12, -.12, n[:, 0]); mottle = noise3(p*np.array([30, 30, 30])/long, 7); c = mix(np.tile(np.array([.27, .225, .135]), (len(p), 1)), [.120, .100, .062], smooth(.45, .70, mottle)); c = mix(c, [.60, .235, .055], smooth(.80, .83, noise3(p*np.array([40, 40, 40])/long, 13))*.8); c = mix(c, [.80, .77, .70], 1-over); grain = .75+.5*grain
        else:
            c = mix(np.tile(np.array([.52, .43, .26]), (len(p), 1)), [.20, .17, .095], smooth(.02, .22, high)); c = mix(c, [.80, .72, .50], smooth(-.02, -.20, high)); spots = smooth(.70, .76, noise3(p*np.array([62, 62, 62])/long, 3))*smooth(-.12, .02, high); c = mix(c, [.045, .035, .025], spots*.9); red = smooth(.74, .79, noise3(p*np.array([60, 60, 60])/long, 11))*np.exp(-(high/.09)**2); c = mix(c, [.62, .09, .035], red*.9); c = mix(c, [.55, .36, .17], fin*.5)
        a[..., :3][there] = np.clip(c*grain, 0, 1); deep, short, wide = {"perch": (1.62, .74, 1.25), "trout": (1.22, .92, 1.12), "mackerel": (1.18, .96, 1.22), "cod": (1.62, .80, 1.62), "flounder": (3.3, .62, .30)}[name]; blunt = {"perch": .45, "mackerel": .40, "cod": .46, "flounder": .22}.get(name, .62)
        def shape(q):
            t = (q.y-lo[1])/long; snout = float(smooth(.24, .02, t)); y = lo[1]+long*(.12+(t-.12)*short) if t > .12 else lo[1]+long*(.12-(.12-t)*blunt*1.1); hump = 1+(deep-1)*(1-.55*float(smooth(.72, .92, t)))*(1-.35*snout); x, z = q.x*(1+(wide-1)*(1-snout)), (q.z-mid)*hump
            if name == "flounder": z = math.copysign(long*.20*(1-math.exp(-abs((q.z-mid)*hump)/(long*.17))), z); x, z = z, -x
            return Vector((x, y, mid+z))
        for v in o.data.vertices: v.co = shape(v.co)
        M = o.matrix_world.copy(); select(rig); R = rig.matrix_world.copy(); bpy.ops.object.mode_set(mode="EDIT"); to = R.inverted() @ M; back = to.inverted()
        for b in rig.data.edit_bones: roll = b.z_axis.copy(); roll = Vector((roll.z, roll.y, -roll.x)) if name == "flounder" else roll; b.use_connect = False; h, t = to @ shape(back @ b.head), to @ shape(back @ b.tail); b.head = h; b.tail = t if (t-h).length > .01 else h+Vector((0, .05, 0)); b.align_roll(roll)
        bpy.ops.object.mode_set(mode="OBJECT")
    small.pixels.foreach_set(a.astype(np.float32).ravel()); small.update(); small.pack(); m = material("scales", small, None, .38, alpha=True)
    for k in range(len(o.data.materials)): o.data.materials[k] = m
    finish(rig, name, {"pike": .17, "perch": .085, "trout": .115, "mackerel": .084, "cod": .185, "flounder": .135}[name], {"idle": ("Idle", None, None, .8), "walk": ("Swiming-Slow", None, None, .8), "run": ("Swiming-Fast", None, None, 1)})

def duck():
    """A mallard drake, made of rings around a bent line, with wings of its own."""
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.fps = FPS
    # y, z, half width, half height along the back of the bird; metres.
    line = np.array([[.300, .125, .004, .002], [.285, .124, .030, .006], [.235, .118, .046, .018], [.170, .105, .066, .044], [.090, .095, .085, .066], [.000, .092, .092, .076], [-.075, .098, .084, .074], [-.125, .118, .062, .062], [-.150, .150, .040, .044], [-.158, .185, .031, .035], [-.163, .215, .031, .034], [-.176, .240, .034, .034], [-.200, .252, .034, .033], [-.222, .249, .025, .025], [-.236, .241, .017, .014], [-.262, .233, .0155, .008], [-.290, .228, .0165, .0055], [-.303, .226, .010, .003], [-.306, .226, .002, .001]])
    t = np.linspace(0, len(line)-1, 58); k = np.arange(len(line)); L = np.stack([np.interp(t, k, line[:, i]) for i in range(4)], 1)
    for _ in range(3): L[1:-1] = L[1:-1]*.5+(L[:-2]+L[2:])*.25
    R = 20; way = np.gradient(L[:, :2], axis=0); way /= np.linalg.norm(way, axis=1, keepdims=True)+1e-9; V, UV, F = [], [], []
    for i, (y, z, w, h) in enumerate(L):
        for j in range(R): a = TAU*j/R; up = np.array([-way[i, 1], way[i, 0]])*(-1); flat = .92 if math.sin(a) < 0 and .08 < z < .13 else 1; V.append((w*math.cos(a), y+up[0]*h*math.sin(a)*flat, z+up[1]*h*math.sin(a)*flat))
    for i in range(len(L)-1):
        for j in range(R): F.append((i*R+j, i*R+(j+1) % R, (i+1)*R+(j+1) % R, (i+1)*R+j))
    n0 = len(V); wing = {}
    for s in (1, -1):  # Folded along the body in the model's own shape: opened by the bones.
        base = len(V); wing[s] = base
        for i in range(13):  # out along the wing
            u = i/12
            for j in range(6): c = j/5; out = .055+u*.36; chord = .125*(1-.45*u**2)*math.sqrt(max(1-u**5, .0)); V.append((s*out, -.075+c*chord+u*.075*(1+.2*c), .150+.010*math.sin(math.pi*c)*(1-u)-.02*u*u))
        for i in range(12):
            for j in range(5): q = (base+i*6+j, base+i*6+j+1, base+(i+1)*6+j+1, base+(i+1)*6+j); F.append(q if s > 0 else q[::-1])
    me = bpy.data.meshes.new("Duck"); me.from_pydata([Vector(v) for v in V], [], F); o = bpy.data.objects.new("Duck", me); sc.collection.objects.link(o); u = me.uv_layers.new(name="UVMap")
    for p in me.polygons:
        p.use_smooth = True
        for li, vi in zip(p.loop_indices, p.vertices):
            if vi < n0:
                i, j = divmod(vi, R); wrap = 1 if (j == 0 and any(x % R == R-1 for x in p.vertices)) else 0; u.data[li].uv = ((i+.5)/len(L)*.98, .5+.49*(j+wrap*R)/R)
            else: q = (vi-n0) % 78; i, j = divmod(q, 6); u.data[li].uv = (.02+.94*i/12, .02+.42*j/5)
    select(o); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    rig = bpy.data.objects.new("Rig", bpy.data.armatures.new("Rig")); sc.collection.objects.link(rig); select(rig); bpy.ops.object.mode_set(mode="EDIT"); E = rig.data.edit_bones
    def bone(n, a, b, up=None): e = E.new(n); e.head, e.tail = a, b; e.parent = E[up] if up else None
    bone("Main", (0, 0, 0), (0, 0, .05)); bone("Body", (0, .10, .10), (0, -.08, .10), "Main"); bone("Neck", (0, -.125, .12), (0, -.160, .205), "Body"); bone("Head", (0, -.160, .205), (0, -.24, .25), "Neck"); bone("Tail", (0, .19, .11), (0, .29, .125), "Body")
    for s, S in ((1, "_L"), (-1, "_R")): bone("Wing1"+S, (s*.055, -.03, .150), (s*.20, -.01, .148), "Body"); bone("Wing2"+S, (s*.20, -.01, .148), (s*.455, .02, .13), "Wing1"+S)
    bpy.ops.object.mode_set(mode="OBJECT"); P = np.array(V); W = {b.name: np.zeros(len(V)) for b in rig.data.bones}
    neck = smooth(-.105, -.150, P[:, 1])*(np.arange(len(V)) < n0); hd = smooth(.185, .225, P[:, 2])*neck; tl = smooth(.17, .23, P[:, 1])*(np.arange(len(V)) < n0); W["Head"] = hd; W["Neck"] = neck-hd; W["Tail"] = tl; W["Body"] = (1-neck-tl)*(np.arange(len(V)) < n0)
    for s, S in ((1, "_L"), (-1, "_R")): m = (np.arange(len(V)) >= n0) & (P[:, 0]*s > 0); f = smooth(.17, .24, np.abs(P[:, 0])); W["Wing2"+S] = m*f; W["Wing1"+S] = m*(1-f)
    for b, w in W.items():
        g = o.vertex_groups.new(name=b)
        for i in np.nonzero(w > .001)[0]: g.add([int(i)], float(w[i]), "REPLACE")
    o.modifiers.new("rig", "ARMATURE").object = rig; o.parent = rig; rig.animation_data_create()
    def coat(p, n):
        y, z, x = p[:, 1], p[:, 2], np.abs(p[:, 0]); mix = lambda a, b, w: a*(1-w[:, None])+np.array(b)*w[:, None]; wing = (x > .098) | ((np.abs(n[:, 2]) > .9) & (x > .05) & (z > .139) & (y > -.09) & (y < .07)); c = np.tile(np.array([.40, .38, .35]), (len(p), 1)); fine = noise3(p*np.array([240, 420, 420.]))
        c = c*(.75+.5*fine[:, None]); c = mix(c, [.13, .10, .075], smooth(.128, .160, z)*(y > -.10)); c = mix(c, [.105, .038, .018], smooth(-.045, -.085, y)); ring = smooth(.158, .163, z)*smooth(.176, .171, z)*(y < -.11); green = smooth(.172, .177, z)*(y < -.10); c = mix(c, [.006, .060, .028], green); c = mix(c, [.70, .70, .66], ring); c = mix(c, [.45, .36, .035], smooth(-.231, -.236, y)); c = mix(c, [.012, .012, .014], smooth(.185, .205, y)); c = mix(c, [.62, .60, .56], smooth(.255, .27, y))
        feather = .70+.5*noise3(np.stack([x*95, y*14, z*0], 1)); w = np.tile(np.array([.115, .092, .072]), (len(p), 1))*feather[:, None]; spec = smooth(.12, .13, x)*smooth(.25, .24, x)*smooth(.0, .012, y); w = mix(w, [.03, .05, .24], spec*smooth(.045, .040, y)); edge = spec*(smooth(-.004, .002, y)*smooth(.010, .004, y)+smooth(.040, .046, y)); w = mix(w, [.7, .7, .68], np.clip(edge, 0, 1)); c = np.where(wing[:, None], w, c)
        return np.clip(c*.75, 0, 1), dict(leg=np.zeros(len(p)), length=.016)
    a, b = paint(o, "duck", 1024, coat, 1.); m = material("feathers", a, b, .7); o.data.materials.append(m); eyes(o, rig, "Head", (.029, -.197, .260), .0055, (.01, .008, .006))
    fold = {"Wing1": (0, 0, 78), "Wing2": (0, 0, 8)}
    def wings(c, open_, flap, tip):
        for s, S in ((1, "_L"), (-1, "_R")): e = 1-open_; c.set("Wing1"+S, (-.030*s*e, -.02*e, -.012*e), (0, (-flap)*s, 74*s*e)); c.set("Wing2"+S, (0, 0, 0), (0, -tip*s, 12*s*e))
    def swim(c, t): w = TAU*t; wings(c, 0, 0, 0); c.set("Neck", turn=(3*math.sin(w), 0, 0)); c.set("Head", turn=(-3*math.sin(w), 0, 10*math.sin(w*.5)**2)); c.set("Tail", turn=(0, 0, 9*math.sin(w*3)))
    def rest(c, t): w = TAU*t; wings(c, 0, 0, 0); c.set("Neck", turn=(4+2*math.sin(w), 0, 0)); c.set("Head", turn=(2*math.sin(w), 0, 24*math.sin(w))); c.set("Tail", turn=(0, 0, 14*math.sin(w*4)*(t < .3)))
    def dabble(c, t): e = float(smooth(0, .2, t)*(1-smooth(.8, 1, t))); wings(c, 0, 0, 0); c.set("Main", (0, 0, .01*e), (62*e, 0, 0)); c.set("Neck", turn=(38*e, 0, 6*math.sin(TAU*t*4)*e)); c.set("Tail", turn=(0, 0, 12*math.sin(TAU*t*8)*e))
    def fly(c, t): w = TAU*t; wings(c, 1, 38*math.sin(w), 26*math.sin(w-1.1)); c.set("Main", (0, 0, -.014*math.sin(w))); c.set("Neck", turn=(46, 0, 0)); c.set("Head", turn=(-30, 0, 0))
    def die(c, t): e = float(smooth(0, .8, t)); wings(c, .35*e, 10*e, 0); c.set("Main", (0, 0, .08*e), (0, 150*e, 0)); c.set("Neck", turn=(-40*e, 0, 25*e))
    still(rig, "Rest", 150, rest); still(rig, "Swim", 60, swim); still(rig, "Dabble", 90, dabble); still(rig, "Fly", 6, fly); still(rig, "Die", 20, die)
    finish(rig, "duck", 1.15, {"idle": ("Rest", None, None, 1), "graze": ("Dabble", None, None, 1), "walk": ("Swim", None, None, 1), "run": ("Fly", None, None, 1), "die": ("Die", None, None, 1)})

# ---------------------------------------------------------------- horse and goat, on a skeleton of their own
LEGS = [("Back", "_L"), ("Front", "_L"), ("Back", "_R"), ("Front", "_R")]

def skeleton(meshes, line, back, front, x):
    """A walker's bones. line: joints of tail, spine, neck and head as (y, z); back and front: the five joints of a leg as (y, z); x: half the distance between hind and fore feet."""
    data = bpy.data.armatures.new("Rig"); rig = bpy.data.objects.new("Rig", data); bpy.context.scene.collection.objects.link(rig); select(rig); bpy.ops.object.mode_set(mode="EDIT"); E = data.edit_bones
    def bone(name, a, b, parent=None, deform=True):
        e = E.new(name); e.head = a; e.tail = b; e.use_deform = deform; e.align_roll(Vector((1, 0, 0)))
        if parent: e.parent = E[parent]
        return e
    P = {k: Vector((0, *v)) for k, v in line.items()}; bone("Main", (0, 0, 0), (0, 0, .5), deform=False)
    bone("Bone", P["hip"], P["loin"], "Main"); bone("Bone.005", P["loin"], P["back"], "Bone"); bone("Bone.001", P["back"], P["withers"], "Bone.005")
    bone("Neck1", P["neck"], P["neck2"], "Bone.001"); bone("Neck3", P["neck2"], P["poll"], "Neck1"); bone("Head", P["poll"], P["nose"], "Neck3")
    bone("Tail1", P["tail"], P["tail2"], "Bone"); bone("Tail2", P["tail2"], P["tail3"], "Tail1"); bone("Tail3", P["tail3"], P["tail4"], "Tail2")
    for part, S in LEGS:
        j = [Vector((((x[0] if part == "Back" else x[1])*w)*(1 if S == "_L" else -1), *v)) for v, w in zip(back if part == "Back" else front, (.75, .95, 1, 1, 1))]
        bone(part+"Leg1"+S, j[0], j[1], "Bone" if part == "Back" else "Bone.001"); bone(part+"Leg2"+S, j[1], j[2], part+"Leg1"+S); bone(part+"Leg3"+S, j[2], j[3], part+"Leg2"+S); bone(part+"Toe"+S, j[3], j[4], part+"Leg3"+S)
    bpy.ops.object.mode_set(mode="OBJECT"); rig.animation_data_create()
    for b in rig.pose.bones: b.rotation_mode = "QUATERNION"
    return rig

def bind(rig, o, soft):
    """Every point follows the bones it is close to. A leg never pulls on the other one, and the head not on the chest."""
    n = len(o.data.vertices); co = np.empty(n*3); o.data.vertices.foreach_get("co", co); co = co.reshape(-1, 3); names = [b.name for b in rig.data.bones if b.use_deform]; W = np.zeros((n, len(names)))
    for k, name in enumerate(names):
        b = rig.data.bones[name]; a, z = np.array(b.head_local), np.array(b.tail_local); d = z-a; t = np.clip(((co-a)@d)/(d@d), 0, 1); gap = np.linalg.norm(co-a-t[:, None]*d, axis=1); w = 1/(gap/soft+.12)**5
        if name[-2:] in ("_L", "_R"):
            side = co[:, 0]*(1 if name.endswith("_L") else -1); w = w*smooth(-.05*soft, .30*soft, side)
            if "Leg1" in name: w = w*smooth(a[2]+.55*soft, a[2]-.35*soft, co[:, 2])*(smooth(z[1]-.95*soft, z[1]-.1*soft, co[:, 1]) if "Back" in name else smooth(z[1]+1.0*soft, z[1]+.2*soft, co[:, 1]))
            if "Leg2" in name: w = w*smooth(a[2]+.55*soft, a[2]-.1*soft, co[:, 2])
        W[:, k] = w
    keep = np.sort(W, 1)[:, -4][:, None]; W = np.where(W >= keep, W, 0); W /= W.sum(1)[:, None]
    # Evened out along the surface, so that nothing creases.
    e = np.empty(len(o.data.edges)*2, int); o.data.edges.foreach_get("vertices", e); e = e.reshape(-1, 2); many = np.bincount(e.ravel(), minlength=n)[:, None]
    for i in range(6): s = np.zeros_like(W); np.add.at(s, e[:, 0], W[e[:, 1]]); np.add.at(s, e[:, 1], W[e[:, 0]]); W = np.where(many > 0, .5*W+.5*s/np.maximum(many, 1), W)
    keep = np.sort(W, 1)[:, -4][:, None]; W = np.where(W >= keep, W, 0); W /= W.sum(1)[:, None]; o.vertex_groups.clear()
    for k, name in enumerate(names):
        g = o.vertex_groups.new(name=name)
        for i in np.nonzero(W[:, k] > .004)[0]: g.add([int(i)], float(W[i, k]), "REPLACE")
    o.parent = rig; m = o.modifiers.new("Rig", "ARMATURE"); m.object = rig

def hold(rig, o, bone):
    o.vertex_groups.clear(); o.vertex_groups.new(name=bone).add(range(len(o.data.vertices)), 1, "REPLACE"); o.parent = rig; m = o.modifiers.new("Rig", "ARMATURE"); m.object = rig

def foot_controls(rig):
    """As with the wolf: the foot is put somewhere, and knee and hock follow."""
    select(rig); bpy.ops.object.mode_set(mode="EDIT"); E = rig.data.edit_bones
    for part, S in LEGS:
        foot, toe = E[part+"Leg3"+S], E[part+"Toe"+S]; k = E.new("C"+part+S); k.head = foot.tail; k.tail = foot.tail+Vector((0, 0, .4)); k.parent = E["Main"]; k.use_deform = False
        f = E.new("F"+part+S); f.head = foot.head; f.tail = foot.tail; f.roll = foot.roll; f.parent = k; f.use_deform = False; q = E.new("T"+part+S); q.head = toe.head; q.tail = toe.tail; q.roll = toe.roll; q.parent = E["Main"]; q.use_deform = False
    bpy.ops.object.mode_set(mode="POSE")
    for part, S in LEGS:
        c = rig.pose.bones[part+"Leg2"+S].constraints.new("IK"); c.target = rig; c.subtarget = "F"+part+S; c.chain_count = 2; c.use_stretch = False
        for a, b in ((part+"Leg3"+S, "F"+part+S), (part+"Toe"+S, "T"+part+S)): r = rig.pose.bones[a].constraints.new("COPY_ROTATION"); r.target = rig; r.subtarget = b
    bpy.ops.object.mode_set(mode="OBJECT")

def hoofed(rig, u, down, stiff=1.):
    """All movements of a hoofed animal. u: height of the shoulder; down: turns of neck, upper neck and head that bring the mouth to the grass; stiff: how little it nods."""
    tail = ["Tail1", "Tail2", "Tail3"]
    def leg(i):
        part, S = LEGS[i]
        def go(c, y, z, s, bend):
            roll = 0 if s >= 0 else 16*float(smooth(.45, 1., (y/(.5*c.stance)+1)/2)); fold = math.sin(math.pi*s)**1.1 if s >= 0 else 0; tilt = (roll if s < 0 else 16*(1-float(smooth(0, .7, s))))+(44 if part == "Front" else 10)*fold*bend
            c.set("C"+part+S, (0, y, z+.012*tilt/16*u), (tilt, 0, 0)); c.set("T"+part+S, (0, y, z), ((46*fold*bend) if s >= 0 else roll*1.1, 0, 0))
        return go
    def body(c, shift, turn): c.set("Bone", shift, turn)
    def head(c, nod, up): far = 1. if c.act.name == "Run" else 0.; c.set("Neck1", turn=(4+15*far+nod*.8*stiff, 0, 0)); c.set("Neck3", turn=(-2+nod*.4*stiff, 0, 0)); c.set("Head", turn=(-2-9*far-nod*.7*stiff, 0, 0))
    def go(name, kind, frames, stride, **more): Clip.stance = stride*u*GAITS[kind]["duty"]; gait(rig, name, kind, frames, stride, u, [leg(i) for i in range(4)], body, head, tail, ["Bone.005", "Bone.001"], **more)
    go("Walk", "walk", 34, 1.05, lift=.085); go("Trot", "trot", 20, 1.75, lift=.15, low=.01); go("Run", "run", 15, 3.0, lift=.20, low=.03, bend=.9)
    flick = lambda t, k: 9*math.sin(TAU*t*4-k*.9)*max(math.sin(TAU*t), 0)
    def idle(c, t): w = TAU*t; c.set("Bone", (.012*u*math.sin(w), 0, .004*u*math.sin(w*3)), (0, .8*math.sin(w), 0)); c.set("Neck1", turn=(5+3*math.sin(w), 0, 5*math.sin(w))); c.set("Neck3", turn=(3*math.sin(w+.6), 0, 4*math.sin(w))); c.set("Head", turn=(2*math.sin(w*2), 0, 5*math.sin(w+.5))); [c.set(b, turn=(0, 0, flick(t, k))) for k, b in enumerate(tail)]
    def look(c, t): w = TAU*t; e = math.sin(math.pi*t)**.4; c.set("Neck1", turn=(-9*e, 0, 13*e*math.sin(w))); c.set("Neck3", turn=(-6*e, 0, 13*e*math.sin(w))); c.set("Head", turn=(8*e, 0, 15*e*math.sin(w))); [c.set(b, turn=(-3*e, 0, 2*math.sin(w))) for b in tail]
    def eat(c, t): w = TAU*t; c.set("Bone", (0, 0, -.012*u), (1.5, 0, 0)); c.set("Bone.001", turn=(4, 0, 0)); c.set("CFront_L", (0, -.13*u, 0)); c.set("TFront_L", (0, -.13*u, 0)); c.set("Neck1", turn=(down[0]+1.5*math.sin(w*2), 0, 5*math.sin(w))); c.set("Neck3", turn=(down[1]+2*math.sin(w*4), 0, 4*math.sin(w))); c.set("Head", turn=(down[2]+5*math.sin(w*4+.8), 0, 7*math.sin(w*2))); [c.set(b, turn=(0, 0, flick(t, k))) for k, b in enumerate(tail)]
    def die(c, t): e = float(smooth(0, .75, t)); c.set("Main", (-.62*u*e*.5, 0, -.332*u*e**2.4), (0, 86*e, 0)); [c.set(q+p+s, ((.05 if s == "_L" else -.02)*u*e, (-.12 if p == "Front" else .10)*u*e, .03*u*e), ((26 if p == "Front" else 14)*e, 0, 0)) for p, s in LEGS for q in "CT"]; c.set("Neck1", turn=(14*e, 0, 0)); c.set("Head", turn=(-8*e, 0, 0))
    def butt(c, t): a = float(smooth(0, .34, t)*(1-smooth(.38, .52, t))); b = float(smooth(.38, .54, t)*(1-smooth(.68, 1, t))); c.set("Bone", (0, (.10*a-.12*b)*u, (.02*a-.02*b)*u), (-5*a+4*b, 0, 0)); c.set("Neck1", turn=(-16*a+30*b, 0, 0)); c.set("Neck3", turn=(-6*a+16*b, 0, 0)); c.set("Head", turn=(26*a+30*b, 0, 0)); [c.set(b_, turn=(-10*(a+b), 0, 0)) for b_ in tail]
    still(rig, "Idle", 170, idle); still(rig, "Look", 110, look); still(rig, "Eat", 120, eat); still(rig, "Die", 30, die); still(rig, "Butt", 32, butt)
    return {n.lower(): (a, None, None, 1) for n, a in dict(idle="Idle", look="Look", graze="Eat", walk="Walk", trot="Trot", run="Run", attack="Butt", die="Die").items()}

def smaller(image, size, keep_alpha=False):
    w, h = image.size; a = np.empty(w*h*4, np.float32); image.pixels.foreach_get(a); k = w//size; a = a.reshape(size, k, size, k, 4).mean((1, 3)); new = bpy.data.images.new(image.name.split(".")[0]+"-small", size, size, alpha=keep_alpha); new.colorspace_settings.name = image.colorspace_settings.name; new.pixels.foreach_set(a.astype(np.float32).ravel()); new.pack(); return new

def gear(rig, body):
    """What a horse wears, laid on its skin: a rope halter with reins, and a blanket with two bags. Hidden until it is put on."""
    from mathutils.bvhtree import BVHTree
    from mathutils.kdtree import KDTree
    skin = BVHTree.FromPolygons([v.co for v in body.data.vertices], [p.vertices for p in body.data.polygons]); tree = KDTree(len(body.data.vertices)); [tree.insert(v.co, i) for i, v in enumerate(body.data.vertices)]; tree.balance(); names = {g.index: g.name for g in body.vertex_groups}
    def out(c, d, off, near=0.):
        """From inside the body along `d` to its outermost skin, and a little further."""
        d = Vector(d).normalized(); hit = skin.ray_cast(Vector(c)+d*6, -d)
        if near and hit[0] and (hit[0]-Vector(c)).length > near: hit = skin.ray_cast(Vector(c), d)  # the chest is farther out than the throat
        return hit[0]+d*off if hit[0] else Vector(c)+d*off
    class Part:
        def __init__(self): self.v, self.f, self.uv, self.m, self.bone = [], [], [], [], []
        def grid(self, P, U, mat, closed=False, bone=None):
            rows, cols = len(P), len(P[0]); o = len(self.v); self.v += [Vector(q) for row in P for q in row]; self.uv += [u for row in U for u in row]; self.bone += [bone]*(rows*cols)
            for i in range(rows-1):
                for j in range(cols-1): a = o+i*cols+j; self.f.append((a, a+1, a+cols+1)); self.f.append((a, a+cols+1, a+cols)); self.m += [mat, mat]
        def line(self, path, r, mat, bone=None, sides=6):
            path = [Vector(q) for q in path]; n = len(path); P, U = [], []; run = 0
            for i, c in enumerate(path):
                axis = (path[min(i+1, n-1)]-path[max(i-1, 0)]).normalized(); side = axis.cross(Vector((.3, .2, 1)) if abs(axis.z) < .8 else Vector((1, .1, 0))).normalized(); front = axis.cross(side); run += (c-path[i-1]).length if i else 0
                P.append([c+(side*math.cos(TAU*k/sides)+front*math.sin(TAU*k/sides))*r*(1+.16*math.cos(TAU*k/sides*2-run*14)) for k in range(sides+1)]); U.append([(run*1.5, k/sides) for k in range(sides+1)])
            self.grid(P, U, mat, bone=bone)
        def make(self, name, mats):
            me = bpy.data.meshes.new(name); me.from_pydata(self.v, [], self.f); layer = me.uv_layers.new(name="UVMap")
            for l in me.loops: layer.data[l.index].uv = self.uv[l.vertex_index]
            for i, q in enumerate(me.polygons): q.material_index = self.m[i]; q.use_smooth = True
            o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); [me.materials.append(m) for m in mats]
            for b in rig.data.bones: o.vertex_groups.new(name=b.name)
            for i, v in enumerate(self.v):
                if self.bone[i]: o.vertex_groups[self.bone[i]].add([i], 1, "REPLACE"); continue
                w = {}
                for co, k, d in tree.find_n(v, 4):
                    for g in body.data.vertices[k].groups: w[names[g.group]] = w.get(names[g.group], 0)+g.weight/(d+.02)
                top = sorted(w.items(), key=lambda x: -x[1])[:4]; total = sum(x for _, x in top)
                for n, x in top: o.vertex_groups[n].add([i], x/total, "REPLACE")
            o.parent = rig; m = o.modifiers.new("Rig", "ARMATURE"); m.object = rig; select(o); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT"); return o
    def picture(name, px):
        h, w = px.shape[:2]; i = bpy.data.images.new(name, w, h); i.pixels.foreach_set(np.dstack([np.clip(px, 0, 1), np.ones((h, w))]).astype(np.float32).ravel()); i.update(); i.pack(); return i
    n = 256; r = np.random.default_rng(4); y, x = np.mgrid[0:n, 0:n]/n; weave = .80+.14*np.sin(x*n*np.pi/2)*np.sin(y*n*np.pi/2)+r.normal(0, .06, (n, n)); stripe = np.zeros((n, n)); [np.maximum(stripe, smooth(w_, w_*.8, np.abs(y-c)), out=stripe) for c, w_ in ((.09, .030), (.17, .012), (.83, .012), (.91, .030))]
    cloth = (np.array((.60, .53, .43))*(1-stripe[..., None])+np.array((.30, .13, .085))*stripe[..., None])*weave[..., None]; soft = sum(np.kron(r.random((k, k)), np.ones((n//k, n//k)))*w_ for k, w_ in ((8, .3), (32, .4), (64, .3))); hide = np.array((.40, .235, .125))*(.62+.55*soft[..., None])*(1+r.normal(0, .05, (n, n, 1)))
    cord = material("halter_rope", None, None, .95, tint=(.40, .31, .17)); felt = material("blanket", picture("blanket", cloth), None, .95); leather = material("bag_leather", picture("bag_leather", hide), None, .62); dark = material("strap", None, None, .7, tint=(.105, .055, .028))
    # ---- the halter: one loop round the nose, one behind the ears and the jaw, joined on both sides
    down = Vector((0, -1.25, -2.35)).normalized(); front = Vector((0, -2.35, 1.25)).normalized(); X = Vector((1, 0, 0)); poll = Vector((0, -6.45, 3.55)); h = Part(); loose = Part(); ring = lambda c, u, v, off, N=28: [out(c, u*math.cos(TAU*k/N)+v*math.sin(TAU*k/N), off, 1.4) for k in range(N+1)]
    nose_at = poll+down*1.55+front*.10; nose = ring(nose_at, X, front, .045); h.line(nose, .052, 0, "Head"); up_ = Vector((0, .42, .91)).normalized(); neck_at = Vector((0, -6.05, 3.25)); crown = ring(neck_at, X, up_, .045); h.line(crown, .052, 0, "Head")
    for s_, k in ((1, 0), (-1, 14)):
        a, b = nose[k], crown[k+(2 if s_ > 0 else -2)]; mid = [a.lerp(b, t/7) for t in range(8)]; h.line([a]+[out(Vector((0, q.y, q.z)), X*s_, .045) for q in mid[1:-1]]+[b], .046, 0, "Head"); h.line([a+Vector((s_*.02, 0, .07)), a+Vector((s_*.05, 0, 0)), a+Vector((s_*.02, 0, -.07))], .085, 0, "Head")
        # The reins lie along the neck as long as nobody holds them. A rider's are drawn by the game.
        way = [a]+[out((0, q[0], q[1]), (s_, 0, q[2]), .05) for q in ((-5.6, 2.35, .0), (-5.0, 2.45, .1), (-4.4, 2.45, .2), (-3.8, 2.40, .35), (-3.2, 2.35, .6), (-2.75, 2.3, 1.0), (-2.45, 2.2, 2.2))]+[out((0, -2.3, 2.0), (0, 0, 1), .06)]
        fine = [];
        for i in range(len(way)-1):
            p0, p1, p2, p3 = way[max(i-1, 0)], way[i], way[i+1], way[min(i+2, len(way)-1)]
            for j in range(4): t = j/4; fine.append(.5*((2*p1)+(p2-p0)*t+(2*p0-5*p1+4*p2-p3)*t*t+(3*p1-p0-3*p2+p3)*t**3))
        fine.append(way[-1]); loose.line(fine, .036, 0)
    h.make("halter", [cord]); loose.make("reins", [cord])
    # ---- a blanket, a girth and two bags behind the rider
    g = Part(); ys = np.linspace(-1.75, 1.25, 13); ang = np.linspace(-68, 68, 19)
    sheet = lambda off: [[out((0, y_, .95), (math.sin(math.radians(a_)), 0, math.cos(math.radians(a_))), off+.02*math.sin(y_*9+a_*.11)) for a_ in ang] for y_ in ys]; top, low = sheet(.11), sheet(.03); uv = [[(j/18*2, i/12) for j in range(19)] for i in range(13)]; g.grid(top, uv, 0)
    rim = [(i, 0) for i in range(13)]+[(12, j) for j in range(1, 19)]+[(i, 18) for i in range(11, -1, -1)]+[(0, j) for j in range(17, -1, -1)]; g.grid([[top[i][j] for i, j in rim], [low[i][j] for i, j in rim]], [[uv[i][j] for i, j in rim]]*2, 0)
    belt = ring(Vector((0, -1.35, .75)), X, Vector((0, 0, 1)), .05, 40); g.grid([[q+Vector((0, w_, 0)) for q in belt] for w_ in (-.10, .10)], [[(k/40*4, w_) for k in range(41)] for w_ in (0, .1)], 2); g.grid([[q+(q-Vector((0, q.y, .75))).normalized()*.03+Vector((0, w_, 0)) for q in belt] for w_ in (-.10, .10)], [[(k/40*4, w_) for k in range(41)] for w_ in (0, .1)], 2)
    def pillow(c, size, mat, power=.42, flat=1., bone="Bone.005"):
        P, U = [], []; N, K = 14, 24
        for i in range(N+1):
            a_ = -math.pi/2+math.pi*i/N; e = lambda t: math.copysign(abs(t)**power, t); P.append([Vector(c)+Vector((e(math.cos(a_))*e(math.cos(TAU*k/K))*size[0], e(math.cos(a_))*e(math.sin(TAU*k/K))*size[1], e(math.sin(a_))*size[2]*(1 if flat == 1 or a_ > 0 else flat))) for k in range(K+1)]); U.append([(k/K*2, i/N) for k in range(K+1)])
        g.grid(P, U, mat, bone=bone)
    for s_ in (-1, 1):
        side = out((0, .62, .55), (s_, 0, 0), 0); c = Vector((side.x+s_*.17, .62, .42)); pillow(c, (.27, .60, .66), 1); pillow(c+Vector((s_*.012, 0, .40)), (.285, .625, .30), 1, .5)
        for y_ in (.30, .94): g.line([c+Vector((s_*.30, y_-.62, .52)), c+Vector((s_*.33, y_-.62, .20)), c+Vector((s_*.31, y_-.62, -.12))], .045, 2, "Bone.005"); g.line([c+Vector((s_*.32, y_-.62, .06)), c+Vector((s_*.36, y_-.62, .02)), c+Vector((s_*.32, y_-.62, -.02))], .075, 2, "Bone.005")
        for y_ in (.25, .99): a = c+Vector((-s_*.05, y_-.62, .55)); g.line([a]+[out((0, y_, .95), (math.sin(math.radians(t))*s_, 0, math.cos(math.radians(t))), .15) for t in (62, 45, 30, 15, 0)], .05, 2)
    g.make("bags", [felt, leather, dark])

def horse():
    bpy.ops.wm.open_mainfile(filepath=SRC+"riggedHorse.blend", use_scripts=False); sc = bpy.context.scene; sc.render.fps = FPS; im = {i.name: i for i in bpy.data.images}
    for l in bpy.context.view_layer.layer_collection.children: l.exclude = False; l.hide_viewport = False
    keep = {n: bpy.data.objects[n] for n in ("Plane", "BezierCurve", "BezierCurve.005", "Sphere", "Sphere.002")}
    for o in keep.values():
        o.hide_viewport = False; o.hide_set(False); o.parent = None; [o.modifiers.remove(m) for m in list(o.modifiers)]; o.data.transform(o.matrix_world); o.matrix_world = Matrix(); o.vertex_groups.clear()
        if o.data.uv_layers: o.data.uv_layers[0].name = "UVMap"
        for p in o.data.polygons: p.use_smooth = True
    for o in list(bpy.data.objects):
        if o not in keep.values(): bpy.data.objects.remove(o)
    body = keep["Plane"]
    # The original stands a little beside the middle.
    line = dict(hip=(3.1, 1.75), loin=(1.3, 1.6), back=(-.5, 1.25), withers=(-2.3, 1.55), neck=(-2.7, 1.35), neck2=(-4.7, 2.55), poll=(-6.45, 3.55), nose=(-7.7, 1.2), tail=(4.35, 1.75), tail2=(5.05, 1.0), tail3=(5.35, -.3), tail4=(5.45, -2.2))
    rig = skeleton([body], line, [(3.25, .85), (2.35, -.35), (3.2, -2.35), (2.72, -3.95), (1.75, -4.85)], [(-3.05, .75), (-2.35, -.55), (-2.12, -2.35), (-1.78, -3.95), (-2.15, -4.85)], (1.02, 1.32)); foot_controls(rig); bind(rig, body, 1.0)
    for n in ("Sphere", "Sphere.002"): hold(rig, keep[n], "Head")
    near = {n: [v.co.copy() for v in keep[n].data.vertices] for n in ("BezierCurve", "BezierCurve.005")}
    for n, points in near.items():
        o = keep[n]; mid = sum((p.y for p in points))/len(points)
        if mid > 2: bones = ["Tail1", "Tail2", "Tail3"]
        else: bones = ["Bone.001", "Neck1", "Neck3", "Head"]
        for b in bones: o.vertex_groups.new(name=b)
        for i, p in enumerate(points):
            w = []
            for b in bones: q = rig.data.bones[b]; a, z = Vector(q.head_local), Vector(q.tail_local); d = z-a; t = min(max((p-a).dot(d)/d.length_squared, 0), 1); w.append(1/((p-a-d*t).length+.1)**4)
            for b, x in zip(bones, w): o.vertex_groups[b].add([i], x/sum(w), "REPLACE")
        o.parent = rig; m = o.modifiers.new("Rig", "ARMATURE"); m.object = rig
    colour = smaller(im["HorseMain4k00.png"], 1024); bump = smaller(im["HorseMain4k00Norm00.p"], 1024); hair = smaller(im["Hair12Main2k.png"], 512, True)
    pos, _, there = texels(body, 1024); px = np.empty(1024*1024*4, np.float32); colour.pixels.foreach_get(px); px = px.reshape(1024, 1024, 4); rgb = px[..., :3]; lum = rgb.mean(2, keepdims=True); grey = 1-(rgb.max(2)-rgb.min(2))/np.maximum(rgb.max(2), .01)
    rump = there*smooth(1.2, 1.9, pos[..., 1])*smooth(-1.4, -.7, pos[..., 2])*smooth(.35, .6, grey); sound = rgb[there & (pos[..., 1] > -1.5) & (pos[..., 1] < 1.0) & (pos[..., 2] > .2)].mean(0); rgb[:] = rgb*(1-rump[..., None])+(sound*(.80+.20*lum/np.maximum(sound.mean(), .01)))*rump[..., None]; colour.pixels.foreach_set(px.ravel()); colour.update(); colour.pack()
    body.data.materials.clear(); body.data.materials.append(material("coat", colour, bump, .8)); strands_ = material("mane", hair, None, .75, alpha=True); dark = material("eye", rough=.10, tint=(.014, .008, .005))
    for n in ("BezierCurve", "BezierCurve.005"): keep[n].data.materials.clear(); keep[n].data.materials.append(strands_)
    for n in ("Sphere", "Sphere.002"): keep[n].data.materials.clear(); keep[n].data.materials.append(dark); d = keep[n].modifiers.new("less", "DECIMATE"); d.ratio = .2; select(keep[n]); bpy.ops.object.modifier_move_to_index(modifier="less", index=0); bpy.ops.object.modifier_apply(modifier="less")
    gear(rig, body); finish(rig, "horse", .19, hoofed(rig, 7.4, (52, 22, -30)))

def goat():
    """The doe on shorter legs, with a sturdier body, a shorter neck, ears to the sides, a tail that stands up, a coat of its own, horns and a beard."""
    def shape(p, ear=0., tail_=0.):
        q = p.copy(); low = 2.55
        if ear > 0: s = math.copysign(1, p.x); b = Vector((s*.27, -2.74, 4.98)); d = p-b; a = math.radians(62)*s; q = q.lerp(b+Vector((d.x*math.cos(a)+d.z*math.sin(a), d.y*.9, (-d.x*math.sin(a)+d.z*math.cos(a))))*.94, ear)
        if tail_ > 0: d = p-Vector((0, 1.72, 3.86)); q = q.lerp(Vector((d.x*.8, 1.72+abs(d.y)*.75+abs(d.z)*.22, 3.86+abs(d.z)*.42)), tail_)
        trunk = float(smooth(1.9, 2.5, p.z)*smooth(-2.0, -1.5, p.y)*smooth(2.0, 1.5, p.y)); q.x *= 1+.17*trunk; q.z -= .13*trunk*float(smooth(3.0, 2.3, p.z)); neck = float(smooth(3.35, 4.45, p.z)*smooth(-1.35, -1.75, p.y)); head = float(smooth(-2.55, -2.95, p.y+(p.z-4.7)*.45)*smooth(4.1, 4.4, p.z)); q.x *= 1+.20*neck*(1-head)
        if head > 0: b = Vector((0, -2.8, 4.75)); d = q-b; q = q.lerp(b+Vector((d.x*1.04, d.y*.86, d.z*1.05)), head)
        q.y += .34*neck; q.z -= .60*neck; q.z = q.z*.80 if q.z < low else q.z-low*.20
        return q
    rig, meshes = open_blend("doe.blend"); im = {i.name: i for i in bpy.data.images}; base = rig.matrix_world.copy(); back = base.inverted(); meshes = [o for o in meshes if o.name != "Plane"]
    for o in meshes:
        keep_uv(o, "UVMap"); refine(o, 0); names = {g.index: g.name for g in o.vertex_groups}; M = o.matrix_world.copy()
        for v in o.data.vertices:
            p = M @ v.co; share = sum(g.weight for g in v.groups if names[g.group].startswith(("Head_L", "Head_R"))); v.co = M.inverted() @ shape(p, max(share, 0.) if p.z > 4.95 else 0., float(smooth(1.70, 1.80, p.y)*smooth(2.95, 3.05, p.z)*(abs(p.x) < .30)))
        refine(o, 1)
    select(rig); bpy.ops.object.mode_set(mode="EDIT")
    joints = {b.name: (shape(base @ b.head, float(b.name.startswith("Head_"))), shape(base @ b.tail, float(b.name.startswith("Head_")))) for b in rig.data.edit_bones}
    for b in rig.data.edit_bones: roll = b.z_axis.copy(); b.use_connect = False; b.head = back @ joints[b.name][0]; b.tail = back @ joints[b.name][1]; b.align_roll(roll)
    bpy.ops.object.mode_set(mode="OBJECT")
    for a in bpy.data.actions:  # The way down to the grass is shorter.
        for fc in a.fcurves:
            if fc.data_path.endswith("location"):
                k = .74 if "IK-Head" in fc.data_path else .84
                for key in fc.keyframe_points: key.co.y *= k; key.handle_left.y *= k; key.handle_right.y *= k
    body = [o for o in meshes if o.name == "Body"][0]; colour = graded_image(im["doe-body"], .55, (.72, .66, .58)); face = graded_image(im["doe-head"], .55, (.74, .68, .60)); size = colour.size[0]
    pos, nor, there = texels(body, size); px = np.empty(size*size*4, np.float32); colour.pixels.foreach_get(px); px = px.reshape(size, size, 4); P, N = pos[there], nor[there]; x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]; patch = noise3(P*2.2, 5)-.5; leg = smooth(1.75, 1.25, z); rgb = px[..., :3][there]; lum = rgb.mean(1, keepdims=True)
    def over(c, tone, w): return c*(1-w[:, None])+np.array(tone)*(.55+.9*lum)*w[:, None]
    rgb = over(rgb, (.21, .165, .13), np.exp(-(x/.12)**2)*smooth(2.9, 3.2, z)*.85); rgb = over(rgb, (.20, .155, .12), leg*smooth(-.2, .5, -N[:, 1]+patch*.5)*.85); rgb = over(rgb, (.78, .70, .60), leg*smooth(0, .6, N[:, 1])*.55); rgb = over(rgb, (.80, .73, .63), smooth(-.25, -.8, N[:, 2]+patch*.3)*(1-leg)*.8); rgb = over(rgb, (.26, .20, .155), np.exp(-((z-2.02-.10*np.sin(y*3))/.15)**2)*smooth(-1.35, -1.0, y)*smooth(1.0, .6, y)*.7)
    px[..., :3][there] = np.clip(rgb, 0, 1); colour.pixels.foreach_set(px.ravel()); colour.update(); colour.pack()
    mats = {"body": material("coat", colour, None, .92), "head": material("face", face, None, .9), "eye": material("eye", rough=.12, tint=(.10, .055, .012))}
    for o in meshes:
        for i, m in enumerate(o.data.materials): o.data.materials[i] = mats[m.name.lower().split(".")[0]]
        if o.name != "Eyes": hair_length(o, lambda p: smooth(.9, 1.8, p[:, 2])*(1-.85*smooth(-2.15, -2.45, p[:, 1])*smooth(3.0, 3.3, p[:, 2]))*(.60+.40*smooth(-.2, -1.3, p[:, 1])))
    horn = material("horn", rough=.55, tint=(.105, .078, .055)); beard = material("beard", rough=.95, tint=(.085, .062, .045)); headbone = "Head"
    def tube(rings, way, radius, mat, flat=1.):
        verts, faces, N_ = [], [], 10
        for i in range(rings+1):
            t = i/rings; c, axis = way(t), (way(min(t+.01, 1))-way(max(t-.01, 0))).normalized(); side = Vector((1, 0, 0)); side = (side-axis*side.dot(axis)).normalized(); front = axis.cross(side); r = radius(t)
            verts += [c+side*r*flat*math.cos(TAU*k/N_)+front*r*math.sin(TAU*k/N_) for k in range(N_)]
        for i in range(rings): faces += [(i*N_+k, i*N_+(k+1) % N_, (i+1)*N_+(k+1) % N_, (i+1)*N_+k) for k in range(N_)]
        me = bpy.data.meshes.new("part"); me.from_pydata([back @ v for v in verts], [], faces+[(0, k+1, k) for k in range(1, N_-1)]+[(rings*N_, rings*N_+k, rings*N_+k+1) for k in range(1, N_-1)]); me.update(); e = bpy.data.objects.new("part", me); bpy.context.scene.collection.objects.link(e); me.materials.append(mat); me.uv_layers.new(name="UVMap"); hold(rig, e, headbone); e.matrix_parent_inverse = Matrix()
        for p in me.polygons: p.use_smooth = True
        select(e); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    root = shape(Vector((0, -2.93, 5.02))); chin = shape(Vector((0, -3.30, 4.42)))
    for s_ in (-1, 1): tube(30, lambda t, s_=s_: root+Vector((s_*(.115+.26*t), .10*t+1.02*t*t, 1.22*t-.72*t*t)), lambda t: .098*(1-t)**.62*(1+.09*math.cos(t*62))+.006, horn, .74)
    tube(8, lambda t: chin+Vector((0, .02+.10*t, .06-.52*t)), lambda t: .085*(1-t)**.7*min(1, .5+t*3)+.006, beard, .55)
    fl = "IK-Frontleg_L"; u = 3.75*.80; ctl = [("IK-Backleg_L", "Backleg_L.002"), (fl, "Frontleg_L.002"), ("IK-Backleg_R", "Backleg_R.002"), ("IK-Frontleg_R", "Frontleg_R.002")]; walk_deer(rig, u, ctl)
    def butt(c, t): a = float(smooth(0, .34, t)*(1-smooth(.38, .52, t))); b = float(smooth(.38, .54, t)*(1-smooth(.68, 1, t))); c.set("IK-Hip", (0, (.25*a-.40*b), 0)); c.set("IK-Backbone", (0, (.25*a-.40*b), .10*a-.05*b)); c.set("IK-Head", (0, .45*a-.85*b, .25*a-1.05*b), (18*a+52*b, 0, 0))
    still(rig, "Butt", 32, butt)
    finish(rig, "goat", .262, {"idle": ("Idle.001", None, None, .8), "graze": ("Eat.001", None, None, .8), "look": ("LookAround.001", None, None, .8), "walk": ("Walk", None, None, 1), "trot": ("Trot", None, None, 1), "run": ("Run", None, None, .85), "attack": ("Butt", None, None, 1), "die": ("Die.001", None, None, .8)})

def chain(name, parts):
    """One movement after the other, as one."""
    first = bpy.data.actions[parts[0]]; whole = first.copy(); whole.name = name; at = first.frame_range[1]
    for n in parts[1:]:
        a = bpy.data.actions[n]; lo, hi = a.frame_range
        for fc in a.fcurves:
            to = whole.fcurves.find(fc.data_path, index=fc.array_index) or whole.fcurves.new(fc.data_path, index=fc.array_index)
            for k in fc.keyframe_points: to.keyframe_points.insert(at+1+k.co.x-lo, k.co.y)
        at += 1+hi-lo
    return whole

def fowl(name, path, unit, clips):
    rig, meshes = open_blend(path); im = {i.name: i for i in bpy.data.images}
    for o in meshes:
        if o.name == "Cylinder": bpy.data.objects.remove(o); continue
        if o.name == "Eyes": o.data.materials.clear(); o.data.materials.append(material("eye", rough=.1, tint=(.02, .010, .004))); keep_uv(o, "UVMap"); continue
        keep_uv(o, "UVMap"); refine(o, 1); colour = im["UV-Texture.png"] if name == "hen" else im["UV"]; coat = material("feathers", colour, im["Chicken-tex"] if name == "hen" else None, .82)
        for i in range(len(o.data.materials)): o.data.materials[i] = coat
    if name == "hen": chain("Peck", ["BeginPecking", "Pecking1", "Pecking2", "Pecking3", "Pecking1", "EndPecking"])
    else: chain("Peck", ["Pecking.Begin", "Pecking.001", "Pecking.002", "Pecking.003", "Pecking.End"])
    seen = set()  # Running is a quicker walk, from a movement of its own.
    for n, c in list(clips.items()):
        if c[0] in seen: twin = bpy.data.actions[c[0]].copy(); twin.name = c[0]+"~"+n; clips[n] = (twin.name, *c[1:])
        seen.add(c[0])
    finish(rig, name, unit, clips)

MAKERS = dict(duck=duck, stag=lambda: deer("stag", "deer1.blend", .335), doe=lambda: deer("doe", "doe.blend", .30), hare=hare, boar=boar, wolf=wolf, fox=lambda: wolf(True), horse=horse, goat=goat, hen=lambda: fowl("hen", "chicken_0/chickenV2.blend", .034, {"idle": ("Idle", 1, 300, 1), "look": ("Idle1", None, None, .6), "graze": ("Peck", None, None, .55), "walk": ("Walk", None, None, 1.2), "run": ("Walk", None, None, 2.4), "die": ("Dying", None, None, 1)}), cock=lambda: fowl("cock", "rooster/rooster.blend", .043, {"idle": ("Idle2", 0, 300, 1), "look": ("Idle1", None, None, .6), "graze": ("Peck", None, None, .9), "walk": ("Walking", None, None, .7), "run": ("Walking", None, None, 1.4), "crow": ("Screaming", None, None, 1), "die": ("Dying", None, None, .6)}), pike=pike, perch=lambda: pike("perch"), trout=lambda: pike("trout"), mackerel=lambda: pike("mackerel"), cod=lambda: pike("cod"), flounder=lambda: pike("flounder"))
for name in sys.argv[sys.argv.index("--")+1:]: MAKERS[name]()
