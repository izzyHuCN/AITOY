#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Audit the doll assets packs in <script dir>\\packs and print what the device
will see for each one: the file table, the wake word, the language model and
the detection threshold stored in the pack's index.json.

    python show-pack.py

Read-only. No arguments on purpose: the script only ever looks at the packs
folder next to it, in files that match the pack naming pattern.

Layout, per scripts/build_default_assets.py (pack_assets_simple):
    u32 file count | u32 checksum | u32 body length | table | body
    table row: name[32] | size u32 | offset u32 | width u16 | height u16
    body: for each file, b'\\x5a\\x5a' then the raw file bytes
"""

import io
import json
import os
import re
import struct
import sys

NAME_LEN = 32
ROW_LEN = NAME_LEN + 4 + 4 + 2 + 2
HERE = os.path.dirname(os.path.abspath(__file__))
PACKS_DIR = os.path.join(HERE, "packs")
PACK_RE = re.compile(r"^[a-z0-9_]{1,24}-(zh|en|es)-assets\.bin$")   # 不能漏 0-9：rNN 系列 SKU 的角色名带数字


def read_pack(path):
    with io.open(path, "rb") as fh:
        data = fh.read()
    count, checksum = struct.unpack_from("<II", data, 0)
    body_len = struct.unpack_from("<I", data, 8)[0]
    body_start = 12 + count * ROW_LEN
    files = {}
    for i in range(count):
        base = 12 + i * ROW_LEN
        name = data[base:base + NAME_LEN].split(b"\x00")[0].decode("utf-8", "replace")
        size, offset = struct.unpack_from("<II", data, base + NAME_LEN)
        start = body_start + offset + 2  # skip the 0x5a5a magic
        files[name] = data[start:start + size]
    return {"count": count, "checksum": checksum, "body_len": body_len, "files": files}


def pack_paths():
    root = os.path.realpath(PACKS_DIR)
    if not os.path.isdir(root):
        return []
    out = []
    for name in sorted(os.listdir(root)):
        if not PACK_RE.match(name):
            continue
        path = os.path.realpath(os.path.join(root, name))
        if os.path.dirname(path) == root and os.path.isfile(path):
            out.append(path)
    return out


def main():
    packs = pack_paths()
    if not packs:
        print("no packs found in %s" % PACKS_DIR)
        print("build one with: build-pack.ps1 -Role <role> -Lang <zh|en|es>")
        return 0

    problems = 0
    for path in packs:
        pack = read_pack(path)
        files = pack["files"]
        oggs = sorted(n for n in files if n.endswith(".ogg"))
        print("")
        print("%s" % os.path.basename(path))
        print("  size      : %d bytes" % os.path.getsize(path))
        print("  checksum  : 0x%04X   files: %d   clips: %d" % (pack["checksum"], pack["count"], len(oggs)))

        bad = [n for n in oggs if files[n][:4] != b"OggS"]
        if bad:
            problems += 1
            print("  !! not OggS: %s" % ", ".join(bad))

        raw = files.get("index.json")
        if raw is None:
            problems += 1
            print("  !! index.json missing - the doll would keep its old wake word")
            continue
        try:
            index = json.loads(raw.decode("utf-8"))
        except ValueError:
            problems += 1
            print("  !! index.json is not valid UTF-8 JSON")
            continue
        mn = index.get("multinet_model") or {}
        print("  language  : %s" % mn.get("language"))
        print("  threshold : %s" % mn.get("threshold"))
        for cmd in mn.get("commands", []):
            print("  wake word : '%s' -> display '%s' (%s)" % (cmd.get("command"), cmd.get("text"), cmd.get("action")))
        models = index.get("srmodels")
        if models:
            print("  srmodels  : %s" % ", ".join(models) if isinstance(models, list) else models)

    print("")
    if problems:
        print("%d problem(s) found" % problems)
        return 1
    print("all packs look usable")
    return 0


if __name__ == "__main__":
    sys.exit(main())
