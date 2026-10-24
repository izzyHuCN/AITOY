"""AITOY 覆盖版：core/providers/asr/qwen3_asr_flash.py（上游 + 成本护栏）。

上游 1:1 保留（仅把 speech_to_text 改名 _aitoy_upstream_speech_to_text，并在其 except 里
把日志改成"脱敏 + 额度类错误熔断"），请求构造、asr_options、流式解析全部不变。
新增（本文件）：付费识别前按音频毫秒预留到同一账本（kind=qwen_asr_ms）；熔断打开或超限时
直接返回 ("", file_path)、不调用 dashscope；没有音频文件时不计量。

生效方式：docker-compose.cloud.yml bind-mount -> core/providers/asr/qwen3_asr_flash.py:ro

2026-10-13 候选 5：把同步阻塞的 DashScope 调用整体移入 asyncio.to_thread（丢音定位修复）。
"""
import os
from typing import Optional, Tuple, List
import asyncio
import threading
import dashscope

# AITOY 成本护栏（2026-10-11）：只在付费调用前后加计量/熔断/脱敏，不改上游请求构造。
from patches.aitoy_cost_guard import (
    CostLimitError,
    block_circuit,
    circuit_open,
    ledger,
    redact,
)
from config.logger import setup_logging
from core.providers.asr.base import ASRProviderBase
from core.providers.asr.dto.dto import InterfaceType

tag = __name__
logger = setup_logging()

AITOY_CIRCUIT_KIND = 'qwen_asr'
AITOY_CIRCUIT_SECONDS = 60
AITOY_MIN_RESERVE_MS = 5000
AITOY_OPUS_FRAME_MS = 60

# 2026-10-12 并发修复：DashScope SDK 的「上传音频 + 取上传证书」走进程级共享状态，实测 3 台 es
# 板同时说话时「独跑 3/3 全绿、并发 1/3」（另两台拿到空文本或乱码）。这里把「SDK 调用 + 拉流」
# 整体串行化；代价是该 provider 的 ASR 依次执行（3 台并发时每台多等 1–3s）。
_DS_LOCK = threading.Lock()
# 命中即熔断（默认 60s）的供应商错误特征：额度/欠费/鉴权/限流
AITOY_BLOCK_MARKERS = (
    'error code: 401', 'error code: 402', 'error code: 403', 'error code: 429',
    'insufficient', 'unauthorized', 'invalid api key', 'authentication',
    'permission denied', 'rate limit', 'quota', 'arrearage', 'access denied',
)


def _aitoy_audio_ms(opus_data):
    """opus 帧长固定 60ms（core/utils/audioRateController.py），用帧数估音频毫秒。"""
    try:
        return max(0, len(opus_data or [])) * AITOY_OPUS_FRAME_MS
    except Exception:
        return 0


