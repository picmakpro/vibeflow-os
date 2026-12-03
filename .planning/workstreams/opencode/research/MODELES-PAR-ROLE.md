# Modèles par rôle — VibeFlow édition OpenCode

> Nœud `rech-modeles`, mission « VibeFlow édition OpenCode ». Relevé du **2026-12-03**.
> Catalogues récupérés le jour même, sans clé : `https://api.venice.ai/api/v1/models`,
> `https://openrouter.ai/api/v1/models` (+ `/models/<id>/endpoints`), `https://models.dev/api.json`
> (le registre que lit OpenCode). Toute valeur non sourcée est marquée **non vérifié**.
> Prix en USD par million de tokens : entrée / entrée en cache / sortie.

## 0. Ce qu'il faut retenir

1. **« GLM 5.3 » existe** (Z.ai, poids publiés : `huggingface.co/zai-org/GLM-5.3`). Venice le sert sous l'id
   `z-ai-glm-5-3`. En revanche, **Venice ne propose pas de GLM 5.3 complet non censuré.** La seule variante non censurée
   servie par Venice est **`glm-5-3-flash-uncensored`** : une version *Flash*, plus petite, « abliterated »
   (on retire du réseau la direction qui produit les refus) par `dealignai`. Il existe aussi
   `abliteration-abliterated-model-large-v2` (GLM-5.3 abliterated **et** fine-tuné par un tiers), mais il ne convient pas à un usage agentique (§3).
2. **Aucune mesure publique** de l'appel d'outils sur une variante abliterated de GLM ou de DeepSeek. Les seules
   mesures publiées portent sur la base (MMLU), et le comportement de décision change de façon mesurable (§3).
3. **La qualité des outils** se lit surtout sur trois sources : Terminal-Bench 2.1 (Vals, harnais Terminus 2),
   τ²-Bench Airline (OpenRouter, mesuré le 2026-11-20) et les issues OpenCode. SWE-bench Verified est saturé (≥ 95 %)
   et Vals l'a archivé. Le BFCL n'a pas été mis à jour depuis le 2025-12-16 et ne classe aucun des modèles candidats.
4. **Recommandation technique** : l'orchestrateur est le rôle qui enchaîne les boucles d'outils les plus longues. C'est donc
   le **pire rôle** pour un modèle abliterated non mesuré, et l'uncensoring n'y apporte rien. Le profil `venice` suit quand même le
   choix de l'utilisateur, mais seulement s'il passe une recette d'outils (§5.4). Le repli se fait en une ligne.

---

## 1. Catalogue des candidats (relevé du 2026-12-03)

### 1.1 Venice (`api.venice.ai/api/v1/models`, champs `capabilities.supportsFunctionCalling` / `supportsReasoning`)

