# 03 · 固件改动：BLE 配网

> **目标（一句话）**：**App 打开就能在蓝牙列表里看到玩偶，点一下、填 WiFi 密码，配网完成**。
> 现状是"**必须手动连一个 `Xiaozhi-XXXX` 热点、再开浏览器进 192.168.4.1 填表单**"——
> 普通用户做不到，且 App 完全插不上手。
>
> **本文档所有"现状"结论都来自实机固件源码**（路径 + 行号可核）。
> 涉及**尚未实测**的（如取舍后的体积、共存表现）一律标 `⚠️ 待实测`，不编数字。

---

## 0. 现状盘点（为什么 App 现在配不了网）

| 项 | 现状 | 结论 |
|---|---|---|
| **唯一实装配网方式** | **SoftAP 网页配网**。入口 `main\boards\common\wifi_board.cc:35` `EnterWifiConfigMode()` → `:41` `SetSsidPrefix("Xiaozhi")` → `WifiConfigurationAp::Start()` | App 无法参与 |
| 热点 SSID | `Xiaozhi-XXXX`（`managed_components\78__esp-wifi-connect\wifi_configuration_ap.cc:119`，`%s-%02X%02X` = **MAC 后 2 字节**） | 只有 65536 种，**重名严重** |
| 配网页 | `http://192.168.4.1`（同文件 `:124-126`） | 需要用户手输 IP |
| **BLE** | **没有**。`sdkconfig:833` = `# CONFIG_BT_ENABLED is not set`；且整个 `# Bluetooth` 配置段是**空的**；全库 grep `blufi\|esp_ble\|nimble` **无命中** | 从零加 |
| 二维码 | 无 | — |
| mDNS | 无 | — |
| 声波配网 | **有代码**（`main\boards\common\afsk_demod.cc`），但 `sdkconfig:663` `# CONFIG_USE_ACOUSTIC_WIFI_PROVISIONING is not set` | 未启用，本次不动它 |
| 设备身份 | `Device-Id` = **MAC**（`main\ota.cc:58`）；`Client-Id` = **NVS 首次开机随机 UUIDv4**（`main\ota.cc:59` + `main\boards\common\board.cc:17-22`） | App **无法预知** `Client-Id` → 详见 §6.5 |
| OTA 地址 | **编译期写死**：`sdkconfig.console:605` / `sdkconfig.console-en:605` = `http://192.168.0.104:8002/xiaozhi/ota/` | 局域网 IP，量产必须换成域名 |

**一个必须知道的坑（改 BLE 前先看）**

`main\boards\common\wifi_board.cc:67-71` 在配网分支末尾是**死循环**：

```cpp
// Wait forever until reset after configuration
while (true) {
    vTaskDelay(pdMS_TO_TICKS(10000));
}
```

⇒ **配网页/BLE 必须跑在自己的 task 里**。谁要是在这个函数里"顺手 while 循环收 BLE 事件"，
就会把 `Application` 主流程彻底卡死（音频、唤醒词全废）。
BLE 事件回调是**独立 task**（Bluedroid 的 BTC task），天然满足这个要求——但**别把启动逻辑写成阻塞**。

---

## 1. 要新增什么（5 项）

| # | 新增内容 | 作用 |
|---|---|---|
| **A** | **BLE 广播**：广播名带**设备短码**，厂商自定义数据带**完整 MAC** | App 扫到就知道"这是哪台娃娃"，**不用连上就能拿到 MAC**，可直接去云端查绑定状态 |
| **B** | **Blufi 式协商与加密**：DH 密钥协商 + AES-128-CFB | WiFi 密码**不明文过空口**（BLE 是被动可嗅探的） |
| **C** | **接收 SSID/密码 → 写 NVS** | 复用现有 `Settings("wifi")` 存储，**断电重启自动连** |
| **D** | **配网成功回报**（+ 失败回报） | App 要知道"成了/没成、为什么没成"；现在 SoftAP 是**黑盒**（用户只能看娃娃反应） |
| **E** | **失败退避与重进配网** | 密码错/路由器换密码/搬家 → 不能卡死，要能重来 |

> **不做**：二维码生成、mDNS、声波配网启用、OTA 地址改造（后者见 `02_接口清单.md` §3.4/§4.1）。

---

## 2. 改哪些文件

| 文件 | 改动 | 说明 |
|---|---|---|
| **新增** `main\ble_prov.cc` / `main\ble_prov.h` | Blufi 实现（约 400~600 行） | 以 `C:\JoPark-AI-toy\ai-plush-toy\firmware\main\blufi_prov.c`（15975 字节）为范本移植，见 §3 |
| **改** `main\CMakeLists.txt` | `SOURCES` 列表加 `"ble_prov.cc"` | 该文件是显式列源文件的写法（不是 glob），**漏加会静默不编译** |
| **改** `main\boards\common\wifi_board.cc` | `EnterWifiConfigMode()`（`:35`）：在 `SetSsidPrefix` 之前**先 `ble_prov_start()`**；配网成功后 `ble_prov_stop()` | 保持 `:67` 的 `while(true)` 不动 |
| **改** `main\boards\common\wifi_board.cc` | `StartNetwork()`（`:73`）：**STA 连不上 N 次**时（现有 `:76`/`:85`/`:113` 三处 `EnterWifiConfigMode()` 调用点）确认都会进 BLE 配网 | 顺便统一入口，避免漏一条路径 |
| **改** `managed_components\78__esp-wifi-connect\wifi_configuration_ap.cc` | SoftAP 前缀 `Xiaozhi` → `AIToy`（与 BLE 名字**同短码体系**，用户看到的是一个品牌）；`GetSsid()`（`:109`）可加长到 MAC 后 3 字节减少重名 | ⚠️ **这是 managed_components（外部组件）**，改它会被组件管理器覆盖，见 §8.2 的处理办法 |
| **改** `sdkconfig`、`sdkconfig.console`、`sdkconfig.console-en` | 打开 BT（见下） | **三个都要改**，否则换个 build 目录重新生成就退化 |
| **改**（可选）`partitions\v2\16m.csv` | **不改**（见 §7.1 的结论） | — |
| **不动** | `main\ota.cc` 的头/身份逻辑 | 除"加设备 token"（另一件事，见 `02_接口清单.md` N7） |

