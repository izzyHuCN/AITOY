# -*- coding: utf-8 -*-
"""aitoy_local_route v2 —— nointent 下的定向本地工具路由（默认关闭；候选，未部署）。

v2 修订（Codex 第二轮复审）：
  1) 入口标点：末尾 。！!；;，,？? 与西语开头 ¿ 一律先规范化；**问句不再被当成"疑问语气不执行"**；
     仍保留真正的否定/引述/假设保护。
  2) 不再删除未知字符：只剥离有限礼貌前缀 + 替换受支持操作词，然后对**残余整体 fullmatch**；
     含未知文字/混合单位/故事叙述 → None（回原聊天）。
  3) 时刻：datetime 支持 scope=time（几点/时间，含时区城市），播报含时分；日期/星期各自模板。
  4) 斤：工具侧支持（1 kg = 2 斤）；播报用口语单位词。
  5) 播报不念实现术语（不播"本地计算/服务器时钟/时区代码"）；来源、时区、工具名写日志。
  6) agent 白名单 fail-closed：本部署 conn 无 agent_id 赋值、role_id 等于设备 MAC ⇒ 无可用标识时，
     必须由运维显式声明 AITOY_LOCAL_ROUTE_AGENT（未声明即不命中），绝不静默放行。
  7) 已发 STT/历史/TTS 之后再出错 → 返回 True（视为已处理），避免主链重复回答与重复 user 历史。

三类请求（中文验收；英/西模板留位）：
    计算与单位换算 / 当前日期时间 / 倒计时。
"""
import asyncio
# ── 2026-10-14 增量候选 v2.1（未部署）─────────────────────────────────────
# 只改三处，其余与部署版 f936a594b1d096f90d390c6d8f81dcea8460fd7d124abf43b0484f690524f28d 完全一致：
#   1) _strip_polite：剥掉礼貌前缀后，再吃掉紧跟的逗号/顿号/空格（实测「请问一下，23乘17等于多少」漏命中）
#   2) _zh_parse：**先**剥礼貌前缀，**再**跑引述/否定/疑问 guard（实测「请问一下23乘17等于多少」被「问」误杀）
#   3) _zh_calc：支持数字千位逗号（实测「3,798×29等于多少」漏命中，被普通 LLM 抢答）
import os
import re
import uuid

ENV_SWITCH = "AITOY_LOCAL_ROUTE"
ENV_AGENT = "AITOY_LOCAL_ROUTE_AGENT"
ENV_TARGET_MACS = "AITOY_TARGET_MACS"
# 旧测试板 MAC：env 缺失时**唯一**的回退值（绝不 fail-open 放行任意设备）
TARGET_MAC = "d0:cf:13:31:63:d4"
DEFAULT_TARGET_MACS = ("d0:cf:13:31:63:d4",)


def target_macs():
    """目标板 MAC 白名单，来自 AITOY_TARGET_MACS（逗号分隔，小写比较）。

    2026-10-19：以前只硬编码一个 MAC，换板后计算/日期/倒计时在这里 return False 且不写日志。
    env 缺失时只回退旧测试板 MAC；拦截分支会打 `skip mac=` 一行。
    """
    raw = (os.environ.get(ENV_TARGET_MACS) or "").strip()
    items = tuple(x.strip().lower() for x in raw.split(",") if x.strip())
    return items or DEFAULT_TARGET_MACS

AGENT_WHITELIST = ("ag_rabbit_r26_zh", "ag_rabbit_r26_en", "ag_rabbit_r26_es")
MAX_ANSWER_CHARS = 150
TAG = __name__

_ZH_POLITE = ("请问一下", "帮我算一下", "帮我算算", "帮我算", "算一下", "请问", "请")
_ZH_OPERATORS = {"乘以": "*", "除以": "/", "加": "+", "减": "-", "乘": "*", "除": "/", "×": "*", "÷": "/"}
_ZH_UNIT_WORDS = {"米": "m", "厘米": "cm", "毫米": "mm", "公里": "km", "千米": "km", "英寸": "in", "英尺": "ft",
                  "码": "yd", "英里": "mi", "公斤": "kg", "千克": "kg", "克": "g", "斤": "jin", "市斤": "jin",
                  "磅": "lb", "盎司": "oz", "秒": "s", "分钟": "min", "小时": "h"}
