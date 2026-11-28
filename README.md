# TPLink-CM3Y-OpenIPC-Framework

OpenIPC bring-up for the 和家亲 (China Mobile Hejiaqin) CM3Y v2.0 PTZ camera
(SigmaStar SSC335 + SC3335) — 和家亲 CM3Y 摄像头刷 OpenIPC 的适配。

## English summary

This repository records how a 和家亲 CM3Y v2.0 pan-tilt camera was moved from
the stock, cloud-bound firmware to [OpenIPC](https://openipc.org/), using the
TalusL [OpenIPC-CT3CY](https://github.com/TalusL/OpenIPC-CT3CY) image as a
base and then patching the parts that differ on this Hejiaqin board.

What works after the overlay in this tree is applied: RTSP (H.264 2304×1296
plus audio), the OpenIPC web UI, 2.4 GHz Wi-Fi (AltoBeam ATBM USB), Ethernet,
GPIO PTZ, IR night vision with automatic day/night switching, and a steady
(non-blinking) status LED.

What you will **not** find here: camera passwords, Wi-Fi passphrases or SSIDs,
device keys/tokens, MAC addresses, serial numbers, factory flash dumps, or
full OpenIPC image binaries. Get the CT3CY image from the [upstream
release](https://github.com/TalusL/OpenIPC-CT3CY/releases/download/image/openipc-CT3CY-full.bin).

Scripts and notes written for this bring-up are MIT-licensed. The AltoBeam
Wi-Fi driver is GPL; the prebuilt `atbm603x_wifi_usb.ko` and its compile
patch follow that license. Other OpenIPC / vendor components keep their
upstream licenses. See `LICENSE`.

Known gaps: IR illuminator and IR-cut share GPIO 16; there is no PTZ homing;
ISP tuning is the OpenIPC default; ONVIF is enabled in the config but
untested. Different production lots of “CM3Y” may use another SoC, sensor,
flash size, or Wi-Fi chip — confirm the hardware before flashing.

---

## 这是什么

这是一台 **和家亲（中国移动）CM3Y v2.0** 云台摄像头的 OpenIPC 适配记录和落地文件。它和网上更常见的电信版 CT3CY 外壳很像，所以底板用的是 TalusL 的 [OpenIPC-CT3CY](https://github.com/TalusL/OpenIPC-CT3CY) 整包，但和家亲这台在闪存容量、Wi-Fi 芯片和若干 GPIO 极性上并不相同，需要额外适配。

刷完以后可以当一台普通的局域网摄像头用：标准 RTSP、网页预览、有线或 2.4 GHz Wi-Fi、云台、红外夜视和白天/黑夜自动切换，不依赖厂商云账号。

本仓库只包含适配用的脚本、配置、构建说明，以及已经编好的两个内核模块。完整固件请到上游下载，原厂 dump 也不放在这里。

## 硬件

本机实测配置如下（不同批次可能不一样，拆机后请先核对丝印）：

| 项目 | 规格 |
|---|---|
| 型号 | 和家亲 CM3Y v2.0 云台机 |
| 主控 | SigmaStar（星宸）SSC335，单核 ARM Cortex-A7，Infinity6B0 |
| 内存 | 64 MB |
| 闪存 | 16 MB SPI NOR。出厂为 XMC XM25QH128A，本机适配时换成了 Winbond W25Q128 |
| 传感器 | SmartSens（思特威）SC3335，300 万像素，MIPI 2-lane，主码流 2304×1296 |
| Wi-Fi | AltoBeam（阿尔特贝姆）USB 网卡，USB ID `007a:8888`，仅 2.4 GHz（不是很多 CT3CY 帖子里的 RTL8188FU） |
| 其它 | 百兆有线网口、麦克风和喇叭、水平/垂直步进电机、红外滤光片 + 红外补光、红绿双色状态灯、复位键 |

64 MB 内存只够跑视频流和轻量脚本，不适合在摄像头本地做 AI 识别。

## GPIO 对照

| 功能 | GPIO | 说明 |
|---|---|---|
| 红外滤光片 + 红外补光 | 16 | 同一引脚，高电平开红外灯并切到夜视光路，没有单独的亮度 PWM |
| Wi-Fi 电源 | 14 | **高电平有效**（和 CT3CY OpenIPC 脚本里的 `gpio clear 14` 相反） |
| 状态灯绿 | 76 | `PAD_PM_LED0`，高电平亮。出厂会被网口驱动复用成活动指示灯 |
| 状态灯红 | 77 | `PAD_PM_LED1`，高电平亮。和绿灯做在同一个双色管里 |
| 云台水平 | 44, 45, 46, 47 | `gpio-motors` 的 X 轴 |
| 云台垂直 | 61, 78, 79, 80 | Y 轴；正方向是向下 |
| 复位键 | 66 | — |
| 喇叭使能（majestic） | 160 | 见 `overlay/etc/majestic.yaml` 的 `speakerPin` |

传感器复位/掉电在 `PAD_SR_IO12/13`（出厂 `[sc3335_MIPI]` 配置），不要改成 PWM0/1，否则 I2C 会超时。

## 仓库结构

```
overlay/     摄像头上实际在用的配置和脚本（按目标路径摆放）
drivers/     Wi-Fi / 传感器模块、补丁和构建说明（不含完整内核和工具链）
scripts/     同上脚本的副本，外加早期的关灯脚本和一份 expect 示例
docs/        脱敏后的适配笔记、分区表和上游链接
```

把 `overlay/` 按相对路径拷到摄像头的根文件系统即可。两个 `.ko` 在 `drivers/` 里，拷贝目标见下文。

## 刷机（CH341A、换 W25Q128、CT3CY 镜像）

1. **先备份，且只放在你自己手里。** 用编程器把 16 MB 整片读三次，校验和必须一致。原厂分区里有 MAC、设备标识和密钥，不要发到网上，本仓库也不会收这些文件。分区含义见 [`docs/partition-map.md`](docs/partition-map.md)。
2. **确认芯片和电压。** 这是 3.3 V 的 16 MB 料（XM25QH128A 或 W25Q128），夹具直接接 CH341A，不要加 1.8 V 转接板。红线对 1 脚（圆点）。夹着读的时候摄像头不要上电。读不稳就换线、重夹，或把芯片拆下来；本机最后是换成 W25Q128 再写的。
3. **下载上游镜像，不要用本仓库里不存在的二进制。**
   - 镜像：[openipc-CT3CY-full.bin](https://github.com/TalusL/OpenIPC-CT3CY/releases/download/image/openipc-CT3CY-full.bin)（7,540,736 字节，md5 `342eb099b6b06dd38540d763c0c416c8`）
   - 仓库：https://github.com/TalusL/OpenIPC-CT3CY
4. **按 16 MB 填 0xFF 再写。** 不要直接把 7.54 MB 的文件交给 flashrom（它要求镜像大小等于芯片容量），也不要用 0x00 填充。

   ```sh
   dd if=/dev/zero bs=16777216 count=1 | tr '\0' '\377' > openipc-CT3CY-16m-padded.bin
   dd if=openipc-CT3CY-full.bin of=openipc-CT3CY-16m-padded.bin conv=notrunc
   flashrom -p ch341a_spi -w openipc-CT3CY-16m-padded.bin
   flashrom -p ch341a_spi -v openipc-CT3CY-16m-padded.bin
   ```

5. 焊回或装回芯片后上电，在局域网里找 OpenIPC 设备（主机名常见为 `openipc-ssc335`）。用浏览器打开 `http://<摄像头IP>/`，用户名 `root`。这个 2025 年的 CT3CY 包仍带有公开的默认密码，**第一次登录请立刻改掉**。如需和机身标签一致，再把有线 MAC 改回标签上的值（不要把该值写进公开仓库）。
6. 失败或没有画面：用你私有的原厂 16 MB dump 整片写回（不用再填充）。

官方通用包 `openipc-ssc335-nor-lite.bin` / `ultimate` 也可以在 SSC335 上启动，但没有 CT3CY 这份的云台等补丁，所以第一刀仍建议用 TalusL 的 CT3CY 整包。

## 传感器 MIPI 驱动

CT3CY 镜像自带的 `sc3335.ko` 把接口配成了并行总线，不会初始化 MIPI CSI，所以这台机器会黑屏。解决办法：

1. 把 [`drivers/sensor/sensor_sc3335_mipi.ko`](drivers/sensor/sensor_sc3335_mipi.ko)（来自 OpenIPC `ssc335-nor-ultimate` 包，md5 `ad02045cd7877692ec13380468f40eb2`）拷到摄像头的 `/lib/modules/4.9.84/sigmastar/`。
2. 使用本仓库的 [`overlay/usr/bin/load_sigmastar`](overlay/usr/bin/load_sigmastar)。它默认加载 MIPI 模块；只有在执行过 `fw_setenv sensor_pad pwm` 时才回退到原来的并行驱动（这台机器用不到）。

改完后主码流和抓图都是 2304×1296。

## Wi-Fi 驱动

1. 把 [`drivers/atbm/atbm603x_wifi_usb.ko`](drivers/atbm/atbm603x_wifi_usb.ko)（stripped，md5 `9532b431e927cbecce5e42c193a932eb`）拷到 `/lib/modules/4.9.84/extra/`。
2. 安装 [`overlay/etc/init.d/S34WIFI`](overlay/etc/init.d/S34WIFI)（`gpio set 14`，再 `insmod`）。并从 `/etc/modules` 去掉 `8188fu`（仓库里的 `overlay/etc/modules` 已是改好的版本）。
3. 加入你家的 2.4 GHz 网络（值不要提交到 git）：

   ```sh
   fw_setenv wlanssid 'YourSSID'
   fw_setenv wlanpass 'YourPassphrase'
   ```

   开机时 `S99WLAN0` 会执行 `ifup wlan0`。有线网口可以同时使用。

若需自己编译：不要把完整内核或工具链放进本仓库。按 [`drivers/README.md`](drivers/README.md) 和 [`drivers/atbm/build-cm3y.sh`](drivers/atbm/build-cm3y.sh) 从上游拉取：

- 驱动源码：https://github.com/openipc/atbm-wifi（本机构建用的是 `5a0a920`，外加 `0001-cast-mgmt-queue-pointers.patch`）
- 工具链：https://github.com/OpenIPC/firmware/releases/download/toolchain/toolchain.sigmastar-infinity6b0.tgz
- 内核：与 CT3CY 镜像相同的 Linux 4.9.84 / `infinity6b0-ssc009a.config` 树（构建时用过的 `.config` 在 `drivers/atbm/kernel.config`）

原厂 `atbm603x.ko` 在 OpenIPC 下会 oops；官方 `ssw101b_wifi_usb.ko` 对不准这个 USB ID，曾经把机器挂死。

## 白天 / 黑夜自动切换

这台机器没有光敏电阻，红外灯和滤光片又共用 GPIO 16，所以不能只用“画面变亮了就切回白天”——夜里一开补光，增益会立刻掉下去，逻辑会来回跳。

当前脚本 [`overlay/bin/day_night_switch.sh`](overlay/bin/day_night_switch.sh)（由 `S99DayNight` 启动）用 ISP 模拟增益（`isp_again`，1024 为 1 倍）判断：

| 方向 | 条件 | 默认阈值 |
|---|---|---|
| 白天 → 夜间 | 增益连续 3 次（每次间隔 5 秒，约 15 秒）≥ 阈值 | `NIGHT_GAIN=6144`（约 6 倍） |
| 夜间 → 白天 | 每 300 秒关掉红外约 4 秒再测；增益 < 阈值才切回白天，否则重新开灯 | `DAY_GAIN=2048`（约 2 倍） |

代价是夜里大约每 5 分钟画面会黑约 4 秒。`majestic.yaml` 里保留 `irCutPin1: 16`，`lightMonitor` 为 false，并且**不要**再写 `backlightPin: 76`（那是绿灯）。阈值可用环境变量覆盖。若天已经很暗却还不进夜视，把 `NIGHT_GAIN` 调低一些。

## 云台

```sh
# 环境变量（一般已在镜像里）：44 45 46 47 61 78 79 80
gpio-motors <水平步进> <垂直步进> <毫秒>
# 负值表示反向；垂直正方向是向下
```

断电后没有回中，也不记得当前位置。

## 状态灯

镜头旁边的红绿双色灯，出厂会被网口收发数据带着闪、并且变色。本仓库的 [`overlay/etc/init.d/S41STATUSLED`](overlay/etc/init.d/S41STATUSLED) 把 GPIO 76/77 收回来，默认绿灯常亮、不闪。重启后也保持这个状态。刚上电的前 10–15 秒脚本还没跑起来，灯仍可能闪几下。

```sh
fw_setenv status_led off;    /etc/init.d/S41STATUSLED restart   # 关
fw_setenv status_led green;  /etc/init.d/S41STATUSLED restart   # 绿灯常亮（默认）
fw_setenv status_led red;    /etc/init.d/S41STATUSLED restart   # 红灯常亮
fw_setenv status_led yellow; /etc/init.d/S41STATUSLED restart   # 红绿都亮，看起来偏黄
```

## 使用入口

把下面的 `<摄像头IP>` 和密码换成你自己的，不要把真实地址或密码写进仓库。

- 网页：`http://<摄像头IP>/`，用户 `root`
- 主码流：`rtsp://root:<密码>@<摄像头IP>:554/stream=0`
- 子码流：`…/stream=1`（默认配置里 `video1` 是关闭的，需要先在 majestic 里打开）
- ONVIF：配置里已打开、端口 80，**尚未对接 NVR 或 App 验证**

## 已知缺口

- **GPIO 16 同时控制红外滤光片和红外补光**，不能单独调灯，夜间探测亮度时必须短暂关灯。
- **云台不能自动回中**，断电后不知道镜头朝向。
- **画质是 OpenIPC 默认 ISP 参数**，没有移植原厂校准，颜色和夜间噪点可能不如原厂。
- **ONVIF 未实测**。这是精简版（lite）镜像，功能可能不完整。
- **真正关灯的长时间夜视** 还建议再看一眼；阈值如需微调，改 `day_night_switch.sh` 里的变量即可。
- 同名不同批次的硬件可能不一致，下一台要先确认芯片和传感器。

更细的过程记录见 [`docs/notes.md`](docs/notes.md)，上游链接见 [`docs/links.md`](docs/links.md)。

## 许可证

本仓库中由本次适配编写的脚本、配置和文档以 MIT 许可证发布，见 `LICENSE`。

上游组件保留各自的许可证，其中：

- AltoBeam / `atbm-wifi` 驱动及本仓库中的预编译 `atbm603x_wifi_usb.ko`、编译补丁为 **GPL**
- OpenIPC 固件、内核、工具链和 `sensor_sc3335_mipi.ko` 遵循其上游许可
- 镜像里的 SigmaStar 专有模块（mhal、ISP 固件等）仍属于原厂商许可，本仓库不重新分发完整固件包
