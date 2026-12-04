# Requirements: VibeFlow Dev Orchestrator (VFDO) — opencode-v1.0

**Defined:** 2026-12-03
**Core value (jalon):** VibeFlow s'installe sur OpenCode 2 en une commande, avec la même discipline que sur Claude
Code (gouvernance, équipe d'agents, gates, planning). Le modèle et le fournisseur se choisissent librement, Venice
par défaut, et aucune clé ne passe par le dépôt.

## Milestone opencode-v1.0 — « VibeFlow édition OpenCode : gouvernance souveraine, multi-fournisseurs » (inscrit 2026-12-03)

> Compartiment `opencode`. Autonomie déléguée par Willy (arbitrage Willy, `/vf-auto` session principale,
> 2026-12-03). Source unique du cadrage : `DECISIONS.md` (décisions OC-D-01 à OC-D-14, matrice, profils, mesures
> R1-R22). Chaque exigence se rattache à au moins une décision OC-D et n'en pose aucune nouvelle. Préfixe `OCED`
> vérifié libre le 2026-12-03 : `grep -rn 'OCED-[0-9]' .planning plugin docs` rend 0 ligne.
> « Prouvé » veut dire : une suite de test exécutable en CI Linux, plus une mutation qui rend la preuve rouge.

### Générateur d'artefacts OpenCode (Phase 90)

- [x] **OCED-01**: Un module autonome `plugin/opencode/` existe et suit les conventions du dépôt (`VERSION`,
  `module.json`, `CHANGELOG.md`, `README.md`). Tout ce que l'installation par `::path:plugin/opencode` doit livrer
  y vit, puisque ce canal ne livre que le sous-dossier. Les gates du dépôt qui énumèrent les modules l'acceptent
  sans exception ad hoc (OC-D-03).
- [x] **OCED-02**: Un convertisseur Node, sur le modèle de `plugin/_internal/runtime-adapter/agent-to-codex.mjs`,
  génère sous `plugin/opencode/` les 12 agents, les 17 skills et les commandes `/vf-*` du preset `dev-audite`.
  Il ne génère rien hors périmètre (cockpit, bundles métier, statusline). La sortie est déterministe : deux
  exécutions donnent des fichiers identiques octet pour octet. L'ID de chaque skill est le nom de son dossier : tout
  dossier dont le nom diffère du `name` source est renommé à la génération (au minimum `planning-core` →
  `vf-planning` et `installer` → `vibeflow-install`), sans collision entre IDs générés (OC-D-06, OC-D-11).
- [x] **OCED-03**: Le frontmatter généré est en V2 natif. L'agent primaire porte `mode: primary`. Chaque agent
  `vf-internal: true` porte `mode: subagent` et `hidden: true`. Chaque agent a un `steps` borné. Aucun agent
  généré ne porte de `model` en dur : le choix du modèle appartient au profil (OC-D-06, OC-D-08, OC-D-04).
- [x] **OCED-04**: Les `permissions` de chaque agent généré sont ordonnées (la dernière règle gagne) et dérivées
  de ses `tools`, `disallowedTools` et `Agent(...)` d'origine. On trouve `subagent * deny` puis des `allow` ciblés
  pour les agents qui dispatchent, `subagent * deny` sans exception sur les feuilles, et `edit deny` sur les juges,
  suivi d'un seul `edit allow` sur leur dossier `.claude/agent-memory/<id>/`. Un test évalue l'effet final des
  règles pour chaque agent et le compare aux outils source (OC-D-06, OC-D-04, OC-D-12).
- [x] **OCED-05**: Le corps des agents, skills et commandes est réécrit : `.claude/` devient `.opencode/` (sauf
  `.claude/agent-memory/`, conservé), AskUserQuestion devient `question`, Task/Agent devient `subagent`,
  SendMessage devient « finir son tour », et `CLAUDE_PLUGIN_ROOT` devient l'emplacement du plugin. Un comptage
  sur la sortie rend 0 occurrence propre à Claude Code hors d'une liste d'exceptions déclarée et justifiée ligne
  à ligne (OC-D-06, OC-D-12).
- [x] **OCED-06**: Un agent primaire `vibeflow` compose les rôles de `vibeflow-head` et `vf-dev-manager`. Il tient
  en 300 lignes au plus (ADR-029) et ne peut dispatcher que `vf-coder`, `vf-reviewer`, `vf-auditer` et les autres
  sous-agents explicitement autorisés. Un test calcule le graphe de dispatch depuis les permissions générées et
  exige une profondeur maximale de 2 pour tous les agents, chaîne design (`vibeflow-design` → `vf-design-manager`
  → `vf-crafter` / `vf-design-judge`) comprise. La forme aplatie de cette chaîne est tranchée au cadrage de la
  Phase 90 (OC-D-04).
- [x] **OCED-07**: Le corps de chaque sous-agent généré se termine par le contrat de fin : rapport typé en
  **texte final**, aucun appel d'outil après le bloc typé, escalade par un rapport `blocked` en fin de tour. Un
  test vérifie sa présence sur chaque sous-agent et sa position finale (OC-D-04).
- [x] **OCED-08**: Les artefacts générés sont committés. Un gate de dérive régénère dans un dossier temporaire,
  compare au contenu committé, puis sort en erreur en nommant chaque fichier divergent. Il est vert sur l'état
  committé, et rouge sur une retouche à la main comme sur une source modifiée sans régénération (OC-D-03).
- [x] **OCED-09**: `check-artifact-fidelity.sh` accepte une cible `opencode` en plus de `codex` et `kimi`. Il
  vérifie la fidélité des descriptions des agents et skills générés à leur source et rougit sur une description
  altérée. Ses cas existants sont inchangés et restent verts (OC-D-06).
- [x] **OCED-10**: Le convertisseur a ses suites `node --test` et le gate de dérive sa suite bash. Toutes tournent
  en CI Linux, sans dépendance GNU/BSD, et chaque garde est prouvée par une mutation rouge. Les sources Claude du
  périmètre sont lues, jamais écrites (empreinte avant/après identique), et les suites existantes de l'édition
  Claude restent vertes (OC-D-03, OC-D-06).

### Plugin V2 — pont de hooks et session racine (Phase 91)

- [x] **OCED-11**: Un plugin V2 (`setup()`, API `@opencode/plugin`) livré dans `plugin/opencode/` enregistre au
  chargement les agents, skills et commandes générés, par les transforms de la V2 ou par lecture des fichiers du
  module. Il ne modifie pas le relais gsd-core, qui reste seul en charge des hooks gsd. Avec un faux `ctx`, un test
  vérifie que tout ce qui a été généré est enregistré, et rien d'autre (OC-D-03, OC-D-05).
- [x] **OCED-12**: Le plugin refuse explicitement OpenCode V1 et toute version inférieure à 2.4. Il n'exporte
  pas de point d'entrée V1, et sous une version trop ancienne il ne s'enregistre pas et émet un message qui
  nomme la version trouvée et la commande de migration. Ces deux cas sont prouvés avec un faux `ctx`
  (OC-D-01).
- [x] **OCED-13**: `tool.hook("execute.before")` pilote les 5 gardes PreToolUse de l'édition Claude :
  `guard-driver-lock.sh`, `guard-agent-write.sh`, `guard-file-size.sh`, `guard-read-registres.sh` et
  `guard-bash-registres.sh`. Il leur passe un payload de forme Claude (`tool_name`, `tool_input`, `session_id` =
  session racine, `agent_type`). Un `permissionDecision: deny` ou un `exit 2` devient un `throw` qui porte le
  message de la garde. Il y a un test par garde, dans le sens refusé comme dans le sens autorisé (OC-D-05).
- [x] **OCED-14**: Le pont refuse par défaut. Un délai dépassé, un interpréteur absent, un script absent, une
  sortie illisible ou une erreur interne du pont donnent chacun un `throw` avec un message de réparation, jamais
  une autorisation. Il y a un test et une mutation rouge par cas (OC-D-05).
- [x] **OCED-15**: Le plugin publie un index de sessions (`VF_SESSIONS_DIR`, correspondance session → **session racine**
  obtenue en remontant `parentID`) et pose `VF_OPENCODE_ROOT`, `VF_PLUGIN_ROOT`, `VF_RUNTIME=opencode` dans les shells.
  `driver-lock.sh` résout la racine dans l'ordre `VF_SESSION_ID`, puis `OPENCODE_SESSION_ID` via l'index, puis
  `CLAUDE_CODE_SESSION_ID` ; la garde reçoit la racine par le payload. Une session enfant de la même racine est
  reconnue comme le même driver, une autre racine est refusée, un id introuvable est refusé. Les suites Claude
  existantes restent inchangées et vertes (OC-D-05, OC-D-16 ; amendé après plan-91, P91-D-06).
- [x] **OCED-16**: `session.hook("context")` lance un exécuteur agrégé qui joue en CLI les hooks SessionStart
  advisory du périmètre. Leur sortie est mise en cache et injectée une fois par session. Un hook en échec ou qui
  dépasse son délai est signalé dans le contexte sans bloquer la session. Un test vérifie l'injection, le cache et
  le signalement (OC-D-05).
- [x] **OCED-17**: Le hook `context` injecte les 200 premières lignes de `.claude/agent-memory/<id>/MEMORY.md`
  selon l'agent de la requête. Au-delà, la perte est déclarée (D-37-2) et signalée dans le contexte injecté. Le
  chemin reste celui que lit `check-method-budget.sh`, dont la suite reste verte (OC-D-12).
- [x] **OCED-18**: La fin de tour passe par `experimental.idle` : les gardes de fin (`guard-fin-de-geste.sh`,
  `guard-planning-updated.sh`) y sont jouées ; sur une violation, une seule relance par message synthétique dans la
  même exécution (mesuré), compteur par session, jamais de seconde relance. La dégradation (pas de blocage de fin de
  tour) est déclarée dans le message et dans le README du module (OC-D-05 ; amendé après plan-91).
- [x] **OCED-19**: Les suites `node --test` du plugin tournent avec un faux `ctx`, sans OpenCode installé, et
  couvrent chaque hook, chaque chemin de refus, la remontée à la session racine et la relance bornée. Elles
  tournent en CI Linux, et chaque garde est prouvée par une mutation rouge (OC-D-05).

### Installation, providers et profils de modèles (Phase 92)

- [x] **OCED-20**: Le canal d'installation est une commande unique : `opencode plugin add
  'github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode'`. La doc nomme la forme `semver:^2`
  à utiliser après le premier tag, ainsi que le retrait (`opencode plugin remove` plus `--uninstall` de
  gsd-core). Aucune publication npm (OC-D-02).
- [x] **OCED-21**: Un script d'amorce facultatif, `plugin/opencode/install.sh`, détecte OpenCode. S'il est absent
  ou en V1, il installe la V2 (`curl -fsSL https://opencode.ai/v2/install | bash` ou `brew`) après confirmation,
  puis fait le `plugin add`. Le script est idempotent et a un mode `--dry-run` qui affiche les commandes sans les
  exécuter. Il est prouvé avec des bouchons en CI (OC-D-02, OC-D-01).
- [x] **OCED-22**: Sous OpenCode, `/vf-init` propose `npx -y @opengsd/gsd-core@^1 --opencode --global` et ne
  l'exécute qu'après confirmation. Il pose aussi `experimental.subagent_depth: 2` dans la configuration choisie.
  `ensure-deps.sh` et `gsd-run.sh` sont paramétrés par le runtime détecté : `opencode` donne `--opencode`, et
  Claude Code reste `--claude` par défaut, avec ses suites existantes vertes (OC-D-02, OC-D-04).
- [x] **OCED-23**: Trois profils de modèles, `venice` (défaut), `openrouter` et `direct`, sont livrés comme données
  dans le module. Leur contenu est celui de la table `DECISIONS.md` §5, repli de chaque ligne compris. Un test
  vérifie que le défaut de l'orchestrateur est `venice/glm-5-3-flash-uncensored`, avec un repli en une ligne vers
  `venice/z-ai-glm-5-3`. Il vérifie aussi qu'aucun rôle de juge ne reçoit un id non censuré et qu'aucun modèle
  exclu (`venice-uncensored-1-2`, `llama-3.3-70b`, `abliteration-abliterated-model-large-v2`) ni retiré n'apparaît
  (OC-D-07).
- [x] **OCED-24**: `/vf-models <venice|openrouter|direct>` écrit le profil dans l'`opencode.json(c)` choisi (global
  ou projet). Il ne touche que les clés `agents.<id>.model` d'agents connus et `agents.title.model` (forme V2 du `small_model`, P92-D-10bis) — `providers.*` seulement sur l'option explicite `--with-providers`, `experimental.subagent_depth` par la sous-commande `depth` —, et un diff avant/après le prouve, y
  compris sur un `.jsonc` commenté. Le changement du modèle d'un rôle se fait en une ligne, documentée. La commande
  est idempotente et n'écrit jamais de clé API (OC-D-08).
