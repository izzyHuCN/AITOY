"""aitoy_music_route.py —— AITOY「音乐点播」候选路由（在线随机点播版，默认关闭、未部署）

本轮（2026-10-14，任务 ④）把「固定取第一首」改成**每次点播都做在线查询 + 有界 offset 随机抽样**。
行为与真实抽样范围见同目录 RANDOM_SELECTION_DESIGN.md；证据见
evidence/jamendo-calibration-round2-20261014.txt（标签语义）、evidence/jamendo-api-verify-20261014.txt（鉴权/流）
与 evidence/jamendo-calibration-round3-20261014.txt / .json（安静类 tags=chillout，2026-10-14 第三轮）。

调研结论（证据见同目录 DESIGN_MUSIC.md；本文件不在服务器上，未挂载、未启用）：
  * 音乐音频**不需要**交给角色 TTS，也不需要歌词。下发走的是现役 TTS 队列的
    ContentType.FILE 分支：
        core/providers/tts/base.py:393-399
        elif ContentType.FILE == message.content_type:
            self._process_remaining_text_stream(opus_handler=self.handle_opus)
            self._process_audio_file_stream(tts_file, callback=self.handle_opus)
  * 所以「播放音乐」= 往 conn.tts.tts_text_queue 放一条
        TTSMessageDTO(sentence_id=..., sentence_type=SentenceType.MIDDLE,
                      content_type=ContentType.FILE, content_file=<本地文件路径>)
    上游现役实现就是这么做的：plugins_func/functions/play_music.py:215-222。
  * opus 编码参数（24000Hz 默认 / 单声道 / 16bit / 60ms 帧）全部由框架负责：
        core/providers/tts/base.py:307-313  OpusEncoderUtils(sample_rate=conn.sample_rate, channels=1, frame_size_ms=60)
        core/utils/util.py:346-390        pcm_to_data_stream(... frame_duration=60 ...)
        core/handle/sendAudioHandle.py:16 AUDIO_FRAME_DURATION = 60
    本模块**不碰** opus，只保证交付一个 ffmpeg 生成、已截到 <=30s 的 wav。

随机抽样（Jamendo 没有 random 排序、返回头没有总数：results_count 只是本次返回条数）：
  * 只有 limit（最大 200）与 offset 可用，唯一分页线索是 headers.next；
  * 每首歌最多 AITOY_MUSIC_MAX_PROBE（默认 3）次 HTTP：① 在 [0, 采样上界] 内随机取 offset
    拉一页 → 该页**过滤后为空**则 ② 把 offset 折半再试 → 仍空则 ③ 取 offset=0；
  * 过滤后按注入种子（AITOY_MUSIC_RANDOM_SEED）的 random.Random 均匀选一首，绝不是 tracks[0]；
  * 「已知非空的最大 offset」按查询键记在进程内（_PROBE_META），用于收窄/放宽下次的采样上界；
  * **实际抽样范围 = offset ∈ [0, observed_ceiling]（另有 AITOY_MUSIC_MAX_OFFSET_CEILING 硬上限），
    不是全库均匀随机，也拿不到库总数** —— 任何文档/日志/汇报都不得写成「全库随机」。
  * 上界不是硬编码 40：冷启动从 40 起，之后由**真实分页观察**驱动扩张/收窄
    （满页 => ×2 扩张；非 0 offset 的短页 => 直接定出结果集总数；空页 => 收窄），
    上限 = AITOY_MUSIC_MAX_OFFSET_CEILING（默认 2000）。台账每首一行如实记录
    采样范围、依据（range_basis）、已验证下界与（若有）短页定出的总数。
  * 为什么不用官方 fullcount（2026-10-14 两次授权 GET，evidence/jamendo-fullcount-round4-20261014.txt）：
    本账户 /tracks 的 fullcount=true **既不给 results_fullcount，还会把该次响应的 results
    打成空集**（同条件 limit=2&offset=46 却有 2 条）=> 生产路径绝不发 fullcount。

不做什么（严格边界）：
  * 不使用公共测试 client_id（缺失即不命中并写一条日志）。
  * 不批量下载曲库、不把音乐做成离线资源包（临时文件一律删除，见 sweep()）。
  * **不缓存 audio 直链**：from= 带时效令牌；缓存里只留标签/分页元数据（TTL 600-900s），
    每次播放现取（selftest D19/D24 有断言）。
  * 解析不出已知曲风/情绪时**明确说一句且不发任何 HTTP**（不假装支持，不静默降级）。
  * 曲风+情绪组合查询 0 结果时**如实说一句**，不偷偷换类别、不放本地备曲。
  * 不对音乐套角色 TTS 的 pitch/voice_fx：edge.py 的滤镜链只作用于 TEXT 合成，
    FILE 分支完全绕开它（patches/edge_tts_postprocess.py:11-26）。引导语 TEXT 仍走角色声音。

清理与防串音（只读调研 Q4 的落点）：
  * 子进程：所有 ffmpeg 句柄登记在 state["procs"]；正常/超时在 finally 里摘登记，
    **取消（CancelledError）也在 trim_to_wav 里先 kill()+wait() 再抛出**（旧写法只摘登记
    不杀进程 => _supersede 的 kill_all_procs 找不到它，ffmpeg 变孤儿继续写 wav）。
  * 流/队列：停止 = conn.clear_queues() + 设备侧 tts stop + sentence_id 轮换
    （core/handle/abortHandle.py:9-19、core/connection.py:1686-1697、
      core/handle/sendAudioHandle.py:23 与 core/providers/tts/base.py:375/379 的丢弃规则）。
  * 回合有效性：受理时记下本回合标识（本模块 generation + conn.sentence_id +
    **主链共享世代 conn._aitoy_lighting_generation**，见 GEN_ATTR/_claim_shared_gen），
    网络查询/下载/转码/发 STT 之后逐次复核；失效就丢弃旧结果、不覆盖新 sid、
    不把旧结果回给 LLM。已被受理的输入即便随后被淘汰，也返回 True（不回落给角色 LLM）。
  * 文件：交付给队列的 wav 放在 tts.output_file 下（base.py:40
    self.output_file = config.get("output_dir", "tmp/")），交给框架的 delete_audio_file
    逻辑删除（base.py:541-547）；**绝不在交付后立刻 unlink**——TTS 线程可能还在读它，
    提前删除会变成 pydub 读文件异常 = 句柄/串音事故。本模块只清理「没交付出去」的残留：
    未交付的 wav 在生成时就登记进 state["files"]，取消/异常时删掉并摘登记；
    一旦 _put(FILE) 交付成功立刻摘登记（所有权移交框架，交给 delete_audio_file/sweep）。
"""

from __future__ import annotations

import asyncio
import contextvars
import json
import os
import random
import re
import time
import uuid
from pathlib import Path
from typing import Any, Callable, Dict, List, Optional, Sequence, Tuple

try:
    from loguru import logger
except Exception:  # pragma: no cover - 离线自测环境没有 loguru 时的降级
    import logging

    class _StdlibLoguruShim:
        """把本模块统一使用的 loguru `{}` 占位降级到 stdlib logging。

        stdlib logging 是 %-style：把 `{}` 占位连同参数交给它，会在 emit 阶段抛
        TypeError("not all arguments converted during string formatting") 并打印整段
        "Logging error" 堆栈，把真正的现场淹没。这里只转换格式，不改级别、不改输出目标。
        """

        __slots__ = ("_base",)

        def __init__(self, base):
            self._base = base

        @staticmethod
        def _render(msg, args):
            if not args:
                return msg
            try:
                return str(msg).format(*args)
            except Exception:
                return "%s %r" % (msg, args)

        def _log(self, level, msg, args):
            self._base.log(level, self._render(msg, args))

        def debug(self, msg, *args):
            self._log(logging.DEBUG, msg, args)

        def info(self, msg, *args):
            self._log(logging.INFO, msg, args)

        def warning(self, msg, *args):
            self._log(logging.WARNING, msg, args)

        def error(self, msg, *args):
            self._log(logging.ERROR, msg, args)

        def critical(self, msg, *args):
            self._log(logging.CRITICAL, msg, args)

        def exception(self, msg, *args):
            self._base.exception(self._render(msg, args))

    logger = _StdlibLoguruShim(logging.getLogger("aitoy_music"))

TAG = "aitoy_music"

# 脱敏：httpx 的异常文本里含**带 client_id 的完整 URL**，而 loguru 的 {} 与 str.format
# 都不做任何过滤 => 任何要落日志或进返回值的异常文本先过这里。
_REDACT_URL = re.compile(r"(?i)https?://[^\s'\"<>]+")
_REDACT_PARAM = re.compile(r"(?i)\b(client_id|from|access_token|refresh_token|token)=[^&\s]*")


def redact(text: Any) -> str:
    """把 URL 与凭据参数换成占位符，只保留「哪里失败」的可用信息（不落明文凭据）。"""
    out = str(text)
    out = _REDACT_URL.sub("https://<redacted>", out)
    out = _REDACT_PARAM.sub(lambda m: "%s=<redacted>" % m.group(1), out)
    return out


# --------------------------------------------------------------------------
# 开关 / 白名单（照抄现役 patches/aitoy_local_route.py:24-93 的 fail-closed 模式）
# --------------------------------------------------------------------------
ENV_SWITCH = "AITOY_MUSIC"
ENV_AGENT = "AITOY_MUSIC_AGENT"
ENV_CLIENT_ID = "AITOY_JAMENDO_CLIENT_ID"
ENV_LEDGER = "AITOY_MUSIC_LEDGER"
ENV_DIR = "AITOY_MUSIC_DIR"
ENV_MAX_SECONDS = "AITOY_MUSIC_MAX_SECONDS"
ENV_FETCH_TIMEOUT = "AITOY_MUSIC_FETCH_TIMEOUT"
ENV_DOWNLOAD_TIMEOUT = "AITOY_MUSIC_DOWNLOAD_TIMEOUT"
ENV_STRICT_DOWNLOAD = "AITOY_MUSIC_STRICT_DOWNLOAD"  # =1 时严格遵守 audiodownload_allowed（缺字段视为不准）
ENV_LICENSE_ALLOW = "AITOY_MUSIC_LICENSE_ALLOW"  # 逗号分隔的 CC 许可 id 白名单（by,by-sa,...）；默认空 = 不过滤

# ---- 本轮（④ 在线随机点播）新增的可配置项，全部有默认值 ----------------------
ENV_PAGE_LIMIT = "AITOY_MUSIC_PAGE_LIMIT"          # 默认 20；硬上限 200（Jamendo limit 最大 200）
ENV_MAX_PROBE = "AITOY_MUSIC_MAX_PROBE"            # 默认 3；硬上限 5（每首歌最多几次 HTTP）
ENV_RECENT_AVOID = "AITOY_MUSIC_RECENT_AVOID"      # 默认 5；硬上限 20（换一首避开最近 N 首）
ENV_RANDOM_SEED = "AITOY_MUSIC_RANDOM_SEED"        # 仅测试用：注入固定种子 => 选曲/offset 可复现

ENV_TARGET_MACS = "AITOY_TARGET_MACS"
# 旧测试板 MAC：env 缺失时**唯一**的回退值（绝不 fail-open 放行任意设备）
TARGET_MAC = "d0:cf:13:31:63:d4"
DEFAULT_TARGET_MACS = ("d0:cf:13:31:63:d4",)


def target_macs() -> Tuple[str, ...]:
    """目标板 MAC 白名单，来自 AITOY_TARGET_MACS（逗号分隔，小写比较）。

    2026-10-19 修复（换板即全静默的根因）：以前这里只硬编码一个 MAC，换板后本模块在
    第一道门就 return False **且不写任何日志**，表现成"音乐/新闻/天气一起坏了、日志一条
    没有"。现在由运维注入白名单；env 缺失（或全空）时只回退旧测试板 MAC，绝不放行任意
    设备。拦截分支会打 `skip mac=` 一行，换板立刻可从日志看出来。
    """
    raw = (os.environ.get(ENV_TARGET_MACS) or "").strip()
    items = tuple(x.strip().lower() for x in raw.split(",") if x.strip())
    return items or DEFAULT_TARGET_MACS


AGENT_WHITELIST = ("ag_rabbit_r26_zh", "ag_rabbit_r26_en", "ag_rabbit_r26_es")

TRUTHY = ("1", "true", "yes", "on")

DEFAULT_MAX_SECONDS = 30
# 2026-10-19 B3：原来是 30（"需求硬上限"），导致任何 env 都改不上去，用户听到的是"放一半没了"。
# docs\云音乐体验与控制需求_20261014.md:3 要求"完整播放"，300s 只是防呆上限；实际值由
# AITOY_MUSIC_MAX_SECONDS 控制（容器先设 60 试听），未设时仍回落 DEFAULT_MAX_SECONDS=30。
HARD_MAX_SECONDS = 300  # 防呆上限（不是需求上限）：env 可以调到 300 秒，超过按 300 截
DEFAULT_LEDGER = "data/aitoy_music_ledger.jsonl"
DEFAULT_FETCH_TIMEOUT = 6.0
# 2026-10-19 B4：12.0 是"下载墙"，而台账实测 download 4837–11847ms、ready 6405–17882ms，
# 贴墙即整回合失败。放宽到 25s 并允许一次换源重试（见 _play_async）。
DEFAULT_DOWNLOAD_TIMEOUT = 25.0
MAX_DOWNLOAD_BYTES = 6 * 1024 * 1024
MAX_TITLE_CHARS = 40
JAMENDO_MIN_INTERVAL = 5.0           # 默认 5s（Jamendo 侧建议的最小间隔）；可用 env 覆盖，自测里设为 0
HARD_MAX_MIN_INTERVAL = 60.0
# 被最小调用间隔（限流窗口）挡住时，最多静等多少秒去凑齐本次探测（0 = 不等待，直接如实放弃）。
# 5 秒是 Jamendo 侧建议的最小间隔；这里只等一个窗口，不做长时间重试。
PROBE_MAX_WAIT = 5.0

# ---- 分页 / 抽样参数（默认值 + 硬上限；env 只能收紧或在上限内调整）----------
DEFAULT_PAGE_LIMIT = 20
HARD_PAGE_LIMIT = 200          # Jamendo 文档：limit 最大 200（evidence/jamendo-calibration-round2-20261014.txt:31）
DEFAULT_MAX_PROBE = 3
HARD_MAX_PROBE = 5             # 默认 3：随机 offset / 折半 / offset=0
HARD_MAX_PROBE_OFFSET = 200    # 任务书要求「最多 3 次 HTTP（可 env 配置）」，这里给一个明白的上限
DEFAULT_RECENT_AVOID = 5
HARD_RECENT_AVOID = 20
# 抽样上界（offset 随机范围的上限）**不是库总数**，只是「本进程已验证到的 offset 范围」：
#   冷启动 = DEFAULT_OFFSET_CEILING；随后由真实分页观察驱动扩张/收窄（见 _record_observation）。
# 库总数为什么拿不到（2026-10-14 两次授权 GET，evidence/jamendo-fullcount-round4-20261014.txt）：
#   /tracks 的 fullcount=true 在本账户下既不给 headers.results_fullcount，还会把该次响应的
#   results 打成空集（同条件 limit=2&offset=46 却有 2 条）=> 生产路径**绝不发 fullcount**，
#   退化为有界探索：满页 => 上界扩张；非 0 offset 的短页 => 定为总数；空页 => 上界收窄。
DEFAULT_OFFSET_CEILING = 40    # 冷启动抽样上界；不是库总数（第一首歌之后就会被真实观察顶大）
MAX_OFFSET_CEILING = 2000      # 观察驱动扩张的硬上限；env AITOY_MUSIC_MAX_OFFSET_CEILING ∈ [40, 2000]
WIDEN_AFTER = 3                # 连续 N 次抽到上界附近（命中 ≈ 上界）就把上界 ×2（有上限）
GROWTH_FACTOR = 2              # 满页观察 => 采样上界至少 ×2（观察驱动扩张）
# 空页只是**有时效的弱观察**（2026-10-15 容器内实测：同一参数 40 秒内 2 条 ↔ 0 条交替）：
#   * 单次空页不得把采样范围永久钉死，也不得抹掉已验证过的范围；
#   * 只在 TTL 内作为「跨页随机」的短时参考，过期即回落（成功证据永不遗忘）；
#   * 这里**不增加任何 HTTP**：过期只是换一个采样上界，探测预算（budget）不变。
EMPTY_HINT_TTL = 300.0         # 空页观察有效期（秒）；超时后不再收窄采样上界
# 元数据（标签/分页）缓存 TTL：默认取下界 600s，上界 900s；env 只能在 [600, 900] 内调。
# 音频直链**永不缓存** —— 它带时效令牌（见 fetch_page / _meta_only）。
JAMENDO_CACHE_TTL_MIN = 600.0   # 下界：env 调不到更短（元数据至少留 10 分钟）
JAMENDO_CACHE_TTL_MAX = 900.0   # 上界：env 调不到更长
JAMENDO_CACHE_TTL = JAMENDO_CACHE_TTL_MIN  # 默认取下界 600s
ENV_CACHE_TTL = "AITOY_MUSIC_CACHE_TTL"
ENV_MIN_INTERVAL = "AITOY_MUSIC_MIN_INTERVAL"        # 进程级最小调用间隔（秒）；默认 5.0，只给离线自测/校准用

# ---- 本轮（2026-10-15 音量收口）：**仅音乐音频文件**的线性增益 ----------------
# 用户反馈：音乐比对话响得多，并明确「除了 bgm 的音量，其它音量都不用改」。
# 所以这里只做一件事：ffmpeg 产出音乐 wav 时做一次线性衰减（默认 0.25 约 -12.04 dB）。
#   * 不碰设备音量/喇叭（不调用 audio_speaker.set_volume）；
#   * 不碰角色 TTS 的 vol/rate/pitch —— 引导语/问候/失败与停止提示仍是原对话音量；
#   * 不碰任何已有音频素材，也不改写原 mp3（它本来就是交付后即删的临时件）；
#   * 只允许衰减（0.0..1.0）：>1 一律夹到 1.0，**不提供放大**（放大可能削顶）。
ENV_GAIN = "AITOY_MUSIC_GAIN"       # 默认 0.25；范围 [0, 1]；非法/NaN/inf 回落默认值
DEFAULT_MUSIC_GAIN = 0.25           # 试听起点；可按耳听再调：调的是这一个文件的增益，不是设备音量
HARD_MUSIC_GAIN = 1.0               # 上界 = 保持原样（绝不放音）
GAIN_FILTER_FMT = "volume=%.6f"     # ffmpeg af 滤镜；只在 gain < 1.0 时插入命令

# ---- 文案 ------------------------------------------------------------------
# 立即回话 = **真实加载状态**（用户反馈：启动太慢，至少要说明在准备），不谎称已经在放。
# 「十几到二十几秒」不是倒计时、也不是保证上限，是对自己测量的直白复述：
#   2026-10-14 实机台账 timings_ms = probe 3412 + download 11282 + transcode 79 => ready 14775ms；
#   板日志反推 opus 编码 + 首帧下发再 0.5~1.2s（音乐首帧约在请求后 16s 出声，见 ROUND10 报告）。
#   整首 mp3 下载受网络与 12s 下载超时影响，更久是可能的 => 所以说区间、不说准数。
LOADING_ZH = "正在给你找{mood}的音乐，大概要等十几到二十几秒，准备好就播放。"
LOADING_GENRE_ZH = "正在给你找{genre}风格的音乐，大概要等十几到二十几秒，准备好就播放。"
# 超过预估仍未 ready 时**只补一次**的真实进度句（非阻塞；当前回合仍有效且未交付未失败才发）。
SLOW_ZH = "这次加载有点慢，我还在准备。"
SLOW_NOTICE_SECONDS = 25.0  # 预估上界之后仍没 ready 才补一句；<= 0 表示关闭这个提示
NO_RESULT_ZH = "这次在曲库里没找到合适的，过一会儿再点一次吧。"
FAIL_ZH = "音乐这会儿放不了，稍后再试。"
STOPPED_ZH = "好的，已经停了。"
# round12：交付后**始终没有确认到播放帧下发**（上游结束响应没回来 / 文件没被释放）时的如实文案。
# 不说「已经放了」，也不说「网络不好」这种没有证据的话。
RELEASE_TIMEOUT_ZH = "音乐这次没能送到设备上，我先停下了，待会儿再点一次吧。"
# round12：**非交付路径**的收尾（失败句 / 停止句）没得到设备确认时的如实文案。
# 与 RELEASE_TIMEOUT_ZH 分开：那条只属于「音乐已交付但没等到播放帧」。
SETTLE_TIMEOUT_ZH = "我这边收尾没成功，先停下了，待会儿再试一次吧。"
# round12 追加（用户三项补丁之二）：引导字幕在窗口内没能上屏时**音乐不上**。
# 只陈述「没排到它前面」这个事实，不说音乐不好。
INTRO_LATE_ZH = "开场那句话还没送到设备上，这次先不放音乐了，待会儿再点一次吧。"
COMBINE_EMPTY_ZH = "这类风格的曲子我这儿暂时没有，换个别的试试。"
NO_PLAYABLE_ZH = "找到的曲子这会儿都放不了，换一首试试吧。"
ALL_RECENT_ZH = "最近都放过这些了，等会儿再换个新的给你。"
# round11：探测**没跑完预算**（时间不够、请求没发满）时的如实文案 —— 绝不说「没找到」。
PROBE_BUSY_ZH = "我这边查得有点慢，没确认到结果，你过一会儿再说一次吧。"
# round11 复审收口（Codex）：**部分请求失败**时，我们既没查到、也没资格说「库里没有」。
UNCONFIRMED_ZH = "这次没查全，过一会儿再点一次吧。"
# round11 空口承诺守卫：「继续放/接着放」这类**没有对象**的续播请求的如实回答。
# 复审收口（Codex）：本模块没有续播能力，也**没有**「此刻仍在播放」的真实依据
# （state.playing 在交付后一直为真直到 stop/next；一次 FILE 交付不证明设备还在放），
# 所以不再有「正在给你放呢 / 还在给你找呢」这两个分支 —— 一律如实说不能续播。
RESUME_ZH = "我这边还不能接着放上一首，你说想听什么，我重新给你找一首。"
UNKNOWN_MOOD_ZH = "这个心情的曲子我这儿暂时还没有。"
UNKNOWN_GENRE_ZH = "这个曲风我这儿暂时还没有。"
UNKNOWN_BOTH_ZH = "这个曲风我这儿暂时还没有，换个别的试试。"


def enabled() -> bool:
    """总开关：默认关闭。只有 AITOY_MUSIC 显式为真才可能命中。"""
    return (os.environ.get(ENV_SWITCH) or "").strip().lower() in TRUTHY


def _mac(conn) -> str:
    for attr in ("device_id", "mac_address"):
        value = getattr(conn, attr, None)
        if isinstance(value, str) and value:
            return value.strip().lower()
    return ""


def _agent(conn) -> Tuple[str, str]:
    """返回 (agent_id, 来源)。来源只用于日志，不参与判定。"""
    for attr in ("agent_id", "agentId", "agent"):
        value = getattr(conn, attr, None)
        if isinstance(value, str) and value.strip():
            return value.strip(), "conn." + attr
    config = getattr(conn, "config", None)
    if isinstance(config, dict):
        for key in ("agent_id", "agentId"):
            value = config.get(key)
            if isinstance(value, str) and value.strip():
                return value.strip(), "config." + key
        role_id = config.get("role_id")
        if isinstance(role_id, str) and role_id.strip() and role_id.strip().lower() != _mac(conn):
            return role_id.strip(), "config.role_id"
    return "", "none"


def _agent_allowed(conn) -> Tuple[bool, str, str]:
    """fail-closed：标识缺失时必须由 env 显式声明，且声明值要在白名单里。"""
    agent, source = _agent(conn)
    if not agent:
        declared = (os.environ.get(ENV_AGENT) or "").strip()
        if declared and declared in AGENT_WHITELIST:
            return True, declared, "env:" + ENV_AGENT
        return False, "", source
    if agent in AGENT_WHITELIST:
        return True, agent, source
    return False, agent, source


