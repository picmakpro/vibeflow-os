---
phase: VFDO-90-g-n-rateur-d-artefacts-opencode
verified: 2026-12-03T00:00:00Z
status: passed
score: 5/5 critères de succès, 10/10 exigences OCED-01..10
covered_files:
  - .planning/workstreams/opencode/phases/VFDO-90-g-n-rateur-d-artefacts-opencode/90-01-PLAN.md
  - .planning/workstreams/opencode/phases/VFDO-90-g-n-rateur-d-artefacts-opencode/90-01-SUMMARY.md
  - .planning/workstreams/opencode/phases/VFDO-90-g-n-rateur-d-artefacts-opencode/90-02-PLAN.md
  - .planning/workstreams/opencode/phases/VFDO-90-g-n-rateur-d-artefacts-opencode/90-02-SUMMARY.md
  - .planning/workstreams/opencode/phases/VFDO-90-g-n-rateur-d-artefacts-opencode/90-03-PLAN.md
  - .planning/workstreams/opencode/phases/VFDO-90-g-n-rateur-d-artefacts-opencode/90-03-SUMMARY.md
  - .planning/workstreams/opencode/phases/VFDO-90-g-n-rateur-d-artefacts-opencode/90-04-PLAN.md
  - .planning/workstreams/opencode/phases/VFDO-90-g-n-rateur-d-artefacts-opencode/90-04-SUMMARY.md
  - .planning/workstreams/opencode/phases/VFDO-90-g-n-rateur-d-artefacts-opencode/90-05-PLAN.md
  - .planning/workstreams/opencode/phases/VFDO-90-g-n-rateur-d-artefacts-opencode/90-05-SUMMARY.md
  - plugin/conductor/scripts/check-artifact-fidelity.sh
  - plugin/conductor/scripts/tests/test-check-artifact-fidelity.sh
  - plugin/opencode/dist/manifest.json
  - plugin/opencode/generator/build.mjs
  - plugin/opencode/generator/cli.mjs
  - plugin/opencode/scripts/check-opencode-dist.sh
  - plugin/opencode/scripts/check-opencode-drift.sh
covered_digest: "v4:sha256:ea6fa00c70a5552eecdfdb613047c2c19081cb136726958c4dc5aa5107a754cb"
behavior_unverified: 0
overrides_applied: 0
---

# Phase 90 : Générateur d'artefacts OpenCode — rapport de vérification

**But de la phase :** depuis les sources Claude du périmètre `dev-audite`, un générateur Node produit et committe dans `plugin/opencode/` des agents, skills et commandes au format natif OpenCode V2, en équipe aplatie à profondeur 2 autour d'un primaire `vibeflow`, avec un gate qui refuse toute dérive.
**Vérifié :** 2026-12-03, worktree `opencode-edition`, branche `feat/opencode-edition`, HEAD `ef1c93c5`.
**Statut :** passed
**Re-vérification :** non, vérification initiale.

Posture : les SUMMARY ne sont pas pris pour preuve. Chaque ligne ci-dessous repose sur une commande rejouée dans cette session (scripts dans le dossier de travail de la session, sorties lues). Le seul fichier écrit dans le dépôt est ce rapport ; les mutations ont été jouées sur des copies jetables hors dépôt.

## Critères de succès du ROADMAP

