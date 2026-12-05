# Changelog — cockpit

## v1.5.0 — 2026-11-14 — non publié

Phase 79 « Socle du cockpit — une collecte, un flux, une route d'état » (jalon vibeflow-v2.0, compartiment fiabilité) : nouvelle capacité, version mineure, pas de release (ADR-073, gel des publications). Le reste de la section, antérieur, est le lot 0 de l'audit et les retours du panel. Décisions P79-D-01 à P79-D-33 : décision déléguée par Samuel (message session principale, 2026-11-08), option recommandée ; aucune ne vaut arbitrage de Samuel, sauf P79-D-33 (arbitrage Samuel, AskUserQuestion session principale, 2026-11-11). AUDC-Q2 (index borné à des heures, des durées, des jetons et des verbes, fenêtre de 24 h), AUDC-Q4 (état officiel des sessions pris pour référence, transcripts en repli) et AUDC-Q5 (fork du moteur assumé) : Samuel, session principale Claude Code, 2026-11-11, registre de l'audit § 5.1.

Retours du panel d'utilisateurs du cockpit (2026-11-06, registre `.planning/missions/2026-11-06-panel-utilisateurs-GLOBAL.md`, PU-G-001 à PU-G-204) : correctifs et réglages, aucune capacité nouvelle en soi. Réponses de Samuel aux 14 questions du registre, formulaire unique : arbitrage Samuel, AskUserQuestion session principale, 2026-11-06. Libellés choisis : Q1 « Icônes dans le menu ⋯ », Q3 « Termes Git + définition », Q4 « Préparer, puis Entrée », Q5 « Non, annoncé seulement », Q6 « Tout visible, expliqué », Q7 « Oui, 120 s visibles », Q8 « Non, Projet et Code », Q9 « Règle actuelle », Q10 « Flou gardé, texte court », Q11 « Inchangés » (et PU-G-045 « Fermer sous 1000 px », même jour), Q12 « Un seul latéral sous 1280 px » puis « Non, lecture étroite », Q13 « Inchangé, mieux dit », Q14 « Oui pour ces trois ». Même canal et même jour : PU-G-162 « Branche + ton nom /rename », DG-09 « Non, garder l'exclusion », PU-G-026 « Projet sans plancher », PU-G-001 « Garder ce compromis », PU-G-086 « Rien ne change », focus sur « Annuler » « Garder l'exception », Entrée tenue « Corriger maintenant », masque des secrets « Corriger maintenant ». Même canal, 2026-11-07 : Entrée tenue « Étendre à tous ».

