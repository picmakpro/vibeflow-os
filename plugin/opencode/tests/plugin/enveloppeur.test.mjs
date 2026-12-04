// Comportement de l'enveloppeur CI tests/test-plugin-v2.sh (P91-D-15, OCED-19) : jamais vert à vide.
import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { childTestEnv, pluginRoot } from "./helpers/mutate.mjs";

const script = path.join(pluginRoot(), "tests", "test-plugin-v2.sh");
const PASS = 'import test from "node:test";\ntest("passe", () => {});\n';
const FAIL = 'import test from "node:test";\ntest("échoue", () => { throw new Error("rouge"); });\n';
const SKIP = 'import test from "node:test";\ntest("saute", { skip: "motif" }, () => {});\ntest("passe", () => {});\n';

function run(files, { env = {}, noCI = true } = {}) {
  const d = mkdtempSync(path.join(tmpdir(), "vf-env-"));
  for (const [n, t] of Object.entries(files)) writeFileSync(path.join(d, n), t);
  const e = childTestEnv({ VF_PLUGIN_TESTS_DIR: d, ...env });
  if (noCI && !("CI" in env)) delete e.CI;
  if (!("VF_MUTATION" in env)) delete e.VF_MUTATION; // une campagne (VF_MUTATION=1) ne change pas le cas « par défaut »
  const r = spawnSync("bash", [script], { env: e, encoding: "utf8", timeout: 60000 });
  return { code: r.status, out: `${r.stdout}${r.stderr}` };
}

test("dossier vide : non nul, message anti-vert-à-vide", () => {
  const r = run({});
  assert.notEqual(r.code, 0);
  assert.match(r.out, /vert à vide/);
});
test("un fichier qui ne déclare aucun test : non nul", () => {
  const r = run({ "a.test.mjs": "// rien\n" });
  assert.notEqual(r.code, 0);
  assert.match(r.out, /vert à vide/);
});
test("un test qui passe : 0", () => {
  const r = run({ "a.test.mjs": PASS });
  assert.equal(r.code, 0, r.out);
  assert.match(r.out, /Résultats : 1 tests, 1 pass, 0 fail, 0 skip/);
});
test("un test qui échoue : non nul", () => {
  assert.notEqual(run({ "a.test.mjs": FAIL }).code, 0);
});
test("un test skip avec CI=true : non nul", () => {
  const r = run({ "a.test.mjs": SKIP }, { env: { CI: "true" } });
  assert.notEqual(r.code, 0);
  assert.match(r.out, /skip/);
});
test("un test skip sans CI : 0 et le nombre de skip est imprimé", () => {
  const r = run({ "a.test.mjs": SKIP });
  assert.equal(r.code, 0, r.out);
  assert.match(r.out, /1 skip/);
});
test("node absent : non nul avec un message « node absent »", () => {
  const r = run({ "a.test.mjs": PASS }, { env: { VF_NODE: "/nonexistent/node" } });
  assert.equal(r.code, 3);
  assert.match(r.out, /node absent/);
});
test("NODE_TEST_CONTEXT posé : l'enveloppeur le retire lui-même, l'échec reste vu", () => {
  const r = run({ "a.test.mjs": FAIL }, { env: { NODE_TEST_CONTEXT: "child-v8" } });
  assert.notEqual(r.code, 0);
  assert.match(r.out, /# fail 1/);
});

test("suites mut-* : exclues par défaut (CI et rejeu local), incluses par VF_MUTATION=1", () => {
  const files = { "a.test.mjs": PASS, "mut-x.test.mjs": FAIL };
  const d = run(files);
  assert.equal(d.code, 0, d.out);
  assert.match(d.out, /Résultats : 1 tests, 1 pass, 0 fail/);
  const on = run(files, { env: { VF_MUTATION: "1" } });
  assert.notEqual(on.code, 0);
  assert.match(on.out, /# fail 1|2 tests/);
  const seul = run({ "mut-x.test.mjs": PASS });
  assert.notEqual(seul.code, 0, "rien que des mut-* : vert à vide refusé par défaut");
  assert.match(seul.out, /vert à vide/);
});
