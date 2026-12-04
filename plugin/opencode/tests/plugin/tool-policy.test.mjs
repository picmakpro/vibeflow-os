// Liste blanche d'outils, normalisation, patch éclaté, shell (cwd, program), automation_create (OC-D-24 a, b).
import test from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, mkdtempSync, realpathSync, symlinkSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { KNOWN_SHELLS, READ_ONLY_TOOLS, ToolRefusal, normalizeTool, parseAllowList, parsePatch, patchToCalls, planCall } from "../../lib/tool-policy.js";

const P = "/p/lab";
const plan = (tool, input, extra = {}) => planCall({ tool, input, projectDir: P, sessionDir: P, ...extra });
const refused = (tool, input, extra) => assert.throws(() => plan(tool, input, extra), ToolRefusal, `${tool} devait être refusé`);

test("normalisation : casse, alias bash/Bash -> shell, apply_patch -> patch, task -> subagent", () => {
  assert.equal(normalizeTool("Bash"), "shell");
  assert.equal(normalizeTool("BASH"), "shell");
  assert.equal(normalizeTool("bash"), "shell");
  assert.equal(normalizeTool("SHELL"), "shell");
  assert.equal(normalizeTool("apply_patch"), "patch");
  assert.equal(normalizeTool("Apply_Patch"), "patch");
  assert.equal(normalizeTool("Task"), "subagent");
  assert.equal(normalizeTool("experimental_image_generate"), "generate_image");
  assert.equal(normalizeTool(" Write "), "write");
  assert.equal(normalizeTool(undefined), "");
  assert.equal(normalizeTool(12), "");
});

test("un nom d'outil inconnu est refusé ; une casse ou un alias ne contourne pas la garde", () => {
  for (const t of ["frobnicate", "", "  ", "mcp_server_tool", "context7_resolve_library_id", "todoist_create_task", "list", "cd"]) refused(t, {});
  assert.equal(plan("Bash", { command: "ls" }).kind, "guard");
  assert.equal(plan("BASH", { command: "ls" }).calls[0].toolName, "Bash");
  assert.equal(plan("Write", { path: "a", content: "x" }).calls[0].toolName, "Write");
  assert.equal(plan("EDIT", { path: "a", oldString: "o", newString: "n" }).calls[0].toolName, "Edit");
  assert.equal(plan("READ", { path: "a" }).calls[0].toolName, "Read");
});

test("outils en lecture seule nommés : passent ; todo* exact seulement", () => {
  for (const t of ["glob", "grep", "webfetch", "websearch", "question", "skill", "subagent", "todowrite", "todoread", "Task", "GLOB"]) {
    assert.equal(plan(t, {}).kind, "pass", t);
  }
  assert.deepEqual([...READ_ONLY_TOOLS].sort(), ["glob", "grep", "question", "read", "skill", "subagent", "todoread", "todowrite", "webfetch", "websearch"]);
});

test("execute (Code Mode), MCP, generate_image : refusés par défaut, ouvrables par la liste explicite", () => {
  for (const t of ["execute", "generate_image", "generate_video", "experimental_image_generate", "context7_get_library_docs"]) {
    refused(t, {});
    assert.equal(plan(t, {}, { allow: parseAllowList(normalizeTool(t)) }).kind, "pass", `${t} ouvert par la liste`);
  }
  refused("execute", {}, { allow: parseAllowList("generate_image") });
});

test("parseAllowList : noms exacts, pas de joker, séparateurs virgule et espace", () => {
  assert.deepEqual([...parseAllowList("execute, generate_image  Bash")].sort(), ["execute", "generate_image", "shell"]);
  assert.deepEqual([...parseAllowList("*")], []);
  assert.deepEqual([...parseAllowList("mcp_*, ../x")], []);
  assert.deepEqual([...parseAllowList(undefined)], []);
  assert.deepEqual([...parseAllowList(["Execute"])], ["execute"]);
});

test("automation_create : action prompt passe ; shell, code, absente ou illisible refusées ; ouvrable par la liste", () => {
  const mk = (action) => ({ name: "n", trigger: { type: "at", at: "2027-01-01T00:00:00Z" }, action });
  assert.equal(plan("automation_create", mk({ type: "prompt", prompt: "x" })).kind, "pass");
  refused("automation_create", mk({ type: "shell", command: "rm -rf /" }));
  refused("automation_create", mk({ type: "code", code: "1" }));
  refused("automation_create", mk({ type: "SHELL", command: "x" }));
  refused("automation_create", mk(undefined));
  refused("automation_create", mk("shell"));
  refused("automation_create", undefined);
  refused("automation_create", {});
  assert.equal(plan("automation_create", mk({ type: "shell", command: "x" }), { allow: parseAllowList("automation_create") }).kind, "pass");
  for (const t of ["automation_list", "automation_pause", "automation_resume", "automation_delete"]) refused(t, { id: "a" });
});

