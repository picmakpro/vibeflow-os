#!/usr/bin/env bash
# test-cockpit-client.sh — la page de suivi du client (verbe `client`), sans navigateur ni réseau.
#   CL1 sans CLIENT.md : aucune page, un modèle à compléter ; le modèle non complété est refusé
#   CL2 la page : états calculés, textes de CLIENT.md échappés, aucune ressource extérieure
#   CL3 liste blanche : aucun texte du lab (phases, objectifs, plans, décisions, chemins) n'atteint la page
#   CL4 refus : phase inconnue, citée deux fois, étape sans phase, lien symbolique ; aucune page écrite, code 4
#   Mutants : M-FUITE (un champ du lab ajouté à la page) et M-ECHAP (échappement retiré) font rougir CL3 et CL2.
set -uo pipefail
SCRIPTS="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"; WORK="$(cd "$WORK" && pwd -P)"; trap 'rm -rf "$WORK"' EXIT
PASS=0; FAIL=0
assert_eq() { if [ "$2" = "$3" ]; then PASS=$((PASS+1)); echo "  ✓ $1"; else FAIL=$((FAIL+1)); echo "  ❌ FAIL — $1"; echo "     obtenu  : $2"; echo "     attendu : $3"; fi; }

mklab() { # un lab dont chaque texte interne porte la marque SECRET
  local p="$1/.planning"; mkdir -p "$p/phases/01-un" "$p/phases/02-deux" "$p/phases/03-trois"
  cat > "$p/ROADMAP.md" <<'MD'
# Roadmap: SECRET-LAB

## Milestones

- 🚧 **SECRET-JALON** - SECRET-ROLE : Phases 1-4

## Phases

**SECRET-JALON**

- [x] **Phase 1: SECRET-UN** (livrée le 2026-03-09) - SECRET-RESUME.
- [ ] **Phase 2: SECRET-DEUX** - SECRET-RESUME.
- [ ] **Phase 3: SECRET-TROIS** - SECRET-RESUME.
- [ ] **Phase 4: SECRET-QUATRE** - SECRET-RESUME.

## Phase Details

### Phase 1: SECRET-UN
**Goal**: SECRET-BUT
### Phase 2: SECRET-DEUX
**Goal**: SECRET-BUT
### Phase 3: SECRET-TROIS
**Goal**: SECRET-BUT
### Phase 4: SECRET-QUATRE
**Goal**: SECRET-BUT
MD
  printf '# SECRET-PLAN\n' > "$p/phases/01-un/01-01-PLAN.md"; printf 'SECRET-BILAN\n' > "$p/phases/01-un/01-01-SUMMARY.md"
  printf '# SECRET-PLAN\n' | tee "$p/phases/02-deux/02-01-PLAN.md" > "$p/phases/02-deux/02-02-PLAN.md"; printf 'SECRET-BILAN\n' > "$p/phases/02-deux/02-01-SUMMARY.md"
  printf '## Decisions\n- **D-01:** SECRET-DECISION\n' > "$p/phases/02-deux/02-CONTEXT.md"
}
textes() { cat > "$1/CLIENT.md" <<'MD'
# Votre outil <b>simple</b>
Une phrase pour vous.

## On apprend votre métier
Phases : 1
Nous avons écouté.

## Vos devis </script><script>alert(1)</script>
<!-- REMARQUE-INTERNE -->
Phase : 2
Ils se préparent.

## La suite
Phases : ph-3
Plus tard.

## Ce qu'on attend de vous
- Votre logo & vos couleurs
MD
}
empreintes() { if command -v sha256sum >/dev/null; then sha256sum -c SHA256SUMS; else shasum -a 256 -c SHA256SUMS; fi >/dev/null 2>&1 && echo ok; }
client() { ERR="$(node "${2:-$SCRIPTS}/vf-cockpit.mjs" client --no-open --lab "$1" 2>&1 >/dev/null)"; RC=$?; PAGE="$(ls "$1"/.vibeflow/cockpit/client/*.html 2>/dev/null | head -1)"; }
a() { grep -cF -- "$1" "$PAGE"; }
fuites() { grep -oE 'SECRET-[A-Z]+|REMARQUE-INTERNE|ph-[0-9]+' "$PAGE" | sort -u | tr '\n' ' '; grep -cF -- "$WORK" "$PAGE"; }

echo "=== CL1 — sans texte écrit pour le client, pas de page ==="
L1="$WORK/l1"; mklab "$L1"; client "$L1"; M="$L1/.vibeflow/cockpit/client/CLIENT.modele.md"
assert_eq "CL1.1 — sans CLIENT.md : code 4, aucune page, un modèle" "$RC|$PAGE|$([ -f "$M" ] && echo modele)" "4||modele"
cp "$M" "$L1/CLIENT.md"; client "$L1"
assert_eq "CL1.2 — le modèle non complété est refusé" "$RC|$PAGE|$(printf '%s' "$ERR" | grep -c 'À ÉCRIRE')" "4||1"
assert_eq "CL1.3 — rien d'écrit dans .planning/" "$(find "$L1/.planning" -newer "$L1/CLIENT.md" -type f | wc -l | tr -d ' ')" "0"

