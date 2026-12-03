# VIBEFLOW-DEPENDANCES — inventaire des dépendances Claude Code (mission « édition OpenCode »)

Nœud `rech-inventaire`, 2026-12-03. Base : worktree `opencode-edition`, branche
`feat/opencode-edition`, HEAD `de19669b` (v2.76.0). Lecture seule.

**Convention** : **mesuré** = commande exécutée ici, sortie citée · **lu** = lecture de code/doc
avec fichier:ligne · **dérivé** = déduction de lecture, jamais exécutée · **hérité** = chiffre des
Phases 37/38, non re-mesuré. Comptages faits par `git grep -c` / `git ls-files` (pas de proxy rtk)
et recoupés par `/usr/bin/grep -rc` sur 3 motifs (AskUserQuestion 326/112, SendMessage 114/31,
CLAUDE_PLUGIN_ROOT 77/27 : identiques). `git ls-files plugin | wc -l` = 884 = `find plugin -type f`.

`W=/Users/makwilmak/vibeflow-os/.claude/worktrees/opencode-edition` dans toutes les commandes.

---

## 1. Inventaire des modules

Commandes : agents = `git ls-files plugin | grep -E '^plugin/[^/]+/(AGENT\.md|agents/[^/]+\.md)$'`
(37) ; skills = `git ls-files 'plugin/*SKILL.md' | grep -v -e /reference/ -e /tests/` (24) ;
scripts hors tests = `git ls-files plugin | grep -E '\.(sh|py|cjs|js|mjs|ts|tsx)$' | grep -v /tests/`
par module ; hooks = entrées `command` des `plugin/*/hooks/hooks.json` (jq) — **32 au total**,
recoupé par somme par événement (22+5+2+1+1+1). Fermeture du preset `dev` :
`bash plugin/_internal/resolve-preset.sh dev` (mesuré).

