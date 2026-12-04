#!/usr/bin/env bash
# test-gsd-run-opencode.sh — cascade OpenCode de gsd-run.sh (P92-D-06 amendé par P92-D-18, OC-D-23 b).
#
# Règle d'or prouvée : sous le défaut (VF_RUNTIME absent, claude, codex, kimi-code) le script est celui de
# la base, octet pour octet (aucun candidat OpenCode, ni tenté ni nommé) ; les candidats OpenCode
# n'existent que sous VF_RUNTIME=opencode.
#
# Hermétique : `mktemp -d` détruit par trap, HOME factice, `env -i`, faux gsd-tools.cjs qui journalise son
# argv (aucun processus ne lit son entrée ni ne boucle ; stdin = /dev/null). Les mutants sont des copies
# `sed` sous mktemp (OC-D-24 g). REFERENCE : si VF_GSD_RUN_REFERENCE nomme le script de la base, les
# scénarios a, b, b2, c, d, e, f, g et h donnent même code, même journal et même stderr, octet pour octet.
set -uo pipefail

SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/gsd-run.sh"
[ -n "${GSD_RUN_UNDER_TEST:-}" ] && SCRIPT="$GSD_RUN_UNDER_TEST"

PASS=0; FAIL=0
ok() { echo "  ✓ $1"; PASS=$((PASS+1)); }
ko() { echo "  ✗ $1 — attendu [$2] obtenu [$3]"; FAIL=$((FAIL+1)); }
eq() { if [ "$3" = "$2" ]; then ok "$1"; else ko "$1" "$2" "$3"; fi; }
has() { case "$3" in *"$2"*) ok "$1";; *) ko "$1" "contient [$2]" "$3";; esac; }
hasnt() { case "$3" in *"$2"*) ko "$1" "ne contient pas [$2]" "$3";; *) ok "$1";; esac; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
BASH_BIN="$(command -v bash)"
NODE_BIN="$(command -v node || true)"
[ -n "$NODE_BIN" ] || { echo "  ✗ node absent de la machine d'exécution — suite non jouable"; exit 1; }

mk_engine() { # <chemin gsd-tools.cjs> <étiquette>
  mkdir -p "$(dirname "$1")"
  {
    printf '%s\n' "const fs = require('fs');"
    printf '%s\n' "fs.appendFileSync(process.env.FAKE_LOG, JSON.stringify(['$2'].concat(process.argv.slice(2))) + '\n');"
    printf '%s\n' "process.exit(parseInt(process.env.FAKE_RC || '0', 10));"
  } > "$1"
}
ONLYNODE="$TMP/path-only-node"; mkdir -p "$ONLYNODE"; ln -s "$NODE_BIN" "$ONLYNODE/node"

new_lab() { rm -rf "$TMP/$1"; LAB="$TMP/$1/lab"; HOME_T="$TMP/$1/home"; LOG="$TMP/$1/log"; mkdir -p "$LAB" "$HOME_T"; : > "$LOG"; }

# run <script> <path> [VAR=val ...] -- <args…> : cwd = $LAB, env vidé. OUT = stdout+stderr ; ERR = stderr seul.
OUT=""; ERR=""; RC=0
run() {
  local s="$1" p="$2"; shift 2
  local envs=()
  while [ "$#" -gt 0 ] && [ "$1" != "--" ]; do envs+=("$1"); shift; done
  [ "${1:-}" = "--" ] && shift
  ERR="$TMP/stderr.$$"
  OUT="$(cd "$LAB" && env -i HOME="$HOME_T" PATH="$p" FAKE_LOG="$LOG" ${envs[@]+"${envs[@]}"} \
    "$BASH_BIN" "$s" "$@" 2>"$ERR" </dev/null)"; RC=$?
  ERR="$(cat "$ERR")"
}
last() { tail -n 1 "$LOG"; }
count() { wc -l < "$LOG" | tr -d ' '; }

echo "== test-gsd-run-opencode.sh =="

