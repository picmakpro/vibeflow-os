# PROVIDERS — VibeFlow édition OpenCode : fournisseurs, modèles, mécanique de choix

> Nœud `rech-providers`, mission « VibeFlow édition OpenCode ». Relevé du **2026-12-03**, endpoints publics,
> aucune clé. Les catalogues bougent chaque semaine (Venice le dit lui-même) : chaque id ci-dessous est
> **daté du relevé** et doit être relu à l'exécution (`GET /models`), jamais figé de mémoire.
> Copies brutes du relevé : `/private/tmp/claude-501/s/138798430517/scratchpad/rech-providers/dl/`.

## 0. Ligne OpenCode visée — à trancher avant toute config

| Ligne | Version | Installeur | Format de config | Preuve |
|---|---|---|---|---|
| **OpenCode 1** | `opencode-ai@1.19.6` (npm `latest`, 2026-11-17 ; release GitHub `v1.19.6`) | standard | `provider` / `npm` / `options` / `small_model` / `agent` | https://registry.npmjs.org/opencode-ai , https://opencode.ai/v1/docs/config/ |
| OpenCode 2 | ligne séparée | `curl -fsSL https://opencode.ai/v2/install \| bash` | `providers` / `package` / `settings` / `agents.title.model` | https://opencode.ai/docs/providers , https://opencode.ai/docs/migrate-v1 |

