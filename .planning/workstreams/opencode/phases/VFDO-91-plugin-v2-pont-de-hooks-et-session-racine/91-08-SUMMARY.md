---
phase: VFDO-91-plugin-v2-pont-de-hooks-et-session-racine
plan: 08
status: complete
requirements: [OCED-14, OCED-19]
---

# 91-08 — primitives de spawn, frontmatter borné, outillage de mutation

Livré : `lib/run-script.js` (`runScript`, `scriptEnv`), `lib/frontmatter.js`, `tests/plugin/helpers/{mutate,fake-scripts}.mjs`
et quatre suites (41 tests verts, 0 annulé, 0 ignoré avec les suites de 91-01 : voir 91-01-SUMMARY).

## Décisions

- `CLAUDE_PROJECT_DIR` est posé par `scriptEnv` : fidélité à l'environnement des hooks Claude (lu par `check-role-consistency.sh`).
- `NODE_TEST_CONTEXT` : règle écrite en tête de `mutate.mjs` ; node v24.21.0 sur ce poste. Le cas « mutant tuant lancé depuis un test
  rend non nul » (avec `# fail ≥ 1` lu sur stdout) et le cas inoffensif (`# pass ≥ 1`, code 0) prouvent que le code de l'enfant est lu.
- Le frontmatter analyse les 39 fichiers de `dist/` (agents, commandes, skills) de la Phase 90 (sonde au développement ; le test de
  contrat sur le vrai `dist/` vient en 91-07).
- Test ajouté au plan : le script est réellement tué au délai (il n'achève pas : pas de `E`), sans quoi le mutant (a) survivrait
  (la promesse se résout de toute façon).

## Mutants et test qui tue chacun

| Mutant | Suite qui le tue |
|---|---|
| (a) tuerie au délai neutralisée | `run-script.test` (script non achevé) |
| (b) écoute `error` du spawn retirée / (b') ENOENT mal classé | `run-script.test` (spawn-error ENOENT) |
| (c) absorption d'EPIPE retirée | `run-script.test` (1 Mio sans lecture) |
| (d) `VF_PLUGIN_ROOT` / (d') `VF_RUNTIME` retirées de `scriptEnv` | `run-script.test` (égalité exacte de l'env) |
| (e) refus de `|` / `>` retiré | `frontmatter.test` |
| (f) refus de clé dupliquée retiré | `frontmatter.test` |

## Écarts

Aucun.
