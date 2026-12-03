# Quick 261203-fix90-revue-90 — corrections ciblées de la revue de la Phase 90 (nœud fix-90)

Enregistrement manuel : le skill `gsd-quick` n'a pas été lancé, il réécrit `STATE.md` (interdit par le digest de mission
opencode) ; le quick_id ci-dessus nomme ce dossier, il n'a pas été produit par le moteur.

Base `f0975a35`. Un commit par finding (S1 et S5 groupés : une même réécriture des notations de rôle les résout).

| Finding | Propriété obtenue | Test (rouge avant → vert après) | Commit |
|---|---|---|---|
| S3 | le gate évalue l'effet final des permissions de `dist/agents` contre la source (`permission-effet`) | `tests/effect-gate.test.mjs` 18/20 rouges → 20/20 ; 3 mutants dans `test-opencode-dist.sh` | f0a28660 |
| S1, S5 | zéro `subagent(vibeflow)` ; rôles `vibeflow/<rôle>` distincts ; note de modèle → profil (`dispatch-role`) | `tests/roles.test.mjs` 6/6 rouges → verts | 9a075abd |
| S2, S7 | profondeur sur l'outil `subagent` ; plus de `select:Agent,Task`, `outil Agent`, `fin-de-tour(` ; fin de tour sans arrêt de tâche | `tests/depth.test.mjs` 6/6 rouges → verts | d9fa5012 |
| S6 | contrat de fin générique renvoie au bloc typé propre, champs additionnels inclus | `tests/end-contract.test.mjs` 4/4 rouges → verts | b3d91e83 |
| S4 (OC-D-21) | actifs par `${VF_OPENCODE_ROOT}/dist/…`, données du lab inchangées ; `chemin-actif`, `chemin-donnee` | `tests/paths.test.mjs` 9/9 rouges → verts ; 2 mutants | 77347583 |
| S10 | limites déclarées au README (shell contourne edit deny ; normalisation non mesurée, Phase 93) | — (documentation) | 425ab169 |

Suivi à porter par le manager (non modifié ici : `STATE.md`, `ROADMAP.md`) : rien d'autre que la re-revue `rerevue-90`.
