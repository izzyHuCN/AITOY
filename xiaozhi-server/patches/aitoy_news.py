# -*- coding: utf-8 -*-
"""aitoy_news —— 新闻播报（中新网公开 RSS；默认关闭；候选，未部署）。

设计边界（离线候选包：不落地任何磁盘状态、不改网络/代理设置、不调用付费服务、不调用 LLM）：

1) 数据源唯一：中国新闻网（中新网）公开 RSS /rss/scroll-news.xml（综合要闻）。现场取证显示该源
   没有 <category> 字段（见 fixtures/SOURCE.md），因此本模块只支持综合要闻；用户点名
   「科技/财经/体育」等分类时给一次短说明，不循环追问、绝不自称能查分类、也绝不按 URL 路径猜分类
   （猜分类就是伪造分类）。
2) 标题/摘要一律来自源数据原文：标题必念；摘要只在源里确有 description 且非空时用，且只做空白清理，
   不改写、不翻译、不补全、不生成（本模块不调用任何 LLM，没有可编正文的代码路径）。
3) 时效诚实：所播条目没有一条是今天时，先说「最新一条是 X月X日的，不是今天的」，绝不把旧内容说成
   「今天最新」。排序按解析后的时间戳（timezone-aware，显式 Asia/Shanghai）倒序；无日期 / 日期解析
   失败的条目一律排最后，不会被当成「最新」。
4) 每次最多 3 条（默认 2 条）；播报长度遵守现役 150 字护栏（aitoy_reply_limit.REPLY_CHARACTER_LIMIT），
   并按「完整条目边界」取舍：宁可少播一条，也不把某条切在半句；答案里的条数与 ws 实际播出的条数一致。
5) 抓取不阻塞事件循环：本模块的 HTTP 是**同步有界** urllib 调用（超时 6 秒、响应体上限 512 KiB、
   只发 1 次请求、不重试），但一律用 asyncio.to_thread 丢到工作线程执行，async 路由里没有直接阻塞调用。
   每个 await 点之前拍「回合快照」、之后复核裁决（回合语义 v3，见 README「回合语义 v3 与返回值语义」）：
   主判据是入口每次输入都会 +1 的共享标记 conn._aitoy_lighting_generation（本模块**只读**，不新增自己
   的「当前回合」计数；属性不存在时退化为 sentence_id + abort + close_after_chat/stop_event，日志标
   gen=absent）。裁决 superseded（gen 变或 sentence_id 变）/ aborted（起点未 abort、复核时已 abort）/
   closed（close_after_chat 或 stop_event）→ 整条丢弃：不发 STT、不进 TTS、不写上下文。等待期间绝不清
   abort，只在确认 ok 且真正发声之前清（与现役 receiveAudioHandle.py:162 同款），清完再复核一次。
   慢查询因此既不会卡住事件循环，也不会给一个已经过期的回合补一句话。
6) 返回值语义（命中即接管）：**只要 parse 出命中，无论后续结局一律返回 True** —— 正常播报、失败播报
   （无当天新闻 / 网络错误 / 超时 / 坏数据）、被新回合淘汰、abort、连接关闭、发送失败、异常，都算
   「本模块已处理」，绝不回落聊天；返回 False 只用于未命中 / 开关关 / 非目标 MAC / 未授权 / 语言不支持。
   调用方是 `if await route_news(...): return`，返回 False 会让 intent / send_stt_message / conn.chat
   用 LLM 再答一遍（这正是修复前的缺陷）。日志用 sent=True/False 与
   discarded=<superseded|aborted|closed|send_failed|exception|null> 区分结局。
7) 返回值里带原链接 link 字段供 App 元数据使用；语音播报绝不念 URL。

复用范本：patches/aitoy_local_route.py（同一套 enabled() / TARGET_MAC / _agent_allowed() fail-closed
白名单 + state["sent"] 防重复回答 + _send_answer 发送路径）。

接入方式（未部署，仅说明；接入点与 route 候选一致）：
    from patches.aitoy_news import route_news
    if await route_news(conn, actual_text):
        return
放在 core/handle/receiveAudioHandle.py 的 nointent 分支里 route_lighting_command 之后、意图分析之前。
"""
import asyncio
import datetime
import email.utils
import html
import os
import re
import socket
import time
import urllib.error
import urllib.request
import uuid
import xml.etree.ElementTree as ET

ENV_SWITCH = "AITOY_NEWS"
ENV_AGENT = "AITOY_NEWS_AGENT"
ENV_URL = "AITOY_NEWS_URL"
ENV_TTL = "AITOY_NEWS_TTL"
ENV_TARGET_MACS = "AITOY_TARGET_MACS"
# 旧测试板 MAC：env 缺失时**唯一**的回退值（绝不 fail-open 放行任意设备）
TARGET_MAC = "d0:cf:13:31:63:d4"
DEFAULT_TARGET_MACS = ("d0:cf:13:31:63:d4",)


def target_macs():
    """目标板 MAC 白名单，来自 AITOY_TARGET_MACS（逗号分隔，小写比较）。

    2026-10-19：以前只硬编码一个 MAC，换板后这里 return False 且不写日志，新闻"凭空消失"。
    env 缺失时只回退旧测试板 MAC，绝不放行任意设备；拦截分支会打 `skip mac=` 一行。
    """
    raw = (os.environ.get(ENV_TARGET_MACS) or "").strip()
    items = tuple(x.strip().lower() for x in raw.split(",") if x.strip())
    return items or DEFAULT_TARGET_MACS

AGENT_WHITELIST = ("ag_rabbit_r26_zh", "ag_rabbit_r26_en", "ag_rabbit_r26_es")
DEFAULT_URL = "https://www.chinanews.com.cn/rss/scroll-news.xml"
SOURCE_LABEL = "中新网"
DEFAULT_COUNT = 2
MAX_COUNT = 3
MAX_TITLE_CHARS = 42          # 播报侧标题截断上限（超长留前段 + …，不改字）
MAX_DESC_CHARS = 40
# 2026-10-14 修复：跟现役护栏对齐（patches/aitoy_reply_limit.py: REPLY_CHARACTER_LIMIT = 150）。
# 旧值 200 是「先写 200 再被护栏截断」，会切在半句；现在自己就守在 150。
MAX_ANSWER_CHARS = 150
HTTP_TIMEOUT_S = 6            # 单次请求硬上限（要求 <=6 秒）
HTTP_TIMEOUT_MS = HTTP_TIMEOUT_S * 1000
MAX_BODY_BYTES = 512 * 1024   # 响应体上限 512 KiB；超限判 too_large，不缓存、不播报内容
NEWS_TZ = datetime.timezone(datetime.timedelta(hours=8), "Asia/Shanghai")  # 显式时区，不靠设备本地 TZ
DEFAULT_TTL_S = 600
MAX_TTL_S = 3600
UA = "Mozilla/5.0 (compatible; AITOY-News/1.0; +https://www.chinanews.com.cn/)"
TAG = __name__

