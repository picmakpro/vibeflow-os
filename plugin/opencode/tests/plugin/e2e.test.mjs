// Traversée complète à faux ctx sur la vraie table et les vraies gardes de dist/scripts (OCED-11..18).
import test, { mock } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, utimesSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { MEMOIRE, boot, makeLab } from "./helpers/e2e-env.mjs";
import { makeFakeCtx } from "./helpers/fake-ctx.mjs";
import { setup } from "../../lib/plugin.js";
import { makeFixtureDist } from "./helpers/fixture-dist.mjs";
import { acquireLock, hasPython } from "./helpers/pretool-env.mjs";
import { childTestEnv, pluginRoot } from "./helpers/mutate.mjs";
import { makePaths } from "../../lib/paths.js";
import { resolveIndexDir } from "../../lib/session-index.js";

const resolveGitCommon = (lab) => realpathSync(path.resolve(lab, spawnSync("git", ["-C", lab, "rev-parse", "--git-common-dir"], { encoding: "utf8" }).stdout.trim()));
const skip = hasPython() ? false : "python3 absent : gardes réelles non jouées";
const real = makePaths(pluginRoot());
const countMd = (d) => readdirSync(d).filter((f) => f.endsWith(".md")).length;
const countSkills = () => readdirSync(real.skillsDir).filter((s) => existsSync(path.join(real.skillsDir, s, "SKILL.md"))).length;
const quiet = () => mock.method(console, "error", () => {});
const fireExec = (b, tool, input, sessionID) =>
  b.fire("tool:execute.before", { tool, codemode: false, sessionID, agent: "vf-coder", messageID: "m", id: "t", input });

test("enregistrement et ordre : gardes posées avant le premier transform, comptes = fichiers du vrai dist/", { skip }, async () => {
  const spy = quiet();
  try {
    const b = await boot();
    assert.equal(b.rec.agentUpdates.length >= countMd(real.agentsDir), true);
    assert.equal(new Set(b.rec.agentUpdates).size, countMd(real.agentsDir));
    assert.equal(b.rec.skills.size, countSkills());
    assert.equal(b.rec.commands.size, countMd(real.commandsDir));
    for (const k of ["tool:execute.before", "shell:create.before", "session:context", "session:experimental.idle"]) assert.ok(b.rec.hooks[k], k);
    const first = b.rec.order.findIndex((k) => k.startsWith("transform:"));
    assert.ok(b.rec.order.indexOf("tool:execute.before") < first);
    assert.ok(b.rec.order.indexOf("shell:create.before") < first);
  } finally { spy.mock.restore(); }
});

test("contexte : bloc de démarrage pour la racine seulement, mémoire pour les deux, index CA → RA", { skip }, async () => {
  const spy = quiet();
  try {
    const b = await boot();
    const ra = b.ctxEvent("RA");
    await b.fire("session:context", ra);
    assert.ok(b.text(ra).startsWith("VF_OPENCODE_ROOT=") || b.text(ra).includes("# VibeFlow — contexte de démarrage"));
    assert.ok(b.text(ra).includes("# VibeFlow — contexte de démarrage"));
    assert.ok(b.text(ra).includes("DEMARRAGE-"));
    assert.ok(b.text(ra).includes(MEMOIRE));
    const ca = b.ctxEvent("CA");
    await b.fire("session:context", ca);
    assert.ok(!b.text(ca).includes("# VibeFlow — contexte de démarrage"));
    assert.ok(!b.text(ca).includes("DEMARRAGE-"));
    assert.ok(b.text(ca).includes(MEMOIRE));
    assert.equal(readFileSync(path.join(resolveIndexDir(b.lab), "CA"), "utf8"), "RA\n");
  } finally { spy.mock.restore(); }
});

test("verrou d'une autre racine : l'enfant de RA est refusé, celui de RB (détenteur) passe", { skip }, async () => {
  const spy = quiet();
  try {
    const lab = makeLab();
    acquireLock(lab, "RB");
    const b = await boot({ lab });
    const input = { command: "git add F && git commit -m x" };
    await assert.rejects(fireExec(b, "shell", input, "CA"), (e) => e.message.startsWith("VF-GARDE [guard-driver-lock.sh] "));
    await fireExec(b, "shell", input, "CB");
  } finally { spy.mock.restore(); }
});

