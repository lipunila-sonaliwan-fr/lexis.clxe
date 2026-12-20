# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   clxe - runtime partagé des programmes Lexis+ compilés (liblexisrt.so / .dylib / lexisrt.dll)
#
# Les programmes compilés par clxe sont du C (lexisrt.h) qui calcule lui-même les entiers,
# les décimaux, les logiques, les comparaisons, les boucles et les appels entre procédures
# du programme. Tout le reste passe par cette bibliothèque, qui contient l'interpréteur
# Lexis+ et tous ses paquets : chaînes, tables, métatables, appels de paquets et de
# fonctions intégrées, zones de travail, SQL, erreurs, tâches, interface graphique...
#
# Les valeurs sont échangées sans conversion : la structure C lx_v de lexisrt.h a la même
# disposition mémoire que le type Value de Nim (lexis/core.nim). Le C copie et libère
# lui-même les valeurs simples ; pour les chaînes et les références (tables, procédures,
# objets), il appelle lxr_copier / lxr_detruire (comptage de références atomicArc).
#
# Convention : chaque fonction qui peut échouer renvoie 0 si tout va bien, 1 sinon ;
# l'erreur (une exception Nim) est gardée par fil d'exécution et consultée par
# lxr_err_genre, lxr_err_prendre, lxr_err_rapport. Le C la propage en renvoyant 1 à
# son tour jusqu'à un « essayer » ou jusqu'au programme principal.
#
# Deux variantes : -d:lxrGui (paquet interface, wdgui) ou sans interface graphique.

import std/[os, strutils, tables, json, locks, atomics, sets]
when defined(lxrGui):
  import wdgui
  import paquets/tous
else:
  import paquets/tous_sans_interface
import lexis/[api, zones]
when not defined(lxrGui):
  import ide/imagetools
import lexis/[astbin, embarque]
from lexis/parser import parseChunk
when defined(lxrGui):
  import ide/appicon
  import lexis/profiler
  import paquets/pkg_test
  import ide/[lspserver, formateur, lexislint, lexislang, langdocs]
  from ide/accents import formeAccentuee
from lexis/lexer import SyntaxError
from lexis/fonctions import toJsonNode, fromJsonNode

const LxrVersion* = "1.0.0"
const LxrAbi = 1'i32            # version de l'API C (vérifiée par lexisrt.h au démarrage)

type
  LxFrameInfo {.bycopy.} = object      # = lx_pinfo de lexisrt.h
    name, source: cstring
  LxFrame {.bycopy.} = object          # = lx_frame de lexisrt.h
    info: ptr LxFrameInfo
    line: cint
    prev: ptr LxFrame
  LxTopFn = proc (): ptr LxFrame {.cdecl, gcsafe.}
  LxCFn = proc (ret: ptr Value, argc: cint, argv: ptr UncheckedArray[Value]): cint {.cdecl, gcsafe.}

  # instantané des paires d'une table pour « pour chaque »
  Paires = ref object of LUser
    items: seq[(Value, Value)]
  # zone de travail tenue par le code compilé (parcourir, localiser, compter)
  ZoneTenue = ref object of LUser
    z: Zone

var
  gL: Interp                       # l'interpréteur du programme
  gTop: LxTopFn                    # pile des cadres du code compilé (fil courant)
  gNoms: seq[string]               # noms internés (majuscules), indexés à partir de 0
  gNomsV: seq[Value]               # les mêmes, en valeurs (clefs)
  gNomsLock: Lock
  gErr {.threadvar.}: ref CatchableError
  gErrC {.threadvar.}: cstring
  gInit: bool
  gExeDir: string
initLock(gNomsLock)

# ------------------------------------------------------------------ positions et erreurs

proc cPosition(): (string, int) =
  if gTop.isNil: return ("", 0)
  let f = gTop()
  if f.isNil or f.info.isNil: return ("", 0)
  ($f.info.source, int(f.line))

proc cTraceback(): string =
  if gTop.isNil or gTop().isNil: return ""
  result = "pile d'appels :"
  var f = gTop()
  var n = 0
  while not f.isNil:
    if not f.info.isNil:
      result.add "\n  " & $f.info.source & ":" & $f.line & " dans " & $f.info.name
    f = f.prev
    inc n
    if n > 30:
      result.add "\n  ..."
      break

var gStubs: HashSet[pointer]     # protos des procédures compilées (voir lxr_declarer)

proc cadreStub(): (bool, string, int) =
  ## Le cadre Lexis+ le plus récent est-il celui d'une procédure compilée ?
  let c = ctx()
  for i in countdown(c.frames.high, 0):
    let f = c.frames[i]
    if not f.proto.isNil:
      {.cast(gcsafe).}:
        return (cast[pointer](f.proto) in gStubs, f.proto.source, f.line)
  (false, "", 0)

proc positionner(e: ref CatchableError) =
  ## Erreur levée par le runtime pendant un appel du code compilé : sans position
  ## (aucun cadre Lexis+ interprété), ou avec celle du cadre d'appel d'une procédure
  ## compilée (appelée par le runtime), on prend celle de l'instruction compilée en cours.
  if e of LexisError:
    let le = (ref LexisError)(e)
    var remplacer = le.source.len == 0
    if not remplacer:
      let (stub, src, ligne) = cadreStub()
      remplacer = stub and src == le.source and ligne == le.line
      if remplacer:
        let p = le.source & ":" & $le.line & ": "
        if le.msg.startsWith(p): le.msg = le.msg[p.len .. ^1]
        le.source = ""
    if remplacer:
      let (s, l) = cPosition()
      if s.len > 0:
        le.source = s
        le.line = l
        le.msg = s & ":" & $l & ": " & le.msg
        le.traceback = cTraceback()

proc fixer(e: ref CatchableError) =
  positionner(e)
  gErr = e

template garde(body: untyped): cint =
  block:
    var rc: cint = 0
    try:
      body
    except CatchableError as e:
      fixer(e)
      rc = 1
    rc

proc relancer() {.noreturn.} =
  ## Remonte l'erreur du code compilé à travers le code Nim (appel par un paquet).
  var e = gErr
  gErr = nil
  if e.isNil: e = newException(LexisError, "erreur inconnue du code compilé")
  raise e

proc lxr_err_genre(): cint {.exportc, cdecl, dynlib.} =
  ## 0 : aucune ; 1 : erreur (interceptable) ; 2 : arrêt demandé ; 3 : systeme.quitter
  if gErr.isNil: 0
  elif gErr of LexisExit: 3
  elif gErr of LexisStop: 2
  else: 1

proc lxr_err_code(): cint {.exportc, cdecl, dynlib.} =
  if not gErr.isNil and gErr of LexisExit: cint((ref LexisExit)(gErr).code) else: 1

