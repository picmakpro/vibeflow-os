#!/usr/bin/env bash
# test-ensure-deps-runtime.sh — preuves boîte noire de ensure-deps.sh sous VF_RUNTIME (P92-D-04, P92-D-05).
#
# Hermétique : tout vit sous un `mktemp -d` détruit par trap ; HOME factice ; `env -i` à chaque appel ;
# bouchons npx/npm/node/claude dans un PATH jetable (npx et claude journalisent leur argv, aucun ne lit
# son entrée ni ne boucle ; stdin = /dev/null) ; aucun réseau, aucun moteur réel.
#
# Cas : E1 opencode dry-run user · E2 scopes project|local · E3 appliqué + échec npx (étape manuelle) ·
# E4 priorité OPENCODE_CONFIG_DIR > XDG_CONFIG_HOME > HOME/.config · E5 filet #165 sous opencode ·
# E6 legacy inapplicable · E7 défaut == claude, octet pour octet · E8 codex/kimi-code/bogus ·
# E9 mutant tué · REFERENCE (si VF_ENSURE_REFERENCE nomme le script d'avant la phase).
set -uo pipefail

SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/ensure-deps.sh"
[ -n "${ENSURE_DEPS_UNDER_TEST:-}" ] && SCRIPT="$ENSURE_DEPS_UNDER_TEST"
SRC_DIR="$(cd "$(dirname "$0")/.." && pwd)"

PASS=0; FAIL=0
ok() { echo "  ✓ $1"; PASS=$((PASS+1)); }
ko() { echo "  ✗ $1 — attendu [$2] obtenu [$3]"; FAIL=$((FAIL+1)); }
eq() { if [ "$3" = "$2" ]; then ok "$1"; else ko "$1" "$2" "$3"; fi; }
has() { case "$3" in *"$2"*) ok "$1";; *) ko "$1" "contient [$2]" "$3";; esac; }
hasnt() { case "$3" in *"$2"*) ko "$1" "ne contient pas [$2]" "$3";; *) ok "$1";; esac; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
BASH_BIN="$(command -v bash)"

# Bouchons : npx/claude journalisent (argv, une ligne par appel) ; npm view → 1.19.0 ; node → 24.
STUB="$TMP/stub"; mkdir -p "$STUB"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "$STUB_NPX_LOG"\n[ "${FAKE_NPX_RC:-0}" = 0 ] && [ -n "${FAKE_NPX_VERSION_DIR:-}" ] && { mkdir -p "$FAKE_NPX_VERSION_DIR" && echo 1.24.0 > "$FAKE_NPX_VERSION_DIR/VERSION"; }\nexit "${FAKE_NPX_RC:-0}"\n' > "$STUB/npx"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "$STUB_CLAUDE_LOG"\nexit 0\n' > "$STUB/claude"
printf '#!/bin/sh\ncase "$1" in view) echo "\\"1.19.0\\"";; *) exit 1;; esac\n' > "$STUB/npm"
printf '#!/bin/sh\necho 24\n' > "$STUB/node"
chmod +x "$STUB/npx" "$STUB/claude" "$STUB/npm" "$STUB/node"
P="$STUB:/usr/bin:/bin"

new_lab() { # <nom> → LAB, HOME_T, NPXLOG, CLAUDELOG (vides)
  rm -rf "$TMP/$1"; LAB="$TMP/$1/lab"; HOME_T="$TMP/$1/home"; NPXLOG="$TMP/$1/npx.log"; CLAUDELOG="$TMP/$1/claude.log"
  mkdir -p "$LAB" "$HOME_T"; : > "$NPXLOG"; : > "$CLAUDELOG"
}

# run <script> [VAR=val ...] -- [args] : cwd = $LAB, env vidé, stdin /dev/null. OUT = stdout+stderr.
OUT=""; RC=0
run() {
  local s="$1"; shift
  local envs=()
  while [ "$#" -gt 0 ] && [ "$1" != "--" ]; do envs+=("$1"); shift; done
  [ "${1:-}" = "--" ] && shift
  OUT="$(cd "$LAB" && env -i HOME="$HOME_T" PATH="$P" STUB_NPX_LOG="$NPXLOG" STUB_CLAUDE_LOG="$CLAUDELOG" \
    ${envs[@]+"${envs[@]}"} "$BASH_BIN" "$s" "$@" 2>&1 </dev/null)"; RC=$?
}

echo "== test-ensure-deps-runtime.sh =="

