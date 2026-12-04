# 92-01 — SUMMARY

**Statut** : passed (OCED-22, moitié « scripts »). Exécuté en ligne par vf-coder (un premier exécuteur délégué est resté sans réponse : son travail sur disque a été relu, rejoué et repris).

## Constat I-90
- Commandes retenues : régénération `npm --prefix plugin/opencode run --silent generate` ; gate de dérive `npm --prefix plugin/opencode run --silent check:drift` (rc 0 à l'état de départ, rc 1 après modification des sources : `DERIVE manifest.json`, `scripts/ensure-deps.sh`, `scripts/gsd-run.sh` exclusivement).
- 3bis : HEAD de départ `03649163` ; `git diff de19669b HEAD` sur les deux scripts vide (aucun correctif de fix-90b/91 ne les a touchés). Référence des cas REFERENCE = script du HEAD de départ (copié au scratchpad avant modification).

## Réalisé
- `ensure-deps.sh` : `VF_RUNTIME` validé (claude, opencode, codex, kimi-code ; autre → 64), `--opencode`, layout OpenCode, filet #165, trois états inapplicables.
- `gsd-run.sh` : branche `opencode` seule ; défaut = base octet pour octet (9 scénarios REFERENCE ✓).
- Suites neuves : `test-ensure-deps-runtime.sh` (44 ok), `test-gsd-run-opencode.sh` (59 ok), mutants tués.
- dev-orchestrator v2.32.0 non publiée ; `dist/scripts/*` et `dist/manifest.json` régénérés, `check:drift` = 0.

## Preuves
- `test-gsd-run.sh` 30 ok / 0 ko, inchangé ; `test-dev-orchestrator.sh` inchangé (`git diff --quiet` rc 0).
- `test-dev-orchestrator.sh` : 440 OK / 6 KO. Contre-épreuve sur une extraction de `03649163` : 438 OK / 7 KO. KO identiques (T20, T28-C, T28-F, T31-B, T38(b)) = **pré-existants** (défaut d'index/agents d'origin/main). Seul T28-J (plafond de 3 s de la garde de lecture du générateur d'index, rc 137, charge machine 100+) est rouge côté HEAD et vert côté base : aucun fichier touché ici ne l'atteint, flake de charge ; en face, T14d (e)/(d) rouges côté base seulement.
- `check-version-sync.sh` : seuls `README.md`/`README.fr.md` « 196 suites ≠ 198 » rouges, attendu et déclaré (92-09 réaligne). `check-machine-paths.sh` rc 0.

## Décisions
- P92-D-19 : `VF_RUNTIME=codex|kimi-code` gardent le défaut (planifié), toute autre valeur 64.