_ZH_UNIT_LABELS = {"m": "米", "cm": "厘米", "mm": "毫米", "km": "公里", "in": "英寸", "ft": "英尺", "yd": "码",
                   "mi": "英里", "kg": "公斤", "g": "克", "jin": "斤", "lb": "磅", "oz": "盎司",
                   "s": "秒", "min": "分钟", "h": "小时", "C": "摄氏度", "F": "华氏度", "K": "开尔文"}
_ZH_CITIES = {"纽约": "America/New_York", "东京": "Asia/Tokyo", "伦敦": "Europe/London", "巴黎": "Europe/Paris",
              "洛杉矶": "America/Los_Angeles", "悉尼": "Australia/Sydney", "北京": "Asia/Shanghai",
              "上海": "Asia/Shanghai"}
_ZH_FESTIVALS = {"圣诞": "christmas", "圣诞节": "christmas", "新年": "new_year", "元旦": "new_year",
                 "万圣节": "halloween", "儿童节": "childrens_day", "国庆节": "national_day_cn",
                 "情人节": "valentines"}
_ZH_UNCERTAIN = ("不", "别", "没", "如果", "假如", "要是", "吗", "说", "问", "猜", "多少天前")
_EN_UNCERTAIN = ("don't", "do not", "if ", "maybe", "guess", "said")
_ES_UNCERTAIN = ("no ", "si ", "quizá", "dijo")
_UNIT_ALT = "|".join(sorted(_ZH_UNIT_WORDS, key=len, reverse=True))
_VALUE_ALT = r"(?:\d+(?:\.\d+)?|[一二两三四五六七八九十])"
_WEEKDAY_ZH = ("星期一", "星期二", "星期三", "星期四", "星期五", "星期六", "星期日")


def enabled():
    return (os.environ.get(ENV_SWITCH) or "").strip().lower() in ("1", "true", "yes", "on")


def _mac(conn):
    for attr in ("device_id", "mac_address"):
        value = getattr(conn, attr, None)
        if isinstance(value, str) and value.strip():
            return value.strip().lower()
    return None


def _agent(conn):
    """返回 (agent, source)。**本部署 conn 没有 agent_id 赋值**，role_id 在 memory 调用里等于设备 MAC，
    因此 role_id 与 MAC 相同的一律视为"没有 agent 标识"。"""
    for attr in ("agent_id", "agentId", "agent"):
        value = getattr(conn, attr, None)
        if isinstance(value, str) and value.strip():
            return value.strip(), attr
    config = getattr(conn, "config", None)
    if isinstance(config, dict):
        for key in ("agent_id", "agentId"):
            value = config.get(key)
            if isinstance(value, str) and value.strip():
                return value.strip(), "config." + key
    role = getattr(conn, "role_id", None)
    if isinstance(role, str) and role.strip():
        if role.strip().lower() != (_mac(conn) or ""):
            return role.strip(), "role_id"
    return None, None


def _agent_allowed(conn):
    """fail-closed：拿不到 agent 标识时必须由运维显式声明 ENV_AGENT，否则不命中。"""
    agent, source = _agent(conn)
    if agent is not None:
        return agent in AGENT_WHITELIST, agent, source
    declared = (os.environ.get(ENV_AGENT) or "").strip()
    if declared:
        return declared in AGENT_WHITELIST, declared, "env:" + ENV_AGENT
    return False, None, None


def _language(conn):
    config = getattr(conn, "config", None)
    if isinstance(config, dict):
        name = config.get("selected_module", {}).get("TTS", "")
        lang = str(config.get("TTS", {}).get(name, {}).get("language", "zh")).lower()
        if lang.startswith("en"):
            return "en"
        if lang.startswith("es"):
            return "es"
    return "zh"


