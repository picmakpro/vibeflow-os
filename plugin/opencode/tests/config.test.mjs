// config.test.mjs — périmètre, topologie et identité du module prouvés contre le dépôt réel
// (P90-D-01, P90-D-03, P90-D-17).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const MODULE = fileURLToPath(new URL('../', import.meta.url));
const PLUGIN = fileURLToPath(new URL('../../', import.meta.url));
const json = (rel) => JSON.parse(readFileSync(MODULE + rel, 'utf8'));
const perimeter = json('generator/perimeter.json');
const topology = json('generator/topology.json');
const sorted = (a) => a.slice().sort((x, y) => (x < y ? -1 : x > y ? 1 : 0));

test('périmètre : les modules égalent la sortie de resolve-preset.sh dev-audite (rouge si le preset bouge)', () => {
  const r = spawnSync('bash', [`${PLUGIN}_internal/resolve-preset.sh`, 'dev-audite'], { encoding: 'utf8' });
  assert.equal(r.status, 0, `resolve-preset rc ${r.status} : ${r.stderr}`);
  const fromPreset = r.stdout.split('\n').map((s) => s.trim()).filter(Boolean);
  assert.deepEqual(sorted(perimeter.modules), sorted(fromPreset));
  assert.deepEqual(perimeter.modules, sorted(perimeter.modules));
  assert.equal(perimeter.preset, 'dev-audite');
});

test('périmètre : comptes attendus', () => {
  assert.deepEqual(perimeter.expected, { agentSources: 12, agents: 9, skills: 17, commands: 13 });
  assert.equal(Object.keys(perimeter.composed).length, 4);
  assert.equal(perimeter.synthesizedCommands.length, 5);
});

const IDS = ['vibeflow', 'vibeflow-conductor', 'vibeflow-validator', 'skill-creator', 'vf-coder', 'vf-reviewer', 'vf-auditer', 'vf-crafter', 'vf-design-judge'];
const INTERNAL = ['vf-coder', 'vf-reviewer', 'vf-auditer', 'vf-crafter', 'vf-design-judge'];

test('topologie : 9 agents, un seul primaire, steps entiers > 0, hidden sur les 5 internes', () => {
  assert.deepEqual(sorted(Object.keys(topology.agents)), sorted(IDS));
  const primaries = Object.entries(topology.agents).filter(([, a]) => a.mode === 'primary').map(([id]) => id);
  assert.deepEqual(primaries, ['vibeflow']);
  for (const [id, a] of Object.entries(topology.agents)) {
    assert.ok(Number.isInteger(a.steps) && a.steps > 0, `steps de ${id}`);
    assert.ok(a.mode === 'primary' || a.mode === 'subagent', `mode de ${id}`);
    assert.equal(a.hidden === true, INTERNAL.includes(id), `hidden de ${id}`);
    assert.deepEqual(a.allow, sorted(a.allow), `allow trié de ${id}`);
  }
});

test('topologie : aucune source composée, cibles d\'allow connues, description du primaire sûre', () => {
  for (const composed of Object.keys(perimeter.composed)) {
    assert.ok(!(composed in topology.agents), `${composed} ne doit pas être un agent généré`);
  }
  const known = new Set([...Object.keys(topology.agents), ...topology.externals]);
  for (const [id, a] of Object.entries(topology.agents)) {
    for (const target of a.allow) assert.ok(known.has(target), `${id} -> ${target} inconnu`);
  }
  const d = topology.agents.vibeflow.description;
  assert.equal(typeof d, 'string');
  assert.ok(!d.includes('\n') && !d.includes('"') && !d.includes('\\'));
  assert.deepEqual(topology.renames, { 'general-purpose': 'general' });
});

test('topologie : table P90-D-03 (primaire à 19 cibles, vf-coder sans vf-reviewer, feuilles)', () => {
  assert.equal(topology.agents.vibeflow.allow.length, 19);
  assert.ok(!topology.agents['vf-coder'].allow.includes('vf-reviewer'));
  assert.ok(topology.agents['vf-coder'].allow.includes('general'));
  assert.equal(topology.agents['vf-coder'].allow.length, 22);
  assert.deepEqual(topology.agents['vf-reviewer'].allow, ['gsd-code-reviewer']);
  assert.deepEqual(topology.agents['vf-auditer'].allow, ['gsd-security-auditor']);
  assert.ok(topology.externals.includes('general'));
  assert.ok(topology.externals.every((e) => e === 'general' || e.startsWith('gsd-')));
});

test('module : VERSION = module.json, proposable false, requires vide ; package.json sans dépendance', () => {
  const version = readFileSync(`${MODULE}VERSION`, 'utf8').trim();
  const mod = json('module.json');
  assert.equal(mod.version, version);
  assert.equal(mod.proposable, false);
  assert.deepEqual(mod.requires, []);
  assert.ok(!mod.type.includes('doc-only'));
  const pkg = json('package.json');
  assert.equal(pkg.type, 'module');
  for (const k of ['dependencies', 'devDependencies', 'version']) assert.ok(!(k in pkg), k);
});
