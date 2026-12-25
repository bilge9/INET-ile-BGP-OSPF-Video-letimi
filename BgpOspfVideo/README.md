# BGP & OSPF Destekli Hibrit Video İletim ve Ağ Performans Analizi

BIL4045 Ağ Benzetimi dersi projesi, OMNeT++ 6.5.0 / INET 4.7.0.

İki topoloji var. Her ikisinde de AS içinde OSPF (Area 0), AS'ler arasında eBGP çalışır. Video iki yolla çalıştırılabilir:
- **Simülasyon:** video trafiği simülasyonun içinde üretilir. Gerçek zamanlı değildir, saniyeler içinde biter.
- **Emülasyon:** gerçek bir VLC videosu, OMNeT++ ExtInterface (TAP kartı) üzerinden simülasyondaki ağdan geçer ve alıcı VLC'de izlenir.

| Topoloji | Router | AS | Klasör |
|---|---|---|---|
| Küçük | 8 | 2 (AS1, AS2) | `simulations/small_topo` |
| Elmas | 30 | 4 (AS1 → AS2 birincil / AS3 yedek → AS4) | `simulations/elmas_topo` |

Zaman çizelgesi (föy Bölüm 3):
- t = 0 s: simülasyon başlar, OSPF ve eBGP komşulukları kurulur.
- t = 5 s: video başlar. Elmasta 7 s'de başlar, çünkü elmasın son BGP oturumu ~6 s'de kuruluyor.
- t = 20 s: arıza olur.
- t = 60 s: simülasyon biter.

INET'in ve OMNeT++'ın kaynak koduna dokunulmadı. Projede tek bir kendi C++ modülü var: `moduller/VideoAlici`. Bu, video alıcısıdır; UdpSink'i genişletir ve kesinti süresini kendisi ölçer.

## 1. Klasör yapısı

```
BgpOspfVideo/
├── README.md                  bu dosya
├── Makefile, .project, .cproject, .oppbuildspec, .settings/   derleme ve OMNeT++ IDE proje dosyaları
├── moduller/                  VideoAlici.ned / .h / .cc (video alıcısı, kesinti ölçümü)
├── simulations/
│   ├── small_topo/            SmallTopo.ned, omnetpp.ini, IPv4Config.xml, OSPFConfig_AS1/2.xml,
│   │   │                      BGPConfig.xml, NAT_R2A1.xml (emülasyon)
│   │   └── senaryolar/        arıza betikleri (ScenarioManager, t = 20 s): s1 … s5, s2b
│   └── elmas_topo/            ElmasTopo.ned, omnetpp.ini, emulasyon.ini, IPv4Config.xml,
│       │                      OSPFConfig_AS1…4.xml, NAT_R4A1.xml
│       ├── bgp/               her sınır router'ının BGP yapılandırması
│       └── senaryolar/        arıza betikleri: e0, e2 … e7
└── scripts/
    ├── derle.sh               projenin C++ modülünü derler (libBgpOspfVideo.so)
    ├── emulasyon_kur.sh       TAP kartlarını kurar (sudo)
    ├── emulasyon_kaldir.sh    TAP kartlarını siler (sudo)
    ├── emulasyon_calistir.sh  gerçek videoyla koşu (Qtenv/Cmdenv + VLC + kayıt)
    └── sim_saati_bekle.py, video_zamanlayici.py, emulasyon_ozet.py   emülasyon betiğinin yardımcıları
```

## 2. Gereksinimler

- Linux. Ubuntu 24.04 üzerinde denendi.
- **OMNeT++ 6.5.0** ve **INET 4.7.0**.
- Yalnız emülasyon için:
  - VLC 3.x (`vlc`, `cvlc`)
  - Wireshark komut satırı araçları (`dumpcap`, `tshark`)
  - Python 3
  - `sudo` yetkisi (TAP kartlarını kurmak için)

```bash
sudo apt install vlc tshark
```