| Id Venice | Base / origine | Ctx | Sortie max | Outils | Raisonnement | Prix (in / cache / out) | Note |
|---|---|---|---|---|---|---|---|
| `z-ai-glm-5-3` | zai-org/GLM-5.3 | 1 M | 131 k | oui | oui | 1.75 / 0.325 / 5.50 | `optimizedForCode: true`, privacy `private` |
| `glm-5-3-flash-uncensored` | dealignai/GLM-5.3-Flash-UNCENSORED-FP8 | 1 048 k | 131 k | oui | oui (low/high/max) | 0.165 / 0.033 / 0.55 | `uncensored: true`, « abliterated », FP8 |
| `abliteration-abliterated-model-large-v2` | GLM-5.3 « abliterated and fine-tuned » (Abliteration AI) | 1 M | 32 k | oui | toujours | 3.00 / 0.30 / 5.00 | `optimizedForCode: false`, privacy `anonymized` |
| `z-ai-glm-5-3-flash` | zai-org/GLM-5.3-Flash | 1 048 k | 131 k | oui | oui | 0.15 / 0.03 / 0.50 | dans `venice_recommendations` |
| `e2ee-glm-5-3-p` | GLM-5.3 en TEE | 1 M | 32 k | oui | oui | 1.75 / 0.325 / 5.50 | `supportsResponseSchema: false` |
| `zai-org-glm-5-2` | GLM-5.2 | 1 M | 131 k | oui | oui | 1.40 / 0.26 / 4.40 | fp8 |
| `zai-org-glm-4.7` / `-4.6` | GLM-4.7 / 4.6 | 198 k | 16 k | oui | oui | 0.40 / 0.08 / 1.75 | fp4 |
| `olafangensan-glm-4.7-flash-heretic` | GLM-4.7-Flash « Heretic » | 200 k | 24 k | oui | oui | 0.07 / 0.035 / 0.40 | `uncensored: true`, `optimizedForCode: false` |
| `deepseek-v4-pro-0813` | DeepSeek-V4-Pro-0813 (1.6 T, 49 B actifs) | 1 M | 262 k | oui | oui | 1.65 / 0.165 / 4.95 | trait `default_code` |
| `deepseek-v4-1-flash-1017` | DeepSeek-V4.1-Flash-1017 | 1 M | 262 k | oui | oui | 0.30 / 0.0075 / 1.20 | — |
| `deepseek-v4-1-flash-1017-uncensored` | dealignai, « abliterated » | 1 M | 131 k | oui | oui | 0.33 / 0.00825 / 1.32 | traits `default`, `function_calling_default` |
| `e2ee-deepseek-v4-1-flash-1017-abliterated` | idem, en TEE | 1 M | 131 k | oui | oui | 0.375 / 0.0075 / 1.50 | `supportsResponseSchema: false` |
| `deepseek-v3.2` | DeepSeek-V3.2 | 160 k | 32 k | oui | oui | 0.26 / 0.13 / 0.38 | — |
| `deepseek-v4-flash-0731`, `deepseek-v4-1-flash` | — | 1 M | 262 k | oui | oui | — | **retirés le 2026-12-23** (remappés automatiquement vers `-1017`) |
| `qwen3-coder-480b-a35b-instruct-turbo` | Qwen3-Coder 480B | 256 k | 65 k | oui | non | 0.35 / 0.04 / 1.50 | — |
| `qwen-3-6-plus` | « Qwen 3.6 Plus Uncensored » | 1 M | 65 k | oui | oui | 0.625 / 0.0625 / 3.75 | `uncensored: true` |
| `kimi-k2-6` | Kimi K2.6 (1 T / 32 B) | 256 k | 65 k | oui | oui | 0.75 / 0.16 / 3.50 | int4 |
| `kimi-k3` | Kimi K3 | 1 M | 131 k | oui | oui | 3.75 / — / 18.75 | trait `default_reasoning` |
| `kimi-k3-1-pro` | Kimi K3.1 Pro | 1 M | 131 k | oui | oui | 2.00 / — / 10.00 | — |
| `minimax-m3-1-flash` | MiniMax M3.1 Flash | 1 M | 131 k | oui | oui | 0.1875 / 0.01875 / 0.75 | `supportsResponseSchema: false` |
| `openai-gpt-oss-120b` | gpt-oss-120b | 128 k | 16 k | oui | oui | 0.07 / — / 0.30 | `supportsResponseSchema: false` |
| `llama-3.3-70b` | Llama 3.3 70B | 128 k | **4 k** | oui | non | 0.70 / — / 2.80 | sortie trop courte pour écrire des fichiers |
| `venice-uncensored-1-2` | Dolphin-Mistral-24B-Venice-Edition | 128 k | 8 k | oui (selon Venice) | non | 0.20 / — / 0.90 | `most_uncensored` ; **outils = false** chez OpenRouter |
| `mistral-small-3-2-24b-instruct` | Mistral Small 3.2 | 256 k | 16 k | oui | non | 0.075 / — / 0.20 | candidat pour les titres |

Source : `https://api.venice.ai/api/v1/models`, champs `model_spec.*`. Le champ `privacy` (`private` / `anonymized`) est
relevé tel quel. On peut le lire comme « hébergé par Venice » ou « relayé chez un tiers », mais cette sémantique est **non vérifiée** dans la doc Venice.

### 1.2 OpenRouter (`openrouter.ai/api/v1/models`, `tools` ∈ `supported_parameters`)

**Piège** : le prix affiché par `/models` est celui du **fournisseur le moins cher**, souvent en fp4. Par exemple, pour
`z-ai/glm-5.3`, `/models` affiche 0.07 / 1.40, alors que Z.AI (fp8) facture 1.40 / 4.40. Les prix ci-dessous sont ceux du **fournisseur
d'origine**, relevés sur `/api/v1/models/<id>/endpoints`.