test("shell : le cwd effectif (workdir, sinon cwd, sinon dossier de la session) est transmis", () => {
  assert.equal(plan("shell", { command: "ls" }).cwd, P);
  assert.equal(plan("shell", { command: "ls", workdir: "sub/d" }).cwd, "/p/lab/sub/d");
  assert.equal(plan("shell", { command: "ls", cwd: "x" }).cwd, "/p/lab/x");
  assert.equal(plan("shell", { command: "ls", workdir: "/p/lab/abs", cwd: "/p/lab/abs" }).cwd, "/p/lab/abs");
  assert.equal(planCall({ tool: "shell", input: { command: "ls", workdir: "w" }, projectDir: P, sessionDir: "/p/lab/s" }).cwd, "/p/lab/s/w");
});

test("shell : cwd hors du projet refusé (absolu, .., session hors projet), lien symbolique sortant compris", () => {
  refused("shell", { command: "ls", workdir: "/etc" });
  refused("shell", { command: "ls", workdir: "../autre" });
  refused("shell", { command: "ls", cwd: "/p/labo" });
  refused("shell", { command: "ls", workdir: 5 });
  assert.throws(() => planCall({ tool: "shell", input: { command: "ls" }, projectDir: P, sessionDir: "/ailleurs" }), ToolRefusal);
  const root = realpathSync(mkdtempSync(path.join(tmpdir(), "vf-tp-")));
  const proj = path.join(root, "proj");
  const out = path.join(root, "out");
  mkdirSync(proj); mkdirSync(out);
  symlinkSync(out, path.join(proj, "lien"));
  const p = (workdir) => planCall({ tool: "shell", input: { command: "ls", workdir }, projectDir: proj, sessionDir: proj });
  assert.throws(() => p("lien"), ToolRefusal);
  assert.equal(p(".").cwd, proj);
});

test("shell : program non shell connu refusé ; shell connu accepté", () => {
  for (const program of ["python3", "/usr/bin/perl", "node", "", 3, ["bash"]]) refused("shell", { command: "x", program });
  refused("shell", { command: "x", shell: "python" });
  for (const k of KNOWN_SHELLS) assert.equal(plan("shell", { command: "x", program: `/bin/${k}` }).kind, "guard", k);
  assert.equal(plan("shell", { command: "x", shell: "/bin/ZSH" }).kind, "guard");
});

test("write/edit/read : chemin relatif résolu contre le dossier de la session, filePath accepté", () => {
  const sess = (tool, input) => planCall({ tool, input, projectDir: P, sessionDir: "/p/lab/wt" }).calls[0].toolInput.file_path;
  assert.equal(sess("write", { path: "a.js", content: "x" }), "/p/lab/wt/a.js");
  assert.equal(sess("edit", { filePath: "b.js", oldString: "o", newString: "n" }), "/p/lab/wt/b.js");
  assert.equal(sess("read", { path: "/abs/c" }), "/abs/c");
  assert.equal(planCall({ tool: "write", input: { path: "a.js", content: "x" }, projectDir: P }).calls[0].toolInput.file_path, "/p/lab/a.js");
  assert.throws(() => plan("write", { path: "a\0b", content: "x" }), TypeError);
});

const PATCH = [
  "*** Begin Patch",
  "*** Add File: src/new.js",
  "+const a = 1;",
  "+const b = 2;",
  "*** Update File: src/old.js",
  "@@",
  " ctx",
  "-ancien",
  "+nouveau",
  "*** Update File: src/from.js",
  "*** Move to: src/to.js",
  "@@",
  "-x",
  "+y",
  "*** Delete File: src/gone.js",
  "*** End Patch",
  "",
].join("\n");

test("patch : éclaté par fichier en Write/Edit, déplacement et suppression compris", () => {
  const calls = plan("apply_patch", { patchText: PATCH }).calls;
  assert.deepEqual(calls.map((c) => [c.toolName, c.toolInput.file_path]), [
    ["Write", "/p/lab/src/new.js"],
    ["Edit", "/p/lab/src/old.js"],
    ["Edit", "/p/lab/src/from.js"],
    ["Write", "/p/lab/src/to.js"],
    ["Write", "/p/lab/src/gone.js"],
  ]);
  assert.equal(calls[0].toolInput.content, "const a = 1;\nconst b = 2;");
  assert.equal(calls[1].toolInput.old_string, "ctx\nancien");
  assert.equal(calls[1].toolInput.new_string, "ctx\nnouveau");
  assert.equal(calls[4].toolInput.content, "");
  assert.equal(plan("patch", { patchText: PATCH }).cwd, P);
});

