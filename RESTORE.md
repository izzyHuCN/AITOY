# 恢复项目

## 1. 普通源码恢复

在干净位置克隆本仓库，然后克隆：

```powershell
git clone https://github.com/izzyHuCN/xingyou_app.git app/flutter_app
git clone https://github.com/izzyHuCN/aitoy-firmware.git _firmware
git clone https://github.com/izzyHuCN/aitoy-archive.git _archive_catalog
New-Item -ItemType Junction -Path esp-spot -Target (Join-Path $PWD '_firmware/esp-spot')
```

仓库需要 GitHub 私有仓库访问权限。若本机 Git 配置把 GitHub 转到镜像，先确保这些私有仓库走 GitHub 官方地址，不把凭据交给镜像。

## 2. 完整原始资料与敏感配置

从 aitoy-archive 的 `closeout-20261024` Release 下载 originals-index.json 和其中列出的全部分卷。解密密钥默认位于原电脑 `%USERPROFILE%\.aitoy-archive-key\identity.txt`；它不在 GitHub。更换或重装电脑前需自行安全迁移密钥，丢失后无法恢复加密资料。

安装 Python、zstandard 及官方 age 工具，运行归档仓库的工具：

```powershell
python tools/restore_originals.py --index <下载目录>/originals-index.json --key <identity.txt路径> --age <age.exe路径> --destination <不存在的新目录> --report <验证报告.json>
```

脚本核对密文分卷 SHA-256、解密、解压并逐项校验内部文件清单。输出 originals/C 和 originals/D 保存原路径映射，含原始 Git 元数据、未提交文件、历史快照和签名材料。不要把它整体覆盖到正在使用的电脑用户目录。

回收站来源的 AITOY_NEW 在来源映射中单独标明；这是已暂停的新路线，恢复不代表应继续采用它。

## 3. 环境和数据

- Flutter 3.47.5 / Dart 3.13.4；App 的锁文件使用 pub.flutter-io.cn。设置相同 PUB_HOSTED_URL 后运行 flutter pub get，再 flutter test。
- 当前 esp-idf-cmd.bat 实际使用 ESP-IDF 6.1；精确 commit、子模块和 NimBLE 本地补丁见 aitoy-firmware/sdk/v6.1/。历史 IDF 5.5 的版本和补丁另外保留在 sdk/。完整离线原件均在加密包。必须恢复 managed_components 和预编译组件，不能把旧文档中的 5.5 当成全部环境。
- 原脚本中存在 C:\AITOY 等绝对路径。可以恢复到该路径，或逐项改成新路径；不要让构建或检查误读仍存在的旧工作区。
- app/flutter_app 的资产已在独立 App 仓库内提供，不依赖原电脑外部目录联接。
- 恢复真实配置只写本地忽略文件。数据库先导入隔离测试实例，核对 schema 和凭据后再决定生产恢复。
- Android 签名证书和口令从加密包取回，先验证证书，再构建需要保持签名连续性的版本。

## 4. 验收

先核对归档报告和清单；运行 App 测试、灯光门禁及语音包校验，再进行固件构建。实机测试、联网及部署需要重新确认设备和生产环境身份。本次归档不自动重建云端在线状态。

SDK 入口核对：产品批量构建 build-test-profile.bat、build-localonly.bat、build-idf55.bat 明确调用工作区 ESP-IDF 5.5.5；通用 esp-idf-cmd.bat 另外调用 C:/Espressif/frameworks/esp-idf-v6.1。两套环境均保留，不能把通用控制台版本当作产品构建版本。
Windows 运行旧 Python 检查脚本可使用 python -X utf8，原生 MSVC 检查使用 /utf-8。

## 5. 主分卷之外的补充归档

Release 中的 support-delta、support-final、rewind-extra、desktop-audio-final 和 closeout-audit 的 .tar.zst.age 文件为独立补充胶囊。使用同一私钥先以 age 解密，再解压 zstd/tar。AITOY-history-before-cleanup.bundle.age 解密后是 git bundle。应同时下载这些资源，具体校验值和用途见 docs/closeout/。主分卷恢复脚本只处理 originals-index.json 中的分卷。

## 6. 只恢复服务器登录资料（2026-10-25 已实测）

归档解密密钥与SSH登录私钥不同：本机 identity.txt 解开GitHub加密备份后，才能取得原SSH密钥。本地已清理不代表登录资料丢失。

为避免为取一个小文件而顺序读取大分卷，Release 新增 `server-access-recovery-20261025.tar.age`，包含原部署、展会及同事连接密钥与原路径/SHA-256清单；不包含归档解密密钥。

```powershell
gh release download closeout-20261024 --repo izzyHuCN/aitoy-archive --pattern server-access-recovery-20261025.tar.age
age --decrypt --identity <identity.txt路径> --output server-access.tar server-access-recovery-20261025.tar.age
```

先验证密文SHA-256，再在仅当前用户可读的临时目录中解包tar并核对 MANIFEST.json。`expo.key` 已于2026-10-25实际验证可登录 `ecs-user@8.138.210.26`。临时恢复的SSH私钥用完清理；不要打印或提交私钥正文。完整分卷内仍有原件，这个小包是便捷入口，不取代完整归档。

密文 SHA-256：`04f67f8d6cab49fba8dcbfd277946b941f706b15a8892ef08232d864b8139826`；已从GitHub独立下载并解密、逐把核对SHA-256通过。

## 7. 云服务器到期后的换云恢复（2026-11-04）

当前ECS的持久文件、数据库、容器修改、固定镜像及系统配置另存于 aitoy-archive 的 `cloud-preservation-20261104` 私有Release。沿用本机归档identity.txt解密；下载backup-index.json和restore-tools-20261104.zip，按[完整说明](https://github.com/izzyHuCN/aitoy-archive/blob/main/docs/cloud-preservation/20261104/CLOUD_RESTORE_20261104.md)校验并恢复。

本轮已验证两个数据库在全新隔离容器恢复、管理端离线启动与HTTP响应；完整语音进程和实机联网仍需在新云验收。新IP、域名、云防火墙、TLS和第三方账号需要重设或复核，不直接覆盖新系统的/etc或Docker内部目录。
