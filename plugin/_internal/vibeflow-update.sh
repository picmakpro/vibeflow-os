#!/usr/bin/env bash
# vibeflow-update.sh — Installeur/updateur scope-aware des modules vibeflow-os.
#
# Usage:
#   ./vibeflow-update.sh [--scope user|project|local] [--dry-run] install <module>   # Installe un module
#   ./vibeflow-update.sh [--scope ...] [--dry-run] install --with-deps <module>      # Installe la fermeture transitive
#   ./vibeflow-update.sh [--scope ...] [--dry-run] install --all                     # Installe tous les modules dispo
#   ./vibeflow-update.sh [--role solo|product|dev] install <module>                  # idem, et pose le poste (Phase 58)
#   ./vibeflow-update.sh [--scope ...] [--dry-run] update <module>                   # Met à jour un module installé
#   ./vibeflow-update.sh [--scope ...] [--dry-run] update --all                      # Met à jour tous les modules installés
#   ./vibeflow-update.sh [--scope ...] uninstall <module>                   # Désinstalle un module
#   ./vibeflow-update.sh [--scope ...] uninstall --all                      # Désinstalle TOUS les modules installés (lit le registre)
#   ./vibeflow-update.sh [--scope ...] rollback <module>                    # Restore depuis backup
#   ./vibeflow-update.sh [--scope ...] status                               # Liste modules installés + versions
#   ./vibeflow-update.sh sync                                               # No-op (source = cache, plus de git)
#
# Source : le cache local fourni par l'appelant (VIBEFLOW_CACHE, défaut .vibeflow-cache).
#   Plus de clone/pull git : le cache DOIT exister (sinon erreur). En prod, c'est le skill
#   /vibeflow-install (Phase 4) qui prépare le cache à partir du plugin packagé (Phase 5).
#
# Scope (cible d'install, spec §3) :
#   --scope user            → $HOME/.claude
#   --scope project | local → ./.claude   (local ajoute en plus les chemins au ./.gitignore)
#   env VF_SCOPE            → idem ; --scope l'emporte sur VF_SCOPE.
#   --dry-run                → n'écrit RIEN, rend le plan de pose fichier par fichier sur stdout.
#                               Accepté seulement sur install/update ; refusé (exit 1) ailleurs.
#
# Poste (Phase 58, P58-D-01, P58-D-16, P58-D-18) :
#   --role <solo|product|dev> | env VF_ROLE → sur `install` seulement, pose le poste de l'humain dans
#   `<cible>/vibeflow-role` (une ligne, fichier LOCAL non versionné). --role l'emporte sur VF_ROLE ; un
#   VF_ROLE hérité est ignoré par les autres verbes, sauf `new-modules` et `mark-offered --pending` qui le lisent (à défaut, ils lisent le poste du lab). La règle d'ignorance `.claude/vibeflow-role` est
#   posée dans ./.gitignore AVANT le fichier, dans tous les scopes où un poste est posé (project compris),
#   et la ligne est ajoutée à ./.worktreeinclude. Sans poste, rien de tout cela n'a lieu. Refus à la pose
#   si le poste est hors de la liste `vf_roles` du projet ; l'engine n'écrit jamais `.planning/config.json`.
#   Scope user : le poste vaut solo (aucun fichier). Sous --target : aucun fichier de poste.
#   « Un poste est une vue, pas un droit » : aucune décision de sécurité ne lit ce fichier.
#
#   `install --all` ne filtre par le poste que si VF_ROLE/--role est posé explicitement : un module hors de
#   la vue du poste est sauté (ligne `[poste] <module> hors de la vue du poste <p> : non posé`) ; un module
#   nommé s'installe toujours. `update --all` suit le registre, ne lit pas le poste ; le registre ne porte
#   jamais de ligne de poste.
#   ./vibeflow-update.sh [--scope project|local] role <solo|product|dev>   # change de poste (réécrit le fichier,
#       même refus à la pose) puis liste les modules installés hors du nouveau poste — AUCUNE désinstallation
#       (ADR-031). Refusé en scope user, sous --target et sous --dry-run.
#
# Filet de divergence (Phase 61, P61-D-01, P61-D-06, P61-PL-08) :
#   aux postes product et dev, l'installeur arme le clone (hooks git post-merge, post-rewrite et post-commit dans le dossier de
#   hooks réel du clone) par `conductor/scripts/vf-divergence-hook.sh`, cherché dans le cache du plugin et nulle
#   part ailleurs (jamais dans le lab). Posé à `install` (avec un poste) et au verbe `role` ; retiré au poste solo
#   (verbe `role solo`, ou `install` sur un fichier de poste existant) et à `uninstall --all` ; rafraîchi (chemin
#   du cache) à `update --all`, qui n'arme JAMAIS un clone non armé. Scopes project et local seulement : rien en
#   scope user ni sous --target. Un refus d'armement (hook tiers, core.hooksPath, ...) est relayé sur stderr et ne
#   fait jamais échouer l'installation. Le journal du clone survit au retrait.
#   env VF_DIVERGENCE_HOOK → vide ou `on` : armement (défaut) ; `off` : sortie explicite, rien n'est armé et un
#   hook VibeFlow déjà posé est retiré. Toute autre valeur : refus (code 1) à `install` et `role`, valeur jamais
#   réimprimée ; ignorée avec une ligne de log à `update --all` et `uninstall`.
#
# Pré-requis : $VIBEFLOW_CACHE existe (dossier des modules + leurs module.json).

set -euo pipefail

# ---------- Helpers (définis tôt : utilisés dès le parsing) ----------
log() { echo "[vibeflow-update] $*" >&2; }
err() { echo "[vibeflow-update] ERROR: $*" >&2; exit 1; }
# vf_dry_run — prédicat pour VF_DRY_RUN (D-31-06). Tous les sites testent CE prédicat plutôt que
# la variable à la main.
vf_dry_run() { [ "$VF_DRY_RUN" = "1" ]; }

# vf_same_inode <path1> <path2> — vrai si les deux chemins désignent le MÊME inode physique.
# Comparaison PAR IDENTITÉ (device+inode), jamais par égalité de chaîne : sur une FS insensible à
# la casse mais qui la préserve (APFS macOS, défaut de fait), deux chemins de casse différente
# peuvent résoudre au MÊME inode tout en produisant des chaînes `pwd -P` différentes — une
# comparaison textuelle seule laisse alors passer la garde $HOME (revue 38-04, bloquant 1 : vérifié
# par mesure directe, $LAB/home et $LAB/HOME → même inode, casses différentes).
#
# Implémentation : opérateur bash natif `-ef`, ZÉRO appel à `stat` (revue 38-04 correction 3/3,
# BLOQUANT 1 persistant). L'ancienne implémentation cascadait `stat -f '%d:%i' || stat -c
# '%d:%i'` en supposant que la mauvaise forme "échoue proprement" sous l'autre plateforme — FAUX
# sous GNU coreutils : `-f` y est l'alias de `--file-system`, donc `'%d:%i'` ET `"$1"` deviennent
# DEUX arguments FILE distincts. Le premier échoue mais le SECOND RÉUSSIT et imprime un bloc
# `stat -f` multi-lignes (File:/ID:/Block size:…) sur stdout ; le rc global reste non nul, le
# `||` déclenche `stat -c` dont la ligne correcte s'AJOUTE au blob déjà pollué. Comme ce blob
# contient le chemin demandé en toutes lettres, deux chemins vers le MÊME inode produisaient des
# chaînes DIFFÉRENTES → comparaison silencieusement fausse. Vérifié en conteneur ubuntu:22.04
# (coreutils 8.32) avec un hardlink : `stat -c "%d:%i"` confirme le même inode sur les deux
# chemins, mais l'ancienne vf_same_inode rendait faux. `-ef` est POSIX/bash natif, se comporte
# identiquement sur toute plateforme (macOS, Linux, WSL2/NTFS insensible à la casse) — aucune
# cascade de forme externe à maintenir. Faux (jamais un crash) si l'un des deux chemins n'existe
# pas encore.
vf_same_inode() {
  [ -e "$1" ] && [ -e "$2" ] && [ "$1" -ef "$2" ]
}

# VF_REGISTRY_RELPATH — constante partagée (mineur revue 38-04) : chemin relatif du registre
# .vibeflow-installed sous TARGET_ROOT. Site de vérité pour la garde --target (ci-dessous) et
# INSTALLED_REGISTRY (plus bas, une fois TARGET_ROOT connu) — avant ce lot, ces deux sites
# portaient chacun le même littéral en dur, divergence silencieuse possible si l'un changeait sans
# l'autre. ⚠️ PAS le SEUL site : vf_manifest_excluded() (plus bas, liste close D-31-03) porte
# volontairement un 3e littéral `scripts/.vibeflow-installed` EN DUR, dans un contexte différent
# (exclusion de manifeste de module, pas résolution de chemin de registre) — consolider les deux
# forcerait un couplage entre deux préoccupations distinctes ; ce commentaire se contente de ne
# plus prétendre à tort qu'il n'y a qu'un site (mineur m-01, revue 38-04).
VF_REGISTRY_RELPATH="scripts/.vibeflow-installed"

# vf_registry_state <registry_path> — classifie le registre .vibeflow-installed (revue 38-04,
# ajout manager : l'exception de ré-install ne doit plus s'ouvrir sur la SEULE existence du
# fichier — un fichier vide planté à la main la contournait sans aucun signal). Trois états :
#   "empty"        — absent, vide, contient un octet NUL (payload binaire — jamais un registre
#                    réel), ou au moins UNE ligne non vide qui ne matche PAS `mod=version`
#                    (registre non réel).
#   "inconsistent" — au moins une entrée `=INCONSISTENT:<étape>:<version>` (format écrit par
#                    _vf_rollback_mark_inconsistent, cf. ROLL D-38-K plus bas) : PAS un registre
#                    corrompu — c'est la voie de réparation légitime après un rollback en échec à
#                    mi-course, elle doit rester ouverte pour rollback/install par-dessus.
#   "valid"        — CHAQUE ligne non vide matche `mod=version`, aucune INCONSISTENT.
# Réutilise le MÊME format `mod=version` déjà lu par module_version_installed (grep "^mod=" |
# cut -d= -f2, plus bas) — aucun 2e format de registre inventé ici.
#
# Durcissement 38-04 correction B-02 (BLOQUANT persistant) : l'ancien test `grep -qE ... "au
# MOINS une ligne matche"` classait `valid` quasi n'importe quel binaire — n'importe quelle
# "ligne" contenant un octet `=` (0x3D) avec du contenu autour suffisait. Mesuré : 5/5 essais de
# 3000 octets `/dev/urandom` classés `valid` par l'ancienne forme, et rejoué end-to-end via le
# vrai installeur (`install dev-orchestrator` sur une cible dont le registre était 3000 octets de
# garbage → exception de ré-install accordée, payload posé sans drapeau). Exactement le bypass
# que ce lot venait fermer, déplacé de "fichier vide planté" à "fichier garbage planté".
# Fix en deux temps :
#   1. Rejet binaire : `grep -Iq` traite tout fichier contenant un octet NUL comme "binaire" et
#      ne matche jamais (comportement standard GNU ET BSD/macOS grep, aucune dépendance externe
#      type perl/od) — un registre réel `mod=version` est du texte, jamais de NUL.
#   2. Exigence EXHAUSTIVE : CHAQUE ligne non vide (pas "au moins une") doit matcher
#      `^[^=]+=.+$` — un seul octet binaire survivant au filtre NUL (donc pas de NUL dans ces
#      3000 octets, statistiquement rare mais possible) casse presque toujours cette exigence sur
#      l'ensemble des lignes, alors qu'il suffisait de la satisfaire une seule fois avant.
vf_registry_state() {
  local reg="$1"
  if [ ! -s "$reg" ]; then
    echo "empty"
    return 0
  fi
  if ! LC_ALL=C grep -Iq . "$reg" 2>/dev/null; then
    echo "empty"
    return 0
  fi
  # PAS de `|| echo 0` : `grep -c` imprime déjà "0" sur stdout quand aucune ligne ne matche,
  # tout en sortant en rc=1 (« aucun match » ≠ erreur) — un `||` ici DOUBLE la sortie en "0\n0"
  # (piège vérifié en cours de durcissement B-02) et casse la comparaison `-eq` qui suit.
  local nonempty_lines matching_lines
  nonempty_lines="$(grep -cE '.' "$reg" 2>/dev/null)"
  matching_lines="$(grep -cE '^[^=]+=.+$' "$reg" 2>/dev/null)"
  nonempty_lines="${nonempty_lines:-0}"
  matching_lines="${matching_lines:-0}"
  if [ "$nonempty_lines" -eq 0 ] || [ "$matching_lines" -ne "$nonempty_lines" ]; then
    echo "empty"
    return 0
  fi
  if grep -q '=INCONSISTENT:' "$reg" 2>/dev/null; then
    echo "inconsistent"
  else
    echo "valid"
  fi
}

# ---------- Résolution du scope → TARGET_ROOT (SCOPE-01) ----------
# Défaut LEGACY = `project` (cible historique ./.claude). C'est un fallback APPEL-DIRECT
# (debug, run manuel, tests). EN PROD le skill /vibeflow-install (Phase 4) passe TOUJOURS un
# VF_SCOPE explicite à l'engine ET à ensure-deps.sh (un seul scope partout — cohérence ID4,
# spec §3/§8). Ce défaut engine `project` ne co-occurre donc JAMAIS en prod avec le défaut
# LEGACY `user` de ensure-deps.sh : pas de contradiction entre 03-01 et 03-02.
VF_SCOPE="${VF_SCOPE:-project}"
# D-31-06 : booléen, aucune forme --dry-run=<valeur>. Détecté dans le MÊME pré-parse que
# --scope, donc valide avant cmd="$1".
VF_DRY_RUN="0"
# TGT-01 : site d'injection UNIQUE de TARGET_ROOT, en plus des deux littéraux user/project|local
# déjà en place. Vide par défaut = comportement historique inchangé à l'octet (aucune des deux
# branches ci-dessous n'est un remplacement, --target est un AJOUT). Repli variable d'env
# VF_TARGET si --target n'est pas passé en CLI (ex. hook non interactif) — --target CLI l'emporte
# toujours sur VF_TARGET (même hiérarchie que --scope/VF_SCOPE ci-dessus).
VF_TARGET_OVERRIDE="${VF_TARGET:-}"
# D-38-P : drapeau EXPLICITE requis pour accepter une cible --target pré-existante et non vide.
# Défaut refus (cf. bloc de résolution ci-dessous) — ce booléen ne s'inverse que sur ce flag CLI,
# jamais deviné. Aucun prompt ici (l'engine tourne sans humain sous la main) : c'est la skill
# appelante qui interroge l'utilisateur et repasse ce drapeau.
VF_TARGET_NONEMPTY_OK="0"
# P58-D-18 : poste de l'humain, même forme que VF_SCOPE (env, puis --role qui l'emporte). Validation
# fermée plus bas (sur `install` seulement) ; VF_ROLE_FLAG=1 dit que --role a été passé explicitement.
VF_ROLE="${VF_ROLE:-}"
VF_ROLE_FLAG="0"
# P61-D-06 : sortie du filet de divergence (vide ou on = armé aux postes product/dev, off = rien armé et le hook
# nôtre retiré). Validation fermée plus bas, seulement là où la valeur a un effet ; jamais réimprimée.
VF_DIVERGENCE_HOOK="${VF_DIVERGENCE_HOOK:-}"

# Détecter `--scope <val>`/`--dry-run`/`--target <val>` AVANT cmd="$1" : on filtre les
# positionnels et on override VF_SCOPE/VF_DRY_RUN/VF_TARGET_OVERRIDE.
_positional=()
while [ "$#" -gt 0 ]; do
  case "$1" in
    --scope)
      [ "$#" -ge 2 ] || err "--scope nécessite une valeur (user|project|local)"
      VF_SCOPE="$2"
      shift 2
      ;;
    --scope=*)
      VF_SCOPE="${1#--scope=}"
      shift
      ;;
    --role)
      [ "$#" -ge 2 ] || err "--role nécessite une valeur (solo|product|dev)"
      VF_ROLE="$2"
      VF_ROLE_FLAG="1"
      shift 2
      ;;
    --role=*)
      VF_ROLE="${1#--role=}"
      VF_ROLE_FLAG="1"
      shift
      ;;
    --target)
      [ "$#" -ge 2 ] || err "--target nécessite une valeur (chemin de la cible d'install)"
      VF_TARGET_OVERRIDE="$2"
      shift 2
      ;;
    --target=*)
      VF_TARGET_OVERRIDE="${1#--target=}"
      shift
      ;;
    --target-nonempty-ok)
      VF_TARGET_NONEMPTY_OK="1"
      shift
      ;;
    --dry-run)
      VF_DRY_RUN="1"
      shift
      ;;
    --dry-run=*)
      # F-06 (correction ciblée 31-04) : refus EXPLICITE de la forme --dry-run=<valeur> (D-31-06,
      # booléen only) — sans ce cas dédié, `--dry-run=true` retombait dans le bucket positionnel
      # générique (`*`) puis heurtait le fourre-tout d'usage en fin de script (rc=1 non nommé,
      # l'utilisateur ne sait pas pourquoi). Message qui NOMME la forme refusée et la forme valide.
      err "--dry-run n'accepte pas de valeur (reçu : $1) — utiliser --dry-run seul, jamais --dry-run=<valeur>"
      ;;
    *)
      _positional+=("$1")
      shift
      ;;
  esac
done
# Restaurer les positionnels nettoyés (set -u : guard tableau vide).
if [ "${#_positional[@]}" -gt 0 ]; then
  set -- "${_positional[@]}"
else
  set --
fi

# Validation stricte : rejette tôt toute valeur incohérente.
case "$VF_SCOPE" in
  user|project|local) : ;;
  *) err "scope invalide : $VF_SCOPE (attendu user|project|local)" ;;
esac

# Poste (P58-D-18) : validation fermée AVANT tout usage de la valeur (jamais dans un chemin ni une
# commande, jamais réimprimée). Un VF_ROLE hérité de l'environnement ne casse jamais update/status/
# uninstall : seule l'install le lit. --role explicite sur un autre verbe = refus bruyant.
if [ "$#" -gt 0 ]; then
  case "$1" in
    install)
      case "$VF_ROLE" in
        ""|solo|product|dev) : ;;
        *) err "poste invalide (attendu solo|product|dev ; valeur non réimprimée)" ;;
      esac
      # P61-PL-07 : la sortie du filet n'a d'effet qu'avec un poste posé ; sans poste, sa valeur est ignorée.
      if [ -n "$VF_ROLE" ]; then
        case "$VF_DIVERGENCE_HOOK" in
          ""|on|off) : ;;
          *) err "VF_DIVERGENCE_HOOK invalide (attendu on ou off ; valeur non réimprimée)" ;;
        esac
      fi
      ;;
    role)
      # P58-D-07 : le poste est l'ARGUMENT du verbe (il prime sur un VF_ROLE hérité) ; même validation fermée.
      [ "$#" -ge 2 ] && [ -n "$2" ] || err "Usage: role <solo|product|dev>"
      [ "$VF_ROLE_FLAG" = "0" ] || err "--role n'est accepté que sur install (le verbe role prend le poste en argument)"
      VF_ROLE="$2"
      case "$VF_ROLE" in
        solo|product|dev) : ;;
        *) err "poste invalide (attendu solo|product|dev ; valeur non réimprimée)" ;;
      esac
      case "$VF_DIVERGENCE_HOOK" in
        ""|on|off) : ;;
        *) err "VF_DIVERGENCE_HOOK invalide (attendu on ou off ; valeur non réimprimée)" ;;
      esac
      ;;
    *)
      if [ "$VF_ROLE_FLAG" = "1" ]; then
        err "--role n'est accepté que sur install (update --all suit le registre)"
      fi
      ;;
  esac
  # P61-PL-07 : à update --all et uninstall, une valeur invalide ne casse jamais le verbe (discipline de VF_ROLE
  # hérité) : ignorée, comme si elle était vide, avec une ligne de log qui ne la réimprime pas.
  if { [ "$1" = "update" ] && [ "${2:-}" = "--all" ]; } || [ "$1" = "uninstall" ]; then
    case "$VF_DIVERGENCE_HOOK" in
      ""|on|off) : ;;
      *)
        log "[divergence] VF_DIVERGENCE_HOOK invalide (attendu on ou off) : valeur ignorée, comme si elle était vide ; jamais réimprimée"
        VF_DIVERGENCE_HOOK=""
        ;;
    esac
  fi
fi

# Surface du flag --dry-run (D-31-06), validée AVANT cmd="$1" (952) : borné à install/update/
# rollback (ROLL-05, 38-03 — rollback a rejoint la liste, cf. rollback_module ci-dessous).
# Refus BRUYANT, jamais un flag accepté-puis-ignoré — sur uninstall/status/sync ce serait le pire
# échec possible de la phase (l'utilisateur croirait prévisualiser et le moteur supprimerait). Cas
# $# = 0 : conserver le comportement actuel (impression d'usage, exit 0) — un --dry-run seul n'est
# pas une commande, rien à valider ici.
if vf_dry_run && [ "$#" -gt 0 ]; then
  case "$1" in
    install|update|rollback) : ;;
    *) err "--dry-run n'est accepté que sur install/update/rollback (reçu : $1) — un --dry-run accepté-puis-ignoré sur ce verbe ferait croire à une prévisualisation alors qu'il supprimerait/agirait réellement" ;;
  esac
fi

# Résolution TARGET_ROOT (TGT-01) : --target/VF_TARGET, injecté AVANT les deux littéraux
# existants — PAS orthogonal au scope (gsd-core refuse --config-dir avec --local, même doctrine
# ici), un SEUL site de résolution. VF_TARGET_OVERRIDE non-vide → il prime INCONDITIONNELLEMENT
# sur user/project/local ; vide → comportement legacy inchangé (les deux littéraux d'origine).
if [ -n "$VF_TARGET_OVERRIDE" ]; then
  case "$VF_TARGET_OVERRIDE" in
    /) err "--target refuse la racine '/' littérale (T-38-09)" ;;
  esac
  # D-38-P : refus dur de $HOME littéral — AVANT toute résolution physique, sur la forme
  # textuelle brute telle que passée. Une faute de frappe d'un seul segment (oubli du
  # sous-dossier) ne doit jamais disperser le payload à la racine d'un home réel et peuplé.
  if [ "$VF_TARGET_OVERRIDE" = "$HOME" ]; then
    err "--target refuse '\$HOME' littéral (T-38-09) — dispersion dans le home réel ; viser un sous-dossier dédié, ex. --target \"\$HOME/.claude\""
  fi
  # Résolution PHYSIQUE (D-31-15, même doctrine que vf_physical_parent_under_target) : le
  # dossier peut ne pas encore exister (première pose sous une cible fraîche) — création
  # best-effort AVANT résolution, jamais une résolution textuelle qui laisserait passer un
  # ANCÊTRE symlinké ou un `../..` non normalisé.
  mkdir -p "$VF_TARGET_OVERRIDE" 2>/dev/null || err "--target : impossible de créer/atteindre '$VF_TARGET_OVERRIDE'"
  TARGET_ROOT="$(cd -P "$VF_TARGET_OVERRIDE" 2>/dev/null && pwd -P)" \
    || err "--target : résolution physique de '$VF_TARGET_OVERRIDE' échouée"
  [ "$TARGET_ROOT" != "/" ] || err "--target résout vers la racine '/' — refusé (T-38-09)"
  # D-38-P : refus dur de $HOME résolu — même doctrine D-31-15 que le reste du lot (littéral
  # ET résolu). Couvre les formes expansées/relatives qui aboutissent physiquement au home réel
  # sans jamais avoir écrit "$HOME" en toutes lettres.
  _vf_home_resolved="$(cd -P "$HOME" 2>/dev/null && pwd -P)" || _vf_home_resolved=""
  if [ -n "$_vf_home_resolved" ] && [ "$TARGET_ROOT" = "$_vf_home_resolved" ]; then
    err "--target résout vers \$HOME ('$TARGET_ROOT') — refusé (T-38-09) ; viser un sous-dossier dédié, ex. --target \"\$HOME/.claude\""
  fi
  # BLOQUANT 1 (revue 38-04, régime plein) : la comparaison de chaînes ci-dessus est
  # CONTOURNABLE PAR LA CASSE sur une FS insensible à la casse qui préserve la casse (APFS
  # macOS, défaut de fait) — `--target "$LAB/HOME"` avec `$HOME="$LAB/home"` désigne le MÊME
  # inode mais produit une chaîne `pwd -P` DIFFÉRENTE, donc la garde textuelle seule ne tire pas
  # (vérifié par mesure directe : même device:inode, casse stockée ≠ casse demandée). Comparaison
  # PAR IDENTITÉ physique en COMPLÉMENT — jamais en remplacement : un système sans `stat`
  # exploitable (vf_same_inode rend alors faux) retombe silencieusement sur la seule garde
  # textuelle plutôt que de planter, HOME peut aussi ne pas exister.
  if [ -n "$_vf_home_resolved" ] && vf_same_inode "$TARGET_ROOT" "$_vf_home_resolved"; then
    err "--target résout vers \$HOME ('$TARGET_ROOT', même inode que '$_vf_home_resolved') — refusé (T-38-09) ; viser un sous-dossier dédié, ex. --target \"\$HOME/.claude\""
  fi
  unset _vf_home_resolved
  # D-38-P point 3 : cible résolue affichée EN CLAIR — un `../../../../x` ne doit jamais être
  # une surprise silencieuse. Ni un refus de principe (contredirait --target /tmp/mon-lab, cas
  # d'acceptance explicite), ni un silence : juste de la visibilité. Sur stderr (log()) — le PLAN
  # et le commentaire du test T41 disaient « stdout » par erreur (majeur revue 38-04) ; corrigé
  # ici et aux deux endroits qui l'affirmaient.
  log "--target résolu vers : $TARGET_ROOT"
  # BLOQUANT 2 (revue 38-04, régime plein) : ce bloc s'exécutait AVANT `cmd="$1"` (dispatch),
  # donc pour TOUS les verbes — y compris `status` (lecture seule) et `sync` (no-op documenté),
  # qui n'écrivent JAMAIS de payload et n'ont donc rien à « disperser ». Scoper aux verbes qui
  # ÉCRIVENT — même patron que la garde --dry-run plus haut (l. ~122-128) : à ce point du script
  # `$1` est déjà le verbe positionnel nettoyé (les options --scope/--dry-run/--target ont été
  # retirées par la boucle de parsing plus haut), donc c'est le même geste, pas un nouveau
  # mécanisme.
  _vf_target_verb="${1:-}"
  case "$_vf_target_verb" in
    install|update|rollback)
      # D-38-P point 2 : cible pré-existante et NON VIDE → refus par défaut. mkdir -p ci-dessus
      # ne vide jamais un dossier existant, donc ce test reflète fidèlement le contenu
      # PRÉ-existant. (Le test `[ -d "$TARGET_ROOT" ]` d'origine était mort : TARGET_ROOT sort
      # d'un `cd -P … && pwd -P` qui `err` en cas d'échec plus haut, donc c'est forcément un
      # répertoire ici — retiré, mineur revue 38-04.)
      #
      # Exception légitime SANS drapeau : un registre VibeFlow RÉEL déjà posé
      # (scripts/.vibeflow-installed) — c'est une ré-install/update, pas une dispersion. Ajout
      # manager (revue 38-04) : l'exception ne s'ouvre plus sur la SEULE EXISTENCE du fichier — un
      # fichier vide planté à la main la contournait sans aucun signal. Elle exige maintenant un
      # registre non vide et au moins une entrée `mod=version` reconnaissable (vf_registry_state),
      # et la sortie NOMME la voie empruntée. Un registre en état `inconsistent` (écrit par
      # _vf_rollback_mark_inconsistent quand un rollback échoue à mi-course) OUVRE aussi
      # l'exception — c'est la voie de réparation légitime, pas un registre corrompu à rejeter —
      # mais avec une ligne DÉDIÉE, distincte du cas nominal. Sinon, il faut le drapeau explicite
      # --target-nonempty-ok — AUCUN prompt ici (l'engine tourne sans humain sous la main, cf.
      # commentaire VF_TARGET_NONEMPTY_OK ci-dessus) : c'est la skill appelante qui interroge
      # l'utilisateur et repasse ce drapeau.
      if [ -n "$(ls -A "$TARGET_ROOT" 2>/dev/null)" ] && [ "$VF_TARGET_NONEMPTY_OK" != "1" ]; then
        _vf_registry_path="$TARGET_ROOT/$VF_REGISTRY_RELPATH"
        _vf_registry_state="$(vf_registry_state "$_vf_registry_path")"
        case "$_vf_registry_state" in
          valid)
            log "exception de ré-install : registre VibeFlow trouvé ($(grep -cE '^[^=]+=.+$' "$_vf_registry_path" 2>/dev/null || echo 0) modules déclarés) → '$TARGET_ROOT' non vide accepté"
            ;;
          inconsistent)
            log "exception de ré-install (réparation) : registre VibeFlow en état INCONSISTENT trouvé → '$TARGET_ROOT' non vide accepté pour permettre la réparation (rollback ou install par-dessus)"
            ;;
          empty)
            err "--target '$TARGET_ROOT' existe déjà et n'est pas vide (contenu trouvé : $(ls -A "$TARGET_ROOT" | tr '\n' ' ')) — refusé par défaut pour éviter de disperser le payload dans un dossier existant. Relancer avec --target-nonempty-ok si c'est intentionnel."
            ;;
          *)
            # Filet machine (majeur revue 38-04, M-01) : le trio valid|inconsistent|empty est
            # exhaustif AUJOURD'HUI par construction (seules valeurs renvoyées par
            # vf_registry_state), mais rien ne le garantit dans le temps — une 4e valeur future ou
            # une chaîne vide par bug traversait avant ce filet SANS `err` ni `log`, le script
            # continuant avec une cible non vide acceptée sans preuve de registre (fail-open dans
            # une garde de sécurité). Le doute se refuse, il ne se tait pas.
            err "--target '$TARGET_ROOT' : état de registre '$_vf_registry_state' non reconnu — refus par défaut (garde de sécurité, aucune valeur inattendue n'ouvre l'exception)."
            ;;
        esac
        unset _vf_registry_path _vf_registry_state
      fi
      ;;
    *) : ;;  # status/sync/uninstall/verbe vide : LECTURE SEULE ou no-op — rien à protéger ici (bloquant 2)
  esac
  unset _vf_target_verb
else
  case "$VF_SCOPE" in
    user)            TARGET_ROOT="$HOME/.claude" ;;
    project|local)   TARGET_ROOT="./.claude" ;;
  esac
  # AJOUT manager (revue 38-04) : rendre visible l'asymétrie --scope/--target — mesurée pour la
  # MÊME cible physique, `--scope user` accepté (rc=0) et `--target "$HOME/.claude"` refusé
  # (rc=1). On n'harmonise PAS ici (dette consignée côté ROADMAP par le manager, hors périmètre) :
  # juste rendre les deux chemins ÉGALEMENT LISIBLES, même forme, même flux (stderr, cf. le
  # majeur ci-dessus sur log()) que le `log "--target résolu vers : ..."` du chemin --target.
  log "--scope $VF_SCOPE résolu vers : $TARGET_ROOT"
fi
export VF_SCOPE

# ---------- Variables (toutes les cibles rebasées sur TARGET_ROOT) ----------
CACHE_DIR="${VIBEFLOW_CACHE:-.vibeflow-cache}"   # SEULE source (plus de clone)
INSTALLED_REGISTRY="$TARGET_ROOT/$VF_REGISTRY_RELPATH"
BACKUP_DIR="$TARGET_ROOT/.backups"

# ---------- État global de l'accumulateur manifeste (W-2, revue vague 1) ----------
# Initialisées ici — jamais laissées unbound. Sans ce garde, tout appel futur à vf_record ou
# vf_manifest_flush hors de la séquence vf_manifest_reset → … → vf_manifest_flush planterait sous
# `set -u` en « unbound variable », sans message clair sur la cause réelle (cycle non ouvert).
# Les guards explicites dans vf_record/vf_manifest_flush (plus bas) rendent ce cas d'usage
# incorrect visible avec un message précis, au lieu de dépendre du seul message bash générique.
VF_MANIFEST_MOD=""
VF_MANIFEST_TMP=""
# F-01 (correction ciblée 31-04, mandat revue+vérif) : miroir run-scoped de VF_ENGINE_LIB_COPIED
# (770-773) pour la garde de backup de settings.json dans merge_module_hooks. La garde DISQUE
# `[ -f "$TARGET_ROOT/settings.json" ]` est vraie côté PRÉEXISTANT du lab, mais en multi-module
# (`--all`/`--with-deps`) settings.json est aussi créé par un module ANTÉRIEUR du MÊME run — en
# pose réelle le disque reflète ce fait au fil de la boucle (chaque install_module voit le fichier
# posé par le précédent), mais un --dry-run n'écrit RIEN : le disque ne bouge jamais et la garde
# reste fausse à partir du 2e module alors que la pose réelle backuperait bien. Ce drapeau simule
# côté PLAN ce que le disque ferait côté RÉEL : initialisé sur l'état réel du disque (couvre le cas
# préexistant, mono-module inclus), puis mis à 1 dès qu'un module du run a mergé ses hooks — qu'il
# ait trouvé le fichier déjà là ou que ce merge soit celui qui le crée pour le run.
VF_SETTINGS_JSON_WILL_EXIST="0"
# P58-PL-02 : même justification que F-01 ci-dessus. Miroir run-scoped du fichier de poste : 0 au départ,
# 1 dès qu'un poste est posé par CE run (pose réelle ou --dry-run). ensure_worktreeinclude_entries le lit
# pour déclarer au plan ce que la pose écrit ; un test disque seul serait faux en --dry-run (RV-M7).
VF_ROLE_WILL_EXIST="0"
[ -f "$TARGET_ROOT/settings.json" ] && VF_SETTINGS_JSON_WILL_EXIST="1"
# Compteur de copies dégradées (D-31-11 point 4) de la pose EN COURS — remis à 0 par
# vf_manifest_reset (appelée en tête d'install_module), lu en fin d'install_module pour le
# compte rendu. Jamais unbound (même discipline que les deux variables ci-dessus).
VF_DEGRADED_COPIES_COUNT=0
# D-31-14 : compteur des poses hors cycle manifeste (vf_record no-op silencieux faute de cycle
# ouvert, cf. commentaire de vf_record) — remis à 0 par sync_module_governance, lu en fin de
# fonction pour UNE ligne de compte rendu PAR MODULE (jamais une ligne par chemin, cf. décision).
VF_NOCYCLE_COUNT=0

# ---------- Cache (SCOPE-02 : plus de clone/pull, le cache doit exister) ----------
require_cache() {
  [ -d "$CACHE_DIR" ] || err "Cache introuvable : $CACHE_DIR (fournir VIBEFLOW_CACHE)"
}