# --- Défaut : o1 à o4 et o10 (VF_RUNTIME absent, claude, codex, kimi-code) -------------------------
DEFAULTS="absent claude codex kimi-code"
rtenv() { case "$1" in absent) echo "VF_DUMMY=1";; *) echo "VF_RUNTIME=$1";; esac; }
for rt in $DEFAULTS; do
  E="$(rtenv "$rt")"
  new_lab o1; mk_engine "$LAB/.opencode/gsd-core/bin/gsd-tools.cjs" ocproj
  run "$SCRIPT" "$ONLYNODE" "$E" -- ping
  eq "o1[$rt]: seul ./.opencode présent → rc 64" "64" "$RC"
  eq "o1[$rt]: journal du faux moteur vide" "0" "$(count)"
  hasnt "o1[$rt]: stderr ne nomme pas .opencode" ".opencode" "$ERR"
  hasnt "o1[$rt]: stderr ne nomme pas --opencode" "--opencode" "$ERR"

  new_lab o2; mk_engine "$HOME_T/.config/opencode/gsd-core/bin/gsd-tools.cjs" ocuser
  run "$SCRIPT" "$ONLYNODE" "$E" -- ping
  eq "o2[$rt]: seul le user OpenCode (HOME/.config/opencode) → rc 64" "64" "$RC"
  new_lab o2b; mk_engine "$TMP/o2b/occfg/gsd-core/bin/gsd-tools.cjs" occfg
  run "$SCRIPT" "$ONLYNODE" "$E" OPENCODE_CONFIG_DIR="$TMP/o2b/occfg" XDG_CONFIG_HOME="$TMP/o2b/xdg" -- ping
  eq "o2[$rt]: seul OPENCODE_CONFIG_DIR → rc 64, journal vide" "64:0" "$RC:$(count)"

  new_lab o3; PD="$TMP/o3/pathdir"; mkdir -p "$PD"; ln -s "$NODE_BIN" "$PD/node"
  printf '#!/bin/sh\nprintf "[\\"path\\"]\\n" >> "$FAKE_LOG"\n' > "$PD/gsd-tools"; chmod +x "$PD/gsd-tools"
  mk_engine "$LAB/.opencode/gsd-core/bin/gsd-tools.cjs" ocproj
  run "$SCRIPT" "$PD" "$E" -- ping
  eq "o3[$rt]: gsd-tools du PATH + ./.opencode → le PATH gagne" '["path"]' "$(last)"

  new_lab o4; mk_engine "$LAB/.claude/gsd-core/bin/gsd-tools.cjs" claude; mk_engine "$LAB/.opencode/gsd-core/bin/gsd-tools.cjs" ocproj
  run "$SCRIPT" "$ONLYNODE" "$E" -- ping
  eq "o4[$rt]: ./.claude + ./.opencode → .claude gagnant" '["claude","ping"]' "$(last)"
done

# o9 (défaut) : message de la base, sans .opencode ni --opencode, avec --claude --local   (ou --global)
new_lab o9d
run "$SCRIPT" "$ONLYNODE" VF_DUMMY=1 -- ping
has "o9[défaut]: message nomme --claude --local   (ou --global)" '--claude --local   (ou --global)' "$ERR"
hasnt "o9[défaut]: ne nomme pas .opencode/gsd-core/bin/gsd-tools.cjs" ".opencode/gsd-core/bin/gsd-tools.cjs" "$ERR"
hasnt "o9[défaut]: ne nomme pas --opencode" "--opencode" "$ERR"

# --- o5 à o9 sous opencode ------------------------------------------------------------------------
OC="VF_RUNTIME=opencode"
new_lab o5a; mk_engine "$LAB/.opencode/gsd-core/bin/gsd-tools.cjs" ocproj
run "$SCRIPT" "$ONLYNODE" "$OC" -- ping
eq "o5: ./.opencode seul résout" '["ocproj","ping"]' "$(last)"

new_lab o5b; mk_engine "$HOME_T/.config/opencode/gsd-core/bin/gsd-tools.cjs" home
run "$SCRIPT" "$ONLYNODE" "$OC" -- ping
eq "o5: user OpenCode (HOME/.config/opencode) seul résout" '["home","ping"]' "$(last)"

new_lab o5c; mk_engine "$HOME_T/.config/opencode/gsd-core/bin/gsd-tools.cjs" home; mk_engine "$TMP/o5c/xdg/opencode/gsd-core/bin/gsd-tools.cjs" xdg
run "$SCRIPT" "$ONLYNODE" "$OC" XDG_CONFIG_HOME="$TMP/o5c/xdg" -- ping
eq "o5: XDG_CONFIG_HOME/opencode prime sur HOME/.config/opencode" '["xdg","ping"]' "$(last)"
mk_engine "$TMP/o5c/ocd/gsd-core/bin/gsd-tools.cjs" ocd
run "$SCRIPT" "$ONLYNODE" "$OC" XDG_CONFIG_HOME="$TMP/o5c/xdg" OPENCODE_CONFIG_DIR="$TMP/o5c/ocd" -- ping
eq "o5: OPENCODE_CONFIG_DIR prime sur XDG_CONFIG_HOME" '["ocd","ping"]' "$(last)"

