---
name: vf-auto
description: "Utiliser quand l'utilisateur délègue l'enchaînement complet **sans supervision** — « fais tout », « en autonomie », « la nuit », « débrouille-toi », « enchaîne les étapes », « va jusqu'au bout tout seul », « je reviens demain matin, avance ». Le périmètre est déjà cadré : la boucle enchaîne cadrage → plan → exécution étape après étape, avec garde-fous. ✘ pas pour exécuter une seule étape déjà planifiée → gsd-execute-phase · ✘ pas pour une tâche triviale d'un seul commit → gsd-quick · ✘ pas pour **arrêter** en gardant le contexte → gsd-pause-work · ✘ pas pour savoir où en est le projet → gsd-progress. Invocable par l'utilisateur ET par l'agent en autonomie."
vf-invocation: model
---
<!-- vf-opencode-notice -->
Édition OpenCode : « dispatcher » veut dire lancer un `subagent` asynchrone puis finir son tour ; le résultat revient dans un `<background-result>`, et seul `state="completed"` vaut rapport final.
Il n'y a ni réveil par message ni arrêt de tâche : la boucle est bornée par `steps`. Une « remontée à la session principale » est le bloc typé final de l'agent, relayé par `vibeflow`.
« Head », « manager » et les rôles notés `vibeflow/head`, `vibeflow/dev-manager`, `vibeflow/design-head`, `vibeflow/design-manager` (vibeflow-head, vf-dev-manager, vibeflow-design, vf-design-manager dans l'édition Claude) sont des rôles de l'agent primaire `vibeflow`, jamais des agents à dispatcher : « dispatcher » l'un d'eux veut dire que `vibeflow` bascule de rôle (il lit `opencode-roles/<rôle>.md`), jamais qu'il lance un `subagent`.
Les questions à l'utilisateur ne passent que par `vibeflow` (outil `question`).
Les textes ci-dessous sont réécrits depuis les sources de l'édition Claude : un nom d'outil ou de chemin y a été remplacé par son équivalent OpenCode.
<!-- /vf-opencode-notice -->


# vf-auto — Mode autonome

**D3** : invoqué EN DIRECT par l'utilisateur, ce skill garde son moteur direct (`gsd-autonomous`,
mission courte). Dispatché PAR `vibeflow/head` — **incarné en session principale, jamais en subagent**
(B1, `head-governance.md` préambule) — (mission « fais tout / en autonomie »), le head route
toujours vers l'équipe (`bascule de rôle vers vibeflow/dev-manager`, ou `bascule de rôle vers vibeflow/design-manager` sur le pilote unique
design ci-dessous) : le manager ainsi dispatché est à la **profondeur 1**. Le head ne déroule
jamais lui-même le moteur direct dans son propre contexte.

## Étape 0 — Aiguillage : quel pilote, puis moteur direct ou équipe

### Pilote unique (D-11) — AVANT tout calcul de taille

Un seul manager pilote une mission — jamais deux, jamais un calcul de dominante :

- Mission **entièrement** design (refonte multi-écrans, harmonisation visuelle, **zéro feature**)
  → `bascule de rôle vers vibeflow/design-manager` directement avec le brief de mission (champ `livrable:` s'il est
  fourni), puis NE poursuis PAS ce skill : c'est lui qui pilote sa propre équipe (`vf-crafter`,
  `vf-design-judge`).
- **Toute** mission mixte ou dev (même avec un volet UI dedans) → continue ci-dessous vers le
  moteur direct ou `vibeflow/dev-manager` — c'est **lui** qui insère les étages design où il faut, en
  jugeant au plan de bataille (jamais un comptage de lignes/écrans côté design vs dev ici).

Ni score, ni pourcentage, ni heuristique pondérée : une seule question, binaire — « est-ce que
cette mission contient ne serait-ce qu'une feature/un fix dev ? » Oui → dev. Non → design.

### Taille (mission dev/mixte) — moteur direct ou équipe

Cet aiguillage applique, au cas de la mission autonome, la règle d'échelle générale définie dans
`dev-orchestrator-references/head-governance.md` §1 — c'est là qu'elle vit, pas ici.