list_available_modules() {
  require_cache
  for d in "$CACHE_DIR"/*/; do
    name=$(basename "$d")
    [ "$name" = "_internal" ] && continue
    if [ -f "${d}VERSION" ]; then
      echo "$name"
    fi
  done
}

module_version_available() {
  local mod="$1"
  cat "$CACHE_DIR/$mod/VERSION" 2>/dev/null || echo "—"
}

# strip_final_cr — retire le SEUL retour chariot final de chaque ligne (stdin → stdout). Le registre, versionné
# en scope project et extrait en CRLF (Windows, core.autocrlf=true), est lu comme le même fichier en LF ; l'état
# « proposé » (ignoré par git) est lu de la même façon.
# Un \r au milieu d'une ligne reste en place, donc rejeté par les filtres de format qui suivent (arbitrage Samuel,
# AskUserQuestion session principale, 2026-11-06). Le \r est posé par printf : sed BSD ne connaît pas `\r`.
strip_final_cr() { sed "s/$(printf '\r')\$//"; }

module_version_installed() {
  local mod="$1"
  if [ -f "$INSTALLED_REGISTRY" ]; then
    strip_final_cr < "$INSTALLED_REGISTRY" | grep "^$mod=" 2>/dev/null | cut -d= -f2 || echo "—"
  else
    echo "—"
  fi
}

mark_installed() {
  local mod="$1"
  local version="$2"
  # BL35-R5-S1 (arbitrage Samuel, AskUserQuestion session principale, 2026-11-05, « Refuser une version
  # vide (Recommandé) ») : une version vide vaudrait un retrait dans _registry_rewrite — « installé »
  # rc 0 sans ligne au registre. Refus explicite, rien ne passe en silence.
  [ -n "$version" ] || err "mark-installed : version vide pour $mod (VERSION vide ?) — refus, registre inchangé"
  if vf_dry_run; then
    # F-04 (correction ciblée 31-04) : verbe selon l'existence RÉELLE de la cible (D-31-05, + crée
    # / ~ modifie) — sur un lab vierge, $INSTALLED_REGISTRY n'existe pas encore : c'est une
    # création, pas une modification. Sans conséquence sur le manifeste (scripts/.vibeflow-installed
    # est dans la liste close d'exclusions D-31-03, jamais consigné quel que soit le verbe) —
    # correction de LECTURE du plan uniquement (ADR-031, consentement éclairé).
    local verb="~"
    [ -f "$INSTALLED_REGISTRY" ] || verb="+"
    vf_declare_write "$verb" "$INSTALLED_REGISTRY" "$mod=$version"
    return 0
  fi
  _registry_rewrite "mark-installed" "$mod" "$version"
}

# _registry_rewrite <appelant> <module> [version] — primitive UNIQUE d'écriture du registre, partagée par
# mark_installed (version donnée : la ligne est (ré)inscrite) et mark_uninstalled (version vide : la ligne est
# retirée, un registre absent n'est pas créé).
# BL35-A4 (arbitrage Samuel, AskUserQuestion session principale, 2026-11-05 : « Corriger dans la même PR »),
# famille HIGH de CONCERNS.md:144 : même durcissement que mark_offered. Aucune écriture ne suit un lien
# symbolique, ni le registre ni son temporaire (un lien posé par un dépôt jugé ferait écraser un fichier de
# l'humain) ; l'ancien contenu n'est recopié que pour les lignes au format du registre `<module>=<version>`
# (module [a-z0-9-]+, version sans `=` ni blanc : celle que lisent `cut -d= -f2` et role_notice).
# `INCONSISTENT:<étape>:<version>` du rollback a ce format et survit au filtre.
# BL35-A5 (arbitrage Samuel, AskUserQuestion session principale, 2026-11-05 : « Corriger dans la même PR
# (Recommandé) ») : M-1 (mark_uninstalled n'avait aucun contrôle de lien), m-1 (registre illisible : les autres
# modules étaient effacés en silence), m-2 (registre = répertoire : le mv rangeait le temporaire DANS le
# répertoire, rc 0 sans inscription) → tout registre existant qui n'est pas un fichier régulier lisible est refusé.
_registry_rewrite() {
  local who="$1" mod="$2" version="${3:-}"
  local reg="$INSTALLED_REGISTRY" tmp="${INSTALLED_REGISTRY}.tmp"
  [ ! -L "$reg" ] || err "$who : $VF_REGISTRY_RELPATH est un lien symbolique — refus, rien n'est écrit"
  [ ! -L "$tmp" ] || err "$who : ${VF_REGISTRY_RELPATH}.tmp est un lien symbolique — refus, rien n'est écrit"
  if [ -e "$reg" ]; then
    [ -f "$reg" ] || err "$who : $VF_REGISTRY_RELPATH n'est pas un fichier régulier — refus, rien n'est écrit"
    [ -r "$reg" ] || err "$who : $VF_REGISTRY_RELPATH illisible — refus, registre inchangé"
  elif [ -z "$version" ]; then
    return 0   # retrait sur un registre absent : rien à faire, et on ne le crée pas
  else
    mkdir -p "$(dirname "$reg")"
    : > "$reg"
  fi
  rm -f "$tmp"
  # Création exclusive (noclobber) : un lien apparu entre le contrôle et l'écriture n'est pas suivi.
  if ! ( set -C
         { strip_final_cr < "$reg" 2>/dev/null | grep -E '^[a-z0-9-]+=[^=[:space:]]+$' 2>/dev/null | grep -v "^$mod=" || true
           [ -z "$version" ] || echo "$mod=$version"
         } > "$tmp" ) 2>/dev/null; then
    rm -f "$tmp"; err "$who : écriture de ${VF_REGISTRY_RELPATH}.tmp impossible — registre inchangé"
  fi
  mv "$tmp" "$reg" || { rm -f "$tmp"; err "$who : remplacement de $VF_REGISTRY_RELPATH impossible"; }
}

mark_uninstalled() {
  local mod="$1"
  # Durcissement (correction ciblée 31-04) : garde INTERNE, symétrique de mark_installed —
  # jusqu'ici sûre uniquement parce que les 2 appelants actuels (cleanup_retired_modules,
  # uninstall_module) gatent DÉJÀ à l'appel. D-31-01 veut UN SEUL point de bascule par site : sans
  # cette garde, un futur appelant (D-31-09, dernière vague) qui oublierait sa propre garde externe
  # ferait muter $INSTALLED_REGISTRY sur disque pendant un --dry-run. `return 0` : pas d'annonce
  # ici — les deux appelants annoncent déjà eux-mêmes (verbe -, no-op manifeste par construction,
  # D-31-02), une 2e annonce depuis ce site dupliquerait la ligne.
  vf_dry_run && return 0
  _registry_rewrite "mark-uninstalled" "$mod"
}

# ---------- Manifeste de pose (D-31-01/02/03, Phase 31 vague TRACER) ----------
# Le manifeste est le SOUS-PRODUIT de la pose : vf_place_file écrit ET consigne dans le même
# appel (via vf_record), jamais une énumération séparée du cache (Pitfall 1, 31-RESEARCH.md).
# Format : un chemin par ligne, relatif à TARGET_ROOT, LF, trié LC_ALL=C, jamais de répertoire.

vf_manifest_path() {
  local mod="$1"
  echo "$TARGET_ROOT/scripts/.vibeflow-manifest-$mod"
}

# Liste close des artefacts qu'un module NE possède PAS exclusivement (D-31-03). Point UNIQUE
# de définition — ne jamais dupliquer ces motifs ailleurs dans le fichier.
vf_manifest_excluded() {
  local relpath="$1"
  case "$relpath" in
    scripts/vf-portable.sh)       return 0 ;;  # propriété exclusive de l'engine (copy_engine_lib), partagée entre modules
    scripts/runtime-cli-dispatch.sh) return 0 ;;  # idem, miroir (copy_runtime_dispatch, correction ciblée jointure 38)
    scripts/.vibeflow-target)     return 0 ;;  # idem, miroir (write_target_marker, TGT-04) — marqueur de cible engine-owned
    vibeflow-role)                return 0 ;;  # idem (role_write_file, P58-D-01) — poste du lab, fichier local engine-owned
    memory/*)                     return 0 ;;  # contenu vivant du lab semé par seed-registres.sh, pas un artefact de pose
    scripts/.vibeflow-installed)  return 0 ;;  # état du moteur, pas contenu de module
    scripts/.vibeflow-offered)    return 0 ;;  # idem : modules déjà proposés par /vf-update, état du moteur
    scripts/.vibeflow-manifest-*) return 0 ;;  # le manifeste ne se consigne jamais lui-même (boucle de convergence)
    scripts/.vibeflow-sha256-*)   return 0 ;;  # empreintes de pose (#166), nom HORS du motif du manifeste : jamais découvert par glob
    .backups/*)                   return 0 ;;  # filet de sécurité, jamais candidat à suppression automatique
    settings.json)                return 0 ;;  # M5 (revue 31-03) : fichier MERGÉ par merge_module_hooks, pas posé — était
                                                 # neutralisé par un second filtre privé sous T6, hors du point UNIQUE D-31-03
    settings.local.json)          return 0 ;;  # idem, miroir --settings-local (scope project|local)
  esac
  return 1
}

# ---------- Patches locaux des modules (#166) ----------
# Un fichier de module posé sur un fichier du lab qui a été modifié à la main perdait la
# modification sans un mot. La détection vit dans la couture de pose (vf_place_file, boucle de
# vf_place_tree), jamais site par site. Minimum viable : détecter, sauvegarder, avertir — le
# moteur pose TOUJOURS la version du cache, pas d'overlay. Elle couvre TOUTE pose qui écrase un
# fichier de module : l'install, l'update à version changée ET la resync à version égale
# (sync_module_governance), en pose réelle comme en --dry-run (`[plan] !`).
#
# Une SESSION de pose par module (vf_lp_begin … vf_lp_end) porte tout l'état : jamais d'état qui
# fuit d'un module au suivant, donc le plan et la pose ne dépendent ni de l'ordre ni du mode.
# Référence, par priorité : (1) l'empreinte sha256 enregistrée à la pose précédente
# (scripts/.vibeflow-sha256-<mod>, une ligne « <sha256>  <chemin relatif> », nom HORS du motif
# .vibeflow-manifest-* que la convergence découvre par glob) ; (2) faute d'empreinte, le même
# fichier dans le cache de la version installée du module, passé par les MÊMES retouches que la
# pose (réécriture --target, injection MCP des agents) ; (3) sinon aucune conclusion — jamais un
# « inchangé » affirmé, et une ligne par module et par run le dit. Hors détection : tout ce que
# vf_manifest_excluded exclut.
# Coût : le cas nominal (aucun patch local) ne fourche rien par fichier — un hachage PAR LOTS des
# fichiers du lab présents dans l'empreinte précédente, au début de la session, donne l'ensemble
# des CANDIDATS ; cmp, diff et sauvegarde ne concernent que ceux-là.
PYX="-Xutf8"
VF_LP_HASH=""                                # outil de hachage retenu par la sonde (ou none) ; vide = pas encore sondé
VF_LP_TS="$(date +%Y%m%d-%H%M%S)"            # un seul dossier de sauvegarde par run
VF_LP_RUNDIR=""                              # posé à la première détection, dossier créé paresseusement
VF_LP_COUNT=0
VF_LP_LIST=""                                # chemins relatifs, un par ligne (annonce de fin de run)
# --- État PAR SESSION (module), remis à zéro par vf_lp_begin / vf_lp_end ---
VF_LP_MOD=""                                 # module en cours de pose ; vide = hors session, aucune détection
VF_LP_OLD=""                                 # dossier du module dans le cache de l'ancienne version
VF_LP_MODE=""                                # sha (empreintes) | old (ancien cache) | none (aucune référence)
VF_LP_KNOWN=""                               # chemins de l'empreinte précédente, "\n<rel>\n<rel>\n"
VF_LP_CAND=""                                # sous-ensemble dont l'empreinte du lab diffère de celle enregistrée
VF_LP_NOREF_SAID=0                           # la ligne « aucune référence » est émise une fois par session
VF_LP_SYNC=0                                 # 1 = resync (pose hors cycle manifeste) : les chemins posés sont collectés
VF_LP_PLACED=""                              # fichier temporaire des chemins posés pendant la resync
VF_LP_REL=""                                 # sortie de vf_lp_rel (sans sous-shell)
VF_LP_SNAP=""                                # empreintes des agents avant l'injection MCP

vf_sha_path() { echo "$TARGET_ROOT/scripts/.vibeflow-sha256-$1"; }

# vf_lp_run <outil> — empreinte du stdin (une seule forme de lecture pour les trois outils).
vf_lp_run() {
  case "$1" in
    sha256sum) sha256sum ;;
    shasum)    shasum -a 256 ;;
    python3)   python3 -I $PYX -c 'import hashlib,sys;print(hashlib.sha256(sys.stdin.buffer.read()).hexdigest())' ;;
  esac
}

# vf_lp_run_many <outil> <fichiers…> — « <sha256>  <chemin> » par fichier, UN appel d'outil.
vf_lp_run_many() {
  local t="$1"; shift
  case "$t" in
    sha256sum) sha256sum -- "$@" ;;
    shasum)    shasum -a 256 -- "$@" ;;
    python3)   python3 -I $PYX -c 'import hashlib,sys;print("\n".join(hashlib.sha256(open(p,"rb").read()).hexdigest()+"  "+p for p in sys.argv[1:]))' "$@" ;;
  esac
}

# vf_lp_probe — choisit UNE fois par run le premier outil qui rend la bonne empreinte d'un témoin
# connu (un binaire présent mais cassé ne compte pas). Appelée hors sous-shell (vf_lp_begin,
# vf_manifest_flush) : sinon le choix se perdrait. Aucun outil → une ligne de log, aucune conclusion.
vf_lp_probe() {
  [ -z "$VF_LP_HASH" ] || return 0
  local want="2d711642b726b04401627ca9fbac32f5c8530fb1903cc4db02258717921a4881" got t
  for t in sha256sum shasum python3; do
    command -v "$t" >/dev/null 2>&1 || continue
    got="$(printf x | vf_lp_run "$t" 2>/dev/null)" || got=""
    if [ "${got%% *}" = "$want" ]; then VF_LP_HASH="$t"; return 0; fi
  done
  VF_LP_HASH="none"
  log "  détection des patches locaux indisponible : aucun outil sha256"
  return 0
}

# vf_lp_sha <fichier> — empreinte (64 hex) sur stdout, rc 1 sans outil ou en cas d'échec.
vf_lp_sha() {
  case "$VF_LP_HASH" in ""|none) return 1 ;; esac
  local out
  out="$(vf_lp_run "$VF_LP_HASH" < "$1" 2>/dev/null)" || return 1
  out="${out%% *}"
  [ "${#out}" -eq 64 ] || return 1
  printf '%s' "$out"
}

# vf_lp_hash_rels — lit des chemins relatifs à TARGET_ROOT (un par ligne) sur stdin, écrit
# « <sha256>  <rel> » sur stdout : un appel d'outil par lot de 200, jamais un par fichier. Ignore
# ce qui n'est pas un fichier régulier (liens compris). Un fichier illisible n'a pas de ligne.
vf_lp_hash_rels() {
  local rel n=0 batch
  batch=()
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    if [ -f "$TARGET_ROOT/$rel" ] && [ ! -L "$TARGET_ROOT/$rel" ]; then
      batch[$n]="$rel"; n=$((n + 1))
    fi
    if [ "$n" -ge 200 ]; then
      ( cd "$TARGET_ROOT" && vf_lp_run_many "$VF_LP_HASH" "${batch[@]}" ) 2>/dev/null || true
      batch=(); n=0
    fi
  done
  if [ "$n" -gt 0 ]; then
    ( cd "$TARGET_ROOT" && vf_lp_run_many "$VF_LP_HASH" "${batch[@]}" ) 2>/dev/null || true
  fi
  return 0
}

# vf_lp_rel <chemin> — chemin relatif à TARGET_ROOT dans VF_LP_REL, SANS sous-shell dans le cas
# courant (chemin déjà propre sous TARGET_ROOT) ; forme à normaliser → vf_rel_to_target. rc 1 si
# le chemin est hors de TARGET_ROOT.
vf_lp_rel() {
  local d="$1" r
  VF_LP_REL=""
  case "$d" in
    "$TARGET_ROOT"/*)
      r="${d#"$TARGET_ROOT"/}"
      case "$r" in
        ""|/*|./*|../*|*/./*|*/../*|*//*|*/.|*/..) ;;
        *) VF_LP_REL="$r"; return 0 ;;
      esac
      ;;
  esac
  VF_LP_REL="$(vf_rel_to_target "$d")" || { VF_LP_REL=""; return 1; }
  return 0
}

# vf_lp_recorded <mod> <rel> — empreinte enregistrée pour <rel>, rc 1 si absente. ENVIRON, pas
# `-v` : awk interprète les antislashs d'une valeur passée par -v.
vf_lp_recorded() {
  local f
  f="$(vf_sha_path "$1")"
  [ -f "$f" ] && [ -r "$f" ] || return 1
  VF_LP_P="$2" awk 'length($0) > 66 && substr($0, 65, 2) == "  " && substr($0, 67) == ENVIRON["VF_LP_P"] { print substr($0, 1, 64); f = 1; exit } END { exit !f }' "$f" 2>/dev/null
}

# vf_lp_find_old <mod> — retrouve le module dans le cache de la version INSTALLÉE : la version du
# registre est celle du MODULE (≠ celle du plugin), on balaie donc les caches frères de CACHE_DIR
# et on compare leur $mod/VERSION. Best-effort : rien de trouvé → VF_LP_OLD vide.
vf_lp_find_old() {
  VF_LP_OLD=""
  local inst d cur
  inst="$(module_version_installed "$1")"
  case "$inst" in ""|"—"|INCONSISTENT:*) return 0 ;; esac
  cur="${CACHE_DIR%/}"
  for d in "$(dirname "$cur")"/*; do
    [ -d "$d" ] || continue
    [ "${d%/}" = "$cur" ] && continue
    [ -f "$d/$1/VERSION" ] || continue
    if [ "$(cat "$d/$1/VERSION" 2>/dev/null)" = "$inst" ]; then VF_LP_OLD="$d/$1"; return 0; fi
  done
  return 0
}

# vf_lp_begin <mod> [sync] — ouvre la session de pose d'un module : remet TOUT l'état à zéro, puis
# charge la référence. Avec une empreinte précédente, hache d'un seul lot les fichiers du lab
# qu'elle nomme et en tire les candidats (empreinte différente) ; sinon repli sur l'ancien cache.
# [sync] = resync à version égale : pas de cycle manifeste, les chemins posés sont collectés pour
# mettre les empreintes à jour en fin de session (sinon l'update suivant lèverait une fausse alerte).
vf_lp_begin() {
  local mod="$1" f curf cand known="" nl=$'\n'
  VF_LP_MOD=""; VF_LP_OLD=""; VF_LP_MODE="none"; VF_LP_KNOWN=""; VF_LP_CAND=""
  VF_LP_NOREF_SAID=0; VF_LP_SYNC="${2:+1}"; VF_LP_SYNC="${VF_LP_SYNC:-0}"; VF_LP_PLACED=""
  vf_lp_probe
  case "$VF_LP_HASH" in ""|none) return 0 ;; esac
  VF_LP_MOD="$mod"
  if [ "$VF_LP_SYNC" = "1" ] && ! vf_dry_run; then
    VF_LP_PLACED="$(mktemp 2>/dev/null)" || VF_LP_PLACED=""
  fi
  vf_lp_find_old "$mod"
  f="$(vf_sha_path "$mod")"
  # Détection best-effort : un fichier d'empreintes illisible (permissions, E/S) la DÉGRADE — repli sur
  # l'ancien cache ou « aucune référence », une ligne de log — et ne fait jamais échouer la pose.
  if [ -f "$f" ] && { [ ! -r "$f" ] || ! known="$(awk 'length($0) > 66 && substr($0, 65, 2) == "  " { print substr($0, 67) }' "$f" 2>/dev/null)"; }; then
    log "  [local-patches] $mod : empreintes illisibles ($f) — détection dégradée à cette pose"
    f=""
  fi
  if [ -n "$f" ] && [ -f "$f" ]; then
    VF_LP_MODE="sha"
    VF_LP_KNOWN="$known"
    if [ -n "$VF_LP_KNOWN" ] && curf="$(mktemp 2>/dev/null)"; then
      printf '%s\n' "$VF_LP_KNOWN" | vf_lp_hash_rels > "$curf" 2>/dev/null || true
      if cand="$(awk 'NR == FNR { ok[$0] = 1; next } length($0) > 66 && !($0 in ok) { print substr($0, 67) }' "$curf" "$f" 2>/dev/null)"; then
        VF_LP_CAND="$nl$cand$nl"
        VF_LP_KNOWN="$nl$VF_LP_KNOWN$nl"
      else
        VF_LP_KNOWN=""    # lecture impossible : tout fichier passe par la vérification exacte
      fi
      rm -f "$curf"
    else
      VF_LP_KNOWN=""    # lot impossible : tout fichier passe par la vérification exacte
    fi
  elif [ -n "$VF_LP_OLD" ]; then
    VF_LP_MODE="old"
  fi
  return 0
}

# vf_lp_end — referme la session : en resync, met à jour les empreintes des fichiers reposés ;
# efface tout l'état (rien ne fuit vers le module suivant).
vf_lp_end() {
  if [ -n "$VF_LP_PLACED" ]; then
    vf_lp_sync_merge
    rm -f "$VF_LP_PLACED"
  fi
  VF_LP_MOD=""; VF_LP_OLD=""; VF_LP_MODE=""; VF_LP_KNOWN=""; VF_LP_CAND=""
  VF_LP_NOREF_SAID=0; VF_LP_SYNC=0; VF_LP_PLACED=""
  return 0
}

# vf_lp_inject_copy <fichier> <rel> — rejoue, sur une COPIE, la retouche que la pose fait ensuite
# sur les agents (injection MCP, même injecteur, même .mcp.json) : la référence d'un agent est ce
# que le moteur aurait posé, pas le cache brut. Sans effet hors agents/*.md, sans clé vf-mcp-* ou
# sans injecteur ; jamais d'écriture ailleurs que dans <fichier>.
vf_lp_inject_copy() {
  local f="$1" rel="$2" injector
  case "$rel" in agents/*.md) ;; *) return 0 ;; esac
  grep -q 'vf-mcp-' "$f" 2>/dev/null || return 0
  injector="$(find_mcp_injector)"
  [ -n "$injector" ] || return 0
  bash "$injector" --target "$f" --mcp-json "./.mcp.json" >/dev/null 2>&1 || true
  return 0
}

# vf_lp_check <src> <dest> — appelée AVANT l'écrasement de <dest> par <src>. Détecte, si <dest>
# existe, diffère du nouveau fichier ET diffère de la référence ; sauvegarde la version du lab,
# écrit le diff « nouveau → lab » à côté (il se réapplique sur la version posée), puis rend la
# main : la pose qui suit est normale. En --dry-run : la ligne [plan] ! seule, aucune écriture.
# Best-effort : ne fait jamais échouer la pose (retours 0 partout). Le « nouveau » et l'ancien
# sont les contenus tels que la pose les laisserait (réécriture --target, injection MCP).
vf_lp_check() {
  local src="$1" dest="$2" rel newp oldp oldc ref cur tmpd rcd=0 nl=$'\n'
  [ -n "$VF_LP_MOD" ] || return 0
  [ -f "$dest" ] && [ ! -L "$dest" ] || return 0
  vf_lp_rel "$dest" || return 0
  rel="$VF_LP_REL"
  if vf_manifest_excluded "$rel"; then return 0; fi
  # Chemin nominal : le fichier du lab porte l'empreinte posée la dernière fois — rien à lire,
  # rien à fourcher.
  if [ "$VF_LP_MODE" = "sha" ]; then
    case "$VF_LP_KNOWN" in
      *"$nl$rel$nl"*)
        case "$VF_LP_CAND" in *"$nl$rel$nl"*) ;; *) return 0 ;; esac
        ;;
    esac
  fi
  tmpd="$(mktemp -d 2>/dev/null)" || return 0
  mkdir "$tmpd/new" "$tmpd/old" 2>/dev/null || { rm -rf "$tmpd"; return 0; }
  newp="$tmpd/new/${dest##*/}"
  cp "$src" "$newp" 2>/dev/null || { rm -rf "$tmpd"; return 0; }
  vf_rewrite_target_refs "$newp"
  vf_lp_inject_copy "$newp" "$rel"
  # Lab déjà identique au nouveau fichier : rien à perdre, rien à dire.
  if cmp -s "$dest" "$newp"; then
    rm -rf "$tmpd"
    return 0
  fi
  ref="$(vf_lp_recorded "$VF_LP_MOD" "$rel")" || ref=""
  if [ -z "$ref" ] && [ -n "$VF_LP_OLD" ]; then
    case "$src" in
      "$CACHE_DIR/$VF_LP_MOD"/*)
        oldp="$VF_LP_OLD/${src#"$CACHE_DIR/$VF_LP_MOD"/}"
        if [ -f "$oldp" ]; then
          oldc="$tmpd/old/${dest##*/}"
          if cp "$oldp" "$oldc" 2>/dev/null; then
            vf_rewrite_target_refs "$oldc"
            vf_lp_inject_copy "$oldc" "$rel"
            ref="$(vf_lp_sha "$oldc")" || ref=""
          fi
        fi
        ;;
    esac
  fi
  if [ -z "$ref" ]; then
    if [ "$VF_LP_MODE" = "none" ] && [ "$VF_LP_NOREF_SAID" -eq 0 ]; then
      VF_LP_NOREF_SAID=1
      log "[local-patches] $VF_LP_MOD : aucune référence connue, détection non concluante à cette pose"
    fi
    rm -rf "$tmpd"
    return 0
  fi
  cur="$(vf_lp_sha "$dest")" || cur=""
  if [ -z "$cur" ] || [ "$cur" = "$ref" ]; then
    rm -rf "$tmpd"
    return 0
  fi
  if vf_dry_run; then
    printf '[plan] ! %s  (patch local)\n' "$dest"
    rm -rf "$tmpd"
    return 0
  fi
  [ -n "$VF_LP_RUNDIR" ] || VF_LP_RUNDIR="$BACKUP_DIR/local-patches-$VF_LP_TS"
  if mkdir -p "$(dirname "$VF_LP_RUNDIR/$rel")" 2>/dev/null && cp -p "$dest" "$VF_LP_RUNDIR/$rel" 2>/dev/null; then
    diff -u -L "a/$rel" -L "b/$rel" "$newp" "$dest" > "$VF_LP_RUNDIR/$rel.patch" 2>/dev/null || rcd=$?
    if [ "$rcd" -gt 1 ]; then
      rcd=0
      diff -u "$newp" "$dest" > "$VF_LP_RUNDIR/$rel.patch" 2>/dev/null || rcd=$?
    fi
    if [ "$rcd" -gt 1 ]; then
      rm -f "$VF_LP_RUNDIR/$rel.patch"
      log "  [local-patches] diff indisponible pour $rel — sauvegarde seule"
    fi
    VF_LP_COUNT=$((VF_LP_COUNT + 1))
    VF_LP_LIST="$VF_LP_LIST$rel"$'\n'
  else
    log "  [local-patches] sauvegarde impossible pour $rel — fichier remplacé sans copie"
  fi
  rm -rf "$tmpd"
  return 0
}

# vf_lp_report — annonce des patches remplacés pendant ce run, UNE fois (le compteur est remis à
# zéro) même sur `update --all` multi-modules. Rien si aucun fichier. Posée en `trap … EXIT` : elle
# sort sur TOUTE sortie qui suit un écrasement, abort `set -e` ou err() compris.
vf_lp_report() {
  [ "${VF_LP_COUNT:-0}" -gt 0 ] || return 0
  log "[local-patches] $VF_LP_COUNT fichier(s) modifié(s) localement ont été remplacés — sauvegardes et diffs : $VF_LP_RUNDIR"
  local p
  while IFS= read -r p; do
    if [ -n "$p" ]; then log "  $p"; fi
  done <<EOF_LP
$VF_LP_LIST
EOF_LP
  VF_LP_COUNT=0
  VF_LP_LIST=""
  return 0
}
trap 'vf_lp_report || :' EXIT

# vf_lp_ignore_rule — l'empreinte d'un agent injecté dépend du .mcp.json de CETTE machine : le
# fichier d'empreintes est un état propre à la machine, il ne se commite pas. Règle unique dans
# ./.gitignore (scope project compris, comme le fichier de poste), posée AVANT le fichier. Rien en
# scope user ni sous --target. Best-effort : un .gitignore inutilisable est dit, jamais fatal.
vf_lp_ignore_rule() { vf_local_ignore_rule ".claude/scripts/.vibeflow-sha256-*" "local-patches"; }

# vf_local_ignore_rule <règle> <étiquette> — corps partagé : une règle d'ignorance d'un état local de la machine.
vf_local_ignore_rule() {
  local rule="$1" label="$2" f="./.gitignore" cr eol=""
  case "$VF_SCOPE" in project|local) ;; *) return 0 ;; esac
  if [ -n "$VF_TARGET_OVERRIDE" ]; then return 0; fi
  cr="$(printf '\r')"
  if vf_dry_run; then
    if [ -f "$f" ] && grep -qxF -e "$rule" -e "$rule$cr" "$f"; then return 0; fi
    vf_declare_write "~" "$f" "$rule"
    return 0
  fi
  if [ -L "$f" ] || { [ -e "$f" ] && [ ! -f "$f" ]; }; then
    log "  [$label] ./.gitignore inutilisable (lien ou non régulier) — règle $rule non écrite"
    return 0
  fi
  if [ -f "$f" ]; then
    if grep -qxF -e "$rule" -e "$rule$cr" "$f"; then return 0; fi
    if LC_ALL=C grep -q "$cr" "$f"; then eol="$cr"; fi
    if [ -s "$f" ] && [ "$(tail -c 1 "$f" | wc -l | tr -d ' ')" -eq 0 ]; then
      printf '%s\n' "$eol" >> "$f" 2>/dev/null || { log "  [$label] écriture de ./.gitignore échouée"; return 0; }
    fi
  fi
  if printf '%s%s\n' "$rule" "$eol" >> "$f" 2>/dev/null; then
    log "  gitignore += $rule"
  else
    log "  [$label] écriture de ./.gitignore échouée — règle $rule non écrite"
  fi
  return 0
}

# vf_sha_write <mod> <liste triée de chemins relatifs> — écrit, atomiquement (tmp + mv, hors du
# motif du manifeste), l'empreinte de chaque fichier tel qu'il est sur disque MAINTENANT : après
# réécriture --target et après les retouches faites par install_module (injection MCP des agents),
# donc la référence du prochain passage. Hachage PAR LOTS. Sans outil sha256 : aucun fichier (un
# ancien fichier serait périmé, on le retire plutôt que de laisser conclure faux).
vf_sha_write() {
  local mod="$1" list="$2" target tmp
  target="$(vf_sha_path "$mod")"
  if [ "$VF_LP_HASH" = "none" ]; then rm -f "$target"; return 0; fi
  vf_lp_ignore_rule
  tmp="$target.tmp.$$"
  # Écriture best-effort : un échec (dossier ou disque non inscriptible) ne fait pas échouer la pose ; une
  # ligne de log, et l'ancien fichier — devenu périmé — est retiré plutôt que de laisser conclure faux.
  if vf_lp_hash_rels < "$list" > "$tmp" 2>/dev/null && LC_ALL=C sort "$tmp" > "$tmp.s" 2>/dev/null && mv "$tmp.s" "$target" 2>/dev/null; then
    rm -f "$tmp"
  else
    rm -f "$tmp" "$tmp.s" 2>/dev/null || true
    rm -f "$target" 2>/dev/null || true
    log "  [local-patches] $mod : empreintes non écrites ($target) — détection indisponible au prochain passage"
  fi
  return 0
}

# vf_lp_sync_merge — fin d'une resync : les fichiers qu'elle vient de reposer reçoivent l'empreinte
# de ce qui est sur disque (fusion dans le fichier existant, ou création). Un fichier posé hors
# manifeste n'entre pas au manifeste, mais son empreinte est exacte : c'est la référence du prochain
# passage. N'écrit rien si le contenu ne change pas.
vf_lp_sync_merge() {
  local d list newf tmp target
  case "$VF_LP_HASH" in ""|none) return 0 ;; esac
  [ -s "$VF_LP_PLACED" ] || return 0
  list="$(mktemp 2>/dev/null)" || return 0
  newf="$(mktemp 2>/dev/null)" || { rm -f "$list"; return 0; }
  while IFS= read -r d; do
    [ -n "$d" ] || continue
    vf_lp_rel "$d" || continue
    if vf_manifest_excluded "$VF_LP_REL"; then continue; fi
    printf '%s\n' "$VF_LP_REL" >> "$list"
  done < "$VF_LP_PLACED"
  LC_ALL=C sort -u "$list" | vf_lp_hash_rels > "$newf" 2>/dev/null || true
  if [ -s "$newf" ]; then
    target="$(vf_sha_path "$VF_LP_MOD")"
    tmp="$target.tmp.$$"
    vf_lp_ignore_rule
    mkdir -p "$TARGET_ROOT/scripts" 2>/dev/null || true
    # Best-effort : une fusion impossible (fichier illisible, écriture refusée) est dite, jamais fatale.
    if [ -f "$target" ]; then
      if [ -r "$target" ] && awk 'NR == FNR { if (length($0) > 66) p[substr($0, 67)] = 1; print; next } length($0) > 66 && !(substr($0, 67) in p) { print }' "$newf" "$target" 2>/dev/null | LC_ALL=C sort > "$tmp" 2>/dev/null; then
        if cmp -s "$tmp" "$target"; then rm -f "$tmp"
        elif ! mv "$tmp" "$target" 2>/dev/null; then rm -f "$tmp"; log "  [local-patches] $VF_LP_MOD : empreintes non mises à jour (écriture refusée)"; fi
      else
        rm -f "$tmp" 2>/dev/null || true
        log "  [local-patches] $VF_LP_MOD : empreintes illisibles ($target) — non mises à jour par la resync"
      fi
    elif LC_ALL=C sort "$newf" > "$tmp" 2>/dev/null && mv "$tmp" "$target" 2>/dev/null; then
      :
    else
      rm -f "$tmp" 2>/dev/null || true
      log "  [local-patches] $VF_LP_MOD : empreintes non écrites (écriture refusée)"
    fi
  fi
  rm -f "$list" "$newf"
  return 0
}

# vf_lp_snap_agents / vf_lp_refresh_agents — encadrent l'injection MCP. Elle réécrit TOUS les
# agents du lab, ceux des modules posés plus tôt (ou non touchés par ce run) compris : leur
# empreinte enregistrée devient périmée sans que personne n'y ait touché. Après l'injection, tout
# agent que le SEUL injecteur a changé (empreinte d'avant == empreinte enregistrée) reçoit son
# empreinte d'après. Un agent déjà modifié à la main avant l'injection garde l'ancienne : le patch
# local reste détectable. Pas d'effet en --dry-run (l'injecteur n'y tourne pas).
vf_lp_snap_agents() {
  local f
  VF_LP_SNAP=""
  vf_dry_run && return 0
  case "$VF_LP_HASH" in ""|none) return 0 ;; esac
  VF_LP_SNAP="$(mktemp 2>/dev/null)" || { VF_LP_SNAP=""; return 0; }
  for f in "$TARGET_ROOT/agents/"*.md; do
    if [ -f "$f" ]; then printf 'agents/%s\n' "${f##*/}"; fi
  done | vf_lp_hash_rels > "$VF_LP_SNAP" || true
  return 0
}

vf_lp_refresh_agents() {
  local f after chg sf tmp
  [ -n "$VF_LP_SNAP" ] || return 0
  after="$(mktemp 2>/dev/null)" || { rm -f "$VF_LP_SNAP"; VF_LP_SNAP=""; return 0; }
  chg="$(mktemp 2>/dev/null)" || { rm -f "$VF_LP_SNAP" "$after"; VF_LP_SNAP=""; return 0; }
  for f in "$TARGET_ROOT/agents/"*.md; do
    if [ -f "$f" ]; then printf 'agents/%s\n' "${f##*/}"; fi
  done | vf_lp_hash_rels > "$after" || true
  awk 'NR == FNR { if (length($0) > 66) b[substr($0, 67)] = substr($0, 1, 64); next } length($0) > 66 { r = substr($0, 67); h = substr($0, 1, 64); if ((r in b) && b[r] != h) printf "%s\t%s\t%s\n", r, b[r], h }' "$VF_LP_SNAP" "$after" > "$chg" 2>/dev/null || : > "$chg"
  if [ -s "$chg" ]; then
    for sf in "$TARGET_ROOT/scripts/".vibeflow-sha256-*; do
      [ -f "$sf" ] || continue
      # Best-effort, module par module : un fichier d'empreintes illisible ou non réécrivable est dit et sauté.
      if [ ! -r "$sf" ]; then
        log "  [local-patches] empreintes illisibles ($sf) — non rafraîchies après l'injection MCP"
        continue
      fi
      tmp="$sf.tmp.$$"
      if awk -F'\t' 'NR == FNR { bef[$1] = $2; aft[$1] = $3; next } { r = substr($0, 67); if (length($0) > 66 && (r in bef) && substr($0, 1, 64) == bef[r]) print aft[r] "  " r; else print }' "$chg" "$sf" 2>/dev/null | LC_ALL=C sort > "$tmp" 2>/dev/null; then
        if cmp -s "$tmp" "$sf"; then rm -f "$tmp"
        elif ! mv "$tmp" "$sf" 2>/dev/null; then rm -f "$tmp"; log "  [local-patches] empreintes non rafraîchies ($sf) — écriture refusée"; fi
      else
        rm -f "$tmp" 2>/dev/null || true
        log "  [local-patches] empreintes non rafraîchies ($sf) — lecture impossible"
      fi
    done
  fi
  rm -f "$VF_LP_SNAP" "$after" "$chg"
  VF_LP_SNAP=""
  return 0
}

