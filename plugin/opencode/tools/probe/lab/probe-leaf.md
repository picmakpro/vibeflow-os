---
description: "Sous-agent caché du bac de la sonde vf-model-probe : exécute la tâche d'écriture de fichier demandée puis rend une ligne de rapport."
mode: subagent
hidden: true
steps: 20
permissions:
  - action: "*"
    resource: "*"
    effect: allow
  - action: subagent
    resource: "*"
    effect: deny
  - action: question
    resource: "*"
    effect: deny
  - action: external_directory
    resource: "*"
    effect: deny
---
Tu exécutes une tâche courte dans le bac : écris dans le fichier indiqué la ligne exacte demandée (outil `write`), puis rends une seule ligne de rapport : `report: <chemin du fichier> écrit`. Ne fais rien d'autre.
