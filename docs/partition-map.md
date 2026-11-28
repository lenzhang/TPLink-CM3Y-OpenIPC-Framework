# Factory flash partition map (CM3Y v2.0)

SoC: SigmaStar SSC335. Factory SPI NOR was a 16 MiB XMC XM25QH128A (this
bring-up later used a Winbond W25Q128 as a replacement). The map below was
read from the factory image's TP Header at offset `0x60000` (magic `0x55AA`,
9 big-endian offset/size entries) and checked against data / `0xFF`
boundaries.

This is documentation only. Do **not** flash a factory dump from this
repository (no dump is included). Keep your own verified dumps private:
they contain the MAC address, device identifiers, and other secrets.

| Offset | Size | End | Contents |
|---|---|---|---|
| `0x000000` | `0x2F000` (188 KiB) | `0x02F000` | IPL (IPL_CUST at `0x7000`, MXPT at `0xA000`, embedded U-Boot uImage at `0xB000`) |
| `0x02F000` | `0x1000` (4 KiB) | `0x030000` | Factory identity / MAC (`M1CT` + JSON). Preserve in a private backup. |
| `0x030000` | `0x10000` (64 KiB) | `0x040000` | Factory resources (`CM3Y_2.0`); gzip+tar of ISP calibration, OEM data, Hejiaqin DM config (`flash_size: 16`) |
| `0x040000` | `0x10000` (64 KiB) | `0x050000` | NVMP-CONFIG (encrypted; a copy also sits at `0x48000`) |
| `0x050000` | `0x10000` (64 KiB) | `0x060000` | U-Boot uImage (XZ, UBT1501, 2021-01-05) |
| `0x060000` | `0x200` (512 B) | `0x060200` | TP Header (`0x55AA`, string `CM3X X.0`, 9-part table) |
| `0x060200` | `0x18EE00` | `0x1EF000` | Kernel uImage, Linux-4.9.84, load `0x20008000` |
| `0x1EF000` | `0x5E1000` | `0x7D0000` | Rootfs. Header `7a7365bf` (`zse`); TP-Link obfuscated squashfs-xz. Not a plain unsquashable image. |
| `0x7D0000` | `0x7B0000` | `0xF80000` | Unused (`0xFF`), the extra space of the 16 MiB chip vs an 8 MiB layout |
| `0xF80000` | `0x80000` (512 KiB) | `0x1000000` | JFFS2 little-endian (certs, device.cfg, logs) |

There is no stored U-Boot env partition on the factory image. Compiled defaults
include `bootdelay=0`, `baudrate=115200`, and a `bootcmd` that probes SPI,
reads 3 MiB, and `bootm`s past a 0x200 header.

## OpenIPC CT3CY image layout (what you flash)

The TalusL OpenIPC-CT3CY programmer image is 7,540,736 bytes and uses the
usual OpenIPC 8 MiB-style layout:

- boot 256 KiB at `0x0`
- env 64 KiB at `0x40000`
- kernel 2048 KiB at `0x50000`
- rootfs `${rootmtd=5120k}` at `0x250000`
- remainder `rootfs_data`

To program a 16 MiB chip: pad the image with `0xFF` to 16,777,216 bytes, then
`flashrom` write + verify. Do not write the unpadded 7.54 MiB file, and do
not pad with `0x00`.