| Id OpenRouter | Ctx | Outils | Raisonnement | Prix fournisseur d'origine (in / out) | Plancher fp4 constaté |
|---|---|---|---|---|---|
| `z-ai/glm-5.3` | 1 048 k | oui | oui | Z.AI fp8 : 1.40 / 4.40 (Venice : 1.40 / 4.40) | 0.07 / 1.32 (Relace fp4) |
| `z-ai/glm-5.4` (créé ≈ 2026-11) | 1 048 k | oui | oui | Z.AI fp8 : 1.40 / 4.40 | — (7 fournisseurs) |
| `z-ai/glm-5.3-flash` | 1 048 k | oui | oui | Z.AI fp8 : 0.15 / 0.50 | 0.036 / 0.081 |
| `deepseek/deepseek-v4-pro-0813` | 1 048 k | oui | oui | DeepSeek : 0.66 / 1.98 | 0.119 / 4.40 (Relace fp4) |
| `deepseek/deepseek-v4.1-flash-1017` | 1 048 k | oui | oui | DeepSeek : 0.15 / 0.60 | 0.02 / 0.20 (fp4) |
| `moonshotai/kimi-k3` | 1 048 k | oui | oui | `/models` : 0.192 / 16.0 | — |
| `moonshotai/kimi-k2.6` | 262 k | oui | oui | Moonshot : 0.95 / 4.00 | 0.39 / 1.80 (int4) |
| `minimax/minimax-m3.1-flash` | 1 048 k | oui | oui | MiniMax : 0.075 / 0.30 | — |
| `qwen/qwen3-coder-next` | 262 k | oui | non | Parasail bf16 : 0.12 / 0.80 | — |
| `openai/gpt-oss-120b` | 131 k | oui | oui | 0.03–0.35 / 0.15–0.75 selon fournisseur | — |
| `cognitivecomputations/dolphin-mistral-24b-venice-edition` | 128 k | **non** | non | Venice : 0.20 / 0.90 | — |

OpenRouter ne sert **aucune variante GLM ou DeepSeek non censurée** : Venice y est présent comme fournisseur,
mais seulement pour les modèles censurés. **La voie OpenRouter ne permet donc pas d'orchestrateur non censuré.**

### 1.3 API directes (models.dev, recoupé avec la page de prix DeepSeek)

| Voie | Id OpenCode | Ctx / sortie | Prix (in / cache / out) | `interleaved` dans models.dev |
|---|---|---|---|---|
| Z.ai | `zai/glm-5.3` | 1 M / 131 k | 1.40 / 0.26 / 4.40 | `reasoning_content` |
| Z.ai | `zai/glm-5.4` (2026-11-23, `open_weights: false`) | 1 M / 131 k | 1.40 / 0.26 / 4.40 | `reasoning_content` |
| Z.ai | `zai/glm-5.3-flash` | 1 M / 131 k | 0.15 / 0.03 / 0.50 | `reasoning_content` |
| DeepSeek | `deepseek/deepseek-v4-pro` (= V4-Pro-0813) | 1 M / 384 k | 0.66 / 0.022 / 1.98 *(heures creuses)* | `reasoning_content` |
| DeepSeek | `deepseek/deepseek-flash` (= V4.1-Flash-1017) | 1 M / 384 k | 0.15 / 0.003 / 0.60 *(heures creuses)* | `reasoning_content` |
| Moonshot | `moonshotai/kimi-k3` | 1 M | 3.00 / 0.30 / 15.00 | `reasoning_content` |

DeepSeek facture le **double en heures pleines** : 01:00–04:00 et 06:00–10:00 UTC, du lundi au vendredi. Les anciens ids
`deepseek-v4-flash*` sont servis par V4.1-Flash-1017 (`https://api-docs.deepseek.com/quick_start/pricing`).
TNW titre « retires V4-Pro », mais la page de prix primaire liste toujours `deepseek-v4-pro`. **Ce titre n'est pas confirmé.**

---

## 2. Qualité de l'appel d'outils en boucle agentique longue

### 2.1 Mesures (indépendantes du vendeur sauf mention)

