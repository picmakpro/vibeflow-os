#!/usr/bin/env bash
# check-no-api-key.sh — gate anti-clé de l'édition OpenCode (92-03, P92-D-13, OC-D-09, OCED-25).
#
# Objet : refuser tout motif de clé API dans les fichiers suivis de plugin/opencode/ (dist/ compris,
# OC-D-21), ou dans un dossier / fichier désigné (une configuration générée par vf-config.mjs).
#
# Univers : par défaut `git ls-files plugin/opencode` (compté avant tout verdict) ; --dir <d> (répétable,
# tous les fichiers réguliers sous d) et --file <f> (répétable) le remplacent.
#
# Motifs (balayage awk seul, LC_ALL=C, aucune expression d'intervalle : portable BWK / mawk / gawk) :
#   - formes connues : OpenRouter (préfixe v1 + 64 hexadécimaux), DeepSeek (32 hexadécimaux après le
#     préfixe sk), Moonshot (40 alphanumériques ou plus après sk), Zhipu (32 hexadécimaux, un point,
#     16 alphanumériques), Venice (clé d'inférence ou d'administration suivie d'au moins 8 caractères) ;
#   - génériques : champ de clé API, en-tête Authorization Bearer, variable *_API_KEY suivis d'un littéral
#     de 16 caractères ou plus ; et un champ de clé API entre guillemets dont la valeur n'est pas l'une
#     des cinq références admises (reference-non-admise : autre {env:...}, {file:...}, littéral court).
# Références admises : {env:VENICE_API_KEY}, {env:OPENROUTER_API_KEY}, {env:ZHIPU_API_KEY},
# {env:DEEPSEEK_API_KEY}, {env:MOONSHOT_API_KEY}.
#
# Sortie : une ligne `fichier:ligne:fournisseur` par constat sur stdout ; la VALEUR TROUVÉE N'EST JAMAIS
# IMPRIMÉE. Bilan sur stderr. Le gate ne se balaie pas lui-même : ses motifs s'assemblent à l'exécution.
#
# Codes : 0 propre · 1 clé trouvée · 2 non vérifiable (univers vide, balayage en échec : jamais un vert) · 64 usage.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
MODDIR="plugin/opencode"

usage() {
  cat <<'USAGE'
check-no-api-key.sh [--dir <dossier>]... [--file <fichier>]...

  --dir <d>    Balaie tous les fichiers réguliers sous d (répétable).
  --file <f>   Balaie le fichier f (répétable).
  (sans option) fichiers suivis de plugin/opencode/ du dépôt qui contient ce script.
  -h, --help   Cette aide.

Sortie : fichier:ligne:fournisseur (jamais la valeur). Codes : 0 propre · 1 clé trouvée · 2 non vérifiable · 64 usage.
USAGE
}

DIRS=(); FILES=()
while [ $# -gt 0 ]; do
  case "$1" in
    --dir)  shift; [ $# -gt 0 ] || { echo "[check-no-api-key] --dir attend une valeur" >&2; exit 64; }
            DIRS+=("$1") ;;
    --dir=*)  DIRS+=("${1#--dir=}") ;;
    --file) shift; [ $# -gt 0 ] || { echo "[check-no-api-key] --file attend une valeur" >&2; exit 64; }
            FILES+=("$1") ;;
    --file=*) FILES+=("${1#--file=}") ;;
    -h|--help) usage; exit 0 ;;
    *) echo "[check-no-api-key] argument inconnu : $1" >&2; usage >&2; exit 64 ;;
  esac
  shift
done

TMP_LIST="$(mktemp)"; TMP_HITS="$(mktemp)"; TMP_ERR="$(mktemp)"
trap 'rm -f "$TMP_LIST" "$TMP_HITS" "$TMP_ERR"' EXIT

WORKDIR="$ROOT"
if [ "${#DIRS[@]}" -eq 0 ] && [ "${#FILES[@]}" -eq 0 ]; then
  command -v git >/dev/null 2>&1 || { echo "[check-no-api-key] git introuvable : NON VÉRIFIABLE" >&2; exit 2; }
  git -C "$ROOT" ls-files -z -- "$MODDIR" > "$TMP_LIST" 2>/dev/null || true
else
  WORKDIR="$(pwd)"
  FIND=/usr/bin/find; [ -x "$FIND" ] || FIND=find
  for d in ${DIRS[@]+"${DIRS[@]}"}; do
    [ -d "$d" ] || { echo "[check-no-api-key] dossier introuvable : $d : NON VÉRIFIABLE" >&2; exit 2; }
    "$FIND" "$d" -type f -print0 >> "$TMP_LIST" 2>/dev/null || { echo "[check-no-api-key] énumération en échec : $d" >&2; exit 2; }
  done
  for f in ${FILES[@]+"${FILES[@]}"}; do
    [ -f "$f" ] || { echo "[check-no-api-key] fichier introuvable : $f : NON VÉRIFIABLE" >&2; exit 2; }
    printf '%s\0' "$f" >> "$TMP_LIST"
  done
fi

# Univers compté AVANT le verdict (par tr, pas awk RS NUL : BWK ne le prend pas).
UNIVERS="$(LC_ALL=C tr '\0' '\n' < "$TMP_LIST" | LC_ALL=C awk 'END { print NR+0 }')"
if [ "${UNIVERS:-0}" -eq 0 ]; then
  echo "[check-no-api-key] univers vide : NON VÉRIFIABLE (jamais un vert)" >&2
  exit 2
