---
phase: 92-installation-providers-et-profils-de-mod-les
plan: 07
status: passed
requirements: [OCED-22, OCED-24, OCED-26]
commits: [a5bdbf11, c7e6222f]
---

# 92-07 — commandes natives /vf-init, /vf-models, /vf-model-probe et étape native de buildDist

## Livré
- `plugin/opencode/native/commands/{vf-init,vf-models,vf-model-probe}.md` : frontmatter `description` + `agent: vibeflow`, uniquement `${VF_OPENCODE_ROOT}` (OC-D-21/23 c), seuls outils nommés `question` et `shell` (OC-D-24 a).
- `generator/lib/native.mjs` (`readNative`, `collectNative`) branché dans `buildDist` après le bloc commandes, avant `checkExceptions` et `buildManifest` ; compteur `natives` dans `report.counts`. `generator/cli.mjs` inchangé.
- Tests : `tests/native-commands.test.mjs` (8, dont 4 mutants d'ordre de `/vf-init` tués), `tests/generator-native.test.mjs` (3 : G1, G2, G3), `tests/plugin/native-commands-registered.test.mjs` (2 : E1). Aucun usage de `helpers/mutate.mjs` ni `mut-*` (OC-D-24 g).
- `tests/build.test.mjs` : seul test des Phases 90/91 modifié — compte `commands/` 13 -> 16 (égalité exacte, 13 converties + 3 natives) et trois noms natifs assertionnés ; titre mis en cohérence. Arbitrage : OC-D-23 a, consigné au registre le 2026-12-04 (manager vf-dev-manager, sous l'autonomie déléguée par Willy, /vf-auto session principale, 2026-12-03).
- `dist/commands/vf-{init,models,model-probe}.md` et `dist/manifest.json` régénérés par `npm --prefix plugin/opencode run --silent generate`.

## Constat 90/91 (HEAD de départ 634d6c6b)
(a) `generator/build.mjs`, `buildDist` ; branchement après le bloc « commandes », avant `checkExceptions` (l.154) et `buildManifest` (l.156).
(b) `dist/manifest.json` : `commands[]` = registre des sources converties (13) ; chaque fichier de `files[]` porte `{path, sha256, mode, from}` ; `from` d'une commande générée = `plugin/commands/<nom>.md` ou `synthesized`.
(c) Tests qui comptent `dist/commands/` : seul `tests/build.test.mjs` (`list('commands/').length`, l.69, 13 au départ, 16 réel mesuré après étape native). `commands.test.mjs` (13) et `config.test.mjs` (`perimeter.expected.commands: 13`) comptent la sortie de `convertCommands` seule : inchangés, verts. `tests/plugin/contrat-dist.test.mjs` et `e2e.test.mjs` comparent au nombre réel de fichiers (pas de valeur figée).
(d) `lib/register.js` l.49 (`listFiles(paths.commandsDir, ".md")`) et l.119 (`ctx.command.transform`) : énumération de `dist/commands/*.md`.
(e) I-91-a constatée : quatre variables posées par `lib/shell-env.js` (l.10-13 : `VF_SESSIONS_DIR`, `VF_OPENCODE_ROOT`, `VF_PLUGIN_ROOT`, `VF_RUNTIME = "opencode"`) ; `tests/plugin/shell-env.test.mjs` les assertionne (vert). `lib/shell-env.js`, `lib/runtime-env.js` (inexistant), `index.js`, `package.json` : inchangés (constat).
(f) `package.json` : pas de champ `files` (`"absent"`), pas de `.npmignore` : rien n'exclut `dist/`, `tools/`, `profiles/`, `index.js`, `lib/` (test V3 le vérifie).
(g) Refus du gate de forme applicables aux commandes (`generator/lib/verify.mjs`) : `residu` (l.94), `chemin-actif` (l.117), `chemin-donnee`, `cle-api` (l.139) ; `check:dist` rc 0 avec les trois natives.
(h) Avant toute modification : `check:drift` rc 0, `git status --porcelain -- plugin/opencode/dist` vide.

## Mesure avant/après (étape 7)
- `check:drift` avant régénération : rc 1, lignes `DERIVE` = {commands/vf-init.md, commands/vf-model-probe.md, commands/vf-models.md, manifest.json} exactement.
- Après `generate` : `git status --porcelain -- plugin/opencode/dist` = `M manifest.json` + 3 `??` commands/vf-*.md, aucun autre chemin. `check:drift` rc 0, `check:dist` rc 0. `cmp -s native/commands/vf-init.md dist/commands/vf-init.md` rc 0.

## Vérifications (HEAD c7e6222f)
- 4 fichiers neufs/modifiés (native-commands, generator-native, native-commands-registered, build) : 21 tests, 0 échec.
- Suites du plugin 91 hors `mut-*` (liste explicite) : 277 tests, 0 échec. `CI=true bash tests/test-plugin-v2.sh` : 277/277, 85 s.
- `tests/*.test.mjs` du module : tous verts, rejoués par quatre paquets puis par fichier (96, 54, 38+30+27, 58 tests ; 0 échec) car `test-opencode-node-suites.sh` d'un seul tenant dépasse 140 s sous charge (load 35-45) ; une première tentative bornée à 140 s l'a tué (le garde-fou `subprocess.run` ne tue pas les orphelins `node --test`, balayés à la main). Le script lui-même n'a donc pas été rendu en une passe : seule sa liste de fichiers a été rejouée.
- `test-opencode-drift.sh` : 14 OK / 0 KO, 42 s. `test-opencode-dist.sh` : 45 OK / 0 KO, **157 s** observés (au-delà de 150 s, laissé jusqu'à 175 s).
- `tools/check-no-api-key.sh --dir plugin/opencode/native` : rc 0 (0 constat sur 3 fichiers).
- `scripts/check-machine-paths.sh` rc 0 ; `scripts/check-gate-touche.sh` rc 0 (25/25) ; `check-ajout-retrait.sh --strict` rc 0.
- `bash plugin/conductor/scripts/check-description-fidelity.sh` : rc 3 (PyYAML introuvable pour python3) : indéterminé, jamais lu comme un vert.
- `scripts/check-version-sync.sh` : rc 1 (`README.fr.md : '196 suites' ≠ réel=201`). Aucun `test-*.sh` n'a été ajouté par ce plan ; compteur propre à 92-09 (compteurs de suites des README racine), non corrigé ici.

## Déviations
- P92-D-22 : le mutant d'ordre n'est pas « rouge avant le code » pour `native-commands.test.mjs` : les trois textes ont été écrits avant le test (le texte est la spécification), mais les quatre mutants en mémoire prouvent la capacité du contrôle ; `generator-native` et `native-commands-registered` ont été vus rouges avant le code puis verts. Motif : un test sur un fichier de texte ne peut rougir qu'à la mutation.
- P92-D-23 : le chemin du test E1 est dérivé de `import.meta.url` (et non de `helpers/mutate.mjs`) pour respecter OC-D-24 g.
- Aucun SHA figé ni nombre de fichiers présumé : le compte 16 est la valeur mesurée sur le HEAD d'exécution.

## Rapport au manager (tâche 3)
`VF_PLUGIN_ROOT` et `VF_OPENCODE_ROOT` sont deux noms du même dossier, posés tous deux par le plugin (OC-D-19) ; les commandes natives n'emploient que `VF_OPENCODE_ROOT`. Rien corrigé. Fichiers « inchangé (constat) » : `lib/shell-env.js`, `index.js`, `package.json`, tout `lib/`.

## Cases à cocher (pour le manager, STATE/ROADMAP non touchés)
92-07 : OCED-22 (commande `/vf-init`), points d'entrée de OCED-24 et OCED-26, critère de succès 2.
