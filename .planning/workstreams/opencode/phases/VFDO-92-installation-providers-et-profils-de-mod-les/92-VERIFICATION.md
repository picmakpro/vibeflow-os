---
phase: 92-installation-providers-et-profils-de-mod-les
verified: 2026-12-04T17:55:00Z
status: human_needed
score: 4/5 must-haves verified
covered_files:
  - ".github/workflows/ci.yml"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-01-PLAN.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-01-SUMMARY.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-02-PLAN.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-02-SUMMARY.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-03-PLAN.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-03-SUMMARY.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-04-PLAN.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-04-SUMMARY.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-05-PLAN.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-05-SUMMARY.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-06-PLAN.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-06-SUMMARY.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-07-PLAN.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-07-SUMMARY.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-08-PLAN.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-08-SUMMARY.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-09-PLAN.md"
  - ".planning/workstreams/opencode/phases/VFDO-92-installation-providers-et-profils-de-mod-les/92-09-SUMMARY.md"
  - "plugin/dev-orchestrator/scripts/ensure-deps.sh"
  - "plugin/dev-orchestrator/scripts/gsd-run.sh"
  - "plugin/opencode/docs/INSTALL.fr.md"
  - "plugin/opencode/docs/INSTALL.md"
  - "plugin/opencode/install.sh"
  - "plugin/opencode/native/commands/vf-init.md"
  - "plugin/opencode/native/commands/vf-model-probe.md"
  - "plugin/opencode/native/commands/vf-models.md"
  - "plugin/opencode/profiles/direct.json"
  - "plugin/opencode/profiles/openrouter.json"
  - "plugin/opencode/profiles/venice.json"
  - "plugin/opencode/tools/check-no-api-key.sh"
  - "plugin/opencode/tools/vf-config.mjs"
  - "plugin/opencode/tools/vf-model-probe.mjs"
covered_digest: "v4:sha256:0520767f037f23acd93521033082d359923f0d23554a066c069af44846127cd9"
behavior_unverified: 1
overrides_applied: 0
re_verification: false
deferred:
  - truth: "Le job CI opencode-edition est vert sur la PR (critère de succès 5, seconde moitié)"
    addressed_in: "Phase 93"
    evidence: "ROADMAP Phase 93, critère 5 : « Une PR est ouverte depuis feat/opencode-edition avec une CI verte » ; la branche n'est pas poussée (P92-D-01, OC-D-13)"
  - truth: "Le geste réel : install.sh sur machine sans OpenCode, plugin add réel, /vf-init réel sous OpenCode"
    addressed_in: "Phase 93"
    evidence: "ROADMAP Phase 92 critère 1 (« le geste réel est joué en Phase 93 ») et Phase 93 critère 1 ; OCED-29, OCED-30"
behavior_unverified_items:
  - truth: "Sous OpenCode, /vf-init ne pose gsd-core qu'après confirmation par l'outil question, et un refus arrête avant l'application (critère de succès 2, OCED-22)"
    test: "Dans OpenCode V2 sur un lab de test, lancer /vf-init, refuser à la question de portée, puis relancer et accepter"
    expected: "Au refus : aucune écriture (ni moteur gsd-core, ni experimental.subagent_depth). À l'acceptation : npx -y @opengsd/gsd-core@^1 --opencode --global (ou --local) exécuté puis subagent_depth: 2 posé"
    why_human: "L'ordre « proposition, question, application » est une consigne de prompt (native/commands/vf-init.md) suivie par un modèle : aucun test ne l'exerce. La présence des étapes, de l'outil question et de ensure-deps.sh en dry-run est vérifiée, pas le respect du refus à l'exécution (mesure OCED-30, Phase 93)"