def _language(conn) -> str:
    config = getattr(conn, "config", None)
    if not isinstance(config, dict):
        return "zh"
    try:
        name = (config.get("selected_module") or {}).get("TTS")
        lang = ((config.get("TTS") or {}).get(name) or {}).get("language") or ""
    except Exception:
        return "zh"
    lang = str(lang).lower()
    if lang.startswith("en"):
        return "en"
    if lang.startswith("es"):
        return "es"
    return "zh"


# --------------------------------------------------------------------------
# 可配置项读取（全部有默认值；env 只能在硬上限内调整）
# --------------------------------------------------------------------------
def _env_int(name: str, default: int, low: int = 1, high: Optional[int] = None) -> int:
    try:
        value = int(float((os.environ.get(name) or "").strip() or default))
    except Exception:
        value = default
    value = max(low, value)
    if high is not None:
        value = min(value, high)
    return value


def _env_float(name: str, default: float, low: float, high: float) -> float:
    try:
        value = float((os.environ.get(name) or "").strip() or default)
    except Exception:
        value = default
    return max(low, min(value, high))


# ---- 时钟 / 睡眠 / 探测总预算（round11）-----------------------------------
# 为什么把时间做成两个可替换的钩子：探测的「总时间预算」与「最小调用间隔」都必须在离线
# 自测里可验证，而真等 5 秒 × N 次既慢又不可复现。自测替换 _CLOCK / _SLEEP 就得到一个
# **推进式虚拟时钟**（时间只在我们要求时前进，见 selftest_r11.py 的 VirtualClock）。
_CLOCK = time.time
_SLEEP = asyncio.sleep


def clock_now() -> float:
    """当前时间（epoch 秒）。自测可替换模块级 _CLOCK 得到确定性时钟。"""
    return float(_CLOCK())


async def _sleep(seconds: float) -> None:
    """等待（秒）。自测可替换模块级 _SLEEP，让限流等待不真的花时间。"""
    if seconds <= 0:
        return
    await _SLEEP(seconds)


def probe_total_budget() -> float:
    """一次探测的**总时间预算**（秒）＝ 单次请求超时 × 探测次数上限。

    默认 6.0 × 3 = 18.0s；硬上限 6.0 × 5 = 30.0s。这是本模块给自己定的期限，不是对上游的
    保证：预算内没跑完就如实报 budget，**绝不**谎报「没找到」（round11）。
    """
    return float(DEFAULT_FETCH_TIMEOUT) * float(max_probe())


def page_limit() -> int:
    """每页条数（Jamendo limit），默认 20，硬上限 200。"""
    return _env_int(ENV_PAGE_LIMIT, DEFAULT_PAGE_LIMIT, 1, HARD_PAGE_LIMIT)


def max_probe() -> int:
    """每首歌最多几次 HTTP（offset 探测预算），默认 3，硬上限 5。"""
    return _env_int(ENV_MAX_PROBE, DEFAULT_MAX_PROBE, 1, HARD_MAX_PROBE)


def recent_avoid() -> int:
    """换一首时避开最近 N 首已播曲目，默认 5，硬上限 20。"""
    return _env_int(ENV_RECENT_AVOID, DEFAULT_RECENT_AVOID, 0, HARD_RECENT_AVOID)


def min_interval() -> float:
    """进程级最小调用间隔：默认 5.0s；env 可调（>=0），供离线自测/部署校准使用。"""
    return _env_float(ENV_MIN_INTERVAL, JAMENDO_MIN_INTERVAL, 0.0, HARD_MAX_MIN_INTERVAL)


def cache_ttl() -> float:
    """标签/分页元数据缓存 TTL：默认 600s，env 只能在 [600, 900] 内调。"""
    return _env_float(ENV_CACHE_TTL, JAMENDO_CACHE_TTL, JAMENDO_CACHE_TTL_MIN, JAMENDO_CACHE_TTL_MAX)


def max_offset_ceiling() -> int:
    """采样上界（offset 随机范围上限）的硬上限。**这不是库总数**。"""
    return _env_int("AITOY_MUSIC_MAX_OFFSET_CEILING", MAX_OFFSET_CEILING, DEFAULT_OFFSET_CEILING, 2000)


def rng_factory() -> random.Random:
    """可注入种子的随机数源：AITOY_MUSIC_RANDOM_SEED 仅测试用。"""
    raw = (os.environ.get(ENV_RANDOM_SEED) or "").strip()
    if raw:
        try:
            return random.Random(int(raw, 10))
        except Exception:
            try:
                return random.Random(raw)
            except Exception:
                pass
    return random.Random()


# --------------------------------------------------------------------------
# client_id：只从 env 读；缺失 = 不命中（绝不使用公共测试 id）
# --------------------------------------------------------------------------
_CLIENT_ID_WARNED = [False]


def client_id_or_none() -> Optional[str]:
    value = (os.environ.get(ENV_CLIENT_ID) or "").strip()
    if value:
        return value
    if not _CLIENT_ID_WARNED[0]:
        _CLIENT_ID_WARNED[0] = True
        logger.warning(
            "[aitoy music] {} 未配置：音乐点播不命中（不会回退到任何公共/测试 client_id）",
            ENV_CLIENT_ID,
        )
    return None


# --------------------------------------------------------------------------
# 句法与语义解析（曲风 genre 与 情绪 mood **分别**解析）
#
# 标签语义更正（2026-10-14 第二轮实测，覆盖 round-1 的错误主张）：
#   * tags=      多词用逗号连接 => **AND**（全部命中）
#       实测 tags=funk,jazz 返回的 73209(tags=funk,jazz,jazzfunk) 与
#       710584(tags=funk,jazz,chillout) 两条都同时带两个标签。
#   * fuzzytags= 多词用 + 连接  => **OR**（任一命中）
#       实测 fuzzytags=funk+jazz 返回的 1230403(tags=funk,soul,rnb) 与
#       1157361(tags=pop,electronic,funk) 都不带 jazz。
#   依据：evidence/jamendo-calibration-round2-20261014.txt:7-15（A/B 对照）。
#   本模块用 tags=（AND）做「曲风+情绪」组合；组合 0 结果时如实说明，不静默降级。
# --------------------------------------------------------------------------
STOP_PATTERNS = (
    "停止播放", "停止音乐", "别放了", "不要放了", "别唱了", "关掉音乐", "关掉歌",
    "停止", "停一下", "暂停音乐", "暂停播放", "不听了", "别播了",
)
NEXT_PATTERNS = (
    "换一首", "换一个", "换首歌", "换一首歌", "下一首", "再换一首", "再来一首", "换个音乐",
)
PLAY_VERBS = ("播放", "放", "来", "听", "要")
# round7：PLAY_VERBS 不再用于「裸子串」判句（旧缺陷：句中出现 放/来/要/听 就算点播），
# 保留常量供旧测试与排障引用；真正的句式判据见下方 PLAY_IMPERATIVE_RE。
# 否定式请求词：出现即不算点播请求（宁可漏报成「不命中」，也不误解用户意图）
NEGATED_REQUEST_WORDS = ("不要", "不想", "不用", "别再", "别放", "别提", "没有音乐")
GENERIC_TAGS = ("pop", "easy listening")  # 未指定曲风/情绪时的兜底标签（非「随机全库」）
# ---- round7：唤醒/聊天劫持修复（2026-10-15） --------------------------------
# 旧判据的缺陷：bool(mood) or bool(genre) 单独成立就能返回 play，于是任何含标签词
# 的句子都会被当点播抢答（实测：唤醒词「圣诞兔子」含「圣诞」=> 直接放歌、吃掉问候）。
# 新判据要求 **明确的点播句式** + **明确的点播对象**，并排除假设/转述/否定/音乐讨论。
# 方向偏保守：漏报（不命中，交回正常聊天）是安全的，误抢是 bug。
MUSIC_NOUNS = ("音乐", "歌曲", "歌", "曲子", "曲")
# 「音乐会/音乐节/音乐课…」是活动或场所，不是点播对象：判名词前先屏蔽这些词。
MUSIC_NOUN_MASKS = ("音乐会", "音乐节", "音乐课", "音乐学院", "音乐厅")
# 明确点播句式 ①：祈使/请求（可带礼貌前缀）——「播放音乐」「放一首圣诞音乐」「给我放首歌」。
PLAY_IMPERATIVE_RE = re.compile(
    "^(?:请|麻烦|能否|能不能|可不可以|可以|能|帮我|帮忙|给我|你|您|我){0,3}"
    "(?:播放|放|来|点|唱|播)(?:一?[首段个点些])?"
)
# 明确点播句式 ②：愿望 + 动作词——「我想听点轻快的」「我要听音乐」。
PLAY_DESIRE_VERB_RE = re.compile("(?:我)?(?:想|要)(?:听|放|播放|来|点|唱)")
# 明确点播句式 ③：愿望 + 音乐名词——「我想要一首愤怒的音乐」。
PLAY_DESIRE_RE = re.compile("(?:我)?(?:想|要)")
# 守卫：假设/条件/征询——「如果播放圣诞音乐会怎样」。
SPECULATIVE_MARKERS = (
    "如果", "假如", "要是", "倘若", "假使", "万一",
    "会怎样", "会怎么样", "会如何", "会不会",
)
# 守卫：转述他人话语——「他说放一首音乐」。
QUOTED_SPEECH_RE = re.compile(
    "(?:他|她|它|他们|她们|人家|别人|有人|朋友|妈妈|爸爸|老师|同学|宝宝)说"
)
# 守卫：关于音乐的讨论/提问——「我知道这首歌的名字」。
MUSIC_TALK_MARKERS = ("知道", "叫什么", "名字", "歌词", "谁唱", "是谁", "介绍", "什么意思", "好不好听")
# 「换一首」这类词本身不含音乐：只有整句/结尾命中、音乐专用说法、或「换曲提示词 + 音乐
# 名词」才算 next（否则「我想换一个故事」「这首歌叫什么名字」会被误当一次换曲 HTTP）。
NEXT_MUSIC_ONLY = ("换一首歌", "换首歌", "换个音乐", "下一首", "再换一首", "再来一首")
# 换曲提示词：必须与音乐名词同时出现才作数，单独出现（含「音乐/歌」二字）不算 next。
NEXT_CUE_RE = re.compile("(?:换|再(?:来|放|唱|点|播|换)|下一|下个|别的|另外|其他)")
# stop 判句前先剥掉的尾部语气词（「停止播放吧」这类口语），最多两层。
TAIL_PARTICLES = "吧呗啊呀哪哦呢嘛"

# 曲风（genre）-> Jamendo tag。verified 依据 2026-10-14 三轮真实 GET（round1 鉴权/字段、round2 标签语义、round3 安静类；见 evidence/）。
GENRE_TAGS: Dict[str, Dict[str, Any]] = {
    "放克": {"tags": ["funk"], "verified": True,
             "evidence": "round2 A 组 tags=funk,jazz 两条均带 funk(73209/710584)"},
    "爵士": {"tags": ["jazz"], "verified": True,
             "evidence": "round2 A 组 73209/710584 均带 jazz；round1 15655 tags=nujazz,jazz"},
    "摇滚": {"tags": ["rock"], "verified": True,
             "evidence": "round2 E 组 1204669 tags=pop,country,rock"},
    "电子": {"tags": ["electronic"], "verified": True,
             "evidence": "round2 B 组 1157361 tags=pop,electronic,funk；D 组 9507 tags=electronic,rock,gothic"},
    "钢琴": {"tags": ["piano"], "verified": True,
             "evidence": "round1 26737 tags=chillout,piano,strings（Lead 真机取回）"},
    "民谣": {"tags": ["folk"], "verified": False,
             "evidence": "本轮未做 tags=folk 查询（两轮上限用满），未校准"},
    "国风": {"tags": ["chinese", "traditional"], "verified": False,
             "evidence": "本轮未校准；且自带 AND 语义，风险最高"},
    "圣诞": {"tags": ["christmas"], "verified": False,
             "evidence": "本轮未校准"},
}

# 情绪（mood）-> Jamendo tag（同样带 verified 与依据）。
MOOD_TAGS: Dict[str, Dict[str, Any]] = {
    "轻快": {"tags": ["happy"], "verified": True,
             "evidence": "round2 E 组 tags=happy 返回 2 条(1204669/1157362)（limit=2 截断，非全量）"},
    "欢快": {"tags": ["happy"], "verified": True,
             "evidence": "同「轻快」：round2 E 组 tags=happy 非空"},
    "安静": {"tags": ["chillout"], "verified": True,
             "evidence": "round3 R3-2 tags=chillout 实测非空：26737 Breathe/Tryad（CC BY-SA 2.5）、"
                         "15655 Invisible Walls/Revolution Void（CC BY-NC-ND 3.0）；"
                         "round3 R3-1 fuzzytags=chill+ambient 实测 0 条（不采用该组合）"},
    "轻松": {"tags": ["chillout"], "verified": True,
             "evidence": "同「安静」：round3 R3-2 tags=chillout 非空（2 条）"},
    "舒缓": {"tags": ["chillout"], "verified": True,
             "evidence": "同「安静」：round3 R3-2 tags=chillout 非空（2 条）"},
    "专注": {"tags": ["instrumental"], "verified": False,
             "evidence": "本轮未做 tags=instrumental 单独查询；"
                         "round1 fuzzytags=instrumental+chill 非空但不能证明单词 tags= 非空"},
    "助眠": {"tags": ["ambient"], "verified": False,
             "evidence": "round3 R3-1 fuzzytags=chill+ambient 实测 0 条；未单独实测 tags=ambient ⇒ 仍未校准"},
    "派对": {"tags": ["dance"], "verified": False,
             "evidence": "本轮未校准；旁证 round2 E 组 1157362 tags=dance,edm"},
    "伤感": {"tags": ["sad"], "verified": False,
             "evidence": "本轮未校准"},
    "浪漫": {"tags": ["romantic"], "verified": False,
             "evidence": "本轮未校准"},
    # ⚠️ 近似映射（非官方分类）：round2 C 组 fuzzytags=angry 实测 0 条 => 不许宣称存在
    #    「愤怒专区」，也不许把愤怒直接等同摇滚；D 组 fuzzytags=aggressive 实测 2 条
    #    （1521942 tags=rap,hiphop CC BY-SA 3.0 / 9507 tags=electronic,rock,gothic CC BY-NC-SA 2.0/de），
    #    故用实测非空的 aggressive 作**近似**标签。
    "愤怒": {"tags": ["aggressive"], "verified": True,
             "evidence": "round2 D 组 fuzzytags=aggressive 返回 2 条(1521942/9507)；C 组 angry=0 条",
             "approximate": True,
             "note": "近似映射、非官方分类：angry 实测 0 条；aggressive 仅作最接近的实测非空标签"},
    "chill": {"tags": ["chill"], "verified": False,
              "evidence": "英文留位：round3 只实测 tags=chillout（非空）与 fuzzytags=chill+ambient（0 条），未单独实测 tags=chill"},
}

MOOD_KEYS = tuple(MOOD_TAGS.keys())
GENRE_KEYS = tuple(GENRE_TAGS.keys())


def mood_tags(mood: Optional[str]) -> List[str]:
    """情绪 -> 标签。未给出或未知 => 兜底标签（非「随机全库」）。"""
    if mood and mood in MOOD_TAGS:
        return list(MOOD_TAGS[mood]["tags"])
    return list(GENERIC_TAGS)


def genre_tags(genre: Optional[str]) -> List[str]:
    """曲风 -> 标签。未给出或未知 => 兜底标签。"""
    if genre and genre in GENRE_TAGS:
        return list(GENRE_TAGS[genre]["tags"])
    return list(GENERIC_TAGS)


def query_tags(mood: Optional[str], genre: Optional[str]) -> List[str]:
    """曲风+情绪组合标签（tags= 逗号连接 => AND 语义）。"""
    if not mood and not genre:
        return list(GENERIC_TAGS)
    tags: List[str] = []
    if genre:
        for tag in genre_tags(genre):
            if tag not in tags:
                tags.append(tag)
    if mood:
        for tag in mood_tags(mood):
            if tag not in tags:
                tags.append(tag)
    return tags


def is_genre(label: Optional[str]) -> bool:
    return bool(label) and label in GENRE_TAGS


def is_mood(label: Optional[str]) -> bool:
    return bool(label) and label in MOOD_TAGS


def normalize(text: str, language: str = "zh") -> str:
    value = (text or "").strip()
    value = value.strip("。！!；;，,、~～ ")
    if language == "es":
        value = value.strip("¿¡")
    if language == "zh":
        value = re.sub(r"\s+", "", value)
    return value


def _pick(fragment: str, keys: Sequence[str]) -> Optional[str]:
    """取最长（最具体）的命中键：避免「放克」被更短的键抢先命中。"""
    hits = [key for key in keys if key in fragment]
    if not hits:
        return None
    return max(hits, key=len)


def parse_request(text: str, language: str = "zh") -> Optional[Dict[str, Any]]:
    """把一句话解析成 {kind, mood, genre, unknown}；不认识就返回 None（走原聊天）。

    支持的句式（至少）：
      「我想要一首<X>的音乐」「放一首<X>风格的音乐」「来一首<X>的」「放<X>音乐」
      「我想听点<X>的」「换一首」（=next）「停止播放」类（现有）
    X 可同时含曲风+情绪（如「我想要一首轻快的放克风格的音乐」）。
    kind=play 时 unknown 列出「被判为类别词但词表里没有」的维度（mood/genre），
    路由据此**明确说一句且不发 HTTP**（见 route_music_command）。

    英/西句式留位：当前只做中文，见 README_MUSIC.md「未验收项」。
    """
    raw = normalize(text, language)
    if not raw:
        return None
    if language != "zh":
        return None
    if _is_stop_request(raw):
        # 整句匹配，避免「不要停止播放」这类否定被误判
        # 只拦「不要停/别停」这类否定；「不要放了」本身就是要停
        if "不要停" in raw or "别停" in raw:
            return None
        return {"kind": "stop", "mood": None, "genre": None, "unknown": []}
    if _is_next_request(raw):
        return {"kind": "next", "mood": None, "genre": None, "unknown": []}

    # 否定式请求（"不要/不想/别再…放音乐"）不作数：既不播音乐，也不抢答成 stop。
    # 否则「不要停止播放音乐」会被 "音乐" 命中成一次点播（C4b）。
    if any(word in raw for word in NEGATED_REQUEST_WORDS):
        return None

    mood = _pick(raw, MOOD_KEYS)
    genre = _pick(raw, GENRE_KEYS)
    unknown: List[str] = []
    if _has_category_word(raw, CANDIDATE_MOOD_WORDS):
        # 含类别词但没有 mood 命中（且不是曲风词，如「放克」不算 mood 类别）
        if not mood and not is_genre(genre):
            unknown.append("mood")
    if _has_category_word(raw, CANDIDATE_GENRE_WORDS) and not genre and not is_mood(mood):
        unknown.append("genre")

    # round7：必须同时有「明确的点播句式」与「明确的点播对象」才执行点播。
    # 只有标签词（「我喜欢爵士」「我有点愤怒」）、角色名（「圣诞兔子」）、音乐讨论
    # （「这首音乐很好听」）、假设（「如果播放圣诞音乐会怎样」）、转述（「他说放一首音乐」）
    # 一律不作数——交回正常聊天。旧判据只要 bool(mood)/bool(genre) 单独成立就放歌，
    # 唤醒词因此被吃掉（真实事故 2026-10-14）。
    if not _is_play_request(raw, mood, genre):
        return None
    return {"kind": "play", "mood": mood, "genre": genre, "unknown": unknown}


# 「类别词」候选：句子里出现这些词、但词表里没有对应类别时，明确说一句而不是装懂。
# 只用确定与音乐情绪/曲风相关的词，宁可漏报成「不命中」也不抢答普通对话。
CANDIDATE_MOOD_WORDS = (
    "轻快", "欢快", "安静", "轻松", "舒缓", "专注", "助眠", "派对", "伤感", "浪漫", "愤怒",
    "生气", "激昂", "忧伤", "快乐", "开心", "平静", "抒情", "治愈", "励志",
    "happy", "chill", "sad", "angry", "romantic",
)
CANDIDATE_GENRE_WORDS = (
    "放克", "爵士", "摇滚", "电子", "钢琴", "民谣", "国风", "圣诞", "古典", "金属", "嘻哈",
    "说唱", "蓝调", "雷鬼", "乡村", "流行", "儿歌", "摇滚乐", "电子乐",
    "funk", "jazz", "rock", "electronic", "piano", "folk",
)


def _has_category_word(raw: str, words: Sequence[str]) -> bool:
    return any(word in raw for word in words)


def _strip_tail_particles(text: str) -> str:
    """剥掉尾部语气词（「停止播放吧」这类口语），最多两层。"""
    out = text
    for _ in range(2):
        if out and out[-1] in TAIL_PARTICLES:
            out = out[:-1]
    return out


def _has_music_noun(raw: str) -> bool:
    """句子里是否把「音乐/歌/曲子」当对象提到（先屏蔽音乐会/音乐节等场所活动词）。"""
    probe = raw
    for mask in MUSIC_NOUN_MASKS:
        probe = probe.replace(mask, "")
    return any(noun in probe for noun in MUSIC_NOUNS)


def _is_stop_request(raw: str) -> bool:
    """stop 判句（round7：先剥尾部语气词；其余语义与 round4/5 一致）。"""
    probe = _strip_tail_particles(raw)
    return any(probe == p or probe.endswith(p) for p in STOP_PATTERNS)


def _is_next_request(raw: str) -> bool:
    """next 判句（round7 收紧）：不再是裸子串命中。

    整句/结尾命中、音乐专用说法、或「换曲提示词 + 音乐名词」才算换曲——否则「我想换一个故事」
    「这首歌叫什么名字」这类普通聊天会被误当换曲。"""
    probe = _strip_tail_particles(raw)
    if any(probe == p or probe.endswith(p) for p in NEXT_PATTERNS):
        return True
    if any(word in raw for word in NEXT_MUSIC_ONLY):
        return True
    # 光有「音乐/歌」两个字不算换曲：「这首歌叫什么名字」必须留在聊天里。
    if NEXT_CUE_RE.search(raw) and _has_music_noun(raw):
        return True
    return False


def _is_play_request(raw: str, mood: Optional[str], genre: Optional[str]) -> bool:
    """点播判句（round7）：必须同时有「明确句式」与「明确对象」。

    只有标签词、角色名、情绪陈述、音乐讨论、假设、转述都不算点播（交回正常聊天）。"""
    if not (mood or genre or _has_music_noun(raw)):
        return False
    if any(word in raw for word in SPECULATIVE_MARKERS):
        return False
    if QUOTED_SPEECH_RE.search(raw):
        return False
    if any(word in raw for word in MUSIC_TALK_MARKERS):
        return False
    if PLAY_IMPERATIVE_RE.match(raw):
        return True
    if PLAY_DESIRE_VERB_RE.search(raw):
        return True
    if PLAY_DESIRE_RE.search(raw) and _has_music_noun(raw):
        return True
    return False


# --------------------------------------------------------------------------
# round11：空对象续播请求（「继续放/接着放」）—— 如实回答，绝不假装在放
# --------------------------------------------------------------------------
# 背景（2026-10-14 用户投诉）：上一轮说了「正在给你找…」，探测其实没找到；用户接着说
# 「继续放」，角色 LLM 顺着上一轮的点歌意图回答得像真的在放。本模块没有续播上一首的
# 能力，所以这类**没有对象**的句子只在音乐上下文有效期内被消费，且必须如实说。
RESUME_CONTEXT_TTL = 300.0   # 音乐上下文有效期（秒）：正在放/正在找，或最近一次音乐交互
RESUME_PATTERNS = (
    "继续放", "接着放", "继续播", "接着播", "继续音乐", "接着音乐",
    "继续刚才", "接着刚才", "再放一遍", "重新放一遍",
)
# 句子里出现这些主题词就不算续播（那是别的请求，交回正常聊天/角色 LLM）
RESUME_BLOCK_WORDS = (
    "故事", "新闻", "天气", "笑话", "谜语", "古诗", "绕口令", "算术",
    "提醒", "闹钟", "翻译", "英语", "单词", "儿歌", "问题",
)