# 源无分类数据：这张表只用于「识别用户点名了分类」并转成一次短说明，绝不用于取分类内容。
_ZH_CATEGORY_WORDS = {
    "科技": "科技", "财经": "财经", "经济": "财经", "金融": "财经", "股市": "财经",
    "体育": "体育", "娱乐": "娱乐", "文化": "文化", "社会": "社会", "民生": "民生",
    "军事": "军事", "国际": "国际", "国内": "国内",
}
_CATEGORY_ALT = "|".join(sorted(_ZH_CATEGORY_WORDS, key=len, reverse=True))
_TOPIC_ALT = "新闻|要闻|资讯|消息"            # 只用于命中门禁，不用于内容生成
_COUNT_RAW = r"一条|一则|两条|二条|两则|三条|三则|1条|2条|3条|[一二两三四五六七八九十]|\d{1,2}条?"
_COUNT_ALT = "(?:" + _COUNT_RAW + ")"
_QUANTITY_WORDS = {"一条": 1, "一则": 1, "1条": 1, "一": 1, "两条": 2, "二条": 2, "两则": 2,
                   "2条": 2, "两": 2, "二": 2, "三条": 3, "3条": 3, "三则": 3, "三": 3}

# 真正的否定/引述/假设/工具元问题保护：命中即完全走原聊天（绝不「删掉未知字符再猜」）。
_ZH_GUARD = ("不想", "不要", "别放", "别说", "别播", "不用", "取消", "停止", "暂停",
             "如果", "假如", "要是", "假设", "他说", "她说", "你说过", "故事", "预报",
             "功能", "插件", "接口", "程序", "报错")
_EN_GUARD = ("don\x27t", "do not", "if ", "maybe", "guess", "said", "should i", "story")
_ES_GUARD = ("no quiero", "si ", "quizá", "dijo", "historia")

_CACHE = {}          # url -> {"at": epoch, "text": body}
# stale_turn 保留原口径（本回合失效总计：被顶掉 / abort / 连接关闭）；discarded 按原因细分便于审计
_STATS = {"fetch": 0, "cache_hit": 0, "timeout": 0, "error": 0, "too_large": 0, "stale_turn": 0,
          "discarded": {"superseded": 0, "aborted": 0, "closed": 0, "send_failed": 0, "exception": 0}}


# ───────────────────────── 开关 / 设备与身份门禁 ─────────────────────────
def enabled():
    return (os.environ.get(ENV_SWITCH) or "").strip().lower() in ("1", "true", "yes", "on")


def source_url():
    value = (os.environ.get(ENV_URL) or "").strip()
    return value or DEFAULT_URL


def cache_ttl():
    raw = (os.environ.get(ENV_TTL) or "").strip()
    if not raw:
        return DEFAULT_TTL_S
    try:
        value = int(float(raw))
    except (TypeError, ValueError):
        return DEFAULT_TTL_S
    return max(0, min(MAX_TTL_S, value))


def _mac(conn):
    for attr in ("device_id", "mac_address"):
        value = getattr(conn, attr, None)
        if isinstance(value, str) and value.strip():
            return value.strip().lower()
    return None


def _agent(conn):
    """返回 (agent, source)。本部署 conn 无 agent_id 赋值、role_id 在 memory 调用里等于设备 MAC，
    所以 role_id == MAC 一律视为「没有 agent 标识」。"""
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
    agent, agent_source = _agent(conn)
    if agent is not None:
        return agent in AGENT_WHITELIST, agent, agent_source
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


# ───────────────────────── 中文解析 ─────────────────────────
def normalize(text, language="zh"):
    """去句末标点（含 ASR 补的问号）与西语开头 ¿¡；中文顺带清掉 ASR 常见装饰符。"""
    if not isinstance(text, str):
        return ""
    value = text.strip()
    if language == "es":
        value = value.lstrip("\u00bf\u00a1")
    value = value.rstrip("。！!；;，,？?～~")
    value = re.sub(r"\s+", "" if language == "zh" else " ", value)
    if language == "zh":
        value = value.strip("\u300c\u300d\u300e\u300f\u300a\u300b\u3008\u3009\"\x27\u201c\u201d\u2018\u2019")
    return value


def _count_value(raw):
    """数量词 → 条数；识别不了返回 None（调用方据此拒绝，绝不"看不懂就当 2 条"）。"""
    if raw is None:
        return None
    token = raw.strip().rstrip("的")
    if not token:
        return None
    # 先剥掉量词再判数字：否则 "99条" 会掉进"取末位汉字"的兜底分支，被误算成 9 条
    core = token
    for _suffix in ("条", "则"):
        if core.endswith(_suffix) and len(core) > 1:
            core = core[:-len(_suffix)]
            break
    if token in _QUANTITY_WORDS:
        value = _QUANTITY_WORDS[token]
    elif core.isdigit() and len(core) <= 5:
        value = int(core)
    else:
        digits = {"一": 1, "两": 2, "二": 2, "三": 3, "四": 4, "五": 5,
                  "六": 6, "七": 7, "八": 8, "九": 9, "十": 10}
        if core == "十":
            value = 10
        elif len(core) == 2 and core[0] == "十":
            value = 10 + digits.get(core[1], 0)
        elif len(core) == 2 and core[1] == "十":
            value = digits.get(core[0], 1) * 10
        else:
            value = digits.get(core)
        if value is None:
            return None
    if value <= 0:
        return None                      # "0条" / "-1条" 不是新闻请求，交回原聊天
    return min(MAX_COUNT, value)         # 超过 3 条按上限播报（README 已说明）


