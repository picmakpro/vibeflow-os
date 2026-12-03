---
phase: VFDO-91-plugin-v2-pont-de-hooks-et-session-racine
plan: 02
status: complete
requirements: [OCED-15, OCED-19]
---

# 91-02 — lecteur d'identité `vf_session_id` du verrou de driver

Livré : `driver-lock.sh` lit l'identité de session par `vf_session_id` (P91-D-05), refuse `acquire`/`takeover` sous OpenCode non résolu
(`no-session-id`), deux suites neuves (`test-driver-lock-opencode.sh` : 52 assertions, 6 mutants tués ; `test-guard-driver-lock-opencode.sh` :
18 assertions, 2 mutants tués), `dist/scripts/driver-lock.sh` régénéré par le générateur, compteurs « N suites » des README racine (193 → 195).
`guard-driver-lock.sh`, les 9 suites existantes et les deux fixtures gelées sont inchangés depuis la base de branche (`de19669b`).

## Commits

- `5523998b` feat(opencode-91-02) : `driver-lock.sh` + suite du lecteur (deux trailers `Gate-Touche:`)
- `f1051388` test(opencode-91-02) : suite du garde (un trailer `Gate-Touche:`)
- `2c56a6ee` chore(opencode-91-02) : `dist/` régénéré
- `f736baed` docs(opencode-91-02) : compteurs de suites des README racine

## Tâche 0 — base

- Préconditions : suites existantes et fixtures gelées identiques à la base de branche, `dist/scripts/driver-lock.sh` égal à la source (`cmp -s`),
  `check-opencode-drift.sh` et `check-opencode-dist.sh` verts (exit 0).
- Base des 7 suites légères : toutes vertes. Un premier relevé a montré `test-driver-lock-consumers-ws` rouge pour une seule raison : borne de 80 s posée
  par erreur de l'exécutant (`TimeoutExpired`) ; rejoué sous la borne du plan, vert (88 s, 36 OK, 9/9 mutants tués).
- Gates du dépôt à la base : `check-version-sync` (rc 0, 193), `check-gate-touche` (rc 0, 15/15 marqueurs), `check-machine-paths`,
  `check-python-isolation`, `check-planning-consumers-registered` : rc 0.
- Canal de régénération retenu : `npm --prefix ~/vibeflow-os/.claude/worktrees/opencode-edition/plugin/opencode run generate`
  (= `node generator/cli.mjs generate`) : `agents=9 skills=17 commands=13 references=30 scripts=88 fichiers=236`.

## Lignes de `driver-lock.sh` qui lisent l'identité

- Avant : `${CLAUDE_CODE_SESSION_ID:-}` aux lignes 533 (`new_generation`), 1135 (`reclaim`), 1285 (`recover`) : 3 occurrences.
- Après : une seule, ligne 184, dans la branche (3) de `vf_session_id` (`/usr/bin/grep -c 'CLAUDE_CODE_SESSION_ID:-'` = 1). Les trois lectures
  historiques utilisent `$SESSION_ID_VALUE`, calculé une fois après l'analyse des arguments (avec `SESSION_ID_UNRESOLVED`). Le refus se place
  juste après `require_owner` dans `acquire` et `takeover`, avant toute sonde ou génération.

## Mutants et cas qui les tuent

Suite du verrou : M-DL-1 refus d'`acquire` neutralisé → O3 ; M-DL-2 repli sur `CLAUDE_CODE_SESSION_ID` dans la branche (2) (entrée d'index absente) → O3 ;
M-DL-3 validation du nom retirée → O8 ; M-DL-4 `VF_SESSION_ID` ne l'emporte plus sur `OPENCODE_SESSION_ID` (ordre (2) avant (1)) → O12 ;
M-DL-5 refus de `takeover` neutralisé → O4 ; M-DL-6 validation du contenu retirée → O9. Suite du garde : M-G-1 règle 3 toujours vraie → G2 ;
M-G-2 règle 3 acceptant un `sid` vide → G3 (copie du garde posée à côté d'une copie de `vf-portable.sh`). Chaque mutant : une occurrence exacte, `cmp -s`
prouve le changement, « non tué » ou « mutant nul » = FAIL, anti-vert-à-vide dans l'épilogue. Les deux suites passent aussi sous `/bin/bash` 3.2.57 et avec
`VF_SESSION_ID`, `OPENCODE_SESSION_ID`, `CLAUDE_CODE_SESSION_ID` posées dans l'environnement appelant (elles se désarment).

## Non-régression

- 7 suites légères rejouées après modification : toutes vertes (`test-driver-lock` 255, `-phase` 80, `-consumers-ws` 36, `-phase-consumers` 12,
  `test-guard-driver-lock` 178, `-phase` 26, `test-check-guard-health` 120).
- `test-guard-driver-lock-ws.sh` en `GW_MODE=sans-mutants` : vert (541 PASS, 0 FAIL, 7 min 06 s).
- **`test-driver-lock-ws.sh` : mode `full` non joué jusqu'au bout dans la borne.** Deux essais (570 s, puis 585 s avec `GW_MUT_PAR=10`) : `TimeoutExpired`
  pendant la section des 29 mutants ; la partie qui précède (cas WS-*, concurrence, A/B gelé, témoin non muté DL-M-témoin) est verte, 661 PASS et 0 FAIL au
  moment de la coupure. Contrôle complémentaire : les 29 ancres de mutants (`mutant <id> '<ancre>'`) de la suite matchent exactement une ligne dans
  `driver-lock.sh` d'avant et d'après (script `grep -c`, 29 sur 29) : aucun mutant ne peut devenir « nul » ni ambigu. Le job CI « Mutants du guard de verrou »
  (`GW_MODE=full`) et le shard lourd rejoueront la suite complète, la PR touchant `driver-lock.sh`. `GW_MODE=full` du garde non joué (garde inchangé).

## Gates du dépôt après les commits

`check-gate-touche.sh` rc 0, 18/18 marqueurs conformes, aucune ligne ne nomme `lock-opencode.sh` (n = 0) ; `check-version-sync.sh` rc 0 (« README.md suites 195 »,
« README.fr.md suites 195 ») ; `check-machine-paths.sh`, `check-python-isolation.sh`, `check-planning-consumers-registered.sh` rc 0 ; `DIST-COHERENT`
(`cmp -s` source ↔ dist, `check-opencode-drift.sh` et `check-opencode-dist.sh` rc 0, `dist/` propre).

## Écarts et décisions pour le manager

- Mutant M-DL-4 : réalisé comme « la branche (1) cède dès que `OPENCODE_SESSION_ID` est posé » plutôt que comme un déplacement de bloc (même effet observable,
  texte de remplacement d'une ligne, unique).
- Hint de refus écrit en ASCII, sans accent ni guillemet : `vf_dl_refuse` imprime le hint tel quel dans un JSON (même régime que les hints existants).
- `driver-lock.sh` : le refus `no-session-id` d'`acquire`/`takeover` n'ajoute pas `SCOPE_JSON` (il passe par `vf_dl_refuse`, comme le plan le dit), contrairement
  au refus de `reclaim`.
- **Note pour le manager** : bump de version du module `conductor` et entrée de CHANGELOG laissés au geste de release, hors périmètre de cette mission.
- Point à décision : rejeu complet de `test-driver-lock-ws.sh` en `full` à confirmer par la CI (durée > 590 s sur ce poste).
