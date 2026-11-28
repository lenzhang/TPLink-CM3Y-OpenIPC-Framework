#!/bin/sh
# Rebuild atbm603x_wifi_usb.ko for the OpenIPC CT3CY / CM3Y 4.9.84 kernel.
# This script does not vendor the kernel or the toolchain; it fetches them.
#
# Expected layout after fetch (override with env vars if you already have them):
#   $WORKDIR/linux-ssc335-CT3CY     Linux 4.9.84 tree + this kernel.config
#   $WORKDIR/toolchain              OpenIPC SigmaStar infinity6b0 toolchain
#   $WORKDIR/atbm-wifi              openipc/atbm-wifi @ 5a0a920 + our patch
set -eu

WORKDIR=${WORKDIR:-$(pwd)/build}
KERNEL_DIR=${KERNEL_DIR:-$WORKDIR/linux-ssc335-CT3CY}
TC_DIR=${TC_DIR:-$WORKDIR/toolchain}
DRIVER_DIR=${DRIVER_DIR:-$WORKDIR/atbm-wifi}
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

ATBM_REPO=${ATBM_REPO:-https://github.com/openipc/atbm-wifi.git}
ATBM_REF=${ATBM_REF:-5a0a920}
# Kernel: use the tree that was built for TalusL/OpenIPC-CT3CY (Linux 4.9.84,
# infinity6b0-ssc009a.config). OpenIPC's linux tarball is:
#   https://github.com/openipc/linux/archive/${OPENIPC_KERNEL}.tar.gz
# The exact snapshot used in this bring-up was labeled linux-ssc335-CT3CY.
# If you already extracted it from a CT3CY firmware build, point KERNEL_DIR at it.
LINUX_URL=${LINUX_URL:-}
TOOLCHAIN_URL=${TOOLCHAIN_URL:-https://github.com/OpenIPC/firmware/releases/download/toolchain/toolchain.sigmastar-infinity6b0.tgz}

CROSS=${CROSS:-arm-openipc-linux-musleabihf-}
JOBS=${JOBS:-$(nproc 2>/dev/null || echo 4)}

mkdir -p "$WORKDIR"
cd "$WORKDIR"

if [ ! -d "$TC_DIR/bin" ]; then
	echo "Fetching OpenIPC toolchain..."
	curl -L "$TOOLCHAIN_URL" -o "$WORKDIR/toolchain.sigmastar-infinity6b0.tgz"
	mkdir -p "$TC_DIR"
	tar -xzf "$WORKDIR/toolchain.sigmastar-infinity6b0.tgz" -C "$TC_DIR" --strip-components=1
fi
export PATH="$TC_DIR/bin:$PATH"
export STAGING_DIR="$TC_DIR"

if [ ! -d "$KERNEL_DIR" ]; then
	if [ -n "$LINUX_URL" ]; then
		echo "Fetching kernel from $LINUX_URL ..."
		curl -L "$LINUX_URL" -o "$WORKDIR/linux.tgz"
		mkdir -p "$KERNEL_DIR"
		tar -xzf "$WORKDIR/linux.tgz" -C "$KERNEL_DIR" --strip-components=1
	else
		echo "KERNEL_DIR $KERNEL_DIR is missing."
		echo "Point KERNEL_DIR at a Linux 4.9.84 SSC335 (CT3CY) tree, or set LINUX_URL."
		echo "Then copy $SCRIPT_DIR/kernel.config to \$KERNEL_DIR/.config and run:"
		echo "  make -C \$KERNEL_DIR ARCH=arm CROSS_COMPILE=$CROSS olddefconfig modules_prepare"
		exit 1
	fi
fi

if [ ! -f "$KERNEL_DIR/include/generated/autoconf.h" ] && [ ! -f "$KERNEL_DIR/include/config/auto.conf" ]; then
	if [ ! -f "$KERNEL_DIR/.config" ]; then
		cp "$SCRIPT_DIR/kernel.config" "$KERNEL_DIR/.config"
	fi
	make -C "$KERNEL_DIR" ARCH=arm CROSS_COMPILE="$CROSS" olddefconfig modules_prepare
fi

if [ ! -d "$DRIVER_DIR/.git" ]; then
	git clone "$ATBM_REPO" "$DRIVER_DIR"
	git -C "$DRIVER_DIR" checkout "$ATBM_REF"
	# The upstream tree at this ref still needs two pointer casts to build
	# as a module against this 4.9.84 kernel (see the patch).
	git -C "$DRIVER_DIR" apply "$SCRIPT_DIR/0001-cast-mgmt-queue-pointers.patch"
fi

if [ -f "$SCRIPT_DIR/atbm-wifi.config" ]; then
	cp "$SCRIPT_DIR/atbm-wifi.config" "$DRIVER_DIR/.config"
fi

# The in-tree build.sh is written for mips; call make directly for arm/SSC335.
make -C "$KERNEL_DIR" ARCH=arm CROSS_COMPILE="$CROSS" \
	M="$DRIVER_DIR" -j"$JOBS" modules

# Prefer a stripped module (the unstripped build is ~10 MiB).
KO=$(find "$DRIVER_DIR" -name atbm603x_wifi_usb.ko | head -n 1)
if [ -z "$KO" ]; then
	echo "Build finished but atbm603x_wifi_usb.ko was not found."
	exit 1
fi
"${CROSS}strip" --strip-unneeded "$KO" || true
cp -v "$KO" "$SCRIPT_DIR/atbm603x_wifi_usb.ko"
echo "Built $SCRIPT_DIR/atbm603x_wifi_usb.ko"
ls -l "$SCRIPT_DIR/atbm603x_wifi_usb.ko"
