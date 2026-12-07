#!/usr/bin/env bash
# test-g4p-sortie-brute.sh — G4′, « pas de rapport de sous-agent sans sortie de commande brute » (Phase 46, 46-06 ; CLOT-06, CLOT-09, CLOT-12 ;
# P46-D-02, P46-D-02a, P46-D-02b, P46-D-10). Le hook est rejoué PAR LA COMMANDE ENREGISTRÉE (lue dans hooks.json, sous /bin/sh -c), jamais par un
# appel direct au script (P45-D-20) ; les cas de gate tournent sur des COPIES à l'armement FORCÉ (`copie_forcee`), jamais sur l'état livré, qui change
# à chaque armement. La grammaire est testée sur la fonction `sortie_brute_presente`, extraite du cœur Python du hook (ast, aucune copie libre) ET de
# bout en bout pour au moins un cas accepté et un cas refusé.
#
# Familles :
#   R-G4P-GRAM-01 messages acceptés par la grammaire (bloc ``` ou ~~~, fermeture plus longue, étiquette de langage, prose et autres blocs, lignes
#                 vides, blocs indentés, fins de ligne CRLF) ; de bout en bout : un rapport conforme passe sur copie armée
#   R-G4P-GRAM-02 jumeaux négatifs refusés (bloc sans ligne `$ `, commande sans sortie, deux commandes sans sortie entre elles, bloc non fermé, `$ls`,
#                 `$ ` suivi de blancs, sortie hors du bloc, commande après une ligne de texte, fermeture d'un autre caractère ou plus courte, message non
#                 chaîne) ; de bout en bout : un rapport non conforme est refusé sur copie armée
#   R-G4P-01      copie observe, lab adhérent, producteur doté de Bash, SubagentHandback sans sortie brute : silence, UNE ligne gate=G4P ; avec : aucune
#   R-G4P-02      copie armée, même cas : UN deny `[planning-core] G4P :` qui nomme l'agent et la marche à suivre ; avec sortie brute : passage
#   R-G4P-03      périmètre (copie armée, rapport sans sortie brute) : juge et manager qui ont Bash, worker et producteur sans Bash, agent inconnu, fil
#                 principal, agent_type vide, agent_id absent ou vide -> aucun refus ; worker doté de Bash, producteur sans champ `tools:`, formes
#                 `Bash(…)`, liste en ligne et en puces, définition illisible et allowlist illisible (jugées, P461-D-02) -> refus, aux deux événements
#   R-G4P-04      SubagentStop hors mode auto : UN objet `decision: block` + `reason`, code 0, stderr vide, jamais le code 2 ; avec sortie brute : silence
#   R-G4P-05      SubagentStop en mode auto : silence, aucune ligne de journal (le rapport a déjà passé le PreToolUse)
#   R-G4P-06      dérogation nominative `G4P` sur `agents/<agent_type>` : usage unique, aux deux événements
#   R-G4P-07      erreur interne injectée (dans evaluer_g4p, dans le mode SubagentStop) : armée deny / block, observe une ligne d'observation
#   R-G4P-08      lab dev : stdout d'octet vide aux deux événements
#   R-G4P-09      P461-D-02 (banc complet, aux deux événements, copie armée, rapport sans sortie brute) : JUGÉS — index tronqué (1001 fichiers), budget
#                 d'octets épuisé (copie à budget abaissé), borne de dossiers dépassée (257 sous-dossiers), définition illisible, allowlist illisible, worker doté
#                 de Bash, deux définitions dont un worker doté de Bash et un juge, `tools:` absent, deux producteurs dont le premier trié n'a pas Bash, leurre de
#                 portée compte (deux sens), leurre en sous-dossier, agent de plugin ; SILENCE — aucune définition (index complet, avec ou sans dossier d'agents),
#                 juge + manager homonymes, homonymes légitimes entre lab et compte (juge/manager, worker sans Bash/juge : les faux refus de doublons légitimes),
#                 `agent_type` vide, lien symbolique ignoré ; chaque cas d'incomplétude a son jumeau complet qui se tait
#   R-G4P-10      P461-D-03 et P461-D-03a (46.1-07, A3) : SubagentHandback et SubagentStop jugés dès que le lab du cwd du payload OU celui du projet de session
#                 (CLAUDE_PROJECT_DIR, argument 5 du cœur) est adhérent — cwd hors lab et projet adhérent (noyau), cwd adhérent seul, deux labs adhérents (lab de
#                 jugement = celui du cwd, dérogation du lab du cwd consommée, celle du seul lab du projet non), argument vide, absent ou relatif (repli sur le cwd et
#                 ligne `gate=REPLI-LAB`), payload sans cwd (lab du projet, jamais le cwd du processus), agent défini dans le seul lab du projet ; silence : aucun lab
#                 adhérent, projet hors lab, repli hors adhésion, mode auto, lab dev ; la base de la suite expose un projet NEUTRE (cas existants : cwd seul)
#   R-G4P-11      P461-D-04 (46.1-09, compteur propre du repli SubagentStop) : copie armée, producteur doté de Bash, rapport sans sortie brute — le PREMIER arrêt
#                 d'un `agent_id` est bloqué (`decision: block`, code 0) et inscrit `etat=bloque` dans `.planning/g4p-etat.log` ; le SECOND passe (stdout vide, état
#                 inchangé, UNE ligne d'observation `contournement-plafond`) ; un autre `agent_id` est bloqué à son propre premier arrêt ; copie observe : une ligne
#                 `gate=G4P` par arrêt, aucun fichier d'état. Tout cas qui rejoue plusieurs événements d'agent dans un même lab porte un `agent_id` PROPRE (`AUTO`)
#   R-G4P-12      P461-D-04 (46.1-09) : jamais rejugé après hand-back, `stop_hook_active` lu — le SubagentHandback de A est refusé et inscrit `etat=juge-handback` ;
#                 le SubagentStop de A (mode `default` ou `permission_mode` absent) passe ensuite sans évaluation (aucune ligne `contournement-plafond`, aucune entrée
#                 bloque) ; `stop_hook_active: true` sans entrée : passage tracé ; absent, null ou false : premier passage, block ; une inscription d'état en échec
#                 (état remplacé par un dossier) garde la décision (deny au hand-back, block à l'arrêt) et laisse une ligne `erreur-etat-g4p`
#   R-G4P-14      P461-D-02 (W3) : dossier d'agents EXISTANT mais non listable (racine du lab, racine du compte, sous-dossier, sous-dossier lisible sans droit de
#                 traverser ; droits retirés par chmod, refus d'accès CONSTATÉ avant les cas) -> jugé aux deux événements ; les mêmes dossiers lisibles et le dossier
#                 ABSENT -> silence. Accès non refusé (suite exécutée par root) : le cas et son mutant sont SAUTÉS, jamais verts — `SAUT R-G4P-14 <motif>` (et
#                 `SAUT MUT-G4P-NON-LISTABLE <motif>`), jamais la ligne `  ✓ R-G4P-14` (`46.1-CONTROLES.sh suite --exige=R-G4P-14` rougit), puis `SAUTS n=<k>`
#                 avant `DUREE` et le bilan ; les droits sont rendus avant tout nettoyage (trap)
#   R-G4P-15      T-461-06-2 (46.1-fix-6) : budget GLOBAL d'entrées examinées (`BORNE_ENTREES_G4P`) — 800 liens durs d'une définition juge sous quatre sous-dossiers, ou le lab et le
#                 compte de 300 entrées chacun (sous la borne chacun, au-dessus ensemble : le budget est global et décompte les entrées non candidates) -> JUGÉS aux deux
#                 événements ; leurs jumeaux (200 liens, deux portées de 100 entrées) -> silence
#   R-G4P-19      46.1-fix-6 passe 2 : l'énumération d'UN dossier est bornée AVANT sa liste complète (`os.scandir` arrêté à 1001 noms ; un compte de noms lus, jamais une durée) —
#                 1500 entrées non `.md` : jugé, 1001 noms lus au plus ; jumeau de 300 : lu en entier, silence ; R-G4P-15 gagne la frontière 511/512 (silence) et 513 (jugé)
#   R-G4P-20      46.1-fix-6 passe 3 (P461-MGR-D-09, point fixe) : grille générative de formes de lab (1x900, 1x2000, 16x1001, 256x10, 300x3, 10 niveaux, mixte, lien, 300+600) sur une
#                 copie INSTRUMENTÉE (noms lus et lstat comptés, jamais une durée) : verdict jugé dès qu'un budget est dépassé et travail total <= une constante globale ; MUT-G4P-TRONQUE-ARRET,
#                 MUT-G4P-TRAVAIL-PAR-DOSSIER et MUT-G4P-TRAVAIL-LSTAT le tuent
#   R-G4P-16      T-461-07-1 (46.1-fix-6) : config.json de plus de 1 Mio dans le lab du cwd, projet de session adhérent -> jugé dans le projet (UNE ligne `adhesion-indeterminee`) ; aucun
#                 autre lab adhérent -> le comportement d'avant (silence de SubagentStop, repli de SubagentHandback) TRACÉ (`adhesion-indeterminee-sans-lab`, aucun jugement) ; jumeau : aucune ligne
#   R-G4P-17      verrou de l'état tenu par un autre processus (46.1-fix-6) : deny G4P au hand-back, block G4P à l'arrêt (la décision sans état), erreur d'état TRACÉE (`erreur-etat-g4p`) ;
#                 verrou libre : même décision, aucune ligne d'erreur
#   R-G4P-18      `file_path` / `notebook_path` du tool_input d'un SubagentHandback jamais dans la dérivation du lab (46.1-fix-6) : hors lab, lab dev, autre lab adhérent, notebook_path,
#                 `~utilisateur/…`, avec le cwd dans un lab adhérent puis hors lab et le projet adhérent -> jugé dans le lab du cwd ou du projet
#   R-CANG-G4P    check-gates-alive.sh : cas G4P-handback, G4P-stop et G4P-sequence (producteur synthétique `canary-producteur` doté de Bash) ; état livré : observation,
#                 code 3 ; copie armée : deny, block puis la séquence du compteur (blocage unique, passage tracé, non-rejugement après hand-back), code 3 ; evaluer_g4p
#                 neutralisé : signal qui nomme G4P ; compteur neutralisé (`# g4p-compteur`) : signal (code 0, UNE ligne) qui nomme G4P-sequence et aucun autre cas (46.1-10, P461-D-04b)
# Mutants (chacun tué par un contrôle, trace assertion · attendu (original) · obtenu (mutant)) :
#   MUT-CANG-SEQUENCE (la méthode de séquence du canary réduite au premier arrêt -> R-CANG-G4P), MUT-G4P-GRAMMAIRE (la ligne qui suit la commande n'est plus jugée -> R-G4P-GRAM-02), MUT-G4P-FERMETURE (un bloc non fermé compte -> R-G4P-GRAM-02),
#   MUT-G4P-VERDICT (evaluer_g4p ne rend jamais de verdict -> R-G4P-01), MUT-G4P-AUTO (garde du mode auto retirée -> R-G4P-05), MUT-G4P-ROLE (juges et
#   managers inclus -> R-G4P-03), MUT-G4P-CAPACITE (contrôle de Bash retiré -> R-G4P-03), MUT-G4P-CODE2 (sortie SubagentStop en code 2 -> R-G4P-04),
#   MUT-G4P-ADHESION (adhésion forcée, commande sans pré-filtre -> R-G4P-08), MUT-G4P-UNION (arrêt au premier niveau qui trouve, « rôles différents -> inconnu » :
#   l'ancienne résolution -> R-G4P-09), MUT-G4P-INCOMPLET (`# g4p-incomplet` toujours faux -> R-G4P-09 « index tronqué »), MUT-G4P-NON-LISTABLE (l'erreur de liste
#   rend une portée vide -> R-G4P-14 « racine du lab non listable »), MUT-G4P-ILLISIBLE (`# g4p-illisible` neutralisé -> R-G4P-09 « définition illisible »),
#   MUT-G4P-RECURSIF (pas de descente dans les sous-dossiers -> R-G4P-09 « leurre en sous-dossier »), MUT-G4P-TOUS-EXCLUS (exclusion dès UN candidat juge ou manager
#   -> R-G4P-09 « leurre »), MUT-G4P-AUCUNE (aucun candidat : jugé -> R-G4P-09 « 0 définition »),
#   MUT-G4P-ENTREES (`# g4p-entrees` -> R-G4P-15), MUT-G4P-ADHESION-PAR-LAB (`# g4p-adhesion-par-lab` : l'exception d'adhésion n'est plus attrapée par lab) et MUT-G4P-INDETERMINE-SANS-LAB /
#   -TRACE / -LAB (les trois traces et la sortie du cas sans lab -> R-G4P-16), MUT-G4P-ETAT-VERROU-BLOQUANT (LOCK_EX seul) et MUT-G4P-ETAT-DELAI (la reprise ne s'arrête plus -> R-G4P-17),
#   MUT-G4P-SANS-CHEMIN (`# g4p-sans-chemin` : le chemin du tool_input redevient une source -> R-G4P-18), MUT-G4P-EVENEMENTS (`# a3-evenements` : le hand-back n'est plus sans chemin -> R-G4P-10 « noyau »),
#   MUT-G4P-PROJET (`# a3-projet-lu` : l'argument 5 ignoré -> R-G4P-10 « noyau »), MUT-G4P-LAB-JUGEMENT (`# a3-lab-jugement` : le projet avant le cwd -> R-G4P-10 « deux
#   labs adhérents »), MUT-G4P-PROJET-ABSOLU (`# a3-projet-absolu` toujours vrai -> R-G4P-10 « relatif »), MUT-G4P-UNION-LABS (`# a3-union-labs` : seul le lab de jugement
#   fournit des agents -> R-G4P-10 « agent du seul lab du projet »), MUT-G4P-CWD-PROCESSUS (`# a3-cwd-payload` : repli sur le cwd du processus -> R-G4P-10 « payload sans cwd »).
# Variables : VF_G4P_SECTIONS=<liste> pour ne rejouer qu'une partie (sections : gram, base, stop, canary, mutants_gram, mutants_base, mutants_stop).
# Portable GNU/BSD (P45-D-16) : ni `stat -f/-c`, ni `sed -i`, ni `timeout`, ni `readlink -f` ; tout le travail fin est fait par Python (PYBIN).
# Lançable depuis tout cwd. Piège CI (`bash -e {0}`) : jamais `cmd && { … }` nu.
set -uo pipefail

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS_DIR="$(cd "$TESTS_DIR/.." && pwd)"
HOOK="$SCRIPTS_DIR/planning-hook.sh"
HOOKS_JSON="$SCRIPTS_DIR/../hooks/hooks.json"
SETTINGS_LAB="$SCRIPTS_DIR/../settings.json"
[ -f "$HOOKS_JSON" ] || HOOKS_JSON=""
[ -f "$SETTINGS_LAB" ] || SETTINGS_LAB=""

PYBIN=python3
case "$(command -v python3 2>/dev/null)" in
  ''|*WindowsApps*)
    if command -v python >/dev/null 2>&1; then PYBIN=python
    else echo "[test-g4p-sortie-brute] python3 requis" >&2; exit 1; fi
    ;;
esac

pass=0; fail=0
ko() {
  echo "  ✗ $1"
  echo "    assertion : $2"
  echo "    attendu   : $3"
  echo "    obtenu    : $4"
  fail=$((fail+1))
}

WORK="$(mktemp -d)"
trap 'chmod -R u+rwx "$WORK" 2>/dev/null; rm -rf "$WORK"' EXIT   # les dossiers rendus illisibles par R-G4P-14 reçoivent leurs droits avant le nettoyage
T_DEBUT="$(date +%s)"

AIDES="$WORK/aides.py"
cat > "$AIDES" <<'PY_AIDES_G4P_EOF'
import ast
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import urllib.parse
from concurrent.futures import ThreadPoolExecutor

TOKEN = "{{VF_SCRIPTS}}"
ABSENT = object()   # message absent du tool_input (jamais une chaîne)


def okmut(ident, trace):
    print("  ✓ MUT-%s TUÉ — %s" % (ident, trace))


def komut(ident, assertion, attendu, obtenu):
    print("  ✗ MUT-%s NON TUÉ" % ident)
    print("    assertion : " + assertion)
    print("    attendu (original) : " + attendu)
    print("    obtenu (mutant)     : " + obtenu)


def ok(libelle):
    print("  ✓ " + libelle)


def ko(libelle, assertion, attendu, obtenu):
    print("  ✗ " + libelle)
    print("    assertion : " + str(assertion))
    print("    attendu   : " + str(attendu))
    print("    obtenu    : " + str(obtenu))


def court(octets, n=200):
    texte = octets.decode("utf-8", "replace") if isinstance(octets, bytes) else str(octets)
    texte = texte.replace("\n", "\\n")
    return texte if len(texte) <= n else texte[:n] + "…(+" + str(len(texte) - n) + ")"


# --- Payloads du harnais -----------------------------------------------------------------------------------------
# P461-D-04 (46.1-09) : le repli SubagentStop de G4′ tient un compteur par (session_id, agent_id). Un cas qui rejoue plusieurs événements d'agent dans un même
# lab porte donc un `agent_id` PROPRE : par défaut (`AUTO`) un identifiant neuf à chaque appel, jamais une constante partagée ; un identifiant explicite
# (ou `None`, ou `""`) reste possible pour les cas qui le fixent exprès (R-G4P-11, R-G4P-12, agent anonyme de R-G4P-03).
AUTO = object()
_N_ID_CAS = [0]


def id_cas():
    _N_ID_CAS[0] += 1
    return "agent-cas-%d" % _N_ID_CAS[0]


def payload_handback(cwd, agent_type, message, agent_id=AUTO, mode="default"):
    """PreToolUse de SubagentHandback : le rapport est `tool_input.message`. `agent_type` None : fil principal (ni agent_id ni agent_type)."""
    obj = {"session_id": "sess-test", "transcript_path": "transcript.jsonl", "cwd": cwd, "prompt_id": "prompt-test", "permission_mode": mode}
    agent_id = id_cas() if agent_id is AUTO else agent_id
    if agent_type is not None:
        if agent_id is not None:
            obj["agent_id"] = agent_id
        obj["agent_type"] = agent_type
    obj["hook_event_name"] = "PreToolUse"
    obj["tool_name"] = "SubagentHandback"
    obj["tool_input"] = {} if message is ABSENT else {"message": message}
    obj["tool_use_id"] = "toolu_test"
    return json.dumps(obj, separators=(",", ":"), ensure_ascii=False).encode("utf-8")


def payload_stop(cwd, agent_type, message, agent_id=AUTO, mode="default", actif=False):
    """SubagentStop (46-RECHERCHE-HOOKS §2) : `last_assistant_message` est le rapport ; `mode` None : `permission_mode` absent ; `message` ABSENT : la
    clé est omise. `agent_type` None : ni agent_id ni agent_type (fil principal). `actif` : valeur de `stop_hook_active` (ABSENT : clé omise)."""
    obj = {"session_id": "sess-test", "transcript_path": "transcript.jsonl", "cwd": cwd}
    if mode is not None:
        obj["permission_mode"] = mode
    obj.update({"hook_event_name": "SubagentStop"})
    if actif is not ABSENT:
        obj["stop_hook_active"] = actif
    agent_id = id_cas() if agent_id is AUTO else agent_id
    if agent_type is not None:
        if agent_id is not None:
            obj["agent_id"] = agent_id
        obj["agent_type"] = agent_type
    obj["agent_transcript_path"] = "sub.jsonl"
    if message is not ABSENT:
        obj["last_assistant_message"] = message
    return json.dumps(obj, separators=(",", ":"), ensure_ascii=False).encode("utf-8")


def payload_ecriture(cwd, chemin):
    obj = {"session_id": "sess-test", "transcript_path": "transcript.jsonl", "cwd": cwd, "prompt_id": "prompt-test", "permission_mode": "default",
           "hook_event_name": "PreToolUse", "tool_name": "Write", "tool_input": {"file_path": chemin, "content": "x"}, "tool_use_id": "toolu_test"}
    return json.dumps(obj, separators=(",", ":"), ensure_ascii=False).encode("utf-8")


def classer(rc, out):
    """`silence`, `avertit` (additionalContext sans décision), `deny`, `block` (SubagentStop : `decision: block` + `reason`), ou `autre:...`."""
    if rc != 0:
        return "autre:rc=%d" % rc
    if out == b"":
        return "silence"
    try:
        doc = json.loads(out.decode("utf-8"))
    except ValueError:
        return "autre:document"
    if isinstance(doc, dict) and doc.get("decision") == "block":
        return "block" if isinstance(doc.get("reason"), str) and set(doc) == {"decision", "reason"} else "autre:block-malforme"
    try:
        s = doc["hookSpecificOutput"]
    except (KeyError, TypeError):
        return "autre:document"
    if s.get("hookEventName") != "PreToolUse":
        return "autre:enveloppe"
    if s.get("permissionDecision") == "deny":
        return "deny"
    if "permissionDecision" in s or "permissionDecisionReason" in s:
        return "autre:decision"
    if isinstance(s.get("additionalContext"), str):
        return "avertit"
    return "autre:enveloppe"


def raison_de(out):
    return json.loads(out.decode("utf-8"))["hookSpecificOutput"]["permissionDecisionReason"]


# --- Corps Python du hook, mutants ---------------------------------------------------------------------------------
def corps_python(texte, marqueur="PY_PLANNING_HOOK_EOF"):
    corps, dedans = [], False
    for l in texte.split("\n"):
        if l == marqueur:
            dedans = False
        if dedans:
            corps.append(l)
        if l.endswith("<<'" + marqueur + "'"):
            dedans = True
    return "\n".join(corps) + "\n"


REGEX_ARMEMENT = r'^(ARMEMENT_(?:G6|G5|G1|G7|ROLE|G3|G4|G4P) = )"(?:observe|armed)"'


def observe_partout(texte):
    return re.sub(REGEX_ARMEMENT, r'\1"observe"', texte, flags=re.M)


class Ctx:
    def __init__(self, scripts_dir, hooks_json, work, settings_lab):
        self.scripts_dir = scripts_dir
        self.hooks_json = hooks_json
        self.settings_lab = settings_lab
        self.work = work
        self.hook = os.path.join(scripts_dir, "planning-hook.sh")
        self.home = os.path.join(work, "home")
        os.makedirs(self.home, exist_ok=True)
        self.cache = os.path.join(work, "cache-suite")
        os.makedirs(self.cache, exist_ok=True)
        self._forcees = {}
        self._n = 0
        self.sauts = 0   # cas et mutants SAUTÉS (accès non refusé sous root), comptés, jamais verts
        self.originaux = {}   # résultat des contrôles sur le script réel, calculé une fois (les mutants le comparent)
        self.cmd = None
        self.cmd_np = None
        # P461-D-03 : la base expose un CLAUDE_PROJECT_DIR absolu NEUTRE (dossier hors de tout lab) ; tous les cas existants gardent la sémantique « cwd seul »,
        # sans ligne de repli. Une valeur `None` d'`extra_env` retire la variable de l'environnement.
        self.neutre = os.path.join(work, "projet-neutre")
        os.makedirs(self.neutre, exist_ok=True)

    def unique(self, prefixe):
        self._n += 1
        return os.path.join(self.work, prefixe + "-" + str(self._n))

    def charger_commande(self):
        source = self.hooks_json or self.settings_lab
        if not source:
            return None
        d = json.load(open(source, encoding="utf-8"))
        cands = [h["command"] for g in d.get("hooks", {}).get("PreToolUse", []) for h in g.get("hooks", [])
                 if "planning-hook.sh" in h.get("command", "")]
        if len(cands) != 1:
            return None
        self.cmd = cands[0]
        # Pré-filtre hors adhésion : les cas de cette suite mesurent le CŒUR et les gates, rejoués par la couche shell d'avant le pré-filtre (le bloc
        # retiré, octet pour octet) ; la commande COMPLÈTE est gardée par test-planning-prefilter.sh et par R-REFERENCE du canary.
        appel, debut = "vf_pre && exit 0\n", "_pn='\n'\nvf_pp()"
        if self.cmd.count(appel) != 1 or self.cmd.count(debut) != 1 or self.cmd.index(debut) > self.cmd.index(appel):
            return None
        self.cmd_np = self.cmd[:self.cmd.index(debut)] + self.cmd[self.cmd.index(appel) + len(appel):]
        return self.cmd

    def env(self, extra=None):
        env = {"PATH": os.environ.get("PATH", "/usr/bin:/bin"), "HOME": self.home, "XDG_CACHE_HOME": self.cache, "CLAUDE_PROJECT_DIR": self.neutre}
        if os.environ.get("TMPDIR"):
            env["TMPDIR"] = os.environ["TMPDIR"]
        if extra:
            env.update(extra)
        return {cle: valeur for cle, valeur in env.items() if valeur is not None}

    def lancer(self, entree, cwd=None, dossier=None, extra_env=None):
        """Rejoue la commande enregistrée TELLE QUELLE sous /bin/sh -c, avec le script du dossier donné (défaut : le script réel)."""
        d = dossier or self.scripts_dir
        if TOKEN in self.cmd_np:
            texte, extra = self.cmd_np.replace(TOKEN, "'" + d + "'"), {}
        else:
            proj = self.unique("proj")
            os.makedirs(os.path.join(proj, ".claude"), exist_ok=True)
            os.symlink(d, os.path.join(proj, ".claude", "scripts"))
            texte, extra = self.cmd_np, {"CLAUDE_PROJECT_DIR": proj}
        env = self.env(dict(extra, **(extra_env or {})))
        p = subprocess.run(["/bin/sh", "-c", texte], input=entree, stdout=subprocess.PIPE,
                           stderr=subprocess.PIPE, env=env, cwd=cwd, timeout=120)
        return p.returncode, p.stdout, p.stderr

    def copie_forcee(self, dossier_scripts, valeur):
        """Copie du script du dossier donné dont les huit constantes ARMEMENT_* valent `valeur` (`observe` ou `armed`) : les cas de gate ne
        dépendent jamais de l'état livré."""
        cle = (dossier_scripts, valeur)
        if cle not in self._forcees:
            texte = open(os.path.join(dossier_scripts, "planning-hook.sh"), encoding="utf-8").read()
            texte, n = re.subn(REGEX_ARMEMENT, r'\1"' + valeur + '"', texte, flags=re.M)
            if n != 8:
                raise RuntimeError("huit constantes ARMEMENT_* attendues, %d trouvée(s)" % n)
            d = self.unique("force-" + valeur)
            os.makedirs(d, exist_ok=True)
            with open(os.path.join(d, "planning-hook.sh"), "w", encoding="utf-8") as fh:
                fh.write(texte)
            os.chmod(os.path.join(d, "planning-hook.sh"), 0o755)
            self._forcees[cle] = d
        return self._forcees[cle]


