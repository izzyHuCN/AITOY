#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""火山引擎「豆包语音合成」双向流式 —— 离线整句合成 CLI（本地语音包的生产腿）。

为什么要复刻云端那套协议：本地语音包和云端对话必须是同一把嗓子，所以本地这条腿
必须走**同一个 endpoint、同一套鉴权头、同一个 resource_id + speaker + req_params**。
云端实现见 xiaozhi-server\\patches\\REDACTED.py（上游
core/providers/tts/huoshan_double_stream.py）。本文件是它在离线合成场景下的最小复刻：
只做「发一段文本 → 收全音频 → 落盘」，不含流式回调与 Opus 编码。

用法（Key 只从环境变量读，绝不写进文件、绝不打印）：
    set AITOY_VOLC_KEY=<火山新版控制台的单 Key>
    python volc_tts.py --speaker zh_female_vv_uranus_bigtts --text "你好呀" --out out.mp3

输出：音频写到 --out；stdout 最后一行打印 `RESULT: {...}`（给 .ps1 解析）；退出码 0=成功。

退出码：0 成功 / 2 用法或环境问题 / 3 连接或鉴权失败 / 4 会话失败或没收到音频
"""

from __future__ import annotations

import argparse
import asyncio
import json
import os
import sys
import time
import uuid
from pathlib import Path

import websockets

WS_URL = "wss://openspeech.bytedance.com/api/v3/tts/bidirection"
# 单向流式：一次发完整文本 → 服务端一口气合成 → 自己发 152 收尾（2026-09-27 起默认腿）
UNI_URL = "wss://openspeech.bytedance.com/api/v3/tts/unidirectional/stream"

PROTOCOL_VERSION = 0b0001
DEFAULT_HEADER_SIZE = 0b0001

# Message Type
FULL_CLIENT_REQUEST = 0b0001
AUDIO_ONLY_RESPONSE = 0b1011
FULL_SERVER_RESPONSE = 0b1001
ERROR_INFORMATION = 0b1111

# Message Type Specific Flags
MsgTypeFlagWithEvent = 0b100

# Serialization
NO_SERIALIZATION = 0b0000
JSON_SERIALIZATION = 0b0001

# Events
EVENT_Start_Connection = 1
EVENT_FinishConnection = 2
EVENT_ConnectionStarted = 50
EVENT_ConnectionFailed = 51
EVENT_ConnectionFinished = 52

EVENT_StartSession = 100
EVENT_CancelSession = 101
EVENT_FinishSession = 102
EVENT_SessionStarted = 150
EVENT_SessionCanceled = 151
EVENT_SessionFinished = 152
EVENT_SessionFailed = 153

EVENT_TaskRequest = 200
EVENT_TTSSentenceStart = 350
EVENT_TTSSentenceEnd = 351
EVENT_TTSResponse = 352

IDLE_STOP_SECONDS = 8.0  # 收到最后一段音频后再等这么久没有新数据就认为说完了
# ⚠️ 2026-09-27 踩坑：这个值原来是 1.5 秒。服务端是**边合边发**的，句子中途（逗号后、
# 长句换气处）会有 >1.5 秒的生成停顿 —— 客户端误判"说完了"就存盘，于是**静默产出半截音频**：
# 实测 beard-es 的 "Purr... Soy la barba de Navidad. Ven." 只存了 0.51 秒，
# en 的 "Careful, my nose jingles when you poke it!" 只存了 2.06 秒（应为 ~3.5 秒）。
# 代价只是尾部多等几秒，比"悄悄 shipped 一段没说完的话"划算得多。可用 --idle-stop 覆盖。


def build_header(message_type: int, flags: int, serial: int) -> bytes:
    return bytes(
        [
            (PROTOCOL_VERSION << 4) | DEFAULT_HEADER_SIZE,
            (message_type << 4) | flags,
            (serial << 4) | 0b0000,
            0,
        ]
    )


def build_optional(event: int, session_id: str | None = None) -> bytes:
    out = bytearray()
    if event:
        out.extend(int(event).to_bytes(4, "big", signed=True))
    if session_id is not None:
        raw = session_id.encode("utf-8")
        out.extend(len(raw).to_bytes(4, "big", signed=True))
        out.extend(raw)
    return bytes(out)


def build_frame(message_type: int, serial: int, event: int, payload: bytes, session_id: str | None = None) -> bytes:
    frame = bytearray(build_header(message_type, MsgTypeFlagWithEvent, serial))
    frame.extend(build_optional(event, session_id))
    frame.extend(len(payload).to_bytes(4, "big", signed=True))
    frame.extend(payload)
    return bytes(frame)


class Answer:
    """一帧服务端响应的解析结果（与上游 parser_response 等价）。"""

    def __init__(self) -> None:
        self.message_type = 0
        self.event = 0
        self.session_id = ""
        self.payload = b""
        self.error_code = 0


def _read_content(buf: bytes, offset: int) -> tuple[str, int]:
    size = int.from_bytes(buf[offset : offset + 4], "big", signed=True)
    offset += 4
    content = buf[offset : offset + size].decode("utf-8", "replace")
    return content, offset + size


def _read_payload(buf: bytes, offset: int) -> tuple[bytes, int]:
    size = int.from_bytes(buf[offset : offset + 4], "big", signed=True)
    offset += 4
    return buf[offset : offset + size], offset + size


def parse_answer(buf: bytes) -> Answer:
    ans = Answer()
    if len(buf) < 4:
        return ans
    ans.message_type = (buf[1] >> 4) & 0b1111
    flags = buf[1] & 0b1111
    offset = 4

    if ans.message_type == ERROR_INFORMATION:
        ans.error_code = int.from_bytes(buf[offset : offset + 4], "big", signed=True)
        ans.payload, offset = _read_payload(buf, offset + 4)
        return ans

    if flags == MsgTypeFlagWithEvent:
        ans.event = int.from_bytes(buf[offset : offset + 4], "big", signed=True)
        offset += 4
        if ans.event in (EVENT_ConnectionStarted,):
            _, offset = _read_content(buf, offset)
        elif ans.event in (EVENT_ConnectionFailed,):
            text, offset = _read_content(buf, offset)
            ans.payload = text.encode("utf-8")
        elif ans.event in (EVENT_SessionStarted, EVENT_SessionFailed, EVENT_SessionFinished):
            ans.session_id, offset = _read_content(buf, offset)
            text, offset = _read_content(buf, offset)
            ans.payload = text.encode("utf-8")
        else:
            ans.session_id, offset = _read_content(buf, offset)
            ans.payload, offset = _read_payload(buf, offset)
    return ans


def build_task_payload(text: str, speaker: str, args: argparse.Namespace) -> bytes:
    additions = {
        "aigc_metadata": {},
        "cache_config": {},
        "post_process": {"pitch": int(args.pitch)},
    }
    req_params = {
        "text": text,
        "speaker": speaker,
        "audio_params": {
            "speech_rate": int(args.speech_rate),
            "loudness_rate": int(args.loudness_rate),
            "sample_rate": int(args.sample_rate),
            "format": args.format,
        },
        "additions": json.dumps(additions),
    }
    return json.dumps(
        {
            "user": {"uid": args.uid},
            "event": EVENT_TaskRequest,
            "namespace": "BidirectionalTTS",
            "req_params": req_params,
        }
    ).encode("utf-8")


def build_session_payload(speaker: str, args: argparse.Namespace) -> bytes:
    body = json.loads(build_task_payload("", speaker, args).decode("utf-8"))
    body["event"] = EVENT_StartSession
    return json.dumps(body).encode("utf-8")


def emit(result: dict) -> None:
    print("RESULT: " + json.dumps(result, ensure_ascii=False), flush=True)


async def open_connection(key: str, resource_id: str, connect_id: str, args: argparse.Namespace):
    """建连 + StartConnection 握手；失败抛 RuntimeError。

    鉴权有两种：
      apikey  新版控制台单 Key（X-Api-Key）—— 现在云端在用的那种
      classic 旧版 appid + access_token（X-Api-App-Key / X-Api-Access-Key）
              —— 用于验证 1.0（moon）系列音色是否属于"换鉴权就能用"
    """
    if args.auth == "classic":
        if not args.appid:
            raise RuntimeError("classic 鉴权需要 --appid")
        headers = {
            "X-Api-App-Key": args.appid,
            "X-Api-Access-Key": key,
            "X-Api-Resource-Id": resource_id,
            "X-Api-Connect-Id": connect_id,
        }
    else:
        headers = {
            "X-Api-Key": key,
            "X-Api-Resource-Id": resource_id,
            "X-Api-Connect-Id": connect_id,
        }
    ws = await websockets.connect(WS_URL, additional_headers=headers, max_size=100 * 1024 * 1024)
    await ws.send(
        build_frame(FULL_CLIENT_REQUEST, JSON_SERIALIZATION, EVENT_Start_Connection, b"{}")
    )
    deadline = time.monotonic() + 10.0
    while time.monotonic() < deadline:
        try:
            raw = await asyncio.wait_for(ws.recv(), timeout=deadline - time.monotonic())
        except asyncio.TimeoutError:
            break
        ans = parse_answer(raw)
        if ans.event == EVENT_ConnectionStarted:
            return ws
        if ans.event == EVENT_ConnectionFailed or ans.message_type == ERROR_INFORMATION:
            detail = ans.payload.decode("utf-8", "replace")
            await ws.close()
            raise RuntimeError(f"连接被拒（鉴权/资源不匹配）: {detail or 'no detail'}")
    await ws.close()
    raise RuntimeError("等 ConnectionStarted 超时")


async def synthesize(key: str, speaker: str, text: str, args: argparse.Namespace, out_dir: Path, stem: str) -> dict:
    started = time.monotonic()
    connect_id = str(uuid.uuid4())
    session_id = str(uuid.uuid4())
    ws = await open_connection(key, args.resource_id, connect_id, args)

    try:
        await ws.send(build_frame(FULL_CLIENT_REQUEST, JSON_SERIALIZATION, EVENT_StartSession, build_session_payload(speaker, args), session_id))
        audio = bytearray()
        first_audio_ms: int | None = None
        session_started = False
        sent_at = None
        error_text = ""
        deadline = time.monotonic() + args.timeout
        last_data = time.monotonic()

        # 已收到的语音时长估值（服务端 mp3 ≈64 kbps → 8000 字节/秒；按 7500 偏保守）
        def got_seconds() -> float:
            return len(audio) / 7500.0

        # 收尾冲刷（2026-09-27 关键修复，逐帧实测得出）：
        #   服务端**收到 FinishSession 之后**才会把最后一段吐出来 —— 实测多出
        #   0.32~0.55 秒音频 + `351` 句尾帧 + `152` 会话结束帧；不发就永远只有前面那截。
        #   旧行为是"停止读 → 再发 FinishSession → 不再读"，那份尾巴就永久丢在 socket 里，
        #   表现为"每句话最后一个字被截断"（用户真机听感）。
        #   ⚠️ 不能提前发：第 2 个音频帧就发会让正常句子反而少 0.3 秒（FinishSession 同时起停止生成作用），
        #   所以要等"空闲判定该收尾"的那一刻再发，然后继续读。
        flush_sent = False

        async def request_flush():
            nonlocal flush_sent
            if flush_sent:
                return
            flush_sent = True
            try:
                await ws.send(build_frame(FULL_CLIENT_REQUEST, JSON_SERIALIZATION,
                                          EVENT_FinishSession, b"{}", session_id))
            except Exception:
                pass

        while time.monotonic() < deadline:
            # 出声之后改成短轮询：服务端不会主动发 SessionFinished，用「静默」判定说完了
            recv_timeout = 1.0 if audio else min(args.timeout, 15.0)
            try:
                raw = await asyncio.wait_for(ws.recv(), timeout=recv_timeout)
            except asyncio.TimeoutError:
                # 只有"收到的语音够长"之后，停顿才算说完；没到 min_speech 就继续等
                # （句子中间的长停顿不再被当成句尾）。到了收尾点就发 FinishSession 并继续读，
                # 把服务端补发的最后一段收下来 —— 不发就等于丢掉最后一个字。
                now = time.monotonic()
                if audio and got_seconds() >= args.min_speech and (now - last_data) > args.idle_stop:
                    if not flush_sent:
                        await request_flush()
                        continue
                    if (now - last_data) > 3.0:
                        break          # 冲刷后 3 秒仍无新数据 → 确实结束了
                continue
            ans = parse_answer(raw)

            if ans.message_type == ERROR_INFORMATION:
                error_text = ans.payload.decode("utf-8", "replace")
                break
            if ans.event == EVENT_ConnectionFailed:
                error_text = ans.payload.decode("utf-8", "replace")
                break
            if ans.event == EVENT_SessionFailed:
                error_text = ans.payload.decode("utf-8", "replace") or "SessionFailed"
                break
            if ans.event == EVENT_SessionStarted:
                session_started = True
                sent_at = time.monotonic()
                await ws.send(build_frame(FULL_CLIENT_REQUEST, JSON_SERIALIZATION, EVENT_TaskRequest, build_task_payload(text, speaker, args), session_id))
                continue
            if ans.event in (EVENT_TTSResponse, EVENT_TTSSentenceStart, EVENT_TTSSentenceEnd) and ans.payload:
                if first_audio_ms is None:
                    first_audio_ms = int((time.monotonic() - (sent_at or started)) * 1000)
                audio.extend(ans.payload)
                last_data = time.monotonic()
                continue
            if ans.event == EVENT_SessionFinished:
                if audio:
                    break
                # 还没出声就结束了：可能是空文本或纯错误，继续等一小会儿
                if time.monotonic() - last_data > args.idle_stop:
                    break
                continue
            # 其它事件忽略

            if audio and got_seconds() >= args.min_speech and (time.monotonic() - last_data) > args.idle_stop:
                if not flush_sent:
                    await request_flush()
                elif (time.monotonic() - last_data) > 3.0:
                    break

        total_ms = int((time.monotonic() - started) * 1000)
        if not audio:
            detail = error_text or ("会话未启动" if not session_started else "服务端没有返回音频")
            return {"ok": False, "bytes": 0, "speaker": speaker, "session_started": session_started, "error": detail, "total_ms": total_ms}

        # --out 既接受"前缀"（自动补 .<format>），也接受已带正确扩展名的完整路径
        suffix = f".{args.format}"
        name = stem if stem.lower().endswith(suffix) else f"{stem}{suffix}"
        out_path = out_dir / name
        out_dir.mkdir(parents=True, exist_ok=True)
        out_path.write_bytes(bytes(audio))
        return {
            "ok": True,
            "bytes": len(audio),
            "speaker": speaker,
            "first_audio_ms": first_audio_ms,
            "got_ms": int(got_seconds() * 1000),
            "total_ms": total_ms,
            "out": str(out_path),
            "error": error_text,
        }
    finally:
        try:
            await ws.send(build_frame(FULL_CLIENT_REQUEST, JSON_SERIALIZATION, EVENT_FinishSession, b"{}", session_id))
        except Exception:
            pass
        try:
            await ws.close()
        except Exception:
            pass


async def synthesize_uni(key: str, speaker: str, text: str, args: argparse.Namespace, out_dir: Path, stem: str) -> dict:
    """单向流式（2026-09-27 起默认）：一次发完整文本，服务端一口气合成，自己发 152 收尾。

    协议（子代理查证 + 实测）：
      请求帧 = 11 10 10 00 + uint32BE 长度 + JSON（**没有 event 号**，不需要 StartSession/TaskRequest 握手）
      响应帧 = 4 字节头 + uint32BE event + uint32BE sid_len + sid + uint32BE payload_len + payload
               byte1 高 4 位：0b1011=音频 / 0b1111=错误帧
      事件：350 句首 / 351 句尾 / 352 音频 / 152 会话结束
    实测 4 句：事件序列恒为 350 → 352×N → 351 → 152，耗时 0.9~1.1 秒。
    为什么用它当默认：双向流式要客户端发 flush 服务端才吐后半句，而那是**重新起一段**合成的 ——
    就是用户听到的"两段语气/接缝"；单向流式没有 flush，一句话一次合成完，且快 10 倍以上。
    """
    started = time.monotonic()
    headers = {
        "X-Api-Key": key,
        "X-Api-Resource-Id": args.resource_id,
        "X-Api-Request-Id": str(uuid.uuid4()),
    }
    body = {
        "user": {"uid": args.uid},
        "req_params": {
            "text": text,
            "speaker": speaker,
            "audio_params": {
                "format": args.format,
                "sample_rate": int(args.sample_rate),
                "speech_rate": int(args.speech_rate),
                "loudness_rate": int(args.loudness_rate),
            },
            "additions": json.dumps({"post_process": {"pitch": int(args.pitch)}}),
        },
    }
    payload = json.dumps(body).encode("utf-8")
    frame = bytes([0x11, 0x10, 0x10, 0x00]) + len(payload).to_bytes(4, "big") + payload

    audio = bytearray()
    first_audio_ms = None
    frames = 0
    err = ""
    ws = await websockets.connect(UNI_URL, additional_headers=headers, max_size=100 * 1024 * 1024)
    try:
        await ws.send(frame)
        while True:
            raw = await asyncio.wait_for(ws.recv(), timeout=float(args.timeout))
            if isinstance(raw, str):
                raw = raw.encode("utf-8")
            if len(raw) < 12:
                continue
            msg_type = (raw[1] >> 4) & 0x0F
            event = int.from_bytes(raw[4:8], "big")
            off = 8
            sid_len = int.from_bytes(raw[off : off + 4], "big")
            off += 4 + sid_len
            plen = int.from_bytes(raw[off : off + 4], "big")
            off += 4
            chunk = raw[off : off + plen]
            if msg_type == 0b1111:
                err = chunk.decode("utf-8", "replace")
                break
            if msg_type == 0b1011 and chunk:
                if first_audio_ms is None:
                    first_audio_ms = int((time.monotonic() - started) * 1000)
                audio.extend(chunk)
                frames += 1
            if event == 152:
                break
    finally:
        try:
            await ws.close()
        except Exception:
            pass

    total_ms = int((time.monotonic() - started) * 1000)
    if not audio:
        return {"ok": False, "bytes": 0, "speaker": speaker, "transport": "uni",
                "error": err or "服务端没有返回音频", "total_ms": total_ms}
    suffix = f".{args.format}"
    name = stem if stem.lower().endswith(suffix) else f"{stem}{suffix}"
    out_path = out_dir / name
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path.write_bytes(bytes(audio))
    return {"ok": True, "bytes": len(audio), "speaker": speaker, "first_audio_ms": first_audio_ms,
            "audio_frames": frames, "transport": "uni", "out": str(out_path),
            "total_ms": total_ms, "error": err}


def main() -> int:
    ap = argparse.ArgumentParser(description="豆包语音合成（双向流式）离线整句合成")
    ap.add_argument("--speaker", required=True, help="音色 ID，例如 zh_female_vv_uranus_bigtts")
    ap.add_argument("--text", default="", help="要合成的文本")
    ap.add_argument("--text-file", default="", help="从 UTF-8 文件读文本（优先级高于 --text）")
    ap.add_argument("--out", required=True, help="输出文件路径（前缀；扩展名按 --format 补）")
    ap.add_argument("--format", default="mp3", choices=["mp3", "wav", "pcm", "ogg_opus"])
    ap.add_argument("--sample-rate", type=int, default=24000)
    ap.add_argument("--resource-id", default="REDACTED", help="REDACTED（2.0 uranus 音色）/ REDACTED（1.0 moon 音色）")
    ap.add_argument("--auth", default="apikey", choices=["apikey", "classic"], help="apikey=单 Key（新版控制台）；classic=旧版 appid+access_token")
    ap.add_argument("--appid", default="", help="classic 鉴权用（新版单 Key 鉴权不需要）")
    ap.add_argument("--speech-rate", type=int, default=0, help="火山标度，不是 edge 的百分比")
    ap.add_argument("--loudness-rate", type=int, default=0)
    ap.add_argument("--pitch", type=int, default=0, help="火山原生 pitch（-12~12）")
    ap.add_argument("--uid", default="aitoy-dollvoice")
    ap.add_argument("--timeout", type=float, default=60.0)
    ap.add_argument("--min-speech", type=float, default=0.0,
                    help="在收到的语音时长达到这个值之前，无论中间停多久都不收流（真正的"
                         "\"没声音\"才算数）。服务端在句子中间（逗号后、换气处、生成卡顿时）会"
                         "有长停顿，用固定空闲阈值会在停顿处截断整句 —— 2026-09-27 用户实测。"
                         "调用方按台词字数×语速算出应有长度，传它的 0.6 倍。0=关闭（旧行为）")
    ap.add_argument("--idle-stop", type=float, default=IDLE_STOP_SECONDS,
                    help="（仅双向腿 bi 用）收到最后一段音频后再等这么久（秒）没有新数据才认为说完；"
                         "调小会在服务端中途停顿处截断音频（默认 8.0，见文件头注释）")
    ap.add_argument("--transport", choices=["uni", "bi"], default="uni",
                    help="uni=单向流式（默认：一次发完整文本、服务端一口气合成、自己发 152 收尾 —— "
                         "无 flush、无接缝、比双向快 10 倍）；bi=双向流式（旧腿，仅作回滚）")
    args = ap.parse_args()

    key = (os.environ.get("AITOY_VOLC_KEY") or "").strip()
    if not key:
        print("缺少环境变量 AITOY_VOLC_KEY（火山单 Key，只从环境变量读）", file=sys.stderr)
        return 2

    if args.text_file:
        text = Path(args.text_file).read_text(encoding="utf-8").strip()
    else:
        text = args.text.strip()
    if not text:
        print("文本为空", file=sys.stderr)
        return 2

    out_path = Path(args.out)
    out_dir = out_path.parent if str(out_path.parent) else Path(".")
    stem = out_path.name

    try:
        if args.transport == "bi":
            result = asyncio.run(synthesize(key, args.speaker, text, args, out_dir, stem))
        else:
            result = asyncio.run(synthesize_uni(key, args.speaker, text, args, out_dir, stem))
    except RuntimeError as exc:
        emit({"ok": False, "bytes": 0, "speaker": args.speaker, "error": str(exc), "total_ms": 0})
        return 3
    except Exception as exc:  # 网络/协议异常
        emit({"ok": False, "bytes": 0, "speaker": args.speaker, "error": f"{type(exc).__name__}: {exc}", "total_ms": 0})
        return 3

    emit(result)
    if not result.get("ok"):
        return 4
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
