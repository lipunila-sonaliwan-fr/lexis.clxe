&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& syntaxe.prg - clxe : analyse syntaxique de Lexis+ (même grammaire que lexis/parser.nim)
&&
&& Résultat : un programme {main, procs}. Chaque procédure (proto) est une table
&& {nom, source, ligne, derniere, nparams, nslots, noms, args, corps, ptypes, rtype, aret,
&& stypes}. Les expressions et instructions sont des tables {k = genre, l = ligne, ...}.
&& Résolution des noms comme dans le runtime : une variable déclarée plus haut (locale,
&& paramètre, pour, pour chaque, parametres, capturer) est une case du cadre ("locale") ;
&& tout autre nom est résolu à l'exécution ("nom").

&& ------------------------------------------------------------------ outils

fonction P_CUR(P)
retourner P.toks[P.p]

fonction P_SUIV(P, k)
  locale i = P.p + k
  si i > #P.toks
    i = #P.toks
  finsi
retourner P.toks[i]

fonction P_AVANCER(P)
  locale t = P.toks[P.p]
  si P.p < #P.toks
    P.p = P.p + 1
  finsi
retourner t

fonction DECRIRE(t)
  si t.k = "fdl"
    retourner "fin de ligne"
  sinonsi t.k = "fdf"
    retourner "fin du fichier"
  sinonsi t.k = "chaine"
    retourner '"' + t.t + '"'
  finsi
retourner "« " + chaine(t.t) + " »"

fonction P_ERR(P, msg)
retourner ERREUR_SYNTAXE(P.source, P_CUR(P).l, msg)

fonction EST_MOT(t, w)
retourner t.k = "nom" et t.t = w

fonction EST_OP(t, o)
retourner t.k = "op" et t.t = o

fonction P_MOT(P, w)
retourner EST_MOT(P.toks[P.p], w)

fonction P_OP(P, o)
retourner EST_OP(P.toks[P.p], o)

procedure P_ATTENDRE_OP(P, o)
  si non P_OP(P, o)
    P_ERR(P, "« " + o + " » attendu au lieu de " + DECRIRE(P_CUR(P)))
  finsi
  P_AVANCER(P)
retourner

procedure P_ATTENDRE_MOT(P, w)
  si non P_MOT(P, w)
    P_ERR(P, "« " + w + " » attendu au lieu de " + DECRIRE(P_CUR(P)))
  finsi
  P_AVANCER(P)
retourner

fonction P_NOM(P)
  si P_CUR(P).k <> "nom"
    P_ERR(P, "identifiant attendu au lieu de " + DECRIRE(P_CUR(P)))
  finsi
retourner P_AVANCER(P)

fonction P_FIN(P)
  locale k = P.toks[P.p].k
retourner k = "fdl" ou k = "fdf"

procedure P_FIN_INSTR(P)
  si P_CUR(P).k = "fdf"
    retourner
  finsi
  si P_CUR(P).k <> "fdl"
    P_ERR(P, "fin d'instruction attendue au lieu de " + DECRIRE(P_CUR(P)))
  finsi
  tantque P_CUR(P).k = "fdl"
    P_AVANCER(P)
  fintantque
retourner

procedure P_SAUTER_LIGNES(P)
  tantque P.toks[P.p].k = "fdl"
    P.p = P.p + 1
  fintantque
retourner

&& ------------------------------------------------------------------ portée

fonction DECLARER(P, nom)
  locale up = CLE(nom)
  locale fs = P.fs
  si fs.names[up] <> nul
    retourner fs.names[up]
  finsi
  locale pr = fs.proto
  locale s = pr.nslots
  pr.nslots = pr.nslots + 1
  inserer nom dans pr.noms
  fs.names[up] = s
retourner s

fonction GENRE_TYPE(nom)
  locale c = CLE(nom)
  faire cas
    cas c = "NOMBRE"
      retourner 1
    cas c = "ENTIER"
      retourner 2
    cas c = "DECIMAL" ou c = "REEL"
      retourner 3
    cas c = "CHAINE" ou c = "TEXTE"
      retourner 4
    cas c = "LOGIQUE" ou c = "BOOLEEN"
      retourner 5
    cas c = "TABLE"
      retourner 6
    cas c = "LISTE"
      retourner 7
    cas c = "PROCEDURE" ou c = "FONCTION"
      retourner 8
    cas c = "OBJET"
      retourner 9
    cas c = "TACHE"
      retourner 10
    cas c = "QUELCONQUE" ou c = "TOUT"
      retourner 0
  fincas
retourner 11

fonction P_TYPE(P)
  locale t = P_CUR(P)
  si t.k <> "nom"
    P_ERR(P, "type attendu après « : » au lieu de " + DECRIRE(t))
  finsi
  P_AVANCER(P)
  locale ty = {genre = GENRE_TYPE(t.t), nullable = faux, nom = t.t}
  si P_OP(P, "?")
    P_AVANCER(P)
    ty.nullable = vrai
  finsi
retourner ty