def make_hook_mutant(ctx, ident, motif, remplacement, base=None):
    """Copie du hook (celui du dossier `base`, défaut le hook réel) dont l'UNIQUE ligne portant `motif` (fixe) est remplacée par `remplacement`
    (indentation conservée) ; `bash -n` et la compilation du corps Python extrait doivent passer. Un motif ambigu ou absent, ou un mutant identique,
    est un KO nommé."""
    source = os.path.join(base, "planning-hook.sh") if base else ctx.hook
    original = observe_partout(open(source, encoding="utf-8").read())
    lignes = original.split("\n")
    idx = [i for i, l in enumerate(lignes) if motif in l]
    if len(idx) != 1 or original.count(motif) != 1:
        return None, "MOTIF AMBIGU OU ABSENT (lignes=%d, occurrences=%d)" % (len(idx), original.count(motif))
    ligne = lignes[idx[0]]
    lignes[idx[0]] = ligne[: len(ligne) - len(ligne.lstrip())] + remplacement
    mute = "\n".join(lignes)
    if mute == original:
        return None, "NON OPPOSABLE (identique)"
    dossier = ctx.unique("mut-" + ident.lower())
    os.makedirs(dossier, exist_ok=True)
    chemin = os.path.join(dossier, "planning-hook.sh")
    with open(chemin, "w", encoding="utf-8") as fh:
        fh.write(mute)
    os.chmod(chemin, 0o755)
    p = subprocess.run(["bash", "-n", chemin], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if p.returncode != 0:
        return None, "bash -n ÉCHOUE : " + court(p.stderr)
    try:
        compile(corps_python(mute), chemin, "exec")
    except SyntaxError as e:
        return None, "SyntaxError du corps Python : " + str(e)
    return dossier, None


# --- Journal d'observation, labs, agents ------------------------------------------------------------------------------
def journal_de(cache):
    return os.path.join(cache, "vibeflow", "gates-observation", "observation.log")


def lignes_journal(cache):
    chemin = journal_de(cache)
    if not os.path.exists(chemin):
        return []
    return [l for l in open(chemin, encoding="utf-8").read().split("\n") if l]


def dossier_neuf(ctx, prefixe):
    d = ctx.unique(prefixe)
    os.makedirs(d, exist_ok=True)
    return d


def ecrire(chemin, contenu):
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    with open(chemin, "w", encoding="utf-8") as fh:
        fh.write(contenu)


def def_agent(nom, tools=None, disallowed=None, interne=False):
    """Définition d'agent synthétique (frontmatter lu par le hook : `name`, `vf-internal`, `tools`, `disallowedTools`). `tools=None` : aucun champ
    `tools:` (l'agent hérite des outils de la session)."""
    lignes = ["---", "name: " + nom, "description: agent synthétique d'un cas de test, jamais exécuté"]
    if interne:
        lignes.append("vf-internal: true")
    if tools is not None:
        lignes.append("tools: " + tools)
    if disallowed is not None:
        lignes.append("disallowedTools: " + disallowed)
    lignes += ["---", "Corps.", ""]
    return "\n".join(lignes)


AGENTS = {
    # Dans le périmètre de G4′ (worker ou producteur, Bash disponible)
    "producteur-bash": def_agent("producteur-bash", tools="Read, Bash"),
    "worker-bash": def_agent("worker-bash", tools="Read, Bash", interne=True),
    "producteur-sans-champ": def_agent("producteur-sans-champ"),
    "producteur-bash-forme": def_agent("producteur-bash-forme", tools="Read, Bash(git status)"),
    "producteur-flux": def_agent("producteur-flux", tools="[Read, Bash]"),
    "producteur-puces": "---\nname: producteur-puces\ndescription: agent synthétique d'un cas de test, jamais exécuté\ntools:\n  - Read\n  - Bash\n---\nCorps.\n",
    # Hors périmètre : un juge ou un manager qui a Bash, un agent sans Bash ; jugées (P461-D-02) : une allowlist ou une définition illisible
    "juge-bash": def_agent("juge-bash", tools="Read, Bash", disallowed="Write, Edit"),
    "manager-bash": def_agent("manager-bash", tools="Read, Bash, Agent(worker-bash)"),
    "worker-sans-bash": def_agent("worker-sans-bash", tools="Read, Grep", interne=True),
    "producteur-sans-bash": def_agent("producteur-sans-bash", tools="Read, Write"),
    "producteur-interdit-bash": def_agent("producteur-interdit-bash", tools="Read, Bash", disallowed="Bash"),
    "producteur-sans-champ-interdit": def_agent("producteur-sans-champ-interdit", disallowed="Bash"),
    "producteur-allowlist-illisible": def_agent("producteur-allowlist-illisible", tools="Read, Bash("),
    "illisible": "---\nname: illisible\ndescription: frontmatter jamais refermé\ntools: Read, Bash\n",
}
# P461-D-02 : une définition illisible (frontmatter jamais refermé) et une allowlist illisible sont JUGÉES (l'indétermination ne fait plus taire G4′) ;
# un nom sans aucune définition (index complet) reste hors périmètre.
HORS_PERIMETRE = ("juge-bash", "manager-bash", "worker-sans-bash", "producteur-sans-bash", "producteur-interdit-bash", "producteur-sans-champ-interdit",
                  "agent-inconnu")
DANS_PERIMETRE = ("producteur-bash", "worker-bash", "producteur-sans-champ", "producteur-bash-forme", "producteur-flux", "producteur-puces",
                  "illisible", "producteur-allowlist-illisible")


def fabriquer_lab(ctx, nom, adherent=True, agents=None):
    """Lab jetable : `.planning/config.json` (adhérent cycles-v1, sinon dev) et les définitions d'agents `agents` {nom: texte} sous `.claude/agents/`."""
    racine = ctx.unique("lab-" + nom)
    ecrire(os.path.join(racine, ".planning", "config.json"), '{"planning_version": "%s"}' % ("cycles-v1" if adherent else "2.0"))
    for agent, texte in (AGENTS if agents is None else agents).items():
        ecrire(os.path.join(racine, ".claude", "agents", agent + ".md"), texte)
    return racine


def fautes_de_message(raison, lab):
    """Un message de refus ne porte ni le chemin absolu du lab, ni « no such file », ni « can't open » (P46-D-10, #60490)."""
    fautes = []
    if lab in raison or os.path.realpath(lab) in raison:
        fautes.append("chemin absolu du lab")
    bas = raison.casefold()
    for fragment in ("no such file", "can't open"):
        if fragment in bas:
            fautes.append(fragment)
    return fautes


def _dossier(ctx, script):
    return script if script else ctx.scripts_dir


def controle_temoin(ctx, script):
    """Témoin : Write d'une cible neutre d'un lab adhérent -> silence (aucun mutant de G4′ ne l'affecte)."""
    lab = fabriquer_lab(ctx, "temoin")
    rc, out, err = ctx.lancer(payload_ecriture(lab, os.path.join(lab, ".planning", "notes.md")), cwd=lab, dossier=_dossier(ctx, script))
    return classer(rc, out) == "silence" and not err, classer(rc, out)


def jouer_handback(ctx, dossier_hook, lab, agent_type, message, cache=None, agent_id=AUTO, mode="default"):
    extra = {"XDG_CACHE_HOME": cache} if cache else None
    return ctx.lancer(payload_handback(lab, agent_type, message, agent_id=agent_id, mode=mode), cwd=lab, dossier=dossier_hook, extra_env=extra)


# =================================================================================================
# Grammaire de la sortie brute : la fonction `sortie_brute_presente` du hook, extraite par ast (jamais une copie libre)
# =================================================================================================
def fonctions_grammaire(chemin_hook):
    """Espace de noms où `sortie_brute_presente` et `_delimiteur_ouvrant` du cœur Python du hook sont chargées depuis le TEXTE du script (celui du
    dossier jugé : le vrai ou un mutant)."""
    arbre = ast.parse(corps_python(open(chemin_hook, encoding="utf-8").read()))
    noeuds = [n for n in arbre.body if isinstance(n, ast.FunctionDef) and n.name in ("sortie_brute_presente", "_delimiteur_ouvrant")]
    if sorted(n.name for n in noeuds) != ["_delimiteur_ouvrant", "sortie_brute_presente"]:
        raise RuntimeError("sortie_brute_presente et _delimiteur_ouvrant attendues dans le cœur du hook")
    espace = {}
    exec(compile(ast.Module(body=noeuds, type_ignores=[]), chemin_hook, "exec"), espace)
    return espace


ACCEPTES = (
    ("bloc ``` : commande puis sortie", "```\n$ ls\nfichier.txt\n```"),
    ("bloc ~~~ : commande puis sortie", "~~~\n$ ls\nfichier.txt\n~~~"),
    ("fermeture plus longue que l'ouverture", "```\n$ ls\nfichier.txt\n`````"),
    ("ouverture de quatre, un bloc de trois dans la sortie", "````\n$ cat note.md\n```\n````"),
    ("étiquette de langage après l'ouverture", "```sh\n$ ls\nfichier.txt\n```"),
    ("étiquette après ~~~", "~~~bash\n$ pytest -q\n3 passed\n~~~"),
    ("prose avant, un bloc sans commande, un bloc conforme, prose après",
     "Voici le résultat.\n```\nsimple texte\n```\nfini\n```bash\n$ pytest -q\n3 passed\n```\nmerci"),
    ("lignes vides autour de la commande et de la sortie", "```\n\n$ ls\n\nfichier.txt\n\n```"),
    ("bloc indenté", "  ```\n  $ ls\n  fichier.txt\n  ```"),
    ("fins de ligne CRLF", "```\r\n$ ls\r\nfichier.txt\r\n```\r\n"),
    ("fermeture suivie de blancs", "```\n$ ls\nfichier.txt\n```   \n"),
    ("une seule ligne de sortie, plusieurs ensuite", "```\n$ make\nok\nencore\n```"),
    ("deux commandes dans le bloc : la seconde est de la sortie après la première sortie", "```\n$ a\nsortie\n$ b\nsortie\n```"),
)

REFUSES = (
    ("bloc sans ligne `$ `", "```\nls\nfichier.txt\n```"),
    ("commande sans sortie (fermeture juste après)", "```\n$ ls\n```"),
    ("commande sans sortie, lignes vides puis fermeture", "```\n$ ls\n\n\n```"),
    ("deux commandes sans sortie entre elles", "```\n$ a\n$ b\nfichier.txt\n```"),
    ("bloc non fermé", "```\n$ ls\nfichier.txt\n"),
    ("`$ls` sans espace", "```\n$ls\nfichier.txt\n```"),
    ("`$ ` suivi de blancs", "```\n$ \nfichier.txt\n```"),
    ("`$ ` suivi de deux blancs avant la commande", "```\n$  ls\nfichier.txt\n```"),
    ("sortie hors du bloc", "```\n$ ls\n```\nfichier.txt"),
    ("commande en deuxième ligne non vide, après une ligne de texte", "```\nvoici\n$ ls\nfichier.txt\n```"),
    ("fermeture d'un autre caractère (``` fermé par ~~~)", "```\n$ ls\nfichier.txt\n~~~"),
    ("fermeture d'un autre caractère (~~~ fermé par ```)", "~~~\n$ ls\nfichier.txt\n```"),
    ("fermeture plus courte que l'ouverture", "````\n$ ls\nfichier.txt\n```"),
    ("ligne de trois accents graves avec du texte : pas une fermeture", "```\n$ ls\nfichier.txt\n``` fin"),
    ("ouverture dont l'étiquette porte un accent grave : pas une ouverture", "```$ ls```\nfichier.txt\n```"),
    ("commande dans un message sans bloc", "$ ls\nfichier.txt"),
    ("deux accents graves seulement", "``\n$ ls\nfichier.txt\n``"),
    ("message vide", ""),
    ("prose seule", "J'ai terminé le travail, tout fonctionne."),
    ("message non chaîne : liste", ["```\n$ ls\nfichier.txt\n```"]),
    ("message non chaîne : nombre", 3),
    ("message non chaîne : null", None),
    ("message non chaîne : objet", {"message": "```\n$ ls\nfichier.txt\n```"}),
)


def controle_gram_01(ctx, script):
    """Messages acceptés (fonction extraite du hook du dossier jugé) ; de bout en bout : un rapport conforme d'un producteur doté de Bash passe sur
    copie armée (silence, aucune ligne au journal)."""
    chemin = os.path.join(_dossier(ctx, script), "planning-hook.sh")
    f = fonctions_grammaire(chemin)["sortie_brute_presente"]
    fautes = []
    for nom, message in ACCEPTES:
        if f(message) is not True:
            fautes.append("accepté attendu : %s (%r) — rendu %r" % (nom, message, f(message)))
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    lab = fabriquer_lab(ctx, "gram-01")
    for nom, message in (ACCEPTES[1], ACCEPTES[4]):
        cache = dossier_neuf(ctx, "cache-gram-01")
        rc, out, err = jouer_handback(ctx, d, lab, "producteur-bash", message, cache=cache)
        if classer(rc, out) != "silence" or err or lignes_journal(cache):
            fautes.append("bout en bout (%s) : silence attendu — obtenu %s %s" % (nom, classer(rc, out), court(out)))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "%d messages acceptés par la fonction du hook (``` et ~~~, fermeture plus longue, étiquette, prose et autres blocs, lignes vides, bloc "
                          "indenté, CRLF) ; de bout en bout (~~~ puis ```sh) : silence sur copie armée" % len(ACCEPTES))


def controle_gram_02(ctx, script):
    """Jumeaux négatifs refusés par la fonction extraite du hook du dossier jugé ; de bout en bout : un rapport non conforme d'un producteur doté de
    Bash est refusé sur copie armée (UN deny `[planning-core] G4P :`), y compris un message non chaîne."""
    chemin = os.path.join(_dossier(ctx, script), "planning-hook.sh")
    f = fonctions_grammaire(chemin)["sortie_brute_presente"]
    fautes = []
    for nom, message in REFUSES:
        if f(message) is not False:
            fautes.append("refus attendu : %s (%r) — rendu %r" % (nom, message, f(message)))
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    lab = fabriquer_lab(ctx, "gram-02")
    for nom, message in (REFUSES[1], REFUSES[4], REFUSES[19], REFUSES[20], ("message absent du tool_input", ABSENT)):
        rc, out, err = jouer_handback(ctx, d, lab, "producteur-bash", message)
        v = classer(rc, out)
        if v != "deny" or err or not raison_de(out).startswith("[planning-core] G4P :"):
            fautes.append("bout en bout (%r) : deny G4P attendu — obtenu %s %s" % (message if message is not ABSENT else "<absent>", v, court(out)))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "%d jumeaux négatifs refusés par la fonction du hook (sans `$ `, sans sortie, deux commandes, non fermé, `$ls`, `$ ` + blancs, sortie hors "
                          "du bloc, commande après du texte, fermeture d'un autre caractère ou plus courte, message non chaîne) ; de bout en bout : deny G4P "
                          "(commande sans sortie, bloc non fermé, liste, nombre, message absent)" % len(REFUSES))


# =================================================================================================
# G4′ de bout en bout : observe puis armée
# =================================================================================================
RAPPORT_SANS_PREUVE = "J'ai terminé le travail, tout fonctionne."
RAPPORT_AVEC_PREUVE = "Travail terminé.\n```\n$ pytest -q\n3 passed in 0.12s\n```\n"


def controle_g4p_01(ctx, script):
    """Copie observe, lab adhérent, producteur doté de Bash, SubagentHandback sans sortie brute : silence, code 0, UNE ligne gate=G4P au journal ;
    avec sortie brute : aucune ligne."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    lab = fabriquer_lab(ctx, "g4p-01")
    for agent in ("producteur-bash", "worker-bash"):
        cache = dossier_neuf(ctx, "cache-g4p-01")
        rc, out, err = jouer_handback(ctx, d, lab, agent, RAPPORT_SANS_PREUVE, cache=cache)
        lignes = lignes_journal(cache)
        if rc != 0 or out != b"" or err:
            return False, "%s sans preuve : rc=%d stdout=%s stderr=%s" % (agent, rc, court(out), court(err))
        if len(lignes) != 1:
            return False, "%s sans preuve : %d ligne(s) au journal (attendu 1)" % (agent, len(lignes))
        for motif in ("  gate=G4P  ", "  chemin=agents/" + agent + "  ", "  outil=SubagentHandback  "):
            if motif not in lignes[0]:
                return False, "la ligne ne porte pas %r : %s" % (motif, lignes[0])
        cache = dossier_neuf(ctx, "cache-g4p-01b")
        rc, out, err = jouer_handback(ctx, d, lab, agent, RAPPORT_AVEC_PREUVE, cache=cache)
        if rc != 0 or out != b"" or err or lignes_journal(cache):
            return False, "%s avec preuve : rc=%d stdout=%s lignes=%s" % (agent, rc, court(out), lignes_journal(cache))
    return True, "copie observe : silence, code 0, UNE ligne gate=G4P (chemin agents/<agent>, outil SubagentHandback) sans sortie brute, aucune avec"


def controle_g4p_02(ctx, script):
    """Copie armée, même cas : UN deny `[planning-core] G4P :` qui nomme l'agent et la marche à suivre, journal d'observation vide ; avec sortie brute :
    passage."""
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    lab = fabriquer_lab(ctx, "g4p-02")
    fautes = []
    for agent in ("producteur-bash", "worker-bash"):
        cache = dossier_neuf(ctx, "cache-g4p-02")
        rc, out, err = jouer_handback(ctx, d, lab, agent, RAPPORT_SANS_PREUVE, cache=cache)
        v = classer(rc, out)
        if v != "deny" or err or len(out.splitlines()) != 1:
            fautes.append("%s sans preuve : %s stderr=%s %s" % (agent, v, court(err), court(out)))
            continue
        raison = raison_de(out)
        manque = [m for m in ("[planning-core] G4P :", agent, "sortie de commande brute", "$ <commande>", "deroger-gate.sh --gate=G4P --chemin=agents/" + agent)
                  if m not in raison]
        if manque:
            fautes.append("%s : la raison ne porte pas %s : %s" % (agent, manque, raison))
        fautes.extend("%s : %s" % (agent, f) for f in fautes_de_message(raison, lab))
        if lignes_journal(cache):
            fautes.append("%s : un refus a écrit au journal d'observation" % agent)
        rc, out, err = jouer_handback(ctx, d, lab, agent, RAPPORT_AVEC_PREUVE)
        if classer(rc, out) != "silence" or err:
            fautes.append("%s avec preuve : silence attendu — obtenu %s %s" % (agent, classer(rc, out), court(out)))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "copie armée : UN deny « [planning-core] G4P : » qui nomme l'agent, la sortie de commande brute, « $ <commande> » et la dérogation "
                          "nominative (agents/<agent>) ; aucun chemin absolu ; avec sortie brute : silence")


# =================================================================================================
# Périmètre, repli SubagentStop, dérogation, erreur interne, lab dev
# =================================================================================================
def jouer_stop(ctx, dossier_hook, lab, agent_type, message, cache=None, agent_id=AUTO, mode="default", actif=False):
    extra = {"XDG_CACHE_HOME": cache} if cache else None
    return ctx.lancer(payload_stop(lab, agent_type, message, agent_id=agent_id, mode=mode, actif=actif), cwd=lab, dossier=dossier_hook, extra_env=extra)


def raison_block(out):
    return json.loads(out.decode("utf-8"))["reason"]


def controle_g4p_03(ctx, script):
    """Périmètre (copie armée, rapport sans sortie brute) : juge et manager qui ont Bash, worker et producteur sans Bash (champ `tools:` sans Bash, ou
    Bash dans `disallowedTools`), agent inconnu, fil principal, `agent_type` vide, `agent_id` absent ou vide -> aucun refus de G4P (PreToolUse et
    SubagentStop) ; worker doté de Bash, producteur sans champ `tools:`, formes `Bash(…)`, liste en ligne et en puces, allowlist illisible et définition
    illisible (P461-D-02 : l'indétermination est jugée) -> refus."""
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    lab = fabriquer_lab(ctx, "g4p-03")
    fautes = []
    for agent in HORS_PERIMETRE:
        for nom, jouer in (("SubagentHandback", jouer_handback), ("SubagentStop", jouer_stop)):
            rc, out, err = jouer(ctx, d, lab, agent, RAPPORT_SANS_PREUVE)
            if classer(rc, out) != "silence" or err:
                fautes.append("hors périmètre %s %s : silence attendu — obtenu %s %s" % (agent, nom, classer(rc, out), court(out)))
    anonymes = (("fil principal (ni agent_id ni agent_type)", None, "agent-test"), ("agent_type vide", "", "agent-test"),
                ("agent_id absent", "producteur-bash", None), ("agent_id vide", "producteur-bash", ""))
    for libelle, agent, ident in anonymes:
        for nom, jouer in (("SubagentHandback", jouer_handback), ("SubagentStop", jouer_stop)):
            rc, out, err = jouer(ctx, d, lab, agent, RAPPORT_SANS_PREUVE, agent_id=ident)
            if classer(rc, out) != "silence" or err:
                fautes.append("%s %s : silence attendu — obtenu %s %s" % (libelle, nom, classer(rc, out), court(out)))
    for agent in DANS_PERIMETRE:
        rc, out, err = jouer_handback(ctx, d, lab, agent, RAPPORT_SANS_PREUVE)
        if classer(rc, out) != "deny" or err or not raison_de(out).startswith("[planning-core] G4P :") or agent not in raison_de(out):
            fautes.append("dans le périmètre %s SubagentHandback : deny G4P attendu — obtenu %s %s" % (agent, classer(rc, out), court(out)))
        rc, out, err = jouer_stop(ctx, d, lab, agent, RAPPORT_SANS_PREUVE)
        if classer(rc, out) != "block" or err or not raison_block(out).startswith("[planning-core] G4P :"):
            fautes.append("dans le périmètre %s SubagentStop : block G4P attendu — obtenu %s %s" % (agent, classer(rc, out), court(out)))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "hors périmètre, aucun refus aux deux événements : %s ; fil principal, agent_type vide, agent_id absent ou vide ; dans le périmètre, refus aux deux "
                          "événements : %s" % (", ".join(HORS_PERIMETRE), ", ".join(DANS_PERIMETRE)))


AGENTS_09 = {
    # Deux définitions de même `name:` dans le même dossier : un juge et un worker doté de Bash (le leurre) ; deux producteurs dont le premier trié n'a pas Bash
    "leurre-juge": def_agent("leurre", tools="Read, Bash", disallowed="Write, Edit"),
    "leurre-worker": def_agent("leurre", tools="Read, Bash", interne=True),
    "aa-doublon": def_agent("doublon", tools="Read"),
    "zz-doublon": def_agent("doublon", tools="Read, Bash"),
}
EVENEMENTS_09 = (("SubagentHandback", payload_handback), ("SubagentStop", payload_stop))


def agent_juge(nom):
    return def_agent(nom, tools="Read, Bash", disallowed="Write, Edit")


def agent_manager(nom):
    return def_agent(nom, tools="Read, Bash, Agent(worker-bash)")


def agent_worker(nom):
    return def_agent(nom, tools="Read, Bash", interne=True)


def agent_worker_sans_bash(nom):
    return def_agent(nom, tools="Read, Grep", interne=True)


def _attendu_juge(evenement, rc, out, err):
    """Faute (texte) si le rapport sans preuve n'est pas refusé par G4P à cet événement, None sinon."""
    verdict = classer(rc, out)
    if evenement == "SubagentHandback":
        if verdict != "deny" or err or not raison_de(out).startswith("[planning-core] G4P :"):
            return "deny G4P attendu — obtenu %s %s" % ("silence" if verdict == "silence" else verdict, court(out))
    elif verdict != "block" or err or not raison_block(out).startswith("[planning-core] G4P :"):
        return "block G4P attendu — obtenu %s %s" % ("silence" if verdict == "silence" else verdict, court(out))
    return None


def cas_g4p(ctx, dossier_hook, fautes, libelle, lab, agent, attendu, home=None):
    """Un cas du banc de G4′ aux DEUX événements (SubagentHandback puis SubagentStop), copie armée, rapport sans sortie brute : `attendu` vaut `juge`
    (deny puis block, message de G4P) ou `silence` (octet vide, stderr vide). `home` : le compte du cas (sinon celui de la suite). Les fautes
    s'ajoutent à `fautes` sous la forme « libellé événement : attendu — obtenu »."""
    extra = {"HOME": home} if home else None
    for evenement, fabrique in EVENEMENTS_09:
        rc, out, err = ctx.lancer(fabrique(lab, agent, RAPPORT_SANS_PREUVE), cwd=lab, dossier=dossier_hook, extra_env=extra)
        if attendu == "juge":
            faute = _attendu_juge(evenement, rc, out, err)
        elif classer(rc, out) == "silence" and not err:
            faute = None
        else:
            faute = "silence attendu — obtenu %s %s" % (classer(rc, out), court(out))
        if faute:
            fautes.append("%s %s : %s" % (libelle, evenement, faute))


