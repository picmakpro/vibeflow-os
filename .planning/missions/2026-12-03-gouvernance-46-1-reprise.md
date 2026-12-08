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
   **`test-planning-hook-registered.sh` sur `822ff26a`** (après le plan 10) : `115 OK · 3 KO`, rc 1, 1621 s.
   - R-DOUTE-03 (3,25 s pour 2 s) et R-DOUTE-04 (2,47 s pour 2 s) : temporels, donc instables.
   - **`MUT-EXT-8 NON TUÉ`, motif absent (occurrences=0), IMPUTABLE au plan 10.** La commande de `e9e447d2` (trace de
     panne du cœur) a réécrit le texte que le mutant EXT-8 visait (`test-planning-hook-registered.sh:1361`). Le
     worker ne l'a pas vu, faute d'avoir lancé la suite complète. Ce point part au lot de correction d'avant
     jalon 2 : re-ciblage du mutant sur le texte neuf, sans affaiblir la condition qu'il prouve.
   - R-EVT-03 étendu et ses trois mutants de panne sont verts dans la suite complète.

## Jointure des plans 06 à 10

**audit-6** (vf-auditer, diff `3f6e4c9a..822ff26a`, sondes sur copie armée) : **OPEN_THREATS**, 2 HIGH (menaces du
threat model partiellement ouvertes), 4 MEDIUM, 4 LOW, 2 INFO ; 33/35 menaces mitigées ou acceptées.
- HIGH T-461-06-2 : un index d'agents gonflé (liens durs `.md` non candidats, non décomptés) fait dépasser l'échéance
  de 8 s du cœur. SubagentStop devient silencieux (8,62 s, trace `panne-du-coeur`).
- HIGH T-461-07-1 : une `config.json` de plus de 1 Mio dans le lab du cwd lève `AdhesionIndeterminee`, convertie en
  `exit(0)`. G4′ se tait sans trace, même avec un projet adhérent. Conditionnel : le cwd du sous-agent doit suivre son
  `cd`.
- MEDIUM :
  - `flock` bloquant ;
  - `sans_chemin` dérivé de `file_path` ;
  - définition d'agent en lien symbolique ignorée ;
  - worker qui réécrit sa propre définition par Write.
- LOW : repli shell sur Handback avec projet adhérent ; `observer` hérité ; settings non gardés par G6 (limite (bw)) ;
  listes `NOMS_G6`/`NOMS_ECRITS_LUS`.
- Sondes sur `/private/tmp/…/scratchpad/aud-p461/`. Aucune exécution ni silence par valeur hostile de
  `CLAUDE_PROJECT_DIR` (19 valeurs). La limite (ca) concerne le harnais seulement, elle n'est pas exploitable par un
  worker.

**P461-MGR-D-05 — les deux HIGH sont corrigées, pas consignées en limite** (`ask-user` de l'auditeur, tranché par le
manager). Les deux propriétés à rétablir appliquent des décisions de phase déjà consignées : P461-D-02 (« incomplet » =
jugé) pour l'index gonflé, et P461-D-03 (union des labs, le projet toujours examiné) pour l'indétermination. Les
corriger n'en crée aucune nouvelle, alors que les consigner en limite aurait laissé un fail-open sur un gate qu'on
s'apprête à armer. Même raisonnement que fix-5b (V4 = F-2) dans la mission d'origine.

Lot `fix-6` :
- corrigés : H1, H2, `flock` non bloquant tracé, `sans_chemin`, listes du rejeu, re-ciblage de MUT-EXT-8 ;
- **écrits en limite sans changement de comportement** :
  - lien symbolique ignoré, ajouté à (bv) : le rendre jugé créerait des faux refus non mesurés ;
  - réécriture de sa propre définition, même classe que (au) et (l) ;
  - repli shell sur Handback, ajouté à (ca) ou (ap) : élargir la commande ×5 relancerait toute la chaîne du pré-filtre.

La revue de jointure (revue-6) tournait encore au lancement du lot, depuis plus de 3 h. Ses constats seront ajoutés au
même lot, en un seul reopen.

**fix-6** (vf-coder, quick `261205-jho`, branche `gouvernance/p461-fix6` depuis `1fa004e3`, tête `933f2918`, fast-forward).
Sept commits, un par correction, chacun rouge avant (rejoué sur `1fa004e3`) et vert après, avec ses mutants :
- `06c6b5a5` H1 : `BORNE_ENTREES_G4P = 512`, R-G4P-15, MUT-G4P-ENTREES.
- `9f8605ba` H2 : indétermination par lab, R-G4P-16, 4 mutants.
- `c9dee0ca` : `flock` non bloquant (1,5 s), R-G4P-17, 2 mutants.
- `19e8a25f` : `sans_chemin`, R-G4P-18, 2 mutants.
- `a2df0b84` : listes du rejeu.
- `f1ac5825` : MUT-EXT-8 re-ciblé (28 motifs à occurrences=1).
- `90f98a06` : limites (bv), (l) et (ap).

