# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 这是什么

`C:\AITOY\app\` 是**星优境鸿科技 C 端 App 的「接手包 + Flutter 骨架」**，不是成品代码库。

- 产品：把公司两条在售产品线（**AI 毛绒玩偶** / **AI 智能机器狗**）搬进手机 App——蓝牙直连给玩偶配网，绑定后看云端对话历史与记忆；机器狗线做**手机 BLE 遥控**（2026-10-05 落地，见「机器狗遥控」一节）。
- 现状（2026-10-05）：**M0～M1 已真机验证通过；M2/M3/M4/M5 的 App 侧大部完成；机器狗 BLE 遥控 App 侧完成（未上硬件）**。页面全部为真实实现，**没有空壳页**。详见「里程碑与当前进度」。
- `flutter_app/` 的 `lib/` 是**手写**的；`android/`、`ios/` 平台目录已于 2026-09-29 用「临时目录 `flutter create` 后拷回」的方式补齐（**从未在本工程内直接跑过 `flutter create .`**）。
- `flutter_app/` 是 git 仓库，**已推送 GitHub 私有仓库**：`https://github.com/izzyHuCN/xingyou_app`（2026-09-30 建）。仓库根 `C:\AITOY\app\` 仍不是 git 仓库。
- ⚠️ 本机全局 git 有 `url.https://ghfast.top/....insteadOf https://github.com/` 镜像重写（国内加速）——它**只适合公开仓库的匿名 fetch；带认证的操作（私有仓库）全走不通**。本仓库的统一做法（**别当脏改动清掉**）：
  - remote 的 fetch/push URL 都写成 `https://izzyHuCN@github.com/...`（**去掉 `https://github.com/` 前缀写法**，从而绕过 insteadOf 重写）；
  - 网络会波动（代理软件时开时关）：**push 失败时两个方向都试** ——
    `git config --unset http.proxy` 试直连；直连不通再加回
    `git config http.proxy http://127.0.0.1:7897`（端口以本机代理软件为准）。
  - `gh auth setup-git` 提供凭据（token 在系统 keyring，不进 git 配置）。
  - 报 `Could not connect` 先查代理软件开着没、再查直连通不通。

### 本机构建环境（2026-09-29 装好，均已写入 User 级环境变量）

| 组件 | 位置 / 值 |
|---|---|
| Flutter | `C:\flutter`（3.47.5 stable / Dart 3.13.4），`bin` 已在 PATH |
| Android SDK | `C:\Android\Sdk`（platforms android-34/35/36、build-tools 36/37、**NDK 28.2.13676358**、CMake 3.22.1） |
| JDK | `C:\Program Files\Android\openjdk\jdk-21.0.8`（`JAVA_HOME` 已指向它） |
| 镜像 | `PUB_HOSTED_URL`/`FLUTTER_STORAGE_BASE_URL` 指国内源；Gradle 发行版走腾讯镜像、Maven 走阿里云 |

⚠️ **官方源在本机不可用**：`services.gradle.org` 下载 3 MB 后中断（`zip END header not found`），已改用 `mirrors.cloud.tencent.com`。别把镜像配置当"临时脏改动"清理掉。

| 路径 | 是什么 |
|---|---|
| `flutter_app/` | Flutter 工程（唯一代码所在） |
| `data/products.json` | 离线产品目录（2 条产品线 / 28 型号【26 玩偶 + 2 机器狗】/ 30 SKU / 90 agent）——**商品目录的唯一真源** |
| `assets/` | 品牌素材（logo、色板）+ 26 张 300×224 产品占位图 |
| `0X_*.md` | 交接文档，见「文档地图」 |

## 常用命令

工作目录一律 `C:\AITOY\app\flutter_app`。

```bash
flutter pub get        # 拉依赖（只需 pubspec.yaml + lib/，不需要平台目录）
flutter analyze        # M0 判据：0 error；analysis_options.yaml 另要求零 warning
flutter run            # 需先有平台目录 + 真机/模拟器
flutter devices        # 看列表，再 flutter run -d <id>
```

自测（对齐 `05` 的 M0 完成判据）：

```bash
grep -rn "http://" lib/     # 只应命中 lib/api/api_client.dart 的 ApiConfig
ls assets/brand data        # 验证目录联接没断
```

