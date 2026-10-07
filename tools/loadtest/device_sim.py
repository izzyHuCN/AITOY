#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Simulated ESP-Spot device for the xiaozhi protocol.

Two uses:
  1. language pre-check - replay one voice-pack clip and print what the server
     heard (ASR text) and whether TTS audio came back, in the language under test
  2. load generation - run_load.py drives many of these at once

Protocol facts taken from the server code (core/connection.py,
core/handle/textHandler/*.py, core/handle/helloHandle.py):
  * websocket at /xiaozhi/v1/, headers device-id + client-id
  * {"type":"hello", ...} -> server replies with its welcome json
  * {"type":"listen","state":"start"|"stop","mode":"auto"} frames a turn
  * binary frames are RAW Opus packets (no header) unless the connection came
    through the MQTT gateway

    python device_sim.py --role santa --lang es            # one turn, print result
    python device_sim.py --role santa --lang es --turns 3
"""

import argparse
import asyncio
import inspect
import json
import sys
import time
import uuid

import websockets

sys.path.insert(0, __file__.rsplit("\\", 1)[0])
import ogg_opus  # noqa: E402


def log(msg):
    print(msg, flush=True)


class SimDevice:
    def __init__(self, host="127.0.0.1", port=8000, role="santa", lang="zh",
                 clip="nose_1.ogg", device_id=None, turns=1,
                 reply_timeout=30.0, pace=True, label=""):
        self.host = host
        self.port = port
        self.role = role
        self.lang = lang
        self.clip = clip
        self.device_id = device_id or self._random_mac()
        self.turns = turns
        self.reply_timeout = reply_timeout
        self.pace = pace
        self.label = label or (role + "/" + lang)
        self.packets = []
        self.pack_path = ""
        self.result = {
            "label": self.label, "device_id": self.device_id, "ok": False,
            "hello_ms": None, "turns": [], "errors": [],
        }

    @staticmethod
    def _random_mac():
        # a simulated device id: derive it from a uuid, not a PRNG
        return ":".join("%02x" % b for b in uuid.uuid4().bytes[:6])

    def load_audio(self):
        self.packets, self.pack_path = ogg_opus.load_pack(self.role, self.lang, clip=self.clip)
        if not self.packets:
            raise RuntimeError("no opus packets in %s" % self.pack_path)

    async def _read_until(self, ws, want_types, timeout):
        """Collect messages until the reply is finished.

        The server streams TTS audio and only then sends tts/stop, and a short
        reply can arrive after a first tts message - so wait for tts/stop AND
        for the audio, then drain briefly to catch trailing frames. Returning
        earlier used to close the socket before any audio was sent.
        """
        found = {}
        first_audio_at = None
        audio_bytes = 0
        saw_stop = False
        stop_at = None
        deadline = time.time() + timeout
        while time.time() < deadline:
            if saw_stop and (audio_bytes > 0 or time.time() - stop_at > 2.0):
                # keep listening a moment in case more audio is on the way
                if time.time() - stop_at > 0.8:
                    break
            try:
                msg = await asyncio.wait_for(ws.recv(), timeout=max(0.1, min(1.0, deadline - time.time())))
            except asyncio.TimeoutError:
                if saw_stop:
                    break
                continue
            if isinstance(msg, bytes):
                audio_bytes += len(msg)
                if first_audio_at is None:
                    first_audio_at = time.time()
                continue
            try:
                data = json.loads(msg)
            except ValueError:
                continue
            mtype = data.get("type")
            if mtype:
                found.setdefault(mtype, data)
                if mtype == "tts" and data.get("state") == "sentence_start" and data.get("text"):
                    # join sentences with a space so reports read naturally
                    prev = found.get("reply_text", "")
                    found["reply_text"] = (prev + " " + str(data.get("text"))).strip()
            if mtype == "tts" and data.get("state") == "stop":
                saw_stop = True
                stop_at = time.time()
            if mtype in want_types and data.get("state") == "start" and mtype == "tts":
                saw_stop = False
        return found, first_audio_at, audio_bytes

    async def run(self):
        url = "ws://%s:%d/xiaozhi/v1/" % (self.host, self.port)
        headers = {"device-id": self.device_id, "client-id": str(uuid.uuid4())}
        self.load_audio()
        try:
            kw = dict(max_size=None, ping_interval=None)
            # websockets <14 calls it extra_headers, >=14 additional_headers;
            # >=15 also honours proxy env vars, which we do not want for loopback
            params = inspect.signature(websockets.connect).parameters
            if "additional_headers" in params:
                kw["additional_headers"] = headers
            else:
                kw["extra_headers"] = headers
            if "proxy" in params:
                kw["proxy"] = None
            async with websockets.connect(url, **kw) as ws:
                t0 = time.time()
                await ws.send(json.dumps({
                    "type": "hello", "version": 1, "transport": "websocket",
                    "features": {},
                    "audio_params": {"format": "opus", "sample_rate": 16000,
                                     "channels": 1, "frame_duration": 60},
                }))
                found, _, _ = await self._read_until(ws, {"hello"}, 10.0)
                self.result["hello_ms"] = round((time.time() - t0) * 1000)
                if "hello" not in found:
                    self.result["errors"].append("no hello reply")
                    return self.result

                for turn in range(self.turns):
                    t_start = time.time()
                    await ws.send(json.dumps({"type": "listen", "state": "start", "mode": "auto"}))
                    await asyncio.sleep(0.1)
                    for i, pkt in enumerate(self.packets):
                        await ws.send(pkt)
                        if self.pace:
                            # 60 ms frames in real time, like a device that records continuously
                            target = t_start + 0.1 + (i + 1) * 0.06
                            delay = target - time.time()
                            if delay > 0:
                                await asyncio.sleep(delay)
                    speak_done = time.time()
                    await ws.send(json.dumps({"type": "listen", "state": "stop"}))

                    found, first_audio, audio_bytes = await self._read_until(
                        ws, {"tts"}, self.reply_timeout)
                    turn_info = {
                        "turn": turn + 1,
                        "speak_s": round(speak_done - t_start, 2),
                        "first_tts_ms": (round((first_audio - speak_done) * 1000)
                                         if first_audio else None),
                        "total_ms": round((time.time() - t_start) * 1000),
                        "tts_bytes": audio_bytes,
                        "stt": found.get("stt", {}).get("text", ""),
                        "llm": (found.get("llm", {}).get("text", "") or "")[:120],
                        # 2026-10-07 修：这里原来只认 "reply_text" 这一种消息，而现役服务端把助手回复
                        # 放在 "llm" 消息里 ⇒ reply 恒为空 ⇒ 打印 "REPLY : (无回复文本)" ⇒
                        # sweep_variants.ps1 的"回复非空 / 回复语言"两项永远判 FAIL（菜单第 2 项三语全红
                        # 就是这么来的，跟业务无关）。先取 llm.text，再兜底 reply_text。
                        "reply": (found.get("llm", {}).get("text", "")
                                  or found.get("reply_text", "") or "")[:300],
                    }
                    self.result["turns"].append(turn_info)
                    if not first_audio:
                        self.result["errors"].append("turn %d: no tts audio" % (turn + 1))
                    # let the server flip back to listening again
                    await asyncio.sleep(0.3)

                self.result["ok"] = all(t["tts_bytes"] > 0 for t in self.result["turns"])
        except Exception as exc:  # websockets raises a family of errors
            self.result["errors"].append("%s: %s" % (type(exc).__name__, exc))
        return self.result


async def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=8000)
    ap.add_argument("--role", default="santa")
    ap.add_argument("--lang", default="zh", choices=["zh", "en", "es"])
    ap.add_argument("--clip", default="nose_1.ogg")
    ap.add_argument("--turns", type=int, default=1)
    ap.add_argument("--device-id", default="")
    ap.add_argument("--no-pace", action="store_true", help="send audio as fast as possible")
    ap.add_argument("--reply-timeout", type=float, default=30.0)
    args = ap.parse_args()

    dev = SimDevice(host=args.host, port=args.port, role=args.role, lang=args.lang,
                    clip=args.clip, device_id=args.device_id or None, turns=args.turns,
                    pace=not args.no_pace, reply_timeout=args.reply_timeout)
    res = await dev.run()
    log("")
    log("device   : %s  (%s/%s clip=%s)" % (res["device_id"], args.role, args.lang, args.clip))
    log("hello    : %s ms" % res["hello_ms"])
    for t in res["turns"]:
        log("turn %d   : speak=%ss  first_tts=%sms  total=%sms  tts=%d bytes" % (
            t["turn"], t["speak_s"], t["first_tts_ms"], t["total_ms"], t["tts_bytes"]))
        log("   ASR   : %s" % (t["stt"] or "(空)"))
        if t["llm"]:
            log("   LLM   : %s" % t["llm"])
        log("   REPLY : %s" % (t.get("reply") or "(无回复文本)"))
    if res["errors"]:
        log("errors   : %s" % "; ".join(res["errors"]))
    log("result   : %s" % ("OK" if res["ok"] else "FAIL"))
    return 0 if res["ok"] else 1


if __name__ == "__main__":
    sys.exit(asyncio.get_event_loop().run_until_complete(main()))
