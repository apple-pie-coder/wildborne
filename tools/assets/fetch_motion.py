#!/usr/bin/env python3
"""Download the motion capture that build_character.py needs, without the whole archive.

100STYLE by Ian Mason, Sebastian Starke and Taku Komura, CC BY 4.0,
https://zenodo.org/records/8127870. The archive has 1.4 GB, so only the wanted
entries are read out of it.

The Carnegie Mellon Motion Capture Database, http://mocap.cs.cmu.edu, free for use "in
research and commercial projects worldwide", in Bruce Hahne's BVH conversion.
"""
import io, os, sys, urllib.request, zipfile
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".cache", "mocap")
URL = "https://zenodo.org/api/records/8127870/files/100STYLE.zip/content"
SIZE = 1468515354
WANTED = ("Neutral/Neutral_ID.bvh", "Crouched/Crouched_FW.bvh", "Crouched/Crouched_ID.bvh")
CMU = "https://raw.githubusercontent.com/una-dinosauria/cmu-mocap/09a07f54f3bbb58797325f009282d0b2048a2871/"
CMU_WANTED = ("READMEFIRST.txt", "data/008/08_03.bvh", "data/009/09_09.bvh", "data/127/127_06.bvh",
    # Work and rest: chopping, picking up, drinking, eating, hammering, swimming, jumping, lying down.
    "data/079/79_01.bvh", "data/079/79_04.bvh", "data/080/80_71.bvh", "data/111/111_18.bvh", "data/080/80_08.bvh", "data/079/79_15.bvh", "data/062/62_07.bvh",
    "data/126/126_03.bvh", "data/016/16_01.bvh", "data/127/127_25.bvh", "data/113/113_08.bvh",
    # Getting out of the way, and standing ready.
    "data/083/83_13.bvh", "data/083/83_16.bvh", "data/083/83_49.bvh", "data/076/76_04.bvh",
    # Three ways to go down.
    "data/140/140_04.bvh", "data/090/90_18.bvh", "data/139/139_16.bvh")

class Remote(io.RawIOBase):
    """A file on a server, read piece by piece."""
    def __init__(self): self.at = 0
    def seekable(self): return True
    def readable(self): return True
    def tell(self): return self.at
    def seek(self, offset, whence=0): self.at = (0, self.at, SIZE)[whence] + offset; return self.at
    def fetch(self, start, end):
        request = urllib.request.Request(URL, headers={"User-Agent": "game-asset-fetcher/1.0", "Range": f"bytes={start}-{end - 1}"})
        with urllib.request.urlopen(request, timeout=50) as reply:
            if reply.status != 206: raise SystemExit("the server does not send parts of files")
            return reply.read()
    def readinto(self, buffer):
        end = min(self.at + len(buffer), SIZE)
        if end <= self.at: return 0
        data = self.fetch(self.at, end); buffer[:len(data)] = data; self.at = end
        return len(data)

def entry(name):
    archive = zipfile.ZipFile(io.BufferedReader(Remote(), 4 << 20))
    found = next(i for i in archive.infolist() if i.filename.endswith(name))
    target = os.path.join(ROOT, os.path.basename(name))
    with open(target, "wb") as file: file.write(archive.read(found))   # zipfile checks the checksum
    return f"{found.filename}: {found.file_size / 1e6:.1f} MB"

def single(name):
    request = urllib.request.Request(CMU + name, headers={"User-Agent": "game-asset-fetcher/1.0"})
    data = urllib.request.urlopen(request, timeout=50).read()
    with open(os.path.join(ROOT, os.path.basename(name)), "wb") as file: file.write(data)
    return f"{name}: {len(data) / 1e6:.1f} MB"

if __name__ == "__main__":
    os.makedirs(ROOT, exist_ok=True)
    if sys.argv[1:] == ["list"]:
        for i in zipfile.ZipFile(io.BufferedReader(Remote(), 1 << 20)).infolist(): print(i.file_size, i.filename)
    else:
        with ThreadPoolExecutor(3) as pool:
            for line in [*pool.map(entry, WANTED), *pool.map(single, CMU_WANTED)]: print(line)
