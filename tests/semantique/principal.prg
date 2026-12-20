&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& Comparaison interpréteur / compilé : sémantique fine
? "--- nombres"
? 10 / 4, 10 / 5, 7 % 3, -7 % 3, 7 % -3, 7.5 % 2, 2 ^ 10, 2 ** 0.5, 1e3, 0x1f, 0b101, -9223372036854775807 - 1
? 9223372036854775807 + 1, 3 * 1.5, 1 / 3, "12,5" * 2, "3" + 4, 4 + "3", "a" .. nul .. "b", 5 = 5.0, 5 <> 5.0
? 0.1 + 0.2, 100000000000000000000, 1.0, -0.0, 2 / 0.5
? "abc" < "abd", "b" > "abc", "" < "a", 3 < 3.5, 3.5 <= 3, "jour" $ "Bonjour", "x" $ "abc"
? nul ou "défaut", 0 et "x", faux ou nul, non 0, non nul, sisinon(nul, 1, 2), #"héllo", #{1, 2, 3}
essayer
  ? 1 / 0
capturer e
  ? "capturé :", e
finessayer
essayer
  ? 5 % 0
capturer e
  ? "capturé :", e
finessayer
essayer
  ? {} + 1
capturer e
  ? "capturé :", e
finessayer
essayer
  ? "a" < 1
capturer e
  ? "capturé :", e
finessayer
? "--- boucles"
pour i = 10 a 1 pas -3
  ?? i, ""
suivant
?
pour x = 0 a 1 pas 0.25
  ?? x, ""
suivant
?
pour i = 1 a 10
  si i % 2 = 0
    boucler
  finsi
  si i > 7
    sortir
  finsi
  ?? i, ""
suivant
?
pour i = 1 a 5
  i = i + 1
  ?? i, ""
suivant
?
pour i = "1" a "3"
  ?? i, ""
suivant
?
locale n = 0
tantque n < 3
  n += 1
  pour j = 1 a 3
    si j = 2
      sortir
    finsi
    ?? n * 10 + j, ""
  suivant
fintantque
?
pour chaque k, v dans {10, 20, nom = "x", [5] = "cinq"}
  ?? k, "=", v, ";"
suivant
?
pour chaque v dans es.lignes("donnees.txt")
  ?? "[" + v + "]"
suivant
?
pour chaque v dans nul
  ? "jamais"
suivant
? "--- tables"
nouvelle table t
inserer "a" dans t
inserer "b" dans t
inserer "z" dans t position 1
insérer 9 dans t clef "neuf"
t.nom = "Dupont"
t["Ville"] = "Brest"
? #t, t[1], t.neuf, t.NOM, t["Ville"], t.ville, joindre(t, "-")
retirer de t position 1 dans r
? r, #t
retirer de t dans r
? r, #t
retirer de t clef "neuf" dans r
? r, t.neuf
t[1] += 5
t.nom += "!"
? t[1], t.nom
stocker 7 dans a, b, t[3]
? a, b, t[3], #t
liberer a
? a, type(a)
locale u = {x = 1, y = {z = {1, 2, {w = "profond"}}}}
? u.y.z[3].w, u["X"], u.x
u.y.z[3].w = "modifié"
? u.y.z[3].w
? json({1, "deux", {trois = 3}})
? "--- métatables"
Compte = {}
Compte.__index = Compte
Compte:procédure COMPTE_DEPOSER comme déposer
Compte:procédure COMPTE_TEXTE comme __tostring
Compte:procedure COMPTE_PLUS comme __add
c = fixermétatable({titulaire = "Ada", solde = 0}, Compte)
c:déposer(50)
c:deposer(25)
? texte(c), c.solde
? texte(c + 5)
fixermetatable c, nul
? type(c.deposer)
? "--- noms et appels"
compteur = 0
AUGMENTER()
AUGMENTER()
? compteur, SESSION.COMPTEUR, m->compteur
faire SALUER avec "Ada", "Lovelace"
SALUER("Bob")
? AIRE(3, 4), AIRE(5), appeler(@AIRE, 2, 3)
locale f = @AIRE
? f(6, 7)
locale g = "pas une procédure"
essayer
  ? INCONNUE(1)
capturer e
  ? "capturé :", e
finessayer
? VARIADIQUE(1, 2, 3)
trier(t, @COMPARER)
locale notes = {12, 8, 17, 3}
trier(notes, @DECROISSANT)
? joindre(notes, " ")
? COMPTER_RECURSIF(150)
essayer
  ? COMPTER_RECURSIF(100000)
capturer e
  ? "capturé :", e
finessayer
? "--- erreurs"
essayer
  erreur "montant invalide"
capturer e
  ? "levée :", e
finessayer
essayer
  erreur {code = 42}
capturer e
  ? "table :", e.code
finessayer
essayer
  PROFOND(3)
capturer e
  ? "profond :", e
  ? pileerreur()
finessayer
essayer
  locale k : entier = 1
  k = 1.5
capturer e
  ? "type :", e
finessayer
essayer
  ? TYPEE("x")
capturer e
  ? "type :", e
finessayer
essayer
  ? MAUVAIS_RESULTAT()
capturer e
  ? "type :", e
finessayer
essayer
  locale z = nul
  ? z.champ
capturer e
  ? "indexation :", e
finessayer
essayer
  ? {}:inconnue()
capturer e
  ? "méthode :", e
finessayer
? "--- base"
sql "create table clients(id integer, nom varchar, ville varchar)"
sql "insert into clients values (1, 'Ada', 'Londres'), (2, 'Bob', 'Brest'), (3, 'Cléo', 'Brest')"
sql "select nom from clients where ville = ? order by id" avec "Brest" dans lignes
? #lignes, lignes[1].nom, lignes[2].nom
utiliser clients ordre "id"
? alias(), nbenr(), nom
parcourir pour ville = "Brest"
  ?? nom, ""
finparcourir
?
localiser pour nom = "Bob"
? trouve(), numenr(), nom
continuer
? trouve(), fdf()
compter pour ville = "Brest" dans nb
? nb
aller haut
remplacer ville par "Paris"
aller bas
? clients->nom, ville
ajouter nom par "Dan", id par 4, ville par "Lyon"
? nbenr()
fermer clients
? requête("select count(*) as n from clients")[1].n
? "fin"

procedure AUGMENTER
  locale pas = 1
  compteur += pas
retourner

procedure SALUER(qui, nom)
  ? "Bonjour", qui, nom
retourner

fonction AIRE(l, h)
  si h = nul
    h = l
  finsi
retourner l * h

fonction VARIADIQUE()
  parametres a, b, c
retourner a + b + c

fonction COMPARER(a, b)
retourner texte(a) < texte(b)

fonction DECROISSANT(a, b)
retourner a > b

fonction COMPTER_RECURSIF(n)
  si n <= 0
    retourner 0
  finsi
retourner 1 + COMPTER_RECURSIF(n - 1)

procedure PROFOND(n)
  si n = 0
    erreur "au fond"
  finsi
  PROFOND(n - 1)

procedure COMPTE_DEPOSER(soi, montant)
  soi.solde += montant
retourner

fonction COMPTE_TEXTE(soi)
retourner soi.titulaire + " : " + soi.solde + " €"

fonction COMPTE_PLUS(a, b)
retourner "plus " + b

fonction TYPEE(n : entier) : chaine
retourner "ok"

fonction MAUVAIS_RESULTAT() : entier
retourner "deux"
