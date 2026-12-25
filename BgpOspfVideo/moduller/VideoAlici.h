// VideoAlici: projenin kendi C++ modulu. Aciklama: VideoAlici.ned ve docs/SAVUNMA_MODEL_VE_KOD.md bolum 8.4.
#ifndef __BGPOSPFVIDEO_VIDEOALICI_H
#define __BGPOSPFVIDEO_VIDEOALICI_H

#include "inet/applications/udpapp/UdpSink.h"

using namespace omnetpp;

class VideoAlici : public inet::UdpSink
{
  protected:
    cMessage *bekci = nullptr;      // kesinti bekcisi (self-message, zamanlayici)
    simtime_t kesintiEsigi;         // NED parametresi (100 ms)
    simtime_t sonPaketZamani = -1;  // son alinan video paketinin zamani (-1: henuz paket yok)
    long sonSira = -1;              // son alinan paketin sira numarasi
    bool kesintide = false;
    simtime_t kesintiBaslangici;    // kesintiden once alinan son paketin zamani
    int kesintiSayisi = 0;

    static simsignal_t varisAraligiSinyali;
    static simsignal_t kesintiSuresiSinyali;
    static simsignal_t kesintideKaybolanSinyali;

  public:
    virtual ~VideoAlici();

  protected:
    virtual void initialize(int stage) override;
    virtual void handleMessageWhenUp(cMessage *msg) override;   // OLAY GELINCE: zamanlayici mi, paket mi?
    virtual void processPacket(inet::Packet *pk) override;      // HER VIDEO PAKETINDE
    virtual void finish() override;
    virtual void handleStopOperation(inet::LifecycleOperation *operation) override;
    virtual void handleCrashOperation(inet::LifecycleOperation *operation) override;
};

#endif
