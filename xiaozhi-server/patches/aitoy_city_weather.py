# -*- coding: utf-8 -*-
"""aitoy_city_weather v1 —— 指定城市天气的定向本地问答（默认关闭；候选，未部署）。

为什么需要（2026-10-13 实测根因，只读取证）：
    现役默认位置来自 conn.client_ip：core/utils/prompt_manager.py:144 _get_location_info
    → core/utils/util.py:76 get_ip_info（whois.pconline.com.cn）→ 本设备解析出「江门」；
    prompt_manager.py:232 把**江门未来 7 天**写进 system prompt，而 get_weather 的工具描述
    又写着「用户未指明其他城市时绝对不要调用此工具」。
    实测（串口 zh-local-tools-first-live.log / session aca4adeb-d50c-4f34-9cba-630caca7ed2e）：
    用户问「广州最近几天天气大概怎么样」，模型只重复「我去查」，全程**0 次**真实工具调用，
    最后复用江门数据编答案（容器日志无任何 get_weather 记录）。

本模块的做法（不改现役任何机制）：
    * 只在 nointent 链路最前面做**定向识别**：明确说了天气 + 明确说了城市（或明确问本地天气）
      才命中；未命中完全走原聊天。
    * 命中后调用**现役同一个、已被 v10 注入凭据的 get_weather 函数**
      （plugins_func.functions.get_weather.get_weather；候选不改它、不改凭据存放、
      不改默认天气机制、不加每轮 prompt 注入），显式传 location=<城市>，城市与周期是结构化参数。
    * 回答只用工具报告解析出的内容（城市 / 观测或预报日期 / 来源），不改写成模型常识；
      查不到时绝不复用别的城市的数据。
    * 自带 900 秒按城市缓存 + 8 秒超时；失败/超时只播一句短说明且**绝不**回落给模型再答一遍
      （v3：只要 parse 出命中就返回 True，见下面的"返回值语义"）。

范围与边界（诚实口径）：
    * 首版只支持**已验证城市**（默认 广州/江门/北京/上海，可用 AITOY_CITY_WEATHER_CITIES 覆盖）；
      点名其它城市 → 如实播一句能力缺口，不猜、不编。
    * 只吃现役报告里的「当前 + 未来 7 天」；要 7 天以后 → 如实说明查不到。
    * 「实时」不等于「未来三天」：本模块按报告里**实际存在的**日期回答，缺哪一天就说查不到。
    * 中文先验收；英/西语接口留位（直接返回 None，走原聊天）。
    * 默认关闭：AITOY_CITY_WEATHER=1 才启用；单板 MAC + agent fail-closed 白名单。

v2 修订（2026-10-14，三处用户点名的真实缺陷；行为对照见 FIXES_20261014.md）：
    1) 回合有效性：网络查询**前**拍回合快照，await 返回后复核；用户已打断（client_abort）、连接收尾
       （close_after_chat / stop_event）或已进入新回合时**丢弃旧结果**——不覆盖 conn.sentence_id、
       不写 dialogue、不进 TTS 队列、不发声、不写天气上下文。判据自 v3 起见下（共享世代）。
    2) 跨午夜缓存：缓存条目天亮后不再当"今天的报告"用——用**查询当日**重新定日期
       （先丢弃早于查询当日的预报日，再做"今天/明天/后天"与 days[:n] 的选择），
       跨日命中的缓存也不再把缓存时的实况摘要（"今晚晴/明天…"）说成今天，只播可核验的当日预报。
    3) 城市匹配：显式规范化（去空白 / 全角转半角 / 剥行政区后缀）后**逐个相等**比较，
       禁止双向子串（"广州" 与 "广州塔"/"广州东" 不再互相命中）；命中不了就走既有"查不到"路径。

v3 修订（2026-10-14，Codex 短审必修项；行为对照见 ROUND2_FIXES_20261014.md）：
    1) 回合判据换成**共享世代**：v2 用自己的模块级计数（_TT），主链换回合时它不动 ⇒ 旧结果仍被
       当成当前回合播出去（Codex 判定的"回合失效后仍回落聊天"）。现只读 conn 上**共享**的
       _aitoy_lighting_generation（startToChat 入口每次输入无条件 +1；同款判据见 aitoy_lighting._current）；
       属性不存在时退化为 sentence_id + client_abort + close_after_chat，日志标 gen=absent。
    2) 返回值语义：**只要 parse 出命中就一律返回 True**（不论后来是播报成功、被淘汰、abort、
       关连接、发送失败还是异常）。False 只留给"没认领这条输入"：开关关 / 非目标 MAC / 未授权 /
       语言不支持 / 未命中。理由：调用方是 `if await route(...): return`，返回 False 会把这条
       输入还给 intent / send_stt_message / conn.chat 再答一遍。结局只体现在日志的
       sent=<bool> 与 discarded=<superseded|aborted|closed|send_failed|exception|null>。
    3) abort 只在"确认回合有效、真正发声之前"清（与主链 receiveAudioHandle.py:162 同款），
       清完必须再复核一次；等待期间一律不清。STT 的 await 之后也要复核，不为失效回合写
       dialogue / TTS / store_tts_text。

v3.1 修订（2026-10-14，Codex 追加边界）：
    起点 client_abort 已经为 True 时，单靠布尔比较**分不清**"上一轮遗留"和"等待期间又被打断"：
    现役 core/handle/abortHandle.py 只把 client_abort 置 True（没有递增的打断计数），
    core/connection.py 里 client_abort 也只有 :117 初始化与 :1166/:1234 两处布尔读取。
    因此：命中之后、**任何 await 之前**做一次"起点归一化"（_normalize_stale_abort）——把上一轮
    遗留的 abort 受控复位（与主链 :162 同款语义），窗口内一律不再清。这样窗口里的任何
    False→True 都是**这一次**的新打断。发声窗口（send_stt_message）另拍一次快照，若发起时
    abort 已是 True（说明刚好又被打断）就直接丢弃，不进发送。
"""
import asyncio
import os
import re
import time
import uuid

ENV_SWITCH = "AITOY_CITY_WEATHER"
ENV_AGENT = "AITOY_CITY_WEATHER_AGENT"
ENV_CITIES = "AITOY_CITY_WEATHER_CITIES"

ENV_TARGET_MACS = "AITOY_TARGET_MACS"
# 旧测试板 MAC：env 缺失时**唯一**的回退值（绝不 fail-open 放行任意设备）
TARGET_MAC = "d0:cf:13:31:63:d4"
DEFAULT_TARGET_MACS = ("d0:cf:13:31:63:d4",)


def target_macs():
    """目标板 MAC 白名单，来自 AITOY_TARGET_MACS（逗号分隔，小写比较）。

    2026-10-19：以前只硬编码一个 MAC，换板后天气在这里 return False 且不写日志。
    env 缺失时只回退旧测试板 MAC；拦截分支会打 `skip mac=` 一行。
    """
    raw = (os.environ.get(ENV_TARGET_MACS) or "").strip()
    items = tuple(x.strip().lower() for x in raw.split(",") if x.strip())
    return items or DEFAULT_TARGET_MACS

