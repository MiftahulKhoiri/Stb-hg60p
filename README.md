# Menghidupkan lagi STB Fiberhome HG680P yang brick

Tutorial memulihkan STB HG680P (Amlogic S905X) yang mati total karena bootloader eMMC rusak, sampai menjalankan Armbian dari microSD dengan WiFi dan SSH aktif otomatis.

Semua langkah di sini dijalankan pada satu unit berikut dan berhasil (18 Desember 2026):

| Bagian | Isi |
|---|---|
| Board | TWCITV086-D-DW REV1.0 20180911 |
| SoC / RAM | Amlogic S905X / 2 GB |
| eMMC | 8 GB, 8GTF4R |
| WiFi | Realtek RTL8189FTV (SDIO `024C:F179`) |
| Sistem | Armbian 27.02.0 Trixie, kernel 6.12.122-ophub |

Unit dengan board lain bisa berbeda letak titik dan isi bootloader-nya. Cocokkan dulu tulisan di board.

## Cocok untuk gejala ini

- Kedua lampu menyala diam, tidak ada yang berkedip, TV kosong.
- Tidak terdeteksi lewat USB dan tidak mau boot dari microSD.
- Log UART berulang setiap 5 detik dan selalu berhenti di baris ini:

```text
~~~~......set vcck to 1120 mv
set vddee to 1000 mv
```

Artinya SoC hidup dan membaca awal bootloader di eMMC, lalu macet karena kelanjutannya rusak. Selama bagian awal itu terbaca, STB tidak pernah mencoba microSD maupun USB. Karena itu eMMC harus dimatikan sesaat.

## Peringatan

- Dikerjakan dengan risiko sendiri. Salah short bisa merusak board.
- Jangan sambungkan `VCC` UART. Pin 2 dan 4 Raspberry Pi adalah 5V, jangan sampai tersentuh.
- Jangan memasang adaptor STB bersamaan dengan kabel USB male-to-male ke Pi/PC. Jalur 5V-nya tersambung.
- Kerjakan di atas kardus kering atau kayu.
- Cabut adaptor kalau ada percikan, bau, atau komponen yang panas sekali.

## Yang dibutuhkan

- Raspberry Pi (GPIO 3,3V) atau adaptor USB-TTL 3,3V
- 3 kabel jumper, sebaiknya disolder ke board
- microSD minimal 8 GB, card reader, pinset runcing
- Kabel LAN, untuk memasang driver WiFi

## Isi repo

| Lokasi | Kegunaan |
|---|---|
| `scripts/pi/siapkan-microsd.sh` | Unduh dan tulis Armbian + bootloader ke microSD, lalu baca ulang |
| `scripts/pi/rekam_uart.py` | Rekam log boot STB |
| `scripts/pi/kirim_uart.py` | Kirim perintah ke STB lewat UART |
| `scripts/pi/pantau-usb.sh` | Pantau apakah STB muncul sebagai perangkat USB |
| `scripts/stb/perbaiki-bootloader-emmc.sh` | Tulis ulang bootloader eMMC, dijalankan di STB |
| `scripts/stb/bangun-wifi-8189fs.sh` | Bangun dan pasang driver WiFi, dijalankan di STB |
| `scripts/stb/led/` | Mengaktifkan 2 lampu LED depan, dijalankan di STB |
| `scripts/stb/tingkatkan-stb.sh` | Perawatan setelah pulih: hemat microSD, penjaga anti-brick, eMMC sebagai data |
| `bootloader/u-boot-hg680p-sd.bin` | Bootloader HG680P yang terbukti jalan |
| `emmc/` | Cadangan eMMC asli unit ini, baca `emmc/README.md` sebelum memakainya |
| `log/` | Contoh log saat macet, saat berhasil, dan saat normal |
| `CATATAN.md` | Kronologi dan analisis perbaikan |

Image Armbian (872 MB) tidak disimpan di repo karena melebihi batas GitHub. Skrip mengunduhnya sendiri dan mencocokkan checksum-nya.

## Langkah 1: siapkan microSD

Cari nama perangkatnya dengan `lsblk`, lalu di Raspberry Pi atau PC Linux:

```bash
git clone https://github.com/MiftahulKhoiri/Stb-hg60p.git
cd Stb-hg60p
sudo bash scripts/pi/siapkan-microsd.sh /dev/sdX
```