- [x] **OCED-25**: Un gate anti-clé refuse tout motif de clé API dans `plugin/opencode/` et dans toute
  configuration générée par le module (Venice, OpenRouter, Zhipu, DeepSeek, Moonshot, motifs génériques).
  Seules sont admises les références `{env:VENICE_API_KEY}`, `{env:OPENROUTER_API_KEY}`, `{env:ZHIPU_API_KEY}`,
  `{env:DEEPSEEK_API_KEY}` et `{env:MOONSHOT_API_KEY}`, ou `/connect`. Il est prouvé par une mutation rouge
  pour chaque fournisseur (OC-D-09).
- [x] **OCED-26**: Une sonde `vf-model-probe` rejoue la recette R12 pour chaque modèle × rôle d'un profil : au
  moins 20 boucles `read`/`edit`/`write`/`bash`/`subagent` sur au moins 2 tours. Elle compte les 5 compteurs de
  `MODELES-PAR-ROLE.md` §5.4 et rend « garder » ou « basculer sur le repli ». Sans clé, elle joue sur un modèle
  gratuit (OpenCode Zen ou local), nomme la clé manquante et ne rend aucun vert pour le modèle non mesuré
  (OC-D-10).
- [x] **OCED-27**: La doc d'installation existe en français et en anglais. Elle met OpenCode V2 en tête
  (`curl -fsSL https://opencode.ai/v2/install | bash` ou `brew install opencode`) et décrit le canal, l'amorce, le
  premier `/vf-init`, les profils et `/vf-models`, ainsi que les clés passées par `/connect` ou `{env:…}`. Elle
  déclare les limites de l'édition : profondeur 2, pas de blocage en fin de tour, mémoire d'agent bornée à 200
  lignes, pas de statusline, V1 refusée, cohabitation avec `.claude/` (OC-D-01, OC-D-02, OC-D-09).
