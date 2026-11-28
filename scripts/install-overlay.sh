#!/bin/sh
# Copy this tree's overlay onto a mounted camera rootfs, or into a staging dir.
# Example:
#   DEST=/mnt/camera-root ./scripts/install-overlay.sh
set -eu
DEST=${DEST:-}
if [ -z "$DEST" ]; then
	echo "Set DEST to the camera root (or a staging directory)."
	exit 1
fi
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)

install -d "$DEST/etc/init.d" "$DEST/usr/bin" "$DEST/bin" \
	"$DEST/lib/modules/4.9.84/extra" "$DEST/lib/modules/4.9.84/sigmastar"

install -m 0755 "$ROOT/overlay/etc/init.d/S34WIFI" "$DEST/etc/init.d/S34WIFI"
install -m 0755 "$ROOT/overlay/etc/init.d/S41STATUSLED" "$DEST/etc/init.d/S41STATUSLED"
install -m 0755 "$ROOT/overlay/etc/init.d/S99DayNight" "$DEST/etc/init.d/S99DayNight"
install -m 0755 "$ROOT/overlay/etc/init.d/S99WLAN0" "$DEST/etc/init.d/S99WLAN0"
install -m 0644 "$ROOT/overlay/etc/majestic.yaml" "$DEST/etc/majestic.yaml"
install -m 0644 "$ROOT/overlay/etc/modules" "$DEST/etc/modules"
install -m 0644 "$ROOT/overlay/etc/TZ" "$DEST/etc/TZ"
install -m 0755 "$ROOT/overlay/usr/bin/load_sigmastar" "$DEST/usr/bin/load_sigmastar"
install -m 0755 "$ROOT/overlay/bin/day_night_switch.sh" "$DEST/bin/day_night_switch.sh"
install -m 0644 "$ROOT/drivers/atbm/atbm603x_wifi_usb.ko" "$DEST/lib/modules/4.9.84/extra/atbm603x_wifi_usb.ko"
install -m 0644 "$ROOT/drivers/sensor/sensor_sc3335_mipi.ko" "$DEST/lib/modules/4.9.84/sigmastar/sensor_sc3335_mipi.ko"

# The earlier "LED always off" script must not run alongside S41STATUSLED.
rm -f "$DEST/etc/init.d/S41LEDOFF"

echo "Overlay installed under $DEST"
echo "On the camera, set Wi-Fi with fw_setenv wlanssid / wlanpass (do not record the values here)."
