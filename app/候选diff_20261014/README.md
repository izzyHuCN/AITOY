# 候选 diff（App 侧，2026-10-14）

> **状态：已应用到工作树，尚未提交（commit）。**
> 单一导出物：`D1D2-app-candidates-v2.patch`（**144,143 B**；v15 重出，含真机走查抓到的 D9 修复、
> `m02054` §1/§5 的**云侧事实订正**与 **D10 业务码分类**、`m02613` 的**路径对齐 + 两线共用 fixture**、
> `m02842` §4 的**分页快照边界（D12）**、`m03016` 的**缓存绑定纪元（D13）**，`m03253` 的
> **纪元实际字段核对（D14）**，`m03415` 的 **D14 无歧义订正**，以及 `m03538` 的
> **D14 严格日历 + 整数/字符串同口径订正**。
> 文件名是 v2 时代的历史名，内容以本 README 为准：D1′ 地址 + D2 注释 +
> **设备级取数候选（D7）** + **设备级详情/缓存候选（D8）** + **D9 设置页西语摘要修复** +
> **D10 业务码分类** + **D11 契约 fixture 对齐（`Paged` 认 `limit`）** +
> **D12 分页快照令牌（fixture 升 v2 / 20 例，App fixture 测试 21 项）** +
> **D13 缓存 scope 加「服务器确认的绑定纪元」** +
> **D14 纪元字段核对（fixture 升 v3 / 23 例；`bindTime`·`createDateTimestamp` 别名 + 数字字符串 epoch；
> 同秒重绑碰撞记为**未解决项**）** + **D14 订正（`m03415`：epoch 识别改为无歧义窗口，日历形状一律 `null`）** +
> **D14 二次订正（`m03538`：整数与数字字符串走同一函数；`20260230` 这类非法日历**不再**被 `DateTime` 滚动接受）**）。
> `git apply --check -R` 通过 = 该补丁与当前工作树**逐字节一致**（反向可干净撤销）。
>
> 落盘范围（`git status --porcelain`，**19 改 + 13 新增**）：
> ```
>  M lib/api/api_client.dart                ← deviceMine + fetchMyDevices + 设备级 history/memory + 401/403 分开
>  M lib/api/models.dart                    ← MyDevice：设备级归属 + 三态 online + **`boundSince` 绑定纪元**
>  M lib/l10n/l10n_error_text.dart          ← D10：业务码也翻对（403 → errForbidden，404/501 → errNotOpen）
>  M lib/l10n/app_{zh,en,es}.arb            ← errForbidden / homeLoadMore / detailOpenFromMyDevices
>  M lib/l10n/gen/app_localizations{,_zh,_en,_es}.dart    ← flutter gen-l10n 产物
>  M lib/main.dart                          ← DeviceRepository + DeviceDataRepository 接线
>  M lib/pages/my_products_page.dart        ← D2 + 如实渲染 + 分页「加载更多」
>  M lib/pages/product_detail_page.dart      ← D8：设备级取数 + 迟到响应守卫 + 换目标即清空
>  M lib/pages/settings_page.dart           ← D9（真机抓到的西语摘要漏分支）
>  M lib/services/chat_cache.dart           ← 缓存键改「用户|MAC」（v1 键不读不迁）+ **D13：v3 键再加「服务器确认的绑定纪元」，纪元未知不读不写**
>  M lib/services/storage.dart              ← chatCache 键注释随 v2
>  M test/about_help_test.dart              ← AppBoot 新增两个仓库 + D9 回归用例
>  M test/app_test.dart                     ← 3 条旧用例改为**显式**兼容模式
>  M test/product_detail_test.dart          ← 夹具改设备级（默认兼容模式，显式声明）
> ?? lib/api/device_data.dart               ← 新建：DeviceApiStatus / DeviceDetailTarget / DeviceHistoryPage
> ?? lib/api/device_scope.dart              ← 新建：回落口径纯函数
> ?? lib/config/                            ← 新建：api_address.dart
> ?? lib/services/device_data_repository.dart ← 新建：详情/记忆唯一出口（D8）
> ?? lib/services/device_repository.dart     ← 新建：一屏取数唯一出口（D7）
> ?? test/api_business_code_test.dart       ← 新建，14 例（业务码 401/403/404/501 + HTTP 5xx + 403 不清 token）
> ?? test/api_address_test.dart             ← 新建，20 例
> ?? test/device_data_repository_test.dart  ← 新建，15 例（Q2 详情）
> ?? test/device_repository_test.dart       ← 新建（Q1 列表）
> ?? test/device_scope_test.dart            ← 新建
> ?? test/chat_cache_epoch_test.dart        ← 新建（D13，8 例：纪元键 / 未知纪元零 prime / 重绑 / 换语言 / 跨账号 / 在途 rebind / 403 撤下）
> ?? tool/                                  ← 新建 release_preflight.ps1
> ```
> 旧的 `D1-cloud-base-url.patch` 已移入 `superseded/`（被用户否决，见 §1 D1）。

## 1. 本次两个改动

### D1′（重做版）云地址解析：debug 走联调路 B，正式地址走构建配置 + 出包门禁

**为什么不按旧方案落**：旧 D1 只是把占位主机名换成 `http://8.138.210.26/xiaozhi`，
于是 release 包"用明文 HTTP 连不上"变成了**设计结果**。用户 2026-10-14 明确不接受这个完成态：

> "不接受把'release 故意连不上 HTTP'作为完成结果。修为调试默认使用 http://8.138.210.26/xiaozhi，
> 正式云地址通过明确构建配置提供（例如 dart-define AITOY_API_BASE_URL），
> 正式出包前必须有实际 HTTPS 地址且配置验证通过。不得扩大 release 明文豁免。
> 暂时只构建/联调 debug，不发布缺生产地址的 release。…
> 错误/缺生产地址在发布门禁被拦，非静默连接失败。"
> ——`m00335`（用户原文）

落地为 4 件事（**都在 App 侧，不碰云、不碰 DB、不扩大明文白名单**）：

| # | 文件 | 做了什么 |
|---|---|---|
| 1 | `lib/config/api_address.dart`（新建） | 纯函数地址解析：`defineKey='AITOY_API_BASE_URL'`、`debugCloudBaseUrl='http://8.138.210.26/xiaozhi'`；`isRelease` 由参数注入（可单测）。debug：构建配置 > 联调路 B；**release：构建配置存在才用它，否则空串（绝不回落联调）**；`productionProblems()` 校验"合格的正式地址只有一个答案"；`releaseGateProblems()` 把"缺地址/地址非法"变成**出包门禁**；`requireResolved()` 解析为空时**明确抛错**。 |
| 2 | `lib/api/api_client.dart` | `import '../config/api_address.dart'`；`ApiConfig.debugCloudBaseUrl` / `productionBaseUrl` / `hasProductionBaseUrl` / `cloudBaseUrl`（getter，不再是写死的占位常量）；`ApiClient.defaultEnvironment` 改为**恒为 cloud**（地址本身已按 debug/release 分流，不再靠环境分叉）；`baseUrl` 的 cloud 分支走 `ApiAddress.requireResolved()`。**`customBaseUrl` 优先级与 `localDockerBaseUrl` 本地调试入口原样保留。** |
| 3 | `lib/main.dart` | 启动时**先跑出包门禁**再建 `ApiClient`；`kDebugMode` 那行 `[启动] 环境=… baseUrl=…` 增加 `地址来源=`（联调默认 / 构建配置 / 用户自定义），让"连的是哪台"一眼可见。 |
| 4 | `test/api_address_test.dart`（新建）+ `tool/release_preflight.ps1`（新建） | 20 条**定向配置测试**（debug 路 B、构建配置优先、release 合法 HTTPS、**release 缺配置 → 空串不回落**、明文/私网/环回/8002/缺前缀全部被拦、门禁行为、自定义地址优先与尾斜杠）；出包前置脚本：`powershell -NoProfile -File tool\release_preflight.ps1 -ApiBaseUrl https://<正式域名>/xiaozhi [-Build]`，不合法就**拒绝出包并打印原因**。 |

