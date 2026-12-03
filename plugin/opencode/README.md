# opencode — Édition OpenCode V2 de VibeFlow

> Module autonome qui porte VibeFlow sur OpenCode. Un générateur Node déterministe lit les sources Claude du
> preset `dev-audite` (lues, jamais écrites) et produit des agents, skills, commandes, références et scripts au
> format natif OpenCode V2, **générés et committés** sous `dist/`. Il s'installe par `opencode plugin add`,
> jamais par l'installeur Claude (`"proposable": false`).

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

## Régénération obligatoire

Toute modification d'une source du périmètre impose `npm --prefix plugin/opencode run generate` dans la même PR : le
gate de dérive rougit sinon.

## Gates

- `bash plugin/opencode/scripts/check-opencode-drift.sh` (`npm --prefix plugin/opencode run check:drift`) : la sortie du
  générateur égale `dist/`, octet et mode ; codes 0 vert, 1 dérive (`DERIVE <chemin>`), 2 usage, 3 indéterminé.
- `bash plugin/opencode/scripts/check-opencode-dist.sh` (`npm --prefix plugin/opencode run check:dist`) : forme de `dist/` ;
  18 refus nommés (`task`, `model`, `primaire`, `primaire-lignes`, `agent-lignes`, `steps`, `hidden`, `contrat-fin`,
  `profondeur`, `skill-lignes`, `permission-effet`, `dispatch-role`, `chemin-actif`, `chemin-donnee`, `residu`, `exception-perimee`, `source-sans-cible`, `cle-api`),
  lignes `REFUS <code> <chemin> — <détail>` ; mêmes codes de sortie. `permission-effet` relit les permissions écrites
  dans `dist/agents/*.md`, évalue leur **effet final** (dernière règle gagnante) sur un univers d'actions et de
  ressources et le compare à l'effet attendu depuis la source : un juge (`disallowedTools: Write, Edit`) refuse
  `edit` partout, l'autorise sur son seul dossier mémoire `.claude/agent-memory/<id>/**` et le refuse sur celui d'un
  autre agent. `dispatch-role` refuse tout `subagent(vibeflow)` ou `subagent(<rôle composé>)` dans les textes : un rôle composé
  (`vibeflow/head`, `vibeflow/dev-manager`, `vibeflow/design-head`, `vibeflow/design-manager`) est une bascule de rôle du
  primaire, jamais un agent à lancer. `chemin-actif` refuse `.opencode/scripts`, `.opencode/references` et
  `.opencode/memory` dans les textes ; `chemin-donnee` exige que tout chemin cité pour `archive.allowlist` soit celui que
  lit `dist/scripts/archive.sh` (et refuse si ce chemin par défaut est illisible : jamais un vert par une vérification
  plus faible).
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
- **Mémoire d'agent** : les 200 premières lignes de `.claude/agent-memory/<id>/MEMORY.md` sont injectées ; au-delà, une ligne
  déclare la perte (D-37-2). L'agent primaire `vibeflow` lit les quatre rôles qu'il compose (`vibeflow-head`, `vf-dev-manager`,
  `vibeflow-design`, `vf-design-manager`, table `DEFAULT_ALIASES`), surchargeable par l'option `memoryAliases`.
- **Hooks non pontés** : PostToolUse `post-edit-reindex.sh`, UserPromptSubmit `planning-task-context.sh` et SessionEnd
  `archive.sh` ne le sont pas en v1 (P91-D-14) : la réindexation, le contexte de tâche et l'archivage sont dégradés, la discipline
  (gardes bloquantes) est intacte. Ils figurent dans `bridge/hooks-bridge.json` avec leur motif.
- **Identité de session** : le plugin publie un index de sessions (`<dossier commun git>/vf-opencode/sessions`) et pose
  `VF_SESSIONS_DIR` dans chaque shell ; `driver-lock.sh` résout la **racine** (`VF_SESSION_ID`, puis `OPENCODE_SESSION_ID` par
  l'index, puis `CLAUDE_CODE_SESSION_ID`) et refuse `acquire`/`takeover` si elle reste introuvable ; `guard-driver-lock.sh` est
  inchangé et reçoit la racine par `payload.session_id`. `VF_SESSION_ID` n'est **pas** posé dans les shells (l'événement
  `create.before` n'a pas de `sessionID`, R17, P91-D-06). **R13 tel que livré** : les textes générés citent `OPENCODE_SESSION_ID`
  (OC-D-19), que `driver-lock.sh` résout en racine ; limite résiduelle : seul `driver-lock.sh` sait lire l'index, un autre script
  ou une commande qui lit `$OPENCODE_SESSION_ID` obtient l'identifiant de **sa propre** session (un enfant), pas celui de la racine.
- **Variables posées** dans chaque shell (`shell.hook("create.before")`) et pour chaque script ponté (P91-D-17) : `VF_SESSIONS_DIR`,
  `VF_OPENCODE_ROOT` et `VF_PLUGIN_ROOT` (le dossier du module installé — aucune matérialisation de `dist/` sous `.opencode/`),
  `VF_RUNTIME=opencode`. Les scripts pontés reçoivent en plus `CLAUDE_CODE_SESSION_ID` et `VF_SESSION_ID` = racine.
- **Racine du plugin pour les agents** : un agent ne peut pas lire `${VF_OPENCODE_ROOT}` dans un chemin passé à l'outil de
  lecture ; le hook `context` injecte donc, à chaque requête (racine comme enfant), une ligne `VF_OPENCODE_ROOT=<chemin absolu>`
  que l'agent substitue (OC-D-21).
- **Refus par défaut** : délai d'une garde 15 s (option `guardTimeoutMs`), interpréteur (option `bash`), script absent, sortie
  illisible, `ask` (aucun humain dans la boucle d'un worker), code de sortie inattendu (dont 17) ou erreur interne du pont :
  l'outil est refusé avec un message `VF-GARDE [...]` et sa réparation. Une table de pont illisible refuse tout outil. Un script de
  démarrage en échec n'arrête rien : une ligne `[vf-hook <script>] échec : …` entre dans le contexte. Une garde de fin qui affiche du
  texte brut sur exit 0 produit une note de « sortie illisible », pas une relance.
- **Gardes copiées octet pour octet** (P90-D-09) : elles visent les chemins de l'édition Claude (`guard-agent-write` surveille
  `.claude/agents/`, les registres sont sous `.claude/memory/`) ; leur paramétrage par runtime n'est pas fait en Phase 91.
- **Champs d'outil non mesurés** : `offset`/`limit` de `read` et `replaceAll` d'`edit` sont transmis s'ils existent (M9 n'a vu que
  `path`) ; `codemode: true` n'exempte aucun garde.
- **Inconnues, aucune n'est verte** (mesures de la Phase 93) : U1 ordre config JSON ↔ transform sur `permissions` (R23) ; U2
  commande enregistrée lancée depuis le TUI (R24) ; U3 `experimental.idle` avant 2.4.4 (re-mesure de R22) ; U4 pouvoir de Code
  Mode sur `shell`/`write` hors `execute.before` (R25) ; U5 chemin relatif d'un agent déplacé par `worktree_*` (résolu contre le
  dossier du projet) ; U6 `path` de skill fichier ou dossier pour un skill qui lit une annexe.
