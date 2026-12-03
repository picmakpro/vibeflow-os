import test from "node:test";
import assert from "node:assert/strict";
import { createRootResolver, RootResolutionError } from "../../lib/session-root.js";

function fakeCtx(sessions, { failFor } = {}) {
  const calls = [];
  const fail = new Set(failFor || []);
  return {
    calls, fail,
    ctx: {
      session: {
        get: async ({ sessionID }) => {
          calls.push(sessionID);
          if (fail.has(sessionID)) throw new Error("boom");
          return sessionID in sessions ? { id: sessionID, parentID: sessions[sessionID] } : undefined;
        },
      },
    },
  };
}
const chain = (n) => { const s = { s0: undefined }; for (let i = 1; i <= n; i++) s[`s${i}`] = `s${i - 1}`; return s; };

test("remonte parentID : petit-enfant → racine", async () => {
  const f = fakeCtx({ R: undefined, C1: "R", C2: "C1" });
  const r = createRootResolver(f.ctx);
  assert.equal(await r.resolve("C2"), "R");
  assert.equal(await r.resolve("R"), "R");
});

test("cache : plus d'appel session.get pour un id déjà traversé", async () => {
  const f = fakeCtx({ R: undefined, C1: "R", C2: "C1" });
  const r = createRootResolver(f.ctx);
  await r.resolve("C2");
  const n = f.calls.length;
  await r.resolve("C2");
  await r.resolve("C1");
  assert.equal(f.calls.length, n);
  assert.equal(await r.isRoot("R"), true);
  assert.equal(await r.isRoot("C1"), false);
});

test("cycle A→B→A : erreur nommée en moins de 5 s", { timeout: 5000 }, async () => {
  const f = fakeCtx({ A: "B", B: "A" });
  await assert.rejects(createRootResolver(f.ctx).resolve("A"), RootResolutionError);
});

test("profondeur 8 : racine ; profondeur 9 : erreur", async () => {
  const ok = fakeCtx(chain(8));
  assert.equal(await createRootResolver(ok.ctx).resolve("s8"), "s0");
  const ko = fakeCtx(chain(9));
  await assert.rejects(createRootResolver(ko.ctx).resolve("s9"), RootResolutionError);
});

test("session.get qui rejette : erreur portant cause ; échec non mis en cache", async () => {
  const f = fakeCtx({ R: undefined, C1: "R", C2: "C1" }, { failFor: ["C1"] });
  const r = createRootResolver(f.ctx);
  await assert.rejects(r.resolve("C2"), (e) => e instanceof RootResolutionError && e.cause instanceof Error && e.sessionID === "C2");
  f.fail.clear();
  assert.equal(await r.resolve("C2"), "R");
});

test("session.get qui ne rend rien : erreur ; identifiant vide : erreur", async () => {
  const f = fakeCtx({});
  await assert.rejects(createRootResolver(f.ctx).resolve("X"), RootResolutionError);
  await assert.rejects(createRootResolver(f.ctx).resolve(""), RootResolutionError);
});

test("objet sans parentID (ou parentID vide) : c'est une racine", async () => {
  const f = fakeCtx({ A: "" });
  assert.equal(await createRootResolver(f.ctx).resolve("A"), "A");
});
