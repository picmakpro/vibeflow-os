---
phase: 93-recette-r-elle-sur-opencode
verified: 2026-12-04T19:50:00Z
status: gaps_found
score: 3/5 must-haves verified
re_verification: false
---

# Phase 93 : Recette réelle sur OpenCode. Vérification

**Objectif** : VibeFlow édition OpenCode mesuré sur un vrai OpenCode V2, installé par le canal documenté ; R1-R22 jouées ; mission de bout en bout ; livraison en PR.
**HEAD** : `306dbfb0` (branche `feat/opencode-edition`). Vérificateur : le même nœud que l'exécution (`exec-93`) : relecture adverse à prévoir par le manager.
**Preuves** : `93-RECETTE.md` (sorties brutes), bacs et bases de sessions dans `/private/tmp/claude-501/s/138798430517/scratchpad/exec-93/`.

## Critères de succès de la ROADMAP

| # | Critère | Statut | Preuve |
|---|---|---|---|
| 1 | OpenCode V2 ≥ 2.4 sur le poste ; commande d'installation et `opencode --version` consignés ; VibeFlow installé par `plugin add` ; agents, sous-agents, skills, commandes visibles | ✓ VERIFIED | `opencode v2.4.4` ; `plugin add` et `install.sh` joués sur la branche poussée ; API : 16 agents (dont `vibeflow` primaire), 17 skills et 16 commandes VibeFlow visibles. Restriction : la branche « machine sans OpenCode » de `install.sh` n'est pas rejouée. |
| 2 | R2, R6, R7, R15, R16 mesurées, commande + sortie brute ; chaque rouge → repli ou correctif | ✓ VERIFIED | Les cinq sont **vertes** (aucun repli, aucun correctif à reboucler) ; arbre de sessions, refus `VF-GARDE`, `gsd-quick` exécuté (§3). |
| 3 | Mission cadrage, plan, exécution par `vf-coder`, jugement par `vf-reviewer` et `vf-auditer`, gates verts ; transcription consignée | ⚠️ PARTIEL | Exécution par `vf-coder` + briques `gsd-*`, rapport typé `completed`, commit `60ab29b`, transcription consignée. **Non jouées** : cadrage/plan en DAG, `vf-reviewer`, `vf-auditer`, gates (choix P93-D-05 puis quota gratuit épuisé). Exécution `gsd-quick` en repli (F1). |
| 4 | Verdict pour chacune de R1 à R22 ; sans clé Venice ni OpenRouter, le dire et nommer les mesures bloquées | ✓ VERIFIED | `93-RECETTE.md` §4 : R1-R26 chacune avec verdict ; manque exact §0 (`VENICE_API_KEY`, `OPENROUTER_API_KEY`, aucun `auth.json`) ; bloquées : R11, R12, R13, R19, R20. |
| 5 | PR ouverte depuis `feat/opencode-edition`, CI verte, sans merge/tag/release | ⏭ HORS MANDAT | Nœud `pr` du manager. |

## Exigences

| OCED | Statut | Note |
|---|---|---|
| 29 | ✓ | R1, canal consigné |
| 30 | ✓ | `/vf-init` refus + acceptation (non interactif) ; visibilité relevée par l'API ; voie TUI non mesurable |
| 31 | ✓ | R2, R6, R7, R15, R16 vertes |
| 32 | ✓ avec non mesurables nommés | R1, R3-R5, R8-R10, R14, R17, R18, R21-R26 : mesurés ou partiels ; R11-R13, R19, R20 : clés |
| 33 | ⚠️ partielle | voir critère 3 |
| 34 | ✓ | `vf-model-probe` joué, `NON MESURÉ`, rc 3, variable nommée ; F2 (cause masquée) |
| 35 | ✓ | rapport dans le dossier de phase ; aucun correctif rebouclé donc aucune suite à rejouer |
| 36 | — | hors mandat |

## Findings ouverts (F1 à F7 de `93-RECETTE.md` §9)
F1 moyenne (Phase 90 : `gsd-planner`/`gsd-executor` non dispatchables par `vf-coder`) ; F2 à F6 basses ; F7 information. Aucun n'a été corrigé (mandat sans modification de code).

## Vérification humaine / suite
1. Rejouer, avec une clé Venice, R11-R13 et `vf-model-probe` (OCED-34) ; avec OpenRouter, R19-R20.
2. Rejouer R24 et R10 dans un TUI interactif.
3. Après quota rétabli (~6 h), jouer une mission multi-étapes avec `vf-reviewer` et `vf-auditer` (critère 3) et R21.
4. Trancher F1 : autoriser `gsd-planner`/`gsd-executor` à `vf-coder` (Phase 90) ou déclarer le repli.
