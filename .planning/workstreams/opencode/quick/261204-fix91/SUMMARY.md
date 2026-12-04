# Quick 261204-fix91 — corrections ciblées de la revue et de l'audit sécurité de la Phase 91 (nœud fix-91, OC-D-24)

Enregistrement manuel : le skill `gsd-quick` n'a pas été lancé, il réécrit `STATE.md` (interdit par le digest de mission
opencode) ; le quick_id nomme ce dossier, il n'a pas été produit par le moteur. Base `e9f19677`. Un commit par propriété.

Le rouge « avant » est rejoué sur une copie du code de la base (`git archive`) surchargée par les nouveaux tests ; le vert
« après » sur le worktree. Aucun test existant affaibli : `guards-verdict` (« execute passe sans spawn ») encodait l'ancienne
politique et affirme désormais le refus par défaut ; la fixture d'`idle.test` prend la forme réelle des entrées de fond
(`sessionID`) ; les mutants (m) et M10 sont recalés sur le code courant ; les tests d'installation des crochets sont `await`.

| Propriété | Test (rouge avant → vert après) | Commit |
|---|---|---|
| Étape 0, harnais : délai par mutant, groupe de processus tué, nettoyage `finally`/sortie/signaux, tué-par-délai distinct, concurrence ≤ 2, enveloppeur copié | `helpers.test.mjs` : 6 variantes du harnais (sans groupe ni balayage, sans nettoyage, sans plafond, enveloppeur non copié, sans signaux, délai compté assertion) toutes rouges ; 9/9 verts | e4544234, 6de88a09 |
| Les `mut-*` hors du `test-plugin-v2.sh` par défaut (`VF_MUTATION=1`) | `enveloppeur.test.mjs` rouge sur la base, 9/9 | e50e97ef |
| (a)(b) liste blanche, normalisation, `patch` éclaté, `automation_create`, `execute`/MCP/`generate_image`, `VF_ALLOW_TOOLS`, `cwd` effectif, `program`, dossier de session | `tool-policy`, `tool-catalogue` (28 outils d'OpenCode 2.4.4, fixture datée), `pretool-policy` : module absent / 7 rouges sur 8 → 26 verts ; `mut-politique` 15/15 | d0038e06 |
| (c) mémoire confinée + plafond 20000 caractères | `memory.test` : sur la base, un tube nommé fait PENDRE la lecture ; 17/17 | f9a4a984 |
| (d) `driver-lock.sh` : `VF_SESSION_ID` validé, refus sans id valide sous OpenCode, Claude inchangé | `test-driver-lock-opencode.sh` O13/O14/O15 rouges sur le script de base → 79 PASS, mutants 9/9 ; `test-driver-lock.sh` 255/255, `test-guard-driver-lock.sh` 178/178, `-opencode` 18/18, `-phase`, `-phase-consumers` verts | bd224c17 |
| (e) index : relu à chaque écriture, dossier privé, lstat avant rename ; N3, N8 | `session-index.test` 6 rouges + `e2e` N8 rouge → verts ; mutants N3, S2-S7, N8 | 030a7566 |
| (f) plafonds, hooks `await`, `deps.paths` test seul, `idle` filtré par racine | `idle.test` (3 rouges), `plafonds.test` (module absent) → verts ; `mut-securite` 22/22 | b356d614 |
| README et CHANGELOG du module (U4 précisé, `patch`, `automation_create`, `VF_ALLOW_TOOLS`, limite `claude` depuis un shell OpenCode) | — (documentation) | 84758c4f |

Limites connues, non vertes : le catalogue des 28 outils est une fixture relevée par scan du binaire 2.4.4 (aucune sonde
d'exécution OpenCode : pas de commande de listing) ; le pouvoir réel de Code Mode reste non mesuré (R25) ; les suites
`test-guard-driver-lock-ws.sh`, `test-driver-lock-ws.sh` et `test-driver-lock-consumers-ws.sh` n'ont pas pu se terminer dans le
délai borné (charge machine 45) : aucun FAIL dans la partie jouée (483 et 41 PASS), à rejouer à charge normale.

Suivi à porter par le manager (non modifié ici : `STATE.md`, `ROADMAP.md`) : débloquer `rejuge-91`.
