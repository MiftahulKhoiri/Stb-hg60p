#!/usr/bin/env python3
"""Rekam UART STB 115200 baud ke boot.log (bercap waktu) dan raw.bin.

Pakai: python3 rekam_uart.py [--port /dev/serial0] [--folder ~/stb_uart] [--menit 60]
[jalur: RENDAH] = STB mati / kabel TX salah, [jalur: DIAM-TINGGI] = STB menyala tapi diam.
"""
import argparse, os, time
import serial

p = argparse.ArgumentParser()
p.add_argument('--port', default='/dev/serial0')
p.add_argument('--folder', default='~/stb_uart')
p.add_argument('--menit', type=float, default=60)
a = p.parse_args()
d = os.path.expanduser(a.folder)
os.makedirs(d, exist_ok=True)
jam = lambda: time.strftime('%H:%M:%S ')

with serial.Serial(a.port, 115200, timeout=0.2) as s, \
        open(f'{d}/raw.bin', 'ab', buffering=0) as raw, \
        open(f'{d}/boot.log', 'a', buffering=1, encoding='utf-8') as log:
    def tulis(b, akhir=''):
        t = jam() + b.decode('utf-8', 'backslashreplace').rstrip('\r') + akhir
        log.write(t + '\n')
        print(t, flush=True)
    log.write(f'--- mulai rekam {jam()}---\n')
    print('Merekam, Ctrl+C untuk berhenti', flush=True)
    buf, jalur, selesai = b'', None, time.time() + a.menit * 60
    try:
        while time.time() < selesai:
            x = s.read(s.in_waiting or 1)
            kini = 'DIAM-TINGGI' if not x else 'RENDAH' if x.count(0) > len(x) * 0.9 else 'DATA'
            if kini != jalur:
                jalur = kini
                log.write(f'{jam()}[jalur: {jalur}]\n')
            x = x.replace(b'\0', b'')  # nol beruntun = jalur ditahan rendah
            if x:
                raw.write(x)
                buf += x
                *baris, buf = buf.split(b'\n')
                for b in baris:
                    tulis(b)
            elif buf:
                tulis(buf, ' <tanpa baris baru>')
                buf = b''
    except KeyboardInterrupt:
        pass
    log.write(f'--- selesai {jam()}---\n')