### 2.1 sdkconfig 要打开什么

现在 `sdkconfig:833` 只有一行 `# CONFIG_BT_ENABLED is not set`，BT 段是空的。要开成 **BLE-only + Bluedroid**：

```
CONFIG_BT_ENABLED=y
CONFIG_BT_BLUEDROID_ENABLED=y           # 用 Bluedroid（不是 NimBLE）——BluFi 在 Bluedroid 下最成熟
CONFIG_BT_BLE_ENABLED=y
CONFIG_BT_CLASSIC_ENABLED=n             # ⭐ 关键：经典蓝牙必须关，省 ~100KB+ 与内存
CONFIG_BT_BLE_42_FEATURES_SUPPORTED=y   # 或 50，按 esp_blufi 要求；二选一别全开
CONFIG_BT_GATTS_ENABLE=y
CONFIG_BT_GATT_MAX_SR_PROFILES=8        # 至少留出 BluFi 的 1 个服务
CONFIG_BT_BLUEDROID_MEM_DEBUG=n         # 关调试省 RAM
CONFIG_BT_BLE_SMP_ENABLE=n              # BluFi 自己带 DH+AES，不需要 SMP 配对
```

> ⚠️ **不要**把 `CONFIG_BT_BLE_42_FEATURES_SUPPORTED` 和 `..._50_...` 都开——
> 两个都开会让 GATT 占用翻倍（这是 IDF 的已知坑，BT/BLE 双栈同时支持很吃 RAM）。
>
> ⚠️ **实测提醒**：上面这些 Kconfig 名字随 IDF 版本会变（本工程用 **esp-idf-5.5**）。
> 用 `idf.py menuconfig` → `Component config → Bluetooth` 逐项点，比手抄进 sdkconfig 安全。
> 手改 `sdkconfig` 后如果 `menuconfig` 里看不到，就是名字对不上。

### 2.2 组件依赖：**不需要新增任何组件**

`esp_blufi` 是 IDF **内置**（在 `components/bt` 里，`BLUFI_SERVICE_UUID` 定义于
`esp-idf-5.5\components\bt\common\btc\profile\esp\include\btc_blufi_prf.h:34`）。
所以 `main\idf_component.yml` **不用加 `espressif/esp_blufi`**（没有这个独立组件）。

---

## 3. 参考实现：`C:\JoPark-AI-toy` 的 `blufi_prov.c` 具体做法

这是一份**已经跑通、可直接抄**的实现（IDF v5.2 + Bluedroid + 内置 `esp_blufi`）。
逐条列出关键点（**附源文件行号，可直接对照**）：

### 3.1 初始化顺序（照抄）

```
BT 控制器 init/enable(BLE only) → Bluedroid init/enable
  → 注册 esp_blufi 回调（esp_blufi_register_callbacks）
  → 注册 GAP 回调（esp_blufi_register_gap_event_handler + 自己的）
  → esp_blufi_profile_init()
```

### 3.2 自定义广播名（**必须抄这一段，否则名字被强制改掉**）

文件头注释（`:7-13`）写明了一个关键坑：

> `v5.2 组件内 esp_blufi_adv_start()` 会把广播名**强制设为 `"BLUFI_DEVICE"`**
> （见 `components/bt/common/btc/profile/esp/blufi/bluedroid_host/esp_blufi.c`），
> 为使用自定义广播名，本文件**复制其广播参数配置流程，仅替换设备名**。

做法（对应 `blufi_prov.c` 的 `blufi_adv_start_with_name()`）：

```c
/* 以自定义设备名启动广播（等价 esp_blufi_adv_start()，但不被强制改名为 BLUFI_DEVICE） */
static void blufi_adv_start_with_name(void)
{
    esp_ble_gap_set_device_name(s_device_name);
    esp_ble_gap_config_adv_data(&s_blufi_adv_data);
    /* ESP_GAP_BLE_ADV_DATA_SET_COMPLETE_EVT 由 esp_blufi_gap_event_handler
       处理并启动广播 —— 所以我们只负责把参数丢进去 */
}
```

**广播参数**（`blufi_prov.c` 里 `s_blufi_adv_data`，逐字段抄自组件源码）：

| 字段 | 值 | 说明 |
|---|---|---|
| `include_name` | `true` | 广播包里带设备名 |
| `include_txpower` | `true` | 带发射功率（App 可用于估距离） |
| `min_interval` / `max_interval` | `0x0006` / `0x0010` | 连接间隔（单位 1.25 ms） |
| `service_uuid_len` | `16` | **128 位 UUID**（不是 16 位） |
| `p_service_uuid` | `s_blufi_service_uuid128` | 见 §5.1 |
| `flag` | `0x6` | LE General Discoverable + BR/EDR Not Supported |

### 3.3 广播名格式（`:42`）

```c
static char s_device_name[16];        /* "Jopark-" + 6 位 + NUL = 14 */
```
⇒ **`前缀-` + 6 位短码**，缓冲区 16 字节。我们的版本见 §5.2。

### 3.4 DH 密钥协商 + AES-128-CFB（`:75` 起）

```c
/* ---------------- DH 密钥协商 + AES-128-CFB 安全（移植自 v5.2 blufi_security.c） ---------------- */

/* 协商阶段自定义包类型（与 EspBlufi 手机端协议一致，不得改动） */
#define SEC_TYPE_DH_PARAM_LEN   0x00
#define SEC_TYPE_DH_PARAM_DATA  0x01
#define SEC_TYPE_DH_P           0x02
#define SEC_TYPE_DH_G           0x03
#define SEC_TYPE_DH_PUBLIC      0x04

struct blufi_security {
#define DH_SELF_PUB_KEY_LEN     128
    uint8_t  self_public_key[DH_SELF_PUB_KEY_LEN];
    ...
};
```

**移植清单**（照抄 IDF 示例 `examples/bluetooth/blufi/components/blufi_security.c`）：
- `blufi_dh_negotiate_data_handler()` — 处理手机发来的 DH 参数/P/G/公钥，生成本机密钥对并回发公钥
- `blufi_aes_encrypt()` / `blufi_aes_decrypt()` — AES-128-CFB
- `blufi_crc_checksum()` — 校验和
- 依赖 `mbedtls/aes.h`、`mbedtls/dhm.h`、`mbedtls/md5.h`（IDF 自带，无额外依赖）