| Module | v | Agents | Skills | Scripts¹ | Hooks | Requiert | Édition OpenCode gouv.+dev |
|---|---|---|---|---|---|---|---|
| conductor | 1.53.2 | 1 (`vibeflow-conductor`) | 5 | 43 | 11 (Pre 2, SessionStart 8, Stop 1) | planning-core, validator, skill-creator | **Cœur** — gates, DAG, driver-lock, team-kernel, mandatory |
| planning-core | 2.10.0 | 0 | 1 | 9 | 6 (SessionStart 4, UserPromptSubmit 1, Stop 1) | — | **Cœur** — socle `.planning/` |
| consolidator | 1.12.0 | 0 | 1 | 11 | 7 (Pre 2, Post 1, SessionStart 3, SessionEnd 1) | — | **Cœur** — registres, mandatory |
| dev-orchestrator | 2.31.1 | 5 (head + 4) | 2 | 16 | 6 (SessionStart) | conductor, design-orchestrator | **Cœur** — équipe de dev |
| design-orchestrator | 1.5.17 | 4 (head + 3) | 2 | 1 | 0 | conductor | **Requis** (dépendance dure ; `vf-crafter`/`vf-design-judge` dans l'allowlist du manager dev) |
| validator | 1.3.6 | 1 | 0 | 0 | 0 | consolidator, infrastructure-audit, audit-architecture | **Oui** (fermeture `dev`) |
| infrastructure-audit | 1.3.7 | 0 | 1 | 1 | 1 (SessionStart) | — | **Partiel** — audite le runtime *Claude Code* (`references/claude-code-runtime.md`) : à re-cibler |
| audit-architecture | 1.0.5 | 0 | 1 | 0 | 0 | — | **Oui** (doc pure) |
| skill-creator | 1.1.3 | 1 (+3 agents d'éval internes au skill) | 2 | 10 | 0 | — | **Partiel** — `run_eval.py`/`improve_description.py` appellent `claude -p` |
| software-architecture | 1.6.4 | 0 | 1 | 2 | 1 (PreToolUse, bloquant) | — | **Oui** (preset `dev-audite`, garde 300 L) |
| `_internal` (engine) | — | — | — | 9 | — | — | **À adapter** — `vibeflow-update.sh` (4 530 l.), `merge-hooks.sh`, dispatch runtime, adaptateur Codex |
| installer | — | — | 1 | 2 | — | — | **À adapter** (`/vibeflow-install`) |
| commands | — | — | — | — | — | — | **À adapter** — 8 slash-commands (`plugin/commands/*.md`) |
| reference | 2.6.0 | 0 | 0² | 3 | 0 | — | Optionnel (doc) |
| mobile-test / mobile-test-team | 1.0.5 / 1.4.9 | 0 / 3 | 1 / 0 | 1 / 0 | 0 | — / mobile-test | Optionnel (`vf-test-orchestrator` = agent optionnel du manager dev) |
| cockpit | 1.4.0 | 0 | 1 | 127 | manifeste plugin → mod TSX | — | **Non** — mod d'interface Claude Code (`signal/hooks/register.tsx`) + `claude -p` |
| business / content / growth / product bundles | 2.0.x / 1.1.1 | 5 / 5 / 5 / 6 | 1 chacun | 0–1 | 0 | conductor… | **Non** (hors périmètre gouv.+dev) |
| kpi-analyst | 1.0.8 | 1 | 1 | 2 | 0 | planning-core, consolidator | Non |

¹ hors `tests/`. ² 4 `SKILL.md` gabarits sous `reference/content/methodology/templates/` exclus.
Suites de test : 178 `test-*.sh` (`git ls-files 'plugin/**/tests/test-*.sh' | sort -u | wc -l`).

**Fermeture mesurée du preset `dev`** (9 modules) : audit-architecture, conductor, consolidator,
design-orchestrator, dev-orchestrator, infrastructure-audit, planning-core, skill-creator,
validator ; `dev-audite` ajoute software-architecture (10). **Périmètre de l'édition proposé** =
cette fermeture de 10 + `_internal` + installer + commands → **12 agents** (conductor, validator,
skill-creator, head dev + 4, head design + 3) et **17 skills**, sur 37/24.

`plugin/.claude-plugin/plugin.json` : `skills: ./installer`, `hooks: ./cockpit/signal/hooks/hooks.json`
(mod TSX, Claude-only). Précédent Codex : `plugin/.codex-plugin/plugin.json` (`skills:
./installer`, `agents: null`, `hooks: {}`) + `_internal/runtime-adapter/` (agent-to-codex.mjs 297 l.,
register-codex-agent.sh 223 l.) — **aucun équivalent OpenCode n'existe** (`git grep -ci opencode --
plugin ':!**/tests/**'` : 12 fichiers, tous commentaires/messages de dégradation, sauf la cascade
`detect_agent_runtime` de `runtime-cli-dispatch.sh:102`).

---

## 2. Primitives Claude Code consommées

Commande type (périmètre **édition**, hors tests et CHANGELOG) :
`P=(plugin/{conductor,planning-core,consolidator,validator,infrastructure-audit,audit-architecture,skill-creator,dev-orchestrator,design-orchestrator,software-architecture,_internal,commands,installer}); git grep -cE "<motif>" -- "${P[@]}" ':(exclude,glob)plugin/**/tests/**' ':(exclude,glob)plugin/**/CHANGELOG.md'`
(colonne « Édition ») ; même motif sur `plugin` entier, tests compris (colonne « Tout »).

| Primitive | Édition (sites / fichiers) | Tout `plugin/` | Fichiers exemples | Équivalent OpenCode (statut) |
|---|---|---|---|---|
| Dispatch `Task(`/`Agent(` | 107 / 26 | Task 121/27 · Agent 236/51 | `dev-orchestrator/AGENT.md` (18), `references/head-governance.md`, `conductor/scripts/check-agents.sh` | outil `task` (lu, descripteur `namedDispatch: true`) |
| Allowlist `Agent(...)` dans `tools:` | 10 agents | — | `vf-dev-manager`, `vf-coder`, `vf-reviewer`, `vf-auditer`, 6 managers | **déchiquetée** (§5) |
| `SendMessage` | 30 / 10 | 114 / 31 | `vf-dev-manager.md` (7), `references/mission-flow.md` (6), `team-kernel.md` | aucun équivalent identifié (dérivé) |
| `AskUserQuestion` | 78 / 38 | 326 / 112 | `vf-dev-manager.md`, skills conductor, `vf-calibrate` | outil `question` (hérité P37, documentaire) |
| `TaskStop` | 31 / 12 | 119 / 32 | 15 agents le déclarent dans `tools:` | inconnu |
| `PushNotification` | 9 / 4 | 11 / 6 | `vf-notify/SKILL.md`, `mission-flow.md`, `vf-dev-manager.md` | inconnu |
| `isolation: worktree` (dispatch) | 15 / 6 | 43 / 14 | `team-kernel.md` (5) ; 0 en frontmatter | descripteur : `isolation: "orchestrator-worktree"` (lu) |
| `Skill(` / outil Skill | 10 / 4 (motif littéral) | 17 / 6 | 8 agents ont `Skill` dans `tools:` | outil `skill` (permission OpenCode, lu) |
| `EnterWorktree` / `TodoWrite` / statusline | 2 / 1 chacun | — | `check-agents-manifest.json` seulement | — |
| `memory: project` | 37/37 agents | — | tous | **aucun** (OpenCode : `AGENTS.md`, pas de `memory:` — hérité P37 §7) |
| `.claude/agent-memory` | 12 / 4 | 43 / 7 | `check-method-budget.sh` (7), `check-ajout-retrait.sh` | aucun |
| `CLAUDE_PLUGIN_ROOT` | 36 / 12 | 77 / 27 | `vf-new-lab/SKILL.md` (8), `installer/SKILL.md` (7), `vf-calibrate` (6) | aucun (gsd-core : `OPENCODE_CONFIG_DIR`) |
| `CLAUDE_CODE_SESSION_ID` | 6 / 4 | 92 / 17 (85 en tests) | `driver-lock.sh:533,1135,1285` | `OPENCODE_SESSION_ID` (nommé par `split-planning.sh:164`, non mesuré) |
| `CLAUDE_PROJECT_DIR` | 31 / 6 | 77 / 19 | `merge-hooks.sh` (13), `vibeflow-update.sh` (7), `check-role-consistency.sh` | à paramétrer |
| `CLAUDE_CONFIG_DIR` | 39 / 17 | — | `gsd-run.sh`, `ensure-deps.sh`, `check-gsd-engine.sh` | `OPENCODE_CONFIG_DIR`/XDG (registre l. 3104) |
| `${CLAUDE_*}` toutes | 105 / 32 | 185 / 60 | + `CLAUDE_ENV_FILE`, `CLAUDE_JSON`, `CLAUDE_CODE_SSE_PORT`, `CLAUDE_CODE_GIT_BASH_PATH` | — |
| `permissionDecision` (sortie hook bloquante) | 20 / 8 | 108 / 22 | 5 gardes PreToolUse (§6) | **non reconnu** par le pont gsd-core (§4) |
| CLI `claude` (`-p`, `plugin`, `command -v`) | 65 / 16 (doc incluse) | 43 / 25 (motif strict) | `ensure-deps.sh:609,629`, `check-plugin-update.sh:76`, `audit-infra.sh:234`, `ensure-design-deps.sh:235`, `run_eval.py:71`, `improve_description.py:26` | `opencode run` (⚠ `--auto` interdit, D-37-4) |
| Chemins `.claude/` en dur | 599 / 109 | 2 051 / 295 | engine, scripts, skills | `.opencode/` local, `~/.config/opencode` global (registre l. 3109) |
| `~/.claude` / `$HOME/.claude` | 100 / 38 | 276 / 89 | `gsd-run.sh`, `ensure-deps.sh` | idem |
| `CLAUDE.md` | 95 / 37 | 285 / 98 | doctrine, skills | `AGENTS.md` |
| `gsd-core` | 242 / 36 | 560 / 75 | §4 | idem (même moteur) |

**Profondeur de dispatch** (lu, `conductor/references/team-kernel.md` §Marge de profondeur) :
mesure Claude du 2026-09-17 — outils `Agent`/`Task` **absents à la profondeur 3**. Topologie visée :
head incarné en session principale (0) → manager 1 → `vf-coder` 2 → briques `gsd-*` 3 (qui ne
dispatchent plus). Descripteur OpenCode (`capability-registry.cjs:3182-3184`) : `namedDispatch:
true, nested: false, maxDepth: 1` → **si exact, la chaîne manager → vf-coder → gsd-* ne tient pas
sur OpenCode** (dérivé ; leçon P37 : un descripteur est une source, jamais une preuve — `maxDepth`
codex était faux). **À mesurer en premier.**

**Hooks déclarés — 32 entrées sur 6 modules** (jq sur `plugin/*/hooks/hooks.json`, mesuré) :

| Événement | N | Modules | Nature |
|---|---|---|---|
| SessionStart | 22 | conductor 8, dev-orch 6, planning-core 4, consolidator 3, infra-audit 1 | advisory (contexte injecté), sauf `guard-fin-de-geste --snapshot` (état) |
| PreToolUse | 5 | conductor 2 (`guard-agent-write` Write ; `guard-driver-lock` Bash\|Write\|Edit), consolidator 2 (`guard-read-registres` Read ; `guard-bash-registres` Bash), software-arch 1 (`guard-file-size` Edit\|Write) | **bloquant** (`permissionDecision: deny`) |
| Stop | 2 | conductor (`guard-fin-de-geste`), planning-core (`guard-planning-updated`) | **bloquant** (`exit 2`, lit `stop_hook_active`) |
| UserPromptSubmit | 1 | planning-core (`planning-task-context`) | advisory (lit `.prompt`) |
| PostToolUse | 1 | consolidator (`post-edit-reindex`) | effet de bord |
| SessionEnd | 1 | consolidator (`archive.sh --async --apply`) | effet de bord |

Les commandes utilisent les jetons `{{VF_SCRIPTS}}`/`{{VF_BASH}}` substitués à l'install par
`_internal/merge-hooks.sh` (632 l.) qui écrit dans `settings.json` Claude.

---

## 3. Frontmatter des agents (37)

Commande : script Python sur les 37 fichiers (regex de frontmatter, clés de niveau 1) — mesuré.

| Champ | Agents | Valeurs |
|---|---|---|
| `name`, `description`, `model`, `effort`, `memory` | 37/37 | `model` : **opus 12, sonnet 25** (ni haiku ni inherit) · `memory` : `project` 37/37 · `effort` : high/medium/low |
| `tools` | 30/37 | absent sur les 7 `AGENT.md` (heads = tous outils) |
| `vf-internal: true` | 24 | workers et juges |
| `disallowedTools: Write, Edit` | 7 | les 7 juges |
| `omitClaudeMd: true` | 5 | juges des bundles + `vf-design-judge` |
| `skills:` | 5 | conductor, validator, skill-creator, kpi-analyst, `vf-product-architect` |
| `vf-requires` / `vf-mcp-consumer` / `vf-mcp-tools` / `vf-optional-agents` | 5 / 4 / 1 / 1 | clés VibeFlow (MCP, agents optionnels) |
| `color`, `isolation` | 0 | — |

`tools:` contient (sur 30) : Write 23, Bash 15, TaskStop 15, `Agent(` 10, Skill 8, SendMessage 8,
Edit 7, AskUserQuestion 6, WebSearch 1.

**Rôles et modèles — base de répartition par rôle** (★ = périmètre édition) :

| Rôle | Modèle / effort | Agents |
|---|---|---|
| Head / front door (incarné en session principale, jamais dispatché) | opus / high | ★`vibeflow-head` (dev), ★`vibeflow-design`, `vibeflow-product` |
| Méta (gouvernance, audit de lab, fabrication) | opus / high | ★`vibeflow-conductor`, ★`vibeflow-validator`, ★`skill-creator` |
| Manager de mission (DAG, driver-lock, dispatch) | opus / high | ★`vf-dev-manager`, ★`vf-design-manager`, `vf-business-manager`, `vf-content-manager`, `vf-growth-manager`, `vf-product-manager` |
| Worker codeur / producteur | sonnet / medium (`vf-test-runner` low) | ★`vf-coder`, ★`vf-crafter`, `vf-app-fixer`, `vf-test-runner`, `vf-test-orchestrator` (high, sous-orchestrateur), 3 business, 3 content, 3 growth, 3 product (analyst/architect/pm) |
| Juge relecteur / auditeur (`disallowedTools: Write, Edit`) | sonnet / high | ★`vf-reviewer`, ★`vf-auditer`, ★`vf-design-judge`, `quality-gate-client`, `content-clarity-judge`, `growth-quality-judge`, `prd-gate` |
| Chercheur / analyste | sonnet / medium | `vibeflow-kpi-analyst` ; côté dev, la recherche est déléguée aux agents GSD (`gsd-phase-researcher`, `gsd-advisor-researcher`…) via l'allowlist |

Règle observée : **opus = décision/orchestration (12), sonnet = exécution et jugement (25)** ; les
juges montent l'`effort` à high, pas le modèle.

---

## 4. Moteur GSD (gsd-core)

**Version réellement installée** (mesuré) : `cat ~/.claude/gsd-core/VERSION` → **1.24.0**, et
`/Users/makwilmak/vibeflow-os/.claude/gsd-core/VERSION` → 1.24.0 ; pas de `.claude/gsd-core` dans
ce worktree. ⚠ Le digest (et `CLAUDE.local.md`) annonce 1.14.0 : **périmé**. Node v24.21.0.

**Comment VibeFlow l'installe** (lu) :
- `dev-orchestrator/scripts/ensure-deps.sh:101` `GSD_PACKAGE="@opengsd/gsd-core"`, plafond `^1` ;
  **`:549` `run_cmd npx -y "@opengsd/gsd-core@^1" --claude "$GSD_SCOPE_FLAG"`** — flag runtime
  **figé à `--claude`** ; scope `user → --global`, `project|local → --local` (`:210-215`).
- Détection d'état : `<racine>/.claude/gsd-core` puis `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/gsd-core`
  (`:105-120`), legacy `get-shit-done/VERSION` (`:120`).
- Couplage CLI `claude` : `:609` (`claude plugin list | grep superpowers`), `:629`.

**Comment VibeFlow l'appelle** (lu) : `gsd-run.sh` (88 l.) résout `gsd-tools.cjs` dans l'ordre
`$GSD_TOOLS` → `./.claude/gsd-core/bin/` → `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/gsd-core/bin/` →
`command -v gsd-tools` (`gsd-run.sh:14-21`). Les agents dev appellent les skills `gsd-*` (Skill) et
les agents `gsd-*` (allowlist `Agent(...)` de `vf-coder`/`vf-dev-manager`).
→ **Dérivé** : une install gsd-core `--opencode` pose son payload sous le config dir OpenCode
(en-tête de `.opencode/plugins/gsd-core.js` : « GSD's own install already stages `hooks/*.js` and
`gsd-core/` there ») — **aucun des 4 candidats de `gsd-run.sh` ne le trouve** sans `GSD_TOOLS`.

**Support natif OpenCode par gsd-core 1.24.0 — OUI, tier 2** (lu) :
- `bin/install.js:1135` `if (runtimeArgs.includes('--opencode')) selected.push('opencode');` ;
  aide : `--opencode`, `--both` (Claude + OpenCode), `--global/--local`, `--config-dir`
  (paquet npx `~/.npm/_npx/d18d532aa1827a66/node_modules/@opengsd/gsd-core`, version 1.24.0).
- Descripteur `capability-registry.cjs:3088-3227` (`"version": "1.24.0"`) : `localConfigDir:
  ".opencode"` (3109), configHome XDG `OPENCODE_CONFIG_DIR`/`OPENCODE_CONFIG`/`XDG_CONFIG_HOME`,
  artifactLayout global+local = commands/skills/agents préfixés `gsd-`, convertisseurs
  `convertClaudeCommandToOpencodeSkill` / `convertClaudeToOpencodeFrontmatter` ; **`hooksSurface:
  "none"` (3170)**, `supportTier: 2` (3173), dispatch `namedDispatch: true, nested: false,
  maxDepth: 1` (3182-3184), `isolation: "orchestrator-worktree"` (3188), `transport: "mcp"`
  (3194), `nativePlugin` `.opencode/plugins/gsd-core.js` (3212), `rewritesClaudeOnlyForms`,
  `bakesStaticAgentModel` (3226-3227). Comparaison claude : `hooksSurface: "settings-json"` (6270),
  `nested: true, maxDepth: 5` (6288-6289).
- **Pont de hooks existant** : `.opencode/plugins/gsd-core.js` (1 154 l.) — « SUBPROCESS REUSE » :
  traduit les événements OpenCode en payloads de hooks Claude et lance les scripts de hook comme
  sous-processus. Correspondances lues : `tool.execute.before` → PreToolUse (l. 721-748),
  `tool.execute.after` → PostToolUse (808-874), `session.created` → SessionStart (915-941),
  `experimental.chat.system.transform` → injection du contexte SessionStart (886),
  `experimental.session.compacting` → PreCompact (896), **`session.idle` ↔ Stop = no-op
  sentinelle** (978-988). Blocage reconnu : **`exit 2` ou `decision === "block"`** → `throw new
  Error(reason)` (l. 391-396) ; `hookSpecificOutput.additionalContext` → advisory (399-403).
  **`permissionDecision` n'est pas lu** (`grep -c permissionDecision` = 0). `session_id`
  volontairement omis en PreToolUse (l. 748). Ne vise que les hooks `.js` de gsd-core.
- Réviseur croisé OpenCode : `reviewer.invoke` = `opencode run --model … --format json -` (≈ l. 3241-3255).

---

## 5. Acquis des Phases 37 et 38 sur OpenCode

**Déjà livré dans `plugin/` pour OpenCode : rien d'exécutable.** (lu)
- `runtime-cli-dispatch.sh` (367 l.) : `detect_agent_runtime` = `VF_RUNTIME` sinon `command -v`
  claude → codex → opencode (l. 97-108) ; claude et codex **exécutés**, opencode → **message d'étape
  manuelle + exit 0** (l. 51-55, 124). `opencode run --auto` jamais construit (l. 62, D-37-4).
- `vibeflow-update.sh --target <dir>` (l. 175-437, TGT-01..05) : cible d'install injectable,
  réécriture des références `.claude` (`vf_rewrite_target_refs`, l. 1535), garde `$HOME`/`/`
  (T-38-09) ; les crochets runtime post-install ne visent que **codex** (`register_codex_agent_if_applicable`
  l. 2554, `[ "$runtime" = "codex" ] || return 0` l. 2564 ; gate de fidélité fixé à codex l. 2513-2527).
- `check-artifact-fidelity.sh` : cibles `codex|kimi` uniquement (l. 344) ; toute autre →
  « non mesuré sur ce poste » (l. 346).
- `runtime-registry.sh` : `vf_runtimes {installed[], active}` dans `.planning/config.json`, 3 formes
  rétro-compatibles, `set-active` gaté dry-run → `--confirmed` (MIGR-01, D-38-B). Agnostique.
- `vf-calibrate/SKILL.md` l. 24-33, 129-190 : double nature `[vf-calibrate:propagation]` /
  `[vf-calibrate:migration-runtime]` (D-38-A) ; coexistence par défaut, bascule soustractive gatée ;
  cite OpenCode comme cible possible sans mécanisme dédié.
- `team-kernel.md` l. 26-32 : « Sur kimi-code et OpenCode, la pose est mesurée mais **aucun
  mécanisme de repli n'est construit** — `disallowedTools` inerte / allowlist `Agent(...)`
  déchiquetée sur OpenCode ».

**Mesuré vs déduit** :

| Fait | Statut | Source |
|---|---|---|
| OpenCode installé sur le poste | **absent aujourd'hui** (mesuré : `command -v opencode` vide) ; présent en `opencode-ai 1.18.25` pendant la P38 | `38-UPSTREAM-GSD-CORE-ISSUE.md:9` |
| `disallowedTools` ignoré, `tools` additif (`*:allow`) ; équivalent `tools: {write:false}` → `edit:deny` | **mesuré P38** (agents témoins, `opencode agent list`) | ibid. §2 l. 70-91 |
| Allowlist `Agent(a, b)` découpée par `split(",")` → 16 permissions inventées, rien de restreint | **mesuré P38** (gsd-core 1.11.0) | ibid. §1 l. 17-48 |
| Sans `mode`, agent enregistré `(all)` = primaire + sous-agent ; `vf-internal` perdu | **mesuré P38** | ibid. §3 l. 95-105 |
| `description: >` replié → skill indéclenchable | mesuré P37, **corrigé** (D-37-3 ; `git grep -lE '^description:\s*[>|]'` sur 24 skills → **0**) | SPIKE-REPORT l. 95-111 |
| `model` 31/31, `memory` 31/31, `tools` 25/25, `disallowedTools` 6/6 perdus ; `vf-internal` conservé | mesuré P37 (convertisseurs gsd-core, 156 conversions, 0 diagnostic) | SPIKE-REPORT l. 73-93 |
| Chemins `.claude` morts : 25/52 fichiers, 150 occurrences ; `Task(` non traduit 3 f / 5 occ. | mesuré P37 (séquence d'install réelle) | SPIKE-REPORT l. 117-125 |
| Hooks : `hooksSurface: none` → fragments perdus par construction | **dérivé du descripteur**, jamais vérifié en runtime | SPIKE-REPORT l. 70 |
| Escalade : outil `question` ; pendrait en headless | **documentaire** (issue amont #35275) | SPIKE-REPORT l. 133-157 |
| Mémoire d'agent par projet | **absente** (documenté : `AGENTS.md` + transcripts) — perte à déclarer, pas à combler (D-37-2) | ETUDE §7 l. 522 |
| Canal d'install : « mince wrapper npm, registre = npm » | lu et sourcé, non exécuté | ETUDE A1 l. 24, l. 342 |
| Aller-retour manager → worker | **jamais mesuré** sur OpenCode | 38-CONTEXT l. 145-146 |

**Re-mesure de ce nœud — convertisseur gsd-core 1.24.0 sur les 37 agents** (mesuré : `node -e`
appelant `convertClaudeToOpencodeFrontmatter(src,{isAgent:true})` de
`~/.claude/gsd-core/bin/lib/runtime-artifact-conversion.cjs`, appel isolé, sans `modelOverride`) :
`{"n":37,"model":0,"memory":0,"modeSub":37,"withAgentAllow":10,"agentAllowTaskDenied":10,"disallowWE":7,"disallowEditDenied":7,"internal":24,"internalKept":24}`.
- **Corrigé en amont depuis la P38** : `disallowedTools: Write, Edit` → `permission: edit: deny`
  (7/7) ; `mode: subagent` émis (37/37) ; mapping `claudeToOpencodePermission` (l. 300-354,
  commentaire : « verified … on 1.18.29 and 2.0.27 »).
- 🔴 **Régression nouvelle** : les **10 agents à allowlist `Agent(...)` (managers, `vf-coder`,
  `vf-reviewer`, `vf-auditer`…) reçoivent `task: deny`** — l'allowlist est lue comme liste de
  permis, le jeton `Agent(vf-coder` ne se mappe pas à `task`, donc `task` est refusé. Sur OpenCode,
  **un manager converti ne peut plus dispatcher** (artefact mesuré, refus runtime non exécuté).
- 🔴 `mode: subagent` posé aussi sur les **heads** (`vibeflow-head`, `vibeflow-conductor`…), qui
  doivent être primaires (incarnés en session principale).
- `model:` retiré explicitement (« OpenCode doesn't support Claude Code model aliases », l. ≈2450) ;
  `memory:`/`skills:`/`color:` retirés (l. ≈2433). Le pipeline d'install peut cuire un modèle
  (`bakesStaticAgentModel`) — **non rejoué ici**.

**Pièges notés** (P37/P38 + ce nœud) : (1) dégradation **silencieuse** — 0 exception, 0
diagnostic ; (2) descripteurs gsd-core faux à 1/3 (P37 : `maxDepth` codex) ; (3) `split(",")`
sur parenthèses ; (4) skills `name` ≠ dossier : `installer` (`vibeflow-install`), `mobile-test`
(`vf-mobile-test`), `planning-core` (`vf-planning`) — mesuré ici, 3/24 ; (5) préfixe `gsd-`
appliqué aux agents VF par la pose gsd-core (`gsd-vf-dev-manager`, ibid. l. 36) ; (6) `opencode run
--auto` interdit (D-37-4) ; (7) jamais de question dans un worker headless (D-37-5), relais
`SendMessage` — dont l'équivalent OpenCode n'est pas identifié.

---

## 6. Gates bash — agnostiques vs dépendants d'un hook Claude

Commande : pour les 98 scripts `.sh` hors tests/cockpit (`git ls-files 'plugin/*/scripts/*.sh'
'plugin/_internal/*.sh'`), comptage de `tool_input|tool_name|hook_event_name|permissionDecision|
hookSpecificOutput`, de `\.claude/`, de `CLAUDE_[A-Z_]+`, et appartenance aux 31 scripts nommés
dans les `hooks.json` (recoupé : 31 = 31). 88 scripts de modules classés (hors `_internal`,
`reference`) :

**A — Agnostiques purs, réutilisables tels quels (22)** : ni payload, ni `.claude/`, ni `CLAUDE_*` :
conductor `check-architecture`, `check-description-fidelity`, `check-divergence`,
`check-instruction-budget`, `check-legacy`, `check-map-drift`, `check-mission-invariants`,
`check-phase-validation`, `check-planning-consumers-registered`, **`check-state-integrity`**,
`fanout-state-integrity`, `notify`, **`runtime-registry`**, `scaffold-docs`,
`verify-runtime-reversibility`, `vf-divergence-hook`, `vf-validation` ; vf-new-lab
`proportion-capabilities` ; dev `restore-requirements-ledger` ; installer `build-module-catalog` ;
product `check-prd` ; software-arch **`check-file-size`**.

**B — Agnostiques à paramétrer (35)** : pur bash/python sur `.planning/`/git, mais chemins `.claude/`
ou variables `CLAUDE_*` en dur. Les plus structurants pour l'édition :
**`driver-lock.sh`** (`CLAUDE_CODE_SESSION_ID`, l. 533/1135/1285), **`dag.sh`**
(`CLAUDE_CONFIG_DIR`), `split-planning.sh`, `check-method-budget` (`.claude/agent-memory`, 7),
`check-skills` (6), `check-overlaps` (8), `framework-version` (`CLAUDE_PLUGIN_ROOT`, 9),
`gsd-run`, `ensure-deps` (14), `check-gsd-engine`, `build-gsd-*index`, `check-capability-activation`
(10), `check-mission-exit`, `detect-gsd-engine`, `workstream-policy`, consolidator
`detect-promotions` (12)/`reindex`/`decay-pass`, `check-artifact-fidelity` (codex|kimi seulement).

**C — Hooks bloquants qui lisent le payload Claude (7)** : `guard-driver-lock` (15 sites payload),
`guard-agent-write`, `guard-file-size`, `guard-read-registres`, `guard-bash-registres`
(5 PreToolUse → `permissionDecision: deny`), `post-edit-reindex` (PostToolUse), `check-agents`
(SessionStart + gate CI `--strict`). + **2 Stop bloquants par `exit 2`** classés D par le compteur
mais lisant stdin/`stop_hook_active` : `guard-fin-de-geste`, `guard-planning-updated`.

**D — Hooks advisory à double mode `--hook`/CLI (24)** : SessionStart (`check-dev-bootstrap`,
`check-workstream-pointer`, `check-branch-claim`, `check-role-consistency`, `check-guard-health`,
`update-banner`, `check-gsd-config`, `check-doc-drift`, `check-requirements-survival`,
`discover-unintegrated-docs`, `check-hook-paths`, `check-planning-state`, `planning-context`,
`detect-planning-debt`, `planning-session-snapshot`, `check-registres`, `seed-registres`,
`probe-memory-guards`, `audit-infra`, `check-debug-research`), UserPromptSubmit
(`planning-task-context`), SessionEnd (`archive`) + les 2 Stop ci-dessus. Leur logique tourne en
CLI (`--path`) — la CI les appelle ainsi (`.github/workflows/ci.yml:1029-1223`) ; seul le
**déclencheur** et l'injection de contexte sont Claude.

**Conséquence pour l'édition** : les gates de **gouvernance de planning** (A + la plupart de D en
mode CLI) se rejouent hors Claude sans changement. Ce qui dépend d'un hook Claude = les **7
gardes bloquantes PreToolUse/Stop** (verrou de driver, écriture d'agent, 300 L, registres, fin de
geste, planning à jour). Sur OpenCode elles exigent un plugin JS (`tool.execute.before` →
`throw`) ; le pont gsd-core est un modèle réutilisable mais **ne reconnaît pas
`permissionDecision: deny`** (→ allow silencieux) et **omet `session_id`** en PreToolUse
(→ `guard-driver-lock` sans identité de session ; règle 2 « `session_ids` vide → allow »,
`guard-driver-lock.sh:17`, dès que `driver-lock.sh` stampe un `CLAUDE_CODE_SESSION_ID` vide) —
dérivé de lecture, non exécuté.

---

## Synthèse des écarts à traiter (entrée du nœud `synthese`)

| # | Écart | Gravité | Statut |
|---|---|---|---|
| 1 | Profondeur de dispatch OpenCode : descripteur `nested:false, maxDepth:1` vs chaîne à 3 étages | bloquant si vrai | à mesurer en runtime |
| 2 | Convertisseur gsd-core 1.24 : `task: deny` sur les 10 agents à `Agent(...)` | bloquant | mesuré (artefact) |
| 3 | `mode: subagent` sur les heads | majeur | mesuré (artefact) |
| 4 | 7 gardes bloquantes sans surface de hook ; pont gsd-core aveugle à `permissionDecision` et sans `session_id` | majeur | lu / dérivé |
| 5 | `model` (opus/sonnet) retiré → répartition par rôle à reposer en `provider/model` | majeur | lu + mesuré |
| 6 | `memory: project` sans équivalent | perte à déclarer (D-37-2) | hérité |
| 7 | `SendMessage`, `TaskStop`, `PushNotification` sans équivalent identifié | majeur (relais D-37-5) | inconnu |
| 8 | Install gsd-core figé `--claude` (`ensure-deps.sh:549`) ; `gsd-run.sh` ne voit pas le payload OpenCode | majeur | lu / dérivé |
| 9 | 599 occurrences `.claude/` dans le périmètre ; `CLAUDE.md` → `AGENTS.md` | coût de couture | mesuré |
| 10 | Version gsd-core du digest (1.14.0) périmée : 1.24.0 installée | mineur | mesuré |