# E1 : opencode, dry-run forcé, scope user. check_e1 sert aussi au mutant (E9).
check_e1() { # <script> → 0 si toutes les attentes d'E1 tiennent
  new_lab e1
  run "$1" VF_RUNTIME=opencode VF_ENSURE_DRY_RUN=1 VF_ENSURE_FORCE=1 VF_SCOPE=user --
  local bad=0
  [ "$RC" -eq 0 ] || bad=1
  case "$OUT" in *"(dry-run) npx -y @opengsd/gsd-core@^1 --opencode --global"*) ;; *) bad=1;; esac
  case "$OUT" in *"gsd-core@^1 --claude"*) bad=1;; esac
  [ ! -s "$CLAUDELOG" ] || bad=1
  case "$OUT" in *"Superpowers : inapplicable sous opencode"*) ;; *) bad=1;; esac
  case "$OUT" in *"patch MCP inapplicable sous opencode"*) ;; *) bad=1;; esac
  return $bad
}
new_lab e1
run "$SCRIPT" VF_RUNTIME=opencode VF_ENSURE_DRY_RUN=1 VF_ENSURE_FORCE=1 VF_SCOPE=user --
eq "E1: opencode dry-run user → rc 0" "0" "$RC"
has "E1: ligne d'install --opencode --global" "(dry-run) npx -y @opengsd/gsd-core@^1 --opencode --global" "$OUT"
hasnt "E1: aucune ligne npx en --claude" "gsd-core@^1 --claude" "$OUT"
eq "E1: le bouchon claude n'est jamais appelé" "0" "$(wc -l < "$CLAUDELOG" | tr -d ' ')"
has "E1: Superpowers déclaré inapplicable" "Superpowers : inapplicable sous opencode" "$OUT"
has "E1: patch MCP déclaré inapplicable" "gsd-executor : patch MCP inapplicable sous opencode" "$OUT"
has "E1: résumé Superpowers=inapplicable (opencode)" "Superpowers=inapplicable (opencode)" "$OUT"

# E2 : scopes project et local → --opencode --local
for sc in project local; do
  new_lab e2
  run "$SCRIPT" VF_RUNTIME=opencode VF_ENSURE_DRY_RUN=1 VF_ENSURE_FORCE=1 VF_SCOPE="$sc" --
  has "E2: scope=$sc → --opencode --local" "(dry-run) npx -y @opengsd/gsd-core@^1 --opencode --local" "$OUT"
done

# E3 : appliqué, moteur absent → argv exact du bouchon ; échec npx → étape manuelle --opencode
new_lab e3
run "$SCRIPT" VF_RUNTIME=opencode VF_SCOPE=user --
eq "E3: argv npx exact sous opencode" "-y @opengsd/gsd-core@^1 --opencode --global" "$(cat "$NPXLOG")"
eq "E3: le bouchon claude n'est jamais appelé (appliqué)" "0" "$(wc -l < "$CLAUDELOG" | tr -d ' ')"
new_lab e3b
run "$SCRIPT" VF_RUNTIME=opencode VF_SCOPE=user FAKE_NPX_RC=1 --
has "E3: échec npx → étape manuelle nomme --opencode" '  npx -y "@opengsd/gsd-core@^1" --opencode --global' "$OUT"
hasnt "E3: échec npx → l'étape manuelle ne nomme pas --claude" "--claude" "$OUT"

# E4 : priorité OPENCODE_CONFIG_DIR > XDG_CONFIG_HOME/opencode > HOME/.config/opencode
new_lab e4
mkdir -p "$TMP/e4/ocd/gsd-core" "$TMP/e4/xdg/opencode/gsd-core" "$HOME_T/.config/opencode/gsd-core"
echo 1.1.1 > "$TMP/e4/ocd/gsd-core/VERSION"; echo 2.2.2 > "$TMP/e4/xdg/opencode/gsd-core/VERSION"; echo 3.3.3 > "$HOME_T/.config/opencode/gsd-core/VERSION"
run "$SCRIPT" VF_RUNTIME=opencode OPENCODE_CONFIG_DIR="$TMP/e4/ocd" XDG_CONFIG_HOME="$TMP/e4/xdg" --
has "E4: OPENCODE_CONFIG_DIR prime (skip, 1.1.1)" "GSD déjà présent (@opengsd/gsd-core 1.1.1, skip)" "$OUT"
run "$SCRIPT" VF_RUNTIME=opencode XDG_CONFIG_HOME="$TMP/e4/xdg" --
has "E4: sans OPENCODE_CONFIG_DIR, XDG_CONFIG_HOME/opencode prime (2.2.2)" "GSD déjà présent (@opengsd/gsd-core 2.2.2, skip)" "$OUT"
run "$SCRIPT" VF_RUNTIME=opencode --
has "E4: sans les deux, HOME/.config/opencode (3.3.3)" "GSD déjà présent (@opengsd/gsd-core 3.3.3, skip)" "$OUT"
eq "E4: aucun appel npx dans les trois cas" "0" "$(wc -l < "$NPXLOG" | tr -d ' ')"

