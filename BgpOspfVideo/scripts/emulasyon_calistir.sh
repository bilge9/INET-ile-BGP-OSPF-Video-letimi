#!/bin/bash
# ---------------------------------------------------------------------------
# Emulasyon kosusu: gercek VLC videosu simulasyondaki OSPF/eBGP agindan gecer.
#
# Kullanim (proje kokunden):
#   bash scripts/emulasyon_calistir.sh                      # Qtenv (grafik arayuz), arizasiz
#   bash scripts/emulasyon_calistir.sh simulations/small_topo/senaryolar/s4_ospf_dugum.xml   # t=20 s'de ariza
#   PROFIL=dusuk bash scripts/emulasyon_calistir.sh ...     # timer profili: varsayilan (bos birakilirsa), dusuk, yuksek
#   ARAYUZ=cmdenv bash scripts/emulasyon_calistir.sh        # pencere yok, tam otomatik (olcum icin)
#   PENCERE=0 ...                                           # alici VLC penceresi acilmaz (sadece kayit)
#   TOPO=elmas bash scripts/emulasyon_calistir.sh simulations/elmas_topo/senaryolar/e3_as1_as2_link.xml
#                                                           # elmas topoloji (D26): alici karti tapd, video t=7 s'de,
#                                                           # simulations/elmas_topo/emulasyon.ini [Config ElmasEmulasyon]
#   KEYINT=60 ...                                           # gonderici anahtar kare araligi (kare; 30 fps'de 60 = 2 s).
#                                                           # Bos: VLC/x264 varsayilani (250 kare + sahne degisimleri). D16.
#
# On kosul (her acilista bir kez): sudo bash scripts/emulasyon_kur.sh
#
# Qtenv modunda: Qtenv acilinca kucuk topolojide "Fast" (F6), elmasta "Express" (F7) dugmesine basin. Simulasyon o an baslar.
#   (Elmas ~8000 olay/s ister; Fast her olayi gunluge yazdigi icin ~2400 olay/s yapabilir, video gec ve bozuk gelir.)
#   Betik simulasyon saatini R1_A1'in tapa'ya gonderdigi OSPF Hello'lardan izler (t = 0,0895 + 10k s,
#   scripts/sim_saati_bekle.py). Video simulasyon saatiyle t=5 s'de baslar, t=60 s'de durur;
#   simulasyon yavaslarsa video da ona gore gec baslar/biter.
#   Run (F5) gercek zamana yetisemez (her paketi canlandirir), video aga giremez: kullanmayin.
#   Qtenv icinde simulasyonu bastan baslatmayin (Rebuild): Qtenv'i kapatip betigi yeniden calistirin.
#
# Zaman cizelgesi (foy Bolum 3): simulasyon t=0'da baslar, video t=5 s'de, simulasyon t=60 s'de biter.
# Kayitlar sonuclar/emulasyon_<tarih>/ altina:
#   tapa.pcap   : simulasyona GIREN video paketleri (gonderici tarafi)
#   tapb.pcap   : simulasyondan CIKAN video paketleri (alici tarafi; TOPO=elmas'ta alici karti tapd, dosya adi
#                 analiz betikleri ayni kalsin diye yine tapb.pcap)
#   alinan.ts   : alicinin kaydettigi video (izlemek icin: vlc alinan.ts)
#   *.sca/*.vec : simulasyon sonuclari, sim.log: simulasyon ciktisi
#   ozet.txt    : paket/kayip/gecikme/kesinti/gercek zamandan sapma (scripts/emulasyon_ozet.py)
# Gecikme, jitter, kayip ve donma bu iki pcap'ten hesaplanir (Adim 5).
# ---------------------------------------------------------------------------
set -e
PROJE=$(cd "$(dirname "$0")/.." && pwd)
OMNETPP=${OMNETPP_ROOT:-$(cd "$PROJE/../.." && pwd)}
INET=${INET_ROOT:-$OMNETPP/samples/inet-4.7.0}
VIDEO=${VIDEO:-$INET/showcases/emulation/videostreaming/OMNEST_PAYLOAD_VIDEO.mkv}
SENARYO=${1:-}
SONUC=${2:-$PROJE/sonuclar/emulasyon_$(date +%Y%m%d_%H%M%S)}
ARAYUZ=${ARAYUZ:-qtenv}
PROFIL=${PROFIL:-varsayilan}
# omnetpp.ini'deki profil sirasi: run 0 varsayilan, 1 dusuk, 2 yuksek. Hello araligi simulasyon saatini izlemek icin.
case "$PROFIL" in
    varsayilan) RUN=0; HELLO_ARALIGI=10 ;;
    dusuk)      RUN=1; HELLO_ARALIGI=1 ;;
    yuksek)     RUN=2; HELLO_ARALIGI=30 ;;
    *) echo "HATA: PROFIL varsayilan, dusuk veya yuksek olmali"; exit 1 ;;