procedure FIXER_TYPE_CASE(P, slot, ty)
  locale pr = P.fs.proto
  tantque #pr.stypes <= slot
    inserer {genre = 0, nullable = faux, nom = ""} dans pr.stypes
  fintantque
  pr.stypes[slot + 1] = ty
retourner

fonction RESOUDRE(P, t)
  locale s = P.fs.names[t.u]
  si s <> nul
    retourner {k = "locale", slot = s, nom = t.t, l = t.l}
  finsi
retourner {k = "nom", u = t.u, t = t.t, l = t.l}

&& ------------------------------------------------------------------ expressions

fonction P_ARGS(P)
  locale res = {}
  P_ATTENDRE_OP(P, "(")
  si non P_OP(P, ")")
    inserer P_EXPR(P) dans res
    tantque P_OP(P, ",")
      P_AVANCER(P)
      inserer P_EXPR(P) dans res
    fintantque
  finsi
  P_ATTENDRE_OP(P, ")")
retourner res

fonction P_TABLE(P)
  locale ligne = P_CUR(P).l
  P_ATTENDRE_OP(P, "{")
  locale res = {k = "table", l = ligne, items = {}}
  locale kx, vx, nt
  tantque non P_OP(P, "}")
    si P_OP(P, "[")
      P_AVANCER(P)
      kx = P_EXPR(P)
      P_ATTENDRE_OP(P, "]")
      P_ATTENDRE_OP(P, "=")
      vx = P_EXPR(P)
      inserer {clef = vrai, k = kx, v = vx} dans res.items
    sinonsi P_CUR(P).k = "nom" et EST_OP(P_SUIV(P, 1), "=")
      nt = P_AVANCER(P)
      P_AVANCER(P)
      vx = P_EXPR(P)
      inserer {clef = vrai, k = {k = "chaine", v = nt.u, nomclef = vrai, l = nt.l}, v = vx} dans res.items
    sinon
      vx = P_EXPR(P)
      inserer {clef = faux, v = vx} dans res.items
    finsi
    si P_OP(P, ",") ou P_OP(P, ";")
      P_AVANCER(P)
    sinonsi non P_OP(P, "}")
      P_ERR(P, "« , » ou « } » attendu dans la table (ouverte ligne " + chaine(ligne) + ") au lieu de " + DECRIRE(P_CUR(P)))
    finsi
  fintantque
  P_AVANCER(P)
retourner res

fonction P_PRIMAIRE(P)
  locale t = P_CUR(P)
  locale a, e, id
  si t.k = "num"
    P_AVANCER(P)
    si t.ent
      retourner {k = "ent", v = t.iv, l = t.l}
    finsi
    retourner {k = "dec", v = t.nv, t = t.t, l = t.l}
  sinonsi t.k = "chaine"
    P_AVANCER(P)
    retourner {k = "chaine", v = t.t, l = t.l}
  sinonsi t.k = "nom"
    si t.t = "vrai"
      P_AVANCER(P)
      retourner {k = "vrai", l = t.l}
    sinonsi t.t = "faux"
      P_AVANCER(P)
      retourner {k = "faux", l = t.l}
    sinonsi t.t = "nul"
      P_AVANCER(P)
      retourner {k = "nul", l = t.l}
    finsi
    si t.u = "SISINON" et EST_OP(P_SUIV(P, 1), "(")
      P_AVANCER(P)
      a = P_ARGS(P)
      si #a <> 3
        ERREUR_SYNTAXE(P.source, t.l, "sisinon(condition, valeur_si_vrai, valeur_si_faux) attend 3 arguments")
      finsi
      retourner {k = "sisinon", c = a[1], a = a[2], b = a[3], l = t.l}
    finsi
    P_AVANCER(P)
    retourner RESOUDRE(P, t)
  sinonsi t.k = "op"
    si t.t = "("
      P_AVANCER(P)
      e = P_EXPR(P)
      P_ATTENDRE_OP(P, ")")
      retourner {k = "par", e = e, l = t.l}
    sinonsi t.t = "{"
      retourner P_TABLE(P)
    sinonsi t.t = "@"
      P_AVANCER(P)
      id = P_NOM(P)
      retourner {k = "ref", u = id.u, t = id.t, l = t.l}
    finsi
  finsi
retourner P_ERR(P, "expression attendue au lieu de " + DECRIRE(t))

