#!/usr/bin/env bash
# test-driver-lock-opencode.sh — lecteur d'identite de session racine de driver-lock.sh sous OpenCode
# (Phase 91, plan 91-02, OCED-15 moitie script, P91-D-05). Ordre de lecture : (1) VF_SESSION_ID non vide ;
# (2) OPENCODE_SESSION_ID non vide -> racine lue dans $VF_SESSIONS_DIR/<id>, non resolue = refus
# no-session-id d'acquire/takeover, JAMAIS de repli sur CLAUDE_CODE_SESSION_ID ; (3) CLAUDE_CODE_SESSION_ID.
#
# O1  VF_SESSION_ID l'emporte sur CLAUDE_CODE_SESSION_ID        O2  enfant indexe -> racine dans session_ids
# O3  identite non resolue : acquire refuse, aucun verrou, aucune generation, pas de repli sur Claude
# O4  idem pour takeover (verrou perime intact)                 O5  reclaim : refus no-session-id inchange
# O6  deux enfants d'une meme racine = meme driver, sans doublon
# O7  OPENCODE_SESSION_ID sans VF_SESSIONS_DIR -> no-session-id
# O8  noms hostiles (../planted, a/b, a b, x;y) -> no-session-id, jamais root-evil
# O9  contenus d'index hostiles (vide, root,b, root b, 1re ligne vide) -> no-session-id
# O10 recover journalise la racine ; jamais refuse pour l'identite
# O11 non-regression sans variable OpenCode ni VF_SESSION_ID    O12 VF_SESSION_ID avant OPENCODE_SESSION_ID
# O13 sous OpenCode, VF_SESSION_ID hostile (virgule, espace, .., ;) -> no-session-id, acquire ET takeover (OC-D-24 d)
# O14 VF_RUNTIME=opencode + VF_SESSION_ID hostile (sans OPENCODE_SESSION_ID) -> no-session-id
# O15 VF_RUNTIME=opencode sans aucun id (CLAUDE_CODE_SESSION_ID heritee) -> no-session-id, jamais de repli sur Claude
# O16 sous Claude Code (ni OPENCODE_SESSION_ID ni VF_RUNTIME) : VF_SESSION_ID hostile INCHANGE (assaini comme avant)
# Mutants (copie mutee du script, remplacement exact, cas rejoue, « non tue » = FAIL) :
#   M-DL-1 refus d'acquire neutralise -> O3        M-DL-2 repli sur CLAUDE_CODE_SESSION_ID -> O3
#   M-DL-3 validation du nom retiree -> O8         M-DL-4 ordre (2) avant (1) -> O12
#   M-DL-5 refus de takeover neutralise -> O4      M-DL-6 validation du contenu retiree -> O9
#   M-DL-7 validation de VF_SESSION_ID retiree -> O13   M-DL-8 repli Claude sous VF_RUNTIME=opencode -> O15
#   M-DL-9 VF_RUNTIME ne declenche plus le contexte OpenCode -> O14
# Sans diff ni timeout ; compatible bash 3.2 et GNU.

set -uo pipefail
cd "$(dirname "$0")/../.."
SCRIPT="$(pwd)/scripts/driver-lock.sh"

# Desarmement : un poste qui tourne sous OpenCode ou Claude Code poserait ces variables.
unset VF_SESSION_ID OPENCODE_SESSION_ID VF_SESSIONS_DIR CLAUDE_CODE_SESSION_ID VF_RUNTIME

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
export VF_DRIVER_LOCK="$WORK_DIR/DRIVER.lock"
IDX="$WORK_DIR/sessions"
mkdir -p "$IDX"

PASS=0; FAIL=0
assert()     { if [[ "$2" == *"$3"* ]]; then echo "  ✅ PASS — $1"; PASS=$((PASS+1)); else echo "  ❌ FAIL — $1"; echo "     attendu: $3"; echo "     obtenu:  $2"; FAIL=$((FAIL+1)); fi; }
assert_not() { if [[ "$2" != *"$3"* ]]; then echo "  ✅ PASS — $1"; PASS=$((PASS+1)); else echo "  ❌ FAIL — $1"; echo "     interdit: $3"; echo "     obtenu:   $2"; FAIL=$((FAIL+1)); fi; }
assert_exit(){ if [ "$2" -eq "$3" ]; then echo "  ✅ PASS — $1"; PASS=$((PASS+1)); else echo "  ❌ FAIL — $1 (exit $2 ≠ $3)"; FAIL=$((FAIL+1)); fi; }
json_ok() { printf '%s' "$1" | python3 -I -c 'import json,sys; json.load(sys.stdin)' 2>/dev/null; }