# ───────────────────────── 规范化 / 礼貌前缀 ─────────────────────────
def normalize(text, language="zh"):
    """去掉句末标点（含问号）与西语开头 ¿¡；ASR 普遍会补问号，不能因此不命中。"""
    if not isinstance(text, str):
        return ""
    value = text.strip()
    if language == "es":
        value = value.lstrip("¿¡")
    value = value.rstrip("。！!；;，,？?")
    value = re.sub(r"\s+", "" if language == "zh" else " ", value)
    return value


def _strip_polite(text):
    """剥掉开头有限个礼貌前缀，并吃掉紧跟其后的逗号/顿号/空格。

    只剥 _ZH_POLITE 里的词，不做其它改写；剥不掉时原样返回。
    """
    out = text
    for prefix in sorted(_ZH_POLITE, key=len, reverse=True):
        if out.startswith(prefix):
            out = out[len(prefix):]
            break
    return out.lstrip("，,、；;：: 　")


# ───────────────────────── 中文解析 ─────────────────────────
def _zh_calc(text):
    body = _strip_polite(text)
    match = re.fullmatch(r"(.{1,40}?)(?:是|等于)?多少(?:呢|呀|啊)?", body)
    if not match:
        return None
    inner = match.group(1)
    inner = re.sub(r"(?<=\d),(?=\d{3}(?!\d))", "", inner)      # 千位逗号：3,798 → 3798
    for word, op in sorted(_ZH_OPERATORS.items(), key=lambda kv: -len(kv[0])):
        inner = inner.replace(word, op)
    if inner is None or not re.fullmatch(r"[0-9\.\+\-\*/\(\)\s]+", inner):
        return None                      # 残余里有未知文字 → 不命中（绝不删除后算另一道题）
    if not re.search(r"\d", inner) or not re.search(r"[\+\-\*/]", inner):
        return None
    return {"tool": "calc", "payload": {"expression": inner.strip()}, "source_text": text}


def _zh_convert(text):
    body = _strip_polite(text)
    match = re.fullmatch(r"(%s)(%s)(?:是|等于)?多少(%s)(?:呢|呀|啊)?" % (_VALUE_ALT, _UNIT_ALT, _UNIT_ALT), body)
    if not match:
        return None
    raw_value, raw_from, raw_to = match.group(1), match.group(2), match.group(3)
    if re.fullmatch(r"\d+(?:\.\d+)?", raw_value):
        value = raw_value
    else:
        number = {"一": 1, "二": 2, "两": 2, "三": 3, "四": 4, "五": 5,
                  "六": 6, "七": 7, "八": 8, "九": 9, "十": 10}.get(raw_value)
        value = str(number) if number is not None else None
        if value is None:
            return None
    return {"tool": "calc",
            "payload": {"expression": value, "unit_from": _ZH_UNIT_WORDS[raw_from], "unit_to": _ZH_UNIT_WORDS[raw_to]},
            "source_text": text, "unit_from_label": raw_from, "unit_to_label": raw_to, "value_label": raw_value}


def _zh_datetime(text):
    body = _strip_polite(text)
    if re.fullmatch(r"(?:现在|此刻|当前)(?:是)?几点(?:了)?", body):
        return {"tool": "datetime", "payload": {"scope": "time"}, "source_text": text}
    match = re.fullmatch(r"(?:现在|此刻|当前)(%s)(?:时间|几点)(?:了)?" % "|".join(_ZH_CITIES), body)
    if match:
        city = match.group(1)
        return {"tool": "datetime", "payload": {"scope": "time", "tz": _ZH_CITIES[city]},
                "source_text": text, "tz_label": city}
    if re.fullmatch(r"今天(?:是)?(?:星期几|周几|礼拜几)", body):
        return {"tool": "datetime", "payload": {"scope": "weekday"}, "source_text": text}
    if re.fullmatch(r"今天(?:是)?(?:几号|几月几号|什么日子|日期)", body):
        return {"tool": "datetime", "payload": {"scope": "date"}, "source_text": text}
    return None


