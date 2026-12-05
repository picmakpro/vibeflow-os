# Mission 2026-12-03 — reprise de la Phase 46.1 (gouvernance) : jalon 1 rejoué, armement de G4

**Manager :** `vf-dev-manager-p461-reprise`
**Mandat :** autonomie complète (Willy, /vf-auto session principale, 2026-12-03) ; design off ; merge, release,
tag et Phase 47 hors périmètre.
**Branche :** `gouvernance/phase-46.1-execution`, tête de départ `3f6e4c9a`, à jour avec origin ; worktree
`.claude/worktrees/gouvernance-46-1`.
**Verrou :** acquis `--ws=gouvernance`, génération `DRIVER.lock.gen.1796337571.73657`, 0 orphelin.
**Invariants :** `check-mission-invariants.sh` → 3 (SAIN).
**Flags d'enchaînement :** `gsd-run.sh config-get --ws gouvernance` → `workflow._auto_chain_active=false`,
`workflow.auto_advance=false` (lus avant toute écriture : aucune écriture faite).
**Budget :** snapshot posé sous la génération de cette mission (`check-mission-exit.sh --budget-snapshot --ws gouvernance`).
**Outil de phase :** `46.1-CONTROLES.sh empreinte` → `EMPREINTE ok … regels=1`, rc 0.
**Décision du head relayée :** P461-HEAD-D-01 (délégation Willy, /vf-auto session principale, 2026-12-03) — base
gelée gardée, non-régression jugée sur les 110 suites d'origine, les 92 suites venues de main rejouées à titre
informatif ; un rouge de ces 92 imputable au code de la 46.1 reste bloquant.

## Plan de bataille (DAG `2026-12-03-gouvernance-46-1-reprise.dag.json`)

```
jalon1-r2 (manager, détaché) ─┐
ckpt-g4-question ─────────────┴→ exec-05 → 06 → 15 → 07 → 08 → 09 → 16 → 10
  → revue-6 ∥ audit-6 ∥ nonreg-6 (jalon 2) → exec-11 [CKPT rejeu réel 6] → exec-12 [CKPT G4′] → exec-13
  → final (revue, audit, vérification, jalon 3) → docs
```

Le plan 11 (rejeu réel 6) n'est couvert par aucune décision consignée : les autorisations du 2026-10-14
excluent le rejeu 6. Il remontera en `human_needed` quand il sera atteint.

## Constats d'ouverture

1. `46.1-CONTROLES.sh jalon 1` → `JALON-ECART jalon-perime`, rc 1 : `planning-hook.sh` a changé depuis
   `9cbdf16e`. Attendu, le jalon se rejoue.
2. **Écart avec ce qui a été présenté à Willy le 2026-10-14 (sortie (3) du CKPT-G4).** Sonde lecture seule du
   manager sur `3f6e4c9a` :
   `46.1-CONTROLES.sh armement --gate=G4 --simuler-arme --releve=<relevé 5b> --etape=5 --lab=… --lab=…` →
   `RELEVE-COHERENCE ok` · `ARMEMENT-ECART code-diverge plugin/planning-core/scripts/planning-hook.sh commits=3` ·
   `ARMEMENT-COHERENCE ECART`. Présenté le 2026-10-14 : `ARMEMENT-COHERENCE ok`.
   Cause : la resync du 2026-12-03 (`10a696b3`, porté par les merges `074a3e04` et `738fde14`) ajoute au hook
   `PYX="-Xutf8"` et passe l'appel Python de `-I -S` à `-I $PYX -S` (hotfix H-1 de main,
   `check-python-isolation.sh`). C'est 3 lignes, mais le relevé 5b (`COMMIT-REJOUE a5afff41`) a rejoué l'ancien
   code. La règle P461-D-07 exige l'identité d'octets ; le `<verify>` de la Tâche 2 du plan 05 la contrôle.
   → Conformément au brief : **arrêt avant l'armement**, question relayée (CKPT-G4-bis ci-dessous).

## Checkpoints en attente

### CKPT-G4-bis — plan 46.1-05, Tâche 1, posé le 2026-12-03

Relayé à la session principale par `SendMessage(main)`. Options :

