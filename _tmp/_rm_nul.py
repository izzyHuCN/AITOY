# -*- coding: utf-8 -*-
# 删掉误建的 C:\AITOY\nul（Windows 保留设备名，必须用 \\?\ 前缀才能当普通文件删）
import os, sys
for p in ["\\\\?\\" + "C:\\AITOY\\nul", "\\\\?\\" + "C:\\AITOY\\NUL"]:
    try:
        os.remove(p)
        print("removed:", p)
    except Exception as e:
        print("failed:", p, e)
print("exists:", os.path.exists("C:\\AITOY\\nul"))
