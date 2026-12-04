# 261205-fix-ci — correction ciblée du rouge introduit T2 (fidélité de description)

- Cause : `plugin/opencode/dist/skills/consolidator/SKILL.md` (copie générée) porte la description de `plugin/consolidator/SKILL.md` (guillemet double ET apostrophe) ; seul l'original était dans `EXCEPTIONS_REL` de `check-description-fidelity.sh` → T2 rouge sur l'arbre réel (1 violation).
- Correction (OC-D-26) : exception nommée `opencode/dist/skills/consolidator/SKILL.md`, même motif + « copie générée, fidélité garantie par check-opencode-drift.sh et check-artifact-fidelity.sh --target opencode ». Jamais d'exclusion de `dist/` en bloc.
- Effet de bord traité : le gate est copié dans `dist/scripts/` → dérive créée puis résorbée par `npm --prefix plugin/opencode run generate` (commit séparé).
- Preuve : T2 rouge avant (54 OK / 2 KO, `1 violation`), vert après (55 OK / 1 KO) ; gate : `PASS — 131 fichier(s) analysé(s), 0 violation, 3 exception(s) déclarée(s)`.
- KO résiduel T3d : identique sur la base (55 OK / 1 KO, log base) — artefact de poste (python3 du venv jetable relié par lien symbolique dans un PATH réduit perd PyYAML) ; non lié.
- Commits : ab94d958 (gate), 38716cb8 (dist régénéré).
