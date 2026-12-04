# Phase 92: Installation, providers et profils de modèles - Context

**Gathered:** 2026-12-03
**Status:** Ready for planning

Cadrage porté par `vf-coder` (nœud `plan-92`, mission `vf-dev-manager-oc-20261203`), **sans humain joignable** :
autonomie complète déléguée par Willy (arbitrage Willy, `/vf-auto` session principale, 2026-12-03 : « complète
autonomie… respecter mon brief »). Ce mandat ne vaut pas arbitrage de fond : **aucune décision de ce fichier ne
contredit `DECISIONS.md` (OC-D-01 à OC-D-18)**. Chacune précise une zone grise sous un identifiant `P92-D-xx`, avec
son motif et sa preuve ; chaque pari non mesuré est un `P92-H-xx`, à confirmer en Phase 93.

- Faits **mesurés le 2026-12-03 pendant ce cadrage**, sur OpenCode 2.4.4 installé (formule homebrew-core), dans un
  bac isolé (`HOME`, `XDG_*` et `OPENCODE_CONFIG_DIR` redirigés vers le scratchpad ; aucune écriture dans la
  configuration réelle de l'utilisateur ; clés factices `dummy-not-a-key`, jamais une vraie clé).
- **Exigences** : OCED-20 à OCED-28. Aucune exigence neuve, aucune décision OC-D neuve.

<domain>
## Phase Boundary

Livrer, **dans le module `plugin/opencode/`** (squelette posé par la Phase 90) et dans deux scripts partagés de
`dev-orchestrator`, tout ce qui se pose chez l'utilisateur :

1. un canal d'installation en une commande et un script d'amorce `install.sh` (OCED-20, 21) ;
2. le moteur gsd-core posé au premier `/vf-init`, scripts paramétrés par runtime, `experimental.subagent_depth: 2`
   (OCED-22) ;
3. trois profils de modèles `venice` / `openrouter` / `direct` et la commande `/vf-models` (OCED-23, 24) ;
4. un gate anti-clé (OCED-25) et la sonde `vf-model-probe` (OCED-26) ;
5. la documentation d'installation FR et EN (OCED-27) et le job CI de l'édition (OCED-28).

Hors de cette phase :
- le générateur, les agents / skills / commandes **générés** (Phase 90) et le plugin V2, ses gardes et son contexte
  (Phase 91) : la Phase 92 les **consomme** (§Interfaces) et n'y touche que par les deux points nommés P92-D-08
  (étape `native` du générateur) et P92-D-04 (variables d'environnement du shell) ;
- toute mesure sur un fournisseur réel (R11, R12, R13, R19, R20 : Phase 93 ; **aucune clé Venice ni OpenRouter dans
  l'environnement de cette mission**) ;
- merge, tag, release, publication npm (OC-D-13, OC-D-02).

</domain>

<interfaces>
## Interfaces attendues des Phases 90 et 91 (planifiées en parallèle, non lues)

La Phase 92 s'exécute **après** 90 et 91 (`Depends on`). Chaque plan 92 qui s'appuie sur une interface commence par
une tâche de **constat** (lecture + commande) et s'arrête (`blocked`, jamais d'improvisation) si le constat échoue.

- **I-90-a** — `plugin/opencode/package.json` porte les scripts `generate` (régénère `dist/`), `check:drift` (gate de
  dérive, sortie ≠ 0 en nommant les fichiers) et `test` (`node --test`). Si les noms diffèrent, le plan utilise les
  noms réels trouvés dans `package.json` / `README.md` du module, sans en créer de doublon.
- **I-90-b** — `dist/agents/*.md` (un fichier par agent généré, nom de fichier = id d'agent), `dist/commands/`,
  `dist/skills/`, `dist/scripts/` (copie des scripts partagés, dont `ensure-deps.sh` et `gsd-run.sh`).
- **I-91-a** — le plugin V2 publie, pour **chaque shell** lancé par OpenCode, `VF_PLUGIN_ROOT` (dossier du module
  installé, `dirname` de `import.meta.url` de l'entrée) et `VF_RUNTIME=opencode`, par `shell.hook("create.before")`
  (injection d'environnement **mesurée** : R6/R17 du spike, `VF_PROBE_INJECTED=yes` vu dans l'`env` de l'enfant).
  **P92-H-01** : le plan 91 ne la pose peut-être pas. Le plan 92-06 la constate ; absente, il la pose lui-même
  (un module `lib/` + une ligne d'enregistrement + un test à faux `ctx`), sans toucher aux hooks de garde.

</interfaces>

<decisions>
## Implementation Decisions

### Canal d'installation (OCED-20)

- **P92-D-01 (forme exacte du canal, mesurée).** Source : OC-D-02 ; mesure 2026-12-03 sur 2.4.4 avec un dépôt git
  réel (`git+file://`, mêmes sélecteurs que `github:`) :
  - `opencode plugin add '<spec>'` accepte les trois formes `#<branche à slash>::path:<dossier>`,
    `#semver:^2::path:<dossier>` (résolu sur des tags `vX.Y.Z`, préfixe `v` compris) et `github:<o>/<r>#…::path:…`
    (analysée : l'échec observé était l'absence de `package.json` au chemin, pas la syntaxe).
  - **Spécifications retenues** : `github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode` avant le
    premier tag (la branche suit les commits : OpenCode revérifie toutes les 24 h, doc `plugins`), puis
    `github:picmakpro/vibeflow-os#semver:^2::path:plugin/opencode` (suit les tags `vX.Y.Z` de la discipline de
    release). Un tag exact ou un hash épingle. **La branche doit être poussée pour que le canal marche** (geste de
    la Phase 93, jamais de cette phase).
  - `package.json` doit exister au chemin du `::path:` (sinon `NpmInstallFailedError … Could not read package.json`).
- **P92-D-02 (mécanique constatée de `plugin add` / `remove`, à écrire dans la doc et dans `install.sh`).**
  - `plugin add` écrit **dans la configuration globale seulement** (`<config OpenCode>/opencode.json`, clé V2
    `plugins`, chaîne de spécification **telle que saisie**) ; aucun drapeau projet. Sortie : `Plugin "…" installed
    and added to <fichier>`.
  - `plugin add` est **idempotent nativement** : une seconde exécution rend 0 et `… is already configured in
    <fichier>`.
  - `plugin remove` exige la **chaîne exacte** configurée et rend **0 même si elle est absente** (`… is not
    configured`) : la désinstallation lit donc la configuration pour retrouver la chaîne, elle ne devine pas.
  - `plugin list` a rendu « No plugins found » juste après un `add` réussi : **ne jamais s'en servir pour détecter**
    une installation ; lire le fichier de configuration.
  - Le paquet est posé sous `<cache>/opencode/npm/git-<dépôt>-<hash>/<epoch>/node_modules/vibeflow-opencode/`, où
    `<epoch>` change à chaque installation : **aucun chemin en dur**, la racine se lit par `import.meta.url` (I-91-a).
  - `remove` laisse le cache en place (à dire dans la doc ; pas de purge automatique).

### Amorce `install.sh` (OCED-21)

- **P92-D-03 (comportement).** Source : OC-D-01, OC-D-02. Bash 3.2 et Linux, sans dépendance au-delà de `awk`,
  `sed`, `curl` ou `brew`. Options : `--dry-run` (affiche les commandes, n'en exécute aucune), `--yes` (consentement
  non interactif), `--ref <réf>` (défaut : constante `DEFAULT_REF`), `--uninstall`, `-h`. Codes : 0 fait ou rien à
  faire · 1 échec · 3 confirmation absente ou état non vérifiable (jamais un vert) · 64 usage.
  1. Détecte OpenCode par `command -v opencode` puis `opencode --version`. **V2 ≥ 2.4 ?** sinon (absent, V1,
     illisible) : installation V2 **après confirmation**. Sans terminal interactif et sans `--yes` → rc 3.
  2. Voie d'installation : `brew install opencode` si `brew` existe (homebrew-core sert la V2, **mesuré** 2.4.4) ;
     sinon `curl -fsSL https://opencode.ai/v2/install` **téléchargé dans un fichier temporaire**, taille et
     `sha256` affichés, confirmation, puis `bash <fichier>`. **Jamais `curl … | bash`** (surface de confiance :
     l'amorce n'exécute pas du code qu'elle n'a pas montré). Après installation, `opencode --version` doit être
     ≥ 2.4, sinon rc 1.
  3. **V1 installée par npm** (`opencode-ai`) : l'amorce **n'y touche pas** (le programme d'installation V2 remplace
     le binaire V1, doc `migrate-v1`) ; elle affiche `npm uninstall -g opencode-ai` et sort en rc 3.
  4. Pose le plugin : si la configuration globale contient déjà la spécification → « déjà installé », **aucun
     appel** ; sinon `opencode plugin add '<spec>'`.
  5. `--uninstall` : lit la configuration globale, retrouve chaque chaîne `…vibeflow-os#…::path:plugin/opencode`,
     lance `opencode plugin remove '<chaîne>'` pour chacune, puis **affiche** (n'exécute pas, ADR-031) la commande de
     retrait du moteur : `npx -y @opengsd/gsd-core@^1 --opencode --global --uninstall` (drapeau `-u/--uninstall`
     **vu** dans l'aide de gsd-core 1.24.0).
  6. `<réf>` est validée contre `^[A-Za-z0-9._/^~:*-]+$` avant d'entrer dans une commande (aucune injection).
  7. Preuve en CI : bouchons `opencode`, `brew`, `curl`, `npx` dans un `PATH` jetable, trace des appels ; aucun
     réseau, aucune installation réelle.

### Moteur par runtime (OCED-22)

- **P92-D-04 (le runtime est un paramètre explicite, jamais détecté).** `VF_RUNTIME` ∈ {`claude` (défaut),
  `opencode`} ; toute autre valeur → erreur d'usage. **Pas de détection par l'environnement** : une OpenCode lancée
  depuis Claude Code hérite de `CLAUDE_CODE_*` (mesuré, MESURES-PRECOCES) et la détection inverse existe aussi. La
  variable est posée par le plugin dans les shells OpenCode (I-91-a) et par les commandes natives. **Sans elle,
  tout se comporte comme avant** : c'est la garantie « zéro régression Claude » du jalon.
- **P92-D-05 (`ensure-deps.sh` sous `opencode`).** Source : OC-D-02, OC-D-04 ; layout **mesuré** 2026-12-03 :
  `npx -y @opengsd/gsd-core@^1 --opencode --global` pose `<config OpenCode>/gsd-core/bin/gsd-tools.cjs` (et `VERSION`,
  `.gsd-runtime`, 36 agents `gsd-*` sous `<config OpenCode>/agents/`) ; `--local` pose `./.opencode/gsd-core/…`.
  - drapeau `--opencode` à la place de `--claude` (ligne d'installation ET message d'étape manuelle) ; mapping de
    scope inchangé (user → `--global`, project|local → `--local`) ;
  - `GSD_HOME_NEW` / `VERSION` dérivés de l'arborescence OpenCode (`./.opencode/gsd-core` puis
    `${OPENCODE_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/opencode}/gsd-core`) ; le filet de scope #165 est
    paramétré de la même façon ;
  - **états inapplicables**, dits en une ligne chacun, jamais silencieux : Superpowers (extension Claude Code),
    patch MCP de `gsd-executor` (frontmatter `tools:` propre à Claude, ADR-051), état `legacy` (propre à
    `~/.claude/get-shit-done`) ;
  - sous `claude` (défaut), la sortie et les appels sont **octet pour octet** ceux d'aujourd'hui.
- **P92-D-06 (`gsd-run.sh`).** Source : mandat ; layout ci-dessus. Cascade par défaut : les quatre candidats actuels
  **dans le même ordre**, puis un **5ᵉ candidat** (`./.opencode/gsd-core/bin/gsd-tools.cjs`, puis
  `${OPENCODE_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/opencode}/gsd-core/bin/gsd-tools.cjs`), tenté **après
  `PATH`** : toute invocation qui résolvait avant résout identiquement ; seules celles qui sortaient en 64 peuvent
  désormais aboutir. Sous `VF_RUNTIME=opencode`, les candidats OpenCode passent **juste après `GSD_TOOLS`** (avant
  `.claude`). Le message d'erreur 64 nomme les nouveaux candidats et `--opencode`. Sécurité (ADR-070 règle 2) : le
  candidat projet `./.opencode/gsd-core` est la même frontière de confiance que `./.claude/gsd-core`, **dit dans
  l'en-tête** ; aucun candidat dérivé de `git rev-parse --show-toplevel` ou de `pwd`.
- **P92-D-07 (`/vf-init` n'a plus de source Claude).** Mesure : `git ls-files | grep vf-init` rend 0 ;
  la façade `vf-*` a été supprimée en v2.0.0 (`CHANGELOG`, « suppression de la façade vf-* — modèle agentique »), le
  skill `~/.claude/skills/vf-init` du poste est un reliquat. **`/vf-init` est donc une commande native OpenCode**
  (P92-D-08), qui enchaîne :
  1. constat de version (`opencode --version` ≥ 2.4) ;
  2. **proposition** : `VF_RUNTIME=opencode VF_ENSURE_DRY_RUN=1 VF_ENSURE_FORCE=1 ensure-deps.sh` — affiche la
     commande `npx -y @opengsd/gsd-core@^1 --opencode --global` sans rien exécuter ;
  3. **confirmation** par l'outil `question` (portée : globale / projet) ; refus → arrêt propre ;
  4. seulement alors : `VF_RUNTIME=opencode VF_SCOPE=<user|project> ensure-deps.sh` (sans dry-run) ;
  5. pose de `experimental.subagent_depth: 2` par `vf-config.mjs depth` dans la configuration choisie (P92-D-11) ;
  6. propose `/vf-models <profil>` ; si du code existe, propose la cartographie ; `gsd-new-project` **uniquement sur
     confirmation explicite** (BOOT-04, jamais en autonomie).

### Commandes natives (OCED-22, 24, 26)

- **P92-D-08 (`native/`, copiée telle quelle par le générateur).** Les commandes `/vf-init`, `/vf-models`,
  `/vf-model-probe` n'ont aucune source Claude à convertir : elles vivent dans `plugin/opencode/native/commands/*.md`
  (écrites à la main, frontmatter V2 : `description`, `agent`). Le générateur gagne une étape `native` : copie
  `native/**` vers `dist/**` à chemin relatif identique, **erreur si une sortie générée occupe déjà ce chemin**.
  Motif : le gate de dérive (OCED-08) régénère et compare `dist/` : un fichier posé à la main dans `dist/` serait un
  écart ; le plugin 91 enregistre « tout ce qui est généré, et rien d'autre » (OCED-11) : `dist/` reste la seule
  source. Les commandes invoquent les outils par `"$VF_PLUGIN_ROOT/tools/…"` (I-91-a).

### Profils de modèles (OCED-23)

- **P92-D-09 (schéma et contenu).** Source : OC-D-07, `DECISIONS.md` §5, `MODELES-PAR-ROLE.md` §5.2. Fichiers
  `profiles/{venice,openrouter,direct}.json`, **donnée pure** (aucun code, aucune clé) :
  ```json
  { "profile": "venice", "released": "2026-12-03", "env": ["VENICE_API_KEY"],
    "roles": { "orchestrator": { "agents": ["…"], "model": "…", "fallback": "…", "uncensored": true, "gate": "R12" },
               "coder": {…}, "judge": {…}, "worker": {…} },
    "title": { "model": "…", "fallback": "…" },
    "providers": { … },
    "optional": { "uncensored_worker": { "model": "…" } } }
  ```
  - **rôle → agents** : `orchestrator` = `vibeflow`, `vibeflow-conductor` · `coder` = `vf-coder`, `vf-crafter`,
    `skill-creator` · `judge` = `vf-reviewer`, `vf-auditer`, `vf-design-judge`, `vibeflow-validator`,
    `gsd-plan-checker`, `gsd-verifier`, `gsd-code-reviewer`, `gsd-security-auditor`, `gsd-nyquist-auditor` ·
    `worker` = `gsd-phase-researcher`, `gsd-pattern-mapper`, `gsd-codebase-mapper`, `gsd-assumptions-analyzer`,
    `gsd-advisor-researcher`, `gsd-project-researcher`, `gsd-doc-classifier`, `gsd-doc-verifier`. Les `gsd-*` de
    codage (`gsd-executor`, `gsd-planner`, `gsd-debugger`, `gsd-code-fixer`…) **n'ont pas d'entrée** : ils héritent
    du modèle de l'agent qui les dispatche (`vf-coder`), règle documentée de V2 (« a subagent inherits the parent
    session's model »). Si la Phase 90 nomme un agent autrement, **le test de profils échoue** (P92-D-09 ci-dessous)
    et le plan corrige le profil, jamais l'inverse.
  - **modèles** (relevé du 2026-12-03, **chaque id recoupé sur trois sources le jour du cadrage** : API Venice
    `GET /models?type=text` (136 modèles, `supportsFunctionCalling: true` pour tous les ids ci-dessous),
    `https://models.dev/api.json` (`tool_call: true`) et le catalogue de OpenCode 2.4.4 lui-même, listé par
    `opencode models` avec clés factices : 118 modèles `venice`, 339 `openrouter`, 24 `zai`, 2 `deepseek`, 3
    `moonshotai`) :

    | Rôle | `venice` | `openrouter` | `direct` |
    |---|---|---|---|
    | orchestrateur | `venice/glm-5-3-flash-uncensored` · repli `venice/z-ai-glm-5-3` | `openrouter/z-ai/glm-5.3` · repli `openrouter/moonshotai/kimi-k3` | `zai/glm-5.3` · repli `moonshotai/kimi-k3` |
    | codeur | `venice/z-ai-glm-5-3` · repli `venice/deepseek-v4-1-flash-1017` | `openrouter/z-ai/glm-5.3` · repli `openrouter/deepseek/deepseek-v4.1-flash-1017` | `zai/glm-5.3` · repli `deepseek/deepseek-flash` |
    | juges | `venice/deepseek-v4-pro-0813` · repli `venice/z-ai-glm-5-3` | `openrouter/deepseek/deepseek-v4-pro-0813` · repli `openrouter/z-ai/glm-5.3` | `deepseek/deepseek-v4-pro` · repli `zai/glm-5.3` |
    | workers | `venice/deepseek-v4-1-flash-1017` · repli `venice/z-ai-glm-5-3-flash` | `openrouter/deepseek/deepseek-v4.1-flash-1017` · repli `openrouter/z-ai/glm-5.3-flash` | `deepseek/deepseek-flash` · repli `zai/glm-5.3-flash` |
    | titre | `venice/mistral-small-3-2-24b-instruct` · repli `venice/openai-gpt-oss-120b` | `openrouter/openai/gpt-oss-120b` · repli `openrouter/z-ai/glm-5.3-flash` | `deepseek/deepseek-flash` · repli `zai/glm-5.3-flash` |
    | option non censurée (hors rôles, opt-in) | `venice/deepseek-v4-1-flash-1017-uncensored` | — | — |

    Le repli de chaque ligne vient de `MODELES-PAR-ROLE.md` §5.2 (la table de `DECISIONS.md` §5 ne les donne que pour
    `venice`). **Une ligne = un repli** : `vf-config.mjs models <profil> --fallback <rôle>` écrit le repli d'un rôle.
  - **règles testées** (OCED-23) : orchestrateur `venice` = `venice/glm-5-3-flash-uncensored`, repli exact
    `venice/z-ai-glm-5-3` ; **aucun id de juge** (modèle ni repli) ne contient `uncensored`, `abliterat`, `heretic` ;
    **aucun modèle exclu ou retiré** (comparaison d'**id exact** après le préfixe fournisseur, jamais par
    sous-chaîne : `deepseek-v4-1-flash` est un préfixe de `deepseek-v4-1-flash-1017`, qui est valide) :
    `venice-uncensored-1-2`, `llama-3.3-70b`, `abliteration-abliterated-model-large-v2`, `deepseek-v4-flash-0731`,
    `deepseek-v4-1-flash` ; l'option non censurée n'apparaît dans aucun rôle ; chaque id d'agent d'un rôle existe
    dans `dist/agents/` ou est un `gsd-*` listé dans la table de référence du test ; `env` ne contient que des
    noms parmi `VENICE_API_KEY`, `OPENROUTER_API_KEY`, `ZHIPU_API_KEY`, `DEEPSEEK_API_KEY`, `MOONSHOT_API_KEY`.
  - un id peut disparaître du catalogue (Venice le dit lui-même : retraits chaque semaine) : `tools/check-profile-ids.sh`
    (hors CI : exige OpenCode et le réseau) relit `opencode models` avec des clés factices et nomme chaque id absent ;
    sans OpenCode il sort en rc 3 (« non vérifié »), jamais 0.

### Écrivain de configuration `/vf-models` (OCED-24)

- **P92-D-10 (`tools/vf-config.mjs models`).** Source : OC-D-08 ; **mesures 2026-12-03 sur 2.4.4** :
  - une configuration **JSONC avec commentaires et virgules finales** est lue ; `agents.<id>.model` (forme V2)
    s'applique à un agent défini en fichier **sans** `model` en frontmatter, primaire comme sous-agent ;
    `agents.title.model` est le modèle de titre ; un id à slash (`openrouter/z-ai/glm-5.3`) se découpe bien
    (`providerID` = `openrouter`, `id` = `z-ai/glm-5.3`) ;
  - **piège mesuré** : `agents.<id>` pour un agent **qui n'existe pas** crée un **agent fantôme de mode `primary`**
    (`ghost-agent mode=primary`, visible dans `debug agents`). L'écrivain n'écrit donc `agents.<id>.model` **que pour
    les ids connus**. Connus = sortie JSON de `opencode debug agents --standalone` lancé dans le dossier visé
    (source d'autorité : fichiers, plugin, gsd-core), sinon repli explicite sur le disque (`dist/agents/*.md` ∪
    `<config>/agents/*.md` ∪ `./.opencode/agents/*.md` ∪ agents intégrés), la source utilisée étant **dite** ;
    `--known-agents <fichier>` la fournit aux tests. Un id du profil inconnu est **listé comme non écrit**
    (`gsd-*` non encore posés par gsd-core, par exemple), jamais créé.
  - **clés touchées** : `agents.<id>.model` (ids connus du profil) et `agents.title.model`, rien d'autre. Une
    entrée `agent.<id>` V1 voisine n'est pas modifiée (la forme V2 l'emporte, doc `migrate-v1`).
  - **édition préservante** : module `tools/lib/jsonc.mjs` (analyseur à positions, sans dépendance) qui remplace la
    valeur d'une clé existante **octet pour octet ailleurs** ou insère un membre en conservant commentaires,
    virgules finales et indentation ; fichier invalide ou `agents` non objet → rc 2, **aucune écriture** ; écriture
    atomique (fichier temporaire puis `rename`). `--dry-run` imprime le diff et n'écrit rien.
  - **réversible** : chaque application écrit un registre `<fichier>.vf-undo.json` (chemins touchés et valeurs
    précédentes ou `absent`, **aucune clé API possible**) ; `--undo` restaure exactement (retire les clés qui
    étaient absentes). **Idempotent** : une seconde exécution ne modifie pas le fichier.
  - **une ligne** : `--set <agent>=<fournisseur/modèle>` écrit un seul agent ; l'équivalent manuel (une ligne
    `"vf-coder": { "model": "…" }` sous `agents`) est dans la doc.
  - **cible** : `--file <chemin>` > `--project` (`./opencode.jsonc` ou `./opencode.json`, sinon crée
    `./opencode.json`) > `--global` (défaut : `<config OpenCode>/opencode.jsonc` ou `.json` existant, sinon
    `opencode.json`). Ne lit ni n'écrit jamais `auth.json`.
- **P92-D-11 (`vf-config.mjs depth`).** Pose `experimental.subagent_depth: 2` (OC-D-04) ; absent ou < 2 → 2 ; déjà
  ≥ 2 → inchangé (dit). Même éditeur, même cible, même registre d'annulation.
- **P92-D-12 (providers V2, opt-in).** `--with-providers` applique le fragment `providers` du profil, **jamais par
  défaut** (OCED-24 : « ne touche que… »). Contenu **accepté sans avertissement par 2.4.4** (mesuré) :
  - `openrouter` : `providers.openrouter.models["z-ai/glm-5.3"].body.provider = { order: ["z-ai"],
    allow_fallbacks: false, data_collection: "deny" }` ; de même `deepseek/…` avec `order: ["deepseek"]` (épinglage
    fp8 / fournisseur d'origine, `MODELES-PAR-ROLE.md` §5.2) ;
  - `venice` : `providers.venice.body.venice_parameters.include_venice_system_prompt = false` (ceinture et
    bretelles : le fournisseur natif le coupe déjà, **P92-H-02**) ;
  - `direct` : rien (les fournisseurs natifs `zai`, `deepseek`, `moonshotai` lisent `ZHIPU_API_KEY`,
    `DEEPSEEK_API_KEY`, `MOONSHOT_API_KEY` ; vérifié dans `models.dev`) ;
  - **clés** : aucune écriture de `settings.apiKey` ; si un jour un fournisseur personnalisé l'exige, la **seule**
    valeur admise est l'une des cinq références `{env:…}` d'OCED-25. `{env:X}` vaut une chaîne **vide** si `X` n'est
    pas définie (doc `config`) : `vf-config.mjs show` et la sonde avertissent d'une variable absente.
  - **accepté ≠ effectif** : l'effet (le prompt système Venice est-il coupé ? `provider_name` d'OpenRouter) relève
    de R11 et R20, **Phase 93**. Le plan 92 ne l'affirme pas.

### Anti-clé, sonde, doc, CI (OCED-25 à 28)

- **P92-D-13 (gate anti-clé `tools/check-no-api-key.sh`).** Source : OC-D-09. Bash 3.2, balayage **par `awk`**
  (jamais `grep` : proxifié et tronquant sur ce poste, `check-machine-paths.sh`), `LC_ALL=C`. Univers : les fichiers
  **suivis** de `plugin/opencode/` (`git ls-files`), ou `--dir <dossier>` / `--file <fichier>` pour les tests et pour
  une configuration générée. Motifs : formes connues (OpenRouter `sk-or-v1-` + hexadécimal, DeepSeek `sk-` + 32
  hexadécimaux, Moonshot `sk-` + 40 alphanumériques ou plus, Zhipu `<32 hex>.<16 alnum>`, Venice
  `VENICE_(INFERENCE|ADMIN)_KEY_…`) et **génériques** (`apiKey` / `api_key` / `Authorization: Bearer` / variable
  `*_API_KEY=` suivis d'un littéral de 16 caractères ou plus `[A-Za-z0-9._-]`). **Seules références admises** : les cinq
  `{env:…}` d'OCED-25 ; toute autre valeur d'un champ `apiKey`, y compris `{env:AUTRE}` ou `{file:…}`, est KO.
  Codes : 0 propre · 1 clé trouvée (`fichier:ligne:fournisseur`, **valeur jamais imprimée**) · 2 non vérifiable
  (univers vide, balayage en échec : jamais un vert) · 64 usage. **Le gate ne se balaie pas lui-même** : ses motifs
  s'assemblent à l'exécution et la suite fabrique ses fausses clés par concaténation (mémoire : « un gate qui balaie
  le dépôt se balaie lui-même »). Preuve : une mutation rouge **par fournisseur** et par motif générique, les cinq
  références admises vertes, l'univers vide en rc 2, un passage du gate sur `plugin/opencode/` réel, et une
  configuration produite par `vf-config.mjs` balayée verte.
- **P92-D-14 (sonde `tools/vf-model-probe.mjs`).** Source : OC-D-10, `MODELES-PAR-ROLE.md` §5.4, `DECISIONS.md` R12.
  - **bac** : un laboratoire jetable (`git init`, agents `probe-main` primaire et `probe-leaf` caché copiés depuis
    `tools/probe/lab/`), `opencode run --format json --agent probe-main --model <fournisseur/modèle>` sur **au moins
    2 tours** (`--session` pour la reprise) ; recette par rôle (`tools/probe/recipes/<rôle>.json`) d'**au moins 20
    boucles** `read` / `edit` / `write` / `shell` / `subagent` (orchestrateur : dispatch et rapports ; codeur :
    gros fichier de 300 lignes à éditer ; juge : lecture seule ; worker : lecture et recherche) ; chaque opération est
    vérifiée **sur disque** (contenu attendu), pas sur la parole du modèle.
  - **compteurs** (6, qui se replient sur les 5 de §5.4) : `json_invalide`, `args_vides` (appel `{}` ou
    champ requis absent), `narration_sans_appel` (fin de pas `stop` avec texte et sentinelle de tour absente alors
    qu'il reste des opérations), `reasoning_400` (erreur 400 mentionnant `reasoning_content`), `appels_repetes` (≥ 3
    appels identiques consécutifs), `reponses_vides` (fin de pas sans texte ni appel). Analyse du NDJSON : `tool_use`
    (`part.tool`, `part.state.status` ∈ `completed|error`, `input`, `output`, `error`), `step_finish`
    (`part.reason`, `part.tokens`), `text`, `background_wait`, `error` — **schéma relevé sur des sorties réelles**
    de 2.4.4 (spike) ; les fixtures de test sont **synthétiques** (jamais une copie d'une sortie avec chemins ou
    identifiants de session).
  - **verdict par modèle × rôle** : compteurs tous à 0 → `garder` (avec la mention « n = 1 ») ; > 0 → nouvelle
    passe ; > 0 aux deux → `basculer sur le repli <id>` ; > 0 puis 0 → `instable (non reproductible)`.
  - **sans clé** : le fournisseur d'un modèle est lu dans l'id ; variable d'environnement absente (et
    `opencode auth list` ne le mentionne pas, **au mieux**) → ce modèle est `NON MESURÉ` avec le nom exact de la
    variable manquante, **aucun verdict**. La sonde joue alors la recette sur un modèle gratuit (défaut
    `opencode/deepseek-v4.1-flash-free`, relu dans `opencode models`) **comme témoin du harnais**, étiqueté « ne vaut
    pas pour <modèle> ». Codes : 0 seulement si tous les modèles visés sont mesurés et gardés · 1 basculer ou
    instable · 3 au moins un modèle non mesuré (jamais 0) · 64 usage.
  - testabilité : `--opencode <binaire>` (ou `VF_PROBE_OPENCODE`) pointe un **bouchon** qui rejoue du NDJSON
    synthétique ; un test par compteur et par verdict, plus la mutation « compteur ignoré → verdict faux ».
  - preuve réelle **non bloquante** : une passe contre le modèle gratuit avec OpenCode 2.4.4, consignée au SUMMARY
    (compteurs, durée), sans condition de succès (service gratuit, « limited time »).
- **P92-D-15 (doc FR et EN).** `docs/INSTALL.fr.md` et `docs/INSTALL.md`, plus un renvoi dans `README.md` du module.
  Plan : (1) OpenCode V2 en tête (`curl -fsSL https://opencode.ai/v2/install | bash` ou `brew install opencode`) ;
  (2) installation en une commande + `semver:^2` après le premier tag ; (3) l'amorce ; (4) premier `/vf-init` ;
  (5) fournisseurs : Venice (principal), OpenRouter, direct, **local** (Ollama / LM Studio, découverts seuls par la V2 ;
  modèle à outils et `num_ctx` suffisant) ; (6) clés : `/connect` ou variables d'environnement (les cinq noms),
  priorité « `auth.json` l'emporte sur l'environnement » (PROVIDERS §6, mesure R19 en Phase 93 : écrite comme
  **non mesurée**) ; (7) profils, `/vf-models`, surcharge en une ligne, repli, annulation ; (8) sonde ;
  (9) désinstallation ; (10) **limites** : profondeur 2, pas de blocage en fin de tour (relance bornée à 1), mémoire
  d'agent bornée à 200 lignes, pas de statusline, pas d'équivalent de `TaskStop`, `question` interdit aux workers,
  V1 refusée, cohabitation avec `.claude/`, canal par branche mobile avant le premier tag. **Parité testée** : les
  blocs de code des deux fichiers sont identiques et dans le même ordre ; chaque limite porte un marqueur
  `<!-- limite: <clé> -->` présent dans les deux ; les deux fichiers passent le gate anti-clé. Aucun chemin de machine.
- **P92-D-16 (job CI).** Un job `opencode-edition` dans `.github/workflows/ci.yml` (Linux, Node 24, `jq`, `bash`) :
  découverte **non vide** (≥ 1 fichier `*.test.mjs`, nombre de tests > 0, lu dans le rapport TAP), `node --test` sur
  `plugin/opencode/**/*.test.mjs` (glob entre guillemets, expansion par Node), gate de dérive (`check:drift`), gate
  anti-clé sur le dépôt, suites bash du module (profils, installeur, doc, gate). Non requis par le ruleset
  (additif) mais **doit être vert sur la PR**. Le commit qui touche `ci.yml` porte
  `Gate-Touche: .github/workflows/ci.yml — job de l'édition OpenCode (nouveau)` (un trailer par chemin, motif sans
  virgule). `.github/` est sous revue code owner `@picmakpro` (ROADMAP, note de la Phase 92).
- **P92-D-17 (versionnage).** `dev-orchestrator` : bump **minor non publié** (v2.31.1 → v2.32.0 : `VERSION`,
  `module.json`, `CHANGELOG.md`, même triade que `check-version-sync.sh`), motif : paramètre `VF_RUNTIME` des deux
  scripts. Module `opencode` : entrée de `CHANGELOG.md` de la Phase 92 sous la version posée par la Phase 90. **Aucune
  release racine** (OC-D-13, `CLAUDE.md` « Quand publier »).

### Amendements issus du plan-check (2026-12-03)

- **P92-D-04bis (amende P92-D-04).** `VF_RUNTIME` existe déjà dans le dépôt avec les valeurs `codex` et `kimi-code`
  (`plugin/_internal/runtime-cli-dispatch.sh` l. 16 et 97 : override de détection). Les rejeter casserait
  `/vf-update` sur un poste Codex, contre la garantie « zéro régression » de P92-D-04. Valeurs acceptées :
  `claude` (défaut), `opencode`, `codex`, `kimi-code` ; `codex` et `kimi-code` gardent **exactement** le
  comportement par défaut de `ensure-deps.sh` et `gsd-run.sh` ; toute autre valeur → erreur d'usage (64). Cette
  précision est celle du plan 92-01 (justifiée, mesurée sur le dépôt).
- **P92-D-10bis (traçabilité d'OCED-24).** Le texte d'OCED-24 cite `small_model` (forme V1) ; la clé réellement
  écrite est `agents.title.model` (forme V2 native, mesurée, doc `migrate-v1` : « `small_model` becomes the `model`
  selection for the built-in `title` agent »). C'est la même fonction (modèle des titres) sous la clé de la ligne
  OpenCode visée ; à consigner au SUMMARY du plan 92-05 pour la vérification de phase.

### Amendements issus de la re-validation `plancheck-92` (2026-12-04, OC-D-19 à OC-D-24)

Ces amendements **remplacent** les énoncés plus anciens de ce fichier quand ils les contredisent (P92-D-06, P92-D-08,
P92-H-01) ; les plans les citent.

- **P92-D-18 (précise et remplace P92-D-06 et P92-D-08 sur trois points ; OC-D-23 a, b, c).** (1) `gsd-run.sh` : sous
  `VF_RUNTIME` absent, vide, `claude`, `codex` ou `kimi-code`, le script garde **octet pour octet** les candidats,
  l'ordre, les codes de sortie et le stderr de la base ; **aucun 5ᵉ candidat « après PATH »**. Les candidats OpenCode
  n'existent que sous `VF_RUNTIME=opencode`, juste après `GSD_TOOLS`. Motif : le 5ᵉ candidat changeait un scénario
  observable sous Claude Code (un lab qui ne porte que `./.opencode/gsd-core`), contre la garantie zéro régression Claude.
  (2) L'étape `native` du générateur est **dans `buildDist`** (l'arbre écrit reste égal à `BUILD.files`) et
  `tests/build.test.mjs` met à jour son compte exact de commandes à la valeur réelle (autorisé par OC-D-23 a, seule
  modification d'un test des Phases 90 et 91). (3) Les commandes natives invoquent les outils par
  `"${VF_OPENCODE_ROOT}/tools/…"` et les scripts par `"${VF_OPENCODE_ROOT}/dist/scripts/…"` (OC-D-21), jamais par
  `VF_PLUGIN_ROOT`, alias du même dossier (OC-D-19).
- **P92-D-19 (sonde et refus du plugin ; OC-D-24 a, b).** Sur un poste où le plugin VibeFlow est chargé, il garde aussi
  le bac de la sonde. Un `tool_use` en erreur dont la sortie contient `VF-GARDE` n'est **jamais** attribué au modèle :
  il n'incrémente aucun compteur, la passe est `NON CONCLUANT (refus du plugin : <outil>)` et compte pour le code 3.
- **P92-H-01 (close par constat).** Le plugin 91 pose `VF_SESSIONS_DIR`, `VF_OPENCODE_ROOT`, `VF_PLUGIN_ROOT` et
  `VF_RUNTIME=opencode` (`lib/shell-env.js`) : le plan 92-07 constate, ne repose rien, ne touche ni `lib/` ni `index.js`.
- **P92-D-20 (limites d'INSTALL dérivées ; OC-D-23 d).** La liste des limites déclarées par la doc d'installation
  dérive des décisions en vigueur (OC-D-20, OC-D-22 c, OC-D-24 a, P91-D-14, limites du README du module), pas d'un
  nombre fixé : la liste attendue vit à un seul endroit de la suite de parité (92-08).
- **P92-D-21 (CI ; OC-D-23 e, OC-D-24 g).** Le job `opencode-edition` porte un `timeout-minutes` dérivé d'une durée
  mesurée dans un checkout git réel, joue `node --test` sous `--test-timeout` non nul, et **exclut** les campagnes de
  mutation (`tests/plugin/mut-*`, `test-plugin-v2.sh`) tant que le harnais n'est pas corrigé et prouvé.

### Hypothèses retenues faute de mesure (à confirmer en Phase 93)

- **P92-H-01** : le plugin 91 injecte `VF_PLUGIN_ROOT` et `VF_RUNTIME` (I-91-a) ; sinon le plan 92-06 le pose.
- **P92-H-02** : le fournisseur Venice de la V2 coupe `include_venice_system_prompt` ; le fragment P92-D-12 est
  accepté par la configuration mais son effet n'est pas mesuré (R11).
- **P92-H-03** : `agents.<id>.model` s'applique aussi à un agent **enregistré par le plugin** (mesuré seulement pour
  les agents définis en fichier, R8) ; si la Phase 93 mesure le contraire, le profil bascule sur des agents en
  fichiers générés (rebouclage vers 90).
- **P92-H-04** : l'épinglage OpenRouter par `body.provider` est honoré (R20).

### Claude's Discretion (conséquences, aucun choix neuf)

- noms internes des modules de `tools/lib/` ; découpage exact des cas de test ; forme textuelle des messages, dans
  la limite des codes de sortie et des libellés cités plus haut.

</decisions>

<canonical_refs>
## Canonical References

### Cadrage du jalon
- `.planning/workstreams/opencode/DECISIONS.md` — OC-D-01 à OC-D-18, matrice, §5 profils, §6 mesures R1-R22
- `.planning/workstreams/opencode/REQUIREMENTS.md` — OCED-20 à OCED-28
- `.planning/workstreams/opencode/ROADMAP.md` — Phase 92, critères de succès, note `Gate-Touche`
- `.planning/workstreams/opencode/research/PROVIDERS.md` — Venice, OpenRouter, directs, ordre de résolution des clés
- `.planning/workstreams/opencode/research/MODELES-PAR-ROLE.md` — rôles, replis, §5.4 recette d'adoption
- `.planning/workstreams/opencode/research/MESURES-PRECOCES.md` — R1, R2, R6-R10, R15-R17, R21 mesurés

### Code et doctrine du dépôt
- `plugin/dev-orchestrator/scripts/ensure-deps.sh` (l. ~84-217 scope, ~467-560 `ensure_gsd`, ~600-690 Superpowers,
  ~720-780 patch MCP) et `gsd-run.sh` (88 lignes, cascade de résolution)
- `plugin/dev-orchestrator/scripts/tests/test-dev-orchestrator.sh` (T2*, style `ok`/`ko`, bouchons `npx`) et
  `test-gsd-run.sh` (cas (e) : aucun candidat dérivé de `pwd`)
- `scripts/check-machine-paths.sh` (aucun chemin de machine dans un fichier suivi — vaut pour ce dossier de phase),
  `scripts/check-gate-touche.sh` (classe 4 : `ci.yml`), `scripts/check-version-sync.sh` (triade par module)
- `.github/workflows/ci.yml` (contrat de découverte non vide, Node 24, jobs existants)
- `CLAUDE.md` (densité, `Gate-Touche`, traçabilité des arbitrages, « Quand publier »)

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- Style de suite bash du dépôt : fonctions `ok`/`ko`, `LC_ALL=C`, bouchons posés dans un `PATH` jetable, trace des
  appels, compteurs d'atteinte (`test-dev-orchestrator.sh` T2u).
- `plugin/_internal/runtime-adapter/agent-to-codex.mjs` : précédent de Node ESM sans dépendance dans ce dépôt (aucune
  suite `node --test` n'existe encore : la Phase 90 inaugure `node --test`, le job CI de 92 la rejoue).

### Established Patterns
- Gate = script bash `awk`, codes 0 / 1 / 2 (non vérifiable, jamais un vert) / 64, suite à mutations.
- Un script partagé se paramètre **en repli** : le défaut garde son comportement, ses suites restent inchangées.

### Integration Points
- `plugin/opencode/dist/scripts/` reçoit une copie de `ensure-deps.sh` et `gsd-run.sh` : toute modification des
  sources impose `generate` puis `check:drift` vert avant le commit (sinon le gate de dérive rougit).
- Profils → `vf-config.mjs` → `opencode.json(c)` de l'utilisateur ; sonde → profils ; commandes natives → outils
  par `"$VF_PLUGIN_ROOT/tools/…"` ; doc → tout le reste (parité testée).

### Faits mesurés pendant le cadrage (bac isolé, OpenCode 2.4.4)
- `plugin add` (3 formes), idempotence, `remove` exact, `list` trompeur, emplacement du paquet : voir P92-D-01/02.
- `opencode models` avec clés factices : tous les ids de P92-D-09 présents ; sans clé, seuls les 10 modèles
  gratuits `opencode/*` sont listés.
- gsd-core `--opencode --global` : `<config>/gsd-core/bin/gsd-tools.cjs`, `--skills-root opencode` =
  `<config>/skills`.
- Configuration JSONC, `agents.<id>.model`, `agents.title.model`, fragment `providers` : acceptés sans avertissement ;
  agent fantôme par `agents.<id>` d'un id inconnu : P92-D-10.

</code_context>

<specifics>
## Specific Ideas

- `vf-config.mjs show` affiche, pour la configuration visée, le modèle effectif de chaque rôle du profil et les
  variables d'environnement manquantes : c'est la « une ligne » de lecture que la doc cite à côté de « une ligne » d'écriture.
- La sonde réutilise les replis du profil : le verdict `basculer` cite la commande exacte
  `vf-config.mjs models <profil> --fallback <rôle>`.

</specifics>

<deferred>
## Deferred Ideas

- Publication npm du plugin (OC-D-02) ; support OpenCode V1 (OC-D-01) ; agent worker non censuré livré (option de
  donnée seulement dans les profils) ; `provider_name` d'OpenRouter lu automatiquement par la sonde (R20, Phase 93).
- Purge du cache après `plugin remove` ; détection du runtime par l'environnement (écartée : P92-D-04).

</deferred>

---

*Phase: 92-installation-providers-et-profils-de-mod-les*
*Context gathered: 2026-12-03*