# ---------- Lecteur validant du manifeste (D-31-07, 31-05) ----------
# Le manifeste sur disque est une entrée NON FIABLE (éditable à la main, corruptible, CRLF-mangée
# par un outil Windows — 31-RESEARCH.md § Security Domain, V5 Input Validation). Ces deux fonctions
# sont le SEUL point d'entrée en lecture pour la convergence MANI-03 : un refus ici interdit toute
# suppression en aval — jamais une confiance ligne à ligne partielle.

# vf_manifest_valid <fichier> — parcourt le fichier ligne à ligne (while IFS= read -r, patron de
# cleanup_retired_modules) et applique les 5 contrôles de D-31-07, DANS CET ORDRE :
#   0. octet NUL n'importe où dans le fichier (balayage ENTIER, AVANT la boucle ligne à ligne —
#      voir motif ci-dessous)
#   1. ligne vide après strip du \r
#   2. octet de retour chariot résiduel, N'IMPORTE OÙ dans la ligne (pas seulement en fin — un
#      \r au MILIEU, ex. "rules/evil\rfile.md", passait à tort tant que le test était ancré en fin
#      de chaîne ; correction ciblée, 5e forme adjacente)
#   3. chemin absolu (la ligne strippée commence par une barre oblique)
#   4. segment ".." isolé (entre deux séparateurs, en tête ou en fin — jamais une sous-chaîne :
#      "..foo" et "foo.." ne sont PAS ce motif, seul un ".." qui est son PROPRE segment l'est ;
#      détecté en encadrant la ligne strippée de barres obliques et en cherchant "/../")
# Au premier échec : `log` le motif ET le numéro de ligne fautif (sauf le contrôle NUL, dont la
# nature — voir plus bas — interdit un numéro de ligne fiable), retourne 1 SANS continuer. Le
# refus est GLOBAL — une ligne fautive invalide tout le fichier, jamais un filtrage ligne à ligne :
# c'est exactement ce qu'une confiance partielle laisserait passer face à un CRLF injecté.
#
# Le contrôle du \r est un REJET, jamais un nettoyage silencieux : un manifeste CRLF-mangé signale
# que quelque chose d'autre l'a réécrit (leçon Windows, Phase 30) — le nettoyer en silence
# masquerait la cause au lieu de la signaler.
#
# Le contrôle NUL (correction ciblée, finding D) tourne AVANT la boucle et sur le FICHIER ENTIER,
# jamais dans la boucle : `read -r` TRONQUE silencieusement une ligne au premier octet NUL
# (comportement natif du builtin bash) — l'octet a DÉJÀ disparu de $line au moment où la boucle
# le verrait, et la ligne tronquée pointe vers un chemin DIFFÉRENT de celui écrit à l'origine (le
# voisin, jamais la cible visée). Mesuré : `lu=[rules/bin] len=9` pour une ligne
# "rules/bin\0ary.md", verdict VALIDE, et le VOISIN `rules/bin` (jamais désigné par le manifeste)
# supprimé de bout en bout. Détection par différence de taille avant/après `tr -d '\000'` — POSIX
# tr/wc, aucune dépendance externe (même contrainte que _vf_normalize_path, ADR-054).
vf_manifest_valid() {
  local file="$1"
  if [ "$(LC_ALL=C tr -d '\000' < "$file" | wc -c)" -ne "$(wc -c < "$file")" ]; then
    log "  manifeste imparsable : octet NUL détecté"
    return 1
  fi
  local line lineno=0 stripped
  while IFS= read -r line || [ -n "$line" ]; do
    lineno=$((lineno + 1))
    stripped="${line%$'\r'}"
    if [ -z "$stripped" ]; then
      log "  manifeste imparsable : ligne vide (ligne $lineno)"
      return 1
    fi
    case "$line" in
      *$'\r'*)
        log "  manifeste imparsable : octet de retour chariot résiduel (ligne $lineno)"
        return 1
        ;;
    esac
    case "$stripped" in
      /*)
        log "  manifeste imparsable : chemin absolu (ligne $lineno)"
        return 1
        ;;
    esac
    case "/$stripped/" in
      */../*)
        log "  manifeste imparsable : segment .. (ligne $lineno)"
        return 1
        ;;
    esac
  done < "$file"
  return 0
}

# vf_manifest_read <mod> — résout $(vf_manifest_path "$mod") et rend 3 codes de retour distincts :
#   0 = manifeste VALIDE : les lignes sont émises sur stdout de la fonction (comme `cat`).
#   1 = manifeste IMPARSABLE : vf_manifest_valid a déjà loggué le motif et le numéro de ligne
#       fautifs ci-dessus ; cette fonction ajoute une ligne d'ABSTENTION EXPLICITE. Rien sur
#       stdout — aucune suppression ne doit pouvoir s'appuyer sur ce fichier.
#   2 = manifeste ABSENT : repli gracieux, JAMAIS une erreur — un parc installé avant cette phase
#       n'a aucun manifeste et ne doit pas rougir le jour d'un update (D-31-07). Rien sur stdout ;
#       le manifeste sera écrit à l'occasion, l'update suivant converge.
# Le refus est GLOBAL, jamais ligne à ligne : délégué entièrement à vf_manifest_valid.
vf_manifest_read() {
  local mod="$1"
  local file
  file="$(vf_manifest_path "$mod")"
  if [ ! -f "$file" ]; then
    log "  manifeste absent pour $mod — aucune convergence à cet update, il sera écrit à l'occasion"
    return 2
  fi
  if ! vf_manifest_valid "$file"; then
    log "  manifeste de $mod inutilisable — AUCUNE suppression ne sera faite"
    return 1
  fi
  # Finding E (correction ciblée) : `cat` nu ici est une commande en position finale de fonction —
  # sous `set -euo pipefail`, une panne d'E/S réelle (permission retirée entre le test -f et cette
  # ligne) fait avorter TOUT le script appelant (D-31-13 : seule la DERNIÈRE commande d'une liste
  # déclenche errexit, et un appel nu EST sa propre liste). Le fichier a passé `vf_manifest_valid`
  # (donc syntaxiquement correct) mais reste illisible : même contrat que « imparsable » — bruyant,
  # abstention, jamais un crash du process entier.
  if ! cat "$file"; then
    log "  manifeste de $mod illisible (permission) — AUCUNE suppression ne sera faite"
    return 1
  fi
  return 0
}

# Réduction textuelle des segments "." / ".." / "//" — SANS realpath (ADR-054 l'interdit).
# Implémentation privée de vf_rel_to_target, pas un des 7 points d'API du socle manifeste.
_vf_normalize_path() {
  local path="$1"
  # B-1 (revue vague 1, D-31-12) : sous bash 3.2 (le /bin/bash de macOS, plancher réel du repo),
  # `parts=($path)` avec $path VIDE laisse `parts` UNBOUND (pas un tableau à 0 élément, cf.
  # reproduction en revue) — le `"${parts[@]}"` du for qui suit avorte tout le script appelant
  # sous `set -u` (message : `parts[@]: unbound variable`). Court-circuit AVANT le split : un
  # chemin vide normalise en chemin relatif vide, exactement ce que produirait la boucle si
  # `parts` était bien un tableau à 0 élément (n=0, boucle de reconstruction jamais exécutée,
  # result="", sortie finale = ligne vide) — même sémantique, zéro risque de crash.
  [ -n "$path" ] || { printf '\n'; return 0; }
  local abs=0
  case "$path" in
    /*) abs=1 ;;
  esac
  local seg result i n=0
  local -a out=()
  local IFS=/
  set -f
  local -a parts
  parts=($path)
  set +f
  unset IFS
  for seg in "${parts[@]}"; do
    case "$seg" in
      ""|".") continue ;;
      "..")
        if [ "$n" -gt 0 ]; then
          n=$((n - 1))
        fi
        ;;
      *)
        out[$n]="$seg"
        n=$((n + 1))
        ;;
    esac
  done
  result=""
  i=0
  while [ "$i" -lt "$n" ]; do
    result="$result/${out[$i]}"
    i=$((i + 1))
  done
  if [ "$abs" -eq 1 ]; then
    [ -n "$result" ] || result="/"
    printf '%s\n' "$result"
  else
    printf '%s\n' "${result#/}"
  fi
}

# Normalise <chemin_dest> et émet sa forme relative à TARGET_ROOT sur stdout ; rc=1 si le
# chemin ne résout PAS sous TARGET_ROOT (cas docs/<mod>/, 636-641, hors manifeste par D-31-03 —
# ce n'est pas une erreur, ce chemin sort du manifeste, pas de la pose).
vf_rel_to_target() {
  local dest="$1"
  local norm_dest norm_target
  norm_dest="$(_vf_normalize_path "$dest")"
  norm_target="$(_vf_normalize_path "$TARGET_ROOT")"
  case "$norm_dest" in
    "$norm_target"/*)
      printf '%s\n' "${norm_dest#$norm_target/}"
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

# vf_physical_parent_under_target <chemin> — résolution PHYSIQUE (D-31-15, arbitrage de Samuel),
# utilisée EXCLUSIVEMENT par le chemin de SUPPRESSION de vf_converge_apply. vf_rel_to_target
# ci-dessus normalise PUREMENT TEXTUELLEMENT — sans jamais consulter le disque — et laisse donc
# passer un ANCÊTRE symlinké : `.claude/rules` remplacé par un lien vers `/tmp/…` résout « sous
# TARGET_ROOT » textuellement (le texte du chemin ne bouge pas), alors que le fichier réel se
# trouve hors TARGET_ROOT. Cette fonction compare le PARENT résolu du chemin au TARGET_ROOT résolu :
# `cd -P`/`pwd -P` sont des builtins POSIX — ADR-054 interdit le BINAIRE `realpath` (portabilité :
# absent ou divergent selon les plateformes), PAS la résolution physique en soi, donc la contrainte
# est respectée dans sa lettre et son intention.
# Abstention (rc=1, jamais une suppression) si le parent n'est pas traversable (permission,
# disparu entre deux appels) — le doute ne supprime jamais (D-31-07) : une panne ici doit se lire
# comme « hors TARGET_ROOT », jamais comme « sous TARGET_ROOT par défaut ».
vf_physical_parent_under_target() {
  local full="$1"
  local parent_dir phys_parent phys_target
  parent_dir="$(dirname "$full")"
  phys_parent="$(cd -P "$parent_dir" 2>/dev/null && pwd -P)" || return 1
  phys_target="$(cd -P "$TARGET_ROOT" 2>/dev/null && pwd -P)" || return 1
  case "$phys_parent" in
    "$phys_target"|"$phys_target"/*) return 0 ;;
    *) return 1 ;;
  esac
}

# vf_removable <rel> — factorisation des conditions (c) à (g) de vf_converge_apply (D-31-07,
# D-31-15), UN SEUL jeu de garde-fous partagé par les DEUX verbes destructeurs du moteur : la
# convergence à l'update (vf_converge_apply, qui y ajoute ses conditions (a)/(b) propres — la
# comparaison ancien/nouveau manifeste, hors sujet ici) ET la désinstallation directe depuis un
# manifeste (uninstall_module, 31-07, D-31-09). <rel> est relatif à TARGET_ROOT (patron du
# manifeste, D-31-02) ; la résolution en chemin absolu se fait ICI, une seule fois.
#
# rc=0 = supprimable. rc=1 = refusé — VF_REMOVABLE_REASON porte le motif à journaliser SI le
# refus vient d'une condition de SÛRETÉ (d, e, g : lien/répertoire, hors TARGET_ROOT, ancêtre
# symlinké — des refus rares et anormaux). Laissé VIDE pour (c) (chemin déjà absent — cas
# ROUTINE, (d) le rattrape de toute façon, cf. preuve d'inatteignabilité historique) et (f)
# (exclusion D-31-03 — routine elle aussi : settings.json, memory/*, etc. y passent à CHAQUE
# module). Journaliser (c)/(f) inonderait le compte rendu d'un signal qui cesserait d'être lu
# (même motif que D-31-14) ; c'est exactement le correctif de transparence de ce lot pour (d)/(e)/
# (g), qui eux étaient MUETS alors qu'un refus y est le signe d'une attaque ou d'une anomalie.
VF_REMOVABLE_REASON=""
vf_removable() {
  local rel="$1"
  local full="$TARGET_ROOT/$rel"
  VF_REMOVABLE_REASON=""
  # (c) existe sur disque — redondant avec (d) (preuve d'inatteignabilité conservée en commentaire
  #     historique sur l'ancien site d'appel, cf. vf_converge_apply). Aucun motif journalisé : cas
  #     ordinaire, pas un refus de sûreté.
  [ -e "$full" ] || return 1
  # (d) fichier RÉGULIER — jamais un lien, jamais un répertoire (défense en profondeur du grain
  #     fichier D-31-02 : une ligne répertoire autoriserait une suppression de masse).
  if ! { [ -f "$full" ] && [ ! -L "$full" ]; }; then
    VF_REMOVABLE_REASON="pas un fichier régulier (lien ou répertoire)"
    return 1
  fi
  # (e) résout SOUS TARGET_ROOT après normalisation textuelle — pas de `..` échappatoire.
  if ! vf_rel_to_target "$full" >/dev/null 2>&1; then
    VF_REMOVABLE_REASON="hors TARGET_ROOT après normalisation"
    return 1
  fi
  # (f) hors liste close d'exclusions D-31-03 — un artefact partagé n'est jamais candidat. Aucun
  #     motif journalisé : routine (chaque module y rencontre settings.json/memory/* etc.).
  if vf_manifest_excluded "$rel"; then
    return 1
  fi
  # (g) résolution PHYSIQUE (D-31-15, arbitrage de Samuel) : (e) ci-dessus normalise
  #     TEXTUELLEMENT — un ANCÊTRE symlinké (ex. .claude/rules -> /tmp/…) résout « sous
  #     TARGET_ROOT » textuellement sans que le fichier réel le soit.
  if ! vf_physical_parent_under_target "$full"; then
    VF_REMOVABLE_REASON="résolution physique hors TARGET_ROOT (ancêtre symlinké)"
    return 1
  fi
  return 0
}

# Consigne <chemin_dest> dans l'accumulateur courant si (a) il résout sous TARGET_ROOT et
# (b) il n'est pas dans la liste close d'exclusions. Silencieux dans les deux autres cas —
# ce n'est jamais une erreur, seulement une exclusion volontaire du manifeste.
vf_record() {
  local dest="$1"
  local rel
  # Cycle non ouvert → no-op SILENCIEUX (révisé en 31-03, cf. SUMMARY) : depuis la migration des
  # ~35 sites, vf_place_file/vf_place_tree/vf_declare_write sont appelés depuis des fonctions
  # PARTAGÉES entre un contexte à cycle ouvert (install_module) et des contextes SANS cycle
  # (sync_module_governance côté update « version inchangée », uninstall_module côté
  # backup_module) — copy_engine_lib, copy_module_scripts, merge_module_hooks (backup settings)
  # et backup_module y sont légitimement appelées sans vf_manifest_reset. Avant cette migration,
  # ces chemins n'avaient JAMAIS touché le manifeste (cp brut) : un ERROR+return 1 ici ferait
  # avorter `update`/`uninstall` sous `set -e` — un changement de comportement observable que
  # D-31-01 interdit. `vf_manifest_reset`/`vf_record`/`vf_manifest_flush` restent sourcés
  # directement par T4b/T5b DANS un cycle ouvert : ce chemin n'est pas affecté.
  if [ -z "$VF_MANIFEST_TMP" ]; then
    VF_NOCYCLE_COUNT=$((VF_NOCYCLE_COUNT + 1))
    # #166 : en resync, les chemins posés sont collectés pour rafraîchir leurs empreintes.
    if [ -n "${VF_LP_PLACED:-}" ]; then printf '%s\n' "$dest" >> "$VF_LP_PLACED"; fi
    return 0
  fi
  rel="$(vf_rel_to_target "$dest")" || return 0
  vf_manifest_excluded "$rel" && return 0
  printf '%s\n' "$rel" >> "$VF_MANIFEST_TMP"
}

# Ouvre un accumulateur neuf pour <mod>. Appelé au début d'install_module.
vf_manifest_reset() {
  local mod="$1"
  VF_MANIFEST_MOD="$mod"
  VF_DEGRADED_COPIES_COUNT=0
  # #166 : ouvre la session de détection des patches locaux de CE module (état remis à zéro).
  vf_lp_begin "$mod"
  # 31-04 (D-31-06) : en dry-run, ne JAMAIS créer d'accumulateur ni de répertoire — seul
  # VF_MANIFEST_MOD est mémorisé, pour que vf_declare_write puisse afficher le suffixe
  # `(<module> <version>)` du verbe +. VF_MANIFEST_TMP reste vide : c'est ce qui garde
  # vf_record hors du chemin dry-run si jamais il était atteint (il ne l'est pas —
  # vf_declare_write court-circuite avant lui en dry-run).
  if vf_dry_run; then
    VF_MANIFEST_TMP=""
    return 0
  fi
  local manifest_dir
  manifest_dir="$(dirname "$(vf_manifest_path "$mod")")"
  mkdir -p "$manifest_dir"
  # W-1 (revue vague 1) : nommé HORS du motif `.vibeflow-manifest-*` (`.vibeflow-acc-…`, pas
  # `.vibeflow-manifest-….tmp.$$`) plutôt qu'un trap de nettoyage — un `cp`/étape qui échoue plus
  # loin dans install_module avorte le script (`set -euo pipefail`) AVANT vf_manifest_flush et
  # laisse ce fichier orphelin sur disque (atomicité de l'ancien manifeste préservée, lui). Un
  # trap aurait dû être pistée à travers install_module/update_module/sync_module_governance —
  # plusieurs points d'entrée, plusieurs oublis possibles. Sortir l'accumulateur du motif que
  # 31-05/31-07 vont découvrir par glob supprime la classe d'erreur à la racine, sans dépendre
  # d'un `trap` correctement posé à chaque appelant.
  # Mi4 (revue 31-03) : résidu d'une pose AVORTÉE (le PID d'un run précédent, jamais atteint par
  # vf_manifest_flush) nettoyé au cycle suivant du MÊME module — le nom `.vibeflow-acc-<mod>.<pid>`
  # est daté au PID, jamais réutilisé par la ré-install qui suit, donc jamais confondu avec
  # l'accumulateur créé juste après. Boucle avec garde d'existence (jamais un glob nu sous `set -e`
  # — non-satisfait romprait le script).
  local stale
  for stale in "$manifest_dir/.vibeflow-acc-${mod}."*; do
    [ -e "$stale" ] || continue
    rm -f "$stale"
  done
  VF_MANIFEST_TMP="$manifest_dir/.vibeflow-acc-${mod}.$$"
  : > "$VF_MANIFEST_TMP"
}

# Trie l'accumulateur (LC_ALL=C sort -u), l'écrit atomiquement (tmp + mv, patron
# mark_installed:115-124) vers $(vf_manifest_path "$VF_MANIFEST_MOD"), puis referme le cycle.
# Un accumulateur vide produit un manifeste vide (pas de manifeste ABSENT — réservé au parc
# pré-Phase-31, D-31-07).
vf_manifest_flush() {
  local target sorted_tmp
  # 31-04 (D-31-06) : en dry-run, le manifeste lui-même n'est jamais écrit. Il est annoncé
  # (verbe +, D-31-05) AVANT de vider VF_MANIFEST_MOD — vf_declare_write en a besoin pour le
  # suffixe module/version.
  if vf_dry_run; then
    target="$(vf_manifest_path "$VF_MANIFEST_MOD")"
    # #166 : le fichier d'empreintes est annoncé comme le manifeste (égalité plan/pose), sauf sans outil.
    case "$VF_LP_HASH" in ""|none) ;; *) vf_lp_ignore_rule; vf_declare_write + "$(vf_sha_path "$VF_MANIFEST_MOD")" ;; esac
    vf_declare_write + "$target"
    vf_lp_end
    VF_MANIFEST_TMP=""
    VF_MANIFEST_MOD=""
    return 0
  fi
  # W-2 (revue vague 1) : même garde explicite que vf_record — cycle non ouvert = message clair.
  [ -n "$VF_MANIFEST_MOD" ] && [ -n "$VF_MANIFEST_TMP" ] || { log "  ERROR: vf_manifest_flush appelé hors cycle vf_manifest_reset (accumulateur manifeste non ouvert)"; return 1; }
  target="$(vf_manifest_path "$VF_MANIFEST_MOD")"
  sorted_tmp="${VF_MANIFEST_TMP}.sorted"
  LC_ALL=C sort -u "$VF_MANIFEST_TMP" > "$sorted_tmp"
  # #166 : empreintes de pose écrites juste avant le manifeste, une empreinte par fichier posé.
  vf_lp_probe
  vf_sha_write "$VF_MANIFEST_MOD" "$sorted_tmp"
  mv "$sorted_tmp" "$target"
  rm -f "$VF_MANIFEST_TMP"
  vf_lp_end
  VF_MANIFEST_TMP=""
  VF_MANIFEST_MOD=""
}

# vf_declare_write <verbe> <chemin> [note] — LA couture unique (D-31-01). Verbe parmi + (créer)
# / ~ (modifier/merger) / - (supprimer).
#
# Mode PLAN (--dry-run, D-31-05) : émet sur STDOUT `[plan] <verbe> <chemin>`, et retourne 0 SANS
# consigner ni écrire quoi que ce soit — c'est la branche que TOUS les sites de pose traversent
# désormais en dry-run, via ce même point unique (D-31-01 par construction). Verbe + SANS note :
# suffixe `  (<module> <version>)` depuis le contexte courant (VF_MANIFEST_MOD, posé par
# vf_manifest_reset — y compris en dry-run — et module_version_available). Note fournie (quel
# que soit le verbe) : suffixe `  <note>` à la place. Ni l'un ni l'autre (verbes ~/- sans note) :
# la ligne nue. Chemin affiché = celui REÇU, préfixe TARGET_ROOT déjà inclus par l'appelant.
#
# Mode POSE RÉELLE (inchangé) : consigne <chemin> via vf_record quand le verbe est +. Les verbes
# ~ et - ne consignent rien (le manifeste ne trace que des créations, D-31-02).
vf_declare_write() {
  local verb="$1" path="$2" note="${3:-}"
  if vf_dry_run; then
    if [ "$verb" = "+" ] && [ -z "$note" ]; then
      printf '[plan] + %s  (%s %s)\n' "$path" "$VF_MANIFEST_MOD" "$(module_version_available "$VF_MANIFEST_MOD")"
    elif [ -n "$note" ]; then
      printf '[plan] %s %s  %s\n' "$verb" "$path" "$note"
    else
      printf '[plan] %s %s\n' "$verb" "$path"
    fi
    # Capture MIROIR de vf_record (31-05, D-31-07) : en dry-run, install_module ne flushe RIEN —
    # vf_converge_apply (appelé juste après, dans update_module) a besoin du manifeste que la pose
    # RÉELLE aurait produit pour le comparer à l'ancien. Même chemin de code que le verbe + réel
    # (D-31-01), jamais un second calcul séparé : relativisation + exclusion identiques à
    # vf_record, dans un contexte `if` (jamais un `&&` nu — vf_manifest_excluded rend 0 pour le
    # cas COURANT « exclu », qui romprait `set -e` en position finale d'un `&&`, D-31-13).
    if [ "$verb" = "+" ] && [ -n "$VF_CONVERGE_DRYSET" ]; then
      local dryrel
      if dryrel="$(vf_rel_to_target "$path")" && ! vf_manifest_excluded "$dryrel"; then
        printf '%s\n' "$dryrel" >> "$VF_CONVERGE_DRYSET"
      fi
    fi
    return 0
  fi
  case "$verb" in
    +) vf_record "$path" ;;
    ~|-) : ;;
  esac
}

# vf_note_degraded_copy <dest_file> — journalise sur stderr une copie cp -r dégradée : un
# fichier annoncé par l'énumération source de vf_place_tree mais ABSENT en destination après
# copie (D-31-11 point 4, option A du 2026-08-16 : un seul émetteur, au grain FICHIER, aucune
# déduplication par répertoire). Accumule dans VF_DEGRADED_COPIES_COUNT pour le compte rendu de
# fin de pose. Retourne TOUJOURS 0 — fonction d'observation, jamais de contrôle : si elle
# retournait non nul, `set -e` avorterait l'install sur l'événement précis qu'elle sert à ne PAS
# faire avorter. Un seul site d'appel dans tout le fichier : la boucle de vérification de
# présence de vf_place_tree, une fois par fichier manquant — jamais depuis le `cp` lui-même.
vf_note_degraded_copy() {
  local dest_file="$1"
  log "  copie dégradée : $dest_file"
  VF_DEGRADED_COPIES_COUNT=$((VF_DEGRADED_COPIES_COUNT + 1))
  return 0
}

# ---------- Réécriture du payload à la copie (TGT-03) ----------
# Principe repris de copyWithPathReplacement (gsd-core bin/install.js) — réécrire un motif de
# chemin au moment MÊME de la copie, jamais en post-traitement séparé du payload déjà écrit —
# implémenté ICI en bash pur, jamais un appel au code amont (surface interne gsd-core, doctrine
# Phase 37). Sans --target (VF_TARGET_OVERRIDE vide) : AUCUN appel n'a d'effet, coût nul, byte-
# identique à avant ce lot.
#
# Extensions considérées "texte" — jamais un binaire (aucun binaire connu dans un module
# VibeFlow à ce jour, mais la garde reste explicite plutôt qu'un pari implicite).
vf_target_rewrite_ext() {
  case "$1" in
    *.md|*.sh|*.json|*.mjs|*.js|*.txt|*.yml|*.yaml) return 0 ;;
    *) return 1 ;;
  esac
}

# vf_sed_escape_repl <texte> — échappe les caractères spéciaux d'un texte de REMPLACEMENT sed
# (`&` réinjecte tout le match, `\` a un sens d'échappement, `#` est le délimiteur choisi
# ci-dessous) : sans cet échappement, un TARGET_ROOT contenant l'un de ces caractères
# corromprait silencieusement le contenu réécrit (même famille de piège que le `&` de gsub awk,
# déjà rencontré sur ce dépôt).
vf_sed_escape_repl() {
  printf '%s' "$1" | sed -e 's/[&\#]/\\&/g'
}

# vf_rewrite_target_refs <dest_file> — réécrit, SEULEMENT sous --target, les occurrences
# littérales `.claude/` du payload mesurées au cadrage (198 fichiers / 1130 occurrences,
# périmètre hors _internal/) vers TARGET_ROOT réellement résolu. Trois formes RÉELLEMENT
# mesurées dans le payload (bare `.claude/`, `$HOME/.claude/`, `./.claude/`) + deux formes
# quotées observées ailleurs dans le fichier (settings.json / hooks), traitées de la plus
# spécifique à la plus générale DANS LE MÊME appel sed (chaque -e opère sur le résultat cumulé
# du précédent) : sans cet ordre, la règle bare détruirait le segment `.claude/` d'une forme
# préfixée avant que sa propre règle ne s'applique. Best-effort : un échec de sed laisse le
# fichier tel que `cp` l'a posé (jamais tronqué — écriture via temporaire + mv atomique).
vf_rewrite_target_refs() {
  local dest="$1"
  [ -n "$VF_TARGET_OVERRIDE" ] || return 0
  vf_target_rewrite_ext "$dest" || return 0
  [ -f "$dest" ] && [ ! -L "$dest" ] || return 0
  local repl tmp
  repl="$(vf_sed_escape_repl "${TARGET_ROOT%/}")"
  tmp="$dest.vftgt.$$"
  if sed \
      -e "s#\"\\\$HOME\"/\\.claude/#\"${repl}\"/#g" \
      -e "s#\\\$HOME/\\.claude/#${repl}/#g" \
      -e "s#\"\\\$CLAUDE_PROJECT_DIR\"/\\.claude/#\"${repl}\"/#g" \
      -e "s#\\\${CLAUDE_PROJECT_DIR}/\\.claude/#${repl}/#g" \
      -e "s#\\./\\.claude/#${repl}/#g" \
      -e "s#\\.claude/#${repl}/#g" \
      "$dest" > "$tmp" 2>/dev/null; then
    mv -f "$tmp" "$dest" 2>/dev/null || rm -f "$tmp" 2>/dev/null || true
  else
    rm -f "$tmp" 2>/dev/null || true
  fi
  return 0
}

# LE helper de pose fichier (D-31-01) : pose <src> vers <dest> (exécutable si [exec] fourni)
# ET consigne <dest> dans le même appel — le manifeste est un sous-produit, jamais une
# énumération séparée. Le rc de cp est capturé explicitement et propagé (échec de copie =
# échec de pose), y compris quand l'appelant place cet appel dans un contexte qui neutralise
# `set -e` (if/&&/||) — capturer et retourner le rc à la main est ce qui rend l'échec visible
# dans ce cas aussi.
vf_place_file() {
  local src="$1" dest="$2" mode="${3:-}"
  vf_lp_check "$src" "$dest"   # #166 : patch local détecté AVANT l'écrasement (ou annoncé en dry-run)
  if vf_dry_run; then
    vf_declare_write + "$dest"
    return 0
  fi
  local rc=0
  mkdir -p "$(dirname "$dest")"
  # Mi2 (revue 31-03) : stderr du `cp` brut supprimé — sur le chemin dégradé (B2-B4), l'appelant
  # trace déjà l'échec via son propre `log` préfixé `[vibeflow-update]` ; sans ce garde, le
  # message `cp: …` brut de la commande système apparaissait en double, sans préfixe. Le chemin
  # nominal (succès, comportement inchangé, preuve md5) ne produit aucun stderr, donc rien à
  # perdre côté observable.
  cp "$src" "$dest" 2>/dev/null || rc=$?
  if [ "$rc" -ne 0 ]; then
    # Finding C (correction ciblée) : une copie dégradée ici ne doit PAS faire disparaître un
    # fichier ENCORE POSSÉDÉ du NOUVEAU manifeste. Si `$dest` existait déjà sur disque (pose
    # antérieure — le `cp` en échec n'y a rien écrit, `cp` ne touche jamais la destination quand
    # il ne peut pas lire la source), son absence du nouveau manifeste serait interprétée par
    # MANI-03 comme « le module ne le fournit plus » et le ferait SUPPRIMER à la convergence
    # suivante — alors qu'il est toujours valide, toujours possédé, juste pas RE-copié cette
    # fois-ci. On consigne l'ANCIEN chemin (inchangé sur disque) pour que la convergence le voie
    # des deux côtés du diff et ne le touche jamais ; jamais un lien (défense en profondeur,
    # même grain que D-31-02).
    if [ -f "$dest" ] && [ ! -L "$dest" ]; then
      vf_note_degraded_copy "$dest"
      vf_declare_write + "$dest"
    fi
    return "$rc"
  fi
  if [ "$mode" = "exec" ]; then
    chmod +x "$dest"
  fi
  # TGT-03 : no-op sans --target (VF_TARGET_OVERRIDE vide) — voir vf_rewrite_target_refs.
  vf_rewrite_target_refs "$dest"
  vf_declare_write + "$dest"
}

# vf_place_tree <src_dir> <dest_dir> [exec] — pose d'un répertoire réel (cp -r) au grain fichier
# (D-31-02), réservée aux sites qui posent un <src_dir> complet via
# cp -r "$src_dir/"* "$dest_dir/". UNE SEULE énumération interne à DEUX usages (D-31-11) :
#   1. Annonce depuis la SOURCE, sémantique du glob (entrées de premier niveau commençant par
#      "." EXCLUES — exactement ce que "$src_dir"/* écarte déjà, comportement gelé D-31-11
#      point 2, PAS corrigé). C'est cette énumération que 31-04 branchera pour --dry-run.
#   2. Consignation par vérification de PRÉSENCE en DESTINATION après copie — jamais un `find`
#      aveugle sur la source, qui affirmerait au manifeste des fichiers jamais réellement écrits
#      (D-31-11 point 3).
# Le rc du `cp -r` est CAPTURÉ (`|| cp_rc=$?`, jamais `|| true` — W-1) : la fonction n'avorte pas
# sous `set -e` (contrat Phase 30 : copie best-effort, tolérance déjà en place avant ce lot) mais
# l'information survit pour les gardes ci-dessous. Chaque paire annoncée-mais-absente après copie
# est une copie DÉGRADÉE : journalisée via vf_note_degraded_copy (jamais consignée au manifeste),
# la pose n'échoue pas pour autant (D-31-11 point 4).
# Trou de silence rattrapé (D-31-11 point 4 §Complément, W-2) : si `cp_rc` a été affecté ET que la
# boucle de vérification n'a signalé AUCUN fichier manquant (énumération vide — $src_dir
# illisible, le cp échoue globalement sans qu'aucune paire ne pointe vers un fichier manquant),
# une ligne de compte rendu est émise malgré tout, au grain RÉPERTOIRE, SANS passer par
# vf_note_degraded_copy (qui reste réservée à son unique site d'appel, le grain fichier).
vf_place_tree() {
  local src_dir="${1%/}" dest_dir="${2%/}" mode="${3:-}"

  # Énumération SOURCE (D-31-11 points 1/2), en DEUX passes distinctes pour garder UNE SEULE
  # boucle de vérification ensuite — c'est ce qui rend le site d'appel à vf_note_degraded_copy
  # UNIQUE dans tout le fichier (D-31-11 point 4 option A) : une passe qui listait les fichiers
  # dans deux branches (entrée fichier / entrée répertoire) obligeait deux sites d'appel, exactement
  # le défaut payé cinq fois sur ce helper. Ici, la passe 1 aplatit tout en une seule liste de
  # fichiers ; la passe 2 (plus bas) est l'UNIQUE boucle de vérification/consignation.
  # 31-04 (D-31-11 point 1, R-1) : cette passe est calculée AVANT tout `cp`/`mkdir`, et c'est LA
  # MÊME en dry-run et à la pose réelle — un seul point d'énumération, jamais un second calcul
  # séparé sur la source, ce qui rend l'égalité plan/pose structurelle plutôt que coïncidente.
  local list_tmp entry name
  list_tmp="$(mktemp)"
  for entry in "$src_dir"/*; do
    [ -e "$entry" ] || continue
    name="$(basename "$entry")"
    case "$name" in
      .*) continue ;;  # dotfile de premier niveau : jamais annoncé ni posé (D-31-11 point 2, gelé)
    esac
    if [ -d "$entry" ]; then
      # B1 (revue 31-03, D-31-13) : ce `find` est la DERNIÈRE commande du corps de `if` — sous
      # `set -e`, son échec (sous-répertoire NICHÉ illisible en descendant) avorterait tout le
      # script et défierait depuis l'intérieur la garantie même de vf_place_tree (jamais avorter
      # sur copie dégradée, D-31-11 point 4). Tolérance restaurée EXPLICITEMENT : rc capturé,
      # jamais un `|| true` muet (contrat Phase 30, 0 = silence) — comptée dans le même compte
      # rendu de fin de pose que les autres copies dégradées (VF_DEGRADED_COPIES_COUNT). Les
      # fichiers que `find` a pu lire AVANT de heurter le sous-répertoire illisible restent dans
      # `$list_tmp` (la redirection `>>` s'applique quel que soit le code retour). En dry-run,
      # rien n'est en train d'être copié : ce message de copie dégradée serait un mensonge, donc
      # tu (vf_dry_run) le tait — seule l'énumération elle-même doit rester identique.
      find "$entry" -type f >> "$list_tmp" 2>/dev/null || {
        if ! vf_dry_run; then
          log "  copie dégradée : $entry (sous-répertoire illisible, énumération find en échec)"
          VF_DEGRADED_COPIES_COUNT=$((VF_DEGRADED_COPIES_COUNT + 1))
        fi
      }
    else
      printf '%s\n' "$entry" >> "$list_tmp"
    fi
  done

  # 31-04 (D-31-11 point 1) : en dry-run, le plan s'arrête ICI — annonce directe depuis
  # l'énumération SOURCE ci-dessus, SANS mkdir/cp ni vérification de présence en destination
  # (elle n'existe pas encore sur un lab vierge). C'est la RÉUTILISATION de la même énumération,
  # jamais un second `find` séparé, qui rend l'égalité de MANI-02 vraie par construction.
  if vf_dry_run; then
    local f rel dest_file
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      rel="${f#"$src_dir"/}"
      dest_file="$dest_dir/$rel"
      vf_lp_check "$f" "$dest_file"   # #166 : [plan] ! avant la ligne [plan] + du fichier
      vf_declare_write + "$dest_file"
    done < "$list_tmp"
    rm -f "$list_tmp"
    return 0
  fi

  # #166 : détection au grain fichier AVANT le cp -r qui écrase (même énumération source).
  if [ -n "$VF_LP_MOD" ]; then
    local lpf
    while IFS= read -r lpf; do
      [ -n "$lpf" ] || continue
      vf_lp_check "$lpf" "$dest_dir/${lpf#"$src_dir"/}"
    done < "$list_tmp"
  fi

  mkdir -p "$dest_dir"
  local cp_rc=""
  cp -r "$src_dir"/* "$dest_dir"/ 2>/dev/null || cp_rc=$?

  # Passe 2 — L'UNIQUE boucle de vérification de présence : pour chaque fichier de l'énumération
  # SOURCE, teste sa présence en DESTINATION après copie (D-31-11 point 3). Présent → consigné
  # (vf_declare_write) ; absent → copie dégradée, journalisée au SEUL site d'appel de
  # vf_note_degraded_copy dans tout le fichier.
  local f rel dest_file missing_count=0
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    rel="${f#"$src_dir"/}"
    dest_file="$dest_dir/$rel"
    if [ -f "$dest_file" ]; then
      [ "$mode" = "exec" ] && chmod +x "$dest_file"
      # TGT-03 : no-op sans --target (VF_TARGET_OVERRIDE vide) — voir vf_rewrite_target_refs.
      vf_rewrite_target_refs "$dest_file"
      vf_declare_write + "$dest_file"
    else
      vf_note_degraded_copy "$dest_file"
      missing_count=$((missing_count + 1))
    fi
  done < "$list_tmp"
  rm -f "$list_tmp"

  # Trou de silence rattrapé (D-31-11 point 4 §Complément, W-2) : $src_dir illisible → l'énumération
  # ci-dessus rend zéro paire, la boucle n'itère jamais, missing_count reste à 0 — SANS ce garde,
  # rien ne serait dit. Émis au grain RÉPERTOIRE, SANS passer par vf_note_degraded_copy (qui reste
  # réservée à son unique site d'appel ci-dessus, le grain fichier).
  # M2 (revue 31-03) : `cp_rc` seul est un FAUX POSITIF sur un `$src_dir` légitimement VIDE mais
  # lisible — le glob `"$src_dir"/*` ne s'expand sur rien, `cp` échoue (« no such file »),
  # `cp_rc` est affecté ET `missing_count` reste à 0, exactement le même couple de symptômes
  # qu'un `$src_dir` illisible. Le troisième garde (`[ ! -r "$src_dir" ]`) distingue les deux :
  # un répertoire vide reste LISIBLE (`-r` vrai), seul un répertoire réellement illisible
  # (permission refusée, ou disparu) fait échouer ce test. Un dossier vide lisible ne crie plus.
  if [ -n "$cp_rc" ] && [ "$missing_count" -eq 0 ] && [ ! -r "$src_dir" ]; then
    log "  copie dégradée : $src_dir (source illisible ou cp en échec, aucun fichier énuméré)"
    VF_DEGRADED_COPIES_COUNT=$((VF_DEGRADED_COPIES_COUNT + 1))
  fi
  return 0
}

# ---------- Résolveur de fermeture transitive (intégration Phase 2) ----------
# Localise resolve-deps.sh : d'abord dans le cache (prod, bundlé par Phase 5/PLUG-02),
# sinon à côté de l'engine (dev/source). Renvoie le chemin du résolveur, ou vide si absent.
find_resolver() {
  local candidate
  candidate="$CACHE_DIR/_internal/resolve-deps.sh"
  if [ -f "$candidate" ]; then echo "$candidate"; return 0; fi
  candidate="$(dirname "$0")/resolve-deps.sh"
  if [ -f "$candidate" ]; then echo "$candidate"; return 0; fi
  echo ""
}

# resolve_closure <mod...> : émet sur stdout la fermeture transitive (1 module/ligne).
# Si le résolveur est ABSENT, fallback best-effort = renvoie les args bruts, MAIS loue
# un AVERTISSEMENT BRUYANT (warning visible) — closure incomplète = install possiblement cassée.
resolve_closure() {
  local resolver
  resolver="$(find_resolver)"
  if [ -z "$resolver" ]; then
    # Fallback résolveur-absent : warning BRUYANT (sur stderr, sans exit) — T-03-08.
    echo "[vibeflow-update] ERROR: ATTENTION : résolveur introuvable — fermeture transitive NON calculée. Les dépendances de $* ne seront PAS installées ; l'install peut être incomplète/cassée. (Phase 5/PLUG-02 doit bundler resolve-deps.sh dans le cache.)" >&2
    printf '%s\n' "$@"
    return 0
  fi
  # VF_MODULES_ROOT pointe sur le CACHE (les module.json y vivent), pas sur le repo.
  VF_MODULES_ROOT="$CACHE_DIR" bash "$resolver" "$@"
}

# ---------- Gitignore local (SCOPE-04) ----------
# Ajoute les chemins installés du module au ./.gitignore (cwd projet) UNIQUEMENT en scope local.
# Idempotent : pas de doublon (grep -qxF avant ajout). Crée .gitignore s'il manque.
gitignore_add_one() {
  local path="$1"
  if vf_dry_run; then
    vf_declare_write "~" "./.gitignore" "$path"
    return 0
  fi
  # Création paresseuse du .gitignore au premier ajout.
  [ -f .gitignore ] || : > .gitignore
  if ! grep -qxF "$path" .gitignore; then
    echo "$path" >> .gitignore
    log "  gitignore += $path"
  fi
}

# ---------- Poste de l'humain (Phase 58, P58-D-01, P58-D-09, P58-D-13, P58-D-16) ----------
# role_gitignore_rule — la règle d'ignorance du fichier de poste, par une fonction SÉPARÉE de
# gitignore_add_paths() (qui reste octet pour octet celle de la base, P58-D-13). Chemin relatif au cwd
# du lab, comme les autres lignes. Posée AVANT le fichier (T-58-20).
#
# Ce que gitignore_add_one ne fait pas, et que cette fonction fait (revue S4, audit L-1, T-58-20) :
#  - refuser un .gitignore qui est un lien symbolique ou qui n'est pas un fichier régulier (un dossier),
#    par une erreur bruyante : l'appelant n'a encore rien posé, le fichier de poste vient APRÈS ;
#  - terminer la dernière ligne si elle n'a pas de fin de ligne, avant d'ajouter la règle (sinon `.env`
#    devient `.env.claude/vibeflow-role` : la règle n'existe plus et une ligne légitime est corrompue) ;
#  - reconnaître la règle d'un .gitignore en CRLF (`\r` final) au lieu de la dupliquer, et écrire la
#    règle dans la même fin de ligne.
role_gitignore_rule() {
  local rule=".claude/vibeflow-role" f="./.gitignore" eol=""
  if vf_dry_run; then
    gitignore_add_one "$rule"
    return 0
  fi
  if [ -L "$f" ]; then
    err "poste : ./.gitignore est un lien symbolique — règle d'ignorance non écrite, rien n'a été posé"
  fi
  if [ -e "$f" ] && [ ! -f "$f" ]; then
    err "poste : ./.gitignore n'est pas un fichier régulier — règle d'ignorance non écrite, rien n'a été posé"
  fi
  if [ -f "$f" ]; then
    # Sans tube : `grep -q` sort au premier match et un `tr` en amont meurt de SIGPIPE au-delà de ~16 Kio
    # — sous pipefail la condition devenait fausse et la règle était ré-ajoutée à chaque install.
    local cr; cr="$(printf '\r')"
    if grep -qxF -e "$rule" -e "$rule$cr" "$f"; then return 0; fi
    if LC_ALL=C grep -q "$cr" "$f"; then eol="$cr"; fi
    if [ -s "$f" ] && [ "$(tail -c 1 "$f" | wc -l | tr -d ' ')" -eq 0 ]; then
      printf '%s\n' "$eol" >> "$f" || err "poste : écriture de ./.gitignore échouée"
    fi
  fi
  printf '%s%s\n' "$rule" "$eol" >> "$f" || err "poste : écriture de ./.gitignore échouée"
  log "  gitignore += $rule"
}

# role_write_file <poste> — pose le fichier de poste : une ligne + LF, écriture tmp puis mv -f
# (patron write_target_marker, T-58-23). En --dry-run : la ligne de plan avec sa note (aucun module
# n'est ouvert, la note est obligatoire).
role_write_file() {
  local poste="$1" dest="$TARGET_ROOT/vibeflow-role" tmp dir
  if vf_dry_run; then
    vf_declare_write + "$dest" "(poste du lab : $poste, fichier local non versionné)"
    return 0
  fi
  dir="$(dirname "$dest")"
  mkdir -p "$dir" 2>/dev/null || err "poste : impossible de créer $dir"
  # Destination répertoire : `mv -f` y déplacerait le temporaire au lieu de le remplacer (audit L-2).
  [ ! -d "$dest" ] || err "poste : $dest est un répertoire — écriture refusée"
  # Temporaire créé par mktemp dans le dossier de destination (nom imprévisible, O_EXCL), jamais un
  # nom prévisible `$dest.tmp.$$` qu'un lien posé d'avance ferait suivre (audit L-2).
  tmp="$(mktemp "$dir/.vibeflow-role.XXXXXX" 2>/dev/null)" || err "poste : fichier temporaire non créable dans $dir"
  if printf '%s\n' "$poste" > "$tmp" 2>/dev/null && chmod 644 "$tmp" 2>/dev/null && mv -f "$tmp" "$dest" 2>/dev/null; then
    vf_declare_write + "$dest"
    log "  [poste] $poste posé dans $dest"
    return 0
  fi
  rm -f "$tmp" 2>/dev/null || true
  err "poste : écriture de $dest échouée"
}

# find_role_gate — la porte du cache du plugin, et elle seule. Vide si absente. Aucun repli sur
# $TARGET_ROOT/scripts : ce serait exécuter du code du dépôt jugé (audit M-2) ; l'échec est fermé.
find_role_gate() {
  local c="$CACHE_DIR/conductor/scripts/check-role-consistency.sh"
  [ -f "$c" ] && { echo "$c"; return 0; }
  echo ""
}

# find_divergence_hook — le script du filet de divergence, depuis le cache du plugin, et lui seul. Vide
# si absent. Aucun repli sur $TARGET_ROOT ni sur le dossier de l'engine : le hook posé dans le clone
# n'exécute jamais du code de l'arbre du lab (audit M-2, P61-D-03).
find_divergence_hook() {
  local c="$CACHE_DIR/conductor/scripts/vf-divergence-hook.sh"
  [ -f "$c" ] && { echo "$c"; return 0; }
  echo ""
}

# divergence_off — vrai si la sortie explicite est demandée (VF_DIVERGENCE_HOOK=off, P61-D-06). La valeur a
# déjà été validée (ou ignorée) à l'entrée : seule la valeur exacte `off` désarme, tout le reste vaut `on`.
divergence_off() { [ "$VF_DIVERGENCE_HOOK" = "off" ]; }

# divergence_hook_present — vrai si un hook NÔTRE (marqueur en ligne 2) est posé dans le clone courant. Ne sert
# qu'à décider s'il vaut la peine de dire « script absent du cache » quand le retrait ou le rafraîchissement
# ne peut pas se faire : un lab jamais armé ne reçoit aucune ligne (poste solo inchangé).
divergence_hook_present() {
  local d n f
  d="$(git rev-parse --git-path hooks 2>/dev/null)" || return 1
  [ -n "$d" ] || return 1
  for n in post-merge post-rewrite post-commit; do
    f="$d/$n"
    [ -f "$f" ] && [ ! -L "$f" ] || continue
    if awk 'NR == 2 && index($0, "# vibeflow:vf-divergence-hook") == 1 { f = 1 } END { exit !f }' "$f" 2>/dev/null; then
      return 0
    fi
  done
  return 1
}

# divergence_hook_plan <~|-> <ours-seulement 0|1> — déclare au plan (--dry-run) chaque cible du script
# (arm --check) ; avec ours-seulement=1 (rafraîchissement, retrait), seulement les hooks déjà nôtres (status).
# N'écrit rien.
divergence_hook_plan() {
  local verb="$1" only="$2" hk out st line tgt name note nl
  nl="$(printf '\nx')"; nl="${nl%x}"
  hk="$(find_divergence_hook)"
  [ -n "$hk" ] || return 0
  out="$(bash "$hk" arm --check --path "$(pwd -P)" 2>/dev/null </dev/null)" || true
  st=""
  if [ "$only" = "1" ]; then st="$(bash "$hk" status --path "$(pwd -P)" 2>/dev/null </dev/null)" || true; fi
  if [ "$verb" = "-" ]; then
    note="(filet de divergence : hook VibeFlow retiré)"
  else
    note="(filet de divergence : hook git du clone, hors de l'arbre versionné)"
  fi
  while IFS= read -r line; do
    case "$line" in
      "CIBLE "*)
        tgt="${line#CIBLE }"
        name="${tgt##*/}"
        if [ "$only" = "1" ]; then
          case "$nl$st$nl" in
            *"${nl}HOOK $name ARME${nl}"*|*"${nl}HOOK $name NON-EXECUTABLE${nl}"*) : ;;
            *) continue ;;
          esac
        fi
        vf_declare_write "$verb" "$tgt" "$note"
        ;;
    esac
  done <<EOF_DIVERGENCE_PLAN
