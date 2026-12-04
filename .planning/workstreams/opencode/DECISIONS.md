# Cadrage — jalon `opencode-v1.0` : VibeFlow édition OpenCode

> Registre de décisions du compartiment `opencode`, préfixe **OC-D-**. Cadrage porté par le manager
> (`vf-dev-manager`, mission `vf-dev-manager-oc-20261203`, 2026-12-03), en autonomie complète déléguée par
> Willy (arbitrage Willy, `/vf-auto` session principale, 2026-12-03 : « complète autonomie… respecter mon brief »).
> Entrées : `research/OPENCODE-EXTENSION.md` (EXT), `research/VIBEFLOW-DEPENDANCES.md` (DEP), `research/PROVIDERS.md`
> (PRO), `research/MODELES-PAR-ROLE.md` (MOD), synthèse et panels `panel-cible` / `panel-archi` (texte relayé ci-dessous).
> Certitude : **source** (code lu) · **doc** · **mesuré** · **déduit** · **non vérifié**. Rien n'a encore été exécuté
> sur OpenCode : tout « source » reste à confirmer en recette (Phase 93).

## 1. Brief (rappel)

VibeFlow installable simplement sur OpenCode, même discipline (gouvernance, équipe d'agents, gates, planning) ;
souveraineté : choisir et changer de modèle et de fournisseur, filtré ou non ; trois voies (Venice — principale —,
OpenRouter, API directes) ; agents préconfigurés par défaut, orchestrateur sur Venice avec le GLM non censuré,
répartition par rôle surchargeable en une ligne ; plugin à part entière, distribuable ; clés API jamais dans le dépôt.

## 2. Synthèse de la recherche (8 points)

1. **Faisable, pas à l'identique.** Agents, skills, commandes, modèle par agent, providers : équivalents documentés.
   Les gates bash tournent tels quels en CLI ; gardes bloquantes et cycle de vie se réimplémentent dans un plugin JS.
2. **La cible réelle est OpenCode 2** (v2.4.4, 2026-12-03, seule documentée sur opencode.ai/docs) ; la V2 a cassé l'API
   des plugins V1. `curl …/install` et `npm i -g opencode-ai` posent encore la V1 1.19.6 (EXT §0, panel-cible).
3. **« GLM 5.3 non censuré » = `venice/glm-5-3-flash-uncensored`** (« an abliterated, uncensored variant of GLM-5.3
   Flash », API Venice ; docs.venice.ai/models/text.md l.77) ; `venice/z-ai-glm-5-3` (GLM 5.3 complet) n'est pas
   marqué non censuré. Aucun GLM ni DeepSeek non censuré sur OpenRouter ou en API directe (PRO §2, MOD §1).
4. **Le support OpenCode de gsd-core 1.24.0 ne convient pas aux agents VibeFlow** : `task: deny` sur les 10 agents qui
   dispatchent, `mode: subagent` sur les heads, `model` retiré (DEP §4-5, panel-archi Q3 `runtime-artifact-conversion.cjs`).
5. **Forme distribuable** : plugin V2 posé par `opencode plugin add github:…::path:…` (V2 seulement) — EXT §12.
6. **Dispatch V2 toujours asynchrone** ; profondeur par défaut 1 (`experimental.subagent_depth`) ; le
   `<background-result>` porte le dernier message texte de l'enfant (`subagent-completion.ts:10,25-34`).
7. **Gardes** : seul `tool.hook("execute.before")` peut bloquer (`throw`) ; pas de `Stop` bloquant ; chaque sous-agent a
   son propre `sessionID` (`parentID`) — la garde du verrou de driver suppose l'id partagé de Claude Code.
8. **Modèles** : bugs d'appel d'outils GLM/DeepSeek connus dans OpenCode (#45442, #50634, #63985, #58354 octet NUL) ;
   aucune mesure publique d'appel d'outils sur une variante abliterated.

## 3. Matrice de faisabilité

TQ = tel quel · RÉ = réimplémenté · IMP = impossible (parade = repli dégradé déclaré).

| Primitive VibeFlow | Mécanisme OpenCode V2 | Verdict | Parade | Certitude |
|---|---|---|---|---|
| Dispatch de sous-agents (Task/Agent) | outil `subagent` asynchrone, `<background-result>` | RÉ | lancer → finir son tour → reprendre ; rapport typé en texte final | source |
| Profondeur 3 (head→manager→coder→gsd) | `experimental.subagent_depth` (défaut 1) | RÉ | topologie aplatie, profondeur 2 (OC-D-04) | source, non mesuré |
| Rapport typé | dernier message texte de l'enfant | RÉ | aucun appel d'outil après le bloc typé | source |
| SendMessage / réveil | reprise par `sessionID` ; `ctx.session.prompt` | RÉ partiel | escalade worker = `blocked` en fin de tour | doc |
| TaskStop | aucun outil | IMP | `steps` par agent + détection de boucle | non vérifié |
| AskUserQuestion | outil `question` | TQ (renommé) | interdit aux workers tant que R10 non mesuré | doc |
| Skills `SKILL.md` | natifs (ID = nom du dossier) | TQ | 2 dossiers renommés à la génération (`planning-core`→`vf-planning`, `installer`→`vibeflow-install`, mesuré par le roadmapper) | doc |
| Commandes `/vf-*` | `.opencode/commands/*.md` | TQ | commandes à plat | doc |
| Agents + frontmatter | `.opencode/agents/<id>.md` (`mode`, `model`, `permissions`, `steps`, `hidden`) | RÉ | convertisseur VibeFlow (OC-D-06) | doc + source |
| `tools`/`disallowedTools`/`Agent(a,b)` | `permissions` ordonnées (dernière règle gagne) | RÉ | `subagent * deny` + `allow` ciblés ; juges `edit deny` | doc |
| `vf-internal: true` | `mode: subagent` + `hidden: true` | RÉ | verrou réel = permission `subagent` du parent | source |
| `memory: project` | aucun | IMP | fichier par agent injecté par le hook `context` (200 l.) | doc (absence) |
| SessionStart (22 advisory) | `session.hook("context")` | RÉ | exécuteur agrégé, sortie en cache | doc |
| PreToolUse bloquant (5) | `tool.hook("execute.before")` + `throw` | RÉ | pont VibeFlow, `permissionDecision`, refus par défaut | source |
| Stop bloquant (2) | `session.idle` (observation) | IMP (bloquant) | relance bornée à 1 + gates CI | source |
| UserPromptSubmit / PostToolUse / SessionEnd | `session.hook("prompt")` / `execute.after` / `idle` | RÉ (SessionEnd dégradé) | — | doc / déduit |
| Hooks dans les sessions enfants | portée de la « location » du plugin | ? | bloquant si absent : mesure R6 | non vérifié |
| Worktrees / isolation | outils `worktree_*`, pas d'isolation au dispatch | RÉ | chemin passé dans le mandat | doc |
| `CLAUDE_PLUGIN_ROOT`, `.claude/` (599 occ.) | `ctx.location`, `.opencode/` | RÉ | réécriture à la génération | mesuré |
| `CLAUDE.md` | `AGENTS.md` + repli natif sur `CLAUDE.md` | TQ | — | doc |
| Gates bash (88 scripts) | indépendants du runtime | TQ/RÉ | 22 tels quels, 35 paramétrés, 7 via plugin, 24 en CLI | mesuré |
| Moteur gsd-core | `npx -y @opengsd/gsd-core@^1 --opencode --global` | RÉ | `ensure-deps.sh:549` et `gsd-run.sh` paramétrés | lu + mesuré |
| Verrou de driver / id de session | `sessionID` par session enfant | RÉ | le pont remonte à la session racine et l'injecte | source |
| Statusline | rien | IMP | abandonnée ; toasts `notify.sh` conservés | non vérifié |
| Modèle par agent | `model` de l'agent sinon parent ; `-m` ; `/models` | TQ | une clé `agents.<id>.model` par rôle | doc |
| Providers Venice / OpenRouter / directs / local | natifs (`venice`, `openrouter`, `zai`, `deepseek`, `moonshotai`, Ollama) | TQ | clés par `/connect` ou `{env:X}` | doc + source |
| `claude -p` dans des scripts | `opencode run --format json --agent --model` | RÉ | jamais `--auto` (D-37-4) | doc |

## 4. Décisions

- **OC-D-01 — Cible OpenCode 2 seule (≥ 2.4), refus explicite de la V1.** Le plugin ne s'enregistre pas sous V1 et la doc
  met `curl -fsSL https://opencode.ai/v2/install | bash` (ou `brew install opencode`) en tête. Motifs : `plugin add` est V2
  seulement ; gsd-core lâche OpenCode 1.x au 2026-12-31 (`opencode-version.cjs:467-472`) ; double export = deux
  implémentations des gates. Réouverture si un utilisateur V1 qui ne peut pas migrer apparaît. (panel-cible Q1)
- **OC-D-02 — Canal : une commande, `opencode plugin add 'github:picmakpro/vibeflow-os#<ref>::path:plugin/opencode'`.**
  `<ref>` = `feat/opencode-edition` avant le premier tag, puis `semver:^2` (suit les tags `vX.Y.Z` de la discipline de
  release). Le moteur gsd-core est posé au premier `/vf-init` (`npx -y @opengsd/gsd-core@^1 --opencode --global`, sous
  confirmation), comme l'édition Claude. Script d'amorce facultatif (`install.sh`) : installe OpenCode V2 si absent puis
  fait le `plugin add`. Pas de publication npm au premier jet. Retrait : `opencode plugin remove` + `--uninstall` gsd-core.
  (panel-cible Q2, option e)
- **OC-D-03 — Module autonome `plugin/opencode/`.** `::path:` ne livre que le sous-dossier : agents, skills, commandes et
  scripts embarqués y sont **générés et committés** ; un gate CI de dérive exige que la sortie du générateur soit
  identique au contenu committé. Le module suit les conventions du dépôt (`VERSION`, `module.json`, `CHANGELOG.md`,
  `README.md`).
- **OC-D-04 — Topologie aplatie à profondeur 2.** Un agent **primaire** `vibeflow` (rôle head + manager composé, ≤ 300
  lignes, ADR-029) → `vf-coder` et juges (`vf-reviewer`, `vf-auditer`) en `subagent` (profondeur 1) → briques `gsd-*`
  (profondeur 2) ; config `experimental.subagent_depth: 2` ; feuilles `permissions: subagent * deny`. Contrat de fin des
  workers : rapport typé en **texte final**, aucun appel d'outil après ; champ `steps` borné. Repli si la clé disparaît
  ou échoue en recette : profondeur 1, briques gsd déroulées en skill par `vf-coder`. (panel-archi Q1, option B)
- **OC-D-05 — Pont de hooks = plugin V2 propre à VibeFlow**, le relais gsd-core reste intact pour les hooks gsd.
  Surface : `tool.hook("execute.before")` (5 gardes PreToolUse, lecture de `permissionDecision` et `exit 2` → `throw`,
  **refus par défaut** sur délai dépassé ou interpréteur absent) ; `shell.hook("create.before")` (injecte l'id de la
  **session racine** en `VF_SESSION_ID`, lu en repli par `driver-lock.sh`/`guard-driver-lock.sh`) ;
  `session.hook("context")` (SessionStart agrégé + mémoire d'agent) ; `session.idle` (gardes de fin, relance bornée à 1,
  dégradation déclarée : pas de blocage). Motif : le relais gsd-core n'envoie ni `sessionID` ni `agent`, ignore
  `permissionDecision`, vaut autorisation sur délai (`gsd-core.js:215-217, 391-392, 748, 1061-1064`). (panel-archi Q2)
- **OC-D-06 — Convertisseur d'artefacts propre à VibeFlow** (Node, sur le modèle de
  `plugin/_internal/runtime-adapter/agent-to-codex.mjs`) : frontmatter V2 natif, `mode: primary` pour le primaire,
  `hidden: true` pour `vf-internal`, `permissions` ordonnées dérivées de `tools` / `disallowedTools` / `Agent(...)`,
  corps réécrit (`.claude/` → `.opencode/`, AskUserQuestion → `question`, Task/Agent → `subagent`, SendMessage →
  « finir son tour »). Cible `opencode` ajoutée au contrôle de fidélité (`check-artifact-fidelity.sh`). Le convertisseur
  gsd-core ne sert que pour les agents `gsd-*` installés par gsd-core. (panel-archi Q3, option B)
- **OC-D-07 — Modèles par rôle, trois profils, `venice` par défaut.** Le défaut honore le brief : orchestrateur =
  `venice/glm-5-3-flash-uncensored` (seul GLM 5.3 non censuré existant), **sous recette d'outils** (R12/R13), repli en
  une ligne vers `venice/z-ai-glm-5-3`. Les juges ne reçoivent **pas** de modèle non censuré (motif : l'abliteration
  affaiblit précisément le doute et le refus qu'on attend d'un relecteur, arXiv 2607.17427). Table au §5.
- **OC-D-08 — Surcharge en une ligne.** Chaque rôle est une clé `agents.<id>.model` ; le profil choisi est écrit dans
  l'`opencode.json(c)` de l'utilisateur (global ou projet) par la commande `/vf-models <venice|openrouter|direct>`, qui
  ne touche que les clés de modèle. Aucun modèle n'est codé en dur dans le frontmatter des agents générés (la priorité
  frontmatter vs JSON n'est pas documentée : R8).
- **OC-D-09 — Clés API : jamais dans le dépôt.** Uniquement `opencode auth login` / `/connect` (`auth.json`) ou
  `{env:VENICE_API_KEY}`, `{env:OPENROUTER_API_KEY}`, `{env:ZHIPU_API_KEY}`, `{env:DEEPSEEK_API_KEY}`,
  `{env:MOONSHOT_API_KEY}`. Un gate refuse tout motif de clé dans `plugin/opencode/`.
- **OC-D-10 — Sonde d'adoption livrée** (`vf-model-probe`) : la recette R12 rejouable par l'utilisateur avec sa clé, pour
  figer ou basculer un défaut. Sans clé dans l'environnement de la mission : mesure sur un modèle gratuit (OpenCode Zen
  ou local) et manque signalé, jamais un vert inventé.
