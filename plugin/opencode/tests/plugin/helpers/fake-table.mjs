// Table de pont factice : une entrée PreToolUse par script factice (matcher Bash|Write|Edit|Read).
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { makePaths } from "../../../lib/paths.js";
import { pluginRoot } from "./mutate.mjs";
import { makeFakeScript } from "./fake-scripts.mjs";

export function fakeGuards(specs, { matcher = "Bash|Write|Edit|Read" } = {}) {
  const dir = mkdtempSync(path.join(tmpdir(), "vf-fg-"));
  const entries = specs.map(([name, opts, extra]) => {
    makeFakeScript(dir, name, opts);
    return { kind: "pretool", event: "PreToolUse", matcher, module: "t", script: name, bin: "{{VF_BASH}}", args: [`{{VF_SCRIPTS}}/${name}`], timeoutMs: null, tolerant: false, ...(extra || {}) };
  });
  const paths = { ...makePaths(pluginRoot()), scriptsDir: dir };
  return { dir, table: { entries }, paths, entries };
}
