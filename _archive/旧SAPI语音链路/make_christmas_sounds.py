#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
ESP-Spot 圣诞音效合成器（纯标准库，无需 numpy，无外部命令调用）

只做一件事：把两个音效渲染成 .wav（48kHz / 单声道 / 16bit），
再由同目录的 make-ogg.bat 调用 ffmpeg 转成固件用的 Opus-in-OGG
（48kHz 单声道、60ms 帧 —— 与仓库内 main/assets/common/*.ogg 同规格）。

    popup    唤醒词命中时播放（原为 0.49s 提示音）→ 雪橇铃两音上行
    success  开机联网就绪时播放（原为 1.03s 提示音）→ 《铃儿响叮当》动机

《铃儿响叮当》(Jingle Bells, 1857) 旋律属公有领域，此处用合成音色演奏。

用法：
    python make_christmas_sounds.py      # 输出到 ./wav
    make-ogg.bat                         # ./wav/*.wav -> ./ogg/*.ogg
"""

import math
import os
import struct
import sys
import wave

SR = 48000          # 采样率，与固件内既有 common/*.ogg 一致
BITS = 16
MAXV = 32767


# --------------------------------------------------------------------------
# 基础音色
# --------------------------------------------------------------------------
def note_freq(name):
    """音名 -> 频率，例如 'E5' / 'C#4'。A4 = 440Hz，十二平均律。"""
    if len(name) < 2:
        raise ValueError("bad note: %s" % name)
    octave = int(name[-1])
    pitch = name[:-1]
    semis = {'C': 0, 'C#': 1, 'D': 2, 'D#': 3, 'E': 4, 'F': 5, 'F#': 6,
             'G': 7, 'G#': 8, 'A': 9, 'A#': 10, 'B': 11}
    n = semis[pitch] + (octave - 4) * 12 - 9   # 相对 A4 的半音数
    return 440.0 * (2.0 ** (n / 12.0))


# 八音盒/钟琴音色：基频 + 几个（略带非谐的）分音，指数衰减
PARTIALS = [
    (1.00, 1.00, 0.42),   # (频率倍数, 振幅, 衰减时间常数 s)
    (2.00, 0.45, 0.30),
    (3.01, 0.22, 0.22),
    (4.16, 0.12, 0.16),
    (5.43, 0.06, 0.12),
]


def render_note(buf, start_s, freq, dur_s, gain=1.0, attack_s=0.004, tail_s=0.25):
    """把一个钟琴音色的音符叠加到缓冲区（buf 为 float 列表，范围约 -1..1）。"""
    i0 = int(start_s * SR)
    n = int((dur_s + tail_s) * SR)
    a = max(1, int(attack_s * SR))
    for i in range(n):
        idx = i0 + i
        if idx >= len(buf):
            break
        t = i / float(SR)
        env = math.exp(-t / 0.42) * (1.0 - math.exp(-t / 0.030))   # 快起 + 指数衰减
        if i < a:
            env *= i / float(a)
        v = 0.0
        for mult, amp, tau in PARTIALS:
            v += amp * math.exp(-t / tau) * math.sin(2 * math.pi * freq * mult * t)
        buf[idx] += gain * env * v * 0.30


def render_sleigh_bell(buf, start_s, dur_s=0.16, gain=0.5, seed=12345):
    """
    雪橇铃（jingle bell）层：高频噪声脉冲串。
    用固定种子的线性同余发生器生成噪声，不依赖 random 模块。
    """
    i0 = int(start_s * SR)
    n = int(dur_s * SR)
    state = seed
    hp = 0.0          # 一阶高通状态
    prev = 0.0
    for i in range(n):
        idx = i0 + i
        if idx >= len(buf):
            break
        state = (1103515245 * state + 12345) & 0x7FFFFFFF
        noise = (state / float(0x3FFFFFFF)) - 1.0
        hp = 0.92 * (hp + noise - prev)          # 只留高频“叮”的颗粒感
        prev = noise
        env = math.exp(-(i / float(SR)) / 0.055)
        grain = 0.75 + 0.25 * math.sin(2 * math.pi * 90.0 * (i / float(SR)))
        buf[idx] += gain * env * grain * hp * 0.35


def new_buf(dur_s):
    return [0.0] * int(dur_s * SR)


def normalize(buf, peak=0.89):
    mx = 0.0
    for v in buf:
        if abs(v) > mx:
            mx = abs(v)
    if mx < 1e-9:
        return buf
    k = peak / mx
    return [v * k for v in buf]


def normalize_rms(buf, target_rms, peak_limit=0.95):
    """
    按目标 RMS 对齐响度（与原版 common/*.ogg 持平，避免唤醒音比原厂响一截），
    同时保证峰值不超 peak_limit，避免削波。
    """
    acc = 0.0
    mx = 0.0
    for v in buf:
        acc += v * v
        if abs(v) > mx:
            mx = abs(v)
    if not buf or acc < 1e-12:
        return buf
    rms = math.sqrt(acc / len(buf))
    k = target_rms / rms
    if mx * k > peak_limit:
        k = peak_limit / mx
    return [v * k for v in buf]


def fade_out(buf, ms=30):
    n = int(ms / 1000.0 * SR)
    if n <= 0 or n > len(buf):
        return buf
    for i in range(n):
        buf[len(buf) - n + i] *= (1.0 - i / float(n))
    return buf


def write_wav(path, buf):
    with wave.open(path, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(BITS // 8)
        w.setframerate(SR)
        frames = bytearray()
        for v in buf:
            s = int(max(-1.0, min(1.0, v)) * MAXV)
            frames += struct.pack('<h', s)
        w.writeframes(bytes(frames))


# --------------------------------------------------------------------------
# 两个音效
# --------------------------------------------------------------------------
# 响度基准（与原版 common/*.ogg 实测持平，见 verify 脚本的响度对比）
POPUP_RMS = 0.135     # 原版 popup.ogg   : rms 0.131 (-17.7 dBFS)
SUCCESS_RMS = 0.115   # 原版 success.ogg : rms 0.108 (-19.3 dBFS)


def make_popup():
    """唤醒提示音：两音上行 + 雪橇铃，约 0.56s（原版 0.49s，长度量级一致）。"""
    buf = new_buf(0.56)
    render_sleigh_bell(buf, 0.000, 0.20, gain=0.65)
    render_note(buf, 0.000, note_freq('B5'), 0.16, gain=0.95)
    render_note(buf, 0.135, note_freq('E6'), 0.22, gain=1.00)
    render_sleigh_bell(buf, 0.150, 0.18, gain=0.40, seed=777)
    return fade_out(normalize_rms(normalize(buf, 0.92), POPUP_RMS))


def make_success():
    """
    开机就绪提示音：《铃儿响叮当》动机
        E E E | E E E | E G C D E
    每拍 0.115s，整段约 1.7s（原版 1.03s）。
    """
    beat = 0.115
    E5 = note_freq('E5')
    G5 = note_freq('G5')
    C5 = note_freq('C5')
    D5 = note_freq('D5')
    buf = new_buf(2.0)
    seq = [
        # (起始拍, 频率, 时值(拍))
        (0.0, E5, 1.0), (1.0, E5, 1.0), (2.0, E5, 2.0),
        (4.0, E5, 1.0), (5.0, E5, 1.0), (6.0, E5, 2.0),
        (8.0, E5, 1.0), (9.0, G5, 1.0), (10.0, C5, 1.5),
        (11.5, D5, 0.5), (12.0, E5, 3.0),
    ]
    for start_beat, freq, beats in seq:
        t0 = start_beat * beat
        render_note(buf, t0, freq, max(0.06, beats * beat), gain=1.0)
        render_sleigh_bell(buf, t0, 0.10, gain=0.30, seed=100 + int(start_beat))
    # 末尾补一个高八度 E，收得干净（17 拍处仍有 D5 余韵，属正常的音尾叠加）
    render_note(buf, 12.0 * beat, note_freq('E6'), 0.30, gain=0.55)
    return fade_out(normalize_rms(normalize(buf, 0.92), SUCCESS_RMS))


# --------------------------------------------------------------------------
def main():
    here = os.path.dirname(os.path.abspath(__file__))
    wav_dir = os.path.join(here, 'wav')
    if not os.path.isdir(wav_dir):
        os.makedirs(wav_dir)

    for name, buf in [('popup', make_popup()), ('success', make_success())]:
        wav_path = os.path.join(wav_dir, name + '.wav')
        write_wav(wav_path, buf)
        print('WAV  %-8s %.2fs  %d bytes' % (name, len(buf) / float(SR),
                                             os.path.getsize(wav_path)))
    print('done -> %s' % wav_dir)
    print('next: run make-ogg.bat to convert to Opus-in-OGG')
    return 0


if __name__ == '__main__':
    sys.exit(main())
