/* CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
   Appel de la bibliothèque geometrie compilée par clxe :
     clxe exemples/geometrie --type=bibliotheque
     cd exemples/geometrie/clxe/geometrie-linux-x64
     zig cc -DLX_PAS_DE_DEFINITIONS -I. ../../appel.c -o appel -L. -lgeometrie -llexisrt -Wl,-rpath,$ORIGIN */
#include <stdio.h>
#include "geometrie.h"
#include "lexisrt.h"
int lx_somme_jusqua(lx_v *ret, int argc, lx_v *argv);
int main(void) {
  if (wdlexis_initialiser() != 0) { printf("init : %s\n", wdlexis_derniere_erreur()); return 1; }
  char *r = wdlexis_appeler("AIRE_RECTANGLE", "[3, 4]");
  printf("aire = %s\n", r); wdlexis_liberer(r);
  r = wdlexis_appeler("decrire", "[{\"NOM\": \"disque\", \"GENRE\": \"cercle\", \"R\": 2}]");
  printf("décrire = %s\n", r); wdlexis_liberer(r);
  r = wdlexis_appeler("ECHOUER", NULL);
  printf("échouer = %s ; erreur = %s\n", r ? r : "NULL", wdlexis_derniere_erreur());
  lx_v ret = {0}, arg = {LX_ENT, {.i = 1000000}};
  if (lx_somme_jusqua(&ret, 1, &arg) == 0) printf("somme directe = %lld\n", (long long)ret.i);
  printf("version : %s\n", wdlexis_version());
  wdlexis_terminer();
  return 0;
}
