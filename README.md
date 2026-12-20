Lexis+\
Atelier du langage avec son compilateur\
© 2026 Jean‑Marc "jihem"Quéré, sonaliwan.fr\
SIRET 13033319800013\
Distribué sous licence CC BY‑NC‑SA 4.0.

Les utilisations commerciales ne sont pas couvertes par cette licence.\
Pour obtenir une autorisation d'utilisation commerciale,\
contactez l'auteur : metalab (at) sonaliwan.fr.

[![](atelier.png)]()

# clxe - le compilateur de Lexis+

`clxe` compile un programme **Lexis+** en **code machine** pour Linux, macOS et Windows
(x64 et arm64). Le programme n'est plus interprété : chaque procédure devient une fonction
C, compilée par **Zig** (`zig cc`). Les paquets de Lexis+ (fichiers, réseau, base DuckDB,
interface graphique, IA…) restent disponibles : ils sont fournis par un **runtime
partagé** chargé par le programme produit.

```
clxe programme.prg                      → clxe/programme-linux-x64/programme
clxe mon_projet --cible=toutes          → les 6 systèmes d'un coup
clxe geometrie --type=bibliotheque      → libgeometrie.so + geometrie.h
clxe malib --type=bibliotheque-lexis    → lib/malib.lxb, chargée par paquet("malib")
```

clxe est lui-même écrit en Lexis+ (dossier `src/compilateur`) et **se compile lui-même** :
l'exécutable `clxe` livré est le compilateur compilé par clxe. Il est accompagné de
**wdlexisrt**, le runtime en ligne de commande, lui aussi écrit en Lexis+
(`src/wdlexisrt`) et compilé par clxe, et de l'**atelier** Lexis+ (`src/atelier`), qui
génère ses applications avec clxe. Toute la chaîne se construit avec **Zig seul** : le
runtime partagé est fourni en C (`src/runtime/rtc`) et `src/outils/runtime.zig` le
compile pour chaque cible.

## Sommaire