**四个回调一次性注册**（`blufi_prov.c` 的 `s_blufi_callbacks`）：

```c
static esp_blufi_callbacks_t s_blufi_callbacks = {
    .event_cb = blufi_event_callback,
    .negotiate_data_handler = blufi_dh_negotiate_data_handler,
    .encrypt_func = blufi_aes_encrypt,
    .decrypt_func = blufi_aes_decrypt,
    .checksum_func = blufi_crc_checksum,
};
```

> ⚠️ **四个函数缺一不可**：只注册 `event_cb` 会让"加密模式"无法协商，
> 手机端（EspBlufi 协议）会停在"正在协商安全模式"。

### 3.5 收到凭据 → 落 NVS → 触发连接（照抄）

```c
case ESP_BLUFI_EVENT_RECV_STA_PASSWD: {
    int len = param->sta_passwd.passwd_len;
    ...
    memcpy(s_sta_config.sta.password, param->sta_passwd.passwd, len);
    esp_wifi_set_config(WIFI_IF_STA, &s_sta_config);

    /* 凭据持久化到 NVS（下次启动 wifi_manager 自动连接），随后触发 WiFi 连接 */
    config_set_str("wifi_ssid", (const char *)s_sta_config.sta.ssid);
    config_set_str("wifi_pass", (const char *)s_sta_config.sta.password);
    esp_wifi_disconnect();   /* 防御：连接中先断开 */
    esp_wifi_connect();
    break;
}
```

**我们这边对应的写法**：本工程已有 `Settings("wifi", true)`（`main\settings.cc`），
**直接复用**，把 `ssid` / `password` 写成与 `SsidManager` 一致的键（`wifi_configuration_ap.cc` 里的
`SsidManager::GetInstance().GetSsidList()` 读的就是它），这样 **BLE 配的网和 SoftAP 配的网走同一份存储**，两种方式互不打架。

> ⭐ **一个关键点**：`ESP_BLUFI_EVENT_RECV_STA_SSID` 与 `_PASSWD` 是**分两帧**到达的（先 SSID 后密码），
> 所以必须用 `s_sta_config` **累积**（`:43` 的注释："BluFi 下发的 STA 配置（累积 BSSID/SSID/密码）"），
> **不能**在收到 SSID 时就写 NVS —— 那份配置里还没有密码。

### 3.6 WiFi 失败退避 + 重进配网（参考 `wifi_manager.c`）

```c
if (!wifi_has_credentials()) {
    return;   /* 无凭据：保持配网态，不发起重连 */
}
s_retry_count++;
if (s_retry_count > WIFI_RETRY_MAX) {          /* 连续失败 5 次 */
    s_retry_count = 0;
    s_backoff_ms = WIFI_BACKOFF_INIT_MS;       /* 复位退避 */
    xEventGroupSetBits(s_wifi_event_group, WIFI_FAIL_BIT);
    blufi_prov_start();                        /* ⭐ 重进配网 */
    ESP_LOGI(TAG, "WIFI PROV MODE");
} else {
    wifi_schedule_reconnect();                 /* 退避延时由 esp_timer 完成，回调立即返回 */
}
```

联网成功时**逐级关蓝牙省电**（`wifi_manager.c:115-125`）：

```c
if (blufi_prov_is_active()) { blufi_prov_stop(); }
if (esp_bluedroid_get_status() == ESP_BLUEDROID_STATUS_ENABLED)   { esp_bluedroid_disable(); }
if (esp_bluedroid_get_status() == ESP_BLUEDROID_STATUS_INITIALIZED) { esp_bluedroid_deinit(); }
if (esp_bt_controller_get_status() == ESP_BT_CONTROLLER_STATUS_ENABLED) { ... }
```

> ⭐ **"逐级判状态防重复关闭"** 这个写法要抄：`disable`/`deinit` 在错误状态下调用会 `ESP_ERROR_CHECK` 崩溃。

### 3.7 别抄的部分（JoPark 明确说"暂不实现"的）

```c
case ESP_BLUFI_EVENT_GET_WIFI_LIST:
    /* 暂不实现扫描上报：手机端"扫描"按钮无响应，后续按需补
     * esp_wifi_scan_start + WIFI_EVENT_SCAN_DONE + esp_blufi_send_wifi_list */
    break;
```

⇒ **"让 App 读 WiFi 列表"这个功能在范本里是缺的**。我们的 App 若要"扫周边 WiFi 让用户点选"，
这一段要**自己补**，或**第一版先不做**（让用户手输 SSID，体验略差但能跑）。**建议第一版不做**，见 §9 阶段划分。

---

## 4. App 侧看到的效果（用户流程）

```
① 用户给娃娃上电（首次开机 / 长按复位）
② 娃娃语音播报"请打开 App 帮我连 WiFi"（复用现有 OGG 提示音体系）
③ 用户打开 App → App 扫 BLE → 列表里出现「AIToy-133164 · 圣诞老人」
④ 点一下 → 建立 GATT 连接 → DH 协商 → AES 加密链路就绪（< 1s）
⑤ App 读设备信息：拿到 MAC = d0:cf:13:31:64:4c
   → 调云端 GET /device/status?mac=d0:cf:13:31:64:4c  ← 见 02_接口清单.md §N1
   → 显示"这台还没绑定"
⑥ App 让用户输 WiFi 密码（SSID 手输或从系统 API 拿）
   → 分两帧发 SSID / PASSWD
⑦ 设备连路由器：App 收到 {"t":"state","s":"connecting"} → {"t":"done","ip":"192.168.0.55"}
⑧ 设备语音"联网成功"（OGG_SUCCESS）→ 停止广播 → 关蓝牙省电
⑨ App 接着走绑定流程（按 MAC 取验证码 → 绑定 agent）← 见 02_接口清单.md §N2/N3
```

---

## 5. 协议约定（**App 侧按这一节实现**）

### 5.1 GATT / 服务 UUID

