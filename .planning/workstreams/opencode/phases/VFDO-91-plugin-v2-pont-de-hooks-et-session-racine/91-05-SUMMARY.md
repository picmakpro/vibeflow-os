---
phase: VFDO-91-plugin-v2-pont-de-hooks-et-session-racine
plan: 05
status: complete
requirements: [OCED-13, OCED-14, OCED-19]
---

# 91-05 — pont des gardes PreToolUse, refus par défaut

Livré : `lib/tool-map.js`, `lib/guards.js`, `lib/pretool.js`, helpers de test `helpers/pretool-env.mjs` et `helpers/fake-table.mjs`
(ajoutés au plan), sept suites (54 tests verts avec `imports`, **0 skip**, 0 annulé). `python3` présent sur ce poste : les 5 gardes réelles
(copies de `dist/scripts`) sont jouées dans les deux sens (10 tests nommés par garde et sens) ; table de pont `--check` verte ; `check-machine-paths.sh` vert.

## Décisions

- `systemMessage` d'une garde qui autorise est relayé en note de session de la racine : `[vf-hook <script>] <message>` (fidélité à Claude, qui l'affiche).
- Champs optionnels : `read` transmet `offset`/`limit`, `edit` transmet `replaceAll` → `replace_all` s'ils sont présents (noms non mesurés, M9 n'a vu que `path`).
- Un `spawn-error` autre qu'`ENOENT` donne un refus `internal` ; la table illisible (`tableError`) refuse **tout** outil, `glob` compris, avant toute résolution.
- L'écriture de l'index a lieu avant le routage : un outil non gardé écrit aussi l'entrée de sa session.
- Limites U4 (pouvoir réel de Code Mode) et U5 (chemin relatif et cwd d'agent déplacé) en commentaire d'en-tête de `pretool.js`, à déclarer au README (91-07), jamais testées en vert.

## Les dix mutants

M1 délai → passe, M2 ENOENT → passe, M3 contrôle d'existence retiré, M4 sortie illisible → passe, M5 `catch` avale l'erreur interne
(`guards-refus.test`) ; M6 `ask` → passe, M7 code 2 → passe, M8 code 17 → passe, M9 la séquence continue après un refus, M10 exemption
`codemode` (`guards-verdict.test`). Tous tués.

## Écarts

Tests écrits avec le code (pas de phase rouge séparée). Deux helpers de test ajoutés à `files_modified`.
