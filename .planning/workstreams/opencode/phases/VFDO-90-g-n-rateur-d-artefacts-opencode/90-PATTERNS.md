# Phase 90: Générateur d'artefacts OpenCode - Pattern Map

**Mapped:** 2026-12-03
**Files analyzed:** 34 (fichiers de code, hors `dist/` généré)
**Analogs found:** 31 / 34 (3 sans analog : `node --test`, `generator/*.json`, `dist/`)

Tous les analogs sont suivis par git (vérifié : chemins sous `plugin/` et `scripts/`, aucun miroir `.gsd/capabilities`).
Racine = racine du worktree `opencode-edition` (chemins ci-dessous relatifs au dépôt).

## File Classification

| Fichier nouveau/modifié (sous `plugin/opencode/` sauf mention) | Rôle | Flux | Analog le plus proche | Qualité |
|---|---|---|---|---|
| `package.json` (`"type":"module"`) | config | - | aucun `package.json` sous `plugin/` | no-analog |
| `VERSION`, `module.json`, `CHANGELOG.md` | config | - | `plugin/validator/{VERSION,module.json,CHANGELOG.md}` | exact |
| `README.md` (en-tête `**Version** :`) | doc | - | `plugin/validator/README.md` l. 1-9 | exact |
| `generator/lib/frontmatter.mjs` | utilitaire | transform | `plugin/_internal/runtime-adapter/agent-to-codex.mjs` l. 17-131 | exact |
| `generator/lib/rewrite.mjs` | utilitaire | transform | idem (fonctions pures) + `escapeToml*` l. 133-147 comme style de table de règles | role-match |
| `generator/lib/permissions.mjs` | utilitaire | transform | `agent-to-codex.mjs` l. 158-250 (table figée + digest) | role-match |
| `generator/lib/fsutil.mjs` | utilitaire | file-I/O | `agent-to-codex.mjs` l. 13, 264-271 (`node:fs`, `realpathSync`) | partiel |
| `generator/lib/{agents,skills,commands,assets}.mjs` | service | transform / file-I/O | `agent-to-codex.mjs` `convertAgentToCodexRole` l. 170-250 | role-match |
| `generator/{cli,build}.mjs` | contrôleur CLI | request-response | `agent-to-codex.mjs` l. 252-297 (`formatDigest`, `isMainModule`, CLI) | exact |
| `generator/{rules,topology,perimeter,exceptions}.json` | config | - | aucun JSON de règles ; style JSON : `plugin/validator/module.json` | no-analog |
| `generator/templates/*.md` | gabarit | - | `plugin/conductor/references/team-kernel.md` (ton) ; aucun gabarit généré | no-analog |
| `dist/**` | artefact généré | batch | aucun | no-analog |
| `scripts/check-opencode-drift.sh` | gate bash | request-response | `scripts/check-affirmation-non-mesuree.sh` (tête, codes) | role-match |
| `scripts/check-opencode-dist.sh` | gate bash | request-response | idem | role-match |
| `tests/test-opencode-drift.sh`, `tests/test-opencode-dist.sh` | test bash à mutation | - | `scripts/tests/test-check-affirmation-non-mesuree.sh` | exact |
| `tests/test-opencode-node-suites.sh` | test bash enveloppe | - | `plugin/_internal/runtime-adapter/tests/test-agent-to-codex.sh` | role-match |
| `tests/*.test.mjs` | test node | - | aucun (aucun `node --test` dans le dépôt) | no-analog |
| `plugin/conductor/scripts/check-artifact-fidelity.sh` (modifié) | gate | request-response | lui-même, branche `adapter` l. 511-588 | exact |
| `plugin/conductor/scripts/tests/test-check-artifact-fidelity.sh` (bloc ajouté) | test | - | lui-même, T4 l. 799-822 | exact |
| `README.md`, `README.fr.md` racine (compteurs) | doc | - | `scripts/check-version-sync.sh` l. 58-79, 134-140 | exact |

## Pattern Assignments

### `generator/lib/frontmatter.mjs` (utilitaire, transform)

**Analog :** `plugin/_internal/runtime-adapter/agent-to-codex.mjs`