fi

# Commentaires awk sans apostrophe : le programme vit entre quotes simples.
( cd "$WORKDIR" && LC_ALL=C xargs -0 awk '
  function run(s, cls) { return match(s, "^" cls "+") ? RLENGTH : 0 }
  function bound(s, p) { return p <= 1 ? 1 : (substr(s, p - 1, 1) !~ /[0-9A-Za-z]/) }
  function admitted(v,   i) {
    for (i = 1; i <= NREF; i++) if (v == REF[i]) return 1
    return 0
  }
  # forme connue : rend le fournisseur ou vide
  function provider(s,   st, tail, pos, k, i, after, n, left, rest, off, l, j, pf) {
    for (j = 1; j <= 2; j++) {
      pf = VPFX[j]; pos = 1
      while ((k = index(substr(s, pos), pf)) > 0) {
        i = pos + k - 1
        if (run(substr(s, i + length(pf)), "[A-Za-z0-9_-]") >= 8) return "venice"
        pos = i + 1
      }
    }
    pos = 1
    while ((k = index(substr(s, pos), ORPFX)) > 0) {
      i = pos + k - 1
      if (run(substr(s, i + length(ORPFX)), "[0-9a-f]") >= 64) return "openrouter"
      pos = i + 1
    }
    pos = 1
    while ((k = index(substr(s, pos), SKP)) > 0) {
      i = pos + k - 1
      if (bound(s, i)) {
        after = substr(s, i + length(SKP)); n = run(after, "[0-9A-Za-z]")
        if (n >= 40) return "moonshot"
        if (n == 32 && (run(after, "[0-9a-f]") == 32 || run(after, "[0-9A-F]") == 32)) return "deepseek"
      }
      pos = i + 1
    }
    rest = s; off = 0
    while (match(rest, /[0-9A-Za-z]+[.][0-9A-Za-z]+/)) {
      st = RSTART
      left = substr(rest, st, index(substr(rest, st), ".") - 1)
      l = length(left)
      tail = substr(rest, st + l + 1)
      if (l == 32 && run(left, "[0-9a-f]") == 32 && run(tail, "[0-9A-Za-z]") == 16) return "zhipu"
      rest = tail
    }
    return ""
  }
  # motifs génériques : rend generique, reference-non-admise ou vide
  function generic(s,   lc, rest, off, a, vpos, c, q, r2, e, val, res, p, pre) {
    lc = tolower(s); res = ""
    rest = lc; off = 0
    while (match(rest, "api[_-]?key[\"\047]?[ \t]*[:=][ \t]*")) {
      a = off + RSTART; vpos = a + RLENGTH; off = a; rest = substr(lc, off + 1)
      c = substr(s, vpos, 1)
      if (c == "\"" || c == "\047") {
        r2 = substr(s, vpos + 1); e = index(r2, c); val = (e > 0) ? substr(r2, 1, e - 1) : r2
        if (admitted(val)) continue
        if (length(val) >= 16 && run(val, "[A-Za-z0-9._-]") == length(val)) return "generique"
        pre = (a > 1) ? substr(s, a - 1, 1) : ""
        if (pre !~ /[A-Za-z0-9_]/ && res == "") res = "reference-non-admise"
      } else if (run(substr(s, vpos), "[A-Za-z0-9._-]") >= 16) return "generique"
    }
    rest = lc; off = 0
    while (match(rest, "authorization[\"\047]?[ \t]*[:=][ \t]*[\"\047]?bearer[ \t]+")) {
      vpos = off + RSTART + RLENGTH; off = off + RSTART; rest = substr(lc, off + 1)
      if (run(substr(s, vpos), "[A-Za-z0-9._-]") >= 16) return "generique"
    }
    return res
  }
  BEGIN {
    NREF = split("VENICE OPENROUTER ZHIPU DEEPSEEK MOONSHOT", NM, " ")
    for (i = 1; i <= NREF; i++) REF[i] = "{" "env:" NM[i] "_API_" "KEY" "}"
    SKP = "s" "k" "-"
    ORPFX = SKP "or" "-" "v" "1" "-"
    VPFX[1] = "VENICE" "_" "INFERENCE" "_" "KEY" "_"
    VPFX[2] = "VENICE" "_" "ADMIN" "_" "KEY" "_"
  }
  {
    p = provider($0)
    if (p == "") p = generic($0)
    if (p != "") print FILENAME ":" FNR ":" p
  }
' < "$TMP_LIST" > "$TMP_HITS" 2> "$TMP_ERR" ) 
RC=$?
if [ "$RC" -ne 0 ] || [ -s "$TMP_ERR" ]; then
  echo "[check-no-api-key] balayage en échec (rc=$RC) : NON VÉRIFIABLE" >&2
  sed -n '1,5p' "$TMP_ERR" >&2
  exit 2
fi

N="$(LC_ALL=C awk 'END { print NR+0 }' < "$TMP_HITS")"
echo "[check-no-api-key] $N constat(s) sur $UNIVERS fichier(s)" >&2
if [ "$N" -gt 0 ]; then cat "$TMP_HITS"; exit 1; fi
exit 0
