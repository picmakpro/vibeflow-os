---
phase: 92-installation-providers-et-profils-de-mod-les
plan: 05
status: passed
requirements: [OCED-24, OCED-22]
commits: [300a9f9e, ae4002aa, a5382a8a]
---

# 92-05 — écrivain de configuration vf-config.mjs et éditeur JSONC (P92-D-10..12)

## Livré
- `plugin/opencode/tools/lib/jsonc.mjs` : analyseur JSONC à positions (commentaires, virgules finales, BOM, CRLF), `parseJsonc`, `getAt`, `setAt`, `unsetAt`, `detectIndent`, `JsoncError` (ligne, colonne), `JsoncPathError`. Aucun import, aucun accès disque. `jsonc.test.mjs` : 20 tests (J1-J10).
- `plugin/opencode/tools/vf-config.mjs` : `models <profil>` (`--set`, `--fallback`, `--with-providers`, `--known-agents`, `--opencode`, `--dry-run`, `--undo`), `depth`, `show`. Cibles `--file` > `--project` > `--global`. Découverte des ids connus : `--known-agents`, sinon `opencode debug agents --standalone`, sinon disque (`dist/agents` ∪ `<config>/agents` ∪ `./.opencode/agents`, `.compact.md` exclus), source toujours dite.
- `plugin/opencode/tools/lib/config-io.mjs` : cible, écriture atomique (mode conservé, lien suivi), registre `<fichier>.vf-undo.json` (600), diff, `--undo` (élagage des objets créés puis vides ; suppression d'un fichier créé par l'outil). Extrait de vf-config.mjs (P92-D-22).
- `plugin/opencode/tests/vf-config.test.mjs` : 27 tests (M1-M15, K1-K2, S1, C1, A1, usage, undo). Six fixtures sous `tests/fixtures/vf-config/`.

## Vérifs
- `node --test jsonc.test.mjs` : 20/20, rc 0. `vf-config.test.mjs` : 27/27, rc 0 (verify awk du plan : rc 0, `# tests 26` puis 27).
- verify manuels du plan : dry-run (une ligne `+ ... vf-coder`, cmp rc 0), fichier invalide `rc=2`, `show venice` sans clé : `variables manquantes : VENICE_API_KEY`, `orchestrator : profil venice/glm-5-3-flash-uncensored`, `models inconnu --file x.json` : `rc=64`.
- `test-opencode-node-suites.sh` rc 0 (25 fichiers), `test-opencode-dist.sh` rc 0 (45 OK), `check-machine-paths` rc 0, `check-no-api-key` rc 0 (386 fichiers, fixtures comprises), `check-gate-touche` DECLARE rc 0, `check-ajout-retrait --strict` COUVERT rc 0.
- Mutants (copies sous le scratchpad, sans `mutate.mjs`, OC-D-24 g) : filtre « id connu » retiré, test « valeur déjà égale » retiré, pose de la virgule manquante retirée : 3 tués (le 2e a exigé un test ajouté : « une valeur déjà égale n'entre pas dans le registre »).
- Aucun processus `vf-mut-`/`vfv-` restant.

## Déviations
- P92-D-22 : module `tools/lib/config-io.mjs` ajouté hors `files_modified` : vf-config.mjs dépassait 300 lignes (hook ADR-035). Cinq fonctions et trois classes d'erreur y vivent.
- P92-D-23 : `--set` avec un profil : le profil ne sert alors qu'à `--with-providers` (écrire un seul agent, pas tout le profil). `--fallback` écrit uniquement les rôles cités.
- P92-D-24 : le registre porte, pour une clé absente, `created` (plus court préfixe absent) en plus de `path`/`had`, et `created_file` quand l'outil a créé le fichier : sans cela `--undo` laisse des `"agent": {}` vides. Aucun nom de type clé n'y entre (M15).
- P92-D-25 : la sortie de `opencode debug agents` n'est lue que comme JSON ; le format « une ligne par id » est réservé à `--known-agents` (un bouchon qui imprime du texte libre ne doit pas créer d'ids). Bug trouvé par K2 et corrigé.
- Tâches 1 à 3 : un commit chacune ; les tests ont été écrits en même temps que le code (pas de rouge préalable), sensibilité prouvée par les mutants.
- Pas de trailer Gate-Touche : aucun chemin de gate, hook ou ci.yml touché.

## Hypothèses non mesurées (rappel)
P92-H-02 (Venice coupe déjà son prompt système), P92-H-03 (`agents.<id>.model` s'applique aux agents du plugin), P92-H-04 (épinglage OpenRouter honoré) : non vérifiées ici, relèvent de la Phase 93. OCED-24 dit `small_model` : la forme V2 écrite est `agents.title.model` (P92-D-10bis). Aucun OpenCode réel n'a été lancé (bouchons Node).

## Points ouverts
- `check-version-sync.sh` rc 1 : compteur « 196 suites » des README racine contre 201 réel, préexistant, dévolu à 92-09.
- `/vf-models` et `/vf-init` (92-07) appellent `vf-config.mjs`; la doc (92-08) doit dire où se règle la liste blanche d'outils (OC-D-24 a) : l'outil n'y touche jamais.
- Cases à cocher pour le manager : 92-05 (OCED-24 ; moitié « depth » d'OCED-22).
