// commands.test.mjs — 13 commandes (8 sources + 5 synthétisées), P90-D-01 et P90-D-18.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { loadSnapshot } from '../generator/lib/fsutil.mjs';
import { loadRules, compileRewriter } from '../generator/lib/rewrite.mjs';
import { planSkills } from '../generator/lib/skills.mjs';
import { convertCommands } from '../generator/lib/commands.mjs';

const MODULE = fileURLToPath(new URL('../', import.meta.url));
const PLUGIN = fileURLToPath(new URL('../../', import.meta.url));
const perimeter = JSON.parse(readFileSync(`${MODULE}generator/perimeter.json`, 'utf8'));
const loaded = loadRules(JSON.parse(readFileSync(`${MODULE}generator/rules.json`, 'utf8')));
const OPTS = { rewriter: compileRewriter(loaded), noticeTriggers: loaded.noticeTriggers, noticeText: '<!-- vf-opencode-notice -->\nx\n<!-- /vf-opencode-notice -->' };
const SNAP = loadSnapshot(PLUGIN, perimeter);
const SKILL_IDS = planSkills(SNAP, perimeter).map((e) => e.id);
const run = (snap = SNAP, per = perimeter, ids = SKILL_IDS) => convertCommands(snap, per, ids, OPTS);

test('13 commandes, aucune ne contient argument-hint, descriptions sources octet pour octet', () => {
  const r = run();
  assert.equal(r.files.size, 13);
  for (const [path, f] of r.files) assert.ok(!f.bytes.toString().includes('argument-hint'), path);
  for (const rel of [...SNAP.keys()].filter((k) => /^commands\/[^/]+\.md$/.test(k))) {
    const src = SNAP.get(rel).bytes.toString('utf8').split('\n').find((l) => l.startsWith('description:'));
    const out = r.files.get(rel).bytes.toString('utf8').split('\n')[1];
    assert.equal(out, src, rel);
  }
});

test('agent: vibeflow sur vf-auto, vf-design, vf-dev seulement', () => {
  const r = run();
  const withAgent = [...r.files].filter(([, f]) => /^agent: vibeflow$/m.test(f.bytes.toString())).map(([p]) => p).sort();
  assert.deepEqual(withAgent, ['commands/vf-auto.md', 'commands/vf-design.md', 'commands/vf-dev.md']);
});

test('refus : synthèse sans skill, synthèse en collision avec une source, total ≠ attendu', () => {
  assert.throws(() => run(SNAP, { ...perimeter, synthesizedCommands: [{ id: 'pas-un-skill' }] }), /ne correspond à aucun skill/);
  assert.throws(() => run(SNAP, { ...perimeter, synthesizedCommands: [...perimeter.synthesizedCommands, { id: 'vf-update' }] }), /collision de cible/);
  assert.throws(() => run(SNAP, { ...perimeter, expected: { ...perimeter.expected, commands: 14 } }), /attendues/);
});

test('aucun chemin de commande ne contient tests/', () => {
  for (const p of run().files.keys()) assert.ok(!p.split('/').includes('tests'), p);
});
