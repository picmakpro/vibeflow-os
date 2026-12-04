#!/usr/bin/env bash
# test-plugin-v2.sh — enveloppeur bash des suites `node --test` du plugin V2 d'OpenCode (P91-D-15, OCED-19).
#
# Rôle : faire tourner TOUTES les suites de plugin/opencode/tests/plugin/*.test.mjs depuis la CI, qui découvre les
# suites bash par `*/tests/test-*.sh` (scripts/ci-shard-suites.sh) sans qu'on touche .github/workflows/ci.yml.
# Garde anti-vert-à-vide : zéro fichier, zéro test, ou un code de sortie de node non nul = échec ; `node` absent = code 3
# (indéterminé, jamais vert) ; un test `skip` est refusé quand CI=true (une garde réelle non jouée n'est pas un vert).
#
# Délai par test (OC-D-24 g) : `--test-timeout` n'est jamais nul (défaut node = illimité : un test qui pend bloquait la CI et
# laissait des orphelins) ; VF_TEST_TIMEOUT_MS le règle (défaut 900000).
#
# Mutation (OC-D-24 g) : les suites `mut-*.test.mjs` (campagnes de mutation, lourdes) sont EXCLUES par défaut, en CI comme en
# rejeu local ; `VF_MUTATION=1` les inclut. Une campagne se lance donc par un geste explicite, jamais par la découverte des suites.
#
# Environnement : VF_PLUGIN_TESTS_DIR (dossier des suites, défaut <ce dossier>/plugin), VF_NODE (binaire, défaut node),
# VF_TEST_TIMEOUT_MS (délai par test, entier > 0), VF_MUTATION (1 : inclure les suites mut-*).
set -uo pipefail

# NODE_TEST_CONTEXT, hérité d'un lanceur de tests, met `node --test` en mode « enfant » : il rend 0 et n'écrit rien sur
# stdout même quand un test échoue (mesuré sur Node 24.21.0). On le retire avant tout lancement de node.
unset NODE_TEST_CONTEXT

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR="${VF_PLUGIN_TESTS_DIR:-$HERE/plugin}"
NODE="${VF_NODE:-node}"

if ! command -v "$NODE" > /dev/null 2>&1; then
  echo "test-plugin-v2: node absent ($NODE) : résultat indéterminé, jamais vert" >&2
  exit 3
fi

set --
for f in "$DIR"/*.test.mjs; do
  [ -f "$f" ] || continue
  case "$(basename "$f")" in mut-*) [ "${VF_MUTATION:-}" = "1" ] || continue ;; esac
  set -- "$@" "$f"
done
if [ "$#" -eq 0 ]; then
  echo "test-plugin-v2: aucune suite *.test.mjs dans $DIR — vert à vide refusé" >&2
  exit 1
fi

OUT="$(mktemp "${TMPDIR:-/tmp}/vf-plugin-v2.XXXXXX")"
trap 'rm -f "$OUT"' EXIT
TTMO="${VF_TEST_TIMEOUT_MS:-900000}"
case "$TTMO" in ''|*[!0-9]*|0) TTMO=900000 ;; esac
"$NODE" --test --test-reporter=tap "--test-timeout=$TTMO" "$@" > "$OUT" 2>&1
RC=$?

num() { awk -v k="$1" '$1=="#" && $2==k {v=$3} END{print v+0}' "$OUT"; }
has() { awk -v k="$1" '$1=="#" && $2==k {f=1} END{exit f?0:1}' "$OUT"; }
T=$(num tests); P=$(num pass); F=$(num fail); S=$(num skipped)

FAIL=0
if [ "$RC" -ne 0 ]; then echo "test-plugin-v2: node --test a rendu $RC" >&2; FAIL=1; fi
if ! has tests || [ "$T" -eq 0 ]; then echo "test-plugin-v2: aucun test comptabilisé — vert à vide refusé" >&2; FAIL=1; fi
if [ "$F" -gt 0 ]; then FAIL=1; fi
# Un fichier qui ne déclare aucun test est rendu par node comme un « test » nommé d'après le fichier (ok N - x.test.mjs) :
# c'est un vert à vide, refusé.
EMPTY=$(/usr/bin/grep -cE '^ok [0-9]+ - .*\.test\.mjs$' "$OUT" || true)
if [ "${EMPTY:-0}" -gt 0 ]; then echo "test-plugin-v2: $EMPTY fichier(s) sans aucun test déclaré — vert à vide refusé" >&2; /usr/bin/grep -E '^ok [0-9]+ - .*\.test\.mjs$' "$OUT" >&2; FAIL=1; fi
if [ "${CI:-}" = "true" ] && [ "$S" -gt 0 ]; then echo "test-plugin-v2: $S test(s) skip refusé(s) en CI" >&2; FAIL=1; fi

if [ "$FAIL" -ne 0 ]; then
  /usr/bin/grep -E '^(not ok|# fail|# tests)' "$OUT" | head -40 >&2
fi
echo "Résultats : $T tests, $P pass, $F fail, $S skip"
exit "$FAIL"