国内网络（首次必踩）：需设 `PUB_HOSTED_URL` / `FLUTTER_STORAGE_BASE_URL` 与国内 Maven 镜像。
Android 侧：`flutter doctor -v` → `flutter doctor --android-licenses`；JDK 用本机已装的 **JDK 21**（`C:\Program Files\Android\openjdk\jdk-21.0.8`），**不要用那个 JDK 8**（新版 AGP 不支持）。

**生成平台目录 —— 不要在本工程跑 `flutter create .`**：部分 Flutter 版本会重写 `lib/main.dart`，覆盖手写路由与页面。用临时目录法：

```bash
mkdir -p /tmp/xingyou_platform && cd /tmp/xingyou_platform
flutter create --project-name xingyou_app --org com.xingyoujinghong --platforms android,ios .
cp -r android ios C:/AITOY/app/flutter_app/
```

拷回后还需手工补平台配置（否则 BLE 扫描静默失败、明文 HTTP 被系统拦掉）：
Android `AndroidManifest.xml` 加 `BLUETOOTH_SCAN`(带 `neverForLocation`)/`BLUETOOTH_CONNECT`，加 `network_security_config.xml`（本地栈是明文 HTTP，**只放行调试用的局域网地址，别带进 release**）；iOS `Info.plist` 加 `NSBluetoothAlwaysUsageDescription` + `NSAllowsLocalNetworking`。

**测试**（**151 个，全绿**；不需要设备或 Android SDK）：

| 文件 | 覆盖 |
|---|---|
| `test/app_test.dart` | 启动装配（含"存储不可用也要能起来"）、有无 token 的首屏、**8 条路由逐条比对 AppBar 标题**（含兜底页防假通过）、登录页表单、首页两条产品线卡 → **产品线页逐项核对 26 个型号名**、首页「我的设备」（有设备显示卡片/点进详情）、商品页链路（简介/价格面议/按钮禁用）、设置页测试连接与退出登录全流程、**机器狗入口链路（线卡→线页「遥控机器狗」→遥控页）**、主题令牌 |
| `test/catalog_test.dart` | 资源可达 + 2 产品线 / 28 型号（26 玩偶 + 2 机器狗）/ 30 SKU / 90 agent 的口径核对 |
| `test/ble_service_test.dart` | BLE 纯逻辑：协议常量、厂商数据解析、应用层消息、扫描过滤排序、状态机 |
| `test/blufi_codec_test.dart` | BluFi 帧编解码：帧组装/解析、分片与重组、`fc` 的 5 个位 |
| `test/add_device_test.dart` | 配网向导 4 步 + 12 种失败态（`FakeBleService`，不需要固件与插件） |
| `test/product_detail_test.dart` | 对话历史 + 记忆双 Tab（404 →「正在开通中」必须与"还没聊过"分开） |
| `test/remote_page_test.dart` | 机器狗遥控真链路（`FakeRobotDogLink`）：状态矩阵（未连接全禁用/连接中/已连接）、命令派发（w/x/l/d/q、9 动作、b/s）、FAULT 禁运动键、**OTA_MODE 不禁用**（防回归）、失败 SnackBar、快速重连、中英文案 |
| `test/robot_dog_service_test.dart` | 机器狗协议回归网：命令字节逐项钉值、动作表唯一性、相位解析容错、同键节流、扫描过滤（名字/NUS UUID）、设备短标识 |
| `test/about_help_test.dart` | 关于页 / 帮助页 / 法律文本页 + 设置页入口（走真实路由表） |
| `test/l10n_error_text_test.dart` | 错误→人话映射：中英对照、登录 401 与通用 401 的语义差异 |
| `test/sm2_login_test.dart` | SM2 登录加密：**`04` 前缀约定**与 C1C3C2 顺序（这两个最容易写错，写错服务端只说"解密失败"） |

```bash
flutter test                                              # 全部
flutter test test/app_test.dart --plain-name "<测试名>"    # 单个
```

## 架构

### 分层：页面不直接碰网络与蓝牙

`pages/` 只依赖 `api/` 与 `services/`；**页面里不发 HTTP、不 import BLE 插件**。

