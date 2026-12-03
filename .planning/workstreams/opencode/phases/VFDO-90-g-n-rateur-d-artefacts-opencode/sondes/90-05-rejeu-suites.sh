#!/usr/bin/env bash
# 90-05-rejeu-suites.sh — rejoue toutes les suites découvertes par la CI (ci-shard-suites.sh --all), reprenable.
# usage : 90-05-rejeu-suites.sh [--neuf] [<fichier de résultat>]
# Une ligne `PASS|FAIL <rc> <suite>` est ajoutée au fil de l'eau au fichier de résultat (hors dépôt, défaut
# ${TMPDIR:-/tmp}/vf-90-05-rejeu-suites.txt) ; une suite déjà consignée est sautée ; --neuf vide le fichier.
# Sorties de suites dans un dossier mktemp (jamais dans le dépôt). bash 3.2.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../../../../../.." && pwd)"
NEUF=0
if [ "${1:-}" = "--neuf" ]; then NEUF=1; shift; fi
RES="${1:-${TMPDIR:-/tmp}/vf-90-05-rejeu-suites.txt}"
echo "fichier de résultat : $RES"
if [ "$NEUF" -eq 1 ]; then : > "$RES"; fi
[ -f "$RES" ] || : > "$RES"
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
export GW_MODE=sans-mutants
cd "$ROOT" || exit 3
bash scripts/ci-shard-suites.sh --all > "$W/liste" 2>/dev/null || { echo "liste des suites indisponible" >&2; exit 3; }
set --
while IFS= read -r t <&3; do set -- "$@" "$t"; done 3< "$W/liste"
for t in "$@"; do
  if awk -v s="$t" '$3 == s { f = 1 } END { exit f ? 0 : 1 }' "$RES"; then continue; fi
  bash "$t" </dev/null > "$W/out" 2>&1; rc=$?
  if [ "$rc" -eq 0 ]; then echo "PASS $rc $t" >> "$RES"; else echo "FAIL $rc $t" >> "$RES"; fi
done
awk '$1 == "PASS" { p++ } $1 == "FAIL" { f++ } END { printf "%d PASS / %d FAIL\n", p, f }' "$RES"
awk '$1 == "FAIL"' "$RES"
