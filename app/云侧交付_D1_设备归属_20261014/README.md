# D1 云侧候选包：设备归属 / 会话 / 记忆（2026-10-14）

> 交付对象：App 线（由 App 线转发云侧开发）。**本包未部署、未改数据库、未改任何用户历史或记忆、未改 177 个 agent 的 prompt 或绑定。**
> 背景指令：用户 m04566（App 线同步：准备用户设备及历史/记忆隔离候选）。

## 1. 先看哪个文件

| 文件 | 作用 |
| --- | --- |
| `云侧核实_设备归属_20261014.md` | **主报告**（9 节）：现役事实、对 App 契约逐条回应、失败语义表、开放问题、影响面与回滚 |
| `D1-云候选-设备归属_20261014.patch` | **最小候选补丁 v2**（7 文件 / 18 hunk / +347 −1 / 25240 B / sha256 见 `SHA256SUMS.txt`），基线 `65a3fae9…`；v2 = v1 + 「绑定纪元」约束（解绑/转移后新 owner 读不到旧记录） |
| `files/**` | 补丁应用后的**完整目标文件**（7 个，便于直接比对/拷入；与补丁落盘结果逐字节相同） |
| `evidence/apply_check_v2.txt` | `git apply --check/apply/-R` 的真实输出 + 落盘文件逐字节比对 + javac 语法类错误计数 |
| `evidence/upstream_line_endings.txt` | 上游 5 个被改文件的行尾普查（含混合行尾文件，解释补丁为何必须按原始字节对齐） |
| `evidence/_sim*.sql` / `_sim*_out.txt` | 现网只读 SQL 仿真（`SELECT` only）：用户维度、越权 MAC、跨设备会话、一机多 agent |

## 2. 补丁内容（3 条只读新路由 + 2 个新 VO）

- `GET /device/mine` —— **从 Bearer token 取 user_id**，只返回 `ai_device.user_id = 当前用户` 的设备（`agentId` 可为 null，目录未知设备也返回）；响应 `{code,msg,data:{total,page,limit,list:[DeviceMineVO]}}`；**故意不返回 `online`**（现网无在线数据源）。
- `GET /device/{macAddress}/sessions` —— 设备级会话列表；先校验 mac 属于当前用户，再按 mac 过滤会话，稳定排序 `created_at DESC, session_id DESC`（避免原实现 `created_at` 并列抖动）。
- `GET /device/{macAddress}/chat-history/{sessionId}` —— 设备级会话明细；**双重校验**：sessionId 必须属于该 mac（`selectCount(mac_address + session_id)`），且 mac 必须属于当前用户。
- **v2 新增：绑定纪元**（`created_at >= ai_device.create_date`）——解绑会物理删除 `ai_device` 行、重绑插入新行（`create_date` = 绑定时刻），所以上一个绑定者的历史对当前用户不可见；现网只读实测 **0 行被隐藏**（`evidence/_epoch_sanity_out.txt`）。同一用户解绑后重绑也会看不到旧时间线，这是刻意的保守策略（历史归档所有权留待阶段二，见报告 §11）。
- **未包含设备级 memory 路由**（阶段二；设备级记忆需要 schema 变更，本包不动数据）。

失败语义（客户端按 `body.code`；现役 `Oauth2Filter` 不设 HTTP 状态码，一律 HTTP 200 body 带 code）：`401` 清 token；`403` 提示无权、**不清 token**；`404`(msg 10051)/`501` 视为"正在开通中"且**不回落**老接口；`500` 不回落；真无设备 = `200` + `list:[]`。

## 3. 如何应用（云侧）

```bash
cd <xiaozhi-esp32-server 仓库根>          # 基线 commit 65a3fae9fc12dcce4bfb9e73c7b7ddbe39d41829
git apply --check D1-云候选-设备归属_20261014.patch   # 期望 exit 0
git apply         D1-云候选-设备归属_20261014.patch
git apply --check -R D1-云候选-设备归属_20261014.patch  # 回滚可用性自检
# 然后按云侧正常流程编译发布（本包未做 Maven 编译）
git apply -R D1-云候选-设备归属_20261014.patch        # 回滚
```

注意：应用机器上请保持 `git config core.autocrlf false`（本补丁对上游真实字节适用，含一个混合行尾文件）；不要用 `--ignore-cr-at-eol`（部分 git 版本没有该开关）。

## 4. 已验 / 未验（诚实边界）

**已验（离线、只读）**：v2 patch 应用三连 exit 0 + 落盘 7/7 逐字节相同；v2 语法类错误 0；绑定纪元只读 SQL 实测（现网 0 行被隐藏、17 台设备 `dev_without_agent=0`）；7 文件 diff 对照上游原文产出；import/符号审计 PASS；括号平衡与基线一致；现网只读 SQL 仿真覆盖 App 侧 14 条验收里的隔离项。

**未验（不得当成已验证）**：未在真实 Maven 工程编译；未部署；未跑 HTTP 端到端；**未做多账号/真机联调**——现网只有 1 个超管账号（`sys_user` 1 行）且 `ai_agent.user_id` 全 NULL ⇒ 多用户隔离**在运行时无法证明**，只能给 SQL 谓词仿真结果；设备级记忆仍是设计（阶段二，报告 §11）；换绑/转移已用绑定纪元**保守收口**（v2），归档所有权与真多账号验证未做。

## 5. 自检

```bash
python3 _check_sums.py      # 校验 SHA256SUMS.txt 与磁盘一致
```
