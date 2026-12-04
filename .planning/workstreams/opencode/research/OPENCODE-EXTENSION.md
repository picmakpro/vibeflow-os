# OpenCode : surface d'extension pour une édition VibeFlow

> Nœud `rech-opencode`, mission « VibeFlow édition OpenCode », relevé du 2026-12-03.
> OpenCode n'est pas installé sur le poste : tout est lu dans la doc et le code source, rien n'a été exécuté.

**Conventions de citation**
- `D:<page>:L` = doc officielle `https://opencode.ai/docs/<page>`, fichier source
  `services/site/src/docs/content/<page>.mdx` ligne L, dépôt `anomalyco/opencode` (ex-`sst/opencode`, que GitHub
  redirige), branche `dev`, commit **`722b2a39`** (`722b2a395c5e35b4d1e80c1f493e2118fc637d92`). La page en ligne
  `opencode.ai/docs/agents` sert bien le contenu V2 (`/v2/docs/*` y redirige en 301, vérifié par curl).
- `D1:<page>` = doc V1 conservée dans le même dépôt, sous `services/site/src/docs/v1/content/<page>.mdx`.
- `S:<chemin>:L` = code source au même commit.
- Niveaux de certitude : **doc** (vérifié dans la doc), **source** (vérifié dans le code), **non vérifié**.

---

## 0. Constat préalable : OpenCode 2 a cassé l'API des plugins

Le brief suppose OpenCode 1 (`@opencode-ai/plugin`, `tool.execute.before`, `permission:{bash:…}`, `opencode-ai` sur npm).
Le canal courant est **OpenCode 2**, qui n'a que **trois ruptures assumées** (D:migrate-v1:9-16) :
1. **Plugins** : nouvelle API. Une implémentation de plugin V1 **ne tourne pas** en V2 (D:migrate-v1:603-605).
2. **API serveur et clients** : nouveaux contrats (`@opencode/client`).
3. **Config du TUI** : les fichiers `tui.json` deviennent un seul `~/.config/opencode/cli.json`.

Hors de ces trois points, V2 relit sans réécriture la config V1, les agents, les commandes, les skills et les fichiers
de `.opencode/` (D:migrate-v1:18-24). Il les normalise en mémoire et accepte un mélange de champs V1 et V2 au premier
niveau (D:migrate-v1:65-67, 87-94). **Conséquence pour VibeFlow** : viser la **forme native V2** pour la config et les
fichiers, et écrire le plugin JS sur l'API V2. Un même paquet peut aussi exporter V1 (`server()`) et V2 (`setup()`)
(D:build/plugins/server:1941-1975).
`@opengsd/gsd-core`, le moteur installé sur le compte (VERSION 1.24.0), gère déjà les deux générations et annonce la fin
du support 1.x au **2026-12-31** (`~/.claude/gsd-core/bin/lib/opencode-version.cjs:467-485`).

## 1. Version et canaux d'installation

- **Dernière release** : `v2.4.4`, publiée le **2026-12-03 00:37 UTC**
  (`gh api repos/anomalyco/opencode/releases`). Releases précédentes : v2.4.3 (11-29), v2.4.0 (11-23).
  La première release GitHub V2 listée est v2.2.0 (2026-10-27), mais gsd-core cite des binaires `2.0.27`
  (opencode-version.cjs:12) : les 2.0.x/2.1.x n'ont pas de release GitHub (**non vérifié** pourquoi).
- **Ligne V1 toujours maintenue** : `v1.19.6`, publiée le 2026-11-17 (même relevé). npm : `opencode-ai@1.19.6`,
  `@opencode-ai/plugin@1.19.6`.
- **Paquets V2** (npm view, 2026-12-03) : `@opencode/cli@2.4.4`, `@opencode/plugin@2.4.4`.
- **Canaux V2** (D:index:11-25) : `curl -fsSL https://opencode.ai/v2/install | bash` ;
  `brew install anomalyco/tap/opencode-v2` ; `npm i -g @opencode/cli` (un script postinstall choisit le binaire natif) ;
  bun/pnpm (avec trust/allow-build) ; yarn ; `vp` ; AUR `opencode-beta` ; `mise use -g opencode` (mise ≥ 2026.10.9,
  sinon on obtient la V1). Binaires autonomes, Desktop, Docker `ghcr.io/anomalyco/opencode:<ver>` (D:index:34-67).
  Les gestionnaires de paquets Windows ne sont pas supportés (D:index:31).
- V1 et V2 partagent la commande `opencode` et ne s'installent pas côte à côte : l'installeur V2 remplace le binaire V1
  (D:migrate-v1:6-7). Pour passer de 1.19 à 2 : `opencode upgrade --major` (gsd-core opencode-version.cjs:475-483).
- **Architecture V2** : le TUI parle à un **service de fond** (`opencode service start|restart|set env …`,
  D:cli/commands:435+). Les variables d'environnement lues par le serveur se posent donc avec
  `opencode service set env` et s'appliquent après un `opencode service restart` (D:instructions:48-50).

## 2. Agents

