#!/usr/bin/env bash
# test-edition-integration.sh — chaîne d'intégration de l'édition OpenCode (92-09, OCED-25, OCED-28, P92-D-13).
# profils → vf-config.mjs sur une copie → gate anti-clé sur la configuration produite et son registre d'annulation →
# install.sh --dry-run → ids des profils présents dans dist/agents → commandes natives et scripts régénérés de dist/ →
# sonde sans clé → check-profile-ids sans binaire. Chaque étape consomme la sortie RÉELLE de la précédente.
# Hermétique : mktemp + trap, LC_ALL=C, stdin /dev/null, ni réseau ni OpenCode, aucun harnais de mutation (la mutation
# de l'étape 4 est une copie de fichier JSON sous mktemp). Les actifs sont cités par VF_OPENCODE_ROOT (OC-D-21).
set -uo pipefail
export LC_ALL=C
HERE="$(cd "$(dirname "$0")" && pwd)"
VF_OPENCODE_ROOT="$(cd "$HERE/.." && pwd)"
export VF_OPENCODE_ROOT
TOOLS="$VF_OPENCODE_ROOT/tools"
pass=0; fail=0
ok() { echo "  ✓ $1"; pass=$((pass+1)); }
ko() { echo "  ✗ $1"; fail=$((fail+1)); }
final() { echo "== résultat : $pass ok, $fail ko =="; [ "$fail" -gt 0 ] && exit 1; exit 0; }
has() { case "$1" in *"$2"*) return 0 ;; *) return 1 ;; esac; }
command -v node >/dev/null 2>&1 || { ko "node introuvable"; final; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
FIX="$VF_OPENCODE_ROOT/tests/fixtures"

# --- 1. ids connus : dist/agents + title ---------------------------------------------------------------------------
KNOWN="$T/known-agents.json"
ls "$VF_OPENCODE_ROOT/dist/agents" 2>/dev/null | sed -n 's/\.md$//p' > "$T/ids.txt"
echo title >> "$T/ids.txt"
sort -u "$T/ids.txt" -o "$T/ids.txt"
n_ids="$(grep -c . "$T/ids.txt")"
{ printf '['; awk 'NR>1{printf ", "} {printf "\"%s\"", $0}' "$T/ids.txt"; printf ']\n'; } > "$KNOWN"
if [ "$n_ids" -ge 2 ] && node -e 'const a=JSON.parse(require("fs").readFileSync(process.argv[1],"utf8")); process.exit(Array.isArray(a)&&a.includes("title")&&a.length>=2?0:1)' "$KNOWN"; then
  ok "1 : $n_ids ids connus (dist/agents + title) écrits dans un fichier jetable"
else ko "1 : ids connus illisibles ($n_ids)"; fi

# --- 2. vf-config.mjs sur des copies --------------------------------------------------------------------------------
CFG1="$T/cfg1.jsonc"; CFG2="$T/cfg2.jsonc"; CFG3="$T/cfg3.json"
cp "$FIX/vf-config/commented.jsonc" "$CFG1"; cp "$FIX/vf-config/commented.jsonc" "$CFG2"
OUT="$(node "$TOOLS/vf-config.mjs" models venice --file "$CFG1" --known-agents "$KNOWN" 2>&1 </dev/null)"; rc=$?
[ "$rc" = 0 ] && ok "2 : models venice sur une copie rend 0" || ko "2 : models venice rc=$rc sortie=[$OUT]"
if grep -q '"model"' "$CFG1" && grep -q 'venice/' "$CFG1"; then ok "2 : la copie porte des modèles venice/"; else ko "2 : aucun modèle venice/ écrit"; fi
OUT="$(node "$TOOLS/vf-config.mjs" depth --file "$CFG1" 2>&1 </dev/null)"; rc=$?
[ "$rc" = 0 ] && ok "2 : depth sur la même copie rend 0" || ko "2 : depth rc=$rc sortie=[$OUT]"
if grep -q 'subagent_depth' "$CFG1"; then ok "2 : subagent_depth posé"; else ko "2 : subagent_depth absent"; fi
OUT="$(node "$TOOLS/vf-config.mjs" models openrouter --with-providers --file "$CFG2" --known-agents "$KNOWN" 2>&1 </dev/null)"; rc=$?
[ "$rc" = 0 ] && ok "2 : models openrouter --with-providers sur une seconde copie rend 0" || ko "2 : openrouter rc=$rc sortie=[$OUT]"
[ -s "$CFG1.vf-undo.json" ] && [ -s "$CFG2.vf-undo.json" ] && ok "2 : les deux registres d'annulation existent" || ko "2 : registre d'annulation absent"

# --- 3. gate anti-clé sur les configurations produites et leurs registres ------------------------------------------
OUT="$(bash "$TOOLS/check-no-api-key.sh" --file "$CFG1" --file "$CFG2" --file "$CFG1.vf-undo.json" --file "$CFG2.vf-undo.json" 2>&1 </dev/null)"; rc=$?
[ "$rc" = 0 ] && ok "3 : le gate anti-clé balaie vert les deux configurations et leurs deux registres" || ko "3 : gate rc=$rc sortie=[$OUT]"

# --- 4. mutation : une fausse clé (assemblée à l'exécution) dans une troisième copie -------------------------------
cp "$CFG1" "$CFG3"
FAKE="$(printf 'ab%.0s' $(seq 1 32))"; PFX="sk-or-""v1-"
node -e '
  const fs = require("fs"); const [f, key] = process.argv.slice(1);
  const j = {"provider": {"openrouter": {"options": {"apiKey": key}}}};
  fs.writeFileSync(f, JSON.stringify(j, null, 2) + "\n");
' "$CFG3" "${PFX}${FAKE}"
OUT="$(bash "$TOOLS/check-no-api-key.sh" --file "$CFG3" 2>&1 </dev/null)"; rc=$?
if [ "$rc" = 1 ]; then ok "4 : un champ apiKey à fausse clé fait rendre 1 au gate"; else ko "4 : gate rc=$rc (attendu 1)"; fi
if ! has "$OUT" "${PFX}${FAKE}" && ! has "$OUT" "$FAKE"; then ok "4 : la valeur trouvée n'est jamais imprimée"; else ko "4 : la valeur de la clé a fuité dans la sortie"; fi

# --- 5. install.sh --dry-run dans un PATH de bouchons --------------------------------------------------------------
S="$T/stubs"; TRACE="$T/trace"; mkdir -p "$S" "$T/home" "$T/xdg" "$T/tmp" "$T/ocfg"; : > "$TRACE"
for b in brew curl npm npx opencode; do
  printf '#!/bin/sh\necho "%s $*" >> "%s"\nexit 0\n' "$b" "$TRACE" > "$S/$b"; chmod +x "$S/$b"
done
rm -f "$S/opencode"   # sans opencode, avec brew : la voie brew est annoncée, rien n'est lancé
SPEC="github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode"
OUT="$(env PATH="$S:/usr/bin:/bin" HOME="$T/home" XDG_CONFIG_HOME="$T/xdg" OPENCODE_CONFIG_DIR="$T/ocfg" TMPDIR="$T/tmp" /bin/bash "$VF_OPENCODE_ROOT/install.sh" --dry-run 2>&1 </dev/null)"; rc=$?
[ "$rc" = 0 ] && ok "5 : install.sh --dry-run rend 0" || ko "5 : install.sh rc=$rc sortie=[$OUT]"
if has "$OUT" "opencode plugin add '$SPEC'"; then ok "5 : la commande plugin add exacte est annoncée"; else ko "5 : commande attendue absente : [$OUT]"; fi
[ ! -s "$TRACE" ] && ok "5 : la trace des bouchons est vide (rien lancé)" || ko "5 : bouchons appelés : [$(cat "$TRACE")]"

# --- 6. ids des profils ⊂ ids de dist/agents ------------------------------------------------------------------------
node --input-type=module -e '
  const { loadProfile, PROFILE_NAMES } = await import(process.argv[1]);
  const ids = new Set();
  for (const n of PROFILE_NAMES) for (const r of Object.values(loadProfile(n).roles)) for (const a of r.agents) if (!a.startsWith("gsd-")) ids.add(a);
  console.log([...ids].sort().join("\n"));
' "file://$TOOLS/lib/profiles.mjs" > "$T/profile-ids.txt" 2>"$T/profile-ids.err"
n_prof="$(grep -c . "$T/profile-ids.txt")"
if [ "$n_prof" -gt 0 ]; then ok "6 : $n_prof ids non gsd-* lus dans les trois profils"; else ko "6 : aucun id lu ($(cat "$T/profile-ids.err"))"; fi
ls "$VF_OPENCODE_ROOT/dist/agents" | sed -n 's/\.md$//p' | sort -u > "$T/dist-ids.txt"
manquants="$(comm -23 "$T/profile-ids.txt" "$T/dist-ids.txt" | tr '\n' ' ')"
if [ "$n_prof" -gt 0 ] && [ -z "$manquants" ]; then ok "6 : chaque id des profils existe dans dist/agents"; else ko "6 : ids absents de dist/agents : [$manquants]"; fi

# --- 7. commandes natives et chemins cités ---------------------------------------------------------------------------
for c in vf-init vf-models vf-model-probe; do
  f="$VF_OPENCODE_ROOT/dist/commands/$c.md"
  if [ -f "$f" ]; then ok "7 : dist/commands/$c.md existe"; else ko "7 : dist/commands/$c.md absent"; continue; fi
  paths="$(grep -o '\${\{0,1\}VF_OPENCODE_ROOT}\{0,1\}/[A-Za-z0-9._/-]*' "$f" | sed 's/^\${\{0,1\}VF_OPENCODE_ROOT}\{0,1\}\///' | sort -u)"
  bad=""
  for p in $paths; do [ -e "$VF_OPENCODE_ROOT/$p" ] || bad="$bad $p"; done
  if [ -z "$bad" ]; then ok "7 : $c — chemins cités par VF_OPENCODE_ROOT existants ($(printf '%s' "$paths" | grep -c .))"; else ko "7 : $c cite des chemins absents :$bad"; fi
done

# --- 8. dist/scripts/ensure-deps.sh régénéré, sous VF_RUNTIME=opencode ---------------------------------------------
B="$T/b8"; mkdir -p "$B" "$T/lab8" "$T/home8"
printf '#!/bin/sh\nexit 0\n' > "$B/npx"; printf '#!/bin/sh\nexit 0\n' > "$B/claude"
printf '#!/bin/sh\ncase "$1" in view) echo "\\"1.19.0\\"";; *) exit 1;; esac\n' > "$B/npm"
printf '#!/bin/sh\necho 24\n' > "$B/node"
chmod +x "$B/npx" "$B/claude" "$B/npm" "$B/node"
OUT="$(cd "$T/lab8" && env -i HOME="$T/home8" PATH="$B:/usr/bin:/bin" VF_RUNTIME=opencode VF_ENSURE_DRY_RUN=1 VF_ENSURE_FORCE=1 /bin/bash "$VF_OPENCODE_ROOT/dist/scripts/ensure-deps.sh" 2>&1 </dev/null)"; rc=$?
if has "$OUT" "--opencode --global"; then ok "8 : ensure-deps.sh régénéré imprime une ligne --opencode --global"; else ko "8 : rc=$rc sortie=[$OUT]"; fi

# --- 9. sonde sans clé : rc 3 et la variable nommée -------------------------------------------------------------------
OUT="$(env -u VENICE_API_KEY node "$TOOLS/vf-model-probe.mjs" --profile venice --role worker --opencode "$FIX/probe/fake-opencode.mjs" 2>&1 </dev/null)"; rc=$?
if [ "$rc" = 3 ] && has "$OUT" "VENICE_API_KEY"; then ok "9 : la sonde sans clé rend 3 et nomme VENICE_API_KEY"; else ko "9 : rc=$rc sortie=[$OUT]"; fi

# --- 10. check-profile-ids sans binaire --------------------------------------------------------------------------------
bash "$TOOLS/check-profile-ids.sh" --opencode "$T/introuvable-opencode" >/dev/null 2>&1 </dev/null; rc=$?
[ "$rc" = 3 ] && ok "10 : check-profile-ids avec un binaire introuvable rend 3 (non vérifié)" || ko "10 : rc=$rc (attendu 3)"

final
