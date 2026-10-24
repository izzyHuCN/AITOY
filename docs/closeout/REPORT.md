# 2026-10-24 归档和恢复验收

主入口为本仓库 README.md、START_HERE.md、RESTORE.md 和 AGENTS.md。

- 全部项目仓库保持私有。原始资料保存在 aitoy-archive 的 closeout-20261024 Release。
- 16 个 age 加密分卷合计 8,499,527,087 字节；全部从 GitHub 独立下载并核对 SHA-256。
- 已解密恢复并逐项验证 155,196 个原始文件。回收站中的旧交接材料、暂停的新路线、硬件原件及 Git 元数据均保留来源映射。
- 133 份会话快照、123 个不同会话；跨目录命中依据为实际用户消息，自动注入的技能目录不作为项目关联证据。
- GitHub 新克隆 App 268 项测试全过；机器狗 Windows 原生测试、配置正例及空密码拒绝用例通过；186 个语音包内容校验通过。
- 签名证书和恢复口令验证通过；隔离、无网络 MySQL 实例成功恢复 30 张表，未修改生产服务。
- 产品构建使用 IDF 5.5.5，通用控制台另有 IDF 6.1；版本和补丁分别保留。
- 三份 STL 是用户确认的玩偶体内机芯安装壳，不按编号猜测替代关系。
- 按用户额外许可清理 AITOY 默认分支中的历史 API Key，当前文件树不变；原历史已有加密、下载及解密验证。已知失效天气 Key 的拒绝列表保持原逻辑。

最终临时目录清理和磁盘可用空间统计见 [FINAL-CLEANUP.json](FINAL-CLEANUP.json)。

实际固件构建和本地清理结果以同目录 VERIFICATION.json 及各项结果 JSON 为准，pending 不代表通过。实物装配、长期稳定性及线上服务状态不在本轮复验范围。

## 敏感资料恢复

解密私钥仅在原电脑 `%USERPROFILE%\.aitoy-archive-key\identity.txt`，不在 GitHub。密钥丢失将无法恢复加密内容。恢复脚本与索引见 aitoy-archive/tools/ 和 Release 的 originals-index.json。

support-delta.tar.zst.age 保存会话文件及共享索引的清理前回滚材料；AITOY-history-before-cleanup.bundle.age 保存历史改写前的 Git 对象和引用。它们是额外的标准 age 文件，先用 age 解密；前者再以 zstd 解压 tar，后者可用 git bundle 恢复。

## 最后补充资料

support-final.tar.zst.age 是退出 Harness 后的最终一致备份；rewind-extra.tar.zst.age 是随后新增的回滚记录；desktop-audio-final.tar.zst.age 是桌面完整工程中的 482 份音频与交接文件；closeout-audit.tar.zst.age 是控制脚本和审计报告。它们均已独立重新下载、核对密文和解密内容。标准 age 解密后，用 zstd 解压 tar；胶囊内清单用于核对来源。原始 16 分卷之外也应保存这些额外资源。

## 清理边界

项目专属源码、资料、证据、历史副本和可重建产物进入核验清单后才删除。C:/AITOY 与 C:/Espressif 已移除，旧 SSH 私钥由用户手动删除后复核不存在。Codex 的 21 个历史项目线程已原生清理，当前收尾对话保留；Harness 已清理 66 个项目会话目录、65 个专属附件，并重新打开。个人简历及其他项目使用的混合资料、共享附件和共享平台数据库保留，不能把本轮清理解释为删除 C/D 盘所有提到 AITOY 的内容。Flutter、Android 及其他项目数据按共用资源保留。Harness 当前版本没有永久删除入口，持久化文档要求退出后从外部移除日志；因此必须短暂退出、备份共享索引后才可按会话 ID 清理，不能把移除工作区误当删除。