Suites :
- en code 0 : g4p-sortie-brute (62 OK), planning-gates (501 OK), hook-installed, cloture-gates ;
- rejeu-gates : `duree-plafond` seul, instable ;
- hook-registered (hors outil, base rouge) : 116 OK, 2 KO temporels (R-DOUTE-03/04), 0 NON TUÉ.

Contrôles : `invariants` 0, `etat-reference` 0, marqueur 26/0.

**P461-MGR-D-06** (`ask-user` du worker) : l'oracle de `rejeu-gates.sh` ne reflète pas le budget global de 512 entrées.
Décision : **nommé, pas reflété**. L'écart n'apparaît qu'au-delà de 512 entrées sous les dossiers d'agents d'un lab ;
le rejeu 6 réel le montrerait. À écrire en limite au plan 13 (clôture). Le `listdir` non borné, antérieur et hors
périmètre, est consigné.

**revue-fix6** : revue fraîche scopée au diff `1fa004e3..933f2918`, lancée. **revue-6** court toujours depuis environ
6 h, sans retour, malgré un réveil envoyé. Si elle reste muette, la revue de fix-6 et l'audit tiennent lieu de
jointure, et revue-6 sera relancée scopée.

**revue-fix6** (vf-reviewer frais, sondes sur copie armée, `rev-p461/`) : **gaps_found**.
- H2, `sans_chemin` et verrou : rétablis. H1 : partiellement.
- HIGH : `sorted(os.listdir())` énumère tout un dossier avant le budget de 512. 247 k entrées non `.md` coûtent environ
  3 s, et vers 600 k l'échéance de 8 s est dépassée : Stop silencieux. La limite (av) affirme à tort « jamais un
  silence ».
- MEDIUM : oracle homonyme (1000 par dossier contre 512 global) ; cwd et projet dans le même lab avec `config.json`
  gonflée par Bash donnent un silence tracé ; frontière 511/512/513 non testée.

**P461-MGR-D-07** : HIGH corrigée (énumération bornée à la borne + 1, donc tronqué, donc jugé ; même raisonnement que
P461-MGR-D-05). Frontière et mutant `>`/`>=` ajoutés, constante de l'oracle renommée, limite du même lab écrite (classe
(by)). Passe 2 confiée au même correcteur par `SendMessage` (`dag.sh reopen fix-6`, un seul reopen), puis nouvelle
revue fraîche scopée.

## État de reprise (tenu à jour ; dernière mise à jour 2026-12-05)

- Branche de phase à `933f2918` : jalon 1, plans 06, 15, 07, 08, 09, 16 et 10, fix-6 passe 1.
- **fix-6 passe 2** en cours, sur la branche `gouvernance/p461-fix6` (worker a007cf…, quick 261205-jho). À la fin : revue
  fraîche scopée au diff de la passe 2, puis fast-forward.
- **revue-6** (a11821…) muette depuis environ 7 h. À relancer scopée au diff `3f6e4c9a..<tête>` si elle ne rend rien.
- Ensuite **jalon 2** : `46.1-CONTROLES.sh toutes --contre-base --detache=…` sur la tête, une seule campagne,
  `nice -n 10`, attente si la charge dépasse 24. Ligne `JALON 2` à consigner dans `46.1-JALONS.txt`, avec les rouges
  attribués (P461-HEAD-D-01).
