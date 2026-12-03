#!/usr/bin/env bash
# test-guard-driver-lock-opencode.sh — contrat de payload RACINE du garde de verrou, garde INCHANGE
# (Phase 91, plan 91-02, OCED-15 moitie garde, P91-D-05). guard-driver-lock.sh ne lit aucune variable
# d'environnement : son identite est payload.session_id. Le pont OpenCode lui passe la RACINE ; cette
# suite prouve qu'un verrou pose par le vrai driver-lock.sh sous identite OpenCode (enfant -> racine)
# traite deux sessions d'une meme racine comme le meme driver et refuse une autre racine.
#
# G0 preflights (verrou present, non perime, session_ids = [root-a], garde syntaxiquement valide)
# G1 Bash git commit, session_id = racine : allow          G2 autre racine : deny, motif porteur
# G3 session_id vide : deny                                 G4 Write .planning/x.md : racine allow, autre deny
# G5 verrou pose par VF_SESSION_ID=root-v : root-v allow, root-a deny
# G6 deux enfants d'une meme racine : le geste de child-2 (payload root-a) passe
# Mutants (copie du garde a cote d'une copie de vf-portable.sh, remplacement exact, « non tue » = FAIL) :
#   M-G-1 condition de la regle 3 toujours vraie -> G2     M-G-2 condition qui accepte un sid vide -> G3
# Sans diff ni timeout ; compatible bash 3.2 et GNU.

set -uo pipefail
cd "$(dirname "$0")/../.."
GUARD="$(pwd)/scripts/guard-driver-lock.sh"
DRIVER="$(pwd)/scripts/driver-lock.sh"
PORTABLE="$(cd "$(pwd)/.." && pwd)/_internal/lib/vf-portable.sh"
BASH_BIN="${BASH:-bash}"

# Desarmement : un poste sous OpenCode ou Claude Code poserait ces variables.
unset VF_SESSION_ID OPENCODE_SESSION_ID VF_SESSIONS_DIR CLAUDE_CODE_SESSION_ID

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
LOCK="$WORK_DIR/DRIVER.lock"
export VF_DRIVER_LOCK="$LOCK"
IDX="$WORK_DIR/sessions"
mkdir -p "$IDX"

PASS=0; FAIL=0
assert()      { if [[ "$2" == *"$3"* ]]; then echo "  ✅ PASS — $1"; PASS=$((PASS+1)); else echo "  ❌ FAIL — $1"; echo "     attendu (sous-chaîne): $3"; echo "     obtenu:  $2"; FAIL=$((FAIL+1)); fi; }
assert_empty() { if [ -z "$2" ]; then echo "  ✅ PASS — $1"; PASS=$((PASS+1)); else echo "  ❌ FAIL — $1 (sortie non vide)"; echo "     obtenu:  $2"; FAIL=$((FAIL+1)); fi; }
preflight()    { if [ "$2" -eq 0 ]; then echo "  ✅ PREFLIGHT OK — $1"; PASS=$((PASS+1)); return 0; else echo "  ❌ PREFLIGHT FAIL — $1 (fixture cassé, pas de verdict métier)"; FAIL=$((FAIL+1)); return 1; fi; }

# Payloads construits par un interprete (echappement JSON fiable), jamais a la main.
mk_bash() { # cmd session_id
  python3 -I -c '
import json, sys
print(json.dumps({"tool_name": "Bash", "tool_input": {"command": sys.argv[1]},
                   "session_id": sys.argv[2], "cwd": ".", "hook_event_name": "PreToolUse"}))' "$1" "$2"
}
mk_write() { # file_path content session_id
  python3 -I -c '
import json, sys
print(json.dumps({"tool_name": "Write", "tool_input": {"file_path": sys.argv[1], "content": sys.argv[2]},
                   "session_id": sys.argv[3], "cwd": ".", "hook_event_name": "PreToolUse"}))' "$1" "$2" "$3"
}

