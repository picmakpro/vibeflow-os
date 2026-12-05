#!/usr/bin/env bash
# test-d1-surveillance.sh — D1, « toute écriture sur un fichier surveillé est expliquée ou tracée » (Phase 46, 46-07 ; CLOT-07, CLOT-09, CLOT-11 ;
# P46-D-07, P46-D-07a, P46-D-10, P46-D-11, P46-D-16). Le hook est rejoué PAR LA COMMANDE ENREGISTRÉE (lue dans hooks.json, sous /bin/sh -c), jamais par
# un appel direct au script (P45-D-20) ; les cas de D1 tournent sur des COPIES du hook à l'armement FORCÉ (`copie_forcee`), jamais sur l'état livré, qui
# change à chaque armement : `observe` pour tout (les écritures par outil passent, G6 ne refuse rien), ou `g6` (G6 et G5 armés, G3, G4 et G4′ restent à
# observe : un SUMMARY.md sans VERDICT.md n'est pas refusé, discipline du correctif 5c46c503). D1 n'a pas de constante d'armement.
#
# Familles :
#   R-D1-01  SessionStart d'un lab adhérent (deux unités ouvertes, une close) : `watchPaths` en chemins absolus, fichier par fichier — les cinq fichiers racine
#            et les quatre fichiers de chaque unité ouverte (SUMMARY.md encore absent compris), aucun dossier, aucun fichier de l'unité close, jamais le journal ;
#            (N-1, audit-46-b) un dossier ou un lien posé à la place d'un fichier surveillé n'entre jamais dans la liste
#   R-D1-02  lab de 40 unités ouvertes : exactement 128 chemins et une ligne `genre=borne` au journal (sha256 = empreinte de la liste), signal de borne dans additionalContext
#   R-D1-03  lab dev et ce dépôt : SessionStart, CwdChanged, FileChanged -> stdout d'octet vide, code 0, aucun fichier créé (empreinte de l'arbre identique)
#   R-D1-04  références posées au SessionStart, STATE.md réécrit hors moteur, FileChanged -> une ligne `contournement` (source=seance) puis une `reference` ;
#            un FileChanged sans changement de contenu et une première observation : aucun contournement
#   R-D1-05  copie G6 : Write et Edit de `surveillance.log` -> deny de G6 ; le recalcul ne range pas le journal ni l'état de G4′ (`g4p-etat.log`, 46.1-16) « Hors modèle »
#            (jumeaux négatifs : un nom voisin y figure) ; FileChanged sur un fichier non surveillé (config.json hors du dossier de planning, un livrable, le journal) -> aucune ligne
#   R-D1-06  recalc-planning.sh (écriture) : une ligne `moteur` (par=recalc-planning.sh, sha256 du fichier écrit) pour STATE.md et INDEX.md, FileChanged expliqué ;
#            `--read-only` : aucune ligne ; jumeau : STATE.md réécrit à la main ensuite -> contournement
#   R-D1-07  poser-verdict.sh, deroger-gate.sh et la consommation d'une dérogation par le hook : une ligne `moteur` chacun, FileChanged expliqué
#   R-D1-08  Write laissé passer (copie observe) : une ligne `intention`, FileChanged expliqué ; un second changement sans nouvelle intention : contournement ;
#            un Write refusé (copie G6), un Write hors liste : aucune intention
#   R-D1-09  `inscrire_surveillance` et `_jeton_journal` ast-identiques dans les quatre scripts ; un chemin à saut de ligne reste UNE ligne encodée
#   R-D1-16  (A9, fix-46-a) 41 phases ouvertes : les unités les PLUS RÉCENTES d'abord (`cle_recence`), 41-active surveillée, signal de borne sans chemin absolu, une seule fois par liste
#            tronquée (S2 : rien de plus ; S3 : liste changée, seconde ligne borne et signal de nouveau) ; ordre `100-a`, `99-z`, `010-b`, `02-a`, `01-a`
#   R-D1-17  (A9, fix-46-a) plafond d'octets hachés à la réconciliation (copie à BORNE_OCTETS_RECONCILIATION = 4096) : fichier écarté sans ligne, une ligne borne, signal qui le nomme, sans répétition ;
#            fichier au-delà de BORNE_OCTETS_LIVRABLES : même signal
#   R-D1-15  (A1, fix-46-a) unité `01-été` : références de chemin NFC ; Write par le chemin NFD du CLOTURE.md -> UNE ligne `intention` de chemin NFC ; FileChanged sur le
#            chemin NFC : aucun contournement ; FileChanged d'un chemin NFD exercé là où la forme NFD désigne le fichier (MUT-D1-NFC)
#   R-D1-18  (A1, fix-46-a tour 3) unité `01-été` créée sous son nom NFD sur le disque : poser-verdict.sh du dossier jugé, sur le chemin du disque, inscrit UNE ligne `moteur`
#            de clé NFC (sha256 du VERDICT.md du disque) et le FileChanged qui suit n'est pas un contournement (MUT-D1-MOTEUR-NFD)
#   R-D1-10  SessionStart (références posées), CLOTURE.md créé hors séance, SessionStart -> un contournement (source=reconciliation) et le signal D1 avec le chemin,
#            une ligne `signal` posée ; un troisième SessionStart sans changement : aucun signal
#   R-D1-11  une écriture du moteur entre deux séances : aucun contournement à la réconciliation
#   R-D1-12  CwdChanged : `watchPaths` au premier niveau ET sous `hookSpecificOutput` ; FileChanged : jamais de `watchPaths`
#   R-D1-13  erreur injectée dans chaque mode de D1 : stdout vide, code 0, aucun refus ; aucune sortie de D1 ne contient `deny` ni `block`
#   R-D1-14  journal de plus de 5 Mio dont la dernière référence est hors de la fenêtre des 4 Mio de fin : pour STATE.md, fichier RACINE (hors de la règle A5), première observation, aveugle,
#            aucun contournement (jumeau : dans la fenêtre, contournement) ; pour le PLAN.md d'une unité ouverte (fix-5b H4, revue-5b n°2 ; faux signal MESURÉ, nommé en (ba) et (bk)) la
#            même référence hors fenêtre lève `contournement` puis `reference` et le signal D1, alors que le fichier n'a pas changé (jumeau : dans la fenêtre, aucune ligne) ;
#            un SessionStart sur 128 chemins lit chaque fichier une fois (mesure structurelle)
#   R-D1-19  (A6, P46 lot B, b3) journal réduit au silence par Bash (lien vers /dev/null, chmod 000, `chflags uchg`, absent alors que l'état précédent existe : reprise ou cache du
#            recalcul) : signal D1 au SessionStart, rien d'écrit ; jumeaux : première séance sans journal, journal sain, séance suivante (pas de répétition)
#   R-D1-20  (Q-B, fix-46-c ; 46.1-16) `.planning/.gitignore` (deux lignes : `surveillance.log`, `g4p-etat.log`) posé au SessionStart d'un lab adhérent : idempotent (chaque ligne),
#            existant préservé (les lignes manquantes ajoutées en dernier), hors adhésion rien, lien et dossier jamais suivis, aucun temporaire
#   R-D1-21  (N-5, 46.1-02, P461-D-05) un SUMMARY.md posé hors séance dans une unité qui sort de la liste surveillée (SUMMARY.md présent) est tracé `contournement`
#            (source=reconciliation) et signalé au SessionStart, la liste `watchPaths` rendue restant celle de R-D1-01 ; jumeaux : ligne `moteur` de même sha -> rien ; plafond
#            d'octets abaissé -> chemin écarté, ligne `borne`, aucun contournement ; unité au nom de disque NFD -> clé NFC
#   R-D1-22  (A5, 46.1-02, P461-D-05) journal existant : la première observation d'un fichier d'unité présent qu'aucune ligne `moteur` (même sha) ni `intention` n'explique est tracée
#            `contournement` PUIS `reference` de même sha, et signalée au SessionStart ; jumeaux : lab sans journal, sha `absent`, fichier racine, Write, ligne `moteur` -> `reference` seule ;
#            FileChanged : même règle, même ordre
#   R-D1-23  (A5, 46.1-02, P461-D-05a) faux signaux MESURÉS sur des labs sains synthétiques : `MESURE-FAUX-SIGNAUX-A5 mkdir-copie=<n> git=<n> outil=<n> moteur=<n>` ; outil=0 et moteur=0 exigés,
#            mkdir-copie et git égaux au nombre de fichiers d'unité présents qu'ils posent (au moins un chacun)
#            (fix-5b H5) imprime aussi, pour information et sans assertion, `MESURE-FAUX-SIGNAUX-A5-JOURNAL-MOTEUR premiere-seance=<n>` : première séance d'un lab aux unités déjà posées dont
#            le journal ne porte que les lignes `moteur` du recalcul
#   R-D1-24  (H1, fix-5b, audit-5b F-1, P461-D-05) une clé du journal de D1 hors de la forme d'un chemin d'unité (130 000 composants, `..`, `.`, composant vide, 7 composants, nom d'unité hors
#            NOM_UNITE, composant de 5 000 caractères) est écartée AVANT toute E/S (espion d'os.listdir, scandir, lstat, stat, open ; clé témoin conforme : des E/S vues) ; SessionStart sur un
#            journal portant la ligne de 130 000 composants et la ligne `..` : code 0, stderr vide, `watchPaths` (avant : échéance du cœur, code 73, stdout vide)
#   R-D1-25  (H3, fix-5b, revue-5b n°1, P461-D-05) N-5 ne hache jamais un fichier dont la forme résolue diffère de la clé : dossier d'unité référencée remplacé par un lien vers un dossier hors du lab
#            qui porte un SUMMARY.md d'un autre contenu -> aucune ligne du journal de plus pour la clé, aucun signal, le fichier extérieur n'est jamais ouvert
#   (A5) R-D1-16 (S3) compte désormais aussi la première observation du PLAN.md de la phase neuve (attendu changé par A5)
#   Le cas de canary R-CANG-D1 vit dans la section `cang` de test-planning-gates.sh.
# Mutants (chacun tué par un contrôle, trace assertion · attendu (original) · obtenu (mutant)) :
#   MUT-D1-ADHESION (adhésion ignorée, commande sans pré-filtre -> R-D1-03), MUT-D1-DOSSIER (le dossier de l'unité dans la liste -> R-D1-01), MUT-D1-GITIGNORE-APPEL / -IDEMPOTENT / -ATOMIQUE (Q-B -> R-D1-20), MUT-D1-GITIGNORE-MODELE (`.gitignore` retiré des noms du modèle du recalcul -> R-D1-05), MUT-D1-GITIGNORE-ETAT (la seconde ligne, `g4p-etat.log`, non posée -> R-D1-20), MUT-RECALC-ETAT-G4P (`g4p-etat.log` retiré des noms du modèle du recalcul -> R-D1-05), MUT-D1-JAMAIS-UN-DOSSIER (filtre « absent ou fichier régulier » retiré -> R-D1-01, N-1),
#   MUT-D1-BORNE (borne retirée -> R-D1-02), MUT-D1-TRACE (aucune ligne de contournement -> R-D1-04), MUT-D1-MOTEUR (ligne moteur du recalcul retirée ->
#   R-D1-06), MUT-D1-INTENTION (ligne d'intention retirée -> R-D1-08), MUT-D1-INTENTION-REUTILISEE (une intention explique plusieurs changements ->
#   R-D1-08), MUT-D1-AST (une copie divergente -> R-D1-09), MUT-D1-RECONCILIATION (réconciliation retirée -> R-D1-10), MUT-D1-SIGNAL-REPETE (ligne `signal`
#   non posée -> R-D1-10), MUT-D1-REFUS (une erreur de D1 transformée en deny -> R-D1-13), MUT-D1-WATCH-FILECHANGED (FileChanged renvoie la liste -> R-D1-12),
#   MUT-D1-FENETRE (fenêtre de lecture retirée -> R-D1-14), MUT-D1-ORDRE (parcours des phases par ordre croissant -> R-D1-16), MUT-D1-ANNONCE-BORNE
#   (signal de borne retiré -> R-D1-16), MUT-D1-IDENTITE-BORNE (une ligne borne à chaque SessionStart -> R-D1-16), MUT-D1-OCTETS (plafond d'octets retiré -> R-D1-17), MUT-D1-NFC (-> R-D1-15),
#   MUT-D1-MOTEUR-NFD (ligne moteur d'un verdict hachée sous la forme NFC -> R-D1-18 ; opposable sur un système SENSIBLE à la normalisation seulement : sur APFS ou HFS+
#   la forme NFC désigne le même dossier, la suite rend `non applicable ici`), MUT-D1-JOURNAL-SIGNAL / -ETAT / -IRREGULIER / -DROITS / -ABSENT / -PREMIERE-SEANCE / -OUVERTURE
#   (chaque contrôle d'`anomalie_journal` retiré seul, ou forcé -> R-D1-19 ; -OUVERTURE non applicable sans `chflags`).
#   (46.1-02) MUT-D1-N5 (l'ajout des chemins déjà référencés retiré -> R-D1-21), MUT-D1-N5-PLAFOND (la garde d'octets de la liste retirée, éprouvée par le jumeau de plafond de R-D1-21).
#   (fix-5b H3) MUT-D1-N5-FORME (la garde « forme résolue égale à la clé » retirée -> R-D1-25).
#   (fix-5b H1) MUT-D1-N5-FORME-CLE (le test de forme de la clé du journal retiré avant `chemin_du_disque` -> R-D1-24).
#   (46.1-02) MUT-D1-A5 (la ligne de première observation ne rend plus que `reference` -> R-D1-22), MUT-D1-A5-RACINE (restriction aux fichiers d'unité retirée -> R-D1-22, jumeau STATE.md),
#   MUT-D1-A5-RELU (drapeau « journal existant » recalculé après la première inscription -> R-D1-22, jumeau lab sans journal), MUT-D1-A5-ABSENT (sha `absent` plus exempté -> R-D1-22).
# Variables : VF_D1_SECTIONS=<liste> pour ne rejouer qu'une partie (sections : base, mutants_base, moteur, mutants_moteur, reconciliation, mutants_reconciliation).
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
    else echo "[test-d1-surveillance] python3 requis" >&2; exit 1; fi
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
trap 'rm -rf "$WORK"' EXIT
T_DEBUT="$(date +%s)"

AIDES="$WORK/aides.py"
cat > "$AIDES" <<'PY_AIDES_D1_EOF'
import ast
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import unicodedata
import urllib.parse

TOKEN = "{{VF_SCRIPTS}}"
LIGNE_RE = re.compile(r"^(\S+)  genre=(\S+)  chemin=(\S+)  sha256=(\S+)  par=(\S+)  source=(\S+)$")
RACINE = ("STATE.md", "INDEX.md", "cloture.log", "derogations-gates.log", "config.json")
UNITE = ("PLAN.md", "CLOTURE.md", "VERDICT.md", "SUMMARY.md")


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


def court(octets, n=240):
    texte = octets.decode("utf-8", "replace") if isinstance(octets, bytes) else str(octets)
    texte = texte.replace("\n", "\\n")
    return texte if len(texte) <= n else texte[:n] + "…(+" + str(len(texte) - n) + ")"


def sha(octets):
    return hashlib.sha256(octets).hexdigest()


def jumeau_nfd(texte):
    """Forme NFD, composant par composant (séparateur `/`) : égale au texte s'il ne porte aucun caractère composable."""
    return "/".join(unicodedata.normalize("NFD", c) for c in texte.split("/"))


# --- Payloads du harnais (46-RECHERCHE-HOOKS §2 et §3) ----------------------------------------------------------------------
def _j(obj):
    return json.dumps(obj, separators=(",", ":"), ensure_ascii=False).encode("utf-8")


def payload_session(cwd, source="startup"):
    return _j({"session_id": "sess-test", "transcript_path": "transcript.jsonl", "cwd": cwd, "hook_event_name": "SessionStart", "source": source,
               "model": "modele-test"})


def payload_cwd(cwd):
    return _j({"session_id": "sess-test", "transcript_path": "transcript.jsonl", "cwd": cwd, "hook_event_name": "CwdChanged", "old_cwd": cwd, "new_cwd": cwd})


def payload_fichier(cwd, fichier, evenement="change"):
    """FileChanged : `file_path` et `event` au PREMIER niveau, jamais dans `tool_input`."""
    return _j({"session_id": "sess-test", "transcript_path": "transcript.jsonl", "cwd": cwd, "hook_event_name": "FileChanged", "file_path": fichier,
               "event": evenement})


def payload_ecriture(cwd, chemin, outil="Write"):
    entree = {"file_path": chemin, "content": "x"} if outil == "Write" else {"file_path": chemin, "old_string": "a", "new_string": "b"}
    return _j({"session_id": "sess-test", "transcript_path": "transcript.jsonl", "cwd": cwd, "prompt_id": "prompt-test", "permission_mode": "default",
               "hook_event_name": "PreToolUse", "tool_name": outil, "tool_input": entree, "tool_use_id": "toolu_test"})


def lire_objet(out):
    """L'objet JSON de stdout, ou None si stdout est vide ; une chaîne d'erreur si ce n'est pas UN objet."""
    if out == b"":
        return None
    try:
        doc = json.loads(out.decode("utf-8"))
    except ValueError:
        return "document non JSON"
    return doc if isinstance(doc, dict) else "document non objet"


def verdict_de(rc, out):
    """`silence`, `deny`, `sortie` (UN objet hookSpecificOutput sans décision) ou `autre:...`."""
    if rc != 0:
        return "autre:rc=%d" % rc
    doc = lire_objet(out)
    if doc is None:
        return "silence"
    if isinstance(doc, str):
        return "autre:" + doc
    corps = doc.get("hookSpecificOutput")
    if isinstance(corps, dict) and corps.get("permissionDecision") == "deny":
        return "deny"
    if "decision" in doc or (isinstance(corps, dict) and ("permissionDecision" in corps or "decision" in corps)):
        return "autre:décision"
    return "sortie"


def raison_de(out):
    return json.loads(out.decode("utf-8"))["hookSpecificOutput"]["permissionDecisionReason"]


# --- Corps Python du hook, copies et mutants ---------------------------------------------------------------------------------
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


def armer_g6(texte):
    """G6 et G5 armés (l'étape 1), tout le reste à observe : la table reste cohérente (armement_valide) et G3, G4, G4′ ne refusent pas."""
    texte = observe_partout(texte)
    return re.sub(r'^(ARMEMENT_(?:G6|G5) = )"observe"', r'\1"armed"', texte, flags=re.M)


class Ctx:
    def __init__(self, scripts_dir, hooks_json, work, settings_lab):
        self.scripts_dir = scripts_dir
        self.hooks_json = hooks_json
        self.settings_lab = settings_lab
        self.work = os.path.realpath(work)
        self.hook = os.path.join(scripts_dir, "planning-hook.sh")
        self.home = os.path.join(self.work, "home")
        os.makedirs(self.home, exist_ok=True)
        self.cache = os.path.join(self.work, "cache-suite")
        os.makedirs(self.cache, exist_ok=True)
        self.gsd = os.path.join(self.work, "gsd-home")
        os.makedirs(self.gsd, exist_ok=True)
        self._copies = {}
        self._n = 0
        self.originaux = {}
        self.cmd = None
        self.cmd_np = None

    def unique(self, prefixe):
        self._n += 1
        return os.path.join(self.work, prefixe + "-" + str(self._n))

    def charger_commande(self):
        source = self.hooks_json or self.settings_lab
        if not source:
            return None
        d = json.load(open(source, encoding="utf-8"))
        evenements = d.get("hooks", {})
        cands = []
        for evt in ("PreToolUse", "SubagentStop", "CwdChanged", "FileChanged", "SessionStart"):
            for g in evenements.get(evt, []):
                for h in g.get("hooks", []):
                    if "planning-hook.sh" in h.get("command", ""):
                        cands.append((evt, h["command"]))
        if len(cands) != 5 or len({c for _e, c in cands}) != 1:
            return None
        self.cmd = cands[0][1]
        # Pré-filtre hors adhésion : les cas de D1 mesurent le CŒUR, rejoués par la couche shell d'avant le pré-filtre (le bloc retiré, octet pour
        # octet) ; la commande COMPLÈTE est rejouée par R-D1-03 (lab dev et ce dépôt).
        appel, debut = "vf_pre && exit 0\n", "_pn='\n'\nvf_pp()"
        if self.cmd.count(appel) != 1 or self.cmd.count(debut) != 1 or self.cmd.index(debut) > self.cmd.index(appel) or TOKEN not in self.cmd:
            return None
        self.cmd_np = self.cmd[:self.cmd.index(debut)] + self.cmd[self.cmd.index(appel) + len(appel):]
        return self.cmd

    def env(self, extra=None):
        env = {"PATH": os.environ.get("PATH", "/usr/bin:/bin"), "HOME": self.home, "XDG_CACHE_HOME": self.cache}
        if os.environ.get("TMPDIR"):
            env["TMPDIR"] = os.environ["TMPDIR"]
        if extra:
            env.update(extra)
        return env

    def lancer(self, entree, cwd=None, dossier=None, extra_env=None, np=True):
        """Rejoue la commande enregistrée TELLE QUELLE sous /bin/sh -c, avec le script du dossier donné (défaut : le script réel) ; `np` : sans son
        pré-filtre."""
        d = dossier or self.scripts_dir
        texte = (self.cmd_np if np else self.cmd).replace(TOKEN, "'" + d + "'")
        p = subprocess.run(["/bin/sh", "-c", texte], input=entree, stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=self.env(extra_env), cwd=cwd,
                           timeout=120)
        return p.returncode, p.stdout, p.stderr

    def copie_forcee(self, dossier_scripts, valeur):
        """Copie du script du dossier donné à l'armement `valeur` : `observe` (tout à observe) ou `g6` (G6 et G5 armés)."""
        cle = (dossier_scripts, valeur)
        if cle not in self._copies:
            texte = open(os.path.join(dossier_scripts, "planning-hook.sh"), encoding="utf-8").read()
            texte = armer_g6(texte) if valeur == "g6" else observe_partout(texte)
            if len(re.findall(REGEX_ARMEMENT, texte, flags=re.M)) != 8:
                raise RuntimeError("huit constantes ARMEMENT_* attendues")
            d = self.unique("force-" + valeur)
            os.makedirs(d, exist_ok=True)
            with open(os.path.join(d, "planning-hook.sh"), "w", encoding="utf-8") as fh:
                fh.write(texte)
            os.chmod(os.path.join(d, "planning-hook.sh"), 0o755)
            self._copies[cle] = d
        return self._copies[cle]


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


