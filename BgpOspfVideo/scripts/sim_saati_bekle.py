#!/usr/bin/env python3
"""Simulasyon saatini Linux tarafindan izler; verilen degere gelene kadar bekler (emulasyon_calistir.sh kullanir).

Kullanim: python3 sim_saati_bekle.py <hello_dosyasi> <hedef_s> <sim_pid>

Simulasyon saatini su sekilde tahmin eder:
  R1_A1 host LAN'ina (tapa) OSPF Hello'yu simulasyon saatiyle t = 0,0895 + 10k s'de gonderir.
  tshark her Hello'nun duvar saatini <hello_dosyasi>'na bir satir olarak yazar.
  Son Hello k ise:  sim_saati ~= 0,0895 + 10k + (simdi - o Hello'nun duvar saati)
  Yani simulasyon gercek zamanin gerisinde kalirsa (Qtenv yavaslarsa) her Hello'da tahmin duzelir.

Cikis kodu: 0 = hedefe gelindi, 1 = simulasyon bitti/kapandi (surec yok ya da tapa kablosu cekildi).
"""
import os
import sys
import time

HELLO_ZAMANI = float(os.environ.get("HELLO_ZAMANI", "0.0895"))  # elmas: emulasyon_calistir.sh TOPO=elmas verir
HELLO_ARALIGI = float(os.environ.get("HELLO_ARALIGI", "10"))  # s, profile gore (emulasyon_calistir.sh)


def hellolar(dosya):
    try:
        with open(dosya) as f:
            return [float(s.split()[0]) for s in f if s.strip()]
    except (OSError, ValueError, IndexError):
        return []


def tapa_bagli():
    try:
        with open("/sys/class/net/tapa/carrier") as f:
            return f.read().strip() == "1"
    except OSError:
        return False


def duvar_saati(dosya, sim_hedef):
    """sim_hedef simulasyon saatinin tahmini duvar saati (henuz Hello yoksa None)."""
    h = hellolar(dosya)
    if not h:
        return None
    k = len(h) - 1
    return h[-1] + (sim_hedef - (HELLO_ZAMANI + HELLO_ARALIGI * k))


def simulasyon_canli(pid, dosya):
    try:
        os.kill(pid, 0)
    except OSError:
        return False
    return not hellolar(dosya) or tapa_bagli()


def bekle(dosya, hedef, pid):
    while True:
        w = duvar_saati(dosya, hedef)
        if w is not None and time.time() >= w:
            return True
        if not simulasyon_canli(pid, dosya):
            return False
        time.sleep(0.02)


if __name__ == "__main__":
    sys.exit(0 if bekle(sys.argv[1], float(sys.argv[2]), int(sys.argv[3])) else 1)