- `lib/api/api_client.dart` — 所有云端通信的**唯一出口**（`_request` 统一超时/错误/解包）
- `lib/api/models.dart` — 全部数据模型集中一个文件（User / Sku / Model / ProductLine / DeviceCatalog / Agent / DeviceStatus / BindCode / Device / ChatMessage / MemorySummary / Paged）
- `lib/services/ble_service.dart` — BLE 配网（玩偶）：协议常量 + 状态机 + 广播/应用层解析
- `lib/services/robot_dog_service.dart` — 机器狗 BLE 遥控（NUS）：协议常量 + 相位解析 + 节流 + `BleRobotDogLink` 真实现（2026-10-05，见「机器狗遥控」节）
- `lib/services/storage.dart` — token（secure storage）与非敏感偏好（shared_preferences）**分层存储**
- `lib/theme/app_theme.dart` — 设计令牌（`AppInfo` / `AppColors` / `AppSizes`）
- `lib/main.dart` — 启动装配（`bootstrapApp` → `buildAppRoot`，**测试也走这两个函数**，别另写一套 providers）+ 路由表挂在 `XingyouApp`

导航：跨页跳转**统一用路由名**（`AppRoutes.*`），不要在页面里 `new MaterialPageRoute`——为将来接深链留路；带参页面用 `arguments` 传对象而非裸 id。

### 中英双语（i18n）——**新文案一律先加到 ARB，页面里不要再写死中文**

用户 2026-09-30 拍板两件事（都作废了文档里原来的【待确认】）：

1. **App 做中英双语**（`00 §4.5` / `06 §5-4` 原建议"先只做中文"，**已作废**）
2. **App 界面语言 与「玩偶用哪种语言的人设」是两件独立的事**：
   切界面语言**不会**换看哪台玩偶的历史 —— 那取决于它绑的是哪个 agent
   （`data/products.json` 里每个型号都有 zh/en/es 三个 agent）

| 项 | 位置 |
|---|---|
| 文案表 | `lib/l10n/app_zh.arb` + `app_en.arb` + `app_es.arb`（**225 条 × 3 语言**，一一对应；改文案**只改这里**） |
| 产品数据多语言 | `data/products.json` 的 `names` / `descs` / `categoryNames`（{zh,en,es}）；en/es **产品名取自云端官方 agent_name**（非机器翻译）；**显示处一律 `nameFor/descFor/categoryFor(l10n.localeName)`**，别直接读 `name`/`desc`/`category`（中文单值兜底） |
| ⚠️ 西语初稿 | es 界面文案为 AI 翻译初稿（2026-10-03），**建议有条件时找西语母语者复核** |
| 生成 | `flutter gen-l10n`（`l10n.yaml` 配置；产物在 `lib/l10n/gen/`，**已提交**） |
| 用法 | `AppL10n.of(context).key`；**State 类里有 `l10n` getter**，辅助方法直接用 |
| 切换 | 设置页「界面语言」；存 `StorageKeys.locale`（不存 = 跟随系统） |
| 拿不到 context 时 | 显式传参（如 `_copyFor(l10n, f)` / `_dayLabel(t, l10n)`），别在静态方法里 `AppL10n.of` |

⚠️ **测试要显式指定语言**：测试环境系统语言是 `en_US`，不指定的话界面渲染英文，
断言中文文案的用例会全红；不挂 `localizationsDelegates` 则 `AppL10n.of` 直接抛。
各测试文件的 `MaterialApp` 都加了 `locale: Locale('zh')` + delegates（`app_test` 预置 prefs）——
新写测试照抄现成测试的开头几行即可。

| 错误文案（特别约定） | `lib/l10n/l10n_error_text.dart` —— **错误→人话的唯一映射**（`l10n.fromApiError` / `l10n.fromLoginError`）。api/state 层只持有原始 `ApiException`，**禁止在页面里另写 switch、禁止在 api/state 层写死中文**（中文界面看不出、切英文全漏） |

### iOS：能写配置，但**在这台机器上出不了包**

Flutter 出 iOS 包必须用 Xcode（macOS）。本机是 Windows，所以**只能写好配置**，
编译 / 模拟器 / 出 ipa 都要等有 Mac 或 macOS CI。

