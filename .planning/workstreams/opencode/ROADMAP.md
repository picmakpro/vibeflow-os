# Roadmap: VibeFlow Dev Orchestrator (VFDO)

## Milestones

- 🚧 **opencode-v1.0** — « VibeFlow édition OpenCode : gouvernance souveraine, multi-fournisseurs » —
  Phases 90-93 — **inscrit le 2026-12-03** — compartiment `opencode`. Autonomie complète déléguée par
  Willy (arbitrage Willy, `/vf-auto` session principale, 2026-12-03 : « complète autonomie… respecter
  mon brief »). Cadrage : `.planning/workstreams/opencode/DECISIONS.md` (OC-D-01 à OC-D-14, matrice
  de faisabilité, profils de modèles, mesures R1-R22). Exigences : `REQUIREMENTS.md` (OCED-01 à OCED-36).

## Overview

Ce jalon rend VibeFlow installable sur OpenCode 2 (≥ 2.4) en une commande, avec la même discipline que sur
Claude Code : gouvernance, équipe d'agents, gates, planning. Il ajoute la souveraineté du choix de modèle
et de fournisseur : Venice par défaut, OpenRouter et les API directes en alternatives, chaque rôle
surchargeable en une ligne, aucune clé dans le dépôt. L'ordre suit les dépendances réelles. On génère
d'abord les artefacts OpenCode depuis les sources Claude, sans les toucher (90). Le plugin V2 rebranche
ensuite les gardes bloquantes et le cycle de vie sur ces artefacts (91). Vient alors ce qui se pose chez
l'utilisateur : installation, moteur gsd-core et profils de modèles (92). La dernière phase mesure tout
cela sur un vrai OpenCode et renvoie chaque correctif vers la phase qui le doit (93). Rien n'a encore été
exécuté sur OpenCode : toute certitude « source » ou « doc » de la matrice reste à confirmer en 93.

## Phases

**Numérotation :** phases 90 à 93 (OC-D-14 : 79-80 sont occupées par des branches distantes, 42-50 par le
compartiment `gouvernance`). Une insertion urgente prend un numéro décimal (90.1, …).

- [x] **Phase 90: Générateur d'artefacts OpenCode** - module `plugin/opencode/`, conversion des agents, skills et commandes du périmètre `dev-audite`, agent primaire `vibeflow`, gate de dérive
- [x] **Phase 91: Plugin V2 — pont de hooks et session racine** - gardes bloquantes par `execute.before` avec refus par défaut, id de session racine, contexte de démarrage et mémoire d'agent, gardes de fin à relance bornée
- [x] **Phase 92: Installation, providers et profils de modèles** - canal `opencode plugin add`, amorce `install.sh`, `/vf-init` OpenCode, profils `venice`/`openrouter`/`direct`, `/vf-models`, sonde `vf-model-probe`, gate anti-clé, doc FR et EN, job CI
- [x] **Phase 93: Recette réelle sur OpenCode** - OpenCode V2 sur le poste, VibeFlow installé par le canal choisi, mesures R1-R22, mission de bout en bout, rapport de recette, livraison en PR

## 🚧 Milestone opencode-v1.0 — « VibeFlow édition OpenCode : gouvernance souveraine, multi-fournisseurs » (Phases 90-93)

