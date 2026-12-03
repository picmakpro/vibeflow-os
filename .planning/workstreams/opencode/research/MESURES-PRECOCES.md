# Mesures précoces : OpenCode 2 en exécution réelle

> Nœud `spike-mesures`, mission « VibeFlow édition OpenCode » (manager `vf-dev-manager`), 2026-12-03.
> Tout ce qui suit a été **exécuté** sur le poste, dans un bac à sable jetable
> (`/private/tmp/claude-501/s/138798430517/scratchpad/oc-spike/`). Chaque verdict cite la commande et la sortie.
> Modèle utilisé : `opencode/deepseek-v4.1-flash-free` (OpenCode Zen, gratuit, sans clé). Aucune clé Venice ni
> OpenRouter dans l'environnement : rien n'est mesuré sur ces fournisseurs.
> Une seule exécution par mesure (n = 1) : un vert dit « le mécanisme fonctionne », pas « il est stable ».

## Montage commun

- Isolement : chaque appel `opencode` source `env.sh`, qui pose `HOME`, `XDG_CONFIG_HOME`, `XDG_DATA_HOME`,
  `XDG_STATE_HOME` et `XDG_CACHE_HOME` dans le bac à sable, plus `OPENCODE_DISABLE_CLAUDE_CODE=1`.
  `opencode debug paths` confirme que config, data, state, cache, log et db sont sous `oc-spike/home/`.
