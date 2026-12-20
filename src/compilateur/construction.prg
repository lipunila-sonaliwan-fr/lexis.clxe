&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& construction.prg - clxe : projet, cibles, appel de Zig, distribution

&& ------------------------------------------------------------------ cibles

fonction CIBLES()
  retourner {;
    {nom = "linux-x64", triple = "x86_64-linux-gnu.2.28", os = "linux", libos = "linOS", exe = "", lib = "liblexisrt.so", pre = "lib", ext = ".so"}, ;
    {nom = "linux-arm64", triple = "aarch64-linux-gnu.2.28", os = "linux", libos = "linOS", exe = "", lib = "liblexisrt.so", pre = "lib", ext = ".so"}, ;
    {nom = "macos-x64", triple = "x86_64-macos.11.0", os = "macos", libos = "macOS", exe = "", lib = "liblexisrt.dylib", pre = "lib", ext = ".dylib"}, ;
    {nom = "macos-arm64", triple = "aarch64-macos.11.0", os = "macos", libos = "macOS", exe = "", lib = "liblexisrt.dylib", pre = "lib", ext = ".dylib"}, ;
    {nom = "windows-x64", triple = "x86_64-windows-gnu", os = "windows", libos = "winOS", exe = ".exe", lib = "lexisrt.dll", pre = "", ext = ".dll"}, ;
    {nom = "windows-arm64", triple = "aarch64-windows-gnu", os = "windows", libos = "winOS", exe = ".exe", lib = "lexisrt.dll", pre = "", ext = ".dll"}}

fonction CIBLE(nom)
  pour chaque t dans CIBLES()
    si t.nom = nom
      retourner t
    finsi
  suivant
retourner nul

fonction CIBLE_HOTE()
  locale p = systeme.plateforme()
  locale arch = "x64"
  locale m = systeme.env("PROCESSOR_ARCHITECTURE")
  si m <> nul et contient(minuscule(m), "arm")
    arch = "arm64"
  finsi
  si p = "linux" ou p = "macosx"
    locale r = systeme.capturer("uname -m")
    si contient(r.sortie, "aarch64") ou contient(r.sortie, "arm64")
      arch = "arm64"
    finsi
  finsi
  si p = "macosx"
    retourner "macos-" + arch
  sinonsi p = "windows"
    retourner "windows-" + arch
  finsi
retourner "linux-" + arch

fonction HOTE_WINDOWS()
retourner systeme.plateforme() = "windows"

&& ------------------------------------------------------------------ chemins

fonction SEP()
retourner sisinon(HOTE_WINDOWS(), "\\", "/")

fonction CH(a, b)
retourner fichier.joindre(a, b)

&& Argument de commande protégé pour le shell de l'hôte
fonction Q(a)
  si HOTE_WINDOWS()
    retourner '"' + remplacertexte(a, '"', '\\"') + '"'
  finsi
retourner "'" + remplacertexte(a, "'", "'\\''") + "'"

fonction COMMANDE(liste)
  locale r = {}
  pour chaque a dans liste
    inserer Q(a) dans r
  suivant
retourner joindre(r, " ")

&& Dossier de clxe (runtime/, zig/, linOS/...) : à côté de l'exécutable
fonction DOSSIER_CLXE()
  && dossier qui contient runtime/ : CLXE_DOSSIER, le dossier de l'exécutable, ou deux
  && niveaux au-dessus (distribution : bin/<hôte>/clxe)
  locale d = systeme.env("CLXE_DOSSIER")
  si d <> nul
    retourner d
  finsi
  d = systeme.dossierprogramme()
  si fichier.estdossier(CH(d, "runtime"))
    retourner d
  finsi
  locale haut = fichier.dossier(fichier.dossier(d))
  si fichier.estdossier(CH(haut, "runtime"))
    retourner haut
  finsi
retourner d

fonction TROUVER_ZIG(opts)
  locale hote = CIBLE_HOTE()
  locale exe = sisinon(HOTE_WINDOWS(), "zig.exe", "zig")
  locale cands = {}
  si opts.zig <> ""
    inserer opts.zig dans cands
  finsi
  locale e = systeme.env("CLXE_ZIG")
  si e <> nul
    inserer e dans cands
  finsi
  inserer CH(CH(CH(DOSSIER_CLXE(), "zig"), hote), exe) dans cands
  e = systeme.env("WDLEXIS")
  si e <> nul
    inserer CH(CH(CH(e, "zig"), hote), exe) dans cands
  finsi
  pour chaque c dans cands
    si fichier.estfichier(c)
      retourner c
    finsi
  suivant
  && dans le PATH
  locale r = systeme.capturer(sisinon(HOTE_WINDOWS(), "where zig", "command -v zig"))
  si r.code = 0 et rogner(r.sortie) <> ""
    retourner rogner(decouper(rogner(r.sortie), "\n")[1])
  finsi
  ECHEC("Zig introuvable : placez-le dans " + CH(CH(DOSSIER_CLXE(), "zig"), hote) + ;
        ", ou indiquez --zig=chemin, CLXE_ZIG, WDLEXIS (dossier de wdlexis+) ou le PATH")
retourner nul

&& Bibliothèque de Zig (zig/lib à côté de zig/<hôte>/zig, comme dans wdlexis+)
procedure PREPARER_ZIG_LIB(zig)
  locale lib = CH(fichier.dossier(fichier.dossier(zig)), "lib")
  si systeme.env("ZIG_LIB_DIR") = nul et fichier.estfichier(CH(CH(lib, "std"), "std.zig"))
    systeme.fixerenv("ZIG_LIB_DIR", lib)
  finsi
retourner

