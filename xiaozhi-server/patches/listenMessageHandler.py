# =============================================================================
# AITOY 本地补丁 · B3（2026-10-07，用户第 4 条 + 第 6 条）
#
# 来源：从运行中的镜像 1:1 取出（未改动）
#   docker cp xiaozhi-esp32-server:/opt/xiaozhi-esp32-server/core/handle/textHandler/listenMessageHandler.py
#   upstream 路径：/opt/xiaozhi-esp32-server/core/handle/textHandler/listenMessageHandler.py
#   upstream md5(2026-10-07)：edb8ba4a908711007b6f77a58f2eca35（116 行）
#
# 本文件只改 handle() 里 state == "detect" 那一段的两处，其余逐字保留：
#
#   1) 唤醒词判定（第 1 处）
#      原：is_wakeup_words = filtered_text in conn.config.get("wakeup_words")
#      问题：智控台 sys_params 310 wakeup_words 里是 11 个**通用助手名**
#            （你好小智；你好小志；小爱同学；…；嘿你好呀），一个玩偶名都不在里头。
#            ⇒ 孩子叫玩偶的名字时走的是 else 分支（当成"孩子说的话"丢给 LLM），
#              既没有"被叫到"的语义，也陪聊不起来。
#      现在：并上 patches/aitoy_wake_words.json（由 tools\gen-aitoy-wake-words.py
#            从 doll-voice\voices.json 生成；50 角色×3 语 = 150 条，88 个归一化键）。
#            键的来源是设备真实发来的串：固件 custom_wake_word.cc:174 发的是资源包
#            index.json 里的 **text** 字段（= voices.json 的 wake_display，中文角色
#            就是汉字），而 multinet 真正匹配的是 **command** 字段（= wake）。
#            所以表里两种键都有（display 为主、command 为备）。
#            归一化口径与服务端 core/utils/util.py remove_punctuation_and_length()
#            完全一致（删掉全部半/全角标点与空格），本文件只多做一次 .lower()。
#
#   2) 问候语（第 2 处）
#      原：enqueue_asr_report(conn, "嘿，你好呀", []) / await startToChat(conn, "嘿，你好呀")
#      问题："嘿，你好呀" 就在 sys_params 310 的唤醒词表里 ⇒ 会命中
#            helloHandle.checkWakeupWords() 的缓存分支，播那条通用助手音色的
#            wakeup_words_short.wav「我在这里哦！」，不是这个玩偶在说话。
#      现在：命中玩偶名时，把那句问候换成**这个玩偶的展示名**（按连接的 TTS
#            language 选 zh/en/es 写法）。它不在唤醒词表里 ⇒ 走 LLM，让模型用
#            <identity> 里的角色人设回一句短话（长度硬约束在
#            patches/agent-base-prompt.txt 的 <brevity_directive>，默认 ≤12 字）。
#            顺带：用户第 4 条要的"叫一声名字，云端立马识别到是在叫他"就是这一跳。
#
# 生效方式（两个 compose 文件都要挂）：
#   ./patches/listenMessageHandler.py:/opt/xiaozhi-esp32-server/core/handle/textHandler/listenMessageHandler.py:ro
# 改完必须清 Redis 里与本文件无关但会串味的缓存并 recreate 容器：
#   docker compose -f docker-compose.full.yml up -d xiaozhi-esp32-server
#   （永不 docker compose down -v：data/ 卷里是角色、音色、唤醒词缓存）
#
# 上游换镜像后：md5 一变就重新 docker cp 取原文，把这两处 diff 再套一遍。
# 回退：删掉 docker-compose.full.yml / docker-compose.yml 里的这一条挂载并 recreate。
# =============================================================================
import time
import uuid
import asyncio
import json
import os
from typing import Dict, Any, TYPE_CHECKING

if TYPE_CHECKING:
    from core.connection import ConnectionHandler

from core.utils.dialogue import Message
from core.providers.asr.dto.dto import InterfaceType
from core.handle.receiveAudioHandle import startToChat
from core.handle.reportHandle import enqueue_asr_report
from core.handle.sendAudioHandle import send_stt_message, send_tts_message
from core.handle.textMessageHandler import TextMessageHandler
from core.handle.textMessageType import TextMessageType
from core.utils.util import remove_punctuation_and_length
from core.providers.tts.dto.dto import ContentType, TTSMessageDTO, SentenceType


TAG = __name__

# ---------------------------------------------------------------------------
# AITOY 玩偶唤醒词表（懒加载 + 失败兜底为空表，读不到就退回原版行为）
# ---------------------------------------------------------------------------
_AITOY_WAKE_TABLE = {"loaded": False, "path": "", "map": {}}


def _aitoy_wake_table() -> Dict[str, Any]:
    if _AITOY_WAKE_TABLE["loaded"]:
        return _AITOY_WAKE_TABLE["map"]

    here = os.path.dirname(os.path.abspath(__file__))
    project_root = here
    for _ in range(4):  # core/handle/textHandler -> 项目根
        project_root = os.path.dirname(project_root)

    for path in (
        "/opt/xiaozhi-esp32-server/patches/aitoy_wake_words.json",
        os.path.join(project_root, "patches", "aitoy_wake_words.json"),
    ):
        try:
            with open(path, "r", encoding="utf-8") as f:
                table = (json.load(f) or {}).get("map") or {}
            if table:
                _AITOY_WAKE_TABLE.update({"loaded": True, "path": path, "map": table})
                return table
        except Exception:
            continue

    _AITOY_WAKE_TABLE["loaded"] = True
    return {}


