import test from "node:test";
import assert from "node:assert/strict";
import { existsSync } from "node:fs";
import path from "node:path";
import { childTestEnv, runMutant, repoRoot, pluginRoot } from "./helpers/mutate.mjs";

test("childTestEnv ne contient jamais NODE_TEST_CONTEXT, même quand process.env le porte", () => {
  assert.ok(process.env.NODE_TEST_CONTEXT, "ce test doit tourner sous node --test (qui pose NODE_TEST_CONTEXT)");
  assert.equal("NODE_TEST_CONTEXT" in childTestEnv(), false);
  assert.equal("NODE_TEST_CONTEXT" in childTestEnv({ NODE_TEST_CONTEXT: "x", A: "1" }), false);
  assert.equal(childTestEnv({ A: "1" }).A, "1");
});

test("runMutant lève si `from` est absent, présent plus d'une fois, ou si le mutant est nul", () => {
  const base = { file: "lib/frontmatter.js", testFile: "frontmatter.test.mjs" };
  assert.throws(() => runMutant({ ...base, from: "TEXTE-QUI-N-EXISTE-PAS-XYZ", to: "y" }), /0 fois/);
  assert.throws(() => runMutant({ ...base, from: "const", to: "let" }), /fois/);
  assert.throws(() => runMutant({ ...base, from: "FrontmatterError", to: "FrontmatterError" }), /nul/);
});

test("mutant tuant lancé depuis un test rend non nul", () => {
  const r = runMutant({
    file: "lib/frontmatter.js",
    from: 'if (c === "|" || c === ">") fail("scalaire de bloc (| ou >) non supporté");',
    to: "",
    testFile: "frontmatter.test.mjs",
  });
  assert.notEqual(r.code, 0);
  assert.match(r.stdout, /^# fail [1-9]/m);
});

test("mutant inoffensif rend 0", () => {
  const r = runMutant({
    file: "lib/frontmatter.js",
    from: "// Analyseur de frontmatter BORNÉ au sous-ensemble",
    to: "// Analyseur de frontmatter (commentaire modifié) au sous-ensemble",
    testFile: "frontmatter.test.mjs",
  });
  assert.equal(r.code, 0);
  assert.match(r.stdout, /^# pass [1-9]/m);
});

test("repoRoot et pluginRoot pointent le dépôt réel", () => {
  assert.ok(existsSync(path.join(repoRoot(), "plugin/conductor/scripts/driver-lock.sh")));
  assert.ok(existsSync(path.join(pluginRoot(), "index.js")));
});