> **Origine** : brief de Willy (rappelé dans `DECISIONS.md` §1). Recherche : `research/OPENCODE-EXTENSION.md`,
> `research/VIBEFLOW-DEPENDANCES.md`, `research/PROVIDERS.md`, `research/MODELES-PAR-ROLE.md`.
> **Garde-fous du jalon** :
> 1. **Livraison** (OC-D-13) : branche `feat/opencode-edition`, PR ouverte, CI verte, **ni merge, ni tag, ni
>    release**. Il s'agit d'une évolution fonctionnelle, donc la release viendra en minor, sur décision de
>    Willy (`CLAUDE.md` « Quand publier »).
> 2. **Zéro régression sur l'édition Claude** : le générateur lit les sources sans les modifier. Les scripts
>    partagés ne sont paramétrés qu'en repli (`driver-lock.sh`, `guard-driver-lock.sh`, `ensure-deps.sh`,
>    `gsd-run.sh`). Leurs suites existantes restent vertes et inchangées.
> 3. **Aucune clé API dans le dépôt** (OC-D-09). Un vert de modèle n'est jamais inventé : faute de clé, on
>    signale le manque (OC-D-10).
> 4. **Repli déclaré, pas silencieux** : profondeur 1 si `experimental.subagent_depth` échoue en recette
>    (OC-D-04). Pas de blocage en fin de tour, mais une relance bornée à 1 (OC-D-05). Perte de la mémoire
>    d'agent au-delà de 200 lignes (OC-D-12). Statusline abandonnée (OC-D-11).
> 5. **Inscrite ne vaut pas feu vert d'exécution** : chaque phase passe par le cadrage puis le plan
>    (`gsd-discuss-phase` / `gsd-plan-phase --ws opencode`).

### Phase 90: Générateur d'artefacts OpenCode
**Note (P90-D-01)** : 12 agents sources couverts, 9 fichiers générés (8 convertis, 4 composés dans le primaire `vibeflow`).
**Goal**: Depuis les sources Claude du périmètre `dev-audite`, un générateur Node produit et committe dans un module autonome `plugin/opencode/` des agents, skills et commandes au format natif OpenCode V2. Le tout tient en une équipe aplatie à profondeur 2 autour d'un agent primaire `vibeflow`, et un gate refuse toute dérive entre la sortie du générateur et le contenu committé.
**Depends on**: Nothing
**Requirements**: OCED-01, OCED-02, OCED-03, OCED-04, OCED-05, OCED-06, OCED-07, OCED-08, OCED-09, OCED-10
**Décisions**: OC-D-03, OC-D-04, OC-D-06, OC-D-08, OC-D-11, OC-D-12
**Success Criteria** (what must be TRUE):
  1. Le générateur, lancé sur un arbre propre, produit sous `plugin/opencode/` les 12 agents, les 17 skills et les commandes `/vf-*` du périmètre `dev-audite`. Deux exécutions consécutives donnent une sortie identique octet pour octet, et rien d'extérieur au périmètre n'apparaît (cockpit, bundles métier, statusline).
  2. L'agent `vibeflow` est le seul agent `mode: primary` et tient en 300 lignes au plus. Le graphe de dispatch, calculé depuis les permissions générées, ne contient aucune chaîne de profondeur supérieure à 2, chaîne design comprise.
  3. Les `permissions` ordonnées de chaque agent généré reproduisent, comme effet final, ses `tools`, `disallowedTools` et `Agent(...)` d'origine. Aucun agent ne porte de `model` en dur, chacun a un `steps` borné, et chaque worker se termine par la clause « rapport typé en texte final, aucun appel d'outil après ».
  4. Une retouche à la main d'un fichier généré committé fait rougir le gate de dérive, qui nomme le fichier. Une description altérée fait rougir le contrôle de fidélité sur la cible `opencode`. Les deux gates sont verts sur l'état committé.
  5. Les sources Claude du périmètre sont inchangées et les suites existantes de l'édition Claude restent vertes. Les gates du dépôt qui énumèrent les modules acceptent `plugin/opencode/`.
**Plans**: TBD
**Points à trancher au cadrage** : la forme aplatie de la chaîne design (`vibeflow-design` → `vf-design-manager` →
`vf-crafter`/`vf-design-judge`, profondeur 3 comme la chaîne dev, non traitée par OC-D-04) ; la liste exacte des
dossiers de skill à renommer (OC-D-06 et la matrice en annoncent 3 ; le relevé du 2026-12-03 trouve 2 dossiers dont
le nom diffère du `name` : `planning-core` → `vf-planning`, `installer` → `vibeflow-install`) ; la compression de
`vibeflow-head` (216 l.) + `vf-dev-manager` (250 l.) en un primaire de 300 lignes au plus.

