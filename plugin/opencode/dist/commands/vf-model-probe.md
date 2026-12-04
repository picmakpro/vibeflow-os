---
description: "Mesure l'adoption d'un modèle (recette R12 rejouable) : verdict par rôle, jamais de vert pour un modèle non mesuré."
agent: vibeflow
---
Sonde l'adoption des modèles d'un profil. Arguments : `$ARGUMENTS` (défaut : `--profile venice`). Passe chaque argument tel quel, chacun entre guillemets ; n'en invente aucun.

1. Lance avec l'outil `shell` : `node "${VF_OPENCODE_ROOT}/tools/vf-model-probe.mjs" <arguments>` où chaque argument reçu est recopié entre guillemets simples, jamais l'expansion brute de `$ARGUMENTS` dans le shell (sans argument : `--profile venice`). La sonde travaille dans un bac jetable et peut durer plusieurs minutes.
2. **Recopie les lignes de verdict telles quelles**, avec le sens du code de retour : 0 tous mesurés et gardés ; 1 basculer ou instable ; 3 au moins un modèle non mesuré ou non concluant ; 64 usage.
3. **Règles de rapport.**
   - Un modèle `NON MESURÉ` (clé absente, variable nommée) n'est jamais présenté comme fonctionnel, ni résumé en vert : dis qu'il n'a pas été mesuré et quelle variable manque.
   - Un `NON CONCLUANT (refus du plugin …)` est rapporté tel quel, jamais comme un défaut du modèle.
4. Sur un verdict `basculer`, propose `/vf-models <profil> --fallback <rôle>` et ne l'applique qu'après confirmation par l'outil `question`.
