&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& Bonjour : programme console compilé par clxe
&&   clxe exemples/bonjour --executer Ada
parametres qui
SALUER(sisinon(qui = nul, "le monde", qui))
? "fib(30) =", FIB(30)

procedure SALUER(nom)
  ? "Bonjour " + nom + " !"
retourner

fonction FIB(n)
  si n < 2
    retourner n
  finsi
retourner FIB(n - 1) + FIB(n - 2)
