// Exécuteur SessionStart (OCED-16, P91-D-11, P91-D-17) : concurrence, ordre, payload, lecture des sorties, échecs, plafond.
import test from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { makeFakeScript } from "./helpers/fake-scripts.mjs";
import { createSessionStart, SESSION_START_HEADER } from "../../lib/session-start.js";

const ent = (script, o = {}) => ({
  kind: "sessionstart", event: "SessionStart", matcher: "startup", module: "t", script, bin: "bash",
  args: [`{{VF_SCRIPTS}}/${script}`], timeoutMs: null, tolerant: false, ...o,
});

function lab() {
  const dir = mkdtempSync(path.join(tmpdir(), "vf-ss-"));
  const scriptsDir = path.join(dir, "scripts");
  mkdirSync(scriptsDir);
  return { dir, scriptsDir, pluginRoot: path.join(dir, "plugin") };
}
const mk = (l, entries, o = {}) =>
  createSessionStart({ entries, scriptsDir: l.scriptsDir, projectDir: l.dir, pluginRoot: l.pluginRoot, ...o });

test("concurrence : au plus 6 scripts simultanés, au moins 2", async () => {
  const l = lab();
  const journal = path.join(l.dir, "j.txt");
  writeFileSync(journal, "");
  const es = [];
  for (let i = 0; i < 12; i++) {
    makeFakeScript(l.scriptsDir, `s${i}.sh`, { appendTo: journal, sleepSec: 0.3, stdout: `o${i}` });
    es.push(ent(`s${i}.sh`));
  }
  const block = await mk(l, es).blockFor("R");
  assert.ok(block.includes("o11"));
  let cur = 0, max = 0;
  for (const m of readFileSync(journal, "utf8").split("\n").filter(Boolean)) {
    cur += m === "S" ? 1 : -1;
    max = Math.max(max, cur);
  }
  assert.ok(max <= 6, `concurrence ${max} > 6`);
  assert.ok(max >= 2, `concurrence ${max} < 2`);
});

test("ordre de la table, même quand la première entrée finit la dernière", async () => {
  const l = lab();
  makeFakeScript(l.scriptsDir, "a.sh", { stdout: "PREMIER", sleepSec: 0.4 });
  makeFakeScript(l.scriptsDir, "b.sh", { stdout: "SECOND" });
  const block = await mk(l, [ent("a.sh"), ent("b.sh")]).blockFor("R");
  assert.ok(block.startsWith(SESSION_START_HEADER));
  assert.ok(block.indexOf("PREMIER") > 0 && block.indexOf("PREMIER") < block.indexOf("SECOND"));
});

test("payload stdin et environnement des scripts (P91-D-06, P91-D-17)", async () => {
  const l = lab();
  const sin = path.join(l.dir, "stdin.json");
  const env = path.join(l.dir, "env.txt");
  makeFakeScript(l.scriptsDir, "a.sh", { captureStdinTo: sin, captureEnvTo: env, stdout: "x" });
  await mk(l, [ent("a.sh")]).blockFor("ROOT1");
  assert.deepEqual(JSON.parse(readFileSync(sin, "utf8")), { session_id: "ROOT1", hook_event_name: "SessionStart", source: "startup", cwd: l.dir });
  const e = Object.fromEntries(readFileSync(env, "utf8").split("\n").filter((x) => x.includes("=")).map((x) => [x.slice(0, x.indexOf("=")), x.slice(x.indexOf("=") + 1)]));
  assert.equal(e.CLAUDE_CODE_SESSION_ID, "ROOT1");
  assert.equal(e.VF_SESSION_ID, "ROOT1");
  assert.equal(e.VF_OPENCODE_ROOT, l.pluginRoot);
  assert.equal(e.VF_PLUGIN_ROOT, l.pluginRoot);
  assert.equal(e.VF_RUNTIME, "opencode");
});

test("lecture des sorties : additionalContext, systemMessage, texte brut, illisible, vide", async () => {
  const l = lab();
  makeFakeScript(l.scriptsDir, "ac.sh", { stdout: '{"hookSpecificOutput":{"additionalContext":"AC"}}' });
  makeFakeScript(l.scriptsDir, "sm.sh", { stdout: '{"systemMessage":"SM"}' });
  makeFakeScript(l.scriptsDir, "raw.sh", { stdout: "texte brut\n" });
  makeFakeScript(l.scriptsDir, "bad.sh", { stdout: '{"foo":1}' });
  makeFakeScript(l.scriptsDir, "nul.sh", { stdout: "  \n" });
  const block = await mk(l, ["ac", "sm", "raw", "bad", "nul"].map((n) => ent(`${n}.sh`))).blockFor("R");
  assert.equal(block, `${SESSION_START_HEADER}\n\nAC\n\nSM\n\ntexte brut\n\n[vf-hook bad.sh] échec : sortie illisible`);
});

