import test from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, readFileSync, existsSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { runScript, scriptEnv } from "../../lib/run-script.js";
import { makeFakeScript } from "./helpers/fake-scripts.mjs";

const dir = mkdtempSync(path.join(tmpdir(), "vf-rs-"));

test("capture stdout, stderr et code ; stdin reçu octet pour octet ; cwd et env transmis", async () => {
  const stdinF = path.join(dir, "stdin.txt");
  const envF = path.join(dir, "env.txt");
  const s = makeFakeScript(dir, "a.sh", { stdout: "OUT\n", stderr: "ERR\n", exit: 3, captureStdinTo: stdinF, captureEnvTo: envF });
  const payload = '{"x":"é\\n"}';
  const r = await runScript({ bin: "bash", args: [s], input: payload, env: { ...process.env, VF_PROBE: "ok" }, cwd: dir, timeoutMs: 5000 });
  assert.equal(r.status, "exited");
  assert.equal(r.code, 3);
  assert.equal(r.stdout, "OUT\n");
  assert.equal(r.stderr, "ERR\n");
  assert.equal(readFileSync(stdinF, "utf8"), payload);
  assert.match(readFileSync(envF, "utf8"), /VF_PROBE=ok/);
});

test("délai dépassé : timeout en moins de 3 s, un petit-enfant ne retient pas la promesse", async () => {
  const s = makeFakeScript(dir, "slow.sh", { sleepSec: 30, background: true });
  const t0 = Date.now();
  const r = await runScript({ bin: "bash", args: [s], input: "", env: process.env, cwd: dir, timeoutMs: 300 });
  const dt = Date.now() - t0;
  assert.equal(r.status, "timeout");
  assert.ok(dt < 3000, `durée ${dt} ms`);
});

test("interpréteur absent : spawn-error ENOENT", async () => {
  const r = await runScript({ bin: path.join(dir, "no-such-bin"), args: [], input: "", env: process.env, cwd: dir, timeoutMs: 2000 });
  assert.equal(r.status, "spawn-error");
  assert.equal(r.errorCode, "ENOENT");
});

test("script qui ne lit pas stdin avec 1 Mio d'entrée : aucune exception", async () => {
  const r = await runScript({ bin: "true", args: [], input: "x".repeat(1024 * 1024), env: process.env, cwd: dir, timeoutMs: 5000 });
  assert.equal(r.status, "exited");
  assert.equal(r.code, 0);
});

test("sortie supérieure à maxBytes : truncated", async () => {
  const s = makeFakeScript(dir, "big.sh", { stdout: "y".repeat(5000) });
  const r = await runScript({ bin: "bash", args: [s], input: "", env: process.env, cwd: dir, timeoutMs: 5000, maxBytes: 100 });
  assert.equal(r.truncated, true);
  assert.ok(r.stdout.length <= 100);
});

test("la promesse ne rejette dans aucun cas", async () => {
  const rs = await Promise.all([
    runScript({ bin: "/no/such", args: [], env: process.env, cwd: dir }),
    runScript({ bin: "bash", args: [path.join(dir, "absent.sh")], env: process.env, cwd: dir, timeoutMs: 3000 }),
    runScript({ bin: "bash", args: ["-c", "exit 17"], env: process.env, cwd: dir, timeoutMs: 3000 }),
  ]);
  assert.equal(rs[2].code, 17);
  assert.ok(rs.every((r) => ["exited", "timeout", "spawn-error"].includes(r.status)));
});

test("scriptEnv pose exactement les variables du pont", () => {
  const e = scriptEnv({ root: "R", projectDir: "/p", pluginRoot: "/m", base: { A: "1" } });
  assert.deepEqual(e, {
    A: "1", CLAUDE_CODE_SESSION_ID: "R", VF_SESSION_ID: "R", CLAUDE_PROJECT_DIR: "/p",
    VF_OPENCODE_ROOT: "/m", VF_PLUGIN_ROOT: "/m", VF_RUNTIME: "opencode",
  });
});

test("scriptEnv sans base part de process.env ; sans pluginRoot ou root, lève", () => {
  const e = scriptEnv({ root: "R", projectDir: "/p", pluginRoot: "/m" });
  assert.equal(e.PATH, process.env.PATH);
  assert.throws(() => scriptEnv({ root: "R", projectDir: "/p" }), TypeError);
  assert.throws(() => scriptEnv({ projectDir: "/p", pluginRoot: "/m" }), TypeError);
});

test("makeFakeScript : appendTo trace S puis E", async () => {
  const f = path.join(dir, "trace.txt");
  const s = makeFakeScript(dir, "t.sh", { appendTo: f });
  await runScript({ bin: "bash", args: [s], env: process.env, cwd: dir, timeoutMs: 3000 });
  assert.ok(existsSync(f));
  assert.equal(readFileSync(f, "utf8"), "S\nE\n");
});

test("le script est réellement tué au délai : il n'achève pas (pas de E)", async () => {
  const f = path.join(dir, "killed.txt");
  const s = makeFakeScript(dir, "k.sh", { appendTo: f, sleepSec: 2 });
  const r = await runScript({ bin: "bash", args: [s], env: process.env, cwd: dir, timeoutMs: 400 });
  assert.equal(r.status, "timeout");
  await new Promise((res) => setTimeout(res, 2600));
  assert.equal(readFileSync(f, "utf8"), "S\n");
});
