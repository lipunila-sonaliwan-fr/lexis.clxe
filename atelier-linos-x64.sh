#! /usr/bin/sh
cp bin/linux-x64/* .
cp runtime/linux-x64/graphique/* .
./clxe -o atelier --type=graphique --cible=linux-x64 --sortie=out -O3 src/atelier
cp -r out/atelier-linux-x64/atelier .