def _is_resume_request(text: str) -> bool:
    """是不是「继续放/接着放」这类**没有对象**的续播请求（保守判句，宁可漏报）。

    只认明确的续播短语；句子里出现别的主题词、或出现情绪/曲风标签（那是新的点播请求，
    会先被 parse_request 接走）时一律不认。
    """
    raw = normalize(text, "zh")
    if not raw:
        return False
    if not any(pattern in raw for pattern in RESUME_PATTERNS):
        return False
    if any(word in raw for word in RESUME_BLOCK_WORDS):
        return False
    if _pick(raw, MOOD_KEYS) or _pick(raw, GENRE_KEYS):
        return False
    if _has_category_word(raw, CANDIDATE_MOOD_WORDS) or _has_category_word(raw, CANDIDATE_GENRE_WORDS):
        return False
    return True


def _resume_context_active(state: Dict[str, Any], now: Optional[float] = None) -> bool:
    """音乐上下文是否还在有效期：有在途音乐，或最近一次音乐交互在 TTL 内。"""
    if _music_busy(state):
        return True
    at = state.get("last_music_at")
    if at is None:
        return False
    stamp = clock_now() if now is None else float(now)
    try:
        return (stamp - float(at)) <= RESUME_CONTEXT_TTL
    except Exception:
        return False


def _music_busy(state: Dict[str, Any]) -> bool:
    """音乐路由此刻是否仍持有在途任务或已交付的音频 —— 只用于判断**音乐上下文是否仍然有效**。

    round11 边界复审（Codex）修正：它**不再**是「消不消费续播句」的闸门。真实入口每次输入都会先
    invalidate_lighting_reply（共享世代 +1），在途探测/下载因此必然作废，speaking 时还会先
    AbortMessage 清队列；所以在音乐函数里「不消费」保不住任何东西，只会把控制权交回 LLM。
    现在的契约：音乐上下文内一律接管，然后按实情清理（_supersede）并如实回答。
    """
    if state.get("playing"):
        return True
    task = state.get("task")
    if task is not None and not getattr(task, "done", lambda: True)():
        return True
    return False


# --------------------------------------------------------------------------
# Jamendo（v3.0 /tracks）：有界 offset 随机抽样 + 元数据缓存（绝不缓存音频直链）
# --------------------------------------------------------------------------
JAMENDO_ENDPOINT = "https://api.jamendo.com/v3.0/tracks/"

# 页缓存：key = client 前缀|tags|limit|offset -> (时间戳, 仅元数据页, 是否本轮新取)
_PAGE_CACHE: Dict[str, Tuple[float, Dict[str, Any], bool]] = {}
# 抽样元数据（进程内）：key = client 前缀|tags -> {observed_max_offset, probe_hits, ceiling, lowest_empty}
_PROBE_META: Dict[str, Dict[str, Any]] = {}
# 限流：key = client 前缀|tags -> 上次真正发请求的时间
_LAST_CALL: Dict[str, float] = {}


def _query_key(tags: Sequence[str], client_id: str) -> str:
    return client_id[:6] + "|" + ",".join(tags)


def _page_cache_key(tags: Sequence[str], limit: int, offset: int, client_id: str) -> str:
    return _query_key(tags, client_id) + "|l%d|o%d" % (int(limit), int(offset))


def build_query(
    mood: Optional[str] = None,
    client_id: str = "",
    *,
    genre: Optional[str] = None,
    offset: int = 0,
    limit: Optional[int] = None,
    tags: Optional[Sequence[str]] = None,
) -> Dict[str, str]:
    """Jamendo /tracks 查询参数。

    tags= 用**逗号**连接 => AND 语义（曲风+情绪同时命中）；
    include 用 "licenses+musicinfo"（httpx 编码成 %2B，与 Lead 实测的写法一致）；
    audioformat=mp31（2026-10-14 实测：audio/mpeg + ID3 开头；mp32 未验证）。
    """
    tag_list = list(tags) if tags is not None else query_tags(mood, genre)
    return {
        "client_id": client_id,
        "format": "json",
        "limit": str(int(limit if limit is not None else page_limit())),
        "offset": str(int(max(0, offset))),
        "tags": ",".join(tag_list),
        "include": "licenses+musicinfo",
        "audioformat": "mp31",
        "order": "popularity_total",
    }


def license_allow_list() -> List[str]:
    """AITOY_MUSIC_LICENSE_ALLOW：CC 许可 id 白名单（如 "by,by-sa,zero"）；默认空 = 不过滤。

    比对许可 id 本身（by / by-sa / by-nc / by-nc-nd ...），不是子串匹配 —— 否则 "by" 会把
    by-nc-nd 一起放行（evidence/jamendo-api-verify-20261014.txt 里的 4 首有 3 首是 NC-ND）。
    """
    raw = (os.environ.get(ENV_LICENSE_ALLOW) or "").replace(" ", ",")
    return [part.strip().lower() for part in raw.split(",") if part.strip()]


def license_id(item: Dict[str, Any]) -> str:
    """从 license_ccurl 抽许可 id：http://creativecommons.org/licenses/by-nc-nd/3.0/ -> by-nc-nd。"""
    url = str(item.get("license_ccurl") or "").strip().lower()
    match = re.search(r"/licenses/([a-z0-9\-]+)", url)
    return match.group(1) if match else ""


def filter_tracks(payload: Dict[str, Any]) -> List[Dict[str, Any]]:
    """许可门 + 可播放门：只接受带 https 音频地址的条目，并记录 CC 许可与作者。

    产出的每一首都**保留 audio 字段**（每次播放现取现放）；它**绝不**进入 _PAGE_CACHE。
    """
    out: List[Dict[str, Any]] = []
    for item in (payload or {}).get("results") or []:
        audio = str(item.get("audio") or "").strip()
        if not audio.startswith("https://"):
            continue
        if strict_download() and item.get("audiodownload_allowed") is not True:
            logger.info("[aitoy music] skip track (audiodownload_allowed != true): {}", item.get("id"))
            continue
        allow = license_allow_list()
        if allow and license_id(item) not in allow:
            logger.info("[aitoy music] skip track (license {!r} not in allow list): {}", license_id(item), item.get("id"))
            continue
        out.append(
            {
                "id": str(item.get("id") or ""),
                "name": str(item.get("name") or "").strip()[:MAX_TITLE_CHARS],
                "artist": str(item.get("artist_name") or "").strip()[:MAX_TITLE_CHARS],
                "audio": audio,
                "shareurl": str(item.get("shareurl") or ""),
                "license_ccurl": str(item.get("license_ccurl") or ""),
                "audiodownload_allowed": bool(item.get("audiodownload_allowed", False)),
            }
        )
    return out


def _meta_only(track: Dict[str, Any]) -> Dict[str, Any]:
    """缓存里只留元数据（许可/作者/分页线索），**剥掉 audio 直链**（from= 令牌有时效）。"""
    return {key: value for key, value in track.items() if key != "audio"}


async def _http_get_json(url: str, params: Dict[str, str], timeout: float) -> Dict[str, Any]:
    import httpx

    async with httpx.AsyncClient(timeout=timeout) as client:
        resp = await client.get(url, params=params)
        resp.raise_for_status()
        return resp.json()


def reset_query_state() -> None:
    """清掉进程内的页缓存 / 抽样元数据 / 限流时间（自测用；线上不调用）。"""
    _PAGE_CACHE.clear()
    _PROBE_META.clear()
    _LAST_CALL.clear()


def reset_probe_meta() -> None:
    """只清抽样元数据（保留页缓存）。"""
    _PROBE_META.clear()


def _probe_state(key: str) -> Dict[str, Any]:
    state = _PROBE_META.get(key)
    if state is None:
        state = {
            "observed_max_offset": 0,   # 已知非空的最大 offset（这是本模块唯一的「已知范围」真凭据）
            "lowest_empty_offset": None,  # 已知为空的最小 offset（**弱观察**，只在 TTL 内作数）
            "lowest_empty_at": None,      # 上面那条空页观察的时刻（epoch 秒；TTL 判据）
            "ceiling_offset": DEFAULT_OFFSET_CEILING,  # 下次随机 offset 的采样上界
            "probe_hits": 0,            # 连续「抽到上界附近」次数（用于放宽）
            "attempts": 0,              # 累计探测次数（观测用）
            "last_offset": None,
            "last_empty_offset": None,
            # 观察驱动扩张用的凭据（都**不是**库总数）：
            "verified_total_floor": 0,  # 已验证「至少这么多条」= max(offset + raw_count)
            "total_exact": None,        # 非 0 offset 短页的**当次**推断：offset + raw_count（不是永久库总数）
            "total_basis": None,        # total_exact 的来源（当前只有 "short_page"）
            "total_exact_at": None,     # 推断时刻（epoch 秒；台账按 UTC ISO 写出，说明「什么时候、什么口径」）
            "total_void_reason": None,  # 上一次 total_exact 被作废的原因（满页越过 / 空页矛盾）
        }
        _PROBE_META[key] = state
    return state


def empty_hint(state: Dict[str, Any], now: Optional[float] = None) -> Optional[int]:
    """空页弱观察是否仍然有效：TTL 内返回那个 offset，过期/没有则返回 None。

    空页证据本身**不是**可靠范围界（上游同参数短时间交替空/非空），所以：
      * 只在 EMPTY_HINT_TTL 内收窄采样上界，过期只是回落，不删任何成功证据；
      * 不触发重试、不增加 HTTP（调用方一次探测的预算完全不变）；
      * lowest_empty_at 缺失（旧状态）按「当次会话内有效」处理，语义与改动前一致。
    """
    low = state.get("lowest_empty_offset")
    if low is None:
        return None
    stamp = time.time() if now is None else float(now)
    at = state.get("lowest_empty_at")
    if at is None:
        return int(low)
    if (stamp - float(at)) > EMPTY_HINT_TTL:
        return None
    return int(low)


def _record_observation(key: str, offset: int, has_results: bool,
                        raw_count: Optional[int] = None,
                        limit: Optional[int] = None,
                        now: Optional[float] = None) -> None:
    """记一次真实分页观察，并据此收缩/扩大后续随机 offset 的范围（观察驱动扩张）。

    退化原因如实写在这里，也写进台账与文档：库总数拿不到 —— 本账户 /tracks 的
    fullcount=true 既不给 results_fullcount，还会把该次响应打成空集
    （evidence/jamendo-fullcount-round4-20261014.txt）。所以只用真实返回条数做有界推断：
      * 满页（raw_count >= limit）：该 offset 之后还有内容 => 上界至少 ×GROWTH_FACTOR（有硬上限）；
      * 非 0 offset 的短页（0 < raw_count < limit）：页面已到结果集末尾 => 总数 = offset+raw_count；
      * 空页（raw_count == 0）：只记一条**有时效的弱观察**（EMPTY_HINT_TTL 内参考），
        绝不据此把采样上界永久钉死、也绝不抹掉已验证范围；offset=0 的空页不作为范围证据
        （上游同一参数 40 秒内 2 条 ↔ 0 条交替，见 evidence/credcheck-jamendo-20261015.txt）。
    范围的真凭据只有「原始返回确实非空」的成功页（raw_count > 0；与许可过滤后剩多少无关），
    成功页与更早的空页观察矛盾时以成功页为准，并撤销那条空页记录。
    三个老键（ceiling_offset / observed_max_offset / lowest_empty_offset）语义保持不变，
    新增键只做「已验证范围」的记录，任何一处都不等于库总数。
    """
    limit = max(1, int(limit if limit is not None else page_limit()))
    if raw_count is None:
        raw_count = limit if has_results else 0  # 兼容旧调用（只给了 bool）
    offset = max(0, int(offset))
    raw_count = max(0, int(raw_count))
    has_results = bool(has_results) or raw_count > 0
    state = _probe_state(key)
    state["attempts"] = int(state.get("attempts") or 0) + 1
    if has_results:
        state["last_offset"] = offset
        if offset > int(state.get("observed_max_offset") or 0):
            state["observed_max_offset"] = offset
        floor = offset + raw_count
        if floor > int(state.get("verified_total_floor") or 0):
            state["verified_total_floor"] = floor
        exact_written = False
        if raw_count < limit and offset > 0:
            # 非 0 offset 上的短页 = 末尾证据（前面已有非空页做对照），这是没有 fullcount
            # 时唯一能定出「总数」的凭据；offset=0 的短页不写 total_exact：
            # 那会把冷启动上界一次收到极窄，且分不清「库就这么小」与「该页之后还有」以外的情形。
            if state.get("total_exact") != floor:
                state["total_exact"] = floor
                state["total_basis"] = "short_page"
                state["total_exact_at"] = time.time()  # 推断时刻：只代表当次查询的末尾
                state["total_void_reason"] = None
            state["ceiling_offset"] = max(0, min(floor - 1, max_offset_ceiling()))
            state["probe_hits"] = 0
            exact_written = True
        elif raw_count >= limit:
            # 满页越过此前的「短页总数」推断 ⇒ 曲库变大了（或当初那条短页证据不可靠）：
            # 如实作废旧推断，别让采样上界被永远锁小；本条观察同时抬高 verified_total_floor。
            prev_exact = state.get("total_exact")
            if prev_exact is not None and floor > int(prev_exact):
                logger.info("[aitoy music] total_exact voided by full page: floor={} prev={}",
                            floor, prev_exact)
                state["total_exact"] = None
                state["total_basis"] = None
                state["total_exact_at"] = None
                state["total_void_reason"] = "full_page_past_short_page_total"
            # 满页 ≠ 自动扩张：只有「这次观察已经顶到当前上界」（offset+raw_count >= 上界，
            # 即上界已被证明不够用）才 ×GROWTH_FACTOR 往前推；否则只把上界补到 offset+一页。
            # 这样扩张一定有证据（满页且触界），不会因为首页满页就无谓放大采样范围。
            ceiling_now = int(state.get("ceiling_offset") or DEFAULT_OFFSET_CEILING)
            cover = max(DEFAULT_OFFSET_CEILING, offset + limit)
            if floor >= ceiling_now:
                cover = max(cover, ceiling_now * GROWTH_FACTOR)
            state["ceiling_offset"] = min(max_offset_ceiling(), max(ceiling_now, cover))
        else:
            # offset=0 的短页：只把已知下界记下来，上界按老规则（至少覆盖到 offset 一页）
            ceiling = min(max_offset_ceiling(), max(DEFAULT_OFFSET_CEILING, offset + limit))
            if ceiling > int(state.get("ceiling_offset") or DEFAULT_OFFSET_CEILING):
                state["ceiling_offset"] = ceiling
        if not exact_written:
            # 旧规则保留为第二条腿：连续 N 次抽到上界附近就再 ×2（有硬上限）
            if abs(offset - int(state["ceiling_offset"])) <= limit:
                state["probe_hits"] = int(state.get("probe_hits") or 0) + 1
                if state["probe_hits"] >= WIDEN_AFTER:
                    state["probe_hits"] = 0
                    state["ceiling_offset"] = min(max_offset_ceiling(), int(state["ceiling_offset"]) * 2)
            else:
                state["probe_hits"] = 0
        # 成功页（原始返回非空）与更早的空页观察矛盾时**成功证据优先**：
        # 同一 offset 后来成功、或成功页越过了更早的空上界，都撤销那条空页记录。
        low = state.get("lowest_empty_offset")
        if low is not None and offset >= int(low):
            state["lowest_empty_offset"] = None
            state["lowest_empty_at"] = None
    else:
        state["last_empty_offset"] = offset
        # offset=0 的空页什么范围证据都不写：上游会间歇性返回空集，
        # 把「首页为空」当成「库很小」会把采样范围永久塌成 [0,1]（且再不会被清掉）。
        if offset > 0:
            low = state.get("lowest_empty_offset")
            if low is None or offset < int(low):
                state["lowest_empty_offset"] = offset
            # 任何正 offset 空页都刷新这条弱观察的时刻（TTL 从最后一次空页起算）
            state["lowest_empty_at"] = time.time() if now is None else float(now)
        if state.get("total_exact") is not None and int(state["total_exact"]) > offset:
            # 与「短页定总数」证据矛盾（排序不稳/越界）：如实作废，宁可退化为有界探索
            state["total_exact"] = None
            state["total_basis"] = None
            state["total_exact_at"] = None
            state["total_void_reason"] = "empty_page_contradicts_short_page_total"


def sampling_range(key: str, now: Optional[float] = None) -> Tuple[int, int, int]:
    """返回 (采样下界, 采样上界, 已知非空的最大 offset)。**上界不是库总数。**

    空页只做**短时**收敛：超过 EMPTY_HINT_TTL 的空页观察不再影响上界（成功证据永不遗忘）。
    """
    state = _probe_state(key)
    ceiling = int(state.get("ceiling_offset") or DEFAULT_OFFSET_CEILING)
    exact = state.get("total_exact")
    if exact is not None:
        # 非 0 offset 的短页已定出结果集末尾：上界钉在它上面（无 fullcount 时的唯一总数证据）
        ceiling = int(exact) - 1
    floor = int(state.get("verified_total_floor") or 0)
    if floor > 0:
        ceiling = max(ceiling, floor - 1)  # 扩张的底线：至少覆盖已验证到的最后一条
    low_empty = empty_hint(state, now)
    if low_empty is not None:
        ceiling = min(ceiling, max(1, int(low_empty)))
    ceiling = max(0, min(int(ceiling), max_offset_ceiling()))
    return 0, ceiling, int(state.get("observed_max_offset") or 0)


def _range_basis(key: str, now: Optional[float] = None) -> str:
    """采样上界的依据（写进台账/日志：如实说明「随机」的实际范围与退化原因）。"""
    state = _probe_state(key)
    if state.get("total_exact") is not None:
        return "short_page_total"
    if int(state.get("verified_total_floor") or 0) > 0:
        return "verified_floor"
    if state.get("lowest_empty_offset") is not None:
        # 空页观察分新鲜/过期两种：过期不再收窄上界，但如实标注，不装作没发生过
        return "empty_narrowed" if empty_hint(state, now) is not None else "empty_hint_expired"
    return "default_cold_start"