# 动词两段槽：第二段必须能覆盖与第一段同族的「播报」，且长词在前。
# 现场（2026-10-14 02:04:01 / 02:04:32，两次真实 STT「给我播报两条最新的新闻。」）：
# 第二段只有「播」，把「播报」吃成半个词，残余「报两条最新的新闻」过不了 fullmatch ⇒ 整句失配、
# 回落 LLM 兜底（容器日志同一时刻出现「大模型收到用户消息」，且 [aitoy news] 0 行）。
# 只补词形，不放宽任何判别：仍是「有限前缀 + 整体 fullmatch」，未知残余照样 None。
_ZH_VERB = r"(?:麻烦|请|帮我|帮忙|给我|来点|来条|来个|来|放|播报|播|念|读|听|看|想|要)?(?:播报|来|放|播|念|读|听|看|想|要)?(?:一?点|一?下|一?个|一?些)?"
_ZH_TAIL = r"(?:吗|么|呢|啊|吧)?"
# 前置提问块：只吃掉「今天/有什么」这类前缀，绝不把数量词吃进组里（数量词另有显式槽位）
# 2026-10-19 B2：补「这两天/这几天/最近几天」——实测 `parse_request('这两天有什么新闻吗？')`
# 原来返回 None，于是交回聊天，模型只会说「今日头条等我看看」然后没有下文（用户复现原话）。
_ZH_ASK = r"(?:(?:今天|今日|这两天|这几天|最近几天)(?:的)?)?(?:(?:最新的?|现在的?))?(?:(?:有什么|有啥|有多少|有哪些|有没有|有)(?:最新的?)?)?"
# 数量词只认「数字 + 条/则」或「数字」，数字绝不吃进前缀；找不到就是没提数量
_ZH_NUM = r"(?:[一二两三四五六七八九十]|\d{1,2})"
_ZH_CNT = _ZH_NUM + r"(?:条|则)"
# 「十」这类光杆数字只在量词出现时才认，避免把分类词前的数字误当数量
_ZH_COUNT_SLOT = _ZH_NUM + r"(?:条|则)"
# 要闻词：具名 topic 组只用于「必须出现过的关键词」门禁；分类模式里再出现时要走非捕获版本
_ZH_TOPIC_NAMED = r"(?P<topic>%s)" % _TOPIC_ALT
_ZH_TOPIC_PLAIN = r"(?:%s)" % _TOPIC_ALT
_ZH_TOPIC_OPT_PLAIN = r"(?:%s)?" % _TOPIC_ALT
# （_ZH_TAIL_OPT 已由 _ZH_TOPIC_OPT_PLAIN 取代，删除以免两份定义漂移）
# 四个模式整体预拼成常量：避免"字符串拼接 + %"混用踩到运算符优先级
# 语序也要覆盖到：中文既说「科技新闻」也说「科技新闻两条」，也说「给我两条科技新闻」
_ZH_RE_CAT_A = re.compile(r"(?P<count>%s)?%s(?P<cat>%s)%s%s" % (_ZH_COUNT_SLOT, _ZH_ASK, _CATEGORY_ALT, _ZH_TOPIC_OPT_PLAIN, _ZH_TAIL))
# 语序：分类词 -> 要闻词 -> (提问词) -> 数量词；数量在分类词后面（体育新闻两条）
_ZH_RE_CAT_B = re.compile((_ZH_TOPIC_OPT_PLAIN + r"(?P<cat>%s)" + _ZH_TOPIC_PLAIN + _ZH_ASK
                                 + r"(?P<count>%s)" + _ZH_TAIL) % (_CATEGORY_ALT, _ZH_COUNT_SLOT))
_ZH_RE_NEWS_A = re.compile(r"(?P<count>%s)?%s%s%s" % (_ZH_COUNT_SLOT, _ZH_ASK, _ZH_TOPIC_NAMED, _ZH_TAIL))
_ZH_RE_NEWS_B = re.compile(r"(?P<count>%s)%s%s" % (_ZH_COUNT_SLOT, _ZH_TOPIC_NAMED, _ZH_TAIL))

_ZH_PATTERNS = {"cat": _ZH_RE_CAT_A, "cat_suffix": _ZH_RE_CAT_B,
                "news": _ZH_RE_NEWS_A, "news_prefix": _ZH_RE_NEWS_B}

# 自检：每个模式所有组必须具名，且必须有一个名叫 count 的数量槽；
# 其余判别组（ask 前缀 / 分类词 / 要闻词 / 句尾）一律非捕获，任何一处漏写都会在这里炸掉。
# 这条断言就是当初把「数量槽 / 要闻词 / 分类词」三个组手动数错位、导致
# 「给我两条科技新闻」被当成 category=两条 的那个 bug 的守卫。
for _name, _pattern in _ZH_PATTERNS.items():
    _named = len(_pattern.groupindex)
    _unnamed = re.search("[(](?![?])", _pattern.pattern)
    # 契约：所有判别组一律具名；数量槽必须叫 count（_count_of 只按名字取，不依赖编号顺序）
    if _pattern.groups != _named or "count" not in _pattern.groupindex or _unnamed:
        raise RuntimeError("aitoy_news: pattern %s must have every group named and a named count slot;"
                           " got groups=%d named=%d groupindex=%s unnamed_at=%s"
                           % (_name, _pattern.groups, _named, _pattern.groupindex,
                              _unnamed.start() if _unnamed else None))


def _count_of(match, source_text, kind, category=None, category_word=None):
    """数量槽固定是编号组 1（模式自检保证）；看不懂（0条/十几条）一律 None，绝不"看不懂就当 2 条"。"""
    raw = match.group("count")
    value = _count_value(raw) if raw else DEFAULT_COUNT
    if value is None:
        return None
    if kind == "news":
        return {"kind": "news", "category": None, "count": value,
                "source_text": source_text, "language": "zh"}
    return {"kind": "category", "category": category, "category_word": category_word, "count": value,
            "source_text": source_text, "language": "zh"}


def _category_request(match, cleaned):
    """分类命中：拿具名 cat 组；数量词看不懂就不再匹配（绝不退回另一种解读）。"""
    word = match.group("cat") or "这个"
    return _count_of(match, cleaned, "category", _ZH_CATEGORY_WORDS.get(word, word), word)


