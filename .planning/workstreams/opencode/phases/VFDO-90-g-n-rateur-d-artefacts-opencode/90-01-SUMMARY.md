---
phase: VFDO-90-g-n-rateur-d-artefacts-opencode
plan: 01
status: complete
requirements: [OCED-01, OCED-03, OCED-04, OCED-05, OCED-10]
commits: [1da89d08, d1bc8555, 19f89f32]
---

# 90-01 — Squelette du module et bibliothèques pures : SUMMARY

Exécuté en ligne par `vf-coder` (la garde du harnais exige `isolation="worktree"` pour `gsd-executor`, incompatible avec
`worktree.baseRef: head` depuis une session issue d'un autre worktree : repli prévu par le mandat).

## Livré

- Module `plugin/opencode/` : `package.json` (ESM, aucune dépendance), `VERSION` v1.0.0, `module.json`
  (`proposable: false`, `requires: []`), `CHANGELOG.md`, `README.md`.
- `generator/lib/{frontmatter,permissions,rewrite,fsutil}.mjs`, `generator/{rules,topology,perimeter}.json`.
- 5 fichiers `tests/*.test.mjs` (config, frontmatter, fsutil, permissions, rewrite) et la suite bash
  `tests/test-opencode-node-suites.sh` (liste explicite par paramètres positionnels).
- README racine : badge et phrase `20 modules`, `191 suites`.

## Preuves

- `bash plugin/opencode/tests/test-opencode-node-suites.sh` rc 0 (bash 5) et `/bin/bash` (3.2) rc 0 ; 50+ cas `node --test` verts.
- Rouge de l'enveloppe : copie de la suite avec un `x.test.mjs` qui échoue → rc 1 ; sans aucun test → `✗ aucun *.test.mjs`, KO.
- `bash scripts/check-version-sync.sh` rc 0 (v2.76.0, 20 modules, 191 suites).
- Suites rejouées vertes (0 KO) : test-module-roles, test-build-module-catalog (+ `-role`), test-vibeflow-update-nouveaux-modules,
  test-resolve-preset (+ `-role`), test-resolve-deps, test-check-skills, test-verify-runtime-reversibility.
- `bash scripts/check-machine-paths.sh` rc 0, 0 constat sous `plugin/opencode/` (le plan annonçait rc 1 pour deux
  constats préexistants dans `VIBEFLOW-DEPENDANCES.md` : non reproduit sur ce HEAD, rien à corriger).
- Linéarité du réécrivain (`t.diagnostic`) : dense N=256 Kio 4,9 ms ; dense 8N=2 Mio 41,4 ms ; creux 8N 10,8 ms ;
  rapports croissance 8,41 (borne 24), densité 3,84 (borne 30).
- Aucune source du périmètre modifiée (`git status --porcelain` vide sur les 13 dossiers).

## Déviations et décisions

- **OC-D-19 (amendement manager)** : R13 réécrit `CLAUDE_CODE_SESSION_ID` en `OPENCODE_SESSION_ID` (et non `VF_SESSION_ID`) ;
  test dédié.
- **P90-D-19 — exclusion des fichiers de documentation à la racine seulement** : `loadSnapshot` exclut les `fileNames`
  (README, CHANGELOG, INSTALL, VERSION, module.json) à la racine d'un module ou dossier ; un fichier de même nom plus
  profond (annexe d'un skill) est conservé. Motif : ne pas perdre d'annexes légitimes ; déduit.
- `formatPermissionsYaml` rend un **tableau de lignes** (et `parsePermissionsYaml` accepte tableau ou texte).
- Le reporter `node --test` de Node 24 écrit `ℹ fail 0` et non `# fail 0` : la lecture du critère se fait sur le rc et `ℹ fail`.
- Le test de linéarité et la suite sont déterministes à la tolérance près (50 ms) ; aucun plafond absolu.
