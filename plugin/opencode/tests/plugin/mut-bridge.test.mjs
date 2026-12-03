// Mutants de la table de pont (OCED-19) : chaque garde est tuée par un mutant rouge.
import test from "node:test";
import assert from "node:assert/strict";
import { runMutant } from "./helpers/mutate.mjs";

const killed = (name, args) =>
  test(`mutant ${name} tué`, () => {
    const r = runMutant({ testFile: "bridge.test.mjs", ...args });
    assert.notEqual(r.code, 0, `mutant « ${name} » SURVIT\n${r.stdout.slice(-400)}`);
  });

killed("(a) entriesFor par sous-chaîne au lieu de l'égalité de jeton", {
  file: "lib/bridge-table.js",
  from: 'e.matcher.split("|").includes(toolName)',
  to: "e.matcher.includes(toolName)",
});
killed("(b) --check rend toujours 0", {
  file: "bridge/build-hooks-bridge.mjs",
  from: "if (cur === text) return 0;",
  to: "if (true) return 0;",
});
killed("(c) refus du pipe et du || non final retiré", {
  file: "bridge/build-hooks-bridge.mjs",
  from: '[/\\|/, "pipe `|`"], ',
  to: "",
});
killed("(d) validation du nom de script retirée du chargeur", {
  file: "lib/bridge-table.js",
  from: "!/^[A-Za-z0-9._-]+\\.sh$/.test(e.script)",
  to: "false",
});
killed("(e) entrées triées par nom de script au lieu de l'ordre de la table", {
  file: "lib/bridge-table.js",
  from: "const list = table.entries.filter((e) => e.kind === kind);",
  to: "const list = table.entries.filter((e) => e.kind === kind).sort((a, b) => (a.script < b.script ? -1 : 1));",
});
