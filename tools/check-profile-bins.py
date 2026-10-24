# -*- coding: utf-8 -*-
"""逐份产品档固件核对"这一版到底编进去了什么" —— 不需要板子。

    python C:\\AITOY\\tools\\check-profile-bins.py            # 全部产品档 × zh/en
    python C:\\AITOY\\tools\\check-profile-bins.py bear_r33    # 只看一款

每份 bin 按 `tools\\touch-profiles.txt` 那一行逐项验：
  * 真实映射行 `touch pads ready (profile): IO3=x(n) IO9=… IO13=… IO14=…`（功能 + 轮播条数）
  * 档位 `touch sensitivity: threshold=<touch-levels.txt 的文本>` + `sens level <n>`
  * 音乐点：`bgm=none (BGM pad disabled by config)` / `bgm=IO<n>`（hold 另需 `, bgm=hold2s`）
  * 触摸过滤：filter=on 必须能看到 `touch filter: on (`；filter=off 必须看不到
  * 灯环：led=45x12 -> `, led=IO45 x12`；led 缺省 -> 不许出现 `, led=IO`
  * 深睡：sleep=off -> `Deep sleep disabled (CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=0) - test build`；
            写数字 -> `Deep sleep timer enabled, timeout=<n>s`；不写 -> 不查
  * 唤醒语言（读 build[-en]-<tag>\\config\\sdkconfig.h）：
            zh -> `#define CONFIG_SR_MN_CN_MULTINET7_QUANT 1` + `#define CONFIG_SR_MN_EN_NONE 1`
            en -> `#define CONFIG_SR_MN_EN_MULTINET7_QUANT 1` + `#define CONFIG_SR_MN_CN_NONE 1`

默认要求所有目标存在；缺失即失败。--allow-missing仅供源码阶段，不用于发布。退出码：0 = 全部目标匹配；1 = 有 FAIL。
"""
import argparse
import io
import os
import re
import sys

ROOT = r"C:\AITOY"
XZ = os.path.join(ROOT, "esp-spot", "example", "xiaozhi_wakeword_up")
PROFILES = os.path.join(ROOT, "tools", "touch-profiles.txt")
LEVELS = os.path.join(ROOT, "tools", "touch-levels.txt")
PADS = ("io3", "io9", "io13", "io14")
PIN = ("IO3", "IO9", "IO13", "IO14")
CLIP_COUNT = {"belly": 4, "hand": 2, "foot": 2, "head": 2, "nose": 2, "hat": 1, "neck": 1, "off": 0,
              "default": 0}


