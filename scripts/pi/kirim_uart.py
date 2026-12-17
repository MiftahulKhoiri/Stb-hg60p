#!/usr/bin/env python3
r"""Kirim perintah ke STB lewat UART selagi rekam_uart.py berjalan, lalu tampilkan balasannya.

Pakai: python3 kirim_uart.py 'uname -a'
       python3 kirim_uart.py --mentah '\x03'     (Ctrl+C)
"""
import argparse, os, re, time

p = argparse.ArgumentParser()
p.add_argument('perintah')
p.add_argument('--port', default='/dev/serial0')
p.add_argument('--folder', default='~/stb_uart')
p.add_argument('--tunggu', type=float, default=4, help='detik menunggu balasan')
p.add_argument('--mentah', action='store_true', help=r'baca \x03, \r, dst; tanpa Enter otomatis')
a = p.parse_args()
if a.mentah:
    data = a.perintah.encode('latin1', 'backslashreplace').decode('unicode_escape').encode('latin1')
else:
    data = a.perintah.encode() + b'\r'

with open(os.path.expanduser(a.folder) + '/raw.bin', 'rb') as f:
    f.seek(0, 2)
    fd = os.open(a.port, os.O_WRONLY | os.O_NOCTTY)
    for i in range(0, len(data), 16):  # pelan-pelan supaya tidak ada huruf hilang
        os.write(fd, data[i:i + 16])
        time.sleep(0.01)
    os.close(fd)
    time.sleep(a.tunggu)
    s = f.read().decode('utf-8', 'replace')
print(re.sub(r'\x1b\[[0-9;?]*[a-zA-Z]|\r', '', s))
