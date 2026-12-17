# Cadangan eMMC HG680P

Diambil dari satu unit HG680P (board TWCITV086-D-DW, eMMC 8GTF4R) sebelum diperbaiki.

| File | Isi |
|---|---|
| `boot0-asli-hg680p.bin.gz` | Partisi `boot0` eMMC, 4 MB. Isi `boot1` sama persis, jadi tidak disertakan. |
| `JANGAN-FLASH-emmc-awal-16MB-rusak.bin.gz` | 16 MB pertama eMMC dalam keadaan **rusak**, hanya untuk dipelajari. |

## Mana yang dipakai untuk memperbaiki?

Pakai `bootloader/u-boot-hg680p-sd.bin` lewat skrip di [tutorial utama](../README.md). File itu yang sudah terbukti jalan.

`boot0` adalah bootloader bawaan unit ini. Sektor 1 sampai 2240 sama persis dengan bootloader di atas. Bagian sesudahnya, sampai 2 MB, berbeda. File ini **belum pernah diuji untuk boot**, jadi anggap sebagai cadangan terakhir.

## Kenapa file 16 MB rusak?

Separuh belakang bootloader-nya tertimpa partisi ext4 yang mulai di 1 MB. Menulis file ini ke STB lain akan membuatnya brick seperti unit asalnya.

## Batasan

- Ini bukan cadangan penuh eMMC. Firmware Android dan data kalibrasi tidak ada di sini.
- Sebagian besar isinya terenkripsi, jadi tidak bisa diperiksa. Pencarian MAC address, nomor seri, dan password di bagian yang terbaca tidak menemukan apa pun.
- Hanya untuk HG680P. Jangan dipakai di STB tipe lain.

## Memeriksa dan membuka

```bash
cd emmc
sha256sum -c SHA256SUMS
gzip -dk boot0-asli-hg680p.bin.gz
```

Checksum setelah dibuka:

```text
c6a5f18cc8c5fe8ba2c34b23673fce31456bdc6ba63754501031d00a5f216a90  boot0-asli-hg680p.bin
071bed6715b4aa371f55f60d0ba38bc2854f7078a563ddfeda4656953c13f30b  JANGAN-FLASH-emmc-awal-16MB-rusak.bin
```
