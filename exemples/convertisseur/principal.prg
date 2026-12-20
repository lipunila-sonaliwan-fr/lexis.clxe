&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& Convertisseur : application graphique compilée par clxe (paquet interface)
&&   clxe exemples/convertisseur
ui = paquet("interface")
fen = ui.fenetre{titre = "Convertisseur compilé", largeur = 360, hauteur = 180}
saisie = fen:ajouter(ui.saisie{indication = "Montant en euros"})
resultat = fen:ajouter(ui.etiquette("", "centre"))
bouton = fen:ajouter(ui.bouton("Convertir", {defaut = vrai}))
bouton.surclic = @CONVERTIR
saisie.valeur = "100"
n = 0
&& ui.minuterie(200, @TOP, vrai)     && démonstration automatique : décommenter
ui.executer()
? "fin de la boucle, tops =", n

procedure CONVERTIR(ev)
  locale euros = nombre(saisie.valeur)
  resultat.valeur = chaine(euros * 1.08, 1, 2) + " $"
  ? "converti :", resultat.valeur, FIB(20)
retourner

procedure TOP(ev)
  n = ev.tops
  si n = 2
    CONVERTIR(nul)
  sinonsi n = 4
    fen:fermer()
  finsi
retourner

fonction FIB(k)
  si k < 2
    retourner k
  finsi
retourner FIB(k - 1) + FIB(k - 2)