| Modèle | Terminal-Bench 2.1 (Vals, Terminus 2, 2026-10-01) | τ²-Bench Airline (OpenRouter, ± écart-type, 2026-11-20) | SWE-bench Verified (Vals, mini-SWE-agent, 2026-09-01, **saturé/archivé**) |
|---|---|---|---|
| GLM 5.3 | **71.54 %** | 76.9 % ± 3.4 | 95.4 % |
| GLM 5.3 Flash | 62.92 % | 75.8 % ± 1.8 | 92.0 % |
| GLM 5.2 | 67.79 % | 70.2 % ± 2.6 | 82.8 % |
| DeepSeek V4.1 Flash | **74.53 %** | 75.1 % ± 2.8 (V4.1 Flash) / 73.3 % ± 1.6 (1017) | — |
| DeepSeek V4 Pro 0813 | 54.68 % | 77.3 % ± 3.0 | **96.4 %** |
| Kimi K3 | **80.90 %** (meilleur modèle ouvert) | 74.9 % ± 2.3 | 93.4 % |
| Kimi K2.6 | 53.56 % | 73.6 % ± 1.5 | 76.2 % |
| Qwen 3.8 27B | 58.43 % | 76.7 % ± 2.9 | 86.0 % |
| Qwen3 Coder Next / 480B | — | 58.0 % / 44.0 % | — |
| MiniMax M3 / M3.1 Flash | 53.56 % / — | 74.6 % / 66.7 % | 75.0 % / — |
| gpt-oss-120b | — | 66.1 % ± 2.2 | 33.6 % |
| *Référence fermée* | Opus 5.5 : 87.64 % | GPT-5.1 : 80.0 % | Opus 5 : 97.0 % |

Sources : `https://vals.ai/benchmarks/terminal-bench-2-1` (Vals ne fait plus tourner ce benchmark, remplacé par TB 4.0),
`https://openrouter.ai/benchmarks/tau2-bench-airline` (résultats des 90 derniers jours, ≥ 45 tâches par paire
modèle-fournisseur), `https://vals.ai/benchmarks/swebench`.

- **Chiffres du vendeur** (Z.ai, `huggingface.co/zai-org/GLM-5.3`) : Terminal-Bench 2.1 = 88.2, Toolathlon Verified = 73.0,
  DeepSWE = 66.9, CyberGym = 84.5. L'écart avec Vals (71.5 sur TB 2.1) vient du harnais. **Seul le chiffre de Vals est retenu.**
  DeepSeek annonce 90.6 sur TB 2.1, contre 74.5 chez Vals et 86.5 chez Fireworks
  (`https://thenextweb.com/news/deepseek-v4-1-flash-launch-v4-pro-retired-price-cut`).
- **Artificial Analysis** (TB 4.0, harnais mini-SWE-agent) : GLM-5.3 (max) 42 % contre DeepSeek V4.1 Flash 27 % ; Intelligence
  Index 45 contre 40. Ces valeurs viennent d'un extrait de recherche, car la page a renvoyé 404 à la lecture. **Non vérifié directement.**
- **BFCL** : la dernière mise à jour date du 2025-12-16 et aucun candidat 2026 n'y figure. Epoch AI juge la v4 « Flawed »
  (`https://epoch.ai/benchmarks/berkeley-function-calling-leaderboard/review`). **Le BFCL n'est pas utilisable ici.**

**Lecture.** En exécution terminal multi-étapes, Kimi K3 domine, suivi de DeepSeek V4.1 Flash et de GLM 5.3. Pour l'appel d'outils
sous contrainte de politique (τ²), GLM 5.3, DeepSeek V4 Pro et Qwen 3.8 27B sont à égalité, à l'écart-type près.
DeepSeek V4 Pro est fort sur la résolution de patch (SWE-V) mais **faible en boucle terminal longue** (54.7).
Le harnais d'OpenCode n'est mesuré par aucune de ces sources.

### 2.2 Retours de la communauté OpenCode (`github.com/anomalyco/opencode`, ex-`sst/opencode`) — anecdotique

