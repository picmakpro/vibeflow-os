---
quick_id: 261205-jho
description: Lot de correction ciblé fix-6 de la 46.1, avant le jalon 2 (G4′) — constats de l'audit de jointure des plans 06 à 10 et mutant MUT-EXT-8 cassé par le plan 10
mode: quick
---

# Quick 261205-jho — fix-6, lot de correction ciblé de la Phase 46.1

Autorité de périmètre : le mandat `vf-dev-manager-p461-reprise` (lot `fix-6`, décisions du manager P461-MGR-D-05, qui appliquent des décisions de phase déjà
consignées sans en créer : P461-D-02, P461-D-03, P461-D-04a). Worktree frère `.claude/worktrees/p461-fix6`, branche `gouvernance/p461-fix6` partie de
`1fa004e3` (`git rev-parse` et `merge-base --is-ancestor` vrais). Exécution séquentielle par un seul agent. Le plan 05 reste suspendu (P461-HEAD-D-02) : G4
`observe`, G4′ `observe`. STATE.md et ROADMAP.md ne sont pas touchés.

## Corrections (un commit chacune)

1. **H1, T-461-06-2** — budget global d'entrées examinées (`BORNE_ENTREES_G4P`) dans `_collecter_g4p` : un index gonflé est incomplet, donc jugé (P461-D-02).
2. **H2, T-461-07-1** — l'adhésion indéterminée est tranchée par lab (`_adhesion_g4p`), le projet est toujours examiné ; le cas sans lab adhérent garde son comportement et est tracé.
3. **Verrou** — `verrou_etat_g4p` : `LOCK_EX | LOCK_NB`, reprise bornée, erreur d'état tracée, décision inchangée (P461-D-04a).
4. **`sans_chemin`** — `file_path` et `notebook_path` n'entrent jamais dans la dérivation du lab pour SubagentHandback et SubagentStop.
5. **Listes du rejeu** — `NOMS_G6` et `NOMS_ECRITS_LUS` couvrent `g4p-etat.log` et `surveillance.log` (PROTEGES_G6 protège les deux).
6. **MUT-EXT-8** — re-ciblé sur le texte actuel de la condition E24b.
7. **Limites** — (bv) liens symboliques, (l) auto-réécriture de la définition, (ap) repli du hand-back ; texte des correctifs 1 à 3 dans (av), (bw), (by).

## Régime de preuve

Chaque correction : un cas rouge sur `1fa004e3`, vert ensuite, et un mutant qui le tue pour sa raison. Suites par l'outil `46.1-CONTROLES.sh suite … --duree-max=base`
(détachée si 3 × base > 10 min), une à la fois ; `test-planning-hook-registered.sh` lancée une fois, à la fin. Aucune édition de `46.1-CONTROLES.sh` ni de son `.sha256`.
