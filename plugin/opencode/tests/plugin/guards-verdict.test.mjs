// Matrice des verdicts, séquence, payload, environnement et codemode (P91-D-09, P91-D-10).
import test from "node:test";
import assert from "node:assert/strict";
import { existsSync, mkdtempSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { setup } from "./helpers/pretool-env.mjs";
import { fakeGuards } from "./helpers/fake-table.mjs";
import { GuardRefusal, interpretPretool } from "../../lib/guards.js";
import { pluginRoot } from "./helpers/mutate.mjs";

const J = (o) => JSON.stringify(o);
const DENY = (r) => J({ hookSpecificOutput: { hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: r } });
const DEC = (d) => J({ hookSpecificOutput: { hookEventName: "PreToolUse", permissionDecision: d } });

async function verdict(opts) {
  const f = fakeGuards([["g.sh", opts]]);
  const s = setup({ table: f.table, paths: f.paths });
  return { s, run: () => s.call("shell", { command: "x" }) };
}
const refusal = (kind) => (e) => e instanceof GuardRefusal && e.kind === kind && e.message.startsWith("VF-GARDE [g.sh] ") && e.message.includes("Réparation :");

test("stdout vide + exit 0 : passe", async () => { await (await verdict({})).run(); });
test("permissionDecision allow : passe", async () => { await (await verdict({ stdout: DEC("allow") })).run(); });
test("deny : refus qui porte permissionDecisionReason", async () => {
  await assert.rejects((await verdict({ stdout: DENY("R1") })).run(), (e) => refusal("deny")(e) && e.message.includes("R1"));
});
test("ask : refus kind ask", async () => { await assert.rejects((await verdict({ stdout: DEC("ask") })).run(), refusal("ask")); });
test("systemMessage seul : passe et la note de session de la racine porte la ligne", async () => {
  const v = await verdict({ stdout: J({ systemMessage: "S" }) });
  await v.run();
  assert.ok(v.s.notes.take("RA").includes("[vf-hook g.sh] S"));
});
test("exit 2 + stderr : refus qui contient stderr", async () => {
  await assert.rejects((await verdict({ exit: 2, stderr: "E2" })).run(), (e) => refusal("exit2")(e) && e.message.includes("E2"));
});
test("exit 2 sans stderr : repli sur stdout", async () => {
  await assert.rejects((await verdict({ exit: 2, stdout: "O2" })).run(), (e) => refusal("exit2")(e) && e.message.includes("O2"));
});
test("exit 17 : refus kind exit qui cite 17", async () => {
  await assert.rejects((await verdict({ exit: 17 })).run(), (e) => refusal("exit")(e) && e.message.includes("17"));
});
test("exit 1 : refus", async () => { await assert.rejects((await verdict({ exit: 1 })).run(), refusal("exit")); });
test("décision absente ou inconnue : sortie illisible", async () => {
  await assert.rejects((await verdict({ stdout: J({ hookSpecificOutput: {} }) })).run(), refusal("unreadable"));
  await assert.rejects((await verdict({ stdout: DEC("maybe") })).run(), refusal("unreadable"));
});

test("séquence : première garde deny, la seconde ne tourne pas", async () => {
  const marker = path.join(mkdtempSync(path.join(tmpdir(), "vf-m-")), "trace");
  const f = fakeGuards([["a.sh", { stdout: DENY("PREMIER") }], ["b.sh", { appendTo: marker }]]);
  const s = setup({ table: f.table, paths: f.paths });
  await assert.rejects(s.call("shell", { command: "x" }), /PREMIER/);
  assert.equal(existsSync(marker), false);
  assert.equal(s.spawns(), 1);
});
test("séquence : première allow, seconde deny : refus de la seconde", async () => {
  const f = fakeGuards([["a.sh", {}], ["b.sh", { stdout: DENY("SECOND") }]]);
  const s = setup({ table: f.table, paths: f.paths });
  await assert.rejects(s.call("shell", { command: "x" }), (e) => e.message.startsWith("VF-GARDE [b.sh] ") && e.message.includes("SECOND"));
  assert.equal(s.spawns(), 2);
});

test("payload et environnement : racine, forme Claude, cwd du projet", async () => {
  const dir = mkdtempSync(path.join(tmpdir(), "vf-cap-"));
  const stdinF = path.join(dir, "stdin.json");
  const envF = path.join(dir, "env.txt");
  const f = fakeGuards([["c.sh", { captureStdinTo: stdinF, captureEnvTo: envF }]]);
  const s = setup({ table: f.table, paths: f.paths });
  await s.call("write", { path: "sous/x.md", content: "c" }, { sessionID: "CA", agent: "vf-coder" });
  const p = JSON.parse(readFileSync(stdinF, "utf8"));
  assert.equal(p.session_id, "RA");
  assert.equal(p.hook_event_name, "PreToolUse");
  assert.equal(p.tool_name, "Write");
  assert.equal(p.tool_input.file_path, path.join(s.lab, "sous/x.md"));
  assert.equal(p.agent_type, "vf-coder");
  assert.equal(p.cwd, s.lab);
  const env = Object.fromEntries(readFileSync(envF, "utf8").split("\n").filter(Boolean).map((l) => [l.slice(0, l.indexOf("=")), l.slice(l.indexOf("=") + 1)]));
  assert.equal(env.CLAUDE_CODE_SESSION_ID, "RA");
  assert.equal(env.VF_SESSION_ID, "RA");
  assert.equal(env.VF_OPENCODE_ROOT, pluginRoot());
  assert.equal(env.VF_PLUGIN_ROOT, pluginRoot());
  assert.equal(env.VF_RUNTIME, "opencode");
  assert.equal(env.PWD, s.lab);
});

test("codemode : mêmes gardes que l'appel direct ; l'outil execute est refusé par défaut (OC-D-24 a), sans spawn, ouvrable par la liste explicite", async () => {
  const f = fakeGuards([["a.sh", {}]]);
  const a = setup({ table: f.table, paths: f.paths });
  await a.call("write", { path: "x.md", content: "c" }, { codemode: false });
  const b = setup({ table: f.table, paths: f.paths });
  await b.call("write", { path: "x.md", content: "c" }, { codemode: true });
  assert.equal(a.spawns(), 1);
  assert.equal(b.spawns(), a.spawns());
  const c = setup({ table: f.table, paths: f.paths });
  await assert.rejects(c.call("execute", { code: "x" }, { codemode: false }), (e) => e instanceof GuardRefusal && e.kind === "tool");
  assert.equal(c.spawns(), 0);
  const d = setup({ table: f.table, paths: f.paths, allowTools: ["execute"] });
  await d.call("execute", { code: "x" }, { codemode: false });
  assert.equal(d.spawns(), 0);
});

test("interpretPretool est pure : même entrée, même verdict", () => {
  const r = { status: "exited", code: 0, stdout: "", stderr: "" };
  assert.deepEqual(interpretPretool(r, "x.sh"), { allow: true });
  assert.throws(() => interpretPretool({ status: "exited", code: 3, stdout: "", stderr: "z" }, "x.sh"), GuardRefusal);
});
