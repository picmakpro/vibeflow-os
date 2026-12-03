---
phase: VFDO-90-g-n-rateur-d-artefacts-opencode
plan: 02
status: complete
requirements: [OCED-03, OCED-04, OCED-06, OCED-07]
commits: [71276d31, 4f7498df, 0c2ecef1]
---

# 90-02 — Conversion des agents : SUMMARY

Exécuté en ligne par `vf-coder` (repli prévu par le mandat : garde `isolation="worktree"` sur `gsd-executor`).

## Livré

- `generator/lib/agents.mjs` : `planAgents`, `computeAllow` (élagage calculé), `convertSubagent`, `composePrimary`,
  `buildRoleReferences`, `checkAgentForm`, `formatDigest`. `generator/lib/dispatch-graph.mjs` : `buildDispatchGraph`,
  `depthReport` (plus longue chaîne), `checkDispatchDepth`.
- Gabarits `end-contract.md`, `notice.md`, `vibeflow.md` (219 lignes une fois généré avec ses 70 lignes de frontmatter, plafond 300).
- Tests : `agents`, `permissions-effect` (oracle indépendant, 8 sous-agents + primaire, 3 mutants chacun), `primary`,
  `dispatch-graph` ; aide `agents-fixture.mjs` (hors `*.test.mjs`).

## Preuves

- `node --test` : 9 fichiers, rc 0 ; `bash`/`/bin/bash` `test-opencode-node-suites.sh` rc 0 ; `check-version-sync.sh` rc 0.
- 12 sources = 8 générés + 4 composés ; vf-coder perd vf-reviewer (`elague-profondeur`), `vf-test-orchestrator` élagué (`hors-perimetre`).
- Profondeur maximale 2 calculée depuis les permissions relues ; mutations `vf-crafter -> vf-coder`, joker, composé présent : refus.
- Oracle : effet final = attendu pour les 9 agents ; mutants retrait / `read * deny` / ordre inversé tués.
- Sources du périmètre inchangées (`git status --porcelain` vide).

## Déviations

- `tests/agents-fixture.mjs` ajouté (aide partagée, non listé dans `files_modified`) pour éviter de dupliquer la construction des 9 textes.
- `checkAgentForm(id, text, entry, opts)` : 4e paramètre `opts.endContract` (le gabarit du contrat de fin) ; sans lui un sous-agent lève.
- `composePrimary({ topology, template, perimeter })` : `perimeter` ajouté pour nommer le primaire.
- Le gabarit `vibeflow.md` fait 150 lignes de corps hors ligne vide initiale (borne 150-234 respectée).