human_verification:
  - test: "/vf-init sous OpenCode : refus puis acceptation (voir behavior_unverified_items)"
    expected: "Aucune installation au refus ; installation et profondeur 2 après accord"
    why_human: "Invariant d'ordre porté par un prompt, non exerçable sans OpenCode réel et un modèle"
  - test: "Premier run du job CI opencode-edition sur la PR (Phase 93)"
    expected: "Les 8 étapes vertes sur un runner Linux Node 24, durée sous timeout-minutes 30"
    why_human: "Branche non poussée : le vert sur runner réel n'est pas observable ici. Durée mesurée en local 13,4 min sous load 23-39 (92-09-SUMMARY), non rejouée en entier ici"
  - test: "Rejeu complet de plugin/dev-orchestrator/scripts/tests/test-dev-orchestrator.sh sur machine non chargée"
    expected: "Résultat identique à la base de19669b (mêmes KO pré-existants que contre-épreuve sur 03649163 : T20, T28-C, T28-F, T31-B, T38(b), selon 92-01-SUMMARY)"
    why_human: "La suite dépasse 145 s ici (load average 56) ; seule la tranche T1 à T2u (32 vérifications dont tous les T2* qui exercent ensure-deps.sh) a été rejouée, sans échec"
---

# Phase 92 : Installation, providers et profils de modèles. Rapport de vérification

**Objectif de la phase** : un utilisateur installe VibeFlow sur OpenCode V2 en une commande, pose gsd-core au premier `/vf-init`, choisit un profil de modèles (`venice` par défaut, `openrouter`, `direct`), change le modèle d'un rôle en une ligne et vérifie lui-même qu'un modèle tient la boucle agentique, sans qu'aucune clé API ne transite par le dépôt.
**HEAD vérifié** : `feb7f064` (`feat/opencode-edition`), arbre propre pour `plugin/` (seul `.planning/missions/…dag.json` est modifié, hors périmètre).
**Statut** : `human_needed`. Aucun gap bloquant : tout ce qui est vérifiable dans le code tient. Restent un invariant de prompt non exercé et des constats qui exigent un runner réel ou une machine non chargée.
**Re-vérification** : non (vérification initiale).

Contexte de mesure : machine très chargée (load average 51 à 57), chaque commande bornée à moins de 150 s, aucune clé, aucun OpenCode réel (bouchons `fake-opencode.mjs` et faux `opencode` dans un `PATH` jetable, `HOME` isolé).

## Critères de succès de la ROADMAP (contrat)

