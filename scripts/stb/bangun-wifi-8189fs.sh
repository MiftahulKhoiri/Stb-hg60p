#!/bin/bash
# Bangun & pasang driver WiFi RTL8189FTV (8189fs) untuk kernel yang sedang jalan di STB.
# Perlu internet (LAN) dan waktu sekitar 7 menit. Ulangi setelah setiap update kernel.
set -euo pipefail
trap 'echo "GAGAL di baris $LINENO" >&2' ERR
[ "$(id -u)" = 0 ] || { echo "jalankan sebagai root" >&2; exit 1; }
D=/usr/src/rtl8189fs; K=$(uname -r)
[ -d "/lib/modules/$K/build" ] || { echo "header kernel $K tidak ada" >&2; exit 1; }
if [ -d $D/.git ]; then git -C $D pull -q --ff-only || echo "Sumber tidak diperbarui, memakai yang ada"
else git clone -q --depth 1 -b rtl8189fs https://github.com/jwrdegoede/rtl8189ES_linux $D; fi
cd $D; git log -1 --format='sumber %h %cs %s'
make -s clean ARCH=arm64 KSRC="/lib/modules/$K/build" >/dev/null 2>&1 || true
make -j3 ARCH=arm64 CROSS_COMPILE= KVER="$K" KSRC="/lib/modules/$K/build" modules
strip --strip-debug 8189fs.ko
install -D -m644 8189fs.ko "/lib/modules/$K/updates/8189fs.ko"; depmod -a "$K"
modprobe 8189fs
echo "SELESAI - cek dengan: nmcli device"