- **`nouveau-rejeu-5b`** (recommandé) : rejouer le relevé réel 5b sur la tête courante (lecture seule, une
  lecture, labs au repos). Il faut que les deux labs soient au repos (0 processus avec un répertoire courant ou
  un fichier ouvert dessous). Si ce n'est pas le cas, Willy les met lui-même au repos ou autorise de nouveau
  l'arrêt borné au lab : les autorisations du 2026-10-14 valaient pour CE rejeu seulement. Ensuite les sorties
  (0) à (7) sont re-mesurées et l'armement suit la réponse `armer-g4` du 2026-10-17 si tout est conforme.
- **`armer-g4-garder`** : armer G4 sur le relevé 5b et consigner une ligne `DECISION-G4 garder-g4` (canal,
  date) au relevé. Le `<verify>` du plan passe alors par `armement --gate=G4 --garder-g4`, un mécanisme conçu
  pour P461-D-17. C'est une déviation de plan : le contrôle sur le même code est remplacé par une décision
  tracée.
- **`ne-pas-armer`** (repli sûr) : G4 reste en observation. Les plans 06 à 10 continuent, mais le plan 12
  tombe dans le cas C : G4′ ne peut pas être armé. La phase perd son objectif d'armement, sauf replanification.

Jalon 1 : en cours (détaché, 202 suites, borne 28 994 s). Son résultat sera joint à la re-mesure.

### Décision sur le CKPT-G4-bis — P461-HEAD-D-02 (head sous délégation, /vf-auto session principale, 2026-12-03)

Ce n'est PAS une réponse verbatim de Willy. Décision du head sous délégation de Willy (/vf-auto, session
principale, 2026-12-03 : « complète autonomie… pas besoin de me mettre dans la boucle ») :

- Option retenue : `nouveau-rejeu-5b`, **sans aucun arrêt de processus** : aucune nouvelle autorisation d'arrêt.
- Avant le rejeu, le repos des deux labs est sondé en lecture seule. Labs au repos : rejeu 5b sur la tête
  courante, re-mesure de (0) à (7), puis armement selon « armer-g4 » (Willy, 2026-10-17), avec les conditions
  d'arrêt habituelles.
- Labs pas au repos : on ne touche à rien. G4 reste en observation et les plans 06 à 10 continuent. Le repos est
  re-sondé passivement à chaque fin de plan. S'il n'est toujours pas atteint au plan 12 (cas C), arrêt en
  `human_needed`, avec une seule demande à Willy : mettre lui-même les deux labs au repos.
- Option `armer-g4-garder` écartée : elle remplace un contrôle d'identité d'octets par une déclaration.

### Sondes de repos (lecture seule, `lsof -n -F pcn`, `LC_ALL=C`, filtre `<lab>` ou `<lab>/…`)

| Moment | `~/jarvis-keystone` | `~/BusinessFlow-Lab` |
|---|---|---|
| 2026-12-03, ouverture (avant 06) | 0 | 2 (`zsh` ×2) → pas au repos |

## Décisions du manager (préfixe P461-MGR)