| # | Critère | Statut | Preuve |
|---|---------|--------|--------|
| 1 | `install.sh` installe V2 après confirmation puis `plugin add` ; 2e exécution sans effet ; retrait documenté ; bouchons en CI | ✓ VERIFIED | Sonde propre : sans OpenCode, `--dry-run --yes` affiche `curl … -o <fichier>`, « taille et sha256 », `bash <fichier>`, puis `opencode plugin add 'github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode'` ; sans tty ni `--yes` rc 3 ; `--ref 'x;touch …'` rc 64. Avec un faux `opencode` 2.4.4 et la spécification déjà dans `opencode.json` : « déjà installé », seul appel `--version`. `--uninstall` : seul appel `plugin remove '<chaîne exacte>'`, `other-plugin` intact, retrait du moteur affiché sans exécution. `test-install-sh.sh` 42 ok / 0 ko. |
| 2 | `/vf-init` propose `--opencode` et ne pose qu'après confirmation ; sous Claude `--claude` et suites inchangées | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | Parties exécutables vérifiées : `ensure-deps.sh` sous `opencode` en dry-run émet `npx -y @opengsd/gsd-core@^1 --opencode --local`, déclare legacy / Superpowers / patch MCP inapplicables ; sous `''`, `claude`, `codex`, `kimi-code`, sortie, stderr et code **identiques octet pour octet** à la base `de19669b` (comparaison faite ici sur un `git archive` des deux états). `test-dev-orchestrator.sh` : diff vide contre la base ; tranche T1 à T2u 32 ✓. Non exercé : le respect du refus par le modèle (prompt). Voir Vérification humaine. |
| 3 | `/vf-models` écrit le profil sans toucher d'autre clé ; une ligne par rôle ; aucun non censuré pour un juge | ✓ VERIFIED | Essai noir sur un `.jsonc` à commentaires `//`, `/* */` et virgules finales : `--dry-run` n'écrit rien (cmp), l'écriture n'ajoute que `agents.<id>.model` des ids connus et `agents.title.model`, l'entrée V1 `agent.vf-coder` voisine est intacte, 2e exécution idempotente (cmp), `--undo` rétablit les valeurs (6 chemins), 17 ids inconnus listés « NON ÉCRIT » sans création de fantôme. Profils lus par script : 0 id exclu ou retiré, 0 id de juge non censuré, `uncensored` seulement sur l'orchestrateur `venice`, option non censurée dans aucun rôle, `env` ⊂ cinq variables ; contenu = table P92-D-09. `profiles.test.mjs` 14/14, `jsonc.test.mjs` 20/20. |
| 4 | Un motif de clé fait rougir le gate ; sans clé la sonde nomme la clé manquante, jamais un vert | ✓ VERIFIED | 8 mutations rouges rejouées ici (OpenRouter, DeepSeek, Moonshot, Zhipu, Venice, `apiKey`, `Authorization: Bearer`, `*_API_KEY=`) toutes rc 1 `fichier:ligne:fournisseur`, valeur jamais imprimée ; `{env:VENICE_API_KEY}` et `{env:OPENROUTER_API_KEY}` rc 0 ; `{env:AUTRE}` et `{file:…}` rc 1 ; univers vide rc 2 ; usage rc 64 ; gate sur `plugin/opencode/` réel : 0 constat / 414 fichiers. Sonde sans clé (bouchon) : « NON MESURÉ — variable VENICE_API_KEY absente », témoin `opencode/deepseek-v4.1-flash-free` « ne vaut pas pour venice/… », rc 3. Cas `G-clean`, `G-dirty`, `G-plugin` (VF-GARDE : non concluant) passent. |
| 5 | Doc FR et EN, OpenCode V2 en tête, clés par `/connect` ou `{env:…}` ; job CI de l'édition vert sur la PR | ✓ VERIFIED (doc, job) ; vert sur PR différé | Section 1 = OpenCode V2 avant toute commande de plugin ; 48 fences de code identiques et dans le même ordre ; 17 marqueurs `<!-- limite: … -->` identiques ; cinq `{env:…}`, `/connect`, `semver:^2`, `plugin remove`, `--uninstall`, Ollama présents dans les deux ; R11, R19, R20, P92-H-03 écrits comme non mesurés. Job `opencode-edition` présent (voir plan 09). Le vert sur la PR relève de la Phase 93 (branche non poussée). |

## Must-haves des 9 plans

### 92-01 (OCED-22, scripts paramétrés)
| Must-have | Statut | Preuve |
|-----------|--------|--------|
| Défaut / `claude` : `--claude`, sortie identique octet pour octet, suites inchangées | ✓ | Comparaison base/HEAD (stdout, stderr, rc) sur `ensure-deps.sh` dry-run et `gsd-run.sh` pour `VF_RUNTIME` ∈ {vide, claude, codex, kimi-code} : identique. `git diff de19669b HEAD` sur `test-dev-orchestrator.sh` et `test-gsd-run.sh` : 0 ligne. `test-gsd-run.sh` 30/0. |
| `opencode` : `--opencode`, scope inchangé, inapplicables dits | ✓ | Sortie rejouée : `--opencode --local`, trois lignes « inapplicable sous opencode ». `test-ensure-deps-runtime.sh` 44/0. |
| codex / kimi-code = défaut ; autre valeur → 64 sans npx | ✓ | `VF_RUNTIME=bogus` : message nommant la variable, rc 64. |
| `gsd-run.sh` : aucun candidat OpenCode hors `VF_RUNTIME=opencode`, message 64 inchangé à l'octet | ✓ | Scénario « seul `./.opencode/gsd-core` présent » : rc 64 sous `''`, claude, codex, kimi-code, stderr identique à la base ; sous `opencode` le candidat résout. `test-gsd-run-opencode.sh` 59/0. |
| dev-orchestrator v2.32.0 non publiée, racine inchangée | ✓ | `VERSION`, `module.json`, CHANGELOG à v2.32.0 ; `VERSION` racine `v2.76.0` inchangée ; `check-version-sync.sh` ✓ ; aucun tag contenant HEAD. |
| `dist/scripts/` régénéré, dérive verte | ✓ | `cmp` source/dist identique pour les deux scripts ; `check:drift` rc 0. |

