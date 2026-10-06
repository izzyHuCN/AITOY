# -*- coding: utf-8 -*-
# 离线跑第 16 项的验收脚本：假日志（只喂"产品档那一行 + 四个触点的触摸/播放行"，
# 其它条目照旧"未观察到"）—— 目的是证明 A1b/A3 的判据真的来自产品档，而不是写死 hand/foot。
# 不碰串口（-BootLog/-ActionLog + -DeviceId 显式给 MAC），不碰 DB（-SkipDocker），
# 验收记录写到 _tmp 下（-OutDir），不会污染 christmas-assets 里的真记录。
import os, subprocess
D = r'C:\AITOY\_tmp\_dry_verify'
os.makedirs(D, exist_ok=True)

boot = """I (1200) doll_voice: voice pack: 16/16 clips present
I (1201) doll_voice: voice pack: 3 bgm track(s) present (music pad)
I (1300) esp_spot: touch pads ready (profile): IO3=belly(4) IO9=head(2) IO13=hand(2) IO14=foot(2) bgm=IO7 (threshold 0.05)
I (1301) esp_spot: touch sensitivity: threshold=0.050 milli=50 (sens level 9): 0.050 charge_times=234 sample_period_ms=11ms
I (1302) audio_codec: audio volume: 100 / 100 (codec gain -3.6dB, source default) volume default=100 pin=1
I (1303) esp_spot: motion desense: push_threshold_mg=180 push_min_hold_ms=45 push_gyro_gate_dps=58 shake_threshold_mg=1900 shake_min_peaks=3 shake_cooldown_ms=700 imu_push_cooldown_ms=1200
I (1400) CustomWakeWord: Command: sheng dan xiao xiong, Text: 圣诞小熊, Action: wake
I (1401) OTA server in use: http://192.168.1.50:8002/ota/
"""
b = []
for n, f, cnt in [('hand', 'hand_', 2), ('foot', 'foot_', 2), ('belly', 'belly_', 2), ('head', 'head_', 2)]:
    for k in range(1, cnt + 1):
        b.append("I (2000) esp_spot: touch: %s %d" % (n, k))
        b.append("I (2001) audio: play %s%d.ogg (13066 bytes)" % (f, k))
b += [
 "I (2100) esp_spot: touch: bgm pad",
 "I (2101) bgm bgm_1.ogg requested (track 1/3; the player will stream it)",
 "I (2102) bgm track 1/3",
]
open(os.path.join(D, 'bear.boot.log'), 'w', encoding='utf-8', newline='\r\n').write(boot)
open(os.path.join(D, 'bear.action.log'), 'w', encoding='utf-8', newline='\r\n').write("\n".join(b) + "\n")
print('logs written to', D)

cmd = ['powershell','-NoProfile','-ExecutionPolicy','Bypass','-File', r'C:\AITOY\tools\touch-test-verify.ps1',
       '-Port', 'COM9',
       '-BootLog', os.path.join(D,'bear.boot.log'),
       '-ActionLog', os.path.join(D,'bear.action.log'),
       '-DeviceId', 'd0:cf:13:31:64:f4',
       '-SkipDocker', '-NoReset',
       '-OutDir', D]
r = subprocess.run(cmd, capture_output=True, cwd=r'C:\AITOY')
out = r.stdout.decode('gbk', 'replace')
open(os.path.join(D,'verify.out.txt'), 'w', encoding='utf-8').write(out)
print('exit code:', r.returncode)
import re
for ln in out.splitlines():
    if re.search(r'A1b|A3|A1a|A1d|A0|期望映射|产品档|PASS|FAIL|未观察到|\[串口\]', ln):
        print(ln)
