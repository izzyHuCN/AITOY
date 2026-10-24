"""Exact spoken lighting commands, routed before ordinary chat (no LLM guessing)."""
import asyncio
import json
import re
import uuid
import time

TOOL_NAME = "self.light_ring.set"
COLORS = {"red": "红", "green": "绿", "blue": "蓝", "yellow": "黄", "purple": "紫", "white": "白"}

LIGHT_GROUPS = {
    # 英文词形：en 人设使用；西语（es）人设复用此表（用户决定，不单独做西语词表）。
    "en": {
        "on": ("lighting", "lighton", "lightson", "lightingon", "lieson", "turnonthelight", "turnonthelights", "turnthelighton", "turnthelightson"),
        "off": ("lightoff", "lightsoff", "lightingoff", "liesoff", "lightsof", "turnoffthelight", "turnoffthelights", "turnthelightoff", "turnthelightsoff"),
        "brighter": ("brighterlights", "brighterlight", "lightingbrighter"),
        "dimmer": ("dimlights", "dimlight", "lightingdimmer"),
        "breathe": ("breathingmode", "breathinglight", "lightingbreathe"),
        "cycle": ("colorcycle", "lightingcycle"),
        "auto": ("automaticmode", "lightingauto"),
        # 批 1 效果口令：每条都带明确灯光语义，避免和普通聊天撞词。
        "alternating": ("alternatingflash", "alternatinglight", "alternatinglights", "lightingalternating"),
        "heartbeat": ("heartbeatlight", "heartbeats", "lightingheartbeat", "doubleflash"),
        "chase": ("runninglights", "runninglight", "lightingchase", "chaselights"),
        "chase_reverse": ("reverserunninglights", "reverserunninglight", "reversechase", "lightingchasereverse"),
        "rainbow_breathe": ("rainbowbreathing", "rainbowbreathe", "breathingrainbow", "lightingrainbow"),
        "strobe": ("strobelight", "strobelights", "lightingstrobe", "strobemode"),
        "split": ("splitcolors", "splitthecolors", "twocolors", "lightingsplit"),
        # 显式速度口令（"快一点"这类要靠上文的短句在下面单独判定）。
        "faster": ("fasterlights", "fasterlight", "lightingfaster", "lightsfaster"),
        "slower": ("slowerlights", "slowerlight", "lightingslower", "lightsslower"),
    },
    # 中文词形：zh 人设专用；与板侧 cn 本地词表逐条对齐（板侧词表随后补齐）。
    "zh": {
        "on": ("开灯", "打开灯", "打开灯圈", "灯圈打开", "打开光圈"),
        "off": ("关灯", "关闭灯", "关闭灯圈", "灯圈关闭", "关闭光圈"),
        "brighter": ("亮一点", "灯亮一点", "灯圈亮一点"),
        "dimmer": ("暗一点", "灯暗一点", "灯圈暗一点"),
        "breathe": ("呼吸灯", "灯圈呼吸模式"),
        "cycle": ("颜色轮换", "灯圈颜色轮换", "灯圈变色"),
        "auto": ("灯圈自动模式", "灯光自动模式"),
        "alternating": ("交替闪烁", "灯光交替闪烁", "灯圈交替闪烁"),
        "heartbeat": ("心跳灯", "心跳闪烁", "双闪"),
        "chase": ("流水灯", "跑马灯", "灯光流水", "灯圈流水"),
        "chase_reverse": ("反向流水", "反向跑马灯"),
        "rainbow_breathe": ("呼吸变色", "彩虹呼吸", "彩色呼吸"),
        "strobe": ("爆闪", "爆闪灯", "频闪", "频闪灯"),
        "split": ("分区双色", "双色分区"),
        "faster": ("灯光快一点", "灯圈快一点", "灯光快点", "灯圈快点"),
        "slower": ("灯光慢一点", "灯圈慢一点", "灯光慢点", "灯圈慢点"),
    },
}