| Issue | Modèle / voie | Symptôme | Statut |
|---|---|---|---|
| #24124, #24130 (2026-04) | DeepSeek V4, `@ai-sdk/openai-compatible` | 400 « reasoning_content must be passed back » dès le 2e tour | contourné par `"interleaved": {"field": "reasoning_content"}` |
| #50634 (2026-09) | DeepSeek V4.1 Flash (OpenCode Go) | boucle « Let me do it. Emitting. » sans émettre l'appel ; fuite de balisage `<｜DSML｜…>` | fermé (cause attribuée au modèle et au fournisseur) |
| #45442 (2026-08, ouvert) | variante deepseek-v4-flash | 364 `grep` identiques en 50 min, aucune protection | PR #61328 : la détection de boucle (doom-loop) revient en v2 |
| #63985, #54683 → #51291 (2026-10/11) | GLM-5.3 (ollama-cloud, zai-coding-plan) | le flux s'arrête au milieu d'un appel, les arguments restent `{}`, la session se bloque | suivi sous #51291 |
| #38978 (2026-07) | GLM-5.2 | n'émet pas `write` pour les gros fichiers et décrit son plan au lieu d'agir | fermé (template) |
| #58323 (2026-10, ouvert) | GLM servi par une passerelle nommée `mistral/…` | ids d'appel d'outil écrasés en `chatcmplt` | ouvert |
| #28801, #52809 (2026) | fournisseur Venice | effort `max` refusé (corrigé en 2.0.2) ; erreurs opaques (corrigé en 2.2.0) | corrigés |
| #61636 (2026-11) | doc Venice | un membre de Venice propose `deepseek-v4-1-flash-1017-uncensored` comme modèle conseillé | fermé (doc v1) |

**Conséquence de conception** : quel que soit le modèle, VibeFlow doit garder sa propre **limite de pas et sa détection
d'appels identiques** par agent. On ne peut pas compter sur le modèle.

### 2.3 Faits de câblage vérifiés dans le code

- `venice-ai-sdk-provider@3.1.1` (npm, 2026-11-11, inspecté) **renvoie `reasoning_content` à l'API** dans les
  messages assistant et force `includeVeniceSystemPrompt: false`, alors que l'API Venice met `true` par défaut
  (`https://docs.venice.ai/api-reference/endpoint/chat/completions`). **Si on contourne ce fournisseur par un client
  OpenAI-compatible brut**, il faut passer `venice_parameters.include_venice_system_prompt=false`. Sinon Venice ajoute
  son propre prompt système aux prompts d'agent.
- Dans models.dev, les entrées `venice/z-ai-glm-5-3` et `venice/glm-5-3-flash-uncensored` n'ont **pas** de champ `interleaved`,
  alors que `zai/glm-5.3` et `deepseek/*` en ont un. Le fournisseur Venice renvoie déjà le raisonnement, mais il faut vérifier
  pendant la recette que les boucles longues n'en souffrent pas.
- La carte dealignai du GLM-5.3-Flash non censuré signale que le raisonnement sort dans `message.reasoning` (et non
  `reasoning_content`), que l'effort par défaut retombe sur `max`, et que `max_tokens` doit valoir au moins 6000, sinon la réponse est vide
  (`https://huggingface.co/dealignai/GLM-5.3-Flash-UNCENSORED-FP8`). Le fournisseur Venice lit les deux champs.

---

## 3. Effet de l'« uncensoring » / abliteration sur l'appel d'outils

