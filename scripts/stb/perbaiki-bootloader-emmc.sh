#!/bin/bash
# Tulis ulang bootloader eMMC HG680P dari microSD. Dijalankan DI STB, yang sedang boot dari microSD
# buatan siapkan-microsd.sh. Pakai: sudo bash perbaiki-bootloader-emmc.sh
# Cadangan 16 MB pertama eMMC dan partisi boot-nya disimpan dulu di /root/cadangan-<waktu>.
set -euo pipefail
trap 'echo "GAGAL di baris $LINENO" >&2' ERR
gagal() { echo "BATAL: $*" >&2; exit 1; }
H=7485da26b962105cd910b10056c7f8190076be4b1f005c6e69733c252f02bfeb   # sektor 1-4095 bootloader HG680P
BATAS=8192   # 4 MiB pertama (dalam sektor) milik bootloader
isi() { dd if="$1" bs=512 skip=1 count=4095 status=none; }
sidik() { sha256sum | cut -c1-64; }

[ "$(id -u)" = 0 ] || gagal "jalankan sebagai root"
E=${1:-}; S=${2:-}
if [ -z "$E" ]; then
  for b in /sys/block/mmcblk[0-9]; do
    case $(cat "$b/device/type") in MMC) E=/dev/${b##*/} ;; SD) S=/dev/${b##*/} ;; esac
  done
fi
[ -b "$E" ] || gagal "eMMC tidak ditemukan"; [ -b "$S" ] || gagal "microSD tidak ditemukan"
[ "$E" != "$S" ] || gagal "eMMC dan microSD tidak boleh sama"
case $(findmnt -no SOURCE /) in "$E"*) gagal "sistem sedang jalan dari eMMC, boot dulu dari microSD" ;; esac
if grep -q "^$E" /proc/mounts; then gagal "partisi eMMC masih ter-mount"; fi
[ "$(isi "$S" | sidik)" = $H ] || gagal "microSD tidak berisi bootloader HG680P, buat dengan siapkan-microsd.sh"
if [ "$(isi "$E" | sidik)" = $H ]; then echo "Bootloader eMMC sudah benar, tidak ada yang diubah"; exit 0; fi

TABEL=$(sfdisk -d "$E" 2>/dev/null || true)
if grep -q '^label: gpt' <<<"$TABEL"; then gagal "eMMC memakai tabel GPT, tidak ditangani skrip ini"; fi
HAPUS=()
while read -r p awal; do
  [ -n "$p" ] || continue
  [ "$awal" -lt $BATAS ] || continue
  HAPUS+=("${p##*[!0-9]}"); echo "Partisi $p mulai di sektor $awal dan menimpa area bootloader."
  m=$(mktemp -d)
  if mount -o ro,noload "$p" "$m" 2>/dev/null || mount -o ro "$p" "$m" 2>/dev/null; then
    n=$(find "$m" -xdev -type f | wc -l); umount "$m"; echo "  Isinya: $n file"
  else echo "  Isinya tidak bisa dibaca"; fi
  rmdir "$m"
done < <(sed -n 's#^\(/dev/[^ ]*\) *: *start= *\([0-9]*\),.*#\1 \2#p' <<<"$TABEL")

echo; echo "eMMC: $E | sumber: $S"
[ ${#HAPUS[@]} = 0 ] || echo "Partisi yang akan DIHAPUS beserta isinya: ${HAPUS[*]}"
read -r -p "Ketik YA untuk menulis bootloader ke eMMC: " J
[ "$J" = YA ] || gagal "tidak disetujui"

C=/root/cadangan-$(date +%Y%m%d-%H%M%S); mkdir -p "$C"
dd if="$E" of="$C/emmc_16MB.bin" bs=1M count=16 status=none
for b in 0 1; do [ ! -b "${E}boot$b" ] || dd if="${E}boot$b" of="$C/emmc_boot$b.bin" bs=1M status=none; done
printf '%s\n' "$TABEL" > "$C/tabel-partisi.txt"; isi "$S" > "$C/bootloader-sektor1.bin"; sync
[ "$(sidik < "$C/bootloader-sektor1.bin")" = $H ]; echo "Cadangan: $C"

for n in "${HAPUS[@]}"; do sfdisk --delete "$E" "$n" >/dev/null; done
dd if="$C/bootloader-sektor1.bin" of="$E" bs=512 seek=1 conv=fsync,notrunc status=none
sync; blockdev --flushbufs "$E"
[ "$(isi "$E" | sidik)" = $H ]
echo "PERBAIKAN OK - bootloader eMMC cocok, silakan reboot"