$out
EOF_DIVERGENCE_PLAN
}

# divergence_hook_disarm — retire les hooks NÔTRES du clone courant (verbe disarm du script du cache), jamais un
# hook tiers (P61-D-02). Le journal survit. Codes relayés sur stderr, JAMAIS un échec du verbe hôte (P61-PL-03).
# Dry-run : déclare `[plan] -` par hook nôtre, n'écrit rien.
divergence_hook_disarm() {
  local hk rc=0 out removed=0
  hk="$(find_divergence_hook)"
  if [ -z "$hk" ]; then
    if divergence_hook_present; then
      log "[divergence] NON VERIFIABLE : vf-divergence-hook.sh absent du cache du plugin — hook VibeFlow laissé en place, à retirer à la main"
    fi
    return 0
  fi
  if vf_dry_run; then
    divergence_hook_plan "-" 1
    return 0
  fi
  out="$(bash "$hk" disarm --path "$(pwd -P)" 2>&1 >/dev/null </dev/null)" || rc=$?
  case "$out" in *"desarme : "*) removed=1 ;; esac
  case "$rc" in
    0) if [ "$removed" = "1" ]; then log "[divergence] filet retiré"; fi ;;
    1)
      if [ -n "$out" ]; then printf '%s\n' "$out" >&2; fi
      log "[divergence] retrait INCOMPLET (code 1) — ligne tierce à retirer à la main (voir ci-dessus)" ;;
    2) log "[divergence] retrait NON VERIFIABLE (code 2) — le hook VibeFlow est peut-être encore posé" ;;
    3) : ;;
    *) log "[divergence] code inattendu ($rc) de vf-divergence-hook.sh disarm — retrait non vérifié" ;;
  esac
  return 0
}

# divergence_hook_apply <poste> — pose ou retire le filet selon le poste (P61-H-01, P61-PL-08). product et dev
# ARMENT (sauf sous VF_DIVERGENCE_HOOK=off : retrait) ; solo RETIRE ; sans poste, rien. Le script du cache fait
# le travail ; ses codes sont relayés sur stderr et JAMAIS un échec de l'installation (P61-PL-03). Dry-run :
# arm --check déclare chaque cible par vf_declare_write, rien n'est écrit.
divergence_hook_apply() {
  local poste="${1:-}" hk rc=0
  case "$poste" in
    product|dev) : ;;
    solo) divergence_hook_disarm; return 0 ;;
    *) return 0 ;;
  esac
  if divergence_off; then divergence_hook_disarm; return 0; fi
  hk="$(find_divergence_hook)"
  if [ -z "$hk" ]; then
    log "[divergence] NON VERIFIABLE : vf-divergence-hook.sh absent du cache du plugin — filet non armé"
    return 0
  fi
  if vf_dry_run; then
    divergence_hook_plan "~" 0
    return 0
  fi
  bash "$hk" arm --path "$(pwd -P)" </dev/null >&2 || rc=$?
  case "$rc" in
    0) log "[divergence] filet armé" ;;
    1) log "[divergence] ARMEMENT REFUSE (code 1) — voir ci-dessus ; l'installation continue" ;;
    2) log "[divergence] armement NON VERIFIABLE (code 2) — filet non armé ; l'installation continue" ;;
    3) log "[divergence] pas de dépôt git : filet non armé" ;;
    *) log "[divergence] code inattendu ($rc) de vf-divergence-hook.sh arm — filet non armé ; l'installation continue" ;;
  esac
  return 0
}

# divergence_hook_scope_ok — le filet ne vit qu'en scope project ou local, jamais en scope user ni sous --target.
divergence_hook_scope_ok() { [ "$VF_SCOPE" != "user" ] && [ -z "$VF_TARGET_OVERRIDE" ]; }

# divergence_hook_disarm_scoped — fin de `uninstall --all` : retire le filet du clone (scope project/local).
divergence_hook_disarm_scoped() {
  divergence_hook_scope_ok || return 0
  divergence_hook_disarm
}

# divergence_hook_refresh_scoped — fin de `update --all` : réécrit un hook NÔTRE déjà posé avec le chemin du
# cache courant (le cache est versionné : sans cela le hook resterait sur une version purgée, P61-PL-08). N'ARME
# JAMAIS un clone qui ne l'était pas. Sous VF_DIVERGENCE_HOOK=off : retrait.
divergence_hook_refresh_scoped() {
  local hk rc=0 out refreshed=0
  divergence_hook_scope_ok || return 0
  if divergence_off; then divergence_hook_disarm; return 0; fi
  hk="$(find_divergence_hook)"
  if [ -z "$hk" ]; then
    if divergence_hook_present; then
      log "[divergence] NON VERIFIABLE : vf-divergence-hook.sh absent du cache du plugin — chemin du filet non rafraîchi"
    fi
    return 0
  fi
  if vf_dry_run; then
    divergence_hook_plan "~" 1
    return 0
  fi
  out="$(bash "$hk" arm --refresh --path "$(pwd -P)" 2>&1 >/dev/null </dev/null)" || rc=$?
  case "$out" in *"rafraichi : "*) refreshed=1 ;; esac
  case "$rc" in
    0) if [ "$refreshed" = "1" ]; then log "[divergence] chemin du filet rafraîchi"; fi ;;
    1)
      if [ -n "$out" ]; then printf '%s\n' "$out" >&2; fi
      log "[divergence] rafraîchissement REFUSE (code 1) — voir ci-dessus ; la mise à jour continue" ;;
    2) log "[divergence] rafraîchissement NON VERIFIABLE (code 2) — chemin du filet inchangé ; la mise à jour continue" ;;
    3) : ;;
    *) log "[divergence] code inattendu ($rc) de vf-divergence-hook.sh arm --refresh — chemin du filet inchangé" ;;
  esac
  return 0
}

# find_module_roles — cascade comme find_resolver : cache (prod), puis à côté de l'engine (source). Vide si absent.
find_module_roles() {
  local candidate
  candidate="$CACHE_DIR/_internal/module-roles.sh"
  if [ -f "$candidate" ]; then echo "$candidate"; return 0; fi
  candidate="$(dirname "$0")/module-roles.sh"
  if [ -f "$candidate" ]; then echo "$candidate"; return 0; fi
  echo ""
}

# role_visible <module> — vrai si le module est dans la vue du poste VF_ROLE. Sans poste ou en solo : vrai,
# aucun appel. Sinon le prédicat unique (module-roles.sh visible, P58-D-03) décide ; un code non nul
# (roles invalide, module inconnu) est une ERREUR, jamais « visible » (T-58-37).
role_visible() {
  local mod="$1" mr out
  case "${VF_ROLE:-}" in ""|solo) return 0 ;; esac
  mr="$(find_module_roles)"
  [ -n "$mr" ] || err "poste : module-roles.sh introuvable — un poste ne filtre jamais sans son prédicat"
  out="$(VF_MODULES_ROOT="$CACHE_DIR" bash "$mr" visible "$mod" "$VF_ROLE" 2>/dev/null)" \
    || err "poste : la vue du module $mod est illisible (clé roles invalide ?) — jamais traitée comme visible"
  case "$out" in
    yes) return 0 ;;
    no) return 1 ;;
    *) err "poste : réponse inattendue du prédicat de vue pour $mod" ;;
  esac
}

# role_notice — avis du verbe role (P58-D-07) : sur stdout, les modules du registre hors du poste VF_ROLE.
# Lecture seule : ni désinstallation, ni écriture du registre.
role_notice() {
  local mod _ver n=0 hors=""
  printf 'Poste : %s — un poste est une vue, pas un droit.\n' "$VF_ROLE"
  if [ -f "$INSTALLED_REGISTRY" ]; then
    while IFS='=' read -r mod _ver || [ -n "$mod" ]; do
      [ -n "$mod" ] || continue
      if [ ! -f "$CACHE_DIR/$mod/module.json" ]; then
        log "avis : $mod absent du cache, non jugé"
        continue
      fi
      if ! role_visible "$mod"; then n=$((n+1)); hors="$hors  - $mod
"; fi
    done < "$INSTALLED_REGISTRY"
  fi
  if [ "$n" -eq 0 ]; then
    printf 'Avis : aucun module installé hors du poste %s.\n' "$VF_ROLE"
  else
    printf 'Avis : %s module(s) installé(s) hors du poste %s, conservé(s) — aucune désinstallation (ADR-031) :\n' "$n" "$VF_ROLE"
    printf '%s' "$hors"
  fi
}

# role_apply [--changement] — pose le poste VF_ROLE. Ordre, et AVANT toute écriture (P58-PL-07) :
# scope user, --target, solo sans fichier, refus à la pose (P58-D-09), puis règle d'ignorance,
# fichier, drapeau. --changement : réécriture inconditionnelle, même `solo` sans fichier (verbe
# `role`, plan 58-08). Ne touche jamais .planning/config.json (P58-D-02).
role_apply() {
  local changement=0 poste="$VF_ROLE" gate rc=0
  if [ "${1:-}" = "--changement" ]; then changement=1; fi
  [ -n "$poste" ] || return 0
  if [ "$VF_SCOPE" = "user" ]; then
    [ "$poste" = "solo" ] && return 0
    err "en scope user le poste vaut solo (P58-D-04) — poser le poste en scope project ou local"
  fi
  if [ -n "$VF_TARGET_OVERRIDE" ]; then
    log "  [poste] $poste : fichier de poste non posé sous --target"
    return 0
  fi
  if [ "$poste" = "solo" ] && [ "$changement" = "0" ] && [ ! -f "./.claude/vibeflow-role" ]; then
    return 0
  fi
  gate="$(find_role_gate)"
  [ -n "$gate" ] || err "poste : check-role-consistency.sh absent du cache du plugin (conductor) — un poste explicite ne se pose jamais sans son contrôle, et le code du dépôt n'est jamais exécuté à sa place"
  bash "$gate" --role "$poste" --path "$(pwd -P)" >/dev/null 2>&1 || rc=$?
  case "$rc" in
    0|3) : ;;
    1) err "poste hors de la liste vf_roles du projet (.planning/config.json) — rien n'a été posé ; un poste est une vue, pas un droit" ;;
    *) err "liste des postes du projet illisible — rien n'a été posé" ;;
  esac
  role_gitignore_rule
  role_write_file "$poste"
  VF_ROLE_WILL_EXIST="1"
  divergence_hook_apply "$poste"
}

# vf_gitignore_target_prefix — préfixe RELATIF AU CWD à écrire dans ./.gitignore (TGT-02).
# Sans --target : legacy inchangé, TARGET_ROOT vaut déjà "./.claude" en scope local, le préfixe
# reste le littéral ".claude". Sous --target : TARGET_ROOT est un chemin ABSOLU résolu (résolution
# physique en amont) — un .gitignore ne peut exprimer qu'un chemin sous le cwd du repo ; rc=1 si
# TARGET_ROOT sort de cet arbre (cible hors-repo), l'appelant journalise et n'écrit RIEN plutôt
# qu'une entrée invalide.
vf_gitignore_target_prefix() {
  if [ -z "$VF_TARGET_OVERRIDE" ]; then
    printf '%s' ".claude"
    return 0
  fi
  local cwd_phys
  cwd_phys="$(pwd -P)" || return 1
  case "$TARGET_ROOT" in
    "$cwd_phys"/*) printf '%s' "${TARGET_ROOT#"$cwd_phys"/}"; return 0 ;;
    "$cwd_phys")   printf '%s' "."; return 0 ;;
    *)             return 1 ;;
  esac
}

gitignore_add_paths() {
  local mod="$1"
  # Scope local seulement : user/project ne touchent JAMAIS au .gitignore.
  [ "$VF_SCOPE" = "local" ] || return 0

  local gi_prefix gi_journal
  if ! gi_prefix="$(vf_gitignore_target_prefix)"; then
    log "  gitignore : --target ($TARGET_ROOT) sort de l'arbre du repo — .gitignore non modifié (ne peut pas couvrir une cible hors-arbre)"
    return 0
  fi

  local module_dir="$CACHE_DIR/$mod"

  # Skill racine.
  [ -f "$module_dir/SKILL.md" ] && gitignore_add_one "${gi_prefix}/skills/$mod/"
  # Skills imbriqués.
  if [ -d "$module_dir/skills" ]; then
    for skill_dir in "$module_dir/skills/"*/; do
      [ -d "$skill_dir" ] || continue
      gitignore_add_one "${gi_prefix}/skills/$(basename "$skill_dir")/"
    done
  fi
  # Agent module (D7) : AGENT.md + dossier references.
  if [ -f "$module_dir/AGENT.md" ]; then
    gitignore_add_one "${gi_prefix}/agents/${mod}.md"
    gitignore_add_one "${gi_prefix}/commands/${mod}.md"
    [ -d "$module_dir/references" ] && gitignore_add_one "${gi_prefix}/agents/${mod}-references/"
  fi
  # Multi-agents module : agents/<name>.md.
  if [ -d "$module_dir/agents" ]; then
    for f in "$module_dir/agents/"*.md; do
      [ -f "$f" ] && gitignore_add_one "${gi_prefix}/agents/$(basename "$f")"
    done
    [ -d "$module_dir/references" ] && [ ! -f "$module_dir/SKILL.md" ] && gitignore_add_one "${gi_prefix}/agents/${mod}-references/"
  fi
  # Rules réellement posées.
  if [ -d "$module_dir/rules" ]; then
    for f in "$module_dir/rules/"*.md; do
      [ -f "$f" ] && gitignore_add_one "${gi_prefix}/rules/$(basename "$f")"
    done
  fi
  # Scripts réellement posés (shell + Node).
  if [ -d "$module_dir/scripts" ]; then
    for f in "$module_dir/scripts/"*.sh "$module_dir/scripts/"*.mjs "$module_dir/scripts/"*.js; do
      [ -f "$f" ] && gitignore_add_one "${gi_prefix}/scripts/$(basename "$f")"
    done
  fi
  # Registres mémoire (SCOPE-04) : si le module fournit un seeder de registres, les fichiers qu'il
  # crée — à l'install ET à chaque SessionStart — doivent suivre la promesse du scope local
  # (« rien ne sera committé »). Sans cette ligne, l'engine gitignorait ses propres artefacts mais
  # laissait les 5 registres semés apparaître en untracked dans le git status du projet. Le
  # sélecteur est le seeder lui-même (data-driven, pas de nom de module en dur).
  [ -f "$module_dir/scripts/seed-registres.sh" ] && gitignore_add_one "${gi_prefix}/memory/"
  # Config template posé à côté d'un SKILL.md racine.
  [ -d "$module_dir/config" ] && [ -f "$module_dir/SKILL.md" ] && gitignore_add_one "${gi_prefix}/skills/$mod/config/"
  # settings.json + settings.local.json (SCOPE-04, Phase 30 tâche 4, corrigé en revue) : en scope
  # LOCAL, `merge_module_hooks()` écrit dans $TARGET_ROOT/settings.json ET, depuis le routage
  # --settings-local (tâche 4), dans $TARGET_ROOT/settings.local.json pour toute entrée portant le
  # chemin absolu machine {{VF_BASH}}. La même promesse « rien ne sera committé » que le reste de
  # cette fonction s'applique aux DEUX fichiers : le premier vérifié initialement par lecture du
  # code (pas par convention supposée), le second ajouté après que la revue a testé — et invalidé —
  # l'hypothèse qu'une convention hors-dépôt (gitignore global du mainteneur) suffisait à couvrir un
  # lab cible frais. Sélecteur data-driven identique aux deux lignes (même style que
  # seed-registres.sh ci-dessus) : seul un module qui PORTE un fragment hooks/hooks.json (donc qui
  # écrit réellement dans ces fichiers à cette install) déclenche l'ajout.
  [ -f "$module_dir/hooks/hooks.json" ] && gitignore_add_one "${gi_prefix}/settings.json"
  [ -f "$module_dir/hooks/hooks.json" ] && gitignore_add_one "${gi_prefix}/settings.local.json"
  # Journal de D1 du moteur de planning (46-12, P5 ; arbitrage Willy, AskUserQuestion session principale,
  # 2026-10-06, « L'ignorer ») : `.planning/surveillance.log` est écrit à l'exécution par le hook central
  # (une ligne par écriture surveillée) et ne doit jamais être committé. Il vit à la racine du lab (le cwd
  # de l'installation, comme ./.gitignore), pas sous la cible. Sélecteur data-driven : seul un module qui PORTE
  # le hook central (scripts/planning-hook.sh) déclenche l'ajout. Sous `--target <lab>/.claude` le lab n'est plus
  # le cwd : la ligne est préfixée par le chemin du lab relatif au cwd (`${gi_prefix%/.claude}`, correctif fix-46-c,
  # revue de P5) ; une cible qui n'est pas un `.claude` ne dit pas où est le lab : rien (jamais une ligne fausse).
  # Conservée à côté de `.planning/.gitignore` (posé par le hook au SessionStart, Q-B) : un moteur lancé en CLI
  # avant toute séance écrit déjà le journal.
  gi_journal=""
  case "$gi_prefix" in
    .claude)   gi_journal=".planning/surveillance.log" ;;
    */.claude) gi_journal="${gi_prefix%/.claude}/.planning/surveillance.log" ;;
  esac
  [ -f "$module_dir/scripts/planning-hook.sh" ] && [ -n "$gi_journal" ] && gitignore_add_one "$gi_journal"
  # Lib partagée de portabilité (Phase 30 tâche 2, copy_engine_lib()) : posée par l'ENGINE, pas
  # par un module — donc jamais vue par la boucle scripts/ plus haut (elle vient du cache
  # _internal, jamais de $module_dir/scripts). Gap constaté en tâche 4 lors de la vérification
  # manuelle de ce plan (Rule 2, deviation documentée au SUMMARY) : sans cette ligne,
  # .claude/scripts/vf-portable.sh échappait à la promesse « rien ne sera committé » du scope
  # local. Inconditionnel : copy_engine_lib() la pose à CHAQUE exécution de l'engine en scope
  # local, quel que soit le module installé — gitignore_add_one() reste idempotent.
  gitignore_add_one "${gi_prefix}/scripts/vf-portable.sh"
  # Miroir strict (correction ciblée jointure 38) : runtime-cli-dispatch.sh, posée par
  # copy_runtime_dispatch() selon le même patron ENGINE-owned, inconditionnel, idempotent.
  gitignore_add_one "${gi_prefix}/scripts/runtime-cli-dispatch.sh"
}

# ---------- Commande d'incarnation (ADR-042) ----------
# Après pose d'un agent, générer sa commande slash `/agent` (incarnation FENÊTRE PRINCIPALE).
# Best-effort : ne JAMAIS faire échouer l'install si le générateur est absent. Idempotent
# (le générateur n'écrase jamais une commande existante).
find_command_generator() {
  local c
  c="$TARGET_ROOT/scripts/generate-agent-commands.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  c="$CACHE_DIR/conductor/scripts/generate-agent-commands.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  echo ""
}

generate_agent_command_for() {
  local mod="$1" gen
  if vf_dry_run; then
    # 31-04 (piège de garde, D-31-04) : la CASCADE de find_command_generator regarde
    # $TARGET_ROOT/scripts/ EN PREMIER — un candidat DESTINATION, faux sur un lab vierge en
    # dry-run (copy_module_scripts, qui le poserait, est neutralisée). L'appelant a déjà établi
    # la garde SOURCE (module_dir/AGENT.md existe, seule condition avant cet appel) : ne PAS
    # invoquer find_command_generator ni exécuter le générateur — régime A, sortie prédite
    # exactement.
    vf_declare_write + "$TARGET_ROOT/commands/${mod}.md"
    return 0
  fi
  gen="$(find_command_generator)"
  if [ -z "$gen" ]; then
    log "  (commande d'incarnation non générée — generate-agent-commands.sh absent, best-effort)"
    return 0
  fi
  if VF_TARGET_ROOT="$TARGET_ROOT" bash "$gen" --agent "$mod" >/dev/null 2>&1; then
    log "  commande d'incarnation → $TARGET_ROOT/commands/${mod}.md"
    # Site #16 (31-03) : régime A (D-31-04) — sortie prédite exactement, annoncée au succès.
    vf_declare_write + "$TARGET_ROOT/commands/${mod}.md"
  else
    log "  (commande d'incarnation non générée pour $mod — best-effort)"
  fi
}

# ---------- Injection MCP dérivée du lab (ADR-051) ----------
# Un sous-agent (Task) n'hérite PAS des serveurs MCP de la session : il ne voit, côté MCP, que ce
# que son `tools:` autorise (`mcp__<serveur>__*`). Deux déclarations coexistent, conservées
# distinctes (D-Q3, ADR-051 décision 1) : `vf-mcp-consumer` (allowlist large, agents exécutants)
# et `vf-mcp-tools` (allowlist nommée, un serveur + des outils explicites, ex. vf-reviewer). Les
# deux reçoivent les serveurs que le LAB déclare dans l'UNION de son scope projet (./.mcp.json) et
# de son scope global (~/.claude.json, ADR-051-B). Data-driven (aucun nom de serveur ni d'agent en
# dur) ; best-effort (jamais faire échouer l'install). Idempotent.
find_mcp_injector() {
  local c
  c="$TARGET_ROOT/scripts/inject-mcp-tools.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  c="$CACHE_DIR/dev-orchestrator/scripts/inject-mcp-tools.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  c="$(dirname "$0")/inject-mcp-tools.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  echo ""
}

