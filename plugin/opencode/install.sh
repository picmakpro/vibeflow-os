#!/usr/bin/env bash
# install.sh — amorce facultative de l'édition OpenCode de VibeFlow (92-04, OCED-20, OCED-21,
# P92-D-01, P92-D-02, P92-D-03).
#
# Objet : détecter OpenCode, installer la V2 (>= 2.4) sous confirmation si elle est absente, en V1
# ou illisible, puis poser le plugin par le canal en une commande :
#   opencode plugin add 'github:picmakpro/vibeflow-os#<réf>::path:plugin/opencode'
# Deux formes de la référence : la branche (DEFAULT_REF) avant le premier tag, puis `semver:^2` qui
# suit les tags vX.Y.Z de la discipline de release.
#
# Options : --dry-run (affiche les commandes de mutation, n'en lance aucune) · --yes (consentement
# non interactif) · --ref <réf> · --uninstall · -h.
# Codes : 0 fait ou rien à faire · 1 échec · 3 confirmation absente ou état non vérifiable
#         (jamais un vert) · 64 usage.
#
# Règle : aucun code non montré n'est exécuté. Le programme d'installation V2 est téléchargé dans un
# fichier temporaire, sa taille et son sha256 sont affichés, puis il est lancé après confirmation.
# Une V1 installée par npm n'est jamais touchée (la commande de retrait est affichée, rc 3).
# L'amorce ne lit que la configuration globale (lecture seule) et n'écrit que par
# `opencode plugin add|remove` ; elle ne pose aucune variable VF_* ni OPENCODE_* (OC-D-19).
# Détection de l'installation : lecture du fichier de configuration, jamais la sous-commande de
# liste d'OpenCode (trompeuse, P92-D-02).
# Bash 3.2 (macOS) et Linux ; dépendances : awk, sed, curl ou brew.
set -u

DEFAULT_REF="feat/opencode-edition"
REPO="picmakpro/vibeflow-os"
PLUGIN_SUFFIX="::path:plugin/opencode"
INSTALLER_URL="https://opencode.ai/v2/install"
MIN_MAJOR=2
MIN_MINOR=4
GSD_UNINSTALL_CMD="npx -y @opengsd/gsd-core@^1 --opencode --global --uninstall"

DRY=0; YES=0; UNINSTALL=0; REF="$DEFAULT_REF"

usage() {
  cat <<'EOF'
Usage : install.sh [--dry-run] [--yes] [--ref <réf>] [--uninstall] [-h]
  --dry-run    affiche les commandes d'installation sans en lancer aucune
  --yes        consentement non interactif
  --ref <réf>  référence du dépôt (défaut : feat/opencode-edition ; ensuite semver:^2)
  --uninstall  retire le plugin VibeFlow de la configuration globale d'OpenCode
  -h           cette aide
Codes : 0 fait ou rien à faire · 1 échec · 3 confirmation absente ou état non vérifiable · 64 usage
EOF
}

die_usage() { echo "install.sh : $1" >&2; usage >&2; exit 64; }

# --- arguments -----------------------------------------------------------------------------------
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY=1 ;;
    --yes) YES=1 ;;
    --uninstall) UNINSTALL=1 ;;
    -h|--help) usage; exit 0 ;;
    --ref)
      [ $# -ge 2 ] || die_usage "--ref demande une valeur"
      REF="$2"; shift ;;
    *) die_usage "option inconnue : $1" ;;
  esac
  shift
done

# --ref : validée avant d'entrer dans la moindre commande (T-92-10)
ref_ok() {
  [ -n "$1" ] || return 1
  printf '%s' "$1" | awk 'BEGIN{bad=0} {if ($0 !~ /^[A-Za-z0-9._\/^~:*-]+$/) bad=1} END{exit bad}' || return 1
  case "$1" in *"
"*) return 1 ;; esac
  return 0
}
ref_ok "$REF" || die_usage "--ref invalide (attendu : [A-Za-z0-9._/^~:*-]+)"

SPEC="github:$REPO#$REF$PLUGIN_SUFFIX"
CONF_DIR="${OPENCODE_CONFIG_DIR:-${XDG_CONFIG_HOME:-${HOME:-/nonexistent}/.config}/opencode}"

# --- outils --------------------------------------------------------------------------------------
dry() { echo "[dry-run] $*"; }