**仍然待正式发布项**：拿到**实际 HTTPS 域名**（云侧 P0「N8 HTTPS 反代」，见 `app/待云端配合.md`）之前，
**不出 release 包**；debug 真机联调继续用路 B 或设置页手填地址。

### 出包命令：结构化调用（Codex 改动，**已按要求保留，没有还原成字符串执行**）

- 位置：`app/flutter_app/tool/release_preflight.ps1:109`
  ```powershell
  # 之前（按 m00502 说明：把拼好的字符串再交给 PowerShell 解析一遍）
  Invoke-Expression $buildCmd
  # 现在（结构化调用：参数原样进 argv）
  & $Flutter build apk --release "--dart-define=$defineKey=$value"
  ```
- `$buildCmd`（`:103`）**只用于显示**（`:105` 打印），不再被执行。
- 为什么重要：`--dart-define=AITOY_API_BASE_URL=<地址>` 里带 `://` 和 `=`，
  走 `Invoke-Expression` 等于二次分词；地址里出现空格 / 引号 / 分号就会被拆成多个参数。
- **验证证据（不构建任何 release 包）**：用脚本自带的 `-Flutter` 参数注入一个只打印 `$args` 的桩函数，
  **点源跑真实脚本**（`. .\tool\release_preflight.ps1 -ApiBaseUrl 'https://api.example.com/xiaozhi' -Flutter stub -Build`），
  两次调用都被逐参数记录：

  | 步骤 | 桩捕获 |
  |---|---|
  | 测试步 `:97` | `STUB_ARGC=4`：`test` / `--no-pub` / `--dart-define=AITOY_API_BASE_URL=https://api.example.com/xiaozhi` / `test/api_address_test.dart` |
  | 出包步 `:109` | `STUB_ARGC=4`：`build` / `apk` / `--release` / `--dart-define=AITOY_API_BASE_URL=https://api.example.com/xiaozhi` |

  → define 参数**是一个完整的 argv 元素**，没有被拆开；`DOTSOURCED_EXIT=0`、桩脚本 `exit 0`。
- 示例域名 `https://api.example.com/xiaozhi` **只是语法 / 门禁单测用**，不是生产地址，
  **没有写进任何构建配置，也没有进用户 App**（`tool/` 不参与打包）。

### D2 `my_products_page.dart` —— 修一句算错的注释（**已按批准应用**）

- 原文「28 型号 × {zh,en,es} + 4 个只登记在 SKU 上的人设 = 90 个」算术对不上。
- 实际请求数是 **90**：26 个玩偶型号 × 3 语 = 78 + 4 个「一型号两 SKU」型号（row18/row19/row20/row29）
  各自的第二个 SKU × 3 语 = 12 → **78 + 12 = 90**。
- 只改注释、零逻辑变化（用户批准时明确：**不改业务、不为注释另造测试**）。

### 设备级取数候选（D7，2026-10-14 按 `m00572` §1–§4 实作）

**它解决什么**：首页原先是「遍历目录里 90 个 agent 查 `GET /device/bind/{agentId}`」拿设备 ——
一次 90 个请求、商品目录没引用的 agent 上的设备查不到、也没有分页。
⚠️ **2026-10-14 订正**：本文早先写的「那条接口**不按用户过滤**（会返回同 agent 下别人的设备）」
**不成立、已撤回** —— 云侧现役代码 `DeviceController.java:100-102` 逐行核对为
`getUserDeviceList(user.getId(), agentId)`，**是按当前用户过滤的**。
换 `/device/mine` 的理由是「一个接口替代 90 次请求 + 覆盖目录外设备 + 分页」，
**不是**安全前提。Q1 `/device/mine` 未上线前，
正式口径必须**如实说「正在开通中」**，而不是继续请求一条没有隔离的接口，
也不能「先请求再靠前端过滤」。

| # | 文件 | 做了什么 |
|---|---|---|
| 1 | `lib/api/device_scope.dart`（新建） | 纯函数：`DeviceListSource{deviceScoped, legacyDebugCompat, notProvisioned, failed}`；`DeviceScopeConfig`（**默认关**，release 无视开关）；`resolveDeviceListSource()`。**关键规矩：只有「未开通(404/501)」才可能回落；断网/5xx/401/403 永不回落。** |
| 2 | `lib/api/api_client.dart` | `ApiPaths.deviceMine='/device/mine'`；`fetchMyDevices({page,limit}) → Paged<MyDevice>`（分页壳与裸数组都认）；`isSessionExpired`(401) 与 `isForbidden`(403) **分开** —— 403 ≠ 登录失效，**不许清 token**。 |
| 3 | `lib/api/models.dart` | `MyDevice`：归属键 (user, mac)；`agentId` **可为 null**（机器狗还没有 AI 也不许从列表消失）；`online` 是**三态 `bool?`** —— `_onlineOf()` 只认明确的 true/false（含字符串 `"true"`），`"unknown"` / 缺字段 → `null`（**没有证据不填 false**）。 |
| 4 | `lib/services/device_repository.dart`（新建） | 一屏取数**唯一出口**：设备级路径 → 与本地目录拼型号（**未知商品 `model == null` 也照样返回**，页面画通用卡片）；未开通 / 403 / 401 / 失败四分；过渡路径只有 debug + 显式开关才走，按 mac 去重（`putIfAbsent`）。 |
| 5 | `lib/pages/my_products_page.dart` | 页面不再自己调接口：`_devices = context.read<DeviceRepository>()`，按 `MyDevicesResult` 渲染；列表为空且**非 ok** → 如实状态（未开通 / 无权限 / 会话失效 / 出错 + 重新连接），**不显示「还没有产品」空态**；走兼容模式时打一行 `[设备] 来源=调试兼容模式（遍历 agent 查 /device/bind）`。 |
| 6 | `lib/main.dart` + 三个 `.arb` | 装配 `DeviceRepository`（`AppBoot.devices` + `Provider`）；debug 兼容开关做成**构建配置** `AITOY_LEGACY_DEVICE_COMPAT`（`DeviceScopeConfig.fromEnvironment`，**只有显式传才开，release 无效**）；新增 `errForbidden` 三语文案（`flutter gen-l10n` 产物一并入库）。 |
| 7 | `test/device_scope_test.dart`、`test/device_repository_test.dart`（新建） | 钉住隐私边界与三态：**默认不回落 / release 无视开关 / 失败也不回落 / 未开通与「真的没绑」分开 / 未知商品照样返回 / agentId 为 null 不丢设备 / online 三态**。 |

**为什么动了 `test/app_test.dart` 三条旧用例**：那三条断言「首页列出设备」，
原先靠**默认就走的** legacy 遍历。口径收紧后正式默认不再遍历，所以它们必须**显式**声明
自己测的是过渡路径（`deviceScope: _legacyCompat`）。
这是把测试改成「明确测哪一条路径」，**不是**为了让测试变绿而放宽降级规则 ——
默认配置的行为由 `test/device_scope_test.dart` 单独钉死（默认不回落 / release 无视开关 /
失败也不回落），首跑那 9 条失败与根因也如实留在 §4。

**这条候选的边界**：不改云 DB、不切 `63:d4` 绑定、不扩 177 并发查 bind、
不发遥控器 AI 假码、不触发运动或计费总结、不碰 `products.json`。
契约与验收见 `app/云侧契约候选_设备归属_20261014.md`（§8 是这一侧的落地清单）。

### 设备级**详情数据**候选（D8，2026-10-14 按 `m00962` 实作）

> Q1（列表）在 v4 已经落地；D8 是**详情 + 缓存**那一半 —— 让它不再读共享数据。
> 一句话：**正式包的详情页默认零旧接口请求**；只有显式 debug 单账号兼容模式才回落旧路径。

