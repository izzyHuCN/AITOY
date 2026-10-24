# -*- coding: utf-8 -*-
"""AITOY 云端「限时上行音频取证」候选模块 v2（默认关闭；只观察，不改主链）。

v2 修订（2026-10-13 Codex 审查）：
  1) 静默/断流也能自动收尾：worker 在自己的有限超时循环里检查 绝对 UNTIL 与全局墙钟窗口，
     无需新帧、无需 finalize_all；_state_for 在建会话前先判过期；post 绝不创建会话/文件。
  2) 热路径零文件 I/O：目录/文件/元数据/打印全部在 worker 首次运行时完成；主链只有
     MAC 判断 + 短锁计数 + 有界 put_nowait。开文件失败由 worker 统一标失败并收尾（不逐帧重试、不泄漏 FD）。
  3) 全局窗口与预算：首次目标采样起 墙钟 <=MAX_SECONDS、全局 解码时长 <=MAX_SECONDS、
     全局 PCM 负载 <=MAX_BYTES、<=MAX_SESSIONS 个 session，多 session 共用同一窗口与预算。
     上限只允许收紧：env 超过硬上限会被夹紧（并记入 meta.limits.clamped）；rate/channels 固定 16k/mono，
     env 给其他值一律忽略并记录（绝不用随意数值写 WAV 头）。
  4) 时间线可对应：每帧单调序号 + 墙钟/单调钟 + 字节 + have_voice + VAD 返回后的
     client_have_voice/client_voice_stop（属性不存在记 null）+ 写入状态 + WAV 采样偏移，
     由 worker 落 timeline.jsonl（有界）；分 seen/queued/written/dropped/write_failed/rejected 计数与字节；
     丢包记录序号与时间，可与实际写入映射。快照在短锁内拷贝、锁外写盘。
  5) 权限从创建时就限定：目录 700；.pcm/.wav/.meta.json/.timeline.jsonl 一律 os.open(...,0o600) 创建。

边界：记录的是「云端实际收到」的已解码 PCM，不是板端 ADC 原始录音，也不含 TTS 或其他设备声音。
不写 DB、不改历史开关/模型参数、不发付费请求、不关闭主 WebSocket。
"""
import atexit
import json
from collections import deque
import os
import queue
import threading
import time
import wave
from datetime import datetime, timezone

TARGET_MAC_DEFAULT = "d0:cf:13:31:63:d4"
DEFAULT_DIR = "/opt/xiaozhi-esp32-server/data/evidence/audio-capture"
RATE = 16000                 # 已核实：connection.py 用 opuslib_next.Decoder(16000, 1)
CHANNELS = 1
HARD_MAX_SECONDS = 90
HARD_MAX_BYTES = 5 * 1024 * 1024      # PCM 负载预算（写入 .pcm 的字节），非磁盘总占用
HARD_MAX_SESSIONS = 2
QUEUE_MAX = 512               # PCM 事件队列（约 512 x 1920 B ~= 1 MiB）
VAD_QUEUE_MAX = 1024          # VAD 结果事件队列（与 PCM 事件分别到达，离线按 seq join）
VAD_GRACE = 1.0               # 停止后再排空 VAD 事件的宽限（覆盖 VAD 计算延迟）
PENDING_MAX = 512             # pre→post 待配对的帧序号 FIFO 上限（按序配对，支持 VAD 结果后到）
WORKER_TICK = 0.25            # worker 检查截止时间的间隔（无需新帧）
META_FLUSH_INTERVAL = 2.0
TIMELINE_MAX_LINES = 20000
TIMELINE_TAIL_KEEP = 200

_LOCK = threading.RLock()     # 全局：配置/会话表/全局预算
_CFG = None
_CFG_LOADED = False
_CFG_REASON = "unset"
_STATES = {}
_SESSIONS_USED = 0
_GLOBAL = {"first_mono": None, "window_deadline_mono": None, "decoded_ms": 0, "bytes": 0}
_OPEN_FAILED = False
_ERRORS = 0
_LAST_ERROR = None


