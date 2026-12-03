#!/usr/bin/env bash
# check-opencode-drift.sh — gate de dérive de l'édition OpenCode (OCED-08, P90-D-12).
# Rôle : la sortie du générateur doit égaler dist/ committé, fichier par fichier, octet par octet, mode compris.
# Usage : check-opencode-drift.sh [--dist <dir>] [--source-root <plugin>]
# Codes : 0 vert · 1 dérive (une ligne `DERIVE <chemin>` par fichier sur stdout) · 2 usage · 3 indéterminé (jamais un vert).
# Limite de fond : ce gate vit dans le dépôt, la PR qu'il juge peut le modifier.
set -uo pipefail
MOD="$(cd "$(dirname "$0")/.." && pwd)"
if ! command -v node >/dev/null 2>&1; then echo "[check-opencode-drift] INDÉTERMINÉ : node introuvable — aucun verdict" >&2; exit 3; fi
if [ ! -f "$MOD/generator/cli.mjs" ]; then echo "[check-opencode-drift] INDÉTERMINÉ : générateur introuvable — aucun verdict" >&2; exit 3; fi
node "$MOD/generator/cli.mjs" check-drift "$@"
rc=$?
case "$rc" in
  0|1|2|3) exit "$rc" ;;
  *) echo "[check-opencode-drift] INDÉTERMINÉ : code inattendu $rc" >&2; exit 3 ;;
esac