`dumpcap` normal kullanıcıyla kart dinleyebilmeli. Kurulumda "Should non-superusers be able to capture packets?" sorusuna **Yes** deyin. Sonra kullanıcıyı `wireshark` grubuna ekleyin ve oturumu kapatıp açın:

```bash
sudo usermod -aG wireshark $USER
```

## 3. Kurulum (bir kez)

### 3.1 Klasörlerin yeri

Proje klasörü INET'in **yanında** olmalı. Derleme ayarları ve betikler INET'i `../inet-4.7.0` göreli yolunda arar:

```
<omnetpp-6.5.0>/samples/inet-4.7.0
<omnetpp-6.5.0>/samples/BgpOspfVideo      ← bu klasör
```

Klasörün adı farklı olabilir; derlenen kütüphanenin adı her durumda `libBgpOspfVideo.so` olur.

### 3.2 INET: emülasyon özelliğini açıp derlemek

ExtInterface (simülasyonu gerçek ağ kartına bağlayan modül) INET'te varsayılan olarak kapalıdır. Bu bir derleme seçeneğidir; INET'in kaynak kodu değişmez.

```bash
cd <omnetpp-6.5.0>
source setenv
cd samples/inet-4.7.0
opp_featuretool enable NetworkEmulationSupport NetworkEmulationExamples NetworkEmulationShowcases
make makefiles
make -j8 MODE=release
```

Yalnız simülasyon çalıştırılacaksa bu adım atlanabilir. Bu durumda emülasyon config'leri (`Emulasyon`, `ElmasEmulasyon`) çalışmaz.

### 3.3 Projeyi derlemek

Derleme projenin C++ modülünü üretir: proje kökünde `libBgpOspfVideo.so`. `omnetpp.ini` dosyaları bunu `load-libs = ../../BgpOspfVideo` satırıyla her koşuda kendileri yükler.

**Komut satırıyla:**

```bash
cd <omnetpp-6.5.0>/samples/BgpOspfVideo
bash scripts/derle.sh
```

Son satırda `libBgpOspfVideo.so` görünmeli.

**OMNeT++ IDE ile:**
1. File → Import → General → Existing Projects into Workspace. `BgpOspfVideo` klasörünü seçin.
2. INET projesi (`inet`) de çalışma alanında açık olmalı.
3. Project Explorer'da projeye sağ tıklayın → **Build Project**.

## 4. Simülasyonu çalıştırmak (video simülasyonun içinde, gerçek zamansız)

### 4.1 Koşu takımları (config)

| Dosya | Config | Ne |
|---|---|---|
| `small_topo/omnetpp.ini` | `Senaryolar` | 6 senaryo × 3 timer profili = 18 koşu, 60 s |
| | `SenaryolarTekrar` | aynısı, 10 tekrar (farklı rastgele sayı tohumu) = 180 koşu |
| | `SenaryolarUzun` | aynısı, 600 s: 60 s içinde toparlanmayan durumların gerçek süresi |
| | `Emulasyon` | gerçek VLC videosu (bölüm 5) |
| `elmas_topo/omnetpp.ini` | `Elmas` | 7 durum × 3 profil = 21 koşu, 60 s |
| | `ElmasTekrar`, `ElmasUzun` | 10 tekrar / 600 s |
| `elmas_topo/emulasyon.ini` | `ElmasEmulasyon` | gerçek VLC videosu (bölüm 5) |

**Timer profilleri:**

| Profil | OSPF Hello / Dead | BGP Keepalive / Hold |
|---|---|---|
| varsayılan | 10 s / 40 s | 60 s / 180 s |
| düşük | 1 s / 4 s | 1 s / 3 s |
| yüksek | 30 s / 120 s | 180 s / 540 s |

### 4.2 Senaryolar ve koşu numaraları

**Koşu numarası = 3 × senaryo + profil.** Profil numaraları: varsayılan = 0, düşük = 1, yüksek = 2.