age_stale() {
  local lock="$1" old; old=$(( $(date +%s) - 999999 ))
  if [ -L "$lock" ]; then
    local gen; gen="$(readlink "$lock")"
    [ -f "$lock/meta" ] && sed -i.bak "s/^heartbeat_epoch=.*/heartbeat_epoch=$old/" "$lock/meta" 2>/dev/null
    rm -f "$lock/meta.bak" 2>/dev/null
    touch -t 202001010000 "$(dirname "$lock")/$gen" 2>/dev/null || true
  elif [ -f "$lock/meta" ]; then
    sed -i.bak "s/^heartbeat_epoch=.*/heartbeat_epoch=$old/" "$lock/meta" && rm -f "$lock/meta.bak"
  else
    touch -t 202001010000 "$lock" 2>/dev/null || true
  fi
}

reset_lock() { rm -rf "$WORK_DIR"/DRIVER.lock* "$WORK_DIR"/gen-leftover 2>/dev/null; }
set_idx() { printf '%s\n' "$2" > "$IDX/$1"; }   # set_idx <session> <racine>
gens() { find "$WORK_DIR" -maxdepth 1 -name '*.gen.*' 2>/dev/null | wc -l | tr -d ' '; }

# Rejoue le script $1 avec l'environnement (variables passees par `env`) ; sortie dans $OUT, code dans $RC.
# Les arguments de forme NOM=valeur (NOM en majuscules) vont a `env`, les autres (verbe, --owner=…) au script.
run() {
  local s="$1" a; shift
  local -a ev=() av=()
  for a in "$@"; do
    case "$a" in
      [A-Z]*=*) ev[${#ev[@]}]="$a" ;;
      *)        av[${#av[@]}]="$a" ;;
    esac
  done
  OUT="$(env ${ev[@]+"${ev[@]}"} bash "$s" ${av[@]+"${av[@]}"} 2>/dev/null)"; RC=$?
}

# ---------------------------------------------------------------------------------------------
# Cas. Chacun prend le script a juger en argument (rejoue tel quel contre les mutants).
# ---------------------------------------------------------------------------------------------
case_O1() { local s="$1"; reset_lock
  run "$s" VF_SESSION_ID=root-a CLAUDE_CODE_SESSION_ID=cc-x acquire --owner=M
  assert "O1.1 — VF_SESSION_ID l'emporte sur CLAUDE_CODE_SESSION_ID" "$OUT" '"session_ids": ["root-a"]'; }

case_O2() { local s="$1"; reset_lock; set_idx child-1 root-a
  run "$s" OPENCODE_SESSION_ID=child-1 VF_SESSIONS_DIR="$IDX" acquire --owner=M
  assert_exit "O2.1 — enfant indexe : acquis (exit 0)" "$RC" 0
  assert "O2.2 — session_ids porte la racine" "$OUT" '"session_ids": ["root-a"]'; }

case_O3() { local s="$1"; reset_lock
  run "$s" OPENCODE_SESSION_ID=child-9 VF_SESSIONS_DIR="$IDX" CLAUDE_CODE_SESSION_ID=cc-x acquire --owner=M
  assert_exit "O3.1 — enfant sans entree d'index : refus (exit 1)" "$RC" 1
  json_ok "$OUT"; assert_exit "O3.2 — JSON valide" $? 0
  assert "O3.3 — acquired false" "$OUT" '"acquired": false'
  assert "O3.4 — reason no-session-id" "$OUT" '"reason": "no-session-id"'
  assert "O3.5 — hint present" "$OUT" '"hint": "'
  assert_not "O3.6 — jamais de repli sur CLAUDE_CODE_SESSION_ID" "$OUT" 'cc-x'
  [ ! -e "$VF_DRIVER_LOCK" ] && [ ! -L "$VF_DRIVER_LOCK" ]; assert_exit "O3.7 — aucun verrou cree" $? 0
  assert "O3.8 — aucune generation laissee" "$(gens)" "0"; }

case_O4() { local s="$1"; reset_lock
  # Verrou perime pose par un autre owner, sous identite resolue.
  run "$s" VF_SESSION_ID=root-old acquire --owner=OLD
  age_stale "$VF_DRIVER_LOCK"
  local before; before="$(readlink "$VF_DRIVER_LOCK" 2>/dev/null)"
  run "$s" OPENCODE_SESSION_ID=child-9 VF_SESSIONS_DIR="$IDX" CLAUDE_CODE_SESSION_ID=cc-x takeover --owner=NEW
  assert_exit "O4.1 — takeover sous identite non resolue : refus (exit 1)" "$RC" 1
  assert "O4.2 — reason no-session-id" "$OUT" '"reason": "no-session-id"'
  assert "O4.3 — acquired false" "$OUT" '"acquired": false'
  local st; st="$(env VF_SESSION_ID=root-old bash "$s" status 2>/dev/null)"
  assert "O4.4 — verrou perime intact : meme owner" "$st" '"owner": "OLD"'
  assert "O4.5 — meme generation" "$(readlink "$VF_DRIVER_LOCK" 2>/dev/null)" "$before"; }

case_O5() { local s="$1"; reset_lock
  run "$s" VF_SESSION_ID=root-a acquire --owner=M
  run "$s" OPENCODE_SESSION_ID=child-9 VF_SESSIONS_DIR="$IDX" CLAUDE_CODE_SESSION_ID=cc-x reclaim --owner=M
  assert_exit "O5.1 — reclaim sous identite non resolue : refus (exit 1)" "$RC" 1
  assert "O5.2 — reason no-session-id" "$OUT" '"reason": "no-session-id"'; }

case_O6() { local s="$1"; reset_lock; set_idx child-1 root-a; set_idx child-2 root-a
  run "$s" OPENCODE_SESSION_ID=child-1 VF_SESSIONS_DIR="$IDX" acquire --owner=M
  run "$s" OPENCODE_SESSION_ID=child-2 VF_SESSIONS_DIR="$IDX" acquire --owner=M
  assert_exit "O6.1 — child-2 acquire idempotent (exit 0)" "$RC" 0
  assert "O6.2 — session_ids reste [root-a]" "$OUT" '"session_ids": ["root-a"]'
  run "$s" OPENCODE_SESSION_ID=child-2 VF_SESSIONS_DIR="$IDX" reclaim --owner=M
  assert_exit "O6.3 — child-2 reclaim reussit (exit 0)" "$RC" 0
  local st; st="$(env bash "$s" status 2>/dev/null)"
  assert "O6.4 — aucun doublon apres reclaim" "$st" '"session_ids": ["root-a"]'; }

case_O7() { local s="$1"; reset_lock
  run "$s" OPENCODE_SESSION_ID=child-1 acquire --owner=M
  assert_exit "O7.1 — sans VF_SESSIONS_DIR : refus (exit 1)" "$RC" 1
  assert "O7.2 — reason no-session-id" "$OUT" '"reason": "no-session-id"'; }

case_O8() { local s="$1" n; reset_lock
  mkdir -p "$WORK_DIR/o8/idx"; printf 'root-evil\n' > "$WORK_DIR/o8/planted"; printf 'root-evil\n' > "$WORK_DIR/o8/idx/a"
  for n in '../planted' 'a/b' 'a b' 'x;y'; do
    reset_lock
    run "$s" "OPENCODE_SESSION_ID=$n" VF_SESSIONS_DIR="$WORK_DIR/o8/idx" acquire --owner=M
    assert "O8 — nom hostile « $n » : no-session-id" "$OUT" '"reason": "no-session-id"'
    assert_not "O8 — nom hostile « $n » : jamais root-evil" "$OUT" 'root-evil'
  done; }

case_O9() { local s="$1" n c; reset_lock
  mkdir -p "$WORK_DIR/o9"
  # Contenus : vide ; root,b ; root b ; premiere ligne vide puis root-a.
  for n in 'vide' 'virgule' 'espace' 'ligne1vide'; do
    : > "$WORK_DIR/o9/$n"
    case "$n" in
      virgule)    printf 'root,b\n' > "$WORK_DIR/o9/$n" ;;
      espace)     printf 'root b\n' > "$WORK_DIR/o9/$n" ;;
      ligne1vide) printf '\nroot-a\n' > "$WORK_DIR/o9/$n" ;;
    esac
    reset_lock
    run "$s" "OPENCODE_SESSION_ID=$n" VF_SESSIONS_DIR="$WORK_DIR/o9" acquire --owner=M
    assert "O9 — entree d'index « $n » : no-session-id" "$OUT" '"reason": "no-session-id"'
  done; }