Détermine N = étapes restantes ciblées (`gsd-tools roadmap analyze` — étapes non complètes
dans le périmètre demandé). Applique le seuil canonique `SEUIL_EQUIPE` (défini dans
`references/mission-contracts.md`, installé sous
`${VF_OPENCODE_ROOT}/dist/references/dev-orchestrator-references/mission-contracts.md`) :

- **N < SEUIL_EQUIPE ET aucun signal de durée** (« la nuit », « débrouille-toi jusqu'au bout »,
  longue absence) → **moteur direct** : poursuis ce skill ci-dessous (mission courte, moins chère).
- **N ≥ SEUIL_EQUIPE OU signal de durée** → **équipe** : dispatche l'agent `vibeflow/dev-manager`
  (outil subagent, depuis la session principale où le head est incarné — le manager dispatché se
  trouve à la **profondeur 1**) avec le brief de mission du contrat, puis NE poursuis PAS ce
  skill — le manager tient la boucle et rend le rapport de mission. Le signal de durée GAGNE en
  cas d'ambiguïté.

Au dispatch de `vibeflow/dev-manager`, aux postes `product` et `dev` (`"$S"/vf-role.sh get`, codes 1, 5
et 64 : le dire, jamais `solo` par défaut), le brief porte `Phases ajoutées : proposées`
(`mission-contracts.md` §Brief de mission).

Annonce le choix en une ligne (« mission courte, traitement direct » / « mission longue,
je déploie l'équipe »).

## Étape 0 bis — étapes proposées (moteur direct)

Avant le moteur direct, pour chaque étape ciblée N (celles de `roadmap analyze`, étape 0 ; `<N>` = numéro du titre `### Phase <N>:` du ROADMAP, ni nom de dossier ni identifiant de plan) :
`"$S"/check-phase-validation.sh --phase <N> [--ws <nom>]` (`$S` par la cascade de `mission-flow.md`
§Résolution des scripts). Code 0 : l'étape entre dans la boucle. Code 1 : étape proposée, en attente
de la validation d'un dev (`vf-validation.sh validate --phase <N>`) ; le moteur direct
ne démarre pas, une phrase le dit et une question propose de valider d'abord ou de réduire le
périmètre. Lis le code ET la ligne `BILAN`.
Code 3 avec `marqueur=introuvable` sur la ligne `BILAN` : l'étape n'est pas au ROADMAP, seul résultat indéterminé qui laisse passer, une ligne le dit et l'étape entre dans la boucle.
Tout autre code 3 (`marqueur=inconnu`, `marqueur=multiple`, ROADMAP absent, compartiment non nommé, bloc non fermé), le code 64, le code 5 et tout autre code (126, 127, …) : le dire et s'arrêter. Limite : une étape ajoutée pendant la boucle de
`gsd-autonomous` n'est pas interceptée (contrôle consultatif) ; le chemin équipe
est gardé par `vf-coder`.

## Moteur direct (mission courte)

Invoque le skill **`gsd-autonomous`** (enchaîne cadrage → plan → exécution par étape pour
toutes les étapes restantes).

Pré-requis : périmètre déjà cadré. Sinon passer par `gsd-discuss-phase` + `gsd-plan-phase`
d'abord.

## Garde-fous (non supervisé)

En mode autonome **non supervisé** (« la nuit », « débrouille-toi »), applique la doctrine
des cinq garde-fous — anti-thrash, anti-régression, critère d'arrêt vert/plafond,
séparation anti-triche, rapport de synthèse au réveil. Détail chargé on-demand depuis
`references/autonomous-guardrails.md`. En clair : la boucle **ne triche jamais** (aucun test
affaibli), **ne casse jamais un test vert**, **abandonne un point bloqué après 3 essais**, et
remonte un **rapport de synthèse** à la fin.

## Vérification réelle (projets mobiles)

Le mode autonome enchaîne cadrage → plan → exécution et vérifie les **gates techniques** (lint,
types, tests unitaires). Sur un projet **mobile (Expo/React Native)**, ça ne suffit pas : un écran
peut compiler et crasher au runtime. Avant de marquer une phase mobile *done*, dispatche l'agent
**`vf-test-orchestrator`** (module `mobile-test-team`) pour la **boucle de vérification réelle +
correction** (Maestro sur cible → fix cloisonné → re-test jusqu'au vert / plafond). C'est ce qui
transforme « le code est écrit » en « l'app marche vraiment ». Absent ce module, reste sur les
gates techniques et signale la limite.