esac
export HELLO_ARALIGI
PENCERE=${PENCERE:-1}
KEYINT=${KEYINT:-}
case "$KEYINT" in ''|*[!0-9]*) [ -z "$KEYINT" ] || { echo "HATA: KEYINT kare sayisi olmali (or. 60)"; exit 1; } ;; esac
VENC=""
[ -n "$KEYINT" ] && VENC="venc=x264{keyint=$KEYINT},"
SIM_SURE=60        # s, omnetpp.ini sim-time-limit
TOPO=${TOPO:-kucuk}
case "$TOPO" in
    kucuk)
        AG_KLASOR=small_topo; INI=omnetpp.ini; CONFIG=Emulasyon
        ALICI_TAP=tapb; ALICI_IP=10.2.100.10; VIDEO_HEDEF=10.2.100.99
        VIDEO_BASLA=5      # s, simulasyon saatiyle: videonun aga girdigi an
        HELLO_ZAMANI=0.0895  # s, R1_A1'in host LAN'ina ilk OSPF Hello'su (Ospfv2InterfaceStateDown: truncnormal(0.1, 0.01); seed-set sabit, uc profilde ayni)
        ;;
    elmas)
        # D26: elmas topoloji. Alici AS4'te (10.4.100.10, kart tapd); gorunen adres 10.4.100.99 (NAT_R4A1.xml).
        AG_KLASOR=elmas_topo; INI=emulasyon.ini; CONFIG=ElmasEmulasyon
        ALICI_TAP=tapd; ALICI_IP=10.4.100.10; VIDEO_HEDEF=10.4.100.99
        VIDEO_BASLA=7      # s, Karar 25 (elmasta son BGP oturumu ~6 s'de kuruluyor)
        HELLO_ZAMANI=0.08988  # s, elmasta R1_A1'in srcHost LAN'ina ilk Hello'su: Cmdenv'de olculdu, uc profilde ayni (D26 README)
        ;;
    *) echo "HATA: TOPO kucuk veya elmas olmali"; exit 1 ;;
esac
VIDEO_ON_HAZIRLIK=$((VIDEO_BASLA - 2))  # s, gonderici VLC'nin baslatildigi an (kodlayici isinsin; paketleri zamanlayici bekletir)
export HELLO_ZAMANI VIDEO_HEDEF

for dev in tapa $ALICI_TAP; do
    ip link show "$dev" >/dev/null 2>&1 || { echo "HATA: $dev yok. Once: sudo bash scripts/emulasyon_kur.sh"; exit 1; }
done
mkdir -p "$SONUC"
echo "PROFIL=$PROFIL (run $RUN), senaryo: ${SENARYO:-yok}, keyint: ${KEYINT:-varsayilan}, topoloji: $TOPO (config $CONFIG, alici karti $ALICI_TAP, video t=$VIDEO_BASLA s, ilk Hello t=$HELLO_ZAMANI s)" > "$SONUC/ayarlar.txt"
echo "Timer profili: $PROFIL"
[ -n "$SENARYO" ] && SENARYO=$(readlink -f "$SENARYO") && cp "$SENARYO" "$SONUC/"

cd "$OMNETPP" && source setenv -q >/dev/null 2>&1
cd "$PROJE/simulations/$AG_KLASOR"
EK=()
[ -n "$SENARYO" ] && EK+=("--*.scenarioManager.script=xmldoc(\"$SENARYO\")")
trap 'kill $(jobs -pr) 2>/dev/null' EXIT

# Kayit, simulasyondan ONCE baslar: ilk OSPF Hello'yu (senkron isareti) kacirmamak icin.
dumpcap -q -i tapa -f "udp port 4004 or ip proto 89" -w "$SONUC/tapa.pcap" >/dev/null 2>&1 &
DUMP_A=$!
dumpcap -q -i $ALICI_TAP -f "udp port 4004" -w "$SONUC/tapb.pcap" >/dev/null 2>&1 &
DUMP_B=$!
# Simulasyon saati: R1_A1'in tapa'ya cikan her OSPF Hello'sunun duvar saati (satir satir).
HELLO_DOSYA="$SONUC/hello_duvar_saati.txt"
tshark -l -q -i tapa -f "ip proto 89 and src host 10.1.100.1" -T fields -e frame.time_epoch \
    > "$HELLO_DOSYA" 2>/dev/null &
HELLO_IZ=$!
sleep 1   # dumpcap/tshark kartlari acsin

if [ "$ARAYUZ" = "qtenv" ]; then
    if [ "$TOPO" = "elmas" ]; then
        echo "Qtenv aciliyor. Ag gorununce Express (F7) dugmesine basin (elmasta Fast yetismez)."
    else
        echo "Qtenv aciliyor. Ag gorununce Fast (F6) dugmesine basin."
    fi
    opp_run -u Qtenv -c $CONFIG -r $RUN -n "../..:$INET/src" -l "$INET/src/INET" \
        --result-dir="$SONUC" "${EK[@]}" $INI > "$SONUC/sim.log" 2>&1 &