已写好（`ios/Runner/Info.plist`）：`NSBluetoothAlwaysUsageDescription`（含"为什么需要"，
上架会审措辞）、`NSAppTransportSecurity/NSAllowsLocalNetworking`（等价于 Android 的
`network_security_config`，**只放开局域网、不是全局放开**）、`CFBundleDisplayName`、`CFBundleLocalizations`。

仍待 Mac 上做：`InfoPlist.strings` 分语言（`zh-Hans.lproj` / `en.lproj`）、签名、出包。

### 三处「单一真源」——改一处即可，别散落

1. `lib/api/api_client.dart` 的 `ApiConfig` 是**唯一允许出现 `http://`** 的地方；`ApiPaths` 集中所有接口路径，每条都标注 `02_接口清单.md` 的编号（A1/B2/C2/N1…）。
2. `lib/theme/app_theme.dart` 是**唯一允许写死颜色/间距/字号**的地方；页面里禁止 `Color(0xFF...)` 与魔法数字。
3. `data/products.json` 是商品目录真源；`/agent/all`（B2）**只用于校验绑定结果，不是商品目录**。

### 三个「刻意设计」——别把它优化掉

- **`fromJson` 全部容错**：字段缺失/类型不符退化成默认值、不抛异常，且同时接受 camelCase 与 snake_case。原因：`02` 的响应包体是「上游约定、未逐条实测」，且服务端两种 key 混用（`id` 有时 int 有时 String）。**改成严格解析，接口一改就崩。**
- **响应体手动 UTF-8 解码**（`_decode` 用 `utf8.decode(response.bodyBytes)`）：`http` 包在响应头没写 charset 时按 latin1 解，产品名与对话内容全是中文，必乱码。
- **插件访问收在 service 文件内部，页面不 import BLE 插件**（2026-10-05 更新：原说明"`ble_service.dart` 不 import `flutter_blue_plus`"已过期——M2 落地后 `ble_service.dart` 与 `robot_dog_service.dart` **都直接 import `flutter_blue_plus` 1.36.x**。纪律保留在「**页面只依赖抽象**」这一层：协议常量、纯逻辑解析、状态机仍是可直接单测的纯代码，插件调用只在 service 类内部；实现类构造器保持惰性，widget 测试可安全构造）。

### 未实现接口走「降级」而不是「失败」

N1/N2/N3/N5/N6 在 `02` 里属于「必须新增、云端尚未实现」。`ApiException.isMissing` 会把 404/501 标成「这个功能正在开通中」，UI 必须走降级路径（例如配网退回「手输设备码」通道），**不要报失败**。
错误文案：`01` §2.1 明确**禁止把 Shiro/后端原始报错直接给用户**。api 层只产出**原始异常**（`ApiException`，2026-09-30 起已删除旧的 `friendlyMessage`），人话映射收口在 `lib/l10n/l10n_error_text.dart`。

### BLE 配网协议

`lib/services/ble_service.dart` 的 `BlufiProtocol` / `BleFlowState` / `BleFailure`，值**全部来自 `03_固件改动_BLE配网.md` §5 —— 改这些值就是改协议**。
要点：服务 UUID `0xFFFF`；写 `0xFF01`(P2E) / 通知 `0xFF02`(E2P) / CCCD `0x2902`（**写反的表现是「连上了但发什么都没反应」**）；广播名 `AIToy-XXXXXX`（XXXXXX = MAC 后 3 字节大写 hex）；厂商数据（AD type 0xFF）带完整 MAC/产品线/配网阶段/固件版本；应用层 UTF-8 JSON 走 BluFi `CUSTOM_DATA=0x4D`。
扫描**必须按广播名前缀 / 厂商 ID 过滤**，否则用户看到一屏邻居的耳机手环。绑定顺序：**先配网 → 等设备 OTA 签到 → 再取验证码绑定**。

### 机器狗遥控（BLE NUS 测试服务，2026-10-05）

协议真源 = 固件工程 `robotdog/ToyDogUnified_ESP32S3/ToyDogUnified/` 的 `docs/button_map.md`、`docs/mobile_test.md`、`src/hardware/NetworkConfig.h`、`src/services/BleService.h`、`src/app/ActionManager.h`。常量与实现收在 `lib/services/robot_dog_service.dart`（`RobotDogProtocol` + `RobotDogPacing` + `BleRobotDogLink` + 抽象 `RobotDogLink`），**改协议先改固件文档、再改这里**（单测钉住每个字节值）。

