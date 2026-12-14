# Étude : ruflo (ex-claude-flow), ce que VibeFlow peut en tirer

**Date :** 2026-12-14. **Demande :** Samuel, session principale Claude Code, 2026-12-14 (« regarde si ruflo peut améliorer VibeFlow »).
**Source :** [ruvnet/ruflo](https://github.com/ruvnet/ruflo), clone en lecture seule à `9c032d2` (v3.88.0, 2026-12-13). Rien n'a été installé ni exécuté.
**Lu :** le README ; les README de `ruflo-metaharness`, `ruflo-protector` et `ruflo-cost-tracker` ; leur code pour les deux mécanismes retenus (`plugins/ruflo-cost-tracker/scripts/_ledger.mjs`, `_claude-calls.mjs` ; `plugins/ruflo-protector/hooks/*.ts`) ; `.harness/README.md`, `verification/results.md` et l'audit `docs/reviews/intelligence-system-audit-2026-05-29.md`.

## Verdict

Rien à installer, rien à prendre comme dépendance. Trois idées sont à reprendre en principe, chacune à mesurer avant adoption. La suite est inscrite en Phase 82 du jalon `vibeflow-v2.0`.

## Ce que VibeFlow a déjà

| ruflo | VibeFlow |
|---|---|
| Essaims, agents coordonnés (`ruflo-swarm`) | team-kernel : managers, plan de bataille en DAG, workers en parallèle, rapports typés |
| Mémoire persistante (AgentDB, RAG) | `PROJECT`, `ROADMAP` et `STATE`, registres indexés, `consolidator` |
| Console « Mission Control » (`ruflo-console`) | cockpit (`/vf-cockpit`, `/vf-signal`), avec un coût par phase et par étage (77-07, SYNT-10) |
| Audit de configuration (`ruflo-metaharness`) | `validator`, `infrastructure-audit` |
| Suivi des décisions (`ruflo-adr`), audit sécurité | registres ADR et LRN, `vf-auditer` |
| Codex | Claude Code, Codex et kimi-code |

## Ce que VibeFlow fait mieux

- **Une tâche n'est finie qu'avec une preuve.** Les tests sont écrits en échec d'abord, les gates `check-*.sh` tournent en CI, le juge n'est jamais l'auteur, et un lab vierge doit passer ses propres gates.
- **Rien n'est fusionné sans validation humaine.** Ce qui touche à l'intention ou à la sécurité gèle le nœud jusqu'à la décision.
- **L'installation est maîtrisée.** Elle récapitule tout avant d'écrire. `npx ruflo init`, lui, écrit `.claude/`, `CLAUDE.md`, des hooks et un démon dans le projet. Trois des issues les plus votées de ruflo portent sur la désinstallation (#670).
- **Les chiffres sont vérifiables.** L'audit interne de ruflo (v3.10.6, mai 2026) relève plusieurs écarts :
  - un gain de vitesse « Flash Attention » tiré par `Math.random()` à l'exécution ;
  - un gain HNSW annoncé « 150x » et mesuré à 1,48x ;
  - un retour négatif inversé en positif par la CLI.

  L'audit date de cinq mois : c'est un signal de prudence, pas l'état actuel.
- **Les labs couvrent d'autres métiers que le dev.**

## Ce qu'on peut récupérer (l'idée, pas le code)

1. **Des skills que seul l'utilisateur lance.** Ruflo marque des dizaines de skills `disable-model-invocation: true` (son ADR-507), pour qu'ils ne coûtent rien dans la liste des skills chargée à chaque tour. C'est une fonction de Claude Code, pas de ruflo. Chez nous, seul `vf-cockpit` l'utilise. À sonder d'abord : ce que la clé retire vraiment du contexte, puis quels skills la porteraient sans casser le routage de `vibeflow-head`.
2. **Un coût ventilé par modèle.** `ruflo-cost-tracker` relit les journaux de session `.jsonl` de `~/.claude/projects`. Il sépare entrée, sortie, cache lu, et écritures de cache à 5 min et à 1 h, et il ventile par modèle (`_ledger.mjs`). Le cockpit lit déjà ces journaux et compte les jetons par phase et par étage, mais pas par modèle. Le besoin : voir quel modèle a consommé, et alerter quand un modèle inattendu consomme pendant une mission (`vf-auto`).
3. **Le rodage des gardes avant qu'elles bloquent.** `ruflo-protector` fait passer ses règles par trois modes : il apprend sans rien dire, puis il signale, puis il bloque. Il ne passe jamais seul au blocage, et il ajoute :
   - un rejeu des derniers événements, qui dit ce que le blocage aurait refusé ;
   - un acquittement des faux positifs ;
   - une rétrogradation automatique d'une règle au-delà de 30 % de faux positifs (sur 10 alertes ou plus).

   Chez nous, le hook Stop bloque à tort et n'est borné que par un coupe-circuit à 3 blocages (`BACKLOG.md`, « Garde de fin de geste »). Seul le principe se reprend : le code de ruflo s'appuie sur son système de mods, pas sur des hooks Claude Code ordinaires.

## Écarté

- **La fédération d'agents entre machines** : hors besoin.
- **La mémoire vectorielle et l'auto-apprentissage** (ReasoningBank, SONA, routage par Q-learning) : la boucle est réelle d'après l'audit de ruflo, mais rien chez nous ne montre un besoin que la mémoire sur disque ne couvre pas.
- **Le manifeste de marqueurs de `verification/`** : les gates et les suites de VibeFlow le couvrent déjà.
- **Les 48 plugins du catalogue.**
