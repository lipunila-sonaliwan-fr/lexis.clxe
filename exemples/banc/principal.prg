&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& Banc d'essai : chaque fonction de fonctions.prg, chronométrée
MESURE("fib(27)    ", @FIB, 27)
MESURE("fibt(27)   ", @FIBT, 27)
MESURE("boucle     ", @BOUCLE, 3000000)
MESURE("bouclet    ", @BOUCLET, 3000000)
MESURE("flot       ", @FLOT, 3000000)
MESURE("flott      ", @FLOTT, 3000000)
MESURE("tables     ", @TABLES, 300000)
MESURE("chaines    ", @CHAINES, 300000)
MESURE("pourt      ", @POURT, 3000000)
MESURE("pour       ", @POUR, 3000000)

procedure MESURE(nom, f, n)
  locale t0 = systeme.horloge()
  locale r = appeler(f, n)
  locale dt = systeme.horloge() - t0
  ? nom, chaine(dt * 1000, 8, 1) + " ms", r
retourner

