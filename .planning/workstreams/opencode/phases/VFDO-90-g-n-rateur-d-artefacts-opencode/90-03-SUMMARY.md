---
phase: VFDO-90-g-n-rateur-d-artefacts-opencode
plan: 03
status: complete
requirements: [OCED-02, OCED-05]
commits: [36603b5a, fff251f8]
---

# 90-03 — Skills, commandes, références, scripts : SUMMARY

Exécuté en ligne par `vf-coder`. Les trois tâches du plan sont livrées en deux commits (convertisseurs + tranche tracée,
puis tests des commandes et des assets) : les trois bibliothèques sont interdépendantes (contrat commun `convertMarkdown`).

## Livré

- `lib/skills.mjs` (`convertMarkdown`, `planSkills`, `convertSkill`, `checkSkillForm`), `lib/commands.mjs`
  (`convertCommands`, `SYNTH_BODY`), `lib/assets.mjs` (`collectReferences`, `collectScripts`), `templates/notice-engine.md`.
- Tests `skills`, `commands`, `assets` (14 cas).

## Preuves

- 17 skills (liste en `t.diagnostic`) dont `vf-planning<-planning-core` et `vibeflow-install<-installer` ; 13 commandes ;
  88 scripts à plat (86 + 2, ensembles comparés à un recalcul indépendant) ; `skill-creator/SKILL.md` : 494 lignes, aucun bloc.
- Bloc moteur exactement sur `infrastructure-audit`, `vf-calibrate`, `vf-update`, `vibeflow-install`.
- `node --test` 12 fichiers rc 0 ; `check-version-sync.sh` rc 0 ; sources du périmètre inchangées.

## Décisions et déviations

- A-10 appliquée (références des modules à SKILL.md racine sous `dist/skills/<id>/references/`, modules à agents sous
  `dist/references/<m>-references/`) : à signaler au manager, sans effet sur les exigences.
- `hasFrontmatter` (annexes `.md`) exige `---`, une clé sur la ligne 2 et une fermeture : un `---` de séparation en tête d'un
  document n'est pas pris pour un frontmatter (P90-D-20, déduit).
- Frontmatter de commande régénéré (`description` brute seule) ; `argument-hint` perdu et déclaré au digest.