| 项 | 值 | 来源 |
|---|---|---|
| 服务 UUID（16 位） | **`0xFFFF`** | `esp-idf-5.5\...\btc_blufi_prf.h:34` `#define BLUFI_SERVICE_UUID 0xFFFF` |
| 服务 UUID（128 位，广播里那个） | **`0000FFFF-0000-1000-8000-00805F9B34FB`** | 广播 AD 里按 **LSB-first** 写 16 字节：`FB 34 9B 5F 80 00 00 80 00 10 00 00 FF FF 00 00`（与 JoPark `blufi_prov.c` 的 `s_blufi_service_uuid128` 一致） |
| **手机 → 设备**（写） | **`0xFF01`** = `BLUFI_CHAR_P2E_UUID`（P2E = Phone to ESP） | `btc_blufi_prf.h:47` |
| **设备 → 手机**（通知） | **`0xFF02`** = `BLUFI_CHAR_E2P_UUID`（E2P = ESP to Phone） | `btc_blufi_prf.h:48` |
| CCCD | `0x2902`（`BLUFI_DESCR_E2P_UUID = GATT_UUID_CHAR_CLIENT_CONFIG`） | 订阅 0xFF02 必须写它 |

> ⚠️ **注意 0xFF01/0xFF02 的角色别搞反**：手机**写 0xFF01**，订阅/收 **0xFF02**。
> 搞反的表现是"连上了但发什么都没反应"。

### 5.2 广播名格式

```
AIToy-XXXXXX
  │      └── 设备短码 = MAC 的后 3 字节，大写 hex，6 字符
  └── 品牌前缀（6 字符）

例：MAC d0:cf:13:31:64:4c → 后 3 字节 13 31 64 → 广播名 "AIToy-133164"
```

- 总长 **12 字节** ≤ BLE AD 名限制（31 字节）✅
- 短码取 **3 字节（不是现有 SoftAP 的 2 字节）**：BLE 扫描范围内设备少，但**同厂同批 MAC 连号**，
  2 字节只有 65536 种、同一货架可能撞名；3 字节（16.7M）基本杜绝。
- **同名不以"名字"为唯一键**：App 必须用厂商自定义数据里的**完整 MAC** 做主键（见 §5.3）。

### 5.3 厂商自定义数据（Manufacturer Specific Data, AD type `0xFF`）

**目的**：App **不用连上**就能拿到完整 MAC 与产品线，直接去云端查（`GET /device/status?mac=`）。

```
AD 结构（16 字节）：
  FF 0E   <CID_lo> <CID_hi>   <MAC 6B>       <line> <stage> <fw> <rsv> <rsv>
  │  │    │                │                 │      │       │
  │  │    │                │                 │      │       └ 固件主版本 (1B)
  │  │    │                │                 │      └ 配网阶段 (1B)
  │  │    │                │                 └ 产品线 (1B: 0x01=玩偶 0x02=机器狗, 见 products.json)
  │  │    │                └ 设备 MAC（6 字节，与 Device-Id 同源）
  │  │    └ 公司 ID（2 字节，小端；测试期用 0xFFFF，量产前须换正式 ID）
  │  └ AD 长度 = 14 (0x0E)
  └ AD 类型 0xFF

配网阶段 stage：0x00=空闲  0x01=广播中  0x02=BleConnected  0x03=正在连WiFi
                 0x04=已联网(即将停止广播)  0x05=失败(仍在广播)
```

> ⚠️ **实现注意**：默认 `esp_blufi_adv_start()` 不带厂商数据。
> 要在 §3.2 的 `s_blufi_adv_data` 里设 `manufacturer_len` / `p_manufacturer_data`，
> 或改用 `esp_ble_gap_config_adv_data_raw()` 自己拼整包。
> **两条路都要实测确认组件不会覆盖**（组件会接管 `ADV_DATA_SET_COMPLETE` 并启动广播，
> 名字那件事已经证明它会改写——厂商数据同理，**先写个最小 demo 验证再动手**）。

### 5.4 帧格式（BluFi 线格式）

```c
/* esp-idf-5.5\components\bt\common\btc\profile\esp\blufi\include\blufi_int.h */
struct blufi_hdr {
    uint8_t type;       // 主类型(bit1..0) + 子类型(bit7..2)
    uint8_t fc;         // frame control：0x10 = 分片帧(BLUFI_FC_FRAG)
    uint8_t seq;
    uint8_t data_len;
    uint8_t data[0];
};
struct blufi_frag_hdr {   // 分片时多 2 字节
    uint8_t type; uint8_t fc; uint8_t seq; uint8_t data_len;
    uint16_t total_len;
    uint8_t content[0];
};
```

**type 字节的拼法**（同文件 `BLUFI_BUILD_TYPE`）：

```c
#define BLUFI_TYPE_MASK     0x03
#define BLUFI_SUBTYPE_MASK  0xFC
#define BLUFI_BUILD_TYPE(type, subtype) (((type) & 0x03) | ((subtype) << 2))
```

**主类型 / 子类型表**（同文件）：

| 主类型 | 值 | 子类型 | 值 | **type 字节** |
|---|---|---|---|---|
| CTRL | `0x0` | ACK | `0x00` | `0x00` |
| CTRL | `0x0` | SET_SEC_MODE | `0x01` | `0x04` |
| CTRL | `0x0` | SET_WIFI_OPMODE | `0x02` | `0x08` |
| CTRL | `0x0` | **CONN_TO_AP** | `0x03` | **`0x0C`** |
| CTRL | `0x0` | DISCONN_FROM_AP | `0x04` | `0x10` |
| CTRL | `0x0` | GET_WIFI_STATUS | `0x05` | `0x14` |
| CTRL | `0x0` | GET_VERSION | `0x07` | `0x1C` |
| CTRL | `0x0` | DISCONNECT_BLE | `0x08` | `0x20` |
| DATA | `0x1` | NEG（协商） | `0x00` | `0x01` |
| DATA | `0x1` | STA_BSSID | `0x01` | `0x05` |
| DATA | `0x1` | **STA_SSID** | `0x02` | **`0x09`** |
| DATA | `0x1` | **STA_PASSWD** | `0x03` | **`0x0D`** |
| DATA | `0x1` | WIFI_REP（连接结果回报） | `0x0f` | `0x3D` |
| DATA | `0x1` | **CUSTOM_DATA** | `0x13` | **`0x4D`** |
| DATA | `0x1` | STA_CONN_END_REASON | `0x15` | `0x55` |
| DATA | `0x1` | STA_CONN_RSSI | `0x16` | `0x59` |

