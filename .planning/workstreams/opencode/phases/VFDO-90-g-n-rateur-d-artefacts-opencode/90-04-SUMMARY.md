---
phase: VFDO-90-g-n-rateur-d-artefacts-opencode
plan: 04
status: complete
requirements: [OCED-02, OCED-05, OCED-06]
commits: [ff5c8c7e, 63ed44a4, e4fa9a0c]
---

# 90-04 — Orchestration, dist/ généré et committé : SUMMARY

Exécuté en ligne par `vf-coder`.

## Livré

- `generator/build.mjs`, `generator/cli.mjs` (`generate`, `check-drift`, `convert`), `generator/lib/manifest.mjs`,
  `readText`/`pathExists` ajoutés à `fsutil.mjs`, `exceptions.json` (13 entrées), règle `R3a2`, tests `build`, `cli`, `residuals`.
- `plugin/opencode/dist/` : 236 fichiers (9 agents, 17 skills, 13 commandes, 30 références, 88 scripts, `manifest.json`),
  `agents/vibeflow.md` = 219 lignes, aucun dossier `tests/`.
- README du module : générer et vérifier, disposition de `dist/`, contrat 91/92, limites, régénération obligatoire ; script npm `generate`.

## Preuves

- `check-drift` rc 0 sur l'arbre committé ; `generate` deux fois : arbres identiques ; sources du périmètre jamais écrites (empreintes).
- Gates : `check-version-sync` rc 0 (20 modules, 191 suites), `check-skills --strict` rc 0 (45 SKILL.md), `check-instruction-budget` rc 0,
  `check-python-isolation --min-sites 40` rc 0 (77 sites), `check-machine-paths` rc 0 (0 constat sous `plugin/opencode/`),
  `check-ajout-retrait --strict` COUVERT (17 trailers), `check-description-fidelity` rc 3 INDÉTERMINÉ (PyYAML absent sur ce poste, la CI l'a).
- Le commit `dist/` ne liste que des chemins `plugin/opencode/…`.

## Écarts au cadrage

- **P90-D-12 / comparaison** : la dérive est comparée en Node (`Buffer.equals`, union triée des chemins, bit exécutable) dans `cli.mjs check-drift`,
  sans binaire externe ; `cmp -s` et `comm` restent les outils des suites bash qui jugent le gate (90-05). Même contrat.
- 13 exceptions (≤ 60) : 2 lignes `description:` recopiées, 10 prose décrivant le runtime Claude (cascade de configuration, scope, `~/.claude.json`),
  1 repli de l'installeur dans `vibeflow-install` (skill moteur).
- Règle `R3a2` (forme `${CLAUDE_CONFIG_DIR:-~/.claude}`) ajoutée en classant les résidus.