# ASR 热词的单一真源：按会话语言取（es 复用 en）。板侧/云端/探针三处同源。
# 2026-10-12 扩充：与板侧本地词表全集对齐（各 20 条）——"亮一点/暗一点"等此前漏字
# （实测"亮一点"→"亮一"、"红灯"→"闯红灯"）由此修正。
HOTWORDS = {
    "en": ("lights on", "lights off", "turn on the lights", "red light", "green light",
           "blue light", "white light", "yellow light", "purple light", "brighter lights",
           "dim lights", "breathing mode", "color cycle", "automatic mode",
           "alternating flash", "running lights", "heartbeat light", "strobe light",
           "rainbow breathing", "split colors"),
    "zh": ("开灯", "关灯", "打开灯圈", "红灯", "绿灯", "蓝灯", "黄灯", "紫灯", "白灯",
           "亮一点", "暗一点", "呼吸灯", "颜色轮换", "灯圈自动模式",
           "交替闪烁", "流水灯", "心跳灯", "爆闪", "彩虹呼吸", "分区双色"),
}

_COLOUR_WORDS_EN = "|".join(COLORS)
_COLOUR_WORDS_ZH = "|".join(COLORS.values())


def _match_lang(language):
    """把会话语言（en-US / zh-CN / es-MX ...）归一成词表键；None/未知 = 不限语言。"""
    if not language:
        return None
    text = str(language).lower()
    if text.startswith(("en", "es")):
        return "en"
    if text.startswith(("zh", "cn")):
        return "zh"
    return None


def hotwords_for(language):
    """ASR 热词按会话语言取（es 复用 en）；未知语言按 en 保底。"""
    return HOTWORDS[_match_lang(language) or "en"]


def session_hotwords(conn):
    """连接版热词（ASR 补丁调用）：按会话语言取，单一真源 hotwords_for。
    热词只是识别增强，任何连接结构异常都不该影响 ASR 主流程 —— 取不到语言时按 en 保底。"""
    try:
        return hotwords_for(_language(conn))
    except Exception:
        return hotwords_for(None)


def _colour_name(word):
    """把中文颜色字归一成设备使用的英文颜色名（双色口令用）。"""
    if word in COLORS:
        return word
    for name, chinese in COLORS.items():
        if chinese == word:
            return name
    return word


# ── 2026-10-13 候选：中文「明确灯对象 + 明确调色动作」的严格全句兼容 ──────────────────
# 背景：现役 zh 表只认「蓝灯 / 变蓝色 / 灯圈变蓝色」等短形；整句「把灯调成蓝色」返回 None
#      （实测会话 d49900ab：STT「把灯调成蓝色」未被路由，模型要求用户改说「蓝灯」）。
# 约束：全句锚定；显式否定/引述/假设/疑问一律拒绝；对象必须是灯；仅 zh 分支生效；
#      不动热词条数、效果/亮度/速度逻辑，不改 en/es 行为。
_ZH_LIGHT_OBJECT = r"(?:灯圈|灯光|灯带|小灯|灯)"
_ZH_COLOUR_VERB = r"(?:调成|调为|调至|换成|换为|变成|变作|设为|设成|改成|改为|切换成|切换为|调|变)"
_ZH_REJECT_MARKERS = ("不", "别", "甭", "没", "勿", "无需", "不用", "不要", "不想",
                      "说", "问", "如果", "假如", "要是", "会怎样", "怎么样", "吗", "？", "?")
_ZH_COLOUR_SENTENCE_MAX = 24


def _match_zh_colour_sentence(compact):
    """严格全句匹配「把灯调成蓝色」类中文口令；不符合一律 None（不猜动作、不执行）。"""
    if not compact or len(compact) > _ZH_COLOUR_SENTENCE_MAX:
        return None
    if any(marker in compact for marker in _ZH_REJECT_MARKERS):
        return None
    match = re.fullmatch(
        rf"(?:把|将)?{_ZH_LIGHT_OBJECT}(?:的)?(?:颜色)?{_ZH_COLOUR_VERB}({_COLOUR_WORDS_ZH})(?:色|灯)?",
        compact,
    )
    if match is None:
        return None
    return {"action": "static", "color": _colour_name(match.group(1))}