# --- Labs, journal, arbres -------------------------------------------------------------------------------------------------------
def ecrire(chemin, contenu):
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    with open(chemin, "w", encoding="utf-8") as fh:
        fh.write(contenu)


def fabriquer_lab(ctx, nom, ouvertes=("01-ouverte-a", "02-ouverte-b"), closes=("03-close",), adherent=True, racine_complete=True):
    """Lab jetable (chemin physique) : `.planning/config.json` (adhérent cycles-v1, sinon dev), les cinq fichiers racine surveillés, et sous
    `cycles/01-c/phases/` les phases `ouvertes` (PLAN.md seul) et `closes` (PLAN.md, CLOTURE.md, VERDICT.md, SUMMARY.md)."""
    lab = os.path.realpath(ctx.unique("lab-" + nom))
    os.makedirs(lab, exist_ok=True)
    plan = os.path.join(lab, ".planning")
    ecrire(os.path.join(plan, "config.json"), '{"planning_version": "%s"}' % ("cycles-v1" if adherent else "2.0"))
    if racine_complete:
        for fichier in ("STATE.md", "INDEX.md", "cloture.log", "derogations-gates.log"):
            ecrire(os.path.join(plan, fichier), "contenu initial de " + fichier + "\n")
    for phase in ouvertes:
        ecrire(os.path.join(plan, "cycles", "01-c", "phases", phase, "PLAN.md"), "---\necrit: []\n---\nplan de " + phase + "\n")
    for phase in closes:
        for fichier in UNITE:
            ecrire(os.path.join(plan, "cycles", "01-c", "phases", phase, fichier), "contenu de " + fichier + "\n")
    return lab


def chemin_journal(lab):
    return os.path.join(lab, ".planning", "surveillance.log")


def lignes_journal(lab):
    chemin = chemin_journal(lab)
    if not os.path.exists(chemin):
        return []
    return [l for l in open(chemin, encoding="utf-8").read().split("\n") if l]


def entrees_journal(lab):
    """Lignes du journal, décodées : dict(genre, chemin, sha, par, source) ; une ligne mal formée lève une erreur nommée."""
    res = []
    for ligne in lignes_journal(lab):
        m = LIGNE_RE.match(ligne)
        if not m:
            raise ValueError("ligne du journal de D1 mal formée : " + repr(ligne))
        res.append({"genre": m.group(2), "chemin": urllib.parse.unquote(m.group(3)), "sha": m.group(4), "par": m.group(5), "source": m.group(6)})
    return res


def empreinte_arbre(dossier):
    """Empreinte de l'arbre (chemins, types, tailles, dates de modification) : deux relevés égaux = aucun fichier créé, modifié ni retiré."""
    morceaux = []
    for racine, dossiers, fichiers in os.walk(dossier, followlinks=False):
        dossiers.sort()
        for nom in sorted(dossiers + fichiers):
            chemin = os.path.join(racine, nom)
            try:
                etat = os.lstat(chemin)
            except OSError:
                continue
            morceaux.append("%s|%o|%d|%d" % (os.path.relpath(chemin, dossier), etat.st_mode, etat.st_size, etat.st_mtime_ns))
    return sha("\n".join(morceaux).encode("utf-8"))


def attendus_surveilles(lab, unites_ouvertes):
    """Les chemins absolus attendus de la liste surveillée : les cinq fichiers racine, puis les quatre fichiers de chaque unité ouverte."""
    res = [os.path.join(lab, ".planning", nom) for nom in RACINE]
    for phase in unites_ouvertes:
        res += [os.path.join(lab, ".planning", "cycles", "01-c", "phases", phase, nom) for nom in UNITE]
    return res


DEUX_LIGNES = b"surveillance.log\ng4p-etat.log\n"   # le `.planning/.gitignore` posé par le hook (46.1-16, P461-D-04a)


def controle_d1_20(ctx, script):
    """(Q-B, fix-46-c ; 46.1-16, P461-D-04a) `.planning/.gitignore` posé au SessionStart d'un lab ADHÉRENT : DEUX lignes, `surveillance.log` puis `g4p-etat.log` (l'état du
    compteur de G4′), avant toute ligne du journal ; un second SessionStart ne le touche pas (même octets, même inode) ; un `.gitignore` existant auquel il manque une
    ligne ou les deux reçoit les manquantes en dernier, ses lignes restent (avec ou sans saut de ligne final), chacune idempotente (aucun doublon au second SessionStart) ;
    un `.gitignore` qui porte déjà les deux lignes (forme `/nom` comprise) est laissé tel quel (octets identiques) ; un lab non adhérent n'en reçoit pas ; un `.gitignore`
    en lien ou en dossier n'est jamais suivi ni modifié ; aucun fichier temporaire ne reste."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    fautes = []

    def session(lab):
        return ctx.lancer(payload_session(lab), cwd=lab, dossier=d)

    def gi(lab):
        return os.path.join(lab, ".planning", ".gitignore")

    def lu(chemin):
        with open(chemin, "rb") as fh:
            return fh.read()

    def restes(lab):
        return [n for n in os.listdir(os.path.join(lab, ".planning")) if n.startswith(".gitignore.")]

    lab = fabriquer_lab(ctx, "d1-20-neuf")
    rc, out, err = session(lab)
    if rc != 0 or err or not os.path.isfile(gi(lab)) or lu(gi(lab)) != DEUX_LIGNES:
        fautes.append("lab adhérent sans .gitignore : deux lignes `surveillance.log` et `g4p-etat.log` attendues — obtenu rc=%d %r (%d ligne(s))"
                      % (rc, lu(gi(lab))[:80] if os.path.isfile(gi(lab)) else None, len(lu(gi(lab)).splitlines()) if os.path.isfile(gi(lab)) else 0))
    ino = os.stat(gi(lab)).st_ino if os.path.isfile(gi(lab)) else None
    session(lab)
    if not os.path.isfile(gi(lab)) or lu(gi(lab)) != DEUX_LIGNES or os.stat(gi(lab)).st_ino != ino:
        fautes.append("second SessionStart : le .gitignore doit rester le même fichier, deux lignes, aucun doublon")
    if restes(lab):
        fautes.append("fichier temporaire laissé : %s" % restes(lab))
    # existant sans aucune des deux lignes, sans saut de ligne final : les deux reçues en dernier, aucun doublon au second SessionStart
    lab = fabriquer_lab(ctx, "d1-20-existant")
    ecrire(gi(lab), "node_modules\n*.tmp")
    session(lab)
    if lu(gi(lab)) != b"node_modules\n*.tmp\nsurveillance.log\ng4p-etat.log\n":
        fautes.append(".gitignore existant : lignes conservées et `surveillance.log`, `g4p-etat.log` ajoutées en dernier attendues — obtenu %r" % lu(gi(lab))[:120])
    session(lab)
    if lu(gi(lab)) != b"node_modules\n*.tmp\nsurveillance.log\ng4p-etat.log\n":
        fautes.append(".gitignore existant, second SessionStart : aucun doublon attendu — obtenu %r" % lu(gi(lab))[:120])
    # une seule des deux lignes déjà présente (forme `/nom` comprise) : seule la manquante est ajoutée, en dernier
    for nom, contenu, attendu in (("seule-surveillance", "a\nsurveillance.log\nb\n", "a\nsurveillance.log\nb\ng4p-etat.log\n"),
                                  ("seule-surveillance-racine", "/surveillance.log", "/surveillance.log\ng4p-etat.log\n"),
                                  ("seul-etat", "g4p-etat.log\n", "g4p-etat.log\nsurveillance.log\n"),
                                  ("seul-etat-racine", "x\n/g4p-etat.log", "x\n/g4p-etat.log\nsurveillance.log\n")):
        lab = fabriquer_lab(ctx, "d1-20-" + nom)
        ecrire(gi(lab), contenu)
        session(lab)
        session(lab)
        if lu(gi(lab)) != attendu.encode("utf-8"):
            fautes.append(".gitignore à une seule des deux lignes (%s) : la manquante ajoutée une fois, en dernier — obtenu %r" % (nom, lu(gi(lab))[:80]))
    # déjà présentes toutes les deux (forme `/nom` comprise) : octets inchangés
    for nom, contenu in (("presentes", "a\nsurveillance.log\nb\ng4p-etat.log\n"), ("presentes-racine", "/surveillance.log\n/g4p-etat.log")):
        lab = fabriquer_lab(ctx, "d1-20-" + nom)
        ecrire(gi(lab), contenu)
        session(lab)
        if lu(gi(lab)) != contenu.encode("utf-8"):
            fautes.append(".gitignore qui porte déjà les deux lignes (%s) : laissé tel quel attendu — obtenu %r" % (nom, lu(gi(lab))[:80]))
    # lab non adhérent : aucun fichier
    lab = fabriquer_lab(ctx, "d1-20-dev", adherent=False)
    session(lab)
    if os.path.lexists(gi(lab)):
        fautes.append("lab non adhérent : aucun .gitignore attendu")
    # lien et dossier : jamais suivis
    lab = fabriquer_lab(ctx, "d1-20-lien")
    cible = os.path.join(os.path.dirname(lab), "d1-20-lien-hors.txt")
    ecrire(cible, "hors du lab\n")
    os.symlink(cible, gi(lab))
    session(lab)
    if lu(cible) != b"hors du lab\n" or not os.path.islink(gi(lab)):
        fautes.append(".gitignore en lien : jamais suivi, cible et lien inchangés attendus")
    lab = fabriquer_lab(ctx, "d1-20-dossier")
    os.makedirs(gi(lab))
    session(lab)
    if not os.path.isdir(gi(lab)) or os.listdir(gi(lab)):
        fautes.append(".gitignore en dossier : inchangé attendu")
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          ".planning/.gitignore : posé une fois (deux lignes, `surveillance.log` et `g4p-etat.log`), idempotent, existant préservé (lignes manquantes ajoutées en dernier, "
                          "une seule si l'autre est déjà là), déjà présentes laissées telles quelles, hors adhésion rien, lien et dossier jamais suivis, aucun temporaire")


def temoin(ctx, dossier):
    """Témoin : Write d'une cible neutre d'un lab adhérent -> silence (aucun mutant de D1 ne l'affecte)."""
    lab = fabriquer_lab(ctx, "temoin")
    d = ctx.copie_forcee(dossier, "observe")
    rc, out, err = ctx.lancer(payload_ecriture(lab, os.path.join(lab, ".planning", "notes.md")), cwd=lab, dossier=d)
    return verdict_de(rc, out) == "silence" and not err, verdict_de(rc, out)


def watch_paths(out):
    """(chemins de `hookSpecificOutput.watchPaths`, objet) d'un SessionStart ; ([], message) si la sortie n'est pas conforme."""
    doc = lire_objet(out)
    if doc is None or isinstance(doc, str):
        return None, "stdout %s" % ("vide" if doc is None else doc)
    corps = doc.get("hookSpecificOutput")
    if not isinstance(corps, dict) or corps.get("hookEventName") != "SessionStart" or not isinstance(corps.get("watchPaths"), list):
        return None, "objet sans hookSpecificOutput SessionStart + watchPaths : " + court(out)
    return corps["watchPaths"], doc


# =================================================================================================
# R-D1-01 à R-D1-05
# =================================================================================================
def _dossier(ctx, script):
    return script if script else ctx.scripts_dir


def controle_d1_01(ctx, script):
    """SessionStart d'un lab adhérent à deux unités ouvertes et une close : `watchPaths` = EXACTEMENT les cinq fichiers racine et les quatre fichiers
    de chaque unité ouverte (SUMMARY.md absent compris), chemins absolus, fichier par fichier (aucun dossier), aucun fichier de l'unité close, jamais
    le journal de D1 (même s'il existe) ni le cache du recalcul ; stderr vide, code 0, UN objet SessionStart."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    ouvertes = ("01-ouverte-a", "02-ouverte-b")
    lab = fabriquer_lab(ctx, "d1-01", ouvertes=ouvertes, closes=("03-close",))
    ecrire(chemin_journal(lab), "")
    ecrire(os.path.join(lab, ".planning", ".recalc-cache.json"), "{}")
    rc, out, err = ctx.lancer(payload_session(lab), cwd=lab, dossier=d)
    if rc != 0 or err:
        return False, "code 0 et stderr vide attendus — obtenu rc=%d stderr=%s" % (rc, court(err))
    chemins, doc = watch_paths(out)
    if chemins is None:
        return False, doc
    fautes = []
    attendus = attendus_surveilles(lab, ouvertes)
    if sorted(chemins) != sorted(attendus):
        fautes.append("liste différente de celle attendue : en trop %s, manquants %s" % (sorted(set(chemins) - set(attendus))[:3], sorted(set(attendus) - set(chemins))[:3]))
    for c in chemins:
        if not isinstance(c, str) or not c.startswith("/"):
            fautes.append("chemin non absolu : %r" % (c,))
        elif os.path.isdir(c):
            fautes.append("un DOSSIER est dans la liste (#91634) : " + c)
    if any("03-close" in str(c) for c in chemins):
        fautes.append("un fichier de l'unité close est surveillé")
    if any(str(c).endswith("surveillance.log") or str(c).endswith(".recalc-cache.json") for c in chemins):
        fautes.append("le journal de D1 ou le cache du recalcul est surveillé")
    if "additionalContext" in doc["hookSpecificOutput"]:
        fautes.append("additionalContext présent sans contournement à signaler")
    # (audit-46-b N-1, T-46-074) un chemin surveillé n'est gardé que s'il est ABSENT ou FICHIER RÉGULIER : un dossier ou un lien (même vers un dossier) posé à la
    # place d'un fichier surveillé n'entre jamais dans `watchPaths` ; le jumeau (fichier régulier, absent) y reste
    hostile = fabriquer_lab(ctx, "d1-01-hostile", ouvertes=("01-ouverte-a",), closes=())
    plan = os.path.join(hostile, ".planning")
    cible = os.path.join(os.path.dirname(hostile), "d1-01-hostile-hors")
    os.makedirs(cible, exist_ok=True)
    os.remove(os.path.join(plan, "STATE.md"))
    os.makedirs(os.path.join(plan, "STATE.md"))  # un DOSSIER à la place d'un fichier racine
    os.remove(os.path.join(plan, "INDEX.md"))
    os.symlink(cible, os.path.join(plan, "INDEX.md"))  # un LIEN vers un dossier
    unite = os.path.join(plan, "cycles", "01-c", "phases", "01-ouverte-a")
    os.remove(os.path.join(unite, "PLAN.md"))
    os.symlink(cible, os.path.join(unite, "PLAN.md"))  # un LIEN à la place du PLAN.md de l'unité
    os.makedirs(os.path.join(unite, "CLOTURE.md"))  # un dossier à la place d'un fichier d'unité
    rc2, out2, err2 = ctx.lancer(payload_session(hostile), cwd=hostile, dossier=d)
    chemins2, doc2 = watch_paths(out2)
    if rc2 != 0 or chemins2 is None:
        fautes.append("lab hostile : code 0 et UN objet SessionStart attendus — obtenu rc=%d %s" % (rc2, court(err2) if chemins2 is not None else doc2))
    else:
        interdits = [os.path.relpath(c, hostile) for c in chemins2 if os.path.islink(c) or (os.path.lexists(c) and not os.path.isfile(c))]
        if interdits:
            fautes.append("un dossier ou un lien est dans la liste (T-46-074) : %s" % interdits[:3])
        attendus2 = [c for c in attendus_surveilles(hostile, ("01-ouverte-a",)) if not any(c.endswith(s) for s in (
            "/STATE.md", "/INDEX.md", "/01-ouverte-a/PLAN.md", "/01-ouverte-a/CLOTURE.md"))]
        if sorted(chemins2) != sorted(attendus2):
            fautes.append("lab hostile : liste différente — en trop %s, manquants %s" % (sorted(set(chemins2) - set(attendus2))[:3], sorted(set(attendus2) - set(chemins2))[:3]))
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "SessionStart : %d chemins absolus, fichier par fichier (cinq racine + quatre par unité ouverte, SUMMARY.md absent compris), aucun dossier, "
                          "rien de l'unité close, ni le journal ni le cache ; lab hostile (dossier, lien) : ni dossier ni lien, le reste surveillé" % len(chemins))


def controle_d1_02(ctx, script):
    """Lab de 40 unités ouvertes : exactement 128 chemins (la borne) et UNE ligne `genre=borne` au journal."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    ouvertes = tuple("%02d-unite" % i for i in range(1, 41))
    lab = fabriquer_lab(ctx, "d1-02", ouvertes=ouvertes, closes=())
    rc, out, err = ctx.lancer(payload_session(lab), cwd=lab, dossier=d)
    if rc != 0 or err:
        return False, "code 0 et stderr vide attendus — obtenu rc=%d stderr=%s" % (rc, court(err))
    chemins, doc = watch_paths(out)
    if chemins is None:
        return False, doc
    fautes = []
    if len(chemins) != 128 or len(set(chemins)) != len(chemins):
        fautes.append("128 chemins distincts attendus — obtenu %d (%d distincts)" % (len(chemins), len(set(chemins))))
    if any(not isinstance(c, str) or not c.startswith("/") or os.path.isdir(c) for c in chemins):
        fautes.append("un chemin non absolu ou un dossier est dans la liste")
    bornes = [e for e in entrees_journal(lab) if e["genre"] == "borne"]
    if len(bornes) != 1:
        fautes.append("UNE ligne genre=borne attendue au journal — obtenu %d" % len(bornes))
    elif not re.fullmatch(r"[0-9a-f]{64}", bornes[0]["sha"]):
        fautes.append("le sha256 de la ligne borne est l'empreinte de la liste (64 chiffres hexadécimaux) — obtenu %r" % (bornes[0]["sha"],))
    contexte = doc["hookSpecificOutput"].get("additionalContext")
    if not isinstance(contexte, str) or "[planning-core] D1 : surveillance bornée" not in contexte or "BORNE_WATCHPATHS" not in contexte:
        fautes.append("additionalContext : le signal de borne (« surveillance bornée », « BORNE_WATCHPATHS ») attendu — obtenu %r" % (contexte,))
    elif "ni surveillées ni réconciliées" not in contexte:  # N-8 (audit-46-b) : les unités hors liste ne sont pas non plus réconciliées
        fautes.append("additionalContext : « ni surveillées ni réconciliées » attendu dans le signal de borne — obtenu %r" % (contexte,))
    return (not fautes), ("; ".join(fautes[:3]) if fautes else "40 unités ouvertes : exactement 128 chemins distincts (la borne), UNE ligne genre=borne (sha256 = empreinte de la liste) et le signal de borne dans additionalContext")


def _etat_hors_adhesion(ctx, dossier, np, labs):
    """Les trois événements (SessionStart, CwdChanged, FileChanged) sur chaque lab (nom, racine, fichier) : stdout vide, code 0, stderr vide, empreinte
    de l'arbre identique. Rend la liste des fautes."""
    fautes = []
    for nom, racine, fichier, arbre in labs:
        for evt, brut in (("SessionStart", payload_session(racine)), ("CwdChanged", payload_cwd(racine)), ("FileChanged", payload_fichier(racine, fichier))):
            avant = empreinte_arbre(arbre)
            rc, out, err = ctx.lancer(brut, cwd=racine, dossier=dossier, np=np)
            apres = empreinte_arbre(arbre)
            if rc != 0 or out != b"" or err:
                fautes.append("%s, %s (%s) : stdout vide, stderr vide, code 0 attendus — obtenu rc=%d out=%s err=%s" % (evt, nom, "sans pré-filtre" if np else "commande complète", rc, court(out), court(err)))
            if avant != apres:
                fautes.append("%s, %s : aucun fichier créé ni modifié attendu (empreinte de l'arbre identique)" % (evt, nom))
            if os.path.exists(os.path.join(arbre, "surveillance.log")) or os.path.exists(os.path.join(arbre, ".planning", "surveillance.log")):
                fautes.append("%s, %s : un journal de D1 a été créé hors adhésion" % (evt, nom))
    return fautes


def controle_d1_03(ctx, script):
    """Lab dev (planning_version hors cycles-v1) et ce dépôt : SessionStart, CwdChanged, FileChanged -> stdout d'octet vide, code 0, aucun fichier
    créé. Rejoué par la commande COMPLÈTE (pré-filtre) ET par le cœur seul, sans pré-filtre : c'est le cœur qui garde l'adhésion (la mutation « adhésion
    ignorée » se prouve sur ce second rejeu)."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    dev = fabriquer_lab(ctx, "d1-03-dev", adherent=False)
    depot = os.path.realpath(os.path.join(ctx.scripts_dir, "..", "..", ".."))
    labs = [("lab dev", dev, os.path.join(dev, ".planning", "STATE.md"), dev)]
    fautes = _etat_hors_adhesion(ctx, d, True, labs)
    depot_labs = [("ce dépôt", depot, os.path.join(depot, ".planning", "STATE.md"), os.path.join(depot, ".planning"))]
    # Ce dépôt n'est rejoué QUE par le script réel : un mutant « adhésion ignorée » y laisserait un journal de D1 (le pré-filtre ne prouve pas la non-adhésion
    # d'un config.json de plus de 128 octets : c'est le cœur qui la garde) — la preuve de la mutation se fait sur le lab dev fixture, jamais sur le dépôt.
    if script is None and os.path.isdir(os.path.join(depot, ".planning")) and os.path.isdir(os.path.join(depot, "plugin", "planning-core")):
        fautes += _etat_hors_adhesion(ctx, d, False, labs + depot_labs)
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "lab dev (commande complète et cœur seul) et ce dépôt (commande complète) : SessionStart, CwdChanged, FileChanged -> stdout 0 octet, code 0, "
                          "arbre identique, aucun journal créé")


def controle_d1_04(ctx, script):
    """Références posées au SessionStart ; STATE.md réécrit par un script de test ; FileChanged (`event: change`) -> UNE ligne `contournement`
    (source=seance, sha256 du contenu réécrit, aucun auteur) puis UNE `reference` ; stdout vide, code 0. Jumeaux négatifs : un FileChanged sans changement de
    contenu ne trace rien ; la première observation d'un fichier jamais référencé pose la référence sans contournement."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    lab = fabriquer_lab(ctx, "d1-04")
    state = os.path.join(lab, ".planning", "STATE.md")
    rc, out, err = ctx.lancer(payload_session(lab), cwd=lab, dossier=d)
    if rc != 0 or err or watch_paths(out)[0] is None:
        return False, "SessionStart : références posées, code 0 attendu — obtenu rc=%d %s" % (rc, court(out))
    avant = len(lignes_journal(lab))
    if avant < 5:
        return False, "références posées au SessionStart : au moins 5 lignes attendues — obtenu %d" % avant
    nouveau = "réécrit hors moteur\n"
    ecrire(state, nouveau)
    rc, out, err = ctx.lancer(payload_fichier(lab, state), cwd=lab, dossier=d)
    fautes = []
    if rc != 0 or out != b"" or err:
        fautes.append("FileChanged : stdout vide, code 0 attendus — obtenu rc=%d out=%s err=%s" % (rc, court(out), court(err)))
    entrees = entrees_journal(lab)
    nouvelles = entrees[avant:]
    sha_nouveau = sha(nouveau.encode("utf-8"))
    attendu = [("contournement", ".planning/STATE.md", sha_nouveau, "-", "seance"), ("reference", ".planning/STATE.md", sha_nouveau, "planning-hook.sh", "seance")]
    obtenu = [(e["genre"], e["chemin"], e["sha"], e["par"], e["source"]) for e in nouvelles]
    if obtenu != attendu:
        fautes.append("deux lignes (contournement puis reference de STATE.md, source=seance) attendues — obtenu %s" % obtenu)
    # Jumeau : le même FileChanged sans nouveau changement de contenu -> rien
    rc, out, err = ctx.lancer(payload_fichier(lab, state), cwd=lab, dossier=d)
    if len(lignes_journal(lab)) != avant + 2 or out != b"":
        fautes.append("FileChanged sans changement de contenu : aucune ligne attendue — obtenu %d ligne(s) de plus" % (len(lignes_journal(lab)) - avant - 2))
    # Première observation : un lab où aucun SessionStart n'a posé de référence
    neuf = fabriquer_lab(ctx, "d1-04-neuf")
    plan = os.path.join(neuf, ".planning", "cycles", "01-c", "phases", "01-ouverte-a", "PLAN.md")
    rc, out, err = ctx.lancer(payload_fichier(neuf, plan), cwd=neuf, dossier=d)
    obtenu = [(e["genre"], e["chemin"]) for e in entrees_journal(neuf)]
    if rc != 0 or out != b"" or obtenu != [("reference", ".planning/cycles/01-c/phases/01-ouverte-a/PLAN.md")]:
        fautes.append("première observation : une seule ligne reference, aucun contournement attendus — obtenu rc=%d %s" % (rc, obtenu))
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "références posées au SessionStart, STATE.md réécrit hors moteur, FileChanged -> contournement (source=seance, sha256 du contenu réécrit, sans "
                          "auteur) puis reference ; sans changement de contenu rien ; première observation : référence seule")


