// Mutants des primitives (OCED-19) : chaque garde de run-script.js et de frontmatter.js est tuée par un mutant rouge.
import test from "node:test";
import assert from "node:assert/strict";
import { reportKill, runMutant } from "./helpers/mutate.mjs";

const killed = (name, args) =>
  test(`mutant ${name} tué`, async (t) => {
    const r = await runMutant(args);
    reportKill(t, name, r, assert);
  });

killed("(a) tuerie au délai neutralisée", {
  file: "lib/run-script.js",
  from: 'try { process.kill(-child.pid, "SIGKILL"); } catch {',
  to: "try { void 0; } catch {",
  testFile: "run-script.test.mjs",
});
killed("(b) écoute de l'erreur de spawn retirée", {
  file: "lib/run-script.js",
  from: 'child.on("error", (err) => finish({ status: "spawn-error", errorCode: err?.code || "INTERNAL" }));',
  to: 'child.on("error", () => {});',
  testFile: "run-script.test.mjs",
});
killed("(b') ENOENT mal classé", {
  file: "lib/run-script.js",
  from: 'child.on("error", (err) => finish({ status: "spawn-error", errorCode: err?.code || "INTERNAL" }));',
  to: 'child.on("error", () => finish({ status: "spawn-error", errorCode: "INTERNAL" }));',
  testFile: "run-script.test.mjs",
});
killed("(c) absorption d'EPIPE retirée", {
  file: "lib/run-script.js",
  from: 'child.stdin.on("error", () => {}); // EPIPE absorbé',
  to: "",
  testFile: "run-script.test.mjs",
});
killed("(d) VF_PLUGIN_ROOT retirée de scriptEnv", {
  file: "lib/run-script.js",
  from: "    VF_PLUGIN_ROOT: pluginRoot,\n",
  to: "",
  testFile: "run-script.test.mjs",
});
killed("(d') VF_RUNTIME retirée de scriptEnv", {
  file: "lib/run-script.js",
  from: '    VF_RUNTIME: "opencode",\n',
  to: "",
  testFile: "run-script.test.mjs",
});
killed("(e) refus du scalaire de bloc retiré", {
  file: "lib/frontmatter.js",
  from: 'if (c === "|" || c === ">") fail("scalaire de bloc (| ou >) non supporté");',
  to: "",
  testFile: "frontmatter.test.mjs",
});
killed("(f) refus de clé dupliquée retiré", {
  file: "lib/frontmatter.js",
  from: "if (Object.prototype.hasOwnProperty.call(data, key)) fail(`clé dupliquée « ${key} »`);",
  to: "",
  testFile: "frontmatter.test.mjs",
});