### Phase 91: Plugin V2 — pont de hooks et session racine
**Goal**: Un plugin OpenCode V2 propre à VibeFlow, livré dans `plugin/opencode/`, enregistre les artefacts générés et rebranche la discipline de l'édition Claude. Il bloque par `throw` les 5 gardes PreToolUse, avec refus par défaut. Il donne à chaque shell l'id de la session racine pour le verrou de driver. Il injecte au démarrage le contexte agrégé et la mémoire de l'agent, et relance une seule fois une fin de tour qui viole une garde de fin. Il refuse explicitement OpenCode V1. Le tout est prouvé sans OpenCode installé, par des tests à faux `ctx`.
**Depends on**: Phase 90
**Requirements**: OCED-11, OCED-12, OCED-13, OCED-14, OCED-15, OCED-16, OCED-17, OCED-18, OCED-19
**Décisions**: OC-D-01, OC-D-03, OC-D-05, OC-D-12
**Success Criteria** (what must be TRUE):
  1. Sous `node --test` avec un faux `ctx`, une action qui viole l'une des 5 gardes PreToolUse fait lever une exception qui porte le message de la garde, alors que la même action conforme passe. Exemples : un fichier de plus de 300 lignes, une écriture d'agent hors de son périmètre, un verrou de driver tenu par une autre session racine.
  2. Chacun des cas suivants rend un refus, jamais une autorisation silencieuse : garde qui dépasse son délai, interpréteur absent, script absent, sortie illisible.
  3. Une commande shell lancée depuis une session enfant voit `OPENCODE_SESSION_ID` (posé par OpenCode) et `VF_SESSIONS_DIR` ; `driver-lock.sh` résout la racine par l'index de sessions du plugin (amendé après plan-91 et OC-D-19, OCED-15). `driver-lock.sh` et `guard-driver-lock.sh` traitent deux sessions de la même racine comme le même driver et refusent une autre racine, et leurs suites Claude restent vertes.
  4. Le contexte injecté à l'ouverture d'une session contient la sortie agrégée des hooks de démarrage et les 200 premières lignes de la mémoire de l'agent de la requête. Un hook de démarrage en échec est signalé sans bloquer la session.
  5. Une fin de tour qui viole une garde de fin déclenche exactement une relance qui porte le message de la garde, jamais deux. Sous un chargeur V1 ou une version inférieure à 2.4, le plugin ne s'enregistre pas et dit pourquoi.
**Plans**: TBD

### Phase 92: Installation, providers et profils de modèles
**Goal**: Un utilisateur installe VibeFlow sur OpenCode V2 en une commande et pose le moteur gsd-core au premier `/vf-init`. Il choisit un profil de modèles (`venice` par défaut, `openrouter`, `direct`) et peut changer le modèle d'un rôle en une ligne. Il peut aussi vérifier lui-même qu'un modèle tient la boucle agentique, sans qu'aucune clé API ne transite par le dépôt.
**Depends on**: Phase 90, Phase 91
**Requirements**: OCED-20, OCED-21, OCED-22, OCED-23, OCED-24, OCED-25, OCED-26, OCED-27, OCED-28
**Décisions**: OC-D-01, OC-D-02, OC-D-04, OC-D-07, OC-D-08, OC-D-09, OC-D-10
**Success Criteria** (what must be TRUE):
  1. Sur une machine sans OpenCode, `install.sh` installe OpenCode V2 après confirmation, puis pose le plugin par `opencode plugin add 'github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode'`. Une deuxième exécution ne change rien, et le retrait documenté défait l'installation. En CI, ces chemins sont prouvés avec des bouchons ; le geste réel est joué en Phase 93.
  2. Sous OpenCode, `/vf-init` propose gsd-core `--opencode` et ne le pose qu'après confirmation. Sous Claude Code, l'appel reste `--claude` et les suites existantes de `ensure-deps.sh` et `gsd-run.sh` restent vertes.
  3. `/vf-models venice|openrouter|direct` écrit les modèles du profil dans l'`opencode.json(c)` choisi sans toucher aucune autre clé, et le modèle d'un rôle se change en une ligne. Aucun profil n'attribue un modèle non censuré à un juge.
  4. Un motif de clé API posé dans `plugin/opencode/` fait rougir le gate anti-clé. Sans clé, `vf-model-probe` rend un verdict sur un modèle gratuit et nomme la clé manquante, jamais un vert pour le modèle qu'il n'a pas pu mesurer.
  5. La doc d'installation existe en français et en anglais et met OpenCode V2 en tête, avec les clés passées par `/connect` ou `{env:…}`. Le job CI de l'édition tourne sur la PR et il est vert.
