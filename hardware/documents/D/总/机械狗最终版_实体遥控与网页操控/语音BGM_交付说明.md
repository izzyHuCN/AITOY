# 机械狗全程纯音乐 BGM · Wi-Fi OTA 版

2026-10-15。按最新要求，动作全程播放纯音乐，完成、停止和故障均不口播。音频直接内置在应用程序中，可从已有双 OTA 固件通过 Wi-Fi 更新，无需新增音频分区或串口写入音频。

## 现在怎样播放

- 动作真正开始后播放对应纯音乐，音乐短于动作时循环，动作完成时停止。
- 同一个动作有多首配乐时，每次执行选择一首，按列表顺序轮换；不同动作分别计数，重启从第一首开始。
- 运行中再次短按同键，保留原动作队列；当前音乐继续，下一段动作真正执行时才换曲。队列满或命令被拒绝时不换曲。
- 新动作、停止、刹车、释放与 OTA 上传可打断旧音乐。停止／故障只用相应纯音乐提示，不播放成功语音。
- 正常完成后不播 R1 结束语。R1 原音和母版仍在原试听目录保存。

## 动作与音乐

| 动作／按键 | 配乐顺序 |
|---|---|
| 前进 `w` | walk_loop → walk_loop_alt-A1 → 循环 |
| 后退 `x` | walk_loop → walk_loop_alt-A1 → 循环；与前进分别计数 |
| 左／右转 `l` / `d` | turn_loop |
| 左／右翻滚 `L` / `R` | roll_loop |
| 前／后翻滚 `f` / `k` | roll_loop |
| 打招呼 `g` | turn_loop |
| 撒尿 `u` | pee_loop |
| 倒立 `h` | handstand_7s_loop；音乐长度不限制动作时间 |
| 蛙跳 `j` | frogJump_loop |
| 锻炼 `t` | exercise_prep_loop → exercise_body_loop → exercise_peak_loop → exercise_finish → 循环 |
| 手动复位 `r` | complete 短纯音乐提示 |

全名为 `bgm_名称.wav`。原素材中左右翻滚、打招呼、复位是 pending，本次复用 roll、turn、complete 补齐。锻炼四段按本次要求逐次轮换，每次按键只选一首。loop／oneshot 为同一首音乐的不同导出，只选循环版；预留舞蹈没有增加为动作。

实际用到的 14 份纯音乐覆盖 14 个动作槽位与停止／故障提示。内置规格为 24kHz 单声道 Opus、20kbps，总音频约 460KB，以适配现有 0x1F0000 应用槽。WAV 母版未修改。数据索引与校验见 `动作音频/embedded-manifest.json`；`动作音频/manifest.json` 与原映射仅作完整素材归档。

## 用 Wi-Fi OTA 烧录

**上传文件：`WiFi_OTA固件/ToyDog_BGM_MusicOnly_OTA.bin`。只上传这个应用镜像。当前应用 2017744 字节，现有 OTA 槽剩余 13872 字节；后续增加功能需再次核对编译容量。** 音乐已经在文件内，无需另传数据文件，也不需要更新分区表。

1. 电脑与机械狗连接同一个局域网。让狗停止动作、归中后空闲约 3 秒，原工程会进入 Wi-Fi OTA 窗口；也可由现有 BLE／串口控制发送 `o` 开启／续期窗口。
2. 双击本目录 `WiFi_OTA烧录.cmd`，输入狗的 Wi-Fi IP。直接回车会尝试当前工程配置的 mDNS 名称。优先使用狗串口／路由器显示的 IP。
3. 上传器使用当前工程 `LocalSecrets.h`／`NetworkConfig.h` 的 OTA 密码；若在设备上另设过密码，需使用设备现有密码。
4. 等上传完成并自动重启，再测试动作音乐。上传过程中沿用原工程的电机释放与输入隔离。

命令行也可运行：

```powershell
python -X utf8 tools/upload_music_ota.py --ip 机械狗实际IP
```

指定现有设备的密码可加 `--password`；默认从工程本地配置读取。`--dry-run` 只检查固件及校验值，不连接设备。上传失败时核对同网、OTA 窗口、现有密码，以及 Python 的局域网防火墙权限。

此流程要求设备已经运行支持 ArduinoOTA 的双分区固件，这是当前项目原有功能。`merged.bin`、`partitions.bin` 和 `embedded_bgm.bin` 均不是 ArduinoOTA 的上传文件；merged 镜像仅供需要串口完整恢复时使用。

## 后续修改与验收

- 纯音乐设置：`ToyDogUnified/src/services/ActionAudioSettings.h`，`ENDING_VOICE=false`。
- 音乐列表：`tools/build_action_audio.py` 的 choices。换素材后先重建映射，再运行 `tools/build_embedded_bgm.py`，然后编译。
- 音量：`DogMedia.h` 的 `BGM_VOLUME_PERCENT`，默认 35%。
- 完整重新编译：运行 `编译最终工程.ps1`。脚本会自动核对应用内含全部音乐，并导出 WiFi_OTA固件。

上板验收：

1. 串口 115200，启动应显示 `[AUDIO] embedded instrumental BGM ready (application OTA)`。
2. 连续执行前进，应在两首音乐间轮换；第一次后退仍用自己的第一首。运行中同键排队不重启当前音乐。
3. 锻炼每次执行分别选 prep、body、peak、finish；正常完成不口播。
4. 播放期间发 `q`／`b`／`s`，应收住音乐；新动作开始后播放自己的配乐。

已验证：全部内置音乐逐帧解码与时长、轮换／打断／完成／故障、无音频分区读取、原动作／电机／ADC／归中／遥控器文件校验，以及 ESP32-S3 编译和应用容量。镜像大小与 SHA256 在 `验证记录/音频固件镜像.json`，音频检查在 `验证记录/动作音频验证.json`。未自动烧录、未进行实机喇叭或动作验收。

来源署名见 `动作音频/署名与许可说明.md`，保留其中的 CC BY 署名信息。
