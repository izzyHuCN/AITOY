"""
豆包流式语音识别 —— 火山引擎新版控制台的「单 Key」鉴权。

为什么需要这个文件：
上游（xinnan-tech/xiaozhi-esp32-server 0.9.6）只发送旧版鉴权头
`X-Api-App-Key` + `X-Api-Access-Key`。而火山引擎新版控制台签发的是一把
**单 Key**（形如 uuid），并且这把 Key 只对已授权的资源 ID 生效：
  - 用旧版头 + 新版资源 ID → 服务器返回
    `{"error":"resourceId volc.seedasr.sauc.duration is not allowed"}`
  - 用单 Key 头 → 握手 101 Switching Protocols 成功

本文件只替换鉴权头与请求体里的旧版 app 块，其余流程（连接、二进制帧、
结果解析）完全沿用上游实现，因此升级上游时只需确认基类仍是 ASRProvider。

启用方式（data/.config.yaml）：
    selected_module:
      ASR: DoubaoStreamASRApiKey
    ASR:
      DoubaoStreamASRApiKey:
        type: doubao_stream_apikey
        appid: ""                       # 单 Key 鉴权不需要 appid
        access_token: "<火山新版控制台的 API Key>"
        resource_id: volc.seedasr.sauc.duration
"""

import uuid

from core.providers.asr.doubao_stream import ASRProvider as _UpstreamProvider


class ASRProvider(_UpstreamProvider):
    """把鉴权头换成火山新版的单 Key 形式。"""

    def token_auth(self):
        # 新版控制台：单 Key + 资源 ID（连接追踪用随机 UUID）
        return {
            "X-Api-Key": self.access_token,
            "X-Api-Resource-Id": self.resource_id,
            "X-Api-Connect-Id": str(uuid.uuid4()),
        }

    def construct_request(self, reqid):
        # 上游请求体里的 app 块是给旧版鉴权用的，单 Key 模式下不需要
        # （官方示例的请求体只有 user / audio / request 三层）。
        req = super().construct_request(reqid)
        req.pop("app", None)
        return req