else
    echo "Simulasyon basliyor (Cmdenv, gercek zamanli, $SIM_SURE s)..."
    opp_run -u Cmdenv -c $CONFIG -r $RUN -n "../..:$INET/src" -l "$INET/src/INET" \
        --result-dir="$SONUC" --cmdenv-express-mode=true "${EK[@]}" $INI > "$SONUC/sim.log" 2>&1 &
fi
SIM=$!

# Simulasyonun basladigi ani bekle (Qtenv'de dugmeye basilana kadar).
until [ -s "$HELLO_DOSYA" ]; do
    kill -0 $SIM 2>/dev/null || { echo "Simulasyon baslamadan kapandi. sim.log:"; tail -5 "$SONUC/sim.log"; exit 1; }
    sleep 0.05
done
T0=$(python3 -c "print(f'{float(open(\"$HELLO_DOSYA\").readline().split()[0]) - $HELLO_ZAMANI:.6f}')")
echo "$T0" > "$SONUC/t0_duvar_saati.txt"
echo "Simulasyon basladi (ilk OSPF Hello yakalandi)."
bekle() { python3 "$PROJE/scripts/sim_saati_bekle.py" "$HELLO_DOSYA" "$1" $SIM; }

# Alici: 1000 ms arabellek (VLC varsayilani). Goruntu ekranda + dosyaya.
if [ "$PENCERE" = "1" ]; then
    CIKIS="#duplicate{dst=display,dst=std{access=file,mux=ts,dst=$SONUC/alinan.ts}}"
else
    CIKIS="#std{access=file,mux=ts,dst=$SONUC/alinan.ts}"
fi
vlc -q --network-caching=1000 --video-title="Alici (dstHost)" rtp://@$ALICI_IP:4004 --sout "$CIKIS" \
    >"$SONUC/vlc_alici.log" 2>&1 &
VLC_ALICI=$!

# Gonderici VLC, t=3 s'de baslar ve paketlerini video zamanlayiciya (127.0.0.1:5004) gonderir.
# Zamanlayici ilk paketi simulasyon saati t=5,000 s'de, gerisini ayni tempoyla 10.2.100.99:4004'e
# (gorunen adres, NAT_R2A1.xml) iletir ve t=60 s'de keser (scripts/video_zamanlayici.py).
# Neden: VLC ilk paketini baslatildiktan ~1 s sonra gonderir (kodlayici isinmasi, makineye gore degisir).
# --avcodec-hw=none ve deinterlace YOK: kaynak video progresif. Donanim kod cozucusu olmayan makinede
# deinterlace kare hizini 30 -> 60'a cikariyordu (paket hizi ~1,8 kat). Boylece her makinede ayni yayin.
python3 "$PROJE/scripts/video_zamanlayici.py" "$HELLO_DOSYA" $SIM $VIDEO_BASLA $SIM_SURE "$SONUC/zamanlayici.log" &
ZAMANLAYICI=$!
VLC_GONDERICI=""
if bekle $VIDEO_ON_HAZIRLIK >/dev/null; then
    cvlc -q --loop --avcodec-hw=none "$VIDEO" --sout "#transcode{vcodec=h264,${VENC}acodec=mpga,vb=500k,ab=64k,scale=0.25,threads=2}:rtp{mux=ts,dst=127.0.0.1,port=5004}" \
        >"$SONUC/vlc_gonderici.log" 2>&1 &
    VLC_GONDERICI=$!
    bekle $VIDEO_BASLA >/dev/null && echo "Video basladi (simulasyon saati t=$VIDEO_BASLA s)."
    # Zamanlayici t=60 s'de iletimi keser ve kapanir; alici arabellegindeki son 1 s'yi oynatip t=61 s'de kapanir.
    wait $ZAMANLAYICI || true
    kill $VLC_GONDERICI 2>/dev/null || true
    echo "Video durdu (simulasyon saati t=$SIM_SURE s)."
    bekle $((SIM_SURE + 1)) >/dev/null || true
fi
kill $ZAMANLAYICI $VLC_ALICI $DUMP_A $DUMP_B $HELLO_IZ 2>/dev/null || true
sleep 0.5
echo; python3 "$PROJE/scripts/emulasyon_ozet.py" "$SONUC" || true; echo
if [ "$ARAYUZ" = "qtenv" ]; then
    echo "Qtenv acik kalabilir; sonuc dosyalari (.sca/.vec) Qtenv kapatilinca yazilir."
fi
wait $SIM || true
echo "Bitti. Sonuclar: $SONUC"
grep -E "<!> Error" "$SONUC/sim.log" || true