def offset_sequence(key: str, rng: random.Random, budget: int,
                    now: Optional[float] = None) -> List[int]:
    """有界 offset 探测序列：① 随机 → ② 折半 → ③ offset=0 …（最多 budget 次）。

    自测用 random.Random(0) 可以复现 57/28/0 这种确定性序列。
    """
    _, ceiling, observed = sampling_range(key, now)
    budget = max(1, int(budget or 1))
    seq: List[int] = [int(rng.randint(0, max(0, ceiling)))]
    low_empty = empty_hint(_probe_state(key), now)
    for _ in range(1, min(budget, HARD_MAX_PROBE_OFFSET)):
        current = int(seq[-1])
        if current <= 0:
            break
        if low_empty is not None and int(low_empty) > 0:
            ceiling_for_half = max(1, int(low_empty))
        else:
            ceiling_for_half = max(1, ceiling)
        nxt = current // 2
        nxt = max(0, min(nxt, ceiling_for_half))
        # 第 (budget-1) 次一定是 offset=0（兜底）；其余情况也避免重复 offset
        if _ is budget - 1:
            nxt = 0
        if nxt == current or nxt in seq:
            nxt = 0 if 0 not in seq else max(0, current // 2)
            if nxt in seq:
                break
        seq.append(int(nxt))
    return seq[:budget]


def _page_from_cache(key: str, stamp: float) -> Optional[Tuple[Dict[str, Any], bool]]:
    hit = _PAGE_CACHE.get(key)
    if not hit:
        return None
    ts, page, _new = hit
    if (stamp - ts) >= cache_ttl():
        return None
    return page, bool(hit[2])


def _store_page(key: str, stamp: float, page: Dict[str, Any], fresh: bool) -> None:
    _PAGE_CACHE[key] = (stamp, page, fresh)


def _cache_entry_count() -> int:
    return len(_PAGE_CACHE)


async def fetch_page(
    mood: Optional[str] = None,
    genre: Optional[str] = None,
    *,
    offset: int = 0,
    now: Optional[float] = None,
    client_id: Optional[str] = None,
    force_fresh: bool = False,
    timeout: Optional[float] = None,
) -> Dict[str, Any]:
    """取**一页**候选（默认 20 条），返回 {tracks, raw_count, offset, limit, next, cached, fresh, tags}。

    * tracks 是**过滤后**的（许可门 + https 可播放门），且带 audio 字段 —— 现取现放；
    * 缓存只存元数据（无 audio），TTL 600-900s；force_fresh=True 时绕过缓存（探测/播放路径用它）；
    * 缓存命中的返回体带 stale=True，调用方只能拿它当分页线索，不能当候选；
    * 最小调用间隔 5s（进程级，按查询键），缓存命中不受此限（不发请求）；
    * timeout 是**本次请求自己的**超时（秒；缺省 DEFAULT_FETCH_TIMEOUT，夹在 [0.5, 6.0]）：
      探测的总预算快用完时由调用方收紧它，绝不把一次探测拖过它自己的 deadline（round11）。
    """
    stamp = clock_now() if now is None else now
    cid = client_id if client_id is not None else client_id_or_none()
    tags = query_tags(mood, genre)
    if cid is None:
        return {"tracks": [], "raw_count": 0, "offset": int(offset), "limit": page_limit(),
                "next": None, "cached": False, "fresh": False, "stale": False, "tags": tags}
    limit = page_limit()
    offset = max(0, int(offset))
    key = _query_key(tags, cid)
    page_cache_key = _page_cache_key(tags, limit, offset, cid)

    hit = None if force_fresh else _page_from_cache(page_cache_key, stamp)
    if hit is not None:
        page, _fresh = hit
        out = dict(page)
        out["cached"] = True
        out["fresh"] = False
        # 缓存页是**剥离了 audio** 的元数据：调用方可以拿它当分页线索，但不能当候选。
        out["stale"] = True
        return out

    if (stamp - float(_LAST_CALL.get(key) or 0.0)) < min_interval() and _LAST_CALL.get(key):
        return {"tracks": [], "raw_count": 0, "offset": offset, "limit": limit,
                "next": None, "cached": False, "fresh": False, "tags": tags, "throttled": True}
    # round11：本次请求的超时上限（秒）——调用方可用 timeout **收紧**它，绝不放宽
    budget = DEFAULT_FETCH_TIMEOUT if timeout is None else max(0.5, min(DEFAULT_FETCH_TIMEOUT, float(timeout)))
    _LAST_CALL[key] = stamp
    try:
        payload = await asyncio.wait_for(
            _http_get_json(
                JAMENDO_ENDPOINT,
                build_query(mood, cid, genre=genre, offset=offset, limit=limit, tags=tags),
                budget,
            ),
            timeout=budget + 1.0,
        )
    except Exception as exc:  # 网络/授权/超时都走同一分支
        # 异常文本里可能有**带 client_id 的完整 URL**：日志与返回值都必须先脱敏
        logger.warning("[aitoy music] jamendo fetch failed: {}: {}", type(exc).__name__, redact(exc))
        return {"tracks": [], "raw_count": 0, "offset": offset, "limit": limit,
                "next": None, "cached": False, "fresh": False, "tags": tags, "error": redact(exc)}
    headers = (payload or {}).get("headers") or {}
    status = str(headers.get("status", "success"))
    if status != "success":
        logger.warning(
            "[aitoy music] jamendo status={} code={}",
            headers.get("status"),
            headers.get("code"),
        )
        return {"tracks": [], "raw_count": 0, "offset": offset, "limit": limit,
                "next": None, "cached": False, "fresh": False, "tags": tags,
                "error": "status:" + status, "status": status, "code": headers.get("code")}
    raw_results = list((payload or {}).get("results") or [])
    tracks = filter_tracks(payload)
    next_url = str(headers.get("next") or "").strip()
    if next_url:
        match = re.search(r"[?&]offset=(\d+)", next_url)
        if match:
            next_url = match.group(1)
        else:
            # 抽不到 offset 时这里是一条带 client_id 的完整 URL（仅本进程内流转）
            next_url = redact(next_url)
    page = {
        "tracks": [_meta_only(track) for track in tracks],  # 缓存里不留 audio
        "raw_count": len(raw_results),
        "offset": offset,
        "limit": limit,
        "next": next_url or None,
        "tags": list(tags),
    }
    _store_page(page_cache_key, stamp, page, True)
    _record_observation(key, offset, bool(raw_results), len(raw_results), limit, now=stamp)
    out = dict(page)
    out["tracks"] = [dict(track) for track in tracks]  # 本次调用方拿到带 audio 的完整条目
    out["cached"] = False
    out["fresh"] = True
    out["stale"] = False
    return out


async def fetch_tracks(mood: Optional[str], *, now: Optional[float] = None,
                       offset: int = 0, genre: Optional[str] = None) -> List[Dict[str, Any]]:
    """兼容旧签名的薄壳：取指定 offset 的一页，返回**过滤后**的曲目列表（带 audio）。"""
    page = await fetch_page(mood, genre, offset=offset, now=now)
    return list(page.get("tracks") or [])


# ---- 随机抽样（核心）--------------------------------------------------------
def _page_candidates(page: Dict[str, Any], exclude: Sequence[str]) -> List[Dict[str, Any]]:
    out: List[Dict[str, Any]] = []
    for track in page.get("tracks") or []:
        if not track.get("audio"):  # 缓存页没有 audio：只有"新取页"会被当作候选
            continue
        if str(track.get("id") or "") in exclude:
            continue
        out.append(track)
    return out


def _pick_by_seed(candidates: Sequence[Dict[str, Any]], rng: random.Random) -> Optional[Dict[str, Any]]:
    """在**过滤后**的候选里均匀选一首（绝不是 tracks[0]）。"""
    if not candidates:
        return None
    return dict(candidates[rng.randrange(len(candidates))])


async def probe_play(
    mood: Optional[str] = None,
    genre: Optional[str] = None,
    *,
    exclude: Sequence[str] = (),
    seed: Any = None,
    now: Optional[float] = None,
    cancelled: Optional[Callable[[], bool]] = None,
) -> Dict[str, Any]:
    """在线随机点播：有界 offset 探测 + 过滤后随机选一首。返回结构化结果（不抛异常）。

    result.reason ∈ {ok, no_result, no_playable, all_recent, error, unconfirmed, budget, aborted}

    「查无结果」只由**成功 API 响应**里的空页支撑：网络异常 / status!=success 一次都不算证据；
    全部请求失败 => error；部分失败且没跑完 => unconfirmed（两者都没有资格说「库里没有」）。

    round11 的两条硬规则：
      * **总时间预算**：deadline = 开始时刻 + probe_total_budget()（默认 18s）。每次请求的超时
        = min(DEFAULT_FETCH_TIMEOUT, 剩余预算)；剩余不够就不发请求，如实报 budget —— 绝不在
        只探测了一部分的情况下说「没找到」。
      * **可取消**：cancelled() 为真（停止/换歌/新输入）时立刻以 reason=aborted 收场，
        调用方据此一个字都不说（旧回复留给旧回合）。
    限流（JAMENDO_MIN_INTERVAL）的等待**不花预算、也不算一次探测结果**，但同样受 deadline 约束。
    result.sampling 如实记录实际抽样范围（offset ∈ [sample_min, sample_max]，非全库均匀随机）
    与每一次真实尝试的归因（attempts_detail）。
    """
    rng = seed if isinstance(seed, random.Random) else rng_factory()
    cid = client_id_or_none()
    tags = query_tags(mood, genre)
    budget = max_probe()
    started = clock_now() if now is None else float(now)
    stamp = started
    total_budget = probe_total_budget()
    deadline = started + total_budget
    last_offset = 0
    meta = {"tags": list(tags), "page_limit": page_limit(), "budget": budget,
            "offsets": [], "get_requests": 0, "distinct_offsets": 0, "observed_ceiling": 0,
            "probe_budget_s": float(total_budget), "deadline_ts": float(deadline),
            "waited_s": 0.0, "throttled_skips": 0, "attempts_detail": [], "budget_exhausted": False}
    result: Dict[str, Any] = {
        "track": None, "allowed_tags": list(tags), "value_tags": [],
        "reason": "no_result", "raw_count": 0, "candidates": 0, "attempts": 0,
        "excluded_recent": 0, "offset": 0, "sampling": meta, "segments": [],
    }
    if cid is None:
        result["reason"] = "error"
        return result

    def _cancelled() -> bool:
        if cancelled is None:
            return False
        try:
            return bool(cancelled())
        except Exception:
            return False

    def _remaining() -> float:
        base = clock_now() if now is None else float(now)
        return deadline - base

    def _abort(phase: str) -> None:
        meta["aborted"] = True
        meta["abort_phase"] = phase
        result["reason"] = "aborted"

    if _cancelled():
        _abort("before")
        return result

    key = _query_key(tags, cid)
    offsets = list(offset_sequence(key, rng, budget, now=stamp))
    pool: List[Dict[str, Any]] = []
    seen_ids: set = set()
    raw_total = 0
    examined: List[int] = []
    used = 0                      # 真正发出去的 HTTP 次数（<= budget）
    ok_requests = 0               # 拿到**成功 API 响应**的次数（只有它们能作「查无结果」的证据）
    error_requests = 0            # 网络异常 / status!=success 的次数（绝不当成空页）
    skipped = 0                   # 被限流窗口挡下、没花预算的次数
    window = min_interval()       # 进程级最小调用间隔（env 可调；0 = 不限流）
    idx = 0
    while idx < len(offsets):
        if used >= budget:
            break   # 预算按**真实 HTTP 次数**算，发满即停（限流跳过不花预算）
        if _cancelled():
            _abort("loop")
            break
        remaining = _remaining()
        if remaining <= 0.5:
            # 时间预算已不够再发一次请求：如实收尾（**不得**报「查无曲」）
            meta["budget_exhausted"] = True
            meta["attempts_detail"].append({
                "kind": "budget_exhausted", "phase": "before_request",
                "used": used, "budget": budget, "remaining_s": round(remaining, 3)})
            logger.info("[aitoy music] probe budget exhausted used={}/{} remaining={:.2f}s",
                        used, budget, remaining)
            break
        offset = int(offsets[idx])
        idx += 1
        meta["offsets"].append(offset)
        if offset not in examined:
            examined.append(offset)
        request_timeout = max(0.5, min(DEFAULT_FETCH_TIMEOUT, _remaining()))
        # 一定要**现取**：audio 直链带时效令牌，绝不缓存、绝不复用；
        # 缓存页（已剥 audio）只当分页线索，不能拿它当候选（否则重复点播会谎报 no_playable）。
        page = await fetch_page(mood, genre, offset=offset, now=now, force_fresh=True,
                                timeout=request_timeout)
        if _cancelled():
            # 请求**已经真的发出去了**：如实在计数与明细里体现，然后立刻收场（不再花预算）
            used += 1
            meta["attempts_detail"].append({
                "kind": "aborted", "offset": offset, "used": used,
                "note": "request already sent, probe cancelled right after it"})
            _abort("after_request")
            break
        if page.get("throttled"):
            # 被最小调用间隔挡住：没有花掉一次 HTTP 预算，也不把它算成一次探测结果。
            skipped += 1
            logger.info("[aitoy music] probe throttled at offset={} (skipped)", offset)
            planned = float(now) if now is not None else clock_now()
            wait = max(0.0, window - (planned - float(_LAST_CALL.get(key) or 0.0)) + 0.05)
            left = deadline - planned
            if PROBE_MAX_WAIT > 0.05 and 0.0 < wait <= left:
                # 只有一个窗口的等待预算：短等后重试同一 offset（序列不前进，预算没花掉）
                await _sleep(wait)
                meta["waited_s"] = float(meta["waited_s"]) + float(wait)
                stamp = clock_now() if now is None else float(now)
                idx -= 1
                continue
            # 等不了（剩余预算不够 / 配置为不等待）：如实记一条，继续下一个 offset（同样不花预算）
            meta["budget_exhausted"] = True
            meta["attempts_detail"].append({
                "kind": "throttle_budget_exhausted", "offset": offset, "used": used,
                "budget": budget, "wait_s": round(wait, 3), "remaining_s": round(left, 3)})
            stamp = planned
            if left <= 0.5:
                break
            continue
        used += 1
        raw_count = int(page.get("raw_count") or 0)
        filtered = len(page.get("tracks") or [])
        error = str(page.get("error") or "")
        raw_total += raw_count
        last_offset = offset
        # ---- 每次**真实**尝试的归因（限流跳过绝不记成空页；异常/status 错误单独一类）----
        seen_before = int(_probe_state(key).get("verified_total_floor") or 0)
        if error:
            # 网络异常 vs 上游 API 明确报错（status!=success，带 code）：两者都**不是**空页证据
            kind = "api_error" if error.startswith("status:") else "network_error"
            error_requests += 1
        else:
            ok_requests += 1   # 只有成功响应才可能成为「查无结果」的证据
            if raw_count > 0 and filtered == 0:
                kind = "license_filtered_empty"   # 有原文但全被许可/可播放门过滤掉
            elif raw_count == 0 and seen_before > 0:
                kind = "random_empty_page"        # 本进程见过非空页，这次同 key 空 => 上游随机空页
            elif raw_count == 0:
                kind = "upstream_empty"
            else:
                kind = "ok"
        meta["attempts_detail"].append({
            "kind": kind, "offset": offset, "raw_count": raw_count,
            "filtered": filtered, "error": error[:160], "code": page.get("code")})
        logger.info("[aitoy music] probe attempt kind={} offset={} raw={} filtered={} err={}",
                    kind, offset, raw_count, filtered, error[:80] or "-")
        if page.get("fresh") or page.get("cached"):
            segment = {
                "offset": offset,
                "raw_count": raw_count,
                "filtered": filtered,
                "cached": bool(page.get("cached")),
                "fresh": bool(page.get("fresh")),
                "next": page.get("next"),
                "kind": kind,
            }
            # 该页里"因最近放过而被排除"的曲目 id（缓存页也带 id，只是没 audio）
            segment["tracks_meta"] = [str(t.get("id") or "") for t in (page.get("tracks") or [])]
            result["segments"].append(segment)
        for track in page.get("tracks") or []:
            if not track.get("audio"):
                continue  # 理论上不会发生（已 force_fresh）；保险起见：无 audio 不作候选
            tid = str(track.get("id") or "")
            if tid and tid not in seen_ids:
                seen_ids.add(tid)
                pool.append(track)
        if pool:
            break  # 拿到可用候选就停（每首歌最多 budget 次 HTTP，通常 1 次）

    meta["distinct_offsets"] = len(examined)
    meta["get_requests"] = int(used)
    meta["ok_requests"] = int(ok_requests)
    meta["error_requests"] = int(error_requests)
    meta["raw_total"] = raw_total
    meta["elapsed_s"] = round(max(0.0, (clock_now() if now is None else float(now)) - started), 3)
    # 如实记录实际抽样范围
    ceiling = sampling_range(key, stamp)[1]
    meta["sample_min"] = 0
    meta["sample_max"] = int(max(meta["offsets"])) if meta["offsets"] else 0
    meta["observed_ceiling"] = int(sampling_range(key, stamp)[2])
    meta["ceiling_at_probe"] = int(ceiling)
    # 范围依据（如实标注：这不是库总数，也不是「全库随机」）
    meta["range_basis"] = _range_basis(key, stamp)
    meta["verified_total_floor"] = int(_probe_state(key).get("verified_total_floor") or 0)
    meta["total_exact"] = _probe_state(key).get("total_exact")
    meta["total_basis"] = _probe_state(key).get("total_basis")
    meta["total_exact_at"] = _probe_state(key).get("total_exact_at")
    meta["total_void_reason"] = _probe_state(key).get("total_void_reason")
    result["attempts"] = len(meta["offsets"])
    result["raw_count"] = raw_total
    result["offset"] = int(last_offset)
    result["candidates"] = len(pool)
    # 有多少曲目因为「最近放过」被排除（用于 all_recent 的如实归因）
    seen_any: set = set()
    for segment in result["segments"]:
        for track_id in segment.get("tracks_meta") or []:
            seen_any.add(str(track_id))
    result["excluded_recent"] = len([tid for tid in seen_any if tid in {str(x) for x in exclude}])

    if result["reason"] == "aborted":
        result["reason_detail"] = "cancelled"
        return result

    if not pool:
        # 归因硬规则（round11 复审收口，Codex）：
        #   * 只有**成功 API 响应**里的空页才是「查无结果」的证据；网络异常 / status!=success
        #     一次都不算（fetch_page 的 _record_observation 也只在成功响应后调用）；
        #   * 全部请求都失败 ⇒ error（上游坏了，不是库里没有）；
        #   * 部分失败且没跑完 ⇒ unconfirmed（没查全，同样没有资格说「没有」）；
        #   * 预算用尽（有成功响应，只是没跑完）⇒ budget；
        #   * 全部成功且都为空 ⇒ no_result；有原文但全被过滤 ⇒ no_playable。
        if used and error_requests >= used:
            result["reason"] = "error"
            result["reason_detail"] = "all_requests_failed"
        elif meta.get("budget_exhausted"):
            result["reason"] = "budget"
            result["reason_detail"] = "budget_exhausted"
        elif error_requests:
            result["reason"] = "unconfirmed"
            result["reason_detail"] = "partial_errors"
        elif raw_total == 0:
            result["reason"] = "no_result"
            result["reason_detail"] = "empty_pages_only"
        else:
            result["reason"] = "no_playable"
            result["reason_detail"] = "filtered_out"
        return result

    # 避开最近播过的：**先在候选池里剔除**，再在剩下的合法候选里随机选一首。
    # 这样"随机"与"避开最近"是同一件事，也不会为了避开而把候选耗尽（旧写法逐个重抽，
    # 池子小的时候会反复撞上最近曲目，最后谎报 no_playable）。
    exclude_set = {str(item) for item in exclude}
    eligible = [t for t in pool if str(t.get("id") or "") not in exclude_set]
    result["excluded_recent"] = len(pool) - len(eligible)
    if not eligible:
        # 候选非空但全在"最近放过"名单里：如实说，不重复放同一首、不放别的类型、不放本地备曲
        result["reason"] = "all_recent"
        result["excluded_recent"] = len(exclude_set)
        return result
    chosen = _pick_by_seed(eligible, rng)
    if chosen is None:
        result["reason"] = "no_playable"
        return result
    result["track"] = chosen
    result["reason"] = "ok"
    return result


# --------------------------------------------------------------------------
# 台账读取（换一首避开最近曲目用；只读本地文件，不联网）
# --------------------------------------------------------------------------
def recent_track_ids(limit: Optional[int] = None) -> List[str]:
    """从台账读最近播过的 track_id（新的在前）。只读本地 jsonl，缺文件/坏行都不炸。"""
    count = recent_avoid() if limit is None else int(limit)
    if count <= 0:
        return []
    out: List[str] = []
    try:
        path = ledger_path()
        if not path.exists():
            return []
        with open(path, "r", encoding="utf-8", errors="replace") as fh:
            for line in fh:
                line = line.strip()
                if not line:
                    continue
                try:
                    row = json.loads(line)
                except Exception:
                    continue
                tid = str(row.get("track_id") or "").strip()
                if tid and tid not in out:
                    out.append(tid)
    except Exception as exc:
        logger.warning("[aitoy music] ledger read failed: {}", redact(exc))
        return []
    return out[-count:][::-1] if count else []


async def _http_download(url: str, dest: Path, *, timeout: float, max_bytes: int) -> int:
    import httpx

    total = 0
    async with httpx.AsyncClient(timeout=timeout, follow_redirects=True) as client:
        async with client.stream("GET", url) as resp:
            resp.raise_for_status()
            with open(dest, "wb") as fh:
                async for chunk in resp.aiter_bytes(64 * 1024):
                    total += len(chunk)
                    if total > max_bytes:
                        raise ValueError("download exceeded %d bytes" % max_bytes)
                    fh.write(chunk)
    return total


async def _spawn_ffmpeg(state: Optional[Dict[str, Any]], cmd: List[str]):
    proc = await asyncio.create_subprocess_exec(
        *cmd,
        stdin=asyncio.subprocess.DEVNULL,
        stdout=asyncio.subprocess.DEVNULL,
        stderr=asyncio.subprocess.DEVNULL,
    )
    if state is not None:
        state.setdefault("procs", set()).add(proc)
    return proc


async def trim_to_wav(
    state: Optional[Dict[str, Any]],
    src: Path,
    dst: Path,
    *,
    seconds: float,
    sample_rate: int,
    gain: Optional[float] = None,
) -> None:
    """ffmpeg 截到 <=30s、单声道、目标采样率。子进程登记后 kill+wait，绝不泄漏。

    gain：**只有音乐这一路**会传（线性衰减，0.0..1.0）。None = 滤镜一个都不加，
    命令与加增益之前逐字节相同 —— 这也让「只有音乐处理路径受影响」可被机械验证：
    对话/引导语/失败提示走 TTS 队列的 TEXT 分支，根本不经过这个函数。
    """
    filters: List[str] = []
    if gain is not None and float(gain) < HARD_MUSIC_GAIN:
        filters = ["-af", GAIN_FILTER_FMT % max(0.0, min(float(gain), HARD_MUSIC_GAIN))]
    cmd = [
        "ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-y",
        "-i", str(src),
        "-t", str(int(max(1, min(seconds, HARD_MAX_SECONDS)))),
        *filters,
        "-ac", "1",
        "-ar", str(int(sample_rate or 24000)),
        "-f", "wav",
        str(dst),
    ]
    proc = await _spawn_ffmpeg(state, cmd)
    try:
        code = await asyncio.wait_for(proc.wait(), timeout=DEFAULT_DOWNLOAD_TIMEOUT)
    except asyncio.TimeoutError:
        await kill_proc(state, proc)
        raise TimeoutError("ffmpeg trim timeout")
    except asyncio.CancelledError:
        # 取消（换歌/停止/新输入）：**绝不吞异常**，但也不能像旧写法那样只 discard 就撒手 ——
        # 那会让 _supersede 的 kill_all_procs 再也找不到这个进程（登记已摘），ffmpeg 变孤儿
        # 继续写 wav。这里先真杀干净（kill + wait + 摘登记）再原样抛出。
        try:
            await kill_proc(state, proc)
        except asyncio.CancelledError:
            pass  # 二次取消：尽力清理，异常继续往上抛
        raise
    finally:
        # 正常/超时路径在这里摘登记；kill_proc 自带一次摘登记（幂等）
        if state is not None:
            state.setdefault("procs", set()).discard(proc)
    if code != 0:
        raise RuntimeError("ffmpeg exit %s" % code)


async def kill_proc(state: Optional[Dict[str, Any]], proc) -> None:
    try:
        if proc.returncode is None:
            proc.kill()
        await asyncio.wait_for(proc.wait(), timeout=5.0)
    except Exception:
        pass
    if state is not None:
        state.setdefault("procs", set()).discard(proc)


async def kill_all_procs(state: Optional[Dict[str, Any]]) -> None:
    if not state:
        return
    for proc in list(state.get("procs") or ()):
        await kill_proc(state, proc)


# --------------------------------------------------------------------------
# 目录 / 台账（许可与来源清单）
# --------------------------------------------------------------------------
def music_dir(conn) -> Path:
    override = (os.environ.get(ENV_DIR) or "").strip()
    if override:
        return Path(override)
    tts = getattr(conn, "tts", None)
    base = str(getattr(tts, "output_file", "tmp/") or "tmp/")
    path = Path(base)
    if not path.is_absolute():
        path = Path.cwd() / path
    return path / "aitoy_music"


def _iso_utc(ts: Any) -> str:
    """epoch 秒 → UTC ISO-8601（台账里写清推断时刻，避免被读成「永久库总数」）。"""
    try:
        return time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(float(ts)))
    except (TypeError, ValueError):
        return ""


def ledger_path() -> Path:
    override = (os.environ.get(ENV_LEDGER) or "").strip()
    return Path(override) if override else Path(DEFAULT_LEDGER)


def ledger_append(record: Dict[str, Any]) -> None:
    """许可/作者/来源台账：一行一条 JSON（格式见 README_MUSIC.md）。"""
    try:
        path = ledger_path()
        path.parent.mkdir(parents=True, exist_ok=True)
        with open(path, "a", encoding="utf-8") as fh:
            fh.write(json.dumps(record, ensure_ascii=False, sort_keys=True) + "\n")
    except Exception as exc:
        logger.warning("[aitoy music] ledger append failed: {}", redact(exc))


def sweep(conn=None, *, max_age: float = 3600.0) -> int:
    """清理没交付出去 / 框架没删的残留（超过 max_age 秒的 wav/mp3）。"""
    removed = 0
    try:
        directory = music_dir(conn)
    except Exception:
        return 0
    if not directory.exists():
        return 0
    now = time.time()
    for item in directory.iterdir():
        try:
            if item.is_file() and (now - item.stat().st_mtime) > max_age:
                item.unlink()
                removed += 1
        except Exception:
            continue
    return removed


# --------------------------------------------------------------------------
# 与框架对接：sentence_id / abort / 队列 / 回合有效性
# --------------------------------------------------------------------------
def _state(conn) -> Dict[str, Any]:
    state = getattr(conn, "_aitoy_music", None)
    if not isinstance(state, dict):
        state = {"gen": 0, "sid": None, "task": None, "task_gen": None,
                 "procs": set(), "files": set(),
                 "mood": None, "genre": None, "played_ids": [], "playing": False,
                 "failed_for": None, "sent": False, "fetch_count": 0, "stop_counter": 0,
                 "shared_gen": None,
                 # round10：delivered_for = 本回合是否已交付（慢加载提示 + 台账口径）；
                 # slow_notice_for = 补发过「我还在准备」的那一个 sid（只补一次）
                 "delivered_for": None, "slow_task": None, "slow_notice_for": None,
                 # round12：queued_for 与 delivered_for 同义（「已交给框架」，**不是**「已出声」）；
                 # first_sent_for = 首编码帧**实际写过 conn.websocket.send** 的那一个 sid（真证据）；
                 # release_failed_for = 有界窗口内没等到首帧、已按有界收尾处理的那一个 sid
                 "queued_for": None, "first_sent_for": None, "release_failed_for": None,
                 "release_task": None, "release_watch_for": None,
                 # round12：非交付收尾（失败句/停止句）的有界守卫 ——
                 # settle_failed_for = 该 sid 的收尾在窗口内**没有**确认到设备侧 stop；
                 # settled_for = 真的看到了设备侧 stop 下发。
                 "settle_task": None, "settle_watch_for": None,
                 "settle_failed_for": None, "settled_for": None,
                 # round12：引导字幕迟到超过窗口 => 本回合音乐被**主动放弃**（没有排到引导语前面）
                 "intro_failed_for": None}
        setattr(conn, "_aitoy_music", state)
        _STATES.append(state)  # 供 shutdown_cleanup() 兜底杀 ffmpeg / 清残留
    else:
        state.setdefault("gen", 0)
        state.setdefault("procs", set())
        state.setdefault("files", set())
        state.setdefault("played_ids", [])
        state.setdefault("genre", None)
        state.setdefault("fetch_count", 0)
        state.setdefault("stop_counter", 0)
        state.setdefault("shared_gen", None)
        state.setdefault("task_gen", None)
    return state


# 主链共享世代：patches/aitoy_lighting.py:287-289 的 invalidate_lighting_reply(conn) 会在
# receiveAudioHandle 的 startToChat 入口（**每次用户输入**）把 conn._aitoy_lighting_generation +1。
# 本模块只读不写；天气/新闻（city-weather-candidate/patches/aitoy_city_weather.py:91 GEN_ATTR）
# 已按同一语义闭环（容器探针 58/0 含共享世代断言）。
GEN_ATTR = "_aitoy_lighting_generation"

