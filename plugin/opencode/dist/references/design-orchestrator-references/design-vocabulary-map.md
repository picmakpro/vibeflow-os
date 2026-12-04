<!-- vf-opencode-notice -->
Édition OpenCode : « dispatcher » veut dire lancer un `subagent` asynchrone puis finir son tour ; le résultat revient dans un `<background-result>`, et seul `state="completed"` vaut rapport final.
Il n'y a ni réveil par message ni arrêt de tâche : la boucle est bornée par `steps`. Une « remontée à la session principale » est le bloc typé final de l'agent, relayé par `vibeflow`.
« Head », « manager » et les rôles notés `vibeflow/head`, `vibeflow/dev-manager`, `vibeflow/design-head`, `vibeflow/design-manager` (vibeflow-head, vf-dev-manager, vibeflow-design, vf-design-manager dans l'édition Claude) sont des rôles de l'agent primaire `vibeflow`, jamais des agents à dispatcher : « dispatcher » l'un d'eux veut dire que `vibeflow` bascule de rôle (il lit `opencode-roles/<rôle>.md`), jamais qu'il lance un `subagent`.
Les questions à l'utilisateur ne passent que par `vibeflow` (outil `question`).
Les textes ci-dessous sont réécrits depuis les sources de l'édition Claude : un nom d'outil ou de chemin y a été remplacé par son équivalent OpenCode.
<!-- /vf-opencode-notice -->

# Table de traduction de vocabulaire — outils design → VibeFlow

> **Rôle** : référence consultée par `vibeflow/design-head` et par les verbes `/vf-design` et
> `/vf-sketch` pour **reframer toute sortie** avant de la présenter à l'utilisateur.
>
> **Iron Law** : *l'utilisateur ne lit jamais un nom d'outil design brut — il ne parle que VibeFlow.*

---

## Table

| Terme outil / interne | Terme VibeFlow (exposé) |
|---|---|
| `ui-ux-pro-max` / design intelligence base | référentiel UX (interne — ne pas nommer) |
| `frontend-design` | direction créative (interne — ne pas nommer) |
| `impeccable` / craft commands | atelier de craft (interne — ne pas nommer) |
| `superpowers:brainstorming` | exploration de directions — **jamais** « idéation », qui désigne le geste dev `gsd-explore` |
| `gsd-sketch` / sketch / mockup | maquette jetable / esquisse |
| `polish` / craft pass | passe de finition |
| `critique` / `audit` | revue design / audit visuel |
| DESIGN.md | direction artistique (DA) / bible visuelle |
| tokens / design tokens | système de design |
| moodboard | planche d'inspiration |
| Visual Companion | maquette comparative |
| QUICK FIX / PLAN MODE / FULL DESIGN | (interne — parler de « ajustement », « refonte », « refonte complète ») |
| a11y | accessibilité |
| noms bruts des plugins de la chaîne design | (plomberie interne — JAMAIS exposé) |

---

## Règles d'usage

1. **Aucune fuite de plomberie design** : ne jamais prononcer le nom d'un plugin design brut.
2. **Reframe systématique** : toute sortie d'un outil design traverse cette table avant présentation.
3. **Conserver le français** : le projet est francophone — la sortie utilisateur l'est aussi.
4. **Cohérence** : même terme VibeFlow d'une sortie à l'autre (pas de synonymes improvisés).
5. **Périmètre : la chaîne design uniquement.** Le vocabulaire GSD (`gsd-*`) peut apparaître tel
   quel côté dev — le reframe dev est abandonné (spec 2026-07-25) ; le design, lui, garde ses
   propres termes.