fonction P_POSTFIXE(P)
  locale res = P_PRIMAIRE(P)
  locale t, id, k, a, alias
  tantque vrai
    t = P_CUR(P)
    si EST_OP(t, ".")
      P_AVANCER(P)
      id = P_NOM(P)
      res = {k = "index", o = res, c = {k = "chaine", v = id.u, nomclef = vrai, l = id.l}, l = t.l}
    sinonsi EST_OP(t, "[")
      P_AVANCER(P)
      k = P_EXPR(P)
      P_ATTENDRE_OP(P, "]")
      res = {k = "index", o = res, c = k, l = t.l}
    sinonsi EST_OP(t, "(")
      a = P_ARGS(P)
      res = {k = "appel", f = res, args = a, l = t.l}
    sinonsi EST_OP(t, "{") et (res.k = "nom" ou res.k = "locale" ou res.k = "index")
      res = {k = "appel", f = res, args = {P_TABLE(P)}, l = t.l}
    sinonsi EST_OP(t, ":")
      si EST_MOT(P_SUIV(P, 1), "procedure")
        sortir
      finsi
      P_AVANCER(P)
      id = P_NOM(P)
      si P_OP(P, "{")
        a = {P_TABLE(P)}
      sinon
        a = P_ARGS(P)
      finsi
      res = {k = "methode", o = res, m = id.u, args = a, l = t.l}
    sinonsi EST_OP(t, "->")
      si res.k = "nom"
        alias = res.u
      sinonsi res.k = "locale"
        alias = CLE(res.nom)
      sinon
        P_ERR(P, "« -> » doit suivre un alias de zone")
      finsi
      P_AVANCER(P)
      id = P_NOM(P)
      res = {k = "champ", alias = alias, champ = id.u, l = t.l}
    sinon
      sortir
    finsi
  fintantque
retourner res

fonction P_PUISSANCE(P)
  locale res = P_POSTFIXE(P)
  locale t, r
  si P_OP(P, "^") ou P_OP(P, "**")
    t = P_AVANCER(P)
    r = P_UNAIRE(P)
    res = {k = "bin", op = "^", a = res, b = r, l = t.l}
  finsi
retourner res

fonction P_UNAIRE(P)
  locale t = P_CUR(P)
  locale e
  si EST_OP(t, "-")
    P_AVANCER(P)
    e = P_UNAIRE(P)
    si e.k = "ent"
      retourner {k = "ent", v = 0 - e.v, l = t.l}
    finsi
    si e.k = "dec"
      retourner {k = "dec", v = 0 - e.v, t = "-" + e.t, l = t.l}
    finsi
    retourner {k = "neg", e = e, l = t.l}
  finsi
  si EST_OP(t, "#")
    P_AVANCER(P)
    e = P_UNAIRE(P)
    retourner {k = "long", e = e, l = t.l}
  finsi
  si EST_OP(t, "+")
    P_AVANCER(P)
    retourner P_UNAIRE(P)
  finsi
retourner P_PUISSANCE(P)

fonction P_MULT(P)
  locale res = P_UNAIRE(P)
  locale t, r
  tantque P_CUR(P).k = "op" et (P_CUR(P).t = "*" ou P_CUR(P).t = "/" ou P_CUR(P).t = "%")
    t = P_AVANCER(P)
    r = P_UNAIRE(P)
    res = {k = "bin", op = t.t, a = res, b = r, l = t.l}
  fintantque
retourner res

fonction P_ADD(P)
  locale res = P_MULT(P)
  locale t, r
  tantque P_CUR(P).k = "op" et (P_CUR(P).t = "+" ou P_CUR(P).t = "-")
    t = P_AVANCER(P)
    r = P_MULT(P)
    res = {k = "bin", op = t.t, a = res, b = r, l = t.l}
  fintantque
retourner res

fonction P_CONCAT(P)
  locale res = P_ADD(P)
  locale t, r
  si P_OP(P, "..")
    t = P_AVANCER(P)
    r = P_CONCAT(P)
    res = {k = "bin", op = "..", a = res, b = r, l = t.l}
  finsi
retourner res

fonction P_COMPARAISON(P)
  locale res = P_CONCAT(P)
  locale t, r, op, x
  tantque P_CUR(P).k = "op" et contient({"=", "==", "<>", "!=", "#", "<", ">", "<=", ">=", "$"}, P_CUR(P).t)
    t = P_AVANCER(P)
    x = t.t
    si x = "=="
      op = "="
    sinonsi x = "!=" ou x = "#"
      op = "<>"
    sinon
      op = x
    finsi
    r = P_CONCAT(P)
    res = {k = "bin", op = op, a = res, b = r, l = t.l}
  fintantque
retourner res

fonction P_NEGATION(P)
  locale t, e
  si P_MOT(P, "non")
    t = P_AVANCER(P)
    e = P_NEGATION(P)
    retourner {k = "non", e = e, l = t.l}
  finsi
retourner P_COMPARAISON(P)

fonction P_CONJONCTION(P)
  locale res = P_NEGATION(P)
  locale t, r
  tantque P_MOT(P, "et")
    t = P_AVANCER(P)
    r = P_NEGATION(P)
    res = {k = "et", a = res, b = r, l = t.l}
  fintantque
retourner res

fonction P_EXPR(P)
  locale res = P_CONJONCTION(P)
  locale t, r
  tantque P_MOT(P, "ou")
    t = P_AVANCER(P)
    r = P_CONJONCTION(P)
    res = {k = "ou", a = res, b = r, l = t.l}
  fintantque
retourner res

fonction P_LISTE_EXPR(P)
  locale res = {P_EXPR(P)}
  tantque P_OP(P, ",")
    P_AVANCER(P)
    inserer P_EXPR(P) dans res
  fintantque
