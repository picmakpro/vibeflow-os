# Quick 261204-fix-juge — mineurs du juge final (Phase 92 + correctifs de recette)

Correction ciblée (vf-coder, mission vf-dev-manager-oc-20261203), base `d615a7e4`. Rédigé par le manager depuis le
rapport typé du worker (l'écriture du fichier lui a été refusée par le harnais).

| # | Propriété | Test | Rouge avant | Vert après | Commit |
|---|---|---|---|---|---|
| 1 | `VF_RUNTIME` inconnue : avertissement stderr puis défaut Claude, plus de rc 64 (`gsd-run.sh`, `ensure-deps.sh`, dist régénéré) | o10 (`test-gsd-run-opencode.sh`), E8 (`test-ensure-deps-runtime.sh`) | o10 `[64:0]` au lieu de `[0:1]` ; E8 rc 64 | 72 ok / 63 ok / `test-gsd-run.sh` 30 ok ; REFERENCE `de19669b` identique à l'octet | `83760ed5` |
| 2 | `check-no-api-key` : `api-key`, `x-api-key`, DeepSeek hexadécimal majuscule | 4 cas, échantillons assemblés à l'exécution | 4 cas rc 0 | 55 ok ; dépôt 0 constat / 418 fichiers | `f693454a` |
| 3 | `install.sh --uninstall` : chaîne ancrée seulement (ni fork, ni commentaire JSONC) | X4 (`test-install-sh.sh`) | 3 retraits en trop | 43 ok | `e6a34b8b` |
| 4 | `atomicWrite` : nom temporaire aléatoire, `wx`, nettoyage sur échec | T1 (`vf-config.test.mjs`) | cible d'un lien planté écrasée | 30 pass | `34ca0e13` |
| 5 | `/vf-model-probe` : arguments quotés un par un, plus de `$ARGUMENTS` nu | F-ARGS (`native-commands.test.mjs`) | 1 ligne fautive | 12 pass | `b82afbfb` |
| 6 | Sonde : environnement réduit (PATH, locale, HOME/XDG jetables, seule la clé du fournisseur sondé), `external_directory` refusé | PE, PX, E | 3 échecs | 36 pass | `d33e5dd3`, `5c4c9f3a` |
| 7 | Tests de la sonde sans dossier `vfv-cli-*` résiduel | nettoyage sur exception + `after()` | fuite reproduite (1 dossier) | 0 dossier | `d33e5dd3` |

Gates : `check-opencode-drift`, `check-opencode-dist`, `check-no-api-key`, `check-version-sync`, `check-machine-paths`,
`check-gate-touche`, `check-ajout-retrait --strict` à 0. `pgrep -f 'vf-mu[t]-|vf[v]-'` = 0. Non rejoué : partie mutation de
`test-check-no-api-key.sh`. Note : avec une clé stockée par `opencode auth`, `XDG_DATA_HOME` reste le dossier réel (sinon
la clé est introuvable).
