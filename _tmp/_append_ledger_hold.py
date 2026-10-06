# -*- coding: utf-8 -*-
# 批量烧录对账.csv 追加一行（UTF-8 带 BOM + CRLF，原样保持）
P = r"C:\AITOY\批量烧录对账.csv"
raw = open(P, "rb").read()
assert raw[:3] == b"\xef\xbb\xbf", "expected BOM"
body = raw[3:].decode("utf-8")
assert body.count("\n") == body.count("\r\n"), "expected pure CRLF"

row = (
    "2026-10-03 00:33:44,d0:cf:13:31:63:d4,cookie_r25,zh,"
    "产品档cookie_r25(bgm=hold 长按2秒 + filter=on),OK,OK,OK,"
    "音乐点改长按档（touch-profiles.txt 第 10 列 on→hold，生成器写 CONFIG_ESP_SPOT_BGM_HOLD_MS=2000，开机日志追加 \", bgm=hold2s\"）："
    "短按什么都不做（只记按下时刻 + DEBUG 日志桩），放歌/接管（AbortSpeaking + StopListening + PlayRandomBgm）只挂 BUTTON_LONG_PRESS_START —— "
    "iot_button 要求通道连续 active 满 2000ms（400 个 5ms tick）才发这个事件，短促耦合尖刺结构上触发不了，云端 TTS 期间不会再被 BGM 掐断"
    " ｜ 关键发现（第一版只挂长按不够，见 _tmp\\cookie-hold-static-315s.log）：只挂长按后静止 315 秒仍被触发 7 次，7/7 次都在\"关功放(Set output enable to false)后 2050~2060ms\""
    "= 按下正好发生在空闲 15 秒关功放的电源瞬变那一刻、+2000ms 够长按判定 —— 本板 IO7 浮空（没接实体触点）会被瞬变顶起并连续 active ≥2 秒，"
    "而层 1 消隐（±300ms）按\"事件时刻\"判，2 秒后才报的长按落在窗外"
    " ｜ 补救：长按档按\"按下时刻\"把层 1 重判一遍（esp_spot_board_push.cc:963-975 OnBgmHoldPress：按下时刻与最近一次音频电源切换相距 ≤300ms 即判为瞬变假按下，拒绝 + WARN），"
    "config.h:664 加 #error 守卫（hold 必须同时 filter=on，否则那个时刻戳不存在）"
    " ｜ 复测静止 315 秒（cookie-hold3-static-315s.log，-Reset 后抓）：touch: bgm pad=0 / play bgm_=0 / bgm requested=0 / touch 事件总数=0，"
    "仅 1 条 \"bgm pad long press ignored: press-down -161ms from an audio power switch (transient, not a finger)\"（瞬变假按下被闸下）"
    " ｜ 短按无反应与长按 2 秒放歌是结构性的（注册只挂 BUTTON_LONG_PRESS_START），需人手指验：见 302 行报告的 4 步自验"
    " ｜ 5 档全编过、各 9 条自检全过：santa/bear_teddy/elf/cookie_r25_bgm 掩码后与改前基线逐字节相同（outside-volatile=0，对照 _tmp\\_bin-identity-bgmgold2.txt）"
    " ｜ ELF 符号佐证：只有 cookie_r25 的 elf 有 EspSpot::AddBgmPad/OnBgmShortTap（其余 4 档 0 个）"
    " ｜ 烧录：build-test-profile.bat cookie_r25 flash COM10（保护闸 MAC=d0:cf:13:31:63:d4 ≠ 受保护 64:4c；5 段 Hash of data verified，app 2303776B）"
    " + flash-assets.bat cookie_r25 zh COM10 d0:cf:13:31:63:d4（Hash of data verified、资源包已写入、绑定回读 = ag_cookie_r25_zh）"
    " ｜ 开机实测：touch pads ready (profile): IO3=belly(4) IO9=head(2) IO13=hat(1) IO14=foot(2) bgm=IO7 (threshold 0.05), bgm=hold2s"
    " + touch filter: on (… playing-guard) + voice pack 16/16 clips + 3 bgm track(s)"
    " ｜ 小坑：CONFIG_NEWLIB_NANO_FORMAT=y 下 %lld 印不出来（只剩 \"ldms\"）→ 闸日志改 %d"
    " ｜ 日志=C:\\AITOY\\_tmp\\cookie-hold3-static-315s.log；对照=C:\\AITOY\\_tmp\\_bin-identity-bgmgold2.txt"
)
body = body.rstrip("\r\n") + "\r\n" + row + "\r\n"
open(P, "wb").write(b"\xef\xbb\xbf" + body.encode("utf-8"))
print("OK appended.")
