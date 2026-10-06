# -*- coding: utf-8 -*-
import os, hashlib, io, json, sys
out = {}
targets = []
for d in ["doll-voice", "christmas-assets"]:
    for root, dirs, files in os.walk(d):
        for f in files:
            p = os.path.join(root, f).replace("\\", "/")
            targets.append(p)
targets.append("ESP-Spot测试菜单.bat")
res = {}
for p in targets:
    st = os.stat(p)
    res[p] = {"size": st.st_size, "mtime": round(st.st_mtime, 3)}
# hash key files
h = {}
for p in ["人设最终版.csv", "tools/check-final-personas.ps1", "tools/list-roles.ps1", "批量烧录对账.csv"]:
    with open(p, "rb") as fh:
        h[p] = hashlib.sha256(fh.read()).hexdigest()
io.open("_tmp/_baseline_manifest.json", "w", encoding="utf-8").write(
    json.dumps({"files": res, "hashes": h}, ensure_ascii=False, indent=1, sort_keys=True))
print("files tracked:", len(res))
for k, v in h.items():
    print(k, v)