# Rejoue le garde $1 sur le payload $2 (lecture de l'identite par le seul payload).
run_guard() { printf '%s' "$2" | VF_DRIVER_LOCK="$LOCK" "$BASH_BIN" "$1" 2>/dev/null; }

reset_lock() { rm -rf "$WORK_DIR"/DRIVER.lock* 2>/dev/null; }
set_idx() { printf '%s\n' "$2" > "$IDX/$1"; }   # set_idx <session> <racine>

# Verrou pose par le VRAI driver-lock.sh sous identite OpenCode : child-1 -> root-a, owner mission-oc.
lock_opencode() {
  reset_lock; set_idx child-1 root-a; set_idx child-2 root-a
  OPENCODE_SESSION_ID=child-1 VF_SESSIONS_DIR="$IDX" "$BASH_BIN" "$DRIVER" acquire --owner=mission-oc --step=t91 >/dev/null 2>&1
}

CMD='git add F && git commit -m x'

# ---------------------------------------------------------------------------------------------
# Cas (chacun prend le garde a juger en argument, rejoue tel quel contre les mutants).
# ---------------------------------------------------------------------------------------------
case_G1() { local g="$1"; lock_opencode
  assert_empty "G1 — Bash commit, session_id = racine (root-a) : allow" "$(run_guard "$g" "$(mk_bash "$CMD" root-a)")"; }

case_G2() { local g="$1" out; lock_opencode
  out="$(run_guard "$g" "$(mk_bash "$CMD" root-b)")"
  assert "G2.1 — autre racine (root-b) : deny" "$out" '"permissionDecision": "deny"'
  assert "G2.2 — motif porte l'owner mission-oc" "$out" "mission-oc"
  assert "G2.3 — motif porte la commande de reclaim" "$out" "reclaim --owner=mission-oc"; }

case_G3() { local g="$1"; lock_opencode
  assert "G3 — session_id vide : deny" "$(run_guard "$g" "$(mk_bash "$CMD" "")")" '"permissionDecision": "deny"'; }

case_G4() { local g="$1"; lock_opencode
  assert_empty "G4.1 — Write .planning/x.md, racine root-a : allow" "$(run_guard "$g" "$(mk_write .planning/x.md contenu root-a)")"
  assert "G4.2 — Write .planning/x.md, autre racine root-b : deny" "$(run_guard "$g" "$(mk_write .planning/x.md contenu root-b)")" '"permissionDecision": "deny"'; }

case_G5() { local g="$1"; reset_lock
  VF_SESSION_ID=root-v "$BASH_BIN" "$DRIVER" acquire --owner=mission-v >/dev/null 2>&1
  assert_empty "G5.1 — verrou VF_SESSION_ID=root-v : root-v allow" "$(run_guard "$g" "$(mk_bash "$CMD" root-v)")"
  assert "G5.2 — verrou VF_SESSION_ID=root-v : root-a deny" "$(run_guard "$g" "$(mk_bash "$CMD" root-a)")" '"permissionDecision": "deny"'; }

case_G6() { local g="$1" st; lock_opencode
  st="$(OPENCODE_SESSION_ID=child-2 VF_SESSIONS_DIR="$IDX" "$BASH_BIN" "$DRIVER" reclaim --owner=mission-oc 2>/dev/null)"
  assert "G6.1 — child-2 (meme racine) reclame le verrou de child-1" "$st" '"reclaimed": true'
  assert_empty "G6.2 — geste de child-2, payload du pont = racine root-a : allow (meme driver)" "$(run_guard "$g" "$(mk_bash "$CMD" root-a)")"; }