def controle_d1_05(ctx, script):
    """Copie G6 : Write et Edit de `.planning/surveillance.log` -> UN deny `[planning-core] G6 :` qui nomme le journal et D1 (témoin : une cible neutre
    passe) ; le recalcul ne range pas le journal « Hors modèle » (jumeau négatif : `surveillance.log.autre` y figure) ; FileChanged sur un fichier non
    surveillé (config.json hors du dossier de planning, un livrable, le journal lui-même) -> aucune ligne."""
    fautes = []
    g6 = ctx.copie_forcee(_dossier(ctx, script), "g6")
    lab = fabriquer_lab(ctx, "d1-05")
    for outil in ("Write", "Edit"):
        rc, out, err = ctx.lancer(payload_ecriture(lab, os.path.join(lab, ".planning", "surveillance.log"), outil), cwd=lab, dossier=g6)
        v = verdict_de(rc, out)
        if v != "deny" or err:
            fautes.append("%s de surveillance.log (copie G6) : UN deny attendu — obtenu %s %s" % (outil, v, court(out)))
        else:
            raison = raison_de(out)
            if not raison.startswith("[planning-core] G6 :") or "surveillance.log" not in raison or "D1" not in raison:
                fautes.append("%s : raison `[planning-core] G6 :` qui nomme surveillance.log et D1 attendue — obtenu %r" % (outil, raison[:200]))
    rc, out, err = ctx.lancer(payload_ecriture(lab, os.path.join(lab, ".planning", "notes.md")), cwd=lab, dossier=g6)
    if verdict_de(rc, out) != "silence":
        fautes.append("témoin (cible neutre, copie G6) : silence attendu — obtenu %s" % verdict_de(rc, out))
    # Le recalcul : le journal est un emplacement du modèle
    recalc = os.path.join(_dossier(ctx, script), "recalc-planning.sh")
    lab_r = fabriquer_lab(ctx, "d1-05-recalc", ouvertes=(), closes=(), racine_complete=False)
    ecrire(chemin_journal(lab_r), "")
    ecrire(os.path.join(lab_r, ".planning", "surveillance.log.autre"), "autre\n")
    ecrire(os.path.join(lab_r, ".planning", ".gitignore"), "surveillance.log\n")  # Q-B : posé par le hook, emplacement du modèle
    ecrire(os.path.join(lab_r, ".planning", ".gitignore.bak"), "jumeau\n")
    ecrire(os.path.join(lab_r, ".planning", "g4p-etat.log"), "2026-12-01T00:00:00Z  session=s  agent=a  etat=bloque\n")   # 46.1-16 : l'état du compteur de G4′ est un emplacement du modèle
    ecrire(os.path.join(lab_r, ".planning", "g4p-etat.log.autre"), "autre\n")
    p = subprocess.run(["bash", recalc, "--planning=" + os.path.join(lab_r, ".planning")], stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                       env=ctx.env({"GSD_HOME": ctx.gsd}), cwd=lab_r, timeout=240)
    index = os.path.join(lab_r, ".planning", "INDEX.md")
    texte = open(index, encoding="utf-8").read() if os.path.exists(index) else ""
    if p.returncode != 0:
        fautes.append("recalc-planning.sh : code 0 attendu — obtenu %d %s" % (p.returncode, court(p.stderr)))
    elif "`surveillance.log`" in texte or "`surveillance.log.autre`" not in texte:
        fautes.append("INDEX.md : surveillance.log absent de « Hors modèle » et son jumeau surveillance.log.autre présent attendus — obtenu %s" % court(texte, 400))
    elif "`.gitignore`" in texte or "`.gitignore.bak`" not in texte:
        fautes.append("INDEX.md : .gitignore absent de « Hors modèle » et son jumeau .gitignore.bak présent attendus — obtenu %s" % court(texte, 400))
    elif "`g4p-etat.log`" in texte or "`g4p-etat.log.autre`" not in texte:
        fautes.append("INDEX.md : g4p-etat.log (connu du recalcul) absent de « Hors modèle » et son jumeau g4p-etat.log.autre présent attendus — obtenu %s" % court(texte, 400))
    # FileChanged hors liste : aucune ligne
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    lab_f = fabriquer_lab(ctx, "d1-05-hors-liste")
    ecrire(os.path.join(lab_f, "config.json"), "{}")
    ecrire(os.path.join(lab_f, "livrables", "rapport.md"), "livrable\n")
    ecrire(os.path.join(lab_f, ".planning", "notes.md"), "notes\n")
    ecrire(chemin_journal(lab_f), "")
    for nom, fichier in (("config.json hors du dossier de planning", os.path.join(lab_f, "config.json")), ("livrable", os.path.join(lab_f, "livrables", "rapport.md")),
                         ("fichier du dossier de planning hors liste", os.path.join(lab_f, ".planning", "notes.md")),
                         ("le journal lui-même", chemin_journal(lab_f))):
        rc, out, err = ctx.lancer(payload_fichier(lab_f, fichier), cwd=lab_f, dossier=d)
        if rc != 0 or out != b"" or err or lignes_journal(lab_f):
            fautes.append("FileChanged sur %s : aucune ligne, stdout vide attendus — obtenu rc=%d out=%s %d ligne(s)" % (nom, rc, court(out), len(lignes_journal(lab_f))))
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "copie G6 : Write et Edit de surveillance.log -> deny G6 (journal et D1 nommés) ; recalcul : journal, .gitignore et état de G4′ (g4p-etat.log) absents de « Hors modèle », jumeaux présents ; "
                          "FileChanged sur config.json hors planning, livrable, fichier hors liste et journal : aucune ligne")


# =================================================================================================
# R-D1-06 à R-D1-09 : les écritures du moteur et les écritures par outil laissées passer sont EXPLIQUÉES
# =================================================================================================
SCRIPTS_MOTEUR = ("planning-hook.sh", "recalc-planning.sh", "poser-verdict.sh", "deroger-gate.sh", "detect-gsd-engine.sh")
MARQUEURS = {"planning-hook.sh": "PY_PLANNING_HOOK_EOF", "recalc-planning.sh": "PY_RECALC_PLANNING_EOF", "poser-verdict.sh": "PY_POSER_VERDICT_EOF",
             "deroger-gate.sh": "PY_DEROGER_GATE_EOF"}


def script_de(ctx, dossier, nom):
    """Le script `nom` du dossier jugé (une copie mutante) s'il y est, sinon celui du dépôt."""
    if dossier and os.path.exists(os.path.join(dossier, nom)):
        return os.path.join(dossier, nom)
    return os.path.join(ctx.scripts_dir, nom)


def make_scripts_mutant(ctx, ident, script, motif, remplacement):
    """Dossier qui porte les copies des scripts du moteur (hook, recalcul, pose de verdict, dérogation, détecteur du moteur de développement) dont
    `script` a son UNIQUE ligne portant `motif` remplacée par `remplacement` (indentation conservée) ; `bash -n` et la compilation du corps Python
    doivent passer. Motif ambigu ou absent, ou mutant identique : un KO nommé."""
    source = os.path.join(ctx.scripts_dir, script)
    original = open(source, encoding="utf-8").read()
    lignes = original.split("\n")
    idx = [i for i, l in enumerate(lignes) if motif in l]
    if len(idx) != 1 or original.count(motif) != 1:
        return None, "MOTIF AMBIGU OU ABSENT (lignes=%d, occurrences=%d)" % (len(idx), original.count(motif))
    ligne = lignes[idx[0]]
    lignes[idx[0]] = ligne[: len(ligne) - len(ligne.lstrip())] + remplacement
    mute = "\n".join(lignes)
    if mute == original:
        return None, "NON OPPOSABLE (identique)"
    dossier = ctx.unique("mut-scripts-" + ident.lower())
    os.makedirs(dossier, exist_ok=True)
    for nom in SCRIPTS_MOTEUR:
        with open(os.path.join(dossier, nom), "w", encoding="utf-8") as fh:
            fh.write(mute if nom == script else open(os.path.join(ctx.scripts_dir, nom), encoding="utf-8").read())
        os.chmod(os.path.join(dossier, nom), 0o755)
    chemin = os.path.join(dossier, script)
    p = subprocess.run(["bash", "-n", chemin], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if p.returncode != 0:
        return None, "bash -n ÉCHOUE : " + court(p.stderr)
    if script in MARQUEURS:
        try:
            compile(corps_python(mute, MARQUEURS[script]), chemin, "exec")
        except SyntaxError as e:
            return None, "SyntaxError du corps Python : " + str(e)
    return dossier, None


def lancer_script(ctx, argv, lab):
    p = subprocess.run(["bash"] + argv, stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=ctx.env({"GSD_HOME": ctx.gsd}), cwd=lab, timeout=240)
    return p.returncode, p.stdout, p.stderr


def lancer_recalc(ctx, dossier, lab, *options):
    return lancer_script(ctx, [script_de(ctx, dossier, "recalc-planning.sh"), "--planning=" + os.path.join(lab, ".planning")] + list(options), lab)


def lignes_de(lab, genre, chemin=None):
    return [e for e in entrees_journal(lab) if e["genre"] == genre and (chemin is None or e["chemin"] == chemin)]


def sha_du_fichier(chemin):
    return sha(open(chemin, "rb").read())


def session(ctx, hook_dir, lab):
    """SessionStart sur la copie `observe` du hook : les références sont posées. Rend (rc, out, err)."""
    return ctx.lancer(payload_session(lab), cwd=lab, dossier=hook_dir)


def changement(ctx, hook_dir, lab, rel):
    """FileChanged sur le fichier `rel` (relatif au lab) ; rend (rc, out, err)."""
    return ctx.lancer(payload_fichier(lab, os.path.join(lab, *rel.split("/"))), cwd=lab, dossier=hook_dir)


def contournements(lab, rel):
    return lignes_de(lab, "contournement", rel)


def controle_d1_06(ctx, script):
    """`recalc-planning.sh` (écriture) réécrit STATE.md et INDEX.md : une ligne `moteur` (par=recalc-planning.sh) avec le sha256 du fichier écrit ; le FileChanged
    qui suit n'est pas un contournement (référence seule). Jumeau négatif : STATE.md réécrit ensuite à la main (sha différent de celui du moteur) -> contournement.
    `--read-only` : aucune ligne au journal."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    lab = fabriquer_lab(ctx, "d1-06", ouvertes=(), closes=())
    rc, out, err = session(ctx, d, lab)
    if rc != 0 or err:
        return False, "SessionStart : code 0 attendu — obtenu rc=%d %s" % (rc, court(err))
    avant = len(lignes_journal(lab))
    rc, out, err = lancer_recalc(ctx, script, lab, "--read-only")
    if rc != 0 or len(lignes_journal(lab)) != avant:
        return False, "recalc --read-only : code 0 et aucune ligne au journal attendus — obtenu rc=%d, %d ligne(s) de plus" % (rc, len(lignes_journal(lab)) - avant)
    rc, out, err = lancer_recalc(ctx, script, lab)
    if rc != 0:
        return False, "recalc-planning.sh : code 0 attendu — obtenu %d %s" % (rc, court(err))
    fautes = []
    for nom in ("STATE.md", "INDEX.md"):
        rel = ".planning/" + nom
        moteur = lignes_de(lab, "moteur", rel)
        reel = sha_du_fichier(os.path.join(lab, ".planning", nom))
        if len(moteur) != 1 or moteur[0]["sha"] != reel or moteur[0]["par"] != "recalc-planning.sh":
            fautes.append("%s : UNE ligne moteur (par=recalc-planning.sh, sha256 du fichier écrit %s…) attendue — obtenu %s" % (nom, reel[:12], [(m["sha"][:12], m["par"]) for m in moteur]))
        rc, out, err = changement(ctx, d, lab, rel)
        if rc != 0 or out != b"" or err or contournements(lab, rel):
            fautes.append("FileChanged sur %s après l'écriture du moteur : aucun contournement, stdout vide attendus — obtenu rc=%d %s %d contournement(s)" % (nom, rc, court(out), len(contournements(lab, rel))))
    ecrire(os.path.join(lab, ".planning", "STATE.md"), "réécrit à la main, hors moteur\n")
    changement(ctx, d, lab, ".planning/STATE.md")
    if len(contournements(lab, ".planning/STATE.md")) != 1:
        fautes.append("jumeau : STATE.md réécrit à la main après le moteur -> UN contournement attendu — obtenu %d" % len(contournements(lab, ".planning/STATE.md")))
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "recalc-planning.sh : une ligne moteur (sha256 du fichier écrit) par fichier écrit, FileChanged expliqué ; réécriture à la main ensuite : contournement ; "
                          "--read-only : aucune ligne")


def controle_d1_07(ctx, script):
    """`poser-verdict.sh` pose un VERDICT.md, `deroger-gate.sh` ajoute une dérogation, le hook (copie G6) en consomme une : une ligne `moteur` chacun (par= le script,
    sha256 du fichier écrit) ; le FileChanged qui suit n'est pas un contournement."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    g6 = ctx.copie_forcee(_dossier(ctx, script), "g6")
    lab = fabriquer_lab(ctx, "d1-07", ouvertes=("01-u",), closes=())
    unite = os.path.join(".planning", "cycles", "01-c", "phases", "01-u")
    ecrire(os.path.join(lab, unite, "PLAN.md"), "---\necrit: [livrables/rapport.md]\n---\nplan\n")
    ecrire(os.path.join(lab, "livrables", "rapport.md"), "livrable\n")
    rc, out, err = session(ctx, d, lab)
    if rc != 0 or err:
        return False, "SessionStart : code 0 attendu — obtenu rc=%d %s" % (rc, court(err))
    fautes = []
    # 1. poser-verdict.sh
    rc, out, err = lancer_script(ctx, [script_de(ctx, script, "poser-verdict.sh"), "--unite=" + os.path.join(lab, unite), "--juge=juge-test", "--tentative=1", "--score=ok",
                                       "--constat=critere::passé"], lab)
    rel = ".planning/cycles/01-c/phases/01-u/VERDICT.md"
    if rc != 0:
        return False, "poser-verdict.sh : code 0 attendu — obtenu %d %s" % (rc, court(err))
    moteur = lignes_de(lab, "moteur", rel)
    if len(moteur) != 1 or moteur[0]["par"] != "poser-verdict.sh" or moteur[0]["sha"] != sha_du_fichier(os.path.join(lab, rel)):
        fautes.append("poser-verdict.sh : UNE ligne moteur (par=poser-verdict.sh, sha256 du VERDICT.md) attendue — obtenu %s" % [(m["par"], m["sha"][:12]) for m in moteur])
    changement(ctx, d, lab, rel)
    if contournements(lab, rel):
        fautes.append("FileChanged sur VERDICT.md après poser-verdict.sh : aucun contournement attendu")
    # 2. deroger-gate.sh
    journal_derog = ".planning/derogations-gates.log"
    rc, out, err = lancer_script(ctx, [script_de(ctx, script, "deroger-gate.sh"), "--lab=" + lab, "--gate=G6", "--chemin=.planning/STATE.md", "--qui=suite-d1", "--canal=suite de test",
                                       "--date=2026-10-05", "--raison=preuve de D1 : la derogation est une ecriture du moteur"], lab)
    if rc != 0:
        return False, "deroger-gate.sh : code 0 attendu — obtenu %d %s" % (rc, court(err))
    moteur = lignes_de(lab, "moteur", journal_derog)
    reel = sha_du_fichier(os.path.join(lab, journal_derog))
    if len(moteur) != 1 or moteur[0]["par"] != "deroger-gate.sh" or moteur[0]["sha"] != reel:
        fautes.append("deroger-gate.sh : UNE ligne moteur (par=deroger-gate.sh, sha256 du journal) attendue — obtenu %s" % [(m["par"], m["sha"][:12]) for m in moteur])
    changement(ctx, d, lab, journal_derog)
    if contournements(lab, journal_derog):
        fautes.append("FileChanged sur le journal de dérogation après deroger-gate.sh : aucun contournement attendu")
    # 3. le hook consomme la dérogation : le Write de STATE.md (G6 armé) passe, cité
    rc, out, err = ctx.lancer(payload_ecriture(lab, os.path.join(lab, ".planning", "STATE.md")), cwd=lab, dossier=g6)
    if rc != 0 or verdict_de(rc, out) != "sortie" or "dérogation #1 consommée" not in out.decode("utf-8", "replace"):
        return False, "Write de STATE.md avec dérogation active (copie G6) : passage cité attendu — obtenu %s %s" % (verdict_de(rc, out), court(out))
    moteur = [m for m in lignes_de(lab, "moteur", journal_derog) if m["par"] == "planning-hook.sh"]
    reel = sha_du_fichier(os.path.join(lab, journal_derog))
    if len(moteur) != 1 or moteur[0]["sha"] != reel:
        fautes.append("consommation par le hook : UNE ligne moteur (par=planning-hook.sh, sha256 du journal) attendue — obtenu %s" % [(m["par"], m["sha"][:12]) for m in moteur])
    changement(ctx, d, lab, journal_derog)
    if contournements(lab, journal_derog):
        fautes.append("FileChanged sur le journal de dérogation après la consommation par le hook : aucun contournement attendu")
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "poser-verdict.sh, deroger-gate.sh et la consommation d'une dérogation par le hook : une ligne moteur chacun (sha256 du fichier écrit), FileChanged expliqué")