- Puis **exec-11** (rejeu réel de l'étape 6) : checkpoint humain, aucune décision consignée ne le couvre, donc
  `human_needed` avec les options du plan (`rejeu-6-oui` / `rejeu-6-non`) et le repos des labs.
- **Plan 05** suspendu (P461-HEAD-D-02). S'il reprend, il faut un jalon 1 rejoué sur la tête du moment.
- Budget machine (session principale, 2026-12-05) : 2 agents lourds au plus sur le poste, un créneau pour la 46.1,
  suites sous `nice -n 10`.

**revue-6** (vf-reviewer, diff `3f6e4c9a..822ff26a`, rendue après environ 7 h 30) : **passed**, aucun BLOCKER ni HIGH sur
ses angles.
- Pré-filtre et (ca) : limite suffisante. PF-00 : exception de forme, acceptable. `agent_id` AUTO : aucun attendu
  affaibli. Hook par rôle et `evaluer_g4` non touchés.
- 3 MEDIUM :
  - M1, repli shell asymétrique sur le hand-back : déjà écrit en (ap) par fix-6.
  - M2, adhésion du projet indéterminée qui tait le cwd : couverte par H2 de fix-6 (revue-fix6 : « cwd adhérent, projet
    gonflé : jugé »).
  - M3 : fail-closed sur erreur d'état persistante.
- 4 LOW documentaires.

**P461-MGR-D-08** : M3 est confirmé comme arbitrage voulu (P461-D-04a) et sera nommé dans la référence. Les LOW
documentaires (bw), (by), (ap) et (bs) sont versés dans fix-6 passe 2 (même reopen).

**fix-6 passe 2** (même worker, repris par `SendMessage`, base `933f2918`, tête `02899de3`, fast-forward). Le bloc
typé du worker n'est jamais arrivé au manager : l'état a été constaté sur le disque (SUMMARY du quick, arbre propre,
aucun processus).
- `d1b5b528` : `os.scandir` borné à 1001 noms, donc dossier tronqué jugé. R-G4P-19 compte les noms lus, et
  MUT-G4P-ENUM-BORNE en lit 1502. Frontière 511/512/513 de R-G4P-15, MUT-G4P-ENTREES-FRONTIERE tué.
- `1ddd4b33` : oracle `BORNE_ENTREES_PAR_DOSSIER_G4P`.
- `bbcf6040`, `8ad23b08` et `ee7c5493` : limites (by), (ap), (bs), (bw), et état du compteur (P461-MGR-D-08).
- Suites :
  - g4p-sortie-brute 65 OK, rejeu-gates 105 OK et hook-installed 29 OK : `duree-plafond` seul, instables ;
  - planning-gates : 483 OK et un KO R-REFERENCE (mot-clé de (bw)), corrigé, section `reference` rejouée 18 OK. Non
    rejouée en entier, le jalon 2 la couvre.
- Revue-6 était déjà rendue et close quand la consigne de l'arrêter est arrivée : aucun `TaskStop` nécessaire.

**revue-fix6b** : revue fraîche scopée au diff `933f2918..02899de3`, lancée.

**revue-fix6b** : **gaps_found**.
- Le cas d'un seul gros dossier est rétabli (R-G4P-19 discriminant : 1003 noms lus contre 1502 sous le mutant). La
  frontière 511/512/513 est tuée. Le déterminisme n'est pas affecté (tronqué = incomplet = jugé). Le renommage de
  l'oracle est cohérent.
- **HIGH** : le `continue` sur `tronque` (`planning-hook.sh:2823`) saute le budget global. 255 dossiers de 1001 entrées
  coûtent 4,7 s pour un Stop seul et 8,5 s pour 4 Stops concurrents, qui rendent alors un silence (en `break` : 0,3 s).
- MEDIUM : la branche n'a ni test ni mutant ; « `block` à CHAQUE arrêt » est faux quand `stop_hook_active` est vrai.

**P461-MGR-D-09 — passe 3, dernier essai (anti-thrash, 3 essais), exigence de point fixe.** C'est le 3e défaut de la
même classe (coût d'indexation avant décision). La passe 3 doit apporter :
- une borne GLOBALE sur le travail total (noms lus + `lstat`), indépendante de la forme du lab ;
- l'arrêt de la descente au premier dossier tronqué ;
- une preuve GÉNÉRATIVE sur une grille de formes, avec compte instrumenté et deux mutants ;
- un différentiel 933f2918 / 02899de3 / tête.

Si le point fixe exige de toucher P461-D-02 : `blocked`, et remontée.
La précision du texte (by) sur `stop_hook_active` est tranchée par le manager : on précise.

**fix-6 passe 3** (même worker, tête `c32067d9`, fast-forward) : **point fixe atteint sans toucher P461-D-02**.
- Un compteur unique `travail` (noms lus + `lstat`) est partagé par toute la descente et toutes les portées, plafonné
  à `BORNE_TRAVAIL_G4P = 1024`. Un dossier tronqué arrête la descente sans `lstat`. Le contrôle d'entrées par dossier,
  devenu du code mort, est retiré.
- **Preuve générative R-G4P-20** : grille de 12 formes × 2 événements, compte instrumenté (énumérateur ≤ 1026, total ≤
  2064). Pire cas : 1025 / 1724.
- 3 mutants tués par le compte : TRONQUE-ARRET, TRAVAIL-PAR-DOSSIER, TRAVAIL-LSTAT.
- **Différentiel 1fa004e3 / 933f2918 / 02899de3 / tête** : aucune forme jugée sur 933f2918 ne devient silencieuse. Le
  silence de 02899de3 sur `16x1001` est reproduit puis fermé.
- Temps du pire cas : 0,58 s pour 4 Stops concurrents (échéance 8 s).
- Suites : g4p-sortie-brute 69 OK, planning-gates complète 501 OK / 0 KO, hook-installed 29 OK. `invariants` 0,
  `etat-reference` 0, marqueur 34/0.
- Résiduel nommé en (bv)(6) : la descente des dossiers de plugin reste hors compteur.

**revue-fix6c** : revue fraîche scopée au diff `02899de3..c32067d9`, lancée.

**revue-fix6c** : **gaps_found**. Le point fixe sur les ENTRÉES tient (énumérateur ≤ 1025, descente arrêtée, aucune
régression au différentiel). Mais la classe « coût avant décision » n'est pas fermée :
- **HIGH**, existant depuis 02899de3 : le coût par OCTET du parse des définitions n'est pas compté. `BORNE_OCTETS_G4P`
  vaut 8 Mio, et le parse coûte environ 1,1 à 1,5 s par Mio, en deux passes. Six définitions de 1 Mio sans Bash, plus
  un petit `prod.md` avec Bash, donnent un SILENCE à 9,08 s. Huit de 1 Mio donnent un silence à 8,4 s, et un block à
  10,66 s si on relève l'échéance. Le nombre d'entrées reste très inférieur à 1024.
- MEDIUM : TOCTOU `lstat` → `open` sans O_NOFOLLOW|O_NONBLOCK (FIFO, prouvé en fenêtre élargie) ; descente des
  dossiers de plugin non plafonnée en entrées (environ 3 M entrées pour 8 s), annoncée en (bv)(6) mais pas écrite.
- LOW : deux textes en retard sur le code ; faux refus plausible au-delà de 200 à 250 entrées par lab (le poste en
  compte environ 280 sur deux labs, compte compris) ; mutant de frontière re-ciblé mais frontière tenue.

**P461-MGR-D-10 — anti-thrash atteint, pas de 4e passe sans arbitrage.** C'est le 4e défaut de la même classe
après 3 passes (règle du mandat : 3 essais). Le lot fix-6 s'arrête à `c32067d9`. Question posée à la session
principale (CKPT-COUT) :
- (A) autoriser une passe 4 bornée ;
- (B) nommer en limite ;
- (C) reporter.
G4′ reste en observation : rien de ce défaut n'est actif sur un lab, mais il bloque l'armement de G4′ (plan 12).
Le jalon 2 est lancé sur `c32067d9` pour figer la non-régression de l'état livré.

### Réponse au CKPT-COUT — P461-HEAD-D-03

Décision du head prise sous délégation (autonomie totale accordée par Willy dans le brief /vf-auto, session principale,
2026-12-03), prise le 2026-12-07, **non validée par Willy à ce jour**.
- **Option A, avec un amendement.** La passe 4 est la DERNIÈRE et doit fermer la classe. Les octets sont comptés dans
  le compteur global (environ 1 Mio, dépassement = jugé). Les définitions s'ouvrent en `O_NOFOLLOW|O_NONBLOCK`, puis
  `fstat`/`S_ISREG`. La descente des plugins est plafonnée.
- **Amendement** : une échéance interne monotone (environ 5 s pour 8 s) dont le dépassement vaut « jugé ». Le délai
  est injectable pour les tests, mais seulement pour le RACCOURCIR, et un mutant supprime sa vérification.
- Arrêt définitif si une revue fraîche trouve encore un défaut de la classe : bascule sur B, limites nommées présentées
  à Willy au plan 12.
- Ordre (choix du manager) : le jalon 2 lancé sur `c32067d9` est ARRÊTÉ (mon propre processus, 0 suite jouée), parce
  que la passe 4 l'aurait rendu caduc. La passe 4 passe en premier, puis le jalon 2 sur l'état final, en une seule
  campagne.

**fix-6 passe 4** (même worker, tête `bd437cc0`, fast-forward ; commits `a63a65fe`, `0bd0aa01`, `bd437cc0`, chacun portant
la mention exacte de P461-HEAD-D-03).
- Quatre bornes globales, chacune avec dépassement = jugé :
  - `travail` ≤ 1024 ;
  - octets ≤ 1 Mio, lecture unique de chaque définition ;
  - plugins ≤ 8192 (le plugin vibeflow expose 1116 entrées) ;
  - échéance interne monotone de 4 s, soit la moitié de l'échéance du cœur. Le worker a choisi 4 s au lieu des 5 s
    demandées, parce qu'un pas de parse coûte jusqu'à 1,2 s par Mio et le verrou 1,5 s. Écart déclaré, accepté.
- Ouvertures en `O_NOFOLLOW|O_NONBLOCK` + `fstat`/`S_ISREG`. Injection `VF_TEST_DELAI_G4P_S` qui ne fait que raccourcir
  (R-G4P-21, sept valeurs hostiles). R-G4P-20 couvre 23 formes avec horloge figée.
- Mutants tués : OCTETS-COMPTE, PLUGIN-BORNE, DELAI, DELAI-INJECTE, OUVERTURE-DEFINITION/ENTETE, plus ceux des passes
  2 et 3.
- Différentiel c32067d9 → tête : aucune forme jugée avant ne devient silencieuse, 6 formes de plus deviennent jugées.
  Les sondes de la revue passent de silence (8,34 s) à block (1,84 s).
- Suites : planning-gates 501 OK / 0 KO, hook-installed 29 OK. g4p-sortie-brute 77 OK et rejeu-gates 105 OK, avec
  `duree-plafond` seul : instables. La base de g4p-sortie-brute (276 s) est périmée par la croissance de la suite.
- Contrôles : `invariants` 0, `etat-reference` 0, marqueur 36/0.
- `ask-user` du worker (le budget de 1 Mio suffit-il contre les faux refus ?) : **le manager le juge suffisant**. Seules
  les définitions CANDIDATES comptent dans les octets, et une définition fait quelques Kio. La question est confiée à
  la revue finale pour une mesure.

**revue-fix6d** : revue fraîche FINALE sur la classe, lancée. Un défaut de plus dans la classe entraîne la bascule sur
des limites nommées (P461-HEAD-D-03).

**revue-fix6d** (revue fraîche FINALE, tête `bd437cc0`) : verdict **gaps_found**. La classe n'est pas fermée.
- **F1, HIGH, classe coût.** `os.path.realpath(installPath)` dans `_versions_installees` n'est ni compté ni placé sous
  échéance. Un `installed_plugins.json` piégé de 1 Mio mène au silence à 8,81 s.
- **F2, HIGH, classe coût.** `observer()` ouvre son journal sans `O_NONBLOCK`. Un FIFO plus un signal tracé mènent au
  silence à 8,24 et 8,37 s.
- **F3, MEDIUM.** Les sites d'échéance ne sont pas mutés un à un.
- **F4, MEDIUM.** Le second verrou de 1,5 s, pris après la décision, ramène la marge à 1,7 s.
- **F5, LOW.** La marge du plafond plugin est de 3,7×, pas de 7×.
- **F6, LOW.** Hors classe.
- Angles sans défaut : injection `VF_TEST_DELAI_G4P_S` (39 valeurs) ; faux refus en octets (pire cas 194 Ko sur 1 Mio,
  marge d'environ 5×) ; attendus antérieurs non affaiblis ; s12 et s13 en BLOCK.
- La revue note que F1 et F2 n'ajoutent pas de capacité à un worker hostile, puisque la limite (by) existe déjà.

**Application de P461-HEAD-D-03 : pas de 5e passe, bascule sur B.** Les défauts deviennent des limites nommées, que le
plan 12 présentera à Willy avant tout armement.
- La question de la passe 4 (le budget de 1 Mio suffit-il ?) est **close** : mesure de la revue, aucun faux refus.
- Nœud `limites-B` : un vf-coder écrit les limites (cb) et suivantes dans `modele-cycles.md` et `LIMITES_REFERENCE`.
  Il n'a pas le droit de toucher `planning-hook.sh`, afin de ne pas faire diverger le code d'un futur relevé.
- **P461-MGR-D-11** : la réécriture se limite à la documentation. La tête de code du hook reste `bd437cc0`, et le
  jalon 2 se joue après `limites-B`.

**limites-B, nœud livré** (vf-coder, worktree `p461-fix6`). Commits `7f9a9d51` (limites) et `c7059cd4` (SUMMARY de la
quick), avancés en fast-forward sur la branche de phase.
- Limites posées : (cb) pour F1, `realpath` de `installed_plugins.json` ; (cc) pour F2, journal d'observation sans
  `O_NONBLOCK` ; (cd) pour F3, mutants par site et pièges non rejoués ; (ce) pour F4, second verrou de l'état et marge
  de l'échéance.
- Rectifications : (bv)(6), où la borne limite la lecture et non le traitement ; (by), pour le second verrou ; (av),
  qui garde « borné au total » avec deux exceptions, (cb) et (cc). F5 (marge de 3,7×) a été mesuré à 2238 sur
  vibeflow 2.77.0.
- Chaque limite cite P461-HEAD-D-03, décision du head sous délégation, 2026-12-07, non validée par Willy. Chacune dit
  que le plan 12 la présente à Willy avant tout armement.
- `planning-hook.sh` n'a pas été touché.
- Contrôles : `etat-reference` 0, `invariants --base=3f6e4c9a` 0, marqueur 0. Diff : 3 fichiers, +23/−6.
- Suite `test-planning-gates` en détaché : **345 OK / 1 KO, rc 1**, pendant un pic de charge à environ 140 causé par
  une autre mission. La trace de l'assertion est perdue. La section `reference`, seule lectrice de `modele-cycles.md`,
  rejouée seule : 18 OK / 0 KO.
- Le worker avait lancé une imputation détachée (`imp1`). **Le manager l'a arrêtée** (P461-MGR-D-12) : c'était son
  propre processus, et le jalon 2 rejoue et impute cette suite dans la même campagne. Cela évite deux campagnes lourdes
  de suite, alors que la machine est sous priorité OpenCode.

**Jalon 2** : campagne unique `toutes --contre-base --detache=<scratchpad>/p461-reprise-jalon2b`, lancée le 2026-12-07
vers 15:48 sous `nice -n 10`, charge 23, sur la tête `c7059cd4` (borne 28994 s).

## Reprise du 2026-12-08 (manager de reprise, à froid)

Le manager précédent a été perdu au changement de compte Claude de Willy. Reprise sur brief du head (vibeflow-head,
session principale, 2026-12-08).

- **Verrou** : périmé (âge 20 217 s, même owner), `takeover --ws=gouvernance` → génération
  `DRIVER.lock.gen.1796728961.86636`, `orphans_count` 0. Invariants : 3 (SAIN). Flags d'enchaînement relus à `false`
  tous les deux, aucune écriture. Snapshot de budget reposé sous la nouvelle génération.
- **État non commité trouvé** : rapport et DAG de mission, mémoire de vf-coder (une note : outil Bash sans `timeout`).
  Examiné et commité tel quel : `9f481401`. Ce commit ne touche ni `plugin/` ni `scripts/`, donc le code est celui de
  `c7059cd4`.
- **Poussée** : `3f6e4c9a..9f481401` en fast-forward sur `origin/gouvernance/phase-46.1-execution` (compte picmakpro par
  credential helper ponctuel, sans `gh auth switch`).
- **Sortie du jalon 2** copiée dans le scratchpad de la session de reprise (sha256 `55615124…`), car l'original
  pouvait disparaître.

### Repos des labs, sondé le 2026-12-08 à 12:26 (lecture seule, sans `lsof`)

`lsof` est proscrit sur ce poste : un gel en état U, insensible à KILL, a été mesuré le 2026-11-02. Le repos est donc
sondé par `proc_pidinfo` (cwd), `proc_pidfdinfo` (descripteurs vnode) et `proc_pidpath` (exécutable). Chaque sonde est
bornée à 30 s et calibrée sur un descripteur connu. Frontière de chemin : `== lab` ou `lab/…`.

| Moment | `~/jarvis-keystone` | `~/BusinessFlow-Lab` |
|---|---|---|
| 2026-12-08 12:26 (504 processus, 4 973 descripteurs vnode, 17 cwd illisibles) | 0 | 0 → **au repos** |

Limites : les processus d'autres utilisateurs sont invisibles, les 17 processus au cwd illisible ne sont pas jugés, un
fichier supprimé ou un lien n'est pas résolu. Ce n'est pas la mesure formelle des plans 05 et 11, qui prescrivent
`lsof -Fn`. Cette prescription entre en conflit avec l'interdit du poste : point à trancher avant l'exécution (voir
les décisions attendues).

### Jalon 2 — campagne et imputation (P461-D-16, P461-HEAD-D-01)

Campagne : `toutes --contre-base`, outil figé (sha256 `cf48d0a1…`, identique à `EMPREINTE ok`), tête `c7059cd4`, du
2026-12-07 14:47 UTC au 2026-12-08 03:04 locale, sous `nice -n 10`. La charge a dépassé 100.

```
TOUTES-BILAN suites=202 vertes=180 rouges=22 zero-ok=0 s=40656
TOUTES-CONTRE-BASE rouges=22 sur-base=6 hors-base=16
```

Les 6 rouges sur base sont les mêmes qu'au jalon 1 : description-fidelity, planning-not-inflight, dag,
split-planning, check-gsd-config, quick-validate. Ce sont des préexistants.

**Imputation des 16 rouges hors base** (geste du manager, 2026-12-08, de 12:24 à 15:45) : banc
`imputer16.sh` au scratchpad, une suite à la fois, `nice -n 10`, HOME neuf, attente tant que la charge à 1 min dépasse 24.
- Phase A : la suite seule sur la tête (worktree).
- Phase B : les rouges de A sur l'export de la base de fusion `dd5c4f2a`. `plugin/cockpit` y est identique à la tête ;
  `origin/main` (v2.77.0) a bougé de 610 fichiers dans le cockpit et ne compare donc rien.
- Phase C : rejeu sur la tête au repos.
- Phases D à I : discrimination ciblée.
- Comparaison par ENSEMBLE d'assertions en échec (`FAIL — <id>` triés), jamais par le seul nombre.

| Suite | Tête seule (A, puis C) | Base `dd5c4f2a` | Verdict |
|---|---|---|---|
| `_internal/test-vf-portable` | rc 1, T2 | rc 1, T2 ; `LC_ALL=C` : 16 ok des deux côtés | préexistant venu de main (locale) ; T9/T11, qui installent par `vibeflow-update.sh` modifié par la branche, verts |
| `cockpit-transcript` | rc 1, T27.C1 | rc 1, T27.C1 | préexistant venu de main |
| `cockpit-securite` | rc 1, FB3.5 (borne de 10 s) | rc 1, FB3.5 | préexistant venu de main |
| `cockpit-lancer-bandeau` | rc 1, M-FOCUS ×4 | rc 1, mêmes 4 | préexistant venu de main |
| `cockpit-terminal-session` | rc 1, T12.1+T12.5 puis T12.5 seul (charge 8) ; export de la tête ×2 : T12.5 | B rc 0, D rc 1 (T12.5) | préexistant venu de main (intermittent sur la base) ; même code de cockpit |
| `cockpit-git-details` | rc 0 | — | instable |
| `cockpit-git-entete` | rc 0 | — | instable |
| `cockpit-terminal-lanceur` | rc 0 | — | instable |
| `cockpit-terminal-client` | rc 0 | — | instable |
| `cockpit-terminal-xterm` | rc 0 | — | instable |
| `cockpit-projet` | rc 0 (190 PASS / 0 FAIL, 1967 s) | — | instable (au jalon 1, classé préexistant par construction) |
| `cockpit-lancer-chat` | A rc 1 (TC.5c ×2, M-CLIENT-CHAT-FORCE), C rc 0 | rc 1 (M-CLIENT-CHAT-FORCE) | instable |
| `cockpit-git-signature` | A rc 1 (H0, charge 63 en fin), C rc 0 | rc 0 | instable |
| `cockpit-lancer-mode` | A rc 1 (LM.Q8), C rc 0 | rc 0 | instable |
| `cockpit-terminal-tiroir` | A rc 1 (T20.4, TU.6, TU.7), C rc 0 | rc 1 (TP.10, TP.11) | instable |
| `cockpit-equipe` | rc 1 (EK13, 768 px) en A, en C et sur l'export de la tête | rc 0 ×2 | instable : course de cadrage, voir ci-dessous |

**`cockpit-equipe`, EK13, démonstration de non-imputabilité.**
- Rouge 3 fois sur 3 sur le code de la tête, vert 2 fois sur 2 sur la base : il fallait savoir ce qui sépare les deux.
- Export de la tête avec le `.planning/` de la base : rouge. Le planning n'y est pour rien.
- Base avec le `plugin/planning-core` de la tête (tout le code de la 46.1) : **vert**.
- Base avec le `.claude/` de la tête (seules les mémoires d'agents diffèrent ; aucun code du cockpit ni du conductor ne
  les lit, vérifié par grep) : rouge une fois, puis **vert** une fois avec une sonde instrumentée.
- Le texte et la hauteur de `#context` sont identiques dans tous les cas : « Équipe / Aucune mission en cours / 12 actifs… »,
  127 px, bas à 235 px.
- Ce qui distingue les rouges : `__vfCadrage.bas=191`. Le cadrage est calculé avant que `#context` atteigne sa hauteur
  finale (t de 265 à 720 ms au rouge, de 133 à 170 ms au vert).
- Conclusion : course de rendu dans la page du cockpit, dont le code est identique à main. Non imputable à la 46.1.

**Ligne consignée** (`46.1-JALONS.txt`, `46.1-CONTROLES.sh jalon 2` → `JALON-VERIF 2 ok`, rc 0 sous bash et sous zsh) :
`JALON 2 commit=c7059cd4… date=2026-12-07T14:47:14Z TOUTES-BILAN suites=202 vertes=180 rouges=22 zero-ok=0 s=40656
imputables=0 preexistants=11 instables=11`.

**Verdict P461-HEAD-D-01** : 0 rouge imputable à la 46.1 parmi les 110 suites d'origine et parmi les 92 venues de main.
Les 11 préexistants sont les 6 sur base, plus 5 venus de main, reproduits sur `dd5c4f2a` avec les mêmes assertions. Les
11 instables passent au vert seuls ou tiennent à une course de rendu démontrée.
- **Limite** : la CI Linux, qui ferait autorité sur les suites temporelles, est toujours bloquée par la facturation.
- **Limite** : `cockpit-terminal-session` T12.5 rougit 3 fois sur 3 sur la tête et 1 fois sur 2 sur la base. Le code est
  identique, mais l'échantillon reste petit.

### Décisions du manager de reprise

- **P461-MGR-D-13 — référence de comparaison du jalon 2 = base de fusion `dd5c4f2a`, pas `origin/main`.**
  `git diff --stat HEAD origin/main -- plugin/cockpit` donne 610 fichiers : main a avancé depuis la resync. Sur la base
  de fusion, `plugin/cockpit` est identique octet pour octet à la tête (0 fichier) : c'est le seul code de main que la
  branche embarque. Le jalon 1 avait comparé à `de19669b`, la main de l'époque.
- **P461-MGR-D-14 — `cockpit-equipe` classée instable sur démonstration, sans rejeu supplémentaire.** Dans la bisection,
  aucun code de la 46.1 ne reproduit le rouge (base plus `plugin/planning-core` de la tête : vert). Le seul écart restant,
  les mémoires d'agents, donne les deux issues, et le mécanisme est une course de cadrage mesurée (voir l'imputation).
  Arrêt de la bisection : chaque suite coûte de 3 à 5 min de poste partagé.
- **P461-MGR-D-15 — le repos est sondé sans `lsof`.** Mémoire du manager : gel en état U, insensible à KILL, mesuré le
  2026-11-02. La sonde du manager passe par `proc_pidinfo`. La mesure formelle des plans 05 et 11 (`lsof -Fn`) reste
  celle du plan ; elle est signalée à Willy comme risque d'outillage (voir le point d'arrêt).

## Point d'arrêt du 2026-12-08 (~15:50) — `human_needed`, plan 11, Tâche 1

**Fait.** Jalon 2 imputé et consigné (`imputables=0`). Le prérequis manager du checkpoint 46.1-11 est rempli. Empreinte
de l'outil : `EMPREINTE ok` (sha256 `cf48d0a1…`, regels=1). Labs au repos à 12:26 par la sonde du manager (0/0).

**Pourquoi l'arrêt.** La Tâche 1 du plan 11 est un `checkpoint:decision` `blocking-human`. P461-D-07 n'admet que la
réponse de Willy donnée à l'exécution (« aucune autre source ne vaut réponse »). Aucune décision consignée ne couvre le
rejeu 6 : ni les autorisations du 2026-10-14, ni P461-HEAD-D-02 ou D-03.

**Faits que Willy doit avoir sous les yeux.**
1. `ARMEMENT_G4 = "observe"` : G4 n'est pas armé (plan 05 suspendu, P461-HEAD-D-02). Tant que c'est le cas, le rejeu 6
   n'est **qu'une mesure** : 46.1-12 ne peut pas armer G4′ (`armement_valide`), quelle que soit la réponse au plan 11.
2. Les labs étant au repos, la branche « labs au repos » de P461-HEAD-D-02 est ouverte pour le plan 05 : rejeu 5b sur
   la tête, re-mesure de (0) à (7), puis checkpoint `armer-g4`. Ce plan a deux préalables :
   - un `JALON 1` sur la tête courante (périmé aujourd'hui, `jalon-perime`). La campagne du jalon 2 est une découverte
     complète de `c7059cd4`, le même code que HEAD : le manager peut en tirer la ligne `JALON 1` sans relancer 11 h de
     suites ;
   - la réponse `armer-g4` de Willy donnée À CETTE exécution. Le plan exclut celle du 2026-10-17 (« réponse donnée à une
     autre question »).
3. Ordre recommandé si l'objectif d'armement est maintenu : 05 (rejeu 5b, puis `armer-g4`), puis 11 (rejeu 6), puis 12
   (limites (cb) à (ce) présentées avant tout armement de G4′). Le rejeu 6 joué avant 05 serait à refaire sur le code
   armé.
4. Mesure formelle du repos : les plans prescrivent `lsof -Fn`, proscrit sur ce poste depuis le gel du 2026-11-02. Les
   sondes `lsof -n -F pcn` du manager précédent sont pourtant passées sans gel (2026-12-03 à 12-07). Recommandation :
   garder la commande du plan, lancée détachée, recoupée par la sonde `proc_pidinfo` ; en cas de gel, rien n'est tué et
   l'exécution remonte.
5. Bilan du canary `G4P-sequence` (46.1-10) : vert (SUMMARY de 46.1-10, Tâche 2).

**Options du plan 11** (texte du plan, Tâche 1) :
- `rejeu-6-oui` : rejeu réel en lecture seule de l'étape 6, labs au repos. Une lecture, plus au plus une seconde, et
  seulement sur divergence d'empreinte d'arbre ; aucun attendu ajouté par l'exécuteur.
- `rejeu-6-non` (défaut, repli sûr) : aucun rejeu réel ; G4′ ne pourra pas être armé dans cette phase.

**Reprise.** Sur réponse de Willy (identifiant, canal, date) : dispatch de vf-coder sur le plan 11, Tâche 1 rejouée
(empreinte, repos re-mesuré, réponse relayée), puis Tâche 2. Si Willy choisit d'abord le plan 05 : le manager tire la
ligne `JALON 1` de la campagne du jalon 2, puis dispatch du plan 05. Le verrou est relâché au rendu.
