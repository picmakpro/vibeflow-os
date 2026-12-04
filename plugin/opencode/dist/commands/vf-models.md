---
description: "Choisit le profil de modèles d'un lab OpenCode (venice, openrouter, direct) : montre le diff, écrit après confirmation."
agent: vibeflow
---
Règle les modèles des agents VibeFlow dans la configuration OpenCode. Arguments : `$ARGUMENTS` (un profil `venice`, `openrouter` ou `direct`, puis des options). Passe chaque argument tel quel à l'outil, chacun entre guillemets ; n'en invente aucun.

1. **Cible.** Si les arguments ne contiennent ni `--global`, ni `--project`, ni `--file <chemin>`, demande la cible avec l'outil `question` (globale par défaut, ou projet).
2. **Diff sans écriture.** Lance avec l'outil `shell` : `node "${VF_OPENCODE_ROOT}/tools/vf-config.mjs" models <arguments> --dry-run`. Montre le diff tel quel. Toute ligne `NON ÉCRIT` est rapportée avec sa raison, sans la contourner.
3. **Confirmation.** Demande avec l'outil `question` si on écrit. Un refus arrête proprement : rien n'est modifié.
4. **Écriture, seulement après la confirmation.** Relance la même ligne sans `--dry-run`, rapporte la sortie et le code de retour.

Rappels à donner à l'utilisateur :
- `node "${VF_OPENCODE_ROOT}/tools/vf-config.mjs" show <profil>` : lecture seule des modèles et des variables d'environnement manquantes.
- `--set <agent>=<fournisseur/modèle>` pour un agent, `--fallback <rôle>` pour basculer un rôle sur son repli, `--undo` pour revenir en arrière, `--with-providers` (opt-in) pour déclarer aussi les fournisseurs.
- Les clés ne sont jamais écrites dans le fichier : elles passent par `/connect` ou par une référence `{env:NOM}`.
- Un modèle n'est adopté qu'après mesure : `/vf-model-probe`.
