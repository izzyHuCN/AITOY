# -*- coding: utf-8 -*-
"""aitoy_calc —— 确定性计算与单位换算（纯标准库；AST 解释器，不用 eval/exec）。

对外只有一个入口：
    calc({"expression": "23*17"})                      -> {"ok": True, "value": 391, ...}
    calc({"expression": "1", "unit_from": "m", "unit_to": "in"})
    calc({"expression": "0", "unit_from": "C", "unit_to": "F"})

安全边界（全部为硬上限，超限即返回结构化错误，不做计算）：
    * 表达式长度 <= 64 字符；AST 节点数 <= 40；整数位长 <= 18 位十进制
    * 只允许 Constant / UnaryOp(+,-) / BinOp(+,-,*,/,//,%,**) / Call(白名单函数)
    * ** 的指数必须为整数且 |指数| <= 64，底数绝对值 <= 1e6；结果必须有限且 |结果| < 1e100
    * 禁止属性访问、下标、推导式、lambda、import、字符串、f-string、比较、布尔运算
    * 不做任何网络/文件/环境访问
"""
import ast
import math

MAX_EXPR_LEN = 64
MAX_NODES = 40
MAX_INT_DIGITS = 18
MAX_POW_EXP = 64
MAX_POW_BASE = 1e6
MAX_ABS_RESULT = 1e100
FUNCS = {"sqrt": math.sqrt, "abs": abs, "round": round, "min": min, "max": max,
         "floor": math.floor, "ceil": math.ceil}
CONSTS = {"pi": math.pi, "e": math.e}
ALLOWED_BINOPS = (ast.Add, ast.Sub, ast.Mult, ast.Div, ast.FloorDiv, ast.Mod, ast.Pow)
ALLOWED_UNARYOPS = (ast.UAdd, ast.USub)

# 单位表：base 换算系数（温度另走仿射）
UNITS = {
    # 长度
    "m": ("length", 1.0), "km": ("length", 1000.0), "cm": ("length", 0.01), "mm": ("length", 0.001),
    "in": ("length", 0.0254), "ft": ("length", 0.3048), "mi": ("length", 1609.344), "yd": ("length", 0.9144),
    # 重量
    "kg": ("mass", 1.0), "g": ("mass", 0.001), "lb": ("mass", 0.45359237), "oz": ("mass", 0.028349523125),
    "jin": ("mass", 0.5),          # 市斤 = 0.5 kg（中文口语常用）
    # 时间
    "s": ("time", 1.0), "min": ("time", 60.0), "h": ("time", 3600.0), "day": ("time", 86400.0),
    # 数据：SI（十进制）与 IEC（二进制）分开，别把 KB 当 KiB
    "B": ("data", 1.0), "KB": ("data", 1000.0), "MB": ("data", 1e6), "GB": ("data", 1e9),
    "KiB": ("data", 1024.0), "MiB": ("data", 1048576.0), "GiB": ("data", 1073741824.0),
}
TEMP_UNITS = ("C", "F", "K")
ALIASES = {"meter": "m", "meters": "m", "米": "m", "inch": "in", "inches": "in", "英寸": "in",
           "kilometer": "km", "千米": "km", "公里": "km", "cm": "cm", "厘米": "cm",
           "kilogram": "kg", "千克": "kg", "公斤": "kg", "pound": "lb", "磅": "lb", "斤": "jin", "市斤": "jin",
           "second": "s", "秒": "s", "minute": "min", "分钟": "min", "hour": "h", "小时": "h",
           "摄氏": "C", "摄氏度": "C", "华氏": "F", "华氏度": "F", "开尔文": "K"}


class CalcError(Exception):
    def __init__(self, code, message):
        super().__init__(message)
        self.code = code
        self.message = message


def _norm_unit(name):
    if name is None:
        return None
    key = str(name).strip()
    key = ALIASES.get(key, key)
    if key in UNITS or key in TEMP_UNITS:
        return key
    raise CalcError("unknown_unit", "未知单位: %s" % name)


def _count_nodes(node):
    return sum(1 for _ in ast.walk(node))