**Plans**: TBD
**Note** : le job CI touche `.github/workflows/ci.yml`. Le commit qui le porte a donc besoin du trailer `Gate-Touche:` (G-2, `CLAUDE.md`), et `.github/` est sous revue code owner (`@picmakpro`).

### Phase 93: Recette réelle sur OpenCode
**Goal**: VibeFlow édition OpenCode est mesuré sur un vrai OpenCode V2, installé par le canal documenté, et non plus seulement déduit de la doc et du code. Les mesures R1-R22 sont jouées, en priorité R2, R6, R7, R15 et R16, et une mission complète tourne de bout en bout sur un lab de test. Chaque écart est corrigé dans la phase qui le doit ou relève d'un repli déclaré. Le tout est livré en PR, sans merge, sans tag et sans release.
**Depends on**: Phase 92
**Requirements**: OCED-29, OCED-30, OCED-31, OCED-32, OCED-33, OCED-34, OCED-35, OCED-36
**Décisions**: OC-D-01, OC-D-02, OC-D-04, OC-D-05, OC-D-07, OC-D-10, OC-D-11, OC-D-13
**Success Criteria** (what must be TRUE):
  1. OpenCode V2 (≥ 2.4) tourne sur le poste, et `opencode --version` comme la commande d'installation sont consignés. VibeFlow est installé par `opencode plugin add` sur un lab de test, et `vibeflow`, les sous-agents, les skills et les commandes `/vf-*` y sont visibles.
  2. R2, R6, R7, R15 et R16 sont mesurées, chacune avec sa commande et sa sortie brute. Chaque rouge a déclenché soit le repli prévu par OC-D-04 ou OC-D-05, soit un correctif rebouclé vers 90, 91 ou 92, suites rejouées.
  3. Une mission jouée de bout en bout sur le lab de test enchaîne cadrage, plan, exécution par `vf-coder`, jugement par `vf-reviewer` et `vf-auditer`, puis gates verts. La transcription est consignée.
  4. Le rapport de recette donne un verdict pour chacune des mesures R1 à R22 : mesurée, repli, ou non mesurable avec sa raison exacte. Sans clé Venice ni OpenRouter, il le dit exactement et nomme les mesures bloquées.
  5. Une PR est ouverte depuis `feat/opencode-edition` avec une CI verte, sans merge, sans tag et sans release.
**Plans**: TBD
**Note** : les commandes de R1-R22 sont dans `DECISIONS.md` §6. Ajouts après plan-91 : R23 (ordre config JSON et
transform sur les permissions), R24 (commande de transform lancée depuis le TUI), R25 (Code Mode et `execute.before`),
re-mesure de R22 sur `experimental.idle`.

## Progress

**Execution Order:** 90 → 91 → 92 → 93

| Phase | Plans Complete | Status | Completed |
|-------|----------------|--------|-----------|
| 90. Générateur d'artefacts OpenCode | 0/TBD | Not started | - |
| 91. Plugin V2 — pont de hooks et session racine | 0/TBD | Not started | - |
| 92. Installation, providers et profils de modèles | 0/TBD | Not started | - |
| 93. Recette réelle sur OpenCode | 0/TBD | Not started | - |
