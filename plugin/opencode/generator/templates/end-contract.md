## Contrat de fin (édition OpenCode)

- Ton dernier message est ton rapport : il se termine par un bloc typé `{ "statut": "passed|gaps_found|human_needed|blocked", "findings": [...], "noeuds_debloques": [...] }` écrit en texte final.
- Aucun appel d'outil après ce bloc : une fois le rapport écrit, ton tour est fini.
- Bloqué (question à poser, outil absent, profondeur atteinte) : rends `blocked` ou `human_needed` puis finis ton tour.
- Tu ne poses aucune question (l'outil `question` est refusé aux sous-agents) et tu n'attends aucun message (il n'y a pas de réveil).
