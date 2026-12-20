&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& principal.prg - clxe : compilateur Lexis+ → C → code machine (par Zig)
&&
&&   clxe [options] programme.prg | dossier
&&
&& Le projet (fichier principal et autres .prg de son dossier, comme le runtime) est
&& analysé, traduit en C (lexisrt.h), puis compilé par Zig pour chaque cible. Le
&& programme produit utilise le runtime partagé liblexisrt (.so, .dylib, .dll), qui
&& contient les paquets de Lexis+.

globale VERSION_CLXE = "1.2.0"
globale JOURNAL_ACTIF = faux

INIT_LETTRES()
systeme.quitter(CLXE(systeme.args))

procedure AIDE()
  ? "clxe " + VERSION_CLXE + " - compilateur Lexis+ (C par Zig, runtime partagé liblexisrt)"
  ? "CC BY-NC-SA 4.0 - jean-marc \"jihem\" quere 2026"
  ?
  ? "  clxe [options] programme.prg | dossier"
  ?
  ? "  -o nom                    nom de l'exécutable ou de la bibliothèque (défaut : nom du projet)"
  ? "  --type=console            programme en console (défaut)"
  ? "  --type=graphique          application à fenêtres (paquet interface ; choisi d'office s'il est utilisé)"
  ? "  --type=service            programme de fond (arrêt propre, fichiers d'installation systemd, launchd, sc)"
  ? "  --type=bibliotheque       bibliothèque partagée (.so, .dylib, .dll) et son en-tête C"
  ? "  --type=bibliotheque-lexis bibliothèque Lexis+ lib/<nom>.lxb (paquet(\"nom\")), pour tous les systèmes"
  ? "  --avec-interface          programme console lié au runtime graphique (peut ouvrir des fenêtres)"
  ? "  --cible=liste             linux-x64, linux-arm64, macos-x64, macos-arm64, windows-x64,"
  ? "                            windows-arm64, hote (défaut) ou toutes"
  ? "  --sortie=dossier          dossier des programmes produits (défaut : clxe/ dans le projet)"
  ? "  -O0 -O1 -O2 -O3 -Os       optimisation du C (défaut : -O2)"
  ? "  --profondeur=n            profondeur d'appel maximale (défaut : 200, comme l'interpréteur)"
  ? "  --c                       écrit seulement le fichier C (avec lexisrt.h)"
  ? "  --garder-c                garde le fichier C à côté du programme produit"
  ? "  --executer [arguments]    exécute le programme produit (cible de l'hôte), avec les arguments qui suivent"
  ? "  --zig=chemin              exécutable de Zig (sinon : zig/ de clxe, de wdlexis+ (WDLEXIS), CLXE_ZIG, PATH)"
  ? "  Applications graphiques (sinon : .wdlexis/application.ini du projet, ou icone.png) :"
  ? "  --icone=image             icône (PNG, JPEG, BMP, GIF) : .icns (paquet .app), .ico (Windows), .png (Linux)"
  ? "  --cadrage=g,h,c           partie carrée de l'image (fractions : gauche, haut, côté ; défaut : carré centré)"
  ? "  --nom=texte               nom affiché (paquet macOS « texte.app », Info.plist, version Windows)"
  ? "  --identifiant=id          CFBundleIdentifier (défaut : wdlexis.app.<projet>)"
  ? "  --version-app=x.y.z       version de l'application (défaut : 1.0)"
  ? "  --sans-donnees            ne copie pas les fichiers du projet (hors .prg) à côté du programme"
  ? "  --sans-bibliotheques      ne copie pas linOS/, macOS/, winOS/ (DuckDB, SDL3, PDFium...)"
  ? "  --archive                 archive de chaque dossier produit (.zip pour Windows et macOS, .tgz pour Linux)"
  ? "  --journal                 messages pour l'atelier (J<tab>genre<tab>texte, P<tab>fraction<tab>étape)"
  ? "  --verbeux                 affiche les commandes"
  ? "  --version                 version de clxe et du runtime"
retourner

