// Gardes de fin par experimental.idle (OCED-18, P91-D-13) : racine seulement, une seule relance par racine, échecs déclarés.
import test from "node:test";
import assert from "node:assert/strict";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { makeFakeCtx } from "./helpers/fake-ctx.mjs";
import { makeFakeScript } from "./helpers/fake-scripts.mjs";
import { createNotes } from "../../lib/notes.js";
import { createRootResolver } from "../../lib/session-root.js";
import { loadBridgeTable, entriesFor } from "../../lib/bridge-table.js";
import { makePaths } from "../../lib/paths.js";
import { IDLE_UNAVAILABLE_NOTE, RELAUNCH_HEADER, installIdle } from "../../lib/idle.js";
import { pluginRoot as realPluginRoot } from "./helpers/mutate.mjs";

const KEY = "session:experimental.idle";
const PHRASE = "la fin de tour n'est pas bloquée sous OpenCode ; une seule relance";
const stop = (script, o = {}) => ({
  kind: "stop", event: "Stop", matcher: null, module: "t", script, bin: "bash",
  args: [`{{VF_SCRIPTS}}/${script}`], timeoutMs: null, tolerant: false, ...o,
});

async function setup({ scripts = {}, entries, ctxOpts = {}, install = {} } = {}) {
  const lab = mkdtempSync(path.join(tmpdir(), "vf-idle-"));
  const scriptsDir = path.join(lab, "scripts");
  mkdirSync(scriptsDir);
  const made = [];
  for (const [name, o] of Object.entries(scripts)) {
    makeFakeScript(scriptsDir, name, { appendTo: path.join(lab, "spawns.txt"), ...o });
    made.push(stop(name, o.entry ?? {}));
  }
  writeFileSync(path.join(lab, "spawns.txt"), "");
  const f = makeFakeCtx({ directory: lab, sessions: { C: { parentID: "R" }, R: {} }, ...ctxOpts });
  const notes = createNotes();
  const pluginRoot = path.join(lab, "plugin-root");
  const res = await installIdle(f.ctx, {
    entries: entries ?? made, scriptsDir, projectDir: lab, pluginRoot, roots: createRootResolver(f.ctx), notes, ...install,
  });
  const syn = () => f.rec.calls.filter((c) => c.fn === "synthetic");
  const spawns = () => readFileSync(path.join(lab, "spawns.txt"), "utf8").split("\n").filter((x) => x === "S").length;
  return { ...f, lab, scriptsDir, notes, res, syn, spawns, pluginRoot, idle: (ev) => f.fire(KEY, ev) };
}
const VIOL = { "g1.sh": { exit: 2, stderr: "E-FIN" } };

test("racine seulement : l'idle d'un enfant ne lance rien", async () => {
  const s = await setup({ scripts: VIOL });
  assert.deepEqual(s.res, { installed: true });
  await s.idle({ sessionID: "C" });
  assert.equal(s.spawns(), 0);
  assert.equal(s.syn().length, 0);
});

test("background non vide : aucun spawn", async () => {
  const s = await setup({ scripts: VIOL });
  await s.idle({ sessionID: "R", background: [{ kind: "subagent", sessionID: "R", childSessionID: "C", agent: "vf-coder" }] });
  assert.equal(s.spawns(), 0);
  assert.equal(s.syn().length, 0);
  await s.idle({ sessionID: "R", background: [] });
  assert.equal(s.syn().length, 1, "background vide : la garde joue");
});

test("violation : une relance avec le message de la garde et la phrase de dégradation", async () => {
  const s = await setup({ scripts: VIOL });
  await s.idle({ sessionID: "R" });
  assert.equal(s.syn().length, 1);
  const a = s.syn()[0].args;
  assert.equal(a.sessionID, "R");
  assert.equal(a.description, "vf-garde-fin");
  assert.ok(a.text.includes(PHRASE));
  assert.ok(a.text.includes("E-FIN"));
  assert.ok(RELAUNCH_HEADER.includes(PHRASE));
  assert.deepEqual(s.notes.take("R"), []);

  const s2 = await setup({ scripts: { "g1.sh": { exit: 2, stdout: "O-FIN" } } });
  await s2.idle({ sessionID: "R" });
  assert.ok(s2.syn()[0].args.text.includes("O-FIN"));

  const s3 = await setup({ scripts: { "g1.sh": { exit: 2 } } });
  await s3.idle({ sessionID: "R" });
  assert.ok(s3.syn()[0].args.text.includes("violation sans message"));
});

test("deux gardes en violation : un seul message qui les porte toutes les deux", async () => {
  const s = await setup({ scripts: { "g1.sh": { exit: 2, stderr: "E-UN" }, "g2.sh": { exit: 2, stderr: "E-DEUX" } } });
  await s.idle({ sessionID: "R" });
  assert.equal(s.syn().length, 1);
  const t = s.syn()[0].args.text;
  assert.ok(t.indexOf("E-UN") > 0 && t.indexOf("E-UN") < t.indexOf("E-DEUX"));
});