def _zh_parse(cleaned):
    """只做「有限前缀 + 整体 fullmatch」的严格匹配；残余里有未知文字即 None（不猜）。"""
    body = re.sub(r"^" + _ZH_VERB + r"(?:一下|一点儿|一点)?", "", cleaned)

    # 1) 点名分类（源无分类数据 → 一次短说明）：数量在前（给我两条科技新闻）
    match = _ZH_RE_CAT_A.fullmatch(body)
    if match:
        return _category_request(match, cleaned)
    # 数量在后（体育新闻两条）
    match = _ZH_RE_CAT_B.fullmatch(body)
    if match:
        return _category_request(match, cleaned)

    # 2) 综合要闻：「今天有什么新闻」「有什么新闻吗」「给我两条新闻」「今天有新闻吗」
    # topic 组做门禁：必须真的出现要闻词，光一个数量词（"一条"）不算新闻请求
    match = _ZH_RE_NEWS_A.fullmatch(body)
    if match and match.group("topic"):
        return _count_of(match, cleaned, "news")
    match = _ZH_RE_NEWS_B.fullmatch(body)
    if match:
        return _count_of(match, cleaned, "news")
    # 3) 只剩一个光秃秃的数量词（"一条"）-> 不算新闻请求，交回原聊天
    # 4) 2026-10-19 B2 兜底：严格模板永远追不上口语。只要句子里真的出现了要闻词、又没被
    #    parse_request 的否定/假设 guard 挡掉，就按 DEFAULT_COUNT 播报——绝不把「新闻」
    #    交回聊天让模型空口承诺"等我看看"（这正是用户 10-18 复现到的现象）。
    if re.search(_TOPIC_ALT, cleaned):
        return {"kind": "news", "category": None, "count": DEFAULT_COUNT,
                "source_text": cleaned, "language": "zh"}
    return None


# ───────────────────────── 英/西模板（留位，本机未验收）─────────────────────────
def _en_parse(cleaned):
    lowered = cleaned.lower()
    match = re.fullmatch(r"(?:give me |read me |what(?:\x27s| is) the )?(?:today\x27s )?(?:the )?"
                         r"(?:latest |top )?(one|two|three|1|2|3)? ?news(?: today| now)?(?: please)?", lowered)
    if match:
        return {"kind": "news", "category": None, "count": _count_value(match.group(1)) or DEFAULT_COUNT,
                "source_text": cleaned, "language": "en"}
    return None


def _es_parse(cleaned):
    lowered = cleaned.lower()
    match = re.fullmatch(r"(?:dame |léeme )?(?:las |los )?(?:noticias|titulares)(?: de hoy)?"
                         r"(?: por favor)?", lowered)
    if match:
        return {"kind": "news", "category": None, "count": DEFAULT_COUNT,
                "source_text": cleaned, "language": "es"}
    return None


def parse_request(text, language="zh"):
    """命中返回 dict；不确定 / 非新闻请求 / 被保护的否定与假设一律 None（完全走原聊天）。"""
    cleaned = normalize(text, language)
    if not cleaned:
        return None
    if language == "zh":
        if any(guard in cleaned for guard in _ZH_GUARD):
            return None
        return _zh_parse(cleaned)
    if language == "en":
        lowered = cleaned.lower()
        if any(guard in lowered for guard in _EN_GUARD):
            return None
        return _en_parse(cleaned)
    if language == "es":
        lowered = cleaned.lower()
        if any(guard in lowered for guard in _ES_GUARD):
            return None
        return _es_parse(cleaned)
    return None


# ───────────────────────── 抓取（只读、单次、带 TTL 缓存）─────────────────────────
def _socket_timeout():
    """socket.timeout 在部分运行环境是 OSError 别名，这里安全取用一次。"""
    try:
        return socket.timeout
    except Exception:                                 # noqa: BLE001
        return TimeoutError


def _http_get(url, timeout_ms):
    """同步、有界：超时 <=6 秒；响应体最多读 MAX_BODY_BYTES+1 字节（用于判断是否超限）。

    本函数**只允许由 load_feed 通过 asyncio.to_thread 调用**；async 路由里不得直接调用它。
    """
    request = urllib.request.Request(url, headers={
        "User-Agent": UA,
        "Accept": "application/rss+xml, application/xml, */*",
        # 服务端若支持 gzip，响应可能偏大/偏小都不可控，显式只接受未压缩文本
        "Accept-Encoding": "identity",
    })
    with urllib.request.urlopen(request, timeout=timeout_ms / 1000.0) as response:
        # 多读 1 字节：读回 >MAX_BODY_BYTES 即说明源还在继续给数据 = 超限
        return response.read(MAX_BODY_BYTES + 1)


async def load_feed(url=None, now=None, ttl=None, fetch=None):
    """**async**：返回 (text_or_None, status)。ttl/now/fetch 可注入：自测完全离线、零网络。

    status ∈ {ok, http_error, network_error, timeout, too_large, bad_payload}
    只发 1 次请求、绝不重试；超时 <=6 秒；TTL 内命中缓存不再抓。
    阻塞的 HTTP 一律走 asyncio.to_thread：本协程 await 期间事件循环继续跑其它任务。
    """
    url = url or source_url()
    now = time.time() if now is None else float(now)
    ttl = cache_ttl() if ttl is None else max(0, int(ttl))
    entry = _CACHE.get(url)
    if entry is not None and ttl > 0 and (now - entry["at"]) < ttl:
        _STATS["cache_hit"] += 1
        return entry["text"], "ok"
    _STATS["fetch"] += 1
    caller = fetch or _http_get
    try:
        if asyncio.iscoroutinefunction(caller):
            body = await caller(url, HTTP_TIMEOUT_MS)
        else:
            body = await asyncio.to_thread(caller, url, HTTP_TIMEOUT_MS)
    except Exception as exc:                          # noqa: BLE001 —— 任何异常都只降级成一句短说明
        lowered = str(exc).lower()
        if isinstance(exc, (TimeoutError, _socket_timeout())) or "timed out" in lowered:
            _STATS["timeout"] += 1
            return None, "timeout"
        if isinstance(exc, urllib.error.HTTPError):
            _STATS["error"] += 1
            return None, "http_error"
        _STATS["error"] += 1
        return None, "network_error"
    if isinstance(body, str):
        body = body.encode("utf-8")
    if not body:
        _STATS["error"] += 1
        return None, "bad_payload"
    if len(body) > MAX_BODY_BYTES:
        # 响应体超上限：数据不完整、解析结果不可信 —— 放弃这条，不缓存、不播报内容
        _STATS["too_large"] += 1
        return None, "too_large"
    text = body.decode("utf-8", "replace")
    _CACHE[url] = {"at": now, "text": text}
    return text, "ok"