### 92-02 (OCED-23, profils)
| Must-have | Statut | Preuve |
|-----------|--------|--------|
| Trois profils en donnée pure, contenu P92-D-09 | ✓ | Script de contrôle : modèles, replis et titres égaux à la table ; aucun code ni clé. |
| Orchestrateur `venice` = `venice/glm-5-3-flash-uncensored`, repli `venice/z-ai-glm-5-3` ; aucun juge non censuré | ✓ | Lu dans `venice.json` ; 0 juge fautif sur les trois profils. |
| Aucun id exclu ou retiré (id exact) | ✓ | 0 occurrence sur 5 ids ; `deepseek-v4-1-flash-1017` conservé. |
| Agents des rôles ∈ `dist/agents` ∪ `gsd-*` ; `env` admis ; option hors rôles | ✓ | 0 agent non `gsd-*` absent de `dist/agents` ; `profiles.test.mjs` 14/14. |
| `check-profile-ids.sh` : rc 3 sans OpenCode, nomme l'id absent | ✓ | `test-check-profile-ids.sh` 14/0 (mutant « id inventé » nommé ABSENT rc 1, binaire introuvable rc 3). |

### 92-03 (OCED-25, gate anti-clé)
| Must-have | Statut | Preuve |
|-----------|--------|--------|
| Mutation rouge par fournisseur et par motif générique | ✓ | 8 mutations rejouées indépendamment (voir critère 4) ; suite 46/0. |
| Cinq références admises, `{env:AUTRE}` et `{file:…}` refusées | ✓ | Rejoué. |
| Valeur jamais imprimée | ✓ | `grep` de la valeur dans la sortie : 0. |
| Univers vide rc 2, usage rc 64 | ✓ | Rejoué. |
| Vert sur le réel, ne se balaie pas | ✓ | rc 0 sur 414 fichiers ; suite « AUTO : le gate et sa suite ne contiennent aucun motif complet » ✓ ; `git grep` indépendant des motifs complets sur tout l'arbre suivi : 0. |

### 92-04 (OCED-20, 21, `install.sh`)
| Must-have | Statut | Preuve |
|-----------|--------|--------|
| Installe V2 après confirmation, `plugin add` | ✓ | Sonde `--dry-run` (critère 1). |
| 2e exécution sans effet | ✓ | Faux `opencode` : aucune commande d'installation. |
| `--dry-run`, rc 3 sans tty ni `--yes`, V1 npm non touchée | ✓ | `--dry-run` n'exécute rien ; rc 3 rejoué ; cas V1 couvert par la suite (42/0). |
| Jamais de tube vers un interpréteur ; `--ref` validée | ✓ | Aucune ligne `| bash` / `| sh` dans `install.sh` ; `--ref 'x;touch /tmp/pwn'` rc 64. |
| `--uninstall` exact, autres plugins intacts, moteur affiché seulement | ✓ | Rejoué (appels : `--version`, `plugin remove '<chaîne>'`). |
| Bouchons en CI | ✓ | Suite à bouchons dans `PATH` jetable, `HOME` isolé. |

### 92-05 (OCED-24, `vf-config.mjs`)
| Must-have | Statut | Preuve |
|-----------|--------|--------|
| N'écrit que `agents.<id>.model` connus et `agents.title.model`, commentaires et virgules intacts | ✓ | Essai noir sur `.jsonc` (critère 3). |
| Id inconnu jamais écrit, source dite | ✓ | « agents connus : source=known-agents (6 ids) », 17 « NON ÉCRIT ». |
| Une ligne : `--set`, `--fallback` | ✓ | Tests M7, M8 dans `vf-config.test.mjs` (27 tests, suite non terminée ici sous charge, voir Avertissements) ; options présentes dans la doc. |
| Idempotent, réversible, atomique, dry-run, invalide → 2 | ✓ avec réserve | Idempotence et dry-run rejoués. `--undo` restaure les valeurs mais laisse un résidu d'espace (voir Avertissements, info). |
| `depth` : pose 2 si absent ou < 2 | ✓ | Rejoué : « ÉCRIT experimental.subagent_depth = 2 ». |
| `--with-providers` jamais par défaut, aucune clé, `auth.json` jamais touché, `show` | ✓ | `config-io.mjs` refuse `auth.json` (Usage) ; gate anti-clé rc 0 sur la config produite ; aucun `apiKey` écrit par l'outil. |

