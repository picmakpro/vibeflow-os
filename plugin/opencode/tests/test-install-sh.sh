#!/usr/bin/env bash
# test-install-sh.sh — suite de install.sh (92-04, OCED-20, OCED-21, P92-D-01..03).
# Hermétique : dossier jetable (mktemp, trap), HOME / XDG_CONFIG_HOME / OPENCODE_CONFIG_DIR isolés,
# bouchons opencode, brew, curl, npm, npx dans un PATH jetable `<bouchons>:/usr/bin:/bin`, trace des
# argv. Aucun réseau, aucune installation réelle. Confirmation sous pseudo-terminal : python3 -I,
# programme écrit dans un fichier, borné à 20 s (OC-D-24 g) ; fin de suite : aucun survivant.
# La variable INSTALL_SH désigne le script testé (défaut : install.sh du module).
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
MOD="$(cd "$HERE/.." && pwd)"
INSTALL="${INSTALL_SH:-$MOD/install.sh}"
pass=0; fail=0
ok() { echo "  ✓ $1"; pass=$((pass+1)); }
ko() { echo "  ✗ $1"; fail=$((fail+1)); }
final() { echo "== résultat : $pass ok, $fail ko =="; [ "$fail" -gt 0 ] && exit 1; exit 0; }
[ -f "$INSTALL" ] || { ko "install.sh absent : $INSTALL"; final; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
S="$T/stubs"; HID="$T/hidden"; CTL="$T/ctl"; CFG="$T/cfg"; TRACE="$T/trace"
SPEC_BR="github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode"
SPEC_SV="github:picmakpro/vibeflow-os#semver:^2::path:plugin/opencode"
has() { case "$1" in *"$2"*) return 0 ;; *) return 1 ;; esac; }

# --- bouchons ------------------------------------------------------------------------------------
write_stubs() {
  rm -rf "$S" "$HID" "$CTL" "$CFG"; mkdir -p "$S" "$HID" "$CTL" "$CFG"; : > "$TRACE"
  echo "2.4.4" > "$CTL/installed_version"
  : > "$CTL/plugins"
  # opencode (caché tant qu'il n'est pas « installé »)
  cat > "$HID/opencode" <<EOF
#!/bin/sh
echo "opencode \$*" >> "$TRACE"
if [ -f "$CTL/opencode_fail" ]; then exit 1; fi
regen() { { printf '{"plugins":['; awk 'NR>1{printf ","} {printf "\\"%s\\"", \$0}' "$CTL/plugins"; printf ']}\n'; } > "$CFG/opencode.json"; }
case "\$1" in
  --version) echo "opencode v\$(cat "$CTL/version")"; exit 0 ;;
  plugin)
    case "\$2" in
      add) grep -qxF -- "\$3" "$CTL/plugins" || echo "\$3" >> "$CTL/plugins"; regen; echo "Plugin installed"; exit 0 ;;
      remove) grep -vxF -- "\$3" "$CTL/plugins" > "$CTL/plugins.n"; mv "$CTL/plugins.n" "$CTL/plugins"; regen; exit 0 ;;
    esac ;;
esac
exit 0
EOF
  chmod +x "$HID/opencode"
  cat > "$S/brew" <<EOF
#!/bin/sh
echo "brew \$*" >> "$TRACE"
if [ "\$1" = install ] && [ "\$2" = opencode ]; then cp "$HID/opencode" "$S/opencode"; cp "$CTL/installed_version" "$CTL/version"; fi
exit 0
EOF
  cat > "$S/curl" <<EOF