def parse_lighting_command(text, in_context=False, language=None):
    """language=None 时不限语言（探针/单测）；生产路径由 route_lighting_command 传会话语言。
    en/es → 英文表；zh/cn → 中文表。语言不匹配的中文/英文口令一律返回 None（回落普通聊天）。"""
    if not isinstance(text, str):
        return None
    try:
        value = json.loads(text)
        if isinstance(value, dict):
            text = value.get("content", "")
    except (ValueError, TypeError):
        pass
    if not isinstance(text, str):
        return None
    text = re.sub(r"\s+", " ", text.strip().lower()).rstrip(".!?。！？")
    text = re.sub(r"^please\s+", "", text)
    text = re.sub(r",?\s+please$", "", text)
    text = re.sub(r"^(?:请帮我|请|帮我)+", "", text)   # 最长优先剥离，支持"请帮我把灯调成蓝色"
    compact = re.sub(r"\s+", "", text)
    langs = ("en", "zh") if _match_lang(language) is None else (_match_lang(language),)
    for lang in langs:
        result = _parse_language(text, compact, in_context, lang)
        if result is not None:
            return result
    return None


def _parse_language(text, compact, in_context, lang):
    """单一语言的检查序列（语言隔离核心：每个 utterance 只进自己语言的表）。"""
    groups = LIGHT_GROUPS[lang]
    colour_words = _COLOUR_WORDS_EN if lang == "en" else _COLOUR_WORDS_ZH
    # 双色交替：alternate red and blue / 交替闪红蓝 / 红蓝交替（颜色对要么全给要么不给）。
    if lang == "en":
        match = re.fullmatch(rf"(?:alternate|alternating)(?: the)? (?:lights? )?({colour_words}) and ({colour_words})(?: lights?)?", text)
    else:
        match = re.fullmatch(rf"交替(?:闪烁|闪)?({colour_words})(?:和|与)?({colour_words})", compact)
        if match is None:
            match = re.fullmatch(rf"({colour_words})(?:和|与)?({colour_words})交替(?:闪烁)?", compact)
    if match:
        return {"action": "alternating", "color": _colour_name(match.group(1)), "color2": _colour_name(match.group(2))}
    if lang == "en":
        match = re.fullmatch(rf"(?:split|separate)(?: the)? (?:lights? )?({colour_words}) and ({colour_words})(?: lights?)?", text)
    else:
        match = re.fullmatch(rf"双色分区({colour_words})(?:和|与)?({colour_words})", compact)
    if match:
        return {"action": "split", "color": _colour_name(match.group(1)), "color2": _colour_name(match.group(2))}
    if in_context:
        # 只说"快一点/慢一点"要靠上文才知道是灯，和单说颜色词同一套上下文规则。
        speed = (("faster", ("faster", "quicker")), ("slower", ("slower",))) if lang == "en" else \
                (("faster", ("快一点", "快点", "快一些")), ("slower", ("慢一点", "慢点", "慢一些")))
        for action, phrases in speed:
            if compact in phrases:
                return {"action": action}
    number_words = {"一": 1, "两": 2, "二": 2, "三": 3, "四": 4, "五": 5, "六": 6,
                    "七": 7, "八": 8, "九": 9, "十": 10,
                    # 英文数字词也认：说 "flash three times" 比 "flash 3 times" 更自然。
                    "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7,
                    "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13,
                    "fourteen": 14, "fifteen": 15, "sixteen": 16, "seventeen": 17, "eighteen": 18,
                    "nineteen": 19, "twenty": 20}
    count_pattern = r"\d{1,2}|" + "|".join(number_words)
    if lang == "en":
        match = (re.fullmatch(rf"(?:flash|blink)(?: the)? lights? ({count_pattern}) times", text)
                 or re.fullmatch(rf"(?:flash|blink) ({count_pattern}) times", text))
    else:
        match = re.fullmatch(r"(?:灯光|灯圈)?闪(\d{1,2}|[一二两三四五六七八九十])[下次]", compact)
    if match:
        raw = match.group(1)
        count = number_words.get(raw, int(raw) if raw.isdigit() else 0)
        if 1 <= count <= 20:
            return {"action": "flash_n", "repeat": count}
    for action, phrases in groups.items():
        if compact in phrases:
            return {"action": action}
    for color, chinese in COLORS.items():
        if in_context and compact in ((color,) if lang == "en" else (chinese, chinese + "色")):
            return {"action": "static", "color": color}
        if lang == "en":
            if compact in (color + "light", color + "lights", "lighting" + color,
                           "turnthelight" + color, "turnthelights" + color):
                return {"action": "static", "color": color}
        elif compact in (chinese + "灯", "变" + chinese + "色", "灯圈变" + chinese + "色",
                         "灯光变" + chinese + "色"):
            return {"action": "static", "color": color}
    if lang == "zh":
        sentence = _match_zh_colour_sentence(compact)
        if sentence is not None:
            return sentence
    if lang == "en":
        number = re.fullmatch(r"(?:lighting brightness|light brightness|lights brightness|set light brightness to|set lights brightness to) (\d{1,3})(?:\s*(?:percent|%))?", text)
    else:
        number = re.fullmatch(r"(?:灯圈亮度|灯光亮度|亮度)(\d{1,3})(?:%|百分比)?", compact)
    if number:
        return {"action": "brightness", "brightness": int(number.group(1))}
    return None


