package moduller;

import inet.applications.udpapp.UdpSink;

//
// VideoAlici: projenin kendi C++ modulu (Karar 23). dstHost'ta video paketlerini alir.
//
// INET'in UdpSink alicisini GENISLETIR (extends): paket alma, soket ve INET'in istatistikleri
// (endToEndDelay, rcvdPkSeqNo, packetReceived) aynen UdpSink'ten gelir; scripts/metrikler.py bunlari okur.
// Bizim ekledigimiz (VideoAlici.cc):
//   - "kesinti bekcisi" adinda bir cMessage zamanlayicisi: her video paketi gelince kesintiEsigi kadar ileri kurulur.
//     Paket gelmeden zamani dolarsa handleMessageWhenUp() onu yakalar -> video kesintisi basladi.
//   - Kesintiden sonraki ilk pakette: kesinti suresi ve arada kaybolan paket sayisi (sira numarasi farkindan).
//   - Her pakette: paketler arasi varis suresi (interarrival time).
//
simple VideoAlici extends UdpSink
{
    parameters:
        @class(VideoAlici);
        // metrikler.py ile ayni esik: 15 ms aralikla gelen videoda 100 ms bosluk = en az 6 paket gelmedi
        double kesintiEsigi @unit(s) = default(100ms);
        @display("i=block/sink;i2=status/green");

        @signal[varisAraligi](type=simtime_t);
        @signal[kesintiSuresi](type=simtime_t);
        @signal[kesintideKaybolan](type=long);
        @statistic[varisAraligi](title="paketler arasi varis suresi (interarrival)"; unit=s; record=vector,histogram; interpolationmode=none);
        @statistic[kesintiSuresi](title="video kesinti suresi"; unit=s; record=vector,count,sum,max; interpolationmode=none);
        @statistic[kesintideKaybolan](title="kesinti sirasinda kaybolan paket"; record=vector,sum; interpolationmode=none);
}