**上限**：`BLUFI_MAX_DATA_LEN = 255`（单帧）；默认分片长 `BLUFI_FRAG_DATA_DEFAULT_LEN = MTU - 保留`；
缓冲区 `BLUFI_PREPAIR_BUF_MAX_SIZE = 1024`。
⇒ **自定义数据单包 ≤ 1024 字节**，超过要自己再分片。

### 5.5 自定义应用层（跑在 `CUSTOM_DATA` = `0x4D` 上）

**用 UTF-8 JSON**（App 侧最好实现），单包 ≤ 512 字节（留裕量），超出请拆包。

**设备 → App**

```jsonc
// 1) 连接后先自报家门（App 拿 MAC 去查绑定状态）
{"t":"hello","mac":"d0:cf:13:31:64:4c","code":"133164",
 "board":"esp-spot","fw":"1.2.0","line":"doll","prov":"ble"}

// 2) 状态推进（App 显示进度条）
{"t":"state","s":"connecting","ssid":"MyHome-2.4G"}
{"t":"state","s":"dhcp"}

// 3) 成功（App 可以关配网页了）
{"t":"done","ssid":"MyHome-2.4G","ip":"192.168.0.55","rssi":-52}

// 4) 失败（App 要显示原因并让用户重试/改密码）
//    reason: auth(密码错) / notfound(没这个SSID) / timeout / dhcp / unknown
{"t":"fail","reason":"auth","ssid":"MyHome-2.4G","code":202,"retry":2}

// 5) 即将主动断开（App 别当异常）
{"t":"bye","action":"reboot","in_ms":2000}
```

**App → 设备**

```jsonc
{"t":"hello"}                 // 可选：App 主动握手（设备重发一次 hello）
{"t":"stop"}                  // 用户放弃配网 → 设备停止该次广播（限流：1 次/10s）
{"t":"scan"}                  // P2 再实现：要设备上报周边 WiFi 列表
```

**约定**
- **字段名全小写**，`t` 是消息类型（唯一必填）。
- **未知 `t` 要忽略**（前向兼容），不要断连。
- 设备在**没收到 §5.4 的加密协商完成前**，**不得**接受任何 `CUSTOM_DATA`（防明文注入）。
- 单帧放不下 → 走 BluFi 分片；**App 侧必须自己重组**（`fc` 的 `0x10` 位判分片，`total_len` 判总长）。

### 5.6 超时（写死在固件里，App 侧也要按同一套做 UI）

| 项 | 建议值 | 行为 |
|---|---|---|
| DH 协商 | **30 s** | 超时 → 断开该 BLE 连接，继续广播 |
| 广播时长（无连接） | **10 min** | 到点 → 停止广播 + 关蓝牙（省电）；按 §5.7 重试 |
| 收到 SSID 后等 PASSWD | **30 s** | 超时 → 发 `{"t":"fail","reason":"timeout"}`，清空 `s_sta_config`（防半份配置） |
| STA 连接 | **30 s** | 超时 → `{"t":"fail","reason":"timeout"}` |
| DHCP | **15 s** | 超时 → `{"t":"fail","reason":"dhcp"}` |
| 单次配网总时长 | **120 s** | 到点必给一个终态（`done` 或 `fail`） |
| 同 SSID 失败后重试间隔 | **60 s** | 防用户在 App 里连点"重试"打爆路由器 |

### 5.7 状态机

```
                 ┌──────────────────────────────────────────┐
                 │              Boot / 复位                  │
                 └──────────────────┬───────────────────────┘
                                    ↓
                     NVS 里有 SSID/密码？
                       │ 否                    │ 是
                       ↓                       ↓
              ┌──────────────────┐     ┌───────────────┐
        ┌────→│  BLE 配网态       │     │ 直接 STA 连接  │
        │     │  广播 AIToy-XXXXXX│     └───────┬───────┘
        │     └────────┬─────────┘        成功 │   │ 失败(串行退避)
        │              │ 手机连上+协商       ↓  │   30s→60s→120s→240s(封顶)
        │              ↓              ┌────────┐│
        │      ┌───────────────┐      │  联网  │└────→ 连续失败 ≥5 次
        │      │ 收 SSID/PASSWD │      │ 停止BLE│        │
        │      └───────┬───────┘      │ 关蓝牙 │        ↓
        │              ↓              └────────┘   回到 BLE 配网态
        │      ┌───────────────┐          ↑
        │      │ CONN_TO_AP    │          │ 成功
        │      └───────┬───────┘          │
        │              ├── 成功 ──────────┘
        │              └── 失败 → {"t":"fail"} → 保持广播(等用户改密码)
        │                                          │
        └──────────── 10 min 无连接 / 用户点 stop ───┘
```

**退避参数**（对齐 JoPark `wifi_manager.c` 的 `WIFI_BACKOFF_INIT_MS` / `WIFI_RETRY_MAX`）：
`WIFI_RETRY_MAX = 5`，`WIFI_BACKOFF_INIT_MS = 30000`，逐次翻倍、上限 240 s。

---

## 6. 与云端/App 的接口联动（做固件前先确认这些）

### 6.1 配网 ≠ 绑定，两步要分开

| 步骤 | 谁做 | 依赖 |
|---|---|---|
| **联网**（本文档） | 固件 BLE | 只要路由器，**不需要网络** |
| **绑定**（把设备绑到 agent） | App + 云端 | 需要设备已联网 + 设备 `GET /ota/` 拿过激活码 |

⇒ BLE 配完网，**还要走一遍绑定**（`POST /device/bind/{agentId}/{deviceCode}`）。
App 侧顺序必须是：**先配网 → 等设备 OTA 签到 → 再取验证码绑定**。
**如果 App 在设备还没签到时就调 `GET /device/bind-code`，应该拿到"设备还未上报"的错误**
（见 `02_接口清单.md` §N2 的说明）——固件侧**不需要**为绑定做额外事，但要保证**联网后立刻做一次 OTA 签到**（现有逻辑已经会做）。

