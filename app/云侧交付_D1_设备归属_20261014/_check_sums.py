#!/usr/bin/env python3
"""校验 SHA256SUMS.txt 与磁盘一致（D1 云侧候选包自检，只读）。"""
import hashlib, os, sys

here = os.path.dirname(os.path.abspath(__file__))
sums = os.path.join(here, "SHA256SUMS.txt")
if not os.path.isfile(sums):
    print("CHECK_SUMS FAIL reason=SHA256SUMS.txt missing")
    sys.exit(1)

def sha256(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()

ok = bad = 0
missing = []
with open(sums, "r", encoding="utf-8") as f:
    for line in f:
        line = line.rstrip("\n")
        if not line.strip() or line.startswith("#"):
            continue
        want, _, rel = line.partition("  ")
        p = os.path.join(here, rel)
        if not os.path.isfile(p):
            missing.append(rel); bad += 1; continue
        got = sha256(p)
        if got == want:
            ok += 1
        else:
            bad += 1
            print("MISMATCH %s want=%s got=%s" % (rel, want, got))
for rel in missing:
    print("MISSING  %s" % rel)
print("CHECK_SUMS %s files=%d bad=%d" % ("PASS" if bad == 0 else "FAIL", ok + bad, bad))
sys.exit(0 if bad == 0 else 1)