def controle_d1_08(ctx, script):
    """Write de PLAN.md laissé passer par le hook (copie observe) -> UNE ligne `intention` ; le FileChanged qui suit n'est pas un contournement ; un second
    FileChanged après une nouvelle écriture SANS nouvelle intention -> contournement (une intention n'explique qu'un changement) ; un Write refusé (copie G6)
    -> aucune intention ; un Write hors liste ou un Bash -> aucune intention."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    g6 = ctx.copie_forcee(_dossier(ctx, script), "g6")
    lab = fabriquer_lab(ctx, "d1-08", ouvertes=("01-u",), closes=())
    plan_rel = ".planning/cycles/01-c/phases/01-u/PLAN.md"
    plan = os.path.join(lab, *plan_rel.split("/"))
    rc, out, err = session(ctx, d, lab)
    if rc != 0 or err:
        return False, "SessionStart : code 0 attendu — obtenu rc=%d %s" % (rc, court(err))
    fautes = []
    rc, out, err = ctx.lancer(payload_ecriture(lab, plan), cwd=lab, dossier=d)
    intentions = lignes_de(lab, "intention", plan_rel)
    if rc != 0 or verdict_de(rc, out) == "deny" or len(intentions) != 1 or intentions[0]["par"] != "Write" or intentions[0]["sha"] != "-":
        return False, "Write de PLAN.md laissé passer : UNE ligne intention (par=Write, sans sha256) attendue — obtenu rc=%d %s %s" % (rc, verdict_de(rc, out), [(i["par"], i["sha"]) for i in intentions])
    ecrire(plan, "---\necrit: []\n---\nplan réécrit par l'outil\n")
    rc, out, err = changement(ctx, d, lab, plan_rel)
    if rc != 0 or out != b"" or contournements(lab, plan_rel) or len(lignes_de(lab, "reference", plan_rel)) != 2:
        fautes.append("FileChanged après l'écriture par outil : aucun contournement, une référence de plus attendus — obtenu %d contournement(s), %d référence(s)" % (len(contournements(lab, plan_rel)), len(lignes_de(lab, "reference", plan_rel))))
    ecrire(plan, "---\necrit: []\n---\nplan réécrit une seconde fois, hors outil\n")
    changement(ctx, d, lab, plan_rel)
    if len(contournements(lab, plan_rel)) != 1:
        fautes.append("second changement sans nouvelle intention : UN contournement attendu (une intention n'explique qu'un changement) — obtenu %d" % len(contournements(lab, plan_rel)))
    # Write refusé : copie G6, STATE.md -> aucune intention
    avant = len(lignes_journal(lab))
    rc, out, err = ctx.lancer(payload_ecriture(lab, os.path.join(lab, ".planning", "STATE.md")), cwd=lab, dossier=g6)
    if verdict_de(rc, out) != "deny" or lignes_de(lab, "intention", ".planning/STATE.md") or len(lignes_journal(lab)) != avant:
        fautes.append("Write refusé (copie G6) : un deny et aucune intention attendus — obtenu %s, %d intention(s)" % (verdict_de(rc, out), len(lignes_de(lab, "intention", ".planning/STATE.md"))))
    # Write hors liste : aucune intention
    rc, out, err = ctx.lancer(payload_ecriture(lab, os.path.join(lab, ".planning", "notes.md")), cwd=lab, dossier=d)
    if len(lignes_journal(lab)) != avant:
        fautes.append("Write hors liste : aucune ligne attendue")
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "Write de PLAN.md laissé passer : une ligne intention, FileChanged expliqué ; second changement sans intention : contournement ; Write refusé ou hors liste : "
                          "aucune intention")


def controle_d1_15(ctx, script):
    """A1 (fix-46-a) : unité ouverte `01-été` (nom écrit par échappements \\u) ; références posées par SessionStart, toutes de chemin NFC ; Write par le chemin NFD
    du CLOTURE.md de l'unité (copie observe) -> UNE ligne `intention` de chemin NFC ; le fichier écrit au chemin NFC puis FileChanged sur le chemin enregistré (NFC)
    -> aucun contournement ; FileChanged d'un chemin NFD exercé seulement là où la forme NFD désigne le fichier (sinon une ligne `~`, sans ✓)."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    unite = "01-\u00e9t\u00e9"
    lab = fabriquer_lab(ctx, "d1-15", ouvertes=(unite,), closes=())
    cloture_rel = ".planning/cycles/01-c/phases/%s/CLOTURE.md" % unite
    cloture_nfd = jumeau_nfd(cloture_rel)
    rc, out, err = session(ctx, d, lab)
    if rc != 0 or err:
        return False, "SessionStart : code 0 attendu — obtenu rc=%d %s" % (rc, court(err))
    fautes = []
    refs = lignes_de(lab, "reference")
    if not any(unite in r["chemin"] for r in refs) or any(not unicodedata.is_normalized("NFC", r["chemin"]) for r in refs):
        fautes.append("références de SessionStart : toutes de chemin NFC et au moins une sous l'unité %s attendues — obtenu %s" % (unite, [r["chemin"] for r in refs][:3]))
    rc, out, err = ctx.lancer(payload_ecriture(lab, os.path.join(lab, *cloture_nfd.split("/"))), cwd=lab, dossier=d)
    intentions = lignes_de(lab, "intention", cloture_rel)
    if rc != 0 or verdict_de(rc, out) == "deny" or len(intentions) != 1:
        return False, "Write du CLOTURE.md par son chemin NFD : UNE ligne intention de chemin NFC attendue — obtenu rc=%d %s, %d intention(s) %s" % (
            rc, verdict_de(rc, out), len(intentions), [i["chemin"] for i in lignes_de(lab, "intention")][:3])
    ecrire(os.path.join(lab, *cloture_rel.split("/")), "clôture écrite au chemin NFC\n")
    rc, out, err = changement(ctx, d, lab, cloture_rel)
    if rc != 0 or out != b"" or contournements(lab, cloture_rel):
        fautes.append("FileChanged sur le chemin enregistré (NFC) après l'écriture : aucun contournement attendu — obtenu rc=%d %d contournement(s)" % (rc, len(contournements(lab, cloture_rel))))
    if os.path.exists(os.path.join(lab, *cloture_nfd.split("/"))):
        ecrire(os.path.join(lab, *cloture_rel.split("/")), "clôture réécrite hors outil\n")
        rc, out, err = ctx.lancer(payload_fichier(lab, os.path.join(lab, *cloture_nfd.split("/"))), cwd=lab, dossier=d)
        if rc != 0 or len(contournements(lab, cloture_rel)) != 1:
            fautes.append("FileChanged d'un chemin NFD : UN contournement de chemin NFC attendu — obtenu rc=%d %d contournement(s)" % (rc, len(contournements(lab, cloture_rel))))
    elif script is None:
        print("  ~ R-D1-15 (FileChanged NFD) non exercé (système de fichiers sensible à la normalisation)")
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "unité 01-été : références de chemin NFC ; Write par le chemin NFD du CLOTURE.md : UNE intention de chemin NFC ; FileChanged sur le chemin NFC : aucun contournement")


def disque_insensible(ctx):
    """Vrai si le système de fichiers du dossier de travail est insensible à la normalisation (APFS, HFS+) : un dossier créé sous un nom NFC se retrouve sous son
    nom NFD. Calculé une fois (même recette que `disque_insensible` de test-cloture-gates.sh)."""
    if getattr(ctx, "_insensible", None) is None:
        d = ctx.unique("sonde-normalisation")
        os.makedirs(os.path.join(d, "\u00e9"))
        ctx._insensible = os.path.isdir(os.path.join(d, unicodedata.normalize("NFD", "\u00e9")))
    return ctx._insensible


def controle_d1_18(ctx, script):
    """A1, tour 3 (fix-46-a ; NFD ext4) : unité `01-été` créée sous son nom NFD SUR LE DISQUE (PLAN.md `ecrit: [livrables/rapport.md]`, livrable ASCII : patron de
    R-D1-07), SessionStart, poser-verdict.sh du dossier JUGÉ sur le chemin du DISQUE, puis FileChanged sur ce chemin : UNE ligne `moteur` de clé NFC dont le sha256
    est celui du VERDICT.md du disque, aucun contournement. Toute I/O du contrôle porte sur la forme du disque (NFD) ; seule la clé attendue au journal est NFC. Sur
    un système sensible à la normalisation, une ligne moteur hachée sous la forme NFC y serait perdue (le fichier n'existe pas sous ce nom) et le FileChanged
    suivant tracerait un contournement à tort."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    unite = "01-\u00e9t\u00e9"
    rel_nfc = ".planning/cycles/01-c/phases/%s" % unite
    rel_disque = jumeau_nfd(rel_nfc)
    lab = fabriquer_lab(ctx, "d1-18", ouvertes=(), closes=())
    dossier_disque = os.path.join(lab, *rel_disque.split("/"))
    ecrire(os.path.join(dossier_disque, "PLAN.md"), "---\necrit: [livrables/rapport.md]\n---\nplan\n")
    ecrire(os.path.join(lab, "livrables", "rapport.md"), "livrable\n")
    rc, out, err = session(ctx, d, lab)
    if rc != 0 or err:
        return False, "SessionStart : code 0 attendu — obtenu rc=%d %s" % (rc, court(err))
    rc, out, err = lancer_script(ctx, [script_de(ctx, script, "poser-verdict.sh"), "--unite=" + dossier_disque, "--juge=juge-test", "--tentative=1", "--score=ok",
                                       "--constat=critere::passé"], lab)
    if rc != 0:
        return False, "poser-verdict.sh sur l'unité au nom de disque NFD : code 0 attendu — obtenu %d %s" % (rc, court(err))
    cle = rel_nfc + "/VERDICT.md"
    verdict_disque = os.path.join(dossier_disque, "VERDICT.md")
    fautes = []
    moteur = lignes_de(lab, "moteur", cle)
    if len(moteur) != 1 or moteur[0]["par"] != "poser-verdict.sh" or moteur[0]["sha"] != sha_du_fichier(verdict_disque):
        fautes.append("verdict posé dans une unité au nom de disque NFD : UNE ligne moteur de clé NFC attendue (sha256 du VERDICT.md du disque) — obtenu %s" % (
            [(m["par"], m["sha"][:12]) for m in moteur], ))
    rc, out, err = ctx.lancer(payload_fichier(lab, verdict_disque), cwd=lab, dossier=d)
    if rc != 0 or out != b"" or contournements(lab, cle):
        fautes.append("verdict posé dans une unité au nom de disque NFD, FileChanged sur le chemin du disque : aucun contournement attendu — obtenu rc=%d %s %d contournement(s)" % (
            rc, court(out), len(contournements(lab, cle))))
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "unité 01-été au nom de disque NFD : poser-verdict.sh inscrit UNE ligne moteur de clé NFC (sha256 du VERDICT.md du disque), le FileChanged sur le chemin du disque "
                          "n'est pas un contournement")


def _fonctions(chemin, marqueur, noms):
    """{nom: ast.dump} des fonctions `noms` du corps Python du script (docstring comprise) et leur nombre de définitions."""
    arbre = ast.parse(corps_python(open(chemin, encoding="utf-8").read(), marqueur))
    res, compte = {}, {}
    for noeud in arbre.body:
        if isinstance(noeud, ast.FunctionDef) and noeud.name in noms:
            res[noeud.name] = ast.dump(noeud)
            compte[noeud.name] = compte.get(noeud.name, 0) + 1
    return res, compte


def _charger(chemin, marqueur):
    """`inscrire_surveillance` du script, chargée dans un espace de noms où elle n'a que `os`, `stat` et `_jeton_journal` (comme dans le script)."""
    arbre = ast.parse(corps_python(open(chemin, encoding="utf-8").read(), marqueur))
    noeuds = [n for n in arbre.body if isinstance(n, ast.FunctionDef) and n.name in ("_jeton_journal", "inscrire_surveillance")]
    espace = {"os": os, "stat": __import__("stat")}
    exec(compile(ast.Module(body=noeuds, type_ignores=[]), chemin, "exec"), espace)
    return espace["inscrire_surveillance"]


def controle_d1_09(ctx, script):
    """`inscrire_surveillance` et `_jeton_journal` sont ast-identiques dans planning-hook.sh, recalc-planning.sh, poser-verdict.sh et deroger-gate.sh (UNE définition
    chacune) ; chaque copie, exécutée, inscrit UNE ligne encodée pour un chemin qui porte un saut de ligne, mode 0600, et n'inscrit RIEN (sans exception) quand le
    journal est un lien, un dossier ou que le dossier de planning est absent."""
    dumps = {}
    fautes = []
    for nom in ("planning-hook.sh", "recalc-planning.sh", "poser-verdict.sh", "deroger-gate.sh"):
        fonctions, compte = _fonctions(script_de(ctx, script, nom), MARQUEURS[nom], ("inscrire_surveillance", "_jeton_journal"))
        for fn in ("inscrire_surveillance", "_jeton_journal"):
            if compte.get(fn) != 1:
                fautes.append("%s : %d définition(s) de %s (attendu 1)" % (nom, compte.get(fn, 0), fn))
            dumps.setdefault(fn, {})[nom] = fonctions.get(fn)
    for fn, par_script in dumps.items():
        if len(set(par_script.values())) != 1:
            divergents = [nom for nom, v in par_script.items() if v != par_script["planning-hook.sh"]]
            fautes.append("%s n'est pas ast-identique à celle de planning-hook.sh dans %s" % (fn, divergents))
    if fautes:
        return False, "; ".join(fautes[:3])
    for nom in ("planning-hook.sh", "recalc-planning.sh", "poser-verdict.sh", "deroger-gate.sh"):
        f = _charger(script_de(ctx, script, nom), MARQUEURS[nom])
        lab = os.path.realpath(ctx.unique("lab-d1-09"))
        os.makedirs(os.path.join(lab, ".planning"))
        f(lab, "contournement", "a\nb c.md", "abc", "outil=x", "seance")
        lignes = lignes_journal(lab)
        mode = os.stat(chemin_journal(lab)).st_mode & 0o777
        if len(lignes) != 1 or not LIGNE_RE.match(lignes[0]) or "chemin=a%0Ab%20c.md" not in lignes[0] or "par=outil%3Dx" not in lignes[0] or mode != 0o600:
            fautes.append("%s : UNE ligne encodée (chemin=a%%0Ab%%20c.md, par=outil%%3Dx, mode 0600) attendue — obtenu %s mode=%o" % (nom, lignes, mode))
        ailleurs = os.path.join(lab, "ailleurs.log")
        ecrire(ailleurs, "")
        os.unlink(chemin_journal(lab))
        os.symlink(ailleurs, chemin_journal(lab))
        f(lab, "reference", ".planning/STATE.md", "abc", "p", "seance")
        if os.path.getsize(ailleurs) != 0:
            fautes.append("%s : journal en lien symbolique : aucune ligne écrite à travers le lien attendue" % nom)
        os.unlink(chemin_journal(lab))
        os.makedirs(chemin_journal(lab))
        f(lab, "reference", ".planning/STATE.md", "abc", "p", "seance")
        os.rmdir(chemin_journal(lab))
        f(os.path.join(lab, "inexistant"), "reference", ".planning/STATE.md", "abc", "p", "seance")
        if os.path.exists(os.path.join(lab, "inexistant")):
            fautes.append("%s : racine inexistante : rien créé attendu" % nom)
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "inscrire_surveillance et _jeton_journal ast-identiques dans les quatre scripts ; chaque copie : une ligne encodée pour un chemin à saut de ligne (0600), "
                          "aucune ligne ni exception pour un journal en lien ou en dossier, ni pour une racine absente")


# =================================================================================================
# R-D1-10 à R-D1-14 : réconciliation au SessionStart, signal, CwdChanged, fail-open, fenêtre de lecture
# =================================================================================================
def contexte_de(out):
    """`additionalContext` du SessionStart de la sortie, ou None."""
    doc = lire_objet(out)
    if not isinstance(doc, dict):
        return None
    corps = doc.get("hookSpecificOutput")
    return corps.get("additionalContext") if isinstance(corps, dict) else None


def controle_d1_10(ctx, script):
    """Références posées au SessionStart ; CLOTURE.md d'une unité ouverte créé « hors séance » par un script de test ; SessionStart -> UNE ligne
    `contournement` (source=reconciliation, sha256 du contenu créé), un `additionalContext` qui porte le signal D1 et le chemin, une ligne `signal` posée ;
    un troisième SessionStart sans changement : aucun signal, aucune ligne de plus."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    lab = fabriquer_lab(ctx, "d1-10", ouvertes=("01-u",), closes=())
    rel = ".planning/cycles/01-c/phases/01-u/CLOTURE.md"
    rc, out, err = session(ctx, d, lab)
    if rc != 0 or err or contexte_de(out) is not None:
        return False, "premier SessionStart : références posées, aucun signal attendus — obtenu rc=%d %s" % (rc, court(out))
    contenu = "clôture écrite hors séance\n"
    ecrire(os.path.join(lab, *rel.split("/")), contenu)
    rc, out, err = session(ctx, d, lab)
    fautes = []
    if rc != 0 or err:
        fautes.append("SessionStart de réconciliation : code 0 attendu — obtenu rc=%d %s" % (rc, court(err)))
    ligne = contournements(lab, rel)
    if len(ligne) != 1 or ligne[0]["source"] != "reconciliation" or ligne[0]["sha"] != sha(contenu.encode("utf-8")):
        fautes.append("UNE ligne contournement (source=reconciliation, sha256 du contenu créé) attendue — obtenu %s" % [(l["source"], l["sha"][:12]) for l in ligne])
    signal = contexte_de(out)
    if not isinstance(signal, str) or not signal.startswith("[planning-core] D1 : 1 écriture(s) non expliquée(s)") or rel not in signal or "surveillance.log" not in signal:
        fautes.append("additionalContext : le signal D1 qui nomme le chemin attendu — obtenu %r" % (signal,))
    if len(lignes_de(lab, "signal")) != 1:
        fautes.append("UNE ligne signal attendue — obtenu %d" % len(lignes_de(lab, "signal")))
    avant = len(lignes_journal(lab))
    rc, out, err = session(ctx, d, lab)
    if rc != 0 or contexte_de(out) is not None or len(lignes_journal(lab)) != avant or len(lignes_de(lab, "signal")) != 1:
        fautes.append("troisième SessionStart sans changement : aucun signal, aucune ligne de plus attendus — obtenu %r, %d ligne(s) de plus, %d signal(aux)"
                      % (contexte_de(out), len(lignes_journal(lab)) - avant, len(lignes_de(lab, "signal"))))
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "CLOTURE.md créé hors séance : au SessionStart, un contournement (source=reconciliation) et le signal D1 avec le chemin, une ligne signal posée ; "
                          "troisième SessionStart sans changement : aucun signal")


def fonction_du_hook(ctx, script, nom):
    """Fonction `nom` du corps Python du hook DU DOSSIER jugé (réel ou mutant), exécutée seule dans un espace de noms jetable (le seul module fourni est
    `unicodedata` : `cle_recence` départage sur la forme NFC du nom, A1-readdir, fix-46-a tour 2) ; None si elle n'existe pas."""
    hook = os.path.join(_dossier(ctx, script), "planning-hook.sh")
    for noeud in ast.parse(corps_python(open(hook, encoding="utf-8").read())).body:
        if isinstance(noeud, ast.FunctionDef) and noeud.name == nom:
            espace = {"unicodedata": unicodedata}
            exec(compile(ast.Module(body=[noeud], type_ignores=[]), hook, "exec"), espace)
            return espace[nom]
    return None