### 6.2 App 拿 MAC 的两条路（都可以，建议都用）

| 路 | 怎么拿 | 优点 |
|---|---|---|
| **BLE 厂商数据**（§5.3） | 扫描响应里直接读 | **不用连上**，列表页就能查绑定状态 |
| **BLE 连上后 `hello`**（§5.5） | 连上后设备主动报 | 兜底（有的系统会过滤/截断厂商数据） |

### 6.3 固件不需要为 App 提供"WiFi 列表"（第一版）

见 §3.7：范本里这段是空的。第一版让用户**手输 SSID**（或从系统 API 拿当前 SSID），**先跑通**。

### 6.4 设备 token（**不在本文档范围，但要一起排期**）

`02_接口清单.md` §N7 要求设备带 token。那会改 `main\ota.cc:53-66` 的 `SetupHttp()`（加一个头）
和 WS 握手 —— **和 BLE 改动都要动 `ota.cc` + NVS，建议同一批做完、一次烧录**。

### 6.5 一个容易踩的接口限制（记住别设计错）

设备 `Client-Id` 是 **NVS 首次开机随机生成的 UUIDv4**（`main\ota.cc:59` 读 `board.GetUuid()`，
生成逻辑在 `main\boards\common\board.cc:17-22`），**App 无法预知、也无法从 MAC 推出**。
所以：

- App **不能**用 `Client-Id` 去查设备（→ 云端新增接口必须支持 `?mac=`，见 `02_接口清单.md` §N1）
- 固件侧**不要**改成"用 MAC 派生 Client-Id"来"方便 App" —— 那会让**所有已出货设备换 ID**，
  云端 `ai_device` 关联会断。**别动它。**

---

## 7. 验收判据

> 这些就是"做完了没有"的标准。**每条都要能给出证据**（截图 / 串口日志 / nRF Connect 截图）。

### 7.1 扫描与广播（用 nRF Connect 验）

| # | 判据 |
|---|---|
| **V1** | **nRF Connect**（Android/iOS 均可）扫描，能看到广播名 **`AIToy-XXXXXX`**，且 `XXXXXX` = **该板 MAC 后 3 字节大写 hex**（例：MAC `d0:cf:13:31:64:4c` → 必须出现 `AIToy-133164`） |
| **V2** | 在 1 米内 RSSI 优于 **-80 dBm**（太弱说明天线/功率配置有问题） |
| **V3** | 展开广播包，能看到 **16 位服务 UUID `0xFFFF`**（128 位形式 `0000FFFF-0000-1000-8000-00805F9B34FB`） |
| **V4** | 展开广播包，能看到 **厂商自定义数据（AD type 0xFF）**，从里面**能正确读出 6 字节 MAC**（与 `Device-Id` 一致） |
| **V5** | 未进入配网态时（已联网、正常对话中），**扫不到** `AIToy-` 开头的设备（确认蓝牙真关了，不是一直在广播） |

### 7.2 连接与加密（用 nRF Connect 手动验 + App 验）

| # | 判据 |
|---|---|
| **V6** | nRF Connect 能看到服务 `0xFFFF` 下的两个特征：**`0xFF01`（Write）** 与 **`0xFF02`（Notify）**，且 `0xFF02` 有 CCCD `0x2902` |
| **V7** | 手机写入 `0xFF01` 后，**能通过 `0xFF02` 收到数据**（证明确实是"写 0xFF01 / 收 0xFF02"，没搞反） |
| **V8** | App 连上后能走完 **DH 协商**：设备串口日志出现协商相关日志（范本里的关键字是 `BLUFI` 前缀），**协商后收到的数据是密文**（用 nRF Connect 裸看 `0xFF02` 数据是乱码 = 加密生效） |
| **V9** | App 能在 **1 秒内**收到设备的 `{"t":"hello",...}` 且 **`mac` 字段与板子 MAC 完全一致** |

### 7.3 配网成功（核心，必须有端到端证据）

| # | 判据 |
|---|---|
| **V10** | App 发送正确 SSID + 密码后，**≤ 30 秒内**收到 `{"t":"done","ip":"...","rssi":...}`，且 `ip` 是**路由器网段内的地址**（不是 `192.168.4.x`） |
| **V11** | 设备串口打印 **`WIFI GOT_IP ip=<上一步的同一个 IP>`**（与 App 收到的 `ip` 字段**逐字符一致**） |
| **V12** | **语音提示成功**：设备播报成功音（复用现有 `Lang::Sounds::OGG_SUCCESS`），用户**不看 App 也知道成了** |
| **V13** | 联网后设备能连上云端：`GET /ota/` 返回里的 **`websocket.url` 是可达地址**，设备随后正常进入唤醒词待命 |
| **V14** | **凭据落 NVS**：配网成功后**断电重启**，设备**自动连上同一 WiFi**，**不重新进配网**、**App 侧扫不到 `AIToy-`**（= 凭据真持久化了，不是只在内存里） |
| **V15** | 配网成功后广播停止：**5 秒内** nRF Connect 扫不到该设备（= `blufi_prov_stop()` + `esp_bluedroid_disable()` 生效） |

### 7.4 失败可见（这一项最容易漏，也最重要）

| # | 判据 |
|---|---|
| **V16** | **密码填错**：App 收到 `{"t":"fail","reason":"auth"}`（**不是超时/静默**），设备语音/串口有明确错误提示，且**设备仍在广播**（App 能立刻重试，不用重启娃娃） |
| **V17** | **SSID 不存在**：App 收到 `{"t":"fail","reason":"notfound"}` |
| **V18** | **DHCP 超时**（把路由器拔掉/限制DHCP）：App 收到 `{"t":"fail","reason":"dhcp"}` |
| **V19** | **同 SSID 连续失败 ≥ 5 次**：设备按 **30s → 60s → 120s → 240s** 退避重试（串口日志能看到间隔变长），**没有卡死、没有无限快连** |
| **V20** | **10 分钟无连接**：广播自动停止（nRF Connect 扫不到），**不发热、不耗空电池**（睡下去） |
| **V21** | **超时必有终态**：任何一次配网尝试，**≤ 120 秒内** App 一定收到 `done` 或 `fail`；**不允许**"一直转圈" |

