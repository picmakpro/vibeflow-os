# Mission 2026-12-03 → 2026-12-05 — VibeFlow édition OpenCode (jalon `opencode-v1.0`)

> Manager : `vf-dev-manager` (owner `vf-dev-manager-oc-20261203`), compartiment `opencode`, worktree
> `.claude/worktrees/opencode-edition`, branche `feat/opencode-edition`. Mode : autonomie complète, non supervisée
> (arbitrage Willy, `/vf-auto` session principale, 2026-12-03). DAG : `2026-12-03-opencode-edition.dag.json`.
> Trois coupures subies : quota API épuisé (429, nuit du 3 au 4), redémarrage du Mac (4 déc. ~12:44), incident de
> processus de mutation orphelins signalé par la session principale (4 déc. ~01:00) — chacune reprise par `takeover`
> tracé (STATE `### Decisions`, trailers `Fence:`).

## Plan de bataille (DAG)

recherche ×4 (OpenCode, inventaire VibeFlow, providers, modèles) → synthèse + panels (cible/canal, architecture) →
cadrage (DECISIONS.md) → roadmap (4 phases, 36 exigences OCED) → mesures précoces sur OpenCode 2.4.4 → plans 90/91/92
en parallèle → exec-90 → revue-90 → fix-90 → re-revue → exec-91 (∥ re-validation 92) → revue-91 ∥ audit-91 → fix-91
(+ harnais de mutation) → re-vérification → fix-91b → fix-90b → exec-92 → recette 93 (∥ juges 92) → fix-final →
juge final → fix-juge → rejeu local de la CI → fix-ci → PR.

## Recherche (sources primaires, voir `workstreams/opencode/research/`)

- `OPENCODE-EXTENSION.md` : OpenCode V2 (2.4.4, 2026-12-03) — plugins `setup(ctx)`, agents/commandes/skills, permissions
  ordonnées, sous-agents asynchrones, `experimental.subagent_depth`, outil `question`, canal `opencode plugin add`.
- `VIBEFLOW-DEPENDANCES.md` : 32 hooks, 37 agents, preset `dev-audite`, gsd-core 1.24.0 (`--opencode` tier 2).
- `PROVIDERS.md` : Venice natif (`venice`, `VENICE_API_KEY`), OpenRouter natif, directs (`zai`, `deepseek`, `moonshotai`),
  local (Ollama) ; catalogue Venice lu (136 modèles texte).
- `MODELES-PAR-ROLE.md` : benchmarks datés (Terminal-Bench 2.1, τ²-Bench), effet de l'abliteration, coûts.
- `MESURES-PRECOCES.md` : 12 mesures exécutées sur OpenCode 2.4.4 avant tout plan.

## Matrice de faisabilité

Voir `workstreams/opencode/DECISIONS.md` §3 (31 primitives : tel quel / réimplémenté / impossible + parade). Résumé :
tel quel — skills, commandes, `CLAUDE.md`, modèle par agent, providers, 22 gates bash ; réimplémenté — dispatch (async,
profondeur 2), rapport typé, hooks (plugin V2), permissions, mémoire d'agent (injection), verrou de driver (session
racine), conversion des agents ; impossible (parade déclarée) — `Stop` bloquant (relance bornée), `TaskStop`,
statusline, `memory: project` natif.

## Décisions (registre `OC-D-*`, `workstreams/opencode/DECISIONS.md`)

OC-D-01 OpenCode 2 seul · 02 canal `opencode plugin add github:…::path:plugin/opencode` + `/vf-init` · 03 module
autonome `plugin/opencode/`, `dist/` généré et committé · 04 topologie aplatie (primaire `vibeflow`, profondeur 2) ·
05/16 pont de hooks V2 propre, session racine · 06 convertisseur VibeFlow · 07 profils par rôle, Venice par défaut,
orchestrateur `venice/glm-5-3-flash-uncensored` sous recette · 08 surcharge en une ligne (`agents.<id>.model`) ·
09 clés jamais dans le dépôt · 10 sonde d'adoption · 11 périmètre `dev-audite` · 12 mémoire d'agent · 13 PR sans
merge/tag/release · 14 phases 90-93 · 15 chaîne design aplatie · 17 `subagent` jamais `task` · 18 rapport sur
`state="completed"` · 19 `OPENCODE_SESSION_ID` · 20 index gsd non construit v1 · 21 chemins (actifs par
`$VF_OPENCODE_ROOT`) · 22 arbitrages re-revue 90 · 23 re-validation 92 · 24 liste blanche d'outils + harnais de
mutation · 25 findings de recette · 26 exception de fidélité de la copie générée.

## Livrables

- `plugin/opencode/` (418 fichiers) : générateur (`generator/`), `dist/` (9 agents dont le primaire `vibeflow`,
  17 skills, 16 commandes, références, 88 scripts), plugin V2 (`index.js`, `lib/`, `bridge/`), profils
  `profiles/{venice,openrouter,direct}.json`, `install.sh`, `tools/` (`vf-config.mjs`, `vf-model-probe.mjs`,
  `check-no-api-key.sh`, `check-profile-ids.sh`), docs `INSTALL.md` / `INSTALL.fr.md`, tests (`node --test` + bash).
- Hors module : `driver-lock.sh` (session racine OpenCode), `gsd-run.sh` et `ensure-deps.sh` (`VF_RUNTIME`),
  `check-artifact-fidelity.sh` (`--target opencode`), job CI `opencode-edition`, compteurs des README.
- Répartition des modèles (profil `venice`, défaut) : orchestrateur `venice/glm-5-3-flash-uncensored` (repli
  `venice/z-ai-glm-5-3`), codeur `venice/z-ai-glm-5-3`, juges `venice/deepseek-v4-pro-0813`, workers
  `venice/deepseek-v4-1-flash-1017`, titres `venice/mistral-small-3-2-24b-instruct` ; profils `openrouter` et `direct`.

