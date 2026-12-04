import test from "node:test";
import assert from "node:assert/strict";
import { makeFakeCtx } from "./helpers/fake-ctx.mjs";
import { makeFixtureDist } from "./helpers/fixture-dist.mjs";
import { createNotes } from "../../lib/notes.js";
import { readArtifacts, installRegistrations } from "../../lib/register.js";

const DEFAULTS = [
  { action: "*", resource: "*", effect: "allow" },
  { action: "read", resource: "*.env", effect: "ask" },
];

async function install(opts = {}) {
  const { paths } = makeFixtureDist();
  const fake = makeFakeCtx({ version: "2.4.4", ...opts });
  const notes = createNotes();
  const out = await installRegistrations(fake.ctx, { paths, notes });
  await fake.rec.settle();
  return { ...fake, paths, notes, out };
}

test("readArtifacts : seulement agents/*.md, skills/<id>/SKILL.md, commands/*.md", () => {
  const { paths } = makeFixtureDist();
  const a = readArtifacts(paths);
  assert.deepEqual(a.agents.map((x) => x.id), ["vf-coder", "vf-reviewer", "vibeflow"]);
  assert.deepEqual(a.skills.map((x) => x.id), ["vf-debug", "vf-planning"]);
  assert.deepEqual(a.commands.map((x) => x.name), ["vf-plan", "vf-progress"]);
  assert.equal(a.errors.length, 1);
  assert.ok(a.errors[0].file.includes("casse.md"));
});

test("tout ce qui est généré, et rien d'autre", async () => {
  const { rec } = await install();
  assert.deepEqual([...new Set(rec.agentUpdates)].sort(), ["vf-coder", "vf-reviewer", "vibeflow"]);
  assert.ok(!rec.agents.has("casse"));
  assert.deepEqual(rec.agents.get("build").permissions, DEFAULTS);
  assert.deepEqual([...rec.skills.keys()].sort(), ["vf-debug", "vf-planning"]);
  assert.deepEqual([...rec.commands.keys()].sort(), ["vf-plan", "vf-progress"]);
});

test("permissions : défauts puis règles générées, jamais model", async () => {
  const { rec } = await install();
  const v = rec.agents.get("vibeflow");
  assert.deepEqual(v.permissions, [
    ...DEFAULTS,
    { action: "*", resource: "*", effect: "deny" },
    { action: "read", resource: "*", effect: "allow" },
    { action: "subagent", resource: "vf-coder", effect: "allow" },
  ]);
  assert.equal(v.mode, "primary");
  assert.equal(v.steps, 40);
  assert.equal(v.system, "Corps du primaire\n");
  const c = rec.agents.get("vf-coder");
  assert.equal(c.hidden, true);
  assert.equal(c.description, "Pilote : « cycle » de dev");
  assert.equal("model" in rec.agents.get("vf-reviewer"), false);
});

test("rejeu du transform : aucune règle en double", async () => {
  const { rec } = await install({ replayTransforms: 2 });
  assert.equal(rec.agents.get("vf-coder").permissions.length, DEFAULTS.length + 2);
  assert.equal(rec.agents.get("vibeflow").permissions.length, DEFAULTS.length + 3);
});

test("skill : path = fichier SKILL.md, id = dossier, name/description/content", async () => {
  const { rec, paths } = await install();
  const s = rec.skills.get("vf-planning");
  assert.equal(s.path, `${paths.skillsDir}/vf-planning/SKILL.md`);
  assert.equal(s.name, "vf-planning");
  assert.equal(s.description, "Planning du lab");
  assert.equal(s.content, "Corps planning\n");
});

test("commande avec agent : switchAgent puis prompt, tous les $ARGUMENTS remplacés", async () => {
  const { rec } = await install();
  const c = rec.commands.get("vf-plan");
  assert.equal(c.description, "Planifie");
  await c.execute({ sessionID: "s1", prompt: { text: "alpha beta" }, delivery: "steer" });
  assert.deepEqual(rec.calls.map((x) => x.fn), ["switchAgent", "prompt"]);
  assert.deepEqual(rec.calls[0].args, { sessionID: "s1", agent: "vibeflow" });
  assert.equal(rec.calls[1].args.sessionID, "s1");
  assert.equal(rec.calls[1].args.text, "Plan : alpha beta puis encore alpha beta\n");
});

test("commande sans agent : pas de switchAgent ; prompt absent : chaîne vide", async () => {
  const { rec } = await install();
  await rec.commands.get("vf-progress").execute({ sessionID: "s2" });
  assert.deepEqual(rec.calls.map((x) => x.fn), ["prompt"]);
  assert.equal(rec.calls[0].args.text, "Où en est-on ? \n");
});

test("fichier cassé : cité, noté, les autres enregistrés, aucune exception", async () => {
  const { out, notes } = await install();
  assert.ok(out.errors.some((e) => e.file.includes("casse.md") && e.message.length > 0));
  const n = notes.take("x").filter((l) => l.startsWith("[vf-bridge] artefact "));
  assert.equal(n.length, 1);
  assert.ok(n[0].includes("casse.md") && n[0].includes("non enregistré"));
  assert.deepEqual(out.agents.sort(), ["vf-coder", "vf-reviewer", "vibeflow"]);
});

test("permissions par défaut non tableau : signalé, jamais remplacé", async () => {
  const { paths } = makeFixtureDist();
  const fake = makeFakeCtx({ version: "2.4.4", defaultAgents: [{ id: "vibeflow", name: "vibeflow", permissions: "bizarre" }] });
  const notes = createNotes();
  const out = await installRegistrations(fake.ctx, { paths, notes });
  await fake.rec.settle();
  assert.equal(fake.rec.agents.get("vibeflow").permissions, "bizarre");
  assert.ok(out.errors.some((e) => e.file.includes("vibeflow.md")));
});
