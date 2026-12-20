&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& generation.prg - clxe : traduction de l'arbre syntaxique en C (lexisrt.h)
&&
&& Chaque procédure devient une fonction C  int P_n(lx_v *ret, int argc, lx_v *argv)
&& qui renvoie 0 (succès) ou 1 (erreur gardée par le runtime). Ses variables locales sont
&& un tableau L[], ses valeurs intermédiaires un tableau T[] (libérées à la fin de chaque
&& instruction). Les opérations simples (nombres, logiques, comparaisons, listes) sont
&& calculées par les fonctions en ligne de lexisrt.h ; les autres par le runtime (lxr_*).
&& La sémantique suit l'interpréteur par l'arbre (lexis/interp.nim) : ordre d'évaluation,
&& messages d'erreur, résolution des noms.

&& ------------------------------------------------------------------ état global

procedure GEN_INIT(options)
  globale GEN = {}
  GEN.consts = {}         && lignes C des constantes
  GEN.cmap = {}           && texte de la constante -> nom C
  GEN.noms = {}           && noms internés (ordre)
  GEN.nmap = {}           && nom -> indice (0..)
  GEN.procs = {}          && NOM -> {c, proto}
  GEN.ordre = {}          && protos dans l'ordre
  GEN.pinfos = {}
  GEN.ncond = 0
  GEN.nk = 0
  GEN.options = options
retourner

fonction NOM_ID(nom)
  locale i = GEN.nmap[nom]
  si i = nul
    i = #GEN.noms
    inserer nom dans GEN.noms
    GEN.nmap[nom] = i
  finsi
retourner "N[" + chaine(i) + "]"

fonction CONST_CHAINE(s)
  locale clef = "s:" + s
  locale nom = GEN.cmap[clef]
  si nom = nul
    GEN.nk = GEN.nk + 1
    nom = "K" + chaine(GEN.nk)
    GEN.cmap[clef] = nom
    inserer "LX_CHAINE_LIT(" + nom + ", " + chaine(binaire.longueur(s)) + ", " + C_CHAINE(s) + ");" dans GEN.consts
  finsi
retourner "&" + nom

fonction CONST_ENT(v)
  locale clef = "i:" + chaine(v)
  locale nom = GEN.cmap[clef]
  si nom = nul
    GEN.nk = GEN.nk + 1
    nom = "K" + chaine(GEN.nk)
    GEN.cmap[clef] = nom
    inserer "static const lx_v " + nom + " = {LX_ENT, {.i = " + ENTIER_TEXTE(v) + "}};" dans GEN.consts
  finsi
retourner "&" + nom

fonction TEXTE_DEC(e)
  && texte C d'un décimal : celui du source (même arrondi que le runtime)
  locale t = e.t
  si t = nul
    t = chaine(e.v)
  finsi
  si non contient(t, ".") et non contient(t, "e") et non contient(t, "E")
    t = t + ".0"
  finsi
retourner t

fonction CONST_DEC(e)
  locale t = TEXTE_DEC(e)
  locale clef = "d:" + t
  locale nom = GEN.cmap[clef]
  si nom = nul
    GEN.nk = GEN.nk + 1
    nom = "K" + chaine(GEN.nk)
    GEN.cmap[clef] = nom
    inserer "static const lx_v " + nom + " = {LX_DEC, {.n = " + t + "}};" dans GEN.consts
  finsi
retourner "&" + nom

fonction CONST_SPECIALE(genre)
  && nul, vrai, faux
  locale nom = GEN.cmap["x:" + genre]
  si nom = nul
    nom = "K_" + majuscule(genre)
    GEN.cmap["x:" + genre] = nom
    si genre = "nul"
      inserer "static const lx_v K_NUL = {LX_NUL, {.i = 0}};" dans GEN.consts
    sinonsi genre = "vrai"
      inserer "static const lx_v K_VRAI = {LX_LOG, {.b = 1}};" dans GEN.consts
    sinon
      inserer "static const lx_v K_FAUX = {LX_LOG, {.b = 0}};" dans GEN.consts
    finsi
  finsi
retourner "&" + nom

&& ------------------------------------------------------------------ fonction en cours

fonction NOUVELLE_F(proto)
retourner {lignes = {}, tp = 0, nt = 0, nc = 0, lab = 0, err = "lx_err", boucles = {}, proto = proto, ind = "  ", conds = {}}

procedure EMIT(F, s)
  inserer F.ind + s dans F.lignes
retourner

procedure ENTRER_BLOC(F)
  F.ind = F.ind + "  "
retourner

procedure SORTIR_BLOC(F)
  F.ind = gauche(F.ind, longueur(F.ind) - 2)
retourner

fonction TEMP(F)
  locale k = F.tp
  F.tp = F.tp + 1
  si F.tp > F.nt
    F.nt = F.tp
  finsi
retourner k

fonction TR(k)
retourner "&T[" + chaine(k) + "]"

fonction LR(slot)
retourner "&L[" + chaine(slot) + "]"

fonction COND_VAR(F)
  locale c = "c" + chaine(F.nc)
  F.nc = F.nc + 1
retourner c

fonction ETIQ(F, base)
  F.lab = F.lab + 1
retourner base + chaine(F.lab)

&& libère les temporaires à partir de k
procedure LIBERER_TEMPS(F, k)
  locale i = k
  tantque i < F.tp
    EMIT(F, "lx_vider(&T[" + chaine(i) + "]);")
    i = i + 1
  fintantque
  F.tp = k
retourner

fonction OK(F, appel)
retourner "if (" + appel + ") goto " + F.err + ";"

&& ------------------------------------------------------------------ expressions

&& Opérande : {r = référence C (lx_v *), t = temporaire ou -1}
fonction GX(F, e)
  locale k = e.k
  faire cas
  cas k = "locale"
    retourner {r = LR(e.slot), t = -1}
  cas k = "ent"
    retourner {r = CONST_ENT(e.v), t = -1}
  cas k = "dec"
    retourner {r = CONST_DEC(e), t = -1}
  cas k = "chaine"
    retourner {r = CONST_CHAINE(e.v), t = -1}
  cas k = "nul" ou k = "vrai" ou k = "faux"
    retourner {r = CONST_SPECIALE(k), t = -1}
  cas k = "par"
    retourner GX(F, e.e)
  fincas
  locale t = TEMP(F)
  GXD(F, e, TR(t), vrai)
retourner {r = TR(t), t = t}