### 92-06 (OCED-26, `vf-model-probe`)
| Must-have | Statut | Preuve |
|-----------|--------|--------|
| ≥ 20 opérations sur ≥ 2 tours, vérifiées sur disque | ✓ | Test R1 (recettes) et OPS (opération absente du disque → passe sale) ; `vf-model-probe.test.mjs` 16/16. |
| Six compteurs, verdicts garder / basculer / instable avec commande exacte | ✓ | Cas `G-clean` (rc 0, `--session`), `G-dirty` (rc 1, repli et commande vf-config), `G-unstable` couverts ; 3 des 14 cas du CLI rejoués ici. |
| Sans clé : NON MESURÉ, variable nommée, témoin étiqueté, rc 3 | ✓ | Rejoué (critère 4). |
| Codes 0 / 1 / 3 / 64 | ✓ | Rejoués pour 3 et 64 ; 0 et 1 via `G-clean` et `G-dirty`. |
| Un test par compteur et par verdict, mutation « compteur ignoré » | ✓ | Fichiers `vf-model-probe.test.mjs` et `…-cli.test.mjs` présents ; 16/16. |

### 92-07 (OCED-22, 24, 26, commandes natives)
| Must-have | Statut | Preuve |
|-----------|--------|--------|
| `/vf-init` : version, dry-run, `question`, application, profondeur, `gsd-new-project` sur confirmation | ⚠️ présent, comportement non exercé | Texte relu : 7 étapes dans l'ordre voulu. Voir behavior_unverified_items. |
| Commandes natives par `${VF_OPENCODE_ROOT}` et jamais `VF_PLUGIN_ROOT` ; diff avant écriture ; jamais de vert pour NON MESURÉ | ✓ | `grep VF_PLUGIN_ROOT` dans `native/` et `dist/commands/` : 0 ; `VF_OPENCODE_ROOT` dans les trois ; `/vf-models` impose `--dry-run` d'abord. |
| Étape `native` dans `buildDist`, collision en erreur, arbre écrit = `BUILD.files` | ✓ | `generator/build.mjs` appelle `collectNative` avant manifeste ; `generator-native.test.mjs` 3/3 ; `native/**` = `dist/**` (cmp). |
| `build.test.mjs` : égalité exacte 16 commandes dont 3 natives, seule modif d'un test 90/91 | ✓ | `git show a5bdbf11` : 5 lignes, assertion `equal(…, 16)` + trois noms. Diff depuis le début de la Phase 92 : seuls `build.mjs` et `build.test.mjs` modifiés côté 90/91. |
| I-91-a constatée, `lib/` et `index.js` intacts | ✓ | `lib/shell-env.js` pose `VF_OPENCODE_ROOT`, `VF_PLUGIN_ROOT`, `VF_RUNTIME="opencode"` ; aucune modification de `lib/` ni `index.js` depuis `06c64b30^` ; `native-commands.test.mjs` 8/8. |
| Fichiers d'exécution livrés par le canal | ✓ | Aucun champ `files` dans `package.json`, aucun `.npmignore`. |

### 92-08 (OCED-27, doc FR et EN)
| Must-have | Statut | Preuve |
|-----------|--------|--------|
| Doc FR et EN, V2 en tête | ✓ | `docs/INSTALL.md` et `INSTALL.fr.md` ; renvoi dans `README.md` l. 8. |
| Canal, `semver:^2`, amorce, `/vf-init`, fournisseurs, clés, profils, sonde, désinstallation | ✓ | Comptes de présence identiques dans les deux fichiers. |
| Limites par marqueurs, liste dérivée | ✓ | 17 clés, identiques FR/EN, incluant les neuf de base et les dérivées (OC-D-20, OC-D-22 c, OC-D-24 a, P91-D-14, README). |
| Parité, gate anti-clé, aucun chemin machine | ✓ | Blocs identiques ; `test-install-docs.sh` 61/0 (mutants du comparateur tués) ; `check-machine-paths.sh` ✓. |
| Non mesuré écrit comme tel | ✓ | R19, R11, R20, P92-H-03 présents dans les deux. |