- **OC-D-11 — Périmètre de l'édition** : preset `dev-audite` (12 agents, 17 skills, DEP §1) — gouvernance, planning,
  équipe de dev, gates. Hors périmètre : cockpit (mod d'interface Claude Code), bundles métier, statusline.
- **OC-D-12 — Mémoire d'agent** : `.claude/agent-memory/<id>/MEMORY.md` conservé (lu par `check-method-budget.sh`), 200
  premières lignes injectées par le hook `context` selon l'agent de la requête ; règle `edit allow` sur ce seul dossier
  après le `edit deny` des juges. Au-delà : perte déclarée (D-37-2).
- **OC-D-13 — Livraison** : branche `feat/opencode-edition`, PR ouverte, CI verte, **ni merge, ni tag, ni release**
  (brief). Évolution fonctionnelle : la release sera une minor, décidée par Willy.
- **OC-D-14 — Numérotation** : phases 90-93 (79-80 occupées par des branches distantes, 42-50 par `gouvernance`).

- **OC-D-15 — Chaîne design aplatie comme la chaîne dev.** `vibeflow-design` → `vf-design-manager` → `vf-crafter` /
  `vf-design-judge` compterait 3 étages : le primaire `vibeflow` dispatche directement `vf-crafter` et `vf-design-judge`
  (comme `vf-dev-manager` le fait déjà pour l'étage design croisé) ; aucun agent généré ne dépasse la profondeur 2
  (OCED-06). Le contenu du rôle manager (head + manager) est chargé à la demande depuis des références, pour tenir le
  plafond de 300 lignes de l'agent primaire (sources : 216 + 250 lignes).

- **OC-D-16 — Révision d'OC-D-05 après mesure (spike, R17 partiel) : l'id de session ne passe pas par
  `shell.hook("create.before")`** (l'événement ne porte aucun `sessionID`). Règle retenue : les gardes et le verrou de
  driver voient l'id de la **session racine** ; OpenCode pose nativement `OPENCODE_SESSION_ID` (id de la session courante,
  enfant compris) dans le shell ; le plugin, qui voit chaque `execute.before` avec son `sessionID`, remonte `parentID`
  jusqu'à la racine et publie la correspondance (index fichier par session sous le dossier commun git, ou réécriture de la
  commande shell dans `execute.before` — choix au plan 91, sur mesure). Ordre de lecture dans `driver-lock.sh` et
  `guard-driver-lock.sh` : id OpenCode résolu en racine **avant** `CLAUDE_CODE_SESSION_ID` (hérité quand OpenCode est
  lancé depuis Claude Code, mesuré). Aucune dégradation silencieuse : id introuvable → refus.
- **OC-D-17 — Permissions : `subagent`, jamais `task`.** Dans le format V2, `action: task` est une action littérale
  ignorée (mesuré : un `task * deny` n'a rien bloqué). Le convertisseur n'émet que `subagent` ; le gate de génération
  refuse toute règle `task`.
- **OC-D-18 — Contrat de rapport : seul `<background-result … state="completed">` vaut rapport final.** Le parent reçoit
  aussi des résultats intermédiaires `state="running"` (et `metadata.state` dit `completed` à tort, mesuré) : le prompt
  du primaire lit l'attribut de la balise et ignore tout `report:` hors `completed`.
- **Mesures précoces (OpenCode 2.4.4, modèle gratuit `opencode/deepseek-v4.1-flash-free`, une passe chacune) :** R2
  profondeur 2 OK (1 refuse le petit-enfant) · R4 rapport à l'octet, reprise seule · R6 hooks dans les sessions enfants OK
  · R7 blocage par `throw` OK · R8 frontmatter `model` l'emporte sur le JSON (OC-D-08 confirmé) · R10 `question` d'un
  enfant annulée sans blocage sous `opencode run` (TUI non mesuré) · R15 gsd-core 1.24.0 `--opencode` chargé sous V2 · R16
  dispatch nommé OK · R21 deux enfants en parallèle. Détail : `research/MESURES-PRECOCES.md`.

- **OC-D-19 — Id de session dans les textes générés** : la règle de réécriture R13 du générateur (Phase 90) remplace
  `CLAUDE_CODE_SESSION_ID` par `OPENCODE_SESSION_ID` (posé nativement par OpenCode, résolu en racine par
  `driver-lock.sh` via l'index de sessions du plugin), et non par `VF_SESSION_ID`, que le plugin ne pose pas
  (P91-D-06). Variables d'environnement du plugin : `VF_OPENCODE_ROOT` (dossier du module) et `VF_PLUGIN_ROOT`
  (alias attendu par la Phase 92), `VF_RUNTIME=opencode`, `VF_SESSIONS_DIR` — un seul dossier, deux noms, posés tous
  deux par le plugin (91) ; 92-07 constate et ne repose rien si 91 les pose.
- **OC-D-20 — Index `gsd-*-index.md` non construit en v1** : `/vf-init` OpenCode n'appelle pas
  `build-gsd-capabilities-index.sh` ; `vf-coder` lit les skills `gsd-*` directement. Limite déclarée au README, à
  mesurer en recette (Phase 93) ; réouverture si une mission bute dessus.

- **OC-D-21 — Chemins dans un lab OpenCode : actifs du plugin par racine, données du lab là où les scripts les lisent**
  (arbitrage manager du finding S4 de `revue-90`). Aucune matérialisation de `dist/` sous `.opencode/` (P91-D-17
  confirmé). Les textes générés désignent les **actifs du plugin** (scripts, références, gabarits) par
  `$VF_OPENCODE_ROOT/dist/scripts/…` et `$VF_OPENCODE_ROOT/dist/references/…` (variable posée par le plugin dans les
  shells ; le hook `context` donne la racine absolue aux lectures d'agent). Les **données du lab** (`.claude/memory`,
  `.claude/agent-memory`, listes de protection comme `archive.allowlist`, etc.) gardent le chemin que lisent les
  scripts copiés octet pour octet : le générateur ne réécrit `.claude/` → `.opencode/` que pour les chemins d'actifs.
  Propriété vérifiée par gate : aucun texte généré ne cite `.opencode/scripts`, `.opencode/references` ni
  `.opencode/memory`, et tout chemin de donnée cité par un texte est celui qu'un script lit. Motif : 88 scripts
  copiés tels quels (OC-D-06), un seul jeu de chemins pour textes et scripts, pas d'état dupliqué à désinstaller.

- **OC-D-22 — Trois arbitrages de la re-revue de la Phase 90** (manager, autonomie déléguée) :
  (a) l'énoncé d'OC-D-21 est précisé : la garde `chemin-donnee` couvre **chaque famille déclarée dans `labData`**
  (pas seulement `archive.allowlist`), chaque famille bornée par `/` ou fin de mot ; une donnée citée hors famille
  déclarée est un résidu refusé ;
  (b) cascade `$S` dans l'édition OpenCode : `${VF_OPENCODE_ROOT}/dist/scripts` est le **premier** candidat (le lab ne
  porte pas de scripts propres sous OpenCode) ; `./.claude/scripts` n'est plus tenté en premier, pour qu'un poste qui a
  aussi l'édition Claude n'exécute jamais en silence les scripts de l'autre édition ;
  (c) les familles `.claude/{agents,skills,commands}` citées par les skills de **création ou de reconfiguration de lab**
  (`vf-new-lab`, `vf-calibrate`, `vibeflow-install`, `vf-update`, `skill-creator`) restent hors périmètre v1 de
  l'édition OpenCode : ces skills portent la bannière « moteur » (P90), la création d'agents/skills de lab sous
  `.opencode/` est une limite déclarée au README, mesurée en Phase 93 (R26).

- **OC-D-23 — Re-validation des plans 92 (manager)** : (a) 92-07 est **autorisé** à mettre à jour le compte exact de
  commandes de `plugin/opencode/tests/build.test.mjs` (13 → nombre réel après l'étape `native`, intégrée dans
  `buildDist` pour que l'arbre écrit reste égal à `BUILD.files`) ; c'est une mise à jour de valeur attendue,
  pas un affaiblissement : l'assertion reste exacte, `build.test.mjs` entre dans `files_modified` ; (b) 92-01 : sous
  Claude Code (`VF_RUNTIME` absent ou `claude`), `gsd-run.sh` garde exactement les candidats, codes de sortie et
  stderr de la base ; les candidats OpenCode n'existent que sous `VF_RUNTIME=opencode` (test « seul `./.opencode`
  présent → 64 sous le défaut ») ; (c) les commandes natives citent `$VF_OPENCODE_ROOT` (OC-D-21) ; (d) la liste des
  limites d'INSTALL dérive des décisions en vigueur (OC-D-20, OC-D-22 c, P91-D-14 compris), pas d'un nombre fixé ;
  (e) le job CI porte un `timeout-minutes` et sa durée est mesurée en local.

- **OC-D-24 — Sécurité du plugin (audit-91) et harnais de mutation (incident du 2026-12-04)** :
  (a) **liste blanche d'outils** : un nom d'outil inconnu est **refusé** ; seuls les outils en lecture seule nommés
  (`read`, `glob`, `grep`, `webfetch`, `websearch`, `question`, `skill`, `subagent`, `todo*`) passent sans garde
  d'écriture ; les noms sont normalisés avant correspondance (casse, alias `bash`/`Bash`→`shell`,
  `apply_patch`→`patch`) ; `patch` est éclaté en `Write`/`Edit` par fichier (`*** Add|Update|Delete File:`,
  `*** Move to:`) ; outils MCP et `execute` (Code Mode) refusés par défaut, ouvrables par une liste explicite de
  configuration (`VF_ALLOW_TOOLS`), limite déclarée ; (b) le `cwd` effectif de `shell` est transmis aux gardes et
  un `cwd` hors projet est refusé ; (c) la mémoire d'agent n'est lue que si c'est un fichier régulier réellement sous
  `<projet>/.claude/agent-memory/<id>/` (aucun lien symbolique suivi) ; (d) `driver-lock.sh` valide `VF_SESSION_ID`
  comme les autres ids et refuse un `acquire` sans id valide sous OpenCode ; (e) index de sessions : contenu relu à
  chaque écriture, dossier préexistant trop ouvert refusé ; (f) textes de violation et notes plafonnés ;
  `deps.paths` réservé aux tests ; (g) **harnais de mutation** (incident mesuré par la session principale : processus
  `node --test` orphelins, load 330, mission voisine bloquée) : délai par mutant (`--test-timeout` non nul + délai dur
  côté harnais), lancement en groupe de processus (`detached` + `process.kill(-pid)`), nettoyage garanti des dossiers
  temporaires (`finally`), un mutant qui fait pendre la suite compte comme **tué par délai** (jamais relancé),
  concurrence plafonnée à 2 ; preuve exigée : zéro processus `vf-mut-*`/`vfv-*` après une campagne complète.

- **OC-D-25 — Arbitrages de la recette réelle (Phase 93)** (manager, autonomie déléguée) : (a) **F1** : sous OpenCode
  l'allowlist de dispatch est appliquée (elle ne l'est pas sous Claude Code) ; `vf-coder` reçoit donc l'autorisation de
  dispatcher **tous les agents `gsd-*` que les skills de la chaîne de cycle lancent** (planner, executor,
  phase-researcher, pattern-mapper, plan-checker, verifier, code-reviewer, code-fixer, debugger, …), dérivée par le
  générateur d'une liste déclarée, profondeur ≤ 2 tenue ; (b) **F2** : un 429 du fournisseur rend « NON CONCLUANT :
  témoin indisponible », jamais « harnais sale » ; (c) **F3** : filtre préventif de l'octet NUL dans les sorties d'outil
  (`execute.after`), motif issue OpenCode #58354, sans attendre la mesure Venice ; (d) **F4** : le résumé
  d'`ensure-deps.sh` reflète l'état après application, sans changement de comportement sous Claude Code ; (e) **F5** :
  le registre d'annulation de `vf-config` est rangé sous `.opencode/`, l'écriture de gsd-core dans `~/.gsd/` est dite
  dans la doc ; (f) **F6/F7/R26** : la doc dit que `/vf-init` s'exécute depuis le TUI (ou l'API `…/command`), pas
  comme texte d'`opencode run`, que la garde de début de session pose `.claude/memory/` dans le lab, et que les agents
  de lab posés sous `.claude/agents` sont invisibles sous OpenCode (limite v1, OC-D-22 c).

