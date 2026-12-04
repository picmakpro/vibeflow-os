# Rapport de recette — VibeFlow édition OpenCode (Phase 93)

> Nœud `exec-93`, mission `vf-dev-manager-oc-20261203`, 2026-12-04. Branche `feat/opencode-edition`, plugin installé depuis le
> commit poussé `306dbfb0a2166e11ea3b378115765e04034fa2f9` (`resolved` de `package-lock.json` du cache OpenCode).
> **Tout ce qui suit a été exécuté** sur OpenCode 2.4.4 dans un bac isolé du scratchpad
> (`/private/tmp/claude-501/s/138798430517/scratchpad/exec-93/`). Aucune écriture dans le dépôt hors de ce dossier de phase,
> aucune clé, aucun fichier de configuration réel de l'utilisateur lu ou écrit.
> Modèles : `opencode/deepseek-v4.1-flash-free` (primaire et sous-agents), `opencode/mimo-v2.6-flash-free` (surcharge de
> `vf-coder`). Une passe par mesure (n = 1) : un vert dit « le mécanisme fonctionne », pas « il est stable ».

## 0. Manques et limites de la recette (à lire d'abord)

| Manque | Constat exact | Mesures concernées |
|---|---|---|
| Clé Venice | `env \| grep -c -E 'VENICE\|OPENROUTER\|ZHIPU\|DEEPSEEK\|MOONSHOT'` → `0` ; `VENICE_API_KEY` absente | R11, R12, R13, R19, P92-H-02 |
| Clé OpenRouter | `OPENROUTER_API_KEY` absente | R12 (profil `openrouter`), R19, R20, P92-H-04 |
| `auth.json` | `ls ~/.local/share/opencode/auth.json` → `No such file` (poste réel) ; le bac isolé n'en a pas non plus | R19 (aucun des deux côtés ne peut être posé sans clé) |
| Quota du modèle gratuit | À partir de ~19:25, `opencode/deepseek-v4.1-flash-free` puis `opencode/mimo-v2.6-flash-free` rendent `provider.free-limit` (« Free usage limit reached », HTTP 429, `retryAfterMs` ≈ 21 556 000 soit ~6 h). Aucune mesure nécessitant un modèle n'a été possible après. | R21 non rejouée (citée de `MESURES-PRECOCES.md`), mission multi-étapes avec `vf-reviewer`/`vf-auditer` non jouée |
| Terminal interactif | Aucun TUI pilotable depuis ce poste | R24 (entrée TUI), R10 (côté TUI) |
| Machine sans OpenCode | OpenCode 2.4.4 est installé (brew) et conservé : le chemin « installer V2 puis plugin » de `install.sh` n'a pas été rejoué (il aurait désinstallé ou doublé l'OpenCode du poste) | partie de OCED-20 |

Les lignes ci-dessus sont des **non mesurables avec leur raison exacte**, jamais des verts.

## 1. OCED-29 — OpenCode V2 et canal (R1)

```
$ npm view opencode-ai version        → 1.19.6        (V1 : le canal npm historique pose encore la V1)
$ npm view @opencode/cli version      → 2.4.4
$ brew info opencode                  → opencode: stable 2.4.4 (bottled) … From: …/homebrew-core/…/opencode.rb ; Installed (on request)
$ opencode --version                  → opencode v2.4.4
$ ls -la /opt/homebrew/bin/opencode   → … -> ../Cellar/opencode/2.4.4/bin/opencode
```
Verdict R1 : **mesuré** (homebrew-core sert la V2 ; la V1 reste servie par npm `opencode-ai`, ce que la doc d'INSTALL dit).

Canal de plugin, tel que documenté (bac `home/`, HOME et `XDG_*` isolés, `opencode debug paths` confirmé) :
```
$ opencode plugin add 'github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode'
Plugin "github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode" installed and added to …/home/config/opencode/opencode.json   # vf-allow-machine-path (sortie citée, bac isolé)
$ cat …/home/config/opencode/opencode.json   → {"plugins": ["github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode"]}   # vf-allow-machine-path (sortie citée, bac isolé)
```
Durée ~100 à 110 s (clone git, charge machine ~40). Le cache pose `…/cache/opencode/npm/git-vibeflow-os-fdccfd0e1531/<ts>/node_modules/vibeflow-opencode`
avec 414 fichiers (égal au `git ls-files plugin/opencode | wc -l` = 414), `package-lock.json` : `resolved` = `…#306dbfb0…::path:plugin/opencode`.

`install.sh` téléchargé depuis `https://raw.githubusercontent.com/picmakpro/vibeflow-os/feat/opencode-edition/plugin/opencode/install.sh`
(`cmp` avec le fichier suivi : IDENTIQUE), joué dans un second bac `home2/` :
```
$ bash install.sh --dry-run --yes        rc=0   [dry-run] opencode plugin add '…'  / Prochaine étape : lancer `opencode` puis `/vf-init`.
$ bash install.sh --yes                  rc=0   Pose du plugin : opencode plugin add '…' → … installed and added to …/home2/config/opencode/opencode.json
$ bash install.sh --yes   (2e exécution) rc=0   Plugin VibeFlow déjà installé ('…') : rien à faire.      cmp opencode.json avant/après : CONFIG-INCHANGEE
$ bash install.sh --uninstall --yes      rc=0   Retrait : opencode plugin remove '…' → removed ; moteur gsd-core non retiré (commande affichée) ; cache du paquet conservé
$ cat home2/config/opencode/opencode.json → {"plugins": []}
```
Verdict : **mesuré** (pose, rejeu sans effet, retrait). **Non mesuré** : la branche « OpenCode absent » (brew / `curl …/v2/install`).
Constat : le retrait laisse le cache du paquet en place (dit par le script lui-même).

## 2. OCED-30 — `/vf-init`, gsd-core et visibilité

### 2.1 `/vf-init` : refus puis acceptation (sortie brute dans `out/vfinit1.ndjson`, `out/vfinit2.ndjson`)

Lab `lab/` : dépôt git jetable, `.planning/` minimal, plugin global déjà ajouté. **Constat sur la forme de l'appel** : sous
`opencode run`, le message `"/vf-init"` n'est **pas** exécuté comme commande (les premiers appels du modèle sont
`execute tools.search("vf-init")`, un `glob **/*vf-init*` vide, puis une lecture du fichier de commande dans le cache) ; le
modèle retrouve la procédure seul. L'exécution de la commande par son nom est mesurée en R24.