def guard_lighting_chat_messages(conn, messages):
    client = getattr(conn, "mcp_client", None)
    if client is None or TOOL_NAME not in client.name_mapping.values():
        return messages
    # This ordinary-chat branch has NOT executed a lighting tool for this turn.
    # Do not let prior command confirmations teach the model to invent a new one.
    if _match_lang(_language(conn)) == "zh":
        content = ("本轮对话没有执行任何灯光控制工具。不要声称已发送灯光指令或已改变灯光。"
                   "实际灯光控制由单独的验证指令路由处理。如果是不明确的灯光请求，请引导用户给出一个明确的指令，"
                   "例如“开灯”、“蓝灯”或“关灯”。问题、否定、引用和普通聊天照常进行。"
                   "不要用“灯光指令已发送”作为聊天回复。保持你的角色和回复语言。")
    else:
        content = (
            "For this user turn, no light-control tool has been executed. Never claim that you sent a light command "
            "or changed the lights. Actual light control is handled by a separate verified command router. "
            "If this is an unclear light request, ask for one clear command such as 'lights on', 'blue light', "
            "or 'lights off'. Questions, negations, quotations and ordinary chat remain normal conversation. "
            "Never repeat 'Light command sent.' as a chat response. Keep your character and reply language."
        )
    guard = {"role": "system", "content": content}
    return list(messages[:1]) + [guard] + list(messages[1:])


class NoToolConfirmationGuard:
    """Filter a fabricated router confirmation before any streamed part reaches TTS."""
    def __init__(self, conn):
        client = getattr(conn, "mcp_client", None)
        self.enabled = client is not None and TOOL_NAME in client.name_mapping.values()
        self.buffer = ""
        self.checked = False
        self.blocked = False
        self.language = _language(conn)

    def feed(self, fragment="", final=False):
        if not self.enabled:
            return fragment
        if self.checked:
            return "" if self.blocked else fragment
        self.buffer += fragment
        if not final and len(self.buffer) < 100 and not re.search(r"[.!?。！？\n]", self.buffer):
            return ""
        first = re.split(r"[.!?。！？\n]", self.buffer, maxsplit=1)[0].strip()
        first = re.sub(r"^[^a-zA-Z\u4e00-\u9fff]+", "", first).casefold()
        self.checked = True
        if first in ("light command sent", "orden de luces enviada", "灯光指令已发送"):
            self.blocked = True
            self.buffer = ""
            if self.language.startswith("en"):
                return "Please say lights on, blue light, or lights off."
            if self.language.startswith("es"):
                return "Di lights on, blue light o lights off."
            return "请说开灯、蓝灯或关灯。"
        result, self.buffer = self.buffer, ""
        return result


