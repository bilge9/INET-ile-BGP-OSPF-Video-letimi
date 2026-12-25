#!/bin/bash
# Projenin kendi C++ modulunu (moduller/VideoAlici) derler -> libBgpOspfVideo.so (proje kokunde).
# INET'e dokunmaz; INET'in derlenmis olmasi gerekir (README "Kurulum").
# omnetpp.ini dosyalarindaki "load-libs = ../../BgpOspfVideo" satiri bu kutuphaneyi her kosuda kendisi yukler.
# Kullanim (proje kokunden): bash scripts/derle.sh
set -e
cd "$(dirname "$0")/.."
source ../../setenv -q >/dev/null 2>&1 || { echo "OMNeT++ setenv bulunamadi (proje <omnetpp>/samples/ altinda olmali)"; exit 1; }
opp_makemake -f --deep --make-so -o BgpOspfVideo -O out -KINET_4_7_0_PROJ=../inet-4.7.0 -DINET_IMPORT -I. \
    -I'$(INET_4_7_0_PROJ)/src' -L'$(INET_4_7_0_PROJ)/src' -l'INET$(D)' \
    -Xsonuclar -Xsimulations -Xscripts -Xout
make MODE=release -j4
ls -l libBgpOspfVideo.so
