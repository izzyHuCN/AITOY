import os
import json
import uuid
import subprocess
import edge_tts
from datetime import datetime
from pathlib import Path
from core.providers.tts.base import TTSProviderBase

# ===================================================================
# AITOY 定制：让"对话时的声音"与"触摸时的本地语音包"完全一致
#
# 本地包（doll-voice\make-pack-tts.ps1）用 ffmpeg 做了三件事：
#   1) aecho           —— 幽灵角色的回声（可选）
#   2) rubberband      —— 角色变调（南瓜怪 0.68 / 鸭子 1.28 / 小孩 0.88 …）
#   3) loudnorm -18    —— 响度对齐
# 云端 EdgeTTS 原生只能表达 rate/volume/pitch(Hz)：做不了回声，用 Hz 近似的变调
# 也和 rubberband 的音色对不上（会一耳朵听出"两副嗓子"）。
# 所以这里在音频生成后套用**同一条滤镜链**，按 (voice, rate) 去 voice_fx.json 查配方。
#
# 挂载方式（docker-compose.yml）：
#   ./patches/edge_tts_postprocess.py -> /opt/xiaozhi-esp32-server/core/providers/tts/edge.py:ro
#   ./patches/voice_fx.json           -> /opt/xiaozhi-esp32-server/patches/voice_fx.json:ro
# 说明：本文件是**上游 edge.py 的替换品**，接口与上游保持一致；只有"写盘后多做一道
# ffmpeg"是新增逻辑。上游升级后需要重新对照一次（文件很短）。
# ===================================================================

RECIPE_PATH = os.environ.get("AITOY_VOICE_FX", "/opt/xiaozhi-esp32-server/patches/voice_fx.json")


def _load_recipes():
    try:
        with open(RECIPE_PATH, encoding="utf-8") as f:
            data = json.load(f)
        return data.get("recipes", []), float(data.get("loudness", -18))
    except Exception as exc:  # 配方缺失不该让语音服务起不来
        print("[aitoy] 读取 %s 失败，跳过后期处理：%s" % (RECIPE_PATH, exc))
        return [], -18.0


def build_filter(voice, rate, recipes, loudness):
    """按 (voice, rate) 精确匹配配方；没有配方也至少做响度归一，保证音量一致。"""
    pitch, fx = 1.0, ""
    for r in recipes:
        if r.get("voice") == voice and int(r.get("rate", 0)) == int(rate):
            pitch = float(r.get("pitch", 1.0))
            fx = r.get("fx", "") or ""
            break
    chain = []
    if fx:
        chain.append(fx)
    if abs(pitch - 1.0) > 1e-9:
        chain.append("rubberband=pitch=%s:formant=shifted" % pitch)
    chain.append("loudnorm=I=%s:TP=-1.5:LRA=11" % loudness)
    return ",".join(chain)