new_lab o5d; mk_engine "$LAB/.claude/gsd-core/bin/gsd-tools.cjs" claude; mk_engine "$LAB/.opencode/gsd-core/bin/gsd-tools.cjs" ocproj
run "$SCRIPT" "$ONLYNODE" "$OC" -- ping
eq "o5: ./.claude + ./.opencode → .opencode gagnant" '["ocproj","ping"]' "$(last)"

new_lab o5e; mk_engine "$HOME_T/.claude/gsd-core/bin/gsd-tools.cjs" userclaude; mk_engine "$HOME_T/.config/opencode/gsd-core/bin/gsd-tools.cjs" useroc
run "$SCRIPT" "$ONLYNODE" "$OC" -- ping
eq "o5: user Claude + user OpenCode → user OpenCode gagnant" '["useroc","ping"]' "$(last)"

new_lab o5f; mk_engine "$LAB/.opencode/gsd-core/bin/gsd-tools.cjs" ocproj; mk_engine "$TMP/o5f/explicit.cjs" explicit
run "$SCRIPT" "$ONLYNODE" "$OC" GSD_TOOLS="$TMP/o5f/explicit.cjs" -- ping
eq "o5: GSD_TOOLS existant prime toujours" '["explicit","ping"]' "$(last)"

# o6 : sous opencode, ./.claude + gsd-tools sur le PATH → .claude gagne (ordre relatif inchangé)
new_lab o6; PD="$TMP/o6/pathdir"; mkdir -p "$PD"; ln -s "$NODE_BIN" "$PD/node"
printf '#!/bin/sh\nprintf "[\\"path\\"]\\n" >> "$FAKE_LOG"\n' > "$PD/gsd-tools"; chmod +x "$PD/gsd-tools"
mk_engine "$LAB/.claude/gsd-core/bin/gsd-tools.cjs" claude
run "$SCRIPT" "$PD" "$OC" -- ping
eq "o6: opencode, ./.claude + PATH → .claude gagne" '["claude","ping"]' "$(last)"

# o7 : sans HOME, XDG_CONFIG_HOME ni OPENCODE_CONFIG_DIR
new_lab o7
OUT="$(cd "$LAB" && env -i PATH="$ONLYNODE" FAKE_LOG="$LOG" VF_RUNTIME=opencode "$BASH_BIN" "$SCRIPT" ping 2>&1 </dev/null)"; RC=$?
eq "o7: sans HOME ni dossiers de config → rc 64 (jamais le rc 1 de set -u)" "64" "$RC"
case "$OUT" in *" /.config/"*|*", /.config/"*|*"Candidats essayés : /.config/"*) ko "o7: aucun candidat /.config/" "aucun" "$OUT";; *) ok "o7: aucun candidat /.config/ à la racine du disque";; esac
has "o7: note « scope user OpenCode non résolu »" "scope user OpenCode non résolu" "$OUT"
OUT="$(cd "$LAB" && env -i PATH="$ONLYNODE" FAKE_LOG="$LOG" "$BASH_BIN" "$SCRIPT" ping 2>&1 </dev/null)"; RC=$?
eq "o7[défaut]: même environnement → rc 64" "64" "$RC"
has "o7[défaut]: seule la note de la base" "<scope user non résolu : CLAUDE_CONFIG_DIR et HOME absents>" "$OUT"
hasnt "o7[défaut]: pas de note OpenCode" "OpenCode" "$OUT"

# o8 : sentinelles ADR-070 sous opencode
new_lab o8a; mk_engine "$LAB/gsd-core/bin/gsd-tools.cjs" nu
run "$SCRIPT" "$ONLYNODE" "$OC" -- ping
eq "o8: <lab>/gsd-core nu jamais exécuté (rc 64, journal vide)" "64:0" "$RC:$(count)"
new_lab o8b; mkdir -p "$LAB/sub"; mk_engine "$LAB/.opencode/gsd-core/bin/gsd-tools.cjs" ocproj
( cd "$LAB/sub" && env -i HOME="$HOME_T" PATH="$ONLYNODE" FAKE_LOG="$LOG" VF_RUNTIME=opencode "$BASH_BIN" "$SCRIPT" ping >/dev/null 2>&1 </dev/null ); rc8=$?
eq "o8: ./.opencode au-dessus d'un cwd en sous-dossier jamais exécuté (rc 64, journal vide)" "64:0" "$rc8:$(count)"