- **OC-D-26 — Gate de fidélité des descriptions et copies générées** (manager, rejeu local de la CI, 2026-12-05) : la copie
  `plugin/opencode/dist/skills/consolidator/SKILL.md` reprend à l'identique une description déjà en exception dans
  `check-description-fidelity.sh` ; l'exception est étendue à cette copie, avec le même motif et la mention « copie
  générée, fidélité garantie par `check-opencode-drift.sh` et `check-artifact-fidelity.sh --target opencode` ». Pas
  d'exclusion de `dist/` en bloc : une exception porte sur un fichier nommé, jamais sur une famille.

## 5. Profils de modèles (relevé du 2026-12-03, ids vérifiés sur l'API Venice, OpenRouter et models.dev)

| Rôle | `venice` (défaut) | `openrouter` | `direct` |
|---|---|---|---|
| Orchestrateur (primaire `vibeflow`) | `venice/glm-5-3-flash-uncensored` ⚠ sous recette · repli `venice/z-ai-glm-5-3` | `openrouter/z-ai/glm-5.3` (Z.AI épinglé) | `zai/glm-5.3` |
| Codeur (`vf-coder`) | `venice/z-ai-glm-5-3` · repli `venice/deepseek-v4-1-flash-1017` | `openrouter/z-ai/glm-5.3` | `zai/glm-5.3` |
| Juges (`vf-reviewer`, `vf-auditer`, validator) | `venice/deepseek-v4-pro-0813` · repli `venice/z-ai-glm-5-3` | `openrouter/deepseek/deepseek-v4-pro-0813` | `deepseek/deepseek-v4-pro` |
| Workers bon marché (recherche, `gsd-*` de lecture) | `venice/deepseek-v4-1-flash-1017` | `openrouter/deepseek/deepseek-v4.1-flash-1017` | `deepseek/deepseek-flash` |
| Titres (`small_model` / `agents.title`) | `venice/mistral-small-3-2-24b-instruct` | `openrouter/openai/gpt-oss-120b` | `deepseek/deepseek-flash` |
| Option non censurée (worker séparé, opt-in) | `venice/deepseek-v4-1-flash-1017-uncensored` | — | — |

