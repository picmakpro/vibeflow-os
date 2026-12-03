# Phase 90: Générateur d'artefacts OpenCode — Context

**Gathered:** 2026-12-03 (cadrage par `vf-coder`, mandat `plan-90` de `vf-dev-manager`, mission `vf-dev-manager-oc-20261203`)
**Status:** Prêt pour la planification
**Compartiment:** `opencode` — `--ws opencode` partout. Aucune question humaine posée : autonomie complète déléguée par
Willy (arbitrage Willy, `/vf-auto` session principale, 2026-12-03). Toute zone grise ci-dessous est tranchée sous un
identifiant `P90-D-xx` avec son motif et sa certitude (**mesuré** = exécuté pendant ce cadrage ou en `MESURES-PRECOCES.md` ·
**lu** = code ou doc lus · **déduit** · **à mesurer en 93**).

<domain>
## Frontière de la phase

Depuis les sources Claude du preset `dev-audite`, un générateur Node **déterministe** écrit et committe, dans un module
autonome `plugin/opencode/`, des agents, skills, commandes, références et scripts au format natif OpenCode V2. Un agent
primaire `vibeflow` (seul `mode: primary`, ≤ 300 lignes) compose les rôles head + manager ; tout le reste est un
`subagent` ; aucune chaîne de dispatch ne dépasse la profondeur 2. Deux gates rendent la sortie opposable : dérive
(sortie du générateur = `dist/` committé) et forme (`task` interdit, pas de `model`, un seul primaire, contrat de fin,
profondeur, marqueurs Claude résiduels déclarés). `check-artifact-fidelity.sh` gagne la cible `opencode`.

**Hors phase** (ne pas déborder) : plugin V2 et pont de hooks (91), `install.sh`, `/vf-init`, profils et `/vf-models`,
gate anti-clé, doc FR/EN, job CI (92), recette réelle (93). Les sources Claude du périmètre sont **lues, jamais écrites**
(OCED-10) ; les suites existantes restent vertes et inchangées.
</domain>

<decisions>
## Décisions de phase

### P90-D-01 — Périmètre exact (mesuré le 2026-12-03, base `7c2d38b5`, v2.76.0)

`bash plugin/_internal/resolve-preset.sh dev-audite` rend 10 modules : audit-architecture, conductor, consolidator,
design-orchestrator, dev-orchestrator, infrastructure-audit, planning-core, skill-creator, software-architecture,
validator. S'y ajoutent les dossiers hors module `installer` (skill `vibeflow-install`) et `commands`, plus deux scripts
posés à plat par l'engine : `_internal/lib/vf-portable.sh`, `_internal/runtime-cli-dispatch.sh`. Un test compare la liste
de modules de `generator/perimeter.json` à la sortie de `resolve-preset.sh dev-audite` (rouge si le preset bouge).

**12 agents sources.** « Générer les 12 agents » (OCED-02, SC1) s'entend : **12 sources couvertes, 9 fichiers générés**.
Huit sources donnent chacune un fichier du même identifiant : `vibeflow-conductor`, `vibeflow-validator`,
`skill-creator`, `vf-coder`, `vf-reviewer`, `vf-auditer`, `vf-crafter`, `vf-design-judge`. Quatre sources sont
**composées** dans l'agent primaire `vibeflow` (OC-D-04, OC-D-15) et n'existent plus comme agents : `vibeflow-head`,
`vf-dev-manager`, `vibeflow-design`, `vf-design-manager`. Leurs corps deviennent quatre fichiers de référence
(`dist/references/opencode-roles/{head,dev-manager,design-head,design-manager}.md`) chargés à la demande. Le manifeste
(`dist/manifest.json`) liste chaque source avec sa cible ou son `composedInto`. Un test exige 12 sources = 8 + 4, aucune
oubliée, aucune en double. Motif : un agent `vf-dev-manager` séparé coûterait un étage de profondeur (manager → coder →
gsd = 3). Écart assumé avec le texte du ROADMAP (« 12 agents ») : à signaler au manager, sans effet sur les exigences.

**17 skills** (dossier source → identifiant généré = champ `name`) : audit-architecture · vf-calibrate · vf-new-lab ·
vf-notify · vf-split-planning · vf-update (sous `conductor/skills/`) · consolidator · vf-design · vf-sketch · vf-auto ·
vf-dev · infrastructure-audit · `installer` → **`vibeflow-install`** · `planning-core` → **`vf-planning`** ·
skill-creator-workflow · skill-creator · software-architecture. Règle générale : le dossier généré porte le `name` du
frontmatter ; seuls deux dossiers sources diffèrent (mesuré : `installer`, `planning-core`) ; collision d'identifiants
= erreur. Exclus : cockpit, bundles métier (`business`, `content`, `growth`, `product`), `kpi-analyst`, `mobile-test*`,
statusline.

