// Catalogue réel des outils d'OpenCode 2.4.4 (fixture datée, 28 outils relevés par la revue-91) : tout outil qui écrit, exécute
// ou change l'état passe par les gardes ou est refusé par défaut — jamais un `pass` silencieux (OC-D-24 a).
import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { READ_ONLY_TOOLS, ToolRefusal, normalizeTool, parseAllowList, planCall } from "../../lib/tool-policy.js";
import { GuardRefusal } from "../../lib/guards.js";
import { fakeGuards } from "./helpers/fake-table.mjs";
import { setup } from "./helpers/pretool-env.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
const fx = JSON.parse(readFileSync(path.join(here, "fixtures", "opencode-2.4.4-tools.json"), "utf8"));
const P = "/p/lab";
const INPUT = {
  shell: { command: "ls" }, write: { path: "a", content: "x" }, edit: { path: "a", oldString: "o", newString: "n" }, read: { path: "a" },
  patch: { patchText: "*** Begin Patch\n*** Add File: a\n+x\n*** End Patch" },
  automation_create: { name: "n", trigger: { type: "at", at: "2027-01-01T00:00:00Z" }, action: { type: "shell", command: "rm -rf x" } },
};
const run = (name, allow) => planCall({ tool: name, input: INPUT[name] ?? {}, projectDir: P, sessionDir: P, allow });

test("fixture : 28 outils d'OpenCode 2.4.4, relevé daté, catégories connues, noms uniques", () => {
  assert.equal(fx.opencode, "2.4.4");
  assert.match(fx.releve, /^\d{4}-\d{2}-\d{2}$/);
  assert.equal(fx.tools.length, 28);
  assert.equal(new Set(fx.tools.map((t) => t.name)).size, 28);
  for (const t of fx.tools) assert.ok(Object.hasOwn(fx.categories, t.category), t.name);
});

test("tout outil de lecture passe ; la liste blanche ne contient que des outils de lecture du catalogue", () => {
  const lecture = fx.tools.filter((t) => t.category === "lecture").map((t) => normalizeTool(t.name));
  for (const n of lecture) assert.ok(["pass", "guard"].includes(run(n).kind), n);
  for (const n of READ_ONLY_TOOLS) assert.ok(lecture.includes(n) || n === "todoread", `${n} hors catalogue de lecture`);
});

test("tout outil du catalogue qui n'est pas en lecture seule : gardes (guard) ou refus par défaut, JAMAIS pass", () => {
  for (const t of fx.tools.filter((x) => x.category !== "lecture")) {
    let kind;
    try { kind = run(t.name).kind; } catch (e) { assert.ok(e instanceof ToolRefusal, `${t.name} : ${e.message}`); kind = "refus"; }
    assert.notEqual(kind, "pass", `${t.name} passerait sans garde`);
  }
});

test("tout outil d'écriture connu passe par au moins un geste Claude gardé (Write, Edit ou Bash)", () => {
  for (const n of ["shell", "write", "edit", "patch"]) {
    const p = run(n);
    assert.equal(p.kind, "guard", n);
    assert.ok(p.calls.length >= 1 && p.calls.every((c) => ["Write", "Edit", "Bash"].includes(c.toolName)), n);
  }
});

test("les outils qui écrivent hors fichier (generate_*, execute, automation_*, worktree_*, artifact_*) sont refusés par défaut et ouvrables un à un", () => {
  for (const t of fx.tools.filter((x) => x.category !== "lecture" && !["shell", "write", "edit", "patch"].includes(x.name))) {
    assert.throws(() => run(t.name), ToolRefusal, t.name);
    assert.equal(run(t.name, parseAllowList(t.name)).kind, "pass", `${t.name} ouvert par VF_ALLOW_TOOLS`);
  }
});

test("via le crochet : un outil refusé du catalogue lève GuardRefusal [vf-bridge] avec la réparation VF_ALLOW_TOOLS ; ouvert, il passe", async () => {
  const f = fakeGuards([["g.sh", {}]]);
  const s = setup({ table: f.table, paths: f.paths });
  for (const t of fx.tools.filter((x) => ["execute", "generate_image", "automation_create", "worktree_create", "artifact_update"].includes(x.name))) {
    await assert.rejects(
      s.call(t.name, INPUT[t.name] ?? {}),
      (e) => e instanceof GuardRefusal && e.kind === "tool" && e.message.startsWith("VF-GARDE [vf-bridge] ") && e.message.includes("VF_ALLOW_TOOLS"),
      t.name,
    );
  }
  assert.equal(s.spawns(), 0, "un outil refusé ne lance aucune garde");
  const open = setup({ table: f.table, paths: f.paths, allowTools: parseAllowList("execute,generate_image") });
  await open.call("execute", { code: "1" });
  await open.call("generate_image", { prompt: "x" });
  await assert.rejects(open.call("worktree_create", { name: "w" }), GuardRefusal);
});
