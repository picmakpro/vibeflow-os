# Quick 261204-fix90b — correction ciblée de la re-revue de la Phase 90 (nœud fix-90b, OC-D-22)

Enregistrement manuel : le skill `gsd-quick` n'a pas été lancé, il réécrit `STATE.md` (interdit par le digest de mission
opencode). Reprise depuis le disque après un redémarrage de la machine : le diff non commité laissé par le worker précédent
(générateur, `dist/`, tests, CHANGELOG) a été relu ligne à ligne puis **gardé pour l'essentiel** ; deux défauts ont été
corrigés par-dessus (voir « Corrigé »), rien n'a été jeté en bloc. Base `b9df7006`.

Rouge « avant » : copie de la base (`git archive b9df7006 plugin`) surchargée par le seul fichier
`plugin/opencode/tests/dist-redaction.test.mjs` : 22 rouges sur 26. Vert « après » : le même fichier sur le worktree,
26 verts. Les quatre cas verts avant sont des garde-fous déjà tenus à la base (README et chemins gardés de P5, pied de base exigé
de P6, liste des refus du README).

| Propriété | Test | Rouge avant | Vert après |
|---|---|---|---|
| P1 négation de dispatch sans bascule de rôle | `dist-redaction` P1 | rouge | vert |
| P2 citations de fichiers d'agent ou de rôle résolues + refus `citation-fichier` | P2 ×3 ; mutant `citation-fichier` | rouge | vert |
| P3 familles `labData` bornées, `commands` retirée, textes alignés sur les scripts | P3a ×6 ; mutant `chemin-donnee-famille` | rouge | vert |
| P4 cascade `$S` : `dist/scripts` d'abord + refus `cascade-ordre` | P4 ×2 ; mutant `cascade-ordre` | rouge | vert |
| P5 chemins `.claude/{agents,skills,commands}` gardés par exceptions, limite au README | P5 ×3 (le test « sans l'exception : résidu » est rouge avant) | partiel | vert |
| P6 schéma de base des trois agents sans contrat propre | P6 ×2 | rouge (texte) | vert |
| P7 refus `sonde-claude` (S2), `notation-role` (S5), README des refus | P7 ×3 ; mutants `sonde-toolsearch`, `sonde-agent-figure`, `notation-role` | rouge | vert |
| P8 plus de réveil par mécanisme absent, plus de `Task` de dispatch + refus `dispatch-task` | P8 ×5 ; mutant `dispatch-task` | rouge | vert |
| P9 constat attribué à Claude Code, mesure OpenCode citée | P9 | rouge | vert |

## Corrigé par-dessus l'héritage

- Mutants `sonde-*` : la ligne s'ajoutait après le contrat de fin et faisait rougir `contrat-fin` en plus de `sonde-claude`.
  Ils s'insèrent désormais avant le contrat, et `test-opencode-dist.sh` exige pour les sept mutants de fix-90b **une seule ligne
  REFUS** (cas `cas1`, 45 OK).
- Textes : le rôle `dev-manager` ordonnait encore de réveiller un worker coupé (contredit le Pattern G corrigé) ; `team-kernel`
  écrivait `subagent(...)`/`subagent` ; « sous-agent subagent » ; la phrase de `vf-update` sur les positions de la cascade
  disait que les positions de lab pointent `dist/scripts`. Quatre règles `R0-*` ajoutées, quatre tests ajoutés.

## Limites connues

- `team-kernel.md` garde des restes de mécanismes absents (`fin-de-tour` ligne 43 et 301, `arrêt-de-tâche (sans objet sous
  OpenCode)`) : hors des neuf propriétés, non touchés. À traiter par un mandat séparé si le manager le juge utile.
- La mesure de profondeur est citée dans `dist/` par son contenu (OpenCode 2.4.4, `subagent_depth` 2 / 1, message exact) et non
  par le chemin `research/MESURES-PRECOCES.md` (planning du dépôt, absent de l'installation).
- `agents/vibeflow-conductor.md` cite `references/conductor-pipeline.md` (chemin relatif, hors périmètre « agent ou rôle »).

Suivi à porter par le manager (non modifié ici : `STATE.md`, `ROADMAP.md`) : cocher `fix-90b`, débloquer `exec-92`.
