#!/usr/bin/env bash
# test-check-profile-ids.sh — suite de tools/check-profile-ids.sh (92-02, OCED-23) avec un bouchon d'OpenCode.
# Sans OpenCode, sans réseau, stdin /dev/null : le bouchon ne lit pas son entrée et ne boucle pas.
# Cas : catalogue complet (0) · id manquant (1, ligne ABSENT) · préfixe sans l'id exact (1) · binaire introuvable (3)
# bouchon en échec (3) · sortie vide (3) · HOME isolé et cinq variables factices posées · option inconnue (64)
# profil inconnu (64) · --profile limite le contrôle · mutation d'une copie d'un profil (id inventé → 1).
# Les « mutations » sont des copies de fichiers JSON sous mktemp : ni mutate.mjs ni processus long (OC-D-24 g).
# bash 3.2 : aucun tableau associatif ; comparaisons par awk/cmp.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
MOD="$(cd "$HERE/.." && pwd)"
GATE="$MOD/tools/check-profile-ids.sh"
pass=0; fail=0
ok() { echo "  ✓ $1"; pass=$((pass+1)); }
ko() { echo "  ✗ $1"; fail=$((fail+1)); }
final() { echo "== résultat : $pass ok, $fail ko =="; [ "$fail" -gt 0 ] && exit 1; exit 0; }
command -v node >/dev/null 2>&1 || { ko "node introuvable — suite non exécutable"; final; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
has_line() { printf '%s\n' "$1" | awk -v l="$2" '$0==l{f=1} END{exit f?0:1}'; }
has_text() { case "$1" in *"$2"*) return 0 ;; *) return 1 ;; esac; }
runq() { OUT="$("$@" 2>"$T/err" </dev/null)"; RC=$?; ERR="$(cat "$T/err")"; }

# catalogue complet, tiré des profils par node (extraction indépendante de celle du gate)
node -e '
const fs=require("fs"); const d=process.argv[1]; const s=new Set();
for (const n of ["venice","openrouter","direct"]) { const p=JSON.parse(fs.readFileSync(d+"/profiles/"+n+".json","utf8"));
  for (const r of Object.values(p.roles)) { s.add(r.model); s.add(r.fallback); }
  s.add(p.title.model); s.add(p.title.fallback); for (const o of Object.values(p.optional)) s.add(o.model); }
s.add("opencode/deepseek-v4.1-flash-free"); fs.writeFileSync(process.argv[2], [...s].sort().join("\n")+"\n");
' "$MOD" "$T/full.catalog" || { ko "préparation du catalogue complet"; final; }

mkdir -p "$T/bin"
cat > "$T/bin/opencode" <<'STUB'
#!/bin/sh
# bouchon : journalise HOME et la présence des variables, imprime le catalogue ; ne lit pas son entrée.
{ echo "HOME=$HOME"; echo "XDG_CONFIG_HOME=$XDG_CONFIG_HOME"
  for v in VENICE_API_KEY OPENROUTER_API_KEY ZHIPU_API_KEY DEEPSEEK_API_KEY MOONSHOT_API_KEY; do
    eval "x=\${$v:+set}"; echo "$v=${x:-unset}"; done; } > "$STUB_LOG"
[ -n "${STUB_RC:-}" ] && [ "$STUB_RC" != 0 ] && exit "$STUB_RC"
cat "$STUB_CATALOG"
STUB
chmod +x "$T/bin/opencode"
export STUB_LOG="$T/stub.log"

# 1 : catalogue complet
export STUB_CATALOG="$T/full.catalog"
runq bash "$GATE" --opencode "$T/bin/opencode"
if [ "$RC" -eq 0 ] && ! has_text "$OUT" "ABSENT"; then ok "1 catalogue complet : rc 0, aucun ABSENT"; else ko "1 : rc $RC [$OUT]"; fi

# 2 : un id manquant
awk '$0!="zai/glm-5.3"' "$T/full.catalog" > "$T/c2"; STUB_CATALOG="$T/c2" runq bash "$GATE" --opencode "$T/bin/opencode"
if [ "$RC" -eq 1 ] && has_line "$OUT" "ABSENT direct zai/glm-5.3"; then ok "2 id manquant : rc 1 et ligne ABSENT direct zai/glm-5.3"; else ko "2 : rc $RC [$OUT]"; fi