retourner res

fonction EST_CIBLE(e)
retourner e.k = "locale" ou e.k = "nom" ou e.k = "index"

fonction P_CIBLE(P)
  locale ligne = P_CUR(P).l
  locale e = P_POSTFIXE(P)
  si non EST_CIBLE(e)
    ERREUR_SYNTAXE(P.source, ligne, "cible d'affectation invalide")
  finsi
retourner e

fonction P_NOM_OU_EXPR(P)
  locale t = P_CUR(P)
  locale s = P_SUIV(P, 1)
  si t.k = "nom" et non EST_OP(s, ".") et non EST_OP(s, "(") et non EST_OP(s, "[") et non EST_OP(s, "->")
    P_AVANCER(P)
    retourner {k = "chaine", v = t.t, l = t.l}
  finsi
retourner P_EXPR(P)

&& ------------------------------------------------------------------ instructions

fonction P_BLOC(P, fins)
  locale res = {}
  tantque vrai
    P_SAUTER_LIGNES(P)
    si P_CUR(P).k = "fdf"
      sortir
    finsi
    si P_CUR(P).k = "nom" et contient(fins, P_CUR(P).t)
      sortir
    finsi
    inserer P_INSTR(P) dans res
  fintantque
retourner res

procedure P_FERMER(P, mot, ligneOuv, ouvreur)
  si non P_MOT(P, mot)
    ERREUR_SYNTAXE(P.source, P_CUR(P).l, "« " + mot + " » manquant pour « " + ouvreur + " » (ligne " + chaine(ligneOuv) + ")")
  finsi
  P_AVANCER(P)
retourner

fonction P_CORPS_BOUCLE(P, fins)
  P.fs.loops = P.fs.loops + 1
  locale r = P_BLOC(P, fins)
  P.fs.loops = P.fs.loops - 1
retourner r

fonction MK(k, l)
retourner {k = k, l = l, e = {}, slots = {}, names = {}, blocks = {}, corps = {}}

fonction ZONE(zk, l)
  locale s = MK("zone", l)
  s.zk = zk
retourner s

fonction MOTS_INSTR()
  si MOTS_INSTRUCTIONS = nul
    globale MOTS_INSTRUCTIONS = {}
    pour chaque w dans {"si", "tantque", "pour", "sortir", "boucler", "faire", "parametres", ;
        "locale", "local", "globale", "retourner", "retour", "stocker", ;
        "nouvelle", "supprimer", "inserer", "retirer", "fixermetatable", "sql", "utiliser", ;
        "selectionner", "fermer", "aller", "sauter", "ajouter", "remplacer", "effacer", ;
        "localiser", "continuer", "chercher", "parcourir", "compter", "liberer", ;
        "erreur", "essayer", "rafraichir", ;
        "envoyer", "inclure", "rediriger", "statut", "entete", "deconnecter", ;
        "sinon", "sinonsi", "finsi", "fintantque", "suivant", "finpour", "cas", ;
        "autrement", "fincas", "finparcourir", "capturer", "finessayer", ;
        "procedure", "fonction", "finprocedure", "finfonction"}
      MOTS_INSTRUCTIONS[w] = vrai
    suivant
  finsi
retourner MOTS_INSTRUCTIONS

