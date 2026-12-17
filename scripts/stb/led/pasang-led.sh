#!/bin/bash
# Pasang pengaturan LED STB HG680P (Armbian ophub, dtb meson-gxl-s905x-p212).
# Lampu power: merah menyala terus, hijau berkedip mengikuti CPU.
# Lampu net  : hijau berkedip saat ada data WiFi. Saat kernel crash: kedua merah menyala.
# Pakai: sudo bash pasang-led.sh   lalu reboot. Batal: sudo bash pasang-led.sh --batal
set -euo pipefail
trap 'echo "GAGAL di baris $LINENO" >&2' ERR
gagal() { echo "BATAL: $*" >&2; exit 1; }
[ "$(id -u)" = 0 ] || gagal "jalankan dengan sudo"
cd "$(dirname "$(readlink -f "$0")")"
B=/boot/dtb/amlogic; ASLI=meson-gxl-s905x-p212.dtb; BARU=meson-gxl-s905x-p212-hg680p.dtb
CFG=(/boot/uEnv.txt /boot/extlinux/extlinux.conf)

if [ "${1:-}" = --batal ]; then
  for f in "${CFG[@]}"; do [ -f "$f" ] && sed -i "s#/dtb/amlogic/$BARU#/dtb/amlogic/$ASLI#" "$f"; done
  rm -f /etc/udev/rules.d/98-hg680p-led-izin.rules /etc/armbian-leds.conf
  echo "Dikembalikan ke dtb asli. Jalankan: reboot"; exit 0
fi

command -v dtc >/dev/null && command -v fdtoverlay >/dev/null || apt-get install -y -qq device-tree-compiler
[ -f $B/$ASLI ] || gagal "$B/$ASLI tidak ada"
# Overlay memakai phandle bank GPIO langsung: periph 0x15, AO 0x64. Pastikan cocok dengan dtb ini.
DTS=$(dtc -I dtb -O dts $B/$ASLI 2>/dev/null)
ph() { awk -v n="$1" '$0 ~ n" \\{"{f=1} f&&/phandle =/{gsub(/[^0-9a-fx]/,"",$3); print $3; exit}' <<<"$DTS"; }
[ "$(ph bank@4b0)" = 0x15 ] && [ "$(ph bank@14)" = 0x64 ] || gagal "phandle GPIO di $ASLI berbeda (kernel lain?), sesuaikan hg680p-led.dts"

T=$(mktemp -d); trap 'rm -rf $T' EXIT
dtc -q -@ -I dts -O dtb -o $T/led.dtbo hg680p-led.dts
fdtoverlay -i $B/$ASLI -o $T/$BARU $T/led.dtbo
H=$(dtc -I dtb -O dts $T/$BARU 2>/dev/null); grep -q 'hg680p:green:power' <<<"$H"
for f in "${CFG[@]}"; do [ -e "$f.sebelum-led" ] || cp "$f" "$f.sebelum-led"; done
install -m 644 $T/$BARU $B/$BARU
sed -i "s#/dtb/amlogic/$ASLI#/dtb/amlogic/$BARU#" "${CFG[@]}"
grep -q "$BARU" /boot/uEnv.txt && grep -q "$BARU" /boot/extlinux/extlinux.conf
install -m 644 98-hg680p-led-izin.rules /etc/udev/rules.d/
install -m 644 armbian-leds.conf /etc/armbian-leds.conf
systemctl is-enabled -q armbian-led-state || echo "Peringatan: armbian-led-state tidak aktif, pola kedip tidak dipulihkan saat boot"
sync; echo "SELESAI. Jalankan: reboot"
