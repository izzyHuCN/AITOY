"""AITOY 覆盖版：core/providers/llm/openai/openai.py（上游 + 成本护栏）。

上游文件 1:1 保留（仅把两个生成器改名 _upstream_response / _upstream_response_with_functions），
请求参数、thinking 关闭逻辑、流式解析、完成度日志全部不变。
新增（本文件末尾）：付费调用前预留 llm_requests/llm_chars；熔断或超限时返回空流、
不发请求、不抛错（避免把「系统错误」文案送进付费 TTS）；供应商额度类错误熔断 60s 并脱敏日志。

生效方式：docker-compose.cloud.yml bind-mount -> core/providers/llm/openai/openai.py:ro
"""
import httpx
import openai
from openai.types import CompletionUsage
from config.logger import setup_logging
from core.utils.util import check_model_key
from core.providers.llm.base import LLMProviderBase
from urllib.parse import urlparse

# AITOY 成本护栏（2026-10-11）：只在付费调用前后加计量/熔断/脱敏，不改上游请求构造。
from patches.aitoy_cost_guard import (
    CostLimitError,
    block_circuit,
    circuit_open,
    ledger,
    redact,
)

AITOY_CIRCUIT_KIND = 'llm'
AITOY_CIRCUIT_SECONDS = 60
# 命中即熔断（默认 60s）的供应商错误特征：额度/欠费/鉴权/限流
AITOY_BLOCK_MARKERS = (
    'error code: 401', 'error code: 402', 'error code: 403', 'error code: 429',
    'insufficient balance', 'insufficient_quota', 'insufficientbalance',
    'unauthorized', 'invalid api key', 'authenticationerror', 'permission denied',
    'rate limit', 'quota',
)


def _aitoy_dialogue_chars(dialogue):
    """提示词字符数（只用于开发期用量上限，不等于账单 token）。"""
    total = 0
    try:
        for message in dialogue or []:
            total += len(str(message.get('content') or ''))
    except Exception:
        return total
    return total

TAG = __name__
logger = setup_logging()

# 需要禁用思考模式的平台域名及其对应参数（默认关闭思考模式）
THINKING_DISABLED_DOMAINS = {
    "aliyuncs.com": {"enable_thinking": False},
    "deepseek.com": {"thinking": {"type": "disabled"}},
    "bigmodel.cn": {"thinking": {"type": "disabled"}},
    "moonshot.cn": {"thinking": {"type": "disabled"}},
    "volces.com": {"thinking": {"type": "disabled"}},
}