# ---------------------------------------------------------------------------------------------
echo "=== G0 — preflights : verrou OpenCode pose par le vrai driver-lock.sh ==="
lock_opencode
ST="$(env "$BASH_BIN" "$DRIVER" status 2>/dev/null)"
case "$ST" in *'"present": true'*) preflight "G0 — verrou présent" 0 ;; *) preflight "G0 — verrou présent" 1 ;; esac
case "$ST" in *'"stale": false'*) preflight "G0 — verrou non périmé" 0 ;; *) preflight "G0 — verrou non périmé" 1 ;; esac
case "$ST" in *'"session_ids": ["root-a"]'*) preflight "G0 — session_ids = [root-a]" 0 ;; *) preflight "G0 — session_ids = [root-a]" 1 ;; esac
case "-$(bash -n "$GUARD" 2>&1)" in -) preflight "G0 — garde syntaxiquement valide" 0 ;; *) preflight "G0 — garde syntaxiquement valide" 1 ;; esac
[ -f "$PORTABLE" ]; preflight "G0 — vf-portable.sh trouvé (copie du mutant)" $?

for c in 1 2 3 4 5 6; do
  echo "=== G$c ==="
  "case_G$c" "$GUARD"
done

# ---------------------------------------------------------------------------------------------
# Mutants sur une COPIE du garde posee a cote d'une copie de vf-portable.sh.
# ---------------------------------------------------------------------------------------------
MUT_KILLED=0
mutant() { # <nom> <cas> <texte-source> <texte-mutant>
  local name="$1" cas="$2" src="$3" dst="$4" md="$WORK_DIR/mut" out
  rm -rf "$md"; mkdir -p "$md"
  cp "$GUARD" "$md/guard-driver-lock.sh"; cp "$PORTABLE" "$md/vf-portable.sh"
  if ! python3 -I -c '
import sys
p, a, b = sys.argv[1], sys.argv[2], sys.argv[3]
t = open(p, encoding="utf-8").read()
n = t.count(a)
if n != 1:
    sys.stderr.write("occurrences=%d\n" % n); sys.exit(2)
open(p, "w", encoding="utf-8").write(t.replace(a, b))
' "$md/guard-driver-lock.sh" "$src" "$dst" 2>"$md/err"; then
    echo "  ❌ FAIL — $name : remplacement impossible ($(cat "$md/err"))"; FAIL=$((FAIL+1)); return
  fi
  if cmp -s "$GUARD" "$md/guard-driver-lock.sh"; then
    echo "  ❌ FAIL — $name : mutant nul (texte inchangé)"; FAIL=$((FAIL+1)); return
  fi
  out="$( ( PASS=0; FAIL=0; "$cas" "$md/guard-driver-lock.sh" >/dev/null 2>&1; [ "$FAIL" -ne 0 ] && echo ROUGE ) )"
  if [ "$out" = ROUGE ]; then
    echo "  ✅ PASS — $name tué par $cas"; PASS=$((PASS+1)); MUT_KILLED=$((MUT_KILLED+1))
  else
    echo "  ❌ FAIL — $name non tué (le cas $cas reste vert)"; FAIL=$((FAIL+1))
  fi
}

echo "=== Mutants de la règle 3 (détenteur → allow) ==="
mutant "M-G-1 (condition toujours vraie)" case_G2 \
  'if sid and sid in session_ids:
    sys.exit(0)  # règle 3' \
  'if True:
    sys.exit(0)  # règle 3'
mutant "M-G-2 (accepte un sid vide)" case_G3 \
  'if sid and sid in session_ids:
    sys.exit(0)  # règle 3' \
  'if (not sid) or sid in session_ids:
    sys.exit(0)  # règle 3'

echo ""
echo "=================================="
echo "  Résultats : $PASS PASS / $FAIL FAIL (mutants tués : $MUT_KILLED/2)"
echo "=================================="
# Garde anti-vert-à-vide : zéro assertion, ou moins de 2 mutants tués, n'est jamais un succès.
if [ "$((PASS+FAIL))" -eq 0 ]; then
  echo "  ❌ ÉCHEC ANTI-VERT-À-VIDE — zéro assertion exécutée, résultat non fiable"
  exit 1
fi
if [ "$FAIL" -eq 0 ] && [ "$MUT_KILLED" -ne 2 ]; then
  echo "  ❌ ÉCHEC — $MUT_KILLED mutants tués sur 2 attendus"
  exit 1
fi
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