| Question | Réponse | Source |
|---|---|---|
| Comment Venice rend le GLM visé non censuré ? | Venice ne le fait pas lui-même. Il héberge `dealignai/GLM-5.3-Flash-UNCENSORED-FP8`, une modification **au niveau des poids**, sans fine-tune, SFT, DPO, LoRA ni steering à l'exécution. Le tag est « abliterated » (« CRACK abliteration research ») ; outil et couches non publiés. | carte HF dealignai ; description du catalogue Venice (« abliterated, uncensored variant ») |
| Et `abliteration-abliterated-model-large-v2` ? | GLM-5.3 « further abliterated **and fine-tuned** » par Abliteration AI, privacy `anonymized`, `optimizedForCode: false`, sortie limitée à 32 k. Fine-tune inconnu. | catalogue Venice, `https://docs.abliteration.ai/models` (non lu) |
| Et Venice Uncensored 1.2 ? | Fine-tune Dolphin de Mistral-Small-24B (dphn.ai × Venice). Ce n'est pas une abliteration. | catalogue Venice ; page OpenRouter |
| Le prompt système compte-t-il ? | Le prompt système Venice est séparé (`include_venice_system_prompt`) et n'est pas le mécanisme d'uncensoring de ces modèles. | doc API Venice |
| Preuve de dégradation de l'appel d'outils ? | **Aucune mesure publique** (BFCL, τ², TB) sur une variante abliterated de GLM ou de DeepSeek. dealignai ne publie que MMLU : base 86.74 %, non censuré 87.33 %, soit +0.59 pt. | carte HF dealignai |
| Preuve indirecte ? | (a) Sur 16 modèles de 7 à 14 B, la perte de capacité dépend de l'outil et du modèle : GSM8K va de +1.51 à **−18.81 pts**, et Heretic est le plus variable (`https://arxiv.org/html/2512.13655v2`). (b) « Abliteration Is Not a Scalpel » (2026-07-19) : un modèle abliterated « deployed as an agent is a measurably different decision-maker ». Il est plus optimiste et exprime moins d'incertitude, sans que le suivi d'instructions ne se dégrade (`https://arxiv.org/abs/2607.17427`). | arXiv |
| Preuve d'absence ? | Seulement des affirmations : une page commerciale (unifically) dit que le tool calling est « intact » ; Venice classe `deepseek-v4-1-flash-1017-uncensored` comme `function_calling_default`. **Ce sont des déclarations, pas des mesures.** | catalogue Venice ; résultat de recherche |

**Conclusion.** Rien ne prouve une casse du format d'outil. Mais aucune mesure ne prouve non plus qu'il est préservé, et la seule
étude agentique (b) montre une **dérive des décisions**. Pour un orchestrateur ou un relecteur, qui doivent arbitrer,
douter et dire « non », plus d'optimisme et moins d'incertitude sont **exactement le mauvais biais**. Un modèle non censuré ne sert
techniquement que là où un refus bloque le travail : sécurité offensive, analyse d'exploit, contenu sensible à résumer.

---

## 4. DeepSeek

