/* CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
   lexisrt.h - code C des programmes Lexis+ compilés par clxe.

   Le compilateur clxe traduit un projet Lexis+ en un fichier C qui inclut cet en-tête.
   Les valeurs Lexis+ (lx_v) ont la disposition mémoire du type Value du runtime
   (lexis/core.nim) : 1 octet de genre, puis 8 octets alignés (logique, entier 64 bits,
   décimal, référence) ou 16 octets (chaîne : longueur + données).

   Le code compilé calcule lui-même : nul, logiques, entiers (débordement circulaire,
   comme l'interpréteur), décimaux, comparaisons et égalités simples, vérité, boucles,
   appels entre procédures du programme, lecture et écriture des éléments de liste.
   Le reste est demandé au runtime partagé (liblexisrt.so, liblexisrt.dylib,
   lexisrt.dll), qui contient l'interpréteur Lexis+ et ses paquets.

   Règles de propriété : une valeur rangée dans une variable (lx_v) lui appartient ;
   lx_affecter copie, lx_deplacer déplace, lx_vider libère. Les fonctions du runtime
   écrivent leur résultat dans une lx_v existante (l'ancienne valeur est libérée).
   Les fonctions qui peuvent échouer renvoient 0 (succès) ou 1 (erreur gardée par le
   runtime) ; le code compilé saute alors au traitement d'erreur de la procédure. */
#ifndef LEXISRT_H
#define LEXISRT_H

#if !defined(_WIN32) && !defined(_GNU_SOURCE)
#  define _GNU_SOURCE        /* dladdr */
#endif

#include <stdint.h>
#include <stddef.h>
#include <string.h>
#include <math.h>
#include <stdlib.h>
#include <stdio.h>