- **Emplacements** : `~/.config/opencode/agents/<id>.md` (global) et `.opencode/agents/<id>.md` (projet).
  La recherche remonte du dossier courant jusqu'à la racine du système (D:agents:33-46). Le dossier système
  (`/etc/opencode`, `/Library/Application Support/opencode`) charge aussi `agents/`, `commands/`, `skills/` et
  `plugins/` pour tous les utilisateurs (D:config:39-49). Les dossiers V1 `agent/`, `mode/` et `modes/` sont toujours
  lus. Un fichier sous `mode(s)/` donne un agent `primary` (D:migrate-v1:490-498 ; S:packages/core/src/config/plugin/agent.ts:23-24).
  Les agents de `.claude/agents` **ne sont pas lus** : la découverte passe par les entrées de config
  (S:…/config/plugin/agent.ts:53-55), et seuls les skills consomment les sources `.claude`
  (S:packages/core/src/config/discovery.ts:163-171) (**source, indirect**).
- **Formats** : Markdown + frontmatter, dont le corps devient le prompt `system` (D:agents:52-63). Ou JSONC sous
  `agents.<id>` dans `opencode.json(c)` (D:agents:67-85). Une entrée JSON fusionne avec le fichier qui porte le même ID.
- **Champs V2** (D:agents:187-350 ; schéma S:packages/schema/src/config/agent.ts:12-25) :

| Champ | Valeurs / effet |
|---|---|
| `description` | Montrée au modèle qui choisit un sous-agent : obligatoire en pratique pour un sous-agent |
| `mode` | `primary` (défaut pour un agent custom) \| `subagent` \| `all` |
| `model` | `provider/model[#variant]`, ou objet `{providerID, model, variant}` en JSON |
| `system` | Prompt système (JSON). En Markdown, c'est le corps du fichier qui le porte |
| `permissions` | Liste ordonnée `{action, resource, effect}` (cf. §8) |
| `steps` | Entier > 0 = nombre max de pas. Au dernier pas, les outils sont retirés et le modèle doit résumer |
| `hidden` | Retire l'agent des listes et du catalogue des sous-agents (visibilité, pas sécurité) |
| `color` | Hex à 6 chiffres |
| `disabled` | Retire un agent, intégré ou custom |
| `request` | En-têtes et corps de requête, **conservés mais pas encore envoyés** par V2 (D:agents:345-348) |
| `name` (frontmatter seulement) | Remplace l'ID dérivé du chemin du fichier |

- **Champs V1 dépréciés** : `prompt`, `permission`, `tools`, `temperature`, `top_p`, `maxSteps`, `disable`, `variant`
  (D:agents:350 ; D:migrate-v1:145-180). Un fichier est lu soit en V1, soit en V2, jamais les deux. La présence d'un seul
  champ parmi `permissions`, `request`, `system` ou `disabled` le fait lire en V2, et ses champs V1 sont alors ignorés
  avec un avertissement (D:migrate-v1:509-512). La température se règle sur une variante de modèle (D:migrate-v1:182-203).
- **Noms** : l'ID est une chaîne sans motif imposé (`Schema.String` + brand, S:packages/schema/src/agent.ts:13), donc
  les **tirets passent**. Un chemin imbriqué donne un ID avec `/` (`team/reviewer`, D:agents:42-46).
- **Champ réservé aux plugins** : `Agent.Info.instructions` (chaîne, ou `{selected, unselected}`) s'ajoute au prompt
  par défaut tant que l'agent est sélectionné (S:packages/schema/src/agent.ts:29-37). Il n'apparaît pas dans le
  schéma de config des agents : il ne se pose donc qu'à travers `ctx.agent.transform` (**source**).
- **Agents intégrés** : `build` (primaire, par défaut), `plan` (primaire, sans édition hors `~/.opencode/plan`),
  `general` (sous-agent, **ne peut pas lancer de sous-agent**), `explore` (lecture seule). Agents cachés : `compaction`,
  `title`, `summary` (D:agents:139-164). Agent par défaut : `default_agent` (D:agents:87-101).

## 3. Sous-agents (outil `subagent`, ex-`task`)

- **Dispatch** : l'outil `subagent` prend `{agent, description, prompt, model?, sessionID?}`
  (S:packages/core/src/tool/plugin/subagent.ts:30-45 ; D:tools:210-226). Seuls les agents en mode `subagent` ou `all`,
  non cachés et non refusés par la permission `subagent` du parent figurent dans le catalogue que voit le modèle
  (subagent.ts:210-236).
- **Asynchrone, toujours** : l'appel rend aussitôt `{sessionID, status:"running"}`. Le parent reçoit un message
  `<background-result kind="subagent">` chaque fois que l'enfant redevient inactif (D:agents:121-124 ; D:tools:219-224 ;
  subagent.ts:19-27, 51-57). **Pas d'appel bloquant** : la consigne donnée au modèle interdit d'attendre ou de sonder
  (subagent.ts:54).
- **Parallélisme** : plusieurs enfants peuvent tourner en même temps, puisque chaque appel rend la main
  (déduit de ce qui précède ; aucun plafond documenté, **non vérifié**).
