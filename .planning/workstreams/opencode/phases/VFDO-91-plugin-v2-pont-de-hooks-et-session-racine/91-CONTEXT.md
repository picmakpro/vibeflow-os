# Phase 91: Plugin V2 — pont de hooks et session racine - Context

**Gathered:** 2026-12-03
**Status:** Cadrée (2026-12-03) — frontière de questions vide, aucune question humaine posée

Cadrage porté par `vf-coder` (nœud `plan-91`) pour le manager `vf-dev-manager`, mission `vf-dev-manager-oc-20261203`, en
autonomie complète déléguée par Willy (arbitrage Willy, `/vf-auto` session principale, 2026-12-03). Jalon
`opencode-v1.0`, compartiment `opencode`, worktree `opencode-edition`, branche `feat/opencode-edition`. Phase 90
(générateur, `dist/`) planifiée en parallèle par un autre worker : cette phase s'appuie sur le **contrat de disposition**
du digest de mission (§Contrat attendu de la Phase 90), jamais sur ses fichiers.

**Exigences :** OCED-11 à OCED-19. **Décisions amont :** OC-D-01, OC-D-03, OC-D-05 (révisée par OC-D-16), OC-D-12,
OC-D-16, OC-D-17, OC-D-18.
**Sources :** `DECISIONS.md`, `REQUIREMENTS.md`, `research/OPENCODE-EXTENSION.md` §6, `research/MESURES-PRECOCES.md`,
`91-RESEARCH.md` (mesures M1-M9 de ce cadrage, OpenCode 2.4.4 réel), `docs/HOOKS-CONTRAT-SORTIE.md`.

<domain>
## Phase Boundary

Un plugin OpenCode V2 propre à VibeFlow, livré dans `plugin/opencode/` (`index.js` + `lib/`), qui : enregistre au
chargement les agents, skills et commandes générés par la Phase 90 ; refuse OpenCode V1 et toute version < 2.4 ; fait
lever une exception par les 5 gardes PreToolUse de l'édition Claude (refus par défaut) ; donne aux scripts de verrou de
driver l'id de la **session racine** ; injecte au démarrage le contexte agrégé des hooks SessionStart et la mémoire de
l'agent (200 lignes) ; relance une seule fois une fin de tour qui viole une garde de fin. Tout est prouvé sous
`node --test` avec un faux `ctx`, sans OpenCode installé, plus des suites bash pour les deux scripts de verrou.

**Hors périmètre :** le générateur et `dist/` (Phase 90) ; installation, `/vf-init`, profils et `/vf-models` (Phase 92) ;
la recette sur OpenCode réel (Phase 93) ; le relais gsd-core (intact) ; les hooks PostToolUse (`post-edit-reindex`),
UserPromptSubmit (`planning-task-context`) et SessionEnd (`archive`) — **non pontés en v1**, déclarés (P91-D-14).
</domain>

<decisions>
## Implementation Decisions

Toutes les décisions ci-dessous sont **techniques, prises sur mesure** par le coder en autonomie (digest de mission) :
aucune ne vaut arbitrage humain. Chacune porte son motif et la mesure qui la fonde. Préfixe de registre `P91-D-`.

### Forme du plugin et enregistrement

