"""A small glTF 2.0 reader and GLB writer, enough for our own asset scripts."""
import io, json, os, struct
import numpy as np
from PIL import Image

CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def quat_matrix(q):
    x, y, z, w = q
    return np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])


def matrix_quat(m):
    t = np.trace(m)
    if t > 0:
        s = np.sqrt(t + 1) * 2; q = [(m[2, 1]-m[1, 2])/s, (m[0, 2]-m[2, 0])/s, (m[1, 0]-m[0, 1])/s, s/4]
    else:
        i = int(np.argmax(np.diag(m))); j, k = (i+1) % 3, (i+2) % 3
        s = np.sqrt(max(m[i, i]-m[j, j]-m[k, k]+1, 1e-12)) * 2; q = [0]*4
        q[i] = s/4; q[j] = (m[j, i]+m[i, j])/s; q[k] = (m[k, i]+m[i, k])/s; q[3] = (m[k, j]-m[j, k])/s
    q = np.array(q); return q/np.linalg.norm(q)


class Gltf:
    def __init__(self, path):
        self.dir = os.path.dirname(path); self.j = json.load(open(path))
        self.bufs = [open(os.path.join(self.dir, b["uri"]), "rb").read() for b in self.j["buffers"]]

    def acc(self, i):
        a = self.j["accessors"][i]; v = self.j["bufferViews"][a["bufferView"]]; n = NC[a["type"]]; t = CT[a["componentType"]]
        off = v.get("byteOffset", 0) + a.get("byteOffset", 0); size = np.dtype(t).itemsize * n; st = v.get("byteStride", size)
        raw = np.frombuffer(self.bufs[v["buffer"]], np.uint8, st*(a["count"]-1)+size, off)
        if st != size:
            raw = np.lib.stride_tricks.as_strided(raw, (a["count"], size), (st, 1)).copy()
        return np.frombuffer(raw.tobytes(), t).reshape(a["count"], n)

    def image(self, mat, slot="baseColorTexture"):
        m = self.j["materials"][mat]; tex = m.get("pbrMetallicRoughness", {}).get(slot) or m.get(slot)
        return None if tex is None else os.path.join(self.dir, self.j["images"][self.j["textures"][tex["index"]]["source"]]["uri"])

    def parts(self):
        """Yields (node name, material index, positions, normals, uvs, triangles)."""
        for n in self.j["nodes"]:
            if "mesh" not in n: continue
            r = quat_matrix(n.get("rotation", [0, 0, 0, 1])); s = np.array(n.get("scale", [1, 1, 1])); 
            for p in self.j["meshes"][n["mesh"]]["primitives"]:
                a = p["attributes"]
                yield (n["name"], p["material"], (self.acc(a["POSITION"])*s) @ r.T, self.acc(a["NORMAL"]) @ r.T, self.acc(a["TEXCOORD_0"]), self.acc(p["indices"]).reshape(-1, 3).astype(np.int64))


