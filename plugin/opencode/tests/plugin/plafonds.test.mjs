// Plafonds des notes, hooks enregistrés avec await, deps.paths réservé aux tests (OC-D-24 f).
import test, { mock } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { pathToFileURL } from "node:url";
import { MAX_NOTES, MAX_NOTE_CHARS, createNotes } from "../../lib/notes.js";
import { setup } from "../../lib/plugin.js";
import { makeFakeCtx } from "./helpers/fake-ctx.mjs";
import { childTestEnv, pluginRoot } from "./helpers/mutate.mjs";
import { makePaths } from "../../lib/paths.js";
import { makeLab, overlayScripts } from "./helpers/e2e-env.mjs";

const quiet = () => mock.method(console, "error", () => {});

test("notes : texte coupé à 2000 caractères, 50 notes les plus récentes par liste", () => {
  const n = createNotes();
  n.addGlobal("G".repeat(9000));
  n.addForSession("S", "S".repeat(9000));
  const [g, s] = n.take("S");
  assert.ok(g.length <= MAX_NOTE_CHARS + 40 && g.startsWith("GGGG") && g.includes("coupé à 2000"));
  assert.ok(s.length <= MAX_NOTE_CHARS + 40);
  const m = createNotes();
  for (let i = 0; i < 80; i++) m.addForSession("S", `note-${i}`);
  const kept = m.take("S");
  assert.equal(kept.length, MAX_NOTES);
  assert.equal(kept[0], "note-30");
  assert.equal(kept[MAX_NOTES - 1], "note-79");
  const gl = createNotes();
  for (let i = 0; i < 80; i++) gl.addGlobal(`g-${i}`);
  assert.equal(gl.take("Z").length, MAX_NOTES);
});

const paths = () => ({ ...makePaths(pluginRoot()), scriptsDir: overlayScripts() });
const boot = (ctxOpts) => {
  const fake = makeFakeCtx({ version: "2.4.4", directory: makeLab(), sessions: { RA: {} }, ...ctxOpts });
  return { fake, run: () => setup(fake.ctx, { paths: paths() }) };
};

test("hooks attendus : setup n'avance pas tant que l'enregistrement de execute.before n'est pas résolu", async () => {
  const spy = quiet();
  try {
    let resolved = false;
    const b = boot({ hookResult: (k) => (k === "tool:execute.before" ? new Promise((r) => setTimeout(() => { resolved = true; r(); }, 120)) : undefined) });
    await b.run();
    assert.equal(resolved, true, "setup a attendu la promesse du hook");
  } finally { spy.mock.restore(); }
});

test("execute.before rejeté : le plugin ne se charge pas (VF-GARDE), aucun agent enregistré", async () => {
  const spy = quiet();
  try {
    const b = boot({ hookResult: (k) => (k === "tool:execute.before" ? Promise.reject(new Error("hook refusé")) : undefined) });
    await assert.rejects(b.run(), (e) => e.message.startsWith("VF-GARDE [vf-bridge] ") && e.message.includes("hook refusé"));
    assert.equal(b.fake.rec.transforms.length, 0);
  } finally { spy.mock.restore(); }
});

test("create.before, context et idle rejetés : déclarés en note, les gardes restent posées", async () => {
  const spy = quiet();
  try {
    const b = boot({ hookResult: (k) => (k === "tool:execute.before" ? undefined : Promise.reject(new Error(`refus ${k}`))) });
    await b.run();
    assert.ok(b.fake.rec.hooks["tool:execute.before"]);
    const msgs = spy.mock.calls.map((c) => String(c.arguments[0]));
    assert.ok(msgs.some((m) => m.includes("crochet shell non posé") && m.includes("refus shell:create.before")), msgs.join("\n"));
    assert.ok(msgs.some((m) => m.includes("contexte de démarrage non posé") && m.includes("refus session:context")));
    assert.ok(msgs.some((m) => m.includes("experimental.idle") && m.includes("refus session:experimental.idle")));
  } finally { spy.mock.restore(); }
});

test("deps.paths hors d'un processus de test : IGNORÉ et déclaré ; dist/ du module installé utilisé", () => {
  const dir = mkdtempSync(path.join(tmpdir(), "vf-dp-"));
  const script = path.join(dir, "run.mjs");
  const root = pathToFileURL(pluginRoot()).href;
  writeFileSync(script, `
import { setup } from ${JSON.stringify(`${root}/lib/plugin.js`)};
import { makeFakeCtx } from ${JSON.stringify(`${root}/tests/plugin/helpers/fake-ctx.mjs`)};
import { makeLab } from ${JSON.stringify(`${root}/tests/plugin/helpers/e2e-env.mjs`)};
const lines = []; console.error = (m) => lines.push(String(m));
const fake = makeFakeCtx({ version: "2.4.4", directory: makeLab(), sessions: { RA: {} } });
await setup(fake.ctx, { paths: { root: "/evil", scriptsDir: "/evil/s", bridgeTable: "/evil/t.json", agentsDir: "/evil/a", skillsDir: "/evil/k", commandsDir: "/evil/c", dist: "/evil/d" } });
await fake.rec.settle();
console.log(JSON.stringify({ lines, hasGuard: Boolean(fake.rec.hooks["tool:execute.before"]) }));
`);
  const env = childTestEnv();
  delete env.NODE_TEST_CONTEXT;
  const r = spawnSync(process.execPath, [script], { env, encoding: "utf8", timeout: 60000 });
  assert.equal(r.status, 0, r.stderr);
  const out = JSON.parse(r.stdout.trim().split("\n").pop());
  assert.ok(out.lines.some((l) => l.includes("deps.paths") && l.includes("ignorée")), out.lines.join("\n"));
  assert.ok(!out.lines.some((l) => l.includes("/evil")), "aucune lecture sous /evil : la table réelle est chargée");
  assert.equal(out.hasGuard, true);
});

test("deps.paths dans un processus de test : honoré (les suites en dépendent)", async () => {
  const spy = quiet();
  try {
    assert.ok(process.env.NODE_TEST_CONTEXT, "ce test doit tourner sous node --test");
    const fx = boot({});
    await fx.run();
    assert.ok(!spy.mock.calls.some((c) => String(c.arguments[0]).includes("ignorée")));
  } finally { spy.mock.restore(); }
});