- **P91-D-01 — Enregistrement par transforms, jamais par copie de fichiers.** `opencode plugin add …::path:` ne livre
  qu'une **référence de paquet** ; rien ne pose `agents/`, `skills/`, `commands/` chez l'utilisateur. Le plugin lit les
  artefacts générés et les enregistre : agents par `ctx.agent.transform` (`editor.update(id, fn)` **crée** l'agent, M3),
  skills par `ctx.skill.transform` (`editor.add({id, name, description, path, content})`, M3c), commandes par
  `ctx.command.transform` (`editor.add({name, description, execute})`, M5). **Règle d'or des permissions** : les règles
  générées **s'ajoutent** à la liste par défaut de l'agent (`*:* allow` + `ask` sur `*.env`) ; les **remplacer** donne
  `ask` partout et rejette tout appel d'outil en non interactif (M3b, mesuré). Le plugin ne pose jamais `model`
  (OCED-03, OC-D-08) : un `agents.<id>.model` du JSON fusionne avec l'agent créé (M8). Pour un skill, `path` = le
  **fichier** `SKILL.md` (la base annoncée au modèle est `dirname(path)`, M3c) et `id` = nom du dossier. Une commande
  est un **exécuteur JS** : il lit son gabarit `dist/commands/<nom>.md`, remplace `$ARGUMENTS` par `input.prompt.text`
  (les arguments seuls, nom retiré, M5), applique `switchAgent` si le frontmatter porte `agent:`, puis
  `ctx.session.prompt`. Motif : seul canal compatible avec `plugin add` ; mesuré de bout en bout sauf le geste
  utilisateur (U2).
- **P91-D-02 — Aucune dépendance d'exécution, aucun import dans le plugin.** `index.js` fait
  `export default { id: "vibeflow-opencode", setup }` : `Plugin.define` est l'identité (M7, mesuré : un objet nu se
  charge). Toute la logique vit dans `lib/*.js` en ESM pur (`node:` seulement), sans `@opencode/plugin` ni YAML. Les
  fichiers générés se lisent par un analyseur de frontmatter **borné au sous-ensemble que la Phase 90 émet**
  (`lib/frontmatter.js` : scalaires, listes de scalaires, liste d'objets à clés scalaires pour `permissions`), couvert par
  des fixtures de cette phase **et** par un test de contrat rejoué sur le vrai `dist/` (tout fichier du `dist/` doit
  s'analyser). Motif : le canal `plugin add` ne garantit pas `npm install` ; zéro dépendance = zéro surprise ; tests
  sous Node nu.
- **P91-D-03 — Refus de V1 et < 2.4 par `ctx.app.version`.** `setup` lit `ctx.app.version` (M6 : `"2.4.4"`), compare en
  semver numérique à `2.4.0`. Trop ancien, non analysable ou `ctx.app` absent : **rien n'est enregistré**, aucun hook
  posé, et le message nomme la version trouvée et la commande de migration (`opencode upgrade --major` ou
  `curl -fsSL https://opencode.ai/v2/install | bash`) ; il est émis par `console.error` et laissé en note de contexte si
  le hook `context` est disponible. Le module **n'exporte aucun point d'entrée V1** : un chargeur V1 n'appelle pas
  `setup`, donc ne peut rien enregistrer (refus structurel) — c'est la raison pour laquelle le cas « V1 » est prouvé avec
  un faux `ctx` portant `app.version = "1.19.6"` (refus déclaré) et le cas « 2.3.x » de même. Motif : OC-D-01.

### Identité de session racine (OC-D-16 tranché)

- **P91-D-04 — Index publié par le plugin, pas de réécriture de commande.** Choix sur mesure entre les deux voies de
  OC-D-16. **Réécriture** (`execute.before` préfixe `export VF_…=<racine>; `) : mesurée, elle marche, mais elle change le
  texte de la commande vu par **tous** les hooks aval (relais gsd-core compris, dont les garde-fous à motif ancré), et
  un échec d'injection se voit seulement trop tard. **Index** (M1, mesuré : le shell de l'enfant a lu la racine) :
  le plugin écrit, avant tout appel d'outil d'une session, un petit fichier `<dossier d'index>/<sessionID>` dont le
  contenu est l'id de la **racine** (remontée de `parentID` par `ctx.session.get`, mise en cache) ; OpenCode pose déjà
  `OPENCODE_SESSION_ID` dans le shell (R17) ; `shell.hook("create.before")` ajoute **`VF_SESSIONS_DIR=<dossier d'index>`**
  à l'environnement (mesuré en R17 : un `env` ajouté arrive au shell). Retenu : **l'index**. Il laisse la commande
  intacte et un id non résolu devient un refus net (P91-D-05). Dossier d'index : `<git-common-dir>/vf-opencode/sessions`
  (partagé entre worktrees, même logique que `vf-driver/`), à défaut hors dépôt git `<dossier du projet>/.opencode/vf-sessions`.
  Écriture atomique (fichier temporaire puis `rename`), nom validé `^[A-Za-z0-9_-]+$` côté JS **et** côté bash, entrées de
  plus de 7 jours élaguées au chargement. L'écriture a lieu au hook `context` (premier événement de la session) **et**
  à `execute.before` (ceinture et bretelles).
- **P91-D-05 — Lecteur d'identité de `driver-lock.sh` ; `guard-driver-lock.sh` inchangé.** `driver-lock.sh` lit
  l'identité à 3 endroits (`new_generation` l. 533, `reclaim` l. 1135, `recover` l. 1285). Une fonction unique
  `vf_session_id` les remplace, dans cet ordre exact : (1) `VF_SESSION_ID` non vide (identité déjà racine, posée à la
  main ou par un autre runtime) ; (2) `OPENCODE_SESSION_ID` non vide → racine lue dans `$VF_SESSIONS_DIR/<id>` ; **absent
  ou illisible = id vide, et jamais de repli sur `CLAUDE_CODE_SESSION_ID`** (hérité quand OpenCode est lancé depuis
  Claude Code, mesuré R6) ; (3) `CLAUDE_CODE_SESSION_ID`. Sous (2) avec id vide : `acquire` et `takeover` **refusent**
  (`{"acquired": false, "reason": "no-session-id", "hint": …}`, comme `reclaim` le fait déjà) au lieu de poser un verrou à
  `session_ids` vide, qui rendrait le garde inerte. **Aucun changement de comportement sans variable OpenCode ni
  `VF_SESSION_ID`** : les suites existantes (liste dans `91-RESEARCH.md` §3, T17 comprise) et les fixtures gelées
  prouvent la non-régression. **Écart assumé avec la lettre d'OCED-15** : `guard-driver-lock.sh` ne lit aucune variable
  d'environnement, son identité est `payload.session_id` (l. 1563), et un `sid` vide est **déjà refusé** dès qu'un verrou
  vivant porte des `session_ids` (l. 1665, lab partitionné l. 1072-1075). Le pont lui passe la **racine** dans le payload :
  aucune ligne à changer, et la moitié « garde » d'OCED-15 est satisfaite par le contrat de payload, prouvée par une suite
  neuve (racine identique → allow, autre racine → deny, `session_id` vide → deny). Modifier un script de 1 695 lignes pour
  lire une variable qu'aucun appelant ne posera serait du risque sans objet. Le libellé d'OCED-15 est à amender par le
  manager (finding `auto-fix`, §Amendements).
- **P91-D-06 — `VF_SESSION_ID` n'est pas injecté par le plugin.** OC-D-05/OCED-15 prévoyaient un `VF_SESSION_ID`
  injecté par `shell.hook` ; l'événement n'a pas de `sessionID` (R17, OC-D-16). Le nom reste lisible par `driver-lock.sh`
  (P91-D-05 (1)) pour les tests, un opérateur ou un autre runtime, mais le plugin pose `VF_SESSIONS_DIR`, pas
  `VF_SESSION_ID`. Les scripts lancés **par le pont** (gardes, hooks de démarrage) reçoivent en revanche
  `CLAUDE_CODE_SESSION_ID=<racine>` et `VF_SESSION_ID=<racine>` dans leur environnement, et `session_id` dans leur
  payload : un script qui lit l'un ou l'autre voit la même racine.

### Pont des gardes PreToolUse (OCED-13, OCED-14)

- **P91-D-07 — Table de routage dérivée des `hooks.json`, gelée et contrôlée.** Les 5 gardes se relèvent dans les
  `hooks/hooks.json` de la fermeture `dev-audite` (`bash plugin/_internal/resolve-preset.sh dev-audite`, 10 modules) : un
  script `bridge/build-hooks-bridge.mjs` produit `bridge/hooks-bridge.json` (committé) ; un test de **dérive** régénère
  et compare, et rougit sur une retouche à la main comme sur un `hooks.json` modifié sans régénération (même doctrine
  qu'OCED-08). La table porte **toutes** les entrées de la fermeture (`event`, `matcher`, `module`, `command` résolu en
  `{bin, args, timeoutMs}`, `kind`) : `pretool` (5), `sessionstart` (22), `stop` (2), et `unbridged` (3 : PostToolUse,
  UserPromptSubmit, SessionEnd — P91-D-14), pour que « ce qui est ponté » et « ce qui ne l'est pas » soient écrits.
  Placeholders : `{{VF_SCRIPTS}}` → `dist/scripts` (à plat, contrat Phase 90), `{{VF_BASH}}` → `bash` (surchargeable par
  `ctx.options.bash`). Le build refuse (erreur nommée) une commande qu'il ne sait pas découper (guillemet, pipe, `||`
  autre que `|| true` final), plutôt que de la tronquer.