proc lxr_err_prendre(dst: ptr Value) {.exportc, cdecl, dynlib.} =
  ## « capturer e » : valeur de l'erreur (message sans position), l'erreur est effacée.
  let e = gErr
  gErr = nil
  if e.isNil:
    dst[] = nilV
    return
  if e of LexisError:
    let le = (ref LexisError)(e)
    gL.lastErrorTrace = le.msg & (if le.traceback.len > 0: "\n" & le.traceback else: "")
    dst[] = (if le.value.kind == vkNil: strV(le.msg) else: le.value)
  else:
    gL.lastErrorTrace = e.msg
    dst[] = strV(e.msg)

proc lxr_err_effacer() {.exportc, cdecl, dynlib.} =
  let e = gErr
  gErr = nil
  if not e.isNil:
    gL.lastErrorTrace = e.msg & (if e of LexisError and (ref LexisError)(e).traceback.len > 0:
                                   "\n" & (ref LexisError)(e).traceback else: "")

proc lxr_err_message(): cstring {.exportc, cdecl, dynlib.} =
  if not gErrC.isNil:
    deallocShared(gErrC)
    gErrC = nil
  if gErr.isNil: return ""
  var m = gErr.msg
  if gErr of LexisError and (ref LexisError)(gErr).traceback.len > 0:
    m.add "\n" & (ref LexisError)(gErr).traceback
  elif gErr of SyntaxError: discard
  elif not (gErr of LexisError): m = "erreur : " & m
  gErrC = cast[cstring](allocShared0(m.len + 1))
  if m.len > 0: copyMem(gErrC, unsafeAddr m[0], m.len)
  gErrC

proc lxr_lever(v: ptr Value): cint {.exportc, cdecl, dynlib.} =
  ## « erreur v » : chaîne (texte de v) ou table / objet tel quel.
  garde:
    let x = v[]
    raiseValue(if x.kind in {vkTable, vkUser}: x else: strV(gL.tostr(x)))

proc lxr_erreur(msg: cstring): cint {.exportc, cdecl, dynlib.} =
  garde: rtError($msg)

proc lxr_arret(): cint {.exportc, cdecl, dynlib.} =
  ## Arrêt demandé (fermeture de l'application, tâche fermée) : vérifié dans les boucles.
  if gL.stopRequested():
    gErr = newException(LexisStop, "exécution arrêtée")
    return 1
  0

# ------------------------------------------------------------------ valeurs

proc lxr_copier(d: ptr Value, s: ptr Value) {.exportc, cdecl, dynlib.} =
  ## Copie par une valeur intermédiaire : s peut appartenir à d (x = x.suivant).
  if d != s:
    var t = s[]
    d[] = move t

proc lxr_detruire(v: ptr Value) {.exportc, cdecl, dynlib.} =
  reset(v[])

proc lxr_chaine(d: ptr Value, s: cstring, n: int64) {.exportc, cdecl, dynlib.} =
  var r = newString(int(n))
  if n > 0: copyMem(addr r[0], s, int(n))
  d[] = strV(r)

proc lxr_taille_valeur(): cint {.exportc, cdecl, dynlib.} = cint(sizeof(Value))
proc lxr_abi(): cint {.exportc, cdecl, dynlib.} = LxrAbi
proc lxr_graphique(): cint {.exportc, cdecl, dynlib.} = (when defined(lxrGui): 1 else: 0)

proc lxr_intern(nom: cstring): cint {.exportc, cdecl, dynlib.} =
  ## Nom (déjà en majuscules sans accents) → numéro, pour les noms globaux, les
  ## procédures, les champs et les méthodes.
  withLock gNomsLock:
    let s = cle($nom)
    for i, x in gNoms:
      if x == s: return cint(i)
    gNoms.add s
    {.cast(gcsafe).}: gNomsV.add strV(s)
    result = cint(gNoms.high)

template nomN(id: cint): string = (block: {.cast(gcsafe).}: gNoms[int(id)])
template nomV(id: cint): Value = (block: {.cast(gcsafe).}: gNomsV[int(id)])

# ------------------------------------------------------------------ opérations