def invalidate_lighting_reply(conn):
    """A later user turn supersedes a pending confirmation, including normal chat."""
    conn._aitoy_lighting_generation = getattr(conn, "_aitoy_lighting_generation", 0) + 1


def _current(conn, generation, sentence_id):
    return (getattr(conn, "_aitoy_lighting_generation", 0) == generation
            and conn.sentence_id == sentence_id
            and not conn.client_abort
            and not getattr(conn, "close_after_chat", False)
            and not (getattr(conn, "stop_event", None) and conn.stop_event.is_set()))


def _language(conn):
    config = conn.config
    name = config.get("selected_module", {}).get("TTS", "")
    return str(config.get("TTS", {}).get(name, {}).get("language", "zh")).lower()


def _reply(conn, command, success):
    language = _language(conn)
    if not success:
        if language.startswith("en"):
            return "Light control wasn't confirmed. Please try again."
        if language.startswith("es"):
            return "No se confirmó el cambio de luces. Inténtalo otra vez."
        return "灯光变化没有收到确认，请再试一次。"
    if language.startswith("en"):
        return "Light command sent."
    if language.startswith("es"):
        return "Orden de luces enviada."
    return "灯光指令已发送。"


EFFECT_ACTIONS = ("off", "auto", "breathe", "cycle", "alternating", "split", "heartbeat", "chase",
                  "chase_reverse", "rainbow_breathe", "strobe", "flash_n")
ANIMATED_MODES = ("breathe", "cycle", "alternating", "heartbeat", "chase", "chase_reverse",
                  "rainbow_breathe", "strobe", "flash_n")


def _confirmed(state, command):
    if not isinstance(state, dict) or state.get("supported") is not True or state.get("data_sent") is not True or state.get("error"):
        return False
    action = command["action"]
    mode = state.get("mode")
    if action in EFFECT_ACTIONS and mode != action:
        return False
    if action in ("on", "static") and mode != "static":
        return False
    if action in ("faster", "slower") and mode not in ANIMATED_MODES:
        return False
    if "color" in command and state.get("color") != command["color"]:
        return False
    if command.get("color2") and state.get("color2") != command["color2"]:
        return False
    if command.get("repeat") and state.get("repeat") != command["repeat"]:
        return False
    if "brightness" in command and state.get("brightness") != command["brightness"]:
        return False
    return True


async def route_lighting_command(conn, text):
    in_context = time.monotonic() < getattr(conn, "_aitoy_light_context_until", 0)
    command = parse_lighting_command(text, in_context=in_context, language=_language(conn))
    if command is None:
        # Ordinary conversation ends shorthand colour-control context. A later
        # answer like "red" to a favourite-colour question must stay chat.
        conn._aitoy_light_context_until = 0
        return False
    client = getattr(conn, "mcp_client", None)
    if client is None or not (getattr(conn, "features", {}) or {}).get("mcp"):
        return False
    # Once capabilities are known, leave devices without a ring on their old chat path.
    if await client.is_ready() and TOOL_NAME not in client.name_mapping.values():
        return False
    generation = getattr(conn, "_aitoy_lighting_generation", 0)
    sentence_id = uuid.uuid4().hex
    conn.sentence_id = sentence_id
    conn.client_abort = False
    conn._aitoy_light_context_until = time.monotonic() + 60
    if not hasattr(conn, "_aitoy_lighting_lock"):
        conn._aitoy_lighting_lock = asyncio.Lock()
    # Never await the device response inline: text-message handling shares its receive loop.
    task = asyncio.create_task(_execute(conn, client, command, text, generation, sentence_id))
    tasks = getattr(conn, "_aitoy_lighting_tasks", None)
    if tasks is None:
        tasks = conn._aitoy_lighting_tasks = set()
    tasks.add(task)
    def done(completed):
        tasks.discard(completed)
        if not completed.cancelled():
            error = completed.exception()
            if error is not None:
                conn.logger.bind(tag=__name__).warning(f"[aitoy lighting] task failed: {type(error).__name__}")
    task.add_done_callback(done)
    return True


