#!/usr/bin/env bash
# test-install-docs.sh — parité FR/EN de la doc d'installation (92-08, OCED-27, OCED-20, P92-D-15).
# Couvre : PARITE des blocs de code, LIMITES (égalité d'ensemble avec une liste attendue unique),
# DECISIONS, PRESENCE, ORDRE, STRUCTURE, CLES (gate anti-clé), MACHINE, LIENS, MUTANTS du comparateur.
# awk seul pour l'analyse, LC_ALL=C, stdin /dev/null ; mutants = copies sous mktemp (OC-D-24 g).
set -uo pipefail
export LC_ALL=C
exec </dev/null
HERE="$(cd "$(dirname "$0")" && pwd)"
MOD="$(cd "$HERE/.." && pwd)"
FR="${INSTALL_DOC_FR:-$MOD/docs/INSTALL.fr.md}"
EN="${INSTALL_DOC_EN:-$MOD/docs/INSTALL.md}"
README="$MOD/README.md"
pass=0; fail=0
ok() { echo "  ✓ $1"; pass=$((pass+1)); }
ko() { echo "  ✗ $1"; fail=$((fail+1)); }
final() { echo "== résultat : $pass ok, $fail ko =="; [ "$fail" -gt 0 ] && exit 1; exit 0; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT

# --- LISTE ATTENDUE UNIQUE des clés de limites (OC-D-23 d) : le compte est sa longueur ------------
# base P92-D-15 · dérivées (OC-D-20, OC-D-22 c, OC-D-24 a, P91-D-14) · README du module.
EXPECTED="profondeur-2 fin-de-tour-non-bloquante memoire-200-lignes sans-statusline sans-taskstop
question-interdite-workers v1-refusee cohabitation-claude canal-branche-mobile
index-gsd-non-construit skills-creation-lab-hors-perimetre outils-liste-blanche hooks-non-pontes
shell-contourne-edit-deny chemins-non-normalises id-session-enfant gardes-chemins-claude
agents-lab-claude-invisibles skill-lab-masque-plugin"

# --- outils d'analyse ----------------------------------------------------------------------------
# Blocs de code entre clôtures de trois accents graves, séparés par une ligne de séparation.
code_blocks() {
  awk 'BEGIN{f="`" "`" "`"} index($0,f)==1 { if (inb) { inb=0; print "@@FIN@@" } else { inb=1; n++ } ; next } inb { print }' "$1"
}
n_blocks() { awk 'BEGIN{f="`" "`" "`"} index($0,f)==1 { if (inb) inb=0; else { inb=1; n++ } } END{print n+0}' "$1"; }
# Clés de marqueurs `<!-- limite: clé -->`, une par ligne, triées (doublons conservés).
limit_keys() {
  awk '{ while (match($0, /<!-- limite: [a-z0-9-]+ -->/)) { print substr($0, RSTART+13, RLENGTH-17); $0 = substr($0, RSTART+RLENGTH) } }' "$1" | sort
}
expected_sorted() { for k in $EXPECTED $1; do echo "$k"; done | sort; }
# Comparateurs (0 = vert) : parité de deux fichiers, ensemble de limites d'un fichier contre l'attendu.
parity_ok() {
  code_blocks "$1" > "$T/pa.txt"; code_blocks "$2" > "$T/pb.txt"
  [ "$(n_blocks "$1")" -gt 0 ] && [ "$(n_blocks "$1")" -eq "$(n_blocks "$2")" ] && cmp -s "$T/pa.txt" "$T/pb.txt"
}
limits_ok() { # $1 fichier, $2 clés attendues en plus (optionnel)
  expected_sorted "${2:-}" > "$T/le.txt"; limit_keys "$1" > "$T/lk.txt"
  [ -s "$T/le.txt" ] && cmp -s "$T/le.txt" "$T/lk.txt"
}
has_str() { S="$2" awk 'index($0, ENVIRON["S"]) { f=1 } END { exit !f }' "$1"; }
first_line() { S="$2" awk 'index($0, ENVIRON["S"]) { print NR; exit }' "$1"; }

[ -f "$FR" ] || { ko "INSTALL.fr.md absent : $FR"; final; }
[ -f "$EN" ] || { ko "INSTALL.md absent : $EN"; final; }
NEXP="$(expected_sorted "" | awk 'END{print NR}')"

echo "-- PARITE --"
if parity_ok "$FR" "$EN"; then ok "PARITE : les blocs de code des deux langues sont identiques et dans le même ordre ($(n_blocks "$FR") blocs)"; else ko "PARITE : blocs de code différents entre FR et EN"; fi
[ "$(n_blocks "$FR")" -ge 20 ] && ok "PARITE : au moins 20 blocs de code (non vide)" || ko "PARITE : trop peu de blocs de code"

echo "-- LIMITES --"
for f in "$FR" "$EN"; do
  b="$(basename "$f")"
  if limits_ok "$f"; then ok "LIMITES $b : ensemble des marqueurs = liste attendue ($NEXP clés, ni manque, ni excès, ni doublon)"; else ko "LIMITES $b : l'ensemble des marqueurs diffère de la liste attendue"; fi
done
limit_keys "$FR" > "$T/kfr.txt"; limit_keys "$EN" > "$T/ken.txt"
cmp -s "$T/kfr.txt" "$T/ken.txt" && ok "LIMITES : mêmes clés dans les deux langues" || ko "LIMITES : clés différentes entre FR et EN"
for k in $EXPECTED; do
  if has_str "$FR" "<!-- limite: $k -->" && has_str "$EN" "<!-- limite: $k -->"; then ok "LIMITES : marqueur $k dans les deux langues"; else ko "LIMITES : marqueur $k manquant"; fi
done

echo "-- STRUCTURE --"
for f in "$FR" "$EN"; do
  b="$(basename "$f")"
  got="$(awk '/^## [0-9]+\. / { sub(/^## /, ""); sub(/\..*/, ""); printf "%s ", $0 }' "$f")"
  [ "$got" = "1 2 3 4 5 6 7 8 9 10 " ] && ok "STRUCTURE $b : dix sections numérotées dans l'ordre" || ko "STRUCTURE $b : sections « $got »"
done

echo "-- DECISIONS --"
for f in "$FR" "$EN"; do
  b="$(basename "$f")"
  has_str "$f" "VF_ALLOW_TOOLS" && ok "DECISIONS $b : VF_ALLOW_TOOLS nommé (OC-D-24 a)" || ko "DECISIONS $b : VF_ALLOW_TOOLS absent"
  has_str "$f" "gsd-*" && ok "DECISIONS $b : index gsd-* non construit (OC-D-20)" || ko "DECISIONS $b : index gsd-* absent"
done
has_str "$FR" "liste blanche" && ok "DECISIONS fr : liste blanche d'outils" || ko "DECISIONS fr : liste blanche absente"
has_str "$EN" "allowlist" && ok "DECISIONS en : allowlist d'outils" || ko "DECISIONS en : allowlist absente"
has_str "$FR" "bannière « moteur »" && ok "DECISIONS fr : bannière « moteur » (OC-D-22 c)" || ko "DECISIONS fr : bannière moteur absente"
has_str "$EN" '"engine" banner' && ok "DECISIONS en : bannière « engine » (OC-D-22 c)" || ko "DECISIONS en : bannière engine absente"
has_str "$FR" "envoyés au fournisseur du modèle" && ok "DECISIONS fr : le contenu du bac part chez le fournisseur (T-92-19)" || ko "DECISIONS fr : avertissement du bac absent"
has_str "$EN" "sent to the provider of the model" && ok "DECISIONS en : le contenu du bac part chez le fournisseur (T-92-19)" || ko "DECISIONS en : avertissement du bac absent"
for f in "$FR" "$EN"; do
  b="$(basename "$f")"
  miss=""
  for m in R19 R11 R20 P92-H-02 P92-H-03 P92-H-04; do has_str "$f" "$m" || miss="$miss $m"; done
  [ -z "$miss" ] && ok "DECISIONS $b : non mesuré écrit (R19, R11, R20, P92-H-02..04)" || ko "DECISIONS $b : non mesuré manquant :$miss"
done

echo "-- PRESENCE --"
PRESENT=(
  'curl -fsSL https://opencode.ai/v2/install | bash'
  'brew install opencode'
  "opencode plugin add 'github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode'"
  "opencode plugin add 'github:picmakpro/vibeflow-os#semver:^2::path:plugin/opencode'"
  'opencode plugin remove'
  'npx -y @opengsd/gsd-core@^1 --opencode --global --uninstall'
  'install.sh --dry-run'
  '/vf-init' '/vf-models' '/vf-model-probe' '/connect'
  '{env:VENICE_API_KEY}' '{env:OPENROUTER_API_KEY}' '{env:ZHIPU_API_KEY}' '{env:DEEPSEEK_API_KEY}' '{env:MOONSHOT_API_KEY}'
  'experimental.subagent_depth'
  '"vf-coder": { "model": "venice/z-ai-glm-5-3" }'
  '--fallback' '--undo' 'Ollama' 'LM Studio'
)
for f in "$FR" "$EN"; do
  b="$(basename "$f")"; miss=0
  for s in "${PRESENT[@]}"; do has_str "$f" "$s" || { ko "PRESENCE $b : « $s » absent"; miss=$((miss+1)); }; done
  [ "$miss" -eq 0 ] && ok "PRESENCE $b : les ${#PRESENT[@]} éléments exigés sont présents"
done

echo "-- ORDRE --"
for f in "$FR" "$EN"; do
  b="$(basename "$f")"
  v2="$(first_line "$f" 'curl -fsSL https://opencode.ai/v2/install | bash')"; pa="$(first_line "$f" 'opencode plugin add')"
  if [ -n "$v2" ] && [ -n "$pa" ] && [ "$v2" -lt "$pa" ]; then ok "ORDRE $b : OpenCode V2 (ligne $v2) avant le premier plugin add (ligne $pa)"; else ko "ORDRE $b : V2=$v2 plugin add=$pa"; fi
  if awk 'index($0, "| bash") && !index($0, "opencode.ai/v2/install") { bad=1 } END { exit bad }' "$f"; then ok "ORDRE $b : aucune autre ligne ne lance un script par un tube"; else ko "ORDRE $b : un script est lancé par un tube"; fi
done

echo "-- CLES --"
for f in "$FR" "$EN"; do
  b="$(basename "$f")"
  bash "$MOD/tools/check-no-api-key.sh" --file "$f" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 0 ] && ok "CLES $b : gate anti-clé rc 0" || ko "CLES $b : gate anti-clé rc $rc"