&& Calcule e dans la destination d (lx_v * modifiable). libre : d est un temporaire neuf,
&& qui peut être écrit avant la fin du calcul ; sinon (variable), d n'est écrit qu'une fois
&& le calcul terminé.
procedure GXD(F, e, d, libre)
  locale k = e.k
  locale a, b, o, c, t, n, i, it, cv, lab
  faire cas
  cas k = "nul"
    EMIT(F, "lx_nul(" + d + ");")
  cas k = "vrai"
    EMIT(F, "lx_log(" + d + ", 1);")
  cas k = "faux"
    EMIT(F, "lx_log(" + d + ", 0);")
  cas k = "ent"
    EMIT(F, "lx_ent(" + d + ", " + ENTIER_TEXTE(e.v) + ");")
  cas k = "dec"
    EMIT(F, "lx_dec(" + d + ", " + TEXTE_DEC(e) + ");")
  cas k = "chaine"
    EMIT(F, "lx_affecter(" + d + ", " + CONST_CHAINE(e.v) + ");")
  cas k = "locale"
    EMIT(F, "lx_affecter(" + d + ", " + LR(e.slot) + ");")
  cas k = "nom"
    EMIT(F, OK(F, "lxr_nom(" + NOM_ID(e.u) + ", " + d + ")"))
  cas k = "ref"
    EMIT(F, OK(F, "lxr_refproc(" + NOM_ID(e.u) + ", " + d + ")"))
  cas k = "champ"
    EMIT(F, OK(F, "lxr_champ_alias(" + NOM_ID(e.alias) + ", " + NOM_ID(e.champ) + ", " + d + ")"))
  cas k = "par"
    GXD(F, e.e, d, libre)
  cas k = "index"
    o = GX(F, e.o)
    si e.c.nomclef = vrai
      EMIT(F, OK(F, "lxr_index_nom(" + o.r + ", " + NOM_ID(e.c.v) + ", " + d + ")"))
    sinonsi e.c.k = "ent"
      EMIT(F, OK(F, "lx_lire_ent(" + o.r + ", " + ENTIER_TEXTE(e.c.v) + ", " + d + ")"))
    sinon
      c = GX(F, e.c)
      EMIT(F, OK(F, "lx_lire(" + o.r + ", " + c.r + ", " + d + ")"))
    finsi
  cas k = "appel"
    GEN_APPEL(F, e, d)
  cas k = "methode"
    GEN_METHODE(F, e, d)
  cas k = "bin"
    GEN_BIN(F, e, d)
  cas k = "et" ou k = "ou"
    si non libre
      t = TEMP(F)
      GXD(F, e, TR(t), vrai)
      EMIT(F, "lx_deplacer(" + d + ", " + TR(t) + ");")
    sinon
      GXD(F, e.a, d, vrai)
      si k = "et"
        EMIT(F, "if (lx_vrai(" + d + ")) {")
      sinon
        EMIT(F, "if (!lx_vrai(" + d + ")) {")
      finsi
      ENTRER_BLOC(F)
      GXD(F, e.b, d, vrai)
      SORTIR_BLOC(F)
      EMIT(F, "}")
    finsi
  cas k = "sisinon"
    cv = GC(F, e.c)
    EMIT(F, "if (" + cv + ") {")
    ENTRER_BLOC(F)
    GXD(F, e.a, d, libre)
    SORTIR_BLOC(F)
    EMIT(F, "} else {")
    ENTRER_BLOC(F)
    GXD(F, e.b, d, libre)
    SORTIR_BLOC(F)
    EMIT(F, "}")
  cas k = "non"
    cv = GC(F, e.e)
    EMIT(F, "lx_log(" + d + ", !(" + cv + "));")
  cas k = "neg"
    a = GX(F, e.e)
    EMIT(F, OK(F, "lx_neg(" + d + ", " + a.r + ")"))
  cas k = "long"
    a = GX(F, e.e)
    EMIT(F, OK(F, "lx_long(" + a.r + ", " + d + ")"))
  cas k = "table"
    si non libre
      t = TEMP(F)
      GXD(F, e, TR(t), vrai)
      EMIT(F, "lx_deplacer(" + d + ", " + TR(t) + ");")
    sinon
      n = 0
      pour chaque it dans e.items
        si non it.clef
          n = n + 1
        finsi
      suivant
      EMIT(F, "lxr_table(" + d + ", " + chaine(n) + ");")
      i = 1
      pour chaque it dans e.items
        si it.clef
          si it.k.nomclef = vrai
            b = GX(F, it.v)
            EMIT(F, "lxr_table_nom(" + d + ", " + NOM_ID(it.k.v) + ", " + b.r + ");")
          sinon
            a = GX(F, it.k)
            b = GX(F, it.v)
            EMIT(F, OK(F, "lxr_table_clef(" + d + ", " + a.r + ", " + b.r + ")"))
          finsi
        sinon
          b = GX(F, it.v)
          EMIT(F, "lxr_table_pos(" + d + ", " + chaine(i) + ", " + b.r + ");")
          i = i + 1
        finsi
      suivant
    finsi
  autrement
    ECHEC("clxe : expression inconnue " + chaine(k))
  fincas
retourner

&& Opérateurs binaires
procedure GEN_BIN(F, e, d)
  locale op = e.op
  locale a, b, c
  si op = "=" ou op = "<>" ou op = "<" ou op = ">" ou op = "<=" ou op = ">=" ou op = "$"
    c = GEN_COMPARAISON(F, e)
    EMIT(F, "lx_log(" + d + ", " + c + ");")
    retourner
  finsi
  a = GX(F, e.a)
  b = GX(F, e.b)
  faire cas
  cas op = "+"
    EMIT(F, OK(F, "lx_add(" + d + ", " + a.r + ", " + b.r + ")"))
  cas op = "-"
    EMIT(F, OK(F, "lx_sub(" + d + ", " + a.r + ", " + b.r + ")"))
  cas op = "*"
    EMIT(F, OK(F, "lx_mul(" + d + ", " + a.r + ", " + b.r + ")"))
  cas op = "/"
    EMIT(F, OK(F, "lx_div(" + d + ", " + a.r + ", " + b.r + ")"))
  cas op = "%"
    EMIT(F, OK(F, "lx_mod(" + d + ", " + a.r + ", " + b.r + ")"))
  cas op = "^"
    EMIT(F, OK(F, "lx_pow(" + d + ", " + a.r + ", " + b.r + ")"))
  cas op = ".."
    EMIT(F, OK(F, "lx_concat(" + d + ", " + a.r + ", " + b.r + ")"))
  autrement
    ECHEC("clxe : opérateur inconnu " + op)
  fincas
retourner

&& Comparaison : renvoie le nom d'une variable C int (0 / 1)
fonction GEN_COMPARAISON(F, e)
  locale op = e.op
  locale a = GX(F, e.a)
  locale b = GX(F, e.b)
  locale c = COND_VAR(F)
  faire cas
  cas op = "="
    EMIT(F, OK(F, "lx_eg(" + a.r + ", " + b.r + ", &" + c + ")"))
  cas op = "<>"
    EMIT(F, OK(F, "lx_eg(" + a.r + ", " + b.r + ", &" + c + ")"))
    EMIT(F, c + " = !" + c + ";")
  cas op = "<"
    EMIT(F, OK(F, "lx_inf(" + a.r + ", " + b.r + ", 0, \"<\", &" + c + ")"))
  cas op = "<="
    EMIT(F, OK(F, "lx_inf(" + a.r + ", " + b.r + ", 1, \"<=\", &" + c + ")"))
  cas op = ">"
    EMIT(F, OK(F, "lx_inf(" + b.r + ", " + a.r + ", 0, \">\", &" + c + ")"))
  cas op = ">="
    EMIT(F, OK(F, "lx_inf(" + b.r + ", " + a.r + ", 1, \">=\", &" + c + ")"))
  cas op = "$"
    EMIT(F, OK(F, "lxr_inclus(" + a.r + ", " + b.r + ", &" + c + ")"))
  fincas
retourner c

&& Condition (si, tantque, non, sisinon) : nom d'une variable C int, ou "1" / "0"
fonction GC(F, e)
  locale k = e.k
  locale c, ca, cb, a
  si k = "vrai"
    retourner "1"
  finsi
  si k = "faux" ou k = "nul"
    retourner "0"
  finsi
  si k = "par"
    retourner GC(F, e.e)
  finsi
  si k = "bin" et contient({"=", "<>", "<", ">", "<=", ">=", "$"}, e.op)
    retourner GEN_COMPARAISON(F, e)
  finsi
  si k = "non"
    c = COND_VAR(F)
    ca = GC(F, e.e)
    EMIT(F, c + " = !(" + ca + ");")
    retourner c
  finsi
  si k = "et" ou k = "ou"
    c = COND_VAR(F)
    ca = GC(F, e.a)
    si k = "et"
      EMIT(F, c + " = 0;")
      EMIT(F, "if (" + ca + ") {")
    sinon
      EMIT(F, c + " = 1;")
      EMIT(F, "if (!(" + ca + ")) {")
    finsi
    ENTRER_BLOC(F)
    cb = GC(F, e.b)
    EMIT(F, c + " = " + cb + ";")
    SORTIR_BLOC(F)
    EMIT(F, "}")
    retourner c
  finsi
  a = GX(F, e)
  c = COND_VAR(F)
  EMIT(F, c + " = lx_vrai(" + a.r + ");")