AGENT_WHITELIST = ("ag_rabbit_r26_zh", "ag_rabbit_r26_en", "ag_rabbit_r26_es")
DEFAULT_CITIES = ("广州", "江门", "北京", "上海")
SOURCE_NAME = "和风天气"
MAX_ANSWER_CHARS = 150
FETCH_TIMEOUT = 8.0
CACHE_TTL = 900.0
CTX_TTL = 240.0
MAX_FORECAST_DAYS = 7
_NOW = None          # 测试可注入固定时间；None = 真实时间
_NOW_FN = None       # 测试可在运行中切换的时间源（callable -> epoch 秒）；优先于 _NOW
# 回合世代用**共享**的 conn._aitoy_lighting_generation（patches/aitoy_lighting.py:287-289
# invalidate_lighting_reply(conn) 在 startToChat 入口对每次输入无条件 +1；同款判据见该模块
# 的 _current()）。v3 修 1：本模块**不再**持有自己的回合计数——v2 的模块级 _TT 只看得到本模块
# 自己的调用，主链换回合（用户插话 / 换话题）时它不动，旧结果照样被播出去。
# 属性不存在时退化为 sentence_id + client_abort + close_after_chat，日志标 gen=absent。
GEN_ATTR = "_aitoy_lighting_generation"


def _now():
    if _NOW_FN is not None:
        value = _NOW_FN() if callable(_NOW_FN) else _NOW_FN
        return float(value)
    return time.time() if _NOW is None else float(_NOW)


# ───────────────────────── 开关 / 身份（照抄 route v2 的 fail-closed 模式）─────────────────────────
def enabled():
    return (os.environ.get(ENV_SWITCH) or "").strip().lower() in ("1", "true", "yes", "on")


def cities():
    raw = (os.environ.get(ENV_CITIES) or "").strip()
    if not raw:
        return list(DEFAULT_CITIES)
    out = [c.strip() for c in re.split(r"[,，、\s]+", raw) if c.strip()]
    return out or list(DEFAULT_CITIES)


def _mac(conn):
    for attr in ("device_id", "mac_address"):
        value = getattr(conn, attr, None)
        if isinstance(value, str) and value.strip():
            return value.strip().lower()
    return None


def _agent(conn):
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


# ───────────────────────── 文本规范化与句式 ─────────────────────────
_WEATHER_RE = re.compile(r"(?:天气|气温|温度|下雨|下雪|雨吗|雪吗|几度|多少度)")
_RAIN_RE = re.compile(r"(?:下雨|下雪|有雨|有雪|雨天|雨吗|雪吗)")
_QUERY_HINT_RE = re.compile(
    r"(?:怎么样|怎样|如何|咋样|好不好|多少度|几度|会不会|有没有|下不下|查一下|查查|"
    r"看一下|看看|说说|说一下|告诉我|吗|呢|呀|么)"
)
# 拒绝：否定 / 引述 / 假设 / 转述（一律不劫持）
_REFUSE_RE = re.compile(
    r"(?:如果|假如|要是|假设|听说|据说|新闻里|故事里|他问|她问|问我|你说(?!说)|"
    r"你觉得|不想知道|不用查|别查|别问|我猜|猜猜)"
)
_LOCAL_WORDS = ("这里", "这儿", "本地", "本市", "我这边", "这边", "当地", "咱们这", "我们这")
# 修复③：既没点名城市、也没说「本地」的**裸雨问**（「会下雨吗」「外面下雨了吗」「下不下雨」）。
# 整句锚定：只有整句就是一句雨问才接；「下雨天听什么歌」这类带别的内容一律不接。
_BARE_RAIN_RE = re.compile(
    r"^(?:外面|外边|外边儿|街上|阳台|这儿|这里|这|那)?"
    r"(?:会不会|下不下|下没下|会|要|有|可能)?"
    r"(?:下雨|下雪|雨|雪)(?:了吗|了么|没有|了|过|吗|呢|呀|么|嘛)?$"
)
_STOP_TOKENS = ("今天", "明天", "后天", "今日", "明日", "后日", "最近", "未来", "接下来", "这几", "几天", "现在", "当前",
                "外面", "这里", "本地", "咱们", "一个", "什么", "怎么", "多少")
_CN_NUM = {"一": 1, "两": 2, "二": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7}
_CN_DIGIT = {1: "一", 2: "两", 3: "三", 4: "四", 5: "五", 6: "六", 7: "七"}
# 名词短语里的时间/天数片段：「广州后天气温」「广州最近三天天气」「广州15天天气」
_PERIOD_FRAG = (r"(?:(?:今天|明天|后天|今日|明日|后日|最近|未来|接下来|这)"
                r"(?:(?:[一两二三四五六七]|\d{1,2})天|几天)?"
                r"|(?:[一两二三四五六七]|\d{1,2})天|几天)?")


def _normalize(text):
    if not isinstance(text, str):
        return ""
    value = text.strip()
    value = value.strip("。！!？?，,、；;：: ")
    value = re.sub(r"\s+", "", value)
    return value


def _city_alt():
    return "|".join(re.escape(c) for c in sorted(cities(), key=len, reverse=True))


# ── 城市名规范化（修 3：显式规范化后整体相等；禁止双向子串）──
_ADMIN_SUFFIXES = ("特别行政区", "自治区", "自治州", "自治县", "地区", "省", "市", "区", "县", "旗", "盟")
_ADMIN_RE = re.compile(r"(?:%s)+$" % "|".join(_ADMIN_SUFFIXES))
# 已知城市名之后允许出现的「不是地名」的词头；否则（如「广州塔」「广州东」）判为未支持地名，
# 绝不退化成「广州的天气」。含时间词与天气/问法词，保持原有「广州最近三天天气」这类句式不变。
_CITY_BOUNDARY_RE = re.compile(
    r"^(?:的|之|这儿|这里|那边|本地|最近|未来|接下来|后面|之后|今天|明天|后天|今日|明日|后日|"
    r"这几天|几天|这|天气|气温|温度|下雨|下雪|雨|雪|会|要|有|下|刮|"
    r"[一两二三四五六七八九十\d]|[,，、；;:：.!！?？~～\-—]|$)"
)
_UNSUPPORTED_LEAD_RE = re.compile(
    r"^([\u4e00-\u9fa5]{2,6}?)(?=最近|未来|接下来|这几天|几天|今天|明天|后天|今日|明日|后日|会|要|有|"
    r"下|的?天气|的?气温|的?温度|$)"
)