def controle_d1_16(ctx, script):
    """D1 surveille les unités non closes les PLUS RÉCENTES d'abord (A9, fix-46-a) : phases `01-ancienne` à `40-ancienne` et `41-active` -> au SessionStart S1 les quatre
    fichiers de `41-active` sont dans `watchPaths`, aucun de `01-ancienne`, 128 chemins, signal de borne présent, aucun chemin absolu dans l'additionalContext ; S2 sans
    changement -> aucun signal de borne, aucune ligne `borne` ni `signal` de plus ; PLAN.md de `41-active` réécrit hors moteur et phase `42-nouvelle` créée -> S3 : un
    contournement `source=reconciliation` pour ce PLAN.md (et, A5, un `contournement` puis une `reference` pour le PLAN.md de la phase neuve), une seconde ligne `borne`, signal de borne de nouveau, fichiers de `42-nouvelle` surveillés ; `cle_recence`
    (chargée du hook jugé) trie `01-a`, `100-a`, `99-z`, `010-b`, `02-a` en `100-a`, `99-z`, `010-b`, `02-a`, `01-a`."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    ouvertes = tuple("%02d-ancienne" % i for i in range(1, 41)) + ("41-active",)
    lab = fabriquer_lab(ctx, "d1-16", ouvertes=ouvertes, closes=())
    phases = os.path.join(lab, ".planning", "cycles", "01-c", "phases")
    fautes = []
    rc, out, err = session(ctx, d, lab)
    chemins, doc = watch_paths(out)
    if rc != 0 or err or chemins is None:
        return False, "S1 : code 0 et watchPaths attendus — obtenu rc=%d %s" % (rc, court(out))
    actifs = [os.path.join(phases, "41-active", nom) for nom in UNITE]
    if [c for c in actifs if c not in chemins] or any("01-ancienne" in c for c in chemins) or len(chemins) != 128:
        fautes.append("S1 : les quatre fichiers de 41-active surveillés, aucun de 01-ancienne, 128 chemins attendus — obtenu %d chemin(s), 41-active : %d/4, 01-ancienne : %d" % (
            len(chemins), len([c for c in actifs if c in chemins]), len([c for c in chemins if "01-ancienne" in c])))
    signal = contexte_de(out)
    if not isinstance(signal, str) or "[planning-core] D1 : surveillance bornée" not in signal or "BORNE_WATCHPATHS" not in signal or lab in signal:
        fautes.append("S1 : le signal de borne sans chemin absolu attendu dans additionalContext — obtenu %r" % (signal,))
    comptes1 = (len(lignes_de(lab, "borne")), len(lignes_de(lab, "signal")))
    if comptes1 != (1, 1):
        fautes.append("S1 : UNE ligne borne et UNE ligne signal attendues — obtenu %s" % (comptes1,))
    # S2 : aucun changement
    avant = len(lignes_journal(lab))
    rc, out, err = session(ctx, d, lab)
    signal = contexte_de(out)
    if rc != 0 or (isinstance(signal, str) and "surveillance bornée" in signal) or len(lignes_journal(lab)) != avant or (len(lignes_de(lab, "borne")), len(lignes_de(lab, "signal"))) != comptes1:
        fautes.append("S2 : sans changement, aucun signal de borne et aucune ligne borne ni signal de plus attendus — obtenu %r, %d ligne(s) de plus, %d borne(s), %d signal(aux)" % (
            signal, len(lignes_journal(lab)) - avant, len(lignes_de(lab, "borne")), len(lignes_de(lab, "signal"))))
    # S3 : PLAN.md de 41-active réécrit hors moteur, phase 42-nouvelle créée
    plan_actif = ".planning/cycles/01-c/phases/41-active/PLAN.md"
    ecrire(os.path.join(lab, *plan_actif.split("/")), "---\necrit: []\n---\nplan réécrit hors moteur\n")
    ecrire(os.path.join(phases, "42-nouvelle", "PLAN.md"), "---\necrit: []\n---\nplan de 42-nouvelle\n")
    rc, out, err = session(ctx, d, lab)
    chemins3, _doc3 = watch_paths(out)
    if rc != 0 or chemins3 is None:
        return False, "S3 : code 0 et watchPaths attendus — obtenu rc=%d %s" % (rc, court(out))
    ligne = contournements(lab, plan_actif)
    if len(ligne) != 1 or ligne[0]["source"] != "reconciliation":
        fautes.append("S3 : UN contournement (source=reconciliation) pour le PLAN.md de 41-active attendu — obtenu %s" % [(l["source"]) for l in ligne])
    if len(lignes_de(lab, "borne")) != 2:
        fautes.append("S3 : une seconde ligne borne (la liste a changé) attendue — obtenu %d" % len(lignes_de(lab, "borne")))
    # attendu changé par A5 (P461-D-05) : le PLAN.md de la phase neuve 42-nouvelle est la première observation d'un fichier d'unité dans un lab dont le journal existe, que rien
    # n'explique -> `contournement` puis `reference` (avant A5 : `reference` seule) ; le contrôle ne le disait pas, il compte désormais cette ligne
    plan_nouveau = ".planning/cycles/01-c/phases/42-nouvelle/PLAN.md"
    genres_nouveau = [e["genre"] for e in entrees_journal(lab) if e["chemin"] == plan_nouveau]
    if genres_nouveau != ["contournement", "reference"]:
        fautes.append("S3 : le PLAN.md de 42-nouvelle (première observation, journal existant, A5) : `contournement` puis `reference` attendus — obtenu %s" % genres_nouveau)
    signal = contexte_de(out)
    if not isinstance(signal, str) or "surveillance bornée" not in signal:
        fautes.append("S3 : le signal de borne de nouveau attendu — obtenu %r" % (signal,))
    if [c for c in (os.path.join(phases, "42-nouvelle", nom) for nom in UNITE) if c not in chemins3]:
        fautes.append("S3 : les quatre fichiers de 42-nouvelle surveillés attendus")
    # l'ordre déclaré par le nom
    cle = fonction_du_hook(ctx, script, "cle_recence")
    if cle is None:
        fautes.append("cle_recence absente du hook : l'ordre de récence n'est pas déclaré")
    else:
        trie = sorted(["01-a", "100-a", "99-z", "010-b", "02-a"], key=cle, reverse=True)
        if trie != ["100-a", "99-z", "010-b", "02-a", "01-a"]:
            fautes.append("cle_recence trie 01-a, 100-a, 99-z, 010-b, 02-a en %s (attendu 100-a, 99-z, 010-b, 02-a, 01-a)" % trie)
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "41 phases ouvertes : les quatre fichiers de 41-active sont surveillés (aucun de 01-ancienne), signal de borne sans chemin absolu ; S2 sans changement : rien de plus ; "
                          "S3 (PLAN.md réécrit, phase 42 créée) : un contournement pour le PLAN.md réécrit et, A5, un contournement puis une référence pour celui de 42-nouvelle, une seconde ligne borne, le signal de nouveau, 42-nouvelle surveillée ; cle_recence : 100-a, 99-z, 010-b, 02-a, 01-a")


def copie_plafond(ctx, dossier, valeur):
    """Copie `observe` du hook du dossier jugé dont BORNE_OCTETS_RECONCILIATION vaut `valeur` (la ligne `# d1-plafond-reconciliation`, comptée exactement une fois)."""
    texte = observe_partout(open(os.path.join(dossier, "planning-hook.sh"), encoding="utf-8").read())
    lignes = [l for l in texte.split("\n") if "# d1-plafond-reconciliation" in l]
    if len(lignes) != 1 or not lignes[0].startswith("BORNE_OCTETS_RECONCILIATION = "):
        raise RuntimeError("la ligne `BORNE_OCTETS_RECONCILIATION = … # d1-plafond-reconciliation` est attendue exactement une fois (%d trouvée(s))" % len(lignes))
    texte = texte.replace(lignes[0], "BORNE_OCTETS_RECONCILIATION = %d  # d1-plafond-reconciliation" % valeur)
    d = ctx.unique("plafond")
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "planning-hook.sh"), "w", encoding="utf-8") as fh:
        fh.write(texte)
    os.chmod(os.path.join(d, "planning-hook.sh"), 0o755)
    return d


def controle_d1_17(ctx, script):
    """La réconciliation plafonne les octets hachés (A9, fix-46-a) : copie observe dont BORNE_OCTETS_RECONCILIATION vaut 4096 ; STATE.md et INDEX.md de 3000 octets ->
    référence posée pour STATE.md, AUCUNE ligne pour INDEX.md, une ligne `borne`, additionalContext qui nomme « BORNE_OCTETS_RECONCILIATION » et « .planning/INDEX.md » ;
    second SessionStart identique -> rien de plus ; copie observe ORDINAIRE : `cloture.log` creux de BORNE_OCTETS_LIVRABLES + 1 octets -> aucune ligne pour lui, une ligne
    `borne`, un signal qui le nomme (durée affichée)."""
    dossier_jugé = _dossier(ctx, script)
    fautes = []
    try:
        d = copie_plafond(ctx, dossier_jugé, 4096)
    except RuntimeError as exc:
        return False, str(exc)
    lab = fabriquer_lab(ctx, "d1-17", ouvertes=(), closes=())
    for nom in ("STATE.md", "INDEX.md"):
        ecrire(os.path.join(lab, ".planning", nom), "x" * 2999 + "\n")
    rc, out, err = session(ctx, d, lab)
    if rc != 0 or err:
        return False, "SessionStart (plafond de 4096 octets) : code 0 attendu — obtenu rc=%d %s" % (rc, court(err))
    if len(lignes_de(lab, "reference", ".planning/STATE.md")) != 1 or lignes_de(lab, "reference", ".planning/INDEX.md") or [e for e in entrees_journal(lab) if e["chemin"] == ".planning/INDEX.md"]:
        fautes.append("plafond de 4096 octets : une référence pour STATE.md et AUCUNE ligne pour INDEX.md attendues — obtenu STATE %d, INDEX %d" % (
            len(lignes_de(lab, "reference", ".planning/STATE.md")), len([e for e in entrees_journal(lab) if e["chemin"] == ".planning/INDEX.md"])))
    signal = contexte_de(out)
    if len(lignes_de(lab, "borne")) != 1 or not isinstance(signal, str) or "BORNE_OCTETS_RECONCILIATION" not in signal or ".planning/INDEX.md" not in signal:
        fautes.append("plafond de 4096 octets : UNE ligne borne et un signal qui nomme BORNE_OCTETS_RECONCILIATION et .planning/INDEX.md attendus — obtenu %d borne(s), %r" % (len(lignes_de(lab, "borne")), signal))
    avant = len(lignes_journal(lab))
    rc, out, err = session(ctx, d, lab)
    signal = contexte_de(out)
    if rc != 0 or len(lignes_journal(lab)) != avant or (isinstance(signal, str) and "BORNE_OCTETS_RECONCILIATION" in signal):
        fautes.append("second SessionStart identique : aucune ligne de plus, aucun signal de borne attendus — obtenu %d ligne(s) de plus, %r" % (len(lignes_journal(lab)) - avant, signal))
    # copie ordinaire : un fichier surveillé au-delà de BORNE_OCTETS_LIVRABLES
    trouve = re.search(r"^BORNE_OCTETS_LIVRABLES = ([0-9]+)", open(os.path.join(dossier_jugé, "planning-hook.sh"), encoding="utf-8").read(), flags=re.M)
    borne_octets = int(trouve.group(1)) if trouve else 134217728
    lab2 = fabriquer_lab(ctx, "d1-17-creux", ouvertes=(), closes=())
    with open(os.path.join(lab2, ".planning", "cloture.log"), "wb") as fh:
        fh.truncate(borne_octets + 1)
    debut = time.monotonic()
    rc, out, err = session(ctx, ctx.copie_forcee(dossier_jugé, "observe"), lab2)
    duree = time.monotonic() - debut
    signal = contexte_de(out)
    if rc != 0 or [e for e in entrees_journal(lab2) if e["chemin"] == ".planning/cloture.log" and e["genre"] in ("reference", "contournement")]:
        fautes.append("cloture.log de BORNE_OCTETS_LIVRABLES + 1 octets : aucune ligne de référence ni de contournement attendue — obtenu rc=%d" % rc)
    if len(lignes_de(lab2, "borne")) != 1 or not isinstance(signal, str) or ".planning/cloture.log" not in signal:
        fautes.append("cloture.log hors borne : UNE ligne borne et un signal qui le nomme attendus — obtenu %d borne(s), %r" % (len(lignes_de(lab2, "borne")), signal))
    if script is None:
        print("DUREE d1-17-creux s=%.1f (affichée, jamais assertée)" % duree)
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "plafond de 4096 octets : STATE.md référencé, INDEX.md écarté (aucune ligne), une ligne borne, signal qui nomme BORNE_OCTETS_RECONCILIATION et .planning/INDEX.md, "
                          "second SessionStart sans rien de plus ; cloture.log creux au-delà de BORNE_OCTETS_LIVRABLES : aucune ligne, une ligne borne, signal qui le nomme")


def controle_d1_11(ctx, script):
    """Une écriture du moteur entre deux séances (recalc-planning.sh réécrit STATE.md et INDEX.md) : aucun contournement à la réconciliation, aucun signal."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    lab = fabriquer_lab(ctx, "d1-11", ouvertes=(), closes=())
    rc, out, err = session(ctx, d, lab)
    if rc != 0 or err:
        return False, "premier SessionStart : code 0 attendu — obtenu rc=%d %s" % (rc, court(err))
    rc, out, err = lancer_recalc(ctx, script, lab)
    if rc != 0:
        return False, "recalc-planning.sh : code 0 attendu — obtenu %d %s" % (rc, court(err))
    if not lignes_de(lab, "moteur", ".planning/STATE.md"):
        return False, "recalc-planning.sh : une ligne moteur pour STATE.md attendue"
    rc, out, err = session(ctx, d, lab)
    fautes = []
    if rc != 0 or err or lignes_de(lab, "contournement") or lignes_de(lab, "signal") or contexte_de(out) is not None:
        fautes.append("SessionStart après une écriture du moteur : aucun contournement ni signal attendus — obtenu %d contournement(s), %d signal(aux), contexte %r"
                      % (len(lignes_de(lab, "contournement")), len(lignes_de(lab, "signal")), contexte_de(out)))
    return (not fautes), ("; ".join(fautes[:3]) if fautes else "écriture du moteur entre deux séances : aucun contournement à la réconciliation, aucun signal")


