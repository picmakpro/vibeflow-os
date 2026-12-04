# opencode — Édition OpenCode V2 de VibeFlow

> Module autonome qui porte VibeFlow sur OpenCode. Un générateur Node déterministe lit les sources Claude du
> preset `dev-audite` (lues, jamais écrites) et produit des agents, skills, commandes, références et scripts au
> format natif OpenCode V2, **générés et committés** sous `dist/`. Il s'installe par `opencode plugin add`,
> jamais par l'installeur Claude (`"proposable": false`).

Installation : docs/INSTALL.fr.md (français) · docs/INSTALL.md (English)

**Version** : v1.0.0
**Type** : générateur + artefacts OpenCode générés

## Rôle

- `generator/` — convertisseur Node (Phase 90) : bibliothèques pures sous `generator/lib/`, configuration
  déclarative en JSON.
- `dist/` — artefacts générés et committés (agents, skills, commandes, références, scripts), arrivés avec les
  plans suivants de la Phase 90.
- `index.js` et `lib/` — plugin V2 sans étape de build (Phase 91) ; `profiles/` et `install.sh` (Phase 92).

## Bibliothèques du générateur

- `generator/lib/frontmatter.mjs` — `splitFrontmatter`, `rawDescriptionLine`, `fieldValue` : découpe du frontmatter
  avec les lignes brutes (la `description` est recopiée octet pour octet).
- `generator/lib/permissions.mjs` — `TOOL_TO_ACTION`, `parseToolsList`, `derivePermissions`,
  `formatPermissionsYaml`, `parsePermissionsYaml`, `evaluate`, `wildcardMatch` : dérivation `tools` vers
  `permissions` V2 ordonnées et évaluation « dernière règle gagnante ». Aucune action `task` n'est émise.
- `generator/lib/rewrite.mjs` — `loadRules`, `compileRewriter`, `rewriteText`, `needsNotice`, `assembleDocument`,
  `findResiduals`, `validateExceptions`, `checkExceptions` : réécrivain ordonné R1-R14, notices, comptage résiduel
  et contrôle des exceptions.
- `generator/lib/fsutil.mjs` — `cmpCodeUnits`, `safeJoin`, `sha256Hex`, `loadSnapshot`, `readTree`,
  `prepareOutDir`, `writeTree` : seule bibliothèque d'entrées-sorties.

## Configuration

- `generator/rules.json` — règles de réécriture R1-R14, déclencheurs de notice, jetons résiduels.
- `generator/topology.json` — `mode`, `hidden`, `steps` et cibles `subagent` par agent généré ; agents externes.
  Les `steps` sont des réglages de départ, à étalonner en recette (Phase 93).
- `generator/perimeter.json` — périmètre `dev-audite`, compositions, commandes synthétisées, exclusions.

## Générer et vérifier

- `npm --prefix plugin/opencode run generate` : régénère `dist/` depuis les sources du preset `dev-audite`.
- `node plugin/opencode/generator/cli.mjs check-drift` : compare la sortie du générateur à `dist/` (0 vert, 1 dérive avec
  une ligne `DERIVE <chemin>` par fichier, 3 indéterminé).
- `node plugin/opencode/generator/cli.mjs convert <source.md>` : corps converti sur stdout, digest par champ sur stderr.

## Disposition de dist/

`dist/{agents,skills,commands,references,scripts}` et `dist/manifest.json` (registre trié : sources, cibles, empreintes,
pertes déclarées, agents composés). Neuf agents (un primaire `vibeflow`, huit sous-agents), 17 skills, 13 commandes.
Les références des modules à SKILL.md racine (planning-core, consolidator, infrastructure-audit, audit-architecture,
software-architecture) vivent sous `dist/skills/<id>/references/` (leurs SKILL.md les citent en relatif) ; celles des
modules à agents sous `dist/references/<module>-references/` ; quatre rôles composés sous
`dist/references/opencode-roles/`.

## Contrat avec les Phases 91 et 92

