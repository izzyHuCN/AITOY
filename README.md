# AITOY 项目归档与重启入口

探索阶段已于 2026-10-24 收尾。先读 [START_HERE.md](START_HERE.md)，需要恢复时读 [RESTORE.md](RESTORE.md)。所有仓库保持私有。

| 模块 | 位置 | 用途 |
|---|---|---|
| 总入口、服务端、产品、语音资产、硬件 | 本仓库 | 文档、服务器补丁、生产测试、62 角色三语资产 |
| Flutter App | [xingyou_app](https://github.com/izzyHuCN/xingyou_app) | 独立源码与历史 |
| 固件与 SDK 修改 | [aitoy-firmware](https://github.com/izzyHuCN/aitoy-firmware) | ESP-Spot 当前快照、SDK 精确版本及补丁 |
| 会话、实验与原件 | [aitoy-archive](https://github.com/izzyHuCN/aitoy-archive) | 脱敏会话、机器狗历史分支、新路线、加密原始档案 |

普通 clone 获取整理后的源码和文档。原始 Git 历史、未提交修改、硬件原件、交付文件、配置、签名材料以及完整原始会话保存在归档 Release 的 age 加密包中。完整恢复需要本机单独保管的解密密钥。

`docs/STATUS.md` 等旧文档保留历史沿革；不能把其旧数字或旧日期当作最终状态。归档审计和恢复报告见 `docs/closeout/`。

历史新路线原仓库：[AITOY_NEW](https://github.com/izzyHuCN/AITOY_NEW)（私有，保留既有分支历史，当前方向已暂停）；归档库另存本机实验快照。
