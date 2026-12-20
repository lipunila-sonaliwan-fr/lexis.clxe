#!/bin/sh
# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
# Suite tests/langage de wdlexis+ compilée par clxe : chaque NN.prg (procédure TEST, base en
# mémoire) est compilé, exécuté, et sa sortie comparée au fichier .attendu.
#   WDLEXIS=/chemin/vers/wdlexis+ tests/langage.sh
D=$(cd "$(dirname "$0")/.." && pwd)
SRC="${WDLEXIS:?indiquez WDLEXIS (dossier de wdlexis+)}/tests/langage"
CLXE="${CLXE:-$D/clxe}"
W=$(mktemp -d)
OK=0; KO=0
for f in "$SRC"/*.prg; do
  n=$(basename "$f" .prg)
  mkdir -p "$W/$n"
  cp "$f" "$W/$n/test.prg"
  printf 'ouvrirbase(":memoire:")\nTEST()\n' > "$W/$n/principal.prg"
  if ! "$CLXE" "$W/$n" -o t > "$W/$n/clxe.log" 2>&1; then echo "CLXE $n"; KO=$((KO+1)); continue; fi
  (cd "$W/$n/clxe/t-"* && ./t > "$W/$n/sortie.txt" 2>&1)
  if cmp -s "$W/$n/sortie.txt" "$SRC/$n.attendu"; then echo "ok   $n"; OK=$((OK+1)); else echo "DIFF $n"; KO=$((KO+1)); fi
done
echo "$OK ok, $KO échec(s)"
rm -rf "$W"
