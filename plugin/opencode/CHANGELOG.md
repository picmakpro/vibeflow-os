# CHANGELOG — opencode

## [v1.0.0] — non publiée (Phase 90)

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