- NUS：广播名 `ToyDog-S3`；服务 `6E400001-…` / 写 `6E400002-…` / 通知 `6E400003-…`（完整 128 位 UUID，无 16 位短形式）。**测试服务：不配对、不鉴权** —— 量产绑定由固件侧另做（`待机器狗配合.md`）。
- 命令 = **单字节 ASCII**（`w` 前进 / `x` 后退 / `l` `d` 转向 / `L` `R` `f` `k` 翻滚 / `g` 招呼 / `u` 撒尿 / `h` 倒立 / `j` 蛙跳 / `r` 复位 / `q` 停 / `b` 刹车 / `s` 释放），一次只发 1 字节；同键固件 30ms 去抖（App 侧 50ms 节流）、**同键排队 ≤16、异键立即打断**；紧急键（q/b/s/o）不节流且清队列。`t` 跳舞固件未注册、`o`/调速/诊断键**不进消费者 UI**。
- 通知 = **200ms 心跳**的相位字符串（`BOOT_RESET/IDLE/WAIT_WIFI_OFF/RESET_BEFORE/RUNNING/RESET_AFTER/OTA_MODE/FAULT/RELEASED/MANUAL_BRAKE`），App 侧**去重后**才推流。
- ⚠️ **`OTA_MODE` 不是"升级中"**：固件空闲 3 秒自动进入（开升级窗口），运动命令照收（先关窗口再执行）→ **UI 不禁用运动键**（禁了 = 遥控随时不可用；有单测防回归）。真正上传中命令被静默丢弃（通知里没有上传标志，暂不可从 App 区分）。
- **运动期间设备强制关 WiFi**（ADC2 硬件约束）→ 实时打断**只有 BLE**；HTTP 网页（升级窗口内）不能停动作 ⇒ **遥控永远走 BLE**，云端只承载 Gen2 的对话/记忆。
- Gen2 预留：狗绑定进智控台后按 `agentId` 复用 `ProductDetailPage` 的对话/记忆（`/product-detail` 路由已透传 `agentId`）。**2026-10-05 资料结论**（自嘉立创 EDA 工程解析）：星优3代 AI 机芯（ESP32-S3 + ES8311 编解码 + NS4150 功放 + 麦克风）语音链路完整 → 有云端对话/记忆（火山 + DeepSeek，与玩偶同款）→ **AI 只做 3 代**；星优2代遥控板无喇叭（只做关键词识别）。dog 线已上 2 款型号（`dog-r2` / `dog-r3`，价格面议占位）。

### 配置与地址

「云端」= 自建的「**智控台**」（`:8002`，账号 / 设备 / 智能体 / OTA 都在这）——文档里说的云端基本都指它，**不是第三方云**。App **只连 `:8002`**：`:8000` 是设备用的语音服务，`:8003` 是内部端口（直连会绕过鉴权）。

`ApiConfig.localDockerBaseUrl` 默认 `http://127.0.0.1:8002/xiaozhi`（context-path `/xiaozhi`）。真机调试要换成**本机内网 IP**（`127.0.0.1` 指向手机自己），Android 模拟器用 `10.0.2.2`。

⚠️ **本机局域网 IP 会变**（曾从 `192.168.0.103` 变成 `192.168.0.104`），一变玩偶就连不上（固件 `CONFIG_OTA_URL` 是编译期写死 + 云端两条 `sys_params` 跟着它）。所以 `baseUrl` 必须保持「一处配置、可改可切」，联调前先 `ipconfig` 核对。
本地栈是**明文 HTTP**，上架前必须切 HTTPS（`02` §4.1，P0 卡口）。

## 硬边界

