#!/usr/bin/env python3
"""Emulasyon kosusunun ozeti: sonuclar/emulasyon_<tarih>/ klasorundeki pcap'lerden.

Kullanim: python3 scripts/emulasyon_ozet.py sonuclar/emulasyon_<tarih>

Hesaplananlar (tum zamanlar simulasyon saati cinsinden: duvar saati - t0):
  - Giren (tapa) / cikan (tapb) video paketi sayisi, kayip (sadece t <= 60 s)
  - Paket basina gecikme (tapa -> tapb, duvar saatiyle): RTP sira numarasiyla eslenir
  - Kesintiler: tapb'de 1 s'den uzun bosluklar (VLC arabellegi 1000 ms)
  - Gercek zamandan sapma: R1_A1 her hello araliginda bir OSPF Hello gonderir (t = 0,0895 + k x aralik).
    Hello'nun duvar saatinde beklenenden ne kadar gec geldigi = simulasyonun gercek zamanin
    ne kadar gerisinde kaldigi (real-time drift). Qtenv animasyonu yavaslatirsa burada gorunur.
Sonuc klasore ozet.txt olarak da yazilir.
"""
import os
import subprocess
import sys

HELLO_ZAMANI = float(os.environ.get("HELLO_ZAMANI", "0.0895"))  # elmas: emulasyon_calistir.sh TOPO=elmas verir
HELLO_ARALIGI = float(os.environ.get("HELLO_ARALIGI", "10"))  # s, timer profiline gore
KESINTI_ESIGI = 1.0
SIM_SURE = 60.0   # omnetpp.ini sim-time-limit; sonrasinda giren paketler simulasyondan cikamaz


def oku(pcap, filtre, alanlar):
    if not os.path.exists(pcap):
        return []
    cikti = subprocess.run(
        ["tshark", "-r", pcap, "-d", "udp.port==4004,rtp", "-Y", filtre, "-T", "fields"]
        + sum([["-e", a] for a in alanlar], []),
        capture_output=True, text=True).stdout
    return [s.split("\t") for s in cikti.splitlines() if s.strip()]


def main():
    k = sys.argv[1]
    t0 = float(open(os.path.join(k, "t0_duvar_saati.txt")).read())
    satirlar = []
    yaz = satirlar.append

    giren = oku(os.path.join(k, "tapa.pcap"), "rtp", ["frame.time_epoch", "rtp.seq"])
    cikan = oku(os.path.join(k, "tapb.pcap"), "rtp", ["frame.time_epoch", "rtp.seq"])
    hello = oku(os.path.join(k, "tapa.pcap"), "ospf && ip.src==10.1.100.1", ["frame.time_epoch"])

    # Qtenv simulasyon bitince de acik kalir; t > 60 s'de tapa'ya giren paketler kayip sayilmasin.
    giren = [g for g in giren if float(g[0]) - t0 <= SIM_SURE]
    cikan = [c for c in cikan if float(c[0]) - t0 <= SIM_SURE + 1]

    yaz(f"Klasor: {k}")
    yaz(f"Giren video paketi (tapa): {len(giren)}")
    yaz(f"Cikan video paketi (tapb): {len(cikan)}")
    if giren:
        yaz(f"Kayip: {len(giren) - len(cikan)} (%{100 * (len(giren) - len(cikan)) / len(giren):.1f})")
        yaz(f"Ilk video paketi: t = {float(giren[0][0]) - t0:.3f} s")

    # RTP sira numarasiyla esle (16 bit, kosu icinde tasma olmaz: ~3600 paket)
    giris_zamani = {}
    for t, s in giren:
        giris_zamani.setdefault(s, float(t))
    gecikmeler = []
    for t, s in cikan:
        if s in giris_zamani:
            gecikmeler.append((float(t) - t0, (float(t) - giris_zamani[s]) * 1000))
    if gecikmeler:
        g = sorted(d for _, d in gecikmeler)
        yaz(f"Gecikme tapa->tapb (ms): ort {sum(g) / len(g):.2f}, medyan {g[len(g) // 2]:.2f}, "
            f"%99 {g[int(len(g) * 0.99)]:.2f}, en buyuk {g[-1]:.2f}")
        for bas in range(0, 60, 10):
            dilim = [d for t, d in gecikmeler if bas <= t < bas + 10]
            if dilim:
                yaz(f"  t {bas:2d}-{bas + 10:2d} s: {len(dilim):4d} paket, ort gecikme {sum(dilim) / len(dilim):7.2f} ms")

    zamanlar = [float(t) - t0 for t, _ in cikan]
    bosluklar = [(a, b) for a, b in zip(zamanlar, zamanlar[1:]) if b - a > KESINTI_ESIGI]
    yaz(f"Kesintiler (tapb'de > {KESINTI_ESIGI:.0f} s bosluk): "
        + (", ".join(f"{a:.2f}-{b:.2f} s ({b - a:.2f} s)" for a, b in bosluklar) or "yok"))

    yaz(f"Gercek zamandan sapma (OSPF Hello, beklenen t = {HELLO_ZAMANI:g} + {HELLO_ARALIGI:g}k):")
    adim = max(1, round(10 / HELLO_ARALIGI))  # dusuk profilde (1 s) her 10. Hello yazilir
    for i, (t,) in enumerate(hello):
        if i % adim:
            continue
        beklenen = HELLO_ZAMANI + HELLO_ARALIGI * i
        yaz(f"  Hello {i}: beklenen {beklenen:7.3f} s, gelen {float(t) - t0:7.3f} s, "
            f"geride {(float(t) - t0 - beklenen) * 1000:7.1f} ms")

    metin = "\n".join(satirlar)
    print(metin)
    open(os.path.join(k, "ozet.txt"), "w").write(metin + "\n")


if __name__ == "__main__":
    main()