# ───────────────────────── RSS 解析（标题/摘要只用源原文）─────────────────────────
def clean_text(raw, limit=None):
    """只做去标签/实体解码/空白归一；不删字、不改写、不翻译。limit 只截断并加省略号。"""
    if raw is None:
        return ""
    value = re.sub(r"<!\[CDATA\[(.*?)\]\]>", r"\1", str(raw), flags=re.S)
    value = re.sub(r"<[^>]+>", " ", value)
    value = html.unescape(value)
    value = value.replace("\u3000", " ").replace("\xa0", " ")
    value = re.sub(r"\s+", " ", value).strip()
    if limit is not None and len(value) > limit:
        value = value[:limit].rstrip(" ，,、：:；;") + "…"
    return value


def parse_pubdate(raw):
    """RFC2822（现场格式：Wed, 14 Oct 2026 00:00:20 +0800）→ datetime；解析不了返回 None。

    返回值可能是 aware（带 +0800/GMT）也可能是 naive（源里没时区）；两种都能参与排序，
    由 _pub_epoch 统一折算，绝不因为「没有时区」就丢掉这条的序位。
    """
    if not raw:
        return None
    try:
        value = email.utils.parsedate_to_datetime(raw.strip())
        if value is not None:
            return value
    except Exception:                                 # noqa: BLE001 —— parsedate_to_datetime 对垃圾串抛
        pass                                          # ValueError/TypeError，一行都不能当日期用
    for fmt in ("%Y-%m-%dT%H:%M:%S", "%Y-%m-%d %H:%M:%S", "%Y/%m/%d %H:%M:%S"):
        try:
            return datetime.datetime.strptime(raw.strip(), fmt)
        except ValueError:
            continue
    return None


def _pub_epoch(value):
    """datetime → epoch 秒（用于排序）。naive 值按显示时区 NEWS_TZ 解释，aware 值按其自身时区。"""
    if value is None:
        return None
    if value.tzinfo is None:
        value = value.replace(tzinfo=NEWS_TZ)
    try:
        return value.timestamp()
    except (OverflowError, OSError, ValueError):      # 极端脏数据：当作没有时间戳
        return None


def _epoch_label(epoch):
    """epoch 秒 → 「X月X日」（按 NEWS_TZ 的日历日）；拿不到就返回空串（绝不编日期）。"""
    if epoch is None:
        return ""
    try:
        local = datetime.datetime.fromtimestamp(float(epoch), NEWS_TZ)
    except (OverflowError, OSError, ValueError, TypeError):
        return ""
    return "%d月%d日" % (local.month, local.day)


def parse_feed(text):
    """返回 (feed_title, items, error_or_None)。title/description 保持源原文（只做空白清理）。

    排序契约（2026-10-14 修复）：按**解析后的时间戳**倒序；无日期 / 解析失败 / 时间戳折算失败的
    条目一律排在最后（不能被当成「最新」），且它们之间保持源里出现的先后顺序（稳定）。
    """
    if not text or not str(text).strip():
        return None, [], "empty"
    try:
        root = ET.fromstring(str(text).strip())
    except ET.ParseError:
        return None, [], "parse_error"
    channel = root.find("channel")
    if channel is None:
        return None, [], "no_channel"
    feed_title = clean_text(channel.findtext("title"))
    items = []
    for index, node in enumerate(channel.findall("item")):
        title = clean_text(node.findtext("title"))
        if not title:
            continue                                  # 标题必来自源；源里没有标题就不播（绝不替它编）
        published = parse_pubdate(node.findtext("pubDate"))
        epoch = _pub_epoch(published)
        items.append({
            "title": title,
            "link": (node.findtext("link") or "").strip(),
            "description": clean_text(node.findtext("description")),
            "pubdate_raw": (node.findtext("pubDate") or "").strip(),
            "date": _epoch_label(epoch) or None,
            "ts": epoch,
            "_index": index,
        })
    # 有时间的按时间戳倒序；没时间的（ts is None）统一排最后——排序键第一项是「有没有时间戳」的
    # 标志位，所以正序即可：True(1) 恒在 False(0) 之后。旧实现用 sort(reverse=True) 配日期字符串，
    # 会把 date=None 的条目翻到最前面，正是「无日期被说成最新」的根因。
    items.sort(key=_item_sort_key)
    for item in items:
        item.pop("_index", None)
    return feed_title, items, None


def _item_sort_key(item):
    """升序键：有时间戳的在前（时间戳取负 → 最新在最先）；无时间戳的在后，保持源内顺序。"""
    epoch = item.get("ts")
    if epoch is None:
        return (1, 0.0, item.get("_index", 0), item.get("pubdate_raw") or "")
    return (0, -float(epoch), item.get("_index", 0), item.get("pubdate_raw") or "")


def pick_items(items, count):
    """按源顺序（已按时间戳倒排）取前 count 条；一律夹到 1..3。"""
    wanted = max(1, min(MAX_COUNT, count or DEFAULT_COUNT))
    return list(items)[:wanted]


def _fmt_date(item, today):
    """条目日期尽量口语：今天 / 昨天 / X月X日；无日期返回空串（绝不编日期）。

    与排序同源：日期来自解析后的时间戳（NEWS_TZ 日历日），所以「最新一条」与日期文案永远一致。
    """
    stamp = item.get("date")
    if not stamp:
        return ""
    match = re.match(r"^(\d{1,2})月(\d{1,2})日$", stamp)
    if match:
        month, day = int(match.group(1)), int(match.group(2))
    else:
        try:
            value = datetime.datetime.strptime(stamp, "%Y-%m-%d").date()
        except ValueError:
            return ""
        month, day = value.month, value.day
    if today is not None:
        delta = (today - datetime.date(today.year, month, day)).days
        if delta == 0:
            return "今天"
        if delta == 1:
            return "昨天"
    return "%d月%d日" % (month, day)