### 7.5 回归（改坏了别的，等于没做）

| # | 判据 |
|---|---|
| **V22** | **SoftAP 配网仍可用**：连 `AIToy-XXXX`（原 `Xiaozhi-XXXX`）热点 → 浏览器开 `192.168.4.1` → 配网页能打开、能配网成功（两种配网方式**并存、互不破坏**） |
| **V23** | **BLE 配的网与 SoftAP 配的网共用一份 NVS 存储**：先用 BLE 配好 A 网络，再用 SoftAP 改成 B 网络，重启后连的是 **B**（后写的赢，没有两套配置打架） |
| **V24** | **唤醒词不受影响**：BLE 加进来后，唤醒词识别率与改动前**无肉眼可见差异**（同一距离、同一句话，各测 10 次） |
| **V25** | **音频不卡**：BLE 广播中 + 同时播放语音（触摸音/对话），**无爆音、无卡顿、无丢字**（WiFi/BLE 共存最容易在这里出问题，见 §8.3） |
| **V26** | **角色资源包不受影响**：烧入新固件后按现有流程烧角色 assets，唤醒词 + 16 条触摸语音 + 3 首 BGM **全部正常**（BLE 改动没碰 assets 分区） |
| **V27** | **复位能重进配网**：长按复位（现有 `ResetWifiConfiguration()`，`wifi_board.cc:163`，置 `force_ap=1` 后 `esp_restart()`）→ 重启后**进入配网态且 BLE 广播出现** |
| **V28** | **崩溃排查**：开 BLE 后连续配网/退网 **20 次**，串口**无 `Guru Meditation`、无 `abort()`、无 brownout**（`disable`/`deinit` 的状态判断写错就会在这里露出来） |
| **V29** | **体积不超**：`idf.py size` 后 app 分区占用 **< 100%**，且**留 ≥ 200 KB 余量**（给后续 OTA 与 hotfix；当前口径见 §8.1） |

---

## 8. 风险

### 8.1 Flash 占用（**本文档最需要提前决策的一项**）

**实测现状**（本工程已有三份构建产物，`ota_0` 分区 = `0x3f0000` = **4,128,768 字节**）：

| 构建目录 | `xiaozhi.bin` | 占用 | 剩余 |
|---|---|---|---|
| `build`（默认，tenclass 线） | 2,326,832 B | 56.4% | 1,801,936 B（1.72 MB） |
| `build-console`（中/西，自建线） | 2,300,512 B | 55.7% | 1,828,256 B（1.74 MB） |
| **`build-console-en`（英文）** | **2,922,016 B** | **70.8%** | **1,206,752 B（1.15 MB）** |

⇒ **英文构建最紧**（多语言包更大），**只有 1.15 MB 余量**。

**Bluedroid + BluFi 的体积开销**：典型量级 **600~800 KB**（`BT_CLASSIC_ENABLED=n` 且只开 BLE 的情况下）。
⚠️ **待实测**：这个数字来自通用经验，**必须在 `build-console-en` 上实际编译一次量出来**，
不能拿它当验收依据。

**判断**：**大概率装得下**（1.15 MB > 800 KB），但**余量会从 30% 掉到 ~15%**，
后续再想加功能（语音唤醒升级、灯效、动作库）就**没空间了**。

**关键限制：Flash 已经分完了，扩不了 App 分区**：

```
16 MB flash = 0x1000000
  ota_0  0x20000  size 0x3f0000   (app，~3.94 MB)
  ota_1  ……        size 0x3f0000   (OTA 备份)
  assets 0x800000  size 8M        ← 结束地址正好 0x1000000，到顶了
```
（`partitions\v2\16m.csv`）

⇒ **App 分区要变大，只能从 assets（8 MB）里割**。而 assets 里装的是
**SR 唤醒词模型 + `index.json` + 每角色的 19 个 ogg（~3 MB/角色）**，本身就是稀缺资源。
**结论：优先"省"，不要先想"扩"。**

**省 Flash 的优先级（不牺牲功能）**
1. `CONFIG_BT_CLASSIC_ENABLED=n`（**必须**，省最多）
2. 关 BT 日志 / 降日志级别（`CONFIG_BT_LOG_*`、`CONFIG_LOG_DEFAULT_LEVEL`）
3. `CONFIG_BT_BLE_42_FEATURES_SUPPORTED` 与 `_50_` **只开一个**（见 §2.1）
4. 压缩：`CONFIG_COMPILER_OPTIMIZATION_SIZE` / `-Os`（若当前不是）
5. `CONFIG_COMPILER_STACK_CHECK_MODE_NORM`、assert 级别按发布版调（**但别关 `ESP_ERROR_CHECK` 的状态防御**）

**兜底**：若实测真的超了 → 先砍 §3.7 里那些"暂不实现"的功能（WiFi 列表扫描）**不是省 Flash 的办法**（那是省 RAM）。
真要省只能从 assets 分区割 1~2 MB 给 app —— **那会直接减少可装角色数**，属于产品决策，**必须回来问**。

### 8.2 内存与共存（WiFi + BLE 同时开）

| 风险 | 说明 | 应对 |
|---|---|---|
| **RAM** | Bluedroid 需额外 RAM（静态 + 动态），与现有音频解码/AEC 抢内存 | ESP32-S3 有 **Octal PSRAM @80MHz**（`sdkconfig:1400-1416` `CONFIG_SPIRAM=y` / `MODE_OCT`），有余量；但**Bluedroid 的缓冲不能全放 PSRAM**，要实测 |
| **WiFi/BLE 共存** | 单射频分时。`CONFIG_SOC_SUPPORT_COEXISTENCE=y`（`sdkconfig:46`）硬件支持；软件共存需相应 Kconfig 打开 | 打开 BT 后**必须确认** coexistence 相关选项被启用（现在 BT 关了，这些选项在 `sdkconfig` 里根本不出现） |
| **⭐ 音频实时性（最危险）** | 音频是**实时**任务，BLE 广播/扫描占用射频时隙，可能导致**播放卡顿/爆音** | **必须专门测 V25**；若卡顿：①降广播间隔 ②配网期间**降低音频并发**（配网时本来也不用对话）③调 BLE 连接间隔（`min/max_interval`，范本用 `0x0006`/`0x0010`） |
| **功耗/发热** | 广播 + WiFi 同时开，电流上升 | 已联网**立刻关蓝牙**（§3.6）；配网 10 分钟自动停广播（§5.6） |

