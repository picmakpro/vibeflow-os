#!/usr/bin/env bash
# test-check-no-api-key.sh — suite de tools/check-no-api-key.sh (92-03, OCED-25, P92-D-13).
# Hermétique : dossiers jetables (mktemp, trap), stdin /dev/null, ni réseau ni processus long (OC-D-24 g).
# Les fausses clés sont ASSEMBLÉES À L'EXÉCUTION (fragments et répétition) : aucune ligne de ce fichier
# ne porte une clé complète, donc la suite ne se balaie pas elle-même.
# Cas : une mutation rouge par fournisseur (5) et par motif générique (4), références admises, non admises,
# valeurs courtes, valeur jamais imprimée, codes, passe réelle, auto-balayage, mutant du gate.
# La variable NOAPIKEY_GATE désigne le script testé (défaut : tools/check-no-api-key.sh du module).
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
MOD="$(cd "$HERE/.." && pwd)"
GATE="${NOAPIKEY_GATE:-$MOD/tools/check-no-api-key.sh}"
pass=0; fail=0
ok() { echo "  ✓ $1"; pass=$((pass+1)); }
ko() { echo "  ✗ $1"; fail=$((fail+1)); }
final() { echo "== résultat : $pass ok, $fail ko =="; [ "$fail" -gt 0 ] && exit 1; exit 0; }
[ -f "$GATE" ] || { ko "gate absent : $GATE"; final; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
HEX16="0123456789abcdef"
# rep <chaîne> <n> : la chaîne répétée puis tronquée à n caractères
rep() { local s="" ; while [ "${#s}" -lt "$2" ]; do s="$s$1"; done; printf '%s' "${s:0:$2}"; }
H64="$(rep "$HEX16" 64)"; H32="$(rep "$HEX16" 32)"; H31="$(rep "$HEX16" 31)"
AN40="$(rep "Qq7Zz1Xx9" 44)"; AN16="$(rep "Rr5Tt3Yy" 16)"; L20="$(rep "Kk8Mm2Nn" 20)"
SK="s""k""-"
runq() { OUT="$("$@" 2>"$T/err" </dev/null)"; RC=$?; ERR="$(cat "$T/err")"; ALL="$OUT
$ERR"; }
has_text() { case "$1" in *"$2"*) return 0 ;; *) return 1 ;; esac; }
mk() { rm -rf "$T/d"; mkdir -p "$T/d"; printf '%s\n' "$1" > "$T/d/f.txt"; }

# red <nom> <contenu> <fournisseur> <corps-secret>
red() {
  mk "$2"; runq bash "$GATE" --dir "$T/d"
  if [ "$RC" = 1 ] && has_text "$OUT" "f.txt:1:$3"; then ok "$1 : rc 1 et :$3"; else ko "$1 : rc=$RC sortie=[$OUT]"; fi
  if has_text "$ALL" "$4"; then ko "SECRET $1 : la valeur est imprimée"; else ok "SECRET $1 : valeur absente de la sortie"; fi
}
clean() { mk "$2"; runq bash "$GATE" --dir "$T/d"; if [ "$RC" = 0 ]; then ok "$1 : rc 0"; else ko "$1 : rc=$RC sortie=[$OUT]"; fi; }

# fournisseurs
red "P-OPENROUTER" "token ${SK}or-v1-$H64 fin" openrouter "${H64:0:24}"
red "P-DEEPSEEK" "token ${SK}$H32 fin" deepseek "${H32:0:24}"
H32U="$(printf '%s' "$H32" | tr 'a-f' 'A-F')"
red "P-DEEPSEEK-MAJ" "token ${SK}$H32U fin" deepseek "${H32U:0:24}"
red "P-MOONSHOT" "token ${SK}$AN40 fin" moonshot "${AN40:0:24}"
red "P-ZHIPU" "token $H32.$AN16 fin" zhipu "${H32:0:24}"
red "P-VENICE-INFERENCE" "export X=VENICE_INFERENCE_KEY_$L20" venice "$L20"
red "P-VENICE-ADMIN" "export X=VENICE_ADMIN_KEY_$L20" venice "$L20"
mk "token ${SK}or-v1-$H64"; runq bash "$GATE" --dir "$T/d"
if has_text "$OUT" ":deepseek" || has_text "$OUT" ":moonshot"; then ko "P-OPENROUTER classé en deepseek/moonshot"; else ok "P-OPENROUTER non classé deepseek/moonshot"; fi

# génériques
AK="api""Key"; AU="api""_key"
red "G-APIKEY" "{\"$AK\": \"$L20\"}" generique "$L20"
red "G-API_KEY" "$AU = $L20" generique "$L20"
red "G-API-KEY-TRAIT" "api""-key: $L20" generique "$L20"
red "G-X-API-KEY" "curl -H 'x""-api""-key: $L20'" generique "$L20"
red "G-API-KEY-JSON" "{\"api""-key\": \"$L20\"}" generique "$L20"
clean "COURT api-key" "api""-key: court"
red "G-BEARER" "Authorization: Bear""er $L20" generique "$L20"
red "G-ENVVAR" "FOO_API""_KEY=$L20" generique "$L20"

