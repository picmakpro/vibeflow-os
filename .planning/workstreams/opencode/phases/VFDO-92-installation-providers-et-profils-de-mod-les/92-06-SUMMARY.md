---
phase: 92-installation-providers-et-profils-de-mod-les
plan: 06
status: passed
requirements: [OCED-26]
commits: [4db30362, 53dc1e05, aa0f4a71]
---

# 92-06 — sonde d'adoption vf-model-probe (P92-D-14, P92-D-19)

## Livré
- `plugin/opencode/tools/vf-model-probe.mjs` : CLI (`--profile` ou `--model` + `--role`, `--opencode`/`VF_PROBE_OPENCODE`, `--witness`, `--timeout-s`, `--keep-lab`, `--json`). Une passe = bac neuf, tour 1, tour 2 en `--session`, compteurs, vérification sur disque ; seconde passe seulement si la première est sale. Chaque `run` est borné (`spawnSync` + `timeout`, groupe de processus achevé à la sortie), le bac est supprimé en `finally`.
- `tools/lib/probe-ndjson.mjs` (`parseNdjson`, `sessionOf`, `stepsOf`, `textOf`), `probe-counters.mjs` (six compteurs, `pluginRefusalsOf`), `probe-verdict.mjs` (`isCleanPass`, `verdictOf`, `exitCodeOf`), `probe-lab.mjs` (bac, consignes, `verifyOps`, `removeLab`).
- `tools/probe/lab/probe-main.md` (primaire) et `probe-leaf.md` (sous-agent caché), `tools/probe/recipes/{orchestrator,coder,judge,worker}.json` : 22, 22, 20, 20 opérations sur 2 tours (orchestrateur : 9 `subagent`, 5 `write` ; codeur : 10 `edit` sur un fichier de 300 lignes ; juge : lecture seule, vérifiée par comparaison d'instantané ; worker : `read` et `shell` de recherche). Jetons tirés par `crypto.randomBytes` à chaque exécution.
- Tests : `vf-model-probe.test.mjs` 16 (N1, C0-C7, V1a-e, V2, MUT), `vf-model-probe-cli.test.mjs` 14 (R1, L1, K-none, K-auth, G-clean, G-dirty, G-unstable, W-absent, G-plugin, OPS, G-model, U, B, J), bouchon `tests/fixtures/probe/fake-opencode.mjs` (mode 100755 en git), modes `clean`, `dirty`, `dirty-then-clean`, `plugin-refuse`, `skip-ops`.

## Vérifs (rc)
- `node --test vf-model-probe.test.mjs` 16/16 rc 0 ; `vf-model-probe-cli.test.mjs` 14/14 rc 0 ; verify 2 du plan (`env -u VENICE_API_KEY … --opencode <bouchon>`) : `rc=3`, sortie avec `NON MESURÉ — variable VENICE_API_KEY absente`.
- MUT : retrait de l'incrément `args_vides` dans une copie sous `mkdtemp` : verdict `garder` contre `basculer` pour le module réel ; le test exige que le remplacement change le texte.
- `test-opencode-node-suites.sh` : 292 tests, 291 pass ; le seul rouge (`rewrite.test.mjs` « linéarité », tolérance de temps de 50 ms, load 100+) passe isolé (19/19) et le générateur n'est pas touché. `test-opencode-drift.sh` rc 0 (14 OK). `CI=true test-plugin-v2.sh` rc 0 (275 pass). `check-no-api-key.sh` rc 0 (400 fichiers ; `--dir tools/probe --file vf-model-probe-cli.test.mjs` rc 0). `scripts/check-machine-paths.sh` rc 0, `check-gate-touche.sh` DECLARE rc 0, `check-ajout-retrait.sh --strict` COUVERT rc 0.
- `test-opencode-dist.sh` : non rejouée au complet, deux tentatives ont dépassé 140 et 148 s (machine chargée, la suite prend plus de 150 s). Aucun fichier de `generator/`, `dist/` ni `index.js` n'est touché : dernier résultat connu, 45 OK au plan 92-05.
- `check-version-sync.sh` rc 1 : compteur « 196 suites » des README racine contre 201, préexistant, dévolu à 92-09.

## Passe réelle (non bloquante)
OpenCode 2.4.4, profil venice, rôle worker, sans clé Venice, HOME et XDG_* isolés, `OPENCODE_DISABLE_CLAUDE_CODE=1`. Le plan prévoit `--timeout-s 240` ; la contrainte de 150 s par commande a imposé `--timeout-s 40` (déviation P92-D-26).
- Code de sortie : **3** (jamais 0).
- Ligne : `venice/worker venice/deepseek-v4-1-flash-1017 : NON MESURÉ — variable VENICE_API_KEY absente`.
- Témoin `opencode/deepseek-v4.1-flash-free` : « harnais sale — ne vaut pas pour venice/deepseek-v4-1-flash-1017 ». Passe 1 : six compteurs à 0, `operations_non_verifiees=5`, 68 s. Passe 2 : six compteurs à 0, `operations_non_verifiees=9`, 40 s. Durée totale 116 s. Aucune erreur de lancement ni de délai relevée.
- Lecture : le modèle gratuit n'a pas tout exécuté sous le plafond de 40 s par tour ; ce résultat ne vaut ni pour Venice ni comme verdict. Il prouve que le harnais, le bac, les deux tours et la vérification sur disque tournent contre un vrai OpenCode.
- Survivants : bac supprimé, `pgrep -f vf-probe-` = 0.

## Déviations
- P92-D-26 : passe réelle à `--timeout-s 40` au lieu de 240 (budget de 150 s par commande, brief d'exécution).
- P92-D-27 : `--opencode` relatif est résolu contre le cwd à l'appel (le bac est le cwd des `run`) ; sans cela le verify du plan, qui passe un chemin relatif, échouait en ENOENT.
- P92-D-28 : le bouchon, sans `FAKE_OC_RECIPE` ni `FAKE_OC_STATE` (verify du plan), prend la recette du worker et garde son état dans le bac.
- P92-D-29 : les noms de champs requis des outils acceptent des alias (`path`/`filePath`/`file_path`, `oldString`/`old_string`, `agent`/`subagent_type`, `command`/`cmd`) : le schéma des arguments des outils d'OpenCode n'est pas figé par le plan.
- P92-D-30 : le verdict du témoin se dit « harnais propre / sale / instable », jamais « garder », pour qu'aucune ligne du rapport ne puisse se lire comme un feu vert sur un modèle non mesuré.
- Un pas qui n'a que des appels refusés par le plugin n'est pas compté `reponses_vides` (trouvé par C7).
- Les recettes sont écrites par un générateur jetable (hors dépôt) ; seuls les JSON sont livrés.
- Pas de trailer Gate-Touche : aucun gate, hook ni `ci.yml` touché.

## Hypothèses non mesurées
Les noms exacts des arguments des outils `read`/`write`/`edit` en 2.4.4 et la manière dont le modèle gratuit répond aux consignes complètes (5 et 9 opérations non vérifiées) ne sont pas analysés ; à examiner avec `--keep-lab` en Phase 93. Aucun modèle Venice n'a été mesuré (aucune clé).

## Points ouverts
- Cases à cocher pour le manager : 92-06 (OCED-26 ; moitié « sonde » du critère de succès 4).
- 92-07 appelle `vf-model-probe.mjs` (`/vf-model-probe`) ; 92-08 doit avertir que le contenu du bac est envoyé au modèle (T-92-19).
- `test-opencode-dist.sh` dépasse 150 s sur un poste chargé : à rejouer par le manager.