# E5 : filet #165 sous opencode (lab = dépôt git, moteur dans <lab>/.opencode/gsd-core)
new_lab e5
(cd "$LAB" && git init -q . 2>/dev/null); mkdir -p "$LAB/.opencode/gsd-core"; echo 1.0.0 > "$LAB/.opencode/gsd-core/VERSION"
run "$SCRIPT" VF_RUNTIME=opencode VF_ENSURE_DRY_RUN=1 -- --upgrade-engine
has "E5: sans VF_SCOPE → --opencode --local" "(dry-run) npx -y @opengsd/gsd-core@^1 --opencode --local" "$OUT"
has "E5: le message nomme ./.opencode/gsd-core" "moteur trouvé dans ./.opencode/gsd-core : scope project dérivé" "$OUT"

# E6 : legacy inapplicable sous opencode
new_lab e6
mkdir -p "$HOME_T/.claude/get-shit-done"; echo 1.42.3 > "$HOME_T/.claude/get-shit-done/VERSION"
run "$SCRIPT" VF_RUNTIME=opencode VF_ENSURE_DRY_RUN=1 --
has "E6: ligne legacy inapplicable" "état legacy : inapplicable sous opencode" "$OUT"
hasnt "E6: aucun message de migration" "migration" "$OUT"
hasnt "E6: aucun nettoyage legacy" "Artefacts legacy" "$OUT"
has "E6: le moteur est vu absent → install --opencode" "(dry-run) npx -y @opengsd/gsd-core@^1 --opencode --global" "$OUT"

# E7 : défaut == claude, octet pour octet, quatre scénarios
scenario() { # <n> <script> [VAR=val...] : lance le scénario n dans $LAB/$HOME_T neufs ; OUT
  local n="$1" s="$2"; shift 2
  new_lab "e7s$n"
  case "$n" in
    1) run "$s" VF_ENSURE_DRY_RUN=1 VF_ENSURE_FORCE=1 VF_SCOPE=user "$@" -- ;;
    2) run "$s" VF_ENSURE_DRY_RUN=1 VF_ENSURE_FORCE=1 VF_SCOPE=project "$@" -- ;;
    3) run "$s" VF_SCOPE=user "$@" -- ;;
    4) mkdir -p "$HOME_T/.claude/gsd-core"; echo 1.14.0 > "$HOME_T/.claude/gsd-core/VERSION"
       run "$s" VF_SCOPE=user "$@" -- ;;
  esac
}
for n in 1 2 3 4; do
  scenario "$n" "$SCRIPT"; a="$OUT"; arc="$RC"
  scenario "$n" "$SCRIPT" VF_RUNTIME=claude; b="$OUT"; brc="$RC"
  # Les sorties ne portent aucun chemin du lab (HOME_T/LAB dépendent du nom de scénario, identique ici).
  if [ "$a" = "$b" ] && [ "$arc" = "$brc" ]; then ok "E7: scénario $n — VF_RUNTIME absent == claude (octet pour octet)"; else ko "E7: scénario $n" "sorties identiques" "absent=[$a] claude=[$b]"; fi
  hasnt "E7: scénario $n — aucune mention d'opencode" "opencode" "$a"
  case "$n" in 1) has "E7: scénario 1 — ligne --claude --global" "--claude --global" "$a";; esac
done
scenario 3 "$SCRIPT"
eq "E7: appliqué, moteur absent → argv npx --claude" "-y @opengsd/gsd-core@^1 --claude --global" "$(cat "$NPXLOG")"

# E8 : codex, kimi-code gardent le défaut ; bogus → 64
for rt in codex kimi-code; do
  new_lab e8
  run "$SCRIPT" VF_RUNTIME="$rt" VF_ENSURE_DRY_RUN=1 VF_ENSURE_FORCE=1 VF_SCOPE=user --
  eq "E8: VF_RUNTIME=$rt → rc 0" "0" "$RC"
  has "E8: VF_RUNTIME=$rt → ligne GSD en --claude" "(dry-run) npx -y @opengsd/gsd-core@^1 --claude --global" "$OUT"
  hasnt "E8: VF_RUNTIME=$rt → aucune erreur d'usage" "VF_RUNTIME invalide" "$OUT"
