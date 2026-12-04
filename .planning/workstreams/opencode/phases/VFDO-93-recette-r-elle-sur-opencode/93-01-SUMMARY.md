# 93-01 SUMMARY — recette réelle sur OpenCode 2.4.4

**Statut** : gaps_found (OCED-29, 30, 31, 32, 34, 35 satisfaites ou satisfaites avec non mesurables nommés ; OCED-33 partielle ; OCED-36 hors de ce mandat).
HEAD de départ `306dbfb0`. Aucun fichier de code modifié ; seuls les cinq fichiers du dossier de phase 93 sont écrits.

## Ce qui a été fait
- **T1 bac et canal** : HOME/`XDG_*`/`OPENCODE_CONFIG_DIR` isolés ; R1 ; `opencode plugin add` sur la branche poussée (résolu au commit `306dbfb0`, 414 fichiers) ; `install.sh` téléchargé et joué (dry-run, pose, rejeu sans effet, retrait).
- **T2 lab, `/vf-init`, visibilité** : refus (question annulée, aucune écriture) puis acceptation (gsd-core 1.24.0 `--local`, `subagent_depth: 2`) ; visibilité relevée par l'API : 16 agents / 20 skills / 20 commandes avec le plugin seul, 52 / 92 / 92 avec gsd-core local.
- **T3 mesures** : R2, R6, R7, R15, R16 dans la topologie réelle `vibeflow` → `vf-coder` → `gsd-plan-checker`/`gsd-verifier` ; R3 à R5, R8 à R10, R14, R17, R18, R22 à R26 ; P92-H-03 ; `vf-model-probe --keep-lab` (rc 3, jamais un vert) ; garde du verrou de driver dans les deux sens.
- **T4 rapport** : `93-RECETTE.md` (verdict R1 à R26, sorties brutes, transcription de la mission), ce SUMMARY, `93-VERIFICATION.md`.

## Mission de bout en bout
`vibeflow` → `vf-coder` (skill `gsd-quick`, repli sur `gsd-plan-checker` ×2 puis `gsd-verifier`) → rapport typé `state="completed"` → témoin vérifié par le primaire → commit `60ab29b` dans le lab jetable. Garde de fin : une relance, bornée. Second scénario : verrou de driver tenu par la racine (le commit de l'enfant passe, `b49a0a9`), refus d'un tiers (`git commit` et `edit .planning/`), refus de `write .claude/agents/interdit.md`.

## Non mesurés (raison exacte dans 93-RECETTE.md §0)
`VENICE_API_KEY` et `OPENROUTER_API_KEY` absentes, aucun `auth.json` : R11, R12 (modèles cibles), R13, R19, R20, P92-H-02, P92-H-04. Quota du modèle gratuit épuisé en fin de recette (`provider.free-limit`) : R21 non rejouée, mission multi-étapes avec `vf-reviewer` et `vf-auditer` non jouée. Pas de TUI : R24 (entrée TUI) et R10 (côté TUI). Chemin « OpenCode absent » de `install.sh` non rejoué.

## Findings (à arbitrer par le manager, aucun corrigé ici)
F1 (moyenne) `vf-coder` ne peut dispatcher `gsd-planner` ni `gsd-executor` : la chaîne `gsd-quick`/`gsd-plan-phase`/`gsd-execute-phase` ne tourne qu'en repli (Phase 90, générateur). F2 la sonde classe un 429 du fournisseur en « harnais sale » (Phase 92, `vf-model-probe.mjs`). F3 octet NUL non filtré (Phase 91, conditionnel à R14 sous Venice). F4 résumé final contradictoire de `ensure-deps.sh`. F5 `opencode.json.vf-undo.json` et `~/.gsd/defaults.json`. F6 doc d'INSTALL : `/vf-init` est une entrée du TUI. F7 `.claude/` posé dans le lab (conforme OC-D-21).

## Écarts au plan
- Mission **courte** et non multi-étapes (P93-D-05) ; aucune étape `vf-reviewer`/`vf-auditer`.
- Pas de chercheur ni de plan-checker (économie de quota, consigne du mandat) ; plan léger unique.

## Cases à cocher (décrites, STATE/ROADMAP intouchés)
Phase 93 : critères de succès 1 (✓), 2 (✓), 3 (partiel), 4 (✓), 5 (hors mandat, nœud `pr`). OCED-29, 30, 31, 32, 34, 35 : à cocher ; OCED-33 : partielle ; OCED-36 : non traitée ici.

estimate: tokens 120000, tasks 4 (confidence low)
actuals: tasks 4 ; durée écoulée ≈ 90 min (18:14 à 19:45, horloge du poste, charge 40) ; tokens non mesurés par ce mandat.
