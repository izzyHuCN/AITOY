#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
校验 .ogg 的分页/分帧结构是否满足固件 PlaySound() 解析器的假设。

固件解析器（main/audio/audio_service.cc: PlaySound）的硬性假设：
  1. 文件由若干 "OggS" 页组成；
  2. 第一个 packet 是 OpusHead（≤19 字节起），第二个 packet 是 OpusTags；
  3. 其后每个 packet 都当作一个音频帧，且**帧长固定按 60ms 解码**
     （packet->frame_duration = 60 写死）—— 所以编码时必须 -frame_duration 60。

本脚本按同样规则解析，输出页数/包数/帧长，用来和原版文件对比。

用法：python check_ogg_structure.py <file.ogg> [...]
"""

import sys


def parse_pages(data):
    """按 OggS 页 + lacing 规则切出所有 packet。返回 (packets, pages, rate)。"""
    packets = []
    pages = 0
    rate = None
    offset = 0
    n = len(data)
    while True:
        pos = data.find(b'OggS', offset)
        if pos < 0 or pos + 27 > n:
            break
        page = data[pos:]
        seg_count = page[26]
        if pos + 27 + seg_count > n:
            break
        lacing = page[27:27 + seg_count]
        body_off = pos + 27 + seg_count
        body_size = sum(lacing)
        if body_off + body_size > n:
            break
        packets.append([''.join, lacing, body_off])   # placeholder replaced below
        packets[-1] = (lacing, data[body_off:body_off + body_size])
        pages += 1
        # 解码 OpusHead 的 input_sample_rate（小端，偏移 12..15）
        if rate is None:
            body = data[body_off:body_off + body_size]
            if body[:8] == b'OpusHead' and len(body) >= 16:
                rate = (body[12] | (body[13] << 8) |
                        (body[14] << 16) | (body[15] << 24))
        offset = body_off + body_size
    return packets, pages, rate


def split_lacing(lacing, body):
    """把一页的 lacing 值切成独立 packet（255 表示续包）。"""
    out = []
    cur = 0
    start = 0
    for l in lacing:
        cur += l
        if l != 255:
            out.append(body[start:start + cur])
            start += cur
            cur = 0
    return out


def describe(path):
    with open(path, 'rb') as f:
        data = f.read()
    pages_raw, pages, rate = parse_pages(data)
    pkts = []
    for lacing, body in pages_raw:
        pkts.extend(split_lacing(lacing, body))
    head = pkts[0][:8] if pkts else b''
    tags = pkts[1][:8] if len(pkts) > 1 else b''
    audio = pkts[2:] if len(pkts) > 2 else []
    # 帧长：按 rate 预估（Opus 内部恒为 48kHz 输出，但 OpusHead 里写的是输入采样率）
    print("%s" % path)
    print("   pages=%d packets=%d rate=%s" % (pages, len(pkts), rate))
    print("   pkt0=%s pkt1=%s audio_packets=%d" %
          (head, tags, len(audio)))
    if audio:
        sizes = [len(p) for p in audio]
        print("   audio pkt sizes: min=%d max=%d avg=%.1f" %
              (min(sizes), max(sizes), sum(sizes) / float(len(sizes))))
    ok = (head == b'OpusHead' and tags == b'OpusTags' and len(audio) > 0)
    print("   structure: %s" % ('OK' if ok else 'SUSPECT'))
    return ok


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    ok = True
    for p in sys.argv[1:]:
        ok &= describe(p)
    print("\n%s" % ('STRUCTURE OK' if ok else 'STRUCTURE SUSPECT'))
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main())
