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

// ---- confinement et plafond en caractères (OC-D-24 c) ----
import { spawnSync } from "node:child_process";
import { symlinkSync, realpathSync, rmSync } from "node:fs";
import { MAX_CHARS } from "../../lib/memory.js";

const memDir = (d, id) => path.join(d, ".claude", "agent-memory", id);

test("MEMORY.md lien symbolique (même vers un fichier du projet) : jamais lu", () => {
  const d = lab();
  mkdirSync(memDir(d, "vf-coder"), { recursive: true });
  writeFileSync(path.join(d, "SECRET.txt"), "contenu hors mémoire\n");
  symlinkSync(path.join(d, "SECRET.txt"), path.join(memDir(d, "vf-coder"), "MEMORY.md"));
  assert.equal(readAgentMemory(d, "vf-coder"), null);
  const out = lab();
  writeFileSync(path.join(out, "x.txt"), "externe\n");
  mkdirSync(memDir(out, "vf-coder"), { recursive: true });
  symlinkSync(path.join(out, "x.txt"), path.join(memDir(out, "vf-coder"), "MEMORY.md"));
  assert.equal(readAgentMemory(out, "vf-coder"), null);
});

test("dossier de l'agent lien symbolique vers un dossier hors de l'arborescence : jamais lu", () => {
  const d = lab();
  const ext = lab();
  writeFileSync(path.join(ext, "MEMORY.md"), "externe\n");
  mkdirSync(path.join(d, ".claude", "agent-memory"), { recursive: true });
  symlinkSync(ext, memDir(d, "vf-coder"));
  assert.equal(readAgentMemory(d, "vf-coder"), null);
  const d2 = lab();
  mkdirSync(path.join(d2, ".claude"), { recursive: true });
  mkdirSync(path.join(ext, "agent-memory", "vf-coder"), { recursive: true });
  writeFileSync(path.join(ext, "agent-memory", "vf-coder", "MEMORY.md"), "externe\n");
  rmSync(path.join(d2, ".claude"), { recursive: true });
  symlinkSync(ext, path.join(d2, ".claude"));
  assert.equal(readAgentMemory(d2, "vf-coder"), null);
});

test("MEMORY.md tube nommé ou dossier : ignoré sans bloquer", () => {
  const d = lab();
  mkdirSync(memDir(d, "vf-coder"), { recursive: true });
  const r = spawnSync("mkfifo", [path.join(memDir(d, "vf-coder"), "MEMORY.md")]);
  assert.equal(r.status, 0, "mkfifo indisponible");
  assert.equal(readAgentMemory(d, "vf-coder"), null);
  const d2 = lab();
  mkdirSync(path.join(memDir(d2, "vf-coder"), "MEMORY.md"), { recursive: true });
  assert.equal(readAgentMemory(d2, "vf-coder"), null);
});

test("projet accédé par un chemin lui-même lien symbolique : fichier régulier lu normalement", () => {
  const d = lab();
  put(d, "vf-coder", "ok\n");
  const via = path.join(lab(), "lien");
  symlinkSync(realpathSync(d), via);
  assert.ok(readAgentMemory(via, "vf-coder").includes("ok"));
});

test("plafond en caractères : 200 lignes de 150 caractères sont coupées à 20000, perte déclarée", () => {
  const d = lab();
  put(d, "vf-coder", `${"x".repeat(149)}\n`.repeat(200));
  const t = readAgentMemory(d, "vf-coder");
  const body = t.split("\n").slice(1).join("\n");
  assert.ok(body.length < MAX_CHARS + 200, String(body.length));
  assert.match(t, /\[… 10000 caractères non injectés — limite de 20000 caractères par fichier\]$/);
});

test("exactement 20000 caractères : aucune perte ; 20001 : perte déclarée de 1", () => {
  const d = lab();
  put(d, "a", "y".repeat(MAX_CHARS));
  assert.ok(!readAgentMemory(d, "a").includes("non injectés"));
  put(d, "b", "y".repeat(MAX_CHARS + 1));
  assert.match(readAgentMemory(d, "b"), /\[… 1 caractères non injectés — limite de 20000 caractères par fichier\]/);
});

test("fichier énorme : lecture bornée, perte déclarée « au moins »", () => {
  const d = lab();
  put(d, "vf-coder", "z".repeat(MAX_CHARS * 4 + 4096));
  assert.match(readAgentMemory(d, "vf-coder"), /au moins \d+ caractères non injectés/);
});

test("plafond de caractères ET de lignes : les deux pertes sont déclarées", () => {
  const d = lab();
  put(d, "vf-coder", "ab\n".repeat(9000));
  const t = readAgentMemory(d, "vf-coder");
  assert.match(t, /lignes non injectées — limite de 200 lignes/);
  assert.match(t, /caractères non injectés — limite de 20000 caractères par fichier/);
});

// F3 (re-vérification 91) : un lien dur passe lstat/realpath (fichier régulier au bon chemin) mais peut désigner un secret ailleurs.
import { linkSync } from "node:fs";
test("MEMORY.md avec nlink > 1 (lien dur vers un secret) : jamais lu ; sans lien dur, lu", () => {
  const d = lab();
  mkdirSync(memDir(d, "vf-coder"), { recursive: true });
  const secret = path.join(lab(), "secret.txt");
  writeFileSync(secret, "SECRET-HORS-ARBORESCENCE\n");
  linkSync(secret, path.join(memDir(d, "vf-coder"), "MEMORY.md"));
  assert.equal(readAgentMemory(d, "vf-coder"), null);
  const ok = lab();
  put(ok, "vf-coder", "ligne\n");
  assert.ok(readAgentMemory(ok, "vf-coder").includes("ligne"));
});
