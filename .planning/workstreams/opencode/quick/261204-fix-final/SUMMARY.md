# Quick 261204-fix-final — correction ciblée des findings de la recette réelle (Phase 93, OC-D-25)

- **F1** `generator/topology.json` : bloc `cycleChain` (agent `vf-coder`, 7 skills, 16 agents `gsd-*` lancés par les workflows
  de gsd-core 1.24.0, 1 exclu : `gsd-debug-session-manager`, qui dispatche lui-même) ; `computeAllow` l'ajoute à l'allowlist de
  `vf-coder` (3 agents ajoutés : `gsd-planner`, `gsd-executor`, `gsd-advisor-researcher`) ; `dist/` régénéré, profondeur ≤ 2 tenue.
  `tests/cycle-chain.test.mjs` + `tests/fixtures/cycle-chain-agents.json` : échoue si un agent lancé par ces skills manque
  (relevé figé, refait en direct si `~/.claude/gsd-core` existe). Compteurs de `agents.test.mjs` / `config.test.mjs` recalés (22 / 21).
- **F2** `tools/lib/probe-ndjson.mjs` (`providerErrorsOf`), `probe-verdict.mjs`, `vf-model-probe.mjs` : erreur `provider.*` ->
  « NON CONCLUANT : témoin indisponible (provider.free-limit, 429) » (« modèle indisponible » pour la cible), pas de seconde passe,
  rc 3 ; bouchon `provider-limit` dans `fake-opencode.mjs`.
- **F3** `lib/sanitize.js` + `lib/plugin.js` : crochet `execute.after` qui purge `\u0000` de `result.output`, `result.content[].text`
  et `error.message` (forme relevée dans le binaire 2.4.4 : `{status, result:{output,content,metadata}}`, `result` repris par OpenCode).
- **F4** `plugin/dev-orchestrator/scripts/ensure-deps.sh` : `GSD_HOME_NEW`/`GSD_VERSION_FILE_NEW` re-dérivés avant le résumé. **Le défaut
  existait aussi sous Claude Code** (même cause : chemin `<racine>/.claude/gsd-core` absent au démarrage) ; corrigé de la même façon.
  Test E10 (opencode ET claude : pose réussie, échec, dry-run). Non-changement sous Claude : `VF_ENSURE_REFERENCE` (script d'avant,
  4 scénarios, octet pour octet) vert. `dist/scripts/ensure-deps.sh` régénéré.
- **F5** `tools/vf-config.mjs` : registre d'annulation de `--project` sous `.opencode/` (`--file` / `--global` inchangés).
- **F6/F7/R26** `docs/INSTALL.md` et `INSTALL.fr.md` : canal de `/vf-init` (TUI ou `POST /api/session/<id>/command`), `~/.gsd/defaults.json`,
  `.claude/memory/` posé par la garde de début de session, deux limites v1 (`agents-lab-claude-invisibles`, `skill-lab-masque-plugin`),
  section « Statut de la recette » ; `test-install-docs.sh` (clés de limites attendues + section RECETTE).
- Rouge avant : F1 (`computeAllow` : allowlist ≠ topologie ; dist sans `gsd-planner`), F2 (2 tests CLI + 1 unitaire), F3 (hook
  `execute.after` absent), F4 (4 `✗` E10, claude comme opencode), F5 (registre à la racine), F6 (9 `✗` RECETTE sur les docs d'avant).
- Vert après : `test-opencode-node-suites` 30 fichiers rc 0 ; `test-opencode-drift` 14/14 ; `test-opencode-dist` 45/45 ;
  `CI=true test-plugin-v2.sh` 282/282 ; `test-install-docs` 69/69 ; `test-ensure-deps-runtime` 58/58 (avec REFERENCE).
- Hors périmètre, signalé : `check-machine-paths.sh` rc 1 sur `93-RECETTE.md` lignes 38-39 (chemin de config du bac isolé, texte cité) — fichier du
  compartiment tenu par le manager.
