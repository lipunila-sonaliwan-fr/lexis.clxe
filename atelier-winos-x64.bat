@echo off
copy /Y "bin\windows-x64\" /B .
copy /Y "runtime\macos-arm64\graphique\" /B .
clxe -o atelier --type=graphique --cible=windows-x64 --sortie=out -O3 src/atelier
copy /Y "out\atelier-windows-x64\atelier.exe" /B .
