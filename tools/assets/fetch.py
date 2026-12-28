#!/usr/bin/env python3
"""Download the CC0 source assets listed in sources.json into .cache/src.

Every file is checked against the MD5 published by the Poly Haven API, and a
manifest (URL, size, MD5) is written so the asset register can be audited.
"""
import concurrent.futures as cf, hashlib, json, os, sys, urllib.request
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, ".cache", "src")
UA = {"User-Agent": "game-asset-fetcher/1.0"}
CFG = json.load(open(os.path.join(ROOT, "tools/assets/sources.json")))
RES = CFG["resolution"]

def get(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60).read()

def plan(name, kind):
    d = json.loads(get("https://api.polyhaven.com/files/" + name))
    jobs = []
    if kind == "model":
        g = d["gltf"][RES]["gltf"]
        jobs.append((name + "/" + name + ".gltf", g))
        jobs += [(name + "/" + p, f) for p, f in g.get("include", {}).items()]
    else:
        for key, ext in (("Diffuse", "jpg"), ("nor_gl", "jpg"), ("Rough", "jpg"), ("Displacement", "jpg"), ("AO", "jpg")):
            if key in d:
                jobs.append((f"{name}/{key.lower()}.{ext}", d[key][RES][ext]))
    return jobs

def fetch(job):
    path, f = job
    # The API is remote input: never let a listed name escape the cache folder.
    dst = os.path.abspath(os.path.join(OUT, path))
    if not dst.startswith(OUT + os.sep):
        raise SystemExit("refusing path outside cache: " + path)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    data = open(dst, "rb").read() if os.path.exists(dst) else None
    if data is None or hashlib.md5(data).hexdigest() != f["md5"]:
        data = get(f["url"])
        if hashlib.md5(data).hexdigest() != f["md5"]:
            raise SystemExit("checksum mismatch: " + f["url"])
        open(dst, "wb").write(data)
    return {"path": path, "url": f["url"], "size": f["size"], "md5": f["md5"]}

with cf.ThreadPoolExecutor(8) as pool:
    plans = list(pool.map(lambda a: plan(*a), [(m, "model") for m in CFG["polyhaven_models"]] + [(t, "texture") for t in CFG["polyhaven_textures"]]))
    done = list(pool.map(fetch, [j for p in plans for j in p]))
json.dump(sorted(done, key=lambda x: x["path"]), open(os.path.join(ROOT, "tools/assets/manifest.json"), "w"), indent=1)
print(len(done), "files,", sum(d["size"] for d in done) // 1000000, "MB verified")