#ifdef __cplusplus
extern "C" {
#endif

#if defined(_WIN32)
#  define LX_IMPORT __declspec(dllimport)
#  define LX_EXPORT __declspec(dllexport)
#else
#  define LX_IMPORT
#  define LX_EXPORT __attribute__((visibility("default")))
#endif
#define LX_TLS _Thread_local
#define LX_PROBABLE(x) __builtin_expect(!!(x), 1)
#define LX_RARE(x) __builtin_expect(!!(x), 0)
#define LX_ABI 1

/* ------------------------------------------------------------------ valeurs */

enum { LX_NUL = 0, LX_LOG = 1, LX_ENT = 2, LX_DEC = 3, LX_CHA = 4, LX_TAB = 5, LX_PROC = 6, LX_OBJ = 7 };

typedef struct lx_charge { int64_t cap; char donnees[1]; } lx_charge;     /* NimStrPayload */
typedef struct lx_nstr { int64_t lon; lx_charge *p; } lx_nstr;             /* NimStringV2 */

typedef struct lx_v {
  uint8_t genre;
  union {
    uint8_t b;
    int64_t i;
    double n;
    lx_nstr s;
    void *r;            /* table, procédure, objet */
  };
} lx_v;

#define LX_LITTERAL (((int64_t)1) << 62)      /* chaîne littérale : jamais libérée */

/* liste d'une table : seq[Value] de Nim (longueur, puis capacité + éléments) */
typedef struct lx_liste_charge { int64_t cap; lx_v elems[1]; } lx_liste_charge;
typedef struct lx_liste { int64_t lon; lx_liste_charge *p; } lx_liste;

/* ------------------------------------------------------------------ pile des cadres */

typedef struct lx_pinfo { const char *nom; const char *source; } lx_pinfo;
typedef struct lx_cadre { const lx_pinfo *info; int ligne; struct lx_cadre *prec; } lx_cadre;
typedef int (*lx_fn)(lx_v *ret, int argc, lx_v *argv);

/* ------------------------------------------------------------------ runtime (liblexisrt) */

#define LXR LX_IMPORT
LXR void lxr_init_nim(void);
LXR int lxr_demarrer(int argc, char **argv, const char *principal, int abi, int taille_valeur);
LXR int lxr_abi(void);
LXR int lxr_graphique(void);
LXR int lxr_taille_valeur(void);
LXR int lxr_offset_meta(void);
LXR unsigned char *lxr_drapeau_arret(void);
LXR void lxr_cadres(lx_cadre *(*sommet)(void));
LXR void lxr_declarer(const char *nom, lx_fn fn, const char *source, int ligne, int derniere);
LXR int lxr_intern(const char *nom);
LXR void lxr_mode_graphique(void);
LXR int lxr_service(const char *nom, int (*corps)(void));
LXR void lxr_args(lx_v *d);
LXR void lxr_arg(int i, lx_v *d);
LXR int lxr_nb_args(void);
LXR int lxr_boucle(void);
LXR void lxr_terminer(void);
LXR int lxr_rapport(void);
LXR const char *lxr_version(void);

LXR int lxr_err_genre(void);
LXR int lxr_err_code(void);
LXR void lxr_err_prendre(lx_v *d);
LXR void lxr_err_effacer(void);
LXR const char *lxr_err_message(void);
LXR int lxr_lever(lx_v *v);
LXR int lxr_erreur(const char *msg);
LXR int lxr_arret(void);

LXR void lxr_copier(lx_v *d, const lx_v *s);
LXR void lxr_detruire(lx_v *v);
LXR void lxr_chaine(lx_v *d, const char *s, int64_t n);

LXR int lxr_arith(int op, const lx_v *a, const lx_v *b, lx_v *d);
LXR int lxr_egal(const lx_v *a, const lx_v *b, int *r);
LXR int lxr_inferieur(const lx_v *a, const lx_v *b, int ou_egal, const char *texte, int *r);
LXR int lxr_inclus(const lx_v *a, const lx_v *b, int *r);
LXR int lxr_negation(const lx_v *a, lx_v *d);
LXR int lxr_longueur(const lx_v *a, lx_v *d);
LXR int lxr_texte(const lx_v *a, lx_v *d);
LXR int lxr_nombre(const lx_v *a, lx_v *d, const char *quoi);
LXR int lxr_pour_nombre(const lx_v *a, lx_v *d);
LXR int lxr_afficher(int n, const lx_v *vals, int ligne);

LXR void lxr_table(lx_v *d, int narr);
LXR int lxr_table_clef(lx_v *t, const lx_v *k, const lx_v *v);
LXR void lxr_table_pos(lx_v *t, int64_t n, const lx_v *v);
LXR void lxr_table_nom(lx_v *t, int id, const lx_v *v);
LXR void lxr_nom_valeur(int id, lx_v *d);
LXR int lxr_index(const lx_v *o, const lx_v *k, lx_v *d);
LXR int lxr_index_nom(const lx_v *o, int id, lx_v *d);
LXR int lxr_index_ent(const lx_v *o, int64_t k, lx_v *d);
LXR int lxr_affecter_index(const lx_v *o, const lx_v *k, const lx_v *v);
LXR int lxr_affecter_nom(const lx_v *o, int id, const lx_v *v);
LXR int lxr_paires(const lx_v *t, lx_v *d, int64_t *nb);
LXR void lxr_paire(const lx_v *p, int64_t i, lx_v *k, lx_v *v);
LXR int lxr_iterer(const lx_v *f, lx_v *a, lx_v *b, int *fini);
LXR int lxr_inserer(const lx_v *v, const lx_v *t, int mode, const lx_v *x);
LXR int lxr_retirer(const lx_v *t, int mode, const lx_v *x, lx_v *d);
LXR int lxr_metatable(const lx_v *t, const lx_v *m);
LXR int lxr_associer(const lx_v *t, int id, const lx_v *comme);
LXR int lxr_nouvelle_table(const lx_v *v);

LXR int lxr_nom(int id, lx_v *d);
LXR int lxr_globale(int id, lx_v *d);
LXR int lxr_affecter_globale(int id, const lx_v *v);
LXR int lxr_declarer_globale(int id, int genre, int nullable, const char *nom_type, const lx_v *v);
LXR int lxr_champ_alias(int alias, int champ, lx_v *d);
LXR int lxr_refproc(int id, lx_v *d);
LXR int lxr_appeler(const lx_v *f, int argc, lx_v *argv, lx_v *d);
LXR int lxr_appeler_nom(int id, int argc, lx_v *argv, lx_v *d);
LXR int lxr_appeler_locale(const lx_v *f, int id, int argc, lx_v *argv, lx_v *d);
LXR int lxr_methode(const lx_v *o, int id, int argc, lx_v *argv, lx_v *d);
LXR int lxr_appelable(const lx_v *f);
LXR int lxr_type(const lx_v *v, int genre, int nullable, const char *nom_type, const char *quoi);

LXR int lxr_sql(const lx_v *sql, int n, lx_v *params, lx_v *d);
LXR int lxr_zone_utiliser(const lx_v *table, const lx_v *ordre, const lx_v *filtre, int alias);
LXR int lxr_zone_selectionner(const lx_v *a);
LXR int lxr_zone_fermer(const char *nom);
LXR int lxr_zone_aller(int mode, const lx_v *v);
LXR int lxr_zone_sauter(const lx_v *v);
LXR int lxr_zone_ecrire(int ajout, int n, const char **noms, lx_v *vals);
LXR int lxr_zone_effacer(void);
LXR int lxr_zone_chercher(const lx_v *v);
LXR int lxr_zone_rafraichir(void);
LXR int lxr_zone_tenir(lx_v *d);
LXR int lxr_zone_aller_a(const lx_v *h, int64_t pos);
LXR int64_t lxr_zone_pos(const lx_v *h);
LXR int64_t lxr_zone_nb(const lx_v *h);
LXR void lxr_zone_trouve(const lx_v *h, int b);
LXR int lxr_zone_suivant(const lx_v *h);
LXR void lxr_zone_courante(const lx_v *h, lx_v *ancienne);
LXR void lxr_zone_retablir(const lx_v *ancienne);
LXR void lxr_zone_condition(const lx_v *h, int64_t id);
LXR int64_t lxr_zone_condition_lue(const lx_v *h);

LXR char *lxr_lib_appeler(const char *procedure, const char *args_json);
LXR void lxr_lib_liberer(char *s);
LXR const char *lxr_lib_erreur(void);
LXR void lxr_lib_relacher(void);
LXR void lxr_lib_entrer(void);
LXR void lxr_lib_sortir(void);

/* opérateurs (ordre de BinOp, lexis/core.nim) */
enum { LX_OP_ADD, LX_OP_SUB, LX_OP_MUL, LX_OP_DIV, LX_OP_MOD, LX_OP_POW, LX_OP_CONCAT };

/* ------------------------------------------------------------------ état du programme */

extern LX_TLS lx_cadre *lx_sommet;     /* cadre de la procédure compilée en cours (par fil) */
extern LX_TLS int lx_profondeur;
extern int lx_profondeur_max;
extern const unsigned char *lx_arret;  /* drapeau d'arrêt de l'interpréteur */
extern int lx_meta_ok;                 /* disposition des tables vérifiée : chemins rapides */
extern int lx_offset_meta;

/* ------------------------------------------------------------------ copie, déplacement */

static inline int lx_tas(const lx_v *v) { return v->genre >= LX_CHA; }

/* copie des octets utiles (évite les copies de 24 octets, lentes à relire) */
static inline void lx_brut(lx_v *d, const lx_v *s) {
  d->genre = s->genre;
  if (s->genre == LX_CHA) d->s = s->s; else d->i = s->i;
}

static inline void lx_vider(lx_v *v) {
  if (LX_RARE(v->genre >= LX_CHA)) lxr_detruire(v);
  v->genre = LX_NUL;
}
static inline void lx_affecter(lx_v *d, const lx_v *s) {     /* d = copie de s */
  if (LX_PROBABLE(d->genre < LX_CHA && s->genre < LX_CHA)) { d->genre = s->genre; d->i = s->i; return; }
  if (d == s) return;
  if (s->genre == LX_CHA && (s->s.p == NULL || (s->s.p->cap & LX_LITTERAL))) {
    if (d->genre >= LX_CHA) lxr_detruire(d);
    lx_brut(d, s);                                            /* chaîne littérale : partagée */
    return;
  }
  lxr_copier(d, s);
}
static inline void lx_deplacer(lx_v *d, lx_v *s) {             /* d = s ; s devient nul */
  if (d == s) return;
  if (LX_RARE(d->genre >= LX_CHA)) lxr_detruire(d);
  lx_brut(d, s);
  s->genre = LX_NUL;
}
static inline void lx_ent(lx_v *d, int64_t x) { if (LX_RARE(d->genre >= LX_CHA)) lxr_detruire(d); d->genre = LX_ENT; d->i = x; }
static inline void lx_dec(lx_v *d, double x) { if (LX_RARE(d->genre >= LX_CHA)) lxr_detruire(d); d->genre = LX_DEC; d->n = x; }
static inline void lx_log(lx_v *d, int b) { if (LX_RARE(d->genre >= LX_CHA)) lxr_detruire(d); d->genre = LX_LOG; d->i = 0; d->b = (uint8_t)(b != 0); }
static inline void lx_nul(lx_v *d) { lx_vider(d); }

static inline int lx_vrai(const lx_v *v) {
  return !(v->genre == LX_NUL || (v->genre == LX_LOG && !v->b));
}
static inline int lx_num(const lx_v *v) { return v->genre == LX_ENT || v->genre == LX_DEC; }
static inline double lx_flt(const lx_v *v) { return v->genre == LX_ENT ? (double)v->i : v->n; }

/* ------------------------------------------------------------------ arithmétique */

#define LX_WRAP_ADD(a, b) ((int64_t)((uint64_t)(a) + (uint64_t)(b)))
#define LX_WRAP_SUB(a, b) ((int64_t)((uint64_t)(a) - (uint64_t)(b)))
#define LX_WRAP_MUL(a, b) ((int64_t)((uint64_t)(a) * (uint64_t)(b)))

static inline int lx_add(lx_v *d, const lx_v *a, const lx_v *b) {
  if (LX_PROBABLE(a->genre == LX_ENT && b->genre == LX_ENT)) { lx_ent(d, LX_WRAP_ADD(a->i, b->i)); return 0; }
  if (lx_num(a) && lx_num(b)) { lx_dec(d, lx_flt(a) + lx_flt(b)); return 0; }
  return lxr_arith(LX_OP_ADD, a, b, d);
}
static inline int lx_sub(lx_v *d, const lx_v *a, const lx_v *b) {
  if (LX_PROBABLE(a->genre == LX_ENT && b->genre == LX_ENT)) { lx_ent(d, LX_WRAP_SUB(a->i, b->i)); return 0; }
  if (lx_num(a) && lx_num(b)) { lx_dec(d, lx_flt(a) - lx_flt(b)); return 0; }
  return lxr_arith(LX_OP_SUB, a, b, d);
}
static inline int lx_mul(lx_v *d, const lx_v *a, const lx_v *b) {
  if (LX_PROBABLE(a->genre == LX_ENT && b->genre == LX_ENT)) { lx_ent(d, LX_WRAP_MUL(a->i, b->i)); return 0; }
  if (lx_num(a) && lx_num(b)) { lx_dec(d, lx_flt(a) * lx_flt(b)); return 0; }
  return lxr_arith(LX_OP_MUL, a, b, d);
}
static inline int lx_div(lx_v *d, const lx_v *a, const lx_v *b) {
  if (a->genre == LX_ENT && b->genre == LX_ENT) {
    int64_t x = a->i, y = b->i;
    if (LX_RARE(y == 0)) return lxr_erreur("division par zéro");
    if (y == -1) { lx_ent(d, LX_WRAP_SUB(0, x)); return 0; }
    if (x % y == 0) { lx_ent(d, x / y); return 0; }
    lx_dec(d, (double)x / (double)y);
    return 0;
  }
  if (lx_num(a) && lx_num(b)) {
    double y = lx_flt(b);
    if (LX_RARE(y == 0)) return lxr_erreur("division par zéro");
    lx_dec(d, lx_flt(a) / y);
    return 0;
  }
  return lxr_arith(LX_OP_DIV, a, b, d);
}
static inline int lx_mod(lx_v *d, const lx_v *a, const lx_v *b) {
  if (a->genre == LX_ENT && b->genre == LX_ENT) {
    int64_t x = a->i, y = b->i;
    if (LX_RARE(y == 0)) return lxr_erreur("modulo par zéro");
    if (y == -1) { lx_ent(d, 0); return 0; }
    int64_t r = x % y;
    if (r != 0 && ((r < 0) != (y < 0))) r += y;
    lx_ent(d, r);
    return 0;
  }
  if (lx_num(a) && lx_num(b)) {
    double x = lx_flt(a), y = lx_flt(b);
    if (LX_RARE(y == 0)) return lxr_erreur("modulo par zéro");
    lx_dec(d, x - floor(x / y) * y);
    return 0;
  }
  return lxr_arith(LX_OP_MOD, a, b, d);
}
static inline int lx_pow(lx_v *d, const lx_v *a, const lx_v *b) {
  if (lx_num(a) && lx_num(b)) { lx_dec(d, pow(lx_flt(a), lx_flt(b))); return 0; }
  return lxr_arith(LX_OP_POW, a, b, d);
}
static inline int lx_concat(lx_v *d, const lx_v *a, const lx_v *b) {
  return lxr_arith(LX_OP_CONCAT, a, b, d);
}
static inline int lx_neg(lx_v *d, const lx_v *a) {
  if (a->genre == LX_ENT) { lx_ent(d, LX_WRAP_SUB(0, a->i)); return 0; }
  if (a->genre == LX_DEC) { lx_dec(d, -a->n); return 0; }
  return lxr_negation(a, d);
}

/* ------------------------------------------------------------------ comparaisons */

static inline int lx_chaine_cmp(const lx_v *a, const lx_v *b) {
  int64_t la = a->s.lon, lb = b->s.lon;
  int64_t m = la < lb ? la : lb;
  int c = m > 0 ? memcmp(a->s.p->donnees, b->s.p->donnees, (size_t)m) : 0;
  if (c != 0) return c;
  return la < lb ? -1 : (la > lb ? 1 : 0);
}

/* égalité (=) : r reçoit 0 ou 1 */
static inline int lx_eg(const lx_v *a, const lx_v *b, int *r) {
  if (a->genre == b->genre) {
    switch (a->genre) {
      case LX_NUL: *r = 1; return 0;
      case LX_LOG: *r = a->b == b->b; return 0;
      case LX_ENT: *r = a->i == b->i; return 0;
      case LX_DEC: *r = a->n == b->n; return 0;
      case LX_CHA: *r = a->s.lon == b->s.lon && (a->s.lon == 0 || memcmp(a->s.p->donnees, b->s.p->donnees, (size_t)a->s.lon) == 0); return 0;
      case LX_PROC: *r = a->r == b->r; return 0;
      default:
        if (a->r == b->r) { *r = 1; return 0; }
        return lxr_egal(a, b, r);                         /* __eq */
    }
  }
  if (a->genre == LX_ENT && b->genre == LX_DEC) { *r = (double)a->i == b->n; return 0; }
  if (a->genre == LX_DEC && b->genre == LX_ENT) { *r = a->n == (double)b->i; return 0; }
  *r = 0;
  return 0;
}
/* a < b (ou_egal : a <= b) */
static inline int lx_inf(const lx_v *a, const lx_v *b, int ou_egal, const char *texte, int *r) {
  if (LX_PROBABLE(a->genre == LX_ENT && b->genre == LX_ENT)) { *r = ou_egal ? a->i <= b->i : a->i < b->i; return 0; }
  if (lx_num(a) && lx_num(b)) { double x = lx_flt(a), y = lx_flt(b); *r = ou_egal ? x <= y : x < y; return 0; }
  if (a->genre == LX_CHA && b->genre == LX_CHA) { int c = lx_chaine_cmp(a, b); *r = ou_egal ? c <= 0 : c < 0; return 0; }
  return lxr_inferieur(a, b, ou_egal, texte, r);
}

/* ------------------------------------------------------------------ tables (chemins rapides) */

static inline lx_liste *lx_liste_de(const lx_v *t) { return (lx_liste *)t->r; }
static inline void *lx_meta_de(const lx_v *t) { return *(void **)((char *)t->r + lx_offset_meta); }

/* d = o[k] */
static inline int lx_lire_ent(const lx_v *o, int64_t k, lx_v *d) {
  if (LX_PROBABLE(o->genre == LX_TAB && lx_meta_ok)) {
    lx_liste *l = lx_liste_de(o);
    if (k >= 1 && k <= l->lon) {
      const lx_v *e = &l->p->elems[k - 1];
      if (e->genre != LX_NUL) { lx_affecter(d, e); return 0; }
    }
  }
  return lxr_index_ent(o, k, d);
}
static inline int lx_lire(const lx_v *o, const lx_v *k, lx_v *d) {
  if (k->genre == LX_ENT) return lx_lire_ent(o, k->i, d);
  return lxr_index(o, k, d);
}
/* o[k] = v */
static inline int lx_ecrire(const lx_v *o, const lx_v *k, const lx_v *v) {
  if (LX_PROBABLE(o->genre == LX_TAB && k->genre == LX_ENT && v->genre != LX_NUL && lx_meta_ok)) {
    lx_liste *l = lx_liste_de(o);
    int64_t i = k->i;
    if (i >= 1 && i <= l->lon) {
      lx_v *e = &l->p->elems[i - 1];
      if (lx_meta_de(o) == NULL || e->genre != LX_NUL) { lx_affecter(e, v); return 0; }
    }
  }
  return lxr_affecter_index(o, k, v);
}
/* #v */
static inline int lx_long(const lx_v *v, lx_v *d) {
  if (v->genre == LX_TAB && lx_meta_ok && lx_meta_de(v) == NULL) {
    lx_liste *l = lx_liste_de(v);
    if (l->lon > 0) { lx_ent(d, l->lon); return 0; }
  }
  return lxr_longueur(v, d);
}

/* ------------------------------------------------------------------ cadres et erreurs */

#define LX_ENTRER(pinfo)                                                              \
  lx_cadre lx_c_; lx_c_.info = &(pinfo); lx_c_.ligne = 0; lx_c_.prec = lx_sommet;     \
  lx_sommet = &lx_c_;                                                                 \
  if (LX_RARE(++lx_profondeur > lx_profondeur_max)) {                                 \
    lxr_erreur("profondeur d'appel maximale atteinte (récursion infinie ?)");          \
    lx_rc = 1; goto lx_fin;                                                           \
  }
#define LX_SORTIR() do { lx_sommet = lx_c_.prec; lx_profondeur--; } while (0)
#define LX_LIGNE(n) (lx_c_.ligne = (n))
#define LX_ARRET(err) do { if (LX_RARE(*lx_arret) && lxr_arret()) goto err; } while (0)

/* ------------------------------------------------------------------ chaînes littérales */

#define LX_CHAINE_LIT(nom, n, texte)                                                 \
  static const struct { int64_t cap; char d[(n) + 1]; } nom##_c = { (n) | LX_LITTERAL, texte }; \
  static const lx_v nom = { LX_CHA, { .s = { (n), (lx_charge *)&nom##_c } } }

/* ------------------------------------------------------------------ programme */

#if !defined(LX_PAS_DE_DEFINITIONS)
LX_TLS lx_cadre *lx_sommet = NULL;
LX_TLS int lx_profondeur = 0;
int lx_profondeur_max = 200;
const unsigned char *lx_arret = NULL;
int lx_meta_ok = 0;
int lx_offset_meta = 80;
static lx_cadre *lx_sommet_fn(void) { return lx_sommet; }

/* Dossier du programme (exécutable, ou bibliothèque si biblio) : calculé ici par le
   système, chemin absolu sans le nom du fichier. */
#if defined(_WIN32)
#  ifndef WIN32_LEAN_AND_MEAN
#    define WIN32_LEAN_AND_MEAN
#  endif
#  include <windows.h>
static int lx_dossier_programme(char *buf, size_t n, int biblio) {
  wchar_t w[4096]; HMODULE m = NULL;
  if (biblio) GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                                 (LPCWSTR)(void *)&lx_dossier_programme, &m);
  DWORD k = GetModuleFileNameW(m, w, 4096);
  if (k == 0 || k >= 4096) return 0;
  if (!WideCharToMultiByte(CP_UTF8, 0, w, -1, buf, (int)n, NULL, NULL)) return 0;
  char *p = strrchr(buf, '\\'); char *q = strrchr(buf, '/');
  if (q > p) p = q;
  if (!p) return 0;
  *p = 0;
  return 1;
}
#else
#  include <limits.h>
#  include <stdlib.h>
#  include <dlfcn.h>
#  include <unistd.h>
#  if defined(__APPLE__)
#    include <mach-o/dyld.h>
#  endif
static int lx_dossier_programme(char *buf, size_t n, int biblio) {
  char brut[PATH_MAX], vrai[PATH_MAX];
  brut[0] = 0;
  if (biblio) {
    Dl_info info;
    if (!dladdr((void *)&lx_dossier_programme, &info) || !info.dli_fname) return 0;
    strncpy(brut, info.dli_fname, sizeof brut - 1); brut[sizeof brut - 1] = 0;
  } else {
#  if defined(__APPLE__)
    uint32_t t = sizeof brut;
    if (_NSGetExecutablePath(brut, &t) != 0) return 0;
#  else
    ssize_t k = readlink("/proc/self/exe", brut, sizeof brut - 1);
    if (k <= 0) return 0;
    brut[k] = 0;
#  endif
  }
  if (!realpath(brut, vrai)) return 0;
  char *p = strrchr(vrai, '/');
  if (!p) return 0;
  *p = 0;
#  if defined(__APPLE__)
  /* application macOS (.app) : les données sont dans Contents/Resources */
  if (!biblio) {
    size_t l = strlen(vrai);
    const char *suffixe = "/Contents/MacOS";
    size_t k = strlen(suffixe);
    if (l > k && strcmp(vrai + l - k, suffixe) == 0) {
      char res[PATH_MAX];
      snprintf(res, sizeof res, "%.*s/Contents/Resources", (int)(l - k), vrai);
      if (access(res, F_OK) == 0) snprintf(vrai, sizeof vrai, "%s", res);
    }
  }
#  endif
  if (strlen(vrai) + 1 > n) return 0;
  strcpy(buf, vrai[0] ? vrai : "/");
  return 1;
}
#endif

/* Démarrage commun (exécutable et bibliothèque) ; principal : nom du fichier principal,
   rattaché au dossier du programme (données, base, lib/). */
static int lx_preparer(int argc, char **argv, const char *principal, int graphique, int biblio) {
  lxr_init_nim();
  if (lxr_abi() != LX_ABI || lxr_taille_valeur() != (int)sizeof(lx_v)) {
    fprintf(stderr, "runtime liblexisrt incompatible avec ce programme (API %d / %d)\n", lxr_abi(), LX_ABI);
    return 70;
  }
  if (graphique && !lxr_graphique()) {
    fprintf(stderr, "ce programme graphique a chargé le runtime console : il lui faut "
#if defined(_WIN32)
            "lexisrt-gui.dll"
#elif defined(__APPLE__)
            "liblexisrt-gui.dylib"
#else
            "liblexisrt-gui.so"
#endif
            " à côté de lui\n");
    return 71;
  }
  char chemin[4200];
  const char *p = principal;
  if (lx_dossier_programme(chemin, 4096, biblio)) {
#if !defined(_WIN32)
    if (!biblio && getenv("WDGUI_PATH") == NULL) setenv("WDGUI_PATH", chemin, 1);
#endif
    strcat(chemin, "/");
    strncat(chemin, principal, 100);
    p = chemin;
  }
  int rc = lxr_demarrer(argc, argv, p, LX_ABI, (int)sizeof(lx_v));
  if (rc) return rc;
  lxr_cadres(lx_sommet_fn);
  lx_arret = lxr_drapeau_arret();
  lx_offset_meta = lxr_offset_meta();
  lx_meta_ok = 1;
  return 0;
}
#endif

#ifdef __cplusplus
}
#endif
#endif