def _eval(node):
    if isinstance(node, ast.Expression):
        return _eval(node.body)
    if isinstance(node, ast.Constant):
        v = node.value
        if isinstance(v, bool) or not isinstance(v, (int, float)):
            raise CalcError("bad_constant", "只支持数字常量")
        if isinstance(v, int) and len(str(abs(v))) > MAX_INT_DIGITS:
            raise CalcError("int_too_large", "整数过大")
        if isinstance(v, float) and not math.isfinite(v):
            # 例如字面量 1e309 会解析成 inf：必须在**常量**阶段就拒绝，
            # 不能等到最终结果检查（AST Constant/Unary 路径此前漏检）。
            raise CalcError("not_finite", "常量不是有限数")
        if isinstance(v, int) and abs(v) > MAX_ABS_RESULT:
            raise CalcError("too_large", "常量超出可表示范围")
        if isinstance(v, float) and abs(v) > MAX_ABS_RESULT:
            raise CalcError("too_large", "常量超出可表示范围")
        return v
    if isinstance(node, ast.UnaryOp) and isinstance(node.op, ALLOWED_UNARYOPS):
        v = _eval(node.operand)
        return +v if isinstance(node.op, ast.UAdd) else -v
    if isinstance(node, ast.BinOp) and isinstance(node.op, ALLOWED_BINOPS):
        left = _eval(node.left)
        right = _eval(node.right)
        if isinstance(node.op, ast.Pow):
            if not isinstance(right, int) or isinstance(right, bool):
                raise CalcError("pow_not_int", "指数必须是整数")
            if abs(right) > MAX_POW_EXP:
                raise CalcError("pow_too_large", "指数超过上限 %d" % MAX_POW_EXP)
            if abs(left) > MAX_POW_BASE:
                raise CalcError("pow_base_too_large", "底数超过上限")
            return _check(left ** right)
        if isinstance(node.op, ast.Add):
            return _check(left + right)
        if isinstance(node.op, ast.Sub):
            return _check(left - right)
        if isinstance(node.op, ast.Mult):
            return _check(left * right)
        if right == 0:
            raise CalcError("div_zero", "除数为 0")
        if isinstance(node.op, ast.Div):
            return _check(left / right)
        if isinstance(node.op, ast.FloorDiv):
            return _check(left // right)
        if isinstance(node.op, ast.Mod):
            return _check(left % right)
    if isinstance(node, ast.Call):
        if not isinstance(node.func, ast.Name) or node.func.id not in FUNCS:
            raise CalcError("bad_function", "不允许的函数调用")
        if node.keywords:
            raise CalcError("bad_function", "不允许关键字参数")
        args = [_eval(a) for a in node.args]
        try:
            return _check(FUNCS[node.func.id](*args))
        except CalcError:
            raise
        except Exception:
            raise CalcError("bad_function", "函数参数不合法")
    if isinstance(node, ast.Name):
        if node.id in CONSTS:
            return CONSTS[node.id]
        raise CalcError("bad_name", "不允许的标识符")
    raise CalcError("not_allowed", "表达式包含不允许的语法: %s" % type(node).__name__)


def _check(value):
    if isinstance(value, bool):
        raise CalcError("bad_value", "布尔值不是数字")
    if isinstance(value, float):
        if not math.isfinite(value):
            raise CalcError("not_finite", "结果不是有限数")
        if abs(value) > MAX_ABS_RESULT:
            raise CalcError("too_large", "结果超出可表示范围")
    elif isinstance(value, int):
        if len(str(abs(value))) > MAX_INT_DIGITS + 4:
            raise CalcError("too_large", "结果过大")
    return value


def _convert_temperature(value, frm, to):
    # 先归一到摄氏度，再转到目标（仿射换算，不能当比例系数）
    if frm == "C":
        c = value
    elif frm == "F":
        c = (value - 32.0) * 5.0 / 9.0
    else:
        c = value - 273.15
    if to == "C":
        return c
    if to == "F":
        return c * 9.0 / 5.0 + 32.0
    return c + 273.15


def calc(payload):
    """payload: {"expression": str, "unit_from": str?, "unit_to": str?}"""
    out = {"ok": False, "value": None, "unit": None, "error": None, "error_code": None,
           "source": "local_calc"}
    try:
        expr = payload.get("expression")
        if not isinstance(expr, str) or not expr.strip():
            raise CalcError("empty_expression", "表达式为空")
        expr = expr.strip()
        if len(expr) > MAX_EXPR_LEN:
            raise CalcError("expr_too_long", "表达式过长（<=%d 字符）" % MAX_EXPR_LEN)
        try:
            tree = ast.parse(expr, mode="eval")
        except SyntaxError:
            raise CalcError("syntax_error", "表达式无法解析")
        if _count_nodes(tree) > MAX_NODES:
            raise CalcError("expr_too_complex", "表达式过于复杂")
        value = _eval(tree)

        unit_from = _norm_unit(payload.get("unit_from"))
        unit_to = _norm_unit(payload.get("unit_to"))
        if unit_to and not unit_from:
            # 只说目标单位、没说源单位：不能静默只算数字（用户意图不完整）
            raise CalcError("missing_unit_from", "缺少源单位（只给了目标单位）")
        if unit_from and unit_to:
            if unit_from in TEMP_UNITS and unit_to in TEMP_UNITS:
                value = _convert_temperature(float(value), unit_from, unit_to)
            else:
                if unit_from in TEMP_UNITS or unit_to in TEMP_UNITS:
                    raise CalcError("unit_mismatch", "温度单位不能与其他量纲互换")
                k1, f1 = UNITS[unit_from]
                k2, f2 = UNITS[unit_to]
                if k1 != k2:
                    raise CalcError("unit_mismatch", "量纲不一致: %s -> %s" % (k1, k2))
                value = value * f1 / f2
            value = _check(value)
            out["unit"] = unit_to
        elif unit_from and not unit_to:
            out["unit"] = unit_from
        if isinstance(value, float) and not math.isfinite(value):
            raise CalcError("not_finite", "结果不是有限数")
        out["value"] = round(value, 10) if isinstance(value, float) else value
        if isinstance(out["value"], float) and out["value"].is_integer() and abs(out["value"]) < 1e15:
            out["value"] = int(out["value"])
        out["ok"] = True
    except CalcError as e:
        out["error"] = e.message
        out["error_code"] = e.code
    except RecursionError:
        out["error"] = "表达式嵌套过深"
        out["error_code"] = "too_deep"
    except Exception:
        out["error"] = "计算失败"
        out["error_code"] = "internal"
    return out