_STATUS_ANSWER = {
    "timeout": "新闻源这次超时了，稍后再问我一次吧。",
    "http_error": "新闻源这次没回应，稍后再问我一次吧。",
    "network_error": "现在连不上新闻源，稍后再问我一次吧。",
    "bad_payload": "新闻源给的数据读不出来，稍后再试。",
    "too_large": "新闻源这次的数据太大了，我没敢念，稍后再试。",
    "empty": "这会儿没拿到新闻，稍后再问我一次吧。",
}


def _source_name(feed_title):
    """来源名固定以 SOURCE_LABEL 打头（便于识别与仲裁），频道名是源里的原话，只作补充。"""
    if not feed_title:
        return SOURCE_LABEL
    if feed_title.startswith(SOURCE_LABEL):
        return feed_title
    return "%s%s" % (SOURCE_LABEL, feed_title)


def _headline(item, today=None):
    """单条 line：日期（可空）+ 标题；标题超长只做「尾部省略号」截断，不改字。"""
    title = clean_text(item.get("title"))
    if len(title) > MAX_TITLE_CHARS:
        title = title[:MAX_TITLE_CHARS].rstrip(" ，,、：:；;") + "…"
    day = _fmt_date(item, today) if today is not None else ""
    return ("%s %s" % (day, title)) if day else title


def _freshness_prefix(items):
    """没有一条是今天时，先说「最新一条是 X月X日的，不是今天的」——按新排序取真正的最新一条。"""
    if not items:
        return ""
    newest = items[0]
    if newest.get("ts") is None:
        # 最新一条根本没有可解析的时间戳：宁可不说日期，也不编一个
        return ""
    return "最新一条是%s的，不是今天的。" % _epoch_label(newest.get("ts"))


def build_answer(name, items, today=None, prefix=""):
    """按「完整条目边界」装配播报：整条整条往上加，加不下就少一条，绝不切半句。

    返回 (answer, spoken_items)。spoken_items 就是真正进了播报的条目——答案里的条数、
    result["count"] 与实际播出的条数必须来自同一个列表，不允许出现「说 2 条只念了 1 条」。
    """
    parts, spoken = [], []
    for item in items:
        parts.append(_headline(item, today))
        candidate = "%s%s，%d条要闻，%s。" % (prefix, name, len(parts), "；".join(parts))
        if len(candidate) > MAX_ANSWER_CHARS:
            parts.pop()
            break
        spoken.append(item)
    if not spoken:
        return "", []
    answer = "%s%s，%d条要闻，%s。" % (prefix, name, len(spoken), "；".join(parts))
    return answer, spoken


def format_answer(req, feed_title, items, today, status="ok"):
    """口语短句（<=150 字，与现役护栏同口径）：来源 + 日期 + 标题；绝不念 URL。

    长度必须在**这里**就守住：旧实现写 200 字再由 ReplyLimitedQueue 截到 150，会切在半句；
    现在超长的整条不播，返回值一定 <=MAX_ANSWER_CHARS。
    """
    language = (req or {}).get("language", "zh")
    if language == "en":
        return "Sorry, I can\x27t read the news right now."
    if language == "es":
        return "Lo siento, ahora no puedo leer las noticias."
    if (req or {}).get("kind") == "category":
        # 源无分类数据：一次短说明，绝不自称能查分类，也不循环追问
        return "我这儿只有综合要闻，%s分类暂时查不了。" % ((req or {}).get("category") or "这个")
    if status != "ok":
        return _STATUS_ANSWER.get(status, "这会儿没拿到新闻，稍后再问我一次吧。")
    if not items:
        return _STATUS_ANSWER["empty"]

    answer, _spoken = _format_feed(feed_title, items, today)
    return answer


# ───────────────────────── 发答案（复用现役 TTS 路径）─────────────────────────
# ─────────────────── 回合语义 v3：共享代数快照 / 复核（2026-10-14 修复②）───────────────────
# 主判据是**跨路由共享**的 conn._aitoy_lighting_generation：现役 startToChat 入口每次输入都先调用
#   invalidate_lighting_reply(conn)  →  conn._aitoy_lighting_generation += 1
# （定义见 patches/aitoy_lighting.py:287-289），而入口**不更新 sentence_id**（sentence_id 只在真正开
# 新回复时才轮换）。只比 sentence_id+abort 的旧快照，会把「新输入已到、旧回合还没发声」误判成仍然
# 有效 —— 这正是「回合失效后仍回落聊天」的根因。本模块只**读**这个共享代数，绝不新增自己的「当前
# 回合」全局计数；属性不存在时退化为 sentence_id + abort + close（日志标 gen=absent），不报错。
TURN_OK = "ok"
TURN_SUPERSEDED = "superseded"
TURN_ABORTED = "aborted"
TURN_CLOSED = "closed"
DISCARD_REASONS = (TURN_SUPERSEDED, TURN_ABORTED, TURN_CLOSED, "send_failed", "exception")


def _gen_of(conn):
    """共享回合代数；属性不存在（旧 hook / 精简桩）返回 None → 退化为 sentence_id+abort+close。"""
    value = getattr(conn, "_aitoy_lighting_generation", None)
    return None if value is None else value


def _gen_label(value):
    return "absent" if value is None else str(value)


def _stop_set(conn):
    """conn.stop_event 若存在且已 set → 连接正在收尾；取不到一律当 False（绝不上抛）。"""
    event = getattr(conn, "stop_event", None)
    if event is None:
        return False
    try:
        return bool(event.is_set())
    except Exception:
        return False


def _turn_snapshot(conn):
    """长 await 之前拍一张回合快照（纯只读，不动 conn 任何状态）。"""
    return {"gen": _gen_of(conn),
            "sentence_id": getattr(conn, "sentence_id", None),
            "abort": bool(getattr(conn, "client_abort", False)),
            "close": bool(getattr(conn, "close_after_chat", False)),
            "stop": _stop_set(conn)}


