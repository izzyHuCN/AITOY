# -*- coding: utf-8 -*-
# 回归：santa 档离线跑一遍（假日志用**老两行**测试映射，与真机 santa 板一致），
# 确认我改过的地方对 santa 没有任何行为变化：A1b 仍认老两行、A2 抬头仍是「圣诞老人」。
import os, subprocess, re
D = r'C:\AITOY\_tmp\_dry_verify_santa'
os.makedirs(D, exist_ok=True)
boot = """I (1200) doll_voice: voice pack: 16/16 clips present
I (1201) doll_voice: voice pack: 3 bgm track(s) present (music pad)
I (1300) esp_spot: TOUCH TEST MAPPING (belly pad IO13 -> hand_1/hand_2, neck pad IO14 -> foot_1/foot_2)
I (1301) esp_spot: touch pads ready (test mapping): nose=IO3 hand=IO13 foot=IO14 hat=IO9 bgm=IO7 (threshold 0.05)
I (1302) esp_spot: touch sensitivity: threshold=0.050 milli=50 (sens level 9): 0.050 charge_times=234 sample_period_ms=11ms
I (1303) audio_codec: audio volume: 100 / 100 (codec gain -3.6dB, source default) volume default=100 pin=1
I (1400) CustomWakeWord: Command: sheng dan lao ren, Text: 圣诞老人, Action: wake
I (1401) OTA server in use: http://192.168.0.104:8002/xiaozhi/ota/
"""
b = ["I (2000) esp_spot: touch: nose_1.ogg", "I (2001) audio: play nose_1.ogg (13207 bytes)",
     "I (2002) esp_spot: touch: nose_long.ogg", "I (2003) audio: play nose_long.ogg (9000 bytes)",
     "I (2004) esp_spot: touch: hat_1.ogg", "I (2005) audio: play hat_1.ogg (17114 bytes)",
     "I (2006) esp_spot: touch: hand 1", "I (2007) audio: play hand_1.ogg (13066 bytes)",
     "I (2008) esp_spot: touch: hand 2", "I (2009) audio: play hand_2.ogg (13066 bytes)",
     "I (2010) esp_spot: touch: foot 1", "I (2011) audio: play foot_1.ogg (12000 bytes)",
     "I (2012) esp_spot: touch: foot 2", "I (2013) audio: play foot_2.ogg (12000 bytes)",
     "I (2100) esp_spot: touch: bgm pad",
     "I (2101) bgm bgm_1.ogg requested (track 1/3; the player will stream it)",
     "I (2102) bgm track 1/3"]
open(os.path.join(D,'santa.boot.log'),'w',encoding='utf-8',newline='\r\n').write(boot)
open(os.path.join(D,'santa.action.log'),'w',encoding='utf-8',newline='\r\n').write("\n".join(b)+"\n")
# santa 产品档记录（照第 15 项"回车=santa"会写的那份）
open(os.path.join(D,'santa-profile.txt'),'w',encoding='ascii',newline='\r\n').write(
 "product_tag=santa\nrole=santa\nlang=zh\nlevel_tag=v1b\nio3=nose\nio9=hat\nio13=hand\nio14=foot\n"
 "map=touch pads ready (profile): IO3=nose(2) IO9=hat(1) IO13=hand(2) IO14=foot(2)\n")
cmd = ['powershell','-NoProfile','-ExecutionPolicy','Bypass','-File', r'C:\AITOY\tools\touch-test-verify.ps1',
       '-Port','COM9','-BootLog',os.path.join(D,'santa.boot.log'),'-ActionLog',os.path.join(D,'santa.action.log'),
       '-DeviceId','d0:cf:13:31:64:48','-SkipDocker','-NoReset','-OutDir',D,
       '-ProfileFile', os.path.join(D,'santa-profile.txt')]
r = subprocess.run(cmd, capture_output=True, cwd=r'C:\AITOY')
out = r.stdout.decode('gbk','replace')
open(os.path.join(D,'verify.out.txt'),'w',encoding='utf-8').write(out)
print('exit', r.returncode)
for ln in out.splitlines():
    if re.search(r'\[PASS\]|\[FAIL\]|\[未观察到\]|\[产品档\]|汇总', ln): print(ln)