fonction P_INSTR(P)
  locale t = P_CUR(P)
  locale res, w, id, a, s, nm, ty, groupe, noms, v, e, ligne, n
  si t.k = "op" et (t.t = "?" ou t.t = "??")
    P_AVANCER(P)
    res = MK("afficher", t.l)
    res.flag = t.t = "?"
    si non P_FIN(P)
      res.e = P_LISTE_EXPR(P)
    finsi
    P_FIN_INSTR(P)
    retourner res
  finsi
  s = P_SUIV(P, 1)
  si t.k = "nom" et MOTS_INSTR()[t.t] = vrai et ;
     non ((t.t = "fixermetatable" ou t.t = "inserer" ou t.t = "retirer") et EST_OP(s, "(")) et ;
     non EST_OP(s, "=") et non EST_OP(s, ".") et non EST_OP(s, "[") et ;
     non EST_OP(s, "+=") et non EST_OP(s, "-=") et non EST_OP(s, ":")
    w = t.t
    P_AVANCER(P)
    faire cas
    cas w = "si"
      res = MK("si", t.l)
      inserer P_EXPR(P) dans res.e
      P_FIN_INSTR(P)
      inserer P_BLOC(P, {"sinonsi", "sinon", "finsi"}) dans res.blocks
      tantque vrai
        si P_MOT(P, "sinonsi") ou (P_MOT(P, "sinon") et EST_MOT(P_SUIV(P, 1), "si"))
          si P_MOT(P, "sinon")
            P_AVANCER(P)
          finsi
          P_AVANCER(P)
          inserer P_EXPR(P) dans res.e
          P_FIN_INSTR(P)
          inserer P_BLOC(P, {"sinonsi", "sinon", "finsi"}) dans res.blocks
        sinonsi P_MOT(P, "sinon")
          P_AVANCER(P)
          P_FIN_INSTR(P)
          inserer P_BLOC(P, {"finsi"}) dans res.blocks
          sortir
        sinon
          sortir
        finsi
      fintantque
      P_FERMER(P, "finsi", t.l, "si")
    cas w = "tantque"
      res = MK("tantque", t.l)
      inserer P_EXPR(P) dans res.e
      P_FIN_INSTR(P)
      res.corps = P_CORPS_BOUCLE(P, {"fintantque"})
      P_FERMER(P, "fintantque", t.l, "tantque")
    cas w = "faire"
      si P_MOT(P, "tantque")
        P_AVANCER(P)
        res = MK("tantque", t.l)
        inserer P_EXPR(P) dans res.e
        P_FIN_INSTR(P)
        res.corps = P_CORPS_BOUCLE(P, {"fintantque"})
        P_FERMER(P, "fintantque", t.l, "faire tantque")
      sinonsi P_MOT(P, "cas")
        P_AVANCER(P)
        P_FIN_INSTR(P)
        res = MK("si", t.l)
        P_SAUTER_LIGNES(P)
        tantque P_MOT(P, "cas")
          P_AVANCER(P)
          inserer P_EXPR(P) dans res.e
          P_FIN_INSTR(P)
          inserer P_BLOC(P, {"cas", "autrement", "fincas"}) dans res.blocks
        fintantque
        si P_MOT(P, "autrement")
          P_AVANCER(P)
          P_FIN_INSTR(P)
          inserer P_BLOC(P, {"fincas"}) dans res.blocks
        finsi
        P_FERMER(P, "fincas", t.l, "faire cas")
      sinon
        id = P_NOM(P)
        a = {}
        si P_MOT(P, "avec")
          P_AVANCER(P)
          a = P_LISTE_EXPR(P)
        finsi
        res = MK("appel", t.l)
        inserer {k = "appel", f = {k = "nom", u = id.u, t = id.t, l = id.l}, args = a, l = t.l} dans res.e
      finsi
    cas w = "pour"
      si P_MOT(P, "chaque")
        P_AVANCER(P)
        res = MK("pourchaque", t.l)
        noms = {P_NOM(P)}
        si P_OP(P, ",")
          P_AVANCER(P)
          inserer P_NOM(P) dans noms
        finsi
        P_ATTENDRE_MOT(P, "dans")
        inserer P_EXPR(P) dans res.e
        P_FIN_INSTR(P)
        pour chaque x dans noms
          inserer DECLARER(P, x.t) dans res.slots
        suivant
        res.corps = P_CORPS_BOUCLE(P, {"suivant", "finpour"})
        si non (P_MOT(P, "suivant") ou P_MOT(P, "finpour"))
          P_FERMER(P, "suivant", t.l, "pour chaque")
        finsi
        P_AVANCER(P)
        si P_CUR(P).k = "nom"
          P_AVANCER(P)
        finsi
      sinon
        res = MK("pour", t.l)
        v = P_NOM(P)
        P_ATTENDRE_OP(P, "=")
        inserer P_EXPR(P) dans res.e
        si non (P_MOT(P, "a") ou P_MOT(P, "jusqua"))
          P_ERR(P, "« a » (ou « jusqua ») attendu dans « pour » au lieu de " + DECRIRE(P_CUR(P)))
        finsi
        P_AVANCER(P)
        inserer P_EXPR(P) dans res.e
        si P_MOT(P, "pas")
          P_AVANCER(P)
          inserer P_EXPR(P) dans res.e
        finsi
        P_FIN_INSTR(P)
        inserer DECLARER(P, v.t) dans res.slots
        res.corps = P_CORPS_BOUCLE(P, {"suivant", "finpour"})
        si non (P_MOT(P, "suivant") ou P_MOT(P, "finpour"))
          P_FERMER(P, "suivant", t.l, "pour")
        finsi
        P_AVANCER(P)
        si P_CUR(P).k = "nom"
          P_AVANCER(P)
        finsi
      finsi
    cas w = "sortir"
      si P.fs.loops = 0
        ERREUR_SYNTAXE(P.source, t.l, "« sortir » hors d'une boucle")
      finsi
      res = MK("sortir", t.l)
    cas w = "boucler"
      si P.fs.loops = 0
        ERREUR_SYNTAXE(P.source, t.l, "« boucler » hors d'une boucle")
      finsi
      res = MK("boucler", t.l)
    cas w = "parametres"
      res = MK("parametres", t.l)
      P.fs.proto.args = vrai
      inserer DECLARER(P, P_NOM(P).t) dans res.slots
      tantque P_OP(P, ",")
        P_AVANCER(P)
        inserer DECLARER(P, P_NOM(P).t) dans res.slots
      fintantque
    cas w = "locale" ou w = "local"
      groupe = {}
      tantque vrai
        nm = P_NOM(P)
        s = MK("locale", nm.l)
        si P_OP(P, ":")
          P_AVANCER(P)
          ty = P_TYPE(P)
          s.typed = vrai
          s.ty = ty
        finsi
        si P_OP(P, "=")
          P_AVANCER(P)
          inserer P_EXPR(P) dans s.e
        finsi
        inserer DECLARER(P, nm.t) dans s.slots
        si s.typed
          FIXER_TYPE_CASE(P, s.slots[1], s.ty)
        finsi
        inserer s dans groupe
        si P_OP(P, ",")
          P_AVANCER(P)
        sinon
          sortir
        finsi
      fintantque
      si #groupe = 1
        res = groupe[1]
      sinon
        res = MK("si", t.l)
        inserer {k = "vrai", l = t.l} dans res.e
        inserer groupe dans res.blocks
      finsi
    cas w = "globale"
      groupe = {}
      tantque vrai
        nm = P_NOM(P)
        P.fs.names[nm.u] = nul
        s = MK("globale", nm.l)
        s.name = nm.u
        si P_OP(P, ":")
          P_AVANCER(P)
          s.ty = P_TYPE(P)
          s.typed = vrai
        finsi
        si P_OP(P, "=")
          P_AVANCER(P)
          inserer P_EXPR(P) dans s.e
        finsi
        inserer s dans groupe
        si P_OP(P, ",")
          P_AVANCER(P)
        sinon
          sortir
        finsi
      fintantque
      si #groupe = 1
        res = groupe[1]
      sinon
        res = MK("si", t.l)
        inserer {k = "vrai", l = t.l} dans res.e
        inserer groupe dans res.blocks
      finsi
    cas w = "retourner" ou w = "retour"
      res = MK("retourner", t.l)
      si non P_FIN(P)
        inserer P_EXPR(P) dans res.e
      finsi
    cas w = "stocker"
      res = MK("stocker", t.l)
      inserer P_EXPR(P) dans res.e
      P_ATTENDRE_MOT(P, "dans")
      inserer P_CIBLE(P) dans res.e
      tantque P_OP(P, ",")
        P_AVANCER(P)
        inserer P_CIBLE(P) dans res.e
      fintantque
    cas w = "nouvelle"
      P_ATTENDRE_MOT(P, "table")
      res = MK("nouvelletable", t.l)
      inserer P_CIBLE(P) dans res.e
      si P_OP(P, "=")
        P_AVANCER(P)
        inserer P_EXPR(P) dans res.e
      finsi
    cas w = "supprimer"
      P_ATTENDRE_MOT(P, "table")
      res = MK("liberer", t.l)
      inserer P_CIBLE(P) dans res.e
    cas w = "liberer"
      res = MK("liberer", t.l)
      inserer RESOUDRE(P, P_NOM(P)) dans res.e
      tantque P_OP(P, ",")
        P_AVANCER(P)
        inserer RESOUDRE(P, P_NOM(P)) dans res.e
      fintantque
    cas w = "inserer"
      res = MK("inserer", t.l)
      inserer P_EXPR(P) dans res.e
      P_ATTENDRE_MOT(P, "dans")
      inserer P_POSTFIXE(P) dans res.e
      si P_MOT(P, "position") ou P_MOT(P, "clef") ou P_MOT(P, "cle")
        res.name = sisinon(P_CUR(P).t = "position", "position", "clef")
        P_AVANCER(P)
        inserer P_EXPR(P) dans res.e
      finsi
    cas w = "retirer"
      res = MK("retirer", t.l)
      si P_MOT(P, "de") ou P_MOT(P, "du")
        P_AVANCER(P)
      finsi
      res.t = P_POSTFIXE(P)
      si P_MOT(P, "position") ou P_MOT(P, "clef") ou P_MOT(P, "cle")
        res.name = sisinon(P_CUR(P).t = "position", "position", "clef")
        P_AVANCER(P)
        res.x = P_EXPR(P)
      finsi
      si P_MOT(P, "dans")
        P_AVANCER(P)
        res.dest = P_CIBLE(P)
      finsi
    cas w = "fixermetatable"
      res = MK("fixermeta", t.l)
      inserer P_EXPR(P) dans res.e
      P_ATTENDRE_OP(P, ",")
      inserer P_EXPR(P) dans res.e
    cas w = "sql"
      res = MK("sql", t.l)
      res.sql = P_EXPR(P)
      res.params = {}
      si P_MOT(P, "avec")
        P_AVANCER(P)
        res.params = P_LISTE_EXPR(P)
      finsi
      si P_MOT(P, "dans")
        P_AVANCER(P)
        res.dest = P_CIBLE(P)
      finsi
    cas w = "erreur"
      res = MK("erreur", t.l)
      inserer P_EXPR(P) dans res.e
    cas w = "essayer"
      res = MK("essayer", t.l)
      P_FIN_INSTR(P)
      inserer P_BLOC(P, {"capturer", "finessayer"}) dans res.blocks
      res.slot = -1
      si P_MOT(P, "capturer")
        P_AVANCER(P)
        si P_CUR(P).k = "nom"
          res.slot = DECLARER(P, P_AVANCER(P).t)
        finsi
        P_FIN_INSTR(P)
        inserer P_BLOC(P, {"finessayer"}) dans res.blocks
      finsi
      P_FERMER(P, "finessayer", t.l, "essayer")
    && ---------------------------------------------------- zones de travail
    cas w = "utiliser"
      res = ZONE("utiliser", t.l)
      si non P_FIN(P)
        res.table = P_NOM_OU_EXPR(P)
        tantque non P_FIN(P)
          si P_MOT(P, "alias")
            P_AVANCER(P)
            res.name = P_NOM(P).u
          sinonsi P_MOT(P, "ordre")
            P_AVANCER(P)
            res.ordre = P_EXPR(P)
          sinonsi P_MOT(P, "filtre")
            P_AVANCER(P)
            res.filtre = P_EXPR(P)
          sinon
            P_ERR(P, "« alias », « ordre » ou « filtre » attendu au lieu de " + DECRIRE(P_CUR(P)))
          finsi
        fintantque
      finsi
    cas w = "selectionner"
      res = ZONE("selectionner", t.l)
      inserer P_NOM_OU_EXPR(P) dans res.e
    cas w = "fermer"
      res = ZONE("fermer", t.l)
      res.name = ""
      si P_MOT(P, "tout")
        res.name = "*"
        P_AVANCER(P)
      sinonsi P_CUR(P).k = "nom"
        res.name = P_AVANCER(P).u
      finsi
    cas w = "aller"
      res = ZONE("aller", t.l)
      res.name = ""
      si P_MOT(P, "haut") ou P_MOT(P, "debut")
        res.name = "haut"
        P_AVANCER(P)
      sinonsi P_MOT(P, "bas") ou P_MOT(P, "fin")
        res.name = "bas"
        P_AVANCER(P)
      sinon
        inserer P_EXPR(P) dans res.e
      finsi
    cas w = "sauter"
      res = ZONE("sauter", t.l)
      si non P_FIN(P)
        inserer P_EXPR(P) dans res.e
      finsi
    cas w = "ajouter" ou w = "remplacer"
      res = ZONE(w, t.l)
      si w = "ajouter" et P_MOT(P, "vide")
        P_AVANCER(P)
      finsi
      si w = "ajouter" et P_MOT(P, "avec")
        P_AVANCER(P)
      finsi
      si w = "remplacer" ou non P_FIN(P)
        tantque vrai
          inserer P_NOM(P).t dans res.names
          P_ATTENDRE_MOT(P, "par")
          inserer P_EXPR(P) dans res.e
          si P_OP(P, ",")
            P_AVANCER(P)
          sinon
            sortir
          finsi
        fintantque
      finsi
    cas w = "effacer" ou w = "continuer" ou w = "rafraichir"
      res = ZONE(w, t.l)
    cas w = "localiser"
      res = ZONE("localiser", t.l)
      si P_MOT(P, "pour")
        P_AVANCER(P)
      finsi
      inserer P_EXPR(P) dans res.e
    cas w = "chercher"
      res = ZONE("chercher", t.l)
      inserer P_EXPR(P) dans res.e
    cas w = "parcourir"
      res = ZONE("parcourir", t.l)
      si P_MOT(P, "pour")
        P_AVANCER(P)
        res.cond = P_EXPR(P)
      finsi
      P_FIN_INSTR(P)
      res.corps = P_CORPS_BOUCLE(P, {"finparcourir"})
      P_FERMER(P, "finparcourir", t.l, "parcourir")
    cas w = "compter"
      res = ZONE("compter", t.l)
      si P_MOT(P, "pour")
        P_AVANCER(P)
        res.cond = P_EXPR(P)
      finsi
      P_ATTENDRE_MOT(P, "dans")
      res.dest = P_CIBLE(P)
    cas w = "procedure" ou w = "fonction"
      ERREUR_SYNTAXE(P.source, t.l, "« " + w + " » inattendu : procédure imbriquée ou bloc non fermé")
    autrement
      si contient({"envoyer", "inclure", "rediriger", "statut", "entete", "deconnecter"}, w)
        ERREUR_SYNTAXE(P.source, t.l, "« " + w + " » est réservé aux pages du serveur wdGestion V")
      finsi
      ERREUR_SYNTAXE(P.source, t.l, "« " + w + " » inattendu ici (bloc non ouvert ?)")
    fincas
    P_FIN_INSTR(P)
    retourner res
  finsi
  && ---- affectation, appel, association de procédure
  ligne = t.l
  e = P_POSTFIXE(P)
  si P_OP(P, "=")
    si non EST_CIBLE(e)
      P_ERR(P, "cible d'affectation invalide")
    finsi
    P_AVANCER(P)
    res = MK("affecter", ligne)
    v = P_EXPR(P)
    res.e = {e, v}
  sinonsi P_OP(P, "+=") ou P_OP(P, "-=")
    si non EST_CIBLE(e)
      P_ERR(P, "cible d'affectation invalide")
    finsi
    res = MK("compose", ligne)
    res.op = sisinon(P_CUR(P).t = "+=", "+", "-")
    P_AVANCER(P)
    v = P_EXPR(P)
    res.e = {e, v}
  sinonsi P_OP(P, ":") et EST_MOT(P_SUIV(P, 1), "procedure")
    P_AVANCER(P)
    P_AVANCER(P)
    res = MK("associer", ligne)
    res.e = {e}
    res.name = P_NOM(P).u
    res.name2 = res.name
    res.comme_nom = vrai
    si P_MOT(P, "comme")
      P_AVANCER(P)
      si P_CUR(P).k = "chaine"
        res.name2 = P_AVANCER(P).t
        res.comme_nom = faux
      sinon
        res.name2 = P_NOM(P).u
      finsi
    finsi
  sinonsi e.k = "appel" ou e.k = "methode"
    res = MK("appel", ligne)
    res.e = {e}
  sinon
    ERREUR_SYNTAXE(P.source, ligne, "instruction inconnue ou incomplète" + sisinon(t.k = "nom", " : « " + chaine(t.t) + " »", ""))
  finsi
  P_FIN_INSTR(P)