**Tête et imports** (l. 1-14) : shebang `#!/usr/bin/env node`, commentaire d'en-tête en français (rôle, mesures, « zéro dépendance »), imports `node:` uniquement.
```js
import { readFileSync, writeFileSync, realpathSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
```

**Découpe du frontmatter** (l. 83-131) : `lines = split('\n')`, `lines[0] !== '---'` -> `throw new Error('<module>: frontmatter absent …')`, fermeture cherchée, corps `.replace(/^\n+/, '')`, boucle de clés `^([A-Za-z0-9_-]+):\s*(.*)$`, détection des scalaires bloc `^([>|])([+-]?)\d*\s*$` via `parseBlockScalar` (l. 21-74), dé-guillemetage `"..."`/`'...'` l. 123-127.

Écart à respecter (P90-D-05) : ici le parseur **dé-guillemette** la valeur ; pour OpenCode la `description` doit être recopiée **octet pour octet** (ligne brute, guillemets compris) et lever une erreur si elle n'est pas sur une ligne. Conserver donc aussi la ligne brute (`raw`) dans le résultat. Les listes `- item` sont ignorées par ce parseur (l. 76-82) : `tools:`/`disallowedTools:` des sources sont des chaînes séparées par virgules, pas des listes ; vérifier sur une source réelle avant de s'en remettre.

### `generator/lib/permissions.mjs` (utilitaire, transform) et `agents.mjs`

**Analog :** `agent-to-codex.mjs` l. 158-250.

**Table de correspondance figée + erreur sans repli silencieux** (l. 158-162, 197-207) :
```js
const CLAUDE_TO_CODEX_MODEL = Object.freeze({ opus: '…', sonnet: '…', haiku: '…' });
…
if (!targetModel) {
  throw new Error(`agent-to-codex: modèle source "${sourceModel}" absent de CLAUDE_TO_CODEX_MODEL — aucun repli silencieux, ajouter le mapping avant de convertir ce rôle`);
}
```
Copier ce patron pour la table outil Claude -> action OpenCode (P90-D-04) : `Object.freeze`, outil inconnu = erreur nommée.

**Digest par champ** (l. 183-250) : tableau ordonné `{ field, status, note }`, **un champ jamais absent** même si la source ne le porte pas (memory, tools, vf-internal). Statuts du patron : `PRESERVED`, `MAPPED`, `PRESERVED_BY_OMISSION`, `PENDING`, `LOST`, `ABSENT`. Pour OpenCode, P90-D-14 impose PRESERVED / MAPPED / DEGRADED / LOST ; le gate lit `^champ: STATUT` et fait `sed -E 's/^[^:]+: ([A-Z_]+).*/\1/'` (check-artifact-fidelity.sh l. 531) : **les statuts doivent rester `[A-Z_]+`**, et la note après ` — `.
```js
export function formatDigest(digest) {
  return digest.map((d) => `${d.field}: ${d.status}${d.note ? ` — ${d.note}` : ''}`).join('\n');
}
```
Note de format MAPPED lue par le gate (l. 556-557) : `source "X" ... cible <Mot> "Y"` ; reprendre cette forme pour que `MAPPED` s'affiche `champ(X->Y)`.

### `generator/cli.mjs` (CLI, request-response)

**Analog :** `agent-to-codex.mjs` l. 259-297.

**Garde `isMainModule` avec `realpathSync` des deux côtés** (l. 264-271) — à copier tel quel (piège symlink `/tmp` -> `/private/tmp`) :
```js
function isMainModule() {
  if (process.argv.length < 2) return false;
  try {
    return realpathSync(fileURLToPath(import.meta.url)) === realpathSync(process.argv[1]);
  } catch { return false; }
}
```
**Contrat de sortie** (l. 273-297) : usage manquant -> `console.error('usage: …')` + `process.exit(2)` ; erreur de conversion -> `console.error(\`<outil>: ${err.message}\`)` + `process.exit(1)` ; corps sur `stdout`, **digest sur stderr**. Pour `convert` (P90-D-08) : mêmes flux. Ajouter le code 3 (indéterminé) pour `check-drift` selon P90-D-12. Sous-commandes `generate | check-drift | verify | convert` : dispatch sur `args[0]`, pas de dépendance.

