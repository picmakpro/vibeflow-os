// Mémoire d'agent (OCED-17, P91-D-12, T-91-25) : 200 lignes, perte déclarée, quatre rôles, alias, id hostile.
import test from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { DEFAULT_ALIASES, readAgentMemory } from "../../lib/memory.js";

const lab = () => mkdtempSync(path.join(tmpdir(), "vf-mem-"));
const put = (dir, id, text) => {
  const d = path.join(dir, ".claude", "agent-memory", id);
  mkdirSync(d, { recursive: true });
  writeFileSync(path.join(d, "MEMORY.md"), text);
};
const nLines = (n, p = "ligne") => Array.from({ length: n }, (_, i) => `${p}-${i + 1}`).join("\n") + "\n";

test("exactement 200 lignes : toutes, aucune ligne de perte", () => {
  const d = lab();
  put(d, "vf-coder", nLines(200));
  const t = readAgentMemory(d, "vf-coder");
  assert.ok(t.includes("ligne-1\n") && t.includes("ligne-200"));
  assert.ok(!t.includes("non injectées"));
});

test("250 lignes : 200 premières et la ligne de perte exacte", () => {
  const d = lab();
  put(d, "vf-coder", nLines(250));
  const t = readAgentMemory(d, "vf-coder");
  assert.ok(t.includes("ligne-200\n"));
  assert.ok(!t.includes("ligne-201"));
  assert.ok(t.endsWith("[… 50 lignes non injectées — limite de 200 lignes, D-37-2]"));
});

test("sans saut de ligne final : même comptage", () => {
  const d = lab();
  put(d, "vf-coder", nLines(200).trimEnd());
  assert.ok(!readAgentMemory(d, "vf-coder").includes("non injectées"));
});

test("alias vibeflow : quatre rôles dans l'ordre, 200 lignes chacun, section absente omise", () => {
  const d = lab();
  assert.deepEqual(DEFAULT_ALIASES.vibeflow, ["vibeflow-head", "vf-dev-manager", "vibeflow-design", "vf-design-manager"]);
  for (const id of DEFAULT_ALIASES.vibeflow) put(d, id, nLines(250, id));
  const t = readAgentMemory(d, "vibeflow");
  const pos = DEFAULT_ALIASES.vibeflow.map((id) => t.indexOf(`# Mémoire d'agent — ${id}\n`));
  assert.ok(pos.every((p) => p >= 0), String(pos));
  assert.deepEqual([...pos].sort((a, b) => a - b), pos);
  assert.equal((t.match(/\[… 50 lignes non injectées — limite de 200 lignes, D-37-2\]/g) || []).length, 4);
  assert.ok(t.includes("vf-design-manager-200") && !t.includes("vf-design-manager-201"));

  const d2 = lab();
  put(d2, "vf-dev-manager", "seul\n");
  const t2 = readAgentMemory(d2, "vibeflow");
  assert.ok(t2.includes("# Mémoire d'agent — vf-dev-manager") && !t2.includes("vibeflow-head"));
});

test("alias surchargé : section « autre » seulement", () => {
  const d = lab();
  for (const id of ["autre", ...DEFAULT_ALIASES.vibeflow]) put(d, id, `${id}\n`);
  const t = readAgentMemory(d, "vibeflow", { aliases: { vibeflow: ["autre"] } });
  assert.ok(t.includes("# Mémoire d'agent — autre"));
  assert.ok(!t.includes("vibeflow-head"));
});

test("fichier absent, dossier à la place, vide : null sans exception", () => {
  const d = lab();
  assert.equal(readAgentMemory(d, "vf-coder"), null);
  mkdirSync(path.join(d, ".claude", "agent-memory", "vf-coder", "MEMORY.md"), { recursive: true });
  assert.equal(readAgentMemory(d, "vf-coder"), null);
  put(d, "vide", "");
  assert.equal(readAgentMemory(d, "vide"), null);
  assert.equal(readAgentMemory(d, undefined), null);
});

test("id hostile : jamais lu, même avec un MEMORY.md planté à la cible", () => {
  const d = lab();
  // ../x → <projet>/.claude/agent-memory/../x/MEMORY.md ; a/b → …/agent-memory/a/b/MEMORY.md ; . et .. : dossiers
  mkdirSync(path.join(d, ".claude", "x"), { recursive: true });
  writeFileSync(path.join(d, ".claude", "x", "MEMORY.md"), "PIEGE-TRAVERSEE\n");
  put(d, "a/b", "PIEGE-SOUS-DOSSIER\n");
  writeFileSync(path.join(d, ".claude", "agent-memory", "MEMORY.md"), "PIEGE-POINT\n");
  writeFileSync(path.join(d, ".claude", "MEMORY.md"), "PIEGE-DEUX-POINTS\n");
  for (const id of ["../x", "..", "a/b", ".", "", "x\0y", "a b"]) {
    assert.equal(readAgentMemory(d, id), null, JSON.stringify(id));
  }
  assert.equal(readAgentMemory(d, "vibeflow", { aliases: { vibeflow: ["../x", "a/b", ".."] } }), null);
});

test("alias : un id comme `constructor` ne résout pas vers le prototype", () => {
  const d = lab();
  put(d, "constructor", "C\n");
  assert.ok(readAgentMemory(d, "constructor").includes("C"));
});

test("alias mal formé (chaîne, pas un tableau) : ignoré, l'agent lit sa propre mémoire", () => {
  const d = lab();
  put(d, "vf-coder", "PROPRE\n");
  put(d, "autre", "AUTRE\n");
  const t = readAgentMemory(d, "vf-coder", { aliases: { "vf-coder": "autre" } });
  assert.ok(t.includes("PROPRE") && !t.includes("AUTRE"));
});