retourner res

&& ------------------------------------------------------------------ point d'entrée

&& Le fichier utilise-t-il l'interface graphique ? interface.xxx, paquet("interface"), ui = ...
fonction UTILISE_UI(toks)
  locale n = #toks
  locale t
  pour i = 1 a n - 1
    t = toks[i]
    si t.k = "nom" et t.u = "INTERFACE" et EST_OP(toks[i + 1], ".")
      retourner vrai
    finsi
    si t.k = "nom" et t.u = "PAQUET" et i + 2 <= n et EST_OP(toks[i + 1], "(") et toks[i + 2].k = "chaine" et CLE(toks[i + 2].t) = "INTERFACE"
      retourner vrai
    finsi
  suivant
retourner faux

fonction NOUVELLE_FONC(P, nom, ligne)
  locale pr = {nom = nom, source = P.source, ligne = ligne, derniere = ligne, nparams = 0, nslots = 0, ;
               noms = {}, args = faux, corps = {}, ptypes = {}, rtype = nul, aret = faux, stypes = {}}
retourner {proto = pr, names = {}, loops = 0}

&& Analyse un fichier ; erreur {syntaxe, source, ligne, message} en cas de faute.
fonction ANALYSER(src, source)
  locale P = {toks = JETONS(src, source), p = 1, source = source}
  locale prog = {ui = UTILISE_UI(P.toks)}
  locale t, id, pr, types, anyTyped, slot, ty
  P.fs = NOUVELLE_FONC(P, "programme principal", 1)
  prog.main = P.fs.proto
  prog.procs = {}
  locale mainFs = P.fs
  tantque vrai
    P_SAUTER_LIGNES(P)
    si P_CUR(P).k = "fdf"
      sortir
    finsi
    si P_MOT(P, "procedure") ou P_MOT(P, "fonction")
      t = P_AVANCER(P)
      id = P_NOM(P)
      P.fs = NOUVELLE_FONC(P, id.u, t.l)
      pr = P.fs.proto
      pr.texte = id.t
      si P_OP(P, "(")
        P_AVANCER(P)
        si non P_OP(P, ")")
          types = {}
          anyTyped = faux
          tantque vrai
            slot = DECLARER(P, P_NOM(P).t)
            pr.nparams = pr.nparams + 1
            ty = {genre = 0, nullable = vrai, nom = ""}
            si P_OP(P, ":")
              P_AVANCER(P)
              ty = P_TYPE(P)
              anyTyped = vrai
              FIXER_TYPE_CASE(P, slot, ty)
            finsi
            inserer ty dans types
            si P_OP(P, ",")
              P_AVANCER(P)
            sinon
              sortir
            finsi
          fintantque
          si anyTyped
            pr.ptypes = types
          finsi
        finsi
        P_ATTENDRE_OP(P, ")")
      finsi
      si P_OP(P, ":")
        P_AVANCER(P)
        pr.rtype = P_TYPE(P)
        pr.aret = vrai
      finsi
      P_FIN_INSTR(P)
      pr.corps = P_BLOC(P, {"procedure", "fonction", "finprocedure", "finfonction"})
      pr.derniere = P_CUR(P).l
      si P_MOT(P, "finprocedure") ou P_MOT(P, "finfonction")
        P_AVANCER(P)
        P_FIN_INSTR(P)
      finsi
      inserer pr dans prog.procs
      P.fs = mainFs
    sinonsi P_MOT(P, "finprocedure") ou P_MOT(P, "finfonction")
      P_ERR(P, "« " + P_CUR(P).t + " » sans procédure ouverte")
    sinon
      inserer P_INSTR(P) dans prog.main.corps
    finsi
  fintantque
  prog.main.derniere = P_CUR(P).l
retourner prog
