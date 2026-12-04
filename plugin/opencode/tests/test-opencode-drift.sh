#!/usr/bin/env bash
# test-opencode-drift.sh — suite à mutations du gate de dérive check-opencode-drift.sh (OCED-08, OCED-10).
# Cas : D0 arbre réel vert · D1 retouche d'un fichier généré · D2 source modifiée sans régénération (+ témoin)
# D3 fichier en trop · D4 fichier absent · D5 mode changé · D6 node absent (3) · D7 drapeau inconnu (2)
# D8 source inexistante (3) · D9 argument à métacaractères non évalué.
# Mutants : MUT-D1 garde « node absent » neutralisée · MUT-D2 comparaison de mode neutralisée.
# bash 3.2 : aucun tableau associatif, aucune lecture de stat ; comparaisons par awk/cmp, jamais diff ni le grep du PATH.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
MOD="$(cd "$HERE/.." && pwd)"
PLUGIN="$(cd "$MOD/.." && pwd)"
GATE="$MOD/scripts/check-opencode-drift.sh"
BASHBIN="$(command -v bash)"
pass=0; fail=0; skipped=0
ok()   { echo "  ✓ $1"; pass=$((pass+1)); }
ko()   { echo "  ✗ $1"; fail=$((fail+1)); }
okmut(){ echo "  ✓ MUT-$1 TUE : rc_mutant=$2 attendu $3, rc_original=$4 attendu $5"; pass=$((pass+1)); }
komut(){ echo "  ✗ MUT-$1 NON TUE : $2"; fail=$((fail+1)); }
final() { echo "== résultat : $pass OK / $fail KO / $skipped SKIP =="; [ "$fail" -gt 0 ] && exit 1; exit 0; }
if ! command -v node >/dev/null 2>&1; then ko "node introuvable — suite non exécutable"; final; fi
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
has_line() { printf '%s\n' "$1" | awk -v l="$2" '$0==l{f=1} END{exit f?0:1}'; }
has_text() { case "$1" in *"$2"*) return 0 ;; *) return 1 ;; esac; }
runq() { OUT="$("$@" 2>"$W/err")"; RC=$?; ERR="$(cat "$W/err")"; }

# D0 : arbre réel
runq "$BASHBIN" "$GATE"
if [ "$RC" -eq 0 ] && ! has_text "$OUT" "DERIVE"; then ok "D0 arbre réel : rc 0, aucune ligne DERIVE"; else ko "D0 : rc $RC, sortie [$OUT]"; fi

# copie de dist/
mkcopy() { rm -rf "$W/$1"; cp -Rp "$MOD/dist" "$W/$1"; }

# D1 : ligne ajoutée à un fichier généré
mkcopy d1; printf 'ligne en plus\n' >> "$W/d1/agents/vf-coder.md"
runq "$BASHBIN" "$GATE" --dist "$W/d1"
if [ "$RC" -eq 1 ] && has_line "$OUT" "DERIVE agents/vf-coder.md"; then ok "D1 retouche manuelle : rc 1 et DERIVE agents/vf-coder.md"; else ko "D1 : rc $RC [$OUT]"; fi
d1_orig_rc=$("$BASHBIN" "$GATE" >/dev/null 2>&1; echo $?)
[ "$d1_orig_rc" -eq 0 ] && ok "D1 original : rc 0" || ko "D1 original : rc $d1_orig_rc"

# D2 : copie des sources du périmètre
SRC="$W/src"; mkdir -p "$SRC/_internal/lib"
for m in $(node -e "const p=JSON.parse(require('fs').readFileSync('$MOD/generator/perimeter.json','utf8'));console.log([...p.modules,...p.extraDirs].join(' '))"); do cp -Rp "$PLUGIN/$m" "$SRC/$m"; done
cp -p "$PLUGIN/_internal/lib/vf-portable.sh" "$SRC/_internal/lib/"; cp -p "$PLUGIN/_internal/runtime-cli-dispatch.sh" "$SRC/_internal/"
runq "$BASHBIN" "$GATE" --source-root "$SRC"
if [ "$RC" -eq 0 ]; then ok "D2 témoin : sources copiées non modifiées → rc 0"; else ko "D2 témoin : rc $RC [$OUT]"; fi
printf 'ligne en plus\n' >> "$SRC/dev-orchestrator/agents/vf-coder.md"
runq "$BASHBIN" "$GATE" --source-root "$SRC"
if [ "$RC" -eq 1 ] && has_line "$OUT" "DERIVE agents/vf-coder.md" && has_line "$OUT" "DERIVE manifest.json"; then ok "D2 source modifiée sans régénération : rc 1, DERIVE agents/vf-coder.md et manifest.json"; else ko "D2 : rc $RC [$OUT]"; fi

