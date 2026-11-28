# Drivers

## AltoBeam ATBM USB Wi-Fi (`atbm/`)

The CM3Y v2.0 board uses an AltoBeam USB Wi-Fi adapter (USB ID `007a:8888`,
chip reports AresB, driver module name `atbm603x_wifi_usb`). It is **not**
the RTL8188FU that many CT3CY write-ups assume.

- Source: [openipc/atbm-wifi](https://github.com/openipc/atbm-wifi) at commit `5a0a920`.
- License: GPL (see the upstream tree). Do not treat this module as MIT.
- Toolchain: [toolchain.sigmastar-infinity6b0.tgz](https://github.com/OpenIPC/firmware/releases/download/toolchain/toolchain.sigmastar-infinity6b0.tgz)
- Kernel: Linux 4.9.84 for SSC335, configured like the TalusL CT3CY image
  (`infinity6b0-ssc009a.config`). A copy of the `.config` used in this
  bring-up is `atbm/kernel.config`. This repository does **not** vendor the
  kernel or the toolchain (together they are hundreds of megabytes).
- Patch: `atbm/0001-cast-mgmt-queue-pointers.patch` adds two `char *` casts
  so the tree builds as a module against this kernel.
- Prebuilt (stripped) module: `atbm/atbm603x_wifi_usb.ko`
  (md5 `9532b431e927cbecce5e42c193a932eb`).

The factory `atbm603x.ko` oopsed (`v7_dma_inv_range`) on OpenIPC. The
OpenIPC `ssw101b_wifi_usb.ko` only aliases `1b20:8888` and hung this board.
Build with `atbm/build-cm3y.sh` if you need to rebuild.

Install on the camera:

```
cp atbm603x_wifi_usb.ko /lib/modules/4.9.84/extra/
# then use overlay/etc/init.d/S34WIFI (GPIO14 is active HIGH on CM3Y)
```

Join a 2.4 GHz network with U-Boot env (do not commit the values):

```
fw_setenv wlanssid 'YourSSID'
fw_setenv wlanpass 'YourPassphrase'
# S99WLAN0 runs ifup wlan0 on boot
```

## SC3335 MIPI sensor (`sensor/`)

The TalusL OpenIPC-CT3CY image ships a custom `sc3335.ko` that programs the
sensor interface as a **parallel** bus. On this board the SC3335 is MIPI
2-lane, with PWDN/RESET on `PAD_SR_IO12/13`. The parallel driver never
configures CSI, so there is no picture.

The fix is the upstream OpenIPC `sensor_sc3335_mipi.ko` from the
`openipc.ssc335-nor-ultimate` package
([OpenIPC firmware latest](https://github.com/OpenIPC/firmware/releases/tag/latest)),
md5 `ad02045cd7877692ec13380468f40eb2`. `overlay/usr/bin/load_sigmastar`
loads it by default (`insmod ... chmap=1`). To force the original parallel
driver (not useful on this board): `fw_setenv sensor_pad pwm`.

Copy the module to `/lib/modules/4.9.84/sigmastar/sensor_sc3335_mipi.ko`.
