# Mission vf-dev-manager-resync-gouv — resynchronisation de la pile gouvernance sur origin/main (2026-12-03)

**Arbitrages** : Willy, AskUserQuestion session principale, 2026-12-03 (« Resync d'abord ») ; autonomie
complète, Willy, /vf-auto session principale, 2026-12-03 ; décisions du head sur cette délégation (push
picmakpro sans changer de compte, sous-mission du manifeste), /vf-auto session principale, 2026-12-03.
**Verrou** : reprise (`takeover`) du verrou périmé de `vf-dev-manager-p461-exec` (47 jours, 0 orphelin),
génération `DRIVER.lock.gen.1796325498.31011`, trailer `Fence:` sur `67bc57d4`.
**Gate d'invariants** : rc 3 (SAIN). Flags d'enchaînement : `false`/`false` (lecture de `.planning/config.json`,
le compartiment n'a pas de config propre ; `gsd-run.sh` absent de cette version).

## Stratégie : merge, pas rebase

Pourquoi le merge :
- **Précédent consigné** : ROADMAP gouvernance l.79, « intégration par merge plutôt que rebase pour ne pas réécrire
  les SHA cités », arbitrage Willy, session principale, 2026-09-27. Deux merges de origin/main sont déjà dans la
  45 (`d19835c5`, `fb1b015f`).
- **Les PR empilées ont des revues en cours** : #124 porte une demande de changement de Samuel et sa réponse.
  Un rebase de 389 commits sur 1718 aurait réécrit cet historique, demandé un force-push, et rejoué les conflits
  commit par commit.
- **Les règles de `main` autorisent les trois méthodes de merge.**

Le merge a été fait niveau par niveau, sur origin/main épinglé `de19669b` (v2.76.0) : 45 → 46-cadrage →
46-execution → 46.1-cadrage → 46.1-execution.

## Plan de bataille (DAG `2026-12-03-resync-gouvernance.dag.json`)

`exec-m45` → (`revue-m45` ∥ `exec-m46`) → (`revue-m46` ∥ `exec-m461`) → `revue-m461` → `ci` → `docs` ;
sous-mission `manif-recherche` → `manif-exec`.

## Conflits résolus

| Niveau | Fichier | Règle | Résultat |
|---|---|---|---|
| 45 | `plugin/planning-core/{VERSION,module.json,README.md,CHANGELOG.md}` | renumérotation (ROADMAP l.38) | Phase 45 v2.9.0 → **v2.11.0** ; entrées v2.8.1..v2.10.0 de main verbatim |
| 45 | `docs/HOOKS-CONTRAT-SORTIE.md` | union + renumérotation | main garde #32 ; Phase 45 #32/#33 → **#33/#34** |
| 45 | `.claude/agent-memory/{vf-auditer,vf-coder}/MEMORY.md` | union | 0 doublon |
| 45 | `.planning/codebase/CONCERNS.md` | structure gouvernance + apports de main | bloc Phase 57 réintégré, 0 fait perdu |
| 45 | `README.md`, `README.fr.md` | texte de main, compteur re-mesuré | 196 (45), 201 (46), 202 (46.1) |
| 46 | `plugin/planning-core/*` | renumérotation | Phase 46 v2.10.0 → **v2.12.0** |
| 46 | `docs/HOOKS-CONTRAT-SORTIE.md` | renumérotation | Phase 46 #34..#37 → **#35..#38** ; parc 38 |
| 46 | `.planning/workstreams/gouvernance/STATE.md`, `vf-dev-manager/MEMORY.md` | union | lignes de main réintégrées |
| 46.1 | `vf-dev-manager/MEMORY.md`, README racine | union / texte de main | 0 doublon |

**Conflits sémantiques, non signalés par git, traités** :
- gate `check-python-isolation.sh` de main (hotfix H-1) : `$PYX` propagé aux 7 sites gouvernance (`10a696b3`, `64ecbe42`) ;
- T3d de `test-vibeflow-update.sh` aligné sur la règle `.gitignore` de main #166 (`3e0475df`, mutants M1-M3 tués) ;
- instantané de `test-role-hook-vs-check-agents.sh` complété des agents de product-team-bundle (`74dfe8a5`) ;
- R-ENV-02 : `PYX` ajouté à la liste blanche, ancré sur `-I $PYX` (`69fc6e0b`, `c80d49f2`, mutant tué) ;
- notes périmées de HOOKS-CONTRAT-SORTIE (§6 et note du n°32) ;
- cartes `.planning/codebase/*` en v2.11.0.

**Escaladés** : aucun conflit de fond. Tous sont couverts par une décision consignée.

## Versions renumérotées

`planning-core` : Phase 45 v2.9.0 → v2.11.0, Phase 46 v2.10.0 → v2.12.0. Aucune release, aucun tag.
Les artefacts historiques de phase ne sont pas réécrits. La correspondance est dans les deux entrées CHANGELOG.
Les lignes ROADMAP, REQUIREMENTS et STATE du compartiment portent une annotation de renumérotation.

## SHA (avant → après, tous poussés en fast-forward)

| Branche | Avant | Après |
|---|---|---|
| gouvernance/phase-45-execution (#124) | 88bcd0d3 | 683b3d5b |
| gouvernance/phase-46-cadrage (#133) | 164d7537 | 5afebece |
| gouvernance/phase-46-execution (#136) | 78808126 | f876dcc6 |
| gouvernance/phase-46.1-cadrage (#146) | b73885c8 | 0cd2d9ed |
| gouvernance/phase-46.1-execution (sans PR) | 4c51b7d0 | 6f5bd294 + commit de suivi |
| fix/manifeste-check-agents-2026-12 (#262, neuve) | — | dd5c4f2a |

## Revues

| Nœud | Statut | Findings |
|---|---|---|
| revue-m45 | passed | F1, F2, F3 corrigés (`c80d49f2`, `3c5590cc`, `021225c2`) |
| revue-m46 | gaps_found (LOW ×3) | 2 corrigés (`683b3d5b`, `f876dcc6`) ; titre de #136 corrigé |
| revue-m461 | passed | gel 46.1 intact (`shasum -c` OK, diff vide), 0 fusion silencieusement fausse sur 12 merges |

## Preuves E6

Ces commandes ont été rejouées par les workers sur la tête de chaque niveau, sous `HOME` temporaire. Les sorties
complètes sont dans le scratchpad de session (m45, m46, m461, rv45, rv46, rv461).

| Niveau | Commande | rc | Sortie |
|---|---|---|---|
| 46.1 | 19 suites `plugin/planning-core/scripts/tests/*.sh`, dont `test-recalc-planning`, `test-planning-gates` (524 s), `test-planning-prefilter` (1441 s, détachée) | 0 | toutes vertes, jouées une par une |
| 46.1 | `plugin/_internal/tests/test-planning-hook-installed.sh` (rejeu isolé) | 0 | `29 OK · 0 KO` (le rouge en série venait du `meta` du verrou qui bougeait) |
| 46.1 | `scripts/tests/test-hook-exit-parc.sh` | 0 | `42 OK / 0 KO` |
| 46.1 | `check-python-isolation.sh --min-sites 40` | 0 | `49 invocation(s) … toutes isolées` |
| 46.1 | `replay-ci-jobs.sh --job gates` | 0 | `21 rejouee(s), 4 sautee(s), 0 en echec` |
| 46.1 | `check-state-integrity.sh --file .planning/workstreams/gouvernance/STATE.md` | 0 | conforme ; frontmatter fermé l.26 |
| 46.1 | `check-phase-validation.sh --phase 46.1 --ws gouvernance` | 0 | `PHASE 46.1 validee` |
| 46 | `test-vibeflow-update.sh` (rejeu isolé) | 0 | `100 OK / 0 KO / 3 SKIP` |
| 45 | `test-planning-gates.sh` | 0 | `461 OK · 0 KO` |
| #262 | 3 étapes check-agents --strict, avant → après | 1 → 0 | `7 échec(s)` → `0 échec(s)` |

## CI GitHub

**Bloquée, rien n'a tourné** : « The job was not started because your account is locked due to a billing
issue ». Cela touche #124, #133, #136, #146 et #262, sur 12 jobs chacune. Ce n'est pas un rouge du code. Une fois
la facturation réglée, relancer les runs (`gh run rerun <id>`) ou pousser un commit vide. Les preuves locales
ci-dessus tiennent lieu de CI en attendant.

## À relayer à la reprise de la 46.1 (hors périmètre, non corrigé)

`46.1-BASE.txt`, la base gelée de non-régression mesurée le 2026-10-13 sur `c702f772`, couvre 110 suites. La tête
resynchronisée en découvre **202**. Les 92 suites en plus viennent toutes de main (cockpit 61, conductor 14, …),
et aucune suite de la base n'a disparu. L'outil `46.1-CONTROLES.sh` n'admet aucune remesure de la BASE (« jamais
réécrite »). Avant le rejeu du jalon 1, il faut trancher : regel tracé avec une remesure sur la tête
resynchronisée, ou rejeu restreint aux 110 suites de la base. C'est une décision de la Phase 46.1 (P461-D-16).

## État des PR et ordre de merge proposé

1. **#262** (manifeste, vers `main`) : indépendante. Une fois mergée, la pile la contient déjà.
2. **#124** (Phase 45, vers `main`) : en `CHANGES_REQUESTED` (Samuel, 2026-10-01). Le pré-filtre demandé a été
   livré (réponse du 2026-10-03). Il faut la re-revue de Samuel ou un contournement D-02bis tracé. Aucun chemin
   CODEOWNERS n'est touché par la pile.
3. **#133** (46-cadrage, vers 45), puis **#136** (Phase 46, vers 46-cadrage). Une fois #124 mergée, rebaser la
   base de #133 sur `main` via l'interface : la base change, l'historique ne change pas.
4. **#146** (46.1-cadrage) et **#147** (47-cadrage), toutes deux sur 46-execution. #147 n'a pas été resynchronisée
   (worktree d'agent tiers, hors périmètre) : un merge de 46-execution y sera nécessaire.

Phase 46 : exécutée et vérifiée 11/11, avec 3 points sous arbitrage dans `46-VERIFICATION.md`. Sa clôture ne
tombe pas mécaniquement : je ne la propose pas.

## Coût

Minds dispatchés : 8.
- 4 `vf-coder` : exec-m45, exec-m46 + correctif 45, cascade jusqu'à 46.1, manifeste.
- 3 `vf-reviewer` : m45, m46, m461.
- 1 `general-purpose` : la recherche du manifeste.

Tokens des sous-agents : environ 1,64 M (329k + 158k + 282k + 154k + 258k + 103k + 154k + 202k).
Tours de correction : 1 par niveau, sans reopen.

## Next step

Faire régler la facturation GitHub, puis relancer la CI sur #262, #124 et #136. Ensuite, la reprise de la
Phase 46.1 : trancher le sort de `46.1-BASE.txt`, puis rejouer le jalon 1 avant l'armement de G4.
