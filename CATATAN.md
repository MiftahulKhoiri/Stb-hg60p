# Catatan perbaikan, 18 Desember 2026

## Penyebab

Bootloader HG680P menempati sektor 1 sampai 4095 (2 MB pertama) di eMMC. Dulu eMMC dibuatkan partisi yang mulai di sektor 2048 (1 MB) lalu diformat ext4, sehingga separuh belakang bootloader tertimpa.

Buktinya dari perbandingan eMMC dengan bootloader di microSD:

- Sektor 1 sampai 2047 sama persis.
- Sektor 2048 sampai 4095 seluruhnya berbeda.
- Di posisi 1 MB + 1080 byte ada tanda ext4 (`53 ef`).
- Partisinya kosong, hanya berisi `lost+found`.

Chip eMMC-nya sendiri sehat: `life_time` 0x01 0x01 dan `pre_eol_info` 0x01, keduanya nilai terbaik.

## Kronologi

| Waktu | Kejadian |
|---|---|
| 03:25 | Tes USB ke Pi 5, kedua port STB, tidak terdeteksi |
| 03:47 | Tulis Armbian ke kartu 16 GB gagal dua kali, kartu hilang saat ditulisi |
| 04:05 | Tulis ke kartu 32 GB berhasil dan terverifikasi |
| 04:23 | STB tidak boot dari microSD, LAN mati |
| 04:52 | UART ke Pi 3 berhasil: macet setelah `set vddee to 1000 mv`, berulang tiap 5 detik |
| 04:58 | Bootloader HG680P ditulis ke microSD |
| 05:00 | Masih macet, STB tetap memilih eMMC |
| 05:11 - 05:17 | Short 4C6 belum bisa dinilai karena kabel UART longgar |
| 05:21 | UART dikencangkan, short 4C6 saat STB menyala, U-Boot dari microSD jalan |
| 05:22 | Armbian sampai login |
| 05:33 | Bootloader eMMC ditulis ulang, reboot tanpa short berhasil |
| 05:54 | Driver 8189fs selesai dibangun |
| 05:56 | Reboot: WiFi konek otomatis dan SSH terjangkau dalam sekitar 45 detik |
| 06:04 | Dinyalakan lagi setelah dimatikan, tanpa LAN: boot normal, WiFi konek sendiri |
| 06:15 | Dicek lewat SSH: bootloader eMMC masih cocok, internet jalan, suhu 45°C, tidak ada error I/O |

## LED (ditambahkan kemudian)

Pin diambil dari device tree Android di eMMC (offset 40 MB, varian `gxl_p212_2gs`, node `/ledlight`), lalu dites satu per satu. Armbian memulihkan status LED lewat `armbian-led-state`, yang sempat membuat hasil tes ikut tersimpan dan muncul lagi setelah reboot. Aturan udev awal juga gagal karena `$` harus ditulis `$$` di dalam aturan udev.

## Pelajaran

- Image Armbian ophub untuk S905X tidak berisi bootloader. Ia mengandalkan bootloader di eMMC, jadi tidak menolong kalau bootloader itu rusak.
- Bootloader yang rusak sebagian lebih menyulitkan daripada yang kosong, karena ROM tetap menganggapnya sah dan tidak beralih ke microSD atau USB.
- Bersihkan log UART dulu sebelum menilai hasil short.
- Short paling mudah dilakukan saat STB sudah menyala, karena STB restart sendiri tiap 5 detik.

## Data teknis

- Image: `Armbian_27.02.0_amlogic_s905x_trixie_6.12.122_server_2026.12.16.img.gz`, sha256 `2ff7e98e75f06e7e5ce1e3b296f3a6e9c18816c2db4369cb3317cac46e9c205b`
- Bootloader: 2.097.152 byte, sha256 `7cfeb72fc6cc1b63af0c415de9e9117e88fb0e30c53c347b9cf6e008e62ac339`
- Sektor 1-4095 bootloader: sha256 `7485da26b962105cd910b10056c7f8190076be4b1f005c6e69733c252f02bfeb`
- DTB: `meson-gxl-s905x-p212.dtb`, U-Boot kedua: `u-boot-p212.bin` disalin menjadi `u-boot.ext`
- Di Armbian, microSD adalah `/dev/mmcblk1` dan eMMC `/dev/mmcblk2`
- Driver WiFi: cabang `rtl8189fs`, commit `13bbdbc`

MAC address dan alamat IP di folder `log/` sudah disamarkan.
