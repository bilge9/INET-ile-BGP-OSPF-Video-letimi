#!/bin/bash
# ---------------------------------------------------------------------------
# Emulasyon icin Linux tarafini hazirlar (bir kez, her yeniden baslatmadan sonra).
# Calistirma:  sudo bash scripts/emulasyon_kur.sh
#
# Ne yapar?
#  - Uc sanal Ethernet karti (TAP) olusturur:
#      tapa = AS1'deki srcHost'un "gercek" tarafi  (VLC gonderici buraya baglanir)
#      tapb = AS2'deki dstHost'un "gercek" tarafi  (VLC alici buradan dinler; kucuk topoloji)
#      tapd = AS4'teki dstHost'un "gercek" tarafi  (elmas topoloji, D26; 24.12.2026'da eklendi)
#    tapa iki topolojide ortak: srcHost ikisinde de 10.1.100.10, ag gecidi R1_A1 = 10.1.100.1.
#    Neden ayri bir kart (tapd)? INET kartin yalnizca ilk IPv4 adresini okur (ExtInterface.cc, SIOCGIFADDR);
#    tapb'ye ikinci adres eklenseydi elmasin dstHost'u yanlis adresi (10.2.100.10) alirdi.
#    Kartlar normal kullaniciya ait olur, boylece simulasyon sudo'suz calisir.
#  - Adresler simulasyondaki host adresleriyle ayni (IPv4Config.xml):
#      tapa 10.1.100.10/24 (ag gecidi R1_A1 = 10.1.100.1)
#      tapb 10.2.100.10/24 (ag gecidi R2_A1 = 10.2.100.1)
#      tapd 10.4.100.10/24 (ag gecidi R4_A1 = 10.4.100.1)
#  - Video hedef adresi 10.2.100.99 ("gorunen adres") icin rota: tapa uzerinden R1_A1'e.
#    Neden? Iki kart ayni bilgisayarda. VLC dogrudan 10.2.100.10'a gonderseydi Linux bu adresin
#    kendisinde oldugunu gorup paketi simulasyona hic sokmadan teslim ederdi. 10.2.100.99'a giden
#    paket simulasyonda butun yolu (OSPF + eBGP) yurur; son router R2_A1 NAT ile hedefi
#    10.2.100.10 yapar (omnetpp.ini [Config Emulasyon], docs/KARARLAR.md Karar 6).
#  - Bu kartlarda IPv6'yi kapatir (Linux'un otomatik IPv6 mesajlari simulasyona gurultu olmasin).
# Geri almak icin: sudo bash scripts/emulasyon_kaldir.sh
# ---------------------------------------------------------------------------
set -e
KULLANICI=${SUDO_USER:-$USER}

for dev in tapa tapb tapd; do
    ip link show "$dev" >/dev/null 2>&1 && ip tuntap del mode tap dev "$dev"
    ip tuntap add mode tap dev "$dev" user "$KULLANICI"
    sysctl -q -w net.ipv6.conf.$dev.disable_ipv6=1
done

ip addr add 10.1.100.10/24 dev tapa
ip addr add 10.2.100.10/24 dev tapb
ip addr add 10.4.100.10/24 dev tapd
ip link set dev tapa up
ip link set dev tapb up
ip link set dev tapd up

# Video hedefi: simulasyona tapa uzerinden gir. "onlink": simulasyon calismadigi surece
# kartta tasiyici (carrier) yok; rota yine de kabul edilsin.
ip route add 10.2.100.99/32 via 10.1.100.1 dev tapa onlink
# Elmas: gorunen adres 10.4.100.99 (NAT_R4A1.xml)
ip route add 10.4.100.99/32 via 10.1.100.1 dev tapa onlink

echo "Tamam. Kartlar:"
ip -br addr show dev tapa
ip -br addr show dev tapb
ip -br addr show dev tapd
ip route show 10.2.100.99
ip route show 10.4.100.99
