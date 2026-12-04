---
phase: VFDO-91-plugin-v2-pont-de-hooks-et-session-racine
verified: 2026-12-04T00:11:50Z
status: passed
score: 14/14 must-haves verified
covered_files:
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-01-PLAN.md
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-01-SUMMARY.md
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-02-PLAN.md
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-02-SUMMARY.md
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-03-PLAN.md
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-03-SUMMARY.md
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-04-PLAN.md
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-04-SUMMARY.md
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-05-PLAN.md
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-05-SUMMARY.md
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-06-PLAN.md
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-06-SUMMARY.md
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-07-PLAN.md
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-07-SUMMARY.md
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-08-PLAN.md
  - .planning/workstreams/opencode/phases/VFDO-91-plugin-v2-pont-de-hooks-et-session-racine/91-08-SUMMARY.md
  - plugin/conductor/scripts/driver-lock.sh
  - plugin/conductor/scripts/tests/test-driver-lock-opencode.sh
  - plugin/conductor/scripts/tests/test-guard-driver-lock-opencode.sh
  - plugin/opencode/bridge/build-hooks-bridge.mjs
  - plugin/opencode/bridge/hooks-bridge.json
  - plugin/opencode/index.js
  - plugin/opencode/lib/bridge-table.js
  - plugin/opencode/lib/context.js
  - plugin/opencode/lib/frontmatter.js
  - plugin/opencode/lib/guards.js
  - plugin/opencode/lib/idle.js
  - plugin/opencode/lib/memory.js
  - plugin/opencode/lib/notes.js
  - plugin/opencode/lib/paths.js
  - plugin/opencode/lib/plugin.js
  - plugin/opencode/lib/pretool.js
  - plugin/opencode/lib/register.js
  - plugin/opencode/lib/run-script.js
  - plugin/opencode/lib/session-index.js
  - plugin/opencode/lib/session-root.js
  - plugin/opencode/lib/session-start.js
  - plugin/opencode/lib/shell-env.js
  - plugin/opencode/lib/tool-map.js
  - plugin/opencode/lib/version.js
  - plugin/opencode/tests/test-plugin-v2.sh
covered_digest: "v4:sha256:833957698495b71f3219fb5da8fd2c95b83869ccf0f65abc61b645754ab47d46"
behavior_unverified: 0
overrides_applied: 0
warnings:
  - id: W-1
    severity: moyenne
    file: plugin/opencode/lib/plugin.js
    line: "71-76"
    finding: "L'échec de pose du crochet execute.before (ctx.tool.hook absent ou qui lève) laisse le plugin continuer sans aucune garde PreToolUse : chemin d'erreur d'installation qui devient une autorisation. Déclaré (console.error + note de contexte), mais sans test ni mutant."
    fix: "Faire échouer setup (throw) ou poser un crochet de refus de repli ; ajouter un test « ctx.tool.hook absent / qui lève » et un mutant rouge."
  - id: W-2
    severity: basse
    file: plugin/opencode/lib/pretool.js
    line: "19-20"
    finding: "Une table de pont valide mais sans entrée pretool (entries: []) autorise tout (entries.length === 0 → return). Seul le gate de dérive (bridge --check, CI) l'empêche d'être committée."
    fix: "Option : loadBridgeTable exige au moins une entrée pretool, ou bridge.test.mjs fige counts.pretool === 5."
---

# Phase 91 : Plugin V2 — pont de hooks et session racine — rapport de vérification

**Objectif de la phase (ROADMAP) :** un plugin OpenCode V2 propre à VibeFlow, livré dans `plugin/opencode/`, qui enregistre les artefacts générés, bloque par `throw` les 5 gardes PreToolUse avec refus par défaut, donne l'id de la session racine au verrou de driver, injecte le contexte de démarrage et la mémoire d'agent, relance une seule fois une fin de tour fautive et refuse OpenCode V1. Prouvé sans OpenCode installé, par des tests à faux `ctx`.
**Vérifié :** 2026-12-04, worktree `opencode-edition`, HEAD `9190a83c` (arbre de `plugin/` propre : seuls `.planning/missions/…dag.json` (modifié) et `91-07-SUMMARY.md` (non suivi) diffèrent du commit).
**Statut :** passed (avec 2 avertissements non bloquants W-1 et W-2).
**Re-vérification :** non, vérification initiale.

## Preuves observées (commandes réellement exécutées)