&& Nom du runtime partagé : liblexisrt (console) ou liblexisrt-gui (graphique), pour
&& qu'un programme graphique ne puisse jamais charger le runtime console
fonction NOM_RUNTIME(cible, variante)
  locale base = sisinon(variante = "graphique", "lexisrt-gui", "lexisrt")
retourner cible.pre + base + cible.ext

&& Dossier du runtime d'une cible : runtime/<cible>/<variante>
fonction DOSSIER_RUNTIME(cible, variante)
  locale d = CH(CH(CH(DOSSIER_CLXE(), "runtime"), cible.nom), variante)
  si non fichier.estfichier(CH(d, NOM_RUNTIME(cible, variante)))
    ECHEC("runtime introuvable pour " + cible.nom + " (" + variante + ") : " + CH(d, NOM_RUNTIME(cible, variante)))
  finsi
retourner d

fonction DOSSIER_INCLUDE()
retourner CH(CH(DOSSIER_CLXE(), "runtime"), "include")

&& Bibliothèques de wdlexis+ (SDL3, DuckDB, PDFium...) pour un système : linOS, macOS, winOS
fonction DOSSIER_LIBOS(cible)
  locale cands = {CH(DOSSIER_CLXE(), cible.libos)}
  locale e = systeme.env("WDLEXIS")
  si e <> nul
    inserer CH(e, cible.libos) dans cands
  finsi
  pour chaque c dans cands
    si fichier.estdossier(c)
      retourner c
    finsi
  suivant
retourner nul

&& ------------------------------------------------------------------ projet

&& Fichier de tests unitaires (non chargé avec le programme), comme isTestSource
fonction EST_TEST(rel)
  locale r = minuscule(remplacertexte(rel, "\\", "/"))
  locale n = fichier.nom(r)
  si non finitpar(n, ".prg")
    retourner faux
  finsi
retourner commencepar(n, "test_") ou finitpar(n, "_test.prg") ou finitpar(n, ".test.prg") ou ;
          commencepar(r, "tests/") ou contient(r, "/tests/")

&& Fichiers .prg du projet (sous-dossiers compris, sauf cachés et sortie de clxe), triés
fonction FICHIERS_PROJET(dossier, principal, exclure)
  locale res = {}
  locale relp = remplacertexte(principal, "\\", "/")
  pour chaque f dans fichier.liste(dossier, vrai)
    locale rel = remplacertexte(f, "\\", "/")
    locale ok = finitpar(minuscule(rel), ".prg") et rel <> relp
    ok = ok et non commencepar(rel, ".") et non contient(rel, "/.")
    si exclure <> "" et commencepar(rel, exclure + "/")
      ok = faux
    finsi
    si ok et EST_TEST(rel) et non EST_TEST(relp)
      ok = faux
    finsi
    si ok
      inserer rel dans res
    finsi
  suivant
  trier(res)
retourner res

&& ------------------------------------------------------------------ compilation

procedure TRACE(opts, s)
  si opts.verbeux
    MSG(s)
  finsi
retourner

&& Messages de clxe : sur la sortie d'erreur (non tamponnée), comme les compilateurs C,
&& pour ne pas se mêler à la sortie du programme lancé par --executer
procedure MSG(s)
  si JOURNAL_ACTIF
    locale m = sisinon(commencepar(s, "clxe : "), souschaine(s, 8), s)
    J(sisinon(commencepar(m, "avertissement"), "avertissement", "texte"), m)
  sinon
    es.erreur:ecrire(s + "\n")
  finsi
retourner

&& Journal pour l'atelier (--journal) : « J<tab>genre<tab>texte » (lignes suivantes : genre
&& « suite »), « P<tab>fraction<tab>étape » ; sur la sortie d'erreur, non tamponnée.
procedure J(genre, texte)
  locale t = car(9)
  locale g = genre
  pour chaque l dans decouper(remplacertexte(texte, car(13), ""), car(10))
    es.erreur:ecrire("J" + t + g + t + l + car(10))
    g = "suite"
  suivant
retourner

procedure ETAPE(fraction, libelle)
  si JOURNAL_ACTIF
    es.erreur:ecrire("P" + car(9) + chaine(fraction) + car(9) + libelle + car(10))
    J("etape", libelle)
  finsi
retourner

