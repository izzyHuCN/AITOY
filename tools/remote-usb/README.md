# 云主机控制同事电脑的 ESP USB 烧录

云端发命令，同事电脑在真实 COM 口上执行 esptool。所有指令和固件数据走已有 SSH 加密连接；不开放公网串口，不需要添加安全组端口，也不安装 Windows SSH 服务。支持原生 USB-Serial/JTAG 的方式是本地执行 esptool，不是 RFC2217 透传。

官方限制说明：https://docs.espressif.com/projects/esptool/en/latest/esp32/remote-serial-ports.html

云端工具已放在：`/home/ecs-user/aitoy-remote-usb/20261017/`。这是独立工具目录，没有修改现有容器、服务或固件构建树。

## 1. 同事电脑启动代理

前提：已能 `ssh aitoy` 免交互登录；Python >=3.10；该 Python 中装有 `esptool==4.12.0` 和 `pyserial==3.5`。可使用已存在且版本匹配的 ESP-IDF Python。缺包时在自己选定的 Python 环境安装：

```powershell
py -3 -m pip install esptool==4.12.0 pyserial==3.5
py -3 -m serial.tools.list_ports -v
```

解压本包，进入目录。在 PowerShell 执行（COM7只是示例，要换成同事电脑实际端口）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Start-RemoteUsb.ps1 -Port COM7 -Session colleague-aitoy
```

如果使用自己的 ESP-IDF Python：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Start-RemoteUsb.ps1 -Port COM7 -Session colleague-aitoy -Python "C:\实际路径\python.exe"
```

保持这个窗口开启。默认只读，启动本身不打开串口、不复位板子。它会连接云端并注册这个会话；不要同时用串口监视器或另一烧录器占用同一 COM 口。

机器狗使用独立会话名 `colleague-dog`。一块当前USB板只能有一个本地代理；AITOY和机器狗必须各自使用对应工程、板型、分区及资源，不能混用固件包。先将会话名、真实COM口和所接设备类型告诉负责人。

## 2. 云端先验证连接与真实认板

在云主机 SSH 终端运行：

```bash
cd /home/ecs-user/aitoy-remote-usb/20261017
python3 remote_usb.py status --session colleague-aitoy
python3 remote_usb.py probe --session colleague-aitoy
```

`status`只返回COM口USB元数据，不打开串口。`probe`实际调用同事电脑的esptool读取MAC、芯片、容量，并会复位板子。只有probe成功才算真实USB链路接通，SSH已连或status成功都不能替代。

## 3. 实际烧录流程

先结束只读会话，再在同事电脑重新启动允许写入的代理：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Start-RemoteUsb.ps1 -Port COM7 -Session colleague-aitoy -AllowWrite
```

在这个新会话内，云端依次执行真实probe、备份、准备manifest、烧录。下面的MAC和路径均为占位说明，必须用实际结果替换：

```bash
python3 remote_usb.py probe --session colleague-aitoy > probe.json
python3 remote_usb.py backup --session colleague-aitoy --expected-mac aa:bb:cc:dd:ee:ff
python3 make_manifest.py --build-dir /真实固件构建目录 --probe probe.json --output flash-manifest.json
python3 remote_usb.py flash --session colleague-aitoy --manifest flash-manifest.json
```

manifest生成器读取真实构建的`flasher_args.json`，计算每个文件SHA；不会把一个固定地址模板套到所有板子。检查实际固件、资源包与硬件/角色/语言配对；生成器只反映构建文件，不会替换正确角色资源，也不操作云端设备绑定。空板必须提供完整bootloader和分区表，不能只给app。

代理在实际写入前检查：允许写模式、实际MAC/芯片/容量、当次完整备份、每段SHA及擦除范围、已有或目标分区边界、app/bootloader芯片头、Secure Boot和Flash Encryption状态。既有五块展示/登记样板禁止写入。没有erase_chip或任意shell接口。每次写入后都必须重新备份才能再次写；代理重连也需重新建立备份状态。

完整备份、烧录镜像与日志只存同事电脑的 `%USERPROFILE%\AIToyRemoteUsbEvidence\`，其中可能包含NVS等私密内容，不要把该目录上传代码仓库。全片备份可能耗时较长；云端收到的只是元数据和哈希，不会自动上传备份正文。

校验通过只表示字节写入一致；启动、音频、唤醒、网络、OTA/WS、实际对话仍要现场验收。烧录程序不自动创建云记录，不修改共享agent，不更改机器狗动作或生产云配置。

## 4. 断开

同事在代理窗口按Ctrl+C，或云端执行：

```bash
python3 remote_usb.py disconnect --session colleague-aitoy
```

会话socket自动清理。工具不自动删除同事的私密备份。若同名会话已存在，程序拒绝覆盖，不会自动杀掉其他会话。

## 本次验证边界

- 8项离线写入规则测试通过：MAC/芯片/容量不符、展示板、SHA错误、越界、扇区擦除重叠、未授权操作、只读与会话路径保护。
- 负责人电脑→云主机→负责人电脑代理的真实SSH调度测试通过：status返回、非法操作拒绝、disconnect和socket清理。测试未打开任何串口，未烧录。
- 同事电脑还没有启动本包；其真实USB识别、备份和写入尚未验证。不能把本次通信测试当作实际远程烧录已经成功。
- 智控台访问独立使用SSH本地转发8002的方案，与USB代理会话互不替代。