| 文件 | 改动 |
|---|---|
| `lib/api/device_data.dart`（新） | `DeviceDetailTarget.fromParts()`：**带 MAC = 设备来源，`agentId` 原样保留 null**（不许拿型号 zh agent 顶替）；不带 MAC 才是旧商品入口。`DeviceDataResult<T>` 带 `source`（设备级 / 兼容），Q1/Q2 共用一套状态判定 |
| `lib/api/api_client.dart` | `fetchDeviceChatHistory({mac,page,limit})` → `GET /device/{mac}/chat-history`；`fetchDeviceMemory({mac})` → `GET /device/{mac}/memory`；**不传 `pendingImplementation`**（404 自然 isMissing，5xx 保持 5xx）；分页壳 / 裸数组都认；MAC 路径段 percent-encode |
| `lib/services/device_data_repository.dart`（新） | 详情页唯一出口：有 MAC → 设备级优先；**只有 404/501 + 显式兼容模式**才回落旧 B4/B5；401/403/5xx/断网一律**不**回落；无 MAC → 正式包直接「未开通」且**不发请求** |
| `lib/services/chat_cache.dart` | v2 键 `chat_cache:{用户}\|{mac}`（`accountKeyOf()` 回落 `StorageKeys.lastUsername`，缺省 `anon`）；**语言不进键**；旧 v1 键**不读也不迁** |
| `lib/pages/product_detail_page.dart` | 接入 repo + target；迟到响应用 `_loadToken` / `_memToken` 丢弃；`didUpdateWidget` 换目标即清空；消息按 `id` 去重后分页追加；三种「看不到」分文案（旧商品入口 / 设备没 agent / 接口没开） |
| `lib/pages/my_products_page.dart` | **分页**：加载更多 + 按 mac 去重 + 失败保留列表可重试；兼容模式不显示「加载更多」 |
| `lib/main.dart` | 注册 `DeviceDataRepository`（列表与详情**共用同一个** `deviceScope` 口径开关） |
| `lib/l10n/*.arb` + gen | `detailOpenFromMyDevices`、`homeLoadMore`（三语），已重新 `gen-l10n`（`GENL10N_EXIT=0`） |
| `test/device_data_repository_test.dart`（新） | 15 例钉住：正式包零旧接口请求、404→未开通、5xx/断网→failed、401/403 分开、兼容只有 404 才回落、设备无 agent 不顶替、商品入口按 zh、`DeviceDetailTarget` 语义 |
| `test/product_detail_test.dart`（改） | 旧「按 agentId 读」用例**显式声明**走兼容模式（`kLegacyCompat`）；设备级接口在夹具里一律 404 |
| `test/app_test.dart`（改） | 同上；那条 en/es 用例的 MockClient 给 `/device/` 404（否则详情页会走设备级「空成功」，看不到旧路径） |

**D8 明确没做**：Q2a `GET /device/{mac}/sessions`（**只写进契约**，页面用 Q2b 的分页时间线）、
云侧任何改动、`63:d4` 绑定切换、假 AI 键码、运动 / 计费总结触发。

### D9 设置页西语摘要漏分支（**真机走查抓到的**，2026-10-14）

> 这条单独记一笔：**单测全绿的项，真机上照样会漏** —— 三个语言的 ARB 对齐、`l10n_error_text`、
> 语言切换都有测试，但没有任何一条用例点过「设置页 · 界面语言」那一行的摘要。

- 真机表现：设置页切到 Español 后整页变西语（`Ajustes` / `Cuenta` / `Cerrar sesión`），
  **只有「界面语言」那一行的摘要仍写 `Seguir al sistema`**（= 跟随系统）。
- 根因：`lib/pages/settings_page.dart` 里该行摘要的 `switch (controller.code)` 只列了 `'zh'` / `'en'` / `_ =>`，
  **漏了 `'es'`** → 落到默认分支。同一个文件下面的选项列表里 `'es'` 本来是有的 ——
  也就是说「能选，但选完摘要显示不出来」。
- 修：补 `'es' => l10n.settingsLanguageSpanish,`（一行 + 注释写明是真机抓到的）。
- 回归测试：`test/about_help_test.dart` 新增
  「设置页：界面语言选「Español」后，语言行摘要必须也是 Español」——
  **修之前这条必红**（页面上根本不会有 `Español` 字符串），所以它真的守得住这个 bug。

### D10 业务码分类（`m02054` §5，2026-10-14）

> 云侧现役的**很多错误不是 HTTP 4xx/5xx，而是 `HTTP 200 + body.code = 401/403/404/501`**
> （`DeviceController` 的失败语义注释原话：「body code 403 = 该设备不属于当前用户；
> body code 401 = token 失效」，证据 `…\files\modules\device\controller\DeviceController.java:113`）。

只判 HTTP 状态码会出三种事故：**body 403 被当成普通失败**（甚至被说成「连不上服务器」）、
**body 401 不触发「登录失效」**、**body 404/501 绕过「未开通」口径**。

| 文件 | 改动 |
|---|---|
| `lib/api/api_client.dart` | 新增 `bool _codeIs(int v) => code == '$v';`；`isSessionExpired` = HTTP 401 **或**业务码 401；`isForbidden` = HTTP 403 **或**业务码 403；`isMissing` = `notImplementedYet` / HTTP 404·501 / **业务码 404·501**；`isNetworkError` 与 `isServerError` **只看传输层**（业务码不被当成 HTTP 状态）；旧 `isUnauthorized` 标 `@Deprecated`（它把 401/403 混在一起，且认不出业务码） |
| `lib/l10n/l10n_error_text.dart` | `fromApiError` 顺序改为：网络 → 401(`errUnauthorized`) → 403(`errForbidden`) → **404/501(`errNotOpen`)** → 5xx(`errServer`)；**`isMissing` 排在 5xx 前** —— HTTP 501 的语义是「没开通」，不是「服务器出错」 |
| `test/api_business_code_test.dart`（新） | 14 例：业务码 401/403/404/501 的布尔与文案、HTTP 500/501、`DeviceRepository` 的 forbidden / sessionExpired / notProvisioned / failed、`DeviceDataRepository` 的 notProvisioned / forbidden、**业务码 404 时零旧接口请求**、**403 不清 token** |

**D10 明确没做**：不给 401 加「自动登出」（清 token 的动作仍在 AuthState 的显式流程里，
本次只把**判据**做对）；不把业务码当 HTTP 状态用（云侧约定的业务码只有 401/403/404/501）。

### 事实订正（`m02054` §1，2026-10-14）——代码注释与文档**同步改口**

**订正的事实**：`GET /device/bind/{agentId}` **本来就按当前登录用户过滤**。证据（云侧现役代码）：

```java
// DeviceController.java:100-102
public Result<List<UserShowDeviceListVO>> getUserDevices(@PathVariable String agentId) {
    UserDetail user = SecurityUser.getUser();
    List<UserShowDeviceListVO> devices = deviceService.getUserDeviceList(user.getId(), agentId);
```

**撤回**：此前 App 与 Codex 依据旧文档写的「该接口返回该 agent 下全部已绑设备、**不按用户过滤**」
（以及由此推出的「用户会看到别人的设备」「90 个请求本身 = 跨用户设备泄露」）**全部撤回**。

**换 `/device/mine` 的理由改述为「确定性接入策略」**（**不是**安全前提）：
一个接口替代 90 次遍历 / 覆盖「商品目录没引用的 agent 上的设备」/ 支持分页。
「正式包默认不回落旧路径」的既定策略**不变**，只是不再把安全前提写错。

**另一组事实要分开说**：B5 owner 缺失、`agent` 单值 `summaryMemory` 与「当前只有一个超管账号」
是**两件事** —— 「只有一个账号 ⇒ 无法证明多用户运行时隔离」**不等于**「代码里没有按用户过滤」，
不能因为单账号就断言所有端点都没过滤。

改动落在：`lib/api/api_client.dart`（`fetchBoundDevices` 文档 + `ApiPaths.deviceMine` 注释）、
`lib/api/device_scope.dart`、`lib/services/device_repository.dart`、`lib/pages/my_products_page.dart`
（诊断日志文案 → `[设备] 来源=调试兼容模式（遍历 agent 查 /device/bind）`）、
`test/app_test.dart`、`test/device_scope_test.dart`；文档侧：审计 / 跨侧接口清单 / 云侧契约 /
进度与交接 / `待云端配合.md`（**历史原文保留 + 标注已更正**）。