- **P91-D-08 — Table outil OpenCode → garde VibeFlow.** Forme réelle des entrées mesurée (M9). Mapping vers le payload
  Claude, calculé par `lib/tool-map.js` :

  | Outil OpenCode | Nom Claude | `tool_input` Claude | Gardes joués (ordre de la table) |
  |---|---|---|---|
  | `shell` `{command}` | `Bash` | `{command}` | `guard-driver-lock`, `guard-bash-registres` |
  | `write` `{path, content}` | `Write` | `{file_path: abs(path), content}` | `guard-agent-write`, `guard-driver-lock`, `guard-file-size` |
  | `edit` `{path, oldString, newString}` | `Edit` | `{file_path: abs(path), old_string, new_string}` | `guard-driver-lock`, `guard-file-size` |
  | `read` `{path}` | `Read` | `{file_path: abs(path)}` | `guard-read-registres` |
  | tout autre outil | — | — | aucun (aucun garde n'a de matcher pour lui) |

  Payload complet : `{session_id: <racine>, cwd: <dossier du projet>, hook_event_name: "PreToolUse", tool_name,
  tool_input, agent_type: <agent de la session>}`. `abs(path)` = `path.resolve(cwd, path)` ; limite U5 déclarée (cwd de
  l'agent après un déplacement de worktree). Le routage se lit dans `hooks-bridge.json` par le **matcher** (alternation
  `A|B`), jamais en dur.
- **P91-D-09 — Protocole de verdict : refuser par défaut.** Les gardes tournent **en séquence** (premier refus gagne),
  chacun par `lib/run-script.js` (spawn borné, stdin = payload JSON, `timeoutMs` défaut 15 000 ms, surchargeable par
  `ctx.options.guardTimeoutMs`, SIGKILL au délai). Verdict : stdout vide + exit 0 → autorise ; stdout = un **objet JSON**
  avec `hookSpecificOutput.permissionDecision` `"deny"` → **throw** portant `permissionDecisionReason` ; `"ask"` → throw
  aussi (pas d'humain dans la boucle d'un worker, refus par défaut) ; `"allow"` → autorise ; **exit 2** → throw portant
  stderr (à défaut stdout) ; tout autre code non nul (dont **17**, interpréteur indisponible) → throw ; stdout non vide
  qui n'est pas un objet JSON, ou JSON sans `hookSpecificOutput` exploitable (hors `systemMessage` seul) → throw « sortie
  illisible ». Le throw est une `Error` dont le message commence par `VF-GARDE [<script>] ` et finit par une consigne de
  réparation. Le crochet `execute.before` est **enveloppé** : toute exception interne du pont (payload impossible à
  construire, racine introuvable, table illisible) devient le même throw « erreur interne du pont, geste refusé » — jamais
  une autorisation. Les cinq cas d'OCED-14 (délai, interpréteur absent = `ENOENT` sur `bash`, script absent = contrôlé
  avant le spawn, sortie illisible, erreur interne) ont chacun un test et une mutation rouge.
