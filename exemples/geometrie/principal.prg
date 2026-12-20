&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& Bibliothèque de géométrie : procédures appelées depuis C
globale UNITE = "cm"

fonction AIRE_RECTANGLE(l, h)
retourner l * h

fonction AIRE_CERCLE(r)
retourner arrondi(pi() * r * r, 2)

fonction DECRIRE(forme)
  locale t = {nom = forme.nom, aire = 0}
  si forme.genre = "rectangle"
    t.aire = AIRE_RECTANGLE(forme.l, forme.h)
  sinon
    t.aire = AIRE_CERCLE(forme.r)
  finsi
  t.unite = UNITE + "²"
retourner t

fonction SOMME_JUSQUA(n)
  locale s = 0
  pour i = 1 a n
    s += i
  suivant
retourner s

fonction ECHOUER()
  erreur "échec voulu"
retourner nul
