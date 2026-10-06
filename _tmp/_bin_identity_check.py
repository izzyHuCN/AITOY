# -*- coding: utf-8 -*-
"""逐字节比对：改前基线 bin vs 改后重编 bin。

用法： python _bin_identity_check.py <tag> [baseline_dir]
  tag           = santa / bear_teddy / elf / cookie_r25 / cookie_r25_bgm
  baseline_dir  = 默认 C:\\AITOY\\_tmp\\_baseline_bins

输出：
  - 两个文件的大小与 sha256
  - 所有不同的字节区间
  - 每个字节区间是否落在 esp_app_desc 的"随编译时刻变化"字段里：
        time   [0x70,0x80)  16B
        date   [0x80,0x8C)  12B
        elf sha256 [0xB0,0xD0) 32B   （bin 里 0xAC 起 4 字节保留为 0）
  - 把基线的这三个字段写回新 bin 后，整文件是否逐字节相同（mask 比对）
"""
import hashlib
import os
import sys

XZ = r"C:\AITOY\esp-spot\example\xiaozhi_wakeword_up"
FIXED = [(0x70, 0x80, "app_desc.time"), (0x80, 0x8C, "app_desc.date"), (0xB0, 0xD0, "app_desc.app_elf_sha256")]

def volatile_ranges(length):
    # 末尾 33 字节 = esptool 的镜像校验字节(1B, = 0xEF xor 全部段数据) + 镜像 SHA-256(32B)，
    # 两者都是**派生值**：段 0 里就躺着 app_desc 的编译时间戳与 ELF-SHA256 -> 必变。
    return FIXED + [(length - 33, length, "image_checksum+sha256(derived)")]

def label(lo, hi, length):
    for a, b, n in volatile_ranges(length):
        if a <= lo and hi <= b:
            return n
    return "<outside volatile fields>"

def in_volatile(off):
    return False

def main():
    tag = sys.argv[1]
    base_dir = sys.argv[2] if len(sys.argv) > 2 else r"C:\AITOY\_tmp\_baseline_bins"
    old_p = os.path.join(base_dir, tag + ".bin")
    new_p = os.path.join(XZ, "build-" + tag, "xiaozhi.bin")
    old = open(old_p, "rb").read()
    new = open(new_p, "rb").read()
    print("tag            :", tag)
    print("baseline       :", old_p, len(old), hashlib.sha256(old).hexdigest())
    print("rebuilt        :", new_p, len(new), hashlib.sha256(new).hexdigest())
    if len(old) != len(new):
        print("!! 大小不同 —— 不是同一布局，别下结论")
        return 2
    diffs = [i for i in range(len(old)) if old[i] != new[i]]
    print("diff bytes     :", len(diffs))
    if diffs:
        # group into ranges
        ranges = []
        s = diffs[0]
        p = diffs[0]
        for i in diffs[1:]:
            if i == p + 1:
                p = i
            else:
                ranges.append((s, p + 1))
                s = p = i
        ranges.append((s, p + 1))
        print("diff ranges    :")
        outside = 0
        for a, b in ranges:
            name = label(a, b, len(new))
            if name.startswith("<"):
                outside += (b - a)
            print("   [0x%X,0x%X) %d bytes  -> %s" % (a, b, b - a, name))
        print("outside volatile fields:", outside, "bytes")
    # 验证两个"派生字段"确实只是派生（不是另有玄机）：
    #   1) 末尾 32 字节 = sha256(前面所有字节)
    #   2) app_desc.app_elf_sha256 是 ELF 的 sha256（这里只能验它在两版里都"不像常量"）
    import hashlib as _h
    import struct as _s
    dig_ok_new = _h.sha256(new[:-32]).digest() == new[-32:]
    dig_ok_old = _h.sha256(old[:-32]).digest() == old[-32:]
    print("tail digest   : new image[:-32] sha256 == last32 ?", dig_ok_new, "| baseline ?", dig_ok_old)

    def esp_checksum(b):
        # esptool: 0xEF xor 全部段数据（bin_image.py 的 ESPLoader.checksum）
        off = 24
        x = 0xEF
        for _ in range(b[1]):
            _la, dl = _s.unpack("<II", b[off:off + 8])
            off += 8
            for c in b[off:off + dl]:
                x ^= c
            off += dl
        return x
    print("tail cksum    : 0xEF xor segdata == bin[-33] ?  new %s | baseline %s"
          % (esp_checksum(new) == new[-33], esp_checksum(old) == old[-33]))
    # mask: 把基线的"随编译时刻变化"字段写回新 bin
    norm = bytearray(new)
    for lo, hi, _ in volatile_ranges(len(new)):
        norm[lo:hi] = old[lo:hi]
    same = bytes(norm) == old
    print("masked equal   :", same, "(把基线 time/date/elf-sha256/末尾镜像 sha256 归一化后与基线逐字节相同)" if same else "")
    return 0 if same else 1

if __name__ == "__main__":
    sys.exit(main())