**不要动** `C:\AITOY\` 下与本 App 无关的目录：`esp-spot\`（玩偶固件）、`xiaozhi-server\`（云端栈与补丁）、`doll-voice\`（素材生产线）、`deploy\keys\` 等。
**不要**烧固件、碰串口、动 docker 容器——BLE 固件改动本轮**只写方案**（`03`）。
**不要把密钥写进 App 或任何文档**：主交接文档里含火山 Key / DeepSeek Key / MySQL-Redis 口令，照抄字段名可以，**照抄值不行**。App 只需要「账号密码 → token」，其余密钥永远留在云端。
不确定的地方**标「待确认」**，别编接口、别编数字。

**三条红线**（App 侧无法自己解决、会卡住验收的外部依赖）：

1. **对话历史现在是空的**（云端 `ai_agent.chat_history_conf = 0`）→ M3 前置。App 侧先用 Mock 把 UI 与**空态**跑通，别怀疑自己的接口调用。
2. **App 现在扫不到设备**（固件无 BLE 广播、无二维码、无 mDNS）→ M2 前置。固件就绪前先做「**手输设备码**」兜底通道。
3. ~~**机器狗工程本机不存在**~~ → **已解除（2026-10-05）**：固件工程已交付（`robotdog/ToyDogUnified_ESP32S3/ToyDogUnified/`，其 `docs/` 为协议真源），App 侧已按 `docs/button_map.md` 实现真 BLE 遥控（NUS）。协议变更收在 `RobotDogProtocol`/`RobotDogLink` 后面（**改协议先核对固件文档**）；**残留外部依赖**：量产级 BLE 绑定/鉴权（固件侧）、Gen2 云端绑定与对话（见 `待机器狗配合.md`）。

## 文档地图

| 文档 | 什么时候看 |
|---|---|
| `00_交接文档_App.md` | 每次开工前；三侧分工、**验收判据（7 步链路）**、三条红线、范围外的事 |
| `01_需求与设计.md` | 写任何页面前（逐页元素 + 空态/错误态/失败态；§4 是 BLE 状态机） |
| `02_接口清单.md` | 调云端接口前（**别自己猜字段**）；§2 是「必须新增」的 10 条 |
| `03_固件改动_BLE配网.md` | 做 M2 前；**§5 是 App 侧要按着实现的协议约定** |
| `04_产品目录.md` + `data/products.json` | 做首页列表前 |
| `05_给接手的AI_任务清单.md` | 每天开工先看：M0→M6 里程碑 + 每步「完成判据」 |
| `06_素材与待补清单.md` | 缺图 / 缺文案 / 要拍板时（先看它，别再问一遍） |
| **`进度与交接_App侧.md`** | **开工第一件事看这个**：当前进度、下一步、怎么跑、已知的"像问题其实不是"的坑 |
| **`待云端配合.md`** | 要云端做的事（接口 / 开关 / 上线卡口）——App 侧**不自己动云端** |
| **`待固件配合.md`** | 要玩偶固件（`esp-spot`）做的事（BLE 广播 / 失败回执 / 两次测量）——App 侧**不烧录、不碰串口** |
| **`待机器狗配合.md`** | 机器狗线要固件/产品配合的事（量产绑定鉴权 / 多板区分 / 消费级配网 / Gen2 接口）——2026-10-05 立 |
| **`文档缺口汇总_20260930.md`** | **一页纸**：App 侧实测出的文档与实际的差异，按"给云端 / 给固件"分栏，含 SM2 登录、短码规则矛盾、帧结构漏写三处 |
| **`待确认_关于页与帮助文案.md`** | 关于页/帮助页文案的决策记录（已确认并落地）；**隐私政策/用户协议正文初稿在里面有事实依据**，法务定稿后替换 ARB 的 `legalPrivacyBody`/`legalTermsBody` |

口径冲突时**以 `00` 与 `02` 为准**。
发现文档不一致时：**不要默默改 `00`~`06`**，写进上面两份配合清单或在汇报里点出来。

## 里程碑与当前进度

M0 脚手架 → M1 登录 + 产品列表 → M2 蓝牙配网 + 绑定 → M3 对话历史 → M4 记忆 → M5 设置/OTA/关于 → M6 上架准备。
**一次只做一个里程碑；判据不通过不许进下一个。** 当前状态（2026-10-05，`flutter test` 151/151 全绿）：

- **M0 ✅ 真机验证**：7 页逐页截图确认（vivo NEX A / Android 10）。
- **M1 ✅ 真机联调 8/8 全过**：登录页、登录联通（SM2 + 图形验证码）、首页 26 型号、冷启动仍登录态、测试连接、地址切换、退出登录、退出后冷启动。
  （**2026-10-03 首页改版**：26 型号收进「产品线页」、首页只留两条产品线卡；新增商品信息页
  `product_info_page`；首页「我的设备」接上真实数据——见 `进度与交接_App侧.md` 当日追加·三）
- **M2 ⏳ App 侧做完能做的**：BluFi 帧编解码、配网向导 4 步 + 12 种失败态、`flutter_blue_plus` 扫描/连接/收发管线、Android 蓝牙权限、「没搜到 → 看帮助」出口。真机已验证"先'正在找'→10 秒后'还没找到'"，不崩。**剩下都不是 App 侧能推的**：
  1. **BluFi 安全层（DH + AES-128-CFB + MD5）** —— 刻意没做：约 400~600 行加密、时序只能对着真固件验证。等固件 BLE 就绪按 `03 §9` 的 P0 一次做完（见 `ble_service.dart` 的 `writeWifiCredentials`）。
  2. **绑定步骤**要用 N1/N2/N3，**云端尚未实现**（见 `待云端配合.md`）；固件 BLE 广播未就绪（见 `待固件配合.md`）。
- **M3 对话历史 ✅ 端到端打通（2026-10-02 真机验证）**：板子说话 → 云端落库 → App 详情页显示。
  接口走 **B4（`/agent/{id}/sessions`）+ B5（明细）** —— ⚠️ 02 里写的 D1 总入口在上游原版**不存在**
  （实测被 catch-all 接成 `/agent/{id}` 返回 10053）。详情页自本轮起**不再要求 mac**（按 agentId 查）。
- **M4 记忆 ⏳**：云端 `mem_local_short` 已开（「小容量 + 超量压缩」，会话结束触发总结、存回云端、下次注入）；
  **App 读取要等云端加 N5 接口**（上游没有读摘要的 API）。
- **M5 ⏳ 大部完成**：设置页（服务器/账号/界面语言/关于/帮助）、关于页（logo/版本/slogan/法律文本/AI 说明/公司信息）、帮助页（10 组 FAQ）、法律文本页（隐私政策/用户协议，**正文为初稿待法务定稿**）。**剩「设备」「隐私」两个分组**（依赖云端 N1/N2/N3 与记忆开关接口）。
- **遥控器（机器狗）✅ App 侧落地（2026-10-05，未上硬件）**：BLE NUS 真遥控——扫描/连接/相位显示/16 个按键命令（四向 + 停 + 9 动作 + 刹车/释放）/同键节流/快速重连；入口 = 首页狗线卡 → 产品线页「遥控机器狗」→ 遥控页；**产品列表已上 2 款型号**（星优2代 · 遥控机械狗 / 星优3代 · AI 机械狗）。协议真源、按键规则与手测清单见「机器狗遥控（BLE NUS）」节与 `待机器狗配合.md`。
- **中英西三语 ✅**（2026-10-03 完成）：225 条 × 3 语言；产品数据三语化；错误文案收口在 `l10n_error_text.dart`。

### Android 签名与打包（2026-10-03）

- **正式签名**：`android/app/xingyou-release.jks` + `android/key.properties`（**都不进 git**）。
  密码备份在 `C:\Users\26922\.aitoy-secrets\android-keystore-password.txt`（2026-10-06 迁出工作区，
  旧路径 `C:\AITOY\_tmp\keystore密码.txt` **已作废**）—— ⚠️ **务必转存到安全的地方：丢了就没法给已安装的用户升级**。
- 打包：`flutter build apk --release` → `build/app/outputs/flutter-apk/app-release.apk`。
- ⚠️ **分发给客户的前置**：服务器必须**公网 + HTTPS**。release 包**不带**明文 HTTP 豁免
  （豁免只在 src/debug 源集）——这是**正确的安全姿态**，别为了"能让 release 连上调试服务器"
  把豁免加进 main/release。
- **iOS**：配置已写，本机出不了包（见上）。
- **GitHub**：私有仓库 `izzyHuCN/xingyou_app`。

**真机联调的几个坑**（踩了很多次）见 `进度与交接_App侧.md` 里的「真机联调备忘」—— 尤其"本机两个 USB 口有一个是走 Hub 的，插手机必失败"。

⚠️ **登录必须 SM2 加密 + 图形验证码**（`02_接口清单.md` 里没有，照抄其 curl 会失败）：
`GET /user/pub-config` 拿 `sm2PublicKey` → `password = "04" + SM2.encrypt(验证码+密码, 公钥, C1C3C2)`
→ `POST /user/login { username, password, captchaId }`。详见 `lib/api/api_client.dart` 的 `login()`。

---

## 真机联调备忘（每次都要做的事）

```bash
adb devices -l                                    # 确认手机在（掉线就换线/换口，见下）
flutter run -d <serial>
adb -s <serial> reverse tcp:8002 tcp:8002        # ★ 必须在 flutter run **之后**再执行一次
```

**`adb reverse` 每次 `flutter run`（重装 APK）都会丢** —— 丢了的表现就是 App 报「连不上服务器」；
**`adb kill-server` 也会清掉 reverse 映射**（2026-09-30 踩到），重启 adb 后要重建。
另外 vivo 手机：通过 ADB 装 App 会弹**安装确认框**，勾选「已了解应用的风险检测结果」再点「继续安装」——
这两个按钮坐标固定，可以自动点：`uiautomator dump` 找 bounds 后 `input tap`（2026-09-30 实测可行）。

**ADB 自动截图的坑（2026-09-30 踩到）**：vivo 上**软键盘弹出时 `screencap` 会失败**（输出 0 字节/损坏 PNG）。
截屏前先确认键盘收着；键盘开着时 `input keyevent 4` 只会收键盘（安全），
**键盘没开时按 4 会触发页面返回甚至退出 App —— 别盲按**。

推荐开工顺序（依赖最少 → 最多）见 `flutter_app/README.md` 第 8 节。

### 调试期踩到、已写进代码注释的三个 Flutter 陷阱

1. **`MultiProvider` 的 `providers` 不能为空列表** —— provider 6.x 内部是 `Nested`，断言 `children.isNotEmpty`。骨架原写成 `providers: const []`，**真机首启白屏**，而 `analyze` 与「直接构造 XingyouApp」的测试都发现不了。
2. **`testWidgets` 跑在 FakeAsync 时区**：平台通道（shared_preferences / flutter_secure_storage）与真实资产 I/O **都不会完成**，`await` 会永久挂死且 `Future.timeout` 的定时器都不触发。测试里要用 `tester.runAsync()` 或注入内存实现。
3. **`pumpAndSettle` 遇到无限动画（转圈）会超时**：首页渲染路径上不要放 `CircularProgressIndicator`（产品目录改在启动时预载，离线秒开）。

## 已知的版本适配坑

- 依赖版本号是**建议值不是锁定值**；`pub get` 报版本不匹配就删掉该行的 `^x.y.z` 或按提示改。`analysis_options.yaml` 刻意**未**开 strict-casts / strict-raw-types（接口字段类型不稳定，等定稿再收紧）。
- `AppTheme` 刻意只设置 API 长期稳定的主题字段（不设 `cardTheme` / `appBarTheme` 等）：Flutter 近期把这些字段类型从 `XxxTheme` 改成了 `XxxThemeData`，跨版本容易编译失败。页面里用 widget 参数直接写样式。
- `provider` 是骨架里**唯一**用到第三方 API 的地方（`main.dart` 的 `MultiProvider`）；万一有问题，去掉那层、直接 `runApp(const XingyouApp())` 也能跑。
- **`assets/` 与 `data/` 目前是「两份副本」，不是目录联接**：`pubspec.yaml` 与 `flutter_app/README.md` 都写的是 junction，但本机实测**不成立**（`fsutil reparsepoint query assets` → 错误 4390），多半是打包/解压时按 README 的退化方案（`xcopy`）复制来的。两侧此刻逐字节一致，**但改一边不会同步另一边**——动素材或 `products.json` 时两边都要顾到。缺了会报 `Error detected in pubspec.yaml: No file or variants found for asset: assets/brand/`。想恢复成联接见 `flutter_app/README.md` §3（`mklink /J`，需先清掉同名副本目录）。