#!/bin/sh
echo "curl \$*" >> "$TRACE"
if [ -f "$CTL/curl_fail" ]; then exit 22; fi
out=""; while [ \$# -gt 0 ]; do [ "\$1" = "-o" ] && out="\$2"; shift; done
echo "\$out" > "$CTL/dlpath"
cat > "\$out" <<'INNER'
#!/bin/sh
echo INSTALLER-RAN
echo "installer-ran" >> "$TRACE"
cp "$HID/opencode" "$S/opencode"; cp "$CTL/installed_version" "$CTL/version"
INNER
exit 0
EOF
  cat > "$S/npm" <<EOF
#!/bin/sh
echo "npm \$*" >> "$TRACE"
if [ "\$1" = ls ] && [ -f "$CTL/npm_has_v1" ]; then exit 0; fi
[ "\$1" = ls ] && exit 1
exit 0
EOF
  cat > "$S/npx" <<EOF
#!/bin/sh
echo "npx \$*" >> "$TRACE"
exit 0
EOF
  chmod +x "$S/brew" "$S/curl" "$S/npm" "$S/npx"
}
# état de départ : opencode <version> présent
have_opencode() { cp "$HID/opencode" "$S/opencode"; echo "$1" > "$CTL/version"; }
no_brew() { rm -f "$S/brew"; }

# lancer install.sh : OUT (stdout+stderr), RC
run() {
  OUT="$(env PATH="$S:/usr/bin:/bin" HOME="$T/home" XDG_CONFIG_HOME="$T/xdg" OPENCODE_CONFIG_DIR="$CFG" TMPDIR="$T/tmp" /bin/bash "$INSTALL" "$@" 2>&1 </dev/null)"; RC=$?
}
mkdir -p "$T/home" "$T/xdg" "$T/tmp"
# appels de mutation : tout sauf les sondes en lecture seule
mut() { awk '!/^opencode --version$/ && !/^npm ls /' "$TRACE"; }
ncalls() { awk -v p="$1" 'index($0, p) == 1 {n++} END{print n+0}' "$TRACE"; }

# --- U1 : usage ----------------------------------------------------------------------------------
write_stubs
run --bogus; [ "$RC" = 64 ] && ok "U1 : option inconnue rend 64" || ko "U1 : option inconnue rc=$RC"
run --ref; [ "$RC" = 64 ] && ok "U1 : --ref sans valeur rend 64" || ko "U1 : --ref sans valeur rc=$RC"
run -h; if [ "$RC" = 0 ] && has "$OUT" "Usage" && has "$OUT" "0 fait" && has "$OUT" "3 confirmation" && has "$OUT" "64 usage"; then ok "U1 : -h rend 0 et l'usage avec les codes"; else ko "U1 : -h rc=$RC"; fi

# --- R1 : validation de --ref --------------------------------------------------------------------
have_opencode 2.4.4
for bad in 'x;rm' '$(id)' 'a b' '' 'a"b'; do
  : > "$TRACE"; run --yes --ref "$bad"
  if [ "$RC" = 64 ] && [ ! -s "$TRACE" ]; then ok "R1 : --ref [$bad] rejeté (rc 64, aucun appel)"; else ko "R1 : --ref [$bad] rc=$RC trace=[$(cat "$TRACE")]"; fi
done
: > "$TRACE"; rm -f "$CFG/opencode.json"; : > "$CTL/plugins"
run --yes --ref 'semver:^2'
if [ "$RC" = 0 ] && grep -qxF "opencode plugin add $SPEC_SV" "$TRACE"; then ok "R1 : --ref semver:^2 accepté, commande posée exacte"; else ko "R1 : semver rc=$RC trace=[$(cat "$TRACE")]"; fi