fonction COMPILER(entree, opts)
  locale t0 = systeme.horloge()
  ETAPE(0.02, "Analyse du projet")
  locale dossier, principal
  si fichier.estdossier(entree)
    dossier = fichier.absolu(entree)
    principal = "principal.prg"
    si non fichier.estfichier(CH(dossier, principal))
      ECHEC("pas de principal.prg dans " + dossier)
    finsi
  sinonsi fichier.estfichier(entree)
    dossier = fichier.dossier(fichier.absolu(entree))
    principal = fichier.nom(entree)
  sinon
    ECHEC("introuvable : " + entree)
  finsi
  locale nomProjet = opts.nom
  si nomProjet = ""
    nomProjet = fichier.nom(dossier)
    si nomProjet = "" ou nomProjet = "."
      nomProjet = "programme"
    finsi
  finsi
  locale sortie = opts.sortie
  locale exclure = ""
  si sortie = ""
    sortie = CH(dossier, "clxe")
    exclure = "clxe"
  finsi
  si exclure = "" et commencepar(fichier.absolu(sortie), dossier + SEP())
    exclure = remplacertexte(souschaine(fichier.absolu(sortie), longueur(dossier) + 2), "\\", "/")
  finsi
  && analyse de tous les fichiers
  locale fichiers = {principal}
  pour chaque f dans FICHIERS_PROJET(dossier, principal, exclure)
    inserer f dans fichiers
  suivant
  locale prog = {procs = {}}
  locale vus = {}
  locale uis = {}
  locale texte, p
  pour chaque rel dans fichiers
    texte = fichier.lire(CH(dossier, rel))
    TRACE(opts, "analyse : " + rel)
    p = ANALYSER(texte, rel)
    inserer p.ui dans uis
    si rel = principal
      prog.main = p.main
    sinonsi #p.main.corps > 0
      ERREUR_SYNTAXE(rel, p.main.corps[1].l, "instruction hors procédure : seul le fichier principal peut contenir des instructions en tête")
    finsi
    pour chaque pr dans p.procs
      locale old = vus[pr.nom]
      si old <> nul et old.source <> pr.source
        ERREUR_SYNTAXE(pr.source, pr.ligne, "procédure " + pr.nom + " définie deux fois (" + old.source + ":" + chaine(old.ligne) + ")")
      finsi
      si old <> nul
        && même fichier : la dernière définition l'emporte (comme le runtime)
        pour i = 1 a #prog.procs
          si prog.procs[i].nom = pr.nom
            retirer de prog.procs position i
            sortir
          finsi
        suivant
      finsi
      vus[pr.nom] = pr
      inserer pr dans prog.procs
    suivant
  suivant
  && type d'application
  locale genre = opts.type
  locale ui = faux
  pour chaque u dans uis
    ui = ui ou u
  suivant
  si genre = ""
    genre = sisinon(ui, "graphique", "console")
  finsi
  si ui et (genre = "console" ou genre = "service") et non opts.avecinterface
    ECHEC("le projet utilise le paquet « interface » : utilisez --type=graphique (ou --avec-interface)")
  finsi
  si genre = "bibliotheque-lexis"
    retourner BIBLIOTHEQUE_LEXIS(dossier, principal, fichiers, nomProjet, sortie, opts, t0)
  finsi
  locale variante = sisinon(ui ou genre = "graphique" ou opts.avecinterface, "graphique", "console")
  && traduction en C
  ETAPE(0.08, "Traduction en C")
  locale options = {type = genre, principal = principal, profondeur = opts.profondeur, graphique = variante = "graphique", ;
                    nom = nomProjet}
  locale c = GENERER_C(prog, options)
  locale nproc = #prog.procs
  fichier.creerdossier(sortie)
  locale travail = CH(sortie, ".travail")
  fichier.creerdossier(travail)
  locale cfich = CH(travail, C_IDENT(nomProjet) + ".c")
  fichier.ecrire(cfich, c)
  MSG("clxe : " + chaine(#fichiers) + " fichier(s), " + chaine(nproc) + " procédure(s) → " + chaine(binaire.longueur(c)) + " octets de C (" + genre + ")")
  si opts.seulementc
    locale dc = CH(sortie, fichier.nom(cfich))
    fichier.copier(cfich, dc)
    fichier.copier(CH(DOSSIER_INCLUDE(), "lexisrt.h"), CH(sortie, "lexisrt.h"))
    MSG("clxe : " + dc)
    retourner 0
  finsi
  && compilation par Zig, cible par cible
  locale app = nul
  si genre = "graphique"
    app = PARAMETRES_APP(dossier, nomProjet, opts)
  finsi
  locale zig = TROUVER_ZIG(opts)
  PREPARER_ZIG_LIB(zig)
  TRACE(opts, "zig : " + zig)
  locale produit = ""
  locale k = 0
  pour chaque nc dans opts.cibles
    ETAPE(0.12 + 0.8 * k / #opts.cibles, "Compilation pour " + nc)
    produit = CONSTRUIRE(CIBLE(nc), zig, cfich, nomProjet, genre, variante, sortie, dossier, exclure, opts, app)
    si opts.archive
      ARCHIVER(CIBLE(nc), sortie, nomProjet + "-" + nc)
    finsi
    k = k + 1
  suivant
  locale fin = "terminé en " + chaine(arrondi(systeme.horloge() - t0, 1)) + " s"
  si JOURNAL_ACTIF
    es.erreur:ecrire("P" + car(9) + "1" + car(9) + "Génération terminée" + car(10))
    J("final", "Génération terminée en " + chaine(arrondi(systeme.horloge() - t0, 1)) + " s : " + sortie)
  sinon
    MSG("clxe : " + fin)
  finsi
  si opts.executer
    si opts.cibles[#opts.cibles] <> CIBLE_HOTE() ou genre = "bibliotheque"
      ECHEC("--executer : seul un exécutable de la cible de l'hôte peut être lancé")
    finsi
    locale cmd = {produit}
    pour chaque a dans opts.args_exec
      inserer a dans cmd
    suivant
    es.sortie:vider()
    retourner systeme.executer(COMMANDE(cmd))
  finsi
retourner 0

&& Compile et lie pour une cible ; renvoie le chemin du programme produit
fonction CONSTRUIRE(cible, zig, cfich, nomProjet, genre, variante, sortie, dossier, exclure, opts, app)
  locale rt = DOSSIER_RUNTIME(cible, variante)
  locale dist = CH(sortie, nomProjet + "-" + cible.nom)
  && produits d'une compilation précédente retirés (sauf bibliothèques et polices, longues à copier)
  si fichier.estdossier(dist)
    pour chaque e dans fichier.liste(dist)
      locale n = remplacertexte(remplacertexte(e, "/", ""), "\\", "")
      si n <> cible.libos et n <> "ttf" et n <> "ttf.7z"
        fichier.supprimer(CH(dist, n))
      finsi
    suivant
  finsi
  fichier.creerdossier(dist)
  locale nomSortie
  si genre = "bibliotheque"
    nomSortie = cible.pre + nomProjet + cible.ext
  sinon
    nomSortie = nomProjet + cible.exe
  finsi
  && application graphique macOS : paquet <Nom>.app (exécutable et runtime dans
  && Contents/MacOS, données, icône et bibliothèques dans Contents/Resources)
  locale paquetMac = genre = "graphique" et cible.os = "macos"
  locale dexe = dist
  locale base = dist
  locale bundle = ""
  si paquetMac
    bundle = CH(dist, app.paquet + ".app")
    si fichier.existe(bundle)
      fichier.supprimer(bundle)
    finsi
    dexe = CH(CH(bundle, "Contents"), "MacOS")
    base = CH(CH(bundle, "Contents"), "Resources")
    fichier.creerdossier(dexe)
    fichier.creerdossier(base)
  finsi
  locale sortieF = CH(dexe, nomSortie)
  locale cmd = {zig, "cc", "-target", cible.triple, opts.optim, "-std=gnu11", "-fno-strict-aliasing", ;
                "-fwrapv", "-w", "-I" + DOSSIER_INCLUDE(), cfich, "-o", sortieF, "-L" + rt}
  locale nomrt = NOM_RUNTIME(cible, variante)
  si cible.os = "windows"
    inserer CH(rt, remplacertexte(nomrt, ".dll", ".lib")) dans cmd
  sinon
    inserer "-l" + sisinon(variante = "graphique", "lexisrt-gui", "lexisrt") dans cmd
  finsi
  si cible.os = "linux"
    inserer "-Wl,-rpath,$ORIGIN" dans cmd
    inserer "-lm" dans cmd
    inserer "-ldl" dans cmd
    inserer "-pthread" dans cmd
  sinonsi cible.os = "macos"
    si paquetMac
      && paquet .app : runtime dans Contents/Resources
      inserer "-Wl,-rpath,@executable_path/../Resources" dans cmd
    finsi
    inserer sisinon(genre = "bibliotheque", "-Wl,-rpath,@loader_path", "-Wl,-rpath,@executable_path") dans cmd
  finsi
  si genre = "bibliotheque"
    inserer "-shared" dans cmd
    si cible.os = "linux"
      inserer "-fPIC" dans cmd
      inserer "-Wl,-soname," + nomSortie dans cmd
    sinonsi cible.os = "macos"
      inserer "-Wl,-install_name,@rpath/" + nomSortie dans cmd
    finsi
  sinonsi genre = "graphique" et cible.os = "windows"
    inserer "-Wl,--subsystem,windows" dans cmd
    && icône et informations de version : ressource Windows compilée par Zig
    inserer RESSOURCE_WINDOWS(cfich, cible, nomSortie, app) dans cmd
  finsi
  si opts.optim <> "-O0"
    inserer "-s" dans cmd
  finsi
  locale ligne = COMMANDE(cmd)
  TRACE(opts, ligne)
  si JOURNAL_ACTIF
    J("commande", ligne)
  finsi
  MSG("clxe : " + cible.nom + " - compilation C par Zig...")
  locale r = systeme.capturer(ligne)
  si r.code <> 0
    si JOURNAL_ACTIF
      J("erreur", r.sortie)
    sinon
      MSG(r.sortie)
    finsi
    ECHEC("la compilation pour " + cible.nom + " a échoué (code " + chaine(r.code) + ")")
  finsi
  si rogner(r.sortie) <> "" et opts.verbeux
    MSG(r.sortie)
  finsi
  && runtime partagé à côté de l'exécutable (dans Contents/Resources pour un paquet .app)
  locale drt = sisinon(paquetMac, base, dexe)
  fichier.copier(CH(rt, nomrt), CH(drt, nomrt))
  && runtime de l'autre variante laissé par une compilation précédente : retiré
  locale autre = NOM_RUNTIME(cible, sisinon(variante = "graphique", "console", "graphique"))
  si fichier.existe(CH(drt, autre))
    fichier.supprimer(CH(drt, autre))
  finsi
  && bibliothèques de wdlexis+ (DuckDB, SDL3, PDFium...) et polices
  locale libos = sisinon(opts.libos, DOSSIER_LIBOS(cible), "")
  si libos = ""
    && copie non demandée
  sinonsi libos <> nul
    locale arch = sisinon(contient(cible.nom, "arm64"), "arm64", "x64")
    si fichier.estdossier(CH(libos, arch))
      libos = CH(libos, arch)
    finsi
    si non fichier.existe(CH(base, cible.libos))
      fichier.copier(libos, CH(base, cible.libos))
    finsi
    si genre = "graphique"
      && polices : dossier ttf/ et archive ttf.7z (décompressée au premier lancement)
      pour chaque p dans POLICES()
        si non fichier.existe(CH(base, fichier.nom(p)))
          fichier.copier(p, CH(base, fichier.nom(p)))
        finsi
      suivant
    finsi
  sinon
    MSG("clxe : avertissement : bibliothèques " + cible.libos + "/ (DuckDB, SDL3...) introuvables ; " + "à placer à côté du programme s'il utilise la base, les fenêtres ou les PDF")
  finsi
  si genre = "bibliotheque"
    fichier.ecrire(CH(dist, nomProjet + ".h"), ENTETE_BIBLIOTHEQUE(nomProjet))
    fichier.copier(CH(DOSSIER_INCLUDE(), "lexisrt.h"), CH(dist, "lexisrt.h"))
  finsi
  si opts.garderc
    fichier.copier(cfich, CH(dist, fichier.nom(cfich)))
    fichier.copier(CH(DOSSIER_INCLUDE(), "lexisrt.h"), CH(dist, "lexisrt.h"))
  finsi
  && fichiers de données du projet (hors .prg), comme les applications générées
  si opts.donnees
    COPIER_DONNEES(dossier, base, exclure)
  finsi
  && application graphique : icône et intégration au système
  si paquetMac
    fichier.ecrire(CH(CH(bundle, "Contents"), "Info.plist"), INFO_PLIST(app, nomSortie))
    fichier.ecrire(CH(CH(bundle, "Contents"), "PkgInfo"), "APPL????")
    si app.icones <> nul
      fichier.ecrire(CH(base, app.nomfichier + ".icns"), app.icones.icns)
    finsi
    MSG("clxe : " + cible.nom + " → " + bundle + " (paquet macOS" + sisinon(app.icones <> nul, ", icône .icns", "") + ")")
  sinonsi genre = "service"
    FICHIERS_SERVICE(cible, dist, nomProjet, nomSortie)
  sinonsi genre = "graphique" et cible.os = "linux" et app.icones <> nul
    fichier.ecrire(CH(dist, app.nomfichier + ".png"), app.icones.png)
    fichier.ecrire(CH(dist, app.nomfichier + ".desktop"), BUREAU_LINUX(app, nomSortie))
    fichier.ecrire(CH(dist, "installer-raccourci.sh"), INSTALLER_LINUX(app))
    systeme.capturer("chmod +x " + Q(CH(dist, "installer-raccourci.sh")))
  finsi
  locale fini = cible.nom + " → " + sortieF + " (" + chaine(fichier.taille(sortieF)) + " octets)"
  si JOURNAL_ACTIF
    J("ok", fini)
  sinon
    MSG("clxe : " + fini)
  finsi
retourner sortieF

&& ------------------------------------------------------------------ bibliothèque Lexis+

&& lib/<nom>.lxb : arbres syntaxiques embrouillés des .prg du projet (format de wdlexis+),
&& produits par le runtime (paquet clxert) ; un seul fichier pour tous les systèmes.
fonction BIBLIOTHEQUE_LEXIS(dossier, principal, fichiers, nomProjet, sortie, opts, t0)
  locale rt = nul
  essayer
    rt = paquet("clxert")
  capturer e
    rt = nul
  finessayer
  si rt = nul
    ECHEC("bibliothèque Lexis+ : ce runtime n'a pas le paquet clxert (utilisez clxe compilé)")
  finsi
  ETAPE(0.5, "Bibliothèque Lexis+")
  locale octets = rt.bibliotheque(dossier, principal, nomProjet, fichiers)
  locale dl = CH(sortie, "lib")
  fichier.creerdossier(dl)
  locale f = CH(dl, nomProjet + ".lxb")
  fichier.ecrire(f, octets)
  && icône facultative de la bibliothèque : <nom>.png à côté du .lxb (comme wdlexis+)
  si fichier.estfichier(CH(dossier, nomProjet + ".png"))
    fichier.copier(CH(dossier, nomProjet + ".png"), CH(dl, nomProjet + ".png"))
  finsi
  locale fin = "lib/" + nomProjet + ".lxb : " + chaine(#fichiers) + " fichier(s), " + chaine(binaire.longueur(octets)) + " octets ; chargée par paquet(\"" + nomProjet + "\")"
  si JOURNAL_ACTIF
    J("ok", fin)
    es.erreur:ecrire("P" + car(9) + "1" + car(9) + "Génération terminée" + car(10))
    J("final", "Génération terminée (" + chaine(arrondi(systeme.horloge() - t0, 1)) + " s) : " + f)
  sinon
    MSG("clxe : " + fin)
    MSG("clxe : → " + f)
  finsi
retourner 0

&& ------------------------------------------------------------------ services

procedure ECRIRE_EXEC(f, texte)
  fichier.ecrire(f, texte)
  si systeme.plateforme() <> "windows"
    systeme.capturer("chmod +x " + Q(f))
  finsi
retourner

&& Fichiers d'installation d'un service (comme wdlexis+) : sc (Windows), launchd (macOS),
&& systemd (Linux)
procedure FICHIERS_SERVICE(cible, dist, nom, exe)
  locale n = car(10)
  si cible.os = "windows"
    locale rn = car(13) + n
    fichier.ecrire(CH(dist, "installer-service.cmd"), "@echo off" + rn + ;
      "rem Installe " + nom + " comme service Windows (à lancer en administrateur)." + rn + ;
      "sc create \"" + nom + "\" binPath= \"%~dp0" + exe + "\" start= auto DisplayName= \"" + nom + "\"" + rn + ;
      "sc start \"" + nom + "\"" + rn)
    fichier.ecrire(CH(dist, "desinstaller-service.cmd"), "@echo off" + rn + "sc stop \"" + nom + "\"" + rn + ;
      "sc delete \"" + nom + "\"" + rn)
  sinonsi cible.os = "macos"
    locale id = "wdlexis.service." + minuscule(nom)
    locale d = "/usr/local/" + nom
    fichier.ecrire(CH(dist, id + ".plist"), "<?xml version=\"1.0\" encoding=\"UTF-8\"?>" + n + ;
      "<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">" + n + ;
      "<plist version=\"1.0\">" + n + "<dict>" + n + "  <key>Label</key><string>" + id + "</string>" + n + ;
      "  <key>ProgramArguments</key><array><string>" + d + "/" + exe + "</string></array>" + n + ;
      "  <key>WorkingDirectory</key><string>" + d + "</string>" + n + ;
      "  <key>RunAtLoad</key><true/>" + n + "  <key>KeepAlive</key><true/>" + n + ;
      "  <key>StandardOutPath</key><string>" + d + "/" + nom + ".log</string>" + n + ;
      "  <key>StandardErrorPath</key><string>" + d + "/" + nom + ".log</string>" + n + "</dict>" + n + "</plist>" + n)
    ECRIRE_EXEC(CH(dist, "installer-service.sh"), "#!/bin/sh" + n + ;
      "# Installe " + nom + " comme service launchd (sudo ./installer-service.sh)." + n + "set -e" + n + ;
      "D=\"$(cd \"$(dirname \"$0\")\" && pwd)\"" + n + "mkdir -p " + d + n + "cp -R \"$D\"/. " + d + "/" + n + ;
      "cp \"$D/" + id + ".plist\" /Library/LaunchDaemons/" + n + ;
      "launchctl bootstrap system /Library/LaunchDaemons/" + id + ".plist" + n + ;
      "echo \"Service " + id + " installé.\"" + n)
    ECRIRE_EXEC(CH(dist, "desinstaller-service.sh"), "#!/bin/sh" + n + ;
      "launchctl bootout system /Library/LaunchDaemons/" + id + ".plist" + n + ;
      "rm -f /Library/LaunchDaemons/" + id + ".plist" + n + "rm -rf " + d + n)
  sinon
    locale d = "/opt/" + nom
    fichier.ecrire(CH(dist, nom + ".service"), "[Unit]" + n + "Description=" + nom + " (application Lexis+)" + n + ;
      "After=network.target" + n + n + "[Service]" + n + "Type=simple" + n + "ExecStart=" + d + "/" + exe + n + ;
      "WorkingDirectory=" + d + n + "Restart=on-failure" + n + n + "[Install]" + n + "WantedBy=multi-user.target" + n)
    ECRIRE_EXEC(CH(dist, "installer-service.sh"), "#!/bin/sh" + n + ;
      "# Installe " + nom + " comme service systemd (sudo ./installer-service.sh)." + n + "set -e" + n + ;
      "D=\"$(cd \"$(dirname \"$0\")\" && pwd)\"" + n + "mkdir -p " + d + n + "cp -R \"$D\"/. " + d + "/" + n + ;
      "cp \"$D/" + nom + ".service\" /etc/systemd/system/" + n + "systemctl daemon-reload" + n + ;
      "systemctl enable --now " + nom + ".service" + n + "echo \"Service " + nom + " installé.\"" + n)
    ECRIRE_EXEC(CH(dist, "desinstaller-service.sh"), "#!/bin/sh" + n + ;
      "systemctl disable --now " + nom + ".service" + n + "rm -f /etc/systemd/system/" + nom + ".service" + n + ;
      "systemctl daemon-reload" + n + "rm -rf " + d + n)
  finsi
  MSG("clxe : fichiers d'installation du service")
retourner

&& ------------------------------------------------------------------ archives

&& Archive du dossier produit : .zip pour Windows et macOS (paquets .app), .tgz pour Linux
procedure ARCHIVER(cible, sortie, nomDossier)
  locale zip = cible.os <> "linux"
  locale arc = CH(sortie, nomDossier + sisinon(zip, ".zip", ".tgz"))
  si fichier.existe(arc)
    fichier.supprimer(arc)
  finsi
  locale cmd
  si non zip
    cmd = "tar -czf " + Q(arc) + " -C " + Q(sortie) + " " + Q(nomDossier)
  sinonsi systeme.plateforme() = "windows"
    cmd = "tar -a -c -f " + Q(arc) + " -C " + Q(sortie) + " " + Q(nomDossier)
  sinonsi systeme.capturer("zip -v").code = 0
    cmd = "cd " + Q(sortie) + " && zip -qry " + Q(fichier.nom(arc)) + " " + Q(nomDossier)
  sinon
    && sans zip : bsdtar (macOS) sait écrire les .zip
    cmd = "tar -a -c -f " + Q(arc) + " -C " + Q(sortie) + " " + Q(nomDossier)
  finsi
  si JOURNAL_ACTIF
    J("commande", cmd)
  finsi
  locale r = systeme.capturer(cmd)
  si r.code <> 0 ou non fichier.existe(arc)
    MSG(r.sortie)
    ECHEC("archive " + arc + " impossible (code " + chaine(r.code) + ")")
  finsi
  MSG("clxe : archive " + arc + " (" + chaine(fichier.taille(arc)) + " octets)")
retourner

&& ------------------------------------------------------------------ applications graphiques

fonction XML(s)
retourner remplacertexte(remplacertexte(remplacertexte(s, "&", "&amp;"), "<", "&lt;"), ">", "&gt;")

&& Lit .wdlexis/application.ini (paramètres de génération de wdlexis+) : clef=valeur
fonction LIRE_INI(dossier)
  locale t = {}
  locale f = CH(CH(dossier, ".wdlexis"), "application.ini")
  si non fichier.estfichier(f)
    retourner t
  finsi
  pour chaque l dans decouper(fichier.lire(f), "\n")
    l = rogner(l)
    locale p = position("=", l)
    si p > 1 et non commencepar(l, "#")
      t[majuscule(rogner(gauche(l, p - 1)))] = rogner(souschaine(l, p + 1))
    finsi
  suivant
retourner t

&& Paramètres d'une application graphique : options de clxe, sinon .wdlexis/application.ini
&& (icone, cadrage, nom, documents), sinon une image icone.png / icon.png / <projet>.png
fonction PARAMETRES_APP(dossier, nomProjet, opts)
  locale ini = LIRE_INI(dossier)
  locale app = {nomfichier = nomProjet, nom = nomProjet, icone = "", cadrage = "", ;
                identifiant = "", version = "1.0", documents = {}, icones = nul}
  si ini.nom <> nul et ini.nom <> ""
    app.nom = ini.nom
  finsi
  si opts.nomapp <> ""
    app.nom = opts.nomapp
  finsi
  locale ic = opts.icone
  si ic = "" et ini.icone <> nul
    ic = ini.icone
  finsi
  si ic = ""
    pour chaque c dans {"icone.png", "icône.png", "icon.png", nomProjet + ".png"}
      si ic = "" et fichier.estfichier(CH(dossier, c))
        ic = c
      finsi
    suivant
  finsi
  si ic <> "" et non fichier.estfichier(ic)
    ic = CH(dossier, ic)
  finsi
  app.icone = ic
  app.cadrage = sisinon(opts.cadrage <> "", opts.cadrage, sisinon(ini.cadrage <> nul, ini.cadrage, ""))
  si ini.documents <> nul
    pour chaque d dans decouper(ini.documents, ",")
      d = minuscule(rogner(remplacertexte(d, ".", "")))
      si d <> "" et non contient(app.documents, d)
        inserer d dans app.documents
      finsi
    suivant
  finsi
  app.identifiant = opts.identifiant
  si app.identifiant = ""
    app.identifiant = "wdlexis.app." + remplacertexte(minuscule(C_IDENT(nomProjet)), "_", "-")
  finsi
  si opts.versionapp <> ""
    app.version = opts.versionapp
  finsi
  && nom du paquet macOS : le nom affiché, sans / ni :
  app.paquet = rogner(remplacertexte(remplacertexte(app.nom, "/", "-"), ":", "-"))
  si app.paquet = ""
    app.paquet = nomProjet
  finsi
  si app.icone <> ""
    si non fichier.estfichier(app.icone)
      ECHEC("image de l'icône introuvable : " + app.icone)
    finsi
    essayer
      app.icones = paquet("clxeimages").icones(app.icone, app.cadrage)
      MSG("clxe : icône " + fichier.nom(app.icone) + " (" + chaine(app.icones.largeur) + " x " + chaine(app.icones.hauteur) + ")")
    capturer e
      MSG("clxe : avertissement : icône ignorée (" + texte(e) + ")")
      app.icones = nul
    finessayer
  finsi
retourner app

fonction INFO_PLIST(app, exe)
  locale nom = XML(app.nom)
  locale r = {}
  inserer "<?xml version=\"1.0\" encoding=\"UTF-8\"?>" dans r
  inserer "<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">" dans r
  inserer "<plist version=\"1.0\">" dans r
  inserer "<dict>" dans r
  inserer "  <key>CFBundleName</key><string>" + nom + "</string>" dans r
  inserer "  <key>CFBundleDisplayName</key><string>" + nom + "</string>" dans r
  inserer "  <key>CFBundleExecutable</key><string>" + XML(exe) + "</string>" dans r
  inserer "  <key>CFBundleIdentifier</key><string>" + XML(app.identifiant) + "</string>" dans r
  inserer "  <key>CFBundlePackageType</key><string>APPL</string>" dans r
  inserer "  <key>CFBundleShortVersionString</key><string>" + XML(app.version) + "</string>" dans r
  inserer "  <key>CFBundleVersion</key><string>1</string>" dans r
  inserer "  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>" dans r
  inserer "  <key>CFBundleDevelopmentRegion</key><string>fr</string>" dans r
  si app.icones <> nul
    inserer "  <key>CFBundleIconFile</key><string>" + XML(app.nomfichier) + ".icns</string>" dans r
  finsi
  inserer "  <key>LSMinimumSystemVersion</key><string>11.0</string>" dans r
  inserer "  <key>NSHighResolutionCapable</key><true/>" dans r
  si #app.documents > 0
    inserer "  <key>CFBundleDocumentTypes</key>" dans r
    inserer "  <array>" dans r
    pour chaque d dans app.documents
      inserer "    <dict>" dans r
      inserer "      <key>CFBundleTypeName</key><string>" + nom + " (." + XML(d) + ")</string>" dans r
      inserer "      <key>CFBundleTypeRole</key><string>Editor</string>" dans r
      inserer "      <key>LSHandlerRank</key><string>Owner</string>" dans r
      inserer "      <key>CFBundleTypeExtensions</key><array><string>" + XML(d) + "</string></array>" dans r
      inserer "    </dict>" dans r
    suivant
    inserer "  </array>" dans r
  finsi
  && macOS 15 et suivants : réseau local, caméra et microphone demandent une justification
  inserer "  <key>NSLocalNetworkUsageDescription</key><string>" + nom + " se connecte à des serveurs de votre réseau local (bases de données, services).</string>" dans r
  inserer "  <key>NSCameraUsageDescription</key><string>" + nom + " utilise la caméra (vision, suivi des mains, gestes).</string>" dans r
  inserer "  <key>NSMicrophoneUsageDescription</key><string>" + nom + " utilise le microphone (enregistrement et reconnaissance audio).</string>" dans r
  inserer "</dict>" dans r
  inserer "</plist>" dans r
retourner joindre(r, "\n") + "\n"

&& Ressource Windows (icône, version) : fichier .rc compilé par Zig avec le programme
fonction RESSOURCE_WINDOWS(cfich, cible, exe, app)
  locale d = CH(fichier.dossier(cfich), "res-" + cible.nom)
  fichier.creerdossier(d)
  locale v = decouper(app.version + ".0.0.0", ".")
  locale nums = {}
  pour i = 1 a 4
    inserer chaine(entier(valeur(v[i]) ou 0)) dans nums
  suivant
  locale rc = {}
  si app.icones <> nul
    fichier.ecrire(CH(d, "app.ico"), app.icones.ico)
    inserer "1 ICON \"app.ico\"" dans rc
  finsi
  locale chainec = remplacertexte(app.nom, '"', "'")
  inserer "1 VERSIONINFO" dans rc
  inserer "FILEVERSION " + joindre(nums, ",") dans rc
  inserer "PRODUCTVERSION " + joindre(nums, ",") dans rc
  inserer "BEGIN" dans rc
  inserer "  BLOCK \"StringFileInfo\"" dans rc
  inserer "  BEGIN" dans rc
  inserer "    BLOCK \"040C04B0\"" dans rc
  inserer "    BEGIN" dans rc
  inserer "      VALUE \"FileDescription\", \"" + chainec + "\"" dans rc
  inserer "      VALUE \"ProductName\", \"" + chainec + "\"" dans rc
  inserer "      VALUE \"FileVersion\", \"" + app.version + "\"" dans rc
  inserer "      VALUE \"ProductVersion\", \"" + app.version + "\"" dans rc
  inserer "      VALUE \"OriginalFilename\", \"" + exe + "\"" dans rc
  inserer "    END" dans rc
  inserer "  END" dans rc
  inserer "  BLOCK \"VarFileInfo\"" dans rc
  inserer "  BEGIN" dans rc
  inserer "    VALUE \"Translation\", 0x040C, 1200" dans rc
  inserer "  END" dans rc
  inserer "END" dans rc
  locale f = CH(d, "app.rc")
  fichier.ecrire(f, joindre(rc, "\r\n") + "\r\n")
retourner f

&& Raccourci Linux (.desktop) : @DOSSIER@ est remplacé par installer-raccourci.sh
fonction BUREAU_LINUX(app, exe)
  locale r = {"[Desktop Entry]", "Type=Application", "Name=" + app.nom, ;
              "Exec=\"@DOSSIER@/" + exe + "\" %F", "Path=@DOSSIER@", ;
              "Icon=@DOSSIER@/" + app.nomfichier + ".png", "Terminal=false", "Categories=Utility;"}
retourner joindre(r, "\n") + "\n"

fonction INSTALLER_LINUX(app)
  locale n = app.nomfichier
  locale r = {"#!/bin/sh", ;
              "# Installe le raccourci de " + app.nom + " dans le menu des applications (utilisateur courant)", ;
              "D=$(cd \"$(dirname \"$0\")\" && pwd)", ;
              "mkdir -p \"$HOME/.local/share/applications\"", ;
              "sed \"s|@DOSSIER@|$D|g\" \"$D/" + n + ".desktop\" > \"$HOME/.local/share/applications/" + n + ".desktop\"", ;
              "echo \"raccourci installé : $HOME/.local/share/applications/" + n + ".desktop\""}
retourner joindre(r, "\n") + "\n"

&& Polices de wdlexis+ pour les applications graphiques : dossier ttf/ et archive ttf.7z,
&& à côté de clxe (outils/preparer) ou dans $WDLEXIS
fonction POLICES()
  locale r = {}
  locale cands = {DOSSIER_CLXE()}
  locale e = systeme.env("WDLEXIS")
  si e <> nul et e <> ""
    inserer e dans cands
  finsi
  pour chaque n dans {"ttf", "ttf.7z"}
    locale trouve = faux
    pour chaque c dans cands
      si non trouve et fichier.existe(CH(c, n))
        inserer CH(c, n) dans r
        trouve = vrai
      finsi
    suivant
  suivant
retourner r

procedure COPIER_DONNEES(dossier, dist, exclure)
  pour chaque f dans fichier.liste(dossier, vrai)
    locale rel = remplacertexte(f, "\\", "/")
    locale ok = non finitpar(rel, "/") et non finitpar(minuscule(rel), ".prg")
    ok = ok et non commencepar(rel, ".") et non contient(rel, "/.")
    si exclure <> "" et commencepar(rel, exclure + "/")
      ok = faux
    finsi
    si commencepar(rel, "distribution/")
      ok = faux
    finsi
    si ok
      locale d = CH(dist, rel)
      fichier.creerdossier(fichier.dossier(d))
      fichier.copier(CH(dossier, rel), d)
    finsi
  suivant
retourner

fonction ENTETE_BIBLIOTHEQUE(nom)
  locale g = majuscule(C_IDENT(nom))
  locale r = {}
  inserer "/* " + nom + ".h - bibliothèque compilée par clxe (programme Lexis+)." dans r
  inserer "" dans r
  inserer "   API JSON, compatible avec les bibliothèques générées par wdlexis+ :" dans r
  inserer "     wdlexis_initialiser();                       facultatif (0 = succès)" dans r
  inserer "     char *r = wdlexis_appeler(\"CARRE\", \"[12]\");  r = \"144\" (NULL en cas d'erreur)" dans r
  inserer "     wdlexis_liberer(r);" dans r
  inserer "     wdlexis_derniere_erreur();                   message de la dernière erreur" dans r
  inserer "     wdlexis_terminer();" dans r
  inserer "" dans r
  inserer "   Appel direct (sans JSON) avec les valeurs de lexisrt.h : chaque procédure NOM est" dans r
  inserer "   exportée sous le nom lx_nom(lx_v *ret, int argc, lx_v *argv) (0 = succès)." dans r
  inserer "*/" dans r
  inserer "#ifndef " + g + "_H" dans r
  inserer "#define " + g + "_H" dans r
  inserer "#ifdef __cplusplus" dans r
  inserer "extern \"C\" {" dans r
  inserer "#endif" dans r
  inserer "#if defined(_WIN32)" dans r
  inserer "#  define WDLEXIS_IMPORT __declspec(dllimport)" dans r
  inserer "#else" dans r
  inserer "#  define WDLEXIS_IMPORT" dans r
  inserer "#endif" dans r
  inserer "WDLEXIS_IMPORT int wdlexis_initialiser(void);" dans r
  inserer "WDLEXIS_IMPORT char *wdlexis_appeler(const char *procedure, const char *arguments_json);" dans r
  inserer "WDLEXIS_IMPORT void wdlexis_liberer(char *resultat);" dans r
  inserer "WDLEXIS_IMPORT const char *wdlexis_derniere_erreur(void);" dans r
  inserer "WDLEXIS_IMPORT void wdlexis_terminer(void);" dans r
  inserer "WDLEXIS_IMPORT const char *wdlexis_version(void);" dans r
  inserer "#ifdef __cplusplus" dans r
  inserer "}" dans r
  inserer "#endif" dans r
  inserer "#endif" dans r
retourner joindre(r, "\n") + "\n"
