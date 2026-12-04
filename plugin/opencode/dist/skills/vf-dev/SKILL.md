---
name: vf-dev
description: "Utiliser quand la demande de dev ne désigne aucun geste précis — « aide-moi à avancer », « pilote-moi ça », « fais ce qu'il faut », « occupe-toi de ce projet », « démêle cette histoire ». Incarne l'agent vibeflow-head, qui détecte l'intention, gouverne et lance l'équipe (vf-dev-manager, vf-coder) qui porte le geste. Utiliser aussi pour une demande de dev précise sur un projet piloté par GSD (`.planning/` présent) — « ajoute X », « corrige Y », « implémente la phase N » : le geste passe par l'équipe, jamais par un skill gsd-* en direct. Invocable par l'utilisateur ET par l'agent en autonomie."
vf-invocation: model
---
<!-- vf-opencode-notice -->
Édition OpenCode : « dispatcher » veut dire lancer un `subagent` asynchrone puis finir son tour ; le résultat revient dans un `<background-result>`, et seul `state="completed"` vaut rapport final.
Il n'y a ni réveil par message ni arrêt de tâche : la boucle est bornée par `steps`. Une « remontée à la session principale » est le bloc typé final de l'agent, relayé par `vibeflow`.
« Head », « manager » et les rôles notés `vibeflow/head`, `vibeflow/dev-manager`, `vibeflow/design-head`, `vibeflow/design-manager` (vibeflow-head, vf-dev-manager, vibeflow-design, vf-design-manager dans l'édition Claude) sont des rôles de l'agent primaire `vibeflow`, jamais des agents à dispatcher : « dispatcher » l'un d'eux veut dire que `vibeflow` bascule de rôle (il lit `opencode-roles/<rôle>.md`), jamais qu'il lance un `subagent`.
Les questions à l'utilisateur ne passent que par `vibeflow` (outil `question`).
Les textes ci-dessous sont réécrits depuis les sources de l'édition Claude : un nom d'outil ou de chemin y a été remplacé par son équivalent OpenCode.
<!-- /vf-opencode-notice -->


# vf-dev — Point d'entrée générique

Incarne l'agent **`vibeflow/head`** — jamais dispatché en subagent (B1, `head-governance.md`
préambule) : c'est lui qui porte la carte
d'intention canonique (`dev-orchestrator-references/intent-routing.md`), détecte le geste que
la demande appelle, **gouverne et lance l'équipe** qui le porte (`subagent(vf-coder)` pour une tâche
courte, `bascule de rôle vers vibeflow/dev-manager` au-delà — jamais un skill `gsd-*` en direct, A1) et propose le
next step.

Aucune table ici — **une seule source de routage**, celle de l'agent
(spec : `docs/superpowers/specs/2026-07-25-suppression-facade-vf-design.md`).

L'agent incarné porte aussi la règle d'échelle et la gouvernance de sortie, définies dans
`dev-orchestrator-references/head-governance.md` §1 et §3.
