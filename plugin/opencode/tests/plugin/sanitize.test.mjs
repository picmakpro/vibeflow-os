// F3 (OC-D-25 c) : l'octet NUL est purgé des sorties d'outil par le crochet `execute.after`.
import test, { mock } from "node:test";
import assert from "node:assert/strict";
import { setup } from "../../lib/plugin.js";
import { installSanitize, sanitizeResult } from "../../lib/sanitize.js";
import { makeFakeCtx } from "./helpers/fake-ctx.mjs";
import { makePaths } from "../../lib/paths.js";
import { makeLab, overlayScripts } from "./helpers/e2e-env.mjs";
import { pluginRoot } from "./helpers/mutate.mjs";

const evt = (result) => ({ tool: "shell", status: "completed", sessionID: "RA", agent: "vf-coder", input: {}, result });

test("sortie shell mesurée (a\\u0000b) : output et content purgés, metadata conservée", async () => {
  const f = makeFakeCtx({ version: "2.4.4" });
  assert.deepEqual(await installSanitize(f.ctx), { installed: true });
  const e = evt({ output: "a\u0000b", content: [{ type: "text", text: "a\u0000b" }, { type: "image", data: "x" }], metadata: { exit: 0 } });
  await f.fire("tool:execute.after", e);
  assert.equal(e.result.output, "ab");
  assert.deepEqual(e.result.content, [{ type: "text", text: "ab" }, { type: "image", data: "x" }]);
  assert.deepEqual(e.result.metadata, { exit: 0 });
});

test("sortie sans NUL : même objet, rien réécrit ; output absent reste absent", async () => {
  const r = { content: [{ type: "text", text: "propre" }] };
  assert.equal(sanitizeResult(r), r);
  const f = makeFakeCtx({ version: "2.4.4" });
  await installSanitize(f.ctx);
  const e = evt({ content: [{ type: "text", text: "x\u0000" }] });
  await f.fire("tool:execute.after", e);
  assert.equal("output" in e.result, false);
  assert.equal(e.result.content[0].text, "x");
});

test("statut error : message purgé ; forme inattendue : aucune exception", async () => {
  const f = makeFakeCtx({ version: "2.4.4" });
  await installSanitize(f.ctx);
  const e = { tool: "shell", status: "error", error: new Error("bad\u0000msg") };
  await f.fire("tool:execute.after", e);
  assert.equal(e.error.message, "badmsg");
  for (const odd of [{}, { status: "completed" }, { status: "completed", result: null }, { status: "completed", result: { content: 5 } }, undefined]) {
    await f.fire("tool:execute.after", odd);
  }
});

test("sans ctx.tool.hook : installed false", async () => {
  assert.deepEqual(await installSanitize({}), { installed: false });
});

test("le plugin complet pose execute.after, après les gardes, et le filtre agit", async () => {
  const spy = mock.method(console, "error", () => {});
  try {
    const fake = makeFakeCtx({ version: "2.4.4", directory: makeLab(), sessions: { RA: {} } });
    await setup(fake.ctx, { paths: { ...makePaths(pluginRoot()), scriptsDir: overlayScripts() } });
    assert.ok(fake.rec.hooks["tool:execute.after"], "filtre NUL posé");
    assert.ok(fake.rec.order.indexOf("tool:execute.before") < fake.rec.order.indexOf("tool:execute.after"));
    const e = evt({ output: "a\u0000b", content: [{ type: "text", text: "a\u0000b" }] });
    await fake.fire("tool:execute.after", e);
    assert.equal(e.result.output, "ab");
  } finally { spy.mock.restore(); }
});