# 3 : le catalogue ne contient que des ids plus longs (égalité exacte, pas de sous-chaîne)
awk '$0!="venice/z-ai-glm-5-3"' "$T/full.catalog" > "$T/c3"; echo "venice/z-ai-glm-5-3-flash-extra" >> "$T/c3"; echo "venice/z-ai-glm-5-3-flash" >> "$T/c3"
STUB_CATALOG="$T/c3" runq bash "$GATE" --opencode "$T/bin/opencode" --profile venice
if [ "$RC" -eq 1 ] && has_line "$OUT" "ABSENT venice venice/z-ai-glm-5-3" && ! has_line "$OUT" "ABSENT venice venice/z-ai-glm-5-3-flash"; then ok "3 préfixe seul : rc 1, ABSENT venice venice/z-ai-glm-5-3 (égalité exacte)"; else ko "3 : rc $RC [$OUT]"; fi

# 4 : binaire introuvable
runq bash "$GATE" --opencode "$T/bin/inexistant"
if [ "$RC" -eq 3 ]; then ok "4 binaire introuvable : rc 3 (non vérifié)"; else ko "4 : rc $RC"; fi

# 5 : bouchon en échec
STUB_RC=1 runq bash "$GATE" --opencode "$T/bin/opencode"
if [ "$RC" -eq 3 ]; then ok "5 « models » en échec : rc 3"; else ko "5 : rc $RC"; fi

# 6 : sortie vide
: > "$T/empty"; STUB_CATALOG="$T/empty" runq bash "$GATE" --opencode "$T/bin/opencode"
if [ "$RC" -eq 3 ]; then ok "6 catalogue vide : rc 3"; else ko "6 : rc $RC"; fi

# 7 : isolation du HOME et variables factices
rm -f "$STUB_LOG"; runq bash "$GATE" --opencode "$T/bin/opencode" --profile direct
seen_home="$(awk -F= '$1=="HOME"{print substr($0,6)}' "$STUB_LOG" 2>/dev/null)"
if [ -n "$seen_home" ] && [ "$seen_home" != "$HOME" ]; then ok "7a HOME vu par le bouchon différent du HOME de la suite"; else ko "7a : HOME bouchon [$seen_home]"; fi
nset="$(awk '/_API_KEY=set$/{n++} END{print n+0}' "$STUB_LOG" 2>/dev/null)"
if [ "$nset" -eq 5 ]; then ok "7b les cinq variables factices sont posées"; else ko "7b : $nset variables posées"; fi
if [ ! -e "$seen_home" ]; then ok "7c le HOME isolé est détruit en sortie"; else ko "7c : $seen_home subsiste"; fi

# 8 : usage
runq bash "$GATE" --inconnue
if [ "$RC" -eq 64 ]; then ok "8 option inconnue : rc 64"; else ko "8 : rc $RC"; fi
runq bash "$GATE" --opencode "$T/bin/opencode" --profile inconnu
if [ "$RC" -eq 64 ]; then ok "9 profil inconnu : rc 64"; else ko "9 : rc $RC"; fi

# 10 : --profile limite le contrôle (c2 n'est cassé que pour direct)
STUB_CATALOG="$T/c2" runq bash "$GATE" --opencode "$T/bin/opencode" --profile venice
if [ "$RC" -eq 0 ]; then ok "10 --profile venice ignore l'absence côté direct : rc 0"; else ko "10 : rc $RC [$OUT]"; fi

# 11 : mutation d'une copie de profil (id inventé) sous mktemp
mkdir -p "$T/copy/tools" "$T/copy/profiles"
cp "$GATE" "$T/copy/tools/"; cp "$MOD"/profiles/*.json "$T/copy/profiles/"
awk '{ if ($0 ~ /"fallback": "venice\/openai-gpt-oss-120b"/) sub(/openai-gpt-oss-120b/, "id-invente-9"); print }' "$MOD/profiles/venice.json" > "$T/copy/profiles/venice.json"
runq bash "$T/copy/tools/check-profile-ids.sh" --opencode "$T/bin/opencode" --profile venice
if [ "$RC" -eq 1 ] && has_line "$OUT" "ABSENT venice venice/id-invente-9"; then ok "11 copie mutée : id inventé nommé ABSENT, rc 1"; else ko "11 : rc $RC [$OUT]"; fi
runq bash "$GATE" --opencode "$T/bin/opencode" --profile venice
if [ "$RC" -eq 0 ]; then ok "11b témoin : l'original reste rc 0"; else ko "11b : rc $RC"; fi
final
