# -*- coding: utf-8 -*-
"""aitoy_datetime —— 当前时间/日期（纯标准库；zoneinfo 合法校验 + 白名单）。

    datetime_now({})                          -> 用服务器时钟，默认 Asia/Shanghai
    datetime_now({"tz": "America/New_York"})
    datetime_now({"now_epoch": 1791900000})   -> 仅测试注入，不改系统时钟

返回 {"ok", "iso", "date", "weekday": {"zh","en","es"}, "tz", "epoch", "source": "server_clock"}
"""
from datetime import datetime, timezone
try:
    from zoneinfo import ZoneInfo, ZoneInfoNotFoundError
except Exception:            # pragma: no cover
    ZoneInfo, ZoneInfoNotFoundError = None, Exception

DEFAULT_TZ = "Asia/Shanghai"
WHITELIST = ("Asia/Shanghai", "UTC", "Asia/Tokyo", "America/New_York", "America/Los_Angeles",
             "Europe/London", "Europe/Paris", "Australia/Sydney")
WEEKDAY_ZH = ("星期一", "星期二", "星期三", "星期四", "星期五", "星期六", "星期日")
WEEKDAY_EN = ("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday")
WEEKDAY_ES = ("lunes", "martes", "miércoles", "jueves", "viernes", "sábado", "domingo")


def _zone(name):
    if name is None:
        name = DEFAULT_TZ
    if name not in WHITELIST:
        raise ValueError("bad_timezone")
    if ZoneInfo is None:
        if name == "Asia/Shanghai":
            return timezone(__import__("datetime").timedelta(hours=8)), "fallback_fixed_offset"
        raise ValueError("bad_timezone")
    try:
        return ZoneInfo(name), "zoneinfo"
    except Exception:
        if name == "Asia/Shanghai":
            return timezone(__import__("datetime").timedelta(hours=8)), "fallback_fixed_offset"
        raise ValueError("bad_timezone")


def datetime_now(payload=None):
    payload = payload or {}
    out = {"ok": False, "iso": None, "date": None, "weekday": None, "tz": None,
           "epoch": None, "tz_source": None, "source": "server_clock", "error": None,
           "error_code": None}
    try:
        zone, tz_source = _zone(payload.get("tz"))
        epoch = payload.get("now_epoch")
        now = (datetime.fromtimestamp(float(epoch), tz=zone) if epoch is not None
               else datetime.now(tz=zone))
        idx = now.weekday()
        out.update({"ok": True, "iso": now.isoformat(), "date": now.date().isoformat(),
                    "weekday": {"zh": WEEKDAY_ZH[idx], "en": WEEKDAY_EN[idx], "es": WEEKDAY_ES[idx]},
                    "tz": str(zone), "tz_source": tz_source, "epoch": now.timestamp()})
    except ValueError as e:
        out["error"] = "不支持或非法的时区（仅白名单）" if str(e) == "bad_timezone" else str(e)
        out["error_code"] = "bad_timezone"
    except Exception:
        out["error"] = "取时间失败"
        out["error_code"] = "internal"
    return out
