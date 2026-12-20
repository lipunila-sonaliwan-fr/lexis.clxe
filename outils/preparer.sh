#!/bin/sh
# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
# clxe : relie Zig et les bibliothèques de wdlexis+ (linOS, macOS, winOS, ttf, ttf.7z) au dossier de clxe.
#   outils/preparer.sh /chemin/vers/wdlexis+
set -e
W="$1"
if [ -z "$W" ] || [ ! -d "$W" ]; then
  echo "usage : outils/preparer.sh /chemin/vers/wdlexis+" >&2
  exit 2
fi
W=$(cd "$W" && pwd)
D=$(cd "$(dirname "$0")/.." && pwd)
for x in zig linOS macOS winOS ttf ttf.7z; do
  if [ -e "$W/$x" ]; then
    rm -f "$D/$x" 2>/dev/null || true
    if [ ! -e "$D/$x" ]; then ln -s "$W/$x" "$D/$x"; echo "$x → $W/$x"; fi
  else
    echo "absent de wdlexis+ : $x"
  fi
done
