// Résolveur UNIQUE de la disposition de la Phase 90 (dist/{agents,skills,commands,scripts}, bridge/).
// Si la disposition change, c'est le seul fichier à modifier. `root` = VF_OPENCODE_ROOT = VF_PLUGIN_ROOT (P91-D-17).
import path from "node:path";
import { existsSync } from "node:fs";
import { fileURLToPath } from "node:url";

export function pluginRootFromUrl(metaUrl) {
  let dir = path.dirname(fileURLToPath(metaUrl));
  for (let i = 0; i < 6; i++) {
    if (existsSync(path.join(dir, "index.js"))) return dir;
    const up = path.dirname(dir);
    if (up === dir) break;
    dir = up;
  }
  throw new Error(`dossier du plugin introuvable depuis ${metaUrl}`);
}

export function makePaths(root) {
  const dist = path.join(root, "dist");
  return {
    root,
    dist,
    agentsDir: path.join(dist, "agents"),
    skillsDir: path.join(dist, "skills"),
    commandsDir: path.join(dist, "commands"),
    scriptsDir: path.join(dist, "scripts"),
    bridgeTable: path.join(root, "bridge", "hooks-bridge.json"),
  };
}

export function resolveCommand(entry, { scriptsDir, bash = "bash" }) {
  const sub = (s) =>
    String(s).split("{{VF_SCRIPTS}}").join(scriptsDir).split("{{VF_BASH}}").join(bash);
  let bin = sub(entry.bin);
  if (bin === "bash") bin = bash;
  const args = (entry.args || []).map(sub);
  return { bin, args, scriptPath: path.join(scriptsDir, entry.script) };
}