### 92-09 (OCED-28, CI, intégration)
| Must-have | Statut | Preuve |
|-----------|--------|--------|
| Job Linux Node 24, `timeout-minutes`, découverte non vide, `node --test --test-timeout=120000` sans `mut-*`, dérive, anti-clé, suites bash sans `test-plugin-v2.sh` | ✓ | `ci.yml` lu : `timeout-minutes: 30`, filtre `grep -v '/tests/plugin/mut-'`, TAP `tests>0` et `fail=0`, `check:drift`, gate anti-clé, exclusion de `test-plugin-v2.sh` et `test-opencode-node-suites.sh`. YAML analysé (ruby). Le diff de `ci.yml` ne contient que des ajouts (109 lignes, 0 suppression). |
| Durée mesurée avant `timeout-minutes` | ✓ (selon SUMMARY) | 13,4 min sous load 23-39, ×3 borné à 30 : documenté et cohérent. Non rejoué en entier ici. |
| Trailer `Gate-Touche:` | ✓ | Commit `ecc7933b` porte le trailer ; `check-gate-touche.sh` : 26/26 conformes, `DECLARE`. |
| Étapes rejouées en local | ✓ | `check:drift` rc 0, anti-clé rc 0, suites du module rejouées (install-sh 42/0, profile-ids 14/0, edition-integration 24/0, install-docs 61/0, no-api-key 46/0, ensure-deps-runtime 44/0, gsd-run-opencode 59/0). |
| Suite d'intégration | ✓ | `test-edition-integration.sh` 24/0. |
| Compteurs README = suites réelles, `check-version-sync` | ✓ | `check-version-sync.sh` : « README.md suites 203 », « README.fr.md suites 203 », ✓ v2.76.0. |

## Gate de dérive (sonde 6)
`npm --prefix plugin/opencode run --silent check:drift` : rc 0. Contre-épreuve : une ligne ajoutée à `dist/commands/vf-models.md` donne `DERIVE commands/vf-models.md` et rc 1 ; fichier restauré (`git checkout`, arbre propre). `check:dist` rc 0.

## Artefacts, liens, flux de données
Tous les artefacts déclarés existent, sont substantiels et câblés : `vf-config.mjs` importe `profiles.mjs`, `jsonc.mjs`, `config-io.mjs` ; la sonde importe `profiles.mjs` et cite `vf-config.mjs … --fallback` ; le générateur appelle `native.mjs` ; les commandes natives appellent `${VF_OPENCODE_ROOT}/tools/…` et `/dist/scripts/ensure-deps.sh` ; `shell-env.js` pose la variable. Niveau 4 : les valeurs écrites par `vf-config.mjs` viennent des fichiers `profiles/*.json` (données réelles) ; la sonde lit l'environnement et la sortie NDJSON d'un binaire réel ou bouchonné, aucune valeur figée. Aucun marqueur TBD, FIXME ou XXX dans les fichiers de production de la phase.

## Exigences
| Exigence | Statut | Remarque |
|----------|--------|----------|
| OCED-20 | ✓ SATISFAITE | Canal et formes `semver:^2` documentés, aucune publication npm. Geste réel : Phase 93. |
| OCED-21 | ✓ SATISFAITE | Idempotence, `--dry-run`, bouchons en CI. |
| OCED-22 | ✓ code ; ⚠️ confirmation de `/vf-init` non exercée | `--opencode` et `--claude` prouvés ; `subagent_depth` posé par `depth`. |
| OCED-23 | ✓ SATISFAITE | |
| OCED-24 | ✓ SATISFAITE | `small_model` remplacé par `agents.title.model` (P92-D-10bis, consigné au SUMMARY 92-05). |
| OCED-25 | ✓ SATISFAITE | |
| OCED-26 | ✓ SATISFAITE | Six compteurs repliés sur les cinq de §5.4 (P92-D-14). Passe réelle contre un modèle gratuit non rejouée ici. |
| OCED-27 | ✓ SATISFAITE | |
| OCED-28 | ✓ job défini et rejoué en local ; vert sur PR en Phase 93 | |
Aucune exigence orpheline : OCED-20 à 28 sont toutes réclamées par un plan.

