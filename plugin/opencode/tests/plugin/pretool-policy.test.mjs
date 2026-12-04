// Crochet execute.before : cwd effectif et dossier de session transmis aux gardes, patch éclaté, refus de la liste blanche (OC-D-24 a, b).
import test from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, readFileSync, realpathSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { fakeGuards } from "./helpers/fake-table.mjs";
import { makeLab, setup } from "./helpers/pretool-env.mjs";
import { GuardRefusal } from "../../lib/guards.js";

const payloads = (file) => readFileSync(file, "utf8").split("\n").filter(Boolean).map((l) => JSON.parse(l));
const rig = (opts = {}) => {
  const log = path.join(mkdtempSync(path.join(tmpdir(), "vf-pp-")), "stdin.jsonl");
  const f = fakeGuards([["g.sh", { appendStdinTo: log }]]);
  const s = setup({ table: f.table, paths: f.paths, ...opts });
  return { s, log, f };
};

test("shell : le payload porte le cwd EFFECTIF (workdir relatif résolu contre le dossier de la session)", async () => {
  const lab = makeLab();
  const wt = path.join(lab, "wt");
  const { s, log } = rig({ lab, sessions: { RA: {}, CA: { parentID: "RA", directory: wt } } });
  await s.call("shell", { command: "ls", workdir: "sub" });
  await s.call("shell", { command: "ls" });
  const [a, b] = payloads(log);
  assert.equal(a.cwd, path.join(wt, "sub"));
  assert.equal(a.tool_input.command, "ls");
  assert.equal(b.cwd, wt);
});

test("shell : sans dossier de session rendu par session.get, retombe sur le projet", async () => {
  const lab = makeLab();
  const { s, log } = rig({ lab });
  await s.call("shell", { command: "ls" });
  assert.equal(payloads(log)[0].cwd, lab);
});

test("shell : cwd hors du projet refusé AVANT toute garde", async () => {
  const { s } = rig();
  await assert.rejects(s.call("shell", { command: "ls", workdir: "/etc" }), (e) => e instanceof GuardRefusal && e.kind === "tool" && e.message.includes("hors du projet"));
  assert.equal(s.spawns(), 0);
  const outside = realpathSync(mkdtempSync(path.join(tmpdir(), "vf-out-")));
  const lab = makeLab();
  const r2 = rig({ lab, sessions: { RA: {}, CA: { parentID: "RA", directory: outside } } });
  await assert.rejects(r2.s.call("shell", { command: "ls" }), (e) => e.kind === "tool");
});

test("shell : programme non shell refusé", async () => {
  const { s } = rig();
  await assert.rejects(s.call("shell", { command: "print(1)", program: "python3" }), (e) => e.kind === "tool" && e.message.includes("pas un shell connu"));
  assert.equal(s.spawns(), 0);
});

test("write relatif : le chemin transmis est résolu contre le dossier de la session", async () => {
  const lab = makeLab();
  const wt = path.join(lab, "wt");
  const { s, log } = rig({ lab, sessions: { RA: {}, CA: { parentID: "RA", directory: wt } } });
  await s.call("write", { path: "a.txt", content: "x" });
  assert.equal(payloads(log)[0].tool_input.file_path, path.join(wt, "a.txt"));
});

test("patch : un geste Claude par fichier, chacun rejoué contre les gardes ; le premier refus bloque tout", async () => {
  const lab = makeLab();
  const { s, log } = rig({ lab });
  const text = "*** Begin Patch\n*** Add File: a.js\n+x\n*** Update File: b.js\n@@\n-o\n+n\n*** Delete File: c.js\n*** End Patch\n";
  await s.call("patch", { patchText: text });
  assert.deepEqual(payloads(log).map((p) => [p.tool_name, path.relative(lab, p.tool_input.file_path)]), [["Write", "a.js"], ["Edit", "b.js"], ["Write", "c.js"]]);
  const f = fakeGuards([["g.sh", { exit: 2, stderr: "interdit" }]]);
  const r = setup({ table: f.table, paths: f.paths });
  await assert.rejects(r.call("apply_patch", { patchText: text }), (e) => e.kind === "exit2" && e.message.includes("interdit"));
  assert.equal(r.spawns(), 1, "arrêt au premier refus");
});

test("patch illisible : refus sans aucun spawn", async () => {
  const { s } = rig();
  await assert.rejects(s.call("patch", { patchText: "n'importe quoi" }), (e) => e.kind === "tool" && e.message.includes("patch illisible"));
  await assert.rejects(s.call("patch", {}), (e) => e.kind === "tool");
  assert.equal(s.spawns(), 0);
});

test("un outil inconnu est refusé par le crochet ; casse et alias ne contournent rien ; glob passe sans spawn", async () => {
  const { s } = rig();
  await assert.rejects(s.call("frobnicate", {}), (e) => e instanceof GuardRefusal && e.kind === "tool");
  await assert.rejects(s.call("Bash", { command: "ls", workdir: "/etc" }), (e) => e.kind === "tool");
  await s.call("BASH", { command: "x" });
  assert.equal(s.spawns(), 1, "BASH est normalisé en shell : les gardes Bash jouent");
  const before = s.spawns();
  await s.call("glob", { pattern: "**" });
  assert.equal(s.spawns(), before);
});

test("F1 : write avec `path` ET `filePath` — la garde voit les deux chemins (le second ne passe plus inaperçu)", async () => {
  const { s, log } = rig();
  await s.call("write", { path: "src/ok.js", filePath: ".planning/STATE.md", content: "x" });
  const ps = payloads(log).map((p) => path.basename(p.tool_input.file_path));
  assert.deepEqual(ps, ["ok.js", "STATE.md"]);
});
