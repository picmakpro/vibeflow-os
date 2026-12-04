# Phase 93: Recette réelle sur OpenCode - Context

**Gathered:** 2026-12-04
**Status:** Ready for execution

Cadrage porté par `vf-coder` (nœud `exec-93`, mission `vf-dev-manager-oc-20261203`), **sans humain joignable** : autonomie
complète déléguée par Willy (arbitrage Willy, `/vf-auto` session principale, 2026-12-03 : « complète autonomie… respecter
mon brief »). **Aucune décision de ce fichier ne contredit `DECISIONS.md` (OC-D-01 à OC-D-24)** ; chacune précise une zone
grise sous `P93-D-xx`, avec son motif.

<domain>
## Phase Boundary

Mesurer VibeFlow édition OpenCode sur un **vrai** OpenCode V2 (2.4.4, `/opt/homebrew/bin/opencode`), installé par le canal
documenté, au lieu de le déduire du code : mesures R1 à R26 de `DECISIONS.md` §6, mission jouée de bout en bout sur un lab
jetable, rapport de recette (`93-RECETTE.md`). **Aucune modification de code** dans ce mandat (un juge relit la Phase 92
en parallèle) : un défaut mesuré devient un finding avec le fichier et la propriété attendue, jamais un correctif.

Hors de ce mandat : la PR et sa CI (OCED-36, nœud `pr` du manager), les mesures qui exigent une clé Venice ou OpenRouter
(R11, R12 et R13 sur les profils réels, R19, R20), un terminal interactif (TUI : R24, R10 côté TUI).
</domain>

<decisions>
## Implementation Decisions

- **P93-D-01 (isolement).** Chaque `opencode` du mandat tourne avec `HOME`, `XDG_CONFIG_HOME`, `XDG_DATA_HOME`,
  `XDG_CACHE_HOME`, `XDG_STATE_HOME` et `OPENCODE_CONFIG_DIR` redirigés vers le scratchpad (`exec-93/home`, et `home2` pour
  la preuve d'`install.sh`). `opencode debug paths` le confirme. La configuration réelle de l'utilisateur n'est jamais lue ni
  écrite. Un service d'arrière-plan OpenCode a été démarré **dans ce bac** (port 49374, libre au départ) pour mesurer R18 et
  l'API (`opencode api`), puis arrêté.
- **P93-D-02 (modèle).** Faute de clé Venice ou OpenRouter (variables absentes, aucun `auth.json`), tout tourne sur
  `opencode/deepseek-v4.1-flash-free` (et `opencode/mimo-v2.6-flash-free` pour la surcharge de modèle). Un vert sur ce
  modèle dit « le mécanisme fonctionne », jamais « le modèle Venice tient la boucle » (OC-D-10).
- **P93-D-03 (canal).** Le canal éprouvé est celui de la doc : `opencode plugin add 'github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode'`
  sur la branche poussée (HEAD `306dbfb0`), puis `install.sh` téléchargé depuis `raw.githubusercontent.com` (octet pour
  octet égal au fichier suivi). Le chemin « machine sans OpenCode » (`brew`/`curl …/v2/install`) n'est **pas** rejoué : il
  désinstallerait ou doublerait l'OpenCode du poste (non mesurable ici, déclaré).
- **P93-D-04 (visibilité).** « Visible » se mesure par l'API du serveur OpenCode (`opencode api GET /api/agent|skill|command`
  avec l'en-tête `x-opencode-directory`), pas par une réponse du modèle (auto-déclarative, constatée trompeuse sur les
  commandes). La première interrogation d'un dossier boote l'instance : elle rend une liste vide ou partielle, d'où
  l'interrogation répétée jusqu'à stabilité.
- **P93-D-05 (mission).** Mission de bout en bout = tâche courte routée par le primaire `vibeflow` (« petite tâche » →
  `vf-coder`), car c'est le chemin que la carte d'intention lui donne pour « une fonction et son test, un commit ». La
  mission multi-étapes (DAG, porte de phase, revue `vf-reviewer`/`vf-auditer`) n'est pas rejouée en entier : sur un modèle
  gratuit, elle consommerait le quota sans mesurer un mécanisme de plus que les nœuds déjà prouvés. Le verrou de driver et
  les gardes sont mesurés dans un second scénario dédié.
- **P93-D-06 (preuve).** Les transcriptions se lisent dans `opencode.db` (SQLite) du bac : `session_v2` (arbre `parent_id`,
  `agent`), `session_part` (appels d'outils, erreurs), `session_message` (messages synthétiques
  `<background-result … state=…>`). C'est plus fiable que le NDJSON de `opencode run`, qui ne montre que la session racine.
- **P93-D-07 (bornage).** Aucun `timeout` sur le poste : chaque appel passe par `bounded.py` (`subprocess`, groupe de
  processus tué au délai). Trois essais au plus par mesure.
</decisions>
