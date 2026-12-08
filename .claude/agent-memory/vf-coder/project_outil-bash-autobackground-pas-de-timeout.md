---
name: outil-bash-autobackground-pas-de-timeout
description: Sur ce poste le shell n'a pas `timeout` et l'outil Bash passe en arrière-plan après 180 s ; comment attendre un rejeu détaché sans sleep ni double lancement
metadata:
  type: project
---

`timeout` n'existe pas (code 127) ; un `until` bloquant de plus de 180 s est basculé en tâche de fond (le résultat arrive par notification, pas en sortie).

**Why:** un `sonder` ou une boucle d'attente rendue en arrière-plan reste vivante après la fin du tour (« fin de tour inerte »), et lancer plusieurs boucles en parallèle sur le même dossier les fait toutes répondre d'un coup.

**How to apply:** attendre un rejeu détaché par UNE boucle `until [ -f <dossier>/fin.txt ] || [ $i -ge 33 ]; do sleep 5; …` bornée à ~165 s par appel, un appel à la fois ; lire `fin.txt`/`debut.txt` du dossier de détachement pour la durée ; un `sonder` rendu code 2 (en cours) au ras de la borne n'est pas un échec : re-sonder une fois la `fin.txt` posée. Traces de mutants : l'outil n'imprime que le bilan, `--montre` ou une section isolée (`VF_*_SECTIONS`) les montre.