done

echo "-- MACHINE --"
for f in "$FR" "$EN"; do
  b="$(basename "$f")"
  bad="$(awk '{ s=$0; while (match(s, /\/(Users|home)\/[A-Za-z0-9._-]+/)) { seg=substr(s, RSTART, RLENGTH); sub(/^\/(Users|home)\//, "", seg); if (seg !~ /^(dev|runner|user|username|utilisateur|you|me|moi)$/) print NR ":" seg; s=substr(s, RSTART+RLENGTH) } }' "$f")"
  [ -z "$bad" ] && ok "MACHINE $b : aucun chemin de machine" || ko "MACHINE $b : $bad"
done

echo "-- LIENS --"
{ has_str "$README" "docs/INSTALL.fr.md" && has_str "$README" "docs/INSTALL.md"; } && ok "LIENS : le README du module renvoie aux deux fichiers" || ko "LIENS : renvoi du README absent"
awk '/docs\/INSTALL\.fr\.md/ && /docs\/INSTALL\.md/ { f=1 } END { exit !f }' "$README" && ok "LIENS : les deux renvois sont sur une même ligne du README" || ko "LIENS : renvois sur deux lignes"
for t in install.sh tools/vf-config.mjs tools/vf-model-probe.mjs; do [ -f "$MOD/$t" ] && ok "LIENS : l'outil cité $t existe" || ko "LIENS : $t absent"; done
for t in native/commands/vf-init.md native/commands/vf-models.md native/commands/vf-model-probe.md; do [ -f "$MOD/$t" ] && ok "LIENS : la commande native $t existe" || ko "LIENS : $t absent"; done