test("aucune sortie ni échec : null", async () => {
  const l = lab();
  makeFakeScript(l.scriptsDir, "nul.sh", { stdout: "" });
  assert.equal(await mk(l, [ent("nul.sh")]).blockFor("R"), null);
  assert.equal(await mk(l, []).blockFor("R"), null);
});

test("échecs déclarés, sans arrêt : délai, script absent, interpréteur absent, code 1", async () => {
  const l = lab();
  makeFakeScript(l.scriptsDir, "lent.sh", { sleepSec: 30, stdout: "JAMAIS" });
  makeFakeScript(l.scriptsDir, "ko.sh", { exit: 1, stderr: "BOUM", stdout: "PERDU" });
  makeFakeScript(l.scriptsDir, "ok.sh", { stdout: "BIEN" });
  makeFakeScript(l.scriptsDir, "noint.sh", { stdout: "x" });
  const t0 = Date.now();
  const es = [ent("lent.sh", { timeoutMs: 300 }), ent("absent.sh"), ent("ko.sh"), ent("ok.sh")];
  const block = await mk(l, es).blockFor("R");
  assert.ok(Date.now() - t0 < 10000, "le délai n'a pas coupé le script");
  assert.match(block, /\[vf-hook lent\.sh\] échec : délai de 300 ms dépassé/);
  assert.match(block, /\[vf-hook absent\.sh\] échec : script introuvable/);
  assert.match(block, /\[vf-hook ko\.sh\] échec : code de sortie 1 — BOUM/);
  assert.ok(!block.includes("PERDU") && !block.includes("JAMAIS"));
  assert.ok(block.includes("BIEN"));
  const b2 = await mk(l, [ent("noint.sh"), ent("ok.sh")], { bash: path.join(l.dir, "pas-de-bash") }).blockFor("R2");
  assert.match(b2, /\[vf-hook noint\.sh\] échec : interpréteur introuvable \(/);
});

test("entrée tolerant : code 1 absorbé, stdout conservé, aucune ligne d'échec", async () => {
  const l = lab();
  makeFakeScript(l.scriptsDir, "tol.sh", { exit: 1, stdout: "TOL", stderr: "bruit" });
  const block = await mk(l, [ent("tol.sh", { tolerant: true })]).blockFor("R");
  assert.equal(block, `${SESSION_START_HEADER}\n\nTOL`);
});

test("délai par défaut 10 000 ms, celui de l'entrée l'emporte", async () => {
  const l = lab();
  makeFakeScript(l.scriptsDir, "lent.sh", { sleepSec: 30 });
  const block = await mk(l, [ent("lent.sh")], { defaultTimeoutMs: 250 }).blockFor("R");
  assert.match(block, /délai de 250 ms dépassé/);
});

test("plafond : bloc final ≤ 20 000 caractères, ligne de troncature au N exact", async () => {
  const l = lab();
  makeFakeScript(l.scriptsDir, "gros.sh", { stdout: "x".repeat(30000) });
  const block = await mk(l, [ent("gros.sh")]).blockFor("R");
  assert.ok(block.length <= 20000, `longueur ${block.length}`);
  const total = `${SESSION_START_HEADER}\n\n${"x".repeat(30000)}`.length;
  const m = block.match(/\n\[… bloc tronqué à 20 000 caractères — (\d+) caractères non injectés\]$/);
  assert.ok(m, block.slice(-120));
  const kept = block.length - m[0].length;
  assert.equal(Number(m[1]), total - kept);
  assert.ok(block.length > 19900, "ne tronque pas plus que nécessaire");
});

test("sous le plafond : bloc intact, sans ligne de troncature", async () => {
  const l = lab();
  makeFakeScript(l.scriptsDir, "moy.sh", { stdout: "y".repeat(19000) });
  const block = await mk(l, [ent("moy.sh")]).blockFor("R");
  assert.ok(!block.includes("tronqué"));
});

test("cache par racine : même promesse ; racines distinctes indépendantes", async () => {
  const l = lab();
  const journal = path.join(l.dir, "j.txt");
  writeFileSync(journal, "");
  makeFakeScript(l.scriptsDir, "a.sh", { appendTo: journal, stdout: "A" });
  const ss = mk(l, [ent("a.sh")]);
  const p1 = ss.blockFor("R");
  assert.equal(ss.blockFor("R"), p1);
  await p1;
  await ss.blockFor("R");
  assert.equal(readFileSync(journal, "utf8").split("\n").filter(Boolean).length, 2);
  await ss.blockFor("R2");
  assert.equal(readFileSync(journal, "utf8").split("\n").filter(Boolean).length, 4);
});