### Premier rendu sur téléphone
Demande de Samuel (relayée par le brief de la session principale, 2026-11-18) : sur téléphone le cockpit s'affiche directement dans son état final. Aucun bump.
- **Porte du premier rendu** : `vf-coquille.js` pose `data-vf-porte="fermee"` avant le corps ; sous 700 px la tête (`viewer.html`) met
  l'en-tête, la scène et le reste du corps à l'opacité 0 (jamais `visibility` ni `display`, les mesures restent justes). La porte s'ouvre
  quand l'onglet est prêt, l'en-tête, le zoom et la carte immobiles six images d'affilée et le badge « au travail » posé (600 ms au plus),
  au plus tard 1,5 s après « ready », et par toute sortie en échec (l'écran « Lecture impossible » reste visible). Le plafond part de
  « ready », pas du chargement : à travers un tunnel les scripts de l'onglet prennent plusieurs secondes. `data-vf-porte` rejoint les
  attributs de `html` que le démontage d'onglet ne touche pas ; un changement d'onglet referme la porte. Bureau inchangé.
- **Visite guidée** : sa première ouverture attend la porte ouverte (`vf:porte-ouverte`), en plus du délai de 700 ms.
- **Suite `test-cockpit-premier-rendu.sh`** (PR1 à PR5) : un seul état d'en-tête visible et rien avant « ready », une seule place du zoom
  avant la visite, une seule transformation de la carte, bureau non masqué, échec visible ; rouge sur la base sans la porte (6 sur 8).
- **Chargement parallèle** (même demande, ouverture lente à travers un tunnel : 11,6 s contre 0,4 s en local) : la coquille posait ses
  111 scripts `/_vf/` un par un, un aller-retour chacun. `enchainer` précharge désormais toute la liste d'un coup (`<link rel=preload
  as=script>`, téléchargements en parallèle), puis pose les scripts un à un comme avant : chacun reprend la réponse préchargée, l'ordre
  d'exécution (bibliothèques, persistants, puis i18n, moteur, onglet) et l'arrêt au premier script illisible ne changent pas. Liens retirés
  une fois la liste posée. À 150 ms simulées par requête, porte ouverte en 1,0 s au lieu de 17,1 s (Code, Projet) et changement d'onglet
  en 0,7 s au lieu de 15,9 s. Les scripts insérés d'un coup avec `async = false` donnaient le même temps mais exécutaient encore les
  scripts suivant un script en échec : écartés.
- **Indicateur de chargement** : l'anneau de `.spin`, plus lent, au centre (`::after` de la racine, jetons `--hair-2` et `--text-3`, hors du
  corps et de l'en-tête, sous l'écran d'échec et masqué avec lui), piloté par `html[data-vf-attente]` (`debut`, `longue` après 300 ms,
  `porte` une fois l'onglet prêt). Téléphone : visible tant que la porte est fermée ; partout : visible au-delà de 300 ms de chargement,
  y compris pendant la lecture d'un changement d'onglet. Retiré avec la porte, donc par toute sortie en échec ; immobile en mouvement
  réduit. `data-vf-attente` rejoint les attributs gardés au démontage.
- **Suite `test-cockpit-premier-rendu.sh`** étendue (PR6, PR7 ; modes `tunnel`, `tunnel-bureau`, `tunnel-echec` de
  `chrome-premier-rendu.mjs`) : au moins 8 requêtes `/_vf/` en vol, aucun script demandé deux fois hors `vendor/elk.bundled.js`, aucun
  refus de CSP, porte ouverte en moins de 5 s, indicateur vu et retiré ; rouge sur la base (5 sur 8).

### Dépôts imbriqués dans l'onglet Code
Correctif, sans bump de version. Un lab dont le code vit dans un dépôt imbriqué que la racine ignore (dossier client avec `app/` en dépôt à part, sous-module) ne montrait pas ce code : la découverte du moteur s'arrêtait au premier `.git`.
- **Moteur** (`lib/common.mjs`, `scan.mjs`) : la découverte descend encore dans un dépôt pour y trouver les dépôts imbriqués, avec les mêmes exclusions (dossiers ignorés, liens, profondeur, dépôt dont les métadonnées sortent du lab) ; rien n'est collecté en vrac sous un dépôt, donc ce qu'il ignore (`.env`, builds) reste hors de la carte ; dans la liste du parent, l'entrée du dépôt imbriqué et ses chemins sont écartés, chaque fichier n'a qu'un dépôt.
- **Carte brute** (`vf-cockpit-code.mjs`) : un dépôt imbriqué (sous un autre dépôt du lab ; des dépôts côte à côte sous un dossier sans git gardent leur carte de dossier, C8.9) reçoit sa carte, une carte par dossier de premier niveau, et une carte par espace de travail dans un dossier qui en porte au moins deux (sous-dossiers à manifeste : `package.json`, `pyproject.toml`…).
- **Suite** : `test-cockpit-onglet-code.sh` C8 (rouge sans le correctif du moteur : C8.1, C8.2, C8.6 ; C8.9 garde la forme côte à côte) ; cliquet des colonnes abaissé de 5 à 3 pour `vf-cockpit-code.mjs`.

### Passe finale avant v2.77.0
Correctifs de durcissement et de couverture, par classe ; aucun bump de version (gel des publications). Les six modules aux agents modifiés ont leur entrée de CHANGELOG (bump patch), le conductor la sienne (message d'usage de `--all`).
- **Lecteurs de texte du lab** : les lecteurs qui parcouraient un texte du lab en temps non borné sont rendus linéaires ; suite `test-cockpit-texte-lineaire.sh` (sonde générative de linéarité).
- **Confinement** : la liste du moteur est confinée composant par composant à la racine réelle, les noms sont comparés en forme normalisée des deux côtés, le verrou du lanceur juge la sortie avant de créer le dossier de cache, un fichier préexistant voit ses droits resserrés avant écriture, la signature du lab ne lit plus un dépôt git désigné hors du lab ; le lanceur passe la sortie en résolution native.
- **Flux vivant** : un élu du flux sans flux réel ne répond plus aux sondes et un suiveur reprend ; la pastille rejouée au premier rendu respecte une connexion perdue.
- **Coquille** : la lecture d'un onglet est bornée (une lecture sans réponse ne bloque plus la file des chargements) ; le tiroir du terminal et la section « Lancer du travail » suivent l'onglet courant.
- **Cliquet des observateurs** : le compteur compte aussi la forme par aide, l'alias et le constructeur qualifié ; le compteur descend désormais dans les sous-dossiers de ui/ ; la baseline est relevée pour cinq fichiers (`02-vf-coin.js`, `02-vf-reperes.js`, `02-vf-ligne-etat.js`, `77-vf-git-tiroir.js`, `tiroir/tiroir.js` : observateurs sans événement source, jusqu'à leur remplacement par des événements), par arbitrage de Samuel (message session principale, 2026-11-14), cité dans le commit.
- **Couverture comblée** : jeton comparé en entier, CSP de base exacte, garde d'émission sur les trois clés (D8.9), garde du paramètre binaire (D10.7), nom d'en-tête de jeton en vigueur (F.1), ordre du magasin d'état, diff de statuts du direct, réouverture de la source, mutants de la coquille tués, plafond de longueur des motifs des gardes d'activité (P3b).
- **Équipe, visite, requêtes média, confinement** : l'âge des agents se compte depuis la réception et non depuis le montage ; les fichiers à l'instant t lisent t en ISO ; le repère de visite n'est plus effacé quand le registre grossit ; « rien de nouveau » n'est plus dit à tort ; les écouteurs de requêtes média sont retirés ; le lien `.git` est confiné.
- **En-tête, changement d'onglet** : le rangement des boutons en trois groupes (`01-vf-responsive.js`) ne vise plus le « ⋯ » d'une autre page : un rappel de l'ancienne page, tombé après le retour sur l'onglet, levait `NotFoundError` sur `insertBefore` (colonne détachée, « ⋯ » de la page neuve) ; le repère n'est pris que s'il est enfant direct de la colonne. Suite `test-cockpit-fiche.sh` P18.a stable sous macOS.

### Correctifs avant publication (v2.77.0)
Défauts de sondes relevés à la recette de la branche de release ; aucun code produit modifié, aucun attendu relâché, aucun bump de version. Preuve locale pour chacun : rouge avant, vert après, mutant qui rerougit la suite.
- **`test-cockpit-panneau-retour.sh` (PR5, nouveau témoin PR5.0)** : PR5.1 rougissait environ 5 fois sur 15. La barre du Retour est posée par l'événement « panel » du moteur, 200 à 500 ms (davantage sous charge) après l'ouverture de la porte de la coquille ; le relevé de première arrivée de `a51-rejeu.mjs` (deux lectures égales à 300 ms) pouvait se satisfaire de deux « 0 » avant la pose. L'amorce de `a51_mesurer` attend désormais la barre une fois posée, l'attendu est inchangé. PR5.0 exige exactement une barre à la 1re, 2e et 3e arrivée, ce qui ferme aussi le vert à vide.
- **`test-cockpit-questions.sh`** : `serve.mjs` lit `claude --version` en asynchrone au démarrage ; la suite effaçait les traces du faux `claude` dès le serveur prêt, et le `--version` tardif passait pour un appel en trop (Q1.2, Q2.1 rouges, 4 rejeux sur 6). `demarrer()` attend (borne de 10 s) que l'appel soit tracé avant d'effacer, et échoue explicitement s'il n'est jamais vu. 12 exécutions sur 12 vertes après ; un appel `claude` en trop avant Q1.2 rerougit la suite.
- **RG13.13 de la régie (`regie-rg-ailleurs.sh`)** : le faux `git` gagnait 1 à 4 lignes pendant les dix GET « ailleurs ». Le serveur finit en arrière-plan ses lectures de démarrage (environ 21 appels `git`) puis celles d'arbres déclenchées par la première lecture (environ 3 appels) : la sonde n'attendait que la réponse 200. `rg13_repos` attend que les journaux `claude` et `git` restent inchangés pendant 1 s avant d'ouvrir la fenêtre ; l'attendu (0 et 0) ne change pas. Rouge 5 fois sur 5 avant, vert sur 16 exécutions ; le mutant ROUTE-GIT-PAR-REQUETE (un `git` par GET) est tué (dix appels contre zéro).
- **Portabilité macOS (R3.18, AM7.6)** : R3.18, `projet-commun.sh` posait `WORK` par `mktemp -d` sans résoudre le chemin ; sous macOS `/var` est un lien vers `/private/var` et le chemin copié par le bouton ne valait pas celui de la donnée. `WORK` est résolu par `pwd -P` (portable GNU, BSD, uutils). AM7.6, la neutralisation de la recherche de Chrome (`sed` de `test-cockpit-cycle-serveur.sh`) ne retirait que le chemin macOS d'une liste ; `test-cockpit-lien-vue.sh` le pose par une affectation `MAC="…"` sur sa propre ligne, jamais neutralisée. Une expression `sed` vide désormais cette affectation. Sur macOS : visite 114/1 puis 115/0, cycle-serveur 91/1 puis 92/0 ; l'ancien cycle-serveur rerougit AM7.6. Les sept autres suites qui sourcent `projet-commun.sh` restent vertes.

### Phase 76 — traçabilité au cockpit
Aucun bump de version à ce stade (gel des publications). Exigences TRAC-01 à TRAC-13 ; décisions P76-D-01 à P76-D-39.
- **Traçabilité au cockpit (Phase 76)** : route `GET /api/vf/tracabilite` (schéma `vibeflow/cockpit-trace@1`), section « Traçabilité » du panneau d'une phase, sections « Jalon », « Décisions » et « Mémoire des agents » de Projet, panneaux reliés ; **nœud « Exigences » retiré du graphe Projet** (le pied « x/y exigences » de la carte de phase reste) : les exigences se lisent dans `meta.vf.trace.exigences`, la porte `window.VF_EXIGENCES.lireExigences` de la Phase 80 est rebranchée dessus (même sortie, `cible` à null), le chat local du Projet lit la traçabilité.
- **Questions en attente** (TRAC-13) : la collecte lit les questions en attente des sections « À Samuel », champ facultatif `meta.vf.questions` (fermé par défaut), suite `test-cockpit-questions-attente.sh`.
- **Limite connue** : la clé `planning` de `VF_ETAT` n'avance que sur un changement de statut, de pied, de résumé ou de structure des nœuds ; une exigence ajoutée seule n'apparaît qu'au rechargement (README, `.planning/BACKLOG.md`).

### Phase 73 — gouvernance au cockpit : la régie (onglet Équipe)
Aucun bump de version à ce stade (gel des publications). Exigences REGI-01 à REGI-16 ; décisions P73-D-01 à P73-D-41.
- **La régie remplace le canevas d'Équipe** : quatre sections (« À vous », « Au travail », « Terminé, à relire », « Au repos »), une ligne par agent mise à jour en place (focus, défilement et dépliages gardés), l'impact d'un blocage dit en clair (nœuds en aval, mission), les états « Lecture de l'équipe », « Aucun agent… », « Le direct n'est pas branché. », « Direct coupé : durées figées ». La page ne recharge plus et n'appelle plus le moteur à chaque poussée de `who` ; aucune clé `vf-equipe-*` en stockage.
- **Champs facultatifs de `vibeflow/cockpit-who@2`** (absents sans valeur, aucun bump) : par session `attendAgents`, `detient { ws, phase }`, `retient { n, portee }`, `lancee { phase, ws, verbe }` ; au premier niveau `phasesHumaines` et `fenetreStallS`. **`vibeflow/cockpit-equipe@1`** devient une coquille sans cartes (`nodes` vide, `meta` conservée) construite une fois par génération du gabarit ; la garde d'émission suit chaque `who`.
- **Route `GET /api/vf/ailleurs`** et bloc `vibeflow/cockpit-ailleurs@1` : « Ailleurs sur ce poste : N sessions vous attendent, dans « lab » » (noms bornés, jamais un chemin, un identifiant ni un titre) ; lu depuis la liste officielle de moins de 60 s, absent plutôt que zéro quand rien n'est lu. Sans rapport avec `vf-cockpit-ailleurs.mjs` (autre sujet : le dessin de la carte).
- **Titre de l'onglet et pastille** : « (N) vous attendent · <Onglet> · <nom> » (« (1) vous attend … » au singulier), pastille d'icône quand N > 0, composés par `ui/90-vf-titre.js` sans observateur. **État « lu »** par navigateur (`vf-regie-lus:<lab>`, 24 h, 200 entrées) : « Lire le rapport » marque lu, « Tout marquer comme relu » dès trois lignes.
- **Tiroir « Au travail » hors d'Équipe** (REGI-11, P73-D-14) : sur Équipe le bouton « N au travail » mène à la section « Au travail » (focus sur son titre) au lieu d'ouvrir un tiroir qui doublerait la régie ; sur Projet et Code il ouvre le tiroir comme avant. Son pli « Terminés depuis moins de 24 h » devient le lien « N à relire dans Équipe » (N compté avec l'état « lu » de ce navigateur, aucun lien à zéro).
- **Retraits** : le canevas d'Équipe, le nom d'agent écrit trois fois, la carte et le pli des terminés, le panneau d'item et ses boutons « Lire le transcript » / « Voir la dernière commande » sur Équipe (le rapport d'un terminé se lit depuis « Terminé, à relire », un lecteur de repli que la Phase 74 retire), la santé calculée sur Équipe (le moteur n'est pas touché : une règle de feuille la masque), P70-D-20 et UIFN-14.
- **Correspondance LE → LR** (`test-cockpit-lancer-suivi.sh`, le support change, la propriété reste, aucun identifiant supprimé) : LE.0 → LE.0 (provenance, la copie figée garde son sha256) · LE.0b → LR.0b · LE.0c → LR.0c · LE.1 → LR.1 · LE.2 → LR.2 (donnée) et LR.2b (texte de la ligne de régie) · LE.3 → LR.3 et LR.3b · LE.4 → LR.4 · LE.5 → LR.5 · LE.6 → LR.7 · M-LANCEES-HORS-SESSION → M-LANCEE-HORS-SESSION · M-LIGNE-SANS-VALIDATION → M-LANCEE-SANS-VALIDATION · M-LIGNE-VIDE-TOUJOURS → M-LANCEE-VIDE-TOUJOURS.
- **Témoins re-pointés** (P73-D-04, aucun supprimé) : plan 73-08, `test-cockpit-equipe.sh` (E23.4, EUI2.8 à 2.14, EUI2.18c, 2.23 à 2.25, EK1 à EK5) ; plan 73-09, `test-cockpit-who.sh` (W23), `test-cockpit-equipe-etats.sh` (D2.7, D4.4, D4.5, D2c, D3b), pages (R14, R17, R19, O6.14a, H6.2, X4.5, X7.3) ; plan 73-10, EUI.3, EUI2.20, T26.7, T26.8, T27.A, T27.B2, T27.C1, T27.C2, T27.F1, T27.F3 (le support passe de la carte et du panneau d'item à la ligne de régie et au lecteur de « Terminé, à relire »). Suite neuve : `test-cockpit-regie.sh` (lanceur et fragments `regie-rg-*.sh`, hors du motif `test-*.sh`).
- **Questions en attente des cadrages dans « À vous »** (REGI-17, P73-D-37) : troisième source de « À vous », lue dans `meta.vf.questions` (contrat C76-Q2 de la Phase 76, à revalider ; le champ est produit par le plan 76-09). Seules les entrées dont `etat` vaut exactement `en-attente` ET de forme complète deviennent des lignes (fermé par défaut côté page, jamais une entrée mal formée, à vérifier, tranchée ou appliquée) ; classées par la règle de P73-D-07 (bloque non vide : « impact inconnu », sinon « ne retient rien »), puis par phase numérique et identifiant. Les décisions appliquées sont à part, dans le repli « Décisions prises pour vous, contestables (N) », jamais comptées ; « À vérifier (N) », les signalements, le bilan « Cadrages lus » et l'absence du champ (« Lecture des questions des cadrages pas encore livrée (Phase 76) ») sont dits. Le nombre du titre d'onglet et la pastille comptent ces questions et elles seules. Hypothèses H1 à H5 du plan 73-11 ; contrats à revalider : C76-Q1, C76-Q2, A13, A30, A51, « Échap consommé » de la Phase 80. Le champ est servi par la route du graphe Projet depuis le plan 76-09 (livré) ; la page Équipe ne dit « pas encore livrée (Phase 76) » que lorsque le champ est absent du graphe. Les liens et replis de ces lignes arrêtent leur clic avant le gestionnaire de `[data-vf-section]` de `00-vibeflow.js`, qui annule sinon l'action par défaut.
- **Écart de feuille** : les règles `.sec button[data-vf-doing]` et `.sec button[data-vf-transcript]` de `70-vf-live.js` ne s'appliquent plus à aucun élément depuis le retrait du panneau d'item, et la mémoire de l'état ouvert du pli des terminés ne trouve plus d'élément ; ces lignes restent (une seule ligne de ce fichier est modifiée par la phase, plus un commentaire raccourci pour tenir le cliquet des colonnes), inertes, sans effet visible ni coût mesurable.
- **Hypothèses documentées** : A1 (une phase `human_needed` n'est émise que ni cochée ni archivée), A2 (« santé ni calculée ni injectée » tenue sans toucher le moteur), A3 (verrou : `leaseS` = temps depuis la prise, `ageS` = dernier battement, aucune demande de `priseS`), A5 (jointure agent → arbre par branche unique, sinon aucun compte), A7 (chemin trop court = moins de deux segments, dossier personnel par `os.homedir()`), A8 (LE → LR), A12 (d'autres lignes `system` peuvent suivre `turn_duration`, non mesuré), A13 (`claude agents --json` sans `--cwd` liste tout le poste, à lever par une sonde réelle).
- **Contrats à revalider** avec les phases voisines : A15, A16, A17, A20 (79), C4 (`VF_ETAT` remplace en partie `__vfLive`), C5, A10, A11, A13, A30, A31 (79), `VF_SURCOUCHES` (80), `leaseS` et `sansSession` (A36, A39, plan 79-09). `VF_STALL_WINDOW` est lue par le serveur ; sinon la ligne par défaut du script de garde.

### Phase 75 — l'activité posée sur le code (sans bump de version)
- **Route `GET /api/vf/activite`** (`vibeflow/cockpit-activite@1`, lecture seule, `no-store`) : points chauds et couplage lus dans le journal git (fenêtre de 90 jours, plafond de 5 000 commits, historique partiel dit), gardes lues par citation (aucune suite exécutée), empreinte des agents (frise des 24 heures) et radar de collisions (agents, arbres, branches, plans). Des tableaux de tuples, jamais un chemin, une branche ou un rôle en clé.
- **Lentilles d'activité** : sélecteur « Lentille » dans l'en-tête (entrée du menu « ⋯ » sous 1 000 px), menu à rangées radio avec légende, quatre lentilles (Points chauds, Couplage, Gardes, Empreinte), panneau enrichi (« Points chauds », « Change souvent avec », « Gardes », « Agents sur ce fichier », « Collisions possibles »), compte du radar dans la rangée de contexte avec annonce vocale.
- **Canal `VF_MARQUES`** : espace de noms à part (jamais l'objet gelé du moteur) qui pose une marque (glyphe neutre et mot, jamais une teinte hors `--recent`) dans un pied de 28 unités réservé à toute carte marquable de l'onglet Code, sans relancer la mise en page ; la Phase 74 s'écrit dessus.
- **Cartes prévues** : un fichier annoncé par un plan non fait se dessine en carte « Prévu » (contour pointillé, ni ouverture ni éditeur), « prévu par n plans » quand deux plans le visent.
- **`files_modified` lu en bloc et borné** : lu en ligne ou en bloc, 200 chemins de 4 096 octets au plus, l'excédent compté dans `touchedIgnores` et jamais tronqué en silence.
- **Retrait de la couche « Travail récent »** : le bouton, son panneau, ses marques et son étape de génération disparaissent ; le sélecteur de lentilles le remplace (les dictionnaires et les suites voisines sont alignés).
- **Sans git** : un lab hors dépôt garde les mêmes cartes, les mêmes liens et la même place de pied ; les lignes Points chauds et Couplage ne sont pas posées (suite `test-cockpit-activite-sans-git.sh`, la lecture « octet pour octet de la version d'avant la phase » est abandonnée pour la seule raison du pied réservé).
- **Chaîne XSS étendue** : chemin de fichier, nom de branche, rôle et description d'agent hostiles traversent la route, le canal, la marque, l'infobulle, le panneau, le compte et la zone d'annonce sans qu'un script du lab s'exécute (volet « activité » de `test-cockpit-chaine-xss.sh`).
- **Suites neuves** : `test-cockpit-activite-git.sh`, `-chemins.sh`, `-gardes.sh`, `-empreinte.sh`, `-planning.sh`, `-prevues.sh`, `-route.sh`, `-carte.sh`, `-lentilles.sh`, `-sans-git.sh`.
- **`DESIGN.md`** : les neuf amendements de la Phase 75 (lentilles, carte prévue, marque de lentille, pied réservé, menu des lentilles, `--recent` dit aussi « en cours d'écriture », variante texte sur `.card.module`).

### Ajouté
- **Carte lisible à l'ouverture (onglet Code)** : zoom initial plancher, liaisons discrètes au repos, molette et toucher réglés pour la carte (PU-G-026 sur Code seulement, Projet sans plancher).
- **Infobulle, description et chemins** : l'infobulle se range quand la carte se décale, la description d'un module tient sur trois lignes avec « Lire la suite » / « Réduire », les chemins se coupent après les « / » (Q10 « Flou gardé, texte court »).
- **Recherche** : focus posé, croix tactile, dossier parent sous le nom des homonymes.
- **Fenêtre d'export au clavier, état réel des nœuds, anneau de focus de l'en-tête** à toutes les largeurs ; halo de la carte remplacé par un contour de 2 px.
- **Bouton de copie de la commande de relance du cockpit** (`/vf-cockpit build`, Q14) : jamais un lancement ; le passage « pas de repli copier la commande » du README nomme cette exception.
- **Panneau de détail fermé par défaut sous 1 000 px** (PU-G-045) ; **onglet Équipe sur une colonne à 390 px** (PU-G-176, limité à l'onglet Équipe).
- **Bouton de thème avec son état** (mot du thème quand la place le permet, `aria-label` et `title` toujours) ; **visite cadrée**, en feuille au téléphone, avec une seule touche Échap pour la fermer (DG-05) ; la feuille de visite laisse libre la pastille Terminal.
- **Santé** : compte exact, clés factices signalées comme telles, fichiers tiers écartés des conseils « découper » et « supprimer », services cités seulement s'ils sont utilisés ; suite neuve `test-cockpit-sante.sh`.
- **Onglet Projet : états et exigences** (PU-G-093, 097, 098, 099) : « Maintenant », la visite et le sous-titre suivent l'état de la carte ; « STATE.md semble périmé : il dit « … » » quand `STATE.md` diverge ; « N exigences non cochées » ; « Reste : cadrage, plan, exécution, … » ; « Hors jalon ».
- **Panneau Format de la planification** (PU-G-151 à 160) : « Copier » copie exactement la commande, commande de correctif complète avec chemins absolus (témoins espace et apostrophe) ; « Détails techniques » repliés (PU-G-104, repli seulement).
- **Chat** (PU-G-096, 147, 150) : réponses non coupées en plein mot ; une expression régulière quadratique rendue linéaire (témoin).
- **Lancer et bandeau** (PU-G-110 à 141) : remontée sous le titre, « Chargement des actions… », « Préparée depuis la carte. » à la place de « Lancée » sans signal, message d'envoi borné à 120 s, expiration identique dans la page et dans le terminal, cartes d'état, « Copier la commande » (un seul `execCommand('copy')`, PU-G-141).
- **Bouton « Préparer dans le terminal »** posé après la commande exacte, la case du chat et les modes ; la carte d'état n'est jamais masquée par une proposition.
- **Terminal : taille renvoyée au PTY à la reconnexion** (DG-08), accueil qui se range à la première frappe.
- **Onglet Équipe, lot 9 « Au travail » et « Qui a la main »** (PU-G-134, 163 à 190) : « Aucune commande récente » sans saut, regroupement « × n » des répétitions de commandes, glyphe et mot neutres pour l'état (Q9 A), seuil de commande longue à 15 min, titre de session (/rename), « orphelin ? » et « aucune session active » ; nouveau fichier `ui/73-vf-tiroir-travail.js`. La commande reste abrégée et masquée (Q13 A).
- **Onglet Équipe, lot 10 « tiroir Git »** (PU-G-042, 166, 192 à 201) : étiquette complète au survol et au focus, états sans couleur (Q9 A), termes Git avec leur définition au survol et au focus (Q3 A) ; le chemin vient après le nom.
- **Coque étroite** (Q1 « Icônes dans le menu ⋯ », PU-G-001, 002, 007, 008, 011, 012, 142) : menu « ⋯ » jusqu'à 999 px, qui amende P70-D-01 ; PU-G-001 : « Garder ce compromis ».
- **Un seul tiroir latéral sous 1 280 px** (Q12 « Un seul latéral sous 1280 px », PU-G-203) : ouvrir le tiroir Git replie « Au travail », et inversement, le focus va au tiroir qui s'ouvre ; « Non, lecture étroite » (seul le contenu « Au travail » compte) ; l'option « le tiroir pousse la carte » est écartée (PU-G-204). Preuve : `test-cockpit-equipe.sh` (EK16).
- **Titre de session `custom-title`** (PU-G-162 « Branche + ton nom /rename ») : la liste blanche du transcript, fermée par P69-D-19 et P69-D-23, est amendée pour ce seul champ ; `ai-title` reste refusé.
- **Suites neuves** : `test-cockpit-sante.sh`, `test-cockpit-ecrans-recent.sh`, `test-cockpit-moteur-carte.sh`, `test-cockpit-visite-retours.sh`.
- **Tiroir terminal rouvert à 300 px au moins sur une proposition** (PU-G-136) : une proposition qui arrive sur un tiroir plus bas le remonte à 300 px, sans écraser la hauteur choisie par l'utilisateur, jamais en plein écran (3ee4c300).
- **Tiroir terminal : un bandeau de proposition n'est plus rogné à la hauteur par défaut** : le plancher d'une proposition qui arrive sur un tiroir plus bas passe de 300 px au moins à min(480 px, 60 % de la hauteur de la fenêtre), jamais moins de 300 px ; un tiroir déjà plus haut n'est pas réduit, la hauteur mémorisée par l'utilisateur n'est pas touchée, jamais en plein écran. La phrase « écrit cette ligne sans la lancer » reste visible ; après « Annuler », le panneau ne dit plus « Confirmez-la » et l'annonce vocale est vidée. Décision déléguée par Samuel (message session principale, 2026-11-08), option recommandée ; Q12 relue dans son texte d'origine, elle ne vise que les tiroirs latéraux. Limite : à 1 280 × 720 les modes restent sous le pli (AUDC-M11).
- **Pied du panneau Santé en français** (PU-G-080) : « elle vérifie le code avant de rien modifier » et « elle explique le choix et met le plan à jour une fois que vous avez décidé ».
- **« Clic droit : plus d'actions »** (PU-G-036) : le deux-points est posé dans les infobulles de carte, de connexion et dans le pied d'aide (6b3d90ee).
- **Libellé « Utilisé par »** (PU-G-100) : sur l'onglet Projet, le panneau d'une phase et les titres de colonnes lisent « Dépend de » / « Utilisé par » dans le bon sens ; le lien et l'ordre des cartes ne changent pas (6b3d90ee). Le panneau d'un fichier-plan et l'infobulle d'arête restent à l'ancien sens (BACKLOG).
- **Route `GET /api/vf/methode` (jauges de la Santé de la méthode, 77-03)** : onze jauges `vibeflow/cockpit-jauges@1` lues dans les deux gates du conductor en `--format=tsv` (source unique, aucun recalcul, jamais un 0 : « indisponible » ou « non applicable » dits par leur cause) ; lancement asynchrone, hors de la collecte, un seul à la fois, résultat gardé 60 s, 10 s par gate, `envGit(lab)` pour tout enfant, script jamais pris dans le lab, aucun chemin du poste servi. Suite neuve `test-cockpit-jauges.sh`.
- **Burn-up du jalon et blocages du STATE, servis dans `meta.vf` (77-02, SYNT-07, SYNT-08)** : `meta.vf.burnup` (dates lues sur la ligne de checklist du ROADMAP, jamais estimées ; le pourcentage est celui du pied du jalon) et `meta.vf.blocagesState` (puces de « Blockers/Concerns » du STATE du compartiment actif, nettoyées, bornées et condensées), tous deux facultatifs de `cockpit-project@1`, sans changement de version ; le texte des blocages du STATE part avec la page exportée, comme la prose qu'il remplace. Suites neuves `test-cockpit-burnup.sh` et `test-cockpit-blocages.sh`.
- **Synthèse sur Projet, bloc « Depuis votre dernière visite » (77-05, 77-08, SYNT-05 à SYNT-07)** : bouton « Synthèse » dans l'en-tête, ligne-résumé en tête de l'aperçu, panneau à blocs ordonnés ; le bloc dit les phases avancées, les commits arrivés, les sessions finies et les blocages nouveaux ou levés depuis la dernière visite faite dans ce navigateur (« Plus de 500 commits », « Commits : non lus », « Au moins N sessions » et la réserve des 24 h, jamais un zéro seul), avec « Tout vu » (les autres onglets suivent par l'événement `storage`). Mémoire dans le stockage local, clé `vibeflow-cockpit:derniere-visite:<lab>` (8 Ko au plus, liste fermée, rien d'écrit si le lab est inconnu) ; feuille neutre sous `.vf-sy` (aucune couleur d'alerte). Le champ facultatif `base.h` (sha de 40 caractères du sommet de la base) du contrat `cockpit-git@1`, livré par 77-04, porte le sommet que le bloc compare ; les deux modules purs de calcul et de mémoire (`74-vf-synthese-calcul.js`, `74-vf-synthese-memoire.js`) sont les seuls à décider de ce qui a changé. Suites : `test-cockpit-synthese.sh`, `test-cockpit-synthese-page.sh`, `test-cockpit-synthese-visite.sh`.
- **Synthèse sur Projet, blocs « Burn-up du jalon » et « Santé de la méthode » (77-06, SYNT-01, SYNT-04, SYNT-08)** : le burn-up affiche « N sur M · P % » recopié du pied du jalon (jamais recalculé), une courbe en escalier à deux séries neutres (clôtures en trait plein, périmètre en tirets, étiquettes directes, sans légende ni teinte), sa liste datée en repli (seule, au téléphone) et nomme sous le graphe les phases closes ou inscrites sans date, sans jamais les estimer. La santé lit onze jauges dans les gates à l'ouverture de la Synthèse (une seule lecture de `GET /api/vf/methode`, jamais au chargement) : chacune dit « valeur sur budget », une barre neutre (hachurée au dépassement) et son verdict par un glyphe et un mot ; une mesure absente est « Non applicable dans ce lab » ou « Indisponible » avec sa raison, jamais un 0 ; la ligne de baseline du socle est dite. Les chemins venus du lab sont rendus en texte. Suite neuve `test-cockpit-synthese-blocs.sh`.
- **Synthèse sur Projet, bloc « Coût par phase et par étage · dernières 24 h » (77-07, SYNT-10)** : les jetons hors cache (entrée + sortie, le cache lu et créé à part) et la durée de travail des dernières 24 h, par phase du jalon puis « Hors jalon » puis « Non rattaché », chaque ligne dépliable par étage (Manager, Codeur, Revue, Audit, Vérification, Tête de session, Autres) ; lu dans la frise, jamais un montant ; une voie ne va à sa phase que par sa mission (jamais devinée), un champ absent est dit inconnu et exclu du total avec un compteur, une frise tronquée donne un total « au moins » avec le nombre de voies omises (ou « inconnu »), les cinq états de l'index ont leur texte, et le bloc est absent quand la route n'existe pas.

### Corrigé
- **Infobulle d'une carte sur un appareil sans survol** : la garde de PU-G-035 testait `:hover`, faux quand le navigateur n'annonce ni survol ni pointeur (`hover: none`) ; l'infobulle ne s'affichait plus. Le pointeur est désormais suivi explicitement (armé à l'entrée, désarmé par `mouseleave` et `pointerleave`), la carte retirée ou quittée pendant le délai n'en montre toujours pas (corrige la recette du 2026-11-08).
- **Écran fantôme** (DG-02) : `findScreens` lisait `createFileRoute` dans un commentaire ; à 0 écran, le bouton « Écrans » n'est plus posé.
- **Compteurs de Travail récent alignés** (DG-03) : le badge comptait des entrées et non des cartes ; « 24 sur 41 cartes ».
- **Vue de réponse remise à zéro** (DG-04) : `go()` emportait `q:answer`, l'état de réponse périmé.
- **Colonne des cartes sans lien** (DG-12) : `separateConnectedComponents` isolait une carte sans lien.
- **Exigences lues deux fois** (DG-10) : compartiment et archive, 184 doublons ; compteurs 627/660 devenus 444/476.
- **Proposition gardée 120 s** (DG-07) : elle l'était depuis sa création, toutes visites confondues.
- **Bloc « Santé » masqué sur l'onglet Projet** (DG-15) : il ne lit que le code, pas la planification. Changement visible.
- **Git indisponible** (DG-01, PU-G-191, PU-G-003) : `/api/vf/git` lançait douze à treize commandes git en série sous une seule échéance de 5 s ; l'échéance passe à 15 s, une seule lecture à la fois (REG-D-01, décision de manager, qui étend P78-D-41 ; pas un arbitrage humain). Un git muet est dit `indisponible`, jamais `absent` ; le tiroir relance une fois seul et donne une raison en clair ; l'en-tête garde la dernière branche, marquée « non confirmée ».
- **Orphelins et durée « tenu depuis »** (DG-06, PU-G-179, PU-G-182) : `who.mjs` écartait les orphelins (`stale` valait toujours `orphan`) et la durée lisait `age_seconds` au lieu de `lease_seconds`.
- **Masque des secrets** : un secret collé à un mot (`xxxghp_…`, `key_sk-…`) est désormais masqué (3ca3cd91, témoin W24 de `test-cockpit-who.sh`) ; antérieur à la mission, il touchait tous les appelants.
- **Retenue de l'Entrée tenue** : une Entrée maintenue n'exécute plus la ligne qui vient d'être écrite au retour du focus du terminal ; la retenue se pose sur toute prise de focus (Préparer, Annuler, Abandonner, Coller, Relancer le shell, pastille du tiroir, retour d'onglet). Sécurité du double geste. Le focus sur « Annuler » du collage est gardé.
- **Libellés français** : Non classés, Demande d'origine, récent, liens, Module ; résumés sans « > » ni HTML, marqués « extrait brut ».
- **Feuille de visite lisible au téléphone avec le terminal** (PU-G-090, DG-05) : posée au-dessus de la pastille Terminal, elle se faisait recouvrir par le zoom (remonté sur une hauteur supposée) et se réduisait à 120 px, titre coupé et description sous « Passer / Suivant » ; le zoom monte maintenant jusqu'au bord haut réel de la feuille (corrige la recette du 2026-11-08).
- **Infobulle de carte fermée après une recherche** (PU-G-035, Code et Projet) : la fenêtre de recherche se refermait sous un pointeur immobile, la minuterie de 420 ms de l'ancienne carte s'achevait après le redessin et l'infobulle s'affichait sur la nouvelle vue ; la minuterie ne montre plus rien pour une carte retirée ou qui n'est plus sous le pointeur (corrige la recette du 2026-11-08).
- **Titres de la recherche de l'onglet Projet lisibles** (PU-G-050 limité à Code) : le vrai nom de fichier et le dossier à droite ne valent que sur Code ; sur Projet, où un « fichier » est une carte du planning (entrée de BACKLOG, exigence, plan), le titre lisible et le type reviennent — plus de « BACKLOG.md#formats-… », « 20-04-PLAN.md » ni « planning. » (corrige la recette du 2026-11-08).
- **Dossier à point en tête dans la recherche de l'onglet Code** : la colonne de droite (direction rtl, qui coupe un chemin long par la gauche) mettait le point à la fin (« github/scripts. ») ; son contenu est isolé en gauche-à-droite, « .github/scripts » s'affiche avec son point et la coupe par la gauche est conservée (arbitrage Samuel, AskUserQuestion session principale, 2026-11-08, consigné en § 10 du rapport GLOBAL de la recette (3f67e7aa) ; corrige la recette du 2026-11-08).
- **Onglet Équipe : la frappe ne pilote plus la carte** (PU-G-137, Q8 « Non, Projet et Code ») : sans terminal sur Équipe, `f`, `p`, `+`, `=` et `-` cadraient, ouvraient le tiroir de détail et zoomaient la carte ; ils n'y font plus rien. Projet et Code gardent leurs raccourcis ; `g` (tiroir Git) reste un raccourci de l'onglet Équipe (corrige la recette du 2026-11-08).
- **Chat du Projet : plus de coupe en plein mot dans le pied d'une exigence** (PU-G-147) : la phrase du pied et de la description se coupe au mot entier (« … puis avec le… », plus « … avec le vr… ») ; la liste « Sur ce tableau » est traitée à part (corrige la recette du 2026-11-08). Témoin : `test-cockpit-questions.sh` Q18.18.
- **Chat du Projet : la réponse « Format » répond aux formulations naturelles** (PU-G-150) : « ne sont pas comprises », « ne sont pas lues », « chiffres peut-être incomplets » déclenchent la réponse locale, sauf quand la question nomme une phase numérotée, une exigence, un plan ou une commande (elle part alors au modèle) ; la réponse parle de lignes « non lues » et de « Non lu », le mot du panneau (corrige la recette du 2026-11-08). Témoins : `test-cockpit-questions.sh` Q18.19 à Q18.21.
- **Onglet Équipe : plus de « Pas encore de description »** (PU-G-163) sur le groupe « Terminés depuis moins de 24 h (n) » (`n agents de cette session, terminés depuis moins de 24 h.`) ni sur un agent ou une session sans tâche (`Agent sans tâche annoncée · terminé`), carte et panneau (corrige la recette du 2026-11-08). Témoin : `test-cockpit-equipe.sh` EA1.6.
- **Chat du Projet : accord réel des compteurs** (L1) : « 1 bloqué », « 4 bloqués », « 1 élément bloqué », et de même pour les phases à finir, les exigences, les plans et « … et n autres », plus aucun « (s) » (arbitrage Samuel, AskUserQuestion session principale, 2026-11-08, consigné en § 10 du rapport GLOBAL de la recette (3da818fe) ; corrige la recette du 2026-11-08). Témoins : `test-cockpit-questions.sh` Q19.1 à Q19.4.
- **Chat du Projet : relances avec l'article** (L2) : « Qu'est-ce qui bloque dans la Phase 72 ? » et « … reste dans la Phase 72 ? » au lieu de « dans Phase 72 » ; un jalon garde sa forme (arbitrage Samuel, AskUserQuestion session principale, 2026-11-08, consigné en § 10 du rapport GLOBAL de la recette (3da818fe) ; corrige la recette du 2026-11-08). Témoins : `test-cockpit-questions.sh` Q19.5 et Q19.6.
- **Bloc « Maintenant » : le message « périmé » dit quoi faire** (L3) : « STATE.md semble périmé : il dit « … ». La carte fait foi ; mettez STATE.md à jour à la fin de la phase. » (arbitrage Samuel, AskUserQuestion session principale, 2026-11-08, consigné en § 10 du rapport GLOBAL de la recette (3da818fe) ; corrige la recette du 2026-11-08). Témoin : `test-cockpit-projet-graphe.sh` R1.4b.
- **Chat du Projet : aucun libellé de plan, de phase, de backlog, de seed ni de tag ne se coupe en plein mot** (PU-G-147) : `clip()` du planning est la même fonction que `clipMot`, et la copie locale de `sentence` du build l'utilise aussi (« 01-01 — Scaffolder … construction… », plus « … afi… ») (corrige la recette du 2026-11-08). Témoins : `test-cockpit-questions.sh` Q20.1 et Q20.2.
- **Chat du Projet : la réponse « Format » ne capte plus les questions sur un autre objet** (R2) : une question qui nomme une phase numérotée, une exigence, un plan ou une commande, ou qui contient un mot commençant par « lu » (« lundi »), n'est plus prise pour la question du panneau Format et part au modèle. La reconnaissance exige une frontière de mot après « lu » et « compris » (corrige la recette du 2026-11-08). Témoins : `test-cockpit-questions.sh` Q18.21.
- **Chat du Projet : la liste « Sur ce tableau » ne coupe plus en plein mot** (R5, PU-G-147) : le libellé est coupé au mot entier côté page (patch P30 du moteur vendorisé, `cutWord`), les lignes passent à la ligne au lieu de finir par une ellipse CSS, et le libellé complet reste au survol (`title`) (arbitrage Samuel, AskUserQuestion session principale, 2026-11-08, consigné en § 10 du rapport GLOBAL de la recette (1e718a4f) ; corrige la recette du 2026-11-08). Témoin : `test-cockpit-projet-visite.sh` R3.23.
- **Chat du Projet : le compteur de statuts s'accorde aussi** (M1) : « 4 bloqués », « 27 faits », « 1 bloqué » dans « Contenu : … » et les listes d'exigences (arbitrage Samuel, AskUserQuestion session principale, 2026-11-08, consigné en § 10 du rapport GLOBAL de la recette (3da818fe) ; corrige la recette du 2026-11-08). Témoin : `test-cockpit-questions.sh` Q19.7.
- **Chat du Projet : l'article s'étend aux missions** (M2) : « Qu'est-ce qui reste dans la Mission 414 ? », « … bloque dans la Mission PARTITION ? » ; un jalon garde « dans fiabilite-v1.0 » (arbitrage Samuel, AskUserQuestion session principale, 2026-11-08, consigné en § 10 du rapport GLOBAL de la recette (3f67e7aa) ; corrige la recette du 2026-11-08). Témoin : `test-cockpit-questions.sh` Q19.8 (Q19.5 et Q19.6 inchangés).
- **Chat du Projet : la commande du panneau Format et les lignes de code** (M4) : « Quelle est la commande pour corriger les lignes non comprises ? » reçoit la réponse « Format » (le panneau porte cette commande) ; « Quelles lignes de code ne sont pas comprises ? » part au modèle (décision déléguée par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée ; corrige la recette du 2026-11-08). Témoins : `test-cockpit-questions.sh` Q18.19 et Q18.21.
- **Onglet Code : un témoin pour la coupe des descriptions** (M7c) : `sentence()` du build est exportée et testée (« … avec le vr… » sur 82de0712) (décision déléguée par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée ; corrige la recette du 2026-11-08). Témoin : `test-cockpit-questions.sh` Q18.22.
- **Bloc « Maintenant » et parcours : plus de coupe en plein mot** (M7a, M7b) : la description (plus de 260 caractères) du bloc « Maintenant » se coupe au mot entier ; les lignes du parcours (« Walkthrough ») reçoivent le traitement de « Sur ce tableau » (coupe au mot côté page, passage à la ligne, libellé complet au `title`, patch P30) (M7a et M7b : décisions déléguées par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée ; pour M7b, le même traitement que « Sur ce tableau » — ce n'est pas l'arbitrage 1e718a4f, qui ne porte que sur l'ellipse de « Sur ce tableau » ; corrige la recette du 2026-11-08). Témoins : `test-cockpit-projet-visite.sh` R3.23 (parcours) et R3.25 (description).
- **Fin de visite avec le terminal : le zoom ne retombe plus sur la pastille** (revue du lot A, I-1) : après un redimensionnement pendant la visite, la règle `!important` de la visite masquait le style en ligne du zoom, l'évitement le vidait sans voir de recouvrement et, la visite finie, le zoom retombait sur la pastille Terminal jusqu'au redimensionnement suivant (390 px, `--terminal`) ; l'évitement est rejoué quand la visite s'ouvre ou se ferme (décision déléguée par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée : rejouer l'évitement à la fin de la visite ; corrige la recette du 2026-11-08). Témoins : `test-cockpit-visite-retours.sh` T8 (cinq largeurs de 390 à 1 440 px, avec et sans redimensionnement pendant la visite).
- **Feuille de détail ouverte (≤ 700 px) : le zoom n'est plus sous la feuille** (revue du lot C, I-2) : redimensionné à chaud de 1 280 à 700 px avec le panneau de détail ouvert, ou feuille ouverte à froid, le zoom (pile du téléphone) restait posé sur la hauteur de la barre de question, donc sous la feuille, alors que la pastille « Terminal » était relevée au-dessus ; il se pose maintenant comme la pastille (au-dessus de la feuille, même dérivé `min(56vh, 480px)`), surmonte la pastille (l'évitement est rejoué à l'ouverture et à la fermeture de la feuille) et se replie s'il recouvrirait le titre, comme dès 701 px (décision déléguée par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée : relevé au-dessus de la feuille, replié si le titre est recouvert ; corrige la recette du 2026-11-08). Témoins : `test-cockpit-terminal-tiroir.sh` T21.13 (n = 56 : l'exclusion « panneau fermé » est levée, panneau ouvert pendant le redimensionnement et feuille ouverte à froid) et T21.15, mutants M-ZOOM-SOUS-FEUILLE et M-REPLIE-SOUS-701-SANS-FEUILLE. Conséquence sur `test-cockpit-responsive.sh` R14.5 : un zoom replié par le titre, feuille ouverte à 390 px (parcours), ne recouvre rien ; il n'est plus tenu pour « absent » (tout autre zoom invisible l'est toujours).
- **Carte de visite : ni la pastille Terminal ni le titre recouverts dans une fenêtre basse** (revue du lot C, I-3) : de 701 à 1 440 px, jusqu'à 390 px de haut, la carte retombait sur la pastille (Code, Projet) ou sur le titre (Projet) : la colonne du zoom et de la pastille barre le bord gauche, le panneau de détail (fermé, il reste une surface de la visite) le côté droit, et aucun des deux côtés ne laissait 120 px libres. La carte peut maintenant se poser à droite de cette colonne (troisième côté, le moins favorisé) (décision déléguée par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée : placer la carte du côté libre ; la phrase « plutôt que la réduire ou la rendre défilable (la place existe) » était fausse, la carte restait à 121 px avec son texte rogné, reprise par l'entrée suivante ; corrige la recette du 2026-11-08). Témoin : `test-cockpit-visite-retours.sh` T9 (Code et Projet, six fenêtres de 701 x 390 à 1 440 x 390).
- **Carte de visite lisible dans une fenêtre basse** (passe de suivi de l'intégration, J1) : à 844 x 390 la carte restait à 121 px de haut, son texte rogné, alors que la place à droite du bloc titre était libre. Quatrième côté « titre » (à droite du bloc titre, entre lui et le panneau, borné par l'en-tête seul), coût du texte rogné dans la recherche (le titre entier et la première ligne de la description pèsent plus que le reste), description du titre repliée aussi quand le texte serait rogné, carte resserrée sous 480 px de haut (étiquette « Start here » et points masqués, marges réduites), replacement quand la hauteur du texte ou une police change. De 701 à 1 440 px, jusqu'à 390 px de haut, le texte tient sans défiler ou, faute de place, le titre est entier avec le début de la description ; la carte ne recouvre rien (décision déléguée par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée : un 4e candidat à droite du bloc titre quand la fenêtre est basse ; corrige la recette du 2026-11-08). Témoin : `test-cockpit-visite-retours.sh` T9L (Code et Projet, sept fenêtres).
- **Panneau de détail de 701 à 999 px** (PU-G-045) : il reste fermé par défaut, mais choisir une carte ou un fichier l'ouvre (souris, toucher, clavier), il se referme par le bouton « Détail » ou par Échap, et le focus revient où il était ; un rendu de plus sur la même sélection ne le rouvre pas (corrige la recette du 2026-11-08).
- **Définitions des termes Git au focus clavier** (PU-G-193, 196) : « HEAD détaché », l'indicateur ↑/↓, le titre « Worktrees » et le titre de la vue (« Le code, <branche> », « Mission… ») se montrent aussi au focus (bulle visible, atteignables par Tab, Échap la ferme sans fermer le tiroir), en plus du survol par `title` ; la même phrase reste lue par `aria-description` / `aria-label` ; le titre de la vue : décision déléguée par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée : le corriger aussi, même famille (corrige la recette du 2026-11-08).
- **Focus dans « Au travail » sous 1 280 px** (PU-G-203) : rouvrir « Au travail » replie Git et le focus va au titre du tiroir qui s'ouvre, non plus au bouton « N au travail » ; le focus survit à un redessin du flux en direct ; le tiroir Git le prenait déjà (corrige la recette du 2026-11-08).
- **« Préparer dans le terminal » visible à l'arrivée d'une proposition** (PU-G-136) : le pied du bandeau (« Prêt dans un instant », Préparer) reste collé au bas du bandeau qui défile, à 300 px comme à toute hauteur de tiroir ; la raison d'un refus se range sous lui et le défilement l'amène dans le champ ; la carte et le bandeau d'état gardent leur place (z-index posé sur eux) (corrige la recette du 2026-11-08).
- **Focus clavier visible dans le bandeau de proposition** (PU-G-136, WCAG 2.4.11, S1) : le pied collé recouvrait la case « Continuer la conversation » (et « Annuler » à 124 px) quand elles recevaient le focus au clavier ; la fenêtre de défilement du bandeau garde une réserve de la hauteur du pied, remplissage et bordure du bandeau compris (40 px, 52 px au toucher ; 32 px laissaient « Annuler » 2 à 4 px sous le pied à 124 px, F3 de la 3e passe). Témoin : deux parcours de vraies touches, Tab depuis le sélecteur de mode et Maj+Tab depuis « Préparer », à 124, 300 et 450 px, chaque arrêt nommé et mesuré, « Annuler » comprise (LB.V22, mutant M-RESERVE-PIED) (corrige la recette du 2026-11-08).
- **Raison d'un refus de lancement : commentaire corrigé et témoin** (PU-G-136, S2) : le message se range SOUS le pied collé (le commentaire disait « au-dessus ») et le défilement l'amène dans le champ ; LB.V24 le garde, son mutant (sans défilement) rougit (corrige la recette du 2026-11-08).
- **Fond opaque du pied collé gardé** (PU-G-136, S3) : LB.V23 exige un fond opaque, son mutant « sans fond » rougit (corrige la recette du 2026-11-08).
- **Consigne « Appuyez sur Entrée » visible après la préparation** (PU-G-136, seconde réserve) : une fois la commande écrite dans le terminal, la consigne reste affichée (et non plus seulement annoncée) jusqu'à Entrée dans le terminal ou jusqu'à la fin du compte à rebours de la proposition. Témoin : LB.V25, trois mutants (corrige la recette du 2026-11-08).
- **« Saisie du terminal » gardée à l'exécution** (PU-G-139, S4) : le nom du champ de saisie du vrai xterm est lu dans le navigateur (LB.V26), avec deux mutants (ligne commentée, ligne posée après l'ouverture du terminal) que l'inventaire statique ne voyait pas (corrige la recette du 2026-11-08).
- **Échap du panneau de détail garde la sélection** (PU-G-045, S7) : l'assertion « sélection gardée » rejoint R15.8 (Échap visant le corps de la page, comme au clavier) et le pilote au geste réel ; son mutant (Échap qui remonte au viewer) rougit (corrige la recette du 2026-11-08).
- **Panneau de détail de 701 à 999 px : la préférence du bureau intacte** (PU-G-045, P1) : choisir une carte ou Échap n'écrivent plus la préférence « panneau ouvert » (seul « Détail » l'écrit) : le rechargement à 768 px n'ouvre plus le panneau d'office et Échap à 768 px ne ferme plus celui du bureau à 1 440 px (corrige la recette du 2026-11-08).
- **Panneau de détail : le focus y entre par la palette** (PU-G-045, P2) : après « / », saisie et Entrée, le focus reste dans le panneau ouvert une fois le recentrage de la carte terminé (le viewer le rendait à la carte) (corrige la recette du 2026-11-08).
- **Panneau de détail : pas de réouverture par un simple rendu** (PU-G-045, P3) : la règle s'ancre sur le choix (un geste sur la carte ou dans la palette, ou une sélection qui change), plus sur une fenêtre de 800 ms : fermé par « Détail », un rendu de la même sélection ne rouvre rien, quel que soit le délai (corrige la recette du 2026-11-08).
- **Panneau de détail et tiroir Git** (PU-G-045, P4) : de 701 à 999 px, ouvrir le panneau par une sélection replie le tiroir Git, qui le recouvrait entièrement (un seul latéral à la fois, comme « Au travail » sous 1 280 px) (corrige la recette du 2026-11-08).
- **Titre de la vue : plus un arrêt de Tab sous le tiroir Git** (PU-G-193, S6) : tiroir Git ouvert, le titre masqué dessous perdait son anneau de focus et sa bulle passait par-dessus le tiroir ; il quitte l'ordre de tabulation tant que Git est ouvert et le retrouve à la fermeture. Témoin par vraies touches Tab (EK18, deux mutants) (corrige la recette du 2026-11-08).
- **Tiroir « Au travail » : branche morte retirée** (PU-G-203, S8) : la branche « Git vient de se replier, le focus va au bouton » n'était atteinte dans aucun scénario (le gabarit du tiroir pose toujours son titre) ; EK16 complet inchangé (corrige la recette du 2026-11-08).
- **Panneau de détail et tiroir Git, règle symétrique** (PU-G-045, P4 bis) : de 701 à 999 px la dernière surface ouverte l'emporte ; ouvrir Git (touche g, ligne ou ouvreur) pendant que le panneau est ouvert replie le panneau, la sélection est gardée, la préférence du bureau n'est pas écrite, et le panneau ne se rouvre pas à la fermeture de Git (« Détail » ou une nouvelle sélection le rouvrent). Témoin R15c.6 au geste réel, mutant R15c.m-p4b (corrige la recette du 2026-11-08).
- **Panneau de détail : un glisser ne le rouvre plus** (PU-G-045, F1) : le geste « posé sur le graphe » restait armé quand il n'aboutissait à aucune sélection (glisser sur le fond, pan, pincement) et le rendu suivant rouvrait le panneau fermé par « Détail ». Sur la carte, le choix est l'évènement en cours à l'émission (le clic, ou l'Entrée / Espace qui la choisit) ; seul le geste de la palette, qui choisit après le recentrage, reste armé jusqu'au premier évènement du panneau. Aucun délai. Témoin R15c.7 (glisser à la souris réelle, au doigt réel, pincement, puis rendu : six fois fermé ; un clic réel rouvre), mutant R15c.m-f1 (corrige la recette du 2026-11-08).
- **Panneau de détail et tiroir Git : tous les chemins** (PU-G-045, F5) : de 701 à 999 px, « la dernière surface ouverte l'emporte » vaut aussi pour « Détail » (clic, clavier) : Git, ouvert, se replie quand le panneau s'ouvre, au lieu de le laisser dessous. La règle se tient à l'ouverture elle-même ; la préférence n'est écrite que par « Détail ». Témoin R15c.8 (le panneau est au sommet, jamais Git), mutant R15c.m-f5 (corrige la recette du 2026-11-08).
- **Consigne « Appuyez sur Entrée » : une Entrée tenue ne la retire plus** (PU-G-136, F2) : seule une Entrée fraîche dans le terminal la retire ; les répétitions d'une touche tenue, que la retenue du client avale, n'exécutent rien et la laissent. Témoin LB.V25b (autoRepeat), mutant M-CONSIGNE-TENUE (corrige la recette du 2026-11-08).
- **Consigne « Appuyez sur Entrée » : remplacée par une proposition ou une carte, et au-dessus du bandeau d'état** (PU-G-136, F4 et F6b) : une nouvelle proposition ou une carte (« Serveur arrêté ») remplacent la consigne (deux gardes qui n'avaient pas de témoin) ; la consigne prend la marge du bandeau d'état fixe de 44 px, comme la proposition, au lieu de passer dessous. Témoin LB.V25b, trois mutants (M-PROPOSITION-GARDE-CONSIGNE, M-CARTE-GARDE-CONSIGNE, M-CONSIGNE-SOUS-ETAT) (corrige la recette du 2026-11-08).
- **Titre de la vue : un arrêt de Tab seulement s'il porte une définition** (PU-G-193, F6a) : un dépôt « indisponible » retire la définition du titre ; au changement de classe suivant du corps, le titre redevenait un arrêt de Tab muet. Le tabindex ne revient plus que sur une définition courante. Témoin H9.1f, mutant M-TABINDEX-DEFINITION (corrige la recette du 2026-11-08).
- **Saisie du terminal en français** (PU-G-139, a11y) : le champ de saisie du terminal s'annonçait « Terminal input » à chaque entrée ; il dit « Saisie du terminal » (et la phrase « sortie trop abondante » de la bibliothèque est traduite). L'inventaire du chrome français voit désormais les phrases d'interface de la bibliothèque xterm, hors pages servies (`bibliothequeNonTraitee`, test-cockpit-chrome-fr.sh F15) (corrige la recette du 2026-11-08).
- **Carte de visite : le côté « titre » est réservé aux fenêtres basses** (innerHeight ≤ 480, la borne de la règle de contenu de la carte) : aux tailles normales (1 440 x 900, 1 366 x 768, 1 280 x 720, 1 100 x 700, 1 024 x 768, 901 x 800) la carte retrouve la place d'avant J1, au lieu de passer à droite du titre (M-A, T10) ; décision déléguée par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée : côté « titre » seulement quand la fenêtre est basse (corrige la recette du 2026-11-08).
- **Carte de visite sans moteur de questions : elle recouvre l'avis plutôt que le titre** : sans `claude` (poste neuf, CI) l'avis « Nécessite le CLI Claude Code » allonge la barre de question et la carte recouvrait le titre à 701 et 760 px de large sur 390 px de haut ; l'avis, qui revient à la fin de la visite, compte dix fois moins dans le placement (T9N, T9S) ; décision déléguée par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée : la carte recouvre l'avis plutôt que le titre (corrige la recette du 2026-11-08).
- **Titre du panneau, définitions au focus et arrivée par lien, quand les polices sont prêtes avant les extensions** : sous Linux (CI), la page se dessinait avant que les scripts du cockpit soient en place : le titre du panneau de droite disait le nom du worktree (« wt-a », « wt-a — Projet ») au lieu du dépôt principal, et le titre de la vue ne montrait pas sa définition au focus clavier. Le premier dessin attend maintenant que ces scripts soient posés, quel que soit le moment où les polices sont prêtes ; la réécriture du titre déjà posé, qu'un premier correctif avait ajoutée dans le script de l'en-tête Git, est retirée (une seule cause, un seul mécanisme). Témoins H7.1b (titre du panneau) et D18.4b (définition du titre au focus), polices prêtes reproduites sur tout poste ; l'arrivée par un lien profond `#r=` n'était pas cassée : le témoin H7.1c la garde dans le nouvel ordre (mutant M-ARRIVER) (corrige la recette du 2026-11-08).

### Corrigé — audit du cockpit, lot 0 (2026-11-11)
- **Un agent non fini reste affiché** tant que sa session vit, avec « outil en cours depuis N » tiré de l'appel d'outil sans résultat ; le silence n'exclut plus un agent avant 1 800 s ; `vf-signal` suit (AUDC-D1).
- **Une session au repos reste listée** avec un état lu et non deviné : occupée, au repos, vous attend, close. « Close » veut dire absente d'une liste officielle lue avec succès (garde de 180 s, agents vivants) ; liste illisible : les transcripts font foi (AUDC-D2).
- **« À surveiller » et « commande en cours depuis 15 min » deviennent atteignables** : l'âge est recalculé dans la page, plus figé entre deux poussées, et un test traverse le collecteur réel (AUDC-D3).
- **Un worker actif sous un manager terminé est nommé « orphelin »** au lieu de rester rangé dans « Terminés » ; la ligne de régie et « Demander l'arrêt » restent à la Phase 73 (AUDC-D4).
- **La mission d'un agent est retrouvée sous les deux nommages de plans** (`*.dag.json` et `dag-*.json`) ; le registre du verrou et le nœud dans le mandat restent à la Phase 79 (AUDC-D5).
- **« New session » n'est plus pris pour un renommage** : seul un nom choisi s'affiche comme titre de session (AUDC-D6).
- **Pas d'intertitre « Mandat » vide pour une session** : il ne s'affiche que s'il y a un mandat à lire (AUDC-D7).
- **Le transcript réduit est un seul fil, ordonné et daté** : messages et outils entrelacés avec leur heure ; schéma `cockpit-transcript@2`. Le lecteur large reste à la Phase 74 (AUDC-D8).
- **Onglet Équipe : le titre dit ce qui est montré** (« N agents actifs » au lieu de « Aucune mission en cours ») et la santé, qui contredisait l'onglet Code, n'y est plus affichée ; la régie reste à la Phase 73 (AUDC-M3).
- **Un seul flux d'événements par page** : `reload` passe par `/api/vf/events`, la requête d'état ne reste plus sans réponse avec trois onglets ouverts. Le partage entre onglets reste à la Phase 79 ; une sixième page ne charge toujours pas (AUDC-H1).
- **Serveur moins sourd** : un seul appel au verrou par cycle, planning lu une fois, aucune collecte tant qu'aucun client n'est connecté. Lectures asynchrones et cache restent à la Phase 79 (AUDC-H2).
- **Le serveur ne s'arrête ni ne se remplace plus sans trace** : journal daté avec le motif d'arrêt, verrou entre deux lanceurs, une relance à options et code identiques garde le serveur, une relance qui change une option ou dont le code a changé le remplace en l'écrivant au journal ; toute requête authentifiée compte comme activité, et l'arrêt sur inactivité part de la fermeture du dernier flux. Deux propositions de versement : le journal dit qu'un terminal ouvert retient l'arrêt, un serveur déjà à l'écoute sur le port du lab est repéré avant d'en lancer un second. L'empreinte ne couvre que `serve.mjs` ; `stop` et `status` ignorent un serveur orphelin (BACKLOG) ; le port n'est pas comparé (AUDC-H3).
- **La traduction ne réécrit plus les données du lab** : titres et descriptions de cartes, panneau de détail, listes, recherche, infobulles et fil d'Ariane gardent leur texte ; le repli d'un lien reste traduit, les noms de cartes d'une réponse ne le sont pas. Traduire au point d'émission reste à la Phase 79 (AUDC-H4).
- **Une coupure du serveur se voit en 5 s** : pastille « Direct coupé » à 5 s, bannière à 15 s qui se retire seule au retour ; la pastille d'une attente en cours ne masque plus la coupure ; le libellé masqué entre 701 et 1 639 px reste voulu (P70-D-22). Une coupure sans fermeture de connexion n'est pas détectée (BACKLOG) (AUDC-M9).
- **Un test ne saute plus sa moitié navigateur en silence en CI** : Chrome est exigé au runner et toute suite qui force l'absence de Chrome est classée ; deux scénarios neufs couvrent trois onglets et deux lanceurs. Le Chrome du runner reste à confirmer au premier run CI ; le socle de test partagé reste à la Phase 79 (AUDC-AM7).
- **« Demander » ne dépasse pas deux exécutions à la fois** : délai global, réponse 429 au-delà, et un changement de plan ne contourne plus ce plafond (AUDC-B-02).
- **Les pages sans jeton refusent une requête inter-sites hors des routes d'API**, et la page Équipe est mémorisée au lieu d'être reconstruite à chaque requête ; une requête du même site reste acceptée (AUDC-B-03).
- **Terminal : la vraie cause est dite, et la session se termine** : un onglet ouvert à la main après l'expiration de l'amorce à usage unique de 60 s le dit, et l'action « Terminer » met fin au shell. La pastille expliquée sans `--terminal` reste à la Phase 80 (AUDC-M10).
- **Un indicateur apparaît tout de suite à l'ouverture d'un résultat de recherche** dans un niveau chargé, avant le calcul de la mise en page, pour une navigation de l'utilisateur et jamais pour un redessin en direct. La mise en page en worker reste à la Phase 79 (AUDC-M7).
- **Un seul anneau de focus**, y compris sur le champ de question, avec `aria-current` sur l'onglet courant et une zone `<main>` sur les trois pages (AUDC-X4).
- **Mouvement réduit respecté** : plus de fondu de plongée ni d'animation en boucle ; les repères utiles (contour, anneau d'attente) restent en forme statique (AUDC-X6).
- **Un seul format de titre d'onglet** : « <Onglet> · <nom du lab> » sur les trois pages. Les onglets sans rechargement restent à la Phase 80 (AUDC-X7).