retourner c

&& ------------------------------------------------------------------ appels

&& Arguments dans des temporaires consécutifs ; renvoie l'indice du premier.
fonction GEN_ARGS(F, args, extra)
  locale n = #args + extra
  locale k0 = F.tp
  pour i = 1 a n
    TEMP(F)
  suivant
  pour i = 1 a #args
    GXD(F, args[i], TR(k0 + extra + i - 1), vrai)
  suivant
retourner k0

fonction ARGV(k0, n)
  si n = 0
    retourner "0, NULL"
  finsi
retourner chaine(n) + ", " + TR(k0)

procedure GEN_APPEL(F, e, d)
  locale fx = e.f
  locale n = #e.args
  locale k0, fv, p
  si fx.k = "nom"
    p = GEN.procs[fx.u]
    k0 = GEN_ARGS(F, e.args, 0)
    si p <> nul
      EMIT(F, OK(F, p.c + "(" + d + ", " + ARGV(k0, n) + ")"))
    sinon
      EMIT(F, OK(F, "lxr_appeler_nom(" + NOM_ID(fx.u) + ", " + ARGV(k0, n) + ", " + d + ")"))
    finsi
  sinonsi fx.k = "locale"
    k0 = GEN_ARGS(F, e.args, 0)
    EMIT(F, OK(F, "lxr_appeler_locale(" + LR(fx.slot) + ", " + NOM_ID(CLE(fx.nom)) + ", " + ARGV(k0, n) + ", " + d + ")"))
  sinon
    fv = GX(F, fx)
    k0 = GEN_ARGS(F, e.args, 0)
    EMIT(F, OK(F, "lxr_appeler(" + fv.r + ", " + ARGV(k0, n) + ", " + d + ")"))
  finsi
retourner

