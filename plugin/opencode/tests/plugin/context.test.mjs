// Crochet `context` (OCED-16, OCED-17, OC-D-21) : bloc de démarrage (racine), racine du plugin, mémoire, notes, index.
import test from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { makeFakeCtx } from "./helpers/fake-ctx.mjs";
import { makeFakeScript } from "./helpers/fake-scripts.mjs";
import { createNotes } from "../../lib/notes.js";
import { createRootResolver } from "../../lib/session-root.js";
import { createSessionIndex } from "../../lib/session-index.js";
import { createSessionStart, SESSION_START_HEADER } from "../../lib/session-start.js";
import { installContext } from "../../lib/context.js";

const ent = (script, o = {}) => ({
  kind: "sessionstart", event: "SessionStart", matcher: "startup", module: "t", script, bin: "bash",
  args: [`{{VF_SCRIPTS}}/${script}`], timeoutMs: null, tolerant: false, ...o,
});

function setup({ memory = { "vf-coder": "L1\nL2\nL3\n" }, options, sessions, failGet } = {}) {
  const lab = mkdtempSync(path.join(tmpdir(), "vf-ctx-"));
  const scriptsDir = path.join(lab, "scripts");
  mkdirSync(scriptsDir);
  const journal = path.join(lab, "journal.txt");
  writeFileSync(journal, "");
  makeFakeScript(scriptsDir, "alpha.sh", { stdout: "ALPHA", sleepSec: 0.3, appendTo: journal });
  makeFakeScript(scriptsDir, "beta.sh", { stdout: "BETA", appendTo: journal });
  for (const [id, text] of Object.entries(memory)) {
    mkdirSync(path.join(lab, ".claude", "agent-memory", id), { recursive: true });
    writeFileSync(path.join(lab, ".claude", "agent-memory", id, "MEMORY.md"), text);
  }
  const pluginRoot = path.join(lab, "opencode-plugin-root");
  const { ctx, fire } = makeFakeCtx({ directory: lab, options, sessions: sessions ?? { C: { parentID: "R" }, R: {} }, failGet });
  const idxDir = path.join(lab, "idx");
  mkdirSync(idxDir);
  const index = createSessionIndex(idxDir);
  const notes = createNotes();
  const sessionStart = createSessionStart({ entries: [ent("alpha.sh"), ent("beta.sh")], scriptsDir, projectDir: lab, pluginRoot });
  const r = installContext(ctx, { roots: createRootResolver(ctx), index, notes, sessionStart, projectDir: lab, pluginRoot });
  const req = async (sessionID, agent = "vf-coder") => {
    const ev = { sessionID, agent, system: [] };
    await fire("session:context", ev);
    return ev.system.map((p) => p.text);
  };
  return { lab, journal, pluginRoot, index, notes, install: r, req, ctx, rawFire: (ev) => fire("session:context", ev) };
}

const startPart = (texts) => texts.find((t) => t.startsWith(SESSION_START_HEADER));
const lines = (p) => readFileSync(p, "utf8").split("\n").filter(Boolean).length;

test("racine : bloc de démarrage (ALPHA avant BETA) puis mémoire ; installé", async () => {
  const s = setup();
  assert.deepEqual(await s.install, { installed: true });
  const t = await s.req("R");
  const start = startPart(t);
  assert.ok(start, "bloc de démarrage absent");
  assert.ok(start.indexOf("ALPHA") >= 0 && start.indexOf("ALPHA") < start.indexOf("BETA"), start);
  const iStart = t.indexOf(start);
  const iMem = t.findIndex((x) => x.includes("L1") && x.includes("L2") && x.includes("L3"));
  assert.ok(iMem > iStart, "la mémoire vient après le bloc de démarrage");
});

test("second contexte de la racine : texte identique, aucun script relancé", async () => {
  const s = setup();
  const a = startPart(await s.req("R"));
  const before = lines(s.journal);
  assert.equal(before, 4);
  const b = startPart(await s.req("R"));
  assert.equal(b, a);
  assert.equal(lines(s.journal), before);
});

test("enfant : pas de bloc de démarrage, mémoire présente, index C → R", async () => {
  const s = setup();
  const t = await s.req("C");
  assert.equal(startPart(t), undefined);
  assert.ok(t.some((x) => x.includes("L1") && x.includes("L3")));
  assert.equal(readFileSync(path.join(s.index.dir, "C"), "utf8"), "R\n");
  assert.equal(lines(s.journal), 0, "aucun script de démarrage pour un enfant");
});

test("OC-D-21 : ligne VF_OPENCODE_ROOT=<chemin absolu> à chaque requête, racine et enfant", async () => {
  const s = setup();
  assert.ok(path.isAbsolute(s.pluginRoot));
  for (const sid of ["R", "R", "C", "C"]) {
    const t = await s.req(sid);
    const part = t.find((x) => x.split("\n").includes(`VF_OPENCODE_ROOT=${s.pluginRoot}`));
    assert.ok(part, `ligne absente pour ${sid}`);
    assert.ok(part.includes("${VF_OPENCODE_ROOT}"), "la phrase de substitution manque");
    assert.ok(part.includes("outil de lecture"));
    assert.equal(t.indexOf(part), 0, "partie stable en tête");
  }
});

test("notes du pont : une partie, servies une fois à la session visée", async () => {
  const s = setup();
  s.notes.addForSession("R", "[vf-bridge] N1");
  s.notes.addForSession("R", "[vf-bridge] N2");
  const t = await s.req("R");
  assert.ok(t.includes("[vf-bridge] N1\n[vf-bridge] N2"));
  assert.ok(!(await s.req("R")).some((x) => x.includes("N1")));
});

test("agent sans mémoire : rien, sans bruit", async () => {
  const s = setup();
  const t = await s.req("C", "vf-inconnu");
  assert.ok(!t.some((x) => x.includes("Mémoire d'agent")));
});

test("ctx.options.memoryAliases surcharge l'alias d'un agent", async () => {
  const s = setup({ memory: { autre: "AUTRE1\n", "vf-coder": "L1\n" }, options: { memoryAliases: { "vf-coder": ["autre"] } } });
  const t = await s.req("C");
  assert.ok(t.some((x) => x.includes("AUTRE1")));
  assert.ok(!t.some((x) => x.includes("L1")));
});

test("le gestionnaire ne lève jamais : racine introuvable → note, ligne de racine et mémoire quand même", async () => {
  const s = setup({ failGet: new Set(["X"]) });
  const t = await s.req("X");
  assert.ok(t.some((x) => x.startsWith("[vf-bridge] contexte : racine de session impossible")));
  assert.ok(t.some((x) => x.includes(`VF_OPENCODE_ROOT=${s.pluginRoot}`)));
  assert.ok(t.some((x) => x.includes("L1")));
});

test("événement sans tableau system : retour sans lever", async () => {
  const s = setup();
  await assert.doesNotReject(() => s.req("R").then(() => s.rawFire({ sessionID: "R", agent: "vf-coder" })));
});

test("installContext sans racine de plugin : refus explicite", async () => {
  const { ctx } = makeFakeCtx();
  await assert.rejects(() => installContext(ctx, { roots: {}, index: {}, notes: createNotes(), sessionStart: {}, projectDir: "/x" }), TypeError);
});