def _zh_countdown(text):
    body = _strip_polite(text)
    match = re.fullmatch(r"(?:离|距离)(.{1,12}?)(?:还)?(?:有|差)?(多少天|几天|多少日子)(?:呢|呀|啊)?", body)
    if not match:
        return None
    label = match.group(1).strip()
    target = _ZH_FESTIVALS.get(label)
    if target is None:
        full = re.fullmatch(r"(\d{4})年(\d{1,2})月(\d{1,2})日?", label)
        if full:
            target = "%04d-%02d-%02d" % (int(full.group(1)), int(full.group(2)), int(full.group(3)))
        else:
            md = re.fullmatch(r"(\d{1,2})月(\d{1,2})日?", label)
            if md:
                target = "%02d-%02d" % (int(md.group(1)), int(md.group(2)))
    if target is None:
        return None
    return {"tool": "countdown", "payload": {"target": target}, "source_text": text, "target_label": label}


def _zh_parse(text):
    # 顺序很关键：**先**剥掉有限礼貌前缀（「请问一下」「帮我算一下」…），**再**做引述/否定/疑问检查。
    # 否则「请问一下23乘17等于多少」会被 guard 里的「问」误杀（2026-10-13 实测漏命中）。
    body = _strip_polite(text)
    for guard in _ZH_UNCERTAIN:
        if guard in body:
            return None
    for parser in (_zh_countdown, _zh_datetime, _zh_convert, _zh_calc):
        got = parser(body)
        if got:
            got["source_text"] = text          # 保留原始识别文本，便于日志/历史对账
            return got
    return None


# ───────────────────────── 英/西模板（留位）─────────────────────────
def _en_parse(text):
    lowered = text.lower()
    for guard in _EN_UNCERTAIN:
        if guard in lowered:
            return None
    match = re.fullmatch(r"what(?:'s| is) ([\d\.\+\-\*/\(\) ]+)", lowered)
    if match:
        return {"tool": "calc", "payload": {"expression": match.group(1).strip()}, "source_text": text}
    match = re.fullmatch(r"how many (inches|centimeters|cm|feet|meters|metres|kilometers) (?:are )?in (?:a|one|an) (meter|metre|inch|foot|kilometer|centimeter)", lowered)
    if match:
        mapping = {"inches": "in", "centimeters": "cm", "cm": "cm", "feet": "ft", "meters": "m", "metres": "m",
                   "kilometers": "km", "meter": "m", "metre": "m", "inch": "in", "foot": "ft",
                   "kilometer": "km", "centimeter": "cm"}
        return {"tool": "calc", "payload": {"expression": "1", "unit_from": mapping[match.group(2)],
                                            "unit_to": mapping[match.group(1)]}, "source_text": text,
                "unit_from_label": match.group(2), "unit_to_label": match.group(1), "value_label": "1"}
    if re.search(r"what (day|date) is it", lowered):
        return {"tool": "datetime", "payload": {"scope": "weekday"}, "source_text": text}
    if re.search(r"what time is it", lowered):
        return {"tool": "datetime", "payload": {"scope": "time"}, "source_text": text}
    match = re.fullmatch(r"how many days until (christmas|new year|halloween)", lowered)
    if match:
        alias = {"christmas": "christmas", "new year": "new_year", "halloween": "halloween"}[match.group(1)]
        return {"tool": "countdown", "payload": {"target": alias}, "source_text": text, "target_label": match.group(1)}
    return None


def _es_parse(text):
    lowered = text.lower()
    for guard in _ES_UNCERTAIN:
        if guard in lowered:
            return None
    match = re.fullmatch(r"cu[aá]nto es ([\d\.\+\-\*/\(\) ]+)", lowered)
    if match:
        return {"tool": "calc", "payload": {"expression": match.group(1).strip()}, "source_text": text}
    if re.search(r"qu[eé] d[ií]a es hoy", lowered):
        return {"tool": "datetime", "payload": {"scope": "weekday"}, "source_text": text}
    if re.search(r"qu[eé] hora es", lowered):
        return {"tool": "datetime", "payload": {"scope": "time"}, "source_text": text}
    match = re.fullmatch(r"cu[aá]ntos d[ií]as (?:faltan )?(?:para|hasta) (navidad|año nuevo|halloween)", lowered)
    if match:
        alias = {"navidad": "christmas", "año nuevo": "new_year", "halloween": "halloween"}[match.group(1)]
        return {"tool": "countdown", "payload": {"target": alias}, "source_text": text, "target_label": match.group(1)}
    return None


