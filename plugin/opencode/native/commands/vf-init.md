---
description: "Initialise VibeFlow sous OpenCode : constate la version, propose le moteur gsd-core, l'installe après confirmation, pose la profondeur 2."
agent: vibeflow
---
Initialise VibeFlow pour OpenCode. Suis ces étapes dans l'ordre, sans en sauter ni en réordonner aucune. Arguments éventuels : $ARGUMENTS

1. **Version.** Lance `opencode --version` avec l'outil `shell`. Il faut OpenCode 2.4 ou plus. Sinon, arrête-toi : explique qu'il faut migrer vers OpenCode 2 (la V1 n'est pas prise en charge) et ne fais rien d'autre.
2. **Plugin chargé.** Lance `printenv VF_OPENCODE_ROOT`. Si la sortie est vide, arrête-toi : « plugin VibeFlow non chargé » (vérifie la déclaration du plugin dans `opencode.jsonc`, puis relance OpenCode). La racine absolue du module est aussi donnée dans le contexte de démarrage.
3. **Proposition, sans rien installer.** Montre ce que l'installation ferait, en simulation :
   `VF_RUNTIME=opencode VF_ENSURE_DRY_RUN=1 VF_ENSURE_FORCE=1 bash "${VF_OPENCODE_ROOT}/dist/scripts/ensure-deps.sh"`
   Recopie telle quelle la ligne `npx -y @opengsd/gsd-core@^1 --opencode --global` qu'elle affiche, ainsi que les autres dépendances qu'elle signale. Rien n'est installé à ce stade.
4. **Confirmation.** Demande avec l'outil `question` : installer le moteur en portée globale (recommandé), en portée projet, ou annuler. Un refus ou une annulation arrête proprement : dis qu'aucune modification n'a été faite, et n'exécute ni l'étape 5 ni l'étape 6.
5. **Application, seulement après la confirmation.** Portée globale : `VF_RUNTIME=opencode VF_SCOPE=user bash "${VF_OPENCODE_ROOT}/dist/scripts/ensure-deps.sh"` ; portée projet : `VF_RUNTIME=opencode VF_SCOPE=project bash "${VF_OPENCODE_ROOT}/dist/scripts/ensure-deps.sh"`. Rapporte la sortie et le code de retour tels quels.
6. **Profondeur de sous-agents.** Pose `experimental.subagent_depth: 2` : `node "${VF_OPENCODE_ROOT}/tools/vf-config.mjs" depth --global` (ou `--project` si la portée projet a été choisie). Rapporte la ligne écrite, ou « rien à faire » si la valeur était déjà posée.
7. **Suite, en propositions seulement.** Propose `/vf-models venice` (profil par défaut ; `openrouter` ou `direct` au choix), la cartographie du code si le dossier en contient, et `gsd-new-project` uniquement sur confirmation explicite de l'utilisateur, jamais de ta propre initiative ni en autonomie. N'en lance aucune sans accord.

Limites : cette commande ne crée ni agent ni skill de lab, et ne touche à aucune clé API.