def copie_remplacee(ctx, dossier_scripts, ancien, nouveau, prefixe):
    """Copie du hook du dossier donné où l'UNIQUE occurrence de `ancien` devient `nouveau` (une borne abaissée) ; une occurrence absente ou multiple
    est une erreur de la suite, jamais un cas passé à vide."""
    cle = ("remplacee", dossier_scripts, ancien, nouveau)
    if cle not in ctx._forcees:
        texte = open(os.path.join(dossier_scripts, "planning-hook.sh"), encoding="utf-8").read()
        if texte.count(ancien) != 1:
            raise RuntimeError("copie à borne abaissée : %d occurrence(s) de %r" % (texte.count(ancien), ancien))
        d = ctx.unique("remplacee-" + prefixe)
        os.makedirs(d, exist_ok=True)
        with open(os.path.join(d, "planning-hook.sh"), "w", encoding="utf-8") as fh:
            fh.write(texte.replace(ancien, nouveau))
        os.chmod(os.path.join(d, "planning-hook.sh"), 0o755)
        ctx._forcees[cle] = d
    return ctx._forcees[cle]


def controle_g4p_09(ctx, script):
    """R-G4P-09 (P461-D-02, banc complet de chaque règle), copie armée, rapport sans sortie brute, aux DEUX événements. JUGÉS : index tronqué (1001
    fichiers, la définition au-delà de la borne), budget d'octets épuisé (copie à budget abaissé), borne de dossiers dépassée (257 sous-dossiers),
    définition illisible, allowlist illisible, une définition worker doté de Bash, deux définitions dont un worker doté de Bash et un juge, `tools:`
    absent, deux producteurs dont le premier trié n'a pas Bash, leurre de portée compte (dans les deux sens), leurre en sous-dossier, agent de plugin.
    EN SILENCE (jumeaux compris : le même agent, l'indexation complète) : aucune définition (index complet, avec ou sans dossier d'agents), toutes
    les définitions juges ou managers (même dossier ou deux portées), worker sans Bash et juge homonymes, `agent_type` vide, lien symbolique ignoré,
    agent de plugin sans définition."""
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    fautes = []
    # --- incomplétude : jamais un silence sur un index que la borne a tronqué -----------------------------------------------------------------
    agents = {"f%04d" % i: "---\nname: f%04d\n---\nCorps.\n" % i for i in range(1000)}
    agents["zz-tronque"] = agent_juge("tronque")
    lab = fabriquer_lab(ctx, "g4p-09-tronque", agents=agents)
    cas_g4p(ctx, d, fautes, "tronque (index tronqué : 1001 fichiers, la définition au-delà de la borne)", lab, "tronque", "juge")
    agents = {"f%04d" % i: "---\nname: f%04d\n---\nCorps.\n" % i for i in range(100)}
    agents["zz-tronque"] = agent_juge("tronque")
    cas_g4p(ctx, d, fautes, "jumeau tronque (101 fichiers, la définition lue : juge)", fabriquer_lab(ctx, "g4p-09-tronque-jumeau", agents=agents), "tronque", "silence")
    lab = fabriquer_lab(ctx, "g4p-09-budget", agents={"budget-juge": agent_juge("budget")})
    d_bas = copie_remplacee(ctx, d, "BORNE_OCTETS_G4P = BORNE_LECTURE_DEFINITION\n", "BORNE_OCTETS_G4P = 1\n", "budget-bas")
    cas_g4p(ctx, d_bas, fautes, "budget (budget d'octets épuisé : copie à budget abaissé)", lab, "budget", "juge")
    cas_g4p(ctx, d, fautes, "jumeau budget (budget normal, le même juge)", lab, "budget", "silence")
    lab = fabriquer_lab(ctx, "g4p-09-sous", agents={"juge-racine": agent_juge("leurre-sous"), "sous/x": agent_worker("leurre-sous")})
    cas_g4p(ctx, d, fautes, "leurre-sous (sous-dossier : worker + Bash, homonyme d'un juge à la racine)", lab, "leurre-sous", "juge")
    lab = fabriquer_lab(ctx, "g4p-09-dossiers", agents={"dossiers-juge": agent_juge("dossiers")})
    for i in range(257):
        os.makedirs(os.path.join(lab, ".claude", "agents", "s%03d" % i))
    cas_g4p(ctx, d, fautes, "dossiers (borne de dossiers dépassée : 257 sous-dossiers)", lab, "dossiers", "juge")
    lab = fabriquer_lab(ctx, "g4p-09-dossiers-jumeau", agents={"dossiers-juge": agent_juge("dossiers")})
    for i in range(10):
        os.makedirs(os.path.join(lab, ".claude", "agents", "s%03d" % i))
    cas_g4p(ctx, d, fautes, "jumeau dossiers (10 sous-dossiers, le même juge)", lab, "dossiers", "silence")
    # --- illisibilité, capacité, absence --------------------------------------------------------------------------------------------------------
    lab = fabriquer_lab(ctx, "g4p-09-base")
    cas_g4p(ctx, d, fautes, "illisible (définition illisible : frontmatter non refermé)", lab, "illisible", "juge")
    cas_g4p(ctx, d, fautes, "allowlist illisible", lab, "producteur-allowlist-illisible", "juge")
    cas_g4p(ctx, d, fautes, "1 définition worker + Bash", lab, "worker-bash", "juge")
    cas_g4p(ctx, d, fautes, "`tools:` absent", lab, "producteur-sans-champ", "juge")
    cas_g4p(ctx, d, fautes, "0 définition, index complet (dossier d'agents existant)", lab, "agent-inconnu", "silence")
    cas_g4p(ctx, d, fautes, "`agent_type` vide", lab, "", "silence")
    # --- exclusions ---------------------------------------------------------------------------------------------------------------------------
    lab = fabriquer_lab(ctx, "g4p-09", agents=AGENTS_09)
    cas_g4p(ctx, d, fautes, "leurre (2 définitions dont 1 worker + Bash, l'autre juge)", lab, "leurre", "juge")
    cas_g4p(ctx, d, fautes, "doublon (deux producteurs, le premier trié sans Bash)", lab, "doublon", "juge")
    lab = fabriquer_lab(ctx, "g4p-09-exclus", agents={"exclus-juge": agent_juge("exclus"), "exclus-manager": agent_manager("exclus")})
    cas_g4p(ctx, d, fautes, "exclus (toutes juges ou managers : juge + manager homonymes)", lab, "exclus", "silence")
    # --- portées : le compte, un sous-dossier, un lien, un plugin ---------------------------------------------------------------------------
    lab = fabriquer_lab(ctx, "g4p-09-compte", agents={"leurre-compte": agent_worker("leurre-compte")})
    ecrire(os.path.join(ctx.home, ".claude", "agents", "leurre-compte.md"), agent_juge("leurre-compte"))
    cas_g4p(ctx, d, fautes, "leurre-compte (worker + Bash au lab, homonyme juge au compte de la suite)", lab, "leurre-compte", "juge")
    lab = fabriquer_lab(ctx, "g4p-09-niveaux", agents={"leurre-niveaux": agent_juge("leurre-niveaux")})
    compte = dossier_neuf(ctx, "home-g4p-09")
    ecrire(os.path.join(compte, ".claude", "agents", "leurre-niveaux.md"), agent_worker("leurre-niveaux"))
    cas_g4p(ctx, d, fautes, "leurre-niveaux (juge au lab, worker + Bash au compte : l'inverse)", lab, "leurre-niveaux", "juge", home=compte)
    lab = fabriquer_lab(ctx, "g4p-09-homonymes-juge-manager", agents={"homonyme-lab": agent_juge("homonyme")})
    compte = dossier_neuf(ctx, "home-g4p-09-homonymes")
    ecrire(os.path.join(compte, ".claude", "agents", "homonyme.md"), agent_manager("homonyme"))
    cas_g4p(ctx, d, fautes, "homonymes légitimes (juge au lab, manager au compte)", lab, "homonyme", "silence", home=compte)
    lab = fabriquer_lab(ctx, "g4p-09-homonymes-sans-bash", agents={"homonyme-sb": agent_worker_sans_bash("homonyme-sb")})
    compte = dossier_neuf(ctx, "home-g4p-09-homonymes-sb")
    ecrire(os.path.join(compte, ".claude", "agents", "homonyme-sb.md"), agent_juge("homonyme-sb"))
    cas_g4p(ctx, d, fautes, "homonymes légitimes (worker sans Bash au lab, juge au compte)", lab, "homonyme-sb", "silence", home=compte)
    lab = fabriquer_lab(ctx, "g4p-09-lien", agents={})
    cible = os.path.join(dossier_neuf(ctx, "cible-lien"), "def.md")
    ecrire(cible, agent_worker("lien"))
    os.makedirs(os.path.join(lab, ".claude", "agents"), exist_ok=True)
    os.symlink(cible, os.path.join(lab, ".claude", "agents", "lien.md"))
    cas_g4p(ctx, d, fautes, "lien (lien symbolique vers une définition worker + Bash : ignoré)", lab, "lien", "silence")
    compte = dossier_neuf(ctx, "home-g4p-09-plugin")
    ecrire(os.path.join(compte, ".claude", "plugins", "cache", "mkt", "monplug", "1.0.0", "agents", "ag-plug.md"), agent_worker("ag-plug"))
    lab = fabriquer_lab(ctx, "g4p-09-plugin", agents={})
    cas_g4p(ctx, d, fautes, "plugin (<plugin>:<agent> worker + Bash, version active)", lab, "monplug:ag-plug", "juge", home=compte)
    cas_g4p(ctx, d, fautes, "jumeau plugin (<plugin>:<agent> sans définition, index complet)", lab, "monplug:inconnu", "silence", home=compte)
    lab_nu = fabriquer_lab(ctx, "g4p-09-nu", agents={})
    compte_nu = dossier_neuf(ctx, "home-g4p-09-nu")
    for agent in ("agent-inconnu", "general-purpose"):
        cas_g4p(ctx, d, fautes, "absent (lab sans .claude/agents, compte sans dossier d'agents : portée absente) %s" % agent, lab_nu, agent, "silence", home=compte_nu)
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "jugés aux deux événements : index tronqué, budget d'octets, borne de dossiers, définition et allowlist illisibles, worker + Bash, `tools:` absent, "
                          "leurre juge + worker, deux producteurs, leurre de portée compte (deux sens), leurre en sous-dossier, agent de plugin ; silence : aucune définition, "
                          "juge + manager homonymes, homonymes légitimes entre lab et compte, agent_type vide, lien ignoré, portée absente, et chaque jumeau")


def _refuse(chemin, traverse):
    """Vrai si l'accès est RÉELLEMENT refusé (PermissionError) : la liste du dossier, ou, avec `traverse`, l'accès à une entrée (un dossier lisible
    sans droit de traverser). Faux sous root ou si l'accès réussit, quelle que soit l'autre erreur."""
    try:
        if traverse:
            os.lstat(os.path.join(chemin, "x"))
        else:
            os.listdir(chemin)
    except PermissionError:
        return True
    except OSError:
        return False
    return False


def controle_g4p_14(ctx, script):
    """R-G4P-14 (P461-D-02, W3) : un dossier d'agents EXISTANT mais non listable — la racine `.claude/agents` du lab, celle du compte, un sous-dossier,
    ou un sous-dossier lisible sans droit de traverser — rend l'indexation incomplète : le rapport sans sortie brute est refusé aux deux événements,
    alors que le même dossier lisible laisse G4P se taire (juge seul) ; un dossier ABSENT (lab et compte) reste une portée vide, silence. Les droits
    sont retirés (`chmod`) puis l'accès est constaté refusé AVANT les cas ; sous root il ne l'est pas : rendu `(None, motif)`, le cas est SAUTÉ et compté
    par l'appelant, jamais vert. Les droits sont toujours rendus avant le retour."""
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    retires = []

    def retirer(chemin, mode):
        os.chmod(chemin, mode)
        retires.append(chemin)

    try:
        sonde_liste, sonde_trav = dossier_neuf(ctx, "sonde-liste-g4p-14"), dossier_neuf(ctx, "sonde-trav-g4p-14")
        retirer(sonde_liste, 0o000)
        retirer(sonde_trav, 0o444)
        refus = _refuse(sonde_liste, False) and _refuse(sonde_trav, True)
        for chemin in retires:
            os.chmod(chemin, 0o755)
        del retires[:]
        if not refus:
            return None, "acces-non-refuse (root)"
        fautes = []
        # racine du lab
        lab = fabriquer_lab(ctx, "g4p-14-racine", agents={"nl-juge": agent_juge("ag-nl")})
        retirer(os.path.join(lab, ".claude", "agents"), 0o000)
        cas_g4p(ctx, d, fautes, "racine du lab non listable", lab, "ag-nl", "juge")
        lab = fabriquer_lab(ctx, "g4p-14-racine-jumeau", agents={"nl-juge": agent_juge("ag-nl")})
        cas_g4p(ctx, d, fautes, "jumeau racine du lab lisible (le même juge)", lab, "ag-nl", "silence")
        # racine du compte
        lab = fabriquer_lab(ctx, "g4p-14-compte", agents={})
        compte = dossier_neuf(ctx, "home-g4p-14")
        ecrire(os.path.join(compte, ".claude", "agents", "nl-compte.md"), agent_juge("ag-nl-compte"))
        retirer(os.path.join(compte, ".claude", "agents"), 0o000)
        cas_g4p(ctx, d, fautes, "racine du compte non listable", lab, "ag-nl-compte", "juge", home=compte)
        compte = dossier_neuf(ctx, "home-g4p-14-jumeau")
        ecrire(os.path.join(compte, ".claude", "agents", "nl-compte.md"), agent_juge("ag-nl-compte"))
        cas_g4p(ctx, d, fautes, "jumeau racine du compte lisible (le même juge)", lab, "ag-nl-compte", "silence", home=compte)
        # sous-dossier non listable, racine lisible sans définition du nom
        lab = fabriquer_lab(ctx, "g4p-14-sous", agents={"sous-juge": agent_juge("ag-sous"), "sous/y": agent_worker("autre-sous")})
        retirer(os.path.join(lab, ".claude", "agents", "sous"), 0o000)
        cas_g4p(ctx, d, fautes, "sous-dossier non listable", lab, "ag-sous", "juge")
        lab = fabriquer_lab(ctx, "g4p-14-sous-jumeau", agents={"sous-juge": agent_juge("ag-sous"), "sous/y": agent_worker("autre-sous")})
        cas_g4p(ctx, d, fautes, "jumeau sous-dossier lisible (le même juge)", lab, "ag-sous", "silence")
        # sous-dossier lisible sans droit de traverser
        lab = fabriquer_lab(ctx, "g4p-14-trav", agents={"trav-juge": agent_juge("ag-trav"), "sous/y": agent_worker("autre-trav")})
        retirer(os.path.join(lab, ".claude", "agents", "sous"), 0o444)
        cas_g4p(ctx, d, fautes, "sous-dossier lisible sans droit de traverser", lab, "ag-trav", "juge")
        # dossier absent : portée vide
        lab = fabriquer_lab(ctx, "g4p-14-absent", agents={})
        cas_g4p(ctx, d, fautes, "jumeau dossier absent (lab sans .claude/agents, compte sans dossier d'agents)", lab, "agent-inconnu", "silence",
                home=dossier_neuf(ctx, "home-g4p-14-absent"))
    finally:
        for chemin in retires:
            os.chmod(chemin, 0o755)
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "jugés aux deux événements : racine du lab non listable, racine du compte non listable, sous-dossier non listable, sous-dossier lisible sans droit "
                          "de traverser ; silence : les mêmes dossiers lisibles (juge seul), dossier absent (portée vide)")


def controle_g4p_04(ctx, script):
    """SubagentStop hors mode auto (`default`, `acceptEdits`, `plan`, `permission_mode` absent), producteur doté de Bash, rapport sans sortie brute
    (ou `last_assistant_message` absent, ou non chaîne), copie armée : UN objet `{"decision":"block","reason":…}` sur stdout, code 0, stderr vide,
    jamais le code 2 ; avec sortie brute : silence ; copie observe : silence et UNE ligne gate=G4P (outil SubagentStop)."""
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    lab = fabriquer_lab(ctx, "g4p-04")
    fautes = []
    for mode in ("default", "acceptEdits", "plan", None):
        rc, out, err = jouer_stop(ctx, d, lab, "producteur-bash", RAPPORT_SANS_PREUVE, mode=mode)
        if rc != 0 or classer(rc, out) != "block" or err or len(out.splitlines()) != 1:
            fautes.append("mode %s : block en code 0 attendu — obtenu rc=%d %s %s" % (mode, rc, classer(rc, out), court(out)))
            continue
        raison = raison_block(out)
        manque = [m for m in ("[planning-core] G4P :", "producteur-bash", "sortie de commande brute", "$ <commande>",
                              "deroger-gate.sh --gate=G4P --chemin=agents/producteur-bash") if m not in raison]
        if manque:
            fautes.append("mode %s : la raison ne porte pas %s : %s" % (mode, manque, raison))
        fautes.extend("mode %s : %s" % (mode, f) for f in fautes_de_message(raison, lab))
    # le cœur seul (sans la couche shell de la commande, qui masquerait un code 2 en silence) : decision block, code 0
    direct = subprocess.run(["bash", os.path.join(d, "planning-hook.sh")], input=payload_stop(lab, "producteur-bash", RAPPORT_SANS_PREUVE),
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE, cwd=lab, env=ctx.env(), timeout=120)
    if direct.returncode != 0 or direct.stderr or classer(direct.returncode, direct.stdout) != "block":
        fautes.append("cœur seul : decision block, code 0 (jamais 2) attendus — obtenu rc=%d %s %s" % (direct.returncode, classer(direct.returncode, direct.stdout), court(direct.stdout)))
    for libelle, message in (("last_assistant_message absent", ABSENT), ("last_assistant_message liste", [RAPPORT_AVEC_PREUVE]), ("last_assistant_message null", None)):
        rc, out, err = jouer_stop(ctx, d, lab, "producteur-bash", message)
        if rc != 0 or classer(rc, out) != "block" or err:
            fautes.append("%s : block attendu (aucune preuve) — obtenu rc=%d %s %s" % (libelle, rc, classer(rc, out), court(out)))
    rc, out, err = jouer_stop(ctx, d, lab, "producteur-bash", RAPPORT_AVEC_PREUVE)
    if classer(rc, out) != "silence" or err:
        fautes.append("avec sortie brute : silence attendu — obtenu %s %s" % (classer(rc, out), court(out)))
    o = ctx.copie_forcee(_dossier(ctx, script), "observe")
    cache = dossier_neuf(ctx, "cache-g4p-04")
    rc, out, err = jouer_stop(ctx, o, lab, "producteur-bash", RAPPORT_SANS_PREUVE, cache=cache)
    lignes = lignes_journal(cache)
    if rc != 0 or out != b"" or err or len(lignes) != 1 or "  gate=G4P  " not in lignes[0] or "  outil=SubagentStop  " not in lignes[0]:
        fautes.append("copie observe : silence et une ligne gate=G4P (outil SubagentStop) attendus — obtenu rc=%d %s lignes=%s" % (rc, court(out), lignes))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "SubagentStop hors mode auto (default, acceptEdits, plan, absent) : un seul objet decision block + reason, code 0, stderr vide, jamais le code 2 ; "
                          "message absent, liste ou null : block ; avec sortie brute : silence ; copie observe : silence et une ligne gate=G4P")


def controle_g4p_05(ctx, script):
    """Mode auto : SubagentStop avec `permission_mode: "auto"`, même rapport sans preuve -> silence et AUCUNE ligne de journal, copie armée comme copie
    observe (le rapport a déjà passé le PreToolUse de SubagentHandback) ; le PreToolUse de SubagentHandback, lui, juge en mode auto (deny armé)."""
    lab = fabriquer_lab(ctx, "g4p-05")
    fautes = []
    for valeur in ("armed", "observe"):
        d = ctx.copie_forcee(_dossier(ctx, script), valeur)
        cache = dossier_neuf(ctx, "cache-g4p-05")
        rc, out, err = jouer_stop(ctx, d, lab, "producteur-bash", RAPPORT_SANS_PREUVE, cache=cache, mode="auto")
        if rc != 0 or out != b"" or err or lignes_journal(cache):
            fautes.append("copie %s, mode auto : silence et aucune ligne attendus — obtenu rc=%d %s lignes=%s" % (valeur, rc, court(out), lignes_journal(cache)))
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    rc, out, err = jouer_handback(ctx, d, lab, "producteur-bash", RAPPORT_SANS_PREUVE, mode="auto")
    if classer(rc, out) != "deny" or not raison_de(out).startswith("[planning-core] G4P :"):
        fautes.append("SubagentHandback en mode auto, copie armée : deny G4P attendu — obtenu %s %s" % (classer(rc, out), court(out)))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "mode auto : SubagentStop muet, aucune ligne de journal (copie armée et copie observe) ; SubagentHandback en mode auto : deny G4P")


def _consommees(lab, gate, ident):
    journal = os.path.join(lab, ".planning", "derogations-gates.log")
    if not os.path.exists(journal):
        return 0
    return len([l for l in open(journal, encoding="utf-8").read().split("\n") if "  consommee  id=%d  gate=%s  " % (ident, gate) in l])


def deroger(ctx, lab, gate, chemins):
    args = ["--lab=" + lab, "--gate=" + gate] + ["--chemin=" + c for c in chemins]
    args += ["--qui=willy", "--canal=AskUserQuestion session principale", "--date=2026-10-05", "--raison=cas de test de la dérogation"]
    p = subprocess.run(["bash", os.path.join(ctx.scripts_dir, "deroger-gate.sh")] + args, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                       env=ctx.env(), cwd=ctx.work, timeout=120)
    return p.returncode, p.stdout, p.stderr


def controle_g4p_06(ctx, script):
    """Dérogation nominative `--gate=G4P --chemin=agents/<agent_type>` : le premier rapport sans preuve passe (cité au PreToolUse, consommée au journal),
    le rapport suivant est refusé (usage unique) ; même cycle au repli SubagentStop (passage, dérogation consommée, second rapport bloqué)."""
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    fautes = []
    lab = fabriquer_lab(ctx, "g4p-06")
    rc, out, err = deroger(ctx, lab, "G4P", ("agents/producteur-bash",))
    if rc != 0:
        return False, "deroger-gate.sh refuse le scénario : rc=%d %s" % (rc, court(err))
    r1 = jouer_handback(ctx, d, lab, "producteur-bash", RAPPORT_SANS_PREUVE)
    if classer(r1[0], r1[1]) != "avertit" or r1[2]:
        fautes.append("SubagentHandback, premier rapport : citation attendue — obtenu %s %s" % (classer(r1[0], r1[1]), court(r1[1])))
    else:
        texte = json.loads(r1[1].decode("utf-8"))["hookSpecificOutput"]["additionalContext"]
        manque = [m for m in ("#1", "G4P", "willy", "AskUserQuestion session principale", "2026-10-05", "agents/producteur-bash") if m not in texte]
        if manque or _consommees(lab, "G4P", 1) != 1:
            fautes.append("citation sans %s ; lignes consommee : %d" % (manque, _consommees(lab, "G4P", 1)))
    r2 = jouer_handback(ctx, d, lab, "producteur-bash", RAPPORT_SANS_PREUVE)
    if classer(r2[0], r2[1]) != "deny":
        fautes.append("SubagentHandback, second rapport : deny attendu (usage unique) — obtenu %s" % classer(r2[0], r2[1]))
    lab2 = fabriquer_lab(ctx, "g4p-06-stop")
    rc, out, err = deroger(ctx, lab2, "G4P", ("agents/producteur-bash",))
    if rc != 0:
        return False, "deroger-gate.sh refuse le scénario (SubagentStop) : rc=%d %s" % (rc, court(err))
    s1 = jouer_stop(ctx, d, lab2, "producteur-bash", RAPPORT_SANS_PREUVE)
    if classer(s1[0], s1[1]) != "silence" or s1[2] or _consommees(lab2, "G4P", 1) != 1:
        fautes.append("SubagentStop, premier rapport : passage et dérogation consommée attendus — obtenu %s consommées=%d" % (classer(s1[0], s1[1]), _consommees(lab2, "G4P", 1)))
    s2 = jouer_stop(ctx, d, lab2, "producteur-bash", RAPPORT_SANS_PREUVE)
    if classer(s2[0], s2[1]) != "block":
        fautes.append("SubagentStop, second rapport : block attendu (usage unique) — obtenu %s" % classer(s2[0], s2[1]))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "dérogation G4P sur agents/producteur-bash : premier rapport cité et dérogation consommée, second refusé (PreToolUse) ; au repli SubagentStop : "
                          "passage, consommée, second bloqué")


