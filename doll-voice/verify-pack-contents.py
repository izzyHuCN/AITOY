# -*- coding: utf-8 -*-
"""Verify every doll asset pack's CONTENT, not just its size or presence.

    python C:\\AITOY\\doll-voice\\verify-pack-contents.py

Why this exists (2026-10-06): the packs folder was wiped by a cleanup round and
rebuilt from the surviving sources. Rebuilding proved that a pack can be
"present, non-empty and the right size" while still carrying the wrong data -
the assets builder used to decode sdkconfig with the locale codec, so a Chinese
or Spanish wake display landed in index.json as mojibake. Size checks did not
catch that; comparing index.json against voices.json does.

For each packs\\<role>-<lang>-assets.bin it asserts:
  * the container parses (u32 count | u32 checksum | u32 body_len | table | body)
  * checksum, body length, asset markers and unique filenames are valid
  * index.json exists and is strict UTF-8 JSON
  * multinet_model.commands[0].command == voices.json wake
  * multinet_model.commands[0].text    == voices.json wake_display
  * multinet_model.language == cn for zh, en otherwise
  * multinet_model.threshold == build-pack.ps1 default (currently 0.14)
  * 21 files / 19 clips, every clip starts with OggS, srmodels.bin present
  * every expected <role>-<lang> slot exists on disk

Read-only. Exit 0 only when all 150 slots pass. Run it after any pack rebuild
(or any change to voices.json) before flashing anything.
"""
import json
import os
import struct
import sys
import re

HERE = os.path.dirname(os.path.abspath(__file__))
PACKS = os.path.join(HERE, "packs")
VOICES = os.path.join(HERE, "voices.json")
NAME_LEN, ROW_LEN = 32, 32 + 4 + 4 + 2 + 2
EXPECT_FILES = 21          # 回退默认（16 段口径：index.json + 16 clips + 3 bgm + srmodels.bin）
EXPECT_CLIPS = 19          # 回退默认（16 voice clips + 3 bgm）


# 魔数家族第四次露头（10 -> 16 -> 12 段），2026-10-13 从根上改为动态：
# 按该槽位 lines.json 的非 _ 键数算期望 —— clips = 段数 + 3(bgm)；files = clips + 2(index.json + srmodels.bin)。
def expected_counts(role, lang):
    try:
        with open(os.path.join(HERE, role, lang, "lines.json"), "rb") as fh:
            lines = json.loads(fh.read().decode("utf-8"))
        clips = len([k for k in lines if not k.startswith("_")]) + 3
        # 2026-10-20: 应答音 ack.ogg + ack_1..4.ogg 是后加进包里的，不在 lines.json 里。
        # 之前这套期望值没算它们，导致 59 个包全被判 "files=26 (expect 21)"。
        ack_dir = os.path.join(HERE, role, lang, "ogg")
        ack = len([n for n in os.listdir(ack_dir) if n.startswith("ack") and n.endswith(".ogg")])
        clips += ack
        return clips + 2, clips
    except (OSError, ValueError):
        return EXPECT_FILES, EXPECT_CLIPS


def expected_threshold():
    with open(os.path.join(HERE, "build-pack.ps1"), encoding="utf-8-sig") as fh:
        match = re.search(r"\[int\]\$Threshold\s*=\s*(\d+)", fh.read())
    if not match:
        raise ValueError("build-pack.ps1 threshold default missing")
    return int(match.group(1)) / 100.0


def read_pack(path):
    with open(path, "rb") as fh:
        data = fh.read()
    if len(data) > 0x800000:
        raise ValueError("asset pack exceeds the 8 MB partition")
    count, checksum, length = struct.unpack_from("<III", data, 0)
    if length != len(data) - 12 or checksum != (sum(data[12:]) & 0xffff):
        raise ValueError("invalid container length or checksum")
    body_start = 12 + count * ROW_LEN
    if body_start > len(data):
        raise ValueError("truncated file table")
    files = {}
    for i in range(count):
        base = 12 + i * ROW_LEN
        name = data[base:base + NAME_LEN].split(b"\x00")[0].decode("utf-8", "replace")
        size, offset = struct.unpack_from("<II", data, base + NAME_LEN)
        marker = body_start + offset
        if data[marker:marker + 2] != b"ZZ" or marker + 2 + size > len(data):
            raise ValueError("invalid marker or truncated payload: %s" % name)
        if name in files:
            raise ValueError("duplicate asset: %s" % name)
        start = marker + 2
        files[name] = data[start:start + size]
    return count, checksum, files


