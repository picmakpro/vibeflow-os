---
phase: VFDO-91-plugin-v2-pont-de-hooks-et-session-racine
plan: 07
status: complete
requirements: [OCED-11, OCED-12, OCED-13, OCED-14, OCED-15, OCED-16, OCED-17, OCED-18, OCED-19]
---

# 91-07 — composition du plugin V2, e2e, contrat sur le vrai dist/, enveloppeur CI, limites

Livré : `lib/plugin.js` câblé, suites `e2e` (12 tests), `contrat-dist` (6), `enveloppeur` (8), `mut-composition` (11 mutants),
`tests/test-plugin-v2.sh` (découvert par `ci-shard-suites.sh --all`, sans toucher `ci.yml`), helper `helpers/e2e-env.mjs`, section
« Plugin V2 — limites » du README du module (45 lignes ajoutées, 0 supprimée), compte de suites des README racine (195 → 196).

## Ordre de composition retenu

version (refus = rien posé) → table (illisible = `tableError`, tout outil refusé) → résolveur de racine → index (élagage 7 jours au
chargement ; échec = index dont `write` relance l'erreur, le pont refuse) → **`installPretool`** → `installShellEnv` →
`createSessionStart` + `installContext` → `installIdle` → **`installRegistrations`** dans un `try`. Les gardes et l'environnement des shells
sont posés avant tout transform (relevé par l'ordre d'enregistrement du faux `ctx`) ; un crochet indisponible est déclaré
(console + note globale), jamais silencieux.

## Rejeu final

| Commande | Résultat |
|---|---|
| `CI=true bash plugin/opencode/tests/test-plugin-v2.sh` | rc 0 — `Résultats : 295 tests, 295 pass, 0 fail, 0 skip` (rejoué après le correctif W-1/W-2 ; 291 avant) |
| `node plugin/opencode/bridge/build-hooks-bridge.mjs --check` | rc 0 |
| `check-opencode-drift.sh`, `check-opencode-dist.sh` | rc 0, rc 0 |
| `test-opencode-drift.sh`, `test-opencode-dist.sh` | rc 0, rc 0 |
| `test-driver-lock-opencode.sh`, `test-guard-driver-lock-opencode.sh` | rc 0, rc 0 |
| 7 suites légères existantes du verrou (`env -u VF_SESSION_ID -u OPENCODE_SESSION_ID -u VF_SESSIONS_DIR`) | rc 0 chacune |
| `check-version-sync.sh` | rc 0 (`README.md suites 196`, `README.fr.md suites 196`) |
| `check-machine-paths.sh` | rc 0 |
| `check-gate-touche.sh` | rc 0, 18/18 marqueurs conformes |
| `check-ajout-retrait.sh --strict` | rc 0, COUVERT |
| `check-instruction-budget.sh` | rc 0 ; BOOTSTRAP 2610 > plafond 2000 : constat étranger à la phase (aucun fichier du socle touché) |
| `.github/workflows/ci.yml`, `scripts/ci-shard-suites.sh` | inchangés depuis la base de branche |

**Déclaré** : `test-opencode-node-suites.sh` (Phase 90) rend KO sur un seul test, `rewrite.test.mjs` « linéarité : croissance 8x et densité »
(test de **temps**), sous une charge machine de ~57 (load average) quand toutes les suites de `tests/` tournent en parallèle ; rejoué seul
(`node --test plugin/opencode/tests/rewrite.test.mjs`, 3 fois) : 19 pass, 0 fail. Aucun fichier du générateur n'est touché par la phase.
`test-driver-lock-ws.sh` (lourde, mode complet, rejouée en fin de phase) : rc 0, `690 PASS · 0 FAIL`, `29/29 mutants tués` (non terminée dans la borne de 590 s en 91-02 sous la charge du poste ; terminée ici avec une borne de 2 400 s). `test-guard-driver-lock-ws.sh` en `GW_MODE=sans-mutants` : vert en 91-02 (541 PASS), garde non modifié ensuite.

## Traçabilité recochée

| Décision | Plan(s) | Preuve |
|---|---|---|
| P91-D-01 | 03, 07 | `register.test`, `mut-register`, `contrat-dist.test` |
| P91-D-02 | 01, 08, 07 | `imports.test`, `frontmatter.test`, `mut-primitives`, `contrat-dist.test` |
| P91-D-03 | 01, 07 | `plugin-skeleton.test`, `e2e.test` (2.3.9), `mut-composition` (b)(f) |
| P91-D-04 | 04, 05, 06, 07 | `croise-driver-lock.test`, `session-index.test`, `e2e.test` (élagage), `mut-composition` (e) |
| P91-D-05 | 02 | `test-driver-lock-opencode.sh`, `test-guard-driver-lock-opencode.sh` |
| P91-D-06 | 04, 08, 05, 06 | `shell-env.test`, `run-script.test`, `guards-verdict.test` |
| P91-D-07 | 03 | `bridge.test`, `mut-bridge` |
| P91-D-08 | 05 | `tool-map.test`, `guards-real.test` |
| P91-D-09 | 05, 08 | `guards-verdict.test`, `guards-refus.test`, `mut-pretool`, `mut-primitives` |
| P91-D-10 | 05 | `guards-verdict.test` (codemode), M10 |
| P91-D-11 | 06 | `context.test`, `session-start.test`, `mut-contexte` |
| P91-D-12 | 06 | `memory.test`, `mut-contexte` |
| P91-D-13 | 06, 07 | `idle.test`, `mut-contexte`, `e2e.test` (une relance) |
| P91-D-14 | 03, 07 | `bridge.test` (`unbridged`), section README |
| P91-D-15 | 01, 08, 07 | `helpers.test`, `enveloppeur.test` |
| P91-D-16 | 02 | `check-gate-touche.sh` 18/18 |
| P91-D-17 | 04, 08, 05, 06, 07 | `shell-env.test`, `run-script.test`, `guards-verdict.test`, `e2e.test`, README |
| OC-D-21 (amendement du manager) | 06, 07 | `context.test` (ligne `VF_OPENCODE_ROOT=<chemin absolu>`), mutants (u), `e2e.test` |

Exigences : OCED-11 (03, 07), OCED-12 (01, 07), OCED-13 (05, 07), OCED-14 (05, 08), OCED-15 (02, 04, 07), OCED-16 et OCED-17 (06, 07),
OCED-18 (06, 07), OCED-19 (01 à 08, enveloppe 07).

## Écarts aux libellés OCED-15, OCED-18 et ROADMAP SC3

| Libellé | Ce que dit le libellé | Ce qui est livré | Amendement demandé au manager |
|---|---|---|---|
| OCED-15 | version d'origine : `create.before` injecte `VF_SESSION_ID` ; les deux scripts de verrou le lisent | index de sessions + `VF_SESSIONS_DIR` (plus `VF_OPENCODE_ROOT`, `VF_PLUGIN_ROOT`, `VF_RUNTIME`) ; `driver-lock.sh` résout la racine ; `guard-driver-lock.sh` inchangé, racine par `payload.session_id` ; R13 tel que livré : les textes générés citent `OPENCODE_SESSION_ID` (OC-D-19) | **déjà amendé** dans `REQUIREMENTS.md` (version du plugin publié) — aucun geste restant |
| OCED-18 | `session.idle` en observation | `experimental.idle`, relance par message synthétique dans la même exécution, une fois par racine | **déjà amendé** dans `REQUIREMENTS.md` — aucun geste restant |
| ROADMAP Phase 91, critère 3 | une commande shell d'un enfant voit `VF_SESSION_ID` = racine | le shell voit `OPENCODE_SESSION_ID` + `VF_SESSIONS_DIR` ; `driver-lock.sh` résout la racine ; même driver et refus d'une autre racine prouvés (`e2e.test`, `croise-driver-lock.test`, suites bash 91-02) | **réaligné** (commit `48545543`) — aucun geste restant |

Limite résiduelle déclarée au README : seul `driver-lock.sh` lit l'index ; tout autre consommateur de `$OPENCODE_SESSION_ID` lit l'id de sa
propre session (pas de la racine). Aucun amendement n'est demandé à la Phase 90 sur R13.

## À porter par le manager

Phase 93 : R23 (U1 ordre config JSON ↔ transform sur `permissions`), R24 (U2 commande de transform lancée depuis le TUI), R25 (U4 Code Mode et
`execute.before`), re-mesure de R22 sur `experimental.idle` (U3). Hors périmètre v1 (OC-D-22 c) : skills de création de lab, R26.
Bump de version du module `conductor` et entrée de CHANGELOG : laissés au geste de release, hors périmètre de la mission.

## Correctif issu de la vérification (gsd-verifier, `91-VERIFICATION.md`)

W-1 : si `ctx.tool.hook` manquait ou levait, `setup` continuait sans garde PreToolUse (refus par défaut cédé à l'installation). Corrigé (`5c0ddd63`) :
`setup` lève alors `VF-GARDE [vf-bridge] gardes PreToolUse non posées, plugin non chargé` avant tout enregistrement ; mutant (j). W-2 : une
table valide sans entrée `pretool` autorisait tout ; traitée désormais comme illisible (tout outil refusé) ; mutant (k). Un gate ne se replie jamais
sur une vérification plus faible.

## Écarts d'exécution

Tests écrits avec le code (pas de phase rouge séparée tracée). Helpers de test ajoutés à `files_modified` : `e2e-env.mjs`. Test ajouté au plan :
« enregistrement qui lève : setup ne lève pas » (sans lui le mutant (c) survivrait, `installRegistrations` ne lève jamais seul).
