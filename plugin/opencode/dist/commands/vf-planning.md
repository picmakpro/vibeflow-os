---
description: "Met en place ou tient à jour le socle de planning d'un lab non-dev, et l'altitude lab (index des projets, compartiments, pont mémoire) sur tous les labs."
---
<!-- vf-opencode-notice -->
Édition OpenCode : « dispatcher » veut dire lancer un `subagent` asynchrone puis finir son tour ; le résultat revient dans un `<background-result>`, et seul `state="completed"` vaut rapport final.
Il n'y a ni réveil par message ni arrêt de tâche : la boucle est bornée par `steps`. Une « remontée à la session principale » est le bloc typé final de l'agent, relayé par `vibeflow`.
« Head », « manager » et les rôles notés `vibeflow/head`, `vibeflow/dev-manager`, `vibeflow/design-head`, `vibeflow/design-manager` (vibeflow-head, vf-dev-manager, vibeflow-design, vf-design-manager dans l'édition Claude) sont des rôles de l'agent primaire `vibeflow`, jamais des agents à dispatcher : « dispatcher » l'un d'eux veut dire que `vibeflow` bascule de rôle (il lit `opencode-roles/<rôle>.md`), jamais qu'il lance un `subagent`.
Les questions à l'utilisateur ne passent que par `vibeflow` (outil `question`).
Les textes ci-dessous sont réécrits depuis les sources de l'édition Claude : un nom d'outil ou de chemin y a été remplacé par son équivalent OpenCode.
<!-- /vf-opencode-notice -->


Invoque le skill **`vf-planning`** : $ARGUMENTS

Le skill commence **toujours** par déterminer qui tient le planning de ce lab (étape 0), puis :

- **lab non-dev** (contenu, vente, growth, design, dossier, recherche) → il pose ou maintient le
  tronc `.planning/` adapté au métier (`PROJECT`, `STATE` ★ clé de voûte, `ROADMAP`, etc.) — jamais
  une forme dev imposée ;
- **lab dev** → il n'écrit **pas** le planning du projet : il tient l'altitude lab — index des
  projets et typage des compartiments si le lab en a plusieurs, pont mémoire, dette — et redirige
  vers la bonne brique GSD (ou l'agent `vibeflow/head`).

Pour un projet de code : démarrage → `gsd-new-project` (garde-fou first-use de l'agent
`vibeflow/head`), état et avancement → `gsd-progress`, cadrage d'une étape → `gsd-discuss-phase`
puis `gsd-plan-phase`, comprendre l'existant → `gsd-map-codebase`.

Si le module `planning-core` n'est pas installé, lance d'abord `vibeflow-install`.