case_O10() { local s="$1" last; reset_lock
  run "$s" VF_SESSION_ID=root-old acquire --owner=OLD
  age_stale "$VF_DRIVER_LOCK"
  run "$s" VF_SESSION_ID=root-r recover --owner=NEW
  assert_exit "O10.1 — recover avec VF_SESSION_ID (exit 0)" "$RC" 0
  last="$(tail -1 "$WORK_DIR/DRIVER.lock.events.log" 2>/dev/null)"
  assert "O10.2 — journal porte la racine" "$last" '"session_id": "root-r"'
  reset_lock
  run "$s" VF_SESSION_ID=root-old acquire --owner=OLD
  age_stale "$VF_DRIVER_LOCK"
  run "$s" OPENCODE_SESSION_ID=child-9 VF_SESSIONS_DIR="$IDX" recover --owner=NEW
  assert_exit "O10.3 — recover sous identite non resolue : jamais refuse (exit 0)" "$RC" 0
  last="$(tail -1 "$WORK_DIR/DRIVER.lock.events.log" 2>/dev/null)"
  assert "O10.4 — journal avec session_id vide" "$last" '"session_id": ""'; }

case_O11() { local s="$1"; reset_lock
  run "$s" CLAUDE_CODE_SESSION_ID=cc-x acquire --owner=M
  assert "O11.1 — CLAUDE_CODE_SESSION_ID seul : [cc-x]" "$OUT" '"session_ids": ["cc-x"]'
  reset_lock
  run "$s" acquire --owner=M
  assert "O11.2 — aucune variable : session_ids vide" "$OUT" '"session_ids": []'
  assert_exit "O11.3 — aucune variable : acquis (exit 0)" "$RC" 0
  reset_lock
  run "$s" VF_SESSION_ID= acquire --owner=M
  assert "O11.4 — VF_SESSION_ID pose vide : comme non pose" "$OUT" '"session_ids": []'
  reset_lock
  run "$s" VF_SESSION_ID= CLAUDE_CODE_SESSION_ID=cc-x acquire --owner=M
  assert "O11.5 — VF_SESSION_ID vide + Claude : [cc-x]" "$OUT" '"session_ids": ["cc-x"]'; }

