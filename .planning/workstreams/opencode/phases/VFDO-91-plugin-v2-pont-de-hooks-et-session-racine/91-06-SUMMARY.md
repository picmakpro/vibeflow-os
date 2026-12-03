---
phase: VFDO-91-plugin-v2-pont-de-hooks-et-session-racine
plan: 06
status: complete
requirements: [OCED-16, OCED-17, OCED-18, OCED-19]
---

# 91-06 — contexte de démarrage, mémoire d'agent, gardes de fin

Livré : `lib/session-start.js`, `lib/memory.js`, `lib/context.js`, `lib/idle.js` et cinq suites (79 tests avec `imports`, 0 annulé,
0 ignoré ; `mut-contexte` : 31 mutants). `test-check-method-budget.sh` : 528 PASS / 0 FAIL (chemin de mémoire inchangé).
`check-machine-paths.sh` vert.

## Interfaces exportées (pour 91-07)

- `session-start.js` : `SESSION_START_HEADER`, `createSessionStart({entries, scriptsDir, bash, projectDir, pluginRoot, runScript, concurrency, capChars, defaultTimeoutMs})` → `{blockFor(root)}`.
- `memory.js` : `DEFAULT_ALIASES`, `readAgentMemory(projectDir, agentId, {aliases, maxLines})`.
- `context.js` : `installContext(ctx, {roots, index, notes, sessionStart, projectDir, pluginRoot, paths, memoryAliases})` → `{installed: true}` ; `rootLinePart(pluginRoot)`. `pluginRoot` (ou `paths.root`) est obligatoire (TypeError sinon).
- `idle.js` : `RELAUNCH_HEADER`, `IDLE_UNAVAILABLE_NOTE`, `installIdle(ctx, {entries, scriptsDir, bash, projectDir, pluginRoot, roots, notes, runScript, timeoutMs})` → `{installed}`.

## Ordre des parties poussées dans `event.system` (stables d'abord)

1. ligne de racine du plugin (amendement OC-D-21) : `VF_OPENCODE_ROOT=<chemin absolu>` + phrase de substitution à `${VF_OPENCODE_ROOT}` pour l'outil de lecture ; **à chaque requête, racine et enfant** ;
2. bloc de démarrage (`# VibeFlow — contexte de démarrage …`), session racine seulement, même texte à chaque requête ;
3. mémoire de l'agent (une section `# Mémoire d'agent — <id>` par id) ;
4. notes du pont (`notes.take`), une partie jointe par `\n`.
Chaque étape est dans son propre `try` : une erreur devient `[vf-bridge] contexte : <étape> impossible : …` + `console.error`.

## Sémantique appliquée

- `tolerant` : code non nul absorbé et stdout conservé (lecture « `|| true` » de 91-03) ; délai, interpréteur ou script absent restent des échecs déclarés.
- Garde de fin, exit 0 : stdout vide → rien ; objet JSON avec `systemMessage` → note relayée `[vf-bridge] garde de fin <script> : <message>` ; tout autre stdout → note « sortie illisible », pas de relance.
- Verrou « en cours » tenu pendant l'exécution des gardes seulement ; le compteur « relancée » est posé avant `synthetic` et c'est lui qui protège la réentrance. Sans violation, le compteur n'est pas touché : la garde rejoue à l'idle suivant.
- `entries` des deux installateurs sont filtrées par `kind` (`entriesFor`) : la table complète est acceptée.
- Troncature du bloc : la ligne `[… bloc tronqué à 20 000 caractères — N caractères non injectés]` est comprise dans les 20 000 ; N exact.

## Mutants et test qui tue chacun (`mut-contexte.test.mjs`)

(a) concurrence illimitée, (d) plafond retiré, (e) ligne de délai supprimée, (f) ordre d'achèvement, (g) `tolerant` ignoré, (b') cache contourné : `session-start.test` ·
(b) cache contourné (journal des scripts), (c) enfant avec bloc, (z) index non écrit : `context.test` ·
(h) 200→201, (i) perte retirée, (j) rôle retiré, (k) validation d'id retirée entièrement, (k')(k'')(k''') classe de caractères / `..` / `.` retirés séparément, (k4) alias non tableau accepté : `memory.test` ·
(u) ligne VF_OPENCODE_ROOT retirée, (u') première requête seulement, (u'') racine seulement, (u''') chemin non absolu, (u'''') consigne de substitution retirée : `context.test` ·
(l) enfants non filtrés, (m) `background` ignoré, (n) compteur non contrôlé, (o) incrément après `synthetic` (réentrance), (p) `stop_hook_active: true`, (q) erreur traitée en violation, (r) verrou retiré (simultané), (s) phrase de dégradation retirée, (t) note d'indisponibilité retirée : `idle.test`.

## Écarts

- **Amendement OC-D-21** (manager) : ligne `VF_OPENCODE_ROOT` ajoutée en tête des parties, `pluginRoot`/`paths` pris en paramètre de `installContext` (nom suivi : `pluginRoot`, repli `paths.root`) ; test dans `context.test`, mutants (u)…(u'''') .
- Tests écrits avec le code (pas de phase rouge séparée tracée).
- Le plan proposait un mutant « `Object.hasOwn` retiré » sur l'alias : équivalent (la valeur héritée n'est pas un tableau, `Array.isArray` la rejette) ; remplacé par le mutant (k4) sur `Array.isArray`, tué par un test d'alias mal formé.
- `mut-contexte.test.mjs` dure ≈ 5 minutes (31 mutants × copie du module) : la commande <verify> complète du plan est basculée en tâche de fond par le harnais ; chaque fichier tourne seul en quelques secondes.
- Aucun helper de test ajouté ; les petits constructeurs d'entrées sont dupliqués dans les suites (hors `files_modified`).