# Détection de version : écrit dans VER la forme X.Y[.Z] ; STATE vaut absent | illisible | v1 |
# v2-ancienne | v2-ok.
detect() {
  VER=""
  if ! command -v opencode >/dev/null 2>&1; then STATE="absent"; return; fi
  local out
  out="$(opencode --version 2>/dev/null </dev/null)" || { STATE="illisible"; return; }
  VER="$(printf '%s\n' "$out" | awk '{
    for (i = 1; i <= NF; i++) { t = $i; sub(/^v/, "", t)
      if (t ~ /^[0-9]+[.][0-9]+([.][0-9]+)?/) { print t; exit } } }')"
  if [ -z "$VER" ]; then STATE="illisible"; return; fi
  local maj min
  maj="${VER%%.*}"; min="${VER#*.}"; min="${min%%.*}"
  if [ "$maj" -lt "$MIN_MAJOR" ] 2>/dev/null; then STATE="v1"
  elif [ "$maj" -gt "$MIN_MAJOR" ] 2>/dev/null; then STATE="v2-ok"
  elif [ "$min" -ge "$MIN_MINOR" ] 2>/dev/null; then STATE="v2-ok"
  else STATE="v2-ancienne"; fi
}

# La chaîne exacte figure-t-elle entre guillemets dans la configuration globale ?
spec_configured() {
  local f
  for f in "$CONF_DIR/opencode.json" "$CONF_DIR/opencode.jsonc"; do
    [ -f "$f" ] || continue
    if SPEC_Q="\"$1\"" awk 'BEGIN{q=ENVIRON["SPEC_Q"]} index($0, q){f=1} END{exit f?0:1}' "$f"; then return 0; fi
  done
  return 1
}

# Chaînes VibeFlow de la configuration globale (une par ligne, sans doublon). Seule la chaîne ANCRÉE
# `github:$REPO#…$PLUGIN_SUFFIX` compte (ni un fork, ni une chaîne qui n'en a que la fin) et seules les
# chaînes hors commentaire JSONC (`// …`, `/* … */`, y compris en fin de ligne) sont retenues.
vf_specs() {
  local f
  for f in "$CONF_DIR/opencode.json" "$CONF_DIR/opencode.jsonc"; do
    [ -f "$f" ] && cat "$f"
  done | awk -v suf="$PLUGIN_SUFFIX" -v pre="github:$REPO#" '
    { line = $0; out = ""
      while (length(line) > 0) {
        if (inblk) { e = index(line, "*/"); if (e == 0) { line = ""; break } ; line = substr(line, e + 2); inblk = 0; continue }
        if (!match(line, /"[^"]*"|\/\/|\/\*/)) break
        tok = substr(line, RSTART, RLENGTH); line = substr(line, RSTART + RLENGTH)
        if (tok == "//") break
        if (tok == "/*") { inblk = 1; continue }
        s = substr(tok, 2, length(tok) - 2)
        if (substr(s, 1, length(pre)) == pre && length(s) > length(pre) + length(suf) && substr(s, length(s) - length(suf) + 1) == suf && !seen[s]++) print s
      } }'
}

# Consentement : --yes, ou terminal interactif et réponse affirmative.
confirm() {
  [ "$YES" = 1 ] && return 0
  if [ -t 0 ]; then
    printf '%s [o/N] ' "$1"
    local ans=""
    read -r ans || ans=""
    ans="$(printf '%s' "$ans" | tr '[:upper:]' '[:lower:]')"
    case "$ans" in o|oui|y|yes) return 0 ;; esac
    echo "Refusé : rien n'est installé." >&2
    return 1
  fi
  return 2
}

no_tty_msg() {
  echo "install.sh : confirmation impossible sans terminal interactif. Relancer avec --yes ou depuis un terminal ; rien n'a été installé." >&2
}

# --- --uninstall ---------------------------------------------------------------------------------
if [ "$UNINSTALL" = 1 ]; then
  SPECS="$(vf_specs)"
  rc=0
  if [ -z "$SPECS" ]; then
    echo "Rien à retirer : aucune chaîne VibeFlow dans $CONF_DIR."
  else
    detect
    if [ "$STATE" = "absent" ] && [ "$DRY" = 0 ]; then
      echo "install.sh : opencode est introuvable alors que la configuration porte une chaîne VibeFlow ; retrait non vérifiable." >&2
      exit 3
    fi
    while IFS= read -r s; do
      [ -n "$s" ] || continue
      if [ "$DRY" = 1 ]; then dry "opencode plugin remove '$s'"
      else
        echo "Retrait : opencode plugin remove '$s'"
        opencode plugin remove "$s" </dev/null || { echo "install.sh : échec du retrait de '$s'." >&2; rc=1; }
      fi
    done <<EOF
$SPECS
EOF
  fi
  echo "Le moteur gsd-core n'est pas retiré ici. Pour le retirer, lancer vous-même :"
  echo "  $GSD_UNINSTALL_CMD"
  echo "Le cache du paquet reste en place (opencode plugin remove ne le purge pas)."
  exit "$rc"
fi

# --- installation --------------------------------------------------------------------------------
sha256_of() {
  if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}'
  elif command -v openssl >/dev/null 2>&1; then openssl dgst -sha256 "$1" | awk '{print $NF}'
  else return 1; fi
}

