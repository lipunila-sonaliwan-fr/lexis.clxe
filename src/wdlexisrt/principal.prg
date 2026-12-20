&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& wdlexisrt - runtime autonome du langage Lexis+, écrit en Lexis+ et compilé par clxe
&&
&&   wdlexisrt programme.prg [arguments...]   exécute un programme (et les .prg de son dossier)
&&   wdlexisrt --verifier fichier.prg...       vérifie sans exécuter
&&   wdlexisrt --formater / --accentuer        met en forme les sources
&&   wdlexisrt --tests [dossier|fichier.prg]   tests unitaires
&&   wdlexisrt --profil programme.prg          exécution avec profil
&&   wdlexisrt --lsp                           serveur LSP
&&   wdlexisrt -e "code"                       exécute du code
&&   wdlexisrt --paquets                       paquets disponibles
&&
&& Le programme exécuté tourne dans un interpréteur neuf (paquet clxert du runtime
&& graphique liblexisrt-gui) : mêmes paquets que l'atelier ; s'il a ouvert des
&& fenêtres sans appeler interface.executer(), la boucle de l'interface tourne
&& jusqu'à leur fermeture.
&&
&& Compilation : clxe --avec-interface -o wdlexisrt src/wdlexisrt

globale VERSION_RT = "1.0.0"
globale RT = paquet("clxert")

systeme.quitter(WDLEXISRT(systeme.args))

procedure USAGE()
  ? "wdlexisrt " + VERSION_RT + " - runtime du langage Lexis+ (écrit en Lexis+, compilé par clxe)"
  ? "  wdlexisrt programme.prg [arguments...]"
  ? "  wdlexisrt --verifier fichier.prg...        syntaxe, collisions de noms, types déclarés"
  ? "  wdlexisrt --formater [--ecrire] fichier.prg|dossier...   (conventions : .lexisformat)"
  ? "  wdlexisrt --accentuer [--ecrire] fichier.prg|dossier...  (mots-clés et noms écrits avec leurs accents)"
  ? "  wdlexisrt --tests [dossier|fichier.prg] [--filtre nom] [--json]"
  ? "  wdlexisrt --profil programme.prg [arguments...]"
  ? "  wdlexisrt --lsp                             serveur LSP (entrée/sortie standard)"
  ? "  wdlexisrt -e \"code\""
  ? "  wdlexisrt --paquets"
retourner

procedure ERR(s)
  es.erreur:ecrire(s + car(10))
retourner

fonction WDLEXISRT(args)
  si #args < 1
    USAGE()
    retourner 1
  finsi
  locale premier = args[1]
  locale reste = SOUSLISTE(args, 2)
  faire cas
  cas premier = "-h" ou premier = "--aide" ou premier = "--help"
    USAGE()
    retourner 0
  cas premier = "--version"
    ? "wdlexisrt " + VERSION_RT
    retourner 0
  cas premier = "--paquets"
    pour chaque p dans RT.paquets()
      ? CADRER(p.nom, 12) + sisinon(p.toujours, "toujours  ", "par nom   ") + p.description
    suivant
    retourner 0
  cas premier = "--verifier" ou premier = "--vérifier"
    si #reste < 1
      USAGE()
      retourner 1
    finsi
    retourner VERIFIER(reste)
  cas premier = "--formater"
    retourner FORMATER(reste, faux)
  cas premier = "--accentuer"
    retourner FORMATER(reste, vrai)
  cas premier = "--tests"
    retourner TESTS(reste)
  cas premier = "--lsp"
    RT.lsp()
    retourner 0
  fincas
  locale profil = faux
  si premier = "--profil"
    si #reste < 1
      USAGE()
      retourner 1
    finsi
    profil = vrai
    args = reste
    premier = args[1]
  finsi
  si premier = "-e"
    si #args < 2
      USAGE()
      retourner 1
    finsi
    retourner RT.executer({code = args[2]}, SOUSLISTE(args, 3), profil)
  finsi
retourner RT.executer(premier, SOUSLISTE(args, 2), profil)

fonction SOUSLISTE(t, debut)
  locale r = {}
  pour i = debut a #t
    inserer t[i] dans r
  suivant
retourner r

&& alignement à gauche sur n caractères (et non octets)
fonction CADRER(s, n)
  tantque longueur(s) < n
    s = s + " "
  fintantque
retourner s

&& fichiers .prg désignés : fichiers donnés, ou .prg des dossiers (sauf dossiers cachés)
fonction FICHIERS_PRG(args)
  locale r = {}
  pour chaque a dans args
    si fichier.estdossier(a)
      pour chaque rel dans fichier.liste(a, vrai)
        locale p = fichier.joindre(a, rel)
        locale u = remplacertexte(p, car(92), "/")
        si finitpar(minuscule(rel), ".prg") et non contient(u, "/.")
          inserer p dans r
        finsi
      suivant
    sinon
      inserer a dans r
    finsi
  suivant
retourner r

fonction VERIFIER(args)
  locale rc = 0
  pour chaque chemin dans FICHIERS_PRG(args)
    locale diags = nul
    essayer
      diags = RT.verifier(chemin)
    capturer e
      ERR("lecture impossible : " + chemin)
      rc = max(rc, 1)
    finessayer
    si diags <> nul
      locale erreurs = 0
      pour chaque d dans diags
        ? chemin + ":" + chaine(d.ligne) + ":" + chaine(d.colonne) + ": " + d.gravite + " : " + d.message
        si d.gravite = "error" ou d.gravite = "erreur"
          erreurs = erreurs + 1
        finsi
      suivant
      si erreurs > 0
        rc = 2
      finsi
    finsi
  suivant
retourner rc

fonction FORMATER(args, accents)
  locale ecrire = faux
  locale fichiers = {}
  pour chaque a dans args
    si a = "--ecrire" ou a = "--écrire" ou a = "-w"
      ecrire = vrai
    sinon
      inserer a dans fichiers
    finsi
  suivant
  locale rc = 0
  pour chaque chemin dans FICHIERS_PRG(fichiers)
    locale r = nul
    essayer
      r = RT.formater(chemin, accents)
    capturer e
      ERR("lecture impossible : " + chemin)
      rc = 1
    finessayer
    si r = nul
      && déjà signalé
    sinonsi non r.sur
      ERR(chemin + " : " + r.message)
      rc = 2
    sinonsi ecrire
      si r.change
        fichier.ecrire(chemin, r.texte)
        ? sisinon(accents, "accentué : ", "formaté : ") + chemin
      finsi
    sinon
      es.sortie:ecrire(r.texte)
    finsi
  suivant
retourner rc

fonction TESTS(args)
  locale cible = fichier.courant()
  locale filtre = ""
  locale enjson = faux
  locale i = 1
  tantque i <= #args
    si args[i] = "--filtre"
      i = i + 1
      si i <= #args
        filtre = args[i]
      finsi
    sinonsi args[i] = "--json"
      enjson = vrai
    sinon
      cible = args[i]
    finsi
    i = i + 1
  fintantque
retourner RT.tests(cible, filtre, enjson)