done
for bad in bogus Claude; do
  new_lab e8b
  run "$SCRIPT" VF_RUNTIME=$bad VF_ENSURE_DRY_RUN=1 VF_ENSURE_FORCE=1 VF_SCOPE=user --
  eq "E8: VF_RUNTIME=$bad → rc 0 (défaut Claude, jamais 64)" "0" "$RC"
  has "E8: VF_RUNTIME=$bad → avertissement nommant VF_RUNTIME" "VF_RUNTIME inconnue : $bad" "$OUT"
  has "E8: VF_RUNTIME=$bad → ligne GSD en --claude" "(dry-run) npx -y @opengsd/gsd-core@^1 --claude --global" "$OUT"
  hasnt "E8: VF_RUNTIME=$bad → aucune mention d'opencode" "--opencode" "$OUT"
done

# E10 : le résumé final reflète l'état APRÈS application (F4, OC-D-25 d) : le moteur posé par l'installeur dans le projet
# (chemin absent au démarrage du script) ne se lit plus « manquant ». Même défaut, même correctif sous claude et opencode.
for rt in opencode claude; do
  new_lab "e10$rt"
  run "$SCRIPT" VF_RUNTIME=$rt VF_SCOPE=project FAKE_NPX_VERSION_DIR="$LAB/.$rt/gsd-core" --
  has "E10 $rt: install appliquée → « GSD installé via npx »" "GSD installé via npx." "$OUT"
  has "E10 $rt: le résumé dit GSD=présent après l'application" "Résumé : GSD=présent" "$OUT"
  hasnt "E10 $rt: jamais GSD=manquant juste après une install réussie" "GSD=manquant" "$OUT"
  new_lab "e10f$rt"
  run "$SCRIPT" VF_RUNTIME=$rt VF_SCOPE=project FAKE_NPX_RC=1 FAKE_NPX_VERSION_DIR="$LAB/.$rt/gsd-core" --
  has "E10 $rt: install en échec → le résumé reste GSD=manquant" "Résumé : GSD=manquant" "$OUT"
  new_lab "e10d$rt"
  run "$SCRIPT" VF_RUNTIME=$rt VF_SCOPE=project VF_ENSURE_DRY_RUN=1 FAKE_NPX_VERSION_DIR="$LAB/.$rt/gsd-core" --
  has "E10 $rt: dry-run (rien posé) → le résumé reste GSD=manquant" "Résumé : GSD=manquant" "$OUT"
done

# E9 : mutant (--opencode → --claude) tué par E1
MUT="$TMP/mut/ensure-deps.sh"; mkdir -p "$TMP/mut"
sed 's/--opencode"/--claude"/' "$SCRIPT" > "$MUT"
if cmp -s "$SCRIPT" "$MUT"; then
  ko "E9: le mutant doit différer de l'original" "texte différent" "identique"
elif check_e1 "$MUT"; then
  ko "E9: mutant survivant (GSD_RUNTIME_FLAG neutralisé non détecté par E1)" "E1 échoue" "E1 passe"
else
  ok "E9: mutant tué (--opencode remplacé par --claude → E1 échoue)"
fi

# REFERENCE : script d'avant la phase vs script courant, quatre scénarios, jumeaux, mêmes cwd/HOME/PATH
if [ -n "${VF_ENSURE_REFERENCE:-}" ] && [ -f "$VF_ENSURE_REFERENCE" ]; then
  mkdir -p "$TMP/twin-ref" "$TMP/twin-cur"
  cp "$VF_ENSURE_REFERENCE" "$TMP/twin-ref/ensure-deps.sh"; cp "$SCRIPT" "$TMP/twin-cur/ensure-deps.sh"
  cp "$SRC_DIR/inject-mcp-tools.sh" "$TMP/twin-ref/"; cp "$SRC_DIR/inject-mcp-tools.sh" "$TMP/twin-cur/"
  for n in 1 2 3 4; do
    scenario "$n" "$TMP/twin-ref/ensure-deps.sh"; r="$OUT"; rrc="$RC"
    scenario "$n" "$TMP/twin-cur/ensure-deps.sh"; c="$OUT"; crc="$RC"
    if [ "$r" = "$c" ] && [ "$rrc" = "$crc" ]; then ok "REFERENCE: scénario $n — sortie identique à l'avant-phase (octet pour octet, rc $crc)"; else ko "REFERENCE: scénario $n" "$r" "$c"; fi
  done
fi

# Syntaxe
if "$BASH_BIN" -n "$SCRIPT" 2>/dev/null && /bin/bash -n "$SCRIPT" 2>/dev/null; then ok "bash -n (PATH et /bin/bash)"; else ko "bash -n" "ok" "erreur"; fi

echo "== résultat : $PASS ok, $FAIL ko =="
[ "$FAIL" -eq 0 ]
