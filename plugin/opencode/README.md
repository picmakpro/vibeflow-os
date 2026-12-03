# opencode — Édition OpenCode V2 de VibeFlow

> Module autonome qui porte VibeFlow sur OpenCode. Un générateur Node déterministe lit les sources Claude du
> preset `dev-audite` (lues, jamais écrites) et produit des agents, skills, commandes, références et scripts au
> format natif OpenCode V2, **générés et committés** sous `dist/`. Il s'installe par `opencode plugin add`,
> jamais par l'installeur Claude (`"proposable": false`).

**Version** : v1.0.0
**Type** : générateur + artefacts OpenCode générés

## Rôle

- `generator/` — convertisseur Node (Phase 90) : bibliothèques pures sous `generator/lib/`, configuration
  déclarative en JSON.
- `dist/` — artefacts générés et committés (agents, skills, commandes, références, scripts), arrivés avec les
  plans suivants de la Phase 90.
- `index.js` et `lib/` — plugin V2 sans étape de build (Phase 91) ; `profiles/` et `install.sh` (Phase 92).

## Bibliothèques du générateur

- `generator/lib/frontmatter.mjs` — `splitFrontmatter`, `rawDescriptionLine`, `fieldValue` : découpe du frontmatter
  avec les lignes brutes (la `description` est recopiée octet pour octet).
- `generator/lib/permissions.mjs` — `TOOL_TO_ACTION`, `parseToolsList`, `derivePermissions`,
  `formatPermissionsYaml`, `parsePermissionsYaml`, `evaluate`, `wildcardMatch` : dérivation `tools` vers
  `permissions` V2 ordonnées et évaluation « dernière règle gagnante ». Aucune action `task` n'est émise.
- `generator/lib/rewrite.mjs` — `loadRules`, `compileRewriter`, `rewriteText`, `needsNotice`, `assembleDocument`,
  `findResiduals`, `validateExceptions`, `checkExceptions` : réécrivain ordonné R1-R14, notices, comptage résiduel
  et contrôle des exceptions.
- `generator/lib/fsutil.mjs` — `cmpCodeUnits`, `safeJoin`, `sha256Hex`, `loadSnapshot`, `readTree`,
  `prepareOutDir`, `writeTree` : seule bibliothèque d'entrées-sorties.

## Configuration

- `generator/rules.json` — règles de réécriture R1-R14, déclencheurs de notice, jetons résiduels.
- `generator/topology.json` — `mode`, `hidden`, `steps` et cibles `subagent` par agent généré ; agents externes.
  Les `steps` sont des réglages de départ, à étalonner en recette (Phase 93).
- `generator/perimeter.json` — périmètre `dev-audite`, compositions, commandes synthétisées, exclusions.

## Tests

- `bash tests/test-opencode-node-suites.sh` — lance les `node --test` de `tests/*.test.mjs` (découverte par la CI).
- `npm --prefix plugin/opencode test` — même chose via `package.json`.

## Hors périmètre de la Phase 90

Plugin V2 et pont de hooks (Phase 91) ; installation, profils de modèles, gate anti-clé, documentation FR/EN et job
CI de l'édition (Phase 92) ; recette réelle (Phase 93).
