---
description: "Point d'entrée VibeFlow — configurer, vérifier, mettre à jour ou migrer le lab via l'orchestrateur méta (vibeflow-conductor). Tape /vibeflow puis ta demande."
---
<!-- vf-opencode-notice -->
Édition OpenCode : « dispatcher » veut dire lancer un `subagent` asynchrone puis finir son tour ; le résultat revient dans un `<background-result>`, et seul `state="completed"` vaut rapport final.
Il n'y a ni réveil par message ni arrêt de tâche : la boucle est bornée par `steps`. Une « remontée à la session principale » est le bloc typé final de l'agent, relayé par `vibeflow`.
« Head », « manager » et les rôles notés `vibeflow/head`, `vibeflow/dev-manager`, `vibeflow/design-head`, `vibeflow/design-manager` (vibeflow-head, vf-dev-manager, vibeflow-design, vf-design-manager dans l'édition Claude) sont des rôles de l'agent primaire `vibeflow`, jamais des agents à dispatcher : « dispatcher » l'un d'eux veut dire que `vibeflow` bascule de rôle (il lit `opencode-roles/<rôle>.md`), jamais qu'il lance un `subagent`.
Les questions à l'utilisateur ne passent que par `vibeflow` (outil `question`).
Les textes ci-dessous sont réécrits depuis les sources de l'édition Claude : un nom d'outil ou de chemin y a été remplacé par son équivalent OpenCode.
<!-- /vf-opencode-notice -->


Tu dois déléguer à l'agent **`vibeflow-conductor`** (orchestrateur méta et gardien du lab).

Demande de l'utilisateur : $ARGUMENTS

Lance l'agent `vibeflow-conductor` via l'outil subagent en lui transmettant cette demande verbatim. Il
route vers la bonne action (créer un lab, installer/désinstaller un module, vérifier la conformité,
mettre à jour / migrer, traiter une escalade de cohérence) et délègue aux briques outillées. Il ne
fait jamais le travail métier — il configure et garde le lab.

Si la demande est vide, demande en une phrase ce que l'utilisateur veut faire (créer un lab, vérifier,
mettre à jour…) puis délègue.

**Garde-fou d'installation** : si l'agent `vibeflow-conductor` n'est pas disponible dans ce lab
(absent de `.opencode/agents/`), c'est que les modules VibeFlow ne sont pas encore posés. Invoque
alors le skill `vibeflow-install` (ou indique à l'utilisateur de lancer `/vibeflow-install`) pour
installer le module `conductor`, puis relance la délégation.