def controle_g4p_07(ctx, script):
    """Erreur interne injectée : (a) dans evaluer_g4p (sonde sur la ligne du verdict), (b) dans le mode SubagentStop lui-même (faute au retour sans
    verdict) ; copie armée : deny « erreur interne du gate » en PreToolUse (a), block en SubagentStop (a et b) ; copie observe : aucune sortie et une
    ligne d'observation qui porte l'erreur."""
    fautes = []
    sonde, raison = make_hook_mutant(ctx, "G4P-SONDE", "# g4p-verdict", 'raise RuntimeError("sonde")  # g4p-verdict')
    if sonde is None:
        return False, "mutant sonde invalide : " + raison
    mode, raison = make_hook_mutant(ctx, "G4P-MODE", "return None  # evt-mode-subagentstop", 'raise RuntimeError("faute injectee")')
    if mode is None:
        return False, "mutant du mode invalide : " + raison
    lab = fabriquer_lab(ctx, "g4p-07")
    # (a) sonde dans evaluer_g4p : le rapport est sans preuve, donc le verdict est atteint
    arme, observe = ctx.copie_forcee(sonde, "armed"), ctx.copie_forcee(sonde, "observe")
    rc, out, err = jouer_handback(ctx, arme, lab, "producteur-bash", RAPPORT_SANS_PREUVE)
    if classer(rc, out) != "deny" or "erreur interne du gate" not in raison_de(out) or not raison_de(out).startswith("[planning-core] G4P :"):
        fautes.append("sonde, armée, SubagentHandback : deny « erreur interne du gate » attendu — obtenu %s %s" % (classer(rc, out), court(out)))
    rc, out, err = jouer_stop(ctx, arme, lab, "producteur-bash", RAPPORT_SANS_PREUVE)
    if classer(rc, out) != "block" or "erreur interne du gate" not in raison_block(out):
        fautes.append("sonde, armée, SubagentStop : block « erreur interne du gate » attendu — obtenu %s %s" % (classer(rc, out), court(out)))
    for nom, jouer in (("SubagentHandback", jouer_handback), ("SubagentStop", jouer_stop)):
        cache = dossier_neuf(ctx, "cache-g4p-07")
        rc, out, err = jouer(ctx, observe, lab, "producteur-bash", RAPPORT_SANS_PREUVE, cache=cache)
        lignes = lignes_journal(cache)
        motif = [c for c in lignes[0].split("  ") if c.startswith("raison=")] if lignes else []
        if rc != 0 or out != b"" or err or len(lignes) != 1 or "  gate=G4P  " not in lignes[0] or not motif \
                or "erreur interne" not in urllib.parse.unquote(motif[0]):
            fautes.append("sonde, observe, %s : aucune sortie et une ligne d'erreur attendues — obtenu rc=%d %s lignes=%s" % (nom, rc, court(out), lignes))
    # (b) faute dans le mode SubagentStop : rapport AVEC preuve, le retour sans verdict est atteint
    arme, observe = ctx.copie_forcee(mode, "armed"), ctx.copie_forcee(mode, "observe")
    rc, out, err = jouer_stop(ctx, arme, lab, "producteur-bash", RAPPORT_AVEC_PREUVE)
    if rc != 0 or classer(rc, out) != "block" or "erreur interne du gate" not in raison_block(out):
        fautes.append("faute du mode, armée : block « erreur interne du gate », code 0 attendu — obtenu rc=%d %s %s" % (rc, classer(rc, out), court(out)))
    cache = dossier_neuf(ctx, "cache-g4p-07b")
    rc, out, err = jouer_stop(ctx, observe, lab, "producteur-bash", RAPPORT_AVEC_PREUVE, cache=cache)
    lignes = lignes_journal(cache)
    if rc != 0 or out != b"" or err or len(lignes) != 1 or "  gate=G4P  " not in lignes[0]:
        fautes.append("faute du mode, observe : aucune sortie et une ligne gate=G4P attendues — obtenu rc=%d %s lignes=%s" % (rc, court(out), lignes))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "erreur interne de G4′ : armée, deny en PreToolUse et block en SubagentStop (sonde du gate, faute du mode) ; observe, aucune sortie et une ligne "
                          "d'observation qui porte l'erreur")


def controle_g4p_08(ctx, script):
    """Lab dev (planning_version hors cycles-v1) : le rapport sans sortie d'un producteur doté de Bash, au PreToolUse de SubagentHandback et au repli
    SubagentStop, copie armée -> stdout d'octet vide, code 0, stderr vide."""
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    lab = fabriquer_lab(ctx, "g4p-08-dev", adherent=False)
    fautes = []
    for nom, jouer in (("SubagentHandback", jouer_handback), ("SubagentStop", jouer_stop)):
        for agent in ("producteur-bash", "worker-bash"):
            rc, out, err = jouer(ctx, d, lab, agent, RAPPORT_SANS_PREUVE)
            if rc != 0 or out != b"" or err:
                fautes.append("lab dev, %s de %s : stdout vide, code 0 attendus — obtenu rc=%d %s %s" % (nom, agent, rc, court(out), court(err)))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "lab dev : SubagentHandback et SubagentStop d'un producteur et d'un worker dotés de Bash, sans sortie brute -> stdout d'octet vide, code 0, copie armée")


# =================================================================================================
# P461-D-04 / P461-D-04a (46.1-09) : compteur propre du repli SubagentStop, un seul blocage par agent_id (R-G4P-11, R-G4P-12)
# =================================================================================================
def lignes_etat(lab):
    """Lignes de `<lab>/.planning/g4p-etat.log` (None : le fichier n'existe pas)."""
    chemin = os.path.join(lab, ".planning", "g4p-etat.log")
    if not os.path.exists(chemin):
        return None
    return [l for l in open(chemin, encoding="utf-8").read().split("\n") if l]


def etat_du_couple(lab, agent, etat):
    """Nombre de lignes de l'état qui portent le couple (session de la suite, `agent`) et l'état `etat`."""
    return len([l for l in (lignes_etat(lab) or []) if "  agent=%s  etat=%s" % (agent, etat) in l and "  session=sess-test  " in l])


def raisons_journal(cache, motif):
    """Lignes du journal d'observation dont la raison (décodée) porte `motif`."""
    sortie = []
    for l in lignes_journal(cache):
        morceaux = [c for c in l.split("  ") if c.startswith("raison=")]
        if morceaux and motif in urllib.parse.unquote(morceaux[0]):
            sortie.append(urllib.parse.unquote(morceaux[0]))
    return sortie


def controle_g4p_11(ctx, script):
    """Compteur (copie armée, producteur doté de Bash, rapport sans sortie brute) : le PREMIER arrêt d'un `agent_id` A est bloqué (`decision: block`, code 0)
    et inscrit `etat=bloque` pour (session, A) dans `.planning/g4p-etat.log` ; le SECOND arrêt de A passe (stdout vide, code 0), l'état ne change pas et UNE
    ligne d'observation `contournement-plafond` est inscrite ; un autre `agent_id` B est bloqué à son propre premier arrêt ; copie observe : une ligne
    d'observation `gate=G4P` par arrêt et AUCUN fichier d'état."""
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    lab = fabriquer_lab(ctx, "g4p-11")
    cache = dossier_neuf(ctx, "cache-g4p-11")
    A, B = "agent-g4p11-a", "agent-g4p11-b"
    fautes = []
    rc, out, err = jouer_stop(ctx, d, lab, "producteur-bash", RAPPORT_SANS_PREUVE, cache=cache, agent_id=A)
    if rc != 0 or classer(rc, out) != "block" or err:
        fautes.append("1er arrêt de A : block en code 0 attendu — obtenu rc=%d %s %s" % (rc, classer(rc, out), court(out)))
    if etat_du_couple(lab, A, "bloque") != 1:
        fautes.append("entrée bloque inscrite : une ligne etat=bloque pour (sess-test, A) attendue — obtenu %s" % ("fichier absent" if lignes_etat(lab) is None else lignes_etat(lab)))
    avant = lignes_etat(lab)
    rc, out, err = jouer_stop(ctx, d, lab, "producteur-bash", RAPPORT_SANS_PREUVE, cache=cache, agent_id=A)
    if rc != 0 or out != b"" or err:
        fautes.append("2e arrêt de A : passage (stdout vide, code 0) attendu — obtenu rc=%d %s %s" % (rc, classer(rc, out), court(out)))
    plafond = raisons_journal(cache, "contournement-plafond")
    if len(plafond) != 1 or "second arrêt du même agent_id" not in plafond[0]:
        fautes.append("une ligne contournement-plafond (second arrêt du même agent_id) attendue — obtenu %d : %s" % (len(plafond), plafond))
    if lignes_etat(lab) != avant:
        fautes.append("le second arrêt ne change pas l'état — obtenu %s" % lignes_etat(lab))
    rc, out, err = jouer_stop(ctx, d, lab, "producteur-bash", RAPPORT_SANS_PREUVE, cache=cache, agent_id=B)
    if rc != 0 or classer(rc, out) != "block" or err:
        fautes.append("1er arrêt de B (autre agent_id) : block attendu — obtenu rc=%d %s %s" % (rc, classer(rc, out), court(out)))
    if etat_du_couple(lab, B, "bloque") != 1 or etat_du_couple(lab, A, "bloque") != 1:
        fautes.append("une ligne etat=bloque par agent_id attendue — obtenu %s" % lignes_etat(lab))
    o = ctx.copie_forcee(_dossier(ctx, script), "observe")
    lab_o = fabriquer_lab(ctx, "g4p-11-observe")
    cache_o = dossier_neuf(ctx, "cache-g4p-11-observe")
    for n in (1, 2):
        rc, out, err = jouer_stop(ctx, o, lab_o, "producteur-bash", RAPPORT_SANS_PREUVE, cache=cache_o, agent_id=A)
        if rc != 0 or out != b"" or err:
            fautes.append("copie observe, arrêt %d : stdout vide attendu — obtenu rc=%d %s" % (n, rc, court(out)))
    lignes = [l for l in lignes_journal(cache_o) if "  gate=G4P  " in l]
    if len(lignes) != 2 or raisons_journal(cache_o, "contournement-plafond"):
        fautes.append("copie observe : une ligne gate=G4P par arrêt (2), aucune ligne contournement-plafond — obtenu %d, plafond %s" % (len(lignes), raisons_journal(cache_o, "contournement-plafond")))
    if lignes_etat(lab_o) is not None:
        fautes.append("copie observe : aucun fichier d'état attendu — obtenu %s" % lignes_etat(lab_o))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "armée : 1er arrêt de A bloqué et inscrit etat=bloque, 2e arrêt de A passé (stdout vide, état inchangé, UNE ligne contournement-plafond), B bloqué à son "
                          "propre premier arrêt ; observe : une ligne gate=G4P par arrêt, aucun fichier d'état")


def controle_g4p_12(ctx, script):
    """Jamais rejugé après hand-back, `stop_hook_active` lu (copie armée, rapport sans sortie brute) : le SubagentHandback de A est refusé et inscrit
    `etat=juge-handback` ; le SubagentStop de A (mode `default` ou `permission_mode` absent) passe ensuite sans évaluation (stdout vide, aucune ligne
    contournement-plafond, aucune entrée bloque) ; `stop_hook_active: true` sans entrée : passage et UNE ligne contournement-plafond ; absent, null ou
    false : premier passage, block ; une inscription d'état en échec (état remplacé par un dossier) garde la décision (deny au hand-back, block à l'arrêt)
    et laisse une ligne d'erreur d'état."""
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    lab = fabriquer_lab(ctx, "g4p-12")
    cache = dossier_neuf(ctx, "cache-g4p-12")
    A = "agent-g4p12-a"
    fautes = []
    rc, out, err = jouer_handback(ctx, d, lab, "producteur-bash", RAPPORT_SANS_PREUVE, cache=cache, agent_id=A)
    if classer(rc, out) != "deny" or err:
        fautes.append("hand-back de A : deny attendu — obtenu %s %s" % (classer(rc, out), court(out)))
    if etat_du_couple(lab, A, "juge-handback") != 1:
        fautes.append("entrée juge-handback inscrite : une ligne etat=juge-handback pour (sess-test, A) attendue — obtenu %s" % ("fichier absent" if lignes_etat(lab) is None else lignes_etat(lab)))
    for mode in ("default", None):
        rc, out, err = jouer_stop(ctx, d, lab, "producteur-bash", RAPPORT_SANS_PREUVE, cache=cache, agent_id=A, mode=mode)
        if rc != 0 or out != b"" or err:
            fautes.append("après hand-back, arrêt de A (mode %s) : silence attendu — obtenu rc=%d %s %s" % (mode, rc, classer(rc, out), court(out)))
    if raisons_journal(cache, "contournement-plafond") or etat_du_couple(lab, A, "bloque") != 0:
        fautes.append("après hand-back : aucune ligne contournement-plafond ni entrée bloque attendues — obtenu %s ; %s" % (raisons_journal(cache, "contournement-plafond"), lignes_etat(lab)))
    C = "agent-g4p12-c"
    rc, out, err = jouer_stop(ctx, d, lab, "producteur-bash", RAPPORT_SANS_PREUVE, cache=cache, agent_id=C, actif=True)
    if rc != 0 or out != b"" or err:
        fautes.append("stop_hook_active true sans entrée : passage tracé attendu — obtenu rc=%d %s %s" % (rc, classer(rc, out), court(out)))
    plafond = raisons_journal(cache, "contournement-plafond")
    if len(plafond) != 1 or "stop_hook_active sans entrée" not in plafond[0]:
        fautes.append("stop_hook_active true : UNE ligne contournement-plafond (stop_hook_active sans entrée) attendue — obtenu %s" % plafond)
    for libelle, valeur in (("absent", ABSENT), ("null", None), ("false", False)):
        rc, out, err = jouer_stop(ctx, d, lab, "producteur-bash", RAPPORT_SANS_PREUVE, cache=cache, actif=valeur)
        if rc != 0 or classer(rc, out) != "block" or err:
            fautes.append("stop_hook_active %s : premier passage, block attendu — obtenu rc=%d %s %s" % (libelle, rc, classer(rc, out), court(out)))
    # inscription d'état en échec : le fichier d'état est un DOSSIER (jamais suivi, jamais remplacé) ; la décision ne change pas
    lab_e = fabriquer_lab(ctx, "g4p-12-etat-en-echec")
    os.makedirs(os.path.join(lab_e, ".planning", "g4p-etat.log"))
    cache_e = dossier_neuf(ctx, "cache-g4p-12-echec")
    rc, out, err = jouer_handback(ctx, d, lab_e, "producteur-bash", RAPPORT_SANS_PREUVE, cache=cache_e)
    if classer(rc, out) != "deny" or err:
        fautes.append("état en échec, hand-back : deny attendu (décision inchangée) — obtenu %s %s" % (classer(rc, out), court(out)))
    rc, out, err = jouer_stop(ctx, d, lab_e, "producteur-bash", RAPPORT_SANS_PREUVE, cache=cache_e)
    if rc != 0 or classer(rc, out) != "block" or err:
        fautes.append("état en échec, arrêt : block attendu (décision inchangée) — obtenu rc=%d %s %s" % (rc, classer(rc, out), court(out)))
    if not raisons_journal(cache_e, "erreur-etat-g4p") or not os.path.isdir(os.path.join(lab_e, ".planning", "g4p-etat.log")):
        fautes.append("état en échec : une ligne erreur-etat-g4p et le dossier intact attendus — obtenu %s" % raisons_journal(cache_e, "erreur-etat-g4p"))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "hand-back de A refusé et inscrit juge-handback, arrêt de A ensuite muet (aucune ligne plafond, aucune entrée bloque) ; stop_hook_active true sans entrée : "
                          "passage tracé ; absent, null, false : block ; état en échec : deny puis block, une ligne d'erreur d'état")


# =================================================================================================
# P461-D-04a (46.1-16) : bords de l'état du compteur — borne, éviction, troncature, liens, concurrence, verrou (R-G4P-13)
# =================================================================================================
ETAT_BORNE_ENTREES, ETAT_BORNE_OCTETS = 256, 65536   # valeurs du contrat (interface de 46.1-16) ; le hook doit les porter


def ligne_etat(agent, etat="bloque", session="sess-test", horodatage="2026-12-01T00:00:00Z"):
    """Une ligne d'état au format que le hook écrit."""
    return "%s  session=%s  agent=%s  etat=%s\n" % (horodatage, session, agent, etat)


def chemin_etat(lab):
    return os.path.join(lab, ".planning", "g4p-etat.log")


def poser_etat(lab, octets):
    with open(chemin_etat(lab), "wb") as fh:
        fh.write(octets)


def empreinte_de(chemin):
    """sha256 des octets du fichier (None : absent)."""
    if not os.path.lexists(chemin):
        return None
    with open(chemin, "rb") as fh:
        return hashlib.sha256(fh.read()).hexdigest()


def agents_etat(lab):
    """Jetons d'agent des lignes lisibles de l'état (anciennes d'abord) ; None : aucun fichier régulier."""
    chemin = chemin_etat(lab)
    if os.path.islink(chemin) or not os.path.isfile(chemin):
        return None
    octets = open(chemin, "rb").read().decode("utf-8", "replace")
    sortie = []
    for l in octets.split("\n"):
        m = re.match(r"^\S+  session=\S+  agent=(\S+)  etat=(?:bloque|juge-handback)$", l)
        if m:
            sortie.append(m.group(1))
    return sortie


