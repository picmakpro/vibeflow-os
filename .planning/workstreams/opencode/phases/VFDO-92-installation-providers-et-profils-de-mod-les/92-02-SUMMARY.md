---
phase: 92-installation-providers-et-profils-de-mod-les
plan: 02
status: passed
requirements: [OCED-23]
commits: [48aa3564, "(check-profile-ids, voir git log)"]
---

# Plan 92-02 — Profils de modèles (OCED-23)

## Livré
- `plugin/opencode/profiles/{venice,openrouter,direct}.json` : donnée pure, valeurs de la table P92-D-09, repli par ligne, fragments `providers` de P92-D-12.
- `plugin/opencode/tools/lib/profiles.mjs` : `PROFILE_NAMES`, `loadProfile`, `validateProfile`, `modelsOf`, `providerOf`, `envVarFor`, `ADMITTED_ENV`, `EXCLUDED_IDS`, `RETIRED_IDS` (comparaison d'id exact : reste après le premier `/` ou dernier segment, jamais sous-chaîne).
- `plugin/opencode/tests/profiles.test.mjs` : 14 tests, mutants JUGES / EXCLUS / OPTION / AGENTS / ENV / PROVIDERS / SCHEMA tués. Écrit d'abord, vu rouge (module absent), puis vert.
- `plugin/opencode/tools/check-profile-ids.sh` et `tests/test-check-profile-ids.sh` (14 assertions, bouchon d'OpenCode, stdin `/dev/null`).

## Constat I-90-b (rejoué sur le HEAD c4fc7266, après fix-90b)
`dist/agents/` : skill-creator, vf-auditer, vf-coder, vf-crafter, vf-design-judge, vf-reviewer, vibeflow, vibeflow-conductor, vibeflow-validator (9 fichiers).
Les neuf ids attendus : vibeflow `identique`, vibeflow-conductor `identique`, vf-coder `identique`, vf-crafter `identique`, skill-creator `identique`, vf-reviewer `identique`, vf-auditer `identique`, vf-design-judge `identique`, vibeflow-validator `identique`. Aucune correction de profil.

## Vérifications
- `node --test --test-reporter=tap profiles.test.mjs` : 14 tests, 0 fail, rc 0 (zsh et bash).
- orchestrateur venice : `venice/glm-5-3-flash-uncensored venice/z-ai-glm-5-3` ; `juges-non-censures=0` ; `direct.providers` = `{}` ; occurrences `apiKey` = 0.
- `bash tests/test-check-profile-ids.sh` : `== résultat : 14 ok, 0 ko ==`. `check-profile-ids.sh --opencode <inexistant>` : rc=3. `/bin/bash -n` : 0.
- Passe réelle locale (OpenCode 2.4.4, HOME/XDG isolés, clés factices) : rc 0, `ids vérifiés : 19, absents : 0`, aucune ligne ABSENT.
- `test-opencode-node-suites.sh` : rc 0 (23 fichiers de test). `scripts/check-machine-paths.sh` : rc 0. `scripts/check-gate-touche.sh` : rc 0. `plugin/conductor/scripts/check-ajout-retrait.sh --strict` : rc 0.
- `scripts/check-version-sync.sh` : rc 1 uniquement sur « 196 suites ≠ réel 199 » (README) : compteur réaligné par 92-09 comme prévu au plan ; non touché ici.

## Déviations
- P92-D-22 : le plan nomme `plugin/conductor/scripts/check-version-sync.sh` dans le brief ; le script vit à `scripts/check-version-sync.sh`. Utilisé à son vrai chemin. Aucun effet sur le contenu.
- P92-D-23 : `validateProfile` accepte une option `name` (cohérence profil/nom de fichier) en plus de `{distAgents, gsdReference}` ; ajout non contradictoire.
- P92-D-24 : règles supplémentaires de schéma dans `validateProfile` (gate R12 requis ssi uncensored, uncensored limité à l'orchestrateur venice, agent en double, `optional` limité à venice) : durcissement conforme à OC-D-07, sans effet sur le contenu.
- Pas de Gate-Touche : aucun gate, hook ni ci.yml touché (`check-profile-ids.sh` est hors CI).

## Points ouverts
- Aucun. Cases ROADMAP à cocher par le manager : plan 92-02 (OCED-23).