def controle_d1_12(ctx, script):
    """CwdChanged d'un lab adhérent : `watchPaths` au PREMIER niveau ET sous `hookSpecificOutput` (`hookEventName: "CwdChanged"`), la même liste que le
    SessionStart ; FileChanged (fichier changé ou non) : stdout vide, jamais de `watchPaths`."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    lab = fabriquer_lab(ctx, "d1-12")
    rc, out, err = session(ctx, d, lab)
    liste_session, doc = watch_paths(out)
    if liste_session is None:
        return False, doc
    rc, out, err = ctx.lancer(payload_cwd(lab), cwd=lab, dossier=d)
    fautes = []
    doc = lire_objet(out)
    if rc != 0 or err or not isinstance(doc, dict):
        return False, "CwdChanged : un objet JSON, code 0 attendus — obtenu rc=%d %s" % (rc, court(out))
    corps = doc.get("hookSpecificOutput")
    if sorted(doc) != ["hookSpecificOutput", "watchPaths"]:
        fautes.append("CwdChanged : clés de premier niveau hookSpecificOutput et watchPaths seulement attendues — obtenu %s" % sorted(doc))
    if sorted(doc.get("watchPaths") or []) != sorted(liste_session):
        fautes.append("CwdChanged : watchPaths de premier niveau = la liste du SessionStart attendu")
    if not isinstance(corps, dict) or corps.get("hookEventName") != "CwdChanged" or sorted(corps.get("watchPaths") or []) != sorted(liste_session) or sorted(corps) != ["hookEventName", "watchPaths"]:
        fautes.append("CwdChanged : hookSpecificOutput {hookEventName: CwdChanged, watchPaths: la liste} attendu — obtenu %s" % court(json.dumps(corps)))
    state = os.path.join(lab, ".planning", "STATE.md")
    for etat in ("sans changement", "changé hors moteur"):
        if etat != "sans changement":
            ecrire(state, "réécrit hors moteur\n")
        rc, out, err = ctx.lancer(payload_fichier(lab, state), cwd=lab, dossier=d)
        if rc != 0 or out != b"" or err:
            fautes.append("FileChanged (%s) : stdout vide, jamais de watchPaths attendus — obtenu rc=%d %s" % (etat, rc, court(out)))
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "CwdChanged : watchPaths au premier niveau ET sous hookSpecificOutput (hookEventName CwdChanged), la liste du SessionStart ; FileChanged : stdout vide")


MODES_D1 = (("SessionStart", "evt-mode-sessionstart"), ("CwdChanged", "evt-mode-cwdchanged"), ("FileChanged", "evt-mode-filechanged"))
INTERDITS_D1 = ('"deny"', '"block"', "permissionDecision", '"decision"')


def controle_d1_13(ctx, script):
    """Erreur injectée dans chaque mode de D1 (SessionStart, CwdChanged, FileChanged) : stdout vide, stderr vide, code 0, aucun refus ; aucune sortie
    de D1 (SessionStart avec signal, CwdChanged) ne contient `deny`, `block` ni `decision`."""
    base = script
    fautes = []
    for evt, marque in MODES_D1:
        dossier, raison = make_hook_mutant(ctx, "D1-INJ-" + evt, "return None  # " + marque, 'raise RuntimeError("faute injectee")', base=base)
        if dossier is None:
            return False, "mutant d'injection invalide (%s) : %s" % (evt, raison)
        lab = fabriquer_lab(ctx, "d1-13-" + evt.lower())
        etat = os.path.join(lab, ".planning", "STATE.md")
        brut = {"SessionStart": payload_session(lab), "CwdChanged": payload_cwd(lab), "FileChanged": payload_fichier(lab, etat)}[evt]
        rc, out, err = ctx.lancer(brut, cwd=lab, dossier=dossier)
        if rc != 0 or out != b"" or err:
            fautes.append("faute dans le mode %s : stdout vide, stderr vide, code 0 (fail-open, aucun refus) attendus — obtenu rc=%d %s %s" % (evt, rc, court(out), court(err)))
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    lab = fabriquer_lab(ctx, "d1-13-sorties", ouvertes=("01-u",), closes=())
    session(ctx, d, lab)
    ecrire(os.path.join(lab, ".planning", "cycles", "01-c", "phases", "01-u", "CLOTURE.md"), "hors séance\n")
    rc, out_s, err = session(ctx, d, lab)
    rc2, out_c, err2 = ctx.lancer(payload_cwd(lab), cwd=lab, dossier=d)
    if not (contexte_de(out_s) or "").startswith("[planning-core] D1 :") or not out_c:
        fautes.append("témoin : un SessionStart avec signal et un CwdChanged non vides attendus")
    for nom, out in (("SessionStart", out_s), ("CwdChanged", out_c)):
        trouve = [m for m in INTERDITS_D1 if m in out.decode("utf-8", "replace")]
        if trouve:
            fautes.append("la sortie de %s contient %s (D1 ne refuse jamais)" % (nom, trouve))
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "faute injectée dans le mode SessionStart, CwdChanged, puis FileChanged : stdout vide, code 0, aucun refus ; les sorties de D1 ne contiennent ni deny, ni block, ni decision")


LIGNE_REMPLISSAGE = "2026-10-05T00:00:00Z  genre=reference  chemin=.planning/remplissage-%07d.md  sha256=" + "0" * 64 + "  par=planning-hook.sh  source=seance\n"


def journal_de_5_mio(lab, ref_au_debut, chemin=".planning/STATE.md", sha_ref=None):
    """Journal de plus de 5 Mio : une référence ANCIENNE de `chemin` (STATE.md par défaut ; sha `sha_ref`, par défaut celui d'un ancien contenu de STATE.md), au début (hors de la
    fenêtre de lecture des 4 Mio de fin) ou à la fin (dans la fenêtre), et des lignes de remplissage valides pour des chemins hors liste."""
    ref = "2026-10-05T00:00:00Z  genre=reference  chemin=" + chemin + "  sha256=" + (sha_ref or sha(b"ancien contenu de STATE.md")) + "  par=planning-hook.sh  source=seance\n"
    corps = "".join(LIGNE_REMPLISSAGE % i for i in range(29000))
    texte = (ref + corps) if ref_au_debut else (corps + ref)
    ecrire(chemin_journal(lab), texte)
    return os.path.getsize(chemin_journal(lab))


def controle_d1_14(ctx, script):
    """Journal de plus de 5 Mio dont la dernière référence est HORS de la fenêtre de lecture (4 Mio de fin). STATE.md, fichier RACINE (hors de la règle A5) : première observation (une
    référence de plus, aucun contournement, aucun signal, limites (ba) et (bk)) ; jumeau : la même référence DANS la fenêtre -> un contournement. PLAN.md d'une unité ouverte,
    au sha de son contenu ACTUEL (fix-5b H4, revue-5b n°2 ; D1 reste une détection, P461-D-05a, le comportement n'est pas changé) : hors fenêtre, la référence est inconnue, le fichier
    présent n'est expliqué par rien, `contournement` puis `reference` et le signal D1 qui nomme le chemin — un FAUX signal, le fichier n'a pas changé ; jumeau : la même référence dans la
    fenêtre -> aucune ligne pour ce chemin, aucun signal. Coût : un SessionStart sur 128 chemins lit chaque fichier une seule fois (mesure structurelle : nombre de lectures égal au
    nombre de chemins, jamais une borne d'horloge)."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    fautes = []
    lab_a = fabriquer_lab(ctx, "d1-14-hors", ouvertes=(), closes=())
    lab_b = fabriquer_lab(ctx, "d1-14-dans", ouvertes=(), closes=())
    taille_a, taille_b = journal_de_5_mio(lab_a, True), journal_de_5_mio(lab_b, False)
    if min(taille_a, taille_b) < 5 * 1024 * 1024:
        return False, "journal de 5 Mio au moins attendu — obtenu %d et %d octets" % (taille_a, taille_b)
    rc, out, err = session(ctx, d, lab_a)
    ref_a = [e for e in entrees_journal_de_fin(lab_a) if e["chemin"] == ".planning/STATE.md" and e["source"] == "reconciliation"]
    if rc != 0 or err or watch_paths(out)[0] is None:
        fautes.append("SessionStart (référence hors fenêtre) : code 0 et watchPaths attendus — obtenu rc=%d %s" % (rc, court(out)))
    if [e for e in ref_a if e["genre"] == "contournement"] or len([e for e in ref_a if e["genre"] == "reference"]) != 1 or contexte_de(out) is not None:
        fautes.append("référence hors de la fenêtre : première observation (UNE référence, aucun contournement, aucun signal) attendue — obtenu %s" % [(e["genre"]) for e in ref_a])
    rc, out, err = session(ctx, d, lab_b)
    ref_b = [e for e in entrees_journal_de_fin(lab_b) if e["chemin"] == ".planning/STATE.md" and e["source"] == "reconciliation"]
    if [e["genre"] for e in ref_b] != ["contournement", "reference"]:
        fautes.append("jumeau : la même référence dans la fenêtre : contournement puis référence attendus — obtenu %s" % [e["genre"] for e in ref_b])
    # Jumeau d'UNITÉ (fix-5b H4, revue-5b n°2) : la référence du PLAN.md d'une unité ouverte, au sha de son contenu ACTUEL, hors fenêtre -> faux signal (le fichier n'a pas changé)
    rel_plan = ".planning/cycles/01-c/phases/01-u/PLAN.md"
    lab_uh = fabriquer_lab(ctx, "d1-14-unite-hors", ouvertes=("01-u",), closes=())
    lab_ud = fabriquer_lab(ctx, "d1-14-unite-dans", ouvertes=("01-u",), closes=())
    for lab_u, au_debut in ((lab_uh, True), (lab_ud, False)):
        journal_de_5_mio(lab_u, au_debut, rel_plan, sha_du_fichier(os.path.join(lab_u, *rel_plan.split("/"))))
    rc, out, err = session(ctx, d, lab_uh)
    ref_uh = [e["genre"] for e in entrees_journal_de_fin(lab_uh) if e["chemin"] == rel_plan and e["source"] == "reconciliation"]
    signal_uh = contexte_de(out)
    if rc != 0 or err or ref_uh != ["contournement", "reference"] or not isinstance(signal_uh, str) or rel_plan not in signal_uh:
        fautes.append("unité, référence hors de la fenêtre (fichier inchangé) : `contournement` puis `reference` et le signal D1 qui nomme %s attendus (faux signal mesuré) — obtenu rc=%d %s, signal %r" % (
            rel_plan, rc, ref_uh, signal_uh))
    rc, out, err = session(ctx, d, lab_ud)
    ref_ud = [e["genre"] for e in entrees_journal_de_fin(lab_ud) if e["chemin"] == rel_plan and e["source"] == "reconciliation"]
    signal_ud = contexte_de(out)
    if rc != 0 or err or ref_ud or (isinstance(signal_ud, str) and rel_plan in signal_ud):
        fautes.append("jumeau d'unité : la même référence dans la fenêtre : aucune ligne ni signal pour %s attendus — obtenu rc=%d %s, signal %r" % (rel_plan, rc, ref_ud, signal_ud))
    # Coût structurel : une lecture par fichier de la liste
    hook = os.path.join(_dossier(ctx, script), "planning-hook.sh")
    espace = {"__name__": "d1_mesure"}
    exec(compile(corps_python(open(hook, encoding="utf-8").read()), hook, "exec"), espace)
    lab_c = fabriquer_lab(ctx, "d1-14-cout", ouvertes=tuple("%02d-unite" % i for i in range(1, 41)), closes=())
    liste, tronquee = espace["chemins_surveilles"](lab_c)
    for chemin in liste:
        if not os.path.exists(chemin):
            ecrire(chemin, "contenu de " + os.path.basename(chemin) + "\n")
    compteur = {}
    reel = os.open

    def compte(chemin, *args, **kwargs):
        compteur[str(chemin)] = compteur.get(str(chemin), 0) + 1
        return reel(chemin, *args, **kwargs)

    os.open = compte
    try:
        espace["reconcilier"](lab_c, liste, tronquee)
    finally:
        os.open = reel
    lectures = [compteur.get(c, 0) for c in liste]
    if len(liste) != 128 or not tronquee or lectures != [1] * 128:
        fautes.append("128 chemins lus UNE fois chacun attendus — obtenu %d chemin(s), %d lecture(s), maximum %d par chemin" % (len(liste), sum(lectures), max(lectures or [0])))
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "journal de %.1f Mio : STATE.md (fichier racine) référence hors fenêtre = première observation (aucun contournement, aveugle), la même dans la fenêtre = contournement ; "
                          "PLAN.md d'une unité ouverte, référence hors fenêtre au sha actuel = `contournement` puis `reference` et signal (faux signal mesuré), dans la fenêtre = rien ; SessionStart sur 128 "
                          "chemins : 128 lectures, une par chemin" % (taille_a / 1048576.0))


def entrees_journal_de_fin(lab):
    """Les entrées du journal lues sur les derniers 200 Kio (les lignes écrites par la réconciliation)."""
    chemin = chemin_journal(lab)
    taille = os.path.getsize(chemin)
    with open(chemin, "rb") as fh:
        fh.seek(max(0, taille - 200000))
        brut = fh.read().decode("utf-8", "replace").split("\n")
    res = []
    for ligne in brut:
        m = LIGNE_RE.match(ligne)
        if m:
            res.append({"genre": m.group(2), "chemin": urllib.parse.unquote(m.group(3)), "sha": m.group(4), "par": m.group(5), "source": m.group(6)})
    return res


# --- Mutants --------------------------------------------------------------------------------------------------------
def drapeaux_utilisables():
    """Vrai si `chflags uchg` (journal immuable : droits intacts, ouverture en écriture refusée) est disponible ici (macOS, BSD) ; sinon la branche d'ouverture
    de `anomalie_journal` n'a pas de cas portable et le mutant qui la retire est déclaré non applicable."""
    try:
        sonde = tempfile.mkdtemp(prefix="d1-chflags-")
        chemin = os.path.join(sonde, "f")
        ecrire(chemin, "x")
        p = subprocess.run(["chflags", "uchg", chemin], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        if p.returncode == 0:
            subprocess.run(["chflags", "nouchg", chemin], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        shutil.rmtree(sonde, ignore_errors=True)
        return p.returncode == 0
    except (OSError, ValueError):
        return False


def controle_d1_19(ctx, script):
    """(A6, P46 lot B, b3) Le journal de D1 réduit au silence par Bash est SIGNALÉ au SessionStart, sans écrire : lien (vers /dev/null), droits retirés
    (chmod 000), journal immuable (`chflags uchg`, là où il existe), journal absent alors que l'état précédent existe (séance de reprise, ou cache du recalcul).
    Jumeaux : première séance sans journal : aucun signal ; un journal sain : aucun signal ; le signal d'absence n'est pas répété (la séance suivante, le journal
    recréé est sain)."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    fautes, vus = [], []

    def verifier(nom, out, mots):
        signal = contexte_de(out)
        if mots is None:
            if signal is not None:
                fautes.append("%s : aucun signal attendu — obtenu %r" % (nom, signal))
            return
        if not isinstance(signal, str) or not all(m in signal for m in ("[planning-core] D1", "surveillance.log") + mots):
            fautes.append("%s : un signal de D1 qui porte %s attendu — obtenu %r" % (nom, list(mots), signal))
        elif "/" in signal.replace(".planning/surveillance.log", ""):
            fautes.append("%s : aucun chemin absolu dans le signal — obtenu %r" % (nom, signal))

    # A. lien vers /dev/null
    lab = fabriquer_lab(ctx, "d1-19a")
    session(ctx, d, lab)
    os.remove(chemin_journal(lab))
    os.symlink("/dev/null", chemin_journal(lab))
    rc, out, err = session(ctx, d, lab)
    verifier("lien", out, ("régulier",))
    if not os.path.islink(chemin_journal(lab)):
        fautes.append("lien : le journal en lien n'est ni suivi ni remplacé")
    vus.append("lien")
    # B. droits retirés
    lab = fabriquer_lab(ctx, "d1-19b")
    session(ctx, d, lab)
    os.chmod(chemin_journal(lab), 0)
    try:
        rc, out, err = session(ctx, d, lab)
    finally:
        os.chmod(chemin_journal(lab), 0o600)
    verifier("chmod 000", out, ("droits",))
    vus.append("droits")
    # C. absent, séance de reprise ; puis la séance suivante : rien (anti-répétition)
    lab = fabriquer_lab(ctx, "d1-19c")
    session(ctx, d, lab)
    os.remove(chemin_journal(lab))
    rc, out, err = ctx.lancer(payload_session(lab, "resume"), cwd=lab, dossier=d)
    verifier("absent (reprise)", out, ("absent",))
    rc, out, err = ctx.lancer(payload_session(lab, "resume"), cwd=lab, dossier=d)
    verifier("absent : séance suivante", out, None)
    vus.append("absent-reprise")
    # D. absent, trace du recalcul (cache) à `startup`
    lab = fabriquer_lab(ctx, "d1-19d")
    ecrire(os.path.join(lab, ".planning", ".recalc-cache.json"), "{}")
    rc, out, err = session(ctx, d, lab)
    verifier("absent (cache du recalcul)", out, ("absent",))
    vus.append("absent-cache")
    # E. jumeaux : première séance sans journal ni trace ; reprise sur journal sain
    lab = fabriquer_lab(ctx, "d1-19e")
    rc, out, err = session(ctx, d, lab)
    verifier("première séance sans journal", out, None)
    rc, out, err = ctx.lancer(payload_session(lab, "resume"), cwd=lab, dossier=d)
    verifier("reprise sur journal sain", out, None)
    vus.append("jumeaux")
    # F. journal immuable (droits intacts, ouverture en écriture refusée)
    if drapeaux_utilisables():
        lab = fabriquer_lab(ctx, "d1-19f")
        session(ctx, d, lab)
        subprocess.run(["chflags", "uchg", chemin_journal(lab)])
        try:
            rc, out, err = session(ctx, d, lab)
        finally:
            subprocess.run(["chflags", "nouchg", chemin_journal(lab)])
        verifier("journal immuable", out, ("inscriptible",))
        vus.append("immuable")
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "journal en lien, sans droits%s, absent alors que l'état précédent existe (reprise ; cache du recalcul) : un signal D1 qui le nomme, sans chemin absolu, "
                          "rien d'écrit ; jumeaux (première séance sans journal, journal sain, séance suivante) : aucun signal" % (", immuable" if "immuable" in vus else ""))


def ajouter_ligne_journal(lab, genre, rel, empreinte, par):
    """Ajoute à la main UNE ligne au journal de D1, au format d'`inscrire_surveillance` (chemin ASCII : le jeton le laisse tel quel) : une écriture du moteur
    simulée que le hook doit reconnaître comme explication d'un changement."""
    ligne = "%s  genre=%s  chemin=%s  sha256=%s  par=%s  source=-\n" % (time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), genre, rel, empreinte, par)
    with open(chemin_journal(lab), "a", encoding="utf-8") as fh:
        fh.write(ligne)


def controle_d1_21(ctx, script):
    """N-5 (46.1-02, P461-D-05) : un SUMMARY.md posé hors séance dans une unité qui SORT de la liste surveillée (SUMMARY.md présent : l'unité n'est plus « non close »)
    est tracé à la réconciliation. Références posées au SessionStart (SUMMARY.md absent, dans la liste) ; SUMMARY.md écrit hors séance ; SessionStart -> UNE ligne
    `contournement` (source=reconciliation, sha256 du contenu) pour ce chemin, le signal D1 qui le nomme, une liste `watchPaths` qui ne porte plus l'unité (la
    liste reste celle de R-D1-01 : l'extension vit dans la réconciliation) ; un SessionStart de plus : rien. Jumeaux : (a) une ligne `moteur` de même sha -> aucun
    contournement ; (b) plafond d'octets abaissé sous la taille du fichier -> chemin écarté, une ligne `borne` qui le nomme, aucun contournement inventé ; (c) unité
    au nom de DISQUE NFD : la clé du journal reste NFC, le fichier est lu sous son nom de disque."""
    dossier_jugé = _dossier(ctx, script)
    d = ctx.copie_forcee(dossier_jugé, "observe")
    fautes = []
    unite = ".planning/cycles/01-c/phases/01-u"
    rel = unite + "/SUMMARY.md"
    contenu = "bilan posé par Bash hors séance\n"

    def sortie_de_liste(lab, hook, rel_summary, texte):
        """Références posées, SUMMARY.md écrit hors séance, SessionStart de réconciliation : (rc, out, err) de ce dernier."""
        rc0, out0, err0 = session(ctx, hook, lab)
        chemins0, _doc0 = watch_paths(out0)
        if rc0 != 0 or err0 or chemins0 is None or not any(c.endswith(rel_summary) for c in chemins0):
            return None, "premier SessionStart : code 0 et SUMMARY.md encore dans la liste attendus — obtenu rc=%d %s" % (rc0, court(out0))
        ecrire(os.path.join(lab, *rel_summary.split("/")), texte)
        return session(ctx, hook, lab), None

    # Scénario principal
    lab = fabriquer_lab(ctx, "d1-21", ouvertes=("01-u",), closes=())
    res, faute = sortie_de_liste(lab, d, rel, contenu)
    if faute:
        return False, faute
    rc, out, err = res
    if rc != 0 or err:
        fautes.append("SessionStart de réconciliation : code 0 attendu — obtenu rc=%d %s" % (rc, court(err)))
    ligne = contournements(lab, rel)
    if len(ligne) != 1 or ligne[0]["source"] != "reconciliation" or ligne[0]["sha"] != sha(contenu.encode("utf-8")):
        fautes.append("UNE ligne contournement (source=reconciliation, sha256 du contenu posé) attendue pour %s — obtenu %s" % (rel, [(l["source"], l["sha"][:12]) for l in ligne]))
    signal = contexte_de(out)
    if not isinstance(signal, str) or not signal.startswith("[planning-core] D1 : 1 écriture(s) non expliquée(s)") or rel not in signal:
        fautes.append("additionalContext : le signal D1 qui nomme %s attendu — obtenu %r" % (rel, signal))
    chemins, _doc = watch_paths(out)
    if chemins is None or any("01-u" in c for c in chemins):
        fautes.append("watchPaths : l'unité 01-u (SUMMARY.md présent) ne doit plus figurer dans la liste — obtenu %s" % (None if chemins is None else [c for c in chemins if "01-u" in c]))
    avant = len(lignes_journal(lab))
    rc, out, err = session(ctx, d, lab)
    if rc != 0 or contexte_de(out) is not None or len(lignes_journal(lab)) != avant or len(contournements(lab, rel)) != 1:
        fautes.append("SessionStart de plus, sans changement : aucun signal, aucune ligne de plus attendus — obtenu %r, %d ligne(s) de plus" % (contexte_de(out), len(lignes_journal(lab)) - avant))
    # (a) jumeau négatif : le moteur a écrit le fichier (ligne `moteur` de même sha)
    lab_m = fabriquer_lab(ctx, "d1-21-moteur", ouvertes=("01-u",), closes=())
    session(ctx, d, lab_m)
    ecrire(os.path.join(lab_m, *rel.split("/")), contenu)
    ajouter_ligne_journal(lab_m, "moteur", rel, sha(contenu.encode("utf-8")), "poser-verdict.sh")
    rc, out, err = session(ctx, d, lab_m)
    if rc != 0 or contournements(lab_m, rel) or contexte_de(out) is not None:
        fautes.append("jumeau moteur (ligne `moteur` de même sha) : aucun contournement ni signal attendus — obtenu %d contournement(s), %r" % (len(contournements(lab_m, rel)), contexte_de(out)))
    # (b) jumeau de plafond : le chemin N-5 passe par LA garde d'octets de la liste (copie à BORNE_OCTETS_RECONCILIATION = 4096)
    try:
        dp = copie_plafond(ctx, dossier_jugé, 4096)
    except RuntimeError as exc:
        return False, str(exc)
    lab_p = fabriquer_lab(ctx, "d1-21-plafond", ouvertes=("01-u",), closes=())
    res, faute = sortie_de_liste(lab_p, dp, rel, "x" * 4999 + "\n")
    if faute:
        return False, faute
    rc, out, err = res
    signal = contexte_de(out)
    if rc != 0 or contournements(lab_p, rel) or [e for e in entrees_journal(lab_p) if e["chemin"] == rel and e["genre"] == "reference" and e["sha"] != "absent"]:
        fautes.append("jumeau de plafond : le chemin écarté ne reçoit ni contournement ni référence — obtenu %d contournement(s)" % len(contournements(lab_p, rel)))
    if len(lignes_de(lab_p, "borne")) != 1 or not isinstance(signal, str) or "BORNE_OCTETS_RECONCILIATION" not in signal or rel not in signal:
        fautes.append("jumeau de plafond : UNE ligne borne et un signal qui nomme BORNE_OCTETS_RECONCILIATION et %s attendus — obtenu %d borne(s), %r" % (rel, len(lignes_de(lab_p, "borne")), signal))
    # (c) unité au nom de disque NFD : clé du journal NFC, lecture sous le nom du disque
    nfd = unicodedata.normalize("NFD", "01-\u00e9t\u00e9")
    rel_nfc = ".planning/cycles/01-c/phases/" + unicodedata.normalize("NFC", "01-\u00e9t\u00e9") + "/SUMMARY.md"
    lab_n = fabriquer_lab(ctx, "d1-21-nfd", ouvertes=(nfd,), closes=())
    session(ctx, d, lab_n)
    ecrire(os.path.join(lab_n, ".planning", "cycles", "01-c", "phases", nfd, "SUMMARY.md"), contenu)
    rc, out, err = session(ctx, d, lab_n)
    ligne = [e for e in entrees_journal(lab_n) if e["genre"] == "contournement"]
    if rc != 0 or [(e["chemin"], e["source"]) for e in ligne] != [(rel_nfc, "reconciliation")]:
        fautes.append("unité au nom NFD : UN contournement de clé NFC attendu — obtenu rc=%d %s" % (rc, [(e["chemin"], e["source"]) for e in ligne]))
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "SUMMARY.md posé hors séance dans une unité sortie de la liste : un contournement (source=reconciliation) et le signal D1 qui nomme le chemin, watchPaths sans l'unité, "
                          "rien de plus au SessionStart suivant ; jumeaux : ligne moteur de même sha -> rien ; plafond abaissé -> chemin écarté, une ligne borne, aucun contournement ; "
                          "nom de disque NFD -> clé NFC")


def rel_unite(nom_unite, fichier):
    return ".planning/cycles/01-c/phases/%s/%s" % (nom_unite, fichier)


def poser_unite(lab, nom_unite, fichiers, texte="posé hors séance"):
    """Écrit `fichiers` (noms de FICHIERS d'unité) dans l'unité `nom_unite` du lab, sans le moteur ni aucune intention ; rend les chemins relatifs."""
    res = []
    for fichier in fichiers:
        ecrire(os.path.join(lab, *rel_unite(nom_unite, fichier).split("/")), "%s : %s de %s\n" % (texte, fichier, nom_unite))
        res.append(rel_unite(nom_unite, fichier))
    return res


def controle_d1_22(ctx, script):
    """A5 (46.1-02, P461-D-05) : quand le journal existe déjà (au moins une ligne lue AVANT la boucle de réconciliation), la première observation d'un fichier d'UNITÉ
    présent qu'aucune ligne `moteur` (même sha) ni `intention` n'explique est tracée `contournement` PUIS `reference` de même sha (la nouvelle base), et signalée au
    SessionStart. Lab à journal, unité neuve `02-v` (PLAN.md, CLOTURE.md, VERDICT.md posés hors séance, SUMMARY.md absent : une unité qui porte déjà son SUMMARY.md
    n'est pas dans la liste, rien ne l'observe) -> pour chacun des trois, `contournement` puis `reference` de même sha et le signal D1 qui les nomme ; SUMMARY.md absent
    -> `reference` seule (sha `absent`) ; un second SessionStart n'ajoute aucun `contournement`. Jumeaux : (a) lab SANS journal -> `reference` seule partout ; (c) fichier
    RACINE (STATE.md) jamais observé dans un lab à journal -> `reference` seule ; (d) PLAN.md écrit par Write (ligne `intention`) -> `reference` seule ; (e) VERDICT.md
    expliqué par une ligne `moteur` de même sha -> `reference` seule ; (f) au FileChanged d'un fichier d'unité non référencé, journal existant -> `contournement` puis
    `reference` (source=seance), dans cet ordre."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    fautes = []
    # Scénario principal : lab à journal, unité neuve
    lab = fabriquer_lab(ctx, "d1-22", ouvertes=("01-u",), closes=())
    rc, out, err = session(ctx, d, lab)
    if rc != 0 or err or not lignes_journal(lab):
        return False, "premier SessionStart : code 0 et un journal posé attendus — obtenu rc=%d %s" % (rc, court(err))
    trois = poser_unite(lab, "02-v", ("PLAN.md", "CLOTURE.md", "VERDICT.md"))
    rc, out, err = session(ctx, d, lab)
    if rc != 0 or err:
        fautes.append("SessionStart de première observation : code 0 attendu — obtenu rc=%d %s" % (rc, court(err)))
    for rel in trois:
        entrees = [e for e in entrees_journal(lab) if e["chemin"] == rel]
        genres = [(e["genre"], e["source"]) for e in entrees]
        sha_disque = sha_du_fichier(os.path.join(lab, *rel.split("/")))
        if genres != [("contournement", "reconciliation"), ("reference", "reconciliation")] or {e["sha"] for e in entrees} != {sha_disque}:
            fautes.append("%s : `contournement` puis `reference` de même sha (source=reconciliation) attendus — obtenu %s" % (rel, genres))
    signal = contexte_de(out)
    if not isinstance(signal, str) or not signal.startswith("[planning-core] D1 : 3 écriture(s) non expliquée(s)") or any(rel not in signal for rel in trois):
        fautes.append("additionalContext : le signal D1 qui nomme les trois fichiers attendu — obtenu %r" % (signal,))
    absent = [e for e in entrees_journal(lab) if e["chemin"] == rel_unite("02-v", "SUMMARY.md")]
    if [(e["genre"], e["sha"]) for e in absent] != [("reference", "absent")]:
        fautes.append("jumeau (b) SUMMARY.md absent de 02-v : `reference` seule (sha absent) attendue — obtenu %s" % [(e["genre"], e["sha"][:8]) for e in absent])
    avant = len(lignes_journal(lab))
    rc, out, err = session(ctx, d, lab)
    if rc != 0 or contexte_de(out) is not None or len(lignes_journal(lab)) != avant:
        fautes.append("second SessionStart sans changement : aucun contournement, aucun signal attendus — obtenu %r, %d ligne(s) de plus" % (contexte_de(out), len(lignes_journal(lab)) - avant))
    # (a) lab SANS journal : la même unité, posée avant toute séance -> références silencieuses
    lab_a = fabriquer_lab(ctx, "d1-22-sans-journal", ouvertes=("01-u",), closes=())
    poser_unite(lab_a, "02-v", ("PLAN.md", "CLOTURE.md", "VERDICT.md"))
    rc, out, err = session(ctx, d, lab_a)
    if rc != 0 or [e for e in entrees_journal(lab_a) if e["genre"] == "contournement"] or contexte_de(out) is not None or not lignes_de(lab_a, "reference", trois[0]):
        fautes.append("jumeau (a) lab sans journal : `reference` seule, aucun contournement ni signal attendus — obtenu %d contournement(s), %r" % (
            len([e for e in entrees_journal(lab_a) if e["genre"] == "contournement"]), contexte_de(out)))
    # (c) fichier RACINE jamais observé, journal existant
    lab_c = fabriquer_lab(ctx, "d1-22-racine", ouvertes=("01-u",), closes=())
    session(ctx, d, lab_c)
    gardees = [l for l in lignes_journal(lab_c) if "chemin=.planning/STATE.md" not in l]
    ecrire(chemin_journal(lab_c), "\n".join(gardees) + "\n")
    rc, out, err = session(ctx, d, lab_c)
    etat = [e["genre"] for e in entrees_journal(lab_c) if e["chemin"] == ".planning/STATE.md"]
    if rc != 0 or etat != ["reference"] or contexte_de(out) is not None:
        fautes.append("jumeau (c) STATE.md jamais observé, journal existant : `reference` seule, aucun signal attendus — obtenu %s %r" % (etat, contexte_de(out)))
    # (d) PLAN.md écrit par Write (ligne `intention`) ; (e) VERDICT.md expliqué par une ligne `moteur` de même sha
    lab_d = fabriquer_lab(ctx, "d1-22-intention", ouvertes=("01-u",), closes=())
    session(ctx, d, lab_d)
    plan_d = rel_unite("03-w", "PLAN.md")
    rc, out, err = ctx.lancer(payload_ecriture(lab_d, os.path.join(lab_d, *plan_d.split("/"))), cwd=lab_d, dossier=d)
    if rc != 0 or len(lignes_de(lab_d, "intention", plan_d)) != 1:
        return False, "jumeau (d) : le Write de PLAN.md doit laisser UNE ligne intention — obtenu rc=%d %d" % (rc, len(lignes_de(lab_d, "intention", plan_d)))
    poser_unite(lab_d, "03-w", ("PLAN.md",), "écrit par l'outil")
    verdict_d = poser_unite(lab_d, "03-w", ("VERDICT.md",), "écrit par le moteur")[0]
    ajouter_ligne_journal(lab_d, "moteur", verdict_d, sha_du_fichier(os.path.join(lab_d, *verdict_d.split("/"))), "poser-verdict.sh")
    rc, out, err = session(ctx, d, lab_d)
    genres_d = [(rel, [e["genre"] for e in entrees_journal(lab_d) if e["chemin"] == rel and e["genre"] in ("contournement", "reference")]) for rel in (plan_d, verdict_d)]
    if rc != 0 or genres_d != [(plan_d, ["reference"]), (verdict_d, ["reference"])] or contexte_de(out) is not None:
        fautes.append("jumeaux (d) Write et (e) moteur : `reference` seule, aucun signal attendus — obtenu %s %r" % (genres_d, contexte_de(out)))
    # (f) FileChanged d'un fichier d'unité non référencé, journal existant
    lab_f = fabriquer_lab(ctx, "d1-22-filechanged", ouvertes=("01-u",), closes=())
    session(ctx, d, lab_f)
    plan_f = poser_unite(lab_f, "04-x", ("PLAN.md",))[0]
    rc, out, err = changement(ctx, d, lab_f, plan_f)
    entrees_f = [(e["genre"], e["source"]) for e in entrees_journal(lab_f) if e["chemin"] == plan_f]
    if rc != 0 or out != b"" or entrees_f != [("contournement", "seance"), ("reference", "seance")]:
        fautes.append("(f) FileChanged d'un PLAN.md non référencé, journal existant : `contournement` puis `reference` (source=seance) et stdout vide attendus — obtenu rc=%d %s" % (rc, entrees_f))
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "journal existant : PLAN.md, CLOTURE.md et VERDICT.md d'une unité neuve posés hors séance -> chacun `contournement` puis `reference` de même sha, signal D1 qui les nomme, SUMMARY.md absent "
                          "en `reference` seule, second SessionStart sans rien de plus ; jumeaux : lab sans journal, STATE.md, Write (intention), ligne moteur -> `reference` seule ; "
                          "FileChanged : `contournement` puis `reference`")


def lab_sous_depot(ctx, nom, ouvertes=("01-u",)):
    """Lab jetable SOUS DÉPÔT (le dépôt est celui de la suite : identité passée par `-c`, jamais la configuration de l'utilisateur) : fabriqué, commité sur la branche
    `base`. Rend (lab, fonction qui lance un sous-commande du dépôt)."""
    lab = fabriquer_lab(ctx, nom, ouvertes=ouvertes, closes=())
    env = ctx.env({"GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_SYSTEM": os.devnull, "GIT_TERMINAL_PROMPT": "0"})

    def depot(*args):
        p = subprocess.run(["git", "-c", "user.name=suite-d1", "-c", "user.email=suite-d1@example.invalid", "-c", "commit.gpgsign=false", "-c", "core.hooksPath=" + os.devnull]
                           + list(args), cwd=lab, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=120)
        if p.returncode != 0:
            raise RuntimeError("git %s : code %d %s" % (" ".join(args), p.returncode, court(p.stderr)))
        return p.stdout

    depot("init", "-q")
    depot("checkout", "-q", "-b", "base")
    depot("add", "-A")
    depot("commit", "-q", "-m", "base du lab synthétique")
    return lab, depot


def nb_contournements_unite(lab, nom_unite):
    """Chemins distincts de l'unité `nom_unite` portant au moins une ligne `contournement`."""
    prefixe = rel_unite(nom_unite, "")
    return len({e["chemin"] for e in entrees_journal(lab) if e["genre"] == "contournement" and e["chemin"].startswith(prefixe)})


def nb_references_unite(lab, nom_unite):
    """Chemins distincts de l'unité `nom_unite` portant une ligne `reference` d'un sha réel (fichier présent)."""
    prefixe = rel_unite(nom_unite, "")
    return len({e["chemin"] for e in entrees_journal(lab) if e["genre"] == "reference" and e["sha"] != "absent" and e["chemin"].startswith(prefixe)})


def controle_d1_23(ctx, script):
    """Faux signaux d'A5, MESURÉS sur des labs sains synthétiques (46.1-02, P461-D-05a ; jamais un lab réel). Quatre cas, chacun dans un lab à journal : une unité
    créée par `mkdir` + copie de fichiers (attendu : un contournement par fichier présent, faux signal NOMMÉ) ; une unité livrée par git dans un lab sous git (`git checkout`
    d'une branche qui la porte, puis `git merge` d'une autre, la forme d'un `git pull` ; attendu : un contournement par fichier présent, faux signal NOMMÉ) ; une unité écrite
    par Write (intention : zéro) ; une unité dont le VERDICT.md est posé par poser-verdict.sh (moteur : zéro). Imprime `MESURE-FAUX-SIGNAUX-A5 mkdir-copie=<n> git=<n> outil=<n>
    moteur=<n>` et exige outil=0, moteur=0, mkdir-copie et git égaux chacun au nombre de fichiers d'unité présents qu'ils posent, ce nombre valant au moins 1. Imprime aussi, pour
    information (N-5, non assertée), les contournements que fait lever un `git checkout` qui RETIRE une unité déjà référencée. Imprime enfin, pour information (fix-5b H5, non assertée),
    `MESURE-FAUX-SIGNAUX-A5-JOURNAL-MOTEUR premiere-seance=<n>` : les contournements de la première séance d'un lab aux unités déjà posées dont le journal ne porte encore que les lignes
    `moteur` de `recalc-planning.sh` (écriture)."""
    d = ctx.copie_forcee(_dossier(ctx, script), "observe")
    fautes = []
    if shutil.which("git") is None:
        return False, "git est requis pour mesurer le faux signal d'une unité livrée par git (aucune mesure à zéro tenue pour verte)"
    fichiers = ("PLAN.md", "CLOTURE.md", "VERDICT.md")
    # 1. mkdir + copie
    lab = fabriquer_lab(ctx, "d1-23-mkdir", ouvertes=("01-u",), closes=())
    session(ctx, d, lab)
    modele = ctx.unique("modele-unite")
    for fichier in fichiers:
        ecrire(os.path.join(modele, fichier), "copié depuis un modèle : " + fichier + "\n")
    cible = os.path.join(lab, *rel_unite("02-m", "").rstrip("/").split("/"))
    os.makedirs(cible)
    for fichier in fichiers:
        shutil.copy(os.path.join(modele, fichier), os.path.join(cible, fichier))
    session(ctx, d, lab)
    posees_mkdir, mkdir_copie = len(fichiers), nb_contournements_unite(lab, "02-m")
    if nb_references_unite(lab, "02-m") != posees_mkdir:
        fautes.append("mkdir + copie : %d fichiers observés (une référence chacun) attendus — obtenu %d" % (posees_mkdir, nb_references_unite(lab, "02-m")))
    # 2. dépôt git : `git checkout` d'une branche qui porte l'unité, puis `git merge`
    try:
        lab_c, depot_c = lab_sous_depot(ctx, "d1-23-checkout")
        session(ctx, d, lab_c)
        depot_c("checkout", "-q", "-b", "unite")
        poser_unite(lab_c, "02-g", fichiers, "livré par git")
        depot_c("add", "-A")
        depot_c("commit", "-q", "-m", "unité livrée")
        depot_c("checkout", "-q", "base")
        if os.path.exists(os.path.join(lab_c, *rel_unite("02-g", "PLAN.md").split("/"))):
            fautes.append("git checkout base : l'unité devait disparaître de l'arbre")
        depot_c("checkout", "-q", "unite")
        session(ctx, d, lab_c)
        n_checkout = nb_contournements_unite(lab_c, "02-g")
        if nb_references_unite(lab_c, "02-g") != len(fichiers):
            fautes.append("git checkout : %d fichiers observés attendus — obtenu %d" % (len(fichiers), nb_references_unite(lab_c, "02-g")))
        avant = len([e for e in entrees_journal(lab_c) if e["genre"] == "contournement"])
        depot_c("checkout", "-q", "base")
        session(ctx, d, lab_c)
        suppression = len([e for e in entrees_journal(lab_c) if e["genre"] == "contournement"]) - avant
        lab_m, depot_m = lab_sous_depot(ctx, "d1-23-merge")
        session(ctx, d, lab_m)
        depot_m("checkout", "-q", "-b", "fusion")
        poser_unite(lab_m, "03-h", fichiers[:2], "livré par git")
        depot_m("add", "-A")
        depot_m("commit", "-q", "-m", "unité à fusionner")
        depot_m("checkout", "-q", "base")
        depot_m("merge", "-q", "--no-edit", "fusion")
        session(ctx, d, lab_m)
        n_merge = nb_contournements_unite(lab_m, "03-h")
        if nb_references_unite(lab_m, "03-h") != 2:
            fautes.append("git merge : 2 fichiers observés attendus — obtenu %d" % nb_references_unite(lab_m, "03-h"))
    except (RuntimeError, OSError, subprocess.SubprocessError) as exc:
        return False, "lab synthétique sous git : %s" % exc
    posees_git, git_n = len(fichiers) + 2, n_checkout + n_merge
    # 3. outil : Write de PLAN.md, CLOTURE.md, VERDICT.md par le hook (une intention chacun), puis écriture des fichiers
    lab_o = fabriquer_lab(ctx, "d1-23-outil", ouvertes=("01-u",), closes=())
    session(ctx, d, lab_o)
    for fichier in fichiers:
        ctx.lancer(payload_ecriture(lab_o, os.path.join(lab_o, *rel_unite("02-o", fichier).split("/"))), cwd=lab_o, dossier=d)
    poser_unite(lab_o, "02-o", fichiers, "écrit par l'outil")
    session(ctx, d, lab_o)
    outil = nb_contournements_unite(lab_o, "02-o")
    if nb_references_unite(lab_o, "02-o") != len(fichiers):
        fautes.append("outil : %d fichiers observés attendus — obtenu %d" % (len(fichiers), nb_references_unite(lab_o, "02-o")))
    # 4. moteur : PLAN.md par Write, puis VERDICT.md posé par poser-verdict.sh
    lab_v = fabriquer_lab(ctx, "d1-23-moteur", ouvertes=("01-u",), closes=())
    session(ctx, d, lab_v)
    ctx.lancer(payload_ecriture(lab_v, os.path.join(lab_v, *rel_unite("02-p", "PLAN.md").split("/"))), cwd=lab_v, dossier=d)
    ecrire(os.path.join(lab_v, *rel_unite("02-p", "PLAN.md").split("/")), "---\necrit: [livrables/rapport.md]\n---\nplan écrit par l'outil\n")
    ecrire(os.path.join(lab_v, "livrables", "rapport.md"), "livrable\n")
    rc, out, err = lancer_script(ctx, [script_de(ctx, script, "poser-verdict.sh"), "--unite=" + os.path.join(lab_v, *rel_unite("02-p", "").rstrip("/").split("/")), "--juge=juge-test",
                                       "--tentative=1", "--score=ok", "--constat=critere::passé"], lab_v)
    if rc != 0:
        return False, "poser-verdict.sh : code 0 attendu — obtenu %d %s" % (rc, court(err))
    session(ctx, d, lab_v)
    moteur = nb_contournements_unite(lab_v, "02-p")
    if nb_references_unite(lab_v, "02-p") != 2:
        fautes.append("moteur : 2 fichiers observés (PLAN.md, VERDICT.md) attendus — obtenu %d" % nb_references_unite(lab_v, "02-p"))
    # 5. journal fait de lignes `moteur` (fix-5b H5) : `recalc-planning.sh` (écriture) inscrit ses lignes `moteur` AVANT le premier SessionStart d'un lab aux unités déjà posées ;
    # `journal_existant` compte toute ligne lue, `moteur` comprise, donc la première séance lève A5 sur chaque fichier d'unité présent (mesure d'information, non assertée)
    lab_j = fabriquer_lab(ctx, "d1-23-journal-moteur", ouvertes=("01-u", "02-v"), closes=())
    rc_r, _out_r, err_r = lancer_recalc(ctx, script, lab_j)
    lignes_moteur = len(lignes_de(lab_j, "moteur")) if rc_r == 0 else 0
    if rc_r != 0 or lignes_moteur < 1:
        return False, "journal de lignes `moteur` : recalc-planning.sh (écriture) code 0 et au moins une ligne `moteur` avant la première séance attendus — obtenu rc=%d, %d ligne(s) %s" % (
            rc_r, lignes_moteur, court(err_r))
    session(ctx, d, lab_j)
    journal_moteur = len({e["chemin"] for e in entrees_journal(lab_j) if e["genre"] == "contournement"})
    if script is None:
        print("MESURE-FAUX-SIGNAUX-A5 mkdir-copie=%d git=%d outil=%d moteur=%d" % (mkdir_copie, git_n, outil, moteur))
        print("MESURE-FAUX-SIGNAUX-A5-JOURNAL-MOTEUR premiere-seance=%d (information : un journal fait des seules lignes `moteur` de %d ligne(s) du recalcul compte pour « existant » ; "
              "chaque fichier d'unité présent de la première séance lève un contournement, non asserté)" % (journal_moteur, lignes_moteur))
        print("MESURE-FAUX-SIGNAUX-N5 suppression-git=%d (information : un retrait d'unité par git fait lever un contournement par fichier référencé, non asserté)" % suppression)
    if outil != 0:
        fautes.append("unité écrite par Write : outil=0 attendu — obtenu %d" % outil)
    if moteur != 0:
        fautes.append("VERDICT.md posé par poser-verdict.sh : moteur=0 attendu — obtenu %d" % moteur)
    if posees_mkdir < 1 or mkdir_copie != posees_mkdir:
        fautes.append("mkdir + copie : un contournement par fichier présent posé (%d, au moins 1) attendu — obtenu %d" % (posees_mkdir, mkdir_copie))
    if posees_git < 1 or git_n != posees_git:
        fautes.append("git (checkout + merge) : un contournement par fichier présent posé (%d, au moins 1) attendu — obtenu %d" % (posees_git, git_n))
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "lab sain synthétique : mkdir-copie=%d git=%d (un contournement par fichier d'unité présent posé : faux signaux attendus, nommés), outil=%d moteur=%d" % (mkdir_copie, git_n, outil, moteur))


def controle_d1_25(ctx, script):
    """H3 (fix-5b, revue-5b n°1, P461-D-05) : N-5 ne hache JAMAIS un fichier dont la forme résolue diffère de la clé du journal. Lab dont l'unité `01-u` est référencée au journal (UNE
    `reference` de sha connu pour son SUMMARY.md) puis REMPLACÉE par un lien vers un dossier HORS du lab qui porte un SUMMARY.md d'un autre contenu (le dossier d'unité en lien n'entre pas dans
    la liste surveillée : seule N-5 le verrait). (i) SessionStart par la commande enregistrée : aucune ligne du journal pour cette clé en plus de la référence posée, aucun contournement, aucun
    signal qui la nomme, le sha du fichier extérieur absent du journal ; (ii) en processus, espion d'os.open autour de `reconcilier` : le SUMMARY.md du dossier extérieur n'est jamais ouvert."""
    dossier_juge = _dossier(ctx, script)
    d = ctx.copie_forcee(dossier_juge, "observe")
    fautes = []
    rel = ".planning/cycles/01-c/phases/01-u/SUMMARY.md"

    def lab_en_lien(nom):
        lab = fabriquer_lab(ctx, nom, ouvertes=("01-u",), closes=())
        session(ctx, d, lab)
        ajouter_ligne_journal(lab, "reference", rel, sha(b"ancien contenu de 01-u/SUMMARY.md\n"), "planning-hook.sh")
        dehors = ctx.unique(nom + "-dehors")
        ecrire(os.path.join(dehors, "SUMMARY.md"), "contenu d'un autre dossier, hors du lab\n")
        unite = os.path.join(lab, ".planning", "cycles", "01-c", "phases", "01-u")
        shutil.rmtree(unite)
        os.symlink(dehors, unite)
        return lab, dehors

    # (i) par la commande enregistrée
    lab, dehors = lab_en_lien("d1-25")
    avant = [e for e in entrees_journal(lab) if e["chemin"] == rel]
    rc, out, err = session(ctx, d, lab)
    apres = [e for e in entrees_journal(lab) if e["chemin"] == rel]
    sha_dehors = sha(open(os.path.join(dehors, "SUMMARY.md"), "rb").read())
    signal = contexte_de(out)
    if rc != 0 or err:
        fautes.append("SessionStart : code 0 et stderr vide attendus — obtenu rc=%d %s" % (rc, court(err)))
    if len(apres) != len(avant) or contournements(lab, rel) or any(e["sha"] == sha_dehors for e in entrees_journal(lab)):
        fautes.append("dossier d'unité en lien hors du lab : aucune ligne de plus pour %s (ni contournement, ni sha du fichier extérieur) attendue — obtenu %d ligne(s) de plus, contournements %s" % (
            rel, len(apres) - len(avant), [(e["source"], e["sha"][:12]) for e in contournements(lab, rel)]))
    if isinstance(signal, str) and rel in signal:
        fautes.append("aucun signal D1 ne doit nommer %s — obtenu %r" % (rel, signal))
    # (ii) en processus : le fichier extérieur n'est jamais ouvert
    lab_p, dehors_p = lab_en_lien("d1-25-processus")
    hook = os.path.join(dossier_juge, "planning-hook.sh")
    espace = {"__name__": "d1_h3"}
    exec(compile(corps_python(open(hook, encoding="utf-8").read()), hook, "exec"), espace)
    liste, tronquee = espace["chemins_surveilles"](lab_p)
    ouverts, reel = [], os.open

    def espion(chemin, *args, **kwargs):
        ouverts.append(str(chemin))
        return reel(chemin, *args, **kwargs)

    os.open = espion
    try:
        espace["reconcilier"](lab_p, liste, tronquee)
    finally:
        os.open = reel
    cible = os.path.join(dehors_p, "SUMMARY.md")
    ouverts_cible = [c for c in ouverts if c in (cible, os.path.join(lab_p, *rel.split("/")))]
    if ouverts_cible:
        fautes.append("espion d'os.open : le SUMMARY.md du dossier extérieur ne doit jamais être ouvert — obtenu %s" % ouverts_cible)
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "dossier d'unité remplacé par un lien vers un dossier hors du lab : aucune ligne de plus au journal pour %s (aucun contournement, aucun signal, sha extérieur absent), "
                          "et le SUMMARY.md extérieur n'est jamais ouvert" % rel)