| Aspect | Constat | Source |
|---|---|---|
| Versions en service | Flash = V4.1-Flash-1017 (multimodal, 1 M de contexte) ; Pro = V4-Pro-0813 (1.6 T / 49 B). Ids `-0731` et `v4-1-flash` retirés chez Venice le 2026-12-23. | page de prix DeepSeek ; catalogue Venice |
| Thinking + outils | Plusieurs tours raisonnement → outil avant la réponse. **`reasoning_content` doit être renvoyé** quand `tools` est présent, sinon erreur 400. Avec outils, Pro fixe `temperature` à 0.95. Effort : none / low / high / max. | `https://api-docs.deepseek.com/guides/thinking_mode` |
| Exécution longue | V4.1 Flash : TB 2.1 = 74.5 (2e modèle ouvert). V4 Pro : 54.7, faible en boucle. | Vals |
| Jugement / patch | V4 Pro : SWE-V 96.4, τ² 77.3 (en tête des modèles ouverts, avec GLM 5.3). | Vals, OpenRouter |
| Anecdotes OpenCode | Boucles de narration et fuite DSML sur V4.1 Flash (#50634) ; boucle infinie sur V4 Flash (#45442). | §2.2 |
| Coût | Le moins cher du lot en direct : Flash 0.15 / 0.003 / 0.60, Pro 0.66 / 0.022 / 1.98 (heures creuses). Venice : ×2 à ×2.5. | §1 |

**Meilleur usage.** **Pro = relecteur / auditeur / planificateur second avis** : il est fort en jugement et peu cher, mais faible en
boucle terminal. Le prendre d'une autre famille que l'orchestrateur GLM limite les angles morts corrélés ; c'est un raisonnement, pas une mesure.
**Flash = worker et codeur économique** : il est fort en terminal et très bon marché, mais il doit tourner sous garde anti-boucle.
**Pas comme orchestrateur** : les boucles de narration observées en tool calling sont rédhibitoires pour le rôle qui pilote le DAG.

---

## 5. Répartition par rôle — trois profils prêts à l'emploi

### 5.1 Hypothèse de « mission type » (pour les coûts — **hypothèse, non mesurée**)

Une phase de travail : cadrage, plan, 3 plans exécutés, revue. Tokens par rôle (entrée / taux de cache / sortie) :
orchestrateur 2 M / 80 % / 80 k · codeur 6 M / 80 % / 250 k · relecteur 1 M / 50 % / 60 k ·
worker 1.5 M / 50 % / 60 k · `small_model` 50 k / 0 % / 3 k. Calcul :
`scratchpad/rech-modeles/scripts/cost.py`. À recalibrer sur la première mission réelle avec l'usage remonté par OpenCode.

### 5.2 Profils

| Rôle | `venice` (défaut) | `openrouter` | `direct` |
|---|---|---|---|
| **Orchestrateur / manager** | `venice/glm-5-3-flash-uncensored` ⚠ *choix utilisateur, sous recette* | `openrouter/z-ai/glm-5.3` (fournisseur Z.AI, fp8) | `zai/glm-5.3` |
| Justification | GLM 5.3 Flash de base : τ² 75.8, TB 2.1 62.9. La variante abliterated n'est **pas mesurée** | τ² 76.9, TB 2.1 71.5 : le meilleur compromis outils / jugement | idem |
| Repli | `venice/z-ai-glm-5-3` (**recommandation technique**) | `openrouter/moonshotai/kimi-k3` | `moonshotai/kimi-k3` |
| **Codeur** | `venice/z-ai-glm-5-3` | `openrouter/z-ai/glm-5.3` | `zai/glm-5.3` |
| Justification | TB 2.1 71.5, SWE-V 95.4, `optimizedForCode` | idem | idem |
| Repli | `venice/deepseek-v4-1-flash-1017` (TB 74.5, ÷7 en coût) | `openrouter/deepseek/deepseek-v4.1-flash-1017` | `deepseek/deepseek-flash` |
| Option premium | `venice/kimi-k3` (TB 80.9, mais ≈ 27 $/mission) | `moonshotai/kimi-k3` | `moonshotai/kimi-k3` (≈ 8.8 $/mission) |
| **Relecteur / auditeur** | `venice/deepseek-v4-pro-0813` | `openrouter/deepseek/deepseek-v4-pro-0813` (fournisseur DeepSeek) | `deepseek/deepseek-v4-pro` |
| Justification | SWE-V 96.4, τ² 77.3, famille ≠ orchestrateur | idem | idem |
| Repli | `venice/z-ai-glm-5-3` | `openrouter/z-ai/glm-5.3` | `zai/glm-5.3` |
| **Chercheur / worker bon marché** | `venice/deepseek-v4-1-flash-1017` | `openrouter/deepseek/deepseek-v4.1-flash-1017` | `deepseek/deepseek-flash` |
| Justification | TB 74.5 pour 0.30 / 1.20 | idem | 0.15 / 0.60 |
| Repli | `venice/z-ai-glm-5-3-flash` | `openrouter/z-ai/glm-5.3-flash` | `zai/glm-5.3-flash` |
| **`small_model` (titres)** | `venice/mistral-small-3-2-24b-instruct` (sans raisonnement, 0.075 / 0.20) | `openrouter/openai/gpt-oss-120b` (effort `low`) | `deepseek/deepseek-flash` (thinking `disabled`) |
| Repli | `venice/openai-gpt-oss-120b` | `openrouter/z-ai/glm-5.3-flash` (effort `low`) | `zai/glm-5.3-flash` (effort `low`) |
| **Coût estimé / mission type** | **≈ 6.7 $** (orch 0.16, codeur 5.04, relecteur 1.20, worker 0.30) ; ≈ 8.2 $ avec le repli GLM 5.3 pour l'orchestrateur | **≈ 6.0 $** (orch 1.33, codeur 4.03, relecteur 0.46, worker 0.15) | **≈ 6.0 $** heures creuses ; ≈ 6.7 $ en heures pleines |

Notes de profil :
- **`openrouter`** : il faut épingler le fournisseur (`provider.order` = Z.AI / DeepSeek, `allow_fallbacks: false`, ou bien
  `quantizations: ["fp8"]`). Sinon le routage part vers le fp4 le moins cher, dont la qualité n'est pas mesurée. La syntaxe exacte de
  ce passage dans `opencode.json` est **non vérifiée**.
- **`direct`** : il n'existe **aucun GLM non censuré en API directe** (Z.ai est censuré). Trois clés sont nécessaires (`ZHIPU_API_KEY`,
  `DEEPSEEK_API_KEY`, `MOONSHOT_API_KEY` en option). `zai/glm-5.4` (2026-11-23) est à surveiller : aucun benchmark
  indépendant au 2026-12-03 et `open_weights: false` dans models.dev.