### 绑定纪元 `boundSince`（`m02054` §3）——App 侧已能解析

`MyDevice` 新增 **`boundSince`**（构造参数 / 字段 / `fromJson` / `toJson`），
解析顺序：`boundSince` → `bound_since` → `createDate` / `create_date`（含 `*Timestamp`）→ 兜底 `boundAt`。
语义 = **当前这次绑定的起始时间**（重绑后当前时间线从这里开始；只切语言不动绑定行 ⇒ 纪元不变、历史连续）。
⚠️ 云侧对应的 **fail-closed** 要求写在 `云侧契约候选_设备归属_20261014.md` §3.7：
纪元无法确定时**不得**取消纪元限制（现状那种 `.ge(boundSince != null, …)` 写法是 fail-open）。

### D12 分页快照令牌（`m02842` §4）——动态分页的边界

静态两页 fixture 只能证明「形状对」；**只要在读完第 1 页与读第 2 页之间来了新消息**，
`OFFSET` 分页就整体位移 ⇒ 老行被挤到下一页（漏读）或重复读。所以：

* `DeviceHistoryPage` 新增 **`snapshot`**（首屏令牌；`null` = 服务端没给 ⇒ 退化成纯 OFFSET）；
* `ApiClient.fetchDeviceChatHistory({..., String? snapshot})` 把令牌当查询参数**原样回传**，
  解析别名 `snapshot` / `snapshotId` / `snapshot_id` / `nextCursor` / `next_cursor`；
* `DeviceDataRepository.loadHistory(snapshot:)` 透传（404/501/401/403/5xx 的降级口径**不变**）；
* 详情页 `_loadMore`：保留首屏令牌 + **空页即停**（`hasMore && messages.isNotEmpty`）
  + 翻页失败/403 保留已有内容 + 换目标清空令牌；
* 契约 §3.9.3 同时定死：二级排序键 `createdAt DESC, id DESC`、相邻页允许重叠但**去重不得丢新行**、
  **空尾页 = 读完了（不是未实现）**、翻页途中改绑 → `code=403`；
* **客户端去重/不排序只是容错，不能替代服务端的快照与 `owner+mac+纪元` 过滤**。

共享 fixture 升 **v2**（`schema: aitoy-device-contract-fixtures/v2`，20 例 = v1 的 14 例 + 6 个动态分页用例），
并新增 **`rules.governance`**：两条线共用唯一文件、**禁止复制后偷改字段/路由**、
改必升 `schema`/`schemaVersion` 并记 `changelog`（v1 的 14 例仍在，未删）。

### D13 缓存 scope 加「服务器确认的绑定纪元」（`m03016` §1–§4）

缓存（`chat_cache:<用户>|<mac>`）证明得了「谁 + 哪台设备」，**证明不了「哪一次绑定」**：
同账号解绑重绑后 MAC 不变，旧纪元的消息会被当成这台设备的首屏内容先显示出来。所以：

* `MyDevice.bindingEpoch`（新，`String?`）：优先服务端 opaque `bindingEpoch` / `binding_epoch`（前缀 `o:` 原样用），
  否则取 `boundSince` 的 **UTC 毫秒**（`t<ms>`），都没有 = **`null`**（**不猜**当前时间、**不**默认 0）；
* `ChatCache` **v3 键** = `chat_cache:<用户>|<mac>|<纪元>`；`read/write/clear` 都带 `bindingEpoch`，
  **`null` 纪元 ⇒ 不读、不写、不 prime**（fail-closed）；`epochlessKeyFor` / `legacyKeyFor` 只用于**识别**，
  **不自动迁移**旧的无纪元缓存（原件保留但隔离，要清只能显式清）；
* `DeviceDetailTarget` 增加 `bindingEpoch` 并**进 `sameTarget` 比较**（同一台设备、纪元变了 = 换目标 ⇒ 清空、不 prime）；
* 详情页：`_primeFromCache` 只在纪元已知时 prime；`_writeCache` 带纪元；新增
  `_withdrawChatContent()` —— **403 或未开通（404/501）时先撤下不再被授权的旧内容**再如实报错，
  `_loadMore` 的 403 与静默刷新同样撤下（**不再「一概保留」**）；换语言**不**改纪元（同设备连续）；
* 新增 `test/chat_cache_epoch_test.dart`（8 例：纪元解析与键 / 未知纪元零 prime / 重绑零旧消息 /
  同纪元换语言连续 / 跨账号隔离 / 在途 rebind 丢弃迟到响应 / 403 撤下），并给 `test/product_detail_test.dart` 的
  `_detail()` 加纪元参数；
* **不升 fixture、不改接口**：`boundSince` 本来就在契约 §2.2 里，这轮只是把客户端缓存**跟着它走**；
  真正越权门禁仍是服务端「token owner + mac + 绑定纪元」同一条 SQL（契约 §3.7 / 新 §3.7.1）。

### D14 纪元**实际字段**核对（`m03253`，2026-10-14）

> `m03253`：继续与主线 fixture 同步、核对**实际** `boundSince` / `bindingEpoch` 字段。

* **只读核对结果（云候选现役代码；未改库、未改绑定）**：`GET /device/mine` 的 `DeviceMineVO`
  下发 **`bindTime`**（+ `lastSeenAt`）、`GET /device/bind/{agentId}` 的 `UserShowDeviceListVO`
  下发 **`createDateTimestamp`**（+ `lastConnectedAtTimestamp`）—— 都是 epoch **毫秒** `Long`，
  **都不是** `boundSince`（`boundSince` 只是云侧历史查询方法的入参名）。
* **App 容错三处**：① `MyDevice` 三种别名都认（`boundSince|bound_since|createDate|create_date|`
  `createDateTimestamp|create_date_timestamp` → 兜底 `boundAt`，其别名含 `bindTime`）；
  ② `_asDate` 现在也解析**数字字符串** epoch —— ⚠️ **识别规则已在 v14 订正**（见下一条）；
  ③ `_bindingEpochOf` 的文档写明**精度边界**：客户端键只能用到**服务端给的精度**。
* **v14 订正（`m03415`：D14 原文自相矛盾）**：上面②原写「**10 位且 ≥1e9** 按秒 —— 这样不会把
  `"2026100217"` 误当 epoch」，但 `"2026100217"` 本身就 **≥1e9**，两句话不能同时成立。
  真实代码（`lib/api/models.dart` 的 `_asDate`）现已改成**可判定的窗口 + 日历形状直接不认**：
  `13 位且 ∈ [1e12, 4102444800000]` 按毫秒、`10 位且 ∈ [1e9, 4102444800]` 按秒；
  `YYYYMMDDHH[MM[SS]]`（10/12/14 位无分隔符日历形状）**返回 `null`**，且**不再交给
  `DateTime.parse`** —— 实测 Dart 会把 `"2026100217"` 当**6 位年份 202610** 解析出垃圾值
  `t6331590864000000`；8 位 `YYYYMMDD` 仍按日期解析。定向测试见
  `test/chat_cache_epoch_test.dart`「纪元值：数字字符串 / 无歧义窗口」组（含 `"2026100217"`、
  数字 `2026100217`、13 位越界、14 位、8 位日期五种边界）。