def parse_request(text, language="zh"):
    cleaned = normalize(text, language)
    if not cleaned:
        return None
    if language == "zh":
        return _zh_parse(cleaned)
    if language == "en":
        return _en_parse(cleaned)
    if language == "es":
        return _es_parse(cleaned)
    return None


# ───────────────────────── 执行 + 口语化格式化 ─────────────────────────
def _load_tools():
    from patches.aitoy_calc import calc
    from patches.aitoy_countdown import countdown
    from patches.aitoy_datetime import datetime_now
    return calc, countdown, datetime_now


def run_request(req):
    calc, countdown, datetime_now = _load_tools()
    tool = req["tool"]
    if tool == "calc":
        return calc(req["payload"])
    if tool == "countdown":
        return countdown(req["payload"])
    if tool == "datetime":
        return datetime_now(req["payload"])
    raise KeyError(tool)


def _spoken_number(value):
    if isinstance(value, float):
        if abs(value - round(value)) < 1e-9:
            return str(int(round(value)))
        return ("%.2f" % value).rstrip("0").rstrip(".")
    return str(value)


def _spoken_date(iso_date):
    parts = (iso_date or "").split("-")
    if len(parts) != 3:
        return iso_date or ""
    return "%d年%d月%d日" % (int(parts[0]), int(parts[1]), int(parts[2]))


def format_answer(req, result, language="zh"):
    """口语短句（≤150 字）：不念实现术语；来源/时区/工具名由调用方写日志。"""
    tool = req["tool"]
    if not isinstance(result, dict) or not result.get("ok"):
        if language == "en":
            return "Hmm, I can't work that out right now."
        if language == "es":
            return "Mmm, eso no lo puedo calcular ahora."
        return "这个我一时算不出来，换个说法再问我一次好吗？"
    if tool == "calc":
        value = _spoken_number(result.get("value"))
        unit = result.get("unit")
        unit_label = _ZH_UNIT_LABELS.get(unit, unit) if unit else None
        from_label = req.get("unit_from_label")
        if unit and from_label:
            if language == "en":
                return "%s %s is about %s %s." % (req.get("value_label", "1"), from_label, value, unit_label)
            if language == "es":
                return "%s %s son unos %s %s." % (req.get("value_label", "1"), from_label, value, unit_label)
            return "%s%s约 %s %s" % (req.get("value_label", "1"), from_label, value, unit_label)
        if language == "en":
            return "The answer is %s." % value
        if language == "es":
            return "El resultado es %s." % value
        return "结果是 %s" % value
    if tool == "datetime":
        scope = (req.get("payload") or {}).get("scope", "date")
        city = req.get("tz_label")
        weekday = (result.get("weekday") or {}).get(language) or (result.get("weekday") or {}).get("zh")
        if scope == "time":
            iso = result.get("iso") or ""
            clock = iso[11:16] if len(iso) >= 16 else ""
            if language == "en":
                return "It's %s%s." % (clock, (" in " + city) if city else "")
            if language == "es":
                return "Son las %s%s." % (clock, (" en " + city) if city else "")
            return "%s现在 %s" % (city or "", clock)
        if language == "en":
            return "Today is %s, %s." % (_spoken_date(result.get("date")), weekday)
        if language == "es":
            return "Hoy es %s, %s." % (result.get("date"), weekday)
        if scope == "weekday":
            return "今天是 %s，%s" % (_spoken_date(result.get("date")), weekday)
        return "今天是 %s" % _spoken_date(result.get("date"))
    if tool == "countdown":
        days = result.get("days")
        target = result.get("target_iso")
        label = req.get("target_label")
        if days is None:
            return "这个日期我没算出来，换个说法再问我一次好吗？"
        name = ("%s（%s）" % (label, target)) if (label and label != target) else target
        if language == "en":
            if days == 0:
                return "It's today, %s!" % target
            return ("%d days until %s." % (days, target)) if days > 0 else ("%s was %d days ago." % (target, -days))
        if language == "es":
            if days == 0:
                return "¡Es hoy, %s!" % target
            return ("Faltan %d días para %s." % (days, target)) if days > 0 else ("%s fue hace %d días." % (target, -days))
        if days == 0:
            return "就是今天，%s" % target
        if days > 0:
            return "离%s还有 %d 天" % (name, days)
        return "%s已经过去 %d 天" % (name, -days)
    return ""


