import os, re, shutil, sys
compose = sys.argv[1]; root = sys.argv[2]
modes = sys.argv[3] if len(sys.argv) > 3 else ""
upn = int(sys.argv[4]) if len(sys.argv) > 4 else 0
toks = [t for t in modes.split(",") if t]
mirror = os.path.join(root, "container"); host = os.path.join(root, "opt", "xiaozhi", "patches")
text = open(compose, encoding="utf-8").read(); count = 0
for line in text.splitlines():
    m = re.match(r"\s*-\s+\./patches/([^:]+):(/[^:]+):ro\s*$", line)
    if not m: continue
    name, dest = m.group(1), m.group(2)
    skip = name == "audioRateController.py" and (("sha" in toks and upn == 2) or ("sha2" in toks and upn >= 2))
    if skip:
        print("FAKE_SKIP_MOUNT %s upn=%d modes=%s" % (name, upn, modes)); continue
    src = os.path.join(host, name); dst = mirror + dest
    if not os.path.exists(src): continue
    os.makedirs(os.path.dirname(dst), exist_ok=True); shutil.copyfile(src, dst); count += 1
print("FAKE_MOUNTS_SYNCED %d upn=%d modes=%s" % (count, upn, modes))
