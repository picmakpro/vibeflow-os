---
phase: 92-installation-providers-et-profils-de-mod-les
plan: 08
status: passed
requirements: [OCED-27, OCED-20]
commits: [601ca384, 6c696361, cde87a74, 95d6dcae]
---

# 92-08 — documentation d'installation FR et EN, parité, CHANGELOG (P92-D-15, P92-D-17)

## Constat docs
- Module : `VERSION` v1.0.0 (Phase 90), non bumpée. HEAD de départ `623514a0`. Fichiers présents : README, CHANGELOG, VERSION, `install.sh`, `tools/vf-config.mjs`, `tools/vf-model-probe.mjs`.
- Options relevées sur les outils réels (`install.sh -h`, usage de `vf-config.mjs`, `vf-model-probe.mjs`) : `install.sh [--dry-run] [--yes] [--ref <réf>] [--uninstall] [-h]`, codes 0/1/3/64 ; `vf-config.mjs models <profil> [--set a=m] [--fallback <rôle>] [--with-providers] [--known-agents] [--opencode] [--dry-run] [--undo]`, `depth`, `show <profil>`, cibles `--file|--project|--global` ; sonde : `--profile` ou `--model`+`--role`, `--opencode`, `--witness`, `--timeout-s`, `--keep-lab`, `--json`, codes 0/1/3/64.
- `VF_ALLOW_TOOLS` (relevé dans `lib/plugin.js`, `lib/tool-policy.js`, README « Plugin V2 ») : posé par le HEAD ; noms exacts séparés par virgules ou espaces, aucun joker, dans l'environnement du processus OpenCode, outil ouvert sans garde, déclaré au démarrage. La doc le dit donc au présent.
- Clés de limites retenues (17 = longueur de la liste unique de la suite) : base P92-D-15 (9 : profondeur-2, fin-de-tour-non-bloquante, memoire-200-lignes, sans-statusline, sans-taskstop, question-interdite-workers, v1-refusee, cohabitation-claude, canal-branche-mobile) ; OC-D-20 index-gsd-non-construit ; OC-D-22 c skills-creation-lab-hors-perimetre (inclut `infrastructure-audit` et les champs perdus `effort`, `omitClaudeMd`, `model`, relevés au README) ; OC-D-24 a outils-liste-blanche ; P91-D-14 hooks-non-pontes ; README du module shell-contourne-edit-deny, chemins-non-normalises, id-session-enfant, gardes-chemins-claude.

## Livré
- `plugin/opencode/docs/INSTALL.fr.md` et `INSTALL.md` : dix sections, 24 blocs de code identiques, 17 marqueurs de limites, V2 avant tout `plugin add`, `curl` de l'amorce dans un fichier puis lecture puis `--dry-run`.
- `plugin/opencode/README.md` : une ligne de renvoi (ligne `**Version**` intacte).
- `plugin/opencode/tests/test-install-docs.sh` : 61 assertions (PARITE, LIMITES, STRUCTURE, DECISIONS, PRESENCE, ORDRE, CLES, MACHINE, LIENS, 7 mutants dont le retrait de chacune des 17 clés et le sens inverse).
- `plugin/opencode/CHANGELOG.md` : sous-section « Phase 92 » sous v1.0.0 ; `VERSION` inchangé.

## Vérifs (HEAD cde87a74)
- `bash tests/test-install-docs.sh` : `== résultat : 61 ok, 0 ko ==` sous bash et zsh ; 7 lignes `mutant`.
- verify du plan 2 : `parite=0 n=17`, `doublons=0` ; `check-no-api-key.sh --file` sur les deux docs rc 0 ; gate complet du module rc 0.
- `scripts/check-machine-paths.sh` rc 0 ; `scripts/check-gate-touche.sh` rc 0 ; `plugin/conductor/scripts/check-ajout-retrait.sh --strict` COUVERT rc 0 ; `check-version-sync.sh` : aucun ✗ sur `plugin/opencode`, rc 1 préexistant (compteur « 196 suites » des README racine contre 202, dévolu à 92-09).
- Affirmations vérifiées contre le code : options d'`install.sh` (aide réelle), `vf-config.mjs` (dry-run réels : `depth`, `--set` accepté pour un agent connu, refusé sinon, `--fallback coder`), tableau des modèles relu dans `profiles/*.json`, comportement des commandes natives (`native/commands/*.md`), avertissement de la sonde (bac synthétique `probe-lab.mjs`, T-92-19 ; contenu et consignes partent chez le fournisseur du modèle sondé ou le service gratuit).

## Déviations
- P92-D-40 : le bloc `export VENICE_API_KEY=<key>` est neutre en langue (le plan écrit `<votre clé>`) : les blocs de code doivent être identiques en FR et EN ; `<votre clé>` reste dit en prose. Le gate anti-clé ne le signale pas.
- P92-D-41 : `/vf-models` est cité par ses commandes natives (92-07) ; l'outil `show` est cité par `node "$VF_OPENCODE_ROOT/tools/vf-config.mjs"` (OC-D-21) ; aucune commande ne cite `.opencode/scripts|references|memory`.
- P92-D-42 : le plan prévoit un test suite « mutants de la parité » ; un mutant supplémentaire (un caractère changé dans un bloc) et un contrôle du gate anti-clé sur une référence non admise ont été ajoutés. Aucun harnais `mutate.mjs` (OC-D-24 g).
- P92-D-43 : la limite `cohabitation-claude` s'appuie uniquement sur des faits du dépôt (données du lab sous `.claude/`, `claude` lancé depuis un shell OpenCode, README « Plugin V2 ») ; la décision du plan ne détaille pas d'autre point et aucun comportement de lecture des dossiers Claude par OpenCode n'est affirmé.
- P92-D-44 : « profondeur-2 » et « sans-statusline » sont formulées à partir d'OC-D-04 (topologie aplatie) et de la ligne « notify.sh conservés » de DECISIONS, avec la mention « non mesuré » pour les notifications (statut « non vérifié » au registre).
- Pas de trailer Gate-Touche : aucun gate, hook ni `ci.yml` touché (la suite de parité n'est pas une suite de gate).

## Non mesuré (écrit tel quel dans la doc)
Priorité `auth.json` sur l'environnement (R19), coupure du prompt Venice (R11, P92-H-02), épinglage OpenRouter (R20, P92-H-04), application de `agents.<id>.model` aux agents du plugin (P92-H-03). Le canal par branche exige que la branche soit poussée (geste Phase 93) : l'URL brute d'`install.sh` n'a pas été testée sur le réseau.

## Points ouverts
- Compteur « N suites » des README racine : 92-09 (la suite `test-install-docs.sh` s'y ajoute : 202).
- Le job CI de 92-09 doit lancer `tests/test-install-docs.sh`.
- Cases à cocher pour le manager : 92-08 (OCED-27 ; moitié « doc » d'OCED-20 ; critère de succès 5, moitié doc).
