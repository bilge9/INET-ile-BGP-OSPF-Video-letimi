// (URETILDI: scripts/elmas_topoloji_uret.py, musteri c=4, saglayici p=6; elle degistirmeyin)
package simulations.elmas_topo;

import inet.networklayer.configurator.ipv4.Ipv4NetworkConfigurator;
import inet.node.bgp.BgpRouter;
import inet.node.ethernet.Eth100M;
import inet.node.ethernet.Eth1G;
import inet.node.inet.Router;
import inet.common.scenario.ScenarioManager;
import inet.node.inet.StandardHost;

// KANALLAR (Karar 22): degerler burada ACIKCA yazili. INET Eth1G/Eth100M ile ayni degerler -> sonuclar degismez.
//   datarate: Eth1G/Eth100M'de sabit (inet/node/ethernet/EthernetLink.ned); OSPF maliyeti = 1 Gbps / datarate.
//   delay (propagation delay, yayilim gecikmesi) = 50 ns = 10 m kablo / 2e8 m/s (INET varsayilani length = 10 m).
//   ber (bit hata orani), per (paket hata orani) = 0: kayip yalniz arizadan gelsin.
channel Kablo1G extends Eth1G
{
    delay = 50ns;
    ber = 0;
    per = 0;
}

channel Kablo100M extends Eth100M
{
    delay = 50ns;
    ber = 0;
    per = 0;
}

