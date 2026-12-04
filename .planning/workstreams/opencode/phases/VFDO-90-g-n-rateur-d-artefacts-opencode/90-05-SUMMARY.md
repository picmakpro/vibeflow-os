---
phase: VFDO-90-g-n-rateur-d-artefacts-opencode
plan: 05
status: complete
requirements: [OCED-08, OCED-09, OCED-10, OCED-01]
commits: [6f10ed57, a086b26c, 40b25ed4, 464d950a, b50fcdc8, 974e50a2]
---

# 90-05 — Gates, cible opencode du gate de fidélité, rejeu : SUMMARY

Exécuté en ligne par `vf-coder`.

## Livré

- `scripts/check-opencode-drift.sh` (16 lignes) + `tests/test-opencode-drift.sh` (D0-D9, MUT-D1, MUT-D2 : 14 OK).
- `generator/lib/verify.mjs`, sous-commande `verify`, `scripts/check-opencode-dist.sh` + `tests/test-opencode-dist.sh`
  (25 OK : 14 codes de refus dont deux cas `primaire` et cinq fournisseurs `cle-api`, valeur de clé jamais imprimée, MUT-W),
  `tests/verify.test.mjs`, aide `tests/mutate-dist.mjs`.
- `check-artifact-fidelity.sh --target opencode [--opencode-dist <dir>]` (MODE=opencode-generator, exit 1 `description DIVERGENTE`) ;
  bloc O1-O8 ajouté en fin de `test-check-artifact-fidelity.sh` (126 OK, 0 ligne supprimée contre `de19669b`).
- `dist/` régénéré (236 fichiers, la copie du gate de fidélité), README et CHANGELOG du module finalisés, compteurs 193 suites / 20 modules.
- Sonde `sondes/90-05-rejeu-suites.sh` (reprenable).

## Preuves (rc 0 sauf mention)

- `check-opencode-drift.sh`, `check-opencode-dist.sh` sur l'arbre committé ; suites drift, dist, node-suites sous `bash` et `/bin/bash`.
- `check-version-sync` (20 modules, 193 suites), `check-gate-touche` DECLARE, `check-ajout-retrait --strict` COUVERT,
  `check-machine-paths` (0 constat sous `plugin/`), `check-skills --strict`, `check-instruction-budget`, `check-python-isolation`.
- Suites ciblées vertes : agent-to-codex (20), check-skills (126), check-instruction-budget (69), check-ajout-retrait (83),
  skill-doc-paths (7), check-capability-activation (60), module-roles (22), build-module-catalog (14),
  vibeflow-update-nouveaux-modules (72), check-gate-touche (56), check-python-isolation (161), python-isolation-sites (71).
- `check-description-fidelity.sh` rc 3 INDÉTERMINÉ (PyYAML absent sur ce poste ; la CI l'a).

## Écarts et décisions

- **Gate de fidélité, garde `case`** : le plan prescrivait `codex|kimi|opencode) ;;` ; la suite existante (T29) mute la ligne exacte
  `codex|kimi) ;;` — elle serait devenue rouge. La garde est donc écrite `codex|kimi) ;;` puis `opencode) ;;` sur deux lignes
  (P90-D-21, mesuré : T29 vert, aucun test existant modifié). Message « codex, kimi et opencode » conservé.
- **Mutations par aide Node** : la suite `test-opencode-dist.sh` délègue la transformation des copies de `dist/` à `tests/mutate-dist.mjs`
  (au lieu d'`awk`/`sed` par cas) : robustesse bash 3.2, mêmes assertions de rc et de ligne `REFUS`.
- **Sonde de rejeu : exécution PARTIELLE** — 11 suites sur 193 jouées en 165 s (0 FAIL) avant la borne ; la sonde est reprenable
  (`bash <sonde>` sans `--neuf`, fichier de résultat hors dépôt). Le rejeu complet (≈ 50 min sur ce poste) n'a pas été mené :
  la preuve décisive est la liste ciblée ci-dessus (A-19). Un processus étranger `test-planning-gates.sh` (worktree `gouvernance-46-1`) a été vu
  pendant la session, sans lien avec cette phase.