class TTSProvider(TTSProviderBase):
    TTS_PARAM_CONFIG = [
        ("ttsVolume", "volume", 0, 100, 50, int),
        ("ttsRate", "speech_rate", -100, 100, 0, int),
        ("ttsPitch", "pitch_rate", -100, 100, 0, int),
    ]

    def __init__(self, config, delete_audio_file):
        super().__init__(config, delete_audio_file)
        if config.get("private_voice"):
            self.voice = config.get("private_voice")
        else:
            self.voice = config.get("voice")
        self.audio_file_type = config.get("format", "mp3")

        volume = config.get("volume", "50")
        self.volume = int(volume) if volume else 50

        speech_rate = config.get("rate", "0")
        self.speech_rate = int(speech_rate) if speech_rate else 0

        pitch_rate = config.get("pitch", "0")
        self.pitch_rate = int(pitch_rate) if pitch_rate else 0

        # 应用百分比调整
        self._apply_percentage_params(config)

        self.edge_rate = f"{self.speech_rate:+}%"
        self.edge_volume = f"{self.volume:+}%"
        self.edge_pitch = f"{self.pitch_rate:+}Hz"

        # AITOY：本地语音包同款后期链
        self.recipes, self.loudness = _load_recipes()

    def generate_filename(self, extension=".mp3"):
        return os.path.join(
            self.output_file,
            f"tts-{datetime.now().date()}@{uuid.uuid4().hex}{extension}",
        )

    def _log(self, level, msg):
        logger = getattr(self, "logger", None)
        if logger is not None:
            try:
                getattr(logger, level)(msg)
                return
            except Exception:
                pass
        print(msg)

    def _checked_path(self, candidate):
        """只允许在本 provider 自己配置的输出目录内操作（防异常路径逃逸）。"""
        root = Path(self.output_file).resolve()
        target = Path(candidate).resolve()
        if root != target and root not in target.parents:
            raise ValueError("refusing to touch a path outside the output dir: %s" % target)
        return target

    def _fx_scratch_path(self):
        """本 provider 输出目录内的临时文件（过滤链需要真实文件才能喂给 ffmpeg）。"""
        folder = Path(self.output_file).resolve()
        folder.mkdir(parents=True, exist_ok=True)
        return folder / ("tts-fx-%s.mp3" % uuid.uuid4().hex)

    def _process_bytes(self, payload):
        """实时对话走的是"返回字节"这条路（base.py 里 text_to_speak(text, None)），
        所以这一支也必须过一遍滤镜链，否则对话听到的是没变调/没回声的原声。"""
        scratch = self._fx_scratch_path()
        try:
            scratch.write_bytes(payload)
            self._apply_aitoy_filter(scratch)
            return scratch.read_bytes()
        finally:
            if scratch.exists():
                try:
                    scratch.unlink()
                except OSError:
                    pass

    def _apply_aitoy_filter(self, target):
        """就地套用与本地包相同的滤镜链；失败只记录，不影响主流程。"""
        try:
            af = build_filter(self.voice, self.speech_rate, self.recipes, self.loudness)
        except Exception as exc:
            self._log("warning", "[aitoy] 组装滤镜失败：%s" % exc)
            return
        tmp = target.with_suffix(target.suffix + ".aitoy.mp3")
        try:
            subprocess.run(
                ["ffmpeg", "-y", "-v", "error", "-i", str(target), "-af", af,
                 "-c:a", "libmp3lame", "-b:a", "64k", "-ar", "24000", "-ac", "1", str(tmp)],
                check=True, timeout=30,
            )
            os.replace(str(tmp), str(target))
            self._log("info", "[aitoy] 后期处理已应用 voice=%s rate=%s af=%s"
                      % (self.voice, self.speech_rate, af))
        except Exception as exc:
            self._log("warning", "[aitoy] 后期处理失败（保留原声）：%s" % exc)
            if tmp.exists():
                try:
                    tmp.unlink()
                except OSError:
                    pass

    async def text_to_speak(self, text, output_file):
        try:
            communicate = edge_tts.Communicate(
                text,
                voice=self.voice,
                rate=self.edge_rate,
                volume=self.edge_volume,
                pitch=self.edge_pitch,
            )
            if output_file:
                target = self._checked_path(output_file)
                target.parent.mkdir(parents=True, exist_ok=True)

                # 流式收流后一次性落盘（语音回复只有几十 KB，无需边收边写）
                audio = bytearray()
                async for chunk in communicate.stream():
                    if chunk["type"] == "audio":  # 只处理音频数据块
                        audio += chunk["data"]
                target.write_bytes(bytes(audio))

                self._apply_aitoy_filter(target)
            else:
                # 返回音频二进制数据
                audio_bytes = b""
                async for chunk in communicate.stream():
                    if chunk["type"] == "audio":
                        audio_bytes += chunk["data"]
                return self._process_bytes(audio_bytes)
        except Exception as e:
            error_msg = f"Edge TTS请求失败: {e}"
            raise Exception(error_msg)  # 抛出异常，让调用方捕获
