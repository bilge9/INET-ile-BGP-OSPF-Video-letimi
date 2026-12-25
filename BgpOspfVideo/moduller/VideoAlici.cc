// VideoAlici: projenin kendi C++ modulu (Karar 23). Aciklama: VideoAlici.ned ve docs/SAVUNMA_MODEL_VE_KOD.md bolum 8.4.
//
// Olay akisi (OMNeT++ cekirdegi her olayda handleMessage cagirir; INET bunu handleMessageWhenUp'a yonlendirir):
//
//   video paketi gelir ---> UdpSink soketi ---> processPacket()
//                                                 - varis araligi kaydet
//                                                 - kesintideysek: kesinti bitti (sure, kaybolan paket)
//                                                 - bekciyi simdi + 100 ms'ye yeniden kur
//
//   100 ms paket gelmez ---> bekci (cMessage) zamani dolar ---> handleMessageWhenUp(bekci)
//                                                 - kesinti basladi (baslangic = son paketin zamani)
//
#include "VideoAlici.h"

#include "inet/applications/base/ApplicationPacket_m.h"

Define_Module(VideoAlici);

simsignal_t VideoAlici::varisAraligiSinyali = registerSignal("varisAraligi");
simsignal_t VideoAlici::kesintiSuresiSinyali = registerSignal("kesintiSuresi");
simsignal_t VideoAlici::kesintideKaybolanSinyali = registerSignal("kesintideKaybolan");

VideoAlici::~VideoAlici()
{
    cancelAndDelete(bekci);   // zamanlayici bizim; FES'te bekliyorsa once cikar, sonra sil
}

void VideoAlici::initialize(int stage)
{
    UdpSink::initialize(stage);   // soket, port, startTime: INET'in UdpSink'i
    if (stage == inet::INITSTAGE_LOCAL) {
        bekci = new cMessage("kesintiBekcisi");
        kesintiEsigi = par("kesintiEsigi");
        WATCH(kesintiSayisi);     // Qtenv'de modulun icinde gorunur
        WATCH(kesintide);
    }
}

void VideoAlici::handleMessageWhenUp(cMessage *msg)
{
    if (msg == bekci) {
        // Son paketten beri kesintiEsigi kadar zaman gecti ve yeni paket gelmedi: kesinti basladi.
        kesintide = true;
        kesintiBaslangici = sonPaketZamani;
        kesintiSayisi++;
        EV_WARN << "VIDEO KESINTISI basladi: son paket t=" << sonPaketZamani << " s, sira " << sonSira << "\n";
        bubble("video kesildi");
        getDisplayString().setTagArg("i2", 0, "status/red");
    }
    else {
        // Bekci degilse: soketten gelen paket ya da UdpSink'in kendi START/STOP zamanlayicisi -> INET'e birak.
        UdpSink::handleMessageWhenUp(msg);
    }
}

void VideoAlici::processPacket(inet::Packet *pk)
{
    simtime_t simdi = simTime();
    long sira = -1;
    if (pk->hasAtFront<inet::ApplicationPacket>())
        sira = pk->peekAtFront<inet::ApplicationPacket>()->getSequenceNumber();

    if (sonPaketZamani >= 0)
        emit(varisAraligiSinyali, simdi - sonPaketZamani);   // interarrival time

    if (kesintide) {
        simtime_t sure = simdi - kesintiBaslangici;
        long kaybolan = (sira >= 0 && sonSira >= 0) ? sira - sonSira - 1 : -1;
        emit(kesintiSuresiSinyali, sure);
        if (kaybolan >= 0)
            emit(kesintideKaybolanSinyali, kaybolan);
        EV_WARN << "VIDEO GERI GELDI: kesinti " << sure << " s, kaybolan paket " << kaybolan << "\n";
        bubble("video geri geldi");
        getDisplayString().setTagArg("i2", 0, "status/green");
        kesintide = false;
    }

    sonPaketZamani = simdi;
    sonSira = sira;
    rescheduleAfter(kesintiEsigi, bekci);   // bekciyi ileri at: 100 ms icinde paket gelirse hic tetiklenmez

    UdpSink::processPacket(pk);   // INET: packetReceived sinyali (gecikme, sira no istatistikleri) ve paketi siler
}

void VideoAlici::finish()
{
    UdpSink::finish();
    // Kosu bittiginde hala kesintideyse: video geri gelmedi (toparlanmadi)
    recordScalar("kesintiSayisi", kesintiSayisi);
    recordScalar("sonundaKesintide", kesintide ? 1 : 0);
    if (kesintide)
        recordScalar("acikKesintiSuresi", simTime() - kesintiBaslangici, "s");
}

void VideoAlici::handleStopOperation(inet::LifecycleOperation *operation)
{
    cancelEvent(bekci);
    UdpSink::handleStopOperation(operation);
}

void VideoAlici::handleCrashOperation(inet::LifecycleOperation *operation)
{
    cancelEvent(bekci);
    UdpSink::handleCrashOperation(operation);
}
