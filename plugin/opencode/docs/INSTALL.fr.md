# Installer VibeFlow sur OpenCode

> English : [INSTALL.md](INSTALL.md)

Ce guide installe l'édition OpenCode V2 de VibeFlow, règle les fournisseurs de modèles, mesure l'adoption d'un modèle et
décrit la désinstallation. Il se termine par les limites de l'édition : lis-les avant de t'en servir. Ce qui n'a pas été
mesuré est écrit comme tel.

## 1. OpenCode V2 d'abord

L'édition exige OpenCode 2.4 ou plus. Installe la V2 avec la ligne officielle ou avec Homebrew :

```
curl -fsSL https://opencode.ai/v2/install | bash
```

```
brew install opencode
```

Vérifie la version (2.4 ou plus) :

```
opencode --version
```

Une V1 installée par npm se retire d'abord :

```
npm uninstall -g opencode-ai
```

La V1 n'est pas prise en charge : le plugin refuse de se charger sous une version antérieure à 2.4.0.

## 2. Installation en une commande

Tant qu'aucun tag de release n'existe, le canal suit la branche de l'édition :

```
opencode plugin add 'github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode'
```

Après le premier tag `vX.Y.Z`, le canal suit les versions majeures 2 :

```
opencode plugin add 'github:picmakpro/vibeflow-os#semver:^2::path:plugin/opencode'
```