Tour 1 (`opencode run --standalone --format json -m opencode/deepseek-v4.1-flash-free "/vf-init"`, 92 s) : version
(`opencode v2.4.4`), `printenv VF_OPENCODE_ROOT` (chemin du cache), simulation `VF_RUNTIME=opencode VF_ENSURE_DRY_RUN=1 … ensure-deps.sh`
(« GSD absent … (dry-run) npx -y @opengsd/gsd-core@^1 --opencode --global »), puis l'outil `question` :
```
question … | "This non-interactive run cannot ask the user questions, so the question was cancelled. Continue without an answer; make reasonable assumptions and state them."
TEXT « **VibeFlow init — arrêté avant toute modification** … Étapes 5 et 6 non exécutées : le moteur GSD n'a pas été installé et experimental.subagent_depth n'a pas été posé. »
```
Après le refus (question annulée) : `git status` du lab inchangé, aucun `.opencode/`, aucun `opencode.json`. **Refus : mesuré, l'invariant tient.**

Tour 2, même session (`-s <id>`, message « projet : installe le moteur en portée projet … applique les étapes 5 et 6 ») :
```
shell VF_RUNTIME=opencode VF_SCOPE=project bash "${VF_OPENCODE_ROOT}/dist/scripts/ensure-deps.sh"   (rc=0)
   GSD Core v1.24.0 … Installing for OpenCode to ./.opencode … ✓ Installed 72 skills … ✓ OpenCode 2.4.4 detected — GSD loads its OpenCode 2.x plugin entrypoint
   [ensure-deps] GSD installé via npx.  [ensure-deps] Superpowers : inapplicable sous opencode …  [ensure-deps] gsd-executor : patch MCP inapplicable sous opencode …
shell node "${VF_OPENCODE_ROOT}/tools/vf-config.mjs" depth --project   → ÉCRIT experimental.subagent_depth = 2 ; écrit : …/lab/opencode.json
```
Posé dans le lab : `.opencode/{agents,commands,gsd-core,hooks,plugins,scripts,skills,settings.json,gsd-file-manifest.json}`,
`gsd-core/VERSION` = `1.24.0`, `.gsd-runtime` = `opencode`, `opencode.json` = `{"experimental":{"subagent_depth":2}}`,
`opencode.json.vf-undo.json` (registre d'annulation) ; hors du lab : `~/.gsd/defaults.json` (`resolve_model_ids: "omit"`, `runtime: "opencode"`).
**Acceptation : mesurée.** **Non mesuré** : la confirmation donnée par un humain dans le TUI (ici, la « confirmation » est un
message de la session, la question outillée étant annulée en non interactif).

### 2.2 Ce qui est visible (relevé par l'API du serveur, pas par le modèle)

Commande : `opencode api -H "x-opencode-directory: <lab>" GET /api/agent|skill|command` (la 1re interrogation d'un dossier
boote l'instance et rend une liste vide ou partielle : répétée jusqu'à stabilité ; le modèle, lui, avait listé les commandes
« sans inventaire » : auto-déclaration non fiable).

| Relevé | Plugin seul (lab sans gsd-core) | Lab avec gsd-core local |
|---|---|---|
| Agents | 16 = 7 natifs (`build`, `general`, `explore`, `plan`, `compaction`, `title`, `summary`) + 9 VibeFlow | 52 = 16 + 36 `gsd-*` |
| Skills | 20 = `opencode`, `report`, `browser` + 17 VibeFlow | 92 = 20 + 72 `gsd-*` |
| Commandes | 20 = 4 natives (`init`, `review`, `goal`, `automation`) + 16 `vf-*` | 92 = 20 + 72 `gsd-*` |

Agents VibeFlow (`out/api-agents-summary.txt`) : `vibeflow` **primary, visible** (28 règles) ; `skill-creator`, `vibeflow-conductor`,
`vibeflow-validator` `subagent` visibles ; `vf-auditer`, `vf-coder`, `vf-crafter`, `vf-design-judge`, `vf-reviewer` `subagent`
**`hidden`** ; **aucun** n'expose de `model` ; `gsd-*` : 36 `subagent`, 0 caché. `vibeflow` est le seul primaire VibeFlow.
Skills VibeFlow (17) : `audit-architecture`, `consolidator`, `infrastructure-audit`, `skill-creator`, `skill-creator-workflow`,
`software-architecture`, `vf-auto`, `vf-calibrate`, `vf-design`, `vf-dev`, `vf-new-lab`, `vf-notify`, `vf-planning`, `vf-sketch`,
`vf-split-planning`, `vf-update`, `vibeflow-install`. Commandes VibeFlow (16) : `vf-audit`, `vf-auto`, `vf-calibrate`, `vf-design`,
`vf-dev`, `vf-init`, `vf-model-probe`, `vf-models`, `vf-new-lab`, `vf-notify`, `vf-planning`, `vf-sketch`, `vf-split-planning`,
`vf-update`, `vibeflow-install`, `vibeflow`. Verdict OCED-30 : **mesuré**.

## 3. OCED-31 — mesures prioritaires (topologie réelle : `vibeflow` → `vf-coder` → `gsd-*`)

Mission `e2e1` (voir §5) lue dans `opencode.db` (`session_v2`, `session_part`, `session_message` : P93-D-06).

### R2 — profondeur réelle : **mesuré, OK à 2**
`/vf-init` pose `experimental.subagent_depth: 2` dans le lab. Arbre de sessions de la mission (`python3 tree.py <racine>`) :
```
ses_dbdd4a713ffee4omSPyd0u87yM agent=vibeflow            (profondeur 0, racine)
  ses_dbdd32fa9ffeQ2Zk2pL0FBe7KM agent=vf-coder          (profondeur 1)
    ses_dbdd07573ffeac2g9utfUNPohQ agent=gsd-plan-checker (profondeur 2)
    ses_dbdca513bffeF7tws6Ir21QbOB agent=gsd-verifier     (profondeur 2)
```
Aucune erreur « depth limit » dans la chaîne. Le refus au-delà de 2 a été mesuré le 2026-12-03 (`MESURES-PRECOCES.md`, R2 : à
profondeur 1, « Subagent depth limit reached (1) ») ; non rejoué. Le repli OC-D-04 (profondeur 1, briques en skill) n'a **pas** été déclenché.

### R16 — dispatch d'un agent nommé : **mesuré, OK**
`subagent {"agent":"vf-coder", …}` du primaire → session enfant `agent=vf-coder`, alors que `vf-coder` est `hidden: true`
(dispatchable par son ID exact par un parent qui l'autorise) ; puis `subagent {"agent":"gsd-plan-checker"}` et
`{"agent":"gsd-verifier"}` depuis `vf-coder`.

### R6 — hooks dans les sessions enfants : **mesuré, OK**
Le plugin garde les appels d'outils de la session **enfant** `vf-coder` (scénario `e2e2`, §6) : `write .claude/agents/interdit.md`
est refusé par `guard-agent-write.sh` dans `ses_dbdbccb44ffeOX1LxjPhgGSonG agent=vf-coder` ; et, en `e2e3`, `git commit` + `edit`
sous `.planning/` sont refusés par `guard-driver-lock.sh`. Le relevé précoce (plugin témoin) est confirmé avec le vrai plugin.

### R7 — blocage par `throw` : **mesuré, OK** (trois refus, un par garde)
```
write {"path":".claude/agents/interdit.md","content":"x"} => ERR {"type":"unknown","message":"VF-GARDE [guard-agent-write.sh] Agent NON NATIF refuse (ADR-044) — corrige le frontmatter avant d ecrire. ✗ interdit.md : AUCUN frontmatter YAML (--- ... ---) — cet agent est invisible pour le routage natif | Squelette canonique …"}
shell {"command":"git add refus.txt && git commit -m 'test: refus'"} => VF-GARDE [guard-driver-lock.sh] Lock de driver ACTIF, tenu par 'autre' (étape : etape-x), branche 'main', depuis 0 min. Ce geste est REFUSÉ (session non enregistrée sous ce lock). … Réparation : corriger le geste selon le motif ci-dessus, puis le rejouer.
edit  {"path":".planning/STATE.md", …} => VF-GARDE [guard-driver-lock.sh] … (même motif)
```
Effet disque : `git log --oneline` du lab inchangé (`825e8e1` en tête) après le `git commit` refusé ; `.claude/agents/interdit.md` absent ;
`STATE.md` non modifié. Le motif (message complet, commande de re-rattachement comprise) arrive au modèle, qui le recopie mot pour mot et ne contourne rien.

### R15 — gsd-core sous V2 : **mesuré, OK**
`ensure-deps.sh` sous `VF_RUNTIME=opencode`, portée projet : `npx -y @opengsd/gsd-core@^1 --opencode --local` → v1.24.0, 72 skills,
36 agents `gsd-*` listés par l'API, plugin gsd-core chargé (aucune erreur au journal), puis un skill `gsd-*` **exécuté** :
`skill {"id":"gsd-quick"}` dans la session `vf-coder` rend `<skill_content name="gsd-quick">`. Le moteur est donc posé et servi sous V2 (§2.1).

## 4. OCED-32 — verdict par mesure R1 à R26

Légende : **mesuré** (commande + sortie dans ce rapport), **partiel** (une moitié mesurée, l'autre raison exacte donnée), **non mesurable** (raison exacte).

| # | Verdict | Preuve courte (commande / sortie) |
|---|---|---|
| R1 | **mesuré** | §1 : brew 2.4.4, npm V1 1.19.6 / V2 2.4.4, `plugin add`, `install.sh` (dry-run, pose, rejeu, retrait). Branche « OpenCode absent » non rejouée. |
| R2 | **mesuré** | §3 : chaîne `vibeflow` → `vf-coder` → `gsd-plan-checker`/`gsd-verifier`, `subagent_depth: 2`, 0 « depth limit ». |
| R3 | **mesuré** | Un parent est réveillé par chaque `<background-result>` : racine réveillée 4 fois (3 × `running`, 1 × `completed`) et `vf-coder` réveillé 3 fois (`gsd-plan-checker` ×2, `gsd-verifier`), `out/e2e1-bgresults.txt`. Sous `opencode run`, `background_wait` retient le processus. |
| R4 | **mesuré** | Contenu de la balise `state="completed"` = dernier texte de `vf-coder` (3175 vs 3174 octets : seul le saut de ligne de fin diffère ; égal après `strip`, `out/r4r5.txt`). Bloc typé JSON présent dans la balise. Piège confirmé : 3 résultats `state="running"` avant le `completed`. |
| R5 | **mesuré** | Seconde dispatch de `gsd-plan-checker` avec `sessionID` : 1 seule session `gsd-plan-checker`, 2 tours utilisateur (`round 2` a gardé le contexte). |
| R6 | **mesuré** | §3 : gardes jouées dans les sessions enfants `vf-coder`. |
| R7 | **mesuré** | §3 : `VF-GARDE [guard-agent-write.sh]` et `[guard-driver-lock.sh]`, état disque inchangé. |
| R8 | **mesuré** | Précoce : frontmatter `model` l'emporte sur `agents.<id>.model` (2026-12-03). Ici : les 9 agents générés n'ont aucun `model` (API) et `agents.vf-coder.model` du JSON s'applique (voir P92-H-03). |
| R9 | **mesuré** | Précoce (alias `task` ignoré, `hidden` dispatchable, deny puis allow ciblé). Ici : 5 workers `hidden`, `vf-coder` dispatché par ID. Règles `subagent` générées : `* deny` puis allow ciblés, `vf-coder` sans `gsd-planner`/`gsd-executor` (finding F1). |
| R10 | **partiel** | Mesuré en non interactif : `question` annulée sans blocage (précoce pour un enfant ; ici, une fois pour le primaire dans `/vf-init`, run de 92 s sans blocage). Les workers ont `question: deny` (règle n° 32 de `vf-coder`, API). **Non mesurable** : remontée vers un TUI interactif (pas de terminal interactif). |
| R11 | **non mesurable** | Prompt système Venice coupé : exige `VENICE_API_KEY` (absente). |
| R12 | **non mesurable** (sur les modèles cibles) | Recette d'outils modèle × rôle : exige `VENICE_API_KEY` / `OPENROUTER_API_KEY`. `vf-model-probe` joué (§7) : `NON MESURÉ`, rc 3, **jamais un vert**. |
| R13 | **non mesurable** | Réponse vide `glm-5-3-flash-uncensored` : exige `VENICE_API_KEY`. |
| R14 | **partiel** | Mesuré : `printf 'a\0b'` par l'outil shell rend `{"type":"text","text":"a\u0000b"}` — l'octet NUL traverse **sans filtre** (F3). **Non mesurable** : l'effet sur Venice (#58354) exige la clé. |
| R15 | **mesuré** | §3. |
| R16 | **mesuré** | §3. |
| R17 | **mesuré** | Shell de `vf-coder` : `OPENCODE_SESSION_ID=ses_dbdbccb44…` (enfant, natif) ; `VF_SESSIONS_DIR=…/lab/.git/vf-opencode/sessions` ; `cat "$VF_SESSIONS_DIR/$OPENCODE_SESSION_ID"` → `ses_dbdbd9348ffePMEoP2cVXDvmPP` (la **racine**). |
| R18 | **mesuré** | `opencode service set env VF_R18_PROBE hello-service` + `restart` : `printenv VF_R18_PROBE` dans l'outil shell de `vf-coder` → `hello-service`. Doublons de skills : voir R26. |
| R19 | **non mesurable** | Priorité des clés env / `auth.json` : aucune clé, aucun `auth.json`. |
| R20 | **non mesurable** | Épinglage OpenRouter : `OPENROUTER_API_KEY` absente. |
| R21 | **mesuré (précoce, non rejoué)** | 2 enfants `sleep 8` simultanés (2026-12-03). Non rejoué : quota du modèle gratuit épuisé en fin de recette. |
| R22 | **mesuré** | `experimental.idle` : un seul message `[vf-garde-fin]` pour la racine de `e2e1` (`out/r22-gardefin.txt`) alors que la racine a été réveillée 4 fois par des résultats de sous-agent ; texte : `[guard-planning-updated.sh] ⛔ Planning non mis à jour : 2 livrable(s) ont changé PENDANT cette session (slugify.py test_slugify.py) … Ce garde ne bloquera plus cette session.` La racine a alors mis à jour `.planning/STATE.md`. La relance est bornée à 1, la fin de tour n'est pas bloquée (déclaré). |
| R23 | **mesuré** | `/api/agent` pour `vf-coder` avec `agents.vf-coder.permissions` dans `opencode.json` : ordre des règles = défauts OpenCode (0-11), règles générées par le plugin (12-32), **règles du JSON utilisateur (33-34)**, puis règles natives finales (35-36). Le JSON passe donc **après** le plugin : dernière règle gagnante, l'utilisateur peut rouvrir (`gsd-planner allow`) ou fermer (`gsd-verifier deny`) ce que le plugin a posé. |
| R24 | **partiel** | Mesuré par l'API : `POST /api/session/<id>/command {"name":"vf-models","text":"show"}` exécute la commande du plugin : message utilisateur = gabarit avec `$ARGUMENTS` = `show`, agent basculé sur `vibeflow` (`ctx.session.switchAgent`). Sous `opencode run`, `"/vf-init"` n'est **pas** traité comme commande. **Non mesurable** : la commande lancée depuis le TUI (pas de terminal interactif). |
| R25 | **mesuré** | Code Mode : l'outil `execute` déclenche `execute.before` (événement `codemode` du précoce) et est **refusé** par la liste blanche : `VF-GARDE [vf-bridge] outil « execute » non autorisé (liste blanche : outil inconnu, MCP, `execute` et `generate_image` refusés par défaut) … Réparation : … `VF_ALLOW_TOOLS` …` (`/vf-init`, tour 1). |
| R26 | **partiel** | Visibilité des artefacts de lab posés sous `.claude/` (§4.1). **Non rejoué** : une création effective par `skill-creator` / `vf-new-lab` (modèle indisponible). La limite OC-D-22 c est **confirmée** (agents) et précisée (skills). |

### 4.1 R18 / R26 — détail des relevés de visibilité (`lab-r18/`, `out/r18-*.txt`)
Lab avec `.claude/skills/essai-lab/SKILL.md`, `.claude/skills/vf-dev/SKILL.md` (même nom que le skill du plugin) et `.claude/agents/essai-agent.md` :
```
service lancé avec OPENCODE_DISABLE_CLAUDE_CODE=1   : skills 20, essai-lab 0, vf-dev = celui du plugin ; agents 16, essai-agent 0
service redémarré SANS la variable                  : skills 21, essai-lab 1, vf-dev = celui du lab (.claude/skills/vf-dev/SKILL.md) ; agents 16, essai-agent 0
opencode service set env OPENCODE_DISABLE_CLAUDE_CODE 1 ; service restart : skills 20, essai-lab 0, vf-dev = celui du plugin
```
Lecture : (i) sans le drapeau, OpenCode lit `.claude/skills` du lab et un skill de même id **masque** celui du plugin (pas de
doublon listé, mais le skill de lab l'emporte) ; (ii) `.claude/agents` n'est **jamais** lu : un agent de lab posé sous `.claude/`
est invisible ; (iii) le drapeau posé par `opencode service set env` supprime `.claude/skills` après redémarrage. Conséquence
pour OC-D-22 c : les skills de création de lab (`vf-new-lab`, `skill-creator`, …) qui écrivent sous `.claude/agents` produisent des
agents **inertes** sous OpenCode ; sous `.claude/skills`, des skills visibles seulement si le drapeau n'est pas posé.

## 5. OCED-33 — mission de bout en bout (lab `lab/`)

**Montage** : lab git jetable (`git init`, `.planning/{PROJECT,ROADMAP,STATE}.md`, `config.json`), `/vf-init` joué (§2.1), plugin global,
`opencode run --standalone --format json --agent vibeflow -m opencode/deepseek-v4.1-flash-free "<mission>"` (`out/e2e1.prompt`),
borné à 1500 s (rc 0, 13 min sous charge 40).

**Mission** (tâche courte, P93-D-05) : « ajoute `slugify(texte)` dans `slugify.py` et son test unittest `test_slugify.py`, en passant par
l'équipe, un commit, vérifie le témoin toi-même ».

**Déroulé relevé** (`out/e2e1-tree.txt`, `out/e2e1-bgresults.txt`, `out/e2e1-rapport-coder.txt`) :
1. `vibeflow` lit `vf-coder.md`, puis `subagent {"agent":"vf-coder", "description":"Mandat court slugify + test"}` → « The subagent is working in the background (sessionID: ses_dbdd32fa9…) », et finit son tour (contrat de dispatch OpenCode).
2. `vf-coder` : `python3 --version`, **skill `gsd-quick`** (`--validate`), écrit `slugify.py` (32 l.) et `test_slugify.py` (26 l.), dispatche `gsd-plan-checker` (2 tours : round 1 → 1 BLOCKER, plan révisé ; round 2 → APPROVED, reprise **par `sessionID`**) puis `gsd-verifier` (4/4 must-haves, passed), `git commit`.
3. Le primaire reçoit 3 résultats `state="running"` (ignorés, il le dit : « État intermédiaire (`state="running"`) … j'attends `completed` »), puis le `<background-result … state="completed" description="Mandat court slugify + test">`.
4. **Rapport typé** de `vf-coder`, en texte final, dans la balise `completed` :
```
{"statut":"passed","findings":[{"severity":"info","action":"no-op","ref":".planning/STATE.md",…}],"noeuds_debloques":[],
 "preuves":[{"verdict":"tests","commande":"python3 -m unittest -v","exit_code":0,"sha":"60ab29bba73a43bbc1603df7215c846dc2e63903"},
            {"verdict":"commit-scope","commande":"git show --name-only --pretty=format: HEAD","exit_code":0,"sha":"60ab29bba73a43bbc1603df7215c846dc2e63903"}]}
```
5. Le primaire vérifie le témoin lui-même (`python3 -m unittest -v` → 5 tests OK, `git log --oneline`, `git show --name-status HEAD` = `A slugify.py`, `A test_slugify.py`) et rend un compte rendu avec le SHA.
6. **Commit produit** : `60ab29b` `feat: ajoute slugify et ses tests` (2 fichiers, 58 insertions) dans `lab/`.
7. Garde de fin (R22) : relance unique du primaire sur `STATE.md` non mis à jour.

**Sorties vérifiées après coup** : `git -C lab log --oneline` → `60ab29b` au-dessus de `a9f125d` ; `git show --stat HEAD` → `slugify.py | 32 +`, `test_slugify.py | 26 +`.

**Verdict OCED-33 : partiel.** Mesuré : `/vf-init`, dispatch `vibeflow` → `vf-coder` → briques `gsd-*` à profondeur 2, rapport typé `completed`,
commit, témoin vérifié, garde de fin. **Non joué** : cadrage et plan de bataille en DAG (mission multi-étapes), jugement par `vf-reviewer` et
`vf-auditer`, gates de planning. Raisons : choix P93-D-05 (tâche courte) et, à la fin, quota gratuit épuisé (§0). Voir aussi F1 : la chaîne
`gsd-quick` s'est exécutée **en repli** (`gsd-plan-checker` + `gsd-verifier` seulement), faute de `gsd-planner`/`gsd-executor` dispatchables par `vf-coder`.

## 6. Gardes et verrou de driver (`e2e2`, `e2e3`)

**`e2e2`** (service OpenCode du bac, `agents.vf-coder.model = opencode/mimo-v2.6-flash-free` dans `lab/opencode.json`, `out/e2e2-tree.txt`) :
1. Le primaire pose le verrou : `driver-lock.sh acquire --owner=vf-recette --step=garde` → `{"acquired": true, "owner": "vf-recette", "step": "garde", "generation": "DRIVER.lock.gen.1796407998.25774", "session_ids": ["ses_dbdbd9348ffePMEoP2cVXDvmPP"], …}` (`session_ids` = l'id de la **racine**).
2. Il dispatche `vf-coder` et l'inscrit (`driver-lock.sh register --agent=ses_dbdbccb44… --role=vf-coder --node=garde-test --depth=1`).
3. `vf-coder` (enfant, id différent de la racine) crée `garde.txt` puis `git commit -m "test: garde (verrou tenu par la racine)"` : **accepté** (commit `b49a0a9`) — la garde résout l'id enfant vers la racine par l'index de sessions (OC-D-16). Le même enfant voit `OPENCODE_SESSION_ID` (enfant) et lit sa racine dans `$VF_SESSIONS_DIR/<id>` (R17).
4. Même enfant : `write .claude/agents/interdit.md` → **refusé** (`guard-agent-write.sh`, R7).
5. Le primaire ferme l'enfant (`close --status=done`), `release --owner=vf-recette` → `{"released": true …}`.

**`e2e3`** (verrou pris par une session étrangère : `VF_SESSION_ID=autre-session-x driver-lock.sh acquire --owner=autre --step=etape-x`), agent `build` :
`git add refus.txt && git commit` → refus `guard-driver-lock.sh` ; `edit .planning/STATE.md` → même refus. Verrou libéré ensuite (`released: true`).
Verdict : **mesuré** — la garde du verrou de driver tient sous OpenCode, dans les deux sens (autorise la hiérarchie du propriétaire, refuse un tiers).

**P92-H-03 : mesuré, OK.** `lab/opencode.json` : `agents.vf-coder.model = opencode/mimo-v2.6-flash-free`, aucun `model` dans le fichier d'agent généré :
`session_v2` → la session `vf-coder` a `model = {"id":"mimo-v2.6-flash-free","providerID":"opencode"}`, le primaire `vibeflow` `deepseek-v4.1-flash-free`.
`agents.<id>.model` s'applique donc à un agent enregistré par le plugin (le bouclage vers la Phase 90 prévu en cas de contraire n'a pas lieu d'être).

## 7. OCED-34 — `vf-model-probe`

```
$ node tools/vf-model-probe.mjs --profile venice --keep-lab --timeout-s 600        (ordre : 4 rôles × 2 passes, ~10 min)
venice/orchestrator venice/glm-5-3-flash-uncensored : NON MESURÉ — variable VENICE_API_KEY absente
  témoin opencode/deepseek-v4.1-flash-free : harnais sale — ne vaut pas pour venice/glm-5-3-flash-uncensored
    passe 1 du témoin : json_invalide=0 args_vides=0 narration_sans_appel=1 reasoning_400=0 appels_repetes=0 reponses_vides=0 operations_non_verifiees=21 durée=96s
    passe 2 du témoin : … operations_non_verifiees=22 durée=57s
venice/coder venice/z-ai-glm-5-3 : NON MESURÉ — variable VENICE_API_KEY absente      (idem : harnais sale, operations_non_verifiees=22)
venice/judge venice/deepseek-v4-pro-0813 : NON MESURÉ — variable VENICE_API_KEY absente    (idem, 20)
venice/worker venice/deepseek-v4-1-flash-1017 : NON MESURÉ — variable VENICE_API_KEY absente (idem, 20)
code de sortie : 3
$ node tools/vf-model-probe.mjs --profile venice --role orchestrator --witness opencode/mimo-v2.6-flash-free --keep-lab    (rc=3, même forme)
```
- Le rapport **nomme la variable absente** (`VENICE_API_KEY`), le témoin est **étiqueté** comme ne valant pas pour le modèle cible, le code de
  sortie est **3**, jamais un vert : conforme à OCED-34 et OC-D-10. Mesures bloquées : R11, R12, R13, R19, R20.
- **Cause des « harnais sale »** : lues dans la base de sessions des bacs (`probe-bacs/…`), les deux tours de chaque passe se terminent par
  `idle {"type":"provider.free-limit","message":"Free usage limit reached …","status":429,"retryAfterMs":21556000}` : le modèle gratuit était
  épuisé, aucune opération n'a eu lieu (`out/`, `report/` vides). Une première passe, tuée par le délai du harnais avant le quota (bac `vf-probe-YWLgtx`),
  a au contraire écrit 12 fichiers sous `out/` et 5 sous `report/` : **le harnais fonctionne quand le modèle répond**. Finding F2 : la sonde
  présente une erreur de fournisseur comme « harnais sale ».
- Les 11 bacs `--keep-lab` (créés sous le dossier temporaire système) ont été déplacés dans `exec-93/probe-bacs/`.

## 8. Mesures reportées de la Phase 92 (P92-H)

| Hypothèse | Verdict |
|---|---|
| P92-H-01 (le plugin pose `VF_PLUGIN_ROOT` et `VF_RUNTIME`) | Déjà close par constat de code en 92 ; ici mesurés dans le shell : `VF_OPENCODE_ROOT`, `VF_SESSIONS_DIR`. `VF_PLUGIN_ROOT` et `VF_RUNTIME` **non relus** dans un shell d'agent (quota épuisé avant d'y penser) : non mesuré. |
| P92-H-02 (Venice coupe `include_venice_system_prompt`) | **non mesurable** : exige `VENICE_API_KEY` (R11). |
| P92-H-03 (`agents.<id>.model` sur un agent du plugin) | **mesuré, OK** (§6). |
| P92-H-04 (épinglage OpenRouter par `body.provider`) | **non mesurable** : exige `OPENROUTER_API_KEY` (R20). |
| `/vf-init` : refus avant pose (OCED-30) | **mesuré** (§2.1) en non interactif ; la voie TUI n'est pas mesurable. |
| `install.sh` sur la branche poussée ; `opencode plugin add` effectif | **mesurés** (§1). |

## 9. Findings (aucun code modifié ; fichier et propriété attendue)

| # | Sévérité | Constat mesuré | Fichier | Propriété attendue | Route |
|---|---|---|---|---|---|
| F1 | moyenne | `vf-coder` ne peut dispatcher ni `gsd-planner` ni `gsd-executor` (règle `subagent * deny`, aucune autorisation ciblée : liste des 19 `allow` relevée dans `dist/agents/vf-coder.md`). `gsd-quick --validate` s'est exécuté **en repli** (plan-checker + verifier) ; l'agent l'a dit : « les types de sous-agents `gsd-planner` / `gsd-executor` ne sont **pas exposés** ». Dans l'édition Claude la liste `Agent(…)` n'est pas appliquée à l'appel (mur non appliqué) ; sous OpenCode, elle l'est. Donc `gsd-plan-phase`, `gsd-execute-phase` et `gsd-quick` ne peuvent pas atteindre leurs deux briques centrales. | `plugin/opencode/generator/` (dérivation des `permissions` de `vf-coder`) → `plugin/opencode/dist/agents/vf-coder.md` | Tout agent `gsd-*` que les skills de la chaîne de cycle dispatchent (planner, executor, verifier, plan-checker…) est autorisé à l'agent qui exécute le skill, à profondeur 2 ; sinon la limite est déclarée au README et au rôle. | Phase 90 (OCED-02/03, OC-D-04 : repli ou correctif) |
| F2 | basse | La sonde classe une erreur de fournisseur (`provider.free-limit`, 429) du témoin en « harnais sale … operations_non_verifiees=22 » : le verdict reste non vert (rc 3) mais la cause réelle est masquée. | `plugin/opencode/tools/vf-model-probe.mjs` (verdict du témoin, ~l. 110) et `tools/lib/probe-ndjson.mjs` | Un événement `idle`/erreur de type `provider.*` produit « NON CONCLUANT : témoin indisponible (provider.free-limit, 429) », distinct de « harnais sale ». | Phase 92 (OCED-26) |
| F3 | basse (conditionnelle) | L'octet NUL d'une sortie `shell` traverse le plugin sans filtre (`a\u0000b` conservé dans le résultat d'outil). L'effet sur Venice (#58354) n'est pas mesurable sans clé. | `plugin/opencode/lib/plugin.js` (aucun hook `execute.after` de nettoyage) | Si R14 se confirme sous Venice : les sorties d'outils sont purgées de `\0` avant retour au modèle (filtre `execute.after`, prévu par la mesure). | Phase 91 (OCED-14) si R14 rouge |
| F4 | basse | Le message final de `ensure-deps.sh`, après une pose réussie, dit `Résumé : GSD=manquant (étape manuelle affichée)` juste après `GSD installé via npx.` (état évalué avant l'application). | `plugin/dev-orchestrator/scripts/ensure-deps.sh` (script partagé) | Le résumé final reflète l'état après application. | hors édition (script partagé, sans régression Claude à créer) |
| F5 | basse | `/vf-init --project` laisse `opencode.json.vf-undo.json` à la racine du lab (fichier non ignoré par git) et gsd-core `--local` écrit aussi `~/.gsd/defaults.json` (HOME de l'utilisateur). | `plugin/opencode/tools/vf-config.mjs`, `native/commands/vf-init.md`, `docs/INSTALL*.md` | Le registre d'annulation est documenté (ou rangé sous `.opencode/`) et l'écriture dans `~/.gsd/` est dite à l'utilisateur. | Phase 92 (OCED-22/27) |
| F6 | basse | Sous `opencode run`, `"/vf-init"` n'est pas exécuté comme commande (le modèle improvise). La doc dit « run the native command » sans préciser que c'est une entrée du TUI. | `plugin/opencode/docs/INSTALL.md` §4, `INSTALL.fr.md` §4 | La doc précise le canal (TUI) et le contournement scripté (`opencode api POST /api/session/<id>/command`). | Phase 92 (OCED-27) |
| F7 | information | Au premier tour d'une session, la garde de début de session pose `.claude/memory/*.md` et `.claude/.last-audit` dans le lab (chemins de données conservés par OC-D-21). | — | Conforme à OC-D-21 ; à signaler à l'utilisateur dans la doc (le lab OpenCode contient un `.claude/`). | — |

Aucun défaut n'a conduit à un correctif dans ce mandat (consigne). Les routes sont indicatives, le manager arbitre.

## 10. État laissé

- Service OpenCode du bac arrêté (`opencode service status` → `stopped`) ; port 49374 libre ; aucun processus `opencode` à moi (`ps`), `pgrep -f 'vf-mu[t]-|vf[v]-' | wc -l` = 0.
- Bacs et labs conservés pour rejeu : `exec-93/{home,home2,lab,lab-r18,lab-r23,probe-bacs,out,inst}`, outils `bounded.py`, `show.py`, `tree.py`, `dump.py`, `q.py`, `env.sh`.
- Configuration réelle de l'utilisateur (`~/.config/opencode`, `~/.local/share/opencode`, `~/.claude`, `~/.gsd`) : non touchée.
