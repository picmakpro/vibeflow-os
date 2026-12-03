---
phase: VFDO-91-plugin-v2-pont-de-hooks-et-session-racine
plan: 04
status: complete
requirements: [OCED-15, OCED-19]
---

# 91-04 — session racine publiée par index et environnement du shell

Livré : `lib/session-root.js`, `lib/session-index.js`, `lib/shell-env.js` et cinq suites (33 tests verts avec `imports`, 0 annulé,
0 ignoré). Preuve croisée : un petit-enfant `C2` (→ `C1` → `R`) indexé par le JS est lu par le **vrai** `driver-lock.sh` lancé
avec `OPENCODE_SESSION_ID=C2` et l'environnement du crochet : `session_ids = ["R"]` ; session non indexée avec
`CLAUDE_CODE_SESSION_ID` posé : refus `no-session-id`.

## Décisions

- **Échec de résolution non mis en cache** (retenté) ; un objet sans `parentID` (ou vide) est une racine, sens sûr : un enfant mal
  remonté devient sa propre racine et le garde le refuse, jamais l'inverse. Borne de profondeur 8 (8 sauts acceptés, 9 refusés).
- **Dossier d'index** : `git -C <projet> rev-parse --git-common-dir` résolu puis canonicalisé, `+ vf-opencode/sessions` ; un worktree lié
  du même dépôt donne **le même** dossier (test sur un dépôt `mkdtemp` et un worktree lié réels) ; hors git : `<projet>/.opencode/vf-sessions`.
  Mode `0o700` constaté.
- `write` ne réécrit pas une entrée déjà écrite avec la même racine **si le fichier existe encore** (un élagage externe provoque une réécriture).
- Le crochet shell ne pose jamais `VF_SESSION_ID` (P91-D-06) ; le test d'un vrai shell constate `$VF_OPENCODE_ROOT/dist/scripts/driver-lock.sh`.

## Mutants et test qui tue chacun

(a) racine non remontée : croisé · (b) cache désactivé et (c) borne de profondeur retirée : `session-root` · (d) regex relâchée,
(e) `rename` remplacé par écriture directe, (f) seuil d'élagage inversé : `session-index` · (g) `VF_SESSION_ID` au lieu de
`VF_SESSIONS_DIR` (shell-env et croisé), (h) `VF_RUNTIME` retiré, (i) `VF_PLUGIN_ROOT` ≠ `VF_OPENCODE_ROOT` : `shell-env`.
Écart : le mutant (c) ne tue que le test de profondeur (le garde de cycle seul retiré reste rattrapé par la borne ; retirer les deux
rendrait la boucle asynchrone non interruptible par le délai de `node:test`, donc non retenu).

## Écarts

Tests écrits avec le code (pas de phase rouge séparée). Écart déclaré au libellé d'OCED-15 et au critère 3 de la ROADMAP : le shell ne voit
pas `VF_SESSION_ID` mais `OPENCODE_SESSION_ID` + `VF_SESSIONS_DIR` ; `driver-lock.sh` résout la racine (OCED-15 déjà amendé, critère 3 réaligné).