### Corrigé — audit du cockpit, lot 0 bis (2026-11-11)
- **Le tiroir du terminal redescend après une proposition** (arbitrage Samuel, AskUserQuestion session principale, 2026-11-11 : « Redescendre ensuite (Recommandé) ») : il monte toujours pour montrer le bandeau, puis reprend la hauteur d'avant quand le bandeau disparaît — « Annuler », lancement, expiration ou proposition effacée côté serveur. Une hauteur réglée par l'utilisateur pendant le bandeau (souris, clavier, double-clic, fenêtre) n'est jamais écrasée ; une proposition qui en remplace une autre ne fait pas oublier la hauteur d'origine ; la hauteur mémorisée n'est jamais touchée. À la fin du terminal, le bandeau reste affiché et le tiroir reste rehaussé. Q le dit à la page par un message fixe de plus, `retrait`, dans la liste fermée (décisions de détail : décision déléguée par Samuel (message session principale, 2026-11-08), option recommandée). Suites : `test-cockpit-lancer-bandeau.sh` (LB.R0 à LB.R7), `test-cockpit-terminal-tiroir.sh` (TH.20 à TH.27, TP.2c) ; `assert_eq` de ces deux suites refuse désormais un appel qui ne reçoit pas exactement trois arguments (AUDC-M11, 234c9b97).
- **La traduction ne touche plus trois restes de données du lab** : le nom accessible d'une carte atteinte au clavier, une description de carte qui contient un mot du glossaire, et le gabarit du moteur « N files in <chemin>/ » d'une carte dossier, désormais traduit en « N fichiers dans <chemin>/ » (chemin intact), reconnu par l'identité de l'item décrit et jamais par la forme du texte. Limite : un repli de lien égal mot pour mot à une description du lab reste traduit (préexistant). Décisions de détail : décision déléguée par Samuel (message session principale, 2026-11-08), option recommandée. Suite : `test-cockpit-fr-donnees.sh` (D7.1 à D7.9) (AUDC-H4, b16c57fc).