test("jamais deux (séquentiel) : trois idle, une relance, aucun spawn après la première", async () => {
  const s = await setup({ scripts: VIOL });
  await s.idle({ sessionID: "R" });
  const n = s.spawns();
  await s.idle({ sessionID: "R" });
  await s.idle({ sessionID: "R" });
  assert.equal(s.syn().length, 1);
  assert.equal(s.spawns(), n);
});

test("jamais deux (simultané) : deux idle en parallèle, une relance", async () => {
  const s = await setup({ scripts: { "g1.sh": { exit: 2, stderr: "E-FIN", sleepSec: 0.3 } } });
  await Promise.all([s.idle({ sessionID: "R" }), s.idle({ sessionID: "R" })]);
  assert.equal(s.syn().length, 1);
});

test("jamais deux (réentrance) : un idle déclenché par la relance elle-même ne relance pas", async () => {
  const s = await setup({ scripts: VIOL });
  let calls = 0;
  s.ctx.session.synthetic = async () => {
    calls++;
    await s.idle({ sessionID: "R" });
  };
  await s.idle({ sessionID: "R" });
  assert.equal(calls, 1);
});

test("payload stdin et environnement (P91-D-06, P91-D-17)", async () => {
  const lab0 = mkdtempSync(path.join(tmpdir(), "vf-idle-cap-"));
  const sin = path.join(lab0, "stdin.json");
  const env = path.join(lab0, "env.txt");
  const s = await setup({ scripts: { "g1.sh": { captureStdinTo: sin, captureEnvTo: env } } });
  await s.idle({ sessionID: "R" });
  assert.deepEqual(JSON.parse(readFileSync(sin, "utf8")), { session_id: "R", hook_event_name: "Stop", cwd: s.lab, stop_hook_active: false });
  const e = Object.fromEntries(readFileSync(env, "utf8").split("\n").filter((x) => x.includes("=")).map((x) => [x.slice(0, x.indexOf("=")), x.slice(x.indexOf("=") + 1)]));
  assert.equal(e.CLAUDE_CODE_SESSION_ID, "R");
  assert.equal(e.VF_SESSION_ID, "R");
  assert.equal(e.VF_OPENCODE_ROOT, s.pluginRoot);
  assert.equal(e.VF_PLUGIN_ROOT, s.pluginRoot);
  assert.equal(e.VF_RUNTIME, "opencode");
});

test("erreurs : code 1, délai, script absent → pas de relance, note déclarée", async () => {
  const withMissing = [stop("g1.sh"), stop("g2.sh", { timeoutMs: 300 }), stop("absent.sh")];
  const s2 = await setup({ scripts: { "g1.sh": { exit: 1, stderr: "BOUM" }, "g2.sh": { sleepSec: 30 } }, entries: withMissing });
  await s2.idle({ sessionID: "R" });
  assert.equal(s2.syn().length, 0);
  const n = s2.notes.take("R").join("\n");
  assert.match(n, /\[vf-bridge\] garde de fin g1\.sh en échec : code de sortie 1 — BOUM/);
  assert.match(n, /\[vf-bridge\] garde de fin g2\.sh en échec : délai de 300 ms dépassé/);
  assert.match(n, /\[vf-bridge\] garde de fin absent\.sh en échec : script introuvable/);
});

test("interpréteur absent : note, pas de relance", async () => {
  const s = await setup({ scripts: { "g1.sh": {} }, install: { bash: path.join(tmpdir(), "pas-de-bash-vf") } });
  await s.idle({ sessionID: "R" });
  assert.equal(s.syn().length, 0);
  assert.match(s.notes.take("R").join("\n"), /garde de fin g1\.sh en échec : interpréteur introuvable/);
});

test("une garde en violation et l'autre en erreur : une relance et la note d'erreur", async () => {
  const s = await setup({ scripts: { "g1.sh": { exit: 2, stderr: "E-FIN" }, "g2.sh": { exit: 1, stderr: "KO" } } });
  await s.idle({ sessionID: "R" });
  assert.equal(s.syn().length, 1);
  assert.match(s.notes.take("R").join("\n"), /garde de fin g2\.sh en échec : code de sortie 1/);
});

test("exit 0 : stdout non JSON → « sortie illisible », pas de relance ; systemMessage relayé ; silence → rien", async () => {
  const s = await setup({ scripts: { "g1.sh": { stdout: "du texte" } } });
  await s.idle({ sessionID: "R" });
  assert.equal(s.syn().length, 0);
  assert.match(s.notes.take("R").join("\n"), /garde de fin g1\.sh en échec : sortie illisible/);

  const s2 = await setup({ scripts: { "g1.sh": { stdout: '{"systemMessage":"SM-FIN"}' } } });
  await s2.idle({ sessionID: "R" });
  assert.equal(s2.syn().length, 0);
  assert.match(s2.notes.take("R").join("\n"), /garde de fin g1\.sh : SM-FIN/);

  const s3 = await setup({ scripts: { "g1.sh": {}, "g2.sh": {} } });
  await s3.idle({ sessionID: "R" });
  assert.equal(s3.syn().length, 0);
  assert.deepEqual(s3.notes.take("R"), []);
  assert.equal(s3.spawns(), 2);
  await s3.idle({ sessionID: "R" });
  assert.equal(s3.spawns(), 4, "sans violation, la garde rejoue à l'idle suivant");
});