- **Ce que reçoit l'enfant** : une session enfant au **contexte vierge**. Son prompt est
  `"You are a subagent spawned by another session.\n" + prompt` (subagent.ts:55, 166-171). Les permissions sont celles
  de l'agent enfant, pas un sous-ensemble de celles du parent (D:permissions:271-273). Les règles de permission propres
  à la session sont héritées à la création (D:build/plugins/server:774-775).
- **Ce qu'il rend** : le contenu du rapport `<background-result>` n'est pas spécifié dans la doc (**non vérifié** :
  vraisemblablement le dernier message de l'enfant). Le parent peut relancer le même enfant en repassant son
  `sessionID` (D:tools:222-223).
- **Profondeur** : `experimental.subagent_depth`, **1 par défaut**, donc un sous-agent ne peut pas en lancer un autre
  (D:config:643-646). Au-delà, l'outil échoue avec « Subagent depth limit reached » (subagent.ts:96). Le champ racine
  V1 `subagent_depth` est ignoré (D:migrate-v1:476).
- **Modèle par sous-agent** : le `model` de l'agent, sinon celui de la session parente (D:agents:229). Le paramètre
  `model` de l'outil existe, mais la consigne au modèle est « NEVER set this unless the user explicitly asks »
  (subagent.ts:37-40).

## 4. Commandes (slash commands)

- **Emplacements** : `~/.config/opencode/commands/*.md` et `.opencode/commands/*.md`. Le dossier V1 `command/` est encore
  lu. Un chemin imbriqué donne `/team/review` (D:commands:20-36). La définition JSON se pose sous `commands.<nom>`, avec
  un `template` obligatoire (D:commands:50-65).
- **Frontmatter** (D:commands:67-78) : `description`, `agent`, `model` (`provider/model#variant`), `subagent`
  (`true` = session enfant en arrière-plan ; `false` = force la session courante ; absent = enfant seulement si
  l'agent est `mode: subagent`). `subtask` reste accepté comme alias déprécié. Le corps du fichier est le template.
- **Arguments** : `$ARGUMENTS` (chaîne brute) ; `$1`, `$2`… (avec guillemets ; le dernier indice absorbe le reste).
  Sans placeholder, les arguments sont ajoutés après une ligne vide (D:commands:98-140).
- **Shell inline** : `` !`cmd` `` s'exécute **hors du flux de permissions** au moment de l'expansion
  (D:commands:142-166). `@path` n'est pas développé dans un template stocké (D:commands:168-177).
- **Précédence** : projet > global, dossier le plus proche > ancêtre. Une commande custom peut remplacer une commande
  intégrée, et le rechargement est à chaud (D:commands:244-261).
- **Modèle effectif** : `model` de la commande, sinon celui de l'agent de la commande, sinon celui de la session
  (D:commands:194-198).

## 5. Skills (`SKILL.md`)

- **Supportés nativement**, avec un outil `skill` (`{id}`) (D:skills:185-204 ; D:tools:195-206). L'utilisateur peut
  aussi charger un skill en écrivant `@skill-id`.
- **Emplacements lus** (D:skills:40-66) : `~/.config/opencode/skills`. En compatibilité, **`~/.claude/skills`** et
  `~/.agents/skills`. Côté projet, `.opencode/skills`, **`.claude/skills`** et `.agents/skills`, cherchés du dossier
  courant jusqu'à la racine. S'y ajoute le tableau `skills: [chemins | URL de catalogue HTTP]` de la config
  (D:skills:68-119). Le singulier V1 `skill/` est encore lu (D:migrate-v1:542).
  `OPENCODE_DISABLE_CLAUDE_CODE=1` coupe les skills `.claude` (D:instructions:48-49 ; S:packages/cli/src/server-process.ts:128-130).
- **Précédence**, de la plus faible à la plus forte : intégrés < `.claude/skills` < `.agents/skills`
  < `~/.config/opencode/skills` < `.opencode/skills` < entrées de config (D:skills:165-183).
- **Frontmatter** (D:skills:121-145) : tout est optionnel. `description` est **nécessaire pour que le skill soit
  annoncé au modèle**. `name` n'est qu'un libellé affiché. `metadata.opencode/autoinvoke: false` ou
  `disable-model-invocation: true` masque le skill sans le désinscrire. `license` et `compatibility` sont acceptés
  puis ignorés.
- **ID = chemin**, pas `name` : `<src>/x/SKILL.md` → `x`, et `<src>/teams/release/SKILL.md` → `release`, le dernier
  dossier seulement (D:skills:147-163). Recommandation `^[a-z0-9]+(-[a-z0-9]+)*$`, 1 à 64 caractères, **non imposée**
  par V2, pas plus qu'une longueur maximale de description.
- **Chargement** : à chaque pas, le modèle reçoit la liste ID + nom + description. L'outil `skill` injecte le corps du
  fichier et donne le dossier de base, plus un échantillon de 10 fichiers annexes au plus (D:skills:185-206).
- **Permissions** : action `skill`, ressource = ID. `deny` masque le skill et refuse son chargement
  (D:skills:208-228).

## 6. Plugins

### 6.1 Chargement
- **Local** : fichiers `.ts`/`.js` et sous-dossiers de paquet placés directement dans `.opencode/plugins/` ou
  `~/.config/opencode/plugins/` (le singulier V1 `plugin/` est encore lu) (D:plugins:46-63 ; D:migrate-v1:600).
  Un `plugins/` posé à côté d'un `opencode.json` racine **n'est pas** découvert (D:plugins:65-66).
- **Config** : `"plugins": ["pkg", "pkg@1.2.0", "@scope/pkg", "./dir", "file:///…", {package, options}]`. Un chemin
  local configuré doit désigner un **dossier**. Les tableaux de toutes les configs **s'additionnent** (D:plugins:8-44).
  On désactive avec `-id`, on peut utiliser des jokers (D:plugins:74-90).
- **CLI** : `opencode plugin add|list|check|update|remove`. `add` écrit dans la **config globale** et accepte npm
  (version, tag, plage) et Git (`github:org/repo#main`, SSH, `::path:` pour un sous-dossier de monorepo)
  (D:plugins:92-131). Un paquet en plage ou `@latest` se met à jour seul, au démarrage puis toutes les 24 h, avec
  repli sur la version précédente si la nouvelle échoue (D:plugins:110-117).
- **Structure d'un paquet** (D:build/plugins/index:22-55) : une seule dépendance, `@opencode/plugin`, et des exports
  `.`/`./server` (partie serveur), `./tui`, `./gui-experimental`, `./rpc`.

### 6.2 API V2 (partie serveur)
`export default Plugin.define({ id, setup(ctx) { …; return cleanup } })` (D:build/plugins/server:10-35). `ctx` est un
client serveur complet augmenté (D:build/plugins/server:37-61) : `ctx.location`, `ctx.options` et des **transforms** par
domaine :
`ctx.agent`, `ctx.command`, `ctx.skill`, `ctx.tool`, `ctx.mcp`, `ctx.provider`, `ctx.model`, `ctx.integration`,
`ctx.worktree`, plus `ctx.session`, `ctx.permission`, `ctx.storage`, `ctx.vcs`, `ctx.event`
(D:build/plugins/server:185-1378).
En V1, un plugin était une fonction `({project, directory, worktree, client, $}) => hooks` importée de
`@opencode-ai/plugin` (D1:plugins:104-122).

### 6.3 Liste exhaustive des hooks V2 (D:build/plugins/server:1380-1940)
| Domaine | Hook | Rôle |
|---|---|---|
| `ctx.session.hook` | `prompt` | Modifie l'entrée utilisateur avant son admission (texte, fichiers, skills, livraison). **Pas d'API de rejet** (1405-1445) |
| | `context` | Juste avant chaque requête de la boucle d'agent : modifie `system[]`, `messages`, `tools` et les options (1447-1460, 1729-1732) |
| | `compaction`, `generate`, `title` | Mêmes leviers pour la compaction, `generate` et le titre. `result` court-circuite l'appel au modèle |
| | `fork` | Après la copie d'historique d'un fork (1397-1403) |
| | `experimental.model.resolve`, `model.request`, `http.request`, `http.response`, `experimental.ws.handshake/send/receive`, `retry` | Résolution du modèle, requête modèle, HTTP natif, WebSocket, politique de retry (1650-1710) |
| `ctx.permission.hook` | `evaluate` | Après les règles, avant l'exécution ou l'invite. Peut changer `effect` en `allow`, `ask` ou `deny`. Ne tourne pas sur un `deny` configuré (1750-1790) |
| `ctx.shell.hook` | `create.before` | Modifie commande, cwd, timeout, shell et env avant exécution (1879-1904) |
| `ctx.tool.hook` | `execute.before` / `execute.after` | Inspecte ou remplace l'entrée d'un outil ; observe ou remplace son résultat (1906-1939) |
| `ctx.experimental.push.hook` | `send` | Notifications mobiles (1793-1877) |
| `ctx.event.subscribe` | Flux d'événements | Événements `session.*` : `created`, `idle`, `status`, `execution.started/succeeded/failed/interrupted`, `tool.called/success/failed`, `skill.activated`, `instructions.updated`, `compaction.*`, `agent.selected`, `inbox.*`, `step.*`… (S:packages/schema/src/session-event.ts), plus `config.updated` et `permission.asked` (1351-1378) |

Correspondance des hooks V1 vers V2 (`event`, `config`, `tool`, `chat.message`, `chat.params`, `chat.headers`,
`permission.ask`, `command.execute.before`, `tool.execute.*`, `shell.env`, `tool.definition`,
`experimental.chat.*.transform`, `experimental.session.compacting`) : D:build/plugins/migrate-v1:170-203.
Liste des événements V1 : D1:plugins:142-208.

### 6.4 Équivalents des hooks Claude Code
- **PreToolUse bloquant** : oui. Un `throw` dans `ctx.tool.hook("execute.before")` bloque l'appel
  (D:build/plugins/migrate-v1:147-158). Le type d'échec déclaré est `Tool.Error` (D:build/plugins/effect:1514-1520).
  Autres moyens : `ctx.permission.hook("evaluate")` avec `effect = "deny"` et un `message`, une règle `deny` en
  config, ou une `policy` (D:permissions:301-313).
- **SessionStart (injection de contexte)** : aucun hook de ce nom. Trois moyens, tous sourcés :
  (a) `ctx.session.hook("context")`, qui pousse un `SystemPart` à **chaque** requête (D:build/plugins/migrate-v1:233-237) ;
  (b) `ctx.event.subscribe({types:["session.created"]})`, puis
  `ctx.session.instructions.entry.put({sessionID, key, value})`, rendu en bloc `<context key>`. Cette API est
  marquée `Experimental*` dans les types (D:build/plugins/server:842-870) ;
  (c) le champ `instructions` d'un agent (§2) ou le tableau `instructions` de la config (§7).
- **UserPromptSubmit** ≈ hook `prompt`, sans rejet possible. **Stop** ≈ événement `session.idle`, qui ne bloque pas.
  Un plugin peut relancer la session avec `ctx.session.prompt` (D:build/plugins/server:809-816). Un vrai blocage
  équivalent à `Stop` **n'existe pas** (non vérifié qu'un autre mécanisme le permette).
- **Outils custom** : `ctx.tool.transform(editor => editor.add({name, description, input: JSONSchema, execute}))`,
  avec un namespace optionnel (`acme_greeting`) (D:build/plugins/server:982-1106). Un outil pose ses propres actions de
  permission avec `ctx.permission.assert` (D:build/plugins/server:738-764). V1 avait en plus des fichiers
  `.opencode/tool(s)/*.ts` (D1:custom-tools ; leur maintien en V2 **non vérifié**).
- **Pas de hooks shell déclaratifs** : le schéma `https://opencode.ai/config.json` n'a **aucune clé `hooks`**
  (50 propriétés relevées par curl). Les gates bash de VibeFlow doivent donc être appelés **depuis un plugin JS**,
  via `child_process` (**doc + schéma**).
- **Portée** : les hooks s'appliquent à la « location » où le plugin est chargé (D:build/plugins/server:50-54). Leur
  déclenchement dans les sessions enfants (sous-agents) est **non vérifié**.

## 7. AGENTS.md et instructions

- Le fichier global `~/.config/opencode/AGENTS.md` est chargé, puis chaque `AGENTS.md` du dossier courant **jusqu'au
  home**, ou jusqu'à la racine du projet si celui-ci est hors du home (D:instructions:18-38). Les `AGENTS.md` des
  sous-dossiers se chargent quand l'agent lit cette zone (D:instructions:52-68). Une modification est prise à chaud
  avant la requête suivante (D:instructions:85-104).
- **Repli CLAUDE.md** : dans chaque dossier sans `AGENTS.md`, OpenCode lit `CLAUDE.md`. Sans `AGENTS.md` global, il lit
  `~/.claude/CLAUDE.md`. `OPENCODE_DISABLE_CLAUDE_CODE_PROMPT=1` coupe tous les `CLAUDE.md` (D:instructions:42-50).
  Différence avec V1 : V2 choisit **par dossier**, donc un `AGENTS.md` racine ne masque plus un `CLAUDE.md` imbriqué
  (D:migrate-v1:554-561).
- **Champ `instructions`** : fichiers, globs, `~/…`, chemins absolus et URL HTTP(S) (récupérées au chargement, délai
  de 5 s). Ils sont chargés après les `AGENTS.md`, et toutes les configs s'additionnent (D:instructions:108-137).
- **Ordre du contexte** : prompt système de l'agent, Code Mode, MCP/références/skills, AGENTS.md puis
  `instructions`, date et environnement, entrées de session ajoutées par l'API (D:instructions:70-83).

## 8. Permissions

- **Format V2** : un tableau ordonné `permissions: [{action, resource, effect: allow|ask|deny}]` où la **dernière règle
  qui correspond gagne**. Sans règle correspondante, l'effet est `ask` (D:permissions:8-57). Jokers `*` (y compris `/`)
  et `?`. Un motif shell finissant par ` *` correspond aussi à la commande sans argument (D:permissions:59-103).
- **Actions** (D:permissions:105-141) : `read`, `edit` (couvre edit, write et patch), `glob`, `grep`, `shell` (ex-`bash`,
  appliqué à chaque sous-commande isolée par le scanner), `subagent` (ex-`task`, ressource = ID d'agent), `skill`,
  `question`, `webfetch`, `websearch`, `generate_image`, `external_directory`, `<serveur>_<outil>` pour MCP, `execute`.
  Un plugin peut inventer ses propres actions.
- **Ordre d'empilement** : config de plus faible priorité, puis règles globales, puis **règles de l'agent** ajoutées
  après (D:permissions:88-90, 247-273). S'appliquent ensuite les approbations « always » sauvegardées par projet, qui
  ne passent jamais au-dessus d'un `deny` (D:permissions:275-299). Une `policy` peut durcir en `deny` sans jamais
  accorder (D:permissions:301-313).
- **Défaut permissif** : base `*:* allow`, avec `ask` sur `.env` (D:permissions:216-245). `external_directory` est
  **autorisé par défaut** en V2, alors que V1 demandait (D:migrate-v1:138-141).
- **Commandes non analysables** (`eval`, syntaxe invalide) : refusées si une règle `deny` shell s'applique, sinon
  soumises à une approbation globale (D:permissions:196-214).
- **Format V1** : `permission: {bash: {"git push *": "ask"}, edit: "allow"}` plus `tools: {x: false}`, toujours
  normalisé à la lecture (D:migrate-v1:96-125).

## 9. MCP

- Les serveurs se déclarent sous `mcp.servers.<nom>` (V2 ; en V1, directement sous `mcp.<nom>`).
  **Local** (stdio) : `{type:"local", command:[…], cwd?, environment?, disabled?, codemode?, timeout?, protocol?, pool?}`.
  **Distant** (Streamable HTTP) : `{type:"remote", url, headers?, oauth?}`, avec OAuth par défaut
  (D:mcp-servers:29-190). `enabled` devient `disabled`, et le timeout se scinde en `{catalog, execution}`
  (D:migrate-v1:229-266).
- **CLI** : `opencode mcp add <nom> [--global] (--url … | -- cmd)` (D:mcp-servers:8-27).
- Par défaut, les outils passent par **Code Mode** (`execute`). `codemode:false` les expose directement. Leur
  permission prend la forme `<serveur>_<outil>` (D:mcp-servers:416-447 ; D:tools:301-307).
- Un plugin peut ajouter ou retirer des serveurs avec `ctx.mcp.transform` (D:build/plugins/server:596-647).

## 10. Configuration

- **Emplacements**, du moins prioritaire au plus prioritaire : global `~/.config/opencode/opencode.json(c)`, puis les
  `opencode.json(c)` directs du dossier le plus lointain au plus proche, puis les `.opencode/opencode.json(c)`, qui
  passent **tous** devant les fichiers directs. Viennent enfin, au-dessus de tout, le dossier système (`/etc/opencode`,
  `/Library/Application Support/opencode`) et les préférences MDM macOS (D:config:29-110).
- **Variables d'environnement** (S:packages/cli/src/server-process.ts:123-138) : `OPENCODE_CONFIG` (fichier explicite),
  `OPENCODE_CONFIG_CONTENT` (JSON en ligne), `OPENCODE_CONFIG_DIR` (remplace `~/.config/opencode`),
  `OPENCODE_DISABLE_PROJECT_CONFIG`, `OPENCODE_DISABLE_CLAUDE_CODE(_PROMPT|_SKILLS)`. Ces variables n'apparaissent
  pas dans la doc V2 (seulement dans D1:config) : **vérifié source**.
- **Schéma** : `https://opencode.ai/config.json` contient **les clés V1 et V2** (`agent`/`agents`,
  `permission`/`permissions`, `plugin`/`plugins`, `command`/`commands`…) (D:config:112-127 ; curl).
- **Substitution** : `{env:VAR}` (vide si absente) et `{file:chemin}` (relatif au fichier de config, absolu, ou
  `~/`) (D:config:565-616).
- **Modèles** : `model` = `provider/model` (sans `#variant` à la racine) (D:config:139-148). `small_model` (V1)
  devient `agents.title.model` en V2 (D:migrate-v1:464-465).
- **Providers custom** : V2 utilise `providers.<id> = {package: "aisdk:@ai-sdk/openai-compatible", settings:{baseURL,
  apiKey}, models:{…}}`. En V1, `provider.<id> = {npm, api, options}` (D:migrate-v1:367-401 ; D:config:537-563).
  Le provider `claude-agent` fait tourner Claude Code comme moteur de modèle, avec les outils, permissions et
  sous-agents d'OpenCode. Il **ne charge pas** les `CLAUDE.md`, hooks et skills de Claude Code (D:claude-agent:6-40).

## 11. Équivalents des primitives Claude Code

- **AskUserQuestion** → outil `question` : une ou plusieurs questions, chacune avec `header`, choix et `multiple`, plus
  une réponse libre toujours possible (D:tools:182-193 ; S:packages/core/src/tool/plugin/question.ts:10-45). Permis
  pour `build` et `plan`, **refusé pour `general`** (D:permissions:229-239). Un agent custom hérite de la base `allow`.
  La remontée d'une question posée depuis une session enfant est **non vérifiée**.
- **Todo** → outil `todowrite`, **désactivé par défaut en V2** : il faut `experimental.todo: true` (D:config:639-641 ;
  D:migrate-v1:127-136).
- **Worktrees** → `worktree.directory` en config, outils `opencode.worktree_create|list|remove` et déplacement de la
  session avec `move` (D:config:482-514 ; D:tools:247-279). Une stratégie alternative peut être apportée par plugin
  (D:build/plugins/server:1176-1209).
- **Non interactif** → `opencode run "…"` avec `--model p/m[#variant]`, `--agent`, `--format json` (NDJSON),
  `--session`, `--continue`, `--file`, `--auto` (approuve tout ce qui n'est pas explicitement refusé), `--archived`,
  `--standalone` (serveur privé, pour la CI) (D:cli/commands:8-87). En V2, `run` **n'a plus `--dir` ni `--variant`**
  (gsd-core opencode-version.cjs:13-14).
- **Headless** → `opencode serve [--hostname --port --cors]`, service de fond `opencode service …`, `opencode api …`,
  `opencode acp` (D:cli/commands:374-550). Authentification Basic par `OPENCODE_PASSWORD`, nom d'utilisateur fixé à
  `opencode` (D:migrate-v1:618-633).
- **SDK** → `@opencode/sdk` héberge le serveur en mémoire (`OpenCode.create()`, D:build/sdk/index:1-40) et
  `@opencode/client` interroge un serveur distant (D:migrate-v1:612-616). En V1 : `@opencode-ai/sdk`.

## 12. Distribuer un « plugin à part entière » (agents + commandes + skills + hooks)

**Pas de format « bundle » natif** comparable aux plugins de marketplace Claude Code (**doc** : aucune page ne décrit
de manifeste agrégé). Trois canaux sont observés.

1. **Un paquet plugin npm ou Git qui enregistre tout par transforms** (V2, **doc**). Un seul paquet `@opencode/plugin`
   dans `plugins` (ou posé par `opencode plugin add`) enregistre :
   - les agents (`ctx.agent.transform(e => e.update(id, a => {a.mode; a.system; a.permissions; a.model}))`,
     D:build/plugins/server:187-253) ;
   - les commandes (`ctx.command.transform`, sous forme d'**exécuteur JS** qui appelle `ctx.session.prompt` et non de
     template Markdown, D:build/plugins/server:400-460) ;
   - les skills (`ctx.skill.transform` avec `{id, name, description, path, content}`, D:build/plugins/server:886-941) ;
   - les outils, les serveurs MCP et les hooks.

   Les fichiers `.md` embarqués dans le paquet sont lus par le plugin lui-même.
   **Exemple réel** : `supabase-community/opencode-supabase` 0.6.0. Il dépend à la fois de `@opencode-ai/plugin` 1.3.13
   et de `@opencode/plugin` 2.0.27, publie un dossier `skills/`, et sur V2 lit chaque `SKILL.md` du paquet pour le
   passer à `ctx.skill.transform` (`src/server/v2.ts:124-133`). Sur V1, il injecte `skills.paths` dans la config par le
   hook `config` (`src/server/skills.ts:71-92`). Avantage : mise à jour automatique avec une plage de versions, et
   installation depuis Git (`github:org/repo#main::path:packages/x`) **sans passer par npm** (D:plugins:110-131).
2. **Un script d'installation qui pose des fichiers** dans `~/.config/opencode/{agents,commands,skills}/` ou
   `.opencode/…`, plus un plugin JS local. C'est la voie de **gsd-core** : il installe des agents Markdown dans
   `~/.config/opencode/agents/` (`commands.cjs:1196-1210`) et un plugin `.opencode/plugins/gsd-core.js` câblé sur les
   événements V1 `session.created`, `tool.execute.before/after`, `permission.asked`…
   (`host-integration.cjs:630-641`). Il détecte la génération 1.x/2.x installée (`opencode-version.cjs:1-24`) et
   rabat les sous-agents nommés sur une injection de persona dans les sous-agents intégrés : « named subagents are NOT
   dispatchable (… opencode …) » (`init.cjs:4018-4026`). Ce dernier point est une affirmation de gsd-core que la doc V2
   **contredit**, puisque les sous-agents custom sont dispatchables (§3). Divergence **à arbitrer**.
3. **Un harnais ou installeur propriétaire** : `oh-my-opencode` (aujourd'hui `code-yeongyu/oh-my-openagent`, paquet
   npm `oh-my-opencode` 5.1.92). Il exporte `.`, `./server` et `./tui`, et enregistre ses agents (`sisyphus`,
   `oracle`, `explore`…) par programme depuis son propre fichier de config. Son « OpenCode edition » est désormais
   marquée **legacy** au profit d'un binaire `omo` installé par `curl … | bash` (README:41-58 ;
   `docs/reference/opencode-config.md:1-10`).

Autres leviers de distribution, tous documentés : un **catalogue HTTP de skills** (`skills: ["https://…/"]` +
`index.json` versionné, D:skills:95-119), des **instructions par URL** (D:instructions:110-131), le **dossier système**
pour un déploiement sur toute une machine (D:config:39-49). La catégorie « Projects » de l'écosystème V1 liste des
paquets de configs, agents et prompts copiés à la main (`Agentic`, `opencode-agents`, D1:ecosystem:71-74).
`opencode-skills` n'a pas été trouvé dans l'écosystème officiel (**non vérifié**).

## 13. Table de correspondance

| Primitive VibeFlow / Claude Code | Mécanisme OpenCode (V2) | Certitude |
|---|---|---|
| Agent `.claude/agents/x.md` | `.opencode/agents/x.md` ou `~/.config/opencode/agents/x.md` (frontmatter V2), ou `ctx.agent.transform` | vérifié doc + source |
| `model:` / effort d'un agent | `model: provider/model#variant` | vérifié doc |
| `tools:` / `disallowedTools` | `permissions: [{action, resource, effect}]` par agent | vérifié doc |
| `vf-internal: true` (worker non exposé) | `mode: subagent` + `hidden: true`. L'agent disparaît du catalogue (subagent.ts:216-221) mais **reste dispatchable par son ID exact** : à l'exécution, seuls l'existence, le mode `primary` et la permission `subagent` sont contrôlés (subagent.ts:98-109) | vérifié source |
| `Agent(vf-coder)` / Task | Outil `subagent` **asynchrone**, résultat par `<background-result>` | vérifié doc + source |
| Profondeur head → manager → worker → gsd-* | `experimental.subagent_depth` ≥ 3 (défaut 1, clé **expérimentale**) | vérifié doc + source |
| Allowlist `Agent(a,b)` | `{action:"subagent", resource:"a", effect:"allow"}` après un `deny *` | vérifié doc |
| Slash command `/vf-x` | `.opencode/commands/vf-x.md` (`$ARGUMENTS`, `agent`, `model`, `subagent`) | vérifié doc |
| Commande namespacée `vibeflow:vf-x` | Pas de namespace de plugin. Seul un dossier imbriqué donne `/vibeflow/vf-x` | vérifié doc (support de `:` dans un nom : non vérifié) |
| Skill `SKILL.md` | Natif : `.opencode/skills/<id>/`, **et `.claude/skills` lu tel quel** | vérifié doc |
| Hook SessionStart | Plugin : hook `context`, ou `session.created` + `instructions.entry.put` (expérimental) | vérifié doc |
| Hook PreToolUse bloquant | Plugin : `ctx.tool.hook("execute.before")` + `throw`, ou `permission.hook("evaluate")` | vérifié doc |
| Hook PostToolUse | `ctx.tool.hook("execute.after")` | vérifié doc |
| Hook UserPromptSubmit | `ctx.session.hook("prompt")` (transforme, ne rejette pas) | vérifié doc |
| Hook Stop / SubagentStop | Événement `session.idle` (observation seule) | vérifié doc + source ; blocage : non vérifié (absent) |
| Hooks shell déclaratifs (`settings.json`) | **Absents**. Il faut un plugin JS qui lance les scripts bash | vérifié schéma |
| CLAUDE.md | AGENTS.md, avec **repli CLAUDE.md natif** par dossier | vérifié doc |
| `settings.json` permissions | `permissions` ordonnées + `policies` | vérifié doc |
| AskUserQuestion | Outil `question` | vérifié doc + source |
| TodoWrite | `todowrite` via `experimental.todo: true` | vérifié doc |
| EnterWorktree | `worktree_create` + déplacement de session | vérifié doc |
| `claude -p` | `opencode run --format json --agent --model --auto` | vérifié doc |
| MCP `.mcp.json` | `mcp.servers` dans `opencode.jsonc`, ou `opencode mcp add` | vérifié doc |
| Plugin marketplace (un geste) | Plugin npm/Git (`opencode plugin add`) qui enregistre agents, skills, commandes et hooks par transforms, **ou** script qui pose les fichiers | vérifié doc + exemple (supabase, gsd-core) |
| Multi-fournisseurs | `providers` + `model` par agent ou commande ; provider `claude-agent` disponible | vérifié doc |

## 14. Points d'attention pour la synthèse

1. **Cibler V2** : ses plugins sont incompatibles avec V1. La V1 ne reçoit plus que des correctifs, et gsd-core la
   lâche au 2026-12-31. Un plugin à double export reste possible si la V1 doit être couverte.
2. **Sous-agents asynchrones** : un manager VibeFlow qui « attend le rapport typé » d'un worker doit se réécrire en
   « lancer, finir son tour, reprendre sur `<background-result>` ». La profondeur 3 ou plus dépend d'une clé
   **expérimentale**.
3. **Les gates bash ne peuvent pas se brancher sans JS** : un plugin V2 doit traduire chaque hook (SessionStart,
   PreToolUse) en appel `child_process` vers les scripts existants.
4. **Collision** : sur un poste qui a aussi VibeFlow pour Claude, OpenCode lit déjà `.claude/skills`, `~/.claude/skills`
   et `CLAUDE.md`, donc des doublons et des consignes propres à Claude. Les skills définis dans `.opencode/skills`
   ont la précédence. `OPENCODE_DISABLE_CLAUDE_CODE` coupe tout, à poser avec `opencode service set env`.
5. **IDs de skill dérivés du chemin** : le `name` du frontmatter n'est qu'un libellé. Les noms de dossier doivent donc
   être les IDs.
