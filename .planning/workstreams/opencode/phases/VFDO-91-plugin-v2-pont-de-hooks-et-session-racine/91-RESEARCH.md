# Phase 91: Plugin V2 — pont de hooks et session racine — Research

**Researched:** 2026-12-03 (nœud `plan-91`, `vf-coder`, mission `vf-dev-manager-oc-20261203`)
**Domain:** plugin OpenCode V2 (`setup(ctx)`), pont vers les gardes bash de VibeFlow
**Confiance:** HAUTE pour tout ce qui est marqué « mesuré » (OpenCode 2.4.4 réel, modèle gratuit
`opencode/deepseek-v4.1-flash-free`, n = 1) ; MOYENNE pour « lu dans les types » ; les inconnues sont nommées au §5.

Complète `research/MESURES-PRECOCES.md` (R1-R21, spike du 2026-12-03) sans le répéter. Les mesures M1-M8 ci-dessous
ont été jouées dans le bac à sable `/private/tmp/claude-501/s/138798430517/scratchpad/plan-91/` (lab `lab/`,
plugin témoin `lab/.opencode/plugins/vf-p91.js`, journal `m.jsonl`, sorties `run-*.json`), avec l'isolement du spike
(`oc-spike/env.sh` : HOME, XDG_*, `OPENCODE_DISABLE_CLAUDE_CODE=1`, `opencode run --standalone`).

## 1. Mesures nouvelles (exécutées)

