// Composition de test du crochet PreToolUse : faux ctx, résolveur de racine, index, table réelle ou factice.
import { spawnSync } from "node:child_process";
import { mkdirSync, mkdtempSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { makeFakeCtx } from "./fake-ctx.mjs";
import { pluginRoot, repoRoot, childTestEnv } from "./mutate.mjs";
import { makePaths } from "../../../lib/paths.js";
import { createNotes } from "../../../lib/notes.js";
import { createRootResolver } from "../../../lib/session-root.js";
import { createSessionIndex } from "../../../lib/session-index.js";
import { loadBridgeTable } from "../../../lib/bridge-table.js";
import { installPretool } from "../../../lib/pretool.js";
import { runScript } from "../../../lib/run-script.js";

export const SESSIONS = { RA: {}, CA: { parentID: "RA" }, RB: {}, CB: { parentID: "RB" } };

export function makeLab() {
  const lab = realpathSync(mkdtempSync(path.join(tmpdir(), "vf-lab-")));
  mkdirSync(path.join(lab, ".planning"), { recursive: true });
  return lab;
}

export function hasPython() {
  return spawnSync("python3", ["-I", "-c", "pass"]).status === 0;
}

// Pose un verrou de driver VIVANT avec le vrai driver-lock.sh de dist/, sous VF_SESSION_ID=<racine>.
export function acquireLock(lab, rootId, owner = "mission-a") {
  const lock = path.join(lab, "DRIVER.lock");
  process.env.VF_DRIVER_LOCK = lock;
  const r = spawnSync("bash", [path.join(pluginRoot(), "dist/scripts/driver-lock.sh"), "acquire", `--owner=${owner}`, "--step=s"], {
    cwd: lab,
    env: childTestEnv({ VF_SESSION_ID: rootId, VF_DRIVER_LOCK: lock, OPENCODE_SESSION_ID: "", CLAUDE_CODE_SESSION_ID: "" }),
    encoding: "utf8",
    timeout: 30000,
  });
  if (r.status !== 0) throw new Error(`acquire a échoué : ${r.stdout}${r.stderr}`);
  return lock;
}

export function setup({ lab = makeLab(), sessions = SESSIONS, table, tableError, paths, options = {}, runScriptImpl, ctxOpts = {}, allowTools } = {}) {
  const fake = makeFakeCtx({ version: "2.4.4", directory: lab, sessions, ...ctxOpts });
  const notes = createNotes();
  const indexDir = mkdtempSync(path.join(tmpdir(), "vf-idx-"));
  const index = createSessionIndex(indexDir);
  const roots = createRootResolver(fake.ctx);
  let spawns = 0;
  const counted = async (a) => { spawns++; return (runScriptImpl || runScript)(a); };
  installPretool(fake.ctx, {
    table: table ?? loadBridgeTable(path.join(pluginRoot(), "bridge", "hooks-bridge.json")),
    tableError,
    paths: paths ?? makePaths(pluginRoot()),
    roots, index, notes, runScript: counted, options, projectDir: lab, allowTools,
  });
  const call = (tool, input, extra = {}) =>
    fake.fire("tool:execute.before", { tool, codemode: false, sessionID: "CA", agent: "vf-coder", messageID: "m", id: "t", input, ...extra });
  return { ...fake, lab, notes, indexDir, index, call, spawns: () => spawns, repoRoot: repoRoot() };
}

export const lines = (n) => Array.from({ length: n }, (_, i) => `const v${i} = ${i};`).join("\n") + "\n";
export const registry = (n) => Array.from({ length: n }, (_, i) => `ligne ${i + 1}`).join("\n") + "\n";
export { writeFileSync };
