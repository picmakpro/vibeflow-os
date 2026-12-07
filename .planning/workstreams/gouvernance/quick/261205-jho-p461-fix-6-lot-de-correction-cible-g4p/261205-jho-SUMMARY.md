---
phase: quick-261205-jho
plan: 01
quick_id: 261205-jho
workstream: gouvernance
status: complete
branch: gouvernance/p461-fix6
base: 1fa004e3e728c9a7971f19a376923c26c9bb0324
commits:
  - 06c6b5a5
  - 9f8605ba
  - c9dee0ca
  - 19e8a25f
  - a2df0b84
  - f1ac5825
  - 90f98a06
---

# Quick 261205-jho — fix-6, lot de correction ciblé de la 46.1 (audit de jointure des plans 06 à 10)

Décisions du manager P461-MGR-D-05, qui appliquent P461-D-02, P461-D-03 et P461-D-04a sans en créer. Exécution séquentielle, un seul agent, worktree
`.claude/worktrees/p461-fix6`, base `1fa004e3` vérifiée (`git rev-parse` et `merge-base --is-ancestor`). Plan 05 suspendu, G4 et G4′ en `observe`. STATE.md, ROADMAP.md,
`46.1-CONTROLES.sh` et son `.sha256` non touchés. Aucun push, aucun tag.

## Commits, rouge avant, mutants