# 当前正在执行的音乐请求的独占回合快照（m01878 §1）。
# 为什么用 ContextVar 而不是给 _supersede 加参数：_supersede(conn, state) 的两参签名
# 是既有复现脚本/自测的桩点契约（Codex 的 review_concurrent_claim_repro_codex.py 与
# 本包 test_music_round4.py R4-3c 都直接包装它），加参数会把桩点打崩（TypeError =>
# route 静默回落），所以回合快照走 asyncio 上下文：每个请求的任务各有自己的副本，
# 后来的请求覆盖不到正在挂起的旧请求。
_TURN_CTX: "contextvars.ContextVar[Optional[Dict[str, Any]]]" = contextvars.ContextVar(
    "aitoy_music_turn", default=None
)


def _current_turn() -> Optional[Dict[str, Any]]:
    """本请求的独占回合快照（没有则为 None，一切判据 fail-open）。"""
    return _TURN_CTX.get()


def _shared_gen(conn) -> Tuple[Optional[int], bool]:
    """返回 (共享世代, 是否存在)。不存在（离线自测/旧主链）时按「无法判定」处理。"""
    value = getattr(conn, GEN_ATTR, None)
    if value is None or isinstance(value, bool):
        return None, False
    try:
        return int(value), True
    except Exception:
        return None, False


def _claim_shared_gen(conn, state: Dict[str, Any]) -> Optional[int]:
    """把当前共享世代记进 state —— **仅供诊断/兜底，不再作为回合判据**。

    m01878 §1：这个键活在 per-conn 共享 state 上，后一个音乐请求会覆盖它；旧请求
    若拿它当唯一依据，就会把自己误判成「当前回合」。任何「本请求是否还有效」的判断
    都必须用请求独占的 _new_turn() 快照（见 _turn_stale）。
    """
    value, present = _shared_gen(conn)
    state["shared_gen"] = int(value) if present else None
    return state["shared_gen"]


def _new_turn(conn) -> Dict[str, Any]:
    """请求独占的回合快照：受理时一次拍定，之后任何 await 都只与它比较。

    **不可变**（写一次就只读）：不含 state 引用、不被任何后续请求改写，因此
    「旧请求读到新快照」这类竞态在数据结构上不可能发生。
    """
    value, present = _shared_gen(conn)
    return {
        "id": uuid.uuid4().hex,  # 本请求标识（只用于日志）
        "gen": None,             # 本模块 gen（_supersede 之后由本请求填写）
        "shared_gen": int(value) if present else None,
    }


def _turn_stale(conn, turn: Optional[Dict[str, Any]]) -> str:
    """请求独占快照是否已被新输入取代（"" = 仍然有效，否则返回原因）。

    只读 turn 自己拍的共享世代；**不读 state["shared_gen"]**（会被后来的请求覆盖）。
    主链没有共享世代（离线自测/旧主链）或快照缺失时 fail-open，不拦截。
    """
    if not isinstance(turn, dict):
        return ""
    recorded = turn.get("shared_gen")
    if recorded is None:
        return ""
    current, present = _shared_gen(conn)
    if not present:
        return ""
    if int(current) != int(recorded):
        return "shared_gen"
    return ""


def _shared_stale(conn, state: Dict[str, Any]) -> bool:
    """兜底判据（旧调用点/没有请求快照时用）：共享世代变过 => 旧结果作废。

    注意：这里的 recorded 来自共享 state，可能已被后来的请求覆盖（m01878 §1）；
    请求路径一律优先用 _turn_stale(conn, turn)。
    """
    recorded = state.get("shared_gen")
    if recorded is None:
        return False
    current, present = _shared_gen(conn)
    if not present:
        return False
    return int(current) != int(recorded)


def _stale_after_await(conn, state: Optional[Dict[str, Any]], sid: str,
                       *, turn: Optional[Dict[str, Any]] = None) -> str:
    """长 await 之后的回合复核："" = 仍然有效，否则返回失效原因（只用于日志）。

    有 turn（请求独占快照）时以它为唯一共享世代依据；没有时才回落到 state。
    """
    if getattr(conn, "close_after_chat", False):
        return "closed"
    if getattr(conn, "sentence_id", None) != sid:
        return "superseded"
    if getattr(conn, "client_abort", False):
        return "aborted"
    if turn is not None:
        return _turn_stale(conn, turn)
    if state is not None and _shared_stale(conn, state):
        return "shared_gen"
    return ""


def _current(conn, state: Dict[str, Any], gen: int, sid: str, *,
             turn: Optional[Dict[str, Any]] = None) -> bool:
    """照抄 patches/aitoy_local_route.py:373-374 的 _is_current，并加本模块的 generation。

    判据（保持 4 参位置签名，自测 F3c/F3d 直接调用）：本模块 gen、conn.sentence_id、
    abort/close，外加**主链共享世代**（新输入一进来就作废）。

    给了 turn（请求独占快照）就以 turn 为唯一共享世代依据 —— **不再读会被后来请求
    覆盖的 state["shared_gen"]**（m01878 §1）；没给 turn 时才回落到 _shared_stale。
    """
    if _turn_stale(conn, turn):
        return False
    return (
        state.get("gen") == gen
        and getattr(conn, "sentence_id", None) == sid
        and not getattr(conn, "client_abort", False)
        and not getattr(conn, "close_after_chat", False)
        and (turn is not None or not _shared_stale(conn, state))
    )


def _turn_token(state: Dict[str, Any]) -> int:
    """本回合标识（停止时自增 => 旧结果一律作废）。"""
    return int(state.get("stop_counter") or 0)


def _dto(sentence_type, content_type, *, sentence_id: str, detail=None, file=None):
    from core.providers.tts.dto.dto import TTSMessageDTO

    return TTSMessageDTO(
        sentence_id=sentence_id,
        sentence_type=sentence_type,
        content_type=content_type,
        content_detail=detail,
        content_file=file,
    )


def _put(tts, item) -> bool:
    queue = getattr(tts, "tts_text_queue", None)
    if queue is None:
        return False
    queue.put(item)
    return True


async def _say(conn, tts, sid: str, text: str, *, final: bool = False) -> None:
    """说一句（TEXT）。final=True 才补 LAST/ACTION。

    关键：音乐 FILE 还没交付前**不能**下发 LAST——LAST 会触发
    core/handle/sendAudioHandle.py:52-55 的 send_tts_message(conn, "stop", None)，
    设备会立刻收尾（声音没了、聆听态提前恢复），等于把还没送到的那首歌掐掉。
    """
    from core.providers.tts.dto.dto import SentenceType, ContentType

    if text:
        _put(tts, _dto(SentenceType.MIDDLE, ContentType.TEXT, sentence_id=sid, detail=text))
        try:
            tts.store_tts_text(sid, text)
        except Exception:
            pass
        # round12：这句话的待播文本什么时候能清，取决于它有没有**真的被发出去过**。
        # 观察层在场时登记 pending（确认点 = 该 sid 的 sentence_start 实际 WS 发送成功）；
        # 不在场时什么也不做，交付路径退回「交付即清」（见 _arm_subtitle_pending）。
        _arm_subtitle_pending(conn, tts, sid, text)
    if final:
        _put(tts, _dto(SentenceType.LAST, ContentType.ACTION, sentence_id=sid))


def _clear_tts_text(tts, sid: str) -> None:
    """抹掉某 sentence_id 的「待播文本」：迟到的实时音频包再也配不到文本。

    为什么必须抹（2026-10-14 实机复现 + 源码定位，见 ROUND10 报告 §2）：
      * _say 先入队 MIDDLE/TEXT 再 store_tts_text(sid, text)；
      * install_reply_limit() 会把 tts.store_tts_text **永久**换成 store_spoken_text
        （它只在同 sid 尚未累积文本时才用调用方传进来的文本，否则回写的是包装队列里
        已经口播的累积文本）=> 交付音乐时那次 store_tts_text(sid, 曲名) 实际写回的是引导语原文；
      * REDACTED（resource_type=True）的实时分支
        core/providers/tts/huoshan_double_stream.py:521-536 每个 EVENT_TTSResponse 都会
        get_tts_text(conn.sentence_id)，非空就补一个 FIRST =>
        core/handle/sendAudioHandle.py:30-43 只对 FIRST 发 sentence_start =>
        板端把同一句话**第二次上屏**（zh-music-gain8-live.log:78/81，间隔 15.1s）。

    交付前清掉，本该配文本的那些实时包就落空（provider 那边只是不再补 FIRST）。
    只影响本模块自己开的这个 sentence_id：音乐 FILE 音频走 MIDDLE，本来就不发
    sentence_start，曲名也从没显示过；任何对话路径都不经这里。
    """
    fn = getattr(tts, "clear_tts_text", None)
    if fn is None:
        return
    try:
        fn(sid)
    except Exception:
        pass


# --------------------------------------------------------------------------
# round12 观察层：该连接 / 该 provider 实例的「实际 WS 发送」确认
# --------------------------------------------------------------------------
# 为什么必须确认「实际发送」而不是「入队 / 释放」：
#   * 音乐 wav 经 core/providers/tts/base.py:525 _process_audio_file_stream 逐帧存进
#     provider.before_stop_play_files（base.py:123-124 handle_audio_file），**只有**
#     huoshan_double_stream.py:539-542 收到上游 EVENT_SessionFinished 时才由
#     _process_before_stop_play_files()（base.py:549-553）把它们放进播放队列。
#     这条链路上**没有任何超时**：上游不回结束响应，音乐就永远不放。
#   * 进了 tts_audio_queue 也不等于发出去：还要过 _audio_play_priority_thread
#     （base.py:414-465）-> sendAudioMessage（sendAudioHandle.py:21-55）-> sendAudio
#     -> _do_send_audio -> conn.websocket.send（sendAudioHandle.py:277）。
#   * 所以本层的确认点只有两个：**bytes 真的写过 conn.websocket.send**（音乐首帧）
#     和 **json sentence_start 真的写过 conn.websocket.send**（字幕）。
#   * 「before_stop_play_files 被释放」只证明**释放**、不证明**发出**，更不证明有界；
#     本层只把它当辅助证据记 released_at，绝不拿它当停止条件。
ENV_RELEASE_BOUND = "AITOY_MUSIC_RELEASE_BOUND"
ENV_CANCEL_BOUND = "AITOY_MUSIC_CANCEL_BOUND"
ENV_STOP_BOUND = "AITOY_MUSIC_STOP_BOUND"
ENV_ANNOUNCE_BOUND = "AITOY_MUSIC_ANNOUNCE_BOUND"
ENV_SUBTITLE_BOUND = "AITOY_MUSIC_SUBTITLE_BOUND"
DEFAULT_RELEASE_BOUND = 20.0     # 交付后等「首帧真的上 WS」的上限（秒）
HARD_RELEASE_BOUND = 120.0
DEFAULT_CANCEL_BOUND = 5.0       # 有界 cancel_session：只证明取消请求发出
HARD_CANCEL_BOUND = 30.0
DEFAULT_STOP_BOUND = 5.0         # 有界 stop：send_tts_message 内部会等播放排空，可能长阻塞
HARD_STOP_BOUND = 30.0
DEFAULT_ANNOUNCE_BOUND = 8.0     # 有界等「失败口播是否真的送达」
HARD_ANNOUNCE_BOUND = 60.0
DEFAULT_SUBTITLE_BOUND = 30.0    # 字幕 pending 的失效窗口（超时即撤销，绝不跨回合）
HARD_SUBTITLE_BOUND = 120.0
ENV_INTRO_BOUND = "AITOY_MUSIC_INTRO_BOUND"
DEFAULT_INTRO_BOUND = 8.0        # 等「本回合引导字幕真的上屏」的上限；超时**不交付音乐**（见 _await_intro_subtitle）
HARD_INTRO_BOUND = 60.0
ENV_SETTLE_BOUND = "AITOY_MUSIC_SETTLE_BOUND"
DEFAULT_SETTLE_BOUND = 12.0      # 非交付收尾（失败句/停止句）等「设备侧 stop 真的下发」的上限
HARD_SETTLE_BOUND = 60.0

_MISSING = object()
_WATCHES: List["MusicReleaseWatch"] = []


def _bound(env: str, default: float, hard: float) -> float:
    """有界超时读取：非法/越界一律夹到 [0.2, hard]，绝不接受 0 或负值（那就是无界）。"""
    return _env_float(env, default, 0.2, hard)


def _ws_json_kind(payload: str) -> Optional[str]:
    """识别 TTS 控制 json（只看 type=='tts'，避免把 stt/显示报文算成字幕）。"""
    if '"tts"' not in payload:
        return None
    try:
        msg = json.loads(payload)
    except Exception:
        return None
    if not isinstance(msg, dict) or msg.get("type") != "tts":
        return None
    return str(msg.get("state") or "")


def _ws_json_text(payload: str) -> Optional[str]:
    try:
        msg = json.loads(payload)
    except Exception:
        return None
    if not isinstance(msg, dict):
        return None
    text = msg.get("text")
    return text if isinstance(text, str) else None


class MusicReleaseWatch:
    """**本连接 / 本 provider 实例**的透明观察包装（绝不全局替换其它对话）。

    只做三件事，全部是「实际发出去」的证据：
      1. 本回合音乐 FILE 的**首编码帧**是否真的写过 conn.websocket.send；
      2. 某 sid 的 sentence_start 是否真的写过 conn.websocket.send；
      3. provider 是否真的释放过 before_stop_play_files（辅助证据，不作停止条件）。

    安装幂等（重复 install() 不叠加包装）；uninstall() 把每个被换掉的属性删回原实现，
    可撤销、可重复调用。包装失败时 install() 返回 False —— 调用方必须退回旧行为并如实
    记录「无法确认」，绝不允许在没有证据的情况下声称首帧已下发。
    """

    def __init__(self, conn, tts):
        self.conn = conn
        self.tts = tts
        self.installed = False
        self._restore: List[Tuple[Any, str, bool, Any, Any]] = []
        self._file_frames: Dict[int, Any] = {}
        self._release_sid: Optional[str] = None
        self._music_path: Optional[str] = None
        self._orig_ws_send = None
        self._orig_put = None
        self._orig_file_stream = None
        self._orig_before_stop = None
        self._orig_start_session = None
        self.first_frame_event = asyncio.Event()
        self.first_frame_sent = False
        self.first_frame_at: Optional[float] = None
        self.file_frames_seen = 0
        self.released_at: Optional[float] = None
        self.released_frames = 0
        self.subtitles: List[Tuple[float, Optional[str]]] = []
        self.subtitle_duplicates = 0
        self.subtitle_orphans = 0
        self.subtitle_late_after_revoke = 0
        self.pending: List[Dict[str, Any]] = []
        self.queue_items: List[Tuple[float, str, str, Any]] = []
        self.ws_bytes_sent = 0
        self.ws_json_sent = 0
        # round12：设备侧收尾（tts/stop）是否真的写过 conn.websocket.send。
        # stop 的 payload 里没有 sentence_id，归因只能按观察当时的 conn.sentence_id 推断（如实记录）。
        self.stops: List[Tuple[float, Optional[str]]] = []
        self._settle_sid: Optional[str] = None
        self._settle_event: Optional[asyncio.Event] = None
        self.settled = False
        self.settled_at: Optional[float] = None
        self._reap_task: Optional[asyncio.Task] = None

    # ---- 安装 / 卸载（幂等 + 可撤销） ----------------------------------
    def install(self) -> bool:
        if self.installed and self.verify():
            return True
        if self.installed:
            self.uninstall()
        if self.tts is None:
            return False
        try:
            ws = getattr(self.conn, "websocket", None)
            if ws is not None:
                self._orig_ws_send = self._swap(ws, "send", self._ws_send)
            queue = getattr(self.tts, "tts_audio_queue", None)
            if queue is not None:
                self._orig_put = self._swap(queue, "put", self._q_put)
            self._orig_file_stream = self._swap(
                self.tts, "_process_audio_file_stream", self._file_stream)
            self._orig_before_stop = self._swap(
                self.tts, "_process_before_stop_play_files", self._before_stop)
            if hasattr(self.tts, "start_session"):
                self._orig_start_session = self._swap(
                    self.tts, "start_session", self._start_session_preserve_pending)
        except Exception as exc:
            logger.warning("[aitoy music] watch install failed: {}", redact(exc))
            self.uninstall()
            return False
        self.installed = True
        logger.info("[aitoy music] watch installed wrappers={}", len(self._restore))
        return True

    def _swap(self, owner, name: str, wrapper):
        """把 owner.name 换成 wrapper；记下原实现（含「本来没有实例属性」这一情形）。"""
        bound = getattr(owner, name)
        had = name in getattr(owner, "__dict__", {})
        prev = owner.__dict__.get(name) if had else _MISSING
        setattr(owner, name, wrapper)
        self._restore.append((owner, name, had, prev, wrapper))
        return bound

    @staticmethod
    def _unswap(owner, name: str, had: bool, prev) -> None:
        try:
            if had:
                setattr(owner, name, prev)
            else:
                delattr(owner, name)
        except Exception:
            pass

    def verify(self) -> bool:
        """包装是否仍在位（别的代码可能又换过一层）。"""
        return bool(self._restore) and all(
            getattr(o, n, None) is w for o, n, _h, _p, w in self._restore)

    def uninstall(self) -> bool:
        for owner, name, had, prev, w in reversed(self._restore):
            # 只还原「现在仍然是我们这一层」的属性。若中途有别的代码又覆盖过它，
            # 那已经是别人的实现：_unswap 会把我们的旧快照写回去，等于悄悄回滚
            # 别人的修补。宁可留下别人那一层，也不动它。
            if getattr(owner, name, _MISSING) is w:
                self._unswap(owner, name, had, prev)
        self._restore.clear()
        task = self._reap_task
        self._reap_task = None
        if task is not None and not task.done():
            task.cancel()
        self._file_frames.clear()
        self.installed = False
        return True

    # ---- 包装器（一律委托原方法） --------------------------------------
    async def _ws_send(self, payload, *args, **kwargs):
        file_frame = False
        if isinstance(payload, (bytes, bytearray, memoryview)):
            if self._file_frames and id(payload) in self._file_frames:
                file_frame = True
        kind = _ws_json_kind(payload) if isinstance(payload, str) else None
        # 只有 await 正常返回才算「实际 WS 发送成功」；抛异常时什么都不记。
        result = await self._orig_ws_send(payload, *args, **kwargs)
        if isinstance(payload, (bytes, bytearray, memoryview)):
            self.ws_bytes_sent += 1
            if file_frame:
                self._note_first_file_frame()
        if kind is not None:
            self.ws_json_sent += 1
            if kind == "sentence_start":
                self._note_subtitle(payload)
            elif kind == "stop":
                self._note_stop(payload)
        return result

    def _q_put(self, item, *args, **kwargs):
        try:
            st = getattr(item, "sentence_type", None)
            ct = getattr(item, "content_type", None)
            self.queue_items.append((time.monotonic(),
                                     str(getattr(st, "name", st)),
                                     str(getattr(ct, "value", ct)),
                                     getattr(item, "sentence_id", None)))
            if len(self.queue_items) > 128:
                del self.queue_items[:-128]
        except Exception:
            pass
        return self._orig_put(item, *args, **kwargs)

    def _file_stream(self, tts_file, callback=None, *args, **kwargs):
        orig = self._orig_file_stream
        if orig is None or callback is None or not self._music_path:
            return orig(tts_file, callback, *args, **kwargs)
        try:
            same = os.path.abspath(str(tts_file)) == os.path.abspath(self._music_path)
        except Exception:
            same = False
        if not same:
            return orig(tts_file, callback, *args, **kwargs)

        def _tagged(frame):
            self._note_file_frame_bytes(frame)
            return callback(frame)

        return orig(tts_file, callback=_tagged, *args, **kwargs)

    def _before_stop(self, *args, **kwargs):
        try:
            frames = len(getattr(self.tts, "before_stop_play_files", None) or [])
        except Exception:
            frames = 0
        result = self._orig_before_stop(*args, **kwargs)
        self.released_at = time.monotonic()
        self.released_frames = frames
        logger.info("[aitoy music] watch: before_stop released frames={}", frames)
        return result

    async def _start_session_preserve_pending(self, session_id, *args, **kwargs):
        # Live huoshan start_session closes an active previous connection; base.close
        # clears the whole map, including the new text registered before FIRST is
        # consumed. Delegate first, then restore only THIS current, unconfirmed,
        # non-revoked subtitle. No FIRST is emitted here and confirmed text stays clear.
        result = await self._orig_start_session(session_id, *args, **kwargs)
        if not self.installed or getattr(self.conn, "sentence_id", None) != session_id:
            return result
        item = self._latest_for(session_id)
        if (item is None or item["confirmed"] or item["revoked_at"] is not None
                or time.monotonic() >= item["deadline"]):
            return result
        # Do not overwrite an existing provider value (limit/filter remains owner).
        mapping = getattr(self.tts, "_sentence_text_map", None)
        if isinstance(mapping, dict) and not mapping.get(session_id):
            self.tts.store_tts_text(session_id, item["text"])
            logger.info("[aitoy music] session start preserved pending subtitle sid={}", session_id)
        return result

    # ---- 音乐首帧 ------------------------------------------------------
    def begin_release(self, sid: str, path) -> None:
        """交付 FILE 之后开始等首帧：重置事件、记 sid、登记本回合的音乐文件。"""
        self._release_sid = sid
        self.first_frame_sent = False
        self.first_frame_at = None
        self.released_at = None
        self.released_frames = 0
        self.first_frame_event.clear()
        self._music_path = str(path) if path else None
        self._file_frames.clear()
        self.file_frames_seen = 0

    def _note_file_frame_bytes(self, frame) -> None:
        self.file_frames_seen += 1
        try:
            self._file_frames[id(frame)] = frame  # 强引用：id 只在对象存活期间唯一
            if len(self._file_frames) > 8192:
                keep = id(frame)
                self._file_frames.clear()
                self._file_frames[keep] = frame
        except Exception:
            pass

    def _note_first_file_frame(self) -> None:
        if self.first_frame_sent:
            return
        self.first_frame_sent = True
        self.first_frame_at = time.monotonic()
        self.first_frame_event.set()
        logger.info("[aitoy music] watch: first FILE frame actually sent sid={}", self._release_sid)

    def drop_file_frames(self) -> int:
        n = len(self._file_frames)
        self._file_frames.clear()
        return n

    # ---- 收尾：设备侧 stop 是否真的下发 --------------------------------
    def begin_settle(self, sid: str) -> Optional[asyncio.Event]:
        """开始等「本回合的收尾真的下发到设备」。

        与 begin_release 分开：前者等**播放帧**（交付路径），这里等**收尾**
        （失败句 / 停止句那条非交付路径）。超时只说明「没等到证据」，绝不等于已收尾。
        """
        self._settle_sid = sid
        self.settled = False
        self.settled_at = None
        if self._settle_event is None:
            self._settle_event = asyncio.Event()
        self._settle_event.clear()
        return self._settle_event

    def _note_stop(self, payload: str) -> None:
        attributed = getattr(self.conn, "sentence_id", None)
        self.stops.append((time.monotonic(), attributed))
        if len(self.stops) > 64:
            del self.stops[:-64]
        # 与字幕同样的归属限制：payload 没有 sentence_id，attributed 只是上下文推断值。
        if self._settle_event is not None and not self.settled:
            self.settled = True
            self.settled_at = time.monotonic()
            self._settle_event.set()
            logger.info("[aitoy music] watch: device stop actually sent (attributed sid={}) "
                        "waiting_for={}", attributed, self._settle_sid)

    # ---- 字幕 pending（清空时机） --------------------------------------
    def arm_subtitle(self, sid: str, text: str) -> Dict[str, Any]:
        """登记「这句话的待播文本还没被 provider 消费掉」。"""
        now = time.monotonic()
        item: Dict[str, Any] = {
            "sid": sid, "text": text, "armed_at": now,
            "deadline": now + _bound(ENV_SUBTITLE_BOUND, DEFAULT_SUBTITLE_BOUND, HARD_SUBTITLE_BOUND),
            "confirmed": False, "revoked_at": None, "event": asyncio.Event(),
        }
        self.pending.append(item)
        if len(self.pending) > 64:
            del self.pending[:-64]
        self._arm_reaper()
        return item

    def _latest_for(self, sid: Optional[str]):
        for item in reversed(self.pending):
            if item["sid"] == sid:
                return item
        return None

    def oldest_unconfirmed(self):
        for item in self.pending:
            if not item["confirmed"] and item["revoked_at"] is None:
                return item
        return None

    def _note_subtitle(self, payload: str) -> None:
        self.subtitles.append((time.monotonic(), _ws_json_text(payload)))
        current = getattr(self.conn, "sentence_id", None)
        # 归属：subtitle payload 里没有 sentence_id（send_tts_message 的 payload 只有
        # type/state/text/session_id），所以只能按 conn.sentence_id —— 它才是这句话的 sid ——
        # 去匹配**本 sid 最新的未确认 pending**。只有当本 sid 根本没有任何 pending 时，才退回
        # 「最老的未确认 pending」；否则上一回合遗留的 pending 会抢走本回合的确认（门会白等）。
        mine = [p for p in self.pending if p["sid"] == current] if current is not None else []
        item = None
        for p in reversed(mine):
            if not p["confirmed"] and p["revoked_at"] is None:
                item = p
                break
        if item is None and not mine:
            item = self.oldest_unconfirmed()
        if item is None:
            if any(p["confirmed"] for p in mine):
                # 同一句二次上屏（round11 生产日志里的 15.1s 复现）
                self.subtitle_duplicates += 1
                logger.warning("[aitoy music] watch: duplicate sentence_start sid={} "
                               "(同一句二次上屏)", current)
            elif any(p["revoked_at"] is not None for p in mine):
                # round11 的丢字幕签名：映射在 provider 消费之前就被清掉了，
                # 这条迟到的 sentence_start 正好证明那句话最终没能上屏。
                self.subtitle_late_after_revoke += 1
                logger.warning("[aitoy music] watch: sentence_start arrived AFTER its pending "
                               "was revoked sid={} (字幕丢失签名)", current)
            else:
                self.subtitle_orphans += 1
            return
        item["confirmed"] = True
        item["confirmed_at"] = time.monotonic()
        try:
            item["event"].set()
        except Exception:
            pass
        if self._latest_for(item["sid"]) is item:
            _clear_tts_text(self.tts, item["sid"])
            logger.info("[aitoy music] watch: subtitle confirmed, text cleared sid={}", item["sid"])

    def _revoke(self, item) -> None:
        if item["confirmed"] or item["revoked_at"] is not None:
            return
        item["revoked_at"] = time.monotonic()
        try:
            item["event"].set()
        except Exception:
            pass
        if self._latest_for(item["sid"]) is item:
            _clear_tts_text(self.tts, item["sid"])
        logger.info("[aitoy music] watch: subtitle pending expired without confirmation sid={}",
                    item["sid"])

    def revoke_pending(self, sid: Optional[str] = None) -> int:
        n = 0
        for item in list(self.pending):
            if item["confirmed"] or item["revoked_at"] is not None:
                continue
            if sid is not None and item["sid"] != sid:
                continue
            self._revoke(item)
            n += 1
        return n

    def _arm_reaper(self) -> None:
        task = self._reap_task
        if task is not None and not task.done():
            return
        try:
            loop = asyncio.get_running_loop()
        except RuntimeError:
            return
        self._reap_task = loop.create_task(self._reap_expired())

    async def _reap_expired(self) -> None:
        """有界撤销失效 pending：绝不跨回合把旧文本留在映射里。"""
        try:
            while True:
                now = time.monotonic()
                live = [p for p in self.pending
                        if not p["confirmed"] and p["revoked_at"] is None]
                if not live:
                    return
                nxt = min(p["deadline"] for p in live)
                if nxt > now:
                    await asyncio.sleep(min(nxt - now, 60.0))
                    continue
                for item in list(live):
                    if item["deadline"] <= now:
                        self._revoke(item)
                cutoff = now - 120.0
                self.pending = [p for p in self.pending
                                if (not p["confirmed"] and p["revoked_at"] is None)
                                or p["armed_at"] > cutoff]
        except asyncio.CancelledError:
            return
        except Exception as exc:
            logger.warning("[aitoy music] subtitle reaper failed: {}", redact(exc))