`dist/{agents,skills,commands}` sont enregistrés par le plugin ; `dist/scripts` et `dist/references` restent **dans le
dossier du plugin**, aucune copie n'est faite sous `.opencode/` (OC-D-21, P91-D-17) : les textes générés désignent les
actifs du plugin (scripts, références, gabarits) par `${VF_OPENCODE_ROOT}/dist/scripts/…` et
`${VF_OPENCODE_ROOT}/dist/references/…`. `VF_OPENCODE_ROOT` = dossier du plugin (alias `VF_PLUGIN_ROOT`,
`VF_RUNTIME=opencode`), posé par le plugin dans les shells ; le hook de contexte donne la racine absolue aux lectures
d'agent. Les **données du lab** (`.claude/memory`, `.claude/agent-memory`, `.claude/scripts/archive.allowlist`,
`.claude/rules`, `.claude/settings.json`…) gardent le chemin que lisent les 88 scripts copiés octet pour octet : le
générateur ne réécrit `.claude/` que pour les chemins d'actifs (`R1`, `R4b`, `R4c`), jamais pour une donnée (`R4a`
protège les trois fichiers de données rangés dans le dossier des scripts). Un chemin préfixé (`./.claude/scripts`)
désigne le dossier de scripts du lab, candidat d'une cascade : laissé tel quel. `OPENCODE_SESSION_ID` (OC-D-19)
remplace l'identifiant de session Claude dans les textes ; `experimental.subagent_depth: 2` est posé en Phase 92.

## Limites déclarées

- Quatre skills liés au moteur d'installation ou au runtime Claude (`vibeflow-install`, `vf-update`, `vf-calibrate`,
  `infrastructure-audit`) portent un bloc d'avertissement : seules leurs parties conceptuelles s'appliquent.
- Les scripts copiés gardent leurs `.claude/` et les appels `claude -p` des scripts de `skill-creator` : paramétrés par
  runtime en Phases 91 et 92, jamais réécrits à l'aveugle.
- `question` est refusée à tout sous-agent ; `argument-hint` est retiré des commandes ; `memory` est transférée au plugin ;
  `effort`, `omitClaudeMd` et `model` sont perdus (profil de modèle) ; les `steps` sont des réglages à étalonner en Phase 93.
- **`shell allow` contourne `edit deny`** : un juge garde `shell` (nécessaire à la délégation de la revue) ; une redirection
  (`> fichier`, `tee`, `sed -i`) écrit donc malgré `edit "*" deny`. Limite identique à l'édition Claude (le refus
  `disallowedTools: Write, Edit` ne couvre pas `Bash`), reproduite sans l'aggraver. Le gate `permission-effet` garantit
  l'effet des règles écrites, pas l'étanchéité du shell.
- **Normalisation des chemins non mesurée** : le glob mémoire `.claude/agent-memory/<id>/**` est évalué par le gate sur la
  chaîne telle qu'écrite ; la normalisation des chemins par OpenCode (chemins relatifs, `..`, liens symboliques, casse)
  avant comparaison au glob n'est pas mesurée — à mesurer en Phase 93.
- Les index `gsd-skills-index.md` et `gsd-capabilities-index.md` ne sont pas générés (OC-D-20).

- **Skills de création ou de reconfiguration de lab hors périmètre v1** (OC-D-22 (c)) : `vf-new-lab`, `vf-calibrate`,
  `vibeflow-install`, `vf-update` et `skill-creator` gardent leurs chemins `.claude/{agents,skills,commands}` (déclarés comme
  exceptions) ; créer des agents ou des skills de lab sous `.opencode/` n'est pas couvert en v1. Mesure en Phase 93 (R26).
- Agents sans contrat de retour propre (`skill-creator`, `vibeflow-conductor`, `vibeflow-validator`) : leur pied de contrat écrit le
  schéma de base `{statut, findings[{action}], noeuds_debloques}`.

## Régénération obligatoire

Toute modification d'une source du périmètre impose `npm --prefix plugin/opencode run generate` dans la même PR : le
gate de dérive rougit sinon.

## Gates

- `bash plugin/opencode/scripts/check-opencode-drift.sh` (`npm --prefix plugin/opencode run check:drift`) : la sortie du
  générateur égale `dist/`, octet et mode ; codes 0 vert, 1 dérive (`DERIVE <chemin>`), 2 usage, 3 indéterminé.