### Modifié
- **`test-cockpit-projet.sh` découpée en trois suites** (arbitrage Samuel, AskUserQuestion session principale, 2026-11-07 : « Oui, découper projet ») pour tenir la durée d'un job de CI (la suite seule dépassait 16 à 25 min) : `test-cockpit-projet-graphe.sh` (moteur, parseurs, P1 à P9, P10.1, P10.2, P10.4, P10.5), `test-cockpit-projet-visite.sh` (le bloc Chrome : O4, O5, O6.5 à O6.19, R3.13 à R3.22 ; « SUITE SAUTÉE » sans navigateur) et `test-cockpit-projet-croissance.sh` (P10.3, le mutant le plus long). Socle commun sourcé `projet-commun.sh` (hors du motif `test-*.sh`) et harnais de croissance en un seul fichier versionné `projet-croissance.mjs` ; même nombre d'assertions et mêmes neuf mutants qu'avant, répartis.
- **Aides « mesurer une fois posé » des sondes Chrome** (`stabiliser`, `attendreValeur`, `attendreEtStabiliser`, `positionPosee` dans `chrome-session.mjs`) et suite neuve `test-cockpit-sondes-stables.sh` qui les éprouve (partie pure, partie Chrome, mutants) : les lectures des suites Chrome se prennent une fois la valeur posée, jamais après une pause fixe.
- **Q1 « Icônes dans le menu ⋯ »** : le menu « ⋯ » monte de 700 à 999 px (amende P70-D-01).
- **Limites consignées au BACKLOG** : états « annulée/expirée/remplacée » du lancement, état « bloqué » sans source, titres de santé à variables, 40-tour.js à 298 lignes (seuil 300) — voir `.planning/BACKLOG.md`.
- **Zone basse de 701 à 1 279 px : le zoom en rangée au bord gauche** (PU-G-021 ; arbitrage Samuel, AskUserQuestion session principale, 2026-11-08 : « La zone basse sous 1 280 px ») : la pile verticale en haut à droite laisse place à la rangée de 1 280 px et plus, au bord `--edge`, au-dessus de la pastille « Terminal » et de la barre de question (qui remontent chacune au-dessus de ce qu'elles recouvrent, y compris sans pastille) ; sous 701 px la pile du téléphone reste (P70-D-09), désormais à `--edge` et non à 8 px. Le cockpit lancé sans `--terminal` (donc sans pastille) pose lui aussi le zoom au-dessus de la barre (`--vf-ask-bas`, hauteur de la barre relue). Suites : `test-cockpit-terminal-tiroir.sh` (T21.9), `test-cockpit-responsive.sh` (R14.4, R17.2 : positions attendues mises à jour ; R1, R2, R3, R8, R9 et D39.6 gardent « aucune superposition » sans terminal). (corrige la recette du 2026-11-08)
- **Zone basse : la pastille « Terminal » au bord `--edge` et large comme le zoom** (PU-G-021 ; « Pastille large comme le zoom », arbitrage Samuel, AskUserQuestion session principale, 2026-11-06 ; mission : arbitrage Samuel, AskUserQuestion session principale, 2026-11-08 : « La zone basse sous 1 280 px ») : de 701 à 1 279 px la pastille prend la largeur du zoom, désormais en rangée comme elle (101,6 contre 52 ou 42 px avant) ; sous 701 px elle passe de 8 px à `--edge` ; la largeur de la pastille y reste celle du libellé, le zoom étant la pile du téléphone (P70-D-09). Suite : `test-cockpit-terminal-tiroir.sh` (T21.10). (corrige la recette du 2026-11-08)
- **Zone basse : la barre de question au même bord gauche que le zoom et la pastille** (PU-G-021 ; « Barre au même bord gauche », arbitrage Samuel, AskUserQuestion session principale, 2026-11-06 ; mission : arbitrage Samuel, AskUserQuestion session principale, 2026-11-08 : « La zone basse sous 1 280 px ») : sous 701 px la barre passe de 8 px à `--edge` (largeur de la fenêtre moins deux fois 16) ; de 701 à 1 279 px elle y était déjà ; dès 1 280 px elle part à droite de la colonne du zoom (voir la ligne de correction ci-dessous). Sa hauteur est de 40 px à la souris dès 1 000 px (46 px au toucher) ; sous 1 000 px elle garde ses cibles de 44 px et l'invite entière sur sa ligne (92 px sur deux rangées, tranché au § 10 du rapport GLOBAL). Suite : `test-cockpit-terminal-tiroir.sh` (T21.11). (corrige la recette du 2026-11-08)
- **Zone basse : barre à droite de la colonne dès 1 280 px, bas à `--edge` sous 701 px, un seul retrait du champ** (C-R1 : arbitrage Samuel, AskUserQuestion session principale, 2026-11-08, « À droite de la colonne (Recommandé) », consigné en § 10 du rapport GLOBAL de la recette (70bf5046) ; C-R2, C-R3 et C-R4 : décisions déléguées par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée — elles ne relèvent ni de 574c8b6f ni de 70bf5046) : (C-R1) dès 1 280 px la barre part juste à droite de la colonne zoom/pastille, écart `--sp-8` (x = 138 à 1 280 et à 1 440 px, au lieu de 160 et 174 : elle n'est plus centrée dans la carte) ; la disposition de 1 000 à 1 279 px ne change pas ; (C-R2) sous 701 px le bas de la barre, de la pastille et de la pile du zoom est à `--edge` (16) et non 8, la feuille de détail et le tiroir gardent 8 ; (C-R3) à la souris (au toucher l'écart est de 3 px), la pastille garde son centre sur celui de la barre dès 1 280 px (demande de Samuel du 2026-11-06 ; garde de l'axe commun : T21.12, T20.8 ne garde que ses 32 px) : son pied est donc à 20 px du bas, celui de la barre à 16, écart inhérent à leurs hauteurs de 32 et 40 px ; (C-R4) le retrait intérieur gauche du champ vaut 16 px à toutes les largeurs (12 sous 701 px avant : l'invite sautait de 4 px). Suite : `test-cockpit-terminal-tiroir.sh` (T21.11 étendu, T21.12, mutants M-BARRE-CENTREE, M-BAS-A-8, M-RETRAIT-A-12). (corrige la recette du 2026-11-08)
- **Zone basse : le zoom se replie plutôt que de recouvrir le titre ou la carte de la visite** (décision déléguée par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée : le zoom se replie) : de 701 à 1 440 px, dans une fenêtre basse (jusqu'à 390 px de haut) avec le tiroir du terminal ouvert (titre recouvert, mesuré dès 701 × 420, 844 × 390, 1 000 × 420, 1 279 × 450, 1 440 × 390) ou pendant la visite (carte recouvrant le zoom), le zoom se replie (`data-vf-replie`) tant que le recouvrement dure ; il reste au clavier (+, − et f) et à la souris (Ctrl+molette) ou au toucher (pincement) ; « 0 » n'est lié à aucune action. Il reste replié pendant toute la visite (la carte se replace autour de lui : sans cela il clignoterait) ; la pastille et lui se replacent à chaque repli et dépli. Défaut présent dès 1 280 px sur la base, étendu par ce lot. Suite : `test-cockpit-terminal-tiroir.sh` (T21.15, mutant M-ZOOM-JAMAIS-REPLIE). (corrige la recette du 2026-11-08)
- **Témoin : la réserve de défilement du pied sous pointer: coarse** (J7, revue du lot B) : `test-cockpit-lancer-bandeau.sh` LB.V22c rejoue les parcours Tab et Maj+Tab de LB.V22 sous l'émulation CDP du toucher (témoin : `matchMedia('(pointer: coarse)')` est vrai) ; le mutant « règle pointer: coarse vidée » (M-RESERVE-PIED-TACTILE) la fait rougir (décision déléguée par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée : un témoin sous pointer: coarse réel).
- **Palette : un geste qui ne choisit rien n'arme plus la réouverture du panneau** (J6, revue du lot B ; 701 à 999 px) : « Détail » ferme le panneau, la palette s'ouvre, une saisie sans résultat, Entrée, Échap : le geste restait armé jusqu'au prochain évènement `panel` et un rendu rouvrait le panneau. Le geste de la palette n'est armé que s'il choisit un résultat (Entrée avec un résultat actif, clic sur un résultat) (décision déléguée par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée : corriger, pas d'inscription au BACKLOG ; corrige la recette du 2026-11-08). Témoin : `test-cockpit-responsive.sh` R15c.9, mutant R15c.m-j6.
- **Témoin : la coupe d'un chemin long par la gauche est mesurée** (passe de suivi de l'intégration, J3) : `test-cockpit-moteur-carte.sh` K19.5 — un dossier long (plus de 200 px) est ajouté au lab, le bord droit du chemin coïncide avec celui de la colonne et son début est masqué (K19.4 ne lisait que le style calculé). Mutants : `direction: ltr` (K19.4 et K19.5 rougissent) et `overflow: visible` (K19.5 seul rougit) (décision déléguée par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée : mesurer la coupe réelle ; corrige la recette du 2026-11-08).
- **Témoin : le zoom n'est pas replié à tort sous 701 px** (passe de suivi de l'intégration, J2) : `test-cockpit-responsive.sh` R14.6 — à 390 px, feuille de détail ouverte, visite fermée et titre court, le zoom relevé au-dessus de la feuille reste visible (R14.5 acceptait « aucun » pour tout repli par le titre). Mutant « toujours replier quand la feuille est ouverte » : R14.6 rougit seul (décision déléguée par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée : un témoin dédié ; corrige la recette du 2026-11-08).
- **Zone basse : les témoins couvrent la zone basse en vie, pas seulement à l'état initial** (décision déléguée par Samuel (message session principale, 2026-11-08, consignée en § 10 du rapport GLOBAL, 599a42a5), option recommandée : témoins étendus) : redimensionnement à chaud (1 280 → 1 000 → 700 → 1 280, même résultat qu'un chargement à froid), panneau de détail ouvert à 768 px, tiroir ouvert, tactile à 1 024 px, Code et Projet ; ni le zoom ni la pastille ne recouvrent la barre, le panneau, le tiroir ni l'un l'autre. Suite : `test-cockpit-terminal-tiroir.sh` (T21.13, T21.14, mutant M-EVITER-BAS-PERSISTE, que T21.9 à T21.12 laissaient vert). (corrige la recette du 2026-11-08)

### Sécurité — audit du cockpit, lot 0 (2026-11-11)
- **« Demander » n'accepte que les sessions que ce serveur a rendues** : un identifiant de session d'une autre origine est refusé, la portée de la reprise ne s'élargit plus à toute session du lab (AUDC-A-01).
- **Le confinement au lab est par défaut** : les liens du lab qui sortent de sa racine ne sont suivis ni à l'assemblage, ni à l'export, ni par les lecteurs ; les en-têtes et routes git, le dossier git et le dossier commun doivent être réels et confinés, aucun lien sortant ne subsiste sous les dossiers git, et les alternates, un `core.worktree` étranger et les inclusions de configuration sont refusés. Ligne **partielle** : certains chemins restent jugés sur leur forme lexicale alors que git les résout physiquement ; la suite est la première vague de la Phase 79 (AUDC-A-02).
- **Une lecture du cockpit n'exécute plus aucun programme désigné par la configuration d'un dépôt** : les options de configuration du dépôt qui désignent un programme ou ouvrent le réseau ne sont plus honorées pendant une lecture passive d'un lab piégé. Même famille qu'AUDC-A-03, qui reste à la Phase 79. Décision déléguée par Samuel (message session principale, 2026-11-08), option recommandée (AUDC-A-04).
- **Un worktree déclaré par un lab n'élargit plus « qui est au travail »** : le contrôle de lien retour du tiroir Git s'applique aussi aux arbres, aux sessions et au transcript réduit (AUDC-B-01).
- **L'export n'emporte plus les métadonnées VibeFlow par défaut** : titres et chemins de plans, dépôt, worktree et branche en sont retirés quel que soit le choix d'export. Les métadonnées des dépôts imbriqués viennent d'une clé du moteur amont : limite consignée (AUDC-B-04).
- **Cinq durcissements** : `<` échappé dans une version injectée, jeton comparé en temps constant, variable de dossier de scripts héritée non crue, citation shell vérifiée sous fish (par modèle de la documentation, non installé), `CLAUDE_EFFORT` et `CLAUDE_PID` retirés de l'environnement du terminal (AUDC-B-06).