# --- D1 / D2 : pose puis idempotence -------------------------------------------------------------
write_stubs; have_opencode 2.4.4
run --yes
if [ "$RC" = 0 ] && [ "$(ncalls 'opencode plugin add')" = 1 ] && grep -qxF "opencode plugin add $SPEC_BR" "$TRACE"; then ok "D1 : un seul plugin add avec la spécification par défaut exacte"; else ko "D1 : rc=$RC trace=[$(cat "$TRACE")]"; fi
if grep -qF "\"$SPEC_BR\"" "$CFG/opencode.json"; then ok "D1 : la configuration contient la chaîne"; else ko "D1 : configuration sans la chaîne"; fi
: > "$TRACE"; run --yes
if [ "$RC" = 0 ] && has "$OUT" "déjà installé" && [ -z "$(mut)" ]; then ok "D2 : seconde exécution rc 0, « déjà installé », aucune mutation (trace vide)"; else ko "D2 : rc=$RC sortie=[$OUT] mut=[$(mut)]"; fi
if ! grep -qE '^opencode plugin list' "$TRACE" && ! grep -qE '^(brew|curl|npx)' "$TRACE"; then ok "D2 : ni plugin list, ni brew, curl, npx"; else ko "D2 : appel interdit"; fi
# jsonc
write_stubs; have_opencode 2.4.4
printf '// commentaire\n{"plugins": ["%s"]}\n' "$SPEC_BR" > "$CFG/opencode.jsonc"
run --yes
if [ "$RC" = 0 ] && has "$OUT" "déjà installé" && [ -z "$(mut)" ]; then ok "D2 : la détection lit aussi opencode.jsonc"; else ko "D2 jsonc : rc=$RC sortie=[$OUT]"; fi

# --- D3 : dry-run --------------------------------------------------------------------------------
write_stubs
run --dry-run
if [ "$RC" = 0 ] && has "$OUT" "[dry-run] brew install opencode" && has "$OUT" "[dry-run] opencode plugin add '$SPEC_BR'"; then ok "D3 : dry-run affiche brew install puis plugin add"; else ko "D3 : rc=$RC sortie=[$OUT]"; fi
if [ -z "$(mut)" ]; then ok "D3 : aucun appel de mutation (brew, curl, opencode plugin, npm, npx)"; else ko "D3 : trace=[$(mut)]"; fi
write_stubs; no_brew
run --dry-run
if [ "$RC" = 0 ] && has "$OUT" "[dry-run] curl -fsSL https://opencode.ai/v2/install" && [ -z "$(mut)" ]; then ok "D3 : dry-run sans brew affiche la voie curl, rien lancé"; else ko "D3 curl : rc=$RC"; fi

# --- T1 : sans TTY, sans --yes -------------------------------------------------------------------
write_stubs
run
if [ "$RC" = 3 ] && has "$OUT" "--yes" && [ -z "$(mut)" ]; then ok "T1 : rc 3, message --yes ou terminal, aucun appel d'installation"; else ko "T1 : rc=$RC sortie=[$OUT]"; fi

# --- V1 : version 1 installée par npm ------------------------------------------------------------
write_stubs; have_opencode 1.19.6; : > "$CTL/npm_has_v1"
run --yes
if [ "$RC" = 3 ] && has "$OUT" "npm uninstall -g opencode-ai"; then ok "V1 : rc 3 et la commande de retrait est affichée"; else ko "V1 : rc=$RC sortie=[$OUT]"; fi
if [ -z "$(mut)" ]; then ok "V1 : aucun appel à brew, curl, npm uninstall ni plugin add"; else ko "V1 : trace=[$(mut)]"; fi

# --- V2 : 2.3.9 et illisible suivent le chemin d'installation ------------------------------------
write_stubs; have_opencode 2.3.9
run --yes
if [ "$RC" = 0 ] && grep -qxF "brew install opencode" "$TRACE"; then ok "V2 : 2.3.9 traitée comme absente (brew install)"; else ko "V2 2.3.9 : rc=$RC trace=[$(cat "$TRACE")]"; fi
write_stubs; have_opencode 2.4.4; touch "$CTL/opencode_fail"
run --yes
if [ "$RC" != 0 ] || grep -qxF "brew install opencode" "$TRACE"; then
  if grep -qxF "brew install opencode" "$TRACE"; then ok "V2 : version illisible suit le chemin d'installation"; else ko "V2 illisible : pas d'installation rc=$RC"; fi
