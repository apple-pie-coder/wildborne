"""Gives every triangle some width in its picture. Where a face shows a single line or point of a
picture nobody can say which way its grain runs, so its bumps have no direction, and graphics
cards draw such faces white or black. Changes only the picture coordinates of those faces, by
next to nothing, and leaves files alone that have none.

tools/wb py tools/assets/mend_uvs.py [--check] [FILE.glb ...]
"""
import json, struct, sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
KINDS = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
# Share of the picture for each metre of a mended face.
SCALE = .03


def view(data, start, doc, index):
    """An accessor as an array into the file itself."""
    a = doc["accessors"][index]; v = doc["bufferViews"][a["bufferView"]]; kind = KINDS[a["componentType"]]; wide = WIDTH[a["type"]]; size = np.dtype(kind).itemsize*wide; step = v.get("byteStride", size)
    raw = np.ndarray((a["count"], step), np.uint8, data, start+v.get("byteOffset", 0)+a.get("byteOffset", 0)); return np.lib.stride_tricks.as_strided(raw[:, :size], (a["count"], size), (step, 1)), kind, wide


def values(found): raw, kind, wide = found; return np.frombuffer(raw.tobytes(), kind).reshape(-1, wide)


def mended(path, check):
    data = bytearray(path.read_bytes()); length = struct.unpack_from("<I", data, 12)[0]; doc = json.loads(data[20:20+length]); start = 28+length; faces = 0; seen = set()
    for mesh in doc.get("meshes", []):
        for prim in mesh["primitives"]:
            at = prim["attributes"]
            if "TEXCOORD_0" not in at or "NORMAL" not in at or "indices" not in prim or prim.get("mode", 4) != 4 or (at["TEXCOORD_0"], prim["indices"]) in seen: continue
            seen.add((at["TEXCOORD_0"], prim["indices"])); p, n, uv_ = (view(data, start, doc, at[k]) for k in ("POSITION", "NORMAL", "TEXCOORD_0"))
            if uv_[1] is not np.float32: continue
            P, N, U = values(p).astype(float), values(n).astype(float), values(uv_).copy(); T = values(view(data, start, doc, prim["indices"])).reshape(-1, 3).astype(int)
            a, b = P[T[:, 1]]-P[T[:, 0]], P[T[:, 2]]-P[T[:, 0]]; area = np.linalg.norm(np.cross(a, b), axis=1); c, d = U[T[:, 1]]-U[T[:, 0]], U[T[:, 2]]-U[T[:, 0]]; width = np.abs(c[:, 0]*d[:, 1]-c[:, 1]*d[:, 0]).astype(float)
            flat = (area > 1e-9) & (width < area*1e-5); good = np.zeros(len(P), bool); good[T[~flat].ravel()] = True; bad = np.zeros(len(P), bool); bad[T[flat].ravel()] = True; bad &= ~good
            if not bad.any(): continue
            faces += int(flat.sum())
            n_ = N[bad]; n_ = n_/np.maximum(np.linalg.norm(n_, axis=1, keepdims=True), 1e-9); axis = np.where(np.abs(n_[:, 1:2]) < .8, [[0., 1., 0.]], [[1., 0., 0.]]); x = np.cross(axis, n_); x /= np.linalg.norm(x, axis=1, keepdims=True); y = np.cross(n_, x)
            U[bad] += np.column_stack([(P[bad]*x).sum(1), (P[bad]*y).sum(1)]).astype(np.float32)*SCALE
            raw, _, _ = uv_; raw[:] = np.frombuffer(U.tobytes(), np.uint8).reshape(raw.shape)
    if faces and not check: path.write_bytes(data)
    return faces


if __name__ == "__main__":
    check = "--check" in sys.argv; names = [a for a in sys.argv[1:] if not a.startswith("--")]; files = [Path(n) for n in names] or sorted((ROOT/"assets").rglob("*.glb")); total = 0
    for path in files:
        count = mended(path, check); total += count
        if count: print("%6d  %s" % (count, path.relative_to(ROOT) if path.is_absolute() else path))
    print("%d faces without a width in their picture%s" % (total, "" if check or not total else ", mended"))