- [x] **OCED-28**: Un job CI de l'édition joue sur Linux le gate de dérive, les suites `node --test` du
  convertisseur et du plugin, le gate anti-clé et les tests de profils. Il est vert sur la PR. Le commit qui
  touche `.github/workflows/ci.yml` porte un trailer `Gate-Touche:` (OC-D-03, OC-D-09).

### Recette réelle sur OpenCode (Phase 93)

- [x] **OCED-29**: OpenCode V2 (≥ 2.4) est installé sur le poste par un canal V2 documenté. La commande
  d'installation et la sortie de `opencode --version` sont consignées (R1) (OC-D-01).
- [x] **OCED-30**: Sur un lab de test, VibeFlow est installé par le canal de OCED-20 et gsd-core par `/vf-init`
  (`--opencode`, R15). Les agents, skills et commandes `/vf-*` y sont visibles, et la liste observée est consignée
  (OC-D-02).
- [x] **OCED-31**: Les mesures prioritaires R2 (profondeur réelle), R6 (hooks dans les sessions enfants), R7
  (blocage par `throw`), R15 (gsd-core sous V2) et R16 (dispatch d'un agent nommé) sont jouées. Chacune est
  consignée avec sa commande et sa sortie brute. Un rouge déclenche le repli déclaré (profondeur 1 et briques
  gsd en skill pour R2, OC-D-04) ou un correctif dans la phase qui le doit (OC-D-04, OC-D-05).
- [x] **OCED-32**: Les autres mesures (R1, R3 à R5, R8 à R14, R17 à R22) sont jouées. Celles qui ne peuvent pas
  l'être sont déclarées non mesurables avec leur raison exacte, et aucune n'est omise (OC-D-10).
- [ ] **OCED-33**: Une mission est jouée de bout en bout sur le lab de test : `/vf-init`, cadrage, plan, exécution
  par `vf-coder`, jugement par `vf-reviewer` et `vf-auditer`, puis gates verts. Elle passe par l'agent primaire
  `vibeflow` et sa transcription est consignée (OC-D-04, OC-D-11).
- [x] **OCED-34**: `vf-model-probe` est joué sur le profil par défaut. S'il n'y a ni clé Venice ni clé OpenRouter
  dans l'environnement, le rapport nomme exactement les variables absentes et les mesures bloquées (au moins
  R11, R12, R13, R19 et R20), et la sonde joue sur un modèle gratuit. Aucun défaut n'est figé sans mesure
  (OC-D-07, OC-D-10).
