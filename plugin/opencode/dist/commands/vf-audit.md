---
description: "Lance l'audit de conformité complet du lab (densité agents, dette mémoire, infrastructure, architecture des process) via l'agent vibeflow-validator."
---
<!-- vf-opencode-notice -->
Édition OpenCode : « dispatcher » veut dire lancer un `subagent` asynchrone puis finir son tour ; le résultat revient dans un `<background-result>`, et seul `state="completed"` vaut rapport final.
Il n'y a ni réveil par message ni arrêt de tâche : la boucle est bornée par `steps`. Une « remontée à la session principale » est le bloc typé final de l'agent, relayé par `vibeflow`.
« Head », « manager » et les rôles notés `vibeflow/head`, `vibeflow/dev-manager`, `vibeflow/design-head`, `vibeflow/design-manager` (vibeflow-head, vf-dev-manager, vibeflow-design, vf-design-manager dans l'édition Claude) sont des rôles de l'agent primaire `vibeflow`, jamais des agents à dispatcher : « dispatcher » l'un d'eux veut dire que `vibeflow` bascule de rôle (il lit `opencode-roles/<rôle>.md`), jamais qu'il lance un `subagent`.
Les questions à l'utilisateur ne passent que par `vibeflow` (outil `question`).
Les textes ci-dessous sont réécrits depuis les sources de l'édition Claude : un nom d'outil ou de chemin y a été remplacé par son équivalent OpenCode.
<!-- /vf-opencode-notice -->


Tu dois déléguer à l'agent **`vibeflow-validator`** (auditeur de conformité méthodologique, 5 phases).

Focus éventuel : $ARGUMENTS

Lance l'agent `vibeflow-validator` via l'outil subagent. Il orchestre les 5 audits (infrastructure,
densité agents ADR-029, dette documentaire + mémoire, architecture d'audit des process P8/ADR-036,
synthèse) et produit un rapport `reports/validator/YYYY-MM-DD-validator.md` avec score et
recommandations. **Il détecte et propose, il ne corrige jamais sans validation humaine** (ADR-031).

Si l'agent `vibeflow-validator` n'est pas installé dans ce lab, lance d'abord `vibeflow-install`
(ou indique `/vibeflow-install`) pour installer le module `validator`.