**Küçük topoloji** (config `Senaryolar`). Arızasız video yolu: srcHost → R1_A1 → R1_C1 → R1_B1 ══ R2_B1 → R2_C1 → R2_A1 → dstHost.

| No | Senaryo (föy) | t = 20 s'de | Koşu: varsayılan / düşük / yüksek |
|---|---|---|---|
| 0 | S1 Normal operasyon | arıza yok | 0 / 1 / 2 |
| 1 | S2 OSPF link (S2a) | R1_A1–R1_C1 kablosu kopar | 3 / 4 / 5 |
| 2 | S3 eBGP link | R1_B1–R2_B1 kablosu kopar | 6 / 7 / 8 |
| 3 | S4 OSPF node | R1_C1 çöker | 9 / 10 / 11 |
| 4 | S5 eBGP node | R1_B1 çöker | 12 / 13 / 14 |
| 5 | S2 OSPF link (S2b) | R1_C1–R1_B1 kablosu kopar | 15 / 16 / 17 |

**Elmas topoloji** (config `Elmas`). Arızasız video yolu: AS1 → AS2 → AS4 (16 router). Yedek yol AS3 üzerinden.

| No | Durum | Föy | t = 20 s'de | Koşu: varsayılan / düşük / yüksek |
|---|---|---|---|---|
| 0 | e0_normal | S1 | arıza yok | 0 / 1 / 2 |
| 1 | e3_as1_as2_link | S3 | AS1–AS2 eBGP kablosu (R1_B1–R2_B1) kopar | 3 / 4 / 5 |
| 2 | e2_saglayici_link | S2 | AS2 içinde R2_C2–R2_C3 kablosu kopar | 6 / 7 / 8 |
| 3 | e4_musteri_cekirdek | S4 | AS1 içinde R1_C2 çöker | 9 / 10 / 11 |
| 4 | e5_musteri_sinir | S5 | AS1'in sınır router'ı R1_B1 çöker | 12 / 13 / 14 |
| 5 | e6_saglayici_cekirdek | ek | AS2 içinde R2_C2 çöker | 15 / 16 / 17 |
| 6 | e7_saglayici_as | ek | AS2'nin 8 router'ının hepsi çöker | 18 / 19 / 20 |

### 4.3 Tek bir koşuyu Qtenv'de (grafik arayüz) izlemek

**IDE ile:**
1. `simulations/small_topo/omnetpp.ini` (ya da `elmas_topo/omnetpp.ini`) dosyasına sağ tıklayın → **Run As → OMNeT++ Simulation**.
2. Açılan pencerede config olarak `Senaryolar` (elmasta `Elmas`) seçin, sonra koşu numarasını seçin.
3. Qtenv'de **Run (F5)** ile adım adım izleyin, **Fast (F6)** ile hızlandırın.

**Komut satırıyla** (örnek: küçük topoloji, S4, düşük profil = koşu 10):

```bash
cd <omnetpp-6.5.0> && source setenv
cd samples/BgpOspfVideo/simulations/small_topo
opp_run -u Qtenv -c Senaryolar -r 10 -n "../..:../../../inet-4.7.0/src" -l ../../../inet-4.7.0/src/INET omnetpp.ini
```

Elmas (örnek: e7, düşük = koşu 19):

```bash
cd <omnetpp-6.5.0>/samples/BgpOspfVideo/simulations/elmas_topo
opp_run -u Qtenv -c Elmas -r 19 -n "../..:../../../inet-4.7.0/src" -l ../../../inet-4.7.0/src/INET omnetpp.ini
```

**Qtenv'de neye bakılır?**
- Çöken router'ın simgesinde kırmızı çarpı çıkar.
- Bir router'ın yönlendirme tablosuna bakmak için: router'a çift tıklayın → `ipv4` → `routingTable` → `routes`. Arızadan önce ve sonra hedef ağın (küçükte 10.2.100.0/24, elmasta 10.4.100.0/24) ağ geçidinin değiştiği görülür. Elmasta R1_B1'de 10.4.100.0/24'ün ağ geçidi arızadan önce 10.0.1.2 (R2_B1), sonra 10.1.0.38 (R1_B2).

