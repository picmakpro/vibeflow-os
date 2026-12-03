---
phase: VFDO-91-plugin-v2-pont-de-hooks-et-session-racine
plan: 03
status: complete
requirements: [OCED-11, OCED-19]
---

# 91-03 — table de pont des hooks et enregistrement par transforms

Livré : `bridge/build-hooks-bridge.mjs` + `bridge/hooks-bridge.json` (32 entrées, générée, `--check` vert), `lib/bridge-table.js`,
`lib/register.js`, helper de test `helpers/fixture-dist.mjs` (fixture `dist/` en `mkdtemp`, ajouté au plan), suites `bridge`,
`mut-bridge`, `register`, `mut-register` (27 tests avec `imports`, 0 annulé, 0 ignoré). `check-machine-paths.sh` vert.

## Les 32 entrées par genre

`pretool` 5 (`guard-agent-write`, `guard-driver-lock`, `guard-read-registres`, `guard-bash-registres`, `guard-file-size`),
`sessionstart` 22 (conductor 8, consolidator 3, dev-orchestrator 6, infrastructure-audit 1, planning-core 4), `stop` 2
(`guard-fin-de-geste`, `guard-planning-updated`), `unbridged` 3 (`post-edit-reindex`, `planning-task-context`, `archive`, chacune avec son motif).
La fermeture `dev-audite` compte 10 modules ; quatre n'ont pas de `hooks.json` (audit-architecture, design-orchestrator, skill-creator, validator).

## Décisions du coder

- **Sens de `tolerant`** : vrai quand un ` || true` final a été retiré ; le plan 91-06 le lit comme Claude (code non nul absorbé,
  stdout conservé ; délai, interpréteur ou script absent restent des échecs déclarés).
- **Corps des commandes** lu une fois à l'enregistrement (pas à chaque exécution).
- `installRegistrations` est `async` (attend les promesses des transforms) et rend les ids enregistrés ; les erreurs de lecture
  deviennent des notes globales `[vf-bridge] artefact <chemin relatif> non enregistré : <motif>`.
- Le frontmatter `vf-invocation` des skills n'est pas interprété (hors plan).

## Mutants et test qui tue chacun

| Mutant | Test |
|---|---|
| bridge (a) `entriesFor` par sous-chaîne | `bridge.test` (cas `Wri`, `""`) |
| bridge (b) `--check` toujours 0 | `bridge.test` (octet changé) |
| bridge (c) refus du pipe / `||` retiré | `bridge.test` (splitCommand) |
| bridge (d) validation du nom de script retirée | `bridge.test` (`../x.sh`) |
| bridge (e) tri par nom de script | `bridge.test` (ordre `Bash`) |
| register (a) permissions affectées | `register.test` (défauts puis règles) |
| register (b) `model` posé | `register.test` (reviewer sans `model`) |
| register (c) `path` = dossier | `register.test` (skill) |
| register (d) premier `$ARGUMENTS` seul | `register.test` (commande avec agent) |
| register (e) `switchAgent` omis | `register.test` |
| register (f) filtre `.md` retiré | `register.test` (parasites) |
| register (g) non-duplication retirée | `register.test` (rejeu x2) |

## Écarts

Tests écrits avec le code (pas de phase rouge séparée tracée). Limites U1, U2, U6 déclarées en commentaire d'en-tête de `register.js`.