* **v15 二次订正（`m03538`：Codex 用真实 `MyDevice.fromJson` 复现出四处问题）**：
  ① **整数分支没套窗口** —— v14 报告的「整数同规则」**不成立**：`int 9999999999999` 会派生出
  `t9999999999999`（2286 年），而**同样的字符串**是 `null`。现在整数与数字字符串**走同一个
  `_epochFromDigits`**，越界/异形一律安静返回 `null`（**不抛**，含 int64 上限 `9223372036854775807`）。
  ② **`日 ≤ 31` 不是日历合法性** —— `DateTime.tryParse('2026-02-30')` 会**自动滚动**到 3 月 2 日
  （实测派生 `t1772380800000`），那不是服务器确认的纪元。现在用 `_daysInMonth`（含闰年
  `(y%4==0 && y%100!=0) || y%400==0`）+ `_strictYyyymmdd` 严格校验年月日，带分隔符的日期文本
  先用 `_isoHead` 校验 `YYYY-MM-DD` 头：`20260229` / `20260230` / `20261301` / `2026-02-29` /
  `2026-02-30` **全部不认**（合法闰日 `20240229` / `20000229` / `2024-02-29` 仍通过）。
  ③ **形状识别是「保守拒绝策略」，不是「无歧义事实」** —— 10 位纯数字既可能是 epoch 秒也可能是
  `YYYYMMDDHH`，客户端没有依据二选一 ⇒ **宁可不认**；服务端**已声明单位**的字段
  （`bindTime`/`createDateTimestamp` = 毫秒）照声明处理，**不**凭数字长相换单位。
  ④ **先红后绿**：「真实反例①–⑤」五组（非法日历 / 类型一致 / 窗口边界表逐例比对 int 与 string /
  闰日合法与非法 / 边界异常不抛出），红态 `00:03 +10 -5` → 绿态 `+15`；Codex 的复现脚本
  （`C:\Users\26922\AIToyEvidence\codex_r14_review\probe.dart`，零网络、真实 `MyDevice.fromJson`）
  四例现在**全部 `null`**。**fixture v3 未动**（本轮只改文档口径与客户端解析）。
* **未解决项（不许写成已解决）**：`create_date` 若只到**秒**，同一秒内的「解绑 + 重绑」两条不同
  绑定行会派生出**同一个键** ⇒ 客户端**区分不了**。要区分必须由云侧下发**有依据的唯一绑定标识**
  （绑定行 id / 版本号 / 唯一约束，App 作 opaque `bindingEpoch` 原样使用）；给不出就 fail-closed。
  新测试「同秒重绑：派生键会碰撞」**把这个事实断言下来**（同时断言 opaque 标识下键必然不同）。
* **分页失败口径（`m03253` §3）**：`_loadMore` 的失败分支注释改为「**判据是授权还在不在**」——
  403（含 `HTTP 200 + body.code=403`）**撤回优先**；同 owner、同纪元下的断网 / 5xx 才保留
  **合法**内容，两者**不许混同**。
* **fixture 升 v3**：`schema: aitoy-device-contract-fixtures/v3`、**23 例**（v2 的 20 例 +
  3 个纪元字段核对例），新增 `rules.epoch`（scope 维度 / canonical / `serverActualToday` / 别名 /
  opaque 优先 / 同秒碰撞与 fail-closed / 客户端不得猜）；App 侧 `test/device_contract_fixture_test.dart`
  同步断言 v3 与 23 例。
* 验证：analyze 0（5.6s）/ test **263** 全过（258 → 263）；补丁 **137,270 B**
  （sha256 `03a9deba…60c0`）；证据 `C:\Users\26922\AIToyEvidence\app_r13_fields\`。

### 仍未实作（别当成已做）

* `boundSince` 的**数据面**客户端闸门：详情页不按纪元截断服务端返回的历史行 —— 这一层**只有云侧**（契约 §3.7）；
* 真实两用户隔离与接口上线后的真机联调：**fixture / 单测 PASS ≠ 隔离通过**。

## 2. 没有纳入本次候选的项（明确不做，避免"顺手改"）

| 项 | 为什么不做 |
|---|---|
| `RemotePage` 的 `mac` 接线 | 等"独立产品能力 + 目标设备 + AI 对话入口"定稿；对接到位前 `mac` 保持不接线（见 `app/跨侧接口清单_20261014.md` §2.2） |
| 加 `capabilities` 字段（motion/touch/cloudChat…） | 属产品数据变更，与"主线三语全通过后统一更新产品数据"冲突 |
| 删除对话 / 记忆开关 / 解绑 的 UI | 上游 N6 不存在；做了就是假成功（见清单 §4 规则 2） |
| release 明文白名单 | 用户明确：不扩大（`android/app/src/release` 依旧没有 `networkSecurityConfig`） |
| 任何 `products.json` 改动 | 角色注册表先出，产品数据统一更新 |
| 缺地址状态做成用户页面报错 | 用户明确：这是**打包配置前置**，不是用户可见的技术报错 |

## 3. 应用 / 撤销方法

补丁**已经在工作树里**，通常不需要再 apply。要在干净机器上复现：

```powershell
cd C:\AITOY\app\flutter_app
git apply -p1 --check "C:\AITOY\app\候选diff_20261014\D1D2-app-candidates-v2.patch"
git apply -p1        "C:\AITOY\app\候选diff_20261014\D1D2-app-candidates-v2.patch"
flutter analyze --no-pub
flutter test  --no-pub --reporter compact
```

撤销（回到 `be0f920` 干净态）：`git checkout -- .` 后删掉 7 个未跟踪路径
（`lib/api/device_scope.dart`、`lib/config/`、`lib/services/device_repository.dart`、
`test/api_address_test.dart`、`test/device_repository_test.dart`、`test/device_scope_test.dart`、`tool/`）。

重新生成补丁：`python app/tools/gen_app_patches.py`
（**不要**用 PowerShell 的 `Out-File -Encoding utf8` 写补丁：它会加 BOM + 转 CRLF，
`git apply` 会直接 `patch does not apply` —— 2026-10-14 踩过。）

## 4. 验证证据（真实工作树，非隔离副本）

日志：`C:\AITOY\_tmp\app_d1_verify_20261014\d1-verify.txt`（工具链）
与 `…\registry2+patch.txt`（门禁自检）。

| 项 | 结果 |
|---|---|
| `flutter analyze --no-pub` | `No issues found! (ran in 9.0s)`，`ANALYZE_EXIT=0` |
| `flutter test --no-pub --reporter compact` | `00:15 +175: All tests passed!`，`TEST_EXIT=0`（基线 155 → **+20 条新配置测试**） |
| 定向 `flutter test --dart-define=AITOY_API_BASE_URL=… test/api_address_test.dart` | 20/20 通过，`DEFINE_TEST_EXIT=0` |
| 启动日志实测 | `[启动] 环境=cloud baseUrl=http://8.138.210.26/xiaozhi 地址来源=调试默认（联调路 B）` |
| 门禁自检 ①明文路 B | `http://8.138.210.26/xiaozhi` → **拦下**（须 https + 不能指向联调主机），`EXIT=1` |
| 门禁自检 ②私网 IP | `https://192.168.0.104/xiaozhi` → **拦下**，`EXIT=1` |
| 门禁自检 ③公网 8002 | `https://api.example.com:8002/xiaozhi` → **拦下**，`EXIT=1` |
| 门禁自检 ④合法 HTTPS | `https://api.xingyoujinghong.com/xiaozhi` → **放行**，自动跑 20 条测试全过，并打印出包命令；`EXIT=0` |
| 复跑（v3，Codex 的结构化调用改动之后） | `No issues found! (ran in 2.4s)` + `00:16 +175: All tests passed!`；`ANALYZE_EXIT=0` / `TEST_EXIT=0` |
| **v4：设备级取数候选落地后** | `No issues found! (ran in 5.6s)` + `00:18 +198: All tests passed!`；`ANALYZE_EXIT=0` / `TEST_EXIT=0`（175 → **198**，+23 条设备级/口径测试） |
| v4 首跑（**如实留档，未删**） | `ANALYZE_EXIT=1`（`test/about_help_test.dart:47` 手工构造 `AppBoot` 缺 `devices`）+ `TEST_EXIT=1`（9 条失败）。根因：**`req.url.path` 带 baseUrl 前缀**（debug 默认 `/xiaozhi`）→ 3 处路径断言写成全等；app_test 三处 MockClient 的 catch-all 让 `/device/mine` 返回 `200+空` → 兼容路径根本没被走到；`_onlineOf` 认字符串 `"true"`（测试期望写错）。日志 `…\app_mine_verify_20261014\verify.txt` |
| v4 兼容模式实测 | 三条旧用例日志出现 `[设备] 来源=调试兼容模式（遍历 agent 查 /device/bind）`；正式口径用例**零** `/device/bind/` 请求 |
| 出包命令 argv 级验证（stub，**零 release 包**） | 测试步与出包步各 4 个 argv，`--dart-define=…` 完整未被拆；`DOTSOURCED_EXIT=0` |
| 复跑（v5，D8 之后） | `No issues found!` + `00:17 +214: All tests passed!`；`ANALYZE_EXIT=0` / `TEST_EXIT=0`（155 → 175 → 198 → **214**） |
| v5 首跑失败如实留档 | analyze 4 错（`DeviceDataResult<X>.fromException` 被当成构造器名 ×2、测试把 `config:` 传给 `_client` ×2）→ 测试 9 条失败 → 2 条 → 0；日志 `…\app_q2_verify_20261014\verify.txt`（首跑）、`verify2.txt`、`verify3.txt`、`verify4.txt` |
| v5 关键教训（写进测试注释） | 判「是否回落旧接口」**不能用 `contains('/chat-history')`** —— 设备级新接口自己也叫 `/device/{mac}/chat-history`；正确判据是 `contains('/agent')` |
| D9（真机抓到的西语漏分支） | 修复后复跑：`No issues found! (ran in 78.0s)` + `00:20 +215: All tests passed!`（**214 → 215**），`ANALYZE_EXIT=0` / `TEST_EXIT=0`；日志 `…\app_device_20261014\verify_d9.txt` |
| D10 + 事实订正（`m02054`） | `No issues found! (ran in 5.8s)` + `00:19 +229: All tests passed!`（**215 → 229**，新增 14 例），`ANALYZE_EXIT=0` / `TEST_EXIT=0`；日志 `C:\AITOY\_tmp\app_bizcode_verify_20261014\verify{,2}.txt`（首跑 4 个 lint：2 个 `prefer_const_constructors` + 我误加 `const` 引发的 2 个 `const_with_non_const`，已修） |
| 真机走查第 2 次（逐项） | 启动**直进首页**（登录态保留）/ 设置页「当前账号=已登录」且**跨语言切换后仍已登录** / 中·英·西三语实机截图，切回「跟随系统」后与初始截图**逐字节相同** / 采购按钮与遥控动作键**如实禁用**、页面不画在线状态；详见 `真机走查记录` §9 |
| 真机安装（候选 debug 包） | 包名 / versionCode / versionName / minSdk / targetSdk **全一致**；`adb install -r` 被 vivo 弹窗拦下（`INSTALL_FAILED_ABORTED: User rejected permissions`），**安装前后 `firstInstallTime`/`lastUpdateTime`/三个 prefs 文件的大小与 mtime 全部未变**（未卸载、未清数据） |
| 真机（vivo NEX A / Android 10，首次接入） | 已装 debug 包冷启动**直进首页**（登录态保留），设置页「当前账号=已登录」；「当前地址」仍是 `127.0.0.1:8002`（旧包）→ 手机上设备列表必然为空；新包 `adb install -r` 被 vivo 弹窗拦下，**数据无损**（见 `真机走查记录` §8） |
| 补丁与工作树一致性 | `git apply --check -R` → `REVERSE_CHECK_EXIT=0`（**122,373 B**，sha256 `06acf224…d474`） |
| 基线（改动前） | `C:\AITOY\_tmp\app_baseline_20261014\baseline.txt`：analyze 0 issues、test +155 |