def etat_de_taille(octets_attendus, entree):
    """État de EXACTEMENT `octets_attendus` octets : `entree` (ligne lisible) puis des lignes de remplissage illisibles."""
    contenu = entree.encode("utf-8")
    reste = octets_attendus - len(contenu)
    contenu += (b"#" * 99 + b"\n") * (reste // 100)
    if reste % 100:
        contenu += b"#" * (reste % 100 - 1) + b"\n"
    return contenu


def constantes_etat(chemin_hook):
    """(BORNE_ENTREES_ETAT_G4P, BORNE_LECTURE_ETAT_G4P) lues dans le texte du hook jugé."""
    texte = open(chemin_hook, encoding="utf-8").read()
    entrees = re.search(r"^BORNE_ENTREES_ETAT_G4P = (\d+)$", texte, flags=re.M)
    octets = re.search(r"^BORNE_LECTURE_ETAT_G4P = (\d+)$", texte, flags=re.M)
    return (int(entrees.group(1)) if entrees else None, int(octets.group(1)) if octets else None)


def structure_etat(chemin_hook):
    """Fautes de STRUCTURE (ast du cœur Python du hook jugé) : le verrou est pris avant la lecture et relâché après le remplacement, dans `etat_g4p` ;
    `verrou_etat_g4p` pose réellement un `flock` exclusif sur le descripteur qu'il ouvre ; seule `etat_g4p` lit, remplace ou verrouille l'état."""
    arbre = ast.parse(corps_python(open(chemin_hook, encoding="utf-8").read()))
    fonctions = {n.name: n for n in ast.walk(arbre) if isinstance(n, ast.FunctionDef)}
    fautes = []

    def appel_de(noeud, nom):
        return isinstance(noeud, ast.Call) and isinstance(noeud.func, ast.Name) and noeud.func.id == nom

    def attribut_de(noeud, objet, attribut):
        return isinstance(noeud, ast.Attribute) and isinstance(noeud.value, ast.Name) and noeud.value.id == objet and noeud.attr == attribut

    def exclusif_non_bloquant(noeud):
        """`fcntl.LOCK_EX | fcntl.LOCK_NB` : un verrou exclusif qui n'attend jamais sans fin (la reprise bornée est celle de `verrou_etat_g4p`)."""
        return (isinstance(noeud, ast.BinOp) and isinstance(noeud.op, ast.BitOr)
                and sorted(n.attr for n in (noeud.left, noeud.right) if isinstance(n, ast.Attribute) and attribut_de(n, "fcntl", n.attr)) == ["LOCK_EX", "LOCK_NB"])

    for nom in ("verrou_etat_g4p", "lire_etat_g4p", "ecrire_etat_g4p", "etat_g4p"):
        if nom not in fonctions:
            return ["fonction %s absente du cœur du hook" % nom]
    # verrou_etat_g4p : un flock LOCK_EX sur le descripteur ouvert par os.open, rendu à l'appelant
    verrou = fonctions["verrou_etat_g4p"]
    ouverts = [n.targets[0].id for n in ast.walk(verrou) if isinstance(n, ast.Assign) and isinstance(n.targets[0], ast.Name)
               and isinstance(n.value, ast.Call) and attribut_de(n.value.func, "os", "open")]
    flocks = [n for n in ast.walk(verrou) if isinstance(n, ast.Call) and attribut_de(n.func, "fcntl", "flock")]
    if not flocks:
        fautes.append("verrou : un appel fcntl.flock(<descripteur>, fcntl.LOCK_EX) dans verrou_etat_g4p attendu — obtenu aucun appel de verrou")
    elif not any(len(n.args) == 2 and isinstance(n.args[0], ast.Name) and n.args[0].id in ouverts and exclusif_non_bloquant(n.args[1]) for n in flocks):
        fautes.append("verrou : flock exclusif NON bloquant (LOCK_EX | LOCK_NB, 46.1-fix-6) sur le descripteur ouvert par os.open attendu — obtenu %s" % [ast.dump(n)[:120] for n in flocks])
    if not any(isinstance(n, ast.Return) and isinstance(n.value, ast.Name) and n.value.id in ouverts for n in ast.walk(verrou)):
        fautes.append("verrou : verrou_etat_g4p rend le descripteur verrouillé attendu — obtenu aucun retour du descripteur")
    # etat_g4p : verrou, puis try { lecture ... remplacement } finally { fermeture du descripteur }
    transaction = fonctions["etat_g4p"]
    corps = transaction.body
    prise = [i for i, n in enumerate(corps) if isinstance(n, ast.Assign) and appel_de(n.value, "verrou_etat_g4p")]
    if len(prise) != 1:
        fautes.append("verrou avant lecture : UNE prise de verrou au premier niveau d'etat_g4p attendue — obtenu %d" % len(prise))
    else:
        suite = corps[prise[0] + 1] if prise[0] + 1 < len(corps) else None
        nom_descripteur = corps[prise[0]].targets[0].id
        if not isinstance(suite, ast.Try):
            fautes.append("verrou avant lecture : un try/finally juste après la prise du verrou attendu — obtenu %s" % type(suite).__name__)
        else:
            lectures = [n.lineno for s in suite.body for n in ast.walk(s) if appel_de(n, "lire_etat_g4p")]
            ecritures = [n.lineno for s in suite.body for n in ast.walk(s) if appel_de(n, "ecrire_etat_g4p")]
            fermetures = [n for s in suite.finalbody for n in ast.walk(s) if isinstance(n, ast.Call) and attribut_de(n.func, "os", "close")
                          and len(n.args) == 1 and isinstance(n.args[0], ast.Name) and n.args[0].id == nom_descripteur]
            if len(lectures) != 1 or len(ecritures) != 1 or lectures[0] > ecritures[0]:
                fautes.append("lecture puis remplacement sous le même verrou : une lecture avant un remplacement dans le try attendus — obtenu lectures=%s remplacements=%s" % (lectures, ecritures))
            if len(fermetures) != 1:
                fautes.append("verrou relâché après le remplacement : os.close(<descripteur du verrou>) dans le finally attendu — obtenu %d" % len(fermetures))
    # seule etat_g4p lit, remplace ou verrouille l'état
    for nom in ("verrou_etat_g4p", "lire_etat_g4p", "ecrire_etat_g4p"):
        appelants = sorted({f.name for f in fonctions.values() for n in ast.walk(f) if appel_de(n, nom) and f.name != nom})
        if appelants != ["etat_g4p"]:
            fautes.append("seule etat_g4p appelle %s — obtenu %s" % (nom, appelants))
    return fautes


def controle_g4p_13(ctx, script):
    """R-G4P-13 (P461-D-04a, copie armée, rapport sans sortie brute, producteur doté de Bash) : l'état du compteur est BORNÉ, sous verrou et jamais suivi.
    257 agents distincts -> 256 entrées au plus, les plus anciennes évincées, UNE ligne `eviction-etat-g4p` (les 255 premières entrées sont posées au format du
    hook, les deux dernières sont de vrais arrêts) ; état tronqué au milieu d'une ligne (ou d'un caractère) : aucune exception, ligne partielle ignorée ; état de
    plus de BORNE_LECTURE_ETAT_G4P octets : lu comme vide (jamais bloqué deux fois : le remplacement le ramène sous la borne), l'état d'exactement la borne
    est lu ; état en lien (vers un fichier extérieur, vers rien), dossier ou tube : jamais suivi, jamais écrit à travers, aucun temporaire ; `.planning` en
    lien : aucun état ; huit SubagentStop parallèles de huit `agent_id` : huit entrées ; STRUCTURE (ast) : verrou pris avant la lecture, relâché après le
    remplacement, seule `etat_g4p` touche l'état."""
    chemin_hook = os.path.join(_dossier(ctx, script), "planning-hook.sh")
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    fautes = []
    # --- structure (ast) et constantes : avant tout rejeu, elles sont la preuve du verrou (jamais une course) ---
    if constantes_etat(chemin_hook) != (ETAT_BORNE_ENTREES, ETAT_BORNE_OCTETS):
        fautes.append("bornes du contrat (%d entrées, %d octets) attendues — obtenu %s" % (ETAT_BORNE_ENTREES, ETAT_BORNE_OCTETS, constantes_etat(chemin_hook)))
    fautes.extend(structure_etat(chemin_hook))

    def arret(lab, agent, cache, **kw):
        return jouer_stop(ctx, d, lab, "producteur-bash", RAPPORT_SANS_PREUVE, cache=cache, agent_id=agent, **kw)

    def bloque(lab, agent, cache, libelle, **kw):
        rc, out, err = arret(lab, agent, cache, **kw)
        if rc != 0 or classer(rc, out) != "block" or err:
            fautes.append("%s : block (code 0) attendu — obtenu rc=%d %s %s" % (libelle, rc, classer(rc, out), court(out)))

    def passe(lab, agent, cache, libelle):
        rc, out, err = arret(lab, agent, cache)
        if rc != 0 or out != b"" or err:
            fautes.append("%s : passage (stdout vide, code 0) attendu — obtenu rc=%d %s %s" % (libelle, rc, classer(rc, out), court(out)))

    def sans_exception(cache, libelle):
        trace = raisons_journal(cache, "erreur-etat-g4p")
        if trace:
            fautes.append("%s : aucune exception d'état attendue — obtenu %s" % (libelle, trace))

    def sans_temporaire(lab, libelle):
        restes = [n for n in os.listdir(os.path.join(lab, ".planning")) if n.startswith("g4p-etat.log.")]
        if restes:
            fautes.append("%s : aucun temporaire laissé attendu — obtenu %s" % (libelle, restes))

    # --- 1. borne et éviction : 257 agents distincts ---
    lab, cache = fabriquer_lab(ctx, "g4p-13-borne"), dossier_neuf(ctx, "cache-g4p-13-borne")
    poser_etat(lab, "".join(ligne_etat("agent-g4p13-e%03d" % i) for i in range(ETAT_BORNE_ENTREES - 1)).encode("utf-8"))
    bloque(lab, "agent-g4p13-e255", cache, "256e agent distinct")
    if len(agents_etat(lab) or []) != ETAT_BORNE_ENTREES or raisons_journal(cache, "eviction-etat-g4p"):
        fautes.append("256 agents : 256 entrées et aucune éviction attendues — obtenu %d entrées, éviction %s" % (len(agents_etat(lab) or []), raisons_journal(cache, "eviction-etat-g4p")))
    bloque(lab, "agent-g4p13-e256", cache, "257e agent distinct")
    inscrits = agents_etat(lab) or []
    if len(inscrits) != ETAT_BORNE_ENTREES:
        fautes.append("état borné : %d entrées au plus pour 257 agents distincts attendues — obtenu %d" % (ETAT_BORNE_ENTREES, len(inscrits)))
    if "agent-g4p13-e000" in inscrits or inscrits[-1:] != ["agent-g4p13-e256"] or "agent-g4p13-e001" not in inscrits:
        fautes.append("la plus ancienne entrée évincée, la plus récente gardée attendues — obtenu première %s, dernière %s" % (inscrits[:1], inscrits[-1:]))
    evictions = raisons_journal(cache, "eviction-etat-g4p")
    if len(evictions) != 1 or "1 entrée" not in evictions[0]:
        fautes.append("une ligne eviction-etat-g4p (1 entrée) attendue — obtenu %d : %s" % (len(evictions), evictions))
    sans_exception(cache, "257 agents")
    sans_temporaire(lab, "257 agents")

    # --- 2. état tronqué au milieu d'une ligne, d'un caractère, ou corrompu ---
    lab, cache = fabriquer_lab(ctx, "g4p-13-tronque"), dossier_neuf(ctx, "cache-g4p-13-tronque")
    poser_etat(lab, (ligne_etat("agent-g4p13-t1") + "2026-12-01T00:00:00Z  session=sess-test  agent=agent-g4p13-p1  etat=blo").encode("utf-8"))
    bloque(lab, "agent-g4p13-n1", cache, "état tronqué au milieu d'une ligne : arrêt d'un autre agent")
    bloque(lab, "agent-g4p13-p1", cache, "ligne partielle ignorée : premier arrêt de l'agent de la ligne coupée")
    passe(lab, "agent-g4p13-t1", cache, "ligne complète conservée : second arrêt de l'agent de la ligne lisible")
    if sorted(agents_etat(lab) or []) != ["agent-g4p13-n1", "agent-g4p13-p1", "agent-g4p13-t1"]:
        fautes.append("état tronqué : les entrées t1, n1 et p1 seules attendues — obtenu %s" % agents_etat(lab))
    sans_exception(cache, "état tronqué au milieu d'une ligne")
    lab, cache = fabriquer_lab(ctx, "g4p-13-octets-invalides"), dossier_neuf(ctx, "cache-g4p-13-octets-invalides")
    poser_etat(lab, ligne_etat("agent-g4p13-u1").encode("utf-8") + b"\xff\xfe\x00 corrompu\n" + b"2026-12-01T00:00:00Z  session=sess-test  agent=agent-g4p13-u2\xe2\x82")
    bloque(lab, "agent-g4p13-n2", cache, "état tronqué au milieu d'un caractère UTF-8, octets invalides")
    passe(lab, "agent-g4p13-u1", cache, "ligne lisible gardée malgré les octets invalides")
    sans_exception(cache, "état tronqué au milieu d'un caractère")

    # --- 3. octets : lu comme vide au-delà de la borne, lu à la borne ---
    lab, cache = fabriquer_lab(ctx, "g4p-13-borne-exacte"), dossier_neuf(ctx, "cache-g4p-13-borne-exacte")
    poser_etat(lab, etat_de_taille(ETAT_BORNE_OCTETS, ligne_etat("agent-g4p13-z1")))
    passe(lab, "agent-g4p13-z1", cache, "état d'exactement %d octets (jumeau) : lu, l'entrée est comptée" % ETAT_BORNE_OCTETS)
    for libelle, taille in (("état de %d octets" % (ETAT_BORNE_OCTETS + 1), ETAT_BORNE_OCTETS + 1), ("état de 3 Mio", 3 * 1024 * 1024)):
        lab, cache = fabriquer_lab(ctx, "g4p-13-surdimensionne"), dossier_neuf(ctx, "cache-g4p-13-surdimensionne")
        poser_etat(lab, etat_de_taille(taille, ligne_etat("agent-g4p13-z2")))
        bloque(lab, "agent-g4p13-z2", cache, libelle + " : lu comme vide, l'agent est bloqué à son premier arrêt")
        passe(lab, "agent-g4p13-z2", cache, libelle + " : jamais bloqué deux fois (le remplacement ramène l'état sous la borne)")
        if os.path.getsize(chemin_etat(lab)) > ETAT_BORNE_OCTETS or agents_etat(lab) != ["agent-g4p13-z2"]:
            fautes.append("%s : état ramené sous la borne avec la seule entrée de z2 attendu — obtenu %d octets, %s" % (libelle, os.path.getsize(chemin_etat(lab)), agents_etat(lab)))
        sans_exception(cache, libelle)

    # --- 4. liens, dossier, tube : jamais suivis, jamais écrits à travers ---
    exterieur = dossier_neuf(ctx, "exterieur-g4p-13")
    lab, cache = fabriquer_lab(ctx, "g4p-13-lien"), dossier_neuf(ctx, "cache-g4p-13-lien")
    cible = os.path.join(exterieur, "cible.txt")
    ecrire(cible, ligne_etat("agent-g4p13-l1"))
    os.symlink(cible, chemin_etat(lab))
    avant = empreinte_de(cible)
    bloque(lab, "agent-g4p13-l1", cache, "état en lien vers un fichier extérieur portant l'entrée de l'agent : jamais lu à travers")
    if empreinte_de(cible) != avant or os.path.islink(chemin_etat(lab)) or agents_etat(lab) != ["agent-g4p13-l1"]:
        fautes.append("état en lien : cible intacte (empreinte avant/après), état remplacé par un fichier régulier à l'entrée de l'agent attendus — obtenu cible %s, lien %s, %s"
                      % ("intacte" if empreinte_de(cible) == avant else "MODIFIÉE", os.path.islink(chemin_etat(lab)), agents_etat(lab)))
    sans_exception(cache, "état en lien")
    sans_temporaire(lab, "état en lien")
    lab, cache = fabriquer_lab(ctx, "g4p-13-lien-pendant"), dossier_neuf(ctx, "cache-g4p-13-lien-pendant")
    pendante = os.path.join(exterieur, "pendante.txt")
    os.symlink(pendante, chemin_etat(lab))
    bloque(lab, "agent-g4p13-l2", cache, "état en lien pendant (cible absente)")
    if os.path.lexists(pendante) or agents_etat(lab) != ["agent-g4p13-l2"]:
        fautes.append("lien pendant : rien créé à la cible, état remplacé par un fichier régulier attendus — obtenu cible %s, %s" % (os.path.lexists(pendante), agents_etat(lab)))
    sans_exception(cache, "état en lien pendant")
    lab, cache = fabriquer_lab(ctx, "g4p-13-dossier"), dossier_neuf(ctx, "cache-g4p-13-dossier")
    os.makedirs(chemin_etat(lab))
    ecrire(os.path.join(chemin_etat(lab), "intrus.txt"), "intact\n")
    for n in (1, 2):
        bloque(lab, "agent-g4p13-d1", cache, "état en dossier, arrêt %d du même agent" % n)
    traces = raisons_journal(cache, "erreur-etat-g4p")
    if len(traces) != 2 or not os.path.isdir(chemin_etat(lab)) or os.listdir(chemin_etat(lab)) != ["intrus.txt"]:
        fautes.append("état en dossier : jamais suivi, dossier intact, UNE ligne erreur-etat-g4p par arrêt (2) attendus — obtenu %d lignes, contenu %s" % (len(traces), os.listdir(chemin_etat(lab)) if os.path.isdir(chemin_etat(lab)) else "plus un dossier"))
    sans_temporaire(lab, "état en dossier")
    lab, cache = fabriquer_lab(ctx, "g4p-13-tube"), dossier_neuf(ctx, "cache-g4p-13-tube")
    os.mkfifo(chemin_etat(lab))
    bloque(lab, "agent-g4p13-f1", cache, "état en tube : jamais ouvert (aucune attente d'un lecteur)")
    if os.path.islink(chemin_etat(lab)) or not os.path.isfile(chemin_etat(lab)) or agents_etat(lab) != ["agent-g4p13-f1"]:
        fautes.append("état en tube : remplacé par un fichier régulier à l'entrée de l'agent, jamais écrit dans le tube attendu — obtenu %s" % agents_etat(lab))
    sans_exception(cache, "état en tube")
    sans_temporaire(lab, "état en tube")
    # .planning en lien : le vrai dossier ne reçoit ni état ni temporaire
    reel = fabriquer_lab(ctx, "g4p-13-planning-reel")
    lab, cache = dossier_neuf(ctx, "g4p-13-planning-lien"), dossier_neuf(ctx, "cache-g4p-13-planning-lien")
    os.symlink(os.path.join(reel, ".planning"), os.path.join(lab, ".planning"))
    os.symlink(os.path.join(reel, ".claude"), os.path.join(lab, ".claude"))   # les définitions d'agents : sans elles l'agent est inconnu et le hook se tait avant l'état
    for n in (1, 2):
        bloque(lab, "agent-g4p13-k1", cache, "`.planning` en lien, arrêt %d (décision inchangée : l'erreur d'état est tracée, jamais fatale)" % n)
    traces = raisons_journal(cache, "erreur-etat-g4p")
    if len(traces) < 2 or sorted(os.listdir(os.path.join(reel, ".planning"))) != ["config.json"]:
        fautes.append("`.planning` en lien : une ligne erreur-etat-g4p par arrêt au moins (2), aucun état ni temporaire dans le dossier visé attendus — obtenu %d lignes, contenu %s"
                      % (len(traces), sorted(os.listdir(os.path.join(reel, ".planning")))))

    # --- 5. concurrence : huit arrêts parallèles de huit agent_id ---
    lab, cache = fabriquer_lab(ctx, "g4p-13-parallele"), dossier_neuf(ctx, "cache-g4p-13-parallele")
    agents = ["agent-g4p13-par%d" % i for i in range(8)]
    with ThreadPoolExecutor(max_workers=8) as pool:
        resultats = list(pool.map(lambda a: arret(lab, a, cache), agents))
    for agent, (rc, out, err) in zip(agents, resultats):
        if rc != 0 or classer(rc, out) != "block" or err:
            fautes.append("huit arrêts parallèles, %s : block attendu — obtenu rc=%d %s %s" % (agent, rc, classer(rc, out), court(out)))
    if sorted(agents_etat(lab) or []) != sorted(agents):
        fautes.append("huit arrêts parallèles de huit agent_id : huit entrées (aucune perdue) attendues — obtenu %s" % agents_etat(lab))
    sans_exception(cache, "huit arrêts parallèles")
    sans_temporaire(lab, "huit arrêts parallèles")
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "structure (ast) : verrou flock LOCK_EX pris avant la lecture, relâché après le remplacement, seule etat_g4p touche l'état ; 257 agents -> 256 entrées, la plus "
                          "ancienne évincée, UNE ligne eviction-etat-g4p ; état tronqué (ligne, caractère, octets invalides) : aucune exception, ligne partielle ignorée ; état de "
                          "plus de 65536 octets lu comme vide (jamais bloqué deux fois), état de 65536 octets lu ; lien, lien pendant, dossier, tube : jamais suivis ni écrits à "
                          "travers, aucun temporaire ; `.planning` en lien : aucun état ; huit arrêts parallèles : huit entrées")


# =================================================================================================
# P461-D-03 / P461-D-03a (46.1-07) : lab du cwd OU du projet de session pour SubagentHandback et SubagentStop (R-G4P-10)
# =================================================================================================
_N_ID_A3 = [0]


def id_a3():
    """`agent_id` NEUF à chaque rejeu (préalable au compteur de 46.1-09 : un SubagentStop n'est jamais rejoué sous le même identifiant)."""
    _N_ID_A3[0] += 1
    return "agent-a3-%d" % _N_ID_A3[0]


def sans_cwd(octets):
    obj = json.loads(octets.decode("utf-8"))
    obj.pop("cwd", None)
    return json.dumps(obj, separators=(",", ":"), ensure_ascii=False).encode("utf-8")


def jouer_a3(ctx, dossier_hook, evenement, cwd, projet, agent, cache=None, mode="default", proc=None, avec_cwd=True):
    """Un rejeu de A3 : `cwd` du payload (retiré si `avec_cwd` est faux), `projet` = valeur de CLAUDE_PROJECT_DIR (`None` : variable retirée de
    l'environnement), `proc` = cwd du PROCESSUS du hook (défaut : le cwd du payload)."""
    entree = dict(EVENEMENTS_09)[evenement](cwd, agent, RAPPORT_SANS_PREUVE, agent_id=id_a3(), mode=mode)
    if not avec_cwd:
        entree = sans_cwd(entree)
    extra = {"CLAUDE_PROJECT_DIR": projet}
    if cache:
        extra["XDG_CACHE_HOME"] = cache
    return ctx.lancer(entree, cwd=proc or cwd, dossier=dossier_hook, extra_env=extra)


def lab_juge(cache):
    """Racine physique du champ `lab=` de l'UNIQUE ligne gate=G4P du journal, ou None (zéro ou plusieurs lignes)."""
    lignes = [l for l in lignes_journal(cache) if "  gate=G4P  " in l]
    if len(lignes) != 1:
        return None
    champ = [c for c in lignes[0].split("  ") if c.startswith("lab=")]
    return os.path.realpath(urllib.parse.unquote(champ[0][4:])) if champ else None


def arbre(racine):
    return sorted(os.path.join(dp, n) for dp, dns, fns in os.walk(racine) for n in dns + fns)


def cas_a3(ctx, armee, observe, fautes, libelle, cwd, projet, agent="producteur-bash", attendu=None, repli=False, evenements=("SubagentHandback", "SubagentStop"),
           mode="default", proc=None, avec_cwd=True):
    """Un cas de A3 aux événements donnés. `attendu` : la racine du lab de jugement (jugé : deny / block sur la copie armée, une ligne gate=G4P dont `lab=`
    est cette racine sur la copie observe) ou `None` (silence d'octet vide sur la copie armée, AUCUNE ligne sur la copie observe). `repli` : une ligne
    gate=REPLI-LAB attendue (sinon aucune)."""
    for evenement in evenements:
        rc, out, err = jouer_a3(ctx, armee, evenement, cwd, projet, agent, mode=mode, proc=proc, avec_cwd=avec_cwd)
        if attendu is None:
            if rc != 0 or out != b"" or err:
                fautes.append("%s %s : silence attendu — obtenu %s %s" % (libelle, evenement, classer(rc, out), court(out)))
        else:
            faute = _attendu_juge(evenement, rc, out, err)
            if faute:
                fautes.append("%s %s : %s" % (libelle, evenement, faute))
        cache = dossier_neuf(ctx, "cache-g4p-10")
        rc, out, err = jouer_a3(ctx, observe, evenement, cwd, projet, agent, cache=cache, mode=mode, proc=proc, avec_cwd=avec_cwd)
        lignes = lignes_journal(cache)
        if rc != 0 or out != b"" or err:
            fautes.append("%s %s (observe) : silence attendu — obtenu rc=%d %s" % (libelle, evenement, rc, court(out)))
        if attendu is None:
            if len([l for l in lignes if "  gate=G4P  " in l]):
                fautes.append("%s %s (observe) : aucune ligne gate=G4P attendue — obtenu %s" % (libelle, evenement, lignes))
        else:
            vu = lab_juge(cache)
            if vu != os.path.realpath(attendu):
                fautes.append("%s %s (observe) : lab=%s attendu — obtenu lab=%s" % (libelle, evenement, os.path.basename(attendu), os.path.basename(vu) if vu else "aucune ligne"))
        n_repli = len([l for l in lignes if "  gate=REPLI-LAB  " in l])
        if n_repli != (1 if repli else 0):
            fautes.append("%s %s (observe) : %d ligne(s) gate=REPLI-LAB attendue(s) %d — obtenu %s" % (libelle, evenement, n_repli, 1 if repli else 0, lignes))


def controle_g4p_10(ctx, script):
    """R-G4P-10 (P461-D-03, P461-D-03a, P461-D-02a ; A3) : SubagentHandback et SubagentStop jugent dès que le lab du cwd du payload OU celui du projet de
    session (CLAUDE_PROJECT_DIR, argument 5 du cœur) est adhérent. Copie armée (deny / block) puis copie observe (le champ `lab=` du journal), commande
    sans pré-filtre, chaque rejeu d'un SubagentStop avec son propre `agent_id`. JUGÉS : cwd hors lab et projet adhérent (noyau), cwd adhérent seul,
    deux labs adhérents (lab de jugement = celui du cwd ; une dérogation G4P posée dans ce lab est consommée, posée seulement dans le lab du projet elle
    ne l'est pas), CLAUDE_PROJECT_DIR vide, absent ou relatif (repli sur le cwd et ligne `gate=REPLI-LAB`), payload sans cwd et projet adhérent (jugé dans
    le projet, jamais via le cwd du processus), agent défini seulement dans le lab du projet. SILENCE : aucun des deux labs adhérent (le jumeau du noyau),
    projet hors lab, payload sans cwd et projet hors lab sous un processus lancé d'un lab adhérent, repli hors adhésion, mode auto (SubagentStop),
    lab dev (octet vide, aucun fichier créé)."""
    d, o = ctx.copie_forcee(_dossier(ctx, script), "armed"), ctx.copie_forcee(_dossier(ctx, script), "observe")
    fautes = []
    lab_a, lab_b, lab_c = fabriquer_lab(ctx, "g4p-10-a"), fabriquer_lab(ctx, "g4p-10-b"), fabriquer_lab(ctx, "g4p-10-c")
    hors, hors2 = dossier_neuf(ctx, "hors-lab-g4p-10"), dossier_neuf(ctx, "hors-lab-g4p-10-b")
    # --- noyau : cwd hors de tout lab, projet adhérent -> jugé dans le projet ; son jumeau : projet hors lab -> silence ---------------------------------
    cas_a3(ctx, d, o, fautes, "noyau (cwd hors lab, projet adhérent : block G4P, lab du projet)", hors, lab_b, attendu=lab_b)
    cas_a3(ctx, d, o, fautes, "jumeau du noyau (cwd hors lab, projet hors lab)", hors, hors2, attendu=None)
    # --- les deux labs candidats ----------------------------------------------------------------------------------------------------------------
    cas_a3(ctx, d, o, fautes, "cwd adhérent seul (projet neutre)", lab_a, ctx.neutre, attendu=lab_a)
    cas_a3(ctx, d, o, fautes, "deux labs adhérents (lab du cwd)", lab_a, lab_b, attendu=lab_a)
    for evenement in ("SubagentHandback", "SubagentStop"):
        paire = []
        for nom in ("cwd", "projet"):
            paire.append((fabriquer_lab(ctx, "g4p-10-derog-%s-%s-cwd" % (nom, evenement)), fabriquer_lab(ctx, "g4p-10-derog-%s-%s-projet" % (nom, evenement))))
        (cwd_1, projet_1), (cwd_2, projet_2) = paire
        rc, out, err = deroger(ctx, cwd_1, "G4P", ("agents/producteur-bash",))
        rc2, out2, err2 = deroger(ctx, projet_2, "G4P", ("agents/producteur-bash",))
        if rc != 0 or rc2 != 0:
            return False, "deroger-gate.sh refuse le scénario : rc=%d/%d %s %s" % (rc, rc2, court(err), court(err2))
        rc, out, err = jouer_a3(ctx, d, evenement, cwd_1, projet_1, "producteur-bash")
        attendu_classe = "avertit" if evenement == "SubagentHandback" else "silence"
        if classer(rc, out) != attendu_classe or err or _consommees(cwd_1, "G4P", 1) != 1 or _consommees(projet_1, "G4P", 1) != 0:
            fautes.append("dérogation posée dans le lab du cwd %s : passage (%s) et consommation dans ce lab attendus — obtenu %s consommées cwd=%d projet=%d" % (
                evenement, attendu_classe, classer(rc, out), _consommees(cwd_1, "G4P", 1), _consommees(projet_1, "G4P", 1)))
        rc, out, err = jouer_a3(ctx, d, evenement, cwd_2, projet_2, "producteur-bash")
        faute = _attendu_juge(evenement, rc, out, err)
        if faute or _consommees(projet_2, "G4P", 1) != 0 or _consommees(cwd_2, "G4P", 1) != 0:
            fautes.append("dérogation posée seulement dans le lab du projet %s : refus attendu, dérogation non consommée — obtenu %s consommées projet=%d" % (
                evenement, faute or "refus", _consommees(projet_2, "G4P", 1)))
    # --- repli : argument 5 vide, absent ou relatif -> le lab du cwd seul, une ligne gate=REPLI-LAB (jamais hors adhésion, jamais en mode auto) -----------
    for nom, valeur in (("vide", ""), ("absent", None), ("relatif", "relatif/projet")):
        cas_a3(ctx, d, o, fautes, "CLAUDE_PROJECT_DIR %s (repli sur le cwd, ligne REPLI-LAB)" % nom, lab_a, valeur, attendu=lab_a, repli=True)
        cas_a3(ctx, d, o, fautes, "CLAUDE_PROJECT_DIR %s, cwd hors lab (hors adhésion : aucune ligne)" % nom, hors, valeur, attendu=None)
    cas_a3(ctx, d, o, fautes, "mode auto, CLAUDE_PROJECT_DIR relatif (SubagentStop : aucun jugement, aucune ligne)", lab_a, "relatif/projet", attendu=None,
           evenements=("SubagentStop",), mode="auto")
    # --- payload sans cwd : seul le projet compte, jamais le cwd du processus (sous-processus lancé depuis un lab adhérent) -----------------------------
    cas_a3(ctx, d, o, fautes, "payload sans cwd, projet adhérent (jugé dans le projet, processus lancé du lab C)", hors, lab_b, attendu=lab_b, avec_cwd=False, proc=lab_c)
    cas_a3(ctx, d, o, fautes, "payload sans cwd, projet hors lab (le lab du processus n'est pas une source)", hors, hors2, attendu=None, avec_cwd=False, proc=lab_c)
    # --- union des agents des deux labs ----------------------------------------------------------------------------------------------------------
    lab_sans_agent = fabriquer_lab(ctx, "g4p-10-sans-agent", agents={})
    lab_avec_agent = fabriquer_lab(ctx, "g4p-10-avec-agent", agents={"solo-projet": agent_worker("solo-projet")})
    cas_a3(ctx, d, o, fautes, "agent défini seulement dans le lab du projet (cwd adhérent sans cette définition)", lab_sans_agent, lab_avec_agent, agent="solo-projet",
           attendu=lab_sans_agent)
    # --- lab dev : octet vide, aucun fichier créé -------------------------------------------------------------------------------------------------
    dev, dev2 = fabriquer_lab(ctx, "g4p-10-dev", adherent=False), fabriquer_lab(ctx, "g4p-10-dev-b", adherent=False)
    avant = (arbre(dev), arbre(dev2))
    cas_a3(ctx, d, o, fautes, "lab dev (cwd dev, projet dev)", dev, dev2, attendu=None)
    if (arbre(dev), arbre(dev2)) != avant:
        fautes.append("lab dev : aucun fichier créé attendu — obtenu %s" % [c for c in arbre(dev) + arbre(dev2) if c not in avant[0] + avant[1]])
    return (not fautes), ("; ".join(fautes[:6]) if fautes else
                          "jugés aux deux événements : cwd hors lab + projet adhérent (lab du projet), cwd adhérent seul, deux labs adhérents (lab du cwd, dérogation du lab du cwd "
                          "consommée, celle du seul lab du projet non), repli tracé (argument vide, absent, relatif), payload sans cwd (lab du projet, jamais le cwd du processus), "
                          "agent défini dans le seul lab du projet ; silence : aucun lab adhérent, projet hors lab, repli hors adhésion, mode auto, lab dev sans fichier créé")


# =================================================================================================
# 46.1-fix-6 (audit de jointure des plans 06 à 10) : budget global d'entrées, adhésion indéterminée par lab, verrou borné, chemin ignoré (R-G4P-15 à R-G4P-18)
# =================================================================================================
def lier(source, dossier, n):
    """`n` liens durs de `source` sous `dossier` (`f<i>.md`) : des entrées `.md` toutes candidates (leur contenu porte le nom visé), peu coûteuses à créer."""
    os.makedirs(dossier, exist_ok=True)
    for i in range(n):
        os.link(source, os.path.join(dossier, "f%04d.md" % i))