### Gate `check-artifact-fidelity.sh` (modifié) : cible `opencode`

**Analog :** même fichier.

**Où intervenir (lignes lues, l'ordre des branches compte) :**
- l. 191 : parse de `--target` ; l. 346 : message « cible '$TARGET' : non mesuré … (seules --target codex et --target kimi …) » -> mettre « codex, kimi et opencode » et laisser `opencode` passer la garde du `case`.
- Branche `kimi` (déclarée, l. ~480-510) puis `elif [ -n "$ADAPTER_MJS" ] …` (l. 511) = patron à dupliquer en `opencode` : `MEASURE_MODE="opencode-generator"`, `node cli.mjs convert "$ARTIFACT" … 2>"$NODE_ERR" >/dev/null`, échec node -> `echo "[check-artifact-fidelity] échec … node exit $NODE_RC" >&2; exit 3`, `DIGEST_TEXT="$(cat "$NODE_ERR")"`, puis `digest_status`/`digest_note`/`map_and_add` (l. 529-570) réutilisables tels quels.

**Extrait à copier** (l. 518-527, 537-563) : voir fichier ; `map_and_add` mappe `PRESERVED|PRESERVED_BY_OMISSION -> PRESERVED`, `MAPPED -> MAPPED champ(src->tgt)`, `PENDING -> DEGRADED`, défaut `LOST`. **Piège :** `DEGRADED` n'est pas un statut digest reconnu aujourd'hui (il tombe dans `*) LOST`) ; soit le digest OpenCode émet `PENDING`, soit ajouter `DEGRADED) add_verdict DEGRADED` au `case` (changement du gate, donc `Gate-Touche`).

**Nouveau code 1** (hors `--check-judge-command`) : documenter en en-tête, bloc « Exit codes » l. 63-70 (« 1 = --check-judge-command uniquement » devient faux : à réécrire), et la ligne `Usage` l. 47 (`--target codex|kimi|opencode`). Artefact absent du manifeste -> `exit 3`, stdout vide, stderr contenant la chaîne exacte `non mesuré` (contrat T4, voir ci-dessous).

**Attention au flux :** la fonction d'en-tête dit stdout vide pour exit 3 ; ne rien imprimer sur stdout avant la décision de lookup manifeste.

### Test `test-check-artifact-fidelity.sh` (bloc ajouté en fin de suite)

**Analog :** même fichier, T4 (l. 799-822) et en-tête l. 1-60.

**Helpers et forme d'un cas** : `ok`/`ko`/`skip`, un rc, un stdout, un stderr par appel :
```bash
T4_OUT="$(cd "$REPO" && bash "$GATE" --target opencode "$FIXTURE" 2>"$WORK/t4.err")"
T4_RC=$?
if [ "$T4_RC" -eq 3 ]; then ok "T4.rc : …"; else ko "T4.rc : attendu exit 3, obtenu $T4_RC"; fi
if [ -z "$T4_OUT" ]; then ok …; else ko …; fi
if printf '%s' "$T4_ERR" | grep -q "non mesuré"; then ok …; else ko …; fi
```
T4 reste vert **sans modification** (fixture `content-clarity-judge` hors périmètre -> exit 3, stdout vide, « non mesuré »). Ajouter les nouveaux cas **après** le dernier cas existant, sans toucher le commentaire d'en-tête de T4 (l. 1-60 : la liste « T4 — cible inconnue (--target opencode) » reste, c'est voulu). Cas à ajouter : verdicts par champ, description divergente -> rc 1 + `description DIVERGENTE`, artefact hors manifeste -> rc 3, mutation (copie du gate qui force `description` PRESERVED sans comparer) tuée.

### `scripts/check-opencode-drift.sh` et `check-opencode-dist.sh` (gates bash, ≤ 40 lignes pour le premier)

**Analog :** `scripts/check-affirmation-non-mesuree.sh` (tête) ; `scripts/check-version-sync.sh` l. 23-37 (corps court) pour l'enveloppe.