def _fold(s):
    """空白 / 全角 / 大小写归一（全角 ASCII 0xFF01-0xFF5E 映射回半角）。"""
    if not isinstance(s, str):
        return ""
    out = []
    for ch in s:
        code = ord(ch)
        if 0xFF01 <= code <= 0xFF5E:
            out.append(chr(code - 0xFEE0))
        elif code == 0x3000:
            out.append(" ")
        else:
            out.append(ch)
    return re.sub(r"\s+", "", "".join(out)).strip().lower()


def _city_forms(name):
    """规范化 + 逐级剥行政区后缀；返回非空形式的集合（含原形）。"""
    base = _fold(name)
    forms = []
    cur = base
    while cur:
        if cur not in forms:
            forms.append(cur)
        stripped = _ADMIN_RE.sub("", cur)
        if stripped == cur or not stripped:
            break
        cur = stripped
    return forms


def _city_core(name):
    """「广州市」→「广州」；「北京市朝阳区」→「北京」。"""
    forms = _city_forms(name)
    return forms[-1] if forms else ""


def _city_matches(requested, reported):
    """修 3：显式规范化后逐个相等；**不做双向子串**。
    「广州市」==「广州」为真；「广州」与「广州塔」/「广州东」互相为假。
    另放行「报告名 = 请求城市 + 纯行政区后缀串」（地级市拿回自己的区/县）。"""
    if not requested:
        return True                              # 本地查询：报告里是哪个城市就用哪个
    a_forms, b_forms = _city_forms(requested), _city_forms(reported)
    if not a_forms or not b_forms:
        return False
    a_core, b_core = a_forms[-1], b_forms[-1]
    for a in a_forms:
        if a in b_forms:
            return True
    if b_core and a_core and b_core != a_core and b_core.startswith(a_core):
        if _ADMIN_RE.fullmatch(b_core[len(a_core):] or ""):
            return True
    return False


def _find_known_city(text):
    """返回 (城市名, 索引) —— 最长优先，且城市名之后必须是合法边界（不是地名尾字）。"""
    best = None
    for name in sorted(cities(), key=len, reverse=True):
        idx = text.find(name)
        if idx < 0:
            continue
        tail = text[idx + len(name):]
        if tail and not _CITY_BOUNDARY_RE.match(tail):
            continue                             # 「广州塔」「广州东」→ 不是「广州」
        if best is None or idx < best[1] or (idx == best[1] and len(name) > len(best[0])):
            best = (name, idx)
    return best


def _find_unknown_place(text):
    """白名单外、但明显在问某地天气的地名（「深圳」「广州塔」「广州东」）。

    修复③：整段本身带天气词、或整句就是一句裸雨问的不算地名——「会下雨吗」曾被当成
    地名「会下雨吗」、「会不会下雨」被当成「会不」，于是回「只查得到广州、江门、北京、
    上海」的城市表，而不是本地三天雨情。
    """
    if _BARE_RAIN_RE.match(text):
        return None
    lead = _UNSUPPORTED_LEAD_RE.match(text)
    if lead:
        token = lead.group(1)
        if (token not in _STOP_TOKENS and not _RAIN_RE.match(token)
                and not _WEATHER_RE.search(token)):
            return token
    return None


def _find_city(text):
    """返回 (已知城市 or None, 疑似但未支持的地名 or None)。

    修 3：已知城市必须整体命中（规范化后相等）；子串命中一律不算，
    命中的是子串时按「未支持地名」处理，走既有「查不到」路径。
    """
    hit = _find_known_city(text)
    if hit is not None:
        return hit[0], None
    return None, _find_unknown_place(text)


def _period(text):
    """返回 (period, days, defaulted)。period ∈ current|today|tomorrow|day2|days。

    修复③（2026-10-14）：明确的单日与明确的多日窗口**都优先于**「泛问下雨默认三天」。
    板侧真句「广州明天会下雨吗？」曾因 _RAIN_RE 先命中而回三天（答非所问）；
    只有完全没指定日期/窗口的泛问下雨（「会下雨吗」）才默认三天。
    """
    if re.search(r"(?:最近|未来|接下来|这)?几天", text):
        return "days", 3, True
    m = re.search(r"(?:最近|未来|接下来|后面|之后)?\s*(?:([一两二三四五六七])|(\d{1,2}))\s*天", text)
    if m:
        if m.group(1):
            return "days", _CN_NUM.get(m.group(1), 3), False
        return "days", int(m.group(2)), False
    if "后天" in text or "后日" in text:
        return "day2", None, False                   # 明确单日（修复③：先于下雨默认）
    if "明天" in text or "明日" in text:
        return "tomorrow", None, False
    if "今天" in text or "今日" in text:
        return "today", None, False
    if _RAIN_RE.search(text):
        return "days", 3, True                       # 没指定日期/窗口的泛问下雨，才默认三天
    return "current", None, False


def _match_correction(text):
    """天气上下文内的纠正 / 追问（只在 TTL 内、且前一轮确实是天气查询时调用）。"""
    alt = _city_alt()
    m = re.fullmatch(
        r"(?:我(?:问|说)的是|我想问|我要问|我说的是)?(%s)(?:市)?(?:的)?(?:天气|气温|温度)?(?:呢|呀)?" % alt,
        text,
    )
    if m:
        return ("city", m.group(1))
    m = re.fullmatch(r"我(?:问|说)的是(.{2,6})", text)
    if m:
        return ("unknown_city", m.group(1))
    if re.fullmatch(r"(?:查到了吗|查到了没|查到没有|查到没|查到了没有|结果呢|怎么说|怎么还没查|"
                    r"你查了吗|查好了吗|到底怎么样)", text):
        return ("followup", None)
    return None


# ───────────────────────── 英语（2026-10-21 补齐）─────────────────────────
# 背景：此前 `language != "zh"` 直接 return None，英文问天气会落到大模型，
# 得到「I can't peek outside」这类无意义回答（展会现场实测）。
# 做法：英文只做**意图 + 城市 + 时间窗 + 雨雪**四项识别，取数与缓存完全复用中文链路；
#       答案用英文模板输出，天气词走 zh→en 映射。
_EN_CITIES = {
    "guangzhou": "广州", "shenzhen": "深圳", "beijing": "北京", "shanghai": "上海",
    "hangzhou": "杭州", "chengdu": "成都", "chongqing": "重庆", "wuhan": "武汉",
    "xian": "西安", "xi'an": "西安", "nanjing": "南京", "suzhou": "苏州",
    "tianjin": "天津", "qingdao": "青岛", "xiamen": "厦门", "changsha": "长沙",
    "kunming": "昆明", "harbin": "哈尔滨", "shenyang": "沈阳", "dalian": "大连",
    "foshan": "佛山", "dongguan": "东莞", "zhuhai": "珠海", "jiangmen": "江门",
    "zhengzhou": "郑州", "jinan": "济南", "hefei": "合肥", "fuzhou": "福州",
    "nanchang": "南昌", "guiyang": "贵阳", "nanning": "南宁", "haikou": "海口",
    "sanya": "三亚", "urumqi": "乌鲁木齐", "lhasa": "拉萨", "taiyuan": "太原",
    "shijiazhuang": "石家庄", "changchun": "长春", "lanzhou": "兰州", "xining": "西宁",
}
_EN_CITY_LABEL = {v: k.title() for k, v in _EN_CITIES.items()}
_EN_W = {
    "晴": "sunny", "多云": "partly cloudy", "阴": "overcast",
    "小雨": "light rain", "中雨": "moderate rain", "大雨": "heavy rain",
    "暴雨": "heavy rain", "雷阵雨": "thunderstorms", "阵雨": "showers",
    "小雪": "light snow", "中雪": "moderate snow", "大雪": "heavy snow",
    "雾": "foggy", "霾": "hazy", "扬沙": "dusty", "浮尘": "dusty",
    "冰雹": "hail", "雨夹雪": "sleet", "冻雨": "freezing rain",
    "大风": "very windy", "风": "windy",
}
_EN_MON = {"01": "Jan", "02": "Feb", "03": "Mar", "04": "Apr", "05": "May", "06": "Jun",
           "07": "Jul", "08": "Aug", "09": "Sep", "10": "Oct", "11": "Nov", "12": "Dec"}
