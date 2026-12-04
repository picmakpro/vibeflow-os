// Composition de test e2e : lab git, dossier de scripts superposé (liens vers dist/scripts, démarrage et fin factices).
import { spawnSync } from "node:child_process";
import { chmodSync, mkdirSync, mkdtempSync, readdirSync, realpathSync, symlinkSync, unlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { makeFakeCtx } from "./fake-ctx.mjs";
import { pluginRoot } from "./mutate.mjs";
import { makePaths } from "../../../lib/paths.js";
import { loadBridgeTable } from "../../../lib/bridge-table.js";
import { setup } from "../../../lib/plugin.js";

export const SESSIONS = { RA: {}, CA: { parentID: "RA" }, RB: {}, CB: { parentID: "RB" } };
export const MEMOIRE = "MEMOIRE-VF-CODER-SENTINELLE";

export function makeLab() {
  const lab = realpathSync(mkdtempSync(path.join(tmpdir(), "vf-e2e-")));
  spawnSync("git", ["init", "-q"], { cwd: lab });
  mkdirSync(path.join(lab, ".planning"), { recursive: true });
  mkdirSync(path.join(lab, ".claude/agent-memory/vf-coder"), { recursive: true });
  writeFileSync(path.join(lab, ".claude/agent-memory/vf-coder/MEMORY.md"), `${MEMOIRE}\n`);
  return lab;
}

export function overlayScripts() {
  const real = makePaths(pluginRoot()).scriptsDir;
  const dir = mkdtempSync(path.join(tmpdir(), "vf-ovl-"));
  for (const f of readdirSync(real)) symlinkSync(path.join(real, f), path.join(dir, f));
  const table = loadBridgeTable(makePaths(pluginRoot()).bridgeTable);
  const put = (name, body) => {
    const p = path.join(dir, name);
    try { unlinkSync(p); } catch { /* absent */ }
    writeFileSync(p, `#!/bin/bash\n${body}\n`);
    chmodSync(p, 0o755);
  };
  for (const e of table.entries.filter((x) => x.kind === "sessionstart")) {
    if (e.script === "guard-fin-de-geste.sh") put(e.script, 'cat > /dev/null\n[ "${1:-}" = "--snapshot" ] && echo "DEMARRAGE-guard-fin-de-geste.sh"\nexit 0');
    else put(e.script, `cat > /dev/null\necho "DEMARRAGE-${e.script}"`);
  }
  put("guard-planning-updated.sh", 'cat > /dev/null\necho "PLANNING-NON-MIS-A-JOUR" >&2\nexit 2');
  return dir;
}

export async function boot({ version = "2.4.4", lab = makeLab(), paths, sessions = SESSIONS, ctxOpts = {}, options, beforeSetup } = {}) {
  const fake = makeFakeCtx({ version, directory: lab, sessions, options, ...ctxOpts });
  if (beforeSetup) beforeSetup(fake.ctx);
  const p = paths ?? { ...makePaths(pluginRoot()), scriptsDir: overlayScripts() };
  await setup(fake.ctx, { paths: p });
  await fake.rec.settle();
  const ctxEvent = (sessionID, agent = "vf-coder") => ({ sessionID, agent, system: [] });
  const text = (ev) => ev.system.map((s) => s.text).join("\n");
  return { ...fake, lab, paths: p, ctxEvent, text };
}