def _turn_check(conn, turn):
    """复核（每个 await 之后 / 发声前 / 发声后各一次）：ok | superseded | aborted | closed。

    superseded：共享代数变了（新输入 = 入口 invalidate_lighting_reply +1），或 sentence_id 变了；
    aborted：起点 abort=False、复核时 True —— 只认这一次 False→True 跳变；起点就是 True 属于上一轮
             遗留，**不算**这一回合失效（旧实现把 abort 塞进「快照相等」里，起点 True 会一直判相等、
             随后又被无条件清掉，本函数纠正这一点）；
    closed：close_after_chat / stop_event（连接在收尾）。
    本函数**只读**：绝不清 abort（遗留 abort 由 _normalize_stale_abort 在窗口开始处受控复位）。
    """
    gen = _gen_of(conn)
    if turn["gen"] is not None and gen != turn["gen"]:
        return TURN_SUPERSEDED
    if getattr(conn, "sentence_id", None) != turn["sentence_id"]:
        return TURN_SUPERSEDED
    if not turn["abort"] and bool(getattr(conn, "client_abort", False)):
        return TURN_ABORTED
    if bool(getattr(conn, "close_after_chat", False)) or _stop_set(conn):
        return TURN_CLOSED
    return TURN_OK


def _normalize_stale_abort(conn, turn):
    """v3.1：命中之后、任何 await 之前，把**上一轮遗留**的 client_abort 受控复位。

    为什么必须在窗口开始处做：现役 handleAbortMessage 只把 client_abort 置 True（没有递增的打断
    计数，core/connection.py 里 client_abort 只有 :117 初始化与 :1166/:1234 两处布尔读取），
    起点已 True 时，"等待期间又被打断"和"起点就是旧值"在布尔上不可区分。归一化之后，窗口内出现
    True 就一定是**这一次**的新打断（_turn_check 判 aborted）。
    归一化只在命中之后发生；未命中/未开启等早期 return 路径绝不碰 conn.client_abort。
    """
    if turn and turn.get("abort"):
        try:
            conn.client_abort = False
        except Exception:
            pass
        turn = dict(turn)
        turn["abort"] = False
    return turn


def _note_discard(reason):
    """审计计数：stale_turn 沿用原口径（回合失效总计），discarded 再按原因细分。"""
    if reason in (TURN_SUPERSEDED, TURN_ABORTED, TURN_CLOSED):
        _STATS["stale_turn"] += 1
    bucket = _STATS["discarded"]
    bucket[reason] = bucket.get(reason, 0) + 1


def _discard_turn(conn, logger, reason, phase, turn, state):
    """回合失效：整条丢弃 —— 不发 STT、不进 TTS、不写 dialogue、不动 sentence_id、不清 abort。

    返回 **True**：现役调用方是 `if await route_news(...): return`；返回 False 会把同一条旧输入再
    交给 intent / send_stt_message / conn.chat 用 LLM 答一遍（这正是修复前的缺陷）。
    """
    _note_discard(reason)
    state["discarded"] = reason
    if logger is not None:
        logger.bind(tag=TAG).info(
            "[aitoy news] turn discarded=%s phase=%s sent=False gen=%s snapshot_gen=%s sid=%s snapshot_sid=%s abort=%s snapshot_abort=%s close=%s"
            % (reason, phase, _gen_label(_gen_of(conn)), _gen_label(turn["gen"]),
               getattr(conn, "sentence_id", None), turn["sentence_id"],
               bool(getattr(conn, "client_abort", False)), turn["abort"],
               bool(getattr(conn, "close_after_chat", False))))
    return True


async def _send_answer(conn, text, answer, sentence_id, state, turn):
    """与 aitoy_local_route / aitoy_lighting 同款发送路径；state 记录副作用与结局原因。

    回合语义 v3：发声前复核一次；`await send_stt_message` 之后再复核一次 —— 这次 await 期间若被新
    回合顶掉 / abort / 连接关闭，则**不写 dialogue、不进 TTS 队列、不 store_tts_text**：旧 STT 已经发
    出去收不回来，但绝不把它变成新一轮的回答（上层照样返回 True，主链不再重复回答）。
    """
    from core.handle.sendAudioHandle import send_stt_message
    from core.providers.tts.dto.dto import TTSMessageDTO, SentenceType, ContentType
    from core.utils.dialogue import Message
    from patches.aitoy_reply_limit import install_reply_limit

    tts = getattr(conn, "tts", None)
    if tts is None:
        state["discarded"] = "send_failed"
        _note_discard("send_failed")
        return False
    verdict = _turn_check(conn, turn)                 # 发声前复核：这一回合仍有效才动 TTS
    if verdict != TURN_OK:
        state["discarded"] = verdict
        _note_discard(verdict)
        return False
    await send_stt_message(conn, text)
    state["sent"] = True                              # 之后即使异常也不能说「未处理」
    verdict = _turn_check(conn, turn)                 # 发声后复核：await 期间换回合就不再补答案
    if verdict != TURN_OK:
        state["discarded"] = verdict
        _note_discard(verdict)
        return False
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


def build_result(req, status, answer, items):
    """给 App / 日志的结构：语音只念 answer；link 只在结构里（绝不念 URL）。"""
    picked = [{"title": item.get("title"), "link": item.get("link"), "date": item.get("date"),
               "pubdate_raw": item.get("pubdate_raw"), "description": item.get("description")}
              for item in (items or [])]
    return {"kind": (req or {}).get("kind", "news"), "status": status, "answer": answer,
            "source": SOURCE_LABEL, "category": (req or {}).get("category"),
            "count": len(picked), "items": picked, "url": source_url()}


def _reset_for_test():
    """自测辅助：清空缓存与计数（运行时不需要）。"""
    _CACHE.clear()
    for key, value in _STATS.items():
        if isinstance(value, dict):          # discarded 是按原因分桶的 dict（v3 新增）
            for inner in value:
                value[inner] = 0
        else:
            _STATS[key] = 0


