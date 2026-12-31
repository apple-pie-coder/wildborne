#!/usr/bin/env python3
"""Download the recorded voices that build_voice.py cuts the survivors' sounds from.

All of them are in the public domain (CC0). Single clips come from Freesound by way of the
collection FSD50K (https://zenodo.org/records/4060432), and two packs from OpenGameArt.
"""
import os, re, shutil, subprocess, urllib.request, zipfile
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".cache", "voices", "raw")
CLIPS = "https://huggingface.co/datasets/Fhrozen/FSD50k/resolve/main/clips/%s/%s.wav"
PACKS = ("https://opengameart.org/sites/default/files/slightscreams.7z", "https://opengameart.org/sites/default/files/RPG%20Voice%20Starter%20Pack.zip")
DEV = {
    # Reitanna, a woman
    "reitanna": (242622, 242623, 252231, 343878, 252225, 252236, 252227, 343920, 252221, 343880, 343986, 252240, 252226, 252239, 252222, 252224, 242690, 242907, 242909, 242697, 220026, 220027),
    # men: qubodup, SoundsForHim, Drkvixn91, Artmasterrich
    "man": (169726, 399626, 399623, 399634, 399621, 399622, 399641, 399642, 399624, 399627, 412854, 317477, 317478, 345459, 345464, 345450)}
EVAL = {"man": (369293, 369295, 369297, 369298, 401333, 401334)}

def get(job):
    url, target = job
    if os.path.exists(target): return f"{os.path.basename(target)}: here already"
    request = urllib.request.Request(url, headers={"User-Agent": "game-asset-fetcher/1.0"})
    try: data = urllib.request.urlopen(request, timeout=60).read()
    except Exception as problem: return f"{url}: {problem}"
    os.makedirs(os.path.dirname(target), exist_ok=True); open(target, "wb").write(data); return f"{os.path.basename(target)}: {len(data)/1e3:.0f} kB"

def unpack():
    """Only sounds, under names of our own, whatever the packs call their folders."""
    packs = os.path.join(ROOT, "packs"); rpg = os.path.join(packs, "rpg"); os.makedirs(rpg, exist_ok=True)
    with zipfile.ZipFile(os.path.join(packs, "RPG%20Voice%20Starter%20Pack.zip")) as pack:
        for entry in pack.infolist():
            found = re.fullmatch(r".*/Type (\d)/((?:attack|damaged|healed|jump)\d)\.wav", entry.filename)
            if found: open(os.path.join(rpg, "Type%s_%s.wav" % found.groups()), "wb").write(pack.read(entry))
    screams = os.path.join(packs, "slightscreams"); tool = shutil.which("7z")
    if not os.path.isdir(screams) and tool: subprocess.run([tool, "e", "-y", "-o"+screams, screams+".7z", "*.flac", "-r"], check=True, stdout=subprocess.DEVNULL)
    if not os.path.isdir(screams): print("Unpack slightscreams.7z into", screams, "- the image wildborne-android has 7z: 7z e -oslightscreams slightscreams.7z '*.flac' -r")

if __name__ == "__main__":
    jobs = [(CLIPS % (part, i), os.path.join(ROOT, who, f"{i}.wav")) for part, table in (("dev", DEV), ("eval", EVAL)) for who, ids in table.items() for i in ids]
    jobs += [(url, os.path.join(ROOT, "packs", os.path.basename(url))) for url in PACKS]
    with ThreadPoolExecutor(8) as pool: print("\n".join(pool.map(get, jobs)))
    unpack()
