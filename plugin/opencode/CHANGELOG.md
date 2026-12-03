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