## Avertissements et informations (non bloquants)
1. **Avertissement, `test-dev-orchestrator.sh` non rejoué en entier.** La suite dépasse la borne de 150 s sous load 56 ; arrêtée à 145 s après T2u (32 vérifications, 0 échec, dont tous les T2* qui exercent `ensure-deps.sh`). Le fichier est identique à la base (diff 0), et les sorties de `ensure-deps.sh` et `gsd-run.sh` sous le défaut sont identiques octet pour octet à la base : un échec nouveau est improbable. Les 6 KO « pré-existants » annoncés par 92-01-SUMMARY ne sont pas reproduits ici.
2. **Avertissement, suites node lourdes non terminées sous charge.** `vf-config.test.mjs` (27 tests) et `vf-model-probe-cli.test.mjs` (14 tests) ont dépassé 145 s ; leurs comportements ont été rejoués par sondes noires indépendantes et, pour la sonde, par sélection de 3 cas nommés (tous verts). `dist-redaction.test.mjs` a dépassé 60 s (non rejoué).
3. **Info, `--undo` et espaces.** Après `models` puis `--undo` sur un objet écrit sur une seule ligne (`{ "x": 1, }`), les valeurs sont restaurées et les clés ajoutées retirées, mais un saut de ligne inséré subsiste (`{ "x": 1,\n }`). L'égalité octet pour octet n'est testée et annoncée que pour le cas où toutes les clés existaient déjà (test M4) ; la doc dit « restaure les valeurs précédentes ». Aucune clé résiduelle, effet cosmétique.
4. **Info, entrée de SUMMARY périmée.** 92-09-SUMMARY signale que les shards existants ramassent `test-plugin-v2.sh` et donc les `mut-*`. Le commit `e50e97ef` (fix-91) a depuis supprimé l'exécution par défaut des `mut-*` (`VF_MUTATION=1` pour les inclure) : le constat n'est plus d'actualité, et le job de la Phase 92 exclut de toute façon la suite.
5. **Info, `VF_RUNTIME` invalide.** `ensure-deps.sh` et `gsd-run.sh` rendent désormais 64 pour une valeur hors `claude|opencode|codex|kimi-code`, alors que la base ignorait toute valeur inconnue. C'est documenté (P92-D-04bis) et couvre l'ensemble des valeurs existantes du dépôt ; seule une valeur fantaisiste posée à la main change de comportement.

## Vérification humaine requise
1. **`/vf-init` : refus puis acceptation sous OpenCode V2.** Test : lancer `/vf-init` dans un lab de test, refuser à la question de portée, vérifier qu'aucun fichier n'est écrit, puis relancer et accepter. Attendu : rien d'installé au refus ; gsd-core `--opencode` puis `subagent_depth: 2` après accord. Pourquoi humain : l'ordre est une consigne de prompt, aucune sonde sans OpenCode réel ne l'exerce (mesure prévue en Phase 93, OCED-30).
2. **Premier run du job CI sur la PR.** Attendu : 8 étapes vertes, durée sous 30 min. Pourquoi humain : la branche n'est pas poussée.
3. **Rejeu complet de `test-dev-orchestrator.sh` sur machine non chargée**, comparé à la base `de19669b`.

## Synthèse
Aucun gap. Les neuf plans tiennent dans le code committé : la garantie « zéro régression Claude » est prouvée par comparaison directe à la base, le gate anti-clé rougit sur chaque fournisseur sans jamais imprimer de valeur, les profils respectent les règles OCED-23, l'écrivain de configuration préserve commentaires et autres clés, la sonde refuse tout vert sans clé, la doc FR/EN est à parité, et le job CI est borné et exclut les campagnes `mut-*`. Statut `human_needed` uniquement à cause de l'invariant de prompt de `/vf-init` et des constats qui exigent un runner réel.

---

_Verified: 2026-12-04T17:55:00Z_
_Verifier: Claude (gsd-verifier)_
