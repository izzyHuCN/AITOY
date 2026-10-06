# -*- coding: utf-8 -*-
"""0x2321CF 那个字节是什么？拿几个候选"派生函数"去撞 old/new 两版的值。

结构（实测）：镜像尾部 = [若干 0x00 填充][1 字节 X][32 字节 sha256(前面全部)]
    old: X=0x73   new: X=0x1F
若某个候选函数同时命中两版，X 就是派生值（随 app_desc 时间戳变），不是代码差异。
"""
import binascii
import functools
import zlib

old = open(r"C:\AITOY\_tmp\_baseline_bins\santa.bin", "rb").read()
new = open(r"C:\AITOY\esp-spot\example\xiaozhi_wakeword_up\build-santa\xiaozhi.bin", "rb").read()

for name, b in (("old", old), ("new", new)):
    cut = len(b) - 33
    X = b[cut]
    cands = {}
    cands["xor_bytes_prefix"] = functools.reduce(lambda a, c: a ^ c, b[:cut], 0)
    cands["xor_bytes_after_hdr"] = functools.reduce(lambda a, c: a ^ c, b[24:cut], 0)
    cands["sum_bytes_prefix"] = sum(b[:cut]) & 0xFF
    cands["neg_sum"] = (-sum(b[:cut])) & 0xFF
    # xor of 32-bit little-endian words
    w = 0
    for i in range(0, cut - 3, 4):
        w ^= int.from_bytes(b[i:i+4], "little")
    cands["xor_words_prefix"] = w & 0xFF
    cands["crc32_low"] = zlib.crc32(b[:cut]) & 0xFF
    cands["crc32_mix"] = (zlib.crc32(b[:cut]) ^ 0xFFFFFFFF) & 0xFF
    hit = [k for k, v in cands.items() if v == X]
    print("%s X=0x%02X  hits=%s" % (name, X, hit))
    for k, v in cands.items():
        print("     %-20s 0x%02X" % (k, v))