- `bash plugin/opencode/scripts/check-opencode-dist.sh` (`npm --prefix plugin/opencode run check:dist`) : forme de `dist/` ;
  23 refus nommés (`task`, `model`, `primaire`, `primaire-lignes`, `agent-lignes`, `steps`, `hidden`, `contrat-fin`,
  `profondeur`, `skill-lignes`, `permission-effet`, `dispatch-role`, `chemin-actif`, `chemin-donnee`, `residu`, `exception-perimee`, `source-sans-cible`, `cle-api`, `citation-fichier`, `cascade-ordre`, `dispatch-task`, `sonde-claude`, `notation-role`),
  lignes `REFUS <code> <chemin> — <détail>` ; mêmes codes de sortie. `permission-effet` relit les permissions écrites
  dans `dist/agents/*.md`, évalue leur **effet final** (dernière règle gagnante) sur un univers d'actions et de
  ressources et le compare à l'effet attendu depuis la source : un juge (`disallowedTools: Write, Edit`) refuse
  `edit` partout, l'autorise sur son seul dossier mémoire `.claude/agent-memory/<id>/**` et le refuse sur celui d'un
  autre agent. `dispatch-role` refuse tout `subagent(vibeflow)` ou `subagent(<rôle composé>)` dans les textes : un rôle composé
  (`vibeflow/head`, `vibeflow/dev-manager`, `vibeflow/design-head`, `vibeflow/design-manager`) est une bascule de rôle du
  primaire, jamais un agent à lancer. `chemin-actif` refuse `.opencode/scripts`, `.opencode/references` et
  `.opencode/memory` dans les textes ; `chemin-donnee` exige que tout chemin cité pour `archive.allowlist` soit celui que
  lit `dist/scripts/archive.sh` (et refuse si ce chemin par défaut est illisible : jamais un vert par une vérification
  plus faible), et refuse tout `.claude/<chemin>` qui ressemble à une famille `labData` sans la borne `/` ou fin de mot
  (`.claude/memory-old`, `.claude/memoryX`) ; une donnée citée hors famille déclarée est un `residu` (OC-D-22 a).
  `citation-fichier` refuse la citation d'un fichier `.md` d'agent ou de rôle (`vibeflow/dev-manager.md`, `AGENT.md`…) qui ne
  désigne aucun fichier de `dist/` (les rôles se lisent sous `references/opencode-roles/`). `cascade-ordre` refuse une
  cascade de scripts `$S` dont le premier candidat n'est pas `${VF_OPENCODE_ROOT}/dist/scripts` (OC-D-22 b).
  `dispatch-task` refuse `Task` cité comme outil de dispatch (l'outil s'appelle `subagent`). `sonde-claude` refuse les restes de
  la sonde de profondeur de Claude Code (`ToolSearch`, `select:Agent,Task`, « outil `Agent` figure ») et `notation-role`
  la notation doublée « `vibeflow` ou `vibeflow` ».
- `bash plugin/conductor/scripts/check-artifact-fidelity.sh --target opencode <artefact.md>` : verdict par champ sur la
  conversion réelle ; exit 1 `description DIVERGENTE` si la description source diffère de son homologue de `dist/`, exit 3
  si l'artefact est hors périmètre ou composé.
- Chaque gate a sa suite à mutations (`tests/test-opencode-drift.sh`, `tests/test-opencode-dist.sh`, bloc O1-O8 de la suite
  du gate de fidélité). Ces gates vivent dans le dépôt : la PR qu'ils jugent peut les modifier.

## Tests

- `bash tests/test-opencode-node-suites.sh` — lance les `node --test` de `tests/*.test.mjs` (découverte par la CI).
- `npm --prefix plugin/opencode test` — même chose via `package.json`.

## Hors périmètre de la Phase 90

Plugin V2 et pont de hooks (Phase 91) ; installation, profils de modèles, gate anti-clé, documentation FR/EN et job
CI de l'édition (Phase 92) ; recette réelle (Phase 93).

## Plugin V2 — limites