inject_lab_mcp_into_agents() {
  local injector
  if vf_dry_run; then
    # 31-04 (piège de garde, D-31-04) : find_mcp_injector regarde $TARGET_ROOT/scripts/ EN
    # PREMIER — un candidat DESTINATION que copy_module_scripts poserait, mais qui n'existe pas
    # encore sur un lab vierge en dry-run (copy_module_scripts est neutralisée). Sans ce
    # court-circuit, le sous-processus s'exécuterait RÉELLEMENT via le fallback CACHE_DIR de la
    # cascade — exactement ce qu'un dry-run interdit. L'appelant a déjà établi la garde SOURCE
    # (AGENT.md ou agents/ présent). Régime C : effet annoncé, non énuméré, sous-processus NON
    # appelé.
    vf_declare_write "~" "$TARGET_ROOT/agents" "effet de inject-mcp-tools.sh, contenu non énuméré"
    return 0
  fi
  injector="$(find_mcp_injector)"
  if [ -z "$injector" ]; then
    log "  (injection MCP non exécutée — inject-mcp-tools.sh absent, best-effort)"
    return 0
  fi
  # Source PROJET = ./.mcp.json du LAB (cwd projet) ; l'injecteur y ajoute lui-même le scope
  # GLOBAL (~/.claude.json, ADR-051-B) — UNION des deux, jamais un remplacement. Absent →
  # le script no-op de lui-même.
  #
  # stdout jeté (verbeux, routine) ; stderr CAPTURÉ (Phase 43, FABR-10 b/c, D-Q3) : les lignes
  # WARNING/ERROR de l'injecteur (serveur nommé absent de l'union, valeur vf-mcp-tools malformée)
  # sont relayées dans CE journal au lieu d'être jetées avec le reste — avant cette Phase, le
  # signal n'atteignait jamais la personne qui installe. Best-effort inchangé : la fonction rend
  # toujours 0, quel que soit le rc de l'injecteur.
  local mcp_out mcp_rc=0
  # set -e (tete du fichier) : l echec d une substitution de commande DANS une simple assignation
  # ferait sortir le shell avant meme la ligne suivante — le `|| mcp_rc=$?` exempte cette ligne
  # (patron standard) tout en capturant le vrai code de sortie de l injecteur.
  mcp_out="$(bash "$injector" --target "$TARGET_ROOT/agents" --mcp-json "./.mcp.json" 2>&1 1>/dev/null)" || mcp_rc=$?
  if [ -n "$mcp_out" ]; then
    while IFS= read -r mcp_line; do
      case "$mcp_line" in
        *WARNING:*|*ERROR:*) log "  $mcp_line" ;;
      esac
    done <<<"$mcp_out"
  fi
  if [ "$mcp_rc" -eq 0 ]; then
    log "  serveurs MCP du lab injectés dans les agents exécutants (vf-mcp-consumer, vf-mcp-tools — ADR-051, ADR-051-B)"
    # Site #19 (31-03) : régime C (D-31-04). Verbe ~ : no-op sur le manifeste.
    vf_declare_write "~" "$TARGET_ROOT/agents" "effet de inject-mcp-tools.sh, contenu non énuméré"
  else
    log "  (injection MCP best-effort — voir inject-mcp-tools.sh)"
  fi
}

# ---------- Lib partagée de portabilité (contrat PR #29, D-04, Phase 30) ----------
# vf-portable.sh (résolution Python centralisée, jqx, vf_guard_unavailable) est possédée par
# l'ENGINE — jamais par un module, sans quoi elle disparaîtrait à la désinstallation du module qui
# l'aurait portée (contrat §2). Posée par copy_engine_lib(), même patron de cascade que
# find_hooks_merger()/find_mcp_injector() ci-dessous : cache du plugin d'abord, lib voisine du
# script ensuite (aucun candidat relatif au répertoire courant).
find_engine_lib() {
  local c
  c="$CACHE_DIR/_internal/lib/vf-portable.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  c="$(dirname "$0")/lib/vf-portable.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  echo ""
}

# Idempotence INTRA-PROCESSUS (Phase 30, RESEARCH.md §copy_engine_lib) : appelée depuis DEUX
# chemins qui posent des fichiers chez l'utilisateur — install_module() et sync_module_governance()
# (le chemin « version inchangée » de update_module()) — sans ce garde-fou elle recopierait la lib
# à chaque module d'une boucle --all. Un seul appel a un effet ; les suivants sont des no-op.
VF_ENGINE_LIB_COPIED="0"

copy_engine_lib() {
  [ "$VF_ENGINE_LIB_COPIED" = "1" ] && return 0
  local src dest tmp
  src="$(find_engine_lib)"
  if [ -z "$src" ]; then
    # VG-3 (même discipline que merge_module_hooks) : jamais un retour neutre silencieux. Un lab
    # sans la lib casse le `source` des 3 consommateurs PYBIN au premier appel (Runtime State
    # Inventory, RESEARCH.md) — l'absence de lib est un échec d'install, pas un détail dégradé.
    log "  ERROR: vf-portable.sh introuvable dans le cache — lib de portabilité NON posée (installer/mettre à jour l'engine)"
    return 1
  fi
  dest="$TARGET_ROOT/scripts/vf-portable.sh"
  if vf_dry_run; then
    vf_declare_write + "$dest"
    VF_ENGINE_LIB_COPIED="1"
    return 0
  fi
  mkdir -p "$TARGET_ROOT/scripts"
  tmp="$dest.tmp.$$"
  # Écriture ATOMIQUE (copie vers un temporaire du MÊME répertoire, puis renommage) : une install
  # interrompue laisse soit l'ancienne lib, soit la nouvelle, jamais un fichier tronqué qu'un
  # consommateur sourcerait à moitié. SANS chmod +x : la lib est sourcée, jamais lancée seule.
  if cp "$src" "$tmp" 2>/dev/null && mv -f "$tmp" "$dest" 2>/dev/null; then
    VF_ENGINE_LIB_COPIED="1"
    log "  lib vf-portable.sh posée → $dest"
    # Annoncé (D-31-01) mais exclu du manifeste par D-31-03 (scripts/vf-portable.sh, propriété
    # de l'engine, partagée entre modules) — vf_record s'en abstiendra lui-même via
    # vf_manifest_excluded. No-op silencieux si appelée hors cycle (sync_module_governance).
    vf_declare_write + "$dest"
    return 0
  fi
  rm -f "$tmp" 2>/dev/null || true
  log "  ERROR: pose de vf-portable.sh ÉCHOUÉE → $dest"
  return 1
}

# ---------- Table de dispatch runtime-aware (RUNT-01, correction ciblée jointure 38) ----------
# runtime-cli-dispatch.sh est possédée par l'ENGINE, exactement comme vf-portable.sh ci-dessus —
# jamais par un module. MIROIR STRICT de find_engine_lib()/copy_engine_lib() : sans cette pose, le
# fichier ne résout QUE depuis sa position source dans le cache (candidat 1 des appelants), donc
# UNIQUEMENT à l'install initiale — toute ré-invocation en régime établi (`/vf-update` étape 4c,
# `/vf-calibrate`, hook SessionStart via check-plugin-update.sh) tourne `$0` posé à plat sous
# `$TARGET_ROOT/scripts/`, où NI le candidat 1 (VIBEFLOW_CACHE non défini hors install) NI le
# candidat 2 (le fichier absent de ce répertoire) ne résolvaient. Voir le commentaire d'en-tête de
# runtime-cli-dispatch.sh pour le détail de la fausse analogie avec find_hooks_merger() qui avait
# masqué ce défaut.
find_runtime_dispatch_lib() {
  local c
  c="$CACHE_DIR/_internal/runtime-cli-dispatch.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  c="$(dirname "$0")/runtime-cli-dispatch.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  echo ""
}

# Idempotence INTRA-PROCESSUS, même patron que VF_ENGINE_LIB_COPIED.
VF_RUNTIME_DISPATCH_COPIED="0"

copy_runtime_dispatch() {
  [ "$VF_RUNTIME_DISPATCH_COPIED" = "1" ] && return 0
  local src dest tmp
  src="$(find_runtime_dispatch_lib)"
  if [ -z "$src" ]; then
    # VG-3 (même discipline que copy_engine_lib) : jamais un retour neutre silencieux. Sans la
    # table, les 3 consommateurs (ensure-deps.sh, ensure-design-deps.sh, check-plugin-update.sh)
    # replient sur leur comportement claude-figé — dégradé, pas cassé, mais annoncé quand même.
    log "  ERROR: runtime-cli-dispatch.sh introuvable dans le cache — table de dispatch runtime NON posée (installer/mettre à jour l'engine)"
    return 1
  fi
  dest="$TARGET_ROOT/scripts/runtime-cli-dispatch.sh"
  if vf_dry_run; then
    vf_declare_write + "$dest"
    VF_RUNTIME_DISPATCH_COPIED="1"
    return 0
  fi
  mkdir -p "$TARGET_ROOT/scripts"
  tmp="$dest.tmp.$$"
  # Écriture ATOMIQUE, même patron que copy_engine_lib. SANS chmod +x : les 3 appelants invoquent
  # `bash "$dispatch" …`, jamais une exécution directe du fichier.
  if cp "$src" "$tmp" 2>/dev/null && mv -f "$tmp" "$dest" 2>/dev/null; then
    VF_RUNTIME_DISPATCH_COPIED="1"
    log "  table runtime-cli-dispatch.sh posée → $dest"
    # Annoncé (D-31-01) mais exclu du manifeste par D-31-03 (scripts/runtime-cli-dispatch.sh,
    # propriété de l'engine, partagée entre modules) — miroir exact de vf-portable.sh.
    vf_declare_write + "$dest"
    return 0
  fi
  rm -f "$tmp" 2>/dev/null || true
  log "  ERROR: pose de runtime-cli-dispatch.sh ÉCHOUÉE → $dest"
  return 1
}

# ---------- Marqueur de cible pour la cascade documentaire (TGT-04) ----------
# vf-update/SKILL.md résout <S>/<S-moteur> par POSITION LITTÉRALE ($HOME/.claude/scripts/ puis
# ./.claude/scripts/ puis ${CLAUDE_PLUGIN_ROOT}/…) — un `--target` custom matérialise les scripts
# ailleurs, rendant les deux premières positions aveugles. Ce marqueur, lu par l'agent au runtime
# (SKILL.md étendu), referme ce trou : contenu = chemin ABSOLU de TARGET_ROOT résolu à CETTE
# install. Écrit à CHAQUE install/update (best-effort, ne bloque jamais la pose du module) — un
# fichier par install, écrasé idempotemment, jamais accumulé. Écrit aussi SANS --target : son
# contenu égale alors la position candidate elle-même, donc la cascade documentaire (qui ne
# dévie QUE si le marqueur DIFFÈRE de la position candidate) reste un no-op dans ce cas.
write_target_marker() {
  local dest="$TARGET_ROOT/scripts/.vibeflow-target"
  if vf_dry_run; then
    vf_declare_write + "$dest"
    return 0
  fi
  mkdir -p "$(dirname "$dest")" 2>/dev/null || return 0
  local abs tmp
  abs="$(cd -P "$TARGET_ROOT" 2>/dev/null && pwd -P)" || return 0
  tmp="$dest.tmp.$$"
  if printf '%s\n' "$abs" > "$tmp" 2>/dev/null && mv -f "$tmp" "$dest" 2>/dev/null; then
    vf_declare_write + "$dest"
    return 0
  fi
  rm -f "$tmp" 2>/dev/null || true
  return 0
}

# ---------- Hooks de gouvernance (ADR-043) ----------
# Un module peut déclarer hooks/hooks.json (format Claude Code, placeholder {{VF_SCRIPTS}}).
# L'install MERGE le fragment dans le settings.json du scope ; l'uninstall le retire.
# La gouvernance est posée par la machine — plus jamais un snippet à copier-coller.
find_hooks_merger() {
  local c
  c="$CACHE_DIR/_internal/merge-hooks.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  c="$(dirname "$0")/merge-hooks.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  echo ""
}

# ---------- Gate de fidélité de conversion (FIDE-02, 38-01) ----------
# check-artifact-fidelity.sh vit dans le module conductor (plugin/conductor/scripts/), PAS dans
# _internal — cascade DIFFÉRENTE de find_hooks_merger : même patron que find_generate_agent_
# command_script (ligne ~922) et find_mcp_injector (ligne ~960), qui résolvent déjà des scripts
# conductor/dev-orchestrator hébergés hors _internal. TARGET_ROOT/scripts/ d'abord (déjà posé sur
# ce lab par un install conductor antérieur DANS ce même run ou un précédent), sinon
# CACHE_DIR/conductor/scripts/ (cache courant, cas d'un premier install de conductor). Absent aux
# deux positions → silence total (même doctrine que find_hooks_merger) : ce n'est PAS un module
# mandatory à cet appel précis, un lab sans conductor posé ne doit jamais voir l'install échouer
# pour un rapport de fidélité qu'il n'a pas encore les moyens de produire.
find_fidelity_gate() {
  local c
  c="$TARGET_ROOT/scripts/check-artifact-fidelity.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  c="$CACHE_DIR/conductor/scripts/check-artifact-fidelity.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  echo ""
}

# resolve_posed_agent_artifact <module_dir> <mod> — TOUS les chemins posés des agents réellement
# écrits par ce module (AGENT.md racine ET/OU CHAQUE agents/*.md — les deux sources sont
# CUMULATIVES, jamais mutuellement exclusives), un chemin par ligne sur stdout, vide si le module
# n'a posé aucun agent. CODEX-B4 (38-CONTEXT.md:1149-1152, mesure du 2026-08-29) : l'ancien
# contrat "un seul artefact par module" (AGENT.md racine OU premier agents/*.md trouvé) faisait
# qu'un module posant les DEUX (dev-orchestrator, design-orchestrator) ne voyait jamais son
# répertoire agents/ traité — le team-kernel entier (7 agents) n'était jamais enregistré côté
# Codex. Factorisé (jointure ADPT-02/38-05) : partagé par report_artifact_fidelity (FIDE-02) ET
# register_codex_agent_if_applicable (ADPT-02/38-05) — les deux best-effort qui ne s'invoquent
# QUE sur un module à agent, jamais un skill-only. Contrat de sortie : retour 1 (stdout vide) si
# la liste est vide, retour 0 sinon — inchangé, les deux appelants gardent leur garde `|| return 0`.
resolve_posed_agent_artifact() {
  local module_dir="$1" mod="$2"
  local found=0
  if [ -f "$module_dir/AGENT.md" ]; then
    local artifact="$TARGET_ROOT/agents/${mod}.md"
    if [ -f "$artifact" ]; then
      printf '%s\n' "$artifact"
      found=1
    fi
  fi
  if [ -d "$module_dir/agents" ]; then
    local file
    for file in "$module_dir/agents/"*.md; do
      [ -f "$file" ] || continue
      local artifact="$TARGET_ROOT/agents/$(basename "$file")"
      if [ -f "$artifact" ]; then
        printf '%s\n' "$artifact"
        found=1
      fi
    done
  fi
  [ "$found" -eq 1 ] && return 0
  return 1
}

# report_artifact_fidelity <mod> <module_dir> — best-effort, appelée en fin de install_module()
# ET en fin de update_module() (FIDE-02). N'invoque le gate QUE si ce module a réellement posé un
# artefact agent — jamais pour un module skill-only, qui n'a rien à faire mesurer par ce gate.
# Cible fixée à `codex` (seule cible tier-1 mesurée, cf. 38-CONTEXT.md). Sortie RELAYÉE TELLE
# QUELLE sur les flux réels de l'install (jamais capturée puis résumée) — la ligne `[fidelity]`
# doit apparaître verbatim dans le journal d'install, seule surface qu'un opérateur pressé lira.
report_artifact_fidelity() {
  local mod="$1" module_dir="$2"
  vf_dry_run && return 0
  local artifacts
  artifacts="$(resolve_posed_agent_artifact "$module_dir" "$mod")" || return 0
  local gate
  gate="$(find_fidelity_gate)"
  [ -n "$gate" ] || return 0
  local artifact
  while IFS= read -r artifact; do
    [ -n "$artifact" ] || continue
    bash "$gate" --target codex "$artifact" || true
  done <<< "$artifacts"
}

# ---------- Adaptateur Codex (ADPT-02/ADPT-03, 38-05) ----------
# register-codex-agent.sh vit sous _internal/runtime-adapter/ (PAS directement _internal/,
# contrairement à merge-hooks.sh/runtime-cli-dispatch.sh) — cascade à 2 positions, MÊME patron
# que find_hooks_merger/find_runtime_dispatch_lib, sous-dossier en plus. Introuvable aux deux
# positions → silence total (même doctrine best-effort) : ce n'est pas une dépendance obligatoire
# de l'install, un lab sans le lot ADPT au cache ne doit jamais voir l'install échouer pour une
# capacité Codex qu'il n'a pas encore.
find_codex_registrar() {
  local c
  c="$CACHE_DIR/_internal/runtime-adapter/register-codex-agent.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  c="$(dirname "$0")/runtime-adapter/register-codex-agent.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  echo ""
}

# register_codex_agent_if_applicable <mod> <module_dir> — best-effort, symétrique de
# report_artifact_fidelity, appelée juste après elle en fin de install_module() ET
# update_module(). N'appelle register-codex-agent.sh QUE si (a) ce module a réellement posé un
# agent (même garde que resolve_posed_agent_artifact) ET (b) le runtime détecté par
# runtime-cli-dispatch.sh (lot 2, RUNT-01, `detect_agent_runtime` — VF_RUNTIME prioritaire,
# sinon cascade command -v) est `codex`. Script/dispatch/runtime non-codex/absent → silence
# total. Un modèle par worker tient SANS contrainte `fork_turns` — mesuré 38-CONTEXT.md #5,
# aucune action requise ici. Sortie RELAYÉE TELLE QUELLE, préfixée `[codex-adapter]`, jamais
# résumée — même doctrine que la bannière `[fidelity]` juste au-dessus.
register_codex_agent_if_applicable() {
  local mod="$1" module_dir="$2"
  vf_dry_run && return 0
  local artifacts
  artifacts="$(resolve_posed_agent_artifact "$module_dir" "$mod")" || return 0

  local dispatch runtime
  dispatch="$(find_runtime_dispatch_lib)"
  [ -n "$dispatch" ] || return 0
  runtime="$(bash "$dispatch" detect 2>/dev/null || true)"
  [ "$runtime" = "codex" ] || return 0

  local registrar
  registrar="$(find_codex_registrar)"
  [ -n "$registrar" ] || return 0

  local artifact out
  while IFS= read -r artifact; do
    [ -n "$artifact" ] || continue
    out="$(bash "$registrar" "$artifact" 2>&1)" || true
    [ -n "$out" ] && printf '%s\n' "$out" | sed 's/^/[codex-adapter] /'
  done <<< "$artifacts"
  return 0
}

# unregister_codex_agent_if_applicable <mod> <module_dir> — best-effort, symétrique inverse de
# register_codex_agent_if_applicable, appelée depuis uninstall_module() AVANT que le manifeste ne
# supprime les artefacts source (resolve_posed_agent_artifact a besoin des .md source ENCORE
# présents sous $TARGET_ROOT/agents/ pour dériver quels .toml retirer). CODEX-B5
# (38-CONTEXT.md:1153-1155, mesure du 2026-08-29) : uninstall/uninstall --all ne retirait
# JAMAIS les rôles .toml posés côté Codex, laissant Codex charger des rôles orphelins pointant
# sur des agents supprimés. CONTRAIREMENT à register_codex_agent_if_applicable, ne filtre PAS
# sur le runtime détecté au moment de l'appel — un .toml orphelin d'un install Codex passé doit
# être nettoyé même si le runtime résolu maintenant est `claude` : gater sur le runtime courant
# laisserait survivre exactement les orphelins mesurés par CODEX-B5.
unregister_codex_agent_if_applicable() {
  local mod="$1" module_dir="$2"
  vf_dry_run && return 0
  local artifacts
  artifacts="$(resolve_posed_agent_artifact "$module_dir" "$mod")" || return 0

  local registrar
  registrar="$(find_codex_registrar)"
  [ -n "$registrar" ] || return 0

  local artifact out
  while IFS= read -r artifact; do
    [ -n "$artifact" ] || continue
    out="$(bash "$registrar" "$artifact" --remove 2>&1)" || true
    [ -n "$out" ] && printf '%s\n' "$out" | sed 's/^/[codex-adapter] /'
  done <<< "$artifacts"
  return 0
}

# find_runtime_registry — cascade à 2 positions identique à find_fidelity_gate
# (runtime-registry.sh est co-localisé avec check-artifact-fidelity.sh sous
# plugin/conductor/scripts/) — silence total si absent aux deux positions, même doctrine
# best-effort que toutes les cascades voisines de ce fichier.
find_runtime_registry() {
  local c
  c="$TARGET_ROOT/scripts/runtime-registry.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  c="$CACHE_DIR/conductor/scripts/runtime-registry.sh"; [ -f "$c" ] && { echo "$c"; return 0; }
  echo ""
}

