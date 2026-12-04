// Contrat rejoué sur le VRAI dist/ (P91-D-01, P91-D-02, OCED-11) : aucune fixture.
import test from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync, readdirSync } from "node:fs";
import path from "node:path";
import { makeFakeCtx } from "./helpers/fake-ctx.mjs";
import { pluginRoot, repoRoot } from "./helpers/mutate.mjs";
import { makePaths } from "../../lib/paths.js";
import { parseFrontmatter } from "../../lib/frontmatter.js";
import { createNotes } from "../../lib/notes.js";
import { installRegistrations } from "../../lib/register.js";
import { loadBridgeTable } from "../../lib/bridge-table.js";

const paths = makePaths(pluginRoot());
const md = (dir) => readdirSync(dir).filter((f) => f.endsWith(".md")).sort();
const skills = () => readdirSync(paths.skillsDir).filter((d) => existsSync(path.join(paths.skillsDir, d, "SKILL.md"))).sort();
const read = (f) => parseFrontmatter(readFileSync(f, "utf8"), { file: f });

test("tout fichier de dist/agents s'analyse : description chaîne, mode, jamais de model", () => {
  const files = md(paths.agentsDir);
  assert.ok(files.length > 0);
  for (const f of files) {
    const { data } = read(path.join(paths.agentsDir, f));
    assert.equal(typeof data.description, "string", f);
    assert.ok(data.mode, `${f} : mode absent`);
    assert.equal("model" in data, false, `${f} : model interdit (OCED-03)`);
  }
});

test("tout skill s'analyse : name et description", () => {
  assert.ok(skills().length > 0);
  for (const d of skills()) {
    const { data } = read(path.join(paths.skillsDir, d, "SKILL.md"));
    assert.equal(typeof data.name, "string", d);
    assert.equal(typeof data.description, "string", d);
  }
});

test("toute commande s'analyse : description", () => {
  const files = md(paths.commandsDir);
  assert.ok(files.length > 0);
  for (const f of files) assert.equal(typeof read(path.join(paths.commandsDir, f)).data.description, "string", f);
});

test("installRegistrations enregistre exactement autant d'agents, skills et commandes que de fichiers, sans erreur", async () => {
  const fake = makeFakeCtx({ version: "2.4.4" });
  const out = await installRegistrations(fake.ctx, { paths, notes: createNotes() });
  await fake.rec.settle();
  assert.deepEqual(out.errors, []);
  assert.equal(out.agents.length, md(paths.agentsDir).length);
  assert.equal(out.skills.length, skills().length);
  assert.equal(out.commands.length, md(paths.commandsDir).length);
  assert.equal(fake.rec.skills.size, skills().length);
});

test("chaque script ponté de la table existe dans dist/scripts", () => {
  const t = loadBridgeTable(paths.bridgeTable);
  for (const e of t.entries.filter((x) => ["pretool", "sessionstart", "stop"].includes(x.kind))) {
    assert.ok(existsSync(path.join(paths.scriptsDir, e.script)), `${e.kind} : ${e.script} absent de dist/scripts`);
  }
});

test("dist/scripts/driver-lock.sh égale la source et porte vf_session_id", () => {
  const a = readFileSync(path.join(paths.scriptsDir, "driver-lock.sh"));
  const b = readFileSync(path.join(repoRoot(), "plugin/conductor/scripts/driver-lock.sh"));
  assert.ok(a.equals(b));
  assert.ok(a.toString("utf8").includes("vf_session_id"));
});