echo "-- RECETTE (Phase 93, OC-D-25 e-f) --"
for f in "$FR" "$EN"; do
  b="$(basename "$f")"; miss=""
  for m in 'POST /api/session/<id>/command' '~/.gsd/defaults.json' '.claude/memory/' 'OPENCODE_DISABLE_CLAUDE_CODE=1' '.claude/agents' 'R12' 'R13'; do has_str "$f" "$m" || miss="$miss [$m]"; done
  [ -z "$miss" ] && ok "RECETTE $b : canal de /vf-init, ~/.gsd, .claude/memory, limites de lab, non mesurable sans clé" || ko "RECETTE $b : manque :$miss"
done
has_str "$FR" "### Statut de la recette" && ok "RECETTE fr : section « Statut de la recette »" || ko "RECETTE fr : section absente"
has_str "$EN" "### Recipe status" && ok "RECETTE en : section « Recipe status »" || ko "RECETTE en : section absente"
for f in "$FR" "$EN"; do
  b="$(basename "$f")"
  has_str "$f" ".opencode/" && ok "RECETTE $b : registre d'annulation sous .opencode/" || ko "RECETTE $b : registre sous .opencode/ non dit"
done

echo "-- MUTANTS (le comparateur sait rougir dans les deux sens) --"
# 1. copie du français privée d'un bloc de code
awk 'BEGIN{f="`" "`" "`"} index($0,f)==1 { if (inb) { inb=0; next } else { inb=1; n++; if (n==3) { skip=1 } } } { if (skip) { if (!inb) skip=0; next } print }' "$FR" > "$T/mut-bloc.md"
if [ "$(n_blocks "$T/mut-bloc.md")" -lt "$(n_blocks "$FR")" ]; then
  parity_ok "$T/mut-bloc.md" "$EN" && ko "mutant bloc retiré : PARITE reste verte" || ok "mutant bloc retiré : PARITE rougit"