## Preuves E6

Verdicts relayés des blocs typés des workers (verbatim dans leurs SUMMARY), commandes et sorties :

| Verdict | Commande | rc | Sortie | SHA |
|---|---|---|---|---|
| exec-90 | `gsd-verifier` Phase 90 | 0 | passed 5/5 critères, OCED-01..10 | aede77e7 |
| exec-91 | `gsd-verifier` Phase 91 | 0 | passed 14/14 | a3b44b09 |
| fix-91 | `VF_MUTATION=1 CI=true bash plugin/opencode/tests/test-plugin-v2.sh` | 0 | 389 tests, 389 pass ; puis `pgrep -f 'vf-mu[t]-\|vf[v]-' \| wc -l` = 0 et 0 dossier temporaire | 38cdbb1b |
| fix-91 | `bash plugin/conductor/scripts/tests/test-driver-lock.sh` (sans variable OpenCode) | 0 | 255 PASS / 0 FAIL | 38cdbb1b |
| exec-92 | `gsd-verifier` Phase 92 | 0 | 4/5 critères, 5ᵉ reporté en recette | 306dbfb0 |
| exec-93 | `opencode plugin add 'github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode'` (config isolée) | 0 | plugin installé, 414 fichiers résolus à 306dbfb0 | 306dbfb0 |
| exec-93 | `opencode run --agent vibeflow --format json …` (lab jetable, modèle gratuit) | 0 | vibeflow → vf-coder → gsd-plan-checker/gsd-verifier, `<background-result state="completed">`, commit 60ab29b dans le lab, 3 refus `VF-GARDE` | 306dbfb0 |
| juge-final | revue + sécurité ciblées | 0 | passed, 0 bloquant, 10 mineurs (corrigés par fix-juge) | abf231a3 |
| ci-local | job `opencode-edition` rejoué (`bash -e`, HOME jetable) | 0 | 6/6 étapes, `node --test` 594 tests / 0 échec, ~672 s | abf231a3 |
| fix-ci | `node --test` du job `opencode-edition` (mut-* exclus) + `test-check-description-fidelity.sh` T2 | 0 | 599 tests / 0 échec ; T2 vert, gate « PASS — 131 fichiers, 0 violation » | e5861ba4 |
| ci-local | `test-dev-orchestrator.sh` head vs base, `comm` des KO | 1/1 | 4 KO identiques des deux côtés (T20, T28-C, T28-F, T28-J), pré-existants | abf231a3 / de19669b |

## Recette réelle (Phase 93, `phases/VFDO-93-*/93-RECETTE.md`)

Mesurés sur OpenCode 2.4.4 : R1-R9, R15-R18, R22, R23, R25 (+ P92-H-03). Partiels : R10, R14, R24, R26 (pas de TUI
interactif, quota gratuit épuisé). **Non mesurables faute de clé** : R11, R12, R13, R19, R20, P92-H-02, P92-H-04
(`VENICE_API_KEY`, `OPENROUTER_API_KEY` absentes, aucun `auth.json`). Mission de bout en bout : partielle (cycle court
dispatch → code → test → commit → garde ; pas de mission multi-étapes avec juges, quota gratuit épuisé).

## État de la CI

CI GitHub bloquée par la facturation du compte `picmakpro` (jobs tombant en 2-3 s, « account is locked due to a billing
issue », signalé par la session principale). Critère retenu : **rejeu local vert + CI bloquée par la facturation**.
Rouges pré-existants sur `origin/main` : `check-agents --strict` MANIFESTE-PERIME (PR gouvernance séparée), index
gsd-capabilities périmé face au moteur 1.24.0 (T28-C/F), cockpit (délais), `test-product-team-bundle`.

## PR

PR #263 (`feat/opencode-edition` → `main`), https://github.com/picmakpro/vibeflow-os/pull/263 — ouverte le 2026-12-05,
sans merge, tag ni release. Checks GitHub : tous en échec en 2 s, annotation constatée sur le job « Gates de qualité » :
« The job was not started because your account is locked due to a billing issue. »

## Manques et limites

- Aucune clé Venice/OpenRouter : défauts de modèles non éprouvés en appel d'outils (R12) ; l'orchestrateur non censuré
  reste « sous recette » — `vf-model-probe` permet à Willy de le mesurer avec sa clé et de basculer en une ligne.
- Pas de TUI interactif : confirmation de `/vf-init`, `question` côté TUI non mesurées.
- Suites lourdes `driver-lock-ws`, job `tests-mutants` et 32 suites cockpit non concluables sous 600 s sur ce poste chargé.
- `replay-ci-jobs.sh` obsolète depuis la Phase 65 (à mettre à jour, hors mission).
- Un juge a écrit une note de mémoire dans le checkout principal (`.claude/agent-memory/vf-auditer/`) : non touché par
  la mission (le checkout portait déjà des modifications d'autres sessions).

## Coût (décompte sur les mandats émis)

Dispatches : 4 chercheurs, 1 synthétiseur, 2 panels, 1 roadmapper, 1 sonde précoce, 3 planificateurs (vf-coder),
2 re-validations de plans, 1 révision de plans (+ 1 reprise), 3 exécutions de phase, 6 corrections ciblées (+ 1
reprise), 1 recette, 7 juges (revue/audit/re-revue/re-vérification/juge final ; 2 restés muets), 1 rejeu CI, 1 fix CI.
154+ commits sur la branche. Jetons : non mesurés par la mission (aucun `actuals:` rendu par les briques).