### 8.3 与现有 SoftAP 并存的策略（**三种，建议选 B**）

| 方案 | 做法 | 优点 | 缺点 |
|---|---|---|---|
| **A 并存** | BLE 与 SoftAP **同时**开着 | 用户随便用哪个 | 射频/内存压力最大（两个"发射"同时开），音频最容易卡 |
| **B 先 BLE，SoftAP 兜底** ⭐**推荐** | 进配网**先只开 BLE**；**BLE 广播超时或用户明确要求**时才开 SoftAP | 常态只有 BLE 广播（低占空比），共存压力小；旧流程仍保留 | 需要一个"切 SoftAP"的触发（长按、或 App 里的"用网页配网"） |
| **C 互斥** | BLE 配网**彻底取代** SoftAP | 代码最干净、最省资源 | **失去兜底**：BLE 挂了（手机权限/系统限制/协议 bug）就没法配网；产线/售后也会想念网页配网 |

**为什么推荐 B**：
- SoftAP 那套是**唯一被实机验证过的**配网路径，**别删**（`04`/交接文档里的操作、测试菜单、验收流程都依赖它）。
- BLE 是新增能力，**不该成为单点**。
- 实现上：`EnterWifiConfigMode()`（`wifi_board.cc:35`）里把 `WifiConfigurationAp::Start()`
  改成"延迟启动"（等 BLE 超时），**改动很小**。

### 8.4 产线贴码兜底（**强烈建议做，成本极低**）

BLE 配网是**软件链路**，手机侧变量多（蓝牙权限、厂商后台限制、系统 BLE 栈差异）。
产线贴一张码，能兜住所有软件兜不住的情况：

| 方案 | 做法 | 兜住什么 |
|---|---|---|
| **贴 MAC / 短码**（最低成本） | 娃娃吊牌上印 `AIToy-133164`（或 MAC `d0:cf:13:31:64:4c`） | ①B 方案里用户能**手动输码**；②App 可以直接查绑定状态（`GET /device/status?mac=`）；③售后确认设备身份 |
| **贴二维码**（推荐） | 二维码内容 = **MAC**（或 MAC + 短码），用现有条码打印机即可 | ①App **扫码即配对**（不用等 BLE 扫描）；②**产线直接扫码绑定**（见下） |
| **产线预绑定**（可选） | 出厂前按 MAC 调 `POST /device/bind` 预绑到该 SKU 的 agent | **用户开箱即用**，连绑定页都不用走 |

> ⚠️ **贴码的内容要跟 MAC 对齐**：MAC 是设备**唯一真源**（`Device-Id`），
> 短码只是 MAC 的后 3 字节派生。**码上印 MAC 最稳**（短码会撞名的理论风险见 §5.2）。
>
> ⚠️ **贴码必须与 `products.json` 的 SKU 对得上**：
> 同一张选品图有 A/B 两个 SKU（`04_产品目录.md` §4），产线要知道**这一只娃娃烧的是哪个角色包**，
> 才能预绑正确的 agent。

### 8.5 安全

| 风险 | 说明 | 应对 |
|---|---|---|
| **配网窗口谁都能连** | 广播名带短码、厂商数据带 MAC → **等于公开 MAC**；配网期间任何人可连并发 WiFi 凭据 | ①窗口限时（默认 10 min，§5.6）②**已联网设备默认不开 BLE**（只在复位/首次开机/连接失败时开）③后续可加"配网确认码"（App 显示、设备念出，两边对上才允许下发） |
| **凭据被嗅探** | BLE 被动可嗅 | DH + AES-128-CFB（§3.4）——**这是整个 BLE 改动的安全底线，不许"先明文跑通再说"** |
| **明文注入** | 未协商完成就接受 `CUSTOM_DATA` | 见 §5.5：**协商完成前一律拒绝自定义数据** |
| **MAC 可枚举** | 与 `02_接口清单.md` §4.4 同一个根问题 | 设备 token（`02` 的 N7），**同批排期** |
| **`scan` 让人扫 WiFi** | 若实现，会把周边 SSID 暴露给任何连上的人 | P2 再加，且**只在配网态可用** |

---

## 9. 实施顺序（建议分 3 阶段，每阶段都可独立验收）

| 阶段 | 内容 | 验收 |
|---|---|---|
| **P0 · 只为跑通** | 开 BT（BLE-only）+ Bluedroid + BluFi；自定义广播名 `AIToy-XXXXXX`；DH+AES；收 SSID/密码写 NVS；`hello`/`state`/`done`/`fail` 四类消息；联网后关蓝牙 | **V1~V15**（扫描/加密/成功/持久化） |
| **P1 · 做扎实** | 厂商自定义数据（MAC）；失败退避与重进配网；超时全部到位；与 SoftAP 按方案 B 并存 | **V16~V29**（失败可见 + 全部回归） |
| **P2 · 加分项** | `scan` WiFi 列表；配网确认码；产线预绑定 | 各自单独定义 |

> **别一次做完**：P0 就能让"App 打开能看见玩偶并配网"成立；
> 失败退避（P1）是**决定用户会不会退货**的部分，但可以第二批上。

---

## 10. 一句话给接手的 AI

**能直接开工，但有 2 件事必须先量**：
① **在 `build-console-en` 上实际开一遍 BT 编译，量出 app 体积**（§8.1，现在只有 1.15 MB 余量）；
② **确认厂家自定义数据能不能和 BluFi 组件的广播参数共存**（§5.3，组件会改写广播，名字那件事已经证明了）。
这两条各花不到 1 小时，但**没量之前不要承诺排期**。
其余部分（Blufi 移植、协议、退避、验收）都有**可照抄的范本**（`C:\JoPark-AI-toy\ai-plush-toy\firmware\main\blufi_prov.c`）
和**逐条的验收判据**（§7），不需要再调研。
