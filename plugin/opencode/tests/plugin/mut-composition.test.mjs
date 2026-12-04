// Mutants de la composition et des gardes du squelette 91-01 (OCED-19) : l'assistant de mutation n'existait pas en vague 1.
import test from "node:test";
import assert from "node:assert/strict";
import { runMutant } from "./helpers/mutate.mjs";

const killed = (name, args) =>
  test(`mutant ${name} tué`, () => {
    const r = runMutant(args);
    assert.notEqual(r.code, 0, `mutant « ${name} » SURVIT\n${r.stdout.slice(-400)}`);
  });

killed("(a) enregistrement des artefacts déplacé avant installPretool", {
  file: "lib/plugin.js", testFile: "e2e.test.mjs",
  from: "// 1. gardes PreToolUse (avant tout enregistrement d'artefact)",
  to: "await installRegistrations(ctx, { paths, notes });\n  // 1. gardes PreToolUse",
});
killed("(b) chemin de refus de version qui continue la composition", {
  file: "lib/plugin.js", testFile: "e2e.test.mjs",
  from: "    return;\n  }\n\n  const projectDir",
  to: "  }\n\n  const projectDir",
});
killed("(c) try autour de l'enregistrement retiré", {
  file: "lib/plugin.js", testFile: "e2e.test.mjs",
  from: "  try {\n    await installRegistrations(ctx, { paths, notes });\n  } catch (err) {\n    declare(`[vf-bridge] enregistrement des artefacts impossible : ${err.message}`);\n  }",
  to: "  await installRegistrations(ctx, { paths, notes });",
});
killed("(d) table illisible traitée comme table vide", {
  file: "lib/plugin.js", testFile: "e2e.test.mjs",
  from: "tableError = err;",
  to: "tableError = undefined;",
});
killed("(e) appel de prune() retiré de la composition", {
  file: "lib/plugin.js", testFile: "e2e.test.mjs",
  from: "index.prune();",
  to: "",
});
killed("(f) borne de version.js inversée", {
  file: "lib/version.js", testFile: "version.test.mjs",
  from: 'return v.pre === "";',
  to: 'return v.pre !== "";',
});
killed("(g) notes de session non effacées après take", {
  file: "lib/notes.js", testFile: "notes.test.mjs",
  from: "sessions.delete(sessionID);",
  to: "",
});
killed("(h) {{VF_SCRIPTS}} non substitué à l'intérieur d'un argument", {
  file: "lib/paths.js", testFile: "paths.test.mjs",
  from: '.split("{{VF_SCRIPTS}}").join(scriptsDir)',
  to: ".replace(/^\\{\\{VF_SCRIPTS\\}\\}$/, scriptsDir)",
});
killed("(i) un node:fs devenu fs", {
  file: "lib/paths.js", testFile: "imports.test.mjs",
  from: 'import { existsSync } from "node:fs";',
  to: 'import { existsSync } from "fs";',
});
killed("(j) échec d'installation des gardes sans refus du chargement", {
  file: "lib/plugin.js", testFile: "e2e.test.mjs",
  from: "throw new Error(`VF-GARDE [vf-bridge] gardes PreToolUse non posées, plugin non chargé : ${err.message}`);",
  to: "",
});
killed("(k) table sans entrée pretool acceptée", {
  file: "lib/plugin.js", testFile: "e2e.test.mjs",
  from: 'if (!table.entries.some((e) => e.kind === "pretool")) throw new Error("aucune entrée `pretool` : une table sans garde autoriserait tout");',
  to: "",
});