Exclus de tout rôle agentique : `venice-uncensored-1-2`, `llama-3.3-70b`, `abliteration-abliterated-model-large-v2`.
Retirés par Venice le 2026-12-23 : `deepseek-v4-flash-0731`, `deepseek-v4-1-flash`. Coût d'une mission type (hypothèse
MOD §5.1, non mesurée) : ≈ 6,7 $ (`venice`), ≈ 6,0 $ (`openrouter`, `direct`).

## 6. Mesures de recette obligatoires (Phase 93)

R1 version par canal · R2 profondeur réelle · R3 réveil d'un sous-agent par `<background-result>` · R4 contenu du rapport
· R5 reprise par `sessionID` · R6 hooks dans les sessions enfants · R7 blocage par `throw` · R8 priorité frontmatter vs
JSON · R9 `hidden` + permission `subagent` · R10 `question` depuis un enfant · R11 prompt système Venice coupé · R12
recette d'outils par modèle × rôle · R13 réponse vide GLM Flash Uncensored · R14 octet NUL · R15 gsd-core sous V2 · R16
dispatch d'un agent nommé · R17 id de session vu par le shell · R18 env du service V2 · R19 priorité des clés · R20
épinglage OpenRouter · R21 parallélisme · R22 relance de type Stop bornée. Priorité absolue : R2, R6, R7, R15, R16
(sans elles, la discipline ne tient pas). Commande ou geste de chaque mesure :