test("patch illisible : refusé (texte absent, balises absentes, marqueur inconnu, Move hors Update, ligne orpheline, vide)", () => {
  const bad = [
    undefined, 12, "", "   ", "pas un patch",
    "*** Begin Patch\n*** Add File: a\n+x\n",
    "*** Add File: a\n+x\n*** End Patch",
    "*** Begin Patch\n*** End Patch",
    "*** Begin Patch\n*** Frobnicate File: a\n*** End Patch",
    "*** Begin Patch\n*** Move to: b\n*** End Patch",
    "*** Begin Patch\n*** Add File: a\n*** Move to: b\n*** End Patch",
    "*** Begin Patch\nligne orpheline\n*** End Patch",
    "*** Begin Patch\n*** Add File: \n+x\n*** End Patch",
    "*** Begin Patch\n*** Add File: a\nsans plus\n*** End Patch",
    "*** Begin Patch\n*** Delete File: a\n+contenu\n*** End Patch",
    "*** Begin Patch\n*** Update File: a\n?bizarre\n*** End Patch",
    "*** Begin Patch\n*** Add File: a\u0000b\n+x\n*** End Patch",
  ];
  for (const patchText of bad) refused("patch", { patchText });
  assert.throws(() => plan("patch", undefined), TypeError);
  assert.throws(() => parsePatch(PATCH.replace("*** End Patch", "")), ToolRefusal);
  assert.equal(patchToCalls("*** Begin Patch\r\n*** Add File: a\r\n+x\r\n*** End Patch\r\n", P).length, 1);
});

// F1 (re-vérification 91) : `path` ET `filePath` (ou `workdir` ET `cwd`) présents — OpenCode peut lire l'autre clé que celle jugée.
test("F1 : toutes les clés de chemin présentes sont jugées, un appel de garde par chemin distinct", () => {
  const w = plan("write", { path: "src/ok.js", filePath: ".planning/STATE.md", content: "x" });
  assert.deepEqual(w.calls.map((c) => c.toolInput.file_path), ["/p/lab/src/ok.js", "/p/lab/.planning/STATE.md"]);
  const e = plan("edit", { path: "a.js", filePath: "b.js", oldString: "o", newString: "n", replaceAll: true });
  assert.deepEqual(e.calls.map((c) => [c.toolName, c.toolInput.file_path, c.toolInput.replace_all]), [["Edit", "/p/lab/a.js", true], ["Edit", "/p/lab/b.js", true]]);
  const r = plan("read", { path: "a", filePath: "/etc/secret", limit: 3 });
  assert.deepEqual(r.calls.map((c) => c.toolInput.file_path), ["/p/lab/a", "/etc/secret"]);
  assert.ok(r.calls.every((c) => c.toolInput.limit === 3));
});

test("F1 : deux clés qui résolvent au même chemin = un seul appel ; une clé illisible ou vide est refusée", () => {
  assert.equal(plan("write", { path: "a.js", filePath: "/p/lab/a.js", content: "x" }).calls.length, 1);
  assert.throws(() => plan("write", { path: "a.js", filePath: 5, content: "x" }), TypeError);
  assert.throws(() => plan("write", { path: 5, filePath: "b.js", content: "x" }), TypeError);
  assert.throws(() => plan("write", { path: "a.js", filePath: "", content: "x" }), TypeError);
  assert.throws(() => plan("read", { path: "a.js", filePath: "b\0" }), TypeError);
});

test("F1 : `workdir` et `cwd` qui diffèrent -> refus ; identiques -> passe ; un `cwd` hors projet reste refusé seul", () => {
  refused("shell", { command: "ls", workdir: "src", cwd: "/etc" });
  refused("shell", { command: "ls", workdir: "src", cwd: "other" });
  refused("shell", { command: "ls", workdir: "src", cwd: 5 });
  assert.equal(plan("shell", { command: "ls", workdir: "src", cwd: "src" }).cwd, "/p/lab/src");
  assert.equal(plan("shell", { command: "ls", workdir: "src", cwd: "/p/lab/src" }).cwd, "/p/lab/src");
  refused("shell", { command: "ls", cwd: "/etc" });
});