def _watch_for(conn, tts, *, install: bool = True) -> Optional["MusicReleaseWatch"]:
    """取得（必要时安装）本连接 / 本 provider 实例的观察包装。

    幂等：同一个 (conn, tts) 永远只有一份包装；换 provider 实例会重建。
    装不上就返回 None —— 调用方必须退回旧行为，不得假装有证据。
    """
    if tts is None:
        return None
    watch = getattr(conn, "_aitoy_music_watch", None)
    if not isinstance(watch, MusicReleaseWatch) or watch.tts is not tts:
        if not install:
            return None
        watch = MusicReleaseWatch(conn, tts)
        try:
            setattr(conn, "_aitoy_music_watch", watch)
        except Exception:
            return None
        _WATCHES.append(watch)
    if not install:
        return watch if watch.installed else None
    if not watch.install():
        return None
    return watch


def _drop_watch(conn) -> None:
    """撤销本连接的观察包装（回合收尾 / 进程退出）：每个被换掉的属性都删回原实现。"""
    watch = getattr(conn, "_aitoy_music_watch", None)
    if isinstance(watch, MusicReleaseWatch):
        try:
            watch.uninstall()
        except Exception:
            pass
        try:
            _WATCHES.remove(watch)
        except ValueError:
            pass
    try:
        setattr(conn, "_aitoy_music_watch", None)
    except Exception:
        pass


def _arm_subtitle_pending(conn, tts, sid: str, text: str) -> None:
    """登记「这句话的待播文本还没被 provider 消费掉」（清空时机的挂点）。

    只有在观察层**已经装好**时才登记：没有观察层就没有「字幕实际送达」的确认点，
    此时绝不能推迟清空，否则会退回 round11 的二次上屏；这种情况下交付路径仍按
    老办法（交付即清）处理，并如实记一条日志。
    """
    watch = _watch_for(conn, tts, install=False)
    if watch is None:
        return
    try:
        watch.arm_subtitle(sid, text)
    except Exception as exc:
        logger.warning("[aitoy music] arm subtitle failed: {}", redact(exc))


# ---- 音乐释放看门狗：有界收尾 ------------------------------------------------
def _cancel_release_watchdog(state: Dict[str, Any]) -> None:
    """撤销本回合的释放看门狗。**看门狗绝不取消/await 自身**：它只被动被这里取消。"""
    task = state.get("release_task")
    if task is not None and not task.done():
        try:
            task.cancel()
        except Exception:
            pass
    state["release_task"] = None


def _arm_release_watchdog(conn, state: Dict[str, Any], gen: int, sid: str,
                          watch: "MusicReleaseWatch", *,
                          turn: Optional[Dict[str, Any]] = None) -> None:
    """给「本回合音乐是否真的开始下发」装一个有界看门狗（同步返回，不阻塞主链）。

    turn（请求独占回合快照）一路带到收尾函数：收尾的每个 await 之后都要用它复核归属，
    否则取消等待期间来的新回合会被旧回合的收尾清掉音频。
    """
    prev = state.get("release_task")
    if prev is not None and not prev.done() and state.get("release_watch_for") != sid:
        try:
            prev.cancel()
        except Exception:
            pass
    state["release_watch_for"] = sid
    state["release_task"] = asyncio.create_task(
        _watch_release(conn, state, gen, sid, watch, turn))


async def _watch_release(conn, state: Dict[str, Any], gen: int, sid: str,
                         watch: "MusicReleaseWatch",
                         turn: Optional[Dict[str, Any]] = None) -> None:
    """有界等「首编码帧真的上 WS」；超时走有界收尾（绝不无限等上游结束响应）。"""
    if turn is None:
        turn = _current_turn()
    bound = _bound(ENV_RELEASE_BOUND, DEFAULT_RELEASE_BOUND, HARD_RELEASE_BOUND)
    t0 = time.monotonic()
    try:
        await asyncio.wait_for(watch.first_frame_event.wait(), timeout=bound)
    except asyncio.TimeoutError:
        logger.warning("[aitoy music] release watchdog timeout sid={} bound={}s released={}",
                       sid, bound, watch.released_at is not None)
        await _bounded_release_teardown(conn, state, gen, sid, watch, t0, turn=turn)
        return
    except asyncio.CancelledError:
        logger.info("[aitoy music] release watchdog cancelled sid={}", sid)
        raise
    state["first_sent_for"] = sid
    waited_ms = int(((watch.first_frame_at or time.monotonic()) - t0) * 1000)
    logger.info("[aitoy music] release watchdog: first frame confirmed sid={} after_ms={}",
                sid, waited_ms)
    if _current(conn, state, gen, sid, turn=turn):
        _note_dialogue(conn, "（音乐已确认下发到设备：首帧 WS 发送成功）")


# ---- 收尾看门狗：非交付路径（失败句 / 停止句）的有界结束 ---------------------
def _cancel_settle_watchdog(state: Dict[str, Any]) -> None:
    """撤销本回合的收尾看门狗（同样：它绝不取消/await 自身）。"""
    task = state.get("settle_task")
    if task is not None and not task.done():
        try:
            task.cancel()
        except Exception:
            pass
    state["settle_task"] = None


def _arm_settle_watchdog(conn, state: Dict[str, Any], gen: int, sid: str, *,
                         cause: str = "settle",
                         announce_text: Optional[str] = None,
                         turn: Optional[Dict[str, Any]] = None) -> bool:
    """给「非交付收尾」装一个有界守卫（同步返回，不阻塞主链）。

    返回 True **仅**表示守卫真的装上了；调用方不得据此宣称「已经收尾」。
    没有观察层（装不上 / 已被撤掉且再装失败）时返回 False 并如实记一条 —— 此时设备侧
    stop 无法确认，绝不臆造。
    """
    tts = getattr(conn, "tts", None)
    watch = _watch_for(conn, tts) if tts is not None else None
    if watch is None:
        logger.warning("[aitoy music] settle watchdog unavailable (no release watch); "
                       "device stop cannot be confirmed sid={} cause={}", sid, cause)
        return False
    prev = state.get("settle_task")
    if prev is not None and not prev.done() and state.get("settle_watch_for") != sid:
        try:
            prev.cancel()
        except Exception:
            pass
    text = announce_text or (SETTLE_TIMEOUT_ZH if cause == "settle" else RELEASE_TIMEOUT_ZH)
    state["settle_watch_for"] = sid
    state["settle_task"] = asyncio.create_task(
        _watch_settle(conn, state, gen, sid, watch, cause, text, turn))
    return True


async def _watch_settle(conn, state: Dict[str, Any], gen: int, sid: str,
                        watch: "MusicReleaseWatch", cause: str, announce_text: str,
                        turn: Optional[Dict[str, Any]] = None) -> None:
    """有界等「本回合的收尾真的下发到设备」；超时走同一套有界收尾。

    round12 never-finish 实测（真 provider + 假上游吞掉结束响应）暴露的**第二条**无界路径：
    失败句 / 停止句只往队列里放 LAST，而设备侧 stop 要等上游 SessionFinished →
    _process_before_stop_play_files → sendAudioMessage(LAST) 才发出；上游不回结束响应，这一轮
    **永远不结束**（交付看门狗只守「已交付音乐」那条路，守不到它）。这里也只认**实际发送成功**
    这一个证据；等不到就有界收尾，绝不无限依赖坏 provider。
    """
    if turn is None:
        turn = _current_turn()
    bound = _bound(ENV_SETTLE_BOUND, DEFAULT_SETTLE_BOUND, HARD_SETTLE_BOUND)
    t0 = time.monotonic()
    event = watch.begin_settle(sid)
    if event is None:
        return
    try:
        await asyncio.wait_for(event.wait(), timeout=bound)
    except asyncio.TimeoutError:
        logger.warning("[aitoy music] settle watchdog timeout sid={} bound={}s cause={} stops_seen={}",
                       sid, bound, cause, len(watch.stops))
        await _bounded_release_teardown(conn, state, gen, sid, watch, t0,
                                        cause="settle", announce_text=announce_text, turn=turn)
        return
    except asyncio.CancelledError:
        logger.info("[aitoy music] settle watchdog cancelled sid={}", sid)
        raise
    state["settled_for"] = sid
    logger.info("[aitoy music] settle watchdog: device stop confirmed sid={} after_ms={} cause={}",
                sid, int((time.monotonic() - t0) * 1000), cause)


async def _raw_ws_json(conn, message: Dict[str, Any]) -> bool:
    """直发一条控制 json（有界）。用于收尾 stop 与纯显示错误这两条路。"""
    ws = getattr(conn, "websocket", None)
    if ws is None:
        return False
    try:
        payload = json.dumps(message, ensure_ascii=False)
    except Exception:
        return False
    try:
        await asyncio.wait_for(ws.send(payload),
                               timeout=_bound(ENV_STOP_BOUND, DEFAULT_STOP_BOUND, HARD_STOP_BOUND))
        return True
    except asyncio.CancelledError:
        raise
    except Exception as exc:
        logger.warning("[aitoy music] raw ws json send failed: {}", redact(exc))
        return False


def _purge_playing_audio(conn, tts, sid: Optional[str], *, why: str) -> Dict[str, Any]:
    """把**本连接播放通道里已排队的旧音频**清掉（同步、有界、尽力而为）。

    为什么必须有这一步（round12 stop 实测，stop 后旧音乐继续放 7.9s/133 帧）：
      * 音乐 FILE 一旦交付，play 线程就按 60ms 间隔把帧灌进 conn.audio_rate_controller；
      * clear_queues()（connection.py:1686）只清 provider 的 tts_text_queue/tts_audio_queue，
        **清不到 controller 内部 self.queue 里已排队的包**；
      * client_abort 标记又会被 _open_reply 立刻复位（毫秒级），发送循环的 send_callback
        在 60ms 节拍上才检查它 => 靠 abort 标记停不住已经排队的音频。
    所以显式 stop_sending()（取消发送任务）+ reset()（清空队列并把 queue_empty_event 置位，
    让 _wait_for_audio_completion 不再空等）。任何异常都只记账不抛出：收尾路径不允许再无界。
    只碰 conn.audio_rate_controller —— 不动 provider 的内部缓存/before_stop_play_files（那是
    观察层 drop_file_frames 与 provider 自己的 FIRST clear() 的事）。
    """
    info: Dict[str, Any] = {"controller": False, "send_task_stopped": False,
                           "queue_cleared": False, "error": None}
    rc = getattr(conn, "audio_rate_controller", None)
    if rc is None:
        info["error"] = "no controller"
        logger.info("[aitoy music] purge released audio: no rate controller sid={} why={}",
                    sid, why)
        return info
    try:
        rc.stop_sending()
        info["send_task_stopped"] = True
    except Exception as exc:
        info["error"] = redact(exc)
    try:
        rc.reset()
        info["controller"] = True
        info["queue_cleared"] = True
    except Exception as exc:
        info["error"] = info["error"] or redact(exc)
    if info["queue_cleared"] or info["send_task_stopped"]:
        logger.info("[aitoy music] purged released audio sid={} why={} stop_sending={} "
                    "queue_cleared={}", sid, why, info["send_task_stopped"], info["queue_cleared"])
    else:
        logger.warning("[aitoy music] purge released audio failed sid={} why={} err={}",
                       sid, why, info["error"])
    return info


async def _bounded_stop(conn) -> str:
    """有界地**真发**一次 tts stop，返回实际走的通道名（记账用）。

    send_tts_message 内部会 await _wait_for_audio_completion（sendAudioHandle.py:58），
    播放没排空就可能长时间阻塞 => 必须 wait_for 包；超时/失败改直发 raw json。
    两条路都是真发，只是分开记账，绝不写成「已停止播放」这种没有证据的话。
    """
    bound = _bound(ENV_STOP_BOUND, DEFAULT_STOP_BOUND, HARD_STOP_BOUND)
    try:
        from core.handle.sendAudioHandle import send_tts_message

        await asyncio.wait_for(send_tts_message(conn, "stop", None), timeout=bound)
        return "send_tts_message"
    except asyncio.CancelledError:
        raise
    except asyncio.TimeoutError:
        logger.warning("[aitoy music] send_tts_message(stop) not settled in {}s; raw json fallback",
                       bound)
    except Exception as exc:
        logger.warning("[aitoy music] send_tts_message(stop) failed: {}; raw json fallback",
                       redact(exc))
    ok = await _raw_ws_json(conn, {"type": "tts", "state": "stop",
                                   "session_id": getattr(conn, "session_id", None)})
    try:
        conn.clearSpeakStatus()
    except Exception:
        pass
    controller = getattr(conn, "audio_rate_controller", None)
    if controller is not None:
        try:
            controller.stop_sending()
        except Exception:
            pass
    return "raw_json" if ok else "failed"


async def _await_subtitle_item(item: Dict[str, Any]) -> None:
    event = item.get("event")
    if event is not None:
        await event.wait()


async def _await_intro_subtitle(conn, watch: "MusicReleaseWatch", sid: str) -> str:
    """有界等「本回合引导字幕真的上屏了」，返回值三态：

      * "confirmed" —— 该 sid 的 sentence_start **实际 WS 发送成功**（可以交付音乐）；
      * "absent"    —— 本 sid 没有可等的 pending（无事可等，照常交付）；
      * "late"      —— 窗口内没等到 => **音乐不上**。

    为什么 "late" 不是「照常交付」：provider 在迟响应下会把带文本的 FIRST 排在 500 个音乐帧
    **之后**（round12 late-first 实测：首个 FILE 帧 +1.07s 已下发，TTSResponse +2.0s 才到，
    该回合 sentence_start 全程没上过 WS）—— 交付音乐就是「音乐压过还没播的引导语」。
    有界性又排除「无界等它迟早会来」，所以在窗口外**主动放弃这次播放**（有界收尾 + 诚实提示），
    而不是把音乐排到引导语前面。绝不假装确认过，也绝不用无界等待换顺序。
    """
    bound = _bound(ENV_INTRO_BOUND, DEFAULT_INTRO_BOUND, HARD_INTRO_BOUND)
    item = watch._latest_for(sid)
    if item is None:
        logger.info("[aitoy music] intro subtitle: no pending to confirm sid={}", sid)
        return "absent"
    if item.get("confirmed"):
        return "confirmed"
    event = item.get("event")
    if event is None:
        logger.warning("[aitoy music] intro subtitle: pending without event sid={}", sid)
        return "absent"
    t0 = time.monotonic()
    try:
        await asyncio.wait_for(event.wait(), timeout=bound)
    except asyncio.TimeoutError:
        logger.warning("[aitoy music] intro subtitle NOT confirmed in {}s; music will be withheld "
                       "sid={}", bound, sid)
        return "late"
    if not item.get("confirmed"):
        # 事件被置位但确认没成立（例如等待期间 pending 被撤销）：同样按「没确认」处理
        logger.warning("[aitoy music] intro subtitle woke without confirmation; music withheld "
                       "sid={}", sid)
        return "late"
    logger.info("[aitoy music] intro subtitle confirmed before delivery sid={} waited={}s",
                sid, round(time.monotonic() - t0, 3))
    return "confirmed"


async def _bounded_failure_announce(conn, state: Dict[str, Any], gen: int, sid: str,
                                    watch: "MusicReleaseWatch", tts,
                                    announce_text: Optional[str] = None, *,
                                    turn: Optional[Dict[str, Any]] = None,
                                    cause: str = "release") -> bool:
    """隔离旧会话之后，用一个**有效的收尾 sid** 说一句失败提示（有界）。

    返回 True 仅当「这句话的字幕真的发出去过」（= 语音通道确实恢复了）；
    否则如实记「口播未送达」，并补一条纯显示错误（send_display_message 那条路）。
    绝不无限重试 TTS。

    round12 补丁一：这里会**改写 conn.sentence_id**（换成收尾 sid），所以进门先复核本回合
    是否仍持有通道；等字幕的等待之后也要再复核一次。归属已失时什么都不发 —— 否则新回合的
    sentence_id 会被覆盖，它的音频会被 sendAudioMessage 的 sid 判据整批丢弃。
    """
    if tts is None:
        return False
    if turn is None:
        turn = _current_turn()

    def _owned() -> bool:
        return _current(conn, state, gen, sid, turn=turn)

    if not _owned():
        logger.info("[aitoy music] release teardown: closing line skipped, turn superseded sid={} "
                    "cause={}", sid, cause)
        return False
    from core.providers.tts.dto.dto import SentenceType, ContentType

    text = announce_text or RELEASE_TIMEOUT_ZH
    closing = uuid.uuid4().hex
    conn.sentence_id = closing
    try:
        from patches.aitoy_reply_limit import install_reply_limit

        install_reply_limit(tts, closing, new_reply=True)
    except Exception:
        pass
    _clear_tts_text(tts, closing)
    _put(tts, _dto(SentenceType.FIRST, ContentType.ACTION, sentence_id=closing))
    await _say(conn, tts, closing, text, final=True)
    item = watch.oldest_unconfirmed()
    delivered = False
    if item is not None and item["sid"] == closing:
        try:
            await asyncio.wait_for(
                _await_subtitle_item(item),
                timeout=_bound(ENV_ANNOUNCE_BOUND, DEFAULT_ANNOUNCE_BOUND, HARD_ANNOUNCE_BOUND))
            delivered = bool(item["confirmed"])
        except asyncio.TimeoutError:
            delivered = False
        except asyncio.CancelledError:
            raise
    if delivered:
        logger.info("[aitoy music] release teardown: failure announcement confirmed sid={} cause={}",
                    closing, cause)
        return True
    # 等字幕的等待里也可能被新回合取代：那就不再往通道里插任何东西（连纯显示兜底也不插，
    # 免得显示内容与新回合的 STT 抢屏），如实记「未送达」。
    # 注意判据是「收尾 sid 是否仍然有效」：本函数开头刚把 conn.sentence_id 换成 closing，
    # 用旧 sid 判会永远为假（那会把正常的显示兜底也一起吞掉）。
    if not _current(conn, state, gen, closing, turn=turn):
        logger.warning("[aitoy music] release teardown: announcement NOT confirmed as spoken "
                       "(turn superseded during wait) sid={} closing={} cause={}",
                       sid, closing, cause)
        return False
    shown = await _raw_ws_json(conn, {"type": "stt", "text": text,
                                      "session_id": getattr(conn, "session_id", None)})
    logger.warning("[aitoy music] release teardown: announcement NOT confirmed as spoken "
                   "(display fallback={}) sid={}", shown, closing)
    _note_dialogue(conn, "（音乐没有开始播放；失败提示也未能确认送达设备）")
    return False


