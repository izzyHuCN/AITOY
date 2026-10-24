# -*- coding: utf-8 -*-
"""aitoy_countdown —— 倒计时（纯标准库；按**本地日历日**求差，不用 UTC 秒 / 86400）。

    countdown({"target": "christmas"})                       -> 用服务器时钟（Asia/Shanghai）
    countdown({"target": "2026-12-25", "tz": "Asia/Shanghai"})
    countdown({"target": "christmas", "today": "2026-10-13"}) -> 测试注入"今天"

策略：
  * 未知的生日/别名 -> {"ok": false, "error_code": "missing_target_date"}，不猜测；
  * 过去的日期（同一年已过）-> 顺延到下一次出现，并给 note；
  * 2 月 29 日：非闰年顺延到下一个闰年的 2/29，并给 note；
  * 今天 -> days = 0；
  * 只报日历天数，**不承诺中国放假/调休安排**。
"""
from datetime import date, datetime, timedelta, timezone
try:
    from zoneinfo import ZoneInfo
except Exception:            # pragma: no cover
    ZoneInfo = None

ALIASES = {"christmas": (12, 25), "xmas": (12, 25), "new_year": (1, 1), "newyear": (1, 1),
           "halloween": (10, 31), "childrens_day": (6, 1), "national_day_cn": (10, 1),
           "valentines": (2, 14), "easter_approx": None}
DEFAULT_TZ = "Asia/Shanghai"


def _resolve_zone(tz_name):
    """解析时区；zoneinfo 缺失时只对 Asia/Shanghai 用显式固定偏移兜底，其余明确报不可用。"""
    if ZoneInfo is not None:
        try:
            return ZoneInfo(tz_name)
        except Exception:
            pass
    if tz_name == DEFAULT_TZ:
        return timezone(timedelta(hours=8))
    raise ValueError("tz_unavailable")


def _today(payload):
    # 无论是否注入"今天"，都先校验时区（非法 tz 必须报错，不能被注入路径绕过）
    zone = _resolve_zone(payload.get("tz") or DEFAULT_TZ)
    if payload.get("today"):
        return date.fromisoformat(str(payload["today"]))
    epoch = payload.get("now_epoch")
    base = (datetime.fromtimestamp(float(epoch), tz=zone) if epoch is not None
            else datetime.now(tz=zone))
    return base.date()


def _next_occurrence(today, month, day):
    """返回 (目标日期, note)；处理闰日与已过去日期。"""
    note = None
    year = today.year
    for _ in range(0, 9):
        try:
            cand = date(year, month, day)
        except ValueError:
            # 例如 2/29 在非闰年
            note = "%02d-%02d 只在闰年出现，已顺延到下一个闰年" % (month, day)
            year += 1
            continue
        if cand >= today:
            return cand, note
        year += 1
    raise ValueError("no_occurrence")


def _is_full_iso(label):
    return len(label) == 10 and label[4] == "-" and label[7] == "-"


def countdown(payload=None):
    payload = payload or {}
    out = {"ok": False, "days": None, "target_iso": None, "target_label": None,
           "today": None, "tz": payload.get("tz") or DEFAULT_TZ, "note": None,
           "source": "local_calc", "error": None, "error_code": None}
    try:
        today = _today(payload)
        out["today"] = today.isoformat()
        target = payload.get("target") or payload.get("target_iso")
        if not target:
            raise ValueError("missing_target_date")
        label = str(target).strip()
        month = day = None
        if label.lower() in ALIASES and ALIASES[label.lower()]:
            month, day = ALIASES[label.lower()]
        elif label.lower() == "birthday":
            raise ValueError("missing_birthday_date")
        elif _is_full_iso(label):
            # 完整日期：严格解析并**保留用户给的年份**（不自动改年；过去 = 负天数）
            try:
                target_date = date.fromisoformat(label)
            except ValueError:
                raise ValueError("bad_target")
            note = None
        else:
            if len(label) == 5 and label[2] == "-":
                month, day = int(label[0:2]), int(label[3:5])
            else:
                raise ValueError("bad_target")
        if month is not None and day is not None:
            # 年度别名 / MM-DD：找下一次出现（可能顺延到下一年，note 说明）
            target_date, note = _next_occurrence(today, month, day)
        delta = (target_date - today).days
        status = "today" if delta == 0 else ("future" if delta > 0 else "past")
        out.update({"ok": True, "days": delta, "target_iso": target_date.isoformat(),
                    "target_label": label, "note": note, "status": status})
    except ValueError as e:
        code = str(e) if str(e) in ("missing_target_date", "missing_birthday_date", "bad_target",
                                    "no_occurrence", "tz_unavailable") else "bad_target"
        out["error_code"] = code
        out["error"] = {"missing_target_date": "缺少目标日期", "missing_birthday_date": "缺少生日日期",
                        "bad_target": "无法识别的日期", "no_occurrence": "找不到下一次出现",
                        "tz_unavailable": "时区不可用"}[code]
    except Exception:
        out["error_code"] = "internal"
        out["error"] = "计算失败"
    return out