**Tête et conventions** : shebang `#!/usr/bin/env bash`, bloc de commentaire (rôle, codes de sortie, limite de fond), `set -uo pipefail`, racine dérivée de `$0`, jamais du cwd :
```bash
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"   # check-version-sync.sh l. 27 ; ici ../ = plugin/opencode
ok() { echo "[check-version-sync] ✓ $*"; }
ko() { echo "[check-version-sync] ✗ $*" >&2; FAIL=1; }
```
**Codes** (patron l. 21-22 de check-version-sync) : 0 vert, 1 dérive, 2 usage, **3 indéterminé = jamais un vert** (cible absente ou node absent : `[ -x … ] || { echo "… INDÉTERMINÉ …" >&2; exit 3; }`, cf. l. 61-64). Contrainte bash 3.2 : pas de `mapfile`, pas de tableaux associatifs ; comparer par `cmp -s` et `comm` (jamais `diff`, proxifié), `/usr/bin/grep`. Le drift script doit afficher `DERIVE <chemin>` par fichier divergent/absent/en trop et déléguer à `node generator/cli.mjs check-drift "$@"`. Vérifier `command -v node` avant, sinon exit 3. Le gate `check-affirmation-non-mesuree.sh` donne en plus le patron du **drapeau unique** consultatif (l. 55) : non requis ici (les deux gates sont bloquants).

### Suites bash à mutation (`test-opencode-drift.sh`, `test-opencode-dist.sh`)

**Analog :** `scripts/tests/test-check-affirmation-non-mesuree.sh` (l. 1-50).

**Patron** : en-tête listant les mutants, `set -uo pipefail`, `SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/<gate>.sh"`, cas bâtis dans `mktemp -d` (jamais le dépôt réel), compteurs `PASS`/`FAIL`, et **ligne de succès de mutant à forme unique** :
```bash
okmut() { echo "  ✓ MUT-$1 TUE : rc_mutant=$2 attendu $3, rc_original=$4 attendu $5"; PASS=$((PASS + 1)); }
komut() { echo "  ✗ MUT-$1 NON TUE : $2"; …; FAIL=$((FAIL + 1)); }
```
Chaque mutant asserte le rc **exact** sur le mutant ET sur l'original (jamais « rc != 0 »). Un refus du gate de forme (P90-D-13) = une mutation : copier `dist/` dans un `mktemp -d`, y injecter le défaut (ligne `task` dans `permissions`, `model:`, second `mode: primary`, primaire > 300 lignes, etc.), appeler le gate avec `--dist`, attendre rc 1 et le nom du fichier cité, puis rejouer sur l'original (rc 0). Pour le drift : retouche manuelle d'un fichier généré **et** source modifiée sans régénération (copie des modules du périmètre + `--source-root`), puis témoin vert.

Style de sortie final : `== résultat : $pass OK / $fail KO / $skipped SKIP ==` (test-agent-to-codex.sh l. 69), `exit 1` si `fail > 0`.

### `tests/test-opencode-node-suites.sh` (enveloppe `node --test`)

**Analog :** `plugin/_internal/runtime-adapter/tests/test-agent-to-codex.sh` l. 51-89.

