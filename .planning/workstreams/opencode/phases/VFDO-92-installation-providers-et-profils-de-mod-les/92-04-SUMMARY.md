---
phase: 92-installation-providers-et-profils-de-mod-les
plan: 04
status: passed
requirements: [OCED-20, OCED-21]
commits: [3d72214a]
---

# 92-04 — amorce install.sh (P92-D-01..03)

## Livré
- `plugin/opencode/install.sh` : détection (absent, illisible, v1, v2-ancienne, v2-ok), installation V2 sous confirmation (brew, sinon curl dans un fichier mktemp, taille et sha256 montrés, seconde confirmation, `bash <fichier>`), `plugin add` idempotent lu dans `opencode.json(c)`, `--dry-run`, `--yes`, `--ref` validé, `--uninstall` (chaînes exactes, commande gsd-core affichée), codes 0/1/3/64. Bash 3.2 (`/bin/bash -n` rc 0).
- `plugin/opencode/tests/test-install-sh.sh` : 42 assertions (U1, R1, D1-D3, T1, V1, V2, I1-I5, P1 sous pty `python3 -I` borné 20 s, X1-X3, S1, FIN sans survivant).

## Vérifs
- suite : `== résultat : 42 ok, 0 ko ==` sous bash, /bin/bash et zsh.
- `--ref 'x;id' --dry-run` : rc 64. `check-machine-paths` 0, `check-python-isolation` 0, `check-no-api-key` 0 (373 fichiers), `check-gate-touche` DECLARE, `check-ajout-retrait --strict` COUVERT.
- mutant sans validation de --ref : 5 ko (tué). Mutant sans garde `has_hash_tool` : survit, équivalent (le repli `sha256_of` rend aussi 3 avant exécution).

## Déviations
- P92-D-04a : un seul commit pour les deux tâches (même couple de fichiers, cas des deux tâches écrits ensemble).
- P92-D-04b : suite écrite avec le script (pas de rouge d'abord) ; sensibilité prouvée par mutant.

## Points ouverts
- `check-version-sync.sh` rc 1 : compteur « N suites » des README racine, dévolu à 92-09 (préexistant, cf. 92-03).
- Aucun trailer Gate-Touche : chemins hors surface du gate.
