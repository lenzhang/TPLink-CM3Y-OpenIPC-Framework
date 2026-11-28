# Bring-up notes (sanitized)

Working log for flashing OpenIPC onto a 和家亲 (China Mobile Hejiaqin) CM3Y
v2.0 PTZ camera and adapting the bits that differ from the telecom CT3CY
image. Secrets, MACs, serials, device keys, Wi-Fi credentials, and local
network addresses have been removed. Factory dumps and full firmware images
are not kept in this tree.

Dates are in Asia/Singapore (UTC+8).

## 1. What this camera is

- Board marking / model: CM3Y v2.0, marketed as a 和家亲 camera.
- SoC: SigmaStar SSC335 (single-core Cortex-A7, Infinity6B0).
- Sensor: SmartSens SC3335, 3 MP, MIPI 2-lane, I2C-1 address 0x30
  (8-bit 0x60), chip ID `0xcc1a` at `0x3107`/`0x3108`. Main stream 2304×1296.
- RAM: 64 MiB. SPI NOR: 16 MiB (factory XMC XM25QH128A; replaced with a
  Winbond W25Q128 in this bring-up).
- Wi-Fi: AltoBeam USB `007a:8888` (ATBM / SSW101 family, 2.4 GHz only). Not
  RTL8188FU.
- Also: 100 Mbit Ethernet, microphone and speaker, pan/tilt stepper motors,
  IR-cut + IR illuminator, bicolor status LED, reset button.

Public write-ups of successful flashes are almost all for the look-alike
telecom CT3CY (often 8 MiB flash and RTL8188FU). CM3Y is close enough to
use the TalusL OpenIPC-CT3CY image as a base, but several board details
must be changed (see below). Different production lots can use other SoCs
or sensors; confirm silkscreen before flashing.

## 2. Factory flash map

See [partition-map.md](partition-map.md). Important differences versus the
common 8 MiB CT3CY table:

- U-Boot sits at `0x50000` (64 KiB); the kernel starts at `0x60000`. The
  8 MiB “keep `0x0–0x7FFFF`, splice from `0x80000`” recipe would cut
  through this kernel.
- The factory identity / MAC page is at `0x2F000` (4 KiB), not `0x2D800`.
- JFFS2 is at the top of 16 MiB (`0xF80000`), not at `0x7E0000`.
- The factory rootfs uses a TP-Link `zse` obfuscation; it is not a plain
  squashfs. Do not publish carved rootfs or dumps — they hold identifiers
  and keys.

A TP-Link official firmware (for example TL-IPC43AN-4) is **not** a drop-in
for this board: pinmux, Wi-Fi, sensor, and partition layout differ, and
many TP-Link images are signed. OpenIPC is the practical path.

## 3. Flashing OpenIPC (CH341A + 16 MiB NOR)

Image used: TalusL `openipc-CT3CY-full.bin` (7,540,736 B, md5
`342eb099b6b06dd38540d763c0c416c8`), from the [upstream release](https://github.com/TalusL/OpenIPC-CT3CY/releases/download/image/openipc-CT3CY-full.bin).
Layout is the standard OpenIPC 8 MiB-style map (boot / env / kernel /
rootfs / rootfs_data). Lite-sized rootfs fits the default 5120 KiB rootfs
partition; leftover space becomes `rootfs_data`.

Procedure used in this bring-up:

1. Back up the factory chip privately (read three times, hashes must match,
   size 16,777,216). Keep the factory identity region and a full dump
   offline. Those files are intentionally not in this repo.
2. Confirm the package is 3.3 V (XM25QH128A / W25Q128). Use a CH341A
   without a 1.8 V adapter. Clip with the red wire on pin 1. Leave the
   camera unpowered while the clip is on. If reads are unstable, resolder
   or remove the chip; this unit used a replacement W25Q128.
3. Pad the 7.54 MiB image with `0xFF` (not `0x00`) to 16,777,216 bytes.
   `flashrom` wants the file size to equal the chip size. Example:

   ```
   dd if=/dev/zero bs=16777216 count=1 | tr '\0' '\377' > openipc-CT3CY-16m-padded.bin
   dd if=openipc-CT3CY-full.bin of=openipc-CT3CY-16m-padded.bin conv=notrunc
   flashrom -p ch341a_spi -w openipc-CT3CY-16m-padded.bin
   flashrom -p ch341a_spi -v openipc-CT3CY-16m-padded.bin
   ```

4. After first boot, change the default `root` password immediately (the
   2025 CT3CY package still ships with the well-known OpenIPC default).
   Restore the Ethernet MAC from the label on the camera if you care about
   keeping the printed address (`fw_setenv ethaddr ...` / the OpenIPC
   web UI). Do not publish the value.

If the board does not come up, write the private factory dump back (it is
already 16 MiB, no padding).

## 4. Sensor: MIPI driver, not the CT3CY parallel `sc3335.ko`

Stock wiring: PWDN/RESET on `PAD_SR_IO12/13` (the factory `[sc3335_MIPI]`
profile, `chmap=1`). Forcing the PWM0/1 pads makes I2C time out.

The CT3CY image's `sc3335.ko` sets `handle->sif_bus = 0` (parallel). mhal
then applies the parallel PWDN/RST pinctrl and never brings up CSI. The
fix is to install OpenIPC's `sensor_sc3335_mipi.ko` (from
`openipc.ssc335-nor-ultimate`, md5 `ad02045cd7877692ec13380468f40eb2`) as
`/lib/modules/4.9.84/sigmastar/sensor_sc3335_mipi.ko`, and to change
`load_sigmastar`'s `set_sensor()` so it loads that module unless
`fw_setenv sensor_pad pwm`. Result on this unit: VIF / RTSP / JPEG all
at 2304×1296.

