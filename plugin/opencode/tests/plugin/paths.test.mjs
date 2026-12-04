import test from "node:test";
import assert from "node:assert/strict";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { makePaths, resolveCommand, pluginRootFromUrl } from "../../lib/paths.js";

const here = path.dirname(fileURLToPath(import.meta.url));
const realRoot = path.resolve(here, "../..");

test("makePaths rend les chemins de la disposition Phase 90", () => {
  const p = makePaths("/r");
  assert.deepEqual(p, {
    root: "/r", dist: "/r/dist", agentsDir: "/r/dist/agents", skillsDir: "/r/dist/skills",
    commandsDir: "/r/dist/commands", scriptsDir: "/r/dist/scripts", bridgeTable: "/r/bridge/hooks-bridge.json",
  });
});

test("resolveCommand substitue {{VF_SCRIPTS}} et {{VF_BASH}}", () => {
  const r = resolveCommand({ bin: "{{VF_BASH}}", args: ["{{VF_SCRIPTS}}/x.sh", "--hook"], script: "x.sh" }, { scriptsDir: "/S", bash: "/opt/b" });
  assert.deepEqual(r, { bin: "/opt/b", args: ["/S/x.sh", "--hook"], scriptPath: "/S/x.sh" });
});

test("le binaire littéral bash est remplacé par l'option bash", () => {
  const r = resolveCommand({ bin: "bash", args: [], script: "y.sh" }, { scriptsDir: "/S", bash: "/usr/local/bin/bash5" });
  assert.equal(r.bin, "/usr/local/bin/bash5");
});

test("le placeholder est remplacé à l'intérieur d'un argument", () => {
  const r = resolveCommand({ bin: "{{VF_BASH}}", args: ["--agents-dir={{VF_SCRIPTS}}/../agents"], script: "z.sh" }, { scriptsDir: "/S" });
  assert.deepEqual(r.args, ["--agents-dir=/S/../agents"]);
});

test("défaut bash = « bash »", () => {
  assert.equal(resolveCommand({ bin: "{{VF_BASH}}", args: [], script: "a.sh" }, { scriptsDir: "/S" }).bin, "bash");
});

test("pluginRootFromUrl depuis lib/paths.js et depuis index.js", () => {
  assert.equal(pluginRootFromUrl(pathToFileURL(path.join(realRoot, "lib", "paths.js")).href), realRoot);
  assert.equal(pluginRootFromUrl(pathToFileURL(path.join(realRoot, "index.js")).href), realRoot);
});
