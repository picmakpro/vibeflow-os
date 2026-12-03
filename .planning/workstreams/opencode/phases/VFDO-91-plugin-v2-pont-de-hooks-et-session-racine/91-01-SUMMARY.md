---
phase: VFDO-91-plugin-v2-pont-de-hooks-et-session-racine
plan: 01
status: complete
requirements: [OCED-12, OCED-19]
---

# 91-01 — squelette du plugin V2 et garde de version

Livré : `index.js` (`export default { id: "vibeflow-opencode", setup }`, aucun autre export), `lib/{plugin,version,paths,notes}.js`,
faux `ctx` enregistreur et cinq suites `node --test` (27 tests verts, 0 annulé, 0 ignoré). `check-machine-paths.sh` vert.

## Décisions de lecture

- **Note de refus (P91-D-03)** : lecture retenue de la tension « aucun hook posé » / « laissé en note de contexte » : aucun crochet **de pont**
  n'est posé sous V1 / < 2.4 / version absente ; le seul geste est le message, en `console.error` et, si `ctx.session.hook` existe, en une note
  `context` (unique crochet, ne pousse que ce message).
- **Mutants reportés en 91-07** (`mut-composition.test.mjs`) : borne de version, chemin de refus, notes, placeholders de `resolveCommand`,
  règle d'import.
- Préconditions Phase 90 : `PRECONDITIONS-OK` constaté en tâche 0.

## Écarts

Aucun. Tests écrits avec le code (pas de phase rouge séparée tracée).