async def route_news(conn, text, now=None, fetch=None):
    """命中即接管：**只要 parse 出命中，无论后续结局一律返回 True**。

    正常播报 / 失败播报 / 被新回合淘汰 / abort / 连接关闭 / 发送失败 / 异常 —— 全部 True（见 README
    「回合语义 v3 与返回值语义」）；只有未命中 / 未开启 / 非目标设备 / 未授权 / 语言不支持才返回 False。
    现役调用方是 `if await route_news(...): return`：返回 False = 把这条输入交回原聊天，会让
    intent / send_stt_message / conn.chat 用 LLM 再答一遍 —— 这正是修复前的缺陷。
    """
    state = {"sent": False, "discarded": None}
    logger = getattr(conn, "logger", None)
    parsed = False                            # parse 出命中后置 True：从此一律返回 True
    try:
        if not enabled():
            return False
        mac = (_mac(conn) or "").strip().lower()
        allow = target_macs()
        if mac not in allow:
            # 2026-10-19：以前这条分支静默 return False，换板后新闻链路"凭空消失"且无日志。
            if logger is not None:
                logger.bind(tag=TAG).info(
                    "[aitoy news] skip mac=%s allow=%s" % (mac or "-", ",".join(allow))
                )
            return False
        allowed, agent, agent_source = _agent_allowed(conn)
        if not allowed:
            if logger is not None:
                logger.bind(tag=TAG).warning("[aitoy news] agent not authorized (source=%s)" % agent_source)
            return False
        language = _language(conn)
        req = parse_request(text, language)
        if req is None:
            return False
        if language != "zh":
            if logger is not None:
                logger.bind(tag=TAG).info("[aitoy news] lang=%s template not verified; skip" % language)
            return False
        parsed = True                         # ← 命中：从这里到函数返回，任何结局都是 True

        now_epoch = float(now) if now is not None else time.time()
        # 时区显式固定（Asia/Shanghai），不看设备本地 TZ：设备无论如何都播同一个日历日
        today = datetime.datetime.fromtimestamp(now_epoch, NEWS_TZ).date()
        # 抓取前的回合快照（共享 gen + sentence_id + abort + close）：fetch 是 await 点，返回后要复核
        turn = _turn_snapshot(conn)
        # v3.1：命中之后、任何 await 之前，把上一轮遗留的 abort 受控复位（起点归一化）。
        # 之后窗口内出现 abort 就一定是这一次的新打断 —— 起点 True 时布尔比较本来分不出这点。
        turn = _normalize_stale_abort(conn, turn)
        feed_title, items, status = None, [], "ok"

        if req["kind"] == "category":
            # 源无分类数据：一次短说明，不抓取、不循环追问
            status = "category_unsupported"
            result = build_result(req, status, format_answer(req, None, [], today, status), [])
        else:
            feed_text, status = await load_feed(now=now_epoch, fetch=fetch)
            verdict = _turn_check(conn, turn)     # await 之后复核：已被顶掉/abort/关闭就整条丢弃
            if verdict != TURN_OK:
                return _discard_turn(conn, logger, verdict, "after_fetch", turn, state)
            if feed_text is not None:
                feed_title, feed_items, parse_error = parse_feed(feed_text)
                if parse_error is not None:
                    status, items = "bad_payload", []
                elif not feed_items:
                    status, items = "empty", []
                else:
                    items = pick_items(feed_items, req.get("count"))
            if status == "ok" and items:
                answer, spoken = _format_feed(feed_title, items, today)
                if not spoken:
                    status = "empty"
                    result = build_result(req, status, format_answer(req, None, [], today, status), [])
                else:
                    result = build_result(req, "ok", answer, spoken)
            else:
                if status == "ok":
                    status = "empty"
                result = build_result(req, status, format_answer(req, None, [], today, status), [])

        answer = result["answer"]
        if not answer:
            # 命中却没有答案（内部异常态）：仍然不回落聊天 —— 回落 = 让主链用 LLM 再答一遍
            if logger is not None:
                logger.bind(tag=TAG).warning("[aitoy news] hit but empty answer; handled, no fallback")
            return True

        # 发 STT 前复核一次：发出去就再也收不回来了
        verdict = _turn_check(conn, turn)
        if verdict != TURN_OK:
            return _discard_turn(conn, logger, verdict, "before_send", turn, state)

        # v3.1：原先这里"清 abort 之后"的那次复核点已删除 —— 清 abort 上移为窗口开始处的起点
        # 归一化（_normalize_stale_abort），此处不再改 conn 状态，因此没有新的竞态点；
        # 上面 before_send 那次复核仍然保留。

        sentence_id = uuid.uuid4().hex
        conn.sentence_id = sentence_id                    # 自己开新回复，才轮换 sentence_id
        send_turn = _turn_snapshot(conn)                  # 发声阶段快照（sid 已换）
        # v3.1：发起时 abort 基线必须是 False（窗口开始处已归一化）；若此刻已是 True，说明刚好又
        # 被打断（正是"起点 True → 等待期间再次 abort"的现场），直接丢弃，不进发送窗口。
        if send_turn["abort"]:
            return _discard_turn(conn, logger, TURN_ABORTED, "send_snapshot", send_turn, state)
        sent = await _send_answer(conn, text, answer, sentence_id, state, send_turn)
        if logger is not None:
            logger.bind(tag=TAG).info("[aitoy news] status=%s agent=%s count=%s chars=%s answer=%s sent=%s discarded=%s gen=%s meta=%s" % (
                status, agent, result.get("count"), len(answer), answer, sent,
                state["discarded"] or "null", _gen_label(turn["gen"]),
                {"items": [i["title"] for i in result["items"]], "url": result["url"],
                 "fetch": _STATS["fetch"], "cache_hit": _STATS["cache_hit"],
                 "timeout": _STATS["timeout"], "error": _STATS["error"],
                 "too_large": _STATS["too_large"], "stale_turn": _STATS["stale_turn"],
                 "discarded": dict(_STATS["discarded"])}))
        return True
    except Exception as exc:
        if state["discarded"] is None:
            state["discarded"] = "exception"
            _note_discard("exception")
        if logger is not None:
            logger.bind(tag=TAG).warning("[aitoy news] failed parsed=%s sent=%s discarded=%s: %s: %s" % (
                parsed, state["sent"], state["discarded"], type(exc).__name__, exc))
        # 已经 parse 出命中（或已经发过 STT/历史/TTS）：一律当作「已处理」，
        # 否则主链会再答一次、历史重复 —— 这正是修复前「失效后仍回落聊天」的根因
        return True if parsed else bool(state["sent"])


def _format_feed(feed_title, items, today):
    """(answer, 真正播出的条目)：answer 与 result["count"] 来自同一来源，条数不会自相矛盾。"""
    name = _source_name(feed_title)
    with_today = any(_fmt_date(item, today) == "今天" for item in items[:MAX_COUNT])
    prefix = "" if with_today else _freshness_prefix(items)
    answer, spoken = build_answer(name, list(items)[:MAX_COUNT], today, prefix)
    if not spoken:
        return _STATUS_ANSWER["empty"], []
    return answer[:MAX_ANSWER_CHARS], spoken
