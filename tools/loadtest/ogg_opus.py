#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Read Opus packets out of the doll voice packs (Opus-in-OGG, 16 kHz, 60 ms).

The device simulator replays these packets as if a child were speaking, which
is exactly the audio shape the server expects: raw Opus packets, one packet
per binary websocket frame, 60 ms each (16.67 packets per second).

Pure standard library; the Ogg page/packet rules are the same ones the
firmware's decoder and christmas-assets/check_ogg_structure.py assume.
"""

import io
import os
import struct

MAX_SEGMENTS = 255


def parse_ogg_packets(data):
    """Return [packet, ...] for an Ogg stream, skipping OpusHead/OpusTags."""
    packets = []
    offset = 0
    size = len(data)
    while True:
        pos = data.find(b"OggS", offset)
        if pos < 0 or pos + 27 > size:
            break
        seg_count = data[pos + 26]
        if pos + 27 + seg_count > size:
            break
        lacing = data[pos + 27:pos + 27 + seg_count]
        body_start = pos + 27 + seg_count
        body_len = sum(lacing)
        if body_start + body_len > size:
            break

        p = body_start
        current = bytearray()
        for seg in lacing:
            current += data[p:p + seg]
            p += seg
            if seg < MAX_SEGMENTS:          # a short segment ends the packet
                packets.append(bytes(current))
                current = bytearray()
        offset = body_start + body_len

    # drop the two header packets
    if len(packets) >= 2 and packets[0][:8] == b"OpusHead":
        packets = packets[2:]
    return [p for p in packets if len(p) > 0]


def load_pack(role, lang, root=r"C:\AITOY\doll-voice", clip="nose_1.ogg"):
    """Load the Opus packets of one clip from <root>\\<role>\\<lang>\\ogg\\<clip>."""
    if not role.replace("_", "").isalnum() or not lang.isalnum():
        raise ValueError("bad role/lang: %s/%s" % (role, lang))
    path = os.path.join(root, role, lang, "ogg", clip)
    path = os.path.realpath(path)
    root_real = os.path.realpath(root)
    if not path.startswith(root_real + os.sep):
        raise ValueError("clip path escapes the voice-pack root")
    if not os.path.isfile(path):
        raise ValueError("no such clip: %s" % path)
    with io.open(path, "rb") as fh:
        return parse_ogg_packets(fh.read()), path


def list_clips(role, lang, root=r"C:\AITOY\doll-voice"):
    d = os.path.join(os.path.realpath(root), role, lang, "ogg")
    if not os.path.isdir(d):
        return []
    return sorted(f for f in os.listdir(d) if f.endswith(".ogg"))


if __name__ == "__main__":
    # quick self-check: how many packets does each of the sample clips carry
    for role, lang in (("santa", "zh"), ("santa", "en"), ("santa", "es")):
        for clip in ("nose_1.ogg", "wake.ogg"):
            try:
                pk, path = load_pack(role, lang, clip=clip)
                total = sum(len(p) for p in pk)
                print("%-6s %-3s %-10s packets=%3d  bytes=%6d  seconds=%5.2f" % (
                    role, lang, clip, len(pk), total, len(pk) * 0.06))
            except ValueError as exc:
                print("%-6s %-3s %-10s skipped: %s" % (role, lang, clip, exc))
