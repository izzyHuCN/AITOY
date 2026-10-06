import hashlib, os, json, time
XZ = r"C:\AITOY\esp-spot\example\xiaozhi_wakeword_up"
BUILDS = ["build","build-en","build-console","build-console-en","build-test",
          "build-test-v0","build-test-v2","build-test-v2s","build-test-s2","build-test-s3","build-test-s4"]
out = {}
for b in BUILDS:
    p = os.path.join(XZ, b, "xiaozhi.bin")
    if os.path.exists(p):
        st = os.stat(p)
        out[b] = {"size": st.st_size, "mtime": time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(st.st_mtime)),
                  "md5": hashlib.md5(open(p,'rb').read()).hexdigest()}
    else:
        out[b] = None
# production sdkconfigs + all sdkconfig variants (mtime+md5)
confs = {}
for f in sorted(os.listdir(XZ)):
    if f.startswith("sdkconfig"):
        p = os.path.join(XZ, f)
        if os.path.isfile(p):
            st = os.stat(p)
            confs[f] = {"size": st.st_size, "mtime": time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(st.st_mtime)),
                        "md5": hashlib.md5(open(p,'rb').read()).hexdigest()}
# scripts
scripts = {}
for f in ["build-test-sens.bat","ESP-Spot测试菜单.bat","tools/touch-levels.txt",
          "tools/check-touch-levels.ps1","tools/touch-test-verify.ps1","build-test.bat"]:
    p = os.path.join(r"C:\AITOY", f.replace("/", os.sep))
    if os.path.exists(p):
        st = os.stat(p)
        scripts[f] = {"size": st.st_size, "mtime": time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(st.st_mtime)),
                      "md5": hashlib.md5(open(p,'rb').read()).hexdigest()}
json.dump({"bins": out, "sdkconfigs": confs, "scripts": scripts},
          open(r"C:\AITOY\_tmp\_snap_v1_before.json","w",encoding="utf-8"), indent=1, ensure_ascii=False)
print("bins:")
for k,v in out.items(): print("  %-18s %s" % (k, v and (str(v['size'])+"  "+v['mtime']+"  "+v['md5'])))
print("sdkconfigs:", len(confs))
for k,v in confs.items(): print("  %-34s %s" % (k, str(v['size'])+"  "+v['mtime']+"  "+v['md5']))
print("scripts:")
for k,v in scripts.items(): print("  %-30s %s" % (k, str(v['size'])+"  "+v['mtime']+"  "+v['md5']))
