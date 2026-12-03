import test from "node:test";
import assert from "node:assert/strict";
import { parseVersion, checkVersion, MIN_VERSION } from "../../lib/version.js";

test("MIN_VERSION vaut 2.4.0", () => assert.equal(MIN_VERSION, "2.4.0"));

test("parseVersion lit 2.4.4 et accepte un v initial", () => {
  assert.deepEqual(parseVersion("2.4.4"), { major: 2, minor: 4, patch: 4, pre: "" });
  assert.deepEqual(parseVersion("v2.4.4"), { major: 2, minor: 4, patch: 4, pre: "" });
  assert.deepEqual(parseVersion("2.4.1-beta.1"), { major: 2, minor: 4, patch: 1, pre: "beta.1" });
});

test("parseVersion rend null sur une forme illisible", () => {
  for (const bad of ["abc", "", undefined, null, "2.4", 24, "x.y"]) assert.equal(parseVersion(bad), null, String(bad));
});

test("checkVersion accepte 2.4.0 et au-delà", () => {
  for (const v of ["2.4.0", "2.4.4", "2.5.0", "3.0.0", "2.4.1-beta.1", "10.0.0"]) {
    const r = checkVersion({ version: v });
    assert.equal(r.ok, true, v);
    assert.equal(r.version, v);
  }
});

test("checkVersion refuse V1, 2.3.x, pré-version du cœur 2.4.0 et forme illisible", () => {
  for (const v of ["2.3.9", "1.19.6", "2.4.0-rc.1", "x.y", "2.3.99", "0.9.0"]) {
    const r = checkVersion({ version: v });
    assert.equal(r.ok, false, v);
    assert.equal(r.found, v);
  }
});

test("comparaison numérique et non lexicale", () => {
  assert.equal(checkVersion({ version: "2.10.0" }).ok, true);
  assert.equal(checkVersion({ version: "2.4.10" }).ok, true);
  assert.equal(checkVersion({ version: "1.99.0" }).ok, false);
});

test("app ou version absente : introuvable", () => {
  for (const a of [undefined, null, {}, { version: 2 }]) {
    const r = checkVersion(a);
    assert.equal(r.ok, false);
    assert.equal(r.found, "introuvable");
  }
});

test("tout message de refus nomme la version et les deux commandes de migration", () => {
  for (const a of [{ version: "1.19.6" }, { version: "2.3.9" }, undefined]) {
    const r = checkVersion(a);
    assert.ok(r.message.includes(r.found));
    assert.ok(r.message.includes("opencode upgrade --major"));
    assert.ok(r.message.includes("curl -fsSL https://opencode.ai/v2/install | bash"));
  }
});
