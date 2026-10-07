#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""往 ESP-Spot测试菜单.bat 加第 19 项（灵敏度口径门禁）。

菜单是 GBK + CRLF 的 .bat，直接用 Python 改字节最稳：
  1. 按 GBK 解码全文，断言恰好命中 1 处帮助行、1 处分发行
  2. 在命中行之后插入新行，其余一行不动
  3. 用 GBK + CRLF 写回，回读复核（行数 / LF-solo / 新行存在）
幂等：已经加过就打印「已存在」直接退出，不改文件。
"""
import sys

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

MENU = r"C:\AITOY\ESP-Spot测试菜单.bat"

HELP_ANCHOR = 'echo   18. 打断优先级验收'
HELP_NEW = ('echo   19. 灵敏度口径门禁            '
            '（只读核对：四个触点 v1b 0.050 / BGM 0.080 / 唤醒 0.18 / 上行 36dB / 云端 VAD；不插板也能跑）')

DISP_ANCHOR = 'if "%choice%"=="18"'
DISP_NEW = ('if "%choice%"=="19" start "灵敏度口径门禁" cmd /c '
            '"powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\\check-sensitivity.ps1 '
            '& echo. & pause"')


def main():
    raw = open(MENU, "rb").read()
    text = raw.decode("gbk")
    had_crlf_only = (text.count("\r\n") == text.count("\n"))

    if HELP_NEW in text or '"19"' in text:
        print("[SKIP] 第 19 项已经在了，不动文件")
        print("行数 = %d / 字节 = %d" % (text.count("\r\n") + 1, len(raw)))
        return 0

    lines = text.split("\r\n")
    help_idx = [i for i, ln in enumerate(lines) if ln.startswith(HELP_ANCHOR)]
    disp_idx = [i for i, ln in enumerate(lines) if ln.startswith(DISP_ANCHOR)]
    assert len(help_idx) == 1, "帮助行命中 %d 处（应为 1）" % len(help_idx)
    assert len(disp_idx) == 1, "分发行命中 %d 处（应为 1）" % len(disp_idx)
    assert help_idx[0] < disp_idx[0], "帮助行应在分发行之前"

    lines.insert(disp_idx[0] + 1, DISP_NEW)   # 先插后面的，避免索引偏移
    lines.insert(help_idx[0] + 1, HELP_NEW)

    out = "\r\n".join(lines)
    data = out.encode("gbk")
    open(MENU, "wb").write(data)

    back = open(MENU, "rb").read().decode("gbk")
    print("[OK] 已插入第 19 项")
    print("  字节 : %d -> %d" % (len(raw), len(data)))
    print("  行数 : %d -> %d" % (len(raw.decode("gbk").split("\r\n")), len(out.split("\r\n"))))
    print("  CRLF-only : %s（改前 %s）" % (back.count("\r\n") == back.count("\n"), had_crlf_only))
    print("  LF-solo   : %d" % (back.count("\n") - back.count("\r\n")))
    for ln in back.split("\r\n"):
        if '"19"' in ln or ln.startswith("echo   19."):
            print("  回读: " + ln.strip())
    return 0


if __name__ == "__main__":
    sys.exit(main())