# références admises
ADM=""
for n in VENICE OPENROUTER ZHIPU DEEPSEEK MOONSHOT; do ADM="$ADM
{\"$AK\": \"{env:${n}_API_KEY}\"}"; done
ADM="$ADM
export VENICE_API_KEY=<votre clé>
Tapez /connect puis choisissez le fournisseur."
clean "ADMIS : cinq références, export placeholder, /connect" "$ADM"

# références non admises
red "NON-ADMIS env" "{\"$AK\": \"{env:AUTRE_API_KEY}\"}" reference-non-admise "AUTRE_API_KEY"
red "NON-ADMIS file" "{\"$AK\": \"{file:~/.secret}\"}" reference-non-admise "secret"
red "NON-ADMIS court" "{\"$AK\": \"x\"}" reference-non-admise "\": \"x\""

# valeurs courtes : pas de faux positif
clean "COURT variable" "VENICE_API_KEY=x"
clean "COURT sk-court" "${SK}court"
clean "COURT 31 hex" "${SK}$H31 fin"
clean "COURT bearer" "Authorization: Bear""er court"
clean "COURT venice" "VENICE_INFERENCE_KEY_abc"

# codes
D0="$T/vide"; mkdir -p "$D0"
runq bash "$GATE" --dir "$D0"; [ "$RC" = 2 ] && ok "CODES --dir vide : rc 2" || ko "CODES --dir vide : rc=$RC"
runq bash "$GATE" --dir "$T/absent"; [ "$RC" = 2 ] && ok "CODES --dir absent : rc 2" || ko "CODES --dir absent : rc=$RC"
runq bash "$GATE" --file "$T/absent.txt"; [ "$RC" = 2 ] && ok "CODES --file absent : rc 2" || ko "CODES --file absent : rc=$RC"
runq bash "$GATE" --bogus; [ "$RC" = 64 ] && ok "CODES option inconnue : rc 64" || ko "CODES option inconnue : rc=$RC"
runq bash "$GATE" --dir; [ "$RC" = 64 ] && ok "CODES --dir sans valeur : rc 64" || ko "CODES --dir sans valeur : rc=$RC"
runq bash "$GATE" --file; [ "$RC" = 64 ] && ok "CODES --file sans valeur : rc 64" || ko "CODES --file sans valeur : rc=$RC"
runq bash "$GATE" -h; [ "$RC" = 0 ] && ok "CODES -h : rc 0" || ko "CODES -h : rc=$RC"
mk "rien"; runq bash "$GATE" --file "$T/d/f.txt"; [ "$RC" = 0 ] && ok "CODES --file propre : rc 0" || ko "CODES --file propre : rc=$RC"

# --file et --dir cumulés, nom avec espace
mkdir -p "$T/e f"; printf '%s\n' "token ${SK}$H32 fin" > "$T/e f/a b.txt"
runq bash "$GATE" --dir "$T/e f"; if [ "$RC" = 1 ] && has_text "$OUT" "a b.txt:1:deepseek"; then ok "nom avec espaces balayé"; else ko "nom avec espaces : rc=$RC [$OUT]"; fi

# REEL : l'univers par défaut (fichiers suivis de plugin/opencode/)
runq bash "$GATE"
if [ "$RC" = 0 ] && has_text "$ERR" "0 constat(s)"; then ok "REEL : fichiers suivis de plugin/opencode/ : rc 0"; else ko "REEL : rc=$RC [$ALL]"; fi
# AUTO : le gate et la suite ne se balaient pas
runq bash "$GATE" --file "$MOD/tools/check-no-api-key.sh" --file "$MOD/tests/test-check-no-api-key.sh"
if [ "$RC" = 0 ]; then ok "AUTO : le gate et sa suite ne contiennent aucun motif complet"; else ko "AUTO : rc=$RC [$OUT]"; fi

# MUTANT : le fragment openrouter neutralisé ne détecte plus la fausse clé (la suite sait le voir)
MUT="$T/mutant.sh"; GSRC="$MOD/tools/check-no-api-key.sh"
sed 's/ORPFX = SKP "or" "-" "v" "1" "-"/ORPFX = SKP "zz" "-" "v" "1" "-"/' "$GSRC" > "$MUT"
if cmp -s "$GSRC" "$MUT"; then ko "MUTANT identique au gate : le sed ne mord pas"; else
  mk "token ${SK}or-v1-$H64 fin"; runq bash "$MUT" --dir "$T/d"
  if [ "$RC" = 0 ]; then ok "MUTANT tué : le gate affaibli laisse passer la clé openrouter, la suite rougit sur lui"; else ko "MUTANT : le gate affaibli détecte encore (rc=$RC)"; fi
  # et le gate intact, lui, rougit sur la même clé
  runq bash "$GSRC" --dir "$T/d"; [ "$RC" = 1 ] && ok "MUTANT témoin : le gate intact rougit (rc 1)" || ko "MUTANT témoin : rc=$RC"
fi
final