### 4.4 Bütün koşular, pencere açmadan (ölçüm)

```bash
cd <omnetpp-6.5.0>/samples/BgpOspfVideo/simulations/small_topo
opp_runall -j4 opp_run -u Cmdenv -c SenaryolarTekrar -n "../..:../../../inet-4.7.0/src" -l ../../../inet-4.7.0/src/INET --cmdenv-express-mode=true omnetpp.ini
```

- Elmas için `elmas_topo` klasöründe config `ElmasTekrar`.
- 600 s'lik koşular için config `SenaryolarUzun` / `ElmasUzun`.
- `-j4` aynı anda çalışacak koşu sayısıdır.
- Sonuçlar (`.sca`, `.vec`) `results/` klasörüne yazılır.
- Router'ların paket kayıtları (`.pcap`) da yazılır. Bunlar protokol yükü (OSPF/BGP mesajları) için gerekir ama yer kaplar. İstemezseniz komuta `'--*.R*.numPcapRecorders=0'` ekleyin.
- Bu bilgisayarda (12 paralel koşu) `SenaryolarTekrar` ~20 s, `ElmasTekrar` ~1 dk sürdü.
- Her koşu için `<!> Warning: 5 configuration entries had no effect` (elmasta 4) satırı yazılır; **zararsızdır**. Pcap kaydı kapatılınca pcap ayarları ve gerçek videoya ait bir adres satırı kullanılmaz. Koşunun başarılı olduğunu son satırdaki `All runs completed.` gösterir.

## 5. Gerçek videoyla çalıştırmak (emülasyon: ExtInterface + VLC)

Ağ Qtenv penceresinde, video alıcı VLC penceresinde aynı anda izlenir. Gönderici VLC'nin videosu INET'in örnek videosudur: `inet-4.7.0/showcases/emulation/videostreaming/OMNEST_PAYLOAD_VIDEO.mkv`.

**1. TAP kartlarını kurun.** Bunu bilgisayar her açıldığında bir kez yapmak gerekir.

```bash
cd <omnetpp-6.5.0>/samples/BgpOspfVideo
sudo bash scripts/emulasyon_kur.sh
```

Kurulan kartlar:
- `tapa`: video kaynağı tarafı, 10.1.100.10
- `tapb`: küçük topolojinin alıcısı, 10.2.100.10
- `tapd`: elmasın alıcısı, 10.4.100.10

Kaldırmak için: `sudo bash scripts/emulasyon_kaldir.sh`.

**2. Bir senaryoyu çalıştırın** (proje klasöründe):

```bash
PROFIL=dusuk bash scripts/emulasyon_calistir.sh simulations/small_topo/senaryolar/s4_ospf_dugum.xml
```

```bash
TOPO=elmas PROFIL=dusuk bash scripts/emulasyon_calistir.sh simulations/elmas_topo/senaryolar/e3_as1_as2_link.xml
```

- Başka bir senaryo için dosya adını değiştirin: küçükte `s1_normal`, `s2_ospf_link`, `s2b_ospf_link`, `s3_ebgp_link`, `s4_ospf_dugum`, `s5_ebgp_dugum`; elmasta `e0_normal` … `e7_saglayici_as`.
- Profil için `PROFIL=varsayilan`, `dusuk` ya da `yuksek` yazın.

**3. Qtenv açılınca:**
- Küçük topolojide **Fast (F6)** düğmesine basın.
- Elmasta **Express (F7)** düğmesine basın. Elmas saniyede ~8000 olay ister; Fast her olayı günlüğe yazdığı için ~2400 olay/s yapabilir ve video geç, bozuk gelir.
- **Run (F5) kullanmayın:** gerçek zamana yetişemez.
- Express modunda açılan **STOP** penceresini kapatmayın; kenara sürükleyin. Kapatmak simülasyonu durdurur.