- [x] **OCED-35**: Un rapport de recette dans le dossier de la Phase 93 donne un verdict par mesure R1-R22 :
  mesurée, repli ou non mesurable. Il porte les commandes et les sorties. Chaque correctif rebouclé vers 90, 91 ou
  92 est tracé à son exigence OCED, avec ses suites rejouées après correction (OC-D-10, OC-D-13).
- [x] **OCED-36**: Le jalon est livré sur la branche `feat/opencode-edition`, par une PR ouverte avec une CI
  verte : ni merge, ni tag, ni release. La release (une minor) est laissée à la décision de Willy (OC-D-13).

## Hors périmètre (opencode-v1.0)

| Élément | Motif |
|---------|-------|
| Support OpenCode V1 (double export `server()`/`setup()`) | OC-D-01 : `plugin add` V2 seulement, gsd-core lâche la V1 au 2026-12-31 ; réouverture si un utilisateur V1 bloqué apparaît |
| Cockpit (mod d'interface Claude Code), bundles métier, statusline | OC-D-11 |
| Publication npm du plugin | OC-D-02 : pas au premier jet |
| Blocage d'une fin de tour (Stop bloquant), équivalent de TaskStop | IMP dans la matrice : relance bornée à 1 et `steps` par agent à la place |
| Mémoire d'agent au-delà de 200 lignes | OC-D-12 : perte déclarée (D-37-2) |
| Re-ciblage d'`infrastructure-audit` sur le runtime OpenCode, `claude -p` de `skill-creator` | partiels dans `VIBEFLOW-DEPENDANCES.md` §1, non requis par le brief ; à reprendre après la recette |
| Merge, tag, release | OC-D-13 |

## Traceability

| Requirement | Phase | Décision | Status |
|-------------|-------|----------|--------|
| OCED-01 | Phase 90 | OC-D-03 | Complete |
| OCED-02 | Phase 90 | OC-D-06, OC-D-11 | Complete |
| OCED-03 | Phase 90 | OC-D-06, OC-D-08, OC-D-04 | Complete |
| OCED-04 | Phase 90 | OC-D-06, OC-D-04, OC-D-12 | Complete |
| OCED-05 | Phase 90 | OC-D-06, OC-D-12 | Complete |
| OCED-06 | Phase 90 | OC-D-04 | Complete |
| OCED-07 | Phase 90 | OC-D-04 | Complete |
| OCED-08 | Phase 90 | OC-D-03 | Complete |
| OCED-09 | Phase 90 | OC-D-06 | Complete |
| OCED-10 | Phase 90 | OC-D-03, OC-D-06 | Complete |
| OCED-11 | Phase 91 | OC-D-03, OC-D-05 | Complete |
| OCED-12 | Phase 91 | OC-D-01 | Complete |
| OCED-13 | Phase 91 | OC-D-05 | Complete |
| OCED-14 | Phase 91 | OC-D-05 | Complete |
| OCED-15 | Phase 91 | OC-D-05 | Complete |
| OCED-16 | Phase 91 | OC-D-05 | Complete |
| OCED-17 | Phase 91 | OC-D-12 | Complete |
| OCED-18 | Phase 91 | OC-D-05 | Complete |
| OCED-19 | Phase 91 | OC-D-05 | Complete |
| OCED-20 | Phase 92 | OC-D-02 | Complete |
| OCED-21 | Phase 92 | OC-D-02, OC-D-01 | Complete |
| OCED-22 | Phase 92 | OC-D-02, OC-D-04 | Complete |
| OCED-23 | Phase 92 | OC-D-07 | Complete |
| OCED-24 | Phase 92 | OC-D-08 | Complete |
| OCED-25 | Phase 92 | OC-D-09 | Complete |
| OCED-26 | Phase 92 | OC-D-10 | Complete |
| OCED-27 | Phase 92 | OC-D-01, OC-D-02, OC-D-09 | Complete |
| OCED-28 | Phase 92 | OC-D-03, OC-D-09 | Complete |
| OCED-29 | Phase 93 | OC-D-01 | Complete |
| OCED-30 | Phase 93 | OC-D-02 | Complete |
| OCED-31 | Phase 93 | OC-D-04, OC-D-05 | Complete |
| OCED-32 | Phase 93 | OC-D-10 | Complete |
| OCED-33 | Phase 93 | OC-D-04, OC-D-11 | Partial (sans clé Venice/OpenRouter, voir 93-RECETTE) |
| OCED-34 | Phase 93 | OC-D-07, OC-D-10 | Complete |
| OCED-35 | Phase 93 | OC-D-10, OC-D-13 | Complete |
| OCED-36 | Phase 93 | OC-D-13 | Complete |

**Coverage:** 36/36 exigences mappées, aucune orpheline, aucune en double. Phase 90 : 10 · Phase 91 : 9 ·
Phase 92 : 9 · Phase 93 : 8. Décisions couvertes : OC-D-01 à OC-D-13 ; OC-D-14 (numérotation) est appliquée par
la ROADMAP elle-même.