class EspionES(Exception):
    """Levée par l'espion d'E/S de R-D1-24 à la première E/S sur autre chose que la racine du lab."""


def espionner_es(espace, lab, cles, arreter):
    """H1 (fix-5b) : appelle `chemins_references_hors_liste(lab, {clé: []}, [])` du corps Python chargé dans `espace`, en remplaçant PENDANT l'appel seulement os.listdir, os.scandir,
    os.lstat, os.stat et os.open par des enregistreurs (os.path.realpath, exists, lexists passent par eux). Rend (E/S vues sur autre chose que la racine du lab : liste de (appel, chemin),
    résultat ou None). `arreter` : la première E/S hors racine lève EspionES — une clé hostile de 130 000 composants irait jusqu'au bout en quelques secondes ; l'arrêt la montre sans l'attendre."""
    noms = ("listdir", "scandir", "lstat", "stat", "open")
    reels = {nom: getattr(os, nom) for nom in noms}
    vues = []

    def fabrique(nom):
        def espion(chemin=".", *args, **kwargs):
            cible = chemin if isinstance(chemin, str) else repr(chemin)
            if cible != lab:
                vues.append((nom, cible))
                if arreter:
                    raise EspionES(nom)
            return reels[nom](chemin, *args, **kwargs)
        return espion

    for nom in noms:
        setattr(os, nom, fabrique(nom))
    try:
        res = espace["chemins_references_hors_liste"](lab, {cle: [] for cle in cles}, [])
    except EspionES:
        res = None
    finally:
        for nom in noms:
            setattr(os, nom, reels[nom])
    return vues, res