proc lxr_arith(op: cint, a, b, d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde: (let r = gL.arith(BinOp(op), a[], b[]); d[] = r)

proc lxr_egal(a, b: ptr Value, r: ptr cint): cint {.exportc, cdecl, dynlib.} =
  garde: r[] = cint(gL.equals(a[], b[]))

proc lxr_inferieur(a, b: ptr Value, ouEgal: cint, texte: cstring, r: ptr cint): cint {.exportc, cdecl, dynlib.} =
  garde: r[] = cint(gL.lessThan(a[], b[], ouEgal != 0, $texte))

proc lxr_inclus(a, b: ptr Value, r: ptr cint): cint {.exportc, cdecl, dynlib.} =
  garde: r[] = cint(gL.tostr(b[]).contains(gL.tostr(a[])))

proc lxr_negation(a, d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde:
    let v = a[]
    if v.kind in {vkTable, vkUser}:
      let h = gL.metaField(v, "__UNM")
      if h.kind == vkNil: rtError("négation impossible d'une table (__unm absente)")
      d[] = first(gL.call(h, @[v, v]))
    else:
      var ok: bool
      let x = toNumber(v, ok)
      if not ok:
        rtError("opération « - » : nombre attendu, " & typeName(v) &
                (if v.kind == vkStr: " \"" & v.s & "\"" else: "") & " reçu")
      d[] = (if x.kind == vkInt: intV(cast[int64](0'u64 - cast[uint64](x.i))) else: numV(-x.n))

proc lxr_longueur(a, d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde: (let r = gL.length(a[]); d[] = r)

proc lxr_texte(a, d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde: (let r = strV(gL.tostr(a[])); d[] = r)

proc lxr_nombre(a, d: ptr Value, quoi: cstring): cint {.exportc, cdecl, dynlib.} =
  ## Nombre d'une valeur (chaîne numérique, logique) ; erreur « opération « quoi » ».
  garde:
    var ok: bool
    let x = toNumber(a[], ok)
    if not ok:
      let v = a[]
      rtError("opération « " & $quoi & " » : nombre attendu, " & typeName(v) &
              (if v.kind == vkStr: " \"" & v.s & "\"" else: "") & " reçu")
    d[] = x

proc lxr_pour_nombre(a, d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  ## Variable de « pour » relue à chaque tour : elle doit rester un nombre.
  garde:
    var ok: bool
    let x = toNumber(a[], ok)
    if not ok: rtError("la variable de « pour » doit rester un nombre")
    d[] = x

proc lxr_afficher(n: cint, vals: ptr UncheckedArray[Value], ligne: cint): cint {.exportc, cdecl, dynlib.} =
  garde:
    var parts = newSeqOfCap[string](n)
    for i in 0 ..< int(n): parts.add gL.tostr(vals[i])
    gL.output(parts.join(" ") & (if ligne != 0: "\n" else: ""))

# ------------------------------------------------------------------ tables

proc lxr_table(d: ptr Value, narr: cint) {.exportc, cdecl, dynlib.} =
  d[] = tableV(newLTable(int(narr)))

proc lxr_table_clef(t, k, v: ptr Value): cint {.exportc, cdecl, dynlib.} =
  ## {[k] = v} et {nom = v} dans un constructeur de table.
  garde:
    if k[].kind == vkNil: rtError("clef de table nulle")
    try: t[].t.rawSet(k[], v[])
    except ValueError as ex: rtError(ex.msg)

proc lxr_table_nom(t: ptr Value, id: cint, v: ptr Value) {.exportc, cdecl, dynlib.} =
  ## {nom = v} dans un constructeur de table.
  t[].t.rawSet(nomV(id), v[])

proc lxr_nom_valeur(id: cint, d: ptr Value) {.exportc, cdecl, dynlib.} =
  ## Clef d'un nom interné (chaîne en majuscules sans accents).
  d[] = nomV(id)

proc lxr_table_pos(t: ptr Value, n: int64, v: ptr Value) {.exportc, cdecl, dynlib.} =
  ## {a, b, c} : élément positionnel (nul ignoré, la position avance quand même).
  if v[].kind != vkNil: t[].t.rawSet(intV(n), v[])

proc lxr_index(o, k, d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde: (let r = gL.index(o[], k[]); d[] = r)

proc lxr_index_nom(o: ptr Value, id: cint, d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde: (let r = gL.index(o[], nomV(id)); d[] = r)

proc lxr_index_ent(o: ptr Value, k: int64, d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde:
    let ov = o[]
    if ov.kind == vkTable and k >= 1 and k <= ov.t.arr.len and ov.t.arr[int(k) - 1].kind != vkNil:
      d[] = ov.t.arr[int(k) - 1]
    else:
      let r = gL.index(ov, intV(k))
      d[] = r

proc lxr_affecter_index(o, k, v: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde: gL.setIndex(o[], k[], v[])

proc lxr_affecter_nom(o: ptr Value, id: cint, v: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde: gL.setIndex(o[], nomV(id), v[])

proc lxr_paires(t, d: ptr Value, nb: ptr int64): cint {.exportc, cdecl, dynlib.} =
  ## « pour chaque » : instantané des paires (table) ; nb = -1 pour un itérateur
  ## (procédure ou objet appelé jusqu'à nul), 0 pour nul.
  garde:
    let v = t[]
    case v.kind
    of vkNil:
      nb[] = 0
      d[] = nilV
    of vkTable:
      let p = Paires(items: v.t.snapshotPairs, tname: "paires")
      nb[] = int64(p.items.len)
      d[] = userV(p)
    of vkFunc, vkUser:
      nb[] = -1
      d[] = v
    else: rtError("« pour chaque » : table attendue, " & typeName(v) & " reçu")

proc lxr_paire(p: ptr Value, i: int64, k, v: ptr Value) {.exportc, cdecl, dynlib.} =
  let pr = Paires(p[].u)
  let (a, b) = pr.items[int(i)]
  if not k.isNil: k[] = a
  v[] = b

proc lxr_iterer(f: ptr Value, a, b: ptr Value, fini: ptr cint): cint {.exportc, cdecl, dynlib.} =
  ## Un tour d'itérateur : fini = 1 quand il renvoie nul.
  garde:
    let r = gL.call(f[], @[])
    if first(r).kind == vkNil: fini[] = 1
    else:
      fini[] = 0
      a[] = r[0]
      if not b.isNil: b[] = (if r.len > 1: r[1] else: nilV)

proc lxr_inserer(v, t: ptr Value, mode: cint, x: ptr Value): cint {.exportc, cdecl, dynlib.} =
  ## inserer v dans t [position x (mode 1) | clef x (mode 2)]
  garde:
    let tv = t[]
    if tv.kind != vkTable: rtError("« inserer » : table attendue, " & typeName(tv) & " reçu")
    case mode
    of 1:
      var ok: bool
      var n = toNumber(x[], ok)
      if not ok: rtError("opération « position » : nombre attendu, " & typeName(x[]) & " reçu")
      let p = int(toInteger(n, ok))
      try: tv.t.insertAt(p, v[])
      except ValueError as e: rtError(e.msg)
    of 2: gL.setIndex(tv, x[], v[])
    else:
      if v[].kind != vkNil: tv.t.rawSet(intV(tv.t.rawLen + 1), v[])

proc lxr_retirer(t: ptr Value, mode: cint, x: ptr Value, d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  ## retirer [de] t [position x | clef x] [dans d]
  garde:
    let tv = t[]
    if tv.kind != vkTable: rtError("« retirer » : table attendue, " & typeName(tv) & " reçu")
    var r: Value
    case mode
    of 1:
      var ok: bool
      let n = toNumber(x[], ok)
      if not ok: rtError("opération « position » : nombre attendu, " & typeName(x[]) & " reçu")
      let p = int(toInteger(n, ok))
      try: r = tv.t.removeAt(p)
      except ValueError as e: rtError(e.msg)
    of 2:
      let k = x[]
      r = tv.t.rawGet(k)
      if k.kind != vkNil: tv.t.rawSet(k, nilV)
    else:
      try: r = tv.t.removeAt(tv.t.rawLen)
      except ValueError as e: rtError(e.msg)
    if not d.isNil: d[] = r

proc lxr_metatable(t, m: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde:
    let tv = t[]
    let mv = m[]
    if tv.kind != vkTable: rtError("fixermetatable : table attendue")
    if mv.kind == vkNil: tv.t.meta = nil
    elif mv.kind == vkTable: tv.t.meta = mv.t
    else: rtError("fixermetatable : la métatable doit être une table ou nul")

proc lxr_associer(t: ptr Value, id: cint, comme: ptr Value): cint {.exportc, cdecl, dynlib.} =
  ## t:procedure NOM [comme m]
  garde:
    let tv = t[]
    if tv.kind != vkTable: rtError("association de procédure : table attendue, " & typeName(tv) & " reçu")
    let p = gL.procs.getOrDefault(nomN(id), nilV)
    if p.kind == vkNil: rtError("procédure inconnue : " & nomN(id))
    tv.t.rawSet(comme[], p)

proc lxr_nouvelle_table(v: ptr Value): cint {.exportc, cdecl, dynlib.} =
  ## « nouvelle table x = v » : v doit être une table.
  garde:
    if v[].kind != vkTable: rtError("« nouvelle table » : la valeur initiale doit être une table")

# ------------------------------------------------------------------ noms, globales, appels

proc lxr_nom(id: cint, d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  ## Nom non local : champ de la zone courante, globale, procédure, paquet.
  garde: (let r = gL.lookupName(nomN(id)); d[] = r)

proc lxr_globale(id: cint, d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  ## Globale seule (lecture de SESSION.NOM sans zone ni procédure).
  garde:
    let n = nomN(id)
    d[] = (if n == "SESSION": tableV(gL.globals) else: gL.globals.rawGet(n))

proc lxr_affecter_globale(id: cint, v: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde:
    let n = nomN(id)
    if n == "SESSION": rtError("la table SESSION ne peut pas être remplacée")
    if gL.globalTypes.len > 0:
      let ty = gL.globalTypes.getOrDefault(n, TypeSpec(kind: tyAny))
      if ty.kind != tyAny and not typeMatches(v[], ty):
        typeError("la globale « " & n.toLowerAscii & " »", ty, v[])
    gL.globals.rawSet(n, v[])

proc lxr_declarer_globale(id: cint, genre: cint, nullable: cint, nomType: cstring, v: ptr Value): cint {.exportc, cdecl, dynlib.} =
  ## globale g [: type] [= v]  (genre -1 : sans type ; v nil : sans valeur)
  garde:
    let n = nomN(id)
    if genre >= 0:
      let ty = TypeSpec(kind: TypeKind(genre), nullable: nullable != 0, name: $nomType)
      gL.globalTypes[n] = ty
      if not v.isNil:
        if not typeMatches(v[], ty): typeError("la globale « " & n.toLowerAscii & " »", ty, v[])
        gL.globals.rawSet(n, v[])
    elif not v.isNil: gL.globals.rawSet(n, v[])

proc lxr_champ_alias(alias, champ: cint, d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  ## alias->champ ; m->nom : variable globale s'il n'y a pas de zone M.
  garde:
    let a = nomN(alias)
    let c = nomN(champ)
    if a == "M" and not gL.zoneState.zones.hasKey("M"):
      d[] = (if c == "SESSION": tableV(gL.globals) else: gL.globals.rawGet(c))
    else:
      try:
        let z = gL.zoneByAlias(a)
        let i = z.fieldIndex(c)
        if i < 0: rtError("champ inconnu " & a & "->" & c)
        d[] = gL.field(z, i)
      except ZoneError as e: rtError(e.msg)
      except DuckError as e: rtError("sql : " & e.msg)

proc lxr_refproc(id: cint, d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde: (let r = gL.procRef(nomN(id)); d[] = r)

proc toArgs(argc: cint, argv: ptr UncheckedArray[Value]): seq[Value] =
  result = newSeq[Value](int(argc))
  for i in 0 ..< int(argc): result[i] = argv[i]

var gStubFns: Table[pointer, LxCFn]   # proto d'une procédure compilée -> fonction C

proc appelerVal(f: Value, argc: cint, argv: ptr UncheckedArray[Value], d: ptr Value) =
  ## Appel d'une valeur depuis le code compilé. Procédure compilée : appel C direct (sans
  ## cadre de l'interpréteur) ; fonction native (intégrée, paquet) : appel direct ; sinon
  ## (procédure interprétée, table __call...) : par l'interpréteur.
  if f.kind == vkFunc:
    if not f.f.native:
      var fn: LxCFn = nil
      {.cast(gcsafe).}: fn = gStubFns.getOrDefault(cast[pointer](f.f.proto), nil)
      if not fn.isNil:
        var ret: Value
        if fn(addr ret, argc, argv) != 0: relancer()
        if not d.isNil: d[] = move ret
        return
    else:
      let r = f.f.nfn(gL, toArgs(argc, argv))
      if not d.isNil:
        let v = first(r)
        d[] = v
      return
  let r = gL.callValue(f, toArgs(argc, argv))
  if not d.isNil: d[] = r

proc lxr_appeler(f: ptr Value, argc: cint, argv: ptr UncheckedArray[Value], d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde:
    let fv = f[]
    appelerVal(fv, argc, argv, d)

proc resoudreNom(n: string): Value =
  ## Appel par nom : procédure, puis globale appelable, puis fonction intégrée.
  result = gL.procs.getOrDefault(n, nilV)
  if result.kind != vkNil: return
  let g = gL.globals.rawGet(n)
  if gL.callable(g): return g
  result = gL.builtins.rawGet(n)
  if result.kind == vkNil: rtError("procédure ou fonction inconnue : " & n.toLowerAscii)

proc lxr_appeler_nom(id: cint, argc: cint, argv: ptr UncheckedArray[Value], d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde:
    let f = resoudreNom(nomN(id))
    appelerVal(f, argc, argv, d)

proc lxr_appeler_locale(f: ptr Value, id: cint, argc: cint, argv: ptr UncheckedArray[Value], d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  ## Appel d'une variable locale : sa valeur si elle est appelable, sinon le nom.
  garde:
    let fv = f[]
    if gL.callable(fv): appelerVal(fv, argc, argv, d)
    else: appelerVal(resoudreNom(nomN(id)), argc, argv, d)

proc lxr_methode(o: ptr Value, id: cint, argc: cint, argv: ptr UncheckedArray[Value], d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde:
    let ov = o[]
    let m = gL.index(ov, nomV(id))
    if m.kind == vkNil: rtError("méthode inconnue : " & nomN(id).toLowerAscii)
    var args = newSeqOfCap[Value](int(argc) + 1)
    args.add ov
    for i in 0 ..< int(argc): args.add argv[i]
    let r = gL.callValue(m, args)
    if not d.isNil: d[] = r

proc lxr_appelable(f: ptr Value): cint {.exportc, cdecl, dynlib.} =
  cint(gL.callable(f[]))

# ------------------------------------------------------------------ types déclarés

proc lxr_type(v: ptr Value, genre, nullable: cint, nomType: cstring, quoi: cstring): cint {.exportc, cdecl, dynlib.} =
  ## Contrôle d'un type déclaré ; quoi : « « x » », « le paramètre « a » de f »...
  garde:
    let ty = TypeSpec(kind: TypeKind(genre), nullable: nullable != 0, name: $nomType)
    if not typeMatches(v[], ty): typeError($quoi, ty, v[])

# ------------------------------------------------------------------ SQL et zones

template zg(body: untyped) =
  try:
    body
  except ZoneError as e: rtError(e.msg)
  except DuckError as e: rtError("sql : " & e.msg)

proc lxr_sql(sql: ptr Value, n: cint, params: ptr UncheckedArray[Value], d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde:
    let s = gL.tostr(sql[])
    var r: QueryResult
    zg: r = gL.query(s, toArgs(n, params))
    if not d.isNil: d[] = rowsToValue(r)

proc lxr_zone_utiliser(table, ordre, filtre: ptr Value, alias: cint): cint {.exportc, cdecl, dynlib.} =
  ## utiliser [table [alias a] [ordre o] [filtre f]] ; table nil : ferme la zone courante.
  garde:
    if table.isNil:
      let zs = gL.zoneState
      if zs.current != "": gL.closeZone(zs.current)
    else:
      let t = gL.tostr(table[])
      let a = if alias >= 0: nomN(alias) else: cle(t)
      let o = if ordre.isNil: "" else: gL.tostr(ordre[])
      let f = if filtre.isNil: "" else: gL.tostr(filtre[])
      zg: gL.openZone(t, a, o, f)

proc lxr_zone_selectionner(a: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde:
    let s = gL.tostr(a[])
    zg: gL.selectZone(s)

proc lxr_zone_fermer(nom: cstring): cint {.exportc, cdecl, dynlib.} =
  garde: gL.closeZone($nom)

proc lxr_zone_aller(mode: cint, v: ptr Value): cint {.exportc, cdecl, dynlib.} =
  ## aller haut (1) | bas (2) | n (0)
  garde:
    zg:
      let z = gL.requireZone
      case mode
      of 1: moveTo(z, 0)
      of 2: moveTo(z, max(0, z.keys.len - 1))
      else:
        var ok: bool
        let x = toNumber(v[], ok)
        if not ok: rtError("opération « aller » : nombre attendu, " & typeName(v[]) & " reçu")
        let p = int(toInteger(x, ok))
        moveTo(z, (if p < 1 or p > z.keys.len: z.keys.len else: p - 1))

proc lxr_zone_sauter(v: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde:
    zg:
      let z = gL.requireZone
      var d = 1
      if not v.isNil:
        var ok: bool
        let x = toNumber(v[], ok)
        if not ok: rtError("opération « sauter » : nombre attendu, " & typeName(v[]) & " reçu")
        d = int(toInteger(x, ok))
      moveTo(z, z.pos + d)

proc lxr_zone_ecrire(ajout: cint, n: cint, noms: ptr UncheckedArray[cstring], vals: ptr UncheckedArray[Value]): cint {.exportc, cdecl, dynlib.} =
  ## ajouter (ajout = 1) / remplacer champ par v, ...
  garde:
    var ns: seq[string]
    for i in 0 ..< int(n): ns.add $noms[i]
    let vs = toArgs(n, vals)
    zg:
      let z = gL.requireZone
      if ajout != 0: gL.appendRecord(z, ns, vs) else: gL.replaceRecord(z, ns, vs)

proc lxr_zone_effacer(): cint {.exportc, cdecl, dynlib.} =
  garde:
    zg: gL.deleteRecord(gL.requireZone)

proc lxr_zone_chercher(v: ptr Value): cint {.exportc, cdecl, dynlib.} =
  garde:
    zg: gL.seekRecord(gL.requireZone, v[])

proc lxr_zone_rafraichir(): cint {.exportc, cdecl, dynlib.} =
  garde:
    zg: gL.reload(gL.requireZone)

proc lxr_zone_tenir(d: ptr Value): cint {.exportc, cdecl, dynlib.} =
  ## La zone courante, tenue par le code compilé pendant parcourir / localiser / compter.
  garde:
    var z: Zone
    zg: z = gL.requireZone
    d[] = userV(ZoneTenue(z: z, tname: "zone"))

template zt(h: ptr Value): Zone = ZoneTenue(h[].u).z

proc lxr_zone_aller_a(h: ptr Value, pos: int64): cint {.exportc, cdecl, dynlib.} =
  garde:
    zg: moveTo(zt(h), int(pos))

proc lxr_zone_pos(h: ptr Value): int64 {.exportc, cdecl, dynlib.} = int64(zt(h).pos)
proc lxr_zone_nb(h: ptr Value): int64 {.exportc, cdecl, dynlib.} = int64(zt(h).keys.len)
proc lxr_zone_trouve(h: ptr Value, b: cint) {.exportc, cdecl, dynlib.} = zt(h).found = b != 0

proc lxr_zone_suivant(h: ptr Value): cint {.exportc, cdecl, dynlib.} =
  ## Fin d'un tour de « parcourir » : enregistrement suivant (ou le même s'il a été effacé).
  garde:
    zg:
      let z = zt(h)
      if z.deleted:
        z.deleted = false
        moveTo(z, z.pos)
      else: moveTo(z, z.pos + 1)

proc lxr_zone_courante(h: ptr Value, ancienne: ptr Value) {.exportc, cdecl, dynlib.} =
  ## Rend la zone tenue courante (condition de « parcourir pour ») ; ancienne : alias
  ## précédent (chaîne), à rétablir avec lxr_zone_retablir.
  let zs = gL.zoneState
  ancienne[] = strV(zs.current)
  zs.current = zt(h).alias

proc lxr_zone_retablir(ancienne: ptr Value) {.exportc, cdecl, dynlib.} =
  gL.zoneState.current = ancienne[].s

proc lxr_zone_condition(h: ptr Value, id: int64) {.exportc, cdecl, dynlib.} =
  ## « localiser » : retient la condition (numéro attribué par le compilateur).
  zt(h).locCond = Expr(kind: ekInt, ival: id)

proc lxr_zone_condition_lue(h: ptr Value): int64 {.exportc, cdecl, dynlib.} =
  let c = zt(h).locCond
  if c.isNil or c.kind != ekInt: 0 else: c.ival

# ------------------------------------------------------------------ procédures compilées

proc enveloppe(fn: LxCFn): NativeProc =
  ## Corps natif d'une procédure compilée : les arguments sont ceux du cadre Lexis+
  ## de la procédure (cadre d'appel créé par l'interpréteur, voir lxr_declarer).
  result = proc (L: Interp, a: seq[Value]): seq[Value] =
    let c = ctx()
    var argv = (if c.frames.len >= 2: c.frames[^2].args else: a)
    var ret: Value
    let p = (if argv.len > 0: cast[ptr UncheckedArray[Value]](addr argv[0]) else: nil)
    if fn(addr ret, cint(argv.len), p) != 0: relancer()
    @[ret]

var gNbDeclarees: int

proc lxr_declarer(nom: cstring, fn: LxCFn, source: cstring, ligne: cint, derniere: cint) {.exportc, cdecl, dynlib.} =
  ## Enregistre une procédure compilée comme une procédure Lexis+ : appelable par nom,
  ## par @NOM, par appeler(), par les paquets (gestionnaires d'événements, tâches, trier,
  ## tests unitaires...). Son corps est une seule instruction « retourner __CLXEn() »
  ## dont la fonction native appelle le code compilé avec les arguments du cadre.
  let n = cle($nom)
  inc gNbDeclarees
  let natif = "__CLXE" & $gNbDeclarees
  gL.builtins.rawSet(natif, fnV(n, enveloppe(fn)))
  let l = int(ligne)
  let appel = Expr(kind: ekCall, line: l, fn: Expr(kind: ekName, gname: natif, line: l), args: @[])
  let p = Proto(name: n, source: $source, line: l, lastLine: int(derniere), usesArgs: true,
                body: @[Stmt(kind: skReturn, line: l, e: @[appel])])
  gL.procs[n] = funcV(LFunc(name: n, native: false, proto: p))
  {.cast(gcsafe).}:
    gStubs.incl cast[pointer](p)
    gStubFns[cast[pointer](p)] = fn

proc lxr_cadres(top: LxTopFn) {.exportc, cdecl, dynlib.} =
  gTop = top

# ------------------------------------------------------------------ démarrage et fin

proc nouvelInterp(args: seq[string], principal: string): Interp =
  result = newInterp()
  result.args = args
  result.scriptPath = principal
  result.searchDirs.add principal.parentDir
  if getAppDir() != principal.parentDir: result.searchDirs.add getAppDir()
  openGlobals(result)

proc lxr_demarrer(argc: cint, argv: cstringArray, principal: cstring, abi: cint, tailleValeur: cint): cint {.exportc, cdecl, dynlib.} =
  ## Crée l'interpréteur du programme (une fois). principal : chemin virtuel du fichier
  ## principal (dossier des données, de la base, de lib/). Renvoie 0 si tout va bien.
  if gInit: return 0
  if abi != LxrAbi or tailleValeur != cint(sizeof(Value)):
    stderr.writeLine "clxe : runtime incompatible (API " & $abi & " / " & $LxrAbi &
                     ", valeur " & $tailleValeur & " / " & $sizeof(Value) & " octets)"
    return 70
  {.cast(gcsafe).}:
    gExeDir = getAppDir()
    var args: seq[string]
    for i in 1 ..< int(argc): args.add $argv[i]
    let p = (if principal.isNil or principal[0] == '\0': gExeDir / "principal.prg"
             elif isAbsolute($principal): $principal else: gExeDir / $principal)
    gL = nouvelInterp(args, normalizedPath(p))
    gL.enter()
    curCtx = Ctx()
    gInit = true
  0

when defined(windows):
  proc MessageBoxW(h: pointer, text, caption: WideCString, flags: uint32): int32 {.
    stdcall, dynlib: "user32.dll", importc.}
  proc GetStdHandle(n: int32): pointer {.stdcall, dynlib: "kernel32.dll", importc.}

proc lxr_mode_graphique() {.exportc, cdecl, dynlib.} =
  ## Application à fenêtres : sous Windows sans console, la sortie est ignorée et les
  ## erreurs s'affichent dans une boîte de message (comme les applications de wdlexis+).
  when defined(windows):
    let h = GetStdHandle(-11'i32)
    if h == nil or cast[int](h) == -1:
      let titre = getAppFilename().extractFilename.changeFileExt("")
      gL.output = proc (s: string) = discard
      gL.errput = proc (s: string) = discard
      gL.onError = proc (msg: string) {.closure.} =
        discard MessageBoxW(nil, newWideCString(msg), newWideCString(titre), 0x10)

proc lxr_args(d: ptr Value) {.exportc, cdecl, dynlib.} =
  ## Arguments du programme (pour « parametres » du programme principal).
  var t = newLTable()
  for i, a in gL.args: t.rawSet(intV(i + 1), strV(a))
  d[] = tableV(t)

proc lxr_arg(i: cint, d: ptr Value) {.exportc, cdecl, dynlib.} =
  d[] = (if int(i) < gL.args.len: strV(gL.args[int(i)]) else: nilV)

proc lxr_nb_args(): cint {.exportc, cdecl, dynlib.} = cint(gL.args.len)

proc lxr_boucle(): cint {.exportc, cdecl, dynlib.} =
  ## Fin du programme principal d'une application graphique : boucle de l'interface
  ## tant que des fenêtres sont ouvertes.
  garde:
    when defined(lxrGui):
      if gL.loopNeeded():
        gL.uiState.loopRunning = true
        gL.blocking: runApplication()

proc lxr_terminer() {.exportc, cdecl, dynlib.} =
  if not gInit: return
  {.cast(gcsafe).}:
    try: gL.shutdown()
    except CatchableError: discard
    gL.leave()
    gInit = false

proc lxr_rapport(): cint {.exportc, cdecl, dynlib.} =
  ## Message de l'erreur non interceptée (sortie d'erreur ; boîte de message pour une
  ## application graphique Windows sans console) ; renvoie le code de sortie.
  let g = lxr_err_genre()
  case g
  of 0: return 0
  of 3:
    let c = lxr_err_code()
    gErr = nil
    return c
  of 2:
    gErr = nil
    return 0
  else:
    let m = $lxr_err_message()
    gErr = nil
    try: gL.onError(m)
    except CatchableError: discard
    return 1

proc lxr_version(): cstring {.exportc, cdecl, dynlib.} = LxrVersion

# ------------------------------------------------------------------ bibliothèques (API JSON)

var
  libLock: Lock
  libErrC {.threadvar.}: cstring
initLock(libLock)

proc dupC(s: string): cstring =
  result = cast[cstring](allocShared0(s.len + 1))
  if s.len > 0: copyMem(result, unsafeAddr s[0], s.len)

proc lxr_lib_appeler(procedure, argsJson: cstring): cstring {.exportc, cdecl, dynlib.} =
  ## Appel JSON d'une procédure du programme (bibliothèques générées par clxe).
  {.cast(gcsafe).}:
    withLock libLock:
      gL.enter()
      try:
        let name = cle($procedure)
        let f = gL.procs.getOrDefault(name, nilV)
        if f.kind == vkNil:
          gErr = newException(LexisError, "procédure inconnue : " & $procedure)
          return nil
        var args: seq[Value]
        if not argsJson.isNil and ($argsJson).strip.len > 0:
          let j = parseJson($argsJson)
          if j.kind == JArray:
            for e in j: args.add fromJsonNode(e, upperKeys = false)
          else: args.add fromJsonNode(j, upperKeys = false)
        let r = gL.call(f, args)
        let res = if r.len == 0: newJNull() elif r.len == 1: gL.toJsonNode(r[0])
                  else: (var a = newJArray(); (for v in r: a.add gL.toJsonNode(v)); a)
        return dupC($res)
      except CatchableError as e:
        fixer(e)
        return nil
      finally:
        gL.leave()

proc lxr_lib_entrer() {.exportc, cdecl, dynlib.} =
  acquire(libLock)
  gL.enter()

proc lxr_lib_sortir() {.exportc, cdecl, dynlib.} =
  gL.leave()
  release(libLock)

proc lxr_lib_liberer(s: cstring) {.exportc, cdecl, dynlib.} =
  if not s.isNil: deallocShared(s)

proc lxr_lib_erreur(): cstring {.exportc, cdecl, dynlib.} =
  if gErr.isNil:
    return (if libErrC.isNil: "" else: libErrC)
  let m = $lxr_err_message()
  gErr = nil
  if not libErrC.isNil: deallocShared(libErrC)
  libErrC = dupC(m)
  libErrC

proc lxr_lib_relacher() {.exportc, cdecl, dynlib.} =
  ## Bibliothèque : après lxr_demarrer et l'initialisation, l'interpréteur est libéré
  ## (repris à chaque appel par lxr_lib_entrer / lxr_lib_appeler).
  gL.leave()

# ------------------------------------------------------------------ icônes (pour clxe)

when not defined(lxrGui):
  proc openClxeImages(L: Interp): Value =
    ## Paquet « clxeimages » : icônes des applications graphiques produites par clxe,
    ## calculées comme celles de wdlexis+ (ide/imagetools : stb_image).
    let m = newLib()
    m.fn "icones", proc (L: Interp, a: seq[Value]): seq[Value] =
      let chemin = L.checkStr(a, 1, "icones")
      var img: RgbaImage
      try: img = loadImage(chemin)
      except CatchableError as e: rtError("icône « " & chemin & " » : " & e.msg)
      var c = centeredCrop(img.w, img.h)
      let cad = arg(a, 2)
      if cad.kind == vkStr and cad.s.strip.len > 0:
        let n = cad.s.split(',')
        if n.len == 3:
          try: c = Crop(left: parseFloat(n[0].strip), top: parseFloat(n[1].strip), side: parseFloat(n[2].strip))
          except ValueError: rtError("cadrage de l'icône invalide : " & cad.s & " (gauche,haut,côté)")
      let carre = cropImage(img, c).resized(1024)
      var t = newLTable()
      t.rawSet(strV("ICO"), strV(makeIco(carre)))
      t.rawSet(strV("ICNS"), strV(makeIcns(carre)))
      t.rawSet(strV("PNG"), strV(encodePng(carre.resized(256))))
      t.rawSet(strV("LARGEUR"), intV(img.w))
      t.rawSet(strV("HAUTEUR"), intV(img.h))
      @[tableV(t)]
    tableV(m)

  registerPackage PackageDef(name: "clxeimages", open: openClxeImages,
    description: "Icônes des applications produites par clxe (.ico, .icns, .png)")

# ------------------------------------------------------------------ paquet clxert
#
# Outils de la chaîne clxe, écrite en Lexis+ : bibliothèques Lexis+ (.lxb, les deux
# variantes) et, dans le runtime graphique, les commandes de wdlexisrt (src/wdlexisrt) :
# exécution d'un programme dans un interpréteur neuf, vérification, mise en forme,
# tests, profil, serveur LSP.

proc listeV(xs: seq[Value]): Value =
  var t = newLTable()
  for i, x in xs: t.rawSet(intV(i + 1), x)
  tableV(t)

proc enregistrement(kv: openArray[(string, Value)]): Value =
  var t = newLTable()
  for (k, v) in kv: t.rawSet(strV(k.toUpperAscii), v)
  tableV(t)

proc chainesDe(L: Interp, v: Value, fname: string): seq[string] =
  if v.kind == vkTable:
    var i = 1
    while true:
      let x = v.t.rawGet(intV(i))
      if x.kind == vkNil: break
      result.add L.tostr(x)
      inc i
  elif v.kind != vkNil: rtError(fname & " : liste de chaînes attendue")

proc openClxeRt(L: Interp): Value =
  let m = newLib()
  m.fn "bibliotheque", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## bibliotheque(dossier, principal, nom, fichiers) : contenu du fichier <nom>.lxb
    ## (arbres syntaxiques embrouillés, format des bibliothèques de wdlexis+).
    let dossier = L.checkStr(a, 1, "bibliotheque")
    let principal = L.checkStr(a, 2, "bibliotheque")
    let nom = L.checkStr(a, 3, "bibliotheque")
    let fichiers = L.chainesDe(arg(a, 4), "bibliotheque")
    var e = @[("@type", "bibliotheque-lexis"), ("@nom", nom), ("@principal", principal),
              ("@cible", "toutes"), ("@ast", astSignature())]
    for f in fichiers:
      var texte = ""
      try: texte = readFile(dossier / f)
      except IOError, OSError: rtError("lecture impossible : " & dossier / f)
      try: e.add ("ast:" & f, serializeProgram(parseChunk(texte, f)))
      except SyntaxError as x: rtError(x.msg)
    @[strV(encoderProjet(e))]
  when defined(lxrGui):
    m.fn "executer", proc (L: Interp, a: seq[Value]): seq[Value] =
      ## executer(chemin | {code=}, [arguments], [profil]) : exécute un programme dans un
      ## interpréteur neuf (comme wdlexisrt), boucle de l'interface comprise ; code de sortie.
      let cible = arg(a, 1)
      let args = L.chainesDe(arg(a, 2), "executer")
      let profil = truthy(arg(a, 3))
      var src, name: string
      if cible.kind == vkTable:
        src = L.tostr(cible.t.rawGet(strV("CODE")))
        name = "(ligne de commande)"
      else:
        name = absolutePath(L.checkStr(a, 1, "executer"))
      var code = 0
      {.cast(gcsafe).}:
        let ctx = curCtx
        L.blocking:
          let C = newInterp()
          C.args = args
          if src.len == 0:
            C.scriptPath = name
            C.searchDirs.add name.parentDir
          openGlobals(C)
          C.enter()
          curCtx = Ctx()
          useLexisIcon()
          if profil: discard C.startProfiler()
          try:
            var vargs: seq[Value]
            for x in args: vargs.add strV(x)
            if src.len > 0: discard C.runMain(C.load(src, name), vargs)
            else: discard C.runFile(name, vargs)
            if C.loopNeeded():
              C.uiState.loopRunning = true
              C.blocking: runApplication()
          except SyntaxError as e:
            stderr.writeLine e.msg
            code = 2
          except LexisExit as e:
            code = e.code
          except LexisStop:
            discard
          except LexisError as e:
            stderr.writeLine e.msg
            stderr.writeLine e.traceback
            code = 1
          except IOError, OSError:
            stderr.writeLine "lecture impossible : ", name
            code = 1
          except CatchableError as e:
            stderr.writeLine "erreur : ", e.msg
            code = 1
          if profil:
            let p = C.stopProfiler()
            if not p.isNil: stderr.write "\n" & p.report()
          C.shutdown()
          C.leave()
        curCtx = ctx
      @[intV(code)]
    m.fn "verifier", proc (L: Interp, a: seq[Value]): seq[Value] =
      ## verifier(chemin) : diagnostics {ligne, colonne, gravite, message} (syntaxe,
      ## collisions de noms, appels inconnus, types déclarés), comme wdlexisrt --verifier.
      let path = L.checkStr(a, 1, "verifier")
      var r: seq[Value]
      {.cast(gcsafe).}:
        initLangDocs()
        let text = try: readFile(path) except IOError, OSError: rtError("lecture impossible : " & path)
        let lines = text.replace("\r\n", "\n").split('\n')
        let (toks, _) = lexAll(lines)
        let (_, local) = collectSymbols(lines, toks)
        let idx = indexProject(absolutePath(path).parentDir)
        for d in lint(lines, toks, idx.knownNamesFor(local),
                      LintOptions(flagGlobals: true, unknownCalls: true), absolutePath(path), idx):
          r.add enregistrement({"ligne": intV(d.line + 1), "colonne": intV(d.col + 1),
                                "gravite": strV(($d.sev).toLowerAscii), "message": strV(d.msg)})
      @[listeV(r)]
    m.fn "formater", proc (L: Interp, a: seq[Value]): seq[Value] =
      ## formater(chemin, [accents seuls]) : {sur, change, texte, message}
      let path = L.checkStr(a, 1, "formater")
      let accents = truthy(arg(a, 2))
      {.cast(gcsafe).}:
        let text = try: readFile(path) except IOError, OSError: rtError("lecture impossible : " & path)
        let r = if accents: accentuerTexte(text)
                else: formatText(text, loadFormatOptions(absolutePath(path).parentDir))
        @[enregistrement({"sur": boolV(r.safe), "change": boolV(r.changed), "texte": strV(r.text),
                          "message": strV(r.message)})]
    m.fn "tests", proc (L: Interp, a: seq[Value]): seq[Value] =
      ## tests(cible, [filtre], [json]) : lance les tests unitaires, écrit le rapport ;
      ## code de sortie (1 si un test échoue).
      let target = L.checkStr(a, 1, "tests")
      let filter = (if arg(a, 2).kind == vkStr: arg(a, 2).s else: "")
      let asJson = truthy(arg(a, 3))
      var code = 0
      {.cast(gcsafe).}:
        L.blocking:
          let (root, files) = discoverTests(target)
          var rs: seq[TestResult]
          for f in files: rs.add runTestFile(f, root, filter)
          if asJson:
            var arr = newJArray()
            for r in rs:
              arr.add %*{"nom": r.name.toLowerAscii, "fichier": r.file, "ligne": r.line, "statut": $r.status,
                         "message": r.message, "ligneerreur": r.errLine, "sourceerreur": r.errSource,
                         "ms": r.ms, "assertions": r.assertions}
            stdout.writeLine $arr
          else:
            if files.len == 0:
              stdout.writeLine "aucun fichier de test (test_*.prg, *_test.prg, dossier tests/) dans " & root
            stdout.write textReport(rs, root)
          stdout.flushFile()
          let (_, f, e, _) = summary(rs)
          code = (if f + e > 0: 1 else: 0)
      @[intV(code)]
    m.fn "lsp", proc (L: Interp, a: seq[Value]): seq[Value] =
      ## serveur LSP sur l'entrée et la sortie standard
      {.cast(gcsafe).}:
        L.blocking: runLspServer()
      @[]
    m.fn "paquets", proc (L: Interp, a: seq[Value]): seq[Value] =
      ## paquets disponibles : {nom, toujours, description}
      var r: seq[Value]
      {.cast(gcsafe).}:
        for p in packages():
          r.add enregistrement({"nom": strV(formeAccentuee(p.name)), "toujours": boolV(p.global or p.name == "base"),
                                "description": strV(p.description)})
      @[listeV(r)]
  tableV(m)

registerPackage PackageDef(name: "clxert", open: openClxeRt,
  description: "Outils de clxe : bibliothèques Lexis+ (.lxb), commandes de wdlexisrt")

# ------------------------------------------------------------------ services

var gService: cstring
when not defined(windows):
  import std/posix
  proc surSignal(sig: cint) {.noconv.} =
    if gInit: gL.stopFlag.store(true)
else:
  type
    ServiceStatus {.pure.} = object
      serviceType, currentState, controlsAccepted, win32ExitCode,
        serviceSpecificExitCode, checkPoint, waitHint: uint32
    ServiceMainProc = proc (argc: uint32, argv: ptr WideCString) {.stdcall.}
    ServiceTableEntry {.pure.} = object
      name: WideCString
      main: ServiceMainProc
    HandlerEx = proc (control, eventType: uint32, eventData, context: pointer): uint32 {.stdcall.}
  proc StartServiceCtrlDispatcherW(t: ptr ServiceTableEntry): int32 {.stdcall, dynlib: "advapi32.dll", importc.}
  proc RegisterServiceCtrlHandlerExW(name: WideCString, h: HandlerEx, ctx: pointer): pointer {.
    stdcall, dynlib: "advapi32.dll", importc.}
  proc SetServiceStatus(h: pointer, s: ptr ServiceStatus): int32 {.stdcall, dynlib: "advapi32.dll", importc.}
  var
    svcHandle: pointer
    svcStatus: ServiceStatus
    svcName: WideCString
    svcExit: cint
    svcCorps: proc (): cint {.cdecl.}
  proc report(state: uint32, exitCode = 0'u32) =
    svcStatus.serviceType = 0x10
    svcStatus.currentState = state
    svcStatus.controlsAccepted = (if state == 4: 0x5'u32 else: 0'u32)
    svcStatus.win32ExitCode = exitCode
    if state == 4 or state == 1: svcStatus.checkPoint = 0 else: inc svcStatus.checkPoint
    svcStatus.waitHint = (if state == 3: 10_000'u32 else: 0'u32)
    if svcHandle != nil: discard SetServiceStatus(svcHandle, addr svcStatus)
  proc svcHandler(control, eventType: uint32, eventData, context: pointer): uint32 {.stdcall.} =
    case control
    of 1, 5:
      report(3)
      if gInit: gL.stopFlag.store(true)
      0
    of 4: 0
    else: 120
  proc svcMain(argc: uint32, argv: ptr WideCString) {.stdcall.} =
    {.cast(gcsafe).}:
      svcHandle = RegisterServiceCtrlHandlerExW(svcName, svcHandler, nil)
      report(2)
      curCtx = Ctx()
      let logPath = gExeDir / ($gService & ".log")
      gL.output = proc (s: string) =
        try:
          let f = open(logPath, fmAppend)
          f.write s
          f.close()
        except IOError: discard
      gL.errput = gL.output
      gL.onError = proc (msg: string) {.closure.} = gL.output(msg & "\n")
      gL.input = proc (prompt: string): (bool, string) = (false, "")
      report(4)
      svcExit = svcCorps()
      report(1, uint32(svcExit))

proc lxr_service(nom: cstring, corps: proc (): cint {.cdecl.}): cint {.exportc, cdecl, dynlib.} =
  ## Programme de type service : arrêt propre (SIGTERM / SIGINT sous Linux et macOS,
  ## gestionnaire de services sous Windows, sorties dans <nom>.log). Lancé depuis un
  ## terminal, le programme s'exécute normalement.
  gService = nom
  when defined(windows):
    {.cast(gcsafe).}:
      svcName = newWideCString($nom)
      svcCorps = corps
      var table = [ServiceTableEntry(name: svcName, main: svcMain), ServiceTableEntry()]
      if StartServiceCtrlDispatcherW(addr table[0]) != 0: return svcExit
    corps()
  else:
    signal(SIGTERM, surSignal)
    signal(SIGINT, surSignal)
    corps()

# Initialisation de Nim (modules, enregistrement des paquets) : appelée une fois par
# lexisrt.h avant lxr_demarrer (compilation avec --noMain:on, sur tous les systèmes).
{.emit: """
N_LIB_EXPORT N_CDECL(void, NimMain)(void);
N_LIB_EXPORT N_CDECL(void, lxr_init_nim)(void) {
  static int fait = 0;
  if (!fait) { fait = 1; NimMain(); }
}
""".}

proc lxr_offset_meta(): cint {.exportc, cdecl, dynlib.} =
  ## Position du champ meta dans une table (chemins rapides de lexisrt.h).
  type O = typeof(LTable()[])
  cint(offsetOf(O, meta))

proc lxr_drapeau_arret(): ptr bool {.exportc, cdecl, dynlib.} =
  ## Drapeau d'arrêt de l'interpréteur, lu à chaque tour de boucle du code compilé.
  cast[ptr bool](addr gL.stopFlag)