| # | Commande (depuis la racine du worktree) | Code | Sortie utile |
|---|---|---|---|
| 1 | `CI=true bash plugin/opencode/tests/test-plugin-v2.sh` | 0 | `Résultats : 291 tests, 291 pass, 0 fail, 0 skip` |
| 2 | `bash plugin/conductor/scripts/tests/test-driver-lock-opencode.sh` | 0 | `52 PASS / 0 FAIL (mutants tués : 6/6)` |
| 3 | `bash plugin/conductor/scripts/tests/test-guard-driver-lock-opencode.sh` | 0 | `18 PASS / 0 FAIL (mutants tués : 2/2)` |
| 4 | `node plugin/opencode/bridge/build-hooks-bridge.mjs --check` | 0 | silencieux (table committée = régénérée) |
| 5 | `bash plugin/opencode/scripts/check-opencode-drift.sh` | 0 | silencieux |
| 6 | `bash plugin/opencode/scripts/check-opencode-dist.sh` | 0 | silencieux |
| 7 | `bash plugin/conductor/scripts/tests/test-guard-driver-lock.sh` (suite Claude, non modifiée) | 0 | `178 PASS / 0 FAIL` |
| 8 | `bash plugin/conductor/scripts/tests/test-driver-lock.sh` (suite Claude, non modifiée) | 0 | `255 PASS / 0 FAIL` |
| 9 | `git diff --stat $(merge-base HEAD origin/main) -- guard-driver-lock.sh test-driver-lock.sh test-guard-driver-lock.sh tests/fixtures` (merge-base `de19669b`) | 0 | sortie vide : rien ne change côté Claude |
| 10 | mutants à la main sur copies hors worktree (`mut.py`, `mut5.py`, `mutK.py` sous le scratchpad `verif-91/`) | voir tableau des mutants | 13 mutants + 5 retraits d'entrée de table |

La suite lourde `test-driver-lock-ws.sh` n'a pas été lancée (consigne). Le test de temps `rewrite.test.mjs` « linéarité » (Phase 90) n'a pas été joué ni compté. Aucun flake observé malgré un load average de 250 à 280.

### Mutants rejoués à la main (copie hors worktree, un remplacement exact, un fichier de test ; base verte avant mutation)

| Mutant | Fichier muté | Test rejoué | Résultat |
|---|---|---|---|
| A : exit 1 d'une garde devient autorisation | `lib/guards.js` | `guards-verdict` | tué (`not ok 9 - exit 1 : refus`) |
| B : `permissionDecision: deny` devient autorisation | `lib/guards.js` | `guards-verdict` | tué (tests 3 et 11) |
| D : mémoire à 201 lignes | `lib/memory.js` | `memory` | tué (tests 2 et 4) |
| E : l'enfant reçoit le bloc de démarrage | `lib/context.js` | `context` | tué (test 3) |
| F : code non nul d'un hook de démarrage avalé | `lib/session-start.js` | `session-start` | tué (test 6) |
| G : table illisible ignorée dans `execute.before` | `lib/pretool.js` | `guards-refus` | tué (test 6, « refuse tout outil ») |
| H : permissions remplacées au lieu d'ajoutées | `lib/register.js` | `register` | tué (tests 3 et 4) |
| I : `model` recopié depuis le frontmatter | `lib/register.js` | `register` | tué (test 3) |
| J : validation du nom de session retirée | `lib/session-index.js` | `session-index` | tué (test 3, « identifiants hostiles ») |
| K : garde « une seule relance » retirée | `lib/idle.js` | `idle` (nom « séquentiel ») | tué par assertion (`not ok 1 - jamais deux (séquentiel)`) ; sur le fichier entier, la boucle de relance ne se termine pas (délai 300 s) |
| L : l'idle d'un enfant joue les gardes | `lib/idle.js` | `idle` | tué (test 1) |
| M : une violation de fin ne relance plus | `lib/idle.js` | `idle` | tué (tests 2 et 3) |
| C : compteur `launched` non posé avant l'appel | `lib/idle.js` | `idle` | tué par non-terminaison (délai 300 s ; le mutant fait boucler la relance, l'assistant du dépôt compte un délai comme tué, code 124) |
| Retrait de chacune des 5 entrées pretool de `hooks-bridge.json` | table | `guards-real` | 5 sur 5 tués (une garde non routée fait échouer son test « refusé ») |

## Vérité par critère de succès de la ROADMAP