_EN_REFUSE = re.compile(r"\b(?:if|what did|he asked|she asked|news|story|movie|joke|song|poem|game)\b")
_EN_INTENT = re.compile(r"\b(?:weather|forecast|temperature|raining|rain|snow|snowing|"
                        r"hot|cold|warm|chilly|degrees|umbrella|humid|windy)\b")
_EN_RAIN = re.compile(r"\b(?:rain|raining|umbrella|snow|snowing)\b")
_EN_TOMORROW = re.compile(r"\btomorrow\b")
_EN_DAYS = re.compile(r"\b(?:next|coming|following)\s+(\d{1,2}|two|three|four|five|six|seven)\s+days?\b")
_EN_WEEK = re.compile(r"\b(?:this|next)\s+week\b")
_EN_NUM = {"two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7}


def _en_word(w):
    """中文天气词 → 英文（取最长匹配，'雷阵雨' 不会被 '阵雨' 抢先）。"""
    w = (w or "").strip()
    if not w:
        return "unsettled"
    for key in sorted(_EN_W, key=len, reverse=True):
        if key in w:
            return _EN_W[key]
    return "unsettled"


def _en_md(iso):
    try:
        _, m, d = str(iso).split("-")
        return "%s %d" % (_EN_MON.get(m, m), int(d))
    except Exception:
        return str(iso)


def _parse_en(text, conn):
    low = (text or "").lower().strip()
    if not low:
        return None
    if _EN_REFUSE.search(low):
        return None
    if not _EN_INTENT.search(low):
        return None

    city = None
    city_en = None
    for alias in sorted(_EN_CITIES, key=len, reverse=True):
        if re.search(r"\b%s\b" % re.escape(alias), low):
            city = _EN_CITIES[alias]
            city_en = alias.title()
            break
    unknown = None
    if city is None:
        m = re.search(r"\bin\s+([a-z][a-z .'\-]{1,28})", low)
        if m:
            cand = m.group(1).strip(" .")
            if cand and cand not in ("the", "my", "your", "this", "china", "town", "city"):
                unknown = cand.title()
                city = unknown
                city_en = unknown

    period, days_n = "current", None
    if _EN_TOMORROW.search(low):
        period = "tomorrow"
    m = _EN_DAYS.search(low)
    if m:
        period = "days"
        token = m.group(1)
        days_n = int(token) if token.isdigit() else _EN_NUM.get(token, 3)
    elif _EN_WEEK.search(low):
        period, days_n = "days", 3

    defaulted = False
    if city is None:
        city = cities()[0]
        city_en = _EN_CITY_LABEL.get(city, city)
        defaulted = True

    return {"city": city, "city_en": city_en, "period": period, "days": days_n,
            "rain": bool(_EN_RAIN.search(low)), "unsupported": False,
            "unknown_city": unknown, "defaulted": defaulted,
            "source_text": text, "lang": "en"}


def _format_en(req, result):
    city = req.get("city_en") or req.get("unknown_city") or req.get("city") or "here"
    if not isinstance(result, dict) or not result.get("ok"):
        return "I couldn't find the weather for %s right now. Ask me again in a moment." % city
    days = result.get("days") or []
    now_ts = float(result.get("query_ts") or _now())
    period = req.get("period") or "current"

    if period == "days":
        n = int(req.get("days") or 3)
        picked = _days_on_or_after(days, _today_iso(now_ts))[:n]
        if not picked:
            return "I couldn't find the forecast for %s right now." % city
        if req.get("rain"):
            rainy = [d for d in picked if _is_rainy(d)]
            if rainy:
                return "Yes — rain is expected in %s on %s." % (
                    city, ", ".join(_en_md(d["date"]) for d in rainy))
            return "No rain expected in %s over the next %d days." % (city, len(picked))
        parts = ["%s %s, %d to %d" % (_en_md(d["date"]), _en_word(d["weather"]), d["low"], d["high"])
                 for d in picked]
        return "%s forecast: %s degrees Celsius." % (city, "; ".join(parts))

    if period == "tomorrow":
        target = time.strftime("%Y-%m-%d", time.localtime(now_ts + 86400))
        day = next((d for d in days if d.get("date") == target), None)
        if day is None:
            return "I only see seven days ahead, so I can't tell you tomorrow in %s." % city
        return "Tomorrow in %s: %s, %d to %d degrees Celsius." % (
            city, _en_word(day["weather"]), day["low"], day["high"])

    today = next((d for d in days if d.get("date") == _today_iso(now_ts)), None)
    if today is None:
        return "I couldn't read the report for %s." % city
    return "Right now in %s it's %s, %d to %d degrees Celsius today." % (
        city, _en_word(today["weather"]), today["low"], today["high"])


def parse_weather_request(conn, text, language="zh"):
    """命中返回请求 dict；否则 None（调用方继续原聊天）。"""
    if language == "en":
        return _parse_en(text, conn)
    if language != "zh":
        return None                      # 西语接口留位
    body = _normalize(text)
    if not body:
        return None

    # 1) 天气上下文内的纠正与追问（先于拒绝规则，避免「我问的是广州」被引述规则误杀）
    ctx = _get_ctx(conn)
    if ctx and (_now() - float(ctx.get("ts") or 0)) <= CTX_TTL:
        got = _match_correction(body)
        if got is not None:
            kind, value = got
            if kind == "city":
                prev_period = ctx.get("period") or "current"
                prev_days = ctx.get("days")
                return {"city": value, "period": prev_period, "days": prev_days,
                        "rain": bool(ctx.get("rain")), "unsupported": False,
                        "correction": True, "source_text": text}
            if kind == "unknown_city":
                return {"city": value, "period": ctx.get("period") or "current",
                        "days": ctx.get("days"), "rain": bool(ctx.get("rain")),
                        "unsupported": True, "correction": True, "source_text": text}
            if kind == "followup":
                return {"city": ctx.get("city"), "period": ctx.get("period") or "current",
                        "days": ctx.get("days"), "rain": bool(ctx.get("rain")),
                        "unsupported": False, "followup": True, "source_text": text}

    # 2) 拒绝：否定 / 引述 / 假设 / 转述
    if _REFUSE_RE.search(body):
        return None
    if re.search(r"不(?:会)?(?:下雨|下雪)", body) and not re.search(r"会不会|下不下", body):
        return None

    # 3) 必须是天气意图
    if not _WEATHER_RE.search(body):
        return None
    city, unknown_city = _find_city(body)
    if city is None and unknown_city is None and not any(w in body for w in _LOCAL_WORDS):
        # 既没点名城市、也没说本地 → 只有「今天会不会下雨」「会下雨吗」这类本地问句才接
        if not re.match(r"^(?:今天|明天|后天|今日|明日|后日|最近|未来|接下来|这几天|这几天里)", body) \
                and not _BARE_RAIN_RE.match(body):
            return None
    bare = bool(re.fullmatch(
        r"(?:%s)?(?:市)?(?:的)?%s(?:的)?(?:天气|气温|温度)(?:怎么样|如何|咋样)?" % (_city_alt(), _PERIOD_FRAG),
        body,
    ))
    if not (bare or _QUERY_HINT_RE.search(body)):
        return None

    period, days_n, defaulted = _period(body)
    if period == "days" and not days_n:
        days_n = 3
    if period == "days" and days_n > MAX_FORECAST_DAYS:
        return {"city": city, "period": "days", "days": days_n, "rain": bool(_RAIN_RE.search(body)),
                "unsupported": False, "period_too_far": True, "source_text": text}
    return {"city": city, "period": period, "days": days_n, "rain": bool(_RAIN_RE.search(body)),
            "unsupported": bool(unknown_city), "unknown_city": unknown_city,
            "defaulted": defaulted, "source_text": text}


# ───────────────────────── 会话上下文（TTL 内做纠正/追问）─────────────────────────
_CTX_ATTR = "_aitoy_city_weather_ctx"


def _get_ctx(conn):
    return getattr(conn, _CTX_ATTR, None)


def _set_ctx(conn, req):
    try:
        setattr(conn, _CTX_ATTR, {"city": req.get("city"), "period": req.get("period"),
                                  "days": req.get("days"), "rain": bool(req.get("rain")),
                                  "ts": _now()})
    except Exception:
        pass


# ───────────────────────── 报告解析（现役 get_weather 的输出格式）─────────────────────────
_BASIC_RE = re.compile(r"^·\s*(.+?)[:：]\s*(.+)$")
_DAY_RE = re.compile(r"^(.+?)[:：]\s*(.+?)[，,]\s*气温\s*(-?\d+)°?\s*~\s*(-?\d+)°?\s*$")


def _iso_from_label(label, now_ts):
    m = re.search(r"(\d{1,2})月(\d{1,2})日", label or "")
    if not m:
        return None
    month, day = int(m.group(1)), int(m.group(2))
    lt = time.localtime(now_ts)
    try:
        t_now = time.mktime((lt.tm_year, lt.tm_mon, lt.tm_mday, 0, 0, 0, 0, 0, -1))
        t_cand = time.mktime((lt.tm_year, month, day, 0, 0, 0, 0, 0, -1))
    except (ValueError, OverflowError):
        return None
    year = lt.tm_year
    if t_cand < t_now - 180 * 86400:              # 预报落在跨年之后
        year += 1
    return "%04d-%02d-%02d" % (year, month, day)


def _parse_report(report, now_ts=None):
    out = {"ok": False, "city": None, "abstract": None, "basic": {}, "days": []}
    if not isinstance(report, str) or not report.strip():
        return out
    now_ts = now_ts or _now()
    for raw in report.splitlines():
        line = raw.strip()
        if not line:
            continue
        if line.startswith("您查询的位置是"):
            out["city"] = re.split(r"[:：]", line, 1)[-1].strip() or None
            continue
        if line.startswith("当前天气"):
            out["abstract"] = re.split(r"[:：]", line, 1)[-1].strip() or None
            continue
        if line.startswith("·"):
            m = _BASIC_RE.match(line)
            if m:
                out["basic"][m.group(1).strip()] = m.group(2).strip()
            continue
        m = _DAY_RE.match(line)
        if m:
            out["days"].append({"label": m.group(1).strip(),
                                "date": _iso_from_label(m.group(1), now_ts),
                                "weather": m.group(2).strip(),
                                "low": int(m.group(3)), "high": int(m.group(4))})
    out["ok"] = bool(out["city"] and (out["days"] or out["abstract"]))
    return out


def _city_key(name):
    """缓存键用的城市核（规范化后剥行政区后缀）；空/未识别 → 空串。"""
    return _city_core(name)


# ───────────────────────── 取数：现役 get_weather + 按城市缓存 ─────────────────────────
_CACHE = {}


def _same_day(a, b):
    """两个 epoch 秒是否落在同一本地日历日。"""
    return time.strftime("%Y-%m-%d", time.localtime(a)) == time.strftime("%Y-%m-%d", time.localtime(b))


def _cache_get(key):
    """命中返回 {parsed, fetched_at, report}；过期或跨午夜作废的条目直接丢弃。"""
    item = _CACHE.get(key)
    if not item:
        return None
    ts, parsed, report = item
    if _now() - ts > CACHE_TTL:
        _CACHE.pop(key, None)
        return None
    return {"parsed": parsed, "fetched_at": ts, "report": report}


def _cache_set(key, parsed, report):
    _CACHE[key] = (_now(), dict(parsed), report)


def _days_on_or_after(days, day_iso):
    """保留 date >= day_iso 的预报日；date 为 None 的（没有月日标签）保守保留。

    修 2 关键：缓存条目抓取于昨天时，"今天 10月13日" 必须被丢掉，
    不能让 days[:n] 从昨天开始当作「未来 n 天」。
    """
    kept = []
    for item in days or []:
        date = item.get("date")
        if date and str(date) < day_iso:
            continue
        kept.append(item)
    return kept


def _load_get_weather():
    """现役函数（PID 1 里已被 v10 注入凭据）。测试会替换本函数。"""
    from plugins_func.functions.get_weather import get_weather
    return get_weather


async def fetch_weather(req, conn):
    """返回 {ok, ...}；绝不抛异常给主链。

    修 2：缓存条目一律按**查询当日**（_now()）重新定日期——
      * 命中即用原始报告 + 查询当日的 now_ts 重新 _parse_report；
      * 丢掉早于查询当日的预报日（昨天的行不能再当今天）；
      * 跨日命中不再采信实况摘要（那是抓取时的"今晚/明天"），只留可核验的当日预报；
      * 缓存条目保留原始报告文本正是为了这一步能重算。
    """
    now_ts = _now()
    today_iso = _today_iso(now_ts)
    city = req.get("city")
    key = _city_key(city) or "__local__"
    cached = _cache_get(key)
    if cached is not None:
        same_day = _same_day(float(cached["fetched_at"]), now_ts)
        parsed = _parse_report(cached.get("report") or "", now_ts)
        if parsed.get("ok"):
            raw_days = parsed.get("days") or []
            parsed["days"] = _days_on_or_after(raw_days, today_iso)
            if raw_days and not parsed["days"]:
                # 报告里的预报日**全部**已过期（只剩昨天/更早）→ 这条缓存当天什么都答不了，重新取数
                _CACHE.pop(key, None)
            else:
                if not same_day:
                    # 抓取时的"今晚晴 / 明天…"已经不是今天的事，不能再说成今天
                    parsed["abstract"] = None
                    parsed["basic"] = {}
                return dict(parsed, ok=True, cached=True, fetched_at=float(cached["fetched_at"]),
                            query_ts=now_ts, query_day=today_iso, same_day=same_day)
        else:
            _CACHE.pop(key, None)                # 旧报告按今天解析不出东西 → 重新取数
    try:
        fn = _load_get_weather()
    except Exception as exc:                     # noqa: BLE001
        return {"ok": False, "reason": "unavailable", "detail": type(exc).__name__}
    try:
        resp = await asyncio.wait_for(fn(conn, location=city, lang="zh_CN"), timeout=FETCH_TIMEOUT)
    except asyncio.TimeoutError:
        return {"ok": False, "reason": "timeout"}
    except Exception as exc:                     # noqa: BLE001
        return {"ok": False, "reason": "error", "detail": type(exc).__name__}
    report = getattr(resp, "result", None) if resp is not None else None
    if not report:
        return {"ok": False, "reason": "empty"}
    parsed = _parse_report(report, now_ts)
    if not parsed.get("ok"):
        return {"ok": False, "reason": "parse"}
    if not _city_matches(city, parsed.get("city")):
        # 查广州却拿到别的城市 → 绝不复用
        return {"ok": False, "reason": "city_mismatch", "reported": parsed.get("city")}
    parsed["days"] = _days_on_or_after(parsed.get("days"), today_iso)
    _cache_set(key, parsed, report)
    return dict(parsed, ok=True, cached=False, fetched_at=now_ts,
                query_ts=now_ts, query_day=today_iso, same_day=True)


# ───────────────────────── 中文播报（≤150 字；来源/日期必须说清）─────────────────────────
def _md(iso):
    parts = (iso or "").split("-")
    if len(parts) != 3:
        return iso or ""
    return "%d月%d日" % (int(parts[1]), int(parts[2]))


def _first_sentence(text):
    if not text:
        return ""
    for part in re.split(r"[。！？!?；;]", text):
        if part.strip():
            return part.strip()
    return text.strip()


def _is_rainy(day):
    return bool(re.search(r"雨|雪|雷|雹", day.get("weather") or ""))


def _cn_days(n):
    return _CN_DIGIT.get(n, str(n))


def _today_iso(ts):
    return time.strftime("%Y-%m-%d", time.localtime(ts))


def format_weather_answer(req, result, language="zh"):
    if language == "en":
        return _format_en(req, result)
    if language != "zh":
        return ""
    if not isinstance(result, dict) or not result.get("ok"):
        reason = (result or {}).get("reason")
        unsupported = (result or {}).get("unsupported") or req.get("unsupported")
        if req.get("unsupported") or unsupported:
            return "我现在只查得到%s这几个城市的天气。" % "、".join(cities())
        if reason == "period_too_far" or req.get("period_too_far"):
            return "我这儿只能看到未来七天，再往后就查不到了。"
        label = req.get("unknown_city") or req.get("city") or "咱们这儿"
        return "这次%s的天气没查到，等会儿再问我一次吧。" % label

    city = result.get("city") or req.get("city") or "咱们这儿"
    days = result.get("days") or []
    stamp_ts = float(result.get("fetched_at") or _now())
    stamp = time.strftime("%m月%d日 %H:%M", time.localtime(stamp_ts))
    # 修 2：日期口径一律以**查询当日**为准；缓存是昨天抓的也不能按昨天算
    now_ts = float(result.get("query_ts") or _now())
    today_iso = result.get("query_day") or _today_iso(now_ts)
    period = req.get("period") or "current"

    if req.get("period_too_far") or (period == "days" and (req.get("days") or 3) > MAX_FORECAST_DAYS):
        return "我这儿只能看到未来七天，再往后就查不到了。"

    if period == "days":
        n = int(req.get("days") or 3)
        # 修 2：天数窗口一律从**查询当日**起算；缓存抓取于昨天时 days[:n] 会含昨天的行
        days = _days_on_or_after(days, _today_iso(now_ts))
        picked = days[:n]
        if not picked:
            return "这次%s的天气没查到，等会儿再问我一次吧。" % city
        if req.get("rain"):
            rainy = [d for d in picked if _is_rainy(d)]
            head = "%s未来%s天（%s–%s）" % (city, _cn_days(len(picked)),
                                            _md(picked[0]["date"]), _md(picked[-1]["date"]))
            if rainy:
                body = "、".join("%s%s" % (_md(d["date"]), d["weather"]) for d in rainy)
                return "%s里 %s 有雨（来源：%s）" % (head, body, SOURCE_NAME)
            names = "、".join(d["weather"] for d in picked)
            return "%s%s，没有雨（来源：%s）" % (head, names, SOURCE_NAME)
        if len(picked) <= 3:
            body = "；".join("%s%s %d~%d℃" % (_md(d["date"]), d["weather"], d["low"], d["high"])
                            for d in picked)
            return "%s未来%s天：%s（来源：%s）" % (city, _cn_days(len(picked)), body, SOURCE_NAME)
        lows = [d["low"] for d in picked]
        highs = [d["high"] for d in picked]
        rainy_n = len([d for d in picked if _is_rainy(d)])
        counter = {}
        for d in picked:
            counter[d["weather"]] = counter.get(d["weather"], 0) + 1
        main = sorted(counter.items(), key=lambda kv: (-kv[1], kv[0]))[0][0]
        extra = ("，其中 %d 天有雨" % rainy_n) if rainy_n else "，都没有雨"
        return "%s未来%s天以%s为主%s，气温 %d~%d℃（来源：%s）" % (
            city, _cn_days(len(picked)), main, extra, min(lows), max(highs), SOURCE_NAME)

    if period in ("today", "tomorrow", "day2"):
        offset = {"today": 0, "tomorrow": 1, "day2": 2}[period]
        target = time.strftime("%Y-%m-%d", time.localtime(now_ts + offset * 86400))
        day = None
        for item in days:
            if item.get("date") == target:
                day = item
                break
        # 修 2：删除「按位置兜底」（days[offset]）——那条曾经把错的一天当今天播出去。
        # 当天没有就老实说查不到，绝不拿邻日的行冒充。
        if day is None or day.get("date") != target:
            return "我这儿只有最近七天的预报，%s那天的查不到（来源：%s）" % (
                {"today": "今天", "tomorrow": "明天", "day2": "后天"}[period], SOURCE_NAME)
        word = {"today": "今天", "tomorrow": "明天", "day2": "后天"}[period]
        # 修复③：明确问某一天「会不会下雨」时，就按选中的那一天回答——有雨已写在天气词里（小雨/中雨），
        # 没雨则明说「没有雨」；不再回退到「未来三天」的窗口口径。
        no_rain = "，没有雨" if (req.get("rain") and not _is_rainy(day)) else ""
        return "%s%s（%s）%s%s，气温 %d~%d℃（来源：%s）" % (
            city, word, _md(day["date"]), day["weather"], no_rain, day["low"], day["high"], SOURCE_NAME)

    # 当前天气（默认口径）：来源的实况描述 + 今天的气温区间
    abstract = _first_sentence(result.get("abstract") or "")
    today = next((d for d in days if d.get("date") == today_iso), None)
    parts = []
    if abstract and abstract != "未知":
        parts.append("%s%s" % (city, abstract))
    else:
        parts.append(city)
    if today and today.get("date") == today_iso:
        parts.append("今天 %d~%d℃" % (today["low"], today["high"]))
    feels = (result.get("basic") or {}).get("体感温度")
    if feels:
        parts.append("体感 %s" % feels)
    return "%s（来源：%s，%s）" % ("，".join(parts), SOURCE_NAME, stamp)


# ───────────────────────── 发送（与 route v2 / lighting 同款路径）─────────────────────────
TAG = "aitoy_weather"            # 日志 tag（原先是未定义名，日志分支会 NameError 被 except 吞掉 → 静默）


def _log(logger, level, message):
    try:
        obj = logger.bind(tag=TAG) if hasattr(logger, "bind") else logger
        getattr(obj, level)(message)
    except Exception:                            # noqa: BLE001
        pass


def _log_discarded(logger, verdict, turn, req, state):
    """失效结局统一一行日志：sent=False + discarded=<verdict> + gen=<值|absent>（便于线上对账）。"""
    if logger is None:
        return
    _log(logger, "info", "[aitoy weather] discarded=%s (city=%s) sent=False stt=%s gen=%s" % (
        verdict, req.get("city") or "local", state.get("stt", False), _gen_label(turn)))


async def _send_answer(conn, text, answer, sentence_id, state, turn):
    """STT → dialogue → TTS 队列；只有"整条回复都发出去了"才返回 True。

    v3 修 1：`await send_stt_message` 本身也是一个 await 窗口，回来必须复核回合（用户正好在这
    期间插话 / 换回合 / 关连接）。复核不为 ok 就**不再往下写**：不写 dialogue、不进 TTS 队列、
    不 store_tts_text —— 上层因为"hit 过"照样返回 True（见 route_city_weather 的返回值语义）。
    """
    from core.handle.sendAudioHandle import send_stt_message
    from core.providers.tts.dto.dto import TTSMessageDTO, SentenceType, ContentType
    from core.utils.dialogue import Message
    from patches.aitoy_reply_limit import install_reply_limit

    tts = getattr(conn, "tts", None)
    if tts is None:
        return False
    await send_stt_message(conn, text)
    state["stt"] = True                      # STT 已经出去了：对外不能说"完全没处理"
    verdict = _turn_check(conn, turn)
    if verdict != TURN_OK:
        state["discarded"] = verdict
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


# ────────────── 回合有效性 v3（修 1：共享世代；每个 await 之后旧结果必须作废）──────────────
# 判据与 patches/aitoy_lighting.py:292-297 的 _current() 对齐：世代 + sentence_id +
# client_abort + close_after_chat + stop_event。差别是本模块拿"起点快照"和"复核时"比，
# 这样才分得清"上一轮遗留的 abort"（不算失效）和"等待期间的新 abort"（算失效）。
TURN_OK = "ok"
TURN_SUPERSEDED = "superseded"
TURN_ABORTED = "aborted"
TURN_CLOSED = "closed"


def _gen_of(conn):
    """共享回合世代 (值, 属性是否存在)。不存在 → (None, False)：日志标 gen=absent，不报错。"""
    value = getattr(conn, GEN_ATTR, None)
    if value is None:
        return None, False
    try:
        return int(value), True
    except (TypeError, ValueError):
        return None, False


def _stop_requested(conn):
    """连接是否已要求停止（conn.stop_event 是 asyncio.Event；判据同 aitoy_lighting._current）。"""
    event = getattr(conn, "stop_event", None)
    if event is None:
        return False
    try:
        return bool(event.is_set())
    except Exception:                            # noqa: BLE001
        return False


def _turn_begin(conn):
    """**长 await 之前**拍回合快照：共享世代 + sentence_id + abort + close + stop。

    v3 修 1：世代取**共享**的 conn._aitoy_lighting_generation —— 主链 startToChat 每次进入
    （用户插话、换话题、叫停都算）都会 invalidate_lighting_reply() 把它 +1，这是"外面换回合了"
    唯一可靠的信号：sentence_id 只在真正开新回复时才轮换，接不住"还在查询时用户又说话"。
    起点 client_abort 为真 = 上一轮遗留的打断，不算本回合失效（见 _turn_check）；
    它会在 _normalize_stale_abort 里被受控复位，好让窗口内的**新**打断可辨认（v3.1）。
    """
    gen, gen_present = _gen_of(conn)
    return {"gen": gen, "gen_present": gen_present,
            "sentence_id": getattr(conn, "sentence_id", None),
            "abort": bool(getattr(conn, "client_abort", False)),
            "close": bool(getattr(conn, "close_after_chat", False)),
            "stop": _stop_requested(conn)}


def _turn_check(conn, turn):
    """复核快照，返回 'ok' | 'superseded' | 'aborted' | 'closed'。

    superseded：世代变了（主链又进了一次 startToChat ⇒ 换回合）或 sentence_id 被换掉
                （别人已经开了新回复）；
    aborted   ：起点 abort=False、复核时 True —— 等待期间用户又打断；
    closed    ：close_after_chat 或 stop_event —— 连接正在收尾，这时出声会被丢掉。
    起点已经 abort=True 属于上一轮遗留，**不算**失效；由 route 在命中之后、任何 await 之前
    用 _normalize_stale_abort 受控复位（v3.1），这样窗口内的新打断才分得出来。
    """
    if not turn:
        return TURN_SUPERSEDED
    if bool(getattr(conn, "close_after_chat", False)) or _stop_requested(conn):
        return TURN_CLOSED
    gen, gen_present = _gen_of(conn)
    if turn.get("gen_present") and gen_present and gen != turn.get("gen"):
        return TURN_SUPERSEDED
    if getattr(conn, "sentence_id", None) != turn.get("sentence_id"):
        return TURN_SUPERSEDED
    if not turn.get("abort") and bool(getattr(conn, "client_abort", False)):
        return TURN_ABORTED
    return TURN_OK


def _normalize_stale_abort(conn, turn):
    """v3.1：命中之后、任何 await 之前，把**上一轮遗留**的 client_abort 受控复位。

    为什么必须在窗口开始处做：现役 handleAbortMessage 只把 client_abort 置 True（没有递增
    计数），起点已 True 时，"等待期间又被打断"和"起点就是旧值"在布尔上不可区分。归一化之后，
    窗口内出现 True 就一定是**这一次**的新打断（_turn_check 判 aborted）。
    归一化只在命中之后发生；未命中/未开启等早期 return 路径绝不碰 conn.client_abort。
    """
    if turn and turn.get("abort"):
        try:
            conn.client_abort = False
        except Exception:                        # noqa: BLE001
            pass
        turn = dict(turn)
        turn["abort"] = False
    return turn


def _gen_label(turn):
    """日志用：世代值，或 absent（conn 上还没有这个共享属性时的退化路径）。"""
    return str(turn.get("gen")) if turn and turn.get("gen_present") else "absent"


async def route_city_weather(conn, text):
    """**只要 parse 出命中就返回 True**；只有"没认领这条输入"才返回 False。

    False 只有五种：开关关 / 非目标 MAC / 未授权 / 语言不支持（parse 返回 None）/ 未命中。
    命中之后的任何结局——正常播报、失败播报、被新回合淘汰、abort、关连接、发送失败、异常——
    一律 True：调用方是 `if await route(...): return`，返回 False 会把这条输入还给
    intent / send_stt_message / conn.chat 再答一遍（Codex 实证的旧缺陷）。
    结局看日志：sent=<bool> discarded=<superseded|aborted|closed|send_failed|exception|null>。

    修 1（v3）：长 await **之前**拍共享世代快照（_turn_begin），每个 await 之后、发声前、发声后
    各复核一次（_turn_check）；失效就丢弃旧结果——不发 STT（若还没发）、不写 dialogue、
    不进 TTS 队列、不写天气上下文。abort 只在"确认 ok、真正发声之前"清，清完必须再复核一次。
    """
    state = {"hit": False, "stt": False, "sent": False, "discarded": None}
    logger = getattr(conn, "logger", None)
    try:
        if not enabled():
            return False
        mac = (_mac(conn) or "").strip().lower()
        allow = target_macs()
        if mac not in allow:
            # 2026-10-19：以前这条分支静默 return False，换板后天气链路"凭空消失"且无日志。
            _log(logger, "info", "[aitoy weather] skip mac=%s allow=%s" % (mac or "-", ",".join(allow)))
            return False
        allowed, agent, agent_source = _agent_allowed(conn)
        if not allowed:
            if logger is not None:
                _log(logger, "warning", "[aitoy weather] agent not authorized (source=%s)" % agent_source)
            return False
        language = _language(conn)
        req = parse_weather_request(conn, text, language)
        if req is None:
            return False
        # ↓↓↓ 从这一行起就是"本模块认领了这条输入"：后面无论什么结局都返回 True（v3 返回值语义）
        state["hit"] = True

        # ── 修 1 第 1 步：长 await **之前**拍回合快照（共享世代 _aitoy_lighting_generation）──
        turn = _turn_begin(conn)
        # v3.1：命中之后、任何 await 之前，把上一轮遗留的 abort 受控复位（起点归一化）。
        # 之后窗口内出现 abort 就一定是这一次的新打断 —— 起点 True 时布尔比较本来分不出这点。
        turn = _normalize_stale_abort(conn, turn)
        if req.get("unsupported"):
            result = {"ok": False, "reason": "unsupported_city", "unsupported": True}
        elif req.get("period_too_far"):
            result = {"ok": False, "reason": "period_too_far", "period_too_far": True}
        else:
            result = await fetch_weather(req, conn)     # ← 长 await：期间用户可能打断/换话题

        # ── 修 1 第 2 步：await 返回后复核回合；失效就整条丢弃（**但照样返回 True**）──
        verdict = _turn_check(conn, turn)
        if verdict != TURN_OK:
            state["discarded"] = verdict
            _log_discarded(logger, verdict, turn, req, state)
            return True

        answer = format_weather_answer(req, result, language)[:MAX_ANSWER_CHARS]

        # v3.1：这里**不再清 abort** —— 遗留 abort 已在窗口开始处归一化（_normalize_stale_abort），
        # 此刻清掉就等于吞掉用户刚刚发来的新打断。只做最后一次复核。
        verdict = _turn_check(conn, turn)
        if verdict != TURN_OK:
            state["discarded"] = verdict
            _log_discarded(logger, verdict, turn, req, state)
            return True

        sentence_id = uuid.uuid4().hex
        conn.sentence_id = sentence_id
        # 发声阶段是**另一个 await 窗口**（send_stt_message），所以换上新 sentence_id 再拍一次快照。
        # v3.1：发起时 abort 基线必须是 False（窗口开始处已归一化）；若此刻已是 True，说明刚好又
        # 被打断（正是"起点 True → 等待期间再次 abort"的现场），直接丢弃，不进发送窗口。
        send_turn = _turn_begin(conn)
        if send_turn.get("abort"):
            state["discarded"] = TURN_ABORTED
            _log_discarded(logger, TURN_ABORTED, turn, req, state)
            return True
        sent = await _send_answer(conn, text, answer, sentence_id, state, send_turn)
        if not sent:
            if state["discarded"] is None:
                state["discarded"] = "send_failed"   # tts 缺失等发送侧失败
            _log_discarded(logger, state["discarded"], turn, req, state)
            return True                                # 认领过了 ⇒ 不回落给模型（v3 返回值语义）
        _set_ctx(conn, req)                            # ctx 只留给**真正播出去**的回合
        if logger is not None:
            _log(logger, "info", "[aitoy weather] city=%s period=%s days=%s rain=%s cached=%s ok=%s reason=%s answer=%s sent=True discarded=null gen=%s" % (
                req.get("city") or "local", req.get("period"), req.get("days"), req.get("rain"),
                result.get("cached"), result.get("ok"), result.get("reason"), answer, _gen_label(turn)))
        return True
    except Exception as exc:
        if state["discarded"] is None:
            state["discarded"] = "exception"
        if logger is not None:
            _log(logger, "warning", "[aitoy weather] failed sent=%s stt=%s discarded=%s: %s: %s" % (
                state["sent"], state["stt"], state["discarded"], type(exc).__name__, exc))
        return bool(state["hit"])
