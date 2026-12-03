---
name: ci-fail-2s-facturation-et-push-picmakpro
description: Jobs CI tous « fail » en 2 s = non démarrés (compte GitHub verrouillé pour facturation), jamais un rouge du code ; et push via le jeton picmakpro sans changer le compte gh actif
metadata:
  type: project
---

Le 2026-12-03, les 12 jobs de chaque PR ont été rendus « fail » en 2-3 s, sans aucune étape exécutée.
L'annotation du check-run disait : « The job was not started because your account is locked due to a billing issue ».
Le même jour, le compte `gh` actif du poste était `Avma-ai`, sans droit d'écriture, et le push a été refusé en 403.
`picmakpro`, le compte de Willy, était connecté mais inactif.

**Why:**
- Un « fail » instantané ressemble à un rouge, mais rien n'a tourné. Seule l'annotation le prouve :
  `gh api repos/<o>/<r>/check-runs/<id>/annotations --jq '.[].message'`.
- Basculer le compte actif est un geste global, qui touche aussi les sessions parallèles.
  Le head a retenu un push ponctuel, sans changer de compte (délégation Willy, /vf-auto session principale, 2026-12-03).

**How to apply:**
- Push en fast-forward uniquement :
  `git -c credential.helper= -c 'credential.helper=!f(){ echo username=picmakpro; echo "password=$(gh auth token -u picmakpro)"; }; f' push origin "${sha}:refs/heads/${br}"`.
- Sous zsh, toujours `"${sha}:…"` avec les accolades : `$sha:r` est un modificateur zsh, qui ampute la refspec.
- Pour `gh` : préfixer `GH_TOKEN=$(gh auth token -u picmakpro)`.
- Ne jamais écrire le jeton nulle part.

Voir [[escalade-humaine-trou-headless]] pour le relais des blocages vers main.