case_O12() { local s="$1"; reset_lock; set_idx child-1 root-a
  run "$s" VF_SESSION_ID=root-v OPENCODE_SESSION_ID=child-1 VF_SESSIONS_DIR="$IDX" acquire --owner=M
  assert "O12.1 — VF_SESSION_ID avant OPENCODE_SESSION_ID" "$OUT" '"session_ids": ["root-v"]'; }

case_O13() { local s="$1" n; reset_lock
  for n in 'a,b' 'a b' '../x' 'x;y' 'a/b'; do
    reset_lock
    run "$s" "VF_SESSION_ID=$n" OPENCODE_SESSION_ID=child-1 VF_SESSIONS_DIR="$IDX" acquire --owner=M
    assert "O13.1 — VF_SESSION_ID « $n » sous OpenCode : no-session-id" "$OUT" '"reason": "no-session-id"'
    assert_exit "O13.2 — exit 1 pour « $n »" "$RC" 1
    [ ! -e "$VF_DRIVER_LOCK" ] && [ ! -L "$VF_DRIVER_LOCK" ]; assert_exit "O13.3 — aucun verrou pour « $n »" $? 0
  done
  reset_lock
  run "$s" VF_SESSION_ID=root-old acquire --owner=OLD
  age_stale "$VF_DRIVER_LOCK"
  run "$s" "VF_SESSION_ID=a,b" OPENCODE_SESSION_ID=child-1 VF_SESSIONS_DIR="$IDX" takeover --owner=NEW
  assert "O13.4 — takeover sous VF_SESSION_ID hostile : no-session-id" "$OUT" '"reason": "no-session-id"'
  reset_lock
  run "$s" VF_SESSION_ID=root-ok_1-x OPENCODE_SESSION_ID=child-1 VF_SESSIONS_DIR="$IDX" acquire --owner=M
  assert "O13.5 — VF_SESSION_ID valide : accepte" "$OUT" '"session_ids": ["root-ok_1-x"]'; }

