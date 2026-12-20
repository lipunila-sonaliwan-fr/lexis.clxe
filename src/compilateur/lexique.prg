&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& lexique.prg - clxe : analyse lexicale de Lexis+ (même découpage que lexis/lexer.nim)
&&
&& Le texte est lu octet par octet (binaire.octets) : les lettres accentuées (octets >= 128)
&& font partie des identifiants, comme dans le runtime. Chaque jeton est une table
&& {k, t, u, ent, iv, nv, l} : genre ("nom", "num", "chaine", "op", "fdl", "fdf"), texte
&& (nom, opérateur, contenu décodé d'une chaîne), clef du nom (majuscules sans accents),
&& entier ?, valeur entière, valeur décimale, ligne.

fonction ERREUR_SYNTAXE(source, ligne, msg)
  erreur {syntaxe = vrai, source = source, ligne = ligne, message = msg}
retourner nul

fonction EST_DEBUT_IDENT(c)
retourner (c >= 97 et c <= 122) ou (c >= 65 et c <= 90) ou c = 95 ou c >= 128

fonction EST_IDENT(c)
retourner (c >= 97 et c <= 122) ou (c >= 65 et c <= 90) ou c = 95 ou (c >= 48 et c <= 57) ou c >= 128

fonction EST_CHIFFRE(c)
retourner c >= 48 et c <= 57

fonction EST_HEX(c)
retourner (c >= 48 et c <= 57) ou (c >= 97 et c <= 102) ou (c >= 65 et c <= 70)

fonction VAL_HEX(c)
  si c >= 48 et c <= 57
    retourner c - 48
  sinonsi c >= 97
    retourner c - 87
  finsi
retourner c - 55

fonction EST_LETTRE_ASCII(c)
retourner (c >= 97 et c <= 122) ou (c >= 65 et c <= 90)

&& Découpe src (texte) en jetons ; source : nom du fichier (messages d'erreur).
fonction JETONS(src, source)
  locale B = binaire.octets(src)
  locale n = #B
  locale toks = {}
  locale i = 1
  locale ligne = 1
  locale prof = 0
  locale debutInstr = vrai
  locale c, j, d, k, mot, texte, tk, op, deux, entierTok, s, fin, ferme, hex, v, m
  && #! en tête
  si n >= 2 et B[1] = 35 et B[2] = 33
    tantque i <= n et B[i] <> 10
      i = i + 1
    fintantque
  finsi
  tantque i <= n
    c = B[i]
    && fin de ligne
    si c = 10
      si prof = 0 et #toks > 0 et toks[#toks].k <> "fdl"
        inserer {k = "fdl", l = ligne} dans toks
      finsi
      si prof = 0
        debutInstr = vrai
      finsi
      ligne = ligne + 1
      i = i + 1
      boucler
    finsi
    si c = 32 ou c = 9 ou c = 13 ou c = 12 ou c = 11
      i = i + 1
      boucler
    finsi
    && commentaires
    si c = 42 et debutInstr
      tantque i <= n et B[i] <> 10
        i = i + 1
      fintantque
      boucler
    finsi
    si (c = 38 et i + 1 <= n et B[i + 1] = 38) ou (c = 47 et i + 1 <= n et B[i + 1] = 47)
      tantque i <= n et B[i] <> 10
        i = i + 1
      fintantque
      boucler
    finsi
    && « ; » : continuation en fin de ligne, séparateur sinon
    si c = 59
      j = i + 1
      tantque j <= n et (B[j] = 32 ou B[j] = 9 ou B[j] = 13)
        j = j + 1
      fintantque
      si j + 1 <= n et B[j] = 38 et B[j + 1] = 38
        tantque j <= n et B[j] <> 10
          j = j + 1
        fintantque
      finsi
      si j > n ou B[j] = 10
        i = j
        si i <= n
          ligne = ligne + 1
          i = i + 1
        finsi
        boucler
      finsi
      si prof > 0
        inserer {k = "op", t = ";", l = ligne} dans toks
        debutInstr = faux
      sinon
        si #toks > 0 et toks[#toks].k <> "fdl"
          inserer {k = "fdl", l = ligne} dans toks
        finsi
        debutInstr = vrai
      finsi
      i = i + 1
      boucler
    finsi
    && nombres hexadécimaux (0x1f) et binaires (0b101)
    si c = 48 et i + 2 <= n et (B[i + 1] = 120 ou B[i + 1] = 88 ou B[i + 1] = 98 ou B[i + 1] = 66)
      hex = B[i + 1] = 120 ou B[i + 1] = 88
      si (hex et EST_HEX(B[i + 2])) ou (non hex et (B[i + 2] = 48 ou B[i + 2] = 49))
        j = i + 2
        v = 0
        tantque j <= n et ((hex et (EST_HEX(B[j]) ou B[j] = 95)) ou (non hex et (B[j] = 48 ou B[j] = 49 ou B[j] = 95)))
          si B[j] <> 95
            si hex
              v = v * 16 + VAL_HEX(B[j])
            sinon
              v = v * 2 + (B[j] - 48)
            finsi
          finsi
          j = j + 1
        fintantque
        si j <= n et (EST_DEBUT_IDENT(B[j]) ou EST_CHIFFRE(B[j]))
          ERREUR_SYNTAXE(source, ligne, "nombre mal formé près de « " + binaire.extraire(src, i, j - i + 1) + " »")
        finsi
        inserer {k = "num", t = binaire.extraire(src, i, j - i), l = ligne, ent = vrai, iv = v} dans toks
        debutInstr = faux
        i = j
        boucler
      finsi
    finsi
    && nombres
    si EST_CHIFFRE(c)
      j = i
      entierTok = vrai
      tantque j <= n et EST_CHIFFRE(B[j])
        j = j + 1
      fintantque
      si j + 1 <= n et B[j] = 46 et EST_CHIFFRE(B[j + 1])
        entierTok = faux
        j = j + 1
        tantque j <= n et EST_CHIFFRE(B[j])
          j = j + 1
        fintantque
      finsi
      si j <= n et (B[j] = 101 ou B[j] = 69)
        k = j + 1
        si k <= n et (B[k] = 43 ou B[k] = 45)
          k = k + 1
        finsi
        si k <= n et EST_CHIFFRE(B[k])
          entierTok = faux
          j = k
          tantque j <= n et EST_CHIFFRE(B[j])
            j = j + 1
          fintantque
        finsi
      finsi
      si j <= n et EST_DEBUT_IDENT(B[j])
        ERREUR_SYNTAXE(source, ligne, "nombre mal formé près de « " + binaire.extraire(src, i, j - i + 1) + " »")
      finsi
      texte = binaire.extraire(src, i, j - i)
      tk = {k = "num", t = texte, l = ligne, ent = faux}
      si entierTok
        si ENTIER_TIENT(texte)
          tk.ent = vrai
          tk.iv = nombre(texte)
        sinon
          tk.nv = nombre(texte) + 0.0
        finsi
      sinon
        tk.nv = nombre(texte) + 0.0
      finsi
      inserer tk dans toks
      debutInstr = faux
      i = j
      boucler
    finsi
    && chaînes "..." '...'
    si c = 34 ou c = 39
      s = {}
      j = i + 1
      ferme = faux
      d = 0
      tantque j <= n
        d = B[j]
        si d = c
          ferme = vrai
          sortir
        finsi
        si d = 10
          ERREUR_SYNTAXE(source, ligne, "chaîne non terminée")
        finsi
        si d = 92 et j + 1 <= n
          k = B[j + 1]
          si k = 110
            inserer 10 dans s
          sinonsi k = 116
            inserer 9 dans s
          sinonsi k = 114
            inserer 13 dans s
          sinonsi k = 92 ou k = 34 ou k = 39
            inserer k dans s
          sinon
            inserer 92 dans s
            inserer k dans s
          finsi
          j = j + 2
          boucler
        finsi
        inserer d dans s
        j = j + 1
      fintantque
      si non ferme
        ERREUR_SYNTAXE(source, ligne, "chaîne non terminée")
      finsi
      inserer {k = "chaine", t = binaire.depuisoctets(s), l = ligne} dans toks
      debutInstr = faux
      i = j + 1
      boucler
    finsi
    && chaînes longues [[ ... ]]
    si c = 91 et i + 1 <= n et B[i + 1] = 91
      fin = 0
      j = i + 2
      tantque j + 1 <= n
        si B[j] = 93 et B[j + 1] = 93
          fin = j
          sortir
        finsi
        j = j + 1
      fintantque
      si fin = 0
        ERREUR_SYNTAXE(source, ligne, "chaîne longue [[ ... ]] non terminée")
      finsi
      d = i + 2
      si d + 1 <= fin - 1 et B[d] = 13 et B[d + 1] = 10
        d = d + 2
      sinonsi d <= fin - 1 et B[d] = 10
        d = d + 1
      finsi
      texte = sisinon(fin > d, binaire.extraire(src, d, fin - d), "")
      k = ligne
      pour j = i a fin - 1
        si B[j] = 10
          ligne = ligne + 1
        finsi
      suivant
      inserer {k = "chaine", t = texte, l = k} dans toks
      debutInstr = faux
      i = fin + 2
      boucler
    finsi
    && mots pointés .et. .ou. .non. .v. .f. ...
    si c = 46 et i + 1 <= n et EST_LETTRE_ASCII(B[i + 1])
      j = i + 1
      tantque j <= n et EST_LETTRE_ASCII(B[j])
        j = j + 1
      fintantque
      si j <= n et B[j] = 46
        mot = minuscule(binaire.extraire(src, i + 1, j - i - 1))
        si contient({"et", "ou", "non", "v", "f", "t", "vrai", "faux", "nul", "and", "or", "not"}, mot)
          m = mot
          si mot = "v" ou mot = "t" ou mot = "vrai"
            m = "vrai"
          sinonsi mot = "f" ou mot = "faux"
            m = "faux"
          sinonsi mot = "and"
            m = "et"
          sinonsi mot = "or"
            m = "ou"
          sinonsi mot = "not"
            m = "non"
          finsi
          inserer {k = "nom", t = m, u = majuscule(m), l = ligne} dans toks
          debutInstr = faux
          i = j + 1
          boucler
        finsi
      finsi
    finsi
    && identifiants
    si EST_DEBUT_IDENT(c)
      j = i
      tantque j <= n et EST_IDENT(B[j])
        j = j + 1
      fintantque
      texte = binaire.extraire(src, i, j - i)
      && « jusqu'à » avec une apostrophe droite : un seul mot
      si texte = "jusqu" et j + 1 <= n et B[j] = 39
        k = j + 1
        si k <= n et B[k] = 97
          k = k + 1
        sinonsi k + 1 <= n et B[k] = 195 et B[k + 1] = 160
          k = k + 2
        finsi
        si k > j + 1 et (k > n ou non EST_IDENT(B[k]))
          texte = binaire.extraire(src, i, k - i)
          j = k
        finsi
      finsi
      m = MOTCLE(texte)
      si m <> texte et EST_MOTCLE(m)
        texte = m
      finsi
      inserer {k = "nom", t = texte, u = CLE(texte), l = ligne} dans toks
      debutInstr = faux
      i = j
      boucler
    finsi
    && opérateurs
    op = ""
    si i + 2 <= n et c = 46 et B[i + 1] = 46 et B[i + 2] = 46
      op = "..."
    sinonsi i + 1 <= n
      deux = binaire.extraire(src, i, 2)
      si contient({"==", "<>", "!=", "<=", ">=", "->", "..", "**", "??", "+=", "-="}, deux)
        op = deux
      finsi
    finsi
    si op = ""
      si contient("+-*/%^()[]{},:=<>#$.?@", car(c)) et c < 128
        op = car(c)
      sinon
        j = i + 1
        tantque j <= n et binaire.et(B[j], 0xC0) = 0x80
          j = j + 1
        fintantque
        ERREUR_SYNTAXE(source, ligne, "caractère inattendu : « " + binaire.extraire(src, i, j - i) + " »")
      finsi
    finsi
    si op = "(" ou op = "[" ou op = "{"
      prof = prof + 1
    sinonsi op = ")" ou op = "]" ou op = "}"
      si prof > 0
        prof = prof - 1
      finsi
    finsi
    inserer {k = "op", t = op, l = ligne} dans toks
    debutInstr = faux
    i = i + binaire.longueur(op)
  fintantque
  si prof = 0 et #toks > 0 et toks[#toks].k <> "fdl"
    inserer {k = "fdl", l = ligne} dans toks
  finsi
  inserer {k = "fdf", l = ligne} dans toks
retourner toks

&& Un entier écrit en décimal tient-il sur 64 bits ? (sinon : décimal, comme parseBiggestInt)
fonction ENTIER_TIENT(texte)
  locale t = texte
  tantque longueur(t) > 1 et gauche(t, 1) = "0"
    t = souschaine(t, 2)
  fintantque
  si longueur(t) < 19
    retourner vrai
  finsi
  si longueur(t) > 19
    retourner faux
  finsi
retourner t <= "9223372036854775807"

fonction EST_MOTCLE(m)
  si MOTSCLES = nul
    globale MOTSCLES = {}
    pour chaque w dans {"si", "sinonsi", "sinon", "finsi", "tantque", "fintantque", "faire", "cas", "autrement", ;
        "fincas", "pour", "chaque", "dans", "jusqua", "a", "pas", "suivant", "finpour", "sortir", ;
        "boucler", "procedure", "fonction", "finprocedure", "finfonction", "parametres", ;
        "retourner", "retour", "locale", "local", "globale", "stocker", "liberer", "nouvelle", ;
        "table", "supprimer", "inserer", "retirer", "position", "clef", "cle", "fixermetatable", ;
        "comme", "essayer", "capturer", "finessayer", "erreur", "avec", "sql", "utiliser", "alias", ;
        "ordre", "filtre", "selectionner", "fermer", "tout", "aller", "haut", "bas", "debut", ;
        "sauter", "ajouter", "vide", "remplacer", "par", "effacer", "localiser", "continuer", ;
        "chercher", "parcourir", "finparcourir", "compter", "rafraichir", "de", "du", "fin", ;
        "envoyer", "inclure", "rediriger", "statut", "entete", "deconnecter", ;
        "et", "ou", "non", "vrai", "faux", "nul"}
      MOTSCLES[w] = vrai
    suivant
  finsi
retourner MOTSCLES[m] = vrai
