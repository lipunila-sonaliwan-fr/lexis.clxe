#!/bin/sh
# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
# Suite tests/langage de wdlexis+ exécutée par wdlexisrt (sans compilation) : sortie de
# chaque NN.prg comparée au fichier .attendu.
#   WDLEXIS=/chemin/vers/wdlexis+ tests/wdlexisrt.sh
D=$(cd "$(dirname "$0")/.." && pwd)
SRC="${WDLEXIS:?indiquez WDLEXIS (dossier de wdlexis+)}/tests/langage"
WRT="${WDLEXISRT:-$D/wdlexisrt}"
W=$(mktemp -d)
OK=0; KO=0
for f in "$SRC"/*.prg; do
  n=$(basename "$f" .prg)
  mkdir -p "$W/$n"
  cp "$f" "$W/$n/test.prg"
  printf 'ouvrirbase(":memoire:")\nTEST()\n' > "$W/$n/principal.prg"
  (cd "$W/$n" && "$WRT" principal.prg > sortie.txt 2>&1)
  if cmp -s "$W/$n/sortie.txt" "$SRC/$n.attendu"; then echo "ok   $n"; OK=$((OK+1)); else echo "DIFF $n"; KO=$((KO+1)); fi
done
echo "$OK ok, $KO échec(s)"
rm -rf "$W"