An earlier attempt to binary-patch a factory sensor module was abandoned
once the upstream MIPI module worked.

## 5. Wi-Fi

- Power: GPIO14 **active high** (`wifi_enable=14`, `active_low=0` in the
  factory OEM config). The CT3CY OpenIPC script `S34WIFI` does
  `gpio clear 14`, which is wrong on this board. The replacement script
  does `gpio set 14`, waits 2 seconds, then `insmod`s
  `atbm603x_wifi_usb.ko`. `8188fu` was removed from `/etc/modules`.
- The factory `atbm603x.ko` oopsed (`v7_dma_inv_range`) under OpenIPC.
- OpenIPC `ssw101b_wifi_usb.ko` (USB alias `1b20:8888` only) hung the
  camera and needed a power cycle.
- Working module: built from [openipc/atbm-wifi](https://github.com/openipc/atbm-wifi)
  `@5a0a920` plus `drivers/atbm/0001-cast-mgmt-queue-pointers.patch`,
  against the CT3CY 4.9.84 kernel and the OpenIPC infinity6b0 toolchain.
  Stripped md5 `9532b431e927cbecce5e42c193a932eb`. Chip reports AresB
  (`chipver 0x49`).
- Association: `fw_setenv wlanssid ...` and `fw_setenv wlanpass ...`;
  `S99WLAN0` runs `ifup wlan0`. Do not commit those values. Wired Ethernet
  continues to work at the same time.

## 6. Day / night and IR

GPIO16 drives the IR-cut **and** the IR LEDs together (factory
`ir_cut_gpio = ir_led_gpio = 16`, no PWM, no light-dependent resistor).
There is no separate brightness control. `majestic.yaml` keeps
`nightMode.irCutPin1: 16`, leaves `lightMonitor` false, and must **not**
set `backlightPin` to 76 (that pin is the green status LED).

Automatic switching uses ISP analog gain (`localhost/metrics/isp?value=isp_again`,
1024 = 1×) because there is no photoresistor:

- Day → night: gain ≥ 6144 (~6×) for 3 consecutive 5-second checks
  (~15 s).
- Night → day: every 300 s the script forces GPIO16 low for 4 s (IR off),
  measures gain, and returns to day only if gain < 2048 (~2×); otherwise
  it turns IR back on. The visible cost is a ~4 s dark flash every 5
  minutes at night.

`/bin/day_night_switch.sh` is started by `S99DayNight`. A naive “IR on
means the scene is bright” check will flap; the probe exists to avoid that.
Forced tests with temporarily lowered thresholds switched in both
directions. A real lights-out test is still recommended; lower
`NIGHT_GAIN` if the unit stays in day mode in the dark.

## 7. Status LED

The LED next to the lens is a red/green bicolor diode: GPIO76 green
(`PAD_PM_LED0`), GPIO77 red (`PAD_PM_LED1`), active high. At boot the
SigmaStar EMAC driver muxes those pads to `PM_LED_MODE` (register
`0x0E_28` bits [5:4] = 01, physical `0x1F001CA0`), so the PHY
link/activity signals make the LED blink and change color with traffic.

`/etc/init.d/S41STATUSLED` exports both pins as GPIO (which returns the
pads to GPIO mode; the register reads `0x4000`) and drives a steady
color. Default is green. Persist with `fw_setenv status_led
green|red|yellow|off` and `/etc/init.d/S41STATUSLED restart`. An earlier
script, `scripts/S41LEDOFF`, only forced the LED off.

The LED can still flash for the first 10–15 seconds after power-on, before
the init script runs. Removing that would need a kernel/pinctrl change.

## 8. PTZ, audio, time

- Motors: `gpio-motors <pan> <tilt> <ms>` (negative = reverse). Env
  `gpio_motors` is `44 45 46 47 61 78 79 80`. Positive tilt is down. There
  is no homing; after a power loss the firmware does not know the lens
  position.
- Audio: microphone and speaker work with the majestic settings in the
  overlay (`speakerPin: 160`).
- Timezone written as `/etc/TZ` = `<+08>-8` (UTC+8). OSD uses the default
  date/time template.

## 9. Known gaps

- Night auto-switch was exercised with temporary thresholds, not yet with
  a long real-dark soak.
- ONVIF is turned on in `majestic.yaml` (`onvif.enabled: true`, port 80)
  but has not been tested against an NVR or a client app. This image is
  OpenIPC lite; ONVIF coverage may be incomplete.
- No PTZ homing / position memory across reboot.
- ISP / IQ uses OpenIPC defaults. The factory calibration data lives in
  the private dump and was not ported; color and night noise may be worse
  than stock.
- 64 MiB RAM is enough for streaming and light scripts, not for on-camera
  AI.
- Same model, different lots, may use another SoC, sensor, flash size, or
  Wi-Fi chip. Confirm before copying this overlay.