# ------------------------- 配置 -------------------------
def _parse_until(raw):
    """必须带时区；naive 字符串一律拒绝（不退化成 UTC）。"""
    if not raw:
        return None, "unset"
    text = raw.strip().replace("Z", "+00:00")
    try:
        dt = datetime.fromisoformat(text)
    except Exception:
        return None, "unparsable"
    if dt.tzinfo is None:
        return None, "missing_timezone"
    return dt.timestamp(), "ok"


def _now():
    return time.time()


def _int_tighten(name, hard_max, default=None):
    """只允许收紧：超过硬上限 -> 夹紧并标记。"""
    base = hard_max if default is None else default
    raw = os.environ.get(name)
    if raw is None or raw.strip() == "":
        return base, False
    try:
        value = int(raw)
    except Exception:
        return base, False
    if value <= 0:
        return base, False
    if value > hard_max:
        return hard_max, True
    return value, False


def _config():
    global _CFG, _CFG_LOADED, _CFG_REASON
    with _LOCK:
        if _CFG_LOADED:
            return _CFG
        _CFG_LOADED = True
        until, why = _parse_until(os.environ.get("AITOY_AUDIO_CAPTURE_UNTIL"))
        if until is None:
            _CFG_REASON = why
            _CFG = None
            return None
        if until <= _now():
            _CFG_REASON = "already_past"
            _CFG = None
            return None
        _CFG_REASON = "ok"
        max_seconds, c1 = _int_tighten("AITOY_AUDIO_CAPTURE_MAX_SECONDS", HARD_MAX_SECONDS, HARD_MAX_SECONDS)
        max_bytes, c2 = _int_tighten("AITOY_AUDIO_CAPTURE_MAX_BYTES", HARD_MAX_BYTES, HARD_MAX_BYTES)
        max_sessions, c3 = _int_tighten("AITOY_AUDIO_CAPTURE_MAX_SESSIONS", HARD_MAX_SESSIONS, HARD_MAX_SESSIONS)
        ignored = None
        for env_name, fixed in (("AITOY_AUDIO_CAPTURE_RATE", RATE), ("AITOY_AUDIO_CAPTURE_CHANNELS", CHANNELS)):
            raw = os.environ.get(env_name)
            if raw is not None and raw.strip() != "":
                try:
                    if int(raw) != fixed:
                        ignored = "%s=%s ignored (fixed %s)" % (env_name, raw.strip(), fixed)
                except Exception:
                    ignored = "%s=%s invalid (fixed %s)" % (env_name, raw.strip(), fixed)
        _CFG = {
            "until": until,
            "dir": os.environ.get("AITOY_AUDIO_CAPTURE_DIR", DEFAULT_DIR),
            "max_seconds": max_seconds,
            "max_bytes": max_bytes,
            "max_sessions": max_sessions,
            "rate": RATE,
            "channels": CHANNELS,
            "mac": (os.environ.get("AITOY_AUDIO_CAPTURE_MAC", TARGET_MAC_DEFAULT) or "").strip().lower(),
            "verbose": (os.environ.get("AITOY_AUDIO_CAPTURE_LOG", "") or "").strip().lower() in ("1", "true", "yes"),
            "clamped": {"max_seconds": c1, "max_bytes": c2, "max_sessions": c3},
            "env_ignored": ignored,
        }
        return _CFG


def config_reason():
    _config()
    return _CFG_REASON


def enabled():
    """当前是否仍在取证窗口内（含全局墙钟窗口）。"""
    cfg = _config()
    if not cfg:
        return False
    if _now() >= cfg["until"]:
        return False
    with _LOCK:
        deadline = _GLOBAL["window_deadline_mono"]
    if deadline is not None and time.monotonic() >= deadline:
        return False
    return True


def status():
    with _LOCK:
        g = dict(_GLOBAL)
        used = _SESSIONS_USED
        failed_open = _OPEN_FAILED
        errs = _ERRORS
        last = _LAST_ERROR
        states = list(_STATES.items())
    return {
        "enabled": enabled(),
        "reason": config_reason(),
        "errors": errs,
        "last_error": last,
        "sessions_used": used,
        "open_failed": failed_open,
        "global": g,
        "sessions": dict((sid, st.snapshot()) for sid, st in states),
    }