1. [Installation](#1-installation)
2. [Utilisation](#2-utilisation)
3. [Ce qui est compilé](#3-ce-qui-est-compilé)
4. [Performances](#4-performances)
5. [Compatibilité avec l'interpréteur](#5-compatibilité-avec-linterpréteur)
6. [Bibliothèques](#6-bibliothèques)
7. [Le runtime partagé](#7-le-runtime-partagé)
8. [wdlexisrt et l'atelier](#8-wdlexisrt-et-latelier)
9. [Organisation des sources](#9-organisation-des-sources)

## 1. Installation

```
clxe/
  clxe, clxe.cmd             lanceurs (Linux / macOS, Windows) : choisissent bin/<hôte>/
  wdlexisrt, wdlexisrt.cmd   lanceurs du runtime en ligne de commande (chapitre 8)
  atelier, atelier.cmd       lanceurs de l'atelier Lexis+ (chapitre 8)
  bin/<hôte>/                clxe[.exe], wdlexisrt[.exe] et leurs runtimes, pour chaque hôte
  runtime/<cible>/console/   liblexisrt.so | liblexisrt.dylib | lexisrt.dll (+ lexisrt.lib)
  runtime/<cible>/graphique/ liblexisrt-gui.so | liblexisrt-gui.dylib | lexisrt-gui.dll :
                             la même, avec l'interface graphique (wdgui)
  runtime/include/lexisrt.h  en-tête du code C produit
  zig/                       Zig : zig/<hôte>/zig[.exe] et zig/lib (voir ci-dessous)
  linOS/ macOS/ winOS/       bibliothèques de wdlexis+ (DuckDB, SDL3, PDFium…), facultatives
  ttf/ ou ttf.7z             polices de wdlexis+ pour les applications graphiques, facultatives
  src/  exemples/  tests/
```

Les dossiers bin, lib, linOS, macOS, runtime, winOS, zig sont disponibles en **Releases** (dans la colonne à droite de cette page) sous la forme d'une archive 7z : `clxe-bin-lib-xxxOS-rtm-zig.7z`.

Hôtes et cibles : `linux-x64`, `linux-arm64`, `macos-x64`, `macos-arm64`, `windows-x64`,
`windows-arm64`. Tout hôte peut produire pour toutes les cibles.

**Zig n'est pas inclus** (plus de 300 Mo ; licence MIT). clxe le cherche, dans l'ordre :
`--zig=chemin`, la variable `CLXE_ZIG`, `zig/<hôte>/zig` à côté de clxe, le Zig de
wdlexis+ (variable `WDLEXIS` = dossier de wdlexis+, qui contient `zig/`), puis le `PATH`.
De même, les dossiers `linOS/`, `macOS/`, `winOS/` de wdlexis+ (décompressés depuis
`linOS.7z`, `macOS.7z`, `winOS.7z`) sont cherchés à côté de clxe puis dans `WDLEXIS`, et
copiés à côté du programme produit ; pour une application graphique, les polices `ttf/`
et l'archive `ttf.7z` le sont aussi. Le plus simple :

```sh
outils/preparer.sh /chemin/vers/wdlexis+      # liens zig/, linOS/, macOS/, winOS/, ttf/, ttf.7z
```

(sous Windows : `outils\preparer.cmd C:\chemin\vers\wdlexis+`, qui copie les dossiers).

macOS : les exécutables téléchargés sont mis en quarantaine ; si besoin,
`xattr -dr com.apple.quarantine clxe` puis `codesign -s - bin/macos-*/clxe`.

## 2. Utilisation

```
clxe [options] programme.prg | dossier
```

Le projet est, comme pour le runtime, le fichier principal (`principal.prg` si l'on donne
un dossier) et **tous les autres `.prg` de son dossier** (sous-dossiers compris, sauf les
dossiers cachés et les fichiers de tests unitaires).

| Option | Rôle |
| --- | --- |
| `-o nom` | nom du programme produit (défaut : nom du dossier du projet) |
| `--type=console` | programme en console (défaut) |
| `--type=graphique` | application à fenêtres ; choisi d'office si le projet utilise `interface` |
| `--type=service` | programme de fond, avec ses fichiers d'installation (chapitre 8) |
| `--type=bibliotheque` | bibliothèque partagée et son en-tête C (chapitre 6) |
| `--type=bibliotheque-lexis` | bibliothèque Lexis+ `lib/<nom>.lxb` (chapitre 8) |
| `--avec-interface` | programme console lié au runtime graphique |
| `--cible=liste` | `linux-x64,macos-arm64,…`, `hote` (défaut) ou `toutes` |
| `--sortie=dossier` | dossier des programmes produits (défaut : `clxe/` dans le projet) |
| `-O0` `-O1` `-O2` `-O3` `-Os` | optimisation du C (défaut : `-O2`) |
| `--profondeur=n` | profondeur d'appel maximale (défaut : 200, comme l'interpréteur) |
| `--c` | écrit seulement le fichier C (avec `lexisrt.h`) |
| `--garder-c` | garde le fichier C à côté du programme produit |
| `--icone=image` | icône d'une application graphique (PNG, JPEG, BMP, GIF ; voir 2.1) |
| `--cadrage=g,h,c` | partie carrée de l'image retenue (fractions : gauche, haut, côté) |
| `--nom=texte` | nom affiché de l'application graphique (paquet `.app`, Info.plist, version Windows) |
| `--identifiant=id` | `CFBundleIdentifier` macOS (défaut : `wdlexis.app.<projet>`) |
| `--version-app=x.y.z` | version de l'application graphique (défaut : `1.0`) |
| `--sans-donnees` | ne copie pas les fichiers du projet (hors `.prg`) |
| `--sans-bibliotheques` | ne copie pas `linOS/`, `macOS/`, `winOS/` |
| `--archive` | archive de chaque dossier produit (`.zip` Windows et macOS, `.tgz` Linux) |
| `--journal` | messages pour l'atelier (`J<tab>genre<tab>texte`, `P<tab>fraction<tab>étape`) |
| `--executer [args]` | lance le programme produit (cible de l'hôte) avec les arguments qui suivent |
| `--zig=chemin` | exécutable de Zig |
| `--verbeux` | affiche les commandes de Zig |

Pour chaque cible, `clxe/<nom>-<cible>/` contient le programme, le runtime partagé
(`liblexisrt.so`, `liblexisrt.dylib` ou `lexisrt.dll` ; `liblexisrt-gui.*` /
`lexisrt-gui.dll` pour une application graphique), les fichiers de données du projet et
les bibliothèques de wdlexis+. Le dossier se copie tel quel sur la machine cible ; le
programme trouve son runtime à côté de lui (`$ORIGIN`, `@executable_path`, dossier de
l'exécutable sous Windows), quel que soit le dossier courant. Son dossier (base de
données, `lib/`, fichiers du projet) est celui de l'exécutable, déterminé par le système
(`/proc/self/exe`, `_NSGetExecutablePath`, `GetModuleFileNameW`) ; une bibliothèque
prend le sien. Un programme graphique qui trouverait le runtime console s'arrête avec un
message clair (code 71). Le dossier `<nom>-<cible>/` est refait à chaque compilation (les
bibliothèques de wdlexis+ et les polices déjà copiées sont gardées).

```sh
$ clxe exemples/bonjour --executer Ada
clxe : 1 fichier(s), 2 procédure(s) → 4149 octets de C (console)
clxe : linux-x64 - compilation C par Zig...
clxe : linux-x64 → exemples/bonjour/clxe/bonjour-linux-x64/bonjour (10104 octets)
clxe : terminé en 1.3 s
Bonjour Ada !
fib(30) = 832040
```

Les erreurs de syntaxe ont le format habituel (`fichier.prg:12: message`) ; clxe rend 2
dans ce cas, 1 pour une autre erreur, 0 sinon.

### 2.1 Applications graphiques : icône et paquet macOS

Pour une application graphique, clxe reprend les réglages de génération de wdlexis+ :
le fichier `.wdlexis/application.ini` du projet (`icone`, `cadrage`, `nom`, `documents`),
que les options `--icone`, `--cadrage`, `--nom`, `--identifiant` et `--version-app`
remplacent. Sans réglage, une image `icone.png`, `icon.png` ou `<projet>.png` du projet
sert d'icône. L'image est recadrée en carré (carré centré par défaut), puis :

- **macOS** : clxe produit le paquet `<Nom>.app` :
  `Contents/MacOS/` (le programme), `Contents/Info.plist`, `Contents/PkgInfo` et
  `Contents/Resources/` : runtime `liblexisrt-gui.dylib` (cherché là par le programme,
  `@executable_path/../Resources`), icône `<projet>.icns`, fichiers du projet,
  bibliothèques `macOS/` (sous-dossier `arm64` ou `x64` retenu s'il existe), polices
  `ttf/` et `ttf.7z`. Le dossier du programme est alors `Contents/Resources`.
  L'Info.plist contient `CFBundleName`, `CFBundleDisplayName`, `CFBundleExecutable`,
  `CFBundleIdentifier`, `CFBundlePackageType` (`APPL`), `CFBundleShortVersionString`,
  `CFBundleVersion`, `CFBundleInfoDictionaryVersion`, `CFBundleDevelopmentRegion` (`fr`),
  `CFBundleIconFile`, `LSMinimumSystemVersion` (11.0), `NSHighResolutionCapable`, les
  justifications `NSLocalNetworkUsageDescription`, `NSCameraUsageDescription` et
  `NSMicrophoneUsageDescription` (réseau local, caméra, microphone) et, si le projet
  déclare des `documents`, `CFBundleDocumentTypes`.
- **Windows** : l'icône (`.ico`, 16 à 256 px) et les informations de version
  (description, produit, version, nom d'origine) sont intégrées à l'exécutable par une
  ressource compilée par Zig.
- **Linux** : `<projet>.png` (256 px), `<projet>.desktop` et `installer-raccourci.sh`,
  qui ajoute l'application au menu de l'utilisateur.

```sh
$ clxe --type=graphique --cible=macos-arm64 --nom="Mon atelier" --version-app=2.1 exemple/atelier
clxe : icône wdlexis+.png (256 x 256)
clxe : macos-arm64 → exemple/atelier/clxe/atelier-macos-arm64/Mon atelier.app (paquet macOS, icône .icns)
```

Le paquet n'est pas signé : sur un autre Mac, retirer l'attribut de quarantaine
(`xattr -dr com.apple.quarantine "Mon atelier.app"`) ou le signer
(`codesign --force --deep -s - "Mon atelier.app"` pour une signature locale).

## 3. Ce qui est compilé

Chaque procédure Lexis+ devient une fonction C `int P(lx_v *ret, int argc, lx_v *argv)` :

- les **variables locales** et les paramètres sont des variables C ; les valeurs
  intermédiaires aussi ;
- les **entiers** (64 bits, débordement circulaire comme l'interpréteur), les
  **décimaux**, les logiques et `nul` sont calculés directement par le processeur, sans
  appel au runtime : `+ - * / % ^`, comparaisons, égalités, `et`, `ou`, `non`, `sisinon` ;
- `si`, `faire cas`, `tantque`, `pour`, `pour chaque`, `sortir`, `boucler`, `essayer`
  deviennent des structures C (sauts), sans arbre à parcourir ;
- un **appel à une procédure du programme** est un appel C direct ;
- la lecture et l'écriture d'un **élément de liste** (`t[i]`) et `#t` sont faites en ligne ;
- les **chaînes littérales** sont des constantes du programme (aucune copie).

Le runtime partagé est appelé pour le reste : chaînes (concaténation, comparaison mise à
part), tables par clef, métatables, variables globales et champs de zone, fonctions
intégrées, paquets, SQL, zones de travail, erreurs. Les valeurs sont échangées **sans
conversion** : la structure C `lx_v` a la disposition mémoire du type `Value` du runtime.

Les procédures compilées sont aussi enregistrées auprès du runtime : `@NOM`, `appeler()`,
`trier(t, @COMPARER)`, les gestionnaires d'événements de l'interface, les minuteries, les
tâches, le paquet `test` (`paquet("test").executer()`) les appellent comme des procédures
Lexis+.

## 4. Performances

Banc d'essai `exemples/banc` (Linux x64, 2 cœurs ; interpréteur : wdlexisrt, procédures
compilées en fermetures) :

| Fonction | Interprété | Compilé | Gain |
| --- | ---: | ---: | ---: |
| `fib(27)` récursif | 345 ms | 5,6 ms | × 62 |
| `fibt(27)` typé `entier` | 360 ms | 6,7 ms | × 54 |
| boucle `tantque` entière | 667 ms | 18,4 ms | × 36 |
| boucle typée `entier` | 477 ms | 21,3 ms | × 22 |
| calcul décimal (`pour`) | 460 ms | 19,2 ms | × 24 |
| calcul décimal typé | 652 ms | 24,9 ms | × 26 |
| `pour` + `si` + `%` | 362 ms | 21,5 ms | × 17 |
| tables (`inserer`, `pour chaque`, `t[i]`) | 194 ms | 49,7 ms | × 3,9 |
| chaînes (`chaine()`, `+`, `=`) | 278 ms | 124 ms | × 2,2 |
| objets (`exemples/objets` : métatables, méthodes) | 915 ms | 498 ms | × 1,8 |

Le gain est le plus fort pour le calcul, les boucles et les appels de procédures ; il est
moindre quand le temps se passe dans le runtime (fonctions intégrées, paquets, chaînes,
SQL), qui fait le même travail que pour l'interpréteur.

## 5. Compatibilité avec l'interpréteur

La traduction suit l'interpréteur par l'arbre (`lexis/interp.nim`) : même ordre
d'évaluation, mêmes conversions, mêmes messages d'erreur, même résolution des noms (champ
de la zone courante, globale, procédure, paquet), mêmes contrôles des types déclarés.
Vérifications faites :

- la suite `tests/langage` de wdlexis+ (14 programmes, sorties `.attendu`) : sorties
  identiques ;
- `tests/semantique` (nombres, boucles, tables, métatables, appels, erreurs avec pile
  d'appels, base DuckDB et zones) : sortie identique à celle de l'interpréteur ;
- clxe compilé par clxe produit exactement le même C que clxe interprété ;
- **analyseur** : pour 468 fichiers `.prg` distincts (113 projets Lexis+ réels : atelier,
  Atlas SQL, Vulcain SQL, weblexis, pandaslexis, matplotlexis, popcorn, établi… et les
  tests de wdlexis+), l'arbre syntaxique de clxe est identique à celui du runtime
  (`clxe --arbre fichier.prg`, comparé à l'arbre du runtime), numéros de ligne, cases des
  variables et types compris ;
- 112 de ces 113 projets se compilent jusqu'au code machine ; le seul refus (`kaleido`)
  est une vraie faute du projet, que le runtime signale aussi ;
- valgrind : aucune lecture ou écriture invalide, pas de fuite (hors cycles de tables,
  comme dans l'interpréteur).

Différences :

- le **débogueur** pas à pas et le **profileur par ligne** de l'atelier ne s'appliquent
  pas au code compilé (déboguez avec l'interpréteur, compilez ensuite) ;
- `continuer` doit se trouver dans la même procédure que le `localiser` de la zone ;
- une procédure chargée après coup (`lexis.charger`) avec le nom d'une procédure du
  programme ne remplace pas celle-ci pour les appels directs du code compilé ;
- la limite de 200 appels imbriqués de l'interpréteur est gardée par défaut
  (`--profondeur=n` pour la changer) ;
- les procédures déclarées deux fois dans le **même** fichier : la dernière l'emporte,
  comme dans le runtime.

## 6. Bibliothèques

`--type=bibliotheque` produit `libnom.so` (`libnom.dylib`, `nom.dll`), l'en-tête `nom.h`
et `lexisrt.h`. L'API JSON est celle des bibliothèques générées par wdlexis+ (même
programme appelant) :

```c
#include "geometrie.h"
wdlexis_initialiser();                                  /* facultatif */
char *r = wdlexis_appeler("AIRE_RECTANGLE", "[3, 4]");  /* "12" */
wdlexis_liberer(r);
wdlexis_derniere_erreur();
wdlexis_terminer();
```

Chaque procédure `NOM` est aussi exportée sans JSON, avec les valeurs de `lexisrt.h` :

```c
#define LX_PAS_DE_DEFINITIONS
#include "lexisrt.h"
int lx_somme_jusqua(lx_v *ret, int argc, lx_v *argv);
lx_v ret = {0}, n = {LX_ENT, {.i = 1000000}};
if (lx_somme_jusqua(&ret, 1, &n) == 0) printf("%lld\n", (long long)ret.i);
```

Exemple complet : `exemples/geometrie` (`appel.c`).

## 7. Le runtime partagé

`liblexisrt` contient l'interpréteur Lexis+ et tous ses paquets. Deux variantes par
cible : `console` (sans interface graphique) et `graphique` (paquet `interface`, wdgui ;
l'application lance la boucle de l'interface à la fin du programme principal, comme le
runtime). Les deux variantes portent des noms distincts (`-gui`), pour qu'un programme
graphique ne charge jamais le runtime console. Les paquets ne peuvent pas être répartis en
une bibliothèque chacun : la mémoire et les exceptions du runtime ne se partagent pas entre
plusieurs bibliothèques.

Le runtime est livré compilé (`runtime/`) et en C (`src/runtime/rtc/`) : manifeste
`<cible>-<variante>.txt` (triple de Zig, options, fichiers) et fichiers C dans l'archive
`pool.tar.xz`. Reconstruction, **avec Zig seul**, depuis le dossier de clxe :

```sh
zig run src/outils/runtime.zig                                  # les 6 cibles, 2 variantes
zig run src/outils/runtime.zig -- --cibles=linux-x64 --variantes=console
zig run src/outils/runtime.zig -- --sortie=/tmp/essai           # ailleurs que runtime/
```

L'outil décompresse l'archive au premier lancement (`src/runtime/rtc/pool/`), compile
chaque fichier en parallèle (objets gardés dans `.cache-runtime/`) et lie : Linux glibc
2.28, macOS 11 (`install_name @rpath/…`), Windows (`lexisrt.dll` et sa bibliothèque
d'import `lexisrt.lib` ; `lexisrt-gui.dll` et `lexisrt-gui.lib`). Zig est celui de
`zig/<hôte>/`, de `--zig=chemin` ou `CLXE_ZIG`, sinon celui du `PATH` (Zig 0.17, celui de
wdlexis+).

Le C de `rtc/` est la traduction de `src/runtime/lxrt.nim` (API C `lxr_*`) et des
sources de wdlexis+ ; il n'est à refaire que si ce fichier change. `rtc/include/nimbase.h`
est l'en-tête de ce C (licence MIT) ; `rtc/compat/darwin` complète le SDK de macOS de Zig.

Le runtime ajoute aux paquets de Lexis+ le paquet `clxert`, qu'utilisent clxe, wdlexisrt
et l'atelier : `bibliotheque(...)` (fichier `.lxb`), et dans la variante graphique
`executer`, `verifier`, `formater`, `tests`, `lsp`, `paquets`.

## 8. wdlexisrt et l'atelier

**wdlexisrt** exécute un programme Lexis+ sans le compiler, comme le runtime de wdlexis+ :

```
wdlexisrt programme.prg [arguments...]       exécute un programme (et les .prg de son dossier)
wdlexisrt --verifier fichier.prg|dossier...  syntaxe, collisions de noms, types déclarés
wdlexisrt --formater [--ecrire] fichier.prg|dossier...
wdlexisrt --accentuer [--ecrire] fichier.prg|dossier...
wdlexisrt --tests [dossier|fichier.prg] [--filtre nom] [--json]
wdlexisrt --profil programme.prg [arguments...]
wdlexisrt --lsp                              serveur LSP (entrée et sortie standard)
wdlexisrt -e "code"
wdlexisrt --paquets
```

Il est écrit en Lexis+ (`src/wdlexisrt/principal.prg`) et compilé par clxe, lié au runtime
graphique (`--avec-interface`) : le programme exécuté peut ouvrir des fenêtres. Chaque
programme tourne dans un interpréteur neuf (paquet `clxert`), avec les mêmes paquets que
l'atelier ; mêmes sorties, mêmes messages d'erreur et mêmes codes de sortie que le runtime
de wdlexis+. Le lanceur `wdlexisrt` indique à wdlexisrt le dossier de clxe pour les
bibliothèques (`linOS/`, `macOS/`, `winOS/`) et les polices (`ttf/`, `ttf.7z`), sauf si
`WDGUI_PATH` est déjà défini.

```sh
clxe --avec-interface -o wdlexisrt src/wdlexisrt --cible=toutes    # recompiler wdlexisrt
```

**L'atelier** Lexis+ (`src/atelier`, écrit en Lexis+) se lance par `atelier [dossier du
projet]` (wdlexisrt). Sa boîte « Générer l'application » (menu Exécuter) compile le projet
avec clxe :

| Type | Ce qui est produit dans `distribution/` du projet |
| --- | --- |
| Console | `<projet>-<cible>/<projet>` et son runtime |
| Graphique | idem avec le runtime graphique, l'icône, le paquet `.app` pour macOS |
| Service | idem, avec les fichiers d'installation (systemd, launchd, `sc`) |
| Bibliothèque Lexis+ | `lib/<projet>.lxb`, produit par l'atelier lui-même |
| Bibliothèque OS | `lib<projet>.so` / `.dylib` / `.dll` et les en-têtes C |

Les choix (type, cibles, icône et cadrage, archive, bibliothèques) s'enregistrent dans
`.wdlexis/application.ini`, comme avec wdlexis+. Le journal de clxe (`--journal`) s'affiche
dans la page « Détails », avec l'étape et la progression ; Annuler arrête clxe. clxe est
cherché à côté du runtime qui exécute l'atelier (`bin/<hôte>/`), puis dans la variable
`CLXE`, puis dans le `PATH`.

Les mêmes types existent en ligne de commande :

- `--type=service` : programme de fond. Il s'arrête proprement sur `SIGTERM` / `SIGINT`
  (Linux, macOS) ou sur la demande du gestionnaire de services Windows (ses sorties vont
  alors dans `<projet>.log`) ; lancé depuis un terminal, il tourne normalement. Fichiers
  d'installation : `<projet>.service` et `installer-service.sh` (systemd),
  `wdlexis.service.<projet>.plist` et `installer-service.sh` (launchd),
  `installer-service.cmd` (Windows) et leurs `desinstaller-service`.
- `--type=bibliotheque-lexis` : `lib/<projet>.lxb` (arbres syntaxiques embrouillés de tous
  les `.prg`, format de wdlexis+), le même fichier pour tous les systèmes ; un programme
  le charge par `malib = paquet("projet")`.
- `--archive` : une archive par dossier produit (`.zip` pour Windows et macOS, `.tgz` pour
  Linux).
- `--avec-interface` : programme console lié au runtime graphique.

## 9. Organisation des sources

| Fichier | Rôle |
| --- | --- |
| `compilateur/principal.prg` | ligne de commande |
| `compilateur/lexique.prg` | analyse lexicale (octet par octet, comme `lexis/lexer.nim`) |
| `compilateur/syntaxe.prg` | analyse syntaxique (même grammaire et même résolution des noms que `lexis/parser.nim`) |
| `compilateur/generation.prg` | traduction en C |
| `compilateur/construction.prg` | projet, cibles, Zig, distribution |
| `compilateur/outils.prg` | noms Lexis+ (casse, accents), chaînes C |
| `wdlexisrt/principal.prg` | runtime en ligne de commande (chapitre 8) |
| `atelier/*.prg` | atelier Lexis+ ; `generation.prg` : génération par clxe |
| `runtime/lexisrt.h` | valeurs, chemins rapides en ligne, cadres d'appel |
| `runtime/rtc/` | runtime partagé en C, par cible et variante |
| `runtime/lxrt.nim` | source du C de `rtc/` : API C `lxr_*`, paquet `clxert` |
| `outils/runtime.zig` | construction du runtime avec Zig |

(chemins relatifs à `src/`). Recompiler clxe (avec wdlexisrt, puis avec lui-même) :

```sh
wdlexisrt src/compilateur/principal.prg src/compilateur -o clxe --profondeur=4000
clxe src/compilateur -o clxe --profondeur=4000 --cible=toutes
```

### Encore une chose !
Un p'tit geste qui peut - grandement - nous aider... \[La caféïne c'est important pour une équipe de neuro-atypiques : TSA, TDAH, TAG, HPI et/ou THPI (membres de **mensa.fr** et de **triplenine.org**).\]

[![Buy Me a Coffee](buymeacoffe-fre.png)](https://buymeacoffee.com/sonaliwan.fr)
