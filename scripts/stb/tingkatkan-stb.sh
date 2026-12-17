#!/bin/bash
# Perawatan STB HG680P setelah pulih: hemat microSD, cegah brick, bersihkan, siapkan eMMC sebagai data.
# Pakai: sudo bash tingkatkan-stb.sh   (aman dijalankan ulang), lalu reboot.
set -euo pipefail
trap 'echo "GAGAL di baris $LINENO" >&2' ERR
[ "$(id -u)" = 0 ] || { echo "jalankan dengan sudo" >&2; exit 1; }
AKAR=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
H=7485da26b962105cd910b10056c7f8190076be4b1f005c6e69733c252f02bfeb
bl() { dd if="$1" bs=512 skip=1 count=4095 status=none | sha256sum | cut -c1-64; }
langkah() { echo; echo "==> $*"; }

E=""; for b in /sys/block/mmcblk[0-9]; do [ "$(cat $b/device/type)" = MMC ] && E=/dev/${b##*/}; done
case $(findmnt -no SOURCE /) in "${E:-x}"*) echo "Sistem jalan dari eMMC, skrip ini untuk sistem di microSD" >&2; exit 1 ;; esac

langkah "1. Hemat microSD: swap zram dan log di RAM"
sed -i 's/^#\?ENABLED=.*/ENABLED=true/' /etc/default/armbian-zram-config /etc/default/armbian-ramlog
systemctl enable -q armbian-zram-config armbian-ramlog
echo "   aktif setelah reboot"

langkah "2. Cegah brick: blokir perintah yang menulis ke eMMC"
for c in armbian-install armbian-ddbr; do
cat > /usr/local/sbin/$c <<W
#!/bin/sh
# Penjaga HG680P: $c menulis ke eMMC dan bisa menimpa bootloader.
if [ "\${HG680P_SAYA_PAHAM:-}" != 1 ]; then
  echo "DIBLOKIR: $c bisa membuat HG680P brick (menimpa bootloader di eMMC)."
  echo "Baca README repo Stb-hg60p. Kalau tetap mau: sudo HG680P_SAYA_PAHAM=1 /usr/sbin/$c"
  exit 1
fi
exec /usr/sbin/$c "\$@"
W
chmod 755 /usr/local/sbin/$c; done
echo "   armbian-install & armbian-ddbr diblokir lewat /usr/local/sbin"

langkah "3. Driver WiFi dibangun ulang otomatis kalau kernel berganti"
install -m 755 "$AKAR/bangun-wifi-8189fs.sh" /usr/local/sbin/bangun-wifi-8189fs
cat > /usr/local/sbin/hg680p-cek-boot <<'C'
#!/bin/bash
# Dijalankan saat boot: bangun ulang driver WiFi 8189fs kalau belum ada untuk kernel ini.
K=$(uname -r)
modinfo -k "$K" 8189fs >/dev/null 2>&1 && { modprobe 8189fs; exit 0; }
echo "driver 8189fs belum ada untuk $K, menunggu internet (LAN)"
for i in $(seq 1 60); do getent hosts github.com >/dev/null && break; sleep 10; done
/usr/local/sbin/bangun-wifi-8189fs && nmcli con up Ap >/dev/null 2>&1 || true
C
chmod 755 /usr/local/sbin/hg680p-cek-boot
cat > /etc/systemd/system/hg680p-cek-boot.service <<'U'
[Unit]
Description=HG680P: pastikan driver WiFi 8189fs ada untuk kernel ini
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/hg680p-cek-boot
TimeoutStartSec=30min

[Install]
WantedBy=multi-user.target
U
systemctl daemon-reload; systemctl enable -q hg680p-cek-boot

langkah "4. Bersih-bersih"
printf 'blacklist hci_uart\nblacklist btbcm\nblacklist btqca\nblacklist btrtl\nblacklist btintel\nblacklist bluetooth\n' > /etc/modprobe.d/hg680p-tanpa-bluetooth.conf
echo "   bluetooth dimatikan (chip Bluetooth tidak ada)"
systemctl set-default -q multi-user.target
systemctl disable -q --now rpcbind.service rpcbind.socket nfs-blkmap.service 2>/dev/null || true
systemctl mask -q rpcbind.service rpcbind.socket nfs-blkmap.service
echo "   rpcbind & nfs-blkmap dimatikan, mode teks sebagai bawaan"
if [ "$(hostname)" = armbian ]; then
  hostnamectl set-hostname stb; sed -i 's/\barmbian\b/stb/g' /etc/hosts; echo "   nama host: stb"
fi

langkah "5. eMMC sebagai penyimpanan data (/mnt/emmc)"
if [ -n "$E" ]; then
  [ "$(bl "$E")" = $H ] || { echo "   bootloader eMMC tidak dikenal, eMMC dilewati"; E=""; }
fi
if [ -n "$E" ] && ! blkid -L emmc-data >/dev/null; then
  if [ -n "$(sfdisk -d "$E" 2>/dev/null | grep -E '^/dev/')" ]; then
    echo "   eMMC sudah punya partisi, dilewati supaya tidak menghapus data"
  else
    # Mulai di 1 GiB: 0-4 MiB bootloader, ~37-100 MiB area dtb/tabel Android, 628 MiB env U-Boot
    echo 'start=2097152, type=83' | sfdisk -q --label dos "$E"
    partprobe "$E"; udevadm settle
    P=${E}p1; [ -b "$P" ]
    mkfs.ext4 -q -L emmc-data "$P"
    [ "$(bl "$E")" = $H ] || { echo "BOOTLOADER BERUBAH" >&2; exit 1; }
  fi
fi
if blkid -L emmc-data >/dev/null; then
  mkdir -p /mnt/emmc
  grep -q 'LABEL=emmc-data' /etc/fstab || echo 'LABEL=emmc-data /mnt/emmc ext4 defaults,noatime,nofail,x-systemd.device-timeout=10s 0 2' >> /etc/fstab
  systemctl daemon-reload; findmnt /mnt/emmc >/dev/null || mount /mnt/emmc
  U=$(getent passwd 1000 | cut -d: -f1); [ -n "$U" ] && chown "$U:$U" /mnt/emmc
  df -h /mnt/emmc | tail -1
fi
[ -z "$E" ] || [ "$(bl "$E")" = $H ] && echo "   bootloader eMMC tetap utuh"

echo; echo "SELESAI. Jalankan: reboot"