| # | Critère | Preuve (code, test, observation) | Verdict |
|---|---|---|---|
| SC1 | Avec un faux `ctx`, une action violant l'une des 5 gardes lève une exception portant le message de la garde ; la même action conforme passe | `lib/pretool.js:12-35` (`execute.before`, `GuardRefusal` relancée), `lib/guards.js:31-84`, `lib/tool-map.js`. `tests/plugin/guards-real.test.mjs` joue les 5 gardes réelles de `dist/scripts` dans les deux sens (301 lignes refusé / 10 passe ; agent sans frontmatter sous `.claude/agents/` refusé ; écriture `.planning/` depuis une autre racine refusée / depuis la racine détentrice passe ; lecture pleine de registre refusée / `limit 40` passe ; `cat` registre refusé / `head -20` passe). Le retrait de chaque entrée de table est tué (5/5, mutants ci-dessus) | VERIFIED |
| SC2 | Délai, interpréteur absent, script absent, sortie illisible : refus, jamais autorisation silencieuse | `lib/guards.js:32-36` (timeout, ENOENT), `:74-77` (script absent contrôlé avant spawn), `:53-55,62,66` (illisible), `:41-48` (code ≠ 0 dont 17), `lib/pretool.js:31-34` (erreur interne). `guards-refus.test.mjs` refus 1 à 5c, `guards-verdict.test.mjs` (deny, ask, exit 2, exit 1, 17, séquence), `mut-pretool.test.mjs` M1-M10. Mutants A, B, G rejoués à la main : tués | VERIFIED |
| SC3 | Le shell voit `VF_SESSIONS_DIR` ; `driver-lock.sh` résout la racine par l'index ; `driver-lock.sh` et `guard-driver-lock.sh` traitent deux sessions de la même racine comme le même driver, refusent une autre racine ; suites Claude vertes | `lib/shell-env.js:8-14`, `lib/session-index.js`, `lib/session-root.js`, `driver-lock.sh:172-188` (`vf_session_id`, ordre `VF_SESSION_ID` → `OPENCODE_SESSION_ID` via index sans repli sur la variable Claude → variable Claude), refus `no-session-id` aux lignes 974 et 1053. Suites 2 et 3 vertes (52 et 18 PASS), tests croisés `croise-driver-lock` et `e2e` (« shell », « verrou d'une autre racine »), suites Claude 7 et 8 vertes, diff Claude vide (9). `OPENCODE_SESSION_ID` est posé par OpenCode lui-même : non observable sans OpenCode, simulé par le faux shell (mesuré R17/M1 en Phase 91-RESEARCH) | VERIFIED |
| SC4 | Le contexte contient la sortie agrégée des hooks de démarrage et les 200 premières lignes de la mémoire de l'agent ; un hook en échec est signalé sans bloquer | `lib/session-start.js:42-111` (concurrence 6, ordre de table, cache racine → promesse, ligne `[vf-hook … échec …]`), `lib/memory.js:15-38`, `lib/context.js:22-67`. `context.test.mjs`, `session-start.test.mjs` (« échecs déclarés, sans arrêt : délai, script absent, interpréteur absent, code 1 »), `memory.test.mjs`. Mutants D, E, F rejoués : tués | VERIFIED |
| SC5 | Une fin de tour violant une garde de fin déclenche exactement une relance portant le message, jamais deux ; sous V1 ou < 2.4, le plugin ne s'enregistre pas et dit pourquoi | `lib/idle.js:74-107` (racine seulement, `background`, `launched` posé avant `synthetic`, `running`), `lib/version.js`, `lib/plugin.js:23-36`. `idle.test.mjs` (séquentiel, simultané, réentrance, `synthetic` qui lève), `plugin-skeleton.test.mjs` (V1 1.19.6, 2.3.9, illisible, absent : zéro transform, aucun crochet de pont, message nommant la version et les deux commandes de migration ; export unique `default`), `e2e` « version 2.3.9 ». Mutants C, K, L, M rejoués : tués. Remarque de lecture : sous refus, un crochet `context` ne pousse que le message de refus (P91-D-03), ce n'est ni garde ni transform | VERIFIED |

## Vérité par exigence

