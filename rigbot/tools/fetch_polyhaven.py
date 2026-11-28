"""Download Poly Haven (CC0) props as 1k glTF into downloads/polyhaven/<id>/, keeping the
relative paths each .gltf expects. Source folder only; tools/process_props.py (Blender) turns
them into small game-ready .glb files. URLs come from the Poly Haven files API.
"""
import json
import os
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "downloads", "polyhaven")
PROPS = ["metal_office_desk", "plastic_monobloc_chair_01", "SchoolChair_01", "wall_clock",
         "Television_01", "utility_box_01", "painted_wooden_cabinet_02"]
UA = {"User-Agent": "rigbot-gamejam/1.0 (Hack Club Haven; CC0 asset fetch)"}


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
        return r.read()


for pid in PROPS:
    files = json.loads(get(f"https://api.polyhaven.com/files/{pid}"))
    entry = files["gltf"]["1k"]["gltf"]
    dest = os.path.join(OUT, pid)
    os.makedirs(dest, exist_ok=True)
    jobs = [(entry["url"], os.path.basename(entry["url"]))]
    for rel, inc in entry.get("include", {}).items():
        jobs.append((inc["url"], rel))
    total = 0
    for url, rel in jobs:
        p = os.path.join(dest, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        if not os.path.exists(p):
            data = get(url)
            open(p, "wb").write(data)
        total += os.path.getsize(p)
    print(f"{pid}: {len(jobs)} files, {total // 1024} KB")