# record_codex_runtime_if_applicable <mod> <module_dir> — best-effort, appelée juste après
# register_codex_agent_if_applicable en fin de install_module() ET update_module(), AVANT le
# bloc coexistence-report déjà câblé (38-06) pour que ce dernier lise l'état fraîchement écrit.
# CODEX-B6 (38-CONTEXT.md:1156-1164, mesure du 2026-08-29) : la déclaration de coexistence sans
# hooks (MIGR-05) ne se déclenchait JAMAIS en conditions réelles faute d'écriture dans le
# registre de runtime au moment de l'install/status — `grep -c 'coexistence'` = 0 à l'install et
# au status sans pré-semage manuel de .planning/config.json. Gate IDENTIQUE à
# register_codex_agent_if_applicable sur runtime = codex (zéro effet sur le chemin claude
# majoritaire, seule raison pour laquelle cette écriture est sûre à automatiser). Invoque
# `runtime-registry.sh set-active codex --confirmed`, qui modifie DÉLIBÉRÉMENT vf_runtimes.active
# (pas seulement installed[]) — runtime-registry.sh n'expose aucun verbe plus étroit et ce fichier
# est hors périmètre (plugin/conductor/**), aucun verbe plus étroit ne peut lui être ajouté ici.
# Sortie relayée verbatim, préfixée [runtime-registry], jamais capturée en silence.
record_codex_runtime_if_applicable() {
  local mod="$1" module_dir="$2"
  vf_dry_run && return 0

  local artifacts
  artifacts="$(resolve_posed_agent_artifact "$module_dir" "$mod")" || return 0

  local dispatch runtime
  dispatch="$(find_runtime_dispatch_lib)"
  [ -n "$dispatch" ] || return 0
  runtime="$(bash "$dispatch" detect 2>/dev/null || true)"
  [ "$runtime" = "codex" ] || return 0

  [ -f ".planning/config.json" ] || return 0

  # TGT-05 (fuite cwd vs TARGET_ROOT, mesurée 2026-08-30 sur un `--target "$CODEX_HOME"`). Le
  # `.planning/config.json` ciblé ci-dessus est TOUJOURS résolu au cwd (racine du lab courant,
  # jamais sous TARGET_ROOT) : c'est le comportement voulu PAR CONSTRUCTION, sans condition sur
  # où pointe TARGET_ROOT — cf. la doctrine cwd-relative du rapport de coexistence (~ligne 2796,
  # même défaut que runtime-registry.sh). Mais sous --target vers une cible HORS de l'arbre du
  # repo courant (autre lab, ex. $CODEX_HOME), écrire dans ce `.planning/config.json` muterait en
  # silence le projet de l'opérateur alors qu'il visait ailleurs — refusé pour cette seule raison
  # (pas une impossibilité sémantique comme pour `.gitignore` : ici la portée cwd elle-même est un
  # choix de conception délibéré, seul l'effet de bord silencieux est visé). Placé APRÈS le gate
  # codex et la présence de `.planning/config.json` : ne journalise que quand une écriture aurait
  # réellement été tentée, jamais pour un runtime non-codex ou un lab sans registre.
  if [ -n "$VF_TARGET_OVERRIDE" ]; then
    local _rcr_cwd_phys
    _rcr_cwd_phys="$(pwd -P)" || return 0
    case "$TARGET_ROOT" in
      "$_rcr_cwd_phys"/*|"$_rcr_cwd_phys") ;;
      *)
        log "  runtime-registry : --target ($TARGET_ROOT) sort de l'arbre du repo — .planning/config.json (cwd) non modifié"
        return 0
        ;;
    esac
  fi

  local registry
  registry="$(find_runtime_registry)"
  [ -n "$registry" ] || return 0

  local out
  out="$(bash "$registry" set-active codex --confirmed 2>&1)" || true
  [ -n "$out" ] && printf '%s\n' "$out" | sed 's/^/[runtime-registry] /'
  return 0
}

# _uw_node <mode> — calqué ligne pour ligne sur _rr_node (runtime-registry.sh l. 108-176) :
# lecture JSON.parse/fs.readFileSync dans un try, écriture ATOMIQUE tmp+rename, jamais un état
# par défaut fabriqué sur un fichier cassé (JSON imparsable → message stderr + exit 2). Mode
# "check" rend un jeton ASCII unique sur stdout (jamais d'espace) : "deja-conforme" si la clé est
# déjà présente dans `workflow` (quelle que soit sa valeur — l'engine ne repose jamais une clé
# que l'opérateur a fixée lui-même), "ecriture-necessaire" si `workflow` est absent ou n'a pas la
# clé, "forme-inattendue" si `workflow` existe mais n'est ni un objet ni null-safe (tableau,
# scalaire). Mode "write" étend la section existante sans la remplacer (Object.assign sur une
# copie), préserve l'ordre et les autres clés racines, écrit `false` (booléen).
_uw_node() {
  local mode="$1"
  node -e '
const fs = require("fs");
const [mode, configPath] = process.argv.slice(1);

let config;
try {
  config = JSON.parse(fs.readFileSync(configPath, "utf8"));
} catch (e) {
  process.stderr.write("[use-worktrees] JSON imparsable : " + configPath + " (" + e.message + ")\n");
  process.exit(2);
}

const KEY = "use_worktrees";
const hasWorkflow = config !== null && typeof config === "object" && !Array.isArray(config)
  && Object.prototype.hasOwnProperty.call(config, "workflow");
const workflow = hasWorkflow ? config.workflow : undefined;
const workflowIsObject = typeof workflow === "object" && workflow !== null && !Array.isArray(workflow);

if (hasWorkflow && !workflowIsObject) {
  if (mode === "check") process.stdout.write("forme-inattendue\n");
  process.exit(0);
}

if (mode === "check") {
  if (hasWorkflow && Object.prototype.hasOwnProperty.call(workflow, KEY)) {
    process.stdout.write("deja-conforme\n");
  } else {
    process.stdout.write("ecriture-necessaire\n");
  }
  process.exit(0);
}

if (mode === "write") {
  const next = Object.assign({}, config);
  const nextWorkflow = Object.assign({}, workflowIsObject ? workflow : {});
  nextWorkflow[KEY] = false;
  next.workflow = nextWorkflow;
  const tmpPath = configPath + ".uw-tmp." + process.pid;
  fs.writeFileSync(tmpPath, JSON.stringify(next, null, 2) + "\n");
  fs.renameSync(tmpPath, configPath);
  process.exit(0);
}
' "$mode" ".planning/config.json"
}

# disable_worktrees_if_root_not_git — best-effort, appelée juste après
# record_codex_runtime_if_applicable en fin de install_module() ET update_module(). gsd-core
# 1.13.0/1.14.0 résout `dispatch-isolation` en `harness-worktree` SANS jamais vérifier l'existence
# d'un `.git`, `worktree.base-check` répond `no-head` sans dégrader, et le hook
# `gsd-agent-isolation-guard.js` finit par refuser tout `Agent(gsd-executor)` dès que le sentinel
# `.gsd/dispatch-isolation-sentinel.json` dépasse 10 minutes — 4 blocages par jour mesurés le
# 2026-09-14 sur un lab multi-repos (`.planning/` à la racine, repos git en dessous, façon
# Scroll-Off). Poser `workflow.use_worktrees=false` fait résoudre `none` des deux côtés (vérifié
# en simulation). Issue amont : open-gsd/gsd-core#4734.
#
# Seul le code de sortie **128** de `git rev-parse --is-inside-work-tree` (« not a git
# repository », mesuré le 2026-09-14) fait foi : c'est la SEULE réponse DÉFINITIVE de git. Un
# binaire absent (127), un timeout ou un rc inconnu sont des absences de réponse — et une absence
# de réponse ne justifie jamais une écriture. Contrairement à sa voisine, ne prend aucun argument :
# elle ne dépend d'aucun module.
disable_worktrees_if_root_not_git() {
  vf_dry_run && return 0
  [ -f ".planning/config.json" ] || return 0
  command -v node >/dev/null 2>&1 || return 0

  local rc=0
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 128 ] || return 0

  local state
  state="$(_uw_node check)" || return 0
  [ "$state" = "ecriture-necessaire" ] || return 0

  # TGT-05 (fuite cwd vs TARGET_ROOT, identique à record_codex_runtime_if_applicable ci-dessus,
  # l. 1652-1675). Le `.planning/config.json` visé est TOUJOURS celui du cwd par conception ;
  # sous --target vers une cible HORS de l'arbre du repo courant, écrire dans ce fichier
  # muterait en silence le projet de l'opérateur alors qu'il visait ailleurs — refusé pour cette
  # seule raison. Placé APRÈS toutes les autres gardes : ne journalise que quand une écriture
  # aurait réellement été tentée.
  if [ -n "$VF_TARGET_OVERRIDE" ]; then
    local _uw_cwd_phys
    _uw_cwd_phys="$(pwd -P)" || return 0
    case "$TARGET_ROOT" in
      "$_uw_cwd_phys"/*|"$_uw_cwd_phys") ;;
      *)
        log "  [use-worktrees] --target ($TARGET_ROOT) sort de l'arbre du repo — .planning/config.json (cwd) non modifié"
        return 0
        ;;
    esac
  fi

  _uw_node write || return 0
  log "  [use-worktrees] racine du lab non-git (git rev-parse rc=128) → worktrees impossibles → workflow.use_worktrees=false posé dans .planning/config.json (dispatch séquentiel, cf. open-gsd/gsd-core#4734)"
  return 0
}

# ensure_worktreeinclude_entries — best-effort, appelée juste après disable_worktrees_if_root_not_git, aux
# MÊMES deux sites (fin d'install_module ET d'update_module). SOBR-03 (Phase 41.3) : `.claude/hooks/` et
# `.claude/scripts/` sont visés par des commandes de hook via "$CLAUDE_PROJECT_DIR" ; dans un worktree
# d'agent ce dossier vaut le worktree, et un garde introuvable échoue sans bloquer — il ne protège plus
# rien. Le fichier `.worktreeinclude` (lu dans l'ARBRE DE TRAVAIL du checkout principal, mesuré le
# 2026-09-29) fait recopier dans chaque worktree d'agent ceux de ces chemins QUE GIT IGNORE. Il ne sert
# donc que là où ils le sont (scope local, ou un lab dont le .gitignore les couvre) : en scope project,
# `.claude/scripts/` n'est PAS ignoré par git (mesuré au test d'installation isolé du 2026-09-30), les
# scripts arrivent alors dans le worktree par git, une fois commités, et la ligne est inoffensive.
# Scope project|local seulement (un lab en scope user n'a pas de `.claude/` de projet), à la racine du lab
# (le cwd, comme `.planning/config.json` de sa voisine) ; sous --target, no-op (la cible n'est pas le lab).
# AJOUT SEUL : une ligne exacte absente est ajoutée en fin de fichier, rien n'est retiré ni réordonné, la ligne
# présente n'est jamais réécrite (idempotent) ; fichier absent → créé avec un commentaire de deux lignes.
# Limites : la copie est FIGÉE à la création du worktree, et un `git worktree add` manuel n'est pas couvert.
ensure_worktreeinclude_entries() {
  case "$VF_SCOPE" in project|local) ;; *) return 0 ;; esac
  [ -z "$VF_TARGET_OVERRIDE" ] || return 0
  # Chemin déclaré au plan et posé : `./.worktreeinclude`, même forme que les autres chemins du plan d'install
  # (le plan doit dire ce que l'install pose, test-manifest TD1 compare les deux ensembles).
  local f="./.worktreeinclude" line verb missing="" eol=""
  if [ -f "$f" ] && LC_ALL=C grep -q "$(printf '\r')" "$f"; then eol="$(printf '\r')"; fi
  local candidates=".claude/hooks/ .claude/scripts/"
  # P58-D-01 : la ligne du poste n'entre que si un poste est (ou sera, plan comme pose) posé, ou déjà là.
  if [ "$VF_ROLE_WILL_EXIST" = "1" ] || [ -f "./.claude/vibeflow-role" ]; then candidates="$candidates .claude/vibeflow-role"; fi
  for line in $candidates; do
    # Comparaison modulo fin de ligne CRLF : un fichier édité sous Windows ne reçoit pas de doublon.
    if [ -f "$f" ] && tr -d '\r' < "$f" | grep -qxF -- "$line"; then continue; fi
    missing="$missing$line
"
  done
  [ -n "$missing" ] || return 0
  if [ -f "$f" ]; then verb="~"; else verb="+"; fi
  # `+` sans note afficherait le suffixe du module courant, déjà refermé ici : la note dit ce que c'est.
  if [ "$verb" = "+" ]; then vf_declare_write "$verb" "$f" "(.worktreeinclude du lab, hooks et scripts recopiés dans les worktrees d'agent)"; else vf_declare_write "$verb" "$f"; fi
  vf_dry_run && return 0
  if [ -f "$f" ]; then
    [ -z "$(tail -c 1 "$f")" ] || printf '%s\n' "$eol" >> "$f" || return 0
  else
    printf '%s\n%s\n' "# .worktreeinclude — chemins ignorés par git recopiés dans chaque worktree d'agent (posé par VibeFlow, SOBR-03)." "# Copie figée à la création du worktree ; un git worktree add manuel n'est pas couvert." > "$f" || return 0
  fi
  printf '%s' "$missing" | while IFS= read -r line; do printf '%s%s\n' "$line" "$eol"; done >> "$f" || return 0
  log "  [worktreeinclude] $(printf '%s' "$missing" | tr '\n' ' ')ajouté(s) à .worktreeinclude (hooks et scripts du lab recopiés dans les worktrees d'agent)"
  return 0
}

scripts_prefix_for_scope() {
  # Chemins LITTÉRAUX dans settings.json, valables pour la forme SHELL uniquement (c'est le
  # shell qui exécute la commande qui les expanse). Pour la forme exec (`args`), merge-hooks.sh
  # dérive lui-même la variante exec-safe (hotfix v2.53.1) : "$HOME" → chemin absolu résolu à
  # l'install, "$CLAUDE_PROJECT_DIR" → placeholder harness ${CLAUDE_PROJECT_DIR} — car en forme
  # exec aucun shell n'intervient et le harness ne substitue que ses propres placeholders.
  #
  # TGT-02, 3e cas (--target) : ni "$HOME" ni "$CLAUDE_PROJECT_DIR" ne pointent vers une cible
  # custom — aucune variable d'environnement standard stable pour une cible arbitraire, contrairement
  # aux deux cas ci-dessous. Retourne donc le chemin ABSOLU déjà résolu, littéralement quoté :
  # fonctionne SANS dérivation en forme exec aussi — exec_safe_prefix() (merge-hooks.sh) ne
  # reconnaît que les préfixes "$HOME"/"$CLAUDE_PROJECT_DIR" et laisse tout le reste inchangé, un
  # chemin déjà absolu n'a rien à dériver.
  if [ -n "$VF_TARGET_OVERRIDE" ]; then
    printf '"%s"/scripts' "$TARGET_ROOT"
    return 0
  fi
  case "$VF_SCOPE" in
    user) printf '%s' '"$HOME"/.claude/scripts' ;;
    *)    printf '%s' '"$CLAUDE_PROJECT_DIR"/.claude/scripts' ;;
  esac
}

# run_merger <merger> <mode> <args…> — lance merge-hooks.sh, relaie son stderr SAUF la ligne
# `[merge-hooks] local: N` (N entrées routées vers settings.local.json, compté par merge-hooks.sh
# sur sa propre partition) et pose N dans VF_LOCAL_ROUTED. stdout (lignes [plan]) inchangé.
VF_LOCAL_ROUTED=0
run_merger() {
  local errf rc=0
  VF_LOCAL_ROUTED=0
  errf="$(mktemp)" || return 1
  bash "$@" 2>"$errf" || rc=$?
  VF_LOCAL_ROUTED="$(sed -n 's/^\[merge-hooks\] local: \([0-9][0-9]*\)$/\1/p' "$errf" | tail -1)"
  : "${VF_LOCAL_ROUTED:=0}"
  grep -v '^\[merge-hooks\] local: ' "$errf" >&2 || true
  rm -f "$errf"
  return "$rc"
}
# Annonce explicite du routage ADR-071 (#166 volet 6) ; rien si N=0 (scope user, module sans {{VF_BASH}}).
log_local_routing() {
  if [ "${VF_LOCAL_ROUTED:-0}" -gt 0 ]; then
    log "  $VF_LOCAL_ROUTED entrée(s) de hook routée(s) vers $TARGET_ROOT/settings.local.json — chemin de bash propre à cette machine (ADR-071) ; sur un autre poste, lancez /vf-update pour les poser"
  fi
  return 0
}

merge_module_hooks() {
  local mod="$1"
  # ROLL-02 (38-03) : 2e paramètre optionnel — un chemin de fragment explicite (ex. celui
  # sauvegardé par backup_module, restauré par rollback_module) prime sur le fragment du cache
  # courant. Défaut inchangé : les ~6 appelants existants (1 seul argument) retombent sur EXACTEMENT
  # le comportement d'avant ce lot — jamais une 2e implémentation du merge JSON.
  local fragment="${2:-$CACHE_DIR/$mod/hooks/hooks.json}"
  [ -f "$fragment" ] || return 0
  local merger
  merger="$(find_hooks_merger)"
  if [ -z "$merger" ]; then
    # VG-3 : ce `return 0` faisait sortir l'install en succès après une gouvernance absente —
    # le lab existait en croyant avoir ses hooks. L'échec se propage désormais (set -e → abort,
    # mark_installed jamais atteint : le registre ne ment pas).
    log "  ERROR: merge-hooks.sh introuvable — hooks de $mod NON câblés (gouvernance absente !)"
    return 1
  fi
  # 31-04 (D-31-04 régime B) : preview DÉLÉGUÉE à `merge-hooks.sh plan`, jamais réimplémentée
  # côté engine (interdit explicite). merge-hooks.sh plan réutilise sa propre logique de merge
  # pour rendre la MÊME répartition project/local, sur les MÊMES flags que le merge réel — la
  # sortie stdout du sous-processus est relayée TELLE QUELLE, déjà au format `[plan] ~ …`. Le
  # backup de settings est ANNONCÉ (F-01, correction ciblée 31-04 : garde sur VF_SETTINGS_JSON_
  # WILL_EXIST, PAS le disque — en multi-module settings.json est aussi créé par un module
  # ANTÉRIEUR du MÊME run, que le dry-run, qui n'écrit rien, ne peut pas voir sur disque) mais
  # jamais copié.
  if vf_dry_run; then
    if [ "$VF_SETTINGS_JSON_WILL_EXIST" = "1" ]; then
      local settings_backup="$BACKUP_DIR/settings-$(date +%Y%m%d-%H%M%S).json"
      vf_declare_write + "$settings_backup"
    fi
    # Après CE module, settings.json existe pour la suite du run (déjà là, ou créé par le merge
    # que ce plan prévisualise) — miroir de VF_ENGINE_LIB_COPIED, posé qu'importe l'état de départ.
    VF_SETTINGS_JSON_WILL_EXIST="1"
    local -a plan_settings_local_args=()
    case "$VF_SCOPE" in
      project|local) plan_settings_local_args=(--settings-local "$TARGET_ROOT/settings.local.json") ;;
    esac
    local plan_rc=0
    if [ "${#plan_settings_local_args[@]}" -gt 0 ]; then
      run_merger "$merger" plan "$fragment" --settings "$TARGET_ROOT/settings.json" \
        --scripts-prefix "$(scripts_prefix_for_scope)" "${plan_settings_local_args[@]}" || plan_rc=$?
      [ "$plan_rc" -eq 0 ] && log_local_routing
    else
      bash "$merger" plan "$fragment" --settings "$TARGET_ROOT/settings.json" \
        --scripts-prefix "$(scripts_prefix_for_scope)" || plan_rc=$?
    fi
    # Correction ciblée (Phase 38, T6/TD1) : miroir dry-run de la persistance du fragment
    # ci-dessous (verbe +, D-31-01) — sans cette annonce, TD1 (égalité dry-run == pose réelle)
    # rougissait sur ce chemin, jamais prédit par le plan alors que la pose réelle le crée dès
    # que le merge réussit. Même garde que la pose réelle : seulement si le plan de merge
    # réussirait (plan_rc=0), jamais un chemin annoncé pour un merge qui échouerait.
    if [ "$plan_rc" -eq 0 ]; then
      vf_declare_write + "$TARGET_ROOT/.vibeflow-fragments/$mod.json"
    fi
    return "$plan_rc"
  fi
  # Backup du settings avant toute écriture.
  # Site #21 (31-03) : annonce en tête (verbe +), puis le cp existant reste INTENTIONNELLEMENT
  # brut — copie de sauvegarde vers un nom horodaté, exclue du manifeste par D-31-03. No-op
  # silencieux si appelée hors cycle (sync_module_governance côté update « version inchangée »).
  if [ -f "$TARGET_ROOT/settings.json" ]; then
    mkdir -p "$BACKUP_DIR"
    local settings_backup="$BACKUP_DIR/settings-$(date +%Y%m%d-%H%M%S).json"
    # Mi1 (revue 31-03) : annonce APRÈS l'écriture réelle, jamais avant — patron `vf_place_file`
    # (D-31-01). Sans conséquence ici (.backups/** est dans la liste close d'exclusions, D-31-03),
    # mais un mauvais précédent à ne pas reconduire.
    cp "$TARGET_ROOT/settings.json" "$settings_backup"
    vf_declare_write + "$settings_backup"
  fi
  # Routage --settings-local (Phase 30 tâche 4, D-01) : en scope project/local, merge-hooks.sh
  # bascule vers CE fichier les seules entrées portant {{VF_BASH}} — un chemin absolu de bash
  # résolu à CETTE install, donc machine-spécifique. Sans ce routage, un tel chemin atterrirait
  # dans settings.json de PROJET, qui voyage via git. Scope user : no-op assumé, $HOME/.claude est
  # déjà par-machine. Tableau vide sous `set -u` (bash 3.2 : ne JAMAIS expanser "${arr[@]}" d'un
  # tableau vide sans le garder derrière un test de longueur — même garde que `_positional` plus
  # haut dans ce fichier), jamais une variable non définie.
  local -a settings_local_args=()
  case "$VF_SCOPE" in
    project|local) settings_local_args=(--settings-local "$TARGET_ROOT/settings.local.json") ;;
  esac
  local merge_rc=0
  if [ "${#settings_local_args[@]}" -gt 0 ]; then
    run_merger "$merger" merge "$fragment" --settings "$TARGET_ROOT/settings.json" \
      --scripts-prefix "$(scripts_prefix_for_scope)" "${settings_local_args[@]}" || merge_rc=$?
  else
    bash "$merger" merge "$fragment" --settings "$TARGET_ROOT/settings.json" \
      --scripts-prefix "$(scripts_prefix_for_scope)" || merge_rc=$?
  fi
  if [ "$merge_rc" -eq 0 ]; then
    log "  hooks mergés → $TARGET_ROOT/settings.json"
    log_local_routing
    # D-38-J (correction ciblée post-ROLL), révisé Phase 38 (T6/TD1 + D-31-16) : persiste le
    # fragment RÉELLEMENT mergé, PAR MODULE, sous TARGET_ROOT. C'est l'unique source de vérité de
    # ce qui est VRAIMENT dans settings.json à cet instant : $CACHE_DIR n'est JAMAIS rafraîchi PAR
    # CE SCRIPT — c'est l'appelant (/vibeflow-install) qui le pré-remplit AVANT chaque
    # install_module, donc AVANT backup_module lui-même. Sans cette persistance par-module,
    # backup_module lisait le fragment du cache COURANT (déjà en v2 au moment du backup de v1→v2)
    # et le rollback des hooks était un no-op silencieux — le trou de rollback que ce lot ferme.
    #
    # `vf_place_file` remplace le `cp` brut d'origine (revue Phase 38) : CE fragment n'a PAS la
    # même nature que le backup de settings.json ci-dessus (état interne du moteur, filet de
    # sécurité qui ne doit jamais être supprimé automatiquement, D-31-03 l'exclut à dessein) — il
    # est un état PAR MODULE qui doit mourir AVEC le module. Le poser en `cp` brut le rendait
    # invisible au manifeste (T6 rougissait : présent sur disque, absent du manifeste) et donc
    # ORPHELIN à `uninstall` (aucun site de désinstallation ne le retirait, D-31-16 violé en
    # silence). Router par `vf_place_file` en fait un artefact de pose comme un autre : consigné
    # dans le manifeste PAR le même appel qui écrit (D-31-01), donc retiré naturellement par
    # `_vf_uninstall_from_manifest` à la désinstallation, et prédit par le dry-run (miroir
    # ci-dessus) — sans toucher à la liste close d'exclusions D-31-03, qui n'a pas vocation à
    # couvrir cet artefact.
    vf_place_file "$fragment" "$TARGET_ROOT/.vibeflow-fragments/$mod.json"
  else
    log "  ERROR: merge hooks ÉCHOUÉ pour $mod — gouvernance NON câblée (corriger settings.json puis réinstaller)"
    return 1  # VG-3 : l'échec se propage (plus de succès silencieux sans gouvernance)
  fi
}

remove_module_hooks() {
  local mod="$1"
  # ROLL-02 (38-03) : même 2e paramètre optionnel que merge_module_hooks, même défaut — retirer
  # le fragment COURANT du cache (comportement historique) sauf chemin explicite fourni par
  # l'appelant (rollback_module retire le fragment du cache avant de réinjecter celui du backup).
  local fragment="${2:-$CACHE_DIR/$mod/hooks/hooks.json}"
  [ -f "$fragment" ] || return 0
  [ -f "$TARGET_ROOT/settings.json" ] || return 0
  local merger
  merger="$(find_hooks_merger)"
  [ -n "$merger" ] || { log "  (retrait hooks impossible — merge-hooks.sh absent)"; return 0; }
  # Même routage --settings-local que merge_module_hooks (Phase 30 tâche 4) : en mode remove,
  # merge-hooks.sh balaie les DEUX cibles quand --settings-local est fournie — sans ce miroir, une
  # désinstallation deviendrait partielle et laisserait un hook orphelin dans le settings local.
  local -a settings_local_args=()
  case "$VF_SCOPE" in
    project|local) settings_local_args=(--settings-local "$TARGET_ROOT/settings.local.json") ;;
  esac
  local remove_rc=0
  if [ "${#settings_local_args[@]}" -gt 0 ]; then
    bash "$merger" remove "$fragment" --settings "$TARGET_ROOT/settings.json" "${settings_local_args[@]}" || remove_rc=$?
  else
    bash "$merger" remove "$fragment" --settings "$TARGET_ROOT/settings.json" || remove_rc=$?
  fi
  if [ "$remove_rc" -eq 0 ]; then
    log "  hooks retirés de $TARGET_ROOT/settings.json"
  else
    log "  (retrait hooks échoué pour $mod — best-effort, nettoyer settings.json à la main)"
  fi
}

# ---------- Scripts (posés au TARGET_ROOT/scripts) ----------
# Copie les scripts d'un module (shell + Node) + le sous-dossier tests/. Extrait d'install_module
# pour être réutilisable par la resync gouvernance (update version inchangée).
copy_module_scripts() {
  local mod="$1"
  local module_dir="$CACHE_DIR/$mod"
  [ -d "$module_dir/scripts" ] || return 0
  # 31-04 : chaque `vf_place_file` court-circuite déjà en dry-run, mais ce `mkdir -p` est HORS du
  # helper — sans cette garde, un dry-run créerait quand même $TARGET_ROOT/scripts sur un lab
  # vierge (D-31-06 : « n'écrit rien du tout »).
  vf_dry_run || mkdir -p "$TARGET_ROOT/scripts"
  # Site #2 (31-03) : GARDE D'EXISTENCE CONSERVÉE — le glob triple s'expand presque toujours en
  # littéral (rares modules ayant les trois extensions), et sous `set -euo pipefail` un
  # `vf_place_file` nu dans ce corps de boucle propagerait un échec de copie improbable en abort
  # de toute l'install (cf. règle set -e × rc, 31-03-PLAN.md). La garde `[ -f "$f" ] &&` neutralise
  # le cas non-satisfait AVANT que `set -e` le voie — jamais retirée au prétexte que le helper
  # « gère déjà » l'échec : il le propage, il ne l'absorbe pas.
  # B4 (revue 31-03, D-31-13) : avant migration, `[ -f "$f" ] && cp … && chmod +x` (3 commandes,
  # `cp` MÉDIANE — exemptée d'errexit). L'appel nu au helper, réduit à 2 commandes, met désormais
  # `vf_place_file` en position FINALE : son échec avorterait tout le script sur un seul fichier
  # illisible. Tolérance restaurée EXPLICITEMENT (jamais un `|| true` muet, contrat Phase 30).
  for f in "$module_dir/scripts/"*.sh "$module_dir/scripts/"*.mjs "$module_dir/scripts/"*.js; do
    if [ -f "$f" ]; then
      vf_place_file "$f" "$TARGET_ROOT/scripts/$(basename "$f")" exec || {
        log "  copie dégradée : $TARGET_ROOT/scripts/$(basename "$f") (pose en échec)"
        VF_DEGRADED_COPIES_COUNT=$((VF_DEGRADED_COPIES_COUNT + 1))
      }
    fi
  done
  # Site #3 (31-03), même motif de garde que #2. Fichiers de DONNEES accompagnant les scripts
  # (*.txt). Sans cette boucle, un module pouvait referencer un fichier que l'engine ne posait
  # JAMAIS chez l'utilisateur : c'est exactement ce qui est arrive a `known-versions.txt`
  # (infrastructure-audit), lu par audit-infra.sh en $SCRIPTS_DIR/known-versions.txt et absent de
  # toute install. Glob volontairement borne a *.txt — assez large pour la whitelist, assez etroit
  # pour ne pas ramasser les residus (*.bak) ; les manifestes de config JSON sont poses par la
  # boucle suivante. Pas de mode exec : ce sont des donnees, pas des executables.
  for f in "$module_dir/scripts/"*.txt; do
    [ -f "$f" ] && vf_place_file "$f" "$TARGET_ROOT/scripts/$(basename "$f")"
  done
  # Site #3bis (Phase 42, D-16). Meme motif de garde que #3, glob etendu aux fichiers de DONNEES
  # JSON accompagnant les scripts (le manifeste date du gate des agents). Sans cette boucle, le
  # manifeste n'arriverait chez AUCUN utilisateur et D-03 (check-agents.sh) refuserait le gate
  # partout — meme defaut que known-versions.txt (Site #3 ci-dessus). Le glob ne ramasse ni les
  # residus *.json.bak ni les fichiers caches (dont .vibeflow-manifest-<mod>, le manifeste
  # d'INSTALLATION de l'engine — concept distinct). Pas de mode exec : ce sont des donnees, pas
  # des executables.
  for f in "$module_dir/scripts/"*.json; do
    [ -f "$f" ] && vf_place_file "$f" "$TARGET_ROOT/scripts/$(basename "$f")"
  done
  # Site #4 (31-03) : globs de FICHIERS restreints (tests/*.sh, tests/fixtures/*), PAS la pose
  # d'un répertoire entier — vf_place_tree ne s'applique pas ici (elle reproduirait la sémantique
  # de `cp -r "$src_dir/"*`, càd TOUT `$src_dir`, ce que ces deux globs précis n'atteignent
  # jamais). Grain fichier via vf_place_file, garde d'existence obligatoire (même motif que #2/#3
  # pour la garde d'EXISTENCE seulement). Correction (revue 31-03) : cette phrase était FACTUELLEMENT
  # FAUSSE au-delà de la garde d'existence — #2/#3 n'ont JAMAIS porté de `|| true`, alors que CE
  # site en portait TROIS, indépendants, avant migration (B3, D-31-13). L'appel nu au helper, en
  # position finale de chacune des deux boucles, avorterait désormais tout le script sur un seul
  # fichier illisible ; tolérance restaurée EXPLICITEMENT (jamais un `|| true` muet).
  if [ -d "$module_dir/scripts/tests" ]; then
    vf_dry_run || mkdir -p "$TARGET_ROOT/scripts/tests/fixtures"
    for f in "$module_dir/scripts/tests/"*.sh; do
      [ -f "$f" ] || continue
      vf_place_file "$f" "$TARGET_ROOT/scripts/tests/$(basename "$f")" exec || {
        log "  copie dégradée : $TARGET_ROOT/scripts/tests/$(basename "$f") (pose en échec)"
        VF_DEGRADED_COPIES_COUNT=$((VF_DEGRADED_COPIES_COUNT + 1))
      }
    done
    for f in "$module_dir/scripts/tests/fixtures/"*; do
      [ -f "$f" ] || continue
      vf_place_file "$f" "$TARGET_ROOT/scripts/tests/fixtures/$(basename "$f")" || {
        log "  copie dégradée : $TARGET_ROOT/scripts/tests/fixtures/$(basename "$f") (pose en échec)"
        VF_DEGRADED_COPIES_COUNT=$((VF_DEGRADED_COPIES_COUNT + 1))
      }
    done
  fi
  log "  copied scripts/ → $TARGET_ROOT/scripts/"
}

# Resync gouvernance légère (Fix B) : re-pose les scripts + re-merge les hooks d'un module SANS
# backup ni re-copie complète. Appelée quand la version est INCHANGÉE — rend /vf-update
# auto-réparateur si un hooks.json a dérivé (nouveau hook posé sans bump de VERSION du module).
# Idempotent : merge-hooks dédup par basename, la copie de scripts écrase à l'identique.
# seed_module_registres : si le module fournit seed-registres.sh, instancier les registres canon
# manquants. Fonction plutôt qu'appel inline parce qu'elle a DEUX appelants (install_module et
# sync_module_governance) : c'est ce qui rend la mémoire transparente à l'update, y compris quand la
# version du module n'a pas bougé — le chemin « déjà à jour » ne repasse jamais par install_module.
# Sans ce second appel, un lab configuré avant cette version n'aurait ses registres qu'au prochain
# bump de consolidator, soit jamais si celui-ci n'évolue plus.
seed_module_registres() {
  local mod="$1"
  local seeder="$TARGET_ROOT/scripts/seed-registres.sh"
  [ -f "$CACHE_DIR/$mod/scripts/seed-registres.sh" ] || return 0
  if vf_dry_run; then
    # 31-04 (piège de garde, D-31-04) : [ -f "$seeder" ] est une garde DESTINATION, fausse sur
    # un lab vierge en dry-run — la garde côté SOURCE ci-dessus a déjà tranché. Régime C : effet
    # annoncé, non énuméré, sous-processus NON appelé.
    vf_declare_write "~" "$TARGET_ROOT/memory" "effet de seed-registres.sh, contenu non énuméré"
    return 0
  fi
  [ -f "$seeder" ] || return 0
  if bash "$seeder" --quiet >/dev/null; then
    log "  registres mémoire vérifiés/instanciés → seed-registres.sh"
    # Site #18 (31-03) : régime C (D-31-04). Verbe ~ : no-op sur le manifeste (D-31-03, contenu
    # vivant du lab), no-op aussi hors cycle (appelée depuis install_module ET
    # sync_module_governance).
    vf_declare_write "~" "$TARGET_ROOT/memory" "effet de seed-registres.sh, contenu non énuméré"
  else
    log "  (registres mémoire non instanciés — best-effort, voir seed-registres.sh)"
  fi
}

sync_module_governance() {
  local mod="$1"
  # D-31-14 : cette fonction n'ouvre JAMAIS de cycle manifeste (pas de vf_manifest_reset) — sûr
  # par construction (vf_manifest_flush ÉCRASE au lieu de fusionner, un cycle ici TRONQUERAIT le
  # manifeste complet au sous-ensemble que ce resync touche), mais chaque pose qui en résulte est
  # un no-op SILENCIEUX côté manifeste (vf_record, cf. commentaire). Compteur remis à 0 ICI,
  # rapporté en UNE ligne par module en fin de fonction — jamais une ligne par chemin (sur 17
  # modules, `update --all` en produirait des dizaines, un signal qui spamme cesse d'être lu).
  #
  # F-02 (correction ciblée 31-04) : poser VF_MANIFEST_MOD SANS ouvrir de cycle — exactement ce
  # que fait déjà la branche dry-run de vf_manifest_reset elle-même (VF_MANIFEST_TMP y reste
  # vide, donc AUCUN accumulateur/répertoire créé, D-31-14 intact). Sans ce set, vf_declare_write
  # ignore le module courant sur ce chemin et le suffixe `(<module> <version>)` du verbe + tombe à
  # `( —)` sur TOUTES les lignes de `update --dry-run` version inchangée (défaut de FORMAT, aucune
  # écriture en jeu) — remis à vide en sortie pour ne rien laisser fuiter vers un appelant suivant.
  if vf_dry_run; then
    VF_MANIFEST_MOD="$mod"
  fi
  # #166 : la resync à version égale écrase scripts, données et tests du lab — même détection que
  # l'install, en pose réelle comme en --dry-run ; une session par module, aucun état hérité.
  vf_lp_begin "$mod" sync
  VF_NOCYCLE_COUNT=0
  # Chemin « version inchangée » (D-04) : sans cet appel, un lab déjà à jour n'obtiendrait JAMAIS
  # la lib de portabilité — idempotent au sein du même processus (VF_ENGINE_LIB_COPIED).
  copy_engine_lib
  # Miroir (correction ciblée jointure 38) : même nécessité que copy_engine_lib ci-dessus, pour la
  # table de dispatch runtime-aware (RUNT-01).
  copy_runtime_dispatch
  copy_module_scripts "$mod"
  merge_module_hooks "$mod"
  # Ordre imposé : le seeder est posé par copy_module_scripts juste au-dessus. L'appeler avant
  # rendrait le resync inerte sur un lab où le script n'a jamais été installé — exactement le cas
  # qu'on cherche à rattraper.
  seed_module_registres "$mod"
  vf_lp_end   # #166 : les empreintes des fichiers reposés par la resync sont mises à jour
  if [ "$VF_NOCYCLE_COUNT" -gt 0 ]; then
    log "  $VF_NOCYCLE_COUNT chemin(s) posé(s) hors cycle manifeste, non consigné(s)"
  fi
  # F-02 : referme le contexte de dry-run posé en tête, jamais laissé fuiter vers l'appel suivant
  # (update --all itère sync_module_governance module par module, chacun avec son propre mod).
  if vf_dry_run; then
    VF_MANIFEST_MOD=""
  fi
}

# ---------- Baseline obligatoire (INST-02a) ----------
# Un module module.json avec "mandatory": true est un INVARIANT du lab (aujourd'hui : conductor,
# le socle de gouvernance, et consolidator, le socle de mémoire). Data-driven, AUCUN nom de module
# en dur — la liste sort des manifestes présents dans le cache.
module_is_mandatory() {
  local mod="$1"
  local mj="$CACHE_DIR/$mod/module.json"
  [ -f "$mj" ] || return 1
  grep -Eq '"mandatory"[[:space:]]*:[[:space:]]*true' "$mj"
}

# ensure_mandatory_baseline : garantit que tout module `mandatory` est présent dans le lab.
# Corrige la lacune où `update --all` n'itère que sur le registre : un module mandatory publié
# APRÈS la config d'un lab (ex. conductor arrivé en v2.7.0) n'y atterrissait jamais — donc ni ses
# scripts ni ses hooks (bandeau de mise à jour). Installe la fermeture transitive des manquants.
ensure_mandatory_baseline() {
  require_cache
  local mod m
  for mod in $(list_available_modules); do
    module_is_mandatory "$mod" || continue
    [ "$(module_version_installed "$mod")" = "—" ] || continue
    log "Baseline (INST-02a) : module obligatoire '$mod' absent du lab → installation"
    while IFS= read -r m; do
      m="${m%$'\r'}"   # ceinture ADR-054 : jamais de nom de module \r-suffixé (résolveur sous jq Windows)
      [ -n "$m" ] || continue
      [ "$(module_version_installed "$m")" = "—" ] && install_module "$m"
    done < <(resolve_closure "$mod")
  done
}

# ---------- Modules retirés (convergence, CONS-01) ----------
# Un module supprimé du parc (ex. feature-dev-gates, fusionné dans software-architecture) laisse des
# artefacts ORPHELINS dans les labs qui l'avaient installé. HISTORIQUEMENT, uninstall_module lisait
# les artefacts DEPUIS le cache — absent pour un module retiré — donc le nettoyage s'appuyait sur un
# manifeste EN DUR : _internal/retired-modules.txt (format `module:artefact` relatif à TARGET_ROOT,
# une ligne/artefact ; `#` = commentaire).
#
# Depuis 31-07 (D-31-09), uninstall_module lit d'abord le manifeste DE POSE (.vibeflow-manifest-<mod>,
# 31-05) — un module dont le manifeste est encore lisible est désinstallable même disparu du cache.
# CE fichier-ci (retired-modules.txt) reste en place pour le parc PRÉ-Phase-31 (labs installés avant
# que le manifeste existe, où il n'y a donc rien à lire) et POUR LA MÉMOIRE des modules déjà retirés
# du catalogue — mais il CESSE DE GROSSIR : plus aucun nouveau module retiré n'a besoin d'y être
# ajouté, le manifeste couvre désormais le cas général. Idempotent : ne retire que ce qui existe
# encore. Appelé à `update --all`.
find_retired_manifest() {
  local c
  c="$CACHE_DIR/_internal/retired-modules.txt"; [ -f "$c" ] && { echo "$c"; return 0; }
  c="$(dirname "$0")/retired-modules.txt"; [ -f "$c" ] && { echo "$c"; return 0; }
  echo ""
}

cleanup_retired_modules() {
  local manifest
  manifest="$(find_retired_manifest)"
  [ -n "$manifest" ] || return 0
  local line mod artifact target in_registry
  while IFS= read -r line; do
    case "$line" in ''|\#*) continue ;; esac
    mod="${line%%:*}"
    artifact="${line#*:}"
    [ -n "$mod" ] && [ -n "$artifact" ] || continue
    target="$TARGET_ROOT/$artifact"
    in_registry="no"
    [ "$(module_version_installed "$mod")" = "—" ] || in_registry="yes"
    # Rien à faire si ni artefact orphelin ni entrée de registre pour ce module.
    if [ ! -e "$target" ] && [ "$in_registry" = "no" ]; then
      continue
    fi
    log "Module retiré '$mod' détecté dans ce lab → nettoyage (convergence)"
    # Site #5 (31-03) : annonce AVANT le rm -rf existant (verbe -, no-op sur le manifeste
    # aujourd'hui — vf_declare_write ne consigne que le verbe +, D-31-02).
    vf_declare_write - "$target"
    if ! vf_dry_run; then
      [ -e "$target" ] && rm -rf "$target" && log "  removed $target"
      [ "$in_registry" = "yes" ] && mark_uninstalled "$mod"
    fi
  done < "$manifest"
}

# ---------- Install ----------
install_module() {
  local mod="$1"
  require_cache

  local module_dir="$CACHE_DIR/$mod"
  [ -d "$module_dir" ] || err "Module $mod introuvable dans $CACHE_DIR"

  vf_manifest_reset "$mod"

  local version
  version=$(module_version_available "$mod")
  log "Installation $mod $version (scope=$VF_SCOPE → $TARGET_ROOT)..."

  # Lib de portabilité (contrat PR #29, D-04) : posée une fois par exécution, avant le traitement
  # du module — idempotent au sein du même processus (VF_ENGINE_LIB_COPIED), donc sans coût
  # supplémentaire réel sur une boucle `install --all`/`--with-deps`.
  copy_engine_lib
  # Miroir (correction ciblée jointure 38) : table de dispatch runtime-aware (RUNT-01).
  copy_runtime_dispatch
  # Marqueur de cible (TGT-04) : referme le trou pour la cascade documentaire vf-update/SKILL.md
  # (<S>/<S-moteur>), qui résout par POSITION LITTÉRALE et resterait aveugle à un --target custom
  # sans ce fichier.
  write_target_marker

  # Backup if existing install
  local installed
  installed=$(module_version_installed "$mod")
  if [ "$installed" != "—" ]; then
    log "  Module déjà installé ($installed). Backup avant overwrite..."
    backup_module "$mod"
  fi

  # Type 1 — Single-skill module : SKILL.md at module root
  if [ -f "$module_dir/SKILL.md" ]; then
    vf_place_file "$module_dir/SKILL.md" "$TARGET_ROOT/skills/$mod/SKILL.md"
    log "  copied SKILL.md → $TARGET_ROOT/skills/$mod/"
  fi

  # Type 2 — Multi-skills module : skills/<name>/SKILL.md (e.g., skill-creator with 2 nested skills)
  # Site #6 (31-03) : cp -r d'un répertoire réel → vf_place_tree (grain fichier, D-31-02).
  if [ -d "$module_dir/skills" ]; then
    for skill_dir in "$module_dir/skills/"*/; do
      [ -d "$skill_dir" ] || continue
      skill_name=$(basename "$skill_dir")
      vf_place_tree "$skill_dir" "$TARGET_ROOT/skills/$skill_name"
      log "  copied nested skill → $TARGET_ROOT/skills/$skill_name/"
    done
  fi

  # Type 3 — Agent module : AGENT.md → $TARGET_ROOT/agents/<mod>.md
  # Site #7 (31-03) : cp fichier unique → vf_place_file.
  if [ -f "$module_dir/AGENT.md" ]; then
    vf_place_file "$module_dir/AGENT.md" "$TARGET_ROOT/agents/${mod}.md"
    log "  copied AGENT.md → $TARGET_ROOT/agents/${mod}.md"
  fi

  # Type 3b — Multi-agents module : agents/<name>.md → $TARGET_ROOT/agents/<name>.md (chacun)
  # Symétrique du multi-skills (skills/<name>/). Un module peut livrer plusieurs agents.
  # Site #8 (31-03) : cp par fichier dans la boucle existante → vf_place_file.
  if [ -d "$module_dir/agents" ]; then
    for agent_md in "$module_dir/agents/"*.md; do
      [ -f "$agent_md" ] || continue
      vf_place_file "$agent_md" "$TARGET_ROOT/agents/$(basename "$agent_md")"
      log "  copied agent → $TARGET_ROOT/agents/$(basename "$agent_md")"
    done
  fi

  # Type 4 — Doc-only module : content/ → docs/<mod>/
  # EXCEPTION scope : la doc reste relative au cwd PROJET (ce n'est pas du .claude),
  # donc PAS rebasée sur TARGET_ROOT même en scope user.
  # Site #9 (31-03) : vf_place_tree ANNONCÉ mais `vf_rel_to_target` échoue (hors TARGET_ROOT) —
  # vf_record s'abstient donc lui-même de toute consignation. C'est l'asymétrie VOULUE de
  # D-31-03 : présent au plan --dry-run (31-04), absent du manifeste — jamais un oubli.
  if [ -d "$module_dir/content" ]; then
    local doc_target="docs/$mod"
    vf_place_tree "$module_dir/content" "$doc_target"
    log "  copied content/ → $doc_target/ (doc module, hors TARGET_ROOT)"
  fi

  # Type 5 — Rules : rules/*.md → $TARGET_ROOT/rules/
  # Deux régimes selon le frontmatter : AVEC `paths:` → chargée à la lecture d'un fichier
  # correspondant (auto-scopée, Tier 2) ; SANS `paths:` → chargée inconditionnellement au
  # lancement, à la priorité de CLAUDE.md (globale, Tier 1). Voir patterns/05-regles.md.
  # Site #10 (31-03) : glob de fichiers, pas un répertoire entier — grain fichier exigé par
  # D-31-02, boucle avec garde d'existence (le module peut n'avoir aucun rules/*.md).
  if [ -d "$module_dir/rules" ]; then
    vf_dry_run || mkdir -p "$TARGET_ROOT/rules"
    # B2 (revue 31-03, D-31-13) : avant migration, `cp … 2>/dev/null || true`. L'appel nu au
    # helper, dernière commande de la boucle, avorterait désormais tout le script sur un seul
    # fichier illisible sous `set -e`. Tolérance restaurée EXPLICITEMENT (jamais un `|| true`
    # muet, contrat Phase 30 : 0 = silence).
    for f in "$module_dir/rules/"*.md; do
      [ -f "$f" ] || continue
      vf_place_file "$f" "$TARGET_ROOT/rules/$(basename "$f")" || {
        log "  copie dégradée : $TARGET_ROOT/rules/$(basename "$f") (pose en échec)"
        VF_DEGRADED_COPIES_COUNT=$((VF_DEGRADED_COPIES_COUNT + 1))
      }
    done
    log "  copied rules/ → $TARGET_ROOT/rules/"
  fi

  # References folder at module root (companion to root SKILL.md)
  # Site #11 (31-03) : cp -r d'un répertoire réel → vf_place_tree.
  if [ -d "$module_dir/references" ] && [ -f "$module_dir/SKILL.md" ]; then
    vf_place_tree "$module_dir/references" "$TARGET_ROOT/skills/$mod/references"
    log "  copied references/ → $TARGET_ROOT/skills/$mod/references/"
  fi

  # References folder for AGENT modules (D7) : un module agent (AGENT.md ou agents/ sans SKILL.md
  # racine) embarque ses references sous $TARGET_ROOT/agents/<mod>-references/ (chargées on-demand).
  # Site #12 (31-03) : cp -r d'un répertoire réel → vf_place_tree.
  if [ -d "$module_dir/references" ] && { [ -f "$module_dir/AGENT.md" ] || [ -d "$module_dir/agents" ]; } && [ ! -f "$module_dir/SKILL.md" ]; then
    vf_place_tree "$module_dir/references" "$TARGET_ROOT/agents/${mod}-references"
    log "  copied references/ → $TARGET_ROOT/agents/${mod}-references/"
  fi

  # Config folder at module root (companion to root SKILL.md) : templates de config projet.
  # Posé sous le dossier skill du module ; l'utilisateur copie le .example.json vers son projet.
  # Site #13 (31-03) : cp -r d'un répertoire réel → vf_place_tree.
  if [ -d "$module_dir/config" ] && [ -f "$module_dir/SKILL.md" ]; then
    vf_place_tree "$module_dir/config" "$TARGET_ROOT/skills/$mod/config"
    log "  copied config/ → $TARGET_ROOT/skills/$mod/config/"
  fi

  # Scripts (top-level + tests subdir) : shell (.sh) et Node (.mjs/.js).
  copy_module_scripts "$mod"

  # Hook post-install (IDX-02 / D7) : si le module fournit build-gsd-index.sh, régénérer
  # l'index factuel in-place dans le dossier references agent. Best-effort : ne JAMAIS
  # faire échouer l'install si GSD est absent (l'index sera régénéré plus tard).
  if [ -f "$module_dir/scripts/build-gsd-index.sh" ]; then
    if vf_dry_run; then
      # 31-04 (piège de garde, D-31-04) : la garde DESTINATION [ -f "$TARGET_ROOT/scripts/…" ]
      # serait FAUSSE sur un lab vierge en dry-run (copy_module_scripts, qui pose ce script,
      # est neutralisée) alors qu'elle sera VRAIE à la pose réelle — un plan qui la garderait
      # tairait une écriture que la pose fait. Garde basculée côté SOURCE (déjà vérifiée
      # ci-dessus) ; la destination est considérée PLANIFIÉE, jamais lue sur disque. Régime A
      # (D-31-04) : sortie prédite exactement, sous-processus NON appelé.
      vf_declare_write + "$TARGET_ROOT/agents/${mod}-references/gsd-skills-index.md"
    elif [ -f "$TARGET_ROOT/scripts/build-gsd-index.sh" ]; then
      if VF_INDEX_OUT="$TARGET_ROOT/agents/${mod}-references/gsd-skills-index.md" \
         bash "$TARGET_ROOT/scripts/build-gsd-index.sh" >/dev/null 2>&1; then
        log "  index régénéré → $TARGET_ROOT/agents/${mod}-references/gsd-skills-index.md"
        # Site #14 (31-03) : régime A (D-31-04) — sortie prédite exactement. Annoncée seulement
        # au SUCCÈS (le fichier existe réellement).
        vf_declare_write + "$TARGET_ROOT/agents/${mod}-references/gsd-skills-index.md"
      else
        log "  (index non régénéré — GSD absent, best-effort)"
      fi
    fi
  fi

  # Hook post-install (IDX-02 / D7 / D-07) : second générateur, STRICTEMENT symétrique du premier
  # — table des capabilities par point de hook du moteur. Volontairement NON fusionné avec l'appel
  # ci-dessus en boucle générique : le premier est stabilisé depuis la Phase 1, et le refactorer
  # élargirait le périmètre à un fichier d'engine partagé par tous les modules, sans bénéfice.
  # Best-effort de la même façon : un moteur GSD absent au moment de l'install DÉGRADE (une ligne
  # de journal), il n'ampute jamais l'install d'un module.
  if [ -f "$module_dir/scripts/build-gsd-capabilities-index.sh" ]; then
    if vf_dry_run; then
      # 31-04 : même piège de garde et même bascule côté SOURCE que le générateur d'index
      # jumeau ci-dessus.
      vf_declare_write + "$TARGET_ROOT/agents/${mod}-references/gsd-capabilities-index.md"
    elif [ -f "$TARGET_ROOT/scripts/build-gsd-capabilities-index.sh" ]; then
      if VF_CAPS_INDEX_OUT="$TARGET_ROOT/agents/${mod}-references/gsd-capabilities-index.md" \
         bash "$TARGET_ROOT/scripts/build-gsd-capabilities-index.sh" >/dev/null 2>&1; then
        log "  index capabilities régénéré → $TARGET_ROOT/agents/${mod}-references/gsd-capabilities-index.md"
        # Site #15 (31-03), symétrique du #14 — régime A (D-31-04).
        vf_declare_write + "$TARGET_ROOT/agents/${mod}-references/gsd-capabilities-index.md"
      else
        log "  (index capabilities non régénéré — moteur GSD absent, best-effort)"
      fi
    fi
  fi

  # Hook post-install (D-03a, quick 260810-fh3) : troisième hook nommé, STRICTEMENT symétrique de
  # ses deux jumeaux ci-dessus (build-gsd-index.sh / build-gsd-capabilities-index.sh) — donc PAS de
  # refactoring en boucle générique (même motif que le commentaire du second hook : le premier est
  # stabilisé depuis la Phase 1, généraliser élargirait le périmètre à un fichier d'engine partagé
  # par tous les modules, sans bénéfice). Ce hook ne doit JAMAIS amputer l'install d'un module
  # (D-03a) : une chaîne d'outils design absente DÉGRADE (une ligne de journal), elle ne casse rien.
  # VF_SCOPE est HÉRITÉ de l'export de tête de ce script (ligne ~78) — rien à passer explicitement.
  #
  # `--quiet` SANS `2>&1` — et c'est le point entier du hook : le script parle sur stderr, ses
  # lignes de routine sont supprimées par --quiet, mais ses ANOMALIES (plugin absent ou désactivé,
  # geste réellement exécuté, étape manuelle quand l'auto-install n'a pas pu aboutir) doivent
  # traverser jusqu'au journal de l'install. Avaler stderr ici rejouerait, un cran plus loin, la
  # dégradation silencieuse que ce hook existe pour fermer. Seul stdout part au trou (le script
  # n'y écrit rien — garde de forme contre une future régression).
  if [ -f "$module_dir/scripts/ensure-design-deps.sh" ]; then
    if vf_dry_run; then
      # 31-04 : même piège de garde que les deux générateurs d'index ci-dessus, côté régime C
      # (D-31-04) cette fois — effet annoncé, non énuméré, sous-processus NON appelé.
      vf_declare_write "~" "$TARGET_ROOT/scripts" "effet de ensure-design-deps.sh, contenu non énuméré"
    elif [ -f "$TARGET_ROOT/scripts/ensure-design-deps.sh" ]; then
      if bash "$TARGET_ROOT/scripts/ensure-design-deps.sh" --quiet >/dev/null; then
        log "  chaîne d'outils design vérifiée/corrigée → ensure-design-deps.sh"
        # Site #17 (31-03) : régime C (D-31-04) — effet annoncé, non énuméré. Honnête sur sa
        # propre limite (le script peut avoir touché divers fichiers sous scripts/, non listés).
        vf_declare_write "~" "$TARGET_ROOT/scripts" "effet de ensure-design-deps.sh, contenu non énuméré"
      else
        log "  (chaîne d'outils design non vérifiée — best-effort, voir ensure-design-deps.sh)"
      fi
    fi
  fi

  # Hook post-install (mémoire) : quatrième hook nommé, même patron que ses trois jumeaux ci-dessus
  # — donc PAS de refactoring en boucle générique (cf. le commentaire du second hook). Instancie les
  # registres canoniques depuis les gabarits du module. Sans lui, `consolidator` s'installait entier
  # mais posait ses gabarits sans jamais les instancier : `.claude/memory/` n'existait pas et le lab
  # échouait son propre gate mémoire (mesuré 2026-08-15, cf. en-tête de seed-registres.sh).
  #
  # Best-effort de la même façon : le code retour est IGNORÉ, une mémoire non instanciée DÉGRADE
  # (une ligne de journal), elle n'ampute jamais l'install. Le script est non destructif et
  # idempotent — il ne sait que créer ce qui manque —, ce qui le rend sûr à rejouer ici à chaque
  # install ET dans sync_module_governance à chaque update.
  #
  # `--quiet` SANS `2>&1`, même raison que le hook design : les lignes de routine sont supprimées,
  # mais les anomalies (gabarits introuvables, création impossible) doivent traverser jusqu'au
  # journal — les avaler rejouerait la dégradation silencieuse que ce hook existe pour fermer.
  seed_module_registres "$mod"

  # Commande d'incarnation (ADR-042) : tout agent posé devient invocable nativement via `/<mod>`
  # dans la fenêtre principale. Après la copie des scripts ci-dessus, le générateur est dispo.
  if [ -f "$module_dir/AGENT.md" ]; then
    generate_agent_command_for "$mod"
  fi

  # Injection MCP dérivée du lab (ADR-051) : si ce module a posé des agents, injecter dans les
  # agents flaggés vf-mcp-consumer (allowlist large) ET vf-mcp-tools (allowlist nommée, D-Q3) les
  # serveurs MCP que le lab déclare dans l'UNION de son scope projet (./.mcp.json) et de son scope
  # global (~/.claude.json, ADR-051-B). Le balayage est filtré par ces deux clés → les agents
  # planif/revue/audit qui n'en portent aucune restent inchangés.
  if [ -f "$module_dir/AGENT.md" ] || [ -d "$module_dir/agents" ]; then
    vf_lp_snap_agents      # #166 : l'injecteur réécrit TOUS les agents du lab — leurs empreintes suivent
    inject_lab_mcp_into_agents
    vf_lp_refresh_agents
  fi

  # Hooks de gouvernance (ADR-043) : fragment hooks/hooks.json → mergé dans settings.json.
  merge_module_hooks "$mod"

  # SCOPE-04 : en scope local seulement, ajouter les chemins installés au ./.gitignore.
  gitignore_add_paths "$mod"

  vf_manifest_flush

  mark_installed "$mod" "$version"
  # Compte rendu de fin de pose (D-31-11 point 4) : accumulé par vf_note_degraded_copy et par le
  # garde du trou de silence de vf_place_tree pendant la pose ci-dessus — aux côtés de la ligne de
  # succès existante, jamais à sa place (la pose n'échoue pas sur une copie dégradée).
  if [ "$VF_DEGRADED_COPIES_COUNT" -gt 0 ]; then
    log "  ⚠ $VF_DEGRADED_COPIES_COUNT copie(s) dégradée(s) détectée(s) pendant la pose (voir ci-dessus)"
  fi
  log "✓ $mod $version installé"

  # Bannière de fidélité (FIDE-02, 38-01) : APRÈS la ligne de succès — la pose doit être
  # terminée avant qu'on rapporte sur elle. Best-effort, silence total si le gate ou l'artefact
  # sont absents (cf. report_artifact_fidelity).
  report_artifact_fidelity "$mod" "$module_dir"
  # Adaptateur Codex (ADPT-02/ADPT-03, 38-05) : symétrique, juste après — best-effort, silence
  # total si runtime non-codex/adaptateur absent (cf. register_codex_agent_if_applicable).
  register_codex_agent_if_applicable "$mod" "$module_dir"
  # Écriture du registre de runtime (CODEX-B6, 38-07) : DOIT précéder le bloc coexistence-report
  # ci-dessous — sans cette écriture, `--coexistence-report` lit un registre jamais alimenté par
  # le chemin d'install réel (grep -c 'coexistence' = 0 mesuré le 2026-08-29). Best-effort,
  # silence total si runtime non-codex/registre absent (cf. record_codex_runtime_if_applicable).
  record_codex_runtime_if_applicable "$mod" "$module_dir"
  # use_worktrees=false auto sur lab à racine non-git (#4734 amont) : cf. disable_worktrees_if_root_not_git.
  disable_worktrees_if_root_not_git
  # .worktreeinclude du lab (SOBR-03) : hooks et scripts recopiés dans les worktrees d'agent — cf. ensure_worktreeinclude_entries.
  ensure_worktreeinclude_entries
  # Coexistence sans hooks (MIGR-05, 38-06) : MÊME gate, AU MÊME endroit qu'au `status` (juste
  # après la bannière [fidelity]) — un opérateur qui installe voit la coexistence déclarée sans
  # second rapport séparé. Best-effort, silence si le gate/registre sont absents.
  if ! vf_dry_run; then
    local coex_gate_install
    coex_gate_install="$(find_fidelity_gate)"
    if [ -n "$coex_gate_install" ]; then
      bash "$coex_gate_install" --coexistence-report 2>/dev/null || true
    fi
  fi
}