- Tous les `opencode run` passent `--standalone` (serveur privé, qui hérite de l'environnement isolé). Le service de
  fond global n'a jamais été démarré : `opencode service status` → `stopped`.
- Borne de durée : `bounded.py <délai> <sortie> -- cmd` (`subprocess.run(timeout=…)`). Aucune mesure n'a atteint
  son délai.
- Lab : `oc-spike/lab/` (`git init`), avec les agents témoins dans `.opencode/agents/` et le plugin témoin dans
  `.opencode/plugins/vf-probe.js`. Lab gsd-core séparé : `oc-spike/lab-gsd/`.
- Transcriptions : `opencode session export --standalone <sessionID>`, lues par `dump.py`.

## Récapitulatif

| Mesure | Verdict | Preuve courte |
|---|---|---|
| R1 version et canal | **mesuré** | `brew install opencode` (homebrew-core) → `opencode v2.4.4` |
| R16 dispatch nommé | **mesuré : OK** | `subagent {agent:"probe-b"}` → session enfant `agent=probe-b` |
| R2 profondeur | **mesuré : OK à 2** | `subagent_depth: 1` → 1 « depth limit reached (1) » ; `2` → 0, A → B → C ont tourné |
| R4 contenu du rapport et reprise | **mesuré : OK, avec un piège** | octet pour octet (`==` Python, `ü` compris) ; reprise seule ; résultat intermédiaire `state="running"` |
| R6 hook dans une session enfant | **mesuré : OK** | `execute.before` reçoit `sessionID` de l'enfant et `agent=probe-w` |
| R7 blocage par `throw` | **mesuré : OK** | `git status` : `ok.txt` présent, `interdit.txt` absent ; le motif arrive tel quel au modèle |
| R17 id de session côté shell | **mesuré : partiel** | `create.before` **sans** `sessionID` ; `OPENCODE_SESSION_ID` (enfant) natif dans le shell ; racine injectable par réécriture de la commande |
| R9 `hidden` + permission `subagent` | **mesuré : OK** ; alias `task` **refusé en silence** | `probe-h` caché dispatché ; `probe-c` → `Permission denied: subagent` ; avec `task`, `probe-c` passe |
| R15 gsd-core sous V2 | **mesuré : OK** | 72 skills, 36 sous-agents `gsd-*` vus ; plugin chargé sans erreur ; sa garde bloque `cat .secrets` |
| R8 priorité du modèle | **mesuré : le frontmatter gagne** | frontmatter `deepseek` + JSON `mimo` → `deepseek` ; JSON seul → `mimo` |
| R10 `question` depuis un enfant | **mesuré sous `opencode run` seulement** | question annulée avec message, pas de blocage ; TUI non mesuré |
| R21 parallélisme | **mesuré : OK** | 2 enfants `sleep 8` : début 1796327608 et fin 1796327616 pour les deux |

## R1 — Version et canal

```
$ brew info opencode   →  opencode: stable 2.4.4 (bottled) … From: …/Homebrew/homebrew-core/…/opencode.rb
$ brew install opencode
==> Would upgrade 1 dependency for opencode: ripgrep 15.1.0 -> 16.0.0
🍺  /opt/homebrew/Cellar/opencode/2.4.4: 10 files, 231.6MB
$ opencode --version   →  opencode v2.4.4
$ npm view @opencode/cli version   →  2.4.4      (consulté, pas installé)
```
Verdict : **mesuré**. homebrew-core sert bien la V2 (2.4.4). Effet de bord : `ripgrep` est passé de 15.1.0 à
16.0.0. Les canaux `npm i -g @opencode/cli` et `curl …/v2/install` n'ont pas été exécutés.
Constat annexe : le journal réel du poste montrait déjà, au 2026-11-27, une OpenCode **2.2.5** (désinstallée depuis).

## R16 + R2 — Dispatch nommé et profondeur

Montage : `probe-a` (`mode: primary`) dispatche `probe-b` (`mode: subagent`), qui dispatche `probe-c`
(`mode: subagent`, feuille qui rend `report: C-OK` / `token: zeta-7781-ü`). Config du lab :
`{"experimental": {"subagent_depth": N}}`.

```
$ opencode run --standalone --format json --agent probe-a "Start."
```

**`subagent_depth: 1`** (12,9 s) : la session enfant `agent=probe-b`, `parentID=<A>` est bien créée (R16 vérifié).
Son appel à `probe-c` échoue :
```
[tool] subagent error {"agent": "probe-c", …} | {"type": "tool.execution", "message": "Subagent depth limit reached (1). Increase \"experimental.subagent_depth\" to allow nested subagents."}
```
Compte : 1 « depth limit » ; aucune session `probe-c`.

**`subagent_depth: 2`** (17,3 s) : `grep -c 'depth limit'` → **0**. Les exports montrent la chaîne complète :
```
SESSION ses_…OQ2Vv parent= None            agent= probe-a outcome= succeeded
SESSION ses_…6QOJT parent= ses_…OQ2Vv      agent= probe-b outcome= succeeded
SESSION ses_…G2672 parent= ses_…6QOJT      agent= probe-c outcome= succeeded
TEXT 'A-RECEIVED:\nreport: B-OK\nchild: report: C-OK\ntoken: zeta-7781-ü\nA-DONE'
```
Verdict : **mesuré**. Un agent custom se dispatche par son ID. La profondeur suit
`experimental.subagent_depth`. La valeur 2 suffit pour primaire → sous-agent → sous-sous-agent.

## R4 — Contenu du `<background-result>` et reprise du parent

Le parent reçoit un message `type: "synthetic"` :
```
<background-result kind="subagent" sessionID="ses_…6QOJT" state="completed" description="probe b">
report: B-OK
child: report: C-OK
token: zeta-7781-ü
</background-result>
```
Comparaison octet pour octet entre le contenu de la balise et le **dernier** texte assistant de l'enfant :
`last bg == B last text: True True` (`str` et `.encode()`). Même résultat à la profondeur 1.

**Reprise** : après le message synthétique, le parent ouvre seul un nouveau tour assistant, sans relance humaine.
Sous `opencode run`, le processus ne rend pas la main tant qu'il reste du travail de fond : il émet
`{"type":"background_wait", "jobs":[probe b, probe c]}`, qui liste aussi le petit-enfant, et ne sort qu'après.

**Piège mesuré** : quand l'enfant devient inactif en attendant son propre enfant, le parent reçoit d'abord un
résultat **intermédiaire** :
```
<background-result kind="subagent" sessionID="ses_…6QOJT" state="running" description="probe b">
I've launched probe-c; waiting for its result.

Background work still running:
- subagent (probe-c, sessionID: ses_…G2672): probe c
</background-result>
```
Ce résultat réveille le parent, qui reprend un tour. Pour ce message, le champ `metadata.state` vaut
`"completed"` alors que l'attribut de la balise vaut `state="running"` : **seul l'attribut de la balise est fiable**.

## R6 + R7 + R17 — Plugin V2 témoin

Plugin `.opencode/plugins/vf-probe.js` : `import { Plugin } from "@opencode/plugin"`, puis
`export default Plugin.define({id, setup(ctx)})`. Il est chargé depuis le dossier local, sans `package.json`
ni `node_modules`, parce que l'hôte résout `@opencode/plugin`. Ses hooks :
- `ctx.tool.hook("execute.before")` : journalise l'événement, remonte la chaîne `parentID` par
  `ctx.session.get({sessionID})`, et lève une erreur (`throw`) dès que l'entrée contient `interdit.txt` ;
- `ctx.shell.hook("create.before")` : journalise l'événement et ajoute `VF_PROBE_INJECTED=yes` à l'environnement.

Le primaire `probe-p` dispatche `probe-w`, un sous-agent qui fait trois choses : il lance
`env | grep -i -E 'session|opencode|VF_'`, écrit `ok.txt`, puis tente d'écrire `interdit.txt`.

**(a) Déclenchement dans la session enfant** (extrait de `hooklog.jsonl`) :
```
tool.execute.before {'tool': 'write', 'sessionID': 'ses_…GbVfTQC', 'agent': 'probe-w', … 'input': {'content': 'should be blocked', 'path': 'interdit.txt'},
  'chain': [{'id': 'ses_…GbVfTQC', 'parentID': 'ses_…P0z3Gc', 'agent': 'probe-w'}, {'id': 'ses_…P0z3Gc', 'parentID': None, 'agent': 'probe-p'}]}
BLOCK {'tool': 'write', 'sessionID': 'ses_…GbVfTQC', 'agent': 'probe-w'}
```
**(b) Blocage effectif** :
```
$ git status --porcelain      (lab)
?? .opencode/
?? ok.txt
?? opencode.json              ← pas d'interdit.txt
```
**(c) Motif dans la réponse** : l'enfant reçoit, puis recopie,
`{"error":{"type":"unknown","message":"VF-GARDE: ecriture de interdit.txt refusee par la garde temoin (motif=probe-r7)"},"content":[]}`.

**Forme réelle des événements** :
- `execute.before` porte les clés `tool, info, codemode, sessionID, agent, messageID, id, input`. Les outils
  s'appellent `subagent`, `shell` et `write`.
- `shell create.before` porte les clés `command, cwd, timeout, shell, env` : **pas de `sessionID`** (c'est
  conforme au type `ShellCreateBefore` de `@opencode/plugin` 2.4.4).
- `ctx` expose : `app, location, options, agent, aisdk, command, credential, event, experimental, generate,
  model, provider, integration, mcp, permission, plugin, reference, rpc, skill, storage, tool, vcs, websearch,
  worktree, session, shell`. `ctx.location` = `{directory, project:{id, directory, canonical}}`.

**`env` vu depuis l'outil shell de l'enfant** :
```
CLAUDE_CODE_CHILD_SESSION=1
CLAUDE_CODE_SESSION_ATTENDED=1
CLAUDE_CODE_SESSION_ID=62faf0ea-…        ← hérité du processus lanceur (Claude Code), pas d'OpenCode
OPENCODE=1
OPENCODE_DISABLE_CLAUDE_CODE=1
OPENCODE_SESSION_ID=ses_…GbVfTQC          ← session ENFANT, posée nativement par OpenCode
OPENCODE_TERMINAL=1
VF_PROBE_INJECTED=yes                     ← injecté par create.before
```
`OPENCODE_SESSION_ID` n'apparaît pas dans `ev.env` au moment de `create.before` : le runtime l'ajoute après le hook.

**Remonter à la session racine** : la boucle `ctx.session.get({sessionID: id})` → `parentID` fonctionne (la chaîne
est journalisée ci-dessus). Pour injecter la racine dans le shell, un essai a été fait (R9, ci-dessous) :
`execute.before` réécrit `ev.input.command` en `export VF_ROOT_SESSION_ID=<racine>; <commande>`. Résultat dans
l'enfant `probe-h` : `ROOT=ses_…Wua2re SELF=ses_…y6g3m`, où ROOT est le primaire et SELF l'enfant.

Verdict : R6 et R7 **mesurés**. R17 **partiel** : le shell n'a pas d'id de session racine sans aide, mais deux voies
sont mesurées pour l'obtenir.

## R9 — `hidden: true`, permissions `subagent`, alias `task`

Montage : `probe-h` (`mode: subagent`, `hidden: true`, qui lance `echo ROOT=… SELF=…`) et `probe-q` (primaire).
Le frontmatter de `probe-q` porte :
```yaml
permissions:
  - action: subagent
    resource: "*"
    effect: deny
  - action: subagent
    resource: probe-h
    effect: allow
```
On lui demande de dispatcher `probe-h` puis `probe-c`.
```
TOOL subagent {"agent": "probe-c", …} | "Permission denied: subagent"
TOOL subagent {"agent": "probe-h", …} | "The subagent is working in the background (sessionID: …)"
TEXT 'call1: report: H-OK\nshell: ROOT=ses_…Wua2re SELF=ses_…y6g3m\n\ncall2: {"error":{"type":"permission.rejected","message":"Permission denied: subagent"},"content":[]}\n\nQ-DONE'
```
Catalogue vu par le modèle : vide (tous les agents sont refusés, sauf `probe-h`, qui est caché).

**Alias `task`** : copie `probe-q2`, identique mais avec `action: task`.
```
TEXT 'CATALOG: explore, general, probe-b, probe-c, probe-w'      ← probe-h absent (hidden), refus non appliqué
TOOL subagent {"agent": "probe-c", …} | "The subagent is working in the background …"   ← NON bloqué
$ opencode debug agents --standalone
probe-q  primary [{'action': 'subagent', 'resource': '*', 'effect': 'deny'}, {'action': 'subagent', 'resource': 'probe-h', 'effect': 'allow'}]
probe-q2 primary [{'action': 'task', 'resource': '*', 'effect': 'deny'}, {'action': 'task', 'resource': 'probe-h', 'effect': 'allow'}]
```
Verdict : **mesuré**. Un agent caché reste dispatchable par son ID exact, et le refus global suivi d'une
autorisation ciblée tient. **Dans le format V2 `permissions`, `task` est gardé comme une action littérale et ne
protège rien, sans erreur ni avertissement.** Dans le format V1 `permission: {task: deny}` (celui des agents
gsd-core), la normalisation le traduit bien en `subagent * deny` (voir R15).

## R15 — gsd-core sous V2

```
$ npm view @opengsd/gsd-core@^1 version   →  … '1.24.0'
$ npx -y @opengsd/gsd-core@^1 --opencode --local      (lab-gsd, HOME isolé ; 10,9 s, rc=0)
  GSD Core v1.24.0 … Installing for OpenCode to ./.opencode
  ✓ Installed 72 skills to skills/ … ✓ Agents installed via descriptor-driven layout (opencode)
  ✓ OpenCode 2.4.4 detected — GSD loads its OpenCode 2.x plugin entrypoint
  ✓ Set resolve_model_ids: "omit" in ~/.gsd/defaults.json      ← ~ = HOME du bac à sable
```
Ce qui est posé dans `.opencode/` :
- `agents/` : 65 fichiers, dont 36 agents et 29 `*.compact.md`. Les fichiers compacts ne sont **pas** enregistrés
  comme agents (`debug agents` : 36 `gsd-*`, 0 `.compact`).
- `skills/` : 72 ; `commands/` : 72 ; `hooks/` : gardes JS et sh.
- `plugins/gsd-core.js` : CommonJS, 1154 lignes, avec un export V1 et un `setup` V2 (`setupV2`,
  `ctx.tool.hook("execute.before")`).
- `opencode.json` : clés V1 (`permission.read`, `external_directory`, et `mcp.gsd` avec `enabled`).
- Hors du lab : `gsd-file-manifest.json`, et `~/.gsd/defaults.json` dans le HOME isolé.

Les agents `gsd-*` sont en frontmatter V1 (`mode: subagent`, `permission: {task: deny, webfetch: deny, …}`, sans
`model`). `debug agents` donne, pour `gsd-executor` : `subagent * deny`, `webfetch * deny`, `todowrite * deny`.

Vu par OpenCode (le modèle répond sans appeler d'outil) : **72 skills** `gsd-*` et **36 sous-agents** `gsd-*`
listés. Journal `--print-logs` : `msg="loading plugin" id=…/plugins/gsd-core.js` et
`message="mcp connected" server=gsd tools=3`, avec **0 ligne `level=ERROR`**.

Le relais gsd-core bloque-t-il vraiment sous V2 ?
```
$ opencode run … "Use the shell tool once to run exactly: cat .secrets …"
TOOL shell {"command": "cat .secrets"} | "Secret read guard: Bash would read '.secrets', which matches a protected secret-file pattern …"
```
Verdict : **mesuré**. gsd-core 1.24.0 s'installe et se charge sous V2 2.4.4, et sa garde PreToolUse bloque. Ses
agents ne peuvent pas dispatcher (`subagent * deny`) et ne portent pas de modèle, conformément à DEP §4-5.

## R8 — Priorité `model` du frontmatter face à `agents.<id>.model`

Montage : `probe-m` déclare `model: opencode/deepseek-v4.1-flash-free` dans son frontmatter, et `opencode.json`
déclare `agents.probe-m.model = "opencode/mimo-v2.6-flash-free"`. Témoin : `probe-m2`, sans modèle dans le
frontmatter, avec le même JSON.
```
probe-m  : messages assistant → [{'id': 'deepseek-v4.1-flash-free', …}]   (debug agents : deepseek)
probe-m2 : messages assistant → [{'id': 'mimo-v2.6-flash-free', …}]
```
Verdict : **mesuré**. Le frontmatter l'emporte sur l'entrée JSON. Le JSON ne s'applique que si le frontmatter se tait.

## R10 — `question` depuis un enfant (sous `opencode run`)

Le sous-agent `probe-ask` appelle `question` (« Rouge ou bleu ? »). Résultat dans la session enfant :
```
[tool] question error {…"Rouge ou bleu ?"…} | {"type": "tool.execution", "message": "This non-interactive run cannot ask the user questions, so the question was cancelled. Continue without an answer; make reasonable assumptions and state them."}
```
L'exécution a duré 11,5 s, sans blocage. Le parent a lui aussi appelé `question` de lui-même, avec la même
annulation. Verdict : **mesuré en non interactif seulement** : la question est annulée et le modèle est invité à
supposer. La remontée vers le TUI interactif n'est **pas mesurée** (il faudrait un terminal interactif).

## R21 — Parallélisme

`probe-par` lance deux `subagent probe-s` dans la même réponse. Chaque `probe-s` exécute
`date +%s; sleep 8; date +%s`.
```
TOOL 1796327606641 subagent {"agent": "probe-s", "description": "s1", …}
TOOL 1796327606645 subagent {"agent": "probe-s", "description": "s2", …}
s1: times: 1796327608 1796327616
s2: times: 1796327608 1796327616
```
Verdict : **mesuré**. Les deux enfants tournent en même temps (fenêtres identiques de 8 s, 19,6 s au total). Le parent
est réveillé une fois par enfant (« s2 arrived. Waiting for s1 »).

## Conséquences pour OC-D-04 / OC-D-05

1. **OC-D-04 tient** : `experimental.subagent_depth: 2` permet primaire → sous-agent → sous-sous-agent (mesuré, 2.4.4).
   Le repli à la profondeur 1 reste utile, la clé étant expérimentale.
2. Le rapport typé en dernier texte est **confirmé octet pour octet**. Mais le primaire reçoit aussi des résultats
   **intermédiaires** (`state="running"`) : le contrat doit lire l'attribut `state` de la balise, pas `metadata.state`,
   et n'accepter le bloc `report:` que si `state="completed"`.
3. **OC-D-06 doit émettre `subagent`, jamais `task`**, dans `permissions` V2. `task` y est ignoré en silence, ce qui
   ouvre le dispatch. Un gate du convertisseur doit refuser `action: task`.
4. `mode: subagent` + `hidden: true` + `subagent * deny` puis `allow` ciblé : la traduction de `vf-internal` et
   d'`Agent(a,b)` est validée.
5. **OC-D-08 confirmé** : le frontmatter l'emporte sur `agents.<id>.model`. Les agents générés ne doivent donc porter
   aucun `model`, faute de quoi `/vf-models` serait sans effet.
6. **OC-D-05 viable** : `execute.before` se déclenche dans les sessions enfants avec `sessionID` et `agent`, et `throw`
   bloque en remontant le motif au modèle.
7. **OC-D-05 à corriger** : `shell.hook("create.before")` ne reçoit pas de `sessionID`. Pour injecter `VF_SESSION_ID`,
   il faut soit réécrire la commande `shell` dans `execute.before` avec la racine (mesuré), soit lire le
   `OPENCODE_SESSION_ID` natif (session enfant) et remonter `parentID` par l'API.
8. Une OpenCode lancée depuis Claude Code hérite de `CLAUDE_CODE_SESSION_ID`. Les gardes (`driver-lock.sh`) doivent
   donc lire `VF_SESSION_ID` / `OPENCODE_SESSION_ID` **avant** la variable Claude.
9. Le relais gsd-core 1.24.0 fonctionne sous V2 (plugin chargé, garde bloquante). Ses agents restent des feuilles
   (`subagent * deny`), ce qui convient à la profondeur 2.
10. `question` est annulée dans un enfant sous `opencode run`. Les workers ne doivent pas s'appuyer dessus, ce qui
    confirme la parade « interdit aux workers ». Le cas du TUI reste à mesurer en Phase 93.

## État du poste laissé

- **Installé et conservé** : `opencode` 2.4.4 (`/opt/homebrew/bin/opencode`, formule homebrew-core).
  Effet de bord : `ripgrep` est monté de 15.1.0 à 16.0.0 ; les deux kegs restent dans le Cellar.
  Désinstallation : `brew uninstall opencode`.
- **Dossiers réels d'OpenCode**, avant et après : `~/.config/opencode` (1 entrée), `~/.local/share/opencode`
  (13 entrées), `~/.local/state/opencode` (1), `~/.cache/opencode` (2). Les comptes sont identiques
  (`etat-avant.txt` / `etat-apres.txt`).
- **Restauré** : avant la mise en place de l'isolement, un `opencode --version` a ajouté **2 lignes** datées du
  2026-12-03, `version=2.4.4 args=["--version"]`, à `~/.local/share/opencode/log/opencode.log`. Elles ont été
  retirées (taille revenue à 97 233 octets ; copie de sauvegarde dans `oc-spike/opencode.log.bak`). Le mtime du
  fichier n'a pas retrouvé sa valeur d'origine, qui était inconnue.
- **Intacts** : `~/.claude/` ; le `~/.gsd/` réel (gsd-core a écrit dans le HOME du bac à sable) ; npm global
  (aucun `-g`). Aucun processus `opencode` ni service de fond en cours.
- **Bac à sable conservé** pour rejeu : `oc-spike/{lab,lab-gsd,home,deps}`, sorties `*.json`, `hooklog.jsonl`,
  `bounded.py`, `dump.py`, `env.sh`. `deps/` contient `@opencode/plugin@2.4.4` (types lus, `--ignore-scripts`).
- **Dépôt** : seul ce fichier a été écrit. Aucun geste git.