**Seluruh isi kartu terhapus.** Tunggu sampai muncul `SELESAI`. Kalau unduhan gagal karena rilisnya sudah dihapus, unduh image `s905x` lain dari [ophub/amlogic-s9xxx-armbian](https://github.com/ophub/amlogic-s9xxx-armbian/releases) lalu berikan sebagai argumen kedua.

## Langkah 2: sambungkan UART

Matikan STB dan Raspberry Pi, lalu sambungkan `J4` di STB:

![Sambungan UART J4 ke Raspberry Pi](gambar/uart-J4.svg)

Urutan lubang `J4` dari sisi kapasitor: `NA`, `GND`, `RX`, `TX`, `VCC`. Perhatikan bahwa `RX` dan `TX` disilang.

Aktifkan port serial di Raspberry Pi (sekali saja):

```bash
sudo raspi-config nonint do_serial_hw 0
sudo raspi-config nonint do_serial_cons 1
sudo apt install -y python3-serial
sudo reboot
```

Rekam sebelum STB dinyalakan:

```bash
python3 scripts/pi/rekam_uart.py
```

Colok adaptor STB. Kalau teks macet di atas muncul berulang dengan bersih, lanjut. Kalau hanya huruf acak, kabelnya longgar. Perbaiki dulu, karena log yang kotor membuat hasil short tidak bisa dinilai.

## Langkah 3: matikan eMMC sesaat lewat 4C6

1. Cabut adaptor, pasang microSD ke STB, letakkan board dengan sisi bawah menghadap atas.
2. Colok adaptor dan pastikan teks macetnya muncul lagi.
3. Selagi STB menyala, hubungkan dua titik `4C6` dengan pinset sekitar 15 detik. STB me-restart diri tiap 5 detik, jadi salah satu restart akan terjadi saat eMMC mati.
4. Begitu log memanjang, angkat pinset dan jangan matikan STB.

![Letak titik 4C6](gambar/titik-4C6.svg)

`4C6` adalah dua titik timah kosong tepat di kiri tulisan `4C6`, di bawah tulisan `4R20` dan di atas kotak `1U7`.

Tanda berhasil:

```text
U-Boot 2015.01 (Aug 15 2018 - 12:27:30)
DRAM:  2 GiB
...
Starting kernel ...
armbian login: root (automatic login)
```

## Langkah 4: perbaiki bootloader eMMC

Tanpa langkah ini STB akan macet lagi begitu dimatikan. Salin skripnya ke partisi boot microSD sebelum Langkah 3, atau unduh kalau STB sudah punya internet lewat LAN:

```bash
curl -fLO https://raw.githubusercontent.com/MiftahulKhoiri/Stb-hg60p/main/scripts/stb/perbaiki-bootloader-emmc.sh
bash perbaiki-bootloader-emmc.sh
```

Jalankan di STB, dari terminal UART, keyboard + TV, atau SSH. Skrip ini menyimpan cadangan eMMC ke `/root/cadangan-<waktu>`, menampilkan partisi yang menimpa bootloader beserta jumlah filenya, lalu meminta kamu mengetik `YA`.

**Partisi yang menimpa bootloader akan dihapus beserta isinya.** Salin dulu datanya kalau masih diperlukan.

Setelah muncul `PERBAIKAN OK`, jalankan `reboot`. STB harus boot tanpa pinset.

## Langkah 5: WiFi dan SSH

Driver WiFi-nya tidak ada di image. Sambungkan LAN yang punya internet, lalu di STB:

```bash
curl -fLO https://raw.githubusercontent.com/MiftahulKhoiri/Stb-hg60p/main/scripts/stb/bangun-wifi-8189fs.sh
bash bangun-wifi-8189fs.sh
```

Butuh sekitar 7 menit. Setelah itu konek ke WiFi (password diketik saat diminta, tidak masuk riwayat):

```bash
nmcli --ask dev wifi connect "NAMA-WIFI" ifname wlan0
nmcli con mod "NAMA-WIFI" connection.autoconnect yes connection.autoconnect-retries 0 802-11-wireless.powersave 2
```

SSH sudah aktif sejak awal. Cari IP-nya dengan `ip -br a`, lalu dari perangkat lain:

```bash
ssh root@IP-STB
```

Password awalnya `1234` dan wajib diganti saat login pertama.

## Langkah 6 (opsional): lampu LED

Device tree `p212` bawaan Armbian tidak mengenal LED STB ini, jadi lampu hanya menyala diam. Pin-nya diambil dari device tree Android asli yang masih tersimpan di eMMC, lalu dites satu per satu:

| Lampu | Hijau | Merah |
|---|---|---|
| Power | `GPIOAO_9` | `GPIOAO_5` |
| Net | `GPIOH_8` | `GPIOH_9` |

Kedua warna ada dalam satu wadah lampu. Device tree Android menamai kedua lampu terbalik dari tabel di atas, yang mengikuti letak di casing.

Hasil setelah dipasang:

- Lampu power: merah menyala terus, hijau berkedip mengikuti beban CPU
- Lampu net: hijau berkedip saat ada data WiFi
- Saat kernel crash: kedua merah menyala

```bash
cd Stb-hg60p/scripts/stb/led
sudo bash pasang-led.sh
sudo reboot
```

Skrip ini membuat salinan device tree dengan tambahan LED (`meson-gxl-s905x-p212-hg680p.dtb`) dan mengarahkan boot ke sana. Device tree asli tidak diubah, dan pengaturan boot lama disimpan dengan akhiran `.sebelum-led`. Untuk membatalkan: `sudo bash pasang-led.sh --batal`, lalu reboot.

Pola kedip dipulihkan saat boot oleh layanan `armbian-led-state`, yang **menyimpan status LED terakhir setiap kali STB dimatikan**. Kalau LED diubah manual lalu STB dimatikan, ubahan itulah yang dipakai berikutnya. Untuk kembali ke pola di atas, jalankan lagi `pasang-led.sh`.

Setelah update kernel, cek `/boot/uEnv.txt` dan `/boot/extlinux/extlinux.conf` masih menunjuk ke `meson-gxl-s905x-p212-hg680p.dtb`, lalu jalankan lagi `pasang-led.sh` supaya device tree-nya dibuat ulang dari versi baru.

## Langkah 7 (disarankan): perawatan dan pengaman

```bash
cd Stb-hg60p/scripts/stb
sudo bash tingkatkan-stb.sh
sudo reboot
```

Aman dijalankan ulang. Yang dilakukan:

| Bagian | Isi |
|---|---|
| Hemat microSD | Mengaktifkan swap zram dan log di RAM (`armbian-zram-config`, `armbian-ramlog`) |
| Anti-brick | Memblokir `armbian-install` dan `armbian-ddbr` lewat `/usr/local/sbin`, karena keduanya menulis ke eMMC |
| Update kernel | Layanan `hg680p-cek-boot` membangun ulang driver WiFi saat boot kalau kernel berganti (butuh LAN berinternet) |
| Bersih-bersih | Mematikan Bluetooth (chipnya tidak ada), `rpcbind`, dan `nfs-blkmap`, mode teks sebagai bawaan, nama host `stb` |
| eMMC | Membuat partisi data `emmc-data` di `/mnt/emmc` mulai **1 GiB**, hanya kalau eMMC belum punya partisi dan bootloadernya dikenali |

Partisi eMMC sengaja dimulai di 1 GiB. Selain bootloader di 4 MiB pertama, U-Boot bawaan masih membaca device tree di sekitar 37-100 MiB dan pengaturannya di sekitar 628 MiB. Partisi yang menimpa area itu bisa membuat STB brick lagi.

`armbian-update` aman dipakai dari microSD: ia tidak menyentuh eMMC dan memulihkan device tree LED. Setelah update kernel, sambungkan LAN supaya driver WiFi bisa dibangun ulang otomatis.

## Supaya tidak brick lagi

- MicroSD harus tetap terpasang. eMMC hanya berisi bootloader.
- Jangan membuat partisi eMMC di dalam 4 MB pertama. Banyak alat partisi memulai di 1 MB secara bawaan, dan itulah yang merusak unit ini.
- Jangan menjalankan `armbian-install` tanpa rencana (diblokir oleh `tingkatkan-stb.sh`). Ada [laporan HG680P](https://github.com/ophub/amlogic-s9xxx-armbian/issues/262) yang tidak bisa boot tanpa SD card setelahnya.
- Setelah update kernel, sambungkan LAN dan jalankan lagi skrip WiFi.

## Mengatasi masalah

| Gejala | Kemungkinan dan tindakan |
|---|---|
| Log kosong, `[jalur: RENDAH]` | STB mati, atau kabel `TX` salah lubang |
| Log kosong, `[jalur: DIAM-TINGGI]` | Kabel `TX` lepas, atau STB menyala tanpa mengirim teks |
| Huruf acak | Kabel longgar, `GND` belum tersambung, atau tersentuh tangan |
| Tetap macet setelah short | Pinset belum menyentuh kedua titik, atau microSD belum berisi bootloader |
| Error I/O saat menulis kartu | Kartu atau card reader rusak, ganti dengan yang lain |
| Tidak pernah muncul di USB | Wajar selama bootloader eMMC masih terbaca, atau kabelnya hanya punya jalur daya |
| WiFi hilang setelah update | Jalankan lagi `bangun-wifi-8189fs.sh` |
| STB konek WiFi tapi tanpa internet | Cabut kabel LAN yang tidak punya internet |

## Status pengujian

Urutan kerjanya sudah dijalankan langsung di STB. Skrip di folder `scripts/` adalah versi yang dirapikan dari skrip yang dipakai waktu itu. Skrip microSD dan eMMC versi ini baru diuji pada disk tiruan, termasuk kasus yang harus ditolak, dan belum dijalankan ulang di STB asli.

## Sumber

- [ophub/amlogic-s9xxx-armbian](https://github.com/ophub/amlogic-s9xxx-armbian): image Armbian
- [FarelRA/HG680P-B860H-Files](https://github.com/FarelRA/HG680P-B860H-Files) (repo berlisensi MIT) dan [panduannya](https://gist.github.com/FarelRA/c1442c4156e79188ad19046b5c7b70f6): file bootloader dan cara menaruhnya di microSD
- [jwrdegoede/rtl8189ES_linux](https://github.com/jwrdegoede/rtl8189ES_linux/tree/rtl8189fs): driver WiFi
- [Static0l0/hg680p-unbrick-secure-boot](https://github.com/Static0l0/hg680p-unbrick-secure-boot): penjelasan secure boot HG680P
- [Tutorial Komplit](https://tutorialkomplit.blogspot.com/2023/01/cara-root-short-pin-dan-flash-hg680-p.html): rujukan titik `4C6`

Bootloader itu terenkripsi, jadi isinya tidak bisa diperiksa. Yang dipastikan hanya checksum-nya dan bahwa ia jalan di unit ini.