async def _bounded_release_teardown(conn, state: Dict[str, Any], gen: int, sid: str,
                                    watch: "MusicReleaseWatch", t0: float, *,
                                    cause: str = "release",
                                    announce_text: Optional[str] = None,
                                    turn: Optional[Dict[str, Any]] = None) -> None:
    """有界收尾：cancel 请求 + 隔离旧会话 + 真实 stop + 诚实记账 + 有效收尾 sid。

    严格有界：cancel_bound + stop_bound + announce_bound，绝不无限等待；也绝不假装
    「用户听到了失败口播」——只有真的收到该 sid 的 sentence_start 才算通道恢复。
    看门狗**不会取消/await 自身**，本函数由它顺序调用。

    round12 用户三项补丁之一：**每个 await 之后都重新确认回合归属**（用请求独占的 turn
    快照，而不是会被后来请求覆盖的 state["shared_gen"]）。cancel_session 的等待里完全可能
    来了新输入：新回合已经拿到同一个 provider / 同一条 WS / 同一个 rate controller；此时若
    照旧 purge + stop + 建收尾 sid，就会清掉**新回合**的音频、把它的 sentence_id 覆盖掉。
    所以取消等待之后一旦发现本回合已失效：只撤销**旧 sid 自己**的 pending 与帧引用、记一笔
    诊断，一个字节都不碰通道（不 purge、不 stop、不说收尾话、不改 state 的 playing/failed_for）。
    """
    if turn is None:
        turn = _current_turn()
    failure_key = {"settle": "settle_failed_for", "intro": "intro_failed_for"}.get(
        cause, "release_failed_for")
    text = announce_text or {"settle": SETTLE_TIMEOUT_ZH, "intro": INTRO_LATE_ZH}.get(
        cause, RELEASE_TIMEOUT_ZH)
    label = "settle" if cause == "settle" else ("intro" if cause == "intro" else "release")

    def _owned() -> bool:
        """本回合是否仍然持有这条通道（新输入/停止/关闭都会让它为假）。"""
        return _current(conn, state, gen, sid, turn=turn)

    def _isolate_old() -> Tuple[int, int]:
        """只撤销旧 sid 自己的隔离动作；安全，不碰新回合的任何东西。"""
        return watch.revoke_pending(sid), watch.drop_file_frames()
    if not _owned():
        # 回合已被新输入取代：一个字节都不许碰新回合的通道（尤其不许发 stop）。
        revoked, dropped = _isolate_old()
        state[failure_key] = sid
        logger.info("[aitoy music] release teardown skipped: turn superseded sid={} cause={} "
                    "revoked={} frames_dropped={}", sid, cause, revoked, dropped)
        return
    # 一律用**观察层认定的那个 provider 实例**（就是本回合真正在跑的那个），
    # conn.tts 只作兜底：包装挂在谁身上，收尾就必须对谁下手。
    tts = getattr(watch, "tts", None) or getattr(conn, "tts", None)

    # ① 有界 cancel_session：只证明「取消请求已发出」，**不证明取消已完成**。
    cancel_sent = False
    if tts is not None:
        fn = getattr(tts, "cancel_session", None)
        if fn is not None:
            try:
                await asyncio.wait_for(
                    fn(sid), timeout=_bound(ENV_CANCEL_BOUND, DEFAULT_CANCEL_BOUND, HARD_CANCEL_BOUND))
                cancel_sent = True
            except asyncio.TimeoutError:
                logger.warning("[aitoy music] cancel_session not acked within bound sid={}", sid)
            except asyncio.CancelledError:
                raise
            except Exception as exc:
                logger.warning("[aitoy music] cancel_session failed sid={}: {}", sid, redact(exc))

    # ①b round12 补丁一：**取消等待结束之后重新确认归属**。这段等待里新输入完全可能接管；
    #     通道（provider / WS / rate controller）是共享的，此时继续①之后的动作就等于拿旧回合
    #     的收尾去砸新回合。失效时只做「旧 sid 自己的隔离」并如实记一笔诊断，绝不碰通道。
    if not _owned():
        revoked, dropped = _isolate_old()
        state[failure_key] = sid
        logger.info("[aitoy music] {} teardown stopped after cancel wait: turn superseded sid={} "
                    "cancel_sent={} revoked={} frames_dropped={}",
                    label, sid, cancel_sent, revoked, dropped)
        return

    # ② 隔离旧会话：撤销不再有效的字幕 pending（旧文本绝不污染新回合）+ 丢弃 FILE 帧引用。
    #    注意：provider 已经持有的 before_stop_play_files **不在这里强删** —— 文件消费者
    #    还没退出，删了会让 TTS 线程读到坏文件；新回合的 FIRST 会自行 clear()（huoshan:321）。
    revoked = watch.revoke_pending(sid)
    dropped = watch.drop_file_frames()

    # ③ 清掉播放通道里已排队的旧音频（round12 stop 实测：不做这步旧音乐还能继续放 7.9s）。
    purged = _purge_playing_audio(conn, tts, sid, why=cause + "-teardown")

    # ④ 真实 stop（有界）。
    stop_mode = await _bounded_stop(conn)

    # ④b round12 补丁一：stop 的等待里同样可能有新回合接管（_bounded_stop 自己做 raw 兜底时
    #     也会 await）。失效时不再记账、不再说话 —— 尤其**不能**去建收尾 sid（那会把新回合的
    #     conn.sentence_id 覆盖掉，使它的音频被 sendAudioMessage 的 sid 判据丢弃）。
    if not _owned():
        state[failure_key] = sid
        logger.info("[aitoy music] {} teardown: turn superseded during stop wait sid={} "
                    "cancel_sent={} stop={} (no closing line, channel left to the new turn)",
                    label, sid, cancel_sent, stop_mode)
        return

    # ⑤ 如实记账（绝不写「已经放了」「已停止播放」这类没有证据的话）。
    state[failure_key] = sid
    state["failed_for"] = sid
    state["playing"] = False
    _cancel_slow_notice(state)
    waited = time.monotonic() - t0
    logger.warning("[aitoy music] {} watchdog gave up sid={} waited={}s cancel_sent={} "
                   "revoked={} frames_dropped={} purged={} stop={}",
                   label, sid, round(waited, 3),
                   cancel_sent, revoked, dropped,
                   "%s/%s" % (purged.get("send_task_stopped"), purged.get("queue_cleared")),
                   stop_mode)
    if cause == "settle":
        _note_dialogue(conn, "（收尾没有确认：提示语发出后 %.1f 秒内没有看到设备侧 stop 下发）"
                      % waited)
    elif cause == "intro":
        # 诚实口径：说的是「音乐没有排到引导语前面」，不是「音乐坏了」。
        _note_dialogue(conn, "（音乐没有播放：开场提示在 %.1f 秒内没有上屏，音乐没有排到它前面）"
                      % waited)
    else:
        _note_dialogue(conn, "（音乐没有开始播放：交付后 %.1f 秒内没有确认到任何播放帧下发）" % waited)

    # ⑥ 隔离之后再建一个**有效的收尾 sid** 说失败提示；说不到就如实记「未送达」。
    await _bounded_failure_announce(conn, state, gen, sid, watch, tts, announce_text=text,
                                    turn=turn, cause=cause)


def _reset_reply_text(tts, sid: str) -> None:
    """把某个 sentence_id 的「口播累积」清零，让下一句成为这一轮**唯一**的待播文本。

    round11 实测（板端日志）：install_reply_limit 会把 tts.store_tts_text **永久**换成回写
    「包装队列已口播累积」的版本（patches/aitoy_reply_limit.py:67-80），于是失败那次
    _say(sid, 失败句) 写回映射的其实是「引导语 + 失败句」=> 板端把整段再上屏一次。
    这里对**同一个 sid** 再调一次 install_reply_limit(..., new_reply=True)：
      * 队列已经是 ReplyLimitedQueue 时不会二次包装（幂等），只多做一次 start_reply(sid)
        清零累积；随后 _say 的 store_tts_text 写回的就是失败短句本身；
      * 仍然清一次待播文本（迟到实时包配不到文本 => 不会二次上屏，见 _clear_tts_text）。
    不换 sid（换 sid 会让正在播的音频对不上）、不丢队列、不碰任何对话路径。
    """
    try:
        from patches.aitoy_reply_limit import install_reply_limit

        install_reply_limit(tts, sid, new_reply=True)
    except Exception:
        pass
    _clear_tts_text(tts, sid)


def _note_dialogue(conn, content: str) -> None:
    """把音乐路由的**真实结果**作为 assistant 事实写进对话历史（round11 空口承诺守卫）。

    为什么：用户投诉「说了在准备/在放，实际没有」。角色 LLM 只能看到上一轮的点歌意图，
    于是顺着意图继续承诺。这里追加一条**事实**（已开始播放 / 没有播放），让下一轮依据事实
    说话；不改 system prompt/人设，也不覆盖任何既有历史。异常一律吞掉，不影响音乐主流程。
    """
    try:
        from core.utils.dialogue import Message

        conn.dialogue.put(Message(role="assistant", content=content))
    except Exception:
        pass


def _cancel_slow_notice(state: Dict[str, Any]) -> None:
    """撤销「这次加载有点慢」的待发提示（交付/失败/取消/换歌都必须撤销）。"""
    task = state.pop("slow_task", None)
    if task is not None and not task.done():
        task.cancel()


def _arm_slow_notice(conn, state: Dict[str, Any], gen: int, sid: str) -> None:
    """预约唯一一次慢加载提示（非阻塞、有界、绝不跨回合）。

    * 等过 SLOW_NOTICE_SECONDS 还没 ready 才发，且**只发一次**；
    * 只在当前回合仍有效（_current）且未交付（delivered_for）未失败（failed_for）时发；
    * 交付/失败/取消时由 _cancel_slow_notice 立即撤销 => 取消后绝不会再冒出一句；
    * 独立 task：主下载链路一个 await 都不多，不拖慢音乐本身。
    """
    delay = float(SLOW_NOTICE_SECONDS or 0.0)
    if delay <= 0:
        return

    async def _wait_then_say() -> None:
        try:
            await asyncio.sleep(delay)
        except asyncio.CancelledError:
            return
        if state.get("delivered_for") == sid or state.get("failed_for") == sid:
            return
        if not _current(conn, state, gen, sid):
            return
        state["slow_notice_for"] = sid
        tts = getattr(conn, "tts", None)
        if tts is None:
            return
        # 这里到 _say 之间没有 await：一旦通过上面三个判断就原子地发出，不会与取消交错
        await _say(conn, tts, sid, SLOW_ZH)

    _cancel_slow_notice(state)
    state["slow_task"] = asyncio.create_task(_wait_then_say())


async def _open_reply(conn, text: str, state: Optional[Dict[str, Any]] = None, *,
                      turn: Optional[Dict[str, Any]] = None
                      ) -> Tuple[Optional[Any], str, bool]:
    """开一轮新回复：轮换 sentence_id、清 abort、发 STT、装限流。

    返回 (tts, sid, ok)：ok=False 表示这一轮**已被新输入淘汰**（受理时拍的共享世代
    在 await 期间变过，或 sid 已被新一轮改写）—— 此时不再写 dialogue、不装限流、
    不下发 FIRST、也不说话，但调用方必须按「已受理」返回（防回落给角色 LLM）。

    turn = 请求独占快照（_new_turn）：**旧请求在 _supersede await 期间醒来时，
    只拿自己拍的世代与自己拍的世代比**，不会因为 state 已被新请求覆盖而反判为当前。
    """
    from core.handle.sendAudioHandle import send_stt_message
    from core.providers.tts.dto.dto import SentenceType, ContentType
    from core.utils.dialogue import Message

    tts = getattr(conn, "tts", None)
    if tts is None:
        return None, "", False
    if turn is not None:
        stale_before = _turn_stale(conn, turn)
    else:
        stale_before = "shared_gen" if (state is not None and _shared_stale(conn, state)) else ""
    if stale_before:
        # _supersede 的 await 期间新输入已经进来（共享世代已自增）：**不覆盖新 sid、
        # 不清新 abort、不发 STT**，直接按「已受理但被淘汰」返回。
        logger.info("[aitoy music] open_reply pre-stale({})", stale_before)
        return tts, "", False
    conn.client_abort = False
    sid = uuid.uuid4().hex
    conn.sentence_id = sid
    await send_stt_message(conn, text)
    if state is not None or turn is not None:
        stale = _stale_after_await(conn, state, sid, turn=turn)
        if stale:
            logger.info("[aitoy music] open_reply superseded({}) sid={}", stale, sid)
            return tts, sid, False
    try:
        conn.dialogue.put(Message(role="user", content=text))
    except Exception:
        pass
    try:
        from patches.aitoy_reply_limit import install_reply_limit

        install_reply_limit(tts, sid, new_reply=True)
    except Exception:
        pass
    # Install before FIRST reaches the consumer; a post-FIRST wrapper can miss
    # the very session cleanup whose pending text it must preserve.
    _watch_for(conn, tts)
    _put(tts, _dto(SentenceType.FIRST, ContentType.ACTION, sentence_id=sid))
    return tts, sid, True


# --------------------------------------------------------------------------
# 主路由
# --------------------------------------------------------------------------
async def route_music_command(conn, text: str) -> bool:
    """挂载点：core/handle/receiveAudioHandle.py:148 之后、handle_user_intent 之前。

    返回 True = 本回合已被音乐路由消费（主链必须 return，避免重复回答）；
    返回 False = 完全没碰，原聊天照常。
    """
    if not enabled():
        return False
    mac = (_mac(conn) or "").strip().lower()
    allow = target_macs()
    if mac not in allow:
        # 2026-10-19：以前这条分支静默 return False，换板后整条音乐链路"凭空消失"且无日志。
        logger.info("[aitoy music] skip mac={} allow={}", mac or "-", ",".join(allow))
        return False
    allowed, agent, source = _agent_allowed(conn)
    if not allowed:
        logger.warning("[aitoy music] agent not authorized (source={})", source)
        return False
    language = _language(conn)
    req = parse_request(text, language)
    if req is None:
        # round11 空口承诺守卫：「继续放/接着放」这种**没有对象**的续播请求 parse_request 不认识，
        # 但**绝不能**回落普通聊天 —— 真实入口每次输入都会先 invalidate_lighting_reply（共享世代 +1，
        # 在途探测/下载必然作废），speaking 时还会先 AbortMessage 清队列；所以「不消费」并不能保住
        # 任何东西，只会把音乐控制交回 LLM，空口承诺照旧可能发生（Codex round11 边界复现）。
        # 契约：音乐上下文内一律由本模块接管 —— 按实情清理在途任务/音频，再如实说不能续播。
        if language == "zh" and _is_resume_request(text):
            state = _state(conn)
            if _resume_context_active(state):
                call = {"sent": False, "turn": _new_turn(conn)}
                _TURN_CTX.set(call["turn"])
                return await _handle_resume(conn, text, state, call)
        return False
    state = _state(conn)
    state["last_music_at"] = clock_now()  # 音乐上下文时刻（续播守卫的有效期判据）
    _claim_shared_gen(conn, state)  # 只记诊断值；回合判据见下一行的请求独占快照
    # m01878 §1：回合快照必须请求独占（call 对象随请求生灭），绝不用共享 state 当依据
    call = {"sent": False, "turn": _new_turn(conn)}
    _TURN_CTX.set(call["turn"])  # 本请求的回合快照：_supersede 等深层调用也只看它
    sweep(conn)
    try:
        if req["kind"] == "stop":
            return await _handle_stop(conn, text, state, agent, call)
        if client_id_or_none() is None:
            return False  # 不命中：交由角色 LLM 正常回答
        if req["kind"] == "next":
            return await _handle_next(conn, text, state, agent, call)
        return await _handle_play(
            conn, text, state, agent, req.get("mood"), call, genre=req.get("genre"),
            unknown=req.get("unknown") or [],
        )
    except Exception as exc:
        logger.warning("[aitoy music] failed after_send={}: {}", bool(call["sent"]), redact(exc))
        return bool(call["sent"])


async def _supersede(conn, state: Dict[str, Any]) -> None:
    """新回合 / 停止：取消后台任务、杀子进程、清理未交付的临时文件。

    **保持 (conn, state) 两参签名**（Codex 复现脚本与 round4 自测 R4-3c 都直接包装它）；
    本请求的回合快照从 _TURN_CTX 读（见 _current_turn），不靠参数、也不靠共享 state。

    并发保护（m01878 §1）——本函数有多个 await，期间后来的请求会把**自己的**任务/
    文件登记进同一份 state，所以：
      ① 进入时若本请求的独占快照已失效（新输入早一步进来）=> 立刻收手，什么都不碰；
      ② 取消/摘牌只针对「上一代（prev_gen）的任务」（state["task_gen"] 记归属），
         绝不取消/摘掉更晚请求登记的任务；
      ③ 每个 await 之后复核 gen，一旦已经前进（= 新请求接管）立即收手，
         绝不删新请求的文件、也不重置新字段。
    """
    if _turn_stale(conn, _current_turn()):
        logger.info("[aitoy music] supersede skipped: turn already stale")
        return
    prev_gen = int(state.get("gen") or 0)
    my_gen = prev_gen + 1
    state["gen"] = my_gen
    # round12：上一回合的释放看门狗立刻收手（它绝不取消/await 自身，只被动被取消），
    # 并撤销上一回合的观察包装（下一个回合会重新装，安装幂等）。
    _cancel_release_watchdog(state)
    _cancel_settle_watchdog(state)
    _drop_watch(conn)
    owner = state.get("task_gen")
    mine = owner is None or int(owner) == prev_gen
    task = state.get("task") if mine else None
    if mine:
        # 先摘牌：await 期间新请求必须能登记自己的任务
        state["task"] = None
        state["task_gen"] = None
    if task is not None and not task.done():
        task.cancel()
        try:
            await task
        except BaseException:
            pass
    if int(state.get("gen") or 0) != my_gen:
        logger.info("[aitoy music] supersede aborted after task wait (gen moved on)")
        return
    await kill_all_procs(state)
    if int(state.get("gen") or 0) != my_gen:
        logger.info("[aitoy music] supersede aborted after kill_all (gen moved on)")
        return
    files = state.get("files")
    if files is None:
        state["files"] = set()
        return
    for name in list(files):
        try:
            Path(name).unlink()
        except Exception:
            pass
    files.clear()


async def _decline(conn, text: str, state: Dict[str, Any], reason_text: str,
                   call: Dict[str, Any]) -> bool:
    """明确说一句（曲风/情绪认不出、组合查询 0 结果等）。

    **不发任何 HTTP**（selftest D20/E31 有 fetch 次数断言），也不偷偷放无关类型或本地备曲。
    """
    turn = (call or {}).get("turn")
    await _supersede(conn, state)
    if _turn_stale(conn, turn):
        # 清理 await 期间新请求已接管：本回合按「已受理」收场，不动新请求的任何状态
        call["sent"] = True
        logger.info("[aitoy music] decline dropped during cleanup turn={}",
                    (turn or {}).get("id"))
        return True
    tts, sid, ok = await _open_reply(conn, text, state, turn=turn)
    if tts is None:
        return False
    call["sent"] = True  # 已受理（即便随后被新输入淘汰，也不能回落给角色 LLM）
    if not ok:
        logger.info("[aitoy music] decline superseded before send sid={}", sid)
        return True
    state["playing"] = False  # 只有本回合仍然有效时才动共享状态（旧请求不许重置新请求）
    await _say(conn, tts, sid, reason_text, final=True)
    logger.info("[aitoy music] decline sid={} text={}", sid, reason_text)
    return True


async def _handle_play(
    conn,
    text: str,
    state: Dict[str, Any],
    agent: str,
    mood: Optional[str],
    call: Dict[str, Any],
    *,
    genre: Optional[str] = None,
    unknown: Optional[Sequence[str]] = None,
) -> bool:
    unknown = list(unknown or [])
    if "mood" in unknown and "genre" in unknown:
        return await _decline(conn, text, state, UNKNOWN_BOTH_ZH, call)
    if "mood" in unknown:
        return await _decline(conn, text, state, UNKNOWN_MOOD_ZH, call)
    if "genre" in unknown:
        return await _decline(conn, text, state, UNKNOWN_GENRE_ZH, call)

    turn = (call or {}).get("turn")
    await _supersede(conn, state)
    if _turn_stale(conn, turn):
        # 清理 await 期间新请求已接管：不出声、不建任务，也不动新请求的 genre/playing
        call["sent"] = True
        logger.info("[aitoy music] play dropped during cleanup turn={}", (turn or {}).get("id"))
        return True
    if genre:
        state["genre"] = genre
    elif mood:
        state["genre"] = None
    tts, sid, ok = await _open_reply(conn, text, state, turn=turn)
    if tts is None:
        return False
    call["sent"] = True  # 副作用已发生：之后即使异常也不能说"未处理"
    if not ok:
        # _supersede / STT 的 await 期间来了新输入：本回合不出声、不建后台任务
        logger.info("[aitoy music] play superseded before intro sid={}", sid)
        return True
    state["playing"] = True
    state["mood"] = mood or state.get("mood")
    state["failed_for"] = None
    # round12：本回合的观察包装（幂等；装不上就靠交付路径的旧行为兜底）。
    # 必须在 _say(intro) 之前装好，否则引导语那条字幕 pending 登记不上。
    _watch_for(conn, tts)
    # 立即回话 = 真实加载态（不谎称已开始播放，也不假称精确倒计时）
    if genre and mood:
        intro = LOADING_ZH.format(mood="%s的%s风格" % (mood, genre))[:MAX_TITLE_CHARS]
    elif genre:
        intro = LOADING_GENRE_ZH.format(genre=genre)[:MAX_TITLE_CHARS]
    else:
        intro = LOADING_ZH.format(mood=mood or "轻快")[:MAX_TITLE_CHARS]
    await _say(conn, tts, sid, intro)  # 先说真实加载态，把下载延迟如实讲清楚
    gen = int(state.get("gen") or 0)
    if isinstance(turn, dict):
        turn["gen"] = gen
    _arm_slow_notice(conn, state, gen, sid)  # 超预估只补一次「我还在准备」
    state["sid"] = sid
    state["task_gen"] = gen  # 任务归属：_supersede 只许取消上一代的任务
    state["task"] = asyncio.create_task(
        _play_after_intro(conn, state, gen, sid, agent, mood, genre, turn=turn)
    )
    logger.info("[aitoy music] play agent={} mood={} genre={} sid={}", agent, mood, genre, sid)
    return True