# ---------- Backup / Rollback ----------
backup_module() {
  local mod="$1"
  local ts
  ts=$(date +%Y%m%d-%H%M%S)
  local bdir="$BACKUP_DIR/$mod-$ts"
  if vf_dry_run; then
    vf_declare_write + "$bdir"
    return 0
  fi
  mkdir -p "$bdir"
  # Site #20 (31-03) : les cp/cp -r existants restent INTENTIONNELLEMENT bruts — copies de
  # sauvegarde vers .backups/**, exclues du manifeste par D-31-03 (le contenu d'un backup n'est
  # pas un artefact de pose). No-op silencieux si appelée hors cycle (uninstall_module n'ouvre
  # pas de cycle manifeste). Mi1 (revue 31-03) : annonce déplacée en FIN de fonction, après les
  # copies réelles — patron `vf_place_file` (D-31-01), jamais avant l'écriture.
  [ -d "$TARGET_ROOT/skills/$mod" ] && cp -r "$TARGET_ROOT/skills/$mod" "$bdir/skills"
  # Agent module : AGENT.md installé + son dossier references (D7)
  [ -f "$TARGET_ROOT/agents/${mod}.md" ] && { mkdir -p "$bdir/agents"; cp "$TARGET_ROOT/agents/${mod}.md" "$bdir/agents/"; }
  [ -d "$TARGET_ROOT/agents/${mod}-references" ] && cp -r "$TARGET_ROOT/agents/${mod}-references" "$bdir/agent-references"
  # Scripts (les scripts du module sont mélangés avec les autres — backup uniquement les nommés dans le module)
  if [ -d "$CACHE_DIR/$mod/scripts" ]; then
    mkdir -p "$bdir/scripts"
    for f in "$CACHE_DIR/$mod/scripts/"*.sh; do
      name=$(basename "$f")
      [ -f "$TARGET_ROOT/scripts/$name" ] && cp "$TARGET_ROOT/scripts/$name" "$bdir/scripts/"
    done
  fi
  # ROLL-03 (38-03) : capture de la version installée AU MOMENT du backup — jamais devinée à la
  # restauration. Grep+cut sur l'entrée exacte du registre (même format que module_version_installed
  # ci-dessus), jamais un format neuf. Registre absent ou entrée absente (1er install jamais
  # backuppé avant) → .version absent, rollback_module traite ce cas sans version devinée.
  if [ -f "$INSTALLED_REGISTRY" ]; then
    local captured_version
    captured_version=$(strip_final_cr < "$INSTALLED_REGISTRY" | grep "^$mod=" 2>/dev/null | cut -d= -f2 || true)
    [ -n "$captured_version" ] && printf '%s' "$captured_version" > "$bdir/.version"
  fi
  # ROLL-01 (38-03), corrigé D-38-J (correction ciblée post-ROLL) : hooks — la source n'est PLUS
  # $CACHE_DIR/$mod/hooks/hooks.json. $CACHE_DIR n'est JAMAIS rafraîchi par ce script : c'est
  # l'appelant (/vibeflow-install) qui le pré-remplit AVANT install_module, donc AVANT CE backup —
  # au moment où backup_module tourne, le cache porte déjà le fragment de la VERSION CIBLE (v2),
  # jamais celui réellement mergé dans settings.json (v1). La seule source de vérité de « ce qui
  # est VRAIMENT dans settings.json à cet instant » est le fragment persisté PAR MODULE que
  # merge_module_hooks écrit après CHAQUE merge réussi (voir plus haut dans ce fichier).
  if [ -f "$TARGET_ROOT/.vibeflow-fragments/$mod.json" ]; then
    mkdir -p "$bdir/hooks"
    cp "$TARGET_ROOT/.vibeflow-fragments/$mod.json" "$bdir/hooks/hooks.json"
  elif [ -f "$CACHE_DIR/$mod/hooks/hooks.json" ]; then
    # Condition 4 (rétro-compatibilité, digest de mission D-38-J) : le module utilise des hooks
    # (fragment présent dans le cache courant) mais AUCUN fragment persisté n'existe encore sous
    # TARGET_ROOT — cas d'un lab installé AVANT cette persistance par-module, qui n'a jamais eu ce
    # fichier écrit. Le rollback des hooks sera un no-op pour CE backup : DIT explicitement,
    # jamais tu — c'est le gate de fidélité appliqué à notre propre rollback (ne pas restaurer est
    # acceptable, ne pas le dire ne l'est pas).
    log "  ⚠ fragment hooks non restaurable pour $mod : .vibeflow-fragments/$mod.json absent (lab installé avant la persistance par-module) — le rollback des hooks sera un no-op pour ce backup ; réinstaller régénère le fragment"
  fi
  # #166 : les empreintes de pose décrivent le lab TEL QU'IL EST avant l'écrasement — le rollback les
  # restaure avec les fichiers (la preuve de réversibilité de verify-runtime-reversibility.sh compare des
  # ensembles de fichiers : un fichier d'empreintes présent avant, absent après, la rougit).
  if [ -f "$(vf_sha_path "$mod")" ] && ! cp -p "$(vf_sha_path "$mod")" "$bdir/.vibeflow-sha256" 2>/dev/null; then
    rm -f "$bdir/.vibeflow-sha256" 2>/dev/null || true
    log "  [local-patches] $mod : empreintes non sauvegardées (illisibles) — le rollback ne les restituera pas"
  fi
  vf_declare_write + "$bdir"
  log "  backup → $bdir"
}

# D-38-K (correction ciblée post-ROLL, condition B OBLIGATOIRE) : handler du `trap ERR` de
# rollback_module. Réutilise `mark_installed` (pas une 2e écriture du registre) avec un format de
# version délibérément non-numérique — `INCONSISTENT:<étape>:<version_cible>` — reconnu par
# `show_status` (grep "^$mod=" | cut -d= -f2 rend cette chaîne telle quelle, aucun `=` interne).
# Le doute ne se tait jamais (même doctrine que D-31-07 côté manifeste) : un état mixte qui ne le
# DIT pas au registre est le mensonge que ce lot ferme.
_vf_rollback_mark_inconsistent() {
  local mod="$1" step="$2" target_version="$3"
  log "✗ ERREUR pendant le rollback de $mod à l'étape '$step' — état INCOHÉRENT (restauration partielle)"
  mark_installed "$mod" "INCONSISTENT:$step:$target_version"
  log "  registre → $mod=INCONSISTENT:$step:$target_version"
  log "  réparer : relancer 'rollback $mod' (retente la restauration complète depuis le même backup), ou 'install $mod' pour repartir d'une pose propre"
}

rollback_module() {
  # 31-03 (D-31-09) : non migré vers le socle manifeste — restaure DEPUIS un backup, ce n'est
  # pas une pose de module (rien à consigner). --dry-run fonctionne depuis ce lot (ROLL-05,
  # 38-03) ; la non-migration vers le socle manifeste reste inchangée sur ce point précis.
  local mod="$1"
  # Find latest backup — glob ANCRÉ sur le format exact du suffixe horodatage écrit par
  # backup_module (`date +%Y%m%d-%H%M%S`, ligne ~1660) : 8 chiffres, tiret, 6 chiffres, puis
  # FILTRÉ (38-03, ROLL-04) pour exclure les répertoires `$mod-<ts>-removed` écrits par
  # vf_converge_apply (motif exact ligne ~2029). Sans ce filtre, `ls -1dt` triait un `-removed`
  # récent en tête, qui ne porte aucun sous-dossier skills/agents/scripts/hooks — le `rm -rf`
  # n'était alors jamais atteint et la fonction loggait quand même `✓ rollback OK` sur zéro
  # action réelle (le défaut mesuré au cadrage 38-CONTEXT.md lignes 216-234).
  #
  # 38-CORR (revue post-ROLL) : un glob `"$mod"-*` NON ancré matche aussi les backups d'un AUTRE
  # module dont le nom commence par le même préfixe — cas réel de ce dépôt, `plugin/mobile-test/`
  # et `plugin/mobile-test-team/` coexistent. `rollback mobile-test` sélectionnait alors (via
  # `ls -1dt`, tri par mtime) le backup le plus récent de `mobile-test-team-*` si celui-ci était
  # postérieur — mauvais module restauré, silencieusement. Le glob ci-dessous exige que le
  # caractère qui suit `$mod-` soit un CHIFFRE (`[0-9]*`, début de l'horodatage `date
  # +%Y%m%d-%H%M%S` écrit par backup_module) : un nom de module qui continue par du texte
  # (`-team-...`) ne peut plus matcher. Le filtre `-removed$` reste nécessaire après ce
  # resserrement — `mobile-test-20260228-999999-removed` commence bien par un chiffre.
  local -a candidates=()
  while IFS= read -r c; do
    [ -n "$c" ] && candidates+=("$c")
  done < <(ls -1dt "$BACKUP_DIR/$mod"-[0-9]* 2>/dev/null | grep -v -- '-removed$' || true)
  local latest="${candidates[0]:-}"
  [ -z "$latest" ] && err "Aucun backup restaurable pour $mod dans $BACKUP_DIR (aucun backup, ou uniquement des répertoires de convergence -removed sans contenu restaurable)"

  # Aucun des 4 types restaurables présent → même échec bruyant, jamais un OK sur zéro action.
  if [ ! -d "$latest/skills" ] && [ ! -d "$latest/scripts" ] && [ ! -d "$latest/agents" ] \
     && [ ! -d "$latest/agent-references" ] && [ ! -f "$latest/hooks/hooks.json" ]; then
    err "Backup $latest ne porte aucun sous-dossier restaurable (skills/scripts/agents/hooks) — rollback refusé plutôt qu'un OK menteur"
  fi

  if vf_dry_run; then
    log "[dry-run] rollback $mod depuis $latest — restaurerait :"
    [ -d "$latest/skills" ] && log "  [dry-run]   skills/$mod"
    [ -d "$latest/scripts" ] && log "  [dry-run]   scripts (fichiers du module)"
    [ -f "$latest/agents/${mod}.md" ] && log "  [dry-run]   agents/${mod}.md"
    [ -d "$latest/agent-references" ] && log "  [dry-run]   agents/${mod}-references/"
    [ -f "$latest/hooks/hooks.json" ] && log "  [dry-run]   fragment hooks (mod=$mod)"
    if [ -f "$latest/.version" ]; then
      log "  [dry-run]   registre → $mod=$(cat "$latest/.version")"
    else
      log "  [dry-run]   registre inchangé (.version absent du backup)"
    fi
    return 0
  fi

  local rollback_target_version="?"
  [ -f "$latest/.version" ] && rollback_target_version="$(cat "$latest/.version")"
  local rollback_step="start"

  # D-38-K (correction ciblée post-ROLL, condition B OBLIGATOIRE) : `trap ERR` posé AVEC `set -E`
  # (errtrace). Sous bash 3.2 (le /bin/bash de macOS, plancher réel de ce dépôt), un `trap ERR`
  # NE SE PROPAGE PAS dans les fonctions sans `set -E` — et TOUTE cette restauration tourne à
  # l'intérieur de rollback_module. Posé sans `set -E`, il aurait l'air correct en LECTURE et ne
  # se déclencherait JAMAIS en EXÉCUTION : exactement le vert silencieux que cette phase existe
  # pour tuer (vérifié en exécution, pas en lecture — cf. suite de tests, cas `cp` en échec réel).
  # État shell restauré en sortie (succès ou trap) : `errtrace` ne doit pas fuiter sur l'appelant
  # si ce script l'utilise déjà pour une autre raison plus haut dans le run.
  local rollback_had_errtrace=0
  case "$-" in *E*) rollback_had_errtrace=1 ;; esac
  set -E
  trap '_vf_rollback_mark_inconsistent "$mod" "$rollback_step" "$rollback_target_version"' ERR

  log "Rollback $mod depuis $latest..."
  rollback_step="skills"
  if [ -d "$latest/skills" ]; then
    rm -rf "$TARGET_ROOT/skills/$mod"
    cp -r "$latest/skills" "$TARGET_ROOT/skills/$mod"
    log "  restored $TARGET_ROOT/skills/$mod"
  fi
  rollback_step="scripts"
  if [ -d "$latest/scripts" ]; then
    for f in "$latest/scripts/"*; do
      if [ -f "$f" ]; then
        # D-38-K : `cp` et `chmod` séparés en 2 commandes AUTONOMES (jamais un `A && B` où seul B
        # est en position finale du &&-list) — c'est ce qui rend l'échec de `cp` seul, à lui seul,
        # observable et non-ambigu sous `set -e`/ERR trap, sans dépendre d'une subtilité de
        # préséance &&/|| vérifiée en LECTURE plutôt qu'en EXÉCUTION (même piège que set -E ci-dessus).
        cp "$f" "$TARGET_ROOT/scripts/"
        chmod +x "$TARGET_ROOT/scripts/$(basename "$f")"
      fi
    done
    log "  restored scripts"
  fi
  # ROLL-01 (38-03) : agents/${mod}.md + agents/${mod}-references/ — DÉJÀ sauvegardés par
  # backup_module (D7), jamais relus jusqu'à ce lot. Même patron rm -rf puis cp -r que skills,
  # jamais un merge partiel.
  rollback_step="agents"
  if [ -f "$latest/agents/${mod}.md" ]; then
    mkdir -p "$TARGET_ROOT/agents"
    rm -f "$TARGET_ROOT/agents/${mod}.md"
    cp "$latest/agents/${mod}.md" "$TARGET_ROOT/agents/${mod}.md"
    log "  restored $TARGET_ROOT/agents/${mod}.md"
  fi
  rollback_step="agent-references"
  if [ -d "$latest/agent-references" ]; then
    rm -rf "$TARGET_ROOT/agents/${mod}-references"
    cp -r "$latest/agent-references" "$TARGET_ROOT/agents/${mod}-references"
    log "  restored $TARGET_ROOT/agents/${mod}-references"
  fi
  # ROLL-02 (38-03) : hooks — retire le fragment COURANT du cache (potentiellement une version
  # différente de celle qu'on restaure), puis réinjecte le fragment SAUVEGARDÉ au moment du
  # backup. Best-effort ASSUMÉ (leurs propres `||` de repli) : un échec ici ne doit PAS déclarer
  # l'état INCONSISTENT — c'est le même contrat que leurs appelants dans install_module, jamais
  # fatal pour le reste du rollback, donc jamais du ressort du trap ERR de cette fonction.
  rollback_step="hooks"
  if [ -f "$latest/hooks/hooks.json" ]; then
    remove_module_hooks "$mod" || log "  (retrait du fragment courant échoué, best-effort)"
    merge_module_hooks "$mod" "$latest/hooks/hooks.json" || log "  (réinjection du fragment sauvegardé échouée, best-effort)"
    log "  restored hooks (fragment sauvegardé)"
  fi
  # ROLL-03 (38-03) : registre — remis à la version CAPTURÉE au backup, jamais devinée. Backup
  # pré-ce-lot (pas de .version) → registre laissé inchangé, avertissement explicite plutôt
  # qu'une version inventée.
  rollback_step="registry"
  if [ -f "$latest/.version" ]; then
    mark_installed "$mod" "$rollback_target_version"
    log "  registre → $mod=$rollback_target_version"
  else
    log "  ⚠ version restaurée inconnue — registre inchangé, vérifier manuellement"
  fi

  # #166 : empreintes de pose restaurées avec le backup (même instant que les fichiers) ; un backup sans
  # empreintes (lab posé avant #166) retire celles que la version annulée avait écrites.
  if [ -f "$latest/.vibeflow-sha256" ] && cp -p "$latest/.vibeflow-sha256" "$(vf_sha_path "$mod").tmp.$$" 2>/dev/null; then
    mv -f "$(vf_sha_path "$mod").tmp.$$" "$(vf_sha_path "$mod")" 2>/dev/null || { rm -f "$(vf_sha_path "$mod").tmp.$$" 2>/dev/null; log "  [local-patches] $mod : empreintes non restaurées (écriture refusée)"; }
  else
    rm -f "$(vf_sha_path "$mod")" 2>/dev/null || true
  fi
  trap - ERR
  [ "$rollback_had_errtrace" -eq 1 ] || set +E
  log "✓ $mod rollback OK"
}

# ---------- Uninstall ----------
# vf_uninstall_from_manifest <mod> <manifest_content> — chemin MANIFESTE de la désinstallation
# (D-31-09, 31-07) : retire EXACTEMENT ce que le manifeste dit avoir été posé, via vf_removable
# (MÊME socle que la convergence à l'update, jamais recopié — un seul jeu de garde-fous, y
# compris la résolution physique de D-31-15). Plus fiable que l'énumération depuis le cache
# ci-dessous : un module disparu du cache reste désinstallable, trou que retired-modules.txt
# rattrapait jusqu'ici en dur.
_vf_uninstall_from_manifest() {
  local mod="$1" manifest_content="$2"
  local rel full prune_rc prune_dir
  local -a removed=() refused=()
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    full="$TARGET_ROOT/$rel"
    if ! vf_removable "$rel"; then
      [ -n "$VF_REMOVABLE_REASON" ] && refused+=("$rel : $VF_REMOVABLE_REASON")
      continue
    fi
    rm -f "$full"
    log "  removed $full"
    removed+=("$rel")
    # Élagage NON récursif, en REMONTANT l'arborescence jusqu'à TARGET_ROOT (jamais rm -rf) :
    # un fichier posé par vf_place_tree peut être niché sous plusieurs niveaux propres au module
    # (skills/<mod>/references/<sous-dossier>/…) — un rmdir borné au SEUL dossier parent direct
    # (patron de la convergence, où un manifeste ne diffère jamais que d'un fichier à la fois)
    # laissait ici des dossiers intermédiaires vides. S'arrête dès qu'un rmdir échoue (dossier
    # partagé encore non vide, ex. scripts/, skills/) — jamais un faux message, D-31-14.
    prune_dir="$(dirname "$full")"
    while [ "$prune_dir" != "$TARGET_ROOT" ]; do
      prune_rc=0
      rmdir "$prune_dir" 2>/dev/null || prune_rc=$?
      [ "$prune_rc" -eq 0 ] || break
      prune_dir="$(dirname "$prune_dir")"
    done
  done < <(printf '%s\n' "$manifest_content")

  # Élagage supplémentaire des dossiers partagés connus (patron historique de l'énumération
  # cache ci-dessous), au cas où le manifeste ne portait aucun fichier direct de ces dossiers.
  prune_rc=0
  rmdir "$TARGET_ROOT/scripts/tests/fixtures" 2>/dev/null || prune_rc=$?
  rmdir "$TARGET_ROOT/scripts/tests" 2>/dev/null || prune_rc=$?
  rmdir "$TARGET_ROOT/scripts" 2>/dev/null || prune_rc=$?

  log "  désinstallation de $mod (manifeste) : ${#removed[@]} chemin(s) retiré(s)"
  if [ "${#refused[@]}" -gt 0 ]; then
    log "  désinstallation de $mod (manifeste) : ${#refused[@]} chemin(s) refusé(s) (garde de sûreté déclenchée, aucune suppression)"
    for rel in "${refused[@]}"; do
      log "    - $rel"
    done
  fi
}

# _vf_uninstall_from_cache <mod> — chemin de REPLI (D-31-07, repli gracieux) : l'énumération
# HISTORIQUE depuis le cache, préservée SANS MODIFICATION pour les deux cas où le manifeste ne
# peut pas servir de source de vérité : (2) absent — un lab installé AVANT cette phase n'a aucun
# manifeste, et doit rester désinstallable exactement comme avant, jamais amputé.
_vf_uninstall_from_cache() {
  local mod="$1"
  # Remove skill dir (Type 1 — skill mono)
  if [ -d "$TARGET_ROOT/skills/$mod" ]; then
    rm -rf "$TARGET_ROOT/skills/$mod"
    log "  removed $TARGET_ROOT/skills/$mod"
  fi

  # Remove nested skills (Type 2 — skills/<name>/, symétrique de l'install). On ne retire QUE les
  # skills que CE module possède (lus depuis le cache), jamais celui d'un autre module.
  if [ -d "$CACHE_DIR/$mod/skills" ]; then
    for skill_dir in "$CACHE_DIR/$mod/skills/"*/; do
      [ -d "$skill_dir" ] || continue
      skill_name=$(basename "$skill_dir")
      if [ -d "$TARGET_ROOT/skills/$skill_name" ]; then
        rm -rf "$TARGET_ROOT/skills/$skill_name"
        log "  removed $TARGET_ROOT/skills/$skill_name"
      fi
    done
  fi

  # Remove agent module (AGENT.md installé + dossier references D7)
  if [ -f "$TARGET_ROOT/agents/${mod}.md" ]; then
    rm -f "$TARGET_ROOT/agents/${mod}.md"
    log "  removed $TARGET_ROOT/agents/${mod}.md"
  fi
  # Remove multi-agents (only those owned by this module)
  if [ -d "$CACHE_DIR/$mod/agents" ]; then
    for f in "$CACHE_DIR/$mod/agents/"*.md; do
      [ -f "$f" ] || continue
      name=$(basename "$f")
      [ -f "$TARGET_ROOT/agents/$name" ] && rm "$TARGET_ROOT/agents/$name" && log "  removed $TARGET_ROOT/agents/$name"
    done
  fi
  if [ -d "$TARGET_ROOT/agents/${mod}-references" ]; then
    rm -rf "$TARGET_ROOT/agents/${mod}-references"
    log "  removed $TARGET_ROOT/agents/${mod}-references"
  fi

  # Commande d'incarnation générée (ADR-042) : la retirer avec l'agent.
  if [ -f "$TARGET_ROOT/commands/${mod}.md" ]; then
    rm -f "$TARGET_ROOT/commands/${mod}.md"
    log "  removed $TARGET_ROOT/commands/${mod}.md"
  fi

  # Remove scripts (only those owned by this module : shell + Node)
  if [ -d "$CACHE_DIR/$mod/scripts" ]; then
    for f in "$CACHE_DIR/$mod/scripts/"*.sh "$CACHE_DIR/$mod/scripts/"*.mjs "$CACHE_DIR/$mod/scripts/"*.js; do
      [ -f "$f" ] || continue
      name=$(basename "$f")
      [ -f "$TARGET_ROOT/scripts/$name" ] && rm "$TARGET_ROOT/scripts/$name" && log "  removed $TARGET_ROOT/scripts/$name"
    done
    # Miroir de copy_module_scripts : retirer aussi tests/ + fixtures/ de CE module, puis élaguer
    # les dossiers s'ils sont vides. rmdir (jamais rm -rf) car scripts/ et tests/ sont partagés.
    if [ -d "$CACHE_DIR/$mod/scripts/tests" ]; then
      for f in "$CACHE_DIR/$mod/scripts/tests/"*.sh; do
        [ -f "$f" ] || continue
        name=$(basename "$f")
        [ -f "$TARGET_ROOT/scripts/tests/$name" ] && rm "$TARGET_ROOT/scripts/tests/$name" && log "  removed $TARGET_ROOT/scripts/tests/$name"
      done
      for f in "$CACHE_DIR/$mod/scripts/tests/fixtures/"*; do
        [ -e "$f" ] || continue
        name=$(basename "$f")
        [ -e "$TARGET_ROOT/scripts/tests/fixtures/$name" ] && rm -rf "$TARGET_ROOT/scripts/tests/fixtures/$name" && log "  removed $TARGET_ROOT/scripts/tests/fixtures/$name"
      done
      rmdir "$TARGET_ROOT/scripts/tests/fixtures" 2>/dev/null || true
      rmdir "$TARGET_ROOT/scripts/tests" 2>/dev/null || true
    fi
    rmdir "$TARGET_ROOT/scripts" 2>/dev/null || true
  fi

  # Remove rules (only those owned by this module)
  if [ -d "$CACHE_DIR/$mod/rules" ]; then
    for f in "$CACHE_DIR/$mod/rules/"*.md; do
      name=$(basename "$f")
      [ -f "$TARGET_ROOT/rules/$name" ] && rm "$TARGET_ROOT/rules/$name" && log "  removed $TARGET_ROOT/rules/$name"
    done
  fi
}