async def _execute(conn, client, command, text, generation, sentence_id):
    from core.providers.tools.device_mcp.mcp_handler import call_mcp_tool
    from core.handle.sendAudioHandle import send_stt_message
    from core.utils.dialogue import Message
    from core.providers.tts.dto.dto import TTSMessageDTO, SentenceType, ContentType
    from patches.aitoy_reply_limit import install_reply_limit
    success = False
    try:
        async with conn._aitoy_lighting_lock:
            deadline = asyncio.get_running_loop().time() + 3
            while not await client.is_ready() and asyncio.get_running_loop().time() < deadline:
                await asyncio.sleep(0.05)
            if not _current(conn, generation, sentence_id):
                return
            tool = next((name for name, original in client.name_mapping.items() if original == TOOL_NAME), None)
            if not await client.is_ready() or tool is None:
                raise RuntimeError("lighting tool not ready/available")
            if not 0 <= command.get("brightness", 0) <= 100:
                raise ValueError("brightness outside 0..100")
            # Initialization reserves 1 and 2. Tool calls must not reuse those IDs.
            async with client.lock:
                client.next_id = max(client.next_id, 3)
            result = await call_mcp_tool(conn, client, tool, command, timeout=5)
            state = json.loads(result) if isinstance(result, str) else result
            if not _confirmed(state, command):
                raise RuntimeError("device did not confirm sending lighting data")
            success = True
            conn.logger.bind(tag=__name__).info(f"[aitoy lighting] device confirmed {command}")
    except asyncio.CancelledError:
        raise
    except Exception as exc:
        conn.logger.bind(tag=__name__).warning(f"[aitoy lighting] command failed: {type(exc).__name__}: {exc}")
    try:
        if not _current(conn, generation, sentence_id):
            return
        if success:
            # A success speech would mute the next command on a non-AEC toy.
            # Update the display/history without entering TTS speaking mode.
            await conn.websocket.send(json.dumps({"type": "stt", "text": text, "session_id": conn.session_id}))
            conn.dialogue.put(Message(role="user", content=text))
            conn.dialogue.put(Message(role="assistant", content="OK."))
            return
        deadline = asyncio.get_running_loop().time() + 3
        while getattr(conn, "tts", None) is None and asyncio.get_running_loop().time() < deadline:
            await asyncio.sleep(0.05)
        if not _current(conn, generation, sentence_id):
            return
        tts = getattr(conn, "tts", None)
        if tts is None:
            conn.logger.bind(tag=__name__).warning("[aitoy lighting] TTS unavailable; no spoken confirmation")
            return
        await send_stt_message(conn, text)
        if not _current(conn, generation, sentence_id):
            return
        answer = _reply(conn, command, success)
        conn.dialogue.put(Message(role="user", content=text))
        conn.dialogue.put(Message(role="assistant", content=answer))
        install_reply_limit(tts, sentence_id, new_reply=True)
        tts.tts_text_queue.put(TTSMessageDTO(sentence_id=sentence_id, sentence_type=SentenceType.FIRST, content_type=ContentType.ACTION))
        tts.tts_text_queue.put(TTSMessageDTO(sentence_id=sentence_id, sentence_type=SentenceType.MIDDLE, content_type=ContentType.TEXT, content_detail=answer))
        tts.tts_text_queue.put(TTSMessageDTO(sentence_id=sentence_id, sentence_type=SentenceType.LAST, content_type=ContentType.ACTION))
        tts.store_tts_text(sentence_id, answer)
    except Exception as exc:
        conn.logger.bind(tag=__name__).warning(f"[aitoy lighting] confirmation failed: {type(exc).__name__}: {exc}")
