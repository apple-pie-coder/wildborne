#!/usr/bin/env python3
"""Download the animal models that build_animals.py starts from. All of them are CC0.

Every file is pinned by its SHA-256, so a changed or damaged one is refused.
Archives are opened here and nowhere else, and nothing in them may leave its folder.
"""
import concurrent.futures, hashlib, io, os, sys, urllib.request, zipfile
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".cache", "src", "animals")
URL = "https://opengameart.org/sites/default/files/"
FILES = {
    "deer1.blend": "729f47b10f29e13d128aa2e0a2a5ba47be40cb6593e1e86ac31e236e93bef003",
    "doe.blend": "577b9e48ce7cee955c6dac1b0a70333eccdfcad3f11eaa1f96a15900b64ca25e",
    "rabbit.blend": "bb6deef1ee91b21380355138374cae87946451ce864502b1af68eb60f4750843",
    "boar_0.blend": "c16625680d056f0402d1be209c41d16a63394aec94b082a63ad32f562e9f2d2d",
    "esox.zip": "dd5e8784046ac792ee70f3c0c461b1fa4e01d132dd046cdc32aeb02ddabdb27d",
    "wolf.zip": "ec20c49aa127b40e532b9ff5c09d8c021779dec7423e3d7b54709232e5a17129",
    "riggedHorse.blend": "9cca670b93a74d50e89263e50d55ab035a6c46aa7d2b21e354bdac6987037f4a",
    "chicken_0.zip": "0e958040fdb855c192903657d8a9da2d95cf17ea23165676bae2ae1454baa284",
    "rooster.zip": "a8c9716b1d1e27df1faa7e83da05fb9e4c5088308116975fbdddfa1785a35917",
}

def unpack(data, folder):
    base = os.path.realpath(folder)
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        for entry in archive.infolist():
            to = os.path.realpath(os.path.join(base, entry.filename))
            if to != base and not to.startswith(base + os.sep): raise SystemExit(f"{entry.filename} points outside its folder")
            if entry.is_dir(): continue
            os.makedirs(os.path.dirname(to), exist_ok=True)
            with open(to, "wb") as out: out.write(archive.read(entry))

def fetch(name):
    """The file itself is kept in downloads/, so that it is loaded only once."""
    kept = os.path.join(ROOT, "downloads", name)
    data = open(kept, "rb").read() if os.path.exists(kept) else b""
    if hashlib.sha256(data).hexdigest() != FILES[name]:
        request = urllib.request.Request(URL + name, headers={"User-Agent": "game-asset-fetcher/1.0"})
        with urllib.request.urlopen(request, timeout=120) as reply: data = reply.read()
        if hashlib.sha256(data).hexdigest() != FILES[name]: raise SystemExit(f"{name} is not the file that was checked")
        with open(kept, "wb") as out: out.write(data)
    if name.endswith(".zip"): unpack(data, os.path.join(ROOT, name[:-4]))
    else:
        with open(os.path.join(ROOT, name), "wb") as out: out.write(data)
    return f"{name}: {len(data) // 1024} KB"

os.makedirs(os.path.join(ROOT, "downloads"), exist_ok=True)
with concurrent.futures.ThreadPoolExecutor(4) as pool:
    for line in pool.map(fetch, FILES): print(line)