class ASRProvider(ASRProviderBase):
    def __init__(self, config: dict, delete_audio_file: bool):
        super().__init__()
        # 音频文件上传类型，流式文本识别输出
        self.interface_type = InterfaceType.NON_STREAM
        """Qwen3-ASR-Flash ASR初始化"""
        
        # 配置参数
        self.api_key = config.get("api_key")
        if not self.api_key:
            raise ValueError("Qwen3-ASR-Flash 需要配置 api_key")
            
        self.model_name = config.get("model_name", "qwen3-asr-flash")
        self.output_dir = config.get("output_dir", "./audio_output")
        self.delete_audio_file = delete_audio_file
        
        # ASR选项配置
        self.enable_lid = config.get("enable_lid", True)  # 自动语种检测
        self.enable_itn = config.get("enable_itn", True)  # 逆文本归一化
        self.language = config.get("language", None)  # 指定语种，默认自动检测
        self.context = config.get("context", "")  # 上下文信息，用于提高识别准确率
        
        # 确保输出目录存在
        os.makedirs(self.output_dir, exist_ok=True)

    # ------------------------------------------------------------------
    # AITOY 成本护栏入口：计量/熔断不通过时一律不调用 dashscope
    # ------------------------------------------------------------------
    async def speech_to_text(
        self, opus_data: List[bytes], session_id: str, artifacts=None
    ) -> Tuple[Optional[str], Optional[str]]:
        file_path = getattr(artifacts, "file_path", None) if artifacts is not None else None
        temp_path = getattr(artifacts, "temp_path", None) if artifacts is not None else None
        if not temp_path:
            # 与上游一致：没有音频文件就没有付费识别，不计费
            return "", file_path
        if circuit_open(AITOY_CIRCUIT_KIND):
            logger.bind(tag=tag).error(
                f"[aitoy] Qwen ASR 熔断中，本次付费识别未发出（kind={AITOY_CIRCUIT_KIND}）"
            )
            return "", file_path
        try:
            await asyncio.to_thread(
                ledger().reserve,
                'qwen_asr_ms',
                max(AITOY_MIN_RESERVE_MS, _aitoy_audio_ms(opus_data) + 1),
            )
        except CostLimitError as error:
            logger.bind(tag=tag).error(f"[aitoy] Qwen ASR 开发用量上限拦截，本次付费识别未发出: {error}")
            return "", file_path
        return await self._aitoy_upstream_speech_to_text(opus_data, session_id, artifacts)

    def _aitoy_blocking_recognize(self, messages, asr_options) -> str:
        """同步阻塞的 DashScope 调用 + 拉流；只由 _aitoy_upstream_speech_to_text
        通过 asyncio.to_thread 调用，绝不直接在事件循环里执行（2026-10-13）。"""
        dashscope.api_key = self.api_key
        with _DS_LOCK:
            response = dashscope.MultiModalConversation.call(
                model=self.model_name,
                messages=messages,
                result_format="message",
                asr_options=asr_options,
                stream=True
            )
            full_text = ""
            for chunk in response:
                try:
                    text = chunk["output"]["choices"][0]["message"]["content"][0]["text"]
                    full_text = text.strip()
                except Exception:
                    pass
        return full_text

    def prefers_temp_file(self) -> bool:
        return True

    def requires_file(self) -> bool:
        return True

    async def _aitoy_upstream_speech_to_text(
        self, opus_data: List[bytes], session_id: str, artifacts=None
    ) -> Tuple[Optional[str], Optional[str]]:
        """将语音数据转换为文本"""
        temp_file_path = None
        file_path = None
        try:
            if artifacts is None:
                return "", None
            temp_file_path = artifacts.temp_path
            file_path = artifacts.file_path
            if not temp_file_path:
                return "", file_path
            # 构造请求消息
            messages = [
                {
                    "role": "user",
                    "content": [
                        {"audio": temp_file_path}
                    ]
                }
            ]
            
            # 如果有上下文信息，添加system消息
            if self.context:
                messages.insert(0, {
                    "role": "system", 
                    "content": [
                        {"text": self.context}
                    ]
                })
            
            # 准备ASR选项
            asr_options = {
                "enable_lid": self.enable_lid,
                "enable_itn": self.enable_itn
            }
            
            # 如果指定了语种，添加到选项中
            if self.language:
                asr_options["language"] = self.language
            
            # 2026-10-13（验收轮 1b 丢音定位）：整段同步调用移出事件循环。
            # 依据：core/providers/asr/base.py 的 handle_voice_stop 在主事件循环上
            # await speech_to_text，而 dashscope 的「上传 + 取证书 + 拉流」全是同步阻塞
            # （实测单次 ~1.8–2.5s）。3 台 es 板同时说话时，事件循环被反复占用 2s，
            # 其余 7 路（豆包流式 ASR）的音频收发被拖住，豆包服务端报
            # "Timed out waiting for the next audio" —— 即验收轮 1b 的 ~11% 稳态丢音。
            # 语义不变：_DS_LOCK 串行化保留（连同加锁一起挪进工作线程），请求构造不变。
            full_text = await asyncio.to_thread(
                self._aitoy_blocking_recognize, messages, asr_options
            )
            return full_text, file_path
                
        except Exception as error:
            text = redact(error)
            lowered = text.lower()
            if any(marker in lowered for marker in AITOY_BLOCK_MARKERS):
                block_circuit(AITOY_CIRCUIT_KIND, AITOY_CIRCUIT_SECONDS)
                logger.bind(tag=tag).error(
                    f"[aitoy] Qwen ASR 供应商错误触发熔断 {AITOY_CIRCUIT_SECONDS}s: {text}"
                )
            else:
                logger.bind(tag=tag).error(f"语音识别失败: {text}")
            return "", file_path
