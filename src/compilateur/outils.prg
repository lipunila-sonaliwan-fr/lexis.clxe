&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& outils.prg - clxe : outils communs (noms Lexis+, tampons de texte, chaînes C)

&& ------------------------------------------------------------------ lettres accentuées
&& Lettre de base (majuscule sans accent) des lettres latines accentuées, comme
&& lettreDeBase de lexis/core.nim : « É » → « E », « Œ » → « OE ».

procedure INIT_LETTRES()
  globale LETTRES_BASE = {}
  locale plages = {
    {"A", {0xC0, 0xC1, 0xC2, 0xC3, 0xC4, 0xC5, 0x100, 0x102, 0x104, 0x1CD, 0x226}},
    {"AE", {0xC6}},
    {"C", {0xC7, 0x106, 0x108, 0x10A, 0x10C}},
    {"D", {0xD0, 0x10E, 0x110}},
    {"E", {0xC8, 0xC9, 0xCA, 0xCB, 0x112, 0x114, 0x116, 0x118, 0x11A, 0x1EBC}},
    {"G", {0x11C, 0x11E, 0x120, 0x122}},
    {"H", {0x124, 0x126}},
    {"I", {0xCC, 0xCD, 0xCE, 0xCF, 0x128, 0x12A, 0x12C, 0x12E, 0x130}},
    {"J", {0x134}},
    {"K", {0x136}},
    {"L", {0x139, 0x13B, 0x13D, 0x13F, 0x141}},
    {"N", {0xD1, 0x143, 0x145, 0x147}},
    {"O", {0xD2, 0xD3, 0xD4, 0xD5, 0xD6, 0xD8, 0x14C, 0x14E, 0x150}},
    {"OE", {0x152}},
    {"R", {0x154, 0x156, 0x158}},
    {"S", {0x15A, 0x15C, 0x15E, 0x160, 0x218}},
    {"T", {0x162, 0x164, 0x166, 0x21A}},
    {"U", {0xD9, 0xDA, 0xDB, 0xDC, 0x168, 0x16A, 0x16C, 0x16E, 0x170, 0x172}},
    {"W", {0x174}},
    {"Y", {0xDD, 0x176, 0x178}},
    {"Z", {0x179, 0x17B, 0x17D}},
    {"SS", {0x1E9E}}}
  pour chaque p dans plages
    pour chaque c dans p[2]
      LETTRES_BASE[car(c)] = p[1]
    suivant
  suivant
retourner

fonction ASCII(s)
retourner binaire.longueur(s) = longueur(s)

&& Clef d'un identifiant (majuscules sans accents), comme cle() de lexis/core.nim.
fonction CLE(nom)
  si ASCII(nom)
    retourner majuscule(nom)
  finsi
  locale r = {}
  pour chaque c dans caracteres(majuscule(nom))
    locale b = LETTRES_BASE[c]
    si b <> nul
      inserer b dans r
    sinonsi c = "ß"
      inserer "SS" dans r
    sinon
      inserer c dans r
    finsi
  suivant
retourner joindre(r, "")

&& Forme d'un mot pour reconnaître les mots-clés (sans accents, casse conservée),
&& comme motCle() de lexis/core.nim.
fonction MOTCLE(s)
  si ASCII(s)
    si s = "jusqu'a"
      retourner "jusqua"
    finsi
    retourner s
  finsi
  locale r = {}
  pour chaque c dans caracteres(s)
    locale u = majuscule(c)
    locale b = LETTRES_BASE[u]
    si b = nul
      si c = "ß"
        inserer "ss" dans r
      sinon
        inserer c dans r
      finsi
    sinonsi u = c
      inserer b dans r
    sinon
      inserer minuscule(b) dans r
    finsi
  suivant
  locale t = remplacertexte(joindre(r, ""), car(0x2019), "'")
  si t = "jusqu'a"
    t = "jusqua"
  finsi
retourner t

&& ------------------------------------------------------------------ chaînes C

&& Littéral C d'une chaîne d'octets (échappements octaux : sûrs dans tous les cas).
fonction C_CHAINE(s)
  locale r = {}
  inserer '"' dans r
  pour chaque o dans binaire.octets(s)
    si o = 34
      inserer "\\\"" dans r
    sinonsi o = 92
      inserer "\\\\" dans r
    sinonsi o = 63
      inserer "\\077" dans r          && ? (trigraphes)
    sinonsi o >= 32 et o < 127
      inserer car(o) dans r
    sinon
      inserer "\\" + OCTAL3(o) dans r
    finsi
  suivant
  inserer '"' dans r
retourner joindre(r, "")

fonction OCTAL3(o)
  locale a = entier(o / 64)
  locale b = entier((o % 64) / 8)
  locale c = o % 8
retourner chaine(a) + chaine(b) + chaine(c)

&& Commentaire C sûr (pas de fin de commentaire, une seule ligne).
fonction C_COMMENTAIRE(s)
  locale t = remplacertexte(remplacertexte(s, "*/", "* /"), "\n", " ")
retourner remplacertexte(t, "\r", " ")

&& Identifiant C à partir d'un nom Lexis+ (lettres ASCII, chiffres, _ ; le reste en hexadécimal).
fonction C_IDENT(nom)
  locale r = {}
  pour chaque o dans binaire.octets(nom)
    si (o >= 48 et o <= 57) ou (o >= 65 et o <= 90) ou (o >= 97 et o <= 122) ou o = 95
      inserer car(o) dans r
    sinon
      inserer "_" + binaire.hex(car(o)) dans r
    finsi
  suivant
retourner joindre(r, "")

&& ------------------------------------------------------------------ divers

fonction ENTIER_TEXTE(n)
  && texte d'un entier 64 bits pour le C
  si n = -9223372036854775807 - 1
    retourner "(-9223372036854775807LL - 1)"
  finsi
retourner chaine(n) + "LL"

fonction ECHEC(msg)
  erreur msg
retourner nul