test("shell : variables du plugin, puis driver-lock.sh lit la racine par l'index", { skip }, async () => {
  const spy = quiet();
  try {
    const b = await boot();
    await b.fire("session:context", b.ctxEvent("CA"));
    const ev = { command: "x", cwd: b.lab, timeout: 0, shell: "bash", env: {} };
    await b.fire("shell:create.before", ev);
    assert.equal(ev.env.VF_SESSIONS_DIR, resolveIndexDir(b.lab));
    assert.equal(ev.env.VF_OPENCODE_ROOT, b.paths.root);
    assert.equal(ev.env.VF_PLUGIN_ROOT, b.paths.root);
    assert.equal(ev.env.VF_RUNTIME, "opencode");
    assert.equal("VF_SESSION_ID" in ev.env, false);
    const lockDir = mkdtempSync(path.join(tmpdir(), "vf-lk-"));
    const env = childTestEnv({ ...ev.env, OPENCODE_SESSION_ID: "CA", VF_DRIVER_LOCK: path.join(lockDir, "DRIVER.lock") });
    delete env.VF_SESSION_ID;
    delete env.CLAUDE_CODE_SESSION_ID;
    const run = (a) => spawnSync("bash", [path.join(b.paths.scriptsDir, "driver-lock.sh"), ...a], { env, encoding: "utf8", timeout: 30000 });
    assert.equal(run(["status"]).error, undefined);
    const r = run(["acquire", "--owner=M", "--step=s"]);
    assert.equal(r.status, 0, r.stdout + r.stderr);
    assert.deepEqual(JSON.parse(r.stdout.trim().split("\n").pop()).session_ids, ["RA"]);
  } finally { spy.mock.restore(); }
});

test("fin de tour : une relance et une seule", { skip }, async () => {
  const spy = quiet();
  try {
    const b = await boot();
    await b.fire("session:experimental.idle", { sessionID: "RA", background: [] });
    const sy = b.rec.calls.filter((c) => c.fn === "synthetic");
    assert.equal(sy.length, 1);
    assert.ok(sy[0].args.text.includes("PLANNING-NON-MIS-A-JOUR"));
    await b.fire("session:experimental.idle", { sessionID: "RA", background: [] });
    assert.equal(b.rec.calls.filter((c) => c.fn === "synthetic").length, 1);
  } finally { spy.mock.restore(); }
});

test("version 2.3.9 : aucun crochet de pont ni transform à travers la composition complète", async () => {
  const spy = quiet();
  try {
    const b = await boot({ version: "2.3.9" });
    assert.equal(b.rec.transforms.length, 0);
    for (const k of ["tool:execute.before", "shell:create.before", "session:experimental.idle"]) assert.equal(b.rec.hooks[k], undefined, k);
  } finally { spy.mock.restore(); }
});

test("table illisible : tout outil refusé, le contexte reste servi et le dit", { skip }, async () => {
  const spy = quiet();
  try {
    const b = await boot({ paths: { ...real, scriptsDir: real.scriptsDir, bridgeTable: path.join(tmpdir(), "vf-absente", "hooks-bridge.json") } });
    await assert.rejects(fireExec(b, "glob", { pattern: "**" }, "CA"), (e) => e.message.startsWith("VF-GARDE [vf-bridge] "));
    const ev = b.ctxEvent("RA");
    await b.fire("session:context", ev);
    assert.ok(b.text(ev).includes("table de pont illisible"));
  } finally { spy.mock.restore(); }
});

test("artefact cassé : les gardes sont posées et la note est servie au contexte", { skip }, async () => {
  const spy = quiet();
  try {
    const fx = makeFixtureDist();
    const b = await boot({ paths: { ...fx.paths, scriptsDir: real.scriptsDir, bridgeTable: real.bridgeTable } });
    assert.ok(b.rec.hooks["tool:execute.before"]);
    const ev = b.ctxEvent("RA");
    await b.fire("session:context", ev);
    assert.match(b.text(ev), /\[vf-bridge\] artefact .*casse\.md non enregistré/);
  } finally { spy.mock.restore(); }
});