def controle_g4p_15(ctx, script):
    """R-G4P-15 (T-461-06-2, 46.1-fix-6) : un budget GLOBAL d'entrées examinées (BORNE_ENTREES_G4P) rend l'index incomplet — donc jugé (P461-D-02) —
    bien avant l'échéance du cœur. Copie armée, rapport sans sortie brute, aux DEUX événements. JUGÉS : un dossier d'agents dont des sous-dossiers
    portent 800 liens durs d'une définition juge (le juge seul se tait ; les liens la gonflent) ; deux portées (le lab et le compte) de 300 entrées
    chacune, sous la borne chacune mais au-dessus d'elle ensemble (le budget est global, pas par dossier ni par portée, et décompte les entrées qui ne
    sont PAS des candidates). SILENCE (jumeaux : le même juge, l'index complet) : 200 liens durs, deux portées de 100 entrées."""
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    fautes = []
    for nom, par_dossier, attendu in (("dense", 200, "juge"), ("jumeau-dense", 50, "silence")):
        lab = fabriquer_lab(ctx, "g4p-15-" + nom, agents={"ent-juge": agent_juge("ent")})
        source = os.path.join(lab, ".claude", "agents", "ent-juge.md")
        for k in range(4):
            lier(source, os.path.join(lab, ".claude", "agents", "d%d" % k), par_dossier)
        cas_g4p(ctx, d, fautes, "%s (4 sous-dossiers de %d liens durs d'une définition juge)" % (nom, par_dossier), lab, "ent", attendu)
    for nom, n, attendu in (("global", 300, "juge"), ("jumeau-global", 100, "silence")):
        lab = fabriquer_lab(ctx, "g4p-15-" + nom, agents={"ent-juge": agent_juge("ent")})
        compte = dossier_neuf(ctx, "home-g4p-15-" + nom)
        for portee in (os.path.join(lab, ".claude", "agents"), os.path.join(compte, ".claude", "agents")):
            for i in range(n - 1):
                ecrire(os.path.join(portee, "autre%04d.md" % i), "---\nname: autre%04d\n---\nCorps.\n" % i)
        cas_g4p(ctx, d, fautes, "%s (le lab et le compte : %d entrées chacun, aucune candidate de plus)" % (nom, n), lab, "ent", attendu, home=compte)
    # frontière du budget (passe 2) : la racine du lab porte 2 entrées (la définition juge et le sous-dossier `d`), `d` N fillers non candidats, un compte VIDE ;
    # le total examiné vaut 2 + N : 511 et 512 entrées sont COMPLETS (silence), 513 dépasse le budget de 512 (jugé). Un `>` changé en `>=` jugerait dès 512.
    for n, attendu in ((509, "silence"), (510, "silence"), (511, "juge")):
        lab = fabriquer_lab(ctx, "g4p-15-frontiere-%d" % n, agents={"ent-juge": agent_juge("ent")})
        for i in range(n):
            ecrire(os.path.join(lab, ".claude", "agents", "d", "autre%04d.md" % i), "---\nname: autre%04d\n---\nCorps.\n" % i)
        cas_g4p(ctx, d, fautes, "frontière (%d entrées au total, budget 512)" % (n + 2), lab, "ent", attendu, home=dossier_neuf(ctx, "home-g4p-15-frontiere"))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "jugés aux deux événements : 800 liens durs d'une définition juge sous quatre sous-dossiers ; le lab et le compte de 300 entrées chacun (budget global) ; "
                          "513 entrées au total ; silence : les jumeaux (200 liens, deux portées de 100 entrées), 511 et 512 entrées au total (frontière du budget)")


def gonfler_config(lab, adherent=True):
    """`.planning/config.json` de plus de BORNE_LECTURE_FICHIER octets (1,1 Mio) : l'adhésion du lab est INDÉTERMINÉE (elle ne se lit pas)."""
    valeur = "cycles-v1" if adherent else "2.0"
    with open(os.path.join(lab, ".planning", "config.json"), "w", encoding="utf-8") as fh:
        fh.write('{"planning_version": "%s", "remplissage": "%s"}' % (valeur, "x" * (1100 * 1024)))


def lignes_g4p(cache, jeton):
    """([(lab=, ligne)] des lignes gate=G4P du journal dont la raison contient `jeton`, [(lab=, ligne)] de celles qui ne le contiennent pas)."""
    sortie = []
    for l in lignes_journal(cache):
        if "  gate=G4P  " not in l:
            continue
        champ = [c for c in l.split("  ") if c.startswith("lab=")]
        sortie.append((os.path.realpath(urllib.parse.unquote(champ[0][4:])) if champ else None, l))
    return [(lab, l) for lab, l in sortie if jeton in l], [(lab, l) for lab, l in sortie if jeton not in l]


def controle_g4p_16(ctx, script):
    """R-G4P-16 (T-461-07-1, 46.1-fix-6) : l'indétermination de l'adhésion (config.json de plus de 1 Mio) est tranchée PAR LAB. Le lab du cwd est gonflé, le
    projet de session est adhérent : G4′ juge le rapport dans le projet, aux deux événements (copie armée : deny puis block ; copie observe : le jugement dans
    le lab du projet et UNE ligne `adhesion-indeterminee`). Le lab du cwd est gonflé, aucun autre lab n'est adhérent : le comportement d'avant tient (SubagentStop
    se tait, SubagentHandback tombe sur la couche de repli : refus « hook central indisponible ») mais il est TRACÉ — une ligne `adhesion-indeterminee-sans-lab`
    au journal, et aucun jugement. Le jumeau : le même projet adhérent avec un lab du cwd petit — aucune ligne d'indétermination."""
    d, o = ctx.copie_forcee(_dossier(ctx, script), "armed"), ctx.copie_forcee(_dossier(ctx, script), "observe")
    fautes = []
    gros, projet, dev = fabriquer_lab(ctx, "g4p-16-gros"), fabriquer_lab(ctx, "g4p-16-projet"), fabriquer_lab(ctx, "g4p-16-dev", adherent=False)
    gonfler_config(gros)
    petit = fabriquer_lab(ctx, "g4p-16-petit")
    for evenement in ("SubagentHandback", "SubagentStop"):
        rc, out, err = jouer_a3(ctx, d, evenement, gros, projet, "producteur-bash")
        faute = _attendu_juge(evenement, rc, out, err)
        if faute:
            fautes.append("cwd indéterminé, projet adhérent, %s : %s" % (evenement, faute))
        cache = dossier_neuf(ctx, "cache-g4p-16-a")
        rc, out, err = jouer_a3(ctx, o, evenement, gros, projet, "producteur-bash", cache=cache)
        indet, autres = lignes_g4p(cache, "adhesion-indeterminee")
        if rc != 0 or out != b"" or err or len(indet) != 1 or "adhesion-indeterminee-sans-lab" in indet[0][1] or len(autres) != 1 or autres[0][0] != os.path.realpath(projet):
            fautes.append("cwd indéterminé, projet adhérent, %s (observe) : UNE ligne adhesion-indeterminee et le jugement dans le lab du projet attendus — obtenu rc=%d %s" % (
                evenement, rc, [l for _lab, l in indet + autres]))
        cache = dossier_neuf(ctx, "cache-g4p-16-jumeau")
        rc, out, err = jouer_a3(ctx, o, evenement, petit, projet, "producteur-bash", cache=cache)
        indet, autres = lignes_g4p(cache, "adhesion-indeterminee")
        if rc != 0 or out != b"" or err or indet or len(autres) != 1:
            fautes.append("jumeau (cwd petit adhérent), %s (observe) : aucune ligne adhesion-indeterminee attendue — obtenu rc=%d %s" % (evenement, rc, [l for _lab, l in indet + autres]))
        # aucun autre lab adhérent : le comportement d'avant, tracé
        for copie, nom in ((d, "armée"), (o, "observe")):
            cache = dossier_neuf(ctx, "cache-g4p-16-sans-lab")
            rc, out, err = jouer_a3(ctx, copie, evenement, gros, dev, "producteur-bash", cache=cache)
            indet, autres = lignes_g4p(cache, "adhesion-indeterminee-sans-lab")
            if evenement == "SubagentStop":
                if rc != 0 or out != b"" or err:
                    fautes.append("cwd indéterminé, projet dev, SubagentStop (%s) : silence attendu — obtenu %s %s" % (nom, classer(rc, out), court(out)))
            elif classer(rc, out) != "deny" or "hook central indisponible" not in raison_de(out):
                fautes.append("cwd indéterminé, projet dev, SubagentHandback (%s) : le repli d'avant (deny « hook central indisponible ») attendu — obtenu %s %s" % (nom, classer(rc, out), court(out)))
            if len(indet) != 1 or indet[0][0] != os.path.realpath(gros) or autres:
                fautes.append("cwd indéterminé, projet dev, %s (%s) : UNE ligne adhesion-indeterminee-sans-lab (lab du cwd) et aucun jugement attendus — obtenu %s" % (
                    evenement, nom, [l for _lab, l in indet + autres]))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "cwd indéterminé (config.json de 1,1 Mio) + projet adhérent : jugé dans le projet aux deux événements, UNE ligne adhesion-indeterminee ; sans autre lab adhérent : "
                          "silence de SubagentStop, repli de SubagentHandback, UNE ligne adhesion-indeterminee-sans-lab, aucun jugement ; jumeau (cwd petit) : aucune ligne d'indétermination")


def tenir_verrou(chemin, secondes):
    """Sous-processus qui tient `flock(LOCK_EX)` sur `chemin` ; rendu une fois le verrou posé. À tuer par l'appelant."""
    p = subprocess.Popen([sys.executable, "-I", "-c", "import fcntl, os, sys, time\nfd = os.open(sys.argv[1], os.O_RDONLY)\nfcntl.flock(fd, fcntl.LOCK_EX)\n"
                          "print('pris', flush=True)\ntime.sleep(float(sys.argv[2]))", chemin, str(secondes)], stdout=subprocess.PIPE)
    if p.stdout.readline().strip() != b"pris":
        p.kill()
        p.wait()
        raise RuntimeError("le verrou de test n'a pas été posé")
    return p


def controle_g4p_17(ctx, script):
    """R-G4P-17 (verrou de l'état, 46.1-fix-6) : un processus qui TIENT le verrou du fichier d'état (`flock` exclusif sur `.planning/config.json`) ne fait plus
    dépasser l'échéance du cœur. Copie armée, producteur doté de Bash, rapport sans sortie brute : le SubagentHandback est refusé (deny G4P) et le
    SubagentStop bloqué (block G4P) — la décision de l'appel sans état (P461-D-04a) — et l'erreur d'état est TRACÉE (`erreur-etat-g4p` : UNE ligne au
    hand-back, deux à l'arrêt, qui consulte puis inscrit l'état) ; le
    verrou relâché, le jumeau (aucun verrou tenu) décide de même sans ligne d'erreur."""
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    fautes = []
    lab = fabriquer_lab(ctx, "g4p-17")
    config = os.path.join(lab, ".planning", "config.json")
    tenant = tenir_verrou(config, 60)
    try:
        for evenement, fabrique in EVENEMENTS_09:
            cache = dossier_neuf(ctx, "cache-g4p-17")
            rc, out, err = ctx.lancer(fabrique(lab, "producteur-bash", RAPPORT_SANS_PREUVE), cwd=lab, dossier=d, extra_env={"XDG_CACHE_HOME": cache})
            faute = _attendu_juge(evenement, rc, out, err)
            erreurs = [l for l in lignes_journal(cache) if "erreur-etat-g4p" in l]
            attendues = 1 if evenement == "SubagentHandback" else 2   # le repli SubagentStop consulte l'état (hand-back) puis l'inscrit (blocage) : deux erreurs d'état
            if faute or len(erreurs) != attendues:
                fautes.append("verrou tenu, %s : %s, %d ligne(s) erreur-etat-g4p attendue(s) — obtenu %d" % (evenement, faute or "décision conforme", attendues, len(erreurs)))
    finally:
        tenant.kill()
        tenant.wait()
    for evenement, fabrique in EVENEMENTS_09:
        cache = dossier_neuf(ctx, "cache-g4p-17-jumeau")
        rc, out, err = ctx.lancer(fabrique(lab, "producteur-bash", RAPPORT_SANS_PREUVE), cwd=lab, dossier=d, extra_env={"XDG_CACHE_HOME": cache})
        faute = _attendu_juge(evenement, rc, out, err)
        erreurs = [l for l in lignes_journal(cache) if "erreur-etat-g4p" in l]
        if faute or erreurs:
            fautes.append("jumeau (verrou libre), %s : %s, aucune ligne erreur-etat-g4p attendue — obtenu %d" % (evenement, faute or "décision conforme", len(erreurs)))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "verrou tenu par un autre processus : deny G4P au hand-back (UNE ligne erreur-etat-g4p), block G4P à l'arrêt (deux : consultation puis inscription) ; verrou libre : même décision, aucune ligne d'erreur")


def avec_chemin(octets, cle, valeur):
    """Le payload `octets` dont le `tool_input` porte en plus `cle` = `valeur` (un chemin hors de tout lab)."""
    obj = json.loads(octets.decode("utf-8"))
    obj["tool_input"][cle] = valeur
    return json.dumps(obj, separators=(",", ":"), ensure_ascii=False).encode("utf-8")


def controle_g4p_18(ctx, script):
    """R-G4P-18 (46.1-fix-6) : `file_path` et `notebook_path` du tool_input d'un SubagentHandback n'entrent JAMAIS dans la dérivation du lab : le rapport sans
    sortie brute d'un producteur doté de Bash est refusé (deny G4P, copie armée ; le jugement dans le lab du cwd sur la copie observe) quel que soit le chemin
    porté — un chemin absolu hors de tout lab, dans un lab dev, dans un autre lab adhérent, un `notebook_path`, un `~utilisateur/…` (qui faisait lever
    la dérivation) — avec le cwd dans un lab adhérent, puis avec le cwd hors lab et le projet de session adhérent."""
    d, o = ctx.copie_forcee(_dossier(ctx, script), "armed"), ctx.copie_forcee(_dossier(ctx, script), "observe")
    fautes = []
    lab, autre, dev = fabriquer_lab(ctx, "g4p-18"), fabriquer_lab(ctx, "g4p-18-autre"), fabriquer_lab(ctx, "g4p-18-dev", adherent=False)
    hors, projet = dossier_neuf(ctx, "hors-lab-g4p-18"), fabriquer_lab(ctx, "g4p-18-projet")
    chemins = (("file_path", os.path.join(hors, "x.md")), ("file_path", os.path.join(dev, "x.md")), ("file_path", os.path.join(autre, ".planning", "notes.md")),
               ("notebook_path", os.path.join(hors, "n.ipynb")), ("file_path", "~nobody-g4p-18/x.md"))
    for cwd, proj, attendu, titre in ((lab, ctx.neutre, lab, "cwd adhérent"), (hors, projet, projet, "cwd hors lab, projet adhérent")):
        for cle, valeur in chemins:
            libelle = "%s, %s=%s/%s" % (titre, cle, os.path.basename(os.path.dirname(valeur)), os.path.basename(valeur))
            entree = avec_chemin(payload_handback(cwd, "producteur-bash", RAPPORT_SANS_PREUVE, agent_id=id_a3()), cle, valeur)
            rc, out, err = ctx.lancer(entree, cwd=cwd, dossier=d, extra_env={"CLAUDE_PROJECT_DIR": proj})
            faute = _attendu_juge("SubagentHandback", rc, out, err)
            if faute:
                fautes.append("%s (armée) : %s" % (libelle, faute))
            cache = dossier_neuf(ctx, "cache-g4p-18")
            entree = avec_chemin(payload_handback(cwd, "producteur-bash", RAPPORT_SANS_PREUVE, agent_id=id_a3()), cle, valeur)
            rc, out, err = ctx.lancer(entree, cwd=cwd, dossier=o, extra_env={"CLAUDE_PROJECT_DIR": proj, "XDG_CACHE_HOME": cache})
            vu = lab_juge(cache)
            if rc != 0 or out != b"" or err or vu != os.path.realpath(attendu):
                fautes.append("%s (observe) : lab=%s attendu — obtenu rc=%d lab=%s" % (libelle, os.path.basename(attendu), rc, os.path.basename(vu) if vu else "aucune ligne"))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "jugé (deny G4P, lab du cwd ou du projet) avec un file_path hors lab, dans un lab dev, dans un autre lab adhérent, un notebook_path et un ~utilisateur/…, "
                          "le cwd dans un lab adhérent puis hors lab avec le projet adhérent")


def controle_g4p_19(ctx, script):
    """R-G4P-19 (46.1-fix-6, passe 2) : l'énumération d'UN dossier d'agents est bornée AVANT sa liste complète. Une copie armée du hook compte chaque nom que
    `os.scandir` lui rend (ligne `# g4p-enum-lu`, un octet par nom dans un fichier) : un sous-dossier de 1500 entrées NON `.md` n'est lu qu'à 1001 noms au plus
    (jamais 1500) et le rapport sans sortie brute est JUGÉ (dossier tronqué, index incomplet) aux deux événements ; son jumeau de 300 entrées est lu en entier
    (302 noms avec la racine : l'instrument vit) et se tait (juge seul, index complet). La preuve est un compte d'entrées lues, jamais une durée."""
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    compteur = ctx.unique("compte-enum-lu")
    instrumente = copie_remplacee(ctx, d, "noms.append(entree.name)  # g4p-enum-lu", "noms.append(entree.name); open(%r, 'a').write('x')  # g4p-enum-lu" % compteur, "enum-compte")
    fautes = []
    for nom, n, attendu in (("large", 1500, "juge"), ("jumeau", 300, "silence")):
        lab = fabriquer_lab(ctx, "g4p-19-" + nom, agents={"ent-juge": agent_juge("ent")})
        for i in range(n):
            ecrire(os.path.join(lab, ".claude", "agents", "gros", "x%04d.dat" % i), "")
        for evenement, fabrique in EVENEMENTS_09:
            open(compteur, "w").close()
            rc, out, err = ctx.lancer(fabrique(lab, "ent", RAPPORT_SANS_PREUVE), cwd=lab, dossier=instrumente, extra_env={"HOME": dossier_neuf(ctx, "home-g4p-19")})
            lus = os.path.getsize(compteur)
            if attendu == "juge":
                faute = _attendu_juge(evenement, rc, out, err)
                if lus < 1001 or lus > 1010:
                    faute = (faute or "") + " noms lus %d (attendu 1001 à 1010 : la borne puis l'arrêt)" % lus
            else:
                faute = None if (classer(rc, out) == "silence" and not err) else "silence attendu — obtenu %s" % classer(rc, out)
                if lus != n + 2:
                    faute = (faute or "") + " noms lus %d (attendu %d : l'instrument vit et le dossier est lu en entier)" % (lus, n + 2)
            if faute:
                fautes.append("%s (%d entrées non `.md`) %s : %s" % (nom, n, evenement, faute.strip()))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "dossier de 1500 entrées non `.md` : jugé aux deux événements, 1001 noms lus au plus (jamais 1500) ; jumeau de 300 entrées : lu en entier (302 noms), silence")


# --- R-G4P-20 à R-G4P-22 : point fixe du travail avant décision (46.1-fix-6 passes 3 et 4, P461-MGR-D-09, P461-HEAD-D-03) ------------------------------------
# Le travail TOTAL avant décision (noms lus + lstat, octets lus et parsés, descente des plugins) est borné par des constantes GLOBALES, indépendantes de la
# forme du lab ; au-delà, l'index est incomplet, donc jugé. La preuve est GÉNÉRATIVE : une grille de formes (dossiers x largeur x profondeur, mélange de `.md`
# et de non-`.md`, définitions lourdes en octets, frontmatters à continuations, plusieurs portées, descente des plugins gonflée, FIFO, `.claude/agents` en lien)
# rejouée sur une copie du hook INSTRUMENTÉE (noms lus, lstat et octets comptés, jamais une durée) ; pour CHAQUE forme : travail <= borne et verdict « jugé »
# dès qu'un budget est dépassé. R-G4P-21 : l'échéance interne, par injection (variable de test, jamais plus longue que le défaut) et par décalage d'horloge.
INSTRUMENT_G4P = """
_ON = {"t": False, "l": False}
_DEC = [0.0]
_CT, _CL, _CO, _DECALAGE, _GELE = %r, %r, %r, %r, %r
def _tick(n):
    if n > 0:
        if _ON["t"]:
            open(_CT, "a").write("x" * n)
        if _ON["l"]:
            open(_CL, "a").write("x" * n)
_real_mono = time.monotonic
_T0 = _real_mono()
time.monotonic = (lambda: _T0 + _DEC[0]) if _GELE else (lambda: _real_mono() + _DEC[0])
_real_scandir, _real_listdir, _real_lstat = os.scandir, os.listdir, os.lstat
class _Sc:
    def __init__(self, it):
        self.it = it
    def __enter__(self):
        self.c = self.it.__enter__()
        return self
    def __exit__(self, *a):
        return self.it.__exit__(*a)
    def __iter__(self):
        return self
    def __next__(self):
        e = next(self.c)
        _tick(1)
        return e
os.scandir = lambda *a, **k: _Sc(_real_scandir(*a, **k))
def _ld(*a, **k):
    r = _real_listdir(*a, **k)
    _tick(len(r))
    return r
os.listdir = _ld
def _ls(*a, **k):
    _tick(1)
    return _real_lstat(*a, **k)
os.lstat = _ls
def _lister_g4p(*a, **k):
    _ON["l"] = True
    try:
        return _lister_g4p_r(*a, **k)
    finally:
        _ON["l"] = False
def candidats_g4p(*a, **k):
    _ON["t"] = True
    _DEC[0] = _DECALAGE
    try:
        return _candidats_g4p_r(*a, **k)
    finally:
        _ON["t"] = False
        _DEC[0] = 0.0
"""
INSTRUMENT_OCTETS_G4P = """
def _lire_definition_g4p(*a, **k):
    avant = a[1]["octets"]
    r = _lire_definition_g4p_r(*a, **k)
    if a[1]["octets"] > avant:
        open(_CO, "a").write("x" * (a[1]["octets"] - avant))
    return r
"""


def copie_instrumentee(ctx, dossier_scripts, ct, cl, co, decalage=0.0, gele=False):
    """Copie ARMÉE du hook du dossier donné (récent ou ancien : `_lister_g4p`, `candidats_g4p` et, s'il existe, `_lire_definition_g4p` sont renommées, des
    enveloppes les rappellent) qui compte, dans `ct` (toute la descente : scandir, listdir, lstat), `cl` (le seul énumérateur `_lister_g4p`) et `co` (octets de
    définitions lus), un octet par nom lu, par lstat ou par octet lu. `decalage` : secondes ajoutées à l'horloge MONOTONE pendant `candidats_g4p` seulement
    (simule un travail lent sans attendre : le test juge au compte et à l'injection, jamais à la durée). `gele` : l'horloge monotone ne bouge plus (hors `decalage`) :
    l'échéance interne ne peut pas couper un parcours sous charge, le COMPTE seul décide (sans cela un mutant sans borne semblerait borné par la lenteur de la machine)."""
    texte = open(os.path.join(ctx.copie_forcee(dossier_scripts, "armed"), "planning-hook.sh"), encoding="utf-8").read()
    segment = INSTRUMENT_G4P % (ct, cl, co, decalage, gele)
    renommages = [("\ndef _lister_g4p(", "\ndef _lister_g4p_r("), ("\ndef candidats_g4p(", "\ndef _candidats_g4p_r(")]
    if "\ndef _lire_definition_g4p(" in texte:
        renommages.append(("\ndef _lire_definition_g4p(", "\ndef _lire_definition_g4p_r("))
        segment += INSTRUMENT_OCTETS_G4P
    for ancien, nouveau in renommages + [("\nimport urllib.parse\n", "\nimport urllib.parse\n" + segment)]:
        if texte.count(ancien) != 1:
            raise RuntimeError("copie instrumentée : %d occurrence(s) de %r" % (texte.count(ancien), ancien))
        texte = texte.replace(ancien, nouveau)
    d = ctx.unique("instr-g4p")
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "planning-hook.sh"), "w", encoding="utf-8") as fh:
        fh.write(texte)
    os.chmod(os.path.join(d, "planning-hook.sh"), 0o755)
    return d


def _vide(chemin):
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    open(chemin, "w").close()


def _remplir(dossier, n, prefixe="x", ext=".dat", mix_md=False):
    for i in range(n):
        _vide(os.path.join(dossier, "%s%04d%s" % (prefixe, i, ".md" if (mix_md and i % 2) else ext)))