OpenCode revérifie la branche toutes les 24 heures : un commit poussé sur la branche arrive donc chez toi sans geste de
ta part. `opencode plugin add` écrit dans la configuration globale seulement (il n'existe pas de variante projet), garde la
chaîne telle que saisie, et rend 0 si elle est déjà présente. La branche doit être poussée sur le dépôt pour que ce canal
fonctionne.

## 3. L'amorce install.sh

`install.sh` fait les deux gestes précédents (OpenCode V2 puis plugin), sous confirmation. Il se télécharge dans un fichier,
se lit, puis se lance : jamais par un tube.

```
curl -fsSL -o install.sh https://raw.githubusercontent.com/picmakpro/vibeflow-os/feat/opencode-edition/plugin/opencode/install.sh
```

```
less install.sh
```

```
bash install.sh --dry-run
```

```
bash install.sh
```

`--dry-run` affiche les commandes sans en lancer aucune. Les autres options : `--yes` (consentement non interactif),
`--ref <réf>` (référence du dépôt : la branche, puis `semver:^2`), `--uninstall` (section 9), `-h`. Codes de sortie : 0 fait
ou rien à faire, 1 échec, 3 confirmation absente ou état non vérifiable (jamais un succès), 64 usage.

L'amorce n'installe OpenCode qu'après ta confirmation : par Homebrew s'il existe, sinon en téléchargeant le programme
d'installation dans un fichier dont elle affiche la taille et le sha256, puis en le lançant après une seconde
confirmation. Une V1 installée par npm n'est pas touchée : elle affiche la commande de retrait (section 1) et sort en
code 3. Si le plugin est déjà dans la configuration globale, elle le dit et n'appelle rien.

## 4. Le premier /vf-init

Dans OpenCode, lance la commande native :

```
/vf-init
```

Elle vérifie la version d'OpenCode et le chargement du plugin, te montre en simulation ce que l'installation du moteur
gsd-core ferait, puis te demande : portée globale (recommandée), portée projet, ou annuler. Un refus ne modifie rien.
Après ta confirmation, elle installe le moteur, puis pose la profondeur de sous-agents que VibeFlow exige :

```
{ "experimental": { "subagent_depth": 2 } }
```

Une valeur déjà égale ou supérieure à 2 reste inchangée. `/vf-init` ne crée aucun agent ni skill de lab et ne touche à
aucune clé. Elle ne lance `gsd-new-project` que sur ta demande explicite.

**Où la lancer.** `/vf-init` est une commande native : lance-la depuis le TUI d'OpenCode. Passée comme message de
`opencode run "/vf-init"`, elle n'est pas exécutée comme commande (mesuré sur 2.4.4 : le modèle improvise la procédure). Pour
un lancement scripté, appelle l'API du serveur, `POST /api/session/<id>/command`, avec un corps du type
`{"name":"vf-init","text":""}` (mesuré avec `{"name":"vf-models","text":"show"}`).

**Ce qu'elle écrit.** En portée projet, le moteur se pose dans le dossier `.opencode/` du lab. Quelle que soit la portée,
l'installeur de gsd-core écrit aussi `~/.gsd/defaults.json` dans ton dossier personnel, hors du lab. Le registre
d'annulation d'une écriture projet (`/vf-models` ou le réglage de profondeur, section 7) est rangé sous `.opencode/` du lab,
jamais à sa racine. Enfin, la garde de début de session crée `.claude/memory/` (et `.claude/.last-audit`) dans le lab au
premier tour d'une session : un lab OpenCode contient donc un dossier `.claude/`, car les données de lab gardent leurs
chemins `.claude/` (section 10).

## 5. Fournisseurs

- **Venice** (principal) : profil `venice`, variable `VENICE_API_KEY`. Son orchestrateur est un modèle non censuré de
  Venice ; aucun juge n'en utilise.
- **OpenRouter** : profil `openrouter`, variable `OPENROUTER_API_KEY`.
- **Direct** : profil `direct`, fournisseurs Z.ai, DeepSeek et Moonshot, variables `ZHIPU_API_KEY`, `DEEPSEEK_API_KEY` et
  `MOONSHOT_API_KEY`.
- **Local** : Ollama et LM Studio sont découverts seuls par OpenCode V2, sans clé ni réseau. Il faut un modèle qui sait
  appeler des outils et un `num_ctx` suffisant. Aucun profil VibeFlow ne les couvre : tu règles le modèle de chaque agent
  à la main (section 7).

Les modèles gratuits d'OpenCode n'ont pas besoin de clé, mais plusieurs peuvent conserver les données envoyées pour
améliorer le modèle, et ils sont temporaires : n'y envoie rien de sensible.

## 6. Les clés

Deux voies, au choix. La commande `/connect` d'OpenCode enregistre la clé dans son propre fichier d'authentification.
Sinon, exporte la variable du fournisseur dans l'environnement du processus OpenCode, sans valeur dans un fichier :

```
export VENICE_API_KEY=<key>
```

Les cinq références admises dans une configuration sont `{env:VENICE_API_KEY}`, `{env:OPENROUTER_API_KEY}`,
`{env:ZHIPU_API_KEY}`, `{env:DEEPSEEK_API_KEY}` et `{env:MOONSHOT_API_KEY}`. Aucun outil de VibeFlow n'écrit une valeur de
clé, et le dépôt est balayé par un gate qui refuse tout motif de clé. `{env:X}` vaut une chaîne vide si `X` n'est pas
définie : `show` (section 7) et la sonde (section 8) signalent une variable absente.

Non mesuré : l'ordre de priorité entre le fichier d'authentification de `/connect` et la variable d'environnement. Il est
lu dans le code de la V1 (le fichier l'emporterait) et n'a pas été vérifié sur la V2 (R19, Phase 93). Ne compte pas dessus :
n'enregistre une clé que par une seule voie.

## 7. Profils et /vf-models

Un profil règle le modèle de chaque rôle ; les agents d'un rôle héritent de lui. Trois profils :

```
/vf-models venice
```

```
/vf-models openrouter
```

```
/vf-models direct
```

La commande demande la cible (globale par défaut, ou projet), montre le diff, puis n'écrit qu'après ta confirmation. Les
modèles de départ, relevés le 2026-12-03 :

| Rôle | venice | openrouter | direct |
|---|---|---|---|
| orchestrateur | `venice/glm-5-3-flash-uncensored` | `openrouter/z-ai/glm-5.3` | `zai/glm-5.3` |
| codeur | `venice/z-ai-glm-5-3` | `openrouter/z-ai/glm-5.3` | `zai/glm-5.3` |
| juges | `venice/deepseek-v4-pro-0813` | `openrouter/deepseek/deepseek-v4-pro-0813` | `deepseek/deepseek-v4-pro` |
| workers | `venice/deepseek-v4-1-flash-1017` | `openrouter/deepseek/deepseek-v4.1-flash-1017` | `deepseek/deepseek-flash` |
| titre | `venice/mistral-small-3-2-24b-instruct` | `openrouter/openai/gpt-oss-120b` | `deepseek/deepseek-flash` |

Un identifiant peut disparaître du catalogue d'un fournisseur : la table n'est qu'un point de départ.

**Surcharge en une ligne.** Pour un seul agent :

```
/vf-models venice --set vf-coder=venice/z-ai-glm-5-3
```

Ou à la main, par une ligne sous `agents` dans la configuration :

```
"vf-coder": { "model": "venice/z-ai-glm-5-3" }
```

L'outil n'écrit que pour les agents connus : un identifiant inconnu est listé « NON ÉCRIT » et refusé par `--set`, car
OpenCode créerait sinon un agent fantôme de mode primaire.

**Repli.** Un rôle qui se comporte mal bascule sur son modèle de repli :

```
/vf-models venice --fallback coder
```

**Annulation.** Chaque écriture enregistre ses valeurs précédentes dans un registre à côté du fichier (pour la cible projet,
sous `.opencode/` du lab, jamais à sa racine), et le même appel avec `--undo`
restaure exactement l'état d'avant (cible identique) :

```
/vf-models venice --undo
```

**Lecture seule.** `node "$VF_OPENCODE_ROOT/tools/vf-config.mjs" show venice` liste les modèles et les variables
d'environnement manquantes, sans rien écrire.

**Fournisseurs (opt-in).** `--with-providers` déclare aussi des réglages de fournisseur : l'épinglage du fournisseur
d'origine côté OpenRouter, et la demande de couper le prompt système propre à Venice. Jamais par défaut. Non mesuré : que
Venice coupe effectivement ce prompt (R11, P92-H-02) et qu'OpenRouter honore l'épinglage (R20, P92-H-04). Accepté par
OpenCode ne veut pas dire effectif. Non mesuré non plus : que le modèle réglé par `agents.<id>.model` s'applique aux agents
enregistrés par le plugin (P92-H-03). Ces trois points seront mesurés en Phase 93.

## 8. La sonde

Un modèle ne s'adopte qu'après mesure :

```
/vf-model-probe --profile venice
```

La sonde joue, par rôle, une recette d'au moins vingt opérations (`read`, `edit`, `write`, `shell`, sous-agents) sur
deux tours dans un dossier jetable, et vérifie chaque opération sur le disque, pas sur la parole du modèle. Elle compte six
anomalies. Verdicts : `garder` (tous les compteurs à 0, avec la mention « n = 1 »), `basculer sur le repli` (anomalies
sur deux passes), `instable (non reproductible)`. Codes : 0 tous mesurés et gardés, 1 basculer ou instable, 3 au moins un
modèle non mesuré ou non concluant (jamais 0), 64 usage.

Sans clé pour un fournisseur, ses modèles sont rendus **NON MESURÉ**, avec le nom exact de la variable manquante, et
aucun verdict. La sonde joue alors la recette sur un modèle gratuit d'OpenCode comme témoin du harnais, étiqueté « ne vaut
pas pour » le modèle visé : ce témoin n'est jamais un feu vert.

Le dossier jetable est entièrement synthétique (jetons aléatoires, gros fichier généré), mais **son contenu et les
consignes sont envoyés au fournisseur du modèle sondé**, ou au service gratuit pour le témoin, qui peut les conserver. Lance
la sonde depuis un poste où tu acceptes cet envoi.

## 9. Désinstallation

Retire le plugin avec la chaîne exacte qui figure dans ta configuration globale (OpenCode rend 0 même si la chaîne est
absente), ou laisse `install.sh` la retrouver :

```
opencode plugin remove 'github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode'
```

```
bash install.sh --uninstall
```

Puis retire le moteur gsd-core :

```
npx -y @opengsd/gsd-core@^1 --opencode --global --uninstall
```

`install.sh --uninstall` affiche cette dernière commande sans la lancer. Le cache du paquet reste en place après le retrait.

## 10. Limites de l'édition

<!-- limite: profondeur-2 -->
**Profondeur 2.** La topologie est aplatie à deux niveaux (un primaire `vibeflow`, puis des sous-agents feuilles qui ne
délèguent pas), réglée par `experimental.subagent_depth: 2`, là où l'édition Claude va plus profond.

<!-- limite: fin-de-tour-non-bloquante -->
**Fin de tour non bloquante.** OpenCode ne permet pas de bloquer la fin d'un tour. Une garde de fin en violation provoque
une seule relance par session racine, jamais deux.

<!-- limite: memoire-200-lignes -->
**Mémoire d'agent bornée.** Seules les 200 premières lignes, et au plus 20000 caractères, de la mémoire d'un agent sont
injectées ; une ligne déclare la perte.

<!-- limite: sans-statusline -->
**Pas de statusline.** Elle est abandonnée. Les notifications `notify.sh` sont conservées par décision, mais ne sont pas
mesurées sous OpenCode.

<!-- limite: sans-taskstop -->
**Pas d'équivalent de `TaskStop`.** Une tâche de fond ne s'arrête pas sur ordre ; le nombre de pas par agent et la
détection de boucle la bornent.

<!-- limite: question-interdite-workers -->
**`question` interdite aux workers.** Aucun humain n'est dans la boucle d'un sous-agent : l'outil est refusé à tout
sous-agent.

<!-- limite: v1-refusee -->
**OpenCode V1 refusée.** Le plugin refuse de se charger sous une version antérieure à 2.4.0 et indique comment migrer.

<!-- limite: cohabitation-claude -->
**Cohabitation avec Claude Code.** Les données du lab gardent leurs chemins `.claude/` (mémoire, registres), que les
scripts copiés continuent de lire. Un `claude` lancé depuis un shell OpenCode hérite de l'identité OpenCode et est traité
comme une session OpenCode ; lance-le hors d'un shell OpenCode.

<!-- limite: canal-branche-mobile -->
**Canal par branche mobile.** Avant le premier tag, l'installation suit une branche qui bouge : la même commande peut
installer un code différent d'un jour à l'autre. Épingler un tag ou un hash fige la version.

<!-- limite: index-gsd-non-construit -->
**Index `gsd-*` non construit.** `/vf-init` ne construit pas les index des skills et des capacités `gsd-*` ; `vf-coder` lit
les skills `gsd-*` directement. À mesurer en Phase 93.

<!-- limite: skills-creation-lab-hors-perimetre -->
**Création de lab hors périmètre.** Les skills `vf-new-lab`, `vf-calibrate`, `vibeflow-install`, `vf-update` et
`skill-creator` portent une bannière « moteur » : seules leurs parties conceptuelles s'appliquent. Créer des agents ou des
skills de lab sous `.opencode/` n'est pas couvert dans cette version. Même bannière pour `infrastructure-audit`. Des champs
d'agent Claude (`effort`, `omitClaudeMd`, `model`) sont perdus : le modèle passe par les profils.

<!-- limite: outils-liste-blanche -->
**Liste blanche d'outils.** Le plugin applique une liste blanche : il refuse tout outil inconnu. Passent sans garde d'écriture seulement des outils de
lecture nommés (dont `webfetch` et `websearch`, sans aucune garde : l'adresse est un canal de fuite possible) ; `shell`,
`write`, `edit` et `patch` passent par les gardes. L'outil `execute` (Code Mode), la génération d'images et de vidéos et
tous les outils MCP sont refusés par défaut. On les ouvre par la liste explicite `VF_ALLOW_TOOLS`, dans l'environnement du
processus OpenCode, noms exacts séparés par des virgules ou des espaces, sans joker ; un outil ouvert n'a alors aucune garde
et le plugin le dit au démarrage.

<!-- limite: hooks-non-pontes -->
**Hooks non pontés.** Le hook PostToolUse `post-edit-reindex.sh`, le hook UserPromptSubmit `planning-task-context.sh` et le
hook SessionEnd `archive.sh` ne sont pas branchés : la réindexation, le contexte de tâche et l'archivage sont dégradés. Les
gardes bloquantes restent actives.

<!-- limite: shell-contourne-edit-deny -->
**Le shell contourne `edit deny`.** Un juge garde `shell` pour déléguer la revue : une redirection (`> fichier`, `tee`,
`sed -i`) écrit malgré le refus d'édition. La limite est identique à celle de l'édition Claude.

<!-- limite: chemins-non-normalises -->
**Chemins non normalisés.** Le glob de la mémoire d'agent est comparé au chemin tel qu'écrit ; la normalisation des chemins
par OpenCode (chemins relatifs, `..`, liens symboliques, casse) avant cette comparaison n'est pas mesurée (Phase 93).

<!-- limite: id-session-enfant -->
**Identifiant de session d'un enfant.** Seul `driver-lock.sh` sait remonter à la session racine. Un autre script qui lit
`$OPENCODE_SESSION_ID` obtient l'identifiant de sa propre session, celle d'un enfant.

<!-- limite: agents-lab-claude-invisibles -->
**Les agents de lab sous `.claude/agents` sont invisibles.** OpenCode ne lit jamais ce dossier (mesuré sur 2.4.4 par l'API du
serveur) : un agent que les skills de création de lab y écrivent est inerte. Les agents de lab doivent être déclarés dans la
configuration d'OpenCode ; les créer depuis les skills n'est pas couvert dans cette version (limite v1).

<!-- limite: skill-lab-masque-plugin -->
**Un skill de lab masque le skill du plugin de même id.** Sauf si le drapeau `OPENCODE_DISABLE_CLAUDE_CODE=1` est posé dans
l'environnement du processus OpenCode, OpenCode lit `.claude/skills` du lab, et un skill de même id qu'un skill du plugin
l'emporte sur lui (mesuré sur 2.4.4). Avec le drapeau, ce sont les skills de lab sous `.claude/skills` qui disparaissent.
Évite de reprendre le nom d'un skill du plugin (limite v1).

<!-- limite: gardes-chemins-claude -->
**Gardes copiées telles quelles.** Les gardes sont copiées octet pour octet depuis l'édition Claude : elles visent des
chemins `.claude/` (par exemple `.claude/agents/` et `.claude/memory/`), et leur paramétrage par runtime n'est pas fait.

### Statut de la recette

La recette de la Phase 93 (R1 à R26) a été jouée sur OpenCode 2.4.4 avec le modèle gratuit qui n'exige aucune clé.
**Mesuré** : OpenCode V2 et le canal (R1), la profondeur 2 (R2), les résultats d'arrière-plan (R3 à R5), les hooks dans les
sessions enfants et le blocage par `throw` (R6, R7), le dispatch nommé de `vf-coder` (R9, R16), l'identifiant de session
(R17), l'environnement du service (R18), l'ordre des règles (R23), le refus puis l'acceptation de `/vf-init`, gsd-core sous V2
(R15), Code Mode refusé (R25), la garde de fin de tour (R22). **Partiellement mesuré** : `question` dans un enfant (R10),
l'octet NUL (R14, le plugin le filtre désormais ; son effet sur Venice n'est pas mesuré), les commandes par l'API (R24), les
artefacts de lab sous `.claude/` (R26).
**Non mesurable sans clé** : le prompt système de Venice (R11), la recette d'outils modèle × rôle sur les modèles cibles
(R12), la réponse vide du modèle Venice non censuré (R13), la priorité entre `/connect` et la variable d'environnement
(R19) et l'épinglage OpenRouter (R20). La sonde les rend **NON MESURÉ**, jamais un vert.
