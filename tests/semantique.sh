#!/bin/sh
# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
# Compile tests/semantique et compare sa sortie à celle de l'interpréteur (attendu.txt).
D=$(cd "$(dirname "$0")/.." && pwd)
CLXE="${CLXE:-$D/clxe}"
T="$D/tests/semantique"
W=$(mktemp -d)
cp "$T/principal.prg" "$T/donnees.txt" "$W/"
"$CLXE" "$W" -o sem > /dev/null 2>&1 || exit 1
(cd "$W/clxe/sem-"* && ./sem > "$W/sortie.txt" 2>&1)
if cmp -s "$W/sortie.txt" "$T/attendu.txt"; then echo "semantique : identique à l'interpréteur"; r=0
else diff "$T/attendu.txt" "$W/sortie.txt"; r=1; fi
rm -rf "$W"
exit $r
