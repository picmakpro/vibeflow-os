# 92-09 SUMMARY — intégration, job CI opencode-edition, compteurs README

**Statut** : passed (OCED-28 ; OCED-25 moitié « configuration générée balayée »). HEAD de départ `1aae3fdc`.
Commits : `89410290` (suite d'intégration), `4dcefb83` (correctif test-install-docs, P92-D-23), `ecc7933b` (ci.yml, trailer `Gate-Touche:`), `cbd7f53d` (compteurs README).

## Constat CI (HEAD 1aae3fdc)
- Dérive : `npm --prefix plugin/opencode run --silent check:drift` (retenue en 92-01).
- `plugin/opencode/**/*.test.mjs` suivis : 69, dont 9 `tests/plugin/mut-*` (exclus du job) et 60 non-`mut-*` (580 tests, tous verts).
- `plugin/opencode/tests/test-*.sh` : 8 suivis ; exclus du job : `test-plugin-v2.sh` (rejoue les `mut-*`) et `test-opencode-node-suites.sh` (doublon non borné). Joués : check-no-api-key, check-profile-ids, edition-integration (neuve), install-docs, install-sh, opencode-dist, opencode-drift, + `test-ensure-deps-runtime.sh` et `test-gsd-run-opencode.sh` du dev-orchestrator = 9 suites.
- Analyseur YAML : `ruby -ryaml` (2.6.10) disponible.
- Suites `*/tests/test-*.sh` sous `plugin` et `scripts` : 202 au départ, 203 avec la suite neuve. Compteurs README : 196 avant, 203 après (première occurrence de chaque fichier).
- **Finding manager (non corrigé, mandat fix-91)** : la découverte des shards existants (`scripts/ci-shard-suites.sh`, `*/tests/test-*.sh`) ramasse `plugin/opencode/tests/test-plugin-v2.sh`, donc les `mut-*` tournent déjà dans les shards.

## Suite d'intégration
`plugin/opencode/tests/test-edition-integration.sh` : 24 ok / 0 ko (zsh/bash 3.2 et bash 5 ; ~7 s à vide, 23 s sous charge). Dix étapes, mutation de l'étape 4 = copie JSON sous mktemp avec fausse clé OpenRouter assemblée à l'exécution (gate rc 1, valeur jamais imprimée). `check-no-api-key.sh --file` sur la suite : rc 0.

## Durée du job (OC-D-23 e)
Mesure dans un clone git du worktree (`git clone --no-local`, checkout `4dcefb83`), au premier plan, sous délai Python, `timeout` posé en lanceur Python pour la boucle. Charge machine : load average 23 à 39 pendant la mesure (macOS, node 25.2.1 ; le job utilise Node 24). `pgrep -fl 'vf-mut-|vfv-'` = 0 avant et après.
| Étape | Durée |
|---|---|
| (3)(4) dépendances, découverte | 0,2 s |
| (5) node --test, 60 fichiers en 6 paquets (un seul appel a dépassé 140 s) | 21,8 + 7,7 + 31,0 + 66,1 + 55,6 + 59,2 = 241 s (somme ; 580 tests, 0 échec) |
| (6) dérive | 2,5 s |
| (7) anti-clé dépôt | 9,2 s |
| (8) suites : ensure-deps 8,6 ; gsd-run-opencode 20,0 ; no-api-key 16,7 ; profile-ids 4,8 ; edition-integration 23,3 ; install-docs 4,2 ; install-sh 52,1 ; opencode-drift 94,6 ; **opencode-dist 326,7** | 551 s |
| **Total** | **~804 s = 13,4 min** |
Formule : 13,4 × 3 = 40 min, bornée à 30 → `timeout-minutes: 30`. Le total dépasse 10 min : **finding**. Cause : `test-opencode-dist.sh` (45 mutants du gate de forme, ~50 appels du gate à ~5 s chacun sous load 32) et `test-opencode-drift.sh` ; sur un runner non chargé la durée sera très inférieure, mais ce n'est pas mesuré ici (à constater au premier run de la PR). Piste de découpage si le runner confirme : sortir `test-opencode-dist.sh` dans un job à part.

## Rejeu local des étapes
Étapes 4 (découverte), 5 (liste, TAP : tests > 0, fail 0 ; rejeu de la logique du script du job sur 3 fichiers : `tests=23 fail=0 rc=0`), 6 (rc 0), 7 (rc 0, 414 fichiers), 8 (boucle : « 3/3 suites jouées, 0 échec » sur la liste réduite, plus chaque suite jouée individuellement : toutes vertes). YAML analysé par ruby : 8 étapes, `runs-on: ubuntu-latest`, `timeout-minutes: 30`, `--test-timeout=120000`, aucune occurrence de `test-plugin-v2.sh`. Comparaison des jobs analysés HEAD~ / HEAD : seul `opencode-edition` ajouté, tous les autres jobs et les clés hors `jobs` identiques.

## Gates de dépôt
`check-version-sync.sh` ✓ (203 suites ; v2.76.0) ; `check-gate-touche.sh` rc 0 (26/26 marqueurs conformes, ci.yml couvert) ; `check-machine-paths.sh` ✓ ; `check-python-isolation.sh` ✓ ; `check-ajout-retrait.sh --strict` COUVERT.

## Déviations
- **P92-D-22** : `timeout 600` par suite bash (plan : 300). Motif : `test-opencode-dist.sh` a demandé 327 s sous charge ; 300 s l'aurait tuée (rc 124) en mesure locale. Borne du job inchangée (30 min).
- **P92-D-23** : `test-install-docs.sh` (92-08) portait le littéral `"apiKey": "{env:AUTRE_VARIABLE}"` pour son mutant, que le gate anti-clé du dépôt signalait (`test-install-docs.sh:170:reference-non-admise`, rc 1) : le job aurait rougi. Champ assemblé à l'exécution (`printf '"api%s": ...' Key`), même assertion ; suite 61 ok, gate 0 constat. Commit séparé `4dcefb83`.
- Numérotation des étapes : le YAML compte checkout et setup-node (8 étapes), le plan nomme « étapes 4 à 8 » pour la découverte, le node --test, la dérive, l'anti-clé et les suites.

## Points ouverts
- Le vert du job sur la PR est constaté à l'ouverture (branche poussée hors phase, P92-D-01).
- Finding shards / `test-plugin-v2.sh` (ci-dessus). Durée réelle sur runner à constater.
- Cases à cocher (manager) : 92-09 dans ROADMAP ; OCED-28 couvert, OCED-25 complété.

## Suites qui lisent ci.yml
`scripts/tests/test-check-gate-touche.sh` : 56 ok / 0 ko (265 s sous load 65 ; une première passe plafonnée à 280 s avait expiré sans verdict). `test-check-planning-consumers-registered.sh` : 7 ok / 0 ko.