test("élagage au chargement : l'entrée de 8 jours a disparu, celle d'un jour reste", { skip }, async () => {
  const spy = quiet();
  try {
    const lab = makeLab();
    const dir = resolveIndexDir(lab);
    const day = 24 * 3600;
    const mk = (n, d) => { writeFileSync(path.join(dir, n), "R\n"); const t = Date.now() / 1000 - d * day; utimesSync(path.join(dir, n), t, t); };
    mk("VIEUX", 8);
    mk("RECENT", 1);
    await boot({ lab });
    assert.equal(existsSync(path.join(dir, "VIEUX")), false);
    assert.equal(existsSync(path.join(dir, "RECENT")), true);
  } finally { spy.mock.restore(); }
});

test("enregistrement qui lève : setup ne lève pas, les gardes restent posées, la panne est dite", { skip }, async () => {
  const spy = quiet();
  try {
    const b = await boot({ beforeSetup: (ctx) => { ctx.agent.transform = () => { throw new Error("transform indisponible"); }; } });
    assert.ok(b.rec.hooks["tool:execute.before"]);
    const ev = b.ctxEvent("RA");
    await b.fire("session:context", ev);
    assert.match(b.text(ev), /enregistrement des artefacts impossible : transform indisponible/);
  } finally { spy.mock.restore(); }
});

test("gardes impossibles à poser (ctx.tool.hook absent) : le plugin ne se charge pas, aucun artefact enregistré", async () => {
  const spy = quiet();
  try {
    const fake = makeFakeCtx({ version: "2.4.4", directory: makeLab() });
    fake.ctx.tool = {};
    await assert.rejects(setup(fake.ctx, {}), /VF-GARDE \[vf-bridge\] gardes PreToolUse non posées/);
    assert.equal(fake.rec.transforms.length, 0);
  } finally { spy.mock.restore(); }
});

test("table valide mais sans entrée pretool : traitée comme illisible, tout outil refusé", { skip }, async () => {
  const spy = quiet();
  try {
    const t = JSON.parse(readFileSync(real.bridgeTable, "utf8"));
    t.entries = t.entries.filter((e) => e.kind !== "pretool");
    const f = path.join(mkdtempSync(path.join(tmpdir(), "vf-tb-")), "hooks-bridge.json");
    writeFileSync(f, JSON.stringify(t));
    const b = await boot({ paths: { ...real, bridgeTable: f } });
    await assert.rejects(fireExec(b, "glob", { pattern: "**" }, "CA"), (e) => e.message.startsWith("VF-GARDE [vf-bridge] "));
  } finally { spy.mock.restore(); }
});

test("index de sessions indisponible (dossier ouvert à tous) : le pont REFUSE chaque geste et le dit (mutant N8)", { skip }, async () => {
  const spy = quiet();
  try {
    const lab = makeLab();
    const dir = path.join(lab, ".opencode", "vf-sessions");
    mkdirSync(dir, { recursive: true });
    chmodSync(dir, 0o777);
    // lab git : l'index vit sous le dossier git commun ; on y pose le dossier ouvert
    const common = resolveGitCommon(lab);
    const gdir = path.join(common, "vf-opencode", "sessions");
    mkdirSync(gdir, { recursive: true });
    chmodSync(gdir, 0o777);
    const b = await boot({ lab });
    assert.ok(b.rec.hooks["tool:execute.before"], "les gardes sont posées malgré l'index indisponible");
    for (const [tool, input] of [["glob", { pattern: "**" }], ["write", { path: "a.txt", content: "x" }], ["shell", { command: "ls" }]]) {
      await assert.rejects(fireExec(b, tool, input, "CA"), (e) => e.name === "GuardRefusal" && e.kind === "internal" && e.message.includes("index de sessions"), tool);
    }
    assert.equal(existsSync(path.join(lab, "a.txt")), false);
  } finally { spy.mock.restore(); }
});