**Squelette à copier** :
```bash
set -uo pipefail
TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"
pass=0; fail=0; skipped=0
ok()   { echo "  ✓ $1"; pass=$((pass+1)); }
ko()   { echo "  ✗ $1"; fail=$((fail+1)); }
skip() { echo "  ⊘ SKIP $1"; skipped=$((skipped+1)); }
…
if ! command -v node >/dev/null 2>&1; then
  ko "node introuvable dans le PATH — suite non exécutable"
  echo "== résultat : $pass OK / $fail KO / $skipped SKIP =="; exit 1
fi
WORKDIR="$(mktemp -d)"; trap 'rm -rf "$WORKDIR"' EXIT
```
**Corps** (P90-D-15) : construire la liste de fichiers **par boucle shell** (pas de glob passé à node, pas de `mapfile`), p. ex. `LIST=""; for f in "$TESTS_DIR"/*.test.mjs; do [ -f "$f" ] && LIST="$LIST $f"; done`, refuser une liste vide (ko, jamais un vert vide), puis `node --test $LIST` -- **sous bash** `$LIST` se découpe (zsh non, mais la suite s'exécute en bash). Convertir le rc de node en `ok`/`ko`. Sortie capturée dans `$WORKDIR`, affichée seulement en cas d'échec.

### `*.test.mjs` (node:test) — SANS ANALOG

Aucun `node --test` dans le dépôt (confirmé : `.mjs` existants = `agent-to-codex.mjs`, `vf-cockpit-drift.mjs`, tous testés en bash). Forme conventionnelle minimale proposée :
```js
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { splitFrontmatter } from '../generator/lib/frontmatter.mjs';

test('description recopiée octet pour octet', () => {
  const { raw } = splitFrontmatter('---\nname: x\ndescription: "a: b"\n---\ncorps\n');
  assert.equal(raw.description, '"a: b"');
});
```
Règles : un fichier par bibliothèque (`frontmatter.test.mjs`, `rewrite.test.mjs`, `permissions.test.mjs`, ...), `node:test` + `node:assert/strict` uniquement, fixtures en chaînes ou en `mkdtempSync(join(tmpdir(), …))` nettoyé en `t.after`, chemins résolus par `fileURLToPath(new URL('..', import.meta.url))` (jamais cwd), exports nommés des bibliothèques pour pouvoir les importer (le CLI reste derrière `isMainModule`). Chaque garde a sa mutation rouge ; la linéarité du réécrivain se mesure par comparaison de deux temps (fixture dense vs creuse, même taille), pas par seuil absolu.

### Squelette du module : `VERSION`, `module.json`, `CHANGELOG.md`, `README.md`

**Analog :** `plugin/validator/`.

`VERSION` : `v1.3.6\n` -> pour le nouveau module `v1.0.0` (forme avec préfixe `v`, `tr -d 'v[:space:]'` côté gate).
`module.json` (forme exacte, clés dans cet ordre) :
```json
{
  "name": "validator",
  "version": "v1.3.6",
  "type": "agent-only",
  "description": "…",
  "requires": ["consolidator", "…"]
}
```
Ajouter `"proposable": false` (P90-D-17) ; les modules proposables l'écrivent en 6e ligne (`grep -rn '"proposable"' plugin/*/module.json`). `type` libre sans `doc-only` (`cockpit` : `"skill + scripts + moteur vendorisé"`). `check-version-sync.sh` lit `.version` par `sed 's/.*"version"…/'` : garder `"version"` sur **une seule ligne**.

`README.md`, en-tête (validator l. 7) : la ligne doit contenir `**Version**` puis `vX.Y.Z` (le gate fait `grep '\*\*Version\*\*' | head -1` puis `grep -o 'v[0-9][0-9.]*'`). Le préfixe `> ` de la mission n'est pas dans les modules existants (`**Version** : v1.3.6`) : les deux formes passent ; suivre l'analog. Pas d'autre `v<digits>` **avant** cette ligne dans le README (le premier match de la ligne gagne seulement sur cette ligne, mais la ligne ne doit citer qu'une version).

### Compteurs racine (`README.md`, `README.fr.md`)

**Analog :** `scripts/check-version-sync.sh` ; formes lues par grep, à ne pas reformuler :
- badge : `badge/modules-19` (l. 37, 66) -> 20, dans les deux README ;
- texte EN : `19 modules, each versioned` (l. 72) ; FR : `19 modules, chacun versionné` (l. 76) -> 20 ;
- suites : première occurrence de `[0-9]+ suites` dans chaque README (l. 136) == `find plugin scripts -path '*/tests/test-*.sh' | wc -l` (l. 134) : **190 + nombre de `plugin/opencode/tests/test-*.sh` ajoutés** (node-suites, drift, dist = +3 si ces trois suites ; hors `.test.mjs`). Le chiffre « 190 suites » apparaît aussi dans la ligne d'historique `v2.76.0` (l. 155) mais `head -1` prend la première occurrence (l. 65) : ne modifier que celle-là, pas l'historique. Rejouer `bash scripts/check-version-sync.sh` après chaque plan qui ajoute module ou suite.
- historique en tête (`| \`v2.76.0\``) == `VERSION` racine : **ne pas bumper** (pas de release gouvernance/édition avant décision ; CLAUDE.md « Quand publier »).