has_hash_tool() { command -v shasum >/dev/null 2>&1 || command -v sha256sum >/dev/null 2>&1 || command -v openssl >/dev/null 2>&1; }

TMPF=""
cleanup() { [ -n "$TMPF" ] && rm -f "$TMPF"; }
trap cleanup EXIT

install_v2() {
  if command -v brew >/dev/null 2>&1; then
    if [ "$DRY" = 1 ]; then dry "brew install opencode"; return 0; fi
    echo "Installation : brew install opencode"
    brew install opencode </dev/null || { echo "install.sh : brew install opencode a échoué." >&2; return 1; }
    return 0
  fi
  if ! command -v curl >/dev/null 2>&1; then
    echo "install.sh : ni brew ni curl : installer OpenCode V2 à la main (https://opencode.ai), puis relancer." >&2
    return 1
  fi
  if [ "$DRY" = 1 ]; then
    dry "curl -fsSL $INSTALLER_URL -o <fichier temporaire>"
    dry "(taille et sha256 affichés, confirmation)"
    dry "bash <fichier temporaire>"
    return 0
  fi
  has_hash_tool || { echo "install.sh : aucun outil d'empreinte (shasum, sha256sum, openssl) : le programme d'installation ne sera pas exécuté." >&2; return 3; }
  TMPF="$(mktemp "${TMPDIR:-/tmp}/vf-opencode-install.XXXXXX")" || { echo "install.sh : mktemp a échoué." >&2; return 1; }
  echo "Téléchargement : curl -fsSL $INSTALLER_URL -o $TMPF"
  curl -fsSL "$INSTALLER_URL" -o "$TMPF" </dev/null || { echo "install.sh : le téléchargement a échoué." >&2; return 1; }
  local size sum
  size="$(wc -c < "$TMPF" | tr -d ' ')"
  sum="$(sha256_of "$TMPF")" || { echo "install.sh : calcul d'empreinte impossible." >&2; return 3; }
  echo "Programme d'installation : taille $size octets, sha256 $sum"
  confirm "Exécuter ce programme d'installation ?"
  case $? in
    0) ;;
    2) no_tty_msg; return 3 ;;
    *) return 3 ;;
  esac
  bash "$TMPF" </dev/null || { echo "install.sh : le programme d'installation a échoué." >&2; return 1; }
  return 0
}

detect
if [ "$STATE" = "v1" ] && command -v npm >/dev/null 2>&1 && npm ls -g --depth=0 opencode-ai >/dev/null 2>&1 </dev/null; then
  echo "OpenCode V1 ($VER) est installé par npm : l'amorce n'y touche pas." >&2
  echo "Le retirer vous-même, puis relancer :" >&2
  echo "  npm uninstall -g opencode-ai" >&2
  exit 3
fi

if [ "$STATE" != "v2-ok" ]; then
  case "$STATE" in
    absent) echo "OpenCode est absent : installation de la V2 (>= $MIN_MAJOR.$MIN_MINOR)." ;;
    illisible) echo "La version d'OpenCode est illisible : installation de la V2 (>= $MIN_MAJOR.$MIN_MINOR)." ;;
    *) echo "OpenCode $VER est trop ancien : installation de la V2 (>= $MIN_MAJOR.$MIN_MINOR)." ;;
  esac
  if [ "$DRY" = 0 ]; then
    if [ "$YES" = 0 ] && ! [ -t 0 ]; then no_tty_msg; exit 3; fi
    confirm "Installer OpenCode V2 ?"
    case $? in 0) ;; 2) no_tty_msg; exit 3 ;; *) exit 3 ;; esac
  fi
  install_v2; irc=$?
  [ "$irc" -eq 0 ] || exit "$irc"
  if [ "$DRY" = 0 ]; then
    hash -r 2>/dev/null
    detect
    if [ "$STATE" = "absent" ]; then echo "install.sh : opencode est introuvable après l'installation." >&2; exit 1; fi
    if [ "$STATE" != "v2-ok" ]; then
      echo "install.sh : version trouvée après installation : ${VER:-illisible} ; minimum requis $MIN_MAJOR.$MIN_MINOR." >&2
      exit 1
    fi
  fi
fi

if spec_configured "$SPEC"; then
  echo "Plugin VibeFlow déjà installé ('$SPEC') : rien à faire."
else
  if [ "$DRY" = 1 ]; then
    dry "opencode plugin add '$SPEC'"
  else
    echo "Pose du plugin : opencode plugin add '$SPEC'"
    opencode plugin add "$SPEC" </dev/null || { echo "install.sh : opencode plugin add a échoué." >&2; exit 1; }
  fi
fi
echo "Prochaine étape : lancer \`opencode\` puis \`/vf-init\`."
exit 0