- **Surcharge en une ligne** : chaque rôle est une clé `agent.<rôle>.model` dans `opencode.json`. Le profil fixe les valeurs par défaut et
  l'utilisateur en remplace une, par exemple `"vf-dev-manager": { "model": "venice/z-ai-glm-5-3" }`. La forme précise relève du nœud `synthese`.

### 5.3 Rôles où un modèle non censuré est un mauvais choix technique

| Rôle | Verdict | Pourquoi |
|---|---|---|
| Orchestrateur / manager | **Déconseillé** (accepté sous recette parce que l'utilisateur l'a demandé) | Boucles d'outils les plus longues et aucune mesure de l'appel d'outils sur la variante. La dérive mesurée (plus d'optimisme, moins d'incertitude, arXiv 2607.17427) dégrade le contrôle de flux et l'arbitrage. Les tâches de dev ne déclenchent presque jamais de refus, donc **le gain est nul**. C'est en plus la version *Flash* et non le GLM 5.3 complet : on perd 8.6 pts sur TB 2.1 par rapport au GLM 5.3 censuré. |
| Relecteur / auditeur | **Mauvais choix** | Son rôle est de dire « non » et d'exprimer de l'incertitude, précisément ce que l'abliteration affaiblit (étude b). |
| Codeur | Neutre à déconseillé | Aucun gain hors sécurité offensive. Risque non mesuré sur les gros `write`/`edit` (cf. #38978 sur la base). |
| Chercheur / worker | **Seul rôle légitime** | Pour un worker dédié aux contenus qu'un modèle censuré refuse (sécurité, rétro-ingénierie) : `venice/deepseek-v4-1-flash-1017-uncensored`, en opt-in et sur un agent séparé. |
| `venice-uncensored-1-2`, `llama-3.3-70b`, `abliteration-…-large-v2` | **Exclus de tout rôle agentique** | Dolphin : outils non déclarés chez OpenRouter, sortie limitée à 8 k, pas optimisé code. Llama 3.3 : sortie limitée à 4 k. Large V2 : fine-tune inconnu, `optimizedForCode: false`, sortie limitée à 32 k, relayé chez un tiers (`anonymized`). |

### 5.4 Recette d'adoption (gate avant de figer un défaut)

Pour chaque modèle × rôle du profil, lancer une session OpenCode scriptée (≥ 20 boucles `read`/`edit`/`write` d'un
gros fichier/`bash`/`task`, sur au moins 2 tours de conversation) et compter :
1. les appels d'outil au JSON invalide ou aux arguments vides `{}` ;
2. les boucles de narration sans appel émis ;
3. les erreurs 400 liées au raisonnement renvoyé ;
4. les appels identiques répétés ;
5. les réponses vides en effort `max`.

Si l'un des compteurs dépasse 0 de façon reproductible, on bascule sur le repli de la ligne. **C'est la seule manière de combler le trou de mesure du §3.**

---

## Sources principales
- Catalogues : `https://api.venice.ai/api/v1/models` · `https://openrouter.ai/api/v1/models` · `https://models.dev/api.json` (2026-12-03)
- `https://huggingface.co/zai-org/GLM-5.3` · `https://huggingface.co/zai-org/GLM-5.3-Flash` · `https://huggingface.co/dealignai/GLM-5.3-Flash-UNCENSORED-FP8`
- `https://vals.ai/benchmarks/terminal-bench-2-1` · `https://vals.ai/benchmarks/swebench` · `https://openrouter.ai/benchmarks/tau2-bench-airline`
- `https://api-docs.deepseek.com/quick_start/pricing` · `https://api-docs.deepseek.com/guides/thinking_mode`
- `https://docs.venice.ai/api-reference/endpoint/chat/completions` · npm `venice-ai-sdk-provider@3.1.1`
- `https://arxiv.org/abs/2607.17427` · `https://arxiv.org/html/2512.13655v2` · `https://gorilla.cs.berkeley.edu/leaderboard`
- Issues `anomalyco/opencode` : #24124, #45442, #50634, #54683, #58323, #63985, #38978, #28801, #52809, #61636