&& o:m(args) : o évalué, méthode cherchée (erreur si absente), puis arguments [o, ...]
procedure GEN_METHODE(F, e, d)
  locale o = GX(F, e.o)
  locale m = TEMP(F)
  locale lab
  EMIT(F, OK(F, "lxr_index_nom(" + o.r + ", " + NOM_ID(e.m) + ", " + TR(m) + ")"))
  EMIT(F, "if (T[" + chaine(m) + "].genre == LX_NUL) { lxr_erreur(" + C_CHAINE("méthode inconnue : " + minuscule(e.m)) + "); goto " + F.err + "; }")
  locale k0 = GEN_ARGS(F, e.args, 1)
  EMIT(F, "lx_affecter(" + TR(k0) + ", " + o.r + ");")
  EMIT(F, OK(F, "lxr_appeler(" + TR(m) + ", " + chaine(#e.args + 1) + ", " + TR(k0) + ", " + d + ")"))
retourner

&& ------------------------------------------------------------------ affectations

fonction TYPE_CASE(F, slot)
  locale pr = F.proto
  si slot < #pr.stypes
    retourner pr.stypes[slot + 1]
  finsi
retourner nul

&& Contrôle du type déclaré d'une valeur (v : référence C)
procedure GEN_CONTROLE_TYPE(F, v, ty, quoi)
  locale g = ty.genre
  locale rapide = ""
  si g = 0
    retourner
  finsi
  si g = 2
    rapide = "(" + v + ")->genre != LX_ENT && "
  sinonsi g = 1 ou g = 3
    rapide = "!lx_num(" + v + ") && "
  sinonsi g = 4
    rapide = "(" + v + ")->genre != LX_CHA && "
  sinonsi g = 5
    rapide = "(" + v + ")->genre != LX_LOG && "
  sinonsi g = 6 ou g = 7
    rapide = "(" + v + ")->genre != LX_TAB && "
  finsi
  EMIT(F, "if (" + rapide + "lxr_type(" + v + ", " + chaine(g) + ", " + sisinon(ty.nullable, "1", "0") + ", " + ;
          C_CHAINE(chaine(ty.nom)) + ", " + C_CHAINE(quoi) + ")) goto " + F.err + ";")
retourner

&& Affecte la valeur v (référence ; temporaire possédé si vt >= 0) à la cible
procedure GEN_AFFECTER(F, cible, v, vt)
  locale k = cible.k
  locale ty, o, c
  si k = "locale"
    ty = TYPE_CASE(F, cible.slot)
    si ty <> nul
      GEN_CONTROLE_TYPE(F, v, ty, "« " + F.proto.noms[cible.slot + 1] + " »")
    finsi
    si vt >= 0
      EMIT(F, "lx_deplacer(" + LR(cible.slot) + ", " + v + ");")
    sinon
      EMIT(F, "lx_affecter(" + LR(cible.slot) + ", " + v + ");")
    finsi
  sinonsi k = "nom"
    EMIT(F, OK(F, "lxr_affecter_globale(" + NOM_ID(cible.u) + ", " + v + ")"))
  sinonsi k = "index"
    o = GX(F, cible.o)
    si cible.c.nomclef = vrai
      EMIT(F, OK(F, "lxr_affecter_nom(" + o.r + ", " + NOM_ID(cible.c.v) + ", " + v + ")"))
    sinon
      c = GX(F, cible.c)
      EMIT(F, OK(F, "lx_ecrire(" + o.r + ", " + c.r + ", " + v + ")"))
    finsi
  sinon
    EMIT(F, "lxr_erreur(\"cible d'affectation invalide\"); goto " + F.err + ";")
  finsi
retourner

&& cible = e
procedure GEN_AFFECTATION(F, cible, e)
  locale v, t
  si cible.k = "locale" et TYPE_CASE(F, cible.slot) = nul
    GXD(F, e, LR(cible.slot), faux)
    retourner
  finsi
  && valeur d'abord, puis la cible (objet et clef), comme l'interpréteur
  v = GX(F, e)
  GEN_AFFECTER(F, cible, v.r, v.t)
retourner

&& ------------------------------------------------------------------ instructions

procedure GEN_BLOC(F, corps)
  pour chaque s dans corps
    GEN_INSTR(F, s)
  suivant
retourner

procedure GEN_INSTR(F, s)
  locale k = s.k
  locale t0 = F.tp
  locale v, t, c, lab, ty, i, x, fin, e
  EMIT(F, "LX_LIGNE(" + chaine(s.l) + ");")
  faire cas
  cas k = "locale"
    si #s.e > 0
      si s.typed
        v = GX(F, s.e[1])
        GEN_CONTROLE_TYPE(F, v.r, s.ty, "« " + F.proto.noms[s.slots[1] + 1] + " »")
        si v.t >= 0
          EMIT(F, "lx_deplacer(" + LR(s.slots[1]) + ", " + v.r + ");")
        sinon
          EMIT(F, "lx_affecter(" + LR(s.slots[1]) + ", " + v.r + ");")
        finsi
      sinon
        GXD(F, s.e[1], LR(s.slots[1]), faux)
      finsi
    sinon
      EMIT(F, "lx_nul(" + LR(s.slots[1]) + ");")
    finsi
  cas k = "affecter"
    GEN_AFFECTATION(F, s.e[1], s.e[2])
  cas k = "stocker"
    v = GX(F, s.e[1])
    pour i = 2 a #s.e
      GEN_AFFECTER(F, s.e[i], v.r, -1)
    suivant
  cas k = "compose"
    GEN_COMPOSE(F, s)
  cas k = "appel"
    t = TEMP(F)
    GXD(F, s.e[1], TR(t), vrai)
  cas k = "afficher"
    si #s.e = 0
      EMIT(F, OK(F, "lxr_afficher(0, NULL, " + sisinon(s.flag, "1", "0") + ")"))
    sinon
      i = GEN_ARGS(F, s.e, 0)
      EMIT(F, OK(F, "lxr_afficher(" + chaine(#s.e) + ", " + TR(i) + ", " + sisinon(s.flag, "1", "0") + ")"))
    finsi
  cas k = "si"
    GEN_SI(F, s, 1)
  cas k = "tantque"
    GEN_TANTQUE(F, s)
  cas k = "pour"
    GEN_POUR(F, s)
  cas k = "pourchaque"
    GEN_POURCHAQUE(F, s)
  cas k = "sortir"
    EMIT(F, "goto " + F.boucles[#F.boucles].brk + ";")
  cas k = "boucler"
    EMIT(F, "goto " + F.boucles[#F.boucles].cont + ";")
  cas k = "retourner"
    GEN_RETOURNER(F, s)
  cas k = "essayer"
    GEN_ESSAYER(F, s)
  cas k = "erreur"
    v = GX(F, s.e[1])
    EMIT(F, "lxr_lever(" + v.r + "); goto " + F.err + ";")
  cas k = "parametres"
    pour i = 1 a #s.slots
      EMIT(F, "if (argc > " + chaine(i - 1) + ") lx_affecter(" + LR(s.slots[i]) + ", &argv[" + chaine(i - 1) + "]); else lx_nul(" + LR(s.slots[i]) + ");")
    suivant
  cas k = "globale"
    GEN_GLOBALE(F, s)
  cas k = "liberer"
    pour chaque x dans s.e
      si x.k = "nom" et x.u = "SESSION"
        EMIT(F, "lxr_erreur(\"la table SESSION ne peut pas être supprimée\"); goto " + F.err + ";")
      sinon
        GEN_AFFECTER(F, x, CONST_SPECIALE("nul"), -1)
      finsi
    suivant
  cas k = "nouvelletable"
    t = TEMP(F)
    si #s.e > 1
      GXD(F, s.e[2], TR(t), vrai)
      EMIT(F, OK(F, "lxr_nouvelle_table(" + TR(t) + ")"))
    sinon
      EMIT(F, "lxr_table(" + TR(t) + ", 0);")
    finsi
    GEN_AFFECTER(F, s.e[1], TR(t), t)
  cas k = "inserer"
    v = GX(F, s.e[1])
    t = GX(F, s.e[2])
    si s.name = "position" ou s.name = "clef"
      x = GX(F, s.e[3])
      EMIT(F, OK(F, "lxr_inserer(" + v.r + ", " + t.r + ", " + sisinon(s.name = "position", "1", "2") + ", " + x.r + ")"))
    sinon
      EMIT(F, OK(F, "lxr_inserer(" + v.r + ", " + t.r + ", 0, NULL)"))
    finsi
  cas k = "retirer"
    t = GX(F, s.t)
    x = "NULL"
    si s.x <> nul
      x = GX(F, s.x).r
    finsi
    c = TEMP(F)
    EMIT(F, OK(F, "lxr_retirer(" + t.r + ", " + sisinon(s.name = "position", "1", sisinon(s.name = "clef", "2", "0")) + ", " + x + ", " + TR(c) + ")"))
    si s.dest <> nul
      GEN_AFFECTER(F, s.dest, TR(c), c)
    finsi
  cas k = "associer"
    t = GX(F, s.e[1])
    EMIT(F, OK(F, "lxr_associer(" + t.r + ", " + NOM_ID(s.name) + ", " + CONST_CHAINE(s.name2) + ")"))
  cas k = "fixermeta"
    t = GX(F, s.e[1])
    v = GX(F, s.e[2])
    EMIT(F, OK(F, "lxr_metatable(" + t.r + ", " + v.r + ")"))
  cas k = "sql"
    v = GX(F, s.sql)
    i = GEN_ARGS(F, s.params, 0)
    si s.dest <> nul
      c = TEMP(F)
      EMIT(F, OK(F, "lxr_sql(" + v.r + ", " + ARGV(i, #s.params) + ", " + TR(c) + ")"))
      GEN_AFFECTER(F, s.dest, TR(c), c)
    sinon
      EMIT(F, OK(F, "lxr_sql(" + v.r + ", " + ARGV(i, #s.params) + ", NULL)"))
    finsi
  cas k = "zone"
    GEN_ZONE(F, s)
  autrement
    ECHEC("clxe : instruction inconnue " + chaine(k))
  fincas
  LIBERER_TEMPS(F, t0)
retourner

procedure GEN_COMPOSE(F, s)
  locale cible = s.e[1]
  locale fn = sisinon(s.op = "+", "lx_add", "lx_sub")
  locale o, c, old, r, ty
  si cible.k = "index"
    o = GX(F, cible.o)
    c = GX(F, cible.c)
    old = TEMP(F)
    EMIT(F, OK(F, "lx_lire(" + o.r + ", " + c.r + ", " + TR(old) + ")"))
    r = GX(F, s.e[2])
    EMIT(F, OK(F, fn + "(" + TR(old) + ", " + TR(old) + ", " + r.r + ")"))
    EMIT(F, OK(F, "lx_ecrire(" + o.r + ", " + c.r + ", " + TR(old) + ")"))
  sinonsi cible.k = "locale"
    ty = TYPE_CASE(F, cible.slot)
    r = GX(F, s.e[2])
    si ty = nul
      EMIT(F, OK(F, fn + "(" + LR(cible.slot) + ", " + LR(cible.slot) + ", " + r.r + ")"))
    sinon
      old = TEMP(F)
      EMIT(F, OK(F, fn + "(" + TR(old) + ", " + LR(cible.slot) + ", " + r.r + ")"))
      GEN_AFFECTER(F, cible, TR(old), old)
    finsi
  sinon
    && nom : ancienne valeur (champ, globale...), puis la valeur ajoutée
    old = TEMP(F)
    GXD(F, cible, TR(old), vrai)
    r = GX(F, s.e[2])
    EMIT(F, OK(F, fn + "(" + TR(old) + ", " + TR(old) + ", " + r.r + ")"))
    GEN_AFFECTER(F, cible, TR(old), old)
  finsi
retourner

procedure GEN_SI(F, s, i)
  && chaîne si / sinonsi / sinon à plat : chaque branche saute à la fin
  locale c
  locale t0 = F.tp
  locale fin = ETIQ(F, "lx_fs")
  locale k = i
  tantque k <= #s.e
    c = GC(F, s.e[k])
    LIBERER_TEMPS(F, t0)
    EMIT(F, "if (" + c + ") {")
    ENTRER_BLOC(F)
    GEN_BLOC(F, s.blocks[k])
    EMIT(F, "goto " + fin + ";")
    SORTIR_BLOC(F)
    EMIT(F, "}")
    k = k + 1
  fintantque
  si #s.blocks > #s.e
    GEN_BLOC(F, s.blocks[#s.blocks])
  finsi
  EMIT(F, fin + ": ;")
retourner

procedure GEN_TANTQUE(F, s)
  locale brk = ETIQ(F, "lx_s")
  locale cont = ETIQ(F, "lx_b")
  locale t0 = F.tp
  locale c
  EMIT(F, "for (;;) {")
  ENTRER_BLOC(F)
  EMIT(F, "LX_LIGNE(" + chaine(s.l) + ");")
  c = GC(F, s.e[1])
  LIBERER_TEMPS(F, t0)
  EMIT(F, "if (!(" + c + ")) break;")
  inserer {brk = brk, cont = cont} dans F.boucles
  GEN_BLOC(F, s.corps)
  retirer de F.boucles
  EMIT(F, cont + ":")
  EMIT(F, "LX_ARRET(" + F.err + ");")
  SORTIR_BLOC(F)
  EMIT(F, "}")
  EMIT(F, brk + ": ;")
retourner

procedure GEN_POUR(F, s)
  locale brk = ETIQ(F, "lx_s")
  locale cont = ETIQ(F, "lx_b")
  locale n = F.lab
  locale ta = TEMP(F)
  locale tb = TEMP(F)
  locale ts = TEMP(F)
  locale tx = TEMP(F)
  locale var = LR(s.slots[1])
  locale RA = TR(ta)
  locale RB = TR(tb)
  locale RS = TR(ts)
  locale RX = TR(tx)
  locale ent = "pe" + chaine(n)
  locale lim = "pl" + chaine(n)
  locale pas = "pp" + chaine(n)
  locale cur = "px" + chaine(n)
  locale lig = "LX_LIGNE(" + chaine(s.l) + ");"
  GXD(F, s.e[1], RA, vrai)
  GXD(F, s.e[2], RB, vrai)
  si #s.e > 2
    GXD(F, s.e[3], RS, vrai)
  sinon
    EMIT(F, "lx_ent(" + RS + ", 1);")
  finsi
  EMIT(F, lig)
  EMIT(F, "if (!lx_num(" + RA + ") && lxr_nombre(" + RA + ", " + RA + ", \"pour\")) goto " + F.err + ";")
  EMIT(F, "if (!lx_num(" + RB + ") && lxr_nombre(" + RB + ", " + RB + ", \"pour\")) goto " + F.err + ";")
  EMIT(F, "if (!lx_num(" + RS + ") && lxr_nombre(" + RS + ", " + RS + ", \"pour\")) goto " + F.err + ";")
  EMIT(F, "{")
  ENTRER_BLOC(F)
  EMIT(F, "int " + ent + " = (" + RA + ")->genre == LX_ENT && (" + RS + ")->genre == LX_ENT;")
  EMIT(F, "int64_t " + pas + "i = (" + RS + ")->genre == LX_ENT ? (" + RS + ")->i : 0;")
  EMIT(F, "double " + lim + " = lx_flt(" + RB + "), " + pas + " = lx_flt(" + RS + "), " + cur + ";")
  EMIT(F, "if (" + pas + " == 0) { lxr_erreur(\"pas nul dans « pour »\"); goto " + F.err + "; }")
  EMIT(F, "if (" + ent + ") lx_affecter(" + var + ", " + RA + "); else lx_dec(" + var + ", lx_flt(" + RA + "));")
  EMIT(F, "for (;;) {")
  ENTRER_BLOC(F)
  EMIT(F, "if (LX_PROBABLE((" + var + ")->genre == LX_ENT)) " + cur + " = (double)(" + var + ")->i;")
  EMIT(F, "else if ((" + var + ")->genre == LX_DEC) " + cur + " = (" + var + ")->n;")
  EMIT(F, "else { if (lxr_pour_nombre(" + var + ", " + RX + ")) goto " + F.err + "; " + cur + " = lx_flt(" + RX + "); }")
  EMIT(F, "if ((" + pas + " > 0 && " + cur + " > " + lim + ") || (" + pas + " < 0 && " + cur + " < " + lim + ")) break;")
  inserer {brk = brk, cont = cont} dans F.boucles
  GEN_BLOC(F, s.corps)
  retirer de F.boucles
  EMIT(F, cont + ":")
  EMIT(F, "if (" + ent + ") {")
  EMIT(F, "  if (LX_PROBABLE((" + var + ")->genre == LX_ENT)) (" + var + ")->i = LX_WRAP_ADD((" + var + ")->i, " + pas + "i);")
  EMIT(F, "  else if ((" + var + ")->genre == LX_DEC) (" + var + ")->n += (double)" + pas + "i;")
  EMIT(F, "  else { if (lxr_pour_nombre(" + var + ", " + RX + ")) goto " + F.err + ";")
  EMIT(F, "         if ((" + RX + ")->genre == LX_ENT) lx_ent(" + var + ", LX_WRAP_ADD((" + RX + ")->i, " + pas + "i)); else lx_dec(" + var + ", (" + RX + ")->n + (double)" + pas + "i); }")
  EMIT(F, "} else {")
  EMIT(F, "  if ((" + var + ")->genre == LX_ENT) lx_dec(" + var + ", (double)(" + var + ")->i + " + pas + ");")
  EMIT(F, "  else if ((" + var + ")->genre == LX_DEC) (" + var + ")->n += " + pas + ";")
  EMIT(F, "  else { if (lxr_pour_nombre(" + var + ", " + RX + ")) goto " + F.err + "; lx_dec(" + var + ", lx_flt(" + RX + ") + " + pas + "); }")
  EMIT(F, "}")
  EMIT(F, lig)
  EMIT(F, "LX_ARRET(" + F.err + ");")
  SORTIR_BLOC(F)
  EMIT(F, "}")
  SORTIR_BLOC(F)
  EMIT(F, "}")
  EMIT(F, brk + ": ;")
retourner

procedure GEN_POURCHAQUE(F, s)
  locale brk = ETIQ(F, "lx_s")
  locale cont = ETIQ(F, "lx_b")
  locale n = F.lab
  locale tv = TEMP(F)
  locale tp = TEMP(F)
  locale RV = TR(tv)
  locale RP = TR(tp)
  locale nb = "pn" + chaine(n)
  locale ix = "pi" + chaine(n)
  locale fini = "pf" + chaine(n)
  locale s1 = LR(s.slots[1])
  locale s2 = sisinon(#s.slots > 1, LR(s.slots[#s.slots]), "NULL")
  GXD(F, s.e[1], RV, vrai)
  EMIT(F, "{")
  ENTRER_BLOC(F)
  EMIT(F, "int64_t " + nb + ", " + ix + "; int " + fini + ";")
  EMIT(F, OK(F, "lxr_paires(" + RV + ", " + RP + ", &" + nb + ")"))
  EMIT(F, "lx_vider(" + RV + ");")
  EMIT(F, "for (" + ix + " = 0;; " + ix + "++) {")
  ENTRER_BLOC(F)
  EMIT(F, "if (" + nb + " >= 0) {")
  EMIT(F, "  if (" + ix + " >= " + nb + ") break;")
  si #s.slots > 1
    EMIT(F, "  lxr_paire(" + RP + ", " + ix + ", " + s1 + ", " + s2 + ");")
  sinon
    EMIT(F, "  lxr_paire(" + RP + ", " + ix + ", NULL, " + s1 + ");")
  finsi
  EMIT(F, "} else {")
  EMIT(F, "  if (lxr_iterer(" + RP + ", " + s1 + ", " + s2 + ", &" + fini + ")) goto " + F.err + ";")
  EMIT(F, "  if (" + fini + ") break;")
  EMIT(F, "}")
  inserer {brk = brk, cont = cont} dans F.boucles
  GEN_BLOC(F, s.corps)
  retirer de F.boucles
  EMIT(F, cont + ":")
  EMIT(F, "LX_LIGNE(" + chaine(s.l) + ");")
  EMIT(F, "LX_ARRET(" + F.err + ");")
  SORTIR_BLOC(F)
  EMIT(F, "}")
  SORTIR_BLOC(F)
  EMIT(F, "}")
  EMIT(F, brk + ": ;")
retourner

procedure GEN_RETOURNER(F, s)
  locale pr = F.proto
  locale v
  si #s.e = 0
    EMIT(F, "lx_nul(ret);")
  sinonsi pr.aret
    v = GX(F, s.e[1])
    si v.t >= 0
      EMIT(F, "lx_deplacer(ret, " + v.r + ");")
    sinon
      EMIT(F, "lx_affecter(ret, " + v.r + ");")
    finsi
  sinon
    GXD(F, s.e[1], "ret", vrai)
  finsi
  EMIT(F, "goto lx_retour;")
retourner

procedure GEN_ESSAYER(F, s)
  locale etq = ETIQ(F, "lx_e")
  locale fin = ETIQ(F, "lx_f")
  locale ancien = F.err
  EMIT(F, "{")
  ENTRER_BLOC(F)
  F.err = etq
  GEN_BLOC(F, s.blocks[1])
  F.err = ancien
  EMIT(F, "goto " + fin + ";")
  SORTIR_BLOC(F)
  EMIT(F, etq + ":")
  ENTRER_BLOC(F)
  EMIT(F, "if (lxr_err_genre() != 1) goto " + F.err + ";")
  si s.slot >= 0 et #s.blocks > 1
    EMIT(F, "lxr_err_prendre(" + LR(s.slot) + ");")
  sinon
    EMIT(F, "lxr_err_effacer();")
  finsi
  si #s.blocks > 1
    GEN_BLOC(F, s.blocks[2])
  finsi
  SORTIR_BLOC(F)
  EMIT(F, "}")
  EMIT(F, fin + ": ;")
retourner

procedure GEN_GLOBALE(F, s)
  locale v = "NULL"
  si #s.e > 0
    v = GX(F, s.e[1]).r
  finsi
  si s.typed
    EMIT(F, OK(F, "lxr_declarer_globale(" + NOM_ID(s.name) + ", " + chaine(s.ty.genre) + ", " + sisinon(s.ty.nullable, "1", "0") + ", " + C_CHAINE(chaine(s.ty.nom)) + ", " + v + ")"))
  sinonsi #s.e > 0
    EMIT(F, OK(F, "lxr_declarer_globale(" + NOM_ID(s.name) + ", -1, 0, \"\", " + v + ")"))
  finsi
retourner

&& ------------------------------------------------------------------ zones de travail

&& Recherche d'un enregistrement vérifiant cond à partir de la position de (C)
procedure GEN_RECHERCHE(F, h, depart, cond)
  locale lab = ETIQ(F, "lx_z")
  locale p = "zp" + chaine(F.lab)
  locale t0 = F.tp
  locale c
  EMIT(F, "{")
  ENTRER_BLOC(F)
  EMIT(F, "int64_t " + p + " = " + depart + ";")
  EMIT(F, "for (; " + p + " < lxr_zone_nb(" + h + "); " + p + "++) {")
  ENTRER_BLOC(F)
  EMIT(F, OK(F, "lxr_zone_aller_a(" + h + ", " + p + ")"))
  c = GC(F, cond)
  LIBERER_TEMPS(F, t0)
  EMIT(F, "if (" + c + ") { lxr_zone_trouve(" + h + ", 1); goto " + lab + "; }")
  SORTIR_BLOC(F)
  EMIT(F, "}")
  EMIT(F, OK(F, "lxr_zone_aller_a(" + h + ", lxr_zone_nb(" + h + "))"))
  EMIT(F, "lxr_zone_trouve(" + h + ", 0);")
  SORTIR_BLOC(F)
  EMIT(F, "}")
  EMIT(F, lab + ": ;")
retourner

procedure GEN_ZONE(F, s)
  locale z = s.zk
  locale a, b, c, h, t, i, n, brk, cont, anc, id, cv
  faire cas
  cas z = "utiliser"
    si s.table = nul
      EMIT(F, OK(F, "lxr_zone_utiliser(NULL, NULL, NULL, -1)"))
    sinon
      a = GX(F, s.table).r
      b = "NULL"
      c = "NULL"
      si s.ordre <> nul
        b = GX(F, s.ordre).r
      finsi
      si s.filtre <> nul
        c = GX(F, s.filtre).r
      finsi
      EMIT(F, OK(F, "lxr_zone_utiliser(" + a + ", " + b + ", " + c + ", " + sisinon(s.name <> nul, NOM_ID(s.name), "-1") + ")"))
    finsi
  cas z = "selectionner"
    a = GX(F, s.e[1])
    EMIT(F, OK(F, "lxr_zone_selectionner(" + a.r + ")"))
  cas z = "fermer"
    EMIT(F, OK(F, "lxr_zone_fermer(" + C_CHAINE(s.name) + ")"))
  cas z = "aller"
    si s.name = "haut"
      EMIT(F, OK(F, "lxr_zone_aller(1, NULL)"))
    sinonsi s.name = "bas"
      EMIT(F, OK(F, "lxr_zone_aller(2, NULL)"))
    sinon
      a = GX(F, s.e[1])
      EMIT(F, OK(F, "lxr_zone_aller(0, " + a.r + ")"))
    finsi
  cas z = "sauter"
    si #s.e > 0
      a = GX(F, s.e[1])
      EMIT(F, OK(F, "lxr_zone_sauter(" + a.r + ")"))
    sinon
      EMIT(F, OK(F, "lxr_zone_sauter(NULL)"))
    finsi
  cas z = "ajouter" ou z = "remplacer"
    n = #s.e
    i = GEN_ARGS(F, s.e, 0)
    si n = 0
      EMIT(F, OK(F, "lxr_zone_ecrire(" + sisinon(z = "ajouter", "1", "0") + ", 0, NULL, NULL)"))
    sinon
      t = {}
      pour chaque a dans s.names
        inserer C_CHAINE(a) dans t
      suivant
      EMIT(F, "{ static const char *zn[] = {" + joindre(t, ", ") + "};")
      EMIT(F, "  " + OK(F, "lxr_zone_ecrire(" + sisinon(z = "ajouter", "1", "0") + ", " + chaine(n) + ", zn, " + TR(i) + ")") + " }")
    finsi
  cas z = "effacer"
    EMIT(F, OK(F, "lxr_zone_effacer()"))
  cas z = "chercher"
    a = GX(F, s.e[1])
    EMIT(F, OK(F, "lxr_zone_chercher(" + a.r + ")"))
  cas z = "rafraichir"
    EMIT(F, OK(F, "lxr_zone_rafraichir()"))
  cas z = "localiser"
    GEN.ncond = GEN.ncond + 1
    id = GEN.ncond
    inserer {id = id, cond = s.e[1]} dans F.conds
    h = TEMP(F)
    EMIT(F, OK(F, "lxr_zone_tenir(" + TR(h) + ")"))
    EMIT(F, "lxr_zone_condition(" + TR(h) + ", " + chaine(id) + ");")
    GEN_RECHERCHE(F, TR(h), "0", s.e[1])
  cas z = "continuer"
    h = TEMP(F)
    EMIT(F, OK(F, "lxr_zone_tenir(" + TR(h) + ")"))
    EMIT(F, "switch (lxr_zone_condition_lue(" + TR(h) + ")) {")
    pour chaque c dans F.conds
      EMIT(F, "case " + chaine(c.id) + ":")
      ENTRER_BLOC(F)
      GEN_RECHERCHE(F, TR(h), "lxr_zone_pos(" + TR(h) + ") + 1", c.cond)
      EMIT(F, "break;")
      SORTIR_BLOC(F)
    suivant
    EMIT(F, "case 0: lxr_erreur(\"« continuer » sans « localiser » préalable\"); goto " + F.err + ";")
    EMIT(F, "default: lxr_erreur(\"« continuer » : le « localiser » de cette zone est dans une autre procédure (non pris en charge par clxe)\"); goto " + F.err + ";")
    EMIT(F, "}")
  cas z = "parcourir"
    brk = ETIQ(F, "lx_s")
    cont = ETIQ(F, "lx_b")
    h = TEMP(F)
    anc = TEMP(F)
    EMIT(F, OK(F, "lxr_zone_tenir(" + TR(h) + ")"))
    EMIT(F, OK(F, "lxr_zone_aller_a(" + TR(h) + ", 0)"))
    EMIT(F, "while (lxr_zone_pos(" + TR(h) + ") < lxr_zone_nb(" + TR(h) + ")) {")
    ENTRER_BLOC(F)
    si s.cond <> nul
      t = F.tp
      EMIT(F, "lxr_zone_courante(" + TR(h) + ", " + TR(anc) + ");")
      && erreur dans la condition : zone courante rétablie, puis propagation
      a = F.err
      i = ETIQ(F, "lx_zc")
      F.err = i
      cv = GC(F, s.cond)
      F.err = a
      LIBERER_TEMPS(F, t)
      EMIT(F, "lxr_zone_retablir(" + TR(anc) + ");")
      EMIT(F, "if (0) { " + i + ": lxr_zone_retablir(" + TR(anc) + "); goto " + F.err + "; }")
      EMIT(F, "if (" + cv + ") {")
    sinon
      EMIT(F, "{")
    finsi
    ENTRER_BLOC(F)
    inserer {brk = brk, cont = cont} dans F.boucles
    GEN_BLOC(F, s.corps)
    retirer de F.boucles
    SORTIR_BLOC(F)
    EMIT(F, "}")
    EMIT(F, cont + ":")
    EMIT(F, OK(F, "lxr_zone_suivant(" + TR(h) + ")"))
    EMIT(F, "LX_ARRET(" + F.err + ");")
    SORTIR_BLOC(F)
    EMIT(F, "}")
    EMIT(F, brk + ": ;")
  cas z = "compter"
    h = TEMP(F)
    t = TEMP(F)
    EMIT(F, OK(F, "lxr_zone_tenir(" + TR(h) + ")"))
    si s.cond = nul
      EMIT(F, "lx_ent(" + TR(t) + ", lxr_zone_nb(" + TR(h) + "));")
    sinon
      n = "zc" + chaine(F.lab + 1)
      i = "zs" + chaine(F.lab + 1)
      F.lab = F.lab + 1
      EMIT(F, "{ int64_t " + n + " = 0, " + i + " = lxr_zone_pos(" + TR(h) + ");")
      EMIT(F, "  for (int64_t zq = 0; zq < lxr_zone_nb(" + TR(h) + "); zq++) {")
      ENTRER_BLOC(F)
      ENTRER_BLOC(F)
      EMIT(F, OK(F, "lxr_zone_aller_a(" + TR(h) + ", zq)"))
      a = F.tp
      cv = GC(F, s.cond)
      LIBERER_TEMPS(F, a)
      EMIT(F, "if (" + cv + ") " + n + "++;")
      SORTIR_BLOC(F)
      SORTIR_BLOC(F)
      EMIT(F, "  }")
      EMIT(F, "  " + OK(F, "lxr_zone_aller_a(" + TR(h) + ", " + i + ")"))
      EMIT(F, "  lx_ent(" + TR(t) + ", " + n + "); }")
    finsi
    GEN_AFFECTER(F, s.dest, TR(t), t)
  autrement
    ECHEC("clxe : commande de zone inconnue " + chaine(z))
  fincas
retourner

&& ------------------------------------------------------------------ procédures

fonction QUOI_PARAM(pr, i)
retourner "le paramètre « " + pr.noms[i] + " » de " + minuscule(pr.nom)

procedure GEN_PROC(pr, cnom, pinfo)
  locale F = NOUVELLE_F(pr)
  locale corps = {}
  locale i, ty, decl
  EMIT(F, "LX_ENTRER(" + pinfo + ");")
  && paramètres : pris aux arguments (déplacés, ou copiés si « parametres » relit argv)
  pour i = 1 a pr.nparams
    si pr.args
      EMIT(F, "if (argc > " + chaine(i - 1) + ") lx_affecter(&L[" + chaine(i - 1) + "], &argv[" + chaine(i - 1) + "]);")
    sinon
      EMIT(F, "if (argc > " + chaine(i - 1) + ") lx_deplacer(&L[" + chaine(i - 1) + "], &argv[" + chaine(i - 1) + "]);")
    finsi
  suivant
  si #pr.ptypes > 0
    EMIT(F, "LX_LIGNE(" + chaine(pr.ligne) + ");")
    pour i = 1 a pr.nparams
      ty = pr.ptypes[i]
      si ty <> nul et ty.genre <> 0
        GEN_CONTROLE_TYPE(F, "&L[" + chaine(i - 1) + "]", ty, QUOI_PARAM(pr, i))
      finsi
    suivant
  finsi
  GEN_BLOC(F, pr.corps)
  EMIT(F, "lx_nul(ret);")
  EMIT(F, "lx_retour:")
  si pr.aret
    EMIT(F, "LX_LIGNE(" + chaine(pr.derniere) + ");")
    GEN_CONTROLE_TYPE(F, "ret", pr.rtype, "le résultat de " + minuscule(pr.nom))
  finsi
  EMIT(F, "goto lx_fin;")
  EMIT(F, "lx_err:")
  EMIT(F, "  lx_rc = 1;")
  EMIT(F, "lx_fin:")
  si pr.nslots > 0
    EMIT(F, "for (int i_ = 0; i_ < " + chaine(pr.nslots) + "; i_++) lx_vider(&L[i_]);")
  finsi
  si F.nt > 0
    EMIT(F, "for (int i_ = 0; i_ < " + chaine(F.nt) + "; i_++) lx_vider(&T[i_]);")
  finsi
  EMIT(F, "LX_SORTIR();")
  EMIT(F, "return lx_rc;")
  && en-tête : déclarations
  inserer "/* " + C_COMMENTAIRE(pr.source) + ":" + chaine(pr.ligne) + " " + C_COMMENTAIRE(pr.nom) + " */" dans corps
  inserer "static int " + cnom + "(lx_v *ret, int argc, lx_v *argv) {" dans corps
  inserer "  int lx_rc = 0;" dans corps
  si pr.nslots > 0
    inserer "  lx_v L[" + chaine(pr.nslots) + "]; memset(L, 0, sizeof L);" dans corps
  finsi
  si F.nt > 0
    inserer "  lx_v T[" + chaine(F.nt) + "]; memset(T, 0, sizeof T);" dans corps
  finsi
  si F.nc > 0
    decl = {}
    pour i = 0 a F.nc - 1
      inserer "c" + chaine(i) dans decl
    suivant
    inserer "  int " + joindre(decl, ", ") + ";" dans corps
  finsi
  inserer "  (void)argc; (void)argv;" dans corps
  pour chaque l dans F.lignes
    inserer l dans corps
  suivant
  inserer "}" dans corps
  inserer "" dans corps
  GEN.corps[cnom] = corps
retourner

&& ------------------------------------------------------------------ programme complet

&& prog : {main, procs, fichiers} ; renvoie le texte C
fonction GENERER_C(prog, options)
  GEN_INIT(options)
  GEN.corps = {}
  locale sortie = {}
  locale n = 0
  locale pinfos = {}
  locale protos = {}
  locale cnom, pi, pr, i
  && noms C des procédures
  pour chaque pr dans prog.procs
    n = n + 1
    cnom = "P" + chaine(n) + "_" + C_IDENT(pr.nom)
    GEN.procs[pr.nom] = {c = cnom, proto = pr}
  suivant
  && corps
  n = 0
  pour chaque pr dans prog.procs
    n = n + 1
    cnom = GEN.procs[pr.nom].c
    pi = "I" + chaine(n)
    inserer "static const lx_pinfo " + pi + " = {" + C_CHAINE(pr.nom) + ", " + C_CHAINE(pr.source) + "};" dans pinfos
    inserer "static int " + cnom + "(lx_v *ret, int argc, lx_v *argv);" dans protos
    GEN_PROC(pr, cnom, pi)
  suivant
  inserer "static const lx_pinfo I0 = {\"programme principal\", " + C_CHAINE(prog.main.source) + "};" dans pinfos
  inserer "static int lx_programme(lx_v *ret, int argc, lx_v *argv);" dans protos
  GEN_PROC(prog.main, "lx_programme", "I0")
  && assemblage
  inserer "/* Généré par clxe " + VERSION_CLXE + " - ne pas modifier." dans sortie
  inserer "   Programme Lexis+ : " + C_COMMENTAIRE(prog.main.source) + " (" + chaine(#prog.procs) + " procédure(s)) */" dans sortie
  inserer "#include \"lexisrt.h\"" dans sortie
  inserer "" dans sortie
  inserer "static int N[" + chaine(max(1, #GEN.noms)) + "];" dans sortie
  pour chaque l dans GEN.consts
    inserer l dans sortie
  suivant
  pour chaque l dans pinfos
    inserer l dans sortie
  suivant
  pour chaque l dans protos
    inserer l dans sortie
  suivant
  inserer "" dans sortie
  pour chaque pr dans prog.procs
    pour chaque l dans GEN.corps[GEN.procs[pr.nom].c]
      inserer l dans sortie
    suivant
  suivant
  pour chaque l dans GEN.corps["lx_programme"]
    inserer l dans sortie
  suivant
  && enregistrement des noms et des procédures
  inserer "static void lx_enregistrer(void) {" dans sortie
  i = 0
  pour chaque nm dans GEN.noms
    inserer "  N[" + chaine(i) + "] = lxr_intern(" + C_CHAINE(nm) + ");" dans sortie
    i = i + 1
  suivant
  pour chaque pr dans prog.procs
    inserer "  lxr_declarer(" + C_CHAINE(pr.nom) + ", " + GEN.procs[pr.nom].c + ", " + C_CHAINE(pr.source) + ", " + chaine(pr.ligne) + ", " + chaine(pr.derniere) + ");" dans sortie
  suivant
  inserer "  lx_profondeur_max = " + chaine(options.profondeur) + ";" dans sortie
  inserer "}" dans sortie
  inserer "" dans sortie
  inserer TEXTE_POINT_ENTREE(prog, options) dans sortie
retourner joindre(sortie, "\n") + "\n"

&& Point d'entrée : exécutable (main) ou bibliothèque (API wdlexis_* en JSON)
fonction TEXTE_POINT_ENTREE(prog, options)
  locale vide = #prog.main.corps = 0
  locale principal = GEN.procs["PRINCIPAL"]
  locale r = {}
  locale lancer
  si vide et principal <> nul
    lancer = principal.c
  sinonsi vide
    lancer = ""
  sinon
    lancer = "lx_programme"
  finsi
  si options.type = "bibliotheque"
    inserer "/* Bibliothèque : API compatible avec les bibliothèques générées par wdlexis+. */" dans r
    inserer "static int lx_init_lib(void) {" dans r
    inserer "  int rc = lx_preparer(0, NULL, " + C_CHAINE(options.principal) + ", 0, 1);" dans r
    inserer "  if (rc) return rc;" dans r
    inserer "  lx_enregistrer();" dans r
    si non vide
      inserer "  lx_v res = {0};" dans r
      inserer "  if (lx_programme(&res, 0, NULL)) { lx_vider(&res); lxr_lib_relacher(); return 1; }" dans r
      inserer "  lx_vider(&res);" dans r
    finsi
    inserer "  lxr_lib_relacher();" dans r
    inserer "  return 0;" dans r
    inserer "}" dans r
    inserer "#if defined(_WIN32)" dans r
    inserer "#  include <windows.h>" dans r
    inserer "static INIT_ONCE lx_once = INIT_ONCE_STATIC_INIT;" dans r
    inserer "static int lx_init_rc = -1;" dans r
    inserer "static BOOL CALLBACK lx_init_cb(PINIT_ONCE o, PVOID p, PVOID *c) { (void)o; (void)p; (void)c; lx_init_rc = lx_init_lib(); return TRUE; }" dans r
    inserer "static int lx_init(void) { InitOnceExecuteOnce(&lx_once, lx_init_cb, NULL, NULL); return lx_init_rc; }" dans r
    inserer "#else" dans r
    inserer "#  include <pthread.h>" dans r
    inserer "static pthread_once_t lx_once = PTHREAD_ONCE_INIT;" dans r
    inserer "static int lx_init_rc = -1;" dans r
    inserer "static void lx_init_cb(void) { lx_init_rc = lx_init_lib(); }" dans r
    inserer "static int lx_init(void) { pthread_once(&lx_once, lx_init_cb); return lx_init_rc; }" dans r
    inserer "#endif" dans r
    inserer "LX_EXPORT int wdlexis_initialiser(void) { return lx_init(); }" dans r
    inserer "LX_EXPORT char *wdlexis_appeler(const char *procedure, const char *arguments_json) {" dans r
    inserer "  if (lx_init() != 0) return NULL;" dans r
    inserer "  return lxr_lib_appeler(procedure, arguments_json);" dans r
    inserer "}" dans r
    inserer "LX_EXPORT void wdlexis_liberer(char *resultat) { lxr_lib_liberer(resultat); }" dans r
    inserer "LX_EXPORT const char *wdlexis_derniere_erreur(void) { return lxr_lib_erreur(); }" dans r
    inserer "LX_EXPORT void wdlexis_terminer(void) { if (lx_init_rc == 0) { lxr_lib_entrer(); lxr_terminer(); } }" dans r
    inserer "LX_EXPORT const char *wdlexis_version(void) { return \"clxe " + VERSION_CLXE + "\"; }" dans r
    && appels directs en C : <proc>(ret, argc, argv) avec les valeurs de lexisrt.h
    pour chaque pr dans prog.procs
      inserer "LX_EXPORT int lx_" + C_IDENT(minuscule(pr.nom)) + "(lx_v *ret, int argc, lx_v *argv) {" dans r
      inserer "  if (lx_init() != 0) return 1;" dans r
      inserer "  lxr_lib_entrer();" dans r
      inserer "  int rc = " + GEN.procs[pr.nom].c + "(ret, argc, argv);" dans r
      inserer "  lxr_lib_sortir();" dans r
      inserer "  return rc;" dans r
      inserer "}" dans r
    suivant
    retourner joindre(r, "\n")
  finsi
  locale service = options.type = "service"
  si service
    && service : le corps du programme est lancé par lxr_service (arrêt propre, Windows SCM)
    inserer "static int lx_corps(void) {" dans r
    inserer "  int rc = 0;" dans r
  sinon
    inserer "int main(int argc, char **argv) {" dans r
    inserer "  int rc = lx_preparer(argc, argv, " + C_CHAINE(options.principal) + ", " + sisinon(options.graphique, "1", "0") + ", 0);" dans r
    inserer "  if (rc) return rc;" dans r
  finsi
  si options.type = "graphique"
    inserer "  lxr_mode_graphique();" dans r
  finsi
  inserer "  lx_enregistrer();" dans r
  inserer "  lx_v res = {0};" dans r
  si lancer = ""
    inserer "  lxr_erreur(" + C_CHAINE(prog.main.source + ":1: rien à exécuter : écrivez des instructions en tête du fichier principal, ou une procédure PRINCIPAL") + ");" dans r
    inserer "  rc = lxr_rapport();" dans r
  sinon
    inserer "  int n = lxr_nb_args();" dans r
    inserer "  lx_v *args = n > 0 ? (lx_v *)calloc((size_t)n, sizeof(lx_v)) : NULL;" dans r
    inserer "  for (int i = 0; i < n; i++) lxr_arg(i, &args[i]);" dans r
    inserer "  if (" + lancer + "(&res, n, args)) rc = lxr_rapport();" dans r
    inserer "  else if (lxr_boucle()) rc = lxr_rapport();" dans r
    inserer "  for (int i = 0; i < n; i++) lx_vider(&args[i]);" dans r
    inserer "  free(args);" dans r
  finsi
  inserer "  lx_vider(&res);" dans r
  si service
    inserer "  return rc;" dans r
    inserer "}" dans r
    inserer "int main(int argc, char **argv) {" dans r
    inserer "  int rc = lx_preparer(argc, argv, " + C_CHAINE(options.principal) + ", " + sisinon(options.graphique, "1", "0") + ", 0);" dans r
    inserer "  if (rc) return rc;" dans r
    inserer "  rc = lxr_service(" + C_CHAINE(options.nom) + ", lx_corps);" dans r
  finsi
  inserer "  lxr_terminer();" dans r
  inserer "  return rc;" dans r
  inserer "}" dans r
retourner joindre(r, "\n")
