&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& arbre.prg - clxe : forme canonique de l'arbre syntaxique (option --arbre), comparée à
&& celle de l'analyseur du runtime (lexis/parser.nim) pour vérifier l'analyseur de clxe.

fonction AQ(s)
retourner '"' + remplacertexte(remplacertexte(remplacertexte(s, "\\", "\\\\"), '"', '\\"'), "\n", "\\n") + '"'

fonction ATY(t)
retourner "(type " + chaine(t.genre) + " " + sisinon(t.nullable, "1", "0") + ")"

fonction AX(e)
  si e = nul
    retourner "_"
  finsi
  locale k = e.k
  locale r, it
  faire cas
  cas k = "nul" ou k = "vrai" ou k = "faux"
    retourner k
  cas k = "ent"
    retourner "(ent " + chaine(e.v) + ")"
  cas k = "dec"
    retourner "(dec " + chaine(e.v) + ")"
  cas k = "chaine"
    retourner "(chaine " + AQ(e.v) + ")"
  cas k = "locale"
    retourner "(loc " + chaine(e.slot) + ")"
  cas k = "nom"
    retourner "(nom " + e.u + ")"
  cas k = "ref"
    retourner "(ref " + e.u + ")"
  cas k = "champ"
    retourner "(champ " + e.alias + " " + e.champ + ")"
  cas k = "index"
    retourner "(index " + AX(e.o) + " " + AX(e.c) + ")"
  cas k = "appel"
    r = "(appel " + AX(e.f)
    pour chaque a dans e.args
      r = r + " " + AX(a)
    suivant
    retourner r + ")"
  cas k = "methode"
    r = "(methode " + AX(e.o) + " " + e.m
    pour chaque a dans e.args
      r = r + " " + AX(a)
    suivant
    retourner r + ")"
  cas k = "bin"
    retourner "(bin " + e.op + " " + AX(e.a) + " " + AX(e.b) + ")"
  cas k = "et" ou k = "ou"
    retourner "(" + k + " " + AX(e.a) + " " + AX(e.b) + ")"
  cas k = "non" ou k = "neg" ou k = "long" ou k = "par"
    retourner "(" + k + " " + AX(e.e) + ")"
  cas k = "table"
    r = "(table"
    pour chaque it dans e.items
      si it.clef
        r = r + " (k " + AX(it.k) + " " + AX(it.v) + ")"
      sinon
        r = r + " (v " + AX(it.v) + ")"
      finsi
    suivant
    retourner r + ")"
  cas k = "sisinon"
    retourner "(sisinon " + AX(e.c) + " " + AX(e.a) + " " + AX(e.b) + ")"
  fincas
retourner "(? " + chaine(k) + ")"

fonction AES(liste)
  locale r = ""
  pour i = 1 a #liste
    r = r + " " + AX(liste[i])
  suivant
retourner r

fonction ABL(corps, ind)
  locale parts = {}
  pour chaque s dans corps
    inserer AST(s, ind) dans parts
  suivant
retourner joindre(parts, "\n")

fonction ABLOCS(s, ind)
  locale r = ""
  pour chaque b dans s.blocks
    r = r + "\n" + ind + " bloc\n" + ABL(b, ind + "  ")
  suivant
retourner r

fonction ZK(z)
  locale m = {utiliser = "zkUse", selectionner = "zkSelect", fermer = "zkClose", aller = "zkGo", ;
              sauter = "zkSkip", ajouter = "zkAppend", remplacer = "zkReplace", effacer = "zkDelete", ;
              localiser = "zkLocate", continuer = "zkContinue", chercher = "zkSeek", ;
              parcourir = "zkScan", compter = "zkCount", rafraichir = "zkRefresh"}
retourner m[majuscule(z)]

fonction AST(s, ind)
  locale r = ind + chaine(s.l) + " "
  locale k = s.k
  locale n
  faire cas
  cas k = "locale"
    r = r + "locale " + chaine(s.slots[1]) + sisinon(s.typed, " " + ATY(s.ty), "") + AES(s.e)
  cas k = "affecter" ou k = "stocker" ou k = "appel" ou k = "erreur" ou k = "liberer" ou k = "nouvelletable" ou k = "fixermeta" ou k = "retourner"
    r = r + k + AES(s.e)
  cas k = "compose"
    r = r + "compose " + s.op + AES(s.e)
  cas k = "afficher"
    r = r + "afficher " + sisinon(s.flag, "1", "0") + AES(s.e)
  cas k = "si"
    r = r + "si" + AES(s.e) + ABLOCS(s, ind)
  cas k = "tantque"
    r = r + "tantque" + AES(s.e) + "\n" + ABL(s.corps, ind + "  ")
  cas k = "pour"
    r = r + "pour " + chaine(s.slots[1]) + AES(s.e) + "\n" + ABL(s.corps, ind + "  ")
  cas k = "pourchaque"
    r = r + "pourchaque " + joindre(s.slots, ",") + AES(s.e) + "\n" + ABL(s.corps, ind + "  ")
  cas k = "sortir" ou k = "boucler"
    r = r + k
  cas k = "essayer"
    r = r + "essayer " + chaine(s.slot) + ABLOCS(s, ind)
  cas k = "parametres"
    r = r + "parametres " + joindre(s.slots, ",")
  cas k = "globale"
    r = r + "globale " + s.name + sisinon(s.typed, " " + ATY(s.ty), "") + AES(s.e)
  cas k = "inserer"
    r = r + "inserer " + sisinon(s.name = nul, "-", s.name) + AES(s.e)
  cas k = "retirer"
    r = r + "retirer " + sisinon(s.name = nul, "-", s.name) + " " + AX(s.t) + " " + AX(s.x) + " " + AX(s.dest)
  cas k = "associer"
    r = r + "associer " + s.name + " " + AQ(s.name2) + AES(s.e)
  cas k = "sql"
    r = r + "sql " + AX(s.sql) + " " + AX(s.dest) + AES(s.params)
  cas k = "zone"
    r = r + "zone " + ZK(s.zk) + " " + sisinon(s.name = nul ou s.name = "", "-", s.name)
    pour chaque nm dans s.names
      r = r + " " + AQ(nm)
    suivant
    faire cas
    cas s.zk = "utiliser"
      r = r + " " + AX(s.table) + " " + AX(s.ordre) + " " + AX(s.filtre)
    cas s.zk = "parcourir"
      r = r + " " + AX(s.cond) + "\n" + ABL(s.corps, ind + "  ")
    cas s.zk = "compter"
      r = r + " " + AX(s.cond) + " " + AX(s.dest)
    autrement
      r = r + AES(s.e)
    fincas
  autrement
    r = r + "? " + chaine(k)
  fincas
retourner r

fonction APROTO(p)
  locale r = "procedure " + p.nom + " " + chaine(p.nparams) + " " + chaine(p.nslots) + " " + sisinon(p.args, "1", "0") + " " + chaine(p.ligne) + " " + chaine(p.derniere)
  pour chaque t dans p.ptypes
    r = r + " " + ATY(t)
  suivant
  si p.aret
    r = r + " -> " + ATY(p.rtype)
  finsi
retourner r + "\n" + ABL(p.corps, "  ")

fonction ARBRE(chemin)
  essayer
    locale prog = ANALYSER(fichier.lire(chemin), chemin)
    ? APROTO(prog.main)
    pour chaque p dans prog.procs
      ? APROTO(p)
    suivant
  capturer e
    si type(e) = "table" et e.syntaxe = vrai
      ? "ERREUR " + chaine(e.ligne) + " " + e.message
    sinon
      erreur e
    finsi
  finessayer
retourner 0
