#! sh
cp bin/macos-arm64/* .
cp runtime/macos-arm64/graphique/* .
xattr -dr com.apple.quarantine clxe
xattr -dr com.apple.quarantine liblexisrt.dylib
xattr -dr com.apple.quarantine liblexisrt-gui.dylib
./clxe -o atelier --type=graphique --cible=macos-arm64 --sortie=out -O3 src/atelier
cp -r linOS out/atelier-macos-arm64/atelier.app/Contents/Resources
#cp -r macOS out/atelier-macos-arm64/atelier.app/Contents/Resources
cp -r winOS out/atelier-macos-arm64/atelier.app/Contents/Resources
cp -r lib out/atelier-macos-arm64/atelier.app/Contents/Resources
cp -r zig out/atelier-macos-arm64/atelier.app/Contents/Resources
cp -r bin out/atelier-macos-arm64/atelier.app/Contents/Resources
cp -r bin/macos-arm64/* out/atelier-macos-arm64/atelier.app/Contents/Resources
cp -r runtime out/atelier-macos-arm64/atelier.app/Contents/Resources
#outils/signer_macos.sh "out/atelier-macos-arm64/atelier.app" "Developer ID Application: Jean-Marc QUERE (XXXXXXXXXX)" notarisation
#cp out/atelier-macos-arm64/atelier-macos.zip ./atelier-macos-arm64.zip
cp -r out/atelier-macos-arm64/atelier.app ./atelier.app
xattr -dr com.apple.quarantine atelier.app
