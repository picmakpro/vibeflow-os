import test, { mock } from "node:test";
import assert from "node:assert/strict";
import { makeFakeCtx } from "./helpers/fake-ctx.mjs";
import { setup } from "../../lib/plugin.js";

const BRIDGE_HOOKS = ["tool:execute.before", "shell:create.before", "session:experimental.idle"];

test("le module n'exporte que default = { id, setup } (aucun point d'entrée V1)", async () => {
  const m = await import("../../index.js");
  assert.deepEqual(Object.keys(m), ["default"]);
  assert.equal(typeof m.default, "object");
  assert.deepEqual(Object.keys(m.default).sort(), ["id", "setup"]);
  assert.equal(m.default.id, "vibeflow-opencode");
  assert.equal(typeof m.default.setup, "function");
});

async function refus(version, label) {
  test(`refus : ${label}`, async () => {
    const spy = mock.method(console, "error", () => {});
    try {
      const { ctx, rec } = makeFakeCtx({ version });
      await setup(ctx);
      assert.equal(rec.transforms.length, 0);
      for (const k of BRIDGE_HOOKS) assert.equal(rec.hooks[k], undefined, k);
      assert.equal(spy.mock.callCount(), 1);
      const msg = String(spy.mock.calls[0].arguments[0]);
      assert.ok(msg.includes("opencode upgrade --major"));
      assert.ok(msg.includes("curl -fsSL https://opencode.ai/v2/install | bash"));
      assert.ok(rec.order.filter((k) => k.startsWith("session:")).length <= 1);
      if (rec.hooks["session:context"]) {
        const ev = { system: [] };
        await rec.hooks["session:context"](ev);
        assert.equal(ev.system.length, 1);
        assert.equal(ev.system[0].type, "text");
        assert.ok(ev.system[0].text.includes(msg.slice(0, 40)));
        assert.ok(ev.system[0].text.includes(version === null ? "introuvable" : version));
      }
    } finally {
      spy.mock.restore();
    }
  });
}
await refus("1.19.6", "OpenCode V1 (1.19.6)");
await refus("2.3.9", "OpenCode 2.3.9");
await refus("n/a", "version illisible");
await refus(null, "ctx.app absent");

for (const v of ["2.4.4", "2.4.0"]) {
  test(`accepte ${v} sans message de refus`, async () => {
    const spy = mock.method(console, "error", () => {});
    try {
      const { ctx } = makeFakeCtx({ version: v });
      await setup(ctx);
      for (const c of spy.mock.calls) assert.ok(!String(c.arguments[0]).includes("opencode upgrade --major"));
    } finally {
      spy.mock.restore();
    }
  });
}