# ------------------------- 连接字段 -------------------------
def _mac_of(conn):
    for attr in ("device_id", "mac_address"):
        value = getattr(conn, attr, None)
        if isinstance(value, str) and value:
            return value.strip().lower(), attr
    try:
        headers = getattr(conn, "headers", None)
        if isinstance(headers, dict):
            value = headers.get("device-id") or headers.get("device_id")
            if isinstance(value, str) and value:
                return value.strip().lower(), "headers.device-id"
    except Exception:
        pass
    return None, None


def _session_of(conn):
    for attr in ("session_id", "sessionId"):
        value = getattr(conn, attr, None)
        if isinstance(value, str) and value:
            return value
    return "nosession-" + str(id(conn))


def _vad_state_of(conn):
    """VAD 返回后连接上的状态；属性不存在记 None。"""
    hcv = getattr(conn, "client_have_voice", None)
    cvs = getattr(conn, "client_voice_stop", None)
    return (hcv if isinstance(hcv, bool) else None, cvs if isinstance(cvs, bool) else None)


# ------------------------- session -------------------------
class _Session:
    def __init__(self, cfg, session_id, mac, mac_source):
        self.cfg = cfg
        self.session_id = session_id
        self.mac = mac
        self.mac_source = mac_source
        self.q = queue.Queue(maxsize=QUEUE_MAX)     # PCM 写入事件
        self.vq = queue.Queue(maxsize=VAD_QUEUE_MAX)  # VAD 结果事件（独立到达）
        self.lock = threading.Lock()
        self.created_wall = _now()
        self.created_mono = time.monotonic()
        self.seen_frames = self.seen_bytes = 0
        self.queued_frames = self.queued_bytes = 0
        self.written_frames = self.written_bytes = 0
        self.dropped_frames = self.dropped_bytes = 0
        self.rejected_frames = self.rejected_bytes = 0
        self.write_failed_frames = self.write_failed_bytes = 0
        self.vad_true = self.vad_false = 0
        self.vad_unrecorded = 0
        self.vad_after_stop = 0
        self.vad_events_written = 0
        self.vad_events_dropped = 0     # VAD 事件入队失败
        self.vad_events_late = 0        # 收尾后才到的 VAD 事件（单独计数，不静默消失）
        self.vad_events_orphan = 0      # 没有对应帧的 VAD 事件
        self.per_second = {}
        self.gaps = []
        self.drops = []
        self.timeline_tail = []
        self.vad_tail = []
        self.timeline_lines = 0
        self.timeline_truncated = False
        self.first_wall = self.first_mono = None
        self.last_wall = self.last_mono = None
        self.next_seq = 0
        self.pending_fifo = deque(maxlen=PENDING_MAX)   # 按序配对：pre 入队、post 出队
        self.pending_overflow = 0
        self.stop_reason = None
        self.stop_event = threading.Event()
        self.thread = None
        self.paths = {}
        self.failed = False
        self.finalized = False
        self._grace_until = None
        self._pcm = None
        self._tl = None
        self.status_text = "created"

    def _base(self):
        stamp = time.strftime("%Y%m%d-%H%M%S", time.localtime(self.created_wall))
        mac_short = self.mac.replace(":", "")[-6:]
        return os.path.join(self.cfg["dir"], "%s-%s-%s" % (stamp, mac_short, self.session_id[:8]))

    def _open_0600(self, suffix, text=False):
        path = self._base() + suffix
        fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        handle = os.fdopen(fd, "w", encoding="utf-8") if text else os.fdopen(fd, "wb")
        self.paths[suffix.lstrip(".")] = path
        return handle

    def deadline_reason(self):
        if _now() >= self.cfg["until"]:
            return "expired"
        with _LOCK:
            deadline = _GLOBAL["window_deadline_mono"]
            decoded = _GLOBAL["decoded_ms"]
            gbytes = _GLOBAL["bytes"]
        if deadline is not None and time.monotonic() >= deadline:
            return "window"
        if decoded >= self.cfg["max_seconds"] * 1000:
            return "decoded_budget"
        if gbytes >= self.cfg["max_bytes"]:
            return "bytes_budget"
        return None

    def push_pending(self, item):
        """pre→post 按序配对（调用方已持锁）。FIFO 满则丢最旧并计数。"""
        if len(self.pending_fifo) >= PENDING_MAX:
            self.pending_overflow += 1
            self.pending_fifo.popleft()
        self.pending_fifo.append(item)

    def stop(self, reason):
        with self.lock:
            if self.stop_reason is None:
                self.stop_reason = reason
        self.stop_event.set()

    def snapshot(self):
        with self.lock:
            return {
                "session_id": self.session_id, "mac": self.mac, "mac_source": self.mac_source,
                "status": self.status_text, "stopped": self.stop_reason, "failed": self.failed,
                "seen": [self.seen_frames, self.seen_bytes],
                "queued": [self.queued_frames, self.queued_bytes],
                "written": [self.written_frames, self.written_bytes],
                "dropped": [self.dropped_frames, self.dropped_bytes],
                "rejected": [self.rejected_frames, self.rejected_bytes],
                "write_failed": [self.write_failed_frames, self.write_failed_bytes],
                "vad_true": self.vad_true, "vad_false": self.vad_false,
                "vad_unrecorded": self.vad_unrecorded, "vad_after_stop": self.vad_after_stop,
                "vad_events_written": self.vad_events_written,
                "vad_events_dropped": self.vad_events_dropped,
                "vad_events_late": self.vad_events_late,
                "vad_events_orphan": self.vad_events_orphan,
                "pending_overflow": self.pending_overflow,
                "decoded_ms_written": int(self.written_bytes * 1000 / (RATE * CHANNELS * 2)),
                "first_wall": self.first_wall, "first_mono": self.first_mono,
                "last_wall": self.last_wall, "last_mono": self.last_mono,
                "timeline_lines": self.timeline_lines, "timeline_truncated": self.timeline_truncated,
                "drops": list(self.drops[-50:]),
                "per_second": dict(self.per_second),
                "gaps": list(self.gaps),
                "timeline_tail": list(self.timeline_tail),
                "vad_tail": list(self.vad_tail),
                "paths": dict(self.paths),
            }

    def _meta_payload(self, reason):
        snap = self.snapshot()
        with _LOCK:
            g = dict(_GLOBAL)
        return {
            "kind": "aitoy-audio-capture", "version": 2,
            "note": "云端实际收到的已解码 PCM（VAD 前观察）；非板端 ADC 原始录音；不含 TTS",
            "reason": reason, "mac": self.mac, "mac_source": self.mac_source,
            "session_id": self.session_id,
            "sample_rate": RATE, "channels": CHANNELS, "sample_width": 2,
            "wav_encoding": "16-bit little-endian",
            "limits": {"max_seconds": self.cfg["max_seconds"], "max_bytes": self.cfg["max_bytes"],
                       "max_sessions": self.cfg["max_sessions"],
                       "hard_max_seconds": HARD_MAX_SECONDS, "hard_max_bytes": HARD_MAX_BYTES,
                       "hard_max_sessions": HARD_MAX_SESSIONS,
                       "until": self.cfg["until"], "clamped": self.cfg["clamped"],
                       "env_ignored": self.cfg["env_ignored"]},
            "window": {"first_mono": g["first_mono"], "window_deadline_mono": g["window_deadline_mono"],
                       "decoded_ms_global": g["decoded_ms"], "bytes_global": g["bytes"]},
            "counters": snap,
            "packets_per_second": snap["per_second"],
            "gaps": snap["gaps"],
            "timeline_tail": snap["timeline_tail"],
            "vad_tail": snap["vad_tail"],
            "join_note": "PCM 写入事件(event=pcm)与 VAD 结果事件(event=vad)分别落盘，离线按 seq 合并；未配对/VAD 事件丢失见 counters.vad_events_*",
            "gaps_note": "有空洞时 WAV 拼接时长不等于墙钟时长，以 packets_per_second/gaps/timeline 为准",
            "disk_note": "max_bytes 是 PCM 负载预算（写入 .pcm 的字节）；磁盘另有同尺寸 .wav 与 meta/timeline，峰值约 2 倍负载",
            "vad_note": "client_have_voice/client_voice_stop 取不到时为 null（该版本连接对象没有该属性）",
            "capture_vs_chain": "drops/write_failed > 0 只表示取证缺失，不代表主链丢音频",
        }

    def _write_json_0600(self, path, payload):
        tmp = path + ".tmp"
        fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(payload, fh, ensure_ascii=False, indent=1)
        os.replace(tmp, path)

    def _meta(self, reason):
        path = self.paths.get("meta.json")
        if not path:
            return
        try:
            self._write_json_0600(path, self._meta_payload(reason))
        except Exception:
            _note_error("meta_write")

    def _append_timeline(self, row):
        if self._tl is None:
            return
        try:
            if self.timeline_lines >= TIMELINE_MAX_LINES:
                self.timeline_truncated = True
                return
            self._tl.write(json.dumps(row, ensure_ascii=False) + "\n")
            self.timeline_lines += 1
            if row.get("event") == "pcm":
                with self.lock:
                    self.timeline_tail.append(row)
                    if len(self.timeline_tail) > TIMELINE_TAIL_KEEP:
                        del self.timeline_tail[0]
        except Exception:
            _note_error("timeline_write")

    def _pcm_row(self, seq, wall, mono, size, status, offset):
        """PCM 写入事件（不含 VAD 结果——VAD 结果由 _vad_row 单独落，离线按 seq join）。"""
        return {"event": "pcm", "seq": seq, "wall": wall, "mono": mono, "bytes": size,
                "status": status, "sample_offset": offset}

    def _vad_row(self, ev, late):
        row = {"event": "vad", "seq": ev.get("seq"), "wall": ev.get("wall"), "mono": ev.get("mono"),
               "have_voice": ev.get("have_voice"), "client_have_voice": ev.get("client_have_voice"),
               "client_voice_stop": ev.get("client_voice_stop"), "recorded": bool(ev.get("recorded")),
               "late": bool(late)}
        with self.lock:
            self.vad_events_written += 1
            self.vad_tail.append(row)
            if len(self.vad_tail) > TIMELINE_TAIL_KEEP:
                del self.vad_tail[0]
        return row

    def _open_files(self):
        try:
            os.makedirs(self.cfg["dir"], mode=0o700, exist_ok=True)
            try:
                os.chmod(self.cfg["dir"], 0o700)
            except Exception:
                pass
            self._pcm = self._open_0600(".pcm")
            self._tl = self._open_0600(".timeline.jsonl", text=True)
            self.paths["wav"] = self._base() + ".wav"
            self.paths["meta.json"] = self._base() + ".meta.json"
            self.status_text = "active"
            self._meta("started")
            if self.cfg["verbose"]:
                print("[aitoy-audio-capture] armed session=%s mac=%s until=%s dir=%s"
                      % (self.session_id[:8], self.mac,
                         time.strftime("%F %T", time.localtime(self.cfg["until"])), self.cfg["dir"]),
                      flush=True)
            return True
        except Exception:
            self.failed = True
            self.status_text = "open_failed"
            _note_error("open_files")
            return False

    def _finalize(self):
        if self.finalized:
            return
        self.finalized = True
        if self._pcm is not None:
            try:
                self._pcm.flush()
                self._pcm.close()
            except Exception:
                _note_error("pcm_close")
            self._pcm = None
        if self._tl is not None:
            try:
                self._tl.flush()
                self._tl.close()
            except Exception:
                _note_error("timeline_close")
            self._tl = None
        try:
            pcm_path = self.paths.get("pcm")
            wav_path = self.paths.get("wav")
            if pcm_path and wav_path and os.path.exists(pcm_path):
                fd = os.open(wav_path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
                with os.fdopen(fd, "wb") as raw:
                    with wave.open(raw, "wb") as wf:
                        wf.setnchannels(CHANNELS)
                        wf.setsampwidth(2)
                        wf.setframerate(RATE)
                        with open(pcm_path, "rb") as src:
                            while True:
                                chunk = src.read(1 << 16)
                                if not chunk:
                                    break
                                wf.writeframes(chunk)
        except Exception:
            _note_error("wav_finalize")
        self.status_text = "stopped"
        self._meta("stopped")
        if self.cfg["verbose"]:
            snap = self.snapshot()
            print("[aitoy-audio-capture] stopped session=%s reason=%s written=%s bytes=%s wav=%s"
                  % (self.session_id[:8], self.stop_reason, snap["written"][0], snap["written"][1],
                     self.paths.get("wav")), flush=True)

    def _worker(self):
        if not self._open_files():
            self.stop("open_failed")
        last_meta = time.monotonic()
        while True:
            try:
                item = self.q.get(timeout=WORKER_TICK)
            except queue.Empty:
                item = None
            if item is not None:
                seq, data, wall, mono = item
                status = "written"
                offset = self.written_bytes // (2 * CHANNELS)
                try:
                    self._pcm.write(data)
                    self._pcm.flush()
                    with self.lock:
                        self.written_frames += 1
                        self.written_bytes += len(data)
                except Exception:
                    status = "write_failed"
                    with self.lock:
                        self.write_failed_frames += 1
                        self.write_failed_bytes += len(data)
                    _note_error("pcm_write")
                self._append_timeline(self._pcm_row(seq, wall, mono, len(data), status, offset))
            self._drain_vad(late=self.stop_event.is_set())
            reason = self.deadline_reason()
            if reason is not None:
                self.stop(reason)
            now = time.monotonic()
            if now - last_meta >= META_FLUSH_INTERVAL:
                self._meta("periodic")
                last_meta = now
            if self.stop_event.is_set() and self.q.empty():
                if self._grace_until is None:
                    self._grace_until = time.monotonic() + VAD_GRACE
                self._drain_vad(late=True)
                if time.monotonic() >= self._grace_until:
                    break
        self._drain_vad(late=True)
        self._finalize()

    def _drain_vad(self, late=False):
        """把 VAD 结果事件落时间线（与 PCM 事件无关，按 seq 离线合并）。"""
        while True:
            try:
                ev = self.vq.get_nowait()
            except queue.Empty:
                return
            try:
                self._append_timeline(self._vad_row(ev, late))
            except Exception:
                _note_error("vad_row")


def _note_error(where):
    global _ERRORS, _LAST_ERROR
    with _LOCK:
        _ERRORS += 1
        _LAST_ERROR = where


# ------------------------- 会话获取（热路径：零文件 I/O）-------------------------
def _ensure_window_started(mono_now):
    with _LOCK:
        if _GLOBAL["first_mono"] is None:
            cfg = _config()
            _GLOBAL["first_mono"] = mono_now
            _GLOBAL["window_deadline_mono"] = mono_now + (cfg["max_seconds"] if cfg else HARD_MAX_SECONDS)
        return _GLOBAL["window_deadline_mono"]


def _state_for_new(conn):
    global _SESSIONS_USED, _OPEN_FAILED
    cfg = _config()
    if cfg is None or _OPEN_FAILED:
        return None
    if _now() >= cfg["until"]:
        return None
    with _LOCK:
        deadline = _GLOBAL["window_deadline_mono"]
    if deadline is not None and time.monotonic() >= deadline:
        return None
    mac, mac_source = _mac_of(conn)
    if mac is None or mac != cfg["mac"]:
        return None
    sid = _session_of(conn)
    with _LOCK:
        st = _STATES.get(sid)
        if st is not None:
            return st
        if _SESSIONS_USED >= cfg["max_sessions"]:
            return None
        st = _Session(cfg, sid, mac, mac_source)
        _STATES[sid] = st
        _SESSIONS_USED += 1
    st.thread = threading.Thread(target=st._worker, name="aitoy-audio-capture", daemon=True)
    st.thread.start()
    return st


def _state_existing(conn):
    cfg = _config()
    if cfg is None:
        return None
    mac, _src = _mac_of(conn)
    if mac is None or mac != cfg["mac"]:
        return None
    with _LOCK:
        return _STATES.get(_session_of(conn))


def observe_pre_vad(conn, pcm_frame):
    """VAD 前：MAC 判断 + 短锁计数 + 有界 put_nowait（零文件 I/O）。"""
    try:
        if not pcm_frame:
            return None
        st = _state_existing(conn)
        if st is None:
            st = _state_for_new(conn)
        if st is None or st.stop_event.is_set():
            return None
        data = pcm_frame if isinstance(pcm_frame, bytes) else bytes(pcm_frame)
        size = len(data)
        frame_ms = int((size // 2 // CHANNELS) * 1000 / RATE)
        now_wall, now_mono = _now(), time.monotonic()
        _ensure_window_started(now_mono)
        reason = st.deadline_reason()
        if reason is None:
            with _LOCK:
                if _GLOBAL["decoded_ms"] + frame_ms > st.cfg["max_seconds"] * 1000:
                    reason = "decoded_budget"
                elif _GLOBAL["bytes"] + size > st.cfg["max_bytes"]:
                    reason = "bytes_budget"
        if reason is not None:
            with st.lock:
                seq_rej = st.next_seq
                st.next_seq += 1
                st.rejected_frames += 1
                st.rejected_bytes += size
                st.drops.append({"seq": seq_rej, "wall": now_wall, "bytes": size, "reason": reason})
                st.push_pending((seq_rej, now_wall, now_mono, size, False))   # 未录音观察，VAD 仍可落盘
            st.stop(reason)
            return None
        with st.lock:
            seq = st.next_seq
            st.next_seq += 1
            st.seen_frames += 1
            st.seen_bytes += size
            if st.last_mono is not None and (now_mono - st.last_mono) > 0.25:
                st.gaps.append({"at": now_wall, "gap_ms": int((now_mono - st.last_mono) * 1000)})
            if st.first_wall is None:
                st.first_wall, st.first_mono = now_wall, now_mono
            st.last_wall, st.last_mono = now_wall, now_mono
            bucket = time.strftime("%H:%M:%S", time.localtime(now_wall))
            st.per_second[bucket] = st.per_second.get(bucket, 0) + 1
        with _LOCK:
            _GLOBAL["decoded_ms"] += frame_ms
            _GLOBAL["bytes"] += size
        try:
            st.q.put_nowait((seq, data, now_wall, now_mono))
            with st.lock:
                st.queued_frames += 1
                st.queued_bytes += size
                st.push_pending((seq, now_wall, now_mono, size, True))
        except queue.Full:
            with st.lock:
                st.dropped_frames += 1
                st.dropped_bytes += size
                st.drops.append({"seq": seq, "wall": now_wall, "bytes": size, "reason": "queue_full"})
                st.push_pending((seq, now_wall, now_mono, size, False))
        return None
    except Exception:
        _note_error("observe_pre_vad")
        return None


def observe_post_vad(conn, have_voice):
    """VAD 后：只记录；不创建会话/文件；停止后只计入 vad_after_stop。"""
    try:
        st = _state_existing(conn)
        if st is None:
            return None
        hcv, cvs = _vad_state_of(conn)
        with st.lock:
            pending = st.pending_fifo.popleft() if st.pending_fifo else None
            if pending is None:
                seq, recorded = None, False
                st.vad_events_orphan += 1
                if st.stop_event.is_set():
                    st.vad_after_stop += 1
            else:
                seq, recorded = pending[0], bool(pending[4])
            if recorded:
                if have_voice:
                    st.vad_true += 1
                else:
                    st.vad_false += 1
            else:
                st.vad_unrecorded += 1
        ev = {"seq": seq, "wall": _now(), "mono": time.monotonic(), "have_voice": bool(have_voice),
              "client_have_voice": hcv, "client_voice_stop": cvs, "recorded": recorded}
        with st.lock:
            closed = st.finalized
        if closed:
            with st.lock:
                st.vad_events_late += 1     # 收尾后才到：单独计数，不静默消失
            return None
        try:
            st.vq.put_nowait(ev)
        except queue.Full:
            with st.lock:
                st.vad_events_dropped += 1
        return None
    except Exception:
        _note_error("observe_post_vad")
        return None


# ------------------------- 收尾 -------------------------
def finalize_all(reason="manual"):
    with _LOCK:
        states = list(_STATES.values())
    for st in states:
        try:
            st.stop(reason)
            if st.thread is not None:
                st.thread.join(timeout=3.0)
        except Exception:
            _note_error("finalize_all")
    return status()


atexit.register(lambda: finalize_all("process_exit"))