### 工具链坑（写在这里，省下次半小时）

1. **内层不要调 `pwsh`**：本机 PATH 里没有 `pwsh`（`无法将"pwsh"项识别为…`），
   它会被当成失败但**退出码仍是 0**，于是"自检通过"是假的。用
   `powershell -NoProfile -ExecutionPolicy Bypass -File …`。
2. **`.ps1` 必须带 UTF-8 BOM**：Windows PowerShell 5.1 按 ANSI 读无 BOM 的 UTF-8，
   中文注释会变乱码并直接 `Missing ')' in method call`（`release_preflight.ps1:32` 就是这么炸的）。
3. **解析 JSON 用 Python，不要用 PowerShell**：`ConvertFrom-Json` 对 `products.json` 直接报
   `ArgumentException`，还会把生 JSON 灌进输出。

## 5. 变更记录

| 日期 | 变更 |
|---|---|
| 2026-10-14 | 首版：D1 / D2，隔离副本验证通过（analyze 0、test 155/155） |
| 2026-10-14 | v2：旧 D1 被否决并移入 `superseded/`；D1′ 重做为「构建配置 + 出包门禁」；D2 获批准并**已应用**；补丁改为 `D1D2-app-candidates-v2.patch`（真实工作树导出）；新增门禁自检 4 组证据与 3 条工具链坑 |
| 2026-10-14 | v3：**保留 Codex 的结构化调用改动**（`tool/release_preflight.ps1:109` 由 `Invoke-Expression $buildCmd` 改为 `& $Flutter build apk --release "--dart-define=$defineKey=$value"`，`$buildCmd` 仅作显示）；补丁重出 **28,087 B**（`git apply --check -R`=0）；新增 **argv 逐参数 stub 证据**（零 release 包）；analyze 0 / test **175** 复跑通过 |
| 2026-10-14 | v4：按 `m00572` §1–§4 实作**设备级取数候选（D7）** —— 新增 `device_scope.dart` / `device_repository.dart` / `MyDevice` / `fetchMyDevices` + 首页按 `MyDevicesResult` 如实渲染 + `errForbidden` 三语 + 2 个新测试文件；补丁重出 **66,988 B**（`git apply --check -R`=0）；analyze 0 / test **198** 全过；首跑 9 条失败的根因与修正如实留档（见 §4） |
| 2026-10-14 | v5：按 `m00962` 实作**设备级详情数据候选（D8）** —— `device_data.dart` / `device_data_repository.dart` / `fetchDeviceChatHistory` / `fetchDeviceMemory` / `chat_cache` v2 归属键 / 详情页与首页分页接入 + `detailOpenFromMyDevices`、`homeLoadMore` 三语 + 新测试文件；补丁重出 **112,109 B**（`git apply --check -R`=0）；analyze 0 / test **214** 全过；**真机首次接入**（vivo NEX A）走查记录见 `真机走查记录_20261014.md` §8（新包安装被系统弹窗拦下，数据无损） |
| 2026-10-14 | v6：**真机走查第 2 次**（逐项：启动/登录保留/三语/禁用态）并把抓到的 **D9** 修掉（设置页西语摘要漏 `'es'` 分支 + 回归用例）；补丁重出 **114,227 B**（`git apply --check -R`=0）；analyze 0（78.0s）/ test **215** 全过；**证据目录移出仓库**（`_tmp/` 在父仓里是被 git 跟踪的，640 个文件）→ `C:\Users\26922\AIToyEvidence\app_device_20261014\` |
| 2026-10-14 | v7（按 `m02054` §1/§3/§5）：① **云侧事实订正** —— `GET /device/bind/{agentId}` **本来就按当前用户过滤**，「不按用户过滤 / 跨用户泄露」的说法在全仓库（代码注释 + 日志 + 审计 + 清单 + 契约 + 待配合清单）**撤回并改口**，`/device/mine` 的理由改述为确定性接入策略；② **D10 业务码分类** —— `HTTP 200 + body.code 401/403/404/501` 与传输层分开判（`ApiException` 四个布尔 + `fromApiError` 顺序 + `test/api_business_code_test.dart` 14 例），403 不清 token、body 404/501 不再绕过「未开通」；③ **`boundSince`**（`MyDevice` 解析 + 云侧契约 §3.7 的 fail-closed 要求）；补丁重出 **121,623 B**（`git apply --check -R`=0）；analyze 0（5.8s）/ test **229** 全过（215 → 229） |
| 2026-10-14 | **v8（按 `m02327`：先冻结、再验证、后构建、单次安装）**：旧候选包（`8C82…6CB6`，16:55:29）**早于** D9/D10 修改 ⇒ 判定「不代表最新代码」并**弃用**。同一进程内完成：冻结源码清单（`lib/`+`test/` 54 文件 sha256 → 清单指纹 `f13fe472…5f94`）→ `flutter analyze` 0（5.0s）→ `flutter test` **229/229**（`00:24`）→ `flutter build apk --debug`（**零 `--dart-define`**，Gradle 49.3s）→ 新包 **190,838,460 B** / sha256 `6692df2dcd5ff00fcff4fdb468e6a9d8b57d3f7417ea5f2a9282f811b3b5f9d5` / `apksigner verify` **Verifies**（v2，DN `CN=Android Debug`）→ **单次** `adb -s c7af3495 install -r` 返回 **`Success`**（无弹窗，无需用户点按）→ 成功判据：`lastUpdateTime` `2026-10-05 12:57:59` → **`2026-10-14 17:26:54`**、`firstInstallTime` 未变、登录态保留（**不用版本字符串**）。装后真机复测：有效地址 **`http://8.138.210.26/xiaozhi`**（旧 `localDocker` 偏好未覆盖默认）、冷启动登录保留、西语摘要正确，并抓到 **`HTTP 200 + {"code":401}`** 的真云证据（PC 侧无凭据复现 `/device/mine`、`/device/bind/1`、`/agent/list` 三者同形）。**未验证**：`notProvisioned`（token 过期被 401 挡住）、Q2 详情禁用态（列表进不去）、请求级「零旧路径」。细节见 `真机走查记录_20261014.md` §10 |
| 2026-10-14 | **v10（按 `m02613`：路径对齐 + 两线共用 fixture；D11）**：① **契约新增 §3.9**（App 实发 `GET /device/{mac}/chat-history?page=&limit=` + `GET /device/{mac}/memory` ↔ 云候选 v2 只有 `/{mac}/sessions` 与 `/{mac}/chat-history/{sessionId}` ⇒ **缺设备级分页消息与 `/memory`**，云侧必须补，且**不许改老 `/agent/*` 假接通**）；② **唯一 fixture** `app/云侧契约候选_设备归属_20261014_fixtures.json`（14 例，含 `rules`：transport / filtering / paging / mac / aliases + `canonical` 壳）**两条线共用**，App 侧新增 `test/device_contract_fixture_test.dart` **直接解析它**（15 例，每个失败用例都断言**零旧路径请求**）；③ **MAC 大小写订正**：§2.2 原写「规范化大写」是错的 —— App 一律**小写**（`normalizeMac = trim().toLowerCase()`），云侧匹配大小写不敏感、响应回小写；fixture 全文改小写；④ §3.9.1 定死**排序与分页稳定性**（`createdAt DESC, id DESC`、跨页不重不漏、`total` = **消息条数**不是 session 数、App 不本地排序且加载更早页按 id 去重、**空页 ≠ 未实现**）；⑤ **§3.7 订正一处过头话**：「缺省不展示历史」这道**客户端**闸门**还没实作**（详情页只拿到 mac）⇒ 现在唯一依靠是云侧 fail-closed；⑥ App 容错一处：`Paged.fromJson` 也认 **`limit`**（否则 `hasMore` 第 2 页后算错）；补丁重出 **122,373 B**（`git apply --check -R`=0）；analyze 0（90.0s 首跑 / 3.6s 复跑）/ test **244** 全过（229 → 244）；证据 `C:\Users\26922\AIToyEvidence\app_r10_contract\`（**编辑注**：本行文字位置在下面 v9 行之前，仅为写入顺序；v9 内容时间更早） |
| 2026-10-14 | **v9（按 `m02451`：受控代理拿请求级证据；**本轮零代码改动、补丁仍 121,623 B**）**：登录恢复有效之后，用 `adb reverse` + 本机记录器把 App 的**真实请求**记下来（只记方法/路径/HTTP 状态/业务码整数，**不记**任何头、凭据、正文）。实测三条：`GET /device/mine?page=1&limit=50` → **`HTTP 200 code=404`**（App 带 token）、`GET /device/mine` → `HTTP 200 code=401`（无凭据）、`GET /user/pub-config` → `HTTP 200 code=0`（「测试连接」）。⇒ ① **零旧路径真机证据成立**：冷启动到首页只有那**一条**请求，**零 `/agent/*`、零 `/device/bind/*`**（取代了「只能到构建参数 + 单测」那一层）；② **真云响应壳 = `HTTP 200 + body.code`**（成功 0 / 未路由 404 / 无凭据 401），App 的 **D10** 正是把「未上线」判对的那条路，首页如实显示「这个功能正在开通中」；③ 鉴权过滤在路由之前 ⇒ 无凭据测不出端点是否存在。**仍未验证**：Q2 两个端点的真实形状（详情页要列表先有设备）。契约同步新增 §3.8 与 v5 changelog；细节见 `真机走查记录_20261014.md` §11 |
| 2026-10-14 | **v11（按 `m02842` §4：动态分页 + fixture 治理；D12）**：① 契约新增 **§3.9.3 快照边界** —— 首屏可带 `snapshot`、后续页原样回传、服务端把结果锚在同一快照上（否则「新消息到达期间加载更早页」必然重复或漏行）、二级排序键 `createdAt DESC, id DESC`、相邻页允许轻微重叠但**去重不得丢新行**、**空尾页 = 读完了（不是未实现）**、翻页途中被解绑/改绑 → `code=403`，并写明「**客户端去重/不排序只是容错，不能替代服务端快照与 owner+mac+纪元过滤**」；② **fixture 升 v2**（`aitoy-device-contract-fixtures/v2`，**20 例** = v1 的 14 例 + 6 个动态分页用例：快照回传 / 新消息到达 / `createdAt` 平局按 id / 相邻页重叠 / 空尾页 / 翻页途中改绑），新增 **`rules.governance`**（唯一文件、禁止复制偷改、改必升版本并记 `changelog`）；③ App 实作 **`DeviceHistoryPage.snapshot`** + `loadHistory(snapshot:)` + `fetchDeviceChatHistory(snapshot:)` + 详情页 `_loadMore` 保留令牌与**空页即停**（`hasMore && messages.isNotEmpty`）；④ 测试：fixture 文件 **15 → 21** 项、全量 **244 → 250** 项全过；补丁重出 **124,301 B**（sha256 `16a69b0d3411c2eca8ce966432d0917aa61ebf25ee0df760b361c608fd205654`，`git apply --check -R`=0）；证据 `C:\Users\26922\AIToyEvidence\app_r11_paging\`（含 fixture 升级脚本 `upgrade_fixture_v2.py`） |
| 2026-10-14 | **v12（按 `m03016` §1–§4：缓存 scope 加「服务器确认的绑定纪元」；D13）**：① **契约新增 §3.7.1**（客户端缓存 scope = 认证用户 + 规范化 MAC + 服务器确认的纪元；纪元未知 ⇒ 不读不写不 prime；重绑换目标、在途旧响应不得覆盖；换语言不改纪元；旧无纪元缓存**不自动迁移**；403/未开通**先撤下**再报错；`snapshot` 不许当纪元）并改 §3.7 的 App 侧说明为「**v8 只补上缓存这一半**，数据面 fail-closed 仍在云侧」；② **App 实作 5 处**：`MyDevice.bindingEpoch`（opaque `bindingEpoch` → `boundSince` 的 UTC 毫秒 → `null`，**不猜时间**）、`ChatCache` **v3 键** `chat_cache:<用户>\|<mac>\|<纪元>`（`epochlessKeyFor` / `legacyKeyFor` 只用于识别、**不自动迁移**）、`DeviceDetailTarget.bindingEpoch` 进 `sameTarget` 比较、详情页 `_primeFromCache` 纪元未知不 prime + `_writeCache` 带纪元 + **新增 `_withdrawChatContent()`**（403/未开通**撤下**旧内容再报错，`_loadMore` 403 与静默刷新同样撤下，不再「一概保留」）、`main.dart` 路由与 `my_products_page.dart` 传参；③ **测试**：新增 `test/chat_cache_epoch_test.dart` **8 例**（纪元解析与键 / 未知纪元零 prime / 重绑零旧消息 / 同纪元换语言连续 / 跨账号隔离 / 在途 rebind 丢弃迟到响应 / 403 撤下）+ `test/product_detail_test.dart` 加纪元参数；**不升 fixture、不改接口**；④ 验证：analyze 0（2.8s）/ test **258** 全过（250 → 258）；补丁重出 **135,145 B**（sha256 `ac343d99ffe16525f61ffcaa165b243edf15f7658cee7987a8201710a274d061`，`git apply --check -R`=0）；证据 `C:\Users\26922\AIToyEvidence\app_r12_epoch_cache\`；⑤ **仍未验证**：真实两用户隔离、接口上线后的真机联调（本轮**未装手机包、未重新登录、未碰旧接口、未改绑定/DB**） |
| 2026-10-14 | **v13（按 `m03253`：纪元**实际字段**核对 + fixture v3 + 碰撞记录为未解决项；D14）**：① **契约新增 §3.7.2** —— 云候选**实际**下发 `DeviceMineVO.bindTime`（mine）/ `UserShowDeviceListVO.createDateTimestamp`（bind 列表），都是 epoch 毫秒 `Long`，**都不是** `boundSince`；**canonical 仍是 `boundSince`**，两者只能是**同一语义的别名**；并记录**未解决项**：服务端精度只到秒时，同秒「解绑+重绑」在客户端派生出**同一个键**（无法区分）⇒ 必须由云侧给**有依据的唯一绑定标识**，给不出就 fail-closed，**不得**写「已解决」；② **fixture 升 v3**（`aitoy-device-contract-fixtures/v3`、**23 例** = 20 + 3 个纪元字段核对例；新增 `rules.epoch`），App fixture 测试同步断言 v3 / 23 例 / `changelog >= 3`；③ **App 容错**：`_asDate` 认**数字字符串** epoch（13 位毫秒 / 10 位 ≥1e9 按秒）、`_bindingEpochOf` 文档写明精度与碰撞边界、`chat_cache_epoch_test.dart` 增 **2 例**（数字字符串解析；**碰撞事实 + opaque 逃生口**）；④ **分页失败口径**：`_loadMore` 注释改「**判据是授权还在不在**」—— 403 撤回优先，同 owner/同纪元的断网·5xx 才保留**合法**内容，不许混同；⑤ 验证：analyze 0（5.6s）/ test **263** 全过（258 → 263），补丁重出 **137,270 B**（sha256 `03a9deba7b1d2aa73f995fb194afe09408c821db9b51d2cda48b7536c61c60c0`，`git apply --check -R`=0），工作树 **19 改 + 13 新增**；证据 `C:\Users\26922\AIToyEvidence\app_r13_fields\`；⑥ 本轮**未装手机包、未重新登录、未碰旧接口、未改绑定/DB、未 commit/push/release**；⑦ 云侧待办不变：补分页 `/chat-history`、`/memory`、纪元 fail-closed 与**唯一绑定标识**（给不出则 fail-closed） |
| 2026-10-14 | **v14（按 `m03415`：订正「数值字符串纪元」识别规则，并修补上一版的自相矛盾）**：① 病根 —— v13 的 D14 写「10 位且 ≥1e9 按秒，这样不会把 `"2026100217"` 误当 epoch」，而 `"2026100217"` **本身就 ≥1e9**，两句话不能同时成立；② 复核**真实代码**（不是改描述）：`lib/api/models.dart` 的 `_asDate` 现在**先判日历形状**，`YYYYMMDD[HH[MM[SS]]]` 命中时 **10/12/14 位一律返回 `null`**（不认、也不交给 `DateTime.parse`），只有 8 位 `YYYYMMDD` 仍按日期解析；epoch 数字/数字字符串只认**可判定窗口**：13 位 ∈ `[1e12, 4102444800000]` 按毫秒、10 位 ∈ `[1e9, 4102444800]` 按秒；③ **实测发现**：`DateTime.parse("2026100217")` 会把前 6 位当**年份 202610**，产出垃圾 `t6331590864000000` —— 这正是 v13 那条规则在真实代码里的后果（测试先红后绿记录下来）；④ **定向测试**（`test/chat_cache_epoch_test.dart`「纪元值：数字字符串 / 无歧义窗口」组）：`"1780000000"` → 秒、`"1780000000000"` → 毫秒、`"2026100217"` → `null`、数字 `2026100217` → `null`、`"9999999999999"` → `null`、`"20261002170000"` → `null`、`"20261002"` → 日期；⑤ 重申 **`lastSeenAt`/`lastConnectedAtTimestamp` 不是绑定纪元**（只用于在线展示，不得进缓存键）；⑥ **不动 fixture**（v3 的 20+3 例与 `rules.epoch` 未提数值字符串形态，属文档口径订正 ⇒ 不升版、不移动云线门禁输入），**不动接口**；⑦ 验证：analyze 0（4.9s）/ test **263** 全过，补丁重出 **140,640 B**（sha256 `2575338b4524c20f4d9050dc354ac4a6dd12a415747ad4847a61e05753f446e9`，`git apply --check -R`=0），工作树 **19 改 + 13 新增**；证据 `C:\Users\26922\AIToyEvidence\app_r14_epoch_format\`；⑧ 本轮**未装手机包、未重新登录、未碰旧接口、未改绑定/DB、未 commit/push/release** |
| 2026-10-14 | **v15（按 `m03538`：修 Codex 用真实 `MyDevice.fromJson` 复现出的四处解析问题；**144,143 B**）**：① **整数与数字字符串并到同一个 `_epochFromDigits`** —— 上一版报告的「整数同规则」**不成立**（`int 9999999999999` → `t9999999999999`，而同样字符串是 `null`），现在**同一数值不因 JSON 类型不同而一个通过一个拒绝**，越界/异形一律安静 `null`、**不抛**（含 int64 上限）；② **严格日历**：新增 `_daysInMonth`（闰年 `(y%4==0 && y%100!=0) || y%400==0`）+ `_strictYyyymmdd`，带分隔符的日期文本先用 `_isoHead` 校验 `YYYY-MM-DD` 头 ⇒ `20260230` / `20260229` / `20261301` / `2026-02-29` / `2026-02-30` **不再**被 `DateTime` 滚动接受（旧行为实测派生 `t1772380800000`）；③ `_looksLikeCalendarDigits` 正名为**形状识别 / 保守拒绝策略**（**不是**「无歧义事实」；`日 ≤ 31` 只是粗筛），服务端**已声明单位**的字段照声明处理、**不**凭长相换单位；④ **先红后绿**：`test/chat_cache_epoch_test.dart` 增「真实反例①–⑤」五组（非法日历 / 类型一致 / 窗口边界表逐例比对 int 与 string / 闰日合法与非法 / 边界异常不抛出），红态 `00:03 +10 -5` → 绿态 `+15`；Codex 复现脚本（`C:\Users\26922\AIToyEvidence\codex_r14_review\probe.dart`，零网络、真实 `MyDevice.fromJson`）四例现在**全部 `null`**；⑤ **fixture v3 冻结不动**（只改文档口径与客户端解析 ⇒ 不升版、不移动云线门禁输入）；⑥ 验证：analyze 0（76.3s）/ test **268** 全过（263 → 268），补丁重出 **144,143 B**（sha256 `4fcb81148477b610c8c2e9e09b08d00214e48f24735088e7019577cdd0ba7bb3`，`git apply --check -R`=0），工作树 **19 改 + 13 新增**，HEAD `be0f920` 未提交；证据 `C:\Users\26922\AIToyEvidence\app_r15_epoch_strict\`；⑦ **同秒重绑碰撞仍未解决**（不许拿这些解析修复宣称隔离完成）；本轮**未装手机包、未重新登录、未碰旧接口、未改绑定/DB、未 commit/push/release** |