else ko "V2 illisible : rc=$RC"; fi

# --- I1 : brew -----------------------------------------------------------------------------------
write_stubs
run --yes
if [ "$RC" = 0 ] && [ "$(ncalls 'brew install opencode')" = 1 ] && [ "$(ncalls 'opencode plugin add')" = 1 ]; then ok "I1 : brew install puis plugin add, rc 0"; else ko "I1 : rc=$RC trace=[$(cat "$TRACE")]"; fi

# --- I2 : curl, fichier montré avant exécution ---------------------------------------------------
write_stubs; no_brew
run --yes
if [ "$RC" = 0 ] && grep -qE '^curl .*-fsSL' "$TRACE" && grep -qF "https://opencode.ai/v2/install" "$TRACE" && grep -qE '^curl .* -o ' "$TRACE"; then ok "I2 : curl -fsSL <url> -o <fichier>"; else ko "I2 : rc=$RC trace=[$(cat "$TRACE")]"; fi
nsha="$(printf '%s\n' "$OUT" | awk '/sha256/ {print NR; exit}')"; nran="$(printf '%s\n' "$OUT" | awk '/INSTALLER-RAN/ {print NR; exit}')"
if [ -n "$nsha" ] && [ -n "$nran" ] && [ "$nsha" -lt "$nran" ] && has "$OUT" "octets"; then ok "I2 : taille et sha256 affichés (ligne $nsha) avant l'exécution (ligne $nran)"; else ko "I2 : ordre sha=$nsha exec=$nran"; fi
if grep -qxF "installer-ran" "$TRACE" && [ "$(ncalls 'opencode plugin add')" = 1 ]; then ok "I2 : installateur lancé puis plugin add"; else ko "I2 : trace=[$(cat "$TRACE")]"; fi
dl="$(cat "$CTL/dlpath" 2>/dev/null)"
if [ -n "$dl" ] && [ ! -e "$dl" ]; then ok "I2 : le fichier temporaire n'existe plus"; else ko "I2 : fichier temporaire [$dl] subsiste"; fi

# --- I3 : version insuffisante après installation ------------------------------------------------
write_stubs; echo "2.3.0" > "$CTL/installed_version"
run --yes
if [ "$RC" = 1 ] && has "$OUT" "2.3.0" && has "$OUT" "2.4"; then ok "I3 : rc 1, message avec la version trouvée et le minimum"; else ko "I3 : rc=$RC sortie=[$OUT]"; fi
if [ "$(ncalls 'opencode plugin add')" = 0 ]; then ok "I3 : aucun plugin add"; else ko "I3 : plugin add lancé"; fi

# --- I4 : curl en erreur -------------------------------------------------------------------------
write_stubs; no_brew; touch "$CTL/curl_fail"
run --yes
if [ "$RC" = 1 ] && ! grep -q '^installer-ran' "$TRACE"; then ok "I4 : curl en erreur, rc 1, installateur non lancé"; else ko "I4 : rc=$RC"; fi

# --- I5 : aucun outil d'empreinte ----------------------------------------------------------------
write_stubs; no_brew
P5="$T/p5"; mkdir -p "$P5"
for t in awk sed cat mktemp wc rm chmod tr head uname bash; do
  r="$(PATH=/usr/bin:/bin command -v "$t" 2>/dev/null)"; [ -n "$r" ] && ln -s "$r" "$P5/$t"
done
for t in curl; do ln -s "$S/$t" "$P5/$t"; done
OUT="$(env PATH="$P5" HOME="$T/home" XDG_CONFIG_HOME="$T/xdg" OPENCODE_CONFIG_DIR="$CFG" TMPDIR="$T/tmp" /bin/bash "$INSTALL" --yes 2>&1 </dev/null)"; RC=$?
if [ "$RC" = 3 ] && ! grep -q '^installer-ran' "$TRACE" && ! has "$OUT" "INSTALLER-RAN"; then ok "I5 : sans outil d'empreinte, rc 3, fichier non exécuté"; else ko "I5 : rc=$RC sortie=[$OUT]"; fi