# o9 (opencode) : message nomme .opencode/gsd-core/bin/gsd-tools.cjs et --opencode
new_lab o9o
run "$SCRIPT" "$ONLYNODE" "$OC" -- ping
has "o9[opencode]: nomme ./.opencode/gsd-core/bin/gsd-tools.cjs" ".opencode/gsd-core/bin/gsd-tools.cjs" "$ERR"
has "o9[opencode]: nomme --opencode" '--opencode --global   (ou --local)' "$ERR"

# o10 : valeur inconnue (bogus, Claude) → avertissement stderr puis défaut Claude, jamais 64 (fix-juge 1)
for bad in bogus Claude; do
  new_lab o10; mk_engine "$LAB/.claude/gsd-core/bin/gsd-tools.cjs" claude
  run "$SCRIPT" "$ONLYNODE" VF_RUNTIME=$bad -- ping
  eq "o10[$bad]: valeur inconnue → rc 0, moteur Claude lancé (défaut)" "0:1" "$RC:$(count)"
  has "o10[$bad]: l'avertissement nomme VF_RUNTIME" "VF_RUNTIME inconnue : $bad" "$ERR"
  hasnt "o10[$bad]: aucun candidat OpenCode nommé" "opencode/gsd-core" "$ERR"
done

# o11 : argv transmis à l'identique sous opencode
new_lab o11; mk_engine "$LAB/.opencode/gsd-core/bin/gsd-tools.cjs" oc
run "$SCRIPT" "$ONLYNODE" "$OC" -- config-set workflow.x "a b" --ws fiab
eq "o11: argv identique (espace, --ws) sous opencode" '["oc","config-set","workflow.x","a b","--ws","fiab"]' "$(last)"

# o12 : mutants (copies sed sous mktemp, qui doivent différer de l'original)
MD="$TMP/mut"; mkdir -p "$MD"
mutate() { # <nom> <expr sed> → $MD/<nom>.sh ; rc 1 si le texte est inchangé
  sed "$2" "$SCRIPT" > "$MD/$1.sh"; ! cmp -s "$SCRIPT" "$MD/$1.sh"
}
# M1 : la réorganisation sous opencode est neutralisée (les candidats OpenCode ne passent plus avant ./.claude)
if mutate m1 's|^elif \[ "${VF_RUNTIME:-}" = "opencode" \] \&\& _try_file "./.opencode|elif [ "${VF_RUNTIME:-}" = "opencode-off" ] \&\& _try_file "./.opencode|'; then
  new_lab m1; mk_engine "$LAB/.claude/gsd-core/bin/gsd-tools.cjs" claude; mk_engine "$LAB/.opencode/gsd-core/bin/gsd-tools.cjs" ocproj
  run "$MD/m1.sh" "$ONLYNODE" "$OC" -- ping
  if [ "$(last)" = '["ocproj","ping"]' ]; then ko "o12: M1 survivant" "o5 échoue" "o5 passe"; else ok "o12: M1 mutant tué (réorganisation neutralisée → o5 échoue)"; fi
else ko "o12: M1 doit différer de l'original" "texte différent" "identique"; fi
# M2 : les candidats OpenCode redeviennent actifs sous le défaut (version abandonnée du plan)
if mutate m2 's|\[ "${VF_RUNTIME:-}" = "opencode" \] \&\& _try_file "./.opencode|_try_file "./.opencode|; s|\[ "${VF_RUNTIME:-}" = "opencode" \] \&\& \[ -n "$_oc_dir" \]|[ -n "$_oc_dir" ]|; s|^if \[ "${VF_RUNTIME:-}" = "opencode" \]; then$|if true; then|'; then
  new_lab m2a; mk_engine "$LAB/.opencode/gsd-core/bin/gsd-tools.cjs" ocproj
  run "$MD/m2.sh" "$ONLYNODE" VF_DUMMY=1 -- ping; r1="$RC"
  new_lab m2b; mk_engine "$HOME_T/.config/opencode/gsd-core/bin/gsd-tools.cjs" ocuser
  run "$MD/m2.sh" "$ONLYNODE" VF_DUMMY=1 -- ping; r2="$RC"
  if [ "$r1" = "64" ] || [ "$r2" = "64" ]; then
    # au moins un des deux scénarios (o1, o2) doit basculer en succès : sinon le mutant survit
    if [ "$r1" = "64" ] && [ "$r2" = "64" ]; then ko "o12: M2 survivant" "o1 ou o2 échoue" "rc $r1/$r2"; else ok "o12: M2 mutant tué (candidats OpenCode actifs sous le défaut → o1 et/ou o2 échoue : rc $r1/$r2)"; fi
  else ok "o12: M2 mutant tué (o1 et o2 échouent : rc $r1/$r2)"; fi
