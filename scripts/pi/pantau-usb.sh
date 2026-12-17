#!/bin/bash
# Catat perangkat USB yang muncul/hilang (hanya membaca). STB dalam mode USB terbaca 1b8e:c003.
# Pakai: bash pantau-usb.sh [menit]
selesai=$((SECONDS + ${1:-30} * 60)); lama=x
while [ $SECONDS -lt $selesai ]; do
  s=""
  for d in /sys/bus/usb/devices/*; do
    { read -r v < "$d/idVendor" && read -r i < "$d/idProduct"; } 2>/dev/null || continue
    [ "$v" = 1d6b ] || s+="${d##*/}=$v:$i "
  done
  [ "$s" = "$lama" ] || echo "$(date +%T) [${s:-kosong}]"
  lama=$s; sleep 0.1
done
