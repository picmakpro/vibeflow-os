# Quick 261204-fix91b — correction ciblée de la re-vérification de la Phase 91

- **F1 (moyenne)** `tool-policy.js` : `path` ET `filePath` présents -> un geste de garde par chemin distinct (write/edit/read) ;
  `workdir` ET `cwd` différents -> `ToolRefusal`. Le test historique qui figeait « workdir l'emporte, cwd ignoré » est recalé.
- **F3 (basse)** `memory.js` : `nlink > 1` (lstat puis fstat) -> fichier non lu, perte déclarée.
- README : limites M1 / `program` nom de base / `webfetch`-`websearch` sans garde / MCP refusés par défaut.
- Rouge avant (ancien code, 4 tests : 3 F1, 1 F3) ; vert après : tool-policy 15, tool-catalogue 6, pretool-policy 9, memory 18 ; `CI=true test-plugin-v2.sh` 275/275.