| # | Critère | Statut | Preuve exécutée |
|---|---------|--------|-----------------|
| SC1 | 12 agents (sources), 17 skills, commandes `/vf-*` ; deux générations identiques octet pour octet ; rien hors périmètre | VERIFIED | `ls dist/agents dist/skills dist/commands` : 9 agents, 17 skills, 13 commandes. 12 sources = 8 convertis + 4 composés dans `vibeflow` (`manifest.json` : `composedInto`) ; l'écart « 12 agents / 9 fichiers » est consigné au ROADMAP (note P90-D-01). `node cli.mjs generate --out g1` et `--out g2` : rc 0 / rc 0, `shasum -a 256` des 236 fichiers : g1 = g2 et g1 = `dist/` committé. `find dist -ipath` cockpit / statusline / kpi-analyst / mobile-test / business : 0 résultat. Skills `vf-planning` (ex `planning-core`) et `vibeflow-install` (ex `installer`) présents. |
| SC2 | `vibeflow` seul `mode: primary`, ≤ 300 lignes ; graphe de dispatch ≤ 2 depuis les permissions générées, chaîne design comprise | VERIFIED | `grep '^mode:' dist/agents/*.md` : 1 `primary` (vibeflow), 8 `subagent`. `wc -l agents/vibeflow.md` = 219. Script Python indépendant (`depth.py`, relit les `permissions` de `dist/`, dernière règle gagnante) : profondeur maximale 2, aucun agent non feuille à la profondeur 2, `vf-crafter` et `vf-design-judge` atteignables à la profondeur 1, aucune règle `task`. |
| SC3 | `permissions` reproduisent `tools`/`disallowedTools`/`Agent(...)` ; aucun `model` ; `steps` borné ; clause de fin sur chaque worker | VERIFIED | Comparaison manuelle `vf-reviewer` : source `Read, Bash, Glob, Grep, Agent(gsd-code-reviewer)` + `disallowedTools: Write, Edit` → généré `* deny`, `external_directory/read/glob/grep/shell allow`, `subagent * deny` puis `subagent gsd-code-reviewer allow`, `question deny`, `edit deny`, un seul `edit .claude/agent-memory/vf-reviewer/** allow`. `TaskStop` perdu et déclaré, `model: sonnet` absent. `grep -E '^model:' agents/*.md` : rc 1 (rien). `steps:` entier présent sur les 9 agents (60 à 300). Les 8 workers ont `## Contrat de fin (édition OpenCode)` comme dernière section, dernière ligne identique à celle du gabarit (`tail -n 5` du gabarit = `tail -n 5` de `vf-coder.md`). Oracle `permissions-effect.test.mjs` (table propre au test, 3 mutants par agent) vert dans les 129 cas `node --test`. |
| SC4 | Retouche manuelle d'un fichier généré : gate de dérive rouge, fichier nommé ; description altérée : fidélité `opencode` rouge ; gates verts sur l'état committé | VERIFIED | Gates verts : `check-opencode-drift.sh` rc 0, `check-opencode-dist.sh` rc 0. Mutation rejouée sur copie de `dist/` (ligne ajoutée à `skills/vf-notify/SKILL.md`, `steps: 201` dans `vf-coder.md`) : `--dist m1` rc 1, sortie `DERIVE agents/vf-coder.md` et `DERIVE skills/vf-notify/SKILL.md`. Clé `model` injectée dans `vf-reviewer.md` : `check-opencode-dist.sh` rc 1, `REFUS model agents/vf-reviewer.md`. Description altérée (copie de `dist/`) : `check-artifact-fidelity.sh --target opencode --opencode-dist m3 <source>` rc 1, `description DIVERGENTE` pour l'agent `vf-design-judge` et pour le skill `vf-notify` ; sur l'état committé rc 0 (`PRESERVED={name,description}`). |
| SC5 | Sources du périmètre inchangées, suites Claude vertes, gates énumérant les modules acceptent `plugin/opencode/` | VERIFIED | `git diff --stat de19669b..HEAD -- plugin/ ':(exclude)plugin/opencode' ':(exclude)…check-artifact-fidelity.sh' ':(exclude)…test-check-artifact-fidelity.sh'` : vide, rc 0. Hors `plugin/` : seuls `README.md` et `README.fr.md` (compteurs). Suite de fidélité : `--numstat` suite 44 ajouts / 0 suppression ; gate 95 / 4 (en-tête d'usage, deux lignes de commentaire, message de la ligne `case` ; aucun comportement `codex`/`kimi` retiré). `check-version-sync.sh` rc 0 (v2.76.0, 20 modules, 193 suites). `check-skills --strict --skills-dir=plugin` rc 0 (45 SKILL.md). `check-instruction-budget.sh` rc 0. `check-machine-paths.sh` rc 0 (3197 fichiers). `check-gate-touche.sh` rc 0 (DECLARE, 9 marqueurs conformes). Suites existantes rejouées : `test-agent-to-codex.sh` 20 OK, `test-check-skills.sh` 126 OK, `test-check-instruction-budget.sh` 69 OK, `test-check-artifact-fidelity.sh` 126 OK, toutes 0 KO. |

## Exigences OCED-01 à OCED-10

| Exigence | Statut | Preuve exécutée |
|----------|--------|-----------------|
| OCED-01 module autonome conventionnel, gates acceptent | SATISFAITE | `plugin/opencode/{VERSION=v1.0.0,module.json,CHANGELOG.md,README.md,package.json}` présents, `module.json` `proposable: false`. `check-version-sync.sh` rc 0, `check-skills --strict` rc 0, `check-machine-paths` rc 0, sans exception ad hoc dans les gates. |
| OCED-02 convertisseur déterministe, 12 / 17 / commandes, renommage de dossiers, hors périmètre exclu | SATISFAITE | `cli.mjs generate` ×2 : identiques et égaux au committé (236 fichiers). 9 agents (8 + 4 composés), 17 skills, 13 commandes (8 sources + 5 synthétisées). Renommages `planning-core`→`vf-planning`, `installer`→`vibeflow-install` constatés. Test de collision d'identifiants dans `node --test`. |
| OCED-03 frontmatter V2, primaire, `hidden`, `steps`, pas de `model` | SATISFAITE | Un seul `mode: primary` ; `hidden: true` sur exactement les 5 `vf-internal` (`vf-auditer`, `vf-coder`, `vf-crafter`, `vf-design-judge`, `vf-reviewer`) ; `steps` sur 9/9 ; aucun `model`. Gate `check-opencode-dist.sh` : `REFUS model` rejoué en mutation (rc 1). |
| OCED-04 permissions ordonnées, dérivées, test d'effet final | SATISFAITE | Voir SC3 ; juge `vf-design-judge` : `edit deny` puis un seul `edit .claude/agent-memory/vf-design-judge/** allow` ; `subagent * deny` sans exception sur les feuilles (`vf-crafter`, `vf-design-judge`, `vibeflow-validator`, `skill-creator` : 0 enfant). Oracle `permissions-effect.test.mjs` vert. |
| OCED-05 corps réécrit, 0 résidu hors exceptions justifiées | SATISFAITE | Comptage indépendant (`resid.py`) des jetons Claude sur les `.md` de `dist/` hors blocs de notice : 13 lignes = les 13 entrées de `generator/exceptions.json` (sous l'alarme de 60) ; les motifs sont de la prose décrivant le runtime Claude, 2 lignes `description:` recopiées, 1 repli d'installeur. `residuals.test.mjs` vert. |
| OCED-06 primaire composé ≤ 300, dispatch borné, profondeur 2 chaîne design comprise | SATISFAITE | `vibeflow.md` 219 lignes ; allowlist de 19 cibles (vf-coder, vf-reviewer, vf-auditer, vf-crafter, vf-design-judge, conducteur, validator, skill-creator, general, gsd-* ciblés). 4 rôles composés dans `dist/references/opencode-roles/{head,dev-manager,design-head,design-manager}.md`. Profondeur 2 : voir SC2. |
| OCED-07 contrat de fin sur chaque sous-agent, en position finale | SATISFAITE | 8/8 sous-agents : dernière section = contrat de fin, queue identique au gabarit (commande de SC3). |
| OCED-08 dérive : régénère, compare, nomme, vert committé, rouge sur retouche et sur source modifiée | SATISFAITE | `check-opencode-drift.sh` rc 0 ; mutation rejouée rc 1 avec lignes `DERIVE <chemin>`. `test-opencode-drift.sh` : 14 OK / 0 KO (D0-D9, dont D2 source modifiée sans régénération, MUT-D1, MUT-D2 tués). |
| OCED-09 cible `opencode` du gate de fidélité, description altérée rouge, cas existants inchangés | SATISFAITE | `test-check-artifact-fidelity.sh` rc 0 : 126 OK, 0 KO (cas O1-O8 ajoutés, O5 et O7 : description altérée rc 1, mutant tué) ; 0 ligne supprimée dans la suite contre `de19669b`. Rejeu manuel : voir SC4. Hors périmètre et source composée : rc 3, « non mesuré » (rejoué : `dev-orchestrator/AGENT.md` rc 3). |
| OCED-10 suites `node --test` et bash, mutations rouges, sources non écrites, suites Claude vertes | SATISFAITE | `bash plugin/opencode/tests/test-opencode-node-suites.sh` rc 0 (16 fichiers `*.test.mjs`) ; `node --test tests/*.test.mjs` direct : 129 tests, 129 pass, 0 fail, rc 0. `test-opencode-drift.sh` rc 0 (14 OK), `test-opencode-dist.sh` rc 0 (25 OK, MUT-W tué). Sources non écrites : diff vide (SC5). Suites Claude : voir SC5. |

## Artefacts et câblage

| Élément | Statut | Détail |
|---------|--------|--------|
| `plugin/opencode/dist/` | VERIFIED | 236 fichiers suivis par git (`git ls-files` = 236), `git status --porcelain plugin/opencode` vide : tout est committé, rien d'orphelin. |
| `generator/cli.mjs` (`generate`, `check-drift`, `verify`, `convert`) | VERIFIED, câblé | Appelé par `check-opencode-drift.sh`, `check-opencode-dist.sh` et par `check-artifact-fidelity.sh --target opencode` (verdict de fidélité calculé sur le digest de `convert`, jamais codé en dur). |
| Flux de données | FLOWING | `generate` lit les sources réelles (`plugin/<m>/…`), le manifeste (sha256 des sources, cibles, pertes) est produit par la génération ; les gates comparent à une régénération réelle, ils n'embarquent aucune copie figée. |

## Anti-patterns

Aucun marqueur de dette (`TBD`, `FIXME`, `XXX`) bloquant relevé dans les fichiers du périmètre de contrôle (les gates rejouent verts, dont `check-gate-touche`). Aucun stub : les 129 tests exercent les bibliothèques et le gate de forme refuse les mutations.

## Points relevés (non bloquants)

| Niveau | Constat | Suite |
|--------|---------|-------|
| Info | Contrôle de fidélité des descriptions sur tout `plugin/` (`check-description-fidelity.sh`) : INDÉTERMINÉ rc 3, PyYAML absent. Connu, non compté. Substitut exécuté : fidélité `opencode` octet pour octet, mutation rouge. | À rejouer en CI. |
| Info | `check-agents.sh --strict` MANIFESTE-PERIME : préexistant sur origin/main, connu. | Hors phase. |
| Info | Effet cosmétique de la règle R14 (4 noms de rôle → `vibeflow`) : formulations comme « manager qui pilote (`vibeflow` ou `vibeflow`) » (`vf-crafter.md` l. 107, `vf-design-judge.md` l. 124) et « les agents `vibeflow` et `vibeflow` tournent en `opus` » (`references/dev-orchestrator-references/GSD-PIPELINE.md` l. 113). Lisible, mais cette dernière phrase décrit un choix de modèle que le profil de modèles est censé porter (OC-D-08). Aucun frontmatter concerné. | Retouche éventuelle de `rules.json` ou d'une exception en 91/92, décision humaine. |
| Info | `check-instruction-budget.sh` rend rc 0 mais affiche `BOOTSTRAP : 2610 tokens … AU-DESSUS-PLAFOND-ADR029` (plafond 2000, socle de 20 fichiers). La phase ne touche aucun fichier de socle (diff hors `plugin/opencode` : deux fichiers de gate et les README) ; non comparé à la base dans cette session. | Constat à relire si ce chiffre est censé être nouveau. |
| Info | Le rejeu complet des 193 suites n'a pas été joué (consigne, ≈ 50 min ; la sonde de 90-05 est elle-même partielle : 11 / 193). Le risque de régression sur l'édition Claude est borné par le diff vide hors gate et suite de fidélité, par `check-version-sync` et par le rejeu ciblé ci-dessus. | La CI porte le rejeu complet. |
| Info | Suivi administratif non tenu : cases `[ ]` de la Phase 90 au ROADMAP, `Pending` des OCED-01..10 au tableau de traçabilité, `Plans: TBD`. L'état du code les rend cochables. | À mettre à jour par le manager, hors code. |
| Info | Valeurs de `steps` (60 à 300) : réglages de départ à étalonner en Phase 93 (P90-D-03) ; ce n'est pas un fait vérifié ici. | Phase 93. |

## Vérification humaine

Aucun item. Aucune vérité n'affirme une transition d'état ou un invariant d'annulation à l'exécution sous OpenCode : le comportement réel sur OpenCode (chargement des skills, effet des commandes, profondeur réelle, `question` en TUI) est expressément reporté à la recette de la Phase 93, hors du but de la Phase 90.

## Résumé des écarts

Aucun écart bloquant. Le but de la phase est atteint : le générateur produit un `dist/` complet, déterministe, committé, dont l'effet de permissions, la profondeur et la forme sont prouvés par des tests à mutation, et deux gates opposables (dérive, forme) plus la cible `opencode` du gate de fidélité rougissent sur les altérations rejouées ici.

---

_Vérifié : 2026-12-03_
_Vérificateur : Claude (gsd-verifier)_