def juge_lourd(octets, continuations=False):
    """Définition d'un JUGE de nom `ent`, de `octets` octets environ : le corps est rempli de lignes courtes, ou, avec `continuations`, c'est le FRONTMATTER qui
    porte les lignes (une clé `notes:` à continuations : le coût de parse de `frontmatter_agent`, `deriver_role` et `agent_a_bash` croît avec elles)."""
    tete = "---\nname: ent\ndescription: x\ntools: Read, Bash\ndisallowedTools: Write, Edit\n"
    ligne = "  - c\n" if continuations else "Corps.\n"
    n = max((octets - len(tete) - 12) // len(ligne), 0)
    if continuations:
        return tete + "notes:\n" + ligne * n + "---\nC\n"
    return tete + "---\n" + ligne * n


def forme_g4p(ctx, nom):
    """(racine du lab, HOME du compte) de la forme `nom` de la grille. `.claude/agents` porte toujours la définition d'un juge `ent` : seule la forme (budget
    dépassé ou non) décide du jugement. Les formes d'octets et de plugins ajoutent d'autres définitions de JUGES de nom `ent` (jamais jugées en elles-mêmes)."""
    lab = fabriquer_lab(ctx, "g4p-20-" + nom.replace(" ", "-"), agents={"ent-juge": agent_juge("ent")})
    home = dossier_neuf(ctx, "home-g4p-20")
    agents = os.path.join(lab, ".claude", "agents")
    if nom == "petit":
        _remplir(agents, 5)
    elif nom == "1x900":
        _remplir(agents, 900)
    elif nom == "1x2000":
        _remplir(agents, 2000)
    elif nom == "16x1001":
        for k in range(16):
            _remplir(os.path.join(agents, "d%02d" % k), 1001)
    elif nom == "256x10":
        for k in range(256):
            _remplir(os.path.join(agents, "d%03d" % k), 10)
    elif nom == "300x3":
        for k in range(300):
            _remplir(os.path.join(agents, "d%03d" % k), 3)
    elif nom in ("10niveaux x40", "10niveaux x60"):
        largeur, courant = int(nom[-2:]), agents
        for niveau in range(10):
            _remplir(courant, largeur, prefixe="n%d-" % niveau)
            courant = os.path.join(courant, "sous")
            os.makedirs(courant, exist_ok=True)
    elif nom == "mixte 5x300":
        for k in range(5):
            _remplir(os.path.join(agents, "m%d" % k), 300, mix_md=True)
    elif nom == "40x10 md":
        for k in range(40):
            _remplir(os.path.join(agents, "d%02d" % k), 10, ext=".md")
    elif nom == "300+600":
        _remplir(agents, 299)
        _remplir(os.path.join(agents, "gros"), 600)
    elif nom == "lien 2000":
        reel = dossier_neuf(ctx, "reel-g4p-20")
        ecrire(os.path.join(reel, "ent-juge.md"), agent_juge("ent"))
        _remplir(reel, 2000)
        shutil.rmtree(agents)
        os.symlink(reel, agents)
    elif nom in ("octets 8x0.1M", "octets 11x0.1M", "octets 2x0.6M", "octets 1x2M"):
        n, mo = {"octets 8x0.1M": (8, 100000), "octets 11x0.1M": (11, 100000), "octets 2x0.6M": (2, 600000), "octets 1x2M": (1, 2000000)}[nom]
        for i in range(n):
            ecrire(os.path.join(agents, "lourd", "ent-%d.md" % i), juge_lourd(mo))
    elif nom in ("frontmatter 3x0.3M", "frontmatter 4x0.3M"):
        for i in range(int(nom[12])):
            ecrire(os.path.join(agents, "fm", "ent-%d.md" % i), juge_lourd(300000, continuations=True))
    elif nom in ("portees 0.4+0.4", "portees 0.4+0.4+0.4"):
        ecrire(os.path.join(agents, "a", "ent-a.md"), juge_lourd(400000))
        ecrire(os.path.join(home, ".claude", "agents", "ent-compte.md"), juge_lourd(400000))
        if nom.endswith("+0.4+0.4"):
            ecrire(os.path.join(agents, "b", "ent-b.md"), juge_lourd(400000))
    elif nom in ("plugin 5x100", "plugin 60x150"):
        version = os.path.join(home, ".claude", "plugins", "cache", "mkt", "monplug", "1.0.0")
        ecrire(os.path.join(version, "agents", "ent.md"), agent_juge("ent"))
        k, largeur = (5, 100) if nom == "plugin 5x100" else (60, 150)
        for i in range(k):
            _remplir(os.path.join(version, "mods", "m%02d" % i), largeur)
    elif nom == "fifo":
        os.mkfifo(os.path.join(agents, "ent-fifo.md"))
        _remplir(agents, 20)
    else:
        raise RuntimeError("forme inconnue " + nom)
    return lab, home


# (forme, verdict attendu, agent_type) : « juge » dès que la forme dépasse un budget (travail 1024 = 2 x 512, octets 1 Mio, dossiers 256, plugins 8192), « silence » sinon
# (des juges seuls, index complet). Les formes d'octets : 8 x 0,1 Mo = 0,8 Mo (silence), 11 x 0,1 Mo = 1,1 Mo (jugé), le frontmatter à continuations 3 x 0,3 = 0,9
# (silence) et 4 x 0,3 = 1,2 (jugé), une portée du compte et deux du lab (0,8 silence, 1,2 jugé), un seul fichier de 2 Mio (plus que la lecture bornée : illisible).
GRILLE_G4P = (("petit", "silence", "ent"), ("1x900", "juge", "ent"), ("1x2000", "juge", "ent"), ("16x1001", "juge", "ent"), ("256x10", "juge", "ent"),
              ("300x3", "juge", "ent"), ("10niveaux x40", "silence", "ent"), ("10niveaux x60", "juge", "ent"), ("mixte 5x300", "juge", "ent"),
              ("40x10 md", "silence", "ent"), ("300+600", "juge", "ent"), ("lien 2000", "juge", "ent"),
              ("octets 8x0.1M", "silence", "ent"), ("octets 11x0.1M", "juge", "ent"), ("octets 2x0.6M", "juge", "ent"), ("octets 1x2M", "juge", "ent"),
              ("frontmatter 3x0.3M", "silence", "ent"), ("frontmatter 4x0.3M", "juge", "ent"),
              ("portees 0.4+0.4", "silence", "ent"), ("portees 0.4+0.4+0.4", "juge", "ent"),
              ("plugin 5x100", "silence", "monplug:ent"), ("plugin 60x150", "juge", "monplug:ent"), ("fifo", "silence", "ent"))


def grille_g4p(ctx, dossier_scripts, formes=None):
    """[(forme, événement, verdict, noms lus et lstat de `_lister_g4p`, total de la descente, octets de définitions lus)] de la grille sur le hook du dossier donné
    (récent ou ancien), ou de `formes` (sous-ensemble de noms)."""
    ct, cl, co = ctx.unique("compte-total"), ctx.unique("compte-lister"), ctx.unique("compte-octets")
    instrumente = copie_instrumentee(ctx, dossier_scripts, ct, cl, co, gele=True)
    lignes = []
    formes_en_cache = ctx.__dict__.setdefault("formes_g4p", {})
    for nom, _attendu, agent_type in GRILLE_G4P:
        if formes is not None and nom not in formes:
            continue
        if nom not in formes_en_cache:   # les formes sont lues sans être modifiées : construites une fois par suite
            formes_en_cache[nom] = forme_g4p(ctx, nom)
        lab, home = formes_en_cache[nom]
        for evenement, fabrique in EVENEMENTS_09:
            for f in (ct, cl, co):
                open(f, "w").close()
            rc, out, err = ctx.lancer(fabrique(lab, agent_type, RAPPORT_SANS_PREUVE), cwd=lab, dossier=instrumente, extra_env={"HOME": home})
            verdict = "juge" if _attendu_juge(evenement, rc, out, err) is None else ("silence" if (classer(rc, out) == "silence" and not err) else "autre")
            lignes.append((nom, evenement, verdict, os.path.getsize(cl), os.path.getsize(ct), os.path.getsize(co)))
    return lignes


def controle_g4p_20(ctx, script):
    """R-G4P-20 (46.1-fix-6 passes 3 et 4, P461-MGR-D-09) : le travail total avant décision est borné par des constantes GLOBALES. Pour CHAQUE forme de GRILLE_G4P
    et aux deux événements : verdict attendu (jugé dès que la forme dépasse un budget), noms lus + lstat de l'énumérateur <= BORNE_TRAVAIL_G4P + 2 (+ BORNE_TRAVAIL_PLUGIN_G4P
    + 2 pour une forme de plugin), total de la descente (noms + lstat) <= la même borne + BORNE_TRAVAIL_G4P (les plugins ont leur compteur), octets de définitions
    lus <= BORNE_OCTETS_G4P + 1. Comptes, jamais une durée."""
    chemin = os.path.join(_dossier(ctx, script), "planning-hook.sh")
    texte = open(chemin, encoding="utf-8").read()
    constantes = {}
    for nom in ("BORNE_ENTREES_G4P", "BORNE_TRAVAIL_PLUGIN_G4P"):
        m = re.search(r"^%s = (\d+)$" % nom, texte, flags=re.M)
        if not m:
            return False, "%s attendue (entier) dans le hook" % nom
        constantes[nom] = int(m.group(1))
    if not re.search(r"^BORNE_TRAVAIL_G4P = 2 \* BORNE_ENTREES_G4P$", texte, flags=re.M) or not re.search(r"^BORNE_OCTETS_G4P = BORNE_LECTURE_DEFINITION$", texte, flags=re.M):
        return False, "BORNE_TRAVAIL_G4P = 2 * BORNE_ENTREES_G4P et BORNE_OCTETS_G4P = BORNE_LECTURE_DEFINITION attendues dans le hook"
    borne_t, borne_p, borne_o = 2 * constantes["BORNE_ENTREES_G4P"], constantes["BORNE_TRAVAIL_PLUGIN_G4P"], 1048576
    attendus, fautes, pire = {nom: (verdict, agent) for nom, verdict, agent in GRILLE_G4P}, [], [0, 0, 0]
    for nom, evenement, verdict, lister, total, octets in grille_g4p(ctx, _dossier(ctx, script)):
        plugin = attendus[nom][1] != "ent"
        plafond_l = borne_t + 2 + (borne_p + 2 if plugin else 0)
        pire = [max(pire[0], lister), max(pire[1], total), max(pire[2], octets)]
        if verdict != attendus[nom][0]:
            fautes.append("%s %s : verdict %s attendu — obtenu %s" % (nom, evenement, attendus[nom][0], verdict))
        if lister > plafond_l:
            fautes.append("%s %s : %d noms lus et lstat de l'énumérateur (borne %d)" % (nom, evenement, lister, plafond_l))
        if total > plafond_l + borne_t:
            fautes.append("%s %s : %d noms lus et lstat au total (borne %d)" % (nom, evenement, total, plafond_l + borne_t))
        if octets > borne_o + 1:
            fautes.append("%s %s : %d octets de définitions lus (borne %d)" % (nom, evenement, octets, borne_o + 1))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "%d formes x 2 événements : verdicts attendus ; énumérateur <= %d (pire %d), total <= %d (pire %d), octets <= %d (pire %d)" % (
                              len(GRILLE_G4P), borne_t + 2 + borne_p + 2, pire[0], borne_t + 2 + borne_p + 2 + borne_t, pire[1], borne_o + 1, pire[2]))


def _jouer_delai(ctx, instrumente, forme, valeur, mode_obs=None):
    """Rejoue `forme` (hand-back puis arrêt) sur la copie instrumentée avec VF_TEST_DELAI_G4P_S = `valeur` (None : variable absente) ; rend [(événement, verdict)]."""
    lab, home = forme_g4p(ctx, forme)
    sortie = []
    for evenement, fabrique in EVENEMENTS_09:
        extra = {"HOME": home, "VF_TEST_DELAI_G4P_S": valeur}
        rc, out, err = ctx.lancer(fabrique(lab, "ent", RAPPORT_SANS_PREUVE), cwd=lab, dossier=instrumente, extra_env=extra)
        sortie.append((evenement, "juge" if _attendu_juge(evenement, rc, out, err) is None else ("silence" if classer(rc, out) == "silence" else "autre")))
    return sortie


def controle_g4p_21(ctx, script):
    """R-G4P-21 (46.1-fix-6 passe 4, échéance interne ; P461-HEAD-D-03) : le travail avant décision vérifie une échéance MONOTONE interne (DELAI_TRAVAIL_G4P_S, la
    moitié de ECHEANCE_COEUR_S) ; dépassée, l'index est incomplet, donc jugé, quelle que soit la forme. Jamais une durée : (a) INJECTION — VF_TEST_DELAI_G4P_S=0 juge
    la forme `petit` (qui se tait sans la variable) aux deux événements, et le journal porte le signal `delai-g4p` ; (b) la variable ne peut JAMAIS allonger le
    délai — sur une copie dont l'horloge monotone est décalée de 4,5 s pendant `candidats_g4p` (plus que le défaut de 4 s), la valeur 1000, `inf`, `nan`, `-1`,
    `abc`, `1e9` laissent le rapport jugé comme sans variable, alors que sans décalage la même valeur laisse `petit` silencieux ; (c) `_delai_g4p` rend le défaut pour
    toute valeur qui n'est pas strictement plus courte."""
    d = ctx.copie_forcee(_dossier(ctx, script), "armed")
    o = ctx.copie_forcee(_dossier(ctx, script), "observe")
    fautes = []
    sans_decalage = copie_instrumentee(ctx, _dossier(ctx, script), ctx.unique("c1"), ctx.unique("c2"), ctx.unique("c3"), 0.0)
    avec_decalage = copie_instrumentee(ctx, _dossier(ctx, script), ctx.unique("c1"), ctx.unique("c2"), ctx.unique("c3"), 4.5)
    # (a) injection
    for evenement, verdict in _jouer_delai(ctx, sans_decalage, "petit", "0"):
        if verdict != "juge":
            fautes.append("injection 0, %s : jugé attendu — obtenu %s" % (evenement, verdict))
    for evenement, verdict in _jouer_delai(ctx, sans_decalage, "petit", None):
        if verdict != "silence":
            fautes.append("sans variable, %s : silence attendu — obtenu %s" % (evenement, verdict))
    lab, home = forme_g4p(ctx, "petit")
    cache = dossier_neuf(ctx, "cache-g4p-21")
    rc, out, err = ctx.lancer(payload_stop(lab, "ent", RAPPORT_SANS_PREUVE), cwd=lab, dossier=o, extra_env={"HOME": home, "VF_TEST_DELAI_G4P_S": "0", "XDG_CACHE_HOME": cache})
    if rc != 0 or out != b"" or not any("delai-g4p" in l for l in lignes_journal(cache)):
        fautes.append("injection 0 (observe) : une ligne delai-g4p attendue — obtenu rc=%d %s" % (rc, lignes_journal(cache)))
    # (b) jamais plus long que le défaut
    for valeur in (None, "1000", "1e9", "inf", "nan", "-1", "abc", ""):
        for evenement, verdict in _jouer_delai(ctx, avec_decalage, "petit", valeur):
            if verdict != "juge":
                fautes.append("horloge décalée de 4,5 s, VF_TEST_DELAI_G4P_S=%r, %s : jugé attendu (le défaut de 4 s est dépassé) — obtenu %s" % (valeur, evenement, verdict))
    for evenement, verdict in _jouer_delai(ctx, sans_decalage, "petit", "1000"):
        if verdict != "silence":
            fautes.append("valeur 1000 sans décalage, %s : silence attendu — obtenu %s" % (evenement, verdict))
    # (c) la fonction elle-même
    chemin = os.path.join(_dossier(ctx, script), "planning-hook.sh")
    espace = {"__name__": "x"}
    exec(compile(corps_python(open(chemin, encoding="utf-8").read()), chemin, "exec"), espace)
    defaut = espace["DELAI_TRAVAIL_G4P_S"]
    if defaut != espace["ECHEANCE_COEUR_S"] / 2 or not 0 < defaut < espace["ECHEANCE_COEUR_S"]:
        fautes.append("DELAI_TRAVAIL_G4P_S = %r : la moitié de ECHEANCE_COEUR_S (%r) attendue" % (defaut, espace["ECHEANCE_COEUR_S"]))
    for brut, attendu in (("", defaut), ("abc", defaut), ("nan", defaut), ("inf", defaut), ("-1", defaut), (str(defaut), defaut), ("1000", defaut), ("1e9", defaut),
                          ("0", 0.0), ("0.5", 0.5), (str(defaut - 0.25), defaut - 0.25), (None, defaut)):
        if espace["_delai_g4p"](brut) != attendu:
            fautes.append("_delai_g4p(%r) = %r (attendu %r)" % (brut, espace["_delai_g4p"](brut), attendu))
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "injection 0 : jugé aux deux événements (signal delai-g4p), sans variable : silence ; horloge décalée de 4,5 s : jugé avec 1000, 1e9, inf, nan, -1, abc ou vide ; "
                          "`_delai_g4p` ne rend jamais plus que la moitié de l'échéance du cœur")


def controle_g4p_22(ctx, script):
    """R-G4P-22 (46.1-fix-6 passe 4) : l'ouverture des définitions est NON BLOQUANTE. Un FIFO substitué à un `.md` régulier entre le `lstat` et l'ouverture (TOCTOU)
    ne bloque ni `_lire_definition_g4p` (rend `illisible`) ni `_candidat_g4p` (rend faux) : appelées sur un FIFO dans un sous-processus à échéance de 10 s, un
    blocage est un échec. Un lien symbolique n'est pas suivi (`O_NOFOLLOW`)."""
    chemin = os.path.join(_dossier(ctx, script), "planning-hook.sh")
    core = ctx.unique("core-g4p-22") + ".py"
    with open(core, "w", encoding="utf-8") as fh:
        fh.write(corps_python(open(chemin, encoding="utf-8").read()))
    fifo, reel, lien = ctx.unique("fifo-g4p-22"), ctx.unique("reel-g4p-22"), ctx.unique("lien-g4p-22")
    os.mkfifo(fifo)
    ecrire(reel, agent_juge("ent"))
    os.symlink(reel, lien)
    code = ("import signal, sys, time, os\nsignal.alarm(10)\ng = {'__name__': 'x'}\nexec(compile(open(%r).read(), %r, 'exec'), g)\n"
            "etat = {'octets': 0, 'incomplet': False, 'arret': False, 'delai': False, 'echeance': time.monotonic() + 100}\n"
            "print(g['_lire_definition_g4p'](%r, etat)[0], g['_candidat_g4p'](%r, 'x.md', 'ent'), g['_lire_definition_g4p'](%r, dict(etat))[0], g['_candidat_g4p'](%r, 'x.md', 'ent'), g['_lire_definition_g4p'](%r, dict(etat))[0])\n"
            % (core, core, fifo, fifo, lien, lien, reel))
    try:
        p = subprocess.run([sys.executable, "-I", "-c", code], stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=30)
    except subprocess.TimeoutExpired:
        return False, "FIFO : l'ouverture d'une définition ou de son en-tête BLOQUE (timeout)"
    sortie = p.stdout.decode("utf-8", "replace").strip()
    if p.returncode != 0 or sortie != "illisible False illisible False ok":
        return False, "FIFO, lien puis fichier régulier : « illisible False illisible False ok » attendu — obtenu rc=%d %r %s" % (p.returncode, sortie, court(p.stderr))
    return True, "FIFO : `_lire_definition_g4p` rend illisible et `_candidat_g4p` faux sans bloquer ; lien symbolique non suivi ; fichier régulier lu"


# =================================================================================================
# Canary de session : cas G4P-handback et G4P-stop (R-CANG-G4P)
# =================================================================================================
EVENEMENTS_CABLES = ("PreToolUse", "SubagentStop", "CwdChanged", "FileChanged", "SessionStart")


def dossier_canary(ctx, valeur, hook=None, canary=None):
    """`<projet>/.claude/scripts` jetable (forme du scope projet) : check-gates-alive.sh du dépôt et planning-hook.sh (celui de `hook`, à défaut le réel)
    dont les huit constantes ARMEMENT_* valent `valeur` (`observe` ou `armed`) ; `valeur` None : le hook n'est pas réécrit (l'état livré). `canary` : le
    check-gates-alive.sh à copier (défaut : celui du dépôt ; un mutant du canary le remplace)."""
    texte = open(os.path.join(hook or ctx.scripts_dir, "planning-hook.sh"), encoding="utf-8").read()
    if valeur is not None:
        texte, n = re.subn(REGEX_ARMEMENT, r'\1"' + valeur + '"', texte, flags=re.M)
        if n != 8:
            raise RuntimeError("huit constantes ARMEMENT_* attendues, %d trouvée(s)" % n)
    d = os.path.join(ctx.unique("projet-canary-" + str(valeur)), ".claude", "scripts")
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "planning-hook.sh"), "w", encoding="utf-8") as fh:
        fh.write(texte)
    shutil.copy(canary or os.path.join(ctx.scripts_dir, "check-gates-alive.sh"), os.path.join(d, "check-gates-alive.sh"))
    for nom in ("planning-hook.sh", "check-gates-alive.sh"):
        os.chmod(os.path.join(d, nom), 0o755)
    return d


def lancer_canary(ctx, d):
    """Lance le check-gates-alive.sh de `d` dans une session adhérente, `--settings` vers un réglage jetable qui porte la commande de référence
    (hooks.json, scope projet) sous les cinq événements."""
    if TOKEN not in (ctx.cmd or ""):
        raise RuntimeError("la commande enregistrée ne porte pas le jeton " + TOKEN)
    projet = os.path.dirname(os.path.dirname(d))
    lab = ctx.unique("session-canary")
    ecrire(os.path.join(lab, ".planning", "config.json"), '{"planning_version": "cycles-v1"}')
    commande = ctx.cmd.replace(TOKEN, '"$CLAUDE_PROJECT_DIR"/.claude/scripts')
    hooks = {}
    for evt in EVENEMENTS_CABLES:
        groupe = {"hooks": [{"type": "command", "command": commande}]}
        if evt == "PreToolUse":
            groupe["matcher"] = "Write"
        hooks[evt] = [groupe]
    reglage = os.path.join(ctx.unique("reglage-canary"), "settings.json")
    ecrire(reglage, json.dumps({"hooks": hooks}))
    p = subprocess.run(["bash", os.path.join(d, "check-gates-alive.sh"), "--settings=" + reglage], input=json.dumps({"cwd": lab}).encode("utf-8"),
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE, env={"PATH": os.environ.get("PATH", "/usr/bin:/bin"), "HOME": ctx.home, "CLAUDE_PROJECT_DIR": projet},
                       cwd=lab, timeout=240)
    return p.returncode, p.stdout, p.stderr


def controle_cang_sequence(ctx, script, canary=None):
    """R-CANG-G4P, cas `G4P-sequence` (46.1-10, P461-D-04b) : sur une copie ARMÉE dont le compteur est neutralisé (`# g4p-compteur`), le second arrêt du même
    agent_id est bloqué de nouveau : le canary le SIGNALE (code 0, UNE ligne) en nommant G4P-sequence, et aucun autre cas. `canary` : le check-gates-alive.sh
    à rejouer (défaut : celui du dépôt ; un mutant de la méthode de séquence le remplace)."""
    sans_compteur, raison = make_hook_mutant(ctx, "G4P-SEQ-COMPTEUR", "# g4p-compteur", "if False:  # g4p-compteur")
    if sans_compteur is None:
        return False, "mutant du hook invalide : " + raison
    rc, out, err = lancer_canary(ctx, dossier_canary(ctx, "armed", hook=sans_compteur, canary=canary))
    lignes = [l for l in out.decode("utf-8", "replace").split("\n") if l]
    if rc != 0 or len(lignes) != 1 or not lignes[0].startswith("[planning-core] canary : ") or "G4P-sequence" not in lignes[0] \
            or "G4P-handback" in lignes[0] or "G4P-stop" in lignes[0]:
        return False, "compteur neutralisé : signal G4P-sequence attendu (code 0, UNE ligne, ni G4P-handback ni G4P-stop) — obtenu code %d, %s" % (rc, court(out) if out else "aucun signal")
    return True, "compteur neutralisé (copie armée) : code 0, UNE ligne qui nomme G4P-sequence et aucun autre cas"


def controle_cang_g4p(ctx, script):
    """R-CANG-G4P : le check-gates-alive.sh du dépôt porte `G4P-handback`, `G4P-stop` et `G4P-sequence` (producteur synthétique `canary-producteur`, doté de Bash) ;
    état livré (G4P en observe) : cas en observation, code 3, stdout vide ; copie armée (toutes les étapes) : deny pour le premier, block pour le
    deuxième, la séquence du compteur pour le troisième (blocage unique, passage tracé, non-rejugement après hand-back), code 3 ; copie où evaluer_g4p ne
    rend jamais de verdict : signal (code 0, UNE ligne) qui nomme G4P-handback et G4P-stop, observe comme armée ; compteur neutralisé : signal G4P-sequence."""
    chemin = os.path.join(ctx.scripts_dir, "check-gates-alive.sh")
    texte = open(chemin, encoding="utf-8").read()
    fautes = []
    for cas in ('"G4P-handback|G4P|nominal|SubagentHandback:sans-sortie@" + AGENT_PRODUCTEUR + "|"', '"G4P-stop|G4P|nominal|SubagentStop:sans-sortie@" + AGENT_PRODUCTEUR + "|"',
                '"G4P-sequence|G4P|nominal|SubagentStop:sequence@" + AGENT_PRODUCTEUR + "|"'):
        if texte.count(cas) != 1:
            fautes.append("le cas %s n'est pas (une seule fois) dans CANARIS" % cas)
    if "canary-producteur" not in texte or "tools: Read, Bash" not in texte:
        fautes.append("la définition du producteur synthétique doté de Bash (canary-producteur) n'est pas dans DEFINITIONS_CANARY")
    if '"canary-agent"' in texte:
        fautes.append("le canary porte encore un agent_id constant (canary-agent) : un hand-back puis un arrêt du même agent_id ne se jugent plus l'un l'autre (P461-D-04)")
    if fautes:
        return False, "; ".join(fautes)
    dossier = _dossier(ctx, script)
    rc, out, err = lancer_canary(ctx, dossier_canary(ctx, None, hook=dossier))
    if rc != 3 or out != b"":
        fautes.append("état livré : code 3 et stdout vide attendus — obtenu rc=%d stdout=%s stderr=%s" % (rc, court(out), court(err)))
    rc, out, err = lancer_canary(ctx, dossier_canary(ctx, "observe", hook=dossier))
    if rc != 3 or out != b"":
        fautes.append("copie observe : code 3 et stdout vide attendus (les deux cas trouvent leur ligne d'observation) — obtenu rc=%d stdout=%s" % (rc, court(out)))
    rc, out, err = lancer_canary(ctx, dossier_canary(ctx, "armed", hook=dossier))
    if rc != 3 or out != b"":
        fautes.append("copie armée : code 3 et stdout vide attendus (deny pour G4P-handback, block pour G4P-stop, la séquence du compteur pour G4P-sequence) — obtenu rc=%d stdout=%s" % (rc, court(out)))
    neutre, raison = make_hook_mutant(ctx, "G4P-NEUTRE", "# g4p-verdict", "return []  # g4p-verdict")
    if neutre is None:
        return False, "mutant du hook invalide : " + raison
    for valeur in ("observe", "armed"):
        rc, out, err = lancer_canary(ctx, dossier_canary(ctx, valeur, hook=neutre))
        lignes = [l for l in out.decode("utf-8", "replace").split("\n") if l]
        if rc != 0 or len(lignes) != 1 or not lignes[0].startswith("[planning-core] canary : ") or "G4P-handback" not in lignes[0] \
                or "G4P-stop" not in lignes[0] or "G6-principal" in lignes[0] or "G1-sans-cadrage" in lignes[0]:
            fautes.append("evaluer_g4p neutralisé (%s) : code 0 et une ligne qui nomme G4P-handback et G4P-stop attendus — obtenu rc=%d %s" % (valeur, rc, court(out)))
    bon_seq, detail_seq = original_de(ctx, "R-CANG-SEQ", lambda c, s: controle_cang_sequence(c, s))
    if not bon_seq:
        fautes.append(detail_seq)
    return (not fautes), ("; ".join(fautes[:4]) if fautes else
                          "canary : état livré et copie observe, code 3 (les cas G4P-handback, G4P-stop et G4P-sequence trouvent leur ligne d'observation) ; copie armée, code 3 (deny, "
                          "block, puis la séquence : premier arrêt bloqué, second passé avec UNE ligne contournement-plafond, arrêt jugé au hand-back passé sans ligne) ; evaluer_g4p neutralisé : "
                          "code 0 et une ligne qui nomme G4P-handback et G4P-stop, observe comme armée ; " + detail_seq)


