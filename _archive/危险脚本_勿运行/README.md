# 危险脚本仓库（勿运行）

这两个脚本是本项目里唯一会**批量删除项目数据**的脚本。2026-10-05 那次运行把 `doll-voice\packs\`
下 150 个资源包（454.73 MB）整目录删空，菜单第 1 项因此报「[失败] 资源包还没打」，之后靠
`doll-voice\build-pack.ps1` 重建（与 10-02 基线逐字节比对：同尺寸 135 / 不同 0 / 无记录 15）。

| 文件 | 原始位置 | 删除范围（读代码可复核） |
| --- | --- | --- |
| `cleanup_aitoy.py` | `C:\AITOY\_tmp\` | `:40` 扫目录、`:141-144` 递归删 `packs` 等目录 |
| `cleanup2.py` | `C:\AITOY\_tmp\` | `:120-122` 再删一轮 |

保留原因：复盘证据 + 反面教材。**不要把这两个脚本的逻辑复制进任何新脚本。**

清理工作一律走归档/隔离，不做递归删数据目录：

- 项目内归档 → `C:\AITOY\_archive\`
- 项目外隔离 → `C:\AITOY-quarantine-20261006\`（有 `README.txt` 记录明细与恢复命令）
- 资源包可离线重建：`doll-voice\build-pack.ps1`（约 3.9 秒/包）→ `build-all-packs.ps1`（150 个约 10 分钟）
- 重建后必须过内容门：`doll-voice\verify-pack-contents.py`，再跑 `tools\check-docs-consistency.ps1`
