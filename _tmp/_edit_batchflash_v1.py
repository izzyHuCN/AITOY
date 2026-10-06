# -*- coding: utf-8 -*-
"""tools\\batch-flash.ps1：批量烧录台的「固件类型」里补 v1（新主推）与 自定义。
   只加映射 + 更新那句"只能是 ..."的提示；不动任何别的逻辑。"""
import io

P = r"C:\AITOY\tools\batch-flash.ps1"
t = io.open(P, "r", encoding="utf-8-sig", newline="").read()
o = t
def rep(a, b):
    global t
    assert t.count(a) == 1, "anchor x%d: %r" % (t.count(a), a[:70])
    t = t.replace(a, b)

rep('''    # 2026-09-29 下午的主推三档（真机反馈：隔毛绒偏钝 + 摇晃太容易触发）：
    #   base 0.060 / v2 0.035（主推）/ v2s 0.020，都从 build-test-sens.bat 出，
    #   v2/v2s 另带摇晃降敏。档位真源只有一份：tools\\touch-levels.txt
    #   （测试菜单第 15 项选档、第 16 项验收、第 14 项读数共用同一份）。
    "测试灵敏度base" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("base", "flash"); Bin = "build-test-v0\\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.060（基线档）"
    }
    "测试灵敏度v2" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("v2", "flash"); Bin = "build-test-v2\\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.035 + 摇晃降敏（主推）"
    }
    "测试灵敏度v2s" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("v2s", "flash"); Bin = "build-test-v2s\\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.020 + 摇晃降敏（更灵）"
    }
''',
'''    # 2026-09-29 的档（真机反馈：隔毛绒偏钝 + 摇晃太容易触发 -> 后来又说 v2/v2s 调得太猛）：
    #   v1 0.050（晚：主推，每项只动一小步）/ base 0.060 / v2 0.035 / v2s 0.020，
    #   都从 build-test-sens.bat 出；v1 轻微降敏、v2/v2s 成倍降敏。
    #   档位真源只有一份：tools\\touch-levels.txt
    #   （测试菜单第 15 项选档、第 16 项验收、第 14 项读数共用同一份）。
    #   自定义阈值请用测试菜单第 15 项 -> 4（要当场填数、要生成 sdkconfig），
    #   本表不提供 —— 计划表里没法写那个数。
    "测试灵敏度v1" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("v1", "flash"); Bin = "build-test-v1\\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.050 + 摇晃轻微降敏（本次主推）"
    }
    "测试灵敏度base" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("base", "flash"); Bin = "build-test-v0\\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.060（基线档）"
    }
    "测试灵敏度v2" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("v2", "flash"); Bin = "build-test-v2\\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.035 + 摇晃降敏（上次那个，偏猛）"
    }
    "测试灵敏度v2s" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("v2s", "flash"); Bin = "build-test-v2s\\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.020 + 摇晃降敏（更灵）"
    }
''')

rep('（只能是 生产中文 / 生产英文 / 测试触摸 / 测试灵敏度base / 测试灵敏度v2 / 测试灵敏度v2s / 测试灵敏度2 / 测试灵敏度3 / 测试灵敏度4）',
    '（只能是 生产中文 / 生产英文 / 测试触摸 / 测试灵敏度v1 / 测试灵敏度base / 测试灵敏度v2 / 测试灵敏度v2s / 测试灵敏度2 / 测试灵敏度3 / 测试灵敏度4）')

assert t != o
io.open(P, "w", encoding="utf-8-sig", newline="").write(t)
b = io.open(P, "rb").read()
print("[ok] batch-flash.ps1；bom", b[:3] == b"\xef\xbb\xbf", "crlf", b.count(b"\r\n"), "lf", b.count(b"\n"))
