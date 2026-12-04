#!/usr/bin/env bash
# test-opencode-dist.sh — suite à mutations du gate de forme check-opencode-dist.sh (P90-D-13, OCED-10).
# Pour chaque code de refus : copie de dist/, défaut injecté (aide mutate-dist.mjs), gate --dist <copie> → rc 1 et ligne
# `REFUS <code> <chemin>` ; l'original reste vert. Codes : task, model, primaire (deux, aucun), primaire-lignes,
# agent-lignes, steps, permission-effet (trois mutants), dispatch-role, chemin-actif, chemin-donnee, hidden, contrat-fin, profondeur, skill-lignes, residu, exception-perimee, source-sans-cible,
# cle-api (cinq fournisseurs), chemin-donnee (famille non bornée), citation-fichier, cascade-ordre, dispatch-task, sonde-claude (deux mutants), notation-role (fix-90b). Mutant MUT-W : garde « node absent » qui rend 0. bash 3.2 ; jamais diff ni grep du PATH.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
MOD="$(cd "$HERE/.." && pwd)"
GATE="$MOD/scripts/check-opencode-dist.sh"
MUTATE="$HERE/mutate-dist.mjs"
BASHBIN="$(command -v bash)"
pass=0; fail=0; skipped=0
ok()   { echo "  ✓ $1"; pass=$((pass+1)); }
ko()   { echo "  ✗ $1"; fail=$((fail+1)); }
okmut(){ echo "  ✓ MUT-$1 TUE : rc_mutant=$2 attendu $3, rc_original=$4 attendu $5"; pass=$((pass+1)); }
komut(){ echo "  ✗ MUT-$1 NON TUE : $2"; fail=$((fail+1)); }
final() { echo "== résultat : $pass OK / $fail KO / $skipped SKIP =="; [ "$fail" -gt 0 ] && exit 1; exit 0; }
if ! command -v node >/dev/null 2>&1; then ko "node introuvable — suite non exécutable"; final; fi
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
has_line() { printf '%s\n' "$1" | awk -v l="$2" 'index($0, l) == 1 {f=1} END{exit f?0:1}'; }

OUT="$("$BASHBIN" "$GATE" 2>"$W/err")"; RC=$?
if [ "$RC" -eq 0 ] && [ -z "$OUT" ]; then ok "arbre réel : rc 0, aucun refus"; else ko "arbre réel : rc $RC [$OUT]"; fi

# cas MUTATION CODE CHEMIN [--exceptions]
cas() {
  name="$1"; code="$2"; path="$3"; mode="${4:-dist}"
  rm -rf "$W/c"; cp -Rp "$MOD/dist" "$W/c"
  if [ "$mode" = "exc" ]; then
    node "$MUTATE" "$W/c" "$name" "$W/exc.json" || { ko "$name : mutation non appliquée"; return; }
    OUT="$("$BASHBIN" "$GATE" --dist "$W/c" --exceptions "$W/exc.json" 2>"$W/err")"; RC=$?
  else
    node "$MUTATE" "$W/c" "$name" || { ko "$name : mutation non appliquée"; return; }
    OUT="$("$BASHBIN" "$GATE" --dist "$W/c" 2>"$W/err")"; RC=$?
  fi
  if [ "$RC" -eq 1 ] && has_line "$OUT" "REFUS $code $path"; then ok "refus $code ($name) : rc 1 et REFUS $code $path"; else ko "refus $code ($name) : rc $RC, sortie [$OUT]"; fi
}
cas task task agents/vf-coder.md
cas model model agents/vf-reviewer.md
cas primaire-deux primaire agents/vf-auditer.md
cas primaire-aucun primaire agents/vibeflow.md
cas primaire-lignes primaire-lignes agents/vibeflow.md
cas agent-lignes agent-lignes agents/vf-crafter.md
cas steps steps agents/vf-design-judge.md
cas dispatch-role dispatch-role references/conductor-references/team-kernel.md
cas chemin-actif chemin-actif references/conductor-references/team-kernel.md
cas chemin-donnee chemin-donnee skills/consolidator/references/archivage.md
cas perm-edit-allow permission-effet agents/vf-reviewer.md
cas perm-memoire-large permission-effet agents/vf-reviewer.md
cas perm-memoire-autre permission-effet agents/vf-auditer.md
cas hidden hidden agents/vf-coder.md
cas contrat-fin contrat-fin agents/vf-reviewer.md
cas profondeur profondeur agents/vf-crafter.md
cas skill-lignes skill-lignes skills/vf-dev/SKILL.md
cas residu residu commands/vf-audit.md
# mutants bornés (fix-90b) : le défaut injecté ne produit QUE son refus (une seule ligne REFUS), jamais un autre en passant
cas1() {
  cas "$1" "$2" "$3"
  n="$(printf '%s\n' "$OUT" | awk 'index($0, "REFUS ") == 1 {c++} END{print c+0}')"
  if [ "$n" -eq 1 ]; then ok "mutant $1 borné : une seule ligne REFUS"; else ko "mutant $1 non borné : $n lignes REFUS [$OUT]"; fi
}
cas1 chemin-donnee-famille chemin-donnee skills/consolidator/references/archivage.md
cas1 citation-fichier citation-fichier references/conductor-references/team-kernel.md
cas1 cascade-ordre cascade-ordre references/conductor-references/team-kernel.md
cas1 dispatch-task dispatch-task references/conductor-references/team-kernel.md
cas1 sonde-toolsearch sonde-claude agents/vf-coder.md
cas1 sonde-agent-figure sonde-claude agents/vf-coder.md
cas1 notation-role notation-role references/conductor-references/team-kernel.md
cas exception-perimee exception-perimee commands/vf-audit.md exc
cas source-sans-cible source-sans-cible plugin/dev-orchestrator/agents/vf-coder.md
for prov in openrouter deepseek moonshot zhipu venice; do
  cas "cle-$prov" cle-api references/conductor-references/team-kernel.md
