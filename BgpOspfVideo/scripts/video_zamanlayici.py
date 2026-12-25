#!/usr/bin/env python3
"""Video zamanlayici: VLC'nin RTP paketlerini simulasyon saatiyle tam t=5 s'de aga sokar, t=60 s'de keser.

Neden? VLC baslatildiktan sonra ilk paketi ~1 s gec gonderir (kodlayicinin isinmasi; makineye gore degisir).
Bu yuzden VLC t=3 s'de baslatilir ve paketlerini bu programa (127.0.0.1:5004) gonderir. Program:
  - Ilk paketi simulasyon saati t=5,000 s'de, sonrakileri VLC'nin gonderdigi araliklarla (ayni tempo) iletir:
    her paket, VLC'den geldigi andan sabit bir D suresi sonra gonderilir.
  - Simulasyon saati t=60 s'ye gelince iletmeyi keser (videonun bitmesi gereken an).
Paketin icerigi degismez; yalniz gonderilme ani kaydirilir. Hedef 10.2.100.99:4004 (gorunen adres, NAT_R2A1.xml).
Simulasyon saati OSPF Hello'lardan izlenir (sim_saati_bekle.py).

Kullanim: python3 video_zamanlayici.py <hello_dosyasi> <sim_pid> <baslangic_s> <bitis_s> <gunluk_dosyasi>
"""
import collections
import os
import socket
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sim_saati_bekle import duvar_saati, simulasyon_canli  # noqa: E402

GIRIS = ("127.0.0.1", 5004)
HEDEF = (os.environ.get("VIDEO_HEDEF", "10.2.100.99"), 4004)  # elmas: 10.4.100.99 (emulasyon_calistir.sh TOPO=elmas)


def main():
    dosya, pid, bas, bit, gunluk = sys.argv[1], int(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4]), sys.argv[5]
    giris = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    giris.bind(GIRIS)
    giris.settimeout(0.002)
    cikis = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    kuyruk = collections.deque()   # (VLC'den gelis ani, veri)
    D = None
    gonderilen = 0
    ilk = None
    with open(gunluk, "w") as g:
        while True:
            try:
                veri = giris.recv(65536)
                kuyruk.append((time.time(), veri))
            except socket.timeout:
                pass
            simdi = time.time()
            w_bit = duvar_saati(dosya, bit)
            if w_bit is not None and simdi >= w_bit:
                g.write(f"t={bit} s: iletim kesildi, kuyrukta kalan {len(kuyruk)} paket atildi\n")
                break
            if not simulasyon_canli(pid, dosya):
                g.write("simulasyon bitti/kapandi\n")
                break
            if D is None and kuyruk:
                w_bas = duvar_saati(dosya, bas)
                if w_bas is not None:
                    D = w_bas - kuyruk[0][0]
                    if D < 0:
                        g.write(f"UYARI: VLC gec basladi, video {-D:.3f} s gec giriyor\n")
                        D = 0.0
                    g.write(f"VLC'nin ilk paketi geldi; her paket {D:.3f} s bekletilip gonderilecek\n")
            while D is not None and kuyruk and kuyruk[0][0] + D <= simdi:
                cikis.sendto(kuyruk.popleft()[1], HEDEF)
                gonderilen += 1
                if ilk is None:
                    ilk = simdi
                    g.write(f"ilk paket gonderildi (duvar saati {ilk:.6f})\n")
        g.write(f"gonderilen paket: {gonderilen}\n")


if __name__ == "__main__":
    main()
