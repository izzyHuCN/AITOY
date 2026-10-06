#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Load generator: drive N simulated dolls against one server and report.

    python run_load.py --devices 8 --turns 2
    python run_load.py --devices 40 --turns 2 --ramp 10 --out load-40.csv

Every simulated device replays a real voice pack clip (see ogg_opus.py), so the
audio has the exact shape of a doll talking: Opus, 16 kHz, 60 ms frames.

Read the first-TTS latency (P50/P95) as the user-visible "how long before the
doll starts answering", and watch the error list: the *first* wall you hit at
scale is normally the Volcengine concurrency quota (free tier = 2), not the
Python server.

No subprocesses here on purpose: sample the server's CPU/memory from another
shell with `docker stats xiaozhi-esp32-server`.
"""

import argparse
import asyncio
import csv
import io
import statistics
import sys
import time

sys.path.insert(0, __file__.rsplit("\\", 1)[0])
from device_sim import SimDevice  # noqa: E402

VARIANTS = [
    ("santa", "zh"), ("santa", "en"), ("santa", "es"),
    ("child", "zh"), ("bear", "zh"), ("reindeer", "zh"),
    ("duck", "zh"), ("pumpkin_pillow", "zh"), ("pumpkin_monster", "zh"),
]


def pct(values, p):
    if not values:
        return None
    values = sorted(values)
    idx = min(len(values) - 1, int(round((p / 100.0) * (len(values) - 1))))
    return values[idx]


async def worker(i, args, results):
    role, lang = VARIANTS[i % len(VARIANTS)]
    dev = SimDevice(host=args.host, port=args.port, role=role, lang=lang,
                    clip=args.clip, turns=args.turns,
                    reply_timeout=args.reply_timeout,
                    label="dev%03d %s/%s" % (i, role, lang))
    res = await dev.run()
    results.append(res)


async def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=8000)
    ap.add_argument("--devices", type=int, default=4)
    ap.add_argument("--turns", type=int, default=1)
    ap.add_argument("--clip", default="nose_1.ogg")
    ap.add_argument("--ramp", type=float, default=0.0, help="seconds over which devices start")
    ap.add_argument("--reply-timeout", type=float, default=30.0)
    ap.add_argument("--out", default="")
    args = ap.parse_args()

    print("load test: %d simulated devices x %d turns  ->  ws://%s:%d/xiaozhi/v1/" % (
        args.devices, args.turns, args.host, args.port))
    print("audio source: voice-pack clip %s (Opus 16k/60ms, real-time paced)" % args.clip)
    print("")

    results = []
    t0 = time.time()
    tasks = []
    for i in range(args.devices):
        tasks.append(asyncio.create_task(worker(i, args, results)))
        if args.ramp > 0:
            await asyncio.sleep(args.ramp / max(1, args.devices))
    await asyncio.gather(*tasks)
    elapsed = time.time() - t0

    ok = sum(1 for r in results if r["ok"])
    first_tts = [t["first_tts_ms"] for r in results for t in r["turns"] if t["first_tts_ms"]]
    totals = [t["total_ms"] for r in results for t in r["turns"]]
    errors = {}
    for r in results:
        for e in r["errors"]:
            key = e.split(":")[0][:48]
            errors[key] = errors.get(key, 0) + 1

    print("")
    print("=" * 74)
    print("devices         : %d   turns/device: %d   wall clock: %.1fs" % (
        args.devices, args.turns, elapsed))
    print("successful devs : %d / %d" % (ok, args.devices))
    if first_tts:
        print("first TTS       : P50 %d ms   P95 %d ms   max %d ms (n=%d)" % (
            pct(first_tts, 50), pct(first_tts, 95), max(first_tts), len(first_tts)))
    if totals:
        print("turn total      : P50 %d ms   P95 %d ms (n=%d)" % (
            pct(totals, 50), pct(totals, 95), len(totals)))
    if errors:
        print("errors          :")
        for k, v in sorted(errors.items(), key=lambda kv: -kv[1]):
            print("   %3d x %s" % (v, k))
    else:
        print("errors          : none")
    print("=" * 74)

    if args.out:
        with io.open(args.out, "w", encoding="utf-8-sig", newline="") as fh:
            w = csv.writer(fh)
            w.writerow(["label", "device_id", "ok", "hello_ms", "turn", "speak_s",
                        "first_tts_ms", "total_ms", "tts_bytes", "stt", "errors"])
            for r in results:
                if r["turns"]:
                    for t in r["turns"]:
                        w.writerow([r["label"], r["device_id"], r["ok"], r["hello_ms"],
                                    t["turn"], t["speak_s"], t["first_tts_ms"],
                                    t["total_ms"], t["tts_bytes"], t["stt"],
                                    "; ".join(r["errors"])])
                else:
                    w.writerow([r["label"], r["device_id"], r["ok"], r["hello_ms"],
                                "", "", "", "", "", "", "; ".join(r["errors"])])
        print("csv written: %s" % args.out)

    return 0 if ok == args.devices else 1


if __name__ == "__main__":
    sys.exit(asyncio.get_event_loop().run_until_complete(main()))
