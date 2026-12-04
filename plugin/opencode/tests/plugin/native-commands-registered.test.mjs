// native-commands-registered.test.mjs — E1 : le plugin 91 enregistre les trois commandes natives du vrai dist/
// (faux ctx, app.version 2.4.4), et une commande exécutée transmet ses arguments sur l'agent vibeflow (92-07).
import test from "node:test";
import assert from "node:assert/strict";
import { makeFakeCtx } from "./helpers/fake-ctx.mjs";
import { createNotes } from "../../lib/notes.js";
import { makePaths } from "../../lib/paths.js";
import { installRegistrations } from "../../lib/register.js";
import { fileURLToPath } from "node:url";

async function installReal() {
  const paths = makePaths(fileURLToPath(new URL("../../", import.meta.url)));
  const fake = makeFakeCtx({ version: "2.4.4" });
  const out = await installRegistrations(fake.ctx, { paths, notes: createNotes() });
  await fake.rec.settle();
  return { ...fake, out };
}

test("E1 : vf-init, vf-models et vf-model-probe enregistrés depuis le vrai dist/", async () => {
  const { rec, out } = await installReal();
  assert.deepEqual(out.errors, []);
  for (const n of ["vf-init", "vf-models", "vf-model-probe"]) {
    assert.ok(rec.commands.has(n), n);
    assert.ok(rec.commands.get(n).description.length > 0, n);
  }
});

test("E1 : /vf-models venice --project bascule sur l'agent vibeflow et transmet les arguments", async () => {
  const { rec } = await installReal();
  await rec.commands.get("vf-models").execute({ sessionID: "s1", prompt: { text: "venice --project" } });
  assert.deepEqual(rec.calls.map((x) => x.fn), ["switchAgent", "prompt"]);
  assert.deepEqual(rec.calls[0].args, { sessionID: "s1", agent: "vibeflow" });
  assert.ok(rec.calls[1].args.text.includes("venice --project"));
  assert.ok(!rec.calls[1].args.text.includes("$ARGUMENTS"));
});
