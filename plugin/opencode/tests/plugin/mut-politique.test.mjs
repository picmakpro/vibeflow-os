// Mutants de la politique d'outils (OC-D-24 a, b) : liste blanche, normalisation, cwd, program, patch, automation_create.
import test from "node:test";
import assert from "node:assert/strict";
import { reportKill, runMutant } from "./helpers/mutate.mjs";

const killed = (name, args) =>
  test(`mutant ${name} tué`, async (t) => {
    const r = await runMutant(args);
    reportKill(t, name, r, assert);
  });
const TP = { file: "lib/tool-policy.js", testFile: "tool-policy.test.mjs" };

killed("P1 un outil inconnu passe (liste blanche → liste noire)", {
  ...TP,
  from: "  if (READ_ONLY.has(t) || allow.has(t)) return { kind: \"pass\" };\n  throw new ToolRefusal(",
  to: "  if (READ_ONLY.has(t) || allow.has(t)) return { kind: \"pass\" };\n  return { kind: \"pass\" };\n  throw new ToolRefusal(",
});
killed("P2 normalisation : la casse n'est plus ramenée", {
  ...TP,
  from: "const l = name.trim().toLowerCase();",
  to: "const l = name.trim();",
});
killed("P3 alias bash -> shell retiré", {
  ...TP,
  from: '  ["bash", "shell"],\n',
  to: "",
});
killed("P4 alias apply_patch -> patch retiré", {
  ...TP,
  from: '  ["apply_patch", "patch"],\n',
  to: "",
});
killed("P5 cwd hors projet accepté", {
  ...TP,
  from: "if (!insideProject(projectDir, cwd)) {",
  to: "if (false) {",
});
killed("P6 liens symboliques non résolus pour le cwd", {
  ...TP,
  from: "  if (rd !== null && rp !== null) return lexicalInside(rp, rd);\n",
  to: "",
});
killed("P7 program non shell accepté", {
  ...TP,
  from: "if (!KNOWN_SHELLS.includes(prog)) {",
  to: "if (false) {",
});
killed("P8 patch illisible : balise de fin non exigée", {
  ...TP,
  from: 'if (z <= a || lines[z].trim() !== "*** End Patch") throw fail("« *** End Patch » absent");',
  to: "",
});
killed("P9 suppression de fichier ignorée par l'éclatement du patch", {
  ...TP,
  from: 'else if (op.type === "delete") calls.push({ toolName: "Write", toolInput: { file_path: file, content: "" } });',
  to: 'else if (op.type === "delete") { /* ignorée */ }',
});
killed("P10 déplacement : la destination n'est plus gardée", {
  ...TP,
  from: "if (op.move !== undefined) calls.push(",
  to: "if (false) calls.push(",
});
killed("P11 automation_create d'action shell passe", {
  ...TP,
  from: 'if (type === "prompt") return { kind: "pass" };',
  to: 'return { kind: "pass" };',
});
killed("P12 todo* ouvert par préfixe : un outil MCP todoist passe", {
  ...TP,
  from: 'const READ_ONLY = new Set(READ_ONLY_TOOLS);',
  to: 'const READ_ONLY = { has: (n) => READ_ONLY_TOOLS.includes(n) || n.startsWith("todo") };',
});
killed("P13 chemin relatif résolu contre le projet et non contre la session", {
  file: "lib/pretool.js", testFile: "pretool-policy.test.mjs",
  from: "planCall({ tool: event.tool, input: event.input, projectDir, sessionDir, allow })",
  to: "planCall({ tool: event.tool, input: event.input, projectDir, sessionDir: undefined, allow })",
});
killed("P14 la liste explicite est ignorée par le crochet", {
  file: "lib/pretool.js", testFile: "tool-catalogue.test.mjs",
  from: "const allow = allowTools instanceof Set ? allowTools : new Set(allowTools ?? []);",
  to: "const allow = new Set();",
});
killed("P15 cwd effectif non transmis aux gardes (projet à la place)", {
  file: "lib/pretool.js", testFile: "pretool-policy.test.mjs",
  from: "cwd: plan.cwd, toolName: call.toolName",
  to: "cwd: projectDir, toolName: call.toolName",
});