| # | Constat | SHA | Rouge sur `1fa004e3` | Mutants tués (traces dans le message de commit et le rapport de retour) |
|---|---|---|---|---|
| 1 | H1 T-461-06-2 | 06c6b5a5 | R-G4P-15 : `deny G4P attendu — obtenu silence` aux deux événements (mesure d'origine : 5 dossiers x 1000 liens durs, code 0, stdout vide, 8,81 s) | MUT-G4P-ENTREES |
| 2 | H2 T-461-07-1 | 9f8605ba | R-G4P-16 : repli « hook central indisponible » au lieu du jugement, aucune ligne d'indétermination | MUT-G4P-ADHESION-PAR-LAB, -INDETERMINE-SANS-LAB, -INDETERMINE-TRACE, -INDETERMINE-LAB |
| 3 | verrou | c9dee0ca | R-G4P-17 : refus de repli au hand-back, silence à l'arrêt, 0 ligne `erreur-etat-g4p` | MUT-G4P-ETAT-VERROU-BLOQUANT, MUT-G4P-ETAT-DELAI (MUT-G4P-ETAT-VERROU, tué par la structure) |
| 4 | `sans_chemin` | 19e8a25f | R-G4P-18 : silence, aucune ligne | MUT-G4P-SANS-CHEMIN, MUT-G4P-EVENEMENTS |
| 5 | listes du rejeu | a2df0b84 | — (liste, couverte par R-REJEU-G6G5 : deux lignes `doit-refuser` de plus) | — |
| 6 | MUT-EXT-8 | f1ac5825 | `occurrences=0` mesuré sur la commande de `hooks.json` | MUT-EXT-8 TUÉ au cas E24b (suite registered), les autres EXT-* gardent `occurrences=1` |
| 7 | limites | 90f98a06 | — | R-REFERENCE et MUT-REFERENCE-LIMITES (chaque limite retirée seule est nommée) |

## Choix et mesures

- `BORNE_ENTREES_G4P = 512` : mesuré à la charge 20, ~1,7 ms par entrée candidate (lue deux fois) ; 1024 avait coûté 4,6 s (échéance 8 s), 512 ~2 s. Borne d'entrées, jamais de temps.
- `DELAI_VERROU_ETAT_G4P_S = 1,5`, pas de 50 ms.
- `labs_g4p` garde ses trois valeurs de retour (l'oracle de test-planning-prefilter les destructure) ; la liste des labs indéterminés passe par un troisième paramètre optionnel.
- Aucune énumération ni lecture neuve : recensements READDIR et LECTURE de test-planning-gates inchangés. `candidat_definition` et les fonctions de rôle ne sont pas touchées (`invariants` : `ecarts=0`).

## Non-régression (outil `46.1-CONTROLES.sh suite … --duree-max=base`, une suite à la fois)

| Suite | Résultat | Durée (base) |
|---|---|---|
| test-g4p-sortie-brute.sh | 62 OK · 0 KO, `exiges=8/8`, rc 0 | 781 s (276) |
| test-planning-gates.sh | 501 OK · 0 KO, `exiges=5/5`, rc 0 | 2803 s (1569) |
| test-rejeu-gates.sh | 105 OK · 0 KO, `exiges=2/2` ; `SUITE-ECART duree-plafond 1240 > 609` seul (`ATTENTE-DEPASSEE` de `sonder` à 610 s) : instable (charge 17-28) | 1240 s (203) |
| test-planning-hook-installed.sh | 29 OK · 0 KO, rc 0 | 149 s (78) |
| test-cloture-gates.sh | 97 OK · 0 KO, rc 0 | 597 s (1512) |
| test-planning-hook-registered.sh (une fois, hors outil — `base-rouge`, code 64 —, sous `HOME` temporaire) | 116 OK · 2 KO : R-DOUTE-03 (2,98 s pour un plafond de 2 s) et R-DOUTE-04 (2,62 s pour 2 s), plafonds temporels connus, instables ; **MUT-EXT-8 TUÉ** (cas E24b) et les 17 autres mutants EXT-*, PX-*, CMD-* tués, aucun `NON TUÉ`, aucun motif ambigu | 1619 s (584, rouge) |

`test-planning-prefilter.sh` non rejouée : la commande enregistrée (`hooks.json`) est inchangée ; son oracle appelle `labs_g4p(cwd, projet)` à deux arguments, toujours valide.
Contrôles : `empreinte` ok (regels=1), `invariants --base=3f6e4c9a` ecarts=0 (`role ok`, `g4-fige non-applicable`), `etat-reference` ecarts=0, `45-CONTROLE-MARQUEUR.sh --base=3f6e4c9a` commits=26 sans-marqueur=0.

## Déviations et points à décider

1. Charge : attente de 14:33 à 14:45 avant le premier lancement (load 17,1), puis lancements à 23,9 (14:58, 25 min d'attente cumulée, moins de 30), 20,5, 28,4 et 22,8 ; la charge n'est pas descendue sous 16 pendant le lot.
2. `test-rejeu-gates.sh` : `duree-plafond` seul sur une suite verte, non rejouée (consigne : instable).
3. L'oracle du rejeu (`rejeu-gates.sh`, `BORNE_ENTREES_G4P = 1000` par dossier, même nom, autre sens) ne reflète pas le budget global du hook : un lab de plus de 512 entrées d'agents serait jugé par le hook et pas par l'oracle (faux-accept visible au relevé). À décider : le refléter ou le laisser nommé.
4. Résiduel hors périmètre : `sorted(os.listdir(dossier))` n'est pas borné avant la tranche de 1000 (un dossier de plusieurs millions d'entrées coûte à la liste) ; comportement d'avant, non changé.
5. Un lab dont le `config.json` dépasse 1 Mio reçoit désormais une ligne de journal par SubagentStop/hand-back évalué (`adhesion-indeterminee-sans-lab`) : seul cas où G4′ écrit pour un lab non adhérent.

## Passe 2 (P461-MGR-D-07 et ajouts revue-6)

Base `933f2918`, commits `d1b5b528` (énumération `os.scandir` bornée à 1001 noms, dossier tronqué jugé sans `definitions_dossier` ; R-G4P-19 par compte de noms lus, 1502 lus sous le mutant MUT-G4P-ENUM-BORNE ; frontière 511/512/513 de R-G4P-15, MUT-G4P-ENTREES-FRONTIERE tué), `1ddd4b33` (oracle : `BORNE_ENTREES_PAR_DOSSIER_G4P`), `bbcf6040` (limite (by), même lab), `8ad23b08` (limites (ap), (bs), (bw), (by), état du compteur, P461-MGR-D-08), `ee7c5493` (mot-clé (bw) aligné). Mesure : 60 000 entrées, `listdir`+tri 0,098 s, `scandir` borné 0,014 s.
Suites : test-g4p-sortie-brute 65 OK / 0 KO, `exiges=4/4`, seul `duree-plafond` (1373 > 828, charge 28-41) ; test-planning-gates 483 OK, un KO R-REFERENCE (mot-clé de (bw) non aligné), corrigé, section `reference` rejouée : 18 OK / 0 KO, MUT-REFERENCE-LIMITES tué (76 limites) ; test-rejeu-gates 105 OK, `duree-plafond` seul (2039 > 609, charge 30-57) ; test-planning-hook-installed 29 OK, `duree-plafond` seul (246 > 234). Non rejoué en entier après la correction du mot-clé : test-planning-gates complet (70 min), seule la section `reference` l'a été. Un lancement de test-rejeu-gates a eu lieu à charge 31 (> 24), déviation.

## Passe 3 (P461-MGR-D-09, point fixe)

Base `02899de3`. Un SEUL compteur `travail` (noms lus par `scandir` + `lstat`), global à la descente et à toutes les portées, plafonné à `BORNE_TRAVAIL_G4P` = 2 x 512 = 1024 ; un dossier tronqué arrête la descente (`break`, `arret` levé pour toutes les portées) et son `lstat` n'est jamais fait. Le contrôle d'entrées par dossier de la passe 2 est retiré : code mort devant le compteur, son mutant survivait.
Grille R-G4P-20 (12 formes x 2 événements, copie instrumentée, comptes jamais durées), pire cas de la tête : énumérateur 1025, total 1724 (bornes 1026 et 2064). Mutants tués par le compte : MUT-G4P-TRONQUE-ARRET (1040), MUT-G4P-TRAVAIL-PAR-DOSSIER (1035), MUT-G4P-TRAVAIL-LSTAT (1802).
Temps du pire cas, `nice -n 10` : tête 0,23 s en Stop seul, 0,58 s à 4 Stops concurrents ; `02899de3` 0,54 s et 1,36 s sur 16x1001. Écart avec la revue (255 dossiers, 4,7 s) : 255 x 1001 fichiers n'ont pas été créés, 16 x 1001 suffit à exercer le même chemin (le compte de `02899de3` y est de 20 084).
Suites : test-g4p-sortie-brute 69 OK / 0 KO, `exiges=8/8`, 533 s ; test-planning-gates complète 501 OK / 0 KO, 1626 s ; test-planning-hook-installed 29 OK / 0 KO, 89 s. Charge 9 à 20, aucun lancement au-dessus de 24.

## Passe 4 (P461-MGR-D-09, dernière)

Passe 4, autorisée par P461-HEAD-D-03 : décision du head prise sous délégation (autonomie totale accordée par Willy dans le brief /vf-auto, session principale, 2026-12-03), le 2026-12-07, non validée par Willy à ce jour.

Base `c32067d9`, commits `a63a65fe` (octets, plugins, échéance interne, tests R-G4P-20 à 22, textes) et `0bd0aa01` (horloge figée dans la grille, formes en cache). La CLASSE « le travail avant décision n'est pas borné » est fermée par quatre bornes globales : compteur `travail` (noms lus + lstat, 1024), `BORNE_OCTETS_G4P` (1 Mio lus ET parsés, une seule lecture par définition, la capacité Bash est calculée à la lecture), compteur propre des plugins (8192, le plugin vibeflow expose 1116 entrées), échéance monotone `DELAI_TRAVAIL_G4P_S` = ECHEANCE_COEUR_S / 2 (4 s, et non 5 s : un pas de parse isolé coûte 1,2 s par Mio et le verrou de l'état 1,5 s). Ouverture `O_NOFOLLOW | O_NONBLOCK` + `fstat` + `S_ISREG`. Les fonctions de rôle (`definitions_dossier`, `candidat_definition`, `dossiers_agents_version`, `versions_actives`) ne sont pas touchées : G4′ a ses propres fonctions ; invariant `role` ecarts=0.

Injection : `VF_TEST_DELAI_G4P_S` (lue par le lanceur, argument 6 ; le cœur ne lit toujours pas l'environnement, R-ENV-02 mis à jour) ne peut que RACCOURCIR le délai (`_delai_g4p`). Preuve par cas (R-G4P-21) : injection 0 juge la forme `petit` aux deux événements ; sur une copie dont l'horloge monotone est décalée de 4,5 s, les valeurs 1000, 1e9, inf, nan, -1, abc et vide laissent le rapport jugé (elles n'allongent pas le délai) ; sans décalage, 1000 laisse `petit` silencieux.

Grille R-G4P-20 : 23 formes x 2 événements (dont octets 0,1 à 2 Mio, frontmatters à continuations, plusieurs portées, plugins gonflés, FIFO, lien), comptes jamais durées ; pire cas de la tête : énumérateur 8192 (plugin), octets 1 048 577 (lecture bornée au restant + 1).
Différentiel `c32067d9` -> tête : aucune forme jugée avant ne devient silencieuse ; six formes de plus sont jugées (octets 11x0,1M, 2x0,6M, 1x2M, frontmatter 4x0,3M, portées 0,4x3, plugin 60x150).
Temps du pire cas (sonde `nice -n 10`, charge 11) : tête 0,68 s en Stop seul et 1,02 s à 4 Stops concurrents (frontmatter 4x0,3M) ; `c32067d9` 0,78 s et 1,28 s sur les mêmes formes, mais silencieux. Sondes de la revue : `s12` (8 x 1 Mio à continuations) silence à 8,34 s sur `c32067d9`, BLOCK à 1,84 s sur la tête ; `s13` (6 x 1 Mio) BLOCK à 1,15 s.
Mutants tués (compte, injection ou timeout) : G4P-OCTETS-COMPTE, G4P-PLUGIN-BORNE (tué sous charge 36), G4P-DELAI, G4P-DELAI-INJECTE, G4P-OUVERTURE-DEFINITION, G4P-OUVERTURE-ENTETE (rc -14 : blocage détecté), plus les mutants de passes 2 et 3.
Défaut trouvé en route : un mutant (PLUGIN-BORNE) survivait sous charge 20 parce que l'échéance interne coupait le parcours avant le dépassement du compte ; corrigé en figeant l'horloge de la copie instrumentée de R-G4P-20.
Suites : test-g4p-sortie-brute 77 OK / 0 KO, exiges 13/13, `duree-plafond` seul (1341 s pour 828 s : la suite a grossi) ; test-planning-gates complète 501 OK / 0 KO, 5/5, 1348 s ; test-planning-hook-installed 29 OK, 88 s ; test-rejeu-gates 105 OK, `duree-plafond` seul (674 pour 609, charge jusqu'à 50), l'oracle n'a pas eu à suivre.
Déviations : une suite lancée à charge 25,3 (au-dessus de 24), la première exécution de test-g4p-sortie-brute a rendu `NON TUÉ` (corrigé) ; 12 brûleurs CPU lancés puis arrêtés par moi pour la preuve sous charge.

## Bascule B (limites nommées)

P461-HEAD-D-03 (décision du head sous délégation, 2026-12-07, non validée par Willy à ce jour) : la passe 4 était la dernière ; la revue finale revue-fix6d (sur `bd437cc0`) a trouvé deux HIGH de la classe « travail avant décision non borné en temps » (F1, F2), la bascule B est déclenchée : les défauts deviennent des limites nommées, aucune 5e passe, aucune ligne de `planning-hook.sh` touchée, aucune constante `ARMEMENT_*` changée.

- Commit `7f9a9d51` (`modele-cycles.md` et `LIMITES_REFERENCE` de `test-planning-gates.sh`, trailer `Gate-Touche`). Limites ajoutées après (ca) : (cb) F1 (`os.path.realpath(installPath)` hors décompte et hors échéance, quadratique ; 200 Ko : BLOCK en 6,7 s ; 1 Mio : silence à 8,81 s), (cc) F2 (journal d'observation ouvert sans `O_NONBLOCK`, FIFO : silence à 8,24 et 8,37 s), (cd) F3 (un seul mutant d'échéance, `g4p-echeance` ; les quatre autres sites et les deux pièges non couverts), (ce) F4 (second verrou de l'état après la décision : 6,0 à 6,35 s, marge 1,7 s, tient sous un facteur CPU d'environ 2,5). Chaque limite dit que le plan 12 la présente à Willy avant tout armement.
- Rectifié : (bv) (6) (la borne 1 Mio / 64 borne la lecture), (by) (le second verrou s'ajoute à l'échéance), (av) (plafond plugin : 2238 mesuré par `_dossiers_agents_version_g4p` sur vibeflow 2.77.0, marge 3,7× et non 7×, compteurs non cumulés, F5 ; « borné au total » assorti de deux exceptions ; pire cas 0,68 s / 1,02 s précisé hors second verrou).
- Contrôles : `etat-reference` rc=0, `invariants --base=3f6e4c9a` rc=0, `45-CONTROLE-MARQUEUR.sh --base=3f6e4c9a -- plugin/planning-core/scripts/tests/test-planning-gates.sh` rc=0 (sans le chemin `modele-cycles.md`, qui n'est pas un chemin de gate : avec lui, rc=1 pour d'anciens commits sans marqueur). Section `reference` seule (`VF_GATES_SECTIONS=reference`) : 18 OK / 0 KO, MUT-REFERENCE-LIMITES : 80 limites (a) à (ce) nommées.
- Suite complète détachée (charge pointant à environ 140 par une autre mission) : 345 OK / 1 KO, rc 1, 1993 s ; seule la ligne `✗ section …` a été conservée par l'outil, la trace (assertion, attendu, obtenu) n'est pas disponible. Un second rejeu direct, tué par moi pour ne pas ajouter de charge, n'a pas abouti. Imputation lancée : `46.1-CONTROLES.sh imputer … --commit=7f9a9d51 --detache=<scratchpad>/imp1` (borne 14121 s), résultat non lu à la rédaction : à sonder par le manager. Le KO n'est pas démontré imputable aux limites ; la section `reference` (seule lectrice de `modele-cycles.md`) est verte isolée.
