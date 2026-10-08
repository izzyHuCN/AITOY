# ---------------------------------------------------------------------------
# AITOY 本地补丁（2026-10-06）：从运行中的镜像 1:1 取出
#   /opt/xiaozhi-esp32-server/core/handle/receiveAudioHandle.py
#   upstream md5 = c62370dd39ce3d0e6480c953e56896dd（179 行）
# 只有一处改动：5 处 conn.tts.tts_audio_queue.put(...) -> _queue_tts(conn, ...)。
# 为什么：早于 TTS 初始化的路径（check_bind_device 的绑定码提示音、告别语）在
# conn.tts 还是 None 时抛 AttributeError: 'NoneType' object has no attribute
# 'tts_audio_queue'，被 asyncio 记成 "Task exception was never retrieved"，
# 那条会话静默失败（设备听不到提示音）。实测 50 分钟内 3 次（见 docs\STATUS.md 铁律 23）。
# 生效方式：docker-compose.yml / docker-compose.full.yml 的 bind-mount（:ro），
# 改完要 recreate 容器（docker compose up -d xiaozhi-esp32-server）。
# 上游换镜像后：md5 变了就重取本文件、把同一个 diff 再套一遍。
# ---------------------------------------------------------------------------
import time
import json
import asyncio
from typing import TYPE_CHECKING

if TYPE_CHECKING:
    from core.connection import ConnectionHandler
from core.utils.util import audio_to_data
from core.handle.abortHandle import handleAbortMessage
from core.handle.intentHandler import handle_user_intent
from core.utils.output_counter import check_device_output_limit
from core.handle.sendAudioHandle import send_stt_message, SentenceType

TAG = __name__


def _queue_tts(conn, item) -> bool:
    """把一段音频排进 TTS 队列；conn.tts 还没初始化时安全跳过（AITOY 2026-10-06 修）。

    返回 True = 真的排进去了；False = TTS 还没就绪，本次提示音放弃（不抛异常）。
    """
    tts = getattr(conn, "tts", None)
    if tts is None or getattr(tts, "tts_audio_queue", None) is None:
        return False
    tts.tts_audio_queue.put(item)
    return True


async def handleAudioMessage(conn: "ConnectionHandler", pcm_frame):
    # 当前片段是否有人说话
    have_voice = conn.vad.is_vad(conn, pcm_frame)
    # 如果设备刚刚被唤醒，短暂忽略VAD检测
    if hasattr(conn, "just_woken_up") and conn.just_woken_up:
        have_voice = False
        # 设置一个短暂延迟后恢复VAD检测
        if not hasattr(conn, "vad_resume_task") or conn.vad_resume_task.done():
            conn.vad_resume_task = asyncio.create_task(resume_vad_detection(conn))
        return
    # 服务端AEC功能需要实时触发打断
    if conn.client_aec and have_voice:
        if conn.client_is_speaking and conn.client_listen_mode != "manual":
            await handleAbortMessage(conn)
    # 设备长时间空闲检测，用于say goodbye
    await no_voice_close_connect(conn, have_voice)
    # 接收音频
    await conn.asr.receive_audio(conn, pcm_frame, have_voice)


async def resume_vad_detection(conn: "ConnectionHandler"):
    # AITOY 2026-10-07（B3 / 用户第 4、6 条）：原来是 2 秒。
    # 语义是"刚被唤醒后短暂忽略 VAD"，防止设备自己播的唤醒应答被当成用户说话；
    # 但 2 秒太长：孩子叫完名字紧接着说下一句（"给我讲个故事"）会被整段丢掉，
    # 表现成"叫了名字它不回、或者要叫两次"。唤醒应答现在是本地 clip（不等云端），
    # 所以 0.3 秒足够盖住尾音，又不吃孩子的第一句。
    await asyncio.sleep(0.3)
    conn.just_woken_up = False