fonction CLXE(args)
  locale opts = {type = "", cibles = {}, sortie = "", optim = "-O2", profondeur = 200, ;
                 seulementc = faux, garderc = faux, executer = faux, args_exec = {}, verbeux = faux, ;
                 zig = "", nom = "", donnees = vrai, libos = vrai, ;
                 icone = "", cadrage = "", nomapp = "", identifiant = "", versionapp = "", ;
                 archive = faux, avecinterface = faux}
  locale entree = ""
  locale i = 1
  locale a, v
  tantque i <= #args
    a = args[i]
    si opts.executer
      inserer a dans opts.args_exec
    sinonsi a = "--aide" ou a = "-h" ou a = "--help"
      AIDE()
      retourner 0
    sinonsi a = "--version"
      ? "clxe " + VERSION_CLXE
      retourner 0
    sinonsi a = "--arbre"
      && vérification de l'analyseur : arbre syntaxique canonique, comparé à celui du runtime
      retourner ARBRE(args[i + 1])
    sinonsi a = "-o"
      i = i + 1
      opts.nom = args[i]
    sinonsi commencepar(a, "--type=")
      opts.type = minuscule(souschaine(a, 8))
      opts.type = remplacertexte(opts.type, "è", "e")
      opts.type = remplacertexte(remplacertexte(opts.type, "_", "-"), "lexis+", "lexis")
      si non contient({"console", "graphique", "service", "bibliotheque", "bibliotheque-lexis"}, opts.type)
        MSG("clxe : type inconnu : " + opts.type)
        retourner 2
      finsi
    sinonsi commencepar(a, "--cible=") ou commencepar(a, "--cibles=")
      v = souschaine(a, position("=", a) + 1)
      pour chaque c dans decouper(v, ",")
        c = rogner(minuscule(c))
        si c = "toutes"
          pour chaque t dans CIBLES()
            inserer t.nom dans opts.cibles
          suivant
        sinonsi c = "hote" ou c = "hôte"
          inserer CIBLE_HOTE() dans opts.cibles
        sinonsi CIBLE(c) = nul
          MSG("clxe : cible inconnue : " + c)
          retourner 2
        sinon
          inserer c dans opts.cibles
        finsi
      suivant
    sinonsi commencepar(a, "--sortie=")
      opts.sortie = souschaine(a, 10)
    sinonsi a = "-O0" ou a = "-O1" ou a = "-O2" ou a = "-O3" ou a = "-Os"
      opts.optim = a
    sinonsi commencepar(a, "--profondeur=")
      opts.profondeur = valeur(souschaine(a, 14))
    sinonsi a = "--c"
      opts.seulementc = vrai
    sinonsi a = "--garder-c"
      opts.garderc = vrai
    sinonsi a = "--executer"
      opts.executer = vrai
    sinonsi commencepar(a, "--zig=")
      opts.zig = souschaine(a, 7)
    sinonsi commencepar(a, "--icone=") ou commencepar(a, "--icône=")
      opts.icone = souschaine(a, position("=", a) + 1)
    sinonsi commencepar(a, "--cadrage=")
      opts.cadrage = souschaine(a, 11)
    sinonsi commencepar(a, "--nom=")
      opts.nomapp = souschaine(a, 7)
    sinonsi commencepar(a, "--identifiant=")
      opts.identifiant = souschaine(a, 15)
    sinonsi commencepar(a, "--version-app=")
      opts.versionapp = souschaine(a, 15)
    sinonsi a = "--sans-donnees" ou a = "--sans-données"
      opts.donnees = faux
    sinonsi a = "--sans-bibliotheques" ou a = "--sans-bibliothèques"
      opts.libos = faux
    sinonsi a = "--archive"
      opts.archive = vrai
    sinonsi a = "--journal"
      JOURNAL_ACTIF = vrai
    sinonsi a = "--avec-interface"
      opts.avecinterface = vrai
    sinonsi a = "--verbeux" ou a = "-v"
      opts.verbeux = vrai
    sinonsi commencepar(a, "-")
      MSG("clxe : option inconnue : " + a + " (clxe --aide)")
      retourner 2
    sinonsi entree = ""
      entree = a
    sinon
      MSG("clxe : un seul programme ou dossier à la fois (" + a + ")")
      retourner 2
    finsi
    i = i + 1
  fintantque
  si entree = ""
    AIDE()
    retourner 2
  finsi
  si #opts.cibles = 0
    inserer CIBLE_HOTE() dans opts.cibles
  finsi
  locale rc = 0
  essayer
    rc = COMPILER(entree, opts)
  capturer e
    locale m
    si type(e) = "table" et e.syntaxe = vrai
      m = e.source + ":" + chaine(e.ligne) + ": " + e.message
      rc = 2
    sinon
      m = "clxe : " + texte(e)
      rc = 1
    finsi
    si JOURNAL_ACTIF
      J("erreur", m)
      J("erreur", "Génération interrompue.")
    sinon
      es.erreur:ecrire(m + "\n")
    finsi
  finessayer
retourner rc
