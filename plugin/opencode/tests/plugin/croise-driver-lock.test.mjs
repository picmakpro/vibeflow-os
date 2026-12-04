// Preuve croisée JS <-> bash : la racine écrite par le plugin est lue par le VRAI driver-lock.sh (OCED-15).
import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { makeFakeCtx } from "./helpers/fake-ctx.mjs";
import { createRootResolver } from "../../lib/session-root.js";
import { createSessionIndex } from "../../lib/session-index.js";
import { installShellEnv } from "../../lib/shell-env.js";
import { repoRoot, pluginRoot, childTestEnv } from "./helpers/mutate.mjs";

const lockScript = path.join(repoRoot(), "plugin/conductor/scripts/driver-lock.sh");

async function shellEnvFor(sessionID, indexDir, fake) {
  await installShellEnv(fake.ctx, { indexDir, pluginRoot: pluginRoot() });
  const ev = { command: "x", cwd: "/", timeout: 0, shell: "bash", env: {} };
  await fake.fire("shell:create.before", ev);
  const env = childTestEnv(ev.env);
  delete env.VF_SESSION_ID;
  delete env.CLAUDE_CODE_SESSION_ID;
  env.OPENCODE_SESSION_ID = sessionID;
  env.VF_DRIVER_LOCK = path.join(mkdtempSync(path.join(tmpdir(), "vf-lock-")), "DRIVER.lock");
  return env;
}
const acquire = (env) => spawnSync("bash", [lockScript, "acquire", "--owner=M", "--step=s"], { env, encoding: "utf8", timeout: 30000 });

test("petit-enfant → racine → index → shell → driver-lock.sh lit la racine", async () => {
  const fake = makeFakeCtx({ version: "2.4.4", sessions: { R: {}, C1: { parentID: "R" }, C2: { parentID: "C1" } } });
  const dir = mkdtempSync(path.join(tmpdir(), "vf-idx-"));
  const root = await createRootResolver(fake.ctx).resolve("C2");
  assert.equal(root, "R");
  createSessionIndex(dir).write("C2", root);
  const ev = { command: "x", cwd: "/", timeout: 0, shell: "bash", env: {} };
  await installShellEnv(fake.ctx, { indexDir: dir, pluginRoot: pluginRoot() });
  await fake.fire("shell:create.before", ev);
  assert.equal(ev.env.VF_SESSIONS_DIR, dir);
  assert.equal(ev.env.VF_OPENCODE_ROOT, pluginRoot());
  assert.equal(ev.env.VF_PLUGIN_ROOT, pluginRoot());
  assert.equal(ev.env.VF_RUNTIME, "opencode");
  assert.equal("VF_SESSION_ID" in ev.env, false);
  const r = acquire(await shellEnvFor("C2", dir, fake));
  assert.equal(r.status, 0, r.stdout + r.stderr);
  assert.deepEqual(JSON.parse(r.stdout.trim().split("\n").pop()).session_ids, ["R"]);
});

test("session non indexée : refus no-session-id, pas de repli sur CLAUDE_CODE_SESSION_ID", async () => {
  const fake = makeFakeCtx({ version: "2.4.4" });
  const dir = mkdtempSync(path.join(tmpdir(), "vf-idx-"));
  const env = await shellEnvFor("C9", dir, fake);
  env.CLAUDE_CODE_SESSION_ID = "cc-x";
  const r = acquire(env);
  assert.equal(r.status, 1, r.stdout + r.stderr);
  const j = JSON.parse(r.stdout.trim().split("\n").pop());
  assert.equal(j.acquired, false);
  assert.equal(j.reason, "no-session-id");
});
