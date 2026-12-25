#!/bin/bash
# emulasyon_kur.sh'nin olusturdugu TAP kartlarini ve rotayi siler.
# Calistirma:  sudo bash scripts/emulasyon_kaldir.sh
for dev in tapa tapb tapd; do
    ip link show "$dev" >/dev/null 2>&1 && ip tuntap del mode tap dev "$dev" && echo "$dev silindi"
done
exit 0
