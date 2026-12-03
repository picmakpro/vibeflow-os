// Les cinq refus d'OCED-14 : un test chacun — délai, interpréteur absent, script absent, sortie illisible, erreur interne.
import test from "node:test";
import assert from "node:assert/strict";
import { setup } from "./helpers/pretool-env.mjs";
import { fakeGuards } from "./helpers/fake-table.mjs";
import { GuardRefusal } from "../../lib/guards.js";

const refusal = (kind, script = "g.sh") => (e) =>
  e instanceof GuardRefusal && e.kind === kind && e.message.startsWith(`VF-GARDE [${script}] `) && e.message.includes("Réparation :");

test("refus 1 — délai dépassé : timeout en moins de 3 s, message qui cite le délai", async () => {
  const f = fakeGuards([["g.sh", { sleepSec: 30 }]]);
  const s = setup({ table: f.table, paths: f.paths, options: { guardTimeoutMs: 300 } });
  const t0 = Date.now();
  await assert.rejects(s.call("shell", { command: "x" }), (e) => refusal("timeout")(e) && e.message.includes("300"));
  assert.ok(Date.now() - t0 < 3000);
});

test("refus 2 — interpréteur absent : ENOENT cité avec le chemin", async () => {
  const f = fakeGuards([["g.sh", {}]]);
  const s = setup({ table: f.table, paths: f.paths, options: { bash: "/nonexistent/vf-bash" } });
  await assert.rejects(s.call("shell", { command: "x" }), (e) => refusal("interpreter")(e) && e.message.includes("ENOENT") && e.message.includes("/nonexistent/vf-bash"));
});

test("refus 3 — script absent : contrôlé avant le spawn, aucun spawn", async () => {
  const f = fakeGuards([["g.sh", {}]]);
  f.table.entries[0] = { ...f.table.entries[0], script: "absent.sh", args: ["{{VF_SCRIPTS}}/absent.sh"] };
  const s = setup({ table: f.table, paths: f.paths });
  await assert.rejects(s.call("shell", { command: "x" }), (e) => refusal("missing", "absent.sh")(e) && e.message.includes(f.dir));
  assert.equal(s.spawns(), 0);
});

test("refus 4 — sortie illisible : texte, tableau, objet sans hookSpecificOutput", async () => {
  for (const out of ["pas du json", "[1,2]", '{"foo":1}']) {
    const f = fakeGuards([["g.sh", { stdout: out }]]);
    const s = setup({ table: f.table, paths: f.paths });
    await assert.rejects(s.call("shell", { command: "x" }), refusal("unreadable"), out);
  }
});

test("refus 5a — erreur interne : session.get qui rejette", async () => {
  const f = fakeGuards([["g.sh", {}]]);
  const s = setup({ table: f.table, paths: f.paths, ctxOpts: { failGet: new Set(["CA"]) } });
  await assert.rejects(s.call("shell", { command: "x" }), refusal("internal", "vf-bridge"));
  assert.equal(s.spawns(), 0);
});

test("refus 5b — erreur interne : table illisible refuse tout outil, y compris glob", async () => {
  const s = setup({ tableError: new Error("JSON cassé") });
  await assert.rejects(s.call("glob", { pattern: "**" }), refusal("internal", "vf-bridge"));
  await assert.rejects(s.call("shell", { command: "x" }), refusal("internal", "vf-bridge"));
});

test("refus 5c — erreur interne : write sans path", async () => {
  const f = fakeGuards([["g.sh", {}]]);
  const s = setup({ table: f.table, paths: f.paths });
  await assert.rejects(s.call("write", { content: "x" }), refusal("internal", "vf-bridge"));
});