Découverte CI des suites : `scripts/ci-shard-suites.sh` l. 22 `find plugin scripts -type f -path '*/tests/test-*.sh' | LC_ALL=C sort` -> `plugin/opencode/tests/test-*.sh` est découvert sans toucher `ci.yml`.

## Shared Patterns

### Bash 3.2 / macOS
**Source :** `scripts/check-version-sync.sh`, `test-agent-to-codex.sh`. `set -uo pipefail`, `ok`/`ko`, pas de `mapfile`, pas de tableaux associatifs, pas de `${v,,}`, `grep -o … | head -1`, parsing `sed`/`grep` plutôt que `jq`. Comparaisons : `cmp -s`, `comm` ; jamais `diff`. Sondes : écrire un fichier puis `bash fichier` (jamais `$(cat <<'EOF'…)` avec apostrophe).

### Codes de sortie
**Source :** `check-version-sync.sh` l. 21-22 et `check-artifact-fidelity.sh` l. 63-70 : 0 vert, 1 dérive, 2 usage, 3 indéterminé (jamais vert, message sur stderr, stdout vide).

### Déterminisme du générateur
**Source :** `agent-to-codex.mjs` (fonction pure, aucune lecture disque cachée). Étendre : tri par comparaison de code units (`a < b ? -1 : a > b ? 1 : 0`, jamais `localeCompare`), LF, aucun horodatage, aucun chemin absolu (`scripts/check-machine-paths.sh` balaie les fichiers suivis), `JSON.stringify(x, null, 2) + '\n'`.

### Traçabilité des commits
**Source :** `CLAUDE.md`. Tout commit touchant `check-artifact-fidelity.sh`, sa suite, un nouveau `scripts/`-gate ou sa suite : un trailer par chemin `Gate-Touche: <chemin> — <raison>` (G-2). Messages en français. Commits par pathspec. Aucune citation de décision sans canal et date ; identifiants `P90-D-xx` préfixés.

### Gates du dépôt qui voient le nouveau module (P90-D-17)
`check-skills.sh --strict`, `check-instruction-budget.sh` (skills ≤ 500 lignes, récursif), `check-machine-paths.sh`, `check-version-sync.sh`, `check-description-fidelity.sh` (PyYAML requis : rc 3 si absent, à déclarer), `check-agents.sh` (ne voit pas `dist/agents/`).

## No Analog Found

| Fichier | Rôle | Flux | Raison |
|---|---|---|---|
| `tests/*.test.mjs` | test node | - | Aucun `node --test` dans le dépôt ; utiliser la forme proposée plus haut |
| `package.json` (`"type":"module"`) | config | - | Aucun `package.json` sous `plugin/` ; les `.mjs` existants s'exécutent par extension. Écrire un JSON minimal `{ "name": "vibeflow-opencode-generator", "private": true, "type": "module" }`, LF, sans dépendance (aucun `node_modules` à committer) |
| `generator/{rules,topology,perimeter,exceptions}.json` | config | - | Aucun JSON déclaratif de ce type ; suivre le style `module.json` (indentation 2, LF, `.gitattributes` force LF sur `*.json`) |
| `generator/templates/*.md` | gabarit | - | Aucun gabarit généré existant ; `vibeflow.md` est écrit à la main (P90-D-02), densité plafonnée à 300 lignes (ADR-029) |
| `dist/**` | artefact | batch | Premier artefact généré et committé du dépôt ; `.gitattributes` force déjà LF sur `.sh/.py/.mjs/.json` mais **pas sur `.md`** : le générateur émet LF lui-même et la dérive se mesure octet par octet (voir P90-D-12) |

## Metadata

**Analog search scope :** `plugin/_internal/runtime-adapter/`, `plugin/conductor/scripts/`, `plugin/validator/`, `plugin/cockpit/module.json`, `scripts/`, `scripts/tests/`, `.gitattributes`, README racine.
**Files scanned :** 14 lus (agent-to-codex.mjs complet ; test-agent-to-codex.sh l. 1-90 ; check-artifact-fidelity.sh l. 1-70 et 495-605 ; sa suite l. 1-60 et 780-830 ; check-version-sync.sh complet ; en-têtes de check-affirmation-non-mesuree.sh et de sa suite ; validator module).
**Pattern extraction date :** 2026-12-03