- **P91-D-10 — Mêmes gardes pour les appels `codemode`.** Le drapeau `codemode: true` d'`execute.before` n'exempte rien :
  même table, mêmes gardes. L'outil `execute` (Code Mode) lui-même n'a aucun matcher et passe ; son pouvoir réel sur
  `shell`/`write` est **non mesuré** (U4, R25 à ajouter à la Phase 93) et déclaré dans le README.

### Contexte de démarrage et mémoire (OCED-16, OCED-17)

- **P91-D-11 — SessionStart agrégé, racine seulement, une fois par racine.** `session.hook("context")` se déclenche à
  **chaque requête**, enfants compris (M4). Le plugin garde un cache `racine → Promise<bloc>` : le premier `context` d'une
  session **racine** lance l'exécuteur ; les requêtes suivantes poussent le **même texte** (stable, donc bon pour le cache
  de prompt) ; une session enfant ne reçoit **pas** le bloc de démarrage (Claude Code ne joue pas SessionStart pour les
  sous-agents). L'exécuteur lance les 22 entrées `sessionstart` de la table en parallèle (concurrence 6), chacune avec le
  payload `{session_id: racine, hook_event_name: "SessionStart", source: "startup", cwd}`, son délai (celui du
  `hooks.json`, sinon 10 000 ms), et concatène **dans l'ordre de la table** les sorties non vides. Une sortie qui est un
  objet JSON est lue par `hookSpecificOutput.additionalContext` ou `systemMessage` ; sinon texte brut. Un hook en échec,
  hors délai, sans script ou à sortie illisible **n'arrête rien** : une ligne `[vf-hook <script>] échec : <motif>` entre
  dans le bloc (OCED-16). Plafond du bloc 20 000 caractères, au-delà tronqué avec une ligne qui le dit. Le bloc est un
  `SystemPart` `{type:"text"}` précédé d'un en-tête `# VibeFlow — contexte de démarrage`. `guard-fin-de-geste.sh
  --snapshot` est l'une des 22 entrées : il reçoit la **racine**, comme le garde de fin plus tard (P91-D-13).
- **P91-D-12 — Mémoire d'agent : 200 lignes, perte déclarée.** À chaque `context`, pour l'`agent` de la requête, le plugin
  lit `<projet>/.claude/agent-memory/<id>/MEMORY.md` (chemin de `check-method-budget.sh`, jamais déplacé) et pousse les
  **200 premières lignes** ; au-delà, une ligne `[… N lignes non injectées — limite de 200 lignes, D-37-2]` est ajoutée
  au bloc (le dépassement n'est jamais silencieux). Le primaire `vibeflow` compose **quatre** rôles (P90-D-02/03 : `vibeflow-head`, `vf-dev-manager`,
  `vibeflow-design`, `vf-design-manager`) : sa mémoire est l'union des quatre dossiers (200 lignes **chacun**, chacun sous un en-tête), table d'alias
  `lib/memory.js` surchargeable par `ctx.options.memoryAliases`. Fichier absent ou illisible : rien, sans bruit (un agent
  sans mémoire est normal). Id d'agent validé `^[A-Za-z0-9._-]+$` avant tout accès disque (pas de `..`).
  *Hypothèse de contrat Phase 90* : l'agent primaire s'appelle `vibeflow` (OCED-06).

### Gardes de fin (OCED-18)

- **P91-D-13 — `experimental.idle`, pas l'événement `session.idle`.** Révision d'OC-D-05 sur mesure (M2) :
  `session.hook("experimental.idle")` se déclenche quand la session a fini son travail et, **si le hook admet un message
  synthétique, celui-ci s'exécute dans la même exécution** (mesuré : le modèle a réagi, le processus n'est pas sorti). C'est
  plus fort qu'une observation suivie d'un `prompt`. Le hook reçoit aussi les enfants (M2b) et la liste `background`.
  Règles : (1) **racine seulement** (Claude ne joue le Stop que pour la session principale) ; (2) `background` non vide →
  retour immédiat (la session sera réveillée) ; (3) compteur **par session racine** : au plus **une** relance, **jamais
  une seconde**, même après un nouveau message utilisateur (littéral d'OCED-18, motif : `guard-planning-updated.sh` borne
  déjà à un blocage par session) ; (4) les deux gardes (`guard-planning-updated`, `guard-fin-de-geste`) tournent avec
  `{session_id: racine, hook_event_name: "Stop", cwd, stop_hook_active: false}` ; **exit 2** = violation, message = stderr
  (à défaut stdout) ; (5) violation → `ctx.session.synthetic({sessionID, text: <messages des gardes>, description:
  "vf-garde-fin"})`, compteur incrémenté **avant** l'appel ; (6) erreur d'une garde de fin (délai, script absent, sortie
  illisible, autre code non nul) → **pas de relance**, mais une note `[vf-bridge] garde de fin <script> en échec : …` poussée
  dans le contexte de la requête suivante (jamais un échec muet). Si `session.hook("experimental.idle")` n'existe pas ou
  refuse l'enregistrement (U3), le plugin le déclare par la même note et continue. **Dégradation déclarée** dans le texte
  de relance (« la fin de tour n'est pas bloquée sous OpenCode ; une seule relance ») et dans le README du module.
- **P91-D-14 — Hooks non pontés en v1, écrits.** PostToolUse (`post-edit-reindex.sh`), UserPromptSubmit
  (`planning-task-context.sh`) et SessionEnd (`archive.sh`) ne sont pas dans OCED-11 à OCED-19 ; ils sont listés
  `unbridged` dans `hooks-bridge.json` avec leur motif, et dans le README (« limites »). Aucun n'est bloquant ; leur
  absence dégrade la réindexation et l'archivage, pas la discipline.

### Tests (OCED-19)

- **P91-D-15 — Architecture des tests.** `node --test plugin/opencode/tests/plugin/` ; un faux `ctx` enregistreur
  (`tests/plugin/helpers/fake-ctx.mjs` : `app`, `location`, `options`, `session.get/prompt/synthetic/switchAgent`,
  `agent|skill|command.transform` rejouant des éditeurs factices, `tool.hook`, `shell.hook`, `session.hook` qui conservent
  les callbacks pour que le test les **déclenche**) ; des scripts bash factices en fichiers temporaires pour piloter
  stdout/exit/durée ; un assistant de **mutation** (`tests/plugin/helpers/mutate.mjs` : copie `lib/` dans un dossier
  temporaire, applique un remplacement exact sur un fichier, rejoue UN fichier de test, exige un code non nul — un mutant
  qui ne change rien au texte est lui-même un échec) ; fichiers `mut-*.test.mjs` par domaine. Suites bash pour le verrou
  (`plugin/conductor/scripts/tests/test-driver-lock-opencode.sh`, `test-guard-driver-lock-opencode.sh`) **et** un
  enveloppeur `plugin/opencode/tests/test-plugin-v2.sh` qui lance `node --test`, refuse le vert à vide (0 test = échec) et
  que la découverte de la CI (`*/tests/test-*.sh`, `scripts/ci-shard-suites.sh`) attrape **sans toucher `ci.yml`**. Le job
  CI dédié et le gate anti-clé restent la Phase 92 (OCED-28). Style bash : celui du dépôt (compteurs PASS/FAIL, `assert`),
  sous bash 3.2 et GNU, sans `diff` ni `timeout` (borne par Python, `comm`/`cmp`).
- **P91-D-16 — Trailer `Gate-Touche:`.** Les commits d'exécution qui créent ou modifient une suite sous
  `plugin/conductor/scripts/tests/` (classe 3 de `check-gate-touche.sh`) portent `Gate-Touche:
  plugin/conductor/scripts/tests/test-driver-lock-opencode.sh — <raison>` (idem pour l'autre suite) ; le commit qui change
  `driver-lock.sh` (hors surface G-2, mais script de garde) porte le même trailer par prudence. Le texte du trailer est écrit
  dans les tâches des plans.

- **P91-D-17 — Variables d'environnement des shells : le plugin pose aussi `VF_OPENCODE_ROOT`, `VF_PLUGIN_ROOT` et
  `VF_RUNTIME`.** La Phase 90 (P90-D-16, règle R5) réécrit `${CLAUDE_PLUGIN_ROOT}/<m>/scripts` en
  `${VF_OPENCODE_ROOT}/dist/scripts` et reporte l'injection à la 91 ; la Phase 92 (hypothèse I-91-a) attend `VF_PLUGIN_ROOT`
  et `VF_RUNTIME`. `shell.hook("create.before")` ajoute donc, avec `VF_SESSIONS_DIR` : `VF_OPENCODE_ROOT` = dossier du
  module (`dirname` de `index.js`, via `import.meta.url`), `VF_PLUGIN_ROOT` = même valeur, `VF_RUNTIME=opencode`. Aucune
  matérialisation de `dist/` sous `.opencode/` : les chemins pointent le module installé. Les scripts lancés par le pont
  reçoivent les mêmes variables. Écart R13 (Phase 90 réécrit `CLAUDE_CODE_SESSION_ID` en `VF_SESSION_ID` dans les textes) :
  `VF_SESSION_ID` n'est **pas** posé par le plugin (P91-D-06) ; `driver-lock.sh` le lit s'il existe, sinon passe par
  `OPENCODE_SESSION_ID` — déclaré au README (« limites »), à trancher côté Phase 90 si la règle R13 doit changer.

### Contrat attendu de la Phase 90 (à respecter, raffinable sans contradiction)

- `plugin/opencode/dist/agents/<id>.md` (frontmatter V2 : `description`, `mode`, `hidden`, `steps`, `permissions` liste
  d'objets `{action, resource, effect}` ; corps = prompt système, **jamais** de `model`) ; `dist/skills/<id>/SKILL.md`
  (frontmatter `name`, `description`) ; `dist/commands/<nom>.md` (frontmatter `description`, éventuellement `agent`) ;
  `dist/scripts/` **à plat** (tous les scripts des 10 modules, dont `guard-*.sh`, `workstream-policy.sh`) ;
  `package.json` ESM (`"type": "module"`). Chaque plan de cette phase vérifie ces préconditions en tâche 0 et **s'arrête en
  `blocked`** (jamais un contournement) si elles manquent. Un seul résolveur de chemins (`lib/paths.js`) porte la
  disposition : si la Phase 90 tranche autrement, c'est le seul fichier à changer.

### Amendements à demander au manager (rien n'est modifié ici)

- **OCED-15** : « `shell.hook("create.before")` injecte `VF_SESSION_ID` … `guard-driver-lock.sh` lit `VF_SESSION_ID` en
  repli » est **périmé par OC-D-16 et par P91-D-04/05/06** → « le plugin publie l'index de sessions et pose
  `VF_SESSIONS_DIR` ; `driver-lock.sh` résout la racine (`VF_SESSION_ID` puis `OPENCODE_SESSION_ID` via l'index puis
  `CLAUDE_CODE_SESSION_ID`) ; le garde reçoit la racine par le payload ».
- **OCED-18** : « `session.idle` … en observation » → « `experimental.idle`, relance par message synthétique dans la même
  exécution » (P91-D-13).
- **Phase 93** : ajouter R23 (ordre config JSON ↔ transform sur `permissions`, U1), R24 (commande de transform lancée depuis
  le TUI, U2), R25 (Code Mode et `execute.before`, U4), et re-mesurer R22 sur `experimental.idle` (U3).
</decisions>

<canonical_refs>
## Canonical References

- `.planning/workstreams/opencode/DECISIONS.md` §4 (OC-D-05, OC-D-16, OC-D-17, OC-D-18), §3 (matrice).
- `.planning/workstreams/opencode/REQUIREMENTS.md` OCED-11 à OCED-19.
- `.planning/workstreams/opencode/research/MESURES-PRECOCES.md`, `OPENCODE-EXTENSION.md` §6.
- `91-RESEARCH.md` (ce dossier) : mesures M1-M9, types, inconnues U1-U6.
- `docs/HOOKS-CONTRAT-SORTIE.md` : contrat de sortie, inventaire des 32 entrées.
- `plugin/conductor/scripts/driver-lock.sh` (l. 533, 1135, 1285), `guard-driver-lock.sh` (l. 1563, 1665),
  `guard-fin-de-geste.sh`, `plugin/planning-core/scripts/guard-planning-updated.sh`.
- `scripts/check-gate-touche.sh` (surface G-2, trailer), `scripts/ci-shard-suites.sh` (découverte des suites).
</canonical_refs>

<code_context>
## Existing Code Insights

- Aucun code `plugin/opencode/` n'existe encore (module créé par la Phase 90). Aucun précédent `node --test` dans le dépôt.
- Les suites bash du dépôt suivent le gabarit `assert`/`assert_exit` avec compteurs PASS/FAIL
  (`plugin/conductor/scripts/tests/test-driver-lock.sh`). Toute `plugin/**/tests/test-*.sh` est découverte par la CI.
- `driver-lock.sh` : `vf_dl_common_dir` (l. 280) calcule le dossier commun git ; le nouveau lecteur d'identité n'en a pas
  besoin (le plugin fournit `VF_SESSIONS_DIR`).
</code_context>

<deferred>
## Deferred Ideas

- Bloquer réellement une fin de tour (aucun mécanisme OpenCode, R22) ; ponter PostToolUse/UserPromptSubmit/SessionEnd ;
  mesurer U1-U6 sur OpenCode réel (Phase 93) ; réinitialiser le compteur de relance à chaque message utilisateur
  (amélioration possible d'OCED-18, hors littéral).
</deferred>

---

*Phase: 91-plugin-v2-pont-de-hooks-et-session-racine · Cadrée 2026-12-03*