- **P461-MGR-D-01 — ancre des invariants rebasée de `8519c402` à `3f6e4c9a`.** Sur la tête de départ,
  `46.1-CONTROLES.sh invariants --base=8519c402` rend `INVARIANTS-BILAN ecarts=4` : `fichier VERSION`,
  `plugin/.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json` et
  `scripts/tests/test-role-hook-vs-check-agents.sh`. Ces 4 écarts viennent tous de la resync. La fusion
  d'origin/main v2.76.0 a apporté les versions et l'instantané d'agents de product-team-bundle (`74dfe8a5`).
  Avant la resync, `git diff --stat 8519c402 4c51b7d0` sur ces 4 fichiers est vide : la phase ne les a jamais
  touchés. Avec `--base=3f6e4c9a`, on a `ecarts=0`, `role ok`, `tag ok`. La force du contrôle est la même : toute
  modification de ces fichiers ou des fonctions de rôle par la phase après la resync rougit encore. Les fonctions
  de rôle étaient déjà identiques à `8519c402` (`role ok` sur l'ancienne ancre). Il ne s'agit pas d'un regel de
  l'outil : seul l'argument `--base` des commandes `invariants` des plans restants change.
  `45-CONTROLE-MARQUEUR.sh --base=8519c402`, toujours en code 0, n'est pas touché.
- **P461-MGR-D-02 — plan 06 lancé alors que le plan 05 est suspendu** (application de P461-HEAD-D-02). Le
  rapatriement de chaque plan dans le worktree principal attend la fin du jalon 1 en cours, pour qu'aucune suite
  du jalon ne tourne sur un code qui bouge.
- **P461-MGR-D-03 — ancre du contrôle de marqueur rebasée de `8519c402` à `3f6e4c9a`** (finding `ask-user` de
  exec-06, tranché par le manager). `45-CONTROLE-MARQUEUR.sh --base=8519c402` rend `commits=97 sans-marqueur=25`,
  code 1 : ces 25 commits sont des commits de main apportés par la fusion de la resync. Avec `--base=3f6e4c9a`, on
  obtient `commits=3 sans-marqueur=0`. Les commits de la phase antérieurs à la resync ont déjà été jugés par le
  critère de leur propre plan. Le rebasage est fait en tête de la branche de exec-15. (Ma première lecture de ce
  contrôle, faite au démarrage, prenait le code du `tail` pour celui du contrôle : c'était une erreur de mesure,
  corrigée par le worker.)

## Déroulé

1. **exec-06** (vf-coder, inline, worktree `p461-06-exec`, branche `gouvernance/p461-06-exec`).
   - Commits : ancre `f56b425b` (sur la branche de la phase, `.planning/` seul, 23 occurrences dans 11 plans), puis
     `fb182952`, `276b0ac8`, `5dd25660` et le SUMMARY `2459c95c`.
   - Suites par l'outil, toutes en code 0 : `test-g4p-sortie-brute` (86 s, exiges 5/5), `test-role-hook-vs-check-agents`
     (6 OK), `test-planning-hook-installed` (29 OK), `test-rejeu-gates` (593 s pour une borne de 609, 104 OK),
     `test-planning-gates` (593 s, exiges 4/4). `releve-chaine` : armable/armable/non-armable, cohérence ok.
     `invariants --base=3f6e4c9a` : `ecarts=0`.
   - Mutants tués : MUT-G4P-UNION, MUT-G4P-ROLE (re-ciblé), MUT-G4P-CAPACITE, MUT-REJEU-G4P-AMBIGU,
     MUT-REJEU-AGENT-ID-OUTIL, MUT-REJEU-G4P-BASH (re-ciblé). Limite (bv) posée.
   - Repos sondé en fin de plan : jarvis 0, BusinessFlow 2 (`zsh`), donc pas au repos.
2. **exec-15** (vf-coder, inline, branche `gouvernance/p461-15-exec` depuis `2459c95c`) : commit D-03 `feb61435`
   (9 plans, 9/9 lignes ; le plan 11 n'en portait pas), banc `f88cbfe2`, SUMMARY `11d67a52`.
   `test-g4p-sortie-brute` 28 OK, exiges 11/11, code 0 ; `invariants` `ecarts=0` ; marqueur
   `commits=4 sans-marqueur=0`. Six mutants tués (INCOMPLET, NON-LISTABLE, ILLISIBLE, RECURSIF,
   TOUS-EXCLUS, AUCUNE). Hook non touché. Repos sondé en fin de plan : 0 / 2 (`zsh`).

### Incident d'exploitation de la nuit du 2026-12-03 au 2026-12-04

1. **Saturation du poste (vers 01:00-01:45).** La charge a atteint 330 pour 8 cœurs. La cause était 18 processus
   `node --test` orphelins de la mission OpenCode (`$TMPDIR/vf-mut-*`, créés par
   `plugin/opencode/tests/plugin/helpers/mutate.mjs` du worktree opencode-edition). Je l'ai signalé à la session
   principale, qui les a tués vers 01:44. Aucun processus d'une autre mission n'a été touché par cette mission.
2. **Quota d'API hebdomadaire atteint (429).** La session et le vf-coder de exec-07 se sont arrêtés. Willy a
   remis un compte avec quota (relais du coordinateur, session principale, 2026-12-04).
3. **Reprise (2026-12-04 ~09:35).**
   - Le verrou était encore à moi (même génération, `stale` par âge). `heartbeat` a été accepté, rien n'a été
     élagué.
   - Registre : 1 entrée `running` (exec-07). Le worker a été réveillé par `SendMessage` avec un mandat ciblé :
     d'abord lire ses dossiers de détachement, ne doubler aucune suite.
   - Jalon 1 : terminé seul à 04:13 (`fin.txt rc=1`).
   - CI GitHub : toujours bloquée. Annotation du job 144650490557 : « The job was not started because your account
     is locked due to a billing issue. »
   - Repos des labs : jarvis 0, BusinessFlow 2 (`zsh`).

## Jalon 1 rejoué (geste du manager, P461-D-16, P461-HEAD-D-01)

Commande : `46.1-CONTROLES.sh toutes --contre-base --detache=<scratchpad>/p461-reprise-jalon1-r2`, lancée le
2026-12-03 à 23:41 CET sur `3f6e4c9a`, terminée seule le 2026-12-04 à 04:13 (`fin.txt rc=1`). Pendant le rejeu, aucun
commit n'a atterri sous `plugin/` ou `scripts/` dans le worktree : les plans 06 et 15 sont restés sur leurs branches
jusqu'à la fin.

```
TOUTES-BILAN suites=202 vertes=189 rouges=13 zero-ok=0 s=16320
TOUTES-CONTRE-BASE rouges=13 sur-base=6 hors-base=7
```

| Suite | Base (110) ? | Rejeu isolé tête | Export origin/main `de19669b` | Verdict |
|---|---|---|---|---|
| `test-check-description-fidelity`, `test-check-planning-not-inflight`, `test-dag`, `test-split-planning`, `test-check-gsd-config`, `test-quick-validate` | oui, rouges à la base | — | — | préexistants (`rouge-sur-base=oui`) |
| `_internal/test-vf-portable` | oui (vert à la base) | rc 1 (T2) | rc 1, même T2 | préexistant venu de main : `type` localisé (fr_FR), `grep 'is a function'` ; sous `LC_ALL=C`, 16 ok 0 ko |
| `cockpit-lancer-bandeau` | non (main) | rc 1 (4 FAIL M-FOCUS-*) | rc 1, mêmes 4 | préexistant venu de main |
| `cockpit-securite` | non | rc 1 (FB3.5, borne de 10 s) | rc 1, même FAIL | préexistant venu de main (temporel) |
| `cockpit-transcript` | non | rc 1 (T27.C1, T24F4.1) | rc 1, mêmes 2 | préexistant venu de main |
| `cockpit-projet` | non | rc 1 (O4.3, O4.4, O4.6, O6.17p, O6.10, P10.1 croissance) | **non rejoué** : il fallait 2 h et plus, et la priorité OpenCode est passée devant (Willy, via le pilote, 2026-12-04) | classé préexistant **par construction** : `plugin/cockpit` est identique à main (`git diff de19669b HEAD -- plugin/cockpit` vide), et la suite ne lit aucun fichier modifié par la pile gouvernance |
| `cockpit-equipe` | non | rc 0 | rc 0 | instable (non reproduit) |
| `cockpit-git-details` | non | 1er rejeu rc 1 (X6.2, temporel), 2e rejeu rc 0 | rc 0 | instable (non reproduit) |

Ligne consignée dans `46.1-JALONS.txt`, qui remplace celle de `9cbdf16e` (reprise ici pour l'historique : `JALON 1
commit=9cbdf16e… TOUTES-BILAN suites=110 vertes=103 rouges=7 … imputables=0 preexistants=7 instables=0`) :
`JALON 1 commit=3f6e4c9a… date=2026-12-03T22:41:10Z TOUTES-BILAN suites=202 vertes=189 rouges=13 zero-ok=0 s=16320
imputables=0 preexistants=11 instables=2`.

**Verdict P461-HEAD-D-01** :
- Sur les 110 suites de la base, 0 régression imputable : 6 rouges préexistants, plus `test-vf-portable`, venu de main
  et dû à la locale.
- Sur les 92 suites venues de main, 6 rouges, aucun imputable à la 46.1.

**Péremption assumée** : `jalon 1` rend maintenant `JALON-ECART jalon-perime`, parce que le plan 06 a modifié
`planning-hook.sh` après `3f6e4c9a`. Si les labs atteignent le repos et que le plan 05 reprend, le jalon 1 devra être
rejoué sur la tête de ce moment-là. C'est un prérequis du plan 05, pas une régression.

### Redémarrage du Mac (2026-12-04 ~12:44)

- **Avant le redémarrage**, la priorité est passée à la mission OpenCode (Willy, via le pilote, session principale,
  2026-12-04 12:11) : au plus une suite lourde à la fois, mise en file quand la charge dépasse 16, rien de tué. En
  application :
  - J'ai arrêté ma propre boucle d'attribution (le côté main de `cockpit-projet` n'a jamais été lancé).
  - J'ai relayé la consigne au worker de exec-07.
- **À la reprise (13:45)** :
  - Le scratchpad sous /private/tmp a été vidé. Les attributions du jalon 1 étaient déjà consignées ci-dessus.
  - Le verrou était périmé : j'ai fait `takeover` sous le même owner (génération
    `DRIVER.lock.gen.1796388262.58064`), invariants 3.
  - L'orphelin exec-07 (processus absents après le redémarrage) est fermé `stopped`, puis réenregistré et réveillé par
    `SendMessage` : les suites restantes sont rejouées en `-r3`, les vertes déjà acquises sont citées sans être
    rejouées.
  - `46.1-JALONS.txt` modifié, non commité : c'est mon écriture complète de la ligne JALON 1 de 3f6e4c9a, pas une
    écriture interrompue.
  - Repos des labs : à re-sonder en fin de plan 07.
3. **exec-07** (vf-coder, branche `gouvernance/p461-07-exec` depuis `11d67a52`).
   - Mandat interrompu deux fois (quota 429, puis redémarrage du Mac), repris deux fois par `SendMessage`.
   - Commits : `7a01af6e`, `7e3bd1da`, `ae01b03f`, puis le correctif `d7a93428`. Rouge imputable trouvé par
     `test-planning-hook-installed` (MUT-DEV-ADHESION) : une seule ligne d'adhésion pour tous les événements. SUMMARY
     `4ca1b160`. Fast-forward dans la branche de la phase.
   - Suites finales en `-r3`, une à la fois après test de charge, toutes en code 0 : `test-g4p-sortie-brute` (700 s,
     11/11), `test-planning-gates` (1958 s), `test-planning-prefilter` (2952 s). `invariants` ecarts=0, marqueur
     `commits=8 sans-marqueur=0`.
   - Cinq vertes, plus cloture-gates et rejeu-gates, ont perdu leur sortie au redémarrage : chiffres relevés avant la
     perte.
   - 5 mutants A3 tués. Déviations : `pkill` sur son propre `imputer` ; un rejeu r2 rouge en parallèle, vert seul.
   - `test-planning-hook-registered.sh` : la CI fait autorité mais elle est bloquée, donc rejeu local par le manager
     (ci-dessous).
   - Repos des labs en fin de plan : 0 / 2 (`zsh`).
   **`test-planning-hook-registered.sh` sur `7ec439d0`** (rejeu local par le manager, HOME temporaire, seule suite
   lourde de la 46.1 à ce moment, charge 35-46) : rc 1, `== Résultat : 111 OK · 3 KO ==`, `DUREE s=2120`. Les 3 KO
   sont tous **temporels** :
   - R-PERF, mode C : deny en 5,69 s pour un plafond de 5 s ;
   - R-PERF, mode A : silence en 5,58 s pour un plafond de 5 s ;
   - R-DOUTE-03 : t_max 3,78 s pour un plafond de 2 s, alors que le fonctionnel est conforme (2500/2500 refusées,
     témoins 500/500).

   Toutes les assertions fonctionnelles et tous les mutants sont verts. La suite était déjà rouge à la base
   (`rc=1 s=584`). Classement : **instable (charge)**, conforme à la décision de la mission d'origine (un rouge qui
   n'est qu'une borne de durée sous charge). **Limite** : la CI Linux devait trancher cette suite, mais elle est
   bloquée. À relire dès que la facturation est réglée.
4. **exec-08** (vf-coder, branche `gouvernance/p461-08-exec` depuis `7ec439d0`).
   - Commits : `9725ddd3` (clause `CLAUDE_PROJECT_DIR` de `vf_pre` ×5, référence du canary, R-EVT-09), `f5f44752`
     (PF-EVT-04), `714a65d8` (coût mesuré), `f7da73f1` (motif de MUT-I-SANS-CWD-PROCESSUS), SUMMARY `40795ce8`.
     Fast-forward.
   - Suites : prefilter r2 40 OK (exiges 9/9). planning-gates 499 OK · 1 KO (R-DEFS-02, plafond de 2 s sous charge,
     vert deux fois seul) : instable. rejeu-gates et g4p-sortie-brute : `duree-plafond` seul. Les autres suites du
     plan sont vertes. `invariants` ecarts=0, marqueur 11/0.
   - 4 mutants tués.
   - Déviations : **PF-00** admet désormais la clause exacte, en un seul exemplaire (exception de forme, pas de
     propriété) ; renvoi aux entrées n°33/36 de HOOKS-CONTRAT-SORTIE.
   - **P461-MGR-D-04, détection du JSON compact** (`ask-user` du worker, tranché par le manager) :
     - Constat : un payload d'une ligne avec une espace après les deux-points n'est pas reconnu par la clause, le
       pré-filtre court-circuite sans lire le projet de session.
     - Décision : accepté comme **limite nommée**, même classe que l'hypothèse de JSON compact de la couche shell
       existante (le harnais émet du JSON compact). Pas d'élargissement dans ce plan : il toucherait la commande ×5,
       la référence du canary, PF-00 et PF-EVT-04.
     - Le point est transmis au juge (audit-6) pour vérifier que la limite est écrite dans la référence. S'il juge
       que c'est un fail-open à fermer, un lot de correction passe avant le jalon 2.
   - Repos des labs en fin de plan : 0 / 2 (`zsh`).
   **`test-planning-hook-registered.sh` sur `40795ce8`** (rejeu local par le manager) : rc 1,
   `== Résultat : 114 OK · 1 KO ==`, `DUREE s=1371`. Le seul KO est R-DOUTE-03, temporel (t_max 2,12 s pour un plafond
   de 2 s, fonctionnel conforme), donc instable (charge). R-EVT-09 est vert (53 rejeux sous 4 shells) et
   MUT-EVT-PROJET est tué : la preuve que le worker avait faite hors suite est confirmée dans la suite complète.
5. **exec-09** (vf-coder, branche `gouvernance/p461-09-exec` depuis `40795ce8`).
   - Commits : `d3d4ef3c` (compteur propre par agent_id sous verrou, `.planning/g4p-etat.log`), `b8f89649` (jamais
     rejugé après hand-back, `stop_hook_active`), `f4fb543b` (cohérence du rejeu), SUMMARY `05c6fea2`.
     Fast-forward.
   - Toutes les suites du plan en code 0 et 0 KO. `duree-plafond` seul sur rejeu-gates (928 > 609) et role-hook (85 > 81),
     classés instables.
   - 8 mutants tués. `invariants` ecarts=0, marqueur 14/0.
   - Repos des labs en fin de plan : 0 / 2 (`zsh`).
   **`test-planning-hook-registered.sh` sur `05c6fea2`** : `114 OK · 1 KO`, rc 1, 1359 s. Le seul KO est R-DOUTE-03,
   temporel (t_max 2,13 s pour un plafond de 2 s, fonctionnel conforme) : instable (charge), même constat qu'après le
   plan 08.
6. **exec-16** (vf-coder, branche `gouvernance/p461-16-exec` depuis `05c6fea2`).
   - Commits : `49c194d7` (R-G4P-13, bords de l'état), `b3639295` (état protégé par G6, connu du recalcul, ignoré par
     git), SUMMARY `9f180046`. Fast-forward.
   - Aucune suite rouge de contenu. `duree-plafond` seul sur recalc-planning (261 > 198, parent 248), rejeu-gates
     (824 > 609) et role-hook (122 > 81, parent 96) : instables.
   - 7 mutants neufs tués. `invariants` ecarts=0, marqueur 16/0.
   - Repos des labs en fin de plan : 0 / 2 (`zsh`).
   **`test-planning-hook-registered.sh` sur `9f180046`** : `114 OK · 1 KO`, rc 1, 1294 s. Le seul KO est R-DOUTE-03,
   temporel (t_max 2,39 s pour un plafond de 2 s, fonctionnel conforme) : instable, constat stable depuis le plan 08.
7. **exec-10** (vf-coder, branche `gouvernance/p461-10-exec` depuis `9f180046`).
   - Commits : `e9e447d2` (trace de la panne du cœur sur SubagentStop), `7242b516` (canary G4P-sequence), `f36141f2`
     (limites et contrat de sortie), SUMMARY `822ff26a`. Fast-forward.
   - Limites : (bs) réécrite (préalables levés), (ap) complétée, (by) et (bz) posées. **(ca) neuve, limite
     P461-MGR-D-04** : le pré-filtre et la couche shell ne reconnaissent que le JSON compact. Le tuple est dans
     LIMITES_REFERENCE.
   - Suites nommées en code 0. Exception : rejeu-gates, `duree-plafond` seul en r1 (1461 s, charge jusqu'à 360) et en
     r2 (775 s), classé instable. Sur autorisation du manager, le worker a arrêté son propre `imputer` (inutile pour
     un `duree-plafond` seul).
   - 4 mutants tués. `etat-reference` ecarts=0, `invariants` ecarts=0, marqueur 0.
   - Repos des labs en fin de plan : 0 / 2 (`zsh`).