`index.js` (`export default { id: "vibeflow-opencode", setup }`, aucun import externe) compose les pièces de `lib/` : refus de
version, gardes `PreToolUse` par `execute.before`, environnement des shells, contexte de démarrage, gardes de fin par
`experimental.idle`, puis enregistrement des agents, skills et commandes générés. Tout ce qui suit est une limite déclarée, jamais
une promesse non mesurée ; les suites `node --test` (`tests/plugin/`, lancées par `tests/test-plugin-v2.sh`) prouvent le
comportement avec un faux `ctx`, pas sur OpenCode réel.

- **Fin de tour** : non bloquée sous OpenCode (aucun mécanisme, R22). Une garde de fin en violation (`guard-planning-updated`,
  `guard-fin-de-geste`, exit 2) provoque **une seule** relance par session racine (`experimental.idle`, message synthétique dans la
  même exécution), jamais deux, même après un nouveau message de l'utilisateur. Si `experimental.idle` manque ou refuse
  l'enregistrement (U3, mesuré sur 2.4.4 seulement), une note le déclare et les gardes de fin ne sont pas jouées.
- **Mémoire d'agent** (OC-D-24 c) : seul un fichier **régulier** réellement sous `<projet>/.claude/agent-memory/<id>/MEMORY.md` est
  lu — aucun lien symbolique suivi (le fichier, ni un dossier du chemin : `lstat`, `realpath` comparé au chemin attendu, ouverture
  sans suivre de lien), un tube ou un dossier est ignoré sans bloquer ; un fichier à **plusieurs liens durs** (`nlink > 1`) n'est pas lu (perte déclarée : un lien dur est un fichier régulier au bon chemin qui peut être un secret hors de l'arborescence). Les 200 premières lignes **et** au plus 20000 caractères par
  fichier sont injectés ; au-delà, une ligne déclare la perte (D-37-2 pour les lignes, « caractères non injectés » pour le plafond). L'agent primaire `vibeflow` lit les quatre rôles qu'il compose (`vibeflow-head`, `vf-dev-manager`,
  `vibeflow-design`, `vf-design-manager`, table `DEFAULT_ALIASES`), surchargeable par l'option `memoryAliases`.
- **Hooks non pontés** : PostToolUse `post-edit-reindex.sh`, UserPromptSubmit `planning-task-context.sh` et SessionEnd
  `archive.sh` ne le sont pas en v1 (P91-D-14) : la réindexation, le contexte de tâche et l'archivage sont dégradés, la discipline
  (gardes bloquantes) est intacte. Ils figurent dans `bridge/hooks-bridge.json` avec leur motif.
- **Identité de session** : le plugin publie un index de sessions (`<dossier commun git>/vf-opencode/sessions`) et pose
  `VF_SESSIONS_DIR` dans chaque shell ; `driver-lock.sh` résout la **racine** (`VF_SESSION_ID`, puis `OPENCODE_SESSION_ID` par
  l'index, puis `CLAUDE_CODE_SESSION_ID`) et refuse `acquire`/`takeover` si elle reste introuvable ; sous OpenCode
  (`OPENCODE_SESSION_ID` non vide ou `VF_RUNTIME=opencode`), `VF_SESSION_ID` doit satisfaire `^[A-Za-z0-9_-]+$` comme les autres ids,
  et `VF_RUNTIME=opencode` sans id valide est « non résolu » (jamais de repli sur la variable Claude héritée) ; sous Claude Code le
  comportement est inchangé (OC-D-24 d) ; `guard-driver-lock.sh` est
  inchangé et reçoit la racine par `payload.session_id`. `VF_SESSION_ID` n'est **pas** posé dans les shells (l'événement
  `create.before` n'a pas de `sessionID`, R17, P91-D-06). **R13 tel que livré** : les textes générés citent `OPENCODE_SESSION_ID`
  (OC-D-19), que `driver-lock.sh` résout en racine ; limite résiduelle : seul `driver-lock.sh` sait lire l'index, un autre script
  ou une commande qui lit `$OPENCODE_SESSION_ID` obtient l'identifiant de **sa propre** session (un enfant), pas celui de la racine.
- **Limite : `claude` lancé depuis un shell OpenCode** hérite de l'identité OpenCode (`OPENCODE_SESSION_ID`, `VF_RUNTIME=opencode`
  posés dans ce shell) : il est traité comme une session OpenCode par `driver-lock.sh` (identité lue dans l'index, ou refus).
  Déclaré, non contourné : lancer `claude` hors d'un shell OpenCode, ou `env -u OPENCODE_SESSION_ID -u VF_RUNTIME claude`.
- **Index de sessions** (OC-D-24 e) : l'entrée est relue et comparée à **chaque** écriture (une entrée altérée, élaguée ou
  remplacée par un lien est réécrite) ; un dossier d'index préexistant qui est un lien, d'un autre propriétaire ou modifiable par le
  groupe ou les autres est refusé — le pont refuse alors chaque geste et le dit.