| Exigence | Réalisation (code) | Test qui échoue si le code est retiré | Verdict |
|---|---|---|---|
| OCED-11 | `lib/register.js:69-142` (agent/skill/command par `transform`, permissions ajoutées, jamais `model`) ; `dist/agents` : 0 fichier avec `model:` | `register.test.mjs` « tout ce qui est généré, et rien d'autre », `e2e` (comptes = fichiers du vrai `dist/`) ; mutants H, I tués | VERIFIED |
| OCED-12 | `lib/version.js`, `lib/plugin.js:23-36`, `index.js` (export `default` seul) | `version.test.mjs`, `plugin-skeleton.test.mjs`, `mut-composition` (b) et (f) | VERIFIED |
| OCED-13 | `lib/pretool.js`, `lib/tool-map.js`, `lib/guards.js` ; payload `{tool_name, tool_input, session_id = racine, agent_type}` | `guards-real` (5 gardes × 2 sens), `guards-verdict`, `tool-map.test.mjs` | VERIFIED |
| OCED-14 | `lib/guards.js`, `lib/pretool.js`, `lib/run-script.js` (spawn sans `shell`, SIGKILL du groupe) | `guards-refus` (5 cas), `mut-pretool` M1-M10, mutants A, B, G rejoués | VERIFIED (voir W-1 pour le cas d'échec d'installation) |
| OCED-15 | `session-index.js`, `shell-env.js`, `driver-lock.sh` (`vf_session_id`) ; `guard-driver-lock.sh` inchangé, racine reçue par le payload (amendement P91-D-05 acté dans REQUIREMENTS) | suites bash 2 et 3 (+ mutants M-DL-1..6, M-G-1..2), `croise-driver-lock`, `session-index`, `session-root` ; mutant J tué | VERIFIED |
| OCED-16 | `session-start.js`, `context.js` | `session-start.test.mjs`, `context.test.mjs` (injection, cache, signalement) ; mutants E, F | VERIFIED |
| OCED-17 | `memory.js` (200 lignes, perte déclarée, id validé `^[A-Za-z0-9._-]+$` sans `..`) ; chemin `.claude/agent-memory/<id>/MEMORY.md` identique à celui de `check-method-budget.sh:607`, script non modifié | `memory.test.mjs`, `mut-contexte` (h)-(k4) ; mutant D tué | VERIFIED |
| OCED-18 | `idle.js` | `idle.test.mjs` ; mutants C, K, L, M | VERIFIED |
| OCED-19 | `tests/plugin/*.test.mjs` (33 fichiers, 291 tests, faux `ctx`), `tests/test-plugin-v2.sh` (refuse le vert à vide, refuse les skips sous `CI=true`) | exécution 1 : 291/291, 0 skip ; 7 fichiers `mut-*` ; 5 retraits de garde tués | VERIFIED |

Aucune exigence orpheline : les 8 plans déclarent ensemble OCED-11 à OCED-19.

## Lecture adverse du diff `1d05ccfd..HEAD` (`lib/`, `bridge/`, `driver-lock.sh`)

| Point recherché | Constat |
|---|---|
| Chemin d'erreur devenant autorisation (garde PreToolUse) | À l'exécution : aucun (délai, ENOENT, script absent, illisible, code ≠ 0 y compris signal, `ask`, JSON vide `{}`, sortie tronquée > 1 Mo : tous des `throw`). À l'installation : **W-1** et **W-2** |
| Injection de commande dans les spawns | Aucune : `spawn(bin, args, …)` sans `shell`, payload en stdin JSON ; `bin` et `args` viennent de la table validée (script `^[A-Za-z0-9._-]+\.sh$`, formes `;|&$\`"'()<>\\` refusées par le générateur) ; `spawnSync("git", ["-C", projectDir, …])` en tableau |
| Nom de session non validé atteignant le disque | Non : index `SESSION_ID_RE` à l'écriture (mutants J et `mut-session` (d) tués), côté bash `case *[!A-Za-z0-9_-]*` avant tout accès ; mémoire d'agent : id validé avant `path.join` ; écriture atomique `wx` + `rename`, lien symbolique planté remplacé, jamais suivi |
| Dépendance d'exécution ou `import` hors `node:`/relatif | Aucun : grep des `import`/`from`/`require` sur `index.js`, `lib/`, `bridge/` sans reste hors `node:` et relatif ; `package.json` sans `dependencies` ; aucun `node_modules` suivi |
| `model` posé sur un agent | Non (`register.js` ne le copie pas ; `dist/agents` : 0 occurrence de `^model:` ; mutant I tué) |
| Permission remplacée au lieu d'ajoutée | Non : `appendPermissions` ajoute, refuse un défaut non tableau, idempotent au rejeu ; mutant H tué |
| Régression côté Claude | Aucune : diff vide sur les 4 chemins protégés ; `driver-lock.sh` ne change de comportement que sous `VF_SESSION_ID` ou `OPENCODE_SESSION_ID` ; `dist/scripts/driver-lock.sh` régénéré, gates de dérive et de dist verts |

## Avertissements (non bloquants, aucun critère de succès n'échoue)

