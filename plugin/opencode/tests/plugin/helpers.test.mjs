import test from "node:test";
import assert from "node:assert/strict";
import { spawn, spawnSync } from "node:child_process";
import { existsSync, mkdtempSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { pathToFileURL } from "node:url";
import { childTestEnv, runMutant, repoRoot, pluginRoot, MAX_CONCURRENCY, stats } from "./helpers/mutate.mjs";

// Processus vivants dont la ligne de commande cite le dossier temporaire d'un mutant.
const survivors = (dir) =>
  spawnSync("pgrep", ["-f", dir.replace(/[^A-Za-z0-9_/-]/g, "\\$&")], { encoding: "utf8" }).stdout.trim().split("\n").filter(Boolean);

test("childTestEnv ne contient jamais NODE_TEST_CONTEXT, même quand process.env le porte", () => {
  assert.ok(process.env.NODE_TEST_CONTEXT, "ce test doit tourner sous node --test (qui pose NODE_TEST_CONTEXT)");
  assert.equal("NODE_TEST_CONTEXT" in childTestEnv(), false);
  assert.equal("NODE_TEST_CONTEXT" in childTestEnv({ NODE_TEST_CONTEXT: "x", A: "1" }), false);
  assert.equal(childTestEnv({ A: "1" }).A, "1");
});

test("runMutant lève si `from` est absent, présent plus d'une fois, ou si le mutant est nul", async () => {
  const base = { file: "lib/frontmatter.js", testFile: "frontmatter.test.mjs" };
  await assert.rejects(() => runMutant({ ...base, from: "TEXTE-QUI-N-EXISTE-PAS-XYZ", to: "y" }), /0 fois/);
  await assert.rejects(() => runMutant({ ...base, from: "const", to: "let" }), /fois/);
  await assert.rejects(() => runMutant({ ...base, from: "FrontmatterError", to: "FrontmatterError" }), /nul/);
});

test("mutant tuant lancé depuis un test rend non nul", async () => {
  const r = await runMutant({
    file: "lib/frontmatter.js",
    from: 'if (c === "|" || c === ">") fail("scalaire de bloc (| ou >) non supporté");',
    to: "",
    testFile: "frontmatter.test.mjs",
  });
  assert.notEqual(r.code, 0);
  assert.equal(r.killedBy, "assertion", "tué par une assertion, pas par un délai");
  assert.match(r.stdout, /^# fail [1-9]/m);
});

test("mutant inoffensif rend 0", async () => {
  const r = await runMutant({
    file: "lib/frontmatter.js",
    from: "// Analyseur de frontmatter BORNÉ au sous-ensemble",
    to: "// Analyseur de frontmatter (commentaire modifié) au sous-ensemble",
    testFile: "frontmatter.test.mjs",
  });
  assert.equal(r.code, 0);
  assert.equal(r.killedBy, "survived");
  assert.match(r.stdout, /^# pass [1-9]/m);
});

test("mutant neutre (copie du harnais complète, enveloppeur compris) : survit sur la suite de l'enveloppeur", async () => {
  // enveloppeur.test.mjs rejoue tests/test-plugin-v2.sh : absent de la copie, la suite échouait et le mutant neutre était
  // compté « tué » à tort.
  const r = await runMutant({
    file: "lib/plugin.js",
    from: 'export const PLUGIN_ID = "vibeflow-opencode";',
    to: 'export const PLUGIN_ID = "vibeflow-opencode"; // mutant neutre',
    testFile: "enveloppeur.test.mjs",
  });
  assert.equal(r.killedBy, "survived", `${r.stdout.slice(-600)}`);
  assert.equal(r.code, 0);
});

test("mutant qui pend : tué PAR DÉLAI, jamais relancé, dossier retiré, aucun processus du groupe ne survit", async () => {
  const r = await runMutant({
    file: "lib/frontmatter.js",
    from: "// Analyseur de frontmatter BORNÉ au sous-ensemble",
    // boucle infinie + un enfant du groupe + un petit-enfant sorti du groupe (`detached`) ; leurs lignes de commande citent le dossier
    to: 'import { spawn as __sp } from "node:child_process"; __sp("sleep", ["300", import.meta.url], { stdio: "ignore" }); __sp("sleep", ["301", import.meta.url], { stdio: "ignore", detached: true }); while (true) {} //',
    testFile: "frontmatter.test.mjs",
    timeoutMs: 4000,
  });
  assert.equal(r.killedBy, "timeout");
  assert.equal(r.code, 124);
  assert.ok(r.ms < 30000, `un seul essai borné, pas de relance (${r.ms} ms, hors attente de créneau)`);
  assert.equal(existsSync(r.tmp), false, "dossier temporaire retiré");
  assert.deepEqual(survivors(r.tmp), [], "aucun processus du mutant ne survit (groupe et descendants sortis du groupe)");
});

test("concurrence plafonnée à 2 mutants simultanés, tous créneaux rendus", async () => {
  assert.equal(MAX_CONCURRENCY, 2);
  stats.peak = 0;
  const neutral = () => runMutant({
    file: "lib/frontmatter.js",
    from: "// Analyseur de frontmatter BORNÉ au sous-ensemble",
    to: "// Analyseur de frontmatter (concurrence) au sous-ensemble",
    testFile: "frontmatter.test.mjs",
  });
  const rs = await Promise.all([neutral(), neutral(), neutral(), neutral()]);
  assert.ok(rs.every((r) => r.killedBy === "survived"));
  assert.ok(stats.peak >= 1 && stats.peak <= 2, `pic de concurrence ${stats.peak}`);
  assert.equal(stats.live, 0);
});

test("le harnais interrompu (SIGTERM) ne laisse ni dossier temporaire ni processus", async () => {
  const root = mkdtempSync(path.join(tmpdir(), "vfh-"));
  const script = path.join(root, "run.mjs");
  const harness = pathToFileURL(path.join(pluginRoot(), "tests", "plugin", "helpers", "mutate.mjs")).href;
  writeFileSync(script, `import { runMutant } from ${JSON.stringify(harness)};
await runMutant({ file: "lib/frontmatter.js", from: "// Analyseur de frontmatter BORNÉ au sous-ensemble",
  to: 'while (true) {} //', testFile: "frontmatter.test.mjs", timeoutMs: 120000 });`);
  const child = spawn(process.execPath, [script], { env: childTestEnv({ TMPDIR: root }), stdio: "ignore" });
  const closed = new Promise((res) => child.on("close", (code, signal) => res({ code, signal })));
  try {
    const t0 = Date.now();
    while (!readdirSync(root).some((n) => n.startsWith("vf-mut-")) && Date.now() - t0 < 20000) await new Promise((r) => setTimeout(r, 100));
    assert.ok(readdirSync(root).some((n) => n.startsWith("vf-mut-")), "le mutant a démarré");
    await new Promise((r) => setTimeout(r, 1500)); // la boucle infinie tourne
    const dir = readdirSync(root).find((n) => n.startsWith("vf-mut-"));
    assert.ok(survivors(path.join(root, dir)).length > 0, "le mutant tourne avant l'interruption");
    child.kill("SIGTERM");
    await closed;
    assert.deepEqual(readdirSync(root).filter((n) => n.startsWith("vf-mut-") || n.startsWith("vfmutsem-")), [], "dossiers et créneaux retirés");
    assert.deepEqual(survivors(root), [], "aucun processus ne cite plus le dossier");
  } finally {
    child.kill("SIGKILL");
    spawnSync("pkill", ["-9", "-f", root.replace(/[^A-Za-z0-9_/-]/g, "\\$&")]);
    rmSync(root, { recursive: true, force: true });
  }
});

test("repoRoot et pluginRoot pointent le dépôt réel", () => {
  assert.ok(existsSync(path.join(repoRoot(), "plugin/conductor/scripts/driver-lock.sh")));
  assert.ok(existsSync(path.join(pluginRoot(), "index.js")));
});