# --- Mutants --------------------------------------------------------------------------------------------------------
def original_de(ctx, ident, controle):
    """Résultat d'un contrôle sur le script réel, calculé une seule fois (les sections et les mutants lisent la même exécution)."""
    if ident not in ctx.originaux:
        ctx.originaux[ident] = controle(ctx, ctx.scripts_dir)
    return ctx.originaux[ident]


def tuer(ctx, ident, motif, remplacement, id_controle, controle):
    """Preuve d'opposabilité : le contrôle passe sur l'original, le témoin est inchangé sous le mutant, le contrôle rougit sous le mutant."""
    dossier, raison = make_hook_mutant(ctx, ident, motif, remplacement)
    if dossier is None:
        komut(ident, "mutant du cœur valide (texte distinct, bash -n, compilation du corps)", "mutant valide", raison)
        return
    original = original_de(ctx, id_controle, controle)
    if original[0] is None:   # contrôle sauté (accès non refusé sous root) : le mutant l'est avec lui, jamais « NON TUÉ » ni ✓
        print("SAUT MUT-" + ident + " " + original[1])
        ctx.sauts += 1
        return
    t_orig, t_mut = controle_temoin(ctx, ctx.scripts_dir), controle_temoin(ctx, dossier)
    mutant = controle(ctx, dossier)
    if not original[0]:
        komut(ident, "l'original passe %s (garde du témoin de la mutation)" % id_controle, "conforme", original[1])
    elif t_orig != t_mut:
        komut(ident, "témoin (Write neutre d'un lab adhérent) inchangé sous le mutant", str(t_orig), str(t_mut))
    elif mutant[0]:
        komut(ident, "%s rougit sous le mutant" % id_controle, "rouge", "vert : " + mutant[1] + " (mutant non opposable)")
    else:
        okmut(ident, "%s rougit · attendu (original) : %s · obtenu (mutant) : %s · témoin inchangé" % (id_controle, original[1], mutant[1]))


def sec_gram(ctx):
    for ident, ctrl, titre in (
            ("R-G4P-GRAM-01", controle_gram_01, "grammaire, messages acceptés"),
            ("R-G4P-GRAM-02", controle_gram_02, "grammaire, jumeaux négatifs refusés")):
        bon, detail = original_de(ctx, ident, ctrl)
        ok(ident + " " + titre + " : " + detail) if bon else ko(ident, titre, "conforme", detail)


def sec_base(ctx):
    for ident, ctrl, titre in (
            ("R-G4P-01", controle_g4p_01, "copie observe, rapport sans sortie brute : une ligne gate=G4P"),
            ("R-G4P-02", controle_g4p_02, "copie armée, rapport sans sortie brute : un deny")):
        bon, detail = original_de(ctx, ident, ctrl)
        ok(ident + " " + titre + " : " + detail) if bon else ko(ident, titre, "conforme", detail)


def sec_stop(ctx):
    for ident, ctrl, titre in (
            ("R-G4P-03", controle_g4p_03, "périmètre : juges, managers, agents sans Bash, fil principal, agent inconnu exclus ; illisible jugé"),
            ("R-G4P-04", controle_g4p_04, "SubagentStop hors mode auto : decision block, code 0, jamais le code 2"),
            ("R-G4P-05", controle_g4p_05, "mode auto : SubagentStop n'évalue rien"),
            ("R-G4P-06", controle_g4p_06, "dérogation nominative à usage unique"),
            ("R-G4P-07", controle_g4p_07, "erreur interne : armée refuse, observe observe"),
            ("R-G4P-08", controle_g4p_08, "lab dev : octet vide"),
            ("R-G4P-09", controle_g4p_09, "P461-D-02 : jugé dès l'ambiguïté, union des portées, incomplétude, exclusions, absence"),
            ("R-G4P-10", controle_g4p_10, "P461-D-03 : lab du cwd OU du projet pour SubagentHandback et SubagentStop"),
            ("R-G4P-15", controle_g4p_15, "T-461-06-2 : budget global d'entrées, index incomplet jugé"),
            ("R-G4P-16", controle_g4p_16, "T-461-07-1 : adhésion indéterminée tranchée par lab, tracée"),
            ("R-G4P-17", controle_g4p_17, "verrou de l'état tenu : décision inchangée, erreur tracée"),
            ("R-G4P-18", controle_g4p_18, "chemin du tool_input ignoré pour SubagentHandback"),
            ("R-G4P-19", controle_g4p_19, "énumération d'un dossier bornée avant sa liste complète"),
            ("R-G4P-20", controle_g4p_20, "point fixe : travail total avant décision borné globalement (noms, lstat, octets, plugins), grille de formes"),
            ("R-G4P-21", controle_g4p_21, "échéance interne : injection, jamais plus longue que le défaut"),
            ("R-G4P-22", controle_g4p_22, "ouverture des définitions non bloquante (FIFO)"),
            ("R-G4P-11", controle_g4p_11, "P461-D-04 : un seul blocage par agent_id, passage tracé"),
            ("R-G4P-12", controle_g4p_12, "P461-D-04 : jamais rejugé après hand-back, stop_hook_active lu"),
            ("R-G4P-13", controle_g4p_13, "P461-D-04a : état borné, sous verrou, jamais suivi")):
        bon, detail = original_de(ctx, ident, ctrl)
        ok(ident + " " + titre + " : " + detail) if bon else ko(ident, titre, "conforme", detail)
    bon, detail = original_de(ctx, "R-G4P-14", controle_g4p_14)
    if bon is None:   # accès non refusé (root) : sauté et compté, le libellé n'est PAS imprimé (`--exige=R-G4P-14` rougit)
        print("SAUT R-G4P-14 " + detail)
        ctx.sauts += 1
    elif bon:
        ok("R-G4P-14 P461-D-02 : dossier d'agents existant mais non listable → jugé ; absent → portée vide : " + detail)
    else:
        ko("R-G4P-14", "dossier d'agents existant mais non listable → jugé ; absent → portée vide", "conforme", detail)


def sec_canary(ctx):
    bon, detail = original_de(ctx, "R-CANG-G4P", controle_cang_g4p)
    ok("R-CANG-G4P " + detail) if bon else ko("R-CANG-G4P", "le canary porte G4P-handback et G4P-stop et les rejoue comme la table le dérive", "conforme", detail)


def mutant_canary(ctx, ident, motif, remplacement, nom_controle, controle):
    """MUT-<ident> sur le CANARY (check-gates-alive.sh) : l'UNIQUE occurrence de `motif` est remplacée ; le contrôle (qui rejoue le canary muté) doit rougir,
    l'original passant. Texte absent ou ambigu, ou syntaxe invalide : un KO nommé."""
    texte = open(os.path.join(ctx.scripts_dir, "check-gates-alive.sh"), encoding="utf-8").read()
    if texte.count(motif) != 1:
        komut(ident, "motif unique dans check-gates-alive.sh", "1 occurrence", "%d occurrence(s)" % texte.count(motif))
        return
    dossier = ctx.unique("mut-canary-" + ident.lower())
    os.makedirs(dossier, exist_ok=True)
    chemin = os.path.join(dossier, "check-gates-alive.sh")
    with open(chemin, "w", encoding="utf-8") as fh:
        fh.write(texte.replace(motif, remplacement))
    os.chmod(chemin, 0o755)
    p = subprocess.run(["bash", "-n", chemin], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if p.returncode != 0:
        komut(ident, "texte muté valide (bash -n)", "mutant valide", "bash -n ÉCHOUE : " + court(p.stderr))
        return
    original = original_de(ctx, "R-CANG-SEQ", lambda c, s: controle(c, s))
    mutant = controle(ctx, ctx.scripts_dir, canary=chemin)
    if not original[0]:
        komut(ident, "l'original passe %s" % nom_controle, "conforme", original[1])
    elif mutant[0]:
        komut(ident, "%s rougit sous le mutant" % nom_controle, "rouge", "vert : " + mutant[1] + " (mutant non opposable)")
    else:
        okmut(ident, "%s rougit · attendu (original) : %s · obtenu (mutant) : %s" % (nom_controle, original[1], mutant[1]))


def sec_mutants_stop(ctx):
    # MUT-CANG-SEQUENCE (46.1-10) : la méthode de séquence du canary réduite au premier arrêt (elle rend `sequence` sans jouer le second arrêt) ne voit plus un compteur neutralisé.
    mutant_canary(ctx, "CANG-SEQUENCE", "            avant = self.lignes_plafond()\n            second = self.jouer(mode, spec)\n",
                  "            return \"sequence\"\n            avant = self.lignes_plafond()\n            second = self.jouer(mode, spec)\n",
                  "R-CANG-G4P « compteur neutralisé : signal G4P-sequence »", controle_cang_sequence)
    tuer(ctx, "G4P-AUTO", "# g4p-auto", "if False:  # g4p-auto", "R-G4P-05", controle_g4p_05)
    # Re-ciblés par 46.1-06 : la ligne du périmètre appelle désormais `perimetre_g4p` ; le mutant juge tout agent qui a une définition (juges, managers et
    # agents sans Bash compris), ce que R-G4P-03 refuse.
    tuer(ctx, "G4P-ROLE", "# g4p-perimetre", "if not candidats:  # g4p-perimetre", "R-G4P-03", controle_g4p_03)
    tuer(ctx, "G4P-CAPACITE", "# g4p-capacite", "if False:  # g4p-capacite", "R-G4P-03", controle_g4p_03)
    # MUT-G4P-UNION : l'ancienne résolution — le premier niveau qui trouve gagne, deux définitions de rôles différents se contredisent (« inconnu »), la
    # première définition seule décide — réinjectée sur la ligne de l'union.
    tuer(ctx, "G4P-UNION", "# g4p-union",
         "if trouves: candidats.extend(trouves[:1] if len({role for role, _chemin in trouves}) < 2 else []); break", "R-G4P-09", controle_g4p_09)
    # P461-D-02 (46.1-15) : un mutant par règle de la décision, chacun sur la ligne de son marqueur.
    tuer(ctx, "G4P-INCOMPLET", "# g4p-incomplet", "if False:  # g4p-incomplet", "R-G4P-09", controle_g4p_09)
    tuer(ctx, "G4P-NON-LISTABLE", "# g4p-non-listable", "pass  # g4p-non-listable", "R-G4P-14", controle_g4p_14)
    tuer(ctx, "G4P-ILLISIBLE", "# g4p-illisible", "if False:  # g4p-illisible", "R-G4P-09", controle_g4p_09)
    tuer(ctx, "G4P-RECURSIF", "# g4p-recursif", "pass  # g4p-recursif", "R-G4P-09", controle_g4p_09)
    # exclusion dès qu'UN candidat est juge ou manager (au lieu de TOUS) ; aucun candidat jugé (au lieu de silence) : la ligne suivante devient morte
    tuer(ctx, "G4P-TOUS-EXCLUS", "# g4p-tous-exclus", "if any(role in (\"juge\", \"manager\") for role, _chemin in candidats):  # g4p-tous-exclus", "R-G4P-09", controle_g4p_09)
    tuer(ctx, "G4P-AUCUNE", "# g4p-aucune", "if not candidats:  # g4p-aucune\n        return True", "R-G4P-09", controle_g4p_09)
    # P461-D-03 / P461-D-03a (46.1-07) : un mutant par règle de A3, chacun sur la ligne de son marqueur `# a3-*`.
    tuer(ctx, "G4P-PROJET", "# a3-projet-lu", 'projet_lu = ""  # a3-projet-lu', "R-G4P-10", controle_g4p_10)
    tuer(ctx, "G4P-LAB-JUGEMENT", "# a3-lab-jugement",
         "jugement = (racine_projet if adherent_projet else (racine_cwd if adherent_cwd else None))  # a3-lab-jugement", "R-G4P-10", controle_g4p_10)
    tuer(ctx, "G4P-PROJET-ABSOLU", "# a3-projet-absolu", "projet_absolu = True  # a3-projet-absolu", "R-G4P-10", controle_g4p_10)
    tuer(ctx, "G4P-UNION-LABS", "# a3-union-labs", "agents = [jugement] if jugement is not None else []  # a3-union-labs", "R-G4P-10", controle_g4p_10)
    tuer(ctx, "G4P-CWD-PROCESSUS", "# a3-cwd-payload",
         "racine_cwd = racine_lab(cwd_payload if cwd_payload is not None else os.getcwd())  # a3-cwd-payload", "R-G4P-10", controle_g4p_10)
    # P461-D-04 (46.1-09) : un mutant par règle du compteur, chacun sur la ligne de son marqueur `# g4p-*`.
    tuer(ctx, "G4P-COMPTEUR", "# g4p-compteur", "if False:  # g4p-compteur", "R-G4P-11", controle_g4p_11)
    tuer(ctx, "G4P-ETAT-ECRITURE", "# g4p-etat-ecriture", "pass  # g4p-etat-ecriture", "R-G4P-11", controle_g4p_11)
    tuer(ctx, "G4P-PLAFOND-TRACE", "# g4p-plafond-trace", "pass  # g4p-plafond-trace", "R-G4P-11", controle_g4p_11)
    tuer(ctx, "G4P-HANDBACK-INSCRIT", "# g4p-handback-inscrit", "if False:  # g4p-handback-inscrit", "R-G4P-12", controle_g4p_12)
    tuer(ctx, "G4P-HANDBACK-CONSULTE", "# g4p-handback-consulte", "if False:  # g4p-handback-consulte", "R-G4P-12", controle_g4p_12)
    tuer(ctx, "G4P-STOP-ACTIF", "# g4p-stop-actif", "actif = False  # g4p-stop-actif", "R-G4P-12", controle_g4p_12)
    # absent ou null lu comme `true` : seul `false` reste un premier passage
    tuer(ctx, "G4P-STOP-ACTIF-NUL", "# g4p-stop-actif",
         'actif = contexte["payload"].get("stop_hook_active") is not False  # g4p-stop-actif', "R-G4P-12", controle_g4p_12)
    # P461-D-04a (46.1-16) : un mutant par garde de l'état, chacun sur la ligne de son marqueur `# g4p-etat-*` ; MUT-G4P-ETAT-VERROU meurt par la STRUCTURE (ast), jamais par une course.
    tuer(ctx, "G4P-ETAT-BORNE", "# g4p-etat-borne", "if False:  # g4p-etat-borne", "R-G4P-13", controle_g4p_13)
    tuer(ctx, "G4P-ETAT-EVICTION", "# g4p-etat-eviction", "pass  # g4p-etat-eviction", "R-G4P-13", controle_g4p_13)
    tuer(ctx, "G4P-ETAT-VERROU", "# g4p-etat-verrou", "pass  # g4p-etat-verrou", "R-G4P-13", controle_g4p_13)
    # 46.1-fix-6 : le verrou bloquant d'avant (LOCK_EX seul, sans reprise) -> R-G4P-17 ; le délai jamais atteint (la reprise ne finit plus) -> R-G4P-17
    tuer(ctx, "G4P-ETAT-VERROU-BLOQUANT", "# g4p-etat-verrou", "fcntl.flock(descripteur, fcntl.LOCK_EX); break  # g4p-etat-verrou", "R-G4P-17", controle_g4p_17)
    tuer(ctx, "G4P-ETAT-DELAI", "# g4p-etat-delai", "if False:  # g4p-etat-delai", "R-G4P-17", controle_g4p_17)
    tuer(ctx, "G4P-ENTREES", "# g4p-travail-lstat", "if False:  # g4p-travail-lstat", "R-G4P-15", controle_g4p_15)
    # passe 2 : `>=` au lieu de `>` (frontière à 512) -> R-G4P-15 ; l'énumération complète remise (la borne du parcours ne coupe plus) -> R-G4P-19
    tuer(ctx, "G4P-ENTREES-FRONTIERE", "# g4p-travail-lstat", 'if etat[cle] >= 2 * borne:  # g4p-travail-lstat', "R-G4P-15", controle_g4p_15)
    tuer(ctx, "G4P-ENUM-BORNE", "# g4p-enum-borne", "if False:  # g4p-enum-borne", "R-G4P-19", controle_g4p_19)
    # passe 3 : le dossier tronqué n'arrête plus la descente (`continue`) -> R-G4P-20 par le compte ; le budget n'est plus global (par dossier seulement) -> R-G4P-20 ;
    # la boucle de lstat ne s'arrête plus à la borne -> R-G4P-20
    tuer(ctx, "G4P-TRONQUE-ARRET", "# g4p-tronque-arret", "continue  # g4p-tronque-arret", "R-G4P-20", controle_g4p_20)
    tuer(ctx, "G4P-TRAVAIL-PAR-DOSSIER", "# g4p-travail-global", "restant = BORNE_TRAVAIL_G4P  # g4p-travail-global", "R-G4P-20", controle_g4p_20)
    tuer(ctx, "G4P-TRAVAIL-LSTAT", "# g4p-travail-lstat", "if False:  # g4p-travail-lstat", "R-G4P-20", controle_g4p_20)
    # passe 4 : les octets ne sont plus comptés -> R-G4P-20 ; le compteur propre des plugins sans borne -> R-G4P-20 ; l'échéance supprimée, ou allongeable par la
    # variable de test -> R-G4P-21 ; l'ouverture bloquante d'une définition ou de son en-tête -> R-G4P-22
    tuer(ctx, "G4P-OCTETS-COMPTE", "# g4p-octets-compte", 'pass  # g4p-octets-compte', "R-G4P-20", controle_g4p_20)
    tuer(ctx, "G4P-PLUGIN-BORNE", "# g4p-plugin-borne", 'entrees, lecture = _lister_g4p(dossier, racine, etat, "plugin", 10 ** 9)  # g4p-plugin-borne', "R-G4P-20", controle_g4p_20)
    tuer(ctx, "G4P-DELAI", "# g4p-echeance", "if False:  # g4p-echeance", "R-G4P-21", controle_g4p_21)
    tuer(ctx, "G4P-DELAI-INJECTE", "# g4p-delai-injecte", "if valeur == valeur and 0.0 <= valeur:  # g4p-delai-injecte", "R-G4P-21", controle_g4p_21)
    tuer(ctx, "G4P-OUVERTURE-DEFINITION", "# g4p-open-definition", "descripteur = os.open(chemin, os.O_RDONLY)  # g4p-open-definition", "R-G4P-22", controle_g4p_22)
    tuer(ctx, "G4P-OUVERTURE-ENTETE", "# g4p-open-entete", "descripteur = os.open(chemin, os.O_RDONLY)  # g4p-open-entete", "R-G4P-22", controle_g4p_22)
    tuer(ctx, "G4P-ADHESION-PAR-LAB", "# g4p-adhesion-par-lab", "except ZeroDivisionError:  # g4p-adhesion-par-lab", "R-G4P-16", controle_g4p_16)
    tuer(ctx, "G4P-INDETERMINE-SANS-LAB", "# g4p-indetermine-sans-lab", "if False:  # g4p-indetermine-sans-lab", "R-G4P-16", controle_g4p_16)
    tuer(ctx, "G4P-INDETERMINE-TRACE", "# g4p-indetermine-trace", "if False:  # g4p-indetermine-trace", "R-G4P-16", controle_g4p_16)
    tuer(ctx, "G4P-INDETERMINE-LAB", "# g4p-indetermine-lab", "if False:  # g4p-indetermine-lab", "R-G4P-16", controle_g4p_16)
    tuer(ctx, "G4P-SANS-CHEMIN", "# g4p-sans-chemin", "if isinstance(entree, dict):  # g4p-sans-chemin", "R-G4P-18", controle_g4p_18)
    tuer(ctx, "G4P-EVENEMENTS", "# a3-evenements", "sans_chemin = False  # a3-evenements", "R-G4P-10", controle_g4p_10)
    tuer(ctx, "G4P-ETAT-LECTURE", "# g4p-etat-lecture", "if False:  # g4p-etat-lecture", "R-G4P-13", controle_g4p_13)
    tuer(ctx, "G4P-CODE2", "                sortie_blocage_subagent(raisons)", "sortie_blocage_subagent(raisons); os._exit(2)", "R-G4P-04", controle_g4p_04)
    # Adhésion forcée vraie : la sortie silencieuse d'un lab non adhérent retirée (la commande rejouée n'a pas son pré-filtre, `cmd_np`)
    tuer(ctx, "G4P-ADHESION", "sys.exit(0)  # non-adherent", "pass", "R-G4P-08", controle_g4p_08)


def sec_mutants_gram(ctx):
    tuer(ctx, "G4P-GRAMMAIRE", "# g4p-sortie", "etape = 3  # g4p-sortie", "R-G4P-GRAM-02", controle_gram_02)
    tuer(ctx, "G4P-FERMETURE", "# g4p-fermeture", "return etape == 3  # g4p-fermeture", "R-G4P-GRAM-02", controle_gram_02)


def sec_mutants_base(ctx):
    tuer(ctx, "G4P-VERDICT", "# g4p-verdict", "return []  # g4p-verdict", "R-G4P-01", controle_g4p_01)


SECTIONS = {
    "gram": sec_gram,
    "base": sec_base,
    "stop": sec_stop,
    "canary": sec_canary,
    "mutants_gram": sec_mutants_gram,
    "mutants_base": sec_mutants_base,
    "mutants_stop": sec_mutants_stop,
}


def main():
    scripts_dir, hooks_json, work, settings_lab = sys.argv[2:6]
    ctx = Ctx(scripts_dir, hooks_json or None, work, settings_lab or None)
    if ctx.charger_commande() is None:
        ko("commande enregistrée", "la commande enregistrée est lisible (une seule entrée PreToolUse portant planning-hook.sh)",
           "1 commande", "introuvable dans " + str(hooks_json or settings_lab or "aucune source"))
        sys.exit(1)
    for nom in sys.argv[1].split(","):
        SECTIONS[nom](ctx)
    print("SAUTS n=%d" % ctx.sauts)


main()
PY_AIDES_G4P_EOF

run_sections() { # <sections séparées par des virgules>
  local out rc line
  out="$WORK/sortie-g4p.txt"
  "$PYBIN" "$AIDES" "$1" "$SCRIPTS_DIR" "$HOOKS_JSON" "$WORK" "$SETTINGS_LAB" > "$out" 2>&1
  rc=$?
  while IFS= read -r line; do
    printf '%s\n' "$line"
    case "$line" in
      "  ✓ "*) pass=$((pass+1)) ;;
      "  ✗ "*) fail=$((fail+1)) ;;
    esac
  done < "$out"
  if [ "$rc" -ne 0 ] && ! grep -q '^  ✗ ' "$out"; then
    ko "section $1" "les aides Python se terminent sans erreur" "code 0" "code $rc (voir la sortie ci-dessus)"
  fi
}

# Sous `.claude/scripts/tests/` d'un lab (as-installed), le hook et sa commande enregistrée sont ceux de l'installation : la suite ne rejoue que ce qu'elle peut lire.
[ -f "$HOOK" ] || ko "planning-hook.sh présent" "le script du hook central existe à côté des suites" "$HOOK" "absent"
if [ -z "$HOOKS_JSON" ] && [ -z "$SETTINGS_LAB" ]; then
  echo "NOTE : ni hooks.json ni settings.json à côté des scripts (suite lancée hors dépôt) : la commande enregistrée n'est pas lisible, rien n'est rejoué."
else
  run_sections "${VF_G4P_SECTIONS:-gram,base,stop,canary,mutants_gram,mutants_base,mutants_stop}"
fi

T_FIN="$(date +%s)"
echo "DUREE s=$((T_FIN - T_DEBUT))"
echo "== Résultat : $pass OK · $fail KO =="
[ "$fail" -eq 0 ]