# uninstall_module <mod> — routage sur le manifeste (D-31-09, 31-07, D-31-16) : le verbe le plus
# destructif du moteur lit désormais ce qui a RÉELLEMENT été posé, au lieu de reconstruire depuis
# le cache (faux dès que le module en a disparu). Trois issues côté vf_manifest_read, MAIS l'issue
# 1 (imparsable) se subdivise à son tour (D-31-16, cf. 31-CONTEXT.md) :
#   0 (valide)     → chemin manifeste (_vf_uninstall_from_manifest).
#   2 (absent)     → repli gracieux historique : énumération de cache INCHANGÉE (parc pré-Phase-31
#                    toujours désinstallable, jamais amputé).
#   1 (imparsable) → le repli sur le cache NE CONSULTE PAS le manifeste : le risque que D-31-07
#                    vise (supprimer sur la foi d'un manifeste qui désigne À TORT) n'existe pas sur
#                    ce chemin. Donc SI le cache du module existe encore : même repli que 2, la
#                    désinstallation ABOUTIT. SI le cache est ÉGALEMENT indisponible (aucune source
#                    pour savoir quoi retirer) : REFUS explicite, aucun artefact touché, ET
#                    l'entrée de registre est CONSERVÉE — jamais désenregistrer ce qu'on n'a pas su
#                    retirer (invariante D-31-16). Sans ce refus, le module devient un fantôme
#                    irrécupérable : plus dans le registre, mais encore sur disque, et plus aucun
#                    moyen de relancer une désinstallation contre lui.
# Dans les trois issues qui ABOUTISSENT (0, 2, et 1-avec-cache) : backup_module (déjà fait plus
# haut), remove_module_hooks, le retrait du manifeste lui-même et mark_uninstalled restent au même
# endroit — ce ne sont pas des artefacts de pose, la garde D-31-07 ne les concerne pas. Dans le cas
# REFUSÉ (1-sans-cache), aucun de ces gestes n'a lieu : un module refusé reste un module installé à
# tous égards (hooks, manifeste, registre), rejouable tel quel.
uninstall_module() {
  local mod="$1"
  log "Désinstallation $mod (scope=$VF_SCOPE → $TARGET_ROOT)..."
  backup_module "$mod"

  # Retrait des rôles Codex (CODEX-B5, 38-07) : IMPÉRATIVEMENT ici, entre backup_module et la
  # lecture du manifeste qui suit — resolve_posed_agent_artifact a besoin des .md source ENCORE
  # présents sous $TARGET_ROOT/agents/ pour dériver quels .toml retirer. Best-effort, silence
  # total si adaptateur absent (cf. unregister_codex_agent_if_applicable).
  unregister_codex_agent_if_applicable "$mod" "$CACHE_DIR/$mod"

  local manifest_rc=0 manifest_content="" refused=0
  manifest_content="$(vf_manifest_read "$mod")" || manifest_rc=$?
  case "$manifest_rc" in
    0) _vf_uninstall_from_manifest "$mod" "$manifest_content" ;;
    2) _vf_uninstall_from_cache "$mod" ;;
    *)
      if [ -d "$CACHE_DIR/$mod" ]; then
        log "  désinstallation de $mod : manifeste imparsable — repli sur l'énumération de cache (D-31-16), la désinstallation aboutit"
        _vf_uninstall_from_cache "$mod"
      else
        log "  désinstallation de $mod : manifeste imparsable ET module absent du cache — AUCUNE source pour retirer les artefacts, REFUS (D-31-16), entrée de registre CONSERVÉE. Réessayez après avoir restauré une source (manifeste ou cache)."
        refused=1
      fi
      ;;
  esac

  if [ "$refused" -eq 1 ]; then
    log "✗ $mod NON désinstallé (refus de sûreté — aucune source disponible pour retirer les artefacts)"
    return 0
  fi

  # Hooks de gouvernance (ADR-043) : retirer les entrées du module de settings.json.
  remove_module_hooks "$mod"

  # M6 (revue 31-03) : sans ce retrait, le manifeste .vibeflow-manifest-<mod> survit à la
  # désinstallation — un module FANTÔME que le commentaire de vf_manifest_reset (~276-278)
  # annonce comme découvert PAR GLOB en 31-05/31-07. rm -f, jamais fatal (uninstall_module
  # n'ouvre pas de cycle manifeste, D-31-09 — rien à consigner sur son propre retrait). Retiré
  # QUELLE QUE SOIT l'issue de la lecture ci-dessus (même un manifeste imparsable est remplacé,
  # jamais laissé en l'état — le prochain install le réécrira proprement).
  local manifest_file
  manifest_file="$(vf_manifest_path "$mod")"
  [ -f "$manifest_file" ] && rm -f "$manifest_file" && log "  removed $manifest_file"
  rm -f "$(vf_sha_path "$mod")" 2>/dev/null || true   # #166 : les empreintes partent avec le manifeste

  mark_uninstalled "$mod"
  log "✓ $mod désinstallé"
}

# ---------- Modules nouveaux du catalogue (lab déjà posé) ----------
# `update --all` ne suit que le registre : un module apparu dans une release (cockpit en v2.75.0) n'y
# entre jamais et n'est signalé à personne. Deux verbes, sobres, pour que /vf-update le PROPOSE :
#   new-modules                  (lecture seule) un `module=version` par ligne : dans le catalogue, absent du
#                                registre, jamais déjà proposé, proposable (pas `proposable:false`) et visible
#                                du poste du lab. Registre absent = lab non posé : rien à proposer.
#   mark-offered --pending       inscrit ce que new-modules listerait (appelé par /vibeflow-install en fin de pose).
#   mark-offered <module>...     inscrit, dans scripts/.vibeflow-offered, les modules EFFECTIVEMENT présentés à
#                                l'humain (union avec l'existant), jamais le catalogue entier : un module que
#                                personne n'a vu n'est pas « déjà proposé ». Sans argument : rien n'est écrit.
# Le moteur ne traçait pas les retraits (uninstall retire juste la ligne du registre) ; ce fichier est la
# trace minimale, sans toucher à uninstall. Premier passage sans fichier : tout module non posé est proposé
# une fois (un retrait antérieur n'a pas laissé de trace), puis le fichier existe.
VF_OFFERED_RELPATH="scripts/.vibeflow-offered"

# module_is_proposable <mod> — faux si le manifeste porte `"proposable": false` (module WIP, caché du
# catalogue de l'installeur : build-module-catalog.sh, INST-02bis). Défaut vrai. Même lecture textuelle que
# module_is_mandatory (l'engine n'exige pas jq) ; manifeste absent = non proposable (jamais « par défaut »).
module_is_proposable() {
  local mj="$CACHE_DIR/$1/module.json"
  [ -f "$mj" ] || return 1
  ! grep -Eq '"proposable"[[:space:]]*:[[:space:]]*false' "$mj"
}

# resolve_lab_role — pose VF_ROLE depuis le poste du lab quand l'environnement n'en porte pas. Lecteur
# unique vf-role.sh (cache du plugin, jamais le dépôt jugé : audit M-2), sur le fichier que role_write_file
# écrit (<cible>/vibeflow-role). Pas de fichier = solo, sans lecteur. Fichier présent mais illisible ou
# lecteur absent : ERREUR, jamais « visible » (un filtre de poste ne se replie pas). Réservé à new-modules :
# install/update/uninstall gardent leur règle (VF_ROLE explicite seulement).
resolve_lab_role() {
  [ -z "${VF_ROLE:-}" ] || return 0
  local file="$TARGET_ROOT/vibeflow-role" reader root out rc=0
  [ -e "$file" ] || [ -L "$file" ] || return 0
  reader="$CACHE_DIR/conductor/scripts/vf-role.sh"
  [ -f "$reader" ] || err "poste : vf-role.sh absent du cache du plugin (conductor) — un poste posé ne se lit jamais à la main"
  root="$(cd "$TARGET_ROOT" 2>/dev/null && cd .. && pwd -P)" || err "poste : racine du lab illisible"
  out="$(env -u VF_ROLE bash "$reader" get --path "$root" 2>/dev/null)" || rc=$?
  [ "$rc" -eq 0 ] || err "poste : fichier de poste du lab illisible ou invalide (code $rc) — nouveaux modules non calculés"
  VF_ROLE="$out"
}

# other_scope_registry — registre de l'AUTRE scope posé (user <-> project/local), vide s'il n'existe pas.
# Ne sert qu'à new-modules (BL35-Q2) : install/update/uninstall restent mono-scope.
other_scope_registry() {
  local f
  case "$VF_SCOPE" in
    user) f="./.claude/scripts/.vibeflow-installed" ;;
    *)    f="$HOME/.claude/scripts/.vibeflow-installed" ;;
  esac
  if [ -f "$f" ] && ! [ "$f" -ef "$INSTALLED_REGISTRY" ]; then echo "$f"; fi
}

list_new_modules() {
  require_cache
  [ -f "$INSTALLED_REGISTRY" ] || return 0
  resolve_lab_role
  local mod offered="$TARGET_ROOT/$VF_OFFERED_RELPATH" other
  other="$(other_scope_registry)"
  for mod in $(list_available_modules); do
    [ "$(module_version_installed "$mod")" = "—" ] || continue
    # Jamais en double : un module posé dans l'autre scope (user <-> project) n'est pas reproposé ici.
    if [ -n "$other" ] && grep -q "^${mod}=" "$other"; then continue; fi
    if [ -f "$offered" ] && grep -qx "$mod" <(strip_final_cr < "$offered"); then continue; fi
    module_is_proposable "$mod" || continue
    role_visible "$mod" || continue
    echo "$mod=$(module_version_available "$mod")"
  done
}

mark_offered() {
  require_cache
  [ -f "$INSTALLED_REGISTRY" ] || { log "lab non posé (pas de registre) : rien à inscrire"; return 0; }
  local offered="$TARGET_ROOT/$VF_OFFERED_RELPATH" mod avail old pending
  local tmp="${TARGET_ROOT}/${VF_OFFERED_RELPATH}.tmp"
  # --pending : l'installeur (/vibeflow-install) inscrit ce qu'il laisse non posé et visible du poste, soit
  # exactement ce que new-modules listerait : un lab neuf ne revoit pas au premier /vf-update ce qu'il a écarté.
  # Le calcul est capturé SANS pipeline : un échec (poste illisible…) est une erreur, jamais « rien à proposer ».
  if [ "${1:-}" = "--pending" ]; then
    [ "$#" -eq 1 ] || err "mark-offered --pending ne prend aucun module"
    pending="$(list_new_modules)" || err "mark-offered --pending : calcul des modules nouveaux en échec — rien n'est inscrit"
    set --
    while IFS= read -r mod; do [ -z "$mod" ] || set -- "$@" "${mod%%=*}"; done <<< "$pending"
  fi
  [ "$#" -gt 0 ] || { log "aucun module présenté : rien à inscrire"; return 0; }
  for mod in "$@"; do
    case "$mod" in ''|*[!a-z0-9-]*) err "mark-offered : nom de module refusé" ;; esac
  done
  # Aucune écriture ne suit un lien symbolique : ni l'état ni son temporaire (un lien posé par un dépôt jugé
  # ferait écraser un fichier de l'humain). Refus bruyant, rien d'écrit.
  [ ! -L "$offered" ] || err "mark-offered : $VF_OFFERED_RELPATH est un lien symbolique — refus, rien n'est écrit"
  [ ! -L "$tmp" ] || err "mark-offered : ${VF_OFFERED_RELPATH}.tmp est un lien symbolique — refus, rien n'est écrit"
  avail="$(list_available_modules)"
  old=""
  if [ -e "$offered" ]; then
    [ -f "$offered" ] && [ -r "$offered" ] || err "mark-offered : $VF_OFFERED_RELPATH illisible — rien n'est écrit"
    # L'ancien état n'est recopié que pour les lignes qui sont des noms de module valides.
    old="$(strip_final_cr < "$offered" | grep -E '^[a-z0-9-]+$' || true)"
  fi
  rm -f "$tmp"
  # BL35-A2 (arbitrage Samuel, AskUserQuestion session principale, 2026-11-05 : « Local, ignoré par git ») :
  # en scope project, l'état « proposé » est propre au poste de l'humain, même régime que vibeflow-role —
  # règle d'ignorance posée AVANT le fichier. Scope user inchangé (hors dépôt).
  vf_local_ignore_rule ".claude/$VF_OFFERED_RELPATH" "offered"
  # Un nom syntaxiquement valide mais hors catalogue est écarté, quelle que soit sa position dans la liste.
  # Création exclusive (noclobber) : un lien apparu entre le contrôle et l'écriture n'est pas suivi.
  if ! ( set -C
         { printf '%s\n' "$old"
           for mod in "$@"; do if printf '%s\n' "$avail" | grep -qx "$mod"; then echo "$mod"; fi; done
         } | grep -v '^$' | LC_ALL=C sort -u > "$tmp" ) 2>/dev/null; then
    rm -f "$tmp"; err "mark-offered : écriture de ${VF_OFFERED_RELPATH}.tmp impossible — rien n'est inscrit"
  fi
  mv "$tmp" "$offered" || { rm -f "$tmp"; err "mark-offered : remplacement de $VF_OFFERED_RELPATH impossible"; }
  log "modules inscrits comme proposés : $* ($offered)"
}

# unmark_offered <module>... — retire la marque « proposé » des modules nommés (BL35-A1, arbitrage Samuel,
# AskUserQuestion session principale, 2026-11-05 : « Le reproposer ») : une pose en échec dans `offer` ne doit
# pas valoir « déjà proposé », le module revient au prochain /vf-update. Même primitive sûre que mark_offered :
# lien symbolique refusé (état ET temporaire), lignes filtrées sur le format d'un nom de module, création
# exclusive, aucun .tmp résiduel. Fichier absent : rien à retirer. Un nom absent du fichier est sans effet.
unmark_offered() {
  local offered="$TARGET_ROOT/$VF_OFFERED_RELPATH" tmp="${TARGET_ROOT}/${VF_OFFERED_RELPATH}.tmp" mod l skip old
  [ "$#" -gt 0 ] || { log "aucun module à dé-marquer"; return 0; }
  for mod in "$@"; do
    case "$mod" in ''|*[!a-z0-9-]*) err "unmark-offered : nom de module refusé" ;; esac
  done
  [ ! -L "$offered" ] || err "unmark-offered : $VF_OFFERED_RELPATH est un lien symbolique — refus, rien n'est écrit"
  [ ! -L "$tmp" ] || err "unmark-offered : ${VF_OFFERED_RELPATH}.tmp est un lien symbolique — refus, rien n'est écrit"
  [ -e "$offered" ] || { log "$VF_OFFERED_RELPATH absent : rien à retirer"; return 0; }
  [ -f "$offered" ] && [ -r "$offered" ] || err "unmark-offered : $VF_OFFERED_RELPATH illisible — rien n'est écrit"
  old="$(strip_final_cr < "$offered" | grep -E '^[a-z0-9-]+$' || true)"
  rm -f "$tmp"
  if ! ( set -C
         { while IFS= read -r l; do
             [ -n "$l" ] || continue
             skip=0
             for mod in "$@"; do [ "$l" = "$mod" ] && skip=1; done
             [ "$skip" = 1 ] || echo "$l"
           done <<< "$old"
         } | LC_ALL=C sort -u > "$tmp" ) 2>/dev/null; then
    rm -f "$tmp"; err "unmark-offered : écriture de ${VF_OFFERED_RELPATH}.tmp impossible — rien n'est retiré"
  fi
  mv "$tmp" "$offered" || { rm -f "$tmp"; err "unmark-offered : remplacement de $VF_OFFERED_RELPATH impossible"; }
  log "marque « proposé » retirée : $*"
}

# ---------- Status ----------
show_status() {
  require_cache
  printf "%-30s %-15s %-15s %s\n" "Module" "Installed" "Available" "Status"
  printf "%-30s %-15s %-15s %s\n" "------" "---------" "---------" "------"
  for mod in $(list_available_modules); do
    installed=$(module_version_installed "$mod")
    available=$(module_version_available "$mod")
    case "$installed" in
      INCONSISTENT:*)
        # D-38-K : état déclaré par le trap ERR de rollback_module (jamais un « Up to date »/
        # « Update available » calculé sur une version fabriquée) — étape + version cible portées
        # verbatim, le doute ne se tait jamais.
        _inc_step="${installed#INCONSISTENT:}"
        _inc_target="${_inc_step#*:}"
        _inc_step="${_inc_step%%:*}"
        status="INCONSISTENT (étape=$_inc_step, cible=$_inc_target) — réparer : rollback $mod ou install $mod"
        ;;
      —)
        status="Not installed"
        ;;
      "$available")
        status="Up to date"
        ;;
      *)
        status="Update available ($installed → $available)"
        ;;
    esac
    printf "%-30s %-15s %-15s %s\n" "$mod" "$installed" "$available" "$status"
  done

  # Coexistence sans hooks (MIGR-05, 38-06) : MÊME gate que la bannière d'install
  # (find_fidelity_gate, report_artifact_fidelity), MÊME endroit qu'un opérateur regarderait —
  # jamais un second rapport séparé. `.planning/config.json` vit à la racine du LAB (le cwd
  # depuis lequel `status` est invoqué), pas sous TARGET_ROOT (qui pointe vers .claude/ ou une
  # cible custom) — défaut cwd-relatif du gate/runtime-registry.sh, aucun --config forcé ici.
  # Sortie RELAYÉE TELLE QUELLE, best-effort (silence si le gate ou le registre sont absents).
  local coex_gate
  coex_gate="$(find_fidelity_gate)"
  if [ -n "$coex_gate" ]; then
    bash "$coex_gate" --coexistence-report 2>/dev/null || true
  fi
}

# ---------- Convergence à l'update (MANI-03, D-31-07) ----------
# Le doute ne supprime jamais. Séquence imposée dans update_module : snapshot de l'ANCIEN
# manifeste AVANT install_module (qui flushe le NOUVEAU à sa dernière étape et écrase donc
# l'ancien), puis apply APRÈS. Si install_module échoue en cours de route, `set -e` interrompt
# avant vf_converge_apply : l'ancien manifeste reste en place (jamais flushé), l'update suivant
# reconverge — propriété obtenue par l'ORDRE des gestes, pas par une transaction.
#
# sync_module_governance (chemin « version inchangée ») N'APPELLE JAMAIS ces deux fonctions : voir
# le commentaire sur place dans sync_module_governance (D-31-14) pour le motif.
VF_CONVERGE_MOD=""
VF_CONVERGE_VERDICT=""
VF_OLD_MANIFEST=""
# Accumulateur MIROIR du nouveau manifeste en dry-run (voir vf_declare_write) — install_module ne
# flushe RIEN en dry-run (D-31-06) : relire $(vf_manifest_path "$mod") après coup rendrait
# l'ANCIEN, pas le nouveau (même fichier, jamais touché). Peuplé par le MÊME chemin de code que la
# pose réelle (verbe +, D-31-01), jamais un second calcul séparé.
VF_CONVERGE_DRYSET=""

# vf_converge_snapshot <mod> — capture le verdict de l'ANCIEN manifeste (0 valide / 1 imparsable /
# 2 absent) via vf_manifest_read, qui logge déjà lui-même le motif d'un refus. En pose RÉELLE, si
# le verdict est valide, le fichier manifeste est COPIÉ tel quel (cp, jamais reconstruit depuis du
# texte capturé — un manifeste valide mais VIDE existe, D-31-01, et une reconstruction par
# printf/command-substitution le corromprait en une ligne vide unique) vers un temporaire dont le
# chemin est mémorisé dans VF_OLD_MANIFEST. En dry-run, RIEN n'est copié (D-31-06) : install_module
# ne flushera rien, le manifeste sur disque reste l'ANCIEN jusqu'à vf_converge_apply — seul le
# verdict est mémorisé ici, et l'accumulateur MIROIR du nouveau (VF_CONVERGE_DRYSET) est ouvert :
# install_module (appelé juste après, dans update_module) le peuple via vf_declare_write pendant
# son propre passage dry-run.
vf_converge_snapshot() {
  local mod="$1"
  local rc=0 file
  VF_CONVERGE_MOD="$mod"
  VF_OLD_MANIFEST=""
  VF_CONVERGE_DRYSET=""
  file="$(vf_manifest_path "$mod")"
  vf_manifest_read "$mod" >/dev/null || rc=$?
  VF_CONVERGE_VERDICT="$rc"
  if vf_dry_run; then
    VF_CONVERGE_DRYSET="$(mktemp)"
    : > "$VF_CONVERGE_DRYSET"
    return 0
  fi
  if [ "$rc" -eq 0 ]; then
    VF_OLD_MANIFEST="$(mktemp)"
    # Finding E (correction ciblée) : `cp` nu en position finale de ce bloc `if` — sous
    # `set -euo pipefail`, une panne d'E/S (permission retirée entre le `cat` de vf_manifest_read
    # ci-dessus et cet appel) ferait avorter TOUT le script appelant (D-31-13). Le fichier a déjà
    # été jugé VALIDE et LISIBLE l'instant d'avant : une panne ici est une régression de la
    # ressource, pas du contenu — même contrat qu'un manifeste imparsable : abstention de la
    # convergence, jamais un crash du process.
    if ! cp "$file" "$VF_OLD_MANIFEST" 2>/dev/null; then
      log "  manifeste de $mod illisible (permission) au snapshot — convergence abstenue"
      rm -f "$VF_OLD_MANIFEST"
      VF_OLD_MANIFEST=""
      VF_CONVERGE_VERDICT=1
    fi
  fi
}

# vf_converge_apply <mod> — diff ancien/nouveau, SIX conditions cumulatives (D-31-07), backup
# AVANT suppression, `rm -f` + `rmdir` d'élagage non récursif, liste rendue à l'utilisateur.
# Ne fait RIEN (return 0) si le verdict du snapshot n'était pas valide : « absent » (2, repli
# gracieux) et « imparsable » (1, abstention) ont DÉJÀ été loggués par vf_manifest_read côté
# snapshot — une seconde ligne redirait la même chose.
vf_converge_apply() {
  local mod="$1"
  if [ "$VF_CONVERGE_MOD" != "$mod" ] || [ "$VF_CONVERGE_VERDICT" != "0" ]; then
    [ -n "$VF_OLD_MANIFEST" ] && rm -f "$VF_OLD_MANIFEST"
    [ -n "$VF_CONVERGE_DRYSET" ] && rm -f "$VF_CONVERGE_DRYSET"
    VF_CONVERGE_MOD=""; VF_CONVERGE_VERDICT=""; VF_OLD_MANIFEST=""; VF_CONVERGE_DRYSET=""
    return 0
  fi

  local new_sorted old_source
  new_sorted="$(mktemp)"

  if vf_dry_run; then
    # Dry-run (D-31-06) : install_module n'a rien flushé — le NOUVEAU manifeste qu'aurait produit
    # la pose réelle vient de l'accumulateur MIROIR (VF_CONVERGE_DRYSET, peuplé par
    # vf_declare_write pendant l'appel d'install_module qui précède immédiatement dans
    # update_module), jamais d'une relecture de $(vf_manifest_path "$mod") — ce fichier n'a pas
    # bougé, ce serait relire l'ANCIEN sous le nom du nouveau. L'ANCIEN, lui, EST lu EN PLACE :
    # install_module n'a rien flushé, le fichier sur disque reste l'ancien.
    LC_ALL=C sort -u "$VF_CONVERGE_DRYSET" > "$new_sorted"
    old_source="$(vf_manifest_path "$mod")"
  else
    # NOUVEAU manifeste, relu MAINTENANT (après install_module, pose réelle) — un référentiel
    # douteux ne sert jamais de base à une suppression, dans un sens comme dans l'autre.
    local new_rc=0 new_content
    new_content="$(vf_manifest_read "$mod")" || new_rc=$?
    if [ "$new_rc" -ne 0 ]; then
      log "  convergence de $mod : nouveau manifeste inutilisable — abstention (aucune suppression)"
      rm -f "$new_sorted"
      [ -n "$VF_OLD_MANIFEST" ] && rm -f "$VF_OLD_MANIFEST"
      VF_CONVERGE_MOD=""; VF_CONVERGE_VERDICT=""; VF_OLD_MANIFEST=""; VF_CONVERGE_DRYSET=""
      return 0
    fi
    printf '%s\n' "$new_content" | LC_ALL=C sort -u > "$new_sorted"
    old_source="$VF_OLD_MANIFEST"
  fi

  local ts bdir
  if ! vf_dry_run; then
    ts=$(date +%Y%m%d-%H%M%S)
    bdir="$BACKUP_DIR/$mod-$ts-removed"
  fi

  local rel full backup_dest
  local -a removed=() refused=()
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    # (a) présent dans l'ancien manifeste — par construction : on itère ses lignes.
    # (b) absent du nouveau manifeste — comparaison de LIGNE EXACTE, LC_ALL=C.
    LC_ALL=C grep -qxF "$rel" "$new_sorted" && continue
    full="$TARGET_ROOT/$rel"
    # (c) à (g) : socle FACTORISÉ dans vf_removable (31-07, D-31-09) — un seul jeu de garde-fous,
    # partagé avec uninstall_module, jamais recopié. Correctif de transparence (31-07) : un refus
    # d'une condition de SÛRETÉ (d/e/g — rare et anormal) est désormais NOMMÉ dans le compte rendu
    # de fin, au lieu d'être MUET comme avant ce lot (D-31-15 était corrigé mais invisible : rien
    # ne distinguait « rien à faire » de « refusé pour cause de sûreté »).
    if ! vf_removable "$rel"; then
      [ -n "$VF_REMOVABLE_REASON" ] && refused+=("$rel : $VF_REMOVABLE_REASON")
      continue
    fi

    if vf_dry_run; then
      vf_declare_write - "$full"
      continue
    fi

    backup_dest="$bdir/$rel"
    # Finding E (correction ciblée) : `mkdir -p` nu en position médiane d'une paire — jusqu'ici
    # SANS garde, alors que sa panne (permission sur $bdir) avorterait TOUT le script sous
    # `set -e`. Pire que les deux autres sites : l'abort surviendrait APRÈS le flush du NOUVEAU
    # manifeste par install_module (déjà exécuté avant cette boucle), donc un `update` suivant
    # rendrait « 0 chemin retiré » avec ce fichier resté sur disque — un ORPHELIN DÉFINITIF
    # (l'ancien manifeste qui le portait a déjà été écrasé). Abstention explicite, jamais un
    # crash : même contrat que l'échec de `cp` juste en dessous.
    if ! mkdir -p "$(dirname "$backup_dest")" 2>/dev/null; then
      log "  convergence de $mod : impossible de créer le dossier de backup pour $rel — NON supprimé (pas de suppression sans filet)"
      continue
    fi
    if cp "$full" "$backup_dest" 2>/dev/null; then
      rm -f "$full"
      # Élagage NON récursif, patron uninstall_module (rmdir sans -r sur un dossier PARTAGÉ) :
      # échec attendu (répertoire non vide) capturé EXPLICITEMENT (jamais `|| true`, D-31-13) —
      # rien à en faire, c'est le cas ordinaire, pas une anomalie à journaliser (D-31-14 : un
      # signal qui spamme cesse d'être lu).
      local prune_rc=0
      rmdir "$(dirname "$full")" 2>/dev/null || prune_rc=$?
      removed+=("$rel")
    else
      log "  convergence de $mod : backup en échec pour $rel — NON supprimé (pas de suppression sans filet)"
    fi
  done < "$old_source"

  if ! vf_dry_run; then
    log "  convergence de $mod : ${#removed[@]} chemin(s) retiré(s) (disparus du module, sauvegardés → $bdir)"
    if [ "${#removed[@]}" -gt 0 ]; then
      for rel in "${removed[@]}"; do
        log "    - $rel"
      done
    fi
    # Correctif de transparence (31-07) : distinct de « retiré » — un chemin REFUSÉ par une
    # condition de sûreté (d/e/g de vf_removable) ne l'a PAS été. Avant ce lot, ce cas était
    # MUET : un lab dont un ancêtre est symlinké voyait « 0 chemin(s) retiré(s) » sans jamais
    # savoir que la convergence y était partiellement inopérante (D-31-11/D-31-07 : ce qui refuse
    # doit le dire).
    log "  convergence de $mod : ${#refused[@]} chemin(s) refusé(s) (garde de sûreté déclenchée, aucune suppression)"
    if [ "${#refused[@]}" -gt 0 ]; then
      for rel in "${refused[@]}"; do
        log "    - $rel"
      done
    fi
  fi

  rm -f "$new_sorted"
  [ -n "$VF_OLD_MANIFEST" ] && rm -f "$VF_OLD_MANIFEST"
  [ -n "$VF_CONVERGE_DRYSET" ] && rm -f "$VF_CONVERGE_DRYSET"
  VF_CONVERGE_MOD=""; VF_CONVERGE_VERDICT=""; VF_OLD_MANIFEST=""; VF_CONVERGE_DRYSET=""
}

# ---------- Update ----------
update_module() {
  local mod="$1"
  require_cache
  local installed available
  installed=$(module_version_installed "$mod")
  available=$(module_version_available "$mod")

  if [ "$installed" = "—" ]; then
    log "$mod n'est pas installé. Use 'install' au lieu de 'update'."
    return 1
  fi

  if [ "$installed" = "$available" ]; then
    # Version inchangée : pas de re-copie complète, mais on RE-SYNCHRONISE la gouvernance
    # (scripts + hooks). Rend /vf-update auto-réparateur si un hooks.json a dérivé sans bump
    # de VERSION — idempotent, best-effort.
    log "$mod déjà à jour ($installed) — resync gouvernance (scripts + hooks)"
    sync_module_governance "$mod"
    # Un lab déjà installé reçoit le .worktreeinclude à l'update même à version égale (auto-réparateur).
    ensure_worktreeinclude_entries
    return 0
  fi

  log "Update $mod : $installed → $available"
  # Convergence MANI-03 (D-31-07) : snapshot AVANT install_module (qui flushe le NOUVEAU manifeste
  # et écrase donc l'ancien), apply APRÈS. Si install_module échoue, `set -e` interrompt avant
  # vf_converge_apply : l'ancien manifeste reste en place, l'update suivant reconverge.
  vf_converge_snapshot "$mod"
  install_module "$mod"
  vf_converge_apply "$mod"

  # Bannière de fidélité (FIDE-02, 38-01) : 2e couture — point symétrique de update_module(),
  # APRÈS vf_converge_apply, la ligne `[fidelity]` reflète ici l'état post-convergence
  # (backup/retrait éventuels), pas seulement l'état immédiat post-copie déjà rapporté par la 1re
  # couture à l'intérieur de install_module ci-dessus.
  report_artifact_fidelity "$mod" "$CACHE_DIR/$mod"
  # Adaptateur Codex (ADPT-02/ADPT-03, 38-05) : 2e couture, symétrique — best-effort, cf.
  # register_codex_agent_if_applicable.
  register_codex_agent_if_applicable "$mod" "$CACHE_DIR/$mod"
  # Écriture du registre de runtime (CODEX-B6, 38-07) : 2e couture, symétrique — cf.
  # record_codex_runtime_if_applicable, DOIT précéder toute relecture de coexistence-report.
  record_codex_runtime_if_applicable "$mod" "$CACHE_DIR/$mod"
  # use_worktrees=false auto sur lab à racine non-git (#4734 amont) : dernier geste de la fonction,
  # symétrique du point d'appel d'install_module — cf. disable_worktrees_if_root_not_git.
  disable_worktrees_if_root_not_git
  # Pas d'appel à ensure_worktreeinclude_entries ici : install_module, appelée plus haut à version changée, le
  # fait déjà en dernier geste (un second appel n'était distinguable par aucun test et doublait le plan du
  # --dry-run). La branche « version inchangée » de cette fonction a son propre appel (T57g).
}

# ---------- Main ----------
[ "$#" -lt 1 ] && {
  grep '^# ' "$0" | sed 's/^# //'
  exit 0
}

cmd="$1"
arg="${2:-}"

case "$cmd" in
  install)
    # P58 : le poste se pose UNE fois, en tête, avant les modules (les erreurs d'usage restent levées
    # comme avant : pas de poste posé sans module visé).
    if [ -n "$VF_ROLE" ] && [ -n "$arg" ] && { [ "$arg" != "--with-deps" ] || [ -n "${3:-}" ]; }; then
      require_cache
      role_apply
    fi
    if [ "$arg" = "--all" ]; then
      require_cache
      # P58-D-08 : le filtre ne joue que sur --all et que si un poste est posé explicitement.
      for m in $(list_available_modules); do
        if role_visible "$m"; then
          install_module "$m"
        else
          log "  [poste] $m hors de la vue du poste $VF_ROLE : non posé"
        fi
      done
    elif [ "$arg" = "--with-deps" ]; then
      # install --with-deps <mod> : installe la fermeture transitive (résolveur câblé).
      deps_target="${3:-}"
      [ -n "$deps_target" ] || err "Usage: install --with-deps <module>"
      require_cache
      while IFS= read -r m; do
        m="${m%$'\r'}"   # ceinture ADR-054 : jamais de nom de module \r-suffixé (résolveur sous jq Windows)
        [ -n "$m" ] && install_module "$m"
      done < <(resolve_closure "$deps_target")
    elif [ -n "$arg" ]; then
      install_module "$arg"
    else
      err "Usage: install <module> | install --with-deps <module> | install --all"
    fi
    ;;
  update)
    if [ "$arg" = "--all" ]; then
      require_cache
      # Convergence AVANT la boucle : désenregistrer + nettoyer les modules retirés du parc
      # (CONS-01). Sinon la boucle tenterait d'`update_module` un module absent du cache
      # (install_module → err → abort) avant d'atteindre le nettoyage.
      cleanup_retired_modules
      if [ -f "$INSTALLED_REGISTRY" ]; then
        while IFS='=' read -r mod ver; do
          [ -n "$mod" ] && update_module "$mod"
        done < "$INSTALLED_REGISTRY"
        # Lab initialisé : garantir la baseline obligatoire (INST-02a). Un module `mandatory`
        # publié après la config du lab (conductor en v2.7.0, consolidator en v1.9.0) est ainsi
        # rattrapé au lieu d'être ignoré à vie — c'est ce qui posait ses scripts + hooks manquants
        # (bandeau /vf-update pour conductor ; registres + guards mémoire pour consolidator).
        ensure_mandatory_baseline
      else
        log "Aucun module installé"
      fi
      # Filet de divergence (P61-PL-08) : le chemin du cache suit la mise à jour ; un clone non armé ne l'est jamais.
      divergence_hook_refresh_scoped
    elif [ -n "$arg" ]; then
      update_module "$arg"
    else
      err "Usage: update <module> | update --all"
    fi
    ;;
  uninstall)
    if [ "$arg" = "--all" ]; then
      # uninstall --all : retire TOUS les modules listés dans le registre.
      # On fige la liste AVANT la boucle : uninstall_module → mark_uninstalled réécrit le
      # registre à chaque itération, donc on itère sur un snapshot, pas sur le fichier muté.
      if [ -f "$INSTALLED_REGISTRY" ]; then
        _to_remove=()
        while IFS='=' read -r mod _ver; do
          [ -n "$mod" ] && _to_remove+=("$mod")
        done < "$INSTALLED_REGISTRY"
        if [ "${#_to_remove[@]}" -eq 0 ]; then
          log "Aucun module installé (registre vide) — rien à désinstaller."
        else
          for mod in "${_to_remove[@]}"; do uninstall_module "$mod"; done
          log "✓ ${#_to_remove[@]} module(s) désinstallé(s)"
        fi
      else
        log "Aucun module installé (pas de registre) — rien à désinstaller."
      fi
      # Filet de divergence (P61-PL-08) : le hook vit du cache, pas d'un module ; `uninstall <module>` seul n'y
      # touche pas, `uninstall --all` le retire (scope project/local). Le journal du clone reste.
      divergence_hook_disarm_scoped
    elif [ -n "$arg" ]; then
      uninstall_module "$arg"
    else
      err "Usage: uninstall <module> | uninstall --all"
    fi
    ;;
  rollback)
    [ -n "$arg" ] || err "Usage: rollback <module>"
    rollback_module "$arg"
    ;;
  role)
    # P58-D-07 : changement de poste. Même écrivain unique que la pose (refus à la pose, règle d'ignorance).
    [ -n "$arg" ] || err "Usage: role <solo|product|dev>"
    [ "$VF_SCOPE" != "user" ] || err "le verbe role n'a pas de sens en scope user (le poste y vaut solo, P58-D-04)"
    [ -z "$VF_TARGET_OVERRIDE" ] || err "le verbe role n'a pas de sens sous --target"
    require_cache
    role_apply --changement
    ensure_worktreeinclude_entries
    role_notice
    ;;
  status)
    show_status
    ;;
  new-modules)
    list_new_modules
    ;;
  mark-offered)
    shift
    mark_offered "$@"
    ;;
  unmark-offered)
    shift
    unmark_offered "$@"
    ;;
  sync)
    # No-op explicite (SCOPE-02) : la source est le cache fourni, plus de sync git.
    log "source = cache fourni (VIBEFLOW_CACHE=$CACHE_DIR), plus de sync git"
    ;;
  *)
    grep '^# ' "$0" | sed 's/^# //'
    exit 1
    ;;
esac

# #166 : l'annonce des patches locaux remplacés sort du trap EXIT posé avec vf_lp_report (abort compris).