echo "=== CL2 — la page ==="
L2="$WORK/l2"; mklab "$L2"; textes "$L2"; client "$L2"
assert_eq "CL2.1 — code 0, page écrite" "$RC|$([ -n "$PAGE" ] && echo oui)" "0|oui"
assert_eq "CL2.2 — états : terminé, en cours, à venir" "$(grep -oE 'class="etape [a-z]+"' "$PAGE" | awk '{print $2}' | tr -d '"' | tr '\n' ' ')" "fait cours venir "
assert_eq "CL2.3 — bilan" "$(a '1 étape sur 3 terminée')" "1"
assert_eq "CL2.4 — textes échappés, deux scripts (données, scène)" "$(a 'Votre outil &lt;b&gt;simple')|$(a '&lt;script&gt;alert(1)')|$(grep -c '<script' "$PAGE")|$(a '<script>alert')|$(a 'logo &amp; vos')" "2|1|2|0|1"
assert_eq "CL2.5 — aucune ressource extérieure, politique de contenu fermée" "$(grep -cE ' src=|@import|fetch\(|XMLHttpRequest|WebSocket|<link' "$PAGE")|$(a "default-src 'none'")" "0|1"
assert_eq "CL2.7 — avancement des phases en quarts, sans nom ni numéro" "$(grep -oE '"astres":\[[^]]*\]' "$PAGE" | tr '\n' ' ')" \
  '"astres":[{"st":"done","faits":4}] "astres":[{"st":"active","faits":2}] "astres":[{"st":"todo","faits":0}] '
assert_eq "CL2.8 — la librairie 3D livrée est celle de son empreinte" "$(cd "$SCRIPTS/../skills/cockpit-moteur/assets/vendor/three" && empreintes)" "ok"
assert_eq "CL2.6 — la phase non citée est signalée dans le terminal" "$(printf '%s' "$ERR" | grep -c 'absentes de la page client : 4')" "1"

echo "=== CL3 — liste blanche ==="
assert_eq "CL3.1 — aucun texte du lab, commentaire, identifiant ni chemin dans la page" "$(fuites)" "0"

echo "=== CL4 — refus sans page ==="
refuse() { local l="$WORK/r$1"; mklab "$l"; textes "$l"; sed "$2" "$l/CLIENT.md" > "$l/c" && mv "$l/c" "$l/CLIENT.md"; client "$l"; echo "$RC|$PAGE|$(printf '%s' "$ERR" | grep -c "$3")"; }
assert_eq "CL4.1 — phase inconnue" "$(refuse 1 's/^Phase : 2/Phase : 9/' "n'existe pas")" "4||1"
assert_eq "CL4.2 — phase citée deux fois" "$(refuse 2 's/^Phase : 2/Phase : 1/' 'citée deux fois')" "4||1"
assert_eq "CL4.3 — étape sans phase" "$(refuse 3 '/^Phase : 2/d' 'il manque la ligne')" "4||1"
L4="$WORK/l4"; mklab "$L4"; textes "$L4"; mkdir -p "$L4/.vibeflow/cockpit" "$WORK/dehors"; ln -s "$WORK/dehors" "$L4/.vibeflow/cockpit/client"; client "$L4"
assert_eq "CL4.4 — dossier de sortie remplacé par un lien : refus, rien dehors" "$RC|$(ls "$WORK/dehors" | wc -l | tr -d ' ')" "4|0"

echo "=== Mutants — les contrôles savent rougir ==="
mutant() { # $1 nom, $2 fichier, $3 expression sed ; rend le dossier de scripts muté (skills/ frère, par lien)
  local d="$WORK/mut-$1"; mkdir -p "$d/scripts"; cp "$SCRIPTS"/*.mjs "$SCRIPTS"/*.json "$d/scripts/"; ln -s "$(cd "$SCRIPTS/../skills" && pwd -P)" "$d/skills"
  sed "$3" "$SCRIPTS/$2" > "$d/scripts/$2"; cmp -s "$SCRIPTS/$2" "$d/scripts/$2" && echo "ANCRE-ABSENTE" || echo "$d/scripts"
}
D="$(mutant fuite vf-cockpit-client.mjs 's/texte: e.texte, etat, astres/texte: siennes[0].label, etat, astres/')"
L5="$WORK/l5"; mklab "$L5"; textes "$L5"; client "$L5" "$D"
assert_eq "M-FUITE — un libellé du lab dans la page est vu par CL3.1" "$RC|$(fuites | grep -c SECRET-UN)" "0|1"
D="$(mutant echap vf-cockpit-client-page.mjs 's/replace(\/\[&<>"'"'"'\]\/g, (c) => ECHAP\[c\])/slice(0)/')"
L6="$WORK/l6"; mklab "$L6"; textes "$L6"; client "$L6" "$D"
assert_eq "M-ECHAP — sans échappement, CL2.4 verrait le script injecté" "$RC|$(a '<script>alert(1)')" "0|1"

echo; echo "$PASS réussis, $FAIL en échec"; [ "$FAIL" -eq 0 ]
