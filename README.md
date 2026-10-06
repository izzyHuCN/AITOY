# AITOY · 星优境鸿 ESP-Spot 玩偶项目总仓

本仓库是 **C:\AITOY 工作区里"项目自产"部分的版本化快照**（2026-10-06 首次入库）。

它**不是**一个可一键构建的完整工程 —— 三个子工程各自有独立仓库（见下表），vendor SDK、构建产物与**全部密钥**都不入库。

## 仓库地图

| 目录 | 内容 | 说明 |
|---|---|---|
| `docs/` | `STATUS.md`（现役数字/批次/铁律）、`真源索引.md`（真源表+读它的脚本+已知坑） | 先看这两个 |
| `tools/` | 硬件探测、档位/人设/一致性对账、压测与真机验收脚本 | 真源：`tools/touch-profiles.txt`、`tools/touch-levels.txt` |
| `doll-voice/` | 50 角色 × 三语语音包源（`voices.json` + 每角色 `lines.json`/`persona.txt`/`ogg`）、打包与试听脚本、29 张审计 CSV | 语音真源 |
| `doll-product/` | 产品/报价/成本/云对话方案（内部） | |
| `筛选工程_交接/` | 按 SKU 精简语音包的方案 + 复核（`07_复核_20261006_现状差量.md`），当前**搁置** | |
| `deploy/` | 上云四阶段脚本 + 云端 4 容器编排 + 上云指南 | 密钥走本地 `.env`（不入库） |
| `xiaozhi-server/` | 智控台/语音服务端的本地栈、补丁（火山单 Key 鉴权、PCM 后期、音色配方 `patches/voice_fx.json` 135 条） | DB 数据卷与种子 SQL 不入库 |
| `app/` | App 侧文档（00~06、CLAUDE、进度与交接）+ 机器狗 Arduino 工程 `robotdog/ToyDogUnified_ESP32S3/` | Flutter 工程另有仓库 |
| `_dist/` | 交付 APK（`xingyou-app-v0.1.0-release-20261003.apk`） | |
| `_archive/` | 历史文档、失效脚本、**两个保证不丢的快照**：`esp-spot_doll-productization-20261006.bundle`、`esp-idf-5.5-local-patch-20261006.patch` | |
| `BGM素材/`、`christmas-assets/` | BGM 源与试听/审计数据 | |
| `_tmp/` | 草稿区（交付 PDF 渲染、docgen、嘉立创工程、筛选脚本） | 可清，但里面有交付 PDF |
| 根目录 | 交接文档、开发指南、上云/规模方案、测试板台账、人设与烧录 CSV、构建/烧录 `.bat`、`doll-test-21.ps1` | |

## 不在本仓库的三个子工程

| 子工程 | 位置 | 备份方式 |
|---|---|---|
| Flutter App | `app/flutter_app/`（本仓库忽略） | 独立私有库 **github.com/izzyHuCN/xingyou_app**（`master` @ `1e54832`，151 测试全绿） |
| ESP-Spot 固件（玩偶产品化） | `esp-spot/`（本仓库忽略） | 上游 Gitee `esp-friends/esp-spot` + 本地分支 `aitoy/doll-productization` @ `b4afabb`，快照 bundle 在 `_archive/`。**不要推上游仓库** |
| ESP-IDF 5.5.5 | `esp-idf-5.5/`（本仓库忽略） | 上游 `release/v5.5`；本机改动（FreeRTOS `xTaskCreateRestrictedPinnedToCore` 等 4 文件）快照在 `_archive/esp-idf-5.5-local-patch-20261006.patch` |

从 bundle 恢复固件（含全部产品化改动）：

```bash
git clone C:/AITOY/_archive/esp-spot_doll-productization-20261006.bundle esp-spot-restored
git -C esp-spot-restored checkout aitoy/doll-productization
```

## 密钥与机密材料（**不在本仓库**）

全部明文密钥集中在 **`C:\Users\26922\.aitoy-secrets\`**（仅当前用户可读）：

- `项目密钥清单.md` —— 火山单 Key / DeepSeek / 百炼 DashScope / 智控台 `server.secret` / MySQL·Redis 口令 / SSH 私钥说明 / 备用 LLM Key（2026-10-06 从交接文档 §3.1 移出）
- `android-keystore-password.txt` —— Android 签名口令（与 `app/flutter_app/android/key.properties` 一致）
- `_archive/seed_agents.backup-20260926.sql` —— 含 36 处明文 Key 的历史种子 SQL

另：`deploy/.env`、`xiaozhi-server/.env`(DB/Redis 口令)、`xiaozhi-server/seed_agents*.sql`、`xiaozhi-server/data/.config.yaml`、`deploy/keys/aitoy_cloud`(SSH 私钥)、`xiaozhi-server/mysql/`、`app/flutter_app/android/*.jks` 均由 `.gitignore` 排除。**交接文档 §3.1 表里的值已脱敏为指针。**

## 维护约定（详见 `docs/STATUS.md` §7 铁律）

1. 写 `.ps1` 必须 **UTF-8 带 BOM + LF**（门：`tools/ps1-bom-check.ps1`）。
2. `build/` 产物与 `.mimosa/` 不进工作区（已搬到 `C:\AITOY-quarantine-20261006`）。
3. 三个子仓库各有本地改动，别对工作区跑 `git checkout .` / `git clean -fd`。
4. 文档与脚本里的数字要以真源为准（门：`tools/check-docs-consistency.ps1`）。