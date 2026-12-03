// Mutants M1-M10 du pont PreToolUse (OCED-14, OCED-19) : aucun chemin d'erreur ne devient une autorisation.
import test from "node:test";
import assert from "node:assert/strict";
import { runMutant } from "./helpers/mutate.mjs";

const killed = (name, args) =>
  test(`mutant ${name} tué`, () => {
    const r = runMutant(args);
    assert.notEqual(r.code, 0, `mutant « ${name} » SURVIT\n${r.stdout.slice(-400)}`);
  });

killed("M1 délai → passe", {
  file: "lib/guards.js", testFile: "guards-refus.test.mjs",
  from: 'if (result.status === "timeout") {',
  to: 'if (result.status === "timeout") {\n    return { allow: true };',
});
killed("M2 interpréteur absent (ENOENT) → passe", {
  file: "lib/guards.js", testFile: "guards-refus.test.mjs",
  from: 'if (result.errorCode === "ENOENT") {',
  to: 'if (result.errorCode === "ENOENT") {\n      return { allow: true };',
});
killed("M3 contrôle d'existence du script retiré", {
  file: "lib/guards.js", testFile: "guards-refus.test.mjs",
  from: 'if (!statSync(cmd.scriptPath).isFile()) throw new Error("pas un fichier");',
  to: "",
});
killed("M4 sortie illisible → passe", {
  file: "lib/guards.js", testFile: "guards-refus.test.mjs",
  from: 'if (obj === undefined || obj === null || typeof obj !== "object" || Array.isArray(obj)) {',
  to: 'if (obj === undefined || obj === null || typeof obj !== "object" || Array.isArray(obj)) {\n    return { allow: true };',
});
killed("M5 catch du gestionnaire avale l'exception interne", {
  file: "lib/pretool.js", testFile: "guards-refus.test.mjs",
  from: 'throw new GuardRefusal("internal", "vf-bridge", ',
  to: 'return; throw new GuardRefusal("internal", "vf-bridge", ',
});
killed("M6 ask → passe", {
  file: "lib/guards.js", testFile: "guards-verdict.test.mjs",
  from: 'if (d === "ask") throw new GuardRefusal(',
  to: 'if (d === "ask") return { allow: true }; if (false) throw new GuardRefusal(',
});
killed("M7 code 2 → passe", {
  file: "lib/guards.js", testFile: "guards-verdict.test.mjs",
  from: "if (code === 2) {",
  to: "if (code === 2) {\n    return { allow: true };",
});
killed("M8 code 17 → passe", {
  file: "lib/guards.js", testFile: "guards-verdict.test.mjs",
  from: "if (code !== 0) {",
  to: "if (code !== 0 && code !== 17) {",
});
killed("M9 la séquence continue après un refus", {
  file: "lib/guards.js", testFile: "guards-verdict.test.mjs",
  from: "const v = interpretPretool(result, entry.script, { timeoutMs: delay, bin: cmd.bin });",
  to: "let v; try { v = interpretPretool(result, entry.script, { timeoutMs: delay, bin: cmd.bin }); } catch (e) { continue; }",
});
killed("M10 exemption codemode ajoutée", {
  file: "lib/pretool.js", testFile: "guards-verdict.test.mjs",
  from: "const mapped = mapTool(event.tool, event.input, projectDir);",
  to: "if (event.codemode) return;\n      const mapped = mapTool(event.tool, event.input, projectDir);",
});