async def _play_after_intro(conn, state: Dict[str, Any], gen: int, sid: str, agent: str,
                            mood: Optional[str], genre: Optional[str] = None, *,
                            turn: Optional[Dict[str, Any]] = None) -> None:
    """后台任务：在线随机抽样 -> 限流下载 -> ffmpeg 截到 <=30s -> 交付 FILE -> LAST。

    任何失败都只播一句（_fail_once），且绝不重复回答。
    回合有效性：抽样前记下 gen/sid，下载/转码/入队前**逐次复核**；失效立即丢弃旧结果。
    """
    tts = getattr(conn, "tts", None)
    if tts is None:
        return
    wav: Optional[Path] = None
    raw: Optional[Path] = None
    delivered = False  # True = wav 已交给框架（此后由框架删，本模块绝不提前删）
    try:
        stop_token = _turn_token(state)
        # 启动延迟取证：t0 = 后台任务开始（此刻引导语已入队）
        t_start = time.monotonic()
        # 换一首：避开台账里最近播过的曲子（默认最近 5 首，env 可调；只读本地台账，不联网）
        exclude = recent_track_ids()

        def _cancelled() -> bool:
            """停止/换歌/新输入一旦发生，探测立刻以 aborted 收场（round11）。"""
            if _turn_token(state) != stop_token:
                return True
            return not _current(conn, state, gen, sid, turn=turn)

        # probe 含抽样 HTTP，也含被 JAMENDO_MIN_INTERVAL / 探测总预算挡住的限流等待；
        # 限流既不放宽也不跳过，只是把它记清楚（不得为降延迟动随机/限流）。
        probe = await probe_play(mood, genre, exclude=exclude, cancelled=_cancelled)
        t_probe = time.monotonic()
        state["fetch_count"] = int(state.get("fetch_count") or 0) + int(
            (probe.get("sampling") or {}).get("get_requests") or 0
        )
        state["last_probe"] = probe
        if not _current(conn, state, gen, sid, turn=turn) or _turn_token(state) != stop_token:
            logger.info("[aitoy music] drop stale probe sid={}", sid)
            return
        reason = probe.get("reason")
        track = probe.get("track")
        if track is None:
            if reason == "aborted":
                # 已被叫停（停止/换歌/新输入）：本回合**一个字都不说**（旧回合的回复归它自己）
                logger.info("[aitoy music] probe aborted sid={} used={}",
                            sid, (probe.get("sampling") or {}).get("get_requests"))
                return
            if reason == "budget":
                # 时间预算没跑完：如实说「没查完」，绝不谎报「查无此曲」（round11）
                await _fail_once(conn, state, gen, sid, PROBE_BUSY_ZH, turn=turn)
            elif reason == "unconfirmed":
                # 有请求失败、没查全：如实说没查全（复审收口）
                await _fail_once(conn, state, gen, sid, UNCONFIRMED_ZH, turn=turn)
            elif reason == "no_result":
                await _fail_once(conn, state, gen, sid, NO_RESULT_ZH, turn=turn)
            elif reason == "no_playable":
                await _fail_once(conn, state, gen, sid, NO_PLAYABLE_ZH, turn=turn)
            elif reason == "all_recent":
                await _fail_once(conn, state, gen, sid, ALL_RECENT_ZH, turn=turn)
            else:
                await _fail_once(conn, state, gen, sid, FAIL_ZH, turn=turn)
            return
        directory = music_dir(conn)
        directory.mkdir(parents=True, exist_ok=True)
        raw = directory / (sid + ".src.mp3")
        wav = directory / (sid + ".wav")
        state["files"].add(str(raw))
        # 未交付的 wav 也登记：取消/异常时由本模块删干净（见下面 except/finally）
        state["files"].add(str(wav))
        t_dl0 = time.monotonic()
        try:
            download_bytes = await asyncio.wait_for(
                _http_download(track["audio"], raw, timeout=DEFAULT_DOWNLOAD_TIMEOUT, max_bytes=MAX_DOWNLOAD_BYTES),
                timeout=DEFAULT_DOWNLOAD_TIMEOUT + 1.0,
            )
        except Exception as exc:  # noqa: BLE001
            # 2026-10-19 B4：下载失败（超时/断流/超体积）**换源重试一次**，别再让整回合直接失败。
            # 换源 = 重新探测一首不同的曲子；同一首绝不重下（避免把 12s 墙变成 50s 等待）。
            logger.info(
                "[aitoy music] download failed track={} ({}); retry with another source",
                track.get("id"), redact(exc),
            )
            _safe_unlink(raw)
            alt = await probe_play(mood, genre, exclude=exclude, cancelled=_cancelled)
            alt_track = (alt or {}).get("track")
            if alt_track is None or int(alt_track.get("id") or 0) == int(track.get("id") or 0):
                raise
            if not _current(conn, state, gen, sid, turn=turn) or _turn_token(state) != stop_token:
                logger.info("[aitoy music] drop stale retry sid={}", sid)
                return
            track = alt_track
            probe = alt
            state["last_probe"] = alt
            state["fetch_count"] = int(state.get("fetch_count") or 0) + int(
                (alt.get("sampling") or {}).get("get_requests") or 0
            )
            download_bytes = await asyncio.wait_for(
                _http_download(track["audio"], raw, timeout=DEFAULT_DOWNLOAD_TIMEOUT, max_bytes=MAX_DOWNLOAD_BYTES),
                timeout=DEFAULT_DOWNLOAD_TIMEOUT + 1.0,
            )
        t_dl1 = time.monotonic()
        if not _current(conn, state, gen, sid, turn=turn) or _turn_token(state) != stop_token:
            logger.info("[aitoy music] drop stale download sid={}", sid)
            _safe_unlink(raw)
            return
        gain = music_gain()  # 只作用于这份音乐 wav（默认 0.25 线性衰减，永不放音）
        await trim_to_wav(state, raw, wav, seconds=max_seconds(),
                          sample_rate=getattr(conn, "sample_rate", 24000), gain=gain)
        t_end = time.monotonic()
        if not _current(conn, state, gen, sid, turn=turn) or _turn_token(state) != stop_token:
            logger.info("[aitoy music] drop stale transcode sid={}", sid)
            _safe_unlink(raw)
            _safe_unlink(wav)
            return
        current = _current(conn, state, gen, sid, turn=turn) and _turn_token(state) == stop_token
        sampling = probe.get("sampling") or {}
        ledger_append(
            {
                "ts": int(time.time()),
                "source": "jamendo",
                "track_id": track["id"],
                "name": track["name"],
                "artist": track["artist"],
                "shareurl": track["shareurl"],
                "license_ccurl": track["license_ccurl"],
                "audiodownload_allowed": track["audiodownload_allowed"],
                # 台账一行一首：mood/genre 用空串而不是 null（jsonl 消费方不必再判空）
                "mood": str(state.get("mood") or ""),
                "genre": str(state.get("genre") or ""),
                "agent": agent,
                "sentence_id": sid,
                # 交付结果如实落账：没交付出去的也要留痕（打断/换歌）
                "delivered": bool(current),
                "temp_file": str(wav),
                # ---- 响度与启动延迟取证（纯元数据：无 URL、无凭据、无音频直链）----
                # gain 只是这一个 wav 文件的线性衰减系数，**不是设备音量**，
                # 也不等于主观响度；30 秒是音频**时长**硬上限，不是启动超时保证。
                "gain": float(gain),
                "download_bytes": int(download_bytes or 0),
                "timings_ms": {
                    # probe 含抽样 HTTP 与限流等待；ready = 任务开始 -> wav 就绪
                    # （不含 TTS 线程编码 opus 与板端播放，云端只能看到入队时刻）。
                    "probe": int((t_probe - t_start) * 1000),
                    "download": int((t_dl1 - t_dl0) * 1000),
                    "transcode": int((t_end - t_dl1) * 1000),
                    "ready": int((t_end - t_start) * 1000),
                },
                "timings_note": "probe 含抽样 HTTP 与限流等待；ready = 后台任务开始（引导语已入队）到 wav 就绪，"
                                 "不含 TTS 线程编码 opus 与板端播放。30 秒是音频时长硬上限，不是启动超时保证。",
                # 抽样元数据（只记元数据，绝不记 audio 直链 —— 它带时效令牌）
                "fetch_query": ",".join(sampling.get("tags") or []),
                "sampling": {
                    "offset_picked": int(probe.get("offset") or 0),
                    "offsets_probed": list(sampling.get("offsets") or []),
                    "get_requests": int(sampling.get("get_requests") or 0),
                    "sample_min": int(sampling.get("sample_min") or 0),
                    "sample_max": int(sampling.get("sample_max") or 0),
                    "observed_ceiling": int(sampling.get("observed_ceiling") or 0),
                    "ceiling_at_probe": int(sampling.get("ceiling_at_probe") or 0),
                    # 范围依据：cap = 观察驱动扩张的硬上限；exact = 短页定出的总数（可为 null）
                    "range_basis": str(sampling.get("range_basis") or "default_cold_start"),
                    "verified_total_floor": int(sampling.get("verified_total_floor") or 0),
                    "total_exact": sampling.get("total_exact"),
                    # 短页推断的口径与时刻：没有 total_exact 时两者为 null；被作废时只留原因
                    "total_basis": sampling.get("total_basis"),
                    "total_exact_at": (
                        _iso_utc(sampling.get("total_exact_at"))
                        if sampling.get("total_exact_at") else None
                    ),
                    "total_void_reason": sampling.get("total_void_reason"),
                    "offset_ceiling_cap": int(max_offset_ceiling()),
                    "page_limit": int(sampling.get("page_limit") or page_limit()),
                    "candidates": int(probe.get("candidates") or 0),
                    "excluded_recent": int(probe.get("excluded_recent") or 0),
                    "note": "实际抽样范围 = offset ∈ [sample_min, sample_max]（有界 offset 探测），"
                            "不是全库均匀随机，也拿不到库总数。取证只覆盖一次具体请求："
                            "带 fullcount=true&limit=1&offset=0 的那次请求没有返回 results_fullcount、"
                            "且该次 results 为空（evidence/jamendo-fullcount-round4-20261014.txt）——"
                            "不能据此推断「该凭据不支持 fullcount」或「fullcount 必然清空结果」；"
                            "生产路径因此不再发送 fullcount，退化为「冷启动上界 40 + 真实分页观察驱动扩张」"
                            "（满页 ×2 扩张 / 非 0 offset 短页只作当次查询末尾推断 / 空页收窄）。"
                            "total_exact 是当次推断（含推断时刻），不是永久钉死的曲库总数："
                            "后续满页越过它或空页与它矛盾时即作废（total_void_reason 留痕）。",
                },
            }
        )
        if not current:
            _safe_unlink(wav)
            return
        # round12 gate：交付 FILE **之前**先有界确认「本回合引导字幕真的上屏了」。
        # late-first 实测的机制：provider 把带文本的 FIRST（来自迟到的 TTSResponse）排在 500 个
        # 音乐帧之后 => 音乐压过还没播的引导语，该回合 sentence_start 全程没上 WS。等不到
        # （超时/通道坏）就**照常交付**并如实记一条，绝不用无界等待换顺序。
        watch = _watch_for(conn, tts)
        intro_state = "absent"
        if watch is None:
            # 观察层装不上（本连接 / 本 provider 实例包装失败）：退回 round11 行为
            # （交付即清），并如实记一条 —— 绝不假装有「首帧已下发」的证据。
            _clear_tts_text(tts, sid)
            logger.warning("[aitoy music] release watch unavailable; round11 clear-at-delivery "
                           "kept sid={}", sid)
        else:
            t_intro = time.monotonic()
            intro_state = await _await_intro_subtitle(conn, watch, sid)
            if not _current(conn, state, gen, sid, turn=turn) or _turn_token(state) != stop_token:
                # 等待期间被新输入 / 停止取代：一个字节都不发出去（也不动新回合的台账）
                _safe_unlink(wav)
                state["files"].discard(str(wav))
                return
            if intro_state == "late":
                # round12 用户三项补丁之二：引导字幕在窗口内没上屏 => **不许把音乐排到它前面**。
                # 一个音乐帧都不进队列（wav 也从未交给 provider），走有界收尾 + 诚实提示。
                logger.warning("[aitoy music] music withheld: intro subtitle late sid={} waited={}s "
                               "bound={}", sid, round(time.monotonic() - t_intro, 3),
                               _bound(ENV_INTRO_BOUND, DEFAULT_INTRO_BOUND, HARD_INTRO_BOUND))
                state["intro_failed_for"] = sid
                _safe_unlink(wav)
                state["files"].discard(str(wav))
                await _bounded_release_teardown(conn, state, gen, sid, watch, t_intro,
                                                cause="intro", turn=turn)
                return
            # begin_release 必须在 _put(FILE) **之前**：先登记本回合音乐路径与首帧计数，
            # 免得解码线程抢在 _music_path 设置之前取帧（那就永远确认不到首帧）。
            watch.begin_release(sid, wav)
        _put(tts, _dto_file(sid, wav))
        # 已交付：所有权移交给框架（delete_audio_file / sweep）——从「未交付临时文件」里摘掉，
        # 免得 _supersede / 取消路径去删一个正在被 TTS 线程读取的 wav。
        delivered = True
        state["files"].discard(str(wav))
        # round12：清空时机从「交付瞬间」改成「该 sid 的字幕**实际 WS 发送成功之后**」。
        # 交付瞬间就清会与 provider 的消费竞态：迟首 PCM 时映射先被清空，provider 在
        # huoshan_double_stream.py:527 get_tts_text(conn.sentence_id) 读到的就是空 =>
        # 该回合完全没有字幕（round11 迟首夹具实测：映射 +0.988870s 被清、
        # TTSResponse +1.502956s 读为空）。推迟之后由观察层在确认点清，同时保留
        # 「同一句二次上屏」的防护（那条 15.1s 复现链路见 _clear_tts_text）。
        logger.info("[aitoy music] release gate: intro_state={} sid={}", intro_state, sid)
        # 交付语义**不变**（沿用原 delivered_for 的「已交给框架」口径），另加同义别名
        # queued_for，把「已入队」与「首帧已确认下发」（first_sent_for）彻底分开记账。
        state["queued_for"] = sid
        state["delivered_for"] = sid
        _cancel_slow_notice(state)  # 已经交付，不再需要慢加载提示
        _put_last_action(tts, sid)  # 音乐已交付，这里才收尾（见 _say 的说明）
        if watch is not None:
            _arm_release_watchdog(conn, state, gen, sid, watch, turn=turn)
        state["played_ids"].append(track["id"])
        # round11：把**真实**结果写进对话历史，让角色 LLM 依事实答话（不凭上一轮点歌意图）
        # 复审收口：只说「已交付播放队列」——一次 FILE 交付**不**证明设备已经在放（无首帧/回执证据）
        _note_dialogue(conn, "（音乐已交付播放队列：%s - %s）" % (track["name"], track["artist"]))
        logger.info("[aitoy music] delivered track={} sid={} offsets={} gain={} bytes={} ready_ms={}",
                    track["id"], sid, sampling.get("offsets"), gain, download_bytes or 0,
                    int((t_end - t_start) * 1000))
        logger.info("[aitoy music] timings probe_ms={} download_ms={} transcode_ms={} ready_ms={}",
                    int((t_probe - t_start) * 1000), int((t_dl1 - t_dl0) * 1000),
                    int((t_end - t_dl1) * 1000), int((t_end - t_start) * 1000))
    except asyncio.CancelledError:
        # 取消（换歌/停止/新输入）：未交付的 wav 必须清掉（已交付的交给框架），
        # ffmpeg 由 trim_to_wav 的取消分支 kill+wait 收干净，异常原样抛出。
        if wav is not None and not delivered:
            _safe_unlink(wav)
            state["files"].discard(str(wav))
        raise
    except Exception as exc:
        logger.warning("[aitoy music] play failed: {}: {}", type(exc).__name__, redact(exc))
        if _current(conn, state, gen, sid, turn=turn):
            await _fail_once(conn, state, gen, sid, FAIL_ZH, turn=turn)
        elif wav is not None and not delivered:
            _safe_unlink(wav)
            state["files"].discard(str(wav))
    finally:
        # 原始 mp3 从不交付，立刻删；wav 交给框架 delete_audio_file / sweep() 处理
        _safe_unlink(raw)
        if raw is not None:
            state["files"].discard(str(raw))
        if wav is not None:
            state["files"].discard(str(wav))
        # 任务结束（交付/失败/取消/失效）都不再需要慢加载提示
        _cancel_slow_notice(state)


def _put_last_action(tts, sid: str) -> None:
    """收尾包：等价于 play_music.py:223-230 的 LAST/ACTION。"""
    from core.providers.tts.dto.dto import SentenceType, ContentType

    _put(tts, _dto(SentenceType.LAST, ContentType.ACTION, sentence_id=sid))


def max_seconds() -> float:
    try:
        value = float((os.environ.get(ENV_MAX_SECONDS) or "").strip() or DEFAULT_MAX_SECONDS)
    except Exception:
        value = DEFAULT_MAX_SECONDS
    return max(1.0, min(value, HARD_MAX_SECONDS))


def music_gain() -> float:
    """**仅**作用于音乐音频文件（Jamendo 下载后转码出的那份 wav）的线性增益。

    默认 0.25（约 -12.04 dB）。只允许衰减：0.0（静音）..1.0（原样）；
    非法、NaN、inf 一律回落安全默认；任何 >1 的取值被夹到 1.0（不肯放大）。
    这里**不动**设备音量、不动角色 TTS 音量，也不改任何已有素材 ——
    对话/引导语走的是 TTS 队列 TEXT 分支，根本不经过本函数。
    """
    raw = (os.environ.get(ENV_GAIN) or "").strip()
    if not raw:
        return DEFAULT_MUSIC_GAIN
    try:
        value = float(raw)
    except Exception:
        return DEFAULT_MUSIC_GAIN
    if value != value or value in (float("inf"), float("-inf")):  # NaN / +-inf
        return DEFAULT_MUSIC_GAIN
    return max(0.0, min(value, HARD_MUSIC_GAIN))


def strict_download() -> bool:
    """=1 时严格遵守 Jamendo 的 audiodownload_allowed（缺字段视为不准，宁可不播）。

    默认关：模块用的是 audio 流地址（不是 audiodownload 下载地址），且该字段的条款
    语义尚未与 Jamendo 文档核对（见 DESIGN_MUSIC.md §7）；先如实落账，需要收紧时一键打开。
    """
    raw = (os.environ.get(ENV_STRICT_DOWNLOAD) or "").strip().lower()
    return raw in ("1", "true", "on", "yes")


def _dto_file(sid: str, path: Path):
    from core.providers.tts.dto.dto import SentenceType, ContentType

    return _dto(SentenceType.MIDDLE, ContentType.FILE, sentence_id=sid, file=str(path))


def _safe_unlink(path: Optional[Path]) -> None:
    if path is None:
        return
    try:
        if path.exists():
            path.unlink()
    except Exception:
        pass


async def _fail_once(conn, state: Dict[str, Any], gen: int, sid: str, text: str, *,
                    turn: Optional[Dict[str, Any]] = None) -> None:
    """失败/超时只说一句，且同一个 sentence_id 只说一次（state['failed_for']）。"""
    if state.get("failed_for") == sid:
        return
    if not _current(conn, state, gen, sid, turn=turn):
        return
    state["failed_for"] = sid
    _cancel_slow_notice(state)  # 已经如实报失败，不再补「我还在准备」
    tts = getattr(conn, "tts", None)
    state["playing"] = False
    if tts is not None:
        # round11：让失败提示成为这一轮的**唯一**待播文本（否则板端会把引导语再上屏一次）
        _reset_reply_text(tts, sid)
        await _say(conn, tts, sid, text, final=True)
        # round12 never-finish 实测（真 provider + 假上游吞掉结束响应）：失败句只往队列里放
        # LAST，而设备侧 stop 要等上游 SessionFinished → _process_before_stop_play_files →
        # sendAudioMessage(LAST) 才发出；上游不回结束响应，这一轮**永远不结束**。交付看门狗
        # 只守「已交付音乐」，守不到这条非交付路径，所以这里独立装有界收尾守卫。
        _arm_settle_watchdog(conn, state, gen, sid, turn=turn)
    # 如实记录「没有播放」这一事实（绝不写「正在准备/已经放了」）
    _note_dialogue(conn, "（音乐没有播放：%s）" % text)


async def _handle_resume(conn, text: str, state: Dict[str, Any], call: Dict[str, Any]) -> bool:
    """如实回答「继续放/接着放」：本模块**没有续播能力**，一律明说，并按实情把残留收干净。

    round11 边界复审（Codex）之后的契约：
      * 真实入口（startToChat）每次输入都会 invalidate_lighting_reply（共享世代 +1），在途探测/
        下载必然作废；speaking 时还会先 AbortMessage 清队列。所以**不能**用「本模块不改队列」
        来声称「没打断」—— 旧任务必须按实情取消，不能让它继续跑；
      * 已交付过 FILE 的 playing 标志没有「播放结束」信号（框架不回执），它**不得**永久阻断
        续播解释：这里一律把 playing 归零，再如实回答；
      * 回答里绝不出现「还在找 / 正在放 / 已继续」这类声明（没有真实依据）。
    既有清理路径全部保留：_supersede 取消上一代任务 + 杀 ffmpeg + 删未交付临时文件，
    再加一次 _cancel_slow_notice（防止慢提示跨回合说出「我还在准备」）。
    """
    turn = (call or {}).get("turn")
    if _turn_stale(conn, turn):
        call["sent"] = True
        logger.info("[aitoy music] resume skipped: turn already stale")
        return True
    # 按实情收尾：取消在途任务、杀子进程、清未交付文件、撤销慢提示、playing 归零
    await _supersede(conn, state)
    _cancel_slow_notice(state)
    if _turn_stale(conn, turn):
        call["sent"] = True
        logger.info("[aitoy music] resume dropped during cleanup turn={}", (turn or {}).get("id"))
        return True
    state["playing"] = False
    tts, sid, ok = await _open_reply(conn, text, state, turn=turn)
    if tts is None:
        return False
    call["sent"] = True  # 已受理（即便随后被新输入淘汰，也不能回落给角色 LLM）
    if not ok:
        logger.info("[aitoy music] resume superseded before send sid={}", sid)
        return True
    await _say(conn, tts, sid, RESUME_ZH, final=True)
    _note_dialogue(conn, "（用户想接着放上一首；本模块没有续播能力，已按实情停下并请他重新点一首。）")
    logger.info("[aitoy music] resume declined (no resume capability) sid={}", sid)
    return True


async def _handle_next(conn, text: str, state: Dict[str, Any], agent: str, call: Dict[str, Any]) -> bool:
    if not state.get("playing") and not state.get("played_ids") and not recent_track_ids():
        # 从没放过（进程内也没记录、台账也空）=> 不抢答，交给角色 LLM
        return False
    # gen 自增 => 旧后台任务的结果一定被判为过期（不会串音）
    return await _handle_play(conn, text, state, agent, state.get("mood"), call,
                              genre=state.get("genre"))


async def _handle_stop(conn, text: str, state: Dict[str, Any], agent: str, call: Dict[str, Any]) -> bool:
    turn = (call or {}).get("turn")
    if _turn_stale(conn, turn):
        # 进函数前新输入就已经接管：一个字节都不动（尤其不许碰新任务的 stop_counter）
        call["sent"] = True
        logger.info("[aitoy music] stop skipped: turn already stale")
        return True
    if not state.get("playing"):
        return False  # 没在放，交给角色 LLM 正常回答
    state["stop_counter"] = int(state.get("stop_counter") or 0) + 1  # 待播放结果一律作废
    await _supersede(conn, state)
    if _turn_stale(conn, turn):
        # 清理 await 期间新请求已接管：不 abort 整个连接、不重置新请求的播放状态
        call["sent"] = True
        logger.info("[aitoy music] stop dropped during cleanup turn={}", (turn or {}).get("id"))
        return True
    state["playing"] = False
    # 观察层：_supersede 刚把它撤掉，而下面要发停止回复（它的 sentence_start 必须能被归属、
    # 后面的收尾还要看设备侧 stop）。先按当前 provider 实例装回来（安装幂等，失败只是没有
    # 观察层，不阻断停止流程）。
    _tts_live = getattr(conn, "tts", None)
    if _tts_live is not None:
        _watch_for(conn, _tts_live)
    # round12 stop 实测：_supersede 只撤任务/未交付文件，_open_reply 又会立刻把 client_abort
    # 复位 => 已交付并灌进 rate controller 的音乐会继续放（实测 133 帧/7.9s）。这里在 abort
    # 之前先把播放通道里的旧音频真正清掉，再交给框架的 handleAbortMessage。
    _purge_playing_audio(conn, getattr(conn, "tts", None), state.get("sid"), why="stop")
    try:
        from core.handle.abortHandle import handleAbortMessage

        await handleAbortMessage(conn)
    except Exception as exc:
        logger.warning("[aitoy music] abort reuse failed: {}", redact(exc))
        conn.client_abort = True
        try:
            conn.clear_queues()
        except Exception:
            pass
    tts, sid, ok = await _open_reply(conn, text, state, turn=turn)
    if tts is None:
        return True
    call["sent"] = True
    if not ok:
        logger.info("[aitoy music] stop superseded before send sid={}", sid)
        return True
    gen = int(state.get("gen") or 0)
    await _say(conn, tts, sid, STOPPED_ZH, final=True)
    # round12：与失败句同一条无界路径（只发 LAST，设备侧 stop 依赖上游结束响应）。
    # _supersede 刚把观察层撤掉，这里由 _arm_settle_watchdog 重新装（安装幂等）后再守。
    _arm_settle_watchdog(conn, state, gen, sid, turn=turn)
    logger.info("[aitoy music] stop agent={} sid={}", agent, sid)
    return True


def shutdown_cleanup() -> None:
    """进程退出前调用（可选）：杀掉所有遗留 ffmpeg、清残留文件。"""
    for state in list(_STATES):
        for proc in list(state.get("procs") or ()):
            try:
                if proc.returncode is None:
                    proc.kill()
            except Exception:
                pass
    sweep(None, max_age=0.0)


_STATES: List[Dict[str, Any]] = []


# ---- 上线时在 core/handle/receiveAudioHandle.py 加的两行（默认不生效）------------
#   from patches.aitoy_music_route import route_music_command as _aitoy_music_route
#   ...
#   if await _aitoy_music_route(conn, actual_text):
#       return
# 位置：服务器现役 receiveAudioHandle.py:148 之后、:152 handle_user_intent 之前。