- `https://opencode.ai/docs/*` documente **la V2** ; la V1 vit sous `https://opencode.ai/v1/docs/*`.
- La V2 **lit toujours le format V1** (« The V1 config format remains supported », migrate-v1). Le guide
  Venice le confirme : « OpenCode 2 still reads the OpenCode 1 config format »
  (https://docs.venice.ai/guides/integrations/opencode).
- **Reco** : écrire en **format V1**. C'est la ligne installée par défaut et elle tourne aussi sous V2. Tous les blocs ci-dessous sont en V1.

## 1. Venice AI — l'API

| Point | Valeur | Source |
|---|---|---|
| Base URL | `https://api.venice.ai/api/v1` (pas `venice.ai`, qui sert l'app web) | https://docs.venice.ai/api-reference/api-spec.md |
| Compatibilité | « implements the OpenAI API specification » : `/chat/completions` (streaming SSE, `stream_options`), `/responses` | idem + https://docs.venice.ai/llms.txt |
| Auth | `Authorization: Bearer <clé>`. Clés `INFERENCE` ou `ADMIN` ; une clé INFERENCE suffit | api-spec.md § Key types |
| Variable d'env | `VENICE_API_KEY` (convention docs Venice, `env` de models.dev, provider natif OpenCode) | https://models.dev/api.json `.venice.env` |
| Discovery sans clé | `GET /models`, `GET /models/traits`, `GET /models/compatibility_mapping` sont **publics** (vérifié : HTTP 200 sans clé) | api-spec.md § Authentication |
| Tool calling | OpenAI-compatible (`tools`, `tool_choice`, `message.tool_calls`) ; support **par modèle** (`supportsFunctionCalling`) | https://docs.venice.ai/guides/features/function-calling.md |
| `parallel_tool_calls` | booléen, **défaut `true`** dans le schéma chat | https://api.venice.ai/api/v1/swagger.yaml (l. 1744) ; https://docs.venice.ai/guides/features/tool-using-agent.md |
| Reasoning | renvoyé dans `message.reasoning_content` / `delta.reasoning_content` ; `reasoning_effort` (`none`…`max`) selon `reasoningEffortOptions` du modèle | https://docs.venice.ai/guides/features/reasoning-models.md |
| Prompt caching | automatique sur les modèles éligibles ; `prompt_cache_key` comme indice de routage | api-spec.md § Prompt Caching |

### `venice_parameters` : ce qui compte pour un agent de code

| Paramètre | Défaut API | Pour VibeFlow |
|---|---|---|
| `include_venice_system_prompt` | **`true`** | **À désactiver.** Par défaut, Venice **ajoute son propre prompt système** à celui du client (« Your system prompts are appended to Venice's defaults »), et ce prompt viendrait polluer celui de nos agents de gouvernance. **Le provider natif OpenCode le coupe déjà** : `venice-ai-sdk-provider` met `includeVeniceSystemPrompt` à `false` par défaut (vérifié dans le code publié 2.1.1 et 3.1.1, `dist/index.js`). Avec un provider `openai-compatible` fait main, il reste à `true` : voir §3 |
| `enable_web_search` | `off` | Laisser `off`, car c'est payant à l'usage et non déterministe. OpenCode a ses propres outils web |
| `disable_thinking` / `strip_thinking_response` | `false` | OpenCode s'en sert lui-même : pour `small_model` (génération des titres), il envoie `veniceParameters.disableThinking: true` (`packages/opencode/src/provider/transform.ts`, l. 1407-1409, tag v1.19.6) |
| `enable_e2ee` | — | Ne concerne que les modèles `e2ee-*`, absents de models.dev (voir §2) |
| `character_slug`, `enable_x_search`, `enable_web_scraping`, `enable_web_citations` | off | Hors sujet pour un agent de code |

Venice accepte aussi les paramètres **en suffixe de l'id de modèle** : `<id>:include_venice_system_prompt=false&enable_web_search=off`
(https://docs.venice.ai/api-reference/endpoint/chat/model_feature_suffix.md). C'est utile quand le client ne laisse pas toucher au corps de la requête.

### Limites de débit

- **Pas de grille publique par palier** : les limites varient « by model and tier ». On les lit avec la clé :
  `GET /api_keys/rate_limits` (types `RPM`, `TPM`, `RPD`, par `apiModelId`). En-têtes `x-ratelimit-*` (reset en **ms** Unix).
  Le palier « Partner » s'obtient sur demande (support@venice.ai). Source : https://docs.venice.ai/api-reference/rate-limiting.md
- **Budgets d'erreur** (429), comptés par modèle et par clé, sur des fenêtres de 30 s : **50 requêtes en échec** ;
  **200 requêtes « feature non supportée »**, par exemple **tool calling demandé à un modèle sans `supportsFunctionCalling`**.
  → Un agent qui boucle sur un modèle sans outils se fait couper : chaque agent VibeFlow doit avoir un modèle `supportsFunctionCalling: true`.

## 2. Catalogue Venice exact (texte) — `GET https://api.venice.ai/api/v1/models?type=text`, 2026-12-03

Le catalogue est public et compte **136 modèles texte**. `?type=text` rend le même contenu que `/models`. Prix en USD par million de tokens (entrée/sortie).
FC = `supportsFunctionCalling`, R = `supportsReasoning`. Les traits viennent de `GET /models/traits`.

**Traits courants** (https://api.venice.ai/api/v1/models/traits) : `default` = `app_default` = `function_calling_default` =
`deepseek-v4-1-flash-1017-uncensored` · `default_code` = `deepseek-v4-pro-0813` · `most_uncensored` = `venice-uncensored-1-2` ·
`default_reasoning` = `kimi-k3` · `most_intelligent` = `grok-4-7` · `default_vision` = `qwen-3-8-27b`.

### 2a. Famille GLM (toutes les entrées)

| id exact | Nom | Ctx | Sortie max | FC | R | Code¹ | Non censuré² | Confid.³ | $ in/out |
|---|---|---|---|---|---|---|---|---|---|
| `z-ai-glm-5-3` | GLM 5.3 | 1 000 000 | 131 072 | ✓ | ✓ | ✓ | **non** | private | 1.75 / 5.5 |
| `z-ai-glm-5-3-flash` | GLM 5.3 Flash | 1 048 576 | 131 072 | ✓ | ✓ | ✓ | non | private | 0.15 / 0.5 |
| **`glm-5-3-flash-uncensored`** | **GLM 5.3 Flash Uncensored** | 1 048 576 | 131 072 | ✓ | ✓ (effort low/high/max) | ✓ | **oui** (abliterated) | private | 0.165 / 0.55 |
| `abliteration-abliterated-model-large-v2` | Abliterated Large V2 (base **GLM-5.3**, tiers Abliteration AI) | 1 000 000 | 32 768 | ✓ | ✓ (toujours actif, pas d'effort) | **✗** | oui | anonymized | 3 / 5 |
| `e2ee-glm-5-3-p` | GLM 5.3 (TEE/E2EE) | 1 000 000 | 32 768 | ✓ | ✓ | ✓ | non | private, E2EE | 1.75 / 5.5 |
| `e2ee-glm-5-3-flash` | GLM 5.3 Flash (TEE/E2EE) | 1 000 000 | 32 768 | ✓ | ✓ | ✓ | non | private, E2EE | 0.16 / 0.54 |
| `zai-org-glm-5-2` | GLM 5.2 | 1 000 000 | 131 072 | ✓ | ✓ | ✓ | non | private | 1.4 / 4.4 |
| `z-ai-glm-5-turbo` | GLM 5 Turbo | 200 000 | 32 768 | ✓ | ✓ | ✓ | non | anonymized | 1.2 / 4 |
| `z-ai-glm-5v-turbo` | GLM 5V Turbo | 200 000 | 32 768 | ✓ | ✓ | ✓ | non | anonymized | 1.5 / 5 |
| `olafangensan-glm-4.7-flash-heretic` | GLM 4.7 Flash Heretic | 200 000 | 24 000 | ✓ | ✓ | ✗ | oui | private | 0.07 / 0.4 |
| `zai-org-glm-4.7` | GLM 4.7 | 198 000 | 16 384 | ✓ | ✓ | ✗ | non | private | 0.4 / 1.75 |
| `zai-org-glm-4.6` | GLM 4.6 | 198 000 | 16 384 | ✓ | ✓ | ✗ | non | private | 0.43 / 1.75 |

¹ `capabilities.optimizedForCode`. ² Étiquette « Uncensored » de https://docs.venice.ai/models/text.md (colonne des traits).
³ `model_spec.privacy`. « anonymized » signifie un modèle tiers routé, métadonnées retirées ; « private » signifie zéro rétention (llms.txt).

### 2b. Modèles « non censurés » (étiquette Uncensored de la doc), tous

| id exact | Nom | Ctx | FC | R | Code | $ in/out | Note |
|---|---|---|---|---|---|---|---|
| `deepseek-v4-1-flash-1017-uncensored` | DeepSeek V4.1 Flash 1017 Uncensored | 1M | ✓ | ✓ | ✓ | 0.33 / 1.32 | **défaut Venice** (`default`, `function_calling_default`) |
| `deepseek-v4-1-flash-uncensored` | DeepSeek V4.1 Flash Uncensored | 1M | ✓ | ✓ | ✓ | 0.33 / 1.32 | abliterated |
| `glm-5-3-flash-uncensored` | GLM 5.3 Flash Uncensored | 1M | ✓ | ✓ | ✓ | 0.165 / 0.55 | abliterated (dealignai) |
| `qwen-3-6-plus` | Qwen 3.6 Plus Uncensored | 1M | ✓ | ✓ | ✓ | 0.625 / 3.75 | anonymized |
| `qwen-3-8-27b` | Qwen 3.8 27B (Beta) | 262K | ✓ | ✓ | ✓ | 0.45 / 3.2 | `default_vision` |
| `abliteration-abliterated-model-large-flash` | Abliterated Large Flash (base DeepSeek V4.1 Flash) | 1M | ✓ | ✓ | ✓ | 1.25 / 2.5 | anonymized |
| `abliteration-abliterated-model-large-v2` | Abliterated Large V2 (base GLM-5.3) | 1M | ✓ | ✓ | ✗ | 3 / 5 | sortie 32K |
| `aion-labs-aion-3-5` / `-mini`, `aion-labs-aion-3-0` / `-mini` | Aion 3.x | 128–262K | ✓ | ✓ | ✗ | 0.875–3.75 / 1.75–7.5 | anonymized |
| `olafangensan-glm-4.7-flash-heretic` | GLM 4.7 Flash Heretic | 200K | ✓ | ✓ | ✗ | 0.07 / 0.4 | sortie 24K |
| `venice-uncensored-1-2` | Venice Uncensored 1.2 (Dolphin-Mistral) | 128K | ✓ | ✗ | ✗ | 0.2 / 0.9 | `most_uncensored` ; sortie 8K, **inadapté à un agent** |
| `venice-uncensored-role-play` | Venice Role Play Uncensored | 128K | ✓ | ✗ | ✗ | 0.5 / 2 | sortie 4K, inadapté |
| `e2ee-deepseek-v4-1-flash-1017-abliterated` | DeepSeek V4.1 Flash 1017 Abliterated (E2EE) | 1M | ✓ | ✓ | ✓ | 0.375 / 1.5 | absent de models.dev |
| `e2ee-gemma-4-26b-a4b-uncensored-p` | Gemma 4 26B Uncensored (E2EE) | 64K | **✗** | ✗ | ✗ | 0.19 / 0.88 | pas d'outils |

### 2c. Autres familles utiles pour un agent de code (FC ✓, R ✓ sauf mention)

| id exact | Nom | Ctx | $ in/out | Note |
|---|---|---|---|---|
| `deepseek-v4-pro-0813` | DeepSeek V4 Pro 0813 | 1M | 1.65 / 4.95 | `default_code`, sortie 262K |
| `deepseek-v4-pro`, `deepseek-v4-1-flash`, `deepseek-v4-1-flash-1017`, `deepseek-v4-flash-0731`, `deepseek-v3.2` | DeepSeek | 160K–1M | 0.13–1.65 / 0.26–3.3 | |
| `qwen3-coder-480b-a35b-instruct-turbo` | Qwen 3 Coder 480B Turbo | 256K | 0.35 / 1.5 | R ✗ |
| `qwen-3-8-max`, `qwen-4-max`, `qwen3-6-27b`, `qwen3-6-35b-a3b` | Qwen | 256K–1M | 0.1–2.5 / 1–7.5 | |
| `kimi-k3` (`default_reasoning`), `kimi-k3-1-pro`, `kimi-k2-6` | Kimi | 256K–1M | 0.75–3.75 / 3.5–18.75 | |
| `llama-3.3-70b`, `llama-3.2-3b` | Llama | 128K | 0.7 / 2.8 ; 0.15 / 0.6 | R ✗, vieillissants |
| `claude-*`, `openai-gpt-*`, `gemini-*`, `grok-*` | modèles propriétaires routés | — | — | « anonymized », c'est-à-dire **filtrés en amont** |

Écart à signaler : le guide OpenCode de Venice cite `minimax-m25`, **absent du catalogue relevé** (la doc est périmée).

### 2d. Ce que l'utilisateur appelle « GLM 5.3 non censuré » — tranché

- **Il n'existe pas de « GLM 5.3 » non censuré au sens strict.** `z-ai-glm-5-3`, le nom exact « GLM 5.3 », **n'a pas** l'étiquette Uncensored dans https://docs.venice.ai/models/text.md (l. 73 : « Function calling, Reasoning, Code »).
- **Correspondance retenue : `glm-5-3-flash-uncensored`**, soit **`venice/glm-5-3-flash-uncensored`** dans OpenCode.
  - Preuve API : `name: "GLM 5.3 Flash Uncensored"`, description « an abliterated, uncensored variant of GLM-5.3 Flash… with strong reasoning, coding, and agentic performance and no content-filtering guardrails », `modelSource` https://huggingface.co/dealignai/GLM-5.3-Flash-UNCENSORED-FP…, `supportsFunctionCalling: true`, `supportsReasoning: true`, `optimizedForCode: true`, privacy `private`.
  - Preuve doc : text.md l. 77, « Function calling, Reasoning, Vision, Code, **Uncensored** ».
  - Preuve OpenCode : la clé est présente dans `https://models.dev/api.json` → `venice.models["glm-5-3-flash-uncensored"]`, avec `tool_call: true`, `reasoning: true`, effort `low/high/max`, `limit.context` 1 048 576, `output` 131 072.
- **Seule alternative** : `abliteration-abliterated-model-large-v2`, un GLM-5.3 **complet** (pas Flash) abliterated par un tiers. Il est moins bon pour l'agentique : `optimizedForCode: false`, sortie 32K, pas de `reasoning_effort`, confidentialité « anonymized », et 18× plus cher en entrée.
- → **ask-user** : confirmer « GLM 5.3 **Flash** Uncensored » (`glm-5-3-flash-uncensored`) contre « GLM 5.3 standard » (`z-ai-glm-5-3`, plus capable mais filtré).

## 3. Venice dans OpenCode

**Provider natif.** Son id est `venice`. Dans models.dev : `"name": "Venice AI"`, `env: ["VENICE_API_KEY"]`, `npm: "venice-ai-sdk-provider"`, 126 modèles,
soit tout le catalogue API **sauf les 10 `e2ee-*`** (comparaison faite sur le relevé). Venice apparaît dans `/connect` (https://opencode.ai/v1/docs/providers/ § Venice AI).
OpenCode 1.19.6 épingle `venice-ai-sdk-provider@2.1.1` (`packages/opencode/package.json`, tag v1.19.6).

### Bloc A (recommandé) : provider natif, rien à déclarer

```json
{
  "$schema": "https://opencode.ai/config.json",
  "model": "venice/glm-5-3-flash-uncensored",
  "small_model": "venice/z-ai-glm-5-3-flash"
}
```
La clé vient de `export VENICE_API_KEY=…` ou de `/connect` → Venice AI (stockée dans `~/.local/share/opencode/auth.json`).
Source : https://docs.venice.ai/guides/integrations/opencode (§ Pin a default model, § Connect without /connect).

### Bloc B (repli) : `openai-compatible` fait main, pour un build sans provider natif ou une liste figée

```json
{
  "$schema": "https://opencode.ai/config.json",
  "model": "venice/glm-5-3-flash-uncensored",
  "provider": {
    "venice": {
      "npm": "@ai-sdk/openai-compatible",
      "name": "Venice AI",
      "options": {
        "baseURL": "https://api.venice.ai/api/v1",
        "apiKey": "{env:VENICE_API_KEY}"
      },
      "models": {
        "glm-5-3-flash-uncensored": { "name": "GLM 5.3 Flash Uncensored", "limit": { "context": 1048576, "output": 131072 } },
        "deepseek-v4-1-flash-1017-uncensored": { "name": "DeepSeek V4.1 Flash 1017 Uncensored", "limit": { "context": 1000000, "output": 131072 } },
        "z-ai-glm-5-3": { "name": "GLM 5.3", "limit": { "context": 1000000, "output": 131072 } }
      }
    }
  }
}
```
Forme reprise du guide Venice et de https://opencode.ai/v1/docs/providers/ § Custom provider. **Piège** : sur ce chemin, Venice garde
son prompt système (le défaut API est `true`). Pour le couper sans toucher au corps de la requête, prendre comme clé de modèle
`"glm-5-3-flash-uncensored:include_venice_system_prompt=false"` (syntaxe suffixe Venice). Ce n'est **pas éprouvé dans OpenCode** : à valider en recette.

### Pièges connus (issues `anomalyco/opencode`, dépôt canonique, ex-`sst/opencode`)

| Issue | État | Effet | Parade |
|---|---|---|---|
| #58354 | **ouverte** | Une sortie shell contenant un octet NUL entre dans l'historique ; Venice renvoie alors 400 « String must not contain null bytes » à **chaque** requête suivante, et la session est perdue (constaté sur `venice/z-ai-glm-5-3-flash`) | garde côté agent : ne jamais `cat` de binaire ; relancer la session |
| #52809 | fermée | Les erreurs Venice s'affichent en « Bad Request » ou « Not Found » nus (SDK 2.1.1) ; corrigé dans le SDK ≥ 2.2.0 | vérifier la version embarquée ; voir aussi https://docs.venice.ai/learn/local-debug-proxy.md |
| #28801 | fermée | L'effort `max` était refusé sur DeepSeek V4 via Venice ; corrigé dans le SDK 2.0.2 | — |
| #63985 | fermée | Arguments d'outil streamés vides `{}`, boucle d'appels vides (GLM-5.3 via ollama-cloud) | surveiller le même symptôme sur GLM via Venice |
| #61636 | fermée | La doc OpenCode suggérait encore Llama 3.3 70B pour Venice | — |

Côté code : OpenCode traite `venice-ai-sdk-provider` comme un OpenAI-compatible pour l'effort de raisonnement (variants `low/medium/high`, plus `max`
pour `deepseek-v4*`, `transform.ts` l. 992-1002) et pose un `promptCacheKey` égal à l'id de session (l. 1331).
Le budget « unsupported feature » de Venice (§1) sanctionne un agent outillé placé sur un modèle sans FC.

## 4. OpenRouter dans OpenCode

| Point | Valeur | Source |
|---|---|---|
| Provider | natif, id `openrouter`, `npm: @openrouter/ai-sdk-provider` (épinglé 2.9.0), `api: https://openrouter.ai/api/v1` | models.dev `.openrouter` |
| Clé | `OPENROUTER_API_KEY` ou `/connect` | https://opencode.ai/v1/docs/providers/ § OpenRouter |
| Format d'id | `openrouter/<vendor>/<model>`, par exemple `openrouter/z-ai/glm-5.3` | https://opencode.ai/docs/providers § Gateways |
| Catalogue | 468 modèles dans `GET https://openrouter.ai/api/v1/models` (public), 368 préchargés dans models.dev | relevé |

**Routage de provider** (champs de l'objet `provider` : https://openrouter.ai/docs/features/provider-routing) : `order`,
`allow_fallbacks` (défaut `true`), `only`, `ignore`, `require_parameters`, `data_collection` (`allow`/`deny`), `zdr`, `quantizations`, `sort`, `max_price`.
Dans OpenCode V1, on le place dans les options du modèle :

```json
{
  "$schema": "https://opencode.ai/config.json",
  "provider": {
    "openrouter": {
      "models": {
        "z-ai/glm-5.3": {
          "options": { "provider": { "order": ["z-ai", "venice"], "allow_fallbacks": false, "data_collection": "deny" } }
        }
      }
    }
  }
}
```
(Forme exacte de https://opencode.ai/v1/docs/providers/ § OpenRouter. `z-ai` et `venice` sont des slugs de `GET /api/v1/providers`.)

**Correspondances relevées** (FC = `tools` dans `supported_parameters`) :

| id OpenRouter | Ctx | FC | R | Note |
|---|---|---|---|---|
| `z-ai/glm-5.3`, `z-ai/glm-5.3-flash`, `z-ai/glm-5.3-prime`, `z-ai/glm-5.4`, `z-ai/glm-5.2`, `z-ai/glm-4.7`, `z-ai/glm-4.6` | 200K–1M | ✓ | ✓ | `z-ai/glm-5.3` est servi par 49 endpoints, dont **Venice** et Z.AI (fp8) ; la plupart en fp4 → pinner `order` ou `quantizations` |
| `deepseek/deepseek-v4-pro-0813`, `deepseek/deepseek-v4.1-flash-1017`, `deepseek/deepseek-v4.1-flash` | 1M | ✓ | ✓ | |
| `qwen/qwen3-coder`, `qwen/qwen3-coder-next`, `qwen/qwen3-coder-flash` | 262K–1M | ✓ | ✗ | |
| `cognitivecomputations/dolphin-mistral-24b-venice-edition` (« Venice: Uncensored ») | 128K | **✗** | ✗ | **le seul modèle non censuré** du catalogue, sans outils, donc **inutilisable comme agent** |

→ **OpenRouter ne sert aucun GLM ni DeepSeek abliterated.** Router `z-ai/glm-5.3` vers Venice donne le GLM 5.3 **standard**, pas
l'Uncensored : la voie « non censurée » passe **obligatoirement par Venice en direct** (ou par un fournisseur dédié, cf. §5).

## 5. API directes dans OpenCode (ids et variables lus dans https://models.dev/api.json, 2026-12-03)

| Fournisseur | id OpenCode | Variable d'env | npm / endpoint | Exemples d'id modèle (ref OpenCode) |
|---|---|---|---|---|
| Z.ai (international) | `zai` | `ZHIPU_API_KEY` | openai-compatible, `https://api.z.ai/api/paas/v4` | `zai/glm-5.3`, `zai/glm-5.3-flash`, `zai/glm-5.4` |
| Z.ai **GLM Coding Plan** | `zai-coding-plan` | `ZHIPU_API_KEY` | `https://api.z.ai/api/coding/paas/v4` | `zai-coding-plan/glm-5.3`, `…/glm-5.3-highspeed` |
| Zhipu (Chine) | `zhipuai`, `zhipuai-coding-plan` | `ZHIPU_API_KEY` | `https://open.bigmodel.cn/api/(coding/)paas/v4` | `zhipuai/glm-5.3` |
| DeepSeek | `deepseek` | `DEEPSEEK_API_KEY` | `https://api.deepseek.com` | `deepseek/deepseek-v4-pro`, `deepseek/deepseek-v4-flash` |
| Anthropic | `anthropic` | `ANTHROPIC_API_KEY` | `@ai-sdk/anthropic` | `anthropic/claude-sonnet-5-5`, `anthropic/claude-opus-5-5` |
| OpenAI | `openai` | `OPENAI_API_KEY` (ou connexion ChatGPT) | `@ai-sdk/openai` | `openai/gpt-6.1-sol` |
| Moonshot / Kimi | `moonshotai` (`moonshotai-cn`) | `MOONSHOT_API_KEY` | `https://api.moonshot.ai/v1` | `moonshotai/kimi-k3`, `moonshotai/kimi-k3.1-pro` |
| Mistral | `mistral` | `MISTRAL_API_KEY` | `@ai-sdk/mistral` | `mistral/codestral-latest` |
| LM Studio (local) | `lmstudio` | `LMSTUDIO_API_KEY` (factice possible) | `http://127.0.0.1:1234/v1` | `lmstudio/qwen/qwen3-coder-30b` |
| Ollama (local) | **pas dans models.dev en V1** → provider custom | — | `http://localhost:11434/v1` | voir le bloc ci-dessous |
| Ollama Cloud | `ollama-cloud` | `OLLAMA_API_KEY` | `https://ollama.com/v1` | — |
| AbliteratedLLM (tiers) | `abliteratedllm` | `ABLITERATEDLLM_API_KEY` | `https://api.abliteratedllm.dev/v1` | `abliteratedllm/glm-5.3-flash`… (présent dans models.dev, non évalué) |

- La doc Z.ai sur OpenCode (https://docs.z.ai/devpack/tool/opencode.md) dit : `/connect` → « Z.AI Coding Plan » si abonné, sinon « Z.AI ».
  OpenCode active la pensée GLM d'office sur `zai*` / `zhipuai*` (`thinking: {type: enabled, clear_thinking: false}`, `transform.ts` l. 1266).
- **DeepSeek** : OpenCode renvoie `reasoning_content` sur tous les messages assistant, ce que l'API exige (`transform.ts` l. 303-337).
- **Souveraineté totale (Ollama, V1)**, forme de https://opencode.ai/v1/docs/providers/ § Ollama :
```json
{
  "$schema": "https://opencode.ai/config.json",
  "provider": {
    "ollama": {
      "npm": "@ai-sdk/openai-compatible",
      "name": "Ollama (local)",
      "options": { "baseURL": "http://localhost:11434/v1" },
      "models": { "qwen3-coder:30b": { "name": "Qwen3 Coder 30B (local)" } }
    }
  }
}
```
  Piège documenté : si les appels d'outils échouent, augmenter `num_ctx` dans Ollama (16k-32k). La V2 découvre Ollama et LM Studio toute seule
  (https://opencode.ai/docs/providers § Ollama, § Runtimes).

## 6. Mécanique de choix et de changement (OpenCode V1)

| Levier | Forme | Portée | Source |
|---|---|---|---|
| Modèle global | `"model": "provider/model"` | défaut des agents primaires | https://opencode.ai/v1/docs/models/ § Set a default |
| Petit modèle | `"small_model": "provider/model"` | tâches légères (titres) ; sinon OpenCode prend un modèle moins cher du même fournisseur | https://opencode.ai/v1/docs/config/ (l. « small_model ») ; en V2 : `agents.title.model` |
| Par agent (JSON) | `"agent": { "<id>": { "model": "provider/model" } }` | surcharge cet agent | https://opencode.ai/v1/docs/agents/ § Model |
| Par agent (Markdown) | frontmatter `model: provider/model` dans `.opencode/agents/<nom>.md` ou `~/.config/opencode/agents/<nom>.md` | idem | idem, et https://opencode.ai/docs/agents (V2 : `provider/model#variant`) |
| Héritage | « If you don't specify a model, primary agents use the model globally configured while **subagents will use the model of the primary agent that invoked the subagent** » | — | https://opencode.ai/v1/docs/agents/ § Model |
| En session | `/models` (sélection pour la session, ne réécrit pas la config) ; `/connect` pour les clés | session | https://opencode.ai/v1/docs/models/ |
| CLI | `opencode -m provider/model` ou `--model` ; `opencode run --model provider/model "…"` | une exécution | idem § Loading models |
| Variante | `provider/model#high`, cycle par la touche `variant_cycle` | — | idem § Variants |
| Filtre | `enabled_providers` / `disabled_providers` (disabled l'emporte) ; `whitelist` / `blacklist` par provider | catalogue visible | https://opencode.ai/v1/docs/config/ , /v1/docs/providers/ |

**Ordre de résolution du modèle au démarrage** : (1) `--model`/`-m` ; (2) `model` de la config ; (3) le dernier modèle utilisé ; (4) une priorité interne
(https://opencode.ai/v1/docs/models/ § Loading models).

**Ordre de fusion des configs** (la suivante l'emporte, clé par clé) : distante `.well-known/opencode` → globale `~/.config/opencode/opencode.json` →
`OPENCODE_CONFIG` → projet `opencode.json` → dossiers `.opencode` → **`OPENCODE_CONFIG_CONTENT`** (inline, à l'exécution) → fichiers gérés → MDM
(https://opencode.ai/v1/docs/config/ § Precedence order).

**Clés : où elles vivent et laquelle gagne.** `/connect` et `opencode auth login` écrivent dans `~/.local/share/opencode/auth.json` ; `opencode auth list` les vérifie.
Ordre de chargement dans le code (`packages/opencode/src/provider/provider.ts`, tag v1.19.6, l. 1636-1709) : **env** (`source: "env"`) →
**auth.json** (`source: "api"`, fusionné par-dessus) → plugins → loaders → **config** (`options.apiKey`, réappliqué en dernier).
Donc **auth.json l'emporte sur la variable d'env**, et `options.apiKey: "{env:X}"` dans la config l'emporte sur les deux.
Attention : `{env:X}` vaut une **chaîne vide** si X n'est pas défini (https://opencode.ai/docs/config § Variables).

### Rendre la répartition « surchargeable en une ligne »

1. **Ne mettre `model:` dans aucun sous-agent** VibeFlow, sauf besoin réel. Ils héritent alors du primaire, et **une seule ligne `"model"`** change toute l'équipe.
2. Mettre les rôles qui exigent un autre modèle **dans `opencode.json` (`agent.<id>.model`)**, pas dans le frontmatter : c'est une ligne par rôle, au même endroit, et l'utilisateur peut la surcharger depuis sa config globale ou projet.
3. Surcharge d'une session sans toucher aux fichiers : `opencode -m openrouter/z-ai/glm-5.3`, ou `OPENCODE_CONFIG_CONTENT='{"model":"deepseek/deepseek-v4-pro"}' opencode`.
4. Squelette proposé (V1) :
```json
{
  "$schema": "https://opencode.ai/config.json",
  "model": "venice/glm-5-3-flash-uncensored",
  "small_model": "venice/z-ai-glm-5-3-flash",
  "agent": {
    "vf-reviewer": { "model": "venice/deepseek-v4-pro-0813" }
  }
}
```
À vérifier en recette : la priorité entre `agent.<id>.model` (JSON) et un `model:` de frontmatter pour le même agent n'est pas documentée.

## 7. Modèles gratuits et recette sans clé

| Voie | Conditions | Modèles (relevé) | Source |
|---|---|---|---|
| **OpenCode Zen, gratuits** | **Sans clé** : le provider `opencode` se charge avec `apiKey: "public"` et ne garde que les modèles à `cost.input === 0` (`provider.ts` l. 220-241, v1.19.6). Ils ne fonctionnent **que depuis OpenCode** (« Free-tier chat models require OpenCode »). Ils sont **temporaires**, et plusieurs servent à « collect feedback and improve the model » : ne pas y envoyer de données sensibles. On les masque avec `OPENCODE_DISABLE_FREE_MODELS=1` | listés dans la doc : `opencode/deepseek-v4.1-flash-free` (fournisseur zéro rétention), `opencode/hy4-flash-free` (zéro rétention), `opencode/mimo-v2.6-flash-free`, `opencode/nemotron-3.5-lightning-free`, `opencode/nemotron-3.5-super-vl-free`, `opencode/big-pickle`, `opencode/flint-40b-free`… ; models.dev en compte d'autres à coût 0, dont `glm-5.3-flash-free` | https://opencode.ai/docs/zen § Free models ; https://opencode.ai/docs/models § Free models |
| **Ollama / LM Studio local** | Aucune clé ni réseau. Il faut un modèle local avec outils (`qwen3-coder:30b`…) et un `num_ctx` suffisant | au choix | §5 |
| OpenRouter `:free` | Une **clé est requise** (compte gratuit) : ce n'est pas une recette sans clé | `google/gemma-4-31b-it:free`, `nvidia/nemotron-3-ultra-550b-a55b:free`… (12 relevés) | `GET /api/v1/models` |
| Venice | Pas d'accès sans clé ni paiement (clé, ou x402 USDC par requête) | — | https://docs.venice.ai/llms.txt |

→ **Recette sans clé reproductible** : `opencode run --model opencode/deepseek-v4.1-flash-free "…"`. Le modèle a FC et raisonnement, et son fournisseur pratique la zéro rétention. Mais il est
« limited time » : prévoir un repli sur Ollama local, et relire la liste au moment de la recette (`opencode models`).