### Sécurité — audit du cockpit, lot 0 bis (2026-11-11)
- **L'ouverture du terminal par le lanceur ne tombe plus sur un refus (AUDC-B-03 bis)** : la page de redirection du lanceur est un fichier local ; son saut vers le cockpit part toujours en requête inter-sites (Sec-Fetch-Site cross-site, Mode navigate, Dest document, mesuré dans Chrome sans tête sur le chemin réel, Firefox : en-têtes seulement), que la règle du lot 0 (B-03) refusait (403, clé non consommée, « le terminal ne s'est pas ouvert »). Seule exception : GET sur la page Projet, navigation de premier niveau, qui porte un **secret d'ouverture** (`?o=`) distinct de la clé, écrit par le lanceur dans un fichier 0600 à côté d'elle, jamais dans l'argv ; comparé en temps constant, à usage unique, valide seulement tant que la clé est armée et dans sa fenêtre de 60 s (il meurt avec elle). Une page d'un autre site, qui ignore ce secret, n'obtient ni la page ni l'effet d'état qu'un chargement de la page Projet peut avoir (remontée du terminal, changement de propriétaire). « Armée » = exactement ce que l'échange de la clé accepterait : une seule fonction de lecture partagée (fichier ordinaire, 0600, du compte, sans lien, non vide, 128 octets au plus, ni expiré ni daté du futur). Ce qui reste ouvert : pendant la fenêtre de 60 s, une page d'un autre site qui sonde la page Projet par `frames.length` apprend seulement si une clé est armée (oracle d'armement, sans effet) ; avec `--no-open` la clé est armée 60 s sans consommateur. Limites : Safari non mesuré ; `Sec-Fetch-Site` comparé par égalité stricte à `cross-site` (antérieur, un navigateur qui n'envoie pas l'en-tête n'est pas filtré). Suite neuve `test-cockpit-amorce-navigateur.sh` : chemin réel dans le navigateur (en-têtes assertés), 32 cas de requêtes, 14 mutants ; le prédicat « dossier » est un cas sans mutant (équivalent : la lecture d'un dossier échoue de toute façon).
- **Le mode de lancement retenu ne vit plus dans le dossier du lab** (arbitrage Samuel, AskUserQuestion session principale, 2026-11-11 : « Le ranger hors du projet (Recommandé) » ; amende P72-D-20 dans cette seule mesure) : un lab reçu ne peut plus apporter de présélection du mode. Le dernier mode choisi est gardé dans le dossier d'état du poste, projet par projet (`${XDG_CACHE_HOME:-~/.cache}/vibeflow/cockpit-mode/<empreinte du lab>/terminal-mode`, convention des autres états du poste ; surcharge `VF_COCKPIT_MODE_DIR` pour les tests), dossiers 0700 et fichier 0600 contrôlés, et survit toujours aux relances. Il n'est servi qu'à l'origine du terminal, jamais lu ni écrit par la page Projet, relu contre la liste fermée (`default` sinon). Le support n'est jamais accepté sous la racine du lab, jugé par identité de dossier et non par la forme du chemin. L'ancien fichier du lab n'est plus jamais lu, sans migration, et reste en place. Limite dite : un renommage concurrent par le même compte entre le dernier contrôle et l'écriture reste possible ; le lab ne relit jamais ce support. Suite : `test-cockpit-lancer-mode.sh` (dont une preuve générative à graine fixe) ; les cinq suites qui font accepter un lancement à un vrai terminal isolent ce dossier (AUDC-B-05, 9b58a6c6).

### Phase 74 — l'équipe dans le temps : frise, fiche d'agent, coût (onglet Équipe)
Aucun bump de version à ce stade (un seul bump pour la vague, à la jointure). Exigences TEMP-01 à TEMP-12 ; décisions P74-D-01 à P74-D-56.
- **Frise** derrière une bascule « Régie » / « Frise » : une voie par session ou agent sur 1 h 30, 6 h ou 24 h (jamais plus de 24 h), lectures « Horloge » et « Événements », voies nombreuses repliées, courbe « Agents au travail », bandeau « Dépôt » (commits par branche, un clic ouvre le tiroir Git). Lue sur `GET /api/vf/frise`, en mémoire.
- **Fiche d'un agent** plein cadre (nom, « Lire le rapport », voie de la frise) : faits, mandat à la demande, fil daté filtrable (Messages, Outils, Erreurs), markdown fermé rendu en nœuds DOM (jamais un lien actif). Le champ facultatif `echec: true` d'une ligne d'outil du fil réduit (`cockpit-transcript@2`) vient de `is_error`, apparié par identifiant d'appel exact.
- **Coût** en jetons et en durées sur la fenêtre, par agent, mission ou étage ; un message de l'API écrit sur plusieurs lignes est compté une fois ; rien n'est estimé, aucun montant.
- **Relecture au curseur** : repère au clavier, au pointeur et au toucher, encart « À cet instant », fichiers à l'instant lus sous plafond, « Voir sur la carte » (couche exclusive `relecture` du canal de marques de la 75).
- **Retraits** : le lecteur de repli de la régie et l'export de transcript qui le servait (contrat P73-C2) ; la fiche est le seul lecteur du fil. Le détail qui s'ouvrait sous une ligne de la régie est retiré aussi : la fiche annule l'ouverture, il n'était plus atteignable. Ses champs (nœud, phase, branche, arbre, identifiant court, fichiers modifiés, lancement depuis la carte) se lisent tous dans la fiche, y compris au clavier ; la ligne de la régie ne se déplie plus (plus de `aria-expanded` sur le nom, plus d'Échap de repli), le nom ouvre la fiche.
- **Bornes** (`test-cockpit-frise-bornes.sh`) : routes en GET seul derrière Host, Origin et jeton ; `{ seq, at, sig }` seuls dans le flux, clés `doing`, `mandat`, `messages`, `outils`, `fil` refusées à toute profondeur ; ni frise, ni fiche, ni fil dans l'export ; aucune requête hors `127.0.0.1` ; la dernière commande nulle part ; chaîne XSS étendue (donnée piégée, rendu en texte sous la CSP, témoin C0 sur copie vulnérable) ; champs lus déclarés au contrat de forme (bloquant) ; une ligne `AJOUT` de `VENDORED.txt` par module `ui/74-vf-*.js`, en ordre. Dix mutants sur copie du module, chacun rougit sa sonde.
- **Suites** : `test-cockpit-frise-modele.sh`, `-fiche-texte.sh`, `-frise-vue.sh`, `-fiche.sh`, `-frise-curseur.sh`, `-frise-cout.sh`, `-equipe-retraits.sh`, `-repli-retrait.sh`, `-frise-bornes.sh`, inscrites au partage de la CI.
- **Limites dites** : 24 h ; aucune action sur une session ; nœuds et titres de mission piégés joués par la fiche (`test-cockpit-fiche.sh` P14), pas par la chaîne sur serveur réel.

### Retiré — Phase 77 (77-02)
- **La prose du STATE sous « Maintenant » (77-02, SYNT-09)** : `meta.vf` ne recopie plus `last_activity_desc` ; la synthèse datée la remplace (un ajout, un retrait).

### Ajouté — Phase 79
- **Collecte hors boucle et instantané** (SOCL-13) : le lab est collecté dans un fil à part, le dernier instantané se lit en mémoire ; champ facultatif `collecte` de la route d'état (`etat`, `derniereA`, `dureeMs`, `mode`, `clients`).
- **Index incrémental** (SOCL-12 ; AUDC-Q2) : `vibeflow/cockpit-index@1`, privé au serveur, fenêtre de 24 h, ni texte ni cible ; bloc `claudeCode.index` du contrat.
- **Routes `state`, `frise`, `graphe` et `projet.json`** (SOCL-16, SOCL-17, SOCL-19) : `GET /api/vf/state`, `GET /api/vf/frise` (`?champs=cibles`), `GET /api/vf/graphe?onglet=code|projet|equipe` (`ETag`, 304) ; table de routes, réponse gardée commune et table d'annotateurs du graphe Code (SOCL-06).
- **Événements `vie`, `etat`, `frise` et `graphe`, verrous projetés** (SOCL-13, SOCL-16, SOCL-17, SOCL-19) : au seul changement de signature ; `frise` au plus une fois par tour de collecte.
- **Flux partagé entre onglets** (SOCL-18 ; P79-D-14) : `VF_FLUX`, élection par Web Locks, relais par `BroadcastChannel`, repli un flux par page, veille de 45 s.
- **Coquille, magasin et mise en page en worker** (SOCL-20, SOCL-21, SOCL-22) : un document du module aux adresses `/`, `/project.html` et `/equipe.html`, scripts sous `/_vf/` ; `VF_COQUILLE`, `VF_ETAT` (huit clés), worker `elk-fil.js` avec repli en ligne.
- **Serveur lancé depuis le module, confinement remesuré** (SOCL-07, SOCL-08, SOCL-09 ; P79-D-09, P79-D-10) : identité `serve.mjs` + `--sortie=` exact, empreinte sur tout le code évalué, `79-MESURE-claude-p.md`.
- **Résolution physique unique, pilotes de git vidés** (SOCL-10, SOCL-11).
- **Traduction au point d'émission et cliquet de 160 colonnes** (SOCL-14, SOCL-15) : `t('texte anglais')`, porte `vf-cockpit-fr-sources.mjs`, `colonnes-cliquet.mjs`.
- **Témoin d'export** (SOCL-23), **aide des suites** `socle-serveur.sh` (SOCL-02), **correspondance de motifs à coût borné** `lib/vf-glob.mjs` (SOCL-26).
- **Registre archivé et plan de mission publié côté `conductor`** (SOCL-03, SOCL-04, SOCL-05) : voir le CHANGELOG de `conductor`.
- **Routes d'agent lues dans la table des agents du fil** (SOCL-27) : `transcript` et `doing`, corps `inconnu`.
- **Gate de cohérence des chiffres documentés** (SOCL-25 ; P79-D-27) : section V12 de `test-cockpit-vendor.sh` et aide `doc-chiffres.sh` ; huit chiffres du README comparés au code.

### Modifié — Phase 79
- **Forme du payload `lock` et de `hello.lock`** (SOCL-13, A15) : `{ seq, at, verrous }` au lieu du payload brut ; `hello` attend la première collecte, 5 s au plus.
- **Frise** (A43, A45, A47, A48) : segment `attend-humain`, cibles par arbre, bornes de 500 voies par réponse et de 120 caractères par cible, `cibles.tronque`, `voiesOmises`.
- **`vf-signal` lit la route d'état** (SOCL-16) : repli sur sa collecte locale sans serveur reconnu.
- **Politique de contenu** (P79-D-15 amendé par A40) : `script-src` et `worker-src` restreints au préfixe `/_vf/` du module, jamais `'self'`, jamais `blob:`.
- **`?lang=en` rend le texte source** (P79-D-16, P79-D-24) ; les messages du serveur restent en français (A43).
- **Route de transcript sur la règle de chemin unique** (SOCL-17, A23) ; routes `transcript` et `doing` lues dans la table des agents du fil (SOCL-27).
- **Facultatifs de `cockpit-who@2`** (`sortisSilence`, `finMotif`) ; type du module « skill + scripts + moteur (fork de floorplan) » ; version mineure du module.

### Retiré — Phase 79
- L'appareil de patchs du moteur : dossier amont, outil de resynchronisation, journal de patchs et contrôles V6, V7, V9.4 (SOCL-01 ; P79-D-07) ; remplacé par le fork assumé et V10.
- Les copies de code et de contrat dans la sortie du lab (SOCL-07) ; remplacées par le module lancé en place.
- Le service statique de la sortie, la lecture de `index.html`, `pageCsp`, `sendPage` et `sendParties` (A41) ; remplacés par la coquille et la liste fermée de `/_vf/`.
- La réécriture de `project.html` par le direct (SOCL-19) ; remplacée par la route `graphe` et `projet.json`.
- L'observateur global de traduction (SOCL-14) ; remplacé par la traduction à l'émission.
- Six modules de code navigateur sérialisé (SOCL-15) ; remplacés par des fichiers du moteur lus comme texte.
- Trois observateurs de réparation de la page (SOCL-21) ; remplacés par le magasin et `SC.on('panel', …)`.
- Cinq lignes de lancement de suites dupliquées (SOCL-02) ; remplacées par l'aide commune.
- La collecte synchrone dans le direct (SOCL-13) ; remplacée par le fil de collecte.
- La collecte par requête des routes `transcript` et `doing` (SOCL-27) ; remplacée par la table des agents du fil.
- Le payload brut du verrou dans le flux (SOCL-13) ; remplacé par la projection en liste blanche.
- La seconde règle de chemin du transcript (`cheminDuLab`, SOCL-17) ; remplacée par la règle unique.
- ELK sur le fil principal comme seule voie (SOCL-22) ; remplacé par le worker, avec repli en ligne.
- La regex comme moteur de correspondance des motifs du moteur (SOCL-26) ; remplacée par `lib/vf-glob.mjs`.
- Le repli lexical de `real()` et les sous-commandes filtrantes de git (SOCL-10, SOCL-11) ; remplacés par la résolution physique et les pilotes vidés.
- Le titre `## Non publié`, le type « moteur vendorisé » de `module.json` et la phrase de l'ancien paragraphe qui écartait tout bump de version (SOCL-25).

### Sécurité — Phase 79
- **Code évalué depuis la sortie, contrat lu de la sortie** : garde = le serveur et le contrat viennent du module, le lanceur refuse un module sous la sortie ou sous `.vibeflow/` ; témoins : `test-cockpit-confinement.sh`, `test-cockpit-coquille.sh`. Limite dite : en pose projet le module vit sous `.claude/` du lab.
- **Scripts de page** : garde = liste fermée de `/_vf/` calculée au démarrage, politique de contenu au préfixe ; témoins : `test-cockpit-coquille.sh`.
- **Résolution de chemin et pilotes de git** : garde = résolution physique complète (échec = dehors), pilotes vidés ; témoins : `test-cockpit-git-env.sh`, `test-cockpit-git-e2e.sh`.
- **Index non fiable à la lecture** : garde = relu sous bornes et validé, jamais servi ni exporté ; témoin : `test-cockpit-index.sh`.
- **Worker et politique de contenu** : garde = `worker-src` au préfixe, politique propre au worker ; témoin : `test-cockpit-mise-en-page.sh`.
- **Fork du moteur** : garde = origine, licence MIT et sentinelle dans `VENDORED.txt` ; témoin : V10 de `test-cockpit-vendor.sh`.

### Limites — Phase 79
- **Chemins** (A38) : la route d'état sert des chemins absolus de forme inchangée, comme `hello`.
- **Flux** (A43) : `127.0.0.1` et `localhost` sont deux origines, donc deux flux ; messages du serveur en français sous `?lang=en` ; réponse de la frise bornée à 500 voies.
- **Worktrees** (A46) : un nom de worktree n'est pas unique ; la dernière action de `who` est inchangée ; un worktree prouvé compte comme le lab (A45, arbitrage Samuel, AskUserQuestion session principale, 2026-11-11).
- **Instantané** (A47) : jusqu'à 2 000 voies gardées en mémoire, dites par `tronque` ; les bornes de la frise ne sont pas comparées au code par V12, qui garde huit chiffres.
- **Cibles, export, mise en page** : cibles en mémoire seulement, export qui lit encore `index.html` (A41), calcul de mise en page sans garde-temps, avertissement de repli visible en console seulement, paquet de mise en page chargé deux fois, polices en ligne.
- **Page** : lecteurs de `vf-who` et de `vf-git:signal` non convertis au magasin ; observateurs conservés faute d'événement du moteur.
- **Serveur** : PID et port non liés, module à chemin avec une espace non reconnu, une seule version de Claude Code mesurée, branche d'identité de l'ancienne forme de ligne de commande à retirer à la version suivante.
- **Journal par hook** : il n'y en a pas dans cette version, parce que l'état officiel de Claude Code montre déjà une session bloquée sur une permission (sonde S0 de la Phase 79, Claude Code 2.1.322, 2026-11-11) ; une session `kind: background` publie `state` et non `status`, à rouvrir si une version cesse de publier `waiting` ou `blocked`.
- **Windows** : `vf-signal` se replie en silence sur sa collecte locale, faute d'identité stricte.

### Ajouté — Phase 80
Phase 80 « Trois onglets, trois formes » (FORM-01 à FORM-18, compartiment fiabilité) : pas de release (ADR-073, gel des publications), la version du module reste v1.5.0, aucune route posée (P80-D-26), aucun quatrième onglet. Registre des décisions plus bas.
- **Canevas au clavier** (80-01, FORM-01, P80-D-10, P80-D-36) : le canevas se parcourt au clavier (une carte, flèches, Entrée, Espace, Échap), chaque carte est nommée pour un lecteur d'écran.
- **Pile unique de surcouches** (80-02, FORM-02, P80-D-11, P80-D-34) : `VF_SURCOUCHES`, piège Tab, `inert` sur les frères d'une modale, focus rendu à l'ouvreur, Échap consommé par la surcouche fermée ; les trois listes « surcouche ouverte » recopiées sont remplacées (retrait 4).
- **Projet en couloirs** (80-03, 80-04, FORM-06, FORM-07, P80-D-01, P80-D-02, P80-D-03, P80-D-04, P80-D-06, P80-D-28, P80-D-29, P80-D-43) : Projet se lit en quatre couloirs par état, un bloc par jalon, le graphe reste à la demande ; le nœud de phase porte `avancement` et `exigences`, l'élément de plan sa `vague` (champs optionnels de `cockpit-project@1`).
- **Liste triable et phase en détail** (80-07, FORM-08, P80-D-05, P80-D-39, P80-D-47, P80-D-51) : Projet se lit aussi en liste triable ; dans une phase, plans par vague et exigences ; touche `v`, forme retenue par lab et par largeur.
- **Backlog, Graines, Releases en liste** (P80-D-07) : une liste sous les couloirs remplace les vignettes (retrait 2).
- **Coin bas-droit** (80-05, FORM-10, FORM-12, P80-D-16, P80-D-18) : minicarte, ligne d'état (branche, direct, heure) et repères « N cartes par là » en bas à droite de la carte.
- **Un seul « Retour »** (80-08, P80-D-30, P80-D-33) : le panneau de Projet a un seul Retour, qui dit où il ramène (pile de 32 sélections, nœuds et panneaux sur mesure).
- **Cadrage et zoom** (80-09, 80-12, FORM-14, P80-D-12, P80-D-17, P80-D-45) : une seule formule de cadrage pour « Ajuster », l'en-tête Git et la visite, nourrie par le champ de lecture ; le zoom `+`/`-` est centré sur la carte sélectionnée et revient exactement ; aucun raccourci ne part depuis un champ de saisie ; la touche `C` cadre d'un geste la carte sélectionnée et ses voisins du niveau, sans nouvelle mise en page et sans descendre sous la taille de lecture, sans jamais prendre la copie (⌘C), la saisie ni l'onglet Équipe.
- **Onglets sans rechargement** (80-10, FORM-16, P80-D-22, P80-D-42, P80-D-37) : changer d'onglet ne recharge plus la page ; Précédent et Suivant marchent, le focus, le titre, le zoom, la sélection et le tiroir Git suivent ; `VF_ONGLETS.aller(nom)` offre aux autres écrans un changement d'onglet attendu jusqu'à son premier rendu.
- **Lien de vue** (80-13, FORM-15, P80-D-21) : le lien de la barre d'adresse rend la vue (conteneur, sélection, zoom `z`, tiroir Git `git=1`) ; l'état des tiroirs (Git, « Au travail ») survit au changement d'onglet et au rechargement (mémoire de session au nom du lab), sans prendre le focus ; un lien forgé est borné.
- **Palette de commandes et aide des raccourcis** (80-14, 80-15, FORM-13, P80-D-13, P80-D-14, P80-D-32, P80-D-40) : la recherche (`/`, ⌘K) devient une palette de commandes (vues, actions, onglets, phases et agents des autres onglets), au clavier, avec ses rôles ARIA ; `>` ne garde que les actions ; aucune action n'envoie rien ; un registre unique des raccourcis (`window.VF_RACCOURCIS`) nourrit la palette et l'aide ; `?` ouvre l'aide des raccourcis, filtrée par onglet. Les deux portent la ligne « Le terminal s'active avec --terminal » (P80-D-55, 80-14), sans pastille, sans port, sans route.
- **Tiroir Git** (80-06, FORM-13, P80-D-19) : rangées paginées (« Afficher 100 de plus »), worktrees repliés, détail d'un commit dans un volet bas, largeur réglable au clavier, entrée publique `VFGitTiroir.ouvrirSur(sha)` pour la Phase 74.
- **Jetons d'état et finitions** (80-16, 80-17, P80-D-20, P80-D-31, P80-D-46) : glyphe « En cours » lisible en thème clair (3,84:1), carte active claire sur la surface, cartes estompées lisibles avec leur pastille pleine ; disclosures et sélecteurs dessinés comme le cockpit (plus de triangle ni de menu du système), chiffres tabulaires dans les phrases, pastilles du menu « ⋯ » aux teintes du bureau ; `DESIGN.md` à jour avec ses mesures.
- **Vocabulaire du planning** (80-11, FORM-09, P80-D-08, P80-D-35) : le panneau de Projet dit Plan, Exigence, Dans la phase, Statut, Vague, Exigences couvertes ; plus de « Élément », « module » ni « Mentions » sur Projet.
- **Onglet en échec dit et rejouable** (80-21) : quand un onglet ne se charge pas, le cockpit le dit (« Lecture impossible ») et propose « Réessayer » ; au premier chargement dans une vue dédiée, ensuite par une annonce, la palette de commandes et la ligne d'état ; l'onglet affiché ne bouge pas.
- **Suites neuves** (P80-D-24, P80-D-25) : `test-cockpit-clavier-canevas.sh`, `-surcouches.sh`, `-projet-champs.sh`, `-couloirs.sh`, `-coin.sh`, `-git-pagination.sh`, `-projet-liste.sh`, `-panneau-retour.sh`, `-zoom-garde.sh`, `-onglets.sh`, `-projet-vocabulaire.sh`, `-cadrer.sh`, `-lien-vue.sh`, `-palette.sh`, `-aide.sh`, `-jetons.sh`, `-finitions.sh`, `-sante-fr.sh`, `-entete.sh`, `-echec-onglet.sh`, `-neutre.sh` (tous préfixés `test-cockpit`).

### Modifié — Phase 80
- **Fin de FORM-18, cinq réouvertures** (80-14, 80-19, 80-20) : titre de vue dans sa zone, en-tête en trois groupes libellés, ouvreur Git dessiné à 36 px avec un appui de 44 px, constats de Santé en français, ligne « Le terminal s'active avec --terminal ». Chacune a sa suite verte (`test-cockpit-entete.sh`, `test-cockpit-sante-fr.sh`, FI2.3, H4.1, suites d'aide et de palette) et sa trace du rouge.
- **Titre de vue et en-tête** (80-20, P80-D-52, P80-D-53, P80-D-56) : le bloc de titre a sa zone (aucune carte dessinée ni cliquable dessous), l'en-tête se range en trois groupes libellés dès 1 280 px, le fil d'Ariane a un chevron, Parcours, Travail récent et « au travail » ont des icônes justes, l'ouvreur Git est dessiné comme ses voisins avec une zone d'appui de 44 px.
- **Santé en français à la source** (80-19, P80-D-54) : les constats du panneau (titres, détails, notes, invites de correction) sont écrits en français dans le collecteur, noms propres gardés, introduction inchangée ; sous `?lang=en` les constats restent en français.
- **Attribut neutre du terminal** : les extensions de la page lisent l'attribut neutre `data-vf-flottant` posé par le terminal, plus une forme ; le tiroir Git se replace à l'arrivée de la pastille.
- **Idiome A51 sur les extensions de Projet, du coin et du tiroir Git** (P80-D-59, P80-D-60) : une réévaluation remplace l'inscription au lieu de l'empiler ; feuille, nœuds et écouteurs retirés avec l'onglet ; ouverture du volet Git idempotente.

### Retiré — Phase 80
- **Retrait 1** : le canevas n'est plus la vue par défaut de Projet (compensé par les couloirs, P80-D-02).
- **Retrait 2** : les vignettes Backlog, Graines et Releases (compensées par une liste, P80-D-07).
- **Retrait 3** : les trois copies de la formule de cadrage (`76-vf-git-entete.js`, `40-tour.js`, formule d'origine) ramenées à une seule (P80-D-09, P80-D-38).
- **Retrait 4** : les trois listes « surcouche ouverte » recopiées (`02-vf-telephone.js`, `73-vf-tiroir-travail.js`, `77-vf-git-tiroir.js`) ramenées à une pile unique (P80-D-11).

### Méthode — Phase 80
- Écritures d'assemblage réservées à 80-18 (compteur des README, table du partage CI, ce CHANGELOG) : P80-D-23, P80-D-24, P80-D-25, P80-D-26, P80-D-27, P80-D-41, P80-D-48, P80-D-49, P80-D-57, P80-D-58. Lecture seule et bornes : aucune route, aucune lecture réseau neuve (P80-D-26).
- Règles de la 79 reprises : lignes `AJOUT` de `VENDORED.txt`, plafonds de 299 lignes et de 160 colonnes, initialisation par onglet (A30, A34 à A44, A51 à A53).

### Décisions — Phase 80
- Décision déléguée par Samuel (message session principale, 2026-11-08), option recommandée : P80-D-01, P80-D-02, P80-D-03, P80-D-04, P80-D-05, P80-D-06, P80-D-07, P80-D-08, P80-D-09, P80-D-10, P80-D-11, P80-D-12, P80-D-13, P80-D-14, P80-D-15, P80-D-16, P80-D-17, P80-D-18, P80-D-19, P80-D-20, P80-D-21, P80-D-22, P80-D-23, P80-D-24, P80-D-25, P80-D-26, P80-D-27, P80-D-28, P80-D-29, P80-D-30, P80-D-31, P80-D-32, P80-D-33, P80-D-34, P80-D-35, P80-D-36, P80-D-37, P80-D-38, P80-D-39, P80-D-40, P80-D-41, P80-D-42, P80-D-43, P80-D-44, P80-D-45, P80-D-46, P80-D-47, P80-D-48, P80-D-49, P80-D-50, P80-D-51 (révise P80-D-47 : la règle de touches est celle de P80-D-51), P80-D-57, P80-D-58, P80-D-59, P80-D-60.
- P80-D-52 : arbitrage Samuel, AskUserQuestion session principale, 2026-11-11, « Zone réservée (Recommandé) » (titre de vue dans une zone à lui).
- P80-D-53 : arbitrage Samuel, AskUserQuestion session principale, 2026-11-11, « Trois groupes libellés (Recommandé) » (en-tête au-delà de 1 280 px).
- P80-D-54 : arbitrage Samuel, AskUserQuestion session principale, 2026-11-11, « Traduire les constats (Recommandé) » (Santé en français).
- P80-D-55 : arbitrage Samuel, AskUserQuestion session principale, 2026-11-11, « Une ligne dans l'aide (Recommandé) » (« Le terminal s'active avec --terminal »).
- P80-D-56 : arbitrage Samuel, AskUserQuestion session principale, 2026-11-11, « 36 visibles, 44 d'appui (Recommandé) » (ouvreur Git).
- FORM-18 close : les cinq points sont livrés et prouvés (P80-D-57).

## v1.4.0 — 2026-11-06 — non publié

Phase 78 « Git dans le cockpit » (jalon vibeflow-v2.0, compartiment fiabilité) : nouvelle capacité, version mineure. Arbitrages de Samuel : P78-D-01 à P78-D-10 (arbitrage Samuel, AskUserQuestion session principale, 2026-11-05 ; P78-D-10 au second tour, même canal et même date), P78-D-20, P78-D-21 et P78-D-25 (arbitrage Samuel, AskUserQuestion session principale, 2026-11-05, troisième tour) ; puis P78-D-34 (ratification), P78-D-36, P78-D-37 et P78-D-39 (arbitrage Samuel, AskUserQuestion session principale, 2026-11-06 : « Valider le seuil (Recommandé) », « Garder le plafond (Recommandé) », « Garder tel quel (Recommandé) », « Recherche à 152 px (Recommandé) »). Les décisions techniques du manager portent leur propre préfixe.

### Ajouté
- **En-tête Git** (P78-D-01, P78-D-02, P78-D-03) : le titre est le nom du dossier du dépôt principal sur Code, Projet et Équipe (dans un worktree, « vibeflow-os », pas « phase-78 ») ; une seconde ligne dit la branche et, hors de l'arbre principal, le worktree ; le bloc de vue dit ce que montre la vue au lieu de répéter le nom du projet. Branche détachée en texte neutre (P78-D-35, jetons figés de la 71.5 : arbitrage Samuel, AskUserQuestion session principale, 2026-11-05).
- **Tiroir Git en lecture seule** (P78-D-04, P78-D-05, P78-D-06, P78-D-10) : tiroir vertical à gauche, ouvert au clic sur la seconde ligne et par la touche `g` ; graphe en couloirs des branches locales, des branches distantes déjà connues et des worktrees (jamais de `fetch`), détail d'un commit sans diff, état de chaque worktree, tags, stash, auteurs et activité ; commandes exactes à copier (P78-D-07, P78-D-14), jamais exécutées par le cockpit. Ouvreur : seconde ligne, icône de 44 px de 701 à 1279 px (P78-D-20, P78-D-34), entrée « Historique Git » du menu « ⋯ » sous 700 px (P78-D-30).
- **Routes GET** (P78-D-13) : `/api/vf/git`, `/api/vf/git/entete`, `/api/vf/git/commit?sha=`, `/api/vf/git/worktrees`, derrière les contrôles Host, Origin et jeton existants ; aucune route non GET ajoutée par la phase (405 sinon). Schémas `vibeflow/cockpit-git@1`, `-entete@1`, `-commit@1`, `-worktrees@1` dans `vf-cockpit-interface.json`.
- **Signal** (P78-D-15, P78-D-23) : événement `git` sur le flux en direct, calculé dans le filet de 5 s sur une signature bon marché (refs, worktrees, index) ; le tiroir ouvert relit une fois par rafale, sans polling.
- **Lecture des worktrees non bloquante** (P78-D-32 : décision du manager de reprise, 2026-11-06) : `GET /api/vf/git/worktrees` passe en asynchrone, le flux SSE et le terminal ne gèlent plus (~1,2 s synchrones mesurées sur ce dépôt).
- **Pastilles d'état des worktrees en texte neutre** (P78-D-33) : glyphe et mot, sans fond teinté ni couleur d'état (jetons figés de la 71.5, arbitrage Samuel, AskUserQuestion session principale, 2026-11-05).
- **Seconde ligne masquée sous 1280 px** (P78-D-34) : sur la délégation de P78-D-19 (« sauf avis contraire du juge de design »), la critique du 2026-11-06 la mesure illisible de 1000 à 1279 px ; l'icône de 44 px la remplace de 701 à 1279 px. Seuil ratifié par Samuel (« Valider le seuil (Recommandé) », arbitrage Samuel, AskUserQuestion session principale, 2026-11-06), sans retour en arrière.
- **Lecture du graphe et détail d'un commit non bloquants** (P78-D-41, étend P78-D-32 : décision du manager de reprise, 2026-11-06) : `GET /api/vf/git` et `GET /api/vf/git/commit` passent en asynchrone (362 ms de boucle gelée mesurés sur ce dépôt, jusqu'à 5 s sur un git muet).
- **Seconde ligne plafonnée à 220 px** (P78-D-36, arbitrage Samuel, AskUserQuestion session principale, 2026-11-06) : le texte complet reste dans l'infobulle, le titre de l'onglet Code et le tiroir. **« g » découvert au survol ou au focus** (P78-D-37, arbitrage Samuel, AskUserQuestion session principale, 2026-11-06) : ligne sobre au repos.
- **Plancher de la recherche à 152 px** (P78-D-39, amende P70-D-16 : arbitrage Samuel, AskUserQuestion session principale, 2026-11-06) : de 1000 à 1279 px et seulement avec Git, texte d'invite plus court ; 200 px partout ailleurs et sans Git.
- **Libellé « Par branche — avance sur la base »** (P78-D-40 : décision du manager de reprise, 2026-11-06) : plus de fenêtre de 30 jours, la section montre la date de la pointe et l'avance sur la base.
- **Correctifs de la revue de delta et de la recette du 2026-11-06** : `avance` inconnu (null) s'affiche « — » avec le libellé « avance inconnue », jamais « 0 commit » (ni « ↑0 » sur un worktree) ; `GET /api/vf/git/entete` et la lecture de la branche de base des worktrees passent en asynchrone (aucune route du tiroir Git ne lance de git synchrone, P78-D-41 étendue à l'en-tête et à la base ; le filet de 5 s, `whoNow` et le signal, garde ses lectures existantes) ; l'export `ILLISIBLE` n'a plus de drapeau `g` (plus d'alternance de `.test`) ; l'en-tête relit la branche réelle une fois au chargement de chaque onglet et le bloc de vue Code la cite (P78-D-43 ; plus de branche périmée après un `git switch`) ; écart visible autour du point médian de la seconde ligne ; barres d'activité des auteurs en texte neutre ; contrastes d'au moins 4,5:1 (« Aucune commande proposée », pilules, touche « g ») ; une seule région vive dans le tiroir et coche le temps du « Copiée ».
- **Dépôt sans branche de base** (P78-D-42, précise P78-D-11 et P78-D-23) : sans `main` ni `origin/HEAD`, le graphe est rendu sans comptes d'avance, au lieu de « indisponible ».
- **Suites** : `test-cockpit-git-e2e.sh` (serveur réel, page en Chrome CDP : B1 à B5, mutants de jonction M-ROUTE, M-SIGNAL, M-OUVREUR, captures pour le juge de design), volet git C0g à C4g de `test-cockpit-chaine-xss.sh`.

### Sécurité
- **Environnement git unique** (P78-D-21, P78-D-22, P78-D-25) : tous les appels git du socle passent par `envGit` / `shBorne` : variables `GIT_*` héritées retirées, `core.fsmonitor=false`, `GIT_OPTIONAL_LOCKS=0`, `--no-ext-diff --no-textconv --no-show-signature`, aucun filtre déclaré par le dépôt exécuté (la mention « approximatif : filtres du dépôt non exécutés » le dit). Corrige la faille préexistante de `vf-cockpit-who.mjs` (`status --porcelain` qui exécutait un filtre du dépôt) et étend la protection à `vf-cockpit-arbres.mjs`, `vf-cockpit-planning.mjs` et `vf-cockpit-paths.mjs` (arbitrage Samuel, AskUserQuestion session principale, 2026-11-05, « Corriger avant la release »).
- **Moteur vendorisé fermé par défaut** (P78-D-25) : patch P27 de `scripts/lib/common.mjs` : `git()` ne lit rien sans `VF_COCKPIT_GIT_DURCI=1`. Un moteur lancé à la main hors de l'assemblage n'a donc plus de liste git (documenté au README).
- **Commandes à copier** (P78-D-14, P78-D-27, P78-D-29) : un nom de branche hostile ne produit jamais une commande qui fait autre chose que celle affichée ; aucune commande si le nom est masqué, ni pour `-` et `@`.
- **Chaîne XSS étendue aux données git** (P78-D-17) : un nom de branche, un message de commit, un auteur ou un stash hostiles n'aboutissent à rien ; chaque maillon (rendu en `textContent`, CSP, garde du moteur) casse la chaîne seul.

- **Worktree « non vérifié »** (P78-D-38 : décision du manager de reprise, 2026-11-06) : un worktree dont le lien retour n'est pas celui du dépôt lu n'est jamais lu (`status` non lancé) ; champ `verifie` ajouté aux entrées de `/api/vf/git` et `/api/vf/git/worktrees`, comptes et commande `cd` à `null`.
- **Durcissements de l'audit en lecture du 2026-11-06 (A1 à A8)** :
  - A1 : plus de troncature de la liste des filtres déclarés ; au-delà de 256 filtres, ou liste illisible, `status`, `diff`, `ls-files` et `stash` ne sont pas lancés (refus fail-closed, comptes « inconnus »).
  - A2 : `--ignore-submodules=all` sur tout `status` et tout `diff` (l'état modifié d'un sous-module n'est plus compté).
  - A3 : vérification du lien retour de chaque worktree avant lecture (P78-D-38).
  - A4 : `detailCommit` asynchrone, échéance globale de 8 s, sortie bornée à 16 Mio, détection de renommages bornée ; un délai rend `indisponible`, jamais « commit-inconnu ».
  - A5 : `signatureGit` asynchrone, échéance de tick de 2 s, jamais deux ticks en vol, retrait après un git muet.
  - A6 : `--` ajouté à toutes les lectures qui passent une révision.
  - A7 : garde E6 de `test-cockpit-git-env.sh` en liste blanche des importeurs de `child_process`, balayage récursif de `plugin/cockpit/`.
  - A8 : `\p{Cf}` neutralise les caractères de formatage invisibles (U+200B, bidi, U+FEFF, U+00AD, etc.) dans les noms affichés ; les noms accentués gardent leur commande.
  - Revue de delta (2026-11-06) : **fermeture du moteur** : quand la liste des filtres déclarés est illisible ou dépasse 256 filtres, le moteur vendorisé est lancé sans `VF_COCKPIT_GIT_DURCI` (donc sans git), le résumé de l'assemblage dit « git du moteur fermé (cause) » et l'assemblage rend le champ `gitFerme` ; **contrat `worktrees` nullable** : `modifies`, `nonSuivis`, `propre`, `avance`, `retard`, `avanceOrigin`, `retardOrigin` et `commande` valent `null` quand la valeur est inconnue (worktree non vérifié, lecture en échec), et la page les affiche comme inconnus, jamais « 0 » ; **classe `\p{Cf}` étendue à la carte Équipe** (libellés de mission) : mêmes points de code refusés que les noms de branche, sans espace laissé (parité testée sur U+0000 à U+10FFFF).

### Modifié
- **Attribution des sous-agents au worktree** (P78-D-26 : décision d'ordonnancement de la session principale, 2026-11-05) : `byActivity` de `vf-cockpit-who.mjs` retient le dernier worktree cité sur l'ensemble des appels de l'agent, au lieu de la seule dernière ligne du transcript.
- **Retiré** (P78-D-09) : la liste « Repositories » de l'onglet Code et les suffixes « — Projet » / « — Équipe » du titre.

Phase 72 : lancer du travail depuis les cartes du cockpit (jalon vibeflow-v2.0, compartiment fiabilité), avec `--terminal` seulement. Un clic sur une carte propose, le terminal dispose : rien ne s'exécute sans un geste dans le terminal. Numéro de version recalculé à la fusion (P71-PL-12) : mineure suivante de la v1.3.3 de `origin/main`. Les gestes de release racine (version, tag, release GitHub) restent humains.

Décisions : arbitrage Samuel, AskUserQuestion session principale Claude Code, 2026-11-05, pour P72-D-01 à P72-D-07 (Q2, mode de permission, réponse libre mot pour mot : « choix + hérité don bypass ») ; décisions d'ordonnancement de la session principale pour P72-D-08 ; décisions du manager (vf-dev-manager, 2026-11-05) pour P72-D-09 à P72-D-19 ; arbitrage Samuel, AskUserQuestion session principale Claude Code, 2026-11-06, pour P72-D-20 (« Fichier du lab (Recommandé) »), P72-D-21 (« Geste humain exigé (Recommandé) ») et P72-D-22 (« Garder, risque écrit (Recommandé) »).

### Ajouté — Lancer du travail depuis les cartes (Phase 72)
- **Cartes** (LANC-01, LANC-02) : action principale selon l'état de la phase et menu des autres verbes sur les cartes de phase et de mission. Sans `--terminal` : aucun bouton, aucune route `POST`, aucun script ajouté, politique de contenu identique (P72-D-17).
- **Route et canal** (LANC-03, LANC-04) : `POST /api/vf/lancer` (`Host`, `Origin` exacte, jeton en temps constant, JSON borné, schéma fermé) ; proposition transmise par l'IPC du serveur au processus du terminal ; liste des cibles calculée par le serveur depuis le disque.
- **Gabarit et double geste** (LANC-05 à LANC-07) : ligne fermée `claude --session-id '<uuid>' -n '<nom>' [--permission-mode '<mode>'] '/vf-dev <intention>'`, alphabet revalidé par l'assistant PTY ; bouton armé après 1 s ; ligne écrite sans retour chariot, terminal au repos seulement ; refus `ecriture` (410) quand la ligne n'a pas pu être écrite.
- **Pré-vols** (LANC-08) : bloquants et avertissements de P72-D-06 ; emplacement « travail non commité » inactif (P72-D-07, Phase 78).
- **Mode de permission** (LANC-09) : `default`, `acceptEdits`, `plan` et « hérité du poste » (aucun drapeau) ; le dernier mode choisi est présélectionné, gardé dans un fichier du lab tenu par le processus du terminal (P72-D-02bis, P72-D-20).
- **Suivi** (LANC-10) : identifiant de session généré, carte « lancée » rattachée à l'onglet Équipe.
- **Continuer le chat** (LANC-11) : case décochée par défaut, reprise par `claude -r '<uuid>' --fork-session` ; sonde A5 verte sur Claude Code 2.1.318 ; geste humain exigé pour retenir l'identifiant (P72-D-21) ; résiduel d'un script de la page Projet accepté et écrit au README (P72-D-22).
- **Suites** (LANC-12) : `test-cockpit-lancer-gabarit.sh`, `-cibles.sh`, `-post.sh`, `-q.sh`, `-ui.sh`, `-suivi.sh`, `-bandeau.sh`, `-serveur.sh`, `-processus.sh`, `-pty.sh`, `-xss.sh`, `-bout-en-bout.sh`, `-chat.sh`, `-mode.sh`.

Parseurs tolérants du planning et diagnostic des lignes non comprises (constat du lab portfolio, 2026-11-05 : « **Depends on :** Phase 02 (…) » ne donnait aucun lien dans le graphe Projet). Arbitrage : Samuel, AskUserQuestion en session principale, 2026-11-05 — hotfix et chantier de fond traités ensemble, release minor.

### Corrigé — dépendances (hotfix)
- `**Depends on :**` (espace, U+00A0 ou U+202F avant « : »), deux-points dans le gras ou dehors, gras ou non, puce « - », casse, `Dépend de` / `Dépendance(s)` / `Dependency` / `Dependencies` / `Depends` : lus. Les coupures existantes (« · », champ gras suivant, « La Phase 68 en dépend ») sont intactes. Valeur portée par les puces qui suivent : lue.

### Ajouté — normalisation partagée (`vf-cockpit-formats.mjs`, module pur)
- Une grammaire commune à la lecture (`vf-cockpit-planning.mjs`) et au diagnostic (`vf-cockpit-drift.mjs`) : titres de phase (`##`, `###`, `####`, `Phase N:`, `Phase N :`, `Phase N —`, 01 = 1, décimales, gras autour du titre), cases `[ ]` `[x]` `[X]` avec puces `-` `*` `+`, `Goal` / `Objectif` / `Objective`, exigences `**REQ-01**:` `**REQ-01:**` `REQ-01:`, statut STATE normalisé (« In Progress » → `in_progress`), `current_phase` entre guillemets ou « Phase 2 », CRLF et BOM.
- La case « - [x] Phase 3 - Trois » ou « **Phase 2 — Deux** » (tiret au lieu des deux-points) est lue, état coché compris (arbitrage Samuel, AskUserQuestion session principale, 2026-11-06).
- **Limite assumée** : la tolérance des titres est large (`##` à `####`, tiret) ; un intertitre de prose « ### Phase N — … » est donc lu comme une phase (arbitrage Samuel, AskUserQuestion session principale, 2026-11-06).
- Un nom de case vide reste vide (« - [ ] Phase 1: » puis « - [ ] Phase 2: B » donnent deux phases) ; BACKLOG.md, seeds et plans en CRLF/BOM sont lus comme en LF ; `## Phase N: …` posé sur la dernière ligne d'un ROADMAP sans saut de ligne final est désormais lu (changement voulu, auparavant ignoré).
- Coût linéaire : toutes les regex lues sur le planning (titres, cases, dépendances, Goal, exigences, jalons, STATE, BACKLOG, objectif de plan) restent linéaires en la longueur de la ligne, y compris les suites de 100 000 caractères pathologiques (lecture et diagnostic) ; un test de croissance générique (44 formes, 21 caractères dont U+2028/U+2029, lecture, diagnostic et graphe Projet) en garde la classe. Les puces qui suivent un « Depends on » vide se lisent avec ou sans ligne vide ; une dépendance répétée ne donne qu'un lien. STATE.md en CRLF/BOM est lu comme en LF (jalons-absents).

### Ajouté — diagnostic « lignes non comprises »
- Règle `ligne-non-comprise` (niveau « ignoré », une par ligne, jamais de correctif proposé ; « Depends on Phase 3 » sans deux-points est signalée, jamais lue ; un mot-clé collé à un trait d'union comme « goal-backward » n'est pas un champ) dans `vf-cockpit-drift.mjs` : une ligne qui ressemble à un champ lu (titre de phase, Goal, Depends on, case d'exigence, `current_phase`) sans qu'aucun lecteur la reconnaisse. Prose libre, tables, plans et blocs de code ne sont jamais signalés.
- Sortie du build : « N ligne(s) non comprise(s) du planning : fichier:ligne … », au premier assemblage et à chaque `build --rebuild`. Panneau « Lignes du planning non comprises » dans l'interface (20 premières lignes, fichier:ligne sans coupure et extrait). Le cockpit n'écrit toujours rien dans `.planning/`.
- Suites : `test-cockpit-projet.sh` P8 (matrice générée de 1052 variantes, P9 corrections de revue, P10 croissance générique de 2712 cas (ratio 2N/N, lecture et diagnostic), mutants), `test-cockpit-assemblage.sh` A6.

## v1.3.4 — 2026-11-06 — non publié

Phase 71.5 : réexamen du design system du cockpit (espacements, couleurs, onglet « Au travail »). Mission de `vf-design-manager`, registre `P71.5-D-xx` dans `71.5-CONTEXT.md`. Demande d'origine : Samuel, session principale Claude Code, 2026-11-05. Les gestes de release racine (version, tag, release GitHub) restent humains : cette entrée part avec la release groupée après les Phases 72 et 78.

### Changé — grille d'espacement fermée et jetons (D-01 à D-11)
- **Échelle fermée « 8 avec demi-pas »** : 2, 4, 6, 8, 12, 16, 20, 24, 32 (`--sp-*`) et sept jetons sémantiques (`--edge`, `--inset-panel`, `--gap-section`, `--inset-card`, `--inset-box`, `--inset-row`, `--inset-pill`) ; exceptions en liste fermée. Appliquée à la coque, aux cartes du moteur, aux pages Projet et Équipe, au tiroir du terminal, à la visite guidée.
- **Valeurs tranchées** : panneaux à 20 sur leurs quatre bords (D-02), cartes à 16 avec un gap de 8 (D-03), titre de vue au bord à 16 (D-04), rail des onglets à 4 px (D-05), gouttière du graphe à 24 avec `GUTTER = 24` (D-09). Délégués à la session principale par Samuel : arbitrage Samuel, AskUserQuestion, session principale, 2026-11-05 (« choisi »).
- **Pastille « Terminal »** : elle ne recouvre plus la barre de question ni la feuille de détail (D-06, décision d'ordonnancement, pas un arbitrage). Défaut existant laissé au backlog : cartes du téléphone trop larges (D-10).

### Changé — jeu de couleurs « pastel lumineux » et règles anti-slop (D-18 à D-30)
- **Jeu de couleurs** : retour à Graphite, les palettes A2 et B2 étant rejetées (D-12) ; teintes d'état « pastel lumineux » (D-27, arbitrage Samuel, AskUserQuestion, session principale, 2026-11-05, réponse définitive « (d) Pastel lumineux ») ; jaune sombre appliqué tel que choisi, `#ffe08a` (D-30) ; `--ok` et `--recent` fusionnés (D-26). Aucun jeton supprimé ni renommé : `--ok`, `--ok-bg`, `--warn-sheet` restent des alias (D-29).
- **Anti-slop** (D-18 à D-28, mêmes canal et date) : plus de liserés ni de bordures colorés, plus de bandeau coloré du message principal ; pastille de statut sans fond (glyphe coloré, mot neutre) ; « à recetter » en glyphe et mot propres ; barres neutres sauf « en cours » ; carte bloquée en symbole et mot seuls, sans anneau ; surtitre de Projet supprimé ; corrections AA appliquées.
- **Terminal** : palette xterm sur le jeu 71.5, ANSI clair en texte lisible.

### Changé — « Au travail » en fils de liaison (D-14, D-23, D-24)
- **Tiroir refondu** : un fil relie chaque point, l'actif respire, les terminés sont regroupés et repliables, la durée figure sur la ligne de tâche, le texte complet de la tâche s'affiche au survol. Direction approuvée par Samuel (message direct, session principale, 2026-11-05) puis « Fils de liaison » (arbitrage Samuel, AskUserQuestion, session principale, 2026-11-05).

### Changé — finitions et arbitrages du 2026-11-06 (D-34 à D-36)
- **Jaune du terminal adouci, terminal seul** (D-34) : ANSI sombre `yellow` `#f0d17c`, `brightYellow` `#e3df78` ; `--sev-medium` garde `#ffe08a`. Arbitrage Samuel, AskUserQuestion, session principale, 2026-11-06 : « Adoucir le terminal seul ».
- **Points des phases grisés** (D-35) : les points des listes de phases passent à `--text-4`. Arbitrage Samuel, AskUserQuestion, session principale, 2026-11-06 : « Griser les points seuls ».
- **Conformité DESIGN.md §9** (D-36, sans arbitrage) : glyphe actif qui respire par l'échelle, plus de fils entre les terminés, bloqué jamais atténué, pastille d'état jamais soulignée, glyphe d'état à 16 px. Les points du tiroir (pastille fermée et barre : connecté, reconnexion, refusé, arrêté, expiré) n'ont plus de teinte d'état sur `--raise` en clair : variantes `--recent-text`, `--warn-text`, `--err-text` (4,3:1 au lieu de 2,9, 2,9 et 3,2:1) ; sombre inchangé, aucun jeton `:root` ajouté.
- **Juges de rendu frais** (seuil 70) : coque 85, Code 79, Projet 76, Équipe + « Au travail » 74, tiroir 84. Retour de Samuel : « Ça me convient » (AskUserQuestion, session principale, 2026-11-06).

### Suites
- `test-cockpit-terminal-tiroir.sh` : T23.1 (point de la pastille, mutant `M-POINT-RECENT`) et T23.2 (six points d'état de la barre, douze mesures, mutants `M-ETAT-RECENT` et `M-ETAT-MEDIUM`), suites du tiroir « Au travail » alignées sur le balisage en fils.
- Suivent le nouveau balisage ou les nouvelles valeurs, sans assertion affaiblie : `-terminal-page`, `-equipe`, `-avancement`, `-responsive`, `-securite`, `-who`, `-direct`, `-ailleurs`, `-transcript`, `-chrome-fr`, `chrome-verrou*.mjs` et trois tests `signal/tests/`.
- Le moteur vendorisé change par ses patchs (`amont/patches/`), pas par une édition du vendor.

## v1.3.3 — 2026-11-05 — non publié

Réglage visuel (demande de Samuel, session principale, 2026-11-05) : tiroir fermé, la pastille « Terminal » se place sous les boutons de zoom (− ▢ +), au plus bas à gauche, et les boutons de zoom remontent au-dessus d'elle ; plus de chevauchement. Tiroir ouvert, rien ne change. Vaut pour les pages Projet et Code.
- **Placement** : `vf-cockpit-terminal-tiroir.mjs` ne remonte plus la pastille ; si elle recouvre `#zoom`, c'est `#zoom` qui reçoit un `bottom` en ligne juste au-dessus d'elle (retiré à l'ouverture du tiroir, à chaque recalcul). La puce « Terminal indisponible » garde l'ancienne règle.
- **Suite** : `test-cockpit-terminal-tiroir.sh` (T21.1) exige désormais, quand la pastille et le zoom se partagent la même colonne, la pastille sous le zoom, en plus du non-chevauchement ; le mutant `M-PASTILLE-SUR-ZOOM` vise la nouvelle ligne.

## v1.3.2 — 2026-11-05 — non publié

Correctif hors phase (jalon vibeflow-v2.0, compartiment fiabilité) : le terminal intégré fonctionne sous Safari. Arbitrages : arbitrage Samuel, AskUserQuestion session principale, 2026-11-05 (SAF-1 « connexion dans le cadre », SAF-2 « les deux preuves »).

### Corrigé — « Session expirée » sous Safari (SAF-1)
- **Cause** : Safari découpe le `localStorage` d'un cadre par origine de premier niveau, port compris (Chrome et Firefox par site, port ignoré). Le terminal échangeait l'amorçage au premier niveau et y rangeait le secret ; le cadre du terminal sous la page Projet (autre port) lisait un stockage vide.
- **L'échange se fait dans le cadre** : la page de redirection du lanceur mène à `http://127.0.0.1:<port>/project.html#t=<amorçage>`. La page Projet lit le fragment avant tout autre traitement, l'efface, n'en retient que le format exact (64 chiffres hexadécimaux), monte le cadre du terminal au chargement (tiroir fermé) avec l'amorçage dans le fragment de son adresse (jamais dans un attribut `src`). Le cadre efface son fragment, fait `POST /amorce`, range le secret dans son stockage et se recharge sans fragment ; il ne navigue plus vers la page Projet. Le shell ne démarre qu'à l'ouverture du tiroir (le cadre attend une taille non nulle).
- **Renforcé** : une adresse du terminal ouverte seule avec un amorçage n'échange plus rien (« Terminal indisponible »). Propriétés inchangées : pas de cookie, secret jamais dans une adresse ni lisible par la page Projet, usage unique, 60 s, `Origin` exacte.
- **Limites écrites au README** : le script de la page Projet voit passer l'amorçage (jamais le secret) moins de 60 s ; sous Safari le stockage du cadre est effacé à la fermeture du navigateur (relancer `/vf-cockpit --terminal`).
- **Suites** : `test-cockpit-terminal-lanceur.sh` (L6, L12b, L12c, L15, M-OUVRE-Q), `-client.sh` (T6.1, T6.1b, T6.1c, T6.3, T6.9, mutants M-STOCKAGE, M-PREMIER-NIVEAU, M-SANS-AMORCE), `-tiroir.sh` et `-xterm.sh` (amorçage par la page Projet) jouent le nouveau contrat.

## v1.3.1 — 2026-11-05 — non publié

Correctif hors phase (jalon vibeflow-v2.0, compartiment fiabilité) : le terminal intégré ne laisse plus de survivants quand son assistant PTY plante.

### Corrigé — survivants après le plantage de l'assistant PTY
- **Un gardien ramasse la session** : si l'assistant `vf-cockpit-pty.py` meurt sans passer par `arreter()` (SIGKILL, SIGSEGV, exception Python non rattrapée), les travaux qui ignorent le SIGHUP du noyau (`nohup … & disown`, `(trap '' HUP; exec sleep) &`) restaient rattachés à `ppid=1`. Un petit processus gardien, forké avant le pseudo-terminal (il ne détient jamais le maître), sorti de la session par `setsid`, détecte la fin du tube sans le mot `OK` de l'arrêt propre, puis rejoue SIGHUP, la grâce de 3 s et le SIGKILL répété sur les membres de la session (getsid relu avant chaque envoi). Il sort dès que la session est vide. Limites écrites dans l'en-tête du module : un gardien tué lui-même laisse les survivants, un processus sorti de la session par `setsid` y échappe.
- **Suite `test-cockpit-terminal-pty-plantage.sh`** : T12.8a (SIGKILL) et T12.8b (exception injectée dans une copie) au vert, témoins T12.8c sains, deux mutants (`M-GARDIEN-ABSENT`, `M-GARDIEN-SANS-SID`) qui rougissent T12.8a avec les survivants `nohup` et `trap`. Aucun changement de comportement hors de ce ramassage.

## v1.3.0 — 2026-11-04 — non publié

Phase 71 : terminal intégré. Décisions : arbitrages Samuel, AskUserQuestion session principale Claude Code, 2026-11-03,
pour P71-D-01 à P71-D-08 et P71-D-23 ; décisions du manager (vf-dev-manager, 2026-11-03) pour P71-D-09 à P71-D-22 et P71-D-24
(O1 à O11 tranchées par P71-D-20 et P71-D-21 ; P71-D-22, d'abord provisoire, est devenue définitive par P71-D-23). Les gestes de
release racine (version, tag, release GitHub) restent humains. Numéro de version recalculé à la fusion avec les Phases 68 et 70 (P71-PL-12) : mineure suivante de la v1.2.1 de main.

### Corrigé — recette par juges, lots W1 à W4, et rebase sur H-1
Arbitrages de Samuel, AskUserQuestion session principale Claude Code, 2026-11-04 : P71-D-33 (« Terminal dans son processus (Recommandé) »), P71-D-34 (« Corriger E2 à E5 (Recommandé) »), P71-D-35 (« G1 tiroir et cadrage, G2 arrêt immédiat, G3 défilement discret »).
- **Le serveur du terminal tourne dans son propre processus** (E1, P71-D-33) : un travail synchrone du serveur (le calcul de qui travaille sur le lab) gelait les frappes ; Q est désormais un enfant (`child_process.fork`, `vf-cockpit-terminal-processus.mjs`), l'interface exportée par `vf-cockpit-terminal.mjs` et le patch `P26` de `serve.mjs` sont inchangés. Si le serveur du cockpit meurt, même par SIGKILL, l'enfant, l'assistant et le shell s'arrêtent avec lui.
- **Arrêt volontaire dit, Python 3 absent dit** (G2, E4, P71-D-34 et D-35) : `GET /etat` rend `{"etat":"arret"}` pendant environ 2,5 s après un arrêt volontaire et `{"etat":"indisponible","raison":"python3-absent"}` sans `python3` (autres routes 503, une ligne dans `serveur.log`). La page affiche « Serveur arrêté » aussitôt, ou une carte « Terminal indisponible » avec la marche à suivre, sans boucle de reconnexion ; une coupure inattendue garde la reconnexion pendant 30 s.
- **Lanceur** (E4, E5) : sans `python3`, `--terminal` le dit et le cockpit s'ouvre sans terminal (code 0) ; il attend le serveur jusqu'à 30 s (au lieu de 10) et dit « démarrage lent » après 5 s ; le code 5 ne vient qu'au-delà.
- **Tiroir** (E2, G1) : la pastille ne recouvre plus les boutons de zoom ; tiroir ouvert, la carte s'arrête au-dessus du tiroir (« Ajuster » et le cadrage en tiennent compte, ouvrir, fermer ou régler le tiroir recadre la carte), la barre de question se range, la visite guidée se ferme.
- **Page du terminal** (E3, G3) : le nombre de lignes de la grille se calcule sur la hauteur utile du cadre, la dernière ligne ne déborde plus ; la barre de défilement n'apparaît qu'au survol ou pendant un défilement.
- **Rebase sur H-1 (v1.1.2)** : le `PATH` assaini de `vf-cockpit-env.mjs` remplace les variantes N2 de `vf-cockpit-build.mjs`, `-live.mjs`, `-planning.mjs` et `-who.mjs` ; `gitCommonDir` tient N2 et H-1 ensemble. Le shell du terminal garde le `PATH` d'origine du lanceur, transporté par `VF_COCKPIT_PATH_ORIGINE` (limite : un serveur lancé hors du lanceur donne au shell le `PATH` assaini). Le patch du terminal est renuméroté `P26` (le `P25` est celui de H-1). Le moteur d'assemblage reçoit le repli `/usr/bin:/bin:/usr/sbin:/sbin` (et non plus `/usr/bin:/bin`) quand plus rien n'est sûr. Ceci remplace les phrases du tour D qui disaient H-1 renvoyée à un mandat séparé.

### Corrigé — tour de correction E de la Phase 71 (N9, N10)
- **Collage d'une ligne invisible ou de contrôle d'affichage confirmé** (N9 ; P71-D-30, arbitrage Samuel, AskUserQuestion session principale
  Claude Code, 2026-11-04 : « Corriger avant la PR (Recommandé) ») : xterm réordonnait visuellement le texte bidi, `echo hello<U+202E>; touch m; `
  s'affichait à l'envers et Entrée exécutait `touch m`. Une ligne portant un caractère de la classe Cf (bidi, zéro largeur), un caractère Tag ou
  un contrôle C0/C1 ouvre désormais le bandeau « Annuler / Coller », par la même définition que le marquage ⟨U+XXXX⟩ de l'aperçu.
- **Collage confirmé : ce qui est confirmé est visible** (N10 ; même arbitrage) : les suites d'au moins trois lignes vides ou blanches sont
  repliées à l'affichage (⟨N lignes vides⟩), un avertissement dit quand l'aperçu dépasse sa zone ; le texte envoyé reste l'original (sha256).

### Corrigé — tour de correction D de la Phase 71 (N8, N11, documentation)
- **Un `PATH` assaini vide n'est plus transmis au moteur d'assemblage** (N8, régression de N2 ; P71-D-29, arbitrage Samuel, AskUserQuestion, session
  principale Claude Code, 2026-11-04 : « le lanceur n'exécute jamais un binaire du lab ») : sans `PATH` ou avec un `PATH` entièrement relatif
  (`env -i`, `PATH=.`), Node posait `PATH=''` et libuv le lisait comme le dossier courant, donc le `git` du lab était exécuté (6 fois pendant
  `build`). Le moteur reçoit désormais `/usr/bin:/bin` (sous Windows, la clé est omise).
- **File d'entrée du terminal** (N11) : un morceau vide est retiré sans envoi ; il bouclait en POST vides (plus de 20 000 en 300 ms).
- **Sans `ps`, le refus d'arrêt est dit une seule fois** (au lieu d'une centaine pendant l'attente du terminal).
- **Documentation** : le README dit que le lanceur n'exécute jamais un binaire par son nom mais que le serveur vendorisé et le moteur ne sont pas assainis (H-1,
  mandat séparé) ; le docstring de l'assistant PTY dit la vraie garantie de `killpg` après le réapage du chef.

### Corrigé — dernier tour de mineurs de la Phase 71 (lot C)
- **Chaque branche d'arrêt de l'assistant tue la session** (M1) : sortie du shell, SIGTERM et fin du descripteur 0 portent chacune une
  assertion avec un `nohup` ; un relevé de processus qui ne contient pas l'assistant (`/proc` vide) vaut « impossible » et déclenche le
  repli sur les groupes (M2) ; un zombie n'est plus un membre vivant (M3) ; le PID du chef de session n'est plus signalé une fois le chef
  réapé (N4).
- **Fermeture bornée** (M3, N5) : au-delà de la borne de fermeture, le serveur escalade en SIGKILL sur l'assistant et rend la place ; le
  README dit la vraie borne (8 s au pire, la grâce de 3 s en pratique).
- **Saisie découpée** (M4, N6c) : jamais de corps de plus de 64 Kio sur l'entrée, une grosse saisie part en tranches dans l'ordre ; un 413
  réduit la tranche puis, à un octet, s'écrit dans le terminal, jamais silencieux.
- **Ouverture du terminal annoncée** (M6, N6b) : l'erreur asynchrone de l'ouvreur est rattrapée ; si l'amorçage n'est pas échangé dans les
  15 s, le lanceur le dit avec la page à ouvrir à la main ; limite Linux écrite au README (P71-D-27 inchangée).
- **Aucune trace au lanceur** (N6a) : un lien symbolique planté sur le chemin de sortie, serveur réutilisé, sort en code 4 avec un message.

### Corrigé — audit de sécurité de la Phase 71 (lot B1 : lanceur et amorçage)
- **Le lanceur n'ouvre plus une adresse lue dans le lab** (F1, majeur ; P71-D-25, validation de Samuel, AskUserQuestion, session
  principale Claude Code, 2026-11-04) : seuls des ports entiers sont lus dans `server.json`, l'adresse est reconstruite en
  `http://127.0.0.1:<port>`, et seulement si le processus est le serveur de la sortie ; un `server.json` planté ne remet rien à l'ouvreur.
- **L'amorçage n'est plus dans l'argv de l'ouvreur** (F6 ; P71-D-27, validation de Samuel, même canal, 2026-11-04) : page de redirection
  0600 en création exclusive, dont seul le chemin est remis à l'ouvreur, supprimée à l'échange et balayée à 60 s ; l'amorçage expire
  60 s après sa création, côté serveur. Limite résiduelle : lisible d'un processus du même compte pendant 60 s au plus.
- **Documentation alignée** (README) : Q n'a aucun écouteur `message` propre, le vendor xterm en garde un interne (F5, P71-D-15
  reformulée) ; réponses de format fixe d'xterm réinjectées (F8).
- **Limite signalée (B1-1)** : un `server.json` planté qui désigne un processus vivant étranger fait sortir `open` et `stop` en code 5
  tant qu'il n'est pas supprimé ; marche à suivre au README.

### Corrigé — audit de sécurité de la Phase 71 (lots B2 et B3)
- **Arrêt de toute la session du terminal** (S1 ; P71-D-28, validation de Samuel, AskUserQuestion, session principale Claude Code,
  2026-11-04) : SIGHUP puis SIGKILL à chaque membre de la session relevé à l'arrêt ; `nohup`, `disown` et `&` sont tués ; un
  processus sorti par `setsid` (ou double fork + `setsid`) survit ; repli sur les groupes si ni `/proc` ni `ps` ne sont lisibles.
- **`python3` résolu en chemin absolu** (F3 ; P71-D-25) : seuls les éléments absolus du `PATH` sont consultés, un `python3` du lab
  n'est jamais exécuté ; un élément absolu du `PATH` situé dans le lab reste consulté (limite). Le `PATH` du shell est inchangé.
- **Le lanceur n'exécute jamais un binaire du lab** (N2 ; P71-D-29, validation de Samuel, AskUserQuestion, session principale Claude Code,
  2026-11-04) : lancé depuis la racine du lab, sous un `PATH` à élément relatif ou vide (`.`, `:` en tête ou en queue, `bin`), il exécutait un
  `open`, `xdg-open`, `ps` ou `git` posé dans le lab. `open`, `xdg-open`, `ps`, `git` et `bash` sont maintenant résolus en chemin absolu dans
  les seuls éléments absolus du `PATH` ; le moteur d'assemblage reçoit un `PATH` assaini ; le serveur n'ouvre plus le navigateur lui-même
  (le lanceur le fait, y compris sans `--terminal`). Binaire introuvable : échec dit en clair, jamais un repli sur le dossier courant. Le
  `PATH` du shell du terminal est inchangé (P71-D-03).
- **Collage confirmé** (F2 ; P71-D-26, même canal, même date) : un collage ou un dépôt à retour à la ligne ou caractère de contrôle
  n'atteint le shell qu'après « Coller » dans un bandeau « Annuler / Coller » ; Échap annule, Tab puis Entrée valide, aucune touche de
  confirmation directe exprès ; une ligne simple passe.
- **Collage confirmé : aperçu intégral** (correction N1 ; P71-D-29, arbitrage Samuel, AskUserQuestion session principale Claude Code,
  2026-11-04) : le bandeau montrait 200 caractères coupés par une ellipse alors que « Coller » envoyait tout. Il montre désormais le texte
  intégral (zone défilante, texte seulement, décompte de lignes et de caractères), les caractères invisibles ou de contrôle d'affichage en
  marqueur ⟨U+XXXX⟩ ; le texte envoyé reste l'original ; une coupure d'affichage (au-delà de 20 000 caractères) est dite et levable.
- **Terminal limité à son cadre** (F4 ; P71-D-25) : un popup ou une ouverture seule de la page du terminal affiche « Terminal
  indisponible » (ni secret lu, ni flux, ni shell).
- **Police attendue au premier chargement** (2,5 s au plus) avant de mesurer la grille ; pastille du tiroir à 44 px sur écran tactile.

### Ajouté — Terminal intégré (Phase 71)
- **`--terminal`** — le lanceur ouvre un shell de votre compte dans un tiroir en bas des pages Projet et Code, dans la même
  fenêtre : `$SHELL -l` dans la racine du lab, `claude` y tourne avec son `CLAUDE.md` et ses skills (P71-D-01, D-03, D-04, D-06,
  D-08). Désactivé par défaut : sans le drapeau, aucun port, aucune route, aucun tiroir, politique de contenu de la v1.0.x
  (P71-D-02).
- **Second serveur d'une autre origine** (`127.0.0.1`, port éphémère) rendu dans un cadre ; sortie par `fetch` en flux, entrées
  par `POST`, pas de WebSocket (P71-D-09) ; `Host`, `Origin` et secret contrôlés sur chaque requête (P71-D-10, P71-D-24).
- **Amorçage à usage unique** (fichier 0600 effacé à l'échange, fragment d'adresse effacé), secret de session dans le stockage de
  la page du terminal, jamais de cookie (P71-D-11 à D-13).
- **Assistant PTY en Python standard** lancé isolé (`python3 -I`), redimensionnement, Ctrl-C ; une session, grâce de 30 s,
  tampon de reprise de 256 Kio en mémoire ; `TERM=xterm-256color` et `COLORTERM=truecolor` posés toujours (P71-D-05, D-06,
  D-23). Windows : indisponible (P71-D-07).
- **xterm.js 6.0.0 et addon-fit 0.11.0 vendorisés** (MIT, sha256, licences), aucun addon presse-papiers, séquences OSC 52,
  OSC 8, DCS et DECRQSS neutralisées (P71-D-16) ; canal de la page du terminal vers la page Projet limité à une liste fermée de
  valeurs fixes (P71-D-18) ; thème par paramètre d'adresse (P71-D-19).
- **Patch amont `P26` de `serve.mjs`** (`vibeflow P26`, diff dans `amont/patches/`), `AJOUT` des fichiers xterm et de l'assistant
  dans `VENDORED.txt`.
- **Suites** : `test-cockpit-terminal-activation.sh`, `-serveur.sh`, `-pty.sh`, `-session.sh`, `-page.sh`, `-client.sh`,
  `-tiroir.sh`, `-xterm.sh`, `-xss.sh`, `-lanceur.sh` (dix suites) ; `test-cockpit-chaine-xss.sh` et `test-cockpit-vendor.sh`
  étendues.

### Limites connues
- Voir la section « Limites connues » du README : limite de fond (votre compte, dépôt potentiellement hostile, extensions de
  navigateur), processus détachés, reprise du plein écran, déni de service du cadre par la page Projet, Windows, Safari et Firefox
  non mesurés.

## v1.2.2 — 2026-11-04

Phase 70 : finitions de l'interface. Décisions : P70-D-01 à P70-D-07 et P70-D-16, arbitrages Samuel, AskUserQuestion session principale,
2026-11-03 ; P70-D-09, P70-D-10, P70-D-13, P70-D-20 et P70-D-21, choix du manager (pas des arbitrages de Samuel) ; P70-D-19, arbitrage de
méthode de Samuel, session principale Claude Code, 2026-11-04 (recette jouée par des juges qui prennent des captures). Pas de release racine.

### Corrigé
- **Français** : plus d'anglais résiduel ni de coquille dans le chrome (« clic droit », « Dans … », « Mis à jour il y a … », « d'equipe-… », « 1 fichier de code »),
  fil d'Ariane sans doublon, durées et textes de la visite jamais coupés.
- **« Où en est-on ? »** sans `STATE.md` : réponse construite des seuls champs présents, plus de statut brut (`ready_to_execute`) affiché.
- **Couleurs de statut** du thème clair : suivent le thème, contrastes d'au moins 4,5:1 (mesurés de 6,07 à 7,01:1 en clair).
- **Visite** : texte entier, « Passer » à chaque étape, centrage de la première étape stable au rechargement, grandes cartes cadrées, contour de l'étape sur un élément du chrome.
- **Onglet Équipe** : badge d'état dans sa carte, « non rattaché » sur une ligne, boutons au style du tiroir (sans toucher aux boutons du viewer), champs en paragraphes,
  lien « Nœud » distinct, titre sans recouvrement de la première carte, focus clavier gardé sur « Lire le transcript » et « Voir la dernière commande » après redessin.

### Modifié
- **Téléphone** : en-tête sur une rangée avec menu « ⋯ », zoom en pile verticale à gauche, tiroir à poignée, croix et titre cliquable, onglets à 13 px / 3 px (390 px).
- **Visite de l'onglet Projet** : propre au projet (jalon, phase, mission, « au travail »), sans mention de code.
- **Zoom de l'onglet Équipe** : en bas à gauche dès 701 px (P70-D-20).

### Limites
- Onglets à 12 px / 2 px à 1 024 et 1 440 px (R13.4 rouge, six lignes) : arbitrage de Samuel en attente.
- Carte Session « en attente » avec badge « En cours » (défaut de la Phase 69, au BACKLOG).
- Tri de goût (12 questions) en attente de Samuel : `70-RECETTE-JUGES.md`.

## v1.2.1 — 2026-11-04

Correctif : l'onglet Projet voit les phases en cours dans des worktrees (N5 de la recette de la Phase 68). Arbitrage Samuel,
AskUserQuestion session principale Claude Code, 2026-11-04 : « Correctif juste après la 68 (Recommandé) ». Pas de release racine.

### Corrigé
- **Phases menées dans un worktree** : la carte Projet (et la vue macro du jalon, et les phases de `signal@1`) lisait le ROADMAP et les dossiers de phase
  de l'arbre courant seulement ; une phase en exécution dans `.claude/worktrees/phase-70` s'affichait « À faire · pas de plan ». Elle prend désormais l'avancement
  du worktree (état, décompte de plans, reste) et la carte le dit : « dans worktree phase-70 ». Nouveau module `vf-cockpit-ailleurs.mjs`.
- **Règle de priorité** : l'état le plus avancé gagne (à faire < en cours < à recetter) ; un état clos sur l'arbre courant reste clos ; une clôture lue
  seulement dans un worktree vaut « à recetter » ; à égalité l'arbre courant garde la main.
- **Rien sous le lab** (P68-D-34) : les fichiers d'un worktree sont lus, jamais exécutés, et chaque lecture est confinée à la racine réelle de son arbre
  (`lireConfine`) : un lien symbolique sortant n'est pas suivi. Git passe par `arbresGit` (préfixe sûr, environnement assaini).
- Suite `test-cockpit-ailleurs.sh` (témoin rouge avant, vert après ; priorités ; lien symbolique sortant, prouvé par mutation).

## v1.2.0 — 2026-11-04

Phase 68 (vf-signal embarqué, socle partagé). Module monté seul ; le bump racine est reporté à la release groupée (P68-D-31 :
arbitrage Samuel, AskUserQuestion session principale Claude Code, 2026-11-04, « Module seul, racine groupée (Recommandé) »).
Publiée dans VibeFlow vX.Y.Z (mention à compléter par le geste de release groupée). Autres décisions : P68-D-08 et P68-D-21
(arbitrage Samuel, AskUserQuestion session principale Claude Code, 2026-11-03).

### Ajouté
- **Mod vf-signal embarqué** : pane terminal affichée par Claude Code, gatée (elle ne s'affiche que si `cockpit=` est posé), bouton
  « Ouvrir le cockpit ».
- **Émetteur `signal@1`** : état du travail publié pour la pane (mission vivante, retard sur la base, worktrees).
- **Socle partagé** : calcul de la vie d'une mission (`mission.vie`), lecture des arbres git (`arbresGit`) et émetteur, communs au cockpit et au mod.
- **Cascade de vie (P68-D-33)** : verrou de phase, puis verrou du compartiment, puis verrou de dépôt (et l'ancien `.planning/DRIVER.lock`) ;
  un verrou présent, même périmé, arrête la cascade (P68-D-27, P68-D-36), et la mission est `abandonnee` s'il est périmé ou si aucun
  verrou n'existe ; une source illisible donne `inconnu`.
- **Lanceur et repli de l'élagage (P68-D-34)** : le mod n'exécute aucun fichier du compte ou du plugin dont le chemin ou le realpath
  tombe sous le lab (la racine du plugin n'est refusée que sous `<lab>/.vibeflow`) ; lanceur pris dans le compte (`~/.claude/scripts`)
  puis dans le plugin, `driver-lock.sh` de l'élagage pris dans le plugin puis dans le compte. Un fichier existant dont le realpath est
  inconnu est refusé, et les lancements partent hors du lab avec un PATH assaini (P68-D-37).

### Modifié
- **`avancement@1` devient `avancement@2`** : états de mission `abandonnee` et `inconnu` et champ `mission.vie` (vocabulaire de mission
  fermé élargi) ; `who` lit les arbres par `arbresGit`.
- Corrections issues de la recette de la Phase 68 (revues du socle, du mod et du web).
- **Tiroir « Au travail »** : l'âge d'un verrou se retrouve par correspondance exacte sur la portée et le compartiment, plus par sous-chaîne
  (deux compartiments dont l'un est préfixe de l'autre, `fiabilite` et `fiabilite-2`, gardent chacun leur âge).
- **README de la pane** : règle de rafraîchissement (P68-D-41 : arbitrage Samuel, AskUserQuestion session principale Claude Code, 2026-11-04),
  coût remesuré, version vérifiée de Claude Code (2.1.318 ; non chargée sous 2.1.181, plancher exact non mesuré) et cockpit installé sans `conductor` (« état inconnu »).
- **Environnement des lancements du mod (P68-D-40, P68-D-42)** : le mod vide `VF_COCKPIT_SCRIPTS_DIR`, `NODE_OPTIONS`, `BASH_ENV` et `ENV`
  dans l'environnement de ses lancements (émetteur, lanceur du cockpit, élagage), pour que rien sous le lab ne s'exécute par leur biais.
- **Cadence (P68-D-41)** : pane fermée, le bandeau peut afficher un état vieux d'une minute ou plus ; une horloge qui recule compte comme une minute échue
  (FND-3), et le minuteur de 10 s est annulé avant d'être reposé (FND-4).

### Retiré
- Lecture maison du planning par le mod (remplacée par le socle partagé).
- Couleurs « Signal » du mod.
- Bloc backlog de la vue macro.

## v1.1.2 — 2026-11-04

Correctif de sécurité H-1 (héritée de la Phase 67, présente dès v2.75.0), sur arbitrage de Samuel (AskUserQuestion, session
principale Claude Code, 2026-11-04 : « Mandat séparé maintenant (Recommandé) »). Pas de release racine.

### Corrigé
- **Outils du lab exécutés par le serveur** : le serveur et ses modules appellent des outils par leur nom (`which`, `claude`, `git`, `bash`,
  puis `awk`, `tr`, `ps` par `driver-lock.sh`). Avec un `PATH` contenant `.`, un élément relatif ou vide (que libuv lit comme le dossier
  courant), ou un dossier du lab, un programme piégé posé dans le lab s'exécutait à leur place.
- Un seul utilitaire, `vf-cockpit-env.mjs` (`assainirPath`, `envEnfant`) : retire du `PATH` tout élément vide, relatif ou situé sous le lab
  (lien symbolique résolu), avec le repli `/usr/bin:/bin:/usr/sbin:/sbin` si plus rien ne reste. Il s'applique à l'environnement de chaque enfant
  (`git`, `bash`, `ps`, moteur de construction, serveur détaché du lanceur) et, par le patch P25 de `serve.mjs`, au processus du serveur
  lui-même (donc à `which`, `claude --version`, l'agent et l'ouverture du navigateur). Le `PATH` du shell de l'utilisateur n'est jamais modifié.

### Ajouté
- `test-cockpit-path-enfants.sh` : l'utilitaire (U), les fonctions du module (F), le serveur (S) et le lanceur (L) lancés depuis un lab dont les
  outils sont piégés, avec `PATH=.:…`, un `PATH` relatif, vide et absolu sous le lab. Rouge avant le correctif (outils du lab exécutés), vert après.

## v1.1.1 — 2026-11-04

Correctifs de la recette de la Phase 69, sur arbitrage de Samuel (AskUserQuestion, session principale Claude Code,
2026-11-04 : « « Dépend de » faux, Verrou « Driver libre », Contraste « En cours », Pied caché, ligne anglaise »). Pas de release racine.

### Corrigé
- **« Dépend de »** : la valeur de `Depends on` perd ses parenthèses, ses identifiants `Pnn-D-nn` et tout ce qui suit la première phrase ;
  une phase dépendante (« La Phase 68 en dépend ») ou le 10 de `P69-D-10` ne sont plus lus comme des dépendances.
- **Verrou « Driver libre »** : le script du conductor voisin (`…/plugin/conductor/scripts`) passe avant la copie de `~/.claude/scripts`,
  qui peut dater d'avant les verrous par phase ; la copie installée ne sert plus que de repli.
- **Contraste des statuts** : `--st-active` et `--st-blocked` suivent le thème (`--sev-medium`, `--sev-high`) au lieu de `#f59e0b` et `#ef4444` en dur ;
  le texte des pastilles est teinté vers `--text` (au moins 4,5:1 dans les deux thèmes) ; `--text-1`, qui n'existait pas, devient `--text`.
- **Pied des cartes de phase** : lisible au zoom d'ouverture d'un jalon (pied agrandi, description masquée à ce niveau).
- **Export de l'onglet Code** : « Ce qui vient de changer, et pourquoi. » remplace la ligne anglaise.

## v1.1.0 — 2026-11-03

Phase 69 : suivi du travail en cours. Décision du bump : arbitrage Samuel, AskUserQuestion session principale,
2026-11-03 (P69-D-26, « Bump v1.1.0 »). Les gestes de release racine (version, tag, release GitHub) restent humains.

### Ajouté
- **État d'avancement dérivé des phases** (CKPT-13 à CKPT-18) — « à faire », « en cours », « à recetter », « fait », calculé
  depuis les plans et leurs SUMMARY ; plans de correction comptés à part ; missions rattachées à leur phase ; contrat `avancement@1`.
- **Équipe en arbre avec historique de 24 h** (CKPT-19, CKPT-20, CKPT-27, CKPT-28) — session -> manager -> workers, terminés
  repliés ; forme des sous-agents de Claude Code mesurée (2.1.317) et stricte (`forme-inconnue` plutôt qu'un mensonge) ;
  contrat `vibeflow/cockpit-who@2` (remplace `@1`) et `vibeflow/cockpit-equipe@1`.
- **Onglet « Équipe »** (CKPT-23) — troisième onglet, page `/equipe.html` servie en mémoire, mise à jour en place.
- **Dernière action lisible et lien vers le nœud de mission** (CKPT-21, CKPT-22) — table fermée de verbes (libellés provisoires) ;
  un agent non rattaché dit pourquoi.
- **Transcript à la demande** (CKPT-24 à CKPT-26) — réduit au mandat, aux messages et à la liste des outils, masque des
  secrets au mieux, route `GET /api/vf/transcript` authentifiée, jamais dans le flux, les fichiers, le journal ni l'export,
  garde d'émission lue du contrat et fermée par défaut ; contrat `vibeflow/cockpit-transcript@1`.

### Modifié
- Forme Claude Code étendue et mesurée (fenêtre de 24 h, aucune lecture hors fenêtre).
- Onglets resserrés pour tenir à trois dans l'en-tête (borne `.hl` 264 -> 280 px) ; retour aux valeurs d'origine en Phase 70 (P69-D-28).

### Limites
- Masque des secrets au mieux sur la prose des mandats et des messages ; jeton lisible par tout processus local : risque accepté
  (P69-D-27, arbitrage Samuel, AskUserQuestion session principale, 2026-11-03).

## v1.0.2 — 2026-11-03 — non publié

### Ajouté
- **Verrous de phase dans « qui est au travail »** : `vf-cockpit-who.mjs` affiche `compartiment <sujet> phase <N>` et lit le
  registre des agents de chaque phase tenue (`orphans --ws --phase`). Règle de Samuel, session principale, 2026-11-03.

## v1.0.1 — 2026-11-03

Publiée dans VibeFlow v2.75.1.

### Corrigé
- **ROADMAP écrit à la française lu par l'onglet Projet** — `Phase N : nom` (espace avant les deux-points, insécable
  comprise) était ignoré : le lab Scroll-Off n'affichait aucune phase de son jalon en cours (constaté le 2026-11-03).
  La ligne `**Depends on**: rien · **Parallélisable avec**: Phase 4` ne crée plus de dépendance à la Phase 4 ;
  `## Jalons` vaut `## Milestones`, `**Objectif**` vaut `**Goal**`, `**Dépend de**` vaut `**Depends on**`.

### Ajouté
- **Détection de dérive de format avant la lecture** (`scripts/vf-cockpit-drift.mjs`) — quatre règles
  (`phases-illisibles` bloquant, `phase-deux-points` et `depends-on` tolérés, `jalons-absents` et
  `phase-courante-absente` en info). Le panneau d'ensemble de l'onglet Projet les affiche dans une section « Format de
  la planification » (`meta.vf.drift`). `--diff` propose un correctif au format unifié vers le gabarit GSD, jamais
  écrit sur disque : on le relit puis on l'applique avec `git apply` (ADR-031). Suite `test-cockpit-projet.sh` (P6.1 à P6.14, dont les mineurs F1 à F5 de la relecture adverse SOBR-04).

## v1.0.0 — 2026-11-01

Première version du module (publiée dans VibeFlow v2.75.0). Décisions : arbitrages Samuel,
AskUserQuestion session principale, 2026-11-01.

### Ajouté
- **Socle partagé à interface versionnée** (P67-D-12) — collecteur « au travail », lecture de la planification, verrou et
  chemins du lab ; schémas `vibeflow/cockpit-*@1` consignés dans `scripts/vf-cockpit-interface.json`, destinés à `vf-signal`.
- **Moteur d'affichage vendorisé et rejouable** (P67-D-07, P67-D-11) — copie du moteur floorplan v0.6.0 @ 92d6854 (MIT)
  sous `skills/cockpit-moteur/`, patchs listés dans `VENDORED.txt`, procédure de synchro hors réseau (`amont/SYNCHRO.md`).
- **Marque blanche par renommage de la sortie** (P67-D-03, P67-D-04) — aucune mention du produit amont dans ce que voit
  l'utilisateur ; logo et favicon VibeFlow.
- **Cloud retiré, aucun appel sortant hors l'agent** (P67-D-02) — la fonction Cloud du moteur est retirée, le test réseau
  enregistre 0 connexion sortante.
- **Serveur unique avec direct et repli** (P67-D-13, P67-D-16) — flux d'événements, surveillance récursive de `.planning/`
  avec repli par scrutation, anti-rebond et hystérésis.
- **Dernière commande masquée** (P67-D-14) — jamais diffusée ; révélée à la demande dans la page.
- **Questions locales et agent confiné, modèle réglable** (P67-D-08, P67-D-15) — réponses calculées sur place pour les
  formes courantes, sinon `claude -p` confiné (mesure `67-MESURE-claude-p.md`) ; `sonnet` par défaut, liste fermée,
  `VF_COCKPIT_MODEL` et sélecteur de la page.
- **Onglet Code conditionnel** (P67-D-17) — extracteur VibeFlow sur un lab à modules, architecture brute ailleurs.
- **Verbe `/vf-cockpit`** (P67-D-05) — skill de classe utilisateur (`open`, `build`, `stop`, `status`), pour tous les
  postes (P67-D-01) ; aucun fichier sous `plugin/commands/`.
- **Sortie sous `.vibeflow/cockpit/`** (P67-D-06) — ignorée par git, ce dossier compris.
- **Chrome en français, test d'inventaire qui rougit** (CKPT-09, P67-D-03, P67-D-18) — dictionnaire (deux fichiers `assets/ui/78` et `79`), gabarits à variables, motifs et fonction pure `window.__vfFrTraduire` (`80-vf-fr.js`) ; inventaire déterministe des chaînes anglaises du rendu servi (`vf-cockpit-fr-inventaire.mjs`) comparé au dictionnaire, aux gabarits, aux motifs et aux exclusions justifiées (`vf-cockpit-fr-exclusions.json`) ; statuts de STATE affichés en français ; direction artistique du moteur conservée.

### Interface ajustable et corrections de la recette (correction B de la Phase 67, avant toute publication)
- **Fenêtre ajustable de 1 024 à 2 560 px** (CKPT-12, P67-D-21 ; demande de Samuel, message session principale, 2026-11-01) — en-tête en ligne souple
  (`assets/ui/01-vf-responsive.js`) : nom de projet tronqué avec une ellipse, recherche gardée à 200 px, boutons d'action en icône seule sous 1 600 px,
  barre de question sur une ligne, zoom au-dessus de la barre jusqu'à 1 279 px ; la règle de grille de `80-vf-fr.js` qui écrasait la recherche est retirée.
  Suite `test-cockpit-responsive.sh` (boîtes mesurées dans Chrome headless, redimensionnement à chaud, témoin rouge intégré).
- **Logo VibeFlow lisible** (il était inversé par le viewer : un tiret orange) ; titre d'onglet « <nom> — Code » ; export nommé « …-carte.html » (P20).
- **Lab sans `STATE.md`** : plus de « ? » ni de parenthèses vides dans le sous-titre et le panneau d'ensemble.
- **« Au travail »** : badge compact (le détail du verrou est dans l'infobulle et le panneau) ; les nœuds `running` de `.planning/missions/*.dag.json` sont lus ;
  la dernière commande d'une session très active est retrouvée (remontée jusqu'au dernier appel Bash, fenêtres jusqu'à 8 Mio : un gros résultat
  d'outil en dernière ligne rendait « Indisponible » et pouvait cacher la session) ; journal minimal authentifié `GET /api/vf/journal`.
- **Reconnexion à recul** (E-6, P21) : serveur arrêté, la page sonde une fois par seconde pendant 30 s, puis toutes les 5 s, puis s'arrête avec un message
  et « Réessayer » (un seul sondage pour les deux flux, au lieu de deux requêtes par seconde sans fin). Suite `test-cockpit-reconnexion.sh`.
- **Direct** : le résumé d'une carte de mission suit le statut de ses nœuds ; « Thinking… » traduit avant la peinture.

### Corrigé (recette humaine du 2026-11-02, avant toute publication)
- **En-tête à 1 024 px** (R8, R9) — la mise en page souris est conditionnée à `not (pointer: coarse)` au lieu de `(pointer: fine)` : Chrome headless sous Linux n'annonce aucun pointeur, la règle souris ne s'appliquait donc pas et l'en-tête restait dans la grille du viewer ; tests R8 et R9 ajoutés. Source : recette humaine du 2026-11-02.
- **« Voir la dernière commande »** (D3) — montre la dernière commande Bash de la session, plus le dernier message de l'assistant, et au plus le programme et son premier argument (« git push … »), programme seul si ce premier argument commence par `-`, contient `=` ou un caractère hors liste blanche (`redis-cli -a …`, `env DB_PASS=…`, `export KEY=…`, chaîne de requête `?key=…`, mot cité) ; liste blanche (lettres ASCII, chiffres, `_ . / : @ % + , ~ -`) à la place de la lecture des guillemets : une affectation de tête n'est sautée que si elle vaut `NOM=<mot simple ou vide>` ; un mot de tête qui n'est pas une telle affectation est le programme, et rend « … » s'il n'est pas simple ; la découpe en mots se fait sur espace, tabulation et retour à la ligne seulement (`\r`, `\f`, `\v` restent dans le mot, donc non simple) (vérifié sur 6 000 commandes générées, graine fixe). Limite acceptée : un secret passé en premier argument positionnel simple reste visible (`ls Secret99`, et surtout une URL ou un hôte en premier argument dont le jeton est dans le chemin ou dans l'userinfo (seul `schéma://utilisateur:mot-de-passe@` est masqué) ; ex. `curl https://api.telegram.org/bot<id>:<jeton>/getMe`, `curl https://<jeton>@hôte`, `curl user:pass@hôte`). Les masques `mysql -p` et `sshpass -p` sont conservés pour task/cwd/role (décision de Samuel, « N'afficher que le programme », AskUserQuestion session principale, 2026-11-02). Source : recette humaine du 2026-11-02.
- **Tiroir « Au travail »** (D2) — marge et hauteur ajustées. Source : recette humaine du 2026-11-02.
- **« Où en est-on ? » après une réponse de l'agent** (V1) — les formes courantes répondent sur place même une fois l'agent intervenu : la voie locale ne dépend plus de l'absence de session. Effet de bord arbitré : une relance qui dépend du fil et contient un mot de la voie locale reçoit la réponse locale (arbitrage Samuel, option A, AskUserQuestion session principale, 2026-11-02). Source : recette humaine du 2026-11-02.
- **Parcours « Trajectoire »** (D1) — à la dernière étape, le chevron « suivant » est inactif et il ne reste qu'une croix. Source : recette humaine du 2026-11-02.
- **Vue d'ensemble** (I2) — léger flou et fond translucide derrière le titre et le sous-titre. Source : recette humaine du 2026-11-02.
- **Mise à jour en direct** (I3) — la carte ne rejoue plus son animation d'apparition ; seules les cartes basculées clignotent. Source : recette humaine du 2026-11-02.
- **Types de carte en français** — « Library » et ses pairs sont traduits dans le chrome de l'onglet Code. Source : recette humaine du 2026-11-02.
- **Onglet Code, dossiers de `plugin/` sans `module.json`** — ils ont désormais leur nœud (kind infra, outillage) au lieu de tomber dans « non assigné » ; règle générique, sans liste de noms. Source : recette humaine du 2026-11-02 (arbitrage Samuel, AskUserQuestion session principale, 2026-11-02).

### Corrigé (recette 3, 2026-11-03, avant toute publication ; arbitrage Samuel, AskUserQuestion session principale, 2026-11-03)
- **« Voir la dernière commande » derrière un `cd`** (O1) — `cd <chemin> && git status` affichait « … » seul (ou « cd … ») alors que c'est la forme la plus fréquente : un `cd` simple (un seul mot simple, `&&` ou `;` en mot séparé ou collé à la fin du chemin) s'efface et la règle s'applique une fois à la commande qui suit (« git status ») ; le chemin du `cd` ne sort jamais, tout autre `cd` (chemin cité, `||`, option, second `cd`) rend « … ».
- **Port stable par lab, visite sans cookie** (O4, arbitrage Samuel, « C : port stable par lab (Recommandé) », AskUserQuestion session principale, 2026-11-03) — le cockpit d'un lab prend un port préféré dérivé de la racine réelle du lab (sha1, 100 valeurs à partir de 4378), le même à chaque lancement quel que soit l'ordre ; repli port+1 (20 essais) de `serve.mjs` en cas de collision. La marque « vue » de la visite « Par où commencer » reste en localStorage par lab (`vibeflow-cockpit:visite:<lab>`), l'origine étant désormais stable ; plus de cookie. Nouveau module `vf-cockpit-port.mjs`, variable de test `VF_COCKPIT_PORT_BASE`. Suites `test-cockpit-serveur.sh` (PS.*) et `test-cockpit-projet.sh` (O4).
- **Vue d'ensemble, matériau à la iOS** (I2, retour de Samuel, saisie texte, session principale, 2026-11-03 : « le flou sous le titre est trop dense, il faut aussi qu'il ai un radius fort en haut faible en bas, il doit etre comparable au blur iOS ») — `#context` : `blur(24px) saturate(1.8)` (la recette de `.glass`), fond à 30 % d'opacité (55 % avant), coins 22 px en haut et 6 px en bas, filet de lumière ; les deux thèmes. Source : `assets/ui/00-vibeflow.js`. **Reprise (avis de Samuel, Wispr Flow, session principale, 2026-11-03 : « pas de bordure, un flou dégradé qui part du haut gauche et descend, comme le header, en mode iOS 26 »)** : plus de carte, ni bordure, ni rayon, ni ombre ; `#context::before` porte un flou progressif (`blur(22px) saturate(1.6)`, fond `--bg-rgb` à 28 %) masqué par un dégradé radial ancré en haut à gauche (`mask-image` et `-webkit-mask-image`), plein derrière le début du titre, estompé vers le bas et la droite. **Seconde reprise (avis de Samuel, Wispr Flow, session principale, 2026-11-03 : « il y a un gap où il n'y a pas de flou entre le texte vue d'ensemble et le header […] allonger un petit peu le flou pour qu'il aille jusqu'au header »)** : la couche monte jusqu'au haut de l'en-tête, derrière lui (inset haut relatif à `--hh`, jamais une valeur calée sur une largeur), car le dégradé de l'en-tête s'estompe sur sa hauteur et laissait voir la carte nette entre les deux ; le masque (deux couches) garde l'aspect d'avant autour du titre.
- **Fil d'Ariane jamais rogné à tort** (O2, budget revu après la revue de la recette 3) — un segment de moins de 12 caractères (11 au plus) n'est jamais rogné ; la troncature commence par le milieu (segments longs, plancher de 64 px), puis le premier et le dernier ; si le fil déborde encore, les segments du milieu se replient derrière « … » (infobulle : leurs noms). Dès 1 280 px la colonne gauche prend sa largeur naturelle et la recherche cède la première (jamais sous 200 px), puis le nom du projet : plus aucun `min-width` dérivé de la largeur du fil, donc plus de bouton d'en-tête hors de la fenêtre à 1 280-1 320 px (revue F1/F2). Source : `assets/ui/01-vf-responsive.js`.
- **Italique rendu dans les réponses de l'agent** (O3) — `*…*` et `_…_` deviennent `<em>` après l'échappement, hors des spans de code ; bornes de mot : ni `a * b * c`, ni `snake_case_var`, ni `**/*.js`, ni `2*3*4`, ni liste à puces. Patch P23 de `viewer.html`.
- **Chevrons de la Trajectoire nommés** (O6) — « Étape précédente » / « Étape suivante » (aria-label et infobulle ; dictionnaire `78-vf-fr-dict-a.js`). Patch P23.

### Sécurité et robustesse (correction A de la Phase 67, avant toute publication)
- **Chaîne lab piégé -> XSS -> jeton -> exécution de code rompue à trois endroits** — échappement de tout champ du graphe (patch P16), Content-Security-Policy
  par empreintes avec `connect-src 'self'` et en-têtes `nosniff`/`DENY` (P17), « modifier le plan » durci : seuls `plan.mjs` et `build.mjs` du moteur du module
  s'exécutent, jamais un script désigné par un `.cache/` du lab (P15). Suite `test-cockpit-chaine-xss.sh` (navigateur headless, mutants).
- **Aucun script du lab exécuté** — plus de `driver-lock.sh` pris sous le lab, arrêt du serveur par signal sur un PID vérifié, aucune écriture ni lecture à travers un lien symbolique.
- **`claude -p` confiné aussi côté réglages** — `--setting-sources ""` (ni hooks du lab ou de l'utilisateur, ni règle `allow`) et `--strict-mcp-config`, mesurés.
- **Robustesse** — une question courante ne fait plus tomber le serveur, la page rechargée est à jour après un patch, verrou tenu visible en lab plat,
  lab sans code assemblé, masque des secrets étendu, corps JSON non objet refusé, `<!--` neutralisé, timeouts partout.

### Corrigé (relecture adverse SOBR-04 de v2.75.0, avant la publication ; arbitrage Samuel, AskUserQuestion session principale, 2026-11-03, « Corriger maintenant »)
- **`--port` borné à 1024..65515** (65515 = 65535 − 20 essais de repli de serve.mjs : au-delà, le repli sortait de la plage, erreur avalée, serveur orphelin) (F1) — `--port 99999` lançait un serveur qui ne pouvait pas écouter, survivait sans `server.json` et échappait à `stop` ; le lanceur refuse maintenant tout port hors bornes (code 64) avant de lancer quoi que ce soit. Test `PS.12` de `test-cockpit-serveur.sh`.
- **Mode de question hors liste** (F2, patch P14) — `constructor`, `__proto__`, `toString` ou `hasOwnProperty` en `mode` lançaient l'agent avec `--json-schema undefined` ; seuls les modes propres de la table comptent, le reste retombe sur `ask`. Test `Q4b` de `test-cockpit-questions.sh`.
- **Ceinture `doing` éprouvée** (F3) — le refus d'émettre un objet portant une clé `doing` (flux et hello, à toute profondeur) n'était tué par aucune suite ; test `DO` de `test-cockpit-serveur.sh` (le serveur réel, le collecteur seul remplacé par un double).