- **Variables posées** dans chaque shell (`shell.hook("create.before")`) et pour chaque script ponté (P91-D-17) : `VF_SESSIONS_DIR`,
  `VF_OPENCODE_ROOT` et `VF_PLUGIN_ROOT` (le dossier du module installé — aucune matérialisation de `dist/` sous `.opencode/`),
  `VF_RUNTIME=opencode`. Les scripts pontés reçoivent en plus `CLAUDE_CODE_SESSION_ID` et `VF_SESSION_ID` = racine.
- **Racine du plugin pour les agents** : un agent ne peut pas lire `${VF_OPENCODE_ROOT}` dans un chemin passé à l'outil de
  lecture ; le hook `context` injecte donc, à chaque requête (racine comme enfant), une ligne `VF_OPENCODE_ROOT=<chemin absolu>`
  que l'agent substitue (OC-D-21).
- **Liste blanche d'outils** (OC-D-24 a) : un nom d'outil inconnu est **refusé**. Les noms sont normalisés avant correspondance
  (casse ; `bash`/`Bash` → `shell`, `task` → `subagent`, `apply_patch` → `patch`). Passent sans garde d'écriture : `read`, `glob`,
  `grep`, `webfetch`, `websearch`, `question`, `skill`, `subagent`, `todowrite`, `todoread`. `shell`, `write`, `edit` et `read` passent
  par les gardes ; **`patch`** est éclaté **par fichier** en gestes `Write`/`Edit` (`*** Add File`, `*** Update File`,
  `*** Delete File`, `*** Move to` : le déplacement garde la source et la destination, la suppression est un `Write` vide) et chaque
  geste rejoue les gardes ; un patch illisible (balises absentes, marqueur inconnu) est refusé. **`execute` (Code Mode),
  `generate_image`/`generate_video`, tout outil MCP et `automation_create` d'action `shell` ou `code` sont refusés par défaut** ;
  `automation_create` d'action `prompt` passe. Le catalogue des 28 outils d'OpenCode 2.4.4 est figé en fixture datée
  (`tests/plugin/fixtures/opencode-2.4.4-tools.json`) : un test vérifie que tout outil qui écrit passe par les gardes ou est refusé.
- **`VF_ALLOW_TOOLS`** : liste explicite d'outils ouverts hors liste blanche, dans l'**environnement du processus OpenCode** (par
  exemple `VF_ALLOW_TOOLS=execute,generate_image`) ; noms exacts séparés par des virgules ou des espaces, aucun joker. Un outil ainsi
  ouvert n'a **aucune garde** (limite déclarée) et le plugin le dit au démarrage.
- **Shell** (OC-D-24 b) : le `cwd` effectif (`workdir`, sinon `cwd`, sinon le dossier de la session) est transmis aux gardes ; un
  `cwd` hors du projet (lien symbolique sortant compris) est refusé, de même qu'un `program`/`shell` qui n'est pas un shell connu
  (`sh`, `bash`, `zsh`, `dash`, `ksh`, `fish`). Les chemins relatifs de `write`/`edit`/`read`/`patch` sont résolus contre le dossier
  de la session (`session.get` → `location.directory`), sinon contre le projet.