def read_rows(path, skip_header_first_col):
    rows = []
    with io.open(path, "r", encoding="utf-8") as fh:
        for raw in fh:
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            c = [x.strip() for x in line.split("|")]
            if c[0] == skip_header_first_col:
                continue
            rows.append(c)
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tag", nargs="?")
    parser.add_argument("--allow-missing", action="store_true", help="source-stage checks only; not a release pass")
    args = parser.parse_args()
    only = args.tag
    prof_rows = read_rows(PROFILES, "product_tag")
    lv = {c[1]: c for c in read_rows(LEVELS, "menuid") if len(c) > 6}

    n_ok = n_fail = n_skip = 0
    fails = []
    for c in prof_rows:
        tag, role, rlang, ltag = c[0], c[1], c[2], c[3]
        pads = {PADS[i]: c[4 + i] for i in range(4)}
        bgm = c[9] if len(c) > 9 and c[9] else "on"
        filt = c[10] if len(c) > 10 and c[10] else "off"
        led = c[11] if len(c) > 11 else ""
        sleep = c[12] if len(c) > 12 else ""
        if only and tag != only:
            continue
        if ltag not in lv:
            fails.append("%s：档位 %s 不在 touch-levels.txt 里" % (tag, ltag))
            n_fail += 1
            continue
        thresh, sens = lv[ltag][2], lv[ltag][4]

        for lang in ("zh", "en"):
            build = "build-%s" % tag if lang == "zh" else "build-en-%s" % tag
            bdir = os.path.join(XZ, build)
            binp = os.path.join(bdir, "xiaozhi.bin")
            hpath = os.path.join(bdir, "config", "sdkconfig.h")
            label = "%s/%s" % (tag, lang)
            if not os.path.exists(binp):
                if args.allow_missing:
                    n_skip += 1
                    print("  [SKIP] %-24s 没编过（%s）" % (label, build))
                else:
                    n_fail += 1
                    fails.append(label)
                    print("  [FAIL] %-24s 缺发布固件（%s）" % (label, build))
                continue
            data = open(binp, "rb").read()
            text = data.decode("latin-1")          # 只做子串查找，不解码语义
            bad = []
            for marker in ("local arbitration revision=3:", "touch fault guard enabled:", "latest-request"):
                if marker not in text: bad.append("缺少已验收标记 " + marker)
            if "MICPROBE" in text or "MIC_TEST:" in text: bad.append("混入诊断固件")

            want_pads = " ".join("%s=%s(%d)" % (PIN[i], pads[PADS[i]], CLIP_COUNT.get(pads[PADS[i]], 0))
                                 for i in range(4))
            want_line = "touch pads ready (profile): " + want_pads
            if want_line not in text:
                m = re.search(r"touch pads ready \(profile\): [^\x00\r\n]*", text)
                bad.append("映射行不对：期望「%s」，bin 里是「%s」" % (want_line, m.group(0) if m else "<没有这行>"))

            if ("touch sensitivity: threshold=%s" % thresh) not in text:
                bad.append("阈值不对：期望 threshold=%s" % thresh)
            if ("sens level %s" % sens) not in text:
                bad.append("档位号不对：期望 sens level %s" % sens)

            has_off = "bgm=none (BGM pad disabled by config)" in text
            m = re.search(r"bgm=IO(\d+)", text)
            has_hold = ", bgm=hold1s" in text
            if bgm == "off":
                if not has_off:
                    bad.append("bgm=off 但 bin 里没有 bgm=none 那行")
            else:
                if not m:
                    bad.append("bgm=%s 但 bin 里没有 bgm=IO<n>" % bgm)
                if bgm == "hold" and not has_hold:
                    bad.append("bgm=hold 但 bin 里没有 \", bgm=hold2s\"")
                if bgm != "hold" and has_hold:
                    bad.append("bgm=%s 但 bin 里有 \", bgm=hold2s\"" % bgm)

            has_filt = "touch filter: on (" in text
            if filt == "on" and not has_filt:
                bad.append("filter=on 但 bin 里没有 touch filter: on (")
            if filt != "on" and has_filt:
                bad.append("filter=%s 但 bin 里有 touch filter: on (" % filt)

            mled = re.search(r", led=IO(\d+) x(\d+)", text)
            if led:
                want_led = re.search(r"^(\d+)x(\d+)$", led)
                if not want_led:
                    bad.append("led 列写法不认识：%s" % led)
                elif not mled or mled.group(1) != want_led.group(1) or mled.group(2) != want_led.group(2):
                    bad.append("led 串不对：期望 , led=IO%s x%s，bin 里是 %s"
                               % (want_led.group(1), want_led.group(2), mled.group(0) if mled else "<没有>"))
            elif mled:
                bad.append("led 缺省（板载单颗）但 bin 里有 %s" % mled.group(0))

            if sleep:
                if sleep == "off":
                    if "Deep sleep disabled (CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=0) - test build" not in text:
                        bad.append("sleep=off 但 bin 里没有 Deep sleep disabled 那行")
                else:
                    if ("Deep sleep timer enabled, timeout=%ss" % sleep) not in text:
                        bad.append("sleep=%s 但 bin 里没有 timeout=%ss 那行" % (sleep, sleep))

            if os.path.exists(hpath):
                h = io.open(hpath, "r", encoding="utf-8", errors="replace").read()
                if lang == "en":
                    if "#define CONFIG_SR_MN_EN_MULTINET7_QUANT 1" not in h:
                        bad.append("英文档但 sdkconfig.h 里没有 CONFIG_SR_MN_EN_MULTINET7_QUANT 1")
                    if "#define CONFIG_SR_MN_CN_NONE 1" not in h:
                        bad.append("英文档但 sdkconfig.h 里没有 CONFIG_SR_MN_CN_NONE 1")
                else:
                    if "#define CONFIG_SR_MN_CN_MULTINET7_QUANT 1" not in h:
                        bad.append("中文档但 sdkconfig.h 里没有 CONFIG_SR_MN_CN_MULTINET7_QUANT 1")
                    if "#define CONFIG_SR_MN_EN_NONE 1" not in h:
                        bad.append("中文档但 sdkconfig.h 里没有 CONFIG_SR_MN_EN_NONE 1")
            else:
                bad.append("找不到 %s" % hpath)

            if bad:
                n_fail += 1
                print("  [FAIL] %-24s %d 项：%s" % (label, len(bad), "；".join(bad)))
                fails.append(label)
            else:
                n_ok += 1
                print("  [ OK ] %-24s %s | %s | bgm=%s filter=%s led=%s sleep=%s"
                      % (label, want_pads, thresh, bgm, filt, led or "(缺省)", sleep or "(缺省)"))

    print("")
    print("OK=%d  FAIL=%d  SKIP(没编过)=%d" % (n_ok, n_fail, n_skip))
    if n_fail:
        print("失败清单：" + ", ".join(fails))
    return 1 if n_fail else 0


if __name__ == "__main__":
    sys.exit(main())
