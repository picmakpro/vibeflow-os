# CHANGELOG — dev-orchestrator

## [v2.32.0] — 2026-11-12 (nœud dans le mandat, plan de mission publié ; Phase 79, SOCL-05) — non publiée

**Minor** (le contrat du digest gagne un champ ; aucune release racine, gel des publications, ADR-073 ; aucun bump de la `VERSION` racine). Le cockpit rattache un agent à son nœud d'abord par le registre (`register --node`), puis par la citation lue dans le mandat ; cette citation n'avait jamais été exercée que sur des chaînes écrites à la main.

- **`mission-contracts.md`, §Digest de mission** : la ligne `- Nœud : <id du nœud DAG>` (entre accents graves) suit `- Mission :` dans le gabarit, et un paragraphe « Nœud du mandat (SOCL-05, P79-D-18) » dit la valeur (l'identifiant rendu par `dag.sh add` dans `added`, le même que `register --node`), la forme lue par `citationsDuMandat` du module `cockpit`, la fenêtre des 8 000 premiers caractères du mandat (d'où : la ligne ouvre le mandat) et la limite mesurée du remap (un identifiant `id::étape` est hors motif, jamais rattaché par la citation ; poser des identifiants distincts d'emblée). La ligne n'est définie qu'ici ; le kernel y renvoie.
- **`test-dev-orchestrator.sh`, bloc T46** (aucune suite neuve : le compteur « N suites » des README racine ne bouge pas) : aller-retour génératif gabarit -> lecteur réel du cockpit (graine 79, 1 500 identifiants, sept classes, oracle indépendant du lecteur, témoin de couverture), fenêtre de 8 000 caractères, limite du remap avec un vrai `dag.sh add`, huit ancres du contrat, treize ancres de la section du kernel, voix unique, verbes du kernel contre `driver-lock.sh --help`, garde des corps d'agent ; 42 lignes vertes dont 31 mutants (lecteurs copiés avec tous les scripts du module cockpit, témoin positif de la copie, échec d'import compté `ko`). Traces rouges : `79-04-RED-TRACE.md` de la phase.
- Aucun corps d'agent touché, aucune baseline d'instructions relevée, aucun fichier du module `cockpit`. Limite écrite : la pose de la ligne et la publication du plan par un manager ne sont prouvées que par le texte et l'aller-retour du gabarit, jamais par une mission réelle ; les managers d'autres métiers ne l'ont que par la règle du kernel (leurs corps d'agent ne sont pas modifiés ici).
- **Retiré : rien** (doctrine de forme sans instruction ajoutée à un agent ; aucun fichier, aucune règle, aucune ligne existante n'est supprimé).

### Correctifs avant publication (v2.32.0, release v2.77.0)
Aucun bump de version ; aucun script ni agent modifié : seuls les deux index versionnés sont régénérés.
- **Index des capabilities et index des skills régénérés contre `@opengsd/gsd-core` 1.24.0** (dernier `^1` publié) : T28-C et T28-F étaient rouges (488 OK, 2 KO) parce que l'index avait dérivé, jamais régénéré après la publication de 1.24.0 (13 points attendus, 12 versionnés). `build-gsd-capabilities-index.sh` rejoué avec `VF_GSD_CORE_LIB` sur une 1.24.0 installée hors du compte. Delta : point `review:pre` (vide), étages `deep-verify` et `advisor-prefilter`, toggles `workflow.deep_verify` et `workflow.advisor_prefilter`, briques `gsd-behavior-verifier` et `gsd-intel-updater`, `mempalace` déplacé ; compteurs 12/38/45/27/25 -> 13 points / 41 étages / 47 capabilities / 29 toggles / 27 briques. L'index des skills (72 skills, contenu identique) ne change que d'étiquette de version. Preuve locale : suite du module rouge 488/2 avant, verte 490/0 après, rouge de nouveau avec l'ancien index remis (témoin).

## [Non publié] — 2026-11-08 (fin de mandat, #223)

**Patch** (aucune release racine : groupée ; aucun bump de `VERSION`). Issue #223 : des workers restaient vivants après leur travail (tâche de fond jamais terminée, commande de premier plan basculée en fond, processus survivants dans le worktree). Agents `vf-coder`, `vf-dev-manager`, `vf-reviewer`, `vf-auditer` : blocs **Fin de mandat** / **Clôture des workers** (manager) ; head `AGENT.md` : bloc **Balayage de sortie** (`driver-lock.sh orphans`, liste des agents de fond, `worktree-procs.sh`). `references/mission-flow.md` : renvois vers § Fin de mandat. Suite témoin `scripts/tests/test-fin-de-mandat.sh` : vérifie que les prompts PORTENT la consigne (rouge avant, vert après), pas qu'un worker l'applique.

## [v2.31.1] — 2026-11-05 (fin de tour inerte) — non publiée

**Patch.** Correctif des workers orphelins des 3-5 novembre : un agent qui rend la main pendant qu'une commande Bash tourne en fond (bascule automatique du timeout comprise) reste vivant sans que personne ne l'arrête. `TaskStop` ajouté au champ `tools:` et une ligne de règle ajoutée, avec renvoi vers `conductor/references/team-kernel.md` § Fin de tour inerte (source unique) : vf-coder, vf-dev-manager, vf-reviewer, vf-auditer ; mission-flow.md §Pattern I corrigé (un manager ne peut pas arrêter son enfant). Arbitrages Samuel, AskUserQuestion session principale, 2026-11-05 : « Mandat maintenant » (correctif) ; hook `SubagentStop` « Plus tard, en spike » (`.planning/BACKLOG.md`).

## [v2.31.0] — 2026-11-03 (un manager par phase) — non publié

**Minor** (doctrine + option ; aucune release racine, elle sera groupée). Règle de Samuel (session principale Claude Code, 2026-11-03) : « la regle est de parallèliser le plus possible, pas de regle "1 seul manager" on lance autant d'agent et sous agent qu'on peut. Plusieur worktree peuvent etre necessaire » ; arbitrage (AskUserQuestion, session principale, 2026-11-03) : « Un verrou par phase (Recommandé) ».

- **`head-governance.md` §2** : la décision D-02 (« un manager à la fois ») est amendée ; un verrou par phase, chaque mandat de
  manager porte `--ws <sujet> --phase <N>`. **`mission-flow.md`** et **`mission-cross-team.md`** suivent.
- **`check-mission-exit.sh --phase <N>`** : E1 et l'identité d'E7 jugent le verrou de la phase (`status --ws --phase`).

## [v2.30.0] — 2026-10-29 (phases proposées, gate architecture) — publiée dans v2.74.0

**Minor** (Phase 60, ARCG-01, ARCG-03, ARCG-04, ARCG-05, ARCG-09 ; mandat Samuel, /vf-auto session principale, 2026-10-29) :

- **Porte « phase proposée » de `vf-coder`** : avant `gsd-plan-phase` puis `gsd-execute-phase`, il constate le marqueur de l'étape par `check-phase-validation.sh --phase <N>` ; code 1 → rapport typé `blocked` avec un finding `action: ask-user`, aucune brique lancée ; code 3 avec `marqueur=introuvable` sur la ligne `BILAN` (étape absente du ROADMAP) → une ligne au rapport et le cycle continue, SEUL résultat indéterminé qui laisse passer (P60-D-15, arbitrage Samuel, AskUserQuestion session principale, 2026-10-29) ; tout autre code 3, code 64 et code 5 → `human_needed`; un mandat sans numéro d'étape n'appelle pas le script. `vf-dev-manager.md` n'est pas modifié.
- **Étape 0 bis de `vf-auto`** : même contrôle avant la boucle du moteur direct `gsd-autonomous` ; une étape proposée empêche le démarrage ; `marqueur=introuvable` : une ligne et l'étape entre dans la boucle ; tout autre code 3, code 64 et code 5 : arrêt. Limite écrite : une étape ajoutée pendant la boucle n'est pas interceptée. Au dispatch de l'équipe, aux postes `product` et `dev`, le brief porte `Phases ajoutées : proposées`.
- **§5 de `product-routing.md`** : devant une intention de découpage, aux postes `product` et `dev` et seulement si `.planning/BRIEF.md` existe, le head consulte `check-architecture.sh` ; code 1 → une phrase et halte, demande réitérée servie avec override tracé ; poste `solo` inchangé. `AGENT.md` ne gagne aucune ligne (ligne-pointeur prolongée).
- **Champ de brief `Phases ajoutées`** (`mission-contracts.md` §Brief de mission) : consigne de pose de « proposée » lue par `vf-dev-manager` (`vf-validation.sh propose`) ; absent → aucun marqueur. Risque résiduel écrit (fail-open) ; la pose par le manager n'est prouvée que par le texte et le lien manager → contrat, pas par exécution (dette ouverte).
- **Test T45** (`test-dev-orchestrator.sh`) : ablation par clause, ordre, inversions (code 1, BRIEF, poste solo, et mutants qui font passer un indéterminé autre que `marqueur=introuvable` ou bloquer la phase introuvable), commande citée jouée contre le gate réel, liens vers les scripts du conductor.
- Instructions : `AGENT.md` 33, `vf-coder.md` 23 (baseline 23, marge consommée), `vf-dev-manager.md` 46 ; aucune valeur de baseline relevée.
- **Correction de revue (2026-10-29)** : `<N>` défini comme le numéro du titre `### Phase <N>:` du ROADMAP (ni nom de dossier, ni identifiant de plan) dans `vf-coder` et `vf-auto` ; « tout autre code (5, 64, 126, 127, …) arrête » ; un code non nul de `vf-validation.sh propose` est un bloqueur remonté à l'humain (`mission-contracts.md` §Champ `Phases ajoutées`).


## [v2.29.1] — 2026-10-29 (gsd-run.sh sans HOME) — publiée dans v2.73.1

**Patch** (relecture adverse de la release v2.72.0 ; pas d'issue liée ; publiée dans v2.73.1) :

- **`scripts/gsd-run.sh` rend 64, non 1, quand `HOME` est absent** : `${CLAUDE_CONFIG_DIR:-$HOME/.claude}` plantait sous `set -u` (`HOME: unbound variable`, rc 1) alors que l'en-tête documente 64 pour tout défaut d'outillage. Le répertoire user est désormais dérivé une fois (`CLAUDE_CONFIG_DIR`, sinon `$HOME/.claude`) ; sans l'un ni l'autre (absents ou vides), le candidat scope user est sauté, jamais remplacé par un `/.claude/...` à la racine du disque, et le message 64 le signale. Deux scénarios ajoutés à `test-gsd-run.sh` (HOME non exporté, HOME vide ; six assertions) : 30/0.

## [v2.29.0] — 2026-10-27 (redirection du poste product) — publiée dans v2.73.0

**Minor** (Phase 59, PRDT-07) :

- **Le head lit le poste et oriente vers `/vf-product`** : `vibeflow-head` lit le poste par `vf-role.sh get` ; au poste `product`, une intention de dev n'est plus dispatchée, il dit pourquoi en une phrase et oriente vers `/vf-product` (une demande explicite réitérée est servie : un poste est une vue, pas un droit) ; aux postes `solo` et `dev`, une intention produit fait proposer `/vf-product`. Poste illisible (codes 1, 5, 64) : une phrase bruyante et une seule question, aucun repli silencieux sur `solo`.
- **Nouvelle référence `references/product-routing.md`**, chargée à la demande ; `AGENT.md` ne gagne qu'une ligne-pointeur dans le garde-fou premier usage (avant FIRST-02), une ligne de Carte d'intention et une ligne de Références. Instructions d'`AGENT.md` inchangées (33).
- **Carte exhaustive et index** : ligne `vf-product` dans `intent-routing.md`, ligne `product-routing.md` dans `_index.md`.
- **Test T44** (`test-dev-orchestrator.sh`) : présence et ordre du pointeur, contenu de la référence, ligne de carte, index et Références, avec sept mutants d'ablation et d'ordre.
- **Correction ciblée de la revue 59 (F5, F6 ; pas de nouveau bump)** : `product-routing.md` §2 dit aussi, au poste `product`, que le head ne redirige pas vers `/vf-product` quand le skill est absent et comment poser le module `proposable:false` (installation nominale qui nomme `product-team-bundle`). T44 garde désormais les clauses sémantiques de §2 et §3 dans leur section (« ne lance aucune équipe », demande explicite réitérée, « Aucun refus mécanique », skill absent), avec un mutant d'ablation par clause et un mutant d'inversion de sens.

## [v2.28.5] — 2026-10-29 (gsd-run.sh, scope dérivé, doctrine d'attente, description vf-dev) — publiée dans v2.72.0

**Patch** (#47, #165, #81, #154 point 2 ; correctifs hors feuille de route) :

- **`scripts/gsd-run.sh`, lanceur de gsd-tools appelable par chemin** (#47, 489ad6bd, 3b3389e9, bf6fffbf) : `gsd_run` n'existe que dans le préambule des workflows GSD, pas dans le bash d'un agent. Le script résout le moteur (`GSD_TOOLS`, `./.claude/gsd-core`, scope user, `PATH` en dernier), transmet les arguments tels quels et rend 64 sur défaut d'outillage ; le candidat `<racine>/gsd-core` nu reste exclu (ADR-070). Suite `test-gsd-run.sh`. `vf-dev-manager` (point 5) appelle `"$S"/gsd-run.sh config-set …` et relit la valeur écrite par `gsd-run.sh config-get` (même `--ws`, donc le `config.json` que le moteur a réellement choisi, `active-workstream` compris) : tout résultat autre que `false` pour les deux clés (rc 64, rc non nul, autre valeur) rend `human_needed`, plus de repli best-effort. `mission-contracts.md` §Seuil de bascule renvoie au script ; le README du module le liste.
- **`ensure-deps.sh` dérive le scope projet** (#165, 99f49bc2) : sans `VF_SCOPE`, un moteur installé dans `<racine>/.claude/gsd-core` fait lire et écrire au même endroit (`SCOPE=project`, message stderr au seul point d'install) au lieu de poser une seconde copie dans `~/.claude`. `VF_SCOPE` explicite reste prioritaire, une valeur invalide reste rejetée. Cinq cas T2b-165. Superpowers suit le même scope dérivé.
- **`references/mission-flow.md`, doctrine d'attente** (#81, d13e8a19, be9f0a9c) : trois invariants (jamais de boucle shell d'attente sur un worker ; poll borné et temporisé, forme canonique unique ; attente non bornable remontée) et heartbeat à chaque réveil du manager, en remplacement de « à chaque itération d'une boucle d'attente » (D-33-E). En attendant un worker ou un poll, le manager enchaîne des temporisations bornées successives (une par appel d'outil, ≤ 600 s, donc < `STALL_WINDOW` < TTL) et bat le heartbeat à chaque réveil : le verrou reste frais sur une cadence indépendante des `dag.sh mark`, sans boucle shell (le motif de D-33-E est ainsi rétabli). Test T81 : scanner des blocs de code livrés, qui juge la garde du `sleep` et une borne en sortie d'échec effective.
- **Description de `vf-dev` élargie** (#154 point 2, partie description seule ; 7ec396d9) : elle couvre les demandes de dev précises (« ajoute X », « corrige Y ») sur un projet piloté par GSD ; copie du manuel alignée. Le hook d'aiguillage reste hors périmètre.

## [v2.28.4] — 2026-10-23 (tableau des signaux de démarrage aligné) — publiée dans v2.71.2

**Patch** (#160 ; release patch préparée sur demande de la session principale, 2026-10-23 ; publiée dans v2.71.2) :

- **Tableau « Signaux de démarrage » de `AGENT.md` aligné sur le texte réel des hooks** (#160, 2a79238e) ; la ligne `[ledger-absent]` décrit ses deux branches (avec archive : `restore-requirements-ledger.sh` ; sans archive : recréer le ledger manuellement).

## [v2.28.3] — 2026-10-23 (bootstrap vers /vf-dev, clés VibeFlow de check-gsd-config) — publiée dans v2.71.1

**Patch** (correctifs #157 à #161 ; release patch unique couvrant #157 à #161 : arbitrage Samuel, AskUserQuestion session principale, 2026-10-23 ; publiée dans v2.71.1) :

- **Le bootstrap oriente vers `/vf-dev`** (#160, issue #154 point 1) : `check-dev-bootstrap.sh` ne nomme plus de geste `gsd-*` à la session. Chaque item garde son constat et porte un geste en langage courant (« configurer le moteur », « cartographier le code », « planifier l'étape ») ; l'orientation est `→ propose /vf-dev pour : <gestes> (confirmation requise)` (états 1 et 2) ou `→ /vf-dev (cadrage, plan, état).` (état 3). Le hook propose, il ne déclenche rien. Suite `test-check-dev-bootstrap.sh` étendue.
- **`check-gsd-config.sh` épargne les clés propres à VibeFlow** (#161, issue #154 point 3) : liste blanche en dur `VF_OWN` (`profile`, `planning_version`, `scope`, `type`, `domain`, `domain_extension`, `options`, `compartments`, `memory_bridge`, `vf_runtimes`, `vf_roles`), chaque entrée citant sa source ; ces clés ne sont plus signalées `UNKNOWN_BLOCK` sur un lab sain. Seconde exception nommée au « jamais en dur » avec `engineExtra` ; le cas 38 de `test-check-gsd-config.sh` la tient dans les deux sens. Le moteur peut garder son propre avertissement (amont, hors de ce gate).
- **`references/mission-flow.md`** (#159, #58) : le refus `not-at-lab-root` du verrou couvre tout verbe qui écrit, lab plat comme partitionné.

## [v2.28.2] — 2026-10-16 (clé `roles`, Phase 58)

**Patch** (métadonnée de module seule, aucun script modifié ; décisions P58-D-01..14 : arbitrage Samuel,
AskUserQuestion session principale, 2026-10-16 ; niveau P58-PL-14 ; sans release dans la phase (P58-D-20), publiée dans v2.71.0 ; renumérotée v2.28.1 → v2.28.2 au rebase sur v2.70.1, qui a publié v2.28.1) :

- **`module.json`** : la clé `roles: ["dev"]` (P58-D-06) rend le module invisible au poste `product`, au catalogue et à
  `install --all` avec poste. Un module nommé explicitement s'installe toujours : un poste est une vue, pas un droit.
- Sans release dans la phase (P58-D-20).

## [v2.28.1] — 2026-10-20 (isolation de l'interpréteur Python, hotfix H-1) — publiée dans v2.70.1

**Patch** (correctif de sécurité H-1, audit Phase 58 ; hotfix décidé par arbitrage Samuel, AskUserQuestion session principale, 2026-10-20 ; publiée dans v2.70.1) :

- **`scripts/check-hook-paths.sh`**, **`inject-mcp-tools.sh`** : leurs appels passent par `vf_python`, désormais isolée (`-I`, `plugin/_internal/lib/vf-portable.sh`). `python3 -c`/`python3 -` mettent le dossier courant en tête de `sys.path` : un `json.py` posé à la racine d'un lab cloné était importé et exécuté. `-I` (mode isolé) corrige ; témoin par site `scripts/tests/test-python-isolation-sites.sh` et gate `scripts/check-python-isolation.sh` (racine du dépôt).

## [v2.28.0] — 2026-10-10 (verrou de driver par compartiment : gate de sortie et doctrine, Phase 57)

**Minor** (comportement neuf du gate de sortie et de la doctrine de dispatch, DLWS-04..06 ; arbitrages P57-D-34,
D-36 et D-37 ratifiés par Samuel, AskUserQuestion session principale, 2026-10-10 ; publiée dans v2.70.0, P57-D-30) :

- **`scripts/check-mission-exit.sh`** : l'option `--ws <sujet>` désigne le compartiment dont le verrou est jugé
  (E1, identité d'E7, surcharge d'E4). Un lab partitionné sans `--ws` est INDÉTERMINÉ (E1) ou exit 4
  (`--budget-snapshot`), jamais un vert ; lab plat inchangé. `--ws` est aussi transmis à `check-method-budget.sh`
  dans E7 et dans `--budget-snapshot` (sans quoi E7 rendait « ARCHIVAGE NON TENTÉ » hors `GSD_WORKSTREAM`). Suite neuve
  `scripts/tests/test-check-mission-exit-ws.sh` (61 assertions, mutants 7/7 tués) ; `test-dev-orchestrator.sh` 279 OK / 0 KO (T37 et T38 inclus).
- **`references/mission-flow.md`** : nouvelle section « Verrou par compartiment » (acquire, snapshot, `dag.sh init`,
  heartbeat, register / close, release, tous avec `--ws`, `takeover` avec l'option de cible du `hint` du refus, le refus nommé `not-at-lab-root` : lancer les verbes depuis la racine du lab, P57-D-39, et un `GSD_SESSION_KEY` distinct par session) ;
  `references/mission-cross-team.md` et `references/head-governance.md` alignés : « un manager par compartiment », avec
  sa limite (allowlists d'agents, pas verrou), et le paragraphe « Extension non livrée » remplacé par « mécanisme
  livré (Phase 57) » ; `references/intent-routing.md` : l'intention « reprends le sujet X » passe `--ws X` aussi sur chaque verbe du verrou.
- **Prompts** : `agents/vf-dev-manager.md` (250 lignes, instructions 46/46), `agents/vf-coder.md` et
  `agents/vf-reviewer.md` renvoient au protocole à instructions constantes (budget d'instructions tenu).

- **Dette soldée avant la PR (2026-10-12)** (arbitrage Samuel, AskUserQuestion session principale, 2026-10-12 ;
  P57-D-40 : rattachée à cette version, publiée dans v2.70.0, sans bump) :
  - **C1** (`fc763a72` RED EW-SRC, `dcba414d` GREEN) : `scripts/check-mission-exit.sh` préfère le module conductor voisin
    quand le gate est dans le dépôt source (plus de « génération du verrou : ? » causée par un `driver-lock.sh` d'avant la phase).
  - **`references/mission-flow.md`** : précision de prose (R-4) ; un ANCIEN verrou périmé rend le même `reason`
    `stale-requires-takeover` avec un `hint` `recover` à exécuter tel quel, et `legacy-lock-held` peut aussi surgir juste après la pose.
  - **2026-10-13** (arbitrage Samuel, AskUserQuestion session principale, 2026-10-13 ; P57-D-49, P57-D-45) :
    `takeover --ws` refuse lui aussi devant un ancien verrou : le refus est celui d'`acquire` dans le même état (vivant :
    `legacy-lock-held`, `hint` `release --owner=…` ; périmé : `stale-requires-takeover`, `hint` `recover`), à exécuter tel qu'il est rendu ;
    `mission-flow.md` dit la progression du watchdog (`progress_epoch` ou commit le plus récent des worktrees du dossier git commun) et sa limite.

## [v2.27.1] — 2026-10-08 (carte d'intention : choix du planning, Phase 41.2)

**Patch** (routage, PR #130) :

- **`references/intent-routing.md`** :
  - « démarrer un projet » et « onboarde ce codebase » enchaînent sur `vf-split-planning` à la fin de
    l'initialisation.
  - Nouvelle intention : « on sera plusieurs sur ce lab / sépare le planning en sujets ».
  - Nouvelle intention : « reprends / travaille sur le sujet X ». Le sujet X est passé explicitement dans le mandat
    de l'équipe dispatchée (P412-D-10).

## [v2.27.0] — 2026-10-06 (emprunts Pocock : cadrage, revue, frontière de phase, Phase 41.4)

**Minor** (comportements neufs, POCK-01 à POCK-04, POCK-06) :

- **`references/mission-flow.md` §Pattern F, frontière de questions** (POCK-01, P414-D-08) : un cadrage
  pose toute sa frontière en un tour (une recommandation par question, un fait ne se demande jamais à
  l'humain, `AskUserQuestion` groupé par zone) ; fin de cadrage = frontière vide. Une seule voix :
  `head-governance.md` §1, `intent-routing.md`, `AGENT.md` (« une question courte » resserré en
  renvoi) et `vf-dev-manager.md` y renvoient au lieu de la recopier (P414-D-12).
- **`references/head-governance.md` §3** (POCK-03) : frontière de phase à la sortie d'un geste ou d'une
  mission (continuer, clear, handoff, sous-agent, compact) et ligne « moins cher la prochaine fois » ;
  le décompte devient « sept contrôles » (E1 à E7). E3 y est décrit comme le gate réel (merge-danger call conforme, MANQUE ou
  INDÉTERMINÉ).
- **`agents/vf-reviewer.md`, `references/mission-contracts.md` §Étage revue** (POCK-04, P414-D-05,
  P414-D-07, P414-D-20, P414-D-22) : revue à deux axes, Standards et Spec (contre le PLAN de
  l'étape), en parallèle, un `review_path` distinct par axe. Règle finale, écrite une seule fois au
  contrat : un axe est `passed` sans finding bloquant ni majeur (seuil d'un axe, D-20) ; un axe Spec
  `skipped` (revue d'implémentation d'une mission design, sans PLAN, nœud `revue:écran-X`) sort de la
  conjonction, le statut global se calcule sur les axes jugés ; aucun axe jugé, ou un axe attendu non
  produit, ou un PLAN attendu absent du brief (`revue-N`/`join-N`) → `blocked` (D-22, ratifiée par
  Samuel). Remplace le verdict unique « PASS / correctifs requis ». La sonde réelle est jouée dans
  les deux sens et consignée dans `41.4-SONDE-POCK04.md` (P414-D-07 étendue par P414-D-21) ; limite :
  elle exerce la définition de l'agent du worktree, pas l'agent installé.
- **`scripts/check-mission-exit.sh` E3** (POCK-06, P414-D-11) : lit la section `## Merge-danger call`
  du corps de PR (Porte sens unique / double sens, Rayon d'explosion d'au moins 10 caractères) ;
  issues SAIN, MANQUE nommé, INDÉTERMINÉ. Contenu discriminé : section absente, répétée (titre exact
  en double), Porte absente, invalide, répétée ou contradictoire ; seuil compté en caractères, blancs
  exclus ; une section dans un bloc de code ou un commentaire HTML n'existe pas ; une erreur de
  l'analyseur tombe en INDÉTERMINÉ, jamais lue « Porte absente ».
- **`references/docs-flow.md`** (POCK-02) : régime du glossaire de domaine du lab (`docs/_transverse/`),
  exception « pendant le cadrage ».
- **Tests** : `test-dev-orchestrator.sh` T39 à T43 (ancres de doctrine, 39 mutants discriminants) ;
  `test-check-mission-exit.sh` 135 assertions (cas 44 à 75), 35 lignes « TUE » (mutants E3a à E3z,
  E3x, E3x2, E15, E18, contrôle de portabilité awk). E3 donne le même verdict sous BWK awk et sous
  mawk : la fence indentée de 0 à 3 espaces se retire par une boucle explicite (`strip3`), jamais par
  un quantificateur répété ni un intervalle ; la ligne « Rayon d'explosion » hors section et « Porte »
  invalide + valide rendent MANQUE (cas 73, 74).
- **`skills/vf-dev`, `skills/vf-auto`** : `vf-invocation: model` (POCK-07, classe vérifiée par
  `check-skills.sh --callers-root`).

## [v2.26.0] — 2026-10-01 (contrôle E7 de fin de mission, Phase 41.3)

**Minor** (nouveau contrôle de sortie) :

- **`scripts/check-mission-exit.sh` E7** (SOBR-07) : contrôle en delta du rangement de la mission
  (budgets de méthode, archivage `--auto`) ; issues MANQUE / SAIN / INDÉTERMINÉ. Suite
  `tests/test-check-mission-exit.sh` étendue.
- **`references/mission-flow.md`** : la clôture de mission déclenche l'archivage automatique et le
  contrôle E7 ; `agents/vf-dev-manager.md` aligné.

## [v2.25.0] — 2026-09-28 (budgets de méthode à la clôture de mission)

**Minor** (nouvelle étape de clôture) :

- **`references/mission-flow.md` §Budgets de méthode** : à la clôture, avant le relâchement du
  verrou, le manager lance `check-method-budget.sh --quiet` et agit : un STATE dépassé voit sa
  position courante **remplacée** (l'ancien contenu part dans `.planning/archives/state/`), un
  worktree RANGEABLE créé par la mission est retiré sans `--force`, un ORPHELIN est élagué ; le
  reste va au rapport, section `## Budgets`. Motif mesuré sur un lab client : `STATE.md` à 195 Ko
  (un point ajouté en tête à chaque mission), 19 worktrees sur un dépôt.
- **`agents/vf-dev-manager.md`** : la ligne de clôture appelle le script avant le relâchement du
  verrou (nombre de lignes inchangé, 250).
- **`references/head-governance.md` §3** : la section `## Budgets` du rapport est relayée à
  l'utilisateur, hors gate, non bloquante. E1 à E6 inchangés.

## [v2.24.2] — 2026-09-26 (Phase 43 — durcissements MCP, FABR-10)

**Patch** (durcissement) :

- **`scripts/inject-mcp-tools.sh`** : (a) une valeur `vf-mcp-tools` malformée (pas de séparateur,
  liste d'outils vide, segment hors charset, serveur vide, guillemet non fermé, clé en double,
  continuation indentée, espace avant le deux-points…) est désormais **refusée** en mode
  injection — rc 1, fichier non modifié, les autres fichiers du dossier restent traités — au lieu
  d'un no-op silencieux ; le mode `--verify` (lecture seule) est **inchangé**. (b) un serveur MCP
  cité qui ne résout dans aucune source (union du scope projet et du scope global, ADR-051-B)
  déclenche désormais un **message honnête qui NOMME le serveur et la source réellement
  consultée**, au lieu d'un no-op muet — cas `test-inject-mcp-tools.sh#T32` (non-régression) et
  `test-inject-mcp-tools.sh#T33` (WARNING nommant l'union).
- **`plugin/_internal/vibeflow-update.sh`** : le moteur d'install **relaie désormais** dans le
  journal d'installation les lignes `WARNING:`/`ERROR:` émises sur stderr par l'injecteur —
  conséquence directe du durcissement (b), auparavant stdout et stderr de l'injecteur étaient
  entièrement jetés.
- **Constat** : les neuf cas de découverte du scope global documentés dans l'en-tête de
  `test-inject-mcp-tools.sh` depuis la Phase 21 (`T23` à `T31`) n'ont jamais existé dans le code
  de cette suite — fantômes, non restaurés par ce patch (hors périmètre, laissé à la revue de
  Samuel).

Décision citée : « D-Q3 — Willy, AskUserQuestion, session principale, 2026-09-24 » (« garder les
deux déclarations »). Détail : `43-05-SUMMARY.md`.

## [v2.24.1] — 2026-09-25 (registre de citation et doctrine workstream-aware, Phase 41.1)

**Patch** (durcissement et doctrine, pas une capacité neuve) :

- **`scripts/discover-unintegrated-docs.sh`** : le registre de citation ne lit plus seulement la
  racine de `.planning/` — il cite **chaque compartiment** présent sur le disque, et quand il ne
  peut PAS le faire, il le **dit sur stderr** au lieu de se taire.

**Doctrine (Phase 41.1, lot L07 — WSAW-05/06/07)** — origine : l'angle mort constaté à la
partition D-02 du 2026-09-23 (PR #94), repris à l'ouverture de la Phase 41.1 depuis le ROADMAP.

- **`references/workstreams.md` §1** : la **procédure de bascule** et sa **précondition
  vérifiable** — absentes jusqu'ici, §1 ne donnait que `create <nom> --migrate-name <nom>`. La
  précondition est la condition dure du §5 (« aucune partition tant qu'une phase est en vol »),
  nommée comme un **champ du disque** à lire, jamais présumée depuis la mémoire d'une session.
- **`references/workstreams.md` §3** : l'affirmation devenue **fausse** depuis la PR #94 (« l'état
  nominal de tous nos labs à ce jour ») est corrigée — elle distingue désormais **ce** dépôt
  (`vibeflow-os`, partitionné depuis le 2026-09-23) des **labs qui installent VibeFlow**, où le
  non-partitionné reste le défaut.
- **`references/workstreams.md` chapeau** : le **choix** de partitionner et son **démarrage**
  entrent dans le vocabulaire du fichier ; le contenu doctrinal de ce choix appartient à la
  Phase 41.2.
- **`references/workstreams.md` §6 (neuf)** : la **définition unique** de « compartiment
  conforme » — la trichotomie D-02 **amendée** (conforme / non initialisé sur le frontmatter
  seul / verdict nommé d'ambiguïté, une notice jamais un échec / corrompu), recopiée **verbatim**
  du cadrage et vérifiée par `cmp`. Elle vit désormais dans un artefact **versionné et
  distribué** : la Phase 41.2 la consomme (WSCH-02) sans avoir accès au CONTEXT d'une phase close.
- **`docs/ADR.md` (ce dépôt, hors module)** : ADR-069 gagne un amendement daté 2026-09-23 qui pose
  la **frontière gate/workflow** par le rôle — `GSD_WORKSTREAM` reste le canal nominal de ce qui
  travaille, un gate ne dérive jamais sa cible d'une valeur qu'un `export` peut changer.
## [v2.24.0], 2026-09-24 : confiance d'un jugement dans les rapports typés + allocation du head en trois questions

**Minor** (deux contrats évoluent, additifs — absent = comportement inchangé) :

- **`references/mission-contracts.md` §Confiance d'un jugement** : le bloc typé (et chaque
  finding) gagne un champ optionnel `confiance` (0–1). Il ne qualifie qu'un **jugement** (revue,
  audit, critique scorée, allocation), jamais une preuve machine. `SEUIL_CONFIANCE = 0.6`, défini
  ici et seulement ici (même régime DRY que `SEUIL_EQUIPE`) : un `passed` de jugement sous le
  seuil est requalifié `gaps_found` + finding `ask-user` par le manager — aucun mécanisme neuf,
  l'escalade humaine existante fait le reste. Les confiances sont recopiées verbatim dans le
  « Rapport de mission » (bullet `Confiances (si portées)`), jamais moyennées : c'est la matière
  d'une future mesure du seuil, pas une statistique. Inspiré du contrat des modèles de décision
  typée (`docs/research/2026-09-24-jev-system-one.md`).
- **`references/head-governance.md` §1 « Trois questions avant l'échelle »** : avant de lire la
  table d'allocation, le head note séparément coordination, incertitude et conséquence ; niveau =
  max(coordination, incertitude), une conséquence forte abaisse d'un cran le palier de montée.
  Sous `SEUIL_CONFIANCE`, il propose au lieu de dispatcher d'office, même en boucle autonome.
  `SEUIL_EQUIPE` et les signaux « mission » restent la référence : ces questions disent où lire
  la table, pas quoi lancer.
- **Suite** : T9c vérifie que `SEUIL_CONFIANCE` est défini dans `mission-contracts.md` et que
  `team-kernel.md` le cite sans en recopier la valeur.

## [v2.23.1], 2026-09-23 : ledger d'exigences et E4 de check-mission-exit.sh rendus workstream-aware (D-02)

**Patch** (correctif : ces scripts étaient cassés sur un dépôt partitionné, pas une capacité
neuve) :

- **`check-requirements-survival.sh` / `restore-requirements-ledger.sh` / `requirements-survival-detect.sh`**
  (LEDG-01/02) : résolvaient toujours littéralement `<path>/.planning/REQUIREMENTS.md` — jamais
  le compartiment de workstream actif, une fois le lab partitionné (D-02, 2026-09-23).
  `vf_ledger_state()` accepte désormais un second paramètre optionnel
  `<live_requirements_override>` (rétrocompatible, omis = comportement historique) ; les deux
  scripts résolvent le compartiment actif via `workstream-policy.sh` (même politique partagée que
  `check-workstream-pointer.sh`/`check-divergence.sh` : canal `GSD_WORKSTREAM` puis pointeur
  `.planning/active-workstream`), best-effort et fail-open (D-18-10 : jamais un FAIL sur le
  contenu). `MILESTONES.md` et l'archive `milestones/<jalon>-REQUIREMENTS.md` restent partagés à
  la racine du `.planning/` — seul le ledger vivant est déplacé. Codes de sortie inchangés.
  Nouveaux cas de test (39-41 côté `check-requirements-survival`, 28-30 côté
  `restore-requirements-ledger`) : preuve par divergence qu'un compartiment nommé avec son propre
  `REQUIREMENTS.md` est bien lu (et écrit, sous `--write`), pas la racine.
- **`check-mission-exit.sh`** — E4_ROADMAP et E4_STATE résolvaient toujours littéralement
  `<root>/.planning/ROADMAP.md` et `.planning/STATE.md` — jamais le compartiment de workstream
  actif. Même patron que ci-dessus : source `workstream-policy.sh`, cible
  `<root>/.planning/workstreams/<nom>/{ROADMAP,STATE}.md` si un workstream résout, replie sur
  `<root>/.planning/{ROADMAP,STATE}.md` sinon (labs non partitionnés, comportement historique
  inchangé). Sémantique et codes de sortie d'E4 inchangés. Suite existante rejouée sans
  régression (28/28).
- Motif : issue amont, angle mort découvert lors de la partition D-02 de ce dépôt le 2026-09-23 —
  ces gardes et ce ledger supposaient jusqu'ici un planning non partitionné.

## [v2.23.0], 2026-09-22 : registre des agents dispatchés et reprise après chien de garde (issue #82)

**Minor** (nouvelle doctrine de reprise, contrat observable du gate de sortie étendu) :

- `references/mission-flow.md` §Pattern I : registre des agents dispatchés (emplacement canonique
  à côté du verrou, justifié contre le `dag.json`), consignation à chaque dispatch et fermeture
  à chaque retour par le manager ET par les workers (commandes exactes, `--depth=2` pour un
  sous-agent de worker), section « Reprise après arrêt sur chien de garde » (état du dépôt avant
  le DAG, nœuds `running` d'un manager mort considérés morts, inventaire `orphans`, arrêt de la
  feuille vers la racine en relistant après chaque `TaskStop`, suppression des worktrees
  jetables, puis redispatch), les deux comportements de Claude Code à contourner (`TaskStop` sans
  effet immédiat, réveil d'un parent `completed` par la fin de son enfant) et la règle des
  workers (jamais terminer son tour avec un enfant en cours sans l'avoir consigné).
- `agents/vf-dev-manager.md` : consigne le registre au point 1 de la discipline de pilotage et
  au dispatch de la frontière, et une conduite « Manager mort » distincte du réveil (Pattern G),
  renvoyant à mission-flow §Pattern I. 250 lignes, 46 instructions (baseline inchangée).
- `agents/vf-coder.md`, `agents/vf-reviewer.md` : règle du registre pour les workers (un
  sous-agent lancé est consigné avant la fin du tour, fermé au retour, signalé au bloc typé s'il
  tourne encore).
- `scripts/check-mission-exit.sh` E1 : lit aussi `children_running` du `status` du verrou ; un
  verrou relâché avec des agents consignés encore `running` est un manque (mission terminée mais
  pas inerte) ; valeur non numérique = indéterminé ; champ absent (kernel antérieur) = sous-contrôle
  non applicable, dit sur la sortie d'erreur. Lecture seule inchangée (D-11).
- `test-check-mission-exit.sh` : cas 23 à 27 (28 cas). `references/_index.md` et README alignés.
- Dépend de `conductor` v1.39.0 (verbes `register`, `close`, `orphans` de `driver-lock.sh`).
- Motif : issue #82 (manager mort deux fois, enfants sans propriétaire, parent `completed`
  ressuscité par la fin de son enfant, manager terminé listé trois heures) ; lié à #81, dont la
  parade « dispatcher puis terminer son tour » est ce qui laisse les orphelins. Cette parade
  n'est pas modifiée.

## [v2.22.3] — 2026-09-17 (hotfix v2.63.2 — profondeur de spawn B1/B2)

**Patch** (correctif de doctrine, aucune nouvelle capacité) :

- B1 : `vibeflow-head` est désormais incarné en session principale (via `/vf-dev`), jamais
  dispatché en `Task` — profondeurs visées manager 1, `vf-coder` 2, briques GSD 3.
- B2 : `vf-coder` vérifie la présence de l'outil `Agent` avant d'agir ; présent →
  `gsd-quick --validate` obligatoire (l'allowlist déclarée ne le bride pas à l'exécution) ;
  absent → `blocked` avec `cause: "profondeur"`, mandat intact, sans coder.
- Constat mesuré le 2026-09-17 : outils `Agent`/`Task` absents à la profondeur 3, allowlist
  `Agent(...)` d'un agent non appliquée à l'appel côté runtime (limite non documentée pouvant
  évoluer avec Claude Code). Incident Phase 40.1 expliqué dans `references/head-governance.md`.
- Nouveau `T38` (`test-dev-orchestrator.sh`) : discriminant par mutation sur le contrôle de
  profondeur B1/B2.
- Manuel FR/EN (`the-agents-that-ship.md` / `les-agents-livres.md`) : une phrase précise que le
  head tourne en session principale, jamais en sous-agent.
- Autorisation : arbitrage Samuel, AskUserQuestion session principale, 2026-09-17.

## [v2.22.2] — 2026-09-16 (Phase 40.1)

**Patch** (correctif de gate, aucune nouvelle capacité) :

- Seuils de densité des tests T3, T5, T8, T22, T31-G, T35 relevés au plafond ADR-029 de
  300 lignes (assertions binaires ; l'avertissement dès 251 relève du gate du dépôt) ;
- README et GSD-PIPELINE.md alignés sur le nouveau plafond ;
- Autorisation : arbitrage Samuel D-01, AskUserQuestion session principale (relais
  SendMessage), 2026-09-16.

## [v2.22.1] — 2026-09-16 (hotfix v2.63.1 — le head gouverne, il ne fait plus le geste GSD)

**Patch** (correctif de doctrine, aucune nouvelle capacité) :

- **Le head ne gouverne plus en invoquant lui-même un skill ou un agent `gsd-*` (A1)** :
  `AGENT.md` documentait à tort `vibeflow-head` comme invoquant `gsd-quick` /
  `gsd-execute-phase`… en direct — arbitrage Samuel, AskUserQuestion session principale,
  2026-09-16. Le head détecte l'intention et dispatche l'équipe qui la porte : `Task(vf-coder)`
  pour une tâche courte (un commit, sans impact archi), `Task(vf-dev-manager)` /
  `Task(vf-design-manager)` au-delà (A2). La Carte d'intention d'`AGENT.md` et la colonne Mind de
  `head-governance.md` §1 ne nomment plus aucun `gsd-*` ; `intent-routing.md`,
  `mission-contracts.md`, `GSD-PIPELINE.md`, `docs-flow.md` et `ingestion-flow.md` précisent que
  les gestes `gsd-*` qu'ils citent restent ceux de l'équipe mandatée, jamais du head lui-même.
- **`vf-coder.md`** ajoute le mandat « tâche courte » dispatché directement par le head, et
  généralise ses renvois d'escalade au dispatcheur (head ou manager selon qui l'a mandaté).
- **`vf-dev` et `vf-auto`** (skills) portent la même doctrine — plus de mention d'invocation
  directe d'un skill `gsd-*` par le head.
- **`test-dev-orchestrator.sh`** : nouveau `T37` — aucun `gsd-*` dans les deux tables de
  référence du head, `vf-coder.md` nomme `vibeflow-head`, détection prouvée DISCRIMINANTE par
  mutation (réinjection d'une ligne `gsd-quick`) dans les deux fichiers. `T37(a)` confirmé
  ROUGE sur l'`AGENT.md` pré-hotfix (12 occurrences de `gsd-*` détectées).
- **Correction ciblée post-revue sur `AGENT.md`** (3 findings) : Iron Laws 1 et 2 nomment
  désormais l'équipe comme destinataire de la délégation ; le §Next steps annote l'audit
  read-only comme « porté par l'équipe » ; le §Garde-fous conserve intégralement la garantie
  ADR-031 avec l'exécutant devenu l'équipe mandatée par le head, jamais « je lance ». Budget
  ADR-029 inchangé : 209 lignes / 33 instructions (armé, marge zéro).
- **Correctif ciblé (option a) — chemin court head → `vf-coder` sans revue séparée** : la revue
  avait relevé qu'aucun mécanisme de relecture n'existait sur ce chemin (`vf-reviewer` n'étant
  dispatché que par un manager) — arbitrage Samuel, AskUserQuestion session principale,
  2026-09-16, option (a). Sur un mandat « tâche courte », `vf-coder` lance désormais TOUJOURS
  `gsd-quick --validate` (`gsd-quick-batch --validate` si ≥ 2 items) : plan-checking ≤ 2
  itérations + vérification post-exécution par `gsd-verifier` sert de vérification outillée du
  chemin court. `vf-coder.md` (§Entrée, §Retour) et `head-governance.md` (§1, colonne Condition,
  jamais Mind) documentent la distinction avec le cycle d'étape (manager → `vf-reviewer`,
  inchangé). Budget ADR-029 inchangé : 122 lignes / 21 instructions (armé, marge 2 instructions).

## [v2.22.0] — 2026-09-15 (Phase 40 — vibeflow-head, gate de sortie de mission, contrat de preuves E6)

**Minor** (nouvelle capacité — head of minds, aucune régression sur l'existant) :

- **Renommage sans alias survivant (HEAD-04)** : l'agent routeur `vibeflow-dev` devient
  `vibeflow-head` — 22 fichiers renommés/réécrits, garde anti-alias `T36` (motif assemblé à
  l'exécution, jamais un grep littéral de son propre nom) avec mutation prouvant à la fois la
  détection ET l'exemption du `CHANGELOG.md`.
- **Contrat de preuves E6 (HEAD-03)** : `references/mission-contracts.md` §Contrat de preuves E6
  — chaque verdict du rapport de mission porte sa commande, son code de sortie et son SHA (ou la
  marque `amont` pour un verdict relayé, jamais rejoué) ; décompte de mission ajouté au rapport
  compact, à budget de lignes constant.
- **Gouvernance de sortie (HEAD-01)** : `references/head-governance.md` — échelle d'allocation à
  sens unique (quick/debug/execute/manager), séquencement selon les dépendances de la feuille de
  route, contrat de sortie et économie de mission, chargée on-demand (ADR-030, une seule voix) ;
  `AGENT.md` restructuré ≤ 250 lignes (ADR-029) en renvoi condensé.
- **`scripts/check-mission-exit.sh` (HEAD-02)** : gate de sortie de mission — six contrôles E1
  (verrou de driver relâché, lecture seule D-11) à E6 (chaque verdict porte sa preuve, lu sur le
  rapport détaillé écrit sur disque), quatre codes de sortie 3 sain / 0 manque nommé /
  4 indéterminé / 64 outillage illisible, précédence explicite 64 > 4 > 0 > 3 (D-06 : un contrôle
  sans source de vérité rend le verdict global indéterminé, jamais un vert par défaut). Cascade
  de résolution des scripts frères de `mission-flow.md`, sentinelle `dag.sh`, résolue relativement
  à la racine passée en argument (testabilité sur fixture jetable). Suite
  `scripts/tests/test-check-mission-exit.sh` : 23 cas, dont les six mutations de fixture E1-E6
  (QUAL-01, chacune assertant le code ET le nom du contrôle), le cas E6-tableau-de-preuves vide,
  la discrimination machine sain/manque/indéterminé, la preuve de lecture seule du dépôt inspecté
  (D-10), la garde D-11 prouvée par mutation du script lui-même, et les deux causes
  d'indétermination E1 départagées (cascade non résolue vs `driver-lock.sh` absent) — plus une
  mutation structurelle exécutée en `<verify>` (excision chirurgicale de chacun des six blocs
  `# >>> Ex`/`# <<< Ex`, rejeu de la suite complète, restauration), qui prouve que chacun des six
  contrôles contribue réellement au verdict.
- **Périmètre hors mission, assumé (D-16)** : le bump de la racine, le tag annoté et la release
  GitHub restent le geste humain de livraison, gaté par Samuel après revue de la PR — aucun des
  trois n'est joué par cette version.

## [v2.21.0] — 2026-09-15 (moteur gsd-core périmé : détecté et mis à jour sous autorisation)

**Minor** (nouvelle capacité de `scripts/ensure-deps.sh`, aucun changement du chemin par défaut) :

- **Le bug** : un poste avec `@opengsd/gsd-core` 1.13.0 alors que 1.14.0 était publié restait
  « GSD déjà présent (skip) » pour toujours — `ensure_gsd()` ne lisait jamais le `VERSION`
  installé, et `check-gsd-engine.sh` ne compare aucun numéro par doctrine (D-05, piège legacy
  1.42.3). `/vf-update` ne voyait donc que l'état legacy, jamais un gsd-core périmé.
- **La référence** : « la plus récente pour VibeFlow » = la dernière version **publiée** qui
  satisfait le plafond `^1` (`npm view @opengsd/gsd-core@^1 version`), exactement ce qu'une install
  neuve résoudrait. `GSD_PACKAGE`/`GSD_RANGE` définis une seule fois, partagés par l'install, la
  mise à jour et la sonde.
- **`--check-engine-update`** (lecture seule, `npm view` borné par `fetch-timeout`/`fetch-retries=0`,
  jamais `npx`) : périmé → `[gsd-outdated] … A.B.C installé → X.Y.Z publié` sur stdout, exit 0 ;
  à jour, état absent/legacy, réseau KO ou VERSION illisible → stdout vide, exit 3. Même contrat
  de sortie que `check-gsd-engine.sh`.
- **`--upgrade-engine`** / `VF_ENSURE_UPGRADE_ENGINE=1` : autorise la relance de
  `npx -y @opengsd/gsd-core@^1` sur un gsd-core lisible et **strictement inférieur** au dernier
  `^1` publié (`sort -V`, jamais lexical). Indécidable ≠ périmé : VERSION illisible ou registre
  injoignable → skip explicite, jamais d'install à l'aveugle. Dry-run respecté.
- **Chemin par défaut inchangé** : sans autorisation, l'état gsd-core garde son skip historique,
  **sans aucune sonde réseau** — la mise à jour est un geste autorisé par l'appelant (`/vf-update`,
  ADR-031), jamais un effet de bord du bootstrap. Le skip nomme désormais la version installée.
- **Suite** `tests/test-dev-orchestrator.sh` : 11 cas `T2u-A..K` (signal, à jour, réseau KO,
  absence d'autorisation, mise à jour, no-op, dry-run, hors périmètre, env ≡ flag, semver vs
  lexical, VERSION hostile) — tous rouges avant le fix, exécutés, 199/199 après.
- Preuve sur poste réel le 2026-09-15 : `--check-engine-update` → 1.13.0 installé → 1.14.0 publié,
  exit 0.

## [v2.20.4] — 2026-09-14 (Phase 39 — doctrine workstreams : dispatch explicite par compartiment, traçabilité des arbitrages)

**Patch** (doctrine et gabarit de dispatch, aucun script modifié) :

- **`agents/vf-dev-manager.md`** (250/250 lignes, plafond ADR-029 tenu) : deux résolutions de
  workstream distinctes, jamais confondues — le manager exporte `GSD_WORKSTREAM` et passe `--ws`
  pour SA résolution ; **chaque worker dispatché reçoit `--ws <nom>` explicitement dans sa propre
  commande**, jamais par héritage d'un export qui n'isole rien entre workers lancés dans le même
  shell (même `CLAUDE_CODE_SESSION_ID`, D-10 ouverte). `GSD_SESSION_KEY` distinct par mandat dès
  que ≥ 2 workers concurrents visent des compartiments différents (D-05, discipline VF-side).
- **`references/mission-flow.md`** : rappel de partition au point de dispatch — dès que ≥ 2 `vf-*`
  concurrents tournent sur des scopes disjoints de `vibeflow-os`, la partition réelle du dépôt se
  repose (déclencheur D-02, `.planning/STATE.md` § Decisions, inscrit par le plan 39-03).
- **`references/workstreams.md`** §4 : précision datée (ADR-069, amendement 2026-09-09) — le
  `ROADMAP.md` d'un compartiment n'est structurel pour `pr-branch` **ni au niveau chemin ni au
  niveau commit** (exclu en silence dans les deux modes `pr_strict`) ; le complément mécanique
  (`scripts/hooks/post-merge` + `check-divergence.sh`, conductor v1.35.0) est nommé, le geste manuel
  reste le repli sur un dépôt non armé.
- **`references/mission-contracts.md`** : section « Traçabilité des arbitrages humains dans les
  commits » — un manager qui relaie un arbitrage dans un mandat transmet **le canal et la date**
  (règle canonique dans le `CLAUDE.md` racine, adoptée le 2026-09-10 sur le commit `8fc4b45`).

## [v2.20.3] — 2026-08-30 (Phase 38 — description de frontmatter YAML strict, plan 38-08)

**Patch** :

- **Description de frontmatter passée en scalaire mono-ligne quoté** — la description est désormais un scalaire guillemets doubles mono-ligne (texte strictement inchangé), pour traverser sans perte un parseur YAML strict ET la logique d'extraction de gsd-core (`extractFrontmatterField`). 5 fichiers du module concernés. Gate : `plugin/conductor/scripts/check-description-fidelity.sh` (Phase 38, plan 38-08, FIDE-01/FIDE-02).

## [v2.20.2] — 2026-08-28 (bootstrap multi-runtime — Superpowers dispatché par runtime détecté, RUNT-01/02)

**Patch** (durcissement, comportement observable modifié uniquement sur un poste Codex ou sur un
poste sans CLI `claude` détectée) :

- **Le défaut, mesuré au cadrage Phase 38** : `detect_superpowers()`/`ensure_superpowers()` dans
  `ensure-deps.sh` appelaient `command -v claude` / `claude plugin ...` en dur. Sur un poste où le
  runtime détecté n'est pas `claude` (Codex, canal natif `codex plugin` assumé par défaut — non
  mesuré sur le binaire réel, 38-CONTEXT.md), les 2 checks et
  les 2 gestes d'install échouaient AVANT même d'atteindre l'adaptateur — aucun geste réel, aucune
  dégradation déclarée, juste un `command -v claude` silencieusement faux.
- **Le fix** : les 2 sites (`detect_superpowers`, `ensure_superpowers`) routent désormais par
  `plugin/_internal/runtime-cli-dispatch.sh`, une table de dispatch partagée (détection
  `VF_RUNTIME`/cascade `command -v`, résolue par la cascade EXACTE de `find_hooks_merger()`) : sur
  `claude` ou `codex`, le geste RÉEL est exécuté (mêmes verbes `list --json`/`install`/
  `marketplace add`) ; sur OpenCode/kimi-code (non mesurés) ou runtime absent, dégradation
  DÉCLARÉE (étape manuelle affichée, exit propre) — jamais un échec silencieux.
- Ajout de `ensure_codex_preconditions_if_applicable()` : sur un poste Codex détecté, pose
  `multi_agent_v2` si inactif (commande officielle `codex features enable`, idempotent) et
  DÉCLARE (jamais n'auto-écrit) l'état de `trust_level` du dépôt — les deux préconditions
  100% silencieuses mesurées en session réelle (38-CONTEXT.md), fermées côté installeur.
- Repli inchangé : script partagé introuvable (poste pas encore mis à jour) → comportement
  `claude`-figé ACTUEL, aucune régression.

## [v2.20.1] — 2026-08-28 (vf-coder peut relayer une correction au sous-agent qu'il a spawné)

**Patch** (durcissement, comportement observable modifié uniquement en cours d'exécution
concurrente) :

- **Le défaut, mesuré en réel** : `vf-coder` n'avait pas `SendMessage` dans son `tools:`. Quand le
  manager lui envoyait une correction en cours d'exécution, `vf-coder` ne pouvait pas la relayer au
  sous-agent planner qu'il avait lui-même spawné — il devait relancer un agent **frais** (pas une
  reprise), ce qui a produit une exécution concurrente sur le même fichier lors de cette mission.
  Terminé sans casse grâce à une vérification en lecture seule avant commit, mais fragile.
- **Le fix** : ajout de `SendMessage` à l'allowlist `tools:` de `plugin/dev-orchestrator/agents/vf-coder.md`
  — rien d'autre n'a changé dans ce fichier. Le principe rétabli : un worker qui spawne un
  sous-agent doit pouvoir corriger ce qu'il a spawné, plutôt que de le dupliquer.

## [v2.20.0] — 2026-08-28 (la garde Node répare au lieu de refuser — BOOT-01)

**Minor** (capacité nouvelle : `ensure-deps.sh` installe désormais un runtime, ce qu'il n'a jamais
fait ; comportement observable modifié sur tout poste sous Node 24) :

- **Le seuil passe de Node 22 à Node 24.** `engines` de `@opengsd/gsd-core` est passé à `node>=24`
  en 1.11.0. Le point important n'est pas le seuil, c'est ce qui se produisait en dessous :
  `npx -y "@opengsd/gsd-core@^1"` **n'échoue pas** sous Node 22 — npm résout la dernière version
  dont les `engines` sont satisfaits et installe **1.10.0 sans le dire**. Le poste repartait avec un
  moteur antérieur, sans qu'aucune sortie ne le signale. C'est le motif « close ≠ releasé ≠
  installé », cette fois appliqué à la distribution.
- **La garde ne refuse plus, elle répare.** Sous un Node trop ancien, le script installe Node 24
  **sous `$HOME`**, en pilotant un gestionnaire de version déjà présent (nvm, fnm, volta, mise) ou,
  à défaut, en posant nvm au tag épinglé `v0.40.7`. Puis le bootstrap **reprend** — le `npx` qui
  suit voit le nouveau runtime.
- **Ce que la mécanique s'interdit** : aucun `sudo` ; aucune install par gestionnaire système
  (brew/apt/dnf), qui remplacerait le Node dont d'autres projets du poste dépendent ; aucun
  téléchargement depuis une branche mouvante (le tag nvm est épinglé, ce script est exécuté, pas
  seulement lu). Sous MSYS2/Cygwin l'auto-install est **refusée** plutôt que tentée à mi-course.
- **Opt-out** : `VF_ENSURE_AUTO_NODE=0` — le script nomme alors l'étape manuelle sans rien poser.
- **Preuve d'usage, pas seulement de tests** : conteneur `node:22-slim` → le script monte Node
  lui-même et pose **gsd-core 1.11.0**, là où le même conteneur recevait 1.10.0 en silence.
- **Quatre cas neufs** (T2e-A seuil, T2e-B reprise du bootstrap, T2e-C opt-out, T2e-D échec
  bruyant), discriminance prouvée par trois mutations : seuil abaissé → T2e/T2e-A rouges ;
  réparation neutralisée → T2e-B rouge ; opt-out ignoré → T2e-C rouge.

## [v2.19.1] — 2026-08-27 (Phase 35 — index de capabilities réaligné sur gsd-core 1.11.0)

**Patch** (donnée de référence régénérée, aucune capacité nouvelle) :

- **`references/gsd-capabilities-index.md` régénéré** : l'index versionné avait dérivé du moteur
  installé depuis la montée de `@opengsd/gsd-core` en 1.11.0, ce qui laissait la suite
  `test-dev-orchestrator` **rouge sur `main`** (cas T28-F). L'index reflète de nouveau le moteur.

## [v2.19.0] — 2026-08-18 (Phase 18 — survie du ledger d'exigences)

**Minor** (deux capacités publiques neuves : gate SessionStart + geste de rattrapage).

- `check-requirements-survival.sh` (LEDG-02, plan 18-01) — 6e signal `SessionStart · startup` de
  `hooks/hooks.json`. Lecteur d'absence, jamais juge de contenu (D-18-10) : 5 issues QUAL-01—
  silence / `[ledger-absent]` (jalon clos, `.planning/REQUIREMENTS.md` disparu) /
  `[ledger-exigences-disparues]` (≥1 ID d'exigence garanti/voyageur disparu sans trace, diff d'IDs
  entre l'archive du jalon et le ledger vivant) / `[ledger-illisible]` bruyant /
  `[ledger-outil-absent]` bruyant. Marqueur d'armement versionné
  `.planning/.requirements-survival-armed` (D-18-09), premier fichier-sentinelle de ce type dans
  ce repo. Primitive partagée `requirements-survival-detect.sh` (`vf_ledger_state`), suite
  `test-check-requirements-survival.sh` (436 l., 41 assertions, 5 mutations).
- `restore-requirements-ledger.sh` (LEDG-01, plan 18-02) — rattrapage outillé : roll-forward depuis
  l'archive d'un jalon clos, diff par défaut, écriture uniquement sous `--write` (D-18-06). Garde
  de non-écrasement d'un ledger vivant, `--overwrite-live` explicite avec sauvegarde
  `.bak-<jalon>` tracée. Classification statut→destin `vf_ledger_classify` (extension de la même
  primitive) : caduc (précédence absolue) > case non cochée = voyage > case cochée + statut
  reconnu livré (`Complete`/`Done`, insensible à la casse, ou `Livré v`) = garantie > repli voyage
  par défaut, jamais perdu > forme non reconnue (repli ultime). Rejoué sur l'archive réelle
  `agentique-v1.0-REQUIREMENTS.md` : 93 garanties + 42 voyage + 1 caduque = 136/136, zéro perte.
  Les voyageuses portent leur propre H2 `## Reportées`, sœur de `## Garanties` — jamais nichées
  dedans (règle du prochain H1/H2, D-18-03). Suite `test-restore-requirements-ledger.sh` (474 l.,
  28 assertions, rejeu réel + 3 familles de mutations).
- `AGENT.md` — doctrine D-18-14 (« archives = instantanés, `.planning/REQUIREMENTS.md` = seule
  source vivante »), table des signaux `[ledger-*]`.
- Parc de hooks : 28 → 29 entrées (`docs/HOOKS-CONTRAT-SORTIE.md` mis à jour).

## [v2.18.0] — 2026-08-17 (annexe notifications — D-33-H Q6, Pattern H)

**Minor** (nouvelle capacité publique : doctrine des jalons GSD vers l'app Claude).

- `references/mission-flow.md` : nouveau `Pattern H — Jalons GSD vers l'app Claude : relais
  SendMessage(main) (D-33-H)`. Documente le seul vecteur possible pour un manager de mission (fin
  de phase ET fin de milestone) : `PushNotification` n'existe pas en sous-agent (erreur littérale
  mesurée), le manager relaie via `SendMessage(main)` et c'est la session principale qui pousse.
  Contrat de la ligne préparée (`message` unique, < 200 caractères, sans markdown, pas de `title`,
  `disabledReason` ∈ `config_off`/`user_present`/`no_transport`, aucun accusé de réception),
  exclusion motivée de `gsd-ship`/`gsd-complete-milestone` comme porteurs, limite dégradée
  acceptable sans session principale pilote, distinction explicite avec le canal
  `notify.sh`/WTCH-03 (toggle `/vf-notify`, périmètre disjoint, module `conductor`).
- `agents/vf-dev-manager.md` : renvoi d'une clause vers `mission-flow.md` §Pattern H, ajouté à la
  dernière ligne physique existante de la bullet `Fin de milestone` — aucune ligne neuve, plafond
  ADR-029 (250 lignes) inchangé.

Ce volet est **strictement disjoint** du toggle `/vf-notify` (canal `notify.sh`/WTCH-03, périmètre
33-06, module `conductor`) : zéro code de production ici, doctrine markdown + triplet de version
par module uniquement.

## [v2.17.3] — 2026-08-17 (Phase 32, doctrine du verrou resynchronisée)

**Patch** (doctrine d'agent corrigée pour rester exacte, aucune nouvelle capacité).

- `vf-dev-manager.md` et `references/mission-flow.md` (le fichier réellement lu par le manager,
  pas `team-kernel.md`, BL-5) : le couple `acquired:false`/`recovered:true` décrit comme chemin
  nominal d'`acquire` sur un lock périmé — obsolète depuis les plans 32-01/32-02 — est remplacé
  par la doctrine réelle post-Phase 32 : `acquire` REFUSE (`reason: stale-requires-takeover`,
  champ `hint`) et nomme les verbes explicites `takeover --owner=<id> --step=<étape>` (reprise
  d'un lock périmé) et `reclaim --owner=<id>` (rattachement de session sur un lock encore vivant,
  cas `/clear`/reprise de session).
- `mission-flow.md` écrit désormais la convention `Fence: <generation>` elle-même (LOCK-05) — le
  trailer de commit qui trace sous quelle génération du lock un commit est né, et sa commande
  d'audit — puisque c'est le seul fichier que `vf-dev-manager` lit réellement pour cette doctrine
  (`team-kernel.md`, plan 32-04, en reste la source canonique).

## [v2.17.2] — 2026-08-16 (hotfix escalade des gates humains)

**Patch** (fiabilité des missions, aucune nouvelle capacité).

- `vf-dev-manager` : `SendMessage` ajouté au `tools:` — le manager dispatché en sous-agent a
  désormais un canal vivant vers la session principale.
- Repli D-09 réécrit en cascade « escalade vivante » : (1) `SendMessage(to: "main")` avec
  contexte/options/recommandation, nœud du DAG bloqué en attendant le relais ; (2) sinon
  `human_needed` et relance par la session principale. Un gate humain n'est plus jamais franchi
  par fallback ni ne gèle la mission entière (incident du 2026-08-15 : `AskUserQuestion` non
  fournie aux sous-agents backgroundés).

## [v2.17.1] — 2026-08-16 (Phase 30, solde de revue du plan 30-09)

**Patch** (correctif + durcissement, aucune nouvelle capacité).

### Corrigé
- **`check-hook-paths.sh`** — BOM UTF-8 en tête d'un `settings.json` (écrit par défaut par
  `Set-Content`/`Out-File` PowerShell et Notepad « Enregistrer en UTF-8 » sur Windows, la plateforme
  ciblée par cette phase) faisait échouer le parsing JSON (`json.loads` lève `Unexpected UTF-8 BOM`)
  et transformait un `settings.json` parfaitement valide en `PARSE_ERROR` à chaque `SessionStart`.
  Lecture désormais en `encoding='utf-8-sig'` (absorbe le BOM s'il existe, comportement identique en
  son absence). Cas de test T13 ajouté (discriminance prouvée par mutation :
  `utf-8-sig` → `utf-8` fait rougir le cas exactement sur cette régression).
- **`check-hook-paths.sh`** — `--path ""` (valeur vide explicite) passait la garde d'argument et
  faisait pointer les candidats de balayage vers la racine du filesystem au lieu d'échouer en 64 ;
  la valeur vide est désormais rejetée au même titre que l'absence de valeur.

### Durci
- Commentaire de portée du `try/except` du bloc Python de `check-hook-paths.sh` resserré : il ne
  couvre que l'ouverture + le parsing d'un fichier, jamais la boucle de constat qui suit (protégée
  seulement par des gardes `isinstance`).
- `test-check-hook-paths.sh` — T9 aligné sur la garde de portabilité déjà appliquée par T12 dans le
  même fichier (SKIP nommé si `python3` est indisponible, plutôt qu'un échec par absence de
  commande). T3 (« code 2 jamais émis ») étend son agrégation aux codes de retour de T6/T6H, omis
  jusqu'ici.
- `test-vf-portable.sh` — T12 (identité du bloc localisateur `vf-portable:locator`) couvre désormais
  4 consommateurs réels (ajout de `check-hook-paths.sh`, jusqu'ici absent du décompte en dur).

### Documentation
- `docs/ADR.md` §ADR-071 — addendum daté et attribué (approbation humaine du 2026-08-15) documentant
  la dérogation de `check-hook-paths.sh` à sa propre règle (`command` en nom nu littéral, paradoxe
  d'amorçage), jusqu'ici motivée dans le code et le contrat de sortie mais absente de l'ADR elle-même.
- `docs/HOOKS-CONTRAT-SORTIE.md` — en-tête et pied de document corrigés pour créditer la mise à jour
  de l'inventaire par le plan 30-09 (26e entrée), en plus du plan 30-04 d'origine.
- Deux `SUMMARY.md` manquants comblés (`30-02`, `30-07`) — reliquat de reprise du moteur (DAG `done`
  sans `SUMMARY.md`), contenu dérivé des commits réels de chaque plan.

## [v2.17.0] — 2026-08-16 (Phase 30 plan 30-09 — le filet de péremption des chemins de hook, addendum)

**Minor** (nouvelle capacité : un 5e signal SessionStart, pas un simple correctif). Addendum
approuvé le 2026-08-15, hors périmètre du cadrage d'origine de la Phase 30 : D-01 fait écrire, à
l'install, un chemin absolu d'interpréteur `bash` dans le `command` des 4 entrées `SessionStart`
existantes (décision **one-way**, assumée) — un angle mort silencieux que rien ne surveillait :
quand ce chemin devient périmé (interpréteur mis à jour, Git Bash réinstallé, machine changée), le
hook cesse simplement de tourner, sans erreur ni message.

### Ajouté
- **`check-hook-paths.sh`** — 5e signal `SessionStart` advisory (ADR-031) : relit les réglages
  réellement posés (`.claude/settings.json` et `.claude/settings.local.json`, scope projet et scope
  utilisateur), vérifie que chaque chemin absolu d'une entrée en forme exec existe et est
  exécutable, et le dit — brièvement (7 lignes maximum) sur constat, **strictement rien** (zéro
  octet stdout) sur le chemin nominal. Trois issues (silence, constat, « verdict non rendu » —
  jamais un faux PASS sur réglages illisibles), jamais le code 2.
- **Entrée de hook n°26**, `SessionStart` · `startup` : seule entrée du parc dont le `command` est
  un **nom nu littéral** (`bash`), jamais le jeton d'interpréteur substitué à l'install — paradoxe
  d'amorçage assumé (un filet qui dépendrait du chemin figé mourrait dans le cas qu'il détecte).
  **Dérogation à ADR-071 §Décision 2** (qui exige l'inverse, sans clause d'exception), **autorisée
  par l'approbation humaine de l'addendum du 2026-08-15 — pas par ADR-071 elle-même**, qui ne
  documente pas encore ce cas (reliquat : un amendement d'ADR-071, ou une ADR dédiée, est dû).
  Gardée à la machine par le cas T9 de `test-check-hook-paths.sh` (discriminance prouvée par
  mutation).
- **`docs/HOOKS-CONTRAT-SORTIE.md`** — inventaire durable porté à 26 entrées (5 dev-orchestrator,
  21 advisory au total), avec le paragraphe de dérogation de l'entrée n°26.
- **`plugin/dev-orchestrator/scripts/tests/test-check-hook-paths.sh`** — 61e suite du dépôt, 12 cas
  (silence, constat sur `command`/`args`, illisible bruyant, les deux fichiers de réglages projet
  lus indépendamment, absence totale de réglages, parité d'interface, garde anti-« réparation » de
  l'entrée n°26, identité du bloc localisateur, aller-retour dans `merge-hooks.sh`, accord
  doc/parc), 4 mutations tracées.

## [v2.16.0] — 2026-08-16 (Phase 30 tâche 07 — les 4 hooks SessionStart passent en forme exec, PORT-02)

**Minor** (changement de forme des hooks + contrat de sortie, pas un simple correctif). Les 4
entrées `SessionStart` du fragment (`check-dev-bootstrap.sh`, `discover-unintegrated-docs.sh`,
`check-doc-drift.sh`, `check-gsd-config.sh`) passent de la forme shell (`bash … || true`) à la
forme exec (`command` = jeton d'interpréteur résolu en chemin absolu à l'install, `args` = chemin
du script + `--hook` en élément séparé) — même gabarit que `software-architecture` (migré au plan
`30-01`). L'opérateur d'absorption shell disparaît **par construction** : les 4 scripts traduisent
désormais eux-mêmes leur silence interne (contrat posé au plan `30-04`, voir
`docs/HOOKS-CONTRAT-SORTIE.md`) — plus jamais un `|| true` aveugle.

### Ajouté
- **Forme exec** sur les 4 entrées `SessionStart`, classées explicitement advisory (ADR-031) dans
  la description du fragment, avec renvoi au document de contrat de sortie.
- **ADR-071** (`docs/ADR.md`) : la doctrine de la forme exec pour le périmètre dev — chemin absolu
  résolu et vérifié à l'install (conséquence assumée : `settings.json` devient spécifique à la
  machine), contrat de sortie normalisé dans chaque script sans lanceur intermédiaire.
- **Preuve d'install réelle** (`plugin/_internal/tests/test-vibeflow-update.sh`) : les 5 entrées du
  périmètre dev sont exec TELLES QU'INSTALLÉES dans un lab temporaire (command absolu, exécutable,
  aucun placeholder résiduel), et un lab qui portait l'ancienne forme shell converge sans doublon à
  l'update.

### Compatibilité
- Un lab qui ne relance pas l'engine garde ses hooks en forme shell et ses anciens scripts :
  comportement attendu, pas une régression — la migration n'a d'effet qu'au prochain
  install/update.

Référence : `.planning/phases/VFDO-30-portabilit-windows-ii/30-07-PLAN.md`, PORT-02.

## [v2.15.0] — 2026-08-15 (Phase 28 — le gate d'activation ferme #38 et se prouve chez l'utilisateur)

**Minor** (nouvelle capacité, pas un simple correctif) : `check-capability-activation.sh` sait
désormais dire quand une **précondition écrite dans le plugin n'est pas armée chez
l'utilisateur** — la faille de fond de la régression #38, où la précondition
`worktree.baseRef: "head"` était identifiée, écrite, arbitrée et posée... dans le settings local du
dépôt de développement, jamais distribuée aux 13 agents qui en dépendaient. La question qui
n'avait jamais été posée n'était pas « la précondition existe-t-elle ? » mais **« qui l'écrit chez
l'utilisateur ? »**.

### Ajouté
- **Règle 4** — un armement de la liste close (`isolation`, `vf-mcp-consumer`, `vf-mcp-tools`)
  sans précondition distribuée rend le gate ROUGE, en nommant l'artefact, l'armement et
  `fichier:ligne`. Chaque armement d'un artefact est évalué **indépendamment** des autres
  (correction ciblée post-revue, Phase 28 : la fermeture initiale était mono-slot et ne
  confrontait à `vf-requires` que le premier armement rencontré par fichier).
- **Règle 4bis** — symétrique de la règle 4 : un `vf-requires` porté par un artefact **sans**
  armement de la liste close est halluciné, et rend rouge à son tour.
- **Jointure statique par identifiant** — `vf-requires:` côté artefact, `# vf-provides:` côté
  script (posé sur `inject-mcp-tools.sh`, `# vf-provides: mcp-servers`). Le gate confronte les
  deux littéraux, il n'exécute **jamais** le script cité.
- **5 déclarations `vf-requires: mcp-servers`** — `agents/vf-coder.md`, `agents/vf-reviewer.md`
  (ce module), plus les 3 agents de `mobile-test-team` (`vf-test-runner`, `vf-test-orchestrator`,
  `vf-app-fixer`).
- **Quatre planchers anti-vert-à-vide** (univers d'armement vide, corpus de preuve vide, index de
  capabilities vide, fermeture de modules dérivée sans le gate) — un gate qui ne peut rien balayer
  refuse de rendre un verdict conforme.
- **Cinq bornes déclarées** dans l'en-tête du gate (`-h`/`--help`) : ce que la liste close couvre
  et ne couvre pas, sans jamais introduire de seuil de nombre de lignes (interdit explicitement par
  le cadrage de la phase).
- **Job CI `lab-frais-arme`** (*as-installed testing*) — le gate tourne désormais **là où l'install
  le pose** (`.claude/scripts/`, fermeture `dev-orchestrator`, 9 modules), sur un univers
  d'armement non vide (`vf-coder.md` + `vf-reviewer.md`), jamais seulement sur l'arbre source. Sans
  ce job, la Phase 28 aurait prouvé la règle sur des fixtures et jamais sur ce que l'utilisateur
  reçoit.

Référence : issue #38.

## [v2.14.0] — 2026-08-15 (bullet contractuelle « NE charge PAS » + édition-à-la-source)

**Minor** (nouvelle capacité, pas un simple correctif) : le gabarit de digest de mission porte
désormais une bullet contractuelle que **tout mandat futur** émettra — c'est une extension du
contrat de dispatch entre manager et worker, pas une correction de comportement existant.

### Ajouté
- `references/mission-contracts.md` — bullet `- NE charge PAS : <périmètres gelés des autres
  nœuds en vol, dérivés de `dag.sh status --frozen`>` ajoutée au gabarit `DIGEST`, plus une
  sous-section « Composition du négatif (bullet « NE charge PAS », G1) » qui documente la source
  des données, l'opération (soustraction) et les deux cas dégénérés. Composée par le manager, en
  doctrine — zéro ligne touchée dans `plugin/conductor/scripts/dag.sh` (D-03).
- `references/team-kernel.md` §Règles d'instanciation — règle d'édition-à-la-source (G5) : seuil
  chiffré (deux occurrences du même verdict sur le même objet), sources légitimes énumérées
  (jamais le worker), comportement en mission autonome (consigner, pas amender), citant ADR-031.
- `references/mission-flow.md` — 1 ligne de renvoi vers la règle d'édition-à-la-source (Pattern E
  §2), sans reformulation.

`agents/vf-dev-manager.md` reste à 250/250 (ADR-029, non touché).

## [v2.13.1] — 2026-08-10 (correctif #38 — `isolation: worktree` retiré du frontmatter)

**Retrait d'`isolation: worktree` du frontmatter de `vf-coder`.** Livrée en v2.49.0
(Phase 27), la ligne rendait le worker de dev inutilisable dès qu'un manager mandatait une branche autre
que la branche par défaut : le worktree du harness fork depuis la **branche par défaut**, jamais
depuis le HEAD courant — il atterrissait sur une branche technique **sans aucun fichier du
mandat**, se déclarait bloqué sans produire, et le manager se rabattait silencieusement sur un
agent générique dépourvu de sa doctrine et de ses allowlists.

La précondition qui corrige le fork — `worktree.baseRef: "head"` — vit dans le settings du poste
et **n'est posée nulle part par l'engine** : elle avait été posée dans le settings local du repo
de développement, et les agents ont été distribués sans elle. Même corrigée, elle ne suffirait
pas : rien ne ramène les commits du worker vers la branche de mission (`open-gsd/gsd-core#3302`).

L'isolation redevient ce que la doctrine du kernel dit déjà qu'elle est — une **décision de
dispatch du manager**, jamais une propriété du worker. Désormais machine-enforced :
`check-agents.sh` refuse `isolation:` dans un agent distribué.

Référence : issue #38.

## [v2.13.0] — 2026-08-10 (les managers reçoivent la partition en étages, vf-coder passe en worktree)

### Ajouté
- **Doctrine `stages`** (`mission-flow.md`, Phase 27) — usage du champ `stages` de `dag.sh ready`
  par les managers : garantie (aucun recouvrement de `scope[]` intra-étage), non-garantie (les
  écritures non déclarées restent hors du contrat), dépendance dure (node + gsd-tools), repli
  (`stages: null` → frontière plate).
- **`vf-coder` armé `isolation: worktree`** — exécution isolée par worktree (groupe A, Phase 27) ;
  `worktree.baseRef: "head"` posé en précondition de sûreté avant l'armement.

### Modifié
- **`mission-contracts.md`** — fermeture du vecteur RCE par confinement de chemin (variante
  `toplevel`), propagation du fix ADR-070 de `dag.sh`.

## [v2.12.0] — 2026-08-04 (une entrée de doc ne promet plus un geste inerte)

### Ajouté
- **`check-capability-activation.sh`** (GSDA-09) — nouveau gate : la documentation du module pouvait
  annoncer une capability que rien n'activait, et le routage suffisait à la réputer vivante. Le gate
  relie chaque entrée de doc à l'**activation** réelle de la capability qu'elle promet. Il est
  **câblé au job `gates` de la CI** dès sa livraison — une garde que la chaîne d'intégration ne lance
  jamais est une garde absente, et ce gate existe précisément pour fermer ce mode d'échec ; le
  laisser invoqué par sa seule suite l'aurait reproduit sur lui-même. Aucune surcharge d'environnement
  en CI : la cascade de résolution est exercée telle qu'elle tourne chez l'utilisateur, et un exit 2
  (« non vérifiable ») échoue le job au même titre qu'un exit 1 — un gate qui ne peut pas se
  prononcer n'est pas un gate vert. Suite dédiée `test-check-capability-activation.sh`,
  discriminance prouvée dans les deux sens.
- **`references/workstreams.md`** — la voix unique du module sur le compartiment de planning
  (GSDA-10) : ce que GSD appelle un workstream, ce que le lab en fait, et **4 limites datées**. La
  couverture amont y est re-dérivée sous un critère **nommé** et une commande rejouable, pas sur un
  chiffre recopié.

### Modifié
- **`build-gsd-capabilities-index.sh`** — l'index porte enfin les capabilities **sans étage**
  (`graphify`, `profile-pipeline`), qu'il omettait purement et simplement. Il cesse aussi de
  **deviner** ses toggles et de sortir de son ancre. La table reste générée depuis le moteur installé,
  jamais écrite à la main.
- **`check-dev-bootstrap.sh`** voit un `.planning/` partitionné (GSDA-13) et consomme la politique de
  nom de workstream **partagée** (`planning-core/scripts/workstream-policy.sh`) au lieu d'en porter
  une copie ; son en-tête est réaligné sur ce qu'il fait réellement.
- **`references/GSD-PIPELINE.md` §10** — portée réelle du canal `agent_skills` (slot `PLANNER`
  câblé : la doctrine du lab atteint enfin `gsd-planner`) et **refus motivé de `tdd_mode`**.
- **`references/intent-routing.md`** — les trois routes conditionnelles sont marquées comme telles,
  et la frontière `codebase/` ↔ `intel/` est écrite. La capability `intel` est activée : la promesse
  de `--query` que notre doc publiait devient tenue.
- **`agents/vf-coder.md`, `agents/vf-dev-manager.md`** — les deux agents du chemin de dev savent dire
  sur quel chantier ils travaillent (câblage `--ws`, GSDA-08).
- **`references/docs-flow.md`**, `AGENT.md` et les 4 agents du module : `effort:` par rôle
  (pilotage et jugement `high`, exécution `medium`).
- **`test-dev-orchestrator.sh`** — le gate d'exhaustivité T14 interroge désormais l'**activation**,
  pas seulement le routage (+ T34, T35).

### Corrigé

- **`check-dev-bootstrap.sh` cesse de réimprimer le frontmatter d'une cible hors du lab**
  (`T-24-14-C1`, 4ᵉ passage du motif dans ce dépôt). `[ -d ]` **suit le lien symbolique** : un
  `.planning/workstreams/<nom>` versionné en mode `120000` vers un répertoire hors du lab faisait lire
  le compartiment de la **cible** et réimprimer son frontmatter — « milestone *valeur de
  l'attaquant* » — sur le **stdout d'un hook `SessionStart`**, donc sans aucune action de la victime.
  La résolution passe par les primitives partagées de `planning-core` (`vf_ws_dir_resolve` /
  `vf_ws_file_in_ws`), qui **refusent de traverser** au lieu de tenter de décider si la cible est
  « dans le lab ».

  **Rôle injecteur** (gradation déjà déclarée par la politique) : repli sur la racine, **jamais
  muet** — un exit non nul dégraderait toutes les sessions, un silence masquerait le refus — et la
  cible n'est ni lue ni nommée. Le garde `ws_readable` s'applique à `ROADMAP.md` **et** à `STATE.md`,
  et c'est sur ce dernier qu'il compte le plus puisque c'est lui qui alimente la réimpression.

  **Le chemin nominal reste inchangé à l'octet près** : `WS_SCOPED` n'est armé que lorsque la lecture
  a quitté la racine pour un compartiment — hors compartiment, aucune indirection n'a été introduite,
  donc rien à contrôler et aucun verdict qui bouge. Fermeture prouvée **par mutation sur les quatre
  gates à la fois** (`plugin/planning-core/scripts/tests/test-workstream-symlink-escape.sh`).

## [v2.11.1] — 2026-08-04 (l'index des skills cesse de mentir sur sa propre provenance)

### Corrigé
- **`build-gsd-index.sh`** — la version du moteur affichée en en-tête de `gsd-skills-index.md`
  était un **littéral figé** (`@opengsd/gsd-core@1.9.0`). Le moteur est passé à 1.9.1 sans que
  l'index le sache : un fichier auto-généré, versionné, qui affirme une provenance fausse. Deux
  torts distincts — le numéro est faux, et le figer contredisait frontalement la doctrine que le
  script voisin `build-gsd-capabilities-index.sh` énonce dans son propre en-tête (« aucune
  version de moteur n'est figée dans la logique »).

  La version est désormais **lue** sur le moteur résolu, selon une règle unique : le moteur est le
  dossier parent de la source de workflows déjà résolue par la cascade dual-layout — donc la
  version décrit toujours l'arbre d'où sortent réellement les entrées de l'index, y compris quand
  `VF_GSD_WORKFLOWS_DIR` le déplace. Aucune deuxième cascade à maintenir.

  Trois conduites de bord, toutes tenues par des tests : VERSION absente ou illisible → l'en-tête
  **dit** « (version inconnue) » au lieu d'affirmer un numéro ; VERSION non maîtrisée (lecture
  bornée à 200 octets + classe de caractères restreinte, port du garde de `check-gsd-engine.sh`,
  T-19-01-04) → neutralisée, jamais évaluée ; disposition **legacy** → l'index nomme
  `get-shit-done-cc`, il ne maquille pas un moteur legacy en `@opengsd/gsd-core`.

### Ajouté
- **`test-dev-orchestrator.sh` T1e/T1f** — 4 cas sur la provenance de l'en-tête. T1e est
  DISCRIMINANT par construction (fixture `9.9.9-fixture` : aucun littéral plausible ne la
  contient). Preuve de discrimination faite : 4 KO avec la version figée, 165 OK / 0 KO après.

### Vérifié (rien à changer)
- **Couplage `@opengsd/gsd-core` 1.9.1** — le plafond `^1` de `ensure-deps.sh` couvre 1.9.1 ;
  `--claude`, `--global`, `--local` existent tous dans l'installeur 1.9.1 ; les commandes
  appelées (`loop render-hooks`, `state`, `state record-session`, `roadmap analyze`) sortent en 0.
  Les capabilities **déclarées** sont identiques entre 1.9.0 et 1.9.1 (index régénéré depuis le
  registre de chacun des deux tarballs : 12 points de hook, 35 étages, sortie identique) — le
  delta amont porte sur les runtimes non-Claude et un troisième registre de découvrabilité, pas
  sur le contrat consommé ici.

## [v2.11.0] — 2026-08-04 (couplage explicite au moteur GSD — capabilities, flags, voie unique, Phase 23)

Couplage explicite du module au moteur `@opengsd/gsd-core` : un gate qui vérifie que ce que le lab
déclare correspond à ce que le moteur installé sait faire, une table de capabilities générée depuis
le moteur plutôt que recopiée à la main, une doctrine de flags de cycle qui ferme par défaut plutôt
que d'ouvrir par omission, et une voie unique d'invocation des briques Plan/Exécution.

### Ajouté
- **`check-gsd-config.sh`** — gate d'alignement de configuration entre `.planning/config.json` du
  lab et les capabilities réellement exposées par le moteur `@opengsd/gsd-core` installé. Contrat
  d'exit `0` (aligné) / `3` (INDÉTERMINÉ, silence attendu sur un lab conforme) / `64` (usage), avec
  sa suite dédiée `test-check-gsd-config.sh`.
- **`build-gsd-capabilities-index.sh`** et sa sortie auto-générée
  `references/gsd-capabilities-index.md` — table de capabilities dérivée du moteur installé plutôt
  que recopiée à la main, fermant la classe de dérive « le lab affirme une capacité que le moteur
  n'a plus ».
- **Doctrine de flags de cycle** — `GSD-PIPELINE.md` §9, allowlist stricte des flags de cycle avec
  clause de fermeture par défaut (un flag absent des trois sources amont n'a aucune valeur, il n'est
  jamais lu `false` par confort).
- **Doctrine de voie unique (D-09/D-10)** — nouvelle sous-section « Voie unique d'invocation » dans
  `GSD-PIPELINE.md` §9 : les briques Plan/Exécution ne sont atteintes que par le skill amont, jamais
  par dispatch direct d'un agent nu ; la reprise après checkpoint reste un nouveau worker par la voie
  skill, sans exception.
- **Table des moments déclencheurs des briques dormantes** — les quatre briques D-22/D-23/D-24 et
  leurs déclencheurs, câblée au contrat de checkpoint.
- **Quatre champs optionnels du bloc typé** — `gate`, `reprise`, `verdicts`, `decompte`, relayés par
  `vf-coder` et `vf-dev-manager` sans jamais devenir une statistique auto-évaluée.
- **Blocs de test neufs de `test-dev-orchestrator.sh`** — **dix blocs principaux, `T24` à `T33`**,
  étendus par **huit sous-blocs nommés** (`T25 ATTEINTE`, `T25c`, `T26 F`, `T26 E'`, `T27b`, `T27c`,
  `T28-H/I/J/K`, `T28 ATTEINTE`). Numérotation volontairement non monotone dans le fichier (`T33`
  vit entre `T27c` et `T28`, réservé par 23-03, choix consigné au SUMMARY de 23-07).

### Modifié
- **Contrat de checkpoint** — mapping unique vers l'escalade, une seule voix pour ce que fait un
  checkpoint plutôt qu'une déclinaison par brique.
- **Budget de tours** — devenu partagé **par étape** plutôt que par brique individuelle.
- **`mission-flow.md`** — ligne du cycle canonique sur la brique de livraison, Pattern E budget
  partagé, section briques dormantes.
- **`docs/ADR.md` ADR-061** — étendue d'un troisième objet revu.
- **`.planning/config.json` du lab** — `ui_review` explicitement écrit `false` (ce dépôt est un
  plugin de distribution bash + markdown, sans aucune surface d'interface ; le toggle n'ayant de
  valeur nulle part, l'étage `ui-review` était accidentellement inactif faute de valeur — pas
  délibérément fermé ; l'écrire transforme l'omission en décision).

### Retiré
- **La voie dégradée de dispatch d'agent nu dans le worker** — deux entrées d'allowlist retirées :
  - `gsd-planner`/`gsd-executor` de l'allowlist `tools:` de `vf-coder` : dispatch direct des agents
    nus de cycle fermé (D-09/D-11/D-12) — la voie unique d'invocation des briques Plan/Exécution est
    désormais le skill, seul, avec ses dix étages de contrôle.
  - `gsd-planner` de l'allowlist `tools:` de `vf-dev-manager` : lecture littérale de D-09
    (interdiction sans qualificatif d'agent) + Finding 1 du RESEARCH — le manager ne code, ne teste
    ni n'audite jamais lui-même, et rien dans son prompt ne mobilisait cette entrée.

  Arbitrage tranché en tête du plan 23-05 : D-09 est formulée sans qualificatif d'agent, la doctrine
  du manager dit noir sur blanc qu'il ne code/teste/audite jamais lui-même. Retrait ponctuel et
  nommé, l'audit complet des 20+ entrées restant explicitement différé.

⚠️ **Écart ouvert, non couvert par ce retrait** : `gsd-debugger` reste dans l'allowlist `tools:` de
`vf-coder.md` et reste exigé par le gate `CODER_ALLOWED` (`T19`) — `D-22` (« aucun `gsd-debugger` en
allowlist, aucune exception ») n'est donc pas vraie en machine sur ce point. Arbitrage reporté à
Samuel, voir le SUMMARY 23-08.

Référence : `.planning/phases/VFDO-23-couplage-explicite-au-moteur-gsd-capabilities-flags-et-voie-/`.

## [v2.10.0] — 2026-07-31 (alignement gsd-core 1.9.0, Phase 21)

### Ajouté
- **`inject-mcp-tools.sh` découvre les serveurs MCP en UNION de deux scopes** : `./.mcp.json`
  (projet) **et** `~/.claude.json` clé top-level `mcpServers` (utilisateur/global, `--claude-json`
  ou `VF_CLAUDE_JSON`). Corrige le défaut actif ADR-051 sur tout poste sans `.mcp.json` — un
  serveur déclaré uniquement en scope global (ex. XcodeBuildMCP) était jusqu'ici invisible,
  `--verify` sortait en `3` INDÉTERMINÉ au lieu de signaler l'écart. Dégradation indépendante par
  source, précédence projet > global sur collision, `--strict` signale un nom de serveur cité mais
  inconnu de toutes les sources découvertes (WINDOWS #4 clos).
- **`vf-coder` et `vf-dev-manager` relaient verbatim le contrat `estimate:`/`actuals:` amont**
  (ADR-2629, #2632) : deux champs optionnels frères du bloc typé ADR-053, jamais une statistique
  agrégée du cru de l'agent, absents du rapport si absents en amont.
- **Purge de la dette de version 1.8.0 → 1.9.0** : `gsd-skills-index.md` régénéré,
  `mission-contracts.md`, `check-gsd-engine.sh`, `build-gsd-index.sh` citent désormais 1.9.0. Le
  piège de préservation (cas 8 de `test-check-gsd-engine.sh`, qui asserte la chaîne littérale de
  version dans l'en-tête) a été déplacé avec le texte qu'il vérifie, jamais neutralisé.
- **`team-kernel.md`** documente l'hypothèse datée du dispatch nommé (`hostIntegration.dispatch.namedDispatch`,
  amont 1.9.0) et le recoupement vérifié conforme avec `gsd-worktree-path-guard.js` (#1995, #2608).

Référence : `docs/ADR.md` ADR-061 (recouvrement lanes de revue amont vs étage 20-06), ADR-062
(hooks 1.9.0 non câblés), `.planning/phases/VFDO-21-alignement-du-moteur-gsd-sur-gsd-core-1-9-0/`.
## [v2.9.0] — 2026-07-31 (hygiène documentaire — doctrine de sortie et captation d'intention, Phase 22)

**La doctrine documentaire avait une entrée (`ingestion-flow.md`) mais pas de sortie. Elle en a
désormais une, symétrique, et les deux managers de mission savent quand la déclencher.**

### Ajouté
- **`references/docs-flow.md`** (111 lignes) — la doctrine de sortie documentaire, strictement
  symétrique d'`ingestion-flow.md` : table de discernement des **quatre familles** documentaires
  que GSD outille séparément (produit / code / savoir / entrée par renvoi), une section par
  famille traitée en propre, et un **renvoi** — jamais une copie — vers `ingestion-flow.md` pour
  la famille entrée (ADR-057).
- **Trois régimes de confirmation gradés par le risque réel** : `--verify-only` libre (read-only,
  ne rien écrire ne demande rien), génération sous confirmation (elle commite), et `--force`
  autorisé sur intention explicite mais borné par l'annonce en trois temps de ce qui sera écrasé
  — les trois notions tiennent sur une seule ligne rouge, jamais dispersées.
- **La captation d'intention distingue désormais auditer / générer / régénérer** en langage
  naturel, avec un protocole de désambiguïsation à quatre ancrages contextuels quand la
  formulation est creuse (`AGENT.md` + `references/intent-routing.md`), et le flag
  `--verify-only` — qui répondait déjà à une intention distincte — est exposé pour la première
  fois comme geste par défaut sur signal `[doc-drift]`.
- **Le nœud `docs` agrégé** posé en fin de mission par `vf-dev-manager` (et son homologue
  `vf-design-manager` côté `design-orchestrator`, par renvoi cross-module) sur quatre
  déclencheurs factuels nommés : surface publique touchée, signal `[doc-drift]` actif, nouveau
  module ou nouvelle capacité — jamais un nœud par commit.
- **Bloc T22/T23** de `test-dev-orchestrator.sh` — la doctrine et son routage machine sont
  gardés (T22), le câblage des deux managers est non-régressable, discriminant par mutation, avec
  `SKIP` si le module design est hors du périmètre scanné (T23). Aucune suite nouvelle : le
  compteur « N suites » des deux README racine reste à 44.

### Non modifié (volontaire)
- **`scripts/check-doc-drift.sh` n'a pas bougé** (D-13) : le script constate le **fait** (N
  commits de code sans commit de doc), la nouvelle doctrine porte le **jugement** sur ce qu'on en
  fait. Les deux responsabilités restent séparées (ADR-055 §3).

Référence : `.planning/phases/VFDO-22-hygi-ne-documentaire-doctrine-de-sortie-et-captation-d-inten/`.

## [v2.8.0] — 2026-07-31 (fluidité du flux de dev sans perte de qualité, Phase 20)

**Changement de contrat pour quiconque dispatche `vf-coder` : son cycle passe de 4 à 3 étapes,
il ne dispatche plus `vf-reviewer`.**

### Ajouté
- **Mode d'injection MCP nommé** dans `inject-mcp-tools.sh`, déclenché par la clé de frontmatter
  `vf-mcp-tools` (grammaire `<serveur>:<outil1>,<outil2>,…`) : injecte UNIQUEMENT les tokens
  nommés d'un serveur, jamais le joker `mcp__<serveur>__*` du mode existant — les deux modes
  coexistent par fichier (le nommé l'emporte, moindre privilège). `--verify` réutilise le même
  calcul et rend un 3e verdict INDÉTERMINÉ quand le serveur nommé n'est pas résolu.
- **`vf-reviewer` porte l'accès MCP nommé** (`XcodeBuildMCP:test_sim,build_sim,clean`) et son
  protocole de vérification outillée : nettoyage avant toute compilation de vérification,
  paramètres de projet explicites à chaque appel (le serveur maintient un état de session global
  partagé), honnêteté quand le serveur est absent. Coût assumé : ~90s et un slot de simulateur.
  Voir `docs/ADR.md` ADR-051 (révisée), qui documente ce mécanisme.
- **L'étage revue devient un nœud de plan de bataille de premier rang, posé systématiquement par
  le manager et dispatché en direct** (`mission-flow.md` §Pattern E, `docs/ADR.md` ADR-060) : la
  boucle de correction migre vers le manager (mandat ciblé) ; gradation sur 4 déclencheurs
  objectifs (jamais le volume) avec défaut sûr ; revue de jointure obligatoire déclenchée par la
  topologie du DAG ; garde-fou de comblement adossé au champ machine `review_regime` (`dag.sh
  reopen`). La règle `vf-dev-manager.md:108` (« Pas de double revue ») est réécrite en place, pas
  contournée par une exception.
- **`vf-coder` : cycle réduit à 3 étapes** (cadrage → plan → exécution), ne dispatche plus
  `vf-reviewer` et ne reçoit plus de verdict de revue en retour ; allowlist `tools:` inchangée
  caractère pour caractère.
- **`vf-dev-manager` lit `.planning/MISSION-INVARIANTS.md`** au même rang que l'état du projet, et
  porte le filet de repli sur `AskUserQuestion` absent au runtime en dispatch sous-agent (le
  besoin humain remonte dans le rapport typé, jamais auto-répondu en silence).

Référence : `docs/ADR.md` ADR-051 (révisée), ADR-060 (nouvelle),
`.planning/phases/VFDO-20-fluidit-du-flux-de-dev-sans-perte-de-qualit/`.

## [v2.7.1] — 2026-07-28 (isolation de branche des missions d'équipe, ADR-059)

**Une mission d'équipe ne commite plus jamais sur la branche par défaut.** Dès qu'un manager est
dispatché, il crée sa branche **avant son premier commit**, y tient tous ses commits, et termine par
une **PR laissée ouverte** — le merge appartient à l'utilisateur (ADR-031). Le travail
conversationnel direct (correctif, doc, cadrage mené dans le fil) reste hors de la règle.

**Origine** : constaté sur le dépôt VibeFlow le 2026-07-28 — la mission Phase 19 a produit **32
commits directement sur `main`**, poussés puis taggés. Aucun dégât, mais le recours en cas de mission
ratée était un `revert` en masse d'un historique déjà public. Sur une branche, le recours est de ne
pas merger. La PR fournit en prime le point de relecture groupée qu'un rapport de fin de mission — 
rédigé **par** l'agent qui a fait le travail, et lu trop tard — ne remplace pas.

**Cinq replis, pour qu'une mission n'échoue jamais faute d'appliquer la règle** : pas de dépôt git →
aucune branche, signalé ; pas de remote → branche sans PR ; `gh` absent → branche poussée et URL de
création de PR donnée ; **arbre sale au démarrage → halt condition**, jamais un `stash` décidé seul ;
`CLAUDE.md` du projet cible imposant un autre flux → le projet cible **prime**.

**Ne couvre pas** : l'isolation des vagues parallèles **à l'intérieur** d'une mission, qui partagent
le même arbre de travail — seul `isolation: worktree` le ferait. Décision distincte, laissée ouverte.

Fichiers : `references/mission-contracts.md` (§Isolation de branche — protocole, conventions de nom,
table des replis) · `agents/vf-dev-manager.md` §Garanties.

## [v2.7.0] — 2026-07-28 (migration du moteur GSD pilotée par /vf-update, Phase 19)

### Ajouté
- **`scripts/check-gsd-engine.sh`** (nouveau) : gate de constat à 3 états
  (absent/legacy/gsd-core), lecture seule, exits `0`/`2`/`3` — classement décidé exclusivement sur
  la présence des fichiers `VERSION` du poste, jamais sur leur numéro (le legacy `get-shit-done-cc`
  figé à `1.42.3` reste actionnable même face à un `@opengsd/gsd-core` `1.8.0`, malgré
  `1.8.0 < 1.42.3` en semver). Signal `[gsd-migrate]` pour l'état actionnable, `[gsd-leftover]`
  pour le cas dual gsd-core + reliquat legacy (rupture assumée de « exit 3 == silence »).
- **`scripts/tests/test-check-gsd-engine.sh`** (nouveau) : suite dédiée, 15 cas en boîte noire,
  verte macOS et Linux (`ubuntu:24.04`).
- **`ensure-deps.sh` : `detect_gsd()` cesse de skipper le legacy**. `detect_gsd_state()` rend un
  état à 3 valeurs ; un moteur legacy est désormais **signalé** (jamais migré sans autorisation) au
  lieu d'être silencieusement sauté. Nouveau chemin **`--migrate-engine`**
  (+ `VF_ENSURE_MIGRATE_ENGINE=1`) qui enchaîne, dans le même run, l'install `npx` existante
  (plafond `@opengsd/gsd-core@^1` intouché) puis `patch_gsd_executor_mcp()` — la ré-injection MCP
  ne peut donc plus être oubliée après une migration.
- **Message de nettoyage legacy corrigé** : l'état legacy est capturé **avant** toute install
  (l'installeur amont supprime lui-même son propre témoin `VERSION` à l'install réussie — le
  message survit désormais à cette suppression) ; les deux lignes `npm uninstall -g` ne sont
  proposées que si `npm ls -g` confirme réellement le paquet installé en global ; le retrait de
  l'arborescence vide laissée debout est ajouté à la proposition (toujours affiché, jamais exécuté
  — ADR-031).
- **`scripts/inject-mcp-tools.sh` : mode `--verify`** (nouveau) — relit le `tools:` final de la
  cible et le compare aux serveurs dérivés du `.mcp.json` du lab, exits `0`/`1`/`3` (jamais un faux
  vert si python3 est absent) ; dit fort un serveur manquant, ne répare jamais. Branché en
  best-effort dans `patch_gsd_executor_mcp()`, après l'injection, hors dry-run uniquement.

### Corrigé
- **`patch_gsd_executor_mcp()` : `--verify` portait sur une cible différente de l'injection.**
  L'appel d'injection (ligne ~394) passait `--force` (requis : `gsd-executor.md` ne porte pas le
  flag `vf-mcp-consumer`, fichier hors plugin) mais l'appel `--verify` (ligne ~409) en était
  dépourvu — `inject-mcp-tools.sh` écartait alors systématiquement la cible en mode fichier unique
  (`single and not force and not has_flag(text)`), rendant le verdict **toujours** `3`
  (INDÉTERMINÉ), jamais `0` (conforme) ni `1` (écart réel) : un garde-fou qui ne pouvait jamais
  rendre de verdict. `--force` ajouté sur l'appel `--verify`, même cible que l'injection.
- **Contrat de relais F13** : seul `rc=1` (écart réel, serveur manquant) est désormais relayé en
  `ERROR` sur stderr. `rc=3` (INDÉTERMINÉ — `.mcp.json` absent, aucun serveur déclaré, rien à
  comparer) n'est **plus** une alarme bruyante à chaque bootstrap ; il passe en `log` informatif.
  `rc=0` (conforme) ne logue plus rien. Preuve de létalité : suppression du bloc `--verify` →
  1 KO nouveau (`test-dev-orchestrator.sh` T2m) contre 0 KO avant, sur une mutation qui survivait
  jusqu'ici silencieusement (les cas T10/T11 de `test-inject-mcp-tools.sh` exerçaient
  `--force --verify` directement, une forme que la production n'émettait jamais).
- **`test-dev-orchestrator.sh` T2m (nouveau)** : exerce le chaînage réel de
  `patch_gsd_executor_mcp()` (jamais un appel manuel à `inject-mcp-tools.sh --force --verify`) —
  stub d'injection silencieusement no-op + vrai injecteur en `--verify`, pour produire un écart
  réel (`rc=1`) déterministe et portable (root Docker Linux contourne les permissions fichier,
  écarté comme moyen de test).
- **`test-dev-orchestrator.sh` T2n (nouveau)** : couvre l'autre moitié du contrat F13 — `rc=3`
  (rien à comparer) ne lève jamais d'alarme `[ensure-deps] ERROR:`, dans le même chaînage réel que
  T2m. Comblait une mutation survivante (`rc=3` re-alarmé, `log` → `err`) qui passait sur les trois
  suites du gate.

### Fait mesuré
- Audit externe du 2026-07-28 : sur un poste où le plugin VibeFlow était déjà à jour, le moteur GSD
  était resté sur `get-shit-done-cc` (paquet déprécié, figé à `1.42.3`) sans qu'aucun signal ne le
  dise — le chemin de mise à jour nominal (`/vf-update`) ne consultait jamais l'état du moteur.
- Vérification goal-backward Phase 19 (mandat n2-bis, 2026-07-28) : gap sur la 2e clause du
  critère de succès SC3 — voir « Corrigé » ci-dessus.

Référence : `docs/ADR.md` ADR-058, `.planning/phases/VFDO-19-migration-du-moteur-gsd-pilot-e-par-vf-update/`.

## [v2.6.0] — 2026-07-27 (signaux de démarrage du moteur de dev, Phase 17)

### Ajouté
- **Premier fragment `hooks/hooks.json` du module** : `SessionStart:startup`, 3 commandes
  tolérantes à l'échec (`|| true`) — `dev-orchestrator` était le seul module structurant sans
  hooks, `discover-unintegrated-docs.sh` (livré Phase 13) n'était donc jamais appelé
  automatiquement.
- **`scripts/check-dev-bootstrap.sh`** (nouveau) : continuum à 4 états mutuellement exclusifs
  (silence / `[onboard]` / `[bootstrap]` / `[gsd-engine]`), premier qui matche gagne — brownfield
  non initialisé, bootstrap incomplet (items `config`/`codebase`/`roadmap` restitués en ordre
  figé), et orientation moteur GSD lue depuis le frontmatter assaini de `.planning/STATE.md`
  (liste blanche stricte, soupape de sûreté D-04). Contrat de sortie 0/3/64, lecture seule.
- **`scripts/check-doc-drift.sh`** (nouveau) : dérive documentaire — commits de code depuis le
  dernier commit ayant touché `docs/**` ou un `README*` racine, seuil réglable `--threshold`
  (défaut 20). Premier script du module à shell-out vers git, durci systématiquement
  (`core.fsmonitor=`, `core.hooksPath=/dev/null`, `--no-optional-locks`, variables
  `GIT_CONFIG_NOSYSTEM`/`GIT_TERMINAL_PROMPT`/`GIT_OPTIONAL_LOCKS`).
- **`scripts/discover-unintegrated-docs.sh --hook`** (extension additive) : ligne agrégée
  `[docs-ingest] N documents…` au lieu de la liste — le contrat historique (`grain<TAB>chemin`,
  exits 0/3/64, sans `--hook`) reste strictement inchangé, prouvé non-régressif octet pour octet.
- **3 nouvelles suites de test** : `test-check-dev-bootstrap.sh` (23 assertions),
  `test-check-doc-drift.sh` (21 assertions, fixtures git réelles), extension de
  `test-discover-unintegrated-docs.sh` (16 cas historiques + 6 cas `--hook`, 22 au total).
- **`AGENT.md`** : section « Signaux de démarrage » (4 lignes : `[bootstrap]`, `[onboard]`,
  `[gsd-engine]`, `[doc-drift]` → geste proposé, confirmation ADR-031) — `[docs-ingest]` reste
  couvert par la table « Amont & cadrage » existante, pas de doctrine parallèle.
- **`test-dev-orchestrator.sh` : axes T20/T21**, fermant le gate ADR-044 (T20, `check-agents.sh
  --file` sur `AGENT.md`, triple assertion exit/compte-warnings/types) et les invariants SC5
  (T21, grep structurel sur les 2 nouveaux scripts — aucun `exit 1`, aucune écriture hors
  `/dev/null`/descripteur/variable `*TMP*`, tout `mktemp` apparié à un `trap ... EXIT`). Suite
  portée à **60 axes** (0 KO), ramassés par la découverte générique de `ci.yml:32` sans édition.
- Portabilité prouvée en conteneur `ubuntu:24.04` (bash 5.2, git 2.43, python3 3.12) avant push,
  en plus de macOS.

Référence : `docs/superpowers/specs/2026-07-27-signaux-demarrage-dev-design.md`.

## [v2.5.0] — 2026-07-27 (allowlists `Agent(...)` sur les 3 workers internes, Phase 16)

### Ajouté
- **Allowlists `Agent(...)` posées sur les 3 workers internes**, fermant le chemin indirect
  manager → worker → manager : `vf-coder` (**22 noms**), `vf-reviewer` (**1** — `gsd-code-reviewer`),
  `vf-auditer` (**1** — `gsd-security-auditor`). Aucun manager (`vf-dev-manager`,
  `vf-design-manager`) ne figure dans aucune des trois listes. Recensement obtenu par **deux
  dérivations indépendantes** réconciliées : la couche décisive est celle des agents dispatchés
  par les **skills** que ces workers invoquent — aucune skill ne déclarant `context:`, ses
  `Task(...)` internes s'exécutent sous l'allowlist de l'agent appelant.
- `references/mission-cross-team.md` : les passages qui décrivaient ces workers comme gardant un
  `Agent` non scopé sont corrigés pour refléter le cloisonnement désormais posé.
- `agents/vf-coder.md` : l'échappatoire « dispatche l'agent équivalent via Task » devient
  « parmi les agents listés dans ton champ `tools:` ; sinon remonte `blocked` » — sans cette
  précision, une allowlist fermée transformait silencieusement une permission documentée en refus
  muet.

### Tests
- Axes **T19 → T19f** : allowlist nom par nom (extraction bornée à l'intérieur d'`Agent(...)`),
  absence de manager, aucun `Agent` nu, parenthèses correctement refermées (comptage de
  profondeur), `general-purpose` nommément testé (cadrage non-interactif de `vf-coder`), garde
  anti-homonyme (un nom préfixe littéral d'un autre ne le valide jamais). Suite **50 → 51 axes**.

## [v2.4.0] — 2026-07-27 (étages croisés dev ↔ design, Phase 15)

### Ajouté
- **Étage design croisé** : `vf-dev-manager` peut désormais dispatcher `vf-crafter` (nœuds
  `craft:<écran>`) avant l'exécution d'une étape à dominante UI, et `vf-design-judge` (nœuds
  `critique:<écran>`) en parallèle de la revue code — sans jamais dispatcher
  `vf-design-manager` (cloisonnement manager→manager porté par le verrou de driver). Nouvelle
  référence `references/mission-cross-team.md` (doctrine des étages croisés) et « Pattern D »
  documenté dans `mission-flow.md`.
- `references/mission-contracts.md` : deux nouveaux champs de brief — `design: auto|force|off`
  (défaut `auto`) et `livrable: specs|specs+implementation` (défaut `specs`) — et digest de
  mission enrichi pour les mandats croisés.
- `skills/vf-auto/SKILL.md` : aiguillage corrigé — une mission entièrement design part vers
  `Task(vf-design-manager)`, toute mission mixte ou dev vers `Task(vf-dev-manager)` (corrige un
  chemin de dispatch mort : la description publiée de `vf-design-manager` annonçait déjà ce
  routage).
- Allowlist `Agent(...)` de `vf-dev-manager` portée à 18 noms (cloisonnement Pattern 12) ;
  descriptions de `vf-coder`/`vf-reviewer` élargies au dispatch par les deux managers.
- Suite de tests : T18/T18b (cloisonnement par allowlist `Agent(...)`, doctrine d'étage design,
  routage `vf-auto`).

## [v2.3.2] — 2026-07-27

### Corrigé
- `tests/test-dev-orchestrator.sh` T2b : stub CLI `claude` posé en tête de PATH pour les invocations dry-run — le test observait les commandes loguées mais dépendait de l'outillage réel de l'hôte : sur une machine sans `claude` (runner CI), `ensure_superpowers` basculait en « étape manuelle » sans loguer `--scope <scope>` et les 4 assertions échouaient à tort. Reproduit sous ubuntu:24.04.

## [v2.3.1] — 2026-07-26

### Sécurité
- Plafond semver sur l'install GSD : `@opengsd/gsd-core@^1` au lieu de `@latest` (arbitrage
  post-audit Phase 11) — fraîcheur conservée dans la majeure 1.x, mais un saut de majeure
  (breaking ou compromission d'un fork jeune) ne s'installe jamais sans décision humaine.

## [v2.3.0] — 2026-07-26

### Ajouté
- **Bascule `@opengsd/gsd-core`** (Phase 11, intégration migration GSD) : `ensure-deps.sh`
  installe désormais le paquet npm `@opengsd/gsd-core` (dual-layout — `gsd-core` prioritaire,
  `get-shit-done` legacy en repli, jamais de test PATH pour la détection — piège n°1
  neutralisé), garde Node ≥ 22 (`@opengsd/gsd-core` cible Node 22+, message d'erreur explicite
  sinon), nettoyage des artefacts legacy **affiché mais jamais exécuté** (ADR-031) quand
  `~/.claude/get-shit-done/` est détecté au prochain run.
- Migration des références internes `gsd-sdk` → `gsd-tools` (cascade de résolution documentée
  dans `references/mission-contracts.md`, jamais un chemin en dur).
- Routage `gsd-onboard` sur brownfield (FIRST-02) avec fallback si l'engine n'est pas encore
  posé.
- Canal 4 de la carte d'intention : `gsd-next`, `gsd-mempalace-*` explicitement **non routés**
  (documentés pour mémoire, pas d'invocation directe depuis l'agent).
- Index factuel `gsd-skills` régénéré (gsd-core 1.8.0).

**Note de transition (labs existants)** : un lab encore sur l'ancien layout `get-shit-done`
verra `ensure-deps.sh` **afficher** (jamais exécuter) 3 commandes de nettoyage manuel au
prochain run — aucune action automatique sur les artefacts legacy, confirmation humaine requise.

**Note de veille (décision D5, amendement recherche documentaire vague 11-02)** : à chaque bump
de `gsd-core`, re-différer l'ordre de la cascade de résolution `gsd-tools` documentée dans
`mission-contracts.md` contre `gsd-core/workflows/_runtime-launcher.snippet.sh` amont — le
mapping peut évoluer entre versions du paquet.

## [v2.2.1] — 2026-07-26

### Corrigé
- Échappatoire ADR-031 fermée sur l'ingestion (finding de l'audit BRDG-03) : `vf-dev-manager`
  porte désormais une ligne **nominative** dans ses exceptions d'autonomie — l'ingestion d'un
  cadrage (`gsd-ingest-docs` / `gsd-import`, doctrine `ingestion-flow.md`) remonte TOUJOURS à
  l'utilisateur, jamais déclenchée depuis une mission sans confirmation humaine explicite.
  La protection n'était jusqu'ici ancrée textuellement qu'à `vibeflow-dev`.

## [v2.2.0] — 2026-07-26

### Ajouté
- Câblage de l'ingestion (BRDG-01/BRDG-03) dans `vibeflow-dev` — doctrine
  `references/ingestion-flow.md` (découverte via `discover-unintegrated-docs.sh` livré par la
  phase 13/plan 13-01, construction du manifest, délégation `gsd-ingest-docs --mode merge` /
  `gsd-import --from`, garde-fous BLOCKER/ADR-031/mode merge/cap 50), next step proposé en fin de
  cadrage (spec/plan écrit(e) non encore dans la feuille de route), axes de test T16/T17.

## [v2.1.1] — 2026-07-26

### Corrigé
- Recette dev en lab sandbox : cascade `$S` — le lab courant prime sur le scope user (divergence de version silencieuse) et les deux énoncés sont alignés ; doctrine `human_needed` en autonome tranchée (geler le nœud porteur, jamais « continuer ») ; fallback documenté si `gsd-sdk` absent ; les 3 exceptions de routage écrites dans la carte ; `requires` += `conductor` (team-kernel).

## [v2.1.0] — 2026-07-25

### Ajouté
- Pipelining N/N+1 : modélisation fine du DAG (discuss/plan/execute par étape), cadrage+plan de l'étape suivante pendant l'exécution de la courante, règle du plan provisoire re-validé par le plan-checker, garde-fou coût (≥ 2 étapes, jamais en mode superviser). dag.sh/driver-lock.sh consommés depuis le team-kernel du conductor (fallback conservé).

## [v2.0.0] — 2026-07-25

**BREAKING — bascule vers le modèle agentique** (spec
`2026-07-25-suppression-facade-vf-design.md`, arbitrage direct après l'audit croisé vague 2 :
la façade de verbes doublait un catalogue gsd-* qui reste exposé en session — la concurrence
de routage qu'elle prétendait résoudre était celle qu'elle créait).

### Supprimé
- **Les 29 verbes-façades `/vf-*`** (tout `skills/` sauf `vf-auto`, et `vf-dev` réduit à
  l'incarnation de l'agent) : les briques gsd-* redeviennent l'interface directe du quotidien,
  leurs descriptions déclenchent nativement, sans couche de synonymes.
- **La rule de préséance** (`rules/vf-verb-precedence.md`) et les matrices de renvois négatifs
  croisés entre descriptions — n'ont plus d'objet sans la façade.
- **Le reframe** (`vocabulary-map.md` et le boilerplate « Ne nomme jamais GSD » ×30) : le
  vocabulaire GSD peut apparaître, la clarté prime sur la traduction.
- Les tests de collision/préséance/synchro de table (anciens T3-verbes, T12, T13) — remplacés
  par les tests du modèle agentique (voir README §Tests).

### Ajouté / Modifié
- **Carte d'intention unique** : `references/intent-routing.md` refondu de « table des 31
  verbes » en « carte intention → brique gsd / équipe » — seule source de routage, consommée
  on-demand par les 2 agents.
- **Manager agentique** (`vf-dev-manager`) : détection d'intention (brief en langage naturel
  brut mappé via la carte), **next steps** proposés depuis ROADMAP/STATE en fin d'étape et de
  mission, **hygiène documentaire** à critères explicites (fin d'étape, décision structurante,
  drift détecté — jamais au fil de l'eau), **digest de mission** ≤ 30 lignes par mandat
  (amortit les relectures intégrales de `.planning/` par étage).
- **`AGENT.md` (vibeflow-dev)** refondu : intention → brique gsd directe, raccourcis dominants
  + carte exhaustive on-demand, garde-fou first-use conservé (FIRST-01/02, BOOT-04).
- **ADR-045 côté mobile en 1 saut** : les workers cloisonnés remontent
  `doc-research-required` directement à l'orchestrateur qui porte le web — plus de relais en
  cascade.
- **Rapports allégés** : les workers rendent le bloc typé + le strict nécessaire, le détail va
  sur disque (`.planning/missions/`) — le manager pilote sur le bloc typé seul.
- `module.json` / README / tests réécrits pour le modèle agentique (2 skills survivants,
  équipe de mission, carte unique).

## [v1.8.2] — 2026-07-25

### Modifié
- Audit 2026-07-25 vague 1 : workers et juges en sonnet (doctrine model-profiles), cadrage non-interactif explicite de vf-coder (`--auto`, plus de checkpoint mort), dispatch parallèle de la frontière DAG et des juges (revue ∥ audit, fusion des findings, un seul reopen), fin de la double revue ; exception panel en mission documentée (vf-decide).

## [v1.8.1] — 2026-07-25 (soldes de l'étape 12)

### Corrigé
- **Frontière d'altitude (ADR-055)** portée par les descriptions : `vf-milestone`, `vf-phase`,
  `vf-backlog`, `vf-resume` et `vf-pause` opèrent sur le `.planning/` d'un **projet de code** —
  ils renvoient désormais vers `/vf-planning` pour l'altitude **lab** et les labs non-dev.
  `/vf-plan`, `/vf-init`, `/vf-progress`, `/vf-docs`, `/vf-cleanup` et `/vf-dev` le faisaient
  déjà ; les cinq manquants fermaient mal la frontière que l'ADR-055 venait de poser.
- **T5 et T11 bornés au module.** Les deux axes balayaient tout `skills/` et `agents/`, plats et
  partagés entre modules en lab installé : un fichier d'un module voisin pouvait faire rougir la
  suite du `dev-orchestrator`. T5 réutilise `owned_verb()` ; T11 est borné à l'agent, ses
  references et ses quatre agents d'équipe.
- **T11 dé-nommé et recentré sur la cause réelle** : il traque un renvoi vers `.planning/research/`
  ou `docs/_mission/` — dossiers du dépôt de développement, jamais installés, donc liens morts en
  lab — au lieu du nom d'un projet tiers.
- **Résidu de projet tiers** retiré de `references/autonomous-guardrails.md` (le dépôt est public).

## [v1.8.0] — 2026-07-25 (routage fin : 31 verbes, préséance, doctrine exhaustive)

Le module ne couvrait que 14 intentions sur les ~65 gestes de la chaîne interne : tout le reste
n'avait pas de porte d'entrée et se jouait au hasard du matching sémantique. Cette version pose
les **trois niveaux de routage** de la spec `2026-07-25-routage-fin-verbes-vf-design.md`.

### Ajouté

- **17 verbes** neufs (le module en compte **31**), chacun un délégateur mince vers sa cible :
  - *amont & cadrage* — `/vf-explore` (idée floue), `/vf-spike` (code jetable), `/vf-spec` (le QUOI) ;
  - *qualité & audits* — `/vf-testgen`, `/vf-gaps` (dette et recettes en souffrance), `/vf-secure`,
    `/vf-forensics` (post-mortem de cycle), `/vf-inbox` (issues et PR entrantes) ;
  - *cycle de vie projet* — `/vf-milestone`, `/vf-phase`, `/vf-undo`, `/vf-backlog`, `/vf-cleanup` ;
  - *contexte & session* — `/vf-resume`, `/vf-pause`, `/vf-docs`, `/vf-learn`.
- **`rules/vf-verb-precedence.md`** — rule **globale (Tier 1)**, 40 L : une intention de dev entre
  dans la chaîne **par un verbe**, jamais par un skill interne appelé en direct. Échappatoire
  cadrée + pièges connus. Volontairement **sans `paths:`** (voir *Prérequis* ci-dessous).
- **`references/intent-routing.md`** — doctrine de routage exhaustive (intention → verbe → cible),
  couvrant **100 %** des skills de l'index factuel, y compris les gestes d'outillage sans verbe
  dédié. Chargée **on-demand** : coût contexte nul le reste du temps.
- **Tests** : `T12` anti-collision (réciprocité stricte sur les groupes de collision, chasse gardée
  de `/vf-audit`, les deux modules lus), `T13` préséance (rule conforme, référencée, table de
  routage sans cible interne), `T14` exhaustivité (index entièrement routé + toute cible promise
  par la doctrine est bien citée par le verbe qui la porte).

### Modifié

- **Descriptions des 14 verbes existants** réécrites sur un gabarit unique : formulations FR
  réelles, contre-exemples nommant les voisins (`✘ … → /vf-…`), portée d'invocation. C'est la
  description qui départage deux gestes proches — elle est le code du routeur, pas de la doc.
- **`AGENT.md` refondu** : la table de routage associe une intention à un **verbe**, plus jamais à
  une cible interne (218 L, groupée par famille). L'idée floue part désormais vers `/vf-explore` et
  non plus vers la conception d'une solution. Renvois ajoutés vers la rule de préséance et vers
  `intent-routing.md`.
- **`vf-dev`** (point d'entrée générique) : sa mini-table ne connaissait que les 14 anciens verbes ;
  elle aiguille désormais par famille vers les 31.
- **`T3`** compte maintenant les **verbes** distincts de la table de routage (seuil inchangé, ≥ 11).
  Il comptait des cibles `gsd-*` — ce que le nouveau contrat interdit précisément dans la table.
- **Fixture `FIXTURE_TARGETS` (T4)** étendue à **toutes** les cibles portées par un verbe. Sans
  cela, chaque verbe ajouté sortait « orphelin » sur un poste sans chaîne interne installée : le
  test passait en local et échouait en CI.

### Prérequis

- **Claude Code ≥ v2.1.198** — c'est la version qui apporte le mécanisme natif `.claude/rules/`,
  sans lequel le niveau 2 (préséance) n'est pas opérant.
- Une rule **sans** frontmatter `paths:` est chargée **inconditionnellement au lancement**, à la
  même priorité que `CLAUDE.md` ; une rule **avec** `paths:` n'est chargée qu'à la lecture d'un
  fichier correspondant. `vf-verb-precedence.md` doit donc rester **sans `paths:`** : une intention
  n'a pas de chemin de fichier, elle est inscopable par construction. (`paths` est le seul champ
  documenté — source : documentation officielle Claude Code, `memory.md`.)

### Non compris

- `/vf-ingest` (intégration de specs et de plans existants) arrive à l'**étape suivante** : sa
  place est réservée dans la doctrine et dans la fixture de test, son verbe n'est pas encore écrit.
- Aucun bump de la version racine ni tag : la release est portée par la clôture du jalon.

## [v1.7.0] — 2026-07-22 (ADR-053 — volet swarm : lock de driver + DAG + rapports typés)

### Ajouté
- **Pattern A — Lock de driver unique** : `scripts/driver-lock.sh` (acquisition atomique par `mkdir`,
  heartbeat, release, **récupération de claim périmé** via TTL). Empêche deux missions de piloter la même
  étape en parallèle (protège les backups isolés ADR-048/049). `vf-dev-manager` l'acquiert avant tout
  dispatch, rafraîchit le heartbeat entre étapes, le relâche à la clôture. 26 tests (dont concurrence réelle).
- **Pattern B — DAG de tâches** : `scripts/dag.sh` (nœuds `ready`/`blocked`, frontière dispatchable,
  `reopen` = ré-entrée avec reset transitif des dépendants, remap `id::stage` sur collision, commande
  `tree` = rendu arbre du plan de bataille avec passe orpheline pour composants cycliques). Le plan de
  bataille du manager devient un graphe persistant. 29 tests.
- **Pattern C — Rapports de worker typés** : `vf-coder`/`vf-reviewer`/`vf-auditer` (+ `vf-test-orchestrator`
  du module mobile-test-team) terminent par `{statut, findings[{action: auto-fix|no-op|ask-user}],
  noeuds_debloques}` → contrôle de flux déterministe côté manager (raffine ADR-031).
- `references/mission-flow.md` : protocole complet A/B/C (source de vérité).
- **Résolution de scripts scope-robuste** : le manager résout `$S` (cascade `$HOME/.claude/scripts` →
  `./.claude/scripts` → plugin root) au lieu de présumer `./.claude` — le swarm fonctionne quel que soit
  le scope d'install du lab (user OU projet, ID4). Sans ça, un lab en scope user ne trouvait pas les scripts.

### Note
- Pas de RAII machine (un agent LLM peut mourir sans release) → la récupération de claim périmé
  (heartbeat + TTL) est **obligatoire**, pas optionnelle. Réalisé par fichiers d'état, sans bus temps réel.

## [v1.6.0] — 2026-07-19 (ADR-051)

Allowlist MCP des agents exécutants dérivée du lab — les sous-agents voient enfin les serveurs MCP
du projet (XcodeBuildMCP, mobile-mcp, DB métier…).

### Ajouté
- **`scripts/inject-mcp-tools.sh`** : injecteur idempotent. Lit les serveurs du `./.mcp.json` du lab
  et injecte `mcp__<serveur>__*` dans le `tools:` des agents flaggés `vf-mcp-consumer: true` (ou d'un
  fichier `--force`). Aucun nom de serveur ni d'agent en dur ; best-effort (python3/`.mcp.json`
  absents → no-op) ; `--dry-run`. Le glob `mcp__*` étant **refusé** en allowlist `tools:` (seul
  `disallowedTools` l'accepte), l'injection par-serveur est la seule voie générique.
- **`scripts/tests/test-inject-mcp-tools.sh`** : 10 cas (dossier, idempotence, `--force`, refus sans
  flag, no-op sans `.mcp.json`, hérite-tout, `--servers`, tri déterministe) — tous verts.
- **`agents/vf-coder.md`** : flag `vf-mcp-consumer: true` (exécutant : build/test).
- **`scripts/ensure-deps.sh`** : `patch_gsd_executor_mcp` — après l'install GSD, injecte les serveurs
  du lab dans `~/.claude/agents/gsd-executor.md` (`--force`, hors plugin). Re-jouable → auto-réparateur
  après une réinstall GSD.

### Note
- Le `tools:` d'un agent est lu au **démarrage de session** : **redémarrer Claude Code** après
  (ré)install pour que la nouvelle allowlist prenne effet.

## [v1.5.0] — 2026-07-09

Équipe manager de mission (pattern généralisé — spec 2026-07-09, ADR-046).

- **4 agents natifs** (`agents/`) : `vf-dev-manager` (sommet — planifie, décide via panels,
  distribue, contrôle de flux entre étages) + workers internes `vf-coder` (cycle d'étape),
  `vf-reviewer` (revue sans écriture), `vf-auditer` (audit sécu/dette sans écriture).
  Conformes ADR-044 ; workers `vf-internal: true` (Pattern 12).
- **Contrats de mission** (`references/mission-contracts.md`) : brief main→manager, rapport
  manager→main, signaux « mission », seuil `SEUIL_EQUIPE` — source unique (DRY).
- **Router** : détection de mission + proposition de l'équipe (heuristique 7, jamais d'office).
- **vf-auto** : aiguillage taille — court → boucle autonome inline, long → équipe.
- **Tests** : T8-T11 (conformité agents, contrats, routage, généricité).

## [v1.4.0] — 2026-07-08 (ADR-045)

### Ajouté
- **Recherche documentaire avant debug** (ADR-045), câblée dans trois briques :
  - `skills/vf-debug/SKILL.md` : **pré-étape obligatoire** avant la délégation à `gsd-debug` — si
    déclencheur (lib/framework/natif/version, ou fix déjà échoué), recherche context7 + issues
    GitHub d'abord, pistes priorisées et sourcées.
  - `AGENT.md` (`vibeflow-dev`) : la route « débugge » passe par le gate recherche-doc ; nouvelle
    heuristique de routage n°6 (le pilote a l'héritage web, il porte la recherche que les workers
    cloisonnés remontent via `doc-research-required`).
  - `references/autonomous-guardrails.md` : **6ᵉ garde-fou** « recherche doc avant debug empirique »
    + champ `maxResearchRoundsPerFlow` (défaut 2) au schéma `night-run.json` — la recherche précède
    les tentatives, ne consomme pas de slot `maxAttemptsPerFlow`, mais compte dans le budget global.
- Règle canonique référencée : `doc-research-before-debug` (module `software-architecture`).

## [v1.3.0] — 2026-07-08

### Ajouté
- **Routage des phases de design → `/vf-design`.** Nouvelle ligne dans la table de routage de
  `vibeflow-dev` (« design / UI / c'est moche / la DA / le style / refais l'écran / la typo /
  le spacing » → verbe `vf-design`, agent `vibeflow-design`) et dans le point d'entrée `vf-dev`.
  Un cycle de développement couvre désormais explicitement la phase de design sans quitter le
  vocabulaire VibeFlow.
- **Dépendance `design-orchestrator`** (`requires`) : le module design est **installé d'office**
  avec `dev-orchestrator`. Tout lab de développement dispose de `/vf-design` sans action
  supplémentaire (résolveur de deps transitif → `install --with-deps`).

## [v1.2.0] — 2026-07-07

### Ajouté
- **Verbe `/vf-decide`** — panel de décision pour trancher une zone grise technique (compare
  des options, produit un tableau comparatif sourcé + reco). Délègue au **mode advisor de
  `gsd-discuss-phase`** (qui orchestre le panel de recherche décisionnelle) — on route vers le
  skill canonique, jamais vers un agent en direct. Porte le total à **14 verbes `/vf-*`**. Ajouté
  à la table de routage de `vibeflow-dev` et à `vocabulary-map.md` (« advisor » → panel de décision).
- **Référence `references/autonomous-guardrails.md`** — doctrine des 5 garde-fous de boucle
  autonome (anti-thrash N=3, anti-régression revert, arrêt vert/plafond, séparation anti-triche,
  rapport de synthèse). Branchée sur `vf-auto` (section « Garde-fous (non supervisé) »). Extraite
  et généralisée depuis le track « équipe d'agents » (couche B).

### Note
- La séparation anti-triche s'appuie sur le **Pattern 12 — Cloisonnement par outils**
  (module `reference`).

## [v1.1.0] — 2026-06-04

### Ajouté
- **Verbe `/vf-map`** — cartographie d'un code existant (délègue à `gsd-map-codebase`),
  construit selon la discipline `writing-skills`. Complète `vf-init` (bootstrap + démarrage
  projet) pour couvrir explicitement le parcours « projet existant ». Porte le total à
  **13 verbes `/vf-*`**.
- README : section Usage enrichie — routage NL init/map, parcours types (premier contact,
  projet existant, tâche rapide, autonomie), verbe `vf-map`.

### Corrigé
- `test-dev-orchestrator.sh` portable : détecte la disposition source (`AGENT.md` + `references/`
  à la racine) vs lab installé (`agents/dev-orchestrator.md` + `agents/<mod>-references/`, D7).
  Le test shippé ne produit plus de faux échecs quand il est lancé depuis un lab.

## [v1.0.0] — 2026-06-04

### Module initial complet (5 plans, phase 01-dev-orchestrator)

**Squelette du module**
- Structure conforme aux modules vibeflow-os (`VERSION`, `CHANGELOG.md`, `README.md`, `references/`, `scripts/`)
- Type : agent + multi-skills + scripts (orchestrateur de développement)

**Index auto-généré (D4 — anti-hallucination)**
- Script `build-gsd-index.sh` qui génère `references/gsd-skills-index.md` à partir des skills GSD réellement installés (`~/.claude/skills/gsd-*`)
- Aucun nom de skill écrit en dur : extraction factuelle du frontmatter (`name` + `description`)
- Contrat de sortie `VF_INDEX_OUT` surchargeable (consommé par le hook post-install, D7)
- Idempotent : ré-exécution = régénération complète (IDX-02)

**Agent routeur (Plan 03)**
- `AGENT.md` (`vibeflow-dev`, ≤250L) : routage langage naturel → action, 14 cibles distinctes
- Doctrine pipeline déportée `references/GSD-PIPELINE.md` (chargée on-demand)
- Ne nomme jamais GSD/Superpowers ; reframe en vocabulaire VibeFlow

**Couche d'abstraction (Plan 04)**
- 12 verbes `/vf-*` thin delegators (construits via `writing-skills`)
- `references/vocabulary-map.md` (traduction GSD → VibeFlow)

**Bootstrap + intégration (Plan 02 & 05)**
- `ensure-deps.sh` : auto-install non-interactif idempotent de GSD + Superpowers, fallback manuel
- `vibeflow-update.sh` étendu : copie des references d'un module agent sous `.claude/agents/<mod>-references/` (D7) + hook post-install régénérant l'index (IDX-02)
- Suite `test-dev-orchestrator.sh` (4 axes VERIF-01 + densité `wc -l` VERIF-02)