test("synthetic qui lève : note déclarée, jamais de nouvel essai", async () => {
  const s = await setup({ scripts: VIOL });
  let calls = 0;
  s.ctx.session.synthetic = async () => { calls++; throw new Error("refusé"); };
  await s.idle({ sessionID: "R" });
  assert.match(s.notes.take("R").join("\n"), /\[vf-bridge\] relance de fin de tour impossible : refusé/);
  await s.idle({ sessionID: "R" });
  assert.equal(calls, 1);
});

test("hook indisponible : experimental.idle refusé, puis session.hook absent → note déclarée, sans lever", async () => {
  for (const opts of [{ noIdleHook: true }, { noSessionHook: true }]) {
    const s = await setup({ scripts: VIOL, ctxOpts: opts });
    assert.deepEqual(s.res, { installed: false });
    assert.ok(s.notes.take("nimporte-quelle-session").includes(IDLE_UNAVAILABLE_NOTE));
  }
  assert.ok(IDLE_UNAVAILABLE_NOTE.includes("experimental.idle"));
});

test("racine introuvable : note pour la session, aucune garde jouée", async () => {
  const s = await setup({ scripts: VIOL, ctxOpts: { failGet: new Set(["X"]) } });
  await assert.doesNotReject(() => s.idle({ sessionID: "X" }));
  assert.equal(s.spawns(), 0);
  assert.match(s.notes.take("X").join("\n"), /garde de fin non jouée/);
});

test("fumée sur les gardes réelles : lab hors git, aucune relance, aucune note d'échec", async () => {
  const root = realPluginRoot();
  const paths = makePaths(root);
  const table = loadBridgeTable(paths.bridgeTable);
  const entries = entriesFor(table, "stop");
  assert.deepEqual(entries.map((e) => e.script).sort(), ["guard-fin-de-geste.sh", "guard-planning-updated.sh"]);
  for (const e of entries) assert.ok(existsSync(path.join(paths.scriptsDir, e.script)), e.script);
  const s = await setup({ entries, install: { scriptsDir: paths.scriptsDir, pluginRoot: root } });
  assert.equal(s.res.installed, true);
  await s.idle({ sessionID: "R" });
  assert.equal(s.syn().length, 0);
  assert.deepEqual(s.notes.take("R"), []);
});

test("background : seules les tâches de fond de la RACINE retiennent les gardes ; un descendant en arrière-plan ne les empêche plus", async () => {
  const s = await setup({ scripts: VIOL });
  await s.idle({ sessionID: "R", background: [{ kind: "subagent", sessionID: "R", childSessionID: "C", agent: "vf-coder" }] });
  assert.equal(s.spawns(), 0, "tâche de fond de la racine : les gardes attendent");
  assert.equal(s.syn().length, 0);
  const s2 = await setup({ scripts: VIOL });
  await s2.idle({ sessionID: "R", background: [{ kind: "subagent", sessionID: "C", childSessionID: "D", agent: "vf-coder" }, { kind: "shell", sessionID: "C", shellID: "x", command: "sleep 9" }] });
  assert.equal(s2.syn().length, 1, "seul un descendant tourne en fond : la garde de fin joue");
  const s3 = await setup({ scripts: VIOL });
  await s3.idle({ sessionID: "R", background: [{ kind: "subagent", sessionID: "C" }, { kind: "codemode", sessionID: "R" }] });
  assert.equal(s3.syn().length, 0, "une seule entrée de la racine suffit à retenir");
});

test("texte de violation plafonné : par garde, puis pour toute la relance", async () => {
  const { MAX_VIOLATION_CHARS, MAX_RELAUNCH_CHARS } = await import("../../lib/idle.js");
  const s = await setup({ scripts: { "g1.sh": { exit: 2, stderr: "V".repeat(10000) } } });
  await s.idle({ sessionID: "R" });
  const text = s.syn()[0].args.text;
  assert.ok(text.includes("V".repeat(500)) && !text.includes("V".repeat(MAX_VIOLATION_CHARS + 50)), "garde coupée");
  assert.ok(text.includes("coupé à"));
  const many = Object.fromEntries(Array.from({ length: 8 }, (_, i) => [`g${i}.sh`, { exit: 2, stderr: `${i}`.repeat(900) }]));
  const s2 = await setup({ scripts: many });
  await s2.idle({ sessionID: "R" });
  assert.ok(s2.syn()[0].args.text.length <= MAX_RELAUNCH_CHARS + 40, String(s2.syn()[0].args.text.length));
});

test("hook experimental.idle dont l'enregistrement est REJETÉ : attendu, note déclarée, jamais de rejet non géré", async () => {
  const s = await setup({ scripts: VIOL, ctxOpts: { hookResult: (k) => (k === KEY ? Promise.reject(new Error("refus d'enregistrement")) : undefined) } });
  assert.deepEqual(s.res, { installed: false });
  assert.ok(s.notes.take("x").includes(IDLE_UNAVAILABLE_NOTE));
});