async def startToChat(conn: "ConnectionHandler", text):
    # 检查输入是否是JSON格式（包含说话人信息）
    speaker_name = None
    actual_text = text

    try:
        # 尝试解析JSON格式的输入
        if text.strip().startswith("{") and text.strip().endswith("}"):
            data = json.loads(text)
            if "speaker" in data and "content" in data:
                speaker_name = data["speaker"]
                actual_content = data["content"]
                conn.logger.bind(tag=TAG).info(f"解析到说话人信息: {speaker_name}")

                # 仅在该说话人首次出现时保留 {"speaker":...} JSON，让模型自然称呼一次；
                # 后续轮降为纯文本，避免每轮重复出现名字诱导模型反复称呼
                if speaker_name not in conn.introduced_speakers:
                    conn.introduced_speakers.add(speaker_name)
                    actual_text = text
                else:
                    actual_text = actual_content
    except (json.JSONDecodeError, KeyError):
        # 如果解析失败，继续使用原始文本
        pass

    # 保存说话人信息到连接对象
    if speaker_name:
        conn.current_speaker = speaker_name
    else:
        conn.current_speaker = None

    if conn.need_bind:
        await check_bind_device(conn)
        return

    # 如果当日的输出字数大于限定的字数
    if conn.max_output_size > 0:
        if check_device_output_limit(
            conn.headers.get("device-id"), conn.max_output_size
        ):
            await max_out_size(conn)
            return

    # manual 模式下不打断正在播放的内容
    if conn.client_is_speaking and conn.client_listen_mode != "manual":
        await handleAbortMessage(conn)

    # 首先进行意图分析，使用实际文本内容
    intent_handled = await handle_user_intent(conn, actual_text)

    if intent_handled:
        # 如果意图已被处理，不再进行聊天
        return

    # 意图未被处理，继续常规聊天流程，使用实际文本内容
    await send_stt_message(conn, actual_text)

    # 准备开始新会话
    conn.client_abort = False

    conn.executor.submit(conn.chat, actual_text)


async def no_voice_close_connect(conn: "ConnectionHandler", have_voice):
    if have_voice:
        conn.last_activity_time = time.time() * 1000
        return
    # 只有在已经初始化过时间戳的情况下才进行超时检查
    if conn.last_activity_time > 0.0:
        no_voice_time = time.time() * 1000 - conn.last_activity_time
        close_connection_no_voice_time = int(
            conn.config.get("close_connection_no_voice_time", 120)
        )
        if (
            not conn.close_after_chat
            and no_voice_time > 1000 * close_connection_no_voice_time
        ):
            conn.close_after_chat = True
            conn.client_abort = False
            end_prompt = conn.config.get("end_prompt", {})
            if end_prompt and end_prompt.get("enable", True) is False:
                conn.logger.bind(tag=TAG).info("结束对话，无需发送结束提示语")
                await conn.close()
                return
            # 2026-10-07 用户口径：时间只能"提醒"，不能因为静默就把对话用一段告别硬切掉。
            # 提醒交给 150 套人设/系统提示词里的时间规则去做；这里静默关闭、不播任何话。
            conn.logger.bind(tag=TAG).info("静默超时：静默关闭会话（不发告别语）")
            await conn.close()
            return


async def max_out_size(conn: "ConnectionHandler"):
    # 播放超出最大输出字数的提示
    conn.client_abort = False
    # 2026-10-07 用户口径：超过 500 字上限时不要冒出一句"要忙/再见"把对话切掉，
    # 只轻轻收个尾、并且**继续待命**（原来这句固定告别 + close_after_chat=True，
    # 正是用户听到的那句"台湾女声"。台词改成角色口吻，会话不关。）
    text = "这一段我先悄悄收个尾，你还想听就再叫我一声，我一直在。"
    await send_stt_message(conn, text)
    file_path = "config/assets/max_output_size.wav"
    opus_packets = await audio_to_data(file_path)
    _queue_tts(conn, (SentenceType.LAST, opus_packets, text))
    conn.close_after_chat = False   # 2026-10-07：超长只收尾，不结束会话


async def check_bind_device(conn: "ConnectionHandler"):
    if conn.bind_code:
        # 确保bind_code是6位数字
        if len(conn.bind_code) != 6:
            conn.logger.bind(tag=TAG).error(f"无效的绑定码格式: {conn.bind_code}")
            text = "绑定码格式错误，请检查配置。"
            await send_stt_message(conn, text)
            return

        text = f"请登录控制面板，输入{conn.bind_code}，绑定设备。"
        await send_stt_message(conn, text)

        # 播放提示音
        music_path = "config/assets/bind_code.wav"
        opus_packets = await audio_to_data(music_path)
        _queue_tts(conn, (SentenceType.FIRST, opus_packets, text))

        # 逐个播放数字
        for i in range(6):  # 确保只播放6位数字
            try:
                digit = conn.bind_code[i]
                num_path = f"config/assets/bind_code/{digit}.wav"
                num_packets = await audio_to_data(num_path)
                _queue_tts(conn, (SentenceType.MIDDLE, num_packets, None))
            except Exception as e:
                conn.logger.bind(tag=TAG).error(f"播放数字音频失败: {e}")
                continue
        _queue_tts(conn, (SentenceType.LAST, [], None))
    else:
        # 播放未绑定提示
        conn.client_abort = False
        text = f"没有找到该设备的版本信息，请正确配置 OTA地址，然后重新编译固件。"
        await send_stt_message(conn, text)
        music_path = "config/assets/bind_not_found.wav"
        opus_packets = await audio_to_data(music_path)
        _queue_tts(conn, (SentenceType.LAST, opus_packets, text))
