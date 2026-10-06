#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
圣诞音效校验器（纯标准库）：确认渲染出来的旋律/音高符合预期。

做法：对每个预期音符所在的时间窗，用 Goertzel 算法测一组候选频率的能量，
取能量最大者 —— 若与预期音名一致，说明音高正确（不需要用耳朵听）。

用法：
    python verify_christmas_sounds.py wav\\popup.wav wav\\success.wav
"""

import math
import sys
import wave


def read_wav_mono(path):
    with wave.open(path, 'rb') as w:
        if w.getnchannels() != 1 or w.getsampwidth() != 2:
            raise ValueError("expect mono 16-bit wav: %s" % path)
        sr = w.getframerate()
        raw = w.readframes(w.getnframes())
    n = len(raw) // 2
    samples = [0] * n
    for i in range(n):
        v = raw[2 * i] | (raw[2 * i + 1] << 8)
        if v >= 0x8000:
            v -= 0x10000
        samples[i] = v / 32768.0
    return sr, samples


def goertzel(samples, sr, freq, i0, n):
    """返回该窗口内 freq 上的能量（Goertzel）。"""
    w = 2.0 * math.pi * freq / sr
    c = 2.0 * math.cos(w)
    s1 = s2 = 0.0
    end = min(len(samples), i0 + n)
    for i in range(i0, end):
        s0 = samples[i] + c * s1 - s2
        s2 = s1
        s1 = s0
    power = s1 * s1 + s2 * s2 - c * s1 * s2
    return power


def rms(samples, i0, n):
    end = min(len(samples), i0 + n)
    if end <= i0:
        return 0.0
    acc = 0.0
    for i in range(i0, end):
        acc += samples[i] * samples[i]
    return math.sqrt(acc / float(end - i0))


NOTES = {
    'C5': 523.25, 'D5': 587.33, 'E5': 659.25, 'G5': 783.99,
    'B5': 987.77, 'E6': 1318.51,
}


def best_note(samples, sr, i0, n, candidates):
    best, best_p = None, -1.0
    for name in candidates:
        p = goertzel(samples, sr, NOTES[name], i0, n)
        if p > best_p:
            best, best_p = name, p
    return best


def check(label, path, expectations):
    sr, samples = read_wav_mono(path)
    print("== %s (%s, %.2fs, %d samples @%dHz)" %
          (label, path, len(samples) / float(sr), len(samples), sr))
    ok = True
    for start_s, expect, cands in expectations:
        i0 = int(start_s * sr)
        n = int(0.09 * sr)
        got = best_note(samples, sr, i0, n, cands)
        level = rms(samples, i0, int(0.15 * sr))
        mark = 'OK ' if got == expect else 'BAD'
        if got != expect:
            ok = False
        print("   %s t=%.2fs expect=%-3s got=%-3s rms=%.3f" %
              (mark, start_s, expect, got, level))
    peak = max(abs(v) for v in samples) if samples else 0.0
    print("   peak=%.3f  %s" % (peak, 'clipping!' if peak > 0.999 else 'no clip'))
    return ok


def main():
    args = sys.argv[1:]
    if len(args) < 1:
        print(__doc__)
        return 2
    all_ok = True

    for path in args:
        low = path.lower()
        if 'popup' in low:
            # 两音上行：0.00s 处 B5（+铃），0.135s 处 E6
            cands = ['B5', 'C5', 'D5', 'E5', 'G5', 'E6']
            all_ok &= check('popup', path,
                            [(0.005, 'B5', cands), (0.145, 'E6', cands)])
        elif 'success' in low:
            # 《铃儿响叮当》动机，beat=0.115s
            beat = 0.115
            cands = ['C5', 'D5', 'E5', 'G5', 'B5', 'E6']
            exp = [(0.0, 'E5'), (1.0, 'E5'), (2.0, 'E5'),
                   (4.0, 'E5'), (5.0, 'E5'), (6.0, 'E5'),
                   (8.0, 'E5'), (9.0, 'G5'), (10.0, 'C5'),
                   (11.5, 'D5'),
                   # 末音 E5 在 12 拍起音，但前一音 D5 的余韵仍响（音尾叠加），
                   # 故取 12.8 拍（D5 已衰减）作为判定窗口。
                   (12.8, 'E5')]
            # E6 与 E5 同窗（收尾高八度），单独校验其存在性
            checks = [(t * beat, n, cands) for t, n in exp]
            all_ok &= check('success', path, checks)
            sr, samples = read_wav_mono(path)
            i0 = int(12.0 * beat * sr)
            p_e6 = goertzel(samples, sr, NOTES['E6'], i0, int(0.09 * sr))
            p_e5 = goertzel(samples, sr, NOTES['E5'], i0, int(0.09 * sr))
            print("   %s t=%.2fs final-octave E6 energy %.0f vs E5 %.0f" %
                  ('OK ' if p_e6 > p_e5 else 'BAD', 12.0 * beat, p_e6, p_e5))
            all_ok &= p_e6 > p_e5
            # 响度对比：不应比原版明显更响
            rms_new = rms(samples, 0, len(samples))
            print("   rms=%.3f (%.1f dBFS)" %
                  (rms_new, 20 * math.log10(rms_new) if rms_new > 0 else -99))
        else:
            print("skip (unknown kind): %s" % path)

    print("\n%s" % ("ALL CHECKS PASSED" if all_ok else "SOME CHECKS FAILED"))
    return 0 if all_ok else 1


if __name__ == '__main__':
    sys.exit(main())