| # | Mesure | Commande / geste |
|---|---|---|
| R1 | Version par canal | `npm view opencode-ai version; npm view @opencode/cli version` ; `opencode --version` après chaque install |
| R2 | Profondeur réelle | `experimental.subagent_depth` ; agents `probe-a→b→c` ; `opencode run --agent probe-a --format json` ; compter `depth limit` |
| R3 | Réveil d'un manager sous-agent | primaire → probe-manager → probe-worker ; reprise lue dans le NDJSON |
| R4 | Contenu de `<background-result>` | bloc YAML `report:` du worker recopié octet pour octet |
| R5 | Reprise par `sessionID` | question piège sur un fait du premier tour de l'enfant |
| R6 | Hooks dans les sessions enfants | plugin témoin journalise `sessionID`/outil d'un `read` fait par un worker |
| R7 | Blocage par `throw` | garde sur un `edit` interdit ; `git status --porcelain` vide, motif dans la réponse |
| R8 | Priorité frontmatter vs JSON | deux modèles différents pour le même agent ; lire `model` dans les événements |
| R9 | `hidden` + permission `subagent` | dispatch par ID sous `deny` puis `allow` ciblé ; alias `task` |
| R10 | `question` depuis un enfant | `opencode run` borné (Python `subprocess` timeout) ; délai dépassé = blocage |
| R11 | Prompt système Venice coupé | « réponds uniquement : OK » ; aucune persona |
| R12 | Recette d'outils modèle × rôle | ≥ 20 boucles read/edit/write/shell/subagent sur 2 tours ; compter JSON invalide, `{}`, narration sans appel, 400 reasoning, appels répétés, réponses vides ; seuil 0 reproductible |
| R13 | Réponse vide GLM Flash Uncensored | `max_tokens` < 6000 puis ≥ 6000 |
| R14 | Octet NUL (#58354) | `printf 'a\0b'` via shell sous Venice ; sinon filtre `execute.after` |
| R15 | gsd-core sous V2 | `npx -y @opengsd/gsd-core@^1 --opencode --local` ; un skill `gsd-*` exécuté |
| R16 | Dispatch d'un agent nommé | le primaire dispatche `vf-coder` par ID |
| R17 | Id de session vu par le shell | `env \| grep -i session` dans l'outil shell |
| R18 | Env du service V2 | `opencode service set env …` + restart ; doublons de skills `.claude` |
| R19 | Priorité des clés | mauvaise clé d'un côté (env / `auth.json`), bonne de l'autre |
| R20 | Épinglage OpenRouter | `provider.order`, `allow_fallbacks:false` ; `provider_name` de la génération |
| R21 | Parallélisme | 5 workers lancés dans le même tour ; `running` simultanés |
| R22 | Relance de type Stop bornée | sur `idle`, une seule relance |

Mesures précoces (avant les plans 90-92) : `research/MESURES-PRECOCES.md`.