# --- P1 : confirmation sous pseudo-terminal ------------------------------------------------------
cat > "$T/pty.py" <<'PYEOF'
import os, pty, select, subprocess, sys, time
answer, install = sys.argv[1], sys.argv[2]
master, slave = pty.openpty()
p = subprocess.Popen(["/bin/bash", install], stdin=slave, stdout=slave, stderr=slave, close_fds=True)
os.close(slave)
deadline = time.time() + 20
buf = b""; sent = False; rc = None
while time.time() < deadline:
    r, _, _ = select.select([master], [], [], 0.2)
    if r:
        try:
            d = os.read(master, 4096)
        except OSError:
            d = b""
        if d:
            buf += d
        if not sent and b"[o/N]" in buf:
            os.write(master, answer.encode() + b"\n"); sent = True
    rc = p.poll()
    if rc is not None and not r:
        break
if p.poll() is None:
    p.kill(); p.wait(); rc = 124
print("PTYRC=%d" % (rc if rc is not None else p.returncode))
print(buf.decode("utf-8", "replace"))
PYEOF
pty_run() {
  PO="$(env PATH="$S:/usr/bin:/bin" HOME="$T/home" XDG_CONFIG_HOME="$T/xdg" OPENCODE_CONFIG_DIR="$CFG" TMPDIR="$T/tmp" python3 -I "$T/pty.py" "$1" "$INSTALL" </dev/null 2>&1)"
  PRC="$(printf '%s\n' "$PO" | awk -F= '/^PTYRC=/ {print $2; exit}')"
}
write_stubs; pty_run n
if [ "$PRC" = 3 ] && [ -z "$(mut)" ] && has "$PO" "[o/N]"; then ok "P1 : réponse n sous pseudo-terminal, rc 3, aucun appel"; else ko "P1 n : rc=$PRC trace=[$(mut)]"; fi
write_stubs; pty_run o
if [ "$PRC" = 0 ] && grep -qxF "brew install opencode" "$TRACE" && [ "$(ncalls 'opencode plugin add')" = 1 ]; then ok "P1 : réponse o, installation puis plugin add, rc 0"; else ko "P1 o : rc=$PRC trace=[$(cat "$TRACE")]"; fi

