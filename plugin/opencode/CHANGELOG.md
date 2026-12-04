# CHANGELOG — opencode

## [v1.0.0] — non publiée (Phase 90)

### Correction ciblée fix-final (recette réelle de la Phase 93, OC-D-25) — non publiée

- F1 : `vf-coder` dispatche tous les agents `gsd-*` que lancent les skills de la chaîne de cycle (`gsd-planner`, `gsd-executor`,
  `gsd-advisor-researcher` s'ajoutent) ; liste déclarée dans `generator/topology.json` (`cycleChain`), `dist/` régénéré, profondeur ≤ 2
  tenue ; `tests/cycle-chain.test.mjs` échoue si un agent lancé par ces skills manque (relevé gsd-core 1.24.0 figé, refait en direct
  si gsd-core est installé). `gsd-debug-session-manager` reste exclu (il dispatche lui-même : profondeur 3).
- F2 : `vf-model-probe` rend « NON CONCLUANT : témoin indisponible (code, statut) » sur une erreur `provider.*` (429, quota), distincte
  de « harnais sale » ; « modèle indisponible » pour le modèle cible.
- F3 : le plugin purge l'octet NUL des sorties d'outil par `execute.after` (`lib/sanitize.js`), filtre préventif (issue OpenCode #58354).
- F5 : le registre d'annulation de `vf-config --project` est rangé sous `.opencode/` du lab ; l'écriture de gsd-core dans `~/.gsd/` est dite.
- F6/F7/R26 : documentation d'installation (FR et EN) — canal de `/vf-init` (TUI ou `POST /api/session/<id>/command`), `.claude/memory/`
  posé par la garde de début de session, deux limites v1 (agents de lab sous `.claude/agents` invisibles, skill de lab qui masque celui
  du plugin), section « Statut de la recette » (mesuré / non mesurable sans clé : R11-R13, R19, R20).
- F4 (script partagé `plugin/dev-orchestrator/scripts/ensure-deps.sh`) : le résumé final reflète l'état après application, aussi sous Claude Code.
- Aucune release racine (OC-D-13).

### Phase 92 — installation, fournisseurs et profils de modèles (non publiée)

- `install.sh` : amorce facultative (détection d'OpenCode, V2 ≥ 2.4 installée sous confirmation, `plugin add` idempotent,
  `--dry-run`, `--yes`, `--ref`, `--uninstall`, codes 0, 1, 3, 64) et sa suite.
- Profils `profiles/{venice,openrouter,direct}.json`, règles testées et `tools/check-profile-ids.sh` (hors CI).
- `tools/vf-config.mjs` (`models`, `depth`, `show`) et `tools/lib/jsonc.mjs` : écriture préservante et réversible de
  `agents.<id>.model` et de `experimental.subagent_depth: 2`.
- Gate anti-clé `tools/check-no-api-key.sh` et sa suite.
- Sonde `tools/vf-model-probe.mjs` : bac synthétique, recettes par rôle, six compteurs, verdicts ; un modèle sans clé est
  « NON MESURÉ », jamais un vert.
- Commandes natives `/vf-init`, `/vf-models`, `/vf-model-probe` (`native/commands/`) et étape `native` du générateur.
- Documentation d'installation `docs/INSTALL.fr.md` et `docs/INSTALL.md`, renvoi dans le README, suite de parité
  `tests/test-install-docs.sh` (blocs de code identiques, ensemble de limites égal à une liste unique, mutants du comparateur).
- Job CI `opencode-edition` (92-09).
- Hypothèses à mesurer en Phase 93 : P92-H-01 (variables posées par le plugin, close par constat), P92-H-02 (Venice coupe son
  prompt système), P92-H-03 (`agents.<id>.model` s'applique aux agents du plugin), P92-H-04 (épinglage OpenRouter honoré).
- Aucune release racine (OC-D-13).

### Correction ciblée fix-90b (re-revue de la Phase 90, OC-D-22)

- Texte généré : la négation sur le dispatch du head ne cite plus la bascule de rôle ; les fichiers de rôle cités se résolvent
  vers `references/opencode-roles/<rôle>.md` (plus de `AGENT.md` ni de `vibeflow/<rôle>.md`) ; cascade `$S` : `${VF_OPENCODE_ROOT}/dist/scripts`
  d'abord ; candidat 3 de `gsd-run` et marqueur `.vibeflow-target` alignés sur ce que lisent les scripts ; plus de réveil par message
  ni de `Task` comme outil de dispatch ; constat de profondeur attribué à Claude Code et mesure OpenCode citée.
- Gate de forme : familles `labData` bornées (`chemin-donnee`), `commands` retirée (aucun lecteur), nouveaux refus `citation-fichier`,
  `cascade-ordre`, `dispatch-task`, `sonde-claude`, `notation-role` (23 refus nommés) ; mutants dans `test-opencode-dist.sh`,
  bornés (chacun ne produit que son refus). Le rôle `dev-manager` ne réveille plus un worker coupé (aligné sur le Pattern G) ;
  plus de `subagent(...)`/`subagent` ni de « sous-agent subagent » ; cascade de vf-update recousue.
- Agents sans contrat propre (`skill-creator`, `vibeflow-conductor`, `vibeflow-validator`) : schéma de base explicite
  (`end-contract-base.md`, drapeau `contratBase`). Limite OC-D-22 (c) déclarée au README.

### Correction ciblée fix-91 (revue et audit sécurité de la Phase 91, OC-D-24)

- Liste blanche d'outils, normalisation, `patch` éclaté par fichier, `automation_create` d'action `shell`/`code`, `execute`,
  `generate_image` et MCP refusés par défaut, `VF_ALLOW_TOOLS` ; `cwd` effectif du shell transmis aux gardes, `cwd` hors projet et
  `program` non shell refusés ; chemins relatifs résolus contre le dossier de la session ; catalogue des 28 outils en fixture.
- Mémoire d'agent confinée (fichier régulier, aucun lien suivi) et plafonnée à 20000 caractères.
- `driver-lock.sh` : `VF_SESSION_ID` validé et refus sans id valide sous OpenCode ; Claude Code inchangé.
- Index de sessions : relecture à chaque écriture, dossier privé exigé. Notes et violations plafonnées, hooks attendus,
  `deps.paths` réservé aux tests, `experimental.idle` filtré par racine.
- Harnais de mutation : délai par mutant, groupe de processus, nettoyage garanti, concurrence ≤ 2 ; `test-plugin-v2.sh` exclut les
  `mut-*` par défaut (`VF_MUTATION=1` pour les jouer).

**Nouveau module** — édition OpenCode V2 de VibeFlow (jalon opencode-v1.0). Aucune release n'est déclenchée avant la
décision du jalon (`CLAUDE.md`, « Quand publier »).

- Squelette : `package.json` (ESM, aucune dépendance), `VERSION`, `module.json` (`proposable: false`), `README.md`.
- Bibliothèques pures du générateur sous `generator/lib/` : `frontmatter.mjs` (frontmatter à lignes brutes),
  `permissions.mjs` (dérivation `tools` → `permissions` V2, évaluation « dernière règle gagne », jamais d'action `task`),
  `rewrite.mjs` (réécrivain ordonné R1-R14, notices, comptage résiduel, exceptions), `fsutil.mjs` (seul module d'E/S).
- Configuration déclarative sous `generator/` : `rules.json`, `topology.json`, `perimeter.json`.
- Enveloppe de tests `tests/test-opencode-node-suites.sh` : lance les `node --test` du module en CI, sans toucher
  `.github/workflows/ci.yml`.
- Générateur exécutable (`generator/cli.mjs` : `generate`, `check-drift`, `verify`, `convert`), orchestrateur `build.mjs`,
  manifeste `dist/manifest.json`, 13 exceptions résiduelles déclarées.
- `dist/` généré et committé : 9 agents (primaire `vibeflow` de 219 lignes, 8 sous-agents à profondeur 2), 17 skills,
  13 commandes, 30 références, 88 scripts copiés à plat.
- Gates `check-opencode-drift.sh` et `check-opencode-dist.sh` avec leurs suites à mutations ; cible `opencode` de
  `check-artifact-fidelity.sh`.
- Règle R13 : `CLAUDE_CODE_SESSION_ID` devient `OPENCODE_SESSION_ID` (OC-D-19).
- Corrections de la revue de la Phase 90 (nœud fix-90) :
  - S3 : le gate de forme évalue l'effet final des permissions de `dist/agents/*.md` contre la source (refus
    `permission-effet`) ;
  - S1 et S5 : un rôle composé se bascule, il ne se dispatche pas (règles `R7-<rôle>`, refus `dispatch-role`) ; `R14`
    éclatée en quatre notations distinctes (`vibeflow/head`, `vibeflow/dev-manager`, `vibeflow/design-head`,
    `vibeflow/design-manager`) ; note de modèle renvoyée au profil (OC-D-08) ;
  - S2 et S7 : le contrôle de profondeur porte sur l'outil `subagent`, plus de sonde `ToolSearch`, de « outil `Agent` »
    ni d'ordre d'arrêt de tâche ; `remontée à la session principale` remplace le faux appel `fin-de-tour(main)` ;
  - S6 : le contrat de fin générique renvoie au bloc typé du contrat propre de l'agent, champs additionnels inclus ;
  - S4 (OC-D-21) : actifs par `${VF_OPENCODE_ROOT}/dist/…`, données du lab inchangées, refus `chemin-actif` et
    `chemin-donnee` ; douze exceptions résiduelles (la règle `.claude/` → `.opencode/` a disparu) ;
  - S10 : limites déclarées (`shell allow` contourne `edit deny` ; normalisation des chemins non mesurée).
