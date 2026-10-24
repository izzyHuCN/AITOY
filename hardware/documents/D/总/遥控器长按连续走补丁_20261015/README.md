# 遥控器"长按连续走"补丁（2026-10-15）

## 这是什么

用户需求：前进/后退/左转/右转按住时**不间断续走**（原来是"按一下走一下"），松手即停；连续同键在狗端不换曲，BGM 自然衔接。

基于本目录上级 `机械狗最终版_实体遥控与网页操控/ToyDogRemote/` 只改了一个文件（`ToyDogRemote.ino`，`pollKeys()` 尾部追加约 20 行），差异见 `长按连续走.patch`（22 行）。

## 文件

| 文件 | 说明 |
|---|---|
| `ToyDogRemote.ino.bin` | **已编译好的应用固件**，sha256 `635d52e1394a9fdcd6b999405222b0301f624ef1725e2feeb553a89fa08295f4`，1510688 B |
| `ToyDogRemote.ino` | 打过补丁的完整源码（其余文件与工程原版相同） |
| `长按连续走.patch` | 与原版的差异（unified diff） |

## 烧录（ESP32-S3 + USB-TTL）

1. 接线：TTL 的 TX→板 RX(GPIO44)、RX→板 TX(GPIO43)、GND 共地（板自供电时不接 3.3V）；
2. 进下载模式：按住 BOOT → 点按 EN → 松开 BOOT；
3. 应用写 `0x10000`：
   ```
   python -m esptool --chip esp32s3 -p <串口> -b 460800 --before no_reset --after no_reset \
     write_flash 0x10000 ToyDogRemote.ino.bin
   ```
   （分区方案 `app3M_fat9M_16MB` 不变时只写应用即可；写完后按一下 EN 启动。）
4. 或按工程原流程自行编译（把 `ToyDogRemote.ino` 覆盖回 `ToyDogRemote/` 后用你的构建脚本）。

## 未实测

补丁**未在实体上验证过长按行为**（编译通过、逻辑已审阅）。实机验收点：按住前进 5 秒应连续行走、松开只多走至多一段；长按期间音乐不重头。
