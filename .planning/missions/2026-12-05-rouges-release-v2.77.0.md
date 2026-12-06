# Mission — solder les rouges de la preuve locale de release/v2.77.0 (2026-12-05 → 2026-12-06)

Manager : vf-dev-manager, mandaté par la session principale (« laisse finir puis passe la main à un manager », 2026-12-05).
Base : `34c7a21f9` (bump v2.77.0). Tête livrée : voir le dernier commit de la branche (fusions `--no-ff` de branches `fix/v2770-*`).
Aucun bump de version : v2.77.0 reste la version. Aucun merge vers `main`, aucun tag, aucune release.

## Plan de bataille (DAG)
L1 (PR5.1), L2 (index GSD), L3 (questions), L6 (portabilité macOS) en parallèle ; L4 (X3) et L5 (RG13.13) ensuite
(dépendance de charge, pas de fichiers) ; fusion → revue `vf-reviewer` du diff fusionné → nœud docs unique → rejeu calme.
Nœuds ajoutés en cours : L1b–L1f (PR2.6b, rouge révélé par le rejeu calme), puis rejeu final.

## Verdicts par point

| Point | Verdict | Correctif |
|---|---|---|
| 1 PR5.1 panneau Retour | défaut de sonde : la barre se pose 200-500 ms après la porte ; relevé d'arrivée trop tôt. Suspect 5dfa731e9 non confirmé (parent 1/25, 5dfa731e9 2/25 sous charge) | `53fc4ce82` (attente de la barre, témoin PR5.0 = 1,1,1,1) |
| 2 T28-F / T28-C | index versionné périmé face à gsd-core 1.24.0 (`review:pre`) | `b252855e9` (index de capabilities et index des skills régénérés, 13/41/47/29/27) |
| 3 test-cockpit-questions | défaut de sonde : `--version` asynchrone tracé après l'effacement | `8006c5fc9`, `8b13a45b0` (attente bornée qui échoue en nommant sa cause) |
| 4 X3 activité sans git | défaut de sonde : translation de caméra (coin +16 px avec git), pas une course ; rouge déjà avant 5b8e020e1 | `f7acde129` (mise en page sans caméra, mutant X5) |
| 5 RG13.13 régie | défaut de sonde : lectures git de démarrage (~24) qui débordent dans la fenêtre ; pas FSEvents | `679cf8102`, `9a109722e` (repos des journaux, RG13.13a, mutant ROUTE-GIT-PAR-REQUETE) |
| 6 R3.18 / AM7.6 | portabilité macOS (`/var` → `/private/var` ; `MAC="…"` non neutralisé) | `ed72fa74f`, `248749a59` (WORK jamais dérivé du cwd) |
| 7 mutants de focus lancer-bandeau | limite de poste (Chrome local), non corrigé | BACKLOG |
| 8 mineurs (a) parcours `discover()`, (b) premier-rendu | consignés | BACKLOG (`91e8e58dc`) |
| PR2.6b (révélé) | défaut produit : seuil d'horloge de 300 ms entre l'Échap et l'observateur `no-panel` ; signature `[[true,2],false,0]` reproduite par blocage du fil (8/8) | `05e1901b8` (marqueur booléen), témoin permanent PR2.6e `db3d9db0a` ; durcissement de sonde `77f2a45cf`, `9ce9d1fef` |

PR2.6b : décision déléguée (Samuel délègue les arbitrages de détail depuis le 2026-11-08), option recommandée,
prise en session principale le 2026-12-05.

## Revues
`vf-reviewer` sur le diff fusionné (L1-L3, L5, L6), puis sur les deltas L4, PR2.6 et le correctif produit : passed, aucun majeur.
Mineurs corrigés : bornes qui échouent en nommant leur cause (L3, L5), WORK (L6), focus revérifié au geste (PR2.6),
témoin permanent du correctif produit (PR2.6e). Mineurs consignés au BACKLOG : arrondi et étroitesse du mutant X3,
translation d'ensemble non attribuée, motif `mktemp` des suites sœurs, `a51-rejeu.mjs`, `ident()`.
Portée exacte : les correctifs de mineurs `8b13a45b0`, `9a109722e`, `248749a59`, `9ce9d1fef` et le témoin `db3d9db0a`
ont été prouvés par mutant et rejeu, sans nouvelle passe de revue.

## Rejeu calme (poste macOS, charge 3-6)
- Passe 1 (`d214931e7`) : job `gates` complet vert (étapes 21 et 24 rouges attendues : push vers main simulé, tag absent) ;
  mod vf-signal vert 2/2 (20-21 s) ; suites touchées vertes sauf PR2.6b 1/15 → nœuds L1b-L1f.
- Passe finale (tête du correctif produit + témoin, lancées depuis la racine comme `tests-shard`) :
  `test-cockpit-panneau-retour.sh` 15/15 (45 PASS) ; regie 363, fiche, palette 28, tracabilite-page 58,
  tracabilite-panneaux 60, onglets 36, equipe 211, equipe-etats, lancer-suivi 57, who 156 : tous rc=0 ;
  job `gates` complet vert (mêmes deux rouges attendus).
- `test-dev-orchestrator.sh` avec le moteur 1.24.0 : 490 OK / 0 KO (T28-C, T28-F OK).
- Passe 4 (`daf1690ad`), non-régression du correctif produit : les 28 autres suites cockpit qui exercent Échap
  (directement ou par leur sonde) : 28/28 rc=0, 2025 assertions, 0 échec ; job `gates` 01-20 et 23 rc=0,
  21 (push simulé) rc=0 rattaché à la PR #226, 24 rc=1 attendu (tag absent).

## Limites
- Preuve locale (macOS, bash 3.2) ; la CI Linux reste à faire avant le merge (4 checks requis).
- Rouge d'origine PR2.6b jamais reproduit au naturel ; cause établie par injection de la signature exacte.
  La preuve du correctif est PR2.6e (rouge sur l'ancien seuil) ; le 15/15 n'est qu'une non-régression
  (à 1/15 de base, 15 verts arrivent par hasard environ une fois sur trois).
- La copie des modules posée au scope compte pour la recette est en retard sur la branche (fichier cockpit livré modifié).
- Snapshot de budget de mission non posé (dépôt partitionné, mission hors compartiment).

## Preuves E6
```json
{"preuves":[
{"verdict":"gate:version-sync","commande":"bash scripts/check-version-sync.sh","exit_code":0,"sha":"993072822"},
{"verdict":"gate:machine-paths","commande":"bash scripts/check-machine-paths.sh","exit_code":0,"sha":"993072822"},
{"verdict":"suite:panneau-retour x15","commande":"GW_MODE=sans-mutants bash plugin/cockpit/scripts/tests/test-cockpit-panneau-retour.sh </dev/null","exit_code":0,"sha":"993072822"},
{"verdict":"suite:dev-orchestrator (gsd-core 1.24.0)","commande":"VF_GSD_CORE_LIB=<prefix>/node_modules/@opengsd/gsd-core/gsd-core/bin/lib bash plugin/dev-orchestrator/scripts/tests/test-dev-orchestrator.sh","exit_code":0,"sha":"d214931e7"},
{"verdict":"suites:28 suites cockpit Echap","commande":"GW_MODE=sans-mutants bash plugin/cockpit/scripts/tests/test-cockpit-<nom>.sh </dev/null","exit_code":0,"sha":"daf1690ad"},
{"verdict":"ci-pr","commande":"à venir","exit_code":null,"sha":null}
]}
```
