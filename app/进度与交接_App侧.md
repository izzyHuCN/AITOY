# App 侧进度与交接（滚动更新）

> **给下一位接手的人 / 下一个 AI 会话看。** 本文件只记录**状态与下一步**，
> 架构与约定见 `CLAUDE.md`，跨侧依赖见 `待云端配合.md` / `待固件配合.md`，
> 原始需求见 `00`~`06`。
>
> 最后更新：2026-10-14 第 15 轮（**按 `m03538` 修 Codex 真实复现的四处解析问题：整数与字符串同口径 + 严格日历；未提交**）：
> ① **病根 —— 上一版报告的「整数同规则」不成立**：`_asDate` 的整数分支**没套 epoch 窗口**，
> `int 9999999999999` 会派生出 `t9999999999999`（2286 年），而**同样的字符串**是 `null`。
> ② **本轮真实代码改动**（`lib/api/models.dart`）：整数与数字字符串**并到同一个 `_epochFromDigits`**
> （同一数值**不因 JSON 类型不同**而一个通过一个拒绝；越界/异形一律安静返回 `null`、**不抛**，含 int64 上限）；
> 新增 `_daysInMonth`（闰年 `(y%4==0 && y%100!=0) || y%400==0`）与 `_strictYyyymmdd` —— 8 位 `YYYYMMDD`
> 必须**年月日真实存在**；带分隔符的日期文本先用 `_isoHead` 抓 `YYYY-MM-DD` 头做严格校验 ⇒
> `20260230` / `20260229` / `2026-02-29` **不再被 `DateTime` 自动滚动**接受（旧行为实测派生 `t1772380800000`）；
> `_looksLikeCalendarDigits` 正名为**形状识别 / 保守拒绝策略**（**不是**「无歧义事实」；`日 ≤ 31` 只是粗筛），
> 服务端**已声明单位**的字段照声明处理、**不**凭长相换单位。
> ③ **先红后绿**：`test/chat_cache_epoch_test.dart` 新增「真实反例①–⑤」五组（非法日历 / 类型一致 /
> 窗口边界表逐例比对 int 与 string / 闰日合法与非法 / 边界异常不抛出），红态 `00:03 +10 -5` → 绿态 `+15`；
> Codex 的复现脚本（`C:\Users\26922\AIToyEvidence\codex_r14_review\probe.dart`，零网络、真实
> `MyDevice.fromJson`）四例现在**全部 `null`**（`String 20260230` / `int 9999999999999` /
> `String 9999999999999` / `int 2026100217`）。
> ④ **fixture v3 冻结不动**（本轮只改文档口径与客户端解析 ⇒ 不升版、不移动云线门禁输入）；`lastSeenAt`
> 不是绑定纪元已在契约 §3.7.2 写明。
> ⑤ **验证**：`flutter analyze` 0（76.3s）/ `flutter test` **268 全过**（263 → 268）；补丁重出 **144,143 B**
> （sha256 `4fcb8114…7bb3`，`git apply --check -R`=0），工作树 **19 改 + 13 新增**，HEAD `be0f920` **未提交**；
> 证据 `C:\Users\26922\AIToyEvidence\app_r15_epoch_strict\`。
> ⑥ **边界**：未装手机包、未重新登录、未碰旧接口、未改绑定/DB、未 commit/push/release；**同秒重绑碰撞
> 仍未解决**（不许拿这些解析修复宣称隔离完成）；fixture / 单测 PASS ≠ 真实隔离通过。
>
> 上一版 2026-10-14 第 14 轮（**按 `m03415` 订正「数值字符串纪元」的识别规则；未提交**）：
> ① **病根**：第 13 轮写的「10 位且 ≥1e9 按秒 —— 这样不会把 `"2026100217"` 误当 epoch」**自相矛盾**
> （`"2026100217"` 本身就 ≥1e9）。本轮**复核真实代码而不是只改描述**：`lib/api/models.dart` 的 `_asDate`
> 现在**先判日历形状**，`YYYYMMDD[HH[MM[SS]]]` 命中时 **10/12/14 位一律返回 `null`**（不认、也不交给
> `DateTime.parse`），只有 8 位 `YYYYMMDD` 仍按日期解析；epoch 数字/数字字符串只认**可判定窗口**：
> 13 位 ∈ `[1e12, 4102444800000]` 按毫秒、10 位 ∈ `[1e9, 4102444800]` 按秒；
> ② **实测发现（写进契约 §3.7.2 的 v10 订正）**：`DateTime.parse("2026100217")` 把前 6 位当**年份 202610**，
> 产出垃圾值 `t6331590864000000` —— 这正是上一条规则在真实代码里的后果；
> ③ **定向测试** `test/chat_cache_epoch_test.dart`「纪元值：数字字符串 / 无歧义窗口」组：
> `"1780000000"` → 秒、`"1780000000000"` → 毫秒、`"2026100217"` → `null`、数字 `2026100217` → `null`、
> `"9999999999999"` → `null`、`"20261002170000"` → `null`、`"20261002"` → 日期；
> ④ 重申 **`lastSeenAt` / `lastConnectedAtTimestamp` 不是绑定纪元**（只用于在线展示，**不得**进缓存键）；
> `boundSince` 与 `bindTime`/`createDateTimestamp` 若表示同一次绑定**必须一致**；
> ⑤ **不动 fixture**（v3 的 20+3 例与 `rules.epoch` 未提数值字符串形态，属文档口径订正 ⇒ 不升版、
> 不移动云线门禁的输入），**不动接口**；
> ⑥ **验证**：`flutter analyze` 0（4.9s）/ `flutter test` **263 全过**；补丁重出 **140,640 B**
> （sha256 `2575338b…46e9`，`git apply --check -R`=0），工作树 **19 改 + 13 新增**，HEAD `be0f920` **未提交**；
> 证据 `C:\Users\26922\AIToyEvidence\app_r14_epoch_format\`；
> ⑦ **边界**：未装手机包、未重新登录、未碰旧接口、未改绑定/DB、未 commit/push/release；
> **fixture / 单测 PASS ≠ 真实隔离通过**（云 package + 隔离 DB 两用户 HTTP 门禁通过后再一次性构建最新 debug 包）；
>
> 上一版 2026-10-14 第 13 轮（**按 `m03253` 核对纪元的「实际字段」：fixture 升 v3 + 别名·数字字符串容错 +
> 同秒碰撞记为**未解决项**；未提交**）：
> ① **只读核对（未改库、未改绑定）**：云候选 `DeviceMineVO` 实际下发 **`bindTime`**、`UserShowDeviceListVO`
> 实际下发 **`createDateTimestamp`**（都是 epoch **毫秒** `Long`）—— **都不是** `boundSince`（那只是云侧历史查询的入参名）；
> 契约新增 **§3.7.2** 把这件事写死：**canonical 仍是 `boundSince`**，这两个名字只能是**同一语义的别名**（不许给出不同时刻）；
> ② **未解决项（不许写成已解决）**：`create_date` 若只到**秒**，同一秒「解绑 + 重绑」两条绑定行在客户端派生出
> **同一个键** ⇒ 客户端**区分不了**；要区分必须由云侧下发**有依据的唯一绑定标识**（绑定行 id / 版本 / 唯一约束），
> 给不出就 fail-closed。新测试把**碰撞事实**断言下来（同时断言 opaque 标识下键必然不同）；
> ③ **App 容错三处**：`_asDate` 认**数字字符串** epoch（⚠️ 该规则已被第 14 轮订正为**无歧义窗口**）、
> `_bindingEpochOf` 文档写明**精度与碰撞边界**、`_loadMore` 失败分支注释改「**判据是授权还在不在**」
> （403 含 `HTTP 200 + body.code=403` **撤回优先**；同 owner、同纪元下的断网 / 5xx 才保留**合法**内容）；
> ④ **fixture 升 v3**：`schema: aitoy-device-contract-fixtures/v3`、**23 例**（v2 的 20 例 + 3 个纪元字段核对例），
> 新增 `rules.epoch`（scope 维度 / canonical / `serverActualToday` / 别名 / opaque 优先 / 同秒碰撞与 fail-closed /
> 客户端不得猜）；App 侧 `test/device_contract_fixture_test.dart` 同步断言 v3 与 23 例；
> ⑤ **验证**：`flutter analyze` 0（5.6s）/ `flutter test` **263 全过**（258 → 263）；补丁重出 **137,270 B**
> （sha256 `03a9deba…60c0`，`git apply --check -R`=0），工作树 **19 改 + 13 新增**，HEAD `be0f920` **未提交**；
> 证据 `C:\Users\26922\AIToyEvidence\app_r13_fields\`；
> ⑥ **边界**：未装手机包、未重新登录、未碰旧接口、未改绑定/DB、未 commit/push/release；
> **fixture / 单测 PASS ≠ 真实隔离通过**；真机联调等云 package 与隔离 HTTP 门禁通过后再一次性构建最新 debug 包；
>
> 上一版 2026-10-14 第 12 轮（**按 `m03016` §1–§4 把本地缓存 scope 加上「服务器确认的绑定纪元」；未提交**）：
> ① **契约新增 §3.7.1**（客户端缓存 scope = 认证用户 + 规范化 MAC + **服务器给的纪元**）并把 §3.7 的 App 侧说明改成
> 「**v8 只补上缓存这一半**」：`boundSince == null` 时**不读、不写、不 prime** 缓存（fail-closed，
> **不许**用本地当前时间/默认 0 凑一个可信纪元）、同账号解绑重绑纪元变了就等于**换目标**（不 prime 旧缓存、
> 在途旧响应不得覆盖）、换语言**不改**纪元（同设备连续）、跨账号绝不互读、旧的无纪元聚合缓存**不自动迁移**
> （原件保留但隔离）、`code=403`/未开通时**先撤下不再被授权的旧内容**再报错（不许用缓存绕过）；
> **数据面**的 fail-closed **仍然只在云侧**（客户端不按纪元截断服务端返回的历史行）；
> ② **App 实作 5 处**：`MyDevice.bindingEpoch`（服务端 opaque `bindingEpoch`/`binding_epoch` → 否则
> `boundSince` 的 UTC 毫秒 → 都没有 = `null`）、`ChatCache` **v3 键** `chat_cache:<用户>|<mac>|<纪元>`
> （`epochlessKeyFor` / `legacyKeyFor` 只用于**识别**，不自动迁移）、`DeviceDetailTarget.bindingEpoch`
> 并进 `sameTarget` 比较、详情页 prime/写缓存带纪元 + **新增 `_withdrawChatContent()`**（403/未开通撤下旧内容，
> `_loadMore` 403 与静默刷新同样撤下 —— 不再「一概保留」）、`main.dart` 路由参数与 `my_products_page.dart` 传参；
> ③ **测试**：新增 `test/chat_cache_epoch_test.dart` **8 例**（纪元解析与键 / 未知纪元零 prime / 重绑零旧消息 /
> 同纪元换语言连续 / 跨账号隔离 / 在途 rebind 丢弃迟到响应 / 403 撤下）+ `test/product_detail_test.dart` 加纪元参数；
> ④ **验证**：`flutter analyze` 0（2.8s）/ `flutter test` **258 全过**（250 → 258）；补丁重出 **135,145 B**
> （sha256 `ac343d99…d061`，`git apply --check -R`=0），工作树 **19 改 + 13 新增**，HEAD `be0f920` **未提交**；
> 证据 `C:\Users\26922\AIToyEvidence\app_r12_epoch_cache\`；**不升 fixture、不改接口**（`boundSince` 本来就在契约里）；
> ⑤ **本轮边界与仍未验证**：**未装手机包、未重新登录、未碰旧接口、未解绑真实板、未改 DB、未 commit/push/release**；
> 真实两用户隔离与接口上线后的真机联调仍未做 —— **fixture / 单测 PASS ≠ 真实隔离通过**；
>
> 上一版 2026-10-14 第 11 轮（**按 `m02842` §4 补动态分页边界 + fixture 治理；未提交**）：
> ① **契约新增 §3.9.3（快照边界）**：首屏响应可带 `snapshot` 令牌，后续页**原样回传**、服务端把结果
> 锚在同一快照上 —— 否则「读完第 1 页之后又来了一条新消息」会让 `OFFSET` 整体位移，老行被挤到下一页
> （**漏读**）或重复读；同时定死二级排序键 `createdAt DESC, id DESC`、相邻页允许轻微重叠但**去重不得丢新行**、
> **空尾页 = 读完了（不是未实现）**、翻页途中被解绑/改绑 → `code=403`；并写明
> 「**客户端去重/不排序只是容错，不能替代服务端快照与 owner+mac+纪元过滤**」，也不许用本地排序掩盖服务端顺序错误；
> ② **fixture 升 v2**：`schema: aitoy-device-contract-fixtures/v2`、**20 例**（v1 的 14 例 + 6 个动态分页用例：
> 快照回传 / 新消息到达 / `createdAt` 平局按 id / 相邻页重叠 / 空尾页 / 翻页途中改绑），新增 **`rules.governance`**
> （两条线共用唯一文件、**禁止各自复制后偷改字段/路由**、改必升 `schema`/`schemaVersion` 并记 `changelog`、同步另一条线）；
> ③ **App 实作 4 处**：`DeviceHistoryPage.snapshot` / `DeviceDataRepository.loadHistory(snapshot:)` /
> `ApiClient.fetchDeviceChatHistory({…, snapshot})` 把令牌当查询参数回传 / 详情页 `_loadMore` 保留首屏令牌 +
> **空页即停**（`hasMore && messages.isNotEmpty`）+ 翻页失败或 403 保留已有内容 + 换目标清空令牌；
> ④ **验证**：`flutter analyze` 0（7.9s）/ `flutter test` **250 全过**（244 → 250；其中 fixture 文件 15 → 21）；
> 补丁重出 **124,301 B**（sha256 `16a69b0d…0654`，`git apply --check -R`=0），工作树 **19 改 + 12 新增**，
> HEAD `be0f920` **未提交**；证据 `C:\Users\26922\AIToyEvidence\app_r11_paging\`（`upgrade_fixture_v2.py` + `inspect_fixture.py`）；
> ⑤ **仍未验证（不许当成已通过）**：真实两用户隔离、并发写入下的真实分页稳定性、接口上线后的真机联调；
> **fixture 当前 PASS ≠ 真实隔离已通过**；详见契约 §3.9.3；
>
> 上一版 2026-10-14 第 10 轮（**按 `m02613` 做路径对齐 + 两条线共用 fixture；未提交**）：
> ① **发现并落成契约的缺口**：App 详情页实发 `GET /device/{mac}/chat-history?page=&limit=` 与
> `GET /device/{mac}/memory`，而云候选 v2（`DeviceController.java`）只有 `/{macAddress}/sessions`（:134）
> 与 `/{macAddress}/chat-history/{sessionId}`（:157）⇒ **没有设备级分页消息、没有 `/memory`**；
> 契约新增 **§3.9 路径对齐**：云侧必须补这两个端点，且**不许改老 `/agent/*` 去假接通**；
> ② **唯一 fixture（两条线共用）**：`app/云侧契约候选_设备归属_20261014_fixtures.json`（14 例：
> Q1 五态 / Q2b 六态 / Q2c / 裸数组容错，附 `rules`（transport·filtering·paging·mac·aliases）与 `canonical` 壳）；
> App 侧新增 `test/device_contract_fixture_test.dart` **直接解析这份 JSON**（15 例，每个用例都断言**零旧路径请求**）；
> ③ **MAC 大小写订正**：契约 §2.2 原写「规范化大写」是**错的** —— App 一律**小写**
> （`normalizeMac = trim().toLowerCase()`），云侧匹配大小写不敏感、响应回小写；fixture 与测试同步改小写；
> ④ **口径定死（§3.9.1）**：排序 `createdAt DESC, id DESC`、跨页不重不漏、`total` = **消息条数**（不是 session 数）、
> App **不做本地排序**（保持服务端顺序）、加载更早页按 **id 去重**、**空页 ≠ 未实现**；
> ⑤ **订正一处过头话（§3.7）**：「`boundSince` 缺省就不展示历史」这道**客户端闸门还没实作**
> （详情页只拿到 mac）⇒ 在云侧补上纪元过滤之前，唯一依靠是**云侧 fail-closed**；
> ⑥ **App 容错一处**：分页壳 `Paged.fromJson` 也认 **`limit`**（契约用 `limit` 下发；不认它 `hasMore` 第 2 页后会算错）；
> ⑦ **验证**：`flutter analyze` 0（3.6s 复跑）/ `flutter test` **244 全过**（229 → 244，新增 15 例 fixture 测试）；
> 补丁重出 **122,373 B**（sha256 `06acf224…d474`，`git apply --check -R`=0），工作树 **19 改 + 12 新增**，
> HEAD `be0f920` **未提交**；证据 `C:\Users\26922\AIToyEvidence\app_r10_contract\`
> （`analyze_r10.txt` / `test_r10.txt` / `test_r10_full.txt` / `verify_fixture.txt`）；
> ⑧ **仍未验证（不许当成已通过）**：Q2 两端点的真实响应形状与禁用态（要云侧先补端点，或给一台已绑定设备）；
> 真机仍停在「正在开通中」（`/device/mine` → `code=404`）；细节见契约 §3.9/§3.8 与 `真机走查记录_20261014.md` §11；
>
> 上一版 2026-10-14 第 9 轮（**受控代理拿到请求级证据；本轮零代码改动、未提交**）：
> ① **装置**：手机 `http://127.0.0.1:8899/xiaozhi` →（`adb reverse tcp:8899 tcp:8899`）→ 本机记录器
> → **真云 `http://8.138.210.26`**；记录器每次**只写**「方法 + 路径 + HTTP 状态 + 业务码整数」，
> **不记**任何请求头（含 `Authorization`）、密码/验证码、请求与响应正文；地址是**用设置页正常改的**
> （改完用 `run-as … cat …FlutterSharedPreferences.xml` 核对 `flutter.base_url`，用完切回线路 B 并复核）；
> 先自测「PC→代理→云 200」与「**手机→adb reverse→代理→云 200**」再上真机；
> ② **零旧路径：真机请求级证据成立**（`m02451` 要求的正是这一条）：冷启动到首页，代理上**只有一条**请求
> `GET /xiaozhi/device/mine?page=1&limit=50` —— **零 `/agent/list`、零 `/device/bind/{agentId}`**；
> 连设置页「测试连接」走的也是 `GET /user/pub-config`（**不是** `/agent/list`）；
> ③ **真云响应壳实测（对齐真实响应）**：成功 `HTTP 200 + code=0`；**未路由 → `HTTP 200 + code=404`**
> （`/device/mine`，带有效 token）；无凭据 → `HTTP 200 + code=401`。⇒ 线上**统一是 `HTTP 200 + body.code`**，
> **HTTP 状态码不携带错误语义**（第 8 轮那句在「带 token」一侧同样成立）；App 侧 **D10**
> （`_codeIs(404)/_codeIs(501)` → `isMissing`）正是把「未上线」判对的那条路，首页如实显示
> **「这个功能正在开通中」**（`notProvisioned`），**没有**回落旧接口、**没有**把「没开通」说成「没设备」；
> ④ **此刻登录有效**：同一路径无凭据是 `code=401`、经 App 是 `code=404` ⇒ 鉴权过滤器放行、404 来自路由层；
> 17:26–17:27 同一位置是「登录状态过期了，请重新登录」，17:36 起变为「正在开通中」，
> 设置页账号显示 `lzzyHu`（第 8 轮同一处只显示「已登录」）；17:44 切回线路 B 后仍是「正在开通中」；
> ⑤ **仍未验证（不许当成已通过）**：Q2 两个端点（`/device/{mac}/chat-history`、`/device/{mac}/memory`）
> 的**真实响应形状**与 Q2 禁用态 —— 详情页要「列表里先有设备」，而 `/device/mine` 现在 404 ⇒ 真机上**进不去**；
> ⑥ **现场已恢复**：地址切回 `http://8.138.210.26/xiaozhi`、`adb reverse --list` 已清空、记录器已停
> （此后重启 App，代理日志**零新增** = 已回直连）；账号/密码/验证码**没有**进入本仓、日志或证据目录，
> 也没有读写 secure storage（只读了 `flutter.base_url` 一条地址）；
> ⑦ **本轮不改代码**：补丁仍 **121,623 B**（sha256 `8ab1bdaa…760c`，`git apply --check -R`=0），
> 工作树仍 19 改 + 11 新增，HEAD `be0f920` **未提交**；证据在
> `C:\Users\26922\AIToyEvidence\app_r9_20261014\`（`requests.log` / `rec_proxy.py` / 截图 `p01`–`p09`），
> `_tmp` 下无残留；细节见 `真机走查记录_20261014.md` §11 与契约 §3.8；
> >
> 更早 2026-10-14 第 8 轮（**先冻结、再验证、后构建、单次安装 → 新包真的装上了；未提交**）：
> ① **弃用旧候选包**：Codex 只读实测指出工作区那份 `app-debug.apk`（`8C82…6CB6`，16:55:29）
> **早于** `settings_page.dart`(17:01:33) 与 `api_client.dart`(17:15:11) 的 D9/D10 修改 ⇒
> 它**不含全部最新修复**，「拿它装上再宣称 229 项代码真机通过」不成立 —— **该订正接受**
> （那份包本来也没装上过，见 §9.3）；
> ② **同一进程内：冻结 → 验证 → 构建**：冻结源码清单（`lib/` + `test/` 共 54 文件逐个 sha256，
> 清单指纹 `f13fe472…5f94`；HEAD `be0f9204…`）→ `flutter analyze` 0 问题（5.0s）→
> `flutter test` **229/229**（`00:24`）→ `flutter build apk --debug`（**零 `--dart-define`**，Gradle 49.3s）
> → 新包 **190,838,460 B** / sha256 **`6692df2d…f9d5`** / `apksigner verify` **Verifies**
> （v2；DN `CN=Android Debug`）；
> ③ **单次安装成功**：`adb -s c7af3495 install -r` → **`Success`**（这次**没有弹窗**，不需要用户点按；
> 只触发一次，无重试、无卸载、无换包名）；成功判据按新口径取
> **`Success` + `lastUpdateTime` `2026-10-05 12:57:59` → `2026-10-14 17:26:54` +
> `firstInstallTime` 未变 + 登录态保留**，**没有**拿「versionCode/versionName 都是 1 / 0.1.0」当升级证据；
> ④ **装后真机复测**：有效地址 **`http://8.138.210.26/xiaozhi`**（旧 `localDocker` 偏好**没有**覆盖新 debug 默认；
> 没改地址、没动 prefs / secure storage）、冷启动后**仍是已登录**、切 Español 后首页摘要
> `Tu sesión caducó, inicia sesión de nuevo` 正确（`Mis productos` / `Mis dispositivos` / `28 modelos`）、
> 切回「跟随系统」恢复中文；
> ⑤ **拿到「200 + 业务码」的真云证据**：首页设备区显示「登录状态过期了，请重新登录」（**不是**空列表、
> **不是**网络错误文案），而 PC 侧**无凭据**直连 `GET /xiaozhi/device/mine` 返回
> **`HTTP/1.1 200` + `{"code":401,"msg":"Unauthorized"}`**（`/device/bind/1`、`/agent/list` 同形）
> ⇒ **HTTP 状态码本身不携带错误语义，只有 `code` 能判对** —— 正是 D10/§5 要解决的事，真机与云两边都验到了；
> **附带结论**：鉴权过滤器在路由之前 ⇒ 无凭据时**分不清**「端点不存在（404/501）」与「端点存在但无权限」；
> ⑥ **仍未验证（不许当成已通过）**：`notProvisioned`（本机 token 过期，一律被 `code:401` 挡住；
> 口径上不索要密码/验证码）、Q2 详情页禁用态（列表进不去）、请求级「零旧路径」
> （旧路径与 mine 在 401 下 UI 完全相同，且没有抓包）——证据只到
> 「构建未开 `AITOY_LEGACY_DEVICE_COMPAT`（`device_scope.dart:62` 默认 false、`:84` release 强制 production）
> + 229 项测试 + 真机状态」这一层；
> **设备「为空 / 权限 / 网络」三分仍不下结论** —— 旧包地址 `127.0.0.1` 且无有效 `adb reverse` 时，
> **最直接的原因是网络**；要判「权限」或「确实为空」必须**有请求/响应证据**
> （已同步订正 `真机走查记录_20261014.md` §8.3 与 §9 表第 5 行）；
> 证据全部在**仓库之外** `C:\Users\26922\AIToyEvidence\app_r8_20261014\`（`_tmp` 下无残留）
> >
> 上一版 2026-10-14 第 7 轮（**云侧事实订正 + 业务码分类（D10）+ `boundSince`，未提交**）：
> ① **订正事实**：`GET /device/bind/{agentId}` **本来就按当前登录用户过滤**
> （`DeviceController.java:100-102` → `getUserDeviceList(user.getId(), agentId)`）——
> 此前「不按用户过滤 / 用户会看到别人的设备」的说法**全部撤回**，代码注释、调试日志与全部相关文档同步改口；
> `/device/mine` 的理由改述为**确定性接入策略**（一个接口替代 90 次遍历 + 覆盖目录外设备 + 分页），
> 「正式包默认不回落」策略不变；
> ② **D10 业务码分类**：云侧现役很多错误是 `HTTP 200 + body.code = 401/403/404/501`，
> 现在 `ApiException` 的 401/403/404/501 判据**同时看传输层与业务码**，
> `fromApiError` 顺序重排（403 → 「没权限」而不是「登录过期」；404/501 优先于 5xx → 「正在开通中」）；
> **403 不清 token**；新增 `test/api_business_code_test.dart` 14 例；
> ③ **`MyDevice.boundSince`**（绑定纪元）+ 云侧 fail-closed 要求写进契约 §3.7；
> `flutter analyze` 0 问题（5.8s）、`flutter test` **229/229**（215 → 229）；
> 候选补丁重出 **121,623 B**（`git apply --check -R`=0）；落盘 **19 改 + 11 新增**）
>
> 上一版 2026-10-14 第 6 轮（**真机走查第 2 次做完 + 修掉真机抓到的 D9，未提交**：
> 「执行已有 debug 真机走查」逐项实测 —— 启动**直进首页**（登录态保留）、设置页在切到 English / Español
> 再切回后**仍是已登录**、中·英·西**三语实机截图**且切回「跟随系统」后与初始截图 **sha256 相同**、
> 商品页采购按钮与遥控页动作键**如实禁用**（页面不画在线状态）；
> 真机抓到并修掉 **D9**：设置页「界面语言」那一行的摘要 `switch` 漏了 `'es'` 分支（选了 Español 整页变西语、
> 只有这一行还写「跟随系统」）+ 加了**修之前必红**的回归用例；
> `flutter analyze` 0 问题（78.0s）、`flutter test` **215/215**（214 → 215）；候选补丁重出 **114,227 B**（`git apply --check -R`=0）；
> **手机截图/logcat 已移出仓库** → `C:\Users\26922\AIToyEvidence\app_device_20261014\`
> —— 因为 `C:\AITOY\_tmp\` 在父仓里其实**是被 git 跟踪的**（640 个文件），不能当私密目录用；
> 新 debug 包仍**没装上**（vivo 弹窗 `INSTALL_FAILED_ABORTED`，数据无损）→ 需要用户点「允许安装」或开「USB 安装」）
>
> 上一版 2026-10-14 第 5 轮（**设备级详情数据 + 缓存归属候选已落盘、未提交**：新增 `lib/api/device_data.dart`
> / `lib/services/device_data_repository.dart` / `fetchDeviceChatHistory` / `fetchDeviceMemory`；
> 详情页与列表**共用同一个 `deviceScope` 口径** —— 正式包默认**零旧 B3/B4/B5 请求**（旧的按 agentId 取数
> 不按用户/设备过滤）；`ChatCache` 键升级为 **`chat_cache:{用户}|{mac}`**（语言不进键、旧 v1 键不读不迁）；
> 首页设备列表**支持分页加载**；`flutter analyze` 0 问题、`flutter test` **214/214**（198 → 214）；
> **真机首次接入**（vivo NEX A / Android 10）：登录态保留、目录 28 型号正常；新 debug 包 `adb install -r`
> 被 vivo 安装弹窗拦下（`INSTALL_FAILED_ABORTED`，**数据无损**）→ 需用户点「允许安装」；
> 候选补丁重出 **112,109 B**（`git apply --check -R`=0））
>
> 上一版 2026-10-14 第 4 轮（**设备级取数候选已落盘、未提交**：新增 `lib/api/device_scope.dart`
> + `lib/services/device_repository.dart` + `MyDevice` / `fetchMyDevices`；首页不再自己遍历 90 个 agent
> 去查旧 `GET /device/bind`（**2026-10-14 订正**：那条接口**是按用户过滤的**，
> 「未按用户过滤 / 跨用户泄露」的说法已撤回；换它的理由是「一个接口代替 90 次请求 + 覆盖目录外设备 + 分页」）；正式包默认**如实说「正在开通中」**，只有 debug + 显式
> `AITOY_LEGACY_DEVICE_COMPAT` 才走过渡路径；403 不再当成登录失效（新增 `errForbidden` 三语）；
> `flutter analyze` 0 问题、`flutter test` **198/198**（175 → 198）；真机仍阻塞（`adb devices` 空）；
> 候选补丁重出 **66,988 B**（`git apply --check -R`=0））
>
> 上一版 2026-10-14 第 3 轮（**地址契约返工后已落盘、未提交**：新增 `lib/config/api_address.dart`
> + 出包门禁 `tool/release_preflight.ps1`（含 Codex 的结构化调用改动，已按 `m00502` 保留、argv 级已验证）；
> 旧 D1 否决并移入 `候选diff_20261014/superseded/`；D2 注释算式修正已应用；
> `flutter analyze` 0 问题、`flutter test` **175/175**；真机仍阻塞（`adb devices` 空）；
> 新增 `云侧契约候选_设备归属_20261014.md`：Q1 `/device/mine` + Q2 设备级历史/记忆归属）
>
> 更早 2026-10-14（App 线接手只读审计：产出审计 / 177 差异表 / 跨侧接口清单 / 候选 diff / 真机阻塞记录；基线 **155/155**）
>
> 更早 2026-10-06（未提交改动收口：机器狗遥控那批已提交入库并推 GitHub；`flutter test` 151/151 全绿）

---

## 🆕 用户 2026-09-30 新增的两条要求（已落地）

| 要求 | 状态 |
|---|---|
| **App 做中英双语** | ✅ 文案表 166 条 × 2 语言；7 个页面全部迁移；设置页可切换；2 个双语测试 |
| **安卓 + 苹果双版本** | ⚠️ **iOS 配置已写好，但本机出不了包**（需要 Mac/Xcode） |

详细见 `CLAUDE.md` 的「中英双语」与「iOS」两节。

> 这两条同时**作废**了文档里原有的【待确认】：`00 §4.5` / `06 §5-4`（界面语言"先只做中文"）
> 与 `06 §5-5`（"先安卓，iOS 排二期"）。

---

## 一句话现状

**对话历史链路已打通**（2026-10-02 真机验证：板子说话 → 云端落库 → App 详情页显示）；
**机器狗 BLE 遥控 App 侧落地**（2026-10-05 实现，**未上硬件**——协议来自 ToyDogUnified 固件文档）；
M0/M1 真机通过；剩余外部依赖：玩偶固件 BLE（配网）、云端 N5 记忆读取接口、机器狗量产绑定与 Gen2（见 `待机器狗配合.md`）。

- `flutter analyze` → `No issues found!`
- `flutter test` → **151/151 通过**（2026-10-06 复核：`All tests passed!`，exit 0）
- 最近提交：`1e54832`（收口前是 `30cf93a`）；**已推 GitHub 私有仓库** `https://github.com/izzyHuCN/xingyou_app`（2026-10-06 推送 `30cf93a..1e54832`）
  （push URL 单独绕过 ghfast 镜像重写 + gh 提供凭据，说明见 `CLAUDE.md`）

---

## 🆕 2026-10-14 · App 线接手：只读审计 + 五项候选（**没改任何源码**）

**本轮定位**：用户交办的是"先接手现状、准备 177 与机器狗汇总"，并明确
**手机未接入 → 走无板准备分支**（不重复安装、不刷新后端、不占主线测试板窗口、不发布未验功能）。
状态真源写在 `App接手现状审计_20261014.md`（不改 `00`~`06` 历史资料）。

**实测基线（本轮跑）**：HEAD `be0f920`、工作树干净；`flutter analyze --no-pub` → 0 问题；
`flutter test --no-pub --reporter compact` → **155/155 全过**。
日志 `C:\AITOY\_tmp\app_baseline_20261014\baseline.txt`。
⚠️ 注意：155 而不是本文旧版写的 151 —— `be0f920` 新增了 3 条无板用例并调整了计数。

**产出物**

| 文件 | 一句话 |
|---|---|
| `App接手现状审计_20261014.md` | 现状真源：仓库/工具链/28 型号 90 agent 引用/能力矩阵/阻塞项 |
| `177套差异表_20261014.md` + `.csv` | 59 角色 × 3 语 = 177 逐条（三层口径：59 角色 / 30 SKU / 177 & 90 引用） |
| `跨侧接口清单_20261014.md` | App↔云 22 条矩阵 + 隔离缺口 + 契约候选 Q1–Q8；App↔狗 BLE 命令表 + 三项候选设计 |
| `候选diff_20261014\README.md` + `D1D2-app-candidates-v2.patch` | 首版只有 D1 云地址占位符、D2 注释算式；**当时是隔离副本验证（analyze 0、test 155/155）、未落到工作树** —— 第 3–4 轮改成 **D1′ + D2 + D7** 并已落到工作树（见上一节） |
| `真机走查记录_20261014.md` | 无设备阻塞记录 + 手机一到就照做的清单（含每条命令与判定） |

**当前最重要的一件事**：**「我的设备」还没有一个统一的正式云接口**。
⚠️ **2026-10-14 订正**：本节早先写成「没有按用户过滤的云接口」，**不成立、已撤回** ——
现役 `GET /device/bind/{agentId}` 是**按当前用户过滤**的（`DeviceController.java:100-102`）；
缺 `/device/mine` 的真实后果是**90 次遍历 + 目录外设备看不见 + 没有分页**，不是隐私泄露。
App 现在靠"26 玩偶型号 × 3 语 = 78，加 4 个双 SKU 型号各 +3 = **90 次** `GET /device/bind/{agentId}` 遍历去重"
顶着（`lib/pages/my_products_page.dart:111`）—— 跑得通，但**量产前必须换**云侧 `/device/mine`。
同一个缺口还导致"同一 agent 下多用户设备互相可见"（详见接口清单 §1.2）。

**下一步（等用户拍板/等外部条件）**

1. ~~**等批准**再落 D1/D2（应用命令见 `候选diff_20261014\README.md` §3）。~~
   → **第 3–4 轮已落工作树**：D1 被用户否决、改为 D1′（构建配置 + 出包门禁），并新增 D7（设备级取数）。
2. **等手机**：按 `真机走查记录_20261014.md` §3 顺序跑（登录 → 我的设备 → 历史 → 记忆 → 三语 → 遥控），
   采到的现象回填该文件 §5，跨侧问题分流进 `待云端配合.md` / `待机器狗配合.md`。
3. **等主线三语全通过**再统一更新产品数据（`products.json`）与发布；在此之前**不动**产品数据、
   不扩大 release 明文白名单、不给删除对话/记忆开关/解绑做 UI（上游没有，做了就是假成功）。
4. **等云侧**建 `ag_dog_*`：狗的对话/记忆页才有地基；狗的遥控**永远走 BLE**，与云解耦。

---

## 🆕 2026-10-14 · 第 3–4 轮：地址契约返工 + 设备级取数候选（**已落工作树，未提交**）

**第 3 轮（`m00335` / `m00502`）—— 云地址**

- 旧 D1（把占位符换成路 B 明文地址）**被否决**：不接受「release 故意连不上 HTTP」当完成结果。
- **D1′**：新增 `lib/config/api_address.dart`；debug 默认走联调路 B `http://8.138.210.26/xiaozhi`；
  **正式云地址只由构建配置提供**（`--dart-define=AITOY_API_BASE_URL=https://<正式域名>/xiaozhi`）；
  release 缺地址 → 空串 + **不回落** + `requireResolved()` 明确抛错 + `tool/release_preflight.ps1` 门禁拦下。
  自定义地址优先与本地 Docker 入口**保留**；release 明文白名单**未扩大**。
- Codex 把出包脚本的 `Invoke-Expression $buildCmd` 改成结构化调用
  （`& $Flutter build apk --release "--dart-define=…"`），**按用户要求保留、不还原**；
  已用 `-Flutter` 桩做 argv 级验证（**零 release 包**）。

**第 4 轮（`m00572` §1–§4）—— 设备级取数（D7）**

- 首页**不再**自己遍历 90 个 agent 去查旧 `GET /device/bind/{agentId}`（订正见上：这条接口是按用户过滤的）：
  新增 `lib/services/device_repository.dart`（唯一取数出口）+ `lib/api/device_scope.dart`（回落口径纯函数），
  改走 Q1 `GET /device/mine`。
- **正式包默认如实说「正在开通中」**（`notProvisioned`）；只有 **debug + 显式**
  `--dart-define=AITOY_LEGACY_DEVICE_COMPAT=1` 才走过渡路径，且**只有 404/501 才回落** ——
  断网 / 5xx / 401 / 403 **永不回落**。
- `MyDevice.online` 是**三态**（无证据 → `null`，不填 false）；`agentId` 可为 `null`
  （狗还没有 AI 也不许从列表消失）；未知商品 `model == null` 也照样返回并画通用卡片；
  **401 与 403 分开**（403 不清 token，新增 `errForbidden` 三语文案）。
- 证据：`flutter analyze` 0 问题、`flutter test` **198/198**（155 → 175 → 198）；
  首跑 9 条失败与根因**如实留档未删**（`C:\AITOY\_tmp\app_mine_verify_20261014\verify.txt`），
  修复后 `…\verify2.txt` 全过。
- 候选补丁重出 **66,988 B**（`git apply --check -R`=0）；
  契约与验收见 `云侧契约候选_设备归属_20261014.md` §8。

**手机**：`adb devices -l` **仍为空**（多次复核）→ 真机走查继续阻塞，清单见 `真机走查记录_20261014.md`。
**未做**：没有 commit / push / release；没改云 DB、没切 `63:d4` 绑定、没扩 177 并发查 bind、没碰 `products.json`。

---

## ✅ 2026-10-06 · 未提交改动收口（入库 + 推送 + 文档同步）

**背景**：机器狗遥控那批改动（`remote_page.dart` +658 / `robot_dog_service.dart` +741 / 三语 i18n /
狗产品数据 26→28 型号 / 两张狗产品图 / 新增 `robot_dog_service_test.dart`）在工作区放了约一天没提交，
`git status` = 18 改 + 3 新增（最后写入时间 2026-10-05 12:18~12:56）。本次**原样入库，没改任何代码逻辑**。

| 做了什么 | 证据 |
|---|---|
| 代码入库 | `48209df`：21 个文件，+2490 −246 |
| 文档同步入库 | `1e54832`：`README.md`（状态块 / 11 页清单 / §6 骨架期取舍订正）+ `pubspec.yaml`（26→28 型号） |
| 推私有库 | `git push origin master` → `30cf93a..1e54832`，exit 0；`@{u}...HEAD` = `0 0` |
| 验证 | `flutter test` → `All tests passed!`（**+151**，exit 0）；`git status --porcelain` = 0 行 |

**仍未验证 / 未做**：机器狗遥控的真机联调（协议对齐的是 `ToyDogUnified` 固件文档，未见真机）；
iOS 出包仍需 Mac；上架三件套（应用图标与启动图美术稿、隐私政策/用户协议法务定稿、生成式 AI 备案）未动。

---

## 🎉 2026-10-02 · 对话历史端到端打通（真机联调）

**结果**：elf 板（圣诞精灵，MAC `d0:cf:13:31:64:4c`）与用户的真实对话，
在 App「圣诞精灵·悬挂款」详情页完整显示（用户/助手左右分侧、按天分组、时间戳）✅

**这轮改了什么**（都在 `flutter_app`，待提交）：

| 改动 | 说明 |
|---|---|
| **对话历史接口换路** | 02 里写的 D1 `/agent/chat-history` **在上游原版不存在**（10053）→ 改走 **B4（sessions）+ B5（明细）**，`api_client.fetchAgentChatHistory` 拍平成单页时间线 |
| `ChatMessage` 解析增强 | 上游用 **`chatType` 数字**（1/2）而非 role 字符串；时间格式是 **`"2026-10-02 17:13:46"`**（空格，`DateTime.parse` 吃不了）——两处都做了容错 |
| 详情页 mac 脱钩 | `_ready` 只要求 agentId；未配网手机也能看历史（B4/B5 按 agentId 查） |
| 分页停用 | 「加载更早」按钮暂不出（B4+B5 一次拉齐）；会话多了改两级 UI（代码注释已写） |

**云端侧做了什么**（用户授权，本地 docker；细节见 `待云端配合.md` 顶部）：
1. `ag_elf_r06_zh` 开 `mem_local_short` + `chat_history_conf=1`（对话开始落库）
2. elf 板 `ai_device.agent_id` 从 `ag_elf_zh`（基础款，商品目录没有）对齐到 `ag_elf_r06_zh`（悬挂款）
3. 迁移已产生的 10 条对话数据；elf 板 `user_id` 绑到 IzzyHu
4. 记忆总结机制确认（会话结束时压缩、存回云端、下次注入）——**实际总结待板子会话结束后查库验证**

**踩坑记录（真机自动化操作，下次直接看这里）**：
- **vivo 的 `screencap` 诡异**：键盘「稳定显示」时可以截图，但键盘弹出/收起**动画期间**必失败（0 字节）；
  连续失败后**重启 App**（force-stop + am start）可恢复
- **不要用 `keyevent 4` 收键盘**：键盘没弹时它会触发页面返回甚至退出 App（踩了两次）；
  键盘确定开着时才安全
- **adb 自动化登录**：验证码图我（AI）可以直接读取识别；但软键盘布局多变，
  **最终改用「用户手动登录」最省事**——自动化登录花的时间远超让用户点 30 秒
- `input text '!'` 这类符号要**单引号包住**传给设备 shell

**下一步（联调后续）**：
1. 板子静置/断电后 → 查 `ai_agent.summary_memory` 验证记忆总结（App 读它要等 N5 接口）
2. 其余三块板（santa/bear/cookie）的 agent 与商品目录对齐（同一口径问题）
3. App 绑定步骤接 `POST /device/bind/{agentId}/{deviceCode}`（设备码流程）

### 当日追加（18:30）

- **「对话不是实时更新」**（用户反馈）→ **已修**：详情页 10 秒轮询 + 底部自动滚
  （提交 `5afa8d9`，已推送；日志可见 App 每 10s 拉一次数据 = 轮询在跑）
- **四块板全部对齐 + 开配置**：santa 板从基础款 `ag_santa_zh` 对齐到目录的 `ag_santa_r05_zh`（人设逐字一致）；
  cookie/bear 本就和目录对上、只开了配置。四块的 `mem_local_short + chat_history_conf=1` 全就绪
- **记忆总结失败根因**：总结专用 LLM（智谱 GLM）的 key 是占位符「你的api_key」→
  已把 `mem_local_short.llm` 改为 `LLM_DeepSeekLLM` + 清 `model:data:*` 缓存；
  **待用户再聊一轮验证**（总结在会话结束时触发）
- 手动触发总结的内部接口需要「服务器密钥」——**没有去翻容器里的密钥**（安全策略拦得对），
  验证走「用户聊天 → 自动触发」的自然路径

### 当日追加·二（19:00）—— **记忆链路也全通了**

- **记忆 Tab 改读 B3 的 `summaryMemory`**（N5 上游不存在）——提交 `adcfde6` 已推送、真机已装
- 记忆总结失败的**真正根因**（连挖四层）：①`mem_local_short` 指向的 GLM key 是占位 →
  ②Java 的总结其实用「系统默认 LLM」= GLM → ③切默认到 DeepSeek 后仍「服务不可用」→
  ④**反编译 jar 定位 `isAvailable()`：Java 读 `base_url`，配置里存的是 `url`** → 补字段后**成功**
- **实测证据**：DeepSeek 生成的总结「用户喜欢系围裙进厨房，会戴厨师帽。用户喜欢被抱起来时晃着两只脚。」
  + 会话标题「厨房围裙与厨师帽的对话」；**App「记忆」Tab 已显示该记忆**（截图确认）
- 四块板：cookie/elf 已实测落库（elf 43+ 条）；santa/bear 待各自聊一轮即通

### 当日追加·三（10-03 上午）—— **「我的设备」+ 首页改版**

**四块板全部对齐完成**（santa/泰迪/饼干依次验证：agent 未被烧录重置、配置开启、账号绑定 ✅）。

**「我的设备」接上真实数据**（提交 `483d05d`）：用户反馈"已绑定设备在首页看不到" —— 首页原本
是空态引导（当时云端没有按用户查设备的接口）。现用「遍历目录 26 个型号逐个查
`/device/bind/{agentId}`」的**临时方案**拼出列表（真机显示四台设备卡 ✅）。
⚠️ 量产前需云端提供统一的正式「我的设备」接口（`/device/mine`）。⚠️ **2026-10-14 订正**：括号里
「bind 接口不按用户过滤，有隐私问题」**不成立、已撤回**（现役代码按 `user.getId()` 过滤；
`/device/mine` 的理由是「一个接口 + 覆盖目录外设备 + 分页」）。
顺手修了 `Device.fromJson` 的 mac 字段兼容（实测返回 `macAddress`，此前只认 `mac`）。

**首页改版**（提交 `60560aa`，用户要求）：
- 产品目录折叠：26 个型号 → 两条**产品线卡**（图标 + 型号数）→ 点进**产品线页**看列表
- 新增**商品信息页**（介绍 desc / 规格 / 价格 / 1688 采购入口）——产品目录看「产品本身」，
  对话/记忆从「我的设备」进（两个入口分离）
- `Model` 新增 `price`/`buyUrl` 字段：**等用户提供**（网店注册后给资料）；现在
  价格显示「价格面议」、购买按钮**禁用** +「店铺筹备中」
- 测试数：**121/121**（M1 判据 4 口径更新：逐项核对 26 型号挪到产品线页）

### 当日追加·四（10-03 下午）—— **三语（中英西）+ 正式签名与 release 包**

用户三个问题全处理：
1. **「切英文还有中文」**：根因 = **产品数据**（型号名/线名/简介/分类）只有中文一份
   （界面文案层早已双语）→ **数据三语化**：en/es 产品名取自**云端官方 agent_name**
   （「Santa Claus · Standing」/「Papá Noel · De Pie」——做西语人设时就有，**非机器翻译**）；
   26 段简介与分类为人工翻译。显示处全改走 `nameFor/descFor/categoryFor`（缺语言自动退中文）。
2. **西班牙语**：`lib/l10n/app_es.arb` 全量 225 条（key 与 zh/en 完全对齐）+ 设置页加 Español。
   ⚠️ es 界面文案是 AI 翻译初稿，**建议找西语母语者复核**。
3. **上架来不及 → APK 直发**：
   - **正式签名就绪**：keystore 已生成（`android/app/xingyou-release.jks` + `key.properties`，
     都不进 git）——⚠️ **密码备份在 `C:\Users\26922\.aitoy-secrets\android-keystore-password.txt`
     （2026-10-06 批次 0 从 `C:\AITOY\_tmp\keystore密码.txt` 迁出工作区，旧路径作废；该目录另有
     `README.md` 说明）。务必另存到密码管理器：丢了没法给已安装的用户升级**！
   - release 构建通过 → `C:\AITOY\_dist\xingyou-app-v0.1.0-release-20261003.apk`（仓库外）
   - ⚠️ **发给客户的前置 = 服务器公网 + HTTPS**（release 包不带明文豁免——这是正确的安全姿态，
     别为了"让 release 连上调试服务器"把豁免加进 release）；**内网测试继续用 debug 包**
   - **iOS**：不能像 APK 一样裸装；最接近的替代是 **TestFlight**（需 $99/年 Apple 开发者账号，
     不用上架正式审核）；企业签名不推荐（封号风险）
   - 上架合规长周期项：**生成式 AI 备案**（1~3 个月，建议尽早启动评估）；ICP 备案（办理中）

**待用户提供的数据**：①每个型号的**价格**（成本表里硬件/售价栏为空——UI 已就位显示「价格面议」）
②**1688 店铺链接**（注册后给——购买按钮已就位呈「店铺筹备中」禁用态）。

---

## 🐕 2026-10-05 · 机器狗 BLE 遥控落地（App 侧完成，**未上硬件**）

**背景**：机器狗固件工程交付到 `C:\AITOY\app\robotdog\ToyDogUnified_ESP32S3\ToyDogUnified\`
（ESP32-S3 / Arduino；当前为**一代测试芯片**：纯本地动作控制、无云端 AI）。
用户拍板：①**先不测、只整合**（不对测试板真机联调）；②范围 = 遥控落地 + Gen2（云端对话+记忆）预留；
③三份资料后续提供（厂内遥控器协议/按键表、二代芯片接口规划、一二代设计图）。

**改了什么**（全在 `flutter_app`，**尚未提交**）：

| 模块 | 改动 |
|---|---|
| `lib/services/robot_dog_service.dart`（重写） | `RobotDogProtocol`（NUS UUID / 单字节命令表 / 相位表）+ `tryParseRobotDogPhase` + `RobotDogPacing` + `BleRobotDogLink` 真实现（FlutterBluePlus 扫描/连接/订阅/下发/掉线/快速重连）；删除旧的 `UnavailableRobotDogLink` |
| `lib/pages/remote_page.dart`（重写） | 状态矩阵（蓝牙不可用/未连接/连接中/已连接）、扫描选择（同名板显示尾号）、相位徽章、16 个按键（四向+停+9 动作+刹车/释放）、失败 SnackBar；**OTA_MODE 不禁用运动键** |
| 入口 | 首页狗线卡可点 → 产品线页「遥控机器狗」入口卡 → 遥控页（`my_products_page` / `product_line_page`） |
| `lib/main.dart` | 默认实现换 `BleRobotDogLink`；`bootstrapApp` 加 `robotDog` 测试注入参数；`/product-detail` 路由透传 `agentId`（Gen2 预留，玩偶侧行为不变） |
| i18n | 三份 ARB 新增 34 键（扫描/相位/新动作/蓝牙引导）+ 改 3 键；`gen-l10n` 已生成（`l10n_untranslated.json` 为空） |
| 测试 | `remote_page_test` 重写（8→18 用例）；新增 `robot_dog_service_test`（17 用例）；`app_test` 加机器狗入口链路用例 —— **151/151 全绿** |

**三个关键设计决定**（都写了代码注释 + 单测锁定）：
1. **`OTA_MODE` ≠「升级中」**：固件空闲 3 秒自动进入（开升级窗口），运动命令照收
   （先关窗口再执行，`ActionManager.h` 核对）→ 若在 UI 禁用，遥控会在狗空闲时"莫名不可用"。
2. **通知是 200ms 心跳**（不是变化推送）→ 链路层做相位去重后推流。
3. **页面 initState 不调插件**（只在用户点击路径上调）→ 路由遍历/入口测试可安全走遥控页。

**验证**：`flutter analyze` 0 问题；`flutter test` 151/151 绿。**真机未测**（用户决定本轮只整合）；
真机手测清单已写入 `待机器狗配合.md`（烧一代固件 → 吊起 → 连接 → 动作/打断/相位全流程）。

**下一步**：①用户三份资料到货后核对协议常量（改动收在 `RobotDogProtocol` 一处）；
②真机联调（硬件就绪后按手测清单）；③Gen2 硬件到位后接云端对话/记忆（复用玩偶同款 B4/B5/B3）。

### 当日追加·二（资料解析 + 产品列表上线，10-05 晚）

- 用户资料（原 `D:\robotdog_aiuse`）已归档 `robotdog\硬件资料_2026-10-05\`；
  `.epro2` 实为 ZIP + 可读文本的 EDA 工程，直接解析出元件表——
  **2代遥控板**：ESP32-S3-WROOM-1U + INMP441 + 11 键 + WS2812（**无喇叭 → 只关键词，无 AI**）；
  **3代 AI 机芯**：ESP32-S3 + ES8311 + NS4150 + 麦克风 + BMI270 + 电池管理 + USB-C
  （**完整语音链路 → 云端对话/记忆有 AI**）。⇒ **AI 只做 3 代**（"读图误判 C5"已修正）。
- **产品列表上线**：products.json（两份副本同步）dog 线新增 2 款型号 `dog-r2`（星优2代 · 遥控
  机械狗）/ `dog-r3`（星优3代 · AI 机械狗）+ 两张占位图（两份 assets 副本同步）；
  首页狗卡「敬请期待」→「2 个型号」；测试适配后 **151/151 全绿**。
- **真机验证（vivo，debug 包已更新安装 + reverse 重建）**：首页「28 个型号」✓ → 狗线页
  （遥控入口卡 + 2 型号卡）✓ → 遥控页（搜索机器狗 UI）✓（截图为证）。
- 无线协议排查：不在 robotdog 代码里；ESP-NOW 因"需 WiFi 常开 vs ADC2"被否；
  怎么查见 `待机器狗配合.md`。

---

## 怎么跑起来

```bash
cd C:/AITOY/app/flutter_app
flutter pub get
flutter analyze          # 期望：No issues found!
flutter test             # 期望：116/116
```

真机（本仓库开发时用的机器）：

```bash
adb devices -l                                   # 确认手机在（vivo NEX A / Android 10）
adb -s <serial> reverse tcp:8002 tcp:8002        # ★ 关键：让手机的 127.0.0.1:8002 通到电脑
flutter run -d <serial>
```

> **为什么用 `adb reverse` + `127.0.0.1` 而不是局域网 IP**：
> 本机 IP 会变（`02_接口清单.md §3.1` 记录过 `.103 → .104`），一变就登录不上。
> `adb reverse` 绕开了这个问题，且 `network_security_config.xml` 已经放行了 `127.0.0.1`。
>
> ⚠️ `adb reverse` 在**每次重新插拔手机后都会丢**，重新插上要再执行一次。

**环境已装好**（User 级环境变量也已配）：Flutter 3.47.5 在 `C:\flutter`，
Android SDK 在 `C:\Android\Sdk`（含 NDK 28.2.13676358），详见 `CLAUDE.md`。

---

## 已完成

### M0 · 脚手架 ✅（含真机验证）

判据全部达标；**7 个页面已在真机（vivo NEX A）逐页截图确认**。
截图在 `C:\AITOY\_tmp\flutter_setup\shots\`（在仓库外，不进版本库）。

> M0 抓到并修掉一个**真机首启必白屏**的 bug：`MultiProvider(providers: const [])`
> —— provider 6.x 断言 providers 非空。`analyze` 与当时的测试都查不出来。

### M1 · 登录 + 产品列表 ✅（代码 + 真机 8/8）

已实现：登录页、首页（2 条产品线 / 26 个型号）、设置页（服务器地址切换 + 测试连接 +
退出登录）、token 落 secure storage、冷启动无感进入、错误翻译成人话。

新增模块：`lib/routes.dart`（路由名唯一真源）、`lib/services/catalog.dart`、
`lib/state/auth_state.dart`。

**没做的一项，别以为是漏了**：首页的「云端绑定状态」没接 —— 它要用的
`GET /device/status?mac=`（N1）**云端还没实现**（`02 §2`）。按既定策略做成
空态引导，**没有假装显示在线状态**。见 `待云端配合.md`。

---

## 真机联调结果（2026-09-30，vivo NEX A / Android 10）

| # | 验什么 | 结果 |
|---|---|---|
| 1 | 首次启动落在**登录页** | ✅ 整屏表单：logo + 账号 + 密码 + 大按钮 |
| 2 | **登录联通** | ✅ 后端日志：`pub-config` → `login 200` → `user/info 200` |
| 3 | 首页内容 | ✅ 「还没有产品」+ 大按钮 + **26 个型号卡片（真实产品图）** |
| 4 | **冷启动仍登录态** | ✅ 杀进程重开直接进首页，后端无新登录请求 |
| 5 | 设置页「测试连接」 | ✅ 显示「已连接 http://127.0.0.1:8002/xiaozhi」 |
| 6 | 服务器地址切换 | ✅ 对话框可开、地址可编辑、有取消/保存 |
| 7 | 退出登录 | ✅ 二次确认 → 回登录页；验证码换新、账号仍预填；无崩溃 |
| 8 | 退出后再冷启动 | ✅ 杀进程重开停在登录页；后端无新登录请求（token 确实清了） |

> **M1 真机联调 8/8 全部通过**（2026-09-30，vivo NEX A / Android 10）。

### 联调中踩到并已解决的四件事（都写进代码注释了）

1. **登录必须 SM2 加密** —— `02` 的 curl 是明文，照抄必失败。详见 `待云端配合.md`。
2. **图形验证码强制** —— `pub-config` 里查不到开关，但服务端校验（`code 10067`）。
3. **`adb reverse` 每次 `flutter run` 都会丢** —— 表现为"连不上服务器"。
   真机联调时**每跑完一次 `flutter run` 都要重建一次映射**。
4. **设置页「切换服务器地址」崩溃** —— 在 `showDialog` 返回后立刻 `dispose()`
   了对话框里的 `TextEditingController`，而退场动画还没跑完 → 红屏
   （`A TextEditingController was used after being disposed` 连带 `_dependents.isEmpty`）。
   已改为由对话框自己的 State 持有 controller，并加了回归测试。

### 下一步（手机接上后）

只差**判据 7 复验 + 判据 8**：
重新 `flutter run` → 记得重建 `adb reverse` → 设置页点「退出登录」→ 二次确认 → 应回登录页；
再冷启动一次 → 应停在登录页（证明 token 真的清了）。

---

## M2 · 蓝牙配网 + 绑定 ⏳（App 侧已做完能做的）

**App 侧三块已完成，82 个测试全绿**（`flutter analyze` 零问题）：

| 块 | 内容 | 测试 | 提交 |
|---|---|---|---|
| BluFi 帧编解码 | 帧组装/解析、分片与重组、`fc` 的 5 个位 | 15 | `227c498` |
| 配网向导 | 4 步流程 + 12 种失败态 + 手输设备码兜底 | 10 | `c8507fc` / `d3430ac` |
| 接 `flutter_blue_plus` | 扫描/连接/订阅/写/分片管线 + Android 蓝牙权限 | 复用既有 | `c82277c` |

**真机已验证**：向导第①步渲染、点「开始搜索」→ 权限流程不崩 → 先"正在找玩偶…"
→ 10 秒后"还没找到玩偶"+ 三条自查 + 两个出口。**扫不到设备是预期的**（固件还没有 BLE 广播）。

### ⛔ 刻意没做：BluFi 安全层（DH + AES-128-CFB + MD5）

固件明确「协商完成前不得接受 CUSTOM_DATA」，所以它是必须的；但它约 **400~600 行加密代码**，
而**协议时序只有对着真固件才能验证**。现在写完，真机联调时"不知道错在哪"会比"还没写"更难查。
App 侧的做法：`writeWifiCredentials` 在未协商时**直接抛错说明原因**，不静默失败。
等固件 BLE 就绪后按 `03 §9` 的 P0 阶段一次做完。

### M2 剩下的两个外部前置

| 依赖 | 状态 | 详见 |
|---|---|---|
| 固件加 BLE 广播 | ⛔ 未做（`sdkconfig` 里 BT 是关的） | `待固件配合.md` |
| 云端 N1 / N2 / N3 接口（绑定用） | ⛔ 未做 | `待云端配合.md` |

---

## M3 + M4 · 产品详情（对话历史 + 记忆）⏳ 页面完成（2026-09-30）

产品详情页两 Tab（对话按天分组 + 记忆人话列表 + 「允许它记住对话」开关本地回显）+
`ChatCache`（每设备最近 50 条本地缓存，离线可看）+ 下拉刷新 + 滚动加载更早。
**真数据等云端开 `chat_history_conf`**（红线 1）；接口 404 时严格区分「正在开通中」与「还没聊过」。

## M5 · 设置 / 关于 / 帮助 ⏳ 大部完成（2026-09-30）

已落地：设置页（服务器地址 / 测试连接 / 账号 / 退出 / 界面语言 / 关于 / 帮助）、
关于页（logo + 版本 + slogan + 法律文本 + 生成式 AI 说明 + 公司信息 6 行）、
帮助页（10 组常见问题）、法律文本页（隐私政策 / 用户协议共用）。

- **法律正文是初稿**（基于代码实际行为 + 公司文档事实拟定，只承诺当前真实可用的渠道）：
  上线前**必须法务定稿**，定稿只改 ARB 的 `legalPrivacyBody` / `legalTermsBody`。
- 配网「没搜到」已接入「看帮助」出口（01 §2.3）。
- **剩余**：设置页「设备」分组（重命名 / 重新配网 / 解绑 → 依赖云端 N1/N2/N3）与
  「隐私」分组（记忆开关 / 清空数据 → 依赖云端接口）—— 都不是 App 侧能单独完成的。
- **遥控器**（M5 后）：按红线 3 只做壳，协议收在 `RobotDogLink` 接口后。

## 错误文案 i18n 收口（2026-09-30）

错误→人话的映射原本散落三处（`api_client` / `auth_state` / `checkConnection`）且是硬编码中文，
英文界面全漏。现已收口到 **`lib/l10n/l10n_error_text.dart`**（`fromApiError` / `fromLoginError`），
api / state 层只持有原始 `ApiException`；旧的 `friendlyMessage` 已删除。
新增错误展示时**不要在页面里另写一份 switch**。

### 真机联调备忘（踩了很多次，务必看）

1. **本机两个 USB 口里有一个是走内部 Hub 的** —— 插手机上必报
   `设备描述符请求失败`（实例 ID 里带 `5&2823F16C&0&N`）。
   **要用那个直连根集线器的口**（实例 ID 形如 `USB\VID_2D95&PID_6013\C7AF3495`，无 Hub 段）。
2. **`adb reverse` 每次 `flutter run`（重装 APK）都会丢** —— 丢了的表现是 App 报「连不上服务器」。
3. **vivo 每次拔插都会把 USB 用途复位成"仅充电"** → 电脑侧连设备都看不到。
   下拉通知栏改成「**管理文件**」。
4. 通过 ADB 装 App 会弹 vivo 的**安装确认框**，要手动勾选「已了解应用的风险检测结果」再点「继续安装」。
5. 测试机是 **Android 10** → 扫描走 `ACCESS_FINE_LOCATION` 那条路，**系统定位服务要开着**。
6. **vivo 软键盘弹出时 `screencap` 会失败**（0 字节/坏 PNG）；**`adb kill-server` 会清掉 `adb reverse` 映射**
   （2026-09-30 踩到，之后 App 报「连不上服务器」先查这个）。
   键盘开着时 `input keyevent 4` 只收键盘（安全）；键盘没开时按 4 会触发返回甚至退出 App —— 别盲按。

---

## 三条 Flutter 陷阱（调试期踩过，都挂死过测试或白屏过）

1. **`MultiProvider` 的 `providers` 不能为空列表**（provider 6.x 断言 `children.isNotEmpty`）
   → **真机白屏**。而且 `analyze` 与「直接构造 `XingyouApp`」的测试都发现不了。
2. **`testWidgets` 跑在 FakeAsync 时区**：平台通道（shared_preferences /
   flutter_secure_storage）与**真实资产 I/O 都不会完成**，`await` 会永久挂死，
   连 `Future.timeout` 的定时器都不触发。测试里要用 `tester.runAsync()` 或注入内存实现。
3. **`pumpAndSettle` 遇到无限动画（转圈）会超时**：所以首页渲染路径上不放
   `CircularProgressIndicator`（产品目录改在启动时预载，顺带让首页离线秒开）。

---

## 已知的"看着像问题、其实不是"的东西

| 现象 | 真相 |
|---|---|
| `flutter doctor` 报 `[!] Flutter: Upstream repository ... is not a standard remote` | 你**全局 git 配置**里的 `insteadOf` 镜像重写造成的，SDK 里存的其实是官方地址。Flutter 官方说可忽略 |
| `flutter_app/assets`、`data` 不是文档说的"目录联接" | 实际是**副本**（`fsutil` 实测）。两侧内容一致，但**改一边不会同步另一边** |
| `03` 里写的 `AIToy-133164` 和代码算出的 `31644C` 对不上 | **文档的规则对、例子错**（§5.2 与 §7.1 V1 各错一次）。App 已改成"以广播名为准"，不会显示错 |
| 测试里 `find.text('AI 机器狗')` 找不到 | 默认视口 800×600 下 ListView **懒加载**，屏幕外的没被构建。测试里把视口调高了 |

---

## 仓库内的文件指引

| 文件 | 作用 |
|---|---|
| `CLAUDE.md` | 架构约定、环境、坑（**新会话自动加载**） |
| `待云端配合.md` | 要云端做的事（接口 / 开关 / 上线卡口） |
| `待固件配合.md` | 要固件做的事（BLE / 失败回执 / 两次测量） |
| `本文件` | 状态与下一步 |
| `00`~`06_*.md` | 原始需求与设计（**不要改**，发现不一致就写进上面两份配合清单） |