**13 commandes** : les 8 sources de `plugin/commands/` (vf-audit, vf-calibrate, vf-new-lab, vf-notify, vf-planning,
vf-split-planning, vf-update, vibeflow) et 5 **synthétisées** pour les skills `vf-*` sans commande source (`vf-auto`,
`vf-design`, `vf-dev`, `vf-sketch`) plus `vibeflow-install`. Motif : sous Claude un skill est aussi un `/slash` ; sous
OpenCode seul `.opencode/commands/` en crée un. Corps synthétisé : « Charge le skill `<id>` avec l'outil `skill`, puis suis-le.
Demande : $ARGUMENTS ». `agent: vibeflow` pour `vf-dev`, `vf-auto`, `vf-design` ; aucun `agent` pour les autres.

### P90-D-02 — Forme de l'agent primaire `vibeflow` (≤ 300 lignes, OC-D-15)

Corps **écrit à la main** dans `generator/templates/vibeflow.md` (visé : 190-240 lignes, plafond test 300), jamais obtenu
par concaténation des sources (216 + 250 lignes ne tiennent pas). Contenu imposé, dans cet ordre :
1. mission et Iron Laws condensées (head + manager) ;
2. carte d'intention courte (intention → qui porte : soi-même pour le cadrage/plan/état, `vf-coder` pour un commit, mission
   multi-étapes jouée **par lui** avec DAG et verrou de driver, juges en direct) ;
3. contrat de dispatch OpenCode : `subagent` asynchrone, lancer puis finir son tour, parallélisme, reprise par `sessionID`,
   aucun `TaskStop`, aucun réveil par message ; **OC-D-18** : seul `<background-result … state="completed">` vaut
   rapport final, lire l'attribut de la balise (jamais `metadata.state`), ignorer tout `report:` sous `state="running"` ;
4. règle « un rôle, pas un dispatch » : « head », « manager », `vf-dev-manager`… dans les références désignent **ses deux
   rôles** ; il ne se dispatche jamais lui-même et charge le rôle depuis `.opencode/references/opencode-roles/` ;
5. la table des références à lire **à la demande** (`read`), jamais recopiées : `opencode-roles/*`,
   `dev-orchestrator-references/{mission-flow,head-governance,mission-contracts,intent-routing,docs-flow,workstreams,
   ingestion-flow}.md`, `conductor-references/team-kernel.md`, `design-orchestrator-references/*` ;