- **Plafonds** (OC-D-24 f) : une note de garde ou d'erreur est coupée à 2000 caractères (50 notes par liste) ; un texte de violation
  de fin à 1000 caractères par garde et 4000 pour la relance. L'option de test `deps.paths` n'est honorée que sous `node --test`
  (`NODE_TEST_CONTEXT`), sinon ignorée et déclarée. Les crochets sont enregistrés avec `await` : un rejet de `execute.before`
  empêche le chargement, ceux des autres crochets sont déclarés. `experimental.idle` ne retient les gardes de fin que pour les tâches
  de fond de la **racine** (`entry.sessionID`) : un descendant encore en arrière-plan ne les empêche plus.
- **Tests de mutation** (OC-D-24 g) : `tests/test-plugin-v2.sh` n'exécute **pas** les suites `mut-*` par défaut (CI et rejeu local) ;
  `VF_MUTATION=1 bash tests/test-plugin-v2.sh` les inclut. Le harnais (`tests/plugin/helpers/mutate.mjs`) borne chaque mutant (délai
  `VF_MUT_TIMEOUT_MS`, défaut 90 s, un mutant qui pend est « tué par délai »), le lance en groupe de processus tué en entier, retire
  son dossier temporaire en toute circonstance et plafonne la concurrence à 2 mutants simultanés.
- **Refus par défaut** : délai d'une garde 15 s (option `guardTimeoutMs`), interpréteur (option `bash`), script absent, sortie
  illisible, `ask` (aucun humain dans la boucle d'un worker), code de sortie inattendu (dont 17) ou erreur interne du pont :
  l'outil est refusé avec un message `VF-GARDE [...]` et sa réparation. Une table de pont illisible refuse tout outil. Un script de
  démarrage en échec n'arrête rien : une ligne `[vf-hook <script>] échec : …` entre dans le contexte. Une garde de fin qui affiche du
  texte brut sur exit 0 produit une note de « sortie illisible », pas une relance.
- **Gardes copiées octet pour octet** (P90-D-09) : elles visent les chemins de l'édition Claude (`guard-agent-write` surveille
  `.claude/agents/`, les registres sont sous `.claude/memory/`) ; leur paramétrage par runtime n'est pas fait en Phase 91.
- **Clés de chemin multiples** (re-vérification 91) : un appel `write`/`edit`/`read` qui porte `path` **et** `filePath` voit chaque
  chemin distinct jugé par les gardes (un appel de garde par chemin) ; un appel de shell qui porte `workdir` **et** `cwd` différents est
  refusé (OpenCode peut lire l'autre clé que celle jugée).
- **Limites de confiance du pont** : le verrou `driver-lock.sh` (M1) protège des **accidents**, pas d'un modèle qui retirerait
  `VF_RUNTIME` ou `OPENCODE_SESSION_ID` de son propre environnement ; le `program`/`shell` d'un appel est jugé sur son **nom de base**
  (`/tmp/x/bash` passe comme `bash`) ; `webfetch` et `websearch` n'ont **aucune garde** : l'URL est un canal d'exfiltration possible ;
  les outils **MCP sont refusés par défaut** (context7 et tout autre serveur MCP exigent `VF_ALLOW_TOOLS`, sans garde ensuite).
- **Champs d'outil non mesurés** : `offset`/`limit` de `read` et `replaceAll` d'`edit` sont transmis s'ils existent (M9 n'a vu que
  `path`) ; `codemode: true` n'exempte aucun garde.
- **Inconnues, aucune n'est verte** (mesures de la Phase 93) : U1 ordre config JSON ↔ transform sur `permissions` (R23) ; U2
  commande enregistrée lancée depuis le TUI (R24) ; U3 `experimental.idle` avant 2.4.4 (re-mesure de R22) ; U4 pouvoir de Code
  Mode : catalogue mesuré (scan du binaire 2.4.4 : outils d'espaces de noms `automation_*`, `worktree_*`, `artifact_*` exposés à Code
  Mode, tout appel de Code Mode passe par `execute.before` avec `codemode: true`, jamais exempté) mais le pouvoir réel d'un programme
  Code Mode sur `shell`/`write` reste non mesuré (R25) — d'où `execute` refusé par défaut ; U5 chemin relatif d'un agent : résolu
  contre le dossier de la session (`location.directory`), le cwd d'un agent après un déplacement de worktree reste non mesuré ; U6 `path` de skill fichier ou dossier pour un skill qui lit une annexe.