case_O14() { local s="$1"; reset_lock
  run "$s" VF_RUNTIME=opencode "VF_SESSION_ID=a,b" acquire --owner=M
  assert "O14.1 — VF_RUNTIME=opencode + id hostile : no-session-id" "$OUT" '"reason": "no-session-id"'
  reset_lock
  run "$s" VF_RUNTIME=opencode VF_SESSION_ID=root-a acquire --owner=M
  assert "O14.2 — VF_RUNTIME=opencode + id valide : accepte" "$OUT" '"session_ids": ["root-a"]'; }

case_O15() { local s="$1"; reset_lock
  run "$s" VF_RUNTIME=opencode CLAUDE_CODE_SESSION_ID=cc-x acquire --owner=M
  assert "O15.1 — VF_RUNTIME=opencode sans id : no-session-id" "$OUT" '"reason": "no-session-id"'
  assert_not "O15.2 — jamais de repli sur CLAUDE_CODE_SESSION_ID" "$OUT" 'cc-x'
  reset_lock
  run "$s" VF_RUNTIME=claude CLAUDE_CODE_SESSION_ID=cc-x acquire --owner=M
  assert "O15.3 — VF_RUNTIME autre que opencode : comme avant" "$OUT" '"session_ids": ["cc-x"]'; }

case_O16() { local s="$1"; reset_lock
  run "$s" "VF_SESSION_ID=a,b c" acquire --owner=M
  assert_exit "O16.1 — sous Claude Code, VF_SESSION_ID hostile : acquis comme avant (exit 0)" "$RC" 0
  assert "O16.2 — assaini par tr -dc comme avant" "$OUT" '"session_ids": ["abc"]'; }

# ---------------------------------------------------------------------------------------------
# Mutants : copie du script, remplacement exact (une occurrence), cas rejoue en sous-shell.
# ---------------------------------------------------------------------------------------------
MUT_KILLED=0
mutant() { # <nom> <cas> <texte-source> <texte-mutant>
  local name="$1" cas="$2" src="$3" dst="$4" md="$WORK_DIR/mut" out
  mkdir -p "$md"
  cp "$SCRIPT" "$md/driver-lock.sh"
  if ! python3 -I -c '
import sys
p, a, b = sys.argv[1], sys.argv[2], sys.argv[3]
t = open(p, encoding="utf-8").read()
n = t.count(a)
if n != 1:
    sys.stderr.write("occurrences=%d\n" % n); sys.exit(2)
open(p, "w", encoding="utf-8").write(t.replace(a, b))
' "$md/driver-lock.sh" "$src" "$dst" 2>"$md/err"; then
    echo "  ❌ FAIL — $name : remplacement impossible ($(cat "$md/err"))"; FAIL=$((FAIL+1)); return
  fi
  if cmp -s "$SCRIPT" "$md/driver-lock.sh"; then
    echo "  ❌ FAIL — $name : mutant nul (texte inchange)"; FAIL=$((FAIL+1)); return
  fi
  out="$( ( PASS=0; FAIL=0; "$cas" "$md/driver-lock.sh" >/dev/null 2>&1; [ "$FAIL" -ne 0 ] && echo ROUGE ) )"
  if [ "$out" = ROUGE ]; then
    echo "  ✅ PASS — $name tue par $cas"; PASS=$((PASS+1)); MUT_KILLED=$((MUT_KILLED+1))
  else
    echo "  ❌ FAIL — $name non tue (le cas $cas reste vert)"; FAIL=$((FAIL+1))
  fi
}