# --- X1..X3 : --uninstall ------------------------------------------------------------------------
write_stubs; have_opencode 2.4.4
printf '%s\n%s\n%s\n' "$SPEC_BR" "$SPEC_SV" "github:tiers/autre#v1::path:x" > "$CTL/plugins"
printf '{"plugins":["%s","%s","%s"]}\n' "$SPEC_BR" "$SPEC_SV" "github:tiers/autre#v1::path:x" > "$CFG/opencode.json"
run --uninstall
if [ "$RC" = 0 ] && [ "$(ncalls 'opencode plugin remove')" = 2 ] && grep -qxF "opencode plugin remove $SPEC_BR" "$TRACE" && grep -qxF "opencode plugin remove $SPEC_SV" "$TRACE"; then ok "X1 : deux plugin remove avec les chaînes exactes"; else ko "X1 : rc=$RC trace=[$(cat "$TRACE")]"; fi
if grep -qF "github:tiers/autre#v1::path:x" "$CFG/opencode.json" && ! grep -qF "vibeflow-os" "$CFG/opencode.json"; then ok "X1 : le plugin tiers reste, les chaînes VibeFlow sont parties"; else ko "X1 : configuration=[$(cat "$CFG/opencode.json")]"; fi
if has "$OUT" "npx -y @opengsd/gsd-core@^1 --opencode --global --uninstall" && [ "$(ncalls 'npx')" = 0 ]; then ok "X1 : commande gsd-core affichée, trace npx vide"; else ko "X1 : npx=$(ncalls npx)"; fi
write_stubs; have_opencode 2.4.4
printf '%s\n' "github:tiers/autre#v1::path:x" > "$CTL/plugins"; printf '{"plugins":["github:tiers/autre#v1::path:x"]}\n' > "$CFG/opencode.json"
run --uninstall
if [ "$RC" = 0 ] && has "$OUT" "Rien à retirer" && has "$OUT" "npx -y @opengsd/gsd-core@^1 --opencode --global --uninstall" && [ "$(ncalls 'opencode plugin remove')" = 0 ]; then ok "X2 : rien à retirer, rc 0, commande gsd-core affichée, aucun remove"; else ko "X2 : rc=$RC sortie=[$OUT]"; fi
write_stubs
printf '{"plugins":["%s"]}\n' "$SPEC_BR" > "$CFG/opencode.json"
run --uninstall
if [ "$RC" = 3 ]; then ok "X2 : opencode absent avec une chaîne présente : rc 3"; else ko "X2 absent : rc=$RC"; fi
write_stubs; have_opencode 2.4.4
printf '%s\n%s\n' "$SPEC_BR" "$SPEC_SV" > "$CTL/plugins"; printf '{"plugins":["%s","%s"]}\n' "$SPEC_BR" "$SPEC_SV" > "$CFG/opencode.json"
run --uninstall --dry-run
if [ "$RC" = 0 ] && has "$OUT" "[dry-run] opencode plugin remove '$SPEC_BR'" && has "$OUT" "[dry-run] opencode plugin remove '$SPEC_SV'" && [ -z "$(mut)" ]; then ok "X3 : --uninstall --dry-run affiche les retraits sans aucun appel"; else ko "X3 : rc=$RC sortie=[$OUT]"; fi

# --- X4 : --uninstall ne retire que la chaîne ANCRÉE (fork, commentaire exclus) -------------------
write_stubs; have_opencode 2.4.4
FORK="github:attaquant/vibeflow-os#main::path:plugin/opencode"
printf '%s\n' "$SPEC_BR" > "$CTL/plugins"
cat > "$CFG/opencode.jsonc" <<EOF4
{
  // "$SPEC_SV"
  /* "$FORK" */
  "plugins": ["$FORK", "$SPEC_BR"] // "github:picmakpro/vibeflow-os#fantome::path:plugin/opencode"
}
EOF4
run --uninstall
if [ "$RC" = 0 ] && [ "$(ncalls 'opencode plugin remove')" = 1 ] && grep -qxF "opencode plugin remove $SPEC_BR" "$TRACE"; then ok "X4 : seule la chaîne ancrée picmakpro est retirée (ni fork, ni commentaire)"; else ko "X4 : rc=$RC trace=[$(cat "$TRACE")]"; fi
rm -f "$CFG/opencode.jsonc"

# --- S1 : aucun tube vers un interpréteur, aucune liste de plugins -------------------------------
n="$(awk '!/^[[:space:]]*#/ && /[|][[:space:]]*(ba)?sh([[:space:];]|$)/ {n++} END{print n+0}' "$INSTALL")"
if [ "$n" = 0 ]; then ok "S1 : aucune ligne de code ne passe par un tube vers bash ou sh"; else ko "S1 : $n ligne(s)"; fi
n="$(awk '!/^[[:space:]]*#/ && index($0, "plugin list") {n++} END{print n+0}' "$INSTALL")"
if [ "$n" = 0 ]; then ok "S1 : aucune ligne de code n'appelle plugin list"; else ko "S1 : plugin list appelé"; fi

# --- fin : aucun survivant -----------------------------------------------------------------------
sleep 1
if [ -z "$(pgrep -f "$T" 2>/dev/null)" ]; then ok "FIN : aucun bouchon ni pseudo-terminal ne survit"; else ko "FIN : processus survivants"; fi
final