// Elmas: AS1 -> (AS2 birincil | AS3 yedek) -> AS4. 30 router. Yapi: scripts/elmas_topoloji_uret.py.
//
// AG TANIMI (sayilar bu dosyadan ve omnetpp.ini / bgp/*.xml dosyalarindan uretildi):
//   AS1 = 65001: R1_C1, R1_C2, R1_C3, R1_C4, R1_A1, R1_B1, R1_B2  (7 router)
//   AS2 = 65002: R2_C1, R2_C2, R2_C3, R2_C4, R2_C5, R2_C6, R2_B1, R2_B2  (8 router)
//   AS3 = 65003: R3_C1, R3_C2, R3_C3, R3_C4, R3_C5, R3_C6, R3_B1, R3_B2  (8 router)
//   AS4 = 65004: R4_C1, R4_C2, R4_C3, R4_C4, R4_B1, R4_B2, R4_A1  (7 router)
//   Router: toplam 30. Hepsi OSPF calistirir (her AS kendi Area 0, OSPFConfig_AS<n>.xml).
//     Router tipi (yalniz OSPF)       : 22
//     BgpRouter tipi (OSPF + BGP, sinir): 8 -> R1_B1, R1_B2, R2_B1, R2_B2, R3_B1, R3_B2, R4_B1, R4_B2
//   Link: toplam 46 = 2 host linki + 44 router linki (16 x Eth1G, 28 x Eth100M).
//   BGP oturumu: 4 eBGP + 4 iBGP = 8.
//     eBGP R1_B1 <-> R2_B1: AS1-AS2 (birincil saglayici)
//     eBGP R1_B2 <-> R3_B1: AS1-AS3 (yedek saglayici)
//     eBGP R2_B2 <-> R4_B1: AS2-AS4
//     eBGP R3_B2 <-> R4_B2: AS3-AS4
//     iBGP AS1: R1_B1 <-> R1_B2
//     iBGP AS2: R2_B1 <-> R2_B2
//     iBGP AS3: R3_B1 <-> R3_B2
//     iBGP AS4: R4_B1 <-> R4_B2
//   Kanal: Kablo1G = 1 Gbps, Kablo100M = 100 Mbps; delay 50 ns; ber = per = 0 (yukaridaki channel tanimlari).
//   Davranis (handleMessage, zamanlayicilar) INET modullerinde: Router/BgpRouter -> Ospfv2, Bgp; srcHost -> UdpBasicApp,
//     PingApp; ariza -> ScenarioManager (senaryolar/*.xml). dstHost alicisi projenin kendi modulu:
//     moduller/VideoAlici (Karar 23). Aciklama: docs/SAVUNMA_MODEL_VE_KOD.md.
//
network ElmasTopo
{
    @display("bgb=1900,860");
    submodules:
        configurator: Ipv4NetworkConfigurator { @display("p=70,40"); }
        scenarioManager: ScenarioManager { @display("p=190,40"); }
        srcHost: StandardHost { @display("p=40,410"); }
        dstHost: StandardHost { @display("p=1860,410"); }
        R1_C1: Router { @display("p=210,410"); }  // AS 65001
        R1_C2: Router { @display("p=300,320"); }  // AS 65001
        R1_C3: Router { @display("p=390,410"); }  // AS 65001
        R1_C4: Router { @display("p=300,500"); }  // AS 65001
        R1_A1: Router { @display("p=130,410"); }  // AS 65001
        R1_B1: BgpRouter { @display("p=470,330"); }  // AS 65001
        R1_B2: BgpRouter { @display("p=470,490"); }  // AS 65001
        R2_C1: Router { @display("p=620,200"); }  // AS 65002
        R2_C2: Router { @display("p=675,104"); }  // AS 65002
        R2_C3: Router { @display("p=785,104"); }  // AS 65002
        R2_C4: Router { @display("p=840,200"); }  // AS 65002
        R2_C5: Router { @display("p=785,295"); }  // AS 65002
        R2_C6: Router { @display("p=675,295"); }  // AS 65002
        R2_B1: BgpRouter { @display("p=540,200"); }  // AS 65002
        R2_B2: BgpRouter { @display("p=920,200"); }  // AS 65002
        R3_C1: Router { @display("p=1050,620"); }  // AS 65003
        R3_C2: Router { @display("p=1105,524"); }  // AS 65003
        R3_C3: Router { @display("p=1215,524"); }  // AS 65003
        R3_C4: Router { @display("p=1270,620"); }  // AS 65003
        R3_C5: Router { @display("p=1215,715"); }  // AS 65003
        R3_C6: Router { @display("p=1105,715"); }  // AS 65003
        R3_B1: BgpRouter { @display("p=970,620"); }  // AS 65003
        R3_B2: BgpRouter { @display("p=1350,620"); }  // AS 65003
        R4_C1: Router { @display("p=1500,410"); }  // AS 65004
        R4_C2: Router { @display("p=1590,320"); }  // AS 65004
        R4_C3: Router { @display("p=1680,410"); }  // AS 65004
        R4_C4: Router { @display("p=1590,500"); }  // AS 65004
        R4_B1: BgpRouter { @display("p=1420,330"); }  // AS 65004
        R4_B2: BgpRouter { @display("p=1420,490"); }  // AS 65004
        R4_A1: Router { @display("p=1760,410"); }  // AS 65004
    connections:
        srcHost.ethg++ <--> Kablo100M <--> R1_A1.ethg++;  // R1_A1.eth0 host LAN
        dstHost.ethg++ <--> Kablo100M <--> R4_A1.ethg++;  // R4_A1.eth0 host LAN
        R1_C1.ethg++ <--> Kablo1G <--> R1_C2.ethg++;  // R1_C1.eth0 - R1_C2.eth0  ic BIRINCIL maliyet 1
        R1_C2.ethg++ <--> Kablo1G <--> R1_C3.ethg++;  // R1_C2.eth1 - R1_C3.eth0  ic BIRINCIL maliyet 1
        R1_C3.ethg++ <--> Kablo100M <--> R1_C4.ethg++;  // R1_C3.eth1 - R1_C4.eth0  ic halka maliyet 10
        R1_C4.ethg++ <--> Kablo100M <--> R1_C1.ethg++;  // R1_C4.eth1 - R1_C1.eth1  ic halka maliyet 11
        R1_A1.ethg++ <--> Kablo1G <--> R1_C1.ethg++;  // R1_A1.eth1 - R1_C1.eth2  ic BIRINCIL maliyet 1
        R1_A1.ethg++ <--> Kablo100M <--> R1_C2.ethg++;  // R1_A1.eth2 - R1_C2.eth2  ic yedek maliyet 10
        R1_C3.ethg++ <--> Kablo1G <--> R1_B1.ethg++;  // R1_C3.eth2 - R1_B1.eth0  ic BIRINCIL maliyet 1
        R1_C2.ethg++ <--> Kablo100M <--> R1_B2.ethg++;  // R1_C2.eth3 - R1_B2.eth0  ic yedek maliyet 10
        R1_B1.ethg++ <--> Kablo100M <--> R1_B2.ethg++;  // R1_B1.eth1 - R1_B2.eth1  ic yedek maliyet 10
        R2_C1.ethg++ <--> Kablo1G <--> R2_C2.ethg++;  // R2_C1.eth0 - R2_C2.eth0  ic BIRINCIL maliyet 1
        R2_C2.ethg++ <--> Kablo1G <--> R2_C3.ethg++;  // R2_C2.eth1 - R2_C3.eth0  ic BIRINCIL maliyet 1
        R2_C3.ethg++ <--> Kablo1G <--> R2_C4.ethg++;  // R2_C3.eth1 - R2_C4.eth0  ic BIRINCIL maliyet 1
        R2_C4.ethg++ <--> Kablo100M <--> R2_C5.ethg++;  // R2_C4.eth1 - R2_C5.eth0  ic halka maliyet 10
        R2_C5.ethg++ <--> Kablo100M <--> R2_C6.ethg++;  // R2_C5.eth1 - R2_C6.eth0  ic halka maliyet 10
        R2_C6.ethg++ <--> Kablo100M <--> R2_C1.ethg++;  // R2_C6.eth1 - R2_C1.eth1  ic halka maliyet 10
        R2_C2.ethg++ <--> Kablo100M <--> R2_C5.ethg++;  // R2_C2.eth2 - R2_C5.eth2  ic capraz maliyet 10
        R2_B1.ethg++ <--> Kablo1G <--> R2_C1.ethg++;  // R2_B1.eth0 - R2_C1.eth2  ic BIRINCIL maliyet 1
        R2_B1.ethg++ <--> Kablo100M <--> R2_C2.ethg++;  // R2_B1.eth1 - R2_C2.eth3  ic yedek maliyet 10
        R2_C4.ethg++ <--> Kablo1G <--> R2_B2.ethg++;  // R2_C4.eth2 - R2_B2.eth0  ic BIRINCIL maliyet 1
        R2_C3.ethg++ <--> Kablo100M <--> R2_B2.ethg++;  // R2_C3.eth2 - R2_B2.eth1  ic yedek maliyet 10
        R3_C1.ethg++ <--> Kablo1G <--> R3_C2.ethg++;  // R3_C1.eth0 - R3_C2.eth0  ic BIRINCIL maliyet 1
        R3_C2.ethg++ <--> Kablo1G <--> R3_C3.ethg++;  // R3_C2.eth1 - R3_C3.eth0  ic BIRINCIL maliyet 1
        R3_C3.ethg++ <--> Kablo1G <--> R3_C4.ethg++;  // R3_C3.eth1 - R3_C4.eth0  ic BIRINCIL maliyet 1
        R3_C4.ethg++ <--> Kablo100M <--> R3_C5.ethg++;  // R3_C4.eth1 - R3_C5.eth0  ic halka maliyet 10
        R3_C5.ethg++ <--> Kablo100M <--> R3_C6.ethg++;  // R3_C5.eth1 - R3_C6.eth0  ic halka maliyet 10
        R3_C6.ethg++ <--> Kablo100M <--> R3_C1.ethg++;  // R3_C6.eth1 - R3_C1.eth1  ic halka maliyet 10
        R3_C2.ethg++ <--> Kablo100M <--> R3_C5.ethg++;  // R3_C2.eth2 - R3_C5.eth2  ic capraz maliyet 10
        R3_B1.ethg++ <--> Kablo100M <--> R3_C1.ethg++;  // R3_B1.eth0 - R3_C1.eth2  ic giris maliyet 10
        R3_B1.ethg++ <--> Kablo100M <--> R3_C2.ethg++;  // R3_B1.eth1 - R3_C2.eth3  ic yedek maliyet 10
        R3_C4.ethg++ <--> Kablo100M <--> R3_B2.ethg++;  // R3_C4.eth2 - R3_B2.eth0  ic cikis maliyet 10
        R3_C3.ethg++ <--> Kablo100M <--> R3_B2.ethg++;  // R3_C3.eth2 - R3_B2.eth1  ic yedek maliyet 10
        R4_C1.ethg++ <--> Kablo1G <--> R4_C2.ethg++;  // R4_C1.eth0 - R4_C2.eth0  ic BIRINCIL maliyet 1
        R4_C2.ethg++ <--> Kablo1G <--> R4_C3.ethg++;  // R4_C2.eth1 - R4_C3.eth0  ic BIRINCIL maliyet 1
        R4_C3.ethg++ <--> Kablo100M <--> R4_C4.ethg++;  // R4_C3.eth1 - R4_C4.eth0  ic halka maliyet 10
        R4_C4.ethg++ <--> Kablo100M <--> R4_C1.ethg++;  // R4_C4.eth1 - R4_C1.eth1  ic halka maliyet 10
        R4_B1.ethg++ <--> Kablo1G <--> R4_C1.ethg++;  // R4_B1.eth0 - R4_C1.eth2  ic BIRINCIL maliyet 1
        R4_B2.ethg++ <--> Kablo100M <--> R4_C2.ethg++;  // R4_B2.eth0 - R4_C2.eth2  ic yedek maliyet 10
        R4_B1.ethg++ <--> Kablo100M <--> R4_B2.ethg++;  // R4_B1.eth1 - R4_B2.eth1  ic yedek maliyet 11
        R4_C3.ethg++ <--> Kablo1G <--> R4_A1.ethg++;  // R4_C3.eth2 - R4_A1.eth1  ic BIRINCIL maliyet 1
        R4_C2.ethg++ <--> Kablo100M <--> R4_A1.ethg++;  // R4_C2.eth3 - R4_A1.eth2  ic yedek maliyet 10
        R1_B1.ethg++ <--> Kablo100M <--> R2_B1.ethg++;  // R1_B1.eth2 - R2_B1.eth2  ebgp AS1-AS2 (birincil saglayici)
        R1_B2.ethg++ <--> Kablo100M <--> R3_B1.ethg++;  // R1_B2.eth2 - R3_B1.eth2  ebgp AS1-AS3 (yedek saglayici)
        R2_B2.ethg++ <--> Kablo100M <--> R4_B1.ethg++;  // R2_B2.eth2 - R4_B1.eth2  ebgp AS2-AS4
        R3_B2.ethg++ <--> Kablo100M <--> R4_B2.ethg++;  // R3_B2.eth2 - R4_B2.eth2  ebgp AS3-AS4
}
