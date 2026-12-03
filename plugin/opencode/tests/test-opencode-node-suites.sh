#!/usr/bin/env bash
# test-opencode-node-suites.sh — lance les `node --test` du module opencode (tests/*.test.mjs).
# Rôle : les premiers node --test du dépôt tournent en CI sans toucher .github/workflows/ci.yml,
# car scripts/ci-shard-suites.sh découvre tout */tests/test-*.sh (P90-D-15). La liste des fichiers
# est construite par les paramètres positionnels (aucun glob transmis à node, aucun tableau bash 4).
# Compatible macOS bash 3.2. Codes : 0 vert, 1 rouge (node absent, liste vide, test rouge).
set -uo pipefail
TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"
pass=0; fail=0; skipped=0
ok()   { echo "  ✓ $1"; pass=$((pass+1)); }
ko()   { echo "  ✗ $1"; fail=$((fail+1)); }
skip() { echo "  ⊘ SKIP $1"; skipped=$((skipped+1)); }
final() { echo "== résultat : $pass OK / $fail KO / $skipped SKIP =="; [ "$fail" -gt 0 ] && exit 1; exit 0; }

if ! command -v node >/dev/null 2>&1; then
  ko "node introuvable dans le PATH — suite non exécutable"
  final
fi

set --
for f in "$TESTS_DIR"/*.test.mjs; do
  if [ -f "$f" ]; then set -- "$@" "$f"; fi
done
if [ "$#" -eq 0 ]; then
  ko "aucun *.test.mjs dans $TESTS_DIR"
  final
fi
N="$#"

WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT
node --test "$@" >"$WORKDIR/node.out" 2>&1
rc=$?
if [ "$rc" -eq 0 ]; then
  ok "node --test : $N fichier(s) de test, rc 0"
else
  ko "node --test : rc $rc sur $N fichier(s)"
  cat "$WORKDIR/node.out"
fi
final