class LLMProvider(LLMProviderBase):
    def __init__(self, config):
        self.model_name = config.get("model_name")
        self.api_key = config.get("api_key")
        if "base_url" in config:
            self.base_url = config.get("base_url")
        else:
            self.base_url = config.get("url")
        
        timeout_config = config.get("timeout")
        if isinstance(timeout_config, dict):
            # 细粒度超时配置
            custom_timeout = httpx.Timeout(
                pool=timeout_config.get("pool", 2.0),
                connect=timeout_config.get("connect", 3.0),
                write=timeout_config.get("write", 5.0),
                read=timeout_config.get("read", 60.0)
            )
        elif isinstance(timeout_config, (int, float)) and timeout_config > 0:
            # 兼容旧的单一超时配置（整数或浮点数）
            custom_timeout = httpx.Timeout(timeout_config)
        else:
            # 未配置或配置无效，使用默认值
            custom_timeout = httpx.Timeout(300)

        param_defaults = {
            "max_tokens": int,
            "temperature": lambda x: round(float(x), 1),
            "top_p": lambda x: round(float(x), 1),
            "frequency_penalty": lambda x: round(float(x), 1),
        }

        for param, converter in param_defaults.items():
            value = config.get(param)
            try:
                setattr(
                    self,
                    param,
                    converter(value) if value not in (None, "") else None,
                )
            except (ValueError, TypeError):
                setattr(self, param, None)

        logger.debug(
            f"意图识别参数初始化: {self.temperature}, {self.max_tokens}, {self.top_p}, {self.frequency_penalty}"
        )

        model_key_msg = check_model_key("LLM", self.api_key)
        if model_key_msg:
            logger.bind(tag=TAG).error(model_key_msg)
        self.client = openai.OpenAI(api_key=self.api_key, base_url=self.base_url, timeout=custom_timeout)

    @staticmethod
    def normalize_dialogue(dialogue):
        """自动修复 dialogue 中缺失 content 的消息"""
        for msg in dialogue:
            if "role" in msg and "content" not in msg:
                msg["content"] = ""
        return dialogue

    def _apply_thinking_disabled(self, request_params: dict):
        """根据域名自动禁用思考模式"""
        parsed_url = urlparse(self.base_url)
        domain = parsed_url.netloc
        for disabled_domain, params in THINKING_DISABLED_DOMAINS.items():
            if disabled_domain in domain:
                request_params.setdefault("extra_body", {}).update(params)
                logger.bind(tag=TAG).info(f"为域名 {domain} 禁用思考模式，参数: {params}")
                break

    def _upstream_response(self, session_id, dialogue, **kwargs):
        dialogue = self.normalize_dialogue(dialogue)

        request_params = {
            "model": self.model_name,
            "messages": dialogue,
            "stream": True,
        }

        # 添加可选参数,只有当参数不为None时才添加
        optional_params = {
            "max_tokens": kwargs.get("max_tokens", self.max_tokens),
            "temperature": kwargs.get("temperature", self.temperature),
            "top_p": kwargs.get("top_p", self.top_p),
            "frequency_penalty": kwargs.get("frequency_penalty", self.frequency_penalty),
        }

        for key, value in optional_params.items():
            if value is not None:
                request_params[key] = value

        # 禁用思考模式
        self._apply_thinking_disabled(request_params)

        responses = self.client.chat.completions.create(**request_params)

        is_active = True
        try:            
            for chunk in responses:
                try:
                    delta = chunk.choices[0].delta if getattr(chunk, "choices", None) else None
                    content = getattr(delta, "content", "") if delta else ""
                except IndexError:
                    content = ""
                if content:
                    if "<think>" in content:
                        is_active = False
                        content = content.split("<think>")[0]
                    if "</think>" in content:
                        is_active = True
                        content = content.split("</think>")[-1]
                    if is_active:
                        yield content
        finally:
            responses.close()

    def _upstream_response_with_functions(self, session_id, dialogue, functions=None, **kwargs):
        dialogue = self.normalize_dialogue(dialogue)

        request_params = {
            "model": self.model_name,
            "messages": dialogue,
            "stream": True,
            "tools": functions,
        }

        optional_params = {
            "max_tokens": kwargs.get("max_tokens", self.max_tokens),
            "temperature": kwargs.get("temperature", self.temperature),
            "top_p": kwargs.get("top_p", self.top_p),
            "frequency_penalty": kwargs.get("frequency_penalty", self.frequency_penalty),
        }

        for key, value in optional_params.items():
            if value is not None:
                request_params[key] = value

        # 禁用思考模式
        self._apply_thinking_disabled(request_params)

        stream = self.client.chat.completions.create(**request_params)

        try:
            for chunk in stream:
                if getattr(chunk, "choices", None):
                    delta = chunk.choices[0].delta
                    content = getattr(delta, "content", "")
                    tool_calls = getattr(delta, "tool_calls", None)
                    yield content, tool_calls
                elif isinstance(getattr(chunk, "usage", None), CompletionUsage):
                    usage_info = getattr(chunk, "usage", None)
                    logger.bind(tag=TAG).info(
                        f"Token 消耗：输入 {getattr(usage_info, 'prompt_tokens', '未知')}，"
                        f"输出 {getattr(usage_info, 'completion_tokens', '未知')}，"
                        f"共计 {getattr(usage_info, 'total_tokens', '未知')}"
                    )
        finally:
            stream.close()

    # ------------------------------------------------------------------
    # AITOY 成本护栏：返回 True=允许付费调用；False=已拦截（不发请求）
    # ------------------------------------------------------------------
    def _aitoy_guard_allow(self, dialogue, mode):
        if circuit_open(AITOY_CIRCUIT_KIND):
            logger.bind(tag=TAG).error(f"[aitoy] LLM 熔断中（{mode}），本次付费请求未发出")
            return False
        try:
            ledger().reserve('llm_requests', 1)
            ledger().reserve('llm_chars', _aitoy_dialogue_chars(dialogue))
        except CostLimitError as error:
            logger.bind(tag=TAG).error(f"[aitoy] LLM 开发用量上限拦截（{mode}），本次付费请求未发出: {error}")
            return False
        return True

    def _aitoy_guard_stream(self, stream):
        try:
            for part in stream:
                yield part
        except CostLimitError:
            raise
        except Exception as error:
            text = redact(error)
            lowered = text.lower()
            if any(marker in lowered for marker in AITOY_BLOCK_MARKERS):
                block_circuit(AITOY_CIRCUIT_KIND, AITOY_CIRCUIT_SECONDS)
                logger.bind(tag=TAG).error(f"[aitoy] LLM 供应商错误触发熔断 {AITOY_CIRCUIT_SECONDS}s: {text}")
            else:
                logger.bind(tag=TAG).error(f"[aitoy] LLM 调用失败: {text}")
            raise

    def response(self, session_id, dialogue, **kwargs):
        if not self._aitoy_guard_allow(dialogue, 'chat'):
            return iter(())
        return self._aitoy_guard_stream(self._upstream_response(session_id, dialogue, **kwargs))

    def response_with_functions(self, session_id, dialogue, functions=None, **kwargs):
        if not self._aitoy_guard_allow(dialogue, 'functions'):
            return iter(())
        return self._aitoy_guard_stream(
            self._upstream_response_with_functions(session_id, dialogue, functions=functions, **kwargs)
        )