done
# la valeur d'une clé n'est jamais imprimée
rm -rf "$W/c"; cp -Rp "$MOD/dist" "$W/c"; node "$MUTATE" "$W/c" cle-deepseek
OUT="$("$BASHBIN" "$GATE" --dist "$W/c" 2>&1)"
case "$OUT" in *bbbbbbbb*) ko "la valeur de la clé est imprimée" ;; *) ok "cle-api : la valeur n'est jamais imprimée" ;; esac

# rc 3, rc 2
OUT="$("$BASHBIN" "$GATE" --dist "$W/inexistant" 2>"$W/err")"; RC=$?
if [ "$RC" -eq 3 ] && [ -z "$OUT" ]; then ok "dist inexistant : rc 3, stdout vide"; else ko "dist inexistant : rc $RC [$OUT]"; fi
PROBE="$W/probe"; mkdir -p "$PROBE"
for b in bash dirname cat rm mkdir cp chmod; do ln -s "$(command -v $b)" "$PROBE/$b"; done
OUT="$(PATH="$PROBE" "$BASHBIN" "$GATE" 2>"$W/err")"; RC=$?
if [ "$RC" -eq 3 ] && [ -z "$OUT" ]; then ok "node absent : rc 3, stdout vide"; else ko "node absent : rc $RC [$OUT]"; fi
"$BASHBIN" "$GATE" --inconnu x >/dev/null 2>&1; RC=$?
if [ "$RC" -eq 2 ]; then ok "drapeau inconnu : rc 2"; else ko "drapeau inconnu : rc $RC"; fi

# MUT-W : garde « node absent » qui rend 0
mkdir -p "$W/mutgate/scripts"
awk '{ if (index($0,"node introuvable")) sub(/exit 3/,"exit 0"); print }' "$GATE" > "$W/mutgate/scripts/check-opencode-dist.sh"
if cmp -s "$GATE" "$W/mutgate/scripts/check-opencode-dist.sh"; then komut W "substitution non prise"; else
  PATH="$PROBE" "$BASHBIN" "$W/mutgate/scripts/check-opencode-dist.sh" >/dev/null 2>&1; mrc=$?
  PATH="$PROBE" "$BASHBIN" "$GATE" >/dev/null 2>&1; orc=$?
  if [ "$mrc" -eq 0 ] && [ "$orc" -eq 3 ]; then okmut W "$mrc" 0 "$orc" 3; else komut W "mutant rc $mrc, original rc $orc"; fi
fi
final
