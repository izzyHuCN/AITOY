# -*- coding: utf-8 -*-
# 反向验证：临时破坏 cookie 行 -> 自检必须拦下(exit 1) -> 用后置备份按字节还原 -> 哈希证明一致
import subprocess, hashlib, shutil, os

CSV = "C:/AITOY/人设最终版.csv"
BAK = "C:/AITOY/_tmp/人设最终版.csv.after-append.bak"
CHECKER = ["powershell","-NoProfile","-ExecutionPolicy","Bypass","-File","C:/AITOY/tools/check-final-personas.ps1"]
GOOD_SHA = "5ec00e7bf40fed3f8aa9613fe48c2aa9d3f38038c71e72d8f2613bf717f20b75"

def sha(p): return hashlib.sha256(open(p,"rb").read()).hexdigest()
def run_check():
    r = subprocess.run(CHECKER, capture_output=True)
    return r.returncode, r.stdout.decode("gbk", errors="replace")

cases = [
 ("A 依据记录改成不存在的文件名（任务要求的必做项）",
  u",是,批量烧录对账.csv,2026-10-02,".encode("utf-8"),
  u",是,__revtest-no-such-record__.csv,2026-10-02,".encode("utf-8")),
 ("B 备注里删掉「用户真机确认」（对账表不许单独放行）",
  u"用户真机确认".encode("utf-8"),
  u"真机确认".encode("utf-8")),
 ("C 登记语言 zh 改 en（对账表里查不到对应行）",
  u"cookie_r25,zh,是,".encode("utf-8"),
  u"cookie_r25,en,是,".encode("utf-8")),
]

for label, old, new in cases:
    data = open(CSV,"rb").read()
    assert sha(CSV) == GOOD_SHA, "CSV not in good state before case: " + label
    n = data.count(old)
    print("=" * 72)
    print("CASE", label, "| unique-match:", n)
    if n != 1:
        print("ABORT: expected exactly 1 match"); break
    open(CSV,"wb").write(data.replace(old,new))
    code, out = run_check()
    print("checker exit =", code, "(expect 1)")
    for line in out.splitlines():
        if "[ERR]" in line or "失败" in line or "要么" in line:
            print("   ", line.rstrip())
    shutil.copy2(BAK, CSV)          # 按字节还原
    ok = sha(CSV) == GOOD_SHA
    print("restored, sha256 ==", sha(CSV), "| matches good:", ok)
    assert ok
print("=" * 72)
print("ALL REVERSE TESTS DONE; final sha256 =", sha(CSV))