# Sanity : la suite juge bien le vrai script.
for c in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16; do
  echo "=== O$c ==="
  "case_O$c" "$SCRIPT"
done

echo "=== Mutants du lecteur d'identite ==="
mutant "M-DL-1 (refus d'acquire neutralise)" case_O3 \
  '    [ "$SESSION_ID_UNRESOLVED" = 1 ] && vf_dl_refuse no-session-id "$VF_DL_NOSID_HINT"
    # 0. ANCIEN VERROU (P57-D-26) : en lab partitionne, un .planning/DRIVER.lock tenu vaut verrou de' \
  '    # 0. ANCIEN VERROU (P57-D-26) : en lab partitionne, un .planning/DRIVER.lock tenu vaut verrou de'
mutant "M-DL-2 (repli sur CLAUDE_CODE_SESSION_ID)" case_O3 \
  '    [ -f "$VF_SESSIONS_DIR/$_vf_n" ] && [ -r "$VF_SESSIONS_DIR/$_vf_n" ] || return 3' \
  '    [ -f "$VF_SESSIONS_DIR/$_vf_n" ] && [ -r "$VF_SESSIONS_DIR/$_vf_n" ] || { printf '"'"'%s'"'"' "${CLAUDE_CODE_SESSION_ID-}"; return 0; }'
mutant "M-DL-3 (validation du nom retiree)" case_O8 \
  '    case "$_vf_n" in *[!A-Za-z0-9_-]*) return 3 ;; esac' \
  '    :'
mutant "M-DL-4 (ordre (2) avant (1))" case_O12 \
  '  if [ -n "${VF_SESSION_ID:-}" ]; then
    if [ "$_vf_oc" = 1 ]' \
  '  if [ -n "${VF_SESSION_ID:-}" ] && [ -z "${OPENCODE_SESSION_ID:-}" ]; then
    if [ "$_vf_oc" = 1 ]'
mutant "M-DL-5 (refus de takeover neutralise)" case_O4 \
  '    [ "$SESSION_ID_UNRESOLVED" = 1 ] && vf_dl_refuse no-session-id "$VF_DL_NOSID_HINT"
    # ANCIEN VERROU (P57-D-26, meme regle' \
  '    # ANCIEN VERROU (P57-D-26, meme regle'
mutant "M-DL-6 (validation du contenu retiree)" case_O9 \
  '    case "$_vf_r" in ""|*[!A-Za-z0-9_-]*) return 3 ;; esac' \
  '    :'

mutant "M-DL-7 (validation de VF_SESSION_ID retiree)" case_O13 \
  '    if [ "$_vf_oc" = 1 ]; then case "$VF_SESSION_ID" in *[!A-Za-z0-9_-]*) return 3 ;; esac; fi' \
  '    :'
mutant "M-DL-8 (VF_RUNTIME=opencode sans id : repli sur Claude)" case_O15 \
  '  if [ "$_vf_oc" = 1 ]; then return 3; fi' \
  '  :'
mutant "M-DL-9 (VF_RUNTIME ne declenche plus le contexte OpenCode)" case_O14 \
  '  if [ -n "${OPENCODE_SESSION_ID:-}" ] || [ "${VF_RUNTIME:-}" = "opencode" ]; then _vf_oc=1; fi' \
  '  if [ -n "${OPENCODE_SESSION_ID:-}" ]; then _vf_oc=1; fi'

echo ""
echo "=================================="
echo "  Résultats : $PASS PASS / $FAIL FAIL (mutants tués : $MUT_KILLED/9)"
echo "=================================="
# Garde anti-vert-a-vide : zero assertion ou moins de 9 mutants tues n'est jamais un succes.
if [ "$((PASS+FAIL))" -eq 0 ]; then
  echo "  ❌ ÉCHEC ANTI-VERT-À-VIDE — zéro assertion exécutée, résultat non fiable"
  exit 1
fi
if [ "$FAIL" -eq 0 ] && [ "$MUT_KILLED" -ne 9 ]; then
  echo "  ❌ ÉCHEC — $MUT_KILLED mutants tués sur 9 attendus"
  exit 1
fi
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