else ko "mutant bloc retiré : la copie n'a pas perdu de bloc (mutant invalide)"; fi
# 1b. un bloc modifié d'un caractère
awk 'BEGIN{f="`" "`" "`"} index($0,f)==1 { inb = !inb } inb && !done && index($0, "brew install") { sub(/brew/, "brwe"); done=1 } { print }' "$FR" > "$T/mut-char.md"
cmp -s "$T/mut-char.md" "$FR" && ko "mutant caractère : la copie est identique (mutant invalide)" || { parity_ok "$T/mut-char.md" "$EN" && ko "mutant caractère : PARITE reste verte" || ok "mutant caractère : PARITE rougit"; }
# 2. copie privée d'un marqueur, pour CHAQUE clé attendue (dont les dérivées)
alive=""
for k in $EXPECTED; do
  S="<!-- limite: $k -->" awk '{ i=index($0, ENVIRON["S"]); if (i) { $0 = substr($0, 1, i-1) substr($0, i+length(ENVIRON["S"])) } print }' "$FR" > "$T/mut-lim.md"
  if cmp -s "$T/mut-lim.md" "$FR"; then alive="$alive $k(invalide)"; continue; fi
  limits_ok "$T/mut-lim.md" && alive="$alive $k"
done
[ -z "$alive" ] && ok "mutant marqueur retiré : LIMITES rougit pour chacune des $NEXP clés" || ko "mutant marqueur retiré : LIMITES reste verte pour :$alive"
# 3. copie qui ajoute un marqueur inconnu
{ cat "$FR"; echo; echo '<!-- limite: cle-inconnue -->'; } > "$T/mut-extra.md"
limits_ok "$T/mut-extra.md" && ko "mutant marqueur inconnu : LIMITES reste verte" || ok "mutant marqueur inconnu : LIMITES rougit"
# 3b. doublon d'un marqueur existant
{ cat "$FR"; echo; echo '<!-- limite: profondeur-2 -->'; } > "$T/mut-dup.md"
limits_ok "$T/mut-dup.md" && ko "mutant marqueur doublé : LIMITES reste verte" || ok "mutant marqueur doublé : LIMITES rougit"
# 4. sens inverse : la liste attendue augmentée d'une clé que les docs n'ont pas
limits_ok "$FR" "cle-future" && ko "liste attendue augmentée : LIMITES reste verte" || ok "mutant liste attendue augmentée : LIMITES rougit (sens inverse)"
# 5. gate anti-clé : une copie qui porte un champ de clé non admis doit rougir (champ assemblé à l'exécution : le gate balaie ce fichier)
{ cat "$FR"; echo; printf '"api%s": "{env:%s}"\n' Key AUTRE_VARIABLE; } > "$T/mut-cle.md"
bash "$MOD/tools/check-no-api-key.sh" --file "$T/mut-cle.md" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 1 ] && ok "mutant référence non admise : le gate anti-clé rougit (rc 1)" || ko "mutant référence non admise : rc $rc (attendu 1)"

final