def main():
    with open(VOICES, "rb") as fh:
        voices = json.loads(fh.read().decode("utf-8"))
    roles = [k for k in voices if not k.startswith("_")]
    threshold = expected_threshold()
    try:
        bins = sorted(n for n in os.listdir(PACKS) if n.endswith("-assets.bin"))
    except OSError as exc:
        print("cannot list %s: %s" % (PACKS, exc))
        return 1

    fails = []
    verified = 0
    for name in bins:
        stem = name[:-len("-assets.bin")]
        role, lang = stem.rsplit("-", 1)
        path = os.path.join(PACKS, name)
        bad = []
        try:
            count, _checksum, files = read_pack(path)
        except Exception as exc:                                   # noqa: BLE001
            fails.append((name, "container parse failed: %s" % exc))
            continue
        want_files, want_clips = expected_counts(role, lang)
        if count != want_files:
            bad.append("files=%d (expect %d)" % (count, want_files))
        oggs = sorted(n for n in files if n.endswith(".ogg"))
        if len(oggs) != want_clips:
            bad.append("clips=%d (expect %d)" % (len(oggs), want_clips))
        bad += ["%s not OggS" % n for n in oggs if files[n][:4] != b"OggS"]
        for required in ("index.json", "srmodels.bin"):
            if required not in files:
                bad.append("%s missing" % required)
        if "srmodels.bin" in files and not files["srmodels.bin"]:
            bad.append("srmodels.bin empty")

        cfg = voices.get(role, {}).get(lang)
        if not cfg:
            fails.append((name, "voices.json has no %s/%s" % (role, lang)))
            continue
        raw = files.get("index.json")
        if raw is None:
            fails.append((name, "; ".join(bad)))
            continue
        try:
            index = json.loads(raw.decode("utf-8"))
        except (UnicodeDecodeError, ValueError) as exc:
            fails.append((name, "index.json not strict UTF-8 JSON: %s" % exc))
            continue

        mn = index.get("multinet_model") or {}
        if mn.get("threshold") != threshold:
            bad.append("threshold %r != builder default %r" % (mn.get("threshold"), threshold))
        cmds = mn.get("commands") or []
        got_cmd = cmds[0].get("command") if cmds else None
        got_txt = cmds[0].get("text") if cmds else None
        if got_cmd != cfg["wake"]:
            bad.append("wake %r != voices.json %r" % (got_cmd, cfg["wake"]))
        if got_txt != cfg["wake_display"]:
            bad.append("display %r != voices.json %r (%d vs %d bytes)"
                       % (got_txt, cfg["wake_display"],
                          len(got_txt.encode("utf-8")) if got_txt else -1,
                          len(cfg["wake_display"].encode("utf-8"))))
        want_lang = "cn" if lang == "zh" else "en"
        if mn.get("language") != want_lang:
            bad.append("language %r != %r" % (mn.get("language"), want_lang))
        if bad:
            fails.append((name, "; ".join(bad)))
        else:
            verified += 1

    expected = ["%s-%s-assets.bin" % (r, lang) for r in roles for lang in ("zh", "en", "es")]
    missing = sorted(n for n in expected if n not in bins)
    unexpected = sorted(n for n in bins if n not in expected)

    print("packs on disk    : %d" % len(bins))
    print("expected slots   : %d" % len(expected))
    print("content verified : %d" % verified)
    for name, why in fails:
        print("  [FAIL] %s : %s" % (name, why))
    for name in missing:
        print("  [MISSING] %s" % name)
    for name in unexpected:
        print("  [UNEXPECTED] %s" % name)
    ok = not fails and not missing and not unexpected
    print("result: %s" % ("ALL OK" if ok else "PROBLEMS"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
