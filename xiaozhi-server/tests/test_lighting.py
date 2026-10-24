"""Offline ASR routing and asynchronous device-call fixtures; no actual board access."""
import asyncio
import importlib.util
import json
from pathlib import Path
from queue import Queue
import sys
from threading import Event
from types import ModuleType, SimpleNamespace
from unittest import IsolatedAsyncioTestCase, TestCase, main
from enum import Enum

ROOT = Path(__file__).parents[1]
spec = importlib.util.spec_from_file_location("lighting", ROOT / "patches/aitoy_lighting.py")
lighting = importlib.util.module_from_spec(spec)
spec.loader.exec_module(lighting)


class Parsing(TestCase):
    def test_commands_and_asr_word_joining(self):
        for utterance in ("lighton", "light on", "lights on", "lighting on", "Turn on the lights!", "please lights on", "打开灯圈", "请开灯"):
            with self.subTest(utterance=utterance):
                self.assertEqual(lighting.parse_lighting_command(utterance), {"action": "on"})
        self.assertEqual(lighting.parse_lighting_command('lights off'), {"action": "off"})
        self.assertEqual(lighting.parse_lighting_command('redlight'), {"action": "static", "color": "red"})
        self.assertEqual(lighting.parse_lighting_command('blue light'), {"action": "static", "color": "blue"})
        self.assertEqual(lighting.parse_lighting_command('灯圈变紫色'), {"action": "static", "color": "purple"})
        self.assertEqual(lighting.parse_lighting_command('{"speaker":"Sam","content":"lights off"}'), {"action": "off"})
        self.assertEqual(lighting.parse_lighting_command('lighting brightness 50 percent'), {"action": "brightness", "brightness": 50})
        self.assertEqual(lighting.parse_lighting_command('灯圈亮度100%'), {"action": "brightness", "brightness": 100})
        self.assertEqual(lighting.parse_lighting_command('Lies off.'), {"action": "off"})
        self.assertIsNone(lighting.parse_lighting_command('白'))
        self.assertEqual(lighting.parse_lighting_command('白', in_context=True), {"action": "static", "color": "white"})
        self.assertEqual(lighting.parse_lighting_command('blue', in_context=True), {"action": "static", "color": "blue"})
        self.assertIsNone(lighting.parse_lighting_command('别变蓝色', in_context=True))

    def test_effect_commands_and_parameters(self):
        for utterance in ("alternating flash", "交替闪烁", "灯光交替闪烁", "alternating lights"):
            with self.subTest(utterance=utterance):
                self.assertEqual(lighting.parse_lighting_command(utterance), {"action": "alternating"})
        for utterance in ("running lights", "chase lights", "跑马灯", "流水灯"):
            with self.subTest(utterance=utterance):
                self.assertEqual(lighting.parse_lighting_command(utterance), {"action": "chase"})
        self.assertEqual(lighting.parse_lighting_command("reverse running lights"), {"action": "chase_reverse"})
        self.assertEqual(lighting.parse_lighting_command("反向流水"), {"action": "chase_reverse"})
        self.assertEqual(lighting.parse_lighting_command("heartbeat light"), {"action": "heartbeat"})
        self.assertEqual(lighting.parse_lighting_command("双闪"), {"action": "heartbeat"})
        self.assertEqual(lighting.parse_lighting_command("rainbow breathing"), {"action": "rainbow_breathe"})
        self.assertEqual(lighting.parse_lighting_command("呼吸变色"), {"action": "rainbow_breathe"})
        self.assertEqual(lighting.parse_lighting_command("strobe light"), {"action": "strobe"})
        self.assertEqual(lighting.parse_lighting_command("爆闪"), {"action": "strobe"})
        self.assertEqual(lighting.parse_lighting_command("split colors"), {"action": "split"})
        self.assertEqual(lighting.parse_lighting_command("双色分区"), {"action": "split"})
        # 双色口令必须带两个颜色；中文颜色字要归一成设备使用的英文名。
        for utterance in ("alternate red and blue", "alternating red and blue lights", "红蓝交替", "交替闪红蓝", "交替闪烁红和蓝"):
            with self.subTest(utterance=utterance):
                self.assertEqual(lighting.parse_lighting_command(utterance),
                                 {"action": "alternating", "color": "red", "color2": "blue"})
        for utterance in ("双色分区红蓝", "split red and blue", "split red and blue lights", "separate the lights red and blue"):
            with self.subTest(utterance=utterance):
                self.assertEqual(lighting.parse_lighting_command(utterance),
                                 {"action": "split", "color": "red", "color2": "blue"})
        for utterance, expected in (("闪三下", 3), ("闪5次", 5), ("flash 4 times", 4),
                                    ("blink the lights 2 times", 2), ("灯光闪2下", 2),
                                    ("flash three times", 3), ("blink five times", 5),
                                    ("flash twenty times", 20)):
            with self.subTest(utterance=utterance):
                self.assertEqual(lighting.parse_lighting_command(utterance), {"action": "flash_n", "repeat": expected})
        for utterance in ("flash 0 times", "闪99下"):
            with self.subTest(utterance=utterance):
                self.assertIsNone(lighting.parse_lighting_command(utterance))
        self.assertEqual(lighting.parse_lighting_command("faster lights"), {"action": "faster"})
        self.assertEqual(lighting.parse_lighting_command("灯圈慢一点"), {"action": "slower"})
        # 光说"快一点/慢一点"和单说颜色词一样，必须有灯光上文。
        self.assertIsNone(lighting.parse_lighting_command("快一点"))
        self.assertEqual(lighting.parse_lighting_command("快一点", in_context=True), {"action": "faster"})
        self.assertEqual(lighting.parse_lighting_command("slower", in_context=True), {"action": "slower"})

    def test_effect_words_never_hijack_chat(self):
        for utterance in ("run faster", "tell me a story about a running light", "我的心跳好快",
                          "the lights are pretty", "交替闪烁然后讲个故事", "为什么要爆闪", "别爆闪",
                          "灯光真漂亮", "what does heartbeat mean?", "flash 4 times then tell me a story"):
            with self.subTest(utterance=utterance):
                self.assertIsNone(lighting.parse_lighting_command(utterance))

    def test_negation_quotes_and_chat_never_execute(self):
        for utterance in ("don't turn the lights off", "Do not turn on the light", "别关灯", "不要变红色", '"lights off"', "what does light on mean?", "红灯是什么意思", "tell me a story about a blue light", "灯光真漂亮", "turn on the lights and tell me a story", "please don't turn the lights off", '{"content": null}'):
            with self.subTest(utterance=utterance):
                self.assertIsNone(lighting.parse_lighting_command(utterance))

    def test_language_isolation_and_hotwords(self):
        # en 人设不响应中文口令（回落普通聊天）。
        for utterance in ("开灯", "关灯", "红灯", "交替闪烁", "呼吸灯", "灯圈变紫色", "闪三下", "灯圈亮度100%"):
            with self.subTest(utterance=utterance):
                self.assertIsNone(lighting.parse_lighting_command(utterance, language="en-US"))
        # zh 人设不响应英文口令。
        for utterance in ("lights on", "lights off", "red light", "alternating flash",
                          "breathing mode", "flash 4 times", "lighting brightness 50 percent", "faster lights"):
            with self.subTest(utterance=utterance):
                self.assertIsNone(lighting.parse_lighting_command(utterance, language="zh-CN"))
        # 各自语言照常命中。
        self.assertEqual(lighting.parse_lighting_command("开灯", language="zh-CN"), {"action": "on"})
        self.assertEqual(lighting.parse_lighting_command("灯圈变紫色", language="zh-CN"), {"action": "static", "color": "purple"})
        self.assertEqual(lighting.parse_lighting_command("lights on", language="en-US"), {"action": "on"})
        # 西语复用英文表。
        self.assertEqual(lighting.parse_lighting_command("lights on", language="es-MX"), {"action": "on"})
        self.assertIsNone(lighting.parse_lighting_command("开灯", language="es-MX"))
        # 上下文短句按语言隔离（红 / red / 快一点）。
        self.assertEqual(lighting.parse_lighting_command("红", in_context=True, language="zh-CN"), {"action": "static", "color": "red"})
        self.assertIsNone(lighting.parse_lighting_command("红", in_context=True, language="en-US"))
        self.assertEqual(lighting.parse_lighting_command("red", in_context=True, language="en-US"), {"action": "static", "color": "red"})
        self.assertIsNone(lighting.parse_lighting_command("red", in_context=True, language="zh-CN"))
        self.assertEqual(lighting.parse_lighting_command("快一点", in_context=True, language="zh-CN"), {"action": "faster"})
        self.assertIsNone(lighting.parse_lighting_command("快一点", in_context=True, language="en-US"))
        # ASR 热词按语言取（es 复用 en）。
        self.assertIn("开灯", lighting.hotwords_for("zh-CN"))
        self.assertIn("lights on", lighting.hotwords_for("en-US"))
        self.assertIn("lights on", lighting.hotwords_for("es-MX"))
        self.assertNotIn("开灯", lighting.hotwords_for("en-US"))