def controle_d1_24(ctx, script):
    """H1 (fix-5b, audit-5b F-1, P461-D-05) : une clé du journal de D1 qui n'a pas la forme d'un chemin d'unité est écartée AVANT toute E/S disque, et le SessionStart n'en dépend plus.
    (i) Espion structurel, sans horloge : `chemins_references_hors_liste` appelée sur chaque clé hostile (130 000 composants, `..` vers un vrai dossier hors du lab, `.` et composant vide,
    7 composants, nom d'unité hors NOM_UNITE, composant de 5 000 caractères conforme à NOM_UNITE) ne fait AUCUNE E/S (listdir, scandir, lstat, stat, open) hors la racine du lab ; une clé
    conforme d'une unité réelle (témoin) en fait et rend son chemin (l'espion n'est pas aveugle). (ii) Bout en bout : journal portant la ligne de 130 000 composants et la ligne `..` ->
    SessionStart par la commande enregistrée : code 0, stderr vide, `watchPaths` (avant : l'échéance du cœur tombait, code 73, stdout vide)."""
    dossier_juge = _dossier(ctx, script)
    d = ctx.copie_forcee(dossier_juge, "observe")
    hook = os.path.join(dossier_juge, "planning-hook.sh")
    espace = {"__name__": "d1_espion"}
    exec(compile(corps_python(open(hook, encoding="utf-8").read()), hook, "exec"), espace)
    fautes = []
    lab = fabriquer_lab(ctx, "d1-24", ouvertes=("01-u",), closes=())
    ecrire(os.path.join(lab, ".planning", "cycles", "01-c", "phases", "01-u", "SUMMARY.md"), "bilan de 01-u\n")
    dehors = ctx.unique("d1-24-dehors")
    ecrire(os.path.join(dehors, "SUMMARY.md"), "hors du lab\n")
    base = ".planning/cycles/01-c/phases/"
    hostiles = [
        ("130 000 composants", "a/" * 130000 + "SUMMARY.md"),
        ("`..` vers un dossier hors du lab", ".planning/../../" + os.path.basename(dehors) + "/SUMMARY.md"),
        ("composant `.`", ".planning/cycles/./phases/01-u/SUMMARY.md"),
        ("composant vide", ".planning/cycles//phases/01-u/SUMMARY.md"),
        ("7 composants", base + "01-u/plans/SUMMARY.md"),
        ("nom d'unité hors NOM_UNITE", base + "zz-u/SUMMARY.md"),
        ("composant de 5 000 caractères conforme à NOM_UNITE", base + "01-" + "u" * 5000 + "/SUMMARY.md"),
    ]
    for libelle, cle in hostiles:
        vues, _res = espionner_es(espace, lab, [cle], True)
        if vues:
            fautes.append("clé à %s : aucune E/S avant la validation de sa forme attendue — obtenu %s(%s)" % (libelle, vues[0][0], court(vues[0][1], 90)))
    cle_temoin = base + "01-u/SUMMARY.md"
    attendu_temoin = os.path.join(lab, *cle_temoin.split("/"))
    vues_t, res_t = espionner_es(espace, lab, [cle_temoin], False)
    if res_t != [attendu_temoin] or not any(chemin.endswith("01-u") for _appel, chemin in vues_t):
        fautes.append("clé témoin (unité réelle) : son chemin rendu et des E/S vues sur l'unité attendus (jamais un vert à vide) — obtenu %s, %d E/S" % (res_t, len(vues_t)))
    # (ii) bout en bout : la ligne géante et la ligne `..` dans le journal
    lab_e = fabriquer_lab(ctx, "d1-24-bout", ouvertes=("01-u",), closes=())
    modele = "2026-10-13T00:00:00Z  genre=reference  chemin=%s  sha256=%s  par=planning-hook.sh  source=reconciliation\n"
    ecrire(chemin_journal(lab_e), (modele % (base + "01-u/PLAN.md", "a" * 64)) + (modele % (hostiles[0][1], "b" * 64)) + (modele % (hostiles[1][1], "c" * 64)))
    rc, out, err = session(ctx, d, lab_e)
    chemins, _doc = watch_paths(out)
    if rc != 0 or err or chemins is None or not any(c.endswith("01-u/PLAN.md") for c in chemins):
        fautes.append("SessionStart sur un journal à ligne de 130 000 composants et ligne `..` : code 0, stderr vide et watchPaths attendus — obtenu rc=%d, stdout %s, stderr %s" % (rc, court(out, 80) or "vide", court(err, 80) or "vide"))
    return (not fautes), ("; ".join(fautes[:3]) if fautes else
                          "%d clés hostiles (130 000 composants, `..`, `.`, composant vide, 7 composants, nom hors NOM_UNITE, composant de 5 000 caractères) : aucune E/S avant la validation de la forme ; "
                          "clé témoin : %d E/S vues et son chemin rendu ; SessionStart sur un journal à ligne de 130 000 composants et ligne `..` : code 0, stderr vide, watchPaths" % (len(hostiles), len(vues_t)))


def original_de(ctx, ident, controle):
    """Résultat d'un contrôle sur le script réel, calculé une seule fois (les sections et les mutants lisent la même exécution)."""
    if ident not in ctx.originaux:
        ctx.originaux[ident] = controle(ctx, None)
    return ctx.originaux[ident]


def tuer(ctx, ident, motif, remplacement, id_controle, controle, script="planning-hook.sh"):
    """Preuve d'opposabilité : le contrôle passe sur l'original, le témoin est inchangé sous le mutant, le contrôle rougit sous le mutant. `script` : le script
    du moteur que le mutant réécrit (le hook par défaut)."""
    if script == "planning-hook.sh":
        dossier, raison = make_hook_mutant(ctx, ident, motif, remplacement)
    else:
        dossier, raison = make_scripts_mutant(ctx, ident, script, motif, remplacement)
    if dossier is None:
        komut(ident, "mutant du cœur valide (texte distinct, bash -n, compilation du corps)", "mutant valide", raison)
        return
    original = original_de(ctx, id_controle, controle)
    t_orig, t_mut = temoin(ctx, ctx.scripts_dir), temoin(ctx, dossier)
    mutant = controle(ctx, dossier)
    if not original[0]:
        komut(ident, "l'original passe %s (garde du témoin de la mutation)" % id_controle, "conforme", original[1])
    elif t_orig != t_mut:
        komut(ident, "témoin (Write neutre d'un lab adhérent) inchangé sous le mutant", str(t_orig), str(t_mut))
    elif mutant[0]:
        komut(ident, "%s rougit sous le mutant" % id_controle, "rouge", "vert : " + mutant[1] + " (mutant non opposable)")
    else:
        okmut(ident, "%s rougit · attendu (original) : %s · obtenu (mutant) : %s · témoin inchangé" % (id_controle, original[1], mutant[1]))


def rendre(ident, titre, controle, ctx):
    bon, detail = original_de(ctx, ident, controle)
    ok(ident + " " + titre + " : " + detail) if bon else ko(ident, titre, "conforme", detail)


def sec_base(ctx):
    rendre("R-D1-01", "liste surveillée au SessionStart", controle_d1_01, ctx)
    rendre("R-D1-02", "borne de 128 chemins et trace de la troncature", controle_d1_02, ctx)
    rendre("R-D1-03", "hors adhésion : octet vide, aucun fichier créé", controle_d1_03, ctx)
    rendre("R-D1-04", "une écriture que rien n'explique, vue par FileChanged, est tracée", controle_d1_04, ctx)
    rendre("R-D1-05", "journal protégé par G6, connu du recalcul, jamais surveillé ; état de G4′ connu du recalcul", controle_d1_05, ctx)
    rendre("R-D1-20", "Q-B : .planning/.gitignore (deux lignes, journal de D1 et état de G4′) posé au SessionStart d'un lab adhérent, idempotent", controle_d1_20, ctx)


def sec_mutants_base(ctx):
    # Adhésion ignorée : la sortie silencieuse d'un lab non adhérent retirée (la commande rejouée n'a pas son pré-filtre, `np`)
    tuer(ctx, "D1-ADHESION", "sys.exit(0)  # non-adherent", "pass", "R-D1-03", controle_d1_03)
    tuer(ctx, "D1-DOSSIER", "# d1-fichier-par-fichier", "liste.append(dossier)  # d1-fichier-par-fichier", "R-D1-01", controle_d1_01)
    # N-1 (audit-46-b) : le filtre « absent ou fichier régulier » retiré -> un dossier ou un lien entre dans la liste
    tuer(ctx, "D1-JAMAIS-UN-DOSSIER", "# d1-jamais-un-dossier", "return True  # d1-jamais-un-dossier", "R-D1-01", controle_d1_01)
    tuer(ctx, "D1-BORNE", "# d1-borne", "if False:  # d1-borne", "R-D1-02", controle_d1_02)
    tuer(ctx, "D1-TRACE", "# d1-contournement", 'return ["reference"]  # d1-contournement', "R-D1-04", controle_d1_04)
    # Q-B : l'appel retiré, l'idempotence retirée (la ligne s'ajoute à chaque séance), l'écriture atomique remplacée par une écriture en place (le temporaire reste)
    tuer(ctx, "D1-GITIGNORE-APPEL", "# gitignore-appel", "pass  # gitignore-appel", "R-D1-20", controle_d1_20)
    # 46.1-16 (P461-D-04a) : la seconde ligne (l'état de G4′) non posée -> R-D1-20 « deux lignes » / « une »
    tuer(ctx, "D1-GITIGNORE-ETAT", "# gitignore-etat-g4p", "LIGNES_GITIGNORE_PLANNING = ((LIGNE_GITIGNORE_PLANNING, FORMES_GITIGNORE_PLANNING),)  # gitignore-etat-g4p", "R-D1-20", controle_d1_20)
    tuer(ctx, "D1-GITIGNORE-IDEMPOTENT", "# gitignore-idempotent", "if False:  # gitignore-idempotent", "R-D1-20", controle_d1_20)
    tuer(ctx, "D1-GITIGNORE-ATOMIQUE", "# gitignore-atomique", "open(chemin, \"wb\").write(contenu)  # gitignore-atomique", "R-D1-20", controle_d1_20)


def sec_moteur(ctx):
    rendre("R-D1-06", "le recalcul inscrit ce qu'il écrit", controle_d1_06, ctx)
    rendre("R-D1-07", "pose de verdict, dérogation et consommation inscrites", controle_d1_07, ctx)
    rendre("R-D1-08", "une écriture par outil laissée passer est une intention, une seule fois", controle_d1_08, ctx)
    rendre("R-D1-09", "la fonction qui inscrit est ast-identique dans les quatre scripts", controle_d1_09, ctx)
    rendre("R-D1-15", "A1 : un chemin NFD est tracé sous sa forme NFC", controle_d1_15, ctx)
    rendre("R-D1-18", "A1, tour 3 : un verdict posé dans une unité au nom de disque NFD est expliqué par sa ligne moteur", controle_d1_18, ctx)


def sec_mutants_moteur(ctx):
    tuer(ctx, "D1-MOTEUR", "# d1-moteur-state", "pass  # d1-moteur-state", "R-D1-06", controle_d1_06, script="recalc-planning.sh")
    tuer(ctx, "D1-GITIGNORE-MODELE", '".gitignore",', '"gitignore-neutre",', "R-D1-05", controle_d1_05, script="recalc-planning.sh")
    # 46.1-16 (P461-D-04a) : g4p-etat.log retiré des noms du modèle du recalcul -> R-D1-05 « connu » / « Hors modèle »
    tuer(ctx, "RECALC-ETAT-G4P", '"g4p-etat.log",', '"g4p-etat-neutre.log",', "R-D1-05", controle_d1_05, script="recalc-planning.sh")
    tuer(ctx, "D1-INTENTION", "# d1-intention", "pass  # d1-intention", "R-D1-08", controle_d1_08)
    tuer(ctx, "D1-INTENTION-REUTILISEE", "# d1-apres", "apres = entrees  # d1-apres", "R-D1-08", controle_d1_08)
    tuer(ctx, "D1-NFC", "# nfc-d1", "composants = os.path.relpath(os.path.join(os.path.realpath(parent), nom), racine).split(os.sep)  # nfc-d1", "R-D1-15", controle_d1_15)
    # I/O de la ligne moteur d'un verdict sur la forme NFC (HEAD de fix-46-a tour 2) : opposable seulement sur un système sensible à la normalisation (sur APFS, la forme
    # NFC désigne le même dossier que le nom du disque)
    if disque_insensible(ctx):
        ok("MUT-D1-MOTEUR-NFD non applicable ici : système de fichiers insensible à la normalisation (le mutant n'y est pas opposable)")
    else:
        tuer(ctx, "D1-MOTEUR-NFD", "# d1-moteur-verdict", 'inscrire_ecriture_moteur(racine, unite_rel + "/VERDICT.md", "poser-verdict.sh")  # d1-moteur-verdict',
             "R-D1-18", controle_d1_18, script="poser-verdict.sh")
    # Une copie divergente : la fonction de poser-verdict.sh perd la garde du lien (le contrôle des arbres rougit)
    tuer(ctx, "D1-AST", "if os.path.islink(planning) or (", "if os.path.islink(planning):", "R-D1-09", controle_d1_09, script="poser-verdict.sh")


def sec_reconciliation(ctx):
    rendre("R-D1-10", "réconciliation par hash au SessionStart et signal", controle_d1_10, ctx)
    rendre("R-D1-11", "une écriture du moteur entre deux séances n'est pas un contournement", controle_d1_11, ctx)
    rendre("R-D1-12", "CwdChanged : deux formes de watchPaths ; FileChanged : jamais de watchPaths", controle_d1_12, ctx)
    rendre("R-D1-13", "fail-open : une erreur de D1 sort en silence, aucun refus", controle_d1_13, ctx)
    rendre("R-D1-14", "fenêtre de lecture du journal et coût du SessionStart", controle_d1_14, ctx)
    rendre("R-D1-16", "les unités les plus récentes d'abord, la borne signalée sans répétition", controle_d1_16, ctx)
    rendre("R-D1-17", "la réconciliation plafonne les octets hachés et le signale", controle_d1_17, ctx)
    rendre("R-D1-19", "A6 : un journal de D1 réduit au silence par Bash est signalé au SessionStart", controle_d1_19, ctx)
    rendre("R-D1-21", "N-5 : un fichier d'unité posé hors séance dans une unité sortie de la liste est tracé", controle_d1_21, ctx)
    rendre("R-D1-22", "A5 : la première observation non expliquée d'un fichier d'unité, journal existant, est tracée puis référencée", controle_d1_22, ctx)
    rendre("R-D1-23", "A5 : faux signaux mesurés sur des labs sains synthétiques (mkdir-copie, git, outil, moteur)", controle_d1_23, ctx)
    rendre("R-D1-24", "H1 : une clé du journal hors de la forme d'un chemin d'unité est écartée avant toute E/S", controle_d1_24, ctx)
    rendre("R-D1-25", "H3 : N-5 ne hache jamais un fichier dont la forme résolue diffère de la clé du journal", controle_d1_25, ctx)


def sec_mutants_reconciliation(ctx):
    tuer(ctx, "D1-RECONCILIATION", "# d1-reconciliation", "genres = []  # d1-reconciliation", "R-D1-10", controle_d1_10)
    tuer(ctx, "D1-SIGNAL-REPETE", "# d1-signal", "pass  # d1-signal", "R-D1-10", controle_d1_10)
    # Une erreur de D1 transformée en refus : la branche d'erreur des trois événements émet un deny (la commande rejouée n'a pas son pré-filtre)
    tuer(ctx, "D1-REFUS", "# evt-erreur-d1", 'sortie_refus(["[planning-core] erreur de D1"])  # evt-erreur-d1', "R-D1-13", controle_d1_13)
    # FileChanged renvoie la liste : le mode émet lui-même l'objet de SessionStart
    tuer(ctx, "D1-WATCH-FILECHANGED", "return None  # evt-mode-filechanged",
         'sortie_d1(sortie_surveillance(EVT_SESSION_START, chemins_surveilles(racine)[0], None)); return None  # evt-mode-filechanged', "R-D1-12", controle_d1_12)
    tuer(ctx, "D1-FENETRE", "# d1-fenetre", "debut = 0  # d1-fenetre", "R-D1-14", controle_d1_14)
    tuer(ctx, "D1-ORDRE", "# d1-recence-phases", "for phase in _sous_dossiers(phases):  # d1-recence-phases", "R-D1-16", controle_d1_16)
    tuer(ctx, "D1-ANNONCE-BORNE", "# d1-annonce-borne", "if False:  # d1-annonce-borne", "R-D1-16", controle_d1_16)
    tuer(ctx, "D1-IDENTITE-BORNE", "# d1-identite-borne", "if True:  # d1-identite-borne", "R-D1-16", controle_d1_16)
    tuer(ctx, "D1-OCTETS", "# d1-octets-exclus", "if False:  # d1-octets-exclus", "R-D1-17", controle_d1_17)
    # A6 : chaque contrôle d'`anomalie_journal` retiré seul, et le signal lui-même
    tuer(ctx, "D1-JOURNAL-SIGNAL", "# d1-journal-signal", "if False:  # d1-journal-signal", "R-D1-19", controle_d1_19)
    tuer(ctx, "D1-JOURNAL-ETAT", "# d1-journal-etat", "anomalie = None  # d1-journal-etat", "R-D1-19", controle_d1_19)
    tuer(ctx, "D1-JOURNAL-IRREGULIER", "# d1-journal-irregulier", "if False:  # d1-journal-irregulier", "R-D1-19", controle_d1_19)
    tuer(ctx, "D1-JOURNAL-DROITS", "# d1-journal-droits", "if False:  # d1-journal-droits", "R-D1-19", controle_d1_19)
    tuer(ctx, "D1-JOURNAL-ABSENT", "# d1-journal-absent", "precedent = False  # d1-journal-absent", "R-D1-19", controle_d1_19)
    tuer(ctx, "D1-JOURNAL-PREMIERE-SEANCE", "# d1-journal-absent", "precedent = True  # d1-journal-absent", "R-D1-19", controle_d1_19)
    if drapeaux_utilisables():
        tuer(ctx, "D1-JOURNAL-OUVERTURE", "# d1-journal-ouverture", "pass  # d1-journal-ouverture", "R-D1-19", controle_d1_19)
    else:
        ok("MUT-D1-JOURNAL-OUVERTURE non applicable ici : pas de `chflags` (aucun cas portable de journal aux droits intacts mais inscriptible en refus)")
    # N-5 (46.1-02, P461-D-05) : l'ajout des chemins déjà référencés retiré ; la garde d'octets de la liste retirée, éprouvée cette fois par le jumeau de plafond de R-D1-21
    tuer(ctx, "D1-N5", "# d1-n5-journal", "supplement = []  # d1-n5-journal", "R-D1-21", controle_d1_21)
    tuer(ctx, "D1-N5-PLAFOND", "# d1-octets-exclus", "if False:  # d1-octets-exclus", "R-D1-21", controle_d1_21)
    # H1 (fix-5b, audit-5b F-1) : le test de forme de la clé retiré -> une clé hors forme est suivie sur le disque (l'espion la voit, le SessionStart retombe muet)
    tuer(ctx, "D1-N5-FORME-CLE", "# d1-n5-cle-forme", "if False:  # d1-n5-cle-forme", "R-D1-24", controle_d1_24)
    # H3 (fix-5b, revue-5b n°1) : la garde « la forme résolue égale la clé » retirée (mutant du relecteur, qui survivait : 11 OK) -> le fichier d'un dossier en lien hors du lab est haché
    tuer(ctx, "D1-N5-FORME", "# d1-n5-forme", "if False:  # d1-n5-forme", "R-D1-25", controle_d1_25)
    # A5 (46.1-02, P461-D-05) : la ligne de première observation ne rend plus que `reference` (le comportement d'avant A5) ; la restriction aux fichiers d'unité retirée
    # (STATE.md devient un contournement) ; le drapeau « journal existant » recalculé à l'usage, donc après la première inscription (un lab sans journal en pose dès le
    # second fichier) ; la règle « un sha absent reste une référence » retirée
    tuer(ctx, "D1-A5", "# d1-premiere-observation", 'return ["reference"]  # d1-premiere-observation', "R-D1-22", controle_d1_22)
    tuer(ctx, "D1-A5-RACINE", "# d1-a5-unite", "unite = True  # d1-a5-unite", "R-D1-22", controle_d1_22)
    tuer(ctx, "D1-A5-RELU", "# d1-journal-existant",
         'journal_existant = type("Relu", (), {"__bool__": lambda self: len(lire_surveillance(racine)) > 0})()  # d1-journal-existant', "R-D1-22", controle_d1_22)
    tuer(ctx, "D1-A5-ABSENT", "# d1-a5-absent", "present = True  # d1-a5-absent", "R-D1-22", controle_d1_22)


SECTIONS = {
    "base": sec_base,
    "mutants_base": sec_mutants_base,
    "moteur": sec_moteur,
    "mutants_moteur": sec_mutants_moteur,
    "reconciliation": sec_reconciliation,
    "mutants_reconciliation": sec_mutants_reconciliation,
}


def main():
    scripts_dir, hooks_json, work, settings_lab = sys.argv[2:6]
    ctx = Ctx(scripts_dir, hooks_json or None, work, settings_lab or None)
    if ctx.charger_commande() is None:
        ko("commande enregistrée", "la commande enregistrée est lisible (la même sous les cinq événements, jeton et pré-filtre présents)",
           "1 commande", "introuvable dans " + str(hooks_json or settings_lab or "aucune source"))
        sys.exit(1)
    for nom in sys.argv[1].split(","):
        SECTIONS[nom](ctx)


main()
PY_AIDES_D1_EOF

run_sections() { # <sections séparées par des virgules>
  local out rc line
  out="$WORK/sortie-d1.txt"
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
  run_sections "${VF_D1_SECTIONS:-base,mutants_base,moteur,mutants_moteur,reconciliation,mutants_reconciliation}"
fi

T_FIN="$(date +%s)"
echo "DUREE s=$((T_FIN - T_DEBUT))"
echo "== Résultat : $pass OK · $fail KO =="
[ "$fail" -eq 0 ]