- **W-1 (moyenne), `plugin/opencode/lib/plugin.js:71-76`.** `ctx.tool.hook` absent ou qui lève à l'installation : `declare(...)` écrit sur `console.error` et dans une note de contexte, puis `setup` continue (enregistrement des artefacts, contexte, idle). Aucune garde PreToolUse n'est active et tout outil passe. Aucun test (`/usr/bin/grep "non posées"` dans `tests/plugin` : zéro occurrence) ni mutant ne couvre ce chemin, alors que le commentaire d'en-tête affirme qu'une erreur ne « désarme jamais les gardes » (vrai pour l'erreur d'enregistrement et pour la table illisible, pas pour la pose du crochet). Probabilité faible (le crochet existe sur 2.4.4, mesuré), mais c'est le seul endroit où le refus par défaut cède. Correctif proposé : lever dans `setup` (ou poser un crochet de refus de repli), puis un test « `ctx.tool.hook` absent / qui lève » et un mutant rouge. Décision à prendre par le manager : durcir en gap de clôture, ou accepter en l'état (déclaré). Non retenu comme BLOCKER : les quatre cas du critère SC2 et l'erreur interne à l'exécution sont couverts, et l'énoncé d'OCED-14 ne vise pas l'installation.
- **W-2 (basse), `plugin/opencode/lib/pretool.js:19-20`.** `entries.length === 0` autorise : une table sans entrée pretool serait acceptée par `loadBridgeTable`. La dérive (`--check`, rouge en CI) et `bridge.test.mjs` (« comptes et modules de la table ») empêchent aujourd'hui qu'elle soit committée.

## Remarques d'information (hors verdict)

- Les mutants C et K, lancés sur le fichier `idle.test.mjs` entier, finissent par non-terminaison (la relance boucle quand le compteur est retiré) et non par assertion ; l'assistant du dépôt compte ce délai comme « tué » (code 124). Rejoué par nom de test (« séquentiel »), K échoue par assertion.
- Une session shell peut forger son identité (`VF_SESSION_ID=…` en préfixe, ou écriture dans `$VF_SESSIONS_DIR/<son-id>`) : même classe que `CLAUDE_CODE_SESSION_ID=…` sous Claude Code, doctrine « garde anti-accident, pas anti-adversaire » du script. Rien à corriger en Phase 91.
- Si le dossier d'index est indisponible, chaque appel d'outil est refusé (échec fermé, bruyant, `plugin.js:60-68`) : choix de disponibilité, déclaré.
- Les gardes sont copiées octet pour octet et visent les chemins Claude (`.claude/agents/`, `.claude/memory/`) ; limites U1 à U6 et hooks non pontés (PostToolUse, UserPromptSubmit, SessionEnd) déclarées dans `plugin/opencode/README.md` (« Plugin V2 — limites ») et dans la table. Les comportements réels sous OpenCode (ordre config ↔ transform, commande TUI, Code Mode, `experimental.idle` avant 2.4.4) relèvent de la Phase 93 par décision du CONTEXT, et le périmètre de l'objectif exclut OpenCode installé : ils ne sont pas des éléments de vérification humaine de la Phase 91.
- Suivi administratif à la charge du manager : les cases de la ROADMAP (Phase 91) et d'OCED-11 à OCED-19 sont encore « Pending » dans REQUIREMENTS.md ; ce rapport n'y touche pas.

## Verdict

Les 5 critères de succès et les 9 exigences OCED-11 à OCED-19 sont réalisés par du code livré et par des tests qui échouent quand le code est retiré (13 mutants rejoués à la main, tous tués : 12 par assertion, dont K confirmé en filtrant le test, et 1 (C) par non-terminaison ; plus 5 retraits de garde de table tous tués). Les suites demandées rendent 0 sans skip. Aucun trou bloquant ; deux avertissements (W-1 moyenne, W-2 basse) laissés à la décision du manager.

---

_Verified: 2026-12-04T00:11:50Z_
_Verifier: Claude (gsd-verifier)_

## Suite donnée aux avertissements (exécutant, après la vérification)

- **W-1 corrigé** (`5c0ddd63`) : `setup` lève `VF-GARDE [vf-bridge] gardes PreToolUse non posées, plugin non chargé` si `ctx.tool.hook` manque ou lève ; test e2e et mutant (j).
- **W-2 corrigé** (`5c0ddd63`) : une table valide sans entrée `pretool` est traitée comme illisible (tout outil refusé) ; test e2e et mutant (k).
- Rejeu après correctif : `CI=true bash plugin/opencode/tests/test-plugin-v2.sh` rc 0, 295 tests, 295 pass, 0 skip.
