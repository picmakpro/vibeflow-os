#!/usr/bin/env bash
# check-profile-ids.sh — vérifie que chaque id des profils de modèles existe encore dans le catalogue d'OpenCode.
# HORS CI : exige OpenCode et le réseau (le catalogue se rafraîchit depuis models.dev). Un id peut disparaître d'un
# fournisseur d'une semaine à l'autre ; ce contrôle le NOMME, il ne le remplace jamais (choisir un remplaçant est
# une décision, pas un geste d'outil).
#
# Usage : check-profile-ids.sh [--profile <nom>]... [--opencode <binaire>] [-h]
#   --profile   venice | openrouter | direct (répétable ; défaut : les trois)
#   --opencode  binaire d'OpenCode (défaut : opencode ; sert aux tests)
# Isolation : `<binaire> models` tourne avec HOME et XDG_* dans un mktemp détruit en sortie, et des valeurs
# factices pour les cinq variables d'OCED-25 : la configuration et l'auth.json réels ne sont ni lus ni écrits.
# Un id est présent seulement s'il égale EXACTEMENT une ligne du catalogue (jamais une sous-chaîne).
# Codes : 0 tous présents · 1 au moins un absent · 3 non vérifié (binaire introuvable, `models` en échec ou sortie
# vide) — jamais 0 dans ce cas · 64 usage.
set -u
export LC_ALL=C
HERE="$(cd "$(dirname "$0")" && pwd)"
PROFILES_DIR="$HERE/../profiles"
OPENCODE=opencode
NAMES=""

usage() { sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; }
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --profile) [ $# -ge 2 ] || { echo "usage : --profile exige un nom" >&2; exit 64; }
               NAMES="$NAMES $2"; shift 2 ;;
    --opencode) [ $# -ge 2 ] || { echo "usage : --opencode exige un binaire" >&2; exit 64; }
                OPENCODE="$2"; shift 2 ;;
    *) echo "option inconnue : $1" >&2; usage >&2; exit 64 ;;
  esac
done
[ -n "$NAMES" ] || NAMES="venice openrouter direct"
for n in $NAMES; do
  case "$n" in
    venice|openrouter|direct) [ -f "$PROFILES_DIR/$n.json" ] || { echo "profil introuvable : $n" >&2; exit 64; } ;;
    *) echo "profil inconnu : $n (venice, openrouter, direct)" >&2; exit 64 ;;
  esac
done

if ! command -v "$OPENCODE" >/dev/null 2>&1 && [ ! -x "$OPENCODE" ]; then
  echo "non vérifié : binaire OpenCode introuvable ($OPENCODE)" >&2
  exit 3
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/home" "$TMP/config" "$TMP/data" "$TMP/state" "$TMP/cache"
FAKE="dummy-not-a-key"
for v in VENICE_API_KEY OPENROUTER_API_KEY ZHIPU_API_KEY DEEPSEEK_API_KEY MOONSHOT_API_KEY; do
  export "$v=$FAKE"
done
if ! HOME="$TMP/home" XDG_CONFIG_HOME="$TMP/config" XDG_DATA_HOME="$TMP/data" XDG_STATE_HOME="$TMP/state" \
     XDG_CACHE_HOME="$TMP/cache" "$OPENCODE" models </dev/null >"$TMP/catalog" 2>"$TMP/err"; then
  echo "non vérifié : « $OPENCODE models » a échoué" >&2
  exit 3
fi
if ! awk 'NF{n++} END{exit !(n>0)}' "$TMP/catalog"; then
  echo "non vérifié : catalogue vide" >&2
  exit 3
fi

absent=0; total=0
for n in $NAMES; do
  awk -F'"' '$2=="model"||$2=="fallback"{print $4}' "$PROFILES_DIR/$n.json" | sort -u >"$TMP/ids"
  while IFS= read -r id; do
    [ -n "$id" ] || continue
    total=$((total+1))
    if ! awk -v id="$id" '$0==id{f=1} END{exit !f}' "$TMP/catalog"; then
      echo "ABSENT $n $id"
      absent=$((absent+1))
    fi
  done <"$TMP/ids"
done
echo "== ids vérifiés : $total, absents : $absent =="
[ "$absent" -eq 0 ] && exit 0
exit 1
