#!/bin/bash
# Siapkan microSD Armbian + bootloader untuk STB HG680P, dijalankan di Raspberry Pi / PC Linux.
# Pakai: sudo bash scripts/pi/siapkan-microsd.sh /dev/sdX [image-armbian-s905x.img.gz]
# SELURUH ISI KARTU TERHAPUS. Tanpa argumen image, image yang sudah teruji diunduh otomatis.
set -euo pipefail
trap 'echo "GAGAL di baris $LINENO" >&2' ERR
gagal() { echo "BATAL: $*" >&2; exit 1; }

AKAR=$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)
BL=$AKAR/bootloader/u-boot-hg680p-sd.bin
BL_SHA=7cfeb72fc6cc1b63af0c415de9e9117e88fb0e30c53c347b9cf6e008e62ac339
NAMA=Armbian_27.02.0_amlogic_s905x_trixie_6.12.122_server_2026.12.16.img.gz
URL=https://github.com/ophub/amlogic-s9xxx-armbian/releases/download/Armbian_trixie_arm64_server_2026.12/$NAMA
IMG_SHA=2ff7e98e75f06e7e5ce1e3b296f3a6e9c18816c2db4369cb3317cac46e9c205b
DTB=meson-gxl-s905x-p212.dtb

[ "$(id -u)" = 0 ] || gagal "jalankan dengan sudo"
D=${1:-}; IMG=${2:-}
[ -b "$D" ] || gagal "sebutkan perangkatnya, misalnya /dev/sda (lihat dengan: lsblk)"
[ "$(lsblk -dno TYPE "$D" | xargs)" = disk ] || [[ $D == /dev/loop* ]] || gagal "$D bukan disk utuh"
case $D in
  /dev/loop*) ;;  # hanya untuk uji coba
  *) [ "$(lsblk -dno RM "$D" | xargs)" = 1 ] || [ "$(lsblk -dno TRAN "$D" | xargs)" = usb ] || gagal "$D bukan kartu/USB yang bisa dilepas" ;;
esac
if lsblk -nro MOUNTPOINTS "$D" | grep -qxE '/|/boot|/boot/firmware|/home|/usr|\[SWAP\]'; then gagal "$D dipakai sistem ini"; fi
echo "$BL_SHA  $BL" | sha256sum -c --quiet - || gagal "bootloader di repo rusak"

if [ -z "$IMG" ]; then
  mkdir -p "$AKAR/unduhan"; IMG=$AKAR/unduhan/$NAMA
  if ! echo "$IMG_SHA  $IMG" | sha256sum -c --quiet - 2>/dev/null; then
    echo "Mengunduh image (872 MB)..."
    curl -fL -C - --retry 5 -o "$IMG" "$URL" || gagal "unduhan gagal. Rilis lama bisa dihapus pembuatnya: unduh image s905x lain dan beri sebagai argumen kedua"
    echo "$IMG_SHA  $IMG" | sha256sum -c - || gagal "checksum image tidak cocok, hapus $IMG lalu ulangi"
  fi
fi
[ -f "$IMG" ] || gagal "image $IMG tidak ada"
echo "Memeriksa image..."
UKURAN=$(gzip -dc "$IMG" | wc -c)
KARTU=$(blockdev --getsize64 "$D")
[ "$KARTU" -ge "$UKURAN" ] || gagal "kartu terlalu kecil"

echo; lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL "$D"; echo
read -r -p "SEMUA ISI $D akan DIHAPUS. Ketik YA untuk lanjut: " J
[ "$J" = YA ] || gagal "tidak disetujui"

lsblk -nrpo NAME,MOUNTPOINTS "$D" | awk 'NF>1{print $1}' | while read -r p; do umount "$p"; done
echo "Menulis Armbian..."
gzip -dc "$IMG" | dd of="$D" bs=4M iflag=fullblock conv=fsync status=progress
blockdev --flushbufs "$D"
echo "Membaca ulang..."
gzip -dc "$IMG" | cmp -n "$UKURAN" - "$D"
echo "Armbian COCOK"

# Bootloader menempati sektor 1-4095, jadi partisi pertama harus mulai sesudahnya
AWAL=$(sfdisk -d "$D" | sed -n 's/.*start= *\([0-9]*\).*/\1/p' | sort -n | head -1)
[ "$AWAL" -ge 4096 ] || gagal "partisi pertama image mulai di sektor $AWAL, akan tertimpa bootloader"
dd if="$BL" of="$D" bs=512 skip=1 seek=1 conv=fsync,notrunc status=none
blockdev --flushbufs "$D"
dd if="$D" bs=512 skip=1 count=4095 status=none | cmp - <(tail -c +513 "$BL")
echo "Bootloader COCOK"

partprobe "$D" 2>/dev/null || blockdev --rereadpt "$D" || true
sleep 2
case $D in *[0-9]) P=${D}p1 ;; *) P=${D}1 ;; esac
[ -b "$P" ] || gagal "partisi $P tidak muncul, cabut-pasang kartu lalu ulangi"
if findmnt -S "$P" >/dev/null; then umount "$P"; fi
B=$(mktemp -d); mount "$P" "$B"
for f in u-boot.ext u-boot.sd u-boot.usb; do cp "$B/u-boot-p212.bin" "$B/$f"; done
[ -e "$B/extlinux/extlinux.conf" ] || cp "$B/extlinux/extlinux.conf.bak" "$B/extlinux/extlinux.conf"
sed -i "s#/dtb/amlogic/[^ ]*\.dtb#/dtb/amlogic/$DTB#" "$B/uEnv.txt" "$B/extlinux/extlinux.conf"
[ -f "$B/dtb/amlogic/$DTB" ] && grep -q "$DTB" "$B/uEnv.txt" && grep -q "$DTB" "$B/extlinux/extlinux.conf"
sync; umount "$B"; rmdir "$B"
echo "SELESAI - microSD aman dicabut, pasang ke STB"