# ───────────────────────── 发送（复用现役 TTS 路径）─────────────────────────
def _is_current(conn, sentence_id):
    return getattr(conn, "sentence_id", None) == sentence_id and not getattr(conn, "client_abort", False)


async def _send_answer(conn, text, answer, sentence_id, state):
    """与 aitoy_lighting 同款发送路径；state['sent'] 记录"已经产生副作用"。"""
    from core.handle.sendAudioHandle import send_stt_message
    from core.providers.tts.dto.dto import TTSMessageDTO, SentenceType, ContentType
    from core.utils.dialogue import Message
    from patches.aitoy_reply_limit import install_reply_limit

    tts = getattr(conn, "tts", None)
    if tts is None:
        return False
    await send_stt_message(conn, text)
    state["sent"] = True                     # 之后即使异常也不能说"未处理"
    if not _is_current(conn, sentence_id):
        return True                          # 已发 STT 后被新回合替代，旧回合仍算已处理
    conn.dialogue.put(Message(role="user", content=text))
    conn.dialogue.put(Message(role="assistant", content=answer))
    install_reply_limit(tts, sentence_id, new_reply=True)
    tts.tts_text_queue.put(TTSMessageDTO(sentence_id=sentence_id, sentence_type=SentenceType.FIRST,
                                         content_type=ContentType.ACTION))
    tts.tts_text_queue.put(TTSMessageDTO(sentence_id=sentence_id, sentence_type=SentenceType.MIDDLE,
                                         content_type=ContentType.TEXT, content_detail=answer))
    tts.tts_text_queue.put(TTSMessageDTO(sentence_id=sentence_id, sentence_type=SentenceType.LAST,
                                         content_type=ContentType.ACTION))
    tts.store_tts_text(sentence_id, answer)
    return True


async def route_local_tool(conn, text):
    """命中并播报 = True；未命中/未开启/非目标/未授权 = False（调用方继续原聊天）。"""
    state = {"sent": False}
    logger = getattr(conn, "logger", None)
    try:
        if not enabled():
            return False
        mac = (_mac(conn) or "").strip().lower()
        allow = target_macs()
        if mac not in allow:
            # 2026-10-19：以前这条分支静默 return False，换板后本地工具"凭空消失"且无日志。
            if logger is not None:
                logger.bind(tag=TAG).info("[aitoy local] skip mac=%s allow=%s" % (mac or "-", ",".join(allow)))
            return False
        allowed, agent, agent_source = _agent_allowed(conn)
        if not allowed:
            if logger is not None:
                logger.bind(tag=TAG).warning("[aitoy local] agent not authorized (source=%s)" % agent_source)
            return False
        language = _language(conn)
        req = parse_request(text, language)
        if req is None:
            return False
        result = run_request(req)
        answer = format_answer(req, result, language)[:MAX_ANSWER_CHARS]
        conn.client_abort = False
        sentence_id = uuid.uuid4().hex
        conn.sentence_id = sentence_id
        sent = await _send_answer(conn, text, answer, sentence_id, state)
        if logger is not None:
            logger.bind(tag=TAG).info("[aitoy local] tool=%s agent=%s answer=%s sent=%s meta=%s" % (
                req["tool"], agent, answer, sent,
                {"days": result.get("days"), "date": result.get("date"), "tz": result.get("tz"),
                 "unit": result.get("unit"), "value": result.get("value"), "source": result.get("source")}))
        return bool(sent)
    except Exception as exc:
        if logger is not None:
            logger.bind(tag=TAG).warning("[aitoy local] failed after_send=%s: %s: %s" % (
                state["sent"], type(exc).__name__, exc))
        # 已经发过 STT/历史/TTS：必须当作"已处理"，否则主链会再答一次、历史重复
        return bool(state["sent"])
