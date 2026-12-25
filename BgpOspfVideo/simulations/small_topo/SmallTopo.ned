package simulations.small_topo;

import inet.networklayer.configurator.ipv4.Ipv4NetworkConfigurator;
import inet.node.bgp.BgpRouter;
import inet.node.ethernet.Eth100M;
import inet.node.ethernet.Eth1G;
import inet.node.inet.Router;
import inet.common.scenario.ScenarioManager;
import inet.node.inet.StandardHost;
import inet.visualizer.canvas.integrated.IntegratedCanvasVisualizer;

// KANALLAR (Karar 22): degerler burada ACIKCA yazili. INET Eth1G/Eth100M ile ayni degerler -> sonuclar degismez.
//   datarate: Eth1G = 1 Gbps, Eth100M = 100 Mbps; sabit (inet/node/ethernet/EthernetLink.ned). OSPF maliyeti = 1 Gbps / datarate.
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

//
// Kucuk topoloji: 2 AS x 4 router = 8 router.
//
// Her AS'de uc rol var:
//   A  = kenar (edge) router  : host'un bagli oldugu router            -> Router (sadece OSPF)
//   C  = cekirdek (core)      : sadece OSPF ile trafik tasiyan router   -> Router (sadece OSPF)
//   B1 = birincil sinir router: eBGP ile karsi AS'ye baglanir           -> BgpRouter (OSPF + BGP)
//   B2 = yedek sinir router   : eBGP yedek cikis                        -> BgpRouter (OSPF + BGP)
//
// BGP sadece sinirda calisir. Sinir router'i karsi AS'den ogrendigi aglari OSPF'e
// "dis rota (E1)" olarak aktarir (redistributeInternal); A ve C bu aglari OSPF'ten ogrenir.
// (Neden A/C'de BGP yok? INET 4.7'nin iBGP rota kurulumundaki kusur -> docs/KARARLAR.md Karar 2)
//
// Link tipleri OSPF maliyetini belirler (omnetpp.ini: referenceBandwidth = 1Gbps):
//   Kablo1G   (Eth1G)   -> maliyet 1Gbps/1Gbps   = 1   (birincil yol: A-C-B1)
//   Kablo100M (Eth100M) -> maliyet 1Gbps/100Mbps = 10  (yedek linkler)
//
// Bu sayede birincil yol A->C->B1 (toplam maliyet 2) olur ve:
//   - C dusunce (OSPF dugum arizasi)      -> A->B1 (10)
//   - A-C linki kopunca (OSPF link ariza) -> A->B1 (10)
//   - C-B1 linki kopunca                   -> A->B1 (10), C->B2->B1 (21) secilmez
// Her arizada tek ve net bir alternatif yol vardir (esit maliyet / ECMP yok).
//
network SmallTopo
{
    @display("bgb=900,450");
    submodules:
        // Yardimci moduller ust satirda: ag cizimiyle ve etiketleriyle cakismasinlar.
        configurator: Ipv4NetworkConfigurator { @display("p=70,50"); }
        visualizer: IntegratedCanvasVisualizer { @display("p=190,50"); }
        // Ariza senaryolarini (t=20 s) XML betikle uygular: crash (dugum), disconnect (link).
        // Betik verilmezse hicbir sey yapmaz. BgpRouter icin "shutdown" kullanilmaz: INET hata veriyor (docs/INET_KISITLARI.md K5).
        scenarioManager: ScenarioManager { @display("p=310,50"); }

        srcHost: StandardHost { @display("p=90,240"); }

        // AS 65001
        R1_A1: Router    { @display("p=200,240"); }
        R1_C1: Router    { @display("p=300,320"); }
        R1_B1: BgpRouter { @display("p=380,160"); }
        R1_B2: BgpRouter { @display("p=380,320"); }

        // AS 65002
        R2_B1: BgpRouter { @display("p=520,160"); }
        R2_B2: BgpRouter { @display("p=520,320"); }
        R2_C1: Router    { @display("p=600,320"); }
        R2_A1: Router    { @display("p=700,240"); }

        dstHost: StandardHost { @display("p=810,240"); }

    connections:
        // DIKKAT: Baglanti sirasi arayuz isimlerini belirler (ilk ethg++ = eth0,
        // ikincisi = eth1 ...). IPv4Config.xml bu siraya gore yazildi; sirayi
        // degistirirseniz adresleri de guncellemeniz gerekir.

        // AS 65001
        srcHost.ethg++ <--> Kablo100M <--> R1_A1.ethg++;   // R1_A1.eth0  (host LAN)
        R1_A1.ethg++   <--> Kablo100M <--> R1_B1.ethg++;   // R1_A1.eth1 - R1_B1.eth0  yedek
        R1_A1.ethg++   <--> Kablo1G   <--> R1_C1.ethg++;   // R1_A1.eth2 - R1_C1.eth0  BIRINCIL
        R1_C1.ethg++   <--> Kablo1G   <--> R1_B1.ethg++;   // R1_C1.eth1 - R1_B1.eth1  BIRINCIL
        R1_C1.ethg++   <--> Kablo100M <--> R1_B2.ethg++;   // R1_C1.eth2 - R1_B2.eth0  yedek
        R1_B1.ethg++   <--> Kablo100M <--> R1_B2.ethg++;   // R1_B1.eth2 - R1_B2.eth1  yedek

        // AS 65002 (AS 65001'in ayna goruntusu)
        dstHost.ethg++ <--> Kablo100M <--> R2_A1.ethg++;   // R2_A1.eth0  (host LAN)
        R2_A1.ethg++   <--> Kablo100M <--> R2_B1.ethg++;   // R2_A1.eth1 - R2_B1.eth0  yedek
        R2_A1.ethg++   <--> Kablo1G   <--> R2_C1.ethg++;   // R2_A1.eth2 - R2_C1.eth0  BIRINCIL
        R2_C1.ethg++   <--> Kablo1G   <--> R2_B1.ethg++;   // R2_C1.eth1 - R2_B1.eth1  BIRINCIL
        R2_C1.ethg++   <--> Kablo100M <--> R2_B2.ethg++;   // R2_C1.eth2 - R2_B2.eth0  yedek
        R2_B1.ethg++   <--> Kablo100M <--> R2_B2.ethg++;   // R2_B1.eth2 - R2_B2.eth1  yedek

        // eBGP (AS'ler arasi) linkler
        R1_B1.ethg++   <--> Kablo100M <--> R2_B1.ethg++;   // R1_B1.eth3 - R2_B1.eth3  birincil cikis
        R1_B2.ethg++   <--> Kablo100M <--> R2_B2.ethg++;   // R1_B2.eth2 - R2_B2.eth2  yedek cikis
}
