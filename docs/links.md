# Useful upstream links

Collected 2026-11-22, updated 2026-11-29. These are public references used
during the CM3Y OpenIPC bring-up. Firmware binaries are **not** stored in
this repository; download them from the upstream release pages.

## Firmware

- OpenIPC CT3CY programmer image (7,540,736 B, md5 `342eb099b6b06dd38540d763c0c416c8`):
  https://github.com/TalusL/OpenIPC-CT3CY/releases/download/image/openipc-CT3CY-full.bin
- OpenIPC CT3CY split packages / U-Boot (latest tag):
  https://github.com/TalusL/OpenIPC-CT3CY/releases/tag/latest
- Repository: https://github.com/TalusL/OpenIPC-CT3CY
- Official OpenIPC SSC335 guide (8 MiB / 16 MiB NOR notes):
  https://openipc.org/cameras/vendors/sigmastar/socs/ssc335
- Official OpenIPC images (`openipc-ssc335-nor-lite.bin` / `openipc-ssc335-nor-ultimate.bin`):
  https://github.com/OpenIPC/firmware/releases/tag/image
- OpenIPC nightly/latest split packages (`openipc.ssc335-nor-lite.tgz` / `ultimate.tgz`):
  https://github.com/OpenIPC/firmware/releases/tag/latest
- OpenIPC SigmaStar toolchain (infinity6b0):
  https://github.com/OpenIPC/firmware/releases/download/toolchain/toolchain.sigmastar-infinity6b0.tgz
- AltoBeam USB Wi-Fi driver: https://github.com/openipc/atbm-wifi

## Tutorials and hardware notes (CT3CY / related shells)

These discuss the telecom CT3CY or TL-IPC43AN-4, not this Hejiaqin CM3Y, but
the shell and some GPIO notes overlap.

- Enshan: flashing CT3CY with TL-IPC43AN-4 V4.0 (includes a partition table):
  https://www.right.com.cn/forum/thread-8494397-1-1.html
- mydigit: flashing OpenIPC to CT3CY with a programmer:
  https://www.mydigit.cn/thread-599745-1-1.html
- mydigit: CT3CY teardown and experiments (SSC335 / SC3335):
  https://www.mydigit.cn/thread-501855-1-1.html
- Enshan: CT-3CY programmer flashing: https://www.right.com.cn/forum/thread-8490210-1-1.html
- Enshan: CT3CY flash questions (SSC327 variant fails to start the sensor):
  https://www.right.com.cn/forum/thread-8464955-1-1.html
- OpenIPC-CT3CY PR #1 (some lots: sensor I2C timeout, no picture):
  https://github.com/TalusL/OpenIPC-CT3CY/pull/1
- mydigit CT3CY teardown: https://www.mydigit.cn/thread-364094-1-1.html
- mydigit TL-IPC43AN-4 teardown (SSC327, 8 MiB SPI):
  https://www.mydigit.cn/thread-304025-1-1.html
- mydigit CM3Y focus / disassembly notes:
  https://www.mydigit.cn/thread-419177-1-1.html

## OpenIPC usage

- Web interface: https://github.com/OpenIPC/wiki/blob/master/en/web-interface.md
- RTSP / Frigate: https://github.com/OpenIPC/wiki/blob/master/en/howto-frigate-integration.md
- majestic configuration (including ONVIF):
  https://github.com/OpenIPC/wiki/blob/master/en/majestic-config.md