6. garde-fous : question à l'utilisateur uniquement par lui (`question`), ADR-031, BOOT-04, ingestion jamais sans accord.
La description (`description:`) est écrite à la main, une ligne double-quotée, **sans `"` ni `\`** (contrainte
`check-description-fidelity.sh`). Elle est la seule description exemptée de la fidélité mot pour mot (agent composé).

### P90-D-03 — Topologie aplatie et règle d'élagage (OC-D-04, OC-D-15)

`generator/topology.json` déclare, par identifiant généré : `mode`, `hidden`, `steps`, `allow` (cibles `subagent`), et
`externals` = agents `gsd-*` + `general` (feuilles posées par gsd-core ou intégrées : `subagent * deny` mesuré, R15).
Niveaux : `vibeflow` 0 ; les 8 autres agents 1 ; externes 2. **Règle d'élagage** (calculée, jamais à la main) : l'allowlist
`Agent(...)` source est conservée si la cible est un externe ou un agent feuille ; une arête vers un agent qui dispatche
lui-même est **élaguée** et nommée au digest. Conséquence mesurée sur les sources : `vf-coder` perd `vf-reviewer` (la
revue est un nœud du primaire, le source le dit déjà) ; `vf-test-orchestrator` (hors périmètre) disparaît de
l'allowlist du manager. `general-purpose` devient `general`.

| id | mode | hidden | steps | `subagent` allow |
|---|---|---|---|---|
| `vibeflow` | primary | non | 300 | vf-coder, vf-reviewer, vf-auditer, vf-crafter, vf-design-judge, vibeflow-conductor, vibeflow-validator, skill-creator, general, gsd-advisor-researcher, gsd-phase-researcher, gsd-plan-checker, gsd-pattern-mapper, gsd-doc-verifier, gsd-doc-writer, gsd-doc-classifier, gsd-doc-synthesizer, gsd-roadmapper, gsd-integration-checker |
| `vibeflow-conductor` | subagent | non | 150 | vibeflow-validator, skill-creator, general |
| `vibeflow-validator` | subagent | non | 120 | — |
| `skill-creator` | subagent | non | 150 | — (facettes traitées par lui, séquentiellement : profondeur 3 sinon) |
| `vf-coder` | subagent | oui | 200 | general + les 18 `gsd-*` de sa source (hors `vf-reviewer`) |
| `vf-reviewer` | subagent | oui | 80 | gsd-code-reviewer |
| `vf-auditer` | subagent | oui | 80 | gsd-security-auditor |
| `vf-crafter` | subagent | oui | 120 | — |
| `vf-design-judge` | subagent | oui | 60 | — |

`steps` (valeurs de départ, motif : borne de boucle faute de `TaskStop`, à étalonner en 93) sont des **réglages**, pas
des faits. Un test construit le graphe depuis les permissions **générées** (règle « dernière correspondance gagne »),
calcule la profondeur maximale par agent et exige : max ≤ 2, tout agent atteignable à la profondeur 2 est une feuille,
aucun des 4 agents composés n'existe, `vf-crafter` et `vf-design-judge` sont atteignables à la profondeur 1.

### P90-D-04 — Dérivation `tools` / `disallowedTools` / `Agent(...)` → `permissions` V2 (OC-D-06, OC-D-17)

**Mesuré ce jour** (`opencode debug agents --standalone`, 2.4.4) : les règles de l'agent s'**ajoutent après** la base
`*:* allow` ; l'action `"*"` est conservée comme joker ; `steps`, `hidden`, `mode` sont lus. Format émis, une règle par
bloc `- action:/resource:/effect:`, ordre déterministe, `resource` double-quoté :

| Source | Règle(s) émise(s) |
|---|---|
| `tools:` absent (`AGENT.md`) | aucune base ; `subagent * deny` puis `allow` ciblés (P90-D-03) ; `question * deny` sur tout sous-agent |
| `tools:` présent | `* * deny`, puis `external_directory * allow` (le payload vit sous `~/.config/opencode`), puis une règle `allow` par action autorisée |
| Read / Glob / Grep / Bash | `read` / `glob` / `grep` / `shell` |
| Write, Edit | `edit` |
| Skill / AskUserQuestion / WebSearch | `skill` / `question` / `websearch` |
| `Agent(a, b)` | `subagent <id> allow` par cible conservée (après élagage) |
| `mcp__<serveur>__*` | action `<serveur>_*` |
| TaskStop, SendMessage | **aucune règle** : sans équivalent, perte déclarée au digest |
| `disallowedTools: Write, Edit` | `edit * deny`, puis **un seul** `edit .claude/agent-memory/<id>/** allow` (OC-D-12) |

**`task` n'est jamais émis** (OC-D-17, mesuré : `task * deny` n'a rien bloqué). Un gate refuse toute règle d'action `task`
dans `dist/agents/`. Le test d'effet final (OCED-04) est un **oracle indépendant** : il recalcule l'ensemble des actions
permises depuis le frontmatter source par une table propre au test, évalue les permissions générées (dernière règle qui
correspond, jokers `*` et `?`) sur l'univers {read, edit, glob, grep, shell, skill, question, websearch, webfetch,
subagent:<id>} et compare. Il doit rougir si on retire une règle, en ajoute une, ou inverse l'ordre.

### P90-D-05 — Frontmatter V2 émis (OC-D-06, OC-D-08)

Clés, dans cet ordre : `description`, `mode`, `hidden` (si vrai), `steps`, `permissions`. **Jamais `model`** (R8 mesuré :
le frontmatter écrase `agents.<id>.model`) ; jamais `name` (l'identifiant est le nom du fichier) ; jamais `tools`,
`permission`, `memory`, `effort`, `skills`, `omitClaudeMd`, `vf-*` : chacune est une **perte ou un transfert déclaré** au
digest (`memory` → hook `context` du plugin 91 ; `skills:` → préambule de corps ci-dessous ; `effort` → perdu, profil de
modèle ; `omitClaudeMd` → perdu, juges non isolés de `CLAUDE.md`). `description` est la **ligne source recopiée octet pour
octet** (pas de reformatage YAML : les sources passent déjà `check-description-fidelity.sh`, deux lectures identiques
exigées, dont une regex gsd-core qui ne dé-échappe rien). Le générateur lève une erreur si une description source n'est pas
sur une seule ligne. Préambule de corps pour `skills:` : « Skills à charger avec l'outil `skill` avant de répondre : a, b, c »
(lignes de commentaire YAML ignorées). Sortie : fin de ligne LF, un seul `\n` final.

### P90-D-06 — Réécriture du corps (OC-D-06, OCED-05) et exceptions ligne à ligne

S'applique aux `.md` des agents, skills (SKILL.md et annexes `.md`), commandes, références. **Jamais** aux scripts, JSON,
HTML, Python : copiés octet pour octet (P90-D-09). Règles ordonnées dans `generator/rules.json` (la première qui
correspond gagne, sur motif lisible) :
R1 `.claude/agents/<m>-references/` → `.opencode/references/<m>-references/` (un `.md` sous `agents/` deviendrait un agent) ·
R2 `.claude/agent-memory/` **conservé** (OC-D-12, lu par `check-method-budget.sh`) ·
R3 `${CLAUDE_CONFIG_DIR:-$HOME/.claude}` → `${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}` ; `$HOME/.claude/` et `~/.claude/` →
`$HOME/.config/opencode/` ; R4 `.claude/` → `.opencode/` ·
R5 `${CLAUDE_PLUGIN_ROOT[:-]}/<m>/scripts` → `${VF_OPENCODE_ROOT}/dist/scripts`, `/<m>/references` →
`/dist/references/<m>-references`, reste → `${VF_OPENCODE_ROOT}` (variable posée par le plugin 91, P90-D-16) ·
R6 `AskUserQuestion` → `question` · R7 `Task(`, `outil Task`, `via Task` → `subagent(`, `outil subagent`, `via subagent` ·
R8 `Agent(` (prose) → `subagent(` · R9 `SendMessage` → `fin-de-tour` · R10 `TaskStop` → `arrêt-de-tâche (sans objet sous OpenCode)` ·
R11 `PushNotification` → `notification` · R12 `claude -p` → `opencode run` · R13 `CLAUDE_CODE_SESSION_ID` → `VF_SESSION_ID` ·
R14 `vibeflow-head`, `vf-dev-manager`, `vibeflow-design`, `vf-design-manager` → `vibeflow`.
`CLAUDE.md` **n'est pas réécrit** (OpenCode le lit en repli natif sur `AGENTS.md`, et les gates le lisent) ; « Claude Code »
en prose descriptive non plus.

Un bloc standard `<!-- vf-opencode-notice -->…<!-- /vf-opencode-notice -->` (`generator/templates/notice.md`) est inséré
après le frontmatter des fichiers dont le texte source contenait un des jetons R7-R11 ou un nom de rôle R14 : il dit en
cinq lignes que « dispatch » = `subagent` asynchrone, qu'il n'y a ni réveil ni arrêt de tâche, et que « head/manager »
sont les deux rôles de `vibeflow`. Le bloc est exclu du comptage résiduel (déclaré par construction). Quatre skills liés
au **moteur d'installation ou au runtime Claude** reçoivent en plus `generator/templates/notice-engine.md` : `vibeflow-install`,
`vf-update`, `vf-calibrate`, `infrastructure-audit` (« décrit le moteur de l'édition Claude ; sous OpenCode l'installation
passe par `opencode plugin add` ; seules les parties conceptuelles s'appliquent »). Motif : les réécrire en silence
fabriquerait des procédures fausses. Limite déclarée au README du module.

**Comptage résiduel (OCED-05).** Jetons comptés : `.claude/` (hors `.claude/agent-memory/`), `~/.claude`, `$HOME/.claude`,
`CLAUDE_PLUGIN_ROOT`, `CLAUDE_CONFIG_DIR`, `CLAUDE_PROJECT_DIR`, `CLAUDE_CODE_SESSION_ID`, `AskUserQuestion`, `Task(`, `Agent(`,
`SendMessage`, `TaskStop`, `PushNotification`, `claude -p`. Un résidu n'est admis que s'il figure dans
`generator/exceptions.json` : `{path, line, tokens, motif}`, **une entrée par ligne**, `motif` non vide. Le réécrivain
**consomme** ce fichier (la ligne protégée reste telle quelle) et le gate de forme **vérifie** : chaque résidu est couvert,
chaque entrée correspond encore à une ligne réelle (entrée périmée = rouge). Règle de rédaction : on ne protège que ce qui
décrit le runtime Claude Code lui-même (`settings.json`, hooks Claude, plugin cache) ; tout chemin de lab ou de projet est
réécrit. Alarme (pas un gate) : plus de 60 entrées = régler une règle plutôt qu'allonger la liste.

### P90-D-07 — Disposition de `dist/` et contrat de matérialisation (à reprendre en 91/92)

```
plugin/opencode/dist/
  manifest.json             registre trié : sources, cibles, sha256, pertes déclarées, composedInto
  agents/<id>.md            9 fichiers
  skills/<id>/…             17 dossiers (SKILL.md réécrit, annexes .md réécrites, autres fichiers copiés)
  commands/<nom>.md         13 fichiers
  references/<m>-references/…   un dossier par module (récursif, hors tests) + references/opencode-roles/ (4)
  scripts/…                 à plat : scripts des 11 modules + vf-portable.sh + runtime-cli-dispatch.sh
```
Les chemins réécrits visent `.opencode/{agents,skills,commands,references,scripts}`. Le contrat posé pour 91/92 :
« `dist/{agents,skills,commands}` est enregistré par le plugin ; `dist/scripts` et `dist/references` sont matérialisés
sous `<racine>/.opencode/` (idempotent, par empreinte) ; `VF_OPENCODE_ROOT` = dossier du plugin ». `references/` évite
volontairement `agents/` (un sous-dossier y créerait des agents d'identifiant `x/y`, lu EXT §2).
**Amendement du 2026-12-03 (plan 90-03, hypothèse A-10, reprise de `vibeflow-update.sh` l. 3363-3376)** : pour les modules
dont le `SKILL.md` est à la racine (`planning-core`, `consolidator`, `infrastructure-audit`, `audit-architecture`,
`software-architecture`), leurs `references/` vont sous `dist/skills/<id>/references/` (les `SKILL.md` les citent en relatif) ;
`dist/references/<m>-references/` ne sert qu'aux modules à agents (`conductor`, `dev-orchestrator`, `design-orchestrator`).
Hors `dist/` : `hooks/` des modules Claude (91), `README`/`CHANGELOG`/`INSTALL` des modules, `rules/` de
`software-architecture` (copié sous `references/software-architecture-rules/`), index `gsd-*-index.md` (générés à
l'install du moteur : à régénérer par `/vf-init`, 92).

### P90-D-08 — Générateur : forme, déterminisme, manifeste

Node ESM sans dépendance (`"type": "module"`), `generator/cli.mjs` avec sous-commandes `generate [--out <dir>]
[--source-root <plugin>]`, `check-drift`, `verify [--dist <dir>]`, `convert <source.md> [--dist <dir>]` (digest par champ
sur stderr, corps converti sur stdout, pour le gate de fidélité). Bibliothèques `generator/lib/*.mjs` pures (entrée →
sortie, aucune lecture disque cachée). Déterminisme : listes triées par comparaison de code units (jamais `localeCompare`),
LF partout, aucun horodatage ni chemin absolu, mode exécutable repris de la source, JSON à indentation fixe, `manifest.json`
trié. Deux exécutions = mêmes octets (test). Aucun chemin de machine (`check-machine-paths.sh` balaie les fichiers suivis :
le manifeste n'écrit que des chemins relatifs au dépôt).

### P90-D-09 — Scripts et annexes : octet pour octet

`dist/scripts/` copie sans réécriture, mode compris, tous les fichiers de `plugin/<m>/scripts/` hors `tests/` des 11
modules, plus les deux scripts de l'engine. Collision de nom de base = erreur. Les `.claude/` qu'ils contiennent restent :
la paramétrisation par runtime est l'affaire de 91/92 (`driver-lock.sh`, `guard-driver-lock.sh`, `ensure-deps.sh`,
`gsd-run.sh`), jamais d'une réécriture aveugle d'ici. Les annexes de skills (`skill-creator/scripts/*.py`, `eval-viewer`)
sont copiées telles quelles ; leurs appels `claude -p` sont une limite connue (DEP §1 « partiel »), déclarée au README.

### P90-D-10 — Mémoire d'agent (OC-D-12) et question (R10)

Le champ `memory` disparaît du frontmatter ; le chemin `.claude/agent-memory/<id>/` reste celui que lit
`check-method-budget.sh`, et le plugin 91 injecte les 200 premières lignes. Côté permissions, seuls les juges ont besoin de
la règle `edit allow` sur leur dossier (P90-D-04). `question` est **refusée à tout sous-agent généré** (R10 : annulée sous
`opencode run`, TUI non mesuré ; matrice : « interdit aux workers ») ; l'interview d'un skill (`vf-new-lab`, `vf-calibrate`…)
se joue donc chargée par le primaire, et un conducteur lancé en sous-agent rend `human_needed`. Limite déclarée.

### P90-D-11 — Contrat de fin des sous-agents (OCED-07, OC-D-04)

`generator/templates/end-contract.md` est **ajouté en dernière position** du corps de chacun des 8 sous-agents. Il dit :
le dernier message est le rapport, bloc typé `{ "statut": "passed|gaps_found|human_needed|blocked", "findings": [...],
"noeuds_debloques": [...] }` en texte final, **aucun appel d'outil après lui** ; bloqué (question à poser, outil absent,
profondeur atteinte) → `blocked` ou `human_needed` puis fin de tour ; aucune question (`question` refusée), aucun message
attendu (pas de réveil). Test : les N dernières lignes non vides du fichier égalent le gabarit, et rien ne le suit.

### P90-D-12 — Gate de dérive (OCED-08)

`plugin/opencode/scripts/check-opencode-drift.sh` (enveloppe bash 3.2, ≤ 40 lignes) appelle `cli.mjs check-drift` :
régénère dans un dossier temporaire, compare à `dist/` **fichier par fichier et octet par octet, mode exécutable
compris**, et affiche une ligne `DERIVE <chemin>` par fichier divergent, absent ou en trop. Codes : 0 vert · 1 dérive ·
2 usage · 3 indéterminé (node absent, sources illisibles : jamais un vert). Vert sur l'état committé ; rouge sur une
retouche manuelle d'un fichier généré **et** sur une source modifiée sans régénération (la suite copie les modules du
périmètre dans un dossier jetable, y modifie une source, appelle le gate avec `--source-root`). Comparaison par `cmp -s`
et `comm`, jamais `diff` (proxifié sur ce poste).

### P90-D-13 — Gate de forme (`check-opencode-dist.sh`, OCED-03/04/06/07, OC-D-17)

Enveloppe sur `cli.mjs verify`. Refus nommés (un par ligne, fichier cité) : action `task` dans un `permissions` ·
`model` dans un frontmatter · autre qu'un seul `mode: primary` · primaire > 300 lignes · agent > 300 lignes · `steps` absent
ou non entier > 0 · `hidden` absent sur un agent `vf-internal` · contrat de fin absent ou non final · graphe de dispatch
hors profondeur 2 · skill > 500 lignes · résidu Claude non couvert / exception périmée · agent source sans cible ni
`composedInto` · motif de clé API (Venice, OpenRouter, Zhipu, DeepSeek, Moonshot : le gate anti-clé complet est en 92).
Chaque refus a une mutation rouge dans la suite.

### P90-D-14 — Fidélité cible `opencode` (OCED-09)

`check-artifact-fidelity.sh --target opencode <artefact.md>` : MODE=`opencode-generator`, verdict par champ sur le digest
rendu par `cli.mjs convert` (même patron que `adapter` : PRESERVED / MAPPED / DEGRADED / LOST). **Compare ensuite la
description de l'artefact source à celle de son homologue committé** dans `dist/` (agent, skill ou commande, trouvé par le
manifeste) : égalité de la ligne `description:` octet pour octet, sinon **exit 1** (`description DIVERGENTE`) — premier code 1
du gate hors `--check-judge-command`, documenté en en-tête. Artefact absent du manifeste (hors périmètre, ou source composée
sans homologue) : exit 3, stdout vide, stderr « non mesuré ». **Conséquence voulue** : le cas existant `T4` de
`test-check-artifact-fidelity.sh` (`--target opencode` sur une fixture `content-clarity-judge`, hors périmètre) reste vert
**sans qu'une ligne de test existant change** : il juge désormais « hors périmètre » au lieu de « cible inconnue », même exit
3, même stdout vide, même « non mesuré ». Le message de la ligne `case` est mis à jour (« codex, kimi et opencode »). Les
nouveaux cas sont un bloc **ajouté** en fin de suite ; le commentaire d'en-tête de `T4` n'est pas touché.
Verdicts déclarés : `name`/`description` PRESERVED · `tools`/`disallowedTools`/`Agent(…)`/`vf-internal` MAPPED (vers
`permissions`, `mode`+`hidden`) · `memory` DEGRADED (injection plugin) · `skills` DEGRADED (préambule) · `model`, `effort`,
`omitClaudeMd`, `vf-requires`, `vf-mcp-*` LOST (profil de modèle / sans équivalent). Un commit qui touche ce gate ou sa suite
porte `Gate-Touche: plugin/conductor/scripts/check-artifact-fidelity.sh — cible opencode (OCED-09)` (une ligne par chemin).

### P90-D-15 — Tests (OCED-10) : `node --test` + bash, bash 3.2

Premiers `node --test` du dépôt : `plugin/opencode/tests/*.test.mjs`. **Pour qu'ils tournent en CI sans toucher
`.github/workflows/ci.yml`** (pas de trailer G-2, pas de revue code owner), une suite bash
`plugin/opencode/tests/test-opencode-node-suites.sh` les lance (la découverte de `ci-shard-suites.sh` prend tout
`*/tests/test-*.sh`) : elle énumère `tests/*.test.mjs` par une boucle shell et passe la **liste explicite** à `node --test`
(compatible toute version de Node, pas de glob ni de dossier). Le job dédié de l'édition arrive en 92 (OCED-28). Contraintes
bash : macOS bash 3.2 (pas de `mapfile`, `readarray`, tableaux associatifs, `${v,,}` ; **jamais** `$(cat <<'EOF' … )` avec
apostrophe), `grep` → `/usr/bin/grep` ou `git -C … grep`, ensembles comparés par `comm`/`cmp -s`, zsh ne découpe pas `$var`
(aucune commande `verify` de plan ne s'appuie dessus), pas de `timeout` (borne Python), sondes écrites en fichier puis
`bash fichier`. Chaque garde a sa mutation rouge ; une fixture dense et un cas de linéarité pour le réécrivain (motifs
répétés : même taille, temps très différent selon la densité, mesuré sur ce poste).

### P90-D-16 — Variables de contrat avec le plugin 91

`VF_OPENCODE_ROOT` (dossier du plugin, injecté dans l'environnement des shells) ; `VF_SESSION_ID` (OC-D-16) remplace
`CLAUDE_CODE_SESSION_ID` dans les textes. Aucune des deux n'est lue par les scripts copiés en phase 90 (OC-D-16 les
paramètre en 91) : le générateur ne fait que nommer.

### P90-D-17 — Modules énumérés par les gates du dépôt (SC5, OCED-01) — mesuré sur copie jetable

Un faux `plugin/opencode/` (module.json, VERSION, 17 skills, agents, commandes) posé dans une copie du dépôt a donné :
`check-skills.sh --strict --skills-dir=plugin` rc 0 (45 SKILL.md jugés au lieu de 28, +16 avertissements dupliqués,
non bloquants) ; `check-instruction-budget.sh` rc 0, **inchangé** (découverte des agents à un niveau, socle de bootstrap
fixe de 20 fichiers) mais la découverte des SKILL.md est récursive : plafond 500 lignes applicable aux skills générés
(`skill-creator` source = 494 lignes : **aucun ajout de ligne** sur ce skill) ; `check-machine-paths.sh` rc 0 (jamais de chemin
absolu dans les fichiers générés) ; `check-version-sync.sh` rc 1 sur trois points, **à corriger dans la phase** :
compteur de modules (badge et texte « 19 modules » → 20, `README.md` et `README.fr.md`), compteur de suites (190 → 190 +
nombre de suites `*/tests/test-*.sh` ajoutées, réajusté par chaque plan qui en ajoute), triade `VERSION`/`module.json` du
nouveau module, et l'en-tête `> **Version** :` du README du module. `module.json` : `"proposable": false` (jamais proposé
par l'installeur Claude), `type` sans `doc-only`. `check-description-fidelity.sh` balaie tout `.md` à `description:` sous
`plugin/` : PyYAML absent sur ce poste → rc 3 INDÉTERMINÉ (jamais vert) ; la CI l'a. Le plan le rejoue quand PyYAML est
disponible et déclare sinon l'indéterminé. `check-agents.sh` énumère `plugin/*/agents` et `plugin/*/AGENT.md` à un niveau :
`dist/agents/` n'est pas vu (son manifeste de fraîcheur est périmé depuis le 2026-10-22 : défaut **préexistant**, hors phase).

### P90-D-18 — Mesures faites pendant ce cadrage (n = 1, OpenCode 2.4.4, bac à sable `…/scratchpad/plan-90/`)

`opencode debug agents` : règles d'agent ajoutées après la base ; action `*` conservée ; `steps: 12`, `hidden`, `mode`
lus. Un skill dont la `description` contient `: ` et une clé inconnue `vf-invocation: model` est **chargé et listé**
(`demo-skill`). `opencode run` n'a pas d'option `--command` en 2.4.4 : l'effet des commandes (clé `argument-hint`
comprise) **n'est pas mesuré** ; par prudence `argument-hint` est retiré des commandes générées (perte déclarée), seules
`description`, `agent` sont émises. À rejouer en 93.
</decisions>

<canonical_refs>
## Références canoniques

- `.planning/workstreams/opencode/DECISIONS.md` (OC-D-01..18, matrice, §5 profils, §6 mesures R1-R22) · `REQUIREMENTS.md`
  (OCED-01..10) · `ROADMAP.md` (Phase 90, SC1-5).
- `research/MESURES-PRECOCES.md` (R2, R4, R6, R7, R8, R9, R15, R16, R17) · `research/OPENCODE-EXTENSION.md` §2 (agents), §4
  (commandes), §5 (skills), §8 (permissions) · `research/VIBEFLOW-DEPENDANCES.md` §1, §3, §6.
- Modèle de convertisseur : `plugin/_internal/runtime-adapter/agent-to-codex.mjs` (parseur de frontmatter, digest par champ,
  garde `isMainModule` avec `realpathSync`). Gate à étendre : `plugin/conductor/scripts/check-artifact-fidelity.sh`
  (branche `adapter` l. 508-592 comme patron) et `plugin/conductor/scripts/tests/test-check-artifact-fidelity.sh` (T4, l. 799).
- Gates de contrainte : `scripts/check-version-sync.sh` (l. 58, 134), `plugin/conductor/scripts/check-instruction-budget.sh`
  (découvertes l. 143-215), `plugin/conductor/scripts/check-description-fidelity.sh`, `scripts/check-machine-paths.sh`,
  `scripts/ci-shard-suites.sh` (découverte des suites).
- Sources du périmètre : voir P90-D-01. Doctrine de profondeur : `plugin/conductor/references/team-kernel.md` §Marge de profondeur.
</canonical_refs>

<code_context>
## Code existant à connaître

- Aucun `node --test` dans le dépôt ; Node 24 en CI. `.gitattributes` force LF sur `*.sh/*.py/*.js/*.mjs/*.json`.
- Skills : frontmatter réel = `name`, `description`, `vf-invocation: model` (17/17). Commandes : `description`, `argument-hint`.
  Agents : `tools` absent sur les `AGENT.md` (heads) ; 5 agents `vf-internal: true` dans le périmètre (`vf-coder`,
  `vf-reviewer`, `vf-auditer`, `vf-crafter`, `vf-design-judge` ; les deux managers ne le déclarent pas, mesuré).
  `skill-creator/SKILL.md` fait 494 lignes et ne contient aucun jeton R7-R14 : il ne reçoit aucun bloc inséré.
- Références sous `agents/<module>-references/` à l'install Claude (`vibeflow-update.sh` l. 3371) ; scripts à plat sous
  `.claude/scripts/` ; `vf-portable.sh` et `runtime-cli-dispatch.sh` posés par l'engine (l. 2311-2410).
- `ensure-deps.sh:549` et `gsd-run.sh` sont figés sur Claude : hors phase (92).
</code_context>

<specifics>
## Découpe imposée au plan (5 plans, 4 vagues)

| Plan | Vague | Contenu | Exigences |
|---|---|---|---|
| 90-01 | 1 | Squelette du module (`package.json`, `VERSION`, `module.json`, `CHANGELOG.md`, `README.md`), compteurs de README (modules, suites), bibliothèques `generator/lib/{frontmatter,rewrite,permissions,fsutil}.mjs`, `rules.json`, `topology.json`, `perimeter.json`, suite bash enveloppe `node --test`, tests unitaires | OCED-01, OCED-03 (clés), OCED-04 (dérivation), OCED-05 (règles), OCED-10 |
| 90-02 | 2 | Conversion des agents : `lib/agents.mjs`, `templates/{vibeflow.md,end-contract.md,notice.md}`, rôles-références, graphe de dispatch, tests d'effet final, de profondeur, du primaire ≤ 300, du contrat de fin | OCED-03, 04, 06, 07 |
| 90-03 | 2 | Skills, commandes, références, scripts : `lib/{skills,commands,assets}.mjs`, `templates/notice-engine.md`, tests | OCED-02, 05 |
| 90-04 | 3 | Orchestration (`cli.mjs`, `build.mjs`, manifeste), **génération et commit de `dist/`**, `exceptions.json`, tests de bout en bout (déterminisme, comptes 9/17/13, aucun hors-périmètre, aucune empreinte source modifiée) | OCED-02, 05, 06 |
| 90-05 | 4 | Gates `check-opencode-drift.sh` et `check-opencode-dist.sh`, leurs suites bash à mutation, cible `opencode` de `check-artifact-fidelity.sh` et bloc de suite ajouté, compteurs de suites, rejeu des suites existantes | OCED-08, 09, 10, 01 |

Chaque plan garde `check-version-sync.sh` vert (compteurs de README réajustés par le plan qui ajoute module ou suite).
Les plans 02 et 03 ont des `files_modified` disjoints. Commits par pathspec, trailer `Gate-Touche:` sur tout commit qui
touche un `check-*.sh` ou sa suite (un chemin par trailer).
</specifics>

<deferred>
## Reporté (hors phase 90)

- Matérialisation de `dist/scripts` et `dist/references` sous `.opencode/`, injection de `VF_OPENCODE_ROOT`, de
  `VF_SESSION_ID` et de la mémoire d'agent, remplacement des `.claude/` des scripts par un repli runtime : 91.
- Régénération des index `gsd-skills-index.md` et `gsd-capabilities-index.md` au premier `/vf-init`, profils de modèles,
  `/vf-models`, gate anti-clé complet, job CI de l'édition, doc FR/EN : 92.
- Mesure de l'effet des commandes générées (`argument-hint`, `agent:`), de `question` en TUI, de la clé `vf-invocation` sur
  un chargeur réel, étalonnage des `steps` : 93.
- Re-ciblage d'`infrastructure-audit` et de `skill-creator` (`claude -p`) sur OpenCode : hors jalon (REQUIREMENTS).
</deferred>

---
*Phase: 90-generateur-d-artefacts-opencode — contexte rédigé le 2026-12-03*