else ko "o12: M2 doit différer de l'original" "texte différent" "identique"; fi

# REFERENCE : script de la base vs script courant, sous VF_RUNTIME absent (code, journal, stderr, octet pour octet)
if [ -n "${VF_GSD_RUN_REFERENCE:-}" ] && [ -f "$VF_GSD_RUN_REFERENCE" ]; then
  REFS="$VF_GSD_RUN_REFERENCE"
  # compare <nom> <setup-fn> <path> [args...] : lance ref puis courant, compare rc, journal et stderr
  snap() { # <script> <path> <fn> [VAR=val...]
    local s="$1" p="$2" fn="$3"; shift 3
    "$fn"
    : > "$LOG"
    run "$s" "$p" ${@+"$@"} -- ping x
    printf '%s\n--%s\n--%s' "$RC" "$(cat "$LOG")" "$ERR"
  }
  cmpref() { # <étiquette> <fn> <path> [VAR=val...]
    local lbl="$1" fn="$2" p="$3"; shift 3
    local a b
    a="$(snap "$REFS" "$p" "$fn" ${@+"$@"})"
    b="$(snap "$SCRIPT" "$p" "$fn" ${@+"$@"})"
    if [ "$a" = "$b" ]; then ok "REFERENCE: scénario $lbl — code, journal et stderr identiques à la base (octet pour octet)"; else ko "REFERENCE: scénario $lbl" "$a" "$b"; fi
  }
  sa() { new_lab ra; mk_engine "$LAB/.claude/gsd-core/bin/gsd-tools.cjs" proj; }
  sb() { new_lab rb; }
  sb2() { new_lab rb2; mk_engine "$LAB/.claude/gsd-core/bin/gsd-tools.cjs" proj; }
  sc() { new_lab rc; mk_engine "$LAB/.claude/gsd-core/bin/gsd-tools.cjs" proj; mk_engine "$HOME_T/.claude/gsd-core/bin/gsd-tools.cjs" user; }
  sd() { new_lab rd; mk_engine "$LAB/.claude/gsd-core/bin/gsd-tools.cjs" proj; mk_engine "$TMP/rd/explicit.cjs" explicit; }
  se() { new_lab re; mk_engine "$LAB/gsd-core/bin/gsd-tools.cjs" nu; }
  sf() { new_lab rf; PDR="$TMP/rf/pathdir"; mkdir -p "$PDR"; ln -s "$NODE_BIN" "$PDR/node"
         printf '#!/bin/sh\nprintf "[\\"path\\"]\\n" >> "$FAKE_LOG"\n' > "$PDR/gsd-tools"; chmod +x "$PDR/gsd-tools"; }
  sg() { new_lab rg; mk_engine "$LAB/.claude/gsd-core/bin/gsd-tools.cjs" proj; }
  sh_() { new_lab rh; mk_engine "$LAB/.opencode/gsd-core/bin/gsd-tools.cjs" ocproj; }
  cmpref a sa "$ONLYNODE"
  cmpref b sb "$ONLYNODE"
  cmpref b2 sb2 "$TMP/path-empty-ref"
  cmpref c sc "$ONLYNODE"
  cmpref d sd "$ONLYNODE" GSD_TOOLS="$TMP/rd/explicit.cjs"
  cmpref e se "$ONLYNODE"
  cmpref f sf "$TMP/rf/pathdir"
  cmpref g sg "$ONLYNODE" FAKE_RC=3
  cmpref h sh_ "$ONLYNODE"
fi

if "$BASH_BIN" -n "$SCRIPT" 2>/dev/null && /bin/bash -n "$SCRIPT" 2>/dev/null; then ok "bash -n (PATH et /bin/bash)"; else ko "bash -n" "ok" "erreur"; fi

echo "== résultat : $PASS ok, $FAIL ko =="
[ "$FAIL" -eq 0 ]
