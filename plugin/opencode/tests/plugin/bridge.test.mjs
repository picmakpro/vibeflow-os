import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { cpSync, mkdtempSync, mkdirSync, readFileSync, readdirSync, existsSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { loadBridgeTable, entriesFor, BridgeTableError } from "../../lib/bridge-table.js";
import { splitCommand } from "../../bridge/build-hooks-bridge.mjs";
import { repoRoot, pluginRoot, childTestEnv } from "./helpers/mutate.mjs";

const repo = repoRoot();
const gen = path.join(pluginRoot(), "bridge", "build-hooks-bridge.mjs");
const tableFile = path.join(pluginRoot(), "bridge", "hooks-bridge.json");
const run = (args) => spawnSync(process.execPath, [gen, "--repo", repo, ...args], { encoding: "utf8", env: childTestEnv() });
const scripts = (t, kind, tool) => entriesFor(t, kind, tool).map((e) => e.script);

test("--check sur l'état committé : code 0", () => {
  const r = run(["--check"]);
  assert.equal(r.status, 0, r.stdout + r.stderr);
});

test("comptes et modules de la table", () => {
  const t = loadBridgeTable(tableFile);
  assert.deepEqual(t.counts, { pretool: 5, sessionstart: 22, stop: 2, unbridged: 3 });
  const real = {};
  for (const e of t.entries) real[e.kind] = (real[e.kind] || 0) + 1;
  assert.deepEqual(real, t.counts);
  const mods = spawnSync("bash", [path.join(repo, "plugin/_internal/resolve-preset.sh"), "dev-audite"], { encoding: "utf8" }).stdout.split("\n").filter(Boolean);
  assert.deepEqual(t.modules, mods);
});

test("routage PreToolUse par le matcher, dans l'ordre de la table", () => {
  const t = loadBridgeTable(tableFile);
  assert.deepEqual(scripts(t, "pretool", "Bash"), ["guard-driver-lock.sh", "guard-bash-registres.sh"]);
  assert.deepEqual(scripts(t, "pretool", "Write"), ["guard-agent-write.sh", "guard-driver-lock.sh", "guard-file-size.sh"]);
  assert.deepEqual(scripts(t, "pretool", "Edit"), ["guard-driver-lock.sh", "guard-file-size.sh"]);
  assert.deepEqual(scripts(t, "pretool", "Read"), ["guard-read-registres.sh"]);
  for (const x of ["Glob", "Wri", ""]) assert.deepEqual(scripts(t, "pretool", x), [], x);
});

test("stop, non pontés, entrées remarquables", () => {
  const t = loadBridgeTable(tableFile);
  assert.deepEqual(scripts(t, "stop"), ["guard-fin-de-geste.sh", "guard-planning-updated.sh"]);
  const un = entriesFor(t, "unbridged");
  assert.deepEqual(un.map((e) => e.script).sort(), ["archive.sh", "planning-task-context.sh", "post-edit-reindex.sh"]);
  for (const e of un) assert.ok(e.reason && e.reason.length > 10);
  const by = (s) => t.entries.find((e) => e.script === s);
  assert.equal(by("check-role-consistency.sh").timeoutMs, 5000);
  assert.ok(by("check-agents.sh").args.includes("--agents-dir={{VF_SCRIPTS}}/../agents"));
  assert.equal(by("check-agents.sh").tolerant, true);
  assert.equal(by("guard-driver-lock.sh").bin, "{{VF_BASH}}");
  assert.equal(by("guard-driver-lock.sh").tolerant, false);
  assert.ok(!JSON.stringify(t).includes("/Users/") && !JSON.stringify(t).includes("/home/"));
});

test("dérive : un octet changé dans la table est détecté", () => {
  const d = mkdtempSync(path.join(tmpdir(), "vf-br-"));
  const copy = path.join(d, "hooks-bridge.json");
  writeFileSync(copy, readFileSync(tableFile, "utf8").replace("dev-audite", "dev-audit_"));
  const r = run(["--check", "--table", copy]);
  assert.equal(r.status, 1);
  assert.ok(r.stdout.includes(copy));
});

test("dérive : un hooks.json modifié sans régénération est détecté", () => {
  const d = mkdtempSync(path.join(tmpdir(), "vf-br-"));
  const t = loadBridgeTable(tableFile);
  for (const m of t.modules) {
    const src = path.join(repo, "plugin", m, "hooks", "hooks.json");
    if (!existsSync(src)) continue;
    mkdirSync(path.join(d, m, "hooks"), { recursive: true });
    cpSync(src, path.join(d, m, "hooks", "hooks.json"));
  }
  const f = path.join(d, "conductor", "hooks", "hooks.json");
  const j = JSON.parse(readFileSync(f, "utf8"));
  j.hooks.PreToolUse.push({ matcher: "Glob", hooks: [{ type: "command", command: "bash {{VF_SCRIPTS}}/guard-extra.sh" }] });
  writeFileSync(f, JSON.stringify(j));
  const ok = run(["--check", "--hooks-root", d, "--table", tableFile]);
  assert.equal(ok.status, 1, ok.stdout + ok.stderr);
});

test("splitCommand refuse les formes non découpables par erreur nommée", () => {
  for (const c of ["bash {{VF_SCRIPTS}}/a.sh | tee x", "bash a.sh; rm x", 'bash "{{VF_SCRIPTS}}/a b.sh"', "bash a.sh && b", "bash a.sh || echo x", "bash a.sh > out", "bash $(x).sh"]) {
    assert.throws(() => splitCommand({ command: c }), (e) => e.name === "BridgeBuildError", c);
  }
});

test("splitCommand accepte la forme shell avec || true final et la forme exec", () => {
  const a = splitCommand({ command: "bash {{VF_SCRIPTS}}/a.sh --hook || true" });
  assert.deepEqual(a, { script: "a.sh", bin: "bash", args: ["{{VF_SCRIPTS}}/a.sh", "--hook"], timeoutMs: null, tolerant: true });
  const b = splitCommand({ command: "{{VF_BASH}}", args: ["{{VF_SCRIPTS}}/b.sh"], timeout: 5 });
  assert.deepEqual(b, { script: "b.sh", bin: "{{VF_BASH}}", args: ["{{VF_SCRIPTS}}/b.sh"], timeoutMs: 5000, tolerant: false });
});

test("loadBridgeTable refuse script hostile, kind inconnu, args non tableau, JSON cassé", () => {
  const d = mkdtempSync(path.join(tmpdir(), "vf-br-"));
  const good = JSON.parse(readFileSync(tableFile, "utf8"));
  const tryWith = (mut) => {
    const t = JSON.parse(JSON.stringify(good));
    mut(t.entries[0]);
    const f = path.join(d, "t.json");
    writeFileSync(f, JSON.stringify(t));
    return () => loadBridgeTable(f);
  };
  assert.throws(tryWith((e) => { e.script = "../x.sh"; }), (e) => e instanceof BridgeTableError && /entrée 0/.test(e.message));
  assert.throws(tryWith((e) => { e.kind = "autre"; }), BridgeTableError);
  assert.throws(tryWith((e) => { e.args = "x"; }), BridgeTableError);
  const bad = path.join(d, "bad.json");
  writeFileSync(bad, "{ pas du json");
  assert.throws(() => loadBridgeTable(bad), BridgeTableError);
});