| # | Question | Résultat | Preuve courte |
|---|---|---|---|
| M1 | Un shell enfant peut-il retrouver la **racine** sans réécrire sa commande ? | **OUI** par un index de session publié par le plugin | `execute.before` écrit `.vf-idx/<sessionID>` = racine ; le shell de l'enfant lit `cat .vf-idx/$OPENCODE_SESSION_ID` → `IDX=ses_…92547` (la racine), `SELF=ses_…hPQBYl` (l'enfant) |
| M2 | `session.hook("experimental.idle")` + `ctx.session.synthetic` : relance dans la même exécution ? | **OUI** | idle racine → `synthetic` admis → nouveau pas du modèle qui lit « GARDE-FIN… » (`run-a.json`) ; le processus n'est pas sorti après le 1er idle |
| M2b | Qui reçoit l'idle ? | **Racine ET enfants**, avec la liste `background` | idle enfant `background: []` ; idle racine `background:[{kind:"subagent", childSessionID, agent}]` pendant que l'enfant tourne |
| M3 | `ctx.agent.transform` peut-il **créer** un agent ? | **OUI** : `editor.update("reg-a", …)` sur un id absent le crée ; il part des permissions **par défaut** (`*:* allow` + `ask` sur `*.env`) | `got:true`, `perms:[{"*","*","allow"}, {read,*.env,ask}, …]`, `debug agents` liste `reg-a` |
| M3b | Piège : écraser `permissions` | `a.permissions = []` → plus aucune règle → `ask` partout → appel d'outil **rejeté** en non interactif (« cannot ask the user for permission ») | `run-b.json` (skill refusé) puis `run-c.json` (permissions laissées par défaut) : skill chargé |
| M3c | `ctx.skill.transform` + `editor.add({id,name,description,path,content})` | **OUI** ; le skill se charge, son corps = `content` ; le « Base directory » annoncé = **dirname(path)** → `path` doit viser le **fichier** `SKILL.md` (avec `path` = dossier, la base annoncée était le dossier parent) | `run-c.json` : `WORD=OTTER-91` |
| M4 | `session.hook("context")` : forme et effet | clés `sessionID, model, system, messages, options, agent, tools` ; `agent` = id de l'agent de la requête ; `ev.system.push({type:"text", text})` est **vu du modèle** ; déclenché à chaque requête, enfants compris | `TOKEN=PELICAN-91` répondu par `reg-a` (`run-b.json`) ; 12 outils : `edit, glob, grep, question, read, shell, skill, subagent, webfetch, websearch, write, execute` |
| M5 | Commande enregistrée par `ctx.command.transform` | `execute({sessionID, prompt:{text}, delivery})` reçoit **uniquement les arguments** (`"alpha beta"`, nom retiré) ; `delivery:"steer"` ; `ctx.session.prompt({sessionID,text})` relance bien le modèle. `opencode run "/cmd"` **n'interprète pas** les slash-commandes (le texte part tel quel) | `run-d.json`, `run-e.json` : `cmd.execute inv={"sessionID":…,"prompt":{"text":"alpha beta"},"delivery":"steer"}` |
| M6 | `ctx.app` | `{name:"cli", version:"2.4.4", channel:"latest"}` ; `ctx.options` = `{}` ; `ctx.location = {directory, project:{id, directory, canonical}}` ; `import.meta.url` = URL `file://` du plugin local | `m.jsonl` ligne `setup` |
| M7 | Un plugin sans `import "@opencode/plugin"` ? | **OUI** : `export default { id, setup(ctx) }` se charge (`Plugin.define` est l'identité, `plugin.js` : `return plugin`) | `plain setup ok v=2.4.4` |
| M8 | `agents.<id>.model` du JSON sur un agent créé par transform | **Fusionne** : `debug agents` rend `model` (JSON) + `system`, `description` (transform) | `reg-a` : `model: mimo-v2.6-flash-free`, `system` conservé |
| M9 | Forme des entrées d'outils | `read {path}` · `edit {path, oldString, newString}` · `write {path, content}` · `glob {pattern}` · `grep {pattern, path}` · `shell {command}` (chemins relatifs possibles) | `m.jsonl`, run `run-f.json` |

Journal de la sonde d'identité (extrait réel, `m.jsonl`) : `execute.before … tool:"shell", sessionID:"ses_dc280bc2bffeIVAbtABfPhQBYl",
agent:"p-child", root:"ses_dc280cd4cffe0wjP2CQdY92547"` — le plugin remonte `parentID` par `ctx.session.get({sessionID})`
(une récursion de 8 niveaux suffit, la profondeur max est 2).

## 2. Lu dans les types `@opencode/plugin` 2.4.4 (`deps/node_modules/@opencode/plugin/dist/promise/*.d.ts`)

- `Plugin = { id: string, setup(ctx): Promise<Cleanup|void> | Cleanup | void }`.
- Hooks session : `fork, prompt, context, compaction, generate, title, experimental.model.resolve, model.request,
  http.request, http.response, experimental.ws.*, retry, experimental.idle`. Le hook `experimental.idle` reçoit
  `{ sessionID, background: [...] }`, « n'a pas lieu après interruption, échec ou travail de contrôle seul » ; un
  message admis par le hook (synthétique) **s'exécute dans la même exécution** au lieu de laisser la session s'inactiver.
- `ctx.session` expose `get, create, prompt, synthetic, switchAgent, switchModel, command, interrupt, wait, context…`.
  `synthetic({sessionID, text, description?, metadata?, delivery?: "steer"|"queue", resume?})` ;
  `prompt({sessionID, text, files?, agents?, skills?, delivery?, resume?})` ; `switchAgent({sessionID, agent})`.
- `ctx.tool.hook("execute.before")` : `{tool, info?, codemode:boolean, sessionID, agent, messageID, id, input}` —
  `input` est **mutable** (les outils lisent la valeur après le hook) ; `throw` bloque.
- `ctx.shell.hook("create.before")` : `{command, cwd, timeout, shell, env}` (mutable), aucun `sessionID`.
- `AgentEditor` : `list, get, default, update(id, fn), remove` — **pas de `add`** (la création passe par `update`, M3).
  `Agent.Info` : `id, name, model?, request, system?, instructions?, description?, mode, hidden, color?, steps?, permissions[]`.
  `SkillEditor.add(Skill.Info{id, name, description?, autoinvoke?, path, content})`.
  `CommandEditor.add({name, description?, execute(input)})` : **exécuteur JS**, pas de gabarit Markdown.
- `SystemPart = {type:"text", text, cache?, metadata?}`.

## 3. Lu dans le dépôt (VibeFlow)

- **Contrat des hooks** (`docs/HOOKS-CONTRAT-SORTIE.md`) : un garde bloque soit par une décision JSON
  `hookSpecificOutput.permissionDecision: "deny"` (exit 0 : `guard-agent-write`, `guard-driver-lock`, `guard-file-size`,
  `guard-read-registres`, `guard-bash-registres`), soit par **exit 2** (Stop : `guard-planning-updated`,
  `guard-fin-de-geste`). `guard-driver-lock.sh` rend 17 si aucun interpréteur n'est joignable. Le stdout d'un hook
  SessionStart sorti en 0 est le contexte ; les diagnostics vont sur stderr.
- **Fermeture du preset `dev-audite`** (`bash plugin/_internal/resolve-preset.sh dev-audite`, mesuré) : 10 modules
  (`audit-architecture, conductor, consolidator, design-orchestrator, dev-orchestrator, infrastructure-audit,
  planning-core, skill-creator, software-architecture, validator`). Leurs `hooks/hooks.json` portent : PreToolUse **5**
  (`guard-agent-write` ← `Write` ; `guard-driver-lock` ← `Bash|Write|Edit` ; `guard-read-registres` ← `Read` ;
  `guard-bash-registres` ← `Bash` ; `guard-file-size` ← `Edit|Write`), SessionStart **22** (conductor 8, planning-core 4,
  consolidator 3, dev-orchestrator 6, infrastructure-audit 1), Stop **2** (`guard-fin-de-geste`, `guard-planning-updated`),
  PostToolUse 1 (`post-edit-reindex`), UserPromptSubmit 1 (`planning-task-context`), SessionEnd 1 (`archive`).
  Placeholders : `{{VF_SCRIPTS}}` (dossier des scripts, à plat), `{{VF_BASH}}` (bash résolu, forme exec avec `args`).
- **`guard-driver-lock.sh` ne lit AUCUNE variable d'environnement** : l'identité est `payload.session_id`
  (`guard-driver-lock.sh:1563`) ; règle 3 : `sid` dans `meta.session_ids` → allow ; sinon **deny** — y compris `sid` vide
  (`guard-driver-lock.sh:1665`, `held_by_other` l. 1072-1075, lab partitionné). « Id introuvable → refus » est donc **déjà**
  le comportement natif du garde dès que le verrou est vivant avec des `session_ids`.
- **`driver-lock.sh` lit `CLAUDE_CODE_SESSION_ID` à 3 endroits** : `new_generation` (l. 533, `acquire`/`takeover`),
  `reclaim` (l. 1135, refus `no-session-id` si vide), `recover` (l. 1285, journal). C'est la seule consommation d'identité
  de session côté script.
- **`guard-planning-updated.sh`** : sort 0 si `"stop_hook_active": true` (anti-boucle), un blocage au plus par session
  (marqueur `<session>.blocked`), exit 2 pour bloquer. **`guard-fin-de-geste.sh`** : lit `session_id` sur stdin
  (`:109`, sinon « non vérifiable »), ne fait rien hors dépôt armé par `.planning/.fin-de-geste-armed`, au plus 3 blocages
  de suite sans progrès, et a un mode `--snapshot` joué au SessionStart (même `session_id` attendu au Stop).
- **Surface G-2** (`scripts/check-gate-touche.sh`, 6 classes) : `plugin/conductor/scripts/tests/test-*.sh` (suites) et
  leurs `fixtures/` sont surveillées ; `driver-lock.sh` et `guard-*.sh` ne sont **pas** dans la surface (ni `check-*.sh`
  ni `scripts/hooks/`) mais toute suite nouvelle ou modifiée sous `plugin/conductor/scripts/tests/` exige le trailer
  `Gate-Touche:` dans un commit de la branche.
- **Suites existantes à garder vertes et inchangées** : `test-driver-lock.sh`, `test-driver-lock-ws.sh`,
  `test-driver-lock-phase.sh`, `test-driver-lock-consumers-ws.sh`, `test-driver-lock-phase-consumers.sh`,
  `test-guard-driver-lock.sh`, `test-guard-driver-lock-ws.sh`, `test-guard-driver-lock-phase.sh`,
  `test-check-guard-health.sh` (toutes sous `plugin/conductor/scripts/tests/`) ; T17 fige « acquire sans
  `CLAUDE_CODE_SESSION_ID` → `session_ids` vide » : le nouveau lecteur d'identité ne doit rien changer tant qu'aucune
  variable OpenCode ni `VF_SESSION_ID` n'est posée. Fixtures gelées : `fixtures/driver-lock-pre-e8771d9.sh`,
  `fixtures/guard-driver-lock-pre-cff1e2a.sh`.
- **Mémoire d'agent** : `<racine>/.claude/agent-memory/<id>/MEMORY.md` (`check-method-budget.sh:607`), budget
  `VF_MEMORY_INDEX_BUDGET_LINES`.

## 4. Conséquences de conception (alimentent `91-CONTEXT.md`)

1. L'identité de session racine se **publie** (index fichier), elle ne se réécrit pas dans la commande : la réécriture
   (mesurée R17) change le texte vu par tous les hooks aval (relais gsd-core compris) ; l'index laisse la commande
   intacte et un id non résolu devient un refus net.
2. Le garde de verrou n'a pas besoin de changer : le pont lui passe `session_id` = racine dans le payload (même contrat
   que Claude Code, où l'enfant PARTAGE le `session_id`).
3. La fin de tour se garde par `experimental.idle` (relance dans la même exécution), pas par un événement d'observation.
4. L'enregistrement des artefacts passe par les transforms (le canal `plugin add` ne livre qu'une référence de paquet) ;
   les permissions générées **s'ajoutent** aux défauts, jamais ne les remplacent.
5. Le plugin n'importe rien : `export default { id, setup }` ; toute la logique vit dans `lib/` en ESM pur, testable
   sous `node --test` avec un faux `ctx`.

## 5. Inconnues nommées (rien de tout cela n'est vert)

- **U1** Ordre d'application config JSON ↔ transform de plugin quand les deux touchent `permissions` (seul `model` a été
  mesuré, M8). → Phase 93, à ajouter aux mesures (R23).
- **U2** Exécution réelle d'une commande enregistrée par transform depuis le TUI (`execute` mesuré par
  `ctx.session.command`, pas depuis une saisie utilisateur). → Phase 93 (R24).
- **U3** `experimental.idle` sur 2.4.0-2.4.3 (mesuré sur 2.4.4 seulement). Le plugin déclare la dégradation s'il manque.
- **U4** L'outil `execute` (Code Mode) peut-il atteindre `shell`/`write` en contournant `execute.before` ? Le drapeau
  `codemode:true` laisse penser que les appels internes passent aussi par le hook ; non mesuré. → R25.
- **U5** Chemin relatif d'un `edit`/`write` : relatif à `ctx.location.directory` ou au cwd de l'agent (worktree déplacé
  par `worktree_*`) ? Le pont résout contre `ctx.location.directory` et le dit.
- **U6** `skill.add` : `path` fichier vs dossier (déduit de la « Base directory » mesurée, pas confirmé sur un skill
  qui lit un fichier annexe). → Phase 93.

## 6. Rejeu

```
source /private/tmp/claude-501/s/138798430517/scratchpad/oc-spike/env.sh
cd /private/tmp/claude-501/s/138798430517/scratchpad/plan-91/lab
python3 /private/tmp/claude-501/s/138798430517/scratchpad/oc-spike/bounded.py 120 out.json -- \
  /opt/homebrew/bin/opencode run --standalone --format json --agent p-root "Start."     # M1, M2
VF_NO_RELANCE=1 … --agent reg-a "…"                                                       # M3, M4, M8
VF_CMD_TEST=1  … --agent reg-a "say hi"                                                   # M5
```
