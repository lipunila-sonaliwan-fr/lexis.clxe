&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& Banc « objets » : métatables, méthodes, tables par clefs, fonctions intégrées
Point = {}
Point.__index = Point
Point:procedure P_NORME comme norme
Point:procedure P_PLUS comme plus
locale total = 0
locale noms = {}
pour i = 1 a 100000
  locale p = fixermetatable({x = i, y = i * 2}, Point)
  locale q = p:plus(p)
  total = total + q:norme()
  inserer majuscule("n" + (i % 10)) dans noms
suivant
? total, #noms, longueur(joindre(noms, ""))

fonction P_NORME(soi)
retourner soi.x + soi.y

fonction P_PLUS(a, b)
retourner fixermetatable({x = a.x + b.x, y = a.y + b.y}, Point)