class Builder:
    def __init__(self):
        self.bin = bytearray(); self.j = {"asset": {"version": "2.0", "generator": "wildborne asset tools"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "materials": [], "accessors": [], "bufferViews": [], "buffers": [{}]}

    def _view(self, data, target=None):
        while len(self.bin) % 4: self.bin.append(0)
        v = {"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(data)}
        if target: v["target"] = target
        self.bin += data; self.j["bufferViews"].append(v); return len(self.j["bufferViews"])-1

    def acc(self, arr, kind, target=None, bounds=False):
        arr = np.ascontiguousarray(arr); ct = next(k for k, t in CT.items() if np.dtype(t) == arr.dtype)
        a = {"bufferView": self._view(arr.tobytes(), target), "componentType": ct, "count": len(arr), "type": kind}
        if bounds:
            f = arr.reshape(len(arr), -1); a["min"] = f.min(0).tolist(); a["max"] = f.max(0).tolist()
        self.j["accessors"].append(a); return len(self.j["accessors"])-1

    def texture(self, img, quality=88):
        b = io.BytesIO(); mime = "image/png" if img.mode in ("RGBA", "LA") else "image/jpeg"
        img.save(b, "PNG", optimize=True) if mime == "image/png" else img.convert("RGB").save(b, "JPEG", quality=quality)
        self.j.setdefault("images", []).append({"bufferView": self._view(b.getvalue()), "mimeType": mime, "name": f"img{len(self.j.get('images', []))}"})
        self.j.setdefault("textures", []).append({"source": len(self.j["images"])-1}); return len(self.j["textures"])-1

    def material(self, name, color=None, normal=None, rough=0.9, factor=(1, 1, 1, 1), alpha=None, double=False, quality=88):
        m = {"name": name, "pbrMetallicRoughness": {"baseColorFactor": list(factor), "metallicFactor": 0.0, "roughnessFactor": rough}}
        if color is not None: m["pbrMetallicRoughness"]["baseColorTexture"] = {"index": self.texture(color, quality)}
        if normal is not None: m["normalTexture"] = {"index": self.texture(normal, quality)}
        if alpha: m["alphaMode"] = "MASK"; m["alphaCutoff"] = alpha
        if double: m["doubleSided"] = True
        self.j["materials"].append(m); return len(self.j["materials"])-1

    def prim(self, pos, nrm, uv, tris, mat, joints=None, weights=None, color=None, second=None, shapes=()):
        """shapes: how far every point and its normal move, one pair per shape the mesh can take."""
        a = {"POSITION": self.acc(pos.astype(np.float32), "VEC3", 34962, True), "NORMAL": self.acc(nrm.astype(np.float32), "VEC3", 34962), "TEXCOORD_0": self.acc(uv.astype(np.float32), "VEC2", 34962)}
        if color is not None: a["COLOR_0"] = self.acc(color.astype(np.float32), "VEC4", 34962)
        if second is not None: a["TEXCOORD_1"] = self.acc(second.astype(np.float32), "VEC2", 34962)
        if joints is not None: a["JOINTS_0"] = self.acc(joints.astype(np.uint16), "VEC4", 34962); a["WEIGHTS_0"] = self.acc(weights.astype(np.float32), "VEC4", 34962)
        p = {"attributes": a, "indices": self.acc(tris.reshape(-1).astype(np.uint16 if len(pos) < 65535 else np.uint32), "SCALAR", 34963), "material": mat}
        if len(shapes): p["targets"] = [{"POSITION": self.acc(d.astype(np.float32), "VEC3", 34962, True), **({"NORMAL": self.acc(m.astype(np.float32), "VEC3", 34962)} if m.any() else {})} for d, m in shapes]
        return p

    def mesh(self, name, prims, shapes=(), **node):
        self.j["meshes"].append({"name": name, "primitives": prims, **({"weights": [0.]*len(shapes), "extras": {"targetNames": list(shapes)}} if len(shapes) else {})}); return self.node(name, mesh=len(self.j["meshes"])-1, **node)

    def node(self, name, root=True, **kw):
        self.j["nodes"].append({"name": name, **kw}); i = len(self.j["nodes"])-1
        if root: self.j["scenes"][0]["nodes"].append(i)
        return i

    def save(self, path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        while len(self.bin) % 4: self.bin.append(0)
        self.j["buffers"][0]["byteLength"] = len(self.bin); js = json.dumps(self.j, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 28+len(js)+len(self.bin))); f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js); f.write(struct.pack("<II", len(self.bin), 0x004E4942)); f.write(self.bin)
        print(f"{path}: {os.path.getsize(path)/1e6:.1f} MB, {len(self.j['meshes'])} meshes")


def normals(pos, tris):
    n = np.zeros_like(pos); f = np.cross(pos[tris[:, 1]]-pos[tris[:, 0]], pos[tris[:, 2]]-pos[tris[:, 0]])
    for k in range(3): np.add.at(n, tris[:, k], f)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