def _aitoy_lang(conn: "ConnectionHandler") -> str:
    """按连接的 TTS 模块语言判定 zh / en / es（默认 zh）。"""
    try:
        selected = (conn.config.get("selected_module") or {}).get("TTS") or ""
        tts_cfg = (conn.config.get("TTS") or {}).get(selected) or {}
        raw = str(tts_cfg.get("language") or "")
    except Exception:
        raw = ""
    low = raw.lower()
    if "span" in low or "español" in low or low.startswith("es") or "西" in raw:
        return "es"
    if "english" in low or low.startswith("en") or "英" in raw:
        return "en"
    return "zh"


def _aitoy_wake_display(conn: "ConnectionHandler", filtered_text: str):
    """命中玩偶名 → 返回该语言下的展示名；没命中返回 None。"""
    table = _aitoy_wake_table()
    if not table:
        return None
    entry = table.get((filtered_text or "").lower())
    if not isinstance(entry, dict):
        return None
    return entry.get(_aitoy_lang(conn)) or entry.get("zh") or next(
        iter(entry.values()), None
    )


class ListenTextMessageHandler(TextMessageHandler):
    """Listen消息处理器"""

    @property
    def message_type(self) -> TextMessageType:
        return TextMessageType.LISTEN

    async def handle(self, conn: "ConnectionHandler", msg_json: Dict[str, Any]) -> None:
        if "mode" in msg_json:
            conn.client_listen_mode = msg_json["mode"]
            conn.logger.bind(tag=TAG).debug(
                f"客户端拾音模式：{conn.client_listen_mode}"
            )
        if msg_json["state"] == "start":
            # 设备从播放模式切回录音模式,清除所有音频状态和缓冲区
            conn.reset_audio_states()
        elif msg_json["state"] == "stop":
            # 收到stop但asr未初始化，跳过处理
            if conn.asr is None:
                return

            conn.client_voice_stop = True
            if conn.asr.interface_type == InterfaceType.STREAM:
                # 流式模式下，发送结束请求
                asyncio.create_task(conn.asr._send_stop_request())
            else:
                # 非流式模式：直接触发ASR识别
                if len(conn.asr_audio) > 0:
                    asr_audio_task = conn.asr_audio.copy()
                    conn.reset_audio_states()

                    if len(asr_audio_task) > 0:
                        await conn.asr.handle_voice_stop(conn, asr_audio_task)
        elif msg_json["state"] == "detect":
            conn.client_have_voice = False
            conn.reset_audio_states()
            if "text" in msg_json:
                conn.last_activity_time = time.time() * 1000
                original_text = msg_json["text"]  # 保留原始文本
                filtered_len, filtered_text = remove_punctuation_and_length(
                    original_text
                )

                # 检查是否是设备呼叫指令 [device_call]
                if original_text.startswith("[device_call]"):
                    # 提取 tag 后的文本
                    call_text = original_text[len("[device_call]"):].strip()
                    conn.logger.bind(tag=TAG).info(f"收到设备呼叫指令: {call_text}")

                    # 标记为来电接听模式
                    conn.incoming_call = True

                    # 准备开始新会话
                    conn.sentence_id = uuid.uuid4().hex

                    await send_stt_message(conn, call_text)

                    # 等待tts初始化，最多等待3秒
                    start_time = time.time()
                    while time.time() - start_time < 3:
                        if conn.tts:
                            break
                        await asyncio.sleep(0.1)

                    if conn.tts:
                        conn.tts.store_tts_text(conn.sentence_id, call_text)
                        conn.tts.tts_text_queue.put(TTSMessageDTO(sentence_id=conn.sentence_id, sentence_type=SentenceType.FIRST, content_type=ContentType.ACTION))
                        conn.tts.tts_one_sentence(conn, ContentType.TEXT, content_detail=call_text)
                        conn.tts.tts_text_queue.put(TTSMessageDTO(sentence_id=conn.sentence_id, sentence_type=SentenceType.LAST, content_type=ContentType.ACTION))

                    # 添加到对话历史，让模型理解上下文
                    conn.dialogue.put(Message(role="assistant", content=call_text))
                    return

                # AITOY：先看是不是本玩偶的名字（display 名 / command 名两种键都认）
                aitoy_display = _aitoy_wake_display(conn, filtered_text)

                # 识别是否是唤醒词（智控台通用助手名 ∪ AITOY 玩偶名）
                is_wakeup_words = (
                    filtered_text in (conn.config.get("wakeup_words") or [])
                ) or aitoy_display is not None
                # 是否开启唤醒词回复
                enable_greeting = conn.config.get("enable_greeting", True)

                if is_wakeup_words and not enable_greeting:
                    # 如果是唤醒词，且关闭了唤醒词回复，就不用回答
                    await send_stt_message(conn, original_text)
                    await send_tts_message(conn, "stop", None)
                    conn.client_is_speaking = False
                elif is_wakeup_words:
                    conn.just_woken_up = True
                    # AITOY：玩偶名 → 用它的展示名当那句问候（绕开 wakeup_words
                    # 缓存分支，交给 LLM 用本角色人设回一句短话）；通用助手名仍用原句。
                    greeting = aitoy_display or "嘿，你好呀"
                    conn.logger.bind(tag=TAG).info(
                        f"[aitoy] 唤醒词命中：{original_text!r} -> 问候 {greeting!r}"
                    )
                    # 上报纯文字数据（复用ASR上报功能，但不提供音频数据）
                    enqueue_asr_report(conn, greeting, [])
                    await startToChat(conn, greeting)
                else:
                    conn.just_woken_up = True
                    # 上报纯文字数据（复用ASR上报功能，但不提供音频数据）
                    enqueue_asr_report(conn, original_text, [])
                    # 否则需要LLM对文字内容进行答复
                    await startToChat(conn, original_text)