def fake_module(name, **members):
    module = ModuleType(name)
    module.__dict__.update(members)
    sys.modules[name] = module


class Routing(IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        self.calls = []
        self.display_messages = []
        self.responses = []
        self.hold = None
        self.result = {"supported": True, "mode": "static", "color": "red", "brightness": 50, "error": "", "data_sent": True}
        self.logger = SimpleNamespace(bind=lambda **kwargs: self.logger, info=lambda *args: None, warning=lambda *args: None)
        self.client = SimpleNamespace(name_mapping={"self_light_ring_set": lighting.TOOL_NAME}, ready=True, lock=asyncio.Lock(), next_id=1)
        async def ready():
            return self.client.ready
        self.client.is_ready = ready
        async def call(conn, client, tool, args, timeout):
            request_id = client.next_id
            client.next_id += 1
            self.calls.append((request_id, tool, args))
            if self.hold:
                await self.hold.wait()
            return json.dumps(self.result)
        async def stt(conn, text):
            self.responses.append(text)
        self.saved = {}
        self.tts = SimpleNamespace(tts_text_queue=Queue(), store_tts_text=lambda sid, text: self.saved.update({sid: text}))
        self.conn = SimpleNamespace(intent_type="nointent", mcp_client=self.client, features={"mcp": True}, config={"selected_module": {"TTS": "tts"}, "TTS": {"tts": {"language": "en-US"}}}, logger=self.logger, sentence_id="old", client_abort=False, close_after_chat=False, stop_event=Event(), dialogue=SimpleNamespace(put=lambda message: None), tts=self.tts)
        async def send(message):
            self.display_messages.append(json.loads(message))
        self.conn.websocket = SimpleNamespace(send=send)
        self.conn.session_id = "fixture"
        fake_module("core.providers.tools.device_mcp.mcp_handler", call_mcp_tool=call)
        fake_module("core.handle.sendAudioHandle", send_stt_message=stt)
        fake_module("core.utils.dialogue", Message=lambda **kwargs: SimpleNamespace(**kwargs))
        fake_module("core.providers.tts.dto.dto", TTSMessageDTO=lambda **kwargs: SimpleNamespace(**kwargs), SentenceType=Enum("SentenceType", {"FIRST": "FIRST", "MIDDLE": "MIDDLE", "LAST": "LAST"}), ContentType=Enum("ContentType", {"ACTION": "ACTION", "TEXT": "TEXT"}))
        # Use the real per-reply budget implementation.
        budget_spec = importlib.util.spec_from_file_location("patches.aitoy_reply_limit", ROOT / "patches/aitoy_reply_limit.py")
        budget = importlib.util.module_from_spec(budget_spec)
        sys.modules[budget_spec.name] = budget
        budget_spec.loader.exec_module(budget)

    async def finish(self):
        await asyncio.gather(*list(getattr(self.conn, "_aitoy_lighting_tasks", [])))

    async def test_nointent_routes_and_reserved_ids_are_skipped(self):
        lighting.invalidate_lighting_reply(self.conn)
        self.assertTrue(await lighting.route_lighting_command(self.conn, "red light"))
        await self.finish()
        self.assertEqual(self.calls[0][0], 3)
        self.assertEqual(self.calls[0][2], {"action": "static", "color": "red"})
        self.assertEqual(self.responses, [])
        self.assertEqual(self.display_messages[0]['text'], 'red light')
        self.assertEqual(self.saved, {})
        self.assertTrue(self.tts.tts_text_queue.empty())
        self.assertFalse(self.conn.close_after_chat)

    async def test_receive_loop_returns_before_device_ack(self):
        self.hold = asyncio.Event()
        self.assertTrue(await asyncio.wait_for(lighting.route_lighting_command(self.conn, "red light"), 0.1))
        await asyncio.sleep(0)
        self.assertEqual(len(self.calls), 1)
        self.assertEqual(self.responses, [])
        self.hold.set()
        await self.finish()
        self.assertEqual(self.display_messages[0]['text'], 'red light')

    async def test_normal_chat_invalidates_late_confirmation(self):
        self.hold = asyncio.Event()
        await lighting.route_lighting_command(self.conn, "red light")
        await asyncio.sleep(0)
        lighting.invalidate_lighting_reply(self.conn)
        self.hold.set()
        await self.finish()
        self.assertEqual(self.responses, [])
        self.assertEqual(self.saved, {})

    async def test_missing_tool_keeps_original_chat(self):
        self.client.name_mapping = {}
        self.assertFalse(await lighting.route_lighting_command(self.conn, "red light"))
        self.assertEqual(self.calls, [])

    async def test_mismatch_or_no_data_is_not_success(self):
        for result in ({"supported": True, "data_sent": False}, {"supported": True, "data_sent": True, "mode": "off", "color": "red"}, {"supported": True, "data_sent": True, "mode": "static", "color": "blue"}):
            self.result = result
            lighting.invalidate_lighting_reply(self.conn)
            await lighting.route_lighting_command(self.conn, "red light")
            await self.finish()
            self.assertIn("Light control wasn't confirmed. Please try again.", self.saved.values())
        self.assertNotIn("Light command sent.", self.saved.values())

    async def test_followup_colour_is_control_only_in_recent_context(self):
        self.assertFalse(await lighting.route_lighting_command(self.conn, "red"))
        await lighting.route_lighting_command(self.conn, "red light")
        await self.finish()
        await lighting.route_lighting_command(self.conn, "red")
        await self.finish()
        self.assertEqual(len(self.calls), 2)
        self.conn._aitoy_light_context_until = 0
        self.assertFalse(await lighting.route_lighting_command(self.conn, "red"))

    async def test_ordinary_conversation_ends_colour_shorthand(self):
        await lighting.route_lighting_command(self.conn, "red light")
        await self.finish()
        self.assertFalse(await lighting.route_lighting_command(self.conn, "what colour do you like?"))
        self.assertFalse(await lighting.route_lighting_command(self.conn, "red"))

    async def test_no_tool_confirmation_in_normal_chat_context(self):
        messages = [{"role": "system", "content": "role"}, {"role": "user", "content": "hello"}]
        guarded = lighting.guard_lighting_chat_messages(self.conn, messages)
        self.assertEqual(len(messages), 2)
        self.assertIn("no light-control tool", guarded[1]['content'])
        self.client.name_mapping = {}
        self.assertEqual(lighting.guard_lighting_chat_messages(self.conn, messages), messages)

    async def test_streamed_fake_confirmation_is_blocked_before_tts(self):
        guard = lighting.NoToolConfirmationGuard(self.conn)
        output = "".join(guard.feed(part) for part in ("Light ", "command ", "sent.", " I changed your lights."))
        output += guard.feed(final=True)
        self.assertTrue(guard.blocked)
        self.assertNotIn("Light command sent", output)
        self.assertEqual(output, "Please say lights on, blue light, or lights off.")

    async def test_normal_chat_stream_preserved(self):
        guard = lighting.NoToolConfirmationGuard(self.conn)
        output = "".join(guard.feed(part) for part in ("A little ", "story.", " It began in snow.")) + guard.feed(final=True)
        self.assertEqual(output, "A little story. It began in snow.")

    async def test_two_colour_command_verifies_both_colours(self):
        self.result = {"supported": True, "mode": "alternating", "color": "red", "color2": "blue",
                       "interval_ms": 400, "repeat": 0, "brightness": 50, "error": "", "data_sent": True}
        self.conn.config["TTS"]["tts"]["language"] = "zh-CN"
        await lighting.route_lighting_command(self.conn, "交替闪红蓝")
        await self.finish()
        self.assertEqual(self.calls[0][2], {"action": "alternating", "color": "red", "color2": "blue"})
        self.assertEqual(self.responses, [])
        self.assertEqual(self.saved, {})
        self.assertTrue(self.tts.tts_text_queue.empty())

    async def test_two_colour_mismatch_is_not_success(self):
        self.result = {"supported": True, "mode": "alternating", "color": "red", "color2": "green",
                       "error": "", "data_sent": True}
        self.conn.config["TTS"]["tts"]["language"] = "zh-CN"
        await lighting.route_lighting_command(self.conn, "交替闪红蓝")
        await self.finish()
        self.assertIn("灯光变化没有收到确认，请再试一次。", self.saved.values())

    async def test_effect_and_flash_count_round_trip(self):
        self.result = {"supported": True, "mode": "flash_n", "color": "red", "color2": "", "repeat": 5,
                       "interval_ms": 150, "error": "", "data_sent": True}
        self.conn.config["TTS"]["tts"]["language"] = "zh-CN"
        await lighting.route_lighting_command(self.conn, "闪5下")
        await self.finish()
        self.assertEqual(self.calls[0][2], {"action": "flash_n", "repeat": 5})
        self.assertEqual(self.saved, {})

    async def test_speed_command_keeps_the_running_effect(self):
        self.result = {"supported": True, "mode": "chase", "color": "red", "color2": "", "repeat": 0,
                       "interval_ms": 70, "error": "", "data_sent": True}
        self.assertTrue(await lighting.route_lighting_command(self.conn, "faster light"))
        await self.finish()
        self.assertEqual(self.calls[0][2], {"action": "faster"})
        self.assertEqual(self.saved, {})

    async def test_speed_command_without_effect_is_not_success(self):
        self.result = {"supported": True, "data_sent": False, "mode": "static", "error": "no_active_effect"}
        await lighting.route_lighting_command(self.conn, "faster light")
        await self.finish()
        self.assertIn("Light control wasn't confirmed. Please try again.", self.saved.values())

    async def test_invalid_brightness_never_reaches_device(self):
        await lighting.route_lighting_command(self.conn, "lighting brightness 120")
        await self.finish()
        self.assertEqual(self.calls, [])
        self.assertNotIn("Light command sent.", self.saved.values())

    async def test_session_language_gates_routing(self):
        # en 会话里的中文口令不路由（回落普通聊天）；切到 zh 后照常执行。
        self.assertFalse(await lighting.route_lighting_command(self.conn, "开灯"))
        self.conn.config["TTS"]["tts"]["language"] = "zh-CN"
        self.assertTrue(await lighting.route_lighting_command(self.conn, "开灯"))
        await self.finish()
        self.assertEqual(self.calls[0][2], {"action": "on"})

    async def test_guard_message_follows_session_language(self):
        messages = [{"role": "system", "content": "role"}, {"role": "user", "content": "你好"}]
        self.conn.config["TTS"]["tts"]["language"] = "zh-CN"
        guarded = lighting.guard_lighting_chat_messages(self.conn, messages)
        self.assertIn("开灯", guarded[1]['content'])
        self.assertNotIn("no light-control tool", guarded[1]['content'])


if __name__ == "__main__":
    main()
