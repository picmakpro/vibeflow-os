#!/usr/bin/env bash
# check-opencode-dist.sh — gate de forme de dist/ pour l'édition OpenCode (P90-D-13, OCED-03/04/06/07).
# Rôle : refuse une action task, un model, un second primaire, un agent trop long, un contrat de fin absent, une chaîne de
# dispatch hors profondeur 2, un résidu Claude non déclaré, une exception périmée, une clé d'API, une source sans cible.
# Usage : check-opencode-dist.sh [--dist <dir>] [--source-root <plugin>] [--exceptions <fichier>]
# Codes : 0 vert · 1 refus (une ligne `REFUS <code> <chemin> — <détail>` par refus sur stdout) · 2 usage · 3 indéterminé (jamais un vert).
# Limite de fond : ce gate vit dans le dépôt, la PR qu'il juge peut le modifier.
set -uo pipefail
MOD="$(cd "$(dirname "$0")/.." && pwd)"
if ! command -v node >/dev/null 2>&1; then echo "[check-opencode-dist] INDÉTERMINÉ : node introuvable — aucun verdict" >&2; exit 3; fi
if [ ! -f "$MOD/generator/cli.mjs" ]; then echo "[check-opencode-dist] INDÉTERMINÉ : générateur introuvable — aucun verdict" >&2; exit 3; fi
node "$MOD/generator/cli.mjs" verify "$@"
rc=$?
case "$rc" in
  0|1|2|3) exit "$rc" ;;
  *) echo "[check-opencode-dist] INDÉTERMINÉ : code inattendu $rc" >&2; exit 3 ;;
esac