**4. Alıcı VLC penceresi açılır.** Video küçükte 5 s'de, elmasta 7 s'de başlar. Arıza 20 s'de olur. 60 s'de simülasyon biter ve terminale bir özet yazılır: kayıp, kesinti, gecikme, gerçek zamandan sapma. Ardından Qtenv'i kapatın. Qtenv içinden yeniden başlatmayın; komutu yeniden çalıştırın.

**Kayıtlar** `sonuclar/emulasyon_<tarih_saat>/` klasörüne yazılır:

| Dosya | Ne |
|---|---|
| `ozet.txt` | kayıp, kesinti, gecikme ve sapmanın özeti |
| `tapa.pcap`, `tapb.pcap` | simülasyona giren ve çıkan video paketleri |
| `alinan.ts` | alıcının kaydettiği video (`vlc alinan.ts` ile izlenir) |
| `*.sca`, `*.vec`, `sim.log` | simülasyon sonuçları ve çıktısı |

Pencere açmadan (ölçüm için) çalıştırmak isterseniz başa `ARAYUZ=cmdenv PENCERE=0` ekleyin.

## 6. Beklenen sonuçlar (kısa)

Video kesinti süresi = arızadan videonun yeniden gelmesine kadar geçen süre. Değerler saf simülasyonda 10 tekrarın ortalamasıdır; ayrıntılar raporda.

| Senaryo | Düşük | Varsayılan | Yüksek | Neden |
|---|---|---|---|---|
| S1, S2 (iki topoloji) | 0 | 0 | 0 | S1'de arıza yok. S2'de kablo kopunca router taşıyıcı kaybını hemen görür, OSPF hemen yeni yol hesaplar. |
| S3 eBGP link | 2,5 s | ~168 s | ~528 s | INET'in BGP'si kablo kopmasına bakmaz; oturum hold süresi dolunca kapanır. 60 s içinde dönmeyenler 600 s'lik koşudan. |
| S4 OSPF node, S5 eBGP node | 3,1 s | 30,1 s | ~100 s | Komşu, çöken router'ı OSPF dead süresi dolunca ölü sayar. |
| Elmas e6 | 2,0 s | 30,1 s | ~100 s | AS2'nin iç BGP oturumu hold süresiyle (3 s) OSPF'ten önce düşer; video AS3'e geçer. |
| Elmas e7 | 2,5 s | ~166 s | ~526 s | AS2 tamamen çöker; video AS3 üzerinden döner. |

Emülasyonda (gerçek VLC videosu) kesinti ~0,1 s daha uzun ölçülür. Sebebi VLC'nin paketleri ~0,2 s'lik kümeler hâlinde göndermesi.

## 7. Sorun giderme

| Belirti | Çözüm |
|---|---|
| `Cannot load library '.../libBgpOspfVideo.so'` | Proje derlenmemiş: `bash scripts/derle.sh` |
| Derlemede `inet/...h: No such file` | INET `../inet-4.7.0` konumunda değil ya da derlenmemiş (bölüm 3.1, 3.2) |
| `ExtUpperEthernetInterface` bulunamadı / emülasyon config'i açılmıyor | INET'te emülasyon özelliği kapalı (bölüm 3.2) |
| `HATA: tapa yok` | `sudo bash scripts/emulasyon_kur.sh` |
| Emülasyonda video hiç gelmiyor | Run (F5) kullanılmış olabilir. Qtenv'i kapatın, komutu yeniden çalıştırın ve Fast (küçük) ya da Express (elmas) düğmesine basın. |
| Elmasta video geç ve bozuk geliyor | Fast yerine Express (F7) kullanın. |
| `dumpcap: You don't have permission` | Kullanıcı `wireshark` grubunda değil (bölüm 2) |

Dosyalardaki yorumlarda geçen "Karar N", "D24" gibi numaralar, ekibin çalışma notlarındaki kararlara ve deneylere atıftır. Bu notlar teslim paketinde yer almıyor; gerekçeler raporda anlatılıyor.
