---
phase: 92-installation-providers-et-profils-de-mod-les
plan: 03
status: passed
requirements: [OCED-25]
commits: [3e904852]
---

# 92-03 — gate anti-clé (P92-D-13, OC-D-09)

## Livré
- `plugin/opencode/tools/check-no-api-key.sh` : univers `git ls-files plugin/opencode` (compté avant verdict), `--dir`/`--file` répétables, balayage awk seul sous `LC_ALL=C`, aucune expression d'intervalle, motifs assemblés dans `BEGIN`. Sortie `fichier:ligne:fournisseur`, valeur jamais imprimée. Codes 0 / 1 / 2 / 64.
- `plugin/opencode/tests/test-check-no-api-key.sh` : 46 assertions, 0 ko (5 fournisseurs, 4 génériques, 5 admises, 3 non admises, 5 valeurs courtes, SECRET par cas rouge, 8 codes, REEL, AUTO, MUTANT tué + témoin).

## Vérifs
- suite : `== résultat : 46 ok, 0 ko ==` (bash et /bin/bash).
- gate sur le module réel : rc 0 (373 fichiers suivis après commit) ; `--dir <vide>` : rc 2 ; auto-balayage gate + suite : rc 0.
- `check-machine-paths.sh` rc 0 ; `check-gate-touche.sh` DECLARE ; `check-ajout-retrait --strict` COUVERT.

## Déviations
- P92-D-03a : un seul commit pour les deux tâches (REEL, AUTO et MUTANT vivent dans le même fichier de suite que les cas de la tâche 1 ; les scinder aurait été artificiel).
- P92-D-03b : le gate a été écrit avant la suite (inverse du « rouge d'abord ») ; la preuve de sensibilité est portée par la suite (mutant openrouter tué, témoin intact rouge) et un bug réel (RSTART écrasé par `match()` dans `run()`, zhipu non détecté) a été attrapé par la suite puis corrigé.
- P92-D-03c : seuil Venice à 8 caractères (plan) contre 16 dans `KEY_PATTERNS` de `generator/lib/verify.mjs` : le gate est un sur-ensemble, jamais plus laxiste.

## Points ouverts
- `check-version-sync.sh` rougit sur le compteur « N suites » des README racine (196 vs 200 réel) : réalignement dévolu à 92-09 (plan).
- Les chemins `plugin/opencode/tools/` et `tests/` sont hors surface de `check-gate-touche` : aucun trailer posé.
