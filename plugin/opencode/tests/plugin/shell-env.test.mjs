import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { makeFakeCtx } from "./helpers/fake-ctx.mjs";
import { installShellEnv } from "../../lib/shell-env.js";
import { pluginRoot, repoRoot, childTestEnv } from "./helpers/mutate.mjs";

const fireWith = async (env) => {
  const f = makeFakeCtx({ version: "2.4.4" });
  assert.deepEqual(await installShellEnv(f.ctx, { indexDir: "/idx", pluginRoot: "/mod" }), { installed: true });
  const ev = { command: "x", cwd: "/", timeout: 0, shell: "bash" };
  if (env !== undefined) ev.env = env;
  await f.fire("shell:create.before", ev);
  return ev.env;
};

test("env absent ou non objet : remplacé par un objet portant les variables", async () => {
  for (const e of [undefined, null, "x", 3]) {
    const env = await fireWith(e);
    assert.deepEqual(env, { VF_SESSIONS_DIR: "/idx", VF_OPENCODE_ROOT: "/mod", VF_PLUGIN_ROOT: "/mod", VF_RUNTIME: "opencode" });
  }
});

test("env existant : clés conservées, variables posées, jamais VF_SESSION_ID", async () => {
  const env = await fireWith({ A: "1" });
  assert.equal(env.A, "1");
  assert.equal(env.VF_SESSIONS_DIR, "/idx");
  assert.equal(env.VF_OPENCODE_ROOT, "/mod");
  assert.equal(env.VF_PLUGIN_ROOT, env.VF_OPENCODE_ROOT);
  assert.equal(env.VF_RUNTIME, "opencode");
  assert.equal("VF_SESSION_ID" in env, false);
});

test("sans pluginRoot : lève ; sans ctx.shell.hook : installed false", async () => {
  const f = makeFakeCtx({ version: "2.4.4" });
  await assert.rejects(() => installShellEnv(f.ctx, { indexDir: "/idx" }), TypeError);
  const g = makeFakeCtx({ version: "2.4.4", noShellHook: true });
  assert.deepEqual(await installShellEnv(g.ctx, { indexDir: "/idx", pluginRoot: "/mod" }), { installed: false });
});

test("un vrai shell lit $VF_OPENCODE_ROOT/dist/scripts/driver-lock.sh (chemin réécrit par la règle R5)", async () => {
  const f = makeFakeCtx({ version: "2.4.4" });
  await installShellEnv(f.ctx, { indexDir: "/idx", pluginRoot: pluginRoot() });
  const ev = { command: "x", cwd: "/", timeout: 0, shell: "bash", env: {} };
  await f.fire("shell:create.before", ev);
  const r = spawnSync("bash", ["-c", 'test -f "$VF_OPENCODE_ROOT/dist/scripts/driver-lock.sh" && test -n "$VF_RUNTIME"'], { env: childTestEnv(ev.env) });
  assert.equal(r.status, 0);
  assert.ok(repoRoot().length > 0);
});