# D3, D4, D5
mkcopy d3; printf 'x' > "$W/d3/agents/intrus.md"
runq "$BASHBIN" "$GATE" --dist "$W/d3"
if [ "$RC" -eq 1 ] && has_line "$OUT" "DERIVE agents/intrus.md"; then ok "D3 fichier en trop : DERIVE agents/intrus.md"; else ko "D3 : rc $RC [$OUT]"; fi
mkcopy d4; rm "$W/d4/commands/vf-audit.md"
runq "$BASHBIN" "$GATE" --dist "$W/d4"
if [ "$RC" -eq 1 ] && has_line "$OUT" "DERIVE commands/vf-audit.md"; then ok "D4 fichier absent : DERIVE commands/vf-audit.md"; else ko "D4 : rc $RC [$OUT]"; fi
mkcopy d5; chmod +x "$W/d5/commands/vf-dev.md"
runq "$BASHBIN" "$GATE" --dist "$W/d5"
if [ "$RC" -eq 1 ] && has_line "$OUT" "DERIVE commands/vf-dev.md"; then ok "D5 mode changé : DERIVE commands/vf-dev.md"; else ko "D5 : rc $RC [$OUT]"; fi

# D6 : PATH de sonde sans node
PROBE="$W/probe"; mkdir -p "$PROBE"
for b in bash dirname cat rm mkdir cp chmod; do ln -s "$(command -v $b)" "$PROBE/$b"; done
OUT="$(PATH="$PROBE" "$BASHBIN" "$GATE" 2>"$W/err")"; RC=$?; ERR="$(cat "$W/err")"
if [ "$RC" -eq 3 ] && [ -z "$OUT" ] && has_text "$ERR" "INDÉTERMINÉ"; then ok "D6 node absent : rc 3, stdout vide, INDÉTERMINÉ"; else ko "D6 : rc $RC out [$OUT] err [$ERR]"; fi
runq "$BASHBIN" "$GATE" --inconnu x
if [ "$RC" -eq 2 ]; then ok "D7 drapeau inconnu : rc 2"; else ko "D7 : rc $RC"; fi
runq "$BASHBIN" "$GATE" --source-root "$W/inexistant"
if [ "$RC" -eq 3 ]; then ok "D8 source inexistante : rc 3"; else ko "D8 : rc $RC"; fi
mkdir -p "$W/a b;echo PWNED"; cp -Rp "$MOD/dist/." "$W/a b;echo PWNED/"
runq "$BASHBIN" "$GATE" --dist "$W/a b;echo PWNED"
if [ "$RC" -eq 0 ] && ! has_text "$OUT$ERR" "PWNED"; then ok "D9 argument à métacaractères : rc 0, rien évalué"; else ko "D9 : rc $RC [$OUT$ERR]"; fi

# MUT-D1 : garde « node absent » qui rend 0
mkdir -p "$W/mutgate/scripts"
awk '{ if (index($0,"node introuvable")) sub(/exit 3/,"exit 0"); print }' "$GATE" > "$W/mutgate/scripts/check-opencode-drift.sh"
if cmp -s "$GATE" "$W/mutgate/scripts/check-opencode-drift.sh"; then komut D1 "substitution non prise"; else
  OUT="$(PATH="$PROBE" "$BASHBIN" "$W/mutgate/scripts/check-opencode-drift.sh" 2>/dev/null)"; mrc=$?
  OUT="$(PATH="$PROBE" "$BASHBIN" "$GATE" 2>/dev/null)"; orc=$?
  if [ "$mrc" -eq 0 ] && [ "$orc" -eq 3 ]; then okmut D1 "$mrc" 0 "$orc" 3; else komut D1 "mutant rc $mrc, original rc $orc"; fi
fi

# MUT-D2 : comparaison de mode neutralisée
rm -rf "$W/mutmod"; cp -Rp "$MOD" "$W/mutmod"
awk '{ if (index($0,"function modeDiffers")) print "function modeDiffers(a, b) { return false; }"; else print }' "$MOD/generator/cli.mjs" > "$W/mutmod/generator/cli.mjs"
if cmp -s "$MOD/generator/cli.mjs" "$W/mutmod/generator/cli.mjs"; then komut D2 "substitution non prise"; else
  node "$W/mutmod/generator/cli.mjs" check-drift --dist "$W/d5" --source-root "$PLUGIN" >/dev/null 2>&1; mrc=$?
  "$BASHBIN" "$GATE" --dist "$W/d5" >/dev/null 2>&1; orc=$?
  if [ "$mrc" -eq 0 ] && [ "$orc" -eq 1 ]; then okmut D2 "$mrc" 0 "$orc" 1; else komut D2 "mutant rc $mrc, original rc $orc"; fi
fi
final
